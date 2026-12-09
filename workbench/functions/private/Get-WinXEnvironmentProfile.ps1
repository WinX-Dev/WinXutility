function Get-WinXEnvironmentProfile {
    <#
        .SYNOPSIS
            Detects OS build, chassis/battery form factor, CPU cores/hybrid architecture, RAM, and elevation once per session.
    #>
    param(
        [switch]$ForceRefresh
    )

    if (-not $ForceRefresh -and $sync -and $sync.EnvironmentProfile) {
        return $sync.EnvironmentProfile
    }

    $osVer = [Environment]::OSVersion.Version
    $osBuild = [int]$osVer.Build
    $isWin11 = ($osBuild -ge 22000)
    $is24H2OrNewer = ($osBuild -ge 26100)
    $displayVersion = ''
    $editionId = ''
    try {
        $cv = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
        if ($cv) {
            if ($cv.PSObject.Properties['DisplayVersion'] -and -not [string]::IsNullOrWhiteSpace([string]$cv.DisplayVersion)) {
                $displayVersion = [string]$cv.DisplayVersion
            } elseif ($cv.PSObject.Properties['ReleaseId'] -and -not [string]::IsNullOrWhiteSpace([string]$cv.ReleaseId)) {
                $displayVersion = [string]$cv.ReleaseId
            }
            if ($cv.PSObject.Properties['EditionID'] -and -not [string]::IsNullOrWhiteSpace([string]$cv.EditionID)) {
                $editionId = [string]$cv.EditionID
            }
        }
    } catch { }
    if ([string]::IsNullOrWhiteSpace($displayVersion)) {
        $displayVersion = if ($is24H2OrNewer) { "24H2+" } elseif ($isWin11) { "11-$osBuild" } else { "10-$osBuild" }
    }

    $chassisLaptopTypes = @(8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32)
    $isLaptop = $false
    $hasBattery = $false
    $onBattery = $false
    try {
        $enclosures = Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction SilentlyContinue
        foreach ($enc in $enclosures) {
            if ($null -ne $enc.ChassisTypes) {
                foreach ($ct in $enc.ChassisTypes) {
                    if ([int]$ct -in $chassisLaptopTypes) { $isLaptop = $true }
                }
            }
        }
        $batteries = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
        if ($batteries.Count -gt 0) {
            $isLaptop = $true
            $hasBattery = $true
            foreach ($bat in $batteries) {
                if ($null -ne $bat.BatteryStatus -and [int]$bat.BatteryStatus -eq 1) {
                    $onBattery = $true
                }
            }
        }
    } catch { }
    $formFactor = if ($isLaptop) { 'LAPTOP' } else { 'DESKTOP PC' }

    $cpuName = 'Unknown CPU'
    $cpuCores = 0
    $cpuThreads = 0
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
    if (($cpuCores -gt 4) -and ($cpuThreads -gt $cpuCores) -and ($cpuThreads -lt ($cpuCores * 2))) {
        $isHybridCpu = $true
    } elseif ($cpuName -match '(1[2-9]th Gen|i[3579]-1[234]\d{2,3}|Core\s+Ultra|Core\s+[3579]\s+1\d{2}[UH]|\bN(95|97|100|150|200|300|305)\b|Ryzen\s+(Z1|5\s+7545U|5\s+8540U|AI\s+[579]))') {
        $isHybridCpu = $true
    }

    $ramBytes = [uint64]0
    $ramSpeed = 0
    $ramTypeCode = 0
    try {
        $dimms = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction SilentlyContinue)
        foreach ($d in $dimms) {
            if ($null -ne $d.Capacity) { $ramBytes += [uint64]$d.Capacity }
            $spd = 0
            if ($d.PSObject.Properties['ConfiguredClockSpeed'] -and $null -ne $d.ConfiguredClockSpeed) {
                $spd = [int]$d.ConfiguredClockSpeed
            } elseif ($d.PSObject.Properties['Speed'] -and $null -ne $d.Speed) {
                $spd = [int]$d.Speed
            }
            if ($spd -gt $ramSpeed) { $ramSpeed = $spd }
            if ($d.PSObject.Properties['SMBIOSMemoryType'] -and $null -ne $d.SMBIOSMemoryType -and [int]$d.SMBIOSMemoryType -gt 0) {
                $ramTypeCode = [int]$d.SMBIOSMemoryType
            }
        }
    } catch { }
    if ($ramBytes -eq 0) {
        try {
            $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($null -ne $cs -and $null -ne $cs.TotalPhysicalMemory) {
                $ramBytes = [uint64]$cs.TotalPhysicalMemory
            }
        } catch { }
    }
    $ramKb = if ($ramBytes -gt 0) { [int64][Math]::Floor($ramBytes / 1KB) } else { [int64]0 }
    $ramGb = if ($ramBytes -gt 0) { [int][Math]::Round(($ramBytes / 1GB), 0) } else { 0 }
    $ramTypeLabel = switch ($ramTypeCode) {
        24 { 'DDR3' }
        26 { 'DDR4' }
        30 { 'LPDDR4' }
        34 { 'DDR5' }
        35 { 'LPDDR5' }
        default { 'RAM' }
    }
    $ramSpec = if ($ramGb -gt 0) {
        if ($ramSpeed -gt 0) { "$ramGb GB $ramTypeLabel-$ramSpeed" } else { "$ramGb GB $ramTypeLabel" }
    } else {
        '-- GB'
    }

    $hasNvmeDisk = $null
    $hasSataOrAhciDisk = $null
    try {
        $physDisks = @()
        if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) {
            $physDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
        }
        if ($physDisks.Count -eq 0) {
            $physDisks = @(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_PhysicalDisk -ErrorAction SilentlyContinue)
        }
        if ($physDisks.Count -gt 0) {
            $hasNvmeDisk = (@($physDisks | Where-Object { ([string]$_.BusType -eq 'NVMe') -or ([int]$_.BusType -eq 17) }).Count -gt 0)
            $hasSataOrAhciDisk = (@($physDisks | Where-Object { $_.BusType -in @('SATA', 'ATA', 'RAID', 3, 8, 11) }).Count -gt 0)
            if (-not $hasSataOrAhciDisk -and -not $hasNvmeDisk) {
                $hasNonNvmeSsd = (@($physDisks | Where-Object { ($_.MediaType -in @('SSD', 4)) -or ($_.SpindleSpeed -eq 0) }).Count -gt 0)
                if ($hasNonNvmeSsd) { $hasSataOrAhciDisk = $true }
            }
        }
    } catch { }

    $gpuInfo = $null
    try {
        $gpuInfo = Get-WinXGpuEnvironmentInfo -IsLaptop $isLaptop
    } catch { }
    $gpuName         = if ($gpuInfo) { [string]$gpuInfo.GpuName } else { 'Integrated Graphics' }
    $gpuTopology     = if ($gpuInfo) { [string]$gpuInfo.GpuTopology } else { 'iGPU Only' }
    $gpuVramGb       = if ($gpuInfo) { [double]$gpuInfo.VramGb } else { 0.0 }
    $isHybridOptimus = if ($gpuInfo) { [bool]$gpuInfo.IsHybridOptimus } else { $false }
    $isMuxSwitch     = if ($gpuInfo) { [bool]$gpuInfo.IsMuxSwitch } else { $false }
    $recHags         = if ($gpuInfo) { [int]$gpuInfo.RecHags } else { 1 }
    $hagsMode        = if ($gpuInfo) { $gpuInfo.HagsMode } else { $null }

    $isAdmin = $false
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($id)
        $isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { }

    $profile = [PSCustomObject]@{
        OsBuild             = $osBuild
        DisplayVersion      = $displayVersion
        EditionId           = $editionId
        IsWindows11         = $isWin11
        IsWin11_24H2OrNewer = $is24H2OrNewer
        IsLaptop            = $isLaptop
        HasBattery          = $hasBattery
        OnBattery           = $onBattery
        FormFactor          = $formFactor
        CpuName             = $cpuName
        CpuCores            = $cpuCores
        CpuThreads          = $cpuThreads
        IsHybridCpu         = $isHybridCpu
        RamKb               = $ramKb
        RamGb               = $ramGb
        RamSpec             = $ramSpec
        HasNvmeDisk         = $hasNvmeDisk
        HasSataOrAhciDisk   = $hasSataOrAhciDisk
        GpuName             = $gpuName
        GpuTopology         = $gpuTopology
        GpuVramGb           = $gpuVramGb
        IsHybridOptimus     = $isHybridOptimus
        IsMuxSwitch         = $isMuxSwitch
        RecHags             = $recHags
        HagsMode            = $hagsMode
        IsAdmin             = $isAdmin
        DetectedAtUtc       = [DateTime]::UtcNow.ToString('o')
    }

    if ($sync) {
        $sync.EnvironmentProfile = $profile
        if ($ForceRefresh) {
            $sync.EnvironmentPowerCaps = $null
            $sync.PowerSettingCapCache = $null
            $sync.TweaksCompatibilityMap = $null
        }
    }
    return $profile
}

