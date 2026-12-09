<#
.SYNOPSIS
    Compiles WinX Utility modular source files into a single production PowerShell script.

.DESCRIPTION
    Validates all JSON configuration files and WPF XAML layout, bundles start.ps1,
    all private and public functions, embedded XAML/JSON payloads, and main.ps1 into
    dist/WinX-Utility.ps1 using UTF-8 with BOM (required by Windows PowerShell 5.1).

.PARAMETER Version
    Version stamp injected into the compiled script. Defaults to current yyyy.MM.dd.

.PARAMETER OutputPath
    Destination path for the compiled script. Defaults to ./dist/WinX-Utility.ps1.

.PARAMETER LocalCompile
    Marks the build as a local developer build (enables DEBUG diagnostics in the log).

#>
[CmdletBinding()]
param(
    [string]$Version = (Get-Date -Format "yyyy.MM.dd"),
    [string]$OutputPath,
    [switch]$LocalCompile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$root = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $OutputPath = Join-Path (Join-Path $root "dist") "WinX-Utility.ps1"
}

$startScriptPath = Join-Path $root "scripts\start.ps1"
$mainScriptPath  = Join-Path $root "scripts\main.ps1"
$xamlPath        = Join-Path $root "xaml\inputXML.xaml"
$configDir       = Join-Path $root "config"
$privateDir      = Join-Path $root "functions\private"
$publicDir       = Join-Path $root "functions\public"

foreach ($requiredPath in @($startScriptPath, $mainScriptPath, $xamlPath, $configDir, $privateDir, $publicDir)) {
    if (-not (Test-Path -LiteralPath $requiredPath)) {
        throw "Required build input was not found: $requiredPath"
    }
}

function Assert-HereStringSafe {
    param(
        [Parameter(Mandatory)][string]$Content,
        [Parameter(Mandatory)][string]$Label
    )
    if ($Content -match "(?m)^'@") {
        throw "Embedded payload '$Label' contains a line starting with `'@`, which breaks a single-quoted PowerShell here-string."
    }
}

# 1. Validate XAML
$xamlRaw = [System.IO.File]::ReadAllText($xamlPath, [System.Text.Encoding]::UTF8)
try {
    $null = [xml]$xamlRaw
} catch {
    throw "XAML validation failed for '$xamlPath': $($_.Exception.Message)"
}
Assert-HereStringSafe -Content $xamlRaw -Label "xaml/inputXML.xaml"

# 2. Validate JSON configs
$configNames = @("dns", "preset", "themes", "tweaks", "protweaks", "enthusiast", "cleaner")
$configPayloads = [ordered]@{}
foreach ($cfgName in $configNames) {
    $cfgPath = Join-Path $configDir "$cfgName.json"
    if (-not (Test-Path -LiteralPath $cfgPath)) {
        throw "Missing configuration file: $cfgPath"
    }
    $cfgRaw = [System.IO.File]::ReadAllText($cfgPath, [System.Text.Encoding]::UTF8)
    try {
        $null = $cfgRaw | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw "JSON validation failed for '$cfgPath': $($_.Exception.Message)"
    }
    Assert-HereStringSafe -Content $cfgRaw -Label "config/$cfgName.json"
    $configPayloads[$cfgName] = $cfgRaw.TrimEnd()
}

# 3. Collect and assemble script sections
$sb = [System.Text.StringBuilder]::new()

$startRaw = [System.IO.File]::ReadAllText($startScriptPath, [System.Text.Encoding]::UTF8)
[void]$sb.AppendLine($startRaw.TrimEnd())
[void]$sb.AppendLine("")

foreach ($dir in @($privateDir, $publicDir)) {
    $files = Get-ChildItem -LiteralPath $dir -Filter "*.ps1" | Sort-Object Name
    foreach ($file in $files) {
        $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
        [void]$sb.AppendLine("#region $($file.Name)")
        [void]$sb.AppendLine($content.TrimEnd())
        [void]$sb.AppendLine("#endregion $($file.Name)")
        [void]$sb.AppendLine("")
    }
}

