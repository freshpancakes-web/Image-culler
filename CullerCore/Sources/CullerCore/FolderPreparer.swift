import CoreGraphics
import Foundation

public struct PrepareResult: Sendable, Equatable {
    public var prepared = 0
    public var skippedCached = 0
    public var failed: [PhotoFile] = []
}

/// Which photo to prepare next: the one being looked at (`hint`), the 5 after
/// it and the 2 before it, then the rest of the folder in order. Each photo once.
struct PrepareOrder {
    let count: Int
    var hint: Int?
    private var started: [Bool]
    private var cursor = 0
    private(set) var remaining: Int

    init(count: Int) {
        self.count = count
        started = Array(repeating: false, count: count)
        remaining = count
    }

    /// `includeRest` false: only photos near the hint (preparation stopped).
    mutating func next(includeRest: Bool = true) -> Int? {
        if let hint, (0..<count).contains(hint),
           let i = ([hint] + PhotoSequence(count: count, index: hint).prefetchIndices()).first(where: { !started[$0] }) {
            return take(i)
        }
        guard includeRest else { return nil }
        while cursor < count, started[cursor] { cursor += 1 }
        return cursor < count ? take(cursor) : nil
    }

    private mutating func take(_ i: Int) -> Int {
        started[i] = true
        remaining -= 1
        return i
    }
}

/// Makes previews and thumbnails for a folder's photos in the background,
/// skipping photos already cached. It always works next on the photos around
/// the one being looked at (`prioritise`). `run` prepares the whole folder;
/// cancel its task to stop. Even when stopped, photos around the hint are still
/// prepared, so the photo on screen always gets made. Finished photos stay cached.
public actor FolderPreparer {
    private let files: [PhotoFile]
    private let cache: PreviewCache
    private let renderer: PreviewRendering
    private let maxPixel: Int
    private let thumbPixel: Int
    private let maxConcurrent: Int
    private let onFinished: @Sendable (PhotoFile, Bool) -> Void
    private var order: PrepareOrder
    private var running = 0
    private var wholeFolder = false
    private var result = PrepareResult()
    private var whenDone: CheckedContinuation<Void, Never>?

    /// `onFinished` is called (on any thread) for every photo made, with false if it failed.
    public init(files: [PhotoFile], cache: PreviewCache, renderer: PreviewRendering, maxPixel: Int, thumbPixel: Int = 320,
                maxConcurrent: Int = ProcessInfo.processInfo.activeProcessorCount,
                onFinished: @escaping @Sendable (PhotoFile, Bool) -> Void = { _, _ in }) {
        self.files = files
        self.cache = cache
        self.renderer = renderer
        self.maxPixel = maxPixel
        self.thumbPixel = thumbPixel
        self.maxConcurrent = max(1, maxConcurrent)
        self.onFinished = onFinished
        order = PrepareOrder(count: files.count)
    }

    /// The photo at `index` (of `files`) is the one being looked at.
    public func prioritise(around index: Int) {
        order.hint = index
        pump()
    }

    /// Prepares every photo, returning when all are done or the task is cancelled.
    public func run() async -> PrepareResult {
        guard !Task.isCancelled else { return result }
        wholeFolder = true
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                whenDone = continuation
                if Task.isCancelled { stop() } else { pump() }
            }
        } onCancel: {
            Task { await self.stop() }
        }
        var result = result
        result.failed.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return result
    }

    private func stop() {
        wholeFolder = false
        whenDone?.resume()
        whenDone = nil
    }

    private func finishIfDone() {
        if wholeFolder, order.remaining == 0, running == 0 { stop() }
    }

    /// Starts photos until all cores are busy.
    private func pump() {
        while running < maxConcurrent, let index = order.next(includeRest: wholeFolder) {
            let file = files[index]
            if cache.contains(file) {
                result.skippedCached += 1
                continue
            }
            running += 1
            let (cache, renderer, maxPixel, thumbPixel) = (cache, renderer, maxPixel, thumbPixel)
            // A GCD thread, not a Swift task: rendering blocks (and may wait for the RAW develop limit).
            // Lower priorities run on the slower cores, so everything is userInitiated; the photo
            // on screen still comes first because it is started first.
            DispatchQueue.global(qos: .userInitiated).async {
                let ok = Self.prepareOne(file, cache: cache, renderer: renderer, maxPixel: maxPixel, thumbPixel: thumbPixel)
                Task { await self.finished(file, ok: ok) }
            }
        }
        finishIfDone()
    }

    private func finished(_ file: PhotoFile, ok: Bool) {
        running -= 1
        if ok { result.prepared += 1 } else { result.failed.append(file) }
        onFinished(file, ok)
        pump()
    }

    private static func prepareOne(_ file: PhotoFile, cache: PreviewCache, renderer: PreviewRendering,
                                   maxPixel: Int, thumbPixel: Int) -> Bool {
        do {
            let images = try renderer.render(file, maxPixel: maxPixel, thumbPixel: thumbPixel)
            try cache.store(preview: try encodeJPEG(images.preview), thumbnail: try encodeJPEG(images.thumbnail), for: file)
            return true
        } catch {
            return false
        }
    }
}
