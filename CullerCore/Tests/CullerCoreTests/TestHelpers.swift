import Foundation

/// Makes a fresh temporary directory for a test.
func makeTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("CullerTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

/// Writes `bytes` bytes of filler data to `name` inside `dir`.
@discardableResult
func makeFile(_ name: String, in dir: URL, bytes: Int = 10, fill: UInt8 = 7) throws -> URL {
    let url = dir.appendingPathComponent(name)
    try Data(repeating: fill, count: bytes).write(to: url)
    return url
}
