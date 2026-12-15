---
type: Plan
title: "M3 · AI scan · 1/7 · Scan session controller and JPEG thumbnails"
description: "Moves the scan session's rules (photo queue, discard after each step, skip/save/unreadable, the saved list) from ScanScreen into a session controller in drawings with unit tests, so the AI scan can add its step to it; drawing thumbnails become JPEG (OpenCV encode) with a backfill of the old PNG thumbnails."
tags: [plan, drawings, scan, refactor, thumbnails, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: scan-session
milestone: M3
batch: "AI scan"
revision: 1
mode: compact
baseline: 0ee9a6c
---
# M3 · AI scan · 1/7 · Scan session controller and JPEG thumbnails

Ticket: none. TASKS.md, M3: "**With the AI-scan plan** … Move the scan-session rules (photo queue, discard after each
step, skip/save/unreadable) from `ScanScreen` into a session controller in `drawings` with unit tests" and "**With the
scan-session plan** … Drawing thumbnails as JPEG". Batch plan 1 of 7. Mode **compact**: a behaviour-preserving move
inside one module plus a file-format change of a cache-like file with a backfill; no public contract changes.

## Goal and preserved boundary
- **Goal:** `ScanScreen` only renders and forwards taps; the session's rules live in a testable controller that plan 3
  (ai-scan) extends with its "Let the AI analyze" step. Thumbnails are JPEG and smaller.
- **Unchanged behaviour:** every photo is discarded once its step is done (also on skip, unreadable, leaving the
  screen); only the cropped, straightened drawing is stored; at most `maxPhotosPerSession` photos; the end step lists
  the saved drawings and opens `FigureReviewScreen(drawings: …)`. Existing widget and integration tests
  (`scan_test.dart`) keep passing without changed expectations.

## Changes
- **T1 — Controller** (`lib/features/drawings/presentation/scan_session.dart`, new; Riverpod `Notifier` like
  `review_controller.dart`): state = phase (`pick`, `adjust`, `saving`, `done`), queue, index, detected corners and
  quarter turns of the current photo, `unreadable`, saved drawings. Operations: `start(photos)`, `analyseCurrent()`
  (find paper; on failure discard, mark unreadable, next), `skip()`, `save(corners, quarterTurns)` (straighten,
  `addDrawing`, discard, next; on error back to `adjust`), `cancel()` (discard every photo not yet done). It talks to the
  ports only (`PhotoSource`, `PaperScanner`, `DrawingLibrary`). `ScanScreen` keeps the UI and calls the controller.
  Unit tests (`test/features/drawings/scan_session_test.dart`) with fake ports: discard on every path (save, skip,
  unreadable, error, cancel mid-queue), order and count of saved drawings, the session limit, a save error leaves the
  photo in `adjust` without discarding it.
- **T2 — JPEG thumbnails:** `drawing_images.dart` makes the thumbnail with OpenCV (`cv.imencode('.jpg', …)`, quality
  85, through the `opencv_memory.dart` helpers, off the UI isolate like the other imaging work) instead of the
  `dart:ui` PNG; `DrawingFiles.thumbnail` becomes `thumbs/<id>.jpg`. `thumbnailBytes` returns whichever file exists
  (`.jpg` first, then the old `.png`); a backfill (same pattern as `plate_backfill.dart` / `metadata_backfill.dart`:
  one drawing at a time, idempotent, safe to stop) rewrites old PNG thumbnails as JPEG from the stored drawing and
  deletes the PNG. Widgets that decode thumbnails need no change (`Image.memory` reads both). Tests: the thumbnail is
  a JPEG of the expected size; the backfill converts a PNG thumbnail and deletes it; a missing drawing file leaves the
  PNG in place.
- **T3 — Docs:** `docs/modules/drawings.md` (scan session controller in the level-2 view; thumbnail format);
  `TASKS.md` ticks both lines with this plan's link; `docs/log.md`.

## Checks (repo root)
CLAUDE.md "Build & test" gates (format, `build_runner` only if drift files change — none expected, analyze,
`flutter test`, boundaries, SPDX, docs validator). Integration: `scan_test.dart`, `review_test.dart` and `app_test.dart`
locally on one Android emulator or the iPhone simulator (no native change, so no full local iOS suite); CI `checks` and
`platform` (Android).

