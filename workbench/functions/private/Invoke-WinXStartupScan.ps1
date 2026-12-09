function Set-WinXStartupScanStatus {
    param(
        [string]$StepLabel,
        [double]$Percent = -1
    )

    if (-not (Test-WinXUIAlive)) {
        return
    }

    Invoke-WPFUIThread -Async -Parameters @{
        StepLabel   = $StepLabel
        Percent     = $Percent
        HasStep     = $PSBoundParameters.ContainsKey("StepLabel")
        HasPercent  = ($Percent -ge 0)
    } -ScriptBlock {
        param($StepLabel, $Percent, $HasStep, $HasPercent)

        if ($HasStep -and $null -ne $sync["StartupScanStepText"]) {
            $sync["StartupScanStepText"].Text = $StepLabel
        }

        if ($HasPercent) {
            $targetVal = [Math]::Min([Math]::Max($Percent, 0.0), 100.0)
            if ($null -ne $sync["StartupScanPercentText"]) {
                $sync["StartupScanPercentText"].Text = "$([int][Math]::Round($targetVal))%"
            }
            if ($null -ne $sync["StartupScanProgress"]) {
                $bar = $sync["StartupScanProgress"]
                try {
                    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
                    $anim.From = [double]$bar.Value
                    $anim.To = $targetVal
                    $anim.Duration = [System.Windows.Duration]::new([System.TimeSpan]::FromMilliseconds(240))
                    $ease = New-Object System.Windows.Media.Animation.CubicEase
                    $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
                    $anim.EasingFunction = $ease
                    $anim.FillBehavior = [System.Windows.Media.Animation.FillBehavior]::HoldEnd
                    $bar.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
                } catch {
                    $bar.Value = $targetVal
                }
            }
        }
    }
}

function Complete-WinXStartupScanOverlay {
    if (-not (Test-WinXUIAlive)) {
        $sync.StartupScanInProgress = $false
        $sync.StartupScanCompleted = $true
        return
    }

    if (-not $sync.Form.Dispatcher.CheckAccess()) {
        Invoke-WPFUIThread -ScriptBlock { Complete-WinXStartupScanOverlay }
        return
    }

    if ($sync.StartupScanCompleted) {
        return
    }
    $sync.StartupScanCompleted = $true
    $sync.StartupScanInProgress = $false

    $overlay = $sync["StartupScanOverlay"]
    $bar = $sync["StartupScanProgress"]
    $stepText = $sync["StartupScanStepText"]
    $pctText = $sync["StartupScanPercentText"]

    if ($null -ne $stepText -and [string]::IsNullOrWhiteSpace([string]$stepText.Text)) {
        $stepText.Text = "Restore"
    }
    if ($null -ne $pctText) {
        $pctText.Text = "100%"
    }

    if ($null -eq $overlay) {
        return
    }

    try {
        if ($null -ne $bar) {
            $barAnim = New-Object System.Windows.Media.Animation.DoubleAnimation
            $barAnim.From = [double]$bar.Value
            $barAnim.To = 100.0
            $barAnim.Duration = [System.Windows.Duration]::new([System.TimeSpan]::FromMilliseconds(200))
            $barEase = New-Object System.Windows.Media.Animation.CubicEase
            $barEase.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
            $barAnim.EasingFunction = $barEase
            $barAnim.FillBehavior = [System.Windows.Media.Animation.FillBehavior]::HoldEnd
            $bar.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $barAnim)
        }

        $delayTimer = New-Object System.Windows.Threading.DispatcherTimer
        $delayTimer.Interval = [System.TimeSpan]::FromMilliseconds(180)
        $delayTimer.Add_Tick({
            param($timerSender, $timerArgs)
            $null = $timerArgs
            $timerSender.Stop()

            $targetOverlay = $sync["StartupScanOverlay"]
            if ($null -eq $targetOverlay -or -not (Test-WinXUIAlive)) {
                return
            }

            try {
                $fadeOut = New-Object System.Windows.Media.Animation.DoubleAnimation
                $fadeOut.From = 1.0
                $fadeOut.To = 0.0
                $fadeOut.Duration = [System.Windows.Duration]::new([System.TimeSpan]::FromMilliseconds(420))
                $fadeEase = New-Object System.Windows.Media.Animation.CubicEase
                $fadeEase.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
                $fadeOut.EasingFunction = $fadeEase
                $fadeOut.Add_Completed({
                    $ov = $sync["StartupScanOverlay"]
                    if ($null -ne $ov) {
                        $ov.Visibility = [System.Windows.Visibility]::Collapsed
                        $ov.IsHitTestVisible = $false
                        $ov.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
                        $ov.Opacity = 0.0
                    }
                    if ($sync.Form -and $sync.Form.IsVisible) {
                        $sync.Form.Focus() | Out-Null
                    }
                    Set-WinXTaskbaritem -overlay "logo"
                })
                $targetOverlay.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeOut)
            } catch {
                $targetOverlay.Visibility = [System.Windows.Visibility]::Collapsed
                $targetOverlay.IsHitTestVisible = $false
                $targetOverlay.Opacity = 0.0
            }
        })
        $delayTimer.Start()
    } catch {
        if ($null -ne $bar) { $bar.Value = 100.0 }
        $overlay.Visibility = [System.Windows.Visibility]::Collapsed
        $overlay.IsHitTestVisible = $false
        $overlay.Opacity = 0.0
    }
}

