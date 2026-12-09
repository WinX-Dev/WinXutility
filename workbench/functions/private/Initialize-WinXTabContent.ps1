function Initialize-WinXTabContent {
    param(
        [Parameter(Mandatory = $true)]
        [string]$TabName,

        # Build in batches so the interface remains responsive while loading the catalog.
        [switch]$Yield,

        # Skip per-tab automatic rescan when invoked as part of the unified startup compatibility scan.
        [switch]$SkipAutoScan
    )

    if ($null -eq $sync.InitializedTabs) {
        $sync.InitializedTabs = @{}
    }

    if ($sync.InitializedTabs[$TabName]) {
        return
    }

    # Claimed before building, not after: a yielding build lets a click through, and that click
    # would otherwise start building the same tab a second time.
    $sync.InitializedTabs[$TabName] = $true

    try {
        switch ($TabName) {
            "Tweaks" {
                Invoke-WPFUIElements -configVariable $sync.configs.tweaks -targetGridName "tweakspanel" -columncount 2 -Yield:$Yield
                # Controls built just now start unchecked, so anything already chosen by an import or a
                # preset has to be applied to them once they exist
                Reset-WPFCheckBoxes -doToggles $true -checkboxfilterpattern "WPFTweak*"
            }
            "ProTweaks" {
                Initialize-WinXProTweak -SkipAutoScan:$SkipAutoScan
            }
            "Enthusiast" {
                Initialize-WinXEnthusiast -SkipAutoScan:$SkipAutoScan
            }
            "Cleaner" {
                Initialize-WinXCleaner -SkipAutoScan:$SkipAutoScan
            }
            "Restore" {
                Initialize-WinXRestore -SkipAutoScan:$SkipAutoScan
            }
            default {
                throw "WinX Utility does not provide a '$TabName' tab."
            }
        }
    } catch {
        # A half built tab must be allowed to rebuild rather than staying empty forever
        $sync.InitializedTabs[$TabName] = $false
        throw
    }
}
