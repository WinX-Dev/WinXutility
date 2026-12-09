function Get-ProTweakMetadata {
    $ordered = [ordered]@{}
    if ($sync -and $sync.configs -and $sync.configs.protweaks) {
        foreach ($item in @($sync.configs.protweaks)) {
            if ($null -eq $item -or [string]::IsNullOrWhiteSpace([string]$item.id)) { continue }
            $ordered[[string]$item.id] = @{
                Cat             = [string]$item.category
                Title           = [string]$item.title
                Target          = [string]$item.target
                Restore         = [string]$item.restore
                Search          = [string]$item.search
                LaptopCaution   = if ($item.PSObject.Properties['laptopCaution']) { [string]$item.laptopCaution } else { '' }
                RequiresHybrid  = if ($item.PSObject.Properties['requiresHybridCpu']) { [bool]$item.requiresHybridCpu } else { $false }
                RequiresReboot  = if ($item.PSObject.Properties['requiresReboot']) { [bool]$item.requiresReboot } else { $false }
            }
        }
        if ($ordered.Count -gt 0) { return $ordered }
    }
    return [ordered]@{
        '01' = @{ Cat = 'CPU';  Title = 'GlobalTimerResolutionRequests = 1';                 Target = 'HKLM\...\Session Manager\kernel -> GlobalTimerResolutionRequests = 1';                 Restore = 'Restore -> Remove GlobalTimerResolutionRequests';                     Search = '01 timer resolution globaltimerresolutionrequests kernel 0.5ms 1ms' }
        '02' = @{ Cat = 'CPU';  Title = 'CPU Foreground Quantum (Win32PrioritySeparation)';  Target = 'HKLM\...\PriorityControl -> Win32PrioritySeparation';                                 Restore = 'Restore -> Win32PrioritySeparation = 0x2 (Windows Default)';          Search = '02 cpu foreground quantum win32priorityseparation 0x26 0x2a 0x28' }
        '03' = @{ Cat = 'CPU';  Title = 'Disable CPU Power Throttling';                      Target = 'HKLM\...\Power\PowerThrottling -> PowerThrottlingOff = 1';                             Restore = 'Restore -> Remove PowerThrottlingOff';                                Search = '03 power throttling ecoqos powerthrottlingoff' }
        '04' = @{ Cat = 'CPU';  Title = 'Disable CPU Core Parking (100% AC)';                Target = 'powercfg 54533251-... / 0cc5b647-c1df-4637-891a-dec35c318583 = 100%';                    Restore = 'Restore -> AC Min Cores = 10% (Attributes=1)';                        Search = '04 cpu core parking 0cc5b647 attributes powercfg' }
        '05' = @{ Cat = 'CPU';  Title = 'Hybrid CPU Thread Scheduling (P-Cores)';            Target = 'powercfg 54533251-... / 93b8b6dc-0698-4d1c-9ee4-0644e900c85d = 2';                       Restore = 'Restore -> Hetero Policy AC = 5 (Automatic, Attributes=1)';             Search = '05 hybrid cpu thread scheduling p-cores hetero 93b8b6dc' }
        '06' = @{ Cat = 'CPU';  Title = 'Processor Idle Demote / Promote (100% AC)';         Target = 'powercfg 4b92d758-... & 7b224883-... = 100% (C-State Bypass)';                           Restore = 'Restore -> Idle Demote=40% / Promote=60%';                            Search = '06 idle demote promote c-state micro stutter 4b92d758 7b224883' }
        '07' = @{ Cat = 'CPU';  Title = 'Disable S0 Modern Standby';                         Target = 'HKLM\...\Control\Power -> PlatformAoAcOverride = 0';                                  Restore = 'Restore -> Remove PlatformAoAcOverride';                              Search = '07 s0 modern standby platformaoacoverride' }
        '08' = @{ Cat = 'CPU';  Title = 'Disable VBS & HVCI Memory Integrity';               Target = 'DeviceGuard EnableVBS=0, HVCI=0 + bcdedit hypervisorlaunchtype off';                     Restore = 'Restore -> Enable VBS/HVCI=1 + bcdedit hypervisorlaunchtype auto';    Search = '08 vbs hvci memory integrity deviceguard bcdedit hypervisorlaunchtype' }
        '09' = @{ Cat = 'GPU';  Title = 'Disable Multiplane Overlay (MPO)';                  Target = 'HKLM\SOFTWARE\Microsoft\Windows\Dwm -> OverlayTestMode = 5';                         Restore = 'Restore -> Remove Dwm OverlayTestMode';                               Search = '09 mpo multiplane overlay overlaytestmode dwm vrr flicker' }
        '10' = @{ Cat = 'GPU';  Title = 'Hardware-Accelerated GPU Scheduling (HwSchMode)';   Target = 'HKLM\...\Control\GraphicsDrivers -> HwSchMode = 1 or 2';                              Restore = 'Restore -> HwSchMode = 2 (Windows Default)';                          Search = '10 hags hardware accelerated gpu scheduling hwschmode graphicsdrivers vram' }
        '11' = @{ Cat = 'GPU';  Title = 'TDR GPU Timeout Protection (10s)';                  Target = 'HKLM\...\Control\GraphicsDrivers -> TdrDelay=10, TdrDdiDelay=10';                     Restore = 'Restore -> Remove TdrDelay / TdrDdiDelay';                            Search = '11 tdr timeout delay tdrdelay tdrddidelay shader' }
        '12' = @{ Cat = 'GPU';  Title = 'MMCSS Games Profile Tuning';                        Target = 'Multimedia\SystemProfile\Tasks\Games -> GPU Pri=8, Pri=6, High/High';                  Restore = 'Restore -> Priority=2, Medium, Normal';                               Search = '12 mmcss games profile priority sfio scheduling category' }
        '13' = @{ Cat = 'GPU';  Title = 'Disable Fullscreen Optimizations Globally';         Target = 'HKCU\System\GameConfigStore -> GameDVR_FSEBehaviorMode = 2';                           Restore = 'Restore -> GameConfigStore FSE = 0 / 0 / 0';                          Search = '13 fullscreen optimizations fse gamedvr_fsebehaviormode dxgihonor' }
        '14' = @{ Cat = 'GPU';  Title = 'Disable GameDVR & Background Capture';              Target = 'Policies\Windows\GameDVR AllowGameDVR=0 + AppCaptureEnabled=0';                        Restore = 'Restore -> Remove AllowGameDVR + AppCaptureEnabled=1';                Search = '14 gamedvr capture allowgamedvr appcaptureenabled' }
        '15' = @{ Cat = 'GPU';  Title = 'Disable Game Bar & Auto Game Mode';                 Target = 'HKCU\Software\Microsoft\GameBar -> AutoGameModeEnabled=0';                            Restore = 'Restore -> GameBar Enabled = 1 / 1 / 1';                              Search = '15 game bar presence writer auto game mode nexus' }
        '16' = @{ Cat = 'PCI';  Title = 'Per-Device PCI MSI Mode, Priority & Core Affinity'; Target = 'Enum\PCI\* -> MSISupported, DevicePriority, DevicePolicy=4, AssignmentSetOverride';    Restore = 'Restore -> PCI Priority=2, Affinity=<AUTO>';                          Search = '16 pci msi mode interrupt priority affinity gpu xhci nic assignmentsetoverride' }
        '17' = @{ Cat = 'MEM';  Title = 'Disable Memory Compression & Page Combining';       Target = 'Disable-MMAgent -MemoryCompression -PageCombining';                                      Restore = 'Restore -> Enable-MMAgent -MemoryCompression -PageCombining';         Search = '17 memory compression page combining mmagent disable-mmagent' }
        '18' = @{ Cat = 'MEM';  Title = 'Disable Paging Executive';                          Target = 'HKLM\...\Memory Management -> DisablePagingExecutive = 1';                             Restore = 'Restore -> DisablePagingExecutive = 0';                               Search = '18 paging executive disablepagingexecutive kernel ram' }
        '19' = @{ Cat = 'MEM';  Title = 'Large System Cache = 0 (Gaming/App Allocation)';    Target = 'HKLM\...\Memory Management -> LargeSystemCache = 0';                                   Restore = 'Restore -> Remove LargeSystemCache';                                  Search = '19 large system cache largesystemcache memory management' }
        '20' = @{ Cat = 'MEM';  Title = 'Primary NVMe Idle Timeout = 0 ms';                  Target = 'powercfg 0012ee47-... / d639518a-e56d-4345-8af2-b9f32fb26109 = 0 ms';                    Restore = 'Restore -> NVMe Idle Timeout AC = 100 ms (Attributes=1)';             Search = '20 nvme idle timeout apst d639518a storage' }
        '21' = @{ Cat = 'MEM';  Title = 'Disable NVMe NOPPME (APST Bypass)';                 Target = 'powercfg 0012ee47-... / fc7372b6-ab2d-43ee-8797-15e9841f2cca = 0';                       Restore = 'Restore -> NVMe NOPPME AC = 1 (Enabled, Attributes=1)';                Search = '21 nvme noppme apst fc7372b6 storage' }
        '22' = @{ Cat = 'MEM';  Title = 'Disable NTFS Last Access Timestamp';                Target = 'fsutil.exe behavior set disablelastaccess 1';                                            Restore = 'Restore -> fsutil disablelastaccess = 2 (System Managed)';            Search = '22 ntfs last access timestamp fsutil disablelastaccess' }
        '23' = @{ Cat = 'NET';  Title = 'USB Root Hub & HID Selective Suspend Bypass';       Target = 'Enum\USB\*\Device Parameters -> EPM=0, SelectiveSuspendEnabled=0';                     Restore = 'Restore -> USB/HID EPM=1, SelectiveSuspendEnabled=1';                 Search = '23 usb root hub hid mouse keyboard selective suspend epm' }
        '24' = @{ Cat = 'NET';  Title = 'Disable Network Throttling Index';                  Target = 'Multimedia\SystemProfile -> NetworkThrottlingIndex = 0xffffffff';                        Restore = 'Restore -> NetworkThrottlingIndex = 10 (0xA)';                        Search = '24 network throttling index 0xffffffff multimedia' }
        '25' = @{ Cat = 'NET';  Title = 'NIC Power Saving & EEE Bypass';                     Target = 'Class\{4d36e972-...} -> *EEE=0, PowerSavingMode=0, EnablePME=0';                         Restore = 'Restore -> NIC *EEE=1, PowerSavingMode=1, EnablePME=1';                Search = '25 nic power saving eee energy efficient ethernet enablepme' }
        '26' = @{ Cat = 'IFEO'; Title = 'Per-Game IFEO Priority Injector';                   Target = 'Image File Execution Options\<Exe>\PerfOptions (Cpu=3|6, Io=3, Page=5)';                Restore = 'Restore -> Remove IFEO PerfOptions key(s)';                           Search = '26 ifeo game priority injector perfoptions cpupriorityclass iopriority' }
    }
}

function Get-ProTweakConstants {
    return @{
        SubgroupProcessor   = '54533251-82be-4824-96c1-47b60b740d00'
        GuidCoreParking     = '0cc5b647-c1df-4637-891a-dec35c318583'
        GuidHeteroPolicy    = '93b8b6dc-0698-4d1c-9ee4-0644e900c85d'
        GuidIdleDemote      = '4b92d758-5a24-4851-a470-815d78aee119'
        GuidIdlePromote     = '7b224883-b3cc-4d79-819f-8374152cbe7c'
        SubgroupDisk        = '0012ee47-9041-4b5d-9b77-535fba8b1442'
        GuidNvmeIdleTimeout = 'd639518a-e56d-4345-8af2-b9f32fb26109'
        GuidNvmeNoppme      = 'fc7372b6-ab2d-43ee-8797-15e9841f2cca'
    }
}

function Write-ProTweakLog {
    param(
        [Parameter(Mandatory = $true)][string]$Level,
        [Parameter(Mandatory = $true)][string]$Message
    )
    $ts = (Get-Date).ToString('HH:mm:ss')
    $line = "[$ts] [$Level] $Message"
    $color = switch ($Level) {
        'INFO'    { 'Cyan' }
        'AUDIT'   { 'Cyan' }
        'WARN'    { 'Yellow' }
        'APPLY'   { 'Green' }
        'BACKUP'  { 'Green' }
        'REVERT'  { 'Magenta' }
        'ERROR'   { 'Red' }
        default   { 'Gray' }
    }
    Write-Host $line -ForegroundColor $color
    $winXLvl = switch ($Level) {
        'WARN'  { 'WARN' }
        'ERROR' { 'ERROR' }
        default { 'INFO' }
    }
    Write-WinXLog -Level $winXLvl -Component "ProTweaks" -Message "[$Level] $Message"
}

