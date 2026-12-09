function Get-RestoreThemePalette {
    $pref = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { 'Auto' }
    $resolved = switch ($pref) {
        'Light' { 'light' }
        'Dark'  { 'dark' }
        default { if (Get-WinXToggleStatus WPFToggleDarkMode -BypassCache) { 'dark' } else { 'light' } }
    }
    if ($resolved -eq 'light') {
        return @{
            TextPrimary   = '#18181B'
            TextMuted     = '#52525B'
            Border        = '#E4E4E7'
            CardBg        = '#FFFFFF'
            RowBg         = '#FAFAFA'
            BtnBg         = '#F4F4F5'
            BtnFg         = '#18181B'
            PrimaryBg     = '#18181B'
            PrimaryFg     = '#FFFFFF'
            BadgeActiveBg = '#18181B'
            BadgeActiveFg = '#FFFFFF'
            BadgeWarnBg   = '#FEF3C7'
            BadgeWarnFg   = '#92400E'
            BadgeOneWayBg = '#FEE2E2'
            BadgeOneWayFg = '#991B1B'
            SourceTagBg   = '#F4F4F5'
            SourceTagFg   = '#3F3F46'
        }
    }
    return @{
        TextPrimary   = '#FAFAFA'
        TextMuted     = '#A1A1AA'
        Border        = '#27272A'
        CardBg        = '#111113'
        RowBg         = '#141417'
        BtnBg         = '#18181B'
        BtnFg         = '#FAFAFA'
        PrimaryBg     = '#FAFAFA'
        PrimaryFg     = '#09090B'
        BadgeActiveBg = '#FAFAFA'
        BadgeActiveFg = '#09090B'
        BadgeWarnBg   = '#422006'
        BadgeWarnFg   = '#FBBF24'
        BadgeOneWayBg = '#450A0A'
        BadgeOneWayFg = '#FCA5A5'
        SourceTagBg   = '#18181B'
        SourceTagFg   = '#D4D4D8'
    }
}

function Test-RestoreIsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($id)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Get-WindowsRestorePointsData {
    $isAdmin = Test-RestoreIsAdmin
    $points = [System.Collections.Generic.List[object]]::new()
    $errorMsg = $null

    $srEnabled = $null
    try {
        $srReg = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -ErrorAction SilentlyContinue
        if ($null -ne $srReg -and $null -ne $srReg.PSObject.Properties['RPSessionInterval']) {
            $srEnabled = ([int]$srReg.RPSessionInterval -gt 0)
        }
    } catch { }

    $vssSvc = Get-Service -Name 'vss' -ErrorAction SilentlyContinue
    $srNote = if (-not $isAdmin) {
        'Run as Administrator to read and create Windows System Restore Points.'
    } elseif ($srEnabled -eq $false) {
        'System Protection on the system drive is currently disabled (automatically enabled when creating a Restore Point).'
    } elseif ($vssSvc -and [string]$vssSvc.StartType -eq 'Disabled') {
        'Volume Shadow Copy (vss) service is currently Disabled.'
    } else {
        'System Restore is ready - Restore Point creation is fully manual from the left panel.'
    }

    try {
        $rawPoints = $null
        if (Get-Command Get-ComputerRestorePoint -ErrorAction SilentlyContinue) {
            $rawPoints = @(Get-ComputerRestorePoint -ErrorAction Stop)
        } else {
            $rawPoints = @(Get-CimInstance -Namespace 'root\default' -ClassName 'SystemRestore' -ErrorAction Stop)
        }

        foreach ($rp in @($rawPoints | Sort-Object -Property SequenceNumber -Descending)) {
            if ($null -eq $rp) { continue }
            $createdStr = [string]$rp.CreationTime
            try {
                if ($createdStr -match '^\d{14}\.') {
                    $dt = [System.Management.ManagementDateTimeConverter]::ToDateTime($createdStr)
                    $createdStr = $dt.ToString('yyyy-MM-dd HH:mm:ss')
                } elseif ($rp.CreationTime -is [datetime]) {
                    $createdStr = $rp.CreationTime.ToString('yyyy-MM-dd HH:mm:ss')
                }
            } catch { }

            $rpType = switch ([int]$rp.RestorePointType) {
                0  { 'APPLICATION_INSTALL' }
                1  { 'APPLICATION_UNINSTALL' }
                10 { 'DEVICE_DRIVER_INSTALL' }
                12 { 'MODIFY_SETTINGS' }
                13 { 'CANCELLED_OPERATION' }
                16 { 'WINDOWS_UPDATE' }
                default { "TYPE_$($rp.RestorePointType)" }
            }

            $points.Add([pscustomobject]@{
                SequenceNumber = [int]$rp.SequenceNumber
                Description    = [string]$rp.Description
                CreationTime   = $createdStr
                TypeLabel      = $rpType
            })
        }
    } catch {
        $errorMsg = $_.Exception.Message
    }

    return [pscustomobject]@{
        IsAdmin        = $isAdmin
        SystemDrive    = $Env:SystemDrive
        ProtectionNote = $srNote
        SrEnabled      = $srEnabled
        Error          = $errorMsg
        Points         = $points.ToArray()
    }
}

