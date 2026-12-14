import CoreGraphics

/// The maths behind the small navigator shown while zoomed to 100%: the whole
/// photo in miniature, with a red rectangle where the screen is.
///
/// Positions use the zoomed view's coordinates: `origin` is where the photo's
/// top-left corner sits on the screen (y down), so it is zero or negative
/// when the photo is bigger than the screen.
public struct ZoomNavigator: Equatable {
    /// The photo at 100%, in points.
    public let imageSize: CGSize
    /// The part of the screen the photo is drawn in, in points.
    public let viewport: CGSize
    /// Navigator size: the photo's shape, its long side `longSide` points.
    public let size: CGSize
    /// Navigator points per photo point.
    public let scale: CGFloat

    public init(imageSize: CGSize, viewport: CGSize, longSide: CGFloat) {
        self.imageSize = imageSize
        self.viewport = viewport
        let long = max(imageSize.width, imageSize.height)
        scale = long > 0 ? longSide / long : 0
        size = CGSize(width: (imageSize.width * scale).rounded(), height: (imageSize.height * scale).rounded())
    }

    /// Keeps the photo filling the screen: no empty space beside a photo
    /// bigger than the screen; a smaller one is centred.
    public func clamped(_ origin: CGPoint) -> CGPoint {
        CGPoint(x: Self.clamp(origin.x, image: imageSize.width, view: viewport.width),
                y: Self.clamp(origin.y, image: imageSize.height, view: viewport.height))
    }

    private static func clamp(_ value: CGFloat, image: CGFloat, view: CGFloat) -> CGFloat {
        image <= view ? (view - image) / 2 : min(0, max(view - image, value))
    }

    /// The part of the photo on screen, in photo points.
    public func visibleRect(origin: CGPoint) -> CGRect {
        CGRect(x: max(0, -origin.x), y: max(0, -origin.y),
               width: min(viewport.width, imageSize.width), height: min(viewport.height, imageSize.height))
    }

    /// The red rectangle, in navigator points (y down).
    public func navigatorRect(origin: CGPoint) -> CGRect {
        let visible = visibleRect(origin: origin)
        return CGRect(x: visible.minX * scale, y: visible.minY * scale,
                      width: visible.width * scale, height: visible.height * scale)
    }

    /// The view position that puts the navigator point `point` in the middle
    /// of the screen, kept within the photo's edges.
    public func origin(centeredOn point: CGPoint) -> CGPoint {
        guard scale > 0 else { return clamped(.zero) }
        let target = CGPoint(x: point.x / scale, y: point.y / scale)
        return clamped(CGPoint(x: viewport.width / 2 - target.x, y: viewport.height / 2 - target.y))
    }
}
