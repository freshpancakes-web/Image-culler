import XCTest
@testable import CullerCore

final class AppSettingsTests: XCTestCase {
    func testSettingsRoundTrip() throws {
        let suite = "culler-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = AppSettings(defaults: defaults)
        XCTAssertNil(settings.copyFolder)
        XCTAssertNil(settings.lastFolder)
        XCTAssertEqual(settings.formatFilter, FormatFilter())

        settings.copyFolder = URL(fileURLWithPath: "/Users/alan/Keepers")
        settings.lastFolder = URL(fileURLWithPath: "/Volumes/CARD/DCIM/100NIKON")
        settings.formatFilter = FormatFilter(hidden: ["JPG", "CR3"])

        let reloaded = AppSettings(defaults: UserDefaults(suiteName: suite)!)
        XCTAssertEqual(reloaded.copyFolder?.path, "/Users/alan/Keepers")
        XCTAssertEqual(reloaded.lastFolder?.path, "/Volumes/CARD/DCIM/100NIKON")
        XCTAssertEqual(reloaded.formatFilter, FormatFilter(hidden: ["JPG", "CR3"]))

        reloaded.copyFolder = nil
        XCTAssertNil(AppSettings(defaults: defaults).copyFolder)
    }

    func testPhotoInfoPanelIsRemembered() {
        let suite = "culler-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(AppSettings(defaults: defaults).showInfo, "hidden until I is pressed")
        AppSettings(defaults: defaults).showInfo = true
        XCTAssertTrue(AppSettings(defaults: UserDefaults(suiteName: suite)!).showInfo)
    }
}