function Get-WinXRestoreScanPayload {
    param(
        [bool]$IncludePartial = $true,
        [bool]$HagsUserApplied = $false,
        [bool]$LargeSystemCacheUserApplied = $false,
        [bool]$TcpTuningUserApplied = $false,
        [switch]$ForceRefresh
    )

    $allItems = [System.Collections.Generic.List[object]]::new()

    # 1. Tweaks active & partial modifications (tweaks + toggles + Combobox + DNS)
    $legacyItems = @(Get-WinXLegacyModifiedDetails -IncludePartial:$IncludePartial -ForceRefresh:$ForceRefresh)
    foreach ($li in $legacyItems) {
        if ($null -eq $li) { continue }
        $allItems.Add($li)
    }

    # 2. ProTweaks active tweaks (01..26) - Get-ProTweakMetadata returns OrderedDictionary keyed by '01'..'26'
    $proMetaById = Get-ProTweakMetadata
    $proSnapshot = Get-ProTweakAllStatesData -HagsUserApplied $HagsUserApplied -ForceRefresh:$ForceRefresh -LargeSystemCacheUserApplied $LargeSystemCacheUserApplied
    foreach ($id in ($proSnapshot.States.Keys | Sort-Object)) {
        if ($proSnapshot.Supported -and $proSnapshot.Supported.ContainsKey($id) -and (-not [bool]$proSnapshot.Supported[$id])) { continue }
        if (-not [bool]$proSnapshot.States[$id]) { continue }
        $meta = if ($proMetaById -and $proMetaById.Contains($id)) { $proMetaById[$id] } else { $null }
        $title = if ($meta -and $meta.Title) { "[$id] $($meta.Title)" } else { "ProTweaks #$id" }
        $category = if ($meta -and $meta.Cat) { [string]$meta.Cat } else { 'ProTweaks' }
        $detail = if ($proSnapshot.Details -and $proSnapshot.Details.ContainsKey($id)) {
            [string]$proSnapshot.Details[$id]
        } elseif ($meta -and $meta.Target) {
            [string]$meta.Target
        } else {
            'Active'
        }
        if ($id -eq '10') {
            if ($detail -match '=\s*1\b') { $detail = "$detail (Disabled / HAGS Off)" }
            elseif ($detail -match '=\s*2\b') { $detail = "$detail (Enabled / HAGS On)" }
        }
        $revertHint = if ($id -eq '08') {
            'Re-enable VBS/HVCI & HypervisorLaunchType=Auto (Reboot required)'
        } elseif ($id -eq '10') {
            'Restore HwSchMode to Windows Default (2 = Enabled/On; clears 1 = Disabled override)'
        } elseif ($id -eq '26') {
            'Remove IFEO CpuPriorityClass/IoPriority entries under Image File Execution Options'
        } elseif ($meta -and $meta.Restore) {
            [string]$meta.Restore
        } else {
            'Restore to Windows default values'
        }
        $allItems.Add([pscustomobject]@{
            Source       = 'ProTweaks'
            Kind         = 'ProTweaks'
            Key          = $id
            Title        = $title
            Category     = $category
            MatchStatus  = 'ACTIVE'
            IsReversible = $true
            RevertAction = $revertHint
            Detail       = $detail
        })
    }

    # 3. Enthusiast active tweaks (01..32)
    $enthMetaById = Get-EnthusiastMetadata
    $enthSnapshot = Get-EnthusiastAllStatesData -ForceRefresh:$ForceRefresh -TcpTuningUserApplied:$TcpTuningUserApplied
    foreach ($id in ($enthSnapshot.States.Keys | Sort-Object)) {
        if ($enthSnapshot.Supported -and $enthSnapshot.Supported.ContainsKey($id) -and (-not [bool]$enthSnapshot.Supported[$id])) { continue }
        if (-not [bool]$enthSnapshot.States[$id]) { continue }
        $meta = if ($enthMetaById -and $enthMetaById.Contains($id)) { $enthMetaById[$id] } else { $null }
        $title = if ($meta -and $meta.Title) { "[$id] $($meta.Title)" } else { "Enthusiast #$id" }
        $category = if ($meta -and $meta.Cat) { [string]$meta.Cat } else { 'Enthusiast' }
        $detail = if ($enthSnapshot.Details -and $enthSnapshot.Details.ContainsKey($id)) {
            [string]$enthSnapshot.Details[$id]
        } elseif ($meta -and $meta.Target) {
            [string]$meta.Target
        } else {
            'Active'
        }
        $revertHint = if ($meta -and $meta.Restore) {
            [string]$meta.Restore
        } else {
            'Restore to Windows default values'
        }
        $allItems.Add([pscustomobject]@{
            Source       = 'Enthusiast'
            Kind         = 'Enthusiast'
            Key          = $id
            Title        = $title
            Category     = $category
            MatchStatus  = 'ACTIVE'
            IsReversible = $true
            RevertAction = $revertHint
            Detail       = $detail
        })
    }

    $rpData = Get-WindowsRestorePointsData
    $osVer = [System.Environment]::OSVersion.Version
    $legacyCount = @($allItems | Where-Object { $_.Source -eq 'Tweaks' }).Count
    $proCount = @($allItems | Where-Object { $_.Source -eq 'ProTweaks' }).Count
    $enthCount = @($allItems | Where-Object { $_.Source -eq 'Enthusiast' }).Count
    $reversibleCount = @($allItems | Where-Object { $_.IsReversible }).Count

    return [pscustomobject]@{
        Items              = $allItems.ToArray()
        RestorePointsData  = $rpData
        ProSnapshot        = $proSnapshot
        EnthusiastSnapshot = $enthSnapshot
        Counts             = [pscustomobject]@{
            Total      = $allItems.Count
            Legacy     = $legacyCount
            Pro        = $proCount
            Enthusiast = $enthCount
            Reversible = $reversibleCount
        }
        ScannedAt          = (Get-Date).ToString('HH:mm:ss')
        OsBuild            = "$($osVer.Major).$($osVer.Minor).$($osVer.Build)"
        IsAdmin            = $rpData.IsAdmin
    }
}

function Invoke-WinXManualRestorePointWorker {
    param(
        [string]$Description = 'WinX Manual Restore Point'
    )

    $desc = if ([string]::IsNullOrWhiteSpace($Description)) { 'WinX Manual Restore Point' } else { $Description.Trim() }
    $sysDrive = if ($Env:SystemDrive) { "$($Env:SystemDrive)\" } else { 'C:\' }
    $srPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-WinXLog -Component 'Restore' -Message "[DRY-RUN] Simulation: would create Windows Restore Point '$desc' on $sysDrive"
        return (Get-WindowsRestorePointsData)
    }

    Write-WinXLog -Component 'Restore' -Message "Manual Windows Restore Point requested: '$desc' on $sysDrive"
    Enable-ComputerRestore -Drive $sysDrive -ErrorAction SilentlyContinue

    $hadFreq = $false
    $prevFreq = $null
    try {
        if (Test-Path -LiteralPath $srPath -ErrorAction SilentlyContinue) {
            $freqObj = Get-ItemProperty -LiteralPath $srPath -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue
            if ($null -ne $freqObj -and $null -ne $freqObj.PSObject.Properties['SystemRestorePointCreationFrequency']) {
                $hadFreq = $true
                $prevFreq = $freqObj.SystemRestorePointCreationFrequency
            }
        } else {
            New-Item -Path $srPath -Force -ErrorAction SilentlyContinue | Out-Null
        }

        # Bypass Windows 24-hour cooldown temporarily so explicit user clicks always work
        New-ItemProperty -LiteralPath $srPath -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null
        Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-WinXLog -Component 'Restore' -Message "Manual Windows Restore Point created: '$desc'"
    } finally {
        if ($hadFreq) {
            New-ItemProperty -LiteralPath $srPath -Name 'SystemRestorePointCreationFrequency' -Value $prevFreq -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null
        } else {
            Remove-ItemProperty -LiteralPath $srPath -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue
        }
    }

    return (Get-WindowsRestorePointsData)
}

