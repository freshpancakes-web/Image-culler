import CoreGraphics
import XCTest
@testable import CullerCore

final class ZoomLevelTests: XCTestCase {
    func testLevelsAndLabels() {
        XCTAssertEqual(ZoomLevel.allCases, [.quarter, .half, .full, .double])
        XCTAssertEqual(ZoomLevel.allCases.map(\.label), ["1:4", "1:2", "1:1", "2:1"])
        XCTAssertEqual(ZoomLevel.allCases.map(\.scale), [0.25, 0.5, 1, 2])
    }

    // A 6000×4000 photo on a 2880×1800-pixel screen fits at 0.45.
    private let ladder = ZoomLadder(fitScale: 0.45)

    func testLevelsSmallerThanFitAreSkipped() {
        XCTAssertEqual(ladder.levels, [.half, .full, .double])
        XCTAssertEqual(ZoomLadder(fitScale: 0.2).levels, ZoomLevel.allCases)
        XCTAssertEqual(ZoomLadder(fitScale: 0.5).levels, [.full, .double], "1:2 would look the same as fit")
    }

    func testOneToOneAndTwoToOneStayForSmallPhotos() {
        // A photo smaller than the screen is enlarged to fit; 1:1 still shows its real pixels.
        XCTAssertEqual(ZoomLadder(fitScale: 1.6).levels, [.full, .double])
    }

    func testZoomInStepsUpFromFitAndStopsAtTwoToOne() {
        XCTAssertEqual(ladder.zoomIn(from: nil), .half)
        XCTAssertEqual(ladder.zoomIn(from: .half), .full)
        XCTAssertEqual(ladder.zoomIn(from: .full), .double)
        XCTAssertEqual(ladder.zoomIn(from: .double), .double)
    }

    func testZoomOutStepsDownToFit() {
        XCTAssertEqual(ladder.zoomOut(from: .double), .full)
        XCTAssertEqual(ladder.zoomOut(from: .full), .half)
        XCTAssertNil(ladder.zoomOut(from: .half), "below the smallest level is fit")
        XCTAssertNil(ladder.zoomOut(from: nil))
    }

    func testZoomOutFromALevelThatIsNoLongerUsefulGoesToTheNextSmallerUsefulOne() {
        // e.g. at 1:4 and the info panel made fit smaller... or larger: 1:4 vanished.
        XCTAssertNil(ladder.zoomOut(from: .quarter))
        XCTAssertEqual(ladder.zoomIn(from: .quarter), .half)
    }

    func testZWithThePreferredLevel() {
        XCTAssertEqual(ladder.target(preferred: .full), .full)
        XCTAssertEqual(ladder.target(preferred: .double), .double)
        XCTAssertEqual(ladder.target(preferred: .quarter), .half, "too small for this photo: the smallest useful level")
    }

    func testChangingLevelKeepsThePointInTheMiddleOfTheScreen() {
        // 1:1 → 2:1 on a 1440×900 view: the photo point at the centre stays at the centre.
        let viewCentre = CGPoint(x: 720, y: 450)
        let origin = CGPoint(x: -1000, y: -500)
        let new = ZoomNavigator.origin(keeping: viewCentre, from: origin, scaledBy: 2)
        // Photo point under the centre was (1720, 950) at 1:1 → (3440, 1900) at 2:1.
        XCTAssertEqual(new.x, 720 - 3440, accuracy: 0.01)
        XCTAssertEqual(new.y, 450 - 1900, accuracy: 0.01)
        let back = ZoomNavigator.origin(keeping: viewCentre, from: new, scaledBy: 0.5)
        XCTAssertEqual(back.x, origin.x, accuracy: 0.01)
        XCTAssertEqual(back.y, origin.y, accuracy: 0.01)
    }

    func testPreferredLevelIsRemembered() {
        let suite = "culler-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(AppSettings(defaults: defaults).zoomLevel, .full, "1:1 until changed")
        AppSettings(defaults: defaults).zoomLevel = .half
        XCTAssertEqual(AppSettings(defaults: UserDefaults(suiteName: suite)!).zoomLevel, .half)
    }
}
