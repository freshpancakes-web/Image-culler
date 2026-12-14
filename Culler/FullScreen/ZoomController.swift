import AppKit
import CullerCore
import ImageIO

/// Where the 100% zoomed image sits.
struct ZoomState {
    let renderer = ZoomRenderer()
    /// Image size at 100% (one image pixel per screen pixel), in points.
    var size: CGSize = .zero
    /// Top-left corner of the image, in view coordinates (y down).
    var origin: CGPoint = .zero
    var task: Task<Void, Never>?
}

/// 100% zoom: Z or a click toggles it, centred on the click point (or the
/// middle for Z). The preview is shown enlarged at once and replaced by the
/// real full-resolution image as soon as it is decoded.
extension FullScreenController {
    func toggleZoom(at point: CGPoint?) {
        if isZoomed {
            exitZoom()
            return
        }
        guard let file = currentFile, photoView.imageLayer.contents != nil,
              let pixels = Self.uprightPixelSize(of: file) else { return }
        let scale = window?.backingScaleFactor ?? 2
        let size = CGSize(width: pixels.width / scale, height: pixels.height / scale)
        let bounds = photoArea

        // Which spot of the photo is under the pointer now (0…1 in each direction)?
        let fitted = Self.aspectFit(size, in: bounds)
        let target = point ?? CGPoint(x: bounds.midX, y: bounds.midY)
        let u = min(max((target.x - fitted.minX) / fitted.width, 0), 1)
        let v = min(max((target.y - fitted.minY) / fitted.height, 0), 1)

        isZoomed = true
        zoomState.size = size
        zoomState.origin = CGPoint(x: target.x - u * size.width, y: target.y - v * size.height)
        clampAndApplyZoom()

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

    func exitZoom() {
        guard isZoomed else { return }
        zoomState.task?.cancel()
        isZoomed = false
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
        guard isZoomed, let file = currentFile else {
            view.isHidden = true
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
