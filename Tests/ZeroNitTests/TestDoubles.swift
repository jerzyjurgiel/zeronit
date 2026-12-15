import CoreGraphics
import Foundation
import ZeroNitCore

@MainActor
final class FakeSystemSettingsController: SystemSettingsControlling {
    var suppressPermissionPrompts: Bool = false

    var dockAutoHide: Bool
    var menuBarAutoHide: Bool
    var menuBarAutoHideOption: Int?
    var standardHideWidgets: Bool
    var stageManagerHideWidgets: Bool

    private(set) var setDockCalls: [Bool] = []
    private(set) var setMenuBarCalls: [(enabled: Bool, option: Int?)] = []
    private(set) var setWidgetsCalls: [(standard: Bool, stageManager: Bool)] = []

    init(
        dockAutoHide: Bool = false,
        menuBarAutoHide: Bool = false,
        menuBarAutoHideOption: Int? = 2,
        standardHideWidgets: Bool = false,
        stageManagerHideWidgets: Bool = false
    ) {
        self.dockAutoHide = dockAutoHide
        self.menuBarAutoHide = menuBarAutoHide
        self.menuBarAutoHideOption = menuBarAutoHideOption
        self.standardHideWidgets = standardHideWidgets
        self.stageManagerHideWidgets = stageManagerHideWidgets
    }

    func getDockAutoHide() -> Bool {
        dockAutoHide
    }

    func setDockAutoHide(_ enabled: Bool) {
        dockAutoHide = enabled
        setDockCalls.append(enabled)
    }

    func getMenuBarAutoHide() -> Bool {
        menuBarAutoHide
    }

    func getMenuBarAutoHideOption() -> Int? {
        menuBarAutoHideOption
    }

    func setMenuBarAutoHide(_ enabled: Bool, controlCenterOption: Int?) {
        menuBarAutoHide = enabled
        menuBarAutoHideOption = controlCenterOption ?? (enabled ? 0 : 2)
        setMenuBarCalls.append((enabled, controlCenterOption))
    }

    func getDesktopWidgetsHidden() -> (standard: Bool, stageManager: Bool) {
        (standardHideWidgets, stageManagerHideWidgets)
    }

    func setDesktopWidgetsHidden(standard: Bool, stageManager: Bool) {
        standardHideWidgets = standard
        stageManagerHideWidgets = stageManager
        setWidgetsCalls.append((standard, stageManager))
    }
}

@MainActor
final class FakeDisplayMonitor: DisplayMonitoring {
    var onDisplaysChanged: (([DisplayDescriptor]) -> Void)?
    var onScreenParametersChanged: (([DisplayDescriptor]) -> Void)?

    var displays: [DisplayDescriptor]
    private(set) var startCount = 0
    private(set) var stopCount = 0

    init(displays: [DisplayDescriptor]) {
        self.displays = displays
    }

    func start() {
        startCount += 1
    }

    func stop() {
        stopCount += 1
    }

    func currentDisplays() -> [DisplayDescriptor] {
        displays
    }

    func simulateDisplaysChanged(_ newDisplays: [DisplayDescriptor]) {
        displays = newDisplays
        onDisplaysChanged?(newDisplays)
    }

    func simulateScreenParametersChanged(_ newDisplays: [DisplayDescriptor]) {
        displays = newDisplays
        onScreenParametersChanged?(newDisplays)
    }
}

@MainActor
final class FakeBackdropController: BlackBackdropControlling {
    private(set) var shownDisplays: [DisplayDescriptor] = []
    private(set) var hideAllCount = 0

    var isVisible: Bool {
        !shownDisplays.isEmpty
    }

    func show(on displays: [DisplayDescriptor]) {
        shownDisplays = displays
    }

    func hideAll() {
        shownDisplays = []
        hideAllCount += 1
    }
}

enum FakeSMAppServiceError: Error {
    case alreadyRegistered
    case launchDeniedByUser
    case invalidSignature
}

@MainActor
final class FakeLaunchAtLoginService: LaunchAtLoginService {
    var status: LaunchAtLoginServiceStatus
    var registerResultStatus: LaunchAtLoginServiceStatus = .enabled
    var throwOnRequiresApprovalResult = true
    var registerError: Error?
    var unregisterError: Error?

    private(set) var registerCount = 0
    private(set) var unregisterCount = 0

    init(status: LaunchAtLoginServiceStatus = .notRegistered) {
        self.status = status
    }

    func register() throws {
        registerCount += 1
        if status == .enabled {
            throw FakeSMAppServiceError.alreadyRegistered
        }
        if status == .requiresApproval {
            throw FakeSMAppServiceError.launchDeniedByUser
        }
        if let registerError {
            throw registerError
        }
        status = registerResultStatus
        if status == .requiresApproval && throwOnRequiresApprovalResult {
            throw FakeSMAppServiceError.launchDeniedByUser
        }
    }

    func unregister() throws {
        unregisterCount += 1
        if let unregisterError {
            throw unregisterError
        }
        status = .notRegistered
    }
}

enum TestFixtures {
    static let builtin = DisplayDescriptor(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        displayID: 1,
        key: "builtin",
        name: "Built-in Retina Display",
        isBuiltin: true
    )

    static let externalA = DisplayDescriptor(
        frame: CGRect(x: 1512, y: 0, width: 3840, height: 2160),
        displayID: 2,
        key: "ext:100:200:1",
        name: "LG OLED 42",
        isBuiltin: false
    )

    static let externalB = DisplayDescriptor(
        frame: CGRect(x: -2560, y: 0, width: 2560, height: 1440),
        displayID: 3,
        key: "ext:300:400:2",
        name: "Dell U2723QE",
        isBuiltin: false
    )

    static func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ZeroNitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
