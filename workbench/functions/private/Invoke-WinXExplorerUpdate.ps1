function Invoke-WinXExplorerUpdate {
    <#
        .SYNOPSIS
            Refreshes or restarts Windows Explorer after shell or theme tweaks

        .PARAMETER Action
            Pass "restart" to restart explorer.exe. Omit (or pass "refresh") to broadcast
            WM_SETTINGCHANGE so Explorer picks up theme/environment updates without closing windows.
    #>
    param (
        [ValidateSet("", "refresh", "restart")]
        [string]$Action = "refresh"
    )

    if ((Get-Command Test-WinXSimulationMode -ErrorAction SilentlyContinue) -and (Test-WinXSimulationMode)) {
        Write-WinXLog -Component "Explorer" -Message "[DRY-RUN] Would invoke Explorer update ($Action)"
        return
    }

    if ($Action -eq "restart") {
        Write-WinXLog -Component "Explorer" -Message "Restarting Windows Explorer."
        $explorerProcs = @(Get-Process -Name "explorer" -ErrorAction SilentlyContinue)
        if ($explorerProcs.Count -gt 0) {
            Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 600
        }

        if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) {
            Start-Process -FilePath "explorer.exe" -ErrorAction Stop
        }
        return
    }

    Write-WinXLog -Component "Explorer" -Message "Broadcasting WM_SETTINGCHANGE to refresh Explorer."
    if (-not ("WinX.ExplorerNotifier" -as [type])) {
        Add-Type @"
using System;
using System.Runtime.InteropServices;
namespace WinX {
    public static class ExplorerNotifier {
        [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        public static extern IntPtr SendMessageTimeout(
            IntPtr hWnd,
            uint Msg,
            UIntPtr wParam,
            string lParam,
            uint fuFlags,
            uint uTimeout,
            out UIntPtr lpdwResult
        );

        public static void BroadcastSettingChange(string area) {
            UIntPtr result;
            SendMessageTimeout(new IntPtr(0xffff), 0x001A, UIntPtr.Zero, area, 0x0002, 5000, out result);
        }
    }
}
"@
    }

    [WinX.ExplorerNotifier]::BroadcastSettingChange("ImmersiveColorSet")
    [WinX.ExplorerNotifier]::BroadcastSettingChange("Environment")
}
