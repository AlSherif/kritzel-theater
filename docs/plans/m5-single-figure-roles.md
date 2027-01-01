---
type: Plan
title: "M5 · Single plan · Figure roles follow the story"
description: "Three roles replace fixed / movable / actor: main actor (the cast), scene figure (its own piece that stays in its scene) and scenery (still a cut-out, described figure, drawn as part of the background). Every figure may speak and make noise unless the family tags it \"can't speak\" or \"can't make any noise\"; the switch \"Speaks / makes sounds\" and the scan's makesSounds question go. The writer raises scenery to a scene figure by casting it, and the player then draws that scene's background without it, so nothing shows twice; the review's question \"take it out of the background?\" goes. No migration (owner, 2026-12-30: backward compatibility is irrelevant until release): the formats that hold a role are bumped, old rows are dropped on open, the sample packs and fixtures are rebuilt; no story format change. The writer's sheets, a check for a noise written as a line, and a live check on set M of how often things talk and whether they take the characters' place, up to 0.60 USD."
tags: [plan, stories, drawings, theater, roles, stage-sets, writer, tags, vocabulary, flat-images, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T12:00:00Z }
contract_version: 3
plan_id: figure-roles
milestone: M5
batch: single
revision: 2
approval: "approved by the owner 2026-12-30 with the answers to revision 1's questions (quoted in \"The owner's answers\"); the scope is revision 1's scope minus the migrations"
mode: detailed
baseline: 517fafdf
---
# M5 · Single plan · Figure roles follow the story

Ticket: none. `TASKS.md`, M5, under the batch "Story quality", line "Figure roles follow the story". Branch
`feat/figure-roles`.

Mode **detailed**: persisted formats, a public type two modules share, the writer's request, the play-time
resolution of a story's screens.

