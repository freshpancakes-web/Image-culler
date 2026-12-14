import AppKit
import SwiftUI

/// One folder in the tree. Its subfolders are read only when it is expanded.
@MainActor
final class FolderNode: ObservableObject, Identifiable {
    let url: URL
    let name: String
    let icon: String
    @Published private(set) var children: [FolderNode]?

    nonisolated var id: URL { url }

    init(url: URL, name: String? = nil, icon: String = "folder") {
        self.url = url
        self.name = name ?? FileManager.default.displayName(atPath: url.path)
        self.icon = icon
    }

    func loadChildren() {
        guard children == nil else { return }
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys,
                                                                 options: [.skipsHiddenFiles])) ?? []
        children = urls
            .filter {
                let values = try? $0.resourceValues(forKeys: Set(keys))
                return values?.isDirectory == true && values?.isPackage != true
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { FolderNode(url: $0) }
    }
}

/// Home folder plus every external drive / memory card, updated when one is plugged in or ejected.
@MainActor
final class FolderRoots: ObservableObject {
    @Published private(set) var nodes: [FolderNode] = []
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
        let home = FileManager.default.homeDirectoryForCurrentUser
        var roots = [FolderNode(url: home, icon: "house")]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey],
                                                            options: [.skipHiddenVolumes]) ?? []
        for volume in volumes where volume.path != "/" {
            roots.append(FolderNode(url: volume, icon: "externaldrive"))
        }
        nodes = roots
    }
}

struct FolderTreeView: View {
    @StateObject private var roots = FolderRoots()

    var body: some View {
        List {
            ForEach(roots.nodes) { node in
                FolderRow(node: node)
            }
        }
        .listStyle(.sidebar)
    }
}

struct FolderRow: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var node: FolderNode
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            ForEach(node.children ?? []) { child in
                FolderRow(node: child)
            }
        } label: {
            Label(node.name, systemImage: node.icon)
                .lineLimit(1)
                .padding(.vertical, 1)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOpen ? Color.accentColor.opacity(0.25) : .clear)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    model.open(folder: node.url)
                    expanded = true
                }
        }
        .onChange(of: expanded) { _, isExpanded in
            if isExpanded { node.loadChildren() }
        }
        .onAppear {
            // Unfold the path down to the open folder.
            if let folder = model.folder, folder.path.hasPrefix(node.url.path + "/") {
                expanded = true
                node.loadChildren()
            }
        }
    }

    private var isOpen: Bool { model.folder?.standardizedFileURL == node.url.standardizedFileURL }
}
