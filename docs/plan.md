# Image Culler Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A native macOS (Apple Silicon) photo culling app that feels like FastStone: pre-generated previews, instant full-screen arrow-key navigation, and a sticky "C = copy to folder" action.

**Architecture:** All logic that can be tested without a screen lives in a local Swift package `CullerCore` (scanning, format filter, preview cache, preview rendering, folder preparation, copying, settings, keyboard command table, photo sequence), tested with `swift test`. A thin app target `Culler` (SwiftUI shell + AppKit full-screen view) is generated with XcodeGen from `project.yml` and depends on `CullerCore`.

**Tech Stack:** Swift 6 language mode off (Swift 5 mode, Xcode 16+), SwiftUI, AppKit, ImageIO, Core Image (`CIRAWFilter`), CryptoKit, XCTest, XcodeGen, git.

**Spec:** `docs/design.md` in the repo (same as `/mnt/project-files/design/2026-12-14-image-culler-design.md`). Read it before every task.

## Global Constraints

- macOS 14.0 minimum deployment target; arm64 only.
- No third-party runtime dependencies. RAW decoding only via ImageIO / Core Image.
- App Sandbox OFF (personal app, signed locally with Alan's personal team / "Sign to Run Locally").
- Original photo files are never modified, moved or deleted. Copies never overwrite.
- Preview long side = longest pixel side of the largest connected display (`NSScreen.screens.map { max(frame) * backingScaleFactor }.max()`). Thumbnail long side = 320 px. JPEG quality 0.85.
- Cache root: `~/Library/Caches/<bundle id>/previews/`. Bundle id: `com.alan.culler`. Expire entries unused for 7 days; cap 5 GB (5_000_000_000 bytes) by least-recently-used, never evicting the open folder's entries.
- Full-screen memory prefetch: current + next 5 + previous 2.
- Copy overlay visible ~1.5 s; error overlay stays until next key press.
- Every keyboard action is defined in the single command table (`Commands.swift`). No key handling anywhere else.
- Repo: private GitHub `freshpancakes-web/image-culler`, cloned on Alan's Mac at `"~/Desktop/Claude stuff/image-culler"`; push `main` after every task's commit. All build/test commands run there (Remote Control session). Alan does not code: anything he must do is given as plain click-by-click steps.

## Review Focus

1. **Unreadable or not-yet-supported RAW** (corrupt file, camera newer than macOS): show a "Can't preview <name>" placeholder; preparation continues; no crash. Test in Task 3.
2. **Card or drive removed / copy folder deleted**: copy reports a clear failure; if the copy folder no longer exists, C asks for a folder again instead of failing silently. Test in Task 4.
3. **Empty folder, or filter hides every file**: browser shows "No photos" and full screen can't open; sequence ops don't crash on zero items. Tests in Tasks 1 and 5.
4. **Portrait / rotated shots**: previews and zoom are upright per EXIF orientation. Test in Task 3.
5. **File re-saved after caching** (same path, new size/date): treated as a new cache entry and re-rendered. Test in Task 2.

---

## Repository layout

```
Culler/
  project.yml                      # XcodeGen spec
  docs/design.md, docs/plan.md
  CullerCore/
    Package.swift
    Sources/CullerCore/
      PhotoFile.swift              # model of one file on disk
      SupportedFormats.swift       # extension lists
      FolderScanner.swift          # list photos in a folder
      FormatFilter.swift           # hide/show by extension
      PreviewCache.swift           # disk cache, expiry, cap
      PreviewRenderer.swift        # embedded JPEG / CIRAWFilter -> CGImage
      FolderPreparer.swift         # parallel prepare with progress
      CopyService.swift            # copy rules
      AppSettings.swift            # persisted settings
      Commands.swift               # central key -> command table
      PhotoSequence.swift          # index, navigation, prefetch window
    Tests/CullerCoreTests/  (one test file per source file) + Fixtures/
  Culler/                          # app target
    CullerApp.swift, AppModel.swift
    Browser/ BrowserView.swift, FolderTreeView.swift, ThumbnailGridView.swift, PreviewPane.swift, FormatFilterMenu.swift, PreparingView.swift
    FullScreen/ FullScreenController.swift, PhotoView.swift, OverlayView.swift, ImageMemoryCache.swift, ZoomRenderer.swift
```

---

### Task 1: Project setup, scanning and format filter

**Files:** Create `project.yml`, `.gitignore`, `CullerCore/Package.swift`, `PhotoFile.swift`, `SupportedFormats.swift`, `FolderScanner.swift`, `FormatFilter.swift`, tests `FolderScannerTests.swift`, `FormatFilterTests.swift`; a placeholder `Culler/CullerApp.swift` showing "Culler".

**Interfaces – Produces:**
- `public struct PhotoFile: Hashable, Codable, Sendable { url: URL; name: String; ext: String /* uppercased, no dot */; size: Int64; modified: Date; var isRaw: Bool }`
- `public enum SupportedFormats { static let raw: Set<String>; static let raster: Set<String>; static var all: Set<String> }` — raw: CR2 CR3 CRW NEF NRW ARW SR2 SRF RAF ORF RW2 PEF DNG SRW 3FR IIQ ERF MEF MOS X3F; raster: JPG JPEG HEIC HEIF PNG TIF TIFF.
- `public func scanFolder(_ folder: URL) throws -> [PhotoFile]` — non-recursive, skips hidden files and unsupported extensions (case-insensitive), sorted with `localizedStandardCompare` on name.
- `public struct FormatFilter: Codable, Equatable { public var hidden: Set<String>; func apply(_: [PhotoFile]) -> [PhotoFile]; static func formats(in: [PhotoFile]) -> [String] /* sorted, unique */ }`

- [ ] **Step 1: Mac preflight.** Run `xcodebuild -version` (need Xcode ≥ 16; if older, stop and tell Alan to update from the App Store), `brew --version` (if missing, give Alan the Homebrew install steps and wait), then `brew install xcodegen`, `git clone https://github.com/freshpancakes-web/image-culler "~/Desktop/Claude stuff/image-culler"` (private repo; already contains `docs/design.md` and `docs/plan.md`). If cloning asks for credentials, give Alan plain steps to sign in with `gh auth login` (install via `brew install gh`).
- [ ] **Step 2: Write failing tests** `FolderScannerTests`: in a temp dir create `b.NEF`, `a.cr3`, `IMG_10.jpg`, `IMG_9.jpg`, `.hidden.NEF`, `notes.txt`, subfolder `sub/c.NEF` → `scanFolder` returns names `["a.cr3", "b.NEF", "IMG_9.jpg", "IMG_10.jpg"]`, exts `["CR3","NEF","JPG","JPG"]`; empty dir → `[]`. `FormatFilterTests`: hidden `["JPG"]` removes both JPGs; `formats(in:)` → `["CR3","JPG","NEF"]`; hiding all formats → `[]` (Review Focus 3).
- [ ] **Step 3: Run** `cd CullerCore && swift test` → FAIL (symbols missing).
- [ ] **Step 4: Implement** the four core files above and `Package.swift` (macOS 14, library `CullerCore`, test target with `resources: [.copy("Fixtures")]`). Write `project.yml`: app target `Culler`, macOS 14, arm64, bundle id `com.alan.culler`, local package dependency `CullerCore`, `ENABLE_APP_SANDBOX: NO`, `CODE_SIGN_IDENTITY: "-"`.
- [ ] **Step 5: Verify** `swift test` PASS; `xcodegen generate && xcodebuild -project Culler.xcodeproj -scheme Culler -configuration Debug build -quiet` → `BUILD SUCCEEDED`.
- [ ] **Step 6: Commit** `git add -A && git commit -m "Project setup, folder scanning, format filter"`.

### Task 2: Preview cache

**Files:** `PreviewCache.swift`, `PreviewCacheTests.swift`.

**Interfaces – Produces:**
- `public final class PreviewCache: @unchecked Sendable` with `init(root: URL, capBytes: Int64 = 5_000_000_000, maxAge: TimeInterval = 7*24*3600, now: @escaping () -> Date = Date.init)`
- `func key(for: PhotoFile) -> String` — SHA-256 hex of `"\(url.path)|\(size)|\(modified.timeIntervalSince1970)"`.
- `func previewURL(for:) -> URL`, `func thumbnailURL(for:) -> URL` (`<root>/<key>/preview.jpg`, `thumb.jpg`), `func contains(_: PhotoFile) -> Bool` (both files exist).
- `func store(preview: Data, thumbnail: Data, for: PhotoFile) throws`, `func touch(_: PhotoFile)` (sets entry dir modification date to `now()`; last-used time = that date).
- `func prune(protecting: Set<String>) throws -> (removed: Int, freedBytes: Int64)` — delete entries older than `maxAge` (unless protected), then LRU-delete unprotected entries until total ≤ cap. `func clear() throws`. `func totalBytes() -> Int64`.

- [ ] **Step 1: Failing tests** (inject `now`): same file → same key; same path with different `size` or `modified` → different key (Review Focus 5); store→contains true; entry touched 8 days ago is removed by prune, 6 days ago kept; with cap 3_000 bytes and four 1_000-byte entries, the least-recently-touched unprotected one is removed; a protected entry older than 7 days and over cap is NOT removed; `clear()` empties root.
- [ ] **Step 2: Run** `swift test --filter PreviewCacheTests` → FAIL.
- [ ] **Step 3: Implement** `PreviewCache` (FileManager + CryptoKit).
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** "Preview cache with expiry and size cap".

### Task 3: Preview rendering and folder preparation

**Files:** `PreviewRenderer.swift`, `FolderPreparer.swift`, tests `PreviewRendererTests.swift`, `FolderPreparerTests.swift`, `Tests/CullerCoreTests/Fixtures/` (+ `Fixtures/README.md` listing sources).

**Interfaces – Consumes:** `PhotoFile`, `PreviewCache`. **Produces:**
- `public protocol PreviewRendering: Sendable { func render(_ file: PhotoFile, maxPixel: Int, thumbPixel: Int) throws -> (preview: CGImage, thumbnail: CGImage) }`
- `public struct ImageIOPreviewRenderer: PreviewRendering` — `CGImageSourceCreateThumbnailAtIndex` with `kCGImageSourceCreateThumbnailFromImageIfAbsent: true`, `kCGImageSourceCreateThumbnailWithTransform: true`, `kCGImageSourceThumbnailMaxPixelSize: maxPixel`. If `file.isRaw` and the result's long side < `min(maxPixel, the image's full-size long side)`, render with `CIRAWFilter(imageURL:)` scaled to `maxPixel` instead. Thumbnail is downscaled from the preview.
- `public enum PreviewError: Error { case unreadable(String) }`
- `public func encodeJPEG(_ image: CGImage, quality: Double = 0.85) throws -> Data`
- `public actor FolderPreparer { init(cache: PreviewCache, renderer: PreviewRendering, maxPixel: Int, thumbPixel: Int = 320); func prepare(_ files: [PhotoFile], progress: @Sendable (Int, Int) -> Void) async -> PrepareResult }`, `public struct PrepareResult { var prepared: Int; var skippedCached: Int; var failed: [PhotoFile] }` — task group limited to `ProcessInfo.activeProcessorCount` concurrent renders; skips `cache.contains`; respects `Task.isCancelled` (stop starting new work, keep finished entries).

- [ ] **Step 1: Fixtures.** Download one small sample each of NEF, CR2, CR3, ARW, RAF from raw.pixls.us (CC0) into Fixtures, plus a portrait JPEG with EXIF orientation 6 (make it with `sips`), plus `corrupt.NEF` (first 4 KB of the NEF). Record sources in `Fixtures/README.md`. Add `Fixtures/*.{NEF,CR2,CR3,ARW,RAF}` to git LFS only if total > 50 MB; otherwise commit normally.
- [ ] **Step 2: Failing tests.** Each RAW fixture renders with preview long side == `min(1600, image long side)` for `maxPixel: 1600` and thumbnail long side == 320; orientation-6 JPEG renders taller than wide (Review Focus 4); `corrupt.NEF` throws `PreviewError.unreadable` (Review Focus 1). `FolderPreparerTests` with a fake renderer: 10 files → `prepared 10`, progress last call `(10, 10)`; second run → `skippedCached 10`; renderer throwing for one file → `failed.count == 1`, other 9 prepared; cancelling after first progress callback → fewer than 10 prepared, no crash.
- [ ] **Step 3: Run** `swift test --filter "PreviewRendererTests|FolderPreparerTests"` → FAIL.
- [ ] **Step 4: Implement** renderer, `encodeJPEG` (CGImageDestination), preparer.
- [ ] **Step 5: Run** → PASS. Also print timing of rendering all fixtures for the record.
- [ ] **Step 6: Commit** "Preview rendering and folder preparation".

### Task 4: Copy service and settings

**Files:** `CopyService.swift`, `AppSettings.swift`, tests `CopyServiceTests.swift`, `AppSettingsTests.swift`.

**Interfaces – Produces:**
- `public enum CopyOutcome: Equatable { case copied(URL), renamed(URL), alreadyThere, failed(String), folderMissing }`
- `public struct CopyService { func copy(_ file: PhotoFile, to folder: URL) -> CopyOutcome; func isAlreadyCopied(_ file: PhotoFile, in folder: URL) -> Bool }` — rules: folder doesn't exist → `.folderMissing`; same name and same size exists → `.alreadyThere`; same name different size → copy as `NAME_1.EXT`, `NAME_2.EXT`… → `.renamed`; else `.copied`. Uses `FileManager.copyItem` (keeps modification date). Never overwrites. Source untouched.
- `public final class AppSettings { init(defaults: UserDefaults); var copyFolder: URL?; var lastFolder: URL?; var formatFilter: FormatFilter }`

- [ ] **Step 1: Failing tests:** plain copy → `.copied`, bytes equal, modification date equal to source; second copy → `.alreadyThere`, no extra file; different file same name → `.renamed(…/DSC_0001_1.NEF)`, then another → `_2`; copy to a deleted folder → `.folderMissing` (Review Focus 2); copy from a source that was deleted after scanning → `.failed`; source file bytes and date unchanged after every case. Settings round-trip through a `UserDefaults(suiteName:)` instance.
- [ ] **Step 2: Run** `swift test --filter "CopyServiceTests|AppSettingsTests"` → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS.
- [ ] **Step 5: Commit** "Copy rules and persisted settings".

### Task 5: Keyboard command table and photo sequence

**Files:** `Commands.swift`, `PhotoSequence.swift`, tests `CommandsTests.swift`, `PhotoSequenceTests.swift`.

**Interfaces – Produces:**
- `public enum ViewContext { case browser, fullScreen, zoomed }`
- `public enum CullerCommand: Equatable { case next, previous, first, last, copy, changeCopyFolder, toggleZoom, exitFullScreen, exitZoom, openFullScreen, refresh, panLeft, panRight, panUp, panDown }`
- `public struct KeyPress: Hashable { enum Key: Hashable { case left, right, up, down, home, end, pageUp, pageDown, space, backspace, escape, enter, wheelUp, wheelDown, character(Character) }; let key: Key; let shift: Bool; let command: Bool }`
- `public enum Commands { static func command(for: KeyPress, in: ViewContext) -> CullerCommand? }` — the single table, exactly the design's §7.4 table. In `.zoomed`, arrows map to pan, Esc/Z to `exitZoom`. In `.browser`, arrows are not mapped here (grid handles selection), Enter → `openFullScreen`, C → `copy`, Shift+C → `changeCopyFolder`, Cmd+R → `refresh`. Character matching is case-insensitive.
- `public struct PhotoSequence { init(count: Int, index: Int = 0); private(set) var index: Int; var isEmpty: Bool; mutating func apply(_: CullerCommand); func prefetchIndices(ahead: Int = 5, behind: Int = 2) -> [Int] }` — clamps at both ends (no wrap); `position` string `"37 / 500"` via `var positionText: String`.

- [ ] **Step 1: Failing tests:** one assertion per row of §7.4 for each context (e.g. `(.right, fullScreen) → .next`, `(.space, fullScreen) → .next`, `(.wheelDown, fullScreen) → .next`, `(.backspace, fullScreen) → .previous`, `(c, fullScreen) → .copy`, `(C+shift) → .changeCopyFolder`, `(z, fullScreen) → .toggleZoom`, `(.right, zoomed) → .panRight`, `(.escape, zoomed) → .exitZoom`, `(.escape, fullScreen) → .exitFullScreen`, `(r+cmd, browser) → .refresh`). Sequence: `.next` at last index stays; `.first`/`.last`; `prefetchIndices` at index 0 of 10 → `[1,2,3,4,5]`, at 9 → `[8,7]`; `count: 0` → `isEmpty`, `apply(.next)` doesn't crash, `prefetchIndices` → `[]` (Review Focus 3); `positionText` at index 36 of 500 → `"37 / 500"`.
- [ ] **Step 2: Run** `swift test --filter "CommandsTests|PhotoSequenceTests"` → FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** → PASS; then full `swift test` → PASS.
- [ ] **Step 5: Commit** "Central command table and photo sequence".

### Task 6: Browser view and folder preparation screen

**Files:** `CullerApp.swift`, `AppModel.swift`, `Browser/*`.

**Interfaces – Consumes:** everything in CullerCore. **Produces:** `@MainActor final class AppModel: ObservableObject { @Published var folder: URL?; @Published var files: [PhotoFile] /* filtered */; @Published var selection: Set<PhotoFile.ID>; @Published var preparing: (done: Int, total: Int)?; let cache: PreviewCache; let settings: AppSettings; func open(folder: URL); func refresh(); func perform(_ cmd: CullerCommand); func copySelected() -> CopyOutcome summary }`.

Behaviour (spec §7.1–7.2): `NavigationSplitView` with folder tree (roots: home folder and each `/Volumes/*`, lazily expanded, folders only) | thumbnail grid (`LazyVGrid`, thumbnails from cache, file name under each, multi-select with Shift/Cmd-click, arrow-key selection, Enter/double-click opens full screen, ✓ badge when `isAlreadyCopied` in current copy folder) and a preview pane bottom-left. Toolbar: format filter menu (checkbox per `FormatFilter.formats(in:)` + "All"), current copy folder name. Opening a folder shows `PreparingView` ("Preparing 212 of 500", progress bar, time estimate, Cancel/Esc) until `FolderPreparer` finishes; failed files show a "Can't preview" placeholder. Menu: "Clear Preview Cache". On launch: reopen `settings.lastFolder`; run `cache.prune(protecting:)` on launch and every 24 h with the open folder's keys protected. Empty result → "No photos in this folder" and full screen disabled. C in browser copies all selected; one summary overlay "Copied 12 to <folder>". First C with no copy folder (or `.folderMissing`) → `NSOpenPanel` (directories only), then copy.

- [ ] **Step 1: Implement** the views and `AppModel`.
- [ ] **Step 2: Verify build** `xcodegen generate && xcodebuild … build -quiet` → `BUILD SUCCEEDED`; `swift test` still PASS.
- [ ] **Step 3: Manual check** (run the app, screenshot each): open a fixtures copy folder → preparing screen then grid; toggle CR3 off in filter → CR3 thumbnails disappear; select 2, press C → folder picker, then "Copied 2 to …"; ✓ appears; relaunch → same folder and filter restored; folder with no photos → "No photos" message.
- [ ] **Step 4: Commit** "Browser view, format filter, preparation screen".

### Task 7: Full-screen culling view

**Files:** `FullScreen/FullScreenController.swift`, `PhotoView.swift`, `OverlayView.swift`, `ImageMemoryCache.swift`.

**Interfaces – Consumes:** `AppModel`, `Commands.command(for:in:)`, `PhotoSequence`, `CopyService`, `PreviewCache.previewURL/touch`. **Produces:** `final class FullScreenController: NSWindowController` opened with `(files: [PhotoFile], startIndex: Int)`; on exit calls back `onExit(currentIndex)` so the browser selects that photo. `final class ImageMemoryCache { func image(for: PhotoFile) -> CGImage?; func prefetch(_: [PhotoFile]) }` (decoded `CGImage`s, background decode, evicts outside the prefetch window).

Behaviour (spec §7.3): borderless window, macOS full screen on the display the app is on, black background, image aspect-fit, drawn with a `CALayer` for speed. All keys/wheel go through `Commands.command(for:in:)`. Corner label: copy folder name + `positionText`; ✓ when already copied. Copy overlay ~1.5 s; red error overlay until next key; `.folderMissing` or no folder → folder picker. Shift+C → picker then copy. Esc → exit to browser with current photo selected. `cache.touch` on each shown photo.

- [ ] **Step 1: Implement.**
- [ ] **Step 2: Verify build** → `BUILD SUCCEEDED`.
- [ ] **Step 3: Manual check** on a folder of ≥ 200 real RAW files (ask Alan to name one, or duplicate fixtures): hold → for 5 s, no blank/spinner frames (record with screenshots / log the max time between key press and image shown; must be < 50 ms); C/Shift+C/✓/overlay behave as spec; eject or rename the copy folder then C → picker appears; Esc returns with the right thumbnail selected.
- [ ] **Step 4: Commit** "Full-screen culling view".

### Task 8: 100% zoom

**Files:** `FullScreen/ZoomRenderer.swift`, modify `FullScreenController.swift`, `PhotoView.swift`.

**Interfaces – Produces:** `actor ZoomRenderer { func fullResolution(for: PhotoFile) async throws -> CGImage }` — RAW via `CIRAWFilter(imageURL:)` at scale 1 with orientation applied; raster via ImageIO full image. Keeps the last 2 results.

Behaviour: Z or click toggles zoom, centred on click point (or centre for Z). Shows the fitted preview scaled up with a small spinner until the full-res image is ready (~1 s). Drag or arrows pan; Z/click/Esc exits zoom. Next/previous while zoomed is not mapped (arrows pan).

- [ ] **Step 1: Failing test** in `CullerCore` is not possible for UI; instead add `ZoomRenderer` to `CullerCore` and test: each RAW fixture's full-res output long side equals the image's native long side (from `CGImageSourceCopyPropertiesAtIndex`), orientation-6 JPEG is upright.
- [ ] **Step 2: Run** `swift test --filter ZoomRendererTests` → FAIL; **Step 3: Implement**; **Step 4: Run** → PASS.
- [ ] **Step 5: Manual check:** zoom on a Sony ARW shows sharp actual pixels; panning works; Esc exits zoom then full screen.
- [ ] **Step 6: Commit** "100% zoom from the real RAW".

### Task 9: Release build and hand-over to Alan

- [ ] **Step 1:** Time preparation of 500 RAW files (Alan's folder or duplicated fixtures) and record the result in `docs/notes.md`.
- [ ] **Step 2:** `xcodebuild -configuration Release` build, copy `Culler.app` to `/Applications`.
- [ ] **Step 3:** Write `docs/HOW-TO-USE.md` for Alan: opening the app (first launch: right-click → Open if macOS warns), the keyboard table, where the cache lives and how to clear it.
- [ ] **Step 4:** Commit "Release build and user guide"; tell Alan it's ready to try on a real shoot and collect what feels off.