function Get-WinXGpuEnvironmentInfo {
    param(
        [bool]$IsLaptop = $false
    )

    $gpuClassPs = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    $gpuAdapters = [System.Collections.Generic.List[object]]::new()
    if (Test-Path -LiteralPath $gpuClassPs) {
        Get-ChildItem -LiteralPath $gpuClassPs -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.PSChildName -match '^\d{4}$') {
                $p = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
                if ($null -eq $p) { return }
                $desc = if ($p.PSObject.Properties['DriverDesc']) { ([string]$p.DriverDesc).Trim() } else { '' }
                $matchId = if ($p.PSObject.Properties['MatchingDeviceId']) { ([string]$p.MatchingDeviceId).ToUpperInvariant() } else { '' }
                if ([string]::IsNullOrWhiteSpace($desc) -or $desc -match 'Microsoft Basic|Virtual|Parsec|RDP|Mirror|IddSample|Indirect Display') { return }
                $bytes = [uint64]0
                if ($p.PSObject.Properties['HardwareInformation.qwMemorySize']) {
                    $raw = $p.'HardwareInformation.qwMemorySize'
                    if ($raw -is [byte[]] -and $raw.Length -ge 8) { $bytes = [BitConverter]::ToUInt64($raw, 0) }
                    elseif ($raw -is [byte[]] -and $raw.Length -eq 4) { $bytes = [uint64][BitConverter]::ToUInt32($raw, 0) }
                    elseif ($null -ne $raw) { try { $bytes = [uint64]$raw } catch { $bytes = [uint64]0 } }
                }
                $venDev = ''
                if ($matchId -match '(VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4})') { $venDev = $Matches[1] }
                $gpuAdapters.Add([PSCustomObject]@{
                    Name      = $desc
                    MatchId   = $matchId
                    VenDev    = $venDev
                    VramBytes = $bytes
                })
            }
        }
    }

    $activeVcs = @()
    try {
        $activeVcs = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -and ($_.Name -notmatch 'Microsoft Basic|Virtual|Parsec|RDP|Mirror|IddSample|Indirect Display')
        })
    } catch { }

    $activeDgpuNames = [System.Collections.Generic.List[string]]::new()
    $activeIgpuNames = [System.Collections.Generic.List[string]]::new()
    $activeDgpuVenDevs = [System.Collections.Generic.List[string]]::new()
    $activeIgpuVenDevs = [System.Collections.Generic.List[string]]::new()
    $activeDgpuVram = [uint64]0
    $activeIgpuVram = [uint64]0

    foreach ($vc in $activeVcs) {
        $vcName = ([string]$vc.Name).Trim()
        $vcPnp  = if ($vc.PNPDeviceID) { ([string]$vc.PNPDeviceID).ToUpperInvariant() } else { '' }
        $vcVenDev = ''
        if ($vcPnp -match '(VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4})') { $vcVenDev = $Matches[1] }

        # Match Class registry adapter by full VEN_xxxx&DEV_xxxx first (descending VRAM skips stale 0000 subkeys & 4GB AdapterRAM cap)
        $matched = $null
        if (-not [string]::IsNullOrEmpty($vcVenDev)) {
            $matched = $gpuAdapters | Where-Object { $_.VenDev -eq $vcVenDev } | Sort-Object VramBytes -Descending | Select-Object -First 1
        }
        if ($null -eq $matched) {
            $matched = $gpuAdapters | Where-Object { $_.Name -ieq $vcName } | Sort-Object VramBytes -Descending | Select-Object -First 1
        }

        $vBytes = if ($null -ne $matched -and $matched.VramBytes -gt 0) {
            [uint64]$matched.VramBytes
        } elseif ($null -ne $vc.AdapterRAM -and [uint64]$vc.AdapterRAM -gt 0) {
            [uint64]$vc.AdapterRAM
        } else {
            [uint64]0
        }

        $looksIntelIgpu = (($vcPnp -match 'VEN_8086') -and ($vcName -notmatch 'Arc\s+[AB]\d{3}|Arc\s+Pro')) -or ($vcName -match 'Intel.*(?:UHD|Iris|HD Graphics|Arc\(TM\) Graphics)')
        $looksAmdIgpu   = (($vcPnp -match 'VEN_1002') -and ($vcName -match '^(?:AMD\s+)?Radeon(?:\(TM\))?\s+(?:Graphics|\d{3}M|Vega\s+\d+)' -and $vcName -notmatch 'Radeon\s+(?:RX|Pro|HD|R9|R7|R5|XT|GRE|Fury|VII)|Vega\s+(?:56|64)')) -or ($vcName -match 'Radeon\(TM\) Graphics|Radeon \d{3}M')
        $looksIgpu      = $looksIntelIgpu -or $looksAmdIgpu
        $isDiscrete     = ($vcPnp -match 'VEN_10DE') -or
                          ($vcName -match 'NVIDIA|GeForce|RTX|GTX|Quadro|Radeon\s+RX|Radeon\s+Pro|Arc\s+[AB]\d{3}|Arc\s+Pro') -or
                          ((-not $looksIgpu) -and ($vBytes -ge [uint64]3221225472))

        if ($isDiscrete) {
            [void]$activeDgpuNames.Add($vcName)
            if ($vBytes -gt $activeDgpuVram) { $activeDgpuVram = $vBytes }
            if (-not [string]::IsNullOrEmpty($vcVenDev) -and -not $activeDgpuVenDevs.Contains($vcVenDev)) {
                [void]$activeDgpuVenDevs.Add($vcVenDev)
            }
        } else {
            [void]$activeIgpuNames.Add($vcName)
            if ($vBytes -gt $activeIgpuVram) { $activeIgpuVram = $vBytes }
            if (-not [string]::IsNullOrEmpty($vcVenDev) -and -not $activeIgpuVenDevs.Contains($vcVenDev)) {
                [void]$activeIgpuVenDevs.Add($vcVenDev)
            }
        }
    }

    $hiddenIgpuCount = 0
    if ($IsLaptop) {
        try {
            $allDisp = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "ClassGuid='{4d36e968-e325-11ce-bfc1-08002be10318}'" -Property PNPDeviceID, Name, Status, ConfigManagerErrorCode -ErrorAction SilentlyContinue)
            if ($allDisp.Count -eq 0 -and (Get-Command Get-PnpDevice -ErrorAction SilentlyContinue)) {
                $allDisp = @(Get-PnpDevice -Class Display -PresentOnly:$false -ErrorAction SilentlyContinue)
            }
            foreach ($dp in $allDisp) {
                $dpId = if ($dp.PSObject.Properties['PNPDeviceID'] -and $dp.PNPDeviceID) {
                    ([string]$dp.PNPDeviceID).ToUpperInvariant()
                } elseif ($dp.PSObject.Properties['InstanceId'] -and $dp.InstanceId) {
                    ([string]$dp.InstanceId).ToUpperInvariant()
                } else { '' }
                $dpName = if ($dp.PSObject.Properties['Name'] -and $dp.Name) {
                    [string]$dp.Name
                } elseif ($dp.PSObject.Properties['FriendlyName'] -and $dp.FriendlyName) {
                    [string]$dp.FriendlyName
                } else { '' }
                $dpIsIgpu = (($dpId -match 'VEN_8086') -and ($dpName -notmatch 'Arc\s+[AB]\d{3}|Arc\s+Pro')) -or
                            ($dpName -match 'UHD|Iris|Radeon\(TM\) Graphics|Radeon \d{3}M')
                $isPresent = if ($dp.PSObject.Properties['Present'] -and $null -ne $dp.Present) { [bool]$dp.Present } else { $true }
                $errCode = if ($dp.PSObject.Properties['ConfigManagerErrorCode'] -and $null -ne $dp.ConfigManagerErrorCode) { [int]$dp.ConfigManagerErrorCode } else { 0 }
                $isOk = ([string]$dp.Status -eq 'OK') -and ($errCode -eq 0)
                if ($dpIsIgpu -and ((-not $isOk) -or (-not $isPresent))) {
                    $hiddenIgpuCount++
                }
            }
        } catch { }
    }

    $internalPanelOnDgpu = $false
    $internalPanelOnIgpu = $false
    try {
        $monParams = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorConnectionParams -ErrorAction SilentlyContinue | Where-Object { $_.Active })
        foreach ($mp in $monParams) {
            $inst = ([string]$mp.InstanceName).ToUpperInvariant()
            # 11 = Internal (LVDS/eDP), 0x80000000 (-2147483648) = Internal/Other display panel; 4=HDMI, 5=LVDS? Wait: 5=S-Video/Composite or DP(10), 10=DisplayPort, 14=Miracast
            $isInternalTech = ($mp.VideoOutputTechnology -eq 11) -or ($mp.VideoOutputTechnology -eq 2147483648) -or ($mp.VideoOutputTechnology -eq -2147483648)
            $isExternalTech = ($mp.VideoOutputTechnology -in @(4, 5, 10, 14))
            if ($isInternalTech -or (($monParams.Count -eq 1) -and (-not $isExternalTech))) {
                $matchedDgpu = $false
                foreach ($dv in $activeDgpuVenDevs) {
                    if ($inst -like "*$dv*") { $matchedDgpu = $true; break }
                }
                if (-not $matchedDgpu -and $activeDgpuVenDevs.Count -eq 0 -and ($inst -match 'VEN_10DE')) {
                    $matchedDgpu = $true
                }
                $matchedIgpu = $false
                foreach ($iv in $activeIgpuVenDevs) {
                    if ($inst -like "*$iv*") { $matchedIgpu = $true; break }
                }
                if ($matchedDgpu) { $internalPanelOnDgpu = $true }
                if ($matchedIgpu) { $internalPanelOnIgpu = $true }
            }
        }
    } catch { }

    $hasDgpu = ($activeDgpuNames.Count -gt 0)
    $hasIgpu = ($activeIgpuNames.Count -gt 0)
    $gpuTopology = 'iGPU Only'
    $gpuName = 'Integrated Graphics'
    if ($IsLaptop) {
        if ($hasDgpu -and (-not $hasIgpu -or $hiddenIgpuCount -gt 0 -or ($internalPanelOnDgpu -and -not $internalPanelOnIgpu))) {
            $gpuTopology = 'MUX Switch (dGPU Direct)'
            $gpuName = $activeDgpuNames[0]
        } elseif ($hasDgpu -and $hasIgpu) {
            $gpuTopology = 'Hybrid (Optimus)'
            $gpuName = "$($activeIgpuNames[0]) + $($activeDgpuNames[0])"
        } elseif ($hasDgpu) {
            $gpuTopology = 'MUX Switch (dGPU Direct)'
            $gpuName = $activeDgpuNames[0]
        } else {
            $gpuTopology = 'iGPU Only'
            $gpuName = if ($hasIgpu) { $activeIgpuNames[0] } else { 'Integrated Graphics' }
        }
    } else {
        if ($hasDgpu) {
            $gpuTopology = 'Desktop dGPU'
            $gpuName = $activeDgpuNames[0]
        } else {
            $gpuTopology = 'iGPU Only'
            $gpuName = if ($hasIgpu) { $activeIgpuNames[0] } else { 'Integrated Graphics' }
        }
    }

    $chosenVramBytes = if ($activeDgpuVram -gt 0) { $activeDgpuVram } elseif ($activeIgpuVram -gt 0) { $activeIgpuVram } else { [uint64]0 }
    if ($chosenVramBytes -eq 0 -and $gpuAdapters.Count -gt 0) {
        $chosenVramBytes = [uint64]($gpuAdapters | Measure-Object -Property VramBytes -Maximum).Maximum
    }
    $vramGb = if ($chosenVramBytes -gt 0) { [Math]::Round(($chosenVramBytes / 1GB), 1) } else { 0.0 }

    $hagsMode = $null
    try {
        $gdItem = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -ErrorAction SilentlyContinue
        if ($null -ne $gdItem -and $null -ne $gdItem.PSObject.Properties['HwSchMode']) {
            $hagsMode = [int]$gdItem.HwSchMode
        }
    } catch { }

    $recHags = if (($gpuTopology -eq 'iGPU Only') -or ($vramGb -gt 0 -and $vramGb -lt 7.5)) { 1 } else { 2 }

    return [PSCustomObject]@{
        GpuName         = $gpuName
        GpuTopology     = $gpuTopology
        VramGb          = $vramGb
        IsHybridOptimus = ($gpuTopology -eq 'Hybrid (Optimus)')
        IsMuxSwitch     = ($gpuTopology -eq 'MUX Switch (dGPU Direct)')
        RecHags         = $recHags
        HagsMode        = $hagsMode
        HasDgpu         = $hasDgpu
        HasIgpu         = $hasIgpu
    }
}

