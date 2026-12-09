function Get-EnthusiastMetadata {
    $ordered = [ordered]@{}
    if ($sync -and $sync.configs -and $sync.configs.enthusiast) {
        foreach ($item in @($sync.configs.enthusiast)) {
            if ($null -eq $item -or [string]::IsNullOrWhiteSpace([string]$item.id)) { continue }
            $ordered[[string]$item.id] = @{
                Cat            = [string]$item.category
                Title          = [string]$item.title
                Target         = [string]$item.target
                Restore        = [string]$item.restore
                Search         = [string]$item.search
                LaptopCaution  = if ($item.PSObject.Properties['laptopCaution']) { [string]$item.laptopCaution } else { '' }
                RequiresWin11  = if ($item.PSObject.Properties['requiresWin11']) { [bool]$item.requiresWin11 } else { $false }
                RequiresReboot = if ($item.PSObject.Properties['requiresReboot']) { [bool]$item.requiresReboot } else { $false }
            }
        }
        if ($ordered.Count -gt 0) { return $ordered }
    }
    return [ordered]@{
        '01' = @{ Cat = 'KERNEL';  Title = 'Disable Dynamic Tick (bcdedit disabledynamictick = yes)';          Target = 'bcdedit /set {current} disabledynamictick yes (Reboot)';                   Restore = 'Restore -> bcdedit /deletevalue {current} disabledynamictick';          Search = '01 kernel bcdedit dynamic tick disabledynamictick timer' }
        '02' = @{ Cat = 'KERNEL';  Title = 'Enhanced TSC Sync Policy (bcdedit tscsyncpolicy = enhanced)';       Target = 'bcdedit /set {current} tscsyncpolicy enhanced (Reboot)';                  Restore = 'Restore -> bcdedit /deletevalue {current} tscsyncpolicy';             Search = '02 kernel bcdedit tsc sync policy tscsyncpolicy cpu multi core' }
        '03' = @{ Cat = 'KERNEL';  Title = 'CSRSS Input Compositor High Priority (IFEO PerfOptions)';           Target = 'HKLM\...\IFEO\csrss.exe\PerfOptions -> Cpu=3, Io=3';                      Restore = 'Restore -> Remove csrss.exe\PerfOptions';                               Search = '03 kernel csrss input priority ifeo perfoptions mouse window' }
        '04' = @{ Cat = 'KERNEL';  Title = 'DWM Window Compositor High Priority (IFEO PerfOptions)';            Target = 'HKLM\...\IFEO\dwm.exe\PerfOptions -> Cpu=3, Io=3';                        Restore = 'Restore -> Remove dwm.exe\PerfOptions';                                 Search = '04 kernel dwm desktop window manager priority ifeo perfoptions' }
        '05' = @{ Cat = 'KERNEL';  Title = 'CPU Performance Boost Mode = Aggressive (AC)';                      Target = 'powercfg 54533251-... / be337238-... = 2 (Aggressive AC)';                Restore = 'Restore -> PerfBoostMode AC = 1 (Enabled)';                             Search = '05 kernel cpu boost mode aggressive be337238 turbo powercfg' }
        '06' = @{ Cat = 'KERNEL';  Title = 'Zero Foreground Lock Timeout (ForegroundLockTimeout = 0)';          Target = 'HKCU\Control Panel\Desktop -> ForegroundLockTimeout = 0';                 Restore = 'Restore -> ForegroundLockTimeout = 200000';                             Search = '06 kernel foreground lock timeout focus alt tab delay' }
        '07' = @{ Cat = 'KERNEL';  Title = 'Instant Shell Menus & Fast Clean App Exit';                         Target = 'Desktop -> MenuShowDelay=0, WaitToKill/Hung=2000, AutoEndTasks=1';        Restore = 'Restore -> MenuShowDelay=400, Remove timeout overrides';                Search = '07 kernel menushowdelay waittokillapptimeout hungapptimeout shell fast' }
        '08' = @{ Cat = 'NET';     Title = 'Disable Nagle Algorithm Per-NIC (TcpAckFrequency / TCPNoDelay)';    Target = 'Tcpip\Parameters\Interfaces\{NIC} -> TcpAckFrequency=1, TCPNoDelay=1';    Restore = 'Restore -> Remove TcpAckFrequency & TCPNoDelay';                        Search = '08 net nagle tcpackfrequency tcpnodelay packet latency gaming' }
        '09' = @{ Cat = 'NET';     Title = 'Disable Receive Segment Coalescing (RSC) on Active NICs';           Target = 'Disable-NetAdapterRsc -Name * (IPv4 & IPv6 RSC Off)';                     Restore = 'Restore -> Enable-NetAdapterRsc -Name *';                              Search = '09 net rsc receive segment coalescing netadapter packet batch' }
        '10' = @{ Cat = 'NET';     Title = 'Disable NIC Interrupt Moderation (*InterruptModeration = 0)';       Target = 'Class\{4d36e972-...}\*\ -> *InterruptModeration = 0';                     Restore = 'Restore -> *InterruptModeration = 1 (Enabled)';                         Search = '10 net nic interrupt moderation ethernet ping jitter' }
        '11' = @{ Cat = 'NET';     Title = 'Disable NIC Ethernet Flow Control (*FlowControl = 0)';              Target = 'Class\{4d36e972-...}\*\ -> *FlowControl = 0';                             Restore = 'Restore -> *FlowControl = 3 (Rx & Tx Enabled)';                       Search = '11 net nic flow control pause frames ethernet lan' }
        '12' = @{ Cat = 'NET';     Title = 'TCP Global Stack Tuning (Timestamps Off, ECN Off, Normal)';         Target = 'Set-NetTCPSetting / netsh int tcp -> Timestamps=Off, ECN=Off';            Restore = 'Restore -> TCP Timestamps=Enabled/Default, ECN=Default';                Search = '12 net tcp timestamps ecn autotuninglevel netsh internet' }
        '13' = @{ Cat = 'NET';     Title = 'Ephemeral TCP Port Range & Fast Reuse (MaxUserPort=65534)';         Target = 'Tcpip\Parameters -> MaxUserPort=65534, TcpTimedWaitDelay=30';             Restore = 'Restore -> Remove MaxUserPort & TcpTimedWaitDelay';                     Search = '13 net maxuserport tcptimedwaitdelay ephemeral ports socket reuse' }
        '14' = @{ Cat = 'NET';     Title = 'AFD Fast Datagram MTU Thresholds (1500 Bytes)';                     Target = 'AFD\Parameters -> FastSendDatagramThreshold=1500, FastCopyReceive=1500';  Restore = 'Restore -> Remove AFD Datagram threshold overrides';                   Search = '14 net afd fastsenddatagramthreshold mtu 1500 udp datagram' }
        '15' = @{ Cat = 'NET';     Title = 'Release 20% QoS Bandwidth Reserve (NonBestEffortLimit = 0)';        Target = 'Policies\Microsoft\Windows\Psched -> NonBestEffortLimit = 0';             Restore = 'Restore -> Remove Psched NonBestEffortLimit';                         Search = '15 net qos psched nonbesteffortlimit bandwidth limit' }
        '16' = @{ Cat = 'STORAGE'; Title = 'Disable NTFS 8.3 Short Name Generation (disable8dot3 = 1)';         Target = 'fsutil.exe behavior set disable8dot3 1';                                  Restore = 'Restore -> fsutil behavior set disable8dot3 2 (Per-Volume)';            Search = '16 storage ntfs 8.3 disable8dot3 fsutil filesystem' }
        '17' = @{ Cat = 'STORAGE'; Title = 'Increase NTFS MFT & Paged Pool Cache (memoryusage = 2)';            Target = 'fsutil.exe behavior set memoryusage 2';                                   Restore = 'Restore -> fsutil behavior set memoryusage 1 (Default)';               Search = '17 storage ntfs memoryusage mft paged pool cache fsutil' }
        '18' = @{ Cat = 'STORAGE'; Title = 'Disable SysMain & App Prefetcher for NVMe/SSD (Prefetch=0)';        Target = 'SysMain Service Disabled + PrefetchParameters\EnablePrefetcher = 0';        Restore = 'Restore -> EnablePrefetcher=3, SysMain Automatic & Running';            Search = '18 storage sysmain superfetch prefetcher enableprefetcher ssd nvme' }
        '19' = @{ Cat = 'STORAGE'; Title = 'Disable Fast Startup Hybrid Boot (Clean Cold Boots)';               Target = 'Session Manager\Power -> HiberbootEnabled = 0 (Reboot)';                  Restore = 'Restore -> HiberbootEnabled = 1 (Fast Startup Enabled)';              Search = '19 storage hiberbootenabled fast startup hybrid boot shutdown' }
        '20' = @{ Cat = 'STORAGE'; Title = 'MMCSS SystemResponsiveness = 10% (Low-Jitter Headroom)';            Target = 'Multimedia\SystemProfile -> SystemResponsiveness = 10';                   Restore = 'Restore -> SystemResponsiveness = 20 (Windows Default)';              Search = '20 storage mmcss systemresponsiveness 10 headroom cpu multimedia' }
        '21' = @{ Cat = 'STORAGE'; Title = 'AHCI Link Power Management = Active (HIPM/DIPM Off AC)';            Target = 'powercfg 0012ee47-... / 0b2d69d7-... = 0 (Active AC)';                    Restore = 'Restore -> AHCI LPM AC = 1 (HIPM, Attributes=1)';                     Search = '21 storage ahci link power management 0b2d69d7 sata ssd powercfg' }
        '22' = @{ Cat = 'STORAGE'; Title = 'Disable NTFS Auto-Compression Overhead (disablecompression = 1)';     Target = 'fsutil.exe behavior set disablecompression 1';                            Restore = 'Restore -> fsutil behavior set disablecompression 0 (Enabled)';         Search = '22 storage ntfs disablecompression fsutil filesystem io' }
        '23' = @{ Cat = 'INPUT';   Title = '1:1 Linear Raw Mouse Curve (Flat SmoothMouseX/YCurve)';             Target = 'Control Panel\Mouse -> Speed=0 + Linear SmoothMouseX/YCurve';             Restore = 'Restore -> Default Windows SmoothMouseX/YCurve & Speed=1';              Search = '23 input mouse raw curve smoothmousexcurve smoothmouseycurve 1:1 aim' }
        '24' = @{ Cat = 'INPUT';   Title = 'Keyboard Zero Repeat Delay & Max Repeat Rate';                      Target = 'Control Panel\Keyboard -> KeyboardDelay = 0, KeyboardSpeed = 31';         Restore = 'Restore -> KeyboardDelay = 1 (Windows Default)';                      Search = '24 input keyboard delay speed repeat rate 0 31' }
        '25' = @{ Cat = 'INPUT';   Title = 'Power Plan USB Selective Suspend = Disabled (AC)';                  Target = 'powercfg 2a737441-... / 48e6b7a6-... = 0 (Disabled AC)';                Restore = 'Restore -> Power Plan USB Selective Suspend AC = 1';                  Search = '25 input usb selective suspend powercfg 48e6b7a6 2a737441' }
        '26' = @{ Cat = 'INPUT';   Title = 'HD Audio Idle Power Sleep Bypass (Zero DAC Popping)';               Target = 'Class\{4d36e96c-...}\*\PowerSettings -> IdleTime = 00 00 00 00';          Restore = 'Restore -> HD Audio IdleTime = 30s (1E 00 00 00)';                    Search = '26 input hd audio idle power dac crackle pop conservationidletime' }
        '27' = @{ Cat = 'INPUT';   Title = 'Disable Accessibility Hotkey Traps (Toggle & FilterKeys)';          Target = 'Accessibility\ToggleKeys & Keyboard Response -> Flags = 58 / 122';        Restore = 'Restore -> Accessibility ToggleKeys=62, Keyboard Response=126';         Search = '27 input accessibility togglekeys filterkeys hotkeys gaming' }
        '28' = @{ Cat = 'GPU';     Title = 'Disable Aero Peek & DWM Thumbnail Cache';                           Target = 'HKCU\Software\Microsoft\Windows\DWM -> AeroPeek=0, Thumbnails=0';         Restore = 'Restore -> EnableAeroPeek=1, Remove AlwaysHibernateThumbnails';       Search = '28 gpu dwm aero peek thumbnails desktop composition' }
        '29' = @{ Cat = 'GPU';     Title = 'PCI Express ASPM Link State Power Management = Off (AC)';           Target = 'powercfg 501a4bdf-... / ee12f906-... = 0 (Off AC)';                       Restore = 'Restore -> PCIe ASPM AC = 1 (Moderate Power Savings)';                Search = '29 gpu pcie aspm link state power management 501a4bdf ee12f906' }
        '30' = @{ Cat = 'GPU';     Title = 'Multimedia Audio Class High-Priority Scheduling (Tasks\Audio)';     Target = 'Multimedia\SystemProfile\Tasks\Audio -> Pri=6, GPU=8, High/High';         Restore = 'Restore -> Tasks\Audio Priority=2, Medium, Normal';                   Search = '30 gpu audio mmcss tasks audio priority high sfio' }
        '31' = @{ Cat = 'GPU';     Title = 'Pro Audio Low-Latency Scheduling Profile (Tasks\Pro Audio)';        Target = 'Multimedia\SystemProfile\Tasks\Pro Audio -> Pri=8, GPU=8, High/High';     Restore = 'Restore -> Tasks\Pro Audio Priority=1, Medium, Normal';               Search = '31 gpu pro audio mmcss daw voip low latency scheduling' }
        '32' = @{ Cat = 'GPU';     Title = 'Win11 DirectX Windowed Optimizations & VRR Enable';                 Target = 'DirectX\UserGpuPreferences -> SwapEffectUpgrade=1;VRROptimize=1';         Restore = 'Restore -> SwapEffectUpgradeEnable=0, VRROptimizeEnable=0';           Search = '32 gpu directx windowed optimizations vrr swapeffectupgradeenable' }
    }
}

