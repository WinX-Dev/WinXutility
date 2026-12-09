function Test-WinXFullProfileBusy {
    if ($sync.ActiveJob) {
        return "Another operation ('$($sync.ActiveJob)') is currently running."
    }
    if ($sync.ProTweak -and $sync.ProTweak.IsBusy) {
        return "ProTweaks is currently busy scanning or applying changes."
    }
    if ($sync.Enthusiast -and $sync.Enthusiast.IsBusy) {
        return "Enthusiast is currently busy scanning or applying changes."
    }
    if ($sync.Cleaner -and $sync.Cleaner.IsExecuting) {
        return "Cleaner is currently executing a cleanup run."
    }
    if ($sync.Restore -and $sync.Restore.IsBusy) {
        return "Restore Hub is currently busy scanning or restoring."
    }
    return $null
}

function Ensure-WinXFullProfileWorkspaces {
    $newlyInitialized = @{
        Tweaks     = $false
        ProTweaks  = $false
        Enthusiast = $false
        Cleaner    = $false
    }
    foreach ($tabName in @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner")) {
        if (-not ($sync.InitializedTabs -and $sync.InitializedTabs[$tabName])) {
            $newlyInitialized[$tabName] = $true
            Initialize-WinXTabContent -TabName $tabName
        }
    }
    return $newlyInitialized
}

