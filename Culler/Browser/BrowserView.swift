import AppKit
import CullerCore
import SwiftUI

/// The main window: folder tree and preview on the left, thumbnails on the right.
struct BrowserView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            VSplitView {
                FolderTreeView(tree: model.folderTree)
                    .frame(minHeight: 200, maxHeight: .infinity)
                PreviewPane()
                    .frame(minHeight: 180, idealHeight: 260, maxHeight: 420)
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 280, max: 420)
        } detail: {
            ZStack {
                ThumbnailGridView()
                    .overlay(FocusRing(isActive: model.focus == .grid))
                ToastOverlay()
            }
        }
        .navigationTitle(model.folder?.lastPathComponent ?? "Culler")
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem(placement: .status) {
                if let progress = model.preparing {
                    PreparingStatus(progress: progress)
                }
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Self.chooseFolder(model)
                } label: {
                    Label("Open Folder", systemImage: "folder")
                }
                .help("Open a folder of photos")
                FormatFilterMenu()
                Button {
                    model.pickCopyFolder()
                } label: {
                    Label("Copy to: \(model.copyFolder?.lastPathComponent ?? "not set")", systemImage: "doc.on.doc")
                        .labelStyle(.titleAndIcon)
                }
                .help("The folder C copies photos to (Shift+C to change)")
            }
        }
        .background(BrowserKeyMonitor(model: model))
    }

    private var subtitle: String {
        guard model.folder != nil else { return "" }
        let shown = model.files.count, all = model.allFiles.count
        return shown == all ? "\(all) photos" : "\(shown) of \(all) photos shown"
    }

    /// "Open Folder…" picker.
    static func chooseFolder(_ model: AppModel) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Open"
        if let folder = model.folder { panel.directoryURL = folder }
        if panel.runModal() == .OK, let url = panel.url {
            model.open(folder: url)
        }
    }
}

/// Short message at the bottom ("Copied 3 to Keepers"); red for errors.
struct ToastOverlay: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack {
            Spacer()
            if let toast = model.toast {
                Text(toast.text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(toast.isError ? Color.red.opacity(0.92) : Color.black.opacity(0.78)))
                    .padding(.bottom, 24)
                    .transition(.opacity)
                    .id(toast.id)
            }
        }
        .animation(.easeOut(duration: 0.15), value: model.toast)
        .allowsHitTesting(false)
    }
}

/// Sends the browser window's key presses through the command table.
struct BrowserKeyMonitor: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> KeyMonitorView {
        let view = KeyMonitorView()
        view.model = model
        return view
    }

    func updateNSView(_ nsView: KeyMonitorView, context: Context) {}

    final class KeyMonitorView: NSView {
        weak var model: AppModel?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.handle(event) ?? event
            }
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard let model, let window, event.window === window,
                  window.attachedSheet == nil, NSApp.modalWindow == nil,
                  let press = KeyPress(event: event) else { return event }
            model.keyPressed()
            if event.isARepeat, case .character = press.key { return nil }

            let context: ViewContext = model.focus == .folders ? .folders : .browser
            if let command = Commands.command(for: press, in: context) {
                MainActor.assumeIsolated { model.perform(command) }
                return nil
            }
            // Arrow keys move the selection in the grid (Shift extends it).
            guard context == .browser, !press.command else { return event }
            switch press.key {
            case .left: model.move(by: -1, extend: press.shift)
            case .right: model.move(by: 1, extend: press.shift)
            case .up: model.move(by: -model.gridColumns, extend: press.shift)
            case .down: model.move(by: model.gridColumns, extend: press.shift)
            default: return event
            }
            return nil
        }

        deinit {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
    }
}
