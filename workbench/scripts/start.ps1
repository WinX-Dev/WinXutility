<#
.NOTES
    Project : WinX Utility
    Engine  : PowerShell 5.1 + WPF Monochrome Studio
    Version : #{replaceme}
#>

param (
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
    [switch]$NoShortcut,
    [switch]$DryRun
)

$winxHasHeadlessArgs = -not (
    [string]::IsNullOrWhiteSpace($Config) -and
    [string]::IsNullOrWhiteSpace($Preset) -and
    [string]::IsNullOrWhiteSpace($ProPreset) -and
    [string]::IsNullOrWhiteSpace($EnthusiastPreset) -and
    [string]::IsNullOrWhiteSpace($CleanerPreset) -and
    [string]::IsNullOrWhiteSpace($FullProfile)
)

function Test-WinXOwnsFileProcess {
    <#
        .SYNOPSIS
            Whether the current process was launched with this script as its file target
    #>
    param(
        [string]$ScriptPath = $PSCommandPath,
        [string[]]$CommandLineArgs = [Environment]::GetCommandLineArgs()
    )

    if ([string]::IsNullOrWhiteSpace($ScriptPath)) { return $false }

    $hostOptionKinds = [ordered]@{
        Command           = "Command"
        EncodedCommand    = "Command"
        CommandWithArgs   = "Command"
        File              = "File"
        ConfigurationFile = "Value"
        ConfigurationName = "Value"
        CustomPipeName    = "Value"
        ExecutionPolicy   = "Value"
        InputFormat       = "Value"
        Interactive       = "Switch"
        Login             = "Switch"
        MTA               = "Switch"
        NoLogo            = "Switch"
        NonInteractive    = "Switch"
        NoProfile         = "Switch"
        NoProfileLoadTime = "Switch"
        OutputFormat      = "Value"
        PSConsoleFile     = "Value"
        SettingsFile      = "Value"
        SSHServerMode     = "Switch"
        STA               = "Switch"
        Version           = "Value"
        WindowStyle       = "Value"
        WorkingDirectory  = "Value"
        NoExit            = "NoExit"
    }
    $hostOptionAliases = @{
        c = "Command"; cwa = "Command"; e = "Command"; ec = "Command"; f = "File"
        noe = "NoExit"
        config = "Value"; ConfigName = "Value"; CustomPipe = "Value"; ep = "Value"; ex = "Value"
        i = "Switch"; Input = "Value"; In = "Value"; if = "Value"
        Output = "Value"; Out = "Value"; of = "Value"
        Settings = "Value"; Window = "Value"; w = "Value"; Working = "Value"; wd = "Value"
    }

    function Get-WinXHostOptionKind {
        param([string]$Argument)

        if ([string]::IsNullOrWhiteSpace($Argument) -or -not $Argument.StartsWith("-")) {
            return $null
        }

        $optionName = $Argument.TrimStart("-")
        if ($hostOptionAliases.ContainsKey($optionName)) {
            return $hostOptionAliases[$optionName]
        }

        # PowerShell hosts accept unambiguous prefixes of host options, such as -WorkingD.
        $matchingOptions = @($hostOptionKinds.Keys | Where-Object {
            $_.StartsWith($optionName, [StringComparison]::OrdinalIgnoreCase)
        })
        $matchingKinds = @($matchingOptions | ForEach-Object { $hostOptionKinds[$_] } | Select-Object -Unique)
        if ($matchingKinds.Count -eq 1) {
            return $matchingKinds[0]
        }

        return $null
    }

    :hostArguments for ($index = 1; $index -lt $CommandLineArgs.Count; $index++) {
        $optionKind = Get-WinXHostOptionKind -Argument $CommandLineArgs[$index]
        switch ($optionKind) {
            "Command" { return $false }
            "NoExit" { return $false }
            "Switch" { continue hostArguments }
            "File" {
                if ($index + 1 -ge $CommandLineArgs.Count) { return $false }
                $fileTarget = $CommandLineArgs[$index + 1]
                if ([string]::IsNullOrWhiteSpace($fileTarget) -or $fileTarget -eq "-") {
                    return $false
                }

                return [string]::Equals(
                    [IO.Path]::GetFullPath($fileTarget),
                    [IO.Path]::GetFullPath($ScriptPath),
                    [StringComparison]::OrdinalIgnoreCase
                )
            }
            "Value" {
                $index++
                continue hostArguments
            }
        }

        if ($CommandLineArgs[$index].StartsWith("-")) {
            continue
        }

        return [string]::Equals(
            [IO.Path]::GetFullPath($CommandLineArgs[$index]),
            [IO.Path]::GetFullPath($ScriptPath),
            [StringComparison]::OrdinalIgnoreCase
        )
    }

    return $false
}

