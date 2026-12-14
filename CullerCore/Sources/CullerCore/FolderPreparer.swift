import CoreGraphics
import Foundation

public struct PrepareResult: Sendable, Equatable {
    public var prepared = 0
    public var skippedCached = 0
    public var failed: [PhotoFile] = []
}

/// Makes previews and thumbnails for every photo of a folder, in parallel,
/// skipping photos that are already cached. Cancel the calling task to stop;
/// finished photos stay cached.
public actor FolderPreparer {
    private let cache: PreviewCache
    private let renderer: PreviewRendering
    private let maxPixel: Int
    private let thumbPixel: Int
    private let maxConcurrent: Int

    public init(cache: PreviewCache, renderer: PreviewRendering, maxPixel: Int, thumbPixel: Int = 320,
                maxConcurrent: Int = ProcessInfo.processInfo.activeProcessorCount) {
        self.cache = cache
        self.renderer = renderer
        self.maxPixel = maxPixel
        self.thumbPixel = thumbPixel
        self.maxConcurrent = max(1, maxConcurrent)
    }

    private enum Outcome: Sendable {
        case prepared, cached, failed(PhotoFile), cancelled
    }

    public func prepare(_ files: [PhotoFile], progress: @escaping @Sendable (Int, Int) -> Void) async -> PrepareResult {
        var result = PrepareResult()
        let total = files.count
        var done = 0
        let cache = cache, renderer = renderer, maxPixel = maxPixel, thumbPixel = thumbPixel

        await withTaskGroup(of: Outcome.self) { group in
            var next = 0
            func addNext() {
                guard next < files.count, !Task.isCancelled else { return }
                let file = files[next]
                next += 1
                group.addTask {
                    Self.prepareOne(file, cache: cache, renderer: renderer, maxPixel: maxPixel, thumbPixel: thumbPixel)
                }
            }
            for _ in 0..<maxConcurrent { addNext() }

            for await outcome in group {
                switch outcome {
                case .prepared: result.prepared += 1
                case .cached: result.skippedCached += 1
                case .failed(let file): result.failed.append(file)
                case .cancelled: continue
                }
                done += 1
                progress(done, total)
                addNext()
            }
        }
        result.failed.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return result
    }

    private static func prepareOne(_ file: PhotoFile, cache: PreviewCache, renderer: PreviewRendering,
                                   maxPixel: Int, thumbPixel: Int) -> Outcome {
        if cache.contains(file) { return .cached }
        if Task.isCancelled { return .cancelled }
        do {
            let images = try renderer.render(file, maxPixel: maxPixel, thumbPixel: thumbPixel)
            try cache.store(preview: try encodeJPEG(images.preview), thumbnail: try encodeJPEG(images.thumbnail), for: file)
            return .prepared
        } catch {
            return .failed(file)
        }
    }
}