function Get-EnthusiastConstants {
    return @{
        SubgroupProcessor = '54533251-82be-4824-96c1-47b60b740d00'
        GuidPerfBoostMode = 'be337238-0d82-4146-a960-4f3749d470c7'
        SubgroupDisk      = '0012ee47-9041-4b5d-9b77-535fba8b1442'
        GuidAhciLpm       = '0b2d69d7-a2a1-449c-9680-f91c70521c60'
        SubgroupUsb       = '2a737441-1930-4402-8d77-b2bebba308a3'
        GuidUsbSuspend    = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
        SubgroupPci       = '501a4bdf-0051-4d54-887a-8323e426b15b'
        GuidPcieAspm      = 'ee12f906-d277-404b-b6da-e5fa1a576df5'
        LinearMouseX      = [byte[]]@(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00, 0xC0,0xCC,0x0C,0x00,0x00,0x00,0x00,0x00, 0x80,0x99,0x19,0x00,0x00,0x00,0x00,0x00, 0x40,0x66,0x26,0x00,0x00,0x00,0x00,0x00, 0x00,0x33,0x33,0x00,0x00,0x00,0x00,0x00)
        LinearMouseY      = [byte[]]@(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0x38,0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0x70,0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0xA8,0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0xE0,0x00,0x00,0x00,0x00,0x00)
        DefaultMouseX     = [byte[]]@(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00, 0x15,0x6E,0x00,0x00,0x00,0x00,0x00,0x00, 0x00,0x40,0x01,0x00,0x00,0x00,0x00,0x00, 0x29,0xDC,0x03,0x00,0x00,0x00,0x00,0x00, 0x00,0x00,0x28,0x00,0x00,0x00,0x00,0x00)
        DefaultMouseY     = [byte[]]@(0x00,0x00,0x00,0x00,0x00,0x00,0x00,0x00, 0xFD,0x11,0x01,0x00,0x00,0x00,0x00,0x00, 0x00,0x24,0x04,0x00,0x00,0x00,0x00,0x00, 0x00,0xFC,0x12,0x00,0x00,0x00,0x00,0x00, 0x00,0xC0,0xBB,0x01,0x00,0x00,0x00,0x00)
    }
}

function Write-EnthusiastLog {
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
    Write-WinXLog -Level $winXLvl -Component "Enthusiast" -Message "[$Level] $Message"
}

function Get-EnthusiastBcdCurrentValues {
    $map = @{}
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & bcdedit.exe /enum '{current}' 2>&1
        foreach ($line in @($lines)) {
            $s = ([string]$line).Trim()
            if ($s -match '^([A-Za-z0-9_]+)\s+(.+)$') {
                $map[$Matches[1].ToLowerInvariant()] = $Matches[2].Trim()
            }
        }
    } catch { } finally { $ErrorActionPreference = $prevEap }
    return $map
}

function Get-EnthusiastActiveNicInterfaceTargets {
    $results = [System.Collections.Generic.List[object]]::new()
    try {
        $phys = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and -not [string]::IsNullOrWhiteSpace($_.InterfaceGuid) })
        foreach ($nic in $phys) {
            $guid = [string]$nic.InterfaceGuid
            $winPath = "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
            $psPath = ConvertTo-ProTweakPsRegPath -WinRegPath $winPath
            if (Test-Path -LiteralPath $psPath) {
                $results.Add([pscustomobject]@{
                    Name    = [string]$nic.Name
                    Desc    = [string]$nic.InterfaceDescription
                    Guid    = $guid
                    WinPath = $winPath
                })
            }
        }
    } catch { }
    return $results.ToArray()
}

function Get-EnthusiastNicDriverClassPaths {
    $results = [System.Collections.Generic.List[object]]::new()
    try {
        $physNames = @{}
        foreach ($n in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and -not [string]::IsNullOrWhiteSpace($_.InterfaceGuid) })) {
            $physNames[$n.InterfaceGuid.Trim('{}').ToLowerInvariant()] = [string]$n.Name
        }
        if ($physNames.Count -eq 0) { return $results.ToArray() }
        $classBase = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
        if (Test-Path -LiteralPath $classBase) {
            foreach ($sub in @(Get-ChildItem -LiteralPath $classBase -ErrorAction SilentlyContinue)) {
                if ($sub.PSChildName -notmatch '^\d{4}$') { continue }
                $props = Get-ItemProperty -LiteralPath $sub.PSPath -ErrorAction SilentlyContinue
                if ($null -eq $props -or [string]::IsNullOrWhiteSpace($props.NetCfgInstanceId)) { continue }
                $cleanId = ([string]$props.NetCfgInstanceId).Trim('{}').ToLowerInvariant()
                if (-not $physNames.ContainsKey($cleanId)) { continue }
                $results.Add([pscustomobject]@{
                    Name            = $physNames[$cleanId]
                    WinPath         = "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\$($sub.PSChildName)"
                    HasIntMod       = ($null -ne $props.PSObject.Properties['*InterruptModeration'])
                    HasFlowControl  = ($null -ne $props.PSObject.Properties['*FlowControl'])
                    HasRsc          = ($null -ne $props.PSObject.Properties['*RscIPv4']) -or ($null -ne $props.PSObject.Properties['*RscIPv6'])
                })
            }
        }
    } catch { }
    return $results.ToArray()
}

function Get-EnthusiastRscCapableAdapters {
    $results = [System.Collections.Generic.List[object]]::new()
    try {
        if (-not (Get-Command Get-NetAdapterRsc -ErrorAction SilentlyContinue)) {
            return $results.ToArray()
        }
        $nicClasses = @(Get-EnthusiastNicDriverClassPaths)
        $upNames = @($nicClasses | ForEach-Object { $_.Name })
        if ($upNames.Count -eq 0) {
            $upNames = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | ForEach-Object { [string]$_.Name })
        }
        if ($upNames.Count -eq 0) { return $results.ToArray() }
        $classRscByName = @{}
        foreach ($nc in $nicClasses) {
            $classRscByName[[string]$nc.Name] = [bool]$nc.HasRsc
        }
        foreach ($rsc in @(Get-NetAdapterRsc -ErrorAction SilentlyContinue | Where-Object { $_.Name -in $upNames })) {
            $hasClassRsc = ($classRscByName.ContainsKey([string]$rsc.Name) -and $classRscByName[[string]$rsc.Name])
            $v4Reason = if ($rsc.PSObject.Properties['IPv4FailureReason']) { [string]$rsc.IPv4FailureReason } else { '' }
            $v6Reason = if ($rsc.PSObject.Properties['IPv6FailureReason']) { [string]$rsc.IPv6FailureReason } else { '' }
            $isCapable = $hasClassRsc -or ($rsc.IPv4Enabled -eq $true) -or ($rsc.IPv6Enabled -eq $true) -or ($v4Reason -eq 'NicProperties') -or ($v6Reason -eq 'NicProperties')
            if ($isCapable) {
                [void]$results.Add($rsc)
            }
        }
    } catch { }
    return $results.ToArray()
}

function Test-EnthusiastBinaryZero {
    param($Value)
    if ($null -eq $Value) { return $false }
    if ($Value -is [byte[]]) {
        if ($Value.Length -lt 4) { return $false }
        return ($Value[0] -eq 0 -and $Value[1] -eq 0 -and $Value[2] -eq 0 -and $Value[3] -eq 0)
    }
    try {
        return ([int]$Value -eq 0)
    } catch {
        return $false
    }
}

function Get-EnthusiastAudioPowerPaths {
    $results = [System.Collections.Generic.List[string]]::new()
    try {
        $audioBase = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\{4d36e96c-e325-11ce-bfc1-08002be10318}'
        if (Test-Path -LiteralPath $audioBase) {
            foreach ($sub in @(Get-ChildItem -LiteralPath $audioBase -ErrorAction SilentlyContinue)) {
                if ($sub.PSChildName -notmatch '^\d{4}$') { continue }
                $pwrKey = Join-Path $sub.PSPath 'PowerSettings'
                if (Test-Path -LiteralPath $pwrKey) {
                    $props = Get-ItemProperty -LiteralPath $pwrKey -ErrorAction SilentlyContinue
                    if ($props -and (($null -ne $props.PSObject.Properties['ConservationIdleTime']) -or ($null -ne $props.PSObject.Properties['PerformanceIdleTime']))) {
                        [void]$results.Add("HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e96c-e325-11ce-bfc1-08002be10318}\$($sub.PSChildName)\PowerSettings")
                    }
                }
            }
        }
    } catch { }
    return $results.ToArray()
}

function Get-EnthusiastTelemetrySummaryData {
    $bcd = Get-EnthusiastBcdCurrentValues
    $dynTick = if ($bcd.ContainsKey('disabledynamictick')) { $bcd['disabledynamictick'] } else { 'Default (Enabled)' }
    $tscSync = if ($bcd.ContainsKey('tscsyncpolicy')) { $bcd['tscsyncpolicy'] } else { 'Default' }

    $trimEnabled = 'Unknown'
    try {
        $dn = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableDeleteNotify'
        $trimEnabled = if ($null -eq $dn -or [int]$dn -eq 0) { 'TRIM Active' } else { 'TRIM Off' }
    } catch { }

    $schemeName = 'Balanced'
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = (& powercfg.exe /getactivescheme 2>&1) -join ' '
        if ($out -match '\(([^)]+)\)\s*$') { $schemeName = $Matches[1].Trim() }
    } catch { } finally { $ErrorActionPreference = $prevEap }

    $nicCount = @(Get-EnthusiastActiveNicInterfaceTargets).Count

    $formFactor = 'PC'
    $cpuSpec = 'Unknown CPU'
    $ramSpec = '-- GB'
    $gpuSpec = 'Unknown GPU'
    if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) {
        try {
            $envProf = Get-WinXEnvironmentProfile
            if ($null -ne $envProf) {
                $formFactor = [string]$envProf.FormFactor
                $cpuArch = if ($envProf.IsHybridCpu) { 'Hybrid P+E' } else { 'Uniform' }
                $cpuSpec = "$($envProf.CpuName) ($($envProf.CpuCores)C/$($envProf.CpuThreads)T, $cpuArch)"
                $ramSpec = [string]$envProf.RamSpec
                if ($envProf.PSObject.Properties['GpuName'] -and $envProf.PSObject.Properties['GpuTopology']) {
                    $vramTxt = if ([double]$envProf.GpuVramGb -gt 0) { ", $([string]$envProf.GpuVramGb) GB VRAM" } else { '' }
                    $hagsStr = if ($null -eq $envProf.HagsMode) { 'Default' } elseif ([int]$envProf.HagsMode -eq 1) { 'Off(1)' } else { 'On(2)' }
                    $gpuSpec = "$($envProf.GpuName) [$($envProf.GpuTopology)$vramTxt, HAGS=$hagsStr]"
                }
            }
        } catch { }
    }

    return [PSCustomObject]@{
        OsBuild     = [Environment]::OSVersion.Version.Build
        FormFactor  = $formFactor
        CpuSpec     = $cpuSpec
        RamSpec     = $ramSpec
        GpuSpec     = $gpuSpec
        DynamicTick = $dynTick
        TscSync     = $tscSync
        TrimStatus  = $trimEnabled
        PowerPlan   = $schemeName
        ActiveNics  = $nicCount
    }
}