function Export-WinXFullSuiteProfile {
    $busyReason = Test-WinXFullProfileBusy
    if ($busyReason) {
        Show-WinXMessage -Message "$busyReason Wait for it to finish before exporting your Full Suite Profile." -Title "Export Full Profile" -Button "OK" -Icon "Warning" | Out-Null
        return
    }

    $null = Ensure-WinXFullProfileWorkspaces

    $dlg = New-Object Microsoft.Win32.SaveFileDialog
    $dlg.Title = "WinX Utility - Export Full Suite Profile"
    $dlg.Filter = "JSON Profile (*.json)|*.json"
    $dlg.FileName = "winx-full-profile.json"
    $dlg.InitialDirectory = if ($sync.saveUiDir -and (Test-Path -LiteralPath $sync.saveUiDir)) {
        [string]$sync.saveUiDir
    } else {
        [Environment]::GetFolderPath("Desktop")
    }

    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true -or [string]::IsNullOrWhiteSpace($dlg.FileName)) { return }

    try {
        $liveKeys = @()
        try {
            if (Get-Command Invoke-WinXCurrentSystem -ErrorAction SilentlyContinue) {
                $liveKeys = @(Invoke-WinXCurrentSystem -CheckBox "tweaks" -BypassToggleStatusCache)
            }
        } catch {
            Write-WinXLog -Level "WARN" -Component "FullProfile" -Message "Live Tweaks scan warning during export: $($_.Exception.Message)"
        }
        $liveTweaks = @($liveKeys | Where-Object { $_ -like "WPFTweaks*" })
        $liveToggles = @($liveKeys | Where-Object { $_ -like "WPFToggle*" })
        $selectedTweaksList = @(@(@($sync.selectedTweaks) + $liveTweaks) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ } | Select-Object -Unique)
        $selectedTogglesList = @(@(@($sync.selectedToggles) + $liveToggles) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ } | Select-Object -Unique)

        $proLiveState = $null
        try {
            $hagsFlag = ($sync.ProTweak -and [bool]$sync.ProTweak.HagsUserApplied)
            $lscFlag = ($sync.ProTweak -and [bool]$sync.ProTweak.LargeSystemCacheUserApplied)
            if (Get-Command Get-ProTweakAllStatesData -ErrorAction SilentlyContinue) {
                $proLiveState = Get-ProTweakAllStatesData -HagsUserApplied $hagsFlag -ForceRefresh -LargeSystemCacheUserApplied $lscFlag
            }
        } catch {
            Write-WinXLog -Level "WARN" -Component "FullProfile" -Message "Live ProTweaks scan warning during export: $($_.Exception.Message)"
        }
        $proSelectedList = [System.Collections.Generic.List[string]]::new()
        if ($sync.ProTweak -and $sync.ProTweak.Metadata) {
            foreach ($id in $sync.ProTweak.Metadata.Keys) {
                $isLive = ($null -ne $proLiveState -and $proLiveState.States.Contains($id) -and [bool]$proLiveState.States[$id])
                $isChecked = ($sync["ProChkTweak$id"] -and [bool]$sync["ProChkTweak$id"].IsChecked)
                if ($isLive -or $isChecked) {
                    $proSelectedList.Add([string]$id)
                }
            }
        }
        $proSelectedIds = @($proSelectedList)
        $selWin32 = if ($proLiveState -and $proLiveState.States.Contains("02") -and [bool]$proLiveState.States["02"] -and $null -ne $proLiveState.PSObject.Properties["Win32Val"] -and $null -ne $proLiveState.Win32Val) {
            "0x$("{0:X2}" -f [int]$proLiveState.Win32Val)"
        } elseif ($sync.ProCmbWin32Priority -and $sync.ProCmbWin32Priority.SelectedItem -and $sync.ProCmbWin32Priority.SelectedItem.Tag) {
            [string]$sync.ProCmbWin32Priority.SelectedItem.Tag
        } else {
            "0x26"
        }
        $hagsDisabled = if ($proLiveState -and $proLiveState.States.Contains("10") -and [bool]$proLiveState.States["10"]) {
            ($proLiveState.Details["10"] -match '=\s*1\b')
        } elseif ($sync.ProRbHagsDisabled) {
            [bool]$sync.ProRbHagsDisabled.IsChecked
        } else {
            $false
        }

        $enthLiveState = $null
        try {
            $tcpFlag = ($sync.Enthusiast -and [bool]$sync.Enthusiast.TcpTuningUserApplied)
            if (Get-Command Get-EnthusiastAllStatesData -ErrorAction SilentlyContinue) {
                $enthLiveState = Get-EnthusiastAllStatesData -ForceRefresh -TcpTuningUserApplied $tcpFlag
            }
        } catch {
            Write-WinXLog -Level "WARN" -Component "FullProfile" -Message "Live Enthusiast scan warning during export: $($_.Exception.Message)"
        }
        $enthSelectedList = [System.Collections.Generic.List[string]]::new()
        if ($sync.Enthusiast -and $sync.Enthusiast.Metadata) {
            foreach ($id in $sync.Enthusiast.Metadata.Keys) {
                $isLive = ($null -ne $enthLiveState -and $enthLiveState.States.Contains($id) -and [bool]$enthLiveState.States[$id])
                $isChecked = ($sync["EnthChkTweak$id"] -and [bool]$sync["EnthChkTweak$id"].IsChecked)
                if ($isLive -or $isChecked) {
                    $enthSelectedList.Add([string]$id)
                }
            }
        }
        $enthSelectedIds = @($enthSelectedList)

        $cleanEnabledIds = @()
        if ($sync.Cleaner -and $sync.Cleaner.ModuleCheckboxes) {
            $cleanEnabledIds = @($sync.Cleaner.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true } | ForEach-Object { [string]$_.Module.Id })
        }

        $prefTheme = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { "Auto" }
        $prefScale = if ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) {
            [math]::Round([double]$sync.FontScaleFactor, 2)
        } else {
            1.0
        }

        $payload = [ordered]@{
            profile    = "WinX-Full-Suite"
            version    = 1
            exportedAt = (Get-Date).ToUniversalTime().ToString("o")
            appVersion = [string]$sync.version
            ui = [ordered]@{
                theme     = $prefTheme
                fontScale = $prefScale
            }
            tweaks = [ordered]@{
                selectedTweaks  = @($selectedTweaksList)
                selectedToggles = @($selectedTogglesList)
            }
            proTweaks = [ordered]@{
                selectedIds   = @($proSelectedIds)
                win32Priority = $selWin32
                hagsDisabled  = $hagsDisabled
            }
            enthusiast = [ordered]@{
                selectedIds = @($enthSelectedIds)
            }
            cleaner = [ordered]@{
                enabledModuleIds = @($cleanEnabledIds)
            }
        }

        $json = $payload | ConvertTo-Json -Depth 6
        [System.IO.File]::WriteAllText($dlg.FileName, $json, [System.Text.UTF8Encoding]::new($false))

        $summaryMsg = "Exported Full Suite Profile:`n" +
            "- UI: Theme=$prefTheme, Font Scale=$([math]::Round($prefScale * 100))%`n" +
            "- Tweaks: $($selectedTweaksList.Count) tweak(s), $($selectedTogglesList.Count) toggle(s)`n" +
            "- ProTweaks: $($proSelectedIds.Count) selected`n" +
            "- Enthusiast: $($enthSelectedIds.Count) selected`n" +
            "- Cleaner: $($cleanEnabledIds.Count) module(s)`n`nSaved to: $($dlg.FileName)"

        Write-WinXLog -Component "FullProfile" -Message "Exported Full Suite Profile to '$($dlg.FileName)' (Tweaks=$($selectedTweaksList.Count), Toggles=$($selectedTogglesList.Count), Pro=$($proSelectedIds.Count), Enthusiast=$($enthSelectedIds.Count), Cleaner=$($cleanEnabledIds.Count))."
        Show-WinXMessage -Message $summaryMsg -Title "Full Suite Profile Exported" -Button "OK" -Icon "Information" | Out-Null
    } catch {
        $err = "Failed to export Full Suite Profile: $($_.Exception.Message)"
        Write-WinXLog -Level "ERROR" -Component "FullProfile" -Message $err
        Show-WinXMessage -Message $err -Title "Export Full Profile Error" -Button "OK" -Icon "Error" | Out-Null
    }
}

