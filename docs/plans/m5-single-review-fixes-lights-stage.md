---
type: Plan
title: "M5 · Single plan · Review fixes \"Lights & stage\""
description: "The fixes of the architecture review of the batch 'Lights & stage' that the owner placed in one single plan (2026-12-28: 'okay', with H2 asked about separately): H1, theater_game.dart back under its mark of about 1,250 lines (the test readouts into their own file, the room decision into StageLighting behind a new lighting port, the rainbow warm-up into SceneLookLayer.use, the speaker head's deferred write into a small class); H4's first step, the plate rule (which cut-outs a plate painted out, which scan findings it still shows) moved from the drawings library's data adapter into its domain and the drawn lights read per plate like the clouds, so a cut-out light a chosen plate kept painted is lit (the only behaviour change, closing the batch's follow-up); H7, a BalanceScreen use case; H8, size marks as data in architecture-rules.json with a 'past mark' report in the boundary checker, with marks for effects (about 13,000, the owner's H3 decision) and stories/stage_sets; H10, one docs pass. 0 USD, no format change."
tags: [plan, review-fixes, theater, lighting, drawings, stories, stage_sets, architecture-rules, docs, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-28T18:00:00Z }
contract_version: 3
plan_id: review-fixes-lights-stage
milestone: M5
batch: "Single plan"
revision: 1
approval: 'approved by the owner 2026-12-28 ("review-fixes-lights-stage -> alright")'
mode: detailed
baseline: 1e4068fa
---
# M5 · Single plan · Review fixes "Lights & stage"

