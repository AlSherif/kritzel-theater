---
type: Plan
title: "M5 · Themes & design · 8/15 · One tap from a saved picture or a stage set, and 'Everyone plays'"
description: "Eighth plan of the batch, the third functional plan from usability round 5: 'Story in one tap' starts from new photos, from one to six saved pictures or from one stage set, and skips the steps a picture already has (drawings says what it has, ADR-0033); its doors on the Picture page, the Pictures tab's pick bar, the Stage set page, the end of the scan and the chooser; done steps are rows that open what they made; the switch 'Everyone plays' (on from a picture or a stage set, off in the builder: every chosen figure on stage at least once), single figures left out by a tap, a note above six figures; both kept in the story's brief (ADR-0035: story format v7, decided by the owner 2026-12-26). 0 USD: fake AI only."
tags: [plan, themes, design, one-tap, stories, writing, drawings, brief, format, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
contract_version: 3
plan_id: one-tap-from-anywhere
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 8/15 · One tap from a saved picture or a stage set, and "Everyone plays"

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 8. Inputs: usability round 5 (findings R5-01, R5-06,
R5-11, R5-14; proposals P3, P4; FIRST_DRAFT.md, "Usability round 5"), the owner's answers 2 and 8 of 2026-12-25,
[ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md) (decision 4),
[ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md), the plans
[one-tap-story](m4-one-tap-story-2-one-tap-story.md) and [write-story-one-tap-part](m4-single-write-story-one-tap-part.md),
the [design system](../design-system.md) (section 9: `StepRow`), plans 1 to 7 as delivered. It assumes the small
fix "the AI may add more from the library" off by default (round 5, P5) is merged; if it is not, T3 does it.

Mode **detailed**: a changed use case, a rule in the writer's request and its check, and a persisted format.

**When and where:** after plan 7 is merged; worktree `../kritzel-theater-next`, branch
`feat/one-tap-from-anywhere`. Layout questions go to a session running on Fable, as in plan 6.

## The owner's answers this plan builds (2026-12-25)
- "Everyone plays" on by default when starting from a picture or a stage set, off in the story builder; "plays"
  means on stage at least once, not necessarily speaking; with more than six figures the app says so before
  sending: "ok".
- A single figure may be left out by tapping it on the one-tap screen: "sure".
- The words "Alle spielen mit" / "Everyone plays": "yes".
- Earlier the same day: scanned images are artefacts that can enter one tap without scanning again; a one-tap story
  from a stage set; a "use all figures or a subset" switch; "use other figures from the library" off by default;
  every one-tap step's output available separately.

## Outcome and scope
- **Outcome:** a family that has scanned a picture, or built a stage set, gets a story from it in one tap, with
  nothing done twice, and can say that everyone on the picture must play.
- **Acceptance:**
  - **start:** the one-tap screen takes new photos (as today), one to six saved pictures, or one stage set; it
    shows what it starts from as tiles and the figures that would play as a row;
  - **doors:** the Picture page (primary action "Story in one tap"), the Pictures tab's pick bar (one to six
    picked), the Stage set page, "What next" at the end of the scan, and the chooser: "One picture, one tap" offers
    "Take a photo", "Choose photos" and "From my pictures" (the Pictures tab in pick mode, the reuse rule), and a
    fourth way "From a stage set" (the Stage sets tab in pick mode);
  - **skipping:** per picture the AI look, the cut and the parts run only when the picture lacks them: a picture
    with figures skips the look and the cut; its actors without parts get the parts step when the AI is used; a
    stage set skips everything before the writing and no stage set is made. A skipped step shows as a ticked row
    "already there". The cost shown before sending counts only the steps that will run;
  - **rows:** every step is a `StepRow`; a done row opens what it made (the picture's page, the figures, the stage
    set's page, the story's review) and coming back shows the run as it is, still running if it was; after the
    run, after "Stop" and after a failure the rows stay on the screen with their links (plan 9 turns this end
    state into the page "Made together");
  - **"Everyone plays":** a switch on the one-tap screen (on when starting from pictures or a stage set; not shown
    for "One idea, one tap") and in the story builder (off); remembered per way like the library switch. On: every
    figure of the row that can act or move is on stage at least once in the story; it need not speak. A tap on a
    figure in the row leaves it out (shown struck through, tap again to take it back). With more than six figures
    that must play, the screen says before sending: "6 can have a role; the others stay in the picture", in both
    languages, and names which six (the first six in the row's order; the family can change that by leaving
    others out);
  - **the answer is checked:** when a required figure is not on stage, the writer is asked once to repair; if it is
    still missing, the story is kept and the review says which figure is not in it and offers "Write again";
  - **the brief** of the saved story holds whether everyone had to play and who was left out, so "Write again" and
    a change round ask for the same; a story saved before reads as "not asked";
  - **format v7** (owner, 2026-12-26, see "Owner decision"): schema `story.v7.schema.json`, fixtures with made-up
    content, the v6 → v7 migration (an old story reads as "not asked", nothing left out); every v1 to v6 fixture
    still loads; the fixture for a newer, unknown version becomes v8;
  - widget tests of the one-tap screen and the builder's switch at phone and tablet sizes, portrait and landscape,
    German and English, text scale 1.0 and 2.0; the integration tests below on the Android phone and tablet in CI.
