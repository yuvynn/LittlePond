# LittlePond

A sidebar theme for **YASB 3.0** inspired by **Pond**. LittlePond brings a floating card-stack sidebar with smooth transitions between **Expanded** and **Compact** modes, complete with Pond's signature color palettes, custom components, and interactive Windows system popups.

## ✨ Widgets & Features

### Essentials (Sidebar Core)
- **Clock** — Live digital time, date chip, battery strip, and calendar/battery details flyout (12h/24h support).
- **Minimap** — Spatial virtual desktops, live window switcher, pinned apps, and optional LeopardWM integration.
- **Now Playing (Media)** — Active media artwork, scrolling track info, and playback controls on hover.
- **Notifications** — Notification counter badge, recent app icons, transient banners, and Notification Center flyout.
- **Controls** — Quick **Wi-Fi** (live upload/download speeds & network popup), **Audio/Mixer** (inline volume slider), **Settings & Power Menu**, and a smooth **Expanded ↔ Compact** sidebar toggle.

### Custom Components (Configurable in Settings)
- **Custom Clocks (6 styles)** — *Chronograph* (3 live telemetry subdials), *Baroque Rabbit*, *Aura Ring*, *Sacred Geometry*, *Orbit Digital*, and *Bauhaus Dial*, with 6 color palettes (*Obsidian*, *Ivory*, *Brass*, *Wisteria*, *Sage*, *Ember*).
- **Editorial Weather & Synced Lyrics** — Conversational sans + serif weather card and auto-showing synced song lyrics with delay sync controls.
- **System Telemetry (8 styles)** — Live CPU, GPU, RAM, and Battery meters in *Trio Gauges*, *Isometric Cubes*, *Folded Track*, *Ribbon Meter*, *Radar Gauge*, *Botanical Vine*, *Cross Pipes*, and *Loop Pipes*.

### Utility Widgets
- **Weather** — Compact weather card with humidity and multi-day forecast popup.
- **Bluetooth Battery** — Auto-shows battery rings for connected Bluetooth devices.
- **Quick Bar** — Quick Do Not Disturb (DND) toggle, Pomodoro timer, and battery status pill.
- **Screenshot** — Auto-surfacing screenshot preview card with quick re-copy and drag-and-drop support.
- **OBS Studio** — Quick recording and streaming controls with live timer.
- **Todo** — Quick task checklist popup right on your sidebar.

### System Tools & Customization
- **Quick Launch** — Floating app and Winget package launcher (`Alt+Space` by default) with customizable search scopes and usage sorting.
- **Key Overlay** — Live on-screen keystroke display toggled by a configurable hotkey.
- **Install & Update Indicators** — Shared sidebar progress cards for active downloads/installs/updates and selectable Terminal Indicator loader styles (*Square*, *Hourglass*, *Sprout*, *Flower*).
- **Themes, Wallpapers & Idle Fade** — 7 built-in themes (`wisteria` default, `north`, `hazel`, `daylight`, `unthemed`, `wind`, `wind-light`), dynamic daylight gradient & custom wallpapers, custom keybinds, and configurable sidebar/screen idle fade.

## 📋 Prerequisites

Make sure the following are ready before installing LittlePond:

1. **Windows 11** — Uses built-in `Segoe UI Variable`, `Segoe Fluent Icons`, `Consolas`, and Windows PowerShell for system actions.
2. **YASB 3.0** — Built specifically for **YASB 3.0** (Qt Quick / QML based), **not** YASB 2.x. Download and install from the official [amnweb/yasb](https://github.com/amnweb/yasb) repository.
3. **`IBM Plex Serif` Font (Recommended)** — Used for Pond-style serif headings and accents. You can download it from Google Fonts or the official IBM Plex repository.

## 🚀 Installation

### Option 1: Via YASB Addons (Recommended)
Install directly from YASB Addons or using `yasbc`:
```powershell
yasbc addons install yuvynn.littlepond
```
*(Or install from the GitHub URL: `yasbc addons install https://github.com/yuvynn/LittlePond`.)*

### Option 2: Manual Installation
1. **Backup Existing Config** — Back up your current `%USERPROFILE%\.config\yasb` directory before overwriting any files.
2. **Clone this repository** into your YASB config directory:
   ```powershell
   git clone https://github.com/yuvynn/LittlePond.git "$env:USERPROFILE\.config\yasb"
   ```
   *(Or download as a ZIP, extract it, and copy `config.yaml`, `manifest.json`, `layouts/`, `themes/`, and `widgets/` into `%USERPROFILE%\.config\yasb`.)*
3. **Choose a theme (optional)** — `config.yaml` defaults to `theme: wisteria`. You can change it in `config.yaml` (`north`, `hazel`, `wisteria`, `daylight`, `unthemed`, `wind`, `wind-light`) or switch themes directly from the **Settings** menu in the sidebar.
4. **Start or reload YASB 3.0** via the YASB app or CLI:
   ```powershell
   yasbc reload
   ```

## 🙏 Credits & References

The overall visual design, interactions, and color palettes are inspired by **Pond**, and built on top of the **YASB 3.0** ecosystem:

- **Pond Interface Repository**: [bflycomputer/pond-interface](https://github.com/bflycomputer/pond-interface)
- **Pond Website & Butterfly**: [butterfly.so](https://butterfly.so) (Butterfly Interaction, Inc.)
- **YASB Repository**: [amnweb/yasb](https://github.com/amnweb/yasb)
- **YASB 3.0 Documentation**: [docs.yasb.dev](https://docs.yasb.dev)
