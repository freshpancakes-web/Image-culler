import XCTest
@testable import CullerCore

final class PhotoSequenceTests: XCTestCase {
    func testNextAndPreviousClampAtEnds() {
        var seq = PhotoSequence(count: 3, index: 2)
        seq.apply(.next)
        XCTAssertEqual(seq.index, 2)
        seq.apply(.previous); seq.apply(.previous); seq.apply(.previous)
        XCTAssertEqual(seq.index, 0)
    }

    func testFirstAndLast() {
        var seq = PhotoSequence(count: 10, index: 4)
        seq.apply(.last)
        XCTAssertEqual(seq.index, 9)
        seq.apply(.first)
        XCTAssertEqual(seq.index, 0)
    }

    func testPrefetchWindow() {
        XCTAssertEqual(PhotoSequence(count: 10, index: 0).prefetchIndices(), [1, 2, 3, 4, 5])
        XCTAssertEqual(PhotoSequence(count: 10, index: 9).prefetchIndices(), [8, 7])
        XCTAssertEqual(PhotoSequence(count: 10, index: 5).prefetchIndices(), [6, 7, 8, 9, 4, 3])
    }

    func testEmptySequenceIsSafe() {
        var seq = PhotoSequence(count: 0)
        XCTAssertTrue(seq.isEmpty)
        seq.apply(.next); seq.apply(.previous); seq.apply(.last); seq.apply(.first)
        XCTAssertEqual(seq.prefetchIndices(), [])
        XCTAssertEqual(seq.positionText, "0 / 0")
    }

    func testPositionText() {
        XCTAssertEqual(PhotoSequence(count: 500, index: 36).positionText, "37 / 500")
    }

    func testStartIndexIsClamped() {
        XCTAssertEqual(PhotoSequence(count: 3, index: 7).index, 2)
    }
}
