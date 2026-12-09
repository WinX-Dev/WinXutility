function Invoke-WPFTab {

    <#

    .SYNOPSIS
        Sets the selected tab to the tab that was clicked

    .PARAMETER ClickedTab
        The name of the tab that was clicked

    .PARAMETER Yield
        Build the tab's content in slices, letting the interface answer between them. For the
        tab opened at startup, where the window is already on screen and filling in gradually
        reads better than holding the thread until it is complete.

    #>

    Param (
        [Parameter(position=0)]
        [string]$ClickedTab = "Tweaks",

        [switch]$Yield,

        [switch]$SkipAutoScan
    )

    switch ($ClickedTab) {
        { $_ -in @("Tweaks", "WPFTab2BT", "NavTabLegacy") }    { $tabNumber = 0 }
        { $_ -in @("ProTweaks", "ProTweak", "NavTabPro") }      { $tabNumber = 1 }
        { $_ -in @("Enthusiast", "NavTabEnthusiast") }          { $tabNumber = 2 }
        { $_ -in @("Cleaner", "NavTabCleaner") }                { $tabNumber = 3 }
        { $_ -in @("Restore", "NavTabRestore") }                { $tabNumber = 4 }
        default {
            throw "WinX Utility does not support the '$ClickedTab' workspace."
        }
    }

    Measure-WinXStep -Scope "Tab" -Name "$ClickedTab select" -ScriptBlock {
        $sync.WPFTabNav.Items[$tabNumber].IsSelected = $true
        $sync.currentTab = $sync.WPFTabNav.Items[$tabNumber].Header
        if ($sync.preferences) {
            $sync.preferences.activeTab = [string]$sync.currentTab
        }
        Update-WinXNavTabStyles
    }

    Measure-WinXStep -Scope "Tab" -Name "$ClickedTab content" -ScriptBlock {
        Initialize-WinXTabContent -TabName $sync.currentTab -Yield:$Yield -SkipAutoScan:$SkipAutoScan
    }
}

function Update-WinXNavTabStyles {
    if (-not $sync.Form) { return }
    $activeTab = if ($sync.currentTab) { [string]$sync.currentTab } else { "Tweaks" }
    $tabMap = @{
        "Tweaks"     = $sync.NavTabLegacy
        "ProTweaks"  = $sync.NavTabPro
        "Enthusiast" = $sync.NavTabEnthusiast
        "Cleaner"    = $sync.NavTabCleaner
        "Restore"    = $sync.NavTabRestore
    }
    foreach ($key in $tabMap.Keys) {
        $btn = $tabMap[$key]
        if ($null -eq $btn) { continue }
        if ($key -eq $activeTab) {
            $btn.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, "ButtonTweaksBackgroundColor")
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, "ButtonTweaksForegroundColor")
        } else {
            $btn.Background = [System.Windows.Media.Brushes]::Transparent
            $btn.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, "LinkForegroundColor")
        }
    }
}