function Invoke-RestoreSelectedWorker {
    param(
        [object[]]$SelectedItems,
        [bool]$IncludePartial = $true,
        [bool]$HagsUserApplied = $false,
        [bool]$LargeSystemCacheUserApplied = $false,
        [bool]$TcpTuningUserApplied = $false
    )

    $items = @($SelectedItems | Where-Object { $_ -and $_.IsReversible })
    $total = $items.Count
    if ($total -eq 0) {
        return (Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied)
    }

    $legacyItems = @($items | Where-Object { $_.Source -eq 'Tweaks' })
    $proIds = @($items | Where-Object { $_.Source -eq 'ProTweaks' } | ForEach-Object { [string]$_.Key })
    $enthIds = @($items | Where-Object { $_.Source -eq 'Enthusiast' } | ForEach-Object { [string]$_.Key })

    $stepIdx = 0
    foreach ($li in $legacyItems) {
        $stepIdx++
        $pct = [int](($stepIdx / [Math]::Max($total, 1)) * 50)
        Step-WinXJob -Status "Restoring Tweaks: $($li.Title) ($stepIdx/$total)" -Percent $pct
        try {
            if ($li.Kind -eq 'DNS') {
                $null = Set-WinXDNS -DNSProvider 'DHCP'
            } else {
                Invoke-WinXTweaks $li.Key -undo $true
            }
        } catch {
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "Failed restoring $($li.Key): $($_.Exception.Message)"
        }
    }

    if ($proIds.Count -gt 0) {
        Step-WinXJob -Status "Restoring $($proIds.Count) ProTweaks module(s)..." -Percent 62
        $proRevertRes = Invoke-ProTweakRevertWorker -Ids $proIds -CurrentHagsUserApplied $HagsUserApplied -CurrentLargeSystemCacheUserApplied $LargeSystemCacheUserApplied
        if ($proRevertRes -and ($null -ne $proRevertRes.PSObject.Properties['HagsUserApplied'])) {
            $HagsUserApplied = [bool]$proRevertRes.HagsUserApplied
        }
        if ($proRevertRes -and ($null -ne $proRevertRes.PSObject.Properties['LargeSystemCacheUserApplied'])) {
            $LargeSystemCacheUserApplied = [bool]$proRevertRes.LargeSystemCacheUserApplied
        }
    }

    if ($enthIds.Count -gt 0) {
        Step-WinXJob -Status "Restoring $($enthIds.Count) Enthusiast module(s)..." -Percent 76
        $enthRevertRes = Invoke-EnthusiastRevertWorker -Ids $enthIds -CurrentTcpTuningUserApplied $TcpTuningUserApplied
        if ($enthRevertRes -and ($null -ne $enthRevertRes.PSObject.Properties['TcpTuningUserApplied'])) {
            $TcpTuningUserApplied = [bool]$enthRevertRes.TcpTuningUserApplied
        }
    }

    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache
    }
    Step-WinXJob -Status 'Refreshing Restore Hub system scan...' -Percent 95
    return (Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied -ForceRefresh)
}

function Invoke-RestoreRegBackupWorker {
    param(
        [Parameter(Mandatory)]
        [string]$SelectedPath,
        [bool]$IncludePartial = $true,
        [bool]$HagsUserApplied = $false,
        [bool]$LargeSystemCacheUserApplied = $false,
        [bool]$TcpTuningUserApplied = $false
    )

    if (-not (Test-Path -LiteralPath $SelectedPath)) {
        throw "Backup path not found: $SelectedPath"
    }

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-WinXLog -Component 'Restore' -Message "[DRY-RUN] Simulation: would import/execute backup target '$SelectedPath'"
        return (Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied)
    }

    $item = Get-Item -LiteralPath $SelectedPath
    if ($item.PSIsContainer) {
        $regFiles = @(Get-ChildItem -LiteralPath $SelectedPath -Filter '*.reg' -File | Sort-Object Name)
        if ($regFiles.Count -eq 0) {
            throw "No .reg files found inside folder: $SelectedPath"
        }
        $idx = 0
        foreach ($rf in $regFiles) {
            $idx++
            Step-WinXJob -Status "Importing $($rf.Name) ($idx/$($regFiles.Count))..." -Percent ([int](($idx / $regFiles.Count) * 85))
            $out = & reg.exe import "$($rf.FullName)" 2>&1
            if ($LASTEXITCODE -ne 0) {
                Write-WinXLog -Level 'WARN' -Component 'Restore' -Message "reg import $($rf.Name) exit $LASTEXITCODE`: $(($out | Out-String).Trim())"
            } else {
                Write-WinXLog -Component 'Restore' -Message "Imported $($rf.Name)"
            }
        }
    } elseif ($item.Extension -ieq '.ps1') {
        Step-WinXJob -Status "Executing $($item.Name)..." -Percent 45
        & $item.FullName
        Write-WinXLog -Component 'Restore' -Message "Executed revert script: $($item.FullName)"
    } elseif ($item.Extension -ieq '.reg') {
        Step-WinXJob -Status "Importing $($item.Name)..." -Percent 50
        $out = & reg.exe import "$($item.FullName)" 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "reg.exe import failed (exit $LASTEXITCODE): $(($out | Out-String).Trim())"
        }
        Write-WinXLog -Component 'Restore' -Message "Imported registry snapshot: $($item.FullName)"
    } else {
        throw "Unsupported file format. Select a .reg file, Revert_To_Default.ps1, or backup folder."
    }

    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
        Clear-WinXStateCache
    }
    Step-WinXJob -Status 'Scanning updated system state...' -Percent 92
    return (Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied -ForceRefresh)
}

function Set-RestoreUiBusyState {
    param([bool]$Busy)
    if ($null -eq $sync.Restore) { return }
    $sync.Restore.IsBusy = $Busy
    foreach ($btnName in @(
        'RestoreBtnScan',
        'RestoreBtnRefreshStrip',
        'RestoreBtnRestoreSelected',
        'RestoreBtnCreatePoint',
        'RestoreBtnBackupReg',
        'RestoreBtnImportRegBackup',
        'RestoreCboTransactions'
    )) {
        if ($sync[$btnName]) { $sync[$btnName].IsEnabled = (-not $Busy) }
    }
    if ($sync.RestoreBtnRollbackTx) {
        $hasTx = ($sync.Restore.TransactionItems -and $sync.Restore.TransactionItems.Count -gt 0)
        $sync.RestoreBtnRollbackTx.IsEnabled = ((-not $Busy) -and $hasTx)
    }
}

