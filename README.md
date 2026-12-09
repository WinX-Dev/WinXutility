<img width="2304" height="1728" alt="Utility3" src="https://github.com/user-attachments/assets/1e3182b5-d16a-4adf-b6a6-0e9cc225d9ed" />
<img width="2304" height="1728" alt="Utility2" src="https://github.com/user-attachments/assets/7b2774ad-03b0-47a4-bfcd-03ae5f4d8f57" />
<img width="2304" height="1728" alt="Utility1" src="https://github.com/user-attachments/assets/d739f1fb-538e-4e90-a1de-e007aefb84c3" />
<img width="2304" height="1728" alt="Utility4" src="https://github.com/user-attachments/assets/4d6de8ae-bd3e-4237-8bb2-2fecb2453762" />
## Preview

### Main Interface (Dark Mode)
![WinX Utility ProTweaks](LINK_GAMBAR_UTILITY2)

### Asynchronous Hardware & Tweak Scanner
| Dark Mode | Light Mode |
| :---: | :---: |
| ![Splash Dark](LINK_GAMBAR_UTILITY1) | ![Splash Light](LINK_GAMBAR_UTILITY3) |
# WinX Utility v3.2

Unified **5-in-1** portable Windows 10 & Windows 11 optimization, cleaner, and restore suite powered by PowerShell 5.1 + WPF Monochrome Studio, paired with a web release portal and interactive Full Suite Profile builder.

## Five Workspaces in One UI

1. **Tweaks (`62` Tweaks)** — Core Windows 10/11 system tweaks, background services, privacy hardening, classic UI options, fast IPv4/IPv6 DNS presets, and `Minimal`, `Standard`, and `Advanced` profiles running asynchronously in a RunspacePool.
2. **ProTweaks (`26` Low-Latency Tweaks)** — Kernel scheduling (`Auto Hardware Scan`, `Desktop Balanced`, `Desktop Max Performance`, `Laptop Battery Safe`, `Laptop Plugged-In Max`), GPU & HAGS tuning, PCI MSI/IRQ/Affinity scanning, USB/NIC throttling adjustments, and Per-Game IFEO Priority Injector.
3. **Enthusiast (`32` Safe & Reversible Tweaks)** — Hardware-aware `Auto Hadware Scan` (`-EnthusiastPreset auto`) plus `Safe Essential`, `Competitive Gaming`, `Audio / Studio`, `Network & TCP Stack`, and `Storage & Kernel` covering BCD flags, per-NIC TCP/IP tuning, NTFS fsutil optimizations, USB/HID stability, and MMCSS Audio/GPU profiles.
4. **Cleaner (`16` Modules)** — Live-scanned system and login-safe browser cache cleanup, DirectX/NVIDIA/AMD shader cleanup, DISM WinSxS maintenance, SSD ReTrim, and privacy trace cleanup.
5. **Restore Hub** — Scans active and partial modifications across Tweaks, ProTweaks, and Enthusiast, provides 1-click pre-apply transaction rollback, manual Windows System Restore Point creation, `rstrui.exe` launcher, and `.reg` snapshot export/import.

## Quick Start (Windows 10 & 11)

- **Portable ZIP Bundle**: Extract `WinX-Utility-Bundle.zip` and double-click `WinX-Launcher.cmd` (locally compiles `WinX Launcher.exe` with embedded `WinX.ico`, prepares `WinXutility/`, and elevates via UAC).
- **Direct CLI / Headless Mode**:
  ```powershell
  powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -Preset Standard
  powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -FullProfile .\winx-full-profile.json
  ```

## Building from Source

### Prerequisites
- Node.js 22+
- Windows PowerShell 5.1 (for running the WPF suite or `Compile.ps1` on Windows)

### Commands
```bash
npm install
npm run sync      # Compiles PowerShell modules, release ZIPs, source archive, and web catalog
npm run lint      # TypeScript type-check
npm test          # Runs audit and web utility tests
npm run build     # Builds the web portal into dist/
npm run dev       # Starts local dev server on http://localhost:3000
```

On Windows, you can also compile the standalone PowerShell script directly:
```powershell
.\workbench\Compile.ps1 -Version "3.2"
```

## Repository Structure

```text
├── .github/workflows/windows-ci.yml   # Windows PowerShell 5.1 AST & Pester CI + GitHub Release automation
├── LICENSE                            # MIT License
├── README.md                          # Project overview & build instructions
├── package.json                       # Web portal & release sync scripts
├── scripts/sync-release.mjs           # Release bundler, checksum generator & catalog sync
├── server.ts                          # Express + Vite server
├── src/                               # React + TypeScript web catalog & profile builder
└── workbench/                         # Modular PowerShell 5.1 + WPF Monochrome Studio source
    ├── Compile.ps1                    # Standalone PowerShell single-file compiler
    ├── config/                        # JSON module catalogs & themes
    ├── functions/                     # Public & private PowerShell modules
    ├── scripts/                       # start.ps1, main.ps1, run.ps1, WinX-Launcher.cmd, WinX.ico
    ├── tests/                         # Structural audit & PowerShell engine tests
    └── xaml/inputXML.xaml             # Unified 5-tab WPF UI definition
```

## License

Licensed under the [MIT License](LICENSE).
