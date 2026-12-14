import Foundation

/// Settings remembered across launches.
public final class AppSettings: @unchecked Sendable {
    private let defaults: UserDefaults

    private enum Key {
        static let copyFolder = "copyFolder"
        static let lastFolder = "lastFolder"
        static let formatFilter = "formatFilter"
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

    private func path(_ key: String) -> URL? {
        defaults.string(forKey: key).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func setPath(_ url: URL?, _ key: String) {
        if let url { defaults.set(url.path, forKey: key) } else { defaults.removeObject(forKey: key) }
    }
}
