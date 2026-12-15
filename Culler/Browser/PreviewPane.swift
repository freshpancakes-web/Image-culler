import CullerCore
import SwiftUI

/// Larger preview of the current photo, bottom-left.
struct PreviewPane: View {
    @EnvironmentObject private var model: AppModel
    @State private var image: NSImage?

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Color.black
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else if let file = model.currentFile, model.failed.contains(file.id) {
                    Text("Can't preview \(file.name)")
                        .foregroundStyle(.secondary)
                }
            }
            if let file = model.currentFile {
                Text("\(file.name) · \(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(8)
        .task(id: "\(model.current?.path ?? "")#\(model.imagesVersion)#\(model.current.map(model.ready.contains) ?? false)") {
            guard let file = model.currentFile, model.cache.contains(file) else {
                image = nil
                return
            }
            let url = model.cache.previewURL(for: file)
            if let cached = model.previews.cached(url) {
                image = cached
            } else {
                image = await model.previews.load(url)
            }
        }
    }
}
