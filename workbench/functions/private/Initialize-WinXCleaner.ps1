function Write-CleanerLog {
    param([string]$Message, [string]$Color = 'Gray')
    $lvl = switch ($Color) {
        'Red'    { 'ERROR' }
        'Yellow' { 'WARN' }
        default  { 'INFO' }
    }
    Write-Host $Message -ForegroundColor $Color
    if (-not [string]::IsNullOrWhiteSpace($Message)) {
        Write-WinXLog -Level $lvl -Component "Cleaner" -Message $Message
    }
}

function Write-CleanerStepHeader {
    param([int]$Index, [int]$Total, [string]$Title)
    Write-CleanerLog ("[{0}/{1}] [CLEAN] {2}" -f $Index, $Total, $Title) 'Cyan'
}

function Test-CleanerIsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-CleanerSteamRoot {
    $candidates = New-Object System.Collections.Generic.List[string]
    foreach ($regSpec in @(
        @{ Path = 'HKCU:\Software\Valve\Steam'; Name = 'SteamPath' },
        @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam'; Name = 'InstallPath' },
        @{ Path = 'HKLM:\SOFTWARE\Valve\Steam'; Name = 'InstallPath' }
    )) {
        try {
            if (Test-Path -LiteralPath $regSpec.Path) {
                $item = Get-ItemProperty -LiteralPath $regSpec.Path -Name $regSpec.Name -ErrorAction SilentlyContinue
                $val = if ($item) { [string]$item.($regSpec.Name) } else { '' }
                if (-not [string]::IsNullOrWhiteSpace($val)) {
                    [void]$candidates.Add(($val -replace '/', '\'))
                }
            }
        } catch { }
    }
    if (${env:ProgramFiles(x86)}) { [void]$candidates.Add((Join-Path ${env:ProgramFiles(x86)} 'Steam')) }
    if ($env:ProgramFiles) { [void]$candidates.Add((Join-Path $env:ProgramFiles 'Steam')) }
    foreach ($p in ($candidates | Select-Object -Unique)) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath (Join-Path $p 'steam.exe') -PathType Leaf)) {
            return $p
        }
    }
    return ''
}

function Get-CleanerFirefoxProfileRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    $classic = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
    if (Test-Path -LiteralPath $classic -PathType Container) {
        [void]$roots.Add($classic)
    }
    if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Packages" -PathType Container) {
        Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Packages" -Filter 'Mozilla.Firefox_*' -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $storeProf = Join-Path $_.FullName 'LocalCache\Local\Mozilla\Firefox\Profiles'
            if (Test-Path -LiteralPath $storeProf -PathType Container) {
                [void]$roots.Add($storeProf)
            }
        }
    }
    return @($roots | Select-Object -Unique)
}

function Get-CleanerSpotifyStorageDirs {
    $dirs = New-Object System.Collections.Generic.List[string]
    $classicStorage = "$env:LOCALAPPDATA\Spotify\Storage"
    $classicInstalled = (Test-Path -LiteralPath "$env:APPDATA\Spotify\Spotify.exe" -PathType Leaf) -or
                        (Test-Path -LiteralPath "$env:LOCALAPPDATA\Microsoft\WindowsApps\Spotify.exe" -PathType Leaf) -or
                        (Test-Path -LiteralPath $classicStorage -PathType Container)
    if ($classicInstalled) {
        [void]$dirs.Add($classicStorage)
    }
    if (Test-Path -LiteralPath "$env:LOCALAPPDATA\Packages" -PathType Container) {
        Get-ChildItem -LiteralPath "$env:LOCALAPPDATA\Packages" -Filter 'SpotifyAB.SpotifyMusic_*' -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $storeStorage = Join-Path $_.FullName 'LocalCache\Local\Spotify\Storage'
            if (Test-Path -LiteralPath $storeStorage -PathType Container) {
                [void]$dirs.Add($storeStorage)
            }
        }
    }
    return @($dirs | Select-Object -Unique)
}

function Warn-CleanerRunningProcesses {
    param([string[]]$Names)
    if (-not $Names -or $Names.Count -eq 0) { return }
    $active = Get-Process -Name $Names -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName -Unique
    if ($active) {
        Write-CleanerLog ("    [INFO] The following apps are still running (some cache files may be locked): {0}" -f ($active -join ', ')) 'Yellow'
    }
}

function Format-CleanerByteSize {
    param([int64]$Bytes)
    if ($Bytes -le 0) { return '0 MB' }
    if ($Bytes -ge 1GB) {
        $gb = [math]::Round(($Bytes / 1GB), 2)
        return ($gb.ToString('0.00', [System.Globalization.CultureInfo]::InvariantCulture) + ' GB')
    }
    $mb = [math]::Round(($Bytes / 1MB), 1)
    if ($mb -eq 0) { $mb = 0.1 }
    return ($mb.ToString('0.0', [System.Globalization.CultureInfo]::InvariantCulture) + ' MB')
}

function Get-CleanerProtectedWinXPaths {
    $protected = [System.Collections.Generic.List[string]]::new()
    $candidates = @()
    if ($sync) {
        if (-not [string]::IsNullOrWhiteSpace([string]$sync.winxdir)) { $candidates += [string]$sync.winxdir }
        if (-not [string]::IsNullOrWhiteSpace([string]$sync.engineDir)) { $candidates += [string]$sync.engineDir }
        if (-not [string]::IsNullOrWhiteSpace([string]$sync.saveUiDir)) { $candidates += [string]$sync.saveUiDir }
    }
    $candidates += (Join-Path ([System.IO.Path]::GetTempPath()) 'WinX-Utility')
    foreach ($c in $candidates) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        try {
            $norm = [System.IO.Path]::GetFullPath($c).TrimEnd('\', '/')
            if ($norm.Length -gt 3 -and -not $protected.Contains($norm)) {
                [void]$protected.Add($norm)
            }
        } catch { }
    }
    return $protected
}

function Test-CleanerProtectedWinXPath {
    param(
        [string]$CandidatePath,
        [System.Collections.Generic.List[string]]$ProtectedPaths
    )
    if ([string]::IsNullOrWhiteSpace($CandidatePath) -or $null -eq $ProtectedPaths -or $ProtectedPaths.Count -eq 0) { return $false }
    try {
        $norm = [System.IO.Path]::GetFullPath($CandidatePath).TrimEnd('\', '/')
        foreach ($p in $ProtectedPaths) {
            if ($norm.Equals($p, [System.StringComparison]::OrdinalIgnoreCase) -or
                $norm.StartsWith(($p + '\'), [System.StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
    } catch { }
    return $false
}

function Measure-CleanerDirectorySafe {
    param([string]$Path, [int]$MinAgeHours = 0, [string]$Filter = '*')
    $bytes = [int64]0; $count = [int64]0
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) { return @{ Bytes = $bytes; Count = $count } }
    $rootItem = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -eq $rootItem -or ($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return @{ Bytes = $bytes; Count = $count } }
    $protectedPaths = Get-CleanerProtectedWinXPaths
    $cutoff = (Get-Date).AddHours(-$MinAgeHours)
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($Path)
    while ($stack.Count -gt 0) {
        $current = $stack.Pop()
        if (Test-CleanerProtectedWinXPath -CandidatePath $current -ProtectedPaths $protectedPaths) { continue }
        Get-ChildItem -LiteralPath $current -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                if (Test-CleanerProtectedWinXPath -CandidatePath $_.FullName -ProtectedPaths $protectedPaths) { return }
                if ($_.PSIsContainer) { $stack.Push($_.FullName) }
                elseif (($Filter -eq '*' -or $_.Name -like $Filter) -and ($MinAgeHours -eq 0 -or $_.LastWriteTime -le $cutoff)) {
                    $bytes += [int64]$_.Length; $count += 1
                }
            }
        }
    }
    return @{ Bytes = $bytes; Count = $count }
}

function Get-CleanerShellFolderStats {
    param($Folder)
    $bytes = [int64]0; $count = [int64]0
    if ($null -eq $Folder) { return @{ Bytes = $bytes; Count = $count } }
    foreach ($item in $Folder.Items()) {
        if ($item.IsFolder -and $null -ne $item.GetFolder) {
            $sub = Get-CleanerShellFolderStats -Folder $item.GetFolder
            $bytes += $sub.Bytes; $count += $sub.Count
        } else {
            $bytes += [int64]$item.Size; $count += 1
        }
    }
    return @{ Bytes = $bytes; Count = $count }
}

function Clean-CleanerRecycleBinSafe {
    $shell = New-Object -ComObject Shell.Application
    $rbFolder = $shell.NameSpace(0x0a)
    $before = Get-CleanerShellFolderStats -Folder $rbFolder
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    $after = Get-CleanerShellFolderStats -Folder $shell.NameSpace(0x0a)
    $script:CleanTotalBytesReclaimed += [math]::Max([int64]0, ($before.Bytes - $after.Bytes))
    $script:CleanTotalFilesRemoved += [math]::Max([int64]0, ($before.Count - $after.Count))
    if ($after.Count -gt 0) { $script:CleanTotalFilesSkipped += $after.Count }
}

function Measure-CleanerDeliveryOptimizationPaths {
    param([string[]]$Paths)
    $bytes = [int64]0; $count = [int64]0
    foreach ($p in $Paths) {
        $s = Measure-CleanerDirectorySafe -Path $p
        $bytes += $s.Bytes; $count += $s.Count
    }
    return @{ Bytes = $bytes; Count = $count }
}

function Clean-CleanerDeliveryOptimizationCacheSafe {
    $doPaths = @(
        "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache",
        "$env:ProgramData\Microsoft\Windows\DeliveryOptimization\Cache"
    )
    $before = Measure-CleanerDeliveryOptimizationPaths -Paths $doPaths
    $usedStatusApi = $false
    if ($before.Bytes -eq 0 -and (Get-Command Get-DeliveryOptimizationStatus -ErrorAction SilentlyContinue)) {
        try {
            $doStatus = Get-DeliveryOptimizationStatus -WarningAction SilentlyContinue -ErrorAction SilentlyContinue
            if ($doStatus) {
                $measured = ($doStatus | Measure-Object -Property BytesTotal -Sum).Sum
                if ($measured -gt 0) {
                    $before = @{ Bytes = [int64]$measured; Count = [int64]($doStatus | Measure-Object).Count }
                    $usedStatusApi = $true
                }
            }
        } catch {}
    }
    if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) {
        Delete-DeliveryOptimizationCache -Force -WarningAction SilentlyContinue -ErrorAction SilentlyContinue
    }
    if ($usedStatusApi) {
        $script:CleanTotalBytesReclaimed += $before.Bytes
        $script:CleanTotalFilesRemoved += $before.Count
    } else {
        $after = Measure-CleanerDeliveryOptimizationPaths -Paths $doPaths
        $script:CleanTotalBytesReclaimed += [math]::Max([int64]0, ($before.Bytes - $after.Bytes))
        $script:CleanTotalFilesRemoved += [math]::Max([int64]0, ($before.Count - $after.Count))
        if ($after.Count -gt 0) { $script:CleanTotalFilesSkipped += $after.Count }
    }
}

function Clean-CleanerDirectorySafe {
    param([string]$Path, [int]$MinAgeHours = 0)
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path)) { return }
    $rootItem = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($null -eq $rootItem -or ($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return }
    $protectedPaths = Get-CleanerProtectedWinXPaths
    $cutoff = (Get-Date).AddHours(-$MinAgeHours)
    $stack = New-Object System.Collections.Generic.Stack[string]
    $dirsToCheck = New-Object System.Collections.Generic.List[string]
    $stack.Push($Path)
    while ($stack.Count -gt 0) {
        $current = $stack.Pop()
        if (Test-CleanerProtectedWinXPath -CandidatePath $current -ProtectedPaths $protectedPaths) { continue }
        Get-ChildItem -LiteralPath $current -Force -ErrorAction SilentlyContinue | ForEach-Object {
            if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                if (Test-CleanerProtectedWinXPath -CandidatePath $_.FullName -ProtectedPaths $protectedPaths) { return }
                if ($_.PSIsContainer) {
                    $stack.Push($_.FullName); $dirsToCheck.Add($_.FullName)
                } elseif ($MinAgeHours -eq 0 -or $_.LastWriteTime -le $cutoff) {
                    $targetPath = $_.FullName; $targetSize = [int64]$_.Length
                    Remove-Item -LiteralPath $targetPath -Force -ErrorAction SilentlyContinue
                    if (-not (Test-Path -LiteralPath $targetPath)) {
                        $script:CleanTotalBytesReclaimed += $targetSize; $script:CleanTotalFilesRemoved += 1
                    } else { $script:CleanTotalFilesSkipped += 1 }
                }
            }
        }
    }
    if ($dirsToCheck.Count -gt 0) {
        $dirsToCheck | Sort-Object { $_.Length } -Descending | ForEach-Object {
            if (-not (Test-CleanerProtectedWinXPath -CandidatePath $_ -ProtectedPaths $protectedPaths)) {
                if ((Get-ChildItem -LiteralPath $_ -Force -ErrorAction SilentlyContinue | Measure-Object).Count -eq 0) {
                    Remove-Item -LiteralPath $_ -Force -ErrorAction SilentlyContinue
                }
            }
        }
    }
}

