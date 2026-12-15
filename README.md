<p align="center">
  <img src="design/icon/icon-1024.png" width="160" alt="Culler app icon: an orange camera aperture with a green tick">
</p>

<h1 align="center">Culler</h1>

<p align="center">
  <b>Fast, keyboard-first photo culling for macOS.</b><br>
  Flip through a shoot full screen, press <kbd>C</kbd> on the keepers, done.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-arm64-555">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?logo=swift&logoColor=white">
  <img alt="Version" src="https://img.shields.io/badge/version-1.0-2ea44f">
  <img alt="Tests" src="https://img.shields.io/badge/tests-124%20passing-2ea44f">
</p>

---

Culler is a personal photo viewer built for one job: going through hundreds of RAW files after a shoot and pulling out the keepers. It works the way FastStone Image Viewer does on Windows. Open a folder, go full screen, use the arrow keys, and press **C** to copy a photo into your keepers folder. Culler remembers that folder until you change it.

It leaves out libraries, catalogues and editing. It's a fast viewer with a copy button.

## Screenshots

<p align="center">
  <img src="docs/screenshots/browser.jpg" alt="Culler's browser: folder tree on the left, thumbnail grid on the right, and a preview of the selected photo below the tree">
  <br><sub><b>Browser.</b> Folder tree, thumbnail grid and a preview of the selected photo. Press Return to go full screen.</sub>
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/fullscreen.jpg" alt="A photo of a bicycle against a stone wall shown full screen, with a small label in the bottom-left corner"></td>
    <td width="50%"><img src="docs/screenshots/exif.jpg" alt="A photo of an old wooden house full screen, with the EXIF panel open on the right showing camera, lens and exposure settings"></td>
  </tr>
  <tr>
    <td><sub><b>Full screen.</b> Just the photo. The corner label shows the copy folder, the position in the folder and the file name.</sub></td>
    <td><sub><b>EXIF panel.</b> Press <kbd>I</kbd>. The photo moves aside so the panel never covers it.</sub></td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/zoom.jpg" alt="A tabby cat's eyes at 1:1 zoom, sharp enough to see the texture of the irises. In the bottom-right corner a small navigator shows the whole photo with a red rectangle around the zoomed area, and a 1:1 label above it">
  <br><sub><b>1:1 zoom.</b> Press <kbd>Z</kbd> or click to check focus at full resolution. The navigator in the corner shows the whole photo, with a red box around the part you're looking at (click or drag it to move around); the label above it shows the zoom level.</sub>
</p>

## Highlights

- ⚡ **Instant flipping.** Every photo's preview is prepared once, in the background, when you open the folder. You can start culling straight away: Culler always prepares the photos just ahead of the one you're on first. Once prepared, the next photo appears in about 13 ms, with no blank frames even when you hold down →.
- 📷 **RAW from all the big brands.** Supports Nikon, Canon (CR2/CR3), Sony, Fujifilm, Panasonic, Olympus/OM, Pentax, DNG and more, using the RAW support built into macOS. It also opens JPEG, HEIC, PNG and TIFF.
- ⌨️ **Sticky copy folder.** <kbd>C</kbd> copies to the remembered folder, and <kbd>Shift</kbd>+<kbd>C</kbd> picks a new one. A ✓ marks photos you've already copied. Nothing is ever overwritten.
- 🔍 **Real 100% zoom.** <kbd>Z</kbd> or a click decodes the actual RAW at full resolution, so you can check focus properly. Zoom levels 1:4, 1:2, 1:1 and 2:1 with <kbd>+</kbd> / <kbd>−</kbd> or a click on the level label (pick which one <kbd>Z</kbd> uses), and smooth pinch-to-zoom anywhere from fit to 4:1. A small navigator in the corner shows where you are in the photo (red rectangle); click or drag it to move around.
- ℹ️ **EXIF panel.** <kbd>I</kbd> or moving the mouse to the right edge shows camera, lens, aperture, shutter, ISO and more. The photo moves aside so the panel never covers it.
- 🗂 **FastStone-style browser.** A folder tree, thumbnail grid and preview pane, with keyboard navigation everywhere and multi-select copying.
- 🎛 **Format filter.** Show or hide CR3, JPG, NEF and other formats with one click.
- 🧹 **Self-cleaning cache.** Previews unused for 7 days are removed automatically, and the cache never grows past 5 GB.
- 🔒 **Safe by design.** Your original files are never modified, moved or deleted.

## How a cull goes

```
Open folder  →  Return on first photo  (previews are made in the background)
     →  → → → C → → C → → → C …  →  Esc (back to the same photo in the grid)
```

1. Pick a shoot in the folder tree, with a click or <kbd>Tab</kbd> plus the arrow keys.
2. The thumbnails appear at once and fill in as Culler prepares the previews in the background ("Preparing 212 of 500" in the toolbar). You can start culling straight away. 500 RAW files take about 20 to 40 seconds, and reopening a folder is instant.
3. Press <kbd>Return</kbd> for full screen, use the arrows, and press <kbd>C</kbd> on keepers.
4. Press <kbd>Esc</kbd> or click the ✕ in the top-left corner to return to the grid, on the same photo.

## Keyboard shortcuts

