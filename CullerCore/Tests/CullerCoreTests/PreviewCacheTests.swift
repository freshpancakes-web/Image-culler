import XCTest
@testable import CullerCore

final class PreviewCacheTests: XCTestCase {
    private var root: URL!
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600

    override func setUpWithError() throws {
        root = try makeTempDir().appendingPathComponent("previews")
    }

    private func makeCache(cap: Int64 = 5_000_000_000) -> PreviewCache {
        PreviewCache(root: root, capBytes: cap, now: { [unowned self] in self.clock })
    }

    private func photo(_ name: String, size: Int64 = 100, modified: TimeInterval = 1000) -> PhotoFile {
        PhotoFile(url: URL(fileURLWithPath: "/photos/\(name)"), name: name, ext: "NEF",
                  size: size, modified: Date(timeIntervalSince1970: modified))
    }

    /// Stores an entry of `bytes` total bytes and marks it last used `daysAgo` days ago.
    private func store(_ file: PhotoFile, in cache: PreviewCache, bytes: Int = 1_000, daysAgo: Double) throws {
        try cache.store(preview: Data(count: bytes / 2), thumbnail: Data(count: bytes / 2), for: file)
        let saved = clock
        clock = saved.addingTimeInterval(-daysAgo * day)
        cache.touch(file)
        clock = saved
    }

    func testSameFileGivesSameKey() {
        let cache = makeCache()
        XCTAssertEqual(cache.key(for: photo("a.NEF")), cache.key(for: photo("a.NEF")))
        XCTAssertEqual(cache.key(for: photo("a.NEF")).count, 64)
    }

    func testChangedSizeOrDateGivesNewKey() {
        let cache = makeCache()
        let original = cache.key(for: photo("a.NEF"))
        XCTAssertNotEqual(original, cache.key(for: photo("a.NEF", size: 101)))
        XCTAssertNotEqual(original, cache.key(for: photo("a.NEF", modified: 2000)))
    }

    func testStoreThenContains() throws {
        let cache = makeCache()
        let file = photo("a.NEF")
        XCTAssertFalse(cache.contains(file))
        try cache.store(preview: Data([1, 2, 3]), thumbnail: Data([4]), for: file)
        XCTAssertTrue(cache.contains(file))
        XCTAssertEqual(try Data(contentsOf: cache.previewURL(for: file)), Data([1, 2, 3]))
        XCTAssertEqual(cache.thumbnailURL(for: file).lastPathComponent, "thumb.jpg")
        XCTAssertEqual(cache.previewURL(for: file).deletingLastPathComponent().lastPathComponent, cache.key(for: file))
    }

    func testPruneRemovesEntriesUnusedFor7Days() throws {
        let cache = makeCache()
        try store(photo("old.NEF"), in: cache, daysAgo: 8)
        try store(photo("recent.NEF"), in: cache, daysAgo: 6)

        let result = try cache.prune(protecting: [])

        XCTAssertEqual(result.removed, 1)
        XCTAssertFalse(cache.contains(photo("old.NEF")))
        XCTAssertTrue(cache.contains(photo("recent.NEF")))
    }

    func testTouchingAnOldEntryKeepsItThroughTheCleanup() throws {
        let cache = makeCache()
        let file = photo("browsed.NEF")
        try store(file, in: cache, daysAgo: 8)

        cache.touch(file)   // what opening its folder does
        try cache.prune(protecting: [])

        XCTAssertTrue(cache.contains(file))
    }

    func testPruneRemovesLeastRecentlyUsedOverCap() throws {
        let cache = makeCache(cap: 3_000)
        try store(photo("a.NEF"), in: cache, daysAgo: 4)
        try store(photo("b.NEF"), in: cache, daysAgo: 1)
        try store(photo("c.NEF"), in: cache, daysAgo: 3)
        try store(photo("d.NEF"), in: cache, daysAgo: 2)

        let result = try cache.prune(protecting: [])

        XCTAssertEqual(result.removed, 1)
        XCTAssertEqual(result.freedBytes, 1_000)
        XCTAssertFalse(cache.contains(photo("a.NEF")))
        XCTAssertTrue(cache.contains(photo("b.NEF")))
        XCTAssertTrue(cache.contains(photo("c.NEF")))
        XCTAssertTrue(cache.contains(photo("d.NEF")))
        XCTAssertLessThanOrEqual(cache.totalBytes(), 3_000)
    }

    func testProtectedEntryIsKeptEvenIfOldAndOverCap() throws {
        let cache = makeCache(cap: 500)
        let open = photo("open.NEF")
        try store(open, in: cache, daysAgo: 10)

        let result = try cache.prune(protecting: [cache.key(for: open)])

        XCTAssertEqual(result.removed, 0)
        XCTAssertTrue(cache.contains(open))
    }

    func testClearEmptiesRoot() throws {
        let cache = makeCache()
        try store(photo("a.NEF"), in: cache, daysAgo: 0)
        try cache.clear()
        XCTAssertFalse(cache.contains(photo("a.NEF")))
        XCTAssertEqual(cache.totalBytes(), 0)
    }
}
