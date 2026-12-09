function Get-WinXBackupsDir {
    param([string]$OverrideDir = '')
    if (-not [string]::IsNullOrWhiteSpace($OverrideDir)) {
        if (-not (Test-Path -LiteralPath $OverrideDir)) {
            New-Item -Path $OverrideDir -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
        }
        return $OverrideDir
    }
    $dir = if ($sync -and -not [string]::IsNullOrWhiteSpace([string]$sync.backupsDir)) {
        [string]$sync.backupsDir
    } elseif ($sync -and -not [string]::IsNullOrWhiteSpace([string]$sync.winxdir)) {
        Join-Path $sync.winxdir 'backups'
    } else {
        Join-Path (Join-Path ([System.IO.Path]::GetTempPath()) 'WinX-Utility') 'backups'
    }
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -Path $dir -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
    return $dir
}

function ConvertTo-WinXPsRegistryPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $trimmed = $Path.Trim()
    if ($trimmed.StartsWith('Registry::', [System.StringComparison]::OrdinalIgnoreCase) -or
        $trimmed -match '^HK(LM|CU|CR|U|CC):\\') {
        if ($trimmed.StartsWith('HKU:\', [System.StringComparison]::OrdinalIgnoreCase) -and -not (Get-PSDrive -Name HKU -ErrorAction SilentlyContinue)) {
            try { New-PSDrive -PSProvider Registry -Name HKU -Root HKEY_USERS -ErrorAction SilentlyContinue | Out-Null } catch { }
        }
        return $trimmed
    }
    if ($trimmed.StartsWith('HKLM\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'Registry::HKEY_LOCAL_MACHINE\' + $trimmed.Substring(5)
    }
    if ($trimmed.StartsWith('HKCU\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'Registry::HKEY_CURRENT_USER\' + $trimmed.Substring(5)
    }
    if ($trimmed.StartsWith('HKCR\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'Registry::HKEY_CLASSES_ROOT\' + $trimmed.Substring(5)
    }
    if ($trimmed.StartsWith('HKU\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'Registry::HKEY_USERS\' + $trimmed.Substring(4)
    }
    if ($trimmed.StartsWith('HKCC\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return 'Registry::HKEY_CURRENT_CONFIG\' + $trimmed.Substring(5)
    }
    return "Registry::$trimmed"
}

function Get-WinXRegSnapshotRecord {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $psPath = ConvertTo-WinXPsRegistryPath -Path $Path
    $existed = $false
    $valueType = $null
    $encodedValue = $null
    $actualName = $Name

    try {
        if (Test-Path -LiteralPath $psPath -ErrorAction Stop) {
            $rk = Get-Item -LiteralPath $psPath -ErrorAction Stop
            if ($null -ne $rk) {
                $matchedName = @($rk.GetValueNames() | Where-Object { $_ -ieq $Name }) | Select-Object -First 1
                if ($null -ne $matchedName) {
                    $existed = $true
                    $actualName = [string]$matchedName
                    $kind = $rk.GetValueKind($actualName)
                    $valueType = $kind.ToString()
                    $raw = $rk.GetValue($actualName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                    if ($valueType -eq 'Binary') {
                        $bytes = [byte[]]$raw
                        $encodedValue = if ($bytes) { [Convert]::ToBase64String($bytes) } else { '' }
                    } elseif ($valueType -eq 'MultiString') {
                        $encodedValue = @($raw | ForEach-Object { [string]$_ })
                    } elseif ($valueType -in @('DWord', 'QWord')) {
                        $encodedValue = [int64]$raw
                    } else {
                        $encodedValue = [string]$raw
                    }
                }
            }
        }
    } catch {
        Write-WinXLog -Level 'WARN' -Component 'Transaction' -Message "Could not snapshot registry $Path\$Name`: $($_.Exception.Message)"
    }

    return [ordered]@{
        Kind      = 'Registry'
        Path      = $Path
        Name      = $actualName
        Existed   = $existed
        ValueType = $valueType
        Value     = $encodedValue
    }
}

function Get-WinXServiceSnapshotRecord {
    param([Parameter(Mandatory = $true)][string]$Name)
    try {
        $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
        if ($svc) {
            return [ordered]@{
                Kind        = 'Service'
                Name        = [string]$svc.Name
                Existed     = $true
                StartupType = [string]$svc.StartType
            }
        }
    } catch { }
    return $null
}

function New-WinXTransactionSnapshot {
    <#
        .SYNOPSIS
            Captures exact pre-apply registry value and service startup state into WinXutility\backups\tx-*.json.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Scope,
        [Parameter(Mandatory = $true)][string]$Label,
        [string[]]$Items = @(),
        [object[]]$RegistryTargets = @(),
        [string[]]$ServiceNames = @(),
        [string]$BackupDirectory = ''
    )

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        return $null
    }

    $dir = Get-WinXBackupsDir -OverrideDir $BackupDirectory
    $entries = [System.Collections.Generic.List[object]]::new()
    $seenReg = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $seenSvc = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

    foreach ($t in @($RegistryTargets)) {
        if ($null -eq $t) { continue }
        $p = [string]$t.Path
        $n = [string]$t.Name
        if ([string]::IsNullOrWhiteSpace($p) -or [string]::IsNullOrWhiteSpace($n)) { continue }
        $dedupKey = "$p|$n"
        if (-not $seenReg.Add($dedupKey)) { continue }
        [void]$entries.Add((Get-WinXRegSnapshotRecord -Path $p -Name $n))
    }

    foreach ($s in @($ServiceNames)) {
        if ([string]::IsNullOrWhiteSpace($s)) { continue }
        if (-not $seenSvc.Add($s)) { continue }
        $rec = Get-WinXServiceSnapshotRecord -Name $s
        if ($null -ne $rec) { [void]$entries.Add($rec) }
    }

    if ($entries.Count -eq 0) { return $null }

    $nowLocal = Get-Date
    $suffix = ([Guid]::NewGuid().ToString('N')).Substring(0, 6)
    $txId = "tx-$($nowLocal.ToString('yyyyMMdd_HHmmss'))_$suffix"
    $filePath = Join-Path $dir "$txId.json"

    $payload = [ordered]@{
        TransactionId  = $txId
        CreatedAtUtc   = [DateTime]::UtcNow.ToString('o')
        CreatedAtLocal = $nowLocal.ToString('yyyy-MM-dd HH:mm:ss')
        Scope          = $Scope
        Label          = $Label
        Items          = @($Items)
        Entries        = $entries.ToArray()
    }

    $payload | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $filePath -Encoding UTF8 -Force
    Write-WinXLog -Component 'Transaction' -Message "Saved pre-apply snapshot $txId ($($entries.Count) entries) for $Label"

    # Keep newest 25 transaction logs
    try {
        $allTx = @(Get-ChildItem -LiteralPath $dir -Filter 'tx-*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($allTx.Count -gt 25) {
            foreach ($old in ($allTx | Select-Object -Skip 25)) {
                Remove-Item -LiteralPath $old.FullName -Force -ErrorAction SilentlyContinue
            }
        }
    } catch { }

    return [PSCustomObject]@{
        TransactionId  = $txId
        FilePath       = $filePath
        Scope          = $Scope
        Label          = $Label
        EntryCount     = $entries.Count
        CreatedAtLocal = $payload.CreatedAtLocal
    }
}

function New-WinXLegacyTransactionSnapshot {
    param(
        [string[]]$TweakKeys = @(),
        [string]$BackupDirectory = ''
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        return $null
    }
    if (-not $sync -or -not $sync.configs -or -not $sync.configs.tweaks) { return $null }
    $regTargets = [System.Collections.Generic.List[object]]::new()
    $svcNames = [System.Collections.Generic.List[string]]::new()
    foreach ($tk in @($TweakKeys)) {
        $entry = $sync.configs.tweaks.$tk
        if ($null -eq $entry) { continue }
        if ($entry.registry) {
            foreach ($r in @($entry.registry)) {
                if ($r -and -not $r.Values -and $r.Path -and $r.Name) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path = [string]$r.Path; Name = [string]$r.Name })
                }
            }
        }
        if ($entry.service) {
            foreach ($s in @($entry.service)) {
                if ($s -and $s.Name) { [void]$svcNames.Add([string]$s.Name) }
            }
        }
    }
    if ($regTargets.Count -eq 0 -and $svcNames.Count -eq 0) { return $null }
    return (New-WinXTransactionSnapshot -Scope 'Tweaks' -Label "Tweaks ($(@($TweakKeys).Count) tweak(s))" -Items $TweakKeys -RegistryTargets $regTargets.ToArray() -ServiceNames $svcNames.ToArray() -BackupDirectory $BackupDirectory)
}

function New-WinXProTweakTransactionSnapshot {
    param(
        [string[]]$EligibleIds = @(),
        $PciTargets = @(),
        $UsbDevices = @(),
        $NicDevices = @(),
        $IfeoTargetsToApply = @(),
        [string]$BackupDirectory = ''
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        return $null
    }
    $ids = @($EligibleIds | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($ids.Count -eq 0) { return $null }

    $regTargets = [System.Collections.Generic.List[object]]::new()
    $subProc = '54533251-82be-4824-96c1-47b60b740d00'
    $subDisk = '0012ee47-9041-4b5d-9b77-535fba8b1442'

    foreach ($id in $ids) {
        switch ([string]$id) {
            '01' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\kernel'; Name='GlobalTimerResolutionRequests' }) }
            '02' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl'; Name='Win32PrioritySeparation' }) }
            '03' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'; Name='PowerThrottlingOff' }) }
            '04' { [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subProc\0cc5b647-c1df-4637-891a-dec35c318583"; Name='Attributes' }) }
            '05' { [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subProc\93b8b6dc-0698-4d1c-9ee4-0644e900c85d"; Name='Attributes' }) }
            '06' {
                [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subProc\4b92d758-5a24-4851-a470-815d78aee119"; Name='Attributes' })
                [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subProc\7b224883-b3cc-4d79-819f-8374152cbe7c"; Name='Attributes' })
            }
            '07' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Power'; Name='PlatformAoAcOverride' }) }
            '08' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name='EnableVirtualizationBasedSecurity' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name='RequirePlatformSecurityFeatures' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name='Enabled' })
            }
            '09' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SOFTWARE\Microsoft\Windows\Dwm'; Name='OverlayTestMode' }) }
            '10' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='HwSchMode' }) }
            '11' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='TdrDelay' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; Name='TdrDdiDelay' })
            }
            '12' {
                $mm = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
                foreach ($n in @('GPU Priority','Priority','Scheduling Category','SFIO Priority')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path=$mm; Name=$n })
                }
            }
            '13' {
                $gc = 'HKCU\System\GameConfigStore'
                foreach ($n in @('GameDVR_FSEBehaviorMode','GameDVR_HonorUserFSEBehaviorMode','GameDVR_DXGIHonorFSEWindowsCompatible')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path=$gc; Name=$n })
                }
            }
            '14' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name='AllowGameDVR' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\System\GameConfigStore'; Name='AppCaptureEnabled' })
            }
            '15' {
                $gb = 'HKCU\Software\Microsoft\GameBar'
                foreach ($n in @('AutoGameModeEnabled','AllowAutoGameMode','UseNexusForGameBarEnabled')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path=$gb; Name=$n })
                }
            }
            '16' {
                foreach ($pci in @($PciTargets)) {
                    if ($pci.MsiPath) { [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$pci.MsiPath; Name='MSISupported' }) }
                    if ($pci.AffPath) {
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$pci.AffPath; Name='DevicePriority' })
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$pci.AffPath; Name='DevicePolicy' })
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$pci.AffPath; Name='AssignmentSetOverride' })
                    }
                }
            }
            '18' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='DisablePagingExecutive' }) }
            '19' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management'; Name='LargeSystemCache' }) }
            '20' { [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subDisk\d639518a-e56d-4345-8af2-b9f32fb26109"; Name='Attributes' }) }
            '21' { [void]$regTargets.Add([PSCustomObject]@{ Path="HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\$subDisk\fc7372b6-ab2d-43ee-8797-15e9841f2cca"; Name='Attributes' }) }
            '23' {
                foreach ($u in @($UsbDevices)) {
                    if ($u.ParamPath) {
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$u.ParamPath; Name='EnhancedPowerManagementEnabled' })
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$u.ParamPath; Name='SelectiveSuspendEnabled' })
                    }
                }
            }
            '24' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='NetworkThrottlingIndex' }) }
            '25' {
                foreach ($nic in @($NicDevices)) {
                    if ($nic.WinPath) {
                        foreach ($n in @('*EEE','PowerSavingMode','EnablePME')) {
                            [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$nic.WinPath; Name=$n })
                        }
                    }
                }
            }
            '26' {
                foreach ($t in @($IfeoTargetsToApply)) {
                    $exe = [string]$t.Exe
                    if (-not [string]::IsNullOrWhiteSpace($exe)) {
                        $perf = "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\$exe\PerfOptions"
                        foreach ($n in @('CpuPriorityClass','IoPriority','PagePriority')) {
                            [void]$regTargets.Add([PSCustomObject]@{ Path=$perf; Name=$n })
                        }
                    }
                }
            }
        }
    }

    if ($regTargets.Count -eq 0) { return $null }
    return (New-WinXTransactionSnapshot -Scope 'ProTweaks' -Label "ProTweaks ($($ids.Count) item(s))" -Items $ids -RegistryTargets $regTargets.ToArray() -BackupDirectory $BackupDirectory)
}

