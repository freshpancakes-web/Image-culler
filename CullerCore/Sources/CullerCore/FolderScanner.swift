import Foundation

/// Lists the supported photos directly inside `folder` (not subfolders),
/// skipping hidden files, sorted by file name the way Finder sorts.
public func scanFolder(_ folder: URL) throws -> [PhotoFile] {
    let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
    let urls = try FileManager.default.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
    )
    let all = SupportedFormats.all
    return urls
        .filter { all.contains($0.pathExtension.uppercased()) }
        .filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
        .compactMap { try? PhotoFile(url: $0) }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}
