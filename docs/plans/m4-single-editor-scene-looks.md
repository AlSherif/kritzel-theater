---
type: Plan
title: "M4 · Single plan · The scene's look in the editor and one stage mode"
description: "The third of three single plans for the architecture review of the batch 'Lighting & looks' (owner, 2026-12-23: 'F6: sure why not. plan in all of the fixes as recommended'): the story editor's stage view shows each scene's start with its look (the colours of its time, season, weather and mood, the drawn lights' glows, sky bodies by time, the corner sky) as the show's first frame after a cut; the stage then always plays looks, so its mode without looks goes (an unreadable definitions file plays the empty catalog's neutral looks); the lighting wiring leaves theater_game.dart for a StageLighting helper, back under 1,250 lines (F6's rule); the three older byName twins there become exhaustive switches (rest of F8). A product change in the editor (FIRST_DRAFT.md, 2026-12-23); no format change, no new module, part or module dependency."
tags: [plan, review-fixes, theater, editor, looks, lighting, stage, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T10:00:00Z }
contract_version: 3
plan_id: editor-scene-looks
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: aa0574f1f505fbaec78e33e8f86e2a14f19267f7
---
# M4 · Single plan · The scene's look in the editor and one stage mode

Ticket: none. Source: [architecture review "Lighting & looks"](../evaluations/architecture-review-lighting-looks.md)
(PR #186), finding F6 and its product question: "should a scene's start in the editor show its look? If yes, the mode
without looks can go." **The owner's decision**, 2026-12-23: "f1: yes F6: sure why not. plan in all of the fixes as
recommended". That is a yes to the look in the editor, and so to removing the mode without looks, with F6's rules. It
is the third of three single plans:
1. [review-fixes-lighting-looks](m4-single-review-fixes-lighting-looks.md): F2–F5, F7, F8, and F6's rules written down;
2. [story-maker-part](m4-single-story-maker-part.md): F1;
3. this plan.

**Why this is a plan of its own** (the planning session's call): F6 is the only user-visible behaviour change among
the findings. It changes the stage's construction contract, and it touches about a dozen theater test files whose
expectations may move once looks always play. It also triggers F6's rule for `theater_game.dart` (the lighting wiring
moves out), so it needs its own device check in the editor. Kept apart, plan 1 stays "no behaviour change except F4"
at about a day, as the review sized it, and this change can be reviewed, checked and reverted alone. Plan 1's F5 (one
catalog source) comes first, so the editor reads the same catalog as the show.

Mode **detailed**: a product behaviour change (the editor), the removal of a stage mode that tests and the failure path
rely on, and a structural move inside the theater's biggest file. No persisted format change, no new module, part or
module dependency, no change to `theater.dart`'s exported names. Runs in the worktree `../kritzel-theater-next`,
branch `feat/editor-scene-looks` from `origin/main` after plan 2 merges. The baseline above predates plans 1 and 2;
the executor works on `main` as it is (T0).

## Outcome and scope
1. **The editor shows the scene's look.** The story editor's "Stage" view (`SceneStartView` in
   `editor/presentation/story_editor_screen.dart`) shows the scene's start as the show draws its first frame after a cut:
   - the scene look's colours: night and its strength, time of day, season, weather tint, the story's mood look;
   - the drawn lights: glows by kind and time, sky bodies hidden or shown by time, the corner sky, the time's light;
   - the weather's streams (rain, snow, fog) as their first, pre-warmed frame, standing still like the rest of the
     view.

   The family's stage setting "Weather looks" applies as in the show. Not shown: the scene's look *steps* (the view
   shows the start), the speaker's light (no line plays), thunder flashes and the shake (no time passes), and the
   opening's cover. Gestures, targets and the refused-edit behaviour stay as they are. The look is not editable here.
2. **One stage mode.**
   - `SceneLookLayer`, `StageLights` and `LightingSteps` always hold a catalog: `LookCatalog.empty()` until `useLooks`
     gives the definitions.
   - Their `active` getters and every "without looks" branch go.
   - The theater screen, on a definitions file it can't read, keeps the empty catalog. It plays the neutral looks with
     the fallback glows instead of the old "no looks", and still reports the error.
   - The probe's `active` becomes `defined` (the catalog has definitions).
3. **F6's rule for `theater_game.dart`.**
   - The lighting wiring moves into a new `StageLighting` (`stage/presentation/stage_lighting.dart`). It covers
     building `StageLights` and `LightingSteps`, reading each scene drawing's light sources and each figure's light
     words before the show, and passing the style, reduced motion and catalog on.
   - `theater_game.dart` delegates to it and ends below 1,250 lines.
   - The three older `values.byName` twins there (`EffectMood`, `EffectStyle` both ways, `EffectKind` from
     `FigureEffectKind`/`StageEffectKind`) become exhaustive switches in plan 1's `script_twins.dart`.
