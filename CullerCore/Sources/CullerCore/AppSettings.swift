import Foundation

/// Settings remembered across launches.
public final class AppSettings: @unchecked Sendable {
    private let defaults: UserDefaults

    private enum Key {
        static let copyFolder = "copyFolder"
        static let lastFolder = "lastFolder"
        static let formatFilter = "formatFilter"
        static let showInfo = "showInfo"
        static let zoomLevel = "zoomLevel"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Where C copies photos to. Nil until chosen.
    public var copyFolder: URL? {
        get { path(Key.copyFolder) }
        set { setPath(newValue, Key.copyFolder) }
    }

    /// The folder reopened on launch.
    public var lastFolder: URL? {
        get { path(Key.lastFolder) }
        set { setPath(newValue, Key.lastFolder) }
    }

    public var formatFilter: FormatFilter {
        get {
            guard let data = defaults.data(forKey: Key.formatFilter),
                  let filter = try? JSONDecoder().decode(FormatFilter.self, from: data) else { return FormatFilter() }
            return filter
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Key.formatFilter) }
    }

    /// Whether the photo info panel is pinned open in full screen (I toggles it).
    public var showInfo: Bool {
        get { defaults.bool(forKey: Key.showInfo) }
        set { defaults.set(newValue, forKey: Key.showInfo) }
    }

    /// The level Z (or a click) zooms to. 1:1 until changed.
    public var zoomLevel: ZoomLevel {
        get { ZoomLevel(rawValue: defaults.integer(forKey: Key.zoomLevel)) ?? .full }
        set { defaults.set(newValue.rawValue, forKey: Key.zoomLevel) }
    }

    private func path(_ key: String) -> URL? {
        defaults.string(forKey: key).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func setPath(_ url: URL?, _ key: String) {
        if let url { defaults.set(url.path, forKey: key) } else { defaults.removeObject(forKey: key) }
    }
}
