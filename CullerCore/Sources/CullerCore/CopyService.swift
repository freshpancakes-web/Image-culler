import Foundation

public enum CopyOutcome: Equatable, Sendable {
    /// Copied under its own name.
    case copied(URL)
    /// A different photo with the same name was already there; copied as NAME_1.EXT etc.
    case renamed(URL)
    /// The same photo (same name and size) is already in the folder. Nothing copied.
    case alreadyThere
    /// Copying failed (disk full, card removed…). Message is for the person.
    case failed(String)
    /// The copy folder does not exist any more.
    case folderMissing
}

/// Copies original photo files into the copy folder. Never overwrites,
/// never touches the original.
public struct CopyService: Sendable {
    public init() {}

    public func copy(_ file: PhotoFile, to folder: URL) -> CopyOutcome {
        guard folderExists(folder) else { return .folderMissing }
        switch findSlot(for: file, in: folder) {
        case .already:
            return .alreadyThere
        case .free(let dest, let index):
            // Copy under a hidden temporary name first, then rename into place, so a
            // copy cut short (card pulled, disk full) never leaves a half file under the real name.
            // copyItem keeps the file dates; moveItem fails rather than overwrite.
            let fm = FileManager.default
            let temp = folder.appendingPathComponent(".\(dest.lastPathComponent).culler-partial-\(UUID().uuidString)")
            do {
                try fm.copyItem(at: file.url, to: temp)
                try fm.moveItem(at: temp, to: dest)
                return index == 0 ? .copied(dest) : .renamed(dest)
            } catch {
                try? fm.removeItem(at: temp)
                return .failed(Self.message(for: error))
            }
        }
    }

    /// True if this photo (same name, or NAME_n, with the same size and date) is in `folder`.
    public func isAlreadyCopied(_ file: PhotoFile, in folder: URL) -> Bool {
        guard folderExists(folder) else { return false }
        if case .already = findSlot(for: file, in: folder) { return true }
        return false
    }

    private enum Slot {
        case already
        case free(URL, Int)
    }

    /// Walks NAME.EXT, NAME_1.EXT, NAME_2.EXT… until it finds the same photo
    /// (same size and modification date) or a free name. Size alone is not
    /// enough: uncompressed RAWs from two cameras can have identical sizes.
    private func findSlot(for file: PhotoFile, in folder: URL) -> Slot {
        let base = (file.name as NSString).deletingPathExtension
        let ext = (file.name as NSString).pathExtension
        var index = 0
        while true {
            let name = index == 0 ? file.name : "\(base)_\(index)" + (ext.isEmpty ? "" : ".\(ext)")
            let candidate = folder.appendingPathComponent(name)
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: candidate.path) else {
                return .free(candidate, index)
            }
            if (attrs[.size] as? NSNumber)?.int64Value == file.size,
               let date = attrs[.modificationDate] as? Date,
               abs(date.timeIntervalSince(file.modified)) <= 2 {  // exFAT cards store dates in 2 s steps
                return .already
            }
            index += 1
        }
    }

    private func folderExists(_ folder: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDir) && isDir.boolValue
    }

    private static func message(for error: Error) -> String {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain {
            switch ns.code {
            case NSFileWriteOutOfSpaceError: return "Not enough space in the copy folder."
            case NSFileReadNoSuchFileError, NSFileNoSuchFileError: return "The photo is no longer there (card or drive removed?)."
            case NSFileWriteNoPermissionError: return "No permission to write in the copy folder."
            default: break
            }
        }
        return ns.localizedDescription
    }
}
