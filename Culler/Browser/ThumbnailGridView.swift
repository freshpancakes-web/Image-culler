import AppKit
import CullerCore
import SwiftUI

/// Thumbnails of the folder's photos, with file names, selection and ✓ marks.
struct ThumbnailGridView: View {
    @EnvironmentObject private var model: AppModel
    static let cellWidth: CGFloat = 168
    static let spacing: CGFloat = 8
    static let padding: CGFloat = 12

    var body: some View {
        if model.files.isEmpty {
            EmptyStateView()
        } else {
            GeometryReader { geo in
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.cellWidth), spacing: Self.spacing),
                                                 count: columns(for: geo.size.width)),
                                  spacing: Self.spacing) {
                            ForEach(model.files) { file in
                                ThumbnailCell(file: file,
                                              isSelected: model.selection.contains(file.id),
                                              isCurrent: model.current == file.id,
                                              isCopied: model.isCopied(file),
                                              failed: model.failed.contains(file.id),
                                              ready: model.ready.contains(file.id),
                                              version: model.imagesVersion)
                                    .id(file.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { tapped(file) }
                            }
                        }
                        .padding(Self.padding)
                    }
                    .background(Color(nsColor: .underPageBackgroundColor))
                    .onChange(of: model.current) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                    .onAppear {
                        model.gridColumns = columns(for: geo.size.width)
                        if let id = model.current { proxy.scrollTo(id, anchor: .center) }
                    }
                    .onChange(of: geo.size.width) { _, width in
                        model.gridColumns = columns(for: width)
                    }
                }
            }
        }
    }

    private func columns(for width: CGFloat) -> Int {
        max(1, Int((width - 2 * Self.padding + Self.spacing) / (Self.cellWidth + Self.spacing)))
    }

    private func tapped(_ file: PhotoFile) {
        model.focus = .grid
        let flags = NSEvent.modifierFlags
        if (NSApp.currentEvent?.clickCount ?? 1) >= 2 {
            model.select(index: model.files.firstIndex(of: file) ?? 0)
            model.openCurrentFullScreen()
        } else {
            model.click(file, shift: flags.contains(.shift), command: flags.contains(.command))
        }
    }
}

struct ThumbnailCell: View {
    @EnvironmentObject private var model: AppModel
    let file: PhotoFile
    let isSelected: Bool
    let isCurrent: Bool
    let isCopied: Bool
    let failed: Bool
    /// Becomes true when the preview is made in the background, so the cell loads it.
    let ready: Bool
    let version: Int
    @State private var image: NSImage?

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.medium)
                            .aspectRatio(contentMode: .fit)
                    } else if failed {
                        VStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.title2)
                            Text("Can't preview")
                                .font(.caption)
                        }
                        .foregroundStyle(.secondary)
                    } else {
                        Color.secondary.opacity(0.08)
                    }
                }
                .frame(width: 156, height: 118)

                if isCopied {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white, .green)
                        .shadow(radius: 1)
                        .padding(4)
                        .help("Already in the copy folder")
                }
            }
            Text(file.name)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 4)
        }
        .padding(6)
        .frame(width: ThumbnailGridView.cellWidth)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor.opacity(isCurrent ? 0.9 : 0.6) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isCurrent && !isSelected ? Color.accentColor : .clear, lineWidth: 2)
        )
        .task(id: "\(file.id.path)#\(version)#\(ready)") {
            await load()
        }
    }

    private func load() async {
        let url = model.cache.thumbnailURL(for: file)
        if let cached = model.thumbnails.cached(url) {
            image = cached
            return
        }
        guard model.cache.contains(file) else {
            image = nil
            return
        }
        image = await model.thumbnails.load(url)
    }
}

/// "No photos in this folder" and friends.
struct EmptyStateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: model.folder == nil ? "folder" : "photo.on.rectangle.angled")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.title3)
                .foregroundStyle(.secondary)
            if let hint {
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var title: String {
        if model.folder == nil { return "Choose a folder on the left" }
        if let error = model.scanError { return error }
        if !model.allFiles.isEmpty { return "All photos are hidden by the format filter" }
        return "No photos in this folder"
    }

    private var hint: String? {
        if model.folder == nil { return "or click Open Folder in the toolbar" }
        if model.scanError == nil && !model.allFiles.isEmpty { return "Use the Formats menu in the toolbar to show them" }
        return nil
    }
}
