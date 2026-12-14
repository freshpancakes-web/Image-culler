import AppKit
import CullerCore

/// The small whole-photo preview in the bottom-right corner while zoomed,
/// with a red rectangle where the screen is. Click to jump there, or drag
/// (the rectangle or anywhere) to move around. It never takes the keyboard,
/// and its clicks don't reach the photo (no zoom toggling).
final class NavigatorView: NSView {
    static let longSide: CGFloat = 220
    private static let padding: CGFloat = 4

    weak var controller: FullScreenController?
    // Subviews rather than bare layers, so AppKit handles the flipped (y down) coordinates.
    private let thumbnail = NSView()
    private let redBox = NSView()
    private var navigator: ZoomNavigator?
    /// Where in the red rectangle it was grabbed, so dragging doesn't make it jump.
    private var grabOffset = CGSize.zero

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        for sub in [thumbnail, redBox] {
            sub.wantsLayer = true
            sub.layer?.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
            addSubview(sub)
        }
        thumbnail.layer?.contentsGravity = .resize
        thumbnail.layer?.minificationFilter = .trilinear
        thumbnail.layer?.cornerRadius = 3
        thumbnail.layer?.masksToBounds = true
        redBox.layer?.borderColor = NSColor.systemRed.cgColor
        redBox.layer?.borderWidth = 2
        toolTip = "Click or drag to move around"
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }

    /// Full size of the overlay for a navigator: the miniature plus a thin frame.
    static func frameSize(for navigator: ZoomNavigator) -> CGSize {
        CGSize(width: navigator.size.width + 2 * padding, height: navigator.size.height + 2 * padding)
    }

    func update(image: CGImage?, navigator: ZoomNavigator, origin: CGPoint) {
        self.navigator = navigator
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let image, (thumbnail.layer?.contents as AnyObject?) !== image { thumbnail.layer?.contents = image }
        thumbnail.frame = CGRect(origin: CGPoint(x: Self.padding, y: Self.padding), size: navigator.size)
        var box = navigator.navigatorRect(origin: origin)
        box.origin.x += Self.padding
        box.origin.y += Self.padding
        // Keep the outline visible even when the zoomed view shows almost all of the photo.
        redBox.frame = box.insetBy(dx: -1, dy: -1)
        CATransaction.commit()
    }

    /// A point in the view → a point on the miniature.
    private func navigatorPoint(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: p.x - Self.padding, y: p.y - Self.padding)
    }

    override func mouseDown(with event: NSEvent) {
        guard let navigator, let origin = controller?.zoomState.origin else { return }
        let point = navigatorPoint(event)
        let box = navigator.navigatorRect(origin: origin)
        if box.insetBy(dx: -3, dy: -3).contains(point) {
            grabOffset = CGSize(width: point.x - box.midX, height: point.y - box.midY)
        } else {
            grabOffset = .zero
            controller?.navigate(to: navigator.origin(centeredOn: point))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let navigator else { return }
        let point = navigatorPoint(event)
        let centre = CGPoint(x: point.x - grabOffset.width, y: point.y - grabOffset.height)
        controller?.navigate(to: navigator.origin(centeredOn: centre))
    }

    /// The miniature and box are only pictures: every click lands here.
    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) != nil ? self : nil
    }

    override func mouseUp(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }
}

/// The zoom level ("1:2") above the navigator. A click opens the level menu;
/// it never takes the keyboard, and its clicks don't reach the photo.
final class ZoomLevelLabel: NSView {
    weak var controller: FullScreenController?
    private let label = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        label.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        label.textColor = .white
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 9),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -9),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
        ])
        toolTip = "Zoom level: click to choose (+ / − to step, 0 to fit)"
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }

    var text: String {
        get { label.stringValue }
        set { label.stringValue = newValue }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        super.hitTest(point) != nil ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        controller?.showZoomMenu(from: self)
    }

    override func mouseUp(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) {}
    override func rightMouseDown(with event: NSEvent) {}
}