function Get-EnthusiastHardwareScanPresetData {
    param([switch]$ForceRefresh)

    if (Get-Command Get-WinXCachedState -ErrorAction SilentlyContinue) {
        $cachedPreset = Get-WinXCachedState -Scope 'EnthusiastHardwarePreset' -MaxAgeSeconds 86400 -ForceRefresh:$ForceRefresh
        if ($null -ne $cachedPreset) {
            return $cachedPreset
        }
    }

    $formFactor = 'PC'
    $onBattery = $false
    $gpuTopology = 'iGPU Only'
    $isHybridOptimus = $false
    $isMuxSwitch = $false
    if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) {
        try {
            $envProf = Get-WinXEnvironmentProfile -ForceRefresh:$ForceRefresh
            if ($null -ne $envProf) {
                $formFactor = [string]$envProf.FormFactor
                $onBattery = [bool]$envProf.OnBattery
                if ($envProf.PSObject.Properties['GpuTopology']) { $gpuTopology = [string]$envProf.GpuTopology }
                if ($envProf.PSObject.Properties['IsHybridOptimus']) { $isHybridOptimus = [bool]$envProf.IsHybridOptimus }
                if ($envProf.PSObject.Properties['IsMuxSwitch']) { $isMuxSwitch = [bool]$envProf.IsMuxSwitch }
            }
        } catch { }
    }
    $isLaptop = ($formFactor -eq 'LAPTOP')

    $isSsd = $false
    $isNvme = $false
    $hasSataOrAhciDisk = $false
    $storageTag = 'HDD/Unknown'
    try {
        $allDisks = @()
        try { $allDisks = @(Get-PhysicalDisk -ErrorAction SilentlyContinue) } catch { $allDisks = @() }
        if ($allDisks.Count -eq 0) {
            try { $allDisks = @(Get-CimInstance -Namespace root\Microsoft\Windows\Storage -ClassName MSFT_PhysicalDisk -ErrorAction SilentlyContinue) } catch { $allDisks = @() }
        }
        $sysDisk = $null
        if ($allDisks.Count -gt 0) {
            $sysLetter = $env:SystemDrive.TrimEnd(':')
            $part = Get-Partition -DriveLetter $sysLetter -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($part) {
                $sysDisk = $allDisks | Where-Object { [string]$_.DeviceId -eq [string]$part.DiskNumber } | Select-Object -First 1
            }
            if (-not $sysDisk) { $sysDisk = $allDisks | Select-Object -First 1 }
            $hasSataOrAhciDisk = (@($allDisks | Where-Object { $_.BusType -in @('SATA', 'ATA', 'RAID', 3, 8, 11) }).Count -gt 0)
        }
        if ($sysDisk) {
            $isNvme = ($sysDisk.BusType -in @('NVMe', 17))
            $isSsd = $isNvme -or ($sysDisk.MediaType -in @('SSD', 4)) -or ($sysDisk.SpindleSpeed -eq 0)
            $storageTag = if ($isNvme) { 'NVMe' } elseif ($isSsd) { 'SSD' } else { 'HDD' }
            if (-not $hasSataOrAhciDisk -and $isSsd -and -not $isNvme -and ($null -eq $sysDisk.BusType -or $sysDisk.BusType -eq 0 -or [string]$sysDisk.BusType -eq 'Unknown')) {
                $hasSataOrAhciDisk = $true
            }
        }
    } catch { }

    $nicTargets = @(Get-EnthusiastActiveNicInterfaceTargets)
    $nicDrivers = @(Get-EnthusiastNicDriverClassPaths)
    $hasUpNic = ($nicTargets.Count -gt 0)
    $hasIntMod = (@($nicDrivers | Where-Object { $_.HasIntMod }).Count -gt 0)
    $hasFlowCtrl = (@($nicDrivers | Where-Object { $_.HasFlowControl }).Count -gt 0)
    $hasRsc = (@(Get-EnthusiastRscCapableAdapters).Count -gt 0)

    $needsTcpGlobalTune = $false
    try {
        if (Get-Command Get-NetTCPSetting -ErrorAction SilentlyContinue) {
            $tcpInternet = Get-NetTCPSetting -SettingName 'Internet' -ErrorAction SilentlyContinue
            if ($tcpInternet -and (
                [string]$tcpInternet.Timestamps -ne 'Disabled' -or
                [string]$tcpInternet.EcnCapability -ne 'Disabled' -or
                [string]$tcpInternet.AutoTuningLevelLocal -ne 'Normal'
            )) {
                $needsTcpGlobalTune = $true
            }
        }
    } catch { }

    $audioPaths = @(Get-EnthusiastAudioPowerPaths)
    $hasAudioPwr = ($audioPaths.Count -gt 0)
    $osBuild = [Environment]::OSVersion.Version.Build
    $isWin11 = ($osBuild -ge 22000)

    $schemeGuid = if (Get-Command Get-WinXActivePowerSchemeGuid -ErrorAction SilentlyContinue) { Get-WinXActivePowerSchemeGuid } else { $null }
    $hasPowerCapFn = [bool](Get-Command Test-WinXPowerSettingSupport -ErrorAction SilentlyContinue)
    $canPerfBoost = (-not $hasPowerCapFn) -or ([bool](Test-WinXPowerSettingSupport -SubgroupGuid '54533251-82be-4824-96c1-47b60b740d00' -SettingGuid 'be337238-0d82-4146-a960-4f3749d470c7' -DesiredIndex 2 -SchemeGuid $schemeGuid).Supported)
    $canAhciLpm   = (-not $hasPowerCapFn) -or ([bool](Test-WinXPowerSettingSupport -SubgroupGuid '0012ee47-9041-4b5d-9b77-535fba8b1442' -SettingGuid '0b2d69d7-a2a1-449c-9680-f91c70521c60' -DesiredIndex 0 -SchemeGuid $schemeGuid).Supported)
    $canUsbSusp   = (-not $hasPowerCapFn) -or ([bool](Test-WinXPowerSettingSupport -SubgroupGuid '2a737441-1930-4402-8d77-b2bebba308a3' -SettingGuid '48e6b7a6-50f5-4782-a5d4-53bb8f07e226' -DesiredIndex 0 -SchemeGuid $schemeGuid).Supported)
    $canPcieAspm  = (-not $hasPowerCapFn) -or ([bool](Test-WinXPowerSettingSupport -SubgroupGuid '501a4bdf-0051-4d54-887a-8323e426b15b' -SettingGuid 'ee12f906-d277-404b-b6da-e5fa1a576df5' -DesiredIndex 0 -SchemeGuid $schemeGuid).Supported)

    # Core universally safe kernel, network stack, NTFS, input, and UI responsiveness tweaks
    $picked = [System.Collections.Generic.List[int]]::new([int[]]@(3,4,6,7,13,14,15,16,17,19,20,23,24,27,28))

    if (-not $isLaptop) {
        foreach ($n in @(1,2)) { if (-not $picked.Contains($n)) { $picked.Add($n) } }
        if ($canPerfBoost -and -not $picked.Contains(5)) { $picked.Add(5) }
        if ($canUsbSusp -and -not $picked.Contains(25)) { $picked.Add(25) }
        if ($canPcieAspm -and -not $picked.Contains(29)) { $picked.Add(29) }
    } elseif (-not $onBattery) {
        # Plugged-in laptop benefits from USB selective suspend off without sacrificing battery C-states
        if ($canUsbSusp -and -not $picked.Contains(25)) { $picked.Add(25) }
        # MUX Switch (dGPU Direct) on AC can safely turn off PCIe ASPM; Hybrid (Optimus) keeps ASPM so dGPU RTD3/D3Cold works
        if ($isMuxSwitch -and $canPcieAspm -and -not $picked.Contains(29)) { $picked.Add(29) }
    }

    if ($isSsd) {
        foreach ($n in @(18,22)) { if (-not $picked.Contains($n)) { $picked.Add($n) } }
        if (-not $isLaptop -and $hasSataOrAhciDisk -and $canAhciLpm -and -not $picked.Contains(21)) { $picked.Add(21) }
    }

    if ($hasUpNic) {
        if (-not $picked.Contains(8)) { $picked.Add(8) }
        if ($hasRsc -and -not $picked.Contains(9)) { $picked.Add(9) }
        if ($hasIntMod -and -not $picked.Contains(10)) { $picked.Add(10) }
        if ($hasFlowCtrl -and -not $picked.Contains(11)) { $picked.Add(11) }
        if ($needsTcpGlobalTune -and -not $picked.Contains(12)) { $picked.Add(12) }
    }

    if ($hasAudioPwr) {
        foreach ($n in @(26,30)) { if (-not $picked.Contains($n)) { $picked.Add($n) } }
    } else {
        if (-not $picked.Contains(30)) { $picked.Add(30) }
    }

    if ($isWin11 -and -not $picked.Contains(32)) {
        $picked.Add(32)
    }

    $sortedNums = @($picked | Sort-Object)
    $nicTag = if ($hasUpNic) { "$($nicTargets.Count) NIC" } else { 'No Active NIC' }
    $osTag = if ($isWin11) { 'Win11' } else { 'Win10' }
    $powerTag = if ($isLaptop -and $onBattery) { 'Battery' } else { 'AC' }
    $gpuTag = if ($isMuxSwitch) { 'MUX Direct' } elseif ($isHybridOptimus) { 'Optimus' } elseif ($gpuTopology -eq 'Desktop dGPU') { 'dGPU' } else { 'iGPU' }

    $presetResult = [PSCustomObject]@{
        Numbers = $sortedNums
        Summary = "Auto Hadware Scan [$formFactor ($powerTag) / $gpuTag / $storageTag / $nicTag / $osTag]"
    }
    if (Get-Command Set-WinXCachedState -ErrorAction SilentlyContinue) {
        Set-WinXCachedState -Scope 'EnthusiastHardwarePreset' -Data $presetResult
    }
    return $presetResult
}

