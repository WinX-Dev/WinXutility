function Get-WinXUiPreferencesPath {
    $saveDir = if ($sync -and -not [string]::IsNullOrWhiteSpace([string]$sync.saveUiDir)) {
        [string]$sync.saveUiDir
    } elseif ($sync -and -not [string]::IsNullOrWhiteSpace([string]$sync.engineDir)) {
        Join-Path $sync.engineDir "SaveUi"
    } elseif ($sync -and -not [string]::IsNullOrWhiteSpace([string]$sync.winxdir)) {
        Join-Path (Join-Path $sync.winxdir "WinXengine") "SaveUi"
    } else {
        $null
    }

    if ([string]::IsNullOrWhiteSpace($saveDir)) {
        return $null
    }

    return Join-Path $saveDir "ui-preferences.json"
}

function ConvertTo-WinXInvariantDouble {
    param(
        $Value,
        [double]$Default = 0.0
    )

    if ($null -eq $Value) { return $Default }
    $text = ([string]$Value).Trim()
    if ([string]::IsNullOrWhiteSpace($text)) { return $Default }
    $normalized = $text.Replace(",", ".")
    $parsed = 0.0
    if ([double]::TryParse($normalized, [System.Globalization.NumberStyles]::Float, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) {
        if (-not [double]::IsNaN($parsed) -and -not [double]::IsInfinity($parsed)) {
            return $parsed
        }
    }
    return $Default
}

function Sync-WinXWindowPreferencesSnapshot {
    if ($null -eq $sync) { return }
    if ($null -eq $sync.preferences) {
        $sync.preferences = @{}
    }

    $validTabs = @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner", "Restore")
    if (-not [string]::IsNullOrWhiteSpace([string]$sync.currentTab) -and ([string]$sync.currentTab -in $validTabs)) {
        $sync.preferences.activeTab = [string]$sync.currentTab
    }

    if (-not $sync.Form) { return }

    try {
        $wState = $sync.Form.WindowState
        $savedState = if ($wState -eq [Windows.WindowState]::Maximized) { "Maximized" } else { "Normal" }
        $left = [double]::NaN
        $top = [double]::NaN
        $width = [double]::NaN
        $height = [double]::NaN

        if ($wState -eq [Windows.WindowState]::Normal) {
            $left = [double]$sync.Form.Left
            $top = [double]$sync.Form.Top
            $width = if ($sync.Form.ActualWidth -gt 0) { [double]$sync.Form.ActualWidth } else { [double]$sync.Form.Width }
            $height = if ($sync.Form.ActualHeight -gt 0) { [double]$sync.Form.ActualHeight } else { [double]$sync.Form.Height }
        } else {
            $rb = $sync.Form.RestoreBounds
            if ($null -ne $rb -and -not $rb.IsEmpty -and $rb.Width -ge 320 -and $rb.Height -ge 240) {
                $left = [double]$rb.Left
                $top = [double]$rb.Top
                $width = [double]$rb.Width
                $height = [double]$rb.Height
            }
        }

        if (-not [double]::IsNaN($width) -and -not [double]::IsNaN($height) -and
            -not [double]::IsNaN($left) -and -not [double]::IsNaN($top) -and
            $width -ge 640 -and $height -ge 400) {
            $sync.preferences.window = [ordered]@{
                width  = [math]::Round($width, 0)
                height = [math]::Round($height, 0)
                left   = [math]::Round($left, 0)
                top    = [math]::Round($top, 0)
                state  = $savedState
            }
        } elseif ($sync.preferences.ContainsKey("window") -and $null -ne $sync.preferences.window) {
            $sync.preferences.window.state = $savedState
        }
    } catch { }
}

function Import-WinXUiPreferences {
    if ($null -eq $sync.preferences) {
        $sync.preferences = @{}
    }
    if (-not $sync.preferences.ContainsKey("theme") -or [string]::IsNullOrWhiteSpace([string]$sync.preferences.theme)) {
        $sync.preferences.theme = "Auto"
    }
    if (-not $sync.preferences.ContainsKey("activeTab") -or [string]::IsNullOrWhiteSpace([string]$sync.preferences.activeTab)) {
        $sync.preferences.activeTab = "Tweaks"
    }
    if (-not $sync.ContainsKey("FontScaleFactor") -or $null -eq $sync.FontScaleFactor) {
        $sync.FontScaleFactor = 1.0
    }

    $prefsPath = Get-WinXUiPreferencesPath
    if ([string]::IsNullOrWhiteSpace($prefsPath) -or -not (Test-Path -LiteralPath $prefsPath -PathType Leaf)) {
        return $false
    }

    try {
        $raw = [System.IO.File]::ReadAllText($prefsPath, [System.Text.Encoding]::UTF8)
        if ([string]::IsNullOrWhiteSpace($raw)) {
            return $false
        }
        $data = $raw | ConvertFrom-Json -ErrorAction Stop

        if ($null -ne $data.PSObject.Properties["theme"]) {
            $loadedTheme = [string]$data.theme
            if ($loadedTheme -in @("Auto", "Dark", "Light")) {
                $sync.preferences.theme = $loadedTheme
            }
        }

        if ($null -ne $data.PSObject.Properties["fontScale"] -and $null -ne $data.fontScale) {
            $parsedScale = ConvertTo-WinXInvariantDouble -Value $data.fontScale -Default ([double]::NaN)
            if (-not [double]::IsNaN($parsedScale)) {
                $clampedScale = [math]::Round([math]::Max(0.75, [math]::Min(2.0, $parsedScale)), 2)
                $sync.FontScaleFactor = $clampedScale
            }
        }

        $validTabs = @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner", "Restore")
        if ($null -ne $data.PSObject.Properties["activeTab"] -and -not [string]::IsNullOrWhiteSpace([string]$data.activeTab)) {
            $loadedTab = [string]$data.activeTab
            if ($loadedTab -in $validTabs) {
                $sync.preferences.activeTab = $loadedTab
            }
        }

        if ($null -ne $data.PSObject.Properties["window"] -and $null -ne $data.window) {
            $wObj = $data.window
            $wWidth = ConvertTo-WinXInvariantDouble -Value $wObj.width -Default ([double]::NaN)
            $wHeight = ConvertTo-WinXInvariantDouble -Value $wObj.height -Default ([double]::NaN)
            $wLeft = ConvertTo-WinXInvariantDouble -Value $wObj.left -Default ([double]::NaN)
            $wTop = ConvertTo-WinXInvariantDouble -Value $wObj.top -Default ([double]::NaN)
            $wState = if ($null -ne $wObj.PSObject.Properties["state"] -and ([string]$wObj.state -eq "Maximized")) { "Maximized" } else { "Normal" }

            if (-not [double]::IsNaN($wWidth) -and -not [double]::IsNaN($wHeight) -and
                -not [double]::IsNaN($wLeft) -and -not [double]::IsNaN($wTop) -and
                $wWidth -ge 640 -and $wHeight -ge 400) {
                $sync.preferences.window = [ordered]@{
                    width  = [math]::Round($wWidth, 0)
                    height = [math]::Round($wHeight, 0)
                    left   = [math]::Round($wLeft, 0)
                    top    = [math]::Round($wTop, 0)
                    state  = $wState
                }
            }
        }

        Write-WinXLog -Component "UI" -Message "Loaded portable UI preferences from '$prefsPath' (Theme=$($sync.preferences.theme), FontScale=$($sync.FontScaleFactor), Tab=$($sync.preferences.activeTab))."
        return $true
    } catch {
        Write-WinXLog -Level "WARN" -Component "UI" -Message "Could not parse portable UI preferences '$prefsPath': $($_.Exception.Message)"
        return $false
    }
}

function Save-WinXUiPreferences {
    param(
        [string]$Theme,
        [Nullable[double]]$FontScale,
        [string]$ActiveTab,
        [switch]$CaptureWindow
    )

    if ($sync.LoadingUiPreferences) {
        return $false
    }

    $prefsPath = Get-WinXUiPreferencesPath
    if ([string]::IsNullOrWhiteSpace($prefsPath)) {
        return $false
    }

    if ($CaptureWindow -or ($sync.Form -and $sync.Form.IsLoaded)) {
        Sync-WinXWindowPreferencesSnapshot
    }

    $resolvedTheme = if (-not [string]::IsNullOrWhiteSpace($Theme)) {
        $Theme
    } elseif ($sync.preferences -and $sync.preferences.theme) {
        [string]$sync.preferences.theme
    } else {
        "Auto"
    }
    if ($resolvedTheme -notin @("Auto", "Dark", "Light")) {
        $resolvedTheme = "Auto"
    }

    $resolvedScale = if ($null -ne $FontScale) {
        [double]$FontScale
    } elseif ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) {
        [double]$sync.FontScaleFactor
    } else {
        1.0
    }
    $resolvedScale = [math]::Round([math]::Max(0.75, [math]::Min(2.0, $resolvedScale)), 2)

    $validTabs = @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner", "Restore")
    $resolvedTab = if (-not [string]::IsNullOrWhiteSpace($ActiveTab) -and ($ActiveTab -in $validTabs)) {
        $ActiveTab
    } elseif ($sync.preferences -and $sync.preferences.activeTab -and ([string]$sync.preferences.activeTab -in $validTabs)) {
        [string]$sync.preferences.activeTab
    } elseif (-not [string]::IsNullOrWhiteSpace([string]$sync.currentTab) -and ([string]$sync.currentTab -in $validTabs)) {
        [string]$sync.currentTab
    } else {
        "Tweaks"
    }

    if ($null -eq $sync.SaveUiLock) {
        $sync.SaveUiLock = [object]::new()
    }

    [System.Threading.Monitor]::Enter($sync.SaveUiLock)
    try {
        if (Test-Path -LiteralPath $prefsPath -PathType Leaf) {
            try {
                $existingRaw = [System.IO.File]::ReadAllText($prefsPath, [System.Text.Encoding]::UTF8)
                if (-not [string]::IsNullOrWhiteSpace($existingRaw)) {
                    $existingObj = $existingRaw | ConvertFrom-Json -ErrorAction Stop
                    $sameTheme = ([string]$existingObj.theme -eq $resolvedTheme)
                    $sameScale = ([math]::Abs((ConvertTo-WinXInvariantDouble -Value $existingObj.fontScale -Default 1.0) - $resolvedScale) -lt 0.001)
                    $sameTab = ([string]$existingObj.activeTab -eq $resolvedTab)
                    $curWin = if ($sync.preferences -and $sync.preferences.ContainsKey("window")) { $sync.preferences.window } else { $null }
                    $extWin = if ($null -ne $existingObj.PSObject.Properties["window"]) { $existingObj.window } else { $null }
                    $sameWindow = $false
                    if ($null -eq $curWin -and $null -eq $extWin) {
                        $sameWindow = $true
                    } elseif ($null -ne $curWin -and $null -ne $extWin) {
                        $sameWindow = (
                            ([math]::Round((ConvertTo-WinXInvariantDouble -Value $extWin.width -Default -1), 0) -eq [math]::Round([double]$curWin.width, 0)) -and
                            ([math]::Round((ConvertTo-WinXInvariantDouble -Value $extWin.height -Default -1), 0) -eq [math]::Round([double]$curWin.height, 0)) -and
                            ([math]::Round((ConvertTo-WinXInvariantDouble -Value $extWin.left -Default -1), 0) -eq [math]::Round([double]$curWin.left, 0)) -and
                            ([math]::Round((ConvertTo-WinXInvariantDouble -Value $extWin.top -Default -1), 0) -eq [math]::Round([double]$curWin.top, 0)) -and
                            ([string]$extWin.state -eq [string]$curWin.state)
                        )
                    }
                    $allowedUiKeys = @("schema", "version", "updatedAt", "theme", "fontScale", "activeTab", "window")
                    $hasNonUiProps = @($existingObj.PSObject.Properties | Where-Object { $_.Name -notin $allowedUiKeys }).Count -gt 0
                    if ($sameTheme -and $sameScale -and $sameTab -and $sameWindow) {
                        if (-not $hasNonUiProps) { return $true }
                    }
                }
            } catch { }
        }

        $saveDir = Split-Path -Parent $prefsPath
        if (-not [string]::IsNullOrWhiteSpace($saveDir) -and -not (Test-Path -LiteralPath $saveDir)) {
            New-Item -Path $saveDir -ItemType Directory -Force -ErrorAction Stop | Out-Null
        }

        $payloadObj = [ordered]@{
            schema    = "WinX-UiPreferences"
            version   = 1
            updatedAt = (Get-Date).ToUniversalTime().ToString("o")
            theme     = $resolvedTheme
            fontScale = $resolvedScale
            activeTab = $resolvedTab
        }
        if ($sync.preferences -and $sync.preferences.ContainsKey("window") -and $null -ne $sync.preferences.window) {
            $payloadObj.window = $sync.preferences.window
        }

        $payload = $payloadObj | ConvertTo-Json -Depth 4
        $tempPath = "$prefsPath.tmp"
        [System.IO.File]::WriteAllText($tempPath, $payload, [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::Copy($tempPath, $prefsPath, $true)
        Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
        Write-WinXLog -Component "UI" -Message "Saved portable UI preferences to '$prefsPath' (Theme=$resolvedTheme, FontScale=$resolvedScale, Tab=$resolvedTab)."
        return $true
    } catch {
        Write-WinXLog -Level "WARN" -Component "UI" -Message "Unable to save portable UI preferences '$prefsPath': $($_.Exception.Message)"
        return $false
    } finally {
        [System.Threading.Monitor]::Exit($sync.SaveUiLock)
    }
}

function Clear-WinXSessionConfigOnExit {
    if ($null -eq $sync) { return }

    try {
        $sync.selectedTweaks = [System.Collections.Generic.List[string]]::new()
        $sync.selectedToggles = [System.Collections.Generic.List[string]]::new()
        $sync.ActiveTweaksPreset = ""
        $sync.TweaksInstalledSnapshot = $null
        $sync.HeadlessPlan = $null

        if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
            Clear-WinXStateCache
        }

        if ($sync.ProTweak) {
            $sync.ProTweak.ActivePresetId = ""
            $sync.ProTweak.PendingImportProfile = $null
            if ($sync.ProTweak.RestorePreviewIds) { try { $sync.ProTweak.RestorePreviewIds.Clear() } catch { } }
            if ($sync.ProTweak.InspectActiveIds) { try { $sync.ProTweak.InspectActiveIds.Clear() } catch { } }
            if ($sync.ProTweak.TweakStates) { try { $sync.ProTweak.TweakStates.Clear() } catch { } }
        }
        if ($sync.Enthusiast) {
            $sync.Enthusiast.ActivePresetId = ""
            $sync.Enthusiast.PendingImportProfile = $null
            if ($sync.Enthusiast.States) { try { $sync.Enthusiast.States.Clear() } catch { } }
        }
        if ($sync.Cleaner) {
            $sync.Cleaner.ActivePresetId = ""
            $sync.Cleaner.PendingImportModuleIds = $null
        }

        $prefsPath = Get-WinXUiPreferencesPath
        if (-not [string]::IsNullOrWhiteSpace($prefsPath)) {
            $saveDir = Split-Path -Parent $prefsPath
            if (-not [string]::IsNullOrWhiteSpace($saveDir) -and (Test-Path -LiteralPath $saveDir -PathType Container)) {
                $transientFiles = Get-ChildItem -LiteralPath $saveDir -File -ErrorAction SilentlyContinue | Where-Object {
                    $_.Name -ne "ui-preferences.json" -and ($_.Name -match '\.tmp$|^session-|^scan-cache|state-cache')
                }
                foreach ($tf in $transientFiles) {
                    Remove-Item -LiteralPath $tf.FullName -Force -ErrorAction SilentlyContinue
                }
            }
        }
        Write-WinXLog -Component "UI" -Message "Cleared session tweak, ProTweaks, Enthusiast, and Cleaner configurations on exit (UI preferences retained)."
    } catch { }
}

