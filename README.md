# WinX Utility v3.2

Unified **5-in-1** portable Windows 10 & Windows 11 optimization, cleaner, and restore suite powered by PowerShell 5.1 + WPF Monochrome Studio, paired with a web release portal and interactive Full Suite Profile builder.

## Preview

### Main Interface (Dark & Light Mode)
| Dark Mode | Light Mode |
| :---: | :---: |
| ![WinX Utility Dark Mode](https://github.com/user-attachments/assets/7b2774ad-03b0-47a4-bfcd-03ae5f4d8f57) | ![WinX Utility Light Mode](https://github.com/user-attachments/assets/4d6de8ae-bd3e-4237-8bb2-2fecb2453762) |

### Asynchronous Hardware & Tweak Scanner
| Dark Mode | Light Mode |
| :---: | :---: |
| ![Splash Dark](https://github.com/user-attachments/assets/d739f1fb-538e-4e90-a1de-e007aefb84c3) | ![Splash Light](https://github.com/user-attachments/assets/1e3182b5-d16a-4adf-b6a6-0e9cc225d9ed) |

## Five Workspaces in One UI

1. **Tweaks (`62` Tweaks)** — Core Windows 10/11 system tweaks, background services, privacy hardening, classic UI options, fast IPv4/IPv6 DNS presets, and `Minimal`, `Standard`, and `Advanced` profiles running asynchronously in a RunspacePool.
2. **ProTweaks (`26` Low-Latency Tweaks)** — Kernel scheduling (`Auto Hardware Scan`, `Desktop Balanced`, `Desktop Max Performance`, `Laptop Battery Safe`, `Laptop Plugged-In Max`), GPU & HAGS tuning, PCI MSI/IRQ/Affinity scanning, USB/NIC throttling adjustments, and Per-Game IFEO Priority Injector.
3. **Enthusiast (`32` Safe & Reversible Tweaks)** — Hardware-aware `Auto Hardware Scan` (`-EnthusiastPreset auto`) plus `Safe Essential`, `Competitive Gaming`, `Audio / Studio`, `Network & TCP Stack`, and `Storage & Kernel` covering BCD flags, per-NIC TCP/IP tuning, NTFS fsutil optimizations, USB/HID stability, and MMCSS Audio/GPU profiles.
4. **Cleaner (`16` Modules)** — Live-scanned system and login-safe browser cache cleanup, DirectX/NVIDIA/AMD shader cleanup, DISM WinSxS maintenance, SSD ReTrim, and privacy trace cleanup.
5. **Restore Hub** — Scans active and partial modifications across Tweaks, ProTweaks, and Enthusiast, provides 1-click pre-apply transaction rollback, manual Windows System Restore Point creation, `rstrui.exe` launcher, and `.reg` snapshot export/import.

## Quick Start (Windows 10 & 11)

- **Portable ZIP Bundle**: Extract the release `.zip` archive and double-click `WinX Launcher.exe` (pre-compiled native launcher with embedded `WinX.ico` and automatic UAC Administrator elevation).
- **Direct CLI / Headless Mode**:
  ```powershell
  powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -Preset Standard
  powershell.exe -ExecutionPolicy Bypass -File .\WinXutility\WinXengine\WinX-Utility.ps1 -FullProfile .\winx-full-profile.json