function Update-RestoreTransactionsList {
    if ($null -eq $sync.Restore -or $null -eq $sync.RestoreCboTransactions) { return }
    $cbo = $sync.RestoreCboTransactions
    $cbo.Items.Clear()

    $history = @()
    if (Get-Command Get-WinXTransactionHistory -ErrorAction SilentlyContinue) {
        $history = @(Get-WinXTransactionHistory)
    }
    $sync.Restore.TransactionItems = $history

    if ($history.Count -eq 0) {
        $emptyItem = New-Object System.Windows.Controls.ComboBoxItem
        $emptyItem.Content = 'No transaction snapshots yet'
        $emptyItem.Tag = ''
        $null = $cbo.Items.Add($emptyItem)
        $cbo.SelectedIndex = 0
        if ($sync.RestoreBtnRollbackTx) { $sync.RestoreBtnRollbackTx.IsEnabled = $false }
        return
    }

    foreach ($tx in $history) {
        $item = New-Object System.Windows.Controls.ComboBoxItem
        $item.Content = [string]$tx.DisplayLabel
        $item.Tag = [string]$tx.FilePath
        $null = $cbo.Items.Add($item)
    }
    $cbo.SelectedIndex = 0
    if ($sync.RestoreBtnRollbackTx) {
        $sync.RestoreBtnRollbackTx.IsEnabled = (-not $sync.Restore.IsBusy)
    }
}

function Update-RestoreSelectedCountText {
    if ($null -eq $sync.Restore -or $null -eq $sync.RestoreTxtSelectedCount) { return }
    $checked = @($sync.Restore.RowModels | Where-Object { $_.CheckBox -and $_.CheckBox.IsEnabled -and $_.CheckBox.IsChecked }).Count
    $reversibleTotal = @($sync.Restore.RowModels | Where-Object { $_.Item.IsReversible }).Count
    $sync.RestoreTxtSelectedCount.Text = "$checked/$reversibleTotal reversible items selected"
}

function Update-RestoreFilterButtonStyles {
    if ($null -eq $sync.Restore) { return }
    $p = Get-RestoreThemePalette
    $conv = $sync.Restore.BrushConverter
    $map = @{
        'All'        = $sync.RestoreBtnFilterAll
        'Tweaks'     = $sync.RestoreBtnFilterLegacy
        'ProTweaks'  = $sync.RestoreBtnFilterPro
        'Enthusiast' = $sync.RestoreBtnFilterEnthusiast
    }
    foreach ($k in $map.Keys) {
        $btn = $map[$k]
        if (-not $btn) { continue }
        $active = ($sync.Restore.ActiveFilter -eq $k)
        $btn.Background  = $conv.ConvertFromString($(if ($active) { $p.PrimaryBg } else { 'Transparent' }))
        $btn.Foreground  = $conv.ConvertFromString($(if ($active) { $p.PrimaryFg } else { $p.TextMuted }))
    }
}

function Apply-RestoreFilterAndSearch {
    if ($null -eq $sync.Restore) { return }
    $filter = $sync.Restore.ActiveFilter
    $query = if ($sync.RestoreTxtSearch) { $sync.RestoreTxtSearch.Text.Trim() } else { '' }
    if ($sync.RestoreTxtSearchWatermark) {
        $sync.RestoreTxtSearchWatermark.Visibility = if ([string]::IsNullOrEmpty($query)) { 'Visible' } else { 'Collapsed' }
    }

    $visibleCount = 0
    foreach ($row in $sync.Restore.RowModels) {
        $srcMatch = ($filter -eq 'All') -or ($row.Item.Source -eq $filter)
        $txtMatch = [string]::IsNullOrWhiteSpace($query) -or
                    ($row.Item.Title -like "*$query*") -or
                    ($row.Item.Key -like "*$query*") -or
                    ($row.Item.Detail -like "*$query*") -or
                    ($row.Item.Category -like "*$query*")
        $show = ($srcMatch -and $txtMatch)
        $row.Border.Visibility = if ($show) { 'Visible' } else { 'Collapsed' }
        if ($show) { $visibleCount++ }
    }

    if ($sync.RestoreTxtEmptyState) {
        $sync.RestoreTxtEmptyState.Visibility = if ($visibleCount -eq 0) { 'Visible' } else { 'Collapsed' }
    }
}

