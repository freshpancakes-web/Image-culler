import AppKit
import CullerCore
import SwiftUI

/// One folder in the tree. Its subfolders are read only when it is expanded.
@MainActor
final class FolderNode: ObservableObject, Identifiable {
    let url: URL
    let name: String
    let icon: String
    @Published private(set) var children: [FolderNode]?
    /// Unfolded in the list. Unfolding reads the subfolders (again, so new folders show up).
    @Published var isExpanded = false {
        didSet { if isExpanded && !oldValue { loadChildren() } }
    }

    nonisolated var id: URL { url }

    init(url: URL, name: String? = nil, icon: String = "folder") {
        self.url = url
        self.name = name ?? FileManager.default.displayName(atPath: url.path)
        self.icon = icon
    }

    /// Reads the subfolders (again, so new folders show up).
    func loadChildren() {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys,
                                                                 options: [.skipsHiddenFiles])) ?? []
        children = urls
            .filter {
                let values = try? $0.resourceValues(forKeys: Set(keys))
                return values?.isDirectory == true && values?.isPackage != true
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { url in children?.first { $0.url == url } ?? FolderNode(url: url) }
    }
}

/// Home folder plus every external drive / memory card, updated when one is plugged in or ejected.
/// Also keeps the keyboard highlight of the folder list.
@MainActor
final class FolderRoots: ObservableObject {
    @Published private(set) var nodes: [FolderNode] = []
    /// The row the arrow keys are on (shown while the folder list has the focus).
    @Published var highlighted: URL?
    private var observers: [NSObjectProtocol] = []

    init() {
        reload()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.reload() }
            })
        }
    }

    func reload() {
        // Reuse existing nodes so expanded folders stay filled when a card is inserted.
        let existing = Dictionary(nodes.map { ($0.url, $0) }, uniquingKeysWith: { a, _ in a })
        let home = FileManager.default.homeDirectoryForCurrentUser
        var roots = [existing[home] ?? FolderNode(url: home, icon: "house")]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey],
                                                            options: [.skipHiddenVolumes]) ?? []
        for volume in volumes where volume.path != "/" {
            roots.append(existing[volume] ?? FolderNode(url: volume, icon: "externaldrive"))
        }
        nodes = roots
    }

    /// Every row the list shows right now, top to bottom.
    func visibleRows() -> [OutlineRow<URL>] {
        var rows: [OutlineRow<URL>] = []
        func add(_ node: FolderNode, depth: Int) {
            rows.append(OutlineRow(id: node.url, depth: depth, isExpanded: node.isExpanded))
            if node.isExpanded {
                for child in node.children ?? [] { add(child, depth: depth + 1) }
            }
        }
        for node in nodes { add(node, depth: 0) }
        return rows
    }

    /// Puts the highlight on `folder` if nothing visible is highlighted yet.
    func highlightIfNeeded(_ folder: URL?) {
        let rows = visibleRows()
        if let highlighted, rows.contains(where: { $0.id == highlighted }) { return }
        highlighted = folder.flatMap { url in rows.first { $0.id.standardizedFileURL == url.standardizedFileURL }?.id }
            ?? rows.first?.id
    }

    /// Carries out a folder-list key. Returns the folder to open, if any.
    func perform(_ command: CullerCommand) -> URL? {
        switch FolderOutline.action(for: command, rows: visibleRows(), highlighted: highlighted) {
        case .none: return nil
        case .highlight(let url): highlighted = url
        case .openAndExpand(let url):
            node(for: url)?.isExpanded = true
            return url
        case .highlightAndOpen(let url):
            highlighted = url
            return url
        case .collapse(let url): node(for: url)?.isExpanded = false
        case .open(let url): return url
        }
        return nil
    }

    private func node(for url: URL) -> FolderNode? {
        func find(in list: [FolderNode]) -> FolderNode? {
            for node in list {
                if node.url == url { return node }
                if node.isExpanded, let found = find(in: node.children ?? []) { return found }
            }
            return nil
        }
        return find(in: nodes)
    }
}

struct FolderTreeView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var tree: FolderRoots

    var body: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(tree.nodes) { node in
                    FolderRow(node: node, tree: tree)
                }
            }
            .listStyle(.sidebar)
            .onChange(of: tree.highlighted) { _, url in
                if let url { proxy.scrollTo(url) }
            }
        }
        .overlay(FocusRing(isActive: model.focus == .folders))
    }
}

/// The blue outline around the part of the window that the keys go to.
struct FocusRing: View {
    let isActive: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 7)
            .strokeBorder(Color.accentColor.opacity(isActive ? 0.75 : 0), lineWidth: 3)
            .padding(2)
            .animation(.easeOut(duration: 0.12), value: isActive)
            .allowsHitTesting(false)
    }
}

struct FolderRow: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var node: FolderNode
    @ObservedObject var tree: FolderRoots

    var body: some View {
        DisclosureGroup(isExpanded: $node.isExpanded) {
            ForEach(node.children ?? []) { child in
                FolderRow(node: child, tree: tree)
            }
        } label: {
            Label(node.name, systemImage: node.icon)
                .lineLimit(1)
                .foregroundStyle(isHighlighted ? Color.white : Color.primary)
                .padding(.vertical, 1)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isHighlighted ? Color.accentColor : isOpen ? Color.accentColor.opacity(0.25) : .clear)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    tree.highlighted = node.url
                    model.focus = .folders
                    model.open(folder: node.url)
                    node.isExpanded = true
                }
                .id(node.url)
        }
        .onAppear {
            // Unfold the path down to the open folder.
            if let folder = model.folder, folder.path.hasPrefix(node.url.path + "/") {
                node.isExpanded = true
            }
        }
    }

    private var isOpen: Bool { model.folder?.standardizedFileURL == node.url.standardizedFileURL }
    /// The arrow-key highlight, shown only while the folder list has the focus.
    private var isHighlighted: Bool { model.focus == .folders && tree.highlighted == node.url }
}