function ConvertTo-ProTweakPsRegPath {
    param([Parameter(Mandatory = $true)][string]$WinRegPath)
    if ($WinRegPath.StartsWith('HKLM\')) {
        return 'Registry::HKEY_LOCAL_MACHINE\' + $WinRegPath.Substring(5)
    }
    if ($WinRegPath.StartsWith('HKCU\')) {
        return 'Registry::HKEY_CURRENT_USER\' + $WinRegPath.Substring(5)
    }
    return "Registry::$WinRegPath"
}

function Get-ProTweakRegValueData {
    param(
        [Parameter(Mandatory = $true)][string]$WinRegPath,
        [Parameter(Mandatory = $true)][string]$ValueName
    )
    $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $WinRegPath
    if (-not (Test-Path -LiteralPath $psPath)) { return $null }
    try {
        $item = Get-ItemProperty -LiteralPath $psPath -Name $ValueName -ErrorAction Stop
        return $item.$ValueName
    } catch { return $null }
}

function Format-ProTweakRegValueDisplay {
    param($Value)
    if ($null -eq $Value) { return '<NOT SET>' }
    if ($Value -is [byte[]]) {
        return (($Value | ForEach-Object { "{0:X2}" -f $_ }) -join ' ')
    }
    if ($Value -is [int]) {
        $u = [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$Value), 0)
        return ("{0} (0x{0:X})" -f $u)
    }
    if ($Value -is [uint32] -or $Value -is [long]) {
        return ("{0} (0x{0:X})" -f $Value)
    }
    return [string]$Value
}

function Set-ProTweakRegDwordSafe {
    param(
        [Parameter(Mandatory = $true)][string]$WinRegPath,
        [Parameter(Mandatory = $true)][string]$ValueName,
        [Parameter(Mandatory = $true)][int]$NewValue
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped DWORD $WinRegPath | $ValueName = $NewValue"
        return
    }
    try {
        $oldVal  = Get-ProTweakRegValueData -WinRegPath $WinRegPath -ValueName $ValueName
        $oldText = Format-ProTweakRegValueDisplay -Value $oldVal
        $newText = Format-ProTweakRegValueDisplay -Value $NewValue
        $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $WinRegPath
        if (-not (Test-Path -LiteralPath $psPath)) { New-Item -Path $psPath -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $psPath -Name $ValueName -Value $NewValue -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Write-ProTweakLog -Level 'APPLY' -Message "$WinRegPath | $ValueName | Old: $oldText -> New: $newText (DWORD)"
    } catch {
        Write-ProTweakLog -Level 'ERROR' -Message "$WinRegPath | $ValueName | Failed to set DWORD: $($_.Exception.Message)"
    }
}

function Set-ProTweakRegStringSafe {
    param(
        [Parameter(Mandatory = $true)][string]$WinRegPath,
        [Parameter(Mandatory = $true)][string]$ValueName,
        [Parameter(Mandatory = $true)][string]$NewValue
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped REG_SZ $WinRegPath | $ValueName = `"$NewValue`""
        return
    }
    try {
        $oldVal  = Get-ProTweakRegValueData -WinRegPath $WinRegPath -ValueName $ValueName
        $oldText = Format-ProTweakRegValueDisplay -Value $oldVal
        $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $WinRegPath
        if (-not (Test-Path -LiteralPath $psPath)) { New-Item -Path $psPath -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $psPath -Name $ValueName -Value $NewValue -PropertyType String -Force -ErrorAction Stop | Out-Null
        Write-ProTweakLog -Level 'APPLY' -Message "$WinRegPath | $ValueName | Old: $oldText -> New: `"$NewValue`" (REG_SZ)"
    } catch {
        Write-ProTweakLog -Level 'ERROR' -Message "$WinRegPath | $ValueName | Failed to set REG_SZ: $($_.Exception.Message)"
    }
}

function Set-ProTweakRegBinarySafe {
    param(
        [Parameter(Mandatory = $true)][string]$WinRegPath,
        [Parameter(Mandatory = $true)][string]$ValueName,
        [Parameter(Mandatory = $true)][byte[]]$NewBytes
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped REG_BINARY $WinRegPath | $ValueName"
        return
    }
    try {
        $oldVal  = Get-ProTweakRegValueData -WinRegPath $WinRegPath -ValueName $ValueName
        $oldText = Format-ProTweakRegValueDisplay -Value $oldVal
        $newText = Format-ProTweakRegValueDisplay -Value $NewBytes
        $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $WinRegPath
        if (-not (Test-Path -LiteralPath $psPath)) { New-Item -Path $psPath -Force -ErrorAction Stop | Out-Null }
        New-ItemProperty -LiteralPath $psPath -Name $ValueName -Value $NewBytes -PropertyType Binary -Force -ErrorAction Stop | Out-Null
        Write-ProTweakLog -Level 'APPLY' -Message "$WinRegPath | $ValueName | Old: $oldText -> New: $newText (REG_BINARY)"
    } catch {
        Write-ProTweakLog -Level 'ERROR' -Message "$WinRegPath | $ValueName | Failed to set REG_BINARY: $($_.Exception.Message)"
    }
}

function Remove-ProTweakRegValueSafe {
    param(
        [Parameter(Mandatory = $true)][string]$WinRegPath,
        [Parameter(Mandatory = $true)][string]$ValueName
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped removing $WinRegPath | $ValueName"
        return
    }
    try {
        $oldVal  = Get-ProTweakRegValueData -WinRegPath $WinRegPath -ValueName $ValueName
        $oldText = Format-ProTweakRegValueDisplay -Value $oldVal
        $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $WinRegPath
        if ((Test-Path -LiteralPath $psPath) -and ($null -ne $oldVal)) {
            Remove-ItemProperty -LiteralPath $psPath -Name $ValueName -ErrorAction Stop
            Write-ProTweakLog -Level 'REVERT' -Message "$WinRegPath | $ValueName | Old: $oldText -> New: <REMOVED>"
        } else {
            Write-ProTweakLog -Level 'REVERT' -Message "$WinRegPath | $ValueName | Already <NOT SET>"
        }
    } catch {
        Write-ProTweakLog -Level 'ERROR' -Message "$WinRegPath | $ValueName | Failed to remove value: $($_.Exception.Message)"
    }
}

function Invoke-ProTweakExternalToolSafe {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$ActionLabel,
        [Parameter(Mandatory = $true)][string]$OldDescription,
        [Parameter(Mandatory = $true)][string]$NewDescription,
        [switch]$WarnOnError
    )
    $cmdLine = "$FilePath $($Arguments -join ' ')"
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped $cmdLine ($NewDescription)"
        return
    }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $exitCode = 1
    $output = ''
    try {
        $output = & $FilePath @Arguments 2>&1
        $exitCode = $LASTEXITCODE
    } catch {
        $output = $_.Exception.Message
        $exitCode = 1
    } finally { $ErrorActionPreference = $prevEap }
    if ($exitCode -ne 0) {
        $errLvl = if ($WarnOnError) { 'WARN' } else { 'ERROR' }
        Write-ProTweakLog -Level $errLvl -Message "$cmdLine exited with code $exitCode : $($output -join ' ')"
    } else {
        Write-ProTweakLog -Level $ActionLabel -Message "$cmdLine | Old: $OldDescription -> New: $NewDescription"
    }
}

function Get-ProTweakActivePowerSchemeGuid {
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& powercfg.exe /getactivescheme 2>&1) -join ' '
        if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            return $Matches[1].ToLowerInvariant()
        }
    } catch { } finally { $ErrorActionPreference = $prevEap }
    return $null
}

function Get-ProTweakPowerCfgAcIndex {
    param([string]$SubgroupGuid, [string]$SettingGuid, [string]$SchemeGuid = '')
    try {
        $activeScheme = if ([string]::IsNullOrWhiteSpace($SchemeGuid)) { Get-ProTweakActivePowerSchemeGuid } else { $SchemeGuid }
        if ([string]::IsNullOrWhiteSpace($activeScheme)) { return $null }

        foreach ($hiveSub in @('PowerSchemes', 'DefaultPowerSchemes')) {
            $regPath = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\User\$hiveSub\$activeScheme\$SubgroupGuid\$SettingGuid"
            if (Test-Path -LiteralPath $regPath) {
                $item = Get-ItemProperty -LiteralPath $regPath -Name 'ACSettingIndex' -ErrorAction SilentlyContinue
                if ($null -ne $item -and $null -ne $item.PSObject.Properties['ACSettingIndex']) {
                    return [int]$item.ACSettingIndex
                }
            }
        }

        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { $out = & powercfg.exe /query $activeScheme $SubgroupGuid $SettingGuid 2>&1 } finally { $ErrorActionPreference = $prevEap }
        foreach ($line in $out) {
            if ($line -match 'Current AC Power Setting Index:\s*0x([0-9a-fA-F]+)') {
                return [Convert]::ToInt32($Matches[1], 16)
            }
        }
        $hexValues = New-Object System.Collections.Generic.List[int]
        foreach ($line in $out) {
            if ([string]$line -match '^\s*[^:\r\n]+:\s*0x([0-9a-fA-F]{8})\s*$') {
                [void]$hexValues.Add([Convert]::ToInt32($Matches[1], 16))
            }
        }
        if ($hexValues.Count -ge 2) {
            return $hexValues[$hexValues.Count - 2]
        } elseif ($hexValues.Count -eq 1) {
            return $hexValues[0]
        }
    } catch { }
    return $null
}

function Get-ProTweakAffinityTagFromBytes {
    param($Bytes)
    if ($null -eq $Bytes -or -not ($Bytes -is [byte[]]) -or $Bytes.Length -lt 1) { return 'Auto' }
    switch ($Bytes[0]) { 0x04 {'Core2'} 0x10 {'Core4'} 0x40 {'Core6'} default {'Auto'} }
}

function Get-ProTweakBytesFromAffinityTag {
    param([string]$Tag)
    switch ($Tag) {
        'Core2' { return [byte[]]@(0x04,0x00,0x00,0x00,0x00,0x00,0x00,0x00) }
        'Core4' { return [byte[]]@(0x10,0x00,0x00,0x00,0x00,0x00,0x00,0x00) }
        'Core6' { return [byte[]]@(0x40,0x00,0x00,0x00,0x00,0x00,0x00,0x00) }
        default { return $null }
    }
}

# Pure Worker Helper: Hardware Profile Detection (zero WPF dependencies)
function Get-ProTweakHardwareProfileData {
    $envProf = if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) {
        Get-WinXEnvironmentProfile -ForceRefresh
    } else { $null }

    $onBattery = $false
    if ($null -ne $envProf) {
        $isLaptop    = [bool]$envProf.IsLaptop
        $onBattery   = if ($null -ne $envProf.PSObject.Properties['OnBattery']) { [bool]$envProf.OnBattery } else { $false }
        $formFactor  = [string]$envProf.FormFactor
        $cpuName     = [string]$envProf.CpuName
        $cpuCores    = [int]$envProf.CpuCores
        $cpuThreads  = [int]$envProf.CpuThreads
        $isHybridCpu = [bool]$envProf.IsHybridCpu
    } else {
        $chassisLaptopTypes = @(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)
        $isLaptop = $false
        try {
            $enclosures = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
            foreach ($enc in $enclosures) {
                if ($null -ne $enc.ChassisTypes) {
                    foreach ($ct in $enc.ChassisTypes) { if ([int]$ct -in $chassisLaptopTypes) { $isLaptop = $true } }
                }
            }
            $batteries = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
            if ($batteries.Count -gt 0) {
                $isLaptop = $true
                foreach ($bat in $batteries) {
                    if ($null -ne $bat.BatteryStatus -and [int]$bat.BatteryStatus -eq 1) { $onBattery = $true }
                }
            }
        } catch { }
        $formFactor = if ($isLaptop) { 'LAPTOP' } else { 'DESKTOP PC' }

        $cpuName = 'Unknown CPU'; $cpuCores = 0; $cpuThreads = 0
        try {
            $cpus = @(Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue)
            if ($cpus.Count -gt 0) {
                $rawCpuName = [string]$cpus[0].Name
                $cpuName = ($rawCpuName -replace '\(R\)|\(TM\)|CPU\s*@.*$|\s+@.*$', '' -replace '\s+', ' ').Trim()
                foreach ($c in $cpus) {
                    if ($null -ne $c.NumberOfCores) { $cpuCores += [int]$c.NumberOfCores }
                    if ($null -ne $c.NumberOfLogicalProcessors) { $cpuThreads += [int]$c.NumberOfLogicalProcessors }
                }
            }
        } catch { }
        $isHybridCpu = $false
        if (($cpuCores -gt 4) -and ($cpuThreads -gt $cpuCores) -and ($cpuThreads -lt ($cpuCores * 2))) { $isHybridCpu = $true }
        elseif ($cpuName -match '(1[2-9]th Gen|i[3579]-1[234]\d{2,3}|Core\s+Ultra|Core\s+[3579]\s+1\d{2}[UH]|\bN(95|97|100|150|200|300|305)\b|Ryzen\s+(Z1|5\s+7545U|5\s+8540U|AI\s+[579]))') { $isHybridCpu = $true }
    }

    if ($null -ne $envProf -and $null -ne $envProf.PSObject.Properties['GpuTopology']) {
        return [PSCustomObject]@{
            FormFactor   = $formFactor
            OnBattery    = $onBattery
            HasNvmeDisk  = if ($null -ne $envProf.PSObject.Properties['HasNvmeDisk']) { $envProf.HasNvmeDisk } else { $null }
            CpuName      = $cpuName
            CpuCores     = $cpuCores
            CpuThreads   = $cpuThreads
            IsHybridCpu  = $isHybridCpu
            RamGb        = [int]$envProf.RamGb
            RamSpec      = [string]$envProf.RamSpec
            GpuName      = [string]$envProf.GpuName
            GpuTopology  = [string]$envProf.GpuTopology
            VramGb       = [double]$envProf.GpuVramGb
            RecHags      = if ($null -ne $envProf.PSObject.Properties['RecHags']) { [int]$envProf.RecHags } else { 1 }
            HagsMode     = if ($null -ne $envProf.PSObject.Properties['HagsMode']) { $envProf.HagsMode } else { $null }
        }
    }

    $hasNvmeDisk = $null
    try {
        if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            $physDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
            if ($physDisks.Count -gt 0) {
                $hasNvmeDisk = (@($physDisks | Where-Object { ([string]$_.BusType -eq 'NVMe') -or ([int]$_.BusType -eq 17) }).Count -gt 0)
            }
        }
    } catch { }
    if ($null -eq $hasNvmeDisk) {
        try {
            $msDisks = @(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_PhysicalDisk -ErrorAction SilentlyContinue)
            if ($msDisks.Count -gt 0) {
                $hasNvmeDisk = (@($msDisks | Where-Object { ([string]$_.BusType -eq 'NVMe') -or ([int]$_.BusType -eq 17) }).Count -gt 0)
            }
        } catch { }
    }

    $ramBytes = [uint64]0; $ramSpeed = 0; $ramTypeCode = 0
    try {
        $dimms = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue)
        foreach ($d in $dimms) {
            if ($null -ne $d.Capacity) { $ramBytes += [uint64]$d.Capacity }
            $spd = 0
            if ($d.PSObject.Properties['ConfiguredClockSpeed'] -and $null -ne $d.ConfiguredClockSpeed) { $spd = [int]$d.ConfiguredClockSpeed }
            elseif ($d.PSObject.Properties['Speed'] -and $null -ne $d.Speed) { $spd = [int]$d.Speed }
            if ($spd -gt $ramSpeed) { $ramSpeed = $spd }
            if ($d.PSObject.Properties['SMBIOSMemoryType'] -and $null -ne $d.SMBIOSMemoryType -and [int]$d.SMBIOSMemoryType -gt 0) { $ramTypeCode = [int]$d.SMBIOSMemoryType }
        }
    } catch { }
    if ($ramBytes -eq 0) {
        try {
            $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($null -ne $cs -and $null -ne $cs.TotalPhysicalMemory) { $ramBytes = [uint64]$cs.TotalPhysicalMemory }
        } catch { }
    }
    $ramGb = if ($ramBytes -gt 0) { [int][Math]::Round(($ramBytes / 1GB), 0) } else { 0 }
    $ramTypeLabel = switch ($ramTypeCode) { 24 {'DDR3'} 26 {'DDR4'} 30 {'LPDDR4'} 34 {'DDR5'} 35 {'LPDDR5'} default {'RAM'} }
    $ramSpec = if ($ramGb -gt 0) { if ($ramSpeed -gt 0) { "$ramGb GB $ramTypeLabel-$ramSpeed" } else { "$ramGb GB $ramTypeLabel" } } else { '-- GB' }

    if (Get-Command Get-WinXGpuEnvironmentInfo -ErrorAction SilentlyContinue) {
        $gpuInfo = Get-WinXGpuEnvironmentInfo -IsLaptop $isLaptop
        return [PSCustomObject]@{
            FormFactor   = $formFactor
            OnBattery    = $onBattery
            HasNvmeDisk  = $hasNvmeDisk
            CpuName      = $cpuName
            CpuCores     = $cpuCores
            CpuThreads   = $cpuThreads
            IsHybridCpu  = $isHybridCpu
            RamGb        = $ramGb
            RamSpec      = $ramSpec
            GpuName      = [string]$gpuInfo.GpuName
            GpuTopology  = [string]$gpuInfo.GpuTopology
            VramGb       = [double]$gpuInfo.VramGb
            RecHags      = [int]$gpuInfo.RecHags
            HagsMode     = $gpuInfo.HagsMode
        }
    }

    return [PSCustomObject]@{
        FormFactor   = $formFactor
        OnBattery    = $onBattery
        HasNvmeDisk  = $hasNvmeDisk
        CpuName      = $cpuName
        CpuCores     = $cpuCores
        CpuThreads   = $cpuThreads
        IsHybridCpu  = $isHybridCpu
        RamGb        = $ramGb
        RamSpec      = $ramSpec
        GpuName      = 'Integrated Graphics'
        GpuTopology  = 'iGPU Only'
        VramGb       = 0.0
        RecHags      = 1
        HagsMode     = $null
    }
}

# Pure Worker Helper: Dynamic PCI / USB / NIC / IFEO Enumeration (zero WPF dependencies)
function Get-ProTweakDynamicHardwareData {
    $pciList = New-Object System.Collections.ArrayList
    $usbList = New-Object System.Collections.ArrayList
    $nicList = New-Object System.Collections.ArrayList

    $presentIds = @{}
    try {
        foreach ($dev in (Get-CimInstance -ClassName Win32_PnPEntity -Filter "Status='OK'" -Property PNPDeviceID -ErrorAction Stop)) {
            if ($dev.PNPDeviceID) { $presentIds[$dev.PNPDeviceID.ToUpperInvariant()] = $true }
        }
    } catch {
        try {
            if (Get-Command Get-PnpDevice -ErrorAction SilentlyContinue) {
                foreach ($dev in (Get-PnpDevice -Status OK -ErrorAction SilentlyContinue)) {
                    if ($dev.InstanceId) { $presentIds[$dev.InstanceId.ToUpperInvariant()] = $true }
                }
            }
        } catch { }
    }

    $pciRoot = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Enum\PCI'
    if (Test-Path -LiteralPath $pciRoot) {
        Get-ChildItem -LiteralPath $pciRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $devKey = $_
            Get-ChildItem -LiteralPath $devKey.PSPath -ErrorAction SilentlyContinue | ForEach-Object {
                $instKey = $_
                $props = Get-ItemProperty -LiteralPath $instKey.PSPath -ErrorAction SilentlyContinue
                if ($null -eq $props) { return }
                $instanceId = ("PCI\" + $devKey.PSChildName + "\" + $instKey.PSChildName).ToUpperInvariant()
                if ($presentIds.Count -gt 0 -and -not $presentIds.ContainsKey($instanceId)) { return }
                $classGuid = if ($props.PSObject.Properties['ClassGUID']) { [string]$props.ClassGUID } else { '' }
                $service   = if ($props.PSObject.Properties['Service'])   { [string]$props.Service }   else { '' }
                $desc      = if ($props.PSObject.Properties['FriendlyName']) { [string]$props.FriendlyName } elseif ($props.PSObject.Properties['DeviceDesc']) { ([string]$props.DeviceDesc).Split(';')[-1] } else { $devKey.PSChildName }

                $category = $null
                if ($classGuid -ieq '{4d36e968-e325-11ce-bfc1-08002be10318}') { $category = 'GPU' }
                elseif ($classGuid -ieq '{36fc9e60-c465-11cf-8056-444553540000}' -and ($service -ieq 'USBXHCI' -or $desc -match 'xHCI')) { $category = 'xHCI' }
                elseif ($classGuid -ieq '{4d36e972-e325-11ce-bfc1-08002be10318}') { $category = 'NIC' }

                if ($null -ne $category) {
                    $winPath = "HKLM\SYSTEM\CurrentControlSet\Enum\$instanceId"
                    $msiPath = "$winPath\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
                    $affPath = "$winPath\Device Parameters\Interrupt Management\Affinity Policy"
                    $msiVal  = Get-ProTweakRegValueData -WinRegPath $msiPath -ValueName 'MSISupported'
                    $priVal  = Get-ProTweakRegValueData -WinRegPath $affPath -ValueName 'DevicePriority'
                    $polVal  = Get-ProTweakRegValueData -WinRegPath $affPath -ValueName 'DevicePolicy'
                    $maskVal = Get-ProTweakRegValueData -WinRegPath $affPath -ValueName 'AssignmentSetOverride'
                    $affTag  = if ($polVal -eq 4) { Get-ProTweakAffinityTagFromBytes -Bytes $maskVal } else { 'Auto' }

                    [void]$pciList.Add([PSCustomObject]@{
                        Category    = $category
                        Description = $desc
                        InstanceId  = $instanceId
                        WinPath     = $winPath
                        MsiPath     = $msiPath
                        AffPath     = $affPath
                        MsiVal      = $msiVal
                        PriVal      = $priVal
                        AffTag      = $affTag
                    })
                }
            }
        }
    }

    $usbRoot = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Enum\USB'
    if (Test-Path -LiteralPath $usbRoot) {
        Get-ChildItem -LiteralPath $usbRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $devKey = $_
            Get-ChildItem -LiteralPath $devKey.PSPath -ErrorAction SilentlyContinue | ForEach-Object {
                $instKey = $_
                $props = Get-ItemProperty -LiteralPath $instKey.PSPath -ErrorAction SilentlyContinue
                if ($null -eq $props) { return }
                $instanceId = ("USB\" + $devKey.PSChildName + "\" + $instKey.PSChildName).ToUpperInvariant()
                if ($presentIds.Count -gt 0 -and -not $presentIds.ContainsKey($instanceId)) { return }
                $service   = if ($props.PSObject.Properties['Service']) { [string]$props.Service } else { '' }
                $className = if ($props.PSObject.Properties['Class']) { [string]$props.Class } else { '' }
                $desc      = if ($props.PSObject.Properties['FriendlyName']) { [string]$props.FriendlyName } elseif ($props.PSObject.Properties['DeviceDesc']) { ([string]$props.DeviceDesc).Split(';')[-1] } else { $devKey.PSChildName }
                $isTargetUsb = ($devKey.PSChildName -match '^ROOT_HUB') -or ($service -in @('USBHUB','USBHUB3','hidusb','mouhid','kbdhid')) -or ($className -in @('HIDClass','Mouse','Keyboard'))
                if ($isTargetUsb) {
                    $paramPath = "HKLM\SYSTEM\CurrentControlSet\Enum\$instanceId\Device Parameters"
                    if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $paramPath)) {
                        $epm = Get-ProTweakRegValueData -WinRegPath $paramPath -ValueName 'EnhancedPowerManagementEnabled'
                        $ss  = Get-ProTweakRegValueData -WinRegPath $paramPath -ValueName 'SelectiveSuspendEnabled'
                        [void]$usbList.Add([PSCustomObject]@{
                            Description = $desc
                            ParamPath   = $paramPath
                            DisplayText = "$desc (EPM=$(Format-ProTweakRegValueDisplay $epm), SS=$(Format-ProTweakRegValueDisplay $ss))"
                        })
                    }
                }
            }
        }
    }

    $nicClassWin = 'HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    $nicClassPs  = ConvertTo-ProTweakPsRegPath -WinRegPath $nicClassWin
    $activeNetIds = @{}
    try {
        $hwAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.HardwareInterface -eq $true })
        $upHwAdapters = @($hwAdapters | Where-Object { $_.Status -eq 'Up' })
        $chosenAdapters = if ($upHwAdapters.Count -gt 0) { $upHwAdapters } else { $hwAdapters }
        foreach ($ad in $chosenAdapters) {
            if ($ad.InterfaceGuid) { $activeNetIds[$ad.InterfaceGuid.ToUpperInvariant()] = $true }
        }
    } catch { }
    if (Test-Path -LiteralPath $nicClassPs) {
        Get-ChildItem -LiteralPath $nicClassPs -ErrorAction SilentlyContinue | ForEach-Object {
            $sub = $_
            if ($sub.PSChildName -notmatch '^\d{4}$') { return }
            $props = Get-ItemProperty -LiteralPath $sub.PSPath -ErrorAction SilentlyContinue
            if ($null -eq $props -or -not $props.PSObject.Properties['NetCfgInstanceId']) { return }
            $cfgId = ([string]$props.NetCfgInstanceId).ToUpperInvariant()
            if ($activeNetIds.Count -gt 0 -and -not $activeNetIds.ContainsKey($cfgId)) { return }
            $drvDesc = if ($props.PSObject.Properties['DriverDesc']) { [string]$props.DriverDesc } else { $sub.PSChildName }
            if ($drvDesc -match 'WAN Miniport|Kernel Debug|Hyper-V|Virtual|Loopback|Bluetooth|TAP-|WireGuard|OpenVPN|VMware|VirtualBox|Wi-Fi Direct|NPF|Npcap') { return }
            $subWinPath = "$nicClassWin\$($sub.PSChildName)"
            $eee = Get-ProTweakRegValueData -WinRegPath $subWinPath -ValueName '*EEE'
            $psm = Get-ProTweakRegValueData -WinRegPath $subWinPath -ValueName 'PowerSavingMode'
            $pme = Get-ProTweakRegValueData -WinRegPath $subWinPath -ValueName 'EnablePME'
            $hasEee = ($null -ne $eee) -or (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath "$subWinPath\Ndi\Params\*EEE"))
            $hasPsm = ($null -ne $psm) -or (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath "$subWinPath\Ndi\Params\PowerSavingMode"))
            $hasPme = ($null -ne $pme) -or (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath "$subWinPath\Ndi\Params\EnablePME"))
            $hasAnyCap = ($hasEee -or $hasPsm -or $hasPme)
            [void]$nicList.Add([PSCustomObject]@{
                Description    = $drvDesc
                WinPath        = $subWinPath
                HasEee         = $hasEee
                HasPsm         = $hasPsm
                HasPme         = $hasPme
                HasAnyPowerCap = $hasAnyCap
                DisplayText    = "$drvDesc (*EEE=$(Format-ProTweakRegValueDisplay $eee), PowerSaving=$(Format-ProTweakRegValueDisplay $psm), EnablePME=$(Format-ProTweakRegValueDisplay $pme))"
            })
        }
    }

    return [PSCustomObject]@{
        PciDevices = @($pciList)
        UsbDevices = @($usbList)
        NicDevices = @($nicList)
    }
}

# Pure Worker Helper: Read Configured IFEO Games (zero WPF dependencies)
function Get-ProTweakIfeoGamesData {
    $games = New-Object System.Collections.ArrayList
    $ifeoRoot = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    if (Test-Path -LiteralPath $ifeoRoot) {
        Get-ChildItem -LiteralPath $ifeoRoot -ErrorAction SilentlyContinue | ForEach-Object {
            $exeKey = $_
            $perfPath = Join-Path $exeKey.PSPath 'PerfOptions'
            if (Test-Path -LiteralPath $perfPath) {
                $props = Get-ItemProperty -LiteralPath $perfPath -ErrorAction SilentlyContinue
                if ($null -ne $props -and $props.PSObject.Properties['CpuPriorityClass']) {
                    $exeName = $exeKey.PSChildName
                    # Enthusiast #03/#04 manage csrss.exe & dwm.exe separately; do not surface them under ProTweaks #26
                    if ($exeName.ToLowerInvariant() -in @('csrss.exe', 'dwm.exe')) { return }
                    $cpuP = $props.CpuPriorityClass
                    $ioP  = if ($props.PSObject.Properties['IoPriority'])   { $props.IoPriority }   else { 'unset' }
                    $pgP  = if ($props.PSObject.Properties['PagePriority']) { $props.PagePriority } else { 'unset' }
                    $cpuLabel = if ($cpuP -eq 6) { 'Above Normal (6)' } else { "High ($cpuP)" }
                    [void]$games.Add([PSCustomObject]@{
                        Exe         = $exeName
                        Cpu         = $cpuP
                        Io          = $ioP
                        Page        = $pgP
                        DisplayText = "$exeName  [Cpu=$cpuLabel, Io=$ioP, Page=$pgP]"
                    })
                }
            }
        }
    }
    return @($games)
}

# Pure Worker Helper: Audit All 26 ProTweaks (zero WPF dependencies — reusable by Restore Hub!)
function Get-ProTweakAllStatesData {
    param(
        $DynamicHardware = $null,
        [bool]$HagsUserApplied = $false,
        [switch]$ForceRefresh,
        [bool]$LargeSystemCacheUserApplied = $false
    )
    $persistedHagsFlag = $false
    $persistedLscFlag  = $false
    try {
        $persistedHagsFlag = ((Get-ProTweakRegValueData 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro10Hags') -eq 1)
        $persistedLscFlag  = ((Get-ProTweakRegValueData 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro19Lsc') -eq 1)
    } catch { }
    if ($persistedHagsFlag) { $HagsUserApplied = $true }
    if ($persistedLscFlag)  { $LargeSystemCacheUserApplied = $true }

    if ($null -eq $DynamicHardware -and (Get-Command Get-WinXCachedState -ErrorAction SilentlyContinue)) {
        $cached = Get-WinXCachedState -Scope 'ProTweaks' -MaxAgeSeconds 25 -ForceRefresh:$ForceRefresh
        if ($null -ne $cached -and
            ($null -ne $cached.PSObject.Properties['HagsUserApplied']) -and ([bool]$cached.HagsUserApplied -eq [bool]$HagsUserApplied) -and
            ($null -ne $cached.PSObject.Properties['LargeSystemCacheUserApplied']) -and ([bool]$cached.LargeSystemCacheUserApplied -eq [bool]$LargeSystemCacheUserApplied)) {
            return $cached
        }
    }
    if ($null -eq $DynamicHardware) {
        $DynamicHardware = Get-ProTweakDynamicHardwareData
    }
    $c = Get-ProTweakConstants
    $schemeGuid = Get-ProTweakActivePowerSchemeGuid
    $envProf = if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) { Get-WinXEnvironmentProfile -ForceRefresh:$ForceRefresh } else { $null }
    $powerCaps = if (Get-Command Get-WinXPowerCapabilities -ErrorAction SilentlyContinue) { Get-WinXPowerCapabilities -ForceRefresh:$ForceRefresh } else { $null }
    $states  = [ordered]@{}
    $labels  = @{}
    $details = @{}
    $supported      = @{}
    $supportLabels  = @{}
    $supportReasons = @{}
    for ($si = 1; $si -le 26; $si++) {
        $sid = '{0:D2}' -f $si
        $supported[$sid] = $true
        $supportLabels[$sid] = ''
        $supportReasons[$sid] = ''
    }

    $pciDevices = @($DynamicHardware.PciDevices)
    $usbDevices = @($DynamicHardware.UsbDevices)
    $nicDevices = @($DynamicHardware.NicDevices)

    $gtr = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests'
    $states['01'] = ($gtr -eq 1)
    if ($states['01']) { $details['01'] = "GlobalTimerResolutionRequests = $gtr" }

    $w32 = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation'
    $states['02'] = ($w32 -in @(0x26, 0x2A, 0x28))
    if ($states['02']) {
        $labels['02'] = "[ACTIVE: 0x$("{0:X2}" -f [int]$w32)]"
        $details['02'] = "Win32PrioritySeparation = $(Format-ProTweakRegValueDisplay $w32)"
    }

    $ptOff = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff'
    $states['03'] = ($ptOff -eq 1)
    if ($states['03']) { $details['03'] = "PowerThrottlingOff = $ptOff" }

    $cpVal = Get-ProTweakPowerCfgAcIndex $c.SubgroupProcessor $c.GuidCoreParking $schemeGuid
    $states['04'] = ($cpVal -eq 100)
    if ($states['04']) { $details['04'] = "AC Min Cores = 100%" }

    $hpVal = Get-ProTweakPowerCfgAcIndex $c.SubgroupProcessor $c.GuidHeteroPolicy $schemeGuid
    $states['05'] = ($hpVal -eq 2)
    if ($states['05']) { $details['05'] = "Hetero Scheduling Policy = 2 (P-Cores)" }

    $dem = Get-ProTweakPowerCfgAcIndex $c.SubgroupProcessor $c.GuidIdleDemote $schemeGuid
    $pro = Get-ProTweakPowerCfgAcIndex $c.SubgroupProcessor $c.GuidIdlePromote $schemeGuid
    $states['06'] = (($dem -eq 100) -and ($pro -eq 100))
    if ($states['06']) { $details['06'] = "Idle Demote=100% / Promote=100%" }

    $aoac = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\Power' 'PlatformAoAcOverride'
    $states['07'] = ($aoac -eq 0)
    if ($states['07']) { $details['07'] = "PlatformAoAcOverride = 0" }

    $vbs  = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity'
    $hvci = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled'
    $bcdOut = ''; $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $bcdOut = (& bcdedit.exe /enum '{current}' 2>&1) -join "`n" } catch { $bcdOut = '' } finally { $ErrorActionPreference = $prevEap }
    $states['08'] = (($vbs -eq 0) -and ($hvci -eq 0) -and ($bcdOut -match '(?i)hypervisorlaunchtype\s+(Off|Nonaktif|Disabled|Aus|D[eé]sactiv[eé]|Desactivado|Desligado|Desativado|Disattivata|Wy[lł][aą]czone|Uit|Av|Fra|Pois|0)'))
    if ($states['08']) { $details['08'] = "VBS=0, HVCI=0, hypervisorlaunchtype=Off" }

    $mpo = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode'
    $states['09'] = ($mpo -eq 5)
    if ($states['09']) { $details['09'] = "Dwm OverlayTestMode = 5" }

    $hags = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    $hagsActive = $false; $hagsLabel = '[ACTIVE]'
    if ($hags -eq 1) { $hagsActive = $true; $hagsLabel = '[ACTIVE: HAGS=1 (Off)]' }
    elseif ($hags -eq 2 -and $HagsUserApplied) { $hagsActive = $true; $hagsLabel = '[ACTIVE: HAGS=2 (On)]' }
    $states['10'] = $hagsActive
    $labels['10'] = $hagsLabel
    if ($hagsActive) { $details['10'] = "HwSchMode = $hags" }

    $tdr1 = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDelay'
    $tdr2 = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDdiDelay'
    $states['11'] = (($tdr1 -eq 10) -and ($tdr2 -eq 10))
    if ($states['11']) { $details['11'] = "TdrDelay=$tdr1, TdrDdiDelay=$tdr2" }

    $mmPath = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
    $states['12'] = (((Get-ProTweakRegValueData $mmPath 'GPU Priority') -eq 8) -and ((Get-ProTweakRegValueData $mmPath 'Priority') -eq 6) -and ((Get-ProTweakRegValueData $mmPath 'Scheduling Category') -eq 'High') -and ((Get-ProTweakRegValueData $mmPath 'SFIO Priority') -eq 'High'))
    if ($states['12']) { $details['12'] = "MMCSS Games GPU Pri=8, Priority=6, Scheduling=High, SFIO=High" }

    $gcPath = 'HKCU\System\GameConfigStore'
    $states['13'] = (((Get-ProTweakRegValueData $gcPath 'GameDVR_FSEBehaviorMode') -eq 2) -and ((Get-ProTweakRegValueData $gcPath 'GameDVR_HonorUserFSEBehaviorMode') -eq 1))
    if ($states['13']) { $details['13'] = "GameDVR_FSEBehaviorMode=2, HonorUser=1" }

    $states['14'] = (((Get-ProTweakRegValueData 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR') -eq 0) -and ((Get-ProTweakRegValueData $gcPath 'AppCaptureEnabled') -eq 0))
    if ($states['14']) { $details['14'] = "AllowGameDVR=0, AppCaptureEnabled=0" }

    $gbPath = 'HKCU\Software\Microsoft\GameBar'
    $states['15'] = (((Get-ProTweakRegValueData $gbPath 'AutoGameModeEnabled') -eq 0) -and ((Get-ProTweakRegValueData $gbPath 'AllowAutoGameMode') -eq 0))
    if ($states['15']) { $details['15'] = "GameBar AutoGameModeEnabled=0, AllowAutoGameMode=0" }

    $configuredPciCount = 0
    foreach ($pci in $pciDevices) {
        $devPri = Get-ProTweakRegValueData $pci.AffPath 'DevicePriority'
        $devPol = Get-ProTweakRegValueData $pci.AffPath 'DevicePolicy'
        if (($devPri -in @(1, 2, 3)) -or ($devPol -eq 4)) { $configuredPciCount++ }
    }
    $states['16'] = ($configuredPciCount -gt 0)
    $labels['16'] = if ($configuredPciCount -gt 0) { "[ACTIVE: $configuredPciCount/$($pciDevices.Count) PCI]" } else { '[DEFAULT]' }
    if ($states['16']) { $details['16'] = "$configuredPciCount / $($pciDevices.Count) PCI devices tuned (Priority/Affinity)" }

    $mmOk = $false
    try { $mmAgent = Get-MMAgent -ErrorAction Stop; $mmOk = (-not $mmAgent.MemoryCompression) -and (-not $mmAgent.PageCombining) } catch { $mmOk = $false }
    $states['17'] = $mmOk
    if ($mmOk) { $details['17'] = "MMAgent MemoryCompression=False, PageCombining=False" }

    $memPath = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'
    $states['18'] = ((Get-ProTweakRegValueData $memPath 'DisablePagingExecutive') -eq 1)
    if ($states['18']) { $details['18'] = "DisablePagingExecutive = 1" }

    $lscVal = Get-ProTweakRegValueData $memPath 'LargeSystemCache'
    $states['19'] = ($LargeSystemCacheUserApplied -and ($lscVal -eq 0))
    if ($states['19']) { $details['19'] = "LargeSystemCache = 0" }

    $states['20'] = ((Get-ProTweakPowerCfgAcIndex $c.SubgroupDisk $c.GuidNvmeIdleTimeout $schemeGuid) -eq 0)
    if ($states['20']) { $details['20'] = "NVMe Idle Timeout AC = 0 ms" }

    $states['21'] = ((Get-ProTweakPowerCfgAcIndex $c.SubgroupDisk $c.GuidNvmeNoppme $schemeGuid) -eq 0)
    if ($states['21']) { $details['21'] = "NVMe NOPPME AC = 0 (Disabled)" }

    $fsOut = ''; $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $fsOut = (& fsutil.exe behavior query disablelastaccess 2>&1) -join ' ' } catch { $fsOut = '' } finally { $ErrorActionPreference = $prevEap }
    $states['22'] = ($fsOut -match '=\s*1\b')
    if ($states['22']) { $details['22'] = ($fsOut.Trim()) }

    $usbOk = ($usbDevices.Count -gt 0)
    foreach ($u in $usbDevices) {
        if (((Get-ProTweakRegValueData $u.ParamPath 'EnhancedPowerManagementEnabled') -ne 0) -or ((Get-ProTweakRegValueData $u.ParamPath 'SelectiveSuspendEnabled') -ne 0)) { $usbOk = $false; break }
    }
    $states['23'] = $usbOk
    if ($usbOk) { $details['23'] = "$($usbDevices.Count) USB/HID controllers with EPM=0 & SelectiveSuspend=0" }

    $ntIdx = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex'
    $states['24'] = ($ntIdx -eq -1 -or $ntIdx -eq 4294967295)
    if ($states['24']) { $details['24'] = "NetworkThrottlingIndex = 0xFFFFFFFF" }

    $capNics = @($nicDevices | Where-Object {
        if ($null -ne $_.PSObject.Properties['HasAnyPowerCap']) { [bool]$_.HasAnyPowerCap } else { $true }
    })
    $nicOk = ($capNics.Count -gt 0)
    foreach ($n in $capNics) {
        $hasEee = if ($null -ne $n.PSObject.Properties['HasEee']) { [bool]$n.HasEee } else { $true }
        $hasPsm = if ($null -ne $n.PSObject.Properties['HasPsm']) { [bool]$n.HasPsm } else { $true }
        $hasPme = if ($null -ne $n.PSObject.Properties['HasPme']) { [bool]$n.HasPme } else { $false }
        if ($hasEee -and ([string](Get-ProTweakRegValueData $n.WinPath '*EEE') -ne '0')) { $nicOk = $false; break }
        if ($hasPsm -and ([string](Get-ProTweakRegValueData $n.WinPath 'PowerSavingMode') -ne '0')) { $nicOk = $false; break }
        if ((-not $hasEee) -and (-not $hasPsm) -and $hasPme -and ([string](Get-ProTweakRegValueData $n.WinPath 'EnablePME') -ne '0')) { $nicOk = $false; break }
    }
    $states['25'] = $nicOk
    if ($nicOk) { $details['25'] = "$($capNics.Count) NIC adapter(s) with EEE=0 & PowerSaving=0" }

    $ifeoGames = Get-ProTweakIfeoGamesData
    $states['26'] = ($ifeoGames.Count -gt 0)
    if ($states['26']) { $details['26'] = ($ifeoGames | ForEach-Object { $_.Exe }) -join ', ' }

    $hasPowerCapFn = [bool](Get-Command Test-WinXPowerSettingSupport -ErrorAction SilentlyContinue)
    if (-not $states['04'] -and $hasPowerCapFn) {
        $cpCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidCoreParking -DesiredIndex 100 -SchemeGuid $schemeGuid
        if ($cpCap -and -not [bool]$cpCap.Supported) {
            $supported['04'] = $false
            $supportLabels['04'] = $cpCap.Label
            $supportReasons['04'] = $cpCap.Reason
        }
    }
    if (-not $states['05']) {
        if ($envProf -and -not [bool]$envProf.IsHybridCpu) {
            $supported['05'] = $false
            $supportLabels['05'] = '[NO HYBRID CPU]'
            $supportReasons['05'] = "$($envProf.CpuName) has uniform cores (no P+E heterogeneity)."
        } elseif ($hasPowerCapFn) {
            $hpCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidHeteroPolicy -DesiredIndex 2 -SchemeGuid $schemeGuid
            if ($hpCap -and -not [bool]$hpCap.Supported) {
                $supported['05'] = $false
                $supportLabels['05'] = $hpCap.Label
                $supportReasons['05'] = $hpCap.Reason
            }
        }
    }
    if (-not $states['06'] -and $hasPowerCapFn) {
        $demCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidIdleDemote -DesiredIndex 100 -SchemeGuid $schemeGuid
        $proCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidIdlePromote -DesiredIndex 100 -SchemeGuid $schemeGuid
        if ($demCap -and -not [bool]$demCap.Supported) {
            $supported['06'] = $false; $supportLabels['06'] = $demCap.Label; $supportReasons['06'] = $demCap.Reason
        } elseif ($proCap -and -not [bool]$proCap.Supported) {
            $supported['06'] = $false; $supportLabels['06'] = $proCap.Label; $supportReasons['06'] = $proCap.Reason
        }
    }
    if (-not $states['07'] -and $null -ne $powerCaps -and -not [bool]$powerCaps.HasS0OrOverride) {
        $supported['07'] = $false
        $supportLabels['07'] = '[NO S0 STANDBY]'
        $supportReasons['07'] = 'System uses S3 sleep or does not report S0 Modern Standby firmware support.'
    }
    if (-not $states['10']) {
        if ($envProf -and $envProf.OsBuild -gt 0 -and $envProf.OsBuild -lt 19041) {
            $supported['10'] = $false
            $supportLabels['10'] = '[BUILD 19041+]'
            $supportReasons['10'] = "Requires Windows 10 2004 (Build 19041) or newer for HAGS (Current Build $($envProf.OsBuild))."
        } elseif (-not (Test-Path -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\GraphicsDrivers')) {
            $supported['10'] = $false
            $supportLabels['10'] = '[UNSUPPORTED]'
            $supportReasons['10'] = 'GraphicsDrivers registry service key was not found.'
        }
    }
    if (-not $states['16'] -and $pciDevices.Count -eq 0) {
        $supported['16'] = $false
        $supportLabels['16'] = '[NO PCI TARGET]'
        $supportReasons['16'] = 'No active PCI GPU, xHCI USB controller, or physical NIC targets were detected.'
    }
    if (-not $states['17'] -and -not (Get-Command Disable-MMAgent -ErrorAction SilentlyContinue)) {
        $supported['17'] = $false
        $supportLabels['17'] = '[UNSUPPORTED]'
        $supportReasons['17'] = 'Disable-MMAgent cmdlet is not available on this Windows installation.'
    }
    if (-not $states['20']) {
        if ($envProf -and $null -ne $envProf.HasNvmeDisk -and -not [bool]$envProf.HasNvmeDisk) {
            $supported['20'] = $false
            $supportLabels['20'] = '[NO NVME]'
            $supportReasons['20'] = 'No NVMe storage controller or disk was detected on this PC.'
        } elseif ($hasPowerCapFn) {
            $nv1 = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupDisk -SettingGuid $c.GuidNvmeIdleTimeout -DesiredIndex 0 -SchemeGuid $schemeGuid
            if ($nv1 -and -not [bool]$nv1.Supported) {
                $supported['20'] = $false; $supportLabels['20'] = $nv1.Label; $supportReasons['20'] = $nv1.Reason
            }
        }
    }
    if (-not $states['21']) {
        if ($envProf -and $null -ne $envProf.HasNvmeDisk -and -not [bool]$envProf.HasNvmeDisk) {
            $supported['21'] = $false
            $supportLabels['21'] = '[NO NVME]'
            $supportReasons['21'] = 'No NVMe storage controller or disk was detected on this PC.'
        } elseif ($hasPowerCapFn) {
            $nv2 = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupDisk -SettingGuid $c.GuidNvmeNoppme -DesiredIndex 0 -SchemeGuid $schemeGuid
            if ($nv2 -and -not [bool]$nv2.Supported) {
                $supported['21'] = $false; $supportLabels['21'] = $nv2.Label; $supportReasons['21'] = $nv2.Reason
            }
        }
    }
    if (-not $states['23'] -and $usbDevices.Count -eq 0) {
        $supported['23'] = $false
        $supportLabels['23'] = '[NO USB TARGET]'
        $supportReasons['23'] = 'No active USB Root Hub or HID power parameter targets were detected.'
    }
    if (-not $states['25']) {
        if ($nicDevices.Count -eq 0) {
            $supported['25'] = $false
            $supportLabels['25'] = '[NO ACTIVE NIC]'
            $supportReasons['25'] = 'No active physical Ethernet/Wi-Fi adapter was detected.'
        } elseif ($capNics.Count -eq 0) {
            $supported['25'] = $false
            $supportLabels['25'] = '[NO NIC PWR CAP]'
            $supportReasons['25'] = 'Active NIC driver does not expose *EEE, PowerSavingMode, or EnablePME.'
        }
    }

    $resultObj = [PSCustomObject]@{
        HagsUserApplied             = [bool]$HagsUserApplied
        LargeSystemCacheUserApplied = [bool]$LargeSystemCacheUserApplied
        Win32Val                    = $w32
        HagsVal                     = $hags
        States                      = $states
        Labels                      = $labels
        Details                     = $details
        Supported                   = $supported
        SupportLabels               = $supportLabels
        SupportReasons              = $supportReasons
        IfeoGames                   = $ifeoGames
        DynamicHw                   = $DynamicHardware
    }
    if (Get-Command Set-WinXCachedState -ErrorAction SilentlyContinue) {
        Set-WinXCachedState -Scope 'ProTweaks' -Data $resultObj
    }
    return $resultObj
}

# Pure Worker Helper: Export Registry Backup Folder to Desktop (Manual Restore Point lives exclusively in Restore tab)
function Invoke-ProTweakBackupRegSnapshot {
    param(
        $PciDevices = @(),
        $UsbDevices = @(),
        $NicDevices = @()
    )
    $c = Get-ProTweakConstants
    $desktop    = [Environment]::GetFolderPath('Desktop')
    $folderName = "WinX_Utility_Backup_" + (Get-Date -Format 'yyyyMMdd_HHmmss')
    $backupDir  = Join-Path $desktop $folderName
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped Desktop .reg snapshot directory ($backupDir)"
        return [PSCustomObject]@{
            FolderName    = $folderName
            BackupDir     = $backupDir
            ExportedCount = 0
            RevertScript  = (Join-Path $backupDir 'Revert_To_Default.ps1')
        }
    }
    New-Item -Path $backupDir -ItemType Directory -Force | Out-Null
    Write-ProTweakLog -Level 'BACKUP' -Message "Creating Desktop .reg snapshot directory: $backupDir"

    $staticKeys = @(
        @{ Name = '01_Kernel'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' },
        @{ Name = '02_PriorityControl'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' },
        @{ Name = '03_Power'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Power' },
        @{ Name = '04_PowerThrottling'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' },
        @{ Name = '05_Dwm'; Path = 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' },
        @{ Name = '06_GraphicsDrivers'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' },
        @{ Name = '07_GameDVR_Policy'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' },
        @{ Name = '08_GameConfigStore'; Path = 'HKCU\System\GameConfigStore' },
        @{ Name = '09_GameBar'; Path = 'HKCU\Software\Microsoft\GameBar' },
        @{ Name = '10_DeviceGuard'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' },
        @{ Name = '11_Multimedia_SystemProfile'; Path = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' },
        @{ Name = '12_MemoryManagement'; Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' },
        @{ Name = '13_PPM_Subgroup'; Path = "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)" },
        @{ Name = '14_Disk_Subgroup'; Path = "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupDisk)" },
        @{ Name = '15_DataCollection'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' },
        @{ Name = '16_BackgroundUWP'; Path = 'HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' },
        @{ Name = '17_CloudContent'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' },
        @{ Name = '18_WindowsAI'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' },
        @{ Name = '19_WindowsCopilot'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' },
        @{ Name = '20_IFEO'; Path = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options' }
    )

    $revertLines = New-Object System.Collections.ArrayList
    [void]$revertLines.Add('#Requires -Version 5.1')
    [void]$revertLines.Add('$id = [Security.Principal.WindowsIdentity]::GetCurrent()')
    [void]$revertLines.Add('$pr = New-Object Security.Principal.WindowsPrincipal($id)')
    [void]$revertLines.Add('if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {')
    [void]$revertLines.Add('    Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs')
    [void]$revertLines.Add('    exit')
    [void]$revertLines.Add('}')
    [void]$revertLines.Add('$BackupDir = Split-Path -Parent $PSCommandPath')

    $exportedCount = 0
    foreach ($k in $staticKeys) {
        if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $k.Path)) {
            $regFile = "$($k.Name).reg"
            & reg.exe export $k.Path (Join-Path $backupDir $regFile) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) {
                [void]$revertLines.Add("& reg.exe import (Join-Path `$BackupDir '$regFile') | Out-Null")
                Write-ProTweakLog -Level 'BACKUP' -Message "Exported $($k.Path) -> $regFile"
                $exportedCount++
            }
        }
    }

    $pciIdx = 0
    foreach ($pci in @($PciDevices)) {
        $pciIdx++
        if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $pci.MsiPath)) {
            $f = "PCI_$($pciIdx)_MSI.reg"; & reg.exe export $pci.MsiPath (Join-Path $backupDir $f) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { [void]$revertLines.Add("& reg.exe import (Join-Path `$BackupDir '$f') | Out-Null"); $exportedCount++ }
        }
        if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $pci.AffPath)) {
            $f = "PCI_$($pciIdx)_Aff.reg"; & reg.exe export $pci.AffPath (Join-Path $backupDir $f) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { [void]$revertLines.Add("& reg.exe import (Join-Path `$BackupDir '$f') | Out-Null"); $exportedCount++ }
        }
    }
    $usbIdx = 0
    foreach ($usb in @($UsbDevices)) {
        $usbIdx++
        if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $usb.ParamPath)) {
            $f = "USB_$($usbIdx)_Params.reg"; & reg.exe export $usb.ParamPath (Join-Path $backupDir $f) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { [void]$revertLines.Add("& reg.exe import (Join-Path `$BackupDir '$f') | Out-Null"); $exportedCount++ }
        }
    }
    $nicIdx = 0
    foreach ($nic in @($NicDevices)) {
        $nicIdx++
        if (Test-Path -LiteralPath (ConvertTo-ProTweakPsRegPath -WinRegPath $nic.WinPath)) {
            $f = "NIC_$($nicIdx)_Class.reg"; & reg.exe export $nic.WinPath (Join-Path $backupDir $f) /y 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { [void]$revertLines.Add("& reg.exe import (Join-Path `$BackupDir '$f') | Out-Null"); $exportedCount++ }
        }
    }

    $hvOrig = 'Auto'; $bcdOut = ''; $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { $bcdOut = (& bcdedit.exe /enum '{current}' 2>&1) -join "`n" } catch { $bcdOut = '' } finally { $ErrorActionPreference = $prevEap }
    if ($bcdOut -match 'hypervisorlaunchtype\s+Off') { $hvOrig = 'Off' }
    [void]$revertLines.Add("& bcdedit.exe /set hypervisorlaunchtype $hvOrig | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupProcessor) $($c.GuidCoreParking) 10 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupProcessor) $($c.GuidHeteroPolicy) 5 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupProcessor) $($c.GuidIdleDemote) 40 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupProcessor) $($c.GuidIdlePromote) 60 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupDisk) $($c.GuidNvmeIdleTimeout) 100 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setacvalueindex SCHEME_CURRENT $($c.SubgroupDisk) $($c.GuidNvmeNoppme) 1 | Out-Null")
    [void]$revertLines.Add("& powercfg.exe /setactive SCHEME_CURRENT | Out-Null")
    [void]$revertLines.Add("Enable-MMAgent -MemoryCompression -PageCombining -ErrorAction SilentlyContinue")
    [void]$revertLines.Add("& fsutil.exe behavior set disablelastaccess 2 | Out-Null")
    [void]$revertLines.Add("Set-Service -Name DiagTrack -StartupType Automatic -ErrorAction SilentlyContinue")
    [void]$revertLines.Add("Write-Host 'Revert completed. Reboot Windows to finalize all kernel and driver changes.' -ForegroundColor Green")

    $revertScriptPath = Join-Path $backupDir 'Revert_To_Default.ps1'
    $revertLines | Out-File -FilePath $revertScriptPath -Encoding UTF8 -Force
    Write-ProTweakLog -Level 'BACKUP' -Message "Generated standalone revert script ($exportedCount .reg files): $revertScriptPath"

    return [PSCustomObject]@{
        FolderName    = $folderName
        BackupDir     = $backupDir
        ExportedCount = $exportedCount
        RevertScript  = $revertScriptPath
    }
}

function Add-ProTweakIfeoGameTargetWorker {
    param(
        [Parameter(Mandatory = $true)][string]$ExeName,
        [int]$CpuPriority = 3
    )
    $cleanName = [System.IO.Path]::GetFileName($ExeName.Trim())
    if ([string]::IsNullOrWhiteSpace($cleanName)) {
        Write-ProTweakLog -Level 'WARN' -Message 'Please enter or browse a valid .exe filename.'
        return
    }
    if (-not $cleanName.EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase)) { $cleanName = "$cleanName.exe" }
    $perfPath = "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$cleanName\PerfOptions"
    Set-ProTweakRegDwordSafe -WinRegPath $perfPath -ValueName 'CpuPriorityClass' -NewValue $CpuPriority
    Set-ProTweakRegDwordSafe -WinRegPath $perfPath -ValueName 'IoPriority' -NewValue 3
    Set-ProTweakRegDwordSafe -WinRegPath $perfPath -ValueName 'PagePriority' -NewValue 5
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('ProTweaks')
    }
}

function Remove-ProTweakIfeoGameTargetWorker {
    param(
        [Parameter(Mandatory = $true)][string]$ExeName
    )
    $cleanName = $ExeName.Split(' ')[0].Trim()
    if ([string]::IsNullOrWhiteSpace($cleanName) -or $cleanName.StartsWith('(')) { return }
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-ProTweakLog -Level 'INFO' -Message "Simulation mode active: skipped removing IFEO PerfOptions for $cleanName"
        return
    }
    $exePath  = "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$cleanName"
    $perfPath = "$exePath\PerfOptions"
    $psPerf = ConvertTo-ProTweakPsRegPath -WinRegPath $perfPath
    if (Test-Path -LiteralPath $psPerf) {
        Remove-Item -LiteralPath $psPerf -Recurse -Force -ErrorAction SilentlyContinue
        Write-ProTweakLog -Level 'REVERT' -Message "$perfPath | Removed IFEO PerfOptions for $cleanName"
    }
    $psExe = ConvertTo-ProTweakPsRegPath -WinRegPath $exePath
    if (Test-Path -LiteralPath $psExe) {
        $subKeys = @(Get-ChildItem -LiteralPath $psExe -ErrorAction SilentlyContinue)
        $regKey  = Get-Item -LiteralPath $psExe -ErrorAction SilentlyContinue
        if ($null -ne $regKey -and $subKeys.Count -eq 0 -and @($regKey.GetValueNames()).Count -eq 0) {
            Remove-Item -LiteralPath $psExe -Force -ErrorAction SilentlyContinue
        }
    }
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('ProTweaks')
    }
}

# Pure Worker Helper: Apply Selected Tweaks (zero WPF dependencies, manual restore points only, no silent IFEO preseed!)
function Invoke-ProTweakApplyWorker {
    param(
        [string[]]$EligibleIds,
        [string]$Win32Tag = '0x26',
        [bool]$HagsDisabled = $false,
        [bool]$CurrentHagsUserApplied = $false,
        [bool]$CurrentLargeSystemCacheUserApplied = $false,
        $PciTargets = @(),
        $UsbDevices = @(),
        $NicDevices = @(),
        $IfeoTargetsToApply = @()
    )
    $c = Get-ProTweakConstants
    $errorsBefore = [int]$global:WinXJobErrorCount
    if (Get-Command New-WinXProTweakTransactionSnapshot -ErrorAction SilentlyContinue) {
        $null = New-WinXProTweakTransactionSnapshot -EligibleIds $EligibleIds -PciTargets $PciTargets -UsbDevices $UsbDevices -NicDevices $NicDevices -IfeoTargetsToApply $IfeoTargetsToApply
    }
    $eligibleSet = @{}
    foreach ($id in @($EligibleIds)) { $eligibleSet[$id] = $true }
    $total = [Math]::Max($eligibleSet.Count, 1)
    $done  = 0

    if ($eligibleSet.ContainsKey('01')) {
        Step-WinXJob -Status "ProTweaks 01: GlobalTimerResolutionRequests" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests' 1
        $done++
    }
    if ($eligibleSet.ContainsKey('02')) {
        Step-WinXJob -Status "ProTweaks 02: Win32PrioritySeparation" -Percent ([int](($done / $total) * 100))
        $val = switch ($Win32Tag) { '0x2A' { 0x2A } '0x28' { 0x28 } '0x02' { 0x02 } default { 0x26 } }
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' $val
        $done++
    }
    if ($eligibleSet.ContainsKey('03')) {
        Step-WinXJob -Status "ProTweaks 03: PowerThrottlingOff" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff' 1
        $done++
    }
    if ($eligibleSet.ContainsKey('04')) {
        Step-WinXJob -Status "ProTweaks 04: CPU Core Parking" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidCoreParking)" 'Attributes' 2
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidCoreParking, '100') 'APPLY' 'Default' '100% (Core Parking Disabled)' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'APPLY' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($eligibleSet.ContainsKey('05')) {
        Step-WinXJob -Status "ProTweaks 05: Hybrid CPU Thread Scheduling" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidHeteroPolicy)" 'Attributes' 2
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidHeteroPolicy, '2') 'APPLY' '5 (Auto)' '2 (Performant P-Cores)' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'APPLY' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($eligibleSet.ContainsKey('06')) {
        Step-WinXJob -Status "ProTweaks 06: Idle Demote / Promote" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidIdleDemote)" 'Attributes' 2
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidIdlePromote)" 'Attributes' 2
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidIdleDemote, '100') 'APPLY' '40%' '100%' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidIdlePromote, '100') 'APPLY' '60%' '100%' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'APPLY' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($eligibleSet.ContainsKey('07')) {
        Step-WinXJob -Status "ProTweaks 07: Disable S0 Modern Standby" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Power' 'PlatformAoAcOverride' 0
        $done++
    }
    if ($eligibleSet.ContainsKey('08')) {
        Step-WinXJob -Status "ProTweaks 08: Disable VBS & HVCI" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' 0
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'RequirePlatformSecurityFeatures' 0
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 0
        Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/set', 'hypervisorlaunchtype', 'off') 'APPLY' 'Auto' 'Off'
        $done++
    }
    if ($eligibleSet.ContainsKey('09')) {
        Step-WinXJob -Status "ProTweaks 09: Disable MPO" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode' 5
        $done++
    }
    $hagsAppliedFlag = $false
    if ($eligibleSet.ContainsKey('10')) {
        Step-WinXJob -Status "ProTweaks 10: HAGS (HwSchMode)" -Percent ([int](($done / $total) * 100))
        $hags = if ($HagsDisabled) { 1 } else { 2 }
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' $hags
        Set-ProTweakRegDwordSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro10Hags' 1
        $hagsAppliedFlag = $true
        $done++
    }
    if ($eligibleSet.ContainsKey('11')) {
        Step-WinXJob -Status "ProTweaks 11: TDR GPU Timeout Protection" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDelay' 10
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDdiDelay' 10
        $done++
    }
    if ($eligibleSet.ContainsKey('12')) {
        Step-WinXJob -Status "ProTweaks 12: MMCSS Games Profile" -Percent ([int](($done / $total) * 100))
        $mm = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
        Set-ProTweakRegDwordSafe $mm 'GPU Priority' 8
        Set-ProTweakRegDwordSafe $mm 'Priority' 6
        Set-ProTweakRegStringSafe $mm 'Scheduling Category' 'High'
        Set-ProTweakRegStringSafe $mm 'SFIO Priority' 'High'
        $done++
    }
    if ($eligibleSet.ContainsKey('13')) {
        Step-WinXJob -Status "ProTweaks 13: Fullscreen Optimizations" -Percent ([int](($done / $total) * 100))
        $gc = 'HKCU\System\GameConfigStore'
        Set-ProTweakRegDwordSafe $gc 'GameDVR_FSEBehaviorMode' 2
        Set-ProTweakRegDwordSafe $gc 'GameDVR_HonorUserFSEBehaviorMode' 1
        Set-ProTweakRegDwordSafe $gc 'GameDVR_DXGIHonorFSEWindowsCompatible' 1
        $done++
    }
    if ($eligibleSet.ContainsKey('14')) {
        Step-WinXJob -Status "ProTweaks 14: Disable GameDVR" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 0
        Set-ProTweakRegDwordSafe 'HKCU\System\GameConfigStore' 'AppCaptureEnabled' 0
        $done++
    }
    if ($eligibleSet.ContainsKey('15')) {
        Step-WinXJob -Status "ProTweaks 15: Disable Game Bar" -Percent ([int](($done / $total) * 100))
        $gb = 'HKCU\Software\Microsoft\GameBar'
        Set-ProTweakRegDwordSafe $gb 'AutoGameModeEnabled' 0
        Set-ProTweakRegDwordSafe $gb 'AllowAutoGameMode' 0
        Set-ProTweakRegDwordSafe $gb 'UseNexusForGameBarEnabled' 0
        $done++
    }
    if ($eligibleSet.ContainsKey('16')) {
        Step-WinXJob -Status "ProTweaks 16: PCI MSI & Affinity" -Percent ([int](($done / $total) * 100))
        if (@($PciTargets).Count -eq 0) {
            Write-ProTweakLog -Level 'WARN' -Message 'Tweak 16 checked, but no active GPU/xHCI/NIC PCI targets were detected.'
        } else {
            foreach ($pci in @($PciTargets)) {
                Set-ProTweakRegDwordSafe $pci.MsiPath 'MSISupported' ([int]$pci.MsiTarget)
                Set-ProTweakRegDwordSafe $pci.AffPath 'DevicePriority' ([int]$pci.PriTarget)
                $maskBytes = Get-ProTweakBytesFromAffinityTag -Tag ([string]$pci.AffTag)
                if ($null -ne $maskBytes) {
                    Set-ProTweakRegDwordSafe $pci.AffPath 'DevicePolicy' 4
                    Set-ProTweakRegBinarySafe $pci.AffPath 'AssignmentSetOverride' $maskBytes
                } else {
                    Remove-ProTweakRegValueSafe $pci.AffPath 'DevicePolicy'
                    Remove-ProTweakRegValueSafe $pci.AffPath 'AssignmentSetOverride'
                }
            }
        }
        $done++
    }
    if ($eligibleSet.ContainsKey('17')) {
        Step-WinXJob -Status "ProTweaks 17: Disable Memory Compression" -Percent ([int](($done / $total) * 100))
        try {
            if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                Write-ProTweakLog -Level 'INFO' -Message 'Simulation mode active: skipped Disable-MMAgent -MemoryCompression -PageCombining'
            } elseif (Get-Command Disable-MMAgent -ErrorAction SilentlyContinue) {
                Disable-MMAgent -MemoryCompression -PageCombining -ErrorAction Stop
                Write-ProTweakLog -Level 'APPLY' -Message 'Executed Disable-MMAgent -MemoryCompression -PageCombining'
            } else {
                Write-ProTweakLog -Level 'WARN' -Message 'Disable-MMAgent cmdlet unavailable on this Windows edition.'
            }
        } catch {
            Write-ProTweakLog -Level 'ERROR' -Message "Disable-MMAgent failed: $($_.Exception.Message)"
        }
        $done++
    }
    if ($eligibleSet.ContainsKey('18')) {
        Step-WinXJob -Status "ProTweaks 18: Disable Paging Executive" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'DisablePagingExecutive' 1
        $done++
    }
    $lscAppliedFlag = $false
    if ($eligibleSet.ContainsKey('19')) {
        Step-WinXJob -Status "ProTweaks 19: LargeSystemCache = 0" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache' 0
        Set-ProTweakRegDwordSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro19Lsc' 1
        $lscAppliedFlag = $true
        $done++
    }
    if ($eligibleSet.ContainsKey('20')) {
        Step-WinXJob -Status "ProTweaks 20: NVMe Idle Timeout" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupDisk)\$($c.GuidNvmeIdleTimeout)" 'Attributes' 2
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupDisk, $c.GuidNvmeIdleTimeout, '0') 'APPLY' '100 ms' '0 ms' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'APPLY' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($eligibleSet.ContainsKey('21')) {
        Step-WinXJob -Status "ProTweaks 21: NVMe NOPPME Bypass" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupDisk)\$($c.GuidNvmeNoppme)" 'Attributes' 2
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupDisk, $c.GuidNvmeNoppme, '0') 'APPLY' '1 (Enabled)' '0 (Disabled)' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'APPLY' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($eligibleSet.ContainsKey('22')) {
        Step-WinXJob -Status "ProTweaks 22: NTFS Last Access" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disablelastaccess', '1') 'APPLY' '2 (System Managed)' '1 (Disabled)'
        $done++
    }
    if ($eligibleSet.ContainsKey('23')) {
        Step-WinXJob -Status "ProTweaks 23: USB Selective Suspend" -Percent ([int](($done / $total) * 100))
        if (@($UsbDevices).Count -eq 0) {
            Write-ProTweakLog -Level 'WARN' -Message 'Tweak 23 checked, but no active USB/HID power parameters were detected.'
        } else {
            foreach ($u in @($UsbDevices)) {
                Set-ProTweakRegDwordSafe $u.ParamPath 'EnhancedPowerManagementEnabled' 0
                Set-ProTweakRegDwordSafe $u.ParamPath 'SelectiveSuspendEnabled' 0
            }
        }
        $done++
    }
    if ($eligibleSet.ContainsKey('24')) {
        Step-WinXJob -Status "ProTweaks 24: Network Throttling Index" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' ([int]-1)
        $done++
    }
    if ($eligibleSet.ContainsKey('25')) {
        Step-WinXJob -Status "ProTweaks 25: NIC Power Saving" -Percent ([int](($done / $total) * 100))
        $capNics = @($NicDevices | Where-Object {
            if ($null -ne $_.PSObject.Properties['HasAnyPowerCap']) { [bool]$_.HasAnyPowerCap } else { $true }
        })
        if ($capNics.Count -eq 0) {
            Write-ProTweakLog -Level 'WARN' -Message 'Tweak 25 checked, but no physical NIC adapters exposing *EEE, PowerSavingMode, or EnablePME were detected.'
        } else {
            foreach ($n in $capNics) {
                $hasEee = if ($null -ne $n.PSObject.Properties['HasEee']) { [bool]$n.HasEee } else { $true }
                $hasPsm = if ($null -ne $n.PSObject.Properties['HasPsm']) { [bool]$n.HasPsm } else { $true }
                $hasPme = if ($null -ne $n.PSObject.Properties['HasPme']) { [bool]$n.HasPme } else { $true }
                if ($hasEee) { Set-ProTweakRegStringSafe $n.WinPath '*EEE' '0' }
                if ($hasPsm) { Set-ProTweakRegStringSafe $n.WinPath 'PowerSavingMode' '0' }
                if ($hasPme) { Set-ProTweakRegStringSafe $n.WinPath 'EnablePME' '0' }
            }
        }
        $done++
    }
    if ($eligibleSet.ContainsKey('26')) {
        Step-WinXJob -Status "ProTweaks 26: Per-Game IFEO PerfOptions" -Percent ([int](($done / $total) * 100))
        if (@($IfeoTargetsToApply).Count -eq 0) {
            Write-ProTweakLog -Level 'WARN' -Message 'Tweak 26 checked, but no game executables were explicitly entered or configured.'
        } else {
            foreach ($target in @($IfeoTargetsToApply)) {
                Add-ProTweakIfeoGameTargetWorker -ExeName ([string]$target.Exe) -CpuPriority ([int]$target.Cpu)
            }
        }
        $done++
    }

    $effectiveHags = ($CurrentHagsUserApplied -or $hagsAppliedFlag)
    $effectiveLsc  = ($CurrentLargeSystemCacheUserApplied -or $lscAppliedFlag)
    $errorCount = [Math]::Max(0, ([int]$global:WinXJobErrorCount - $errorsBefore))
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('ProTweaks')
    }
    Step-WinXJob -Status "Rescanning ProTweaks hardware & states" -Percent 96
    return [PSCustomObject]@{
        HagsUserApplied             = $effectiveHags
        LargeSystemCacheUserApplied = $effectiveLsc
        ErrorCount                  = $errorCount
        StateData                   = (Get-ProTweakAllStatesData -HagsUserApplied $effectiveHags -ForceRefresh -LargeSystemCacheUserApplied $effectiveLsc)
    }
}

