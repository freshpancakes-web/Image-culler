import AppKit
import CullerCore

extension KeyPress {
    /// Translates a key event into a `KeyPress` for the command table.
    init?(event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        let command = event.modifierFlags.contains(.command)
        let key: Key
        switch event.keyCode {
        case 123: key = .left
        case 124: key = .right
        case 125: key = .down
        case 126: key = .up
        case 115: key = .home
        case 119: key = .end
        case 116: key = .pageUp
        case 121: key = .pageDown
        case 49: key = .space
        case 51: key = .backspace
        case 53: key = .escape
        case 36, 76: key = .enter
        case 48: key = .tab
        // Zoom keys by position, so they work with any keyboard layout (e.g. Lithuanian).
        case 24: key = .character("=")
        case 27, 78: key = .character("-")
        case 29, 82: key = .character("0")
        case 69: key = .character("+")
        default:
            guard let char = event.charactersIgnoringModifiers?.first else { return nil }
            key = .character(char)
        }
        self.init(key, shift: shift, command: command)
    }
}