function Rebuild-RestoreItemsUi {
    param($Payload)
    if ($null -eq $sync.Restore -or $null -eq $sync.RestoreItemsStack) { return }

    $p = Get-RestoreThemePalette
    $conv = $sync.Restore.BrushConverter
    $checkStyle = $sync.Form.TryFindResource('CleanStudioCheck')

    $sync.RestoreItemsStack.Children.Clear()
    $sync.Restore.RowModels.Clear()

    foreach ($item in @($Payload.Items)) {
        $card = New-Object Windows.Controls.Border
        $card.CornerRadius = New-Object Windows.CornerRadius 0
        $card.BorderThickness = New-Object Windows.Thickness 0,0,0,1
        $card.Margin = New-Object Windows.Thickness 0
        $card.Padding = New-Object Windows.Thickness 0,10,0,10
        $card.BorderBrush = $conv.ConvertFromString($p.Border)
        $card.Background = [System.Windows.Media.Brushes]::Transparent
        if (-not [bool]$item.IsReversible) {
            $card.Opacity = 0.72
        }

        $grid = New-Object Windows.Controls.Grid
        $colBody = New-Object Windows.Controls.ColumnDefinition; $colBody.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $colTag = New-Object Windows.Controls.ColumnDefinition; $colTag.Width = [System.Windows.GridLength]::Auto
        $grid.ColumnDefinitions.Add($colBody) | Out-Null
        $grid.ColumnDefinitions.Add($colTag) | Out-Null
        $card.Child = $grid

        $topLine = New-Object Windows.Controls.StackPanel
        $topLine.Orientation = 'Horizontal'
        $topLine.VerticalAlignment = 'Center'

        $srcPill = New-Object Windows.Controls.Border
        $srcPill.CornerRadius = New-Object Windows.CornerRadius 4
        $srcPill.Padding = New-Object Windows.Thickness 6,1,6,1
        $srcPill.Margin = New-Object Windows.Thickness 0,0,7,0
        $srcPill.VerticalAlignment = 'Center'
        $srcPill.Background = $conv.ConvertFromString($p.SourceTagBg)
        $srcPill.BorderBrush = $conv.ConvertFromString($p.Border)
        $srcPill.BorderThickness = New-Object Windows.Thickness 1
        $srcTxt = New-Object Windows.Controls.TextBlock
        $srcTxt.Text = ([string]$item.Source).ToUpperInvariant()
        $srcTxt.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $srcTxt.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $srcTxt.FontWeight = 'Bold'
        $srcTxt.Foreground = $conv.ConvertFromString($p.SourceTagFg)
        $srcPill.Child = $srcTxt
        $topLine.Children.Add($srcPill) | Out-Null

        $titleTb = New-Object Windows.Controls.TextBlock
        $titleTb.Text = [string]$item.Title
        $titleTb.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $titleTb.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, 'FontSize')
        $titleTb.FontWeight = 'SemiBold'
        $titleTb.Foreground = $conv.ConvertFromString($p.TextPrimary)
        $titleTb.Background = [System.Windows.Media.Brushes]::Transparent
        $titleTb.TextTrimming = 'CharacterEllipsis'
        $titleTb.VerticalAlignment = 'Center'
        $topLine.Children.Add($titleTb) | Out-Null

        $tipLines = @(
            [string]$item.Title,
            "Category: $($item.Category)",
            "Detail: $($item.Detail)",
            "Restore Action: $($item.RevertAction)"
        )
        if (-not [string]::IsNullOrWhiteSpace([string]$item.Key)) {
            $tipLines += "Source: $($item.Source) | Key: $($item.Key)"
        }
        $tipText = $tipLines -join "`n"
        $titleTb.ToolTip = $tipText

        $cb = New-Object Windows.Controls.CheckBox
        if ($checkStyle) { $cb.Style = $checkStyle }
        $cb.Content = $topLine
        $cb.HorizontalAlignment = 'Left'
        $cb.VerticalAlignment = 'Center'
        $cb.Margin = New-Object Windows.Thickness 0,0,10,0
        $cb.IsEnabled = [bool]$item.IsReversible
        $cb.IsChecked = $false
        $cb.Add_Checked({ Update-RestoreSelectedCountText })
        $cb.Add_Unchecked({ Update-RestoreSelectedCountText })
        [System.Windows.Controls.Grid]::SetColumn($cb, 0)
        $grid.Children.Add($cb) | Out-Null

        $badge = New-Object Windows.Controls.Border
        $badge.CornerRadius = New-Object Windows.CornerRadius 4
        $badge.Padding = New-Object Windows.Thickness 7,2,7,2
        $badge.VerticalAlignment = 'Center'
        $badge.Margin = New-Object Windows.Thickness 10,0,0,0
        $badgeTxt = New-Object Windows.Controls.TextBlock
        $badgeTxt.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, 'FontFamily')
        $badgeTxt.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, 'SmallTextFontSize')
        $badgeTxt.FontWeight = 'SemiBold'
        if (-not $item.IsReversible) {
            $badge.Background = $conv.ConvertFromString($p.BadgeOneWayBg)
            $badgeTxt.Foreground = $conv.ConvertFromString($p.BadgeOneWayFg)
            $badgeTxt.Text = 'ONE-WAY'
            $badge.ToolTip = 'Permanent modification: automatic undo is not available. Reinstall manually or use a Windows System Restore Point.'
        } elseif ([string]$item.MatchStatus -like 'PARTIAL*') {
            $badge.Background = $conv.ConvertFromString($p.BadgeWarnBg)
            $badgeTxt.Foreground = $conv.ConvertFromString($p.BadgeWarnFg)
            $badgeTxt.Text = [string]$item.MatchStatus
            $badge.ToolTip = 'Partial match detected: some registry, service, or script checks differ from Windows defaults.'
        } else {
            $badge.Background = $conv.ConvertFromString($p.BadgeActiveBg)
            $badgeTxt.Foreground = $conv.ConvertFromString($p.BadgeActiveFg)
            $badgeTxt.Text = 'ACTIVE'
            $badge.ToolTip = 'All checks for this modification match its active state and can be restored.'
        }
        $badge.Child = $badgeTxt
        [System.Windows.Controls.Grid]::SetColumn($badge, 1)
        $grid.Children.Add($badge) | Out-Null

        [void]$sync.RestoreItemsStack.Children.Add($card)
        [void]$sync.Restore.RowModels.Add([pscustomobject]@{
            Item      = $item
            Border    = $card
            CheckBox  = $cb
            TitleTb   = $titleTb
            DetailTb  = $null
            RevertTb  = $null
            SourceTag = $srcPill
            SourceTxt = $srcTxt
        })
    }

    Apply-RestoreFilterAndSearch
    Update-RestoreSelectedCountText
}

function Apply-RestoreScanToUi {
    param(
        $Payload,
        [switch]$SyncLegacySelections
    )
    if ($null -eq $sync.Restore -or $null -eq $Payload) { return }
    $sync.Restore.LastPayload = $Payload
    $sync.RestoreDirty = $false

    if ($sync.RestoreTxtSummary) {
        $modLabel = if ($Payload.Counts.Total -eq 1) { 'modification' } else { 'modifications' }
        $sync.RestoreTxtSummary.Text = "$($Payload.Counts.Total) $modLabel detected ($($Payload.Counts.Reversible) reversible)"
    }
    if ($sync.RestoreTxtHeaderSubtitle) {
        $sync.RestoreTxtHeaderSubtitle.Text = "AUTO-DETECT: $($Payload.Counts.Total) active ($($Payload.Counts.Reversible) reversible) | Last Scan: $($Payload.ScannedAt) | Press Refresh to rescan"
    }
    if ($sync.RestoreTxtAdminNote) {
        $sync.RestoreTxtAdminNote.Visibility = if ($Payload.IsAdmin) { 'Collapsed' } else { 'Visible' }
    }

    Rebuild-RestoreItemsUi -Payload $Payload

    # Keep ProTweaks, Enthusiast & Tweaks visible controls synced cleanly when scanned/restored
    if ($sync.InitializedTabs -and $sync.InitializedTabs['ProTweaks'] -and $Payload.ProSnapshot -and (Get-Command Apply-ProTweakStatesToUi -ErrorAction SilentlyContinue)) {
        Apply-ProTweakStatesToUi -StateData $Payload.ProSnapshot
    }
    if ($sync.InitializedTabs -and $sync.InitializedTabs['Enthusiast'] -and $Payload.EnthusiastSnapshot -and (Get-Command Apply-EnthusiastStatesToUi -ErrorAction SilentlyContinue)) {
        Apply-EnthusiastStatesToUi -StateData $Payload.EnthusiastSnapshot
    }

    $activeToggleKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $activeTweakKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $hasStaticDns = $false
    foreach ($it in @($Payload.Items)) {
        if ($it.Source -eq 'Tweaks' -and $it.Kind -eq 'Toggle') {
            $null = $activeToggleKeys.Add([string]$it.Key)
        } elseif ($it.Source -eq 'Tweaks' -and $it.Kind -eq 'Tweak') {
            $null = $activeTweakKeys.Add([string]$it.Key)
        } elseif ($it.Source -eq 'Tweaks' -and $it.Kind -eq 'DNS') {
            $hasStaticDns = $true
        }
    }

    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $syncEntries = @($sync.GetEnumerator())
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    $prevImport = $sync.ImportInProgress
    $sync.ImportInProgress = $true
    try {
        foreach ($entry in $syncEntries) {
            if ($entry.Key -like 'WPFToggle*' -and $entry.Value -is [System.Windows.Controls.CheckBox]) {
                $shouldBeOn = $activeToggleKeys.Contains([string]$entry.Key)
                if ($entry.Value.IsChecked -ne $shouldBeOn) {
                    $entry.Value.IsChecked = $shouldBeOn
                }
            }
        }
        if ($SyncLegacySelections) {
            if ($null -ne $sync.selectedTweaks -and $sync.selectedTweaks.Count -gt 0) {
                $keptTweaks = [System.Collections.Generic.List[string]]::new()
                foreach ($tk in @($sync.selectedTweaks)) {
                    if ($activeTweakKeys.Contains([string]$tk)) {
                        $null = $keptTweaks.Add([string]$tk)
                    }
                }
                if ($keptTweaks.Count -ne $sync.selectedTweaks.Count) {
                    $sync.selectedTweaks = $keptTweaks
                    if (Get-Command Reset-WPFCheckBoxes -ErrorAction SilentlyContinue) {
                        Reset-WPFCheckBoxes -doToggles $false -checkboxfilterpattern "WPFTweak*"
                    }
                }
            }
            if (-not $hasStaticDns -and $null -ne $sync['WPFchangedns'] -and $sync['WPFchangedns'].Items.Count -gt 0) {
                $sync['WPFchangedns'].SelectedIndex = 0
                if ($null -ne $sync['WPFchangedns'].SelectedItem) {
                    $sync['WPFchangedns'].Text = [string]$sync['WPFchangedns'].SelectedItem.Content
                }
            }
            if (Get-Command Update-WinXSelectionSummary -ErrorAction SilentlyContinue) {
                Update-WinXSelectionSummary
            }
        }
    } finally {
        $sync.ImportInProgress = $prevImport
    }

    Update-RestoreTransactionsList
}

