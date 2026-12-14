import Foundation

/// Makes a fresh temporary directory for a test.
func makeTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("CullerTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

/// Writes `bytes` bytes of filler data to `name` inside `dir`.
@discardableResult
func makeFile(_ name: String, in dir: URL, bytes: Int = 10, fill: UInt8 = 7) throws -> URL {
    let url = dir.appendingPathComponent(name)
    try Data(repeating: fill, count: bytes).write(to: url)
    return url
}

/// URL of a file in the test Fixtures folder.
func fixture(_ name: String) -> URL {
    Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent(name)
}

/// A PhotoFile for a fixture.
func fixturePhoto(_ name: String) throws -> PhotoFile {
    try PhotoFile(url: fixture(name))
}

import CoreGraphics
import ImageIO
@testable import CullerCore

/// Long side of the image as ImageIO reports it (full sensor size for RAW).
func nativeLongSide(_ url: URL) -> Int {
    let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as! [CFString: Any]
    return max(props[kCGImagePropertyPixelWidth] as! Int, props[kCGImagePropertyPixelHeight] as! Int)
}

func longSide(_ image: CGImage) -> Int { max(image.width, image.height) }

/// A plain test image.
func solidImage(width: Int = 64, height: Int = 48) -> CGImage {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()!
}
