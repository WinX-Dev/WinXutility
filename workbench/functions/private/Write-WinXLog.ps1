function Write-WinXLog {
    param (
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [ValidateSet("INFO", "WARN", "ERROR", "DEBUG")]
        [string]$Level = "INFO",

        [string]$Component = "WinX Utility",

        # Continuation of an error already counted, such as a stack frame
        [switch]$Detail,

        [switch]$FileOnly
    )

    # UI performance diagnostics are useful to developers but are too noisy for the release
    # log. Compile.ps1 stamps local builds so DEBUG output cannot leak into CI artifacts.
    if ($Level -eq "DEBUG" -and ($null -eq $sync -or -not $sync.IsLocalCompile)) {
        return
    }

    if ($Level -eq "ERROR" -and -not $Detail -and $null -ne $sync.LoggedErrors) {
        $null = $sync.LoggedErrors.Add("[$Component] $Message")
    }

    # Global scope is per runspace, so this counter only ever sees errors logged by the
    # runspace that owns it: a job worker reads its own, and a tweak on the UI thread reads the
    # UI thread's
    if ($Level -eq "ERROR" -and -not $Detail) {
        $global:WinXJobErrorCount++
    }

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
    $line = "[$timestamp] [$Level] [$Component] $Message"

    try {
        $writer = Get-WinXLogWriter
        if ($null -ne $writer) {
            [System.Threading.Monitor]::Enter($writer)
            try {
                $writer.WriteLine($line)
            } finally {
                [System.Threading.Monitor]::Exit($writer)
            }
        }
    } catch [System.IO.IOException] {
        Write-Verbose "Unable to write WinX Utility log entry: $($_.Exception.Message)"
    } catch [System.ObjectDisposedException] {
        Write-Verbose "Log writer already closed during shutdown."
    } catch {
        Write-Warning "Unable to write WinX Utility log entry: $($_.Exception.Message)"
    }

    if (-not $FileOnly) {
        Write-WinXHost $line
    }
}

# Opens the session log once for every runspace to share.
function Get-WinXLogWriter {
    $state = $sync
    if ($null -eq $state) {
        $fallbackDir = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
            $PSScriptRoot
        } elseif (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
            Split-Path -Parent $PSCommandPath
        } else {
            (Get-Location).Path
        }
        if ([System.IO.Path]::GetFileName($fallbackDir) -ieq "WinXengine") {
            $fallbackDir = Split-Path -Parent $fallbackDir
        }
        if ($null -eq $script:WinXLogState) {
            $script:WinXLogState = [hashtable]::Synchronized(@{
                winxdir = $fallbackDir
            })
        }
        $state = $script:WinXLogState
    }

    $writer = $state.LogWriter
    if ($null -ne $writer -and $state.LogWriterPath -eq $state.logPath) {
        return $writer
    }

    [System.Threading.Monitor]::Enter($state.SyncRoot)
    try {
        if ([string]::IsNullOrWhiteSpace($state.logPath)) {
            if ([string]::IsNullOrWhiteSpace($state.winxdir)) {
                return $null
            }
            $state.logPath = Join-Path (Join-Path $state.winxdir "logs") "WinX-Utility.log"
        }

        if ($null -ne $state.LogWriter -and $state.LogWriterPath -eq $state.logPath) {
            return $state.LogWriter
        }

        if ($null -ne $state.LogWriter) {
            $state.LogWriter.Dispose()
            $state.LogWriter = $null
        }

        $logDirectory = Split-Path -Path $state.logPath -Parent
        if (-not [string]::IsNullOrWhiteSpace($logDirectory) -and -not (Test-Path -LiteralPath $logDirectory)) {
            New-Item -Path $logDirectory -ItemType Directory -Force | Out-Null
        }

        $stream = [System.IO.FileStream]::new(
            $state.logPath,
            [System.IO.FileMode]::Append,
            [System.IO.FileAccess]::Write,
            [System.IO.FileShare]::Read)
        $newWriter = [System.IO.StreamWriter]::new($stream, [System.Text.UTF8Encoding]::new($true))
        $newWriter.AutoFlush = $true

        $state.LogWriterPath = $state.logPath
        $state.LogWriter = $newWriter
        return $newWriter
    } finally {
        [System.Threading.Monitor]::Exit($state.SyncRoot)
    }
}

