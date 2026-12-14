import AppKit
import CullerCore

/// Draws one photo, fitted to the screen on black, using a Core Animation
/// layer (fast). Sends keys, wheel and clicks to its controller.
final class PhotoView: NSView {
    weak var controller: FullScreenController?
    let imageLayer = CALayer()
    let corner = OverlayLabel(fontSize: 12)
    let message = OverlayLabel(fontSize: 17, weight: .medium)
    let notice = NSTextField(labelWithString: "")
    /// Shown while the full-resolution image for 100% zoom is loading.
    let spinner = NSProgressIndicator()
    let infoPanel = InfoPanel()
    private var wheelSum: CGFloat = 0
    private var noticeX: NSLayoutConstraint!
    private var messageX: NSLayoutConstraint!
    private var spinnerTrailing: NSLayoutConstraint!

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        imageLayer.contentsGravity = .resizeAspect
        imageLayer.minificationFilter = .trilinear
        imageLayer.magnificationFilter = .linear
        imageLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "transform": NSNull()]
        layer?.addSublayer(imageLayer)

        notice.textColor = NSColor.white.withAlphaComponent(0.7)
        notice.font = .systemFont(ofSize: 18)
        notice.alignment = .center
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.appearance = NSAppearance(named: .darkAqua)
        for sub in [notice, corner, message, spinner, infoPanel] as [NSView] {
            sub.translatesAutoresizingMaskIntoConstraints = false
            addSubview(sub)
        }
        noticeX = notice.centerXAnchor.constraint(equalTo: centerXAnchor)
        messageX = message.centerXAnchor.constraint(equalTo: centerXAnchor)
        spinnerTrailing = spinner.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20)
        NSLayoutConstraint.activate([
            noticeX, messageX, spinnerTrailing,
            notice.centerYAnchor.constraint(equalTo: centerYAnchor),
            infoPanel.topAnchor.constraint(equalTo: topAnchor),
            infoPanel.bottomAnchor.constraint(equalTo: bottomAnchor),
            infoPanel.trailingAnchor.constraint(equalTo: trailingAnchor),
            infoPanel.widthAnchor.constraint(equalToConstant: InfoPanel.width),
            corner.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            corner.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            corner.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            message.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -60),
            message.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.8),
            spinner.topAnchor.constraint(equalTo: topAnchor, constant: 20),
        ])
        message.isHidden = true
        infoPanel.isHidden = true
    }

    /// Space taken on the right by the pinned info panel: messages stay centred on the photo.
    func setRightInset(_ inset: CGFloat) {
        noticeX.constant = -inset / 2
        messageX.constant = -inset / 2
        spinnerTrailing.constant = -20 - inset
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        controller?.mouseMoved(to: convert(event.locationInWindow, from: nil))
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        if controller?.isZoomed != true {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            imageLayer.transform = CATransform3DIdentity
            imageLayer.frame = controller?.photoArea ?? bounds
            CATransaction.commit()
        }
    }

    // MARK: Input → command table

    override func keyDown(with event: NSEvent) {
        guard let controller, let press = KeyPress(event: event) else { return super.keyDown(with: event) }
        // Holding C or Z must not copy/zoom again and again; arrows may repeat.
        if event.isARepeat, case .character = press.key { return }
        NSCursor.setHiddenUntilMouseMoves(true)
        controller.handle(press, eventTime: event.timestamp)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let controller else { return }
        if controller.isZoomed {
            controller.pan(dx: -event.scrollingDeltaX * (event.hasPreciseScrollingDeltas ? 1 : 10),
                           dy: -event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 10))
            return
        }
        // Ignore the trackpad's coasting after a flick, or one flick would skip many photos.
        guard event.momentumPhase.isEmpty else { return }
        // Normalise so that "wheel down" means the same with natural scrolling on or off.
        let dy = event.isDirectionInvertedFromDevice ? -event.scrollingDeltaY : event.scrollingDeltaY
        if event.hasPreciseScrollingDeltas {
            // Trackpad: many small steps → one photo per 40 points.
            if event.phase == .began { wheelSum = 0 }
            wheelSum += dy
            guard abs(wheelSum) >= 40 else { return }
            let up = wheelSum > 0
            wheelSum = 0
            controller.handle(KeyPress(up ? .wheelUp : .wheelDown), eventTime: event.timestamp)
        } else if dy != 0 {
            controller.handle(KeyPress(dy > 0 ? .wheelUp : .wheelDown), eventTime: event.timestamp)
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard event.clickCount == 1, !didDrag else {
            didDrag = false
            return
        }
        controller?.clicked(at: convert(event.locationInWindow, from: nil))
    }

    private var didDrag = false

    override func mouseDragged(with event: NSEvent) {
        didDrag = true
        guard let controller, controller.isZoomed else { return }
        controller.pan(dx: -event.deltaX, dy: -event.deltaY)
    }

    override func mouseDown(with event: NSEvent) {
        didDrag = false
    }
}
