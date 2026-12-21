---
type: Evaluation
title: "Architecture review of the M4 batch \"One-tap story\""
description: "Review of what the batch 'One-tap story' (PRs #151 chain-use-cases, #153 one-tap-story, #154 screen-hints, #155 story-types-b-c, #156 versions-and-translation, #157 mouths, #158 ask-the-ai-again, #160 modifiers-round-2) changed: the use case rule of the ADR-0002 amendment as built (the scan chain, stage set from pictures, the one-tap orchestrator), ADR-0026's robustness rules as implemented (open marks, JsonExtras, OpaqueStep, newer documents read-only, basedOn), the new records (story format v4, parts format 2, description v3, figure_assessments at drawings.sqlite schema 12), the arrow drawings → audio and the part audio/hints, the library trip wiring in lib/app, appOverrides() completeness, docs against code, sizes (stories/writing 5,439 → 9,271 lines, past the D9 mark), the CI settle hook as infrastructure, the status of the previous review's findings D1–D9 and the prerequisites of 'Lighting & looks', the extensibility spike, .story sharing and easy AI access; 8 findings (3 medium, 5 low) with evidence, a proposed fix and its placement."
tags: [evaluation, architecture, review, stories, drawings, audio, editor, theater, ai_access, resources, robustness, use-cases, one-tap-story, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T14:00:00Z }
---

