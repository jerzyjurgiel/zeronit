import AppKit
import Foundation

@MainActor
public final class OLEDModeManager {
    public let store: StateStore
    public let settings: SystemSettingsControlling
    public let displayMonitor: DisplayMonitoring
    public let backdrop: BlackBackdropControlling

    public var onStateChanged: (() -> Void)?

    private var lastAutoTriggerState: Bool?
    private var manualOverrideActive: Bool = false

    public var isOLEDModeActive: Bool {
        store.state.isOLEDModeActive
    }

    public var preferences: OLEDPreferences {
        store.state.preferences
    }

    public var connectedDisplays: [DisplayDescriptor] {
        displayMonitor.currentDisplays()
    }

    public init(
        store: StateStore? = nil,
        settings: SystemSettingsControlling? = nil,
        displayMonitor: DisplayMonitoring? = nil,
        backdrop: BlackBackdropControlling? = nil
    ) {
        self.store = store ?? StateStore()
        self.settings = settings ?? SystemSettingsController()
        self.displayMonitor = displayMonitor ?? DisplayMonitor()
        self.backdrop = backdrop ?? BlackBackdropController()
    }

    public func start() {
        settings.suppressPermissionPrompts = false
        displayMonitor.onScreenParametersChanged = { [weak self] displays in
            self?.syncBackdrop(for: displays)
        }
        displayMonitor.onDisplaysChanged = { [weak self] displays in
            self?.handleDisplaysChanged(displays)
        }
        displayMonitor.start()

        handleDisplaysChanged(displayMonitor.currentDisplays())
    }

    public func stop() {
        displayMonitor.stop()
        settings.suppressPermissionPrompts = true
        if isOLEDModeActive {
            disableOLEDMode()
        } else {
            backdrop.hideAll()
        }
    }

    // MARK: - Manual Control

    public func toggleManual() {
        manualOverrideActive = true
        if isOLEDModeActive {
            disableOLEDMode()
        } else {
            enableOLEDMode()
        }
        onStateChanged?()
    }

    // MARK: - Preference Updates

    public func setAutoSwitch(_ enabled: Bool) {
        store.update { $0.preferences.autoSwitchOnExternalDisplay = enabled }
        manualOverrideActive = false
        if enabled {
            reconcileWithDisplays(displayMonitor.currentDisplays())
        }
        onStateChanged?()
    }

    public func setManageWallpaper(_ enabled: Bool) {
        let wasEnabled = preferences.manageWallpaper
        guard wasEnabled != enabled else { return }
        store.update { $0.preferences.manageWallpaper = enabled }

        syncBackdrop(for: displayMonitor.currentDisplays())
        onStateChanged?()
    }

    public func setBlackWallpaperExternalOnly(_ externalOnly: Bool) {
        let wasExternalOnly = preferences.blackWallpaperExternalOnly
        guard wasExternalOnly != externalOnly else { return }
        store.update { $0.preferences.blackWallpaperExternalOnly = externalOnly }

        syncBackdrop(for: displayMonitor.currentDisplays())
        onStateChanged?()
    }

    public func setManageDockAutoHide(_ enabled: Bool) {
        let wasEnabled = preferences.manageDockAutoHide
        guard wasEnabled != enabled else { return }
        store.update { $0.preferences.manageDockAutoHide = enabled }

        if isOLEDModeActive {
            if enabled {
                let current = settings.getDockAutoHide()
                store.update { state in
                    if state.snapshot == nil { state.snapshot = PersistedSnapshot() }
                    state.snapshot?.previousDockAutoHide = current
                }
                settings.setDockAutoHide(true)
            } else if let prev = store.state.snapshot?.previousDockAutoHide {
                settings.setDockAutoHide(prev)
                store.update { $0.snapshot?.previousDockAutoHide = nil }
            }
        }
        onStateChanged?()
    }

