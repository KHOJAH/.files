# KHOJAH/.files — Flagship Arch & Omarchy Hyprland Desktop

> **Arch Linux & Omarchy** · **Hyprland** (144Hz Wayland) · **Quickshell** (Spring-Physics Mac Notch + Monochrome Dock) · **awww** (144Hz Crossfades) · **Matugen** (Live Material You Theming)

A cohesive, zero-bloat, daily-driver Wayland desktop engineered for **144Hz fluidity**, **0% idle daemon CPU**, and **macOS-beating ergonomics** — built natively on Hyprland and Quickshell with 1-click visual customization.

<p align="center">
  <img src="./assets/screenshots/desktop-showcase.gif" alt="Desktop Showcase — Mac Notch Dynamic Island & Monochrome Dock" width="100%" />
</p>

<p align="center">
  <img src="./assets/screenshots/dynamic-island.gif" alt="144Hz Spring-Physics Mac Notch Live Activities" width="85%" />
</p>

### Visual Gallery

| Desktop Overview (3-Piece Bar + Monochrome Dock) | Expanded Mac Notch (1:1 Album Cover + Scrubber) |
| :---: | :---: |
| ![Desktop Overview](./assets/screenshots/overview.png) | ![Expanded Mac Notch](./assets/screenshots/notch-player.png) |

| 3×3 Mission Control (`SUPER + SHIFT + O`) | Quick Settings Visual Studio (`SUPER + S`) |
| :---: | :---: |
| ![3x3 Mission Control](./assets/screenshots/mission-control.png) | ![Quick Settings Visual Studio](./assets/screenshots/quick-settings.png) |

---

## Signature Flagship Features

### 1. 144Hz Spring-Physics Mac-Notch Dynamic Island + `island` CLI SDK
A single continuous `SpringAnimation` surface fused seamlessly to the top bezel with concave fillets — **locked to your dark frosted theme** (never clashing per song) and acting as the sole OSD surface on the desktop (no duplicate pop-ups).

