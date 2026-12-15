# Culler: how to use it

Culler is your photo culling app: open a folder, flip through the photos full screen with the arrow keys, and press **C** to copy the keepers into another folder. Your original photos are never changed, moved or deleted.

## Opening the app

Culler is in your **Applications** folder. Double-click it (or press Cmd+Space, type "Culler", press Return). To keep it in the Dock, right-click its Dock icon while it is open and choose **Options → Keep in Dock**.

If macOS ever says it "can't be opened", right-click Culler in Applications, choose **Open**, then **Open** again. You only need to do this once.

The first time you open a folder on your Desktop, in Documents, in Downloads or on a memory card, macOS asks whether Culler may access it. Click **Allow**.

## Culling a shoot

1. On the left, click a folder (your home folder is at the top; memory cards and external drives appear below it when plugged in). You can also click the folder button in the toolbar, or use **Photos → Open Folder…** in the menu bar.
2. The thumbnails appear straight away and fill in as Culler prepares each photo in the background. The toolbar shows "Preparing 212 of 500"; the whole folder takes about 20–40 seconds for 500 RAW files. **You don't have to wait**: everything works while it prepares, and Culler always does the photos just ahead of the one you're looking at first. To stop preparing, press **Esc** or click the small **✕** next to the progress; what's done is kept, and opening the folder again carries on.
3. Click the first photo and press **Return** (or double-click it) to go full screen. If you flip faster than Culler can prepare (only while a new folder is still being prepared), you may briefly see "Preparing <name>…" until that photo is ready.
4. Use **→** for the next photo and **←** for the previous one. Press **C** on every photo you want to keep.
   - The first time you press C, Culler asks which folder to copy into. It remembers that folder from then on, even after you quit.
   - After each copy you see "Copied to <folder>" for a moment. If the photo is already there you see "Already in <folder>"; nothing is overwritten.
   - Photos already in the copy folder have a ✓ in the corner (and on their thumbnail).
   - If something goes wrong (disk full, card removed), a red message stays until you press another key.
5. Press **Esc** (or click the **✕** in the top-left corner, which appears when you move the mouse) to go back to the thumbnails. The photo you were on stays selected. While zoomed, Esc first leaves the zoom; the ✕ goes straight back to the thumbnails.

## Keyboard shortcuts

| Key | Thumbnails | Full screen |
|---|---|---|
| Arrow keys | Move the selection (Shift extends it) | Previous / next photo (move around when zoomed) |
| Return or double-click | Open full screen | – |
| C | Copy the selected photos | Copy this photo |
| Shift+C | Choose a different copy folder, then copy | Same |
| Z or click | – | Zoom in (to 1:1 unless you chose another level) and back |
| + / − (also with Cmd) | – | Zoom in / out one level: fit, 1:4, 1:2, 1:1, 2:1 |
| 0 | – | Back to fit while zoomed |
| I | – | Show or hide the photo info panel (camera settings) |
| Esc | Stop preparing (same as the ✕ in the toolbar) | Leave zoom, then leave full screen |
| Home / End | First / last photo | First / last photo |
| Cmd+R | Refresh the folder (pick up new photos) | – |
| Tab | Switch to the folder list (see below) | – |
| Space, Page Down, scroll down | – | Next photo |
| Backspace, Page Up, scroll up | – | Previous photo |

## Choosing a folder with the keyboard

Press **Tab** to move the keys from the thumbnails to the folder list on the left (and **Tab** again, or **Shift+Tab**, to go back). A blue outline shows which side the keys go to.

| Key | Folder list |
|---|---|
| ↑ / ↓ | Move up and down the list (nothing opens yet) |
| → | Open the folder (its photos appear and Culler prepares them, like clicking it) and unfold it; you stay in the list. If it is already unfolded, step into its first subfolder and open that |
| ← | Fold the folder; if it is already folded, jump up to the folder it is in |
| Return | Open the folder: Culler prepares its photos and the keys go back to the thumbnails |
| Tab or Shift+Tab | Back to the thumbnails |

