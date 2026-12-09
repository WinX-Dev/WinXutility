function Start-WinXNextQueuedJob {
    <#
        .SYNOPSIS
            Starts the oldest queued job if the slot is free

        .DESCRIPTION
            Runs on the interface thread, posted by Clear-WinXActiveJob when a job finishes
            whether it succeeded or not. Until the job it starts claims the slot, $sync.JobHandoff
            keeps new actions queueing behind it, and every way out of here clears the flag.
    #>
    if ($sync.ShuttingDown -or $sync.FinishInConsole) {
        Reset-WinXJobHandoff
        return
    }

    $next = $null
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        if ($sync.JobClosePromptOpen) { return }
        if (-not $sync.ActiveJob -and $sync.JobQueue.Count -gt 0) {
            $next = $sync.JobQueue[0]
            $sync.JobQueue.RemoveAt(0)
        } else {
            $sync.JobHandoff = $false
        }
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    if ($null -eq $next) {
        Update-WinXJobQueueUI
        $isIdle = $false
        [System.Threading.Monitor]::Enter($sync.SyncRoot)
        try {
            $isIdle = (-not $sync.ActiveJob -and -not $sync.JobHandoff -and $sync.JobQueue.Count -eq 0)
        } finally {
            [System.Threading.Monitor]::Exit($sync.SyncRoot)
        }
        if ($isIdle) {
            Step-WinXJob -Hide
        }
        return
    }

    Write-WinXLog -Component $next.Name -Message "Starting queued $($next.Name) job."
    # FromQueue clears the handoff in the same lock that claims the slot, or when it refuses
    Start-WinXJob -Name $next.Name -Description $next.Description -ScriptBlock ([scriptblock]::Create($next.ScriptBlock)) -Parameters $next.Parameters -FromQueue
}

function Reset-WinXJobHandoff {
    <#
        .SYNOPSIS
            Lets new actions claim the slot again after a handoff that will not complete
    #>
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $sync.JobHandoff = $false
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }
}

function Get-WinXQueuedJobIndex {
    <#
        .SYNOPSIS
            Finds a queued job by Id, or -1. The caller holds the SyncRoot lock.
    #>
    param([string]$Id)

    for ($index = 0; $index -lt $sync.JobQueue.Count; $index++) {
        if ($sync.JobQueue[$index].Id -eq $Id) {
            return $index
        }
    }
    return -1
}

function Move-WinXQueuedJob {
    <#
        .SYNOPSIS
            Moves a queued job one place earlier or later, doing nothing at either end

        .PARAMETER Id
            The Id of the queued job.

        .PARAMETER Direction
            Up runs it sooner, Down later.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Id,

        [Parameter(Mandatory)]
        [ValidateSet("Up", "Down")]
        [string]$Direction
    )

    $moved = $null
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $index = Get-WinXQueuedJobIndex -Id $Id
        $target = if ($Direction -eq "Up") { $index - 1 } else { $index + 1 }
        if ($index -ge 0 -and $target -ge 0 -and $target -lt $sync.JobQueue.Count) {
            $moved = $sync.JobQueue[$index]
            $sync.JobQueue.RemoveAt($index)
            $sync.JobQueue.Insert($target, $moved)
        }
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    if ($moved) {
        Write-WinXLog -Component $moved.Name -Message "Moved queued $($moved.Name) job $($Direction.ToLower())."
        Update-WinXJobQueueUI
    }
}

function Get-WinXJobAreaFromName {
    param([string]$Name)

    if ([string]::IsNullOrWhiteSpace($Name)) { return $null }
    switch -Wildcard ($Name) {
        "Tweaks"                  { return "Tweaks" }
        "Undo tweaks"             { return "Tweaks" }
        "Detect installed tweaks" { return "Tweaks" }
        "Toggles"                 { return "Tweaks" }
        "Toggle *"                { return "Tweaks" }
        "Preference *"            { return "Tweaks" }
        "Undo *"                  { return "Tweaks" }
        "*Ultimate Performance*"  { return "Tweaks" }
        "ProTweaks*"              { return "ProTweaks" }
        "Enthusiast*"             { return "Enthusiast" }
        "Cleaner*"                { return "Cleaner" }
        "RestoreScan"             { return "Restore" }
        "RestoreSelected"         { return "Restore" }
        "RestoreTransaction"      { return "Restore" }
        "CreateRestorePoint"      { return "Restore" }
        "ImportRegSnapshot"       { return "Restore" }
        "ExportRegSnapshot"       { return "Restore" }
        default                   { return $null }
    }
}

