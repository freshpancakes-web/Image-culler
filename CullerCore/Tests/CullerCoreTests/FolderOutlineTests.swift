import XCTest
@testable import CullerCore

/// Tree used below (▾ = expanded):
///   ▾ home
///       ▾ Pictures
///           2024
///           2025
///         Desktop
///     card
final class FolderOutlineTests: XCTestCase {
    private typealias Row = OutlineRow<String>
    private let rows: [Row] = [
        Row(id: "home", depth: 0, isExpanded: true),
        Row(id: "Pictures", depth: 1, isExpanded: true),
        Row(id: "2024", depth: 2, isExpanded: false),
        Row(id: "2025", depth: 2, isExpanded: false),
        Row(id: "Desktop", depth: 1, isExpanded: false),
        Row(id: "card", depth: 0, isExpanded: false),
    ]

    private func act(_ command: CullerCommand, _ highlighted: String?) -> OutlineAction<String> {
        FolderOutline.action(for: command, rows: rows, highlighted: highlighted)
    }

    func testUpAndDownMoveTheHighlight() {
        XCTAssertEqual(act(.folderDown, "Pictures"), .highlight("2024"))
        XCTAssertEqual(act(.folderUp, "Pictures"), .highlight("home"))
        XCTAssertEqual(act(.folderDown, "2025"), .highlight("Desktop"), "leaves the subfolders")
        XCTAssertEqual(act(.folderUp, "card"), .highlight("Desktop"))
    }

    func testUpAndDownStopAtTheEnds() {
        XCTAssertEqual(act(.folderUp, "home"), .none)
        XCTAssertEqual(act(.folderDown, "card"), .none)
    }

    func testRightOpensAndUnfoldsAClosedFolder() {
        XCTAssertEqual(act(.folderExpand, "Desktop"), .openAndExpand("Desktop"))
        XCTAssertEqual(act(.folderExpand, "card"), .openAndExpand("card"))
    }

    func testRightOnAnUnfoldedFolderMovesIntoItsFirstChildAndOpensIt() {
        XCTAssertEqual(act(.folderExpand, "home"), .highlightAndOpen("Pictures"))
        XCTAssertEqual(act(.folderExpand, "Pictures"), .highlightAndOpen("2024"))
    }

    func testRightOnAnOpenFolderWithoutSubfoldersDoesNothing() {
        let rows = [Row(id: "empty", depth: 0, isExpanded: true), Row(id: "next", depth: 0, isExpanded: false)]
        XCTAssertEqual(FolderOutline.action(for: .folderExpand, rows: rows, highlighted: "empty"), .none)
    }

    func testLeftCollapsesAnOpenFolder() {
        XCTAssertEqual(act(.folderCollapse, "Pictures"), .collapse("Pictures"))
        XCTAssertEqual(act(.folderCollapse, "home"), .collapse("home"))
    }

    func testLeftOnAClosedFolderJumpsToItsParent() {
        XCTAssertEqual(act(.folderCollapse, "2025"), .highlight("Pictures"))
        XCTAssertEqual(act(.folderCollapse, "Desktop"), .highlight("home"))
        XCTAssertEqual(act(.folderCollapse, "card"), .none, "top level has no parent")
    }

    func testReturnOpensTheHighlightedFolder() {
        XCTAssertEqual(act(.openFolder, "2024"), .open("2024"))
        XCTAssertEqual(act(.openFolder, nil), .none)
    }

    func testUpDownAndLeftNeverOpen() {
        for command in [CullerCommand.folderUp, .folderDown, .folderCollapse] {
            for row in rows {
                switch act(command, row.id) {
                case .open, .openAndExpand, .highlightAndOpen: XCTFail("\(command) on \(row.id) opened a folder")
                default: break
                }
            }
        }
    }

    func testNoHighlightStartsAtTheTop() {
        XCTAssertEqual(act(.folderDown, nil), .highlight("home"))
        XCTAssertEqual(act(.folderUp, nil), .highlight("home"))
        XCTAssertEqual(act(.folderExpand, nil), .highlight("home"))
        XCTAssertEqual(act(.folderDown, "hidden folder"), .highlight("home"), "highlight no longer visible")
    }

    func testEmptyList() {
        XCTAssertEqual(FolderOutline.action(for: .folderDown, rows: [Row](), highlighted: nil), .none)
    }

    func testOtherCommandsDoNothing() {
        XCTAssertEqual(act(.copy, "home"), .none)
        XCTAssertEqual(act(.next, "home"), .none)
    }
}