Ticket: none. TASKS.md, M5, under the batch "Lights & stage": "Review fixes 'Lights & stage'". Source: the
[architecture review](../evaluations/architecture-review-lights-stage.md) of the batch (PR #247, findings H1–H10).

**Approval of the scope:** the owner, 2026-12-28. The coordinator asked: "Do you accept the review findings as
recommended? That means writing the plan "review-fixes-lights-stage" (H1, H4's first step, H7, H8, H10) for your
approval, adding H6 to story-quality work, setting the effects part's limit at about 13,000 lines with weather moved
into its own part (H3), and doing H5 before the figure animation." The owner answered **"okay, but H2, we can also
solve by increasing the limit - explain your solution and the benefits."** H2 is done by story-quality plan 6 (PR #248);
H3's cut, H5, H6 and H9 are placed in `TASKS.md` with the owner's words; none of them is in this plan. This plan's own
decisions (the table below) wait for the owner's approval of revision 1.

Mode **detailed**: a public port of `drawings` gains a parameter (`FigureCatalog.lights`, consumers `stories` and
`theater`), a rule moves from a data adapter into a domain, `architecture-rules.json` gains a key and the boundary
checker a report, and one visible behaviour changes. No new module, part or module dependency, no data moving, no
persisted format change, no new package. **Size: M** (6 tasks, about a day). **Budget: 0 USD** (no AI call).

**When and where:** after the owner approves this revision, before the batch "Themes & design" starts: its plans 7
(ADR-0034, a figure put back changes a plate's `removed` set), 9 (the end of a show in `theater/stage/presentation`) and
12 (the stage set editor) step on what this plan changes. Worktree `../kritzel-theater-next` (create it again from
`origin/main` if it is gone), branch `feat/review-fixes-lights-stage` from `origin/main`. The batch "Story quality" runs
alongside in its own worktree; it shares `TASKS.md`, `docs/log.md`, `docs/plans/index.md`, `architecture.md` §11 and
`docs/modules/stories.md` with this plan: chain the PRs (merge one, rebase the other), never in parallel.

## Outcome and scope
1. **H1, the game under its mark.** `lib/features/theater/stage/presentation/theater_game.dart` (1,381 lines) goes to
   **at most 1,240 lines** without a behaviour change: the test readouts, the room decision, the rainbow warm-up and the
   speaker head's deferred write leave it (details below). `theater.md`'s rule (2) holds: nothing new comes in.
2. **H4's first step, one plate rule, lights per plate.** "Which cut-outs a plate painted out, and so which of the AI
   scan's findings it still shows" is one domain function in `drawings/library/domain`, used by the lights and the
   clouds. `FigureCatalog.lights(DrawingId, {FigureId? plate})` reads per plate as `clouds` does, and `stories`'
   `LibraryLightLookup.plateLights` asks for the screen's plate. **The one behaviour change:** a cut-out light (a sun, a
   moon, a lamp, a window) that a stage set's chosen plate kept painted is now a plate light on stage: lit, and a drawn
   sun or moon becomes the key as plan light-sources-and-shapes defines. A whole drawing (its automatic plate) plays as
   before. Closes the `TASKS.md` follow-up "the drawn lights read only a drawing's automatic plate".
3. **H7, a use case for "Balance sizes".** `BalanceScreen` in `stories/stage_sets/domain`; the button keeps only its UI
   state.
4. **H8, marks as data.** `architecture-rules.json` holds the size marks; `scripts/check_boundaries.py` prints every
   marked file or folder past its mark (a warning, never a failure) and fails only on a mark whose path doesn't exist.
   Marks: the five already in prose, plus `effects` at 13,000 (the owner's H3 decision) and `stories/stage_sets` at
   10,500.
5. **H10, one docs pass,** with the sizes re-measured after this plan.

**Non-goals:** H2 (done by story-quality plan 6), H3's cut (the part `weather`, before plan B; a `TASKS.md` line), H4's
second step (one sky reading per drawing, with plan B or the next drawn sky thing), H5 (a per-figure light component,
before the basic figure animation), H6 (the writer's light needs from the look vocabulary, story-quality work), H9 (the
owner's tablet run), trimming the `effects` entries (part of H3's cut), any change to a story, stage set, scan or
database format, any visual change beyond Outcome 2.

## Repository and architecture
All paths from the repository root; commands run there (`export PATH=…` from `CLAUDE.local.md` for Flutter). Baseline
`1e4068fa` (PR #248 merged). Modules touched: `theater` (parts `stage`, `lighting`), `drawings` (part `library`),
`stories` (part `stage_sets`), plus `architecture-rules.json`, `scripts/check_boundaries.py`, `tool/` callers and docs.
Allowed dependencies are unchanged (`python3 scripts/check_boundaries.py`). Line numbers below are the baseline's.

### H1: what leaves `theater_game.dart`
| What (baseline lines) | Where it goes | About |
| --- | --- | --- |
| `lookState` (`:326`), `cloudState` (`:345`), `cloudWeather` (`:358`), `weatherState` (`:360`) | `stage/presentation/stage_readouts.dart` (new): `extension StageReadouts on TheaterGame` with the same four getters and record shapes, built from the game's public `looks`, `grade`, `lighting`, `effects` and `views` (Decision 1) | −78 |
| The room decision: `_settings`, `_indoorWords`, the setting load in `onLoad` (`:507`), `_indoorsBySetting` (`:720`), `_indoorWords = catalog.indoorWords` (`:323`), `_grade.indoors = …` (`:758`) | `StageLighting` (Decision 2) | −22 |
| The rainbow warm-up in `useLooks` (`:305–320`) | `SceneLookLayer.use` (it has the catalog and `effects.atlas`) | −16 |
| The speaker head's deferred write (`_headDeferred`, `_deferredHead`, `_setSpeakerHead`, `:609–639`) | `stage/presentation/speaker_head_writer.dart` (new): a small class that writes a `ValueNotifier<Offset?>` at once outside the build phase and after the frame inside it, latest value wins, nothing after the stage is removed | −27 |

Binding:
```dart
// lighting/domain/stage_setting_reader.dart (new; exported by lighting.dart and lighting_model.dart)
/// The setting words of a scene drawing (plan light-sources-and-shapes, "Rooms").
abstract interface class StageSettingReader {
  Future<List<String>> setting(DrawingRef drawing); // empty when unknown
}

// stage/domain/theater_images.dart
abstract interface class TheaterImages
    implements StageLightReader, StageCloudReader, StageSettingReader { ... } // `setting` gets @override

// lighting/presentation/stage_lighting.dart
Future<Set<FigureRef>> load(Iterable<Scene> scenes, StageLightReader images,
    {StageCloudReader? clouds, StageSettingReader? settings}); // a failing read gives no words
void use(LookCatalog catalog);   // also keeps catalog.indoorWords (built-in words until then)
void begin(Scene scene);         // as today, plus grade.indoors = the room decision for scene
```
- The room decision is the baseline's `_indoorsBySetting`, word for word: no room for the room times
  (`indoorTimes`), none without an image backdrop, else `isIndoors(time, setting words, indoorWords:)`.
- The game calls `_lighting.load(_scenes, _images, clouds: _images, settings: _images)` and `_lighting.begin(scene)` at
  the place of today's `_grade.indoors = …` and `_lighting.begin()`, so the order inside `_newScene` is unchanged.
- `TheaterProbe` (`theater_probe.dart`, a `part` of `theater_screen.dart`) and the tests keep calling
  `game.lookState` and friends; `theater_screen.dart` and the test files import `stage_readouts.dart`. Integration tests
  that read an editor's game (`integration_test/sample_stories_test.dart:227`) import it too.
- If (a)–(d) leave the file above 1,240 lines, move the static scene helpers (`_opening`, `_startingOn`, `_unit`, the
  stage length helper, `_limited`) into `stage/presentation/scene_placement.dart` as a pure move.

### H4: the plate rule in the domain
Today `DriftDrawingLibrary.clouds` (`library/data/drift_drawing_library.dart:584–610`) decides which cut-outs a plate
painted out (`AllCutOutsRemoved`: all; `ChosenRemoved`: its `removed`; a figure that is no plate of the drawing: none)
and passes their boxes to `plateClouds`; `lights` (`:574–582`) passes every cut-out's box to `plateLights`. The rule
"which findings stay" (`findingsOnPlate`, `heldShare`, `_share`) lives in `library/domain/drawing_lights.dart`.

Binding after this plan:
```dart
// library/domain/plate_findings.dart (new): the plate rule in one file (ADR-0015)
/// The boxes (0..1 of the drawing) of the cut-outs [recipe] painted out: every one of [cutOuts] for the
/// automatic plate, only those in `removed` for a chosen plate. [cutOuts] are the drawing's figures without
/// its plates; the drawing is [widthPx] × [heightPx].
List<NormRect> paintedOut(PlateRecipe recipe, Iterable<Figure> cutOuts,
    {required int widthPx, required int heightPx});
/// Moved here unchanged from drawing_lights.dart: findingsOnPlate, heldShare, _share.

// library/domain/figure_catalog.dart
Future<List<DrawingLight>> lights(DrawingId id, {FigureId? plate}); // the doc says what clouds' says
```
- `drawing_lights.dart` keeps `DrawingLight` and `plateLights`, `drawing_clouds.dart` keeps `DrawingCloud` and
  `plateClouds`; both import `findingsOnPlate` from `plate_findings.dart`. The part's entries (`library.dart`,
  `library_model.dart`) export `paintedOut` only if a caller outside the part needs it (none is planned).
- `DriftDrawingLibrary`: one private helper resolves the drawing, its scan record, the cut-outs and the recipe
  (`plate == null` → `const AllCutOutsRemoved()`; a `plate` that is not a plate of `id` → no findings) and returns
  `paintedOut(…)`; `lights` and `clouds` both use it. No other rule stays in the adapter.
- `stories/stage_sets/data/library_light_lookup.dart`: `plateLights(plate)` calls
  `_library.lights(place.drawing, plate: FigureId(plate.id))`, as `plateClouds` does. `LightLookup` is unchanged.
- `theater/performance/presentation/stage_theater_images.dart` (a whole drawing: its automatic plate) is unchanged.
  `tool/story_player/lights_bench.dart` and every test fake of `FigureCatalog.lights` take the new parameter.
- Stage set lights are computed live from the screen (`StageSetCatalog.flatLights`, "as the screen is now"); nothing
  stored changes, so existing stage sets and the sample pack show the kept lights at once.

**What families see:** by the sample pack's data, the chosen plates of the street (its sun, the lamp, the two houses'
windows), the kitchen, the robots, the boats, the elephant and the tanks keep cut-out lights painted; those become lit
plate lights (a light with the glow word `optional` only when the story asks for it). `test/features/theater/lighting/
one_sun_test.dart` already counts a sun "cut out and left on this plate", so it stays the guard against two suns.

### H7: `BalanceScreen`
```dart
// stories/stage_sets/domain/balance_screen_use_case.dart (new)
/// "Balance sizes" for one screen (plan figure-balancing): its placed figures balanced inside its plate's
/// rectangle (drawings' contain rule; the whole stage for paper or a gone plate), each figure's aspect from its
/// library figure (a gone one stays as it stands), the huge size class read through the catalog.
final class BalanceScreen {
  const BalanceScreen(this._figures);
  final FigureCatalog _figures;
  Future<List<PlacedFigure>> call(StageScreen screen, Map<FigureId, Figure> figures);
}

// stories/stage_sets/domain/start_size.dart: moved from the static StageSetFromPictures.hugeFigures
Future<Set<FigureId>> hugeFigures(FigureCatalog figures, List<PlacedFigure> parts);
```
- The body is today's `balanceScreen` (`presentation/balance_button.dart:16`), unchanged.
- `BalanceSizesButton` takes `required BalanceScreen balance` instead of `catalog`; the editor
  (`stage_set_editor_screen.dart:889`) passes `BalanceScreen(catalog)`. Its states, keys, texts and snack bars stay.
- `StageSetFromPictures` and `tool/sample_stories/sample_build.dart` call the top-level `hugeFigures`.

### H8: size marks as data
```json
"sizeMarks": {
  "skip": ["*.g.dart", "*.steps.dart", "*/key_service_api/*"],
  "marks": {
    "lib/features/theater/stage/presentation/theater_game.dart": 1250,
    "lib/features/theater/stage": 9000,
    "lib/features/theater/lighting": 6000,
    "lib/features/theater/effects": 13000,
    "lib/features/stories/writing": 9000,
    "lib/features/stories/writing/domain/story_request.dart": 750,
    "lib/features/stories/stage_sets": 10500
  }
}
```
- A mark names a file or a folder from the repository root. A folder's size is the sum over its source files of the
  config's language (`*.dart` here) below it, without the `skip` globs (matched with `fnmatch` against the path from
  the root); a size is the file's count of newline characters, as `wc -l` counts, so the numbers match the reviews'.
- Report: after the violations and before the harness line, one line per mark past it, largest share first:
  `PAST MARK lib/features/theater/effects: 13,120 lines (mark 13,000)`; then always `size marks: 7 checked, 1 past`.
  Exit code unchanged by a past mark. A mark whose path doesn't exist is a violation (`size mark path not found: …`),
  so a rename or a cut updates its marks in the same change. No `sizeMarks` key: nothing printed (the checker stays
  usable for configs without marks).
- The docstring at the top of the script describes the key; the self-test gains four cases: a folder past its mark is
  printed and is no violation; a file under its mark is not printed; a skipped file is left out of a folder's sum; a
  missing path is a violation.

```mermaid
flowchart LR
  subgraph drawings_["drawings / library"]
    rule["plate_findings.dart (new): paintedOut, findingsOnPlate"]
    catalog["FigureCatalog.lights (changed: plate)"]
    adapter["DriftDrawingLibrary.lights, clouds (changed: use the rule)"]
  end
  subgraph stories_["stories / stage_sets"]
    lookup["LibraryLightLookup.plateLights (changed: per plate)"]
    balance["BalanceScreen (new use case)"]
    button["BalanceSizesButton (changed: calls it)"]
  end
  subgraph theater_["theater"]
    game["TheaterGame (changed: under 1,240 lines)"]
    readouts["stage_readouts.dart (new)"]
    lighting["StageLighting (changed: room decision)"]
    port["StageSettingReader (new lighting port)"]
    images["TheaterImages (changed: implements it)"]
  end
  adapter --> rule
  adapter -. implements .-> catalog
  lookup --> catalog
  button --> balance
  balance --> catalog
  game --> lighting
  readouts --> game
  lighting --> port
  images -. implements .-> port
  rules["architecture-rules.json sizeMarks (new) read by check_boundaries.py (changed)"]
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Where the readouts go | An extension `StageReadouts on TheaterGame` in its own file | Widget tests and an integration test read an editor's game, not the probe, so the getters must stay on the game's type; an extension keeps every call site and takes the lines out. Rejected: building them only in `TheaterProbe` (the review's sketch; the tests would lose them) | review H1, repo |
| 2 | How the lights get the setting words | A new port `StageSettingReader` in `lighting/domain`, implemented by `TheaterImages` like `StageLightReader` and `StageCloudReader` | `lighting` owns what it reads and never imports `stage`; every fake already implements `TheaterImages`, so no fake breaks. Rejected: adding `setting` to `StageLightReader` (mixes two facts in one port) | review H1, ADR-0023 amendment (plan lighting-part) |
| 3 | The game's target | At most 1,240 lines, with the speaker head's write moved too | The four planned moves alone land at about 1,265; the mark is about 1,250, and "Themes & design" plan 9 adds the show's end as its own component, which still needs a few lines of wiring | review H1, measured |
| 4 | Shape of the plate rule | `paintedOut(recipe, cutOuts, …)` beside `findingsOnPlate` in one domain file; `plateLights` and `plateClouds` keep their signatures | The adapter only reads rows; the rule (ADR-0015's recipes) is domain and is tested without a database. Rejected: one function that also takes the analysis and the sky kind (would merge two readings H4's second step merges properly later) | review H4 |
| 5 | `FigureCatalog.lights` | An optional named `plate`, like `clouds` | Compatible for every caller; a whole drawing keeps its automatic plate | review H4 |
| 6 | Where `hugeFigures` lives | A top-level function in `stage_sets/domain/start_size.dart` | It reads the size class into a `StartSize`; two use cases and the sample builder share it. Rejected: a static on one use case called by another (the review's complaint) | review H7 |
| 7 | Mark format and failure | Path → lines under `sizeMarks.marks`, `skip` globs, a warning per mark past it, a violation only for a missing path | A past mark is a prompt for a decision, not a broken build (the owner sets marks); a missing path means a mark silently stopped measuring. Rejected: failing the build past a mark (a plan would raise marks to get green) | review H8 |
| 8 | Which marks | The five prose marks (`theater_game.dart` 1,250, `stage` 9,000, `lighting` 6,000, `writing` 9,000, `story_request.dart` 750), `effects` 13,000, `stage_sets` 10,500 | `effects` is the owner's H3 decision; `stage_sets` (9,485, `stories`' largest part) at the review's figure with the stage set editor's screens as the named next cut. `writing` (8,974) is reported past its mark by the next change that adds to it, which is the point | review H3, H8; owner 2026-12-28 |
| 9 | Where the rule for a past mark is written | `CLAUDE.md`, "Project specifics" → "Boundary check": a plan that leaves a marked path past its mark records it in its execution notes and PR with the named next cut; setting or raising a mark is the owner's decision | Every executing session reads `CLAUDE.md`; the marks slipped three times while the rule lived only on module pages | review H8 |

## Tasks
Each task ends with a commit on the branch (Conventional Commits, scopes `theater`, `drawings`, `stories`, `docs`; the
checker change as `ci: …`; no `Co-Authored-By`, no `Claude-Session` line) and a line in "Execution notes
(nonbinding)". Adjacent tests, `tool/` callers and generated l10n are in scope for every task.

### T1 — H1: `theater_game.dart` under its mark
- Behaviour: "H1: what leaves `theater_game.dart`". No behaviour change.
- Paths: `lib/features/theater/stage/presentation/theater_game.dart`, `stage_readouts.dart` (new),
  `speaker_head_writer.dart` (new), `scene_placement.dart` (new, only if needed), `theater_screen.dart`,
  `theater_probe.dart`; `lib/features/theater/stage/domain/theater_images.dart`;
  `lib/features/theater/lighting/domain/stage_setting_reader.dart` (new), `lighting/lighting.dart`,
  `lighting/lighting_model.dart`, `lighting/presentation/stage_lighting.dart`, `scene_look_layer.dart`; tests under
  `test/features/theater/` and `integration_test/` that read the readouts (imports only).
- Tests: `test/features/theater/lighting/stage_lighting_test.dart` gains the room decision (a `kitchen` setting at
  `evening` plays indoors, `darkRoom` keeps its own rig, a paper scene and a failing read play outdoors, the catalog's
  indoor words apply after `use`); a `SceneLookLayer.use` test that the atlas holds every rainbow ramp afterwards;
  `speaker_head_build_test.dart` and `speaker_cue_test.dart` stay green unchanged.
- Check: `wc -l lib/features/theater/stage/presentation/theater_game.dart` at most 1,240; `flutter test
  test/features/theater` passes; `flutter analyze` clean (no `// ignore` added for `@visibleForTesting`: if the
  analyzer flags the readouts' use of the game's test getters, drop the annotation on those getters and say in their
  doc that the probe and the readouts use them); `python3 scripts/check_boundaries.py` 0 violations.
