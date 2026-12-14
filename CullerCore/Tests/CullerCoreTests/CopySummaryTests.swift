import XCTest
@testable import CullerCore

final class CopySummaryTests: XCTestCase {
    private let dest = URL(fileURLWithPath: "/K/DSC_1.NEF")
    private let renamed = URL(fileURLWithPath: "/K/DSC_1_1.NEF")

    func testSingleOutcomes() {
        XCTAssertEqual(CopySummary(outcomes: [.copied(dest)], folderName: "Keepers").text, "Copied to Keepers")
        XCTAssertEqual(CopySummary(outcomes: [.alreadyThere], folderName: "Keepers").text, "Already in Keepers")
        XCTAssertEqual(CopySummary(outcomes: [.renamed(renamed)], folderName: "Keepers").text,
                       "Copied to Keepers as DSC_1_1.NEF")
        let failed = CopySummary(outcomes: [.failed("Disk full.")], folderName: "Keepers")
        XCTAssertEqual(failed.text, "Couldn't copy: Disk full.")
        XCTAssertTrue(failed.isError)
        XCTAssertFalse(CopySummary(outcomes: [.copied(dest)], folderName: "Keepers").isError)
    }

    func testFolderMissingAsksForFolder() {
        let summary = CopySummary(outcomes: [.folderMissing], folderName: "Keepers")
        XCTAssertTrue(summary.needsFolder)
        XCTAssertTrue(summary.isError)
        XCTAssertEqual(summary.text, "Copy folder Keepers is missing")
    }

    func testSeveralPhotos() {
        let outcomes: [CopyOutcome] = Array(repeating: .copied(dest), count: 11) + [.renamed(renamed), .alreadyThere, .alreadyThere]
        let summary = CopySummary(outcomes: outcomes, folderName: "Keepers")
        XCTAssertEqual(summary.text, "Copied 12 to Keepers (1 renamed) · 2 already there")
        XCTAssertFalse(summary.isError)
    }

    func testSeveralAllAlreadyThere() {
        XCTAssertEqual(CopySummary(outcomes: [.alreadyThere, .alreadyThere], folderName: "K").text, "All 2 already in K")
    }

    func testSeveralWithFailure() {
        let summary = CopySummary(outcomes: [.copied(dest), .failed("Disk full."), .failed("Disk full.")], folderName: "K")
        XCTAssertEqual(summary.text, "Copied 1 to K · 2 failed: Disk full.")
        XCTAssertTrue(summary.isError)
    }
}
