import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum PreviewError: Error, Equatable {
    case unreadable(String)
}

/// Turns a photo file into an upright full-screen preview and a grid thumbnail.
public protocol PreviewRendering: Sendable {
    func render(_ file: PhotoFile, maxPixel: Int, thumbPixel: Int) throws -> (preview: CGImage, thumbnail: CGImage)
}

/// Shared Core Image context (thread-safe, expensive to create).
let sharedCIContext = CIContext(options: [.cacheIntermediates: false])

/// Uses the RAW file's embedded JPEG when it is big enough; otherwise
/// develops the RAW with Core Image. Raster files are decoded directly.
public struct ImageIOPreviewRenderer: PreviewRendering {
    private static let developLimiter = DispatchSemaphore(value: 2)

    public init() {}

    public func render(_ file: PhotoFile, maxPixel: Int, thumbPixel: Int) throws -> (preview: CGImage, thumbnail: CGImage) {
        guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil),
              CGImageSourceGetCount(source) > 0,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else { throw PreviewError.unreadable(file.name) }

        // A damaged or unsupported RAW is often read as a plain tiny TIFF
        // (just its header thumbnail). Only trust it if ImageIO sees a camera RAW.
        if file.isRaw {
            guard let type = CGImageSourceGetType(source).flatMap({ UTType($0 as String) }),
                  type.conforms(to: .rawImage)
            else { throw PreviewError.unreadable(file.name) }
        }

        let wanted = min(maxPixel, max(width, height))
        var preview = embeddedOrDecoded(source, isRaw: file.isRaw, maxPixel: maxPixel)

        if file.isRaw, (preview.map { max($0.width, $0.height) } ?? 0) < wanted {
            // Developing a RAW needs a lot of memory (≈1 GB for a 60 MP file): at most two at once.
            Self.developLimiter.wait()
            preview = developRaw(file.url, longSide: wanted)
            Self.developLimiter.signal()
        }
        guard var image = preview else { throw PreviewError.unreadable(file.name) }
        if max(image.width, image.height) > wanted, let smaller = resized(image, longSide: wanted) {
            image = smaller
        }
        guard let thumb = resized(image, longSide: min(thumbPixel, max(image.width, image.height))) else {
            throw PreviewError.unreadable(file.name)
        }
        return (image, thumb)
    }

    /// RAW: the embedded preview (or a decode if there is none).
    /// Raster: always decode the real image (an embedded EXIF thumbnail is tiny).
    private func embeddedOrDecoded(_ source: CGImageSource, isRaw: Bool, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            isRaw ? kCGImageSourceCreateThumbnailFromImageIfAbsent : kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// Develops a RAW file with Core Image so its long side is `longSide` pixels
/// (upright, sRGB). Used for small-preview cameras and for 100% zoom.
func developRaw(_ url: URL, longSide: Int) -> CGImage? {
    guard let filter = CIRAWFilter(imageURL: url) else { return nil }
    let native = filter.nativeSize
    let nativeLong = max(native.width, native.height)
    guard nativeLong > 0 else { return nil }
    filter.scaleFactor = Float(CGFloat(longSide) / nativeLong)
    guard let output = filter.outputImage,
          let image = sharedCIContext.createCGImage(output, from: output.extent.integral, format: .RGBA8,
                                                    colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
    else { return nil }
    // Core Image may land a pixel off the requested size; make it exact.
    guard max(image.width, image.height) != longSide else { return image }
    return resized(image, longSide: longSide) ?? image
}

/// Scales `image` so its long side is `longSide`, keeping the aspect ratio.
func resized(_ image: CGImage, longSide: Int) -> CGImage? {
    let scale = CGFloat(longSide) / CGFloat(max(image.width, image.height))
    let w = max(1, Int((CGFloat(image.width) * scale).rounded()))
    let h = max(1, Int((CGFloat(image.height) * scale).rounded()))
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    return ctx.makeImage()
}

/// Encodes an image as JPEG.
public func encodeJPEG(_ image: CGImage, quality: Double = 0.85) throws -> Data {
    let data = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw PreviewError.unreadable("jpeg encoder")
    }
    CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { throw PreviewError.unreadable("jpeg encoder") }
    return data as Data
}