- Stop if: a move needs a behaviour change, or the file can't reach 1,240 lines without moving a stage feature's logic
  (record the number and what is left; the owner decides).

### T2 — H4's first step: the plate rule in the domain, lights per plate
- Behaviour: "H4: the plate rule in the domain", Outcome 2.
- Paths: `lib/features/drawings/library/domain/plate_findings.dart` (new), `drawing_lights.dart`,
  `drawing_clouds.dart`, `figure_catalog.dart`, `library/library.dart` and `library_model.dart` (only if an export
  moves), `library/data/drift_drawing_library.dart`; `lib/features/stories/stage_sets/data/library_light_lookup.dart`;
  `tool/story_player/lights_bench.dart`; fakes in `test/features/theater/performance/stage_theater_images_test.dart`,
  `test/features/stories/stage_sets/library_light_lookup_test.dart` and any other the analyzer names;
  `integration_test/lights_stage_test.dart`.
- Tests:
  - `test/features/drawings/library/plate_findings_test.dart` (new): `paintedOut` for the automatic plate (every
    cut-out), a chosen plate (its `removed` only, ids not among the cut-outs ignored), the boxes normalized; the moved
    `findingsOnPlate` cases move along if they exist elsewhere.
  - `drawing_clouds_test.dart`'s library group stays green; a mirror group for lights (in `scan_record_test.dart`,
    where the library's `lights` is tested today, or a new `drawing_lights_test.dart`): a cut-out lamp leaves the automatic plate and a chosen plate that
    painted it out, stays on a chosen plate that kept it; a figure that is no plate, or another drawing's plate, reads
    none; without `plate:` the automatic plate as before.
  - `library_light_lookup_test.dart`: `plateLights` asks for the screen's plate (the fake records the `plate` it got).
  - **Device test** `integration_test/lights_stage_test.dart`, new `testWidgets('a light a chosen plate kept painted
    is lit (review H4)')`: the sample pack's street story on its stage set (chosen plate `sample-street-plate-7-8-9-10`,
    which keeps the cut-out sun and street lamp painted), through `_sampleShow` with one scene at `noon` and one at
    `night` asking for the lamp's glow: at noon `probe.suns` holds exactly one sun with origin `plate`; at night
    `probe.practicals.names` holds a `drawn:lamp…` name. A screenshot of each into the job summary.
