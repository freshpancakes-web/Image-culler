import Foundation

/// One visible row of the folder list, top to bottom.
public struct OutlineRow<ID: Hashable>: Equatable {
    public let id: ID
    /// 0 for the home folder and drives, 1 for their subfolders, and so on.
    public let depth: Int
    public let isExpanded: Bool

    public init(id: ID, depth: Int, isExpanded: Bool) {
        self.id = id
        self.depth = depth
        self.isExpanded = isExpanded
    }
}

/// What a folder-list key should do.
public enum OutlineAction<ID: Hashable>: Equatable {
    case none
    case highlight(ID)
    /// Unfold the folder and show its photos (like clicking it).
    case openAndExpand(ID)
    /// Move the highlight there and show that folder's photos.
    case highlightAndOpen(ID)
    case collapse(ID)
    case open(ID)
}

/// Arrow-key movement in the folder list (like Finder's list view):
/// ↑/↓ move the highlight without opening anything, → opens and unfolds a
/// folded folder (or steps into and opens the first subfolder of an unfolded one),
/// ← collapses (or jumps to the parent), Return opens.
public enum FolderOutline {
    public static func action<ID>(for command: CullerCommand, rows: [OutlineRow<ID>],
                                  highlighted: ID?) -> OutlineAction<ID> {
        guard let first = rows.first else { return .none }
        guard let id = highlighted, let index = rows.firstIndex(where: { $0.id == id }) else {
            // Nothing highlighted (or it was folded away): start at the top.
            switch command {
            case .folderUp, .folderDown, .folderExpand, .folderCollapse: return .highlight(first.id)
            default: return .none
            }
        }
        let row = rows[index]
        switch command {
        case .folderUp:
            return index > 0 ? .highlight(rows[index - 1].id) : .none
        case .folderDown:
            return index + 1 < rows.count ? .highlight(rows[index + 1].id) : .none
        case .folderExpand:
            guard row.isExpanded else { return .openAndExpand(row.id) }
            if index + 1 < rows.count, rows[index + 1].depth == row.depth + 1 {
                return .highlightAndOpen(rows[index + 1].id)
            }
            return .none
        case .folderCollapse:
            if row.isExpanded { return .collapse(row.id) }
            if let parent = rows[..<index].last(where: { $0.depth < row.depth }) {
                return .highlight(parent.id)
            }
            return .none
        case .openFolder:
            return .open(row.id)
        default:
            return .none
        }
    }
}