- **Non-goals:** a stored record of a run (a later `TASKS.md` line, ADR-0033 decision 6); the page "Made together"
  (plan 9); picking up a stopped run where it stopped beyond what skipping gives (starting again from the same
  pictures skips what is there, which covers it); a live check with paid models (0 USD here: whether the writer
  models obey "everyone plays" at the first try is measured later, a `TASKS.md` line with its own budget);
  "One idea, one tap" (unchanged).

## Owner decision (decided 2026-12-26: v7)
**Story storage format v7 for two optional keys in the brief.** `CLAUDE.md` asks to stop before a change to a
persisted schema. **The owner chose the recommended option on 2026-12-26** ("7. till 8. as recommended"): v7, as
below. Alternatives A and B are not built. v7 belongs to this plan: the batch "Lights & stage" keeps the format at v6,
so any later bump (its possible scene-level key side among them) is v8.
- **Recommended:** v7 with `brief.everyonePlays` (boolean) and `brief.leftOut` (figure ids), a migration that adds
  nothing to an old story. Cost: one schema file, fixtures, a migration test. Gain: the format names what it holds,
  as the hard rule asks.
- **Alternative A:** the two keys without a bump (v6 readers keep unknown brief keys). Cheaper; bends the rule.
- **Alternative B:** not stored. "Write again" then uses the switch as it stands on the screen, and a story cannot
  say what was asked.
Before T4 the executing session checks that `storyFormatVersion` on `main` is still 6; if another plan took v7
meanwhile, this plan's bump becomes the next free number, recorded in the execution notes and ADR-0035.

