import AppKit
import CullerCore

/// Loads cached thumbnails and previews off the main thread, keeping recent ones in memory.
final class ImageLoader: @unchecked Sendable {
    private let cache = NSCache<NSURL, NSImage>()
    private let maxPixel: Int?

    /// `maxPixel`: decode at most this size (nil = full size).
    init(countLimit: Int, maxPixel: Int? = nil) {
        cache.countLimit = countLimit
        self.maxPixel = maxPixel
    }

    func cached(_ url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> NSImage? {
        if let image = cached(url) { return image }
        let maxPixel = maxPixel
        let image = await Task.detached(priority: .userInitiated) { () -> NSImage? in
            guard let cg = decodeImage(url, maxPixel: maxPixel) else { return nil }
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }.value
        if let image { cache.setObject(image, forKey: url as NSURL) }
        return image
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

/// Decodes an image file fully into memory (so drawing it later is instant).
func decodeImage(_ url: URL, maxPixel: Int? = nil) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    if let maxPixel {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
    return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
}
