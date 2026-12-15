import XCTest
import ZeroNitCore

@MainActor
final class LaunchAtLoginManagerTests: XCTestCase {
    private var tempDir: URL!
    private var legacyPlistURL: URL!

    override func setUp() async throws {
        try await super.setUp()
        tempDir = try TestFixtures.makeTempDirectory()
        legacyPlistURL = tempDir.appendingPathComponent("com.zeronit.app.plist")
    }

    override func tearDown() async throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        try await super.tearDown()
    }

    func testEnableRegistersWithSMAppServiceAndRemovesLegacyPlist() throws {
        try Data("legacy".utf8).write(to: legacyPlistURL)
        let service = FakeLaunchAtLoginService(status: .notRegistered)
        var alerts: [(String, String)] = []

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Applications/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { alerts.append(($0, $1)) }
        )

        XCTAssertFalse(manager.isEnabled)
        XCTAssertTrue(manager.setEnabled(true))
        XCTAssertTrue(manager.isEnabled)
        XCTAssertEqual(service.registerCount, 1)
        XCTAssertTrue(alerts.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyPlistURL.path))
    }

    func testEnableRejectsMountedDMGPath() {
        let service = FakeLaunchAtLoginService(status: .notRegistered)
        var alerts: [(String, String)] = []

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Volumes/ZeroNit/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { alerts.append(($0, $1)) }
        )

        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(service.registerCount, 0)
        XCTAssertEqual(alerts.count, 1)
    }

    func testEnableRejectsAppTranslocationPath() {
        let service = FakeLaunchAtLoginService(status: .notRegistered)
        var alerts: [(String, String)] = []

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/private/var/folders/xx/abc/T/AppTranslocation/1234/d/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { alerts.append(($0, $1)) }
        )

        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertEqual(service.registerCount, 0)
        XCTAssertEqual(alerts.count, 1)
    }

    func testEnableRejectsCommandLineBinaryWithoutAppBundle() {
        let service = FakeLaunchAtLoginService(status: .notRegistered)
        var alerts: [(String, String)] = []

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Users/dev/oled-guard/.build/debug/ZeroNit"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { alerts.append(($0, $1)) }
        )

        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertEqual(service.registerCount, 0)
        XCTAssertEqual(alerts.count, 1)
    }

    func testEnableOpensLoginItemsSettingsWhenApprovalRequired() {
        let service = FakeLaunchAtLoginService(status: .notRegistered)
        service.registerResultStatus = .requiresApproval
        var openedSettingsCount = 0

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Applications/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: { openedSettingsCount += 1 },
            presentAlert: { _, _ in }
        )

        XCTAssertFalse(manager.setEnabled(true))
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(service.registerCount, 1)
        XCTAssertEqual(openedSettingsCount, 1)
    }

    func testDisableUnregistersAndRemovesLegacyPlist() throws {
        try Data("legacy".utf8).write(to: legacyPlistURL)
        let service = FakeLaunchAtLoginService(status: .enabled)

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Applications/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { _, _ in }
        )

        XCTAssertTrue(manager.isEnabled)
        XCTAssertTrue(manager.setEnabled(false))
        XCTAssertFalse(manager.isEnabled)
        XCTAssertEqual(service.unregisterCount, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyPlistURL.path))
    }

    func testMigrateLegacyLaunchAgentRegistersAndDeletesPlist() throws {
        try Data("legacy".utf8).write(to: legacyPlistURL)
        let service = FakeLaunchAtLoginService(status: .notRegistered)

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Applications/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { _, _ in }
        )

        manager.migrateLegacyLaunchAgentIfNeeded()

        XCTAssertEqual(service.registerCount, 1)
        XCTAssertTrue(manager.isEnabled)
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyPlistURL.path))
    }

    func testMigrateLegacyLaunchAgentRemovesPlistWithoutReRegisteringWhenAlreadyEnabled() throws {
        try Data("legacy".utf8).write(to: legacyPlistURL)
        let service = FakeLaunchAtLoginService(status: .enabled)

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Applications/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { _, _ in }
        )

        manager.migrateLegacyLaunchAgentIfNeeded()

        XCTAssertEqual(service.registerCount, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyPlistURL.path))
    }

    func testMigrateLegacyLaunchAgentSkipsEphemeralDMGLocation() throws {
        try Data("legacy".utf8).write(to: legacyPlistURL)
        let service = FakeLaunchAtLoginService(status: .notRegistered)

        let manager = LaunchAtLoginManager(
            service: service,
            bundleURL: URL(fileURLWithPath: "/Volumes/ZeroNit/ZeroNit.app"),
            legacyPlistURL: legacyPlistURL,
            openLoginItemsSettings: {},
            presentAlert: { _, _ in }
        )

        manager.migrateLegacyLaunchAgentIfNeeded()

        XCTAssertEqual(service.registerCount, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: legacyPlistURL.path))
    }
}