# Pure Worker Helper: Revert Selected ProTweaks (zero WPF dependencies — used by both ProTweaks & Restore Hub!)
function Invoke-ProTweakRevertWorker {
    param(
        [string[]]$Ids,
        [bool]$CurrentHagsUserApplied = $false,
        [bool]$CurrentLargeSystemCacheUserApplied = $false,
        $PciDevices = $null,
        $UsbDevices = $null,
        $NicDevices = $null,
        $IfeoGames = $null
    )
    if ($null -eq $PciDevices -or $null -eq $UsbDevices -or $null -eq $NicDevices) {
        $dyn = Get-ProTweakDynamicHardwareData
        if ($null -eq $PciDevices) { $PciDevices = $dyn.PciDevices }
        if ($null -eq $UsbDevices) { $UsbDevices = $dyn.UsbDevices }
        if ($null -eq $NicDevices) { $NicDevices = $dyn.NicDevices }
    }
    if ($null -eq $IfeoGames) {
        $IfeoGames = Get-ProTweakIfeoGamesData
    }

    $c = Get-ProTweakConstants
    $errorsBefore = [int]$global:WinXJobErrorCount
    $idSet = @{}
    foreach ($id in @($Ids)) { $idSet[$id] = $true }
    $total = [Math]::Max($idSet.Count, 1)
    $done  = 0

    if ($idSet.ContainsKey('01')) { Step-WinXJob -Status "Reverting ProTweaks 01" -Percent ([int](($done / $total) * 100)); Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' 'GlobalTimerResolutionRequests'; $done++ }
    if ($idSet.ContainsKey('02')) { Step-WinXJob -Status "Reverting ProTweaks 02" -Percent ([int](($done / $total) * 100)); Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 2; $done++ }
    if ($idSet.ContainsKey('03')) { Step-WinXJob -Status "Reverting ProTweaks 03" -Percent ([int](($done / $total) * 100)); Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling' 'PowerThrottlingOff'; $done++ }
    if ($idSet.ContainsKey('04')) {
        Step-WinXJob -Status "Reverting ProTweaks 04" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidCoreParking, '10') 'REVERT' '100%' '10% (Default)' -WarnOnError
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidCoreParking)" 'Attributes' 1
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'REVERT' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($idSet.ContainsKey('05')) {
        Step-WinXJob -Status "Reverting ProTweaks 05" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidHeteroPolicy, '5') 'REVERT' '2 (P-Cores)' '5 (Auto)' -WarnOnError
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupProcessor)\$($c.GuidHeteroPolicy)" 'Attributes' 1
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'REVERT' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($idSet.ContainsKey('06')) {
        Step-WinXJob -Status "Reverting ProTweaks 06" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidIdleDemote, '40') 'REVERT' '100%' '40%' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupProcessor, $c.GuidIdlePromote, '60') 'REVERT' '100%' '60%' -WarnOnError
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'REVERT' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($idSet.ContainsKey('07')) { Step-WinXJob -Status "Reverting ProTweaks 07" -Percent ([int](($done / $total) * 100)); Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Power' 'PlatformAoAcOverride'; $done++ }
    if ($idSet.ContainsKey('08')) {
        Step-WinXJob -Status "Reverting ProTweaks 08 (VBS/HVCI — Reboot Required)" -Percent ([int](($done / $total) * 100))
        Write-ProTweakLog -Level 'WARN' -Message 'Reverting Tweak 08 restores Windows VBS/HVCI & hypervisorlaunchtype=auto. A Windows reboot is required to take effect.'
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' 1
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'RequirePlatformSecurityFeatures' 1
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 1
        Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/set', 'hypervisorlaunchtype', 'auto') 'REVERT' 'Off' 'Auto'
        $done++
    }
    if ($idSet.ContainsKey('09')) { Step-WinXJob -Status "Reverting ProTweaks 09" -Percent ([int](($done / $total) * 100)); Remove-ProTweakRegValueSafe 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode'; $done++ }
    $resetHagsFlag = $false
    if ($idSet.ContainsKey('10')) {
        Step-WinXJob -Status "Reverting ProTweaks 10" -Percent ([int](($done / $total) * 100))
        Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2
        Remove-ProTweakRegValueSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro10Hags'
        $resetHagsFlag = $true
        $done++
    }
    if ($idSet.ContainsKey('11')) {
        Step-WinXJob -Status "Reverting ProTweaks 11" -Percent ([int](($done / $total) * 100))
        Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDelay'
        Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'TdrDdiDelay'
        $done++
    }
    if ($idSet.ContainsKey('12')) {
        Step-WinXJob -Status "Reverting ProTweaks 12" -Percent ([int](($done / $total) * 100))
        $mm = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
        Set-ProTweakRegDwordSafe $mm 'GPU Priority' 8
        Set-ProTweakRegDwordSafe $mm 'Priority' 2
        Set-ProTweakRegStringSafe $mm 'Scheduling Category' 'Medium'
        Set-ProTweakRegStringSafe $mm 'SFIO Priority' 'Normal'
        $done++
    }
    if ($idSet.ContainsKey('13')) {
        Step-WinXJob -Status "Reverting ProTweaks 13" -Percent ([int](($done / $total) * 100))
        $gc = 'HKCU\System\GameConfigStore'
        Set-ProTweakRegDwordSafe $gc 'GameDVR_FSEBehaviorMode' 0
        Set-ProTweakRegDwordSafe $gc 'GameDVR_HonorUserFSEBehaviorMode' 0
        Set-ProTweakRegDwordSafe $gc 'GameDVR_DXGIHonorFSEWindowsCompatible' 0
        $done++
    }
    if ($idSet.ContainsKey('14')) {
        Step-WinXJob -Status "Reverting ProTweaks 14" -Percent ([int](($done / $total) * 100))
        Remove-ProTweakRegValueSafe 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
        Set-ProTweakRegDwordSafe 'HKCU\System\GameConfigStore' 'AppCaptureEnabled' 1
        $done++
    }
    if ($idSet.ContainsKey('15')) {
        Step-WinXJob -Status "Reverting ProTweaks 15" -Percent ([int](($done / $total) * 100))
        $gb = 'HKCU\Software\Microsoft\GameBar'
        Set-ProTweakRegDwordSafe $gb 'AutoGameModeEnabled' 1
        Set-ProTweakRegDwordSafe $gb 'AllowAutoGameMode' 1
        Set-ProTweakRegDwordSafe $gb 'UseNexusForGameBarEnabled' 1
        $done++
    }
    if ($idSet.ContainsKey('16')) {
        Step-WinXJob -Status "Reverting ProTweaks 16" -Percent ([int](($done / $total) * 100))
        foreach ($pci in @($PciDevices)) {
            Remove-ProTweakRegValueSafe $pci.AffPath 'DevicePriority'
            Remove-ProTweakRegValueSafe $pci.AffPath 'DevicePolicy'
            Remove-ProTweakRegValueSafe $pci.AffPath 'AssignmentSetOverride'
        }
        $done++
    }
    if ($idSet.ContainsKey('17')) {
        Step-WinXJob -Status "Reverting ProTweaks 17" -Percent ([int](($done / $total) * 100))
        try {
            if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                Write-ProTweakLog -Level 'INFO' -Message 'Simulation mode active: skipped Enable-MMAgent -MemoryCompression -PageCombining'
            } elseif (Get-Command Enable-MMAgent -ErrorAction SilentlyContinue) {
                Enable-MMAgent -MemoryCompression -PageCombining -ErrorAction Stop
                Write-ProTweakLog -Level 'REVERT' -Message 'Executed Enable-MMAgent -MemoryCompression -PageCombining'
            }
        } catch {
            Write-ProTweakLog -Level 'ERROR' -Message "Enable-MMAgent failed: $($_.Exception.Message)"
        }
        $done++
    }
    if ($idSet.ContainsKey('18')) { Step-WinXJob -Status "Reverting ProTweaks 18" -Percent ([int](($done / $total) * 100)); Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'DisablePagingExecutive' 0; $done++ }
    $resetLscFlag = $false
    if ($idSet.ContainsKey('19')) { Step-WinXJob -Status "Reverting ProTweaks 19" -Percent ([int](($done / $total) * 100)); Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache'; Remove-ProTweakRegValueSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Pro19Lsc'; $resetLscFlag = $true; $done++ }
    if ($idSet.ContainsKey('20')) {
        Step-WinXJob -Status "Reverting ProTweaks 20" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupDisk, $c.GuidNvmeIdleTimeout, '100') 'REVERT' '0 ms' '100 ms' -WarnOnError
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupDisk)\$($c.GuidNvmeIdleTimeout)" 'Attributes' 1
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'REVERT' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($idSet.ContainsKey('21')) {
        Step-WinXJob -Status "Reverting ProTweaks 21" -Percent ([int](($done / $total) * 100))
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', 'SCHEME_CURRENT', $c.SubgroupDisk, $c.GuidNvmeNoppme, '1') 'REVERT' '0' '1 (Enabled)' -WarnOnError
        Set-ProTweakRegDwordSafe "HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$($c.SubgroupDisk)\$($c.GuidNvmeNoppme)" 'Attributes' 1
        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', 'SCHEME_CURRENT') 'REVERT' 'Pending' 'Active Scheme Updated' -WarnOnError
        $done++
    }
    if ($idSet.ContainsKey('22')) { Step-WinXJob -Status "Reverting ProTweaks 22" -Percent ([int](($done / $total) * 100)); Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disablelastaccess', '2') 'REVERT' '1' '2 (System Managed)'; $done++ }
    if ($idSet.ContainsKey('23')) {
        Step-WinXJob -Status "Reverting ProTweaks 23" -Percent ([int](($done / $total) * 100))
        foreach ($u in @($UsbDevices)) {
            Set-ProTweakRegDwordSafe $u.ParamPath 'EnhancedPowerManagementEnabled' 1
            Set-ProTweakRegDwordSafe $u.ParamPath 'SelectiveSuspendEnabled' 1
        }
        $done++
    }
    if ($idSet.ContainsKey('24')) { Step-WinXJob -Status "Reverting ProTweaks 24" -Percent ([int](($done / $total) * 100)); Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' 10; $done++ }
    if ($idSet.ContainsKey('25')) {
        Step-WinXJob -Status "Reverting ProTweaks 25" -Percent ([int](($done / $total) * 100))
        $capNics = @($NicDevices | Where-Object {
            if ($null -ne $_.PSObject.Properties['HasAnyPowerCap']) { [bool]$_.HasAnyPowerCap } else { $true }
        })
        foreach ($n in $capNics) {
            $hasEee = if ($null -ne $n.PSObject.Properties['HasEee']) { [bool]$n.HasEee } else { $true }
            $hasPsm = if ($null -ne $n.PSObject.Properties['HasPsm']) { [bool]$n.HasPsm } else { $true }
            $hasPme = if ($null -ne $n.PSObject.Properties['HasPme']) { [bool]$n.HasPme } else { $true }
            if ($hasEee) { Set-ProTweakRegStringSafe $n.WinPath '*EEE' '1' }
            if ($hasPsm) { Set-ProTweakRegStringSafe $n.WinPath 'PowerSavingMode' '1' }
            if ($hasPme) { Set-ProTweakRegStringSafe $n.WinPath 'EnablePME' '1' }
        }
        $done++
    }
    if ($idSet.ContainsKey('26')) {
        Step-WinXJob -Status "Reverting ProTweaks 26 (IFEO)" -Percent ([int](($done / $total) * 100))
        foreach ($g in @($IfeoGames)) { Remove-ProTweakIfeoGameTargetWorker -ExeName ([string]$g.Exe) }
        $done++
    }

    $effectiveHags = ($CurrentHagsUserApplied -and -not $resetHagsFlag)
    $effectiveLsc  = ($CurrentLargeSystemCacheUserApplied -and -not $resetLscFlag)
    $errorCount = [Math]::Max(0, ([int]$global:WinXJobErrorCount - $errorsBefore))
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('ProTweaks')
    }
    return [PSCustomObject]@{
        HagsUserApplied             = $effectiveHags
        LargeSystemCacheUserApplied = $effectiveLsc
        ResetHagsFlag               = $resetHagsFlag
        ResetLscFlag                = $resetLscFlag
        ErrorCount                  = $errorCount
        StateData                   = (Get-ProTweakAllStatesData -HagsUserApplied $effectiveHags -ForceRefresh -LargeSystemCacheUserApplied $effectiveLsc)
    }
}

