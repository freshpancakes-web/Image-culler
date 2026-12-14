import XCTest
@testable import CullerCore

final class ZoomRendererTests: XCTestCase {
    private func check(_ name: String, file: StaticString = #filePath, line: UInt = #line) async throws {
        let photo = try fixturePhoto(name)
        let start = Date()
        let image = try await ZoomRenderer().fullResolution(for: photo)
        print("zoom \(name): \(image.width)x\(image.height) in \(Int(Date().timeIntervalSince(start) * 1000)) ms")
        XCTAssertEqual(longSide(image), nativeLongSide(photo.url), name, file: file, line: line)
    }

    func testNEF() async throws { try await check("sample.NEF") }
    func testCR2() async throws { try await check("sample.CR2") }
    func testCR3() async throws { try await check("sample.CR3") }
    func testARW() async throws { try await check("sample.ARW") }
    func testRAF() async throws { try await check("sample.RAF") }

    func testOrientation6JPEGIsUprightAtFullSize() async throws {
        let image = try await ZoomRenderer().fullResolution(for: try fixturePhoto("portrait-orientation6.jpg"))
        XCTAssertEqual(image.width, 400)
        XCTAssertEqual(image.height, 600)
    }

    func testCorruptThrows() async throws {
        do {
            _ = try await ZoomRenderer().fullResolution(for: try fixturePhoto("corrupt.NEF"))
            XCTFail("expected an error")
        } catch PreviewError.unreadable {
        }
    }

    func testRemembersRecentResults() async throws {
        let renderer = ZoomRenderer()
        let photo = try fixturePhoto("sample.NEF")
        let first = try await renderer.fullResolution(for: photo)
        let second = try await renderer.fullResolution(for: photo)
        XCTAssertTrue(first === second)
    }
}