- Check: `flutter test test/features/drawings test/features/stories/stage_sets test/features/theater` passes
  (`one_sun_test.dart` included); `python3 scripts/check_boundaries.py` 0 violations.
- Existing expectations that encode the old reading (a sample scene without those lights, a count of practicals or
  suns) are updated and each one listed in the execution notes and the PR with its old and new value.
- Stop if: a sample story shows two suns or a sun inside a scene that `one_sun_test.dart` doesn't cover; report it,
  don't patch the pack.

### T3 — H7: `BalanceScreen`
- Behaviour: "H7: `BalanceScreen`". No behaviour change.
- Paths: `lib/features/stories/stage_sets/domain/balance_screen_use_case.dart` (new), `start_size.dart`,
  `stage_set_from_pictures_use_case.dart`, `presentation/balance_button.dart`, `stage_set_editor_screen.dart`,
  `stage_sets.dart` (only if the tool needs an export), `tool/sample_stories/sample_build.dart`;
  `test/features/stories/stage_sets/balance_button_test.dart`, `balance_screen_use_case_test.dart` (new).
- Tests: the use case on a fake catalog (paper screen: the whole stage; a plate: its contained rectangle; a huge figure
  may stand taller; a gone figure stays); `balance_button_test.dart` unchanged in what it asserts, at phone and tablet
  sizes, portrait and landscape where it already loops (add the loop if it has none).
