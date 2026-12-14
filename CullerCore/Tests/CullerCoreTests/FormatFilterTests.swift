import XCTest
@testable import CullerCore

final class FormatFilterTests: XCTestCase {
    private func sampleFiles() throws -> [PhotoFile] {
        let dir = try makeTempDir()
        for name in ["b.NEF", "a.cr3", "IMG_10.jpg", "IMG_9.jpg"] { try makeFile(name, in: dir) }
        return try scanFolder(dir)
    }

    func testHidingJPGRemovesBothJPGs() throws {
        let filter = FormatFilter(hidden: ["JPG"])
        XCTAssertEqual(filter.apply(try sampleFiles()).map(\.name), ["a.cr3", "b.NEF"])
    }

    func testFormatsInFolderAreSortedAndUnique() throws {
        XCTAssertEqual(FormatFilter.formats(in: try sampleFiles()), ["CR3", "JPG", "NEF"])
    }

    func testHidingEveryFormatGivesNoFiles() throws {
        let filter = FormatFilter(hidden: ["CR3", "JPG", "NEF"])
        XCTAssertEqual(filter.apply(try sampleFiles()), [])
    }

    func testDefaultShowsEverything() throws {
        XCTAssertEqual(FormatFilter().apply(try sampleFiles()).count, 4)
    }
}
