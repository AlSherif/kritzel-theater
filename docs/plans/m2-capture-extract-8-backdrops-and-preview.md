---
type: Plan
title: "M2 · Capture & extract · 8/8 · Backdrops and stage preview: drawing backdrops, actors removed, backdrop composer, try on stage"
description: Backdrops from the family's drawings (the whole drawing, or with the actors removed by inpainting), a composer that builds several backdrops from different subsets of background elements across drawings, a library screen with a simple parent gate for deleting, and a first stories screen that plays the family's own figures on a chosen backdrop.
tags: [plan, drawings, stories, backdrops, opencv, ui, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T09:30:00Z }
contract_version: 3
plan_id: backdrops-and-preview
milestone: M2
batch: "Capture & extract"
revision: 1
mode: detailed
baseline: 7e5240ef0f160863b9920721ce1540038281b53c
---
# M2 · Capture & extract · 8/8 · Backdrops and stage preview: drawing backdrops, actors removed, backdrop composer, try on stage

Ticket: none. TASKS.md, M2: "Backdrop from a whole scanned drawing", "Backdrop with the actors removed", "Backdrop
composer: several backdrops from different subsets of background elements". Batch plan 6 of 6 (after
[figure-review](m2-capture-extract-7-figure-review.md)). Mode **detailed**: derived images, a new editor screen, the first `stories` screen
and the first parent-gated action.

## Outcome and scope
- **Outcome:** the family picks a backdrop from its drawings (whole, or with the actors removed), or composes several
  backdrops from background elements of any of its drawings (e.g. 9 elements → 2 backdrops), or reopens a drawing's
  original setup and drops in figures from other drawings, and with "Try on stage"
  sees its own figures perform a short automatic show on that backdrop in the theater. M2 ends with the full loop
  scan → cut out → backdrop → play, without AI.
- **Acceptance:** tests below; an integration test covers the loop on all four devices with screenshots.
- **Non-goals:** no AI subset choice or prompt (M4), no story saving (M4 story store), no library or generated
  backdrops (M5), no figure animation beyond the theater's existing steps.

## Repository and architecture
- `drawings`: store (drawing-library), figures with roles and masks (figure-review), OpenCV with the `photo` module
  (drawing-capture, ADR-0008). `theater`: `TheaterScreen(script, language, images: TheaterImages, voice?)`.
  `story_script`: `CanvasBackdrop`, `BackdropItem(figure, at: StagePoint, scale, facing)`, `ImageBackdrop(DrawingRef)`,
  `validateScript`. `stories` has only the story model and codec; dependency `stories → drawings, theater,
  story_script` is allowed. No parent gate exists yet in `lib/core`.

### Behavior (binding)
- **Whole drawing as backdrop:** any scanned drawing; nothing is generated.
- **Actors removed (drawings/data, OpenCV `photo`):** for a drawing with saved `character` or `prop` figures: union of
  their masks dilated by 4 px; holes filled by `inpaint` (Telea, radius 5); for holes larger than 3 % of the sheet the
  fill is blended toward the paper colour (median of the non-figure pixels) to avoid smears. Stored as a `Drawing` with
  `origin: WithoutActors(source)`; recomputed lazily when the source's figures changed after it was made (compare
  timestamps), deleted with its source.
- **Backdrop composer (drawings/presentation):** pick background elements (`scenery`, optionally `prop`) from all
  drawings (filter by drawing); "arrange" places them automatically: sorted by height, tallest at the back, spread
  along a ground line at y = 0.8, scaled so the tallest is at most 80 % of the stage height; then drag to move, pinch to
  scale, tap to flip, buttons for front/back; fill presets (paper, sky gradient, night, grass, sand); preview in a
  16:9 frame with the theater's proportions (ADR-0007). Saved as a `SceneryLayout`; several layouts can use different
  or overlapping subsets; layouts can be renamed, duplicated and deleted.
- **Library screen (drawings/presentation):** tabs Drawings, Figures (with kind icons and names), Backdrops (drawings,
  actor-free drawings and layouts); replaces the M2 "My drawings" grid; deleting a drawing, figure or layout is
  behind the parent gate.
- **Parent gate (lib/core, minimal):** press and hold a button for 2 seconds with a progress ring, plus an adult
  wording; FIRST_DRAFT's default ("hold-to-unlock or a simple adult question"); the full gate design stays an M5 task.
