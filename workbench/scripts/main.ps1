Write-Host @"
=====================
    WinX Utility
 Windows Tweaks Tool
=====================
"@

Write-WinXLog -Message "WinX Utility $($sync.version) on PowerShell $($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition)), $([Environment]::OSVersion.VersionString), process $PID."

try {
    $envProfile = Get-WinXEnvironmentProfile
    if ($envProfile) {
        $cpuKind = if ($envProfile.IsHybridCpu) { "Hybrid" } else { "Uniform" }
        Write-WinXLog -Component "PreFlight" -Message "Env: [$($envProfile.FormFactor)] Build $($envProfile.OsBuild) ($($envProfile.DisplayVersion)) | CPU: $($envProfile.CpuName) ($cpuKind, $($envProfile.CpuCores)C/$($envProfile.CpuThreads)T) | RAM: $($envProfile.RamSpec) | Admin: $($envProfile.IsAdmin)"
    }
} catch { }

if ($sync.DryRun) {
    Write-Host "[DRY-RUN] Simulation mode enabled: registry, service, DNS, and Appx mutations will be skipped." -ForegroundColor Yellow
    Write-WinXLog -Level "WARN" -Component "DryRun" -Message "[DRY-RUN] Simulation mode enabled: no persistent system changes will be written."
}

# Load portable UI preferences (theme & font scaling) from WinXutility\WinXengine\SaveUi\
Import-WinXUiPreferences | Out-Null

#===========================================================================
# Headless runs never build a window
#===========================================================================

if ($winxHasHeadlessArgs) {
    $headlessCode = 1
    try {
        Initialize-WinXRunspacePool | Out-Null

        $sync.HeadlessPlan = @{
            ProIds           = @()
            Win32Priority    = '0x26'
            HagsDisabled     = $null
            EnthusiastIds    = @()
            CleanerModuleIds = @()
        }

        if (-not [string]::IsNullOrWhiteSpace($FullProfile)) {
            Write-WinXLog -Component "AutoRun" -Message "Importing Full Suite Profile from '$FullProfile'."
            Import-WinXFullSuiteProfileHeadless -Path $FullProfile
        }

        if (-not [string]::IsNullOrWhiteSpace($Preset)) {
            if (-not $sync.configs.preset.$Preset) {
                throw "There is no preset called '$Preset'. Available: $(($sync.configs.preset.PSObject.Properties.Name) -join ', ')"
            }
            Write-WinXLog -Component "AutoRun" -Message "Applying preset '$Preset'."
            # SkipUnknown so a retired entry in a preset is named and stepped over rather than
            # ending a headless run that has nobody to read the error
            $skipped = @(Update-WinXSelections -flatJson $sync.configs.preset.$Preset -SkipUnknown -Merge:([bool]$FullProfile))
            if ($skipped.Count -gt 0) {
                Write-WinXLog -Level "WARN" -Component "AutoRun" -Message "Preset '$Preset' names $($skipped.Count) entr(y/ies) this version does not have: $($skipped -join ', ')"
            }
        }

        # Both may be given: the preset sets a baseline and the config adds to it
        if (-not [string]::IsNullOrWhiteSpace($Config)) {
            Write-WinXLog -Component "AutoRun" -Message "Importing selections from '$Config'."
            Invoke-WPFImpex -type "import" -Config $Config -Merge:([bool]$Preset -or [bool]$FullProfile) -ThrowOnError
        }

        if (-not [string]::IsNullOrWhiteSpace($ProPreset)) {
            $proIds = @(Get-ProTweakPresetIds -PresetName $ProPreset)
            Write-WinXLog -Component "AutoRun" -Message "Resolved ProTweaks preset '$ProPreset' ($($proIds.Count) module(s))."
            $mergedPro = @($sync.HeadlessPlan.ProIds + $proIds | Select-Object -Unique)
            $sync.HeadlessPlan.ProIds = $mergedPro
        }

        if (-not [string]::IsNullOrWhiteSpace($EnthusiastPreset)) {
            $enthIds = @(Get-EnthusiastPresetIds -PresetName $EnthusiastPreset)
            Write-WinXLog -Component "AutoRun" -Message "Resolved Enthusiast preset '$EnthusiastPreset' ($($enthIds.Count) module(s))."
            $mergedEnth = @($sync.HeadlessPlan.EnthusiastIds + $enthIds | Select-Object -Unique)
            $sync.HeadlessPlan.EnthusiastIds = $mergedEnth
        }

        if (-not [string]::IsNullOrWhiteSpace($CleanerPreset)) {
            $cleanIds = @(Get-CleanerPresetModuleIds -PresetId $CleanerPreset)
            Write-WinXLog -Component "AutoRun" -Message "Resolved Cleaner preset '$CleanerPreset' ($($cleanIds.Count) module(s))."
            $mergedClean = @($sync.HeadlessPlan.CleanerModuleIds + $cleanIds | Select-Object -Unique)
            $sync.HeadlessPlan.CleanerModuleIds = $mergedClean
        }

        $summary = Invoke-WinXAutoRun
        $headlessCode = Write-WinXAutoRunSummary -Summary $summary
    } catch {
        Write-WinXErrorRecord -ErrorRecord $_ -Component "AutoRun" -Context "Headless run"
        Write-Host "WinX Utility could not complete the headless run: $($_.Exception.Message)" -ForegroundColor Red
        $headlessCode = 1
    } finally {
        Close-WinXRunspacePool
        [System.GC]::Collect()
        Close-WinXLog
    }

    # An isolated elevated child and an explicit file launch own their process. The documented
    # in-memory invocation runs inside the caller's terminal and must return without closing it.
    if ($env:WINX_HEADLESS_CHILD -eq "1" -or $script:WinXIsFileProcess) {
        exit $headlessCode
    }
    $global:LASTEXITCODE = $headlessCode
    return $headlessCode
}