# Lets go of the log file when WinX exits, so the terminal it ran in doesn't keep it locked
function Close-WinXLog {
    $state = if ($null -ne $sync) { $sync } else { $script:WinXLogState }
    if ($null -eq $state) {
        return
    }

    [System.Threading.Monitor]::Enter($state.SyncRoot)
    try {
        $writer = $state.LogWriter
        if ($null -eq $writer) {
            return
        }
        [System.Threading.Monitor]::Enter($writer)
        try {
            $state.LogWriter = $null
            $state.LogWriterPath = $null
            try { $writer.Flush() } catch { }
            $writer.Dispose()
        } finally {
            [System.Threading.Monitor]::Exit($writer)
        }
    } finally {
        [System.Threading.Monitor]::Exit($state.SyncRoot)
    }
}

# Console-only output like banners and progress. Unlike Write-Host, a job won't log it.
function Write-WinXHost {
    param(
        [string]$Object = "",
        [Nullable[System.ConsoleColor]]$ForegroundColor,
        [Nullable[System.ConsoleColor]]$BackgroundColor,
        [switch]$NoNewline
    )

    $rawUI = $Host.UI.RawUI
    if ($null -eq $rawUI -or ($null -eq $ForegroundColor -and $null -eq $BackgroundColor)) {
        if ($NoNewline) {
            $Host.UI.Write($Object)
        } else {
            $Host.UI.WriteLine($Object)
        }
        return
    }

    $foreground = if ($null -ne $ForegroundColor) { $ForegroundColor } else { $rawUI.ForegroundColor }
    $background = if ($null -ne $BackgroundColor) { $BackgroundColor } else { $rawUI.BackgroundColor }

    if ($NoNewline) {
        $Host.UI.Write($foreground, $background, $Object)
    } else {
        $Host.UI.WriteLine($foreground, $background, $Object)
    }
}

# Logs a warning, error or Write-Host record from another runspace, and shows it too unless -Shown says it already was
function Write-WinXStreamRecord {
    param(
        [Parameter(Mandatory)]
        $Record,

        [string]$Component = "WinX Utility",

        [switch]$Shown
    )

    if ($Record -is [System.Management.Automation.WarningRecord]) {
        Write-WinXLog -Level "WARN" -Component $Component -Message $Record.Message -FileOnly:$Shown
    } elseif ($Record -is [System.Management.Automation.ErrorRecord]) {
        Write-WinXErrorRecord -ErrorRecord $Record -Component $Component -Context "Non-terminating error"
    } elseif ($Record -is [System.Management.Automation.InformationRecord]) {
        $message = $Record.MessageData

        if (-not $Shown -and $message -is [System.Management.Automation.HostInformationMessage]) {
            Write-WinXHost -Object $message.Message -ForegroundColor $message.ForegroundColor `
                -BackgroundColor $message.BackgroundColor -NoNewline:([bool]$message.NoNewLine)
        }

        $text = "$message".TrimEnd()
        if ($text) {
            Write-WinXLog -Component $Component -Message $text -FileOnly
        }
    }
}

# Logs and clears a runspace's warnings, errors and Write-Host output. Never throws, as the main thread runs it.
function Receive-WinXStreamOutput {
    param(
        [Parameter(Mandatory)]
        $PowerShell,

        [string]$Component = "WinX Utility"
    )

    try {
        foreach ($record in $PowerShell.Streams.Information.ReadAll()) {
            Write-WinXStreamRecord -Record $record -Component $Component -Shown
        }
        foreach ($record in $PowerShell.Streams.Warning.ReadAll()) {
            Write-WinXStreamRecord -Record $record -Component $Component -Shown
        }
        foreach ($record in $PowerShell.Streams.Error.ReadAll()) {
            Write-WinXStreamRecord -Record $record -Component $Component
        }
    } catch {
        Write-Warning "Unable to log $Component output: $($_.Exception.Message)"
    }
}
