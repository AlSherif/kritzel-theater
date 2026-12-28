---
type: Evaluation
title: "Design speed: how fast the look paints"
description: "The frame times of the app's look (batch 'Themes & design'), measured with the frame-time bench of the developer gallery (tool/themes_gallery_main.dart, KRITZEL_LAB=look-bench): a home-like board drawing in, in every preset, on a first and two later visits. First numbers from plan media-painter (2026-12-28, 0 USD): an iPhone simulator (debug build) and a Pixel Tablet emulator (profile build); the UI thread stays at a build p90 of at most 3.1 ms on the emulator and 1.3 ms on the simulator against a limit of 8 ms; raster times on the emulator are high and not judged there; the slow-device fallback fired on the emulator with a software GPU. Real-device numbers are the owner's pending check; plan design-speed-check measures every screen."
tags: [evaluation, themes, design, performance, frame-times, bench, media, painter, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-28T22:45:00Z }
---

# Design speed: how fast the look paints

How long a frame takes while the look draws in. Started by plan
[media-painter](../plans/m5-themes-design-2-media-painter.md) (2026-12-28, 0 USD) with the painter's first numbers;
plan [design-speed-check](../plans/m5-themes-design-15-design-speed-check.md) adds every screen, memory and app size.
Module page: [themes](../modules/themes.md); the limits: the [design system](../design-system.md), sections 6 and 11.

## Method
- **The bench** is a page of the developer gallery (`tool/themes_gallery_main.dart`, never in a store build):
  `flutter run --profile --flavor lab -t tool/themes_gallery_main.dart --dart-define=KRITZEL_LAB=look-bench -d
  <device>` (iOS: without `--flavor`; a simulator runs debug builds only).
- **What it draws:** a home-like board built from `DrawnBox` elements (`tool/themes_gallery/board.dart`): the logo
  with the pen, the app's name in two written lines, three paper strips with an icon and a written label each, and
  two icons at the foot: 14 elements (11 in the neon look, which has no paper), 11 of them drawing in at once. The icons are the look check's own drawings;
  no figure and no drawing is shown.
- **Cases:** for each look (little ones, kids, teens, grown-ups line only, grown-ups shaded) the board on a first
  visit (the slow pace, the picture cache emptied before) and on two later visits (the faster pace). Between cases
  the screen is empty for 1.3 s.
- **What is measured:** every frame's build time (the UI thread: build, layout, paint, and with it the recording of
  the new strokes) and raster time, from Flutter's frame timings, from the first to the last frame of drawing in.
  One line per case, `[look-bench] {…}`, with p50, p90 and max and the frames over 16.7 ms and over 33.4 ms; the
  last line names the device and whether the slow-device fallback fired.
- **Leave the device's animations on.** With Android's animation scales at 0 (as the device tests in CI set them)
  the system reports reduced motion and the painter shows every element finished: there is nothing to measure.
- **The slow-device rule is on**, as in the app. `--dart-define=BENCH_FALLBACK=off` measures every case on a device
  the rule would spare.

## The limits (plan media-painter, Decision 5)
- A real phone or tablet, profile build: build p90 at most 8 ms and raster p90 at most 8 ms per case, and at most 1
  frame in 100 over 16.7 ms.
- An emulator or simulator: the UI thread only, build p90 at most 8 ms in a profile build (16 ms where only a debug
  build runs). Its raster times depend on the host's graphics translation and are reported, not judged.

`benchMisses` in `tool/themes_gallery/bench_stats.dart` holds these as code.

## Numbers, 2026-12-28 (plan media-painter)
Commit: the branch `feat/media-painter` before its pull request. Each run once; no repeats, so differences of a
millisecond between cases mean nothing.

### iPhone 18 Pro simulator, iOS 27.2, debug build
402 × 874 points at pixel ratio 3, 60 Hz, on the owner's Mac. The slow-device fallback did not fire.

