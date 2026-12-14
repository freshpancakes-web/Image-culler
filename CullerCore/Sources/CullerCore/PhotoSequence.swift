import Foundation

/// Position within the folder's photos, plus which neighbours to keep ready.
public struct PhotoSequence: Equatable, Sendable {
    public let count: Int
    public private(set) var index: Int

    public init(count: Int, index: Int = 0) {
        self.count = max(0, count)
        self.index = count > 0 ? min(max(0, index), count - 1) : 0
    }

    public var isEmpty: Bool { count == 0 }

    /// Moves for navigation commands; other commands are ignored. Stops at both ends.
    public mutating func apply(_ command: CullerCommand) {
        guard !isEmpty else { return }
        switch command {
        case .next: index = min(index + 1, count - 1)
        case .previous: index = max(index - 1, 0)
        case .first: index = 0
        case .last: index = count - 1
        default: break
        }
    }

    /// Photos to keep decoded: the next `ahead`, then the previous `behind`.
    public func prefetchIndices(ahead: Int = 5, behind: Int = 2) -> [Int] {
        guard !isEmpty else { return [] }
        let forward = (1...max(1, ahead)).map { index + $0 }.filter { $0 < count }
        let backward = (1...max(1, behind)).map { index - $0 }.filter { $0 >= 0 }
        return (ahead > 0 ? forward : []) + (behind > 0 ? backward : [])
    }

    /// e.g. "37 / 500".
    public var positionText: String {
        isEmpty ? "0 / 0" : "\(index + 1) / \(count)"
    }
}
