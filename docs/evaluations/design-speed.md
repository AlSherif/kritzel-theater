---
type: Evaluation
title: "Design speed: how fast the look paints"
description: "The frame times of the app's look (batch 'Themes & design'). Plan design-speed-check (2027-01-01, 0 USD) opened every screen in every look on an Android tablet emulator (profile) and an iPhone simulator (debug), two runs each, and compared memory, app size and the stage with the app before the batch. Before the fixes dragging a figure in the stage set editor took a build p90 of 43 to 76 ms against a limit of 8; it is 4 to 5 now. Opening the choosers and the dry media's raster times were fixed too; two cases stay listed. The first numbers are plan media-painter's (2026-12-28). Real devices are the owner's pending check."
tags: [evaluation, themes, design, performance, frame-times, bench, media, painter, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-28T22:45:00Z }
---

# Design speed: how fast the look paints

How long a frame takes while the look draws in. Started by plan
[media-painter](../plans/m5-themes-design-2-media-painter.md) (2026-12-28, 0 USD) with the painter's first numbers;
plan [design-speed-check](../plans/m5-themes-design-15-design-speed-check.md) measured every screen, memory and app
size (2027-01-01, its tasks T1 and T2, before the icons of plan 14; the screens they change are measured again after).
Module page: [themes](../modules/themes.md); the limits: the [design system](../design-system.md), sections 6 and 11.

## Method
- **The bench** is a page of the developer gallery (`tool/themes_gallery_main.dart`, never in a store build):
  `flutter run --profile --flavor lab -t tool/themes_gallery_main.dart --dart-define=KRITZEL_LAB=look-bench -d
  <device>` (a simulator runs debug builds only).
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

### The screens bench (plan design-speed-check)
- **What it is:** `tool/screens_bench_main.dart`, the real app with its real wiring, which opens every screen of
  `tool/themes_gallery/bench_screens.dart` by itself and prints one line per case, `[screens-bench] {…}`:
  `flutter run --profile --flavor lab -t tool/screens_bench_main.dart -d <device>`. It is an app of its own beside
  Kritzel-Theater and refuses to start as the family's app, because it fills the library. The first start only
  fills it; the second measures (about 31 minutes). AI is faked and nothing leaves the device.
- **Inputs, the same in every run:** the sample pack and 200 made-up figures (270 figures, 19 pictures). The bench
  reports both counts, and the 200 figures were checked in the grid on screenshots. No real drawing.
- **Cases:** 433 per run. In each of the four looks every screen is opened a first and a later time, then scrolled or
  dragged where it can be; on the Figures tab five letters are typed into the search field and the filter panel is
  opened. The parents' area looks the same in every look and is measured once.
- **The list** had 36 screens and nothing that walked it. Compared with the screens of today it lacked the first
  start's look choice and the licence texts. Added with them: the five library tabs one by one, the story maker while
  it writes, "Add scene", the parents' question, and the show with its captions. `test/tool/screens_bench_test.dart`
  fails when a screen with a heading is not in the list.
- **Two runs per build, the mean of both** is judged. Before every run the emulator was settled
  (`android_settle.sh`) and the computer's load noted.
- **The slow-device rule is held off** (`BENCH_FALLBACK=off`), or the rows after it fired would show finished
  pictures. What it does by itself is a finding below.

## The limits (plan media-painter, Decision 5)
- A real phone or tablet, profile build: build p90 at most 8 ms and raster p90 at most 8 ms per case, and at most 1
  frame in 100 over 16.7 ms.
- An emulator or simulator: the UI thread only, build p90 at most 8 ms in a profile build (16 ms where only a debug
  build runs). Its raster times depend on the host's graphics translation and are reported, not judged.

`benchMisses` in `tool/themes_gallery/bench_stats.dart` holds these as code.

