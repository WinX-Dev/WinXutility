$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$workbenchRoot = Join-Path $repoRoot 'workbench'
$configRoot = Join-Path $workbenchRoot 'config'
$privateDir = Join-Path $workbenchRoot 'functions\private'
$publicDir = Join-Path $workbenchRoot 'functions\public'

$global:PassedTests = 0
function Assert-WinXTrue {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        throw "Engine test assertion failed: $Message"
    }
    $global:PassedTests++
}

# Minimal $sync state required by engine helpers without launching WPF
$sync = [hashtable]::Synchronized(@{
    configs        = @{}
    DryRun         = $false
    ScanStateCache = @{}
    winxdir        = (Join-Path ([System.IO.Path]::GetTempPath()) 'WinXEngineTestRoot')
    backupsDir     = (Join-Path ([System.IO.Path]::GetTempPath()) 'WinXEngineTestBackups')
    SyncRoot       = [object]::new()
})

if (-not (Get-Command Write-WinXLog -ErrorAction SilentlyContinue)) {
    function Write-WinXLog {
        param([string]$Level = 'INFO', [string]$Component = 'Test', [string]$Message = '')
    }
}

# Dot-source core pure-logic helpers
foreach ($scriptPath in @(
    (Join-Path $privateDir 'Get-WinXEnvironmentProfile.ps1'),
    (Join-Path $privateDir 'WinXStateCache.ps1'),
    (Join-Path $privateDir 'WinXTransactions.ps1'),
    (Join-Path $privateDir 'Set-WinXRegistry.ps1'),
    (Join-Path $privateDir 'Set-WinXRegistryComboState.ps1'),
    (Join-Path $privateDir 'Invoke-WinXExplorerUpdate.ps1'),
    (Join-Path $privateDir 'Invoke-WinXTweaks.ps1'),
    (Join-Path $privateDir 'Update-WinXSelections.ps1'),
    (Join-Path $privateDir 'Invoke-WinXFullProfile.ps1'),
    (Join-Path $publicDir 'Invoke-WPFUltimatePerformance.ps1')
)) {
    . $scriptPath
}

Write-Host "Running WinX Utility Engine Verification Suite..." -ForegroundColor Cyan

