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

    public func zoomIn(from current: ZoomLevel?) -> ZoomLevel {
        let all = levels
        guard let current else { return all[0] }
        return all.first { $0 > current } ?? all[all.count - 1]
    }

    /// The next smaller level, or nil (fit) below the smallest.
    public func zoomOut(from current: ZoomLevel?) -> ZoomLevel? {
        guard let current else { return nil }
        return levels.last { $0 < current }
    }

    /// Where Z goes: the preferred level, or the smallest useful one if the
    /// preferred level would not be bigger than fit for this photo.
    public func target(preferred: ZoomLevel) -> ZoomLevel {
        levels.contains(preferred) ? preferred : zoomIn(from: preferred)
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
