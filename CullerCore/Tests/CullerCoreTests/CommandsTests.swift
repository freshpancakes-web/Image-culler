import XCTest
@testable import CullerCore

final class CommandsTests: XCTestCase {
    private func cmd(_ key: KeyPress.Key, shift: Bool = false, command: Bool = false,
                     _ context: ViewContext) -> CullerCommand? {
        Commands.command(for: KeyPress(key, shift: shift, command: command), in: context)
    }

    func testFullScreenNavigation() {
        XCTAssertEqual(cmd(.right, .fullScreen), .next)
        XCTAssertEqual(cmd(.left, .fullScreen), .previous)
        XCTAssertEqual(cmd(.down, .fullScreen), .next)
        XCTAssertEqual(cmd(.up, .fullScreen), .previous)
        XCTAssertEqual(cmd(.space, .fullScreen), .next)
        XCTAssertEqual(cmd(.pageDown, .fullScreen), .next)
        XCTAssertEqual(cmd(.wheelDown, .fullScreen), .next)
        XCTAssertEqual(cmd(.backspace, .fullScreen), .previous)
        XCTAssertEqual(cmd(.pageUp, .fullScreen), .previous)
        XCTAssertEqual(cmd(.wheelUp, .fullScreen), .previous)
        XCTAssertEqual(cmd(.home, .fullScreen), .first)
        XCTAssertEqual(cmd(.end, .fullScreen), .last)
    }

    func testFullScreenActions() {
        XCTAssertEqual(cmd(.character("c"), .fullScreen), .copy)
        XCTAssertEqual(cmd(.character("C"), .fullScreen), .copy)
        XCTAssertEqual(cmd(.character("C"), shift: true, .fullScreen), .changeCopyFolder)
        XCTAssertEqual(cmd(.character("c"), shift: true, .fullScreen), .changeCopyFolder)
        XCTAssertEqual(cmd(.character("z"), .fullScreen), .toggleZoom)
        XCTAssertEqual(cmd(.character("Z"), .fullScreen), .toggleZoom)
        XCTAssertEqual(cmd(.escape, .fullScreen), .exitFullScreen)
        XCTAssertNil(cmd(.enter, .fullScreen))
        XCTAssertNil(cmd(.character("c"), command: true, .fullScreen), "Cmd+C must not copy")
    }

    func testZoomed() {
        XCTAssertEqual(cmd(.right, .zoomed), .panRight)
        XCTAssertEqual(cmd(.left, .zoomed), .panLeft)
        XCTAssertEqual(cmd(.up, .zoomed), .panUp)
        XCTAssertEqual(cmd(.down, .zoomed), .panDown)
        XCTAssertEqual(cmd(.escape, .zoomed), .exitZoom)
        XCTAssertEqual(cmd(.character("z"), .zoomed), .exitZoom)
        XCTAssertEqual(cmd(.character("c"), .zoomed), .copy)
        XCTAssertEqual(cmd(.character("c"), shift: true, .zoomed), .changeCopyFolder)
        XCTAssertNil(cmd(.space, .zoomed))
        XCTAssertNil(cmd(.wheelDown, .zoomed))
    }

    func testBrowser() {
        XCTAssertEqual(cmd(.enter, .browser), .openFullScreen)
        XCTAssertEqual(cmd(.character("c"), .browser), .copy)
        XCTAssertEqual(cmd(.character("C"), shift: true, .browser), .changeCopyFolder)
        XCTAssertEqual(cmd(.character("r"), command: true, .browser), .refresh)
        XCTAssertEqual(cmd(.home, .browser), .first)
        XCTAssertEqual(cmd(.end, .browser), .last)
        XCTAssertNil(cmd(.right, .browser), "grid handles arrows itself")
        XCTAssertNil(cmd(.character("r"), .browser))
        XCTAssertNil(cmd(.character("z"), .browser))
        XCTAssertEqual(cmd(.escape, .browser), .cancelPreparation, "Esc stops folder preparation")
    }

    func testFolderList() {
        XCTAssertEqual(cmd(.up, .folders), .folderUp)
        XCTAssertEqual(cmd(.down, .folders), .folderDown)
        XCTAssertEqual(cmd(.right, .folders), .folderExpand)
        XCTAssertEqual(cmd(.left, .folders), .folderCollapse)
        XCTAssertEqual(cmd(.enter, .folders), .openFolder, "Return opens the folder, not full screen")
        XCTAssertEqual(cmd(.character("c"), .folders), .copy)
        XCTAssertEqual(cmd(.character("c"), shift: true, .folders), .changeCopyFolder)
        XCTAssertEqual(cmd(.character("r"), command: true, .folders), .refresh)
        XCTAssertEqual(cmd(.escape, .folders), .cancelPreparation)
        XCTAssertNil(cmd(.up, shift: true, .folders))
        XCTAssertNil(cmd(.up, command: true, .folders))
    }

    func testTabSwitchesFocus() {
        XCTAssertEqual(cmd(.tab, .browser), .switchFocus)
        XCTAssertEqual(cmd(.tab, .folders), .switchFocus)
        XCTAssertEqual(cmd(.tab, shift: true, .browser), .switchFocus)
        XCTAssertEqual(cmd(.tab, shift: true, .folders), .switchFocus)
        XCTAssertNil(cmd(.tab, .fullScreen))
        XCTAssertNil(cmd(.tab, .zoomed))
    }

    func testFolderKeysOnlyInFolderList() {
        for context in [ViewContext.browser, .fullScreen, .zoomed] {
            for key in [KeyPress.Key.up, .down, .left, .right, .enter] {
                let command = cmd(key, context)
                XCTAssertFalse([.folderUp, .folderDown, .folderExpand, .folderCollapse, .openFolder]
                    .contains(command), "\(key) in \(context)")
            }
        }
    }

    func testIShowsPhotoInfo() {
        XCTAssertEqual(cmd(.character("i"), .fullScreen), .toggleInfo)
        XCTAssertEqual(cmd(.character("I"), .fullScreen), .toggleInfo)
        XCTAssertEqual(cmd(.character("i"), .zoomed), .toggleInfo, "works while zoomed too")
        XCTAssertNil(cmd(.character("i"), command: true, .fullScreen))
        XCTAssertNil(cmd(.character("i"), .browser))
        XCTAssertNil(cmd(.character("i"), .folders))
    }

    func testZoomLevelKeys() {
        for context in [ViewContext.fullScreen, .zoomed] {
            XCTAssertEqual(cmd(.character("="), context), .zoomIn, "\(context)")
            XCTAssertEqual(cmd(.character("+"), context), .zoomIn)
            XCTAssertEqual(cmd(.character("+"), shift: true, context), .zoomIn, "+ is Shift+= on many keyboards")
            XCTAssertEqual(cmd(.character("="), command: true, context), .zoomIn, "Cmd+= like other Mac apps")
            XCTAssertEqual(cmd(.character("-"), context), .zoomOut)
            XCTAssertEqual(cmd(.character("-"), command: true, context), .zoomOut)
        }
        XCTAssertEqual(cmd(.character("0"), .zoomed), .exitZoom, "0 goes back to fit")
        XCTAssertEqual(cmd(.character("0"), command: true, .zoomed), .exitZoom)
        XCTAssertNil(cmd(.character("0"), .fullScreen))
        XCTAssertNil(cmd(.character("="), .browser))
        XCTAssertNil(cmd(.character("-"), .folders))
    }
}
