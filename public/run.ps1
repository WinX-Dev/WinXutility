<#
.SYNOPSIS
    WinX Utility one-line bootstrapper (supports PS 5.1, PS 7/pwsh, GUI, and headless modes).
.EXAMPLE
    irm https://WinX.com/win | iex
.EXAMPLE
    & ([scriptblock]::Create((irm https://WinX.com/win))) -Preset Standard
#>
[CmdletBinding()]
param(
    [string]$BaseUrl,
    [string]$Config,
    [ValidateSet("Standard", "Minimal", "Advanced", "")]
    [string]$Preset,
    [ValidateSet("auto", "pc-safe", "pc-max", "laptop-safe", "laptop-max", "")]
    [string]$ProPreset,
    [ValidateSet("auto", "safe", "gaming", "audio", "network", "storage", "")]
    [string]$EnthusiastPreset,
    [ValidateSet("safe-daily", "deep-system", "gaming-fps", "privacy", "privacy-debloat", "")]
    [string]$CleanerPreset,
    [string]$FullProfile,
    [switch]$Offline,
    [switch]$DryRun,
    [switch]$SkipChecksumVerify
)

$ErrorActionPreference = "Stop"

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

$resolvedBaseUrl = if (-not [string]::IsNullOrWhiteSpace($BaseUrl)) {
    $BaseUrl.Trim().TrimEnd('/')
} elseif (-not [string]::IsNullOrWhiteSpace($env:WINX_BASE_URL)) {
    $env:WINX_BASE_URL.Trim().TrimEnd('/')
} else {
    "https://WinX.com"
}

if ([string]::IsNullOrWhiteSpace($resolvedBaseUrl) -or $resolvedBaseUrl -eq "https://WinX.com") {
    $resolvedBaseUrl = "https://WinX.com"
}

$stageDir = Join-Path ([System.IO.Path]::GetTempPath()) "WinX-Utility"
$engineDir = Join-Path $stageDir "WinXengine"
$saveUiDir = Join-Path $engineDir "SaveUi"
$iconDir = Join-Path $stageDir "WinXicon"
$logsDir = Join-Path $stageDir "logs"
$backupsDir = Join-Path $stageDir "backups"
foreach ($dirToCreate in @($engineDir, $saveUiDir, $iconDir, $logsDir, $backupsDir)) {
    if (-not (Test-Path -LiteralPath $dirToCreate)) {
        New-Item -Path $dirToCreate -ItemType Directory -Force | Out-Null
    }
}

$scriptUrl = "$resolvedBaseUrl/downloads/WinX-Utility.ps1"
$shaUrl = "$resolvedBaseUrl/downloads/WinX-Utility.sha256"
$targetScript = Join-Path $engineDir "WinX-Utility.ps1"

Write-Host "Downloading WinX Utility..." -ForegroundColor Cyan
Invoke-WebRequest -UseBasicParsing -Uri $scriptUrl -OutFile $targetScript -ErrorAction Stop

if ((Get-Item -LiteralPath $targetScript).Length -lt 10240) {
    throw "Downloaded WinX-Utility.ps1 from '$scriptUrl' appears incomplete or invalid."
}

if (-not $SkipChecksumVerify) {
    try {
        $shaResp = Invoke-WebRequest -UseBasicParsing -Uri $shaUrl -ErrorAction Stop
        $shaRaw = [string]$shaResp.Content
        if ($shaRaw -match '([0-9a-fA-F]{64})') {
            $expectedSha = $Matches[1].ToLowerInvariant()
            $shaAlg = [System.Security.Cryptography.SHA256]::Create()
            $fs = [System.IO.File]::OpenRead($targetScript)
            try {
                $actualBytes = $shaAlg.ComputeHash($fs)
                $actualSha = ([BitConverter]::ToString($actualBytes) -replace '-', '').ToLowerInvariant()
            } finally {
                $fs.Dispose()
                $shaAlg.Dispose()
            }
            if ($actualSha -ne $expectedSha) {
                Remove-Item -LiteralPath $targetScript -Force -ErrorAction SilentlyContinue
                throw "SHA-256 verification failed for WinX-Utility.ps1 (expected $expectedSha, got $actualSha). Deleted unverified payload."
            }
            Write-Host "Verified WinX-Utility.ps1 SHA-256: $actualSha" -ForegroundColor Green
        } else {
            Write-Warning "Checksum manifest at '$shaUrl' did not contain a SHA-256 digest; continuing."
        }
    } catch {
        if ($_.Exception.Message -like 'SHA-256 verification failed*') {
            throw
        }
        Write-Warning "Could not fetch SHA-256 manifest from '$shaUrl' ($($_.Exception.Message)); pass -SkipChecksumVerify to suppress."
    }
} else {
    Write-Host "Skipping SHA-256 checksum verification (-SkipChecksumVerify)." -ForegroundColor Yellow
}

if (Get-Command Unblock-File -ErrorAction SilentlyContinue) {
    Get-ChildItem -LiteralPath $engineDir -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
}

$env:WINX_SOURCE_URL = $scriptUrl
$env:WINX_SKIP_SHORTCUT = "1"
$env:WINX_SKIP_CHECKSUM_VERIFY = if ($SkipChecksumVerify) { "1" } else { "0" }

$ps51Exe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
if (-not (Test-Path -LiteralPath $ps51Exe)) {
    $ps51Exe = "powershell.exe"
}

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$isHeadlessRun = -not (
    [string]::IsNullOrWhiteSpace($Preset) -and
    [string]::IsNullOrWhiteSpace($Config) -and
    [string]::IsNullOrWhiteSpace($ProPreset) -and
    [string]::IsNullOrWhiteSpace($EnthusiastPreset) -and
    [string]::IsNullOrWhiteSpace($CleanerPreset) -and
    [string]::IsNullOrWhiteSpace($FullProfile)
)

if (-not [string]::IsNullOrWhiteSpace($Config) -and $Config -notmatch '^https?://') {
    $Config = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Config)
}
if (-not [string]::IsNullOrWhiteSpace($FullProfile)) {
    $FullProfile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($FullProfile)
}

$forwardArgs = [System.Collections.Generic.List[string]]::new()
$forwardArgs.Add("-NoProfile")
if (-not $isHeadlessRun) {
    $forwardArgs.Add("-STA")
}
$forwardArgs.Add("-ExecutionPolicy")
$forwardArgs.Add("Bypass")
$forwardArgs.Add("-File")
$forwardArgs.Add($targetScript)

if (-not [string]::IsNullOrWhiteSpace($Preset)) {
    $forwardArgs.Add("-Preset")
    $forwardArgs.Add($Preset)
}
if (-not [string]::IsNullOrWhiteSpace($Config)) {
    $forwardArgs.Add("-Config")
    $forwardArgs.Add($Config)
}
if (-not [string]::IsNullOrWhiteSpace($ProPreset)) {
    $forwardArgs.Add("-ProPreset")
    $forwardArgs.Add($ProPreset)
}
if (-not [string]::IsNullOrWhiteSpace($EnthusiastPreset)) {
    $forwardArgs.Add("-EnthusiastPreset")
    $forwardArgs.Add($EnthusiastPreset)
}
if (-not [string]::IsNullOrWhiteSpace($CleanerPreset)) {
    $forwardArgs.Add("-CleanerPreset")
    $forwardArgs.Add($CleanerPreset)
}
if (-not [string]::IsNullOrWhiteSpace($FullProfile)) {
    $forwardArgs.Add("-FullProfile")
    $forwardArgs.Add($FullProfile)
}
if ($Offline) {
    $forwardArgs.Add("-Offline")
}
if ($DryRun) {
    $forwardArgs.Add("-DryRun")
}

# Always run inside Windows PowerShell 5.1 (required by WPF host), elevating automatically if non-Admin.
$needsPwshHandoff = ($PSVersionTable.PSEdition -ne "Desktop" -or $PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1)
if (-not $isAdmin -or $needsPwshHandoff) {
    $quotedArgs = @($forwardArgs | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
    })
    $startParams = @{
        FilePath     = $ps51Exe
        ArgumentList = $quotedArgs
        Wait         = $true
        PassThru     = $true
        ErrorAction  = "Stop"
    }
    if (-not $isAdmin) {
        $startParams.Verb = "RunAs"
    }
    $proc = Start-Process @startParams
    $global:LASTEXITCODE = $proc.ExitCode
    return $proc.ExitCode
}

$invokeParams = @{}
if (-not [string]::IsNullOrWhiteSpace($Preset)) { $invokeParams.Preset = $Preset }
if (-not [string]::IsNullOrWhiteSpace($Config)) { $invokeParams.Config = $Config }
if (-not [string]::IsNullOrWhiteSpace($ProPreset)) { $invokeParams.ProPreset = $ProPreset }
if (-not [string]::IsNullOrWhiteSpace($EnthusiastPreset)) { $invokeParams.EnthusiastPreset = $EnthusiastPreset }
if (-not [string]::IsNullOrWhiteSpace($CleanerPreset)) { $invokeParams.CleanerPreset = $CleanerPreset }
if (-not [string]::IsNullOrWhiteSpace($FullProfile)) { $invokeParams.FullProfile = $FullProfile }
if ($Offline) { $invokeParams.Offline = $true }
if ($DryRun) { $invokeParams.DryRun = $true }

& $targetScript @invokeParams
$exitCode = if ($null -ne $global:LASTEXITCODE) { [int]$global:LASTEXITCODE } else { 0 }
return $exitCode
