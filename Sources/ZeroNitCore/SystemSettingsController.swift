import AppKit
import CoreGraphics
import Foundation
import notify

@MainActor
public protocol SystemSettingsControlling: AnyObject {
    var suppressPermissionPrompts: Bool { get set }

    func getDockAutoHide() -> Bool
    func setDockAutoHide(_ enabled: Bool)

    func getMenuBarAutoHide() -> Bool
    func getMenuBarAutoHideOption() -> Int?
    func setMenuBarAutoHide(_ enabled: Bool, controlCenterOption: Int?)

    func getDesktopWidgetsHidden() -> (standard: Bool, stageManager: Bool)
    func setDesktopWidgetsHidden(standard: Bool, stageManager: Bool)
}

@MainActor
public final class SystemSettingsController: SystemSettingsControlling {
    public var suppressPermissionPrompts: Bool = false

    private let appServicesHandle: UnsafeMutableRawPointer?
    private let skyLightHandle: UnsafeMutableRawPointer?

    private typealias CoreDockGetFn = @convention(c) () -> Bool
    private typealias CoreDockSetFn = @convention(c) (Bool) -> Void
    private typealias CGSMainConnFn = @convention(c) () -> Int32
    private typealias CGSSetMenuBarFn = @convention(c) (Int32, Int32) -> Int32

    private let coreDockGet: CoreDockGetFn?
    private let coreDockSet: CoreDockSetFn?
    private let cgsMainConn: CGSMainConnFn?
    private let cgsSetMenuBar: CGSSetMenuBarFn?
    private var didPromptAutomationPermission = false

    private let controlCenterDomain = "com.apple.controlcenter" as CFString
    private let windowManagerDomain = "com.apple.WindowManager" as CFString

    public init() {
        appServicesHandle = dlopen(
            "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
            RTLD_LAZY
        )
        skyLightHandle = dlopen(
            "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",
            RTLD_LAZY
        )

        if let h = appServicesHandle, let p = dlsym(h, "CoreDockGetAutoHideEnabled") {
            coreDockGet = unsafeBitCast(p, to: CoreDockGetFn.self)
        } else {
            coreDockGet = nil
        }

        if let h = appServicesHandle, let p = dlsym(h, "CoreDockSetAutoHideEnabled") {
            coreDockSet = unsafeBitCast(p, to: CoreDockSetFn.self)
        } else {
            coreDockSet = nil
        }

        if let h = skyLightHandle, let p = dlsym(h, "CGSMainConnectionID") {
            cgsMainConn = unsafeBitCast(p, to: CGSMainConnFn.self)
        } else {
            cgsMainConn = nil
        }

        if let h = skyLightHandle, let p = dlsym(h, "CGSSetMenuBarAutohideEnabled") {
            cgsSetMenuBar = unsafeBitCast(p, to: CGSSetMenuBarFn.self)
        } else {
            cgsSetMenuBar = nil
        }
    }

    // MARK: - Dock Auto-Hide

    public func getDockAutoHide() -> Bool {
        if let coreDockGet {
            return coreDockGet()
        }
        if let result = runAppleScript("tell application \"System Events\" to get autohide of dock preferences") {
            return result.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "true"
        }
        return false
    }

    public func setDockAutoHide(_ enabled: Bool) {
        if let coreDockSet {
            coreDockSet(enabled)
            if let coreDockGet, coreDockGet() == enabled {
                return
            }
        }
        let value = enabled ? "true" : "false"
        _ = runAppleScript("tell application \"System Events\" to set autohide of dock preferences to \(value)")
    }

    // MARK: - Menu Bar Auto-Hide

    public func getMenuBarAutoHide() -> Bool {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        if let value = CFPreferencesCopyAppValue("_HIHideMenuBar" as CFString, kCFPreferencesAnyApplication) {
            if let boolVal = value as? Bool { return boolVal }
            if let numVal = value as? NSNumber { return numVal.boolValue }
        }
        return false
    }

    public func getMenuBarAutoHideOption() -> Int? {
        CFPreferencesAppSynchronize(controlCenterDomain)
        if let value = CFPreferencesCopyAppValue("AutoHideMenuBarOption" as CFString, controlCenterDomain) as? NSNumber {
            return value.intValue
        }
        return nil
    }