## Authority
Edits to the paths above and adjacent tests. Batch pipeline as in CLAUDE.md: branch `feat/scan-session`, commits, push,
one PR, `/code-review` medium, merge commit after green CI, close-out onto `feat/ai-scan-contract`. No dependency
changes. Stop if keeping the discard guarantees would need a change to `PhotoSource`'s contract.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- T1 done: `ScanSession` (ChangeNotifier, like `ReviewController`) in `presentation/scan_session.dart`; `ScanScreen` renders and forwards; 13 unit tests in `scan_session_test.dart`; `scan_screen_test.dart` unchanged and green. Decisions: ChangeNotifier, not a Riverpod Notifier (the plan's model `review_controller.dart` is one; the session lives as long as its screen); phases `pick, finding, adjust, saving, done` (`finding` added: the screen shows different texts while finding and saving); corners and turning stay as `PaperCorners` in the session (`moveCorners`, `rotate`, `resetCorners`, then `save()`) instead of `save(corners, quarterTurns)`: the code turns by rotating the corners, there are no quarter turns. Files changed before the first edit: none.
- T2 done: thumbnails `thumbs/<id>.jpg` (q85) via `data/imaging/opencv_thumbnail.dart` (`matFromBytes` + `cv.imencode` in `Isolate.run`); `ThumbnailBackfill` (data, runs last in `drawingLibraryProvider`) with `DriftDrawingLibrary.legacyThumbnails`/`convertLegacyThumbnail`; `thumbnailBytes` reads `.jpg` then `.png`; `drawingFiles` includes the old PNG. Decisions: decoding stays with `dart:ui` at thumbnail size (its codecs refuse a cut-off file, OpenCV's libjpeg fills it in, and the existing "cut-off file throws" test depends on that), only the encoding is OpenCV; `InspectedDrawing.thumbnailPng` renamed to `thumbnail` (format-neutral; 11 test fakes renamed); the test helper for M2.5 actor-free drawings now writes a PNG thumbnail like the library of that time. Tests: `thumbnail_backfill_test.dart` (encoder size, conversion, idempotence, missing drawing keeps the PNG, stop, delete) and the real-codec test checks JPEG.
- T3 done: `docs/modules/drawings.md` (level-2 view, layout, files, scan session rules, backfill), `TASKS.md` (two lines ticked), `docs/log.md`; docs validator conformant (2 known warnings).
- Code review (`/code-review` medium): 2 findings, both confirmed and fixed: a second tap on "Take a photo"/"Choose photos" while the picker was open discarded the second set (now ignored while choosing; test added); `thumbnailBytes` could miss both files when the backfill converted between its two reads (reads the JPEG again last).
- Checks on the final code: format, analyze, `flutter test` (1278 passed), boundaries, SPDX, docs validator conformant; iPhone 18 Pro simulator (iOS 27.2): `scan_test`, `review_test`, `app_test` passed (`scan_test` rerun after the review fixes). A first full run had one `pumpAndSettle` timeout in `stage_set_from_image_test` (tablet landscape) while the simulator booted; passes alone and in the second full run.
- Intent: push `feat/scan-session` to origin (GitHub AlSherif/kritzel-theater) and open a PR into `main`.
- Pushed `feat/scan-session` at e067357; PR #78 https://github.com/AlSherif/kritzel-theater/pull/78; runs: CI 49637834059, Platform 49637834049 (CLA 49637834230 completed). Waiting for CI; merge and close-out by the resumed session (this notes commit stays local, to be cherry-picked onto `feat/ai-scan-contract`).
- CI green on e067357 (checks, android-build, android-test phone and tablet, platform, cla). Intent: merge PR #78 with a merge commit.
- Merged PR #78 as af05de9 (merge commit; state MERGED). Close-out: `feat/ai-scan-contract` created from origin/main af05de9 with these notes cherry-picked; `feat/scan-session` deleted locally.
- Done: merged as PR #78 (af05de9), 2026-12-15. Not to be resumed.
