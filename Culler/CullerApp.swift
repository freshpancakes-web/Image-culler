import CullerCore
import SwiftUI

@main
struct CullerApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Culler", id: "browser") {
            BrowserView()
                .environmentObject(model)
                .frame(minWidth: 900, minHeight: 600)
                .onAppear {
                    FullScreenPresenter.shared.attach(to: model)
                    model.start()
                }
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Photos") {
                Button("Open Folder…") { BrowserView.chooseFolder(model) }
                Button("Refresh Folder") { model.refresh() }
                Button("Change Copy Folder…") { model.pickCopyFolder() }
                Divider()
                Button("Clear Preview Cache") { model.clearCache() }
            }
        }
    }
}
