import XCTest
@testable import CullerCore

final class FolderScannerTests: XCTestCase {
    func testScansSupportedFilesSortedNaturallyNonRecursive() throws {
        let dir = try makeTempDir()
        for name in ["b.NEF", "a.cr3", "IMG_10.jpg", "IMG_9.jpg", ".hidden.NEF", "notes.txt"] {
            try makeFile(name, in: dir)
        }
        let sub = dir.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try makeFile("c.NEF", in: sub)

        let files = try scanFolder(dir)

        XCTAssertEqual(files.map(\.name), ["a.cr3", "b.NEF", "IMG_9.jpg", "IMG_10.jpg"])
        XCTAssertEqual(files.map(\.ext), ["CR3", "NEF", "JPG", "JPG"])
        XCTAssertEqual(files.first?.size, 10)
        XCTAssertTrue(files[0].isRaw)
        XCTAssertFalse(files[2].isRaw)
    }

    func testEmptyFolderGivesNoFiles() throws {
        XCTAssertEqual(try scanFolder(try makeTempDir()), [])
    }
}