    public func setManageMenuBarAutoHide(_ enabled: Bool) {
        let wasEnabled = preferences.manageMenuBarAutoHide
        guard wasEnabled != enabled else { return }
        store.update { $0.preferences.manageMenuBarAutoHide = enabled }

        if isOLEDModeActive {
            if enabled {
                let current = settings.getMenuBarAutoHide()
                let currentOption = settings.getMenuBarAutoHideOption()
                store.update { state in
                    if state.snapshot == nil { state.snapshot = PersistedSnapshot() }
                    state.snapshot?.previousMenuBarAutoHide = current
                    state.snapshot?.previousMenuBarAutoHideOption = currentOption
                }
                settings.setMenuBarAutoHide(true, controlCenterOption: 0)
            } else if let prev = store.state.snapshot?.previousMenuBarAutoHide {
                let prevOption = store.state.snapshot?.previousMenuBarAutoHideOption
                settings.setMenuBarAutoHide(prev, controlCenterOption: prevOption)
                store.update { state in
                    state.snapshot?.previousMenuBarAutoHide = nil
                    state.snapshot?.previousMenuBarAutoHideOption = nil
                }
            }
        }
        onStateChanged?()
    }

    public func setManageDesktopWidgets(_ enabled: Bool) {
        let wasEnabled = preferences.manageDesktopWidgets
        guard wasEnabled != enabled else { return }
        store.update { $0.preferences.manageDesktopWidgets = enabled }

        if isOLEDModeActive {
            if enabled {
                let current = settings.getDesktopWidgetsHidden()
                store.update { state in
                    if state.snapshot == nil { state.snapshot = PersistedSnapshot() }
                    state.snapshot?.previousStandardHideWidgets = current.standard
                    state.snapshot?.previousStageManagerHideWidgets = current.stageManager
                }
                settings.setDesktopWidgetsHidden(standard: true, stageManager: true)
            } else if let prevStd = store.state.snapshot?.previousStandardHideWidgets {
                let prevStage = store.state.snapshot?.previousStageManagerHideWidgets ?? false
                settings.setDesktopWidgetsHidden(standard: prevStd, stageManager: prevStage)
                store.update { state in
                    state.snapshot?.previousStandardHideWidgets = nil
                    state.snapshot?.previousStageManagerHideWidgets = nil
                }
            }
        }
        onStateChanged?()
    }

    public func setTriggerAllExternalDisplays(_ allExternal: Bool) {
        store.update { state in
            state.preferences.triggerAllExternalDisplays = allExternal
            if allExternal {
                state.preferences.selectedExternalDisplayKeys.removeAll()
            }
        }
        manualOverrideActive = false
        reconcileWithDisplays(displayMonitor.currentDisplays())
        onStateChanged?()
    }

    public func toggleSelectedExternalDisplay(key: String) {
        store.update { state in
            if state.preferences.triggerAllExternalDisplays {
                state.preferences.triggerAllExternalDisplays = false
                state.preferences.selectedExternalDisplayKeys = [key]
            } else if state.preferences.selectedExternalDisplayKeys.contains(key) {
                state.preferences.selectedExternalDisplayKeys.remove(key)
            } else {
                state.preferences.selectedExternalDisplayKeys.insert(key)
            }
        }
        manualOverrideActive = false
        reconcileWithDisplays(displayMonitor.currentDisplays())
        onStateChanged?()
    }

    // MARK: - Display Event Handling

    private func handleDisplaysChanged(_ displays: [DisplayDescriptor]) {
        rememberExternalDisplays(displays)
        reconcileWithDisplays(displays)
        onStateChanged?()
    }

    private func reconcileWithDisplays(_ displays: [DisplayDescriptor]) {
        let shouldTrigger = shouldTriggerAutoMode(for: displays)
        let triggerChanged = (lastAutoTriggerState != nil && lastAutoTriggerState != shouldTrigger)
        lastAutoTriggerState = shouldTrigger

        if triggerChanged {
            manualOverrideActive = false
        }

        guard preferences.autoSwitchOnExternalDisplay, !manualOverrideActive else {
            syncBackdrop(for: displays)
            return
        }

        if shouldTrigger {
            if !isOLEDModeActive {
                enableOLEDMode()
            } else {
                syncBackdrop(for: displays)
            }
        } else {
            if isOLEDModeActive {
                disableOLEDMode()
            } else {
                backdrop.hideAll()
            }
        }
    }

