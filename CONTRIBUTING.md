# Contributing to ZeroNit

Thank you for your interest in contributing to **ZeroNit**! Contributions of all sizes—bug reports, feature ideas, documentation fixes, and pull requests—are welcome.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 5.10+ (Xcode 15.3+ or Swift Command Line Tools)

## Building & Running Locally

ZeroNit is a pure Swift Package Manager project with zero external dependencies:

```bash
# Build debug binary
swift build

# Run unit tests
swift test

# Run directly from source
swift run

# Build release binary
swift build -c release
```

## Project Structure

- `Sources/ZeroNit/main.swift` — App entry point (`NSApplication` accessory mode)
- `Sources/ZeroNitCore/OLEDModeManager.swift` — Core OLED Mode state machine and display reconciliation
- `Sources/ZeroNitCore/BlackBackdropController.swift` — Click-through desktop-level `#000000` backdrop windows
- `Sources/ZeroNitCore/DisplayMonitor.swift` — Display connect/disconnect, wake, and screen geometry observers
- `Sources/ZeroNitCore/SystemSettingsController.swift` — Dock auto-hide, Menu Bar auto-hide, and Desktop Widgets controls
- `Sources/ZeroNitCore/StatusBarController.swift` — Menu bar icon and interactive menu
- `Sources/ZeroNitCore/StateStore.swift` — Persistent state and preferences (`~/Library/Application Support/ZeroNit/state.json`)
- `Sources/ZeroNitCore/LaunchAtLoginManager.swift` — Login Item management via `SMAppService`
- `Sources/ZeroNitCore/AppInfo.swift` — App metadata and About panel configuration
- `Tests/ZeroNitTests/` — Unit tests for state transitions, persistence, Launch at Login, and About metadata
- `Resources/` — App icon assets (`AppIcon.icns`, `AppIcon.png`)

## Submitting Pull Requests

1. Fork the repository and create a branch from `main`.
2. Keep changes focused and verify `swift test` and `swift build -c release` pass without warnings.
3. Describe the behavior change and how you tested it (including your macOS version and display setup) in the PR description.

