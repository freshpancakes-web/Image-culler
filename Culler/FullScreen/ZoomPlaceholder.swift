import AppKit

/// Zoom position (filled in by the 100% zoom feature).
struct ZoomState {}

extension FullScreenController {
    func toggleZoom(at point: CGPoint?) {}
    func exitZoom() {}
    func pan(dx: CGFloat, dy: CGFloat) {}
}