function Import-WinXFullSuiteProfile {
    $busyReason = Test-WinXFullProfileBusy
    if ($busyReason) {
        Show-WinXMessage -Message "$busyReason Wait for it to finish before importing your Full Suite Profile." -Title "Import Full Profile" -Button "OK" -Icon "Warning" | Out-Null
        return
    }

    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = "WinX Utility - Import Full Suite Profile"
    $dlg.Filter = "JSON Profile (*.json)|*.json"
    $dlg.InitialDirectory = if ($sync.saveUiDir -and (Test-Path -LiteralPath $sync.saveUiDir)) {
        [string]$sync.saveUiDir
    } else {
        [Environment]::GetFolderPath("Desktop")
    }

    $ok = if (Test-WinXUIAlive) { $dlg.ShowDialog($sync.Form) } else { $dlg.ShowDialog() }
    if ($ok -ne $true -or [string]::IsNullOrWhiteSpace($dlg.FileName)) { return }

    try {
        $raw = [System.IO.File]::ReadAllText($dlg.FileName, [System.Text.Encoding]::UTF8)
        $data = $raw | ConvertFrom-Json -ErrorAction Stop

        $hasSuiteShape = ($null -ne $data.PSObject.Properties["profile"] -and [string]$data.profile -eq "WinX-Full-Suite") -or
            ($null -ne $data.PSObject.Properties["ui"]) -or
            ($null -ne $data.PSObject.Properties["tweaks"]) -or
            ($null -ne $data.PSObject.Properties["proTweaks"]) -or
            ($null -ne $data.PSObject.Properties["enthusiast"]) -or
            ($null -ne $data.PSObject.Properties["cleaner"])

        if (-not $hasSuiteShape) {
            Show-WinXMessage -Message "The selected JSON file is not a valid WinX Full Suite Profile." -Title "Invalid Full Profile" -Button "OK" -Icon "Warning" | Out-Null
            return
        }

        $newlyInitialized = Ensure-WinXFullProfileWorkspaces

        # 1. Restore UI preferences (Theme + Font Scale) and persist to SaveUi
        if ($null -ne $data.PSObject.Properties["ui"] -and $null -ne $data.ui) {
            $sync.LoadingUiPreferences = $true
            try {
                $importedScale = $null
                if ($null -ne $data.ui.PSObject.Properties["fontScale"] -and $null -ne $data.ui.fontScale) {
                    $parsedScale = ConvertTo-WinXInvariantDouble -Value $data.ui.fontScale -Default ([double]::NaN)
                    if (-not [double]::IsNaN($parsedScale)) {
                        $importedScale = [math]::Round([math]::Max(0.75, [math]::Min(2.0, $parsedScale)), 2)
                        $sync.FontScaleFactor = $importedScale
                    }
                }
                if ($null -ne $data.ui.PSObject.Properties["theme"] -and [string]$data.ui.theme -in @("Auto", "Dark", "Light")) {
                    Invoke-WinXThemeChange -theme ([string]$data.ui.theme)
                }
                if ($null -ne $importedScale) {
                    if ($null -ne $sync.FontScalingSlider) {
                        $sync.FontScalingSlider.Value = $importedScale
                    }
                    Invoke-WinXFontScaling -ScaleFactor $importedScale -SkipSave
                }
            } finally {
                $sync.LoadingUiPreferences = $false
            }
            Save-WinXUiPreferences -CaptureWindow | Out-Null
        }

        # 2. Restore Tweaks & Toggles
        $importedTweakCount = 0
        $importedToggleCount = 0
        if ($null -ne $data.PSObject.Properties["tweaks"] -and $null -ne $data.tweaks) {
            $tweakKeys = if ($null -ne $data.tweaks.PSObject.Properties["selectedTweaks"]) {
                @($data.tweaks.selectedTweaks | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
            } else { @() }
            $toggleKeys = if ($null -ne $data.tweaks.PSObject.Properties["selectedToggles"]) {
                @($data.tweaks.selectedToggles | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
            } else { @() }

            $flatKeys = @($tweakKeys + $toggleKeys)
            if ($flatKeys.Count -gt 0) {
                $null = Update-WinXSelections -flatJson $flatKeys -Replace -SkipUnknown
            } else {
                $sync.selectedTweaks = [System.Collections.Generic.List[string]]::new()
                $sync.selectedToggles = [System.Collections.Generic.List[string]]::new()
            }

            if ($sync.Form) {
                $sync.ImportInProgress = $true
                try {
                    Reset-WPFCheckBoxes -doToggles $true
                } finally {
                    $sync.ImportInProgress = $false
                }
                if ($sync.selectedToggles.Count -gt 0) {
                    Invoke-WPFToggleSelections
                }
            }
            $importedTweakCount = @($sync.selectedTweaks).Count
            $importedToggleCount = @($sync.selectedToggles).Count
        }

        # 3. Restore ProTweaks (guard against initial async hardware/state scan overwriting imported choices)
        $importedProCount = 0
        if ($null -ne $data.PSObject.Properties["proTweaks"] -and $null -ne $data.proTweaks) {
            $hasWin32 = ($null -ne $data.proTweaks.PSObject.Properties["win32Priority"] -and -not [string]::IsNullOrWhiteSpace([string]$data.proTweaks.win32Priority))
            $wantTag = if ($hasWin32) { [string]$data.proTweaks.win32Priority } else { "0x26" }
            if ($hasWin32 -and $sync.ProCmbWin32Priority) {
                for ($idx = 0; $idx -lt $sync.ProCmbWin32Priority.Items.Count; $idx++) {
                    if ([string]$sync.ProCmbWin32Priority.Items[$idx].Tag -eq $wantTag) {
                        $sync.ProCmbWin32Priority.SelectedIndex = $idx
                        break
                    }
                }
            }
            $hasHags = ($null -ne $data.proTweaks.PSObject.Properties["hagsDisabled"])
            $wantHags = if ($hasHags) { [bool]$data.proTweaks.hagsDisabled } else { $false }
            if ($hasHags) {
                if ($wantHags) {
                    if ($sync.ProRbHagsDisabled) { $sync.ProRbHagsDisabled.IsChecked = $true }
                } else {
                    if ($sync.ProRbHagsEnabled) { $sync.ProRbHagsEnabled.IsChecked = $true }
                }
            }
            $proIds = if ($null -ne $data.proTweaks.PSObject.Properties["selectedIds"]) {
                @($data.proTweaks.selectedIds | ForEach-Object { [string]$_ })
            } else { @() }
            $proNums = @($proIds | ForEach-Object { $n = 0; if ([int]::TryParse($_, [ref]$n)) { $n } })
            $proScanQueued = [bool]$newlyInitialized["ProTweaks"] -or
                ($sync.ActiveJob -like "ProTweaks*") -or
                (@($sync.JobQueue | Where-Object { $_.Name -like "ProTweaks*" }).Count -gt 0)
            if ($proScanQueued -and $sync.ProTweak) {
                $sync.ProTweak.PendingImportProfile = @{
                    Nums          = @($proNums)
                    HasWin32      = $hasWin32
                    Win32Priority = $wantTag
                    HasHags       = $hasHags
                    HagsDisabled  = $wantHags
                    PresetLabel   = "Imported Full Profile"
                }
            }
            Apply-ProTweakPresetNumbers -Numbers $proNums -PresetName "Imported Full Profile"
            $importedProCount = $proNums.Count
        }

        # 4. Restore Enthusiast (guard against initial async audit overwriting imported choices)
        $importedEnthCount = 0
        if ($null -ne $data.PSObject.Properties["enthusiast"] -and $null -ne $data.enthusiast) {
            $enthIds = if ($null -ne $data.enthusiast.PSObject.Properties["selectedIds"]) {
                @($data.enthusiast.selectedIds | ForEach-Object { [string]$_ })
            } else { @() }
            $enthNums = @($enthIds | ForEach-Object { $n = 0; if ([int]::TryParse($_, [ref]$n)) { $n } })
            $enthScanQueued = [bool]$newlyInitialized["Enthusiast"] -or
                ($sync.ActiveJob -like "Enthusiast*") -or
                (@($sync.JobQueue | Where-Object { $_.Name -like "Enthusiast*" }).Count -gt 0)
            if ($enthScanQueued -and $sync.Enthusiast) {
                $sync.Enthusiast.PendingImportProfile = @{
                    Nums        = @($enthNums)
                    PresetLabel = "Imported Full Profile"
                }
            }
            Apply-EnthusiastPresetNumbers -Numbers $enthNums -PresetName "Imported Full Profile"
            $importedEnthCount = $enthNums.Count
        }

        # 5. Restore Cleaner (guard against initial async Cleaner scan overwriting selection)
        $importedCleanCount = 0
        if ($null -ne $data.PSObject.Properties["cleaner"] -and $null -ne $data.cleaner) {
            $cleanIds = if ($null -ne $data.cleaner.PSObject.Properties["enabledModuleIds"]) {
                @($data.cleaner.enabledModuleIds | ForEach-Object { [string]$_ })
            } else { @() }
            $cleanerScanQueued = [bool]$newlyInitialized["Cleaner"] -or
                ($sync.ActiveJob -like "Cleaner*") -or
                (@($sync.JobQueue | Where-Object { $_.Name -like "Cleaner*" }).Count -gt 0)
            if ($cleanerScanQueued -and $sync.Cleaner) {
                $sync.Cleaner.PendingImportModuleIds = @($cleanIds)
            }
            Apply-CleanerProfileModuleIds -ModuleIds $cleanIds -SourceLabel ([System.IO.Path]::GetFileName($dlg.FileName))
            $importedCleanCount = $cleanIds.Count
        }

        $doneMsg = "Imported Full Suite Profile:`n" +
            "- UI: Theme=$($sync.preferences.theme), Font Scale=$([math]::Round($sync.FontScaleFactor * 100))%`n" +
            "- Tweaks: $importedTweakCount tweak(s), $importedToggleCount toggle(s)`n" +
            "- ProTweaks: $importedProCount selected`n" +
            "- Enthusiast: $importedEnthCount selected`n" +
            "- Cleaner: $importedCleanCount module(s)"

        Write-WinXLog -Component "FullProfile" -Message "Imported Full Suite Profile from '$($dlg.FileName)'."
        Show-WinXMessage -Message $doneMsg -Title "Full Suite Profile Imported" -Button "OK" -Icon "Information" | Out-Null
    } catch {
        $err = "Failed to import Full Suite Profile: $($_.Exception.Message)"
        Write-WinXLog -Level "ERROR" -Component "FullProfile" -Message $err
        Show-WinXMessage -Message $err -Title "Import Full Profile Error" -Button "OK" -Icon "Error" | Out-Null
    }
}

function Import-WinXFullSuiteProfileHeadless {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Full Suite Profile file was not found: $Path"
    }

    $raw = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $data = $raw | ConvertFrom-Json -ErrorAction Stop

    $hasSuiteShape = ($null -ne $data.PSObject.Properties["profile"] -and [string]$data.profile -eq "WinX-Full-Suite") -or
        ($null -ne $data.PSObject.Properties["ui"]) -or
        ($null -ne $data.PSObject.Properties["tweaks"]) -or
        ($null -ne $data.PSObject.Properties["proTweaks"]) -or
        ($null -ne $data.PSObject.Properties["enthusiast"]) -or
        ($null -ne $data.PSObject.Properties["cleaner"])

    if (-not $hasSuiteShape) {
        throw "The JSON file '$Path' is not a valid WinX Full Suite Profile."
    }

    if ($null -eq $sync.HeadlessPlan) {
        $sync.HeadlessPlan = @{
            ProIds           = @()
            Win32Priority    = "0x26"
            HagsDisabled     = $null
            EnthusiastIds    = @()
            CleanerModuleIds = @()
        }
    }

    if ($null -ne $data.PSObject.Properties["tweaks"] -and $null -ne $data.tweaks) {
        $tweakKeys = if ($null -ne $data.tweaks.PSObject.Properties["selectedTweaks"]) {
            @($data.tweaks.selectedTweaks | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
        } else { @() }
        $toggleKeys = if ($null -ne $data.tweaks.PSObject.Properties["selectedToggles"]) {
            @($data.tweaks.selectedToggles | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
        } else { @() }
        $flatKeys = @($tweakKeys + $toggleKeys)
        if ($flatKeys.Count -gt 0) {
            $skipped = @(Update-WinXSelections -flatJson $flatKeys -Replace -SkipUnknown)
            if ($skipped.Count -gt 0) {
                Write-WinXLog -Level "WARN" -Component "FullProfile" -Message "Full Profile skipped $($skipped.Count) unknown Tweaks entry(s): $($skipped -join ', ')"
            }
        }
    }

    if ($null -ne $data.PSObject.Properties["proTweaks"] -and $null -ne $data.proTweaks) {
        if ($null -ne $data.proTweaks.PSObject.Properties["selectedIds"]) {
            $sync.HeadlessPlan.ProIds = @(
                $data.proTweaks.selectedIds |
                    ForEach-Object { $n = 0; if ([int]::TryParse([string]$_, [ref]$n) -and $n -ge 1 -and $n -le 26) { '{0:D2}' -f $n } } |
                    Where-Object { $_ } |
                    Select-Object -Unique
            )
        }
        if ($null -ne $data.proTweaks.PSObject.Properties["win32Priority"] -and -not [string]::IsNullOrWhiteSpace([string]$data.proTweaks.win32Priority)) {
            $sync.HeadlessPlan.Win32Priority = [string]$data.proTweaks.win32Priority
        }
        if ($null -ne $data.proTweaks.PSObject.Properties["hagsDisabled"] -and $null -ne $data.proTweaks.hagsDisabled) {
            $sync.HeadlessPlan.HagsDisabled = [bool]$data.proTweaks.hagsDisabled
        }
    }

    if ($null -ne $data.PSObject.Properties["enthusiast"] -and $null -ne $data.enthusiast -and $null -ne $data.enthusiast.PSObject.Properties["selectedIds"]) {
        $sync.HeadlessPlan.EnthusiastIds = @(
            $data.enthusiast.selectedIds |
                ForEach-Object { $n = 0; if ([int]::TryParse([string]$_, [ref]$n) -and $n -ge 1 -and $n -le 32) { '{0:D2}' -f $n } } |
                Where-Object { $_ } |
                Select-Object -Unique
        )
    }

    if ($null -ne $data.PSObject.Properties["cleaner"] -and $null -ne $data.cleaner -and $null -ne $data.cleaner.PSObject.Properties["enabledModuleIds"]) {
        $sync.HeadlessPlan.CleanerModuleIds = @(
            $data.cleaner.enabledModuleIds |
                Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } |
                ForEach-Object { [string]$_ } |
                Select-Object -Unique
        )
    }
}
