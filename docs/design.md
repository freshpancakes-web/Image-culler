# Image Culler: Design

Date: 2026-12-14 · Owner: Alan · Status: draft for approval

## 1. Intent and why

Alan culls photo shoots (hundreds of RAW files per folder) by flipping through them full screen and copying the keepers into another folder. On Windows he used FastStone Image Viewer, whose speed and keyboard flow he loved: arrow keys show the next photo instantly, and **C** copies the photo to a folder that is remembered until changed. FastStone does not exist for Mac. He tried Photo Mechanic and FastRawViewer on Mac and disliked their layout and shortcuts.

He wants his own Mac app (Apple Silicon) that feels like FastStone for culling, without FastStone's archiving and management features, and that he can keep extending over time. Alan does not write code; all code is written for him, so it must be simple to extend by a future builder.

## 2. Goals

- Open a folder of photos (RAW from popular brands: Nikon, Canon, Sony, Fujifilm, Panasonic, Olympus/OM, etc., plus JPEG/HEIC/PNG/TIFF).
- Pre-generate previews for every photo in the folder when it is opened, behind a progress screen. Afterwards, moving between photos is instant.
- Full-screen culling with the keyboard, including the sticky "copy to folder" action.
- A FastStone-style browser view for navigation.
- A preview cache that cleans itself up so it never grows to gigabytes.

## 3. Non-goals (for version 1)

- Deleting, moving, rating, colour labels, tagging, keywords.
- Editing (crop, exposure, red-eye…), printing, slide shows, batch convert, email.
- Library / catalogue / database of photos across folders.
- Windows or Linux support. Mac App Store distribution.

## 4. Anti-goals (failure even if it "works")

- Any visible wait when pressing an arrow key in full screen after the folder has been prepared.
- Pressing C and not being sure whether it worked, or copying to the wrong place silently.
- Modifying, moving or deleting the original photo files in any way.
- A cache that quietly grows without bound.
- Layout or shortcuts that feel foreign to a FastStone user.

## 5. Constraints

- macOS on Apple Silicon. Target macOS 14 (Sonoma) or newer. Built with Xcode (Alan has it installed; version to be confirmed, Xcode 16+ expected).
- Swift. RAW decoding via Apple's ImageIO / Core Image only (no third-party RAW library). Camera support therefore equals what the installed macOS supports.
- Personal use: runs unsandboxed, signed locally with Alan's free Apple ID team in Xcode. No notarisation needed.
- The code is built and run on Alan's Mac (the Claude workspace is Linux and cannot build Mac apps). *(My call)* Claude does the building and testing through a Remote Control session on Alan's Mac (Alan approves a prompt; no coding from him). Project files are generated from a text spec (e.g. XcodeGen) or a Swift package so they can be written without the Xcode GUI. Alan's part: try the app on real shoots and report what feels off.

## 6. Approaches considered

1. **Native Swift app (chosen).** Apple's built-in RAW support, fastest, smallest, most Mac-like. Trade-off: Swift is less approachable to read, which doesn't matter since Alan doesn't code.
2. Python + Qt (PySide6) + rawpy. Easier to read, but slower start-up, awkward Mac packaging, RAW support via an extra library.
3. Electron or Tauri web app. Only worthwhile for cross-platform, which isn't needed; heavier.

Alan picked Swift because speed is the whole point.

## 7. What Alan sees and does

### 7.1 Browser view (app opens here)

```
+-------------+----------------------------------+
| Folder tree |  [thumb] [thumb] [thumb] [thumb] |
|             |  [thumb] [thumb] [thumb] [thumb] |
+-------------+                                  |
|  Preview    |  [thumb] [thumb] [thumb] [thumb] |
|  of current |                                  |
+-------------+----------------------------------+
```

