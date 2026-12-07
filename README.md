# LittlePond

A sidebar theme for **YASB 3.0** inspired by **Pond** (`bflycomputer/pond-interface`). LittlePond brings a floating card-stack sidebar with smooth transitions between **Expanded** (`156px`) and **Compact** (`48px`) modes, complete with Pond's signature color palettes and interactive Windows 11 system control popups.

## ✨ Widgets & Features

- **PondClock** — Displays time, date, and a battery strip, with a calendar and battery details flyout.
- **PondWeather** — Compact weather card with a multi-day forecast and location picker flyout.
- **PondMinimap** — Spatial minimap-style taskbar and virtual desktop switcher.
- **PondMedia** — Media player card with album art, title/artist info, and playback controls on hover.
- **PondNotifications** — Notification summary with transient banners and a Notification Center flyout.
- **PondQuickBar** — Quick action buttons: **Microphone Mute**, **Do Not Disturb (DND)**, and **Pomodoro Timer** (left-click for settings/controls popup, right-click to quick start/pause).
- **PondSystem** — Real-time CPU usage, CPU temperature, and RAM usage monitor.
- **PondControls** — Quick controls for **Wi-Fi** (hover for live upload/download speeds, click for network popup), **Audio/Mixer** (hover for inline volume slider), **Settings & Power Menu** (theme switcher, keybinds, dynamic daylight/custom wallpaper, system info), and a sidebar **Collapse/Expand** toggle.
- **Built-in Themes** — Supports 5 Pond theme variants: `wisteria` (default), `north`, `hazel`, `daylight`, and `unthemed`.

## 📋 Prerequisites

Make sure the following are ready before installing LittlePond:

1. **Windows 11** — Uses built-in `Segoe UI Variable`, `Segoe Fluent Icons`, `Consolas`, and Windows PowerShell for system actions.
2. **YASB 3.0** — Built specifically for **YASB 3.0** (Qt Quick / QML based), **not** YASB 2.x. Download and install from the official [amnweb/yasb](https://github.com/amnweb/yasb) repository.
3. **`IBM Plex Serif` Font (Recommended)** — Used for Pond-style serif headings and accents. You can download it from Google Fonts or the official IBM Plex repository.
4. **Backup Existing Config** — Back up your current `%USERPROFILE%\.config\yasb` directory before overwriting any files.

## 🚀 Installation

1. **Back up your current YASB configuration** (if any):
   ```powershell
   Copy-Item "$env:USERPROFILE\.config\yasb" "$env:USERPROFILE\.config\yasb-backup" -Recurse
   ```

2. **Clone this repository** into your YASB config directory:
   ```powershell
   git clone https://github.com/yuvynn/LittlePond.git "$env:USERPROFILE\.config\yasb"
   ```
   *(Or download as a ZIP, extract it, and copy `config.yaml`, `layouts/`, `themes/`, and `widgets/` into `%USERPROFILE%\.config\yasb`.)*

3. **Choose a theme (optional)** — `config.yaml` defaults to `theme: wisteria`. You can change it in `config.yaml` (`north`, `hazel`, `wisteria`, `daylight`, `unthemed`) or switch themes directly from the **Settings** menu in the sidebar.

4. **Start or reload YASB 3.0** via the YASB app or CLI:
   ```powershell
   yasbc reload
   ```

## 🙏 Credits & References

The overall visual design, card-stack layout, interactions, and color palettes are inspired by **Pond**, and built on top of the **YASB 3.0** ecosystem:

- **Pond Interface Repository**: [bflycomputer/pond-interface](https://github.com/bflycomputer/pond-interface)
- **Pond Website & Butterfly**: [butterfly.so](https://butterfly.so) (Butterfly Interaction, Inc.)
- **YASB Repository**: [amnweb/yasb](https://github.com/amnweb/yasb)
- **YASB 3.0 Documentation**: [docs.yasb.dev](https://docs.yasb.dev)