function Clean-CleanerDirectoryList {
    param([string[]]$Paths, [int]$MinAgeHours = 0)
    foreach ($p in $Paths) { Clean-CleanerDirectorySafe -Path $p -MinAgeHours $MinAgeHours }
}

function Clean-CleanerPatternSafe {
    param([string]$Folder, [string]$Filter = '*', [int]$MinAgeHours = 0)
    if ([string]::IsNullOrWhiteSpace($Folder) -or -not (Test-Path -LiteralPath $Folder)) { return }
    $cutoff = (Get-Date).AddHours(-$MinAgeHours)
    Get-ChildItem -LiteralPath $Folder -Filter $Filter -Force -File -ErrorAction SilentlyContinue | ForEach-Object {
        if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            if ($MinAgeHours -eq 0 -or $_.LastWriteTime -le $cutoff) {
                $targetPath = $_.FullName; $targetSize = [int64]$_.Length
                Remove-Item -LiteralPath $targetPath -Force -ErrorAction SilentlyContinue
                if (-not (Test-Path -LiteralPath $targetPath)) {
                    $script:CleanTotalBytesReclaimed += $targetSize; $script:CleanTotalFilesRemoved += 1
                } else { $script:CleanTotalFilesSkipped += 1 }
            }
        }
    }
}

function Remove-CleanerFileSafe {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
        if ($item) {
            $targetSize = [int64]$item.Length
            Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $Path)) {
                $script:CleanTotalBytesReclaimed += $targetSize; $script:CleanTotalFilesRemoved += 1
            } else { $script:CleanTotalFilesSkipped += 1 }
        }
    }
}

function Clean-CleanerBrowserCache {
    param([string]$BasePath)
    if (-not (Test-Path -LiteralPath $BasePath)) { return }
    $cacheDirs = @('Cache', 'Code Cache', 'GPUCache', 'GrShaderCache', 'ShaderCache', 'DawnGraphiteCache', 'DawnWebGPUCache')
    Get-ChildItem -LiteralPath $BasePath -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($sub in $cacheDirs) { Clean-CleanerDirectorySafe -Path (Join-Path $_.FullName $sub) }
    }
}

function Stop-CleanerServiceSafely {
    param([string[]]$Names)
    foreach ($n in $Names) { Stop-Service -Name $n -Force -ErrorAction SilentlyContinue }
}

function Start-CleanerServiceSafely {
    param([string[]]$Names)
    foreach ($n in $Names) { Start-Service -Name $n -ErrorAction SilentlyContinue }
}