#===========================================================================
# Start the interface on its own thread and manage it from here
#===========================================================================
#
# The main thread stays out of the window's way. It creates the dedicated STA runspace the
# interface lives on, waits for that window to close, and reports anything the interface
# thread failed with. Work started from the interface goes to the worker pool through
# Start-WinXJob, so neither the window nor this thread is ever blocked by it.

$sync.UIRunspace = [runspacefactory]::CreateRunspace($Host, (New-WinXSessionState))
$sync.UIRunspace.ApartmentState = "STA"
$sync.UIRunspace.ThreadOptions = "ReuseThread"
$sync.UIRunspace.Open()

$uiShell = [powershell]::Create()
$uiShell.Runspace = $sync.UIRunspace
[void]$uiShell.AddScript({ Start-WinXUserInterface })

Write-WinXLog -Component "UI" -Message "Starting the interface thread."
$uiHandle = $uiShell.BeginInvoke()

# This thread has nothing to do but wait, so it pays for the overlay render rather than
# leaving it to the thread that is building the window
try {
    Start-WinXAssetRendering | Out-Null
} catch {
    $message = "Background visual setup failed; continuing without it: $($_.Exception.Message)"
    Write-WinXLog -Level "WARN" -Component "UI" -Message $message
    Write-Host $message -ForegroundColor Yellow
}

# Log the UI thread's Write-Host output, warnings and errors while the window is open
while (-not $uiHandle.AsyncWaitHandle.WaitOne(250)) {
    Receive-WinXStreamOutput -PowerShell $uiShell -Component "UI"
}

$uiFailed = $false
try {
    $uiShell.EndInvoke($uiHandle) | Out-Null
} catch {
    $uiFailed = $true
    Write-WinXErrorRecord -ErrorRecord $_ -Component "UI" -Context "Interface thread stopped"
}

Receive-WinXStreamOutput -PowerShell $uiShell -Component "UI"

$uiShell.Dispose()
$sync.UIRunspace.Dispose()
$sync.Remove("UIRunspace")

# The window may have been closed over a job that the user chose to let finish. It is still on
# the worker pool, so the pool cannot be closed until it is done.
Wait-WinXRemainingWork

Close-WinXRunspacePool
[System.GC]::Collect()

if (-not $sync.UIWasShown -and -not $uiFailed) {
    $uiFailed = $true
    $message = "The WinX Utility window never finished loading. Check the log at '$($sync.logPath)'."
    Write-WinXLog -Level "ERROR" -Component "UI" -Message $message
    Write-Host $message -ForegroundColor Red
}

Close-WinXLog

if ($uiFailed) {
    $global:LASTEXITCODE = 1
    if (($script:WinXIsFileProcess -or $env:WINX_KEEP_CONSOLE -eq "1") -and $env:WINX_NO_CONSOLE_HOLD -ne "1") {
        while ($true) {
            Start-Sleep -Milliseconds 500
        }
    }
    if ($script:WinXIsFileProcess) { exit 1 }
    return 1
}

Write-Host ""
Write-Host "See You Again!" -ForegroundColor Cyan
if (-not [string]::IsNullOrWhiteSpace($sync.logPath)) {
    Write-Host "Log saved at: $($sync.logPath)" -ForegroundColor Gray
}
$global:LASTEXITCODE = 0

if (($script:WinXIsFileProcess -or $env:WINX_KEEP_CONSOLE -eq "1") -and $env:WINX_NO_CONSOLE_HOLD -ne "1") {
    while ($true) {
        Start-Sleep -Milliseconds 500
    }
}
if ($script:WinXIsFileProcess) { exit 0 }
