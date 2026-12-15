# Contributing

Bug reports, fixes, and pull requests are welcome. If you want to change how something works or add a larger feature, open an issue first so we can talk it through.

## Setup

You'll need macOS 14.0 (Sonoma) or later and Swift 5.10+ (Xcode 15.3+ or Swift Command Line Tools). The project uses Swift Package Manager with no external dependencies.

```bash
# Build
swift build

# Run tests
swift test

# Run from source
swift run

# Build a release binary
swift build -c release

# Package dist/ZeroNit.app (pass --install to copy it into /Applications)
./scripts/build-app.sh
```

If you're testing bundle-dependent behavior like Launch at Login (`SMAppService`) or permissions, build the `.app` bundle with `./scripts/build-app.sh` instead of `swift run`.

## Codebase layout

- `Sources/ZeroNit/main.swift`: App entry point (`NSApplication` running as a menu bar accessory).
- `Sources/ZeroNitCore/OLEDModeManager.swift`: Main state machine and display reconciliation logic.
- `Sources/ZeroNitCore/BlackBackdropController.swift`: Desktop-level click-through `#000000` backdrop windows.
- `Sources/ZeroNitCore/DisplayMonitor.swift`: Listeners for display connect/disconnect, wake, and screen geometry changes.
- `Sources/ZeroNitCore/SystemSettingsController.swift`: Dock auto-hide, Menu Bar auto-hide, and Desktop Widgets toggles.
- `Sources/ZeroNitCore/StatusBarController.swift`: Menu bar icon and dropdown menu.
- `Sources/ZeroNitCore/StateStore.swift`: Persists user preferences and pre-OLED settings to `~/Library/Application Support/ZeroNit/state.json`.
- `Sources/ZeroNitCore/LaunchAtLoginManager.swift`: Manages the macOS Login Item via `SMAppService`.
- `Sources/ZeroNitCore/AppInfo.swift`: Version info and About panel setup.
- `Tests/ZeroNitTests/`: Unit tests for state transitions, persistence, Launch at Login, and About metadata.
- `Resources/`: App icon assets (`AppIcon.icns`, `AppIcon.png`).
- `scripts/build-app.sh`: Builds, ad-hoc signs, and packages `ZeroNit.app`.

## Pull requests

1. Branch off `main` and keep the diff focused on one change.
2. Make sure `swift test` and `swift build -c release` pass without warnings.
3. In the PR description, explain what changed and how you tested it, including your macOS version and monitor setup (display and Spaces behavior varies a lot across setups).
