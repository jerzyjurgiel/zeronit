import AppKit
import Foundation
import ServiceManagement

public enum LaunchAtLoginServiceStatus: Equatable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

@MainActor
public protocol LaunchAtLoginService: AnyObject {
    var status: LaunchAtLoginServiceStatus { get }
    func register() throws
    func unregister() throws
}

@MainActor
public final class MainAppLaunchAtLoginService: LaunchAtLoginService {
    public init() {}

    public var status: LaunchAtLoginServiceStatus {
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .notRegistered:
            return .notRegistered
        case .requiresApproval:
            return .requiresApproval
        case .notFound:
            return .notFound
        @unknown default:
            return .notRegistered
        }
    }

    public func register() throws {
        try SMAppService.mainApp.register()
    }

    public func unregister() throws {
        try SMAppService.mainApp.unregister()
    }
}

@MainActor
public final class LaunchAtLoginManager {
    private static let legacyLabel = "com.zeronit.app"

    private let service: LaunchAtLoginService
    private let bundleURL: URL
    private let legacyPlistURL: URL
    private let openLoginItemsSettings: () -> Void
    private let presentAlert: (String, String) -> Void

    public init(
        service: LaunchAtLoginService? = nil,
        bundleURL: URL? = nil,
        legacyPlistURL: URL? = nil,
        openLoginItemsSettings: (() -> Void)? = nil,
        presentAlert: ((String, String) -> Void)? = nil
    ) {
        self.service = service ?? MainAppLaunchAtLoginService()
        self.bundleURL = bundleURL ?? Bundle.main.bundleURL
        self.legacyPlistURL = legacyPlistURL ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(Self.legacyLabel).plist")
        self.openLoginItemsSettings = openLoginItemsSettings ?? {
            SMAppService.openSystemSettingsLoginItems()
        }
        self.presentAlert = presentAlert ?? { title, message in
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                let alert = NSAlert()
                alert.messageText = title
                alert.informativeText = message
                alert.addButton(withTitle: "OK")
                alert.runModal()
            }
        }
    }

    public var isEnabled: Bool {
        service.status == .enabled
    }

    public static func unsupportedInstallReason(for bundleURL: URL) -> String? {
        let path = bundleURL.standardizedFileURL.path
        if bundleURL.pathExtension.lowercased() != "app" {
            return "Launch at Login requires running ZeroNit from ZeroNit.app (for example in /Applications), not from a standalone command-line build."
        }
        if path.contains("/AppTranslocation/") {
            return "ZeroNit is running from a temporary macOS translocation folder. Move ZeroNit.app to /Applications and reopen it before enabling Launch at Login."
        }
        if path.hasPrefix("/Volumes/") {
            return "ZeroNit is running from a mounted disk image or external volume. Copy ZeroNit.app to /Applications and reopen it before enabling Launch at Login."
        }
        return nil
    }

    public func migrateLegacyLaunchAgentIfNeeded() {
        guard FileManager.default.fileExists(atPath: legacyPlistURL.path) else { return }

        if service.status == .enabled || service.status == .requiresApproval {
            removeLegacyPlist()
            return
        }

        guard Self.unsupportedInstallReason(for: bundleURL) == nil else { return }

        do {
            try service.register()
            removeLegacyPlist()
        } catch {
            if service.status == .requiresApproval {
                removeLegacyPlist()
                return
            }
            NSLog("ZeroNit: Failed to migrate legacy LaunchAgent to SMAppService: %@", error.localizedDescription)
        }
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) -> Bool {
        if enabled {
            return enable()
        } else {
            return disable()
        }
    }

    private func enable() -> Bool {
        if let reason = Self.unsupportedInstallReason(for: bundleURL) {
            presentAlert("Move ZeroNit to Applications", reason)
            return false
        }

        if service.status == .enabled {
            removeLegacyPlist()
            return true
        }

        if service.status == .requiresApproval {
            removeLegacyPlist()
            openLoginItemsSettings()
            return false
        }

        do {
            try service.register()
            removeLegacyPlist()

            if service.status == .requiresApproval {
                openLoginItemsSettings()
                return false
            }
            return service.status == .enabled
        } catch {
            if service.status == .requiresApproval {
                removeLegacyPlist()
                openLoginItemsSettings()
                return false
            }
            NSLog("ZeroNit: Failed to register Launch at Login via SMAppService: %@", error.localizedDescription)
            presentAlert(
                "Could Not Enable Launch at Login",
                "macOS could not register ZeroNit as a Login Item (\(error.localizedDescription)). Make sure ZeroNit.app is in /Applications and try again."
            )
            return false
        }
    }

    private func disable() -> Bool {
        removeLegacyPlist()

        guard service.status != .notRegistered else {
            return true
        }

        do {
            try service.unregister()
            return !isEnabled
        } catch {
            NSLog("ZeroNit: Failed to unregister Launch at Login via SMAppService: %@", error.localizedDescription)
            return false
        }
    }

    private func removeLegacyPlist() {
        try? FileManager.default.removeItem(at: legacyPlistURL)
    }
}
