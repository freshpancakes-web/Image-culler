import XCTest
@testable import CullerCore

final class PreviewRendererTests: XCTestCase {
    private let renderer = ImageIOPreviewRenderer()

    private func checkRaw(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let photo = try fixturePhoto(name)
        let start = Date()
        let result = try renderer.render(photo, maxPixel: 1600, thumbPixel: 320)
        let ms = Int(Date().timeIntervalSince(start) * 1000)
        print("render \(name): preview \(result.preview.width)x\(result.preview.height) in \(ms) ms")
        XCTAssertEqual(longSide(result.preview), min(1600, nativeLongSide(photo.url)), name, file: file, line: line)
        XCTAssertEqual(longSide(result.thumbnail), 320, name, file: file, line: line)
    }

    func testNEF() throws { try checkRaw("sample.NEF") }
    func testCR2() throws { try checkRaw("sample.CR2") }
    func testCR3() throws { try checkRaw("sample.CR3") }
    func testARW() throws { try checkRaw("sample.ARW") }
    func testRAF() throws { try checkRaw("sample.RAF") }

    func testOrientation6JPEGIsUpright() throws {
        let result = try renderer.render(try fixturePhoto("portrait-orientation6.jpg"), maxPixel: 1600, thumbPixel: 320)
        XCTAssertGreaterThan(result.preview.height, result.preview.width)
        XCTAssertEqual(result.preview.height, 600)
        XCTAssertGreaterThan(result.thumbnail.height, result.thumbnail.width)
    }

    func testCorruptRawThrowsUnreadable() throws {
        XCTAssertThrowsError(try renderer.render(try fixturePhoto("corrupt.NEF"), maxPixel: 1600, thumbPixel: 320)) { error in
            guard case PreviewError.unreadable = error else { return XCTFail("wrong error \(error)") }
        }
    }

    func testEncodeJPEGMakesReadableJPEG() throws {
        let data = try encodeJPEG(solidImage())
        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8])
        let src = CGImageSourceCreateWithData(data as CFData, nil)!
        XCTAssertEqual(CGImageSourceCreateImageAtIndex(src, 0, nil)?.width, 64)
    }
}
