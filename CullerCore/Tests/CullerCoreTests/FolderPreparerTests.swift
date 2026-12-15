import XCTest
@testable import CullerCore

/// Records which photos were rendered, from any thread.
private final class RenderLog: @unchecked Sendable {
    private let lock = NSLock()
    private var names: [String] = []
    func add(_ name: String) { lock.lock(); names.append(name); lock.unlock() }
    var all: [String] { lock.lock(); defer { lock.unlock() }; return names }
}

private struct FakeRenderer: PreviewRendering {
    var failing: Set<String> = []
    var delay: TimeInterval = 0
    var log = RenderLog()
    func render(_ file: PhotoFile, maxPixel: Int, thumbPixel: Int) throws -> (preview: CGImage, thumbnail: CGImage) {
        log.add(file.name)
        if delay > 0 { Thread.sleep(forTimeInterval: delay) }
        if failing.contains(file.name) { throw PreviewError.unreadable(file.name) }
        return (solidImage(width: 80, height: 60), solidImage(width: 32, height: 24))
    }
}

/// Counts finished photos and fulfils an expectation after `expected` of them.
private final class FinishLog: @unchecked Sendable {
    private let lock = NSLock()
    private var calls: [(String, Bool)] = []
    var expectation: XCTestExpectation?
    var expected = Int.max
    func record(_ file: PhotoFile, _ ok: Bool) {
        lock.lock(); calls.append((file.name, ok)); let n = calls.count; lock.unlock()
        if n == expected { expectation?.fulfill() }
    }
    var all: [(String, Bool)] { lock.lock(); defer { lock.unlock() }; return calls }
}

final class PrepareOrderTests: XCTestCase {
    private func take(_ order: inout PrepareOrder, _ n: Int, includeRest: Bool = true) -> [Int] {
        (0..<n).compactMap { _ in order.next(includeRest: includeRest) }
    }

    func testWithoutHintGoesInFileOrder() {
        var order = PrepareOrder(count: 5)
        XCTAssertEqual(take(&order, 10), [0, 1, 2, 3, 4])
        XCTAssertEqual(order.remaining, 0)
    }

    func testHintGoesFirstThenNextFiveThenTwoBehindThenTheRestInOrder() {
        var order = PrepareOrder(count: 500)
        order.hint = 300
        XCTAssertEqual(take(&order, 8), [300, 301, 302, 303, 304, 305, 299, 298])
        XCTAssertEqual(take(&order, 3), [0, 1, 2])
        let rest = take(&order, 1000)
        XCTAssertEqual(rest.count, 500 - 11)
        XCTAssertFalse(rest.contains(300))
        XCTAssertEqual(rest, rest.sorted())
    }

    func testChangingTheHintMidRun() {
        var order = PrepareOrder(count: 20)
        XCTAssertEqual(take(&order, 3), [0, 1, 2])
        order.hint = 10
        XCTAssertEqual(take(&order, 8), [10, 11, 12, 13, 14, 15, 9, 8])
        order.hint = 2   // 2 and 1, 0 already started
        XCTAssertEqual(take(&order, 4), [3, 4, 5, 6])
        XCTAssertEqual(take(&order, 100), [7, 16, 17, 18, 19])
    }

    func testHintNearTheEndIsClipped() {
        var order = PrepareOrder(count: 20)
        order.hint = 19
        XCTAssertEqual(take(&order, 3, includeRest: false), [19, 18, 17])
        XCTAssertNil(order.next(includeRest: false))
    }

    func testStoppedPreparesOnlyAroundTheHint() {
        var order = PrepareOrder(count: 20)
        XCTAssertNil(order.next(includeRest: false))
        order.hint = 5
        XCTAssertEqual(take(&order, 20, includeRest: false), [5, 6, 7, 8, 9, 10, 4, 3])
    }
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

