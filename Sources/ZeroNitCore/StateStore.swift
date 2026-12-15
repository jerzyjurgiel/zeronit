import Foundation

public struct OLEDPreferences: Codable, Equatable {
    public var autoSwitchOnExternalDisplay: Bool = true
    public var manageWallpaper: Bool = true
    public var blackWallpaperExternalOnly: Bool = false
    public var manageDockAutoHide: Bool = true
    public var manageMenuBarAutoHide: Bool = true
    public var manageDesktopWidgets: Bool = true
    public var triggerAllExternalDisplays: Bool = true
    public var selectedExternalDisplayKeys: Set<String> = []

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoSwitchOnExternalDisplay = try c.decodeIfPresent(Bool.self, forKey: .autoSwitchOnExternalDisplay) ?? true
        manageWallpaper = try c.decodeIfPresent(Bool.self, forKey: .manageWallpaper) ?? true
        blackWallpaperExternalOnly = try c.decodeIfPresent(Bool.self, forKey: .blackWallpaperExternalOnly) ?? false
        manageDockAutoHide = try c.decodeIfPresent(Bool.self, forKey: .manageDockAutoHide) ?? true
        manageMenuBarAutoHide = try c.decodeIfPresent(Bool.self, forKey: .manageMenuBarAutoHide) ?? true
        manageDesktopWidgets = try c.decodeIfPresent(Bool.self, forKey: .manageDesktopWidgets) ?? true
        triggerAllExternalDisplays = try c.decodeIfPresent(Bool.self, forKey: .triggerAllExternalDisplays) ?? true
        selectedExternalDisplayKeys = try c.decodeIfPresent(Set<String>.self, forKey: .selectedExternalDisplayKeys) ?? []
    }
}

public struct PersistedSnapshot: Codable, Equatable {
    public var previousDockAutoHide: Bool?
    public var previousMenuBarAutoHide: Bool?
    public var previousMenuBarAutoHideOption: Int?
    public var previousStandardHideWidgets: Bool?
    public var previousStageManagerHideWidgets: Bool?

    public init(
        previousDockAutoHide: Bool? = nil,
        previousMenuBarAutoHide: Bool? = nil,
        previousMenuBarAutoHideOption: Int? = nil,
        previousStandardHideWidgets: Bool? = nil,
        previousStageManagerHideWidgets: Bool? = nil
    ) {
        self.previousDockAutoHide = previousDockAutoHide
        self.previousMenuBarAutoHide = previousMenuBarAutoHide
        self.previousMenuBarAutoHideOption = previousMenuBarAutoHideOption
        self.previousStandardHideWidgets = previousStandardHideWidgets
        self.previousStageManagerHideWidgets = previousStageManagerHideWidgets
    }
}

public struct PersistedState: Codable, Equatable {
    public var isOLEDModeActive: Bool = false
    public var snapshot: PersistedSnapshot?
    public var knownExternalDisplays: [String: String] = [:]
    public var preferences: OLEDPreferences = OLEDPreferences()

    public init(
        isOLEDModeActive: Bool = false,
        snapshot: PersistedSnapshot? = nil,
        knownExternalDisplays: [String: String] = [:],
        preferences: OLEDPreferences = OLEDPreferences()
    ) {
        self.isOLEDModeActive = isOLEDModeActive
        self.snapshot = snapshot
        self.knownExternalDisplays = knownExternalDisplays
        self.preferences = preferences
    }
}

@MainActor
public final class StateStore {
    public let appSupportDirectory: URL
    public let stateFileURL: URL

    public private(set) var state: PersistedState

    public init(appSupportDirectory: URL? = nil) {
        if let appSupportDirectory {
            self.appSupportDirectory = appSupportDirectory
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.appSupportDirectory = base.appendingPathComponent("ZeroNit", isDirectory: true)
        }
        self.stateFileURL = self.appSupportDirectory.appendingPathComponent("state.json")
        self.state = PersistedState()

        ensureDirectoryExists()
        load()
    }

    private func ensureDirectoryExists() {
        try? FileManager.default.createDirectory(
            at: appSupportDirectory,
            withIntermediateDirectories: true
        )
    }

    public func load() {
        guard let data = try? Data(contentsOf: stateFileURL) else { return }
        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode(PersistedState.self, from: data) {
            state = decoded
        }
    }

    public func update(_ mutate: (inout PersistedState) -> Void) {
        mutate(&state)
        save()
    }

    public func save() {
        ensureDirectoryExists()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: stateFileURL, options: .atomic)
    }
}
