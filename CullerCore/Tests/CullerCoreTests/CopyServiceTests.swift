import XCTest
@testable import CullerCore

final class CopyServiceTests: XCTestCase {
    private var sourceDir: URL!
    private var target: URL!
    private let service = CopyService()
    private let oldDate = Date(timeIntervalSince1970: 1_500_000_000)

    override func setUpWithError() throws {
        sourceDir = try makeTempDir()
        target = try makeTempDir()
    }

    /// A source photo with given content, dated `oldDate`.
    private func source(_ name: String, bytes: Int, fill: UInt8 = 1, in dir: URL? = nil) throws -> PhotoFile {
        let url = try makeFile(name, in: dir ?? sourceDir, bytes: bytes, fill: fill)
        try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: url.path)
        return try PhotoFile(url: url)
    }

    private func assertSourceUntouched(_ file: PhotoFile, bytes: Int, fill: UInt8 = 1,
                                       line: UInt = #line) throws {
        XCTAssertEqual(try Data(contentsOf: file.url), Data(repeating: fill, count: bytes), line: line)
        let date = try file.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        XCTAssertEqual(date, oldDate, line: line)
    }

    func testPlainCopyKeepsBytesAndDate() throws {
        let file = try source("DSC_0001.NEF", bytes: 500)
        let outcome = service.copy(file, to: target)
        let dest = target.appendingPathComponent("DSC_0001.NEF")
        XCTAssertEqual(outcome, .copied(dest))
        XCTAssertEqual(try Data(contentsOf: dest), Data(repeating: 1, count: 500))
        XCTAssertEqual(try dest.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, oldDate)
        try assertSourceUntouched(file, bytes: 500)
    }

    func testSecondCopyIsAlreadyThere() throws {
        let file = try source("DSC_0001.NEF", bytes: 500)
        _ = service.copy(file, to: target)
        XCTAssertEqual(service.copy(file, to: target), .alreadyThere)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: target.path), ["DSC_0001.NEF"])
        XCTAssertTrue(service.isAlreadyCopied(file, in: target))
        try assertSourceUntouched(file, bytes: 500)
    }

    func testSameNameDifferentSizeIsRenamed() throws {
        let first = try source("DSC_0001.NEF", bytes: 500)
        _ = service.copy(first, to: target)

        let secondDir = try makeTempDir()
        let second = try source("DSC_0001.NEF", bytes: 600, fill: 2, in: secondDir)
        XCTAssertFalse(service.isAlreadyCopied(second, in: target))
        XCTAssertEqual(service.copy(second, to: target), .renamed(target.appendingPathComponent("DSC_0001_1.NEF")))
        XCTAssertTrue(service.isAlreadyCopied(second, in: target))
        XCTAssertEqual(service.copy(second, to: target), .alreadyThere)

        let thirdDir = try makeTempDir()
        let third = try source("DSC_0001.NEF", bytes: 700, fill: 3, in: thirdDir)
        XCTAssertEqual(service.copy(third, to: target), .renamed(target.appendingPathComponent("DSC_0001_2.NEF")))

        XCTAssertEqual(try Data(contentsOf: target.appendingPathComponent("DSC_0001.NEF")), Data(repeating: 1, count: 500))
        try assertSourceUntouched(second, bytes: 600, fill: 2)
    }

    func testDeletedTargetFolderIsFolderMissing() throws {
        let file = try source("DSC_0001.NEF", bytes: 500)
        try FileManager.default.removeItem(at: target)
        XCTAssertEqual(service.copy(file, to: target), .folderMissing)
        XCTAssertFalse(service.isAlreadyCopied(file, in: target))
        try assertSourceUntouched(file, bytes: 500)
    }

    func testDeletedSourceFails() throws {
        let file = try source("DSC_0001.NEF", bytes: 500)
        try FileManager.default.removeItem(at: file.url)
        guard case .failed = service.copy(file, to: target) else { return XCTFail("expected .failed") }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: target.path), [])
    }

    func testSameNameSameSizeButDifferentDateIsADifferentPhoto() throws {
        // Uncompressed RAWs from two bodies can have identical sizes.
        let first = try source("DSC_0001.ARW", bytes: 500)
        _ = service.copy(first, to: target)

        let otherDir = try makeTempDir()
        let other = try source("DSC_0001.ARW", bytes: 500, fill: 9, in: otherDir)
        try FileManager.default.setAttributes([.modificationDate: oldDate.addingTimeInterval(3600)], ofItemAtPath: other.url.path)
        let otherFile = try PhotoFile(url: URL(fileURLWithPath: other.url.path))  // fresh URL: no cached date

        XCTAssertFalse(service.isAlreadyCopied(otherFile, in: target))
        XCTAssertEqual(service.copy(otherFile, to: target), .renamed(target.appendingPathComponent("DSC_0001_1.ARW")))
        XCTAssertTrue(service.isAlreadyCopied(first, in: target))
    }

    func testCopyLeavesNoTemporaryFiles() throws {
        let file = try source("DSC_0001.NEF", bytes: 500)
        _ = service.copy(file, to: target)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: target.path), ["DSC_0001.NEF"])
    }
}
