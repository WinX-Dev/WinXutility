function Update-WinXSelectionSummary {
    <#
    .SYNOPSIS
        Updates the sidebar selection counter label and Run Tweaks button state to match $sync.selectedTweaks.
    #>
    if ($null -eq $sync) {
        return
    }

    $count = if ($null -ne $sync.selectedTweaks) { @($sync.selectedTweaks).Count } else { 0 }
    if ($null -ne $sync.WPFSelectionCountLabel) {
        $suffix = if ($count -eq 1) { "tweak selected" } else { "tweaks selected" }
        $sync.WPFSelectionCountLabel.Text = "$count $suffix"
    }

    $hasDnsSelection = $false
    $dnsCombo = $sync["WPFchangedns"]
    if ($null -ne $dnsCombo) {
        $dnsProvider = if ($dnsCombo.SelectedItem -and $dnsCombo.SelectedItem.Content) {
            [string]$dnsCombo.SelectedItem.Content
        } elseif ($dnsCombo.Text) {
            [string]$dnsCombo.Text
        } else {
            "Default"
        }
        if (-not [string]::IsNullOrWhiteSpace($dnsProvider) -and $dnsProvider -ne "Default") {
            $hasDnsSelection = $true
        }
    }

    if ($null -ne $sync.WPFTweaksbutton) {
        $sync.WPFTweaksbutton.IsEnabled = ($count -gt 0) -or $hasDnsSelection
    }
}
