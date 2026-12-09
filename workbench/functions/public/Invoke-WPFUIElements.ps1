function Invoke-WPFUIElements {
    <#
    .SYNOPSIS
        Adds UI elements to a specified Grid in the WinX Utility interface based on a JSON configuration.
    .PARAMETER configVariable
        The variable/link containing the JSON configuration.
    .PARAMETER targetGridName
        The name of the grid to which the UI elements should be added.
    .PARAMETER columncount
        The number of columns to be used in the Grid. If not provided, a default value is used based on the panel.
    .NOTES
        Future me/contributor: If possible, please wrap this into a runspace to make it load all panels at the same time.
    #>

    param(
        [Parameter(Mandatory, Position = 0)]
        [PSCustomObject]$configVariable,

        [Parameter(Mandatory, Position = 1)]
        [string]$targetGridName,

        [Parameter(Mandatory, Position = 2)]
        [int]$columncount,

        # Let the interface answer between batches of entries. Only for content nobody is
        # waiting on: a user who just clicked the tab is better served by finishing at once.
        [switch]$Yield
    )

    $window = $sync.form

    $borderstyle = $window.FindResource("BorderStyle")
    $ColorfulToggleSwitchStyle = $window.FindResource("ColorfulToggleSwitchStyle")
    $ToggleButtonStyle = $window.FindResource("ToggleButtonStyle")

    if (!$borderstyle -or !$ColorfulToggleSwitchStyle -or !$ToggleButtonStyle) {
        throw "Failed to retrieve Styles using 'FindResource' from main window element."
    }

    $targetGrid = $window.FindName($targetGridName)

    if (!$targetGrid) {
        throw "Failed to retrieve Target Grid by name, provided name: $targetGrid"
    }

    # Clear existing ColumnDefinitions and Children
    $targetGrid.ColumnDefinitions.Clear() | Out-Null
    $targetGrid.Children.Clear() | Out-Null

    if ($targetGridName -eq 'tweakspanel') {
        $sync.TweaksUiRefs = [hashtable]::Synchronized(@{})
    }

    # Add ColumnDefinitions to the target Grid
    for ($i = 0; $i -lt $columncount; $i++) {
        $colDef = New-Object Windows.Controls.ColumnDefinition
        $colDef.Width = New-Object System.Windows.GridLength([double]1, [System.Windows.GridUnitType]::Star)
        $targetGrid.ColumnDefinitions.Add($colDef) | Out-Null
    }

    $radioButtonGroups = @{}
    $organizedData = @{}

    # Iterate through JSON data and organize by panel and category using generic lists
    foreach ($prop in $configVariable.PSObject.Properties) {
        $entryInfo = $prop.Value

        $entryObject = [PSCustomObject]@{
            Name        = $prop.Name
            Category    = $entryInfo.Category
            Content     = $entryInfo.Content
            Panel       = if ($entryInfo.Panel) { $entryInfo.Panel } else { "0" }
            Link        = $entryInfo.link
            Description = $entryInfo.description
            Type        = $entryInfo.type
            ComboItems  = $entryInfo.ComboItems
            ComboDescriptions = $entryInfo.ComboDescriptions
            Registry    = $entryInfo.registry
            Checked     = $entryInfo.Checked
            ButtonWidth = $entryInfo.ButtonWidth
            GroupName   = $entryInfo.GroupName
        }

        $panel = $entryObject.Panel
        if (-not $organizedData.ContainsKey($panel)) {
            $organizedData[$panel] = @{}
        }

        $cat = $entryObject.Category
        if (-not $organizedData[$panel].ContainsKey($cat)) {
            $organizedData[$panel][$cat] = [System.Collections.Generic.List[object]]::new()
        }

        $organizedData[$panel][$cat].Add($entryObject)
    }

    # Initialize panel count
    $panelcount = 0

    # Iterate through 'organizedData' by panel and build independent per-category studio cards
    $yieldClock = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($panelKey in ($organizedData.Keys | Sort-Object)) {
        $columnStack = New-Object Windows.Controls.StackPanel
        $columnStack.Orientation = "Vertical"
        $columnStack.HorizontalAlignment = "Stretch"
        $columnStack.VerticalAlignment = "Top"
        $columnStack.Margin = if ($panelcount -eq 0) { "0,0,7,0" } else { "7,0,0,0" }
        [System.Windows.Controls.Grid]::SetColumn($columnStack, $panelcount)
        $targetGrid.Children.Add($columnStack) | Out-Null
        $panelcount++

        # Render each category inside its own rounded Studio Card
        foreach ($category in ($organizedData[$panelKey].Keys | Sort-Object)) {
            $entries = $organizedData[$panelKey][$category] | Sort-Object @{Expression = {
                switch ($_.Type) {
                    'Button' { 1 }
                    'Combobox' { 2 }
                    'Note' { 3 }
                    default { 0 }
                }
            }}, Content

            $cardBorder = New-Object Windows.Controls.Border
            $cardBorder.Style = $borderstyle
            $cardBorder.Padding = "0"
            $cardBorder.Margin = "0,0,0,14"
            $cardBorder.UseLayoutRounding = $true
            $cardBorder.SnapsToDevicePixels = $true
            $columnStack.Children.Add($cardBorder) | Out-Null

            $cardRoot = New-Object Windows.Controls.StackPanel
            $cardRoot.Orientation = "Vertical"
            $cardBorder.Child = $cardRoot

            # Card header bar with title + option count badge + hairline divider
            $headerBorder = New-Object Windows.Controls.Border
            $headerBorder.BorderThickness = "0,0,0,1"
            $headerBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, "BorderColor")
            $headerBorder.Padding = "18,13,18,11"
            $cardRoot.Children.Add($headerBorder) | Out-Null

            $headerGrid = New-Object Windows.Controls.Grid
            $colLeft = New-Object Windows.Controls.ColumnDefinition
            $colLeft.Width = New-Object System.Windows.GridLength([double]1, [System.Windows.GridUnitType]::Star)
            $colRight = New-Object Windows.Controls.ColumnDefinition
            $colRight.Width = [System.Windows.GridLength]::Auto
            $headerGrid.ColumnDefinitions.Add($colLeft) | Out-Null
            $headerGrid.ColumnDefinitions.Add($colRight) | Out-Null
            $headerBorder.Child = $headerGrid

            $label = New-Object Windows.Controls.Label
            $categoryCleanName = $category -replace ".*__", ""
            $label.Content = $categoryCleanName
            $label.Focusable = $true
            $label.IsTabStop = $true
            $label.FontWeight = "SemiBold"
            $label.Padding = "0"
            $label.Margin = "0"
            $label.VerticalAlignment = "Center"
            [System.Windows.Controls.Grid]::SetColumn($label, 0)
            [System.Windows.Automation.AutomationProperties]::SetName($label, $categoryCleanName)
            $label.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "HeaderFontSize")
            $label.SetResourceReference([Windows.Controls.Control]::FontFamilyProperty, "HeaderFontFamily")
            $label.UseLayoutRounding = $true
            $headerGrid.Children.Add($label) | Out-Null
            $sync[$category] = $label

            $countBadge = New-Object Windows.Controls.TextBlock
            $entryCount = @($entries).Count
            $countBadge.Text = if ($entryCount -eq 1) { "1 option" } else { "$entryCount options" }
            $countBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
            $countBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
            $countBadge.VerticalAlignment = "Center"
            $countBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")
            [System.Windows.Controls.Grid]::SetColumn($countBadge, 1)
            $headerGrid.Children.Add($countBadge) | Out-Null

            $stackPanelContainer = New-Object Windows.Controls.StackPanel
            $stackPanelContainer.HorizontalAlignment = 'Stretch'
            $stackPanelContainer.Margin = "16,12,16,14"
            $cardRoot.Children.Add($stackPanelContainer) | Out-Null
            foreach ($entryInfo in $entries) {

                # Constructing a panel's worth of controls in one go holds the interface for
                # hundreds of milliseconds. Draining the queue on a deadline rather than every
                # nth entry keeps the wait bounded whatever the entries cost to build.
                if ($Yield -and $yieldClock.ElapsedMilliseconds -ge 25 -and (Test-WinXUIAlive)) {
                    $yieldClock.Restart()
                    $frame = New-Object Windows.Threading.DispatcherFrame
                    $null = $sync.Form.Dispatcher.BeginInvoke(
                        [Windows.Threading.DispatcherPriority]::Background,
                        [Windows.Threading.DispatcherOperationCallback]{
                            param($dispatcherFrame)
                            $dispatcherFrame.Continue = $false
                            return $null
                        },
                        $frame)
                    [Windows.Threading.Dispatcher]::PushFrame($frame)
                }

                # Create the UI elements based on the entry type
                switch ($entryInfo.Type) {
                    "Toggle" {
                        $dockPanel = New-Object Windows.Controls.DockPanel
                        $dockPanel.Margin = "4,3,4,3"
                        [System.Windows.Automation.AutomationProperties]::SetName($dockPanel, $entryInfo.Content)
                        $checkBox = New-Object Windows.Controls.CheckBox
                        $checkBox.Name = $entryInfo.Name
                        $checkBox.HorizontalAlignment = "Right"
                        $checkBox.VerticalAlignment = "Center"
                        $checkBox.UseLayoutRounding = $true
                        [System.Windows.Automation.AutomationProperties]::SetName($checkBox, $entryInfo.Content)
                        [System.Windows.Controls.DockPanel]::SetDock($checkBox, "Right")
                        $dockPanel.Children.Add($checkBox) | Out-Null
                        $checkBox.Style = $ColorfulToggleSwitchStyle

                        $label = New-Object Windows.Controls.Label
                        $label.Content = $entryInfo.Content
                        $label.ToolTip = Get-WinXEntryToolTip -Description $entryInfo.Description -Key $entryInfo.Name
                        $label.HorizontalAlignment = "Left"
                        $label.VerticalAlignment = "Center"
                        $label.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "FontSize")
                        $label.SetResourceReference([Windows.Controls.Control]::ForegroundProperty, "MainForegroundColor")
                        $label.UseLayoutRounding = $true

                        $compatBadge = New-Object Windows.Controls.TextBlock
                        $compatBadge.Margin = "8,0,0,0"
                        $compatBadge.VerticalAlignment = "Center"
                        $compatBadge.FontWeight = "SemiBold"
                        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")

                        $leftTogglePanel = New-Object Windows.Controls.StackPanel
                        $leftTogglePanel.Orientation = "Horizontal"
                        $leftTogglePanel.VerticalAlignment = "Center"
                        $leftTogglePanel.Children.Add($label) | Out-Null
                        $leftTogglePanel.Children.Add($compatBadge) | Out-Null
                        $dockPanel.Children.Add($leftTogglePanel) | Out-Null
                        $stackPanelContainer.Children.Add($dockPanel) | Out-Null

                        $sync[$entryInfo.Name] = $checkBox
                        if ($targetGridName -eq 'tweakspanel' -and $sync.TweaksUiRefs) {
                            $sync.TweaksUiRefs[$entryInfo.Name] = @{
                                Container   = $dockPanel
                                Control     = $checkBox
                                TipTarget   = $label
                                Badge       = $compatBadge
                                Description = $entryInfo.Description
                                IsToggle    = $true
                            }
                        }
                        $sync[$entryInfo.Name].IsChecked = (Get-WinXToggleStatus $entryInfo.Name)

                        $sync[$entryInfo.Name].Add_Checked({
                            [System.Object]$Sender = $args[0]
                            $toggleName = [string]$Sender.name
                            Invoke-WPFSelectedCheckboxesUpdate -type "Add" -checkboxName $toggleName
                            # Skip applying tweaks while an import or programmatic sync is restoring toggle states
                            if (-not $sync.ImportInProgress) {
                                $tweakLabel = Get-WinXTweakDisplayName -Key $toggleName
                                Start-WinXJob -Name "Toggle $toggleName" -Description "Applying $tweakLabel" -QueueIfBusy -Parameters @{
                                    TweakName = $toggleName
                                    Undo      = $false
                                } -ScriptBlock {
                                    param($TweakName, $Undo)
                                    Step-WinXJob -Status "Applying $TweakName..." -Percent 30
                                    Invoke-WinXTweaks $TweakName -undo $Undo
                                    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
                                        Clear-WinXStateCache -Scopes @('LegacyTweaks')
                                    }
                                    $actualState = $false
                                    try { $actualState = Get-WinXToggleStatus $TweakName -BypassCache } catch { $actualState = $false }
                                    $restorePayload = $null
                                    if ($sync.Restore -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
                                        $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
                                        $lscUser  = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
                                        $tcpUser  = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }
                                        try { $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:$hagsUser -LargeSystemCacheUserApplied:$lscUser -TcpTuningUserApplied:$tcpUser -ForceRefresh } catch { $restorePayload = $null }
                                    }
                                    Invoke-WPFUIThread -Parameters @{ TweakName = $TweakName; Expected = (-not $Undo); Actual = $actualState; RestorePayload = $restorePayload } -ScriptBlock {
                                        param($TweakName, $Expected, $Actual, $RestorePayload)
                                        if ($sync[$TweakName] -and $sync[$TweakName].IsChecked -ne $Actual) {
                                            $prevImport = $sync.ImportInProgress
                                            $sync.ImportInProgress = $true
                                            try {
                                                $sync[$TweakName].IsChecked = $Actual
                                            } finally {
                                                $sync.ImportInProgress = $prevImport
                                            }
                                        }
                                        if ($RestorePayload -and $sync.Restore -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                                            Apply-RestoreScanToUi -Payload $RestorePayload
                                        }
                                    }
                                }
                            }
                        })

                        $sync[$entryInfo.Name].Add_Unchecked({
                            [System.Object]$Sender = $args[0]
                            $toggleName = [string]$Sender.name
                            Invoke-WPFSelectedCheckboxesUpdate -type "Remove" -checkboxName $toggleName
                            # Skip undoing tweaks while an import or programmatic sync is restoring toggle states
                            if (-not $sync.ImportInProgress) {
                                $tweakLabel = Get-WinXTweakDisplayName -Key $toggleName
                                Start-WinXJob -Name "Undo $toggleName" -Description "Reverting $tweakLabel" -QueueIfBusy -Parameters @{
                                    TweakName = $toggleName
                                    Undo      = $true
                                } -ScriptBlock {
                                    param($TweakName, $Undo)
                                    Step-WinXJob -Status "Reverting $TweakName..." -Percent 30
                                    Invoke-WinXTweaks $TweakName -undo $Undo
                                    if (Get-Command Clear-WinXStateCache -ErrorAction SilentlyContinue) {
                                        Clear-WinXStateCache -Scopes @('LegacyTweaks')
                                    }
                                    $actualState = $false
                                    try { $actualState = Get-WinXToggleStatus $TweakName -BypassCache } catch { $actualState = $false }
                                    $restorePayload = $null
                                    if ($sync.Restore -and (Get-Command Get-WinXRestoreScanPayload -ErrorAction SilentlyContinue)) {
                                        $hagsUser = if ($sync.ProTweak) { [bool]$sync.ProTweak.HagsUserApplied } else { $false }
                                        $lscUser  = if ($sync.ProTweak) { [bool]$sync.ProTweak.LargeSystemCacheUserApplied } else { $false }
                                        $tcpUser  = if ($sync.Enthusiast) { [bool]$sync.Enthusiast.TcpTuningUserApplied } else { $false }
                                        try { $restorePayload = Get-WinXRestoreScanPayload -IncludePartial:$true -HagsUserApplied:$hagsUser -LargeSystemCacheUserApplied:$lscUser -TcpTuningUserApplied:$tcpUser -ForceRefresh } catch { $restorePayload = $null }
                                    }
                                    Invoke-WPFUIThread -Parameters @{ TweakName = $TweakName; Expected = (-not $Undo); Actual = $actualState; RestorePayload = $restorePayload } -ScriptBlock {
                                        param($TweakName, $Expected, $Actual, $RestorePayload)
                                        if ($sync[$TweakName] -and $sync[$TweakName].IsChecked -ne $Actual) {
                                            $prevImport = $sync.ImportInProgress
                                            $sync.ImportInProgress = $true
                                            try {
                                                $sync[$TweakName].IsChecked = $Actual
                                            } finally {
                                                $sync.ImportInProgress = $prevImport
                                            }
                                        }
                                        if ($RestorePayload -and $sync.Restore -and (Get-Command Apply-RestoreScanToUi -ErrorAction SilentlyContinue)) {
                                            Apply-RestoreScanToUi -Payload $RestorePayload
                                        }
                                    }
                                }
                            }
                        })
                    }

                    "ToggleButton" {
                        $toggleButton = New-Object Windows.Controls.Primitives.ToggleButton
                        $toggleButton.Name = $entryInfo.Name
                        $toggleButton.Content = $entryInfo.Content[1]
                        $toggleButton.ToolTip = Get-WinXEntryToolTip -Description $entryInfo.Description -Key $entryInfo.Name
                        $toggleButton.HorizontalAlignment = "Left"
                        $toggleButton.Style = $ToggleButtonStyle
                        [System.Windows.Automation.AutomationProperties]::SetName($toggleButton, $entryInfo.Content[0])

                        $contentOn = if ($entryInfo.Content.Count -ge 1) { $entryInfo.Content[0] } else { "" }
                        $contentOff = if ($entryInfo.Content.Count -ge 2) { $entryInfo.Content[1] } else { $contentOn }
                        $toggleButton.Tag = @{
                            contentOn = $contentOn
                            contentOff = $contentOff
                        }

                        $tbRow = New-Object Windows.Controls.StackPanel
                        $tbRow.Orientation = "Horizontal"
                        $tbRow.VerticalAlignment = "Center"
                        $tbRow.Children.Add($toggleButton) | Out-Null

                        $compatBadge = New-Object Windows.Controls.TextBlock
                        $compatBadge.Margin = "8,0,0,0"
                        $compatBadge.VerticalAlignment = "Center"
                        $compatBadge.FontWeight = "SemiBold"
                        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")
                        $tbRow.Children.Add($compatBadge) | Out-Null

                        $stackPanelContainer.Children.Add($tbRow) | Out-Null

                        $sync[$entryInfo.Name] = $toggleButton
                        if ($targetGridName -eq 'tweakspanel' -and $sync.TweaksUiRefs) {
                            $sync.TweaksUiRefs[$entryInfo.Name] = @{
                                Container   = $tbRow
                                Control     = $toggleButton
                                TipTarget   = $toggleButton
                                Badge       = $compatBadge
                                Description = $entryInfo.Description
                                IsToggle    = $false
                            }
                        }

                        $sync[$entryInfo.Name].Add_Checked({
                            $this.Content = $this.Tag.contentOn
                        })

                        $sync[$entryInfo.Name].Add_Unchecked({
                            $this.Content = $this.Tag.contentOff
                        })

                        if ($null -eq $sync.Buttons) {
                            $sync.Buttons = [System.Collections.Generic.List[PSObject]]::new()
                        }

                        if ($sync.Buttons -notcontains $toggleButton.Name) {
                            $toggleButton.Add_Click({
                                [System.Object]$Sender = $args[0]
                                Invoke-WPFButton $Sender.name
                            })
                            $sync.Buttons.Add($toggleButton.Name) | Out-Null
                        }
                    }

                    "Combobox" {
                        $horizontalStackPanel = New-Object Windows.Controls.StackPanel
                        $horizontalStackPanel.Orientation = "Horizontal"
                        $horizontalStackPanel.Margin = "0,5,0,0"
                        [System.Windows.Automation.AutomationProperties]::SetName($horizontalStackPanel, $entryInfo.Content)

                        $label = New-Object Windows.Controls.Label
                        $label.Content = $entryInfo.Content
                        $label.HorizontalAlignment = "Left"
                        $label.ToolTip = $entryInfo.Description
                        $label.VerticalAlignment = "Center"
                        $label.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "ButtonFontSize")
                        $label.UseLayoutRounding = $true
                        $horizontalStackPanel.Children.Add($label) | Out-Null

                        $comboBox = New-Object Windows.Controls.ComboBox
                        $comboBox.Name = $entryInfo.Name
                        $comboBox.SetResourceReference([Windows.Controls.Control]::HeightProperty, "ButtonHeight")
                        $comboBox.SetResourceReference([Windows.Controls.Control]::WidthProperty, "ButtonWidth")
                        $comboBox.HorizontalAlignment = "Left"
                        $comboBox.VerticalAlignment = "Center"
                        $comboBox.SetResourceReference([Windows.Controls.Control]::MarginProperty, "ButtonMargin")
                        $comboBox.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "ButtonFontSize")
                        $comboBox.UseLayoutRounding = $true
                        $comboBox.Tag = [pscustomobject]@{
                            Registry = $entryInfo.Registry
                            State = $null
                        }
                        [System.Windows.Automation.AutomationProperties]::SetName($comboBox, $entryInfo.Content)

                        $comboItems = if ($entryInfo.ComboItems -is [string]) {
                            if ($entryInfo.ComboItems.Contains("|")) {
                                $entryInfo.ComboItems -split "\|"
                            } else {
                                $entryInfo.ComboItems -split " "
                            }
                        } else {
                            @($entryInfo.ComboItems)
                        }

                        foreach ($comboitem in $comboItems) {
                            $comboBoxItem = New-Object Windows.Controls.ComboBoxItem
                            $comboBoxItem.Content = $comboitem
                            if ($entryInfo.ComboDescriptions) {
                                $comboDescription = $entryInfo.ComboDescriptions.PSObject.Properties[$comboitem].Value
                                if ($comboDescription) {
                                    $comboBoxItem.ToolTip = $comboDescription
                                }
                            }
                            $comboBoxItem.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "ButtonFontSize")
                            $comboBoxItem.UseLayoutRounding = $true
                            $comboBox.Items.Add($comboBoxItem) | Out-Null
                        }

                        $compatBadge = New-Object Windows.Controls.TextBlock
                        $compatBadge.Margin = "8,0,0,0"
                        $compatBadge.VerticalAlignment = "Center"
                        $compatBadge.FontWeight = "SemiBold"
                        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")

                        $horizontalStackPanel.Children.Add($comboBox) | Out-Null
                        $horizontalStackPanel.Children.Add($compatBadge) | Out-Null
                        $stackPanelContainer.Children.Add($horizontalStackPanel) | Out-Null

                        if ($targetGridName -eq 'tweakspanel' -and $sync.TweaksUiRefs) {
                            $sync.TweaksUiRefs[$entryInfo.Name] = @{
                                Container   = $horizontalStackPanel
                                Control     = $comboBox
                                TipTarget   = $label
                                Badge       = $compatBadge
                                Description = $entryInfo.Description
                                IsToggle    = $false
                            }
                        }

                        if ($entryInfo.Registry -and @($entryInfo.Registry)[0].Values) {
                            try {
                                $comboBox.Tag.State = Get-WinXRegistryComboState -Registry $entryInfo.Registry
                                $comboBox.SelectedIndex = @($comboBox.Items.Content).IndexOf([string]$comboBox.Tag.State)
                            } catch {
                                $unknownStateItem = New-Object Windows.Controls.ComboBoxItem
                                $unknownStateItem.Content = "Custom / Unknown - select a state"
                                $unknownStateItem.IsEnabled = $false
                                $unknownStateItem.ToolTip = "$($_.Exception.Message) Select one of the supported states to replace these values."
                                $comboBox.Items.Add($unknownStateItem) | Out-Null
                                $comboBox.SelectedItem = $unknownStateItem
                                $comboBox.ToolTip = $unknownStateItem.ToolTip
                            }
                        } else {
                            $comboBox.SelectedIndex = 0
                        }

                        # Set initial text
                        if ($comboBox.Items.Count -gt 0 -and $null -ne $comboBox.SelectedItem) {
                            $comboBox.Text = $comboBox.SelectedItem.Content
                        }

                        $sync[$entryInfo.Name] = $comboBox

                        # Add SelectionChanged event handler to update the text property off the UI thread
                        $comboBox.Add_SelectionChanged({
                            if ($sync.ImportInProgress) { return }
                            $selectedItem = $this.SelectedItem
                            if ($selectedItem) {
                                $this.Text = $selectedItem.Content
                                if ([string]$this.Name -eq "WPFchangedns" -and (Get-Command Update-WinXSelectionSummary -ErrorAction SilentlyContinue)) {
                                    Update-WinXSelectionSummary
                                }
                                $registry = $this.Tag.Registry
                                if ($registry -and $selectedItem.IsEnabled -and $selectedItem.Content -ne $this.Tag.State) {
                                    $comboName = [string]$this.Name
                                    $targetState = [string]$selectedItem.Content
                                    $previousState = if ($this.Tag.State) { [string]$this.Tag.State } else { "Custom / Unknown - select a state" }
                                    Start-WinXJob -Name "Preference $comboName" -Description "Applying $comboName ($targetState)" -QueueIfBusy -Parameters @{
                                        ComboName     = $comboName
                                        Registry      = $registry
                                        TargetState   = $targetState
                                        PreviousState = $previousState
                                    } -ScriptBlock {
                                        param($ComboName, $Registry, $TargetState, $PreviousState)
                                        Step-WinXJob -Status "Applying $ComboName ($TargetState)..." -Percent 35
                                        try {
                                            Set-WinXRegistryComboState -Registry $Registry -State $TargetState
                                            Invoke-WPFUIThread -Parameters @{ ComboName = $ComboName; NewState = $TargetState } -ScriptBlock {
                                                param($ComboName, $NewState)
                                                $cb = $sync[$ComboName]
                                                if ($cb) {
                                                    $cb.Tag.State = $NewState
                                                    $cb.ToolTip = $null
                                                    $unknownStateItem = @($cb.Items) | Where-Object Content -EQ "Custom / Unknown - select a state" | Select-Object -First 1
                                                    if ($unknownStateItem) {
                                                        $cb.Items.Remove($unknownStateItem)
                                                    }
                                                }
                                            }
                                        } catch {
                                            $applyError = $_.Exception.Message
                                            if ([string]::IsNullOrWhiteSpace($applyError)) {
                                                $applyError = "Unable to apply registry state '$TargetState'."
                                            }
                                            Write-WinXLog -Level "ERROR" -Component "Tweaks" -Message "$ComboName failed: $applyError"
                                            Invoke-WPFUIThread -Parameters @{ ComboName = $ComboName; PreviousState = $PreviousState; ApplyError = $applyError } -ScriptBlock {
                                                param($ComboName, $PreviousState, $ApplyError)
                                                $cb = $sync[$ComboName]
                                                if ($cb) {
                                                    $prevImport = $sync.ImportInProgress
                                                    $sync.ImportInProgress = $true
                                                    try {
                                                        $cb.SelectedItem = @($cb.Items) | Where-Object Content -EQ $PreviousState | Select-Object -First 1
                                                        if ($cb.SelectedItem) {
                                                            $cb.Text = $cb.SelectedItem.Content
                                                        }
                                                    } finally {
                                                        $sync.ImportInProgress = $prevImport
                                                    }
                                                }
                                                Show-WinXMessage -Message $ApplyError -Title "WinX Utility" -Button "OK" -Icon "Warning" | Out-Null
                                            }
                                        }
                                    }
                                }
                            }
                        })
                    }

                    "Button" {
                        $button = New-Object Windows.Controls.Button
                        $button.Name = $entryInfo.Name
                        $button.Content = $entryInfo.Content
                        $button.HorizontalAlignment = "Left"
                        $button.SetResourceReference([Windows.Controls.Control]::MarginProperty, "ButtonMargin")
                        $button.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "ButtonFontSize")
                        $button.ToolTip = $entryInfo.Description
                        if ($entryInfo.ButtonWidth) {
                            $baseWidth = [int]$entryInfo.ButtonWidth
                            $button.Width = [math]::Max($baseWidth, 350)
                        }
                        [System.Windows.Automation.AutomationProperties]::SetName($button, $entryInfo.Content)
                        $btnRow = New-Object Windows.Controls.StackPanel
                        $btnRow.Orientation = "Horizontal"
                        $btnRow.VerticalAlignment = "Center"
                        $btnRow.Children.Add($button) | Out-Null

                        $compatBadge = New-Object Windows.Controls.TextBlock
                        $compatBadge.Margin = "8,0,0,0"
                        $compatBadge.VerticalAlignment = "Center"
                        $compatBadge.FontWeight = "SemiBold"
                        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")
                        $btnRow.Children.Add($compatBadge) | Out-Null

                        $stackPanelContainer.Children.Add($btnRow) | Out-Null

                        $sync[$entryInfo.Name] = $button
                        if ($targetGridName -eq 'tweakspanel' -and $sync.TweaksUiRefs) {
                            $sync.TweaksUiRefs[$entryInfo.Name] = @{
                                Container   = $btnRow
                                Control     = $button
                                TipTarget   = $button
                                Badge       = $compatBadge
                                Description = $entryInfo.Description
                                IsToggle    = $false
                            }
                        }

                        if ($null -eq $sync.Buttons) {
                            $sync.Buttons = [System.Collections.Generic.List[PSObject]]::new()
                        }

                        if ($sync.Buttons -notcontains $button.Name) {
                            $button.Add_Click({
                                [System.Object]$Sender = $args[0]
                                Invoke-WPFButton $Sender.name
                            })
                            $sync.Buttons.Add($button.Name) | Out-Null
                        }
                    }

                    "RadioButton" {
                        # Check if a container for this GroupName already exists
                        if (-not $radioButtonGroups.ContainsKey($entryInfo.GroupName)) {
                            # Create a StackPanel for this group
                            $groupStackPanel = New-Object Windows.Controls.StackPanel
                            $groupStackPanel.Orientation = "Vertical"
                            [System.Windows.Automation.AutomationProperties]::SetName($groupStackPanel, $entryInfo.GroupName)
                            $radioButtonGroups[$entryInfo.GroupName] = $groupStackPanel

                            # Add the group container to the ItemsControl
                            $stackPanelContainer.Children.Add($groupStackPanel) | Out-Null
                        }
                        else {
                            # Retrieve the existing group container
                            $groupStackPanel = $radioButtonGroups[$entryInfo.GroupName]
                        }

                        # Create the RadioButton
                        $radioButton = New-Object Windows.Controls.RadioButton
                        $radioButton.Name = $entryInfo.Name
                        $radioButton.GroupName = $entryInfo.GroupName
                        $radioButton.Content = $entryInfo.Content
                        $radioButton.HorizontalAlignment = "Left"
                        $radioButton.SetResourceReference([Windows.Controls.Control]::MarginProperty, "CheckBoxMargin")
                        $radioButton.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "ButtonFontSize")
                        $radioButton.ToolTip = $entryInfo.Description
                        $radioButton.UseLayoutRounding = $true
                        [System.Windows.Automation.AutomationProperties]::SetName($radioButton, $entryInfo.Content)

                        if ($entryInfo.Checked -eq $true) {
                            $radioButton.IsChecked = $true
                        }

                        # Add the RadioButton to the group container
                        $groupStackPanel.Children.Add($radioButton) | Out-Null
                        $sync[$entryInfo.Name] = $radioButton
                    }

                    default {
                        $horizontalStackPanel = New-Object Windows.Controls.StackPanel
                        $horizontalStackPanel.Orientation = "Horizontal"
                        [System.Windows.Automation.AutomationProperties]::SetName($horizontalStackPanel, $entryInfo.Content)

                        $checkBox = New-Object Windows.Controls.CheckBox
                        $checkBox.Name = $entryInfo.Name
                        $checkBox.Content = $entryInfo.Content
                        $checkBox.SetResourceReference([Windows.Controls.Control]::FontSizeProperty, "FontSize")
                        $checkBox.ToolTip = Get-WinXEntryToolTip -Description $entryInfo.Description -Key $entryInfo.Name
                        $checkBox.SetResourceReference([Windows.Controls.Control]::MarginProperty, "CheckBoxMargin")
                        $checkBox.UseLayoutRounding = $true
                        [System.Windows.Automation.AutomationProperties]::SetName($checkBox, $entryInfo.Content)
                        if ($entryInfo.Checked -eq $true) {
                            $checkBox.IsChecked = $entryInfo.Checked
                        }
                        $compatBadge = New-Object Windows.Controls.TextBlock
                        $compatBadge.Margin = "8,0,0,0"
                        $compatBadge.VerticalAlignment = "Center"
                        $compatBadge.FontWeight = "SemiBold"
                        $compatBadge.Visibility = [System.Windows.Visibility]::Collapsed
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "SmallTextFontSize")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::FontFamilyProperty, "FontFamily")
                        $compatBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "LinkForegroundColor")

                        $horizontalStackPanel.Children.Add($checkBox) | Out-Null
                        $horizontalStackPanel.Children.Add($compatBadge) | Out-Null

                        $stackPanelContainer.Children.Add($horizontalStackPanel) | Out-Null
                        $sync[$entryInfo.Name] = $checkBox
                        if ($targetGridName -eq 'tweakspanel' -and $sync.TweaksUiRefs) {
                            $sync.TweaksUiRefs[$entryInfo.Name] = @{
                                Container   = $horizontalStackPanel
                                Control     = $checkBox
                                TipTarget   = $checkBox
                                Badge       = $compatBadge
                                Description = $entryInfo.Description
                                IsToggle    = $false
                            }
                        }

                        $sync[$entryInfo.Name].Add_Checked({
                            [System.Object]$Sender = $args[0]
                            Invoke-WPFSelectedCheckboxesUpdate -type "Add" -checkboxName $Sender.name
                        })

                        $sync[$entryInfo.Name].Add_Unchecked({
                            [System.Object]$Sender = $args[0]
                            Invoke-WPFSelectedCheckboxesUpdate -type "Remove" -checkboxName $Sender.name
                        })
                    }
                }
            }
        }
    }

    if ($targetGridName -eq 'tweakspanel' -and (Get-Command Apply-WinXTweaksCompatibilityToUi -ErrorAction SilentlyContinue)) {
        Apply-WinXTweaksCompatibilityToUi
    }
}

