import AppKit
import Foundation

@MainActor
public final class StatusBarController: NSObject, NSMenuDelegate {
    private let manager: OLEDModeManager
    private let launchAtLogin: LaunchAtLoginManager
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    public init(manager: OLEDModeManager, launchAtLogin: LaunchAtLoginManager? = nil) {
        self.manager = manager
        self.launchAtLogin = launchAtLogin ?? LaunchAtLoginManager()
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        menu.delegate = self
        statusItem.menu = menu

        manager.onStateChanged = { [weak self] in
            self?.updateStatusIcon()
        }

        updateStatusIcon()
    }

    private func updateStatusIcon() {
        guard let button = statusItem.button else { return }
        let symbolName = manager.isOLEDModeActive ? "moon.fill" : "display"
        let description = manager.isOLEDModeActive ? "OLED Mode: On" : "OLED Mode: Off"
        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: description) {
            image.isTemplate = true
            button.image = image
        } else {
            button.title = manager.isOLEDModeActive ? "●" : "○"
        }
        button.toolTip = "ZeroNit — \(description)"
    }

    // MARK: - NSMenuDelegate

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        buildMenu(menu)
    }

    private func buildMenu(_ menu: NSMenu) {
        let isActive = manager.isOLEDModeActive
        let prefs = manager.preferences
        let displays = manager.connectedDisplays
        let externalDisplays = displays.filter { !$0.isBuiltin }

        // Status Header
        let statusTitle = isActive ? "OLED Mode: Active" : "OLED Mode: Off"
        let header = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        // Connected display summary
        let displaySummary: String
        if externalDisplays.isEmpty {
            displaySummary = "Display: Built-in only"
        } else {
            let names = externalDisplays.map { "\($0.name) (\($0.width)×\($0.height))" }.joined(separator: ", ")
            displaySummary = "External: \(names)"
        }
        let displayInfoItem = NSMenuItem(title: displaySummary, action: nil, keyEquivalent: "")
        displayInfoItem.isEnabled = false
        menu.addItem(displayInfoItem)

        menu.addItem(.separator())

        // Main manual toggle
        let toggleTitle = isActive ? "Turn Off OLED Mode" : "Turn On OLED Mode"
        let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(toggleOLEDMode), keyEquivalent: "o")
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        // Auto-switch toggle
        let autoItem = NSMenuItem(
            title: "Auto-Enable on External Display",
            action: #selector(toggleAutoSwitch),
            keyEquivalent: ""
        )
        autoItem.target = self
        autoItem.state = prefs.autoSwitchOnExternalDisplay ? .on : .off
        menu.addItem(autoItem)

        // Trigger Displays submenu
        let triggerSubmenuItem = NSMenuItem(title: "Trigger Displays", action: nil, keyEquivalent: "")
        let triggerSubmenu = NSMenu()

        let anyExternalItem = NSMenuItem(
            title: "Any External Display",
            action: #selector(selectAnyExternalDisplay),
            keyEquivalent: ""
        )
        anyExternalItem.target = self
        anyExternalItem.state = prefs.triggerAllExternalDisplays ? .on : .off
        triggerSubmenu.addItem(anyExternalItem)

        let knownExternals = manager.store.state.knownExternalDisplays
        if !knownExternals.isEmpty {
            triggerSubmenu.addItem(.separator())
            for (key, name) in knownExternals.sorted(by: { $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedAscending }) {
                let connectedTag = externalDisplays.contains(where: { $0.key == key }) ? " (Connected)" : ""
                let item = NSMenuItem(
                    title: "\(name)\(connectedTag)",
                    action: #selector(toggleSpecificDisplay(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = key
                let isSelected = !prefs.triggerAllExternalDisplays && prefs.selectedExternalDisplayKeys.contains(key)
                item.state = isSelected ? .on : .off
                triggerSubmenu.addItem(item)
            }
        } else {
            triggerSubmenu.addItem(.separator())
            let emptyItem = NSMenuItem(title: "Plug in an external display to pin it here", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            triggerSubmenu.addItem(emptyItem)
        }

        triggerSubmenuItem.submenu = triggerSubmenu
        menu.addItem(triggerSubmenuItem)

        menu.addItem(.separator())

        // OLED Mode Settings submenu
        let actionsHeader = NSMenuItem(title: "OLED Mode Actions", action: nil, keyEquivalent: "")
        actionsHeader.isEnabled = false
        menu.addItem(actionsHeader)

        let wallpaperItem = NSMenuItem(
            title: "Pure Black Wallpaper",
            action: #selector(toggleManageWallpaper),
            keyEquivalent: ""
        )
        wallpaperItem.target = self
        wallpaperItem.state = prefs.manageWallpaper ? .on : .off
        menu.addItem(wallpaperItem)

        if prefs.manageWallpaper {
            let extOnlyItem = NSMenuItem(
                title: "Black Wallpaper on External Display Only",
                action: #selector(toggleExternalOnlyWallpaper),
                keyEquivalent: ""
            )
            extOnlyItem.target = self
            extOnlyItem.state = prefs.blackWallpaperExternalOnly ? .on : .off
            extOnlyItem.indentationLevel = 1
            menu.addItem(extOnlyItem)
        }

        let dockItem = NSMenuItem(
            title: "Auto-Hide Dock",
            action: #selector(toggleManageDock),
            keyEquivalent: ""
        )
        dockItem.target = self
        dockItem.state = prefs.manageDockAutoHide ? .on : .off
        menu.addItem(dockItem)

        let menuBarItem = NSMenuItem(
            title: "Auto-Hide Menu Bar",
            action: #selector(toggleManageMenuBar),
            keyEquivalent: ""
        )
        menuBarItem.target = self
        menuBarItem.state = prefs.manageMenuBarAutoHide ? .on : .off
        menu.addItem(menuBarItem)

        let widgetsItem = NSMenuItem(
            title: "Hide Desktop Widgets",
            action: #selector(toggleManageDesktopWidgets),
            keyEquivalent: ""
        )
        widgetsItem.target = self
        widgetsItem.state = prefs.manageDesktopWidgets ? .on : .off
        menu.addItem(widgetsItem)

        menu.addItem(.separator())

        // Launch at Login
        let launchItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = launchAtLogin.isEnabled ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())

        // About & Quit
        let aboutItem = NSMenuItem(title: "About ZeroNit", action: #selector(showAboutPanel), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: "Quit ZeroNit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - Actions

    @objc private func toggleOLEDMode() {
        manager.toggleManual()
    }

    @objc private func toggleAutoSwitch() {
        manager.setAutoSwitch(!manager.preferences.autoSwitchOnExternalDisplay)
    }

    @objc private func selectAnyExternalDisplay() {
        manager.setTriggerAllExternalDisplays(true)
    }

    @objc private func toggleSpecificDisplay(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        manager.toggleSelectedExternalDisplay(key: key)
    }

    @objc private func toggleManageWallpaper() {
        manager.setManageWallpaper(!manager.preferences.manageWallpaper)
    }

    @objc private func toggleExternalOnlyWallpaper() {
        manager.setBlackWallpaperExternalOnly(!manager.preferences.blackWallpaperExternalOnly)
    }

    @objc private func toggleManageDock() {
        manager.setManageDockAutoHide(!manager.preferences.manageDockAutoHide)
    }

    @objc private func toggleManageMenuBar() {
        manager.setManageMenuBarAutoHide(!manager.preferences.manageMenuBarAutoHide)
    }

    @objc private func toggleManageDesktopWidgets() {
        manager.setManageDesktopWidgets(!manager.preferences.manageDesktopWidgets)
    }

    @objc private func toggleLaunchAtLogin() {
        launchAtLogin.setEnabled(!launchAtLogin.isEnabled)
    }

    @objc private func showAboutPanel() {
        NSApp.activate(ignoringOtherApps: true)
        let options = AppInfo.current.aboutPanelOptions(icon: NSApp.applicationIconImage)
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