    public func setMenuBarAutoHide(_ enabled: Bool, controlCenterOption: Int? = nil) {
        // Clear any stale ByHost override so AnyHost is authoritative
        CFPreferencesSetValue(
            "_HIHideMenuBar" as CFString,
            nil,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesCurrentHost
        )
        CFPreferencesSynchronize(
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesCurrentHost
        )

        // Write global _HIHideMenuBar (AnyHost, matching System Settings)
        CFPreferencesSetValue(
            "_HIHideMenuBar" as CFString,
            enabled ? kCFBooleanTrue : kCFBooleanFalse,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )

        // Sync Control Center's AutoHideMenuBarOption (0 = Always, 2 = In Full Screen Only, 3 = Never)
        let targetOption = controlCenterOption ?? (enabled ? 0 : 2)
        CFPreferencesSetValue(
            "AutoHideMenuBarOption" as CFString,
            NSNumber(value: targetOption),
            controlCenterDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(
            controlCenterDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )

        // Match Apple's ControlCenterSettings.appex sequence:
        // 1. CGSSetMenuBarAutohideEnabled
        if let cgsMainConn, let cgsSetMenuBar {
            _ = cgsSetMenuBar(cgsMainConn(), enabled ? 1 : 0)
        }

        // 2. Distributed notification to trigger immediate menu bar hiding/showing
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("AppleInterfaceMenuBarHidingChangedNotification"),
            object: nil,
            userInfo: nil,
            deliverImmediately: true
        )

        // 3. Also sync via System Events so Dock/HIToolbox/System Events stay consistent
        let value = enabled ? "true" : "false"
        _ = runAppleScript("tell application \"System Events\" to set autohide menu bar of dock preferences to \(value)")
    }

    // MARK: - Desktop Widgets

    public func getDesktopWidgetsHidden() -> (standard: Bool, stageManager: Bool) {
        CFPreferencesAppSynchronize(windowManagerDomain)
        let standard = readBoolPref(key: "StandardHideWidgets", domain: windowManagerDomain)
        let stageManager = readBoolPref(key: "StageManagerHideWidgets", domain: windowManagerDomain)
        return (standard, stageManager)
    }

    public func setDesktopWidgetsHidden(standard: Bool, stageManager: Bool) {
        CFPreferencesSetValue(
            "StandardHideWidgets" as CFString,
            NSNumber(value: standard ? 1 : 0),
            windowManagerDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSetValue(
            "StageManagerHideWidgets" as CFString,
            NSNumber(value: stageManager ? 1 : 0),
            windowManagerDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(
            windowManagerDomain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )

        // Notify WindowManager to refresh its layout controller immediately (no killall needed)
        notify_post("com.apple.ec.WindowManager.preferences")
    }

    private func readBoolPref(key: String, domain: CFString) -> Bool {
        guard let value = CFPreferencesCopyAppValue(key as CFString, domain) else {
            return false
        }
        if let boolVal = value as? Bool { return boolVal }
        if let numVal = value as? NSNumber { return numVal.boolValue }
        return false
    }

    // MARK: - AppleScript

    @discardableResult
    private func runAppleScript(_ source: String) -> String? {
        guard let script = NSAppleScript(source: source) else { return nil }
        var errorDict: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorDict)
        if let errorDict {
            NSLog("ZeroNit: AppleScript error: %@", errorDict)
            if let errorNumber = errorDict[NSAppleScript.errorNumber] as? Int, errorNumber == -1743 {
                promptForAutomationPermissionIfNeeded()
            }
            return nil
        }
        return descriptor.stringValue
    }

    private func promptForAutomationPermissionIfNeeded() {
        guard !suppressPermissionPrompts, !didPromptAutomationPermission else { return }
        didPromptAutomationPermission = true

        // Defer presenting the modal alert until after the current OLED Mode transition finishes
        // so its nested event loop cannot interleave display change callbacks mid-transition.
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.suppressPermissionPrompts else { return }
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Automation Permission Needed"
            alert.informativeText = "ZeroNit needs permission to control \"System Events\" to toggle Menu Bar auto-hide. Enable ZeroNit under System Settings → Privacy & Security → Automation."
            alert.addButton(withTitle: "Open Automation Settings")
            alert.addButton(withTitle: "Later")
            if alert.runModal() == .alertFirstButtonReturn,
               let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
