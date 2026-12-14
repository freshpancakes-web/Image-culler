import AppKit
import CullerCore

/// The photo info (EXIF) panel on the right of full screen. It never takes
/// the keyboard, and clicks or scrolling on it don't reach the photo.
final class InfoPanel: NSView {
    static let width: CGFloat = 300
    private static let valueColumn: CGFloat = 112
    private let text = NSTextField(wrappingLabelWithString: "")

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        text.isSelectable = false
        text.translatesAutoresizingMaskIntoConstraints = false
        addSubview(text)
        NSLayoutConstraint.activate([
            text.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            text.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            text.topAnchor.constraint(equalTo: topAnchor, constant: 22),
        ])
        isPinned = false
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    /// Pinned (I): nearly opaque, beside the photo. Shown by the mouse at the edge: over the photo.
    var isPinned = false {
        didSet {
            layer?.backgroundColor = NSColor(white: 0.07, alpha: isPinned ? 1 : 0.85).cgColor
        }
    }

    func show(_ info: PhotoInfo?, fileName: String) {
        let out = NSMutableAttributedString()
        guard let info else {
            out.append(row("File", fileName))
            out.append(NSAttributedString(string: "Reading…", attributes: [
                .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor(white: 1, alpha: 0.5),
            ]))
            text.attributedStringValue = out
            return
        }
        for (i, section) in info.sections.enumerated() {
            let title = NSMutableParagraphStyle()
            title.paragraphSpacingBefore = i == 0 ? 0 : 14
            title.paragraphSpacing = 4
            out.append(NSAttributedString(string: section.title.uppercased() + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: NSColor(white: 1, alpha: 0.45),
                .kern: 0.6,
                .paragraphStyle: title,
            ]))
            for item in section.rows { out.append(row(item.label, item.value)) }
        }
        text.attributedStringValue = out
    }

    private func row(_ label: String, _ value: String) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.tabStops = [NSTextTab(textAlignment: .left, location: Self.valueColumn)]
        style.headIndent = Self.valueColumn
        style.paragraphSpacing = 3
        style.lineBreakMode = .byWordWrapping
        let line = NSMutableAttributedString(string: label + "\t", attributes: [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor(white: 1, alpha: 0.55), .paragraphStyle: style,
        ])
        line.append(NSAttributedString(string: value + "\n", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white, .paragraphStyle: style,
        ]))
        return line
    }

    // Keep the mouse on the panel from zooming, dragging or changing photos.
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}
    override func scrollWheel(with event: NSEvent) {}
}
