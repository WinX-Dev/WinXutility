function Test-WinXRegistryValueMatch {
    param(
        $ActualValue,
        $ExpectedValue,
        [string]$Type = "String"
    )

    if ($null -eq $ActualValue) {
        return $false
    }

    switch ($Type) {
        { $_ -in @("DWord", "QWord") } {
            try {
                if ($ActualValue -is [int32] -and $ActualValue -lt 0) {
                    $actualNum = [int64]([uint32][BitConverter]::ToUInt32([BitConverter]::GetBytes($ActualValue), 0))
                } else {
                    $actualNum = [int64]$ActualValue
                }
                $expectedNum = [int64]$ExpectedValue
                return ($actualNum -eq $expectedNum)
            } catch {
                return ([string]$ActualValue -eq [string]$ExpectedValue)
            }
        }
        "Binary" {
            if ($ActualValue -is [byte[]]) {
                $actualBytes = ($ActualValue | ForEach-Object { $_.ToString() }) -join ","
                return ($actualBytes -eq [string]$ExpectedValue)
            }
            return ([string]$ActualValue -eq [string]$ExpectedValue)
        }
        "MultiString" {
            if ($ActualValue -is [System.Array]) {
                $actualMulti = ($ActualValue | ForEach-Object { [string]$_ }) -join "`n"
                $expectedMulti = if ($ExpectedValue -is [System.Array]) { ($ExpectedValue | ForEach-Object { [string]$_ }) -join "`n" } else { [string]$ExpectedValue }
                return [string]::Equals($actualMulti, $expectedMulti, [System.StringComparison]::OrdinalIgnoreCase)
            }
            return [string]::Equals([string]$ActualValue, [string]$ExpectedValue, [System.StringComparison]::OrdinalIgnoreCase)
        }
        default {
            return [string]::Equals(([string]$ActualValue).Trim(), ([string]$ExpectedValue).Trim(), [System.StringComparison]::OrdinalIgnoreCase)
        }
    }
}

function Test-WinXRegistryEntryMatch {
    param(
        $Entry,
        [string]$ReadErrorAction = "SilentlyContinue"
    )

    $exists = $false
    $rawValue = $null

    if (Test-Path -LiteralPath $Entry.Path -ErrorAction $ReadErrorAction) {
        $item = Get-ItemProperty -LiteralPath $Entry.Path -Name $Entry.Name -ErrorAction SilentlyContinue
        $prop = if ($null -ne $item) { $item.PSObject.Properties[$Entry.Name] } else { $null }
        if ($null -ne $prop) {
            $exists = $true
            $rawValue = $prop.Value
        }
    }

    if ([string]$Entry.Value -eq "<RemoveEntry>") {
        return (-not $exists)
    }

    if (-not $exists) {
        return ([string]$Entry.DefaultState -eq "true")
    }

    $entryType = if ($Entry.Type) { [string]$Entry.Type } else { "String" }
    return (Test-WinXRegistryValueMatch -ActualValue $rawValue -ExpectedValue $Entry.Value -Type $entryType)
}

