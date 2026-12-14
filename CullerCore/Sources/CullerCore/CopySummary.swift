import Foundation

/// The short message shown after pressing C, for one or several photos.
public struct CopySummary: Equatable, Sendable {
    public let text: String
    /// Show in red and keep until the next key press.
    public let isError: Bool
    /// The copy folder is gone: ask for a folder again.
    public let needsFolder: Bool

    public init(text: String, isError: Bool, needsFolder: Bool = false) {
        self.text = text
        self.isError = isError
        self.needsFolder = needsFolder
    }

    public init(outcomes: [CopyOutcome], folderName: String) {
        if outcomes.contains(.folderMissing) {
            self.init(text: "Copy folder \(folderName) is missing", isError: true, needsFolder: true)
            return
        }
        if outcomes.count == 1 {
            switch outcomes[0] {
            case .copied: self.init(text: "Copied to \(folderName)", isError: false)
            case .renamed(let url): self.init(text: "Copied to \(folderName) as \(url.lastPathComponent)", isError: false)
            case .alreadyThere: self.init(text: "Already in \(folderName)", isError: false)
            case .failed(let message): self.init(text: "Couldn't copy: \(message)", isError: true)
            case .folderMissing: fatalError("handled above")
            }
            return
        }

        var copied = 0, renamed = 0, already = 0
        var failures: [String] = []
        for outcome in outcomes {
            switch outcome {
            case .copied: copied += 1
            case .renamed: copied += 1; renamed += 1
            case .alreadyThere: already += 1
            case .failed(let message): failures.append(message)
            case .folderMissing: break
            }
        }
        if copied == 0 && failures.isEmpty {
            self.init(text: "All \(already) already in \(folderName)", isError: false)
            return
        }
        var parts: [String] = []
        if copied > 0 || failures.isEmpty {
            parts.append("Copied \(copied) to \(folderName)" + (renamed > 0 ? " (\(renamed) renamed)" : ""))
        }
        if already > 0 { parts.append("\(already) already there") }
        if let first = failures.first { parts.append("\(failures.count) failed: \(first)") }
        self.init(text: parts.joined(separator: " · "), isError: !failures.isEmpty)
    }
}