function Get-EnthusiastAllStatesData {
    param(
        [switch]$ForceRefresh,
        [bool]$TcpTuningUserApplied = $false
    )
    $persistedTcpFlag = $false
    try {
        $persistedTcpFlag = ((Get-ProTweakRegValueData 'HKCU\Software\WinXUtility\AppliedFlags' 'Enth12TcpTuning') -eq 1)
    } catch { $persistedTcpFlag = $false }
    $effectiveTcpFlag = ($TcpTuningUserApplied -or $persistedTcpFlag)
    if (Get-Command Get-WinXCachedState -ErrorAction SilentlyContinue) {
        $cached = Get-WinXCachedState -Scope 'Enthusiast' -MaxAgeSeconds 25 -ForceRefresh:$ForceRefresh
        if ($null -ne $cached -and ($null -ne $cached.PSObject.Properties['TcpTuningUserApplied']) -and ([bool]$cached.TcpTuningUserApplied -eq [bool]$effectiveTcpFlag)) {
            return $cached
        }
    }
    $c = Get-EnthusiastConstants
    $envProf = if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) { Get-WinXEnvironmentProfile -ForceRefresh:$ForceRefresh } else { $null }
    $schemeGuid = Get-ProTweakActivePowerSchemeGuid
    $states = [ordered]@{}
    $details = @{}
    $labels = @{}
    $supported = @{}
    $supportLabels = @{}
    $supportReasons = @{}
    for ($i = 1; $i -le 32; $i++) {
        $pad = '{0:D2}' -f $i
        $states[$pad] = $false
        $labels[$pad] = '[ACTIVE]'
        $supported[$pad] = $true
        $supportLabels[$pad] = ''
        $supportReasons[$pad] = ''
    }

    $bcd = Get-EnthusiastBcdCurrentValues
    $states['01'] = ($bcd.ContainsKey('disabledynamictick') -and $bcd['disabledynamictick'] -match '^(?i)(yes|ya|ja|oui|s[ií]|sim|s[iì]|tak|da|evet|true|1)$')
    $states['02'] = ($bcd.ContainsKey('tscsyncpolicy') -and $bcd['tscsyncpolicy'] -match '^(?i)enhanced$')

    $csrssCpu = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\csrss.exe\PerfOptions' 'CpuPriorityClass'
    $states['03'] = ($null -ne $csrssCpu -and [int]$csrssCpu -ge 3)

    $dwmCpu = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\dwm.exe\PerfOptions' 'CpuPriorityClass'
    $states['04'] = ($null -ne $dwmCpu -and [int]$dwmCpu -ge 3)

    $boostAc = Get-ProTweakPowerCfgAcIndex -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidPerfBoostMode
    $states['05'] = ($null -ne $boostAc -and [int]$boostAc -eq 2)
    if ($states['05']) { $labels['05'] = '[ACTIVE: Aggressive]' }

    $fgLock = Get-ProTweakRegValueData 'HKCU\Control Panel\Desktop' 'ForegroundLockTimeout'
    $states['06'] = ($null -ne $fgLock -and [int]$fgLock -eq 0)

    $menuDelay = Get-ProTweakRegValueData 'HKCU\Control Panel\Desktop' 'MenuShowDelay'
    $autoEnd   = Get-ProTweakRegValueData 'HKCU\Control Panel\Desktop' 'AutoEndTasks'
    $states['07'] = ([string]$menuDelay -eq '0' -and [string]$autoEnd -eq '1')

    $nicTargets = @(Get-EnthusiastActiveNicInterfaceTargets)
    if ($nicTargets.Count -gt 0) {
        $nagleActive = 0
        foreach ($nt in $nicTargets) {
            $ack = Get-ProTweakRegValueData $nt.WinPath 'TcpAckFrequency'
            $nd  = Get-ProTweakRegValueData $nt.WinPath 'TCPNoDelay'
            if ($null -ne $ack -and $null -ne $nd -and [string]$ack -eq '1' -and [string]$nd -eq '1') { $nagleActive++ }
        }
        $states['08'] = ($nagleActive -eq $nicTargets.Count)
        if ($states['08']) {
            $labels['08'] = "[ACTIVE: $nagleActive NIC]"
            $details['08'] = "$nagleActive/$($nicTargets.Count) active adapter(s) with TcpAckFrequency=1 & TCPNoDelay=1"
        }
    }

    try {
        $rscs = @(Get-EnthusiastRscCapableAdapters)
        if ($rscs.Count -gt 0) {
            $stillEnabled = @($rscs | Where-Object { $_.IPv4Enabled -eq $true -or $_.IPv6Enabled -eq $true })
            $states['09'] = ($stillEnabled.Count -eq 0)
            if ($states['09']) { $labels['09'] = "[ACTIVE: $($rscs.Count) NIC]" }
        }
    } catch { }

    $nicClassList = @(Get-EnthusiastNicDriverClassPaths)
    $intCapable = @($nicClassList | Where-Object { $_.HasIntMod })
    if ($intCapable.Count -gt 0) {
        $intOff = @($intCapable | Where-Object { [string](Get-ProTweakRegValueData $_.WinPath '*InterruptModeration') -eq '0' })
        $states['10'] = ($intOff.Count -eq $intCapable.Count)
        if ($states['10']) { $labels['10'] = "[ACTIVE: $($intOff.Count) NIC]" }
    }

    $flowCapable = @($nicClassList | Where-Object { $_.HasFlowControl })
    if ($flowCapable.Count -gt 0) {
        $flowOff = @($flowCapable | Where-Object { [string](Get-ProTweakRegValueData $_.WinPath '*FlowControl') -eq '0' })
        $states['11'] = ($flowOff.Count -eq $flowCapable.Count)
        if ($states['11']) { $labels['11'] = "[ACTIVE: $($flowOff.Count) NIC]" }
    }

    try {
        if ($effectiveTcpFlag) {
            $tcpMatched = $false
            if (Get-Command Get-NetTCPSetting -ErrorAction SilentlyContinue) {
                $tcpInternet = Get-NetTCPSetting -SettingName 'Internet' -ErrorAction SilentlyContinue
                if ($tcpInternet) {
                    $tcpMatched = ([string]$tcpInternet.Timestamps -eq 'Disabled' -and [string]$tcpInternet.EcnCapability -eq 'Disabled')
                }
            }
            if (-not $tcpMatched) {
                $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
                try {
                    $netshTcp = (& netsh.exe int tcp show global 2>&1) -join "`n"
                    if ($netshTcp -match '(?im)ECN\s+Capability\s*:\s*disabled' -and $netshTcp -match '(?im)Timestamps\s*:\s*disabled') {
                        $tcpMatched = $true
                    }
                } catch { } finally { $ErrorActionPreference = $prevEap }
            }
            $states['12'] = $tcpMatched
        }
    } catch { }

    $maxPort = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxUserPort'
    $twDelay = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpTimedWaitDelay'
    $states['13'] = ($null -ne $maxPort -and $null -ne $twDelay -and [string]$maxPort -eq '65534' -and [string]$twDelay -eq '30')

    $afdSend = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastSendDatagramThreshold'
    $afdRecv = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastCopyReceiveThreshold'
    $states['14'] = ($null -ne $afdSend -and $null -ne $afdRecv -and [string]$afdSend -eq '1500' -and [string]$afdRecv -eq '1500')

    $qosReserve = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched' 'NonBestEffortLimit'
    $states['15'] = ($null -ne $qosReserve -and [int]$qosReserve -eq 0)

    $d83 = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisable8dot3NameCreation'
    $states['16'] = ($null -ne $d83 -and [int]$d83 -eq 1)

    $memUsage = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsMemoryUsage'
    $states['17'] = ($null -ne $memUsage -and [int]$memUsage -eq 2)

    $prefVal = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' 'EnablePrefetcher'
    $sysMainSvc = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
    $sysMainDisabled = ($null -eq $sysMainSvc -or ([string]$sysMainSvc.StartType -eq 'Disabled' -and [string]$sysMainSvc.Status -eq 'Stopped'))
    $states['18'] = ($null -ne $prefVal -and [int]$prefVal -eq 0 -and $sysMainDisabled)

    $hiberBoot = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled'
    $states['19'] = ($null -ne $hiberBoot -and [int]$hiberBoot -eq 0)

    $sysResp = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness'
    $states['20'] = ($null -ne $sysResp -and [int]$sysResp -eq 10)
    if ($states['20']) { $labels['20'] = '[ACTIVE: 10%]' }

    $ahciAc = Get-ProTweakPowerCfgAcIndex -SubgroupGuid $c.SubgroupDisk -SettingGuid $c.GuidAhciLpm
    $states['21'] = ($null -ne $ahciAc -and [int]$ahciAc -eq 0)

    $ntfsComp = Get-ProTweakRegValueData 'HKLM\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableCompression'
    $states['22'] = ($null -ne $ntfsComp -and [int]$ntfsComp -eq 1)

    $mSpeed = Get-ProTweakRegValueData 'HKCU\Control Panel\Mouse' 'MouseSpeed'
    $mCurveX = Get-ProTweakRegValueData 'HKCU\Control Panel\Mouse' 'SmoothMouseXCurve'
    $isLinearX = ($mCurveX -is [byte[]] -and $mCurveX.Length -ge 40 -and $mCurveX[8] -eq 0xC0 -and $mCurveX[9] -eq 0xCC)
    $states['23'] = ([string]$mSpeed -eq '0' -and $isLinearX)

    $kbDelay = Get-ProTweakRegValueData 'HKCU\Control Panel\Keyboard' 'KeyboardDelay'
    $kbSpeed = Get-ProTweakRegValueData 'HKCU\Control Panel\Keyboard' 'KeyboardSpeed'
    $states['24'] = ([string]$kbDelay -eq '0' -and [string]$kbSpeed -eq '31')

    $usbAc = Get-ProTweakPowerCfgAcIndex -SubgroupGuid $c.SubgroupUsb -SettingGuid $c.GuidUsbSuspend
    $states['25'] = ($null -ne $usbAc -and [int]$usbAc -eq 0)

    $audioPaths = @(Get-EnthusiastAudioPowerPaths)
    if ($audioPaths.Count -gt 0) {
        $audioZero = 0
        foreach ($ap in $audioPaths) {
            $ci = Get-ProTweakRegValueData $ap 'ConservationIdleTime'
            $pi = Get-ProTweakRegValueData $ap 'PerformanceIdleTime'
            $ciZero = ($null -eq $ci) -or (Test-EnthusiastBinaryZero $ci)
            $piZero = ($null -eq $pi) -or (Test-EnthusiastBinaryZero $pi)
            if (($null -ne $ci -or $null -ne $pi) -and $ciZero -and $piZero) {
                $audioZero++
            }
        }
        $states['26'] = ($audioZero -eq $audioPaths.Count)
        if ($states['26']) { $labels['26'] = "[ACTIVE: $audioZero Audio]" }
    }

    $tkFlags = Get-ProTweakRegValueData 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags'
    $krFlags = Get-ProTweakRegValueData 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags'
    $states['27'] = ([string]$tkFlags -eq '58' -and [string]$krFlags -eq '122')

    $aeroPeek = Get-ProTweakRegValueData 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek'
    $thumbHib = Get-ProTweakRegValueData 'HKCU\Software\Microsoft\Windows\DWM' 'AlwaysHibernateThumbnails'
    $states['28'] = ($null -ne $aeroPeek -and $null -ne $thumbHib -and [string]$aeroPeek -eq '0' -and [string]$thumbHib -eq '0')

    $aspmAc = Get-ProTweakPowerCfgAcIndex -SubgroupGuid $c.SubgroupPci -SettingGuid $c.GuidPcieAspm
    $states['29'] = ($null -ne $aspmAc -and [int]$aspmAc -eq 0)

    $audPri = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio' 'Priority'
    $audCat = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio' 'Scheduling Category'
    $states['30'] = ($null -ne $audPri -and [string]$audPri -eq '6' -and [string]$audCat -eq 'High')

    $proAudPri = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Pro Audio' 'Priority'
    $proAudCat = Get-ProTweakRegValueData 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Pro Audio' 'Scheduling Category'
    $states['31'] = ($null -ne $proAudPri -and [string]$proAudPri -eq '8' -and [string]$proAudCat -eq 'High')

    $dxPref = [string](Get-ProTweakRegValueData 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings')
    $states['32'] = ($dxPref -match 'SwapEffectUpgradeEnable=1' -and $dxPref -match 'VRROptimizeEnable=1')

    $hasPowerCapFn = [bool](Get-Command Test-WinXPowerSettingSupport -ErrorAction SilentlyContinue)
    if (-not $states['05'] -and $hasPowerCapFn) {
        $pbm = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupProcessor -SettingGuid $c.GuidPerfBoostMode -DesiredIndex 2 -SchemeGuid $schemeGuid
        if ($pbm -and -not [bool]$pbm.Supported) {
            $supported['05'] = $false; $supportLabels['05'] = $pbm.Label; $supportReasons['05'] = $pbm.Reason
        }
    }
    if (-not $states['08'] -and $nicTargets.Count -eq 0) {
        $supported['08'] = $false; $supportLabels['08'] = '[NO ACTIVE NIC]'; $supportReasons['08'] = 'No active (Up) physical network adapter detected.'
    }
    if (-not $states['09']) {
        if ($nicTargets.Count -eq 0) {
            $supported['09'] = $false; $supportLabels['09'] = '[NO ACTIVE NIC]'; $supportReasons['09'] = 'No active (Up) physical network adapter detected.'
        } elseif (@($rscs).Count -eq 0) {
            $supported['09'] = $false; $supportLabels['09'] = '[NO RSC NIC]'; $supportReasons['09'] = 'Active physical NIC(s) do not expose Receive Segment Coalescing (RSC).'
        }
    }
    if (-not $states['10']) {
        if ($nicClassList.Count -eq 0) {
            $supported['10'] = $false; $supportLabels['10'] = '[NO ACTIVE NIC]'; $supportReasons['10'] = 'No active physical network adapter detected.'
        } elseif ($intCapable.Count -eq 0) {
            $supported['10'] = $false; $supportLabels['10'] = '[NO INTMOD NIC]'; $supportReasons['10'] = 'Active NIC driver does not expose *InterruptModeration.'
        }
    }
    if (-not $states['11']) {
        if ($nicClassList.Count -eq 0) {
            $supported['11'] = $false; $supportLabels['11'] = '[NO ACTIVE NIC]'; $supportReasons['11'] = 'No active physical network adapter detected.'
        } elseif ($flowCapable.Count -eq 0) {
            $supported['11'] = $false; $supportLabels['11'] = '[NO FLOWCTL NIC]'; $supportReasons['11'] = 'Active NIC driver does not expose *FlowControl.'
        }
    }
    if (-not $states['18'] -and (-not $sysMainSvc) -and (-not (Test-Path -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters'))) {
        $supported['18'] = $false; $supportLabels['18'] = '[NO SYSMAIN]'; $supportReasons['18'] = 'SysMain service and PrefetchParameters key are missing on this Windows edition.'
    }
    if (-not $states['21']) {
        if ($envProf -and $null -ne $envProf.PSObject.Properties['HasSataOrAhciDisk'] -and $null -ne $envProf.HasSataOrAhciDisk -and -not [bool]$envProf.HasSataOrAhciDisk) {
            $supported['21'] = $false; $supportLabels['21'] = '[NO SATA/AHCI]'; $supportReasons['21'] = 'System uses NVMe storage only (no SATA/AHCI disk detected).'
        } elseif ($hasPowerCapFn) {
            $ahciCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupDisk -SettingGuid $c.GuidAhciLpm -DesiredIndex 0 -SchemeGuid $schemeGuid
            if ($ahciCap -and -not [bool]$ahciCap.Supported) {
                $supported['21'] = $false; $supportLabels['21'] = $ahciCap.Label; $supportReasons['21'] = $ahciCap.Reason
            }
        }
    }
    if (-not $states['25'] -and $hasPowerCapFn) {
        $usbCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupUsb -SettingGuid $c.GuidUsbSuspend -DesiredIndex 0 -SchemeGuid $schemeGuid
        if ($usbCap -and -not [bool]$usbCap.Supported) {
            $supported['25'] = $false; $supportLabels['25'] = $usbCap.Label; $supportReasons['25'] = $usbCap.Reason
        }
    }
    if (-not $states['26'] -and $audioPaths.Count -eq 0) {
        $supported['26'] = $false; $supportLabels['26'] = '[NO HD AUDIO]'; $supportReasons['26'] = 'No HD Audio device exposing ConservationIdleTime/PerformanceIdleTime detected.'
    }
    if (-not $states['29'] -and $hasPowerCapFn) {
        $aspmCap = Test-WinXPowerSettingSupport -SubgroupGuid $c.SubgroupPci -SettingGuid $c.GuidPcieAspm -DesiredIndex 0 -SchemeGuid $schemeGuid
        if ($aspmCap -and -not [bool]$aspmCap.Supported) {
            $supported['29'] = $false; $supportLabels['29'] = $aspmCap.Label; $supportReasons['29'] = $aspmCap.Reason
        }
    }
    if (-not $states['32']) {
        $isWin11 = if ($envProf) { [bool]$envProf.IsWindows11 } else { ([Environment]::OSVersion.Version.Build -ge 22000) }
        if (-not $isWin11) {
            $supported['32'] = $false; $supportLabels['32'] = '[WIN11 ONLY]'; $supportReasons['32'] = 'DirectX Windowed Optimizations require Windows 11 (Build 22000+).'
        }
    }

    $resultObj = [PSCustomObject]@{
        TcpTuningUserApplied = [bool]$effectiveTcpFlag
        Telemetry            = Get-EnthusiastTelemetrySummaryData
        States               = $states
        Details              = $details
        Labels               = $labels
        Supported            = $supported
        SupportLabels        = $supportLabels
        SupportReasons       = $supportReasons
    }
    if (Get-Command Set-WinXCachedState -ErrorAction SilentlyContinue) {
        Set-WinXCachedState -Scope 'Enthusiast' -Data $resultObj
    }
    return $resultObj
}

function Invoke-EnthusiastApplyWorker {
    param([string[]]$EligibleIds, [bool]$CurrentTcpTuningUserApplied = $false)
    $c = Get-EnthusiastConstants
    $scheme = Get-ProTweakActivePowerSchemeGuid
    $errorCount = 0
    if (Get-Command New-WinXEnthusiastTransactionSnapshot -ErrorAction SilentlyContinue) {
        $null = New-WinXEnthusiastTransactionSnapshot -EligibleIds $EligibleIds
    }

    foreach ($id in @($EligibleIds)) {
        try {
            Step-WinXJob -Status "Applying Enthusiast #$id..." -State 'Indeterminate'
            switch ($id) {
                '01' { Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/set', '{current}', 'disabledynamictick', 'yes') 'APPLY' 'Default' 'disabledynamictick=yes' }
                '02' { Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/set', '{current}', 'tscsyncpolicy', 'enhanced') 'APPLY' 'Default' 'tscsyncpolicy=enhanced' }
                '03' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\csrss.exe\PerfOptions'
                    Set-ProTweakRegDwordSafe $p 'CpuPriorityClass' 3
                    Set-ProTweakRegDwordSafe $p 'IoPriority' 3
                }
                '04' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\dwm.exe\PerfOptions'
                    Set-ProTweakRegDwordSafe $p 'CpuPriorityClass' 3
                    Set-ProTweakRegDwordSafe $p 'IoPriority' 3
                }
                '05' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('-attributes', $c.SubgroupProcessor, $c.GuidPerfBoostMode, '-ATTRIB_HIDE') 'INFO' 'Hidden' 'Visible' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupProcessor, $c.GuidPerfBoostMode, '2') 'APPLY' 'Enabled' '2 (Aggressive AC)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'APPLY' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '06' { Set-ProTweakRegDwordSafe 'HKCU\Control Panel\Desktop' 'ForegroundLockTimeout' 0 }
                '07' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Desktop' 'MenuShowDelay' '0'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Desktop' 'WaitToKillAppTimeout' '2000'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Desktop' 'HungAppTimeout' '2000'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Desktop' 'AutoEndTasks' '1'
                }
                '08' {
                    foreach ($nt in @(Get-EnthusiastActiveNicInterfaceTargets)) {
                        Set-ProTweakRegDwordSafe $nt.WinPath 'TcpAckFrequency' 1
                        Set-ProTweakRegDwordSafe $nt.WinPath 'TCPNoDelay' 1
                    }
                }
                '09' {
                    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                        Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would disable RSC on active physical NIC(s)'
                    } elseif (Get-Command Disable-NetAdapterRsc -ErrorAction SilentlyContinue) {
                        foreach ($nic in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                            Disable-NetAdapterRsc -Name $nic.Name -Confirm:$false -ErrorAction SilentlyContinue
                            Write-EnthusiastLog -Level 'APPLY' -Message "Disabled RSC on physical adapter $($nic.Name)"
                        }
                    }
                }
                '10' {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasIntMod })) {
                        Set-ProTweakRegStringSafe $nc.WinPath '*InterruptModeration' '0'
                    }
                }
                '11' {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasFlowControl })) {
                        Set-ProTweakRegStringSafe $nc.WinPath '*FlowControl' '0'
                    }
                }
                '12' {
                    Invoke-ProTweakExternalToolSafe 'netsh.exe' @('int', 'tcp', 'set', 'global', 'autotuninglevel=normal', 'timestamps=disabled', 'ecncapability=disabled') 'APPLY' 'Default' 'Timestamps=Off, ECN=Off'
                    Set-ProTweakRegDwordSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Enth12TcpTuning' 1
                }
                '13' {
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxUserPort' 65534
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpTimedWaitDelay' 30
                }
                '14' {
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastSendDatagramThreshold' 1500
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastCopyReceiveThreshold' 1500
                }
                '15' { Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched' 'NonBestEffortLimit' 0 }
                '16' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disable8dot3', '1') 'APPLY' 'System' 'disable8dot3=1' }
                '17' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'memoryusage', '2') 'APPLY' '1 (Default)' '2 (Increased NTFS Pool)' }
                '18' {
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' 'EnablePrefetcher' 0
                    $svc = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
                    if ($svc) {
                        if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                            Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would stop SysMain and set StartupType Disabled'
                        } else {
                            if ($svc.Status -ne 'Stopped') { Stop-Service -Name 'SysMain' -Force -ErrorAction SilentlyContinue }
                            Set-Service -Name 'SysMain' -StartupType Disabled -ErrorAction SilentlyContinue
                            Write-EnthusiastLog -Level 'APPLY' -Message 'SysMain service stopped and set to Disabled'
                        }
                    }
                }
                '19' { Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0 }
                '20' { Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10 }
                '21' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('-attributes', $c.SubgroupDisk, $c.GuidAhciLpm, '-ATTRIB_HIDE') 'INFO' 'Hidden' 'Visible' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupDisk, $c.GuidAhciLpm, '0') 'APPLY' 'HIPM' '0 (Active AC)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'APPLY' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '22' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disablecompression', '1') 'APPLY' '0' 'disablecompression=1' }
                '23' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseSpeed' '0'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseThreshold1' '0'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseThreshold2' '0'
                    Set-ProTweakRegBinarySafe 'HKCU\Control Panel\Mouse' 'SmoothMouseXCurve' $c.LinearMouseX
                    Set-ProTweakRegBinarySafe 'HKCU\Control Panel\Mouse' 'SmoothMouseYCurve' $c.LinearMouseY
                }
                '24' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Keyboard' 'KeyboardDelay' '0'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Keyboard' 'KeyboardSpeed' '31'
                }
                '25' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('-attributes', $c.SubgroupUsb, $c.GuidUsbSuspend, '-ATTRIB_HIDE') 'INFO' 'Hidden' 'Visible' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupUsb, $c.GuidUsbSuspend, '0') 'APPLY' 'Enabled' '0 (Disabled AC)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'APPLY' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '26' {
                    $zero = [byte[]]@(0x00,0x00,0x00,0x00)
                    foreach ($ap in @(Get-EnthusiastAudioPowerPaths)) {
                        Set-ProTweakRegBinarySafe $ap 'ConservationIdleTime' $zero
                        Set-ProTweakRegBinarySafe $ap 'PerformanceIdleTime' $zero
                        Set-ProTweakRegBinarySafe $ap 'IdlePowerState' $zero
                    }
                }
                '27' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags' '58'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags' '122'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\MouseKeys' 'Flags' '58'
                }
                '28' {
                    Set-ProTweakRegDwordSafe 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 0
                    Set-ProTweakRegDwordSafe 'HKCU\Software\Microsoft\Windows\DWM' 'AlwaysHibernateThumbnails' 0
                }
                '29' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('-attributes', $c.SubgroupPci, $c.GuidPcieAspm, '-ATTRIB_HIDE') 'INFO' 'Hidden' 'Visible' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupPci, $c.GuidPcieAspm, '0') 'APPLY' 'Moderate' '0 (Off AC)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'APPLY' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '30' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio'
                    Set-ProTweakRegDwordSafe $p 'GPU Priority' 8
                    Set-ProTweakRegDwordSafe $p 'Priority' 6
                    Set-ProTweakRegStringSafe $p 'Scheduling Category' 'High'
                    Set-ProTweakRegStringSafe $p 'SFIO Priority' 'High'
                }
                '31' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Pro Audio'
                    Set-ProTweakRegDwordSafe $p 'GPU Priority' 8
                    Set-ProTweakRegDwordSafe $p 'Priority' 8
                    Set-ProTweakRegStringSafe $p 'Scheduling Category' 'High'
                    Set-ProTweakRegStringSafe $p 'SFIO Priority' 'High'
                }
                '32' {
                    $p = 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences'
                    $cur = [string](Get-ProTweakRegValueData $p 'DirectXUserGlobalSettings')
                    $tokens = New-Object System.Collections.Generic.List[string]
                    foreach ($part in ($cur -split ';')) {
                        $t = $part.Trim()
                        if (-not [string]::IsNullOrWhiteSpace($t) -and -not $t.StartsWith('SwapEffectUpgradeEnable=') -and -not $t.StartsWith('VRROptimizeEnable=')) {
                            [void]$tokens.Add($t)
                        }
                    }
                    [void]$tokens.Add('VRROptimizeEnable=1')
                    [void]$tokens.Add('SwapEffectUpgradeEnable=1')
                    Set-ProTweakRegStringSafe $p 'DirectXUserGlobalSettings' (($tokens -join ';') + ';')
                }
            }
        } catch {
            $errorCount++
            Write-EnthusiastLog -Level 'ERROR' -Message "Failed Enthusiast #$id : $($_.Exception.Message)"
        }
    }

    $effectiveTcpApplied = ($CurrentTcpTuningUserApplied -or (@($EligibleIds) -contains '12'))
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('Enthusiast')
    }
    return [PSCustomObject]@{
        ErrorCount           = $errorCount
        TcpTuningUserApplied = $effectiveTcpApplied
        StateData            = (Get-EnthusiastAllStatesData -ForceRefresh -TcpTuningUserApplied:$effectiveTcpApplied)
    }
}