function Get-CleanerModulesCatalog {
    $actions = @{
        'sys-user-temp'                = { Clean-CleanerDirectorySafe -Path $env:TEMP -MinAgeHours 2; Clean-CleanerDirectorySafe -Path "$env:SystemRoot\Temp" -MinAgeHours 2 }
        'sys-windows-update'           = { Stop-CleanerServiceSafely -Names @('wuauserv', 'bits'); Clean-CleanerDirectorySafe -Path "$env:SystemRoot\SoftwareDistribution\Download"; Start-CleanerServiceSafely -Names @('bits', 'wuauserv') }
        'sys-delivery-opt'             = { Clean-CleanerDeliveryOptimizationCacheSafe }
        'sys-shader-cache'             = { Clean-CleanerDirectoryList -Paths @("$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache", "$env:LOCALAPPDATA\Intel\ShaderCache") }
        'sys-wer-dumps'                = { Clean-CleanerDirectoryList -Paths @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:SystemRoot\Minidump"); Remove-CleanerFileSafe -Path "$env:SystemRoot\MEMORY.DMP" }
        'sys-thumb-icon-cache'         = { Clean-CleanerPatternSafe -Folder "$env:LOCALAPPDATA\Microsoft\Windows\Explorer" -Filter 'thumbcache_*.db' }
        'sys-prefetch-logs'            = { Clean-CleanerDirectorySafe -Path "$env:SystemRoot\Prefetch" -MinAgeHours 336; Clean-CleanerPatternSafe -Folder "$env:SystemRoot\Logs\CBS" -Filter '*.log' }
        'sys-winsxs-dism'              = {
            Write-CleanerLog '    [INFO] Running DISM Component Cleanup (please wait 1-2 minutes)...' 'Yellow'
            $dismProc = Start-Process -FilePath 'Dism.exe' -ArgumentList '/Online /Cleanup-Image /StartComponentCleanup' -Wait -NoNewWindow -PassThru
            if ($dismProc -and $dismProc.ExitCode -ne 0) {
                Write-CleanerLog ("    [WARN] DISM returned exit code {0}." -f $dismProc.ExitCode) 'Yellow'
            }
        }
        'sys-recycle-bin'              = { Clean-CleanerRecycleBinSafe }
        'app-edge-cache'               = { Warn-CleanerRunningProcesses -Names @('msedge'); Clean-CleanerBrowserCache -BasePath "$env:LOCALAPPDATA\Microsoft\Edge\User Data" }
        'app-chrome-brave-cache'       = { Warn-CleanerRunningProcesses -Names @('chrome', 'brave'); Clean-CleanerBrowserCache -BasePath "$env:LOCALAPPDATA\Google\Chrome\User Data"; Clean-CleanerBrowserCache -BasePath "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data" }
        'app-firefox-cache'            = {
            Warn-CleanerRunningProcesses -Names @('firefox')
            foreach ($profRoot in (Get-CleanerFirefoxProfileRoots)) {
                Get-ChildItem -LiteralPath $profRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                    Clean-CleanerDirectorySafe -Path (Join-Path $_.FullName 'cache2')
                }
            }
        }
        'app-discord-steam-spotify'    = {
            Warn-CleanerRunningProcesses -Names @('discord', 'spotify', 'steam')
            $steamRoot = Get-CleanerSteamRoot
            $targets = New-Object System.Collections.Generic.List[string]
            foreach ($dt in @("$env:APPDATA\discord\Cache", "$env:APPDATA\discord\Code Cache")) { [void]$targets.Add($dt) }
            foreach ($sp in (Get-CleanerSpotifyStorageDirs)) { [void]$targets.Add($sp) }
            if (-not [string]::IsNullOrWhiteSpace($steamRoot)) { [void]$targets.Add((Join-Path $steamRoot 'appcache\httpcache')) }
            Clean-CleanerDirectoryList -Paths ($targets.ToArray())
        }
        'app-vscode-cache'             = { Clean-CleanerDirectoryList -Paths @("$env:APPDATA\Code\Cache", "$env:APPDATA\Code\CachedData", "$env:APPDATA\Code\CachedExtensionVSIXs") }
        'maint-ssd-retrim'             = {
            if (Get-Command Optimize-Volume -ErrorAction SilentlyContinue) {
                Optimize-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -ReTrim -ErrorAction SilentlyContinue
            }
        }
        'priv-dns-mru'                 = {
            Clean-CleanerDirectorySafe -Path "$env:APPDATA\Microsoft\Windows\Recent"
            Clear-DnsClientCache
            if ((Get-Command Invoke-WPFUIThread -ErrorAction SilentlyContinue) -and (Get-Command Test-WinXUIAlive -ErrorAction SilentlyContinue) -and (Test-WinXUIAlive)) {
                Invoke-WPFUIThread -ScriptBlock {
                    try {
                        Add-Type -AssemblyName PresentationCore -ErrorAction SilentlyContinue
                        [System.Windows.Clipboard]::Clear()
                    } catch { }
                }
            } elseif ([System.Threading.Thread]::CurrentThread.GetApartmentState() -eq [System.Threading.ApartmentState]::STA) {
                try {
                    Add-Type -AssemblyName PresentationCore -ErrorAction SilentlyContinue
                    [System.Windows.Clipboard]::Clear()
                } catch { }
            } else {
                try { & cmd.exe /c "echo off | clip" 2>$null | Out-Null } catch { }
            }
        }
    }

    if ($sync -and $sync.configs -and $sync.configs.cleaner) {
        $loaded = [System.Collections.Generic.List[object]]::new()
        foreach ($item in @($sync.configs.cleaner)) {
            if ($null -eq $item -or [string]::IsNullOrWhiteSpace([string]$item.id)) { continue }
            $id = [string]$item.id
            if (-not $actions.ContainsKey($id)) { continue }
            $loaded.Add(@{
                Id             = $id
                Index          = [int]$item.index
                Category       = [string]$item.category
                StudioCategory = [string]$item.studioCategory
                Title          = [string]$item.title
                Safety         = [string]$item.safety
                SafetyLabel    = [string]$item.safetyLabel
                Presets        = @($item.presets | ForEach-Object { [string]$_ })
                Estimated      = [string]$item.estimated
                TargetPreview  = [string]$item.targetPreview
                RequiresAdmin  = [bool]$item.requiresAdmin
                DefaultChecked = [bool]$item.defaultChecked
                Action         = $actions[$id]
            })
        }
        if ($loaded.Count -gt 0) {
            return $loaded.ToArray()
        }
    }

    return @(
        @{ Id = 'sys-user-temp'; Index = 1; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'User & Windows Temporary Files'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.45 GB'; TargetPreview = '%TEMP%\* | C:\Windows\Temp\*'; RequiresAdmin = $true; DefaultChecked = $true; Action = $actions['sys-user-temp'] },
        @{ Id = 'sys-windows-update'; Index = 2; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Windows Update Download Cache'; Safety = 'MODERATE'; SafetyLabel = 'Moderate'; Presets = @('deep-system'); Estimated = '~2.78 GB'; TargetPreview = 'C:\Windows\SoftwareDistribution\Download\*'; RequiresAdmin = $true; DefaultChecked = $false; Action = $actions['sys-windows-update'] },
        @{ Id = 'sys-delivery-opt'; Index = 3; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Delivery Optimization Cache'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.88 GB'; TargetPreview = 'C:\Windows\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache'; RequiresAdmin = $true; DefaultChecked = $true; Action = $actions['sys-delivery-opt'] },
        @{ Id = 'sys-shader-cache'; Index = 4; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'DirectX, NVIDIA, AMD & Intel Shader Cache'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.12 GB'; TargetPreview = '%LOCALAPPDATA%\D3DSCache\* | %LOCALAPPDATA%\NVIDIA\DXCache\*'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['sys-shader-cache'] },
        @{ Id = 'sys-wer-dumps'; Index = 5; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Windows Error Reports (WER) & Crash Minidumps'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~640 MB'; TargetPreview = 'C:\ProgramData\Microsoft\Windows\WER\ReportArchive\* | C:\ProgramData\Microsoft\Windows\WER\ReportQueue\*'; RequiresAdmin = $true; DefaultChecked = $true; Action = $actions['sys-wer-dumps'] },
        @{ Id = 'sys-thumb-icon-cache'; Index = 6; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Explorer Thumbnail & Icon Cache'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system'); Estimated = '~320 MB'; TargetPreview = '%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['sys-thumb-icon-cache'] },
        @{ Id = 'sys-prefetch-logs'; Index = 7; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Stale Prefetch (>14 Days) & CBS Logs'; Safety = 'MODERATE'; SafetyLabel = 'Moderate'; Presets = @('deep-system'); Estimated = '~480 MB'; TargetPreview = 'C:\Windows\Prefetch\*.pf (>14 days) | C:\Windows\Logs\CBS\*.log'; RequiresAdmin = $true; DefaultChecked = $false; Action = $actions['sys-prefetch-logs'] },
        @{ Id = 'sys-winsxs-dism'; Index = 8; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'WinSxS Component Store (DISM Cleanup)'; Safety = 'MODERATE'; SafetyLabel = 'Moderate'; Presets = @('deep-system'); Estimated = '~3.52 GB'; TargetPreview = 'C:\Windows\WinSxS (Component Store)'; RequiresAdmin = $true; DefaultChecked = $false; Action = $actions['sys-winsxs-dism'] },
        @{ Id = 'sys-recycle-bin'; Index = 9; Category = 'Cache & System Cleaner'; StudioCategory = 'system'; Title = 'Empty Recycle Bin Across All Drives'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.17 GB'; TargetPreview = 'C:\$Recycle.Bin | D:\$Recycle.Bin'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['sys-recycle-bin'] },
        @{ Id = 'app-edge-cache'; Index = 10; Category = 'Cache & System Cleaner'; StudioCategory = 'browsers'; Title = 'Microsoft Edge Cache (Sign-Ins Kept)'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~890 MB'; TargetPreview = '%LOCALAPPDATA%\Microsoft\Edge\User Data\Default\Cache\* | Code Cache\*'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['app-edge-cache'] },
        @{ Id = 'app-chrome-brave-cache'; Index = 11; Category = 'Cache & System Cleaner'; StudioCategory = 'browsers'; Title = 'Google Chrome & Brave Cache (Sign-Ins Kept)'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.31 GB'; TargetPreview = '%LOCALAPPDATA%\Google\Chrome\User Data\*\Cache\* | Brave-Browser\*\Cache\*'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['app-chrome-brave-cache'] },
        @{ Id = 'app-firefox-cache'; Index = 12; Category = 'Cache & System Cleaner'; StudioCategory = 'browsers'; Title = 'Mozilla Firefox Cache2'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system'); Estimated = '~540 MB'; TargetPreview = '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*\cache2\*'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['app-firefox-cache'] },
        @{ Id = 'app-discord-steam-spotify'; Index = 13; Category = 'Cache & System Cleaner'; StudioCategory = 'browsers'; Title = 'Discord, Spotify & Steam App Cache'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'deep-system', 'gaming-fps'); Estimated = '~1.64 GB'; TargetPreview = '%APPDATA%\discord\Cache\* | Spotify\Storage | Steam\appcache\httpcache'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['app-discord-steam-spotify'] },
        @{ Id = 'app-vscode-cache'; Index = 14; Category = 'Cache & System Cleaner'; StudioCategory = 'browsers'; Title = 'VS Code & Electron Cache'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('deep-system'); Estimated = '~710 MB'; TargetPreview = '%APPDATA%\Code\Cache\* | %APPDATA%\Code\CachedData\*'; RequiresAdmin = $false; DefaultChecked = $false; Action = $actions['app-vscode-cache'] },
        @{ Id = 'maint-ssd-retrim'; Index = 15; Category = 'Cache & System Cleaner'; StudioCategory = 'maintenance'; Title = 'NVMe/SATA SSD Optimization & ReTrim'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('deep-system', 'gaming-fps'); Estimated = 'Optimize'; TargetPreview = 'System Drive (Optimize-Volume -ReTrim)'; RequiresAdmin = $true; DefaultChecked = $false; Action = $actions['maint-ssd-retrim'] },
        @{ Id = 'priv-dns-mru'; Index = 16; Category = 'Privacy & Recent Files'; StudioCategory = 'privacy'; Title = 'Flush DNS, Clipboard & Recent Files History'; Safety = 'SAFE'; SafetyLabel = 'Safe'; Presets = @('safe-daily', 'privacy-debloat', 'gaming-fps'); Estimated = '~45 MB'; TargetPreview = '%APPDATA%\Microsoft\Windows\Recent\* | DNS Cache | Clipboard'; RequiresAdmin = $false; DefaultChecked = $true; Action = $actions['priv-dns-mru'] }
    )
}

function Invoke-CleanerSelectedModules {
    param([array]$SelectedModules)
    $script:CleanTotalBytesReclaimed = [int64]0
    $script:CleanTotalFilesRemoved = [int64]0
    $script:CleanTotalFilesSkipped = [int64]0
    $totalCount = $SelectedModules.Count
    if ($totalCount -eq 0) {
        Write-CleanerLog '[INFO] No modules selected to run.' 'Yellow'
        return
    }
    $stepIdx = 0
    foreach ($mod in $SelectedModules) {
        $stepIdx += 1
        Write-CleanerStepHeader -Index $stepIdx -Total $totalCount -Title $mod.Title
        try {
            & $mod.Action
            Write-CleanerLog '    [OK] Completed.' 'Green'
        } catch {
            Write-CleanerLog ("    [WARN] Partially skipped: {0}" -f $_.Exception.Message) 'Yellow'
        }
    }
    $reclaimedGb = [math]::Round(($script:CleanTotalBytesReclaimed / 1GB), 2)
    $reclaimedMb = [math]::Round(($script:CleanTotalBytesReclaimed / 1MB), 1)
    Write-CleanerLog '============================================================' 'Cyan'
    Write-CleanerLog ("  DONE! Total files removed : {0}" -f $script:CleanTotalFilesRemoved) 'White'
    if ($script:CleanTotalFilesSkipped -gt 0) {
        Write-CleanerLog ("  Locked / skipped files    : {0}" -f $script:CleanTotalFilesSkipped) 'Yellow'
    }
    Write-CleanerLog ("  Space reclaimed           : {0} MB ({1} GB)" -f $reclaimedMb, $reclaimedGb) 'Green'
    Write-CleanerLog '============================================================' 'Cyan'
}
function Measure-CleanerBrowserCacheSafe {
    param([string]$BasePath)
    $bytes = [int64]0
    if (-not (Test-Path -LiteralPath $BasePath)) { return $bytes }
    $cacheDirs = @('Cache', 'Code Cache', 'GPUCache', 'GrShaderCache', 'ShaderCache', 'DawnGraphiteCache', 'DawnWebGPUCache')
    Get-ChildItem -LiteralPath $BasePath -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            foreach ($sub in $cacheDirs) {
                $s = Measure-CleanerDirectorySafe -Path (Join-Path $_.FullName $sub)
                $bytes += $s.Bytes
            }
        }
    }
    return $bytes
}

function Measure-CleanerPatternTopFilesSafe {
    param([string]$Folder, [string]$Filter = '*', [int]$MinAgeHours = 0)
    $bytes = [int64]0
    if ([string]::IsNullOrWhiteSpace($Folder) -or -not (Test-Path -LiteralPath $Folder)) { return $bytes }
    $cutoff = (Get-Date).AddHours(-$MinAgeHours)
    Get-ChildItem -LiteralPath $Folder -Filter $Filter -Force -File -ErrorAction SilentlyContinue | ForEach-Object {
        if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            if ($MinAgeHours -eq 0 -or $_.LastWriteTime -le $cutoff) { $bytes += [int64]$_.Length }
        }
    }
    return $bytes
}

function Get-CleanerModuleLiveStatus {
    param($Mod)
    try {
        switch ($Mod.Id) {
            'sys-user-temp' {
                $targets = @($env:TEMP, "$env:SystemRoot\Temp"); $anyExists = $false; $bytes = [int64]0
                foreach ($p in $targets) {
                    if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p)) { $anyExists = $true; $bytes += (Measure-CleanerDirectorySafe -Path $p -MinAgeHours 2).Bytes }
                }
                if (-not $anyExists) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-windows-update' {
                $p = "$env:SystemRoot\SoftwareDistribution\Download"
                if (-not (Test-Path -LiteralPath $p)) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                $bytes = (Measure-CleanerDirectorySafe -Path $p).Bytes
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-delivery-opt' {
                $doPaths = @("$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache", "$env:ProgramData\Microsoft\Windows\DeliveryOptimization\Cache")
                $anyExists = $false
                foreach ($p in $doPaths) { if (Test-Path -LiteralPath $p) { $anyExists = $true } }
                $bytes = (Measure-CleanerDeliveryOptimizationPaths -Paths $doPaths).Bytes
                if ($bytes -eq 0 -and (Get-Command Get-DeliveryOptimizationStatus -ErrorAction SilentlyContinue)) {
                    try {
                        $doStatus = Get-DeliveryOptimizationStatus -WarningAction SilentlyContinue -ErrorAction SilentlyContinue
                        if ($doStatus) {
                            $measured = ($doStatus | Measure-Object -Property BytesTotal -Sum).Sum
                            if ($measured -gt 0) { $bytes = [int64]$measured; $anyExists = $true }
                        }
                    } catch {}
                }
                if (-not $anyExists) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO CACHE]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-shader-cache' {
                $paths = @("$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache", "$env:LOCALAPPDATA\AMD\OglCache", "$env:LOCALAPPDATA\AMD\VkCache", "$env:LOCALAPPDATA\Intel\ShaderCache")
                $anyExists = $false; $bytes = [int64]0
                foreach ($p in $paths) { if (Test-Path -LiteralPath $p) { $anyExists = $true; $bytes += (Measure-CleanerDirectorySafe -Path $p).Bytes } }
                if (-not $anyExists) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO CACHE]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-wer-dumps' {
                $dirs = @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue", "$env:SystemRoot\Minidump")
                $dmpFile = "$env:SystemRoot\MEMORY.DMP"; $anyExists = $false; $bytes = [int64]0
                foreach ($p in $dirs) { if (Test-Path -LiteralPath $p) { $anyExists = $true; $bytes += (Measure-CleanerDirectorySafe -Path $p).Bytes } }
                if (Test-Path -LiteralPath $dmpFile -PathType Leaf) {
                    $anyExists = $true; $f = Get-Item -LiteralPath $dmpFile -Force -ErrorAction SilentlyContinue
                    if ($f) { $bytes += [int64]$f.Length }
                }
                if (-not $anyExists) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-thumb-icon-cache' {
                $p = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
                if (-not (Test-Path -LiteralPath $p)) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                $bytes = Measure-CleanerPatternTopFilesSafe -Folder $p -Filter 'thumbcache_*.db'
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-prefetch-logs' {
                $prefetch = "$env:SystemRoot\Prefetch"; $cbs = "$env:SystemRoot\Logs\CBS"; $anyExists = $false; $bytes = [int64]0
                if (Test-Path -LiteralPath $prefetch) { $anyExists = $true; $bytes += (Measure-CleanerDirectorySafe -Path $prefetch -MinAgeHours 336).Bytes }
                if (Test-Path -LiteralPath $cbs) { $anyExists = $true; $bytes += Measure-CleanerPatternTopFilesSafe -Folder $cbs -Filter '*.log' }
                if (-not $anyExists) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'sys-winsxs-dism' { return @{ Available = $true; StatusText = 'DISM Official Cleanup'; BadgeText = ''; Bytes = [int64]0 } }
            'sys-recycle-bin' {
                try {
                    $shell = New-Object -ComObject Shell.Application
                    $rbStats = Get-CleanerShellFolderStats -Folder $shell.NameSpace(0x0a)
                    return @{ Available = $true; StatusText = (Format-CleanerByteSize $rbStats.Bytes); BadgeText = ''; Bytes = $rbStats.Bytes }
                } catch { return @{ Available = $true; StatusText = '0 MB'; BadgeText = ''; Bytes = [int64]0 } }
            }
            'app-edge-cache' {
                $base = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
                $edgeExe = (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" -PathType Leaf)) -or
                           ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" -PathType Leaf)) -or
                           (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe')
                $hasProfile = (Test-Path -LiteralPath $base) -and ((Test-Path -LiteralPath "$base\Default") -or (Test-Path -LiteralPath "$base\Local State"))
                if (-not $edgeExe -and -not $hasProfile) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NOT INSTALLED]'; Bytes = [int64]0 } }
                $bytes = Measure-CleanerBrowserCacheSafe -BasePath $base
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'app-chrome-brave-cache' {
                $chromeInstalled = ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" -PathType Leaf)) -or
                                   (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe" -PathType Leaf)) -or
                                   (Test-Path -LiteralPath "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe" -PathType Leaf) -or
                                   (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe') -or
                                   (Test-Path -LiteralPath "$env:LOCALAPPDATA\Google\Chrome\User Data\Default")
                $braveInstalled = ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe" -PathType Leaf)) -or
                                  (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe" -PathType Leaf)) -or
                                  (Test-Path -LiteralPath "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe" -PathType Leaf) -or
                                  (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\brave.exe') -or
                                  (Test-Path -LiteralPath "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default")
                $browserChecks = @(
                    @{ Name = 'Chrome'; Base = "$env:LOCALAPPDATA\Google\Chrome\User Data"; Present = $chromeInstalled },
                    @{ Name = 'Brave';  Base = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"; Present = $braveInstalled }
                )
                $installedNames = New-Object System.Collections.Generic.List[string]; $bytes = [int64]0
                foreach ($b in $browserChecks) {
                    if ($b.Present) {
                        $installedNames.Add($b.Name) | Out-Null
                        if (Test-Path -LiteralPath $b.Base) { $bytes += Measure-CleanerBrowserCacheSafe -BasePath $b.Base }
                    }
                }
                if ($installedNames.Count -eq 0) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NOT INSTALLED]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = ("{0} - {1}" -f ($installedNames -join ', '), (Format-CleanerByteSize $bytes)); BadgeText = ''; Bytes = $bytes }
            }
            'app-firefox-cache' {
                $profRoots = @(Get-CleanerFirefoxProfileRoots)
                $profDirs = New-Object System.Collections.Generic.List[string]
                foreach ($pr in $profRoots) {
                    Get-ChildItem -LiteralPath $pr -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                        if (-not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                            [void]$profDirs.Add($_.FullName)
                        }
                    }
                }
                if ($profDirs.Count -eq 0) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NOT INSTALLED]'; Bytes = [int64]0 } }
                $bytes = [int64]0
                foreach ($pd in $profDirs) {
                    $bytes += (Measure-CleanerDirectorySafe -Path (Join-Path $pd 'cache2')).Bytes
                }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'app-discord-steam-spotify' {
                $steamRoot = Get-CleanerSteamRoot
                $discordPresent = (Test-Path -LiteralPath "$env:LOCALAPPDATA\Discord\Update.exe" -PathType Leaf) -or
                                  (Test-Path -LiteralPath "$env:APPDATA\discord\settings.json" -PathType Leaf) -or
                                  (Test-Path -LiteralPath "$env:APPDATA\discord\Cache" -PathType Container)
                $spotifyDirs = @(Get-CleanerSpotifyStorageDirs)
                $spotifyPresent = ($spotifyDirs.Count -gt 0)
                if (-not $spotifyPresent -and (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) {
                    try { $spotifyPresent = [bool](Get-AppxPackage -Name 'SpotifyAB.SpotifyMusic' -ErrorAction SilentlyContinue) } catch { }
                }
                $installedNames = New-Object System.Collections.Generic.List[string]; $bytes = [int64]0
                if ($discordPresent) {
                    [void]$installedNames.Add('Discord')
                    foreach ($t in @("$env:APPDATA\discord\Cache", "$env:APPDATA\discord\Code Cache")) { $bytes += (Measure-CleanerDirectorySafe -Path $t).Bytes }
                }
                if ($spotifyPresent) {
                    [void]$installedNames.Add('Spotify')
                    foreach ($t in $spotifyDirs) { $bytes += (Measure-CleanerDirectorySafe -Path $t).Bytes }
                }
                if (-not [string]::IsNullOrWhiteSpace($steamRoot)) {
                    [void]$installedNames.Add('Steam')
                    $bytes += (Measure-CleanerDirectorySafe -Path (Join-Path $steamRoot 'appcache\httpcache')).Bytes
                }
                if ($installedNames.Count -eq 0) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NOT INSTALLED]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = ("{0} - {1}" -f ($installedNames -join ', '), (Format-CleanerByteSize $bytes)); BadgeText = ''; Bytes = $bytes }
            }
            'app-vscode-cache' {
                $vscodeInstalled = (Test-Path -LiteralPath "$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe" -PathType Leaf) -or
                                   ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\Microsoft VS Code\Code.exe" -PathType Leaf)) -or
                                   (Test-Path -LiteralPath "$env:APPDATA\Code\User\settings.json" -PathType Leaf) -or
                                   (Test-Path -LiteralPath "$env:APPDATA\Code\Cache" -PathType Container)
                if (-not $vscodeInstalled) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NOT INSTALLED]'; Bytes = [int64]0 } }
                $bytes = [int64]0
                foreach ($t in @("$env:APPDATA\Code\Cache", "$env:APPDATA\Code\CachedData", "$env:APPDATA\Code\CachedExtensionVSIXs")) {
                    $bytes += (Measure-CleanerDirectorySafe -Path $t).Bytes
                }
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'priv-dns-mru' {
                $p = "$env:APPDATA\Microsoft\Windows\Recent"
                if (-not (Test-Path -LiteralPath $p)) { return @{ Available = $false; StatusText = 'Not Installed'; BadgeText = '[NO TARGET]'; Bytes = [int64]0 } }
                $bytes = (Measure-CleanerDirectorySafe -Path $p).Bytes
                return @{ Available = $true; StatusText = (Format-CleanerByteSize $bytes); BadgeText = ''; Bytes = $bytes }
            }
            'maint-ssd-retrim' {
                $allDisks = @()
                try { $allDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue) } catch { $allDisks = @() }
                if ($allDisks.Count -eq 0) {
                    try { $allDisks = @(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_PhysicalDisk -ErrorAction SilentlyContinue) } catch { $allDisks = @() }
                }
                $ssdDisks = @($allDisks | Where-Object {
                    $_.MediaType -in @('SSD', 4) -or
                    $_.BusType -in @('NVMe', 17) -or
                    ($_.SpindleSpeed -eq 0 -and $_.MediaType -notin @('HDD', 3) -and $_.BusType -notin @('USB', 7))
                })
                $isSsd = $false
                if ($ssdDisks.Count -gt 0) {
                    $sysLetter = $env:SystemDrive.TrimEnd(':')
                    $part = Get-Partition -DriveLetter $sysLetter -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($part) {
                        $sysDisk = $allDisks | Where-Object { [string]$_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
                        if ($sysDisk) {
                            $isSsd = ($sysDisk.MediaType -in @('SSD', 4) -or $sysDisk.BusType -in @('NVMe', 17) -or ($sysDisk.SpindleSpeed -eq 0 -and $sysDisk.MediaType -notin @('HDD', 3) -and $sysDisk.BusType -notin @('USB', 7)))
                        } else {
                            $isSsd = $true
                        }
                    } else {
                        $isSsd = $true
                    }
                }
                if (-not $isSsd) { return @{ Available = $false; StatusText = 'Not an SSD'; BadgeText = '[NO SSD]'; Bytes = [int64]0 } }
                return @{ Available = $true; StatusText = 'Ready for TRIM Optimization'; BadgeText = ''; Bytes = [int64]0 }
            }
            default { return @{ Available = $true; StatusText = $Mod.Estimated; BadgeText = ''; Bytes = [int64]0 } }
        }
    } catch {
        return @{ Available = $true; StatusText = $Mod.Estimated; BadgeText = ''; Bytes = [int64]0 }
    }
}

function Get-CleanerThemePalette {
    $pref = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { 'Auto' }
    $resolved = switch ($pref) {
        'Light' { 'light' }
        'Dark'  { 'dark' }
        default { if (Get-WinXToggleStatus WPFToggleDarkMode -BypassCache) { 'dark' } else { 'light' } }
    }
    if ($resolved -eq 'light') {
        return @{
            TextPrimary = '#18181B'; TextMuted = '#52525B'; Border = '#E4E4E7'
            BtnBg = '#F4F4F5'; BtnFg = '#18181B'; PrimaryBg = '#18181B'; PrimaryFg = '#FFFFFF'
            TabActiveBg = '#18181B'; TabActiveFg = '#FFFFFF'; TabIdleFg = '#52525B'
        }
    }
    return @{
        TextPrimary = '#FAFAFA'; TextMuted = '#A1A1AA'; Border = '#27272A'
        BtnBg = '#18181B'; BtnFg = '#FAFAFA'; PrimaryBg = '#FAFAFA'; PrimaryFg = '#09090B'
        TabActiveBg = '#FAFAFA'; TabActiveFg = '#09090B'; TabIdleFg = '#A1A1AA'
    }
}

function Update-CleanerPresetButtonsStyle {
    $cl = $sync.Cleaner
    if ($null -eq $cl) { return }
    $p = Get-CleanerThemePalette
    $conv = $cl.BrushConverter
    foreach ($pb in $cl.PresetButtons) {
        $isActive = ($pb.Id -eq $cl.ActivePresetId)
        $pb.Btn.Background  = $conv.ConvertFromString($(if ($isActive) { $p.PrimaryBg } else { $p.BtnBg }))
        $pb.Btn.Foreground  = $conv.ConvertFromString($(if ($isActive) { $p.PrimaryFg } else { $p.BtnFg }))
        $pb.Btn.BorderBrush = $conv.ConvertFromString($(if ($isActive) { $p.PrimaryBg } else { $p.Border }))
    }
}

function Get-CleanerRowToolTipText {
    param($Mod, [string]$StatusText)
    $st = if ([string]::IsNullOrWhiteSpace($StatusText)) { [string]$Mod.Estimated } else { $StatusText }
    return "$($Mod.Title)`nStatus: $st`n`nTarget: $($Mod.TargetPreview)`nModule ID: $($Mod.Id)"
}

function Update-CleanerRowToolTip {
    param($Entry)
    if ($null -eq $Entry) { return }
    $tip = Get-CleanerRowToolTipText -Mod $Entry.Module -StatusText $Entry.StatusText
    if ($Entry.Row) { $Entry.Row.ToolTip = $null }
    if ($Entry.InfoStack) { $Entry.InfoStack.ToolTip = $null }
    if ($Entry.CheckBox) { $Entry.CheckBox.ToolTip = $null }
    if ($Entry.TitleLine) { $Entry.TitleLine.ToolTip = $tip }
}

function Resolve-CleanerMatchingPreset {
    $cl = $sync.Cleaner
    $checkedSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $cl.ModuleCheckboxes) {
        if ($entry.CheckBox.IsChecked -eq $true) { $checkedSet.Add([string]$entry.Module.Id) | Out-Null }
    }
    if ($checkedSet.Count -eq 0) { return $null }
    foreach ($pb in $cl.PresetButtons) {
        $allMatch = $true
        foreach ($entry in $cl.ModuleCheckboxes) {
            $shouldBeChecked = ($entry.Available -and ($entry.Module.Presets -contains $pb.Id))
            if ($shouldBeChecked -ne ($checkedSet.Contains([string]$entry.Module.Id))) { $allMatch = $false; break }
        }
        if ($allMatch) { return $pb }
    }
    return $null
}

function Update-CleanerSelectionStats {
    $cl = $sync.Cleaner
    $checkedEntries = @($cl.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true })
    $checkedCount = $checkedEntries.Count
    $selectedBytes = [int64]0
    foreach ($e in $checkedEntries) { $selectedBytes += [int64]$e.Bytes }
    $summaryText = ("{0} modules - {1}" -f $checkedCount, (Format-CleanerByteSize $selectedBytes))
    if ($null -ne $sync.CleanTxtSelectionSummary) { $sync.CleanTxtSelectionSummary.Text = $summaryText }
    if ($null -ne $sync.CleanTxtExplorerCount) { $sync.CleanTxtExplorerCount.Text = ("{0}/{1} modules selected" -f $checkedCount, $cl.ModuleCheckboxes.Count) }
    if ($null -ne $sync.CleanBtnRun) { $sync.CleanBtnRun.IsEnabled = ($checkedCount -gt 0) -and (-not $cl.IsExecuting) }
}

function Apply-CleanerCategoryFilter {
    param([string]$CatMode = '')
    $cl = $sync.Cleaner
    if (-not [string]::IsNullOrWhiteSpace($CatMode)) { $cl.ActiveCatFilter = $CatMode }
    $p = Get-CleanerThemePalette
    $conv = $cl.BrushConverter
    $hideUnavailable = ($sync.CleanChkHideUnavailable.IsChecked -eq $true)
    $q = $sync.CleanTxtSearch.Text.Trim().ToLowerInvariant()

    foreach ($cbItem in $cl.CatButtons) {
        $isAct = ($cbItem.Cat -eq $cl.ActiveCatFilter)
        $cbItem.Btn.Background = if ($isAct) { $conv.ConvertFromString($p.TabActiveBg) } else { [System.Windows.Media.Brushes]::Transparent }
        $cbItem.Btn.Foreground = $conv.ConvertFromString($(if ($isAct) { $p.TabActiveFg } else { $p.TabIdleFg }))
    }

    $visibleCount = 0
    foreach ($entry in $cl.ModuleCheckboxes) {
        $catMatch = ($cl.ActiveCatFilter -eq 'all') -or ($entry.Module.StudioCategory -eq $cl.ActiveCatFilter)
        $availMatch = (-not $hideUnavailable) -or $entry.Available -or ($entry.CheckBox.IsChecked -eq $true)
        $queryMatch = [string]::IsNullOrEmpty($q) -or $entry.Module.Title.ToLowerInvariant().Contains($q) -or $entry.Module.TargetPreview.ToLowerInvariant().Contains($q)
        $show = $catMatch -and $availMatch -and $queryMatch
        $entry.Row.Visibility = if ($show) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        if ($show) { $visibleCount += 1 }
    }
    $sync.CleanTxtEmptyModules.Visibility = if ($visibleCount -eq 0) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
}

function Update-CleanerTheme {
    $cl = $sync.Cleaner
    if ($null -eq $cl) { return }
    $p = Get-CleanerThemePalette
    $conv = $cl.BrushConverter
    foreach ($cbItem in $cl.CatButtons) {
        $isAct = ($cbItem.Cat -eq $cl.ActiveCatFilter)
        $cbItem.Btn.Background = if ($isAct) { $conv.ConvertFromString($p.TabActiveBg) } else { [System.Windows.Media.Brushes]::Transparent }
        $cbItem.Btn.Foreground = $conv.ConvertFromString($(if ($isAct) { $p.TabActiveFg } else { $p.TabIdleFg }))
    }
    foreach ($entry in $cl.ModuleCheckboxes) {
        $entry.Row.BorderBrush       = $conv.ConvertFromString($p.Border)
        $entry.TitleLine.Foreground  = $conv.ConvertFromString($p.TextPrimary)
        if ($null -ne $entry.Sep2) { $entry.Sep2.Foreground = $conv.ConvertFromString($p.TextMuted) }
        $entry.StatusLine.Foreground = $conv.ConvertFromString($p.TextMuted)
        if ($null -ne $entry.CompatBadge) { $entry.CompatBadge.Foreground = $conv.ConvertFromString($p.TextMuted) }
    }
    Update-CleanerPresetButtonsStyle
}

function Apply-CleanerScanResultsToUi {
    param(
        [hashtable]$ScanMap,
        [switch]$PreserveSelection
    )
    $cl = $sync.Cleaner
    if ($null -eq $cl) { return }
    $cl.SuppressSelectionUpdate = $true
    try {
        foreach ($entry in $cl.ModuleCheckboxes) {
            $id = [string]$entry.Module.Id
            if ($ScanMap.ContainsKey($id)) {
                $status = $ScanMap[$id]
                $entry.Available       = [bool]$status.Available
                $entry.Bytes           = [int64]$status.Bytes
                $entry.StatusText      = [string]$status.StatusText
                $entry.StatusLine.Text = $entry.StatusText
                Update-CleanerRowToolTip -Entry $entry
                if ($entry.Available) {
                    $entry.CheckBox.IsEnabled = $true
                    $entry.Row.Opacity = 1.0
                    if ($null -ne $entry.CompatBadge) {
                        $entry.CompatBadge.Text = ''
                        $entry.CompatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                    }
                } else {
                    if (-not $PreserveSelection) { $entry.CheckBox.IsChecked = $false }
                    $entry.CheckBox.IsEnabled = $false
                    $entry.Row.Opacity = 0.48
                    if ($null -ne $entry.CompatBadge) {
                        $badgeTxt = if ($status.BadgeText -and -not [string]::IsNullOrWhiteSpace([string]$status.BadgeText)) { [string]$status.BadgeText } else { '[UNAVAILABLE]' }
                        $entry.CompatBadge.Text = $badgeTxt
                        $entry.CompatBadge.Visibility = [System.Windows.Visibility]::Visible
                    }
                }
            }
        }
    } finally {
        $cl.SuppressSelectionUpdate = $false
    }
    $availCount = 0
    $totalBytes = [int64]0
    foreach ($entry in $cl.ModuleCheckboxes) {
        if ($entry.Available) {
            $availCount++
            $totalBytes += [int64]$entry.Bytes
        }
    }
    if ($null -ne $sync.CleanTxtHeaderSubtitle) {
        $totalSizeLabel = Format-CleanerByteSize $totalBytes
        $scanTime = Get-Date -Format 'HH:mm:ss'
        $sync.CleanTxtHeaderSubtitle.Text = "AUTO-DETECT: $availCount/$($cl.ModuleCheckboxes.Count) targets active ($totalSizeLabel reclaimable) | Last scan: $scanTime | Press Refresh to rescan"
    }
    Apply-CleanerCategoryFilter
    Update-CleanerSelectionStats
}

function Invoke-CleanerScan {
    param(
        [switch]$PreserveSelection,
        [string]$AutoLoadProfilePath = ''
    )
    $cl = $sync.Cleaner
    if ($null -eq $cl -or $cl.IsExecuting) { return }
    $sync.CleanBtnRescan.IsEnabled = $false; $sync.CleanBtnSelectAll.IsEnabled = $false
    $sync.CleanBtnDeselectAll.IsEnabled = $false; $sync.CleanBtnRun.IsEnabled = $false

    $modsSnapshot = @($cl.Modules | ForEach-Object { @{ Id = $_.Id; Estimated = $_.Estimated } })
    if ($null -ne $sync.CleanTxtHeaderSubtitle) {
        $sync.CleanTxtHeaderSubtitle.Text = "AUTO-DETECT: Scanning $($modsSnapshot.Count) cache, browser, privacy & SSD maintenance targets..."
    }
    Start-WinXJob -Name "Cleaner: System Scan" -Description "Scanning cache, browser, privacy & maintenance targets" -QueueIfBusy -Parameters @{
        ModulesSnap         = $modsSnapshot
        PreserveSelection   = [bool]$PreserveSelection
        AutoLoadProfilePath = $AutoLoadProfilePath
    } -ScriptBlock {
        param($ModulesSnap, $PreserveSelection, $AutoLoadProfilePath)
        $scanMap = @{}
        $scanErr = $null
        try {
            $total = [Math]::Max(@($ModulesSnap).Count, 1)
            $idx = 0
            foreach ($m in $ModulesSnap) {
                $idx++
                Step-WinXJob -Status "Scanning $($m.Id) ($idx/$total)" -Percent ([int](($idx / $total) * 100))
                $scanMap[$m.Id] = Get-CleanerModuleLiveStatus -Mod $m
            }
        } catch {
            $scanErr = $_.Exception.Message
            Write-CleanerLog ("    [WARN] Scan interrupted: {0}" -f $scanErr) 'Yellow'
        } finally {
            Invoke-WPFUIThread -Parameters @{
                ScanMap             = $scanMap
                PreserveSelection   = $PreserveSelection
                AutoLoadProfilePath = $AutoLoadProfilePath
                ScanErr             = $scanErr
            } -ScriptBlock {
                param($ScanMap, $PreserveSelection, $AutoLoadProfilePath, $ScanErr)
                if (-not $sync.InitializedTabs["Cleaner"]) { return }
                try {
                    if ($ScanMap -and $ScanMap.Count -gt 0) {
                        Apply-CleanerScanResultsToUi -ScanMap $ScanMap -PreserveSelection:$PreserveSelection
                        if ($null -ne $sync.Cleaner.PendingImportModuleIds -and -not $PreserveSelection) {
                            $pendingIds = @($sync.Cleaner.PendingImportModuleIds)
                            $sync.Cleaner.PendingImportModuleIds = $null
                            Apply-CleanerProfileModuleIds -ModuleIds $pendingIds -SourceLabel 'Imported Full Profile'
                        } elseif (-not [string]::IsNullOrWhiteSpace($AutoLoadProfilePath) -and (Test-Path -LiteralPath $AutoLoadProfilePath -PathType Leaf)) {
                            Load-CleanerProfileJson -JsonPath $AutoLoadProfilePath
                        } elseif (-not $PreserveSelection) {
                            $sync.Cleaner.ActivePresetId = ''
                            if ($null -ne $sync.CleanTxtPresetDesc) {
                                $sync.CleanTxtPresetDesc.Text = 'Choose a preset or enable cleanup modules on the right.'
                            }
                            Update-CleanerPresetButtonsStyle
                        }
                    } elseif ($ScanErr -and $null -ne $sync.CleanTxtHeaderSubtitle) {
                        $sync.CleanTxtHeaderSubtitle.Text = "AUTO-DETECT: Scan failed ($ScanErr). Press Refresh to retry."
                    }
                } finally {
                    $sync.CleanBtnRescan.IsEnabled = $true; $sync.CleanBtnSelectAll.IsEnabled = $true
                    $sync.CleanBtnDeselectAll.IsEnabled = $true
                    Update-CleanerSelectionStats
                }
            }
        }
    }
}

function Select-CleanerPresetById {
    param([string]$PresetId, [string]$Desc)
    $cl = $sync.Cleaner
    $cl.ActivePresetId = $PresetId
    $sync.CleanTxtPresetDesc.Text = $Desc
    $cl.SuppressPresetReset = $true; $cl.SuppressSelectionUpdate = $true
    try {
        foreach ($entry in $cl.ModuleCheckboxes) {
            $entry.CheckBox.IsChecked = (($entry.Module.Presets -contains $PresetId) -and $entry.Available)
        }
    } finally { $cl.SuppressSelectionUpdate = $false; $cl.SuppressPresetReset = $false }
    Update-CleanerPresetButtonsStyle
    Update-CleanerSelectionStats
}

function Apply-CleanerProfileModuleIds {
    param(
        [string[]]$ModuleIds = @(),
        [string]$SourceLabel = 'Custom Profile'
    )
    $cl = $sync.Cleaner
    if ($null -eq $cl) { return }
    $idSet = @($ModuleIds | ForEach-Object { [string]$_ })
    $cl.SuppressPresetReset = $true; $cl.SuppressSelectionUpdate = $true
    try {
        foreach ($entry in $cl.ModuleCheckboxes) {
            $entry.CheckBox.IsChecked = (($idSet -contains $entry.Module.Id) -and $entry.Available)
        }
    } finally { $cl.SuppressSelectionUpdate = $false; $cl.SuppressPresetReset = $false }
    $matchedPb = Resolve-CleanerMatchingPreset
    if ($null -ne $matchedPb) {
        $cl.ActivePresetId = $matchedPb.Id; $sync.CleanTxtPresetDesc.Text = $matchedPb.Desc
    } else {
        $cl.ActivePresetId = 'custom'; $sync.CleanTxtPresetDesc.Text = ("Loaded profile: {0}" -f $SourceLabel)
    }
    Update-CleanerPresetButtonsStyle
    Update-CleanerSelectionStats
}

function Load-CleanerProfileJson {
    param([string]$JsonPath)
    if (-not (Test-Path -LiteralPath $JsonPath -PathType Leaf)) { return }
    try {
        $raw = [System.IO.File]::ReadAllText($JsonPath, [System.Text.Encoding]::UTF8)
        $data = $raw | ConvertFrom-Json
        if ($null -ne $data.enabledModuleIds) {
            Apply-CleanerProfileModuleIds -ModuleIds @($data.enabledModuleIds) -SourceLabel ([System.IO.Path]::GetFileName($JsonPath))
        }
    } catch {
        Write-CleanerLog ("[WARN] Failed to load JSON profile: {0}" -f $_.Exception.Message) 'Yellow'
    }
}

function Import-CleanerProfile {
    if ($sync.Cleaner -and $sync.Cleaner.IsExecuting) { return }
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'JSON Profile (*.json)|*.json'
    $dlg.InitialDirectory = $sync.winxdir
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -eq $true) {
        Load-CleanerProfileJson -JsonPath $dlg.FileName
        Show-WinXMessage -Message "Imported Cleaner profile from:`n$($dlg.FileName)" -Title 'Cleaner Profile Imported' -Button 'OK' -Icon 'Information' | Out-Null
    }
}

function Export-CleanerProfile {
    $cl = $sync.Cleaner
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'JSON Profile (*.json)|*.json'
    $dlg.FileName = 'winx-cleaner-custom.json'
    $dlg.InitialDirectory = $sync.winxdir
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -eq $true) {
        try {
            $enabledIds = @($cl.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true } | ForEach-Object { $_.Module.Id })
            $prefTheme = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { 'Auto' }
            $payload = [ordered]@{
                version          = 1
                exportedAt       = (Get-Date).ToUniversalTime().ToString('o')
                enabledModuleIds = $enabledIds
                customRules      = @()
                options          = [ordered]@{
                    createRestorePoint = $false
                    writePortableLog   = $true
                    autoElevateUac     = $true
                    pauseAtEnd         = $true
                    defaultTheme       = $prefTheme
                }
            } | ConvertTo-Json -Depth 5
            [System.IO.File]::WriteAllText($dlg.FileName, $payload, [System.Text.UTF8Encoding]::new($false))
            Write-CleanerLog ("[OK] Profile saved to: {0}" -f $dlg.FileName) 'Green'
            Show-WinXMessage -Message "Exported $($enabledIds.Count) Cleaner module(s).`n`nSaved to: $($dlg.FileName)" -Title 'Cleaner Profile Exported' -Button 'OK' -Icon 'Information' | Out-Null
        } catch {
            $err = "Failed to export Cleaner profile: $($_.Exception.Message)"
            Write-CleanerLog ("[ERROR] {0}" -f $err) 'Red'
            Show-WinXMessage -Message $err -Title 'Export Error' -Button 'OK' -Icon 'Error' | Out-Null
        }
    }
}

