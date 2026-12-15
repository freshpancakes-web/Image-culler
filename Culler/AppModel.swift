import AppKit
import CullerCore
import SwiftUI

/// Progress of the "Preparing 212 of 500" indicator in the toolbar.
struct PrepareProgress: Equatable {
    var done: Int
    var total: Int
    var startedAt: Date

    /// Rough time left, e.g. "about 12 s left".
    var estimate: String? {
        guard done >= 3, done < total else { return nil }
        let perPhoto = Date().timeIntervalSince(startedAt) / Double(done)
        let left = Int((perPhoto * Double(total - done)).rounded())
        return left < 60 ? "about \(max(1, left)) s left" : "about \(left / 60) min \(left % 60) s left"
    }
}

/// A short message at the bottom of the window ("Copied 3 to Keepers").
struct Toast: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let isError: Bool
}

/// Which part of the browser window the keys go to (Tab switches).
enum BrowserFocus {
    case folders, grid
}

/// Everything the browser window shows, and the actions it can take.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var folder: URL?
    /// Every supported photo in the folder, before the format filter.
    @Published private(set) var allFiles: [PhotoFile] = []
    /// The photos shown (after the format filter).
    @Published private(set) var files: [PhotoFile] = []
    @Published var selection: Set<PhotoFile.ID> = []
    /// The photo shown in the preview pane and moved by the arrow keys.
    @Published var current: PhotoFile.ID?
    @Published private(set) var preparing: PrepareProgress?
    @Published private(set) var failed: Set<PhotoFile.ID> = []
    /// Photos whose preview was made since the folder opened, so their thumbnail reloads.
    @Published private(set) var ready: Set<PhotoFile.ID> = []
    @Published private(set) var copied: Set<PhotoFile.ID> = []
    @Published private(set) var copyFolder: URL?
    @Published private(set) var formatFilter: FormatFilter
    @Published var toast: Toast?
    /// Bumped when previews were (re)made, so image views reload.
    @Published private(set) var imagesVersion = 0
    @Published private(set) var scanError: String?

    let cache: PreviewCache
    let settings: AppSettings
    let copier = CopyService()
    /// Copies run one at a time through this queue.
    let copyQueue = CopyQueue()
    private var copiedGeneration = 0
    /// Grid thumbnails.
    let thumbnails = ImageLoader(countLimit: 600)
    /// The preview pane (big images, keep few).
    let previews = ImageLoader(countLimit: 6, maxPixel: 1200)

    /// Number of thumbnail columns, set by the grid (used by up/down arrows).
    var gridColumns = 4
    @Published var focus: BrowserFocus = .grid
    /// The folder list on the left (drives, expanded folders, arrow-key highlight).
    let folderTree = FolderRoots()
    /// Set by the app: opens the full-screen view at an index of `files`.
    var openFullScreen: ((Int) -> Void)?
    /// Set while full screen is open: a photo's preview was made (false: it failed).
    var onPhotoPrepared: ((PhotoFile, Bool) -> Void)?

    private var prepareTask: Task<Void, Never>?
    /// Makes the shown photos' previews; kept after Stop so the photo being looked at still gets made.
    private var preparer: FolderPreparer?
    /// Finished photos not yet shown in the grid (it updates at most 10 times a second).
    private var finishedBatch: [(PhotoFile, Bool)] = []
    /// Increases with every preparation, so late updates from an old one are ignored.
    private var prepareGeneration = 0
    private var anchor: PhotoFile.ID?
    private var toastTask: Task<Void, Never>?
    private var pruneTimer: Timer?

    init(cache: PreviewCache = PreviewCache(root: PreviewCache.defaultRoot()), settings: AppSettings = AppSettings()) {
        self.cache = cache
        self.settings = settings
        self.copyFolder = settings.copyFolder
        self.formatFilter = settings.formatFilter
    }

    // MARK: Launch

    func start() {
        if let last = settings.lastFolder, FileManager.default.fileExists(atPath: last.path) {
            open(folder: last)
        }
        pruneCache()
        // Test hook: CULLER_OPEN_FULLSCREEN=<seconds> opens full screen that long after launch.
        if let delay = ProcessInfo.processInfo.environment["CULLER_OPEN_FULLSCREEN"].flatMap(Double.init) {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                self?.openCurrentFullScreen()
            }
        }
        pruneTimer = Timer.scheduledTimer(withTimeInterval: 24 * 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pruneCache() }
        }
    }

    /// Removes old previews in the background, never those of the open folder.
    func pruneCache() {
        let cache = cache
        let protected = Set(allFiles.map { cache.key(for: $0) })
        Task.detached(priority: .background) {
            _ = try? cache.prune(protecting: protected)
        }
    }

    func clearCache() {
        prepareTask?.cancel()
        try? cache.clear()
        thumbnails.removeAll()
        previews.removeAll()
        if let folder { open(folder: folder) }
    }

    // MARK: Folder

    var currentFile: PhotoFile? { files.first { $0.id == current } }
    var currentIndex: Int? { files.firstIndex { $0.id == current } }

    func open(folder: URL) {
        let isNewFolder = folder != self.folder
        self.folder = folder
        settings.lastFolder = folder
        scanError = nil
        do {
            allFiles = try scanFolder(folder)
        } catch {
            allFiles = []
            scanError = "Can't read this folder."
        }
        if isNewFolder {
            selection = []
            current = nil
            failed = []
        }
        applyFilter()
        prepareVisible()
        if isNewFolder {
            // Browsing the grid counts as use, so the 7-day cleanup keeps this folder's previews.
            let cache = cache, files = allFiles
            Task.detached(priority: .background) { files.forEach(cache.touch) }
            pruneCache()
        }
    }

    func refresh() {
        guard let folder else { return }
        open(folder: folder)
    }

    func setFormat(_ ext: String, shown: Bool) {
        var filter = formatFilter
        if shown { filter.hidden.remove(ext) } else { filter.hidden.insert(ext) }
        setFilter(filter)
    }

    func showAllFormats() { setFilter(FormatFilter()) }

    private func setFilter(_ filter: FormatFilter) {
        formatFilter = filter
        settings.formatFilter = filter
        applyFilter()
        prepareVisible()
    }

    private func applyFilter() {
        files = formatFilter.apply(allFiles)
        let visible = Set(files.map(\.id))
        selection = selection.intersection(visible)
        if current == nil || !visible.contains(current!) {
            current = files.first?.id
            selection = current.map { [$0] } ?? []
            anchor = current
        }
        updateCopied()
    }

    /// Makes previews for the shown photos that aren't cached yet, in the
    /// background, starting around the current photo. The grid stays usable.
    private func prepareVisible() {
        prepareTask?.cancel()
        prepareTask = nil
        prepareGeneration += 1
        let generation = prepareGeneration
        imagesVersion += 1
        ready = []
        finishedBatch = []
        let onFinished: @Sendable (PhotoFile, Bool) -> Void = { [weak self] file, ok in
            Task { @MainActor in self?.photoFinished(file, ok: ok, generation: generation) }
        }
        let preparer = FolderPreparer(files: files, cache: cache, renderer: ImageIOPreviewRenderer(),
                                      maxPixel: Self.screenPixels(), onFinished: onFinished)
        self.preparer = preparer
        if let index = currentIndex { prioritise(index) }

        let todo = files.filter { !cache.contains($0) }.count
        guard todo > 0 else {
            preparing = nil
            return
        }
        preparing = PrepareProgress(done: 0, total: todo, startedAt: Date())
        let started = Date()
        prepareTask = Task { [weak self] in
            let result = await preparer.run()
            Self.logTiming("prepare files=\(todo) prepared=\(result.prepared) failed=\(result.failed.count) seconds=\(String(format: "%.1f", Date().timeIntervalSince(started))) maxPixel=\(Self.screenPixels()) cores=\(ProcessInfo.processInfo.activeProcessorCount)")
            guard let self, generation == self.prepareGeneration, !Task.isCancelled else { return }
            self.preparing = nil
        }
    }

    /// Prepare the photo at `index` of `files` and its neighbours next.
    func prioritise(_ index: Int) {
        guard let preparer else { return }
        Task { await preparer.prioritise(around: index) }
    }

    private func photoFinished(_ file: PhotoFile, ok: Bool, generation: Int) {
        guard generation == prepareGeneration else { return }
        onPhotoPrepared?(file, ok)
        finishedBatch.append((file, ok))
        guard finishedBatch.count == 1 else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            self?.showFinished()
        }
    }

    private func showFinished() {
        let batch = finishedBatch
        finishedBatch = []
        for (file, ok) in batch {
            if ok { ready.insert(file.id) } else { failed.insert(file.id) }
        }
        preparing?.done += batch.count
    }

    /// Stops preparing the rest of the folder; finished previews are kept.
    func cancelPreparing() {
        prepareTask?.cancel()
        prepareTask = nil
        preparing = nil
    }

    /// Appends a line to the file named by CULLER_LATENCY_LOG (testing only).
    nonisolated static func logTiming(_ line: String) {
        guard let path = ProcessInfo.processInfo.environment["CULLER_LATENCY_LOG"] else { return }
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data((line + "\n").utf8))
            try? handle.close()
        } else {
            try? (line + "\n").write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    /// Longest pixel side of the largest connected display.
    static func screenPixels() -> Int {
        let sides = NSScreen.screens.map { max($0.frame.width, $0.frame.height) * $0.backingScaleFactor }
        return Int(sides.max() ?? 2560)
    }

    // MARK: Selection

    /// A click on a thumbnail. Shift extends a range, Cmd adds/removes.
    func click(_ file: PhotoFile, shift: Bool, command: Bool) {
        if shift, let anchor, let from = files.firstIndex(where: { $0.id == anchor }),
           let to = files.firstIndex(of: file) {
            selection = Set(files[min(from, to)...max(from, to)].map(\.id))
        } else if command {
            if selection.contains(file.id) { selection.remove(file.id) } else { selection.insert(file.id) }
            anchor = file.id
        } else {
            selection = [file.id]
            anchor = file.id
        }
        current = file.id
        if let index = files.firstIndex(of: file) { prioritise(index) }
    }

    /// Moves the current photo by `delta` places (arrow keys). Shift extends the selection.
    func move(by delta: Int, extend: Bool = false) {
        guard !files.isEmpty else { return }
        let index = currentIndex ?? 0
        select(index: min(max(0, index + delta), files.count - 1), extend: extend)
    }

    func select(index: Int, extend: Bool = false) {
        guard files.indices.contains(index) else { return }
        let file = files[index]
        if extend, let anchor, let from = files.firstIndex(where: { $0.id == anchor }) {
            selection = Set(files[min(from, index)...max(from, index)].map(\.id))
        } else {
            selection = [file.id]
            anchor = file.id
        }
        current = file.id
        prioritise(index)
    }

    // MARK: Commands (from the keyboard table)

    func perform(_ command: CullerCommand) {
        switch command {
        case .first: select(index: 0)
        case .last: select(index: files.count - 1)
        case .openFullScreen: openCurrentFullScreen()
        case .copy: Task { await copySelected(chooseFolder: false) }
        case .changeCopyFolder: Task { await copySelected(chooseFolder: true) }
        case .refresh: refresh()
        case .cancelPreparation: if preparing != nil { cancelPreparing() }
        case .switchFocus:
            focus = focus == .grid ? .folders : .grid
            if focus == .folders { folderTree.highlightIfNeeded(folder) }
        case .folderUp, .folderDown, .folderExpand, .folderCollapse, .openFolder:
            if let url = folderTree.perform(command) {
                open(folder: url)
                // Return hands the keys to the thumbnails; → stays in the list.
                if command == .openFolder { focus = .grid }
            }
        default: break
        }
    }

    func openCurrentFullScreen() {
        guard !files.isEmpty else { return }
        openFullScreen?(currentIndex ?? 0)
    }

    /// Called when full screen closes: select the photo it ended on.
    func fullScreenClosed(at index: Int) {
        focus = .grid   // arrows carry on from this photo
        select(index: index)
        updateCopied()
    }

    // MARK: Copying

    /// Copies the selected photos (in folder order) and shows a summary.
    func copySelected(chooseFolder: Bool) async {
        let chosen = files.filter { selection.contains($0.id) }
        guard !chosen.isEmpty else { return }
        if let summary = await copy(chosen, chooseFolder: chooseFolder, onStart: { [weak self] folder in
            self?.showProgress(chosen.count == 1 ? "Copying to \(folder)…" : "Copying \(chosen.count) photos to \(folder)…")
        }) {
            showToast(summary)
        } else {
            toast = nil   // picker cancelled: drop the "Copying…" message
        }
    }

    /// Copies `photos` to the copy folder, asking for a folder first when there
    /// is none, when asked to, or when it has gone missing. Nil if the person
    /// cancelled the folder picker.
    func copy(_ photos: [PhotoFile], chooseFolder: Bool, onStart: ((String) -> Void)? = nil) async -> CopySummary? {
        if chooseFolder || copyFolder == nil {
            guard pickCopyFolder() else { return nil }
        } else if let missing = copyFolder, !FileManager.default.fileExists(atPath: missing.path) {
            // Ask before onStart, so full screen has shown the menu bar for the picker.
            guard pickCopyFolder(message: "The copy folder \(missing.lastPathComponent) can't be found. Choose where to copy photos.")
            else { return nil }
        }
        guard var folder = copyFolder else { return nil }
        onStart?(folder.lastPathComponent)
        var outcomes = await copyQueue.copy(photos, to: folder)
        var summary = CopySummary(outcomes: outcomes, folderName: folder.lastPathComponent)
        if summary.needsFolder {
            guard pickCopyFolder(message: "The copy folder \(folder.lastPathComponent) can't be found. Choose where to copy photos.") ,
                  let newFolder = copyFolder else { return nil }
            folder = newFolder
            onStart?(folder.lastPathComponent)
            outcomes = await copyQueue.copy(photos, to: folder)
            summary = CopySummary(outcomes: outcomes, folderName: folder.lastPathComponent)
        }
        // Mark copied photos at once (✓), then re-check the folder in the background.
        for (photo, outcome) in zip(photos, outcomes) {
            switch outcome {
            case .copied, .renamed, .alreadyThere: copied.insert(photo.id)
            default: break
            }
        }
        updateCopied()
        return summary
    }

    /// Shows a folder picker. Returns false if cancelled.
    @discardableResult
    func pickCopyFolder(message: String = "Choose the folder that C copies photos to.") -> Bool {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Use This Folder"
        panel.message = message
        if let copyFolder { panel.directoryURL = copyFolder }
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        copyFolder = url
        settings.copyFolder = url
        updateCopied()
        return true
    }

    func isCopied(_ file: PhotoFile) -> Bool { copied.contains(file.id) }

    /// Recomputes which shown photos are already in the copy folder (✓ marks).
    /// Runs in the background: the copy folder may be on a slow or sleeping disk.
    func updateCopied() {
        copiedGeneration += 1
        let generation = copiedGeneration
        guard let copyFolder else {
            copied = []
            return
        }
        let files = files, copier = copier
        Task { [weak self] in
            let found = await Task.detached(priority: .utility) {
                Set(files.filter { copier.isAlreadyCopied($0, in: copyFolder) }.map(\.id))
            }.value
            guard let self, generation == self.copiedGeneration else { return }
            self.copied = found
        }
    }

    // MARK: Messages

    func showToast(_ summary: CopySummary) {
        toastTask?.cancel()
        toast = Toast(text: summary.text, isError: summary.isError)
        guard !summary.isError else { return }
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    /// A message that stays until replaced (e.g. "Copying 12 photos…").
    func showProgress(_ text: String) {
        toastTask?.cancel()
        toast = Toast(text: text, isError: false)
    }

    /// Any key press clears an error message.
    func keyPressed() {
        if toast?.isError == true { toast = nil }
    }
}
