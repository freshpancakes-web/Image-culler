import ImageIO
import XCTest
@testable import CullerCore

final class PhotoInfoTests: XCTestCase {
    // MARK: Formatting

    func testShutterSpeed() {
        XCTAssertEqual(ExifFormat.shutter(0.004), "1/250 s")
        XCTAssertEqual(ExifFormat.shutter(0.0125), "1/80 s")
        XCTAssertEqual(ExifFormat.shutter(1.0 / 8000), "1/8000 s")
        XCTAssertEqual(ExifFormat.shutter(0.2), "1/5 s")
        XCTAssertEqual(ExifFormat.shutter(0.5), "0.5 s")
        XCTAssertEqual(ExifFormat.shutter(1), "1 s")
        XCTAssertEqual(ExifFormat.shutter(2.5), "2.5 s")
        XCTAssertEqual(ExifFormat.shutter(30), "30 s")
    }

    func testAperture() {
        XCTAssertEqual(ExifFormat.aperture(2.8), "f/2.8")
        XCTAssertEqual(ExifFormat.aperture(6.300000190736682), "f/6.3")
        XCTAssertEqual(ExifFormat.aperture(4), "f/4")
        XCTAssertEqual(ExifFormat.aperture(11), "f/11")
    }

    func testExposureCompensation() {
        XCTAssertEqual(ExifFormat.exposureBias(0.7), "+0.7 EV")
        XCTAssertEqual(ExifFormat.exposureBias(0.6666667), "+0.7 EV")
        XCTAssertEqual(ExifFormat.exposureBias(-1.3333), "−1.3 EV")
        XCTAssertEqual(ExifFormat.exposureBias(-3), "−3 EV")
        XCTAssertEqual(ExifFormat.exposureBias(0), "0 EV")
    }

    func testFocalLength() {
        XCTAssertEqual(ExifFormat.focalLength(30, equivalent: 45), "30 mm (45 mm full-frame)")
        XCTAssertEqual(ExifFormat.focalLength(50, equivalent: 50), "50 mm")
        XCTAssertEqual(ExifFormat.focalLength(18, equivalent: nil), "18 mm")
        XCTAssertEqual(ExifFormat.focalLength(4.3, equivalent: 26), "4.3 mm (26 mm full-frame)")
    }

    func testFileSize() {
        XCTAssertEqual(ExifFormat.fileSize(24_300_000), "24.3 MB")
        XCTAssertEqual(ExifFormat.fileSize(870_000), "0.9 MB")
    }

    func testCameraNameIsNotRepeated() {
        XCTAssertEqual(ExifFormat.camera(make: "NIKON CORPORATION", model: "NIKON D40"), "NIKON D40")
        XCTAssertEqual(ExifFormat.camera(make: "Canon", model: "Canon EOS M50"), "Canon EOS M50")
        XCTAssertEqual(ExifFormat.camera(make: "SONY", model: "ILCE-7M3"), "SONY ILCE-7M3")
        XCTAssertEqual(ExifFormat.camera(make: nil, model: "X100V"), "X100V")
        XCTAssertNil(ExifFormat.camera(make: nil, model: nil))
    }

    // MARK: Reading a real RAW file

    func testNikonRaw() throws {
        let info = PhotoInfo.read(try fixturePhoto("sample.NEF"))
        XCTAssertEqual(info.value("File"), "sample.NEF")
        XCTAssertEqual(info.value("Size")?.hasSuffix("MB"), true)
        XCTAssertEqual(info.value("Pixels"), "3008 × 2000 (6.0 MP)")
        XCTAssertEqual(info.value("Taken"), "2019-12-25 11:50:21")
        XCTAssertEqual(info.value("Camera"), "NIKON D40")
        XCTAssertEqual(info.value("Lens"), "AF-S DX Zoom-Nikkor 18-55mm f/3.5-5.6G ED II")
        XCTAssertEqual(info.value("Focal length"), "30 mm (45 mm full-frame)")
        XCTAssertEqual(info.value("Aperture"), "f/6.3")
        XCTAssertEqual(info.value("Shutter"), "1/80 s")
        XCTAssertEqual(info.value("ISO"), "200")
        XCTAssertEqual(info.value("Exposure comp."), "−3 EV")
        XCTAssertEqual(info.value("Mode"), "Manual")
        XCTAssertEqual(info.value("Metering"), "Matrix")
        XCTAssertEqual(info.value("Flash"), "Did not fire")
        XCTAssertEqual(info.value("White balance"), "Auto")
        XCTAssertNil(info.value("Location"), "no GPS in this file")
    }