function Set-CleanerUiBusyState {
    param([bool]$Busy)
    $cl = $sync.Cleaner
    if ($null -eq $cl) { return }
    $cl.IsExecuting = $Busy
    $enabled = (-not $Busy)
    $sync.CleanBtnRescan.IsEnabled = $enabled; $sync.CleanBtnSelectAll.IsEnabled = $enabled
    $sync.CleanBtnDeselectAll.IsEnabled = $enabled
    if ($null -ne $sync.CleanBtnOpenRestoreTab) { $sync.CleanBtnOpenRestoreTab.IsEnabled = $enabled }
    foreach ($pb in $cl.PresetButtons) { $pb.Btn.IsEnabled = $enabled }
    foreach ($entry in $cl.ModuleCheckboxes) { $entry.CheckBox.IsEnabled = ($enabled -and [bool]$entry.Available) }
    if ($Busy) {
        $sync.CleanBtnRun.IsEnabled = $false
        $sync.CleanBtnRun.Content = 'Running in PowerShell...'
        $sync.CleanRunningBanner.Visibility = [System.Windows.Visibility]::Visible
        $sync.CleanProgressBar.Visibility = [System.Windows.Visibility]::Visible
    } else {
        $sync.CleanRunningBanner.Visibility = [System.Windows.Visibility]::Collapsed
        $sync.CleanProgressBar.Visibility = [System.Windows.Visibility]::Collapsed
        if ($null -ne $sync.CleanBannerLogoGrid -and $sync.CleanBannerLogoGrid.RenderTransform -is [System.Windows.Media.RotateTransform]) {
            $sync.CleanBannerLogoGrid.RenderTransform.Angle = 0
        }
        $sync.CleanBtnRun.Content = 'Run Cleaner'
        $checkedCount = @($cl.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true }).Count
        $sync.CleanBtnRun.IsEnabled = ($checkedCount -gt 0)
    }
}