| Look | Visit | Seconds | Frames | Build p50 / p90 / max (ms) | Raster p50 / p90 / max (ms) | Over 16.7 ms (build) | Over 16.7 ms (any) | Over 33 ms |
|---|---|---|---|---|---|---|---|---|
| little | first | 5.1 | 297 | 0.7 / 1.2 / 59.6 | 1.5 / 5.8 / 98.2 | 1 | 1 | 1 |
| little | later | 2.5 | 152 | 0.8 / 1.3 / 12.2 | 1.7 / 5.5 / 7.8 | 0 | 0 | 0 |
| little | later again | 2.5 | 151 | 0.7 / 1.2 / 6.2 | 1.9 / 5.7 / 9.0 | 0 | 0 | 0 |
| kids | first | 4.6 | 274 | 0.6 / 0.8 / 11.4 | 5.6 / 8.5 / 25.9 | 0 | 1 | 0 |
| kids | later | 2.3 | 138 | 0.6 / 0.9 / 11.8 | 8.1 / 13.5 / 19.3 | 0 | 7 | 0 |
| kids | later again | 2.3 | 130 | 0.6 / 1.0 / 10.9 | 8.0 / 16.6 / 28.5 | 0 | 13 | 0 |
| teens | first | 4.6 | 275 | 0.6 / 1.2 / 9.9 | 1.9 / 2.4 / 5.0 | 0 | 0 | 0 |
| teens | later | 2.3 | 138 | 0.5 / 0.9 / 4.5 | 1.9 / 2.6 / 5.8 | 0 | 0 | 0 |
| teens | later again | 2.3 | 138 | 0.7 / 1.3 / 11.3 | 1.9 / 3.0 / 4.9 | 0 | 0 | 0 |
| grown-line | first | 4.6 | 275 | 0.4 / 0.6 / 58.3 | 4.0 / 7.5 / 11.9 | 1 | 1 | 1 |
| grown-line | later | 2.4 | 143 | 0.4 / 0.7 / 10.1 | 6.2 / 9.8 / 13.4 | 0 | 0 | 0 |
| grown-line | later again | 2.4 | 143 | 0.5 / 0.6 / 9.3 | 6.5 / 10.0 / 14.1 | 0 | 0 | 0 |
| grown-shaded | first | 4.6 | 278 | 0.4 / 0.6 / 11.7 | 4.3 / 7.1 / 10.7 | 0 | 0 | 0 |
| grown-shaded | later | 2.4 | 141 | 0.5 / 0.8 / 9.8 | 6.0 / 12.6 / 19.0 | 0 | 5 | 0 |
| grown-shaded | later again | 2.4 | 142 | 0.4 / 0.7 / 4.9 | 6.0 / 11.0 / 21.8 | 0 | 1 | 0 |