function New-WinXEnthusiastTransactionSnapshot {
    param(
        [string[]]$EligibleIds = @(),
        [string]$BackupDirectory = ''
    )
    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        return $null
    }
    $ids = @($EligibleIds | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($ids.Count -eq 0) { return $null }

    $regTargets = [System.Collections.Generic.List[object]]::new()
    $svcNames = [System.Collections.Generic.List[string]]::new()

    foreach ($id in $ids) {
        switch ([string]$id) {
            '03' {
                $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\csrss.exe\PerfOptions'
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='CpuPriorityClass' })
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='IoPriority' })
            }
            '04' {
                $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\dwm.exe\PerfOptions'
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='CpuPriorityClass' })
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='IoPriority' })
            }
            '06' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Desktop'; Name='ForegroundLockTimeout' }) }
            '07' {
                foreach ($n in @('MenuShowDelay','WaitToKillAppTimeout','HungAppTimeout','AutoEndTasks')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Desktop'; Name=$n })
                }
            }
            '08' {
                if (Get-Command Get-EnthusiastActiveNicInterfaceTargets -ErrorAction SilentlyContinue) {
                    foreach ($nt in @(Get-EnthusiastActiveNicInterfaceTargets)) {
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$nt.WinPath; Name='TcpAckFrequency' })
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$nt.WinPath; Name='TCPNoDelay' })
                    }
                }
            }
            '10' {
                if (Get-Command Get-EnthusiastNicDriverClassPaths -ErrorAction SilentlyContinue) {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasIntMod })) {
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$nc.WinPath; Name='*InterruptModeration' })
                    }
                }
            }
            '11' {
                if (Get-Command Get-EnthusiastNicDriverClassPaths -ErrorAction SilentlyContinue) {
                    foreach ($nc in @(Get-EnthusiastNicDriverClassPaths | Where-Object { $_.HasFlowControl })) {
                        [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$nc.WinPath; Name='*FlowControl' })
                    }
                }
            }
            '13' {
                $p = 'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='MaxUserPort' })
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='TcpTimedWaitDelay' })
            }
            '14' {
                $p = 'HKLM\SYSTEM\CurrentControlSet\Services\AFD\Parameters'
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='FastSendDatagramThreshold' })
                [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name='FastCopyReceiveThreshold' })
            }
            '15' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SOFTWARE\Policies\Microsoft\Windows\Psched'; Name='NonBestEffortLimit' }) }
            '18' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters'; Name='EnablePrefetcher' })
                [void]$svcNames.Add('SysMain')
            }
            '19' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name='HiberbootEnabled' }) }
            '20' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'; Name='SystemResponsiveness' }) }
            '23' {
                foreach ($n in @('MouseSpeed','MouseThreshold1','MouseThreshold2','SmoothMouseXCurve','SmoothMouseYCurve')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Mouse'; Name=$n })
                }
            }
            '24' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Keyboard'; Name='KeyboardDelay' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Keyboard'; Name='KeyboardSpeed' })
            }
            '26' {
                if (Get-Command Get-EnthusiastAudioPowerPaths -ErrorAction SilentlyContinue) {
                    foreach ($ap in @(Get-EnthusiastAudioPowerPaths)) {
                        foreach ($n in @('ConservationIdleTime','PerformanceIdleTime','IdlePowerState')) {
                            [void]$regTargets.Add([PSCustomObject]@{ Path=[string]$ap; Name=$n })
                        }
                    }
                }
            }
            '27' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Accessibility\ToggleKeys'; Name='Flags' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Accessibility\Keyboard Response'; Name='Flags' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Control Panel\Accessibility\MouseKeys'; Name='Flags' })
            }
            '28' {
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Software\Microsoft\Windows\DWM'; Name='EnableAeroPeek' })
                [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Software\Microsoft\Windows\DWM'; Name='AlwaysHibernateThumbnails' })
            }
            '30' {
                $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio'
                foreach ($n in @('GPU Priority','Priority','Scheduling Category','SFIO Priority')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name=$n })
                }
            }
            '31' {
                $p = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Pro Audio'
                foreach ($n in @('GPU Priority','Priority','Scheduling Category','SFIO Priority')) {
                    [void]$regTargets.Add([PSCustomObject]@{ Path=$p; Name=$n })
                }
            }
            '32' { [void]$regTargets.Add([PSCustomObject]@{ Path='HKCU\Software\Microsoft\DirectX\UserGpuPreferences'; Name='DirectXUserGlobalSettings' }) }
        }
    }

    if ($regTargets.Count -eq 0 -and $svcNames.Count -eq 0) { return $null }
    return (New-WinXTransactionSnapshot -Scope 'Enthusiast' -Label "Enthusiast ($($ids.Count) item(s))" -Items $ids -RegistryTargets $regTargets.ToArray() -ServiceNames $svcNames.ToArray() -BackupDirectory $BackupDirectory)
}

