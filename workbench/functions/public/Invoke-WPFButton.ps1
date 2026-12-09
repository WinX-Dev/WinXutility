function Invoke-WPFButton {
    param([string]$Button)

    if (-not $sync.ActiveJob) {
        Step-WinXJob -Hide
    }

    $tweakActions = @("WPFAddUltPerf", "WPFRemoveUltPerf")
    if ($Button -in $tweakActions) {
        Start-WinXJob -Name (Get-WinXButtonLabel -Button $Button) -QueueIfBusy -Parameters @{ Button = $Button } -ScriptBlock {
            param($Button)
            Invoke-WPFButtonAction -Button $Button
        }
        return
    }

    try {
        Invoke-WPFButtonAction -Button $Button
    } catch {
        Write-WinXErrorRecord -ErrorRecord $_ -Component "UI" -Context "Button '$Button'"
    }
}

function Get-WinXButtonLabel {
    param([string]$Button)

    $control = $sync.$Button
    if ($control -and $control.Content) {
        $text = if ($control.Content -is [string]) { $control.Content } else { $control.Content.Text }
        if (-not [string]::IsNullOrWhiteSpace($text)) {
            return ([string]$text).Trim()
        }
    }

    return ($Button -replace '^WPF', '')
}

function Update-WinXTweaksPresetStyles {
    if ($null -eq $sync) { return }
    $activeId = if ($sync.ContainsKey('ActiveTweaksPreset')) { [string]$sync.ActiveTweaksPreset } else { '' }
    foreach ($btnName in @('WPFstandard', 'WPFminimal', 'WPFAdvanced')) {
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

function Invoke-WPFButtonAction {
    param([string]$Button)

    switch -Wildcard ($Button) {
        "WPFstandard" {
            $sync.ActiveTweaksPreset = "WPFstandard"
            Update-WinXTweaksPresetStyles
            Invoke-WPFPresets "Standard" -checkboxfilterpattern "WPFTweak*"
        }
        "WPFminimal" {
            $sync.ActiveTweaksPreset = "WPFminimal"
            Update-WinXTweaksPresetStyles
            Invoke-WPFPresets "Minimal" -checkboxfilterpattern "WPFTweak*"
        }
        "WPFAdvanced" {
            $sync.ActiveTweaksPreset = "WPFAdvanced"
            Update-WinXTweaksPresetStyles
            Invoke-WPFPresets "Advanced" -checkboxfilterpattern "WPFTweak*"
        }
        "WPFClearTweaksSelection" {
            $sync.ActiveTweaksPreset = ""
            Update-WinXTweaksPresetStyles
            Invoke-WPFPresets -imported $true -checkboxfilterpattern "WPFTweak*"
        }
        "WPFTweaksbutton" { Invoke-WPFtweaksbutton }
        "WPFGetInstalledTweaks" { Invoke-WPFGetInstalled -CheckBox "tweaks" }
        "WPFAddUltPerf" { Invoke-WPFUltimatePerformance -Enable }
        "WPFRemoveUltPerf" { Invoke-WPFUltimatePerformance }
        "NavTabLegacy" { Invoke-WPFTab "Tweaks" }
        "NavTabPro" { Invoke-WPFTab "ProTweaks" }
        "NavTabEnthusiast" { Invoke-WPFTab "Enthusiast" }
        "NavTabCleaner" { Invoke-WPFTab "Cleaner" }
        "NavTabRestore" { Invoke-WPFTab "Restore" }
        "WPFCloseButton" { $sync.Form.Close() }
        "WPFMinimizeButton" { [Windows.SystemCommands]::MinimizeWindow($sync.Form) }
        "WPFMaximizeButton" {
            if ($sync.Form.WindowState -eq [Windows.WindowState]::Normal) {
                [Windows.SystemCommands]::MaximizeWindow($sync.Form)
            } else {
                [Windows.SystemCommands]::RestoreWindow($sync.Form)
            }
        }
    }
}