- **Original setup (owner, 2026-12-08; drawings/domain + presentation):** "open as scene" on a scanned drawing rebuilds
  its setup from the store: the actor-free drawing as backdrop plus its characters and props at their original places.
  Mapping (domain, tested): the drawing is fitted into the 16:9 stage like an `ImageBackdrop` (contain, centred); a
  figure's place is the centre-bottom of its box through that fit (x = centre, y = foot line, 0..1), its scale is its
  box height relative to the theater's base figure height (35 % of the stage, ADR-0007), clamped to 0.1–3.0. The
  family can then remove figures and drop in figures from other drawings before playing. Nothing new is persisted (the
  setup is always rebuilt; saving edited setups comes with the M4 story store).
- **Try on stage (stories/presentation):** the user picks a backdrop (drawing, actor-free drawing, layout or a
  drawing's original setup) and up to 4
  characters, from any of the family's drawings (a show can mix figures from several drawings). `stories` builds a small script: curtain, narrator line, each character enters from alternating sides;
  a speaking character says a localized hello with its name ("Hallo, ich bin {name}!" / "Hi, I'm {name}!", a fallback
  without a name), a silent one wiggles; with an original setup, its figures start in place (in `onStage` at their
  mapped positions) instead of entering, and only added figures enter; all bounce together; narrator ending; exit. Layouts become `CanvasBackdrop`
  with `BackdropItem`s; drawings become `ImageBackdrop`. The script is checked by `validateScript` and played with
  `TheaterScreen`; `TheaterImages` is implemented in `stories` on top of the drawings API, mapping `FigureRef(id)` /
  `DrawingRef(id)` to `FigureId(id)` / `DrawingId(id)`.

### Diagram
```mermaid
flowchart LR
  shell[app shell] --> lib["drawings: library screen (new)"]
  lib --> comp["drawings: backdrop composer (new)"]
  lib --> wo["drawings: actors removed, inpaint (new)"]
  lib --> try["stories: try on stage (new)"]
  try -- "figures, layouts, bytes" --> lib
  try -- "build script, validateScript" --> ss[story_script]
  try -- "TheaterScreen + TheaterImages" --> th[theater]
  lib --> gate["core: parent gate (new)"]
```
Uses only allowed module dependencies (`stories → drawings, story_script, theater`; modules → `lib/core`); the level-1
diagram is unchanged. Not copied into the docs (the module pages describe the parts).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Try on stage | included in M2, in `stories` | Makes M2 visible on a device ("working version early"); building scripts is `stories`' job | owner goal, planner, flag to owner |
| Hole filling | inpaint, blended to paper colour for big holes | Inpaint alone smears large areas; plain paper fill alone leaves hard edges on coloured backgrounds | planner |
| Composer layout | ground line + size order, then free adjust | Gives a good start in one tap; kids then play with it | planner |
| Parent gate | minimal hold-to-confirm in `lib/core` now | CLAUDE.md requires the gate on deleting; full design is M5 | CLAUDE.md, FIRST_DRAFT default |

## Tasks
### T1 — Actors removed
- `lib/features/drawings/data/` (inpaint + blend), domain rule for "stale" detection; store wiring.
- Tests on synthetic sheets: after removal, the former figure area differs from the paper colour by less than a set
  tolerance on plain paper; non-figure pixels unchanged outside the dilated band; recompute after figure changes.

### T2 — Library screen, composer, parent gate
- `lib/core/` (parent gate widget + l10n), `lib/features/drawings/presentation/` (library tabs, composer, layout
  editing), barrel exports for what `stories` needs.
- Domain tests for auto-arrange (ordering, ground line, height cap, item limits) and the original-setup mapping (wide
  and tall drawings, scale clamp, figures without a box file skipped); widget tests at phone and tablet
  sizes, portrait and landscape: tabs, composer drag/scale/flip/order, fill presets, save two layouts from different
  subsets of the same elements, delete behind the gate (hold < 2 s does nothing).

### T3 — Try on stage
- `lib/features/stories/presentation/` (picker screen, script builder, `TheaterImages` adapter) — the script builder
  may live in `stories/domain/` if it stays pure; `lib/app/app.dart` wiring; l10n keys.
- Tests: the built script is a `ValidScript` for 1–4 characters, speaking and silent, named and unnamed, with each
  backdrop kind and from an original setup with an added figure from another drawing; images adapter returns sprite and drawing bytes by id and `null` for missing ones.

### T4 — Integration test and docs
- `integration_test/stage_preview_test.dart` (fake photo source with the real `girl-in-her-room.jpg` and one synthetic
  sheet; the room is the README's best case for actors removed and the composer): scan → review (assign one
  actor and three background elements) → compose two backdrops from different subsets → actors removed for one
  drawing → open the first drawing as scene and add a figure from the second → try on stage with each → the show plays
  to its end; screenshots `composer-<locale>`, `actors-removed-<locale>`, `original-setup-<locale>`,
  `try-on-stage-<locale>`.
- Docs: `docs/modules/drawings.md` (backdrops, layouts, library), `docs/modules/stories.md` (try on stage; first
  screen), architecture §8 parent gate bullet updated, `docs/log.md`, `TASKS.md` (tick the three backdrop lines; add
  follow-ups found).

### T5 — Delivery (batch pipeline, last plan)
Branch `feat/backdrops-and-preview` (prepared by the previous close-out). CLAUDE.md batch pipeline; as the last plan,
close out onto a local `docs/close-m2-batch` branch (not pushed; the owner lands it).

## Verification
Local gates; `ci.yml` and `platform.yml` green with `stage_preview_test.dart` on all four devices; screenshots in the
PR. Manual (owner, pending): the whole loop with real drawings on a phone and a tablet.

## Authority
Edits to the paths in T1–T4 and adjacent tests; the checks above. Agreed extensions (owner batch approval): **no
dependency changes**; **external runs** and **VCS and remote** as in demo-drawings for branch
`feat/backdrops-and-preview`, plus the local close-out branch `docs/close-m2-batch`; **judgement** as in the CLAUDE.md
batch pipeline. No force push, no push to `main`, no repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval of the M2 plans demo-drawings, drawing-library,
drawing-capture, figure-segmentation, figure-review, backdrops-and-preview, including publishing the six real test
drawings in `test/fixtures/drawings/real/`; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Note from plan [voice-quality](m2-capture-extract-5-voice-quality.md) (2026-12-08; not a start of this plan): the start screen's gear button (`ValueKey('settings')` in `lib/app/app.dart`) opens `VoiceSettingsScreen` directly. When T2 adds the parent gate, put that button's route behind it (CLAUDE.md: settings are gated) and update the app tests and `integration_test/voice_settings_test.dart`, which open the settings without a gate.
- Start (2026-12-09, worktree `kritzel-theater-next`, branch `feat/backdrops-and-preview` = `main` 139ed47 + 3 close-out notes commits; baseline 7e5240e is older, adapted per the batch pipeline). No pre-existing working-tree changes.
- T1 done: `ActorRemover` port + `ActorFreeBackdrops` (domain), `OpenCvActorRemover` (data: dilate 4 px, Telea r 5, holes > 3 % blended to the paper median over a 12 px ramp); tests `test/features/drawings/actor_free_test.dart`. Decision: stale detection by invalidation instead of timestamps: kept figures keep `createdAt` in the review (a kind change or a new mask wouldn't be seen), so `saveFigures` (every save rewrites the masks) and an actor/non-actor kind change in `updateFigure` delete the source's actor-free drawings; the next request makes a new one. No schema change. `FigureKind.isActor` (character or prop) is the rule.
- T2/T3 code committed (84dcf9a..646d72a): parent gate `lib/core/widgets/parent_gate.dart` (`confirmByParent`), settings gated in `lib/app/app.dart` (app test + `integration_test/voice_settings_test.dart` hold the button); `LibraryScreen` (tabs, replaces `MyDrawingsScreen`; tapping a drawing opens an action sheet: cut out figures, backdrop without actors, try on stage, open as scene, delete), `BackdropComposerScreen`, `autoArrange`/`originalSetup` + `StageBackdrop` in `drawings/domain/stage_layout.dart`, `DrawingLibrary.deleteFigure` (compatible addition); `stories`: `buildPreviewScript` (domain), `resolveBackdrop`, `LibraryTheaterImages`, `TryOnStageScreen`. Decisions: the library reaches try-on-stage through a `TryOnStage` callback wired in `lib/app` (drawings may not depend on stories); `Placement` has no scale, so an original setup's figures grow/shrink to their mapped size with a 400 ms `ScaleStep` at the start (clamped to the script's 0.5–2.0); a layout with more than 12 items keeps its front 12 on the canvas (script limit); cast (characters plus an original setup's props) is capped at 4 (`ScriptLimits.maxCharacters`). Domain tests `stage_layout_test.dart`, `stage_preview_test.dart` pass. Next: gate and library/composer widget tests, try-on-stage widget test, then T4.
- Library widget tests added (`test/features/drawings/library_screen_test.dart`; fixed a reload bug: `setState` returned a Future). 11 of 14 pass; failing at resume: composer test on phone landscape (StateError, likely an off-screen tap), 'layout renamed, duplicated, deleted', 'deleting a drawing (German)' (both: bottom-sheet/dialog taps). Next: fix these, try-on-stage widget test, full `flutter test`, then T4 (integration test, docs), T5.
- T2/T3 tests done: `library_screen_test.dart` (14), `try_on_stage_screen_test.dart` (5) pass; full `flutter test` 542 passed, analyze clean, boundaries and SPDX OK. Fixed along the way: composer panel and try-on-stage backdrop row are non-lazy (all items reachable), rename dialog owns its controller. Next: T4 (`integration_test/stage_preview_test.dart`, docs, TASKS.md), then T5.
- T4 done: `integration_test/stage_preview_test.dart` (English only: one long loop with four shows; not run locally, no simulator build here, pending CI); docs: drawings and stories module pages, architecture §8 parent gate, log, TASKS.md (four M2 lines ticked, two follow-ups). Docs validator conformant (1 known warning). Next: T5: push `feat/backdrops-and-preview`, PR, /code-review, CI.
- Intent: push `feat/backdrops-and-preview` to origin and open the PR to `main`.
- Pushed `feat/backdrops-and-preview` (head a3f7d71); PR https://github.com/AlSherif/kritzel-theater/pull/23 opened. Next: /code-review medium, CI.
- /code-review medium: 8 findings (3 important, 5 nits); fixed 7 (error handling in try-on-stage/library/composer, actor-free race re-check with a test, sprite reload on changes, sprite+mask availability, edit title, doc comment, gate semantics long-press); not fixed: review canvas `shouldRepaint` (figure-review code, filed in TASKS.md). Local: 543 passed, analyze, format clean. Run 48291157566 (first push): checks, android-build pass; waiting for device tests before pushing the fixes.
- Resume point (2026-12-09): PR #23 open, remote head a3f7d71 (run 48291157566: checks, android-build, changes, cla pass; android-test phone/tablet and ios-test phone were still pending at hand-back). Local branch is ahead with the review fixes (4eb…/8353812, unpushed). Next: check run 48291157566's device results (stage_preview_test is new and untested on devices), fix any integration failure, then push the branch (reruns CI), wait for `checks` + `platform` green, merge with a merge commit, then do the M2 close-out on local `docs/close-m2-batch` (not pushed).
- Run 48291157566 result: android-test phone, ios-test phone pass; android-test tablet failed only because `flutter drive` for `integration_test/app_test.dart` hung on the host after the device reported 'All tests passed!' (8 s of tests, then 1412 s silent until the 1500 s attempt timeout; the runner has no device reset, so no retry). Every other file passed on the tablet, `stage_preview_test.dart` included (results.txt). Infrastructure flake, unrelated to the change: no code fix; the next push reruns it. Intent: push `feat/backdrops-and-preview` with cf05df4 and the notes.
- Pushed head 9df26b9 (cf05df4 review fixes plus notes). New runs: Platform 48300479967, CI 48300479736, CLA 48300476399. Next: when `checks` and `platform` are green, merge PR #23 (merge commit), pull `main`, then the M2 close-out on local `docs/close-m2-batch`.
- Intent: merge PR #23 with a merge commit (head 9df26b9; Platform 48300479967 and CI 48300479736 green).
- PR #23 merged as 3141b76 (merge commit, head 9df26b9; Platform 48300479967 and CI 48300479736 green; the first run's tablet failure was a host-side `flutter drive` hang after a passing `app_test.dart`). Close-out on local `docs/close-m2-batch` from `origin/main` (not pushed; the owner lands it): notes cherry-picked, CLAUDE.md batch paragraph says the M2 batch is done. Local `main` lives in the owner's checkout and was not touched (`origin/main` fetched and pruned).
- Done: ready-for-review, merged 2026-12-09 as PR #23 (3141b76); manual acceptance on a phone and a tablet pending with the owner. Not to be resumed.
