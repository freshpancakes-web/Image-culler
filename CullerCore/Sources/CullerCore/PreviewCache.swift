import CryptoKit
import Foundation

/// Disk cache of prepared previews and thumbnails.
///
/// Layout: `<root>/<key>/preview.jpg` and `<root>/<key>/thumb.jpg`.
/// The entry folder's modification date is its "last used" time.
public final class PreviewCache: @unchecked Sendable {
    public let root: URL
    public let capBytes: Int64
    public let maxAge: TimeInterval
    private let now: () -> Date
    private let fm = FileManager.default

    public init(
        root: URL,
        capBytes: Int64 = 5_000_000_000,
        maxAge: TimeInterval = 7 * 24 * 3600,
        now: @escaping () -> Date = Date.init
    ) {
        self.root = root
        self.capBytes = capBytes
        self.maxAge = maxAge
        self.now = now
    }

    /// The standard cache location: `~/Library/Caches/com.alan.culler/previews/`.
    public static func defaultRoot() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("com.alan.culler/previews", isDirectory: true)
    }

    /// A changed path, size or modification date gives a different key.
    public func key(for file: PhotoFile) -> String {
        let text = "\(file.url.path)|\(file.size)|\(file.modified.timeIntervalSince1970)"
        return SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func entryDir(for file: PhotoFile) -> URL {
        root.appendingPathComponent(key(for: file), isDirectory: true)
    }

    public func previewURL(for file: PhotoFile) -> URL {
        entryDir(for: file).appendingPathComponent("preview.jpg")
    }

    public func thumbnailURL(for file: PhotoFile) -> URL {
        entryDir(for: file).appendingPathComponent("thumb.jpg")
    }

    public func contains(_ file: PhotoFile) -> Bool {
        fm.fileExists(atPath: previewURL(for: file).path) && fm.fileExists(atPath: thumbnailURL(for: file).path)
    }

    public func store(preview: Data, thumbnail: Data, for file: PhotoFile) throws {
        let dir = entryDir(for: file)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        try thumbnail.write(to: thumbnailURL(for: file), options: .atomic)
        try preview.write(to: previewURL(for: file), options: .atomic)
        touch(file)
    }

    /// Marks the entry as used now.
    public func touch(_ file: PhotoFile) {
        try? fm.setAttributes([.modificationDate: now()], ofItemAtPath: entryDir(for: file).path)
    }

    private struct Entry {
        let url: URL
        let key: String
        let lastUsed: Date
        let bytes: Int64
    }

    private func entries() -> [Entry] {
        guard let dirs = try? fm.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]
        ) else { return [] }
        return dirs.map { dir in
            let date = (try? dir.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return Entry(url: dir, key: dir.lastPathComponent, lastUsed: date, bytes: size(of: dir))
        }
    }

    private func size(of dir: URL) -> Int64 {
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return files.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    public func totalBytes() -> Int64 {
        entries().reduce(0) { $0 + $1.bytes }
    }

    /// Deletes entries unused for `maxAge`, then least-recently-used entries
    /// until the cache is within `capBytes`. Entries whose key is in
    /// `protecting` (the open folder) are never deleted.
    @discardableResult
    public func prune(protecting: Set<String>) throws -> (removed: Int, freedBytes: Int64) {
        var removed = 0
        var freed: Int64 = 0
        var kept: [Entry] = []
        let cutoff = now().addingTimeInterval(-maxAge)

        for entry in entries() {
            if entry.lastUsed < cutoff && !protecting.contains(entry.key) {
                try fm.removeItem(at: entry.url)
                removed += 1
                freed += entry.bytes
            } else {
                kept.append(entry)
            }
        }

        var total = kept.reduce(0) { $0 + $1.bytes }
        for entry in kept.sorted(by: { $0.lastUsed < $1.lastUsed }) where total > capBytes {
            guard !protecting.contains(entry.key) else { continue }
            try fm.removeItem(at: entry.url)
            removed += 1
            freed += entry.bytes
            total -= entry.bytes
        }
        return (removed, freed)
    }

    /// Deletes every cached preview.
    public func clear() throws {
        if fm.fileExists(atPath: root.path) {
            try fm.removeItem(at: root)
        }
    }
}
