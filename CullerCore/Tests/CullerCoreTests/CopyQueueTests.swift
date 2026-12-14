import XCTest
@testable import CullerCore

final class CopyQueueTests: XCTestCase {
    func testPressingCopyTwiceAtOnceMakesOneFile() async throws {
        let sourceDir = try makeTempDir(), target = try makeTempDir()
        let file = try PhotoFile(url: try makeFile("DSC_0001.NEF", in: sourceDir, bytes: 5_000_000))
        let queue = CopyQueue()

        async let a = queue.copy([file], to: target)
        async let b = queue.copy([file], to: target)
        let outcomes = (await a) + (await b)

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: target.path), ["DSC_0001.NEF"])
        XCTAssertTrue(outcomes.contains(.alreadyThere))
        XCTAssertTrue(outcomes.contains(.copied(target.appendingPathComponent("DSC_0001.NEF"))))
    }
}
