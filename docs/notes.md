# Build notes

Measured on 2026-12-14 on Alan's Mac: Apple M2 (8 cores), built-in display 1440×900 points at 2× (previews are 2880 px on the long side). macOS 27.2, Xcode 27.2.

## Preparing a folder of 500 RAW files (empty cache)

| Test folder | Time |
|---|---|
| 500 RAWs with full-size built-in previews (Nikon D40 NEF, Canon 350D CR2, Canon M50 CR3, Fujifilm X-E1 RAF, 125 each) | **20.1 s** |
| 500 mixed RAWs, 100 of them old Sony A100 ARW files whose built-in preview is too small, so the app develops the RAW itself | **36.5 s** |
| Reopening an already prepared folder | instant (nothing to redo) |

The design estimate was 10–30 s. Cameras whose built-in preview is smaller than the screen (some Sony models) take about 0.5 s each to prepare.

Test folders were APFS clones of the five sample files in `CullerCore/Tests/CullerCoreTests/Fixtures`, so every photo had its own path and was prepared separately.

## Culling while a folder is prepared (2026-12-15)

Preparation now runs in the background (the grid shows at once). Same M2, a 3440 px display connected, 500 clones of the four full-preview sample RAWs, each run on new paths so the cache was empty:

| | Time |
|---|---|
| Preparing 500 photos, old build (blocking screen), two runs | 22.3 s, 21.1 s |
| Preparing 500 photos, new build (background), two runs | 21.1 s, 20.9 s |
| Full screen opened 1 s after launch, → at 3 photos/s for 15 s | 44 photos, **0 blank**, median 11.9 ms; whole folder still done in 21.4 s |
| Full screen opened 1 s after launch, → held at 30 photos/s for 5 s | 138 photos, 36 blank (flipping faster than preparation), median 10.2 ms |

Rendering runs on GCD threads at userInitiated priority. A first try at utility priority for photos far from the current one was about 20% slower (macOS keeps low-priority work on the efficiency cores), so all photos use the same priority and the current one wins by being started first.

## Full screen speed

Simulated holding → at 30 photos per second for 5 s on the 500-file folder (CULLER_SELFTEST): 149 photos shown, **0 blank frames**, median 12.8 ms, slowest 14.6–17 ms from key press to photo on screen (one earlier run had a single 55 ms frame).

## Cache size

About 1.2 MB per photo at 2880 px (1,000 photos ≈ 1.2 GB), so the 5 GB cap holds roughly 4,000 photos. Larger displays (5K) make bigger previews.

## 100% zoom

Full-resolution decode: ARW (A100) 530 ms, CR2 268 ms, NEF 194 ms, CR3 69 ms, RAF 55 ms. The enlarged preview shows straight away and sharpens when the real image is ready.

## Test hooks (for builders)

Launch with environment variables to measure (no effect otherwise):

```bash
open --env CULLER_LATENCY_LOG=/tmp/culler.log --env CULLER_SELFTEST=5 /Applications/Culler.app
```

`CULLER_LATENCY_LOG` records key-to-photo times when full screen closes and the preparation time of each folder. `CULLER_SELFTEST=<seconds>` presses → 30 times a second as soon as full screen opens, then closes it (`CULLER_SELFTEST_RATE=<presses per second>` changes the speed). `CULLER_OPEN_FULLSCREEN=<seconds>` opens full screen that long after launch, so it can be tested without pressing Return.

`CULLER_PINCHTEST=0.03` simulates a trackpad pinch when full screen opens: 40 steps of 3% in around a point a third of the way across the screen, a 10 s pause, then pinching back out to fit (works on its own, without `CULLER_LATENCY_LOG`).

## Building

```bash
brew install xcodegen
cd CullerCore && swift test          # core tests
cd .. && scripts/install.sh       # build, check icon + signature, install in /Applications
```

Keyboard shortcuts all live in `CullerCore/Sources/CullerCore/Commands.swift`.

## Signing

Culler is signed with Alan's free Apple ID (Personal Team `LVTJ34R97P`, "Apple Development" certificate, set in `project.yml`). Because the signature stays the same from build to build, macOS keeps Culler's folder permissions (Desktop, Documents, memory cards) after an update. Xcode → Settings → Accounts must stay signed in to that Apple ID; the certificate is valid until December 2027, after which Xcode makes a new one (macOS then asks for folder access once more).
