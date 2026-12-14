import AppKit
import CullerCore
import ImageIO

/// Where the zoomed image sits.
struct ZoomState {
    let renderer = ZoomRenderer()
    /// The current zoom level; nil while the photo is fitted to the screen.
    var level: ZoomLevel?
    /// The photo at 1:1 (one photo pixel per screen pixel), in points.
    var fullSize: CGSize = .zero
    /// The photo at the current level, in points.
    var size: CGSize = .zero
    /// Top-left corner of the image, in view coordinates (y down).
    var origin: CGPoint = .zero
    var task: Task<Void, Never>?
}

/// Zoom levels (1:4, 1:2, 1:1, 2:1). Z or a click toggles between fit and
/// the preferred level, centred on the click point (or the middle for Z);
/// + / − step through the levels. The preview is shown enlarged at once and
/// replaced by the real full-resolution image as soon as it is decoded.
extension FullScreenController {
    func toggleZoom(at point: CGPoint?) {
        if isZoomed {
            exitZoom()
            return
        }
        guard let ladder = zoomLadder() else { return }
        setZoom(ladder.target(preferred: model.settings.zoomLevel), at: point)
    }

    /// One level bigger, around `point` (pinch) or the middle of the screen (keys).
    func zoomIn(at point: CGPoint? = nil) {
        guard let ladder = zoomLadder() else { return }
        setZoom(ladder.zoomIn(from: zoomState.level), at: point)
    }

    /// One level smaller; below the smallest level, back to fit.
    func zoomOut(at point: CGPoint? = nil) {
        guard isZoomed, let ladder = zoomLadder() else { return }
        if let level = ladder.zoomOut(from: zoomState.level) {
            setZoom(level, at: point)
        } else {
            exitZoom()
        }
    }

    /// The useful levels for the current photo (those bigger than fit). Also
    /// notes the photo's 1:1 size. Nil while there is no photo on screen.
    func zoomLadder() -> ZoomLadder? {
        guard let file = currentFile, photoView.imageLayer.contents != nil,
              let pixels = Self.uprightPixelSize(of: file) else { return nil }
        let scale = window?.backingScaleFactor ?? 2
        let full = CGSize(width: pixels.width / scale, height: pixels.height / scale)
        guard full.width > 0, full.height > 0 else { return nil }
        zoomState.fullSize = full
        let area = photoArea.size
        return ZoomLadder(fitScale: min(area.width / full.width, area.height / full.height))
    }

    func setZoom(_ level: ZoomLevel, at point: CGPoint?) {
        guard let file = currentFile, zoomLadder() != nil else { return }
        let bounds = photoArea
        let anchor = point ?? CGPoint(x: bounds.midX, y: bounds.midY)
        let size = CGSize(width: zoomState.fullSize.width * level.scale, height: zoomState.fullSize.height * level.scale)
        let wasZoomed = isZoomed

        if wasZoomed {
            // Keep the photo point under the anchor where it is.
            zoomState.origin = ZoomNavigator.origin(keeping: anchor, from: zoomState.origin,
                                                    scaledBy: size.width / zoomState.size.width)
        } else {
            // Which spot of the photo is under the pointer now (0…1 in each direction)?
            let fitted = Self.aspectFit(size, in: bounds)
            let u = min(max((anchor.x - fitted.minX) / fitted.width, 0), 1)
            let v = min(max((anchor.y - fitted.minY) / fitted.height, 0), 1)
            zoomState.origin = CGPoint(x: anchor.x - u * size.width, y: anchor.y - v * size.height)
        }
        isZoomed = true
        zoomState.level = level
        zoomState.size = size
        clampAndApplyZoom()
        guard !wasZoomed else { return }

        photoView.spinner.startAnimation(nil)
        zoomState.task?.cancel()
        let renderer = zoomState.renderer
        zoomState.task = Task { [weak self] in
            let full = try? await renderer.fullResolution(for: file)
            guard let self, !Task.isCancelled, self.isZoomed, self.currentFile == file else { return }
            self.photoView.spinner.stopAnimation(nil)
            if let full {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                self.photoView.imageLayer.contents = full
                CATransaction.commit()
            }
        }
    }

    // MARK: Level menu (click on the level label)