# Architecture review of the M4 batch "One-tap story"
Status: review done 2026-12-21 on `main` at 4f1e190 (plans 1–8 merged, the close-out PR #161 included), with the
`isaqb-software-architect` lens. It reports findings only; which of them go into `TASKS.md` or into the plans of the
next batch is the owner's call. The owner decided on 2026-12-21: all findings as recommended, sooner where it has
minimal drawbacks (see [The owner's decisions](#the-owners-decisions-2026-12-21)).
Scope: `git diff fe5f95c..4f1e190` for the batch's PRs #151 chain-use-cases, #153 one-tap-story, #154 screen-hints,
#155 story-types-b-c, #156 versions-and-translation, #157 mouths, #158 ask-the-ai-again and #160 modifiers-round-2
(plans `docs/plans/m4-one-tap-story-*`); [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md), the
amendments of [ADR-0002](../architecture/adr/0002-module-layout.md) (use cases, `drawings → audio`),
[ADR-0017](../architecture/adr/0017-ai-scan.md) (three), [ADR-0018](../architecture/adr/0018-parts-of-stories.md)
(two), [ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md),
[ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md),
[ADR-0022](../architecture/adr/0022-story-script-format-v2.md) ("v4") and the notes on ADR-0006, ADR-0015, ADR-0016 and
ADR-0023; the module pages, [architecture.md](../architecture/architecture.md), `architecture-rules.json` and
`CLAUDE.md` "Project specifics". The range also holds the single plans merged alongside (device-tests-build-once, the
free scan model, easy AI access and easy AI access rules spikes); they changed no app structure apart from the test
driver's restart handling.

Context taken as decided (not re-proposed): the use case rule and the arrow `drawings → audio` (ADR-0002 amendment,
owner 2026-12-20); ADR-0026 as the owner's rule for the whole app, including "an edit of a newer story becomes a new
story in its chain"; `SystemMark` stays in `resources` (ADR-0020 amendment, D7's move withdrawn); "Lighting & looks"
takes format v5 and its plans 2, 3 and 6 are revised before it runs (`TASKS.md`); D3 moves into the easy AI access batch
([easy AI access](easy-ai-access.md), owner's answers of 2026-12-20).

## Summary
The batch did what the previous review asked for and kept the structure intact. The photo-to-story chain is code
without screens: four use cases in `drawings` (`StraightenPhoto`, `AnalyzeDrawing`, `FigureProposals`, the composed
`FindFigures`, plus `FindParts` and `ReassessFigure`), `StageSetFromPictures` in `stories/stage_sets` and the
orchestrator `OneTapStory` in `stories/writing`, with one consent and cost question for two slots. The spoken hints
came as the part `audio/hints` with a sound focus in `playback`; `drawings` takes nothing from `audio` but
`ScreenHint`. ADR-0026 is built where the plan said: the story format v4 keeps unknown keys at every level
(`JsonExtras`, with value equality), unknown steps (`OpaqueStep`, valid, kept, skipped on stage), open marks, and never
rewrites a row a newer app wrote; the parts record v2, the description v3 and the new assessment record follow the same
rule. The boundary check reports 0 violations across seven modules and 18 enforced parts (5 in `audio`, 6 in
`drawings`, 4 in `stories`, 3 in `theater`). Seven of the nine "Story writing" findings are fixed (D1, D2, D5, D6, D8
done; C9 measured and closed), D3, D4 and D7's update rule stay placed.

What needs attention is concentrated in `stories/writing` and in one data path of `drawings`. **`writing` passed the
D9 mark** (9,271 lines, +70 % in one batch) and "Lighting & looks" plan 6 adds the writer's looks there next (E1, the
owner's decision). **"Write a story" is still a controller process** in the maker and the one-tap use case copies it;
the copies already drifted once (E2). **A review save drops each kept figure's parts record**, because every
figure-keyed table has to be restored by hand and this one isn't; that loses a paid AI answer and a newer version's
record, against ADR-0026 and the never-drop rule (E3). The rest is small: a second copy of the send-retry-repair loop
(the translator) while D3 waits for the easy AI access batch (E4), 16 of 25 integration tests start the app without
`appOverrides()` (E5), the library's trip form puts a product rule into `lib/app` (E6), docs drift (E7) and the sizes
to watch (E8).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| E1 | medium | `stories/writing` holds 9,271 lines (maker, one tap, one idea, translation, the LLM formats, library candidates), past D9's mark of 8,000; "Lighting & looks" plan 6 adds the writer's looks there | XS (decision), S (split) | The owner's decision now; the split as one single plan before "Lighting & looks" plan 6 (with E2) |
| E2 | medium | "Write a story" (request → writer → sources → draft → save, the change round) runs in `StoryMakerController` (`presentation/`); `OneTapStory._writeBuilt` copies it in `domain/`, and the sources rule already needed a separate fix in the maker (560c248) | S | With E1, before "Lighting & looks" plan 6 (which changes the writer) |
| E3 | medium | A review save (`saveFigures`) replaces a drawing's figure rows; the cascade deletes the kept figures' `figure_part_analyses` rows; tags, metadata and assessments are each restored by hand, the parts record isn't (the known follow-up in `TASKS.md`) | XS (restore + guard test), S (in-place save) | The restore and a guard test now or with "Lighting & looks" plan 2 (scan record v3 changes `drawings.sqlite`); the in-place save there |
| E4 | low | The translator (`OpenRouterStoryTranslator`) is a second copy of the writer's send-retry-repair loop; D3's bullets in `TASKS.md` still sit under the postponed free-models line, while the spike moved D3 into the easy AI access batch | XS (placement) | `TASKS.md` now; the merge in the easy AI access batch's first plan |
| E5 | low | `appOverrides()` says every integration test applies it; 16 of 25 test files pump `KritzelTheaterApp` in a plain `ProviderScope`, so they run an app whose ports are unwired | XS | A small PR now, or the next plan that adds an integration test |
| E6 | low | The library's trip form (`LibraryTripCollector`, which doors are hidden) lives in `lib/app/library_home_screen.dart` (142 → 335 lines); the composition root starts to hold product rules | XS | When the trip next changes, or the M5 design work on the library |
| E7 | low | Docs drift: §11 sizes (`writing` 6,960, `audio` "four parts"), §5's `drawings` data without assessment records, the `stories` table comment on `format_version`, `CLAUDE.md` without `DEVICE_SETTLE`, a "Script format v4" line in `TASKS.md` for the v5 plan | XS | A docs pass with this report's follow-up or with E1 |
| E8 | low | Sizes to watch: `drawings` +15 % (`ai_scan` 3,813 → 5,787), the barrel 108 → 131 names, `story_storage_codec.dart` (1,222) now the largest file, `figure_fields.dart` 1,008 | XS (rules) | The revision of "Lighting & looks" plans 2 and 3 |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## The owner's decisions (2026-12-21)
> "E1–E8 -> fix everything as recommended, but rather sooner than later, if it can be done with minimal drawbacks.
> let's try to no carry around old baggage for too long anymore."

Placed as follows (two single plans before "Lighting & looks", one after the other):
- **E3, E4, E5, E6, E7 and the records of E8:** single plan
  [review-fixes-one-tap-story](../plans/m4-single-review-fixes-one-tap-story.md). Pulled forward under "sooner":
  E3's in-place save (`drawings.sqlite` schema 13, an explicit save order; recommended for "Lighting & looks" plan 2)
  replaces the restore, and E6's move of the trip's rules into `stories/writing` (recommended for the trip's next
  change) is done now. E4 moves D3's points in `TASKS.md`; the merge of both repair loops stays in the easy AI access
  batch's first plan. E8's rules are lines for the revision of "Lighting & looks" in `TASKS.md`.
- **E1 and E2:** the next single plan, planned after review-fixes-one-tap-story merges: one `WriteStory` use case in
  `writing/domain`, then the enforced part `one_tap` above `writing` (the recommended option), no behaviour change,
  before "Lighting & looks" plan 6.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 7 modules, 5 parts in `audio`, 6 in `drawings`, 4 in
  `stories`, 3 in `theater`; `--self-test` passes (with the new cases for `material_ui`, `record`, `audioplayers` and
  `url_launcher`). Docs validator: conformant, the 2 known warnings. `flutter test test/architecture
  test/app/app_overrides_test.dart`: 22 tests pass (the two wiring test files of the last review were folded into
  `app_overrides_test.dart`).
- `architecture-rules.json`: `drawings: [ai_access, audio, resources]`; `parts.audio` `playback` (bottom),
  `dictation → playback`, `voices → playback`, `recordings → playback, hints`, `hints → voices, playback`;
  `domainForbidden` extended by `material_ui|record|audioplayers|url_launcher` (D8).
- Hand-written lines in `lib/features` (no `*.g.dart`, no `*.steps.dart`; the close-out's 24,177 for `stories`
  counts the drift steps file), before → after (65,601 → 76,131, +16 %):

| Module | domain | data | presentation | total (files) |
| --- | --- | --- | --- | --- |
| `stories` | 5,475 → 8,042 | 5,011 → 5,665 | 7,081 → 9,432 | 17,931 → 23,581 (85 → 114) |
| `drawings` | 6,591 → 8,213 | 9,041 → 10,191 | 9,173 → 10,207 | 25,133 → 29,010 (122 → 141) |
| `theater` | 2,025 → 2,065 | 55 | 8,488 → 8,696 | 10,652 → 10,902 (54) |
| `audio` | 888 → 1,194 | 3,361 → 3,422 | 2,286 → 2,591 | 6,690 → 7,392 (52 → 62) |
| `ai_access` | 1,135 | 854 | 1,406 → 1,434 | 3,436 → 3,464 (30) |
| `editor` | 73 | – | 1,167 → 1,133 | 1,255 → 1,221 (6) |
| `resources` | 473 → 524 | – | – | 504 → 561 (7) |

- By part: `stories` `writing` 5,439 → 9,271, `stage_sets` 7,736 → 8,303, `library` 2,790 → 3,489, `script`
  1,864 → 2,407; `drawings` `library` 10,552 → 11,351, `review` 6,913 → 7,121, `ai_scan` 3,813 → 5,787, `scanning`
  1,730 → 2,535, `library_tabs` 1,556 → 1,626, `rendering` 449; `audio` `voices` 3,785, `recordings` 1,831, `dictation`
  832, `playback` 206 → 285, `hints` 581 (new); `theater` `effects` 4,774, `stage` 4,587 → 4,829, `performance` 1,268.
  `lib/app` 1,475 → 1,715 (`library_home_screen.dart` 142 → 335, `app_overrides.dart`, `library_trip_wiring.dart`,
  `sound_and_speech_screen.dart` new), `lib/core` 1,182 → 1,203.
- `stories/writing` by layer: `domain` 3,056, `data` 2,239 (`data/llm` 1,420), `presentation` 3,858; by flow: the maker
  and review about 3,300 (`story_maker_screen.dart` 613 → 797, `story_maker_controller.dart` 583 → 647,
  `story_review_screen.dart` 655), one tap and one idea about 1,820 (`one_tap_story_use_case.dart` 577,
  `one_tap_screen.dart` 576, `one_tap_controller.dart` 251, `one_tap_session.dart` 147, `create_story_screen.dart`
  230), translation about 700, library candidates and material about 530.
- Largest files: `stories/library/data/story_storage_codec.dart` 1,222 (1,065), `theater/stage/presentation/theater_game.dart`
  1,144 (1,132), `stories/stage_sets/presentation/stage_set_editor_screen.dart` 1,078 (1,529, split into panels),
  `drawings/review/data/imaging/opencv_figure_cutter.dart` 1,050, `drawings/ai_scan/presentation/figure_fields.dart`
  1,008 (875), `drawings/review/domain/review.dart` 957; `figure_component.dart` 650 → 810 (the mouths, as D9 asked).
- Barrel width (names exported with `show`): `drawings` 108 → 131 (the `FindFigures` port and its 14 progress and end
  types, `StraightenOutcome`, `findFiguresIn`, `askPaperCorners`, `fixedTagWordLabels`, `FigureEntry`), `stories`
  63 → 69 (plus `script` whole), `audio` 51 → 59, `ai_access` 36, `resources` 20, `theater` 19, `editor` 2.
- Use cases (`…_use_case.dart`): 10 (none before): `drawings` 6, `stories` 3, `audio` 1.
- Persisted formats: story storage format v4 (`story.v4.schema.json` without `additionalProperties: false`, fixtures
  `test/fixtures/stories/v4/` good and bad, migration v3 → v4 changes only the version); `stories.sqlite` schema 4
  unchanged; `drawings.sqlite` schema 11 → 12 (`figure_assessments`, additive, migration test "v11 → v12"); parts format
  2, parts record v2, figure description v3 (each migrated, unknown keys kept, newer read-only); assessment record v1;
  `audio.sqlite` unchanged; new device preferences `audio.hints.on`/`audio.hints.heard`, the create-story choice, the
  "With the AI" switch.
- New dependencies: none in the app (`flutter_driver`, SDK, as a dev dependency for the test driver).

## Findings

### E1 (medium): `stories/writing` passed the D9 mark
**Evidence.**
- The last review set the mark: "Revisit `stories` when `writing` passes about 8,000 lines" (D9, accepted by the owner;
  architecture §11). `writing` holds 9,271 lines in 33 files (5,439 before the batch); `stories` holds 23,581, the
  largest module after `drawings`. The close-out handed the question to this review (`TASKS.md`, "Revisit `stories`
  (D9)").
- `writing` now holds five things with different reasons to change: the maker and its review (the family builds a
  story step by step), "One picture, one tap" and "One idea, one tap" with the "Create a story" chooser (a run without
  steps), translation (a second AI port, `StoryTranslator`, with its own LLM format), the library candidates and story
  material (what the writer may take from the library), and the LLM formats (`data/llm`, 1,420 lines).
- D9's rule held where it was applied: the one-tap flow has its own session (`one_tap_session.dart`) and controller;
  the maker grew only by the builder's own changes (the library switch and the trip, plan story-types-b-c, Decision 10).
- Next: "Lighting & looks" plan 6 (the writer stages looks and lights) changes the request, the LLM format and the
  instructions in `writing`; the planned `sharing` part is still to come. The part map allows `writing → script,
  library, stage_sets` only, so a split along the flows needs a new part entry.

**Proposal.** The owner decides one of three, all without a new module and without a new module arrow:
- **Recommended: a part `one_tap` above `writing`** (`one_tap → writing, library, stage_sets, script`): the chooser,
  `OneTapSession`, `OneTapStory`, `OneTapController`, `OneTapScreen` (about 1,800 lines) move; they call `writing`
  through E2's use case and its ports. `writing` keeps the writer (port, request, LLM formats, modifiers), the maker,
  the review and translation (about 7,450 lines). One entry in `parts.stories`, the level-2 diagram, `CLAUDE.md`'s parts
  line, an ADR-0018 amendment. Size S, no behaviour change.
- **Alternative: a sub-folder only** (`writing/one_tap/`), no enforced boundary: cheaper, but the boundary check
  doesn't see the seam.
- **Alternative: no split now**, a new mark (about 11,000 lines, or when `sharing` starts).
Placement: the decision now; the split as one single plan between this review and "Lighting & looks" plan 6, together
with E2, so the revision of plan 6 is written against the new layout.

### E2 (medium): "Write a story" is still a controller process, and the one-tap use case copies it
**Evidence.**
- ADR-0002's amendment names "write a story" as a process that becomes a use case, "applied … by every plan that
  touches a process". `StoryMakerController` (`writing/presentation/story_maker_controller.dart`, 647 lines) builds the
  request, calls `ScriptAuthor.write` and `change`, collects the story's sources (`_withUsed`: the pictures, the stage
  sets' drawings and those of the library candidates the writer used), makes the draft (`draftOf`) and saves it
  (`_keep`, `_applyChange`, `_save`, `makeNewVersion`), and handles a story that arrives after the family stopped
  waiting. Plans story-types-b-c and versions-and-translation changed this process and left it in the controller.
- `OneTapStory._writeBuilt` (`writing/domain/one_tap_story_use_case.dart:520-576`) does the same chain in `domain/`:
  request, `_author.write`, sources with `usedOptional`, `draftOf`, `_library.save`.
- The two already drifted: commit 560c248 ("add the drawings of library things a change round casts") had to fix the
  sources rule in the maker's change round after the one-tap path had it; the maker's write and change round use
  `_withUsed`, the one-tap path inlines the same rule.
- A third caller is coming: "Lighting & looks" plan 6 changes what the writer is sent and kept for both paths.

**Proposal.** A use case `WriteStory` in `writing/domain` (`write_story_use_case.dart`): `write(brief, request) →
Written | WriteFailed` (the draft stored, its sources computed once with `usedOptional`, a late story kept as a
draft), `change(story, changes) → Changed | …` (the change round and its merge), and `newVersionOf`'s save. The maker's
controller keeps the screen state (inputs, busy, problem, the generation counter); `OneTapStory` calls the same use
case. One test file for the sources rule. Size S. Placement: with E1, before "Lighting & looks" plan 6.

### E3 (medium): a review save drops each kept figure's parts record
**Evidence.**
- `DriftDrawingLibrary.saveFigures` (`drawings/library/data/drift_drawing_library.dart:300-330`) calls
  `saveCutOuts`, which deletes and re-inserts the drawing's figure rows "so row order follows the drafts"
  (`library_access.dart:175-176`). Four tables reference `Figures` with `onDelete: cascade` (`drawings_database.dart`:
  `figure_tags`, `figure_metadata_entries`, `figure_part_analyses`, `figure_assessments`). Tags come back through the
  saved `Figure`, the metadata through `_metadata.figureRows` and `insertFigureMetadata`, the assessments through
  `_assessments.rowsOf` and `restore` (added by plan ask-the-ai-again). The parts record has no such step, so every
  review save loses the kept figures' `figure_part_analyses` rows.
- What is lost: the AI's parts answer as stored (with its extras and the mouth's raw values), the undo of "Find parts"
  and, for a record a newer app wrote, the newer version (ADR-0026, rule 2: "never rewritten"). The parts and the mouth
  themselves survive in the description v3. The owner's rule "AI output is never cut or dropped" (2026-12-15) covers
  the stored answer.
- The code review of ask-the-ai-again found it; `TASKS.md` keeps it as a follow-up without a placement ("Keep a
  figure's parts record across a review save").
- Structural cause: every new figure-keyed table needs a hand-written restore in `saveFigures`, and nothing checks
  that one was added. "Lighting & looks" plan 2 adds the scan record v3 in the same database.

**Proposal.**
- **Now (XS):** restore the kept figures' parts records in `saveFigures` like the assessments (drop one on purpose only
  where the plan decides a changed cut makes it wrong, and then keep a newer version's record anyway), and add a guard
  test that reads the `references(Figures …)` tables from `drawings_database.dart` and fails unless a review save of a
  kept figure keeps a row in each (the pattern of `drawings_tables_test.dart`).
- **Later (S), with "Lighting & looks" plan 2:** make the review save update kept figure rows in place (an explicit
  order column instead of the delete-and-insert, schema 13 with the scan record v3's migration), so the cascade reaches
  only the removed figures and no restore list is needed.
Placement: the restore and the test as a small PR now or as the first task of "Lighting & looks" plan 2; the in-place
save in plan 2.

### E4 (low): a second copy of the send-retry-repair loop while D3 waits
**Evidence.** `OpenRouterStoryTranslator` (`writing/data/openrouter_story_translator.dart:13-102`) has its own loop:
one retry on `AiInvalidOutput`, one repair round, "at most three sends per tap", its own send counter; the writer's
adapter (`openrouter_script_author.dart:84-122`) has the same. The scan, parts, drawing parts and assessment requests
have none. D3 predicted this ("each consumer … would otherwise add its own repair loop"). The free-models plan that held
D3 was postponed until a free model passes (`TASKS.md`), the easy AI access spike moved D3 into its batch's first plan
([easy AI access](easy-ai-access.md), "Plan lines", 1), but `TASKS.md` still lists D3's five bullets under the
postponed free-models line.

**Proposal.** Move D3's bullets in `TASKS.md` to the easy AI access batch line (its first plan), and name both loops
(writer, translator) as the code the gateway's check-and-repair replaces. No code change before. Size XS.

### E5 (low): most integration tests start the app without its wiring
**Evidence.** `appOverrides()` (`lib/app/app_overrides.dart`) says it is "applied by `lib/main.dart`'s scope and by
every integration test that starts the app". 16 of the 25 integration test files that pump `KritzelTheaterApp` do so
in a plain `ProviderScope` or with their own overrides only (e.g. `integration_test/app_test.dart:34`,
`scan_test.dart:68-73`, `review_test.dart`, `ask_the_ai_again_test.dart`); `integration_test/support/library_story.dart`
applies it for the story tests. Since D6 the unwired ports refuse (a delete stops, a stage throws), so these tests run
an app that differs from the shipped one wherever a screen reaches a port; they pass today because they don't reach
one, and a later screen change would fail them for the wrong reason or hide a missing wiring.

**Proposal.** One helper in `integration_test/support` (`pumpKritzelApp(tester, {overrides})`, always with
`appOverrides()` first), used by every file that starts the app, and a guard test in `test/architecture` that fails when
an integration test pumps `KritzelTheaterApp` without it. Size XS. Placement: a small PR now, or the next plan that adds
an integration test ("Lighting & looks" plan 4).

### E6 (low): the library's trip form puts a product rule into the composition root
**Evidence.** The trip wiring itself is sound: `writing` defines the door (`VisitLibrary`, `visitLibraryProvider`,
default `null`, so an unwired app offers no trip), `lib/app/library_trip_wiring.dart` wires it to `visitLibrary`,
`appOverrides()` includes it and `app_overrides_test.dart` checks it; the library tabs don't know the writer
(ADR-0018 amendment). But `lib/app/library_home_screen.dart` grew from 142 to 335 lines and now decides the trip's
behaviour: what is collected and in which order (`LibraryTripCollector`, each id once), which doors the trip hides
("Create a story", the Images tab's "Make a story"), and the snack bar. `lib/app` is "shell, settings hub, wiring"
(ADR-0002); its screens (home, library home, settings, "Sound and speech", samples) are 1,715 lines.

**Proposal.** No move now. Two rules: the trip's collecting rule goes next to `LibraryTrip` in `writing` (the module
that owns the trip) when the trip next changes; the library home stays a composition of the modules' tabs, and a third
mode or more state there moves it into a module (with the M5 design work on the library). Size XS.

### E7 (low): docs drift
**Evidence.**
- Architecture §11: "After plan one-tap-story `writing` holds about 6,960 lines" (now 9,271); `stories` "about 18,440"
  (23,581); `drawings` "about 25,450" with `ai_scan` 3,880 (29,010, `ai_scan` 5,787); `audio` "about 6,690 lines in four
  enforced parts" (7,392 in five, `hints` new).
- Architecture §5, `drawings` row: its data lists "AI scan records and parts records" but not the assessment records
  (`figure_assessments`, schema 12).
- `stories/stage_sets/data/stories_database.dart:88-91` says a story is "written in version `format_version`" (the
  document's version), while `drift_story_library.dart:23-26` and ADR-0022's "v4" amendment say the column is the
  version of the app that wrote the row; the code follows the latter (`_write` stores `storyFormatVersion`, the document
  keeps the newer version). The save's "copy" decision depends on that meaning.
- `CLAUDE.md` "Platform tests" describes the runner's retries and `RESTART_RETRIES` but not `DEVICE_SETTLE` and
  `android_settle.sh` (architecture §11 does).
- `TASKS.md`, "Lighting & looks": the plan line "Script format v4 with migration" (the batch line above it says the
  format becomes v5).

**Proposal.** One docs pass (§11, §5, the table comment, `CLAUDE.md`, the `TASKS.md` line). Size XS. Placement: the
follow-up of this report, or with E1's plan.

### E8 (low): sizes to watch
**Evidence.** `drawings` grew 15 % (29,010 lines): `ai_scan` +52 % (5,787) with three AI requests (the scan, parts per
figure and per drawing, the assessment) and their runs, `library` (11,351) holds every AI record's codec (scan, parts,
assessment, description), the barrel exports 131 names. `story_storage_codec.dart` (1,222 lines) is now the largest file
and "Lighting & looks" plan 3 adds v5's steps to it; `figure_fields.dart` (1,008) gained the assessment action and plan 2
of "Lighting & looks" adds the `light` and `glow` categories to the AI results. `theater_game.dart` stayed (1,144, +12),
as D9 asked.

**Proposal.** No split now. Three rules for the revision of "Lighting & looks": plan 3 splits the story codec into its
reader and writer files (one per direction, the v5 steps in the reader's step table) when it adds v5; plan 2 adds the
new categories as their own widget file, not to `figure_fields.dart`; `ai_scan` is revisited as a part of its own data
when it gets a fourth record. Size XS.

## Status of the previous review's findings (D1–D9) and older open ones

| Id | Status | Evidence |
| --- | --- | --- |
| D1 | fixed | `StraightenPhoto`, `AnalyzeDrawing`, `FigureProposals` and the composed `FindFigures` (exported) in `drawings`, `StageSetFromPictures` in `stories/stage_sets`, the orchestrator `OneTapStory` in `stories/writing`; screens and runs call them; ADR-0017 and ADR-0015 amended. The maker's write process stays in its controller (E2) |
| D2 | fixed | ADR-0002 amendment, `drawings: [ai_access, audio, resources]`, used only for `ScreenHint` (6 files); the part `audio/hints`; the settings hub's "Sound and speech" page in `lib/app` composes the voices section, the dictation card and the hint card, so `voices → playback` only |
| D3 | placed, grew | Moved into the easy AI access batch by the spike; the translator is a second copy of the loop; `TASKS.md` still lists it under the postponed free-models line (E4) |
| D4 | placed | Unchanged: one delivery path before LaMa and the beta (`TASKS.md`) |
| D5 | fixed | `Unchanged` as the third `EditResult`; value equality of `StagePoint`, `Placement`, `Backdrop`, `Fill`, `BackdropItem` (extras included); the editor applies results only (ADR-0023 note) |
| D6 | fixed, one gap | `appOverrides()` in `lib/app`, used by `main.dart`; `app_overrides_test.dart` checks every port provider and the fail-safe defaults (`UnwiredResourceUsage` throws); 16 integration test files still start the app without it (E5) |
| D7 | half | `SystemMark` stays in `resources` (ADR-0020 amendment, the move withdrawn); the sample update rule is placed with the samples' v5 rewrite |
| D8 | fixed, drifted again | `domainForbidden` and its self-test, §4 (`ScriptAuthor` exists), `CLAUDE.md`'s parts line; §11 and a few lines drifted again (E7) |
| D9 | applied, mark passed | The one-tap flow has its own session and controller; the stage set editor screen split into panels (1,529 → 1,078); the mouths went into `figure_component.dart`; `writing` passed 8,000 (E1) |
| C3 | half | As D4 |
| C9 | fixed | Measured in plan one-tap-story (300 stage sets, 300 stories: every question under 26 ms on the host), no `stage_set_uses` index needed |
| B12 | placed | With D3 |
| A13 | placed | Offline batch, unchanged |

## ADR-0026 as built
- **Story format v4** (`stories/library/data/story_storage_codec.dart`, `stories/script/domain/json_extras.dart`,
  `timeline_step.dart`): every object the codec reads keeps unknown keys in a frozen `JsonExtras` with value equality;
  an unknown step type is an `OpaqueStep` (valid for `validateScript`, counted in the editor, skipped by
  `timeline_runner.dart` and `theater_game.dart`, never sent to the writer, its names counted as uses in
  `story_uses.dart`); an unknown mood or style plays as the default and is written back; documents of versions 1–3 are
  read as strictly as before. Matches the decision.
- **Open marks:** `SystemMark` is a well-formed word (pattern, 40 characters, 16 marks); `draft` and `sample` are the
  shared known marks, the ways a story was made (`made-from-picture`, `made-from-picks`, `made-from-idea`,
  `with-library-things`) are constants in `stories/library/domain/story_marks.dart`; `keptBy` keeps unknown marks
  through "Write again" and "Make a new story from this". No format change for a new mark.
- **Newer documents read-only:** `decodeStory` reads a newer version as far as it understands it
  (`Story.newerFormatVersion`); `DriftStoryLibrary.save` never rewrites a row whose `format_version` is newer than the
  app's and stores the edit as a new story with `basedOn` the original; `delete` never rewrites such a row when it
  re-links a chain; the editor continues on the returned story. The copy carries the newer document version but the
  writer's row version, which is what keeps it editable in place afterwards (the comment in E7 should say so).
- **`basedOn`** links "Make a new story from this", "Translate this story" and the edit of a newer story into one
  chain, grouped by `storyChains` (`stories/library/domain/story_versions.dart`); no format change.
- **The drawings records:** parts record v2, description v3 and the assessment record v1 keep unknown keys
  (`UnknownFields`) and refuse to replace a newer record (`isNewerRecordJson`); the AI results show what the AI said that
  the app doesn't use (`scan_unknowns.dart`). One gap: E3. The scan record and the stage set format follow at their next
  change ("Lighting & looks" plan 2, the extensibility spike), as ADR-0026 rule 6 says.
- `drawings` keeps unknown fields as a plain map, `stories` as `JsonExtras` with value equality. Each module owns its
  model, so this is fine; the extensibility spike can decide whether `drawings` needs the equality (only if a no-op rule
  compares its records).

## What the next batches need

| Batch item | Structure today | Prerequisite |
| --- | --- | --- |
| "Lighting & looks" plan 2 (scan record v3, `light` and `glow`) | the scan record not yet under ADR-0026; four figure-keyed cascades | E3 (restore and guard test first, the in-place save here); E8's rule for `figure_fields.dart` |
| "Lighting & looks" plan 3 (format v5, new steps) | v4 reader with extras and opaque steps; v4 apps keep v5 steps as opaque | the new steps as opaque to v4 (as planned); E8's codec split |
| "Lighting & looks" plan 4 (`theater/looks`, `LookVocabulary`) | `appOverrides()` and its test | the port joins `appOverrides()` and the test; E5's helper if it adds an integration test |
| "Lighting & looks" plan 6 (the writer stages looks) | `writing` past the mark; write process in the maker's controller | E1 and E2 before it, so the revision targets one write path |
| The extensibility spike | ADR-0026 rule 6's list; the closed lists in `TASKS.md` | the scan record, stage set format and the `drawings` extras' equality question |
| `.story` sharing (before the beta) | v4 reader, `basedOn` chains, newer rows read-only | the import's report of unknown elements (ADR-0026 rule 4) as planned; an import of a newer story uses the same read-only rule |
| Easy AI access (before the beta) | one provider, two copies of the repair loop | D3 with E4's placement |
| The beta | bundled voices and cut-out model | D4 |

## Verdict
The batch is sound and did the structural work the last review asked for: the use case rule is in the code where the
one-tap flow needed it, the new arrow carries one widget, and the robustness rule is built into the central contract
with fixtures and a migration. Nothing breaks a boundary, a data owner or a format rule. Two things should be settled
before "Lighting & looks" plan 6 changes the writer: where `writing`'s flows live (E1, the owner's decision) and one
write path instead of two (E2). E3 is a data loss of stored AI answers with a cheap fix and a structural one; the
cheap fix and its guard test should not wait for the next batch.

## Recommended order
1. Now: the owner decides E1; E3's restore and guard test, E5's helper and E7's docs pass as small PRs (or one
   follow-up PR of this report); E4's move in `TASKS.md`.
2. Before "Lighting & looks" starts, or at the latest before its plan 6: E1's split and E2's `WriteStory` as one single
   plan (no behaviour change).
3. In the revision of "Lighting & looks": E3's in-place save in plan 2, E8's rules in plans 2 and 3, `LookVocabulary` in
   `appOverrides()` in plan 4.
4. In the easy AI access batch: D3 with both loops (E4).
5. Before the beta: D4; E6 when the trip or the library home next changes.

## In good shape
- **Boundaries:** 0 violations across 7 modules and 18 parts; domain purity checked over the import closure with four
  more forbidden packages; the level-1 and four level-2 diagrams compared with the code.
- **Use cases:** ten `…_use_case.dart` files, each plain Dart with its ports as constructor arguments and typed
  results or progress; the screens and runs (`ScanSession`, `AiScanRun`, `ReviewController`, `FigurePartsRun`,
  `FigureAssessmentRun`) keep UI state; consent and the cost gate stay with the caller, now one question for two slots.
- **The chain across modules:** `stories/writing` orchestrates `drawings`' `FindFigures` and `stage_sets`'
  `StageSetFromPictures` along existing arrows; the family's prompt reaches the scan only as a hint inside
  `ai_access`'s gate.
- **Audio:** the hint mechanism in one part, texts from each module's ARB strings; a pure `SoundFocus` that dictation,
  recording, shows and hints claim; `audio` still knows no stories or AI.
- **The contract:** format v4 in one additive bump with schema, fixtures and migration; edits return `Unchanged`;
  translation's texts in and out through `storyTexts`/`withTexts` in `stories/script`, checked like every edit.
- **Data ownership:** the assessment record in `drawings.sqlite` with a migration test; translation and versions with
  no table and no format change; the mouth reaches the theater only through `TheaterImages` as its own `SpriteBox`.
- **CI settle hook (infrastructure only):** `DEVICE_SETTLE` is a generic, optional hook in
  `run_integration_tests.sh` (bounded by `SETTLE_TIMEOUT`, its failure fails nothing, its result in `results.txt`),
  filled only by the Android jobs with `android_settle.sh` (load below 2, at most 240 s); self-test cases cover it,
  architecture §11 explains it, and the app's own 30 s model limit stays a product rule. The wait counts against the
  3,500 s `TIME_BUDGET`; the Android shards took 20–25 minutes on main (run 50794352412), so the budget holds.

## Checks run
- `python3 scripts/check_boundaries.py` and `--self-test`: pass (0 violations).
- `okf_validate.py docs`: conformant, 2 known warnings.
- `flutter test test/architecture test/app/app_overrides_test.dart`: 22 tests, all pass (network, no-logging, OpenCV
  memory, channel home, search field and table ownership guards; the app's wiring and fail-safe defaults).
