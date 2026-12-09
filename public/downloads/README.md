# WinX Utility

Windows 10 & Windows 11 **5-in-1** optimization suite powered by PowerShell 5.1 + WPF Monochrome Studio inside a single unified interface (**Tweaks**, **ProTweaks**, **Enthusiast**, **Cleaner**, and **Restore** — **136 modules** total plus the **Unified Restore Hub**).

## Five Workspaces in One UI

1. **Tweaks (`62` Tweaks)**: Core Windows 10/11 system tweaks, background services, privacy hardening, classic UI options, fast IPv4/IPv6 DNS selection, and `Minimal`, `Standard`, and `Advanced` presets. Every toggle and combo runs asynchronously in a RunspacePool without freezing the UI.
2. **ProTweaks (`26` Low-Latency Tweaks)**: Windows 11 24H2+ kernel scheduling (`Auto Hardware Scan`, `Desktop Balanced`, `Desktop Max Performance`, `Laptop Battery Safe`, `Laptop Plugged-In Max`), GPU & HAGS tuning, automated PCI MSI/IRQ/Affinity scanning, USB/NIC throttling adjustments, and Per-Game IFEO Priority Injector.
3. **Enthusiast (`32` Safe & Reversible Tweaks)**: Hardware-aware `Auto Hadware Scan` preset (`-EnthusiastPreset auto`) plus `Safe Essential`, `Competitive Gaming`, `Audio / Studio`, `Network & TCP Stack`, and `Storage & Kernel`, covering kernel timer/BCD flags, per-NIC TCP/IP stack tuning, NTFS fsutil storage optimizations, and HID/USB polling stability, MMCSS Audio/GPU priority profiles—all safe and selectively reversible.
4. **Cleaner (`16` Modules)**: Safe system and browser cache cleanup without signing out accounts, shader cache cleanup, DISM WinSxS maintenance, SSD ReTrim, and privacy trace cleanup with real disk scans in the RunspacePool.
5. **Restore (Unified Restore Hub)**: Scans active and partial modifications on your PC across Tweaks, ProTweaks, Enthusiast, and Cleaner, supports selective per-item restoration, manual **Windows System Restore Point** creation with custom descriptions, viewing existing restore checkpoints (`Get-ComputerRestorePoint`), launching `rstrui.exe`, and exporting/importing `.reg` snapshots.

## Portable UI Preferences (`SaveUi`) & Full Suite Profile

- **Portable UI Preferences (`WinXutility\WinXengine\SaveUi\ui-preferences.json`)**: Automatically remembers only your UI appearance (`theme`, `fontScale`, `activeTab`, `window`) beside the script and clears session tweak/ProTweaks/Enthusiast/Cleaner selections on exit—so every relaunch automatically runs the sequential full compatibility scan (`Hardware` → `Tweak` → `ProTweak` → `Enthusiast` → `Cleaner` → `Restore`).
- **Export / Import Full Suite Profile**: Open Settings (`⚙`) → **Export Full Suite Profile** or **Import Full Suite Profile** (or use the Web Catalog **Full Suite Profile Builder**) to save, share, or apply a single portable `.json` file covering UI Preferences, **Tweaks** (selections & toggles, including live system scan detection), **ProTweaks** (`Win32PrioritySeparation`, HAGS, live/checked items), **Enthusiast** (live/checked items), and **Cleaner** (enabled modules).

## Manual Restore Point Policy

WinX Utility centralizes all Windows System Restore Point creation, System Restore (`rstrui.exe`), and `.reg` snapshot export/import inside the **Restore** tab. No automatic or separate restore point prompts exist inside Tweaks, ProTweaks, Enthusiast, or Cleaner.

## Directory Structure

