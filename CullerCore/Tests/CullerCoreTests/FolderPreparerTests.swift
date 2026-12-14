import XCTest
@testable import CullerCore

private struct FakeRenderer: PreviewRendering {
    var failing: Set<String> = []
    var delay: TimeInterval = 0
    func render(_ file: PhotoFile, maxPixel: Int, thumbPixel: Int) throws -> (preview: CGImage, thumbnail: CGImage) {
        if delay > 0 { Thread.sleep(forTimeInterval: delay) }
        if failing.contains(file.name) { throw PreviewError.unreadable(file.name) }
        return (solidImage(width: 80, height: 60), solidImage(width: 32, height: 24))
    }
}

/// Collects progress calls from any thread.
private final class ProgressLog: @unchecked Sendable {
    private let lock = NSLock()
    private var calls: [(Int, Int)] = []
    var onCall: ((Int) -> Void)?
    func record(_ done: Int, _ total: Int) {
        lock.lock(); calls.append((done, total)); lock.unlock()
        onCall?(done)
    }
    var last: (Int, Int)? { lock.lock(); defer { lock.unlock() }; return calls.last }
}

final class FolderPreparerTests: XCTestCase {
    private var cache: PreviewCache!

    override func setUpWithError() throws {
        cache = PreviewCache(root: try makeTempDir().appendingPathComponent("previews"))
    }

    private func files(_ n: Int) -> [PhotoFile] {
        (1...n).map { PhotoFile(url: URL(fileURLWithPath: "/shoot/IMG_\($0).NEF"), name: "IMG_\($0).NEF",
                                ext: "NEF", size: 100, modified: Date(timeIntervalSince1970: 1000)) }
    }

    func testPreparesAllThenSkipsCachedOnSecondRun() async throws {
        let preparer = FolderPreparer(cache: cache, renderer: FakeRenderer(), maxPixel: 80)
        let log = ProgressLog()

        let first = await preparer.prepare(files(10)) { log.record($0, $1) }
        XCTAssertEqual(first.prepared, 10)
        XCTAssertEqual(first.skippedCached, 0)
        XCTAssertTrue(first.failed.isEmpty)
        XCTAssertEqual(log.last?.0, 10)
        XCTAssertEqual(log.last?.1, 10)
        XCTAssertTrue(files(10).allSatisfy { cache.contains($0) })

        let second = await preparer.prepare(files(10)) { _, _ in }
        XCTAssertEqual(second.skippedCached, 10)
        XCTAssertEqual(second.prepared, 0)
    }

    func testOneFailingFileDoesNotStopTheRest() async throws {
        let preparer = FolderPreparer(cache: cache, renderer: FakeRenderer(failing: ["IMG_4.NEF"]), maxPixel: 80)
        let result = await preparer.prepare(files(10)) { _, _ in }
        XCTAssertEqual(result.failed.map(\.name), ["IMG_4.NEF"])
        XCTAssertEqual(result.prepared, 9)
    }

    func testCancellingStopsEarlyAndKeepsFinishedEntries() async throws {
        let preparer = FolderPreparer(cache: cache, renderer: FakeRenderer(delay: 0.05), maxPixel: 80, maxConcurrent: 2)
        let log = ProgressLog()
        let all = files(10)
        let task = Task { await preparer.prepare(all) { log.record($0, $1) } }
        log.onCall = { done in if done == 1 { task.cancel() } }

        let result = await task.value

        XCTAssertLessThan(result.prepared, 10)
        XCTAssertGreaterThanOrEqual(result.prepared, 1)
        XCTAssertEqual(all.filter { cache.contains($0) }.count, result.prepared)
    }
}