**↑ / ↓** never open a folder, so you can move through the list freely without starting "Preparing…" on every folder you pass. **→**, **Return** or a click opens it.

In the thumbnails, Shift-click selects a range and Cmd-click adds or removes single photos. **C** then copies all of them and tells you how many ("Copied 12 to Keepers").

While zoomed, drag with the mouse, use the arrow keys or scroll to move around.

### Zoom levels

Culler has four zoom levels besides fit-to-screen: **1:4**, **1:2**, **1:1** and **2:1**. At 1:1 one pixel of the photo is one pixel of the screen, the usual way to check focus and sharpness; 2:1 enlarges further, 1:2 and 1:4 show more of the photo at once.

- **Z** or a click zooms to your chosen level (1:1 to start with) and back to fit.
- **+** and **−** step one level in or out, keeping the middle of the screen where it is. **−** from the smallest level goes back to fit, and **0** goes straight back to fit.
- **Pinch** on the trackpad zooms smoothly, like a phone's photo gallery: any size from fit up to 4:1 (400%), and the spot under your fingers stays under your fingers. Pinching all the way in goes back to fit. Between levels the label shows a percentage, e.g. "73%". After a pinch, **+** / **−** jump to the next fixed level (e.g. from 73% to 1:1 or 1:2), and the level menu still takes you to exactly 1:1 at any time.
- The current level (e.g. "1:1") shows just above the small navigator picture. **Click it** for a menu of the levels. The last line, "Z zooms to …", makes the current level the one Z and a click use from now on. Culler remembers it, even after you quit.
- Levels that would not show the photo any bigger than fit-to-screen are skipped (greyed out in the menu). On a MacBook screen, a 20-megapixel photo fits at about half size, so 1:2 looks the same as fit and is skipped; with bigger files or a larger screen it appears.

A small picture of the whole photo appears in the bottom-right corner while zoomed, with a **red rectangle** showing which part you're looking at. It follows you as you move around. Click anywhere in it to jump to that spot, or drag the red rectangle to move around the photo. Clicking it never zooms out. It disappears when you leave zoom, and sits to the left of the photo info panel when that is open.

## Photo info (camera settings)

In full screen, press **I** to open a panel on the right with the photo's details: file name and size, pixel size, date taken, camera, lens, focal length, aperture, shutter speed, ISO, exposure compensation, shooting mode, metering, flash, white balance, and location if the camera saved one. Details a camera didn't record are simply left out.

The photo moves over to make room, so the panel never covers it. Everything keeps working while it is open: the arrow keys, C, zoom (Z or click) and moving around a zoomed photo. The panel updates with every photo. Press **I** again to close it. Culler remembers whether it was open, even after you quit.

For a quick look without pressing anything, move the mouse to the right edge of the screen: the panel slides in over the photo and disappears again when you move the mouse away from it.

## Showing only some formats

The **Formats** menu in the toolbar lists the file types in the folder (for example CR3, JPG, NEF) with a tick each. Untick a type to hide it from the thumbnails, full screen and the count. Culler remembers your choice. **Show All Formats** brings everything back.

## The copy folder

The toolbar shows "Copy to: <folder>". Click it (or press Shift+C, or use **Photos → Change Copy Folder…**) to pick another one. If the copy folder disappears (renamed, or its drive unplugged), C asks you for a folder instead of failing.

Culler treats a photo as "already there" when a file with the same name, size and date is in the copy folder. If a different photo with the same name is already in the copy folder (for example from a second camera), the new one is copied as `NAME_1.NEF` and the message tells you.

## Previews and disk space

The previews Culler makes are stored in your Library's Caches folder (`~/Library/Caches/com.alan.culler/previews`). They clean themselves up: previews not used for 7 days are deleted, and the total is kept under 5 GB. To delete them all now, use **Photos → Clear Preview Cache**. This never touches your photos.

## Which cameras work

Culler reads RAW files with the RAW support built into macOS, so it handles every camera your Mac's Photos and Preview apps can open. A brand-new camera may need a macOS update first; until then its photos show "Can't preview".
