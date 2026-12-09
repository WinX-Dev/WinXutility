function Invoke-WPFtweaksbutton {
  <#

    .SYNOPSIS
        Invokes the functions associated with each group of checkboxes

  #>

  $Tweaks = $sync.selectedTweaks
  $dnsCombo = $sync["WPFchangedns"]
  $dnsProvider = if ($dnsCombo -and $dnsCombo.SelectedItem -and $dnsCombo.SelectedItem.Content) {
    [string]$dnsCombo.SelectedItem.Content
  } elseif ($dnsCombo -and $dnsCombo.Text) {
    [string]$dnsCombo.Text
  } else {
    "Default"
  }

  $eligibleTweaks = [System.Collections.Generic.List[string]]::new()
  $skippedTweaks = [System.Collections.Generic.List[string]]::new()
  $hasCompatFn = [bool](Get-Command Get-WinXTweakCompatibility -ErrorAction SilentlyContinue)
  foreach ($tw in @($Tweaks)) {
    $twKey = [string]$tw
    if ($hasCompatFn) {
      $compat = Get-WinXTweakCompatibility -Key $twKey
      if ($compat -and (-not [bool]$compat.Supported)) {
        [void]$skippedTweaks.Add("$twKey ($($compat.Label))")
        continue
      }
    }
    [void]$eligibleTweaks.Add($twKey)
  }
  if ($skippedTweaks.Count -gt 0) {
    Write-WinXLog -Level "WARN" -Component "Tweaks" -Message "Skipped unsupported tweaks: $($skippedTweaks -join ', ')"
  }
  $Tweaks = $eligibleTweaks.ToArray()

  if ($Tweaks.Count -eq 0 -and $dnsProvider -eq "Default") {
    Show-WinXMessage -Message "Please check the tweaks you wish to perform." -Title "WinX Utility" -Button "OK" -Icon "Warning"
    return
  }

  Write-WinXLog -Component "Tweaks" -Message "Tweaks requested: $(@($Tweaks).Count) selected tweak(s), DNS provider: $dnsProvider"

  Start-WinXJob -Name "Tweaks" -Description "Applying tweaks" -QueueIfBusy -Parameters @{
    Tweaks = @($Tweaks)
    DnsProvider = $dnsProvider
  } -ScriptBlock {
    param($Tweaks, $DnsProvider)

    $tweaksToRun = @($Tweaks)
    if ($tweaksToRun.Count -gt 0 -and (Get-Command New-WinXLegacyTransactionSnapshot -ErrorAction SilentlyContinue)) {
      $null = New-WinXLegacyTransactionSnapshot -TweakKeys $tweaksToRun
    }
    $totalSteps = [Math]::Max($tweaksToRun.Count, 1)
    $completedSteps = 0

    if ($DnsProvider -ne "Default") {
      Step-WinXJob -Status "Configuring DNS ($DnsProvider)" -Percent ([int](($completedSteps / $totalSteps) * 100))
      $dnsResult = Measure-WinXStep -Scope "Tweaks" -Name "Set DNS to $DnsProvider" -ScriptBlock {
        @(Set-WinXDNS -DNSProvider $DnsProvider)
      }

      if (@($dnsResult)[-1] -ne $true) {
        Write-WinXLog -Level "ERROR" -Component "DNS" -Message "DNS change to $DnsProvider did not complete; continuing with remaining selected tweaks."
      }
    }

    foreach ($tweak in $tweaksToRun) {
      $tweakLabel = Get-WinXTweakDisplayName -Key $tweak
      Step-WinXJob -Status "Applying $tweakLabel ($($completedSteps + 1)/$totalSteps)" -Percent ([int](($completedSteps / $totalSteps) * 100))
      try {
        Measure-WinXStep -Scope "Tweaks" -Name $tweak -ScriptBlock {
          Invoke-WinXTweaks $tweak
        }
      } catch {
        Write-WinXLog -Level "ERROR" -Component "Tweaks" -Message "Tweak '$tweak' encountered an error ($($_.Exception.Message)); continuing with remaining selected tweaks."
      }
      $completedSteps++
      Step-WinXJob -Percent ([int](($completedSteps / $totalSteps) * 100))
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
