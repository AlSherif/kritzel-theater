---
type: Plan
title: "M5 · Themes & design · 2/15 · The media painter"
description: "Second plan of the batch: the part themes/media. The look check's painter moves into the app, reworked: seeded noise and paper tooth, the four renderers (finger paint, coloured pencil, graphite as line and shaded, neon), pen fonts and written text with pen lifts, icon paths, drawing in at a pace by adding only the new strokes to a kept picture, a picture cache with a byte budget, a fallback for slow devices, a developer gallery with a frame-time bench, goldens per medium, and the first frame-time numbers on the Android tablet emulator and an iPhone."
tags: [plan, themes, design, painter, media, fonts, performance, golden-tests, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: media-painter
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 2/15 · The media painter

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 2. Inputs: the [design system](../design-system.md)
(sections 4 to 6 and 11), [ADR-0031](../architecture/adr/0031-themes-module.md), plan 1 as delivered, and the look
check's code on the owner's machine: worktree `../kritzel-theater-look`, branch `spike/look-check` (local, never
pushed), `tool/look_check/kz/` (`base.dart`, `media.dart`, `ops.dart`, `kz.dart`, `icons_data.dart`),
`tool/look_check/test/`, `tool/look_check/pages/perf_page.dart`.

Mode **detailed**: the batch's main technical risk (smooth drawing in) and the interface every component builds on.

**When and where:** after plan 1 is merged; worktree `../kritzel-theater-next`, branch `feat/media-painter`.

## Outcome and scope
- **Outcome:** `themes/media` paints an element (a shape, an icon by its path data, a written text, a paper piece)
  in any of the launch media, finished or drawing in. A developer gallery shows every medium and measures frames.
- **Acceptance:**
  - goldens per medium at phone and tablet size: a line, a fill, an icon, a written word with ä ö ü ß, finished;
    and one frame frozen 40 % into drawing in;
  - the same seed gives the same picture; a different pixel ratio gives the same grain size in screen points
    (tests at pixel ratios 2 and 3);
  - timing tests: a heading at 220 px/s never takes longer than 5 s pen lifts included, 2.5 s at the later pace;
    an icon at most 3 s and 1.5 s; reduced motion shows the finished picture in the first frame;
  - drawing in repaints only the new strokes: a test counts the strokes painted per frame;
  - the cache never holds more than its budget (a test fills it);
  - the frame-time bench runs on the Android tablet emulator and reports; its limits (Decision 5) hold.
- **Non-goals:** no widgets for screens (plan 3), no shape languages (strips, pages, neon labels; plan 3), no
  sounds, no icons beyond the look check's set (plan 14), no sticker edge (plan 3).

## Repository and architecture
```mermaid
flowchart LR
  defs["themes/definitions: MediumDefinition, pace rules"] --> painter
  strokes[("assets/themes/strokes (plan 1)")] --> fonts["PenFonts (new): stroke data, text layout with pen lifts"]
  fonts --> painter["MediaPainter (new): four renderers, seeded"]
  painter --> element["DrawnElement (new): a kept picture, grows stroke by stroke"]
  element --> cache["PictureCache (new): byte budget, per scope"]
  element --> widget["DrawnBox (new): the widget that shows one element"]
  gallery["tool/themes_gallery_main.dart (new): gallery and frame-time bench"] --> widget
```
- **The interface of the part** (`media/media.dart`), typed, no string specs:

```dart
sealed class Drawable {}                      // what to paint
final class DrawablePath extends Drawable { /* parts: fill or line, palette index, weight; a 48 box */ }
final class DrawableText extends Drawable { /* text, pen font id, size, align, fit */ }
final class DrawablePaper extends Drawable { /* a torn or cut piece, colour, shadow */ }
final class DrawStyle { final MediumDefinition medium; final List<int> palette; final int ink;
  final double penWidth; final bool twoPasses; final int seed; }
enum DrawIn { finished, first, later }        // from the pace rules of plan 1
class DrawnBox extends StatefulWidget {       // one element, sized by its parent
  const DrawnBox({required this.drawable, required this.style, required this.drawIn,
      this.showPenTip = false, this.onDone, super.key});
}
```
  `DrawnBox` hides its strokes from the screen reader; the caller gives the semantics (plan 3).
- **Painting.** An element is painted once into a picture and kept in the `PictureCache` of the nearest
  `PictureCacheScope` (key: drawable, style, size, pixel ratio). Drawing in keeps a growing picture: each frame
  paints only the strokes whose time has come onto it, then shows it. The look check repainted the whole growing
  picture every frame; that is the part to rebuild.
- **Where the code goes:** `media/presentation/` (everything here needs `dart:ui`); pure helpers without `dart:ui`
  (the seeded generator, text layout as numbers) in `media/domain/`.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Port or rewrite | Port the look check's renderers stroke for stroke, behind the typed interface; the look's numbers move into `media.json` where they are settings | The owner accepted exactly these pictures; a rewrite would need a new design review | owner, round 4 and look check |
| 2. Neon glow | Three added strokes, no blur filter | As soft at the edge and much cheaper | look check |
| 3. Grain | Sized in screen points | The same look at every pixel ratio | look check |
| 4. Cache | Per `PictureCacheScope` (one at the app's root), 48 MB by default, least recently used out first, cleared on memory pressure and when the preset changes | The look check kept 240 pictures whatever their size | design system §11 |
| 5. Speed limits | On a real phone or tablet in a profile build: while a screen draws in, build and raster p90 at most 8 ms each and no more than 1 frame in 100 over 16.7 ms. On the Android tablet emulator: the work on the UI thread (build and paint) p90 at most 8 ms in a profile build, or 16 ms where the emulator only runs debug builds; its raster times are reported, not judged | The iPhone 12 Pro Max ran the look check at p90 2.4 ms and 1.5 ms. An emulator has no real graphics chip, so only its UI-thread numbers mean something | look check, plan tablet-effects |
| 6. Slow devices | `DrawnBox` watches its own drawing in: when more than a third of the frames of the first two screens took over 33 ms, the scope switches to "finished" for the rest of the app's run | The look check's fallback "simply there"; a slow device must never stutter through every screen | look check, "plan" list |
| 7. Missing glyphs | The capital ẞ and „ “ are drawn for all four pen fonts as our own strokes in `assets/themes/strokes/extra.json` (project's own, AGPL); until a font has them the reader falls back to ß and straight quotes | Three of four fonts lack them; German needs „ “ | design system §5 |
| 8. Real drawings | The gallery and the goldens use only made-up cut-outs from `test/fixtures/drawings/photos/` and the app's own icons | The look check packed real cut-outs into a local file; that file is not carried over | hard rule |

## Tasks
### T1 — Seeds, noise, paper tooth
- Port `kz/base.dart` into `media/domain/seeded.dart` (generator, hash) and `media/presentation/tooth.dart`
  (noise tiles in screen points).
- Check: unit tests (the same sequence for a seed; tile size in screen points at ratios 2 and 3).

### T2 — Pen fonts and text layout
- `PenFonts` reads the stroke files (plan 1) and `extra.json` (Decision 7); layout with advances, lines, fit,
  pen lifts and travel; the dab for the dots of ä ö ü i; the box measured from the strokes.
- Check: layout tests (capital umlauts inside the box, two-line wrap, fit); the time of a 20- and a 30-letter
  heading.

### T3 — The four renderers
- Port `kz/media.dart` and the drawing parts of `kz/ops.dart` as `MediaPainter` with one class per renderer;
  settings from `MediumDefinition.settings`; the icon path format (`f`, `s`, `w`, `x`, `m` flags, a 48 box) read
  into `DrawablePath`.
- Check: goldens per medium (Acceptance), kids' medium first, then neon, finger paint, graphite; determinism test.

### T4 — Drawing in and the cache
- `DrawnElement` (growing picture, pace, limits, pen tip), `PictureCache` and `PictureCacheScope` (Decision 4),
  `DrawnBox`; reduced motion from `MediaQuery.disableAnimations` and from the scope's "less motion" flag.
- Check: timing tests, strokes-per-frame test, cache budget test, widget tests of `DrawnBox` at phone and tablet
  sizes, portrait and landscape, text scale 1.0 and 2.0.

### T5 — Gallery and bench
- `tool/themes_gallery_main.dart` with `tool/themes_gallery/` (harness code; `tool/` is declared a harness): a page
  per medium, a writing page with the pace switch, a bench page (`--dart-define=KRITZEL_LAB=look-bench`) that draws
  a home-like board in each preset on a first and a later visit and prints one JSON line per case (frames, build
  and raster p50, p90, max, frames over 16.7 and 33 ms), as the look check's `perf_page.dart` did.
- The slow-device rule (Decision 6) with a test that feeds it frame times.
- Check: `flutter run -t tool/themes_gallery_main.dart` on the iPhone simulator and the Android tablet emulator
  (cold boot, animations off, `.github/scripts/android_settle.sh` first); the bench's lines go into
  `docs/evaluations/design-speed.md` (new: method, devices, numbers).
- Stop if: the UI-thread numbers on the emulator miss Decision 5 after the incremental painting is in. Report the
  numbers and the three largest costs instead of loosening the limit.

### T6 — Docs and delivery
- `docs/modules/themes.md` (the part `media`, its interface), the design system (section 11: what was carried over),
  `docs/evaluations/index.md`, `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/theme-components`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. The bench on the Android tablet emulator
and the iPhone simulator, locally. Deferred to the owner (listed in the PR and `TASKS.md`): the bench in a profile
build on the iPhone 12 Pro Max and an iPad (`flutter run --profile -t tool/themes_gallery_main.dart
--dart-define=KRITZEL_LAB=look-bench -d <device>`), and on a cheap Android tablet when one is at hand.

## Authority
Repository edits in `lib/features/themes/**`, `assets/themes/**`, `tool/themes_gallery_main.dart`,
`tool/themes_gallery/**`, `test/**`, `docs/**`, `TASKS.md`. Reading the worktree `../kritzel-theater-look` (never
its `local/` file's contents into the repository). No new dependency, no AI spend, no native change. VCS writes as
the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)
- Start (2026-12-28): worktree `../kritzel-theater-next`, branch `feat/media-painter` from `origin/main` at 4e304937
  (with the notes commit 42ec17d8 of plan themes-module on top, kept). No uncommitted changes before the first edit.
  Since the baseline 06016929 main gained plan 1 as delivered (PR #254); adjustments to it: goldens are Linux's (plan
  1, Decision 10), so this plan's goldens are written by `goldens.yml` on the pull request and looked at before they
  are committed; plan 1's `fitWriting`, `writingSeconds` and `paceFor` are used, not ported again; each stroke file
  has its own licence and credit, so `extra.json` gets `extra.LICENSE.txt` and `extra.credits.txt`.
- T1 to T4 done (one commit): the part `media`.
  - T1: `domain/seeded.dart` (xorshift32, FNV-1a, value noise, the tooth tiles' alpha as numbers),
    `presentation/tooth.dart` (`PaperTooth`: four tiles built off the UI thread, laid out in screen points, and the
    ground's tone), `presentation/geometry.dart`.
  - T2: `domain/pen_font.dart`, `data/pen_font_codec.dart`, `data/bundled_pen_fonts.dart`,
    `domain/writing_layout.dart` (`layoutWriting`, `placeWriting`), `assets/themes/strokes/extra.json`.
  - T3: `domain/drawable.dart`, `domain/icon_path_format.dart`, `domain/medium_numbers.dart`,
    `presentation/media_painter.dart` with `renderers/` (`ColouredPencilRenderer` and `GraphiteRenderer` on
    `DryRenderer`, `FingerPaintRenderer`, `NeonRenderer`), `presentation/element_steps.dart`.
  - T4: `presentation/drawn_element.dart`, `picture_cache.dart`, `picture_cache_scope.dart`, `media_resources.dart`,
    `drawn_box.dart`, `domain/slow_device_rule.dart`.
  - Decisions and deviations: (a) **the kept picture** is an image plus the strokes of the last frames: a frame
    records only its new strokes as a small picture, and the pictures are folded into the image every 8 frames and
    at the end (the look check made a new full-size image every frame). Neon's recent strokes are shown through a
    layer, because its glow is laid on with `plus` and must meet the same transparent layer as in the image.
    (b) **`DrawStyle` has two more fields** than the plan's sketch: `iconPace` (the preset's; `DrawIn` needs it for an
    icon's pace, with `paceOf` added beside `paceFor` in `definitions`) and `looseLine` (the blue of loose lines in
    coloured pencil; a colour, so it can't be a medium setting); `DrawStyle.of(preset, medium, seed:)` builds one.
    (c) **`DrawablePath`** has `boxWidth`, `boxHeight`, `stretch` (an underline or frame fills its place) and `logo`
    (the logo's time limits); `DrawableText` has `colourBy` and `minFitScale`; `DrawablePaper` has the cut (`torn`,
    `scissors`, `tab`) and the torn sides. The look check's ops `swatch`, `shape`, `stroke` and `rule` are all a
    `DrawablePath`; its paper `grain` is `PaperTooth.paintGround`. (d) **The icon sets' numbers** (line width, fill
    width, no outlines, wobble, twice, bed, spacing, reach, echo, the outline in the fill's own colour, no outline
    from 96 points) moved into `media.json` as `icon…` settings per medium (Decision 1); the icon palettes stay with
    the icons (plan theme-components' icon files; here `tool/themes_gallery/sample_icons.dart`). (e) **An icon keeps
    its limit**: the look check raised the pace from a guessed cost but left the pen lifts at 110 ms each, so an icon
    with many lines overran (the sample set's worst: 5.1 s for a 5 s logo, 2.7 s for 2 s); now the lifts are counted
    and the pace and the lifts follow `fitWriting`, with a tenth added to the guess. `DrawnElement` also ends at the
    limit whatever happens (`hitLimit`; the tests assert it never fires for the sample set). (f) **Decision 7**: ẞ is
    drawn for all four fonts, „ for the three without one (Relief has its own; “ is in all four already); a font's
    own glyph always wins. (g) **The neon blur alternative** of the look check is not carried over (Decision 2).
    (h) **"A screen" for Decision 6** is a spell of drawing in: from the first element that starts while none draws
    until the last has finished; frames are counted once per frame from the ticker's time stamps; a decision needs
    at least 12 frames. (i) A part's `data/` reaches another part's only through a data entry:
    `definitions/definitions_data.dart` (new) exports the pen fonts' ids and folder. (j) `test/support/golden.dart`
    writes every picture it sees into `KRITZEL_GOLDEN_PREVIEW=<folder>` on any platform, for looking at them on a
    developer's machine (never the golden files). (k) The golden boards are 400 × 220 (phone element sizes) and
    400 × 300 (tablet element sizes, 1.45 times larger), 15 files: three per medium definition.
  - Checks: `flutter test test/features/themes test/architecture` (166 passed, 19 skipped: the goldens off Linux),
    boundaries with `--self-test`, SPDX, analyze. The preview pictures of all 15 boards looked at on macOS.
- Intent: push `feat/media-painter` (no pull request yet) and run `goldens.yml` on it by hand, to get the Linux
  goldens of the 15 boards.
- Result: pushed at d968f1f1; `goldens.yml` run 52385272837 green; the artifact's 15
  `media_*.png` looked at one by one (all four media, the written line with ẞ, the half-drawn boards) and committed;
  its four swatch boards are byte-identical to the committed ones.
- T5 done: `tool/themes_gallery_main.dart` with `tool/themes_gallery/` (`gallery_pages.dart`, `board.dart`,
  `bench_page.dart`, `bench_stats.dart`, `sample_icons.dart`), `test/tool/themes_gallery_test.dart`. The bench ran
  on the iPhone 18 Pro simulator (debug; simulators run no profile builds) and on a Pixel Tablet emulator made for
  the run and deleted afterwards (API 34, profile, flavour `lab`), numbers in `docs/evaluations/design-speed.md`.
  **Decision 5 on the emulator holds: build p90 at most 3.1 ms against 8 ms; the stop condition is not met.**
  - Deviations: (l) **the emulator's animations stayed on**: with Android's animation scales at 0 the system reports
    reduced motion and the painter shows everything finished, so there would be nothing to measure (the plan said
    "animations off"). (m) Two emulator runs: with CI's software GPU the rasterizer took 465 ms for a median frame
    and the slow-device rule switched drawing in off after two boards (the fallback seen working); the numbers that
    count are from the run with the host GPU. `--dart-define=BENCH_FALLBACK=off` measures every case regardless.
    (n) **Raster times on the emulator are high** (coloured pencil on later visits: p50 33 ms) and not judged
    there (Decision 5); the page names the candidates, unmeasured, for plan 15 and the owner's device run.
    (o) Seen in that run: frames over 50 ms let the strokes fall behind the clock, so `DrawnBox` now ends an element
    at its limit on the clock too. (p) The bench's seconds come from the frames' own time stamps. (q) No golden of
    the home-like board: plan 3 builds the real components; the board is covered by widget tests at the four sizes.
  - The iOS run installed the gallery over the app on that simulator (iOS has one bundle id); the next
    `flutter run` or device test installs the app again.
- T6 docs done: `docs/modules/themes.md`, `docs/design-system.md` (section 11, "As built"),
  `docs/evaluations/design-speed.md` (new) with the index, `docs/modules/index.md`, the architecture document
  (the module's row, the glossary's pen font), `TASKS.md` (ticked, the owner's device check below it),
  `docs/log.md`. Impact check by hand along `document-with-okf` (stale statements searched and fixed); the bundle
  validates (conformant, the 5 known warnings).
- `/code-review` at medium effort on the branch: four findings, all confirmed and fixed with tests. (1) A shorthand
  with a broken number (`@c 1.2.3 4 5`) threw and a gear with a huge tooth count froze the reader: such a part is
  now reported and skipped (3 to 64 teeth). (2) A line break, a tab or a no-break space in a written text was drawn
  as a question mark: white space is never drawn now, a line break starts a line. (3) Drawn in, an icon lost its
  neon echo on a line in the fill's medium, and its second pass where a medium has both: both ways lay the same
  strokes now. (4) `onDone` never came for an element without room or when the resources could not be loaded:
  `MediaHost.loadFailed`, and `PictureCacheScope.load` so a test can make loading fail. None left unfixed.
- Gates on the final state: format, analyze, `flutter test` (5,403 passed, 54 skipped: the goldens off Linux among
  them), boundaries (0 violations), SPDX, licences, website, store and release texts, the OKF validator.
- Intent: push the branch, run `goldens.yml` on it once more (the review's fix 3 may change a half-drawn board),
  commit what differs, then open the pull request. `origin/main` has nothing new (still 4e304937): no merge needed.
- Result: pushed at 7bac0ca6; `goldens.yml` run 52394618874 green, all 19 files byte-identical to the committed
  ones (the review's fixes change no golden).
- Intent: push this note and open the pull request `feat(themes): the media painter`; not waiting for CI, not
  merging (the coordinator watches CI and merges).
- Result: pushed at 6506c118; pull request #260 opened (https://github.com/AlSherif/kritzel-theater/pull/260), its
  description with head-commit links. CI started on it; handed back to the coordinator, who watches CI and merges.
  After the merge: create `feat/theme-components` from `main`, cherry-pick this note and add the `Done` line there.

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T5: the painter's
string specs and global cache stay out of the interface). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: none.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
- Done: merged as PR #260 (merge commit ddd44e92, 2026-12-28). Not to be resumed.
