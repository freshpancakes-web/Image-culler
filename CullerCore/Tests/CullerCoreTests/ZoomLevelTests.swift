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
        XCTAssertEqual(ladder.zoomIn(from: 0.5), .full)
        XCTAssertEqual(ladder.zoomIn(from: 1), .double)
        XCTAssertNil(ladder.zoomIn(from: 2), "already at the biggest level: stays")
    }

    func testZoomOutStepsDownToFit() {
        XCTAssertEqual(ladder.zoomOut(from: 2), .full)
        XCTAssertEqual(ladder.zoomOut(from: 1), .half)
        XCTAssertNil(ladder.zoomOut(from: 0.5), "below the smallest level is fit")
        XCTAssertNil(ladder.zoomOut(from: nil))
    }

    func testZoomOutFromALevelThatIsNoLongerUsefulGoesToTheNextSmallerUsefulOne() {
        // e.g. at 1:4 and the info panel made fit smaller... or larger: 1:4 vanished.
        XCTAssertNil(ladder.zoomOut(from: 0.25))
        XCTAssertEqual(ladder.zoomIn(from: 0.25), .half)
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

    // MARK: Pinch (free scale) and in-between scales

    func testPlusAndMinusFromAnInBetweenScaleGoToTheNextFixedLevel() {
        XCTAssertEqual(ladder.zoomIn(from: 0.73), .full)
        XCTAssertEqual(ladder.zoomOut(from: 0.73), .half)
        XCTAssertEqual(ladder.zoomIn(from: 1.4), .double)
        XCTAssertEqual(ladder.zoomOut(from: 1.4), .full)
        XCTAssertEqual(ladder.zoomOut(from: 3.1), .double, "above 2:1 after a pinch")
        XCTAssertNil(ladder.zoomIn(from: 3.1), "+ never zooms out")
        XCTAssertNil(ladder.zoomOut(from: 0.48), "just above fit, below 1:2: back to fit")
    }

    func testPinchScalesFreelyBetweenFitAndFourToOne() {
        // From fit (0.45), fingers apart by 10%: 0.495.
        XCTAssertEqual(ladder.pinched(from: nil, by: 0.1) ?? 0, 0.495, accuracy: 0.0001)
        XCTAssertEqual(ladder.pinched(from: 0.73, by: 0.1) ?? 0, 0.803, accuracy: 0.0001)
        XCTAssertEqual(ladder.pinched(from: 3.9, by: 0.5) ?? 0, 4, accuracy: 0.0001, "never past 4:1")
        XCTAssertEqual(ZoomLadder.maxScale, 4)
    }

    func testPinchingInBelowFitGoesBackToFit() {
        XCTAssertNil(ladder.pinched(from: 0.5, by: -0.2))
        XCTAssertNil(ladder.pinched(from: nil, by: -0.1), "already at fit")
        XCTAssertNil(ladder.pinched(from: nil, by: 0), "no movement, stays at fit")
    }

    func testTinyPhotosStillPinchFromFit() {
        // A photo enlarged to fit at 1.6 can still be pinched up to 4:1.
        XCTAssertEqual(ZoomLadder(fitScale: 1.6).pinched(from: nil, by: 0.5) ?? 0, 2.4, accuracy: 0.0001)
    }

    func testLabelShowsTheLevelNameOrAPercentage() {
        XCTAssertEqual(ZoomLevel.label(forScale: 1), "1:1")
        XCTAssertEqual(ZoomLevel.label(forScale: 0.5), "1:2")
        XCTAssertEqual(ZoomLevel.label(forScale: 2), "2:1")
        XCTAssertEqual(ZoomLevel.label(forScale: 0.7312), "73%")
        XCTAssertEqual(ZoomLevel.label(forScale: 1.004), "100%", "close to 1:1 but not exactly on it")
        XCTAssertEqual(ZoomLevel.label(forScale: 4), "400%")
        XCTAssertEqual(ZoomLevel(scale: 1), .full)
        XCTAssertNil(ZoomLevel(scale: 0.99))
    }

    func testPinchKeepsThePointUnderTheFingers() {
        // Pinch centred at (300, 200), photo origin (-1000, -500), 10% bigger.
        let anchor = CGPoint(x: 300, y: 200)
        let new = ZoomNavigator.origin(keeping: anchor, from: CGPoint(x: -1000, y: -500), scaledBy: 1.1)
        // Photo point under the fingers: (1300, 700) → (1430, 770) after scaling; still at (300, 200).
        XCTAssertEqual(new.x + 1430, 300, accuracy: 0.001)
        XCTAssertEqual(new.y + 770, 200, accuracy: 0.001)
    }
}