- Check: `flutter test test/features/stories/stage_sets tool/sample_stories` passes; `python3
  scripts/check_boundaries.py` 0 violations (the domain closure stays free of Flutter).

### T4 — H8: size marks as data
- Behaviour: "H8: size marks as data".
- Paths: `architecture-rules.json`, `scripts/check_boundaries.py`.
- Check: `python3 scripts/check_boundaries.py --self-test` passes; `python3 scripts/check_boundaries.py` 0 violations
  and its `size marks:` line; after T1 no `PAST MARK` line for `theater_game.dart`. Record the full report in the
  execution notes.

### T5 — H10 and the sizes: docs
- `docs/modules/theater.md`: "Owns data" gains `theater.stage.detail` (`.version`, `.goodShows`; ADR-0037); the
  `looks` row lists `schema/looks.v2.schema.json` (and v1 as read only); the `lighting` row lists `LitSprite`'s 20
  members as the code has them and the new `StageSettingReader`; the room decision in `StageLighting`, the readouts in
  `stage_readouts.dart`; "Size" re-measured after this plan, the rules stated once with a pointer to `sizeMarks`.
- `docs/architecture/architecture.md`: §5's `theater` row ("owns" with `theater.stage.detail`); §8 or wherever the use
  cases are counted: `BalanceScreen`; §9's ADR list gains ADR-0031 to ADR-0035 (accepted, not yet built) and ADR-0039
  (built); §11: the sizes re-measured after this plan with the reviews' method (the `theater` line with every part,
  `effects` with its mark of about 13,000 and the named cut, the part `weather`, the owner's H3 decision of 2026-12-28;
  `stories/stage_sets` with its mark of about 10,500 and the stage set editor's screens as its next cut), one sentence
  that the marks live in `architecture-rules.json` (`sizeMarks`) and the checker reports them; §12 glossary: rig, key
  light, practical, detail level, pitch black, drawn cloud, figure balancing, size mark.