    // MARK: - Core Activation / Restoration

    private func enableOLEDMode() {
        let displays = displayMonitor.currentDisplays()
        let prefs = preferences

        var snapshot = store.state.snapshot ?? PersistedSnapshot()

        if prefs.manageDockAutoHide && snapshot.previousDockAutoHide == nil {
            snapshot.previousDockAutoHide = settings.getDockAutoHide()
        }
        if prefs.manageMenuBarAutoHide && snapshot.previousMenuBarAutoHide == nil {
            snapshot.previousMenuBarAutoHide = settings.getMenuBarAutoHide()
            snapshot.previousMenuBarAutoHideOption = settings.getMenuBarAutoHideOption()
        }
        if prefs.manageDesktopWidgets && snapshot.previousStandardHideWidgets == nil {
            let currentWidgets = settings.getDesktopWidgetsHidden()
            snapshot.previousStandardHideWidgets = currentWidgets.standard
            snapshot.previousStageManagerHideWidgets = currentWidgets.stageManager
        }

        // Persist backup BEFORE applying changes
        store.update { state in
            state.snapshot = snapshot
            state.isOLEDModeActive = true
        }

        syncBackdrop(for: displays)

        if prefs.manageDockAutoHide {
            settings.setDockAutoHide(true)
        }
        if prefs.manageMenuBarAutoHide {
            settings.setMenuBarAutoHide(true, controlCenterOption: 0)
        }
        if prefs.manageDesktopWidgets {
            settings.setDesktopWidgetsHidden(standard: true, stageManager: true)
        }
    }

    private func disableOLEDMode() {
        let snapshot = store.state.snapshot

        backdrop.hideAll()

        if let prevDock = snapshot?.previousDockAutoHide {
            settings.setDockAutoHide(prevDock)
        }

        if let prevMenuBar = snapshot?.previousMenuBarAutoHide {
            settings.setMenuBarAutoHide(prevMenuBar, controlCenterOption: snapshot?.previousMenuBarAutoHideOption)
        }

        if let prevStdWidgets = snapshot?.previousStandardHideWidgets {
            let prevStageWidgets = snapshot?.previousStageManagerHideWidgets ?? false
            settings.setDesktopWidgetsHidden(standard: prevStdWidgets, stageManager: prevStageWidgets)
        }

        store.update { state in
            state.isOLEDModeActive = false
            state.snapshot = nil
        }
    }

    // MARK: - Helpers

    private func syncBackdrop(for displays: [DisplayDescriptor]) {
        if isOLEDModeActive && preferences.manageWallpaper {
            backdrop.show(on: targetDisplays(from: displays))
        } else {
            backdrop.hideAll()
        }
    }

    private func shouldTriggerAutoMode(for displays: [DisplayDescriptor]) -> Bool {
        let externals = displays.filter { !$0.isBuiltin }
        guard !externals.isEmpty else { return false }

        if preferences.triggerAllExternalDisplays {
            return true
        }
        return externals.contains { preferences.selectedExternalDisplayKeys.contains($0.key) }
    }

    private func targetDisplays(from displays: [DisplayDescriptor]) -> [DisplayDescriptor] {
        if preferences.blackWallpaperExternalOnly {
            let externals = displays.filter { !$0.isBuiltin }
            // If manually toggled on with no external displays attached, fall back to all displays
            return externals.isEmpty ? displays : externals
        }
        return displays
    }

    private func rememberExternalDisplays(_ displays: [DisplayDescriptor]) {
        let externals = displays.filter { !$0.isBuiltin }
        guard !externals.isEmpty else { return }
        store.update { state in
            for d in externals {
                state.knownExternalDisplays[d.key] = d.name
            }
        }
    }
}
