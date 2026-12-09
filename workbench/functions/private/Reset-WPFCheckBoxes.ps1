function Reset-WPFCheckBoxes {
    <#

    .SYNOPSIS
        Set WinX checkboxes to match $sync.selected values.
        Should only need to be run if $sync.selected updated outside of UI (i.e. presets or import)

    .PARAMETER doToggles
        Whether or not to set UI toggles. WARNING: they will trigger if altered

    .PARAMETER checkboxfilterpattern
        The Pattern to use when filtering through CheckBoxes, defaults to "**"
        Used to make reset blazingly fast.
    #>

    param (
        [Parameter(position=0)]
        [bool]$doToggles = $false,

        [Parameter(position=1)]
        [string]$checkboxfilterpattern = "**"
    )
    $selectedSet = [System.Collections.Generic.HashSet[string]]::new([string[]]@($sync.selectedTweaks), [StringComparer]::OrdinalIgnoreCase)

    # A synchronized Hashtable protects individual operations, not enumeration. Materialize the
    # snapshot under its lock, then release it before handlers run and mutate $sync.
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $syncEntries = @($sync.GetEnumerator())
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }
    $hasCompatFn = [bool](Get-Command Get-WinXTweakCompatibility -ErrorAction SilentlyContinue)
    foreach ($syncEntry in $syncEntries) {
        $checkBox = $syncEntry.Value
        if ($checkBox -is [System.Windows.Controls.CheckBox] -and -not $syncEntry.Key.StartsWith("WPFToggle") -and ($syncEntry.Key -like $checkboxfilterpattern -or ($checkboxfilterpattern -eq "**" -and $syncEntry.Key.StartsWith("WPFTweak")))) {
            # Only update changed checkboxes to avoid unnecessary WPF events.
            $selected = $selectedSet.Contains($syncEntry.Key)
            if ($hasCompatFn) {
                $compat = Get-WinXTweakCompatibility -Key ([string]$syncEntry.Key)
                if ($compat -and (-not [bool]$compat.Supported)) {
                    $selected = $false
                }
            }
            if ($checkBox.IsChecked -ne $selected) {
                $checkBox.IsChecked = $selected
            }
        }
    }

    if($doToggles) {
        # Restore toggle switch states from imported config.
        # Only act on toggles that are explicitly listed in the import - toggles absent
        # from the export file were not part of the saved config and should keep whatever
        # state the live system already has (set during UI initialisation via Get-WinXToggleStatus).
        $importedToggles = [System.Collections.Generic.HashSet[string]]::new([string[]]@($sync.selectedToggles), [StringComparer]::OrdinalIgnoreCase)
        [System.Threading.Monitor]::Enter($sync.SyncRoot)
        try {
            $toggleEntries = @($sync.GetEnumerator())
        } finally {
            [System.Threading.Monitor]::Exit($sync.SyncRoot)
        }
        foreach ($toggle in $toggleEntries) {
            if ($toggle.Key -like "WPFToggle*" -and $toggle.Value -is [System.Windows.Controls.CheckBox] -and $importedToggles.Contains($toggle.Key)) {
                if ($hasCompatFn) {
                    $compat = Get-WinXTweakCompatibility -Key ([string]$toggle.Key)
                    if ($compat -and (-not [bool]$compat.Supported) -and (-not [bool]$sync[$toggle.Key].IsChecked)) {
                        continue
                    }
                }
                $sync[$toggle.Key].IsChecked = $true
            }
            # Toggles not present in the import are intentionally left untouched;
            # their current UI state already reflects the real system state.
        }
    }

    Update-WinXSelectionSummary
}