function Invoke-EnthusiastRevertWorker {
    param([string[]]$Ids, [bool]$CurrentTcpTuningUserApplied = $false)
    $c = Get-EnthusiastConstants
    $scheme = Get-ProTweakActivePowerSchemeGuid
    $errorCount = 0

    foreach ($id in @($Ids)) {
        try {
            Step-WinXJob -Status "Reverting Enthusiast #$id to default..." -State 'Indeterminate'
            switch ($id) {
                '01' { Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/deletevalue', '{current}', 'disabledynamictick') 'REVERT' 'disabledynamictick=yes' 'Removed' }
                '02' { Invoke-ProTweakExternalToolSafe 'bcdedit.exe' @('/deletevalue', '{current}', 'tscsyncpolicy') 'REVERT' 'tscsyncpolicy=enhanced' 'Removed' }
                '03' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\csrss.exe\PerfOptions'
                    $psP = ConvertTo-ProTweakPsRegPath $p
                    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                        Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would remove csrss.exe\PerfOptions'
                    } else {
                        if (Test-Path -LiteralPath $psP) { Remove-Item -LiteralPath $psP -Recurse -Force -ErrorAction Stop }
                        Write-EnthusiastLog -Level 'REVERT' -Message 'Removed csrss.exe\PerfOptions'
                    }
                }
                '04' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\dwm.exe\PerfOptions'
                    $psP = ConvertTo-ProTweakPsRegPath $p
                    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                        Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would remove dwm.exe\PerfOptions'
                    } else {
                        if (Test-Path -LiteralPath $psP) { Remove-Item -LiteralPath $psP -Recurse -Force -ErrorAction Stop }
                        Write-EnthusiastLog -Level 'REVERT' -Message 'Removed dwm.exe\PerfOptions'
                    }
                }
                '05' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupProcessor, $c.GuidPerfBoostMode, '1') 'REVERT' 'Aggressive' '1 (Enabled)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'REVERT' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '06' { Set-ProTweakRegDwordSafe 'HKCU\Control Panel\Desktop' 'ForegroundLockTimeout' 200000 }
                '07' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Desktop' 'MenuShowDelay' '400'
                    Remove-ProTweakRegValueSafe 'HKCU\Control Panel\Desktop' 'WaitToKillAppTimeout'
                    Remove-ProTweakRegValueSafe 'HKCU\Control Panel\Desktop' 'HungAppTimeout'
                    Remove-ProTweakRegValueSafe 'HKCU\Control Panel\Desktop' 'AutoEndTasks'
                }
                '08' {
                    foreach ($nt in @(Get-EnthusiastActiveNicInterfaceTargets)) {
                        Remove-ProTweakRegValueSafe $nt.WinPath 'TcpAckFrequency'
                        Remove-ProTweakRegValueSafe $nt.WinPath 'TCPNoDelay'
                    }
                }
                '09' {
                    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                        Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would re-enable RSC on physical adapters'
                    } elseif (Get-Command Enable-NetAdapterRsc -ErrorAction SilentlyContinue) {
                        foreach ($nic in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
                            Enable-NetAdapterRsc -Name $nic.Name -Confirm:$false -ErrorAction SilentlyContinue
                            Write-EnthusiastLog -Level 'REVERT' -Message "Re-enabled RSC on physical adapter $($nic.Name)"
                        }
                    }
                }
                '10' {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasIntMod })) {
                        Set-ProTweakRegStringSafe $nc.WinPath '*InterruptModeration' '1'
                    }
                }
                '11' {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasFlowControl })) {
                        Set-ProTweakRegStringSafe $nc.WinPath '*FlowControl' '3'
                    }
                }
                '12' {
                    Invoke-ProTweakExternalToolSafe 'netsh.exe' @('int', 'tcp', 'set', 'global', 'autotuninglevel=normal', 'timestamps=default', 'ecncapability=default') 'REVERT' 'Disabled' 'Windows Defaults'
                    Remove-ProTweakRegValueSafe 'HKCU\Software\WinXUtility\AppliedFlags' 'Enth12TcpTuning'
                }
                '13' {
                    Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'MaxUserPort'
                    Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' 'TcpTimedWaitDelay'
                }
                '14' {
                    Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastSendDatagramThreshold'
                    Remove-ProTweakRegValueSafe 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastCopyReceiveThreshold'
                }
                '15' { Remove-ProTweakRegValueSafe 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched' 'NonBestEffortLimit' }
                '16' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disable8dot3', '2') 'REVERT' '1' '2 (Per-Volume Default)' }
                '17' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'memoryusage', '1') 'REVERT' '2' '1 (Windows Default)' }
                '18' {
                    Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' 'EnablePrefetcher' 3
                    $svc = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
                    if ($svc) {
                        if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
                            Write-EnthusiastLog -Level 'INFO' -Message '[DRY-RUN] Simulation: would restore SysMain to Automatic & Running'
                        } else {
                            Set-Service -Name 'SysMain' -StartupType Automatic -ErrorAction SilentlyContinue
                            Start-Service -Name 'SysMain' -ErrorAction SilentlyContinue
                            Write-EnthusiastLog -Level 'REVERT' -Message 'SysMain restored to Automatic & Running'
                        }
                    }
                }
                '19' { Set-ProTweakRegDwordSafe 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 1 }
                '20' { Set-ProTweakRegDwordSafe 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 20 }
                '21' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupDisk, $c.GuidAhciLpm, '1') 'REVERT' 'Active' '1 (HIPM)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'REVERT' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '22' { Invoke-ProTweakExternalToolSafe 'fsutil.exe' @('behavior', 'set', 'disablecompression', '0') 'REVERT' '1' '0 (Default)' }
                '23' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseSpeed' '1'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseThreshold1' '6'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Mouse' 'MouseThreshold2' '10'
                    Set-ProTweakRegBinarySafe 'HKCU\Control Panel\Mouse' 'SmoothMouseXCurve' $c.DefaultMouseX
                    Set-ProTweakRegBinarySafe 'HKCU\Control Panel\Mouse' 'SmoothMouseYCurve' $c.DefaultMouseY
                }
                '24' { Set-ProTweakRegStringSafe 'HKCU\Control Panel\Keyboard' 'KeyboardDelay' '1' }
                '25' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupUsb, $c.GuidUsbSuspend, '1') 'REVERT' 'Disabled' '1 (Enabled AC)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'REVERT' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '26' {
                    $def30 = [byte[]]@(0x1E,0x00,0x00,0x00)
                    $defState = [byte[]]@(0x03,0x00,0x00,0x00)
                    foreach ($ap in @(Get-EnthusiastAudioPowerPaths)) {
                        Set-ProTweakRegBinarySafe $ap 'ConservationIdleTime' $def30
                        Set-ProTweakRegBinarySafe $ap 'PerformanceIdleTime' $def30
                        Set-ProTweakRegBinarySafe $ap 'IdlePowerState' $defState
                    }
                }
                '27' {
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\ToggleKeys' 'Flags' '62'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\Keyboard Response' 'Flags' '126'
                    Set-ProTweakRegStringSafe 'HKCU\Control Panel\Accessibility\MouseKeys' 'Flags' '62'
                }
                '28' {
                    Set-ProTweakRegDwordSafe 'HKCU\Software\Microsoft\Windows\DWM' 'EnableAeroPeek' 1
                    Remove-ProTweakRegValueSafe 'HKCU\Software\Microsoft\Windows\DWM' 'AlwaysHibernateThumbnails'
                }
                '29' {
                    if ($scheme) {
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setacvalueindex', $scheme, $c.SubgroupPci, $c.GuidPcieAspm, '1') 'REVERT' 'Off' '1 (Moderate Savings)' -WarnOnError
                        Invoke-ProTweakExternalToolSafe 'powercfg.exe' @('/setactive', $scheme) 'REVERT' 'Reapply' 'Activated' -WarnOnError
                    }
                }
                '30' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio'
                    Set-ProTweakRegDwordSafe $p 'Priority' 2
                    Set-ProTweakRegStringSafe $p 'Scheduling Category' 'Medium'
                    Set-ProTweakRegStringSafe $p 'SFIO Priority' 'Normal'
                }
                '31' {
                    $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Pro Audio'
                    Set-ProTweakRegDwordSafe $p 'Priority' 1
                    Set-ProTweakRegStringSafe $p 'Scheduling Category' 'Medium'
                    Set-ProTweakRegStringSafe $p 'SFIO Priority' 'Normal'
                }
                '32' {
                    $p = 'HKCU\Software\Microsoft\DirectX\UserGpuPreferences'
                    $cur = [string](Get-ProTweakRegValueData $p 'DirectXUserGlobalSettings')
                    $tokens = New-Object System.Collections.Generic.List[string]
                    foreach ($part in ($cur -split ';')) {
                        $t = $part.Trim()
                        if (-not [string]::IsNullOrWhiteSpace($t) -and -not $t.StartsWith('SwapEffectUpgradeEnable=') -and -not $t.StartsWith('VRROptimizeEnable=')) {
                            [void]$tokens.Add($t)
                        }
                    }
                    if ($tokens.Count -eq 0) {
                        Remove-ProTweakRegValueSafe $p 'DirectXUserGlobalSettings'
                    } else {
                        Set-ProTweakRegStringSafe $p 'DirectXUserGlobalSettings' (($tokens -join ';') + ';')
                    }
                }
            }
        } catch {
            $errorCount++
            Write-EnthusiastLog -Level 'ERROR' -Message "Failed reverting Enthusiast #$id : $($_.Exception.Message)"
        }
    }

    $effectiveTcpApplied = ($CurrentTcpTuningUserApplied -and (-not (@($Ids) -contains '12')))
    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache -Scopes @('Enthusiast')
    }
    return [PSCustomObject]@{
        ErrorCount           = $errorCount
        TcpTuningUserApplied = $effectiveTcpApplied
        StateData            = (Get-EnthusiastAllStatesData -ForceRefresh -TcpTuningUserApplied:$effectiveTcpApplied)
    }
}