    func testPreparesAllThenSkipsCachedNextTime() async throws {
        let finished = FinishLog()
        let first = await FolderPreparer(files: files(10), cache: cache, renderer: FakeRenderer(), maxPixel: 80,
                                         onFinished: { finished.record($0, $1) }).run()
        XCTAssertEqual(first.prepared, 10)
        XCTAssertEqual(first.skippedCached, 0)
        XCTAssertTrue(first.failed.isEmpty)
        XCTAssertEqual(finished.all.count, 10)
        XCTAssertTrue(finished.all.allSatisfy(\.1))
        XCTAssertTrue(files(10).allSatisfy { cache.contains($0) })

        let renderer = FakeRenderer()
        let second = await FolderPreparer(files: files(10), cache: cache, renderer: renderer, maxPixel: 80).run()
        XCTAssertEqual(second.skippedCached, 10)
        XCTAssertEqual(second.prepared, 0)
        XCTAssertTrue(renderer.log.all.isEmpty)
    }

    func testOneFailingFileDoesNotStopTheRest() async throws {
        let finished = FinishLog()
        let result = await FolderPreparer(files: files(10), cache: cache, renderer: FakeRenderer(failing: ["IMG_4.NEF"]),
                                          maxPixel: 80, onFinished: { finished.record($0, $1) }).run()
        XCTAssertEqual(result.failed.map(\.name), ["IMG_4.NEF"])
        XCTAssertEqual(result.prepared, 9)
        XCTAssertEqual(finished.all.filter { !$0.1 }.map(\.0), ["IMG_4.NEF"])
    }

    func testHintBeforeRunSetsTheOrder() async throws {
        let renderer = FakeRenderer()
        let preparer = FolderPreparer(files: files(10), cache: cache, renderer: renderer, maxPixel: 80, maxConcurrent: 1)
        await preparer.prioritise(around: 4)   // IMG_5
        _ = await preparer.run()
        XCTAssertEqual(renderer.log.all, [5, 6, 7, 8, 9, 10, 4, 3, 1, 2].map { "IMG_\($0).NEF" })
    }

    func testCancellingStopsStartingNewPhotosAndKeepsFinishedOnes() async throws {
        let renderer = FakeRenderer(delay: 0.05)
        let all = files(10)
        let finished = FinishLog()
        let preparer = FolderPreparer(files: all, cache: cache, renderer: renderer, maxPixel: 80, maxConcurrent: 2,
                                      onFinished: { finished.record($0, $1) })
        let task = Task { await preparer.run() }
        try await Task.sleep(for: .milliseconds(70))
        task.cancel()
        _ = await task.value
        try await Task.sleep(for: .milliseconds(200))   // photos already started may finish

        let rendered = renderer.log.all.count
        XCTAssertGreaterThanOrEqual(rendered, 1)
        XCTAssertLessThan(rendered, 10)
        XCTAssertEqual(all.filter { cache.contains($0) }.count, rendered)
        XCTAssertEqual(finished.all.count, rendered)
    }

    func testStoppedPreparerStillPreparesAroundTheHint() async throws {
        let renderer = FakeRenderer()
        let finished = FinishLog()
        finished.expected = 8
        finished.expectation = expectation(description: "window prepared")
        let preparer = FolderPreparer(files: files(20), cache: cache, renderer: renderer, maxPixel: 80, maxConcurrent: 2,
                                      onFinished: { finished.record($0, $1) })
        await preparer.prioritise(around: 9)
        await fulfillment(of: [finished.expectation!], timeout: 5)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(Set(renderer.log.all), Set((7...14).map { "IMG_\($0 + 1).NEF" }))
    }

    func testNoPhotoIsPreparedTwiceWhileTheHintMoves() async throws {
        let renderer = FakeRenderer(delay: 0.005)
        let preparer = FolderPreparer(files: files(60), cache: cache, renderer: renderer, maxPixel: 80, maxConcurrent: 4)
        let task = Task { await preparer.run() }
        for hint in [30, 31, 32, 50, 10, 11, 59, 0] {
            await preparer.prioritise(around: hint)
            try await Task.sleep(for: .milliseconds(5))
        }
        let result = await task.value
        XCTAssertEqual(result.prepared, 60)
        XCTAssertEqual(renderer.log.all.count, 60)
        XCTAssertEqual(Set(renderer.log.all).count, 60)
    }
}
