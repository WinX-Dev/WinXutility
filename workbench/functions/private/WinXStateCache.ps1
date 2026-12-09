function Get-WinXCachedState {
    <#
        .SYNOPSIS
            Retrieves a cached scan result for a named scope unless expired or bypassed.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Scope,

        [int]$MaxAgeSeconds = 20,

        [switch]$ForceRefresh
    )

    if ($ForceRefresh -or [string]::IsNullOrWhiteSpace($Scope)) {
        return $null
    }

    if (-not $sync) { return $null }
    if ($null -eq $sync.ScanStateCache) {
        $sync.ScanStateCache = [Hashtable]::Synchronized(@{})
        return $null
    }

    $entry = $sync.ScanStateCache[$Scope]
    if ($null -eq $entry) { return $null }

    $age = ([DateTime]::UtcNow - $entry.CapturedUtc).TotalSeconds
    if ($age -le $MaxAgeSeconds) {
        return $entry.Data
    }

    $sync.ScanStateCache.Remove($Scope)
    return $null
}

function Set-WinXCachedState {
    <#
        .SYNOPSIS
            Stores a live scan result in the synchronized session cache with a UTC timestamp.
    #>
    param(
        [Parameter(Mandatory = $true)]
        [string]$Scope,

        $Data
    )

    if (-not $sync -or [string]::IsNullOrWhiteSpace($Scope) -or $null -eq $Data) {
        return
    }

    if ($null -eq $sync.ScanStateCache) {
        $sync.ScanStateCache = [Hashtable]::Synchronized(@{})
    }

    $sync.ScanStateCache[$Scope] = [PSCustomObject]@{
        CapturedUtc = [DateTime]::UtcNow
        Data        = $Data
    }
}

function Clear-WinXStateCache {
    <#
        .SYNOPSIS
            Selectively invalidates cached scan scopes after apply, revert, or rollback mutations.
    #>
    param(
        [string[]]$Scopes = @()
    )

    if (-not $sync) { return }

    if ($null -eq $sync.ScanStateCache) {
        $sync.ScanStateCache = [Hashtable]::Synchronized(@{})
    }

    if ($null -eq $Scopes -or $Scopes.Count -eq 0) {
        $sync.ScanStateCache.Clear()
        if ($sync.ToggleStatusCache) {
            try { $sync.ToggleStatusCache.Clear() } catch { }
        }
        return
    }

    foreach ($scope in $Scopes) {
        if ([string]::IsNullOrWhiteSpace($scope)) { continue }
        $sync.ScanStateCache.Remove($scope)
        if ($scope -eq 'LegacyTweaks') {
            $sync.ScanStateCache.Remove('LegacyTweaks_Partial')
            if ($sync.ToggleStatusCache) {
                try { $sync.ToggleStatusCache.Clear() } catch { }
            }
        }
    }
    $sync.ScanStateCache.Remove('RestorePayload')
}
