function Invoke-WPFImpex {
    <#

    .SYNOPSIS
        Handles importing and exporting of the checkboxes checked for the tweaks section

    .PARAMETER type
        Indicates whether to 'import' or 'export'

    .PARAMETER checkbox
        The checkbox to export to a file or apply the imported file to

    .EXAMPLE
        Invoke-WPFImpex -type "export"

    #>
    param(
        $type,
        $Config = $null,

        # Add to the current selection instead of replacing it. Used when a preset has already
        # set a baseline that the imported file is meant to extend.
        [switch]$Merge,

        # Headless runs cannot show a dialog and must fail rather than applying a partial request.
        [switch]$ThrowOnError
    )

    function ConfigDialog {
        if (!$Config) {
            switch ($type) {
                "export" {
                    $FileBrowser = New-Object Microsoft.Win32.SaveFileDialog
                    $FileBrowser.Title = "WinX Utility - Export Tweaks Configuration"
                    $FileBrowser.FileName = "winx-tweaks-config.json"
                }
                "import" {
                    $FileBrowser = New-Object Microsoft.Win32.OpenFileDialog
                    $FileBrowser.Title = "WinX Utility - Import Tweaks Configuration"
                }
            }
            $FileBrowser.InitialDirectory = [Environment]::GetFolderPath('Desktop')
            $FileBrowser.Filter = "JSON Files (*.json)|*.json"
            $dialogResult = if (Test-WinXUIAlive) {
                $FileBrowser.ShowDialog($sync.Form)
            } else {
                $FileBrowser.ShowDialog()
            }

            if ($dialogResult -ne $true -or [string]::IsNullOrWhiteSpace($FileBrowser.FileName)) {
                return $null
            } else {
                return $FileBrowser.FileName
            }
        } else {
            return $Config
        }
    }

    switch ($type) {
        "export" {
            try {
                $Config = ConfigDialog
                if ($Config) {
                    $liveConfs = @()
                    try {
                        if (Get-Command Invoke-WinXCurrentSystem -ErrorAction SilentlyContinue) {
                            $liveConfs = @(Invoke-WinXCurrentSystem -CheckBox "tweaks" -BypassToggleStatusCache)
                        }
                    } catch {
                        Write-WinXLog -Level "WARN" -Component "Impex" -Message "Live system tweak scan warning during export: $($_.Exception.Message)"
                    }
                    $uiConfs = @(@($sync.selectedTweaks) + @($sync.selectedToggles))
                    $allConfs = @(@($liveConfs + $uiConfs) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ } | Select-Object -Unique)
                    if ($allConfs.Count -eq 0) {
                        Show-WinXMessage -Message (
                            "No applied or selected tweaks or toggles were detected on this PC to export."
                        ) -Title "Nothing to Export" -Button "OK" -Icon "Warning" | Out-Null
                        return
                    }
                    $jsonFile = ConvertTo-Json -InputObject @($allConfs)
                    $jsonFile | Out-File -LiteralPath $Config -Force -Encoding UTF8
                    # Keep the path literal when the copied command is pasted into PowerShell.
                    $escapedConfig = $Config.Replace("'", "''")
                    $scriptName = if (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) { Split-Path -Leaf $PSCommandPath } else { "WinX-Utility.ps1" }
                    try {
                        "& '.\$scriptName' -Config '$escapedConfig'" | Set-Clipboard -ErrorAction Stop
                    } catch {
                        Write-WinXLog -Level "WARN" -Component "Impex" -Message "Exported to $Config (clipboard copy skipped: $($_.Exception.Message))"
                    }
                    Write-WinXLog -Component "Impex" -Message "Exported $($allConfs.Count) selection(s) (live PC scan + UI selection) to $Config."
                    if (Test-WinXUIAlive) {
                        Show-WinXMessage -Message "Exported $($allConfs.Count) tweak/toggle setting(s) (detected active on PC + selected).`n`nSaved to: $Config" -Title "Tweaks Profile Exported" -Button "OK" -Icon "Information" | Out-Null
                    }
                }
            } catch {
                $msg = "An error occurred while exporting: $($_.Exception.Message)"
                Write-WinXLog -Level "ERROR" -Component "Impex" -Message $msg
                if (Test-WinXUIAlive) {
                    Show-WinXMessage -Message $msg -Title "Export Error" -Button "OK" -Icon "Error" | Out-Null
                } else {
                    Write-Error $msg
                }
            }
        }
        "import" {
            try {
                $Config = ConfigDialog
                if ($Config) {
                    try {
                        if ($Config -match '^https?://') {
                            $jsonFile = (Invoke-WebRequest "$Config" -UseBasicParsing -ErrorAction Stop).Content | ConvertFrom-Json
                        } else {
                            $jsonFile = Get-Content -LiteralPath $Config -Raw -ErrorAction Stop | ConvertFrom-Json
                        }
                    } catch {
                        $message = "Failed to load the JSON file from the specified path or URL: $($_.Exception.Message)"
                        Write-WinXLog -Level "ERROR" -Component "Impex" -Message $message
                        if ($ThrowOnError) { throw $message }
                        if (Test-WinXUIAlive) {
                            Show-WinXMessage -Message $message -Title "Import Error" -Button "OK" -Icon "Warning" | Out-Null
                        } else {
                            Write-Error $message
                        }
                        return
                    }
                    $isLegacyConfig = $jsonFile -is [System.Management.Automation.PSCustomObject] -and
                        $null -ne $jsonFile.PSObject.Properties["Install"] -and
                        $null -ne $jsonFile.PSObject.Properties["WPFInstall"]
                    if ($isLegacyConfig) {
                        Write-WinXLog -Component "Impex" -Message "Detected a legacy config structure; flattening import object."
                        # Legacy exports stored checkbox keys in WPFInstall and duplicated package
                        # source metadata in Install. Current package IDs come from the app catalog,
                        # so only the selection-key properties are restored.
                        $flattenedJson = @(
                            foreach ($property in $jsonFile.PSObject.Properties) {
                                if ($property.Name -notmatch '^WPF(?:Install|Tweaks|Toggle|Feature|Appx)') {
                                    continue
                                }

                                foreach ($selection in @($property.Value)) {
                                    if ($selection -is [string] -and -not [string]::IsNullOrWhiteSpace($selection)) {
                                        $selection
                                    }
                                }
                            }
                        )
                        $nonTweakLegacySelections = @($flattenedJson | Where-Object {
                            $_ -notmatch '^(WPFTweaks|WPFToggle)'
                        })
                        if ($nonTweakLegacySelections.Count -gt 0) {
                            $skippedSummary = $nonTweakLegacySelections -join ", "
                            Write-WinXLog -Component "Impex" -Level "WARN" -Message "Skipped non-tweak legacy selections: $skippedSummary"
                        }
                        $flattenedJson = @($flattenedJson | Where-Object {
                            $_ -match '^(WPFTweaks|WPFToggle)'
                        })
                    } else {
                        # New style config: flat array of strings
                        $flattenedJson = $jsonFile
                    }

                    if (-not $flattenedJson) {
                        $emptyMessage = "The selected file contains no tweak selections to import. No changes have been made."
                        if ($ThrowOnError) { throw $emptyMessage }
                        Show-WinXMessage -Message $emptyMessage -Title "No Tweaks to Import" -Button "OK" -Icon "Warning" | Out-Null
                        return
                    }
                    if ($isLegacyConfig -and $nonTweakLegacySelections.Count -gt 0 -and $sync.Form) {
                        $skippedSummary = $nonTweakLegacySelections -join ", "
                        Show-WinXMessage -Message "Non-tweak selections in this legacy configuration were ignored:`n`n$skippedSummary" -Title "Non-tweak Settings Ignored" -Icon "Warning" | Out-Null
                    }

                    $unsupportedSelections = @($flattenedJson | Where-Object {
                        $_ -isnot [string] -or $_ -notmatch '^(WPFTweaks|WPFToggle)'
                    })
                    if ($unsupportedSelections.Count -gt 0) {
                        $unsupportedSummary = $unsupportedSelections -join ", "
                        $message = "WinX Utility imports tweak selections only. Remove these unsupported entries and try again: $unsupportedSummary"
                        if ($ThrowOnError) { throw $message }
                        Show-WinXMessage -Message $message -Title "Unsupported Configuration" -Button "OK" -Icon "Warning" | Out-Null
                        return
                    }

                    # Replace unless this import is merging onto something already selected,
                    # which the headless path does when it is given a preset and a config
                    $replaceMode = @{}
                    if (-not $Merge) { $replaceMode["Replace"] = $true }

                    # Modern configs stay strict. Legacy configs can reference entries that no
                    # longer exist, so restore supported selections and report the retired keys.
                    if ($isLegacyConfig) {
                        $skippedSelections = @(Update-WinXSelections -flatJson $flattenedJson @replaceMode -SkipUnknown)

                        if ($skippedSelections.Count -gt 0) {
                            $skippedSummary = $skippedSelections -join ", "
                            Write-WinXLog -Component "Impex" -Level "WARN" -Message "Skipped unsupported legacy selections: $skippedSummary"
                        }

                        if ($skippedSelections.Count -eq @($flattenedJson).Count) {
                            if ($sync.Form) {
                                Show-WinXMessage -Message "This legacy configuration contains no settings supported by this version of WinX Utility. No changes have been made." -Title "Unsupported Legacy Configuration" -Icon "Warning" | Out-Null
                            }
                            return
                        }

                        if ($skippedSelections.Count -gt 0) {
                            $skippedDisplay = @($skippedSelections | Select-Object -First 10) -join ", "
                            if ($skippedSelections.Count -gt 10) {
                                $skippedDisplay += "`n...and $($skippedSelections.Count - 10) more. See the WinX Utility log for details."
                            }
                            if ($sync.Form) {
                                Show-WinXMessage -Message "Supported settings were imported. The following retired settings were skipped:`n`n$skippedDisplay" -Title "Legacy Configuration Partially Imported" -Icon "Warning" | Out-Null
                            }
                        }
                    } else {
                        # Build and validate every imported selection before replacing the current
                        # state. This keeps a malformed config from leaving partial selections behind.
                        Update-WinXSelections -flatJson $flattenedJson @replaceMode
                    }

                    if ($sync.Form) {
                        $sync.ImportInProgress = $true
                        try {
                            $sync.ActiveTweaksPreset = ""
                            if (Get-Command Update-WinXTweaksPresetStyles -ErrorAction SilentlyContinue) {
                                Update-WinXTweaksPresetStyles
                            }
                            Reset-WPFCheckBoxes -doToggles $true
                        } finally {
                            $sync.ImportInProgress = $false
                        }
                        if ($sync.selectedToggles.Count -gt 0) {
                            Invoke-WPFToggleSelections
                        }
                        Show-WinXMessage -Message "Imported $(@($sync.selectedTweaks).Count) tweak(s) and $(@($sync.selectedToggles).Count) toggle(s) from:`n$Config" -Title "Tweaks Profile Imported" -Button "OK" -Icon "Information" | Out-Null
                    }
                }
            } catch {
                $msg = "An error occurred while importing: $($_.Exception.Message)"
                Write-WinXLog -Level "ERROR" -Component "Impex" -Message $msg
                if ($ThrowOnError) { throw }
                if (Test-WinXUIAlive) {
                    Show-WinXMessage -Message $msg -Title "Import Error" -Button "OK" -Icon "Warning" | Out-Null
                } else {
                    Write-Error $msg
                }
            }
        }
    }
}
