function Invoke-WinXTweaks {
    <#

    .SYNOPSIS
        Invokes the function associated with each provided checkbox

    .PARAMETER CheckBox
        The checkbox to invoke

    .PARAMETER undo
        Indicates whether to undo the operation contained in the checkbox

    .PARAMETER KeepServiceStartup
        Indicates whether to override the startup of a service with the one given from WinX,
        or to keep the startup of said service, if it was changed by the user, or another program, from its default value.
    #>

    param(
        $CheckBox,
        $undo = $false,
        [bool]$KeepServiceStartup = $false,
        [switch]$WhatIf
    )

    $isDryRun = ($WhatIf -or ($sync -and $sync.DryRun))
    $action = if ($undo) { "Undo" } else { "Apply" }
    $dryTag = if ($isDryRun) { "[DRY-RUN] " } else { "" }
    Write-WinXLog -Component "Tweaks" -Message "$dryTag$action tweak: $CheckBox"
    # The next status read must hit the registry, not a value cached before this change
    if (-not $isDryRun) {
        if ($sync.ToggleStatusCache) {
            $sync.ToggleStatusCache.Remove($CheckBox)
        }
        if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
            Clear-WinXStateCache -Scopes @('LegacyTweaks')
        }
    }
    # The counter lives in this runspace, so an error a concurrent job logs from its own
    # runspace cannot be charged to a toggle flipped on the UI thread
    $errorsBefore = [int]$global:WinXJobErrorCount

    if ($undo) {
        $Values = @{
            Registry = "OriginalValue"
            Service = "OriginalType"
            ScriptType = "UndoScript"
        }

    } else {
        $Values = @{
            Registry = "Value"
            Service = "StartupType"
            OriginalService = "OriginalType"
            ScriptType = "InvokeScript"
        }
    }
    if ($sync.configs.tweaks.$CheckBox.service) {
        foreach ($item in $sync.configs.tweaks.$CheckBox.service) {
            $changeservice = $true

            # KeepServiceStartup protects a service the user (or another tool) changed away from
            # the value this tweak expects. Undo uses the same rule in reverse: only restore
            # OriginalType when the service still sits at the StartupType this tweak applies.
            # This compares current state, not history: a service already at StartupType
            # before apply is indistinguishable from one changed by this tweak.
            $expectedType = if ($undo) { $item.StartupType } else { $item.$($values.OriginalService) }
            if ($KeepServiceStartup) {
                $serviceName = $item.Name
                try {
                    # Check if the service exists
                    $service = Get-Service -Name $serviceName -ErrorAction Stop
                    if(!($service.StartType.ToString() -eq $expectedType)) {
                        $changeservice = $false
                        # Say so, or the log reads as if the tweak changed a service it left alone
                        $skipMessage = "Service $serviceName startup type is $($service.StartType), not $expectedType as this tweak expects; leaving it unchanged."
                        Write-Warning $skipMessage
                        Write-WinXLog -Level "WARN" -Component "Service" -Message $skipMessage
                    }
                } catch {
                    if ($_.FullyQualifiedErrorId -like "NoServiceFoundForGivenName,*") {
                        $changeservice = $false
                        Write-Warning "Service $serviceName was not found."
                        Write-WinXLog -Level "WARN" -Component "Service" -Message "Service $serviceName was not found."
                    } else {
                        $changeservice = $false
                        Write-WinXLog -Level "ERROR" -Component "Service" -Message "Could not inspect service $serviceName`: $($_.Exception.Message)"
                    }
                }
            }

            if ($changeservice) {
                Set-WinXService -Name $item.Name -StartupType $item.$($values.Service) -WhatIf:$isDryRun
            }
        }
    }
    if ($sync.configs.tweaks.$CheckBox.registry) {
        foreach ($reg in $sync.configs.tweaks.$CheckBox.registry) {
            if ($reg.Values) { continue }
            Set-WinXRegistry -Name $reg.Name -Path $reg.Path -Type $reg.Type -Value $reg.$($values.registry) -WhatIf:$isDryRun
        }
    }
    if ($sync.configs.tweaks.$CheckBox.$($values.ScriptType)) {
        foreach ($scr in $sync.configs.tweaks.$CheckBox.$($values.ScriptType)) {
            $Scriptblock = [scriptblock]::Create($scr)
            Invoke-WinXScript -ScriptBlock $scriptblock -Name $CheckBox -WhatIf:$isDryRun
        }
    }

    if (!$undo -and $sync.configs.tweaks.$CheckBox.appx) {
        foreach ($pkg in $sync.configs.tweaks.$CheckBox.appx) {
            if ($isDryRun) {
                Write-Host "[DRY-RUN] Would remove Appx package pattern '$pkg'" -ForegroundColor Yellow
                Write-WinXLog -Component "Tweaks" -Message "[DRY-RUN] Would remove Appx package pattern $pkg"
            } else {
                Remove-WinXAPPX -Name $pkg
            }
        }
        if ($isDryRun) {
            Write-WinXLog -Component "Tweaks" -Message "[DRY-RUN] Would deprovision Appx packages for $CheckBox"
        } else {
            Remove-WinXProvisionedAPPX -PackageList $sync.configs.tweaks.$CheckBox.appx
        }
    }
    $errorCount = [int]$global:WinXJobErrorCount - $errorsBefore
    if ($errorCount -gt 0) {
        Write-WinXLog -Level "WARN" -Component "Tweaks" -Message "$action tweak finished with $errorCount error(s): $CheckBox"
    } else {
        Write-WinXLog -Component "Tweaks" -Message "$action tweak completed: $CheckBox"
    }
}