# ==============================================================================
# UI Thread Render & State Functions (Called strictly on WPF Dispatcher Thread!)
# ==============================================================================

function Set-ProTweakUiBusyState {
    param([bool]$IsBusy, [string]$StatusText = '')
    $pt = $sync.ProTweak
    if ($null -eq $pt) { return }
    $pt.IsBusy = $IsBusy
    foreach ($btnName in @(
        'ProBtnOpenRestoreTab', 'ProBtnRefreshState'
    )) {
        if ($null -ne $sync[$btnName]) { $sync[$btnName].IsEnabled = (-not $IsBusy) }
    }
    if ($null -ne $sync['ProBtnRescanPci']) {
        $is16Active = ($pt.TweakStates.Contains('16') -and [bool]$pt.TweakStates['16'])
        $sync['ProBtnRescanPci'].IsEnabled = ((-not $IsBusy) -and (-not $is16Active))
    }
    if ($null -ne $sync['ProChkTweak26']) {
        $is26Active = ($pt.TweakStates.Contains('26') -and [bool]$pt.TweakStates['26'])
        $is26Supported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey('26')) { [bool]$pt.TweakSupported['26'] } else { $true }
        $sync['ProChkTweak26'].IsEnabled = ((-not $IsBusy) -and (-not $is26Active) -and $is26Supported)
    }
    foreach ($ifeoCtrl in @('ProTxtGameExe', 'ProBtnBrowseExe', 'ProCmbIfeoPriority', 'ProBtnAddGame', 'ProPnlIfeoGames')) {
        if ($null -ne $sync[$ifeoCtrl]) { $sync[$ifeoCtrl].IsEnabled = (-not $IsBusy) }
    }
    Update-ProTweakSelectedQueuePanel
    if (-not [string]::IsNullOrWhiteSpace($StatusText) -and $null -ne $sync.ProTxtPresetSummary) {
        $sync.ProTxtPresetSummary.Text = $StatusText
    }
}

