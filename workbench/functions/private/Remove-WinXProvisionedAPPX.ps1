function Remove-WinXProvisionedAPPX {
    <#

    .SYNOPSIS
        Removes all AppX provisioned packages that match the given names

    .PARAMETER PackageList
        An array of names of the APPX packages to remove

    .EXAMPLE
        Remove-WinXProvisionedAPPX -PackageList @("Microsoft.Microsoft3DViewer", "Microsoft.WindowsCalculator")

    #>
    param (
        [string[]]$PackageList
    )

    if ($null -eq $PackageList -or $PackageList.Count -eq 0) {
        return
    }

    Write-Host "`nRemoving provisioned packages..."
    Write-WinXLog -Component "AppX" -Message "Removing AppX provisioned packages: $($PackageList -join ', ')"

    try {
        if ($PSVersionTable.PSVersion.Major -lt 7) {
            $provisionedPackages = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
            foreach ($Package in $PackageList) {
                $provs = $provisionedPackages | Where-Object DisplayName -Like "*$Package*"
                if ($null -ne $provs) {
                    foreach ($prov in $provs) {
                        try {
                            Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                        } catch {
                            Write-WinXLog -Level "WARN" -Component "AppX" -Message "Could not remove provisioned AppX package $($prov.PackageName): $($_.Exception.Message)"
                        }
                    }
                }
            }
        } else {
            # DISM cmdlets like Get-AppxProvisionedPackage can fail in PowerShell 7; shell out to Windows PowerShell 5.1.
            $ps5Command = {
                $pkgs = $args
                $provisionedPackages = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
                $failures = [System.Collections.Generic.List[string]]::new()

                foreach ($Package in $pkgs) {
                    $provs = $provisionedPackages | Where-Object DisplayName -Like "*$Package*"
                    if ($null -ne $provs) {
                        foreach ($prov in $provs) {
                            try {
                                Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                            } catch {
                                $failures.Add("Failed to remove provisioned AppX package $($prov.PackageName): $($_.Exception.Message)")
                            }
                        }
                    }
                }

                if ($failures.Count -gt 0) {
                    Write-Error ($failures -join [Environment]::NewLine)
                    exit 1
                }
            }

            $removalOutput = powershell.exe -NoProfile -NonInteractive -Command $ps5Command -args $PackageList 2>&1
            if ($LASTEXITCODE -ne 0) {
                $failureDetails = ($removalOutput | Out-String).Trim()
                Write-WinXLog -Level "WARN" -Component "AppX" -Message "AppX provisioned package removal warning: $failureDetails"
            }
        }
    } catch {
        Write-WinXLog -Level "WARN" -Component "AppX" -Message "AppX provisioned package removal skipped or partially completed: $($_.Exception.Message)"
    }

    Write-WinXLog -Component "AppX" -Message "AppX provisioned package removal completed."
}
