import AppKit
import CullerCore

/// A borderless window that can take keyboard focus.
private final class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// The full-screen culling view: one photo at a time, keyboard driven.
@MainActor
final class FullScreenController: NSWindowController {
    let model: AppModel
    private let files: [PhotoFile]
    private var sequence: PhotoSequence
    let memory: ImageMemoryCache
    let photoView: PhotoView
    private let targetScreen: NSScreen
    private var messageTask: Task<Void, Never>?
    private var errorShowing = false
    private let latency = LatencyLog()
    /// Set once full screen has closed; late copy results must not reopen it.
    private(set) var isClosed = false

    /// Called with the index of the photo shown last, when full screen closes.
    var onExit: ((Int) -> Void)?

    // Zoom state (see FullScreenController+Zoom).
    var isZoomed = false
    var zoomState = ZoomState()

    // Photo info panel: pinned with I (remembered), or shown while the mouse is at the right edge.
    private var infoPinned: Bool
    private var infoHovering = false
    private var infos: [URL: PhotoInfo] = [:]
    private var infoLoading: Set<URL> = []

    init(model: AppModel, files: [PhotoFile], startIndex: Int, screen: NSScreen) {
        self.model = model
        self.files = files
        self.sequence = PhotoSequence(count: files.count, index: startIndex)
        self.targetScreen = screen
        self.infoPinned = model.settings.showInfo
        self.memory = ImageMemoryCache(cache: model.cache)
        let window = KeyableWindow(contentRect: screen.frame, styleMask: [.borderless],
                                   backing: .buffered, defer: false)
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.collectionBehavior = [.fullScreenNone, .moveToActiveSpace]
        photoView = PhotoView(frame: NSRect(origin: .zero, size: screen.frame.size))
        window.contentView = photoView
        super.init(window: window)
        photoView.controller = self
        photoView.navigator.controller = self
        photoView.zoomLabel.controller = self
        memory.onLoaded = { [weak self] file in
            guard let self, self.currentFile == file, !self.isZoomed else { return }
            self.display()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    var currentFile: PhotoFile? { sequence.isEmpty ? nil : files[sequence.index] }
    var index: Int { sequence.index }

    func show() {
        guard let window else { return }
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        window.setFrame(targetScreen.frame, display: true)
        // Notch height on MacBooks with a notch; else the menu bar's height (it slides in at the top).
        photoView.setTopInset(max(targetScreen.safeAreaInsets.top, NSStatusBar.system.thickness))
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(photoView)
        model.onPhotoPrepared = { [weak self] file, ok in self?.memory.prepared(file, ok: ok) }
        NSCursor.setHiddenUntilMouseMoves(true)
        layoutForInfoPanel()
        display()
        latency.startSelfTestIfRequested(self)
        startPinchTestIfRequested()
    }

    /// Test hook: CULLER_PINCHTEST=<magnification per step, e.g. 0.03> pinches in
    /// 40 small steps around a point a third of the way across the screen,
    /// waits 10 s, then pinches back out to fit (what the trackpad sends).
    private func startPinchTestIfRequested() {
        guard let step = ProcessInfo.processInfo.environment["CULLER_PINCHTEST"].flatMap(Double.init) else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            for (steps, sign) in [(40, 1.0), (80, -1.0)] {
                for _ in 0..<steps {
                    guard let self, !self.isClosed else { return }
                    let b = self.photoView.bounds
                    self.pinch(by: CGFloat(step * sign), at: CGPoint(x: b.width / 3, y: b.height / 3))
                    try? await Task.sleep(for: .milliseconds(33))
                }
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }

    /// Back to the thumbnails (Esc or the ✕), with the photo shown last selected.
    func exit() {
        guard !isClosed else { return }
        isClosed = true
        messageTask?.cancel()
        zoomState.task?.cancel()
        photoView.hideCloseButton()
        model.onPhotoPrepared = nil
        NSApp.presentationOptions = []
        window?.orderOut(nil)
        latency.finish()
        onExit?(sequence.index)
    }

    // MARK: Commands

    func handle(_ press: KeyPress, eventTime: TimeInterval?) {
        if errorShowing { hideMessage() }
        guard let command = Commands.command(for: press, in: isZoomed ? .zoomed : .fullScreen) else { return }
        perform(command, eventTime: eventTime)
    }

    func perform(_ command: CullerCommand, eventTime: TimeInterval? = nil) {
        switch command {
        case .next, .previous, .first, .last:
            let before = sequence.index
            sequence.apply(command)
            if sequence.index != before { display(eventTime: eventTime) }
        case .copy: copyCurrent(chooseFolder: false)
        case .changeCopyFolder: copyCurrent(chooseFolder: true)
        case .exitFullScreen: exit()
        case .toggleZoom: toggleZoom(at: nil)
        case .exitZoom: exitZoom()
        case .panLeft: pan(dx: -panStep, dy: 0)
        case .panRight: pan(dx: panStep, dy: 0)
        case .panUp: pan(dx: 0, dy: -panStep)
        case .panDown: pan(dx: 0, dy: panStep)
        case .toggleInfo: toggleInfo()
        case .zoomIn: zoomIn()
        case .zoomOut: zoomOut()
        case .openFullScreen, .refresh, .cancelPreparation, .switchFocus,
             .folderUp, .folderDown, .folderExpand, .folderCollapse, .openFolder: break
        }
    }

    private var panStep: CGFloat { 120 }

    func clicked(at point: CGPoint) {
        if isZoomed { exitZoom() } else { toggleZoom(at: point) }
    }

    // MARK: Showing a photo

    /// Shows the current photo and keeps its neighbours decoded.
    func display(eventTime: TimeInterval? = nil) {
        guard let file = currentFile else {
            photoView.notice.stringValue = "No photos"
            return
        }
        let image = memory.image(for: file)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoView.imageLayer.contents = image
        CATransaction.commit()

        if image != nil {
            photoView.notice.stringValue = ""
        } else if memory.hasFailed(file) || model.failed.contains(file.id) {
            photoView.notice.stringValue = "Can't preview \(file.name)"
        } else {
            photoView.notice.stringValue = "Preparing \(file.name)…"
        }
        updateCorner()

        let neighbours = sequence.prefetchIndices().map { files[$0] }
        memory.keep(current: file, neighbours: neighbours)
        model.prioritise(sequence.index)
        updateInfoPanel(prefetch: neighbours)
        let cache = model.cache
        DispatchQueue.global(qos: .utility).async { cache.touch(file) }

        if let eventTime {
            CATransaction.flush()
            latency.record(ProcessInfo.processInfo.systemUptime - eventTime, blank: image == nil)
        }
    }

    /// "keepers · 37 / 500 ✓"
    func updateCorner() {
        guard let file = currentFile else { return }
        var parts: [String] = []
        if let folder = model.copyFolder {
            let done = model.copied.contains(file.id)
            parts.append("→ \(folder.lastPathComponent)" + (done ? "  ✓" : ""))
        } else {
            parts.append("C: choose copy folder")
        }
        parts.append(sequence.positionText)
        parts.append(file.name)
        photoView.corner.text = parts.joined(separator: "   ·   ")
    }

    // MARK: Photo info panel

    /// Where the photo is drawn: the whole screen, or the part left of the pinned panel.
    var photoArea: CGRect {
        var area = photoView.bounds
        if infoPinned { area.size.width = max(0, area.width - InfoPanel.width) }
        return area
    }

    private func toggleInfo() {
        infoPinned.toggle()
        infoHovering = false
        model.settings.showInfo = infoPinned
        layoutForInfoPanel()
        updateInfoPanel(prefetch: sequence.prefetchIndices().map { files[$0] })
    }

    /// Mouse at the right edge shows the panel over the photo until the mouse leaves it.
    func mouseMoved(to point: CGPoint) {
        guard !infoPinned else { return }
        let width = photoView.bounds.width
        if !infoHovering, point.x >= width - 8 {
            infoHovering = true
            updateInfoPanel(prefetch: [])
        } else if infoHovering, point.x < width - InfoPanel.width {
            infoHovering = false
            updateInfoPanel(prefetch: [])
        }
    }

    private func layoutForInfoPanel() {
        photoView.setRightInset(infoPinned ? InfoPanel.width : 0)
        if isZoomed {
            clampAndApplyZoom()
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            photoView.imageLayer.frame = photoArea
            CATransaction.commit()
        }
    }

    /// Shows or hides the panel and fills it for the current photo. Details are
    /// read in the background (and for the next photos too), never holding up the photo.
    private func updateInfoPanel(prefetch: [PhotoFile]) {
        let visible = infoPinned || infoHovering
        photoView.infoPanel.isHidden = !visible
        if isZoomed { updateNavigator() }   // it moves left of the panel
        guard visible, let file = currentFile else { return }
        photoView.infoPanel.isPinned = infoPinned
        photoView.infoPanel.show(infos[file.url], fileName: file.name)
        for item in [file] + prefetch { loadInfo(item) }
    }

    private func loadInfo(_ file: PhotoFile) {
        guard infos[file.url] == nil, !infoLoading.contains(file.url) else { return }
        infoLoading.insert(file.url)
        Task.detached(priority: .userInitiated) { [weak self] in
            let info = PhotoInfo.read(file)
            await MainActor.run {
                guard let self else { return }
                self.infoLoading.remove(file.url)
                self.infos[file.url] = info
                if self.currentFile == file, !self.photoView.infoPanel.isHidden {
                    self.photoView.infoPanel.show(info, fileName: file.name)
                }
            }
        }
    }

    // MARK: Copying

    private func copyCurrent(chooseFolder: Bool) {
        guard let file = currentFile else { return }
        // The folder picker cannot show above a menu-bar-hiding window, so relax that while it is open.
        // A copy folder that has gone (card ejected) also opens the picker.
        let needsPicker = chooseFolder || model.copyFolder.map { !FileManager.default.fileExists(atPath: $0.path) } ?? true
        if needsPicker { NSApp.presentationOptions = [] }
        Task {
            let summary = await model.copy([file], chooseFolder: chooseFolder, onStart: { folder in
                guard !self.isClosed else { return }
                if needsPicker { self.restoreFullScreen() }
                self.showMessage(CopySummary(text: "\(file.name): copying to \(folder)…", isError: false), sticky: true)
            })
            guard !isClosed else {
                // Full screen was left while copying: report in the browser instead.
                if let summary { model.showToast(summary) }
                return
            }
            if needsPicker { restoreFullScreen() }
            if let summary {
                showMessage(CopySummary(text: "\(file.name): \(summary.text)", isError: summary.isError,
                                        needsFolder: summary.needsFolder))
            } else {
                hideMessage()
            }
            updateCorner()
        }
    }

    private func restoreFullScreen() {
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(photoView)
    }

    private func showMessage(_ summary: CopySummary, sticky: Bool = false) {
        messageTask?.cancel()
        photoView.message.text = summary.text
        photoView.message.isError = summary.isError
        photoView.message.isHidden = false
        errorShowing = summary.isError
        guard !summary.isError, !sticky else { return }
        messageTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            self?.photoView.message.isHidden = true
        }
    }

    private func hideMessage() {
        errorShowing = false
        photoView.message.isHidden = true
    }
}

/// Opens full screen from the browser and returns to it.
@MainActor
final class FullScreenPresenter {
    static let shared = FullScreenPresenter()
    private var controller: FullScreenController?

    func attach(to model: AppModel) {
        model.openFullScreen = { [weak self, weak model] index in
            guard let self, let model else { return }
            self.present(model: model, index: index)
        }
    }

    private func present(model: AppModel, index: Int) {
        guard controller == nil, !model.files.isEmpty else { return }
        let browser = NSApp.keyWindow
        let screen = browser?.screen ?? NSScreen.main ?? NSScreen.screens[0]
        let controller = FullScreenController(model: model, files: model.files, startIndex: index, screen: screen)
        controller.onExit = { [weak self, weak browser, weak model] last in
            model?.fullScreenClosed(at: last)
            self?.controller = nil
            browser?.makeKeyAndOrderFront(nil)
        }
        self.controller = controller
        controller.show()
    }
}

/// Measures the time from key press to photo on screen. Only active when
/// the CULLER_LATENCY_LOG environment variable names a file (for testing).
/// CULLER_SELFTEST=<seconds> also simulates a held → key at 30 presses/s
/// (CULLER_SELFTEST_RATE=<presses per second> to change that).
@MainActor
final class LatencyLog {
    private let path = ProcessInfo.processInfo.environment["CULLER_LATENCY_LOG"]
    private var samples: [TimeInterval] = []
    private var blanks = 0
    private var timer: Timer?

    func record(_ seconds: TimeInterval, blank: Bool) {
        guard path != nil else { return }
        samples.append(seconds)
        if blank { blanks += 1 }
    }

    func startSelfTestIfRequested(_ controller: FullScreenController) {
        guard path != nil, let seconds = ProcessInfo.processInfo.environment["CULLER_SELFTEST"].flatMap(Double.init) else { return }
        let end = Date().addingTimeInterval(seconds)
        let rate = ProcessInfo.processInfo.environment["CULLER_SELFTEST_RATE"].flatMap(Double.init) ?? 30
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / rate, repeats: true) { [weak controller] timer in
            MainActor.assumeIsolated {
                guard let controller, Date() < end else {
                    timer.invalidate()
                    controller?.exit()
                    return
                }
                controller.perform(.next, eventTime: ProcessInfo.processInfo.systemUptime)
            }
        }
    }

    func finish() {
        timer?.invalidate()
        guard path != nil, !samples.isEmpty else { return }
        let sorted = samples.sorted()
        let ms = { (s: TimeInterval) in String(format: "%.1f", s * 1000) }
        let maxAt = samples.firstIndex(of: sorted.last!) ?? -1
        let slow = samples.enumerated().filter { $0.element > 0.030 }.map { "\($0.offset):\(ms($0.element))" }.joined(separator: ",")
        AppModel.logTiming("photos=\(samples.count) blank=\(blanks) max_ms=\(ms(sorted.last!)) max_at=\(maxAt) slow=[\(slow)] p95_ms=\(ms(sorted[Int(Double(sorted.count - 1) * 0.95)])) median_ms=\(ms(sorted[sorted.count / 2]))")
        samples = []
        blanks = 0
    }
}
