import AppKit

/// A rounded dark label drawn over the photo.
final class OverlayLabel: NSView {
    private let label = NSTextField(labelWithString: "")

    init(fontSize: CGFloat, weight: NSFont.Weight = .regular) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        label.font = .systemFont(ofSize: fontSize, weight: weight)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingMiddle
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    var text: String {
        get { label.stringValue }
        set { label.stringValue = newValue }
    }

    /// Red background for errors.
    var isError = false {
        didSet {
            layer?.backgroundColor = (isError ? NSColor.systemRed.withAlphaComponent(0.92)
                                              : NSColor.black.withAlphaComponent(0.55)).cgColor
        }
    }
}
