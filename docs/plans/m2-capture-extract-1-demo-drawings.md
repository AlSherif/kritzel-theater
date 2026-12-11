---
type: Plan
title: "M2 · Capture & extract · 1/8 · Demo drawings for the sample show and the CI format check"
description: Code-generated crayon-style drawings for every figure and drawing of the sample show (also reused as synthetic test drawings later in M2), plus the CI format check for integration_test/ and test_driver/.
tags: [plan, app, demo, ci, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: demo-drawings
milestone: M2
batch: "Capture & extract"
revision: 1
mode: compact
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 1/8 · Demo drawings for the sample show and the CI format check

Ticket: none. TASKS.md, M1 follow-ups: "Demo drawings for the sample show …" and "CI format check also covers
`integration_test/` and `test_driver/`". Batch plan 1 of 6 (M2 batch, see CLAUDE.md "Current batch"); executed under
the CLAUDE.md "Batch pipeline". Mode **compact**: app-shell demo code and one CI line, no contract, data or module change.
The baseline is `main` when this starts (later than the SHA above if PR #8 merged first; that changes only docs).

## Goal and boundary
- **Goal:** the sample show displays real-looking crayon drawings instead of labelled placeholders: the fox, hedgehog
  and owl as cast, the tree and oak as backdrop items (also inside the travel tile, see `sampleShow`), and the
  meadow as the image backdrop `DrawingRef('demo-meadow')`. The painters are reusable by later M2 tests to build
  synthetic "photos" of drawings with known figure masks (figure-segmentation).
- **Boundary:** only `lib/app/demo/`, its tests, `ci.yml` and docs. No change to `theater`, `story_script` or the
  sample script itself; `TheaterImages` stays as it is.

## Change
- New `lib/app/demo/crayon.dart`: a small seeded crayon toolkit on `dart:ui` `Canvas`: wobbly strokes (jittered
  polyline with 2–3 offset passes at partial alpha for a crayon texture), scribble fill inside a closed path, and a
  paper background. Deterministic: same seed → same picture.
- New `lib/app/demo/demo_art.dart`: one painter per subject, each `void paint<Name>(Canvas canvas, Size size, {int
  seed})`: fox, hedgehog, owl (all facing right, as the theater assumes), tree, oak, and the meadow (grass line,
  flowers, sun, sky left as paper). Figures paint on transparent background, the meadow on paper. Keep subjects simple
  and childlike (closed outlines, a few fill colours), since they double as segmentation test input.
- `lib/app/demo/demo_images.dart`: `DemoImages` renders the matching painter to a PNG once per ref
  (`PictureRecorder` → `Picture.toImage` → `toByteData(format: png)`) and caches the bytes; figures at about 600 px
  height with their natural aspect, the meadow at 1600 × 900. Unknown refs still return `null` (placeholder).
- `.github/workflows/ci.yml` format step and the CLAUDE.md "Build & test" format command: include
  `integration_test/*.dart` and `test_driver/*.dart`.

## Tasks
### T1 — Painters and images
- Paths: `lib/app/demo/crayon.dart`, `lib/app/demo/demo_art.dart`, `lib/app/demo/demo_images.dart`; tests in
  `test/app/` (adjacent tests may be added or adapted).
- Tests: every `FigureRef`/`DrawingRef` used in `sampleShow` (both languages) yields decodable PNG bytes; figure images
  have transparent corners and an opaque centre area; the meadow is 1600 × 900 and opaque; two renders with the same
  seed are byte-identical; an unknown ref returns `null`.
- Check: `flutter test test/app` → all pass.

### T2 — CI format check and docs
- Paths: `.github/workflows/ci.yml`, `CLAUDE.md` (format command only), `TASKS.md` (tick the two M1 follow-up lines,
  link this plan), `docs/log.md`, `docs/plans/index.md` (list the M2 plans if missing).
- Check: `dart format --output=none --set-exit-if-changed lib test integration_test test_driver` → exit 0;
  okf validator conformant.

### T3 — Delivery (batch pipeline)
Branch `feat/demo-drawings` from `main`. The first commit adds the M2 plan files and the owner's uncommitted edits to `CLAUDE.md`, `TASKS.md` and
`FIRST_DRAFT.md`, plus the owner's real test photos in `test/fixtures/drawings/real/` (six JPEGs and their `README.md`),
all staged by path, as `docs: add M2 plans, real test drawings and batch pipeline refinements`. Never stage `samples/`
(the owner's original screenshots). Then the CLAUDE.md batch pipeline: gates,
`/code-review` medium, push, PR, `ci.yml` and `platform.yml` green (the sample show screenshots now show the drawings:
look at them and link them in the PR), merge commit, close-out onto `feat/drawing-library` as CLAUDE.md describes.

## Verification
Local gates from CLAUDE.md "Build & test" (format now including `integration_test` and `test_driver`), then `ci.yml`
and `platform.yml` green. Manual (owner, pending): the sample show on a real device shows the drawings.

## Authority
Edits to the paths in T1–T2 and adjacent tests; the checks above. Agreed extensions (owner batch approval, CLAUDE.md
"Batch pipeline"): **no dependency changes**; **external runs:** GitHub Actions runs on this branch and PR,
`gh run download` of its artifacts; **VCS and remote:** branch `feat/demo-drawings`, commits, push, one PR to `main`, CI
status reads, merge with a merge commit after green CI, local branch deletion, `main` pull, prune, creating the next
plan's local branch for the close-out; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to
`main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval of the M2 plans demo-drawings, drawing-library,
drawing-capture, figure-segmentation, figure-review, backdrops-and-preview, including publishing the six real test
drawings in `test/fixtures/drawings/real/`; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-08 on `main` = `origin/main` = `7e5240e`. Pre-existing owner work (uncommitted): modified `CLAUDE.md`,
  `TASKS.md`, `FIRST_DRAFT.md`; untracked M2 plans (`docs/plans/{demo-drawings,drawing-library,drawing-capture,
  figure-segmentation,figure-review,backdrops-and-preview}.md`), `test/fixtures/drawings/real/` (6 JPEGs + README) and
  `samples/` (owner's original screenshots, never staged). Branch `feat/demo-drawings` created; the owner work went
  unchanged into the first commit `f0f716e` (T3) before these notes, so that commit holds only the owner's content.
- T1 done: `crayon.dart` (seeded `Crayon`: wobbly 3-pass strokes, opaque tinted fill + clipped zigzag scribble, spots;
  `paintPaper`), `demo_art.dart` (painters on a 100-unit-high design box, `DemoPainter` typedef, natural aspect
  constants), `DemoImages` (static per-ref `Future` cache, failed renders dropped; public `renderPng`). Tests in
  `test/app/demo_images_test.dart`; `flutter test test/app` → 28 passed. Decisions: the cache is static so the existing
  `const DemoImages()` call sites stay unchanged (reason: no API churn in `app.dart`); the widget test "plays to the end"
  now gives the stage real time (`runAsync` loop until `game.isLoaded`) because PNG render/decode never completes in
  fake time, and asserts the roles on stage use sprites, not placeholders (reason: keeps the test meaningful with real
  images); the obsolete "demo images are all missing" test was removed; stale comments in `sample_show.dart` and
  `integration_test/sample_show_test.dart` updated (comments only, the script is unchanged).
- T2 done: `ci.yml` format step adds `integration_test/*.dart` and `test_driver/*.dart` (kept the `git ls-files` form so
  the gitignored generated l10n stays out); `CLAUDE.md` format command; `TASKS.md` two M1 follow-ups ticked with plan
  links; `docs/log.md`, `docs/plans/index.md` (M2 plans listed), `docs/modules/theater.md` (one sentence on the demo
  drawings, reason: the module page names `DemoImages` in its diagram). Format check → exit 0; okf validator conformant
  (1 known warning).
- Local gates on 60e6536: format (lib test integration_test test_driver) 0, analyze clean, `flutter test` 225 passed,
  boundaries 0 violations, SPDX 0 missing, licences OK, okf conformant. Intent: push `feat/demo-drawings` and open the PR.
- Pushed `14b5260` (needed `git -c http.postBuffer=157286400 push`: the default buffer failed with HTTP 400 on the
  2 MB of fixture JPEGs). PR #9 https://github.com/AlSherif/kritzel-theater/pull/9 opened; runs CI 48072885058,
  Platform 48072884874 (CLA `startup_failure` pre-existing, ignored).
- `/code-review` medium on `main...feat/demo-drawings`: 6 findings. Fixed: hedgehog spikes cut at the left edge
  (centre 66, radius 48; figure test now checks the whole border ring, verified to fail on the old geometry); static
  cache of pending futures (now only finished PNGs are cached, reason: a future from a dead fake-time zone never
  completes); scribble hatch reach halved to the bounds' half-diagonal (host render of all six images: 241 ms);
  `test/app/sample_show_test.dart` no longer imports theater internals (counts `SpriteComponent`s on a `FlameGame`);
  load wait is a 60 s real-time cap instead of 200 × 50 ms. Not fixed: the CLAUDE.md "no notes-only pushes after green"
  vs "stays resumable" wording (owner's text, the close-out procedure handles it; listed in the PR). Intent: push the fixes.
- Pushed `dd66c1c`; runs CI 48073627168, Platform 48073627234 (the earlier Platform run 48072884874 on `14b5260`:
  builds green, its test jobs cancelled by the workflow's own concurrency group).
- Checkpoint (session handed back early): head on origin `dd66c1c`, CI 48073627168 green, Platform 48073627234 in
  progress. Next: wait for Platform green (rerun only a launch-hang iOS job with `gh run rerun <id> --failed`);
  download `screenshots-*` by artifact id and check the sample show shows the crayon drawings; write the final PR body
  (pr-summary) for PR #9; `gh pr merge 9 --merge --match-head-commit dd66c1c7363000d1ff92a646e8847de868d9e1bb`; then
  the close-out onto `feat/drawing-library` (cherry-pick the unpushed notes commits after `dd66c1c`, Done line).
- Resumed 2026-12-08 (fresh session): state as in the checkpoint confirmed (origin `dd66c1c`, CI 48073627168 green, Platform 48073627234 in progress, notes commits `49a6cde`, `6c7ce9a` unpushed). Intent: watch Platform 48073627234.
- Platform 48073627234 on `dd66c1c`: green, all six jobs, no rerun. Screenshots (artifacts 16176571242 ios-tablet, 16175775827 ios-phone, 16173717637 android-tablet, 16172409650 android-phone) checked: the image backdrop shows the crayon meadow (sun, cloud, grass, flowers) with fox and hedgehog, the canvas shot shows the trees, the end shot shows the oak with the owl; no labelled placeholders. Intent: write the PR #9 body (`gh pr edit 9 --body-file`), then merge with `--match-head-commit dd66c1c`.
- PR #9 body written (pr-summary) and applied; merged with a merge commit as `a0937f5` (head `dd66c1c`, all checks green). Close-out: `main` pulled to `a0937f5`, branch `feat/drawing-library` created from it, the four unpushed notes commits cherry-picked onto it (not pushed).
- Done: merged as a0937f55e05019492b00bc4f708b1b5850a7f455 (PR #9), 2026-12-08. Not to be resumed.