# A headless script launched with powershell.exe -File owns its process and must set
# that process's exit code. An invoked or in-memory script must return without closing its caller.
$script:WinXIsFileProcess = Test-WinXOwnsFileProcess

if ($PSVersionTable.PSEdition -ne "Desktop" -or
    $PSVersionTable.PSVersion.Major -ne 5 -or
    $PSVersionTable.PSVersion.Minor -ne 1) {
    Write-Host "WinX Utility requires Windows PowerShell 5.1 (powershell.exe). Current host: $($PSVersionTable.PSEdition) $($PSVersionTable.PSVersion)." -ForegroundColor Red
    $global:LASTEXITCODE = 1
    if ($script:WinXIsFileProcess) { exit 1 }
    return 1
}

$PARAM_OFFLINE = $false
if ($Offline) {
    $PARAM_OFFLINE = $true
}

if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host "WinX Utility is unable to run on this system. PowerShell execution is restricted by security policies." -ForegroundColor Red
    $global:LASTEXITCODE = 1
    if ($env:WINX_HEADLESS_CHILD -eq "1" -or $script:WinXIsFileProcess) { exit 1 }
    return 1
}

function New-WinXElevationCommand {
    <#
        .SYNOPSIS
            Encodes the relaunch target and bound parameters as data for an elevated child
    #>
    param(
        [string]$ScriptPath,
        [string]$SourceUrl,
        [hashtable]$Parameters = @{},
        [switch]$Headless
    )

    $launchData = @{
        ScriptPath         = $ScriptPath
        SourceUrl          = $SourceUrl
        Parameters         = $Parameters
        Headless           = [bool]$Headless
        KeepConsole        = (-not [bool]$Headless)
        SkipChecksumVerify = ($env:WINX_SKIP_CHECKSUM_VERIFY -eq '1')
        PortableDir        = [string]$env:WINX_PORTABLE_DIR
    }
    $serializedLaunch = [System.Management.Automation.PSSerializer]::Serialize($launchData)
    $launchPayload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($serializedLaunch))

    # Only base64 is embedded in executable text. User-controlled values are deserialized and
    # splatted as parameter data in the child, so quotes in Config cannot become PowerShell code.
    $bootstrap = @"