| Key | Thumbnails | Full screen |
|---|---|---|
| <kbd>←</kbd> <kbd>→</kbd> <kbd>↑</kbd> <kbd>↓</kbd> | Move selection (<kbd>Shift</kbd> extends) | Previous / next photo (pan when zoomed) |
| <kbd>Return</kbd> / double-click | Open full screen | – |
| <kbd>C</kbd> | Copy selected photos | Copy this photo |
| <kbd>Shift</kbd>+<kbd>C</kbd> | Change copy folder, then copy | Same |
| <kbd>Z</kbd> / click | – | Toggle zoom (1:1, or your chosen level) |
| <kbd>+</kbd> / <kbd>−</kbd> / <kbd>0</kbd> | – | Zoom in / out a level (1:4, 1:2, 1:1, 2:1) / back to fit |
| Trackpad pinch | – | Smooth zoom from fit up to 4:1, centred on your fingers |
| <kbd>I</kbd> | – | Toggle the EXIF panel |
| <kbd>Esc</kbd> | Stop preparing (or the ✕ in the toolbar) | Leave zoom, then full screen |
| <kbd>Home</kbd> / <kbd>End</kbd> | First / last photo | First / last photo |
| <kbd>Space</kbd> / <kbd>Page Down</kbd> / scroll | – | Next photo |
| <kbd>Backspace</kbd> / <kbd>Page Up</kbd> / scroll | – | Previous photo |
| <kbd>Tab</kbd> | Switch to the folder list | – |
| <kbd>⌘</kbd>+<kbd>R</kbd> | Refresh the folder | – |

In the **folder list**, <kbd>↑</kbd> and <kbd>↓</kbd> move without opening anything, <kbd>→</kbd> unfolds and opens a folder, <kbd>←</kbd> folds it or jumps to its parent, and <kbd>Return</kbd> opens the folder and jumps to the thumbnails.

The full guide, written for everyday use, is in **[docs/HOW-TO-USE.md](docs/HOW-TO-USE.md)**.

## Performance

Measured on an Apple M2 (8 cores) with macOS 27.2. Full numbers are in [docs/notes.md](docs/notes.md).

| | |
|---|---|
| Prepare 500 RAW files (camera previews) | **~20 s** |
| Prepare 500 RAW files incl. older Sony (developed from RAW) | **~37 s** |
| Reopen an already prepared folder | instant |
| Key press → next photo on screen | **~13 ms** median, 0 blank frames |
| Culling while the folder is still being prepared | full screen at once; 0 blank frames at 3 photos a second |
| 100% zoom decode | 55–530 ms depending on camera |
| Cache size | ~1.2 MB per photo, so the 5 GB cap holds about 4,000 photos |

## How it works

- **Previews.** Most RAW files contain a full-size JPEG made by the camera. Culler extracts it with ImageIO, rotates it upright, and sizes it to your largest screen. If that preview is smaller than the screen (some Sony models), Culler develops the RAW with Core Image instead.
- **Cache.** Previews and thumbnails are stored in `~/Library/Caches/com.alan.culler/previews/`, keyed by file path, size and date. If you re-export a photo, it gets a fresh preview. The folder you're working in is never evicted.
- **Full screen.** The current photo, the next 5 and the previous 2 are kept decoded in memory, and EXIF is read in the background alongside them.
- **Copying.** Photos are copied byte for byte, with their dates kept, through a serial queue, so a double press can't create duplicates. "Already there" means the same name, size and date. A different photo with the same name is saved as `NAME_1.EXT`.
- **Keyboard.** Every shortcut lives in a single table, [`Commands.swift`](CullerCore/Sources/CullerCore/Commands.swift), so adding a feature means adding one line there.

## Building from source

Requirements are a Mac with Apple Silicon, macOS 14 or newer, Xcode 16 or newer (built with 27.2), and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
git clone https://github.com/freshpancakes-web/image-culler.git
cd image-culler

# Core logic tests
(cd CullerCore && swift test)

# Build (Release, signed), check the icon and signature, install to /Applications
scripts/install.sh
```

Signing uses a free Apple ID ("Apple Development", Personal Team), set in [`project.yml`](project.yml). A stable signature lets macOS keep Culler's folder permissions across updates. If you're building on another account, change `DEVELOPMENT_TEAM` there.

## Project layout

```
CullerCore/          Swift package with the testable logic (no UI)
  Sources/CullerCore/  scanning, format filter, preview cache & renderer,
                       folder preparation, copy rules, settings, EXIF,
                       keyboard command table, photo sequence, zoom,
                       zoom levels and navigator maths
  Tests/               124 unit tests + sample RAW files (Nikon, Canon, Sony, Fuji)
Culler/              The app: SwiftUI browser + AppKit full-screen view
  Browser/             folder tree, thumbnail grid, preview pane, filter menu
  FullScreen/          photo view, overlays, EXIF panel, zoom, navigator, memory cache
design/icon/         App icon source (make_icon.swift) + 1024 px render
docs/                Design, build plan, user guide, measurements
scripts/install.sh   Build, verify and install
project.yml          XcodeGen project definition
```

## Documentation

- [How to use Culler](docs/HOW-TO-USE.md): the everyday guide
- [Design](docs/design.md): what Culler is for, its goals and non-goals, and the decisions behind it
- [Build plan](docs/plan.md): how version 1 was built, task by task
- [Build notes](docs/notes.md): measurements, test hooks and signing

## Roadmap ideas

Not planned yet, just ideas that fit the design:

- [ ] Reject key (<kbd>X</kbd> is kept free for this)
- [ ] Star ratings or colour labels written to XMP sidecars
- [ ] Side-by-side compare of two similar shots
- [ ] Move instead of copy, as an option
- [ ] Focus-peaking overlay when zoomed

## Credits

Inspired by the culling workflow of [FastStone Image Viewer](https://www.faststone.org/). Sample RAW files for tests come from [raw.pixls.us](https://raw.pixls.us/) (CC0). The app icon is original and drawn in code.

Personal project, not affiliated with FastStone, Apple or any camera maker.