function Set-EnthusiastUiBusyState {
    param([bool]$IsBusy, [string]$StatusText = '')
    if ($null -eq $sync.Enthusiast) { return }
    $sync.Enthusiast.IsBusy = $IsBusy
    foreach ($btnName in @(
        'EnthBtnPresetAuto',
        'EnthBtnPresetSafe',
        'EnthBtnPresetGaming',
        'EnthBtnPresetAudio',
        'EnthBtnPresetNetwork',
        'EnthBtnPresetStorage',
        'EnthBtnClearAll',
        'EnthBtnOpenRestoreTab',
        'EnthBtnRefreshState',
        'EnthBtnSelectVisible',
        'EnthBtnDeselectAll'
    )) {
        if ($null -ne $sync[$btnName]) { $sync[$btnName].IsEnabled = (-not $IsBusy) }
    }
    Update-EnthusiastSelectedCount
    if (-not [string]::IsNullOrWhiteSpace($StatusText) -and $null -ne $sync.EnthTxtPresetSummary) {
        $sync.EnthTxtPresetSummary.Text = $StatusText
    }
}

function Update-EnthusiastSelectedCount {
    $en = $sync.Enthusiast
    if ($null -eq $en) { return }
    $total = $en.Metadata.Count
    $selected = 0
    foreach ($id in $en.Metadata.Keys) {
        $isActive = ($en.States.Contains($id) -and $en.States[$id])
        $isSupported = if ($en.Supported -and $en.Supported.ContainsKey($id)) { [bool]$en.Supported[$id] } else { $true }
        $chk = $sync["EnthChkTweak$id"]
        if (-not $isActive -and $isSupported -and $null -ne $chk -and [bool]$chk.IsChecked) { $selected++ }
    }
    if ($null -ne $sync.EnthTxtSelectedCount) {
        $sync.EnthTxtSelectedCount.Text = "$selected/$total options selected"
    }
    if ($null -ne $sync.EnthTxtSummaryCount) {
        $sync.EnthTxtSummaryCount.Text = if ($selected -eq 1) { "1 option selected" } else { "$selected options selected" }
    }
    if ($null -ne $sync.EnthBtnApplySelected) {
        $sync.EnthBtnApplySelected.IsEnabled = ($selected -gt 0) -and (-not [bool]$en.IsBusy)
    }
}

function Update-EnthusiastRowToolTips {
    param([string]$FilterId = '')
    $en = $sync.Enthusiast
    if ($null -eq $en) { return }
    $ids = if ([string]::IsNullOrWhiteSpace($FilterId)) { $en.Metadata.Keys } else { @($FilterId) }
    foreach ($id in $ids) {
        $meta = $en.Metadata[$id]
        $row  = $sync["EnthRow$id"]
        $chk  = $sync["EnthChkTweak$id"]
        $titleTb = $null
        if ($null -ne $row -and $row.Child -is [System.Windows.Controls.DockPanel]) {
            foreach ($child in $row.Child.Children) {
                if ($child -is [System.Windows.Controls.WrapPanel] -and $child.Children.Count -gt 0) {
                    $titleTb = $child.Children[0]
                    break
                }
            }
        }
        $isActive = ($en.States.Contains($id) -and $en.States[$id])
        $isSupported = if ($en.Supported -and $en.Supported.ContainsKey($id)) { [bool]$en.Supported[$id] } else { $true }
        $unsupLabel = if ($en.SupportLabels -and $en.SupportLabels.ContainsKey($id) -and -not [string]::IsNullOrWhiteSpace([string]$en.SupportLabels[$id])) { [string]$en.SupportLabels[$id] } else { '[UNSUPPORTED]' }
        $unsupReason = if ($en.SupportReasons -and $en.SupportReasons.ContainsKey($id)) { [string]$en.SupportReasons[$id] } else { '' }
        $stateTxt = if ($isActive) {
            '[ACTIVE - Revert via Restore Hub]'
        } elseif (-not $isSupported) {
            if ([string]::IsNullOrWhiteSpace($unsupReason)) { "$unsupLabel - Not supported or hardware not present on this PC" }
            else { "$unsupLabel - $unsupReason" }
        } else {
            '[DEFAULT - Safe & Reversible]'
        }
        $tip = "$($id). $($meta.Title)`nStatus: $stateTxt`nTarget: $($meta.Target)`n$($meta.Restore)"
        if (Get-Command Get-WinXEntryEnvironmentNote -ErrorAction SilentlyContinue) {
            try {
                $envNote = Get-WinXEntryEnvironmentNote -Metadata $meta
                if (-not [string]::IsNullOrWhiteSpace($envNote)) {
                    $tip += "`n[Pre-flight] $envNote"
                }
            } catch { }
        }
        if ($id -in @('04', '28', '29', '32') -and (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue)) {
            try {
                $ep = Get-WinXEnvironmentProfile
                if ($ep -and $ep.PSObject.Properties['GpuTopology']) {
                    if ($ep.IsHybridOptimus) {
                        if ($id -eq '29') {
                            $tip += "`n[GPU Topology] Hybrid (Optimus) laptop: disabling PCIe ASPM may keep dGPU awake (skipped in Auto Scan)."
                        } else {
                            $tip += "`n[GPU Topology] Hybrid (Optimus) display routing via iGPU ($($ep.GpuName))."
                        }
                    } elseif ($ep.IsMuxSwitch) {
                        if ($id -eq '29') {
                            $tip += "`n[GPU Topology] MUX Switch (dGPU Direct) laptop: safe on AC power for lowest PCIe link latency."
                        } else {
                            $tip += "`n[GPU Topology] MUX Switch (dGPU Direct) panel routed to $($ep.GpuName)."
                        }
                    }
                }
            } catch { }
        }
        if ($null -ne $titleTb) { $titleTb.ToolTip = $tip }
        if ($null -ne $row) { $row.ToolTip = $null }
        if ($null -ne $chk) { $chk.ToolTip = $null }
    }
}

function Apply-EnthusiastStatesToUi {
    param([Parameter(Mandatory = $true)]$StateData)
    $en = $sync.Enthusiast
    if ($null -eq $en) { return }

    if ($null -ne $StateData.Telemetry -and $null -ne $sync.EnthTxtHeaderSubtitle) {
        $t = $StateData.Telemetry
        $gpuHeaderSegment = if ($t.PSObject.Properties['GpuSpec'] -and -not [string]::IsNullOrWhiteSpace([string]$t.GpuSpec)) { " | GPU: $($t.GpuSpec)" } else { '' }
        $sync.EnthTxtHeaderSubtitle.Text = "SPECS [$($t.FormFactor) | Build $($t.OsBuild)] | CPU: $($t.CpuSpec)$gpuHeaderSegment | RAM: $($t.RamSpec) | Power: $($t.PowerPlan) | DynTick: $($t.DynamicTick) | TSC: $($t.TscSync) | $($t.TrimStatus) | NICs: $($t.ActiveNics)"
    }

    $hasSuppMap = ($null -ne $StateData.PSObject.Properties['Supported'] -and $null -ne $StateData.Supported)
    $hasSuppLbl = ($null -ne $StateData.PSObject.Properties['SupportLabels'] -and $null -ne $StateData.SupportLabels)
    $hasSuppRsn = ($null -ne $StateData.PSObject.Properties['SupportReasons'] -and $null -ne $StateData.SupportReasons)
    foreach ($id in $en.Metadata.Keys) {
        $isActive = [bool]$StateData.States[$id]
        $isSupported = if ($hasSuppMap -and $StateData.Supported.ContainsKey($id)) { [bool]$StateData.Supported[$id] } else { $true }
        $unsupLabel = if ($hasSuppLbl -and $StateData.SupportLabels.ContainsKey($id) -and -not [string]::IsNullOrWhiteSpace([string]$StateData.SupportLabels[$id])) { [string]$StateData.SupportLabels[$id] } else { '[UNSUPPORTED]' }
        $unsupReason = if ($hasSuppRsn -and $StateData.SupportReasons.ContainsKey($id)) { [string]$StateData.SupportReasons[$id] } else { '' }
        $en.States[$id] = $isActive
        $en.Supported[$id] = $isSupported
        $en.SupportLabels[$id] = $unsupLabel
        $en.SupportReasons[$id] = $unsupReason

        $badge = $sync["EnthBadge$id"]
        if ($null -ne $badge) {
            if ($isActive) {
                $badge.Text = if ($StateData.Labels.ContainsKey($id)) { [string]$StateData.Labels[$id] } else { '[ACTIVE]' }
                $badge.FontWeight = 'Bold'
                $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'MainForegroundColor')
            } elseif (-not $isSupported) {
                $badge.Text = $unsupLabel
                $badge.FontWeight = 'SemiBold'
                $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
            } else {
                $badge.Text = '[DEFAULT]'
                $badge.FontWeight = 'Normal'
                $badge.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'LinkForegroundColor')
            }
        }
        $chk = $sync["EnthChkTweak$id"]
        if ($null -ne $chk) {
            $prev = $en.SuppressSync; $en.SuppressSync = $true
            try {
                if ($isActive -or (-not $isSupported)) { $chk.IsChecked = $false; $chk.IsEnabled = $false }
                else { $chk.IsEnabled = $true }
            } finally { $en.SuppressSync = $prev }
        }
        $row = $sync["EnthRow$id"]
        if ($null -ne $row) {
            $row.Opacity = if ($isActive) { 0.62 } elseif (-not $isSupported) { 0.48 } else { 1.0 }
        }
        Update-EnthusiastRowToolTips -FilterId $id
    }
    Update-EnthusiastSelectedCount
}