# 4. Embed XAML & JSON configs
[void]$sb.AppendLine("#region Embedded XAML and Configuration")
[void]$sb.AppendLine('$inputXML = @''')
[void]$sb.AppendLine($xamlRaw.TrimEnd())
[void]$sb.AppendLine('''@')
[void]$sb.AppendLine("")

foreach ($cfgName in $configNames) {
    [void]$sb.AppendLine("`$sync.configs.$cfgName = (@'")
    [void]$sb.AppendLine($configPayloads[$cfgName])
    [void]$sb.AppendLine("'@ | ConvertFrom-Json)")
    [void]$sb.AppendLine("")
}
[void]$sb.AppendLine("#endregion Embedded XAML and Configuration")
[void]$sb.AppendLine("")

# 5. Append main orchestration script
$mainRaw = [System.IO.File]::ReadAllText($mainScriptPath, [System.Text.Encoding]::UTF8)
[void]$sb.AppendLine("#region main.ps1")
[void]$sb.AppendLine($mainRaw.TrimEnd())
[void]$sb.AppendLine("#endregion main.ps1")

# 6. Stamp build tokens
$iconSourcePath = Join-Path $root "scripts\WinX.ico"
$iconBase64 = if (Test-Path -LiteralPath $iconSourcePath -PathType Leaf) {
    [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($iconSourcePath))
} else {
    ""
}
$compiled = $sb.ToString()
$compiled = $compiled.Replace('#{replaceme}', $Version)
$compiled = $compiled.Replace('#{islocalcompile}', $(if ($LocalCompile) { 'true' } else { 'false' }))
$compiled = $compiled.Replace('#{iconbase64}', $iconBase64)

# 7. Write UTF-8 with BOM for Windows PowerShell 5.1 compatibility
$outDir = Split-Path -Path $OutputPath -Parent
if (-not [string]::IsNullOrWhiteSpace($outDir) -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -Path $outDir -ItemType Directory -Force | Out-Null
}
[System.IO.File]::WriteAllText($OutputPath, $compiled, [System.Text.UTF8Encoding]::new($true))

$ps1Hash = (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
$shaFile = Join-Path $outDir "WinX-Utility.sha256"
[System.IO.File]::WriteAllText($shaFile, "$ps1Hash  WinX-Utility.ps1`r`n", [System.Text.UTF8Encoding]::new($false))

$launcherSource = Join-Path $root "scripts\WinX-Launcher.cmd"
if (Test-Path -LiteralPath $launcherSource) {
    $launcherDest = Join-Path $outDir "WinX-Launcher.cmd"
    Copy-Item -LiteralPath $launcherSource -Destination $launcherDest -Force
}

$runnerSource = Join-Path $root "scripts\run.ps1"
if (Test-Path -LiteralPath $runnerSource) {
    $runnerRaw = [System.IO.File]::ReadAllText($runnerSource, [System.Text.Encoding]::UTF8)
    $runnerRaw = $runnerRaw.Replace('#{winx_base_url}', 'https://WinX.com')
    $runnerDest = Join-Path $outDir "run.ps1"
    [System.IO.File]::WriteAllText($runnerDest, $runnerRaw, [System.Text.UTF8Encoding]::new($true))
}

$winxUtilityDir = Join-Path $outDir "WinXutility"
$winxEngineDir = Join-Path $winxUtilityDir "WinXengine"
$winxSaveUiDir = Join-Path $winxEngineDir "SaveUi"
$winxIconDir = Join-Path $winxUtilityDir "WinXicon"
$winxBackupsDir = Join-Path $winxUtilityDir "backups"
$winxUtilityLogsDir = Join-Path $winxUtilityDir "logs"
foreach ($dir in @($winxUtilityDir, $winxEngineDir, $winxSaveUiDir, $winxIconDir, $winxBackupsDir, $winxUtilityLogsDir)) {
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
    }
}
$engineScriptDest = Join-Path $winxEngineDir "WinX-Utility.ps1"
Copy-Item -LiteralPath $OutputPath -Destination $engineScriptDest -Force

if (Test-Path -LiteralPath $iconSourcePath -PathType Leaf) {
    Copy-Item -LiteralPath $iconSourcePath -Destination (Join-Path $outDir "WinX.ico") -Force
    Copy-Item -LiteralPath $iconSourcePath -Destination (Join-Path $winxIconDir "WinX.ico") -Force
}

$manifestObj = [ordered]@{
    version    = $Version
    builtAtUtc = (Get-Date).ToUniversalTime().ToString("o")
    files      = [ordered]@{
        "WinX-Utility.ps1" = $ps1Hash
    }
}
[System.IO.File]::WriteAllText((Join-Path $outDir "checksums.json"), ($manifestObj | ConvertTo-Json -Depth 4), [System.Text.UTF8Encoding]::new($false))

Write-Host "Built WinX Utility (5-in-1 Unified Suite) v$Version -> $OutputPath" -ForegroundColor Green
