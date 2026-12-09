function Invoke-WPFToggleSelections {
    <#

    .SYNOPSIS
        Applies every selected toggle

    .DESCRIPTION
        In the window a toggle applies itself the moment it is switched, so nothing ever had to
        apply a list of them. An imported configuration carries toggles the same way it carries
        tweaks, and without this they would be read and then ignored.

    #>

    $toggles = @($sync.selectedToggles)
    $eligibleToggles = [System.Collections.Generic.List[string]]::new()
    $skippedToggles = [System.Collections.Generic.List[string]]::new()
    $hasCompatFn = [bool](Get-Command Get-WinXTweakCompatibility -ErrorAction SilentlyContinue)
    foreach ($tg in $toggles) {
        $tgKey = [string]$tg
        if ($hasCompatFn) {
            $compat = Get-WinXTweakCompatibility -Key $tgKey
            if ($compat -and (-not [bool]$compat.Supported)) {
                [void]$skippedToggles.Add("$tgKey ($($compat.Label))")
                continue
            }
        }
        [void]$eligibleToggles.Add($tgKey)
    }
    if ($skippedToggles.Count -gt 0) {
        Write-WinXLog -Level "WARN" -Component "Toggles" -Message "Skipped unsupported toggles: $($skippedToggles -join ', ')"
    }
    $toggles = $eligibleToggles.ToArray()

    if ($toggles.Count -eq 0) {
        Show-WinXMessage -Message "No supported toggles are selected." -Title "WinX Utility" -Button "OK" -Icon "Warning" | Out-Null
        return
    }

    Write-WinXLog -Component "Toggles" -Message "Toggles requested: $($toggles.Count) selected."

    Start-WinXJob -Name "Toggles" -Description "Applying toggles" -QueueIfBusy -Parameters @{
        Toggles = $toggles
    } -ScriptBlock {
        param($Toggles)

        $togglesToRun = @($Toggles)
        if ($togglesToRun.Count -gt 0 -and (Get-Command New-WinXLegacyTransactionSnapshot -ErrorAction SilentlyContinue)) {
            $null = New-WinXLegacyTransactionSnapshot -TweakKeys $togglesToRun
        }
        $total = [Math]::Max($togglesToRun.Count, 1)
        $completed = 0

        foreach ($toggle in $togglesToRun) {
            Step-WinXJob -Status "Applying $toggle ($($completed + 1)/$total)" -Percent ([int](($completed / $total) * 100))
            Measure-WinXStep -Scope "Toggles" -Name $toggle -ScriptBlock {
                Invoke-WinXTweaks $toggle
            }
            $completed++
            Step-WinXJob -Percent ([int](($completed / $total) * 100))
        }

        if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
            Clear-WinXStateCache -Scopes @('LegacyTweaks')
        }
        if ($sync.Restore -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
            $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
            $lscUser  = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
            $tcpUser  = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }
            try {
                $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:$hagsUser -LargeSystemCacheUserApplied:$lscUser -TcpTuningUserApplied:$tcpUser -ForceRefresh
                if ($restorePayload) {
                    Invoke-WPFUIThread -Parameters @{ RestorePayload = $restorePayload } -ScriptBlock {
                        param($RestorePayload)
                        if ($sync.Restore -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                            Apply-RestoreScanToUi -Payload $RestorePayload
                        }
                    }
                }
            } catch { }
        }
    }
}