function Start-CleanerExecution {
    $cl = $sync.Cleaner
    if ($cl.IsExecuting) { return }
    $selectedIds = @($cl.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true } | ForEach-Object { [string]$_.Module.Id })
    if ($selectedIds.Count -eq 0) { return }

    Set-CleanerUiBusyState -Busy $true
    $sync.CleanTxtRunningTitle.Text = 'Cleanup is running in RunspacePool...'
    $sync.CleanTxtRunningDetail.Text = 'Preparing cleanup modules...'
    $sync.CleanTxtRunningProgress.Text = ("0 / {0}" -f $selectedIds.Count)
    $sync.CleanProgressLabel.Text = 'Preparing cleanup...'
    $sync.CleanProgressValue.Value = 5

    Write-CleanerLog '============================================================' 'Cyan'
    Write-CleanerLog '  WINX CLEANER - WINX UTILITY MONOCHROME STUDIO UTILITY' 'White'
    Write-CleanerLog ("  Admin Privileges: {0}" -f $(if ($cl.IsAdminFlag) { 'YES (ELEVATED)' } else { 'STANDARD' })) 'Gray'
    Write-CleanerLog '============================================================' 'Cyan'

    Start-WinXJob -Name "Cleaner: Execute ($($selectedIds.Count))" -Description "Executing $($selectedIds.Count) WinX Cleaner module(s)" -QueueIfBusy -Parameters @{
        SelectedIds = $selectedIds
    } -ScriptBlock {
        param($SelectedIds)

        $script:CleanTotalBytesReclaimed = [int64]0
        $script:CleanTotalFilesRemoved   = [int64]0
        $script:CleanTotalFilesSkipped   = [int64]0

        $total = [Math]::Max(@($SelectedIds).Count, 1)
        $scanMap = $null
        $reclaimedBytes = [int64]0
        $filesRemoved = [int64]0
        $execErr = $null

        try {
            $catalog = Get-CleanerModulesCatalog
            $byId = @{}
            foreach ($m in $catalog) { $byId[$m.Id] = $m }
            $selectedModules = @($SelectedIds | ForEach-Object { $byId[$_] } | Where-Object { $null -ne $_ })
            $total = [Math]::Max($selectedModules.Count, 1)

            $adminRequiredCount = @($selectedModules | Where-Object { $_.RequiresAdmin }).Count
            if (-not (Test-CleanerIsAdmin) -and $adminRequiredCount -gt 0) {
                Write-CleanerLog '[WARNING] Some modules require Administrator (UAC) for full cleanup.' 'Yellow'
            }

            $idx = 0
            foreach ($mod in $selectedModules) {
                $idx++
                $pct = [int][Math]::Min(95, [Math]::Max(5, (($idx - 1) / $total) * 100))
                $stepDetail = ("[{0}/{1}] [CLEAN] {2}" -f $idx, $total, $mod.Title)
                Write-CleanerStepHeader -Index $idx -Total $total -Title $mod.Title
                Step-WinXJob -Status $stepDetail -Percent $pct

                Invoke-WPFUIThread -Parameters @{ Detail = $stepDetail; Done = ($idx - 1); Total = $total; Pct = $pct } -ScriptBlock {
                    param($Detail, $Done, $Total, $Pct)
                    if ($sync.InitializedTabs["Cleaner"]) {
                        $sync.CleanTxtRunningDetail.Text   = $Detail
                        $sync.CleanProgressLabel.Text      = $Detail
                        $sync.CleanTxtRunningProgress.Text = ("{0} / {1}" -f $Done, $Total)
                        $sync.CleanProgressValue.Value     = $Pct
                    }
                }

                try {
                    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                        Write-CleanerLog ("    [DRY-RUN] Simulation: would clean {0}" -f $mod.Title) 'Cyan'
                    } else {
                        & $mod.Action
                        Write-CleanerLog '    [OK] Completed.' 'Green'
                    }
                } catch {
                    Write-CleanerLog ("    [WARN] Partially skipped: {0}" -f $_.Exception.Message) 'Yellow'
                }
            }

            Step-WinXJob -Status "Rescanning targets after cleanup..." -Percent 96
            $scanMap = @{}
            foreach ($m in $catalog) {
                $scanMap[$m.Id] = Get-CleanerModuleLiveStatus -Mod $m
            }

            $reclaimedBytes = [int64]$script:CleanTotalBytesReclaimed
            $filesRemoved   = [int64]$script:CleanTotalFilesRemoved
            $filesSkipped   = [int64]$script:CleanTotalFilesSkipped
            $reclaimedMb    = [math]::Round(($reclaimedBytes / 1MB), 1)
            $reclaimedGb    = [math]::Round(($reclaimedBytes / 1GB), 2)

            Write-CleanerLog '============================================================' 'Cyan'
            Write-CleanerLog ("  DONE! Total files removed : {0}" -f $filesRemoved) 'White'
            if ($filesSkipped -gt 0) {
                Write-CleanerLog ("  Locked / skipped files    : {0}" -f $filesSkipped) 'Yellow'
            }
            Write-CleanerLog ("  Space reclaimed           : {0} MB ({1} GB)" -f $reclaimedMb, $reclaimedGb) 'Green'
            Write-CleanerLog '============================================================' 'Cyan'
        } catch {
            $execErr = $_.Exception.Message
            Write-CleanerLog ("    [ERROR] Cleaner execution failed: {0}" -f $execErr) 'Red'
        } finally {
            Invoke-WPFUIThread -Parameters @{
                ScanMap        = $scanMap
                ReclaimedBytes = $reclaimedBytes
                FilesRemoved   = $filesRemoved
                Total          = $total
                ExecErr        = $execErr
            } -ScriptBlock {
                param($ScanMap, $ReclaimedBytes, $FilesRemoved, $Total, $ExecErr)
                if (-not $sync.InitializedTabs["Cleaner"]) { return }
                try {
                    $sync.CleanTxtRunningProgress.Text = ("{0} / {0}" -f $Total)
                    $sync.CleanProgressValue.Value = 100
                } finally {
                    Set-CleanerUiBusyState -Busy $false
                }
                if ($ScanMap) {
                    Apply-CleanerScanResultsToUi -ScanMap $ScanMap -PreserveSelection
                    $selectedRemainingBytes = [int64]0
                    foreach ($entry in $sync.Cleaner.ModuleCheckboxes) {
                        if ($entry.CheckBox.IsChecked -eq $true) { $selectedRemainingBytes += [int64]$entry.Bytes }
                    }
                    $reclaimedLabel = Format-CleanerByteSize ([int64]$ReclaimedBytes)
                    $remainingLabel = Format-CleanerByteSize $selectedRemainingBytes
                    Write-CleanerLog ("Done! {0} cleaned ({1} files) - Selected remaining: {2}" -f $reclaimedLabel, $FilesRemoved, $remainingLabel) 'Green'
                } elseif ($ExecErr -and $null -ne $sync.CleanTxtHeaderSubtitle) {
                    $sync.CleanTxtHeaderSubtitle.Text = "AUTO-DETECT: Cleanup stopped due to an error ($ExecErr)."
                }
            }
        }
    }
}