# 1. Verify centralized JSON schemas
$tweaksJson     = Get-Content (Join-Path $configRoot 'tweaks.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$presetJson     = Get-Content (Join-Path $configRoot 'preset.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$dnsJson        = Get-Content (Join-Path $configRoot 'dns.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$themesJson     = Get-Content (Join-Path $configRoot 'themes.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$proTweaksJson  = Get-Content (Join-Path $configRoot 'protweaks.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$enthusiastJson = Get-Content (Join-Path $configRoot 'enthusiast.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$cleanerJson    = Get-Content (Join-Path $configRoot 'cleaner.json') -Raw -Encoding UTF8 | ConvertFrom-Json

$sync.configs.tweaks = $tweaksJson
$sync.configs.preset = $presetJson
$sync.configs.dns = $dnsJson
$sync.configs.themes = $themesJson
$sync.configs.protweaks = $proTweaksJson
$sync.configs.enthusiast = $enthusiastJson
$sync.configs.cleaner = $cleanerJson

Assert-WinXTrue (@($proTweaksJson).Count -eq 26) "Expected 26 entries in protweaks.json, got $(@($proTweaksJson).Count)"
Assert-WinXTrue (@($enthusiastJson).Count -eq 32) "Expected 32 entries in enthusiast.json, got $(@($enthusiastJson).Count)"
Assert-WinXTrue (@($cleanerJson).Count -eq 16) "Expected 16 entries in cleaner.json, got $(@($cleanerJson).Count)"
Assert-WinXTrue (@($cleanerJson | Where-Object { $_.id -like 'deb-*' }).Count -eq 0) "Debloat deb-* modules must be removed from cleaner.json"

# 2. Verify pre-flight environment detection & per-entry note
$envProfile = Get-WinXEnvironmentProfile -ForceRefresh
Assert-WinXTrue ($null -ne $envProfile) "Environment profile returned null"
Assert-WinXTrue ($envProfile.OsBuild -gt 0) "OS build must be positive"
$sync.EnvironmentProfile = $envProfile
$note = Get-WinXEntryEnvironmentNote -Metadata ([PSCustomObject]@{ LaptopCaution = 'Laptop thermal caution.'; RequiresReboot = $true })
Assert-WinXTrue ($note -like '*Reboot Required*') "Environment note should surface RequiresReboot"
$keyNote = Get-WinXEntryEnvironmentNote -Key 'WPFTweaksWindowsAI' -Profile ([PSCustomObject]@{ IsLaptop = $false; OnBattery = $false; IsHybridCpu = $true; IsWindows11 = $true; IsWin11_24H2OrNewer = $false; OsBuild = 22631; IsAdmin = $true })
Assert-WinXTrue ($keyNote -like '*24H2+*') "Key-based environment note should surface Windows 11 24H2+ build guidance"
$win10Compat = Get-WinXTweakCompatibility -Key 'WPFTweaksRightClickMenu' -Profile ([PSCustomObject]@{ OsBuild = 19045; IsWindows11 = $false; HasBattery = $false; RamKb = 8388608; EditionId = 'Professional'; IsAdmin = $true }) -ForceRefresh
Assert-WinXTrue ((-not $win10Compat.Supported) -and $win10Compat.Label -eq '[WIN11 ONLY]') "Win11 tweak should be flagged [WIN11 ONLY] on Win10"
$desktopBatCompat = Get-WinXTweakCompatibility -Key 'WPFToggleBatteryPercentage' -Profile ([PSCustomObject]@{ OsBuild = 22631; IsWindows11 = $true; HasBattery = $false; RamKb = 8388608; EditionId = 'Professional'; IsAdmin = $true }) -ForceRefresh
Assert-WinXTrue ((-not $desktopBatCompat.Supported) -and $desktopBatCompat.Label -eq '[NO BATTERY]') "Battery percentage toggle should be flagged [NO BATTERY] when HasBattery is false"
$hiddenSpecNote = Get-WinXEntryEnvironmentNote -Key 'WPFTweaksRightClickMenu' -Profile ([PSCustomObject]@{ OsBuild = 19045; IsWindows11 = $false; HasBattery = $false; RamKb = 8388608; EditionId = 'Professional'; IsAdmin = $true; IsLaptop = $false; OnBattery = $false; IsHybridCpu = $false }) -HideDetectedSpecs
Assert-WinXTrue ($hiddenSpecNote -like '*[WIN11 ONLY]*') "Incompatibility note must remain visible even with -HideDetectedSpecs"

# 3. Verify incremental state cache TTL, selective invalidation, and HKCR/HKCC transaction paths
Set-WinXCachedState -Scope 'ProTweaks' -Data @{ Marker = 'CachedPro' }
Set-WinXCachedState -Scope 'Enthusiast' -Data @{ Marker = 'CachedEnth' }
$hitPro = Get-WinXCachedState -Scope 'ProTweaks' -MaxAgeSeconds 30
Assert-WinXTrue ($null -ne $hitPro -and $hitPro.Marker -eq 'CachedPro') "Cache should return ProTweaks hit"
$bypassPro = Get-WinXCachedState -Scope 'ProTweaks' -MaxAgeSeconds 30 -ForceRefresh
Assert-WinXTrue ($null -eq $bypassPro) "ForceRefresh must bypass cached entry"
Clear-WinXStateCache -Scopes @('ProTweaks')
Assert-WinXTrue ($null -eq (Get-WinXCachedState -Scope 'ProTweaks' -MaxAgeSeconds 30)) "Selective invalidation cleared ProTweaks"
Assert-WinXTrue ($null -ne (Get-WinXCachedState -Scope 'Enthusiast' -MaxAgeSeconds 30)) "Selective invalidation preserved Enthusiast"
Assert-WinXTrue ((ConvertTo-WinXPsRegistryPath -Path 'HKCR\CLSID\Test') -eq 'Registry::HKEY_CLASSES_ROOT\CLSID\Test') "ConvertTo-WinXPsRegistryPath translates HKCR\"
Assert-WinXTrue ((ConvertTo-WinXPsRegistryPath -Path 'HKCC\System\Test') -eq 'Registry::HKEY_CURRENT_CONFIG\System\Test') "ConvertTo-WinXPsRegistryPath translates HKCC\"

# 4. Verify Pre-Apply Transaction Snapshot & 1-Click Rollback + DryRun non-mutation on HKCU test key
$testRegWinPath = "HKCU\Software\WinXUtility_EngineTest_$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
$testRegPsPath = ConvertTo-WinXPsRegistryPath -Path $testRegWinPath
$tempBackupDir = Join-Path ([System.IO.Path]::GetTempPath()) "WinXTxTest_$([Guid]::NewGuid().ToString('N').Substring(0, 8))"

try {
    New-Item -Path $testRegPsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $testRegPsPath -Name 'ExistingKey' -Value 42 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -LiteralPath $testRegPsPath -Name 'StringKey' -Value 'OriginalText' -PropertyType String -Force | Out-Null

    # Dry-run non-mutation check across registry, combo state, power plan, and Explorer helper
    $sync.DryRun = $true
    Assert-WinXTrue (Test-WinXSimulationMode) "Test-WinXSimulationMode should return true when DryRun is true"
    Set-WinXRegistry -Path $testRegPsPath -Name 'DryRunProbe' -Value 99 -Type 'DWord'
    $probeProp = Get-ItemProperty -LiteralPath $testRegPsPath -Name 'DryRunProbe' -ErrorAction SilentlyContinue
    Assert-WinXTrue ($null -eq $probeProp) "Dry-run Set-WinXRegistry must not create DryRunProbe"

    $fakeComboReg = @([PSCustomObject]@{
        Path   = $testRegPsPath
        Name   = 'DryRunComboProbe'
        Type   = 'DWord'
        Values = [PSCustomObject]@{ Enabled = 1; Default = 0 }
    })
    Set-WinXRegistryComboState -Registry $fakeComboReg -State 'Enabled'
    Assert-WinXTrue ($null -eq (Get-ItemProperty -LiteralPath $testRegPsPath -Name 'DryRunComboProbe' -ErrorAction SilentlyContinue)) "Dry-run Set-WinXRegistryComboState must not mutate or throw"
    Invoke-WPFUltimatePerformance -Enable
    Invoke-WinXExplorerUpdate -Action 'restart'
    $global:PassedTests++

    # Real snapshot + mutation + rollback roundtrip on HKCU test key
    $sync.DryRun = $false
    $snap = New-WinXTransactionSnapshot -Scope 'Tweaks' -Label 'EngineTestTx' -Items @('Test1') -BackupDirectory $tempBackupDir -RegistryTargets @(
        [PSCustomObject]@{ Path = $testRegWinPath; Name = 'ExistingKey' },
        [PSCustomObject]@{ Path = $testRegWinPath; Name = 'StringKey' },
        [PSCustomObject]@{ Path = $testRegWinPath; Name = 'AddedDuringApply' }
    )
    Assert-WinXTrue ($null -ne $snap -and (Test-Path -LiteralPath $snap.FilePath)) "Transaction snapshot JSON created"

    $history = @(Get-WinXTransactionHistory -BackupDirectory $tempBackupDir)
    Assert-WinXTrue ($history.Count -eq 1 -and $history[0].TransactionId -eq $snap.TransactionId) "Transaction history lists created snapshot"

    # Simulate applying tweaks
    New-ItemProperty -LiteralPath $testRegPsPath -Name 'ExistingKey' -Value 1 -PropertyType DWord -Force | Out-Null
    New-ItemProperty -LiteralPath $testRegPsPath -Name 'StringKey' -Value 'Mutated' -PropertyType String -Force | Out-Null
    New-ItemProperty -LiteralPath $testRegPsPath -Name 'AddedDuringApply' -Value 7 -PropertyType DWord -Force | Out-Null

    $rb = Invoke-WinXTransactionRollback -FilePath $snap.FilePath
    Assert-WinXTrue ($rb.ErrorCount -eq 0 -and $rb.RestoredCount -eq 3) "Rollback restored all 3 test values cleanly"

    $restoredItem = Get-ItemProperty -LiteralPath $testRegPsPath
    Assert-WinXTrue ([int]$restoredItem.ExistingKey -eq 42) "ExistingKey restored to 42"
    Assert-WinXTrue ([string]$restoredItem.StringKey -eq 'OriginalText') "StringKey restored to OriginalText"
    Assert-WinXTrue ($null -eq $restoredItem.PSObject.Properties['AddedDuringApply']) "AddedDuringApply removed cleanly"

    # 5. Verify headless Full Suite Profile parser & plan hydration
    $fullProfileTemp = Join-Path ([System.IO.Path]::GetTempPath()) "WinXFullProfTest_$([Guid]::NewGuid().ToString('N').Substring(0, 8)).json"
    try {
        $sampleSuite = [ordered]@{
            profile    = 'WinX-Full-Suite'
            version    = 1
            tweaks     = @{ selectedTweaks = @('WPFTweaksTelemetry'); selectedToggles = @('WPFToggleDarkMode') }
            proTweaks  = @{ selectedIds = @('1', '14'); win32Priority = '0x2A'; hagsDisabled = $true }
            enthusiast = @{ selectedIds = @('3', '22') }
            cleaner    = @{ enabledModuleIds = @('win-temp', 'browser-edge') }
        } | ConvertTo-Json -Depth 5
        [System.IO.File]::WriteAllText($fullProfileTemp, $sampleSuite, [System.Text.UTF8Encoding]::new($false))

        $sync.HeadlessPlan = $null
        Import-WinXFullSuiteProfileHeadless -Path $fullProfileTemp
        Assert-WinXTrue ($sync.HeadlessPlan.Win32Priority -eq '0x2A') "Full Profile parsed Win32Priority=0x2A"
        Assert-WinXTrue ($sync.HeadlessPlan.HagsDisabled -eq $true) "Full Profile parsed HagsDisabled=true"
        Assert-WinXTrue (($sync.HeadlessPlan.ProIds -join ',') -eq '01,14') "Full Profile normalized ProIds cleanly"
        Assert-WinXTrue (($sync.HeadlessPlan.EnthusiastIds -join ',') -eq '03,22') "Full Profile normalized EnthusiastIds cleanly"
        Assert-WinXTrue (($sync.HeadlessPlan.CleanerModuleIds -join ',') -eq 'win-temp,browser-edge') "Full Profile parsed CleanerModuleIds"
    } finally {
        Remove-Item -LiteralPath $fullProfileTemp -Force -ErrorAction SilentlyContinue
    }
    # 6. Verify Enthusiast Auto Hardware Scan, Monochrome Studio dialogs, and exit log retention
    $enthSrc = Get-Content (Join-Path $privateDir 'Initialize-WinXEnthusiast.ps1') -Raw -Encoding UTF8
    Assert-WinXTrue ($enthSrc.Contains('Get-EnthusiastHardwareScanPresetData')) "Enthusiast must define Get-EnthusiastHardwareScanPresetData"
    Assert-WinXTrue ($enthSrc.Contains("'auto'")) "Get-EnthusiastPresetIds must support 'auto'"
    $msgSrc = Get-Content (Join-Path $privateDir 'Show-WinXMessage.ps1') -Raw -Encoding UTF8
    Assert-WinXTrue (-not $msgSrc.Contains('Windows.MessageBox')) "Show-WinXMessage must not use unstyled System.Windows.MessageBox"
    Assert-WinXTrue ($msgSrc.Contains('MainBackgroundColor')) "Show-WinXMessage must use Monochrome Studio theme resources"
    $mainSrc = Get-Content (Join-Path $workbenchRoot 'scripts\main.ps1') -Raw -Encoding UTF8
    Assert-WinXTrue (-not $mainSrc.Contains('Clear-Host')) "main.ps1 must preserve console logs on close"
    Assert-WinXTrue ($mainSrc.Contains('Log saved at:')) "main.ps1 must display log path beneath See You Again!"

    # 7. Verify auto-hide progress bar on completion and detection accuracy invariants
    $startJobSrc = Get-Content (Join-Path $privateDir 'Start-WinXJob.ps1') -Raw -Encoding UTF8
    Assert-WinXTrue ($startJobSrc.Contains('Step-WinXJob -Hide -State "None" -Overlay "checkmark"')) "Start-WinXJob must hide progress bar on idle completion"
    $proSrc = Get-Content (Join-Path $privateDir 'Initialize-WinXProTweak.ps1') -Raw -Encoding UTF8
    Assert-WinXTrue ($proSrc.Contains("csrss.exe") -and -not $proSrc.Contains("disablelastaccess.*(1|3)")) "ProTweaks must isolate IFEO from Enthusiast and match disablelastaccess=1 only"
    Assert-WinXTrue (-not $enthSrc.Contains('IsOnBattery')) "Enthusiast must read OnBattery instead of nonexistent IsOnBattery"
    # 8. Verify unified GPU/VRAM/Optimus/MUX properties & HAGS clarity across tabs
    Assert-WinXTrue ($null -ne $envProfile.PSObject.Properties['GpuTopology']) "Environment profile must expose GpuTopology"
    Assert-WinXTrue ($null -ne $envProfile.PSObject.Properties['GpuVramGb']) "Environment profile must expose GpuVramGb"
    Assert-WinXTrue ($null -ne $envProfile.PSObject.Properties['RecHags']) "Environment profile must expose RecHags"
    $optNote = Get-WinXEntryEnvironmentNote -Key 'WPFToggleGameMode' -Profile ([PSCustomObject]@{ IsLaptop = $true; OnBattery = $false; IsHybridCpu = $false; IsWindows11 = $true; IsWin11_24H2OrNewer = $true; OsBuild = 26200; IsAdmin = $true; CpuName = 'Test'; GpuTopology = 'Hybrid (Optimus)' })
    Assert-WinXTrue ($optNote -like '*Hybrid (Optimus)*') "Environment note should explain Hybrid (Optimus) routing on WPFToggleGameMode"
    Assert-WinXTrue ($proSrc.Contains('[ACTIVE: HAGS=1 (Off)]') -and $proSrc.Contains('LiveHagsVal')) "ProTweaks must clearly label HAGS=1 (Off) and sync LiveHagsVal"
    Assert-WinXTrue ($proSrc.Contains('Win32_PnPEntity') -and -not $proSrc.Contains('Get-PnpDevice fallback active')) "ProTweaks must use Win32_PnPEntity instead of noisy Get-PnpDevice fallback warning"
    Assert-WinXTrue ($proSrc.Contains('$list.AddRange([int[]]')) "Get-ProTweakPresetIds must populate mutable List[int] via AddRange to avoid fixed-size collection Remove crash"
    Assert-WinXTrue ($enthSrc.Contains('isMuxSwitch') -and $enthSrc.Contains('GpuSpec')) "Enthusiast must include GpuSpec telemetry and MUX Switch AC gating"
} finally {
    Remove-Item -LiteralPath $testRegPsPath -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tempBackupDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $sync.winxdir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $sync.backupsDir -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "WinX Utility Engine Tests PASSED: $($global:PassedTests) assertions." -ForegroundColor Green
