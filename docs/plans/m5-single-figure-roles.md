---
type: Plan
title: "M5 · Single plan · Figure roles follow the story"
description: "Three roles replace fixed / movable / actor: scenery (painted into the background), scene figure (its own piece that stays in its scene) and main actor (the cast). Every figure may speak and make noise unless the family tags it \"can't speak\" or \"can't make any noise\"; the switch \"Speaks / makes sounds\" and the scan's makesSounds question go. A story raises a scenery figure by casting it, and the player then paints that scene's background without it, so nothing shows twice; the review's question \"take it out of the background?\" goes. Stage set format 2, the drawings database 14 and the scan record 4 with migrations; no story format change. The writer's sheets, a check for a noise written as a line, and a live check on set M of how often things talk and whether they take the characters' place, up to 0.60 USD."
tags: [plan, stories, drawings, theater, roles, stage-sets, writer, tags, migration, flat-images, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T18:00:00Z }
contract_version: 3
plan_id: figure-roles
milestone: M5
batch: single
revision: 1
approval: "not yet approved; written on the owner's word of 2026-12-29 (\"feel free to already write the additional plans for which all necessary conditions have already been met\")"
mode: detailed
baseline: a5425480
---
# M5 · Single plan · Figure roles follow the story

Ticket: none. `TASKS.md`, M5, under the batch "Story quality", line "Figure roles follow the story". Branch
`feat/figure-roles`.

Mode **detailed**: three persisted formats, a public type two modules share, the writer's request, the play-time
resolution of a story's screens.

**When:** after story plan 9 ([playbill](m5-story-quality-9-playbill.md)), before story plan 10
([story-keeps-its-making](m5-story-quality-10-story-keeps-its-making.md)). It does not wait for story format v7 and
is independent of plan [own-lines-speakers](m5-single-own-lines-speakers.md) (either order; Decision 13).

