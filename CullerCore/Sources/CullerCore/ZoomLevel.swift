import CoreGraphics

/// The zoom levels besides fit-to-screen, as photographers write them:
/// 1:1 is one photo pixel per screen pixel (checking focus), 1:2 is half that.
public enum ZoomLevel: Int, CaseIterable, Comparable, Sendable {
    case quarter = 1, half, full, double

    /// Photo pixels → screen pixels.
    public var scale: CGFloat {
        switch self {
        case .quarter: 0.25
        case .half: 0.5
        case .full: 1
        case .double: 2
        }
    }

    public var label: String {
        switch self {
        case .quarter: "1:4"
        case .half: "1:2"
        case .full: "1:1"
        case .double: "2:1"
        }
    }

    public static func < (a: ZoomLevel, b: ZoomLevel) -> Bool { a.rawValue < b.rawValue }

    /// The level at exactly this scale, if any (a pinch usually lands between levels).
    public init?(scale: CGFloat) {
        guard let level = Self.allCases.first(where: { abs($0.scale - scale) < 0.0005 }) else { return nil }
        self = level
    }

    /// "1:1" on a level, otherwise a percentage such as "73%".
    public static func label(forScale scale: CGFloat) -> String {
        ZoomLevel(scale: scale)?.label ?? "\(Int((scale * 100).rounded()))%"
    }
}

/// Which zoom levels make sense for one photo on this screen, and how
/// + / − and Z move between them. `nil` means fit-to-screen.
public struct ZoomLadder: Equatable, Sendable {
    /// The photo's scale when fitted to the screen (photo pixels → screen pixels).
    public let fitScale: CGFloat

    public init(fitScale: CGFloat) {
        self.fitScale = fitScale
    }

    /// Levels that show more than fit does. 1:1 and 2:1 always stay, so a
    /// photo smaller than the screen can still be seen at its real pixels.
    public var levels: [ZoomLevel] {
        ZoomLevel.allCases.filter { $0.scale > fitScale * 1.02 || $0 >= .full }
    }

    /// The biggest scale a pinch can reach (4:1).
    public static let maxScale: CGFloat = 4

    /// The next fixed level above `scale` (nil = fit), or nil when already at
    /// or above the biggest level (+ then does nothing).
    public func zoomIn(from scale: CGFloat?) -> ZoomLevel? {
        guard let scale else { return levels[0] }
        return levels.first { $0.scale > scale * 1.01 }
    }

    /// The next fixed level below `scale`, or nil (fit) below the smallest.
    public func zoomOut(from scale: CGFloat?) -> ZoomLevel? {
        guard let scale else { return nil }
        return levels.last { $0.scale < scale * 0.99 }
    }

    /// Where Z goes: the preferred level, or the smallest useful one if the
    /// preferred level would not be bigger than fit for this photo.
    public func target(preferred: ZoomLevel) -> ZoomLevel {
        levels.contains(preferred) ? preferred : (zoomIn(from: preferred.scale) ?? levels[levels.count - 1])
    }

    /// A pinch: the scale grows with the fingers (`magnification` 0.1 = 10%
    /// bigger), from fit (nil) up to 4:1. Nil means back at fit.
    public func pinched(from scale: CGFloat?, by magnification: CGFloat) -> CGFloat? {
        let new = min((scale ?? fitScale) * (1 + magnification), Self.maxScale)
        return new > fitScale * 1.001 ? new : nil
    }
}

extension ZoomNavigator {
    /// The new photo position after scaling it by `factor` so that the photo
    /// point under `anchor` (a view point, usually its centre) stays put.
    /// Not clamped: pass the result through `clamped(_:)`.
    public static func origin(keeping anchor: CGPoint, from origin: CGPoint, scaledBy factor: CGFloat) -> CGPoint {
        CGPoint(x: anchor.x - (anchor.x - origin.x) * factor,
                y: anchor.y - (anchor.y - origin.y) * factor)
    }
}
