import Foundation

/// Runs copies one after another, so pressing C twice quickly (or on
/// several selections) never races to create duplicate or half-written files.
public actor CopyQueue {
    private let service = CopyService()

    public init() {}

    public func copy(_ files: [PhotoFile], to folder: URL) -> [CopyOutcome] {
        files.map { service.copy($0, to: folder) }
    }
}
