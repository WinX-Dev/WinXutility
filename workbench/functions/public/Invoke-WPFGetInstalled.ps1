function Invoke-WPFGetInstalled {
    <#
    .SYNOPSIS
        Detects currently applied tweaks on this Windows system and updates UI selections accurately.

    .PARAMETER checkbox
        Indicates the type of tweak selection to check
    #>
    param($checkbox)

    Start-WinXJob -Name "Detect installed tweaks" -Description "Scanning system state for applied tweaks" -Parameters @{
        Checkbox = $checkbox
    } -ScriptBlock {
        param($Checkbox)

        Step-WinXJob -Status "Scanning registry, services, and system configuration" -State "Indeterminate"

        $foundTweaks = @()
        $foundToggles = @()
        if ($Checkbox -eq "tweaks") {
            $detected = @(Invoke-WinXCurrentSystem -CheckBox $Checkbox -BypassToggleStatusCache)
            $foundTweaks = @($detected | Where-Object { $_ -like 'WPFTweaks*' } | Select-Object -Unique)
            $foundToggles = @($detected | Where-Object { $_ -like 'WPFToggle*' } | Select-Object -Unique)
        }

        Write-WinXLog -Component "Tweaks" -Message "Detected $($foundTweaks.Count) applied tweak(s) and $($foundToggles.Count) active preference toggle(s)."

        # Updating WPF controls happens strictly on the UI dispatcher thread
        Invoke-WPFUIThread -Parameters @{ FoundTweaks = $foundTweaks; FoundToggles = $foundToggles } -ScriptBlock {
            param($FoundTweaks, $FoundToggles)

            $sync.ImportInProgress = $true
            try {
                # Replace stale CheckBox selections instead of appending onto prior preset/manual picks
                $sync.selectedTweaks = [System.Collections.Generic.List[string]]::new()
                if ($FoundTweaks.Count -gt 0) {
                    $null = Update-WinXSelections -flatJson $FoundTweaks -Replace -SkipUnknown
                }
                Reset-WPFCheckBoxes -doToggles $false -checkboxfilterpattern "WPFTweak*"

                # Also sync live WPFToggle* switch positions cleanly without executing Invoke/Undo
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
            } finally {
                $sync.ImportInProgress = $false
            }

            if ($FoundTweaks.Count -eq 0) {
                Show-WinXMessage -Message "No applied tweaks were detected on this Windows installation." -Title "Installed Tweaks Scan" -Button "OK" -Icon "Information" | Out-Null
            } else {
                Show-WinXMessage -Message "Detected $($FoundTweaks.Count) applied tweak(s) and highlighted them. Use the Restore tab to inspect or revert installed tweaks." -Title "Installed Tweaks Scan" -Button "OK" -Icon "Information" | Out-Null
            }
        }
    }
}