4. **Product record:** `FIRST_DRAFT.md` holds the decision (with the owner's quote and the date). That is written by the
   PR that adds this plan; this plan marks it built.

**Out of scope:** editing a scene's look in the editor; showing look steps or a timeline scrubber; the `stage` split
into a part `lighting` (F6's mark: about 9,000 lines; this plan only measures); any story format change.

## Repository and architecture
- **The editor's view:** `lib/features/editor/presentation/story_editor_screen.dart:394–418` (`_stageView`). It builds
  `SceneStartView(key: ValueKey('editorStage'), cast, scene: Scene(id, backdrop: _c.shownBackdrop(scene), onStage), images: ref.watch(theaterImagesProvider), …)`.
  The scene copy drops `look` (and every other field) today.
- **The view:** `lib/features/theater/stage/presentation/scene_start_view.dart` (403 lines, a `StatefulWidget`). It
  builds `TheaterGame(cast, scenes: [start.scene], images)..paused = true` with no `look`/`mood`, calls `beginScene`,
  then draws frames with `stepEngine(stepTime: 0)` twice. It rebuilds the game when the cast, figures or images change.
- **The game:** `lib/features/theater/stage/presentation/theater_game.dart` (1,353 lines):
  - constructor with `mood`, `style`, `look` (`StoryLook`), `opening`;
  - `useLooks(LookCatalog, {weatherLooks})` (:276) hands the catalog to `_looks.use`, `_lights.use` and
    `_steps.catalog`;
  - the lighting wiring: the `_lights`/`_steps` fields (:116–135), `_sceneLights`/`_lightWords` (:139–140),
    `_loadLights` (:427), `_figureBytes` noting `image.light` (:474), the style and reduced-motion passing in
    `useStyle`/`onLoad`, and the layer lights in the flat image's build (:993);
  - `lookState` (:286), read by `theater_probe.dart:105`.
  Callers of `TheaterGame(`: `theater_screen.dart:106` (`useLooks` after `_readStyles` reads `lookCatalogProvider`; on
  an error it plays without looks), `stage_preview.dart:79` (always `useLooks`), `scene_start_view.dart:127` (never),
  and tests:
  - `test/features/theater/stage/{speaker_cue,scenery,scene_start_view,format_v2_stage,entrances,theater_game,scene_looks,talking,orientation,stage_lights,speaker_head_build}_test.dart`.
- **The gates to remove:**
  - `SceneLookLayer.active` (`scene_look_layer.dart:109`; checks at :148, :220, :232, …; `_catalog` nullable at :79);
  - `StageLights.active` (`stage_lights.dart:159`; `_catalog` nullable at :126; the `_target`/`_refreshCorner`/
    `_refreshTimeLight` uses);
  - `LightingSteps.catalog` nullable (`lighting_steps.dart:66`; the `warm` fallback at :238).
  `LookCatalog.empty()` exists (`looks/domain/look_catalog.dart:21`). A first frame snaps glows and sky bodies to their
  targets (`StageLights._snap`), and the grade starts at once on a cut.
- **Tests that name the mode:**
  - `scene_looks_test.dart:49–54` ("no looks" case);
  - `stage_lights_test.dart:112` (`if (looks) game.useLooks`) and `:293` (`lights.active` false);
  - `integration_test/speaker_cues_test.dart:197,223` (`look.active` waits).
  `test/features/theater/effects/{looks,lighting}_test.dart`'s `grade.active` is the grade's own state, not the mode:
  it stays.
- **Docs that describe the mode:** `docs/modules/theater.md:319` ("`useLooks` not called: the editor's views, the
  tests … the stage plays as before"), `:342` ("only with the scene looks, `useLooks`"); ADR-0028 (no line on it; a
  note is added).

```mermaid
flowchart LR
  subgraph editor_["editor"]
    ESS["StoryEditorScreen._stageView (changed: passes the scene's look, the story's look and mood)"]
  end
  subgraph theater_["theater"]
    SSV["SceneStartView (changed: reads lookCatalogProvider and Weather looks, waits for them)"]
    TG["TheaterGame (changed: always a catalog; delegates lighting; < 1,250 lines)"]
    SLG["StageLighting (new): StageLights + LightingSteps,<br/>scene light sources, figure light words"]
    SLL["SceneLookLayer (changed: no active gate)"]
    LCP["lookCatalogProvider (plan 1: the one source)"]
    TW["script_twins.dart (changed: + EffectMood, EffectStyle, EffectKind)"]
  end
  ESS --> SSV
  SSV --> LCP
  SSV --> TG
  TG --> SLG
  TG --> SLL
  TG --> TW
```

## Decisions
| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | What the editor shows | Outcome 1: the scene's start with its look, as the show's first frame after a cut; the "Weather looks" setting applies; no steps, speaker's light, thunder or opening cover; still, as today. | The owner's yes to the review's question; "as the show draws it" is the view's existing contract (`scene_start_view.dart`'s doc). A still frame keeps the editor calm and its frames cheap (the view draws only on change). Rejected: animating the look in the editor (a running game in an editing screen; battery, and the gestures' frames would compete). |
| 2 | How the view gets the look | `SceneStartView` becomes a `ConsumerStatefulWidget` and gains `StoryLook look = StoryLook.plain` and `StoryMood mood = StoryMood.cheerful` (the story's). It builds `TheaterGame(…, look: look, mood: mood, style: …)` as the theater screen does. Before the first frame it awaits `ref.read(lookCatalogProvider.future)` (an error → `LookCatalog.empty()`, reported like the theater screen does) and `StagePreferences().weatherLooks()` (or a `weatherLooks` constructor override for tests), calls `useLooks`, then `beginScene` and draws. `_ready` turns true only after that, so the view never flashes from neutral to the look. A change of the scene's look (`_Start.same` compares it) begins the scene again; a change of the story's look or mood rebuilds the game. The editor passes `look: script.look`, `mood: script.mood` and the scene with its `look` kept (only the backdrop replaced). | The theater owns reading its definitions and the stage setting (ADR-0028; the editor composes the theater's widget, ADR-0023). Reading through the provider follows plan 1's one source. Rejected: the editor passing a catalog (it can't see `lookCatalogProvider`, and shouldn't). |
| 3 | One mode | The three layers hold a non-null catalog, starting with `LookCatalog.empty()`; `useLooks` replaces it (and still fades a running scene, for the settings preview). Remove `active` and every branch it guards; behaviour "with looks" becomes the only behaviour. `TheaterScreen._lookCatalog()` returns `LookCatalog.empty()` on an error (it still reports it). The probe's `active` becomes `defined` (`catalog.isEmpty` false, or the equivalent the catalog offers; add an `isEmpty` getter to `LookCatalog` if there is none). `TheaterProbe` is exported by `theater.dart`; its only users are integration tests, so the rename is an intended change inside the app (isaqb G4). | The review's "if yes, the mode without looks can go". An empty catalog plays each axis's neutral look and the fallback glows (ADR-0026's fallbacks), so a broken file degrades instead of switching the stage into another mode. Rejected: keeping the mode for tests (the review's point is that two modes hide differences). |
| 4 | Tests whose expectations move | Tests that built a game without `useLooks` now play with the empty catalog: drawn lights glow by default, sky bodies follow the time, the corner sky and the time's light show. Each changed expectation is listed in the execution notes and the PR with its cause ("looks now play: …"). An expectation that moves for any other reason is a bug: stop and find it. The "no looks" cases (`scene_looks_test.dart:49`, `stage_lights_test.dart:293`, the `looks` switch at `:112`) become "empty catalog" cases that check the neutral look and the fallback glows. | Honest accounting of the one intended change. |
| 5 | `StageLighting` | A new `final class StageLighting` in `stage/presentation/stage_lighting.dart`. Constructor: what `StageLights` and `LightingSteps` need from the game, as callbacks (grade, effects budget, sprites, palette, figures on stage, the role → figure lookup, the look layer's look). It owns: `lights` (`StageLights`), `steps` (`LightingSteps`), `use(LookCatalog)`, `style`/`reduceMotion` setters that pass on, `Future<void> load(Iterable<DrawingRef> drawings, TheaterImages images)` (the scene drawings' light sources), `noteFigure(FigureRef, LightTags? light)`, `layerLights(DrawingRef)` (for the flat image's build) and `figureLight(FigureRef)`. `TheaterGame` keeps one `late final StageLighting _lighting` and its `lights`/`lightingSteps` getters (tests and the probe use them). Behaviour unchanged. `StageLighting` stays inside the `stage` part (not exported by `stage/stage.dart` or `theater.dart`); the theater's level-2 diagram doesn't change (isaqb G6). | F6's rule ("the lighting wiring leaves `theater_game.dart` for `StageLights`/`LightingSteps` the next time a plan touches it, back under 1,250") and "a new stage feature comes as its own layer". Rejected: moving it into `StageLights` itself (983 lines already; the light reading isn't drawing). |
| 6 | The remaining twins | `script_twins.dart` (plan 1) gains `effectMoodOf(StoryMood)`, `effectStyleOf(StoryStyle)`, `storyStyleOf(EffectStyle)`, `effectKindOf(FigureEffectKind)`, `effectKindOfStage(StageEffectKind)`, exhaustive. `theater_game.dart`'s seven `byName` calls use them. Plan 1's `twin_enums_test.dart` stays as the guard. | Finishes F8 in the file this plan touches anyway. |
| 7 | Docs and records | `docs/modules/theater.md`: the "as before" lines replaced by "the stage always plays looks; an unreadable file plays the empty catalog's neutral looks"; the editor's view shows the look; `StageLighting`; sizes. ADR-0028: a dated note "One stage mode (review F6)". Architecture §11: the `theater` bullet's `theater_game.dart` size and that the first rule is done; `stage`'s size against the 9,000 mark. `docs/modules/editor.md`: the stage view shows the look. `FIRST_DRAFT.md`: the decision's status "built". `TASKS.md`: tick F6. `docs/log.md`. `CLAUDE.md` "Batches": this plan done is noted by the close of the three plans (the last one closes them: Decision 8). | The review's F6 rules and the owner's product decision. |
| 8 | Closing the three plans | This plan is the last of the three: after its merge it closes on a `docs/close-review-fixes-lighting-looks` branch (its `Done` line, `CLAUDE.md` "Batches" pointing to the M5 batch), pushed, opened as a docs-only PR and merged once green, as `CLAUDE.md`'s batch pipeline describes for a batch's last plan. No architecture review follows (these are review fixes, not a batch). | Keeps `main`'s resume pointer right without a notes-only push on the green head. |

Nonblocking assumption: the editor's widget tests (`test/features/editor/story_editor_stage_test.dart`,
`story_editor_screen_test.dart`) run under a `ProviderScope` already (the screen is a `ConsumerStatefulWidget`). Where
they don't override `lookCatalogProvider`, the bundled files load in the test as they do for `StagePreview`'s tests.

## Tasks
Commit after each task (Conventional Commits, scope `theater`, `editor` or `docs`; no Co-Authored-By or session lines)
and append a line to the execution notes.

### T0 — Start
- Behavior: close plan 2 on this branch if its notes commit is unpushed (cherry-pick, `Done` line, `-D` after checking
  that only its plan file differed). Create `feat/editor-scene-looks` from `origin/main`. Measure `theater_game.dart`,
  `stage` and `theater` (hand-written lines) and note them.
- Check: `python3 scripts/check_boundaries.py` → 0 violations; `script_twins.dart` and `lookCatalogProvider` as plan 1
  left them.

### T1 — `StageLighting` (structure only)
- Behavior: Decision 5; no behaviour change. Move the wiring out of `theater_game.dart`.
- Paths: `lib/features/theater/stage/presentation/stage_lighting.dart` (new), `theater_game.dart`, adjacent tests
  (constructor-level only), a new `test/features/theater/stage/stage_lighting_test.dart` (load reads every scene
  drawing's light sources once, a failing read gives none, `noteFigure`/`figureLight`, style and reduced motion reach
  both).
- Check: `flutter test test/features/theater` → pass unchanged; `wc -l theater_game.dart` noted (lower than at T0).

### T2 — The remaining twins
- Behavior: Decision 6.
- Paths: `script_twins.dart`, `theater_game.dart`.
- Check: `grep -n "byName" lib/features/theater/stage/presentation/theater_game.dart` → nothing; `flutter test test/features/theater/stage/twin_enums_test.dart` → pass.

### T3 — One stage mode
- Behavior: Decisions 3–4.
- Paths: `scene_look_layer.dart`, `stage_lights.dart`, `lighting_steps.dart`, `stage_lighting.dart`, `theater_game.dart`
  (`useLooks` doc, `lookState`), `theater_probe.dart`, `theater_screen.dart` (`_lookCatalog`),
  `looks/domain/look_catalog.dart` (`isEmpty` if needed), the theater tests listed under "Repository and architecture",
  `integration_test/speaker_cues_test.dart` (wait for `defined`).
- Check: `flutter test test/features/theater test/app` → pass, every changed expectation listed with its cause;
  `grep -rn "\.active\b" lib/features/theater/stage/presentation/{scene_look_layer,stage_lights}.dart` → nothing.
- Stop if: an expectation moves for a reason other than looks now playing.

### T4 — The editor shows the look
- Behavior: Decisions 1–2.
- Paths: `lib/features/theater/stage/presentation/scene_start_view.dart`, `lib/features/editor/presentation/story_editor_screen.dart`,
  tests:
  - `test/features/theater/stage/scene_start_view_test.dart`: a night scene's start shows the night grade, which the
    plain look doesn't; a drawn sun is hidden at night; "Weather looks: off" drops the weather tint; a catalog error
    still shows the scene, neutral; gestures as before; a change of the scene's look begins it again;
  - `test/features/editor/story_editor_stage_test.dart`: the editor passes the scene's look and the story's look and
    mood (the view's widget properties);
  - phone and tablet sizes, portrait and landscape, as the existing tests do.
- Check: `flutter test test/features/theater/stage/scene_start_view_test.dart test/features/editor` → pass.

### T5 — Docs and records
- Behavior: Decision 7. Measure `theater_game.dart` (below 1,250), `stage` and `theater`, and write them with the date.
- Paths: `docs/modules/theater.md`, `docs/modules/editor.md`, `docs/architecture/adr/0028-looks-are-data.md`,
  `docs/architecture/architecture.md` (§11, and §6 if a runtime view names the editor's stage),
  `FIRST_DRAFT.md` (status line), `TASKS.md`, `docs/log.md`.
- Check: boundary check 0 violations; docs validator conformant.

### T6 — Documentation impact (document-with-okf)
- Run `document-with-okf` as an impact check on the branch diff; apply its targeted updates.
- Check: docs validator; boundary check.

### T7 — Gates, review, device run, delivery, close
- Local gates: as in `CLAUDE.md` "Build & test".
- `/code-review` at medium effort; fix confirmed findings.
- Device run (Android; no native change):
  - an own clone of the `Pixel_7` AVD, cold boot, animations off, `DEVICE_SETTLE`;
  - build once, then run `manual_adjustment_test`, `speaker_cues_test`, `stage_preview_test`, `sample_show_test`,
    `sample_stories_test`, `app_test`;
  - take one screenshot of the editor's stage view on a night scene with a drawn light, phone and tablet, from the
    integration run's screenshot step or a small added `takeScreenshot` in `manual_adjustment_test`. Use a sample-pack
    story: after replace-real-drawings it is drawn from the made-up set, so the picture may be committed to the PR;
    never a real drawing;
  - stop only the processes this session started, and delete the clone.
- Delivery:
  - note the intent in the execution notes;
  - push `feat/editor-scene-looks`;
  - open the PR: title `feat(theater): the scene's look in the editor and one stage mode`, body from `pr-summary`,
    head-commit links, no "Generated with" line;
  - note the PR URL and run ids.
  Don't merge. After the coordinator merges it: Decision 8's close-out.

## Verification
| Acceptance | Check |
| --- | --- |
| The editor shows the look | `scene_start_view_test.dart`'s new cases; `story_editor_stage_test.dart`; the device run's screenshots (phone, tablet) |
| One mode | no `active` gate left (T3 grep); the empty-catalog cases; the theater screen's error path test (an unreadable catalog plays neutral looks) |
| F6's rule | `theater_game.dart` below 1,250 lines (T5); `stage_lighting_test.dart` |
| Twins | no `byName` in `theater_game.dart`; `twin_enums_test.dart` |
| Docs | boundary check, validator, the sizes in §11 |
| All | `CLAUDE.md` gates; `/code-review`; CI `checks` and `platform` (Android) green (pending at hand-back) |

Pending manual acceptance for the owner: the editor's stage view on a real phone and tablet with a story whose scenes
have a night, a storm and a sunset look.

iOS: no native change; the nightly run covers it.

## Authority
- Edits: the repository paths above, plus adjacent tests and generated files.
- Checks: the local checks above; the Android emulator clone, created and deleted by this session.
- VCS: branch `feat/editor-scene-looks`, commits, push, one PR; after the merge, the close-out branch and its docs-only
  PR (Decision 8). No merge of the feature PR by this session.
- Not allowed: dependency changes, money, accounts, repo settings.

Blocking questions: none.

## Open questions (with the default used if the owner doesn't answer)
- **Q1 · Moving weather in the still editor view:** Default: rain, snow and fog show their first, pre-warmed frame,
  still. The alternative is colours and lights only, with no streams in the editor: calmer, but the editor then shows
  less than the show.
- **Q2 · When it runs:** Default: right after plan 2, before the M5 batch (the owner's "sooner"; M5 touches neither
  `theater` nor `editor`). The alternative is after M5 plan 1, alongside the batch, to start M5 a day earlier.

## Review
Revision 1 — self-review done (stranger test). `isaqb-software-architect` check in planning mode on 2026-12-23 over the three plans: sound, no new module, module arrow, cycle or data ownership change; `stories` stays at seven enforced parts (eight with the planned `sharing`). Six low findings, all folded in: G1 `removeMarked` refuses reserved marks and a guard test keeps it in `lib/app/developer` (plan 1, Decision 4); G2 `LightTags`' admission named by its two kinds (plan 1, Decision 1); G3 the writer's light source kinds named once in `stories/script` later (a `TASKS.md` line); G4 the exported `TheaterLookVocabulary` constructor and `TheaterProbe.active` changes recorded as intended (plans 1 and 3); G5 the remembered way to create a story keeps its preference key (plan 2, Decision 1); G6 `StageLighting` stays inside `stage` (plan 3, Decision 5). Approved by the owner's decision of
2026-12-23 quoted above; the open questions have defaults and block nothing.
The written plans with their defaults were approved by the owner on 2026-12-23 ("Okay", answering "Do you approve the three plans in PR #188 with these defaults?").

## Execution notes (nonbinding)
- T0 (2026-12-23): plan 2 (story-maker-part) was already closed on this branch (its notes and `Done` commits, `e68b453e`, `c81bd252`, kept for this PR); `feat/editor-scene-looks` from `origin/main` `fb8b51fe`, clean tree. Measured on `origin/main` (wc -l, `*.g.dart` left out): `theater_game.dart` 1,353; `stage` 7,708; `theater` 17,661 (`effects` 7,397, `performance` 1,319, `looks` 1,193). Boundary check 0 violations; `script_twins.dart` (seven switches) and `lookCatalogProvider` as plan 1 left them.
- T1: `StageLighting` (`stage/presentation/stage_lighting.dart`) builds `StageLights` and `LightingSteps` (the steps' pools and shade wired inside), reads the scene drawings' light sources (`load`), keeps the figures' light words (`noteFigure`, `figureLight`), gives the light layers of a backdrop (`layerLights`) and passes catalog, style and reduced motion on. Adjustments: `load` takes the scenes (it finds the drawings and travel tiles itself) and returns the light layers' figures, so the game only loads their sprites; `layerLights` takes the `Backdrop` (the game's view builder passes it as is). The lighting wiring alone took `theater_game.dart` to 1,315 lines only (the plan assumed it would reach below 1,250): to meet F6's rule, the image loading helpers (which images a scene and the roles need, `sceneryOf`/`roleFiguresOf`, and the decoder `decodeSprite`) moved to `stage/presentation/stage_image_loading.dart`, unchanged; reason: they are pure functions without stage state, the smallest further move that keeps the game's behaviour. `theater_game.dart` 1,244 lines. New `stage_lighting_test.dart` (4 tests). `flutter test test/features/theater` 533 passed unchanged; boundary check 0.
- T2: `script_twins.dart` gains `effectMoodOf`, `effectStyleOf`, `storyStyleOf`, `effectKindOf`, `effectKindOfStage` (`rest`, `thunder` and `rainbow` throw, as `byName` did; the game never asks for them); no `byName` left in `theater_game.dart` (1,245 lines); `twin_enums_test.dart`'s by-name group became switch tests. `flutter test test/features/theater/stage` 304 passed.
- T3: one stage mode. `SceneLookLayer`, `StageLights` and `LightingSteps` hold `LookCatalog.empty()` until `useLooks`; every `active` gate and its branches are gone (`SceneLookLayer` sets the grade's own fade to 0 at construction, as `use` did; `playStream` no longer returns a bool). `LookCatalog.isEmpty` added; `SceneLookLayer.defined`, the game's `lookState.defined` and `TheaterProbe.look.defined` (was `active`; intended, isaqb G4). `TheaterScreen._lookCatalog()` returns the empty catalog on an error (still reported) and always calls `useLooks`. `LightingSteps._colourOf` keeps its `warm` fallback colour when the catalog has no glow variant (reason: the empty catalog's default glow colour differs; behaviour kept). Changed expectations, all "looks now play": `scene_looks_test` "without definitions…" → the empty catalog plays the neutral look (`defined` false, no grade, no streams, no storm; thunder and the rainbow still draw); `stage_lights_test` "without the scene looks…nothing glows" → with the empty catalog every layer shows and the lights glow by kind (no time of day in the empty catalog: the neutral time shows every sky body; the optional window stays dark; no corner sky); `scene_looks_screen_test`'s record field renamed. No other expectation moved (`flutter test test/features/theater test/app` 678 passed). New: `scene_looks_screen_test` "an unreadable definitions file plays the neutral looks and is reported". `integration_test/speaker_cues_test.dart` waits for `look.defined`. No `.active` left in `scene_look_layer.dart`/`stage_lights.dart`.
- T4: `SceneStartView` is a `ConsumerStatefulWidget` with the story's `look`, `mood` and `style` and test overrides `weatherLooks`/`effectsLook`; before its first frame it reads `lookCatalogProvider` (an error: the empty catalog, reported) and the stage settings, calls `useStyle` and `useLooks`, then begins the scene; `_Start` keeps and compares the scene's look; a change of the story's look, mood or style rebuilds the game. The editor passes the scene with its look (only the backdrop replaced) and `script.look`/`mood`/`style`. Adjustments: the view also applies the stage setting "Effects look" and the story's style (reason: "as the show draws it"; the glows draw in the effects' style); `_step` now waits (up to 10 frames) until the game widget has attached the stage, because a paused Flame game steps only when attached and the widget attaches it a frame after loading: without that the first still frame never ran the lights' and the grade's update (found by the new test: the drawn sun stayed visible at night); after the grade shader has loaded the view draws once more. Tests: `scene_start_view_test` (+9: night and a hidden sun at four sizes with a tap, the plain day, "Weather looks: off", the rain's first frame, unreadable definitions, a scene look change), `story_editor_stage_test` (+4: the view's look, mood, style and scene look at four sizes). `flutter test test/features/theater test/features/editor test/app` 723 passed.
- T5: docs: `docs/modules/theater.md` (interface, layout, sizes and F6's rules, the scene start view, one stage mode, glows always, `StageLighting`), `docs/modules/editor.md` (the stage view with its look, the sequence diagram), ADR-0028 note "One stage mode", architecture §4 (the editor's stage view) and §11 (sizes, rules (1) done, `stage` 7,951 against the 9,000 mark), FIRST_DRAFT.md (built), `TASKS.md` (F6 ticked with sizes and the pending device check), `docs/log.md`. Measured (wc -l, `*.g.dart` left out): `theater_game.dart` 1,245; `stage` 7,951; `theater` 17,907 (`effects` 7,397, `performance` 1,319, `looks` 1,196). Boundary check 0 violations; validator conformant (3 tolerated warnings). §6 names no editor stage runtime: unchanged.
- T6: document-with-okf impact check (targeted update) on the branch diff: two gaps fixed, the effects catalog's scene looks section (every stage plays the looks, the editor's stage view too; unreadable definitions: neutral looks) and the theater page's internal layout (`StageLighting`, `stage_image_loading.dart`); ADR-0023's composition note and the editor's §5 row still hold. Validator conformant (3 tolerated warnings); boundary check 0.
- T7 gates (2026-12-23, after the review fix): `dart format` 0 changed; `flutter analyze` no issues; `flutter test` 3,956 passed, 22 skipped; `check_boundaries` 0 violations; `check_spdx` 0; `check_licenses.sh` permissive only; `build_runner build` no diff; `fetch_assets --check` 20 verified; OKF validator conformant (3 tolerated warnings). `/code-review` medium: 2 findings. Fixed: with the empty catalog a `night`/`day` step no longer darkened the stage (the effect played without its light and the grade had no such time): it now keeps its own light when the catalog has no definition of that time (`scene_looks_test` + 1). Rejected: "the stage settings' read may throw and leave the editor's view blank" (`StagePreferences._read` catches every error and returns the default). `sample_stories_test` now opens the elephant sample's editor stage (a moonlit night on a stage set with drawn lights), checks the look and takes `editor-stage-night` (the plan's screenshot; the sample pack is made up).
- T7 device run (2026-12-23, own clones of Pixel_7 and Pixel_Tablet, arm64 API 34, cold boot with wiped data, animations off, `android_settle.sh` 147 s each; the APK built once from `suite_entry.dart`): `manual_adjustment_test`, `speaker_cues_test`, `stage_preview_test`, `sample_show_test`, `sample_stories_test`, `app_test` all passed on phone and tablet; clones deleted. `sample_stories_test` now opens the kitchen sample's third scene (moonlit night with more light words than the elephant's, whose first scene also showed no drawn light source) and takes `editor-stage-night`: the night grade, clouds and the moon's corner light show; 0 drawn light sources (the kitchen's lamp, window and moon are in the stage set's plate, whose flat lists none: data, the same images port and `_sourcesOf` as the show). Found: on the emulator a graded stage's screenshot is flipped vertically (the drawing and the moon's pool; ungraded stages upright; `stage_grade.frag` unchanged since the looks spike) → follow-up in `TASKS.md`, owner's Android device check.
- Delivery intent (2026-12-23): push `feat/editor-scene-looks`, open the PR "feat(theater): the scene's look in the editor and one stage mode"; no merge (the coordinator merges).
- Delivered (2026-12-23): pushed `feat/editor-scene-looks` at `66173ea884cbb6c86d8488c2b5bccdc7b6c5314e`, PR https://github.com/AlSherif/kritzel-theater/pull/194; runs: Platform 51428781223, CI 51428781539, CLA 51428781627 (completed). This notes commit stays local (unpushed); the coordinator watches CI and merges.
- T7 grade orientation (2026-12-23, the coordinator held the merge): the flipped night stage was not this PR's embedding: an experiment (a CustomPaint through `stage_grade.frag` with neutral uniforms, red over blue) came out upside down on the Android emulator (Impeller OpenGL ES) in every embedding, at the window's origin, offset, clipped, in a list, scaled, under an opacity or a repaint boundary, partly off screen, on the live screen (`adb screencap`) as in the screenshots; main's upright show screenshots were ungraded (the speaker shade alone takes the overlay path, not the filter). Without the `IMPELLER_TARGET_OPENGLES` flip both filters came out upright (the transition's iris opened at its centre). Decision: measure instead of assume (a fixed rule could be wrong on a device that follows dart:ui's documented flip; review finding): `filter_orientation.dart` draws red over blue through `shaders/filter_probe.frag` once before either shader loads; `uFlipY` flips only where it came in upside down (the emulator: not flipped; Metal: not flipped). Guard: `sample_stories_test` reads back the `editor-stage-night` and `show-stage-night` screenshots and checks that the night's light pool is brighter than its mirror image (a ring around the light source's own glow, after the editor's night reached its darkness: review findings); it failed with the old flip (pool 141 vs mirror 214) and with a forced wrong flip (139 vs 214), passed fixed (editor 201 vs 134, show 213 vs 82). `/code-review` medium on the fix: 3 findings, all fixed (ring, measured flip, the editor's wait). Device runs with the final build: phone and tablet emulator clones and iPhone 18 Pro / iPad Pro 13-inch (M5) simulators (iOS 27.2, Metal): `manual_adjustment_test`, `speaker_cues_test`, `stage_preview_test`, `sample_show_test`, `sample_stories_test`, `app_test`. `TASKS.md` follow-up ticked (pending the owner's real Android phone check).
- T7 review of the probe (`/code-review` medium on `a90603a6`): 4 findings. Fixed: a measured flip turned the shared `uv` and so the positions too (pools, sky band, shade, iris): the probe now also paints by the coordinates alone, and the filters turn the positions (`uFlip.x`) and the input's sampling (`uFlip.y`) apart; a failed measurement is no longer cached (`4a4f3033`). Answered, not changed: "the offscreen probe may differ from the onscreen stage" and "the guard only logs the probe": on the devices CI and this run cover, the screenshot check fails whenever the probe's verdict and the screen disagree (shown by the forced wrong flip); a device whose input really comes in flipped isn't available here, so the owner's real Android phone check stays. Final device runs with `4a4f3033`: phone and tablet emulator clones and the iPhone and iPad simulators, the six files above, all passed (the probe measured nothing flipped on the emulator); full `flutter test` 3,957 passed (22 skipped) on `a90603a6`, `test/features/theater` + `editor` 581 on `4a4f3033`; analyze, format, boundaries, SPDX, licences, build_runner (no diff), validator clean.
- Delivery intent (2026-12-23, second push): push the orientation fix with the earlier notes commit, refresh the PR body; no merge.
- Delivered again (2026-12-23): pushed `fe09757099ae34f009a5cca05a03dfad325dcd8a` to PR https://github.com/AlSherif/kritzel-theater/pull/194 (body refreshed, head-commit links); runs: CI 51446414187, Platform 51446414208, CLA 51446404196 (completed). This notes commit stays local; the coordinator watches CI and merges.
- T7 CI black stage (2026-12-24, Platform 51446414208 failed `android-test (phone 2/3)` and `(tablet 2/3)`: "darker (0.0) than its mirror image (0.0)"): the CI's screenshots show the graded editor stage completely black on the x86_64 SwiftShader emulator, and so did the run before the orientation fix (51428781223, old flip): the shader grade draws black there, nothing to do with the orientation. Not reproducible on an arm64 Pixel 7 clone with `-gpu swiftshader_indirect` (upright, 197 vs 138). Decision: each filter now runs only where a check at a large tablet stage's size draws right (`filter_orientation.dart`: the grade with a test night, the transition closed in green, the real shaders and every uniform; colours compared relatively; up to three tries), else the plain fallback (verified by forcing it: upright, 199 vs 151; show 198 vs 84). The guard fails with "could not measure" for a blank stage (grid and rings within 20), no pool or an off-screen ring, and names the device's filter check. `/code-review` medium on `efeebcc8`: 5 findings (probe size, permanent fallback after one bad check, absolute colour thresholds, sparse blank grid, small probe uniform block), all fixed. Device runs: Android clone (SwiftShader) `sample_stories_test`, `sample_show_test` passed, filters working, flip none; iPhone 18 Pro simulator (Metal) `sample_stories_test`, `sample_show_test` passed, filters working, flip none (editor 199 vs 136, show 180 vs 93).
- Delivery intent (2026-12-24, third push): push the fallback and the guard's "could not measure" with the notes, refresh the PR body; no merge.
- Delivered again (2026-12-24): pushed `18cd82c006e7c12a58ff44d237bf91616090a411` to PR https://github.com/AlSherif/kritzel-theater/pull/194 (body refreshed, head-commit links); runs: CI 51463021431, Platform 51463021433, CLA 51463017671 (completed). This notes commit stays local; the coordinator watches CI and merges.
- T7 CI black stage, round 2 (2026-12-24): Platform 51463021433 failed on phone 2/3 and tablet 2/3 with "could not measure: the stage is blank (0..0; … grade filter works: true …)": the offscreen check passes, the on-screen graded stage is black. Push 1 of up to 3 is diagnostic: `CAPTURE_HOOK` in the runner (adb screencap of the real screen and logcat's backend line on a `KRITZEL_CAPTURE` line, self-tested), captures of both night stages in the image view and the app's own surface, both guards measured before failing, and a temporary on-screen grid of filter variants (`integration_test/support/filter_diagnostics.dart`). Locally (arm64 SwiftShader, Impeller OpenGLES) all variants render the same on screen and offscreen.
- T7 CI black stage, found (2026-12-24): the diagnostic push (`63e4ba18`, Platform 51470912837, CI 51470912913, CLA 51470906564: all green) showed the cause. On the CI's x86_64 emulator (Impeller OpenGLES, as locally) `integration_test`'s image view goes stale: in image-view mode the real screen (adb screencap) still showed the Library from before the editor, while the app's own surface drew the graded night stage right and upright, in the editor and in the show. Every filter variant drew the same on screen and offscreen, phone and tablet. After the image view was reverted and converted anew, the screenshots measured right (editor 202 vs 132, show 176 vs 79 on the phone; 201 vs 129, 176 vs 77 on the tablet). Decisions: (1) the night screenshots go through `takeFreshScreenshot` (`integration_test/support/stage_orientation.dart`: revert, a surface capture as evidence, convert twice), and the guard keeps "could not measure" and measures both stages before failing; (2) the filter-works gate (`efeebcc8`, `eacaf8b9`) is taken out again, back to `fe097570`'s small flip probe, because its premise, a grade drawn black, was a test artifact, and it cost two tablet-size renders at the first stage load; (3) the runner keeps `CAPTURE_HOOK` (self-tested; captures in `captures/`, outside the screenshot count; bounded to 30 s), and the temporary filter diagnostics are removed. `/code-review` medium on the cleanup: 3 findings (captures counted as screenshots, an unbounded hook, a convert that is a no-op while the revert is pending), all fixed. Local Android clone (SwiftShader) `sample_stories_test` passed; the iOS path is a plain screenshot, and the app code equals `fe097570`'s, which passed on the iPhone 18 Pro simulator.
- Delivery intent (2026-12-24, fifth push): push the cleanup, refresh the PR body; wait for Platform; no merge.
- Delivered again (2026-12-24): pushed `d3dd290046a69e3fbba276d594272c1b9e46110e` to PR https://github.com/AlSherif/kritzel-theater/pull/194 (body refreshed, head-commit links); runs, all green: CI 51479519605, Platform 51479519735 (every Android shard; `sample_stories_test` editor 202 vs 132 and show 213 vs 79 on the phone, 201 vs 129 and 145 vs 77 on the tablet), CLA 51479516603. origin/main (PR #195) not merged in, since no further push was needed. This notes commit stays local; the coordinator merges.
- Done: 2026-12-24, merged as PR #194 (merge commit 3d11f61e) after CI passed on d3dd2900 (four CI rounds: the shaders' OpenGL ES flip turned graded stages upside down — fixed with a measured flip; the black stage on CI was the test's stale Android screenshot image view, not the app); branch deleted, main pulled. Not to be resumed.