## Repository and architecture
```mermaid
flowchart LR
  doors["doors: Picture page, pick bar, Stage set page, What next, chooser (changed)"] --> screen["one_tap_screen + controller (changed): OneTapStart, the two switches, figure row"]
  screen --> uc["one_tap: OneTapStory.start (changed): skips by PictureProgress"]
  uc -->|"progress(drawing)"| cat["drawings: FigureCatalog.progress → PictureProgress (new)"]
  uc -->|"only what is missing"| find["drawings: FindFigures (unchanged)"]
  uc -->|"not for a stage set start"| sets["stage_sets: StageSetFromPictures (unchanged)"]
  uc --> writer["writing: WriteStory (changed): required cast in the request, castMissing, one repair"]
  writer --> brief["library: StoryBrief.everyonePlays, leftOut (new), format v7"]
```
```dart
// drawings/library/domain (exported by drawings.dart)
final class PictureProgress {
  final DrawingId drawing;
  final bool aiLooked;            // an analysis record exists
  final List<FigureId> figures;   // cut-outs, without plates
  final int actorsWithoutParts;   // figures that can act and have no parts record
  bool get isCut => figures.isNotEmpty;
}
abstract interface class FigureCatalog { …; Future<PictureProgress> progress(DrawingId drawing); }

// stories/one_tap/domain
sealed class OneTapStart {}
final class FromNewPhotos extends OneTapStart { final List<Drawing> pictures; }   // as today
final class FromPictures extends OneTapStart { final List<DrawingId> pictures; } // 1 to 6
final class FromStageSet extends OneTapStart { final StageSetId stageSet; }
OneTapRun start(OneTapStart from, {required String prompt, required String language, required bool analyze,
    required bool withLibrary, required bool everyonePlays, Set<FigureId> leftOut = const {}});

// stories/writing/domain
List<FigureRef> requiredCast(StoryBrief brief, Iterable<FigureInfo> chosen);       // at most ScriptLimits' cast
List<FigureRef> castMissing(StoryScript script, Iterable<FigureRef> required);    // on stage in no scene
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Who says what a picture has | `drawings`, through `FigureCatalog.progress`; `one_tap` decides what to skip | ADR-0033, decision 4; rejected: `one_tap` reading analyses and parts itself | ADR-0033 |
| 2. What "has figures" skips | The AI look and the cut. A picture the device cut without the AI is not looked at again by a one-tap run; the Picture page keeps "Ask the AI" for that | The family already checked its cut-outs; a second look could change them | round 5, 4.5 |
| 3. Parts for old figures | Run for actors without parts when the run uses the AI, inside the same budget rule as today (plan mouths, Decision 5) | A story's speakers should have mouths | plan mouths |
| 4. A stage set start | The stage set is used as it is; the figures that may play are its placed figures that can act or move; no picture is scanned or cut | Owner: a one-tap story from a stage set | owner |
| 5. Where the rule lives | The brief holds the wish; `stories/writing` builds the required cast and checks it; `script` is untouched | ADR-0035 | ADR-0035 |
| 6. Above six | The first six of the row in the family's order are required; the others are offered to the writer as scenery | The cast limit of `ScriptLimits`; the owner's answer 2 | owner, ADR-0022 |
| 7. A miss after the repair | The story is kept, the review names the missing figure | The owner's rule: never drop AI output | owner |
| 8. The switches' defaults | "Everyone plays": on for picture and stage set starts, off in the builder. Library switch: off everywhere, remembered per way | Owner, answers 2 and earlier the same day | owner |
| 9. Doors reuse tabs | "From my pictures" and "From a stage set" open the library's tab in pick mode with one action, as the trip does | Reuse rule; no second picker | CLAUDE.md |
| 10. Cost before sending | `estimateUsd` counts per picture only the steps that will run | The parent agrees to what will be spent | ADR-0016 |

## Tasks
### T1 — What a picture has
- `drawings/library/domain/figure_catalog.dart` (`progress`), its implementation over the library, the export in
  `drawings.dart`; `docs/modules/drawings.md`.
- Check: unit tests with made-up drawings: nothing done, looked but not cut, cut without the AI, cut with parts for
  some actors, only a plate.

### T2 — The run starts from anything
- `stories/one_tap/domain/one_tap_story_use_case.dart` (`start`, the skip rule, the estimate),
  `one_tap_session.dart` (a row state "already there"; each done row carries the `ResourceRef` of what it made).
- Check: unit tests of the use case with fakes: each start, each mix of pictures (new, cut, cut without parts),
  stop and failure at each step, the estimate per mix; the existing one-tap tests pass unchanged for new photos.

### T3 — The screen, the switches and the doors
- `stories/one_tap/presentation/one_tap_screen.dart`, `one_tap_controller.dart`, `one_tap_providers.dart`,
  `create_story_screen.dart` (the ways), `library_doors.dart` (the pick bar's "Story in one tap", "From my
  pictures", "From a stage set"); `stories/maker/presentation/story_maker_screen.dart` and
  `maker/data/create_story_choices.dart` (the builder's switch, the remembered values);
  `drawings/library_tabs/presentation/picture_page.dart` and `drawings/scanning/presentation/` ("What next") through
  the story doors the shell hands in; `stories/stage_sets/presentation/` (the Stage set page's action);
  `lib/app/library_home_screen.dart`; ARB strings.
- Check: the widget tests of the acceptance; a test that a done row opens its item through `ItemLinks` and the run
  goes on.

### T4 — The wish in the brief and the writer (format v7, decided 2026-12-26)
- `stories/library/domain/story.dart` (`StoryBrief`), `stories/library/data/` (`story_format_reader.dart`,
  `story_format_writer.dart`, `story_format_migrations.dart`, `schema/story.v7.schema.json`), the fixtures;
  `stories/writing/domain/` (`story_request.dart`, `story_making.dart`, `write_story_use_case.dart`: the required
  cast, `castMissing`, the repair's reason), `stories/writing/data/llm/story_llm_instructions.dart` (the sentence
  and the list of figures that must appear), `stories/maker/presentation/story_review_screen.dart` (the note).
- Check: unit tests of `requiredCast` (who can act, left out, above six) and `castMissing` (a role on stage in no
  scene, a role that never speaks but is placed counts as cast); the writer with a fake author: a miss, the repair,
  a second miss kept; format tests: v7 round trip, v6 → v7, every older fixture, the schema test, a v7 file with
  an unknown brief key keeps it (ADR-0026), the "newer version" fixture now at v8.
- Stop if: the request with the required list passes the writer's size limits for six pictures. Report the sizes.

### T5 — Integration tests, docs, delivery
- `integration_test/one_tap_story_test.dart` (unchanged flow still passes) and a new
  `integration_test/one_tap_from_library_test.dart` with the fake AI and made-up drawings: scan a picture, then
  "Story in one tap" from its page (look and cut shown as "already there"), leave one figure out, the story's cast
  holds the others; from a stage set; phone and tablet.
- `docs/modules/stories.md` (`one_tap`, `writing`, the brief, format v7), `drawings.md`, ADR-0035's status and
  ADR-0022's amendment "v7", the glossary ("Everyone plays"), the design system (section 12), `TASKS.md` (the
  live check line), `docs/log.md`.
- Batch pipeline; next branch `feat/made-together`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. No native change. Not verified in this
plan: how often a real writer model casts everyone at the first try (no AI spend). Deferred to the owner: one tap
from a saved picture and from a stage set with a key, on the iPhone and the iPad; a picture with eight figures.

## Authority
Repository edits in `lib/features/stories/**`, `lib/features/drawings/{library,library_tabs,scanning}/**` (the
progress query, the doors), `lib/features/themes/**` (small component fixes, icon ids), `lib/app/**`,
`lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. The story format bump to v7 with
schema, fixtures and the v6 → v7 migration (the owner's decision of 2026-12-26). No new dependency, no new module dependency (`architecture-rules.json` unchanged), no
AI spend (0 USD). VCS writes as the batch pipeline describes. Blocking questions: none (the format is decided).

## Execution notes (nonbinding)
- Start (2026-12-30): branch `feat/one-tap-from-anywhere` from `origin/main` `0d77ef3c` (the plan's baseline was
  `06016929`); no uncommitted work in the planned paths; `storyFormatVersion` on `main` is still 6, so the bump is v7.
  Executed on Fable (the plan holds writer and layout tasks).
- Deviation, the owner's rule of 2026-12-30 (`CLAUDE.md`, hard rules; "Dont waste work on migration etc. Outdated
  stories can also just be thrown away."): format v7 gets its version, schema and fixtures, but **no v6 → v7
  migration and no reader for older versions**; an older story is skipped and reported, never misread. The
  acceptance lines "the v6 → v7 migration", "every v1 to v6 fixture still loads" and T4's migration tests are
  dropped; the fixtures used only by migration tests go away.
- T1 done: `FigureCatalog.progress` → `PictureProgress` (`aiLooked`, `figures`, `actorsWithoutParts`), implemented
  by `DriftDrawingLibrary`; the rule "whose parts are asked for" is one function, `isPartsActor`, in `library`
  (`FindParts.actorsOf` uses it). Adjustment: the chain needed two small additions the plan's diagram calls
  "unchanged": `FindFigures.run(look: false)` (the cut and the parts without a second AI look, for a picture that
  was looked at but not cut) and `FindFigures.findParts` (only the parts of a saved picture's actors that have
  none, `FindParts.actorsWithoutParts`); reason: skipping needs a way to run the later steps alone, and the rule
  belongs to `drawings`. Tests: `picture_progress_test.dart` (6), `find_figures_use_case_test.dart` (+3).
- T4 (format part) done: story format **v7** (`storyFormatVersion = 7`, `story.v7.schema.json`, the brief's
  `everyonePlays` and `leftOut`, `StoryBrief`, `MakerInputs`, `briefOf`). By the owner's rule of 2026-12-30 the
  migrations and every older reader went: `story_format_migrations.dart`, the readers' `strict` and `fromVersion`
  paths, the schemas v1 to v6, the fixtures `test/fixtures/stories/v1` to `v5` (v6's became `v7/`), the v4
  compatibility test with its copied reader. An older document is `StoryFormatProblem.olderVersion`; the library
  lists it as `StoryRowProblem.outdated` ("From an older app version…", new string `storyOutdated`), never loads
  it, lets the family delete it and lets a save with its id replace it; an outdated sample story is deleted and
  installed again. Rebuilt in v7: the fixtures, the sample pack's 22 stories (manifest sizes and hashes, **pack 3 →
  4** so installed samples are refreshed), the 17 test stories and the two recorded answers of the test pack (these
  were still version 5 and were brought forward once with the old migration before it was deleted). The "newer
  version" fixtures are v8. Decision: the stories database's own drift migrations stay as they are (not part of
  this plan; their test now builds its "older" row from the v7 fixture).
- T2 done: `OneTapStart` (`FromNewPhotos`, `FromPictures` 1 to 6, `FromStageSet`), the skip rule, the estimate of
  what runs, the session's row state `alreadyThere` and each row's `made` (`ResourceRef`). Adjustment to the plan's
  signature: reading what a start has is asynchronous and the screen needs it before anything is sent (the tiles,
  the figure row, the cost), so the use case has `material(OneTapStart)` → `OneTapMaterial` (pictures with their
  `PictureProgress`, or the stage set, and the players) and `start(OneTapMaterial, …)`, `estimate(OneTapMaterial,
  …)`; `run(pictures)` and `estimateUsd` stay for new photos. `OneTapStory` takes the `StageSetLibrary` (inside
  `stories`, no new dependency). Decisions: a picture's rows open the picture's page (its look, figures and parts
  are all there); a stage set start is marked `made-from-picture` like every one-tap story from pictures (no new
  mark or way id); the parts budget is the bound times the pictures whose parts step runs. Checks:
  `one_tap_start_test.dart` (15 tests), `one_tap_story_test.dart` unchanged and green.
- T4 (writer part) done: `requiredCast`, `beyondRequiredCast`, `castMissing`, `missingCast` in
  `writing/domain/required_cast.dart`; the request text and the play's commission name who must play
  (`CommissionFigure.mustPlay`, the cast sheet's paragraph); `WriteStory` asks once for a repair when a required
  figure is on stage in no scene, and the review names who is still missing with "Write again"
  (`reviewEveryoneMissing`, `WriteStory.missingIn`). Adjustments and decisions: `requiredCast` takes the
  `StoryRequest` (it holds the brief, the figures in order and how they stand on the stage sets), not `(brief,
  chosen)`; the sentence is part of the request's text (`story_request_text.dart`), so
  `story_llm_instructions.dart` needed no change; with the writer pipeline the repair is a restaging of the same
  play (no spoken word changes); the repaired story is taken only when fewer figures are missing, and it keeps the
  first answer's title, outline, background figures, wishes and cost; a failed repair keeps the first story; the
  cost estimate and the one-tap bound count the possible repair. **Stop condition checked, not met:** six pictures
  with 4 figures each give a request of 7,727 characters with the required list (7,403 without), with 8 figures
  each 11,759 (11,435 without), limit 12,000; the list adds 324 characters whatever the pictures hold (it names at
  most six figures). Six pictures with 24 figures each were too much before this plan (27,821) and still end as
  "too much" on the screen. Checks: `required_cast_test.dart` (13), the writer's repair in `write_story_test.dart`
  (6) and `write_story_pipeline_test.dart` (1); all 241 writing tests green.
- T3 done: the one-tap screen takes `from` (`OneTapScreen(from:)`, `openOneTap(context, OneTapStart)`), shows the
  tiles of what it starts from, the row "Who plays" (a tap leaves a figure out, struck through, named for a screen
  reader), the switch "Everyone plays", the note above six with the six named, and every step as the look's
  `StepRow`; a row that is done or was there opens what it made through `storiesItemLinksProvider` while the run
  goes on, and the rows stay after the run, "Stop" and a failure. Doors: `drawingStoryInOneTap` (a picture's primary
  action; "Make a stage set" and "Cut out more" follow), `imagesStoryInOneTap` (pick bar, 1 to 6),
  `whatNextStoryInOneTap`, `stageSetStoryInOneTap`, "From my pictures" on the one-tap screen and the fourth way
  `createFromStageSet`. Decisions and adjustments, each with its reason:
  - **The doors are providers the shell fills** (`drawings`' `storyInOneTapProvider`, `stage_sets`'
    `stageSetOneTapProvider`, `one_tap`'s `pickForOneTapProvider`; `lib/app/one_tap_wiring.dart` in
    `appOverrides()`), following `libraryDoorsProvider`, so none shows on a trip from the story maker: the pages
    open through links from anywhere, a callback handed down the tabs would not reach them; no new module
    dependency.
  - **The pickers are the library's own tabs** in a picker form (`ImagesTab(pickForStory:)`,
    `StageSetsTab(pickForStory:)`: pick mode only, one action, no delete, no scan), hosted by the shell on a plain
    screen with their own search state (Decision 9: no second picker).
  - **"Last time" is kept by card** (`CreateStoryChoices.lastWay`), because the fourth way shares
    `StoryMaking.picture` with "One picture, one tap"; the way itself is still remembered for the switches.
  - **The end of a run:** the review still takes the screen's place when the one-tap screen is on top (plan 9 turns
    that into "Made together"); when the family is on a page a row opened, nothing moves under it, and back on the
    screen the rows show "The story is written." with "Open the story". While the story is written the playbill
    lies over the rows, as before.
  - **"Everyone plays" is on for new photos too** (the plan: on for a start from a picture or a stage set); the
    figures are then the ones the run cuts. Not shown for "One idea, one tap"; off in the builder; remembered per way.
  - **The note above six** names the first six of the row "Who plays" without those left out
    (`OneTapController.castWhenTooMany`); the writer's `requiredCast` takes the same figures in the request's order.
  - **The progress list builds every row and follows the running one** (found by the widget tests at text scale
    2.0 on a phone: the running step was below the fold): a `SingleChildScrollView` with at most twenty rows, and
    the running row is scrolled into view.
  - Wording: a failed step that the run passes reads "Failed · Going on without it", a step not reached after
    "Stop" "Open · Stopped before this step" (the `StepRow` names the state itself).
  - No new UI sound. No new icon id: the screen's own controls stay Material until plan 12.
  Tests: `one_tap_from_screen_test.dart` (16: from two pictures at four sizes × text scale 1.0 and 2.0 in English
  and German, from a stage set at four sizes, above six, a row opens its item and the run goes on, the review's
  note, a start that is gone), `story_in_one_tap_doors_test.dart` (18: the page, the pick bar, the picker form,
  "What next?"), the chooser's fourth way and "From my pictures" in `one_tap_screen_test.dart` (5), the stage set's
  page and picker in `stage_sets_tab_test.dart` (4), the builder's switch in `story_types_screen_test.dart`, the
  shell's pickers in `test/app/one_tap_wiring_test.dart` (4), `app_overrides_test.dart`, `create_story_choices_test.dart`
  (+2). Adapted: `one_tap_screen_test.dart` (the fake writer casts one figure, so "Everyone plays" asks once more;
  the step's detail is part of the row's text), `app_test.dart` (the chooser reads the stage sets).
  Size marks: `lib/features/stories/writing` 9,363 lines (mark 9,000; 9,124 before this plan, + 239 for
  `required_cast.dart` and the repair), next cut as named: the part `translation`; `lib/features/stories/stage_sets`
  10,515 by the check's count (mark 10,500; + 61 for the tab's picker form and the page's action), next cut as
  named: the stage set editor's screens. Both recorded in `TASKS.md`.
- T5 (tests, docs, review) done, delivery open: device test `integration_test/one_tap_from_library_test.dart` (a
  scanned picture → "Story in one tap" on its page with its steps "already there", one player left out, the brief's
  `everyonePlays` and `leftOut`; the made stage set's page → a second story; the chooser's fourth way and its
  picker); the one-tap fake AI moved to `integration_test/support/one_tap_gateway.dart` and keeps to "Everyone
  plays" (it casts and places every figure the stager's request names), because the switch is on by default and
  `one_tap_story_test` expects one write. Docs: `document-with-okf` as an impact check (stories and drawings pages,
  ADR-0035, ADR-0022, ADR-0006, architecture, glossary, design system §12, log; the validator is conformant).
  Decision: the sample pack is **pack 4** (the same stories in format v7).
- `/code-review` at medium on the branch: 4 findings, all confirmed and fixed. (1) A device with pack 3 kept its
  sample stories as "From an older app version" for good: `SampleStories.replaceOutdated` and `installSamples`
  replace installed samples stored in an older format when a newer pack arrives (never a deleted one), and remember
  the pack only once none is left. (2) `OneTapController.reload` kept the old material when the picture or stage
  set had been deleted on its page: it now shows "isn't there any more". (3) A second run could start on the picture
  a run was working on, from the page its row opens: `oneTapRunningProvider`, and the shell's doors offer no "Story
  in one tap" while a run goes on. Not changed: "Delete" and "Cut out more" stay on that page during a run (the run
  then fails or goes on with what it read; noted as a follow-up in `TASKS.md`), and the write callbacks stay fields
  of the one use case (one run at a time now). (4) A stage set's "Who plays" row follows the writer's rule
  (`requiredCast`: the library's role or how the figure stands), so the row and the request name the same figures.
- Device run before the push (own emulator `kt_plan8_phone`, API 34 phone, cold boot, animations off, CI's settle
  hook, `--flavor play`, the suite built once; the AVD is deleted again): the new `one_tap_from_library_test` and the
  14 files that touch the changed screens or the story format (`one_tap_story`, `one_tap_idea`,
  `stage_sets_from_image`, `plates`, `make_story`, `story_trip`, `screen_hints`, `ai_scan`, `ai_wishes`,
  `language_check`, `item_pages`, `stories`, `sample_stories`, `app`) all pass. No tablet emulator run and no iOS
  run (no native change): CI's tablet legs and the nightly run cover them.
- `origin/main` moved while the plan ran (PR #291, the image check): merged into the branch (one conflict, the two
  entries of `docs/log.md`, both kept); `drawings` now has seven parts, nothing of the plan changed by it.
- Intent (2026-12-30): after the local gates on the merged branch, push `feat/one-tap-from-anywhere` and open the
  pull request; no merge by this session.
- Result (2026-12-30): local gates green on the merged branch (`flutter test` 5,902 passed); pushed head `235547ec`;
  pull request https://github.com/AlSherif/kritzel-theater/pull/292; runs CI 52704824302 and Platform 52704824259
  started. Not merged by this session: the coordinator watches the checks and merges. (This note is a local,
  unpushed commit: carried to the next plan's branch after the merge.)
- Result: CI 52704824302 and Platform 52704824259 on `235547ec` green; merged by the coordinator as PR #292, merge
  commit `9c5ac6af`; `feat/one-tap-from-anywhere` deleted remotely and locally.
- Done: PR #292 merged on 2026-12-30 (`9c5ac6af`). Not to be resumed.

## Review
Revision 2 (2026-12-26): the owner chose story format v7 (ADR-0035 accepted with option (a)); the "Owner
decision" section, the acceptance, T4 and the authority say v7 with schema, fixtures and the v6 → v7 migration, the
fallback to alternative B is gone, and v7 is noted as this plan's (later bumps are v8).

Revision 1 (2026-12-25): written from usability round 5 and the owner's answers of the same day; self-review and
the `isaqb-software-architect` check in planning mode (questions A4 and A5: `drawings` answers what a picture has,
the wish is the brief's, the check is `writing`'s; the format bump is the owner's decision). The plan itself has
not been read by the owner yet.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