- `docs/modules/drawings.md`: `FigureCatalog.lights` with `plate:`; the plate rule in `plate_findings.dart`.
- `docs/modules/stories.md`: `BalanceScreen` among the part's use cases, `hugeFigures` in `start_size.dart`,
  `LibraryLightLookup` per plate; the `stage_sets` mark.
- `docs/architecture/adr/0020-resources-share-a-vocabulary.md`: a note for `SkyTags` like the one for `LightTags`.
- `docs/architecture/adr/0015-*.md`: a short note that "which findings a plate still shows" is one domain function
  (`plate_findings.dart`) that the lights and the clouds both read, per plate.
- `CLAUDE.md`, "Project specifics" → "Boundary check": the checker also reports size marks (`sizeMarks`), with
  Decision 9's rule.
- `TASKS.md`: this plan's line ticked; the follow-up "the drawn lights read only a drawing's automatic plate" ticked
  with this plan; follow-ups found go under M5. `docs/log.md`, `docs/plans/index.md` (this plan's line updated to done).
- Then `document-with-okf` as an impact check on the branch's diff; apply what it finds.
- Check: the OKF validator (conformant, no new warning); `python3 scripts/check_boundaries.py` (0 violations, the
  diagrams match).

### T6 — Gates, flows and delivery
- Project gates, from the repository root: `flutter pub get`, `dart format --output=none --set-exit-if-changed lib
  test integration_test test_driver`, `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py` and
  `--self-test`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the OKF validator.
- Flows touched: the lights on stage (`integration_test/lights_stage_test.dart`, the new test included), the sample
  stories (`sample_stories_test.dart`), the stage set editor (`stage_sets_from_image_test.dart`,
  `stage_set_drafts_test.dart`; "Balance sizes" itself has widget tests only, `balance_button_test.dart`). Run them on the Android phone and tablet emulators if one is available
  (`--flavor play`, cold boot, animations off, as CLAUDE.md describes); CI's `platform` runs them on Android phone and
  tablet in any case. No native change, so no local iOS run; the nightly run covers iOS.
- Delivery (CLAUDE.md "Batch pipeline", single plan): push `feat/review-fixes-lights-stage`, PR from `pr-summary` with
  head-commit links, `/code-review` at medium effort with confirmed findings fixed (unfixed ones listed), CI green
  (`checks`, `platform`), merge with a merge commit, delete the branch, pull `main`, `Done` line.

## Verification
| Acceptance | Check |
| --- | --- |
| H1 under 1,240 lines, no behaviour change (Outcome 1) | T1's `wc -l`, the theater tests, the checker without a `PAST MARK` line for the file |
| H4 one rule, lights per plate (2) | T2's unit tests; the device test on Android phone and tablet; `one_sun_test.dart` |
| H7 use case (3) | T3's tests; the checker's domain closure |
| H8 marks as data (4) | T4's self-test cases and report |
| H10 docs (5) | T5's validator and checker; the PR lists each H10 item with its file |

Pending manual acceptance, listed in the PR: the owner's look at the street sample story on a phone and a tablet (the
drawn sun as the key at day, the street lamp lit at night). By the owner's decision of 2026-12-28 this check waits for
the new demo and developer test stories (story-quality plan 11's first task) and points to one of them, unless the
street sample still shows it best.

## Authority
Edits to the paths named in the tasks, adjacent tests, `tool/` callers, the docs named in T5; the listed local
commands, emulator runs and their ordinary build outputs. No AI call (0 USD), no new dependency, no account, secret or
repository setting, no persisted format change. Keep 10 GB of disk free (delete `.dart_tool/hooks_runner` only if a
native build fails as CLAUDE.md describes). VCS: branch, commits, push, PR, merge as in T6. Stop and wait for the owner
only for what CLAUDE.md lists and T1's and T2's stop conditions. Blocking questions: none.

## Notes for the owner (none blocks; each has the default this plan builds)
1. **The sample stories gain lights** (Outcome 2): where a stage set's plate keeps a cut-out light painted (the street's
   sun, lamp and windows; lights in the kitchen, robots, boats, elephant and tanks pictures), it is lit now; the
   street's drawn sun becomes the key, so its shadows fall from where the sun is drawn.