function Update-ProTweakHeaderSubtitle {
    $pt = $sync.ProTweak
    if ($null -eq $pt -or $null -eq $sync.ProTxtHeaderSubtitle) { return }
    $vramText = if ($pt.DetectedVramGb -gt 0) {
        if ($pt.DetectedGpuTopology -eq 'iGPU Only') { "$($pt.DetectedVramGb) GB UMA" } else { "$($pt.DetectedVramGb) GB" }
    } else { 'Unknown' }
    $cpuArch = if ($pt.DetectedIsHybridCpu) { 'Hybrid P+E' } else { 'Uniform' }
    $recHags = if (($pt.DetectedGpuTopology -eq 'iGPU Only') -or ($pt.DetectedVramGb -gt 0 -and $pt.DetectedVramGb -lt 7.5)) { 1 } else { 2 }
    $liveHags = if ($pt.LiveHagsVal -eq 1) { 'Off(1)' } elseif ($pt.LiveHagsVal -eq 2) { 'On(2)' } else { 'Default' }
    $sync.ProTxtHeaderSubtitle.Text = "SPECS [$($pt.DetectedFormFactor)] | CPU: $($pt.DetectedCpuName) ($($pt.DetectedCpuCores)C/$($pt.DetectedCpuThreads)T, $cpuArch) | RAM: $($pt.DetectedRamSpec) | GPU: $($pt.DetectedGpuName) [$($pt.DetectedGpuTopology), VRAM: $vramText, HAGS: $liveHags, Rec HAGS=$recHags] | Build $($pt.OsBuildNumber)"
}

function Get-ProTweakRowToolTipText {
    param([Parameter(Mandatory = $true)][string]$Id)
    $pt = $sync.ProTweak
    if ($null -eq $pt -or -not $pt.Metadata.Contains($Id)) { return $null }
    $meta = $pt.Metadata[$Id]
    $isActive = ($pt.TweakStates.Contains($Id) -and [bool]$pt.TweakStates[$Id])
    $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($Id)) { [bool]$pt.TweakSupported[$Id] } else { $true }
    $unsupLabel = if ($pt.TweakSupportLabels -and $pt.TweakSupportLabels.ContainsKey($Id) -and -not [string]::IsNullOrWhiteSpace([string]$pt.TweakSupportLabels[$Id])) { [string]$pt.TweakSupportLabels[$Id] } else { '[UNSUPPORTED]' }
    $unsupReason = if ($pt.TweakSupportReasons -and $pt.TweakSupportReasons.ContainsKey($Id)) { [string]$pt.TweakSupportReasons[$Id] } else { '' }
    $statusLine = if ($isActive) {
        'Status: [ACTIVE] (Locked to prevent duplicate overwrite - use Tab Restore to revert)'
    } elseif (-not $isSupported) {
        if ([string]::IsNullOrWhiteSpace($unsupReason)) { "Status: $unsupLabel (Not supported or hardware not present on this PC)" }
        else { "Status: $unsupLabel ($unsupReason)" }
    } else {
        'Status: [DEFAULT]'
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("$Id. $($meta.Title)")
    $lines.Add("Target: $($meta.Target)")
    $lines.Add($meta.Restore)
    $lines.Add($statusLine)
    if ($Id -eq '08') {
        $lines.Add('Note: Disabling VBS/HVCI also disables WSL2, Docker Desktop, and Windows Sandbox until reverted.')
    }
    if ($pt.HwHints -and $pt.HwHints.ContainsKey($Id) -and -not [string]::IsNullOrWhiteSpace([string]$pt.HwHints[$Id])) {
        $lines.Add([string]$pt.HwHints[$Id])
    }
    if (Get-Command Get-WinXEntryEnvironmentNote -ErrorAction SilentlyContinue) {
        try {
            $envNote = Get-WinXEntryEnvironmentNote -Metadata $meta
            if (-not [string]::IsNullOrWhiteSpace($envNote)) {
                $lines.Add("[Pre-flight] $envNote")
            }
        } catch { }
    }
    $lines.Add("Category: ProTweaks #$Id ($($meta.Cat))")
    return ($lines -join "`n")
}

function Update-ProTweakRowToolTips {
    param([string]$Id = '')
    $pt = $sync.ProTweak
    if ($null -eq $pt) { return }
    $ids = if ([string]::IsNullOrWhiteSpace($Id)) { @($pt.Metadata.Keys) } else { @($Id) }
    foreach ($tid in $ids) {
        $tip = Get-ProTweakRowToolTipText -Id $tid
        if ([string]::IsNullOrWhiteSpace($tip)) { continue }
        $row = $sync["ProRow$tid"]
        if ($null -ne $row) {
            $row.ToolTip = $null
            $row.Background = $null
            $headerDock = $null
            if ($row.Child -is [System.Windows.Controls.DockPanel]) {
                $headerDock = $row.Child
            } elseif ($row.Child -is [System.Windows.Controls.StackPanel]) {
                foreach ($ch in $row.Child.Children) {
                    if ($ch -is [System.Windows.Controls.DockPanel]) {
                        $headerDock = $ch
                        break
                    }
                }
            }
            if ($null -ne $headerDock) {
                $headerDock.ToolTip = $null
                foreach ($ch in $headerDock.Children) {
                    if ($ch -is [System.Windows.Controls.WrapPanel]) {
                        $ch.ToolTip = $null
                        $ch.Background = $null
                        $ch.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left
                        if ($ch.Children.Count -gt 0 -and $ch.Children[0] -is [System.Windows.Controls.TextBlock]) {
                            $titleTb = $ch.Children[0]
                            $titleTb.Background = [System.Windows.Media.Brushes]::Transparent
                            $titleTb.ToolTip = $tip
                        }
                    }
                }
            }
        }
        $chk = $sync["ProChkTweak$tid"]
        if ($null -ne $chk) {
            $chk.ToolTip = $null
        }
    }
}

function Set-ProTweakRowHwHint {
    param([Parameter(Mandatory = $true)][string]$RowNum, [string]$HintText = '')
    $pt = $sync.ProTweak
    if ($null -ne $pt -and $null -ne $pt.HwHints) {
        $pt.HwHints[$RowNum] = $HintText
    }
    Update-ProTweakRowToolTips -Id $RowNum
}

function Update-ProTweakHardwareHints {
    $pt = $sync.ProTweak
    if ($pt.DetectedIsHybridCpu) { Set-ProTweakRowHwHint '05' "Hardware Note [Rec: Hybrid P+E]: $($pt.DetectedCpuName) ($($pt.DetectedCpuCores)C/$($pt.DetectedCpuThreads)T) supports Performant P-Core thread routing." }
    else { Set-ProTweakRowHwHint '05' "Hardware Note [Skip: Uniform CPU]: $($pt.DetectedCpuName) has uniform cores (no P+E heterogeneity). Auto/Safe presets skip Tweak 05." }

    switch ($pt.DetectedGpuTopology) {
        'Hybrid (Optimus)' {
            Set-ProTweakRowHwHint '09' 'Hardware Note [Hybrid Optimus]: Display scans out via iGPU. Disable MPO only if seeing VRR flicker or alt-tab stutter.'
            Set-ProTweakRowHwHint '13' 'Hardware Note [Hybrid Optimus]: Keep Fullscreen Optimizations enabled (unchecked) for Windows Flip-Model scanout unless needed.'
        }
        'MUX Switch (dGPU Direct)' {
            Set-ProTweakRowHwHint '09' 'Hardware Note [Rec: MUX Direct]: MUX Switch routes display directly to dGPU; safe to disable MPO for VRR/DWM stability.'
            Set-ProTweakRowHwHint '13' 'Hardware Note [MUX Direct]: Direct dGPU scanout supports true Exclusive Fullscreen bypass.'
        }
        default { Set-ProTweakRowHwHint '09' ''; Set-ProTweakRowHwHint '13' '' }
    }
    $recHags = if (($pt.DetectedGpuTopology -eq 'iGPU Only') -or ($pt.DetectedVramGb -gt 0 -and $pt.DetectedVramGb -lt 7.5)) { 1 } else { 2 }
    $liveHagsDesc = if ($pt.LiveHagsVal -eq 1) { 'Disabled (HwSchMode=1)' } elseif ($pt.LiveHagsVal -eq 2) { 'Enabled (HwSchMode=2)' } else { 'Windows Default' }
    Set-ProTweakRowHwHint '10' "Hardware Note [Live: $liveHagsDesc | Rec: HAGS=$recHags]: Detected $($pt.DetectedGpuName) [$($pt.DetectedGpuTopology), $($pt.DetectedVramGb) GB VRAM]. Note: HwSchMode 1 = Off (Disabled), 2 = On (Enabled)."
    if ($pt.DetectedRamGb -gt 0 -and $pt.DetectedRamGb -le 16) {
        Set-ProTweakRowHwHint '17' "Hardware Note [Skip: $($pt.DetectedRamSpec)]: <=16 GB RAM detected. Keep Memory Compression enabled to avoid commit exhaustion."
        Set-ProTweakRowHwHint '18' "Hardware Note [Skip: $($pt.DetectedRamSpec)]: <=16 GB RAM detected. Keep kernel executive paging at Windows default."
    } elseif ($pt.DetectedRamGb -ge 24) {
        Set-ProTweakRowHwHint '17' "Hardware Note [Rec: $($pt.DetectedRamSpec)]: >=24 GB RAM detected. Safe to disable Memory Compression & Page Combining."
        Set-ProTweakRowHwHint '18' "Hardware Note [Rec: $($pt.DetectedRamSpec)]: >=24 GB RAM detected. Safe to lock kernel drivers in physical RAM."
    } else { Set-ProTweakRowHwHint '17' ''; Set-ProTweakRowHwHint '18' '' }
}

function Apply-ProTweakHardwareToUi {
    param([Parameter(Mandatory = $true)]$HwData)
    $pt = $sync.ProTweak
    $pt.DetectedFormFactor  = $HwData.FormFactor
    $pt.DetectedOnBattery   = if ($null -ne $HwData.PSObject.Properties['OnBattery']) { [bool]$HwData.OnBattery } else { $false }
    $pt.DetectedHasNvmeDisk = if ($null -ne $HwData.PSObject.Properties['HasNvmeDisk']) { $HwData.HasNvmeDisk } else { $null }
    $pt.DetectedCpuName     = $HwData.CpuName
    $pt.DetectedCpuCores    = $HwData.CpuCores
    $pt.DetectedCpuThreads  = $HwData.CpuThreads
    $pt.DetectedIsHybridCpu = $HwData.IsHybridCpu
    $pt.DetectedRamGb       = $HwData.RamGb
    $pt.DetectedRamSpec     = $HwData.RamSpec
    $pt.DetectedGpuName     = $HwData.GpuName
    $pt.DetectedGpuTopology = $HwData.GpuTopology
    $pt.DetectedVramGb      = $HwData.VramGb
    if ($null -eq $pt.LiveHagsVal -and $null -ne $HwData.PSObject.Properties['HagsMode']) {
        $pt.LiveHagsVal = $HwData.HagsMode
    }

    if ($pt.LiveHagsVal -eq 1) {
        $sync.ProRbHagsDisabled.IsChecked = $true
    } elseif ($pt.LiveHagsVal -eq 2) {
        $sync.ProRbHagsEnabled.IsChecked = $true
    } elseif (($pt.DetectedGpuTopology -eq 'iGPU Only') -or ($pt.DetectedVramGb -gt 0 -and $pt.DetectedVramGb -lt 7.5)) {
        $sync.ProRbHagsDisabled.IsChecked = $true
    } else {
        $sync.ProRbHagsEnabled.IsChecked = $true
    }
    Update-ProTweakHeaderSubtitle
    Update-ProTweakHardwareHints
}

function Apply-ProTweakDynamicHardwareToUi {
    param([Parameter(Mandatory = $true)]$DynData)
    $pt = $sync.ProTweak
    $pt.DetectedPciDevices.Clear(); $pt.DetectedUsbDevices.Clear(); $pt.DetectedNicDevices.Clear()
    $sync.ProPnlPciRows.Children.Clear(); $sync.ProLstUsbDevices.Items.Clear(); $sync.ProLstNicDevices.Items.Clear()

    foreach ($p in @($DynData.PciDevices)) {
        $rowBorder = New-Object System.Windows.Controls.Border
        $rowBorder.BorderThickness = New-Object System.Windows.Thickness(0,0,0,1)
        $rowBorder.Padding = New-Object System.Windows.Thickness(4,7,4,7)
        $rowBorder.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'BorderColor')

        $rowGrid = New-Object System.Windows.Controls.Grid
        $col0 = New-Object System.Windows.Controls.ColumnDefinition; $col0.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = New-Object System.Windows.GridLength(86)
        $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = New-Object System.Windows.GridLength(122)
        $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = New-Object System.Windows.GridLength(125)
        $rowGrid.ColumnDefinitions.Add($col0); $rowGrid.ColumnDefinitions.Add($col1); $rowGrid.ColumnDefinitions.Add($col2); $rowGrid.ColumnDefinitions.Add($col3)

        $txtStack = New-Object System.Windows.Controls.StackPanel
        $lblName = New-Object System.Windows.Controls.TextBlock
        $lblName.Text = "[$($p.Category)] $($p.Description)"; $lblName.FontWeight = 'SemiBold'
        $lblName.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $lblName.TextTrimming = 'CharacterEllipsis'
        $lblName.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'MainForegroundColor')

        $lblPath = New-Object System.Windows.Controls.TextBlock
        $lblPath.Text = $p.InstanceId
        $lblPath.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $lblPath.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $lblPath.TextTrimming = 'CharacterEllipsis'
        $lblPath.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
        [void]$txtStack.Children.Add($lblName); [void]$txtStack.Children.Add($lblPath)
        [System.Windows.Controls.Grid]::SetColumn($txtStack, 0)

        $chkMsi = New-Object System.Windows.Controls.CheckBox
        $chkMsi.Content = 'MSI'; $chkMsi.Style = $sync.Form.Resources['ProPillSwitch']
        $chkMsi.IsChecked = ($p.MsiVal -eq 1); $chkMsi.VerticalAlignment = 'Center'
        $chkMsi.Margin = New-Object System.Windows.Thickness(6,0,4,0)
        [System.Windows.Controls.Grid]::SetColumn($chkMsi, 1)

        $cmbPri = New-Object System.Windows.Controls.ComboBox
        $cmbPri.Style = $sync.Form.Resources['ProStudioComboBox']
        $cmbPri.Margin = New-Object System.Windows.Thickness(4,0,4,0)
        foreach ($pItem in @(@{Text='1 - Low';Tag=1}, @{Text='2 - Normal';Tag=2}, @{Text='3 - High';Tag=3})) {
            $ci = New-Object System.Windows.Controls.ComboBoxItem; $ci.Content = $pItem.Text; $ci.Tag = $pItem.Tag; [void]$cmbPri.Items.Add($ci)
        }
        $cmbPri.SelectedIndex = if ($p.PriVal -eq 1) { 0 } elseif ($p.PriVal -eq 3) { 2 } else { 1 }
        [System.Windows.Controls.Grid]::SetColumn($cmbPri, 2)

        $cmbAff = New-Object System.Windows.Controls.ComboBox
        $cmbAff.Style = $sync.Form.Resources['ProStudioComboBox']
        $cmbAff.Margin = New-Object System.Windows.Thickness(4,0,0,0)
        foreach ($aItem in @(@{Text='Auto';Tag='Auto'}, @{Text='Core 2';Tag='Core2'}, @{Text='Core 4';Tag='Core4'}, @{Text='Core 6';Tag='Core6'})) {
            $ci = New-Object System.Windows.Controls.ComboBoxItem; $ci.Content = $aItem.Text; $ci.Tag = $aItem.Tag; [void]$cmbAff.Items.Add($ci)
        }
        $cmbAff.SelectedIndex = switch ($p.AffTag) { 'Core2'{1} 'Core4'{2} 'Core6'{3} default{0} }
        [System.Windows.Controls.Grid]::SetColumn($cmbAff, 3)

        [void]$rowGrid.Children.Add($txtStack); [void]$rowGrid.Children.Add($chkMsi); [void]$rowGrid.Children.Add($cmbPri); [void]$rowGrid.Children.Add($cmbAff)
        $rowBorder.Child = $rowGrid
        [void]$sync.ProPnlPciRows.Children.Add($rowBorder)
        [void]$pt.DetectedPciDevices.Add([PSCustomObject]@{ Category=$p.Category; Description=$p.Description; WinPath=$p.WinPath; MsiPath=$p.MsiPath; AffPath=$p.AffPath; ChkMsi=$chkMsi; CmbPri=$cmbPri; CmbAff=$cmbAff })
    }

    if ($pt.DetectedPciDevices.Count -eq 0) {
        $emptyTxt = New-Object System.Windows.Controls.TextBlock
        $emptyTxt.Text = '(No active PCI GPU/xHCI/NIC devices matched)'
        $emptyTxt.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $emptyTxt.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $emptyTxt.Padding = New-Object System.Windows.Thickness(4,6,4,6)
        $emptyTxt.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
        [void]$sync.ProPnlPciRows.Children.Add($emptyTxt)
    }

    foreach ($u in @($DynData.UsbDevices)) {
        [void]$pt.DetectedUsbDevices.Add([PSCustomObject]@{ Description=$u.Description; ParamPath=$u.ParamPath })
        [void]$sync.ProLstUsbDevices.Items.Add($u.DisplayText)
    }
    if ($pt.DetectedUsbDevices.Count -eq 0) { [void]$sync.ProLstUsbDevices.Items.Add('(No active USB Root Hubs or HID controllers matched)') }

    foreach ($n in @($DynData.NicDevices)) {
        $hasEee = if ($null -ne $n.PSObject.Properties['HasEee']) { [bool]$n.HasEee } else { $true }
        $hasPsm = if ($null -ne $n.PSObject.Properties['HasPsm']) { [bool]$n.HasPsm } else { $true }
        $hasPme = if ($null -ne $n.PSObject.Properties['HasPme']) { [bool]$n.HasPme } else { $true }
        $hasAnyCap = if ($null -ne $n.PSObject.Properties['HasAnyPowerCap']) { [bool]$n.HasAnyPowerCap } else { ($hasEee -or $hasPsm -or $hasPme) }
        [void]$pt.DetectedNicDevices.Add([PSCustomObject]@{
            Description    = $n.Description
            WinPath        = $n.WinPath
            HasEee         = $hasEee
            HasPsm         = $hasPsm
            HasPme         = $hasPme
            HasAnyPowerCap = $hasAnyCap
        })
        [void]$sync.ProLstNicDevices.Items.Add($n.DisplayText)
    }
    if ($pt.DetectedNicDevices.Count -eq 0) { [void]$sync.ProLstNicDevices.Items.Add('(No physical NIC class adapters matched)') }
}

