function Invoke-WPFUltimatePerformance {
    param([switch]$Enable)

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        $actionText = if ($Enable) { "enable Ultimate Performance power plan" } else { "restore default power plans" }
        Write-Host "[DRY-RUN] Would $actionText" -ForegroundColor Yellow
        Write-WinXLog -Component "Power" -Message "[DRY-RUN] Would $actionText"
        return
    }

    if ($Enable) {
        Step-WinXJob -Status "Adding the Ultimate Performance power plan" -State "Indeterminate"
        Write-WinXLog -Component "Power" -Message "Checking for an existing Ultimate Performance power scheme."

        $existingSchemes = powercfg /list 2>$null | Out-String
        $existingMatch = [regex]::Match($existingSchemes, 'Power Scheme GUID:\s*([A-Fa-f0-9-]{36})\s*\((?:Ultimate Performance|Performa Maksimal|[^)]*Ultimate[^)]*)\)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($existingMatch.Success) {
            $guid = $existingMatch.Groups[1].Value
            Write-WinXLog -Component "Power" -Message "Found existing Ultimate Performance scheme ($guid); activating it."
        } else {
            Write-WinXLog -Component "Power" -Message "Duplicating the Ultimate Performance scheme."
            $duplicated = powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) {
                throw "powercfg could not duplicate the Ultimate Performance scheme (exit code $LASTEXITCODE): $($duplicated.Trim())"
            }

            $guidMatch = [regex]::Match($duplicated, '[A-Fa-f0-9-]{36}')
            $guid = if ($guidMatch.Success) { $guidMatch.Value } else { $null }
            if (-not $guid) {
                throw "powercfg did not report a scheme GUID to activate."
            }
        }

        powercfg /setactive $guid
        if ($LASTEXITCODE -ne 0) {
            throw "powercfg could not activate the Ultimate Performance scheme (exit code $LASTEXITCODE)."
        }

        Write-WinXLog -Component "Power" -Message "Ultimate Performance power plan activated."
    } else {
        Step-WinXJob -Status "Restoring the default power plans" -State "Indeterminate"
        Write-WinXLog -Component "Power" -Message "Restoring the default power schemes."

        powercfg /restoredefaultschemes
        if ($LASTEXITCODE -ne 0) {
            throw "powercfg could not restore the default power schemes (exit code $LASTEXITCODE)."
        }

        Write-WinXLog -Component "Power" -Message "Power plans were reset to defaults."
    }
}
