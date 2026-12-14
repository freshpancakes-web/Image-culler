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
    /// Whole-photo miniature with a red "you are here" box, while zoomed.
    let navigator = NavigatorView(frame: .zero)
    /// The zoom level ("1:1") above the navigator; click for the level menu.
    let zoomLabel = ZoomLevelLabel(frame: .zero)
    /// ✕ in the top-left corner (where macOS puts window controls): back to the thumbnails, like Esc.
    let closeButton = NSButton()
    private var closeTop: NSLayoutConstraint!
    private var closeHideTask: Task<Void, Never>?
    private var wheelSum: CGFloat = 0
    private var pinchSum: CGFloat = 0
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
        closeButton.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Back to thumbnails")?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .semibold))
        closeButton.isBordered = false
        closeButton.contentTintColor = .white
        closeButton.refusesFirstResponder = true   // the keys stay with the photo
        closeButton.toolTip = "Back to thumbnails (Esc)"
        closeButton.wantsLayer = true
        closeButton.layer?.cornerRadius = 18
        closeButton.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        closeButton.target = self
        closeButton.action = #selector(closeClicked)
        closeButton.alphaValue = 0
        closeButton.isHidden = true
        for sub in [notice, corner, message, spinner, infoPanel, closeButton] as [NSView] {
            sub.translatesAutoresizingMaskIntoConstraints = false
            addSubview(sub)
        }
        noticeX = notice.centerXAnchor.constraint(equalTo: centerXAnchor)
        messageX = message.centerXAnchor.constraint(equalTo: centerXAnchor)
        spinnerTrailing = spinner.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20)
        closeTop = closeButton.topAnchor.constraint(equalTo: topAnchor, constant: 16)
        NSLayoutConstraint.activate([
            noticeX, messageX, spinnerTrailing, closeTop,
            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),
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
        // Placed by hand (FullScreenController.updateNavigator), under the info panel in the stacking order.
        navigator.isHidden = true
        addSubview(navigator, positioned: .below, relativeTo: infoPanel)
        zoomLabel.isHidden = true
        addSubview(zoomLabel, positioned: .below, relativeTo: infoPanel)
    }

    /// Space taken on the right by the pinned info panel: messages stay centred on the photo.
    func setRightInset(_ inset: CGFloat) {
        noticeX.constant = -inset / 2
        messageX.constant = -inset / 2
        spinnerTrailing.constant = -20 - inset
    }

    /// Shows the ✕ while the mouse moves; it fades out after 2 s of no movement.
    func revealCloseButton() {
        closeButton.isHidden = false
        closeButton.animator().alphaValue = 1
        closeHideTask?.cancel()
        closeHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, !Task.isCancelled else { return }
            // Keep it while the pointer is on it.
            if let window = self.window {
                let point = self.closeButton.convert(window.mouseLocationOutsideOfEventStream, from: nil)
                if self.closeButton.bounds.contains(point) { return self.revealCloseButton() }
            }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; self.closeButton.animator().alphaValue = 0 },
                                                completionHandler: {
                // Faded out: hidden, so a click in that corner zooms as usual.
                MainActor.assumeIsolated {
                    if self.closeButton.alphaValue == 0 { self.closeButton.isHidden = true }
                }
            })
        }
    }

    /// Keeps the ✕ below the camera notch / the strip where the menu bar slides in.
    func setTopInset(_ inset: CGFloat) {
        closeTop.constant = max(16, inset + 10)
    }

    func hideCloseButton() {
        closeHideTask?.cancel()
        closeButton.alphaValue = 0
        closeButton.isHidden = true
    }

    @objc private func closeClicked() {
        controller?.perform(.exitFullScreen)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        revealCloseButton()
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
        hideCloseButton()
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

    /// Trackpad pinch: one zoom level per pinch step, around the pointer.
    override func magnify(with event: NSEvent) {
        guard let controller else { return }
        if event.phase == .began { pinchSum = 0 }
        pinchSum += event.magnification
        let point = convert(event.locationInWindow, from: nil)
        if pinchSum > 0.25 {
            pinchSum = 0
            controller.zoomIn(at: point)
        } else if pinchSum < -0.25 {
            pinchSum = 0
            controller.zoomOut(at: point)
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
