import XCTest
import ZeroNitCore

@MainActor
final class OLEDModeManagerTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() async throws {
        try await super.setUp()
        tempDir = try TestFixtures.makeTempDirectory()
    }

    override func tearDown() async throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try await super.tearDown()
    }

    // MARK: - Quit / Stop Restoration

    func testStopRestoresSettingsAndClearsStateWhenActive() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController(
            dockAutoHide: false,
            menuBarAutoHide: false,
            menuBarAutoHideOption: 3,
            standardHideWidgets: false,
            stageManagerHideWidgets: true
        )
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()

        XCTAssertTrue(manager.isOLEDModeActive)
        XCTAssertTrue(settings.dockAutoHide)
        XCTAssertTrue(settings.menuBarAutoHide)
        XCTAssertEqual(settings.menuBarAutoHideOption, 0)
        XCTAssertTrue(settings.standardHideWidgets)
        XCTAssertTrue(settings.stageManagerHideWidgets)
        XCTAssertTrue(backdrop.isVisible)

        manager.stop()

        XCTAssertEqual(monitor.stopCount, 1)
        XCTAssertTrue(settings.suppressPermissionPrompts)
        XCTAssertFalse(manager.isOLEDModeActive)
        XCTAssertNil(store.state.snapshot)
        XCTAssertFalse(backdrop.isVisible)
        XCTAssertFalse(settings.dockAutoHide)
        XCTAssertFalse(settings.menuBarAutoHide)
        XCTAssertEqual(settings.menuBarAutoHideOption, 3)
        XCTAssertFalse(settings.standardHideWidgets)
        XCTAssertTrue(settings.stageManagerHideWidgets)

        // Verify persisted state on disk is also clean
        let reloadedStore = StateStore(appSupportDirectory: tempDir)
        XCTAssertFalse(reloadedStore.state.isOLEDModeActive)
        XCTAssertNil(reloadedStore.state.snapshot)
    }

    func testStopRestoresSettingsWhenManuallyEnabledWithAutoSwitchOff() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController(
            dockAutoHide: false,
            menuBarAutoHide: false,
            menuBarAutoHideOption: 2,
            standardHideWidgets: false,
            stageManagerHideWidgets: false
        )
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        manager.setAutoSwitch(false)
        manager.toggleManual()

        XCTAssertTrue(manager.isOLEDModeActive)

        manager.stop()

        XCTAssertFalse(manager.isOLEDModeActive)
        XCTAssertNil(store.state.snapshot)
        XCTAssertFalse(backdrop.isVisible)
        XCTAssertFalse(settings.dockAutoHide)
        XCTAssertFalse(settings.menuBarAutoHide)
        XCTAssertEqual(settings.menuBarAutoHideOption, 2)
        XCTAssertFalse(settings.standardHideWidgets)
        XCTAssertFalse(settings.stageManagerHideWidgets)
    }

    func testStopWhenInactiveDoesNotMutateUserSettings() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        manager.stop()

        XCTAssertTrue(settings.setDockCalls.isEmpty)
        XCTAssertTrue(settings.setMenuBarCalls.isEmpty)
        XCTAssertTrue(settings.setWidgetsCalls.isEmpty)
        XCTAssertFalse(backdrop.isVisible)
    }

    // MARK: - Crash Recovery

    func testCrashRecoveryWithAutoSwitchOffKeepsOLEDModeActiveAndPreservesSnapshot() {
        let firstStore = StateStore(appSupportDirectory: tempDir)
        let firstSettings = FakeSystemSettingsController(
            dockAutoHide: false,
            menuBarAutoHide: false,
            menuBarAutoHideOption: 3,
            standardHideWidgets: false,
            stageManagerHideWidgets: false
        )
        let firstMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let firstBackdrop = FakeBackdropController()

        let firstManager = OLEDModeManager(
            store: firstStore,
            settings: firstSettings,
            displayMonitor: firstMonitor,
            backdrop: firstBackdrop
        )
        firstManager.start()
        firstManager.setAutoSwitch(false)
        firstManager.toggleManual()

        XCTAssertTrue(firstManager.isOLEDModeActive)

        // Simulate crash: do NOT call stop(). Relaunch with persisted store.
        let relaunchedStore = StateStore(appSupportDirectory: tempDir)
        let relaunchedSettings = FakeSystemSettingsController(
            dockAutoHide: true,
            menuBarAutoHide: true,
            menuBarAutoHideOption: 0,
            standardHideWidgets: true,
            stageManagerHideWidgets: true
        )
        let relaunchedMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let relaunchedBackdrop = FakeBackdropController()

        let relaunchedManager = OLEDModeManager(
            store: relaunchedStore,
            settings: relaunchedSettings,
            displayMonitor: relaunchedMonitor,
            backdrop: relaunchedBackdrop
        )
        relaunchedManager.start()

        // OLED Mode should stay active with backdrop restored and snapshot preserved
        XCTAssertTrue(relaunchedManager.isOLEDModeActive)
        XCTAssertTrue(relaunchedBackdrop.isVisible)
        XCTAssertNotNil(relaunchedStore.state.snapshot)

        // Later quitting or turning off restores the pre-crash settings
        relaunchedManager.stop()
        XCTAssertFalse(relaunchedManager.isOLEDModeActive)
        XCTAssertFalse(relaunchedSettings.dockAutoHide)
        XCTAssertFalse(relaunchedSettings.menuBarAutoHide)
        XCTAssertEqual(relaunchedSettings.menuBarAutoHideOption, 3)
        XCTAssertFalse(relaunchedSettings.standardHideWidgets)
        XCTAssertFalse(relaunchedSettings.stageManagerHideWidgets)
    }

    func testCrashRecoveryWithAutoSwitchOnAndTriggerStillConnectedKeepsOLEDModeActive() {
        let firstStore = StateStore(appSupportDirectory: tempDir)
        let firstSettings = FakeSystemSettingsController()
        let firstMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let firstBackdrop = FakeBackdropController()

        let firstManager = OLEDModeManager(
            store: firstStore,
            settings: firstSettings,
            displayMonitor: firstMonitor,
            backdrop: firstBackdrop
        )
        firstManager.start()
        XCTAssertTrue(firstManager.isOLEDModeActive)

        // Simulate crash with external display still plugged in
        let relaunchedStore = StateStore(appSupportDirectory: tempDir)
        let relaunchedSettings = FakeSystemSettingsController(
            dockAutoHide: true,
            menuBarAutoHide: true,
            menuBarAutoHideOption: 0,
            standardHideWidgets: true,
            stageManagerHideWidgets: true
        )
        let relaunchedMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let relaunchedBackdrop = FakeBackdropController()

        let relaunchedManager = OLEDModeManager(
            store: relaunchedStore,
            settings: relaunchedSettings,
            displayMonitor: relaunchedMonitor,
            backdrop: relaunchedBackdrop
        )
        relaunchedManager.start()

        XCTAssertTrue(relaunchedManager.isOLEDModeActive)
        XCTAssertTrue(relaunchedBackdrop.isVisible)
        XCTAssertEqual(relaunchedStore.state.snapshot?.previousDockAutoHide, false)
    }

    func testCrashRecoveryWithAutoSwitchOnAndDisplayUnpluggedRestoresSettings() {
        let firstStore = StateStore(appSupportDirectory: tempDir)
        let firstSettings = FakeSystemSettingsController(
            dockAutoHide: false,
            menuBarAutoHide: false,
            menuBarAutoHideOption: 2,
            standardHideWidgets: false,
            stageManagerHideWidgets: false
        )
        let firstMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let firstBackdrop = FakeBackdropController()

        let firstManager = OLEDModeManager(
            store: firstStore,
            settings: firstSettings,
            displayMonitor: firstMonitor,
            backdrop: firstBackdrop
        )
        firstManager.start()
        XCTAssertTrue(firstManager.isOLEDModeActive)

        // Simulate crash, then relaunch after unplugging external monitor
        let relaunchedStore = StateStore(appSupportDirectory: tempDir)
        let relaunchedSettings = FakeSystemSettingsController(
            dockAutoHide: true,
            menuBarAutoHide: true,
            menuBarAutoHideOption: 0,
            standardHideWidgets: true,
            stageManagerHideWidgets: true
        )
        let relaunchedMonitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let relaunchedBackdrop = FakeBackdropController()

        let relaunchedManager = OLEDModeManager(
            store: relaunchedStore,
            settings: relaunchedSettings,
            displayMonitor: relaunchedMonitor,
            backdrop: relaunchedBackdrop
        )
        relaunchedManager.start()

        XCTAssertFalse(relaunchedManager.isOLEDModeActive)
        XCTAssertNil(relaunchedStore.state.snapshot)
        XCTAssertFalse(relaunchedBackdrop.isVisible)
        XCTAssertFalse(relaunchedSettings.dockAutoHide)
        XCTAssertFalse(relaunchedSettings.menuBarAutoHide)
        XCTAssertEqual(relaunchedSettings.menuBarAutoHideOption, 2)
        XCTAssertFalse(relaunchedSettings.standardHideWidgets)
        XCTAssertFalse(relaunchedSettings.stageManagerHideWidgets)
    }

    // MARK: - Trigger Display Selection

    func testPinThenAnyThenPinSameDisplayKeepsDisplayPinnedAndOLEDActive() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        XCTAssertTrue(manager.isOLEDModeActive)

        // 1. Pin display A
        manager.toggleSelectedExternalDisplay(key: TestFixtures.externalA.key)
        XCTAssertFalse(manager.preferences.triggerAllExternalDisplays)
        XCTAssertEqual(manager.preferences.selectedExternalDisplayKeys, [TestFixtures.externalA.key])
        XCTAssertTrue(manager.isOLEDModeActive)

        // 2. Switch to Any External Display
        manager.setTriggerAllExternalDisplays(true)
        XCTAssertTrue(manager.preferences.triggerAllExternalDisplays)
        XCTAssertTrue(manager.preferences.selectedExternalDisplayKeys.isEmpty)
        XCTAssertTrue(manager.isOLEDModeActive)

        // 3. Click display A again to pin it
        manager.toggleSelectedExternalDisplay(key: TestFixtures.externalA.key)
        XCTAssertFalse(manager.preferences.triggerAllExternalDisplays)
        XCTAssertEqual(manager.preferences.selectedExternalDisplayKeys, [TestFixtures.externalA.key])
        XCTAssertTrue(manager.isOLEDModeActive)
    }

    func testLegacyStaleSelectionWithAnyEnabledPinsOnlyClickedDisplay() {
        let store = StateStore(appSupportDirectory: tempDir)
        store.update { state in
            state.preferences.triggerAllExternalDisplays = true
            state.preferences.selectedExternalDisplayKeys = [TestFixtures.externalA.key, TestFixtures.externalB.key]
        }

        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        XCTAssertTrue(manager.isOLEDModeActive)

        // Clicking A while "Any" is active should select ONLY A (not unpin A and not leak B)
        manager.toggleSelectedExternalDisplay(key: TestFixtures.externalA.key)
        XCTAssertFalse(manager.preferences.triggerAllExternalDisplays)
        XCTAssertEqual(manager.preferences.selectedExternalDisplayKeys, [TestFixtures.externalA.key])
        XCTAssertTrue(manager.isOLEDModeActive)
    }

    func testUncheckingLastPinnedDisplayRemainsExplicitlyEmpty() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()

        // Pin A
        manager.toggleSelectedExternalDisplay(key: TestFixtures.externalA.key)
        XCTAssertTrue(manager.isOLEDModeActive)

        // Explicitly uncheck A -> stays with no displays selected (does not auto-revert to Any)
        manager.toggleSelectedExternalDisplay(key: TestFixtures.externalA.key)
        XCTAssertFalse(manager.preferences.triggerAllExternalDisplays)
        XCTAssertTrue(manager.preferences.selectedExternalDisplayKeys.isEmpty)
        XCTAssertFalse(manager.isOLEDModeActive)
    }

    // MARK: - Display Events & Backdrop Targeting

    func testConnectAndDisconnectRestoresOriginalSettings() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController(
            dockAutoHide: false,
            menuBarAutoHide: false,
            menuBarAutoHideOption: 2,
            standardHideWidgets: false,
            stageManagerHideWidgets: false
        )
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        XCTAssertFalse(manager.isOLEDModeActive)

        monitor.simulateDisplaysChanged([TestFixtures.builtin, TestFixtures.externalA])
        XCTAssertTrue(manager.isOLEDModeActive)
        XCTAssertEqual(backdrop.shownDisplays.map(\.displayID), [TestFixtures.builtin.displayID, TestFixtures.externalA.displayID])

        monitor.simulateDisplaysChanged([TestFixtures.builtin])
        XCTAssertFalse(manager.isOLEDModeActive)
        XCTAssertFalse(backdrop.isVisible)
        XCTAssertFalse(settings.dockAutoHide)
        XCTAssertFalse(settings.menuBarAutoHide)
        XCTAssertEqual(settings.menuBarAutoHideOption, 2)
        XCTAssertFalse(settings.standardHideWidgets)
        XCTAssertFalse(settings.stageManagerHideWidgets)
    }

    func testBlackWallpaperExternalOnlyTargetsExternalDisplaysAndFallsBackWhenNone() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        manager.setBlackWallpaperExternalOnly(true)

        XCTAssertEqual(backdrop.shownDisplays.map(\.displayID), [TestFixtures.externalA.displayID])

        // Unplug external, then manually toggle OLED Mode on -> falls back to built-in
        monitor.simulateDisplaysChanged([TestFixtures.builtin])
        XCTAssertFalse(manager.isOLEDModeActive)

        manager.toggleManual()
        XCTAssertTrue(manager.isOLEDModeActive)
        XCTAssertEqual(backdrop.shownDisplays.map(\.displayID), [TestFixtures.builtin.displayID])
    }

    func testManualOverridePersistsUntilTriggerStateChanges() {
        let store = StateStore(appSupportDirectory: tempDir)
        let settings = FakeSystemSettingsController()
        let monitor = FakeDisplayMonitor(displays: [TestFixtures.builtin, TestFixtures.externalA])
        let backdrop = FakeBackdropController()

        let manager = OLEDModeManager(
            store: store,
            settings: settings,
            displayMonitor: monitor,
            backdrop: backdrop
        )
        manager.start()
        XCTAssertTrue(manager.isOLEDModeActive)

        // Manually turn off while external display is still connected
        manager.toggleManual()
        XCTAssertFalse(manager.isOLEDModeActive)

        // Same trigger state does not override user's manual off
        monitor.simulateDisplaysChanged([TestFixtures.builtin, TestFixtures.externalA])
        XCTAssertFalse(manager.isOLEDModeActive)

        // Unplug then replug resets manual override
        monitor.simulateDisplaysChanged([TestFixtures.builtin])
        monitor.simulateDisplaysChanged([TestFixtures.builtin, TestFixtures.externalA])
        XCTAssertTrue(manager.isOLEDModeActive)
    }
}