`$launchXml = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$launchPayload'))
`$launch = [System.Management.Automation.PSSerializer]::Deserialize(`$launchXml)
`$invokeParameters = `$launch.Parameters
if (`$launch.Headless) { `$env:WINX_HEADLESS_CHILD = '1' }
if (`$launch.KeepConsole) { `$env:WINX_KEEP_CONSOLE = '1' }
if (-not [string]::IsNullOrWhiteSpace([string]`$launch.PortableDir)) { `$env:WINX_PORTABLE_DIR = [string]`$launch.PortableDir }
`$targetScript = `$launch.ScriptPath
if (-not `$targetScript -and `$launch.SourceUrl) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    `$stageDir = Join-Path (Join-Path ([IO.Path]::GetTempPath()) 'WinX-Utility') 'WinXengine'
    if (-not (Test-Path -LiteralPath `$stageDir)) {
        New-Item -Path `$stageDir -ItemType Directory -Force | Out-Null
    }
    `$targetScript = Join-Path `$stageDir 'WinX-Utility.ps1'
    Invoke-WebRequest -UseBasicParsing -Uri `$launch.SourceUrl -OutFile `$targetScript -ErrorAction Stop
    if (-not `$launch.SkipChecksumVerify -and (`$launch.SourceUrl -match '/WinX-Utility\.ps1(\?.*)?$')) {
        `$shaUrl = `$launch.SourceUrl -replace '/WinX-Utility\.ps1(\?.*)?$', '/WinX-Utility.sha256'
        try {
            `$shaResp = Invoke-WebRequest -UseBasicParsing -Uri `$shaUrl -ErrorAction Stop
            if ([string]`$shaResp.Content -match '([0-9a-fA-F]{64})') {
                `$expectedSha = `$Matches[1].ToLowerInvariant()
                `$shaAlg = [System.Security.Cryptography.SHA256]::Create()
                `$fs = [IO.File]::OpenRead(`$targetScript)
                try {
                    `$actualSha = ([BitConverter]::ToString(`$shaAlg.ComputeHash(`$fs)) -replace '-', '').ToLowerInvariant()
                } finally {
                    `$fs.Dispose()
                    `$shaAlg.Dispose()
                }
                if (`$actualSha -ne `$expectedSha) {
                    Remove-Item -LiteralPath `$targetScript -Force -ErrorAction SilentlyContinue
                    throw "SHA-256 verification failed for WinX-Utility.ps1 (expected `$expectedSha, got `$actualSha)."
                }
            }
        } catch {
            if (`$_.Exception.Message -like 'SHA-256 verification failed*') { throw }
            Write-Warning "Could not verify SHA-256 manifest from '`$shaUrl': `$(`$_.Exception.Message)"
        }
    }
    if (Get-Command Unblock-File -ErrorAction SilentlyContinue) {
        Unblock-File -LiteralPath `$targetScript -ErrorAction SilentlyContinue
    }
    `$env:WINX_SKIP_SHORTCUT = '1'
}
if (`$targetScript) {
    try {
        & `$targetScript @invokeParameters
        `$exitCode = if (`$null -ne `$global:LASTEXITCODE) { [int]`$global:LASTEXITCODE } else { 0 }
        exit `$exitCode
    } catch {
        Write-Error `$_
        exit 1
    }
} else {
    throw 'WinX Utility must be launched from run.ps1 or a local WinX-Utility.ps1 file to relaunch with Administrator privileges.'
}
"@

    return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($bootstrap))
}