function Apply-WinXTweaksCompatibilityToUi {
    param([switch]$ForceRefresh)
    if ($null -eq $sync -or -not $sync.TweaksUiRefs -or $sync.TweaksUiRefs.Count -eq 0) {
        return
    }
    if (-not (Get-Command Get-WinXAllTweaksCompatibilityMap -ErrorAction SilentlyContinue)) {
        return
    }

    $compatMap = Get-WinXAllTweaksCompatibilityMap -ForceRefresh:$ForceRefresh
    $prevImport = $sync.ImportInProgress
    $sync.ImportInProgress = $true
    try {
        foreach ($key in @($sync.TweaksUiRefs.Keys)) {
            $ref = $sync.TweaksUiRefs[$key]
            if ($null -eq $ref) { continue }
            $compat = if ($compatMap -and $compatMap.ContainsKey($key)) { $compatMap[$key] } else { $null }
            $isSupported = ($null -eq $compat) -or [bool]$compat.Supported

            if ($null -ne $ref.TipTarget) {
                $ref.TipTarget.ToolTip = Get-WinXEntryToolTip -Description $ref.Description -Key $key
            }

            $isToggleActive = ($ref.IsToggle -and ($ref.Control -is [System.Windows.Controls.CheckBox]) -and [bool]$ref.Control.IsChecked)
            if (-not $isSupported -and -not $isToggleActive) {
                if ($null -ne $ref.Container) { $ref.Container.Opacity = 0.48 }
                if ($null -ne $ref.Control) {
                    if (-not $ref.IsToggle -and ($ref.Control -is [System.Windows.Controls.CheckBox]) -and [bool]$ref.Control.IsChecked) {
                        $ref.Control.IsChecked = $false
                    }
                    $ref.Control.IsEnabled = $false
                }
                if ($sync.selectedTweaks -and $sync.selectedTweaks.Contains($key)) {
                    $null = $sync.selectedTweaks.Remove($key)
                }
                if ($null -ne $ref.Badge) {
                    $badgeLabel = if ($compat -and -not [string]::IsNullOrWhiteSpace([string]$compat.Label)) { [string]$compat.Label } else { '[UNSUPPORTED]' }
                    $ref.Badge.Text = $badgeLabel
                    $ref.Badge.Visibility = [System.Windows.Visibility]::Visible
                }
            } else {
                if ($null -ne $ref.Container) { $ref.Container.Opacity = 1.0 }
                if ($null -ne $ref.Control) { $ref.Control.IsEnabled = $true }
                if ($null -ne $ref.Badge) {
                    $ref.Badge.Text = ''
                    $ref.Badge.Visibility = [System.Windows.Visibility]::Collapsed
                }
            }
        }
        if (Get-Command Update-WinXSelectionSummary -ErrorAction SilentlyContinue) {
            Update-WinXSelectionSummary
        }
    } finally {
        $sync.ImportInProgress = $prevImport
    }
}