function Apply-ProTweakIfeoGamesToUi {
    param($IfeoGames = @())
    $pt = $sync.ProTweak
    $pt.ConfiguredIfeoGames.Clear()
    $panel = $sync.ProPnlIfeoGames
    if ($null -eq $panel) { return }
    $panel.Children.Clear()
    foreach ($g in @($IfeoGames)) {
        [void]$pt.ConfiguredIfeoGames.Add([PSCustomObject]@{ Exe = $g.Exe; Cpu = $g.Cpu })

        $gBorder = New-Object System.Windows.Controls.Border
        $gBorder.BorderThickness = New-Object System.Windows.Thickness(0,0,0,1)
        $gBorder.Padding = New-Object System.Windows.Thickness(4,5,4,5)
        $gBorder.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'BorderColor')
        $gDock = New-Object System.Windows.Controls.DockPanel

        $btnDel = New-Object System.Windows.Controls.Button
        $btnDel.Content = 'Remove'; $btnDel.Tag = $g.Exe; $btnDel.Style = $sync.Form.Resources['ProStudioButton']
        $btnDel.Padding = New-Object System.Windows.Thickness(8,3,8,3)
        $btnDel.SetResourceReference([System.Windows.Controls.Button]::FontFamilyProperty, 'FontFamily')
        $btnDel.SetResourceReference([System.Windows.Controls.Button]::FontSizeProperty, 'SmallTextFontSize')
        $btnDel.Margin = New-Object System.Windows.Thickness(8,0,0,0)
        $btnDel.Add_Click({
            param($sender, $e)
            $null = $e
            $targetExe = [string]$sender.Tag
            $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
            $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
            Set-ProTweakUiBusyState -IsBusy $true -StatusText "Removing IFEO target '$targetExe'..."
            Start-WinXJob -Name "ProTweaks: Remove IFEO" -Description "Removing IFEO target $targetExe" -QueueIfBusy -Parameters @{
                ExeName                     = $targetExe
                HagsUserApplied             = $hagsUser
                LargeSystemCacheUserApplied = $lscUser
            } -ScriptBlock {
                param($ExeName, $HagsUserApplied, $LargeSystemCacheUserApplied)
                $st = $null
                $errMsg = $null
                try {
                    Remove-ProTweakIfeoGameTargetWorker -ExeName $ExeName
                    $st = Get-ProTweakAllStatesData -HagsUserApplied $HagsUserApplied -ForceRefresh -LargeSystemCacheUserApplied $LargeSystemCacheUserApplied
                } catch {
                    $errMsg = $_.Exception.Message
                } finally {
                    Invoke-WPFUIThread -Parameters @{ StateData = $st; ErrMsg = $errMsg } -ScriptBlock {
                        param($StateData, $ErrMsg)
                        if ($sync.InitializedTabs["ProTweaks"]) {
                            if ($StateData) { Apply-ProTweakStatesToUi -StateData $StateData }
                            if ($ErrMsg) {
                                Write-ProTweakLog -Level 'ERROR' -Message "Failed removing IFEO target: $ErrMsg"
                                Set-ProTweakUiBusyState -IsBusy $false -StatusText "Error removing IFEO target: $ErrMsg"
                            } else {
                                Set-ProTweakUiBusyState -IsBusy $false -StatusText "Removed IFEO target."
                            }
                        }
                    }
                }
            }
        })
        [System.Windows.Controls.DockPanel]::SetDock($btnDel, [System.Windows.Controls.Dock]::Right)

        $lblGame = New-Object System.Windows.Controls.TextBlock
        $lblGame.Text = $g.DisplayText
        $lblGame.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $lblGame.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $lblGame.VerticalAlignment = 'Center'; $lblGame.TextTrimming = 'CharacterEllipsis'
        $lblGame.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'MainForegroundColor')
        [void]$gDock.Children.Add($btnDel); [void]$gDock.Children.Add($lblGame); $gBorder.Child = $gDock; [void]$panel.Children.Add($gBorder)
    }

    if ($pt.ConfiguredIfeoGames.Count -eq 0) {
        $emptyGame = New-Object System.Windows.Controls.TextBlock
        $emptyGame.Text = '(No Per-Game IFEO PerfOptions targets configured)'
        $emptyGame.SetResourceReference([System.Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $emptyGame.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $emptyGame.Padding = New-Object System.Windows.Thickness(4,6,4,6)
        $emptyGame.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
        [void]$panel.Children.Add($emptyGame)
    }
}

function Apply-ProTweakStatesToUi {
    param([Parameter(Mandatory = $true)]$StateData)
    $pt = $sync.ProTweak
    if ($null -ne $StateData.DynamicHw) {
        Apply-ProTweakDynamicHardwareToUi -DynData $StateData.DynamicHw
    }
    $hasSuppMap = ($null -ne $StateData.PSObject.Properties['Supported'] -and $null -ne $StateData.Supported)
    $hasSuppLbl = ($null -ne $StateData.PSObject.Properties['SupportLabels'] -and $null -ne $StateData.SupportLabels)
    $hasSuppRsn = ($null -ne $StateData.PSObject.Properties['SupportReasons'] -and $null -ne $StateData.SupportReasons)
    foreach ($id in $pt.Metadata.Keys) {
        $isActive = [bool]$StateData.States[$id]
        $isSupported = if ($hasSuppMap -and $StateData.Supported.ContainsKey($id)) { [bool]$StateData.Supported[$id] } else { $true }
        $unsupLabel = if ($hasSuppLbl -and $StateData.SupportLabels.ContainsKey($id) -and -not [string]::IsNullOrWhiteSpace([string]$StateData.SupportLabels[$id])) { [string]$StateData.SupportLabels[$id] } else { '[UNSUPPORTED]' }
        $unsupReason = if ($hasSuppRsn -and $StateData.SupportReasons.ContainsKey($id)) { [string]$StateData.SupportReasons[$id] } else { '' }
        $pt.TweakSupported[$id] = $isSupported
        $pt.TweakSupportLabels[$id] = $unsupLabel
        $pt.TweakSupportReasons[$id] = $unsupReason
        $label = if ($StateData.Labels.ContainsKey($id) -and $isActive) { [string]$StateData.Labels[$id] } else { '[ACTIVE]' }
        Set-ProTweakBadgeState "ProBadge$id" $isActive $label -IsSupported $isSupported -UnsupportedLabel $unsupLabel
    }
    if ($StateData.States['02'] -and $null -ne $StateData.PSObject.Properties['Win32Val'] -and $null -ne $StateData.Win32Val -and $null -ne $sync.ProCmbWin32Priority) {
        $activeWin32Tag = "0x$("{0:X2}" -f [int]$StateData.Win32Val)"
        for ($idx = 0; $idx -lt $sync.ProCmbWin32Priority.Items.Count; $idx++) {
            if ([string]$sync.ProCmbWin32Priority.Items[$idx].Tag -eq $activeWin32Tag) {
                $sync.ProCmbWin32Priority.SelectedIndex = $idx
                break
            }
        }
    }
    if ($null -ne $StateData.PSObject.Properties['HagsVal']) {
        $pt.LiveHagsVal = $StateData.HagsVal
        if ($StateData.HagsVal -eq 1 -and $null -ne $sync.ProRbHagsDisabled) {
            $sync.ProRbHagsDisabled.IsChecked = $true
        } elseif ($StateData.HagsVal -eq 2 -and $null -ne $sync.ProRbHagsEnabled) {
            $sync.ProRbHagsEnabled.IsChecked = $true
        } elseif (($pt.DetectedGpuTopology -eq 'iGPU Only') -or ($pt.DetectedVramGb -gt 0 -and $pt.DetectedVramGb -lt 7.5)) {
            if ($null -ne $sync.ProRbHagsDisabled) { $sync.ProRbHagsDisabled.IsChecked = $true }
        } else {
            if ($null -ne $sync.ProRbHagsEnabled) { $sync.ProRbHagsEnabled.IsChecked = $true }
        }
    }
    Update-ProTweakHeaderSubtitle
    Update-ProTweakHardwareHints
    Apply-ProTweakIfeoGamesToUi -IfeoGames $StateData.IfeoGames
    Update-ProTweakSelectedQueuePanel
}

function Set-ProTweakCategoryFilter {
    param([ValidateSet('All', 'CPU', 'GPU', 'PCI', 'MEM', 'NET', 'IFEO')][string]$Category)
    $sync.ProTweak.ActiveCategory = $Category
    $catMap = @{ 'All'='ProBtnCatAll'; 'CPU'='ProBtnCatCpu'; 'GPU'='ProBtnCatGpu'; 'PCI'='ProBtnCatPci'; 'MEM'='ProBtnCatMem'; 'NET'='ProBtnCatNet'; 'IFEO'='ProBtnCatIfeo' }
    foreach ($key in $catMap.Keys) {
        $btn = $sync[$catMap[$key]]
        if ($null -eq $btn) { continue }
        if ($key -eq $Category) {
            $btn.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'ButtonTweaksBackgroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ButtonTweaksForegroundColor')
        } else {
            $btn.Background = [System.Windows.Media.Brushes]::Transparent
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'LinkForegroundColor')
        }
    }
    Update-ProTweakRowFilter
}

function Update-ProTweakRowFilter {
    $pt = $sync.ProTweak
    $rawQuery = $sync.ProTxtSearch.Text
    $query = if ($null -eq $rawQuery) { '' } else { $rawQuery.Trim().ToLowerInvariant() }
    if ($null -ne $sync.ProTxtSearchWatermark) {
        $sync.ProTxtSearchWatermark.Visibility = if ([string]::IsNullOrEmpty($rawQuery)) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
    }
    foreach ($id in $pt.Metadata.Keys) {
        $meta = $pt.Metadata[$id]
        $row  = $sync["ProRow$id"]
        if ($null -eq $row) { continue }
        $catMatch = ($pt.ActiveCategory -eq 'All') -or ($meta.Cat -eq $pt.ActiveCategory)
        $txtMatch = [string]::IsNullOrEmpty($query) -or ($meta.Title.ToLowerInvariant().Contains($query)) -or ($meta.Target.ToLowerInvariant().Contains($query)) -or ($meta.Search.ToLowerInvariant().Contains($query))
        if ($catMatch -and $txtMatch) { $row.Visibility = [System.Windows.Visibility]::Visible }
        else { $row.Visibility = [System.Windows.Visibility]::Collapsed }
    }
    Update-ProTweakSelectedQueuePanel
}

function Set-ProTweakQueueModeUi {
    param([ValidateSet('Apply', 'InspectActive')][string]$Mode)
    $null = $Mode
    if ($null -ne $sync.ProTweak) { $sync.ProTweak.QueueMode = 'Apply' }
    if ($null -ne $sync.ProNormalActionGrid) { $sync.ProNormalActionGrid.Visibility = [System.Windows.Visibility]::Visible }
    Update-ProTweakSelectedQueuePanel
}

function Update-ProTweakSelectedQueuePanel {
    $pt = $sync.ProTweak
    if ($null -eq $pt) { return }
    $totalCount = $pt.Metadata.Count
    $selectedCount = 0
    foreach ($id in $pt.Metadata.Keys) {
        $isActive = ($pt.TweakStates.Contains($id) -and $pt.TweakStates[$id])
        $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($id)) { [bool]$pt.TweakSupported[$id] } else { $true }
        $chk = $sync["ProChkTweak$id"]
        if (-not $isActive -and $isSupported -and $null -ne $chk -and [bool]$chk.IsChecked) {
            $selectedCount++
        }
    }
    if ($null -ne $sync.ProTxtExplorerCount) {
        $sync.ProTxtExplorerCount.Text = "$selectedCount/$totalCount options selected"
    }
    if ($null -ne $sync.ProTxtSummaryCount) {
        $sync.ProTxtSummaryCount.Text = if ($selectedCount -eq 1) { "1 option selected" } else { "$selectedCount options selected" }
    }
    if ($null -ne $sync.ProBtnApplySelected) {
        $sync.ProBtnApplySelected.IsEnabled = ($selectedCount -gt 0) -and (-not [bool]$pt.IsBusy)
    }
}

function Set-ProTweakRowActiveLockBanner {
    param([Parameter(Mandatory = $true)][string]$RowNum, [Parameter(Mandatory = $true)][bool]$IsLocked)
    $row = $sync["ProRow$RowNum"]
    if ($null -eq $row) { return }
    $row.Opacity = if ($IsLocked) { 0.62 } else { 1.0 }
}

function Set-ProTweakBadgeState {
    param(
        [Parameter(Mandatory = $true)][string]$BadgeName,
        [Parameter(Mandatory = $true)][bool]$IsActive,
        [string]$ActiveLabel = '[ACTIVE]',
        [bool]$IsSupported = $true,
        [string]$UnsupportedLabel = '[UNSUPPORTED]'
    )
    $pt = $sync.ProTweak
    $tweakIdNum = $BadgeName.Replace('ProBadge', '')
    $pt.TweakStates[$tweakIdNum] = $IsActive
    $badge = $sync[$BadgeName]
    if ($null -ne $badge) {
        if ($IsActive) {
            $badge.Text = $ActiveLabel; $badge.FontWeight = 'Bold'
            $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'MainForegroundColor')
        } elseif (-not $IsSupported) {
            $badge.Text = if ([string]::IsNullOrWhiteSpace($UnsupportedLabel)) { '[UNSUPPORTED]' } else { $UnsupportedLabel }
            $badge.FontWeight = 'SemiBold'
            $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
        } else {
            $badge.Text = '[DEFAULT]'; $badge.FontWeight = 'Normal'
            $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
        }
    }
    $chk = $sync["ProChkTweak$tweakIdNum"]
    if ($null -ne $chk) {
        $prevSup = $pt.SuppressQueueSync; $pt.SuppressQueueSync = $true
        try {
            if ($IsActive -or (-not $IsSupported)) {
                $chk.IsChecked = $false; $chk.IsEnabled = $false
            } else {
                $chk.IsEnabled = $true
            }
        } finally { $pt.SuppressQueueSync = $prevSup }
    }
    switch ($tweakIdNum) {
        '02' { $sync.ProCmbWin32Priority.IsEnabled = ((-not $IsActive) -and $IsSupported) }
        '10' { $sync.ProRbHagsDisabled.IsEnabled = ((-not $IsActive) -and $IsSupported); $sync.ProRbHagsEnabled.IsEnabled = ((-not $IsActive) -and $IsSupported) }
        '16' { $sync.ProPnlPciRows.IsEnabled = ((-not $IsActive) -and $IsSupported); $sync.ProBtnRescanPci.IsEnabled = ((-not $IsActive) -and (-not [bool]$pt.IsBusy)) }
        '26' { $sync.ProTxtGameExe.IsEnabled = $true; $sync.ProBtnBrowseExe.IsEnabled = $true; $sync.ProCmbIfeoPriority.IsEnabled = $true; $sync.ProBtnAddGame.IsEnabled = $true; $sync.ProPnlIfeoGames.IsEnabled = $true }
    }
    $row = $sync["ProRow$tweakIdNum"]
    if ($IsActive) {
        Set-ProTweakRowActiveLockBanner -RowNum $tweakIdNum -IsLocked $true
    } elseif (-not $IsSupported) {
        if ($null -ne $row) { $row.Opacity = 0.48 }
    } else {
        Set-ProTweakRowActiveLockBanner -RowNum $tweakIdNum -IsLocked $false
    }
    Update-ProTweakRowToolTips -Id $tweakIdNum
}

function Invoke-ProTweakLogAuditSummary {
    $pt = $sync.ProTweak
    $activeList = New-Object System.Collections.ArrayList; $defaultList = New-Object System.Collections.ArrayList; $unsupList = New-Object System.Collections.ArrayList
    foreach ($k in $pt.Metadata.Keys) {
        $label = "$k. $($pt.Metadata[$k].Title)"
        $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($k)) { [bool]$pt.TweakSupported[$k] } else { $true }
        if ($pt.TweakStates.Contains($k) -and $pt.TweakStates[$k]) { [void]$activeList.Add($label) }
        elseif (-not $isSupported) {
            $uTag = if ($pt.TweakSupportLabels -and $pt.TweakSupportLabels.ContainsKey($k)) { [string]$pt.TweakSupportLabels[$k] } else { '[UNSUPPORTED]' }
            [void]$unsupList.Add("$label $uTag")
        }
        else { [void]$defaultList.Add($label) }
    }
    Write-ProTweakLog -Level 'AUDIT' -Message "=== LIVE SYSTEM AUDIT SUMMARY (ACTIVE: $($activeList.Count) | DEFAULT: $($defaultList.Count) | UNSUPPORTED: $($unsupList.Count)) ==="
    if ($activeList.Count -gt 0) { Write-ProTweakLog -Level 'AUDIT' -Message "[ACTIVE] ($($activeList.Count)): $($activeList -join ' | ')" }
    else { Write-ProTweakLog -Level 'AUDIT' -Message "[ACTIVE] (0): None" }
    if ($unsupList.Count -gt 0) { Write-ProTweakLog -Level 'AUDIT' -Message "[UNSUPPORTED] ($($unsupList.Count)): $($unsupList -join ' | ')" }
    if ($defaultList.Count -gt 0) { Write-ProTweakLog -Level 'AUDIT' -Message "[DEFAULT] ($($defaultList.Count)): $($defaultList -join ' | ')" }
    else { Write-ProTweakLog -Level 'AUDIT' -Message "[DEFAULT] (0): None" }
}

# Note: Registry .reg snapshot export & Windows System Restore Point creation are centralized in the Restore tab.

function Invoke-ProTweakApplySelected {
    $pt = $sync.ProTweak
    if ($pt.IsBusy) { return }
    $eligibleList = New-Object System.Collections.Generic.List[string]
    $skippedActive = New-Object System.Collections.ArrayList
    $skippedUnsupported = New-Object System.Collections.ArrayList
    foreach ($id in $pt.Metadata.Keys) {
        if ([bool]$sync["ProChkTweak$id"].IsChecked) {
            $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($id)) { [bool]$pt.TweakSupported[$id] } else { $true }
            if ($pt.TweakStates.Contains($id) -and $pt.TweakStates[$id]) {
                [void]$skippedActive.Add($id)
            } elseif (-not $isSupported) {
                [void]$skippedUnsupported.Add($id)
            } else {
                [void]$eligibleList.Add($id)
            }
        }
    }
    if ($skippedActive.Count -gt 0) {
        Write-ProTweakLog -Level 'WARN' -Message "Locked & skipped already-[ACTIVE] tweak(s): $($skippedActive -join ', ') to prevent duplicate overwrite."
    }
    if ($skippedUnsupported.Count -gt 0) {
        Write-ProTweakLog -Level 'WARN' -Message "Skipped unsupported/unavailable ProTweaks item(s): $($skippedUnsupported -join ', ')."
    }
    if ($eligibleList.Count -eq 0) {
        Write-ProTweakLog -Level 'WARN' -Message 'No eligible [DEFAULT] tweaks checked to apply.'
        return
    }

    # Snapshot UI inputs cleanly on UI thread BEFORE entering worker runspace
    $selWin32 = $sync.ProCmbWin32Priority.SelectedItem
    $win32Tag = if ($null -ne $selWin32 -and $selWin32.Tag) { [string]$selWin32.Tag } else { '0x26' }
    $hagsDisabled = [bool]$sync.ProRbHagsDisabled.IsChecked

    $pciTargets = New-Object System.Collections.ArrayList
    foreach ($pci in $pt.DetectedPciDevices) {
        $msiTarget = if ([bool]$pci.ChkMsi.IsChecked) { 1 } else { 0 }
        $priSelItem = $pci.CmbPri.SelectedItem
        $affSelItem = $pci.CmbAff.SelectedItem
        $priTarget = if ($null -ne $priSelItem -and $priSelItem.Tag) { [int]$priSelItem.Tag } else { 2 }
        $affTag    = if ($null -ne $affSelItem -and $affSelItem.Tag) { [string]$affSelItem.Tag } else { 'Auto' }
        [void]$pciTargets.Add([PSCustomObject]@{
            MsiPath   = $pci.MsiPath
            AffPath   = $pci.AffPath
            MsiTarget = $msiTarget
            PriTarget = $priTarget
            AffTag    = $affTag
        })
    }
    $usbSnap = @($pt.DetectedUsbDevices | ForEach-Object { [PSCustomObject]@{ Description = $_.Description; ParamPath = $_.ParamPath } })
    $nicSnap = @($pt.DetectedNicDevices | ForEach-Object {
        [PSCustomObject]@{
            Description    = $_.Description
            WinPath        = $_.WinPath
            HasEee         = if ($null -ne $_.PSObject.Properties['HasEee']) { [bool]$_.HasEee } else { $true }
            HasPsm         = if ($null -ne $_.PSObject.Properties['HasPsm']) { [bool]$_.HasPsm } else { $true }
            HasPme         = if ($null -ne $_.PSObject.Properties['HasPme']) { [bool]$_.HasPme } else { $true }
            HasAnyPowerCap = if ($null -ne $_.PSObject.Properties['HasAnyPowerCap']) { [bool]$_.HasAnyPowerCap } else { $true }
        }
    })

    # Only apply games explicitly added or typed by the user (zero auto-seeded IFEO entries)
    $ifeoMap = @{}
    foreach ($g in @($pt.ConfiguredIfeoGames)) {
        $cleanExe = [System.IO.Path]::GetFileName(([string]$g.Exe).Trim())
        if (-not [string]::IsNullOrWhiteSpace($cleanExe)) {
            if (-not $cleanExe.EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase)) { $cleanExe = "$cleanExe.exe" }
            $ifeoMap[$cleanExe] = [PSCustomObject]@{ Exe = $cleanExe; Cpu = [int]$g.Cpu }
        }
    }
    $pendingExe = $sync.ProTxtGameExe.Text.Trim()
    if ($eligibleList.Contains('26') -and -not [string]::IsNullOrWhiteSpace($pendingExe)) {
        $cleanPending = [System.IO.Path]::GetFileName($pendingExe)
        if (-not [string]::IsNullOrWhiteSpace($cleanPending)) {
            if (-not $cleanPending.EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase)) { $cleanPending = "$cleanPending.exe" }
            $ifeoPriItem = $sync.ProCmbIfeoPriority.SelectedItem
            $priSel = if ($null -ne $ifeoPriItem -and $ifeoPriItem.Tag) { [int]$ifeoPriItem.Tag } else { 3 }
            $ifeoMap[$cleanPending] = [PSCustomObject]@{ Exe = $cleanPending; Cpu = $priSel }
        }
    }
    $ifeoTargets = @($ifeoMap.Values)
    if ($eligibleList.Contains('26')) {
        $sync.ProTxtGameExe.Clear()
    }

    $jobTitle = "ProTweaks: Apply ($($eligibleList.Count))"
    Set-ProTweakUiBusyState -IsBusy $true -StatusText "Running $($eligibleList.Count) ProTweaks operation(s) in background..."

    Start-WinXJob -Name $jobTitle -Description "Executing selected ProTweaks optimizations" -QueueIfBusy -Parameters @{
        EligibleIds                        = @($eligibleList)
        Win32Tag                           = $win32Tag
        HagsDisabled                       = $hagsDisabled
        CurrentHagsUserApplied             = [bool]$pt.HagsUserApplied
        CurrentLargeSystemCacheUserApplied = [bool]$pt.LargeSystemCacheUserApplied
        PciTargets                         = @($pciTargets)
        UsbDevices                         = $usbSnap
        NicDevices                         = $nicSnap
        IfeoTargetsToApply                 = $ifeoTargets
    } -ScriptBlock {
        param($EligibleIds, $Win32Tag, $HagsDisabled, $CurrentHagsUserApplied, $CurrentLargeSystemCacheUserApplied, $PciTargets, $UsbDevices, $NicDevices, $IfeoTargetsToApply)
        $syncRestore = ($null -ne $sync.Restore)
        $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }
        $res = $null
        $restorePayload = $null
        $errMsg = $null
        try {
            $res = Invoke-ProTweakApplyWorker -EligibleIds $EligibleIds -Win32Tag $Win32Tag -HagsDisabled $HagsDisabled -CurrentHagsUserApplied $CurrentHagsUserApplied -CurrentLargeSystemCacheUserApplied $CurrentLargeSystemCacheUserApplied -PciTargets $PciTargets -UsbDevices $UsbDevices -NicDevices $NicDevices -IfeoTargetsToApply $IfeoTargetsToApply
            if ($syncRestore -and $res -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
                $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:[bool]$res.HagsUserApplied -LargeSystemCacheUserApplied:[bool]$res.LargeSystemCacheUserApplied -TcpTuningUserApplied:$tcpUser -ForceRefresh
            }
        } catch {
            $errMsg = $_.Exception.Message
        } finally {
            Invoke-WPFUIThread -Parameters @{ Result = $res; RestorePayload = $restorePayload; ErrMsg = $errMsg } -ScriptBlock {
                param($Result, $RestorePayload, $ErrMsg)
                if ($sync.InitializedTabs["ProTweaks"]) {
                    if ($Result) {
                        $sync.ProTweak.HagsUserApplied = [bool]$Result.HagsUserApplied
                        $sync.ProTweak.LargeSystemCacheUserApplied = [bool]$Result.LargeSystemCacheUserApplied
                        Apply-ProTweakStatesToUi -StateData $Result.StateData
                        if ($Result.ErrorCount -gt 0) {
                            $msg = "Finished with $($Result.ErrorCount) error(s). Run as Administrator or check logs/WinX-Utility.log."
                            Write-ProTweakLog -Level 'WARN' -Message $msg
                        } else {
                            $msg = 'Selected optimizations applied. Newly [ACTIVE] tweaks are locked from duplicate apply.'
                            Write-ProTweakLog -Level 'INFO' -Message $msg
                        }
                    } else {
                        $msg = "ProTweaks apply failed: $ErrMsg"
                        Write-ProTweakLog -Level 'ERROR' -Message $msg
                    }
                    Set-ProTweakUiBusyState -IsBusy $false -StatusText $msg
                }
                if ($RestorePayload -and $sync.Restore -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                    Apply-RestoreScanToUi -Payload $RestorePayload
                }
            }
        }
    }
}