function Get-WinXTransactionHistory {
    param([string]$BackupDirectory = '')
    $dir = Get-WinXBackupsDir -OverrideDir $BackupDirectory
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter 'tx-*.json' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        try {
            $raw = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
            $entryCount = if ($raw.Entries) { @($raw.Entries).Count } else { 0 }
            $created = if ($raw.CreatedAtLocal) { [string]$raw.CreatedAtLocal } else { $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') }
            $scope = if ($raw.Scope) { [string]$raw.Scope } else { 'WinX' }
            $label = if ($raw.Label) { [string]$raw.Label } else { $f.BaseName }
            [void]$list.Add([PSCustomObject]@{
                TransactionId  = [string]$raw.TransactionId
                FilePath       = $f.FullName
                Scope          = $scope
                Label          = $label
                CreatedAtLocal = $created
                EntryCount     = $entryCount
                DisplayLabel   = "$created | $label ($entryCount entries)"
            })
        } catch { }
    }
    return $list.ToArray()
}

function Invoke-WinXTransactionRollback {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath
    )
    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        throw "Transaction snapshot not found: $FilePath"
    }
    $tx = Get-Content -LiteralPath $FilePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $entries = @($tx.Entries)

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-WinXLog -Component 'Transaction' -Message "[DRY-RUN] Would rollback $($entries.Count) entries from $($tx.TransactionId)"
        return [PSCustomObject]@{
            TransactionId = [string]$tx.TransactionId
            Scope         = [string]$tx.Scope
            Label         = [string]$tx.Label
            RestoredCount = 0
            ErrorCount    = 0
            FilePath      = $FilePath
        }
    }

    $restored = 0
    $errors = 0

    foreach ($e in $entries) {
        if ($null -eq $e) { continue }
        try {
            if ($e.Kind -eq 'Registry') {
                $psPath = ConvertTo-WinXPsRegistryPath -Path ([string]$e.Path)
                $valName = [string]$e.Name
                if ([bool]$e.Existed) {
                    if (-not (Test-Path -LiteralPath $psPath)) {
                        New-Item -Path $psPath -Force -ErrorAction Stop | Out-Null
                    }
                    $vType = [string]$e.ValueType
                    $propType = switch ($vType) {
                        'DWord'        { 'DWord' }
                        'QWord'        { 'QWord' }
                        'Binary'       { 'Binary' }
                        'MultiString'  { 'MultiString' }
                        'ExpandString' { 'ExpandString' }
                        default        { 'String' }
                    }
                    $restoreVal = $e.Value
                    if ($propType -eq 'Binary') {
                        $restoreVal = if ([string]::IsNullOrEmpty([string]$e.Value)) { [byte[]]@() } else { [Convert]::FromBase64String([string]$e.Value) }
                    } elseif ($propType -eq 'MultiString') {
                        $restoreVal = [string[]]@($e.Value | ForEach-Object { [string]$_ })
                    } elseif ($propType -eq 'DWord') {
                        $num64 = [int64]$e.Value
                        if ($num64 -gt [int32]::MaxValue) {
                            $restoreVal = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$num64), 0)
                        } else {
                            $restoreVal = [int32]$num64
                        }
                    } elseif ($propType -eq 'QWord') {
                        $restoreVal = [int64]$e.Value
                    } else {
                        $restoreVal = [string]$e.Value
                    }
                    New-ItemProperty -LiteralPath $psPath -Name $valName -Value $restoreVal -PropertyType $propType -Force -ErrorAction Stop | Out-Null
                    $restored++
                } else {
                    if (Test-Path -LiteralPath $psPath) {
                        $rk = Get-Item -LiteralPath $psPath -ErrorAction SilentlyContinue
                        if ($rk -and @($rk.GetValueNames() | Where-Object { $_ -ieq $valName }).Count -gt 0) {
                            Remove-ItemProperty -LiteralPath $psPath -Name $valName -Force -ErrorAction Stop
                        }
                    }
                    $restored++
                }
            } elseif ($e.Kind -eq 'Service' -and [bool]$e.Existed -and -not [string]::IsNullOrWhiteSpace([string]$e.StartupType)) {
                Set-WinXService -Name ([string]$e.Name) -StartupType ([string]$e.StartupType)
                $restored++
            }
        } catch {
            $errors++
            Write-WinXLog -Level 'ERROR' -Component 'Transaction' -Message "Rollback failed for $($e.Kind) $($e.Path)\$($e.Name): $($_.Exception.Message)"
        }
    }

    foreach ($e in $entries) {
        if ($null -eq $e) { continue }
        if ([string]$e.Name -eq 'HwSchMode') {
            Remove-ItemProperty -LiteralPath 'HKCU:\Software\WinXUtility\AppliedFlags' -Name 'Pro10Hags' -ErrorAction SilentlyContinue
        } elseif ([string]$e.Name -eq 'LargeSystemCache') {
            Remove-ItemProperty -LiteralPath 'HKCU:\Software\WinXUtility\AppliedFlags' -Name 'Pro19Lsc' -ErrorAction SilentlyContinue
        }
    }
    if ([string]$tx.Scope -eq 'Enthusiast') {
        $prevEapTx = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try {
            $tcpTx = (& netsh.exe int tcp show global 2>&1) -join "`n"
            if (-not ($tcpTx -match '(?im)ECN\s+Capability\s*:\s*disabled' -and $tcpTx -match '(?im)Timestamps\s*:\s*disabled')) {
                Remove-ItemProperty -LiteralPath 'HKCU:\Software\WinXUtility\AppliedFlags' -Name 'Enth12TcpTuning' -ErrorAction SilentlyContinue
            }
        } catch { } finally { $ErrorActionPreference = $prevEapTx }
    }

    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache
    }
    Write-WinXLog -Component 'Transaction' -Message "Rolled back session $($tx.TransactionId): $restored restored, $errors error(s)."

    return [PSCustomObject]@{
        TransactionId = [string]$tx.TransactionId
        Scope         = [string]$tx.Scope
        Label         = [string]$tx.Label
        RestoredCount = $restored
        ErrorCount    = $errors
        FilePath      = $FilePath
    }
}