    func showZoomMenu(from view: NSView) {
        guard isZoomed, let ladder = zoomLadder(), let current = zoomState.level else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        var currentItem: NSMenuItem?
        for level in ZoomLevel.allCases {
            let item = NSMenuItem(title: level.label, action: #selector(zoomMenuPicked(_:)), keyEquivalent: "")
            item.target = self
            item.tag = level.rawValue
            item.isEnabled = ladder.levels.contains(level)
            item.state = level == current ? .on : .off
            if level == current { currentItem = item }
            menu.addItem(item)
        }
        let fit = NSMenuItem(title: "Fit to screen", action: #selector(zoomMenuPicked(_:)), keyEquivalent: "")
        fit.target = self
        fit.tag = 0
        menu.addItem(fit)
        menu.addItem(.separator())
        let preferred = model.settings.zoomLevel
        let makeDefault = NSMenuItem(title: "Z zooms to \(current.label)", action: #selector(zoomMenuMakeDefault(_:)),
                                     keyEquivalent: "")
        makeDefault.target = self
        makeDefault.tag = current.rawValue
        makeDefault.state = preferred == current ? .on : .off
        menu.addItem(makeDefault)
        menu.popUp(positioning: currentItem, at: .zero, in: view)
    }

    @objc private func zoomMenuPicked(_ item: NSMenuItem) {
        if let level = ZoomLevel(rawValue: item.tag) { setZoom(level, at: nil) } else { exitZoom() }
    }

    @objc private func zoomMenuMakeDefault(_ item: NSMenuItem) {
        guard let level = ZoomLevel(rawValue: item.tag) else { return }
        model.settings.zoomLevel = level
    }

    func exitZoom() {
        guard isZoomed else { return }
        zoomState.task?.cancel()
        isZoomed = false
        zoomState.level = nil
        photoView.spinner.stopAnimation(nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoView.imageLayer.frame = photoArea
        CATransaction.commit()
        updateNavigator()
        display()
    }

    /// Moves the view over the zoomed photo by (dx, dy) points (positive = towards right / bottom).
    func pan(dx: CGFloat, dy: CGFloat) {
        guard isZoomed else { return }
        zoomState.origin.x -= dx
        zoomState.origin.y -= dy
        clampAndApplyZoom()
    }

    func clampAndApplyZoom() {
        // Only the part of the screen beside a pinned info panel.
        let bounds = photoArea
        // Never show empty space beside a photo that is bigger than the screen; centre a smaller one.
        zoomState.origin = navigator.clamped(zoomState.origin)

        var frame = CGRect(origin: zoomState.origin, size: zoomState.size)
        if photoView.layer?.isGeometryFlipped != true {
            frame.origin.y = bounds.height - frame.maxY
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoView.imageLayer.frame = frame
        CATransaction.commit()
        updateNavigator()
    }

    /// The navigator maths for the current zoom.
    var navigator: ZoomNavigator {
        ZoomNavigator(imageSize: zoomState.size, viewport: photoArea.size, longSide: NavigatorView.longSide)
    }

    /// Moves the zoomed view (from the navigator: click or drag).
    func navigate(to origin: CGPoint) {
        guard isZoomed else { return }
        zoomState.origin = origin
        clampAndApplyZoom()
    }

    /// Shows the navigator in the bottom-right corner (left of the info panel
    /// when it is showing) with the red rectangle where the screen is.
    func updateNavigator() {
        let view = photoView.navigator
        let label = photoView.zoomLabel
        guard isZoomed, let file = currentFile else {
            view.isHidden = true
            label.isHidden = true
            return
        }
        let nav = navigator
        let size = NavigatorView.frameSize(for: nav)
        let panel = photoView.infoPanel.isHidden ? 0 : InfoPanel.width
        let margin: CGFloat = 16
        view.frame = CGRect(x: photoView.bounds.width - panel - margin - size.width,
                            y: photoView.bounds.height - margin - size.height,
                            width: size.width, height: size.height)
        // The cached preview (already decoded), not the big 100% image.
        view.update(image: memory.image(for: file), navigator: nav, origin: zoomState.origin)
        view.isHidden = false

        // The level ("1:1") just above the navigator's right end; click it for the level menu.
        label.text = zoomState.level?.label ?? ""
        let labelSize = label.fittingSize
        label.frame = CGRect(x: view.frame.maxX - labelSize.width, y: view.frame.minY - 6 - labelSize.height,
                             width: labelSize.width, height: labelSize.height)
        label.isHidden = false
    }

    /// The photo's real pixel size, upright (width and height swapped for rotated shots).
    static func uprightPixelSize(of file: PhotoFile) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
        return orientation >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }

    static func aspectFit(_ size: CGSize, in bounds: CGRect) -> CGRect {
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(x: bounds.midX - fitted.width / 2, y: bounds.midY - fitted.height / 2,
                      width: fitted.width, height: fitted.height)
    }
}
