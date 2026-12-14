import Foundation

/// One photo file on disk, as seen when the folder was scanned.
public struct PhotoFile: Hashable, Codable, Sendable, Identifiable {
    public var url: URL
    public var name: String
    /// Uppercased extension without the dot, e.g. "NEF".
    public var ext: String
    public var size: Int64
    public var modified: Date

    public var id: URL { url }
    public var isRaw: Bool { SupportedFormats.raw.contains(ext) }

    public init(url: URL, name: String, ext: String, size: Int64, modified: Date) {
        self.url = url
        self.name = name
        self.ext = ext
        self.size = size
        self.modified = modified
    }

    /// Reads name, size and modification date from disk.
    public init(url: URL) throws {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        self.init(
            url: url,
            name: url.lastPathComponent,
            ext: url.pathExtension.uppercased(),
            size: Int64(values.fileSize ?? 0),
            modified: values.contentModificationDate ?? .distantPast
        )
    }
}
