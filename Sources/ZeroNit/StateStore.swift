import Foundation

struct OLEDPreferences: Codable, Equatable {
    var autoSwitchOnExternalDisplay: Bool = true
    var manageWallpaper: Bool = true
    var blackWallpaperExternalOnly: Bool = false
    var manageDockAutoHide: Bool = true
    var manageMenuBarAutoHide: Bool = true
    var manageDesktopWidgets: Bool = true
    var triggerAllExternalDisplays: Bool = true
    var selectedExternalDisplayKeys: Set<String> = []

    init() {}

    init(from decoder: Decoder) throws {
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

struct PersistedSnapshot: Codable, Equatable {
    var previousDockAutoHide: Bool?
    var previousMenuBarAutoHide: Bool?
    var previousMenuBarAutoHideOption: Int?
    var previousStandardHideWidgets: Bool?
    var previousStageManagerHideWidgets: Bool?
}

struct PersistedState: Codable, Equatable {
    var isOLEDModeActive: Bool = false
    var snapshot: PersistedSnapshot?
    var knownExternalDisplays: [String: String] = [:]
    var preferences: OLEDPreferences = OLEDPreferences()
}

@MainActor
final class StateStore {
    let appSupportDirectory: URL
    let stateFileURL: URL

    private(set) var state: PersistedState

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.appSupportDirectory = base.appendingPathComponent("ZeroNit", isDirectory: true)
        self.stateFileURL = appSupportDirectory.appendingPathComponent("state.json")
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

    func load() {
        guard let data = try? Data(contentsOf: stateFileURL) else { return }
        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode(PersistedState.self, from: data) {
            state = decoded
        }
    }

    func update(_ mutate: (inout PersistedState) -> Void) {
        mutate(&state)
        save()
    }

    func save() {
        ensureDirectoryExists()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: stateFileURL, options: .atomic)
    }
}
