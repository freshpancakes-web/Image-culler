import AppKit
import CullerCore

/// Keeps the current photo and its neighbours decoded in memory so that
/// arrow keys show the next photo instantly.
///
/// Images come from the preview cache. A photo without a preview yet is being
/// made by the folder's preparer (which works on the photos around the one on
/// screen first); `prepared` is called when it is done.
final class ImageMemoryCache: @unchecked Sendable {
    private let cache: PreviewCache
    private let lock = NSLock()
    private var images: [URL: CGImage] = [:]
    private var inFlight: Set<URL> = []
    private var wanted: Set<URL> = []
    private var order: [PhotoFile] = []
    private var failed: Set<URL> = []
    private let queue = DispatchQueue(label: "culler.decode", qos: .userInitiated, attributes: .concurrent)
    private let limiter = DispatchSemaphore(value: max(2, ProcessInfo.processInfo.activeProcessorCount / 2))

    /// Called on the main thread when an image finished loading (or failed).
    var onLoaded: ((PhotoFile) -> Void)?

    init(cache: PreviewCache) {
        self.cache = cache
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
    /// Photos not prepared yet are decoded once `prepared` reports them.
    func keep(current: PhotoFile, neighbours: [PhotoFile]) {
        keep([current] + neighbours)
    }

    /// Called on the main thread when the preparer made `file` (or failed to).
    func prepared(_ file: PhotoFile, ok: Bool) {
        guard ok else {
            lock.lock(); failed.insert(file.id); lock.unlock()
            onLoaded?(file)
            return
        }
        lock.lock(); let order = order; lock.unlock()
        keep(order)
    }

    private func keep(_ order: [PhotoFile]) {
        lock.lock()
        self.order = order
        wanted = Set(order.map(\.id))
        images = images.filter { wanted.contains($0.key) }
        let candidates = order.filter { images[$0.id] == nil && !inFlight.contains($0.id) && !failed.contains($0.id) }
        lock.unlock()
        let missing = candidates.filter(cache.contains)
        lock.lock()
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
            let image = stillWanted ? decodeImage(cache.previewURL(for: file)) : nil
            lock.lock()
            inFlight.remove(file.id)
            if let image, wanted.contains(file.id) { images[file.id] = image }
            lock.unlock()
            if image != nil {
                DispatchQueue.main.async { self.onLoaded?(file) }
            }
        }
    }
}
