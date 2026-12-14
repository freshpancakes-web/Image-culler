import Foundation

/// Which file formats are hidden. Default: nothing hidden.
public struct FormatFilter: Codable, Equatable, Sendable {
    public var hidden: Set<String>

    public init(hidden: Set<String> = []) {
        self.hidden = hidden
    }

    public func apply(_ files: [PhotoFile]) -> [PhotoFile] {
        hidden.isEmpty ? files : files.filter { !hidden.contains($0.ext) }
    }

    /// The distinct formats present in `files`, sorted.
    public static func formats(in files: [PhotoFile]) -> [String] {
        Array(Set(files.map(\.ext))).sorted()
    }
}