function Set-EnthusiastCategoryFilter {
    param([ValidateSet('All', 'KERNEL', 'NET', 'STORAGE', 'INPUT', 'GPU')][string]$Category)
    $sync.Enthusiast.ActiveCategory = $Category
    $catMap = @{ 'All'='EnthBtnCatAll'; 'KERNEL'='EnthBtnCatKernel'; 'NET'='EnthBtnCatNet'; 'STORAGE'='EnthBtnCatStorage'; 'INPUT'='EnthBtnCatInput'; 'GPU'='EnthBtnCatGpu' }
    foreach ($k in $catMap.Keys) {
        $btn = $sync[$catMap[$k]]
        if ($null -eq $btn) { continue }
        if ($k -eq $Category) {
            $btn.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'ButtonTweaksBackgroundColor')
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ButtonTweaksForegroundColor')
        } else {
            $btn.Background = [System.Windows.Media.Brushes]::Transparent
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'LinkForegroundColor')
        }
    }
    Update-EnthusiastRowFilter
}

function Update-EnthusiastRowFilter {
    $en = $sync.Enthusiast
    $rawQuery = if ($sync.EnthTxtSearch) { $sync.EnthTxtSearch.Text } else { '' }
    $query = if ($null -eq $rawQuery) { '' } else { $rawQuery.Trim().ToLowerInvariant() }
    if ($null -ne $sync.EnthTxtSearchWatermark) {
        $sync.EnthTxtSearchWatermark.Visibility = if ([string]::IsNullOrEmpty($rawQuery)) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
    }
    foreach ($id in $en.Metadata.Keys) {
        $meta = $en.Metadata[$id]
        $row = $sync["EnthRow$id"]
        if ($null -eq $row) { continue }
        $catMatch = ($en.ActiveCategory -eq 'All') -or ($meta.Cat -eq $en.ActiveCategory)
        $txtMatch = [string]::IsNullOrEmpty($query) -or ($meta.Title.ToLowerInvariant().Contains($query)) -or ($meta.Target.ToLowerInvariant().Contains($query)) -or ($meta.Search.ToLowerInvariant().Contains($query))
        $row.Visibility = if ($catMatch -and $txtMatch) { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
    }
    Update-EnthusiastSelectedCount
}

function Update-EnthusiastPresetButtonsStyle {
    $en = $sync.Enthusiast
    if ($null -eq $en) { return }
    $activeId = [string]$en.ActivePresetId
    foreach ($btnName in @('EnthBtnPresetAuto', 'EnthBtnPresetSafe', 'EnthBtnPresetGaming', 'EnthBtnPresetAudio', 'EnthBtnPresetNetwork', 'EnthBtnPresetStorage')) {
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

function Apply-EnthusiastPresetNumbers {
    param([int[]]$Numbers, [string]$PresetName, [string]$PresetButtonId = '')
    $en = $sync.Enthusiast
    $en.ActivePresetId = $PresetButtonId
    Update-EnthusiastPresetButtonsStyle
    $queued = 0; $skipped = 0; $skippedUnsup = 0
    $en.SuppressSync = $true
    try {
        foreach ($id in $en.Metadata.Keys) {
            if ($null -ne $sync["EnthChkTweak$id"]) { $sync["EnthChkTweak$id"].IsChecked = $false }
        }
        foreach ($n in $Numbers) {
            $pad = '{0:D2}' -f $n
            if ($en.States.Contains($pad) -and $en.States[$pad]) { $skipped++; continue }
            $isSupported = if ($en.Supported -and $en.Supported.ContainsKey($pad)) { [bool]$en.Supported[$pad] } else { $true }
            if (-not $isSupported) { $skippedUnsup++; continue }
            $chk = $sync["EnthChkTweak$pad"]
            if ($null -ne $chk) { $chk.IsChecked = $true; $queued++ }
        }
    } finally { $en.SuppressSync = $false }
    Update-EnthusiastSelectedCount
    $skipParts = New-Object System.Collections.ArrayList
    if ($skipped -gt 0) { [void]$skipParts.Add("skipped $skipped already-[ACTIVE]") }
    if ($skippedUnsup -gt 0) { [void]$skipParts.Add("skipped $skippedUnsup unsupported") }
    $skipNote = if ($skipParts.Count -gt 0) { " ($($skipParts -join ', '))" } else { '' }
    $sync.EnthTxtPresetSummary.Text = "Preset: $PresetName ($queued queued$skipNote)."
    Write-EnthusiastLog -Level 'INFO' -Message "Selected Enthusiast preset '$PresetName' ($queued queued$skipNote)."
}

function Invoke-EnthusiastRescan {
    param([switch]$ForceRefresh)
    $en = $sync.Enthusiast
    if ($null -eq $en) { return }
    Set-EnthusiastUiBusyState -IsBusy $true -StatusText 'Auditing 32 Enthusiast kernel, network, storage, input & GPU states...'
    Start-WinXJob -Name 'Enthusiast: System Audit' -Description 'Scanning 32 Enthusiast system states' -QueueIfBusy -Parameters @{
        ForceRefresh         = [bool]$ForceRefresh
        TcpTuningUserApplied = [bool]$en.TcpTuningUserApplied
    } -ScriptBlock {
        param($ForceRefresh, $TcpTuningUserApplied)
        $st = $null
        $errMsg = $null
        try {
            if ($ForceRefresh -and (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue)) {
                Clear-WinXStateCache -Scopes @('Enthusiast', 'EnthusiastHardwarePreset')
            }
            Step-WinXJob -Status 'Scanning BCD, TCP/IP, NTFS, USB/Audio & MMCSS states...' -State 'Indeterminate'
            $st = Get-EnthusiastAllStatesData -ForceRefresh:$ForceRefresh -TcpTuningUserApplied:$TcpTuningUserApplied
            if ($ForceRefresh) {
                $null = Get-EnthusiastHardwareScanPresetData -ForceRefresh
            }
        } catch {
            $errMsg = $_.Exception.Message
        } finally {
            Invoke-WPFUIThread -Parameters @{ StateData = $st; ErrMsg = $errMsg } -ScriptBlock {
                param($StateData, $ErrMsg)
                if ($sync.InitializedTabs['Enthusiast']) {
                    if ($StateData) {
                        Apply-EnthusiastStatesToUi -StateData $StateData
                        if ($null -ne $sync.Enthusiast.PendingImportProfile) {
                            $pendingEnth = $sync.Enthusiast.PendingImportProfile
                            $sync.Enthusiast.PendingImportProfile = $null
                            Apply-EnthusiastPresetNumbers -Numbers @($pendingEnth.Nums) -PresetName ([string]$pendingEnth.PresetLabel)
                        }
                        Set-EnthusiastUiBusyState -IsBusy $false -StatusText 'All 32 Enthusiast states synced. All options are safe & reversible via Restore Hub.'
                    } else {
                        Write-EnthusiastLog -Level 'ERROR' -Message "Enthusiast audit failed: $ErrMsg"
                        Set-EnthusiastUiBusyState -IsBusy $false -StatusText "Audit failed: $ErrMsg"
                    }
                }
            }
        }
    }
}

function Invoke-EnthusiastApplySelected {
    $en = $sync.Enthusiast
    if ($null -eq $en -or $en.IsBusy) { return }
    $eligible = New-Object System.Collections.Generic.List[string]
    $skippedUnsup = New-Object System.Collections.Generic.List[string]
    foreach ($id in $en.Metadata.Keys) {
        $chk = $sync["EnthChkTweak$id"]
        $isSupported = if ($en.Supported -and $en.Supported.ContainsKey($id)) { [bool]$en.Supported[$id] } else { $true }
        if ($chk -and [bool]$chk.IsChecked) {
            if ($en.States.Contains($id) -and $en.States[$id]) { continue }
            elseif (-not $isSupported) { [void]$skippedUnsup.Add($id) }
            else { [void]$eligible.Add($id) }
        }
    }
    if ($skippedUnsup.Count -gt 0) {
        Write-EnthusiastLog -Level 'WARN' -Message "Skipped unsupported Enthusiast option(s): $($skippedUnsup -join ', ')."
    }
    if ($eligible.Count -eq 0) {
        Write-EnthusiastLog -Level 'WARN' -Message 'No [DEFAULT] Enthusiast options checked to apply.'
        return
    }

    $hasRestore = ($null -ne $sync.Restore)
    $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
    $lscUser  = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }

    Set-EnthusiastUiBusyState -IsBusy $true -StatusText "Applying $($eligible.Count) Enthusiast tweak(s) in background..."
    Start-WinXJob -Name "Enthusiast: Apply ($($eligible.Count))" -Description 'Applying selected Enthusiast optimizations' -QueueIfBusy -Parameters @{
        EligibleIds                 = @($eligible)
        CurrentTcpTuningUserApplied = [bool]$en.TcpTuningUserApplied
        RefreshRestore              = $hasRestore
        HagsUserApplied             = $hagsUser
        LargeSystemCacheUserApplied = $lscUser
    } -ScriptBlock {
        param($EligibleIds, $CurrentTcpTuningUserApplied, $RefreshRestore, $HagsUserApplied, $LargeSystemCacheUserApplied)
        $res = $null
        $restorePayload = $null
        $errMsg = $null
        try {
            $res = Invoke-EnthusiastApplyWorker -EligibleIds $EligibleIds -CurrentTcpTuningUserApplied $CurrentTcpTuningUserApplied
            if ($RefreshRestore -and $res -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
                $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:([bool]$res.TcpTuningUserApplied) -ForceRefresh
            }
        } catch {
            $errMsg = $_.Exception.Message
        } finally {
            Invoke-WPFUIThread -Parameters @{ Result = $res; RestorePayload = $restorePayload; ErrMsg = $errMsg } -ScriptBlock {
                param($Result, $RestorePayload, $ErrMsg)
                if ($sync.InitializedTabs['Enthusiast']) {
                    if ($Result) {
                        $sync.Enthusiast.TcpTuningUserApplied = [bool]$Result.TcpTuningUserApplied
                        Apply-EnthusiastStatesToUi -StateData $Result.StateData
                        $msg = if ($Result.ErrorCount -gt 0) {
                            "Finished with $($Result.ErrorCount) warning/error(s). Check WinXutility/logs/WinX-Utility.log."
                        } else {
                            'Selected Enthusiast tweaks applied safely. Use Restore Hub to revert anytime.'
                        }
                    } else {
                        $msg = "Enthusiast apply failed: $ErrMsg"
                        Write-EnthusiastLog -Level 'ERROR' -Message $msg
                    }
                    Set-EnthusiastUiBusyState -IsBusy $false -StatusText $msg
                }
                if ($RestorePayload -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                    Apply-RestoreScanToUi -Payload $RestorePayload
                }
            }
        }
    }
}

function Export-EnthusiastProfile {
    $en = $sync.Enthusiast
    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Filter = 'JSON Files (*.json)|*.json'
    $dlg.Title = 'Export WinX Enthusiast Profile'
    $dlg.FileName = 'winx-enthusiast-profile.json'
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true) { return }
    try {
        $liveState = Get-EnthusiastAllStatesData -ForceRefresh -TcpTuningUserApplied:([bool]$en.TcpTuningUserApplied)
        $selectedIds = [System.Collections.Generic.List[string]]::new()
        $liveCount = 0
        $queuedCount = 0
        foreach ($id in $en.Metadata.Keys) {
            $isLive = ($null -ne $liveState -and $liveState.States.Contains($id) -and [bool]$liveState.States[$id])
            $isChecked = ($sync["EnthChkTweak$id"] -and [bool]$sync["EnthChkTweak$id"].IsChecked)
            if ($isLive -or $isChecked) {
                $selectedIds.Add([string]$id)
                if ($isLive) { $liveCount++ } else { $queuedCount++ }
            }
        }
        if ($selectedIds.Count -eq 0) {
            Show-WinXMessage -Message 'No active or selected Enthusiast optimizations were detected on this PC to export.' -Title 'Nothing to Export' -Button 'OK' -Icon 'Warning' | Out-Null
            return
        }
        $payload = [ordered]@{ profile = 'WinX-Enthusiast'; selectedIds = @($selectedIds) }
        $payload | ConvertTo-Json -Depth 3 | Set-Content -Path $dlg.FileName -Encoding UTF8
        $sync.EnthTxtPresetSummary.Text = "Exported Enthusiast profile ($($selectedIds.Count) total: $liveCount active, $queuedCount queued) to $($dlg.FileName)"
        Write-EnthusiastLog -Level 'INFO' -Message "Exported Enthusiast profile ($($selectedIds.Count) total: $liveCount active, $queuedCount queued) to $($dlg.FileName)"
        Show-WinXMessage -Message "Exported $($selectedIds.Count) Enthusiast optimization(s) ($liveCount active on PC, $queuedCount queued).`n`nSaved to: $($dlg.FileName)" -Title 'Enthusiast Profile Exported' -Button 'OK' -Icon 'Information' | Out-Null
    } catch {
        $err = "Export Enthusiast profile failed: $($_.Exception.Message)"
        Write-EnthusiastLog -Level 'ERROR' -Message $err
        Show-WinXMessage -Message $err -Title 'Export Error' -Button 'OK' -Icon 'Error' | Out-Null
    }
}

function Import-EnthusiastProfile {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'JSON Files (*.json)|*.json'
    $dlg.Title = 'Import WinX Enthusiast Profile'
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true) { return }
    try {
        $data = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
        $ids = if ($data.PSObject.Properties['selectedIds']) { @($data.selectedIds | ForEach-Object { [string]$_ }) } else { @() }
        $nums = @($ids | ForEach-Object { $n = 0; if ([int]::TryParse($_, [ref]$n)) { $n } })
        Apply-EnthusiastPresetNumbers -Numbers $nums -PresetName 'Imported Profile'
        Show-WinXMessage -Message "Imported Enthusiast profile ($($nums.Count) entries) from:`n$($dlg.FileName)" -Title 'Enthusiast Profile Imported' -Button 'OK' -Icon 'Information' | Out-Null
    } catch {
        $err = "Import Enthusiast profile failed: $($_.Exception.Message)"
        Write-EnthusiastLog -Level 'ERROR' -Message $err
        Show-WinXMessage -Message $err -Title 'Import Error' -Button 'OK' -Icon 'Error' | Out-Null
    }
}

