import AppKit
import Foundation

public struct AppInfo: Equatable {
    public static let appName = "ZeroNit"
    public static let tagline = "OLED burn-in protection for macOS"
    public static let author = "Jerzy Jurgiel-Weyna"
    public static let githubDisplayURL = "github.com/jerzyjurgiel/zeronit"
    public static let githubURL = URL(string: "https://github.com/jerzyjurgiel/zeronit")!
    public static let copyright = "© 2026 Jerzy Jurgiel-Weyna · MIT License"

    public let shortVersion: String
    public let buildNumber: String?

    public static var current: AppInfo {
        AppInfo(infoDictionary: Bundle.main.infoDictionary)
    }

    public init(infoDictionary: [String: Any]?) {
        let rawVersion = (infoDictionary?["CFBundleShortVersionString"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let rawBuild = (infoDictionary?["CFBundleVersion"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        self.shortVersion = (rawVersion?.isEmpty == false) ? rawVersion! : "Dev"
        self.buildNumber = (rawBuild?.isEmpty == false) ? rawBuild : nil
    }

    public var formattedVersion: String {
        if let buildNumber {
            return "Version \(shortVersion) (\(buildNumber))"
        }
        return "Version \(shortVersion)"
    }

    public func creditsAttributedString() -> NSAttributedString {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.lineSpacing = 3

        let baseAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraphStyle
        ]

        let result = NSMutableAttributedString(
            string: "\(Self.tagline)\nCreated by \(Self.author)\n",
            attributes: baseAttributes
        )

        var linkAttributes = baseAttributes
        linkAttributes[.link] = Self.githubURL
        result.append(NSAttributedString(string: Self.githubDisplayURL, attributes: linkAttributes))

        return result
    }

    public func aboutPanelOptions(icon: NSImage? = nil) -> [NSApplication.AboutPanelOptionKey: Any] {
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: Self.appName,
            .applicationVersion: shortVersion,
            .version: buildNumber ?? "",
            .credits: creditsAttributedString(),
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): Self.copyright
        ]
        if let icon {
            options[.applicationIcon] = icon
        }
        return options
    }
}