- **Media Showcase (hover or `SUPER + ALT + SPACE`):** Morphs smoothly into a full **1:1 square album cover (`128×128`)** player with clickable cover play/pause, **drag-to-seek scrubber** with live preview timestamp, **multi-player switcher (`‹ ›`)**, **auto-marquee** for long song titles, and a **real audio-reactive 4-bar Cava equalizer** (0% CPU when paused).
- **Persistent Live Activities:**
  - **Voice Dictation (`voxtype`):** Live pulsing 5-bar voice waveform + elapsed timer (`Listening · 0:04`) and transcribing spinner (replaces Voxtype's standalone OSD, saving ~160 MB RAM).
  - **Screen Recording:** Blinking red `● REC mm:ss` timer pill (click to stop).
  - **Built-In Focus Timer / Pomodoro:** `5 / 15 / 25 / 45 min` presets ticking live right in the notch.
- **Smart System Pop-Ups (event-driven via `island-events.py`, 0% idle CPU):**
  - Volume / Mute bar (plus scroll-wheel volume right on the notch) · Microphone Mute / Unmute
  - AirPods-style **Bluetooth Connect / Disconnect + Battery badge** (`󰋋 Headphones Connected · 90%`)
  - Wi-Fi Connect / Drop · Keyboard Layout (`EN ↔ AR`) · System Toggles · Incoming Notifications (click to open Notification Center)
- **Live Activity CLI (`~/.local/bin/island`):** Stream any terminal command or coding agent right into your Mac Notch:
  ```bash
  island run cargo build --release       # Live notch spinner + elapsed timer → ✓ Done / ✗ Failed alert
  island run -l "Deploy" ./deploy.sh     # Custom label
  island progress "Updating Arch…" 68    # Live animated progress bar inside the notch
  island timer 25                        # Start a 25-minute Focus Timer from anywhere
  island notify "Tests passed!" "󰄬"      # Pop a sleek custom alert in the notch
  ```

### 2. Unified 3-Piece Symmetric Top Bar (with 1-Click Style Switcher)
- **Default — 3-Island Capsules (`38px`):** Matched dark-glass Left (`9 Workspaces`), Center (`Mac Notch`), and Right (`Status/Tray · Volume · EN/AR · Settings`) capsules on a single horizontal axis with wallpaper breathing cleanly between them.
- **1-Click Alternate — Full macOS Pro Strip (`30px`):** Flip anytime inside **Quick Settings (`SUPER + S`)** to an edge-to-edge translucent glass menu strip with flat borderless controls.
- **9-Tab Drag-Swap Workspaces:** Click to switch, hover any occupied tab for a live **frosted app-preview tooltip** (`3 · Spotify`, `5 · T3 Code`), or **click-and-drag** any tab onto another to **move** (empty slot) or **atomically swap** (occupied slot).

### 3. 3×3 Mission Control Overview (`SUPER + SHIFT + O`)
- Displays all **9 workspaces** in a crisp 3×3 grid with live scaled window geometry.
- **Type anywhere to filter** by app class or window title (`Enter` jumps straight to the match).
- **Drag-and-drop** any workspace card onto another to move or swap; click a window row to focus, middle-click to close, or press `1–9` (`Shift + 1–9` sends focused window).

### 4. Open-Apps Monochrome Dock
- Starts completely empty (zero pinned bloat, zero utility clutter) — appears cleanly on bottom hover **only for currently open apps**.
- Resolves icons from Omarchy's active icon pack (`Papercraft` / `Arcade` / `Original`) with a unified **monochrome `Desaturate` pass** (1-click toggle back to full color in Quick Settings).
- **Workspace number badge (`1–9`)** on every icon, active-window highlight, **multi-window dots + click-to-cycle**, and **right-click quick menu** (`Pull to Workspace` · `Toggle Float` · `Close Window`).

### 5. 144Hz Wallpaper Crossfades (`awww`) + Live Matugen Palette
- Switching wallpapers via `SUPER + T`, `SUPER + SHIFT + W` (Wallshelf), or `set-wallpaper <image>` triggers a silky **144Hz radial crossfade** via `awww` while Matugen synchronously updates Ghostty, Zed, Neovim, Hyprland borders, Quickshell, GTK, Firefox, and SDDM — and persists your last-set wallpaper across reboots.

### 6. Zero-Config Visual Studio (`SUPER + S`)
Toggle every flagship visual option in 1 click with live persistence — no config editing required:
- **Top Bar Style:** `3-Island Capsules` ⇄ `Full macOS Strip`
- **Dock Icons:** `Monochrome` ⇄ `Full Color` + **App Icon Theme** (`Papercraft` / `Arcade` / `Original`)
- **Notch Audio Equalizer:** `Cava Live EQ` ON ⇄ OFF
- **Power Profiles (`Performance` default / `Balanced` / `Power Saver`)**, **Frosted Blur**, **Window Gaps**, **Night Light Warmth**, **Ghostty Glass Opacity**, and **1-Click GitHub Dotfiles Sync**.

---

## Quick Start (One-Command Install)

Works automatically on both **Omarchy Linux** (Lua Hyprland pipeline) and **Standard Arch Linux** (`.conf` pipeline):

```bash
git clone https://github.com/KHOJAH/.files.git ~/.files
cd ~/.files
chmod +x install.sh
./install.sh          # interactive (or ./install.sh -y for fully automated setup)
```

`install.sh` automatically:
1. Detects **Omarchy** vs **Standard Arch** and links the matching Hyprland pipeline.
2. Installs missing core dependencies (`hyprland`, `quickshell`, `awww`, `matugen`, `cava`, `ghostty`, `socat`, `jq`, `inotify-tools`, `pacman-contrib`, etc.).
3. Safely backs up any existing conflicting configs to `~/.config-backup-<timestamp>`.
4. Deploys all configs via GNU Stow (with automatic symlink fallback), marks `~/.local/bin/island` and wallpaper scripts executable, masks redundant `owed.service`, and enables weekly `fstrim.timer` + `paccache.timer`.
5. Optionally installs the Matugen-themed **SDDM `elarun-custom`** greeter, Firefox `userChrome.css`, and generates your initial live palette from the bundled wallpapers.

---

## Core Mnemonic Keybindings

| Shortcut | Action |
| :--- | :--- |
| `ALT + SPACE` | Universal Command Launcher (apps, windows, live math, system actions) |
| `SUPER + RETURN` | Terminal (Ghostty) |
| `SUPER + E` / `SUPER + B` | Files (Folio) / Default Browser |
| `SUPER + Z` / `SUPER + SHIFT + F` | Close Window / Toggle Float |
| `SUPER + 1..9` | Switch Workspace (or drag tabs in top bar to move/swap) |
| `SUPER + SHIFT + O` | 3×3 Mission Control Overview (type-to-filter + drag-swap) |
| `SUPER + ALT + SPACE` | Expand / Collapse Mac Notch |
| `SUPER + S` / `SUPER + C` | Quick Settings Studio / Control Center |
| `SUPER + T` / `SUPER + SHIFT + W` | Theme & Wallpaper Picker / Wallshelf Browser |
| `SUPER + A` / `SUPER + N` / `SUPER + V` | Per-App Volume Mixer / Notifications / Clipboard History |
| `SUPER + SPACE` | Switch Keyboard Language (`EN ↔ AR`, pops notch OSD) |
| `PRINT` | Capture Bar (Screenshot, OCR, Color Picker, Recording) |
| `SUPER + K` | Interactive Keybinds Cheatsheet |

---

## Architecture & Credits

- **Inspiration:** Originally inspired by [uthman_dotfiles](https://github.com/codetesla51/uthman_dotfiles) (`codetesla51`), heavily re-architected into a dual Omarchy/Arch flagship desktop with a single-surface spring-physics Mac Notch, `island` CLI SDK, event-driven leak-free daemons (`PR_SET_PDEATHSIG` + singleton PID locks), and zero-warning Quickshell runtime.
- **Syncing changes back to GitHub:** Run `~/.files/sync.sh` (or click **Sync Dotfiles** in `SUPER + S` → Care & Sync). Machine-local overrides (`~/.config/hypr/local.lua`) and secrets are automatically excluded.