**Judged (UI thread, debug limit 16 ms):** passes; the largest build p90 is 1.3 ms. The two build maxima near
60 ms (little ones and grown-ups line only, first visit) are single frames; which frame was not looked at (the
paper strips are painted in one go on a look's first board, a likely cause).

### Pixel Tablet emulator, API 34, profile build, host GPU
1280 × 740 points at pixel ratio 2, 60 Hz; an emulator made for this run (cold boot, `android_settle.sh` first,
animations on), deleted afterwards. The slow-device fallback did not fire.

| Look | Visit | Seconds | Frames | Build p50 / p90 / max (ms) | Raster p50 / p90 / max (ms) | Over 16.7 ms (build) | Over 16.7 ms (any) | Over 33 ms |
|---|---|---|---|---|---|---|---|---|
| little | first | 4.7 | 268 | 1.1 / 1.7 / 2.6 | 15.9 / 17.9 / 24.8 | 0 | 77 | 0 |
| little | later | 2.5 | 105 | 1.1 / 2.8 / 3.9 | 16.1 / 30.5 / 41.9 | 0 | 43 | 7 |
| little | later again | 2.4 | 131 | 1.0 / 1.7 / 3.4 | 15.6 / 17.4 / 37.9 | 0 | 24 | 1 |
| kids | first | 4.9 | 206 | 1.0 / 1.9 / 3.6 | 15.7 / 30.5 / 46.2 | 0 | 85 | 16 |
| kids | later | 3.7 | 67 | 2.0 / 3.0 / 5.0 | 32.8 / 76.7 / 103.5 | 0 | 55 | 32 |
| kids | later again | 3.7 | 64 | 1.9 / 3.1 / 4.0 | 33.2 / 74.4 / 95.5 | 0 | 54 | 31 |
| teens | first | 4.6 | 276 | 0.8 / 1.1 / 3.5 | 15.9 / 17.3 / 19.4 | 0 | 63 | 0 |
| teens | later | 2.3 | 139 | 0.9 / 1.4 / 2.5 | 3.3 / 4.4 / 9.2 | 0 | 0 | 0 |
| teens | later again | 2.3 | 139 | 0.9 / 1.4 / 2.6 | 3.3 / 4.5 / 8.0 | 0 | 0 | 0 |
| grown-line | first | 4.7 | 254 | 0.9 / 1.5 / 2.4 | 15.6 / 17.9 / 24.3 | 0 | 68 | 0 |
| grown-line | later | 3.0 | 87 | 1.1 / 2.3 / 3.0 | 17.0 / 50.1 / 73.9 | 0 | 47 | 25 |
| grown-line | later again | 2.9 | 83 | 1.1 / 2.2 / 4.2 | 17.2 / 49.4 / 70.4 | 0 | 45 | 24 |
| grown-shaded | first | 4.7 | 244 | 0.9 / 1.6 / 2.4 | 15.6 / 18.0 / 31.6 | 0 | 73 | 0 |
| grown-shaded | later | 2.9 | 83 | 1.3 / 2.3 / 4.1 | 17.1 / 50.2 / 77.7 | 0 | 49 | 22 |
| grown-shaded | later again | 3.0 | 81 | 1.1 / 2.3 / 3.1 | 17.6 / 54.3 / 82.9 | 0 | 46 | 24 |

**Judged (UI thread, profile limit 8 ms):** passes; the largest build p90 is 3.1 ms and no frame's build took
longer than 16.7 ms. The plan's stop condition (UI-thread numbers on the emulator missing the limit) is not met.

**Not judged, but seen:** the raster times.
- On the first visits the raster p50 sits at 15.6 to 16.1 ms in every look, neon included, whose later visits take
  3.3 ms. A value that close to one 60 Hz frame in every medium points at the emulator's frame hand-over rather than
  at the strokes; it is not explained yet.
- On the later visits coloured pencil is the slowest (raster p50 33 ms, p90 75 ms; 64 to 67 frames in 3.7 s), then
  graphite (p50 17 ms, p90 50 ms), then finger paint (p50 16 ms). On the iPhone simulator the same cases take 8 ms,
  6 ms and under 2 ms.
- Where frames took longer than 50 ms the strokes fell behind the clock (kids later: 3.7 s for a board whose limit
  is 2.5 s). Since this run `DrawnBox` ends an element at its limit on the clock.

What costs raster time has not been measured apart; the candidates, for plan design-speed-check and the first run
on a real device, in the order the numbers suggest: (1) the dry media lay every stroke through the paper's tooth
(an image shader, several passes per stroke, layers for the fills), and the strokes of the last frames are
rasterized again on each frame until they are folded into the kept image (up to 8 frames; a fold every frame would
rasterize each stroke once and make a new image per element and frame, as the look check did); (2) eleven elements
draw at once, each folding its own image; (3) the fills' zigzag patches, which use a layer each.

### Pixel Tablet emulator, API 34, profile build, software GPU (SwiftShader)
The same emulator started with `-gpu swiftshader_indirect`, as CI's emulators run.

| Look | Visit | Seconds | Frames | Build p50 / p90 / max (ms) | Raster p50 / p90 / max (ms) | Over 16.7 ms (build) | Over 16.7 ms (any) | Over 33 ms |
|---|---|---|---|---|---|---|---|---|
| little | first | 19.1 | 27 | 1.3 / 3.6 / 5.0 | 464.6 / 881.7 / 2481.6 | 0 | 22 | 22 |
| little | later | 19.9 | 55 | 1.4 / 2.8 / 19.6 | 64.6 / 516.1 / 708.8 | 1 | 46 | 46 |
| little | later again | 0.0 | 1 | 0.7 / 0.7 / 0.7 | 1.3 / 1.3 / 1.3 | 0 | 0 | 0 |
| kids | first | 0.0 | 1 | 40.7 / 40.7 / 40.7 | 1.5 / 1.5 / 1.5 | 1 | 1 | 1 |
| kids | later | 0.0 | 1 | 0.9 / 0.9 / 0.9 | 4.7 / 4.7 / 4.7 | 0 | 0 | 0 |
| kids | later again | 0.0 | 1 | 1.1 / 1.1 / 1.1 | 3.5 / 3.5 / 3.5 | 0 | 0 | 0 |
| teens | first | 0.0 | 1 | 13.7 / 13.7 / 13.7 | 1.2 / 1.2 / 1.2 | 0 | 0 | 0 |
| teens | later | 0.0 | 1 | 0.9 / 0.9 / 0.9 | 1.4 / 1.4 / 1.4 | 0 | 0 | 0 |
| teens | later again | 0.0 | 1 | 0.7 / 0.7 / 0.7 | 1.3 / 1.3 / 1.3 | 0 | 0 | 0 |
| grown-line | first | 0.0 | 1 | 20.9 / 20.9 / 20.9 | 2.0 / 2.0 / 2.0 | 1 | 1 | 0 |
| grown-line | later | 0.0 | 1 | 1.5 / 1.5 / 1.5 | 3.6 / 3.6 / 3.6 | 0 | 0 | 0 |
| grown-line | later again | 0.0 | 1 | 0.7 / 0.7 / 0.7 | 2.4 / 2.4 / 2.4 | 0 | 0 | 0 |
| grown-shaded | first | 0.0 | 1 | 25.4 / 25.4 / 25.4 | 1.7 / 1.7 / 1.7 | 1 | 1 | 0 |
| grown-shaded | later | 0.0 | 1 | 0.8 / 0.8 / 0.8 | 2.3 / 2.3 / 2.3 | 0 | 0 | 0 |
| grown-shaded | later again | 0.0 | 1 | 0.8 / 0.8 / 0.8 | 2.4 / 2.4 / 2.4 | 0 | 0 | 0 |

The rasterizer in software needed 465 ms for the median frame of finger paint on the first visit. After the two
watched spells of drawing in (68 of the bench's 82 frames over 33 ms) **the slow-device rule switched drawing in
off**, and every later case is one frame:
the finished board (build 14 to 41 ms for a look's first board, painted in one go; 1 ms from the cache). This is
the fallback doing its work, on the slowest renderer there is; the build p90 before it fired was 3.6 ms.

## What follows
- **Pending, the owner's:** the bench in a profile build on the iPhone 12 Pro Max and an iPad, and on a cheap
  Android tablet when one is at hand. These are the numbers Decision 5's device limits are judged by; the look
  check reached build p90 2.4 ms and raster p90 1.5 ms on the iPhone 12 Pro Max with a painter that made a new
  image every frame.
- **For plan design-speed-check:** the raster cost of the dry media on Android, measured apart (fold every frame
  against every 8; one tooth pass against several), once a real Android device has given its numbers.
- Nothing here was loosened: the limits stand as approved.