function Invoke-ProTweakRevertSelected {
    param([string[]]$OverrideIds = $null, [switch]$FromRestorePreview)
    $pt = $sync.ProTweak
    if ($pt.IsBusy) { return }
    $idsToRevert = New-Object System.Collections.ArrayList

    if ($null -ne $OverrideIds) {
        foreach ($id in $OverrideIds) { [void]$idsToRevert.Add($id) }
    } else {
        foreach ($id in $pt.Metadata.Keys) {
            if ([bool]$sync["ProChkTweak$id"].IsChecked) { [void]$idsToRevert.Add($id) }
        }
        if ($idsToRevert.Count -eq 0) {
            Write-ProTweakLog -Level 'WARN' -Message "No tweaks checked. Select options to revert or open the Restore tab."
            return
        }
    }

    $pciSnap = @($pt.DetectedPciDevices | ForEach-Object { [PSCustomObject]@{ Category = $_.Category; MsiPath = $_.MsiPath; AffPath = $_.AffPath } })
    $usbSnap = @($pt.DetectedUsbDevices | ForEach-Object { [PSCustomObject]@{ Description = $_.Description; ParamPath = $_.ParamPath } })
    $nicSnap = @($pt.DetectedNicDevices | ForEach-Object { [PSCustomObject]@{ Description = $_.Description; WinPath = $_.WinPath } })
    $ifeoSnap = @($pt.ConfiguredIfeoGames | ForEach-Object { [PSCustomObject]@{ Exe = $_.Exe; Cpu = $_.Cpu } })

    $jobTitle = "ProTweaks: Revert ($($idsToRevert.Count))"
    Set-ProTweakUiBusyState -IsBusy $true -StatusText "Reverting $($idsToRevert.Count) ProTweaks item(s) to Windows defaults..."

    Start-WinXJob -Name $jobTitle -Description "Reverting ProTweaks settings to defaults" -QueueIfBusy -Parameters @{
        Ids                                = @($idsToRevert)
        CurrentHagsUserApplied             = [bool]$pt.HagsUserApplied
        CurrentLargeSystemCacheUserApplied = [bool]$pt.LargeSystemCacheUserApplied
        PciDevices                         = $pciSnap
        UsbDevices                         = $usbSnap
        NicDevices                         = $nicSnap
        IfeoGames                          = $ifeoSnap
        ClearPreviewOnDone                 = ($FromRestorePreview -or ($pt.QueueMode -eq 'InspectActive'))
    } -ScriptBlock {
        param($Ids, $CurrentHagsUserApplied, $CurrentLargeSystemCacheUserApplied, $PciDevices, $UsbDevices, $NicDevices, $IfeoGames, $ClearPreviewOnDone)
        $syncRestore = ($null -ne $sync.Restore)
        $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }
        $res = $null
        $restorePayload = $null
        $errMsg = $null
        try {
            $res = Invoke-ProTweakRevertWorker -Ids $Ids -CurrentHagsUserApplied $CurrentHagsUserApplied -CurrentLargeSystemCacheUserApplied $CurrentLargeSystemCacheUserApplied -PciDevices $PciDevices -UsbDevices $UsbDevices -NicDevices $NicDevices -IfeoGames $IfeoGames
            if ($syncRestore -and $res -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
                $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:[bool]$res.HagsUserApplied -LargeSystemCacheUserApplied:[bool]$res.LargeSystemCacheUserApplied -TcpTuningUserApplied:$tcpUser -ForceRefresh
            }
        } catch {
            $errMsg = $_.Exception.Message
        } finally {
            Invoke-WPFUIThread -Parameters @{ Result = $res; RestorePayload = $restorePayload; ClearPreview = $ClearPreviewOnDone; ErrMsg = $errMsg } -ScriptBlock {
                param($Result, $RestorePayload, $ClearPreview, $ErrMsg)
                if ($sync.InitializedTabs["ProTweaks"]) {
                    if ($Result) {
                        $sync.ProTweak.HagsUserApplied = [bool]$Result.HagsUserApplied
                        $sync.ProTweak.LargeSystemCacheUserApplied = [bool]$Result.LargeSystemCacheUserApplied
                        if ($ClearPreview) {
                            $sync.ProTweak.RestorePreviewIds.Clear()
                            $sync.ProTweak.InspectActiveIds.Clear()
                            Set-ProTweakQueueModeUi -Mode 'Apply'
                        }
                        Apply-ProTweakStatesToUi -StateData $Result.StateData
                        if ($Result.ErrorCount -gt 0) {
                            $msg = "Revert finished with $($Result.ErrorCount) error(s). Check logs/WinX-Utility.log."
                            Write-ProTweakLog -Level 'WARN' -Message $msg
                        } else {
                            $msg = 'Selected tweaks reverted to Windows defaults.'
                            Write-ProTweakLog -Level 'REVERT' -Message $msg
                        }
                    } else {
                        $msg = "ProTweaks revert failed: $ErrMsg"
                        Write-ProTweakLog -Level 'ERROR' -Message $msg
                    }
                    Set-ProTweakUiBusyState -IsBusy $false -StatusText $msg
                }
                if ($RestorePayload -and $sync.Restore -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                    Apply-RestoreScanToUi -Payload $RestorePayload
                }
            }
        }
    }
}

function Set-ProTweakAllCheckboxes {
    param([bool]$Checked)
    foreach ($id in $sync.ProTweak.Metadata.Keys) {
        $key = "ProChkTweak$id"
        if ($null -ne $sync[$key]) { $sync[$key].IsChecked = $Checked }
    }
}

function Update-ProTweakPresetButtonsStyle {
    $pt = $sync.ProTweak
    if ($null -eq $pt) { return }
    $activeId = [string]$pt.ActivePresetId
    foreach ($btnName in @('ProBtnPresetAuto', 'ProBtnPresetPcSafe', 'ProBtnPresetPcMax', 'ProBtnPresetLaptopSafe', 'ProBtnPresetLaptopMax')) {
        $btn = $sync[$btnName]
        if ($null -eq $btn) { continue }
        if ($btnName -eq $activeId) {
            $btn.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'ButtonTweaksBackgroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ButtonTweaksForegroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::BorderBrushProperty, 'ButtonTweaksBackgroundColor')
        } else {
            $btn.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'ButtonBackgroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ButtonForegroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::BorderBrushProperty, 'BorderColor')
        }
    }
}

function Apply-ProTweakPresetNumbers {
    param([int[]]$Numbers, [string]$PresetName, [switch]$AdaptHardware, [string]$PresetButtonId = '')
    $pt = $sync.ProTweak
    Set-ProTweakQueueModeUi -Mode 'Apply'
    $pt.ActivePresetId = $PresetButtonId
    Update-ProTweakPresetButtonsStyle
    $finalList = New-Object System.Collections.Generic.List[int]
    $notes = New-Object System.Collections.ArrayList
    $skippedActive = 0
    $skippedUnsup = 0
    foreach ($n in $Numbers) {
        $pad = '{0:D2}' -f $n
        if ($pt.TweakStates.Contains($pad) -and $pt.TweakStates[$pad]) { $skippedActive++; continue }
        $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($pad)) { [bool]$pt.TweakSupported[$pad] } else { $true }
        if (-not $isSupported) { $skippedUnsup++; continue }
        if ($AdaptHardware) {
            if (($n -eq 5) -and (-not $pt.DetectedIsHybridCpu)) { [void]$notes.Add('Skipped Tweak 05 (Uniform CPU)'); continue }
            if (($n -in @(17, 18)) -and ($pt.DetectedRamGb -gt 0 -and $pt.DetectedRamGb -le 16)) { [void]$notes.Add("Skipped Tweak $n ($($pt.DetectedRamSpec) <= 16 GB)"); continue }
            if (($n -in @(9, 13)) -and ($pt.DetectedGpuTopology -in @('Hybrid (Optimus)', 'iGPU Only')) -and ($PresetButtonId -in @('ProBtnPresetAuto', 'ProBtnPresetLaptopSafe', 'ProBtnPresetPcSafe', ''))) {
                [void]$notes.Add("Skipped Tweak $('{0:D2}' -f $n) ($($pt.DetectedGpuTopology))")
                continue
            }
            if (($n -in @(20, 21)) -and ($null -ne $pt.DetectedHasNvmeDisk) -and (-not [bool]$pt.DetectedHasNvmeDisk)) {
                [void]$notes.Add("Skipped Tweak $n (No NVMe)")
                continue
            }
        }
        [void]$finalList.Add($n)
    }
    if ($skippedActive -gt 0) { [void]$notes.Add("Locked & skipped $skippedActive already-[ACTIVE] tweak(s)") }
    if ($skippedUnsup -gt 0) { [void]$notes.Add("Skipped $skippedUnsup unsupported item(s)") }
    $pt.SuppressQueueSync = $true
    try {
        Set-ProTweakAllCheckboxes -Checked $false
        foreach ($n in $finalList) {
            $ctrl = $sync[('ProChkTweak{0:D2}' -f $n)]
            if ($null -ne $ctrl) { $ctrl.IsChecked = $true }
        }
    } finally { $pt.SuppressQueueSync = $false }
    Update-ProTweakSelectedQueuePanel
    $noteSuffix = if ($notes.Count -gt 0) { " | $($notes -join '; ')" } else { '' }
    $sync.ProTxtPresetSummary.Text = "Preset active: $PresetName ($($finalList.Count) queued$noteSuffix)."
    Write-ProTweakLog -Level $(if ($skippedActive -gt 0) { 'WARN' } else { 'INFO' }) -Message "Applied $PresetName ($($finalList.Count) tweaks selected$noteSuffix)."
}

function Update-ProTweakTheme {
    if ($null -eq $sync.ProTweak) { return }
    Set-ProTweakCategoryFilter -Category $sync.ProTweak.ActiveCategory
    Update-ProTweakPresetButtonsStyle
    Update-ProTweakSelectedQueuePanel
}

function Invoke-ProTweakRescan {
    param([switch]$ForceRefresh)
    $pt = $sync.ProTweak
    if ($null -eq $pt) { return }
    Set-ProTweakUiBusyState -IsBusy $true -StatusText "Scanning hardware topology & all 26 ProTweaks states..."
    Start-WinXJob -Name "ProTweaks: Hardware & State Scan" -Description "Auditing CPU/GPU topology, PCI/USB/NIC devices, and 26 tweak states" -QueueIfBusy -Parameters @{
        HagsUserApplied             = [bool]$pt.HagsUserApplied
        LargeSystemCacheUserApplied = [bool]$pt.LargeSystemCacheUserApplied
        ForceRefresh                = [bool]$ForceRefresh
    } -ScriptBlock {
        param($HagsUserApplied, $LargeSystemCacheUserApplied, $ForceRefresh)
        $hwData = $null
        $stData = $null
        $errMsg = $null
        try {
            if ($ForceRefresh -and (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue)) {
                Clear-WinXStateCache -Scopes @('ProTweaks')
            }
            Step-WinXJob -Status "Detecting CPU, RAM, GPU topology & active hardware devices" -State "Indeterminate"
            $hwData  = Get-ProTweakHardwareProfileData
            $dynData = Get-ProTweakDynamicHardwareData
            Step-WinXJob -Status "Auditing all 26 ProTweaks registry & powercfg states" -Percent 70
            $stData  = Get-ProTweakAllStatesData -DynamicHardware $dynData -HagsUserApplied $HagsUserApplied -ForceRefresh:$ForceRefresh -LargeSystemCacheUserApplied $LargeSystemCacheUserApplied
        } catch {
            $errMsg = $_.Exception.Message
        } finally {
            Invoke-WPFUIThread -Parameters @{ HwData = $hwData; StateData = $stData; ErrMsg = $errMsg } -ScriptBlock {
                param($HwData, $StateData, $ErrMsg)
                if ($sync.InitializedTabs["ProTweaks"]) {
                    if ($HwData -and $StateData) {
                        Apply-ProTweakHardwareToUi -HwData $HwData
                        Apply-ProTweakStatesToUi -StateData $StateData
                        $pt = $sync.ProTweak
                        if ($null -ne $pt.PendingImportProfile) {
                            $pendingProf = $pt.PendingImportProfile
                            $pt.PendingImportProfile = $null
                            if ($pendingProf.HasWin32 -and $sync.ProCmbWin32Priority -and (-not ($pt.TweakStates.Contains('02') -and $pt.TweakStates['02']))) {
                                $wantTag = [string]$pendingProf.Win32Priority
                                for ($idx = 0; $idx -lt $sync.ProCmbWin32Priority.Items.Count; $idx++) {
                                    if ([string]$sync.ProCmbWin32Priority.Items[$idx].Tag -eq $wantTag) {
                                        $sync.ProCmbWin32Priority.SelectedIndex = $idx
                                        break
                                    }
                                }
                            }
                            if ($pendingProf.HasHags -and (-not ($pt.TweakStates.Contains('10') -and $pt.TweakStates['10']))) {
                                if ([bool]$pendingProf.HagsDisabled) {
                                    if ($sync.ProRbHagsDisabled) { $sync.ProRbHagsDisabled.IsChecked = $true }
                                } else {
                                    if ($sync.ProRbHagsEnabled) { $sync.ProRbHagsEnabled.IsChecked = $true }
                                }
                            }
                            Apply-ProTweakPresetNumbers -Numbers @($pendingProf.Nums) -PresetName ([string]$pendingProf.PresetLabel)
                        }
                        $vramInfo = if ($pt.DetectedVramGb -gt 0) { "$($pt.DetectedVramGb) GB" } else { 'Unknown' }
                        $cpuArch  = if ($pt.DetectedIsHybridCpu) { 'Hybrid P+E' } else { 'Uniform' }
                        Write-ProTweakLog -Level 'INFO' -Message "Hardware & state scan complete (Build $($pt.OsBuildNumber)) | [$($pt.DetectedFormFactor)] CPU: $($pt.DetectedCpuName) ($cpuArch) | RAM: $($pt.DetectedRamSpec) | GPU: $($pt.DetectedGpuName) [$($pt.DetectedGpuTopology), VRAM: $vramInfo]"
                        Write-ProTweakLog -Level 'INFO' -Message "Discovered $($pt.DetectedPciDevices.Count) PCI, $($pt.DetectedUsbDevices.Count) USB/HID, and $($pt.DetectedNicDevices.Count) NIC targets."
                        Invoke-ProTweakLogAuditSummary
                        Set-ProTweakUiBusyState -IsBusy $false -StatusText 'Hardware targets and live tweak states synced.'
                    } else {
                        Write-ProTweakLog -Level 'ERROR' -Message "ProTweaks hardware scan failed: $ErrMsg"
                        Set-ProTweakUiBusyState -IsBusy $false -StatusText "Scan failed: $ErrMsg"
                    }
                }
            }
        }
    }
}

function Export-ProTweakProfile {
    $pt = $sync.ProTweak
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'JSON Files (*.json)|*.json'
    $dlg.Title = 'Export WinX ProTweaks Profile'
    $dlg.FileName = 'winx-protweaks-profile.json'
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true) { return }
    try {
        $liveState = Get-ProTweakAllStatesData -HagsUserApplied ([bool]$pt.HagsUserApplied) -ForceRefresh -LargeSystemCacheUserApplied ([bool]$pt.LargeSystemCacheUserApplied)
        $selectedIds = [System.Collections.Generic.List[string]]::new()
        $liveCount = 0
        $queuedCount = 0
        foreach ($id in $pt.Metadata.Keys) {
            $isLive = ($null -ne $liveState -and $liveState.States.Contains($id) -and [bool]$liveState.States[$id])
            $isChecked = ($sync["ProChkTweak$id"] -and [bool]$sync["ProChkTweak$id"].IsChecked)
            if ($isLive -or $isChecked) {
                $selectedIds.Add([string]$id)
                if ($isLive) { $liveCount++ } else { $queuedCount++ }
            }
        }
        $selWin32 = if ($liveState -and $liveState.States.Contains('02') -and [bool]$liveState.States['02'] -and $null -ne $liveState.PSObject.Properties['Win32Val'] -and $null -ne $liveState.Win32Val) {
            "0x$("{0:X2}" -f [int]$liveState.Win32Val)"
        } elseif ($null -ne $sync.ProCmbWin32Priority.SelectedItem -and $sync.ProCmbWin32Priority.SelectedItem.Tag) {
            [string]$sync.ProCmbWin32Priority.SelectedItem.Tag
        } else {
            '0x26'
        }
        $hagsDisabled = if ($liveState -and $liveState.States.Contains('10') -and [bool]$liveState.States['10']) {
            ($liveState.Details['10'] -match '=\s*1\b')
        } else {
            [bool]$sync.ProRbHagsDisabled.IsChecked
        }
        if ($selectedIds.Count -eq 0) {
            Show-WinXMessage -Message 'No active or selected ProTweaks optimizations were detected on this PC to export.' -Title 'Nothing to Export' -Button 'OK' -Icon 'Warning' | Out-Null
            return
        }
        $payload = [ordered]@{
            profile = 'WinX-ProTweaks'
            selectedIds = @($selectedIds)
            win32Priority = $selWin32
            hagsDisabled = $hagsDisabled
        }
        $payload | ConvertTo-Json -Depth 4 | Set-Content -Path $dlg.FileName -Encoding UTF8
        $sync.ProTxtPresetSummary.Text = "Exported ProTweaks profile ($($selectedIds.Count) total: $liveCount active, $queuedCount queued) to $($dlg.FileName)"
        Write-ProTweakLog -Level 'INFO' -Message "Exported ProTweaks profile ($($selectedIds.Count) total: $liveCount active, $queuedCount queued) to $($dlg.FileName)"
        Show-WinXMessage -Message "Exported $($selectedIds.Count) ProTweaks optimization(s) ($liveCount active on PC, $queuedCount queued).`n`nSaved to: $($dlg.FileName)" -Title 'ProTweaks Profile Exported' -Button 'OK' -Icon 'Information' | Out-Null
    } catch {
        $err = "Export ProTweaks profile failed: $($_.Exception.Message)"
        Write-ProTweakLog -Level 'ERROR' -Message $err
        Show-WinXMessage -Message $err -Title 'Export Error' -Button 'OK' -Icon 'Error' | Out-Null
    }
}

function Import-ProTweakProfile {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'JSON Files (*.json)|*.json'
    $dlg.Title = 'Import WinX ProTweaks Profile'
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true) { return }
    try {
        $data = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($data.PSObject.Properties['win32Priority']) {
            $wantTag = [string]$data.win32Priority
            for ($idx = 0; $idx -lt $sync.ProCmbWin32Priority.Items.Count; $idx++) {
                if ([string]$sync.ProCmbWin32Priority.Items[$idx].Tag -eq $wantTag) {
                    $sync.ProCmbWin32Priority.SelectedIndex = $idx; break
                }
            }
        }
        if ($data.PSObject.Properties['hagsDisabled']) {
            if ([bool]$data.hagsDisabled) { $sync.ProRbHagsDisabled.IsChecked = $true }
            else { $sync.ProRbHagsEnabled.IsChecked = $true }
        }
        $ids = if ($data.PSObject.Properties['selectedIds']) { @($data.selectedIds | ForEach-Object { [string]$_ }) } else { @() }
        $nums = @($ids | ForEach-Object { $n = 0; if ([int]::TryParse($_, [ref]$n)) { $n } })
        Apply-ProTweakPresetNumbers -Numbers $nums -PresetName 'Imported Profile'
        Show-WinXMessage -Message "Imported ProTweaks profile ($($nums.Count) entries) from:`n$($dlg.FileName)" -Title 'ProTweaks Profile Imported' -Button 'OK' -Icon 'Information' | Out-Null
    } catch {
        $err = "Import ProTweaks profile failed: $($_.Exception.Message)"
        Write-ProTweakLog -Level 'ERROR' -Message $err
        Show-WinXMessage -Message $err -Title 'Import Error' -Button 'OK' -Icon 'Error' | Out-Null
    }
}