function Test-WinXExplicitDenyRule {
    param(
        [Parameter(Mandatory)]
        [string]$Path,
        [string]$Sid = "S-1-1-0",
        [string]$RightsPattern = "Write|FullControl"
    )

    if (-not (Test-Path -LiteralPath $Path -ErrorAction SilentlyContinue)) {
        return $false
    }

    try {
        $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
        foreach ($rule in $acl.Access) {
            if ($rule.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Deny) {
                continue
            }

            $ruleSid = ""
            try {
                $ruleSid = $rule.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]).Value
            } catch {
                $ruleSid = [string]$rule.IdentityReference
            }

            $sidMatches = ($ruleSid -eq $Sid) -or ([string]$rule.IdentityReference -match '(^|\\)Everyone$')
            $rightsBits = [int64]$rule.FileSystemRights
            $checkMask = [int64]0
            if ($RightsPattern -match 'Write') {
                $checkMask = $checkMask -bor [int64][System.Security.AccessControl.FileSystemRights]::Write -bor [int64][System.Security.AccessControl.FileSystemRights]::WriteData
            }
            if ($RightsPattern -match 'FullControl') {
                $checkMask = $checkMask -bor [int64][System.Security.AccessControl.FileSystemRights]::FullControl
            }
            if ($RightsPattern -match 'Read') {
                $checkMask = $checkMask -bor [int64][System.Security.AccessControl.FileSystemRights]::Read -bor [int64][System.Security.AccessControl.FileSystemRights]::ReadData
            }
            $rightsMatch = ([string]$rule.FileSystemRights -match $RightsPattern) -or (($checkMask -ne 0) -and (($rightsBits -band $checkMask) -ne 0))
            if ($sidMatches -and $rightsMatch) {
                return $true
            }
        }
    } catch {
        return $false
    }

    return $false
}