function Get-WinXActivePowerSchemeGuid {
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

function Get-WinXPowerCapabilities {
    param([switch]$ForceRefresh)

    if (-not $ForceRefresh -and $sync -and $sync.EnvironmentPowerCaps) {
        return $sync.EnvironmentPowerCaps
    }

    $supportsS0 = $false
    $supportsS3 = $false
    $supportsHiber = $true
    $aoacDisabledByReg = $false

    try {
        $pwrItem = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'PlatformAoAcOverride' -ErrorAction SilentlyContinue
        if ($null -ne $pwrItem -and $null -ne $pwrItem.PSObject.Properties['PlatformAoAcOverride'] -and [int]$pwrItem.PlatformAoAcOverride -eq 0) {
            $aoacDisabledByReg = $true
        }
    } catch { }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $availText = ''
    try {
        $availText = (& powercfg.exe /a 2>&1) -join "`n"
    } catch {
        $availText = ''
    } finally {
        $ErrorActionPreference = $prevEap
    }

    $hiberDisabledByReg = $false
    foreach ($hKey in @('HKLM:\SYSTEM\CurrentControlSet\Control\Power', 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power')) {
        try {
            $hItem = Get-ItemProperty -LiteralPath $hKey -Name 'HibernateEnabled' -ErrorAction SilentlyContinue
            if ($null -ne $hItem -and $null -ne $hItem.PSObject.Properties['HibernateEnabled'] -and [int]$hItem.HibernateEnabled -eq 0) {
                $hiberDisabledByReg = $true
            }
        } catch { }
    }

    if (-not [string]::IsNullOrWhiteSpace($availText)) {
        if ($availText -match '(?i)(?:Standby\s*\(\s*S0\s+Low\s+Power\s+Idle|\bS0\s+Low\s+Power\s+Idle)') {
            $supportsS0 = $true
        }
        if ($availText -match '(?i)Standby\s*\(\s*S3') {
            $supportsS3 = $true
        }
        if ($availText -match '(?i)(?:firmware does not support hibernation|hibernation is not supported|hypervisor.*hibernat|tidak mendukung hibernasi|does not support hibernation|internal error.*hibernat)') {
            $supportsHiber = $false
        } elseif (($availText -match '(?i)hibernation has not been enabled') -and (-not $hiberDisabledByReg)) {
            $supportsHiber = $false
        }
    }

    $caps = [PSCustomObject]@{
        SupportsS0ModernStandby = $supportsS0
        PlatformAoAcOverrideSet = $aoacDisabledByReg
        HasS0OrOverride         = ($supportsS0 -or $aoacDisabledByReg)
        SupportsS3              = $supportsS3
        SupportsHibernate       = $supportsHiber
        ActiveSchemeGuid        = (Get-WinXActivePowerSchemeGuid)
    }

    if ($sync) {
        $sync.EnvironmentPowerCaps = $caps
    }
    return $caps
}

function Test-WinXPowerSettingSupport {
    param(
        [Parameter(Mandatory = $true)][string]$SubgroupGuid,
        [Parameter(Mandatory = $true)][string]$SettingGuid,
        [Alias('DesiredIndex')][int]$RequiredValue = -1,
        [string]$SchemeGuid = '',
        [switch]$ForceRefresh
    )

    $activeScheme = if ([string]::IsNullOrWhiteSpace($SchemeGuid)) { Get-WinXActivePowerSchemeGuid } else { $SchemeGuid.ToLowerInvariant() }
    if ([string]::IsNullOrWhiteSpace($activeScheme)) {
        return [PSCustomObject]@{ Supported = $false; Label = '[NO POWER PLAN]'; Reason = 'No active Windows power scheme could be resolved.' }
    }

    $cacheKey = "$activeScheme|$($SubgroupGuid.ToLowerInvariant())|$($SettingGuid.ToLowerInvariant())|$RequiredValue"
    if (-not $ForceRefresh -and $sync -and $sync.PowerSettingCapCache -and $sync.PowerSettingCapCache.ContainsKey($cacheKey)) {
        return $sync.PowerSettingCapCache[$cacheKey]
    }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $exitCode = 1
    $queryLines = @()
    try {
        $queryLines = @(& powercfg.exe /query $activeScheme $SubgroupGuid $SettingGuid 2>&1)
        $exitCode = $LASTEXITCODE
    } catch {
        $queryLines = @($_.Exception.Message)
        $exitCode = 1
    } finally {
        $ErrorActionPreference = $prevEap
    }

    $regDefExists = Test-Path -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$SubgroupGuid\$SettingGuid" -ErrorAction SilentlyContinue
    if ($exitCode -ne 0) {
        $reason = if (-not $regDefExists) {
            "Power setting GUID $SettingGuid is not registered on this Windows build or firmware."
        } else {
            "Active power scheme or ACPI firmware does not expose setting $SettingGuid."
        }
        $res = [PSCustomObject]@{ Supported = $false; Label = '[UNSUPPORTED]'; Reason = $reason }
        if ($sync) {
            if ($null -eq $sync.PowerSettingCapCache) { $sync.PowerSettingCapCache = [hashtable]::Synchronized(@{}) }
            $sync.PowerSettingCapCache[$cacheKey] = $res
        }
        return $res
    }

    $discreteIndices = New-Object System.Collections.Generic.List[int]
    $minRangeVal = $null
    $maxRangeVal = $null
    $currentAcVal = $null
    $hexBodyValues = New-Object System.Collections.Generic.List[int]

    foreach ($rawLine in $queryLines) {
        $line = [string]$rawLine
        if ($line -match 'Possible Setting Index:\s*(?:0x([0-9a-fA-F]+)|(\d+))') {
            $v = if ($Matches[1]) { [Convert]::ToInt32($Matches[1], 16) } else { [int]$Matches[2] }
            if (-not $discreteIndices.Contains($v)) { [void]$discreteIndices.Add($v) }
        } elseif ($line -match '^\s{4,}[^:\r\n]+:\s*(\d{3})\s*$') {
            $v = [int]$Matches[1]
            if (-not $discreteIndices.Contains($v)) { [void]$discreteIndices.Add($v) }
        }
        if ($line -match 'Minimum Possible Setting:\s*0x([0-9a-fA-F]+)') {
            $minRangeVal = [Convert]::ToInt32($Matches[1], 16)
        } elseif ($line -match 'Maximum Possible Setting:\s*0x([0-9a-fA-F]+)') {
            $maxRangeVal = [Convert]::ToInt32($Matches[1], 16)
        }
        if ($line -match 'Current AC Power Setting Index:\s*0x([0-9a-fA-F]+)') {
            $currentAcVal = [Convert]::ToInt32($Matches[1], 16)
        }
        if ($line -match '^\s*[^:\r\n]+:\s*0x([0-9a-fA-F]{8})\s*$') {
            [void]$hexBodyValues.Add([Convert]::ToInt32($Matches[1], 16))
        }
    }

    if ($null -eq $currentAcVal -and $hexBodyValues.Count -ge 2) {
        $currentAcVal = $hexBodyValues[$hexBodyValues.Count - 2]
    }
    if ($null -eq $minRangeVal -and $null -eq $maxRangeVal -and $discreteIndices.Count -eq 0 -and $hexBodyValues.Count -ge 5) {
        $minRangeVal = $hexBodyValues[0]
        $maxRangeVal = $hexBodyValues[1]
    }

    if ($RequiredValue -ge 0) {
        if ($discreteIndices.Count -gt 0 -and (-not $discreteIndices.Contains($RequiredValue))) {
            $res = [PSCustomObject]@{
                Supported = $false
                Label     = '[UNSUPPORTED]'
                Reason    = "Firmware/power plan does not permit index $RequiredValue (supported indices: $($discreteIndices -join ', '))."
            }
            if ($sync) {
                if ($null -eq $sync.PowerSettingCapCache) { $sync.PowerSettingCapCache = [hashtable]::Synchronized(@{}) }
                $sync.PowerSettingCapCache[$cacheKey] = $res
            }
            return $res
        }
        if (($null -ne $minRangeVal) -and ($null -ne $maxRangeVal) -and ($maxRangeVal -ge $minRangeVal)) {
            if ($RequiredValue -lt $minRangeVal -or $RequiredValue -gt $maxRangeVal) {
                $res = [PSCustomObject]@{
                    Supported = $false
                    Label     = '[UNSUPPORTED]'
                    Reason    = "Target index $RequiredValue is outside firmware range [$minRangeVal..$maxRangeVal]."
                }
                if ($sync) {
                    if ($null -eq $sync.PowerSettingCapCache) { $sync.PowerSettingCapCache = [hashtable]::Synchronized(@{}) }
                    $sync.PowerSettingCapCache[$cacheKey] = $res
                }
                return $res
            }
        }
    }

    # On S0 Modern Standby systems, ACPI/firmware routinely blocks setting PCIe ASPM AC index = 0 (powercfg exit code 1)
    if ($SettingGuid -ieq 'ee12f906-d277-404b-b6da-e5fa1a576df5' -and $RequiredValue -eq 0) {
        $caps = Get-WinXPowerCapabilities
        if ($caps.SupportsS0ModernStandby -and (-not $caps.PlatformAoAcOverrideSet) -and ($null -eq $currentAcVal -or $currentAcVal -ne 0)) {
            $res = [PSCustomObject]@{
                Supported = $false
                Label     = '[NO S0 ASPM]'
                Reason    = 'S0 Modern Standby is active: ACPI firmware locks PCIe ASPM L-states on AC power.'
            }
            if ($sync) {
                if ($null -eq $sync.PowerSettingCapCache) { $sync.PowerSettingCapCache = [hashtable]::Synchronized(@{}) }
                $sync.PowerSettingCapCache[$cacheKey] = $res
            }
            return $res
        }
    }

    $okRes = [PSCustomObject]@{ Supported = $true; Label = ''; Reason = '' }
    if ($sync) {
        if ($null -eq $sync.PowerSettingCapCache) { $sync.PowerSettingCapCache = [hashtable]::Synchronized(@{}) }
        $sync.PowerSettingCapCache[$cacheKey] = $okRes
    }
    return $okRes
}

function Get-WinXTweakCompatibility {
    param(
        [Parameter(Mandatory = $true)][string]$Key,
        $Profile = $null,
        $PowerCaps = $null,
        [switch]$ForceRefresh
    )

    if (-not $ForceRefresh -and $sync -and $sync.TweaksCompatibilityMap -and $sync.TweaksCompatibilityMap.ContainsKey($Key)) {
        return $sync.TweaksCompatibilityMap[$Key]
    }

    if ($null -eq $Profile) {
        try { $Profile = Get-WinXEnvironmentProfile -ForceRefresh:$ForceRefresh } catch { $Profile = $null }
    }
    if ($null -eq $PowerCaps) {
        try { $PowerCaps = Get-WinXPowerCapabilities -ForceRefresh:$ForceRefresh } catch { $PowerCaps = $null }
    }

    $osBuild = if ($Profile) { [int]$Profile.OsBuild } else { [int][Environment]::OSVersion.Version.Build }
    $isWin11 = ($osBuild -ge 22000)
    $supported = $true
    $label = ''
    $reason = ''

    switch ($Key) {
        'WPFTweaksRightClickMenu' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Windows 11 context menu tweak is not applicable on build $osBuild."
            }
        }
        'WPFTweaksEndTaskOnTaskbar' {
            if ($osBuild -lt 22621) {
                $supported = $false; $label = '[WIN11 22H2+]'; $reason = "Requires Windows 11 22H2+ (build 22621+); detected build $osBuild."
            }
        }
        'WPFTweaksRemoveHomeAndGallery' {
            if ($osBuild -lt 22621) {
                $supported = $false; $label = '[WIN11 22H2+]'; $reason = "Explorer Home/Gallery requires Windows 11 22H2+ (detected build $osBuild)."
            }
        }
        'WPFToggleTaskbarAlignment' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Centered Taskbar alignment is only available on Windows 11 (detected build $osBuild)."
            }
        }
        'WPFTweaksRevertStartMenu' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Start_ShowClassicMode is only for Windows 11 (detected build $osBuild)."
            } elseif ($osBuild -ge 26200) {
                $supported = $false; $label = '[RETIRED 25H2+]'; $reason = "Classic Windows 10 Start Menu override is no longer supported on build $osBuild."
            }
        }
        'WPFTweaksWindowsAI' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Windows Copilot/Recall AI components require Windows 11 (detected build $osBuild)."
            }
        }
        'WPFTweaksWidget' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Windows 11 Widgets board is not present on build $osBuild."
            }
        }
        'WPFToggleHideSettingsHome' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Settings Home page policy targets Windows 11 (detected build $osBuild)."
            }
        }
        'WPFToggleStartMenuRecommendations' {
            if (-not $isWin11) {
                $supported = $false; $label = '[WIN11 ONLY]'; $reason = "Start Menu Recommendations section requires Windows 11 (detected build $osBuild)."
            }
        }
        'WPFToggleLoginBlur' {
            if ($osBuild -lt 18362) {
                $supported = $false; $label = '[BUILD 18362+]'; $reason = "Logon Screen Acrylic Blur requires Windows 10 1903+ (build 18362+)."
            }
        }
        'WPFToggleBatteryPercentage' {
            if ($Profile -and (-not [bool]$Profile.HasBattery)) {
                $supported = $false; $label = '[NO BATTERY]'; $reason = "No system battery (Win32_Battery) detected on this device."
            }
        }
        'WPFToggleStandbyFix' {
            if ($PowerCaps -and (-not [bool]$PowerCaps.HasS0OrOverride)) {
                $supported = $false; $label = '[NO S0 STANDBY]'; $reason = "S0 Modern Standby (Low Power Idle) is not supported on this hardware."
            }
        }
        'WPFTweaksHiber' {
            if ($PowerCaps -and (-not [bool]$PowerCaps.SupportsHibernate)) {
                $supported = $false; $label = '[NO HIBERNATE]'; $reason = "System firmware or hypervisor does not support Hibernation."
            }
        }
        'WPFTweaksSvcHostSplitting' {
            if ($Profile -and $Profile.RamKb -gt 0 -and $Profile.RamKb -le 3670016) {
                $supported = $false; $label = '[<=3.5GB RAM]'; $reason = "Disabling svchost.exe splitting requires more than 3.5 GB physical RAM."
            }
        }
        'WPFTweaksReservedStorage' {
            if ($osBuild -lt 18362) {
                $supported = $false; $label = '[BUILD 18362+]'; $reason = "Reserved Storage requires Windows 10 1903+ (build 18362+)."
            }
        }
        'WPFTweaksDisableBitLocker' {
            $ed = if ($Profile) { [string]$Profile.EditionId } else { '' }
            $hasCmd = [bool](Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)
            $hasSvc = [bool](Get-Service -Name 'BDESVC' -ErrorAction SilentlyContinue)
            if ($ed -match '^Core') {
                $supported = $false; $label = '[HOME EDITION]'; $reason = "Full BitLocker Drive Encryption management is unavailable on Windows Home ($ed)."
            } elseif (-not $hasCmd -and -not $hasSvc) {
                $supported = $false; $label = '[NO BITLOCKER]'; $reason = "BitLocker management cmdlets and BDESVC service were not detected."
            }
        }
        'WPFTweaksBraveDebloat' {
            $bravePresent = (Test-Path -LiteralPath "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe" -ErrorAction SilentlyContinue) -or
                            (Test-Path -LiteralPath "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe" -ErrorAction SilentlyContinue) -or
                            (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe" -ErrorAction SilentlyContinue)) -or
                            (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\brave.exe' -ErrorAction SilentlyContinue) -or
                            (Test-Path -LiteralPath 'HKCU:\Software\BraveSoftware\Brave-Browser' -ErrorAction SilentlyContinue)
            if (-not $bravePresent) {
                $supported = $false; $label = '[NOT INSTALLED]'; $reason = "Brave Browser executable or profile configuration was not detected."
            }
        }
        'WPFTweaksEdgeDebloat' {
            $edgePresent = (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" -ErrorAction SilentlyContinue)) -or
                           ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" -ErrorAction SilentlyContinue)) -or
                           (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\msedge.exe' -ErrorAction SilentlyContinue)
            if (-not $edgePresent) {
                $supported = $false; $label = '[NOT INSTALLED]'; $reason = "Microsoft Edge is not installed on this system."
            }
        }
        'WPFTweaksRemoveEdge' {
            $edgePresent = (${env:ProgramFiles(x86)} -and (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" -ErrorAction SilentlyContinue)) -or
                           ($env:ProgramFiles -and (Test-Path -LiteralPath "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" -ErrorAction SilentlyContinue))
            if (-not $edgePresent) {
                $supported = $false; $label = '[NOT INSTALLED]'; $reason = "Microsoft Edge is not present on this system."
            }
        }
        'WPFTweaksRemoveOneDrive' {
            $odCandidates = @(
                "$env:LocalAppData\Microsoft\OneDrive\OneDrive.exe",
                "$env:LocalAppData\Microsoft\OneDrive\OneDriveSetup.exe",
                "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe",
                "$env:ProgramFiles\Microsoft OneDrive\OneDriveSetup.exe",
                "$env:SystemRoot\System32\OneDriveSetup.exe",
                "$env:SystemRoot\SysWOW64\OneDriveSetup.exe"
            )
            if (${env:ProgramFiles(x86)}) {
                $odCandidates += "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe"
                $odCandidates += "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDriveSetup.exe"
            }
            $odPresent = $false
            foreach ($p in $odCandidates) {
                if (Test-Path -LiteralPath $p -ErrorAction SilentlyContinue) { $odPresent = $true; break }
            }
            if (-not $odPresent) {
                $odPresent = (Test-Path -LiteralPath "$env:LocalAppData\Microsoft\OneDrive" -ErrorAction SilentlyContinue) -or
                             (Test-Path -LiteralPath "$env:ProgramData\Microsoft OneDrive" -ErrorAction SilentlyContinue)
            }
            if (-not $odPresent) {
                $oneSync = Get-Service -Name 'OneSyncSvc' -ErrorAction SilentlyContinue
                if ($oneSync -and [string]$oneSync.StartType -ne 'Disabled') { $odPresent = $true }
            }
            if (-not $odPresent) {
                $supported = $false; $label = '[NOT INSTALLED]'; $reason = "Microsoft OneDrive installation was not detected."
            }
        }
        'WPFTweaksDisableStoreSearch' {
            $storeExists = (Test-Path -LiteralPath "$env:LocalAppData\Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState" -ErrorAction SilentlyContinue)
            if (-not $storeExists -and (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) {
                try {
                    $storeExists = [bool](Get-AppxPackage -Name 'Microsoft.WindowsStore' -ErrorAction SilentlyContinue)
                } catch { $storeExists = $false }
            }
            if (-not $storeExists) {
                $supported = $false; $label = '[NO MS STORE]'; $reason = "Microsoft Store app package/data was not detected."
            }
        }
        'WPFToggleNewOutlook' {
            $outlookPresent = (Test-Path -LiteralPath 'HKCU:\Software\Microsoft\Office\16.0\Outlook' -ErrorAction SilentlyContinue) -or
                              (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE' -ErrorAction SilentlyContinue)
            if (-not $outlookPresent -and (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) {
                try {
                    $outlookPresent = [bool](Get-AppxPackage -Name 'Microsoft.OutlookForWindows' -ErrorAction SilentlyContinue)
                } catch { $outlookPresent = $false }
            }
            if (-not $outlookPresent) {
                $supported = $false; $label = '[NOT INSTALLED]'; $reason = "Microsoft Outlook (Classic or New) was not detected."
            }
        }
    }

    $res = [PSCustomObject]@{
        Supported = $supported
        Label     = $label
        Reason    = $reason
    }
    if ($sync) {
        if ($null -eq $sync.TweaksCompatibilityMap) {
            $sync.TweaksCompatibilityMap = [hashtable]::Synchronized(@{})
        }
        $sync.TweaksCompatibilityMap[$Key] = $res
    }
    return $res
}

function Get-WinXAllTweaksCompatibilityMap {
    param([switch]$ForceRefresh)

    $prof = Get-WinXEnvironmentProfile -ForceRefresh:$ForceRefresh
    $caps = Get-WinXPowerCapabilities -ForceRefresh:$ForceRefresh
    $map = [hashtable]::Synchronized(@{})

    if ($sync -and $sync.configs -and $sync.configs.tweaks) {
        foreach ($prop in $sync.configs.tweaks.PSObject.Properties) {
            $k = [string]$prop.Name
            $map[$k] = Get-WinXTweakCompatibility -Key $k -Profile $prof -PowerCaps $caps -ForceRefresh:$ForceRefresh
        }
    }
    if ($sync) {
        $sync.TweaksCompatibilityMap = $map
    }
    return $map
}

function Get-WinXEntryEnvironmentNote {
    <#
        .SYNOPSIS
            Returns a contextual pre-flight hardware or OS build note for a Tweaks, ProTweaks, or Enthusiast entry when relevant.
    #>
    param(
        [Parameter(Mandatory = $false)]
        [string]$Key = '',

        $Metadata = $null,

        $Profile = $null,

        [switch]$HideDetectedSpecs
    )

    if ($null -eq $Profile) {
        try {
            $Profile = Get-WinXEnvironmentProfile
        } catch {
            return ''
        }
    }
    if ($null -eq $Profile) { return '' }

    $notes = [System.Collections.Generic.List[string]]::new()

    if ($null -ne $Metadata) {
        $laptopCaution = ''
        $requiresHybrid = $false
        $requiresWin11 = $false
        $requiresReboot = $false

        if ($Metadata -is [System.Collections.IDictionary]) {
            if ($Metadata.Contains('LaptopCaution')) { $laptopCaution = [string]$Metadata['LaptopCaution'] }
            elseif ($Metadata.Contains('laptopCaution')) { $laptopCaution = [string]$Metadata['laptopCaution'] }
            if ($Metadata.Contains('RequiresHybrid')) { $requiresHybrid = [bool]$Metadata['RequiresHybrid'] }
            elseif ($Metadata.Contains('requiresHybridCpu')) { $requiresHybrid = [bool]$Metadata['requiresHybridCpu'] }
            if ($Metadata.Contains('RequiresWin11')) { $requiresWin11 = [bool]$Metadata['RequiresWin11'] }
            elseif ($Metadata.Contains('requiresWin11')) { $requiresWin11 = [bool]$Metadata['requiresWin11'] }
            if ($Metadata.Contains('RequiresReboot')) { $requiresReboot = [bool]$Metadata['RequiresReboot'] }
            elseif ($Metadata.Contains('requiresReboot')) { $requiresReboot = [bool]$Metadata['requiresReboot'] }
        } else {
            if ($Metadata.PSObject.Properties['LaptopCaution']) { $laptopCaution = [string]$Metadata.LaptopCaution }
            elseif ($Metadata.PSObject.Properties['laptopCaution']) { $laptopCaution = [string]$Metadata.laptopCaution }
            if ($Metadata.PSObject.Properties['RequiresHybrid']) { $requiresHybrid = [bool]$Metadata.RequiresHybrid }
            elseif ($Metadata.PSObject.Properties['requiresHybridCpu']) { $requiresHybrid = [bool]$Metadata.requiresHybridCpu }
            if ($Metadata.PSObject.Properties['RequiresWin11']) { $requiresWin11 = [bool]$Metadata.RequiresWin11 }
            elseif ($Metadata.PSObject.Properties['requiresWin11']) { $requiresWin11 = [bool]$Metadata.requiresWin11 }
            if ($Metadata.PSObject.Properties['RequiresReboot']) { $requiresReboot = [bool]$Metadata.RequiresReboot }
            elseif ($Metadata.PSObject.Properties['requiresReboot']) { $requiresReboot = [bool]$Metadata.requiresReboot }
        }

        if (-not $HideDetectedSpecs) {
            if ($Profile.IsLaptop -and -not [string]::IsNullOrWhiteSpace($laptopCaution)) {
                [void]$notes.Add("Laptop Caution: $laptopCaution")
            }
            if ($requiresHybrid -and -not $Profile.IsHybridCpu) {
                [void]$notes.Add("Hybrid P+E CPU Note: detected uniform CPU ($($Profile.CpuName)).")
            }
            if ($requiresWin11 -and -not $Profile.IsWindows11) {
                [void]$notes.Add("OS Requirement: targets Windows 11 (detected build $($Profile.OsBuild)).")
            }
        }
        if ($requiresReboot) {
            [void]$notes.Add('Reboot Required after applying or reverting.')
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($Key)) {
        if (-not $HideDetectedSpecs) {
            if ($Profile.IsLaptop -and ($Key -in @('WPFTweaksServices', 'WPFTweaksHiber', 'WPFTweaksHibernation', 'WPFTogglePowerMode'))) {
                $powerState = if ($Profile.OnBattery) { 'Laptop (On Battery)' } else { 'Laptop chassis' }
                [void]$notes.Add("$powerState detected: verify sleep/battery impact before applying.")
            }
            if (($Key -in @('WPFToggleGameMode', 'WPFTogglePowerMode')) -and $Profile.PSObject.Properties['GpuTopology']) {
                $topo = [string]$Profile.GpuTopology
                if ($topo -eq 'Hybrid (Optimus)') {
                    [void]$notes.Add("Hybrid (Optimus) laptop detected: display scans out through iGPU (keep dGPU RTD3/Optimus routing healthy).")
                } elseif ($topo -eq 'MUX Switch (dGPU Direct)') {
                    [void]$notes.Add("MUX Switch (dGPU Direct) laptop detected: internal panel routes directly to dGPU.")
                }
            }
            if ($Key -eq 'WPFTweaksWindowsAI' -and -not $Profile.IsWin11_24H2OrNewer) {
                [void]$notes.Add("Copilot/Recall policies target Windows 11 24H2+ (detected build $($Profile.OsBuild)).")
            }
        }
        try {
            $compat = Get-WinXTweakCompatibility -Key $Key -Profile $Profile
            if ($compat -and -not [bool]$compat.Supported -and -not [string]::IsNullOrWhiteSpace([string]$compat.Reason)) {
                [void]$notes.Add("Compatibility $($compat.Label): $($compat.Reason)")
            }
        } catch { }
        if (-not $Profile.IsAdmin -and $sync -and $sync.configs -and $sync.configs.tweaks -and $sync.configs.tweaks.$Key) {
            $entry = $sync.configs.tweaks.$Key
            $needsAdmin = [bool](@($entry.service).Count -gt 0)
            if (-not $needsAdmin -and $entry.registry) {
                foreach ($r in @($entry.registry)) {
                    if ($r -and [string]$r.Path -match '^HKLM:') {
                        $needsAdmin = $true
                        break
                    }
                }
            }
            if ($needsAdmin) {
                [void]$notes.Add('Requires Administrator rights for HKLM/service changes.')
            }
        }
    }

    return ($notes -join ' ')
}

function Test-WinXSimulationMode {
    <#
        .SYNOPSIS
            Returns true when WinX Utility is running in non-mutating simulation mode.
    #>
    return [bool]($sync -and $sync.DryRun)
}

