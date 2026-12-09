function Invoke-WPFSelectedCheckboxesUpdate ($type, $checkboxName) {
    $listName = switch -Regex ($checkboxName) {
        '^WPFTweaks'  { 'selectedTweaks' }
        '^WPFToggle'  { 'selectedToggles' }
    }
    if (-not $listName) { return }

    $selectionChanged = $false
    if ($type -eq "Add") {
        if ($sync.$listName -notcontains $checkboxName) {
            $sync.$listName.Add($checkboxName)
            $selectionChanged = $true
        }
    } else {
        # Imported keys are validated case-insensitively, so checkbox events must
        # use the same comparison even when the imported spelling differs.
        for ($index = $sync.$listName.Count - 1; $index -ge 0; $index--) {
            if ($sync.$listName[$index] -eq $checkboxName) {
                $sync.$listName.RemoveAt($index)
                $selectionChanged = $true
            }
        }
    }

    if ($selectionChanged -and $listName -eq 'selectedTweaks') {
        $suppressPresetReset = ($sync.ContainsKey('SuppressPresetStyleReset') -and [bool]$sync.SuppressPresetStyleReset)
        if (-not $suppressPresetReset -and $sync.ContainsKey('ActiveTweaksPreset') -and -not [string]::IsNullOrEmpty([string]$sync.ActiveTweaksPreset)) {
            $sync.ActiveTweaksPreset = ""
            if (Get-Command Update-WinXTweaksPresetStyles -ErrorAction SilentlyContinue) {
                Update-WinXTweaksPresetStyles
            }
        }
        Update-WinXSelectionSummary
    }
}