2. **A past mark warns, it doesn't fail** (Decision 7). `stories/writing` is 26 lines under its mark today, so the
   next writer change will show a `PAST MARK` line until the named cut (the part `translation`) is taken.

## Review
Revision 1 — self-review (2026-12-28) against the stranger test, with an `isaqb-software-architect` check in planning
mode over the four structural changes:
- **The plate rule into `drawings/library/domain`:** the right owner (plates and scan records are `drawings`', ADR-0004,
  ADR-0015); the adapter keeps only reads; `FigureCatalog.lights` changes compatibly (an optional named parameter); no
  new consumer, no new arrow. A short note in ADR-0015 records it; no new ADR.
- **`StageSettingReader`:** a port owned by the consumer (`lighting`) and implemented by `stage`'s `TheaterImages`, the
  same direction as `StageLightReader` and `StageCloudReader`; `lighting` still imports nothing of `stage`.
- **`BalanceScreen`:** follows the use-case rule (ADR-0002 amendment); its domain imports `drawings`' barrel by `show`
  as `StageSetFromPictures` already does.
- **`sizeMarks`:** an additive key of a project-owned checker; a config without it behaves as before; a missing path is
  a violation so marks can't rot silently. A project convention, recorded in §11, the module pages and `CLAUDE.md`, not
  an ADR. The check asked for the measuring rule to match the reviews' (`wc -l`, generated files left out), now binding.
No new module, part, module arrow or data owner. Scope approved by the owner 2026-12-28 ("okay", H2 asked about
separately); revision 1 awaits the owner's approval of its decisions.

