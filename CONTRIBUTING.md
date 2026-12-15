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

# Run directly from source
swift run

# Build release binary
swift build -c release
```

## Project Structure

- `Sources/ZeroNit/main.swift` — App entry point (`NSApplication` accessory mode)
- `Sources/ZeroNit/OLEDModeManager.swift` — Core OLED Mode state machine and display reconciliation
- `Sources/ZeroNit/BlackBackdropController.swift` — Click-through desktop-level `#000000` backdrop windows
- `Sources/ZeroNit/DisplayMonitor.swift` — Display connect/disconnect, wake, and screen geometry observers
- `Sources/ZeroNit/SystemSettingsController.swift` — Dock auto-hide, Menu Bar auto-hide, and Desktop Widgets controls
- `Sources/ZeroNit/StatusBarController.swift` — Menu bar icon and interactive menu
- `Sources/ZeroNit/StateStore.swift` — Persistent state and preferences (`~/Library/Application Support/ZeroNit/state.json`)
- `Sources/ZeroNit/LaunchAtLoginManager.swift` — LaunchAgent management (`~/Library/LaunchAgents/com.zeronit.app.plist`)
- `Resources/` — App icon assets (`AppIcon.icns`, `AppIcon.png`)

## Submitting Pull Requests

1. Fork the repository and create a branch from `main`.
2. Keep changes focused and verify `swift build -c release` passes without warnings.
3. Describe the behavior change and how you tested it (including your macOS version and display setup) in the PR description.

## Maintainer Release & Notarization Secrets

The `.github/workflows/release.yml` workflow builds a universal (`arm64` + `x86_64`) `ZeroNit.app`, `.dmg`, and `.zip` automatically on `v*` tags.

By default it ad-hoc signs the app. To enable **Developer ID signing and Apple notarization**, configure these repository secrets in GitHub Settings:

| Secret | Description |
| --- | --- |
| `MACOS_CERTIFICATE_P12` | Base64-encoded Developer ID Application `.p12` certificate |
| `MACOS_CERTIFICATE_PASSWORD` | Password for the `.p12` certificate |
| `MACOS_SIGNING_IDENTITY` | Signing identity string (e.g., `Developer ID Application: Name (TEAMID)`) |
| `APPLE_ID` | Apple ID email for `notarytool` |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password generated at appleid.apple.com |