    func testCanonCR3() throws {
        let info = PhotoInfo.read(try fixturePhoto("sample.CR3"))
        XCTAssertEqual(info.value("Camera"), "Canon EOS M50")
        XCTAssertEqual(info.value("Lens"), "EF-M18-150mm f/3.5-6.3 IS STM")
        XCTAssertEqual(info.value("Shutter"), "1/5 s")
        XCTAssertEqual(info.value("Aperture"), "f/3.5")
        XCTAssertEqual(info.value("ISO"), "100")
        XCTAssertEqual(info.value("Mode"), "Aperture priority")
        XCTAssertEqual(info.value("Focal length"), "18 mm")
    }

    func testPortraitPixelsAreUpright() throws {
        let info = PhotoInfo.read(try fixturePhoto("portrait-orientation6.jpg"))
        XCTAssertEqual(info.value("Pixels"), "400 × 600 (0.2 MP)")
    }

    func testUnreadableFileStillShowsFileDetails() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let info = PhotoInfo.read(try PhotoFile(url: try makeFile("junk.NEF", in: dir, bytes: 5000)))
        XCTAssertEqual(info.value("File"), "junk.NEF")
        XCTAssertNotNil(info.value("Size"))
        XCTAssertNil(info.value("Shutter"))
    }

    // MARK: Missing fields and GPS

    func testMissingFieldsAreLeftOut() {
        let file = PhotoFile(url: URL(fileURLWithPath: "/x/a.JPG"), name: "a.JPG", ext: "JPG", size: 1_000_000,
                             modified: Date())
        let props: [CFString: Any] = [
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifExposureTime: 0.004] as [CFString: Any],
        ]
        let info = PhotoInfo(file: file, properties: props)
        XCTAssertEqual(info.value("Shutter"), "1/250 s")
        for label in ["Camera", "Lens", "Aperture", "ISO", "Flash", "Taken", "Pixels", "Location"] {
            XCTAssertNil(info.value(label), label)
        }
        XCTAssertFalse(info.sections.contains { $0.rows.isEmpty }, "no empty sections")
    }

    func testGPS() {
        let file = PhotoFile(url: URL(fileURLWithPath: "/x/a.JPG"), name: "a.JPG", ext: "JPG", size: 1, modified: Date())
        let gps: [CFString: Any] = [
            kCGImagePropertyGPSLatitude: 54.6872, kCGImagePropertyGPSLatitudeRef: "N",
            kCGImagePropertyGPSLongitude: 25.2797, kCGImagePropertyGPSLongitudeRef: "E",
            kCGImagePropertyGPSAltitude: 112.4,
        ]
        let info = PhotoInfo(file: file, properties: [kCGImagePropertyGPSDictionary: gps])
        XCTAssertEqual(info.value("Location"), "54.68720° N, 25.27970° E")
        XCTAssertEqual(info.value("Altitude"), "112 m")

        let south: [CFString: Any] = [
            kCGImagePropertyGPSLatitude: 33.8688, kCGImagePropertyGPSLatitudeRef: "S",
            kCGImagePropertyGPSLongitude: 151.2093, kCGImagePropertyGPSLongitudeRef: "E",
        ]
        XCTAssertEqual(PhotoInfo(file: file, properties: [kCGImagePropertyGPSDictionary: south]).value("Location"),
                       "33.86880° S, 151.20930° E")
    }
}