function Test-WinXScriptTweakInstalled {
    param(
        [Parameter(Mandatory)]
        [string]$Config
    )

    switch ($Config) {
        "WPFTweaksRightClickMenu" {
            return [bool](Test-Path -LiteralPath "HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" -ErrorAction SilentlyContinue)
        }
        "WPFTweaksDisableExplorerAutoDiscovery" {
            $allFolders = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell"
            if (-not (Test-Path -LiteralPath $allFolders -ErrorAction SilentlyContinue)) { return $false }
            $item = Get-ItemProperty -LiteralPath $allFolders -Name "FolderType" -ErrorAction SilentlyContinue
            return ([string]$item.FolderType -eq "NotSpecified")
        }
        "WPFTweaksDisableStoreSearch" {
            $storeDb = Join-Path $Env:LocalAppData "Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState\store.db"
            return (Test-WinXExplicitDenyRule -Path $storeDb -RightsPattern "FullControl|Write|Read")
        }
        "WPFTweaksSvcHostSplitting" {
            $ctrlPath = "HKLM:\SYSTEM\CurrentControlSet\Control"
            if (-not (Test-Path -LiteralPath $ctrlPath -ErrorAction SilentlyContinue)) { return $false }
            $item = Get-ItemProperty -LiteralPath $ctrlPath -Name "SvcHostSplitThresholdInKB" -ErrorAction SilentlyContinue
            $prop = if ($null -ne $item) { $item.PSObject.Properties["SvcHostSplitThresholdInKB"] } else { $null }
            if ($null -eq $prop) { return $false }
            $val = [int64]$prop.Value
            if ($val -le 3670016) { return $false }
            $ramKB = 0
            try {
                $totalBytes = (Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue | Measure-Object Capacity -Sum).Sum
                if (-not $totalBytes -or $totalBytes -le 0) {
                    $csMem = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($csMem -and $csMem.TotalPhysicalMemory) { $totalBytes = [uint64]$csMem.TotalPhysicalMemory }
                }
                if ($totalBytes -gt 0) {
                    $ramKB = [int64][math]::Floor($totalBytes / 1KB)
                }
            } catch {
                $ramKB = 0
            }
            return ($ramKB -le 0 -or $val -ge $ramKB)
        }
        "WPFTweaksLogiBlock" {
            $programFiles64 = if ($Env:ProgramW6432) { $Env:ProgramW6432 } else { $Env:ProgramFiles }
            $logiPath = Join-Path $programFiles64 "LogiDownloadAssistant"
            return (Test-WinXExplicitDenyRule -Path $logiPath -RightsPattern "Write|FullControl")
        }
        "WPFTweaksRazerBlock" {
            $razerPath = Join-Path $Env:SystemRoot "Installer\Razer"
            return (Test-WinXExplicitDenyRule -Path $razerPath -RightsPattern "Write|FullControl")
        }
        "WPFTweaksBlockAdobeNet" {
            $hostsPath = Join-Path $Env:SystemRoot "System32\drivers\etc\hosts"
            if (-not (Test-Path -LiteralPath $hostsPath -ErrorAction SilentlyContinue)) { return $false }
            $hostsRaw = Get-Content -LiteralPath $hostsPath -Raw -ErrorAction SilentlyContinue
            return [bool]($hostsRaw -and ($hostsRaw -match '# BEGIN WinX-AdobeBlock|#New Ver'))
        }
        "WPFTweaksTeredo" {
            try {
                if (Get-Command Get-NetTeredoConfiguration -ErrorAction SilentlyContinue) {
                    $teredoCfg = Get-NetTeredoConfiguration -ErrorAction SilentlyContinue
                    if ($teredoCfg -and ([string]$teredoCfg.Type -ieq 'Disabled')) { return $true }
                }
            } catch { }
            $teredoReg = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters"
            if (Test-Path -LiteralPath $teredoReg -ErrorAction SilentlyContinue) {
                $teredoOut = netsh interface teredo show state 2>$null | Out-String
                if ($teredoOut -match '(?i)(?:Type|Tipe|Typ|Jenis|Tipo)\s*:\s*(?:disabled|nonaktif|deaktiviert|desactivado)') { return $true }
            }
            return $false
        }
        "WPFTweaksReservedStorage" {
            $rmPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\ReserveManager"
            if (-not (Test-Path -LiteralPath $rmPath -ErrorAction SilentlyContinue)) { return $false }
            $item = Get-ItemProperty -LiteralPath $rmPath -Name "ShippedWithReserves" -ErrorAction SilentlyContinue
            $prop = if ($null -ne $item) { $item.PSObject.Properties["ShippedWithReserves"] } else { $null }
            return ($null -ne $prop -and [int64]$prop.Value -eq 0)
        }
        "WPFTweaksRemoveEdge" {
            $candidates = @()
            if (${Env:ProgramFiles(x86)}) { $candidates += (Join-Path ${Env:ProgramFiles(x86)} "Microsoft\Edge\Application\msedge.exe") }
            if ($Env:ProgramFiles) { $candidates += (Join-Path $Env:ProgramFiles "Microsoft\Edge\Application\msedge.exe") }
            if ($candidates.Count -eq 0) { return $false }
            foreach ($edgeExe in $candidates) {
                if (Test-Path -LiteralPath $edgeExe -ErrorAction SilentlyContinue) {
                    return $false
                }
            }
            return $true
        }
        "WPFTweaksRemoveOneDrive" {
            $oneDriveExes = @(
                (Join-Path $Env:LocalAppData "Microsoft\OneDrive\OneDrive.exe"),
                (Join-Path $Env:ProgramFiles "Microsoft OneDrive\OneDrive.exe")
            )
            if (${Env:ProgramFiles(x86)}) {
                $oneDriveExes += (Join-Path ${Env:ProgramFiles(x86)} "Microsoft OneDrive\OneDrive.exe")
            }
            foreach ($exe in $oneDriveExes) {
                if (Test-Path -LiteralPath $exe -ErrorAction SilentlyContinue) {
                    return $false
                }
            }
            $oneSync = Get-Service -Name "OneSyncSvc" -ErrorAction SilentlyContinue
            if ($oneSync -and [string]$oneSync.StartType -ne "Disabled") {
                return $false
            }
            return $true
        }
        "WPFTweaksWindowsAI" {
            $aiSvc = Get-Service -Name "WSAIFabricSvc" -ErrorAction SilentlyContinue
            if ($aiSvc -and [string]$aiSvc.StartType -ne "Disabled") {
                return $false
            }
            $aiPolicies = @(
                @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot"; Name = "TurnOffWindowsCopilot"; Expected = "1" },
                @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI"; Name = "DisableAIDataAnalysis"; Expected = "1" },
                @{ Path = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI"; Name = "AllowRecallEnablement"; Expected = "0" }
            )
            foreach ($p in $aiPolicies) {
                $item = if (Test-Path -LiteralPath $p.Path -ErrorAction SilentlyContinue) { Get-ItemProperty -LiteralPath $p.Path -Name $p.Name -ErrorAction SilentlyContinue } else { $null }
                $prop = if ($null -ne $item) { $item.PSObject.Properties[$p.Name] } else { $null }
                if ($null -eq $prop -or [string]$prop.Value -ne $p.Expected) {
                    return $false
                }
            }
            return $true
        }
        "WPFTweaksDisableBitLocker" {
            # Never auto-select to avoid unexpectedly encrypting an unencrypted drive
            return $false
        }
        default {
            # Non-reversible maintenance/one-way actions (Widget)
            return $false
        }
    }
}

function Invoke-WinXCurrentSystem {
    param(
        [ValidateSet("tweaks")]
        [string]$CheckBox = "tweaks",
        [switch]$BypassToggleStatusCache,
        [switch]$StopOnReadError
    )

    if (!(Test-Path 'HKU:\')) { $null = (New-PSDrive -PSProvider Registry -Name HKU -Root HKEY_USERS) }
    $readErrorAction = if ($StopOnReadError) { "Stop" } else { "SilentlyContinue" }

    $scriptCheckedTweaks = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
        "WPFTweaksRightClickMenu",
        "WPFTweaksDisableExplorerAutoDiscovery",
        "WPFTweaksDisableStoreSearch",
        "WPFTweaksSvcHostSplitting",
        "WPFTweaksLogiBlock",
        "WPFTweaksRazerBlock",
        "WPFTweaksBlockAdobeNet",
        "WPFTweaksTeredo",
        "WPFTweaksReservedStorage",
        "WPFTweaksRemoveEdge",
        "WPFTweaksRemoveOneDrive",
        "WPFTweaksWindowsAI",
        "WPFTweaksDisableBitLocker"
    ), [StringComparer]::OrdinalIgnoreCase)

    foreach ($prop in $sync.configs.tweaks.PSObject.Properties) {
        $Config = $prop.Name
        $entry = $prop.Value
        $registryKeys = @($entry.registry | Where-Object { $null -ne $_ })
        $serviceKeys = @($entry.service | Where-Object { $null -ne $_ })
        $entryType = [string]$entry.Type

        if ($entryType -eq "Combobox" -or $entryType -eq "Button" -or $entryType -eq "ToggleButton") {
            continue
        }

        if (Get-Command Get-WinXTweakCompatibility -ErrorAction SilentlyContinue) {
            $compat = Get-WinXTweakCompatibility -Key $Config
            if ($compat -and (-not [bool]$compat.Supported)) {
                continue
            }
        }

        if ($entryType -eq "Toggle") {
            if ($registryKeys.Count -gt 0 -and (Get-WinXToggleStatus $Config -BypassCache:$BypassToggleStatusCache -StopOnReadError:$StopOnReadError)) {
                Write-Output $Config
            }
            continue
        }

        $hasDeclarativeChecks = ($registryKeys.Count -gt 0 -or $serviceKeys.Count -gt 0)
        $hasScriptCheck = $scriptCheckedTweaks.Contains($Config)
        if (-not $hasDeclarativeChecks -and -not $hasScriptCheck) {
            continue
        }

        $allMatch = $true

        if ($registryKeys.Count -gt 0) {
            foreach ($tweak in $registryKeys) {
                $regMatched = $false
                if ($Config -eq "WPFTweaksWindowsAI" -and $tweak.Name -eq "SettingsPageVisibility") {
                    if (Test-Path -LiteralPath $tweak.Path -ErrorAction $readErrorAction) {
                        $spItem = Get-ItemProperty -LiteralPath $tweak.Path -Name "SettingsPageVisibility" -ErrorAction SilentlyContinue
                        if ($spItem -and ([string]$spItem.SettingsPageVisibility -match 'aicomponents')) {
                            $regMatched = $true
                        }
                    }
                } else {
                    $regMatched = Test-WinXRegistryEntryMatch -Entry $tweak -ReadErrorAction $readErrorAction
                }
                if (-not $regMatched) {
                    $allMatch = $false
                    break
                }
            }
        }

        if ($allMatch -and $serviceKeys.Count -gt 0) {
            $existingServiceCount = 0
            foreach ($tweak in $serviceKeys) {
                $Service = $null
                try {
                    $Service = Get-Service -Name $tweak.Name -ErrorAction $readErrorAction
                } catch {
                    if ($StopOnReadError -and $_.FullyQualifiedErrorId -like "NoServiceFoundForGivenName*") {
                        $allMatch = $false
                        break
                    }
                    throw
                }

                if (-not $Service) {
                    if ($StopOnReadError) {
                        $allMatch = $false
                        break
                    }
                    continue
                }

                $existingServiceCount++
                if ([string]$tweak.StartupType -ne [string]$Service.StartType) {
                    $allMatch = $false
                    break
                }
            }

            if ($existingServiceCount -eq 0) {
                $allMatch = $false
            }
        }

        if ($allMatch -and $hasScriptCheck) {
            if (-not (Test-WinXScriptTweakInstalled -Config $Config)) {
                $allMatch = $false
            }
        }

        if ($allMatch) {
            Write-Output $Config
        }
    }
}

function Get-WinXLegacyModifiedDetails {
    <#
    .SYNOPSIS
        Pure worker helper that inspects tweaks.json against the live PC state and returns
        detailed active and partial modifications (including Combobox preferences, active
        Toggles, static DNS, and multi-entry tweaks) for the unified Restore Hub.
    #>
    param(
        [switch]$IncludePartial,
        [switch]$ForceRefresh
    )

    if ((Get-Command Get-WinXCachedState -ErrorAction SilentlyContinue)) {
        $cacheKey = if ($IncludePartial) { 'LegacyTweaks_Partial' } else { 'LegacyTweaks' }
        $cachedLegacy = Get-WinXCachedState -Scope $cacheKey -MaxAgeSeconds 25 -ForceRefresh:$ForceRefresh
        if ($null -ne $cachedLegacy) {
            return $cachedLegacy
        }
    }

    if (!(Test-Path 'HKU:\')) { $null = (New-PSDrive -PSProvider Registry -Name HKU -Root HKEY_USERS) }

    $results = [System.Collections.Generic.List[object]]::new()
    $oneWayKeys = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
        "WPFTweaksRemoveEdge",
        "WPFTweaksRemoveOneDrive",
        "WPFTweaksDisableBitLocker"
    ), [StringComparer]::OrdinalIgnoreCase)

    $scriptCheckedTweaks = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
        "WPFTweaksRightClickMenu",
        "WPFTweaksDisableExplorerAutoDiscovery",
        "WPFTweaksDisableStoreSearch",
        "WPFTweaksSvcHostSplitting",
        "WPFTweaksLogiBlock",
        "WPFTweaksRazerBlock",
        "WPFTweaksBlockAdobeNet",
        "WPFTweaksTeredo",
        "WPFTweaksReservedStorage",
        "WPFTweaksRemoveEdge",
        "WPFTweaksRemoveOneDrive",
        "WPFTweaksWindowsAI"
    ), [StringComparer]::OrdinalIgnoreCase)

    $existingServicesMap = @{}
    try {
        foreach ($svc in (Get-Service -ErrorAction SilentlyContinue)) {
            $existingServicesMap[[string]$svc.Name] = [string]$svc.StartType
        }
    } catch { }

    foreach ($prop in $sync.configs.tweaks.PSObject.Properties) {
        $key = [string]$prop.Name
        $entry = $prop.Value
        $entryType = if ($entry.Type) { [string]$entry.Type } else { "Checkbox" }
        $displayName = if ($entry.Content) { [string]$entry.Content } else { $key }
        $category = if ($entry.Category) { ([string]$entry.Category -replace '^.*?__', '') } else { "General" }

        if ($entryType -eq "Button" -or $entryType -eq "ToggleButton") {
            continue
        }

        if ($key -ne 'WPFTweaksHiber' -and (Get-Command Get-WinXTweakCompatibility -ErrorAction SilentlyContinue)) {
            $compat = Get-WinXTweakCompatibility -Key $key
            if ($compat -and (-not [bool]$compat.Supported)) {
                continue
            }
        }

        if ($entryType -eq "Combobox") {
            if ($key -eq "WPFchangedns") {
                try {
                    $staticAdapters = [System.Collections.Generic.List[string]]::new()
                    $upAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "Up" -and $_.InterfaceType -ne 24 -and $_.Name -notmatch 'Loopback' })
                    foreach ($adp in $upAdapters) {
                        $regIf4 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adp.InterfaceGuid)"
                        $nsProp4 = if (Test-Path -LiteralPath $regIf4) { Get-ItemProperty -LiteralPath $regIf4 -Name "NameServer" -ErrorAction SilentlyContinue } else { $null }
                        $regIf6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\$($adp.InterfaceGuid)"
                        $nsProp6 = if (Test-Path -LiteralPath $regIf6) { Get-ItemProperty -LiteralPath $regIf6 -Name "NameServer" -ErrorAction SilentlyContinue } else { $null }
                        $dnsParts = [System.Collections.Generic.List[string]]::new()
                        if ($nsProp4 -and -not [string]::IsNullOrWhiteSpace([string]$nsProp4.NameServer)) {
                            $dnsParts.Add("IPv4=$($nsProp4.NameServer)")
                        }
                        if ($nsProp6 -and -not [string]::IsNullOrWhiteSpace([string]$nsProp6.NameServer)) {
                            $dnsParts.Add("IPv6=$($nsProp6.NameServer)")
                        }
                        if ($dnsParts.Count -gt 0) {
                            $staticAdapters.Add("$($adp.Name): $($dnsParts -join ', ')")
                        }
                    }
                    if ($staticAdapters.Count -gt 0) {
                        $results.Add([pscustomobject]@{
                            Source       = "Tweaks"
                            Kind         = "DNS"
                            Key          = $key
                            Title        = "Static DNS Configuration"
                            Category     = $category
                            MatchStatus  = "ACTIVE"
                            IsReversible = $true
                            RevertAction = "Reset DNS to DHCP"
                            Detail       = "Static DNS on $($staticAdapters -join ' | ')"
                        })
                    }
                } catch { }
            }
            continue
        }

        if ($entryType -eq "Toggle") {
            $regKeys = @($entry.registry | Where-Object { $null -ne $_ })
            if ($regKeys.Count -gt 0 -and (Get-WinXToggleStatus $key -BypassCache)) {
                $pathsSummary = ($regKeys | Select-Object -First 3 | ForEach-Object { "$($_.Path)\$($_.Name)=$($_.Value)" }) -join "; "
                $results.Add([pscustomobject]@{
                    Source       = "Tweaks"
                    Kind         = "Toggle"
                    Key          = $key
                    Title        = $displayName
                    Category     = $category
                    MatchStatus  = "ACTIVE"
                    IsReversible = $true
                    RevertAction = "Disable Toggle (Undo)"
                    Detail       = $pathsSummary
                })
            }
            continue
        }

        $registryKeys = @($entry.registry | Where-Object { $null -ne $_ })
        $serviceKeys = @($entry.service | Where-Object { $null -ne $_ })
        $hasScriptCheck = $scriptCheckedTweaks.Contains($key)

        $totalChecks = 0
        $matchedChecks = 0
        $matchedNotes = [System.Collections.Generic.List[string]]::new()

        foreach ($reg in $registryKeys) {
            if (([string]$reg.Value -eq '<RemoveEntry>') -and ([string]$reg.OriginalValue -eq '<RemoveEntry>')) {
                continue
            }
            $totalChecks++
            $isMatch = $false
            if ($key -eq "WPFTweaksWindowsAI" -and $reg.Name -eq "SettingsPageVisibility") {
                if (Test-Path -LiteralPath $reg.Path -ErrorAction SilentlyContinue) {
                    $spItem = Get-ItemProperty -LiteralPath $reg.Path -Name "SettingsPageVisibility" -ErrorAction SilentlyContinue
                    if ($spItem -and ([string]$spItem.SettingsPageVisibility -match 'aicomponents')) {
                        $isMatch = $true
                    }
                }
            } else {
                $isMatch = Test-WinXRegistryEntryMatch -Entry $reg -ReadErrorAction "SilentlyContinue"
            }
            if ($isMatch) {
                $matchedChecks++
                if ($matchedNotes.Count -lt 3) {
                    $matchedNotes.Add("$($reg.Name)=$($reg.Value)")
                }
            }
        }

        foreach ($svc in $serviceKeys) {
            if (([string]$svc.StartupType) -eq ([string]$svc.OriginalType)) {
                continue
            }
            $svcName = [string]$svc.Name
            if ($existingServicesMap.ContainsKey($svcName)) {
                $totalChecks++
                if ($existingServicesMap[$svcName] -eq [string]$svc.StartupType) {
                    $matchedChecks++
                    if ($matchedNotes.Count -lt 3) {
                        $matchedNotes.Add("Svc:$svcName=$($svc.StartupType)")
                    }
                }
            }
        }

        $scriptMatched = $false
        if ($hasScriptCheck) {
            $totalChecks++
            if (Test-WinXScriptTweakInstalled -Config $key) {
                $matchedChecks++
                $scriptMatched = $true
                if ($matchedNotes.Count -lt 3) {
                    $matchedNotes.Add("ScriptState=Active")
                }
            }
        }

        if ($totalChecks -eq 0 -or $matchedChecks -eq 0) {
            continue
        }

        $isFullMatch = ($matchedChecks -eq $totalChecks)
        if (-not $isFullMatch -and -not $IncludePartial) {
            continue
        }

        # Ignore noisy false-positive single-entry overlap on huge multi-key tweaks unless >= 2 items or single-check tweak
        if (-not $isFullMatch -and $totalChecks -ge 6 -and $matchedChecks -lt 2) {
            continue
        }

        $isReversible = -not $oneWayKeys.Contains($key)
        $statusTag = if ($isFullMatch) { "ACTIVE" } else { "PARTIAL ($matchedChecks/$totalChecks)" }
        $revertLabel = if (-not $isReversible) {
            "One-Way / Manual Reinstall Required"
        } elseif ($key -eq "WPFTweaksWindowsAI") {
            "Restore Policies & WSAIFabricSvc (Manual Recall/Copilot App)"
        } elseif ($key -eq "WPFTweaksWidget") {
            "Restore Policies & Taskbar Widgets"
        } else {
            "Undo Tweak to Windows Default"
        }

        $results.Add([pscustomobject]@{
            Source       = "Tweaks"
            Kind         = "Tweak"
            Key          = $key
            Title        = $displayName
            Category     = $category
            MatchStatus  = $statusTag
            IsReversible = $isReversible
            RevertAction = $revertLabel
            Detail       = "$($matchedChecks)/$($totalChecks) checks active: $($matchedNotes -join ', ')"
        })
    }

    $legacyArr = $results.ToArray()
    if ((Get-Command Set-WinXCachedState -ErrorAction SilentlyContinue)) {
        $cacheKey = if ($IncludePartial) { 'LegacyTweaks_Partial' } else { 'LegacyTweaks' }
        Set-WinXCachedState -Scope $cacheKey -Data $legacyArr
    }
    return $legacyArr
}