**When:** after story plan 9 ([playbill](m5-story-quality-9-playbill.md), merged as PR #275), before story plan 10
([story-keeps-its-making](m5-story-quality-10-story-keeps-its-making.md)). It does not wait for story format v7 and
is independent of plan [own-lines-speakers](m5-single-own-lines-speakers.md) (either order; Decision 11).

**Who runs it:** Opus executes it; the tasks marked **(Fable)** go to a Fable subagent: T1 (the look of the role
tiles and tag chips), T7 (the writer's sheets and checks) and T8 (the live check and reading its stories).

**Revision 2 (2026-12-30)** against revision 1: the vocabulary is stated; every migration and the old-data mapping
are gone (Decisions 3 and 4); the four questions are answered; paths, versions and the baseline follow `main` at
`517fafdf` (PRs #272 to #278: sample pack 3 with sample drawing format 2, parts and English names; the playbill's
`ProgressPlayed.speaker`; `stories/writing` now past its size mark).

## Vocabulary

Everything cut out of a picture is a **figure**: it has its mask, name, description, tags, parts and lights, whatever
its role. A figure has one of three **roles**:

| Role | In code | What it means |
| --- | --- | --- |
| **Main actor** (short: actor) | `mainActor` | Plays in the story: the cast. May be in any scene. |
| **Scene figure** | `sceneFigure` | Its own piece on the stage that belongs to its scene: it stays there, may move a little, speak and make noise. |
| **Scenery** | `scenery` | Still a cut-out, described figure, **drawn as part of the background** of its screen. The writer reads it like every other figure and may use it more actively: then it is a scene figure for that story. |

- **Raise:** what the writer does when a story uses scenery actively: the script casts it and puts it on stage. For
  that story the figure is a scene figure; the stage set keeps the family's role (Decision 2).
- **Default role** (`DefaultRole`, `drawings`): the role a figure starts with when it is placed. **Placed role**
  (`StageRole`, `stories/stage_sets`): its role in one stage set, the only one a story reads.
- This plan never says scenery "is painted into the background" without the rest: scenery does not stop being a
  figure. A light or a drawn cloud that is scenery keeps today's handling as its own layer (`screen_lights.dart`,
  `DrawnClouds`).
- German (T1 settles the labels with the owner): "Kulisse" already means the stage set, so the proposal is
  Hauptfigur / Szenenfigur / Hintergrundfigur for Main actor / Scene figure / Scenery.

## Inputs

- The owner, 2026-12-29 (FIRST_DRAFT.md, "The story tests' inputs, languages, and who says an own line"; ADR-0015,
  amendment "every figure may be given lines"), verbatim where quoted:
  - "by default all is possible so that the writer can build the best possible story": opt-out tags "can't speak"
    and "can't make any noise" replace the switch "Speaks / makes sounds" and the scan's `makesSounds` question;
  - "if the writer thinks the house on the hill should speak, he can make it a scene figure. so that roles can
    follow the story if sensible";
  - "if it's a figure then it is already cut out. if it stays marked 'fixed' it may be painted in the background by
    the player, but only then do we know right? during story writing, if the writer gets the figure info he can
    still make it a scene figure";
  - the standing rules: never narrow the meaning of a family's setting; writer defaults are permissive;
    "Creativity must always be king".
- Fix things-may-speak (PR #268), what it left: a figure drawn in the background that the story casts shows twice
  until the review's question is answered; the question makes it an `actor`; "keep it in the background" reaches the
  writer only as words; one of six stories wrote a noise as a line ("Lamp: BZZZZT."); the aquarium lamp's
  `makesSounds` differs between the English and the German scan answer.

### The owner's answers to revision 1's questions (2026-12-30, verbatim)

1. On a fixed figure whose switch was on: "I dont remember ‚ Your rule "fixed → scenery"‘ . Maybe we need to define
   the vocabulary? Our levels should basically be actor, scene figure and scenery but scenery are still cut out
   described figures. And if the writer wants to use them more actively they can be declared scene figures. Does
   that make sense? And again: backwards compatibility is irrelevant until release"
   → "Vocabulary" above; no old figure is converted, so the question is gone (Decisions 3 and 4).
2. On the live check's budget of up to 0.60 USD: "Ok".
3. On a third chip "always painted": "Whats the point? Thats basically the figure as scenery choice no?"
   → no third chip. Scenery is that choice; a rule that forbade the writer to raise a figure would go against
   "Creativity must always be king" (Decision 9).
4. On "can't make any noise" being told to the writer, not checked: "Sure" (Decision 7).

## Outcome and scope

- **Outcome:**
  - a figure's default role (figure sheet, scan review) and a placed figure's role (stage set editor) are
    **main actor**, **scene figure** or **scenery**; the switch "Speaks / makes sounds" is gone from all three
    places; two chips "Can't speak" and "Can't make any noise" sit with the tags, off by default;
  - the scan no longer asks whether a figure makes sounds;
  - the writer reads every figure with its role and, only where the family set one, its opt-out; it may give any
    figure lines, a noise or a place in a scene. Scenery the story casts **is raised for that story**: nothing in
    the stage set changes;
  - when a story plays, each scene's background is drawn without the scenery that scene has on stage; the same
    screen in another scene, or in another story, still shows it in the background. Nothing shows twice, and the
    review asks no question about it;
  - a figure tagged "can't speak" says no line in a written story: the play check names it, the play is asked again
    once, and a line that is still its own is said by the narrator (on stage and on the playbill);
  - a thing's or the scenery's noise written as a spoken line is named by the play check and asked again once;
  - the sample packs, the test pack and the committed fixtures carry the new roles; a device with data from before
    this plan starts with empty libraries (Decision 3).
- **Acceptance:**
  - format tests: a format 2 stage set round-trips and format 1 is rejected; the drawings database 14 and the
    stories database 5 match their schema snapshots, and opening an older one leaves an empty, usable database
    (drift schema tests); a scan record 4 round-trips; both sample packs and the test pack load; the rebuilt sample
    pack differs from pack 3 in JSON only (no image file changes) and keeps its English names, parts and measured
    looks;
  - unit tests: `PlacedFigure.isLive`, the recipe with raised figures and its key, the raised slot's store, hit and
    eviction, `resolveScreens` per scene (two scenes on one screen with different raised figures get two images;
    one without a raised figure gets the stored screen image), the ability tags, the commission's sheet lines, the
    play checks (can't speak; a noise as a line) with the cases of T7, `ProgressPlayed.speaker` for a first line
    whose speaker cannot speak;
  - widget tests at phone and tablet sizes, portrait and landscape, German and English: the three role tiles and the
    two chips in the stage set editor's figure panel, the figure sheet and the scan review's figure fields; no
    switch; no overflow with the longest German labels;
  - `integration_test/make_story_test.dart` extended (fake author): a story that casts scenery plays it once (the
    background image of that scene is the raised one), and the review shows no background question;
    `integration_test/stage_sets_from_image_test.dart` adjusted to the new tiles; both on Android phone and tablet
    in CI;
  - the live check's numbers are on `docs/evaluations/story-quality.md` with the owner's decision rule of T8;
  - all gates of CLAUDE.md "Build & test".
- **Non-goals:**
  - any migration or conversion of data stored before this plan (Decision 3);
  - a story format change: a raise is what the script already says (it casts the figure); nothing new is stored in
    a story (Decision 2);
  - rewording the scan's role question (`actor` / `movable` / `fixed` in the request to the scan model): it was
    evaluated with these words, and changing a request's wording needs a scan evaluation (Decision 5);
  - a way for the family to forbid a raise (Decision 9);
  - sounds a figure plays by itself (the audio spike's matter); "can't make any noise" is what the writer and the
    stage set's show are told today;
  - the new look of the screens touched: the plans of "Themes & design" convert them (see "Overlaps");
  - removing the databases' older migration steps, which the reset makes unreachable (a follow-up in `TASKS.md`,
    T10).

## Repository and architecture

Checked with `isaqb-software-architect` in planning mode; its findings are in "Architecture check".

```mermaid
flowchart LR
  T["ability tags cannot:speak, cannot:noise (new, resources)"] --> F["Figure.defaultRole: mainActor, sceneFigure, scenery (changed, drawings)"]
  T --> P["PlacedFigure.role, no makesSounds (changed, stories/stage_sets)"]
  F -->|"copied once at placement"| P
  P --> C["cast sheet and stager sheet (changed, writing, playwright)"]
  C --> S["script casts scenery: the raise (unchanged format)"]
  S --> R["resolveScreens per scene with sceneFigures (changed, library; new, script)"]
  R --> FL["StageSetFlats.flatOf with raised, slot raised-hash (changed, stage_sets)"]
  FL --> TH["theater plays the image and the figure as a layer (unchanged)"]
  P --> SH["stage set show: who says hello, who goes along (changed, theater)"]
```

### The roles (domain)

- `stories/stage_sets/domain/stage_set.dart`: `enum StageRole { scenery, sceneFigure, mainActor }` (today
  `{ fixed, movable, actor }`); `PlacedFigure.makesSounds` is removed; `isLive => role != StageRole.scenery`;
  `withRole` changes only the role (scale clamped to the role's range as today). `sameScreen` drops the field.
- `drawings/library/domain/figure.dart`: `enum DefaultRole { scenery, sceneFigure, mainActor }`;
  `Figure.makesSounds`, `FigureDraft.makesSounds`, `defaultMakesSounds` and `FigureField.makesSounds` are removed.
  The two enums stay two types (ADR-0015: the default is copied once at placement; `stories/domain` stays free of
  the `drawings` barrel).
- **Ability tags, `resources/domain/ability_tags.dart` (new, pure Dart, beside `light_tags.dart` and
  `sky_tags.dart`):** the ids `cannot:speak` and `cannot:noise`, `bool canSpeak(Iterable<String> tags)`,
  `bool canMakeNoise(Iterable<String> tags)`, `List<String> withoutAbilityTags(Iterable<String> tags)`. They are
  ordinary entries of `Figure.tags` and `PlacedFigure.tags` (no new column, no new key), matched
  case-insensitively. A figure's ability tags are copied to the placed figure at placement, with the default role
  (`PlacedFigure.placed` gets `tags`). On a stage set the placed figure's tags count; for a story from figures
  alone, the figure's.
- `resources/presentation`: the tag editor shows the two ids as two toggle chips with localized labels ("Can't
  speak" / "Kann nicht sprechen", "Can't make any noise" / "Macht keine Geräusche") ahead of the family's own tags,
  and never lists them as free tags or suggestions. One widget, used by the figure sheet, the scan review and the
  stage set editor.

### Stored formats: bumped, never migrated (Decision 3)

| Format | From → to | Change | Old data |
| --- | --- | --- | --- |
| stage set `screens_json` (`stage_sets/data/stage_set_codec.dart`, `screensFormatVersion`) | 1 → 2 | `role` is `scenery` / `sceneFigure` / `mainActor`; the key `makesSounds` is gone | `decodeScreens` reads 2 only and rejects every other version, as it does today for unknown ones |
| sample stage set (`sample_stage_set_codec.dart`, `sampleStageSetFormat`) | stays 1 | its `screensVersion` is 2 | the committed pack is rebuilt |
| `drawings.sqlite` (`drawings_database.dart`) | 13 → 14 | `figures.default_role` holds the new words; the column `makes_sounds` and `makesSounds` in `family_fields` are gone | the step `from13To14` is a **reset**: it drops every table and creates the schema of 14 |
| `stories.sqlite` (`stage_sets/data/stories_database.dart`) | 4 → 5 | `stage_set_flats.used_at` (integer, when a flat image was last handed out) | the step `from4To5` is the same reset |
| scan record (`analysisRecordVersion`, `drawings/library/data/analysis_codec.dart`) | 3 → 4 | a finding and the applied-values record have no `makesSounds`; roles in the new words | no reading code for the old words or the flag; the committed records of versions 1 to 3 and their reading tests go |
| scan request (`scanFormatVersion`, `ai_scan/data/ai/scan_request.dart`) | 3 → 4 | the `makesSounds` question and schema property are removed; the role question keeps its words (Decision 5) | a request format: nothing stored. `scan_response.dart` turns the answer's `actor` / `movable` / `fixed` into `mainActor` / `sceneFigure` / `scenery`; a `makesSounds` in a recorded answer is ignored, not kept as an unknown key |
| figure assessment request (`figureAssessmentFormatVersion`, `figure_assessment_request.dart`) | 2 → 3 | follows the scan request (it shares the finding's questions); its record (`assessmentRecordVersion` 1) is bumped only if it embeds a finding with the flag | as the scan record |
| sample drawing (`sample_drawing_codec.dart`, `sampleDrawingFormat`) | 2 → 3 | `defaultRole` in the new words, no `makesSounds`; the embedded scan record is version 4 | the reader stays strict and reads 3 only; the committed pack is rebuilt |
| sample pack (`tool/sample_stories/sample_recipe.dart`, `samplePackVersion`; `assets/samples/manifest.json`) | 3 → 4 | rebuilt offline from the recorded answers | |
| story format | none (6) | | |
| LLM format (stager, `storyLlmFormatVersion`) | none (4) | the sheet's role words change, the structure does not | |

**What a device with old data does.** On its first start with this change both databases are emptied by their
reset steps, so nothing old is read with the wrong meaning and nothing crashes. Files the dropped rows pointed to
stay on disk, and the sample pack does not come back by itself (its install memory in `shared_preferences` still
lists the samples). So: **clear the app's storage or reinstall once**, which gives a fresh install with pack 4. Only
developers' and the owner's devices hold such data; the pull request and `TASKS.md` say so. Settings, consent, the
look and the keys are not in these databases and stay.

`BackdropHandover` (legacy backdrops, `stage_sets/data/backdrop_import.dart`) gives the new roles directly:
actor → mainActor, prop → sceneFigure, scenery → scenery; `speaks` is no longer read.

### The raise and the background drawn without it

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
  sheet says scenery "is drawn in the background at this spot: if you put it on stage, start it exactly there"
  (T7). The mapping does not move it (no silent correction of the writer); T8 counts how often it starts elsewhere.
- **Cost:** a raised image is painted once per (screen, raised set) by `FlatImages.render` (OpenCV, off the UI
  thread, a 2048 × 1152 JPEG) when the story is made playable, that is when the maker's review or the player opens
  it, never while a show runs; afterwards it is a stored file. At play time a raised figure is one more live layer
  within the script's cast limit. ADR-0037's detail levels are untouched (they govern raster work during a show).
  T5 measures the first paint on the Android emulator; the owner's low-end tablet is a device check.

### What goes

- `figuresTakenFromBackground`, `BackgroundFigure`, `backgroundFigureName` (`writing/domain`),
  `takenOutOfBackground`, `keepInBackgroundRequest` (`story_session.dart`), the maker's `answerBackground`,
  `_toAsk`, `_keepInBackground` (`maker/presentation/story_maker_controller.dart`, `story_review_screen.dart`) and
  the review's question widget (`stage_sets/presentation/background_figures.dart` and its strings), with their
  tests, exports (`writing/writing.dart`) and every other use the analyzer shows (`script_author.dart`,
  `story_request.dart`, `openrouter_script_author.dart`). A family that wants the house to stay in the background
  says so in a change round, like any other change.
- `CommissionFigure.makesSounds` (`playwright/domain/play_commission.dart`), `FigureFacts.makesSounds`, the sheet
  text "makes a noise".

### The stage set's own show (`theater/performance/domain/stage_set_show.dart`, `stories/stage_sets/domain/stage_set_show.dart`)

- Roles of the show: the live placed figures (scene figures and main actors); order main actors first.
- `ShowFigure.speaks = canSpeak(tags)` (hello on its first appearance, else a wiggle);
  `ShowFigure.moves = role == StageRole.mainActor` (goes along to the next screen and exits at the end); a scene
  figure stays on its screen. So a ball that was `movable` no longer travels along with the actors: it is a scene
  figure now (the owner's definition).

### Other readers of the role (mechanical)

`stories/stage_sets/domain/stage_set_from_pictures_use_case.dart` and
`stories/one_tap/domain/one_tap_story_use_case.dart` ("figures that aren't fixed are taken out": now "aren't
scenery"), `stage_set_analysis.dart`, `balance_figures.dart`, `screen_lights.dart`,
`stage_sets/data/ai/stage_set_request.dart` (the role words it sends, in the new vocabulary),
`stage_sets/data/backdrop_import.dart`, `stage_sets/presentation/add_scene_dialog.dart`, `editor/base_picker.dart`,
`writing/data/story_material.dart`, `drawings/library/domain/apply_rules.dart`, `drawing_analysis.dart`,
`stored_analysis.dart`, `review/domain/review.dart`, `review/domain/cut_assist.dart`,
`ai_scan/domain/find_parts_use_case.dart`, `ai_scan/data/ai/figure_assessment_request.dart`,
`library/presentation/role_tiles.dart`, `ai_scan/presentation/figure_fields.dart`, `ai_results_pager.dart`,
`ai_scan_widgets.dart`, `library_tabs/presentation/figure_sheet.dart`, `figures_tab.dart`,
`find_parts_screen.dart`, `theater/performance/presentation/show_choice.dart`, `try_on_stage_screen.dart`, the
barrels `drawings.dart`, `stories.dart`, `stage_sets.dart`, `library.dart`, `library_model.dart`; the developer
tools `tool/sample_stories/` (builder and recipe), `tool/test_pack/` and `tool/marionette_main.dart`.

No module or part dependency changes: `resources` is already used by `drawings` and `stories`; `library` already
uses `script` and `stage_sets`; `theater` reads `StageRole` through the `stories` barrel as today.

### Overlaps with "Themes & design" (plans 1 to 5 are merged, 6 to 15 are not, at this baseline)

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
| 1 | Format bumps | **Its own bumps of the formats that hold a role** (table "Stored formats"); **no story format bump**, neither v7 nor v8 | A story stores no role and no "makes sounds" (checked: `story.v1`–`v6` schemas, the brief, the script). A bump lets every reader reject old data instead of misreading it | repo |
| 2 | What a raise is | The script casts the figure and puts it on stage in a scene on its screen; nothing else is stored, the stage set keeps the family's role | The owner: "only then do we know": the player decides per scene. A stored "raised" list in the story would be a second source of truth beside the script | owner, repo |
| 3 | Old data | **No migration, no conversion, no old fixtures kept for reading.** Both databases reset on their first open (their rows are dropped), readers read the new versions only, the sample packs, the test pack and the fixtures are rebuilt. **This follows CLAUDE.md's hard rule for the time before the public release** (no migrations; owner, 2026-12-30, PR #281) | The owner, 2026-12-30: "backwards compatibility is irrelevant until release". No story or `.story` format changes here, so no story file is affected; stored stories are dropped only because `stories.sqlite` holds them beside the stage sets they play on. Both databases reset in the same change, so no story is left pointing at a dropped figure. The owner then made it the rule for every plan until the public release ("Dont waste work on migration etc. Outdated stories can also just be thrown away.", CLAUDE.md since PR #281) | owner |
| 4 | Revision 1's mapping of old roles | Dropped (fixed → scenery, movable → scene figure, actor → main actor, and "a fixed figure whose switch was on → scene figure") | Nothing old is converted (Decision 3); the owner did not set such a rule. Only an AI answer's words are still turned into roles (Decision 5), which is reading a request's answer, not old data | owner |
| 5 | The scan's role words | The request to the scan model keeps `actor` / `movable` / `fixed`; only `makesSounds` leaves it (scan format 4). The answer's words become `mainActor` / `sceneFigure` / `scenery` | The role question was evaluated with these words on real drawings; a rewording is a scan evaluation of its own (a follow-up in `TASKS.md`). The lamp quirk disappears with the `makesSounds` question | repo |
| 6 | Opt-outs are tags | Two reserved ids in the existing tag lists, shown as chips; defined once in `resources` | The owner: "make them tags"; no column, no format key, they travel with the tags everywhere (search, filters, the sheets). A boolean pair would be the switch again | owner |
| 7 | "Can't speak" is kept, softly first; "can't make any noise" is told, not checked | Can't speak: sheet line, play check with the pipeline's one repair, then the narrator says a line that is still the figure's (`LineNeeds`, as for a speaker without a role). Can't make any noise: the sheet says "makes no noise", the stage set's show plays no sound for it, no check on a written story | "Can't speak" is the family's explicit setting; a hard failure would lose the story. A noise in a story is stage business in words: nothing reliable to check. The owner on the second: "Sure" | owner |
| 8 | An own line beats "can't speak" | A line the family gave that figure is said by it | The more specific, later choice of the same family | recommended in revision 1, approved with it |
| 9 | The writer may raise any role; no chip "always in the background" | Scenery → scene figure by casting it; a scene figure may leave its screen if the story does that. No check turns either down; T8 counts both. No third chip | "by default all is possible"; the owner on the chip: "Whats the point? Thats basically the figure as scenery choice no?" Scenery is the family's choice to keep a figure in the background; forbidding the writer to raise it would go against "Creativity must always be king" | owner |
| 10 | The review's question | Removed, with "keep it in the background" | Its only reason was the double picture; the answer "yes" changed the family's stage set for one story's sake | owner's correction |
| 11 | Order with own-lines-speakers | Independent. If it merged first, its picker lists every figure (scenery too) and marks none; Decision 8 holds | Both touch `play_checks.dart` and `play_commission.dart`: the second rebases | repo |
| 12 | Raised images are stored | Their own slots, at most 12 per screen, least recently used out | One slot would make two scenes of one story delete each other's image; painting at every opening costs seconds on a slow tablet | repo, architecture check |
| 13 | A noise as a line | Checked for speakers that are not characters only | A dog's "Woof!" is a line; a lamp's "BZZZZT." is stage business (the card: "its noise is never a line") | fix things-may-speak |
| 14 | ADR | A new ADR (the next free number, 0040 at this baseline): "Three figure roles; a story raises scenery by casting it; abilities are opt-out tags", with the vocabulary, superseding ADR-0015's items 4 and 5 and its "makes sounds" amendments; it records Decision 3 with the owner's words; ADR-0015 gets a closing amendment that points to it | The decision outlives this plan | architecture check |
| 15 | The live check's budget | Up to 0.60 USD, as its own line `figure-roles` in `test/eval/story_quality/budget.json`, moved from the reserve `dearer-final-run` (4.10 → 3.50), so the batch's cap is 24.50 | The owner: "Ok". The way earlier added checks were booked | owner, repo |

## Tasks

Each task ends with its checks green, a line in `## Execution notes (nonbinding)` and a commit on the branch.
- Before T6 (found 2027-01-01 while planning [stage-set-editor](m5-single-stage-set-editor.md)):
  `stories/stage_sets/presentation/background_figures.dart` is not only the review's question widget. It holds
  `BackgroundFigures`, which the editor's base and figure pickers and "Add scene" use. Delete only what the review's
  question alone uses, never the file as T6 says.

### T1 — The tiles and chips (Fable)
- A small design sheet (phone and tablet, light, in the look of `docs/design-system.md`): three role tiles with an
  icon and a one-line help each (English "Main actor: plays in the story" / "Scene figure: its own piece, stays in
  this scene" / "Scenery: drawn as part of the background; a story can still bring it to life"; German Hauptfigur /
  Szenenfigur / Hintergrundfigur, never "Kulisse", which is the stage set), the two chips, in the stage set
  editor's panel, the figure sheet and the scan review. A local page with made-up drawings only; not committed.
- Check: the coordinator shows it to the owner with the plan's PR; their changes are recorded here.
- Stop if: the owner wants other names for the roles.

### T2 — Roles and ability tags in the domain
- Behavior: "The roles (domain)" above, with every reader of "Other readers of the role" compiled against it;
  the stage set's show as described.
- Paths: the files named in those sections, their tests, `test/` helpers that build figures.
- Check: `flutter analyze`; `flutter test test/features/stories/stage_sets test/features/drawings
  test/features/resources test/features/theater/performance` → green.

### T3 — Stage set format 2
- Behavior: the table's first two rows; `decodeScreens` reads version 2 only.
- Paths: `stories/stage_sets/data/stage_set_codec.dart`, `sample_stage_set_codec.dart`,
  `pack_sample_stage_sets.dart`, `drift_stage_set_library.dart`, the fixtures that hold screens
  (`test/fixtures/test_stories/stage_sets/`, rewritten in format 2), tests. The committed sample pack is rebuilt in
  T4, once for both codecs.
- Depends on: T2.
- Check: `flutter test test/features/stories/stage_sets` → green: a format 2 round trip, format 1 rejected.

### T4 — Drawings database 14, scan record 4, scan format 4, the packs rebuilt
- Behavior: the table's rows for `drawings.sqlite`, the scan record, the scan and assessment requests, the sample
  drawing and the sample pack; Decision 3.
  - `from13To14` resets: every table dropped, the schema of 14 created, inside the existing `onUpgrade`
    transaction. `dart run drift_dev make-migrations` (the snapshot for 14 and the step helper, as
    `docs/modules/drawings.md` describes) and `dart run build_runner build`. The older steps stay as they are.
  - The fixtures in `test/fixtures/drawings/records/` and `test/fixtures/ai_scan/` are rewritten in record 4 with
    the new words; the files for record versions 1 to 3 and their reading tests are deleted; the "newer version"
    fixtures become version 5 (`scan_result_v4_newer.json` and `scan_applied_v4_newer.json` are renamed).
  - The recorded AI answers (`test/fixtures/drawings/photos/scan-answers/`, `parts-answers/`) stay as recorded:
    they are answers of the old request, read by `scan_response.dart` as the table says.
  - The sample pack is rebuilt offline (0 USD), as plan sample-pack-artefacts describes:
    `KRITZEL_SAMPLES=1 KRITZEL_SAMPLES_ANSWERS=../kritzel-theater-evaldata/samples-2 flutter test
    tool/sample_stories/sample_stories_test.dart`, with `samplePackVersion = 4`; the recipe gives every sample
    figure its role in the new vocabulary. The test pack (`tool/test_pack/`) is rebuilt the same way.
- Paths: `drawings/library/data/` (database, steps, generated files, `row_codec.dart`, `analysis_codec.dart`,
  `figure_assessment_codec.dart`, `sample_drawing_codec.dart`, `backdrop_handover_access.dart`,
  `library_access.dart`, `drift_drawing_library.dart`), `drawings/ai_scan/data/ai/`, `tool/sample_stories/`,
  `tool/test_pack/`, `tool/marionette_main.dart`, `assets/samples/**` (JSON only), the fixtures named,
  `drift_schemas/drawings/`, tests (`test/features/drawings`, `test/app/sample_*_test.dart`,
  `test/features/stories/library/sample_stories_test.dart`).
- Depends on: T2, T3.
- Check: `flutter test test/features/drawings test/app tool/sample_stories tool/test_pack` → green;
  `dart run build_runner build` leaves no diff; `git diff --stat <baseline> -- assets/samples` shows JSON files
  only; a test that every sample figure still carries its English name, parts and measured look (the existing
  build tests of plan sample-pack-artefacts) → green; a test that a database of version 13 with rows opens empty at
  14 and takes a new figure.
- Stop if: the offline rebuild changes an image file, or needs a paid request.

### T5 — The background drawn without raised figures
- Behavior: "The raise and the background drawn without it"; `stories.sqlite` 5 with the reset step `from4To5`
  (as T4's) and `stage_set_flats.used_at`.
- Paths: `stories/script/domain/scene_figures.dart` (new) and `script.dart`,
  `stories/library/domain/screen_resolution.dart`, `stories/library/data/stage_set_screen_resolver.dart`,
  `stories/stage_sets/domain/stage_set_flats.dart`, `stage_set_library.dart`, `stage_set_catalog.dart`,
  `stories/stage_sets/data/drift_stage_set_library.dart`, `stories_database.dart` with its steps, generated files
  and `drift_schemas/stories/`; in-memory fakes of `StageSetLibrary` in `test/`; tests.
- Depends on: T2.
- Check: `flutter test test/features/stories` → green; the new cases of "Acceptance", among them a database of
  version 4 with rows that opens empty at 5; a test that paints a six-figure plate screen with one raised figure
  through the real `FlatImages` and prints the milliseconds (host time, recorded in the notes; the emulator's time
  comes from T9).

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
  - the playwright's cast sheet (`playwright/data/prompts/play_prompts.dart`, `CommissionFigure` in
    `playwright/domain/play_commission.dart`): the part stays `character` / `thing` / `scenery` (from the role:
    mainActor → character, sceneFigure → thing, scenery → scenery; a hint, as today); "makes a noise" goes; a
    figure with an opt-out gets "cannot speak" and/or "makes no noise" (`CommissionFigure.canSpeak`,
    `canMakeNoise`, both true by default);
  - the stager's sheet (`writing/domain/story_request_text.dart`): the role words `main actor`, `scene figure`,
    `scenery`, one sentence each in the instructions (`writing/data/llm/story_llm_instructions.dart`): a main
    actor may be in any scene; a scene figure is a piece of its place, it stays there and moves a little; scenery
    is a figure drawn in the background where the sheet says, and if the play gives it a part it is cast and
    starts at that spot;
  - the play step's card (`assets/stories/playwright/cards.json`, version 3, the sentence fix things-may-speak
    added): kept, with at most one more clause for the opt-outs; no new prompt sentence beyond these;
  - `playwright/domain/play_checks.dart`: (a) a line by a figure that cannot speak, unless it is the family's own
    line for it: "«name» cannot speak (the family's choice): give the line to another figure or the narrator, or
    show it as stage business"; (b) a line by a thing or scenery in which every word is a noise (no vowel, or one
    letter three or more times in a row: "BZZZZT.", "Krrrk!", "Sssss …"; not "Oh!", not "Brumm, I am tired."):
    "write its noise as stage business, or give it words";
  - `writing/data/llm/line_references.dart`: a line still said by a figure that cannot speak goes to the narrator
    (`LineNeeds.cannotSpeak`, reported like `noRole`);
  - the playbill (plan playbill, PR #275): `writePlay` (`playwright/domain/write_play_use_case.dart`) reports
    `ProgressPlayed(firstLine, speaker: null)` when the first line's speaker cannot speak and the line is not the
    family's own for it, so the wait shows the line as the narrator's, as the stage will say it;
  - check (b) is first run over the plays kept from earlier rounds (local, 0 USD) and its false positives listed.
- Paths: `stories/playwright/` (domain, `data/prompts/`, `cards.json` with its version rule),
  `stories/writing/domain/` (`play_commission_source.dart`, `story_request.dart`, `story_request_text.dart`),
  `stories/writing/data/llm/`, `stories/writing/data/story_material.dart`, tests.
- Depends on: T2. Note `stories/writing` is past its size mark at this baseline (9,124 lines, mark 9,000;
  `check_boundaries.py` warns, it does not fail): removing the background question takes lines out; record the
  count after this plan in the notes and the PR with the named cut (the part `translation`, `TASKS.md`).
- Check: `flutter test test/features/stories/playwright test/features/stories/writing
  test/features/stories/maker` → green; `python3 scripts/check_boundaries.py` → no failure.

### T8 — The live check on set M (Fable; up to 0.60 USD, Decision 15)
- Inputs first: read every cell's inputs (names, roles, tags, language) before the run and state it in the result
  (the owner's rule of 2026-12-29).
- Budget: the line `figure-roles` in `budget.json` (Decision 15); every send through `ledger.dart`.
- Runs (`test/eval/story_quality/eval_inputs_test.dart`, a new run name `roles`), same inputs for both arms, the
  16 jobs of the `silent` runs (`silentJobs`), one sample each:
  - `roles-before`: `main` at the baseline;
  - `roles-after`: this branch;
  - `roles-optout`: 8 jobs of the after arm with one figure per drawing tagged "can't speak" (a character in four,
    a thing in four).
- Numbers per arm, from code: stories in which a thing or the scenery speaks; their share of all spoken lines; in
  stories with at least one character, the characters' share of the spoken lines and the stories in which a
  character on stage has no line while a thing has one ("takes the characters' place"); stories whose first speaker
  or most-speaking figure is a thing though a character is there; noise lines found by check (b); scenery raised
  per story and how often it starts away from its spot in the background; scene figures that leave their screen;
  valid stories; repairs; in `roles-optout`, lines said by the tagged figure (must be 0 after the narrator
  fallback) and how many needed the repair or the fallback.
- A blind critic reads the 16 before/after pairs (order hidden, told nothing of the change; the blind panel's
  brief `prompts/pair.md`).
- Decision rule: the change is kept as written unless valid stories fall, or things take the characters' place in
  more than 3 of 16 after-stories and the critic prefers "before" in 10 or more pairs; then the sheet wording is
  revised once within the budget and the result goes to the owner.
- Paths: `test/eval/story_quality/` (with `budget.json`), `docs/evaluations/story-quality.md` (a section "Figure
  roles" and the ledger rows), stories and inputs of set M only.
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
- The new ADR (Decision 14) and ADR-0015's closing amendment; `docs/architecture/adr/index.md`;
- `docs/glossary.md`: the vocabulary of this plan as rows ("Role: main actor / scene figure / scenery" with the
  German labels T1 settled, "Raise", "Can't speak / Can't make any noise") and every row that names the old words
  or "makes sounds" (Figure, Default role, Placed figure, Assessment, Analyse, Stage set from the AI's results,
  Drawn cloud, Add scene, Background of a scene, Balance sizes);
- `docs/modules/stories.md` (stage set format 2, the raised slot with this plan's diagram without its markings,
  the maker's review, `stories.sqlite` 5), `docs/modules/drawings.md` (database 14, scan record and format 4,
  sample drawing format 3), `docs/modules/theater.md` (the show), `docs/modules/resources.md` (ability tags);
  `docs/effects-catalog.md` ("Tags that matter for staging": the two ids; "Prop-like capabilities": scenery raised
  by the story); `docs/architecture/architecture.md` §8 if it names the roles;
- FIRST_DRAFT.md, dated 2026-12-30: the vocabulary, the owner's four answers and "backwards compatibility is
  irrelevant until release" with what it means here (Decision 3);
- `TASKS.md`: the line ticked and linked; the note for developers' devices (clear the app's storage once); the
  owner's device checks (a story with a raised house on the low-end tablet, the three tiles and two chips on a
  phone and a tablet); two follow-ups: before the release, collapse both databases' step chains to one baseline
  (the steps before the reset can carry no data any more), and the scan's role question in the new vocabulary with
  a scan evaluation; `docs/log.md`; then `document-with-okf` as the impact check.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → conformant.

### T11 — Delivery
- Local gates, `/code-review` at medium effort with confirmed findings fixed, the pull request (`pr-summary`,
  links in the head-commit form; it names Decision 3 and the "clear the app's storage once" note), CI green, merge
  with a merge commit, the branch deleted, `main` pulled; the `Done` line.

## Verification

- Local gates (CLAUDE.md "Build & test"): format, `flutter analyze`, `flutter test`, `check_boundaries.py`,
  `check_spdx.py`, `check_licenses.sh`, the docs validator.
- Runtime evidence the mocks cannot give: the drift schema tests on real snapshots, with the reset from an older
  database (T4, T5); the real `FlatImages` paint (T5); the Android device jobs (T9); the live check (T8).
- Deferred to the owner: the low-end tablet's first show of a story with a raised figure; the screens on a phone
  and a tablet; T8's pairs if the decision rule sends them to him.

## Authority

- Edits to the paths named in the tasks, adjacent tests, generated drift files, the committed sample packs, the
  test pack and fixtures (made-up drawings only: no real drawing or anything made from one).
- Approved extensions: **up to 0.60 USD** of the "Story quality" batch's budget for T8 through the evaluation key
  (text only, made-up set M, `data_collection: "deny"`; Decision 15); branch `feat/figure-roles`, commits, push,
  one pull request and its merge as in CLAUDE.md "Batch pipeline".
- No migrations (Decision 3), as CLAUDE.md's hard rule asks until the public release (PR #281); this plan changes
  no story or `.story` format.
- No new dependency, no install, no repository setting, no edit to CLAUDE.md.
- **Stops for the owner:** a role or chip wording he rejects (T1); the offline pack rebuild changing an image or
  needing a paid request (T4); T8's decision rule failing after its one revision.
- Blocking questions: none.

## Questions for the owner

None open. Revision 1's four questions are answered ("The owner's answers").

## Scope statement (for the approval message)

**Covers:** the three roles main actor, scene figure and scenery in place of fixed / movable / actor in the
library, the scan review and the stage set editor, with the vocabulary in the glossary; the two opt-out chips in
place of the switch and of the scan's question; the bumped formats with a reset of both databases, the rebuilt
sample packs, test pack and fixtures; a story's scene drawn without the scenery it puts on stage, with the review's
background question removed; the writer's sheets, the "can't speak" rule and the check for a noise written as a
line; the stage set's own show; the live check on set M (up to 0.60 USD); tests at phone and tablet sizes and on
Android devices; the ADR and the docs.

**Leaves out:** every migration and conversion of old data (devices with old data start empty and are cleared
once); any story format change (v7 and v8 are untouched); rewording the scan's role question; a chip "always in
the background"; figure sounds as such; the new look of these screens (plans 10 to 12 of "Themes & design");
removing the databases' older migration steps; re-running earlier story rounds on the new roles (plan final-round
reads them); any edit to CLAUDE.md's hard rule.

## Architecture check (`isaqb-software-architect`, planning mode; revision 1 on 2026-12-29, what changed on 2026-12-30)

| # | Finding | Severity | In the plan |
| --- | --- | --- | --- |
| A1 | **Data ownership holds.** The default role stays `drawings`' data, the placed role `stories/stage_sets`' data, copied once (ADR-0015). The raise is no third owner: it is read from the script at play time | none | Decision 2 |
| A2 | **A public type changes incompatibly** (`StageRole`, `DefaultRole`, `PlacedFigure.makesSounds`, `Figure.makesSounds`; used by `stories`, `theater`, `editor` through the barrels). CLAUDE.md asks to stop and ask: the plan's approval is that answer; every reader is listed | medium | "Other readers of the role", T2 |
| A3 | **One flat image per screen cannot serve two scenes.** `storeFlat` deletes the slot's previous image, so two scenes of one story with different raised figures would delete each other's image while the script still names it | high | raised slots with `used_at` and a cap (Decision 12, T5) |
| A4 | **The "which figures does a scene use" rule lives too high.** It is in `writing`; `library` resolves screens and may not use `writing` | medium | moved to `script` as `sceneFigures` (T5) |
| A5 | **Repaint cost on slow devices.** Seconds per image on a low-end tablet, once per screen and raised set, before a show, not during it; ADR-0037 is not the lever (it scales raster work in a running show). Playing all scenery as layers instead was rejected: up to 24 sprites a screen through the light and shadow passes | medium | "Cost"; stored slots; measured in T5 and T9; a device check |
| A6 | **The ability tags need one owner.** Two modules read them; a copy in each would drift | low | `resources/domain/ability_tags.dart` (ADR-0020's admission rule: identical for two kinds of resources) |
| A7 | **Reserved ids inside the family's free tags** can collide with a tag a family typed. The ids use the `category:word` shape the descriptive tags have; a family typing exactly `cannot:speak` means it | low | accepted; the chips are the only way the UI writes them |
| A8 | **An ADR is needed**; ADR-0015 already carries six amendments and notes, and two of them are reversed here | medium | Decision 14, T10 |
| A9 | **Module sizes:** `stories/writing` is past its mark (9,124 of 9,000) before this plan; this plan removes more there than it adds, and must report the count | low | T7 |
| A10 | **Strict readers.** The stage set and sample pack codecs reject unknown keys and enum values (older than ADR-0026). The plan keeps them strict; opening them to unknown roles is a separate decision | low | not in scope; noted for the extensibility spike |
| A11 | **(revision 2) Two owners drop their data independently.** `stories` refers to `drawings`' figures by id (ADR-0004); a reset of one alone would leave stage sets and stories pointing at nothing. Both databases are bumped by this one change, so they reset on the same start; no cross-module reset call and no shell code that knows the modules' files is needed | medium | Decision 3; both steps land in one pull request (T4, T5) |
| A12 | **(revision 2) The reset leaves leftovers outside the databases:** sprite, plate and flat image files, recordings of dropped stories, and the sample install memory, which keeps the samples from coming back. An in-app clean-up would need each module to expose a wipe, for developers' devices only | low | not built; "clear the app's storage once" (the table's note, T10, T11) |
| A13 | **(revision 2) Dead migration steps.** After a reset at 14 and 5, the steps before them can carry no data, but drift's step chain and its schema tests still need them to compile. Removing them is a mechanical change of its own | low | a follow-up in `TASKS.md` (T10) |
| A14 | **(revision 2) A hard rule is set aside** (persisted formats migrate). It is the owner's word, bounded to the formats of this plan; the story and `.story` formats, the contract of ADR-0003, are untouched. The ADR must record it so the rule's return at release is not forgotten | medium | Decisions 3 and 14 |
| A15 | **(revision 2) One word for two things.** "Kulisse" is the stage set in the German UI and the glossary; using it for the role scenery would give one term two meanings in one context | medium | "Vocabulary", T1, the glossary rows of T10 |
| A16 | **(revision 2) A retired key in recorded answers.** The scan record's reader keeps keys it does not know (ADR-0026); `makesSounds` in a recorded answer would otherwise travel into rebuilt packs as an unknown key | low | the response reader ignores it by name ("Stored formats") |

## Review

Revision 1 — self-review (stranger test) done; written for the owner's approval with Questions 1 to 4 and their
defaults.

Revision 2 — rebased onto `main` at `517fafdf`; every path, version and size number re-checked against it
(`play_prompts.dart`, `line_references.dart`, `backdrop_import.dart`, `cut_assist.dart` and `find_parts_screen.dart`
sit elsewhere than revision 1 said; sample drawing format 2 → 3 and pack 3 → 4 after PR #274; the playbill's
`ProgressPlayed.speaker` after PR #275); self-review (stranger test) done; the architecture check repeated for what
changed (A11 to A16). Approved by the owner 2026-12-30 with the answers to revision 1's questions.
