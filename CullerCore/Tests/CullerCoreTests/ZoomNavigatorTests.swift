import CoreGraphics
import XCTest
@testable import CullerCore

final class ZoomNavigatorTests: XCTestCase {
    /// A 6000×4000 photo at 100% on a 2880×1800 screen, with a 220-point navigator.
    private let nav = ZoomNavigator(imageSize: CGSize(width: 6000, height: 4000),
                                    viewport: CGSize(width: 2880, height: 1800),
                                    longSide: 220)

    private func assertEqual(_ a: CGRect, _ b: CGRect, accuracy: CGFloat = 0.01,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.minX, b.minX, accuracy: accuracy, "x", file: file, line: line)
        XCTAssertEqual(a.minY, b.minY, accuracy: accuracy, "y", file: file, line: line)
        XCTAssertEqual(a.width, b.width, accuracy: accuracy, "width", file: file, line: line)
        XCTAssertEqual(a.height, b.height, accuracy: accuracy, "height", file: file, line: line)
    }

    private func assertEqual(_ a: CGPoint, _ b: CGPoint, accuracy: CGFloat = 0.01,
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", file: file, line: line)
    }

    // MARK: Size

    func testNavigatorKeepsThePhotosShapeWithTheLongSideFixed() {
        XCTAssertEqual(nav.size, CGSize(width: 220, height: 147))
        let portrait = ZoomNavigator(imageSize: CGSize(width: 4000, height: 6000),
                                     viewport: CGSize(width: 2880, height: 1800), longSide: 220)
        XCTAssertEqual(portrait.size, CGSize(width: 147, height: 220))
    }

    // MARK: Clamping (same rules as the zoomed view)

    func testOriginIsClampedSoNoEmptySpaceShows() {
        assertEqual(nav.clamped(CGPoint(x: 500, y: 300)), .zero)
        assertEqual(nav.clamped(CGPoint(x: -99_999, y: -99_999)), CGPoint(x: -3120, y: -2200))
        assertEqual(nav.clamped(CGPoint(x: -1000, y: -700)), CGPoint(x: -1000, y: -700))
    }

    func testPhotoSmallerThanTheScreenIsCentredOnThatSide() {
        let wide = ZoomNavigator(imageSize: CGSize(width: 6000, height: 1000),
                                 viewport: CGSize(width: 2880, height: 1800), longSide: 220)
        let origin = wide.clamped(CGPoint(x: -100, y: -500))
        XCTAssertEqual(origin.x, -100, accuracy: 0.01)
        XCTAssertEqual(origin.y, 400, accuracy: 0.01)
    }

    // MARK: Visible part → red rectangle

    func testVisibleRectAtTopLeftCorner() {
        assertEqual(nav.visibleRect(origin: .zero), CGRect(x: 0, y: 0, width: 2880, height: 1800))
        let scale: CGFloat = 220.0 / 6000.0
        assertEqual(nav.navigatorRect(origin: .zero),
                    CGRect(x: 0, y: 0, width: 2880 * scale, height: 1800 * scale))
    }

    func testVisibleRectWhenCentred() {
        let centred = CGPoint(x: -(6000 - 2880) / 2, y: -(4000 - 1800) / 2)
        assertEqual(nav.visibleRect(origin: centred), CGRect(x: 1560, y: 1100, width: 2880, height: 1800))
        let red = nav.navigatorRect(origin: centred)
        XCTAssertEqual(red.midX, nav.size.width / 2, accuracy: 0.5)
        XCTAssertEqual(red.midY, nav.size.height / 2, accuracy: 0.5)
    }

    func testVisibleRectAtBottomRightCorner() {
        let red = nav.navigatorRect(origin: CGPoint(x: -3120, y: -2200))
        XCTAssertEqual(red.maxX, nav.size.width, accuracy: 0.5)
        XCTAssertEqual(red.maxY, nav.size.height, accuracy: 0.5)
    }

    func testRedRectangleCoversTheWholeSideWhenThePhotoIsSmallerThanTheScreen() {
        let wide = ZoomNavigator(imageSize: CGSize(width: 6000, height: 1000),
                                 viewport: CGSize(width: 2880, height: 1800), longSide: 220)
        let red = wide.navigatorRect(origin: wide.clamped(.zero))
        XCTAssertEqual(red.minY, 0, accuracy: 0.01)
        XCTAssertEqual(red.height, wide.size.height, accuracy: 0.5)
    }

    // MARK: Click / drag in the navigator → new view position

    func testClickInTheMiddleCentresTheView() {
        let middle = CGPoint(x: 3000 * nav.scale, y: 2000 * nav.scale)
        assertEqual(nav.origin(centeredOn: middle), CGPoint(x: -1560, y: -1100))
    }

    func testClickNearTheTopLeftCornerIsClamped() {
        assertEqual(nav.origin(centeredOn: CGPoint(x: 2, y: 2)), .zero)
    }

    func testClickNearTheBottomRightCornerIsClamped() {
        assertEqual(nav.origin(centeredOn: CGPoint(x: 219, y: 146)), CGPoint(x: -3120, y: -2200))
    }

    func testClickOutsideTheNavigatorIsClampedToo() {
        assertEqual(nav.origin(centeredOn: CGPoint(x: -50, y: 400)), CGPoint(x: 0, y: -2200))
    }

    func testCentringOnARedRectangleCentreGivesBackTheSameView() {
        let start = CGPoint(x: -1234, y: -567)
        let red = nav.navigatorRect(origin: start)
        assertEqual(nav.origin(centeredOn: CGPoint(x: red.midX, y: red.midY)), start, accuracy: 0.01)
    }

    func testMovingTheCentreByOneNavigatorPointMovesTheViewByTheScale() {
        let start = CGPoint(x: -1234, y: -567)
        let red = nav.navigatorRect(origin: start)
        let moved = nav.origin(centeredOn: CGPoint(x: red.midX + 10, y: red.midY - 5))
        let perPoint: CGFloat = 6000.0 / 220.0
        assertEqual(moved, CGPoint(x: start.x - 10 * perPoint, y: start.y + 5 * perPoint), accuracy: 0.01)
    }

    func testEmptySizesDoNotCrash() {
        let empty = ZoomNavigator(imageSize: .zero, viewport: CGSize(width: 100, height: 100), longSide: 220)
        XCTAssertEqual(empty.size, .zero)
        _ = empty.navigatorRect(origin: .zero)
        _ = empty.origin(centeredOn: CGPoint(x: 5, y: 5))
    }
}