```text
Portable ZIP (WinX-Utility-Bundle.zip):
├── WinX-Launcher.cmd                 # One-time Admin setup (locally compiles WinX Launcher.exe via .NET csc.exe & self-deletes)
├── README.md                         # Suite guide & portable layout documentation
└── WinXutility/                      # Placed alongside WinX-Launcher.cmd / WinX Launcher.exe
    ├── WinXengine/
    │   ├── WinX-Utility.ps1          # Compiled 5-in-1 output (single-file UTF-8 BOM, embeds WinX.ico fallback)
    │   └── SaveUi/                   # Portable UI preferences (ui-preferences.json) & default Full Profile saves
    ├── WinXicon/
    │   └── WinX.ico                  # Multi-resolution DIB+PNG icon (embedded into WinX Launcher.exe & self-heals)
    └── logs/                         # Portable runtime logs (WinXutility/logs/WinX-Utility.log)

workbench/
├── Compile.ps1                       # Single-file compiler producing dist/WinX-Utility.ps1 & dist/WinXutility/
├── config/
│   ├── dns.json                      # DNS provider list (IPv4 & IPv6)
│   ├── preset.json                   # Tweaks presets (Standard, Minimal, Advanced)
│   ├── themes.json                   # Light, Dark, and Shared theme tokens
│   └── tweaks.json                   # Catalog of 62 Tweaks modules
├── functions/
│   ├── public/                       # UI handlers, runspace pool, import/export, tabs, buttons
│   └── private/                      # Core helpers, SaveUi, Full Profile, ProTweaks, Enthusiast, Cleaner, Restore
├── scripts/
│   ├── run.ps1                       # One-line web bootstrapper (PS 5.1 & PS 7 handoff + UAC)
│   ├── WinX-Launcher.cmd             # One-time Admin setup (hands off to hidden wscript.exe, compiles WinX Launcher.exe via .NET csc.exe, flushes cache & self-deletes)
│   ├── WinX.ico                      # 6-resolution Windows icon (16-64px 32-bit DIB + 256px PNG)
│   ├── start.ps1                     # Entry point, Per-Monitor V2 DPI, PS 5.1 check, UAC auto-elevation
│   └── main.ps1                      # Headless execution (-Preset/-Config/-ProPreset/-EnthusiastPreset/-CleanerPreset/-FullProfile) or STA UI thread
├── tests/
│   └── audit.test.ts                 # Automated audit & structural verification tests
└── xaml/
    └── inputXML.xaml                 # Unified 5-tab HD WPF interface (Tweaks, ProTweaks, Enthusiast, Cleaner, Restore)
```

## How to Run

1. **Portable PS1 + `.cmd` Launcher (`WinX-Launcher.cmd` + `WinXutility\`):**
   - Extract the ZIP so `WinX-Launcher.cmd` stays outside alongside the `WinXutility\` folder (`WinXengine\WinX-Utility.ps1`, `WinXengine\SaveUi\`, `WinXicon\WinX.ico`, and `logs/`).
   - Double-click `WinX-Launcher.cmd` — Windows shows only a brief first-run `.cmd` handoff before `wscript.exe` hides setup, clears MOTW download flags, ensures `WinXutility\WinXicon\WinX.ico`, compiles **`WinX Launcher.exe`** locally using Windows' built-in `.NET Framework 4` `csc.exe` (zero Python or external SDKs required) with `WinX.ico` embedded inside the `.exe` resource (falls back to `WinX Launcher.lnk` only if `csc.exe` is unavailable), flushes Explorer's icon cache (`SHChangeNotify` `0x1005`), deletes `WinX-Launcher.cmd`, and launches `WinXutility\WinXengine\WinX-Utility.ps1`.
   - Use **`WinX Launcher.exe`** for all subsequent launches (zero `.cmd` flash). Because `WinX.ico` is compiled inside `WinX Launcher.exe` and it resolves `.\WinXutility\` dynamically with fallback to the original path, you can rename it, move it to Desktop, move the whole folder into another directory (e.g., `WinXutilityV3.1\`), or re-zip and extract it cleanly without the icon ever turning white.
2. **One-Line PowerShell Launch (Zero Manual Extract — Works in PS 5.1 & PS 7):**
   ```powershell
   irm https://WinX.com/win | iex
   ```
   Headless preset example:
   ```powershell
   & ([scriptblock]::Create((irm https://WinX.com/win))) -Preset Standard -ProPreset auto -EnthusiastPreset auto
   ```
3. **Direct CLI / Headless / Offline PowerShell Mode**:
   ```powershell
   powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -Preset Standard
   powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -ProPreset auto -EnthusiastPreset auto -CleanerPreset safe-daily
   powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -FullProfile .\winx-full-profile.json
   powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -Config .\my-tweaks.json -DryRun
   powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -Offline
   ```

## Rebuild Single-File

```powershell
.\Compile.ps1 -Version "3.2"
```

## Portable Logging & Storage

All runtime logs and UI settings remain 100% portable inside `WinXutility\logs\WinX-Utility.log` and `WinXutility\WinXengine\SaveUi\ui-preferences.json` beside the launcher (or `%TEMP%\WinX-Utility\` when launched via `run.ps1`), without creating folders in `%LocalAppData%`. When closing the UI, console session logs stay visible in PowerShell with `Log saved at: <path>` displayed beneath `See You Again!`.

## License

WinX Utility is released under the **MIT License**. See the root `LICENSE` file for full terms.