function Start-WinXStartupCompatibilityScan {
    if ($sync.StartupScanStarted) {
        return
    }
    $sync.StartupScanStarted = $true
    $sync.StartupScanInProgress = $true
    $sync.StartupScanCompleted = $false

    if ($null -ne $sync["StartupScanTitle"]) {
        $sync["StartupScanTitle"].Text = "Waiting for Scans Compatibility"
    }
    if ($null -ne $sync["StartupScanStepText"]) {
        $sync["StartupScanStepText"].Text = "Hardware"
    }
    if ($null -ne $sync["StartupScanPercentText"]) {
        $sync["StartupScanPercentText"].Text = "4%"
    }
    if ($null -ne $sync["StartupScanProgress"]) {
        $sync["StartupScanProgress"].Value = 4
    }
    if ($null -ne $sync["StartupScanOverlay"]) {
        $sync["StartupScanOverlay"].Opacity = 1.0
        $sync["StartupScanOverlay"].IsHitTestVisible = $true
        $sync["StartupScanOverlay"].Visibility = [System.Windows.Visibility]::Visible
    }

    $null = Start-WinXJob -Name "Startup Compatibility Scan" -Description "Scanning Hardware, Tweak, ProTweak, Enthusiast, Cleaner, and Restore compatibility" -ScriptBlock {
        $hwData = $null
        $dynHw = $null
        try {
            # Stage 1: Hardware
            Set-WinXStartupScanStatus -StepLabel "Hardware" -Percent 16
            try {
                if (Get-Command Get-WinXEnvironmentProfile -ErrorAction SilentlyContinue) {
                    $null = Get-WinXEnvironmentProfile -ForceRefresh
                }
                if (Get-Command Get-ProTweakDynamicHardwareData -ErrorAction SilentlyContinue) {
                    $dynHw = Get-ProTweakDynamicHardwareData
                }
                if (Get-Command Get-ProTweakHardwareProfileData -ErrorAction SilentlyContinue) {
                    $hwData = Get-ProTweakHardwareProfileData -DynamicHardware $dynHw -ForceRefresh
                }
                if (Get-Command Get-EnthusiastHardwareScanPresetData -ErrorAction SilentlyContinue) {
                    $null = Get-EnthusiastHardwareScanPresetData
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "Hardware stage warning: $($_.Exception.Message)"
            }

            # Stage 2: Tweak
            Set-WinXStartupScanStatus -StepLabel "Tweak" -Percent 32
            try {
                if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
                    Clear-WinXStateCache -Scopes @('LegacyTweaks')
                }
                $detectedTweaksKeys = @()
                if (Get-Command Invoke-WinXCurrentSystem -ErrorAction SilentlyContinue) {
                    $detectedTweaksKeys = @(Invoke-WinXCurrentSystem -CheckBox "tweaks" -BypassToggleStatusCache)
                }
                $foundTweaks = @($detectedTweaksKeys | Where-Object { $_ -like 'WPFTweaks*' } | Select-Object -Unique)
                $foundToggles = @($detectedTweaksKeys | Where-Object { $_ -like 'WPFToggle*' } | Select-Object -Unique)

                Invoke-WPFUIThread -Parameters @{ FoundTweaks = $foundTweaks; FoundToggles = $foundToggles } -ScriptBlock {
                    param($FoundTweaks, $FoundToggles)
                    if (-not ($sync.InitializedTabs -and $sync.InitializedTabs["Tweaks"])) {
                        Initialize-WinXTabContent -TabName "Tweaks" -SkipAutoScan
                    }
                    $sync.TweaksInstalledSnapshot = [ordered]@{
                        Tweaks       = @($FoundTweaks)
                        Toggles      = @($FoundToggles)
                        ScannedAtUtc = [DateTime]::UtcNow
                    }
                    $prevImport = $sync.ImportInProgress
                    $sync.ImportInProgress = $true
                    try {
                        # Keep Tweaks action checkboxes clean on startup while reflecting live Toggle positions
                        $sync.selectedTweaks = [System.Collections.Generic.List[string]]::new()
                        Reset-WPFCheckBoxes -doToggles $false -checkboxfilterpattern "WPFTweak*"
                        $activeToggleSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@($FoundToggles), [StringComparer]::OrdinalIgnoreCase)
                        [System.Threading.Monitor]::Enter($sync.SyncRoot)
                        try {
                            $syncEntries = @($sync.GetEnumerator())
                        } finally {
                            [System.Threading.Monitor]::Exit($sync.SyncRoot)
                        }
                        foreach ($entry in $syncEntries) {
                            if ($entry.Key -like "WPFToggle*" -and $entry.Value -is [System.Windows.Controls.CheckBox]) {
                                $isOn = $activeToggleSet.Contains($entry.Key)
                                if ($entry.Value.IsChecked -ne $isOn) {
                                    $entry.Value.IsChecked = $isOn
                                }
                            }
                        }
                        $sync.ActiveTweaksPreset = ""
                        if (Get-Command Update-WinXTweaksPresetStyles -ErrorAction SilentlyContinue) {
                            Update-WinXTweaksPresetStyles
                        }
                        Update-WinXSelectionSummary
                        if (Get-Command Apply-WinXTweaksCompatibilityToUi -ErrorAction SilentlyContinue) {
                            Apply-WinXTweaksCompatibilityToUi -ForceRefresh
                        }
                    } finally {
                        $sync.ImportInProgress = $prevImport
                    }
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "Tweak stage warning: $($_.Exception.Message)"
            }

            # Stage 3: ProTweak
            Set-WinXStartupScanStatus -StepLabel "ProTweak" -Percent 48
            try {
                if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
                    Clear-WinXStateCache -Scopes @('ProTweaks')
                }
                if ($null -eq $dynHw -and (Get-Command Get-ProTweakDynamicHardwareData -ErrorAction SilentlyContinue)) {
                    $dynHw = Get-ProTweakDynamicHardwareData
                }
                if ($null -eq $hwData -and (Get-Command Get-ProTweakHardwareProfileData -ErrorAction SilentlyContinue)) {
                    $hwData = Get-ProTweakHardwareProfileData -DynamicHardware $dynHw -ForceRefresh
                }
                $proStData = $null
                if (Get-Command Get-ProTweakAllStatesData -ErrorAction SilentlyContinue) {
                    $proStData = Get-ProTweakAllStatesData -DynamicHardware $dynHw -HagsUserApplied $false -ForceRefresh -LargeSystemCacheUserApplied $false
                }

                Invoke-WPFUIThread -Parameters @{ HwData = $hwData; StateData = $proStData } -ScriptBlock {
                    param($HwData, $StateData)
                    if ($null -eq $sync.InitializedTabs) { $sync.InitializedTabs = @{} }
                    if (-not $sync.InitializedTabs["ProTweaks"]) {
                        $sync.InitializedTabs["ProTweaks"] = $true
                        Initialize-WinXProTweak -SkipAutoScan
                    }
                    if ($sync.InitializedTabs["ProTweaks"] -and $sync.ProTweak) {
                        if ($HwData) {
                            Apply-ProTweakHardwareToUi -HwData $HwData
                        }
                        if ($StateData) {
                            Apply-ProTweakStatesToUi -StateData $StateData
                            Invoke-ProTweakLogAuditSummary
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText 'Hardware targets and live tweak states synced.'
                        } else {
                            Set-ProTweakUiBusyState -IsBusy $false -StatusText 'ProTweaks scan completed.'
                        }
                    }
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "ProTweak stage warning: $($_.Exception.Message)"
            }

            # Stage 4: Enthusiast
            Set-WinXStartupScanStatus -StepLabel "Enthusiast" -Percent 64
            try {
                if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
                    Clear-WinXStateCache -Scopes @('Enthusiast')
                }
                $enthStData = $null
                if (Get-Command Get-EnthusiastAllStatesData -ErrorAction SilentlyContinue) {
                    $enthStData = Get-EnthusiastAllStatesData -ForceRefresh -TcpTuningUserApplied $false
                }

                Invoke-WPFUIThread -Parameters @{ StateData = $enthStData } -ScriptBlock {
                    param($StateData)
                    if ($null -eq $sync.InitializedTabs) { $sync.InitializedTabs = @{} }
                    if (-not $sync.InitializedTabs["Enthusiast"]) {
                        $sync.InitializedTabs["Enthusiast"] = $true
                        Initialize-WinXEnthusiast -SkipAutoScan
                    }
                    if ($sync.InitializedTabs["Enthusiast"] -and $sync.Enthusiast) {
                        if ($StateData) {
                            Apply-EnthusiastStatesToUi -StateData $StateData
                        }
                        Set-EnthusiastUiBusyState -IsBusy $false -StatusText 'All 32 Enthusiast states synced. All options are safe & reversible via Restore Hub.'
                    }
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "Enthusiast stage warning: $($_.Exception.Message)"
            }

            # Stage 5: Cleaner
            Set-WinXStartupScanStatus -StepLabel "Cleaner" -Percent 80
            try {
                $cleanCatalog = @(Get-CleanerModulesCatalog | ForEach-Object { @{ Id = $_.Id; Estimated = $_.Estimated } })
                $cleanScanMap = @{}
                foreach ($modItem in $cleanCatalog) {
                    $cleanScanMap[$modItem.Id] = Get-CleanerModuleLiveStatus -Mod $modItem
                }

                Invoke-WPFUIThread -Parameters @{ ScanMap = $cleanScanMap } -ScriptBlock {
                    param($ScanMap)
                    if ($null -eq $sync.InitializedTabs) { $sync.InitializedTabs = @{} }
                    if (-not $sync.InitializedTabs["Cleaner"]) {
                        $sync.InitializedTabs["Cleaner"] = $true
                        Initialize-WinXCleaner -SkipAutoScan
                    }
                    if ($sync.InitializedTabs["Cleaner"] -and $sync.Cleaner) {
                        if ($ScanMap -and $ScanMap.Count -gt 0) {
                            Apply-CleanerScanResultsToUi -ScanMap $ScanMap -PreserveSelection:$true
                        }
                        $sync.Cleaner.ActivePresetId = ''
                        if ($null -ne $sync.CleanTxtPresetDesc) {
                            $sync.CleanTxtPresetDesc.Text = 'Choose a preset or enable cleanup modules on the right.'
                        }
                        Update-CleanerPresetButtonsStyle
                        if ($null -ne $sync.CleanBtnRescan) { $sync.CleanBtnRescan.IsEnabled = $true }
                        if ($null -ne $sync.CleanBtnSelectAll) { $sync.CleanBtnSelectAll.IsEnabled = $true }
                        if ($null -ne $sync.CleanBtnDeselectAll) { $sync.CleanBtnDeselectAll.IsEnabled = $true }
                        Update-CleanerSelectionStats
                    }
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "Cleaner stage warning: $($_.Exception.Message)"
            }

            # Stage 6: Restore
            Set-WinXStartupScanStatus -StepLabel "Restore" -Percent 94
            try {
                $restorePayload = $null
                if (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue) {
                    $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:$false -LargeSystemCacheUserApplied:$false -TcpTuningUserApplied:$false
                }

                Invoke-WPFUIThread -Parameters @{ Payload = $restorePayload } -ScriptBlock {
                    param($Payload)
                    if ($null -eq $sync.InitializedTabs) { $sync.InitializedTabs = @{} }
                    if (-not $sync.InitializedTabs["Restore"]) {
                        $sync.InitializedTabs["Restore"] = $true
                        Initialize-WinXRestore -SkipAutoScan
                    }
                    if ($sync.InitializedTabs["Restore"] -and $sync.Restore) {
                        if ($Payload) {
                            Apply-RestoreScanToUi -Payload $Payload
                        }
                        Set-RestoreUiBusyState $false
                    }
                }
            } catch {
                Write-WinXLog -Level "WARN" -Component "StartupScan" -Message "Restore stage warning: $($_.Exception.Message)"
            }
        } finally {
            Invoke-WPFUIThread -Async -ScriptBlock {
                Complete-WinXStartupScanOverlay
            }
        }
    }
}
