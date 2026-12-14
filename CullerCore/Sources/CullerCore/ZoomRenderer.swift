import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Decodes a photo at its real, full resolution for 100% zoom (about a
/// second for a RAW). Remembers the last two results.
public actor ZoomRenderer {
    private var recent: [(URL, CGImage)] = []

    public init() {}

    public func fullResolution(for file: PhotoFile) async throws -> CGImage {
        if let hit = recent.first(where: { $0.0 == file.id }) { return hit.1 }
        let image = try await Task.detached(priority: .userInitiated) {
            try Self.decode(file)
        }.value
        recent.removeAll { $0.0 == file.id }
        recent.append((file.id, image))
        if recent.count > 2 { recent.removeFirst() }
        return image
    }

    private static func decode(_ file: PhotoFile) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else { throw PreviewError.unreadable(file.name) }
        let longSide = max(width, height)

        if file.isRaw {
            // Develop at the size macOS reports for the file (upright, orientation applied).
            guard let type = CGImageSourceGetType(source).flatMap({ UTType($0 as String) }),
                  type.conforms(to: .rawImage),
                  let image = developRaw(file.url, longSide: longSide)
            else { throw PreviewError.unreadable(file.name) }
            return image
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw PreviewError.unreadable(file.name)
        }
        return image
    }
}