if (!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $sourceUrl = $env:WINX_SOURCE_URL
    if ([string]::IsNullOrWhiteSpace($PSCommandPath) -and [string]::IsNullOrWhiteSpace($sourceUrl)) {
        Write-Host "WinX Utility needs Administrator privileges. Open PowerShell as Administrator or launch via: irm https://WinX.com/win | iex" -ForegroundColor Red
        $global:LASTEXITCODE = 1
        if ($script:WinXIsFileProcess) { exit 1 }
        return 1
    }

    Write-Output "WinX Utility needs to be run as Administrator. Attempting to relaunch."
    $elevationParameters = @{}
    foreach ($parameter in $PSBoundParameters.GetEnumerator()) {
        $paramVal = if ($parameter.Value -is [switch]) {
            [bool]$parameter.Value
        } else {
            $parameter.Value
        }
        if ($parameter.Key -eq "Config" -and -not [string]::IsNullOrWhiteSpace([string]$paramVal) -and ([string]$paramVal) -notmatch '^https?://') {
            $paramVal = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath([string]$paramVal)
        } elseif ($parameter.Key -eq "FullProfile" -and -not [string]::IsNullOrWhiteSpace([string]$paramVal)) {
            $paramVal = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath([string]$paramVal)
        }
        $elevationParameters[$parameter.Key] = $paramVal
    }

    $powershellCmd = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
    if (-not (Test-Path -LiteralPath $powershellCmd)) {
        $powershellCmd = "powershell.exe"
    }

    # A headless caller is waiting on this process for an outcome, so the elevated run has to be
    # waited on and its code handed back. A terminal tab is skipped for the same reason: the
    # exit code of wt.exe is its own, not the run's.
    if ($winxHasHeadlessArgs) {
        # A declined UAC prompt throws, which would leave $elevated null and exit 0: the caller
        # waiting on this process would read that as a successful run
        try {
            $elevationCommand = New-WinXElevationCommand -ScriptPath $PSCommandPath -SourceUrl $sourceUrl -Parameters $elevationParameters -Headless
            $elevated = Start-Process $powershellCmd -ArgumentList @("-ExecutionPolicy", "Bypass", "-NoProfile", "-EncodedCommand", $elevationCommand) -Verb RunAs -Wait -PassThru -ErrorAction Stop
        } catch {
            Write-Host "Elevation was declined or failed: $($_.Exception.Message)" -ForegroundColor Red
            $global:LASTEXITCODE = 1
            if ($script:WinXIsFileProcess) { exit 1 }
            return 1
        }
        $global:LASTEXITCODE = $elevated.ExitCode
        if ($script:WinXIsFileProcess) { exit $elevated.ExitCode }
        return $elevated.ExitCode
    }

    $elevationCommand = New-WinXElevationCommand -ScriptPath $PSCommandPath -SourceUrl $sourceUrl -Parameters $elevationParameters

    try {
        $conhostCmd = Join-Path $env:SystemRoot "System32\conhost.exe"
        if (Test-Path -LiteralPath $conhostCmd -PathType Leaf) {
            $elevated = Start-Process $conhostCmd -ArgumentList "`"$powershellCmd`" -STA -ExecutionPolicy Bypass -NoProfile -EncodedCommand $elevationCommand" -Verb RunAs -Wait -PassThru -ErrorAction Stop
        } else {
            $elevated = Start-Process $powershellCmd -ArgumentList @("-STA", "-ExecutionPolicy", "Bypass", "-NoProfile", "-EncodedCommand", $elevationCommand) -Verb RunAs -Wait -PassThru -ErrorAction Stop
        }
    } catch {
        Write-Host "Elevation was declined or failed: $($_.Exception.Message)" -ForegroundColor Red
        $global:LASTEXITCODE = 1
        if ($script:WinXIsFileProcess) { exit 1 }
        return 1
    }

    $elevatedExitCode = if ($null -ne $elevated -and $null -ne $elevated.ExitCode) { [int]$elevated.ExitCode } else { 0 }
    $global:LASTEXITCODE = $elevatedExitCode
    if ($script:WinXIsFileProcess) { exit $elevatedExitCode }
    return $elevatedExitCode
}

function Enable-WinXDpiAwareness {
    try {
        if ('System.AppContext' -as [type]) {
            [System.AppContext]::SetSwitch("Switch.System.Windows.DoNotScaleForDpiChanges", $false)
        }
    } catch { }

    if (-not ('WinX.DpiAwareness' -as [type])) {
        try {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace WinX {
    public static class DpiAwareness {
        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr dpiContext);

        [DllImport("user32.dll")]
        private static extern IntPtr GetThreadDpiAwarenessContext();

        [DllImport("user32.dll")]
        private static extern IntPtr GetWindowDpiAwarenessContext(IntPtr hwnd);

        [DllImport("user32.dll")]
        private static extern int GetAwarenessFromDpiAwarenessContext(IntPtr value);

        [DllImport("user32.dll")]
        private static extern uint GetDpiForWindow(IntPtr hwnd);

        [DllImport("shcore.dll")]
        private static extern int SetProcessDpiAwareness(int awareness);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        public static void EnablePerMonitorV2() {
            // Thread-level PerMonitorV2 (-4) works even when powershell.exe's PE manifest locks System DPI
            try {
                if (SetThreadDpiAwarenessContext(new IntPtr(-4)) == IntPtr.Zero) {
                    SetThreadDpiAwarenessContext(new IntPtr(-3));
                }
            } catch { }

            try {
                // DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 (-4)
                if (SetProcessDpiAwarenessContext(new IntPtr(-4))) { return; }
                // Fallback: DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE (-3)
                if (SetProcessDpiAwarenessContext(new IntPtr(-3))) { return; }
            } catch { }
            try {
                // PROCESS_PER_MONITOR_DPI_AWARE = 2
                if (SetProcessDpiAwareness(2) == 0) { return; }
            } catch { }
            try {
                SetProcessDPIAware();
            } catch { }
        }

        public static string DescribeWindowDpi(IntPtr hwnd) {
            try {
                uint dpi = (hwnd != IntPtr.Zero) ? GetDpiForWindow(hwnd) : 96;
                IntPtr ctx = (hwnd != IntPtr.Zero) ? GetWindowDpiAwarenessContext(hwnd) : GetThreadDpiAwarenessContext();
                int awareness = GetAwarenessFromDpiAwarenessContext(ctx);
                string mode = awareness == 2 ? "PerMonitor" : (awareness == 1 ? "SystemAware" : "Unaware");
                int pct = (int)Math.Round(dpi * 100.0 / 96.0);
                return string.Format("{0} DPI ({1}%), Awareness={2}", dpi, pct, mode);
            } catch {
                return "96 DPI (100%), Awareness=Unknown";
            }
        }
    }
}
"@ -ErrorAction Stop
        } catch {
            return
        }
    }

    try {
        [WinX.DpiAwareness]::EnablePerMonitorV2()
    } catch { }
}

if (-not $winxHasHeadlessArgs) {
    Enable-WinXDpiAwareness
}

# Variable to sync between runspaces
$sync = [Hashtable]::Synchronized(@{})
$sync.version = "#{replaceme}"
$sync.IsLocalCompile = "#{islocalcompile}" -eq "true"
$sync.IconBase64 = '#{iconbase64}'
$sync.configs = @{}
$sync.Buttons = [System.Collections.Generic.List[PSObject]]::new()
$sync.preferences = @{}
# Name of the job currently running, or $null when idle. Owned by Start-WinXJob.
$sync.ActiveJob = $null
# User actions waiting for the slot, oldest first. Changed only under $sync.SyncRoot.
$sync.JobQueue = [System.Collections.Generic.List[object]]::new()
# True from a job's release until the queued job that follows it claims the slot, so a new action
# cannot take the slot ahead of the queue.
$sync.JobHandoff = $false
# A modal close question must not start a different queued job behind its prompt.
$sync.JobClosePromptOpen = $false
# Serializes worker-pool startup with recycling and shutdown.
$sync.RunspacePoolLock = [object]::new()
# Serializes the speculative and UI-thread taskbar overlay renderers.
$sync.AssetRenderLock = [object]::new()
$sync.RenderedAssetCache = [Hashtable]::Synchronized(@{})
# Every step recorded by Measure-WinXStep, from any thread
$sync.StepTimings = [System.Collections.ArrayList]::Synchronized([System.Collections.ArrayList]::new())
# Every error logged, so a job can report that something went wrong even when it did not throw
$sync.LoggedErrors = [System.Collections.ArrayList]::Synchronized([System.Collections.ArrayList]::new())
$sync.ScanStateCache = [Hashtable]::Synchronized(@{})
$sync.DryRun = [bool]$DryRun
$sync.OfflineMode = [bool]$Offline
$sync.StartedAt = Get-Date
$sync.selectedTweaks = [System.Collections.Generic.List[string]]::new()
$sync.selectedToggles = [System.Collections.Generic.List[string]]::new()
$sync.currentTab = "Tweaks"
$sync.UIWasShown = $false

$scriptBaseDir = if (-not [string]::IsNullOrWhiteSpace($env:WINX_PORTABLE_DIR) -and (Test-Path -LiteralPath $env:WINX_PORTABLE_DIR)) {
    $env:WINX_PORTABLE_DIR
} elseif (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    $PSScriptRoot
} elseif (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
    Split-Path -Parent $PSCommandPath
} else {
    $tempEngineFallback = Join-Path (Join-Path ([System.IO.Path]::GetTempPath()) "WinX-Utility") "WinXengine"
    if (-not (Test-Path -LiteralPath $tempEngineFallback)) {
        New-Item -Path $tempEngineFallback -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
    $tempEngineFallback
}

$scriptBaseFull = [System.IO.Path]::GetFullPath($scriptBaseDir)
if ($scriptBaseFull.Length -gt 3) {
    $scriptBaseFull = $scriptBaseFull.TrimEnd('\', '/')
}
$scriptBaseLeaf = [System.IO.Path]::GetFileName($scriptBaseFull)
$tempRootNormalized = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath()).TrimEnd('\')
$isTempDir = $scriptBaseFull.TrimEnd('\').StartsWith($tempRootNormalized, [System.StringComparison]::OrdinalIgnoreCase)

if ($scriptBaseLeaf -ieq "WinXengine") {
    $engineDir = $scriptBaseFull
    $winxdir = Split-Path -Parent $engineDir
} elseif ($scriptBaseLeaf -ieq "WinXutility") {
    $winxdir = $scriptBaseFull
    $engineDir = Join-Path $winxdir "WinXengine"
} elseif ($isTempDir) {
    $winxdir = $scriptBaseFull
    $engineDir = Join-Path $winxdir "WinXengine"
} else {
    $winxdir = Join-Path $scriptBaseFull "WinXutility"
    $engineDir = Join-Path $winxdir "WinXengine"
}

$saveUiDir = Join-Path $engineDir "SaveUi"
$iconDir = Join-Path $winxdir "WinXicon"
$logsDir = Join-Path $winxdir "logs"
$backupsDir = Join-Path $winxdir "backups"
$launcherRootDir = Split-Path -Parent $winxdir

$sync.winxdir = $winxdir
$sync.engineDir = $engineDir
$sync.saveUiDir = $saveUiDir
$sync.iconDir = $iconDir
$sync.iconPath = Join-Path $iconDir "WinX.ico"
$sync.logsDir = $logsDir
$sync.backupsDir = $backupsDir

foreach ($dirToEnsure in @($winxdir, $engineDir, $saveUiDir, $iconDir, $logsDir, $backupsDir)) {
    if (-not [string]::IsNullOrWhiteSpace($dirToEnsure) -and -not (Test-Path -LiteralPath $dirToEnsure)) {
        New-Item -Path $dirToEnsure -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
    }
}

if (Get-Command Unblock-File -ErrorAction SilentlyContinue) {
    foreach ($unblockDir in @($winxdir, $engineDir, $iconDir)) {
        if (Test-Path -LiteralPath $unblockDir) {
            Get-ChildItem -LiteralPath $unblockDir -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
        }
    }
}

# Written by Write-WinXLog into WinXutility\logs\WinX-Utility.log.
$sync.logPath = Join-Path $logsDir "WinX-Utility.log"

$iconPlaceholder = '#{' + 'iconbase64}'
$icoTargetPath = $sync.iconPath
$winxIconUpdated = $false
if (-not (Test-Path -LiteralPath $icoTargetPath -PathType Leaf)) {
    $legacyIconCandidate = @(
        (Join-Path $winxdir "WinX.ico"),
        (Join-Path $winxdir "WinX-Utility.ico"),
        $(if ($launcherRootDir) { Join-Path $launcherRootDir "WinX.ico" }),
        $(if ($launcherRootDir) { Join-Path $launcherRootDir "WinX-Utility.ico" })
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
    if ($legacyIconCandidate) {
        Copy-Item -LiteralPath $legacyIconCandidate -Destination $icoTargetPath -Force -ErrorAction SilentlyContinue
        $winxIconUpdated = Test-Path -LiteralPath $icoTargetPath -PathType Leaf
    }
}
if (-not $isTempDir -and (-not (Test-Path -LiteralPath $icoTargetPath -PathType Leaf)) -and -not [string]::IsNullOrWhiteSpace($sync.IconBase64) -and ($sync.IconBase64 -ne $iconPlaceholder)) {
    try {
        [System.IO.File]::WriteAllBytes($icoTargetPath, [System.Convert]::FromBase64String($sync.IconBase64))
        $winxIconUpdated = Test-Path -LiteralPath $icoTargetPath -PathType Leaf
    } catch { }
}

$winxShortcutNotifyPaths = [System.Collections.Generic.List[string]]::new()
$winxShortcutNotifyDir = $null
if ($winxIconUpdated) {
    $winxShortcutNotifyPaths.Add([System.IO.Path]::GetFullPath($icoTargetPath))
}

if (-not ($winxHasHeadlessArgs -or $NoShortcut) -and $env:WINX_SKIP_SHORTCUT -ne "1" -and -not $isTempDir -and -not [string]::IsNullOrWhiteSpace($PSCommandPath) -and (Test-Path -LiteralPath $PSCommandPath)) {
    try {
        $fullScriptPath = [System.IO.Path]::GetFullPath($PSCommandPath)
        $shortcutDir = if (-not [string]::IsNullOrWhiteSpace($launcherRootDir) -and (Test-Path -LiteralPath $launcherRootDir)) {
            [System.IO.Path]::GetFullPath($launcherRootDir)
        } else {
            [System.IO.Path]::GetFullPath($winxdir)
        }
        $exeLauncherPath = Join-Path $shortcutDir "WinX Launcher.exe"
        if (-not (Test-Path -LiteralPath $exeLauncherPath -PathType Leaf)) {
            $shortcutPath = Join-Path $shortcutDir "WinX Launcher.lnk"
        $iconPath = @(
            $icoTargetPath,
            (Join-Path $winxdir "WinX.ico"),
            (Join-Path $shortcutDir "WinX.ico")
        ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_ -PathType Leaf) } | ForEach-Object {
            [System.IO.Path]::GetFullPath($_)
        } | Select-Object -First 1

        $psHostExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path -LiteralPath $psHostExe -PathType Leaf)) {
            $psHostExe = "powershell.exe"
        }
        $conhostExe = Join-Path $env:SystemRoot "System32\conhost.exe"
        $hasConhost = Test-Path -LiteralPath $conhostExe -PathType Leaf

        $psArgs = "-NoProfile -STA -ExecutionPolicy Bypass -File `"$fullScriptPath`" -NoShortcut"
        $wshShell = New-Object -ComObject WScript.Shell
        $shortcut = $wshShell.CreateShortcut($shortcutPath)
        $shortcut.TargetPath = if ($hasConhost) { $conhostExe } else { $psHostExe }
        $shortcut.Arguments = if ($hasConhost) { "`"$psHostExe`" $psArgs" } else { $psArgs }
        $shortcut.WorkingDirectory = $engineDir
        $shortcut.WindowStyle = 1
        $shortcut.Description = "Launch WinX Utility as Administrator"
        if ($iconPath) {
            $shortcut.IconLocation = "$iconPath,0"
        }
        $shortcut.Save()
        $lnkBytes = [System.IO.File]::ReadAllBytes($shortcutPath)
        if ($lnkBytes.Length -gt 0x15 -and (($lnkBytes[0x15] -band 0x20) -eq 0)) {
            $lnkBytes[0x15] = $lnkBytes[0x15] -bor 0x20
            [System.IO.File]::WriteAllBytes($shortcutPath, $lnkBytes)
        }
        if ($iconPath) { $winxShortcutNotifyPaths.Add($iconPath) }
        $winxShortcutNotifyPaths.Add($shortcutPath)
        $winxShortcutNotifyDir = $shortcutDir
        } else {
            $staleLnk = Join-Path $shortcutDir "WinX Launcher.lnk"
            if (Test-Path -LiteralPath $staleLnk -PathType Leaf) {
                Remove-Item -LiteralPath $staleLnk -Force -ErrorAction SilentlyContinue
                $winxShortcutNotifyPaths.Add($exeLauncherPath)
                $winxShortcutNotifyDir = $shortcutDir
            }
        }
    } catch { }
}

if ($winxShortcutNotifyPaths.Count -gt 0) {
    try {
        if (-not ("WinXShellNotify" -as [type])) {
            Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class WinXShellNotify { [DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2); }' -ErrorAction SilentlyContinue | Out-Null
        }
        if ("WinXShellNotify" -as [type]) {
            foreach ($notifyPath in ($winxShortcutNotifyPaths | Select-Object -Unique)) {
                $pItem = [IntPtr]::Zero
                try {
                    $pItem = [System.Runtime.InteropServices.Marshal]::StringToHGlobalUni($notifyPath)
                    [WinXShellNotify]::SHChangeNotify(0x00002000, 0x1005, $pItem, [IntPtr]::Zero)
                } finally {
                    if ($pItem -ne [IntPtr]::Zero) { [System.Runtime.InteropServices.Marshal]::FreeHGlobal($pItem) }
                }
            }
            if ($winxShortcutNotifyDir) {
                $pDir = [IntPtr]::Zero
                try {
                    $pDir = [System.Runtime.InteropServices.Marshal]::StringToHGlobalUni($winxShortcutNotifyDir)
                    [WinXShellNotify]::SHChangeNotify(0x00001000, 0x1005, $pDir, [IntPtr]::Zero)
                } finally {
                    if ($pDir -ne [IntPtr]::Zero) { [System.Runtime.InteropServices.Marshal]::FreeHGlobal($pDir) }
                }
            }
            [WinXShellNotify]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
        }
    } catch { }
}

$Host.UI.RawUI.WindowTitle = "WinX Utility"
Clear-Host
