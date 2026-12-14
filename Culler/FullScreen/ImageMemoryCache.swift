import AppKit
import CullerCore

/// Keeps the current photo and its neighbours decoded in memory so that
/// arrow keys show the next photo instantly.
///
/// Images come from the preview cache. If a photo has no preview yet (for
/// example preparation was cancelled), it is made on the spot in the background.
final class ImageMemoryCache: @unchecked Sendable {
    private let cache: PreviewCache
    private let renderer = ImageIOPreviewRenderer()
    private let maxPixel: Int
    private let lock = NSLock()
    private var images: [URL: CGImage] = [:]
    private var inFlight: Set<URL> = []
    private var wanted: Set<URL> = []
    private(set) var failed: Set<URL> = []
    private let queue = DispatchQueue(label: "culler.decode", qos: .userInitiated, attributes: .concurrent)
    private let limiter = DispatchSemaphore(value: max(2, ProcessInfo.processInfo.activeProcessorCount / 2))

    /// Called on the main thread when an image finished loading (or failed).
    var onLoaded: ((PhotoFile) -> Void)?

    init(cache: PreviewCache, maxPixel: Int) {
        self.cache = cache
        self.maxPixel = maxPixel
    }

    /// The decoded image if ready. If the preview is on disk but not decoded
    /// yet, decodes it right now (a few tens of milliseconds).
    func image(for file: PhotoFile) -> CGImage? {
        lock.lock()
        if let image = images[file.id] {
            lock.unlock()
            return image
        }
        lock.unlock()
        guard cache.contains(file), let image = decodeImage(cache.previewURL(for: file)) else { return nil }
        lock.lock()
        if wanted.contains(file.id) || wanted.isEmpty { images[file.id] = image }
        lock.unlock()
        return image
    }

    func hasFailed(_ file: PhotoFile) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return failed.contains(file.id)
    }

    /// Keeps `current` plus `neighbours` decoded; drops everything else.
    func keep(current: PhotoFile, neighbours: [PhotoFile]) {
        let order = [current] + neighbours
        lock.lock()
        wanted = Set(order.map(\.id))
        images = images.filter { wanted.contains($0.key) }
        let missing = order.filter { images[$0.id] == nil && !inFlight.contains($0.id) && !failed.contains($0.id) }
        inFlight.formUnion(missing.map(\.id))
        lock.unlock()
        for file in missing { load(file) }
    }

    private func load(_ file: PhotoFile) {
        queue.async { [self] in
            limiter.wait()
            defer { limiter.signal() }
            lock.lock()
            let stillWanted = wanted.contains(file.id)
            lock.unlock()
            var image: CGImage?
            var didFail = false
            if stillWanted {
                if cache.contains(file) {
                    image = decodeImage(cache.previewURL(for: file))
                } else {
                    // Not prepared yet: make the preview now and keep it for next time.
                    do {
                        let made = try renderer.render(file, maxPixel: maxPixel, thumbPixel: 320)
                        try? cache.store(preview: try encodeJPEG(made.preview), thumbnail: try encodeJPEG(made.thumbnail), for: file)
                        image = made.preview
                    } catch {
                        didFail = true
                    }
                }
            }
            lock.lock()
            inFlight.remove(file.id)
            if let image, wanted.contains(file.id) { images[file.id] = image }
            if didFail { failed.insert(file.id) }
            lock.unlock()
            if image != nil || didFail {
                DispatchQueue.main.async { self.onLoaded?(file) }
            }
        }
    }
}
