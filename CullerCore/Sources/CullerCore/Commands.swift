import Foundation

/// Where the key was pressed. `browser` is the thumbnail grid; `folders` is
/// the folder list on the left when it has the keyboard focus.
public enum ViewContext: Sendable {
    case browser, folders, fullScreen, zoomed
}

/// Everything the keyboard can ask the app to do.
public enum CullerCommand: Equatable, Sendable {
    case next, previous, first, last
    case copy, changeCopyFolder
    case toggleZoom, exitFullScreen, exitZoom, openFullScreen, refresh
    case cancelPreparation
    case panLeft, panRight, panUp, panDown
    case folderUp, folderDown, folderExpand, folderCollapse, openFolder
    case switchFocus
    case toggleInfo
    case zoomIn, zoomOut
}

/// A key (or mouse wheel step) with its modifier keys.
public struct KeyPress: Hashable, Sendable {
    public enum Key: Hashable, Sendable {
        case left, right, up, down, home, end, pageUp, pageDown
        case space, backspace, escape, enter, tab, wheelUp, wheelDown
        case character(Character)
    }

    public let key: Key
    public let shift: Bool
    public let command: Bool

    public init(_ key: Key, shift: Bool = false, command: Bool = false) {
        // Letters match regardless of case; Shift is tracked separately.
        if case .character(let c) = key {
            self.key = .character(Character(c.lowercased()))
        } else {
            self.key = key
        }
        self.shift = shift
        self.command = command
    }
}

/// THE keyboard table. Every shortcut in the app is one line here.
/// To add a shortcut: add a `CullerCommand` case (if new), add a line below,
/// and handle the command where the view performs commands.
public enum Commands {
    private struct Binding {
        let key: KeyPress
        let contexts: Set<ViewContext>
        let command: CullerCommand
    }

    private static let browser: Set<ViewContext> = [.browser]
    private static let folders: Set<ViewContext> = [.folders]
    private static let window: Set<ViewContext> = [.browser, .folders]
    private static let full: Set<ViewContext> = [.fullScreen]
    private static let zoom: Set<ViewContext> = [.zoomed]
    private static let fullOrZoom: Set<ViewContext> = [.fullScreen, .zoomed]
    private static let anywhere: Set<ViewContext> = [.browser, .folders, .fullScreen, .zoomed]

    private static let table: [Binding] = [
        // Full screen: move between photos
        Binding(key: KeyPress(.right), contexts: full, command: .next),
        Binding(key: KeyPress(.down), contexts: full, command: .next),
        Binding(key: KeyPress(.space), contexts: full, command: .next),
        Binding(key: KeyPress(.pageDown), contexts: full, command: .next),
        Binding(key: KeyPress(.wheelDown), contexts: full, command: .next),
        Binding(key: KeyPress(.left), contexts: full, command: .previous),
        Binding(key: KeyPress(.up), contexts: full, command: .previous),
        Binding(key: KeyPress(.backspace), contexts: full, command: .previous),
        Binding(key: KeyPress(.pageUp), contexts: full, command: .previous),
        Binding(key: KeyPress(.wheelUp), contexts: full, command: .previous),
        Binding(key: KeyPress(.home), contexts: [.browser, .fullScreen], command: .first),
        Binding(key: KeyPress(.end), contexts: [.browser, .fullScreen], command: .last),

        // Copying (works everywhere)
        Binding(key: KeyPress(.character("c")), contexts: anywhere, command: .copy),
        Binding(key: KeyPress(.character("c"), shift: true), contexts: anywhere, command: .changeCopyFolder),

        // Photo info (EXIF) panel on the right, on or off
        Binding(key: KeyPress(.character("i")), contexts: [.fullScreen, .zoomed], command: .toggleInfo),

        // Zoom
        Binding(key: KeyPress(.character("z")), contexts: full, command: .toggleZoom),
        Binding(key: KeyPress(.character("z")), contexts: zoom, command: .exitZoom),
        Binding(key: KeyPress(.escape), contexts: zoom, command: .exitZoom),
        Binding(key: KeyPress(.left), contexts: zoom, command: .panLeft),
        Binding(key: KeyPress(.right), contexts: zoom, command: .panRight),
        Binding(key: KeyPress(.up), contexts: zoom, command: .panUp),
        Binding(key: KeyPress(.down), contexts: zoom, command: .panDown),
        // Zoom levels (fit, 1:4, 1:2, 1:1, 2:1): + / − step, 0 back to fit; with or without Cmd.
        // KeyInput maps those physical keys to "=", "-" and "0" whatever the keyboard layout.
        Binding(key: KeyPress(.character("=")), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("="), shift: true), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("="), command: true), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("+")), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("+"), shift: true), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("+"), command: true), contexts: fullOrZoom, command: .zoomIn),
        Binding(key: KeyPress(.character("-")), contexts: fullOrZoom, command: .zoomOut),
        Binding(key: KeyPress(.character("-"), command: true), contexts: fullOrZoom, command: .zoomOut),
        Binding(key: KeyPress(.character("0")), contexts: zoom, command: .exitZoom),
        Binding(key: KeyPress(.character("0"), command: true), contexts: zoom, command: .exitZoom),

        // Switching views
        Binding(key: KeyPress(.escape), contexts: full, command: .exitFullScreen),
        Binding(key: KeyPress(.enter), contexts: browser, command: .openFullScreen),

        // Browser window (thumbnails or folder list)
        Binding(key: KeyPress(.character("r"), command: true), contexts: window, command: .refresh),
        Binding(key: KeyPress(.escape), contexts: window, command: .cancelPreparation),
        Binding(key: KeyPress(.tab), contexts: window, command: .switchFocus),
        Binding(key: KeyPress(.tab, shift: true), contexts: window, command: .switchFocus),

        // Folder list: ↑/↓/← never open a folder; → (unfold) and Return do.
        Binding(key: KeyPress(.up), contexts: folders, command: .folderUp),
        Binding(key: KeyPress(.down), contexts: folders, command: .folderDown),
        Binding(key: KeyPress(.right), contexts: folders, command: .folderExpand),
        Binding(key: KeyPress(.left), contexts: folders, command: .folderCollapse),
        Binding(key: KeyPress(.enter), contexts: folders, command: .openFolder),
    ]

    public static func command(for press: KeyPress, in context: ViewContext) -> CullerCommand? {
        table.first { $0.key == press && $0.contexts.contains(context) }?.command
    }
}
