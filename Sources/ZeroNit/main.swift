import AppKit
import Foundation
import ZeroNitCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var manager: OLEDModeManager?
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launchAtLogin = LaunchAtLoginManager()
        launchAtLogin.migrateLegacyLaunchAgentIfNeeded()

        let manager = OLEDModeManager()
        let statusBar = StatusBarController(manager: manager, launchAtLogin: launchAtLogin)
        self.manager = manager
        self.statusBarController = statusBar
        manager.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager?.stop()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