## Every screen, 2027-01-01 (plan design-speed-check)
All 433 cases: [every screen's numbers](design-speed-screens.md). Here is what was judged and what came of it.

**Android tablet emulator:** API 34 (the image CI uses), an emulator made for this, 2560 × 1480 px at ratio 2, 60 Hz,
host GPU, cold boot, animations on, **profile build**, limit: build p90 at most 8 ms. The computer's load (1 minute)
was 2.0 to 4.6 before the runs, and nothing else was built or tested meanwhile.

### What missed, and what it is now
Build p90 in ms, both runs in brackets. "Before" and "after" are the full list of 433 cases.

| Screen | Visit | Look | Before | After | Fix |
|---|---|---|---|---|---|
| Stage set editor | drag | little ones | 42.9 (42.5, 43.2) | 4.8 (5.0, 4.7) | 1 |
| Stage set editor | drag | kids | 48.5 (47.9, 49.0) | 4.2 (4.1, 4.3) | 1 |
| Stage set editor | drag | teens | 48.6 (49.4, 47.8) | 4.9 (4.7, 5.1) | 1 |
| Stage set editor | drag | grown-ups | 75.5 (74.7, 76.3) | 4.5 (4.3, 4.8) | 1 |
| Stage set editor | later | kids | 32.9 (35.0, 30.7) | 6.3 (6.2, 6.5) | 1, 2 |
| Stage set editor | later | grown-ups | 7.9 (8.0, 7.8) | **8.3 (5.7, 10.9)** | 1, 2 |
| Try on stage | later | kids | 10.1 (10.3, 9.9) | 4.3 (5.0, 3.6) | 2 |
| Try on stage | later | grown-ups | 12.3 (7.5, 17.2) | 3.3 (2.8, 3.8) | 2 |
| Library, stories | later | kids | 8.4 (10.8, 6.0) | 6.8 (6.7, 6.8) | 3 |
| Library, stage sets | first | grown-ups | 8.1 (8.0, 8.2) | 6.1 (5.3, 6.9) | 3 |
| Library, stage sets | later | kids | 8.3 (9.9, 6.8) | 5.3 (4.9, 5.7) | 3 |
| The parents' question | first | kids | 18.8 (18.2, 19.3) | **18.6 (18.6, 18.7)** | none, listed |

**Two misses stay:**
- **The parents' question in the kids' look, first time: 18.6 ms.** The whole visit is five frames, so its p90 is its
  slowest frame: one frame of about 19 ms when the dialog appears. The likely cause is that its paper, its written
  title and its buttons are painted in one go the first time; this was not traced. The next times take 1.7 ms.
  Proposal: leave it. Painting its paper a frame earlier would be the fix.
- **The stage set editor in the grown-ups' look, later visits: 8.3 ms** (5.7 and 10.9). It is a miss by the rule of
  two runs, and a new one: it was 7.9 ms before, with one frame of 270 tiles that the p90 did not count. Three shorter runs of the same build or the same code gave 4.5, 4.7 and 4.8 ms, but they opened fewer
  screens first, so they don't replace it. The slow second run is not explained. Proposal: look at it again in the
  measurement after plan 14.

### The fixes
1. **The editor's choosers are kept while a figure is dragged** (`KeptWidget`; the figures' map built once instead of
   on every read). Every move of a finger rebuilt both choosers with a tile for each of the 270 figures.
2. **A chooser with a tile per figure fills in over the first frames** (`TileWrap` in `themes`; the editor's figures
   and backgrounds, "Try on stage"). Opening one built 270 tiles in one frame (70 to 183 ms). Now 16 tiles are there at
   once and the rest follow, one a frame while the page draws in and four when it does not. Every tile has its place
   from the start, so nothing moves. **The price:** the last of 270 tiles is there after about four seconds. Whoever
   scrolls to the end at once sees empty places for a moment. With few figures there is no difference.
3. **New strokes are folded into the kept image in every frame**, not every eight. This answers the open question of
   2026-12-28. Until the fold a textured stroke was rasterized again in each frame, so few frames were drawn and each
   carried several frames' strokes. One run each, in the kids' look on a later visit:

   | Screen | Fold every 8: raster p90, frames | Every 2 | Every frame |
   |---|---|---|---|
   | Home | 87 ms, 38 | 16.3 ms, 103 | 12.2 ms, 121 |
   | Library, stories | 116 ms, 40 | 31 ms, 83 | 16.4 ms, 96 |
   | Library, stage sets | 109 ms, 40 | 26 ms, 90 | 16.8 ms, 106 |

   With all three fixes, frames longer than 33 ms fell from 937 to 42 per run over the whole list, and the cases
   with a raster p90 over 33 ms from 33 to none. Drawing in is smoother, in the same time and with the same finished picture.

**What got slower, within the limit:** the first opening of the choosers. Their work was one very long frame that a p90
does not show, and is now spread over many: the grown-ups' editor 2.4 → 5.8 ms, the teens' 4.2 → 7.3 ms.

**Single long frames are not judged by a p90 and remain:** "Add scene" has one frame of 48 to 88 ms when it opens, the
filter panel one of 43 to 57 ms, the licences one of 53 to 56 ms. Typing into the search field over the 200 figures
stays at a p90 of 3.0 to 5.5 ms, the filter panel at 0.8 to 0.9 ms.

### The slow-device rule fired on a healthy device
With the rule on, as in the app, and before fix 3, drawing in was **switched off for the rest of the run** after the
kids' home on this emulator: more than a third of its frames took over 33 ms. After the
fixes, with the rule on, it did not fire in the kids' or the grown-ups' look (home and three library tabs, two runs
each). Families whose device was spared only because of the repeated raster work will now see drawing in again.

### Memory
Android tablet emulator, profile build: every screen that exists in both versions opened once per look, four passes,
two runs each; resident memory three seconds after each pass.

| | Before the batch (`920dabae`) | Today |
|---|---|---|
| Resident memory, mean of eight passes | 358 MB (331 to 390) | 350 MB (340 to 368) |
| Highest in a run | 635 and 611 MB | 467 and 471 MB |
| Picture cache, highest | – | 47.3 MB in this walk, 48.0 MB in the full list; budget 48 MB |