function Reset-WinXCancelledJobUiState {
    param([string]$JobName)

    $area = Get-WinXJobAreaFromName -Name $JobName
    if (-not $area) { return }

    $stillBusyForArea = $false
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        if ((Get-WinXJobAreaFromName -Name $sync.ActiveJob) -eq $area) {
            $stillBusyForArea = $true
        } else {
            foreach ($queued in $sync.JobQueue) {
                if ((Get-WinXJobAreaFromName -Name $queued.Name) -eq $area) {
                    $stillBusyForArea = $true
                    break
                }
            }
        }
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }
    if ($stillBusyForArea) { return }

    switch ($area) {
        "ProTweaks" {
            if ($sync.ProTweak -and (Get-Command Set-ProTweakUiBusyState -ErrorAction SilentlyContinue)) {
                Set-ProTweakUiBusyState -IsBusy $false -StatusText "Queued operation cancelled."
            }
        }
        "Enthusiast" {
            if ($sync.Enthusiast -and (Get-Command Set-EnthusiastUiBusyState -ErrorAction SilentlyContinue)) {
                Set-EnthusiastUiBusyState -IsBusy $false -StatusText "Queued operation cancelled."
            }
        }
        "Cleaner" {
            if ($sync.Cleaner) {
                if ($sync.Cleaner.IsExecuting -and (Get-Command Set-CleanerUiBusyState -ErrorAction SilentlyContinue)) {
                    Set-CleanerUiBusyState -Busy $false
                }
                if ($null -ne $sync.CleanBtnRescan) { $sync.CleanBtnRescan.IsEnabled = $true }
                if ($null -ne $sync.CleanBtnSelectAll) { $sync.CleanBtnSelectAll.IsEnabled = $true }
                if ($null -ne $sync.CleanBtnDeselectAll) { $sync.CleanBtnDeselectAll.IsEnabled = $true }
                if ($null -ne $sync.CleanBtnRun) {
                    $checkedCount = @($sync.Cleaner.ModuleCheckboxes | Where-Object { $_.CheckBox.IsChecked -eq $true }).Count
                    $sync.CleanBtnRun.IsEnabled = ($checkedCount -gt 0)
                }
            }
        }
        "Restore" {
            if ($sync.Restore -and (Get-Command Set-RestoreUiBusyState -ErrorAction SilentlyContinue)) {
                Set-RestoreUiBusyState $false
            }
        }
    }
}

function Remove-WinXQueuedJob {
    <#
        .SYNOPSIS
            Cancels a queued job before it starts

        .PARAMETER Id
            The Id of the queued job. A job that has already started is not in the queue.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Id
    )

    $removed = $null
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $index = Get-WinXQueuedJobIndex -Id $Id
        if ($index -ge 0) {
            $removed = $sync.JobQueue[$index]
            $sync.JobQueue.RemoveAt($index)
        }
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    if ($removed) {
        Write-WinXLog -Component $removed.Name -Message "Cancelled queued $($removed.Name) job."
        Reset-WinXCancelledJobUiState -JobName $removed.Name
        Update-WinXJobQueueUI
        $isIdleAfterCancel = $false
        [System.Threading.Monitor]::Enter($sync.SyncRoot)
        try {
            $isIdleAfterCancel = (-not $sync.ActiveJob -and -not $sync.JobHandoff -and $sync.JobQueue.Count -eq 0)
        } finally {
            [System.Threading.Monitor]::Exit($sync.SyncRoot)
        }
        if ($isIdleAfterCancel) {
            Step-WinXJob -Hide
        }
    }
}