function Update-EnthusiastTheme {
    if ($null -eq $sync.Enthusiast) { return }
    Set-EnthusiastCategoryFilter -Category $sync.Enthusiast.ActiveCategory
    Update-EnthusiastPresetButtonsStyle
    Update-EnthusiastSelectedCount
}

function Initialize-WinXEnthusiast {
    param([switch]$SkipAutoScan)
    if ($null -ne $sync.Enthusiast -and $sync.Enthusiast.Initialized) { return }

    $sync.Enthusiast = @{
        Initialized          = $true
        IsBusy               = $false
        Metadata             = Get-EnthusiastMetadata
        ActiveCategory       = 'All'
        ActivePresetId       = ''
        TcpTuningUserApplied = $false
        SuppressSync         = $false
        PendingImportProfile = $null
        States               = [ordered]@{}
        Supported            = @{}
        SupportLabels        = @{}
        SupportReasons       = @{}
    }

    $sync.EnthBtnCatAll.Add_Click({ Set-EnthusiastCategoryFilter -Category 'All' })
    $sync.EnthBtnCatKernel.Add_Click({ Set-EnthusiastCategoryFilter -Category 'KERNEL' })
    $sync.EnthBtnCatNet.Add_Click({ Set-EnthusiastCategoryFilter -Category 'NET' })
    $sync.EnthBtnCatStorage.Add_Click({ Set-EnthusiastCategoryFilter -Category 'STORAGE' })
    $sync.EnthBtnCatInput.Add_Click({ Set-EnthusiastCategoryFilter -Category 'INPUT' })
    $sync.EnthBtnCatGpu.Add_Click({ Set-EnthusiastCategoryFilter -Category 'GPU' })
    $sync.EnthTxtSearch.Add_TextChanged({ Update-EnthusiastRowFilter })

    foreach ($id in $sync.Enthusiast.Metadata.Keys) {
        $cb = $sync["EnthChkTweak$id"]
        if ($null -eq $cb) { continue }
        $cb.Add_Checked({
            if (-not $sync.Enthusiast.SuppressSync) {
                $sync.Enthusiast.ActivePresetId = ''
                Update-EnthusiastPresetButtonsStyle
                Update-EnthusiastSelectedCount
            }
        })
        $cb.Add_Unchecked({
            if (-not $sync.Enthusiast.SuppressSync) {
                $sync.Enthusiast.ActivePresetId = ''
                Update-EnthusiastPresetButtonsStyle
                Update-EnthusiastSelectedCount
            }
        })
    }

    $sync.EnthBtnSelectVisible.Add_Click({
        $en = $sync.Enthusiast
        $cnt = 0; $skippedUnsup = 0
        $en.SuppressSync = $true
        try {
            foreach ($id in $en.Metadata.Keys) {
                $row = $sync["EnthRow$id"]
                $chk = $sync["EnthChkTweak$id"]
                $isSupported = if ($en.Supported -and $en.Supported.ContainsKey($id)) { [bool]$en.Supported[$id] } else { $true }
                if ($null -ne $row -and $null -ne $chk -and $row.Visibility -eq [System.Windows.Visibility]::Visible) {
                    if ($en.States.Contains($id) -and $en.States[$id]) { continue }
                    elseif (-not $isSupported) { $chk.IsChecked = $false; $skippedUnsup++ }
                    else { $chk.IsChecked = $true; $cnt++ }
                }
            }
        } finally { $en.SuppressSync = $false }
        $en.ActivePresetId = ''
        Update-EnthusiastPresetButtonsStyle
        Update-EnthusiastSelectedCount
        $unsupSuffix = if ($skippedUnsup -gt 0) { " (skipped $skippedUnsup unsupported)" } else { '' }
        $sync.EnthTxtPresetSummary.Text = "Selected $cnt visible [DEFAULT] option(s)$unsupSuffix."
    })

    $sync.EnthBtnDeselectAll.Add_Click({
        $sync.Enthusiast.ActivePresetId = ''
        Update-EnthusiastPresetButtonsStyle
        $sync.Enthusiast.SuppressSync = $true
        try {
            foreach ($id in $sync.Enthusiast.Metadata.Keys) {
                if ($null -ne $sync["EnthChkTweak$id"]) { $sync["EnthChkTweak$id"].IsChecked = $false }
            }
        } finally { $sync.Enthusiast.SuppressSync = $false }
        Update-EnthusiastSelectedCount
        $sync.EnthTxtPresetSummary.Text = 'Deselected all 32 Enthusiast options.'
    })

    $sync.EnthBtnClearAll.Add_Click({
        $sync.Enthusiast.ActivePresetId = ''
        Update-EnthusiastPresetButtonsStyle
        $sync.Enthusiast.SuppressSync = $true
        try {
            foreach ($id in $sync.Enthusiast.Metadata.Keys) {
                if ($null -ne $sync["EnthChkTweak$id"]) { $sync["EnthChkTweak$id"].IsChecked = $false }
            }
        } finally { $sync.Enthusiast.SuppressSync = $false }
        Update-EnthusiastSelectedCount
        $sync.EnthTxtPresetSummary.Text = 'Cleared Enthusiast selections.'
    })

    if ($sync.EnthBtnPresetAuto) {
        $sync.EnthBtnPresetAuto.Add_Click({
            $en = $sync.Enthusiast
            if ($null -eq $en -or $en.IsBusy) { return }
            $cachedHwPreset = if (Get-Command Get-WinXCachedState -ErrorAction SilentlyContinue) {
                Get-WinXCachedState -Scope 'EnthusiastHardwarePreset' -MaxAgeSeconds 86400
            } else { $null }
            if ($null -ne $cachedHwPreset) {
                Apply-EnthusiastPresetNumbers -Numbers @($cachedHwPreset.Numbers) -PresetName ([string]$cachedHwPreset.Summary) -PresetButtonId 'EnthBtnPresetAuto'
                return
            }
            $en.ActivePresetId = 'EnthBtnPresetAuto'
            Update-EnthusiastPresetButtonsStyle
            Set-EnthusiastUiBusyState -IsBusy $true -StatusText 'Scanning form factor, battery, NVMe/SSD, NIC & Audio hardware...'
            Start-WinXJob -Name 'Enthusiast: Auto Hadware Scan' -Description 'Detecting hardware profile for Enthusiast auto-preset' -QueueIfBusy -ScriptBlock {
                $scanRes = $null
                $errMsg = $null
                try {
                    Step-WinXJob -Status 'Scanning storage, NICs, battery & Windows build...' -State 'Indeterminate'
                    $scanRes = Get-EnthusiastHardwareScanPresetData
                } catch {
                    $errMsg = $_.Exception.Message
                } finally {
                    Invoke-WPFUIThread -Parameters @{ ScanResult = $scanRes; ErrMsg = $errMsg } -ScriptBlock {
                        param($ScanResult, $ErrMsg)
                        if ($sync.InitializedTabs['Enthusiast']) {
                            Set-EnthusiastUiBusyState -IsBusy $false
                            if ($ScanResult) {
                                Apply-EnthusiastPresetNumbers -Numbers @($ScanResult.Numbers) -PresetName ([string]$ScanResult.Summary) -PresetButtonId 'EnthBtnPresetAuto'
                            } else {
                                $sync.Enthusiast.ActivePresetId = ''
                                Update-EnthusiastPresetButtonsStyle
                                Write-EnthusiastLog -Level 'ERROR' -Message "Enthusiast hardware scan preset failed: $ErrMsg"
                                $sync.EnthTxtPresetSummary.Text = "Hardware scan failed: $ErrMsg"
                            }
                        }
                    }
                }
            }
        })
    }
    $sync.EnthBtnPresetSafe.Add_Click({
        Apply-EnthusiastPresetNumbers -Numbers @(3,4,6,7,8,12,13,15,16,20,23,24,25,27,28,30,32) -PresetName 'Safe Essential' -PresetButtonId 'EnthBtnPresetSafe'
    })
    $sync.EnthBtnPresetGaming.Add_Click({
        Apply-EnthusiastPresetNumbers -Numbers @(1,2,3,4,5,6,7,8,9,10,12,13,14,15,16,17,18,19,20,21,22,23,24,25,27,28,29,32) -PresetName 'Competitive Gaming' -PresetButtonId 'EnthBtnPresetGaming'
    })
    $sync.EnthBtnPresetAudio.Add_Click({
        Apply-EnthusiastPresetNumbers -Numbers @(1,3,5,6,18,20,25,26,29,30,31) -PresetName 'Audio / Studio Low-Latency' -PresetButtonId 'EnthBtnPresetAudio'
    })
    $sync.EnthBtnPresetNetwork.Add_Click({
        Apply-EnthusiastPresetNumbers -Numbers @(8,9,10,11,12,13,14,15) -PresetName 'Network & TCP Stack' -PresetButtonId 'EnthBtnPresetNetwork'
    })
    $sync.EnthBtnPresetStorage.Add_Click({
        Apply-EnthusiastPresetNumbers -Numbers @(1,2,3,4,5,16,17,18,19,20,21,22) -PresetName 'Storage & Kernel' -PresetButtonId 'EnthBtnPresetStorage'
    })

    $sync.EnthBtnRefreshState.Add_Click({ Invoke-EnthusiastRescan -ForceRefresh })
    $sync.EnthBtnApplySelected.Add_Click({ Invoke-EnthusiastApplySelected })
    if ($sync.EnthBtnOpenRestoreTab) {
        $sync.EnthBtnOpenRestoreTab.Add_Click({ Invoke-WPFTab "Restore" })
    }

    Set-EnthusiastCategoryFilter -Category 'All'
    Update-EnthusiastRowToolTips
    Update-EnthusiastSelectedCount
    if (-not $SkipAutoScan) {
        Invoke-EnthusiastRescan
    }
}

function Get-EnthusiastPresetIds {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('auto', 'safe', 'gaming', 'audio', 'network', 'storage')]
        [string]$PresetName
    )
    $nums = switch ($PresetName) {
        'auto'    { (Get-EnthusiastHardwareScanPresetData).Numbers }
        'safe'    { @(3,4,6,7,8,12,13,15,16,20,23,24,25,27,28,30,32) }
        'gaming'  { @(1,2,3,4,5,6,7,8,9,10,12,13,14,15,16,17,18,19,20,21,22,23,24,25,27,28,29,32) }
        'audio'   { @(1,3,5,6,18,20,25,26,29,30,31) }
        'network' { @(8,9,10,11,12,13,14,15) }
        'storage' { @(1,2,3,4,5,16,17,18,19,20,21,22) }
    }
    return @($nums | ForEach-Object { '{0:D2}' -f $_ })
}

function Invoke-EnthusiastHeadlessApply {
    param([string[]]$Ids = @())

    $requested = @($Ids | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | Select-Object -Unique)
    if ($requested.Count -eq 0) { return }

    Write-EnthusiastLog -Level 'INFO' -Message "Headless Enthusiast starting ($($requested.Count) requested)."
    Start-WinXJob -Name "Enthusiast: Headless ($($requested.Count))" -Description 'Applying headless Enthusiast optimizations' -QueueIfBusy -Parameters @{
        RequestedIds = $requested
    } -ScriptBlock {
        param($RequestedIds)
        $stateData = Get-EnthusiastAllStatesData -ForceRefresh
        $eligible = New-Object System.Collections.Generic.List[string]
        foreach ($id in $RequestedIds) {
            $isSupported = if ($stateData -and $stateData.PSObject.Properties['Supported'] -and $stateData.Supported.ContainsKey($id)) { [bool]$stateData.Supported[$id] } else { $true }
            $isActive = ($stateData -and $stateData.States.Contains($id) -and [bool]$stateData.States[$id])
            if (-not $isSupported -and -not $isActive) {
                $uReason = if ($stateData.PSObject.Properties['SupportReasons'] -and $stateData.SupportReasons.ContainsKey($id)) { [string]$stateData.SupportReasons[$id] } else { 'Not supported on this system' }
                Write-EnthusiastLog -Level 'WARN' -Message "Headless Enthusiast #$id skipped ($uReason)."
            } elseif ($isActive) {
                Write-EnthusiastLog -Level 'INFO' -Message "Headless Enthusiast #$id already active; skipped."
            } else {
                [void]$eligible.Add($id)
            }
        }
        if ($eligible.Count -eq 0) {
            Write-EnthusiastLog -Level 'INFO' -Message 'All requested Enthusiast optimizations are already active.'
            return
        }
        $res = Invoke-EnthusiastApplyWorker -EligibleIds @($eligible)
        Write-EnthusiastLog -Level $(if ($res.ErrorCount -gt 0) { 'WARN' } else { 'APPLY' }) -Message "Headless Enthusiast finished with $($res.ErrorCount) error(s)."
    }
}