**Passes:** the limit was 60 MB more than before, and it is not more at all. The passes differ by up to 60 MB, so the
8 MB between the means say nothing. "Today" was measured before the last two changes of fix 2 (fewer tiles a frame);
they keep the same tiles.

### App size
Release builds, before the batch (`920dabae`) against today:

| | Before | Today | Grown by | Of it the image check's model (another feature) | The look at most |
|---|---|---|---|---|---|
| Android APK, arm64 | 382.5 MB | 405.7 MB | 23.2 MB | 20.8 MB | 2.3 MB |
| iOS `Runner.app`, installed | 356.5 MB | 382.5 MB | 26.1 MB | 22.5 MB | 3.2 MB |

**The look passes** its limit of 6 MB: its fonts, strokes, sounds and icons (`assets/themes`) are 1.1 MB in the APK and
2.0 MB installed; the rest of its share is an upper bound, because it counts all code written since, by every batch.
The app as a whole grew by more than 6 MB, through the image check.

### The theater's own bench
"Measure all" (`KRITZEL_LAB=bench-all`, 118 cases in both versions) on the iPhone 18 Pro simulator, debug build, the
app before the batch and today in turn, two runs each. Median p90 per lab in ms, the mean of the two runs; "lean" and
"minimal" are the stage's lower detail levels.

| Lab | Cases | Raster before | Raster today | Build before | Build today |
|---|---|---|---|---|---|
| effects | 16 | 1.85 | 1.8 | 1.3 | 1.3 |
| lighting | 18 | 1.5 | 1.4 | 1.5 | 1.3 |
| looks | 18 | 1.5 | 1.45 | 1.2 | 1.1 |
| lights, full / lean / minimal | 6 | 3.7 / 3.8 / 3.8 | 3.7 / 3.7 / 4.0 | 0.6 / 0.5 / 0.45 | 0.7 / 0.5 / 0.45 |
| effects round 2, full / lean / minimal | 6 | 3.0 / 3.15 / 3.15 | 3.0 / 3.1 / 3.15 | 0.6 / 0.7 / 0.6 | 0.7 / 0.8 / 0.85 |
| shadows, full / lean / minimal | 6 | 3.0 / 3.2 / 3.1 | 3.0 / 3.1 / 3.05 | 1.1 / 0.6 / 0.5 | 0.75 / 0.75 / 0.6 |
| sources, full / lean / minimal | 4 | 2.75 / 2.8 / 2.7 | 2.8 / 2.8 / 2.8 | 1.2 / 1.15 / 1.1 | 1.4 / 1.4 / 1.3 |

- **Drawing (raster) is as fast as before.** Every lab is within 5 % or faster, except "lights" at the lowest detail
  level: 3.8 → 4.0 ms, 5.3 %. Two runs of one version differ by up to 0.25 ms, so this is not a difference.
- **The UI thread takes up to 0.25 ms more** in some labs on the built stage. That is more than 5 % of a small number
  (sources 1.2 → 1.4 ms, in both runs and at every level), and far from any limit (16 ms here). Not traced: several other
  batches changed the stage since `920dabae`, this plan did not.
- **Not on the Android emulator:** there the bench's first lab hung the graphics until Android's watchdog restarted the
  system (one try, 2027-01-01). Earlier numbers of this bench come from iOS simulators as well.

### iPhone simulator
iPhone 18 Pro, iOS 27.2, 1206 × 2622 px at ratio 3, 60 Hz, **debug build** (a simulator runs no other), limit 16 ms,
after the fixes, two runs of 437 cases (four more than on the tablet, because more screens scroll). **Nothing missed.**
The largest build p90 is dragging in the stage set editor (little ones 12.4, kids 11.2, teens 10.2, grown-ups 10.6 ms); every other case is at 5.7 ms
or less. Not measured before the fixes.

### What an emulator can't tell
- **Drawing speed on a real graphics chip.** Raster times come from the computer's graphics. Before fix 3 they were a
  warning about repeated work, and the repeated work is gone; what a stroke costs on a cheap tablet stays unknown.
- **A slow processor.** The emulator runs on the computer's processor. A cheap tablet's is much slower, so a
  build p90 of 6 to 7 ms here can well be over 8 ms there. The cases to look at first are the stage set editor and
  "Try on stage" with many figures, the library's stories and the story review.
- **Heat and a full device:** a tablet slows down after minutes, and other apps take its memory.
- **Real text input, sound and the system's own work** during a screen change.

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
- **Done by plan design-speed-check:** folding every frame against every 8 (every frame, fix 3 above). One tooth pass
  against several was not measured; it would change the look and waits for a real device's numbers.
- **After plan 14 (icons and logos):** the screens it changes, and the two misses that stay, measured again.
- Nothing here was loosened: the limits stand as approved.