function Initialize-WinXCleaner {
    param([switch]$SkipAutoScan)
    if ($null -ne $sync.Cleaner -and $sync.Cleaner.Initialized) { return }

    $modules = Get-CleanerModulesCatalog
    $isAdmin = Test-CleanerIsAdmin
    $sync.CleanBtnCatAll.Content = "All ($($modules.Count))"
    if ($null -ne $sync.CleanChkHideUnavailable) {
        $sync.CleanChkHideUnavailable.IsChecked = $true
    }

    $sync.Cleaner = @{
        Initialized             = $true
        Modules                 = $modules
        BrushConverter          = (New-Object System.Windows.Media.BrushConverter)
        IsAdminFlag             = $isAdmin
        ActiveCatFilter         = 'all'
        ActivePresetId          = ''
        SuppressPresetReset     = $false
        SuppressSelectionUpdate = $false
        IsExecuting             = $false
        PendingImportModuleIds  = $null
        ModuleCheckboxes        = (New-Object System.Collections.Generic.List[hashtable])
        PresetButtons           = @(
            @{ Id = 'safe-daily';      Btn = $sync.CleanBtnPresetSafe;    Desc = 'Cleans temporary files, browser cache without clearing sign-ins, GPU shader cache, and Recycle Bin.' },
            @{ Id = 'deep-system';     Btn = $sync.CleanBtnPresetDeep;    Desc = 'Full cleanup including Windows Update cache, Delivery Optimization, WinSxS DISM, and SSD ReTrim.' },
            @{ Id = 'gaming-fps';      Btn = $sync.CleanBtnPresetGaming;  Desc = 'Refreshes DirectX/NVIDIA/AMD Shader Cache, cleans Steam/Discord cache, and runs SSD ReTrim.' },
            @{ Id = 'privacy-debloat'; Btn = $sync.CleanBtnPresetPrivacy; Desc = 'Clears Recent files history, DNS cache, and Clipboard cleanly without modifying the registry.' }
        )
        CatButtons              = @(
            @{ Cat = 'all';         Btn = $sync.CleanBtnCatAll },
            @{ Cat = 'system';      Btn = $sync.CleanBtnCatSystem },
            @{ Cat = 'browsers';    Btn = $sync.CleanBtnCatBrowsers },
            @{ Cat = 'privacy';     Btn = $sync.CleanBtnCatPrivacy },
            @{ Cat = 'maintenance'; Btn = $sync.CleanBtnCatMaintenance }
        )
    }

    $toggleStyle = $sync.Form.FindResource('ColorfulToggleSwitchStyle')
    $sync.CleanModuleStack.Children.Clear()

    foreach ($mod in $modules) {
        $rowBorder = New-Object System.Windows.Controls.Border
        $rowBorder.BorderThickness = New-Object System.Windows.Thickness 0, 0, 0, 1
        $rowBorder.Padding = New-Object System.Windows.Thickness 0, 10, 0, 10

        $rowGrid = New-Object System.Windows.Controls.Grid
        $col0 = New-Object System.Windows.Controls.ColumnDefinition; $col0.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = [System.Windows.GridLength]::Auto
        [void]$rowGrid.ColumnDefinitions.Add($col0); [void]$rowGrid.ColumnDefinitions.Add($col1)

        $infoStack = New-Object System.Windows.Controls.StackPanel
        $infoStack.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left
        $infoStack.Margin = New-Object System.Windows.Thickness 0, 0, 12, 0
        [System.Windows.Controls.Grid]::SetColumn($infoStack, 0)

        $metaPanel = New-Object System.Windows.Controls.WrapPanel
        $metaPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $metaPanel.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left

        $titleLine = New-Object System.Windows.Controls.TextBlock
        $titleLine.Text = $mod.Title
        $titleLine.Background = [System.Windows.Media.Brushes]::Transparent
        $titleLine.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $titleLine.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'FontSize')
        $titleLine.FontWeight = [System.Windows.FontWeights]::SemiBold

        $sep2 = New-Object System.Windows.Controls.TextBlock
        $sep2.Text = '  -  '
        $sep2.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $sep2.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')

        $statusLine = New-Object System.Windows.Controls.TextBlock
        $statusLine.Text = 'Scanning...'
        $statusLine.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $statusLine.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $statusLine.VerticalAlignment = [System.Windows.VerticalAlignment]::Center

        $compatBadge = New-Object System.Windows.Controls.TextBlock
        $compatBadge.Margin = New-Object System.Windows.Thickness 8, 0, 0, 0
        $compatBadge.FontWeight = [System.Windows.FontWeights]::SemiBold
        $compatBadge.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $compatBadge.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $compatBadge.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed

        [void]$metaPanel.Children.Add($titleLine); [void]$metaPanel.Children.Add($sep2); [void]$metaPanel.Children.Add($statusLine); [void]$metaPanel.Children.Add($compatBadge)

        [void]$infoStack.Children.Add($metaPanel)

        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Style = $toggleStyle
        $cb.IsChecked = $false
        [System.Windows.Controls.Grid]::SetColumn($cb, 1)

        $onToggle = {
            $cl = $sync.Cleaner
            if ($cl.SuppressSelectionUpdate) { return }
            if (-not $cl.SuppressPresetReset) {
                $matchedPb = Resolve-CleanerMatchingPreset
                if ($null -ne $matchedPb) {
                    $cl.ActivePresetId = $matchedPb.Id; $sync.CleanTxtPresetDesc.Text = $matchedPb.Desc
                } else {
                    $cl.ActivePresetId = 'custom'; $sync.CleanTxtPresetDesc.Text = 'Custom Mode'
                }
                Update-CleanerPresetButtonsStyle
            }
            Update-CleanerSelectionStats
        }
        $cb.Add_Checked($onToggle)
        $cb.Add_Unchecked($onToggle)

        [void]$rowGrid.Children.Add($infoStack); [void]$rowGrid.Children.Add($cb)
        $rowBorder.Child = $rowGrid
        [void]$sync.CleanModuleStack.Children.Add($rowBorder)

        $entryObj = @{
            CheckBox    = $cb; Module = $mod; Row = $rowBorder; InfoStack = $infoStack; TitleLine = $titleLine
            Sep2        = $sep2; StatusLine = $statusLine; CompatBadge = $compatBadge
            Available   = $true; Bytes = [int64]0; StatusText = 'Scanning...'
        }
        Update-CleanerRowToolTip -Entry $entryObj
        [void]$sync.Cleaner.ModuleCheckboxes.Add($entryObj)
    }

    Update-CleanerTheme
    Apply-CleanerCategoryFilter 'all'
    Update-CleanerSelectionStats

    $sync.CleanBtnPresetSafe.Add_Click({ Select-CleanerPresetById 'safe-daily' $sync.Cleaner.PresetButtons[0].Desc })
    $sync.CleanBtnPresetDeep.Add_Click({ Select-CleanerPresetById 'deep-system' $sync.Cleaner.PresetButtons[1].Desc })
    $sync.CleanBtnPresetGaming.Add_Click({ Select-CleanerPresetById 'gaming-fps' $sync.Cleaner.PresetButtons[2].Desc })
    $sync.CleanBtnPresetPrivacy.Add_Click({ Select-CleanerPresetById 'privacy-debloat' $sync.Cleaner.PresetButtons[3].Desc })

    $sync.CleanBtnCatAll.Add_Click({ Apply-CleanerCategoryFilter 'all' })
    $sync.CleanBtnCatSystem.Add_Click({ Apply-CleanerCategoryFilter 'system' })
    $sync.CleanBtnCatBrowsers.Add_Click({ Apply-CleanerCategoryFilter 'browsers' })
    $sync.CleanBtnCatPrivacy.Add_Click({ Apply-CleanerCategoryFilter 'privacy' })
    $sync.CleanBtnCatMaintenance.Add_Click({ Apply-CleanerCategoryFilter 'maintenance' })

    $sync.CleanTxtSearch.Add_TextChanged({
        $sync.CleanTxtSearchWatermark.Visibility = if ([string]::IsNullOrEmpty($sync.CleanTxtSearch.Text)) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        Apply-CleanerCategoryFilter
    })
    $sync.CleanChkHideUnavailable.Add_Checked({ Apply-CleanerCategoryFilter })
    $sync.CleanChkHideUnavailable.Add_Unchecked({ Apply-CleanerCategoryFilter })
    $sync.CleanBtnRescan.Add_Click({ Invoke-CleanerScan })
    if ($null -ne $sync.CleanBtnOpenRestoreTab) {
        $sync.CleanBtnOpenRestoreTab.Add_Click({ Invoke-WPFTab "Restore" })
    }

    $sync.CleanBtnSelectAll.Add_Click({
        $cl = $sync.Cleaner
        $cl.SuppressSelectionUpdate = $true
        try {
            foreach ($entry in $cl.ModuleCheckboxes) {
                if ($entry.Row.Visibility -eq [System.Windows.Visibility]::Visible -and $entry.Available) { $entry.CheckBox.IsChecked = $true }
            }
        } finally { $cl.SuppressSelectionUpdate = $false }
        $cl.ActivePresetId = 'custom'; $sync.CleanTxtPresetDesc.Text = 'Custom Mode'
        Update-CleanerPresetButtonsStyle
        Update-CleanerSelectionStats
    })

    $sync.CleanBtnDeselectAll.Add_Click({
        $cl = $sync.Cleaner
        $cl.SuppressSelectionUpdate = $true
        try { foreach ($entry in $cl.ModuleCheckboxes) { $entry.CheckBox.IsChecked = $false } }
        finally { $cl.SuppressSelectionUpdate = $false }
        $cl.ActivePresetId = 'custom'; $sync.CleanTxtPresetDesc.Text = 'Custom Mode'
        Update-CleanerPresetButtonsStyle
        Update-CleanerSelectionStats
    })

    $sync.CleanBtnRun.Add_Click({ Start-CleanerExecution })

    if (-not $SkipAutoScan) {
        Invoke-CleanerScan
    }
}