function Clear-WinXJobQueue {
    <#
        .SYNOPSIS
            Drops every queued job and returns how many were dropped

        .DESCRIPTION
            For the window closing: nothing queued may start once it is gone.
    #>
    $dropped = 0
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $dropped = $sync.JobQueue.Count
        $sync.JobQueue.Clear()
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    if ($dropped -gt 0) {
        Write-WinXLog -Component "UI" -Message "Discarded $dropped queued job(s) because the window is closing."
    }
    return $dropped
}

function Update-WinXJobQueueUI {
    <#
        .SYNOPSIS
            Shows the queue button while anything runs or waits, and rebuilds the open dropdown

        .DESCRIPTION
            Interface thread only. Other threads post it through Invoke-WPFUIThread.
    #>
    if ($null -eq $sync.JobQueueButton) {
        return
    }

    # A copy, so the rows are built without holding the lock the workers need
    [System.Threading.Monitor]::Enter($sync.SyncRoot)
    try {
        $queued = $sync.JobQueue.ToArray()
        $running = $sync.ActiveJob
    } finally {
        [System.Threading.Monitor]::Exit($sync.SyncRoot)
    }

    $busy = $running -or $queued.Count -gt 0
    $sync.JobQueueButton.Visibility = if ($busy) { "Visible" } else { "Collapsed" }
    $sync.JobQueueCount.Text = if ($queued.Count -gt 0) { [string]$queued.Count } else { "" }

    if (-not $busy) {
        $sync.JobQueuePopup.IsOpen = $false
    }
    if (-not $sync.JobQueuePopup.IsOpen) {
        return
    }

    $sync.JobQueueRunning.Text = if ($running) { "Running: $running" } else { "Nothing running" }
    $sync.JobQueueItems.Children.Clear()

    for ($index = 0; $index -lt $queued.Count; $index++) {
        $row = New-Object Windows.Controls.Grid
        $row.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{Width = "*"}))
        for ($column = 0; $column -lt 3; $column++) {
            $row.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{Width = "30"}))
        }

        # Trimmed with a tooltip because the dropdown has a fixed width
        $label = New-Object Windows.Controls.TextBlock
        $label.Text = $queued[$index].Name
        $label.ToolTip = $queued[$index].Name
        $label.TextTrimming = "CharacterEllipsis"
        $label.VerticalAlignment = "Center"
        $label.Margin = "5,0,5,0"
        $label.SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, "ButtonFontSize")
        $label.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "MainForegroundColor")
        $row.Children.Add($label) | Out-Null

        $column = 1
        foreach ($action in @(
            @{ Glyph = 0xE70E; Tip = "Run sooner"; Enabled = $index -gt 0; Click = { Move-WinXQueuedJob -Id $this.Tag -Direction Up } },
            @{ Glyph = 0xE70D; Tip = "Run later"; Enabled = $index -lt ($queued.Count - 1); Click = { Move-WinXQueuedJob -Id $this.Tag -Direction Down } },
            @{ Glyph = 0xE711; Tip = "Cancel"; Enabled = $true; Click = { Remove-WinXQueuedJob -Id $this.Tag } }
        )) {
            $button = New-Object Windows.Controls.Button
            $button.FontFamily = "Segoe MDL2 Assets"
            $button.Content = [string][char]$action.Glyph
            $button.ToolTip = $action.Tip
            [Windows.Automation.AutomationProperties]::SetName($button, "$($action.Tip): $($queued[$index].Name)")
            $button.Tag = $queued[$index].Id
            $button.IsEnabled = $action.Enabled
            $button.Opacity = if ($action.Enabled) { 1 } else { 0.3 }
            $button.SetResourceReference([Windows.Controls.Control]::ForegroundProperty, "MainForegroundColor")
            $button.SetResourceReference([Windows.Controls.Control]::StyleProperty, "HoverButtonStyle")
            $button.Add_Click($action.Click)
            [System.Windows.Controls.Grid]::SetColumn($button, $column++)
            $row.Children.Add($button) | Out-Null
        }

        $sync.JobQueueItems.Children.Add($row) | Out-Null
    }
}
