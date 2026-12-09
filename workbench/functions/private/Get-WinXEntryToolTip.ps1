function Get-WinXEntryToolTip {
    <#
        .SYNOPSIS
            Builds the tooltip string for a tweak entry: its description plus its preset JSON key

        .PARAMETER Description
            The entry's description from the config JSON. May be null or empty.

        .PARAMETER Key
            The entry's JSON key as used in preset files (e.g. WPFTweaksTelemetry).
    #>
    param(
        [Parameter(Mandatory = $false)]
        [string]$Description,

        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    $note = ''
    if (Get-Command Get-WinXEntryEnvironmentNote -ErrorAction SilentlyContinue) {
        try {
            $note = Get-WinXEntryEnvironmentNote -Key $Key -HideDetectedSpecs
        } catch {
            $note = ''
        }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($Description)) {
        [void]$lines.Add($Description)
    }
    if (-not [string]::IsNullOrWhiteSpace($note)) {
        [void]$lines.Add("[Pre-flight] $note")
    }
    [void]$lines.Add("Preset key: $Key")

    return ($lines -join "`n`n")
}