function Get-CleanerPresetModuleIds {
    param([Parameter(Mandatory = $true)][string]$PresetId)
    $normalizedPreset = if ($PresetId -eq 'privacy') { 'privacy-debloat' } else { $PresetId }
    $catalog = Get-CleanerModulesCatalog
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($m in $catalog) {
        if ($m.Presets -contains $normalizedPreset) {
            [void]$ids.Add([string]$m.Id)
        }
    }
    return $ids.ToArray()
}

function Invoke-CleanerHeadlessExecute {
    param([string[]]$ModuleIds = @())

    $requestedIds = @($ModuleIds | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Select-Object -Unique)
    if ($requestedIds.Count -eq 0) {
        Write-WinXLog -Level 'WARN' -Component 'Cleaner' -Message 'No Cleaner module IDs supplied for headless execution.'
        return
    }

    Write-WinXLog -Component 'Cleaner' -Message "Headless Cleaner starting ($($requestedIds.Count) requested module(s))."
    Start-WinXJob -Name "Cleaner: Headless ($($requestedIds.Count))" -Description "Executing $($requestedIds.Count) headless Cleaner module(s)" -QueueIfBusy -Parameters @{
        RequestedIds = $requestedIds
    } -ScriptBlock {
        param($RequestedIds)

        $script:CleanTotalBytesReclaimed = [int64]0
        $script:CleanTotalFilesRemoved   = [int64]0
        $script:CleanTotalFilesSkipped   = [int64]0

        $catalog = Get-CleanerModulesCatalog
        $byId = @{}
        foreach ($m in $catalog) { $byId[[string]$m.Id] = $m }

        $validMods = New-Object System.Collections.Generic.List[object]
        foreach ($id in $RequestedIds) {
            if ($byId.ContainsKey([string]$id)) {
                [void]$validMods.Add($byId[[string]$id])
            } else {
                Write-CleanerLog ("    [WARN] Unknown Cleaner module ID '{0}' skipped." -f $id) 'Yellow'
            }
        }

        $total = [Math]::Max($validMods.Count, 1)
        $idx = 0
        foreach ($mod in $validMods) {
            $idx++
            $pct = [int][Math]::Min(95, [Math]::Max(5, (($idx - 1) / $total) * 100))
            Step-WinXJob -Status ("[{0}/{1}] {2}" -f $idx, $total, $mod.Title) -Percent $pct
            try {
                $status = Get-CleanerModuleLiveStatus -Mod $mod
                if (-not $status.Available) {
                    Write-CleanerLog ("    [SKIP] {0} ({1})" -f $mod.Title, $status.StatusText) 'Gray'
                    continue
                }
                if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                    Write-CleanerLog ("    [SIMULATION] Would clean {0} ({1})" -f $mod.Title, $status.StatusText) 'Cyan'
                } else {
                    & $mod.Action
                    Write-CleanerLog ("    [OK] {0}" -f $mod.Title) 'Green'
                }
            } catch {
                Write-CleanerLog ("    [WARN] Partially skipped {0}: {1}" -f $mod.Title, $_.Exception.Message) 'Yellow'
            }
        }

        $reclaimedMb = [math]::Round(([int64]$script:CleanTotalBytesReclaimed / 1MB), 1)
        Write-WinXLog -Component 'Cleaner' -Message ("Headless Cleaner completed: {0} file(s) removed, {1} MB reclaimed." -f $script:CleanTotalFilesRemoved, $reclaimedMb)
    }
}
