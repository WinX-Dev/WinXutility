function Update-WinXThemeMenuStyles {
    if (-not $sync -or -not $sync.Form) { return }
    $activeTheme = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { "Auto" }
    $themeMenuMap = @{
        "Auto"  = $sync["AutoThemeMenuItem"]
        "Dark"  = $sync["DarkThemeMenuItem"]
        "Light" = $sync["LightThemeMenuItem"]
    }
    foreach ($themeKey in $themeMenuMap.Keys) {
        $mi = $themeMenuMap[$themeKey]
        if ($null -eq $mi) { continue }
        $isActive = ($themeKey -eq $activeTheme)
        $mi.IsChecked = $isActive
        if ($isActive) {
            $mi.FontWeight = [System.Windows.FontWeights]::Bold
            $mi.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, "ButtonBackgroundMouseoverColor")
            $mi.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, "MainForegroundColor")
        } else {
            $mi.FontWeight = [System.Windows.FontWeights]::Normal
            $mi.Background = [System.Windows.Media.Brushes]::Transparent
            $mi.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, "MainForegroundColor")
        }
    }
}

function Start-WinXUserInterface {
    <#
        .SYNOPSIS
            Builds the WinX Utility window, wires its event handlers and runs it to completion

        .DESCRIPTION
            This is the whole interface. It runs on the dedicated STA interface runspace that
            main.ps1 starts, so the thread that owns the window does nothing but paint and
            dispatch: every long operation goes to the worker pool through Start-WinXJob.

            The call blocks until the window is closed, and the interface runspace is the only
            place that is allowed to touch controls directly.
    #>

    $buildClock = [System.Diagnostics.Stopwatch]::StartNew()

    if (Get-Command Enable-WinXDpiAwareness -ErrorAction SilentlyContinue) {
        Enable-WinXDpiAwareness
    }

    Measure-WinXStep -Scope "UI" -Name "load WPF assemblies" -ScriptBlock {
        [void][System.Reflection.Assembly]::LoadWithPartialName('presentationframework')
    }

    [xml]$XAML = $inputXML

    # Read the XAML file
    $readerOperationSuccessful = $false # There's more cases of failure then success.
    $readerFailure = $null
    $reader = (New-Object System.Xml.XmlNodeReader $xaml)
    try {
        Measure-WinXStep -Scope "UI" -Name "parse XAML" -ScriptBlock {
            $sync["Form"] = [Windows.Markup.XamlReader]::Load( $reader )
        }
        $readerOperationSuccessful = $true
    } catch [System.Management.Automation.MethodInvocationException] {
        $readerFailure = $_
        Write-Host "We ran into a problem with the XAML code.  Check the syntax for this control..." -ForegroundColor Red
        Write-Host $error[0].Exception.Message -ForegroundColor Red

        If ($error[0].Exception.Message -like "*button*") {
            write-Host "Ensure your &lt;button in the `$inputXML does NOT have a Click=ButtonClick property.  PS can't handle this`n`n`n`n" -ForegroundColor Red
        }
    } catch {
        $readerFailure = $_
        Write-Host "Unable to load Windows.Markup.XamlReader. Double-check syntax and ensure .net is installed." -ForegroundColor Red
    }

    if (-NOT ($readerOperationSuccessful)) {
        Write-Host "Failed to parse xaml content using Windows.Markup.XamlReader's Load Method." -ForegroundColor Red
        Write-Host "Quitting WinX Utility..." -ForegroundColor Red
        Write-WinXLog -Level "ERROR" -Component "UI" -Message "Failed to parse the XAML content. WinX Utility cannot start."
        throw [System.InvalidOperationException]::new("Failed to parse the XAML content. WinX Utility cannot start.", $readerFailure.Exception)
    }

    # Setup the Window to follow Windows Theme Change events and update the monochrome theme
    # throttle logic needed, because Windows seems to send more than one theme change event per change
    $themeState = @{ LastChange = [datetime]::MinValue }
    $debounceInterval = [timespan]::FromSeconds(2)
    $sync.Form.Add_Loaded({
        $sync.UIWasShown = $true
        $interopHelper = New-Object System.Windows.Interop.WindowInteropHelper $sync.Form
        $hwndSource = [System.Windows.Interop.HwndSource]::FromHwnd($interopHelper.Handle)
        if ($null -ne $hwndSource) {
            $hwndSource.AddHook({
                param (
                    [System.IntPtr]$hwnd,
                    [int]$msg,
                    [System.IntPtr]$wParam,
                    [System.IntPtr]$lParam,
                    [ref]$handled
                )
                $null = $hwnd, $wParam, $lParam
                if ($msg -eq 0x001A) { Request-WinXWindowInsets }
                # Check for the Event WM_SETTINGCHANGE (0x1001A) and validate that Button shows the icon for "Auto" => [char]0xF08C
                if (($msg -eq 0x001A) -and $sync.ThemeButton.Content -eq [char]0xF08C) {
                    $currentTime = [datetime]::Now
                    if ($currentTime - $themeState.LastChange -gt $debounceInterval) {
                        Invoke-WinXThemeChange -theme "Auto"
                        $themeState.LastChange = $currentTime
                        # [ref] out-parameter: assigning to $handled would only replace the local
                        $handled.Value = $true
                    }
                }
                return 0
            })
        }
    })

    Measure-WinXStep -Scope "UI" -Name "apply theme" -ScriptBlock {
        $startupTheme = if ($sync.preferences -and $sync.preferences.theme) { [string]$sync.preferences.theme } else { "Auto" }
        Invoke-WinXThemeChange -theme $startupTheme
    }

    # Tab content is built when its tab is activated: the default tab just before the window is
    # shown, the others when they are opened or warmed up.
    $sync.InitializedTabs = @{}

    #===========================================================================
    # Store Form Objects In PowerShell
    #===========================================================================

    Measure-WinXStep -Scope "UI" -Name "map named controls" -ScriptBlock {
        $xaml.SelectNodes("//*[@Name]") | ForEach-Object {$sync["$("$($psitem.Name)")"] = $sync["Form"].FindName($psitem.Name)}
    }

    Update-WinXThemeMenuStyles

    # Restore saved window geometry safely within current virtual screen bounds
    $sync.PendingRestoreMaximized = $false
    if ($sync.preferences -and $sync.preferences.ContainsKey("window") -and $null -ne $sync.preferences.window) {
        try {
            $savedWin = $sync.preferences.window
            $vLeft = [double][System.Windows.SystemParameters]::VirtualScreenLeft
            $vTop = [double][System.Windows.SystemParameters]::VirtualScreenTop
            $vWidth = [double][System.Windows.SystemParameters]::VirtualScreenWidth
            $vHeight = [double][System.Windows.SystemParameters]::VirtualScreenHeight
            $wArea = [System.Windows.SystemParameters]::WorkArea

            $restWidth = [double]$savedWin.width
            $restHeight = [double]$savedWin.height
            $restLeft = [double]$savedWin.left
            $restTop = [double]$savedWin.top

            if ($wArea.Width -gt 0 -and $wArea.Height -gt 0) {
                $restWidth = [math]::Min([double]$wArea.Width, [math]::Max([math]::Min(1024.0, [double]$wArea.Width), $restWidth))
                $restHeight = [math]::Min([double]$wArea.Height, [math]::Max([math]::Min(640.0, [double]$wArea.Height), $restHeight))
            }

            $vRight = $vLeft + $vWidth
            $vBottom = $vTop + $vHeight
            $rRight = $restLeft + $restWidth
            $rBottom = $restTop + $restHeight
            $overlapX = [math]::Min($vRight, $rRight) - [math]::Max($vLeft, $restLeft)
            $overlapY = [math]::Min($vBottom, $rBottom) - [math]::Max($vTop, $restTop)

            if ($overlapX -ge 120 -and $overlapY -ge 120) {
                $sync.Form.WindowStartupLocation = [System.Windows.WindowStartupLocation]::Manual
                $sync.Form.Width = $restWidth
                $sync.Form.Height = $restHeight
                $sync.Form.Left = $restLeft
                $sync.Form.Top = $restTop
                if ([string]$savedWin.state -eq "Maximized") {
                    $sync.PendingRestoreMaximized = $true
                }
            }
        } catch { }
    }

    if ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) {
        $loadedScale = [math]::Round([math]::Max(0.75, [math]::Min(2.0, [double]$sync.FontScaleFactor)), 2)
        $sync.FontScaleFactor = $loadedScale
        $sync.LoadingUiPreferences = $true
        try {
            if ($null -ne $sync["FontScalingSlider"]) {
                $sync["FontScalingSlider"].Value = $loadedScale
            }
            if ($null -ne $sync["FontScalingValue"]) {
                $sync["FontScalingValue"].Text = "$([math]::Round($loadedScale * 100))%"
            }
            if ([math]::Abs($loadedScale - 1.0) -ge 0.001) {
                Invoke-WinXFontScaling -ScaleFactor $loadedScale -SkipSave
            }
        } finally {
            $sync.LoadingUiPreferences = $false
        }
    }

    $sync.WindowInsetsPending = $false
    $sync.WindowInsetsUpdate = [action]{
        $sync.WindowInsetsPending = $false
        if (Test-WinXUIAlive) { Update-WinXWindowInsets }
    }
    $sync.Form.Add_Loaded({ Request-WinXWindowInsets })
    $sync.Form.Add_StateChanged({ Request-WinXWindowInsets })
    $sync.Form.Add_SizeChanged({ Request-WinXWindowInsets })
    $sync.Form.Add_LocationChanged({ Request-WinXWindowInsets })
    $sync.Form.Add_DpiChanged({ Request-WinXWindowInsets })

    # Built here so it carries this runspace's session state: posted work then runs as ordinary
    # interface code, not a much slower cross-runspace nested pipeline. Invoke-WPFUIThread is the
    # caller-facing side.
    $sync.UIDispatchDelegate = [System.Func[object, object]]{
        param($Work)

        try {
            $body = [scriptblock]::Create($Work.Body)
            $parameters = $Work.Parameters
            if ($parameters -and $parameters.Count -gt 0) {
                & $body @parameters
            } else {
                & $body
            }
        } catch {
            if ($Work.PropagateErrors) {
                throw
            }
            # Fire-and-forget work has no waiting caller to report its failure.
            Write-WinXErrorRecord -ErrorRecord $_ -Component "UI" -Context "Interface work"
        }
    }

    Measure-WinXStep -Scope "UI" -Name "wire static button clicks" -ScriptBlock {
        # CheckBox and RadioButton also derive from ButtonBase, so the exact type name is what
        # decides, not -is
        $clickableTypes = [System.Collections.Generic.HashSet[string]]::new([string[]]@("Button", "ToggleButton"), [StringComparer]::OrdinalIgnoreCase)
        $alreadyWired = [System.Collections.Generic.HashSet[string]]::new([string[]]@($sync.Buttons), [StringComparer]::OrdinalIgnoreCase)

        $clickHandler = {
            [System.Object]$Sender = $args[0]
            Invoke-WPFButton $Sender.name
        }

        [System.Threading.Monitor]::Enter($sync.SyncRoot)
        try {
            $syncEntries = @($sync.GetEnumerator())
        } finally {
            [System.Threading.Monitor]::Exit($sync.SyncRoot)
        }

        foreach ($entry in $syncEntries) {
            $control = $entry.Value
            if ($null -eq $control -or -not $clickableTypes.Contains($control.GetType().Name)) {
                continue
            }
            if (-not $alreadyWired.Add([string]$entry.Key)) {
                continue
            }

            $control.Add_Click($clickHandler)
            $sync.Buttons.Add($entry.Key) | Out-Null
        }
    }

    #===========================================================================
    # Setup and Show the Form
    #===========================================================================

    # Progress bar in taskbaritem > Set-WinXProgressbar
    $sync["Form"].TaskbarItemInfo = New-Object System.Windows.Shell.TaskbarItemInfo
    Set-WinXTaskbaritem -state "None"

    # Wired before the window is shown, so work queued during startup already knows to stand
    # aside for anything the user does
    Register-WinXInputWatch

    # Set the titlebar & window icon from WinXicon\WinX.ico when available
    $sync["Form"].title = $sync["Form"].title + " " + $sync.version
    try {
        $iconCandidates = @()
        if ($sync.iconPath) {
            $iconCandidates += [string]$sync.iconPath
        }
        if ($sync.iconDir) {
            $iconCandidates += (Join-Path $sync.iconDir "WinX.ico")
        }
        if ($sync.winxdir) {
            $iconCandidates += (Join-Path (Join-Path $sync.winxdir "WinXicon") "WinX.ico")
            $iconCandidates += (Join-Path $sync.winxdir "WinX.ico")
            $parentDir = Split-Path -Parent $sync.winxdir
            if ($parentDir) { $iconCandidates += (Join-Path $parentDir "WinX.ico") }
        }
        $resolvedIcon = $iconCandidates | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
        if ($resolvedIcon) {
            $sync["Form"].Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create([Uri]::new($resolvedIcon))
        } elseif (-not [string]::IsNullOrWhiteSpace($sync.IconBase64) -and ($sync.IconBase64 -ne ('#{' + 'iconbase64}'))) {
            $iconBytes = [System.Convert]::FromBase64String($sync.IconBase64)
            $iconStream = [System.IO.MemoryStream]::new($iconBytes)
            try {
                $sync["Form"].Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create(
                    $iconStream,
                    [System.Windows.Media.Imaging.BitmapCreateOptions]::None,
                    [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                )
            } finally {
                $iconStream.Dispose()
            }
        }
    } catch { }
    # Set the commands that will run when the form is closed
    $sync["Form"].Add_Closing({
        param($eventSender, $closingArgs)
        $null = $eventSender

        # The pool cannot be torn down under work that is still running: the runspace error that
        # follows is unhandled and ends the process
        if (($sync.ActiveJob -or $sync.JobQueue.Count -gt 0) -and -not $sync.ForceClose) {
            $closingArgs.Cancel = $true
            $runningJob = if ($sync.ActiveJob) { $sync.ActiveJob } else { "Queued operations" }
            Invoke-WinXCloseRequest -RunningJob $runningJob -QueuedCount $sync.JobQueue.Count
            return
        }

        # Past the prompt the window is closing for good, and nothing queued may start after it
        $null = Clear-WinXJobQueue

        # Persist UI appearance only (theme, font scale, active tab, window bounds) and clear session tweak configs on exit
        $sync.LoadingUiPreferences = $false
        $null = Save-WinXUiPreferences -CaptureWindow
        if (Get-Command Clear-WinXSessionConfigOnExit -ErrorAction SilentlyContinue) {
            Clear-WinXSessionConfigOnExit
        }

        # Work that is meant to outlive the window needs the pool it is running on. main.ps1
        # waits for it and shuts the pool down once it is done.
        if ($sync.FinishInConsole) {
            Write-WinXLog -Component "UI" -Message "Window closing, leaving $($sync.ActiveJob) to finish in the console."
            return
        }

        # main.ps1 owns pool shutdown after the window has finished closing. Doing it from this
        # dispatcher callback can deadlock with a worker that is in its UI-thread cleanup block.
        Write-WinXLog -Component "UI" -Message "Window closing; the main thread will shut down the worker pool."
    })

    # Keyboard accessibility shortcuts
    function Invoke-WinXFontScaleStep([double]$Step) {
        $baseScale = if ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) {
            [double]$sync.FontScaleFactor
        } elseif ($null -ne $sync["FontScalingSlider"]) {
            [double]$sync["FontScalingSlider"].Value
        } else {
            1.0
        }
        $nextScale = [math]::Round([math]::Max(0.75, [math]::Min(2.0, $baseScale + $Step)), 2)
        $sync.LoadingUiPreferences = $true
        try {
            if ($null -ne $sync["FontScalingSlider"]) {
                $sync["FontScalingSlider"].Value = $nextScale
            }
            if ($null -ne $sync["FontScalingValue"]) {
                $sync["FontScalingValue"].Text = "$([math]::Round($nextScale * 100))%"
            }
        } finally {
            $sync.LoadingUiPreferences = $false
        }
        Invoke-WinXFontScaling -ScaleFactor $nextScale -SkipSave
    }

    $commonKeyEvents = {
        if ($sync.ActiveJob) {
            return
        }

        # Handle Ctrl key combinations for specific actions
        if ($_.KeyboardDevice.Modifiers -eq "Ctrl") {
            $keyEventArgs = $_
            switch ($_.Key) {
                "Q" { $this.Close() } # Close the application
            }
        }
        $ctrlShiftModifiers = [Windows.Input.ModifierKeys]::Control -bor [Windows.Input.ModifierKeys]::Shift
        if ($_.KeyboardDevice.Modifiers -eq "Ctrl" -or $_.KeyboardDevice.Modifiers -eq $ctrlShiftModifiers) {
            $keyEventArgs = $_
            switch ($_.Key) {
                { $_ -in "OemPlus", "Add" } { Invoke-WinXFontScaleStep 0.05; $keyEventArgs.Handled = $true }
                { $_ -in "OemMinus", "Subtract" } { Invoke-WinXFontScaleStep -0.05; $keyEventArgs.Handled = $true }
            }
        }
    }
    $sync["Form"].Add_PreViewKeyDown($commonKeyEvents)
    $sync["Form"].Add_PreviewMouseWheel({
        if ([Windows.Input.Keyboard]::Modifiers -eq "Ctrl") { Invoke-WinXFontScaleStep $(if ($_.Delta -gt 0) { 0.05 } else { -0.05 }); $_.Handled = $true }
    })

    function Test-WinXPopupTargetHit {
        param(
            [System.Windows.DependencyObject]$Source,
            [string]$Kind
        )
        $cur = $Source
        $themeChild = if ($sync["ThemePopup"]) { $sync["ThemePopup"].Child } else { $null }
        $settingsChild = if ($sync["SettingsPopup"]) { $sync["SettingsPopup"].Child } else { $null }
        while ($null -ne $cur) {
            if ($Kind -eq "Theme" -and ($cur -eq $sync["ThemeButton"] -or $cur -eq $sync["ThemePopup"] -or ($null -ne $themeChild -and $cur -eq $themeChild))) {
                return $true
            }
            if ($Kind -eq "Settings" -and ($cur -eq $sync["SettingsButton"] -or $cur -eq $sync["SettingsPopup"] -or ($null -ne $settingsChild -and $cur -eq $settingsChild))) {
                return $true
            }
            $next = $null
            if ($cur -is [System.Windows.Media.Visual] -or $cur -is [System.Windows.Media.Media3D.Visual3D]) {
                $next = [System.Windows.Media.VisualTreeHelper]::GetParent($cur)
            }
            if ($null -eq $next) {
                $next = [System.Windows.LogicalTreeHelper]::GetParent($cur)
            }
            $cur = $next
        }
        return $false
    }

    $sync["Form"].Add_PreviewMouseLeftButtonDown({
        param($eventSender, $mouseArgs)
        $null = $eventSender
        $src = $mouseArgs.OriginalSource -as [System.Windows.DependencyObject]
        $hitTheme = Test-WinXPopupTargetHit -Source $src -Kind "Theme"
        $hitSettings = Test-WinXPopupTargetHit -Source $src -Kind "Settings"
        $toHide = @()
        if (-not $hitTheme -and $sync["ThemePopup"] -and $sync["ThemePopup"].IsOpen) { $toHide += "Theme" }
        if (-not $hitSettings -and $sync["SettingsPopup"] -and $sync["SettingsPopup"].IsOpen) { $toHide += "Settings" }
        if ($toHide.Count -gt 0) {
            Invoke-WPFPopup -Action "Hide" -Popups $toHide
        }
    })

    $sync["Form"].Add_MouseLeftButtonDown({
        param($eventSender, $mouseArgs)
        $null = $eventSender
        $src = $mouseArgs.OriginalSource -as [System.Windows.DependencyObject]
        if ((Test-WinXPopupTargetHit -Source $src -Kind "Theme") -or (Test-WinXPopupTargetHit -Source $src -Kind "Settings")) {
            return
        }
        Invoke-WPFPopup -Action "Hide" -Popups @("Settings", "Theme")
        if ($mouseArgs.ChangedButton -eq [System.Windows.Input.MouseButton]::Left -and $mouseArgs.ButtonState -eq [System.Windows.Input.MouseButtonState]::Pressed) {
            try { $sync["Form"].DragMove() } catch { }
        }
    })

    $sync["Form"].Add_MouseDoubleClick({
        if ($_.OriginalSource.Name -eq "NavDockPanel" -or
            $_.OriginalSource.Name -eq "GridBesideNavDockPanel") {
                if ($sync["Form"].WindowState -eq [Windows.WindowState]::Normal) {
                    [Windows.SystemCommands]::MaximizeWindow($sync.Form)
                }
                else{
                    [Windows.SystemCommands]::RestoreWindow($sync.Form)
                }
        }
    })

    $sync["Form"].Add_Deactivated({
        Invoke-WPFPopup -Action "Hide" -Popups @("Settings", "Theme")
    })

    $sync["Form"].Add_ContentRendered({
        $workArea = [System.Windows.SystemParameters]::WorkArea
        if ($workArea.Width -gt 0 -and $workArea.Height -gt 0) {
            $sync.Form.MinWidth = [Math]::Min(1024.0, [double]$workArea.Width)
            $sync.Form.MinHeight = [Math]::Min(640.0, [double]$workArea.Height)

            if ($sync.Form.WindowState -eq [Windows.WindowState]::Normal -and ($sync.Form.ActualWidth -gt $workArea.Width -or $sync.Form.ActualHeight -gt $workArea.Height)) {
                $sync.Form.Width = [Math]::Min([double]$sync.Form.Width, [double]$workArea.Width)
                $sync.Form.Height = [Math]::Min([double]$sync.Form.Height, [double]$workArea.Height)
                $sync.Form.Left = $workArea.Left + (($workArea.Width - $sync.Form.Width) / 2.0)
                $sync.Form.Top = $workArea.Top + (($workArea.Height - $sync.Form.Height) / 2.0)
            }
        }

        if ($PARAM_OFFLINE) {
            $sync.WPFOfflineBanner.Visibility = [System.Windows.Visibility]::Visible
            Write-Host "Offline mode enabled." -ForegroundColor Yellow
        }
        $startupTab = if ($sync.preferences -and $sync.preferences.activeTab -and ($sync.preferences.activeTab -in @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner", "Restore"))) {
            [string]$sync.preferences.activeTab
        } else {
            "Tweaks"
        }
        if (-not $sync.InitializedTabs[$startupTab]) {
            Invoke-WPFTab $startupTab -Yield -SkipAutoScan
        }

        if ($null -ne $sync["StartupScanLogoHost"] -and $sync["StartupScanLogoHost"].Child -eq $null) {
            $sync["StartupScanLogoHost"].Child = (Invoke-WinXAssets -Type "logo" -Size 76)
        }

        $sync["Form"].Focus()
        if (Get-Command Get-WinXUiPreferencesPath -ErrorAction SilentlyContinue) {
            $initialPrefsPath = Get-WinXUiPreferencesPath
            if (-not [string]::IsNullOrWhiteSpace($initialPrefsPath) -and -not (Test-Path -LiteralPath $initialPrefsPath -PathType Leaf)) {
                $prevLoadingPrefs = $sync.LoadingUiPreferences
                $sync.LoadingUiPreferences = $false
                try {
                    $null = Save-WinXUiPreferences -CaptureWindow
                } finally {
                    $sync.LoadingUiPreferences = $prevLoadingPrefs
                }
            }
        }
        $sync["Form"].Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{
            Initialize-WinXRunspacePool | Out-Null
            Set-WinXTaskbaritem -overlay "logo"
            if (Get-Command Start-WinXStartupCompatibilityScan -ErrorAction SilentlyContinue) {
                Start-WinXStartupCompatibilityScan
            }
        }) | Out-Null
    })

    $sync["Form"].Add_Loaded({
        param($e)
        $null = $e
        $workArea = [System.Windows.SystemParameters]::WorkArea
        $targetMinWidth = 1024.0
        $targetMinHeight = 640.0
        if ($workArea.Width -gt 0 -and $workArea.Height -gt 0) {
            $targetMinWidth = [Math]::Min(1024.0, [double]$workArea.Width)
            $targetMinHeight = [Math]::Min(640.0, [double]$workArea.Height)
        }
        $sync.Form.MinWidth = $targetMinWidth
        $sync.Form.MinHeight = $targetMinHeight
        $sync["Form"].MaxWidth = [Double]::PositiveInfinity
        $sync["Form"].MaxHeight = [Double]::PositiveInfinity
        if ($sync.PendingRestoreMaximized) {
            $sync.PendingRestoreMaximized = $false
            $sync.Form.WindowState = [Windows.WindowState]::Maximized
        }

        try {
            if (-not ('WinX.DwmCorner' -as [type])) {
                Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace WinX {
    public static class DwmCorner {
        [DllImport("dwmapi.dll", PreserveSig = true)]
        public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
    }
}
"@ -ErrorAction Stop
            }
            $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $sync.Form).Handle
            if ($hwnd -ne [IntPtr]::Zero) {
                $cornerPref = 2 # DWMWCP_ROUND
                [void][WinX.DwmCorner]::DwmSetWindowAttribute($hwnd, 33, [ref]$cornerPref, 4)
                if ('WinX.DpiAwareness' -as [type]) {
                    $dpiInfo = [WinX.DpiAwareness]::DescribeWindowDpi($hwnd)
                    $tier = ([System.Windows.Media.RenderCapability]::Tier -shr 16)
                    Write-WinXLog -Component "UI" -Message "Window initialized: $dpiInfo, RenderTier=$tier, Size=$([int]$sync.Form.ActualWidth)x$([int]$sync.Form.ActualHeight) DIPs"
                }
            }
        } catch { }
    })

    Measure-WinXStep -Scope "UI" -Name "build nav logo" -ScriptBlock {
        $NavLogoPanel = $sync["Form"].FindName("NavLogoPanel")
        if ($null -ne $NavLogoPanel -and $NavLogoPanel.Children.Count -eq 0) {
            $NavLogoPanel.Children.Add((Invoke-WinXAssets -Type "logo" -Size 28)) | Out-Null
            $brand = New-Object Windows.Controls.TextBlock
            $brand.Text = "WinX Utility"
            $brand.FontFamily = [Windows.Media.FontFamily]::new("Segoe UI")
            $brand.FontSize = 20
            $brand.FontWeight = "Bold"
            $brand.VerticalAlignment = "Center"
            $brand.Margin = "10,0,10,0"
            $brand.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "MainForegroundColor")
            $NavLogoPanel.Children.Add($brand) | Out-Null
        }
    }

    $sync["Form"].Add_Activated({
        if (-not $sync.ActiveJob -and ($null -eq $sync.Form.TaskbarItemInfo.Overlay)) {
            Set-WinXTaskbaritem -overlay "logo"
        }
    })

    $sync["ThemeButton"].Add_Click({
        Invoke-WPFPopup -PopupActionTable @{ "Settings" = "Hide"; "Theme" = "Toggle" }
    })
    $sync["AutoThemeMenuItem"].Add_Click({
        Invoke-WPFPopup -Action "Hide" -Popups @("Theme")
        Invoke-WinXThemeChange -theme "Auto"
    })
    $sync["DarkThemeMenuItem"].Add_Click({
        Invoke-WPFPopup -Action "Hide" -Popups @("Theme")
        Invoke-WinXThemeChange -theme "Dark"
    })
    $sync["LightThemeMenuItem"].Add_Click({
        Invoke-WPFPopup -Action "Hide" -Popups @("Theme")
        Invoke-WinXThemeChange -theme "Light"
    })

    # A popup that closes on outside clicks also closes on the click that would toggle it, which
    # would then reopen it, so a click straight after a close is that same click
    $sync.JobQueuePopupClosedAt = [DateTime]::MinValue
    $sync["JobQueuePopup"].Add_Closed({ $sync.JobQueuePopupClosedAt = [DateTime]::UtcNow })
    $sync["JobQueuePopup"].Add_Opened({ Update-WinXJobQueueUI })
    $sync["JobQueueButton"].Add_Click({
        if (([DateTime]::UtcNow - $sync.JobQueuePopupClosedAt).TotalMilliseconds -lt 300) { return }
        Invoke-WPFPopup -PopupActionTable @{ "Settings" = "Hide"; "Theme" = "Hide"; "JobQueue" = "Show" }
    })

    $sync["SettingsButton"].Add_Click({
        Invoke-WPFPopup -PopupActionTable @{ "Settings" = "Toggle"; "Theme" = "Hide" }
    })
    if ($null -ne $sync["ImportFullProfileMenuItem"]) {
        $sync["ImportFullProfileMenuItem"].Add_Click({
            Invoke-WPFPopup -Action "Hide" -Popups @("Settings")
            Import-WinXFullSuiteProfile
        })
    }
    if ($null -ne $sync["ExportFullProfileMenuItem"]) {
        $sync["ExportFullProfileMenuItem"].Add_Click({
            Invoke-WPFPopup -Action "Hide" -Popups @("Settings")
            Export-WinXFullSuiteProfile
        })
    }
    $sync["AboutMenuItem"].Add_Click({
        Invoke-WPFPopup -Action "Hide" -Popups @("Settings")

        $authorInfo = @"
WinX Utility v$($sync.version)
Unified 5-in-1 Portable Windows 10 & 11 Optimization, Cleaner, and Restore Suite.

Workspaces (136 Modules + Restore Hub):
- Tweaks (62): Core Windows 10/11 privacy, services, UI & IPv4/IPv6 DNS presets
- ProTweaks (26): Low-latency kernel scheduling, GPU/HAGS, PCI MSI/IRQ & IFEO priority
- Enthusiast (32): Hardware-aware BCD, per-NIC TCP/IP, NTFS, USB/HID & MMCSS audio
- Cleaner (16): Live-scanned temp, login-safe browser cache, shader, DISM & SSD TRIM
- Restore Hub: Live state audit, 1-click transaction rollback, .reg & Restore Point tools

Portable Storage Layout (.\WinXutility\):
- Engine & SaveUi: .\WinXutility\WinXengine\SaveUi\ (theme, scale & Full Suite Profiles)
- Rollback Backups: .\WinXutility\backups\ (pre-apply state snapshots)
- Launcher Icon & Logs: .\WinXutility\WinXicon\WinX.ico & .\WinXutility\logs\WinX-Utility.log

License: MIT License (Open Source) - Free to use, modify, and distribute with attribution.
"@
        Show-CustomDialog -Title "About WinX Utility" -Message $authorInfo -Width 580 -Height 450 -EnableScroll $true
    })
    # Font Scaling & Popup Sync Handlers (inside SettingsPopup)
    $sync["SettingsPopup"].Add_Opened({
        $curScale = if ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) { [double]$sync.FontScaleFactor } else { 1.0 }
        $sync.LoadingUiPreferences = $true
        try {
            if ($null -ne $sync["FontScalingSlider"]) {
                $sync["FontScalingSlider"].Value = $curScale
            }
            if ($null -ne $sync["FontScalingValue"]) {
                $sync["FontScalingValue"].Text = "$([math]::Round($curScale * 100))%"
            }
        } finally {
            $sync.LoadingUiPreferences = $false
        }
    })

    $sync["SettingsPopup"].Add_Closed({
        $committedScale = if ($sync.ContainsKey("FontScaleFactor") -and $null -ne $sync.FontScaleFactor) { [math]::Round([double]$sync.FontScaleFactor, 2) } else { 1.0 }
        $sync.LoadingUiPreferences = $true
        try {
            if ($null -ne $sync["FontScalingSlider"]) {
                $sync["FontScalingSlider"].Value = $committedScale
            }
            if ($null -ne $sync["FontScalingValue"]) {
                $sync["FontScalingValue"].Text = "$([math]::Round($committedScale * 100))%"
            }
        } finally {
            $sync.LoadingUiPreferences = $false
        }
    })

    $sync["ThemePopup"].Add_Opened({
        Update-WinXThemeMenuStyles
    })

    $sync["FontScalingSlider"].Add_ValueChanged({
        param($slider)
        if ($null -ne $slider -and $null -ne $sync["FontScalingValue"]) {
            $percentage = [math]::Round([double]$slider.Value * 100)
            $sync["FontScalingValue"].Text = "$percentage%"
        }
    })

    $sync["FontScalingResetButton"].Add_Click({
        $sync.LoadingUiPreferences = $true
        try {
            $sync.FontScalingSlider.Value = 1.0
            $sync.FontScalingValue.Text = "100%"
        } finally {
            $sync.LoadingUiPreferences = $false
        }
        Invoke-WinXFontScaling -ScaleFactor 1.0 -SkipSave
    })

    $sync["FontScalingApplyButton"].Add_Click({
        $scaleFactor = [math]::Round([double]$sync.FontScalingSlider.Value, 2)
        Invoke-WinXFontScaling -ScaleFactor $scaleFactor -SkipSave
        Invoke-WPFPopup -Action "Hide" -Popups @("Settings")
    })

    $buildClock.Stop()
    Write-WinXLog -Level "DEBUG" -Component "UI" -Message "Interface built in $($buildClock.ElapsedMilliseconds) ms, showing the window."
    Write-WinXTimingSummary -Scope "UI" -TotalMilliseconds $buildClock.ElapsedMilliseconds

    # Input priority runs behind everything already queued, so this fires at the first moment
    # the window could actually service a click
    $sync["Form"].Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Input, [action]{
        $sinceStart = [int]((Get-Date) - $sync.StartedAt).TotalMilliseconds
        Write-WinXLog -Level "DEBUG" -Component "UI" -Message "timing: interface ready for input $sinceStart ms after start."
    }) | Out-Null

    # Build the startup workspace tab before showing the window so it is ready immediately.
    $startupTabBeforeShow = if ($sync.preferences -and $sync.preferences.activeTab -and ($sync.preferences.activeTab -in @("Tweaks", "ProTweaks", "Enthusiast", "Cleaner", "Restore"))) {
        [string]$sync.preferences.activeTab
    } else {
        "Tweaks"
    }
    $sync.BuildingBeforeShow = $true
    $sync.LoadingUiPreferences = $true
    try {
        Measure-WinXStep -Scope "UI" -Name "build default tweaks tab before show" -ScriptBlock { Invoke-WPFTab $startupTabBeforeShow -SkipAutoScan }
    } finally {
        $sync.LoadingUiPreferences = $false
        $sync.BuildingBeforeShow = $false
    }
    Update-WinXNavTabStyles

    $sync["Form"].ShowDialog() | Out-Null

    # ShowDialog returns once the window is gone; stop the dispatcher so this runspace can close
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}
