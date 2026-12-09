function Show-WinXMessage {
    <#
    .SYNOPSIS
        Shows a Monochrome Studio themed WinX Utility message dialog and returns the selected result.

    .DESCRIPTION
        Message dialogs need the interface thread, so this marshals onto it and can therefore be
        called from a job body as well as from an event handler. Every prompt is also written to
        the session log so the log shows what the user was asked and not just what happened next.

        With no window there is nobody to click, so nothing is shown. A modal put up in that
        state never returns and takes the worker with it.
    #>
    param (
        [string]$Message,
        [string]$Title = "WinX Utility",
        $Button = "OK",
        $Icon = "Information"
    )

    Write-WinXLog -Component "Dialog" -Message "$Title : $($Message -replace '\r?\n', ' ')"

    if (-not (Test-WinXUIAlive)) {
        $unattended = if ("$Button" -eq "OK") { "OK" } else { "No" }
        Write-WinXLog -Level "WARN" -Component "Dialog" -Message "No window to ask on, answering '$unattended' for: $Title"
        return $unattended
    }

    return Invoke-WPFUIThread -PassThru -Parameters @{
        Message = $Message
        Title   = $Title
        Button  = "$Button"
        Icon    = "$Icon"
    } -ScriptBlock {
        param($Message, $Title, $Button, $Icon)

        $res = if ($sync.Form -and $sync.Form.Resources) { $sync.Form.Resources } else { $null }
        $getRes = {
            param([string]$Key, $Fallback)
            try {
                if ($res -and $res.Contains($Key) -and $null -ne $res[$Key]) { return $res[$Key] }
            } catch { }
            return $Fallback
        }

        $bgBrush = & $getRes "MainBackgroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(10, 10, 10)))
        $surfaceBrush = & $getRes "SurfaceBackgroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(18, 18, 18)))
        $fgBrush = & $getRes "MainForegroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(250, 250, 250)))
        $mutedBrush = & $getRes "LinkForegroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(161, 161, 170)))
        $borderBrush = & $getRes "BorderColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(38, 38, 38)))
        $btnBgBrush = & $getRes "ButtonBackgroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(24, 24, 27)))
        $btnFgBrush = & $getRes "ButtonForegroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(250, 250, 250)))
        $primaryBgBrush = & $getRes "ButtonTweaksBackgroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(250, 250, 250)))
        $primaryFgBrush = & $getRes "ButtonTweaksForegroundColor" ([Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(10, 10, 10)))
        $fontFamily = & $getRes "FontFamily" ([Windows.Media.FontFamily]::new("Segoe UI"))

        $dialog = New-Object Windows.Window
        $dialog.Title = if ([string]::IsNullOrWhiteSpace($Title)) { "WinX Utility" } else { $Title }
        $dialog.MinWidth = 410
        $dialog.MaxWidth = 560
        $dialog.MinHeight = 190
        $dialog.MaxHeight = 460
        $dialog.SizeToContent = [Windows.SizeToContent]::WidthAndHeight
        $dialog.WindowStyle = [Windows.WindowStyle]::None
        $dialog.ResizeMode = [Windows.ResizeMode]::NoResize
        $dialog.AllowsTransparency = $true
        $dialog.Background = [Windows.Media.Brushes]::Transparent
        $dialog.Foreground = $fgBrush
        $dialog.FontFamily = $fontFamily
        $dialog.ShowInTaskbar = $false

        try {
            if ((Get-Command Test-WinXUIAlive -ErrorAction SilentlyContinue) -and (Test-WinXUIAlive)) {
                $dialog.Owner = $sync.Form
                $dialog.WindowStartupLocation = [Windows.WindowStartupLocation]::CenterOwner
            } else {
                $dialog.WindowStartupLocation = [Windows.WindowStartupLocation]::CenterScreen
            }
        } catch {
            $dialog.WindowStartupLocation = [Windows.WindowStartupLocation]::CenterScreen
        }

        $outerBorder = New-Object Windows.Controls.Border
        $outerBorder.Background = $bgBrush
        $outerBorder.BorderBrush = $borderBrush
        $outerBorder.BorderThickness = New-Object Windows.Thickness(1)
        $outerBorder.CornerRadius = New-Object Windows.CornerRadius(6)
        $outerBorder.Margin = New-Object Windows.Thickness(10)

        $shadow = New-Object Windows.Media.Effects.DropShadowEffect
        $shadow.Color = [Windows.Media.Color]::FromArgb(170, 0, 0, 0)
        $shadow.Direction = 270
        $shadow.ShadowDepth = 4
        $shadow.BlurRadius = 14
        $outerBorder.Effect = $shadow
        $dialog.Content = $outerBorder

        $rootGrid = New-Object Windows.Controls.Grid
        $rowHeader = New-Object Windows.Controls.RowDefinition; $rowHeader.Height = [Windows.GridLength]::Auto
        $rowBody = New-Object Windows.Controls.RowDefinition; $rowBody.Height = [Windows.GridLength]::new(1, [Windows.GridUnitType]::Star)
        $rowFooter = New-Object Windows.Controls.RowDefinition; $rowFooter.Height = [Windows.GridLength]::Auto
        $rootGrid.RowDefinitions.Add($rowHeader)
        $rootGrid.RowDefinitions.Add($rowBody)
        $rootGrid.RowDefinitions.Add($rowFooter)
        $outerBorder.Child = $rootGrid

        # Header bar (draggable)
        $headerBorder = New-Object Windows.Controls.Border
        $headerBorder.Background = $surfaceBrush
        $headerBorder.BorderBrush = $borderBrush
        $headerBorder.BorderThickness = New-Object Windows.Thickness(0, 0, 0, 1)
        $headerBorder.CornerRadius = New-Object Windows.CornerRadius(6, 6, 0, 0)
        $headerBorder.Padding = New-Object Windows.Thickness(16, 11, 16, 11)
        $headerBorder.Add_MouseLeftButtonDown({
            try { $dialog.DragMove() } catch { }
        })
        [Windows.Controls.Grid]::SetRow($headerBorder, 0)
        $rootGrid.Children.Add($headerBorder) | Out-Null

        $headerStack = New-Object Windows.Controls.StackPanel
        $headerStack.Orientation = [Windows.Controls.Orientation]::Horizontal
        $headerStack.VerticalAlignment = [Windows.VerticalAlignment]::Center
        $headerBorder.Child = $headerStack

        try {
            if (Get-Command Invoke-WinXAssets -ErrorAction SilentlyContinue) {
                $logoEl = Invoke-WinXAssets -Type "logo" -Size 18
                if ($logoEl) {
                    $logoEl.Margin = New-Object Windows.Thickness(0, 0, 10, 0)
                    $headerStack.Children.Add($logoEl) | Out-Null
                }
            }
        } catch { }

        $glyphText = switch ($Icon) {
            "Error"       { "!" }
            "Warning"     { "!" }
            "Exclamation" { "!" }
            "Question"    { "?" }
            default       { "i" }
        }
        $glyphBg = switch ($Icon) {
            "Error"       { [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(185, 28, 28)) }
            "Warning"     { [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(180, 83, 9)) }
            "Exclamation" { [Windows.Media.SolidColorBrush]::new([Windows.Media.Color]::FromRgb(180, 83, 9)) }
            default       { $btnBgBrush }
        }
        $glyphBadge = New-Object Windows.Controls.Border
        $glyphBadge.Width = 20
        $glyphBadge.Height = 20
        $glyphBadge.CornerRadius = New-Object Windows.CornerRadius(3)
        $glyphBadge.Background = $glyphBg
        $glyphBadge.BorderBrush = $borderBrush
        $glyphBadge.BorderThickness = New-Object Windows.Thickness(1)
        $glyphBadge.Margin = New-Object Windows.Thickness(0, 0, 9, 0)
        $glyphLabel = New-Object Windows.Controls.TextBlock
        $glyphLabel.Text = $glyphText
        $glyphLabel.FontSize = 11
        $glyphLabel.FontWeight = "Bold"
        $glyphLabel.Foreground = $fgBrush
        $glyphLabel.HorizontalAlignment = [Windows.HorizontalAlignment]::Center
        $glyphLabel.VerticalAlignment = [Windows.VerticalAlignment]::Center
        $glyphBadge.Child = $glyphLabel
        $headerStack.Children.Add($glyphBadge) | Out-Null

        $titleBlock = New-Object Windows.Controls.TextBlock
        $titleBlock.Text = $dialog.Title
        $titleBlock.FontSize = 13
        $titleBlock.FontWeight = "SemiBold"
        $titleBlock.Foreground = $fgBrush
        $titleBlock.VerticalAlignment = [Windows.VerticalAlignment]::Center
        $headerStack.Children.Add($titleBlock) | Out-Null

        # Body content
        $bodyScroll = New-Object Windows.Controls.ScrollViewer
        $bodyScroll.VerticalScrollBarVisibility = "Auto"
        $bodyScroll.HorizontalScrollBarVisibility = "Disabled"
        $bodyScroll.Margin = New-Object Windows.Thickness(18, 16, 14, 14)
        $bodyScroll.Padding = New-Object Windows.Thickness(0, 0, 4, 0)
        $bodyScroll.MaxHeight = 290
        Set-WinXSlimScrollBar -ScrollViewer $bodyScroll -Window $dialog
        [Windows.Controls.Grid]::SetRow($bodyScroll, 1)
        $rootGrid.Children.Add($bodyScroll) | Out-Null

        $msgBlock = New-Object Windows.Controls.TextBlock
        $msgBlock.Text = [string]$Message
        $msgBlock.TextWrapping = [Windows.TextWrapping]::Wrap
        $msgBlock.FontSize = 12.5
        $msgBlock.LineHeight = 19
        $msgBlock.Foreground = $fgBrush
        $bodyScroll.Content = $msgBlock

        # Footer buttons
        $footerBorder = New-Object Windows.Controls.Border
        $footerBorder.Background = $surfaceBrush
        $footerBorder.BorderBrush = $borderBrush
        $footerBorder.BorderThickness = New-Object Windows.Thickness(0, 1, 0, 0)
        $footerBorder.CornerRadius = New-Object Windows.CornerRadius(0, 0, 6, 6)
        $footerBorder.Padding = New-Object Windows.Thickness(16, 10, 16, 12)
        [Windows.Controls.Grid]::SetRow($footerBorder, 2)
        $rootGrid.Children.Add($footerBorder) | Out-Null

        $btnPanel = New-Object Windows.Controls.StackPanel
        $btnPanel.Orientation = [Windows.Controls.Orientation]::Horizontal
        $btnPanel.HorizontalAlignment = [Windows.HorizontalAlignment]::Right
        $footerBorder.Child = $btnPanel

        $state = [hashtable]::Synchronized(@{ Result = $null })
        $buttonSpecs = switch ($Button) {
            "YesNo"       { @(@{ Text = "Yes"; Value = "Yes"; Primary = $true; Cancel = $false }, @{ Text = "No"; Value = "No"; Primary = $false; Cancel = $true }) }
            "YesNoCancel" { @(@{ Text = "Yes"; Value = "Yes"; Primary = $true; Cancel = $false }, @{ Text = "No"; Value = "No"; Primary = $false; Cancel = $false }, @{ Text = "Cancel"; Value = "Cancel"; Primary = $false; Cancel = $true }) }
            "OKCancel"    { @(@{ Text = "OK"; Value = "OK"; Primary = $true; Cancel = $false }, @{ Text = "Cancel"; Value = "Cancel"; Primary = $false; Cancel = $true }) }
            default       { @(@{ Text = "OK"; Value = "OK"; Primary = $true; Cancel = $true }) }
        }

        $cancelValue = ($buttonSpecs | Where-Object { $_.Cancel } | Select-Object -First 1).Value
        if (-not $cancelValue) { $cancelValue = $buttonSpecs[-1].Value }

        foreach ($spec in $buttonSpecs) {
            $b = New-Object Windows.Controls.Button
            $b.Content = $spec.Text
            $b.MinWidth = 86
            $b.Height = 30
            $b.Padding = New-Object Windows.Thickness(14, 4, 14, 4)
            $b.Margin = New-Object Windows.Thickness(8, 0, 0, 0)
            $b.FontSize = 12
            $b.FontWeight = if ($spec.Primary) { "SemiBold" } else { "Medium" }
            $b.Cursor = [Windows.Input.Cursors]::Hand
            $b.BorderThickness = New-Object Windows.Thickness(1)
            $b.BorderBrush = if ($spec.Primary) { $primaryBgBrush } else { $borderBrush }
            $b.Background = if ($spec.Primary) { $primaryBgBrush } else { $btnBgBrush }
            $b.Foreground = if ($spec.Primary) { $primaryFgBrush } else { $btnFgBrush }
            $b.IsDefault = [bool]$spec.Primary
            $b.IsCancel = [bool]$spec.Cancel
            $b.Tag = $spec.Value
            $b.Add_Click({
                param($sender, $e)
                $null = $e
                $state.Result = [string]$sender.Tag
                $dialog.Close()
            })
            $btnPanel.Children.Add($b) | Out-Null
        }

        $dialog.Add_KeyDown({
            if ($_.Key -eq 'Escape') {
                $state.Result = $cancelValue
                $dialog.Close()
            }
        })

        $null = $dialog.ShowDialog()
        if ([string]::IsNullOrWhiteSpace($state.Result)) {
            $state.Result = $cancelValue
        }
        return [string]$state.Result
    }
}