function Update-RestoreTheme {
    if ($null -eq $sync.Restore) { return }
    Update-RestoreFilterButtonStyles
    if ($sync.Restore.LastPayload) {
        Rebuild-RestoreItemsUi -Payload $sync.Restore.LastPayload
    }
}

function Invoke-RestoreSystemScan {
    param([switch]$ForceRefresh)
    if ($null -eq $sync.Restore) { return }
    $includePartial = $true
    $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
    $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
    $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }

    Set-RestoreUiBusyState $true
    if ($sync.RestoreTxtSummary) {
        $sync.RestoreTxtSummary.Text = 'Scanning PC changes...'
    }

    Start-WinXJob -Name 'RestoreScan' -Description 'Scanning PC modifications' -QueueIfBusy -Parameters @{
        IncludePartial              = $includePartial
        HagsUserApplied             = $hagsUser
        LargeSystemCacheUserApplied = $lscUser
        TcpTuningUserApplied        = $tcpUser
        ForceRefresh                = [bool]$ForceRefresh
    } -ScriptBlock {
        param($IncludePartial, $HagsUserApplied, $LargeSystemCacheUserApplied, $TcpTuningUserApplied, $ForceRefresh)
        $payload = $null
        $errText = $null
        try {
            Step-WinXJob -Status 'Scanning Tweaks, ProTweaks & Enthusiast changes...' -Percent 25
            $payload = Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied -ForceRefresh:$ForceRefresh
        } catch {
            $errText = $_.Exception.Message
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "System scan failed: $errText"
        } finally {
            Invoke-WPFUIThread -Parameters @{ Payload = $payload; ErrText = $errText } -ScriptBlock {
                param($Payload, $ErrText)
                try {
                    if ($Payload) {
                        Apply-RestoreScanToUi -Payload $Payload
                    } elseif ($ErrText -and $sync.RestoreTxtSummary) {
                        $sync.RestoreTxtSummary.Text = "Scan failed: $ErrText"
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Invoke-RestoreSelectedTransaction {
    if ($null -eq $sync.Restore -or $null -eq $sync.RestoreCboTransactions) { return }
    $sel = $sync.RestoreCboTransactions.SelectedItem
    $txPath = if ($sel -and $sel.Tag) { [string]$sel.Tag } else { '' }
    if ([string]::IsNullOrWhiteSpace($txPath) -or -not (Test-Path -LiteralPath $txPath -PathType Leaf)) {
        Show-WinXMessage -Message 'No transaction snapshot selected. Apply a Tweaks, ProTweaks, or Enthusiast batch first to record a snapshot.' -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
        return
    }
    $txLabel = if ($sel.Content) { [string]$sel.Content } else { [System.IO.Path]::GetFileName($txPath) }
    $confirm = Show-WinXMessage -Message "Rollback exact pre-apply registry and service states from:`n$txLabel" -Title 'WinX Transaction Rollback' -Button 'YesNo' -Icon 'Question'
    if ($confirm -ne 'Yes') { return }

    $includePartial = $true
    $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
    $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
    $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }

    Set-RestoreUiBusyState $true
    Start-WinXJob -Name 'RestoreTransaction' -Description "Rolling back session ($txLabel)" -QueueIfBusy -Parameters @{
        FilePath                    = $txPath
        IncludePartial              = $includePartial
        HagsUserApplied             = $hagsUser
        LargeSystemCacheUserApplied = $lscUser
        TcpTuningUserApplied        = $tcpUser
    } -ScriptBlock {
        param($FilePath, $IncludePartial, $HagsUserApplied, $LargeSystemCacheUserApplied, $TcpTuningUserApplied)
        $txRes = $null
        $payload = $null
        $errText = $null
        try {
            Step-WinXJob -Status 'Restoring pre-apply registry & service snapshot...' -Percent 35
            $txRes = Invoke-WinXTransactionRollback -FilePath $FilePath
            Step-WinXJob -Status 'Refreshing Restore Hub system scan...' -Percent 80
            $payload = Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied -ForceRefresh
        } catch {
            $errText = $_.Exception.Message
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "Transaction rollback failed: $errText"
            try { $payload = Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied -ForceRefresh } catch { }
        } finally {
            Invoke-WPFUIThread -Parameters @{ TxRes = $txRes; Payload = $payload; ErrText = $errText } -ScriptBlock {
                param($TxRes, $Payload, $ErrText)
                try {
                    if ($Payload) {
                        Apply-RestoreScanToUi -Payload $Payload -SyncLegacySelections
                    } else {
                        Update-RestoreTransactionsList
                    }
                    if ($ErrText) {
                        Show-WinXMessage -Message "Rollback encountered an error:`n$ErrText" -Title 'WinX Transaction Rollback' -Button 'OK' -Icon 'Warning' | Out-Null
                    } elseif ($TxRes) {
                        Show-WinXMessage -Message "Session $($TxRes.TransactionId) rolled back: $($TxRes.RestoredCount) setting(s) restored ($($TxRes.ErrorCount) error(s))." -Title 'WinX Transaction Rollback' -Button 'OK' -Icon 'Information' | Out-Null
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Invoke-RestoreCreateManualPoint {
    if ($null -eq $sync.Restore) { return }
    $desc = if ($sync.RestoreTxtPointDesc) { $sync.RestoreTxtPointDesc.Text.Trim() } else { '' }
    if ([string]::IsNullOrWhiteSpace($desc)) { $desc = 'WinX Manual Restore Point' }

    Set-RestoreUiBusyState $true
    Start-WinXJob -Name 'CreateRestorePoint' -Description "Creating manual Windows Restore Point ($desc)" -QueueIfBusy -Parameters @{
        Description = $desc
    } -ScriptBlock {
        param($Description)
        $errText = $null
        $rpData = $null
        try {
            Step-WinXJob -Status "Creating manual Restore Point: $Description..." -Percent 30
            $rpData = Invoke-WinXManualRestorePointWorker -Description $Description
        } catch {
            $errText = $_.Exception.Message
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "Checkpoint-Computer failed: $errText"
            try { $rpData = Get-WindowsRestorePointsData } catch { }
        } finally {
            Invoke-WPFUIThread -Parameters @{ RpData = $rpData; ErrText = $errText; Desc = $Description } -ScriptBlock {
                param($RpData, $ErrText, $Desc)
                $null = $RpData
                try {
                    if ($ErrText) {
                        Show-WinXMessage -Message "Failed to create Restore Point:`n$ErrText`n`nEnsure you run as Administrator and Volume Shadow Copy (vss) is enabled." -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Warning' | Out-Null
                    } else {
                        Show-WinXMessage -Message "Windows System Restore Point created manually:`n`"$Desc`"" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Invoke-RestoreSelectedTweaks {
    if ($null -eq $sync.Restore) { return }
    $selected = @($sync.Restore.RowModels | Where-Object { $_.CheckBox -and $_.CheckBox.IsEnabled -and $_.CheckBox.IsChecked } | ForEach-Object { $_.Item })
    if ($selected.Count -eq 0) {
        Show-WinXMessage -Message 'Select at least one detected tweak to restore.' -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
        return
    }

    $hasPro08 = @($selected | Where-Object { $_.Source -eq 'ProTweaks' -and $_.Key -eq '08' }).Count -gt 0
    $hasEnthBoot = @($selected | Where-Object { $_.Source -eq 'Enthusiast' -and $_.Key -in @('01','02','19') }).Count -gt 0
    $extraWarn = ''
    if ($hasPro08) {
        $extraWarn += "`n`nWARNING: Restoring ProTweaks #08 (VBS / HVCI) will re-enable Hypervisor / Memory Integrity and requires a Windows REBOOT."
    }
    if ($hasEnthBoot) {
        $extraWarn += "`n`nNOTE: Restoring Enthusiast #01/#02 (BCD DynamicTick/TSC) or #19 (Fast Startup) requires a Windows REBOOT to take effect."
    }
    $confirm = Show-WinXMessage -Message "Restore $($selected.Count) selected change(s) to Windows defaults?$extraWarn" -Title 'WinX Restore Hub' -Button 'YesNo' -Icon 'Question'
    if ($confirm -ne 'Yes') { return }

    $includePartial = $true
    $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
    $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
    $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }

    Set-RestoreUiBusyState $true
    Start-WinXJob -Name 'RestoreSelected' -Description "Restoring $($selected.Count) system tweak(s)" -QueueIfBusy -Parameters @{
        SelectedItems               = $selected
        IncludePartial              = $includePartial
        HagsUserApplied             = $hagsUser
        LargeSystemCacheUserApplied = $lscUser
        TcpTuningUserApplied        = $tcpUser
    } -ScriptBlock {
        param($SelectedItems, $IncludePartial, $HagsUserApplied, $LargeSystemCacheUserApplied, $TcpTuningUserApplied)
        $payload = $null
        $errText = $null
        try {
            $payload = Invoke-RestoreSelectedWorker -SelectedItems $SelectedItems -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied
        } catch {
            $errText = $_.Exception.Message
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "Restore selected tweaks failed: $errText"
        } finally {
            Invoke-WPFUIThread -Parameters @{ Payload = $payload; RestoredCount = @($SelectedItems).Count; ErrText = $errText } -ScriptBlock {
                param($Payload, $RestoredCount, $ErrText)
                try {
                    if ($Payload) {
                        if ($sync.ProTweak -and $Payload.Items) {
                            $stillHasHags = @($Payload.Items | Where-Object { $_.Source -eq 'ProTweaks' -and $_.Key -eq '10' }).Count -gt 0
                            if (-not $stillHasHags) { $sync.ProTweak.HagsUserApplied = $false }
                            $stillHasLsc = @($Payload.Items | Where-Object { $_.Source -eq 'ProTweaks' -and $_.Key -eq '19' }).Count -gt 0
                            if (-not $stillHasLsc) { $sync.ProTweak.LargeSystemCacheUserApplied = $false }
                        }
                        if ($sync.Enthusiast -and $Payload.Items) {
                            $stillHasTcp = @($Payload.Items | Where-Object { $_.Source -eq 'Enthusiast' -and $_.Key -eq '12' }).Count -gt 0
                            if (-not $stillHasTcp) { $sync.Enthusiast.TcpTuningUserApplied = $false }
                        }
                        Apply-RestoreScanToUi -Payload $Payload -SyncLegacySelections
                    }
                    if ($ErrText) {
                        Show-WinXMessage -Message "Restore completed with an error:`n$ErrText" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Warning' | Out-Null
                    } else {
                        Show-WinXMessage -Message "$RestoredCount item(s) restored and system scan results refreshed." -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Invoke-RestoreImportRegOrScript {
    if ($null -eq $sync.Restore) { return }
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = 'Select .reg Snapshot or Revert_To_Default.ps1'
    $dlg.Filter = 'Registry Backup / Revert Script (*.reg;*.ps1)|*.reg;*.ps1|Registry File (*.reg)|*.reg|PowerShell Revert Script (*.ps1)|*.ps1'
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (Test-Path -LiteralPath $desktop) { $dlg.InitialDirectory = $desktop }
    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true) { return }

    $picked = $dlg.FileName
    $confirm = Show-WinXMessage -Message "Apply backup from the following file?`n$picked`n`nIf this is Revert_To_Default.ps1, all .reg files in that folder will be imported." -Title 'WinX Restore Hub' -Button 'YesNo' -Icon 'Warning'
    if ($confirm -ne 'Yes') { return }

    $includePartial = $true
    $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
    $lscUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
    $tcpUser = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }

    Set-RestoreUiBusyState $true
    Start-WinXJob -Name 'ImportRegSnapshot' -Description 'Importing registry snapshot' -QueueIfBusy -Parameters @{
        SelectedPath                = $picked
        IncludePartial              = $includePartial
        HagsUserApplied             = $hagsUser
        LargeSystemCacheUserApplied = $lscUser
        TcpTuningUserApplied        = $tcpUser
    } -ScriptBlock {
        param($SelectedPath, $IncludePartial, $HagsUserApplied, $LargeSystemCacheUserApplied, $TcpTuningUserApplied)
        $errText = $null
        $payload = $null
        try {
            $payload = Invoke-RestoreRegBackupWorker -SelectedPath $SelectedPath -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied
        } catch {
            $errText = $_.Exception.Message
            try {
                $payload = Get-WinXRestoreScanPayload -IncludePartial:$IncludePartial -HagsUserApplied:$HagsUserApplied -LargeSystemCacheUserApplied:$LargeSystemCacheUserApplied -TcpTuningUserApplied:$TcpTuningUserApplied
            } catch { }
        } finally {
            Invoke-WPFUIThread -Parameters @{ Payload = $payload; ErrText = $errText; FilePath = $SelectedPath } -ScriptBlock {
                param($Payload, $ErrText, $FilePath)
                try {
                    if ($Payload) { Apply-RestoreScanToUi -Payload $Payload -SyncLegacySelections }
                    if ($ErrText) {
                        Show-WinXMessage -Message "Failed to import snapshot:`n$ErrText" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Warning' | Out-Null
                    } else {
                        Show-WinXMessage -Message "Registry snapshot applied and system rescanned:`n$FilePath" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Invoke-RestoreExportRegSnapshot {
    if ($null -eq $sync.Restore) { return }
    Set-RestoreUiBusyState $true
    Start-WinXJob -Name 'ExportRegSnapshot' -Description 'Exporting Registry Snapshot to Desktop' -QueueIfBusy -ScriptBlock {
        $res = $null
        $errText = $null
        try {
            Step-WinXJob -Status 'Scanning hardware & exporting Registry Hives to Desktop...' -Percent 40
            $dyn = Get-ProTweakDynamicHardwareData
            $res = Invoke-ProTweakBackupRegSnapshot -PciDevices $dyn.PciDevices -UsbDevices $dyn.UsbDevices -NicDevices $dyn.NicDevices
        } catch {
            $errText = $_.Exception.Message
            Write-WinXLog -Level 'ERROR' -Component 'Restore' -Message "Export registry snapshot failed: $errText"
        } finally {
            Invoke-WPFUIThread -Parameters @{ Res = $res; ErrText = $errText } -ScriptBlock {
                param($Res, $ErrText)
                try {
                    if ($ErrText) {
                        Show-WinXMessage -Message "Failed to export registry snapshot:`n$ErrText" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Warning' | Out-Null
                    } elseif ($Res -and $Res.BackupDir) {
                        Show-WinXMessage -Message "Registry snapshot ($($Res.ExportedCount) hives) & Revert_To_Default.ps1 created at:`n$($Res.BackupDir)" -Title 'WinX Restore Hub' -Button 'OK' -Icon 'Information' | Out-Null
                    }
                } finally {
                    Set-RestoreUiBusyState $false
                }
            }
        }
    }
}

function Initialize-WinXRestore {
    param([switch]$SkipAutoScan)
    if ($null -eq $sync.RestoreItemsStack) { return }
    if ($sync.Restore) {
        Update-RestoreFilterButtonStyles
        return
    }

    $sync.Restore = [PSCustomObject]@{
        BrushConverter   = [System.Windows.Media.BrushConverter]::new()
        ActiveFilter     = 'All'
        RowModels        = [System.Collections.ArrayList]::new()
        LastPayload      = $null
        TransactionItems = @()
        IsBusy           = $false
    }

    if ($sync.RestoreBtnScan) {
        $sync.RestoreBtnScan.Add_Click({ Invoke-RestoreSystemScan -ForceRefresh })
    }
    if ($sync.RestoreBtnRefreshStrip) {
        $sync.RestoreBtnRefreshStrip.Add_Click({ Invoke-RestoreSystemScan -ForceRefresh })
    }
    if ($sync.RestoreBtnSelectAll) {
        $sync.RestoreBtnSelectAll.Add_Click({
            foreach ($row in $sync.Restore.RowModels) {
                if ($row.Border.Visibility -eq 'Visible' -and $row.CheckBox.IsEnabled) {
                    $row.CheckBox.IsChecked = $true
                }
            }
            Update-RestoreSelectedCountText
        })
    }
    if ($sync.RestoreBtnDeselectAll) {
        $sync.RestoreBtnDeselectAll.Add_Click({
            foreach ($row in $sync.Restore.RowModels) {
                if ($row.CheckBox.IsEnabled) { $row.CheckBox.IsChecked = $false }
            }
            Update-RestoreSelectedCountText
        })
    }
    if ($sync.RestoreBtnRestoreSelected) {
        $sync.RestoreBtnRestoreSelected.Add_Click({ Invoke-RestoreSelectedTweaks })
    }
    if ($sync.RestoreBtnCreatePoint) {
        $sync.RestoreBtnCreatePoint.Add_Click({ Invoke-RestoreCreateManualPoint })
    }
    if ($sync.RestoreBtnBackupReg) {
        $sync.RestoreBtnBackupReg.Add_Click({ Invoke-RestoreExportRegSnapshot })
    }
    if ($sync.RestoreBtnImportRegBackup) {
        $sync.RestoreBtnImportRegBackup.Add_Click({ Invoke-RestoreImportRegOrScript })
    }
    if ($sync.RestoreBtnRollbackTx) {
        $sync.RestoreBtnRollbackTx.Add_Click({ Invoke-RestoreSelectedTransaction })
    }

    if ($sync.RestoreBtnFilterAll) {
        $sync.RestoreBtnFilterAll.Add_Click({ $sync.Restore.ActiveFilter = 'All'; Update-RestoreFilterButtonStyles; Apply-RestoreFilterAndSearch })
    }
    if ($sync.RestoreBtnFilterLegacy) {
        $sync.RestoreBtnFilterLegacy.Add_Click({ $sync.Restore.ActiveFilter = 'Tweaks'; Update-RestoreFilterButtonStyles; Apply-RestoreFilterAndSearch })
    }
    if ($sync.RestoreBtnFilterPro) {
        $sync.RestoreBtnFilterPro.Add_Click({ $sync.Restore.ActiveFilter = 'ProTweaks'; Update-RestoreFilterButtonStyles; Apply-RestoreFilterAndSearch })
    }
    if ($sync.RestoreBtnFilterEnthusiast) {
        $sync.RestoreBtnFilterEnthusiast.Add_Click({ $sync.Restore.ActiveFilter = 'Enthusiast'; Update-RestoreFilterButtonStyles; Apply-RestoreFilterAndSearch })
    }
    if ($sync.RestoreTxtSearch) {
        $sync.RestoreTxtSearch.Add_TextChanged({ Apply-RestoreFilterAndSearch })
    }

    Update-RestoreFilterButtonStyles
    Update-RestoreTransactionsList
    if (-not $SkipAutoScan) {
        Invoke-RestoreSystemScan
    }
}