- Left: folder tree of the Mac's disks (home folder, external drives / memory cards). Clicking a folder opens it.
- Right: thumbnail grid of the photos in that folder (that folder only, not subfolders), sorted by file name. File name under each thumbnail.
- Bottom-left: larger preview of the selected photo.
- **Format filter (Alan's request):** a toolbar menu listing the file formats present in the folder (e.g. CR2, CR3, NEF, ARW, JPG, PNG) with a checkbox each, plus "All". Unchecked formats are hidden from the grid, the full-screen sequence, the "37 / 500" count, and preparation. The chosen filter is remembered across folders and launches. Default: all formats shown.
- Each file is its own photo (Alan shoots RAW only; no RAW+JPEG pairing).
- Arrow keys move the selection in the grid. Enter or double-click opens full screen on that photo.
- The app reopens the last folder on launch.

### 7.2 Preparing a folder

- When a folder is opened, the app pre-generates a full-screen preview and a thumbnail for every photo, in the background. The grid shows at once; thumbnails fill in as each preview is ready. A slim "Preparing 212 of 500" indicator with a ✕ sits in the toolbar (the estimate is its tooltip).
- **Cull while preparing (Alan's request, 2026-12-15):** everything works during preparation (full screen, arrows, C, zoom, EXIF, filter). The preparer always works next on the current photo (grid selection or full screen), the 5 after it and the 2 before it, then the rest of the folder in order (`PrepareOrder` in CullerCore). Full screen never renders a preview itself; it waits for the preparer, so no photo is made twice. After Stop, the photos around the current one are still made on demand.
- Photos already in the cache (and unchanged since) are skipped, so reopening a folder is near instant.
- Esc or the ✕ stops preparation; already prepared photos stay cached; the folder can be reopened later to continue.
- Expected speed: roughly 10–30 s for 500 RAW files on Apple Silicon (estimate; to be measured).
- If new photos appear in the folder while it is open (e.g. still copying from a card), they are picked up when the folder is reopened (or via a Refresh shortcut, see 7.4).

### 7.3 Full-screen view (where culling happens)

- The photo fills the screen (macOS full screen on the current display), black background, fit to screen, correctly rotated.
- **← / →**: previous / next photo. Instant, from the cached preview.
- **C**: copy the current photo's original file into the copy folder. The first time (no folder chosen yet), a folder picker appears; after choosing, the copy happens and that folder is remembered (also across app restarts) for every later C.
- **Shift+C**: choose a different copy folder (then copies the current photo there).
- After each copy, a small overlay appears for ~1.5 s: "Copied to <folder name>". If the file already exists there: "Already in <folder name>" and nothing is overwritten. If copying fails (disk full, card removed): a clear red message that stays until the next key press.
- A small, unobtrusive corner label always shows the current copy folder name and the position ("37 / 500"). Photos already copied to the current copy folder show a small ✓ mark.
- **Z** or mouse click: toggle 100% zoom (actual pixels) centred on the click point (or the centre for Z). While zoomed, drag or arrow keys pan; Z/click/Esc returns to fit.
- **Esc**: back to the browser view, with the current photo selected.

### 7.4 Keyboard summary (v1)

| Key | Browser | Full screen |
|---|---|---|
| Arrows | Move selection | Prev / next photo (pan when zoomed) |
| Enter / double-click | Open full screen | – |
| C | Copy selected photo | Copy current photo |
| Shift+C | Change copy folder | Change copy folder |
| Z / click | – | Toggle 100% zoom |
| Esc | – | Back to browser (or exit zoom) |
| Home / End | First / last photo | First / last photo |
| Cmd+R | Refresh folder | – |
| Space / Page Down / wheel down | – | Next photo *(my call: FastStone habits)* |
| Backspace / Page Up / wheel up | – | Previous photo *(my call)* |

**Folder list (added later):** Tab / Shift+Tab moves the keys between the thumbnail grid and the folder list (blue focus outline). In the folder list ↑/↓ move a highlight (never opening or preparing a folder), → opens and unfolds a folded folder like a click and keeps the keys in the list (or steps into and opens the first subfolder of an unfolded one), ← folds (or jumps to the parent), Return opens the folder and hands the keys back to the grid. (Alan asked on 2026-12-14 for → to show the photos too.) The movement rules are in `FolderOutline` (CullerCore).

**Photo info panel (added later, Alan's request, like FastStone):** I in full screen (also while zoomed) pins a 300 pt EXIF panel on the right; the photo and 100% zoom then use only the area to its left. Moving the mouse to the right screen edge shows the panel temporarily over the photo until the mouse leaves it. Pinned state is remembered (`AppSettings.showInfo`). Metadata is read with ImageIO in the background and cached per photo, also for the neighbours, so it never delays navigation. Formatting lives in `PhotoInfo` / `ExifFormat` (CullerCore).

*(My call)* The browser grid supports multi-select (Shift-click for a range, Cmd-click to add). C in the browser copies all selected photos, with one summary overlay ("Copied 12 to <folder>").

## 8. How it is built (decided)

- **Previews come from the RAW file's embedded JPEG**, extracted with ImageIO, rotated per EXIF orientation, sized to the longest pixel dimension of the largest connected display, and saved as JPEG in the cache. A small thumbnail (~320 px) is saved alongside for the grid.
- **When the embedded preview is smaller than the screen** (e.g. many Sony ARW files embed only ~1616×1080), the app develops the RAW itself with Core Image instead, during preparation. Slower, but Alan is fine waiting during preparation.
- **100% zoom** decodes the real RAW at full resolution on demand (≈1 s), since embedded previews are not always full resolution. Shows the fitted preview with a small spinner until ready.
- **Full-screen speed:** the current photo plus the next ~5 and previous ~2 cached previews are kept decoded in memory.
- **Cache:** `~/Library/Caches/<app id>/previews/`, one entry per photo keyed by a hash of full path + file size + modification date. Each entry's last-used time is updated when shown. On app launch (and once a day while running), entries unused for **7 days** are deleted, and if the cache exceeds **5 GB** the least recently used entries are deleted until under the cap. *(My call)* Previews of the currently open folder are never evicted, even if that folder alone exceeds the cap; the cap is enforced once another folder is opened or on next launch. A "Clear preview cache" menu item exists too.
- **Copy:** copies the original file byte-for-byte (keeping file dates). Never overwrites. The original is never modified. *(My call)* "Already in" means a file with the same name **and** the same size already exists in the copy folder. *(Changed after review, 2026-12-14: also the same modification date, within 2 s, because uncompressed RAWs from two cameras can have identical sizes.)* If the name matches but the size differs (a different photo, e.g. counter reset or second camera), it is copied as `NAME_1.EXT` (`_2`, … as needed) and the overlay says so. The ✓ mark uses the same rule.
- **Extensibility:** every keyboard action is defined in one central list of commands (key → action), so adding a new feature/shortcut means adding one entry and one action. Preview generation, cache, and copy logic are separate parts with their own tests.

## 9. Left to the builder

- Exact SwiftUI vs AppKit split (e.g. AppKit for the full-screen view or grid if SwiftUI isn't fast enough), concurrency details, cache file format, app name and icon (working name: "Culler").
- Test approach: unit tests for cache expiry/cap, copy rules, command list; manual check on sample RAW files from Nikon, Canon (CR2 + CR3), Sony, Fujifilm (e.g. from raw.pixls.us) and on Alan's own shoots.
