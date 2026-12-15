import XCTest
import ZeroNitCore

@MainActor
final class StateStoreTests: XCTestCase {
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

    func testPersistenceRoundTrip() {
        let store = StateStore(appSupportDirectory: tempDir)
        store.update { state in
            state.isOLEDModeActive = true
            state.snapshot = PersistedSnapshot(
                previousDockAutoHide: false,
                previousMenuBarAutoHide: false,
                previousMenuBarAutoHideOption: 3,
                previousStandardHideWidgets: false,
                previousStageManagerHideWidgets: true
            )
            state.knownExternalDisplays["ext:1:2:3"] = "OLED Monitor"
            state.preferences.triggerAllExternalDisplays = false
            state.preferences.selectedExternalDisplayKeys = ["ext:1:2:3"]
        }

        let reloaded = StateStore(appSupportDirectory: tempDir)
        XCTAssertEqual(reloaded.state, store.state)
    }

    func testPartialPreferencesDecodeWithExpectedDefaults() throws {
        let stateFile = tempDir.appendingPathComponent("state.json")
        let partialJSON = """
        {
          "isOLEDModeActive": false,
          "knownExternalDisplays": {},
          "preferences": {
            "autoSwitchOnExternalDisplay": false
          }
        }
        """
        try Data(partialJSON.utf8).write(to: stateFile)

        let store = StateStore(appSupportDirectory: tempDir)
        XCTAssertFalse(store.state.preferences.autoSwitchOnExternalDisplay)
        XCTAssertTrue(store.state.preferences.manageWallpaper)
        XCTAssertFalse(store.state.preferences.blackWallpaperExternalOnly)
        XCTAssertTrue(store.state.preferences.manageDockAutoHide)
        XCTAssertTrue(store.state.preferences.manageMenuBarAutoHide)
        XCTAssertTrue(store.state.preferences.manageDesktopWidgets)
        XCTAssertTrue(store.state.preferences.triggerAllExternalDisplays)
        XCTAssertTrue(store.state.preferences.selectedExternalDisplayKeys.isEmpty)
    }
}
