import CullerCore
import SwiftUI

/// Toolbar menu: a checkbox per file format present in the folder, plus "All".
struct FormatFilterMenu: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let formats = FormatFilter.formats(in: model.allFiles)
        let shown = formats.filter { !model.formatFilter.hidden.contains($0) }
        Menu {
            Button("Show All Formats") { model.showAllFormats() }
            Divider()
            ForEach(formats, id: \.self) { ext in
                Toggle(ext, isOn: Binding(
                    get: { !model.formatFilter.hidden.contains(ext) },
                    set: { model.setFormat(ext, shown: $0) }
                ))
            }
        } label: {
            Label(shown.count == formats.count ? "Formats: All" : "Formats: \(shown.count) of \(formats.count)",
                  systemImage: "line.3.horizontal.decrease.circle")
                .labelStyle(.titleAndIcon)
        }
        .help("Choose which file formats to show")
        .disabled(formats.isEmpty)
    }
}