function Initialize-WinXProTweak {
    param([switch]$SkipAutoScan)
    if ($null -ne $sync.ProTweak -and $sync.ProTweak.Initialized) { return }

    $c = Get-ProTweakConstants
    $sync.ProTweak = @{
        Initialized          = $true
        IsBusy               = $false
        Metadata             = Get-ProTweakMetadata
        OsBuildNumber        = [Environment]::OSVersion.Version.Build
        ActiveCategory       = 'All'
        ActivePresetId       = ''
        QueueMode                   = 'Apply'
        HagsUserApplied             = $false
        LargeSystemCacheUserApplied = $false
        SuppressQueueSync           = $false
        PendingImportProfile        = $null
        DetectedFormFactor          = 'DESKTOP PC'
        DetectedOnBattery           = $false
        DetectedHasNvmeDisk         = $null
        DetectedCpuName             = 'Detecting CPU...'
        DetectedCpuCores            = 0
        DetectedCpuThreads          = 0
        DetectedIsHybridCpu         = $false
        DetectedRamGb               = 0
        DetectedRamSpec             = '-- GB'
        DetectedGpuName             = 'Detecting GPU...'
        DetectedGpuTopology         = 'Unknown'
        DetectedVramGb              = 0.0
        LiveHagsVal                 = $null
        TweakStates          = [ordered]@{}
        TweakSupported       = @{}
        TweakSupportLabels   = @{}
        TweakSupportReasons  = @{}
        HwHints              = @{}
        ActiveWarnBorders    = @{}
        RestorePreviewIds    = (New-Object System.Collections.ArrayList)
        InspectActiveIds     = (New-Object System.Collections.ArrayList)
        DetectedPciDevices   = (New-Object System.Collections.ArrayList)
        DetectedUsbDevices   = (New-Object System.Collections.ArrayList)
        DetectedNicDevices   = (New-Object System.Collections.ArrayList)
        ConfiguredIfeoGames  = (New-Object System.Collections.ArrayList)
        SubgroupProcessor    = $c.SubgroupProcessor
        GuidCoreParking      = $c.GuidCoreParking
        GuidHeteroPolicy     = $c.GuidHeteroPolicy
        GuidIdleDemote       = $c.GuidIdleDemote
        GuidIdlePromote      = $c.GuidIdlePromote
        SubgroupDisk         = $c.SubgroupDisk
        GuidNvmeIdleTimeout  = $c.GuidNvmeIdleTimeout
        GuidNvmeNoppme       = $c.GuidNvmeNoppme
    }

    $sync.ProBtnCatAll.Add_Click({ Set-ProTweakCategoryFilter -Category 'All' })
    $sync.ProBtnCatCpu.Add_Click({ Set-ProTweakCategoryFilter -Category 'CPU' })
    $sync.ProBtnCatGpu.Add_Click({ Set-ProTweakCategoryFilter -Category 'GPU' })
    $sync.ProBtnCatPci.Add_Click({ Set-ProTweakCategoryFilter -Category 'PCI' })
    $sync.ProBtnCatMem.Add_Click({ Set-ProTweakCategoryFilter -Category 'MEM' })
    $sync.ProBtnCatNet.Add_Click({ Set-ProTweakCategoryFilter -Category 'NET' })
    $sync.ProBtnCatIfeo.Add_Click({ Set-ProTweakCategoryFilter -Category 'IFEO' })

    $sync.ProTxtSearch.Add_TextChanged({ Update-ProTweakRowFilter })
    $sync.ProTxtGameExe.Add_TextChanged({
        $raw = $sync.ProTxtGameExe.Text
        $sync.ProTxtGameExeWatermark.Visibility = if ([string]::IsNullOrEmpty($raw)) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        if ([bool]$sync.ProChkTweak26.IsChecked) { Update-ProTweakSelectedQueuePanel }
    })

    foreach ($pad in $sync.ProTweak.Metadata.Keys) {
        $cb = $sync["ProChkTweak$pad"]
        if ($null -eq $cb) { continue }
        $cb.Add_Checked({
            if (-not $sync.ProTweak.SuppressQueueSync) {
                $sync.ProTweak.ActivePresetId = ''
                Update-ProTweakPresetButtonsStyle
                Set-ProTweakQueueModeUi -Mode 'Apply'
                Update-ProTweakSelectedQueuePanel
            }
        })
        $cb.Add_Unchecked({
            if (-not $sync.ProTweak.SuppressQueueSync) {
                $sync.ProTweak.ActivePresetId = ''
                Update-ProTweakPresetButtonsStyle
                Set-ProTweakQueueModeUi -Mode 'Apply'
                Update-ProTweakSelectedQueuePanel
            }
        })
    }

    $sync.ProCmbWin32Priority.Add_SelectionChanged({ Update-ProTweakSelectedQueuePanel })
    $sync.ProRbHagsEnabled.Add_Checked({ Update-ProTweakSelectedQueuePanel })
    $sync.ProRbHagsDisabled.Add_Checked({ Update-ProTweakSelectedQueuePanel })

    $sync.ProBtnSelectVisible.Add_Click({
        $pt = $sync.ProTweak
        Set-ProTweakQueueModeUi -Mode 'Apply'
        $cnt = 0; $skippedActive = 0; $skippedUnsup = 0
        $pt.SuppressQueueSync = $true
        try {
            foreach ($id in $pt.Metadata.Keys) {
                $row = $sync["ProRow$id"]
                $chk = $sync["ProChkTweak$id"]
                if ($null -ne $row -and $null -ne $chk -and $row.Visibility -eq [System.Windows.Visibility]::Visible) {
                    $isSupported = if ($pt.TweakSupported -and $pt.TweakSupported.ContainsKey($id)) { [bool]$pt.TweakSupported[$id] } else { $true }
                    if ($pt.TweakStates.Contains($id) -and $pt.TweakStates[$id]) {
                        $chk.IsChecked = $false; $skippedActive++
                    } elseif (-not $isSupported) {
                        $chk.IsChecked = $false; $skippedUnsup++
                    } else {
                        $chk.IsChecked = $true; $cnt++
                    }
                }
            }
        } finally { $pt.SuppressQueueSync = $false }
        $pt.ActivePresetId = ''
        Update-ProTweakPresetButtonsStyle
        Update-ProTweakSelectedQueuePanel
        $skipParts = New-Object System.Collections.ArrayList
        if ($skippedActive -gt 0) { [void]$skipParts.Add("skipped $skippedActive [ACTIVE]") }
        if ($skippedUnsup -gt 0) { [void]$skipParts.Add("skipped $skippedUnsup unsupported") }
        $skipMsg = if ($skipParts.Count -gt 0) { " ($($skipParts -join ', '))" } else { '' }
        $sync.ProTxtPresetSummary.Text = "Selected $cnt [DEFAULT] visible tweaks$skipMsg."
        Write-ProTweakLog -Level $(if ($skippedActive -gt 0) { 'WARN' } else { 'INFO' }) -Message "Selected $cnt visible tweaks in current view$skipMsg."
    })

    $sync.ProBtnDeselectAll.Add_Click({
        Set-ProTweakQueueModeUi -Mode 'Apply'
        $sync.ProTweak.ActivePresetId = ''
        Update-ProTweakPresetButtonsStyle
        $sync.ProTweak.SuppressQueueSync = $true
        try { Set-ProTweakAllCheckboxes -Checked $false } finally { $sync.ProTweak.SuppressQueueSync = $false }
        Update-ProTweakSelectedQueuePanel
        $sync.ProTxtPresetSummary.Text = 'Deselected all 26 tweaks.'
        Write-ProTweakLog -Level 'INFO' -Message 'Deselected all 26 tweaks.'
    })

    $sync.ProBtnRefreshState.Add_Click({ Invoke-ProTweakRescan -ForceRefresh })
    $sync.ProBtnRescanPci.Add_Click({
        $pt = $sync.ProTweak
        Set-ProTweakUiBusyState -IsBusy $true -StatusText "Rescanning PCI/USB/NIC devices..."
        Start-WinXJob -Name "ProTweaks: Scan PCI/USB/NIC" -Description "Scanning hardware devices" -QueueIfBusy -Parameters @{
            HagsUserApplied             = [bool]$pt.HagsUserApplied
            LargeSystemCacheUserApplied = [bool]$pt.LargeSystemCacheUserApplied
        } -ScriptBlock {
            param($HagsUserApplied, $LargeSystemCacheUserApplied)
            $stData = $null
            $errMsg = $null
            try {
                $dynData = Get-ProTweakDynamicHardwareData
                $stData  = Get-ProTweakAllStatesData -DynamicHardware $dynData -HagsUserApplied $HagsUserApplied -LargeSystemCacheUserApplied $LargeSystemCacheUserApplied
            } catch {
                $errMsg = $_.Exception.Message
            } finally {
                Invoke-WPFUIThread -Parameters @{ StateData = $stData; ErrMsg = $errMsg } -ScriptBlock {
                    param($StateData, $ErrMsg)
                    if ($sync.InitializedTabs["ProTweaks"]) {
                        if ($StateData) {
                            Apply-ProTweakStatesToUi -StateData $StateData
                            $pt = $sync.ProTweak
                            Write-ProTweakLog -Level 'INFO' -Message "Hardware scan complete: $($pt.DetectedPciDevices.Count) PCI, $($pt.DetectedUsbDevices.Count) USB/HID, $($pt.DetectedNicDevices.Count) NIC."
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText "Scanned $($pt.DetectedPciDevices.Count) PCI, $($pt.DetectedUsbDevices.Count) USB, $($pt.DetectedNicDevices.Count) NIC targets."
                        } else {
                            Write-ProTweakLog -Level 'ERROR' -Message "PCI/USB/NIC scan failed: $ErrMsg"
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText "Hardware scan failed: $ErrMsg"
                        }
                    }
                }
            }
        }
    })

    $sync.ProBtnPresetAuto.Add_Click({
        $pt = $sync.ProTweak
        $hwSnap = [PSCustomObject]@{
            FormFactor  = $pt.DetectedFormFactor
            OnBattery   = [bool]$pt.DetectedOnBattery
            HasNvmeDisk = $pt.DetectedHasNvmeDisk
            IsHybridCpu = [bool]$pt.DetectedIsHybridCpu
            RamGb       = [int]$pt.DetectedRamGb
            GpuTopology = $pt.DetectedGpuTopology
        }
        $autoNums = @(Get-ProTweakPresetIds -PresetName 'auto' -HwData $hwSnap | ForEach-Object { [int]$_ })
        if (-not ($pt.TweakStates.Contains('10') -and $pt.TweakStates['10'])) {
            if (($pt.DetectedGpuTopology -eq 'iGPU Only') -or ($pt.DetectedVramGb -gt 0 -and $pt.DetectedVramGb -lt 7.5)) {
                $sync.ProRbHagsDisabled.IsChecked = $true
            } else {
                $sync.ProRbHagsEnabled.IsChecked = $true
            }
        }
        $powerLabel = if ($pt.DetectedFormFactor -eq 'LAPTOP' -and $pt.DetectedOnBattery) { ' / Battery' } elseif ($pt.DetectedFormFactor -eq 'LAPTOP') { ' / AC' } else { '' }
        Apply-ProTweakPresetNumbers -Numbers $autoNums -PresetName "Auto Hardware Scan [$($pt.DetectedFormFactor)$powerLabel / $($pt.DetectedGpuTopology)]" -AdaptHardware -PresetButtonId 'ProBtnPresetAuto'
    })

    $sync.ProBtnPresetPcSafe.Add_Click({ Apply-ProTweakPresetNumbers -Numbers @(1,2,3,4,5,9,10,11,12,14,15,16,19,20,21,23,24,25) -PresetName 'Desktop Balanced' -AdaptHardware -PresetButtonId 'ProBtnPresetPcSafe' })
    $sync.ProBtnPresetPcMax.Add_Click({ Apply-ProTweakPresetNumbers -Numbers (1..25) -PresetName 'Desktop Max Performance' -AdaptHardware -PresetButtonId 'ProBtnPresetPcMax' })
    $sync.ProBtnPresetLaptopSafe.Add_Click({ Apply-ProTweakPresetNumbers -Numbers @(1,2,3,9,10,11,12,14,15,16,19,23,24,25) -PresetName 'Laptop Battery Safe' -AdaptHardware -PresetButtonId 'ProBtnPresetLaptopSafe' })
    $sync.ProBtnPresetLaptopMax.Add_Click({ Apply-ProTweakPresetNumbers -Numbers @(1,2,3,4,5,9,10,11,12,13,14,15,16,18,19,20,21,23,24,25) -PresetName 'Laptop Plugged-In Max' -AdaptHardware -PresetButtonId 'ProBtnPresetLaptopMax' })

    $sync.ProBtnClearAll.Add_Click({
        $pt = $sync.ProTweak
        $pt.ActivePresetId = ''
        Update-ProTweakPresetButtonsStyle
        $pt.RestorePreviewIds.Clear(); $pt.InspectActiveIds.Clear()
        Set-ProTweakQueueModeUi -Mode 'Apply'
        $pt.SuppressQueueSync = $true
        try { Set-ProTweakAllCheckboxes -Checked $false } finally { $pt.SuppressQueueSync = $false }
        Update-ProTweakSelectedQueuePanel
        $sync.ProTxtPresetSummary.Text = 'Cleared all selections.'
        Write-ProTweakLog -Level 'INFO' -Message 'Cleared all selections.'
    })

    if ($sync.ProBtnOpenRestoreTab) {
        $sync.ProBtnOpenRestoreTab.Add_Click({ Invoke-WPFTab "Restore" })
    }
    $sync.ProBtnApplySelected.Add_Click({ Invoke-ProTweakApplySelected })

    $sync.ProBtnBrowseExe.Add_Click({
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Title = 'Select Game Executable (.exe)'
        $dlg.Filter = 'Executable Files (*.exe)|*.exe|All Files (*.*)|*.*'
        $dlg.Multiselect = $false
        $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
        if ($ok -eq $true) {
            $sync.ProTxtGameExe.Text = [System.IO.Path]::GetFileName($dlg.FileName)
        }
    })

    $sync.ProBtnAddGame.Add_Click({
        $exe = $sync.ProTxtGameExe.Text
        $selItem = $sync.ProCmbIfeoPriority.SelectedItem
        $pri = if ($null -ne $selItem -and $selItem.Tag) { [int]$selItem.Tag } else { 3 }
        if ([string]::IsNullOrWhiteSpace($exe)) {
            Write-ProTweakLog -Level 'WARN' -Message 'Please enter or browse a valid .exe filename.'
            return
        }
        $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
        $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
        $sync.ProTxtGameExe.Clear()
        Set-ProTweakUiBusyState -IsBusy $true -StatusText "Adding IFEO priority target '$exe'..."
        Start-WinXJob -Name "ProTweaks: Add IFEO" -Description "Configuring IFEO PerfOptions for $exe" -QueueIfBusy -Parameters @{
            ExeName                     = $exe
            CpuPriority                 = $pri
            HagsUserApplied             = $hagsUser
            LargeSystemCacheUserApplied = $lscUser
        } -ScriptBlock {
            param($ExeName, $CpuPriority, $HagsUserApplied, $LargeSystemCacheUserApplied)
            $st = $null
            $errMsg = $null
            try {
                Add-ProTweakIfeoGameTargetWorker -ExeName $ExeName -CpuPriority $CpuPriority
                $st = Get-ProTweakAllStatesData -HagsUserApplied $HagsUserApplied -ForceRefresh -LargeSystemCacheUserApplied $LargeSystemCacheUserApplied
            } catch {
                $errMsg = $_.Exception.Message
            } finally {
                Invoke-WPFUIThread -Parameters @{ StateData = $st; ExeName = $ExeName; ErrMsg = $errMsg } -ScriptBlock {
                    param($StateData, $ExeName, $ErrMsg)
                    if ($sync.InitializedTabs["ProTweaks"]) {
                        if ($StateData) { Apply-ProTweakStatesToUi -StateData $StateData }
                        if ($ErrMsg) {
                            Write-ProTweakLog -Level 'ERROR' -Message "Failed adding IFEO target '$ExeName': $ErrMsg"
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText "Error adding IFEO target: $ErrMsg"
                        } else {
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText "Configured IFEO target '$ExeName'."
                        }
                    }
                }
            }
        }
    })

    Set-ProTweakCategoryFilter -Category 'All'
    Update-ProTweakRowToolTips
    Update-ProTweakSelectedQueuePanel
    if (-not $SkipAutoScan) {
        Invoke-ProTweakRescan
    }
}

function Get-ProTweakPresetIds {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('auto', 'pc-safe', 'pc-max', 'laptop-safe', 'laptop-max')]
        [string]$PresetName,
        $HwData = $null
    )

    if ($null -eq $HwData) {
        $HwData = Get-ProTweakHardwareProfileData
    }

    $isLaptopOnBattery = ($HwData -and $HwData.FormFactor -eq 'LAPTOP' -and ($null -ne $HwData.PSObject.Properties['OnBattery']) -and [bool]$HwData.OnBattery)
    $hasNvmeKnown = ($HwData -and ($null -ne $HwData.PSObject.Properties['HasNvmeDisk']) -and ($null -ne $HwData.HasNvmeDisk))
    $noNvmeDetected = ($hasNvmeKnown -and (-not [bool]$HwData.HasNvmeDisk))

    $list = [System.Collections.Generic.List[int]]::new()
    switch ($PresetName) {
        'pc-safe'     { $list.AddRange([int[]]@(1,2,3,4,5,9,10,11,12,14,15,16,19,20,21,23,24,25)) }
        'pc-max'      { $list.AddRange([int[]](1..25)) }
        'laptop-safe' { $list.AddRange([int[]]@(1,2,3,9,10,11,12,14,15,16,19,23,24,25)) }
        'laptop-max'  { $list.AddRange([int[]]@(1,2,3,4,5,9,10,11,12,13,14,15,16,18,19,20,21,23,24,25)) }
        'auto' {
            if ($HwData -and $HwData.FormFactor -eq 'LAPTOP') {
                $list.AddRange([int[]]@(1,2,3,9,10,11,12,14,15,16,19,23,24,25))
            } else {
                $list.AddRange([int[]]@(1,2,3,4,5,9,10,11,12,14,15,16,19,20,21,23,24,25))
            }
            if ($isLaptopOnBattery) {
                [void]$list.Remove(3)
            }
            if ($HwData -and $HwData.IsHybridCpu -and (-not $list.Contains(5))) { [void]$list.Add(5) }
            if ($HwData -and $HwData.RamGb -ge 24) {
                if (-not $list.Contains(17)) { [void]$list.Add(17) }
                if (-not $list.Contains(18)) { [void]$list.Add(18) }
            }
            if ($HwData -and $HwData.GpuTopology -eq 'MUX Switch (dGPU Direct)') {
                if (-not $isLaptopOnBattery) {
                    foreach ($extra in @(4, 20, 21)) { if (-not $list.Contains($extra)) { [void]$list.Add($extra) } }
                }
            } elseif ($HwData -and $HwData.GpuTopology -in @('Hybrid (Optimus)', 'iGPU Only')) {
                [void]$list.Remove(9)
                [void]$list.Remove(13)
            }
            if ($noNvmeDetected) {
                [void]$list.Remove(20)
                [void]$list.Remove(21)
            }
        }
    }

    $adapted = New-Object System.Collections.Generic.List[string]
    foreach ($n in $list) {
        if ($HwData) {
            if (($n -eq 5) -and (-not $HwData.IsHybridCpu)) { continue }
            if (($n -in @(17, 18)) -and ($HwData.RamGb -gt 0 -and $HwData.RamGb -le 16)) { continue }
        }
        [void]$adapted.Add(('{0:D2}' -f $n))
    }
    return $adapted.ToArray()
}

function Invoke-ProTweakHeadlessApply {
    param($Plan)
    if ($null -eq $Plan -or $null -eq $Plan.ProIds -or @($Plan.ProIds).Count -eq 0) {
        return
    }
    $requestedIds = @($Plan.ProIds | ForEach-Object { [string]$_ } | Select-Object -Unique)
    $win32Tag = if ($Plan.Win32Priority) { [string]$Plan.Win32Priority } else { '0x26' }
    $hagsOverride = $Plan.HagsDisabled

    Write-ProTweakLog -Level 'INFO' -Message "Headless ProTweaks starting ($($requestedIds.Count) requested)."
    Start-WinXJob -Name "ProTweaks: Headless ($($requestedIds.Count))" -Description 'Applying headless ProTweaks optimizations' -QueueIfBusy -Parameters @{
        RequestedIds = $requestedIds
        Win32Tag     = $win32Tag
        HagsOverride = $hagsOverride
    } -ScriptBlock {
        param($RequestedIds, $Win32Tag, $HagsOverride)
        $hwData = Get-ProTweakHardwareProfileData
        $dynData = Get-ProTweakDynamicHardwareData
        $stateData = Get-ProTweakAllStatesData -DynamicHardware $dynData -HagsUserApplied:$false -ForceRefresh

        $hagsDisabled = if ($null -ne $HagsOverride) {
            [bool]$HagsOverride
        } else {
            ($hwData.GpuTopology -eq 'iGPU Only') -or ($hwData.VramGb -gt 0 -and $hwData.VramGb -lt 7.5)
        }
        $expectedWin32Val = switch ($Win32Tag) {
            '0x26' { 0x26 }
            '0x2A' { 0x2A }
            '0x28' { 0x28 }
            '0x02' { 0x02 }
            default { 0x26 }
        }
        $expectedHagsVal = if ($hagsDisabled) { 1 } else { 2 }

        $eligible = New-Object System.Collections.Generic.List[string]
        foreach ($id in $RequestedIds) {
            $isSupported = if ($stateData -and $stateData.PSObject.Properties['Supported'] -and $stateData.Supported.ContainsKey($id)) { [bool]$stateData.Supported[$id] } else { $true }
            $isAlreadyActive = ($stateData -and $stateData.States.Contains($id) -and [bool]$stateData.States[$id])
            if (-not $isSupported -and -not $isAlreadyActive) {
                $uReason = if ($stateData.PSObject.Properties['SupportReasons'] -and $stateData.SupportReasons.ContainsKey($id)) { [string]$stateData.SupportReasons[$id] } else { 'Not supported on this system' }
                Write-ProTweakLog -Level 'WARN' -Message "Headless ProTweaks #$id skipped ($uReason)."
                continue
            }
            if ($isAlreadyActive -and $id -eq '02') {
                $curWin32Val = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation'
                if ($curWin32Val -ne $expectedWin32Val) {
                    $isAlreadyActive = $false
                    Write-ProTweakLog -Level 'INFO' -Message "Headless ProTweaks #02 active ($(Format-ProTweakRegValueDisplay $curWin32Val)) differs from requested $Win32Tag; applying override."
                }
            } elseif ($id -eq '10' -and $null -ne $HagsOverride) {
                $curHagsVal = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
                if ($curHagsVal -ne $expectedHagsVal) {
                    $isAlreadyActive = $false
                    Write-ProTweakLog -Level 'INFO' -Message "Headless ProTweaks #10 HAGS ($curHagsVal) differs from requested HwSchMode=$expectedHagsVal; applying override."
                }
            }
            if ($isAlreadyActive) {
                Write-ProTweakLog -Level 'INFO' -Message "Headless ProTweaks #$id already active; skipped."
            } else {
                [void]$eligible.Add($id)
            }
        }
        if ($eligible.Count -eq 0) {
            Write-ProTweakLog -Level 'INFO' -Message 'All requested ProTweaks are already active.'
            return
        }

        $pciTargets = foreach ($p in @($dynData.PciDevices)) {
            [PSCustomObject]@{
                MsiPath   = $p.MsiPath
                AffPath   = $p.AffPath
                MsiTarget = 1
                PriTarget = 2
                AffTag    = 'Auto'
            }
        }
        $ifeoTargets = @(Get-ProTweakIfeoGamesData)

        $res = Invoke-ProTweakApplyWorker `
            -EligibleIds @($eligible) `
            -Win32Tag $Win32Tag `
            -HagsDisabled $hagsDisabled `
            -CurrentHagsUserApplied $false `
            -PciTargets @($pciTargets) `
            -UsbDevices @($dynData.UsbDevices) `
            -NicDevices @($dynData.NicDevices) `
            -IfeoTargetsToApply $ifeoTargets

        Write-ProTweakLog -Level $(if ($res.ErrorCount -gt 0) { 'WARN' } else { 'APPLY' }) -Message "Headless ProTweaks finished with $($res.ErrorCount) error(s)."
    }
}