**Who runs it:** Opus executes it; the tasks marked **(Fable)** go to a Fable subagent: T1 (the look of the role
tiles and tag chips), T7 (the writer's sheets and checks) and T8 (the live check and reading its stories).

## Inputs

- The owner, 2026-12-29 (FIRST_DRAFT.md, "The story tests' inputs, languages, and who says an own line"; ADR-0015,
  amendment "every figure may be given lines"), verbatim where quoted:
  - three roles: scenery (painted into the background), scene figure (its own piece, stays in its scene, may move a
    little, speak and make noise), main actor (the cast);
  - "by default all is possible so that the writer can build the best possible story": opt-out tags "can't speak"
    and "can't make any noise" replace the switch "Speaks / makes sounds" and the scan's `makesSounds` question;
  - old data: fixed → scenery, movable → scene figure, actor → main actor; no tags are added;
  - "if the writer thinks the house on the hill should speak, he can make it a scene figure. so that roles can
    follow the story if sensible";
  - "if it's a figure then it is already cut out. if it stays marked 'fixed' it may be painted in the background by
    the player, but only then do we know right? during story writing, if the writer gets the figure info he can
    still make it a scene figure";
  - the standing rule: never narrow the meaning of a family's setting; writer defaults are permissive.
- Fix things-may-speak (PR #268), what it left: a painted figure the story casts shows twice until the review's
  question is answered; the question makes it an `actor`; "keep it in the background" reaches the writer only as
  words; one of six stories wrote a noise as a line ("Lamp: BZZZZT."); the aquarium lamp's `makesSounds` differs
  between the English and the German scan answer.

## Outcome and scope

- **Outcome:**
  - a figure's default role (figure sheet, scan review) and a placed figure's role (stage set editor) are
    **scenery**, **scene figure** or **main actor**; the switch "Speaks / makes sounds" is gone from all three
    places; two chips "Can't speak" and "Can't make any noise" sit with the tags, off by default;
  - the scan no longer asks whether a figure makes sounds;
  - the writer reads every figure with its role and, only where the family set one, its opt-out; it may give any
    figure lines, a noise or a place in a scene. A scenery figure the story casts **is raised for that story**:
    nothing in the stage set changes;
  - when a story plays, each scene's background is painted without the scenery figures that scene has on stage; the
    same screen in another scene, or in another story, still shows them painted. Nothing shows twice, and the review
    asks no question about it;
  - a figure tagged "can't speak" says no line in a written story: the play check names it, the play is asked again
    once, and a line that is still its own is said by the narrator;
  - a thing's or the scenery's noise written as a spoken line is named by the play check and asked again once;
  - old stage sets, figures, scan records and both sample packs load with the mapped roles.
- **Acceptance:**
  - migration tests: every stored stage set format 1 fixture reads as format 2 with the roles of Decision 3 and
    without `makesSounds`; the drawings database 13 → 14 (drift schema test with data); scan records 1 to 3 read
    with the mapped role and without the flag; both sample packs load; a format 2 stage set round-trips;
  - unit tests: `PlacedFigure.isLive`, the recipe with raised figures and its key, the raised slot's store, hit and
    eviction, `resolveScreens` per scene (two scenes on one screen with different raised figures get two images;
    one without a raised figure gets the stored screen image), the ability tags, the commission's sheet lines, the
    play checks (can't speak; a noise as a line) with the cases of T7;
  - widget tests at phone and tablet sizes, portrait and landscape, German and English: the three role tiles and the
    two chips in the stage set editor's figure panel, the figure sheet and the scan review's figure fields; no
    switch; no overflow with the longest German labels;
  - `integration_test/make_story_test.dart` extended (fake author): a story that casts a painted scenery figure
    plays it once (the background image of that scene is the raised one), and the review shows no background
    question; `integration_test/stage_sets_from_image_test.dart` adjusted to the new tiles; both on Android phone
    and tablet in CI;
  - the live check's numbers are on `docs/evaluations/story-quality.md` with the owner's decision rule of T8;
  - all gates of CLAUDE.md "Build & test".
- **Non-goals:**
  - a story format change: a raise is what the script already says (it casts the figure); nothing new is stored in
    a story (Decision 2);
  - rewording the scan's role question (`actor` / `movable` / `fixed` on the wire): it was evaluated with these
    words; they are mapped on reading (Decision 6);
  - a way for the family to forbid a raise ("always painted"): Question 3;
  - sounds a figure plays by itself (the audio spike's matter); "can't make any noise" is what the writer and the
    stage set's show are told today;
  - the new look of the screens touched: the plans of "Themes & design" convert them (see "Overlaps").

## Repository and architecture

Checked with `isaqb-software-architect` in planning mode; its findings are in "Architecture check".

```mermaid
flowchart LR
  T["ability tags cannot:speak, cannot:noise (new, resources)"] --> F["Figure.defaultRole: scenery, sceneFigure, mainActor (changed, drawings)"]
  T --> P["PlacedFigure.role, no makesSounds (changed, stories/stage_sets)"]
  F -->|"copied once at placement"| P
  P --> C["cast sheet and stager sheet (changed, writing, playwright)"]
  C --> S["script casts a scenery figure: the raise (unchanged format)"]
  S --> R["resolveScreens per scene with sceneFigures (changed, library; new, script)"]
  R --> FL["StageSetFlats.flatOf with raised, slot raised-hash (changed, stage_sets)"]
  FL --> TH["theater plays the image and the figure as a layer (unchanged)"]
  P --> SH["stage set show: who says hello, who goes along (changed, theater)"]
```

### The roles (domain)

- `stories/stage_sets/domain/stage_set.dart`: `enum StageRole { scenery, sceneFigure, mainActor }`;
  `PlacedFigure.makesSounds` is removed; `isLive => role != StageRole.scenery`; `withRole` changes only the role
  (scale clamped to the role's range as today). `sameScreen` drops the field.
- `drawings/library/domain/figure.dart`: `enum DefaultRole { scenery, sceneFigure, mainActor }`;
  `Figure.makesSounds`, `FigureDraft.makesSounds`, `defaultMakesSounds` and `FigureField.makesSounds` are removed.
  The two enums stay two types (ADR-0015: the default is copied once at placement; `stories/domain` stays free of
  the `drawings` barrel).
- **Ability tags, `resources/domain/ability_tags.dart` (new, pure Dart):** the ids `cannot:speak` and
  `cannot:noise`, `bool canSpeak(Iterable<String> tags)`, `bool canMakeNoise(Iterable<String> tags)`,
  `List<String> withoutAbilityTags(Iterable<String> tags)`. They are ordinary entries of `Figure.tags` and
  `PlacedFigure.tags` (no new column, no new key), matched case-insensitively. A figure's ability tags are copied to
  the placed figure at placement, with the default role (`PlacedFigure.placed` gets `tags`). On a stage set the
  placed figure's tags count; for a story from figures alone, the figure's.
- `resources/presentation`: the tag editor shows the two ids as two toggle chips with localized labels ("Can't
  speak" / "Kann nicht sprechen", "Can't make any noise" / "Macht keine Geräusche") ahead of the family's own tags,
  and never lists them as free tags or suggestions. One widget, used by the figure sheet, the scan review and the
  stage set editor.

### Stored formats

| Format | From → to | Change | Migration |
| --- | --- | --- | --- |
| stage set `screens_json` (`stage_sets/data/stage_set_codec.dart`, `screensFormatVersion`) | 1 → 2 | `role` is `scenery` / `sceneFigure` / `mainActor`; the key `makesSounds` is gone | `decodeScreens` reads 1 through a pure step `screensV1ToV2` (Decision 3) and 2 directly; rows are rewritten on their next save (read-time migration, as the story formats do); the sample stage set pack's `screensVersion` follows |
| `drawings.sqlite` | 13 → 14 | `figures.default_role` values renamed; the column `makes_sounds` dropped; `makesSounds` taken out of `family_fields` | drift step `from13To14` (Decision 4) with the generated schema snapshot and its test |
| scan record (`analysisRecordVersion`, `drawings/library/data/analysis_codec.dart`) | 3 → 4 | a finding has no `makesSounds`; the applied-values record has no `makesSounds` field; roles in the new words | records 1 to 3 are read with the flag ignored and the role mapped (fixed → scenery, movable → sceneFigure, actor → mainActor, unknown stays unknown) |
| scan request (`scanFormatVersion`, `ai_scan/data/ai/scan_request.dart`) | 3 → 4 | the `makesSounds` question and schema property are removed; the role question's wire words stay | none (a request format); `scan_response.dart` maps the wire words |
| sample drawing pack (`sample_drawing_codec.dart`) | its version + 1 | `defaultRole` in the new words, no `makesSounds` | the reader accepts the old version with the same mapping; the committed pack is rewritten |
| `stories.sqlite` | 4 → 5 | `stage_set_flats.used_at` (integer, the time a flat image was last handed out) | drift step, existing rows get the migration's time |
| story format | none | | |
| LLM format (stager) | none (4) | the sheet's role words change, the structure does not | |

`BackdropHandover` (legacy backdrops) maps to the new roles directly: actor → mainActor, prop → sceneFigure,
scenery → scenery; `speaks` is no longer read.

### The raise and the background painted without it

- **`stories/script/domain` (new pure function, `scene_figures.dart`):**
  `Set<FigureRef> sceneFigures(StoryScript script, Scene scene)`: the figures of the roles on stage at the start,
  of every `EnterStep` and every `TransformStep` target in the scene's timeline and travel. It is the loop
  `figuresTakenFromBackground` has today (`writing/domain/story_request_text.dart`), moved to the bottom part so
  `library` can use it.
- **`stories/library/domain/screen_resolution.dart`:** `ScreenResolver.resolve(ScreenRef screen,
  {Set<FigureRef> onStage = const {}})`. `resolveScreens` resolves **per scene**: a scene's backdrop with
  `sceneFigures(script, scene)`; a travel tile as today. Results are remembered per (screen id, the sorted refs
  that are scenery on that screen), so two scenes with the same raise share one image.
- **`stories/library/data/stage_set_screen_resolver.dart`:** passes `raised = the screen's placed figures with the
  role scenery whose figure is in onStage` to `StageSetFlats.flatOf(set, screen, raised: …)`.
- **`stories/stage_sets/domain/stage_set_flats.dart`:** `screenRecipe(screen, {lights, clouds, raised})` leaves the
  raised placed figures out. `flatOf(set, screen, {Set<PlacedFigureId> raised = const {}})`: with none, the slot
  `screen` as today; otherwise the slot `FlatSlot.raised(key)`, `key` being the first 12 hex digits of the SHA-256
  of the sorted placed figure ids. The recipe JSON stays the key inside a slot, so an edited screen repaints its
  raised images too.
- **`stage_set_library.dart` / `drift_stage_set_library.dart`:** `FlatSlot.raised`, `FlatSlot.parse` accepts
  `raised-<12 hex>`; `flatId` sets `used_at` on a hit; `storeFlat` of a raised slot then deletes that screen's
  raised flat images beyond `StageSetLimits.maxRaisedFlats = 12`, least recently used first (a story has at most 6
  scenes, so none of a running resolution is ever among them). `flatOwner` returns the raised slot; `flatOwner`'s
  callers (`stage_set_catalog.dart`: the picture area and the light and cloud layers) treat it as the screen's.
- **Where the raised figure stands:** the stager's sheet already gives each placed figure's x, y and size; the
  sheet says a scenery figure "is painted at this spot: if you put it on stage, start it exactly there" (T7). The
  mapping does not move it (no silent correction of the writer); T8 counts how often it starts elsewhere.
- **Cost:** a raised image is painted once per (screen, raised set) by `FlatImages.render` (OpenCV, off the UI
  thread, a 2048 × 1152 JPEG) when the story is made playable, that is when the maker's review or the player opens
  it, never while a show runs; afterwards it is a stored file. At play time a raised figure is one more live layer
  within the script's cast limit. ADR-0037's detail levels are untouched (they govern raster work during a show).
  T5 measures the first paint on the Android emulator; the owner's low-end tablet is a device check.

### What goes

- `figuresTakenFromBackground`, `BackgroundFigure`, `backgroundFigureName` (`writing/domain`),
  `takenOutOfBackground`, `keepInBackgroundRequest` (`story_session.dart`), the maker's `answerBackground`,
  `_toAsk`, `_keepInBackground` and the review's question widget
  (`stage_sets/presentation/background_figures.dart` and its strings), with their tests and exports
  (`writing/writing.dart`). A family that wants the house to stay painted says so in a change round, like any
  other change.
- `CommissionFigure.makesSounds`, `FigureFacts.makesSounds`, the sheet text "makes a noise".

### The stage set's own show (`theater/performance/domain/stage_set_show.dart`, `stories/stage_sets/domain/stage_set_show.dart`)

- Roles of the show: the live placed figures (scene figures and main actors); order main actors first.
- `ShowFigure.speaks = canSpeak(tags)` (hello on its first appearance, else a wiggle);
  `ShowFigure.moves = role == StageRole.mainActor` (goes along to the next screen and exits at the end); a scene
  figure stays on its screen. So a ball that was `movable` no longer travels along with the actors: it is a scene
  figure now (the owner's definition).

### Other readers of the role (mechanical)

`stories/stage_sets/domain/stage_set_from_pictures_use_case.dart` and
`stories/one_tap/domain/one_tap_story_use_case.dart` ("figures that aren't fixed are taken out": now "aren't
scenery"), `stage_set_analysis.dart`, `balance_figures.dart`, `screen_lights.dart`, `data/ai/stage_set_request.dart`
(the role words it sends and reads: new words, its response reader accepts both), `backdrop_import.dart`,
`writing/data/story_material.dart`, `drawings/library/domain/apply_rules.dart`, `drawing_analysis.dart`,
`stored_analysis.dart`, `review/domain/review.dart`, `cut_assist.dart`, `ai_scan/domain/find_parts_use_case.dart`,
`ai_scan/data/ai/figure_assessment_request.dart`, `library/presentation/role_tiles.dart`,
`ai_scan/presentation/figure_fields.dart`, `ai_results_pager.dart`, `ai_scan_widgets.dart`,
`library_tabs/presentation/figure_sheet.dart`, `figures_tab.dart`, `find_parts_screen.dart`,
`theater/performance/presentation/show_choice.dart`, `try_on_stage_screen.dart`, the barrels `drawings.dart`,
`stories.dart`, `stage_sets.dart`, `library.dart`, `library_model.dart`.

No module or part dependency changes: `resources` is already used by `drawings` and `stories`; `library` already
uses `script` and `stage_sets`; `theater` reads `StageRole` through the `stories` barrel as today.

### Overlaps with "Themes & design" (plans 6 to 15 are running, none is done at this baseline)

| Their plan | Shared files | Rule |
| --- | --- | --- |
| 10 design-home-library | `figure_sheet.dart`, `figure_fields.dart`, `role_tiles.dart`, the tag editor, `lib/core/widgets` | whichever merges second rebases: this plan changes which tiles and chips exist, theirs how they look |
| 11 design-scan | the review's figure panel, `ai_results_pager.dart`, `ai_scan_widgets.dart` | the same |
| 12 design-stories-editor | `stage_set_editor_screen.dart`, `editor/figure_panel.dart`, the maker's review (the background question it would restyle is removed here) | the same; if 12 has merged, T6 uses its components; if not, T6 keeps today's `ChoiceTile` and switch-free column and plan 12 converts them |
| 8 one-tap-from-anywhere, 9 made-together | `one_tap_story_use_case.dart`, story format v7 | this plan touches one predicate there and no story format |

The executing session records in its notes which of these had merged and what it adapted. T1's design sheet goes to
the session running plans 10 to 12 as an input.

## Decisions

| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Format bump | **Its own bumps of the formats that hold a role** (stage set 2, drawings database 14, scan record 4, the sample packs); **no story format bump**, neither v7 nor v8 | A story stores no role and no "makes sounds" (checked: `story.v1`–`v6` schemas, the brief, the script). Riding on v8 would tie this plan to plans that have nothing to migrate for it | repo |
| 2 | What a raise is | The script casts the figure and puts it on stage in a scene on its screen; nothing else is stored, the stage set keeps the family's role | The owner: "only then do we know": the player decides per scene. A stored "raised" list in the story would be a second source of truth beside the script | owner, repo |
| 3 | Old placed figures | fixed → scenery, movable → sceneFigure, actor → mainActor; no tag is added; **a `fixed` figure whose switch was on → sceneFigure** | Such a figure has been its own live piece that stays put and says hello: that is a scene figure. Mapping it to scenery would paint it in and take its hello away, narrowing what the family set. Question 1 | owner; the last clause recommended |
| 4 | Old default roles (`drawings`) | The same three; `fixed` with `makes_sounds` on **and** `makesSounds` in `family_fields` (the family set it) → sceneFigure; otherwise by role alone | The default only matters for future placements; the scan set most flags, the family's own choice is kept | recommended |
| 5 | Opt-outs are tags | Two reserved ids in the existing tag lists, shown as chips; defined once in `resources` | The owner: "make them tags"; no column, no format key, they travel with the tags everywhere (search, filters, the sheets). A boolean pair would be the switch again | owner |
| 6 | The scan's role words | The wire keeps `actor` / `movable` / `fixed`; only `makesSounds` leaves the request (scan format 4) | The role question was evaluated with these words; a rewording is a scan evaluation of its own. The lamp quirk disappears with the question | repo |
| 7 | "Can't speak" is kept, softly first | Sheet line, play check with the pipeline's one repair, then the narrator says a line that is still the figure's (`LineNeeds`, as for a speaker without a role) | It is the family's explicit setting, the only limit left. A hard failure would lose the story | recommended |
| 8 | An own line beats "can't speak" | A line the family gave that figure is said by it | The more specific, later choice of the same family | recommended |
| 9 | "Can't make any noise" | The sheet says "makes no noise"; the stage set's show plays no sound for it; no check on a written story | A noise in a story is stage business in words; there is nothing reliable to check | recommended |
| 10 | The review's question | Removed, with "keep it in the background" | Its only reason was the double picture; the answer "yes" changed the family's stage set for one story's sake | owner's correction, recommended |
| 11 | The writer may raise any role | Scenery → scene figure by casting it; a scene figure may leave its screen if the story does that. No check turns either down; T8 counts both | "by default all is possible"; a rule would be a limit the family did not set | owner |
| 12 | Raised images are stored | Their own slots, at most 12 per screen, least recently used out | One slot would make two scenes of one story delete each other's image; painting at every opening costs seconds on a slow tablet | repo, architecture check |
| 13 | Order with own-lines-speakers | Independent. If it merged first, its picker lists every figure (painted ones too) and marks none; Decision 8 holds | Both touch `play_checks.dart` and `play_commission.dart`: the second rebases | repo |
| 14 | A noise as a line | Checked for speakers that are not characters only | A dog's "Woof!" is a line; a lamp's "BZZZZT." is stage business (the card: "its noise is never a line") | fix things-may-speak |
| 15 | ADR | A new ADR (the next free number, 0040 unless taken): "Three figure roles; a story raises one by casting it; abilities are opt-out tags", superseding ADR-0015's items 4 and 5 and its "makes sounds" amendments; ADR-0015 gets a closing amendment that points to it | The decision outlives this plan | architecture check |

## Tasks

Each task ends with its checks green, a line in `## Execution notes (nonbinding)` and a commit on the branch.

### T1 — The tiles and chips (Fable)
- A small design sheet (phone and tablet, light, in the look of `docs/design-system.md`): three role tiles with an
  icon and a one-line help each ("Painted into the background" / "Its own piece, stays in this scene" / "Plays in
  the story"; German beside it), the two chips, in the stage set editor's panel, the figure sheet and the scan
  review. A local page with made-up drawings only; not committed.
- Check: the coordinator shows it to the owner with the plan's PR; his changes are recorded here.
- Stop if: the owner wants other names for the roles.

### T2 — Roles and ability tags in the domain
- Behavior: "The roles (domain)" above, with every reader of "Other readers of the role" compiled against it;
  the stage set's show as described.
- Paths: the files named in those sections, their tests, `test/` helpers that build figures.
- Check: `flutter analyze`; `flutter test test/features/stories/stage_sets test/features/drawings
  test/features/resources test/features/theater/performance` → green.

### T3 — Stage set format 2 and the sample stage set pack
- Behavior: the table's first row; `screensV1ToV2` is a pure function over decoded JSON; `decodeScreens` rejects a
  version above 2 as today.
- Paths: `stories/stage_sets/data/stage_set_codec.dart`, `sample_stage_set_codec.dart`,
  `pack_sample_stage_sets.dart`, `drift_stage_set_library.dart`, the committed pack under `assets/`, fixtures under
  `test/fixtures/stories/` (a format 1 set with each old role with the switch on and off), tests.
- Depends on: T2.
- Check: `flutter test test/features/stories/stage_sets` → green, the migration cases included.

### T4 — Drawings database 14, scan record 4, scan format 4, the sample drawing pack
- Behavior: the table's rows two to five and Decision 4; `dart run drift_dev make-migrations` (the schema
  snapshot for 14 and the step, as `docs/modules/drawings.md` describes) and `dart run build_runner build`.
- Paths: `drawings/library/data/` (database, steps, generated files, `row_codec.dart`, `analysis_codec.dart`,
  `sample_drawing_codec.dart`, `backdrop_handover_access.dart`, `library_access.dart`,
  `drift_drawing_library.dart`), `drawings/ai_scan/data/ai/`, the committed sample pack, `test/fixtures/ai_scan`
  and `test/fixtures/drawings` (old records stay as migration inputs), the drift schema snapshots, tests.
- Depends on: T2.
- Check: `flutter test test/features/drawings` → green; `dart run build_runner build` leaves no diff.
- Stop if: a stored scan record can only be read by rewriting it in place (then ask: the hard rule wants a
  migration, never a lossy rewrite).

### T5 — The background painted without raised figures
- Behavior: "The raise and the background painted without it"; `stories.sqlite` 5.
- Paths: `stories/script/domain/scene_figures.dart` (new) and `script.dart`,
  `stories/library/domain/screen_resolution.dart`, `stories/library/data/stage_set_screen_resolver.dart`,
  `stories/stage_sets/domain/stage_set_flats.dart`, `stage_set_library.dart`, `stage_set_catalog.dart`,
  `stories/stage_sets/data/drift_stage_set_library.dart`, `stories_database.dart` with its steps, generated files
  and schema snapshot; in-memory fakes of `StageSetLibrary` in `test/`; tests.
- Depends on: T2.
- Check: `flutter test test/features/stories` → green; the new cases of "Acceptance"; a test that paints a
  six-figure plate screen with one raised figure through the real `FlatImages` and prints the milliseconds (host
  time, recorded in the notes; the emulator's time comes from T9).

### T6 — The screens
- Behavior: role tiles and chips per T1 in `editor/figure_panel.dart`, `figure_fields.dart` / `role_tiles.dart`
  (figure sheet, scan review, AI results pager); the switch and its strings removed; the maker's review without the
  background question; `app_en.arb` and `app_de.arb` (new: three role labels and helps, two chip labels; removed:
  `stageRoleFixed`, `stageRoleMovable`, `stageRoleActor`, `stageSetMakesSounds`, the default-role and background
  question strings); the screen hints that name the switch.
- Paths: those files, `resources/presentation` (the tag editor's chips), `stories/maker/presentation/`
  (controller and review), `stories/stage_sets/presentation/background_figures.dart` (deleted), widget tests.
- Depends on: T1, T2.
- Check: `flutter test test/features/stories/maker test/features/stories/stage_sets test/features/drawings
  test/features/resources` → green at the four sizes in both languages.

### T7 — The writer's sheets and checks (Fable)
- Behavior:
  - the playwright's cast sheet (`play_prompts.dart`, `CommissionFigure`): the part stays `character` / `thing` /
    `scenery` (from the most active role: mainActor → character, sceneFigure → thing, scenery → scenery; a hint,
    as today); "makes a noise" goes; a figure with an opt-out gets "cannot speak" and/or "makes no noise";
  - the stager's sheet (`story_request_text.dart`): the role words `scenery`, `scene figure`, `main actor`, one
    sentence each in the instructions (`story_llm_instructions.dart`): a main actor may be in any scene; a scene
    figure is a piece of its place, it stays there and moves a little; a scenery figure is painted where the sheet
    says, and if the play gives it a part it is cast and starts at that spot;
  - the play step's card (`assets/stories/playwright/cards.json`, the sentence fix things-may-speak added): kept,
    with at most one more clause for the opt-outs; no new prompt sentence beyond these;
  - `play_checks.dart`: (a) a line by a figure that cannot speak, unless it is the family's own line for it:
    "«name» cannot speak (the family's choice): give the line to another figure or the narrator, or show it as
    stage business"; (b) a line by a thing or scenery in which every word is a noise (no vowel, or one letter three
    or more times in a row: "BZZZZT.", "Krrrk!", "Sssss …"; not "Oh!", not "Brumm, I am tired."): "write its noise
    as stage business, or give it words";
  - `line_references.dart`: a line still said by a figure that cannot speak goes to the narrator
    (`LineNeeds.cannotSpeak`, reported like `noRole`);
  - check (b) is first run over the plays kept from earlier rounds (local, 0 USD) and its false positives listed.
- Paths: `stories/playwright/` (domain, prompts, `cards.json` with its version rule), `stories/writing/domain/`
  (`play_commission_source.dart`, `story_request.dart`, `story_request_text.dart`), `stories/writing/data/llm/`,
  `stories/writing/data/story_material.dart`, tests.
- Depends on: T2. Note `stories/writing` is near its size mark (8,974 of 9,000): removing the background question
  takes lines out; if the mark is still passed, record it with the named cut (the part `translation`).
- Check: `flutter test test/features/stories/playwright test/features/stories/writing` → green;
  `python3 scripts/check_boundaries.py` → no failure.

### T8 — The live check on set M (Fable; up to 0.60 USD, Question 2)
- Inputs first: read every cell's inputs (names, roles, tags, language) before the run and state it in the result
  (the owner's rule of 2026-12-29).
- Runs (`test/eval/story_quality/eval_inputs_test.dart`, a new run name `roles`), same inputs for both arms, the
  16 jobs of the `silent` runs, one sample each:
  - `roles-before`: `main` at the baseline;
  - `roles-after`: this branch;
  - `roles-optout`: 8 jobs of the after arm with one figure per drawing tagged "can't speak" (a character in four,
    a thing in four).
- Numbers per arm, from code: stories in which a thing or the scenery speaks; their share of all spoken lines; in
  stories with at least one character, the characters' share of the spoken lines and the stories in which a
  character on stage has no line while a thing has one ("takes the characters' place"); stories whose first speaker
  or most-speaking figure is a thing though a character is there; noise lines found by check (b); scenery raised
  per story and how often it starts away from its painted spot; scene figures that leave their screen; valid
  stories; repairs; in `roles-optout`, lines said by the tagged figure (must be 0 after the narrator fallback) and
  how many needed the repair or the fallback.
- A blind critic reads the 16 before/after pairs (order hidden, told nothing of the change).
- Decision rule: the change is kept as written unless valid stories fall, or things take the characters' place in
  more than 3 of 16 after-stories and the critic prefers "before" in 10 or more pairs; then the sheet wording is
  revised once within the budget and the result goes to the owner.
- Paths: `test/eval/story_quality/`, `docs/evaluations/story-quality.md` (a section "Figure roles" and the ledger
  rows), stories and inputs of set M only.
- Depends on: T7.
- Stop if: the budget is reached (report what ran); the key lacks credit (tell the coordinator, no sums).

### T9 — Device tests
- `integration_test/make_story_test.dart`: the case of "Acceptance", with the time of the first raised paint
  written to the job summary; `stage_sets_from_image_test.dart`, `stage_set_drafts_test.dart`,
  `wide_stage_sets_test.dart` and `figure_parts_test.dart` adjusted where they tap a role tile or the switch.
- Depends on: T5, T6.
- Check: the pull request's Android phone and tablet jobs. No native change: no local iOS run; the nightly run
  covers iOS.

### T10 — Documentation
- The new ADR (Decision 15) and ADR-0015's closing amendment; `docs/architecture/adr/index.md`;
  `docs/modules/stories.md` (stage set format 2, the raised slot with this plan's diagram without its markings,
  the maker's review), `docs/modules/drawings.md` (database 14, scan record and format 4), `docs/modules/theater.md`
  (the show), `docs/modules/resources.md` (ability tags); `docs/effects-catalog.md` ("Tags that matter for staging":
  the two ids; "Prop-like capabilities": scenery raised by the story); `docs/architecture/architecture.md` §8 if it
  names the roles; FIRST_DRAFT.md (the decisions of "Questions" as the owner answered them, dated); `TASKS.md` (the
  line ticked and linked; the owner's device checks: a story with a raised house on the low-end tablet, the three
  tiles and two chips on a phone and a tablet); `docs/log.md`; then `document-with-okf` as the impact check.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → conformant.

### T11 — Delivery
- Local gates, `/code-review` at medium effort with confirmed findings fixed, the pull request (`pr-summary`,
  links in the head-commit form), CI green, merge with a merge commit, the branch deleted, `main` pulled; the
  `Done` line.

## Verification

- Local gates (CLAUDE.md "Build & test"): format, `flutter analyze`, `flutter test`, `check_boundaries.py`,
  `check_spdx.py`, `check_licenses.sh`, the docs validator.
- Runtime evidence the mocks cannot give: the drift migration tests on real schema snapshots (T4, T5); the real
  `FlatImages` paint (T5); the Android device jobs (T9); the live check (T8).
- Deferred to the owner: the low-end tablet's first show of a story with a raised figure; the screens on a phone
  and a tablet; T8's pairs if the decision rule sends them to him.

## Authority

- Edits to the paths named in the tasks, adjacent tests, generated drift files, the committed sample packs and
  fixtures (made-up drawings only: no real drawing or anything made from one).
- Extensions asked for with the approval: **up to 0.60 USD** of the "Story quality" batch's budget for T8 through
  the evaluation key (text only, made-up set M, `data_collection: "deny"`); branch `feat/figure-roles`, commits,
  push, one pull request and its merge as in CLAUDE.md "Batch pipeline".
- No new dependency, no install, no repository setting.
- **Stops for the owner:** a role or chip wording he rejects (T1); a stored record that cannot be migrated without
  loss (T4); T8's decision rule failing after its one revision.
- Blocking questions: none for writing the plan; Questions 1 to 4 are answered with the approval (each has a
  default the plan is written to).

## Questions for the owner

1. **A fixed figure whose switch "Speaks / makes sounds" is on.** Today it is its own piece that stays put and says
   hello in the stage set's show. Your mapping says fixed → scenery, which would paint it into the background.
   **Recommended:** it becomes a scene figure (nothing the family set is taken away). Alternative: scenery for all
   fixed figures, as literally said; such a figure then only plays when a story raises it.
2. **The live check's budget.** Two arms of 16 stories on the same inputs, 8 stories with "can't speak" and a
   blind critic on 16 pairs. **Recommended:** up to 0.60 USD from the batch's budget. Alternative: 0.30 USD, the
   after arm and the opt-out stories only, without the before/after pairs.
3. **Should a family be able to pin a figure to the background** (a third chip, "always painted")?
   **Recommended:** no, not now: the two opt-outs are what you named, and a change round can say "leave the house
   in the background". It can be added as a third id later without a format change.
4. **"Can't make any noise" in a written story** is told to the writer and not checked (Decision 9).
   **Recommended:** accept; a check needs sounds that are steps of their own (the audio spike).

## Scope statement (for the approval message)

**Covers:** the three roles in place of fixed / movable / actor in the library, the scan review and the stage set
editor; the two opt-out chips in place of the switch and of the scan's question; the migration of stored stage
sets, figures, scan records and the sample packs; a story's scene painted without the scenery it puts on stage,
with the review's background question removed; the writer's sheets, the "can't speak" rule and the check for a
noise written as a line; the stage set's own show; the live check on set M (up to 0.60 USD); tests at phone and
tablet sizes and on Android devices; the ADR and the docs.

**Leaves out:** any story format change (v7 and v8 are untouched); rewording the scan's role question; a chip
"always painted"; figure sounds as such; the new look of these screens (plans 10 to 12 of "Themes & design");
re-running earlier story rounds on the new roles (plan final-round reads them).

## Architecture check (`isaqb-software-architect`, planning mode, 2026-12-29)

| # | Finding | Severity | In the plan |
| --- | --- | --- | --- |
| A1 | **Data ownership holds.** The default role stays `drawings`' data, the placed role `stories/stage_sets`' data, copied once (ADR-0015). The raise is no third owner: it is read from the script at play time | none | Decision 2 |
| A2 | **A public type changes incompatibly** (`StageRole`, `DefaultRole`, `PlacedFigure.makesSounds`, `Figure.makesSounds`; used by `stories`, `theater`, `editor` through the barrels). CLAUDE.md asks to stop and ask: the plan's approval is that answer; every reader is listed | medium | "Other readers of the role", T2 |
| A3 | **One flat image per screen cannot serve two scenes.** `storeFlat` deletes the slot's previous image, so two scenes of one story with different raised figures would delete each other's image while the script still names it | high | raised slots with `used_at` and a cap (Decision 12, T5) |
| A4 | **The "which figures does a scene use" rule lives too high.** It is in `writing`; `library` resolves screens and may not use `writing` | medium | moved to `script` as `sceneFigures` (T5) |
| A5 | **Repaint cost on slow devices.** Seconds per image on a low-end tablet, once per screen and raised set, before a show, not during it; ADR-0037 is not the lever (it scales raster work in a running show). Playing all scenery as layers instead was rejected: up to 24 sprites a screen through the light and shadow passes | medium | "Cost"; stored slots; measured in T5 and T9; a device check |
| A6 | **The ability tags need one owner.** Two modules read them; a copy in each would drift | low | `resources/domain/ability_tags.dart` (ADR-0020's admission rule: identical for two kinds of resources) |
| A7 | **Reserved ids inside the family's free tags** can collide with a tag a family typed. The ids use the `category:word` shape the descriptive tags have; a family typing exactly `cannot:speak` means it | low | accepted; the chips are the only way the UI writes them |
| A8 | **An ADR is needed**; ADR-0015 already carries six amendments and notes, and two of them are reversed here | medium | Decision 15, T10 |
| A9 | **Module sizes:** `stories/writing` is 26 lines under its mark; this plan removes more there than it adds, but must report it | low | T7 |
| A10 | **Strict readers.** The stage set and sample pack codecs reject unknown keys and enum values (older than ADR-0026). The plan keeps them strict and migrates by version; opening them to unknown roles is a separate decision | low | not in scope; noted for the extensibility spike |

## Review

Revision 1 — self-review (stranger test) done; written for the owner's approval with Questions 1 to 4 and their
defaults.
