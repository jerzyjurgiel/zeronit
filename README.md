<p align="center">
  <img src="Resources/AppIcon.png" alt="ZeroNit App Icon" width="128" height="128">
</p>

<h1 align="center">ZeroNit</h1>

<p align="center">
  A lightweight, native macOS menu bar utility that protects your external OLED display from burn-in—without touching your wallpapers.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple" alt="macOS 14.0+">
  <img src="https://img.shields.io/badge/Swift-5.10%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.10+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License"></a>
</p>

---

## Features

- **Automatic Display Switching:** Watches for external display connect/disconnect and wake events. Automatically enables **OLED Mode** when your external monitor is connected and cleanly restores your previous macOS settings when unplugged.
- **Manual Menu Bar Control:** Click the menu bar icon (`display` when Off, `moon` when On) or press `⌘O` to toggle OLED Mode at any time. Manual overrides stay active until your display configuration changes.
- **Non-Destructive Pure Black (`#000000`) Backdrop:** Places a click-through, desktop-level pure black window directly above the wallpaper across all Spaces—so your macOS Dynamic, Aerial, or per-Space wallpapers are **never overwritten**. Supports applying to all displays or external displays only.
- **Instant UI Element Hiding & Restoration:**
  - **Dock auto-hide** (instant, no Dock restart)
  - **Menu Bar auto-hide**
  - **Hide Desktop Widgets** (instant, no process restart)
- **Trigger Display Pinning:** Defaults to **Any External Display**, or pin triggering to a specific external OLED monitor under **Trigger Displays**.
- **Crash & Reboot Safe:** Never alters your wallpaper store and persists your previous Dock, Menu Bar, and Widget state to `~/Library/Application Support/ZeroNit/state.json` before making changes.
- **Launch at Login:** Toggleable directly from the menu bar (uses macOS Login Items via `SMAppService`, and automatically migrates any legacy `LaunchAgents` plist).
- **Zero Telemetry:** Fully offline, native AppKit/Swift, no network requests, no external dependencies.

## Requirements

- **macOS 14.0 (Sonoma)** or later (Apple Silicon & Intel)

## Installation

### Download from Releases (Recommended)

1. Download the latest `ZeroNit-*.dmg` from [GitHub Releases](https://github.com/jerzyjurgiel/zeronit/releases).
2. Open the `.dmg` and drag **ZeroNit.app** into `/Applications`.
3. Launch **ZeroNit** from `/Applications` or Spotlight.

### Build from Source

```bash
git clone https://github.com/jerzyjurgiel/zeronit.git
cd zeronit

# Run directly
swift run

# Or build an optimized release binary
swift build -c release
```

## Permissions

- **Automation (`System Events`):** Requested on the first OLED Mode activation while **Auto-Hide Menu Bar** is enabled (on by default) so ZeroNit can keep System Settings in sync, and as a fallback for Dock auto-hide if needed. You can manage this under **System Settings → Privacy & Security → Automation**.
- ZeroNit does **not** require Screen Recording, Accessibility, or Full Disk Access permissions.

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for local development setup, architecture overview, and pull request guidelines.

## License

ZeroNit is released under the [MIT License](LICENSE).
