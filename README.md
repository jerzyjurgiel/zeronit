<p align="center">
  <img src="Resources/AppIcon.png" alt="ZeroNit App Icon" width="128" height="128">
</p>

<h1 align="center">ZeroNit</h1>

<p align="center">
  A macOS menu bar app that blacks out your desktop and hides static UI when you plug in an OLED monitor.
</p>

<p align="center">
  <a href="https://github.com/jerzyjurgiel/zeronit/releases/latest"><img src="https://img.shields.io/github/v/release/jerzyjurgiel/zeronit" alt="Latest Release"></a>
  <a href="https://github.com/jerzyjurgiel/zeronit/actions/workflows/ci.yml"><img src="https://github.com/jerzyjurgiel/zeronit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple" alt="macOS 14.0+">
  <img src="https://img.shields.io/badge/Swift-5.10%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.10+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License"></a>
</p>

<p align="center">
  <img src="Resources/MenuPreview.png" alt="ZeroNit menu bar preview" width="560">
</p>

---

## How it works

When you connect an external monitor, ZeroNit turns on **OLED Mode**: it puts a pure black (`#000000`) backdrop over your desktop, turns on Dock and Menu Bar auto-hide, and hides Desktop Widgets. Unplug the monitor and everything goes back to how you left it.

Instead of changing your wallpaper in System Settings (which gets messy with Dynamic, Aerial, or per-Space wallpapers), ZeroNit places a click-through black window right above the wallpaper layer across all Spaces. Your actual wallpapers are never modified.

- Apply the black backdrop to all displays or external displays only.
- Trigger on any external display, or pin specific monitors under **Trigger Displays**.
- Toggle OLED Mode manually from the menu bar icon (`display` when off, `moon` when on). Manual toggles stick until your connected displays change.
- Enable or disable each action (black backdrop, Dock auto-hide, Menu Bar auto-hide, Desktop Widgets) independently.
- Dock and widget changes happen right away without restarting the Dock.
- Previous settings are saved to `~/Library/Application Support/ZeroNit/state.json` before anything changes, so a crash or reboot won't leave your desktop stuck.
- Supports Launch at Login via macOS Login Items (`SMAppService`).
- Native Swift/AppKit with no third-party dependencies and no network requests.

## Install

Requires **macOS 14.0 (Sonoma)** or later (Apple Silicon or Intel).

### Homebrew (recommended)

```bash
brew install --cask jerzyjurgiel/tap/zeronit
```

To update later:

```bash
brew upgrade --cask jerzyjurgiel/tap/zeronit
```

### DMG

1. Download the latest `ZeroNit-*.dmg` from [GitHub Releases](https://github.com/jerzyjurgiel/zeronit/releases).
2. Open the `.dmg` and drag `ZeroNit.app` into `/Applications`.
3. Open ZeroNit from `/Applications` or Spotlight.

### From source

```bash
git clone https://github.com/jerzyjurgiel/zeronit.git
cd zeronit

# Run directly
swift run

# Or build and install ZeroNit.app into /Applications
./scripts/build-app.sh --install
```

## Permissions

The first time OLED Mode turns on with **Auto-Hide Menu Bar** enabled, macOS will ask for Automation access to `System Events`. ZeroNit uses this to keep the Menu Bar auto-hide setting in sync with System Settings (and as a fallback for Dock auto-hide if needed). You can manage it under **System Settings → Privacy & Security → Automation**.

ZeroNit does not need Screen Recording, Accessibility, or Full Disk Access.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for local setup and project layout.

## License

MIT. See [LICENSE](LICENSE).
