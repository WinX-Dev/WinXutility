function Remove-WinXAPPX {
    <#

    .SYNOPSIS
        Removes all APPX packages that match the given name

    .PARAMETER Name
        The name of the APPX package to remove

    .EXAMPLE
        Remove-WinXAPPX -Name "Microsoft.Microsoft3DViewer"

    #>
    param (
        $Name
    )

    Write-Host "Removing $Name"
    Write-WinXLog -Component "AppX" -Message "Removing AppX package pattern: $Name"

    # We explicitly loop through packages instead of using the pipeline because PowerShell 7 pipeline binding
    # for Remove-AppxPackage fails silently, and Get-AppxPackage -AllUsers returns duplicate objects for each user profile.
    try {
        $pkgs = Get-AppxPackage "*$Name*" -AllUsers -ErrorAction Stop | Sort-Object -Property PackageFullName -Unique
    } catch {
        Write-WinXLog -Level "WARN" -Component "AppX" -Message "Failed querying all-users AppX '$Name' ($($_.Exception.Message)); falling back to current user."
        $pkgs = Get-AppxPackage "*$Name*" -ErrorAction SilentlyContinue | Sort-Object -Property PackageFullName -Unique
    }

    if ($null -ne $pkgs) {
        foreach ($pkg in $pkgs) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
            }
            catch {
                Write-WinXLog -Level "WARN" -Component "AppX" -Message "Could not remove AppX package $($pkg.PackageFullName): $($_.Exception.Message)"
            }
        }
    }

    Write-WinXLog -Component "AppX" -Message "AppX removal completed for package pattern: $Name"
}
