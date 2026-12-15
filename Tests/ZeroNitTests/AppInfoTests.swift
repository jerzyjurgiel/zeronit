import AppKit
import XCTest
import ZeroNitCore

final class AppInfoTests: XCTestCase {
    func testBundledVersionAndBuildNumber() {
        let info = AppInfo(infoDictionary: [
            "CFBundleShortVersionString": "1.2.3",
            "CFBundleVersion": "42"
        ])

        XCTAssertEqual(info.shortVersion, "1.2.3")
        XCTAssertEqual(info.buildNumber, "42")
        XCTAssertEqual(info.formattedVersion, "Version 1.2.3 (42)")

        let options = info.aboutPanelOptions()
        XCTAssertEqual(options[.applicationName] as? String, "ZeroNit")
        XCTAssertEqual(options[.applicationVersion] as? String, "1.2.3")
        XCTAssertEqual(options[.version] as? String, "42")
        XCTAssertEqual(
            options[NSApplication.AboutPanelOptionKey(rawValue: "Copyright")] as? String,
            AppInfo.copyright
        )
    }

    func testUnbundledFallbackUsesDevVersion() {
        let info = AppInfo(infoDictionary: nil)

        XCTAssertEqual(info.shortVersion, "Dev")
        XCTAssertNil(info.buildNumber)
        XCTAssertEqual(info.formattedVersion, "Version Dev")

        let options = info.aboutPanelOptions()
        XCTAssertEqual(options[.applicationVersion] as? String, "Dev")
        XCTAssertEqual(options[.version] as? String, "")
    }

    func testWhitespaceOnlyValuesFallbackCleanly() {
        let info = AppInfo(infoDictionary: [
            "CFBundleShortVersionString": "   ",
            "CFBundleVersion": "\n"
        ])

        XCTAssertEqual(info.shortVersion, "Dev")
        XCTAssertNil(info.buildNumber)
    }

    func testCreditsContainAuthorAndClickableGitHubLink() {
        let info = AppInfo(infoDictionary: nil)
        let credits = info.creditsAttributedString()
        let fullString = credits.string as NSString

        XCTAssertTrue(credits.string.contains(AppInfo.author))
        XCTAssertTrue(credits.string.contains(AppInfo.githubDisplayURL))

        let linkRange = fullString.range(of: AppInfo.githubDisplayURL)
        XCTAssertNotEqual(linkRange.location, NSNotFound)

        let linkValue = credits.attribute(.link, at: linkRange.location, effectiveRange: nil) as? URL
        XCTAssertEqual(linkValue, AppInfo.githubURL)
    }
}