## Execution notes (nonbinding)
- Start 2026-12-28: worktree `../kritzel-theater-next`, branch `feat/review-fixes-lights-stage` from `origin/main` at `adc1281b` (only docs since the baseline `1e4068fa`); no uncommitted changes before the first edit. ADR-0037 now accepts 30 fps (owner, 2026-12-28); nothing of it in scope here.
- T1 done: `theater_game.dart` 1,381 → 1,235 lines without `scene_placement.dart`. New `stage_readouts.dart` (extension `StageReadouts`: `lookState`, `cloudState`, `cloudWeather`, `weatherState`), `speaker_head_writer.dart` (`SpeakerHeadWriter`, closed in `onRemove`), port `lighting/domain/stage_setting_reader.dart`; the room decision in `StageLighting` (`load(…, settings:)`, `use` keeps the room words, `begin(scene)`), the rainbow warm-up in `SceneLookLayer.use`. The game's `grade`, `lighting` and `looks` lost `@visibleForTesting` (the readouts use them; the doc says so). Decision: `WeatherAtlas.rampCount` (a one-line getter in `effects`) added for the planned warm-up test, the only way to see what `warm` built. `flutter test test/features/theater` 946 passed; analyze clean; boundaries 0 violations.
- T4 done (ahead of T3, which waited for a running device build): `sizeMarks` in `architecture-rules.json` (the seven marks of Decision 8), `check_size_marks` in `scripts/check_boundaries.py` with the docstring and the four self-test cases (folder past its mark printed, no violation, exit 0; file under its mark not printed; a skipped `*.g.dart` left out of the sum; a missing path a violation). `--self-test` passed. Report: `size marks: 7 checked, 0 past` (sizes: `theater_game.dart` 1,235/1,250, `theater/stage` 7,785/9,000, `theater/lighting` 4,975/6,000, `theater/effects` 12,345/13,000, `stories/writing` 8,974/9,000, `story_request.dart` 585/750, `stories/stage_sets` 9,488/10,500), 0 violations.
- T2 done: `drawings/library/domain/plate_findings.dart` (new: `paintedOut`, and `findingsOnPlate`, `heldShare`, `_share` moved unchanged from `drawing_lights.dart`); `FigureCatalog.lights(id, {plate})`; `DriftDrawingLibrary._plateRead` is the adapter's one helper for `lights` and `clouds` (rows only, the rule in the domain); `LibraryLightLookup.plateLights` asks for the screen's plate. `lights_bench.dart` needed no change (it implements `TheaterImages`, not `FigureCatalog`). Tests: `plate_findings_test.dart`, `drawing_lights_test.dart` (the clouds' library group mirrored for lights), the lookup's and `StageTheaterImages`' fakes record the plate they got; new device test "a light a chosen plate kept painted is lit (review H4)" in `lights_stage_test.dart`. Unit run `flutter test test/features/drawings test/features/stories/stage_sets test/features/theater`: 2,515 passed (`one_sun_test.dart` included). First local device run (my own phone emulator `kt_rfls_phone`, API 34): the new test passed (noon: one sun, origin `plate`; night: `drawn:lamp#0`); one old-reading expectation failed and is updated: `lights_stage_test.dart`, "the sample stories' new light: the morning shower ends with a rainbow": the boats' key arc in the rainy morning was expected `< 60` (the time's own place on the left), is now 114.9 (the sun drawn at the top right, which the boats' chosen plate keeps painted, gives the key's place); the test now expects `> 90` and one sun with origin `plate`. The street night screenshot of that first run caught the drawn sun's glow while it faded out (1.2 s); the test now shoots the night 3 s after the lamp is lit and asserts that the sun no longer glows. Not a two-suns case: `one_sun_test.dart` covers every sample scene and passes.
- T3 done: `stories/stage_sets/domain/balance_screen_use_case.dart` (`BalanceScreen`, today's `balanceScreen` body unchanged), `hugeFigures` top-level in `start_size.dart` (the static on `StageSetFromPictures` removed; that use case, the use case and `tool/sample_stories/sample_build.dart` call it); `BalanceSizesButton` takes `balance:`, the editor passes `BalanceScreen(_library)`. `balance_button_test.dart` unchanged in what it asserts (it already loops phone and tablet, portrait and landscape); new `balance_screen_use_case_test.dart` (paper: the whole stage; plate: its contained rectangle; a huge figure stands taller; a gone one stays). `flutter test test/features/stories/stage_sets tool/sample_stories` 292 passed; analyze clean; boundaries 0 violations.
- T5 done: docs pass. `theater.md` (owns `theater.stage.detail`, `looks.v2` schema, `stage_readouts.dart`, `SpeakerHeadWriter`, `StageSettingReader`, `LitSprite`'s 20 members, the room decision in `StageLighting`, sizes and the rules once with `sizeMarks`); `architecture.md` §4 (`BalanceScreen`), §5 (`theater` owns the detail level), §9 (ADR-0031–0035 accepted, not built; ADR-0039 built), §11 (sizes re-measured 2026-12-28, `effects` mark 13,000 with the cut `weather`, `stage_sets` mark 10,500 with the editor's screens as next cut, the marks as data), §12 (rig, key light, practical, detail level, pitch black, drawn cloud, figure balancing, size mark); `drawings.md` (`lights(plate:)`, `plate_findings.dart`); `stories.md` (`BalanceScreen`, `hugeFigures`, `LibraryLightLookup` per plate, the marks); ADR-0015 note (plate rule), ADR-0020 note (`SkyTags`); CLAUDE.md's boundary check (size marks and the rule); `TASKS.md` (this plan and the drawn-clouds follow-up ticked, with the owner's device check), `docs/log.md`, `docs/plans/index.md`. `document-with-okf` impact check: no further stale statements found (searched for the moved names). OKF validator conformant (5 old warnings); boundary check 0 violations, 7 marks, 0 past.
- Code review (`/code-review` medium on the branch): two findings, both the chosen-plate snapshot (the rule reads a chosen plate's cut-outs as they are now: one deleted or put back since no longer counts as painted out, a re-cut one counts with its new box; the clouds have read it so since plan drawn-clouds). Not fixed in code: a real fix stores the boxes with the plate's recipe (a persisted format change, the stop list) or waits for ADR-0034's repaint of such plates (batch "Themes & design" plan 7), which closes the first case. Recorded as a known limit in `plate_findings.dart`, ADR-0015's note and `drawings.md`, follow-up in `TASKS.md`, listed in the PR.
- T6 local gates: `dart format --set-exit-if-changed` 0 changed; `flutter analyze` no issues; `flutter test` 5,278 passed, 35 skipped; `check_boundaries.py` 0 violations, 7 marks, 0 past, `--self-test` passed; `check_spdx.py` 0 without header; `check_licenses.sh` allowlisted only; OKF validator conformant (5 old warnings). Device runs on my own emulators (deleted afterwards), `flutter drive --flavor play`: phone (`kt_rfls_phone`, API 34) `lights_stage_test` 9, `sample_stories_test` 2, `shadows_test` 2, `effects_round_2_test` 2, `stage_sets_from_image_test` 3, `stage_set_drafts_test` 4, all passed; tablet (`kt_rfls_tablet`, 2560 × 1600) `lights_stage_test` 9, `sample_stories_test` 2, `stage_set_drafts_test` 4, all passed. Screenshots looked at: street at noon (one drawn sun, glowing, the key at arc 112.8), street at night (the lamp lit, the drawn sun without glow), boats with the rainbow (one sun at the top right, a faint bow, the lighthouse lit). `origin/main` merged in (#250, docs only; `docs/log.md` conflict resolved by keeping both lines).
- Intent: push `feat/review-fixes-lights-stage` and open its PR (not merged by this session).
- Pushed `feat/review-fixes-lights-stage` at `e581bd27`; PR #251 (https://github.com/AlSherif/kritzel-theater/pull/251); CI runs: CI 52325420242, Platform 52325420248, CLA 52325420110. Not merged by this session (the coordinator watches CI and merges).
- Done: merged as PR #251 (merge commit ac53533b, 2026-12-28; one Android phone shard failed once on an emulator stall and passed on its rerun, follow-up in `TASKS.md`). Not to be resumed.
