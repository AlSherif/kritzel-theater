---
type: Plan
title: "M4 · Single plan · One WriteStory use case and the part one_tap (E1 + E2)"
description: "The second of two single plans for the architecture review of the batch 'One-tap story' (owner, 2026-12-21: 'E1–E8 -> fix everything as recommended'): one WriteStory use case in stories/writing/domain (the request, the writer, the story's drawings, the draft and its save, the change round, a new version) that the maker's controller and the one-tap use case both call, with one drawing-collection rule (E2); then the enforced part one_tap above writing with the 'Create a story' chooser, 'One picture, one tap', 'One idea, one tap' and the library tabs' story doors (E1). No behaviour change, no format change, no new module or module dependency."
tags: [plan, review-fixes, stories, writing, one-tap, use-cases, parts, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T19:00:00Z }
contract_version: 3
plan_id: write-story-one-tap-part
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: af769adbdbdcd1ab6e3509cd1cb2ca238e39f090
---
# M4 · Single plan · One WriteStory use case and the part one_tap (E1 + E2)

Ticket: none. Source: [architecture review "One-tap story"](../evaluations/architecture-review-one-tap-story.md)
(PR #162), findings E1 and E2. **Approval:** the owner, 2026-12-21, on the review: "E1–E8 -> fix everything as
recommended, but rather sooner than later, if it can be done with minimal drawbacks. let's try to no carry around old
baggage for too long anymore." That approves E1's recommended option (an enforced part `one_tap` above `writing`) and
E2's `WriteStory` use case, as one single plan before "Lighting & looks" plan 6. The first plan of the review's
fixes, [review-fixes-one-tap-story](m4-single-review-fixes-one-tap-story.md), is merged (PR #164).

Mode **detailed**: a new enforced part (the part map, the level-2 diagram, `CLAUDE.md`), a process moved out of a
controller into a use case that two callers share, and the moves of about 1,900 lines. No new top-level module, no new
module dependency, no data ownership change, no persisted format change, no change to `stories.dart`'s exported names
(only where they come from). Runs in the worktree `../kritzel-theater-next`, branch `feat/write-story-one-tap-part`
from `origin/main` (baseline above).

## Outcome and scope
1. **E2 · One write path.** A use case `WriteStory` (`stories/writing/domain/write_story_use_case.dart`) builds the
   request, calls the writer, collects the story's drawings (one rule), makes the draft and stores it, keeps a story
   that arrives after the caller stopped waiting, runs the change round and applies its answer, and stores a new
   version. `StoryMakerController` keeps only screen state (inputs, the request cache, busy, problem, the generation,
   the review's outline, questions and typed changes) and calls it; `OneTapStory` calls it instead of its copy
   (`_writeBuilt`). Tests prove both paths compute the same sources for the same answer.
2. **E1 · The part `one_tap`.** `lib/features/stories/one_tap/` holds the "Create a story" chooser, "One picture, one
   tap", "One idea, one tap" (session, use case, controller, screen, the remembered choice) and the library tabs' story
   doors; it uses `writing`, `library`, `stage_sets` and `script` through their entries. `writing` keeps the writer
   (port, request, LLM format, modifiers, own lines, library candidates), `WriteStory`, the maker and its review,
   translation and the trip. Part map, level-2 diagram, `CLAUDE.md`, ADR-0018 and architecture §5/§11 follow.
3. **No behaviour change:** same screens, keys, texts, marks, sources, costs and failure handling; the existing unit,
   widget and integration tests pass with only import and constructor changes.
4. **D9 settled:** `writing`'s size measured after the split against the mark of about 8,000 lines.

**Out of scope:** "Lighting & looks" (plan 6 is revised against this layout later); D3's merge of the repair loops
(easy AI access batch); the `sharing` part; any change to what the writer is sent.

## Repository and architecture
- **Write process today:** `lib/features/stories/writing/presentation/story_maker_controller.dart` (647 lines):
  `request()` (cache keyed by brief, language, library switch and the script's uses), `_withUsed` (sources + the
  drawings of library candidates the story uses, early return without optional material, errors → the sources it had),
  `estimateWrite`, `estimateChange`, `write`, `keepWithoutLostLines`, `_safeDrawings`, `_keep` (generation check, draft
  via `draftOf`, quiet save when stale), `sendChanges`, `_changedWhileAway`, `_applyChange`, `newVersion`, the top-level
  `makeNewVersion` (also used by `story_doors.dart:159`) and `makerProblemOf` (also used by `one_tap_screen.dart:500`).
  Constructed in `story_maker_screen.dart:49`, `story_review_screen.dart:52` and `:239`,
  `test/features/stories/writing/story_maker_controller_test.dart:110`.
- **The copy:** `lib/features/stories/writing/domain/one_tap_story_use_case.dart` (577 lines): `write`, `writeIdea`,
  `_goIdea`, `ideaRequest`, `estimateUsd` (`_author.maxCostUsd`), `keep`, `_finishWriting` (retries a not-stored story
  after "Stop"), `_writeBuilt` (lines 520–576, the same chain with the rule inlined). Constructed in
  `writing_providers.dart:54` (`oneTapStoryProvider`) and `test/features/stories/writing/one_tap_story_test.dart:93`.
  The drift: commit 560c248 had to add `_withUsed` to the maker's change round.
- **Ports used:** `StoryRequestSource` (`domain/story_request_source.dart`, implemented by `data/story_material.dart`'s
  `StoryMaterial`: `build`, `drawingsOf`), `ScriptAuthor` (`domain/script_author.dart`: `write`, `change`,
  `estimateCostUsd`, `maxCostUsd`), `StoryLibrary` (`library`). Pure rules in `domain/story_session.dart` (`MakerInputs`,
  `briefOf`, `draftOf`, `storyWith`, `newVersionOf`) and `domain/story_request.dart` (`usedOptional`).
- **To move (E1), with today's lines:** `writing/domain/one_tap_session.dart` 147, `writing/domain/one_tap_story_use_case.dart`
  577, `writing/data/create_story_choices.dart` 61, `writing/presentation/create_story_screen.dart` 230,
  `one_tap_controller.dart` 251, `one_tap_screen.dart` 576, the providers `createStoryChoicesProvider` and
  `oneTapStoryProvider` from `writing_providers.dart`, `LibraryStoryDoors` from `library_doors.dart` (149 with the
  collector and bar). `writing` today: 9,422 hand-written lines in 34 files (no generated files in it).
- **Who uses the moved names:** `lib/features/stories/stories.dart` (`openCreateStory`, `LibraryStoryDoors`,
  `LibraryTripBar`, `LibraryTripCollector`), `lib/app/app.dart:117` and `lib/app/library_home_screen.dart` (through
  `stories.dart` only); tests `test/features/stories/writing/{one_tap_story,one_tap_screen,story_types_screen,create_story_choices,library_doors}_test.dart`,
  `test/app/app_test.dart` (`CreateStoryScreen` from `writing.dart`), `integration_test/one_tap_story_test.dart`
  (`CreateStoryScreen`, `OneTapScreen`), `integration_test/one_tap_idea_test.dart` (`OneTapScreen`), `test/eval/one_tap_eval.dart`.
- **Boundaries:** `architecture-rules.json` `parts.stories`: `script`, `stage_sets → script`, `library → script,
  stage_sets`, `writing → script, library, stage_sets`, `sharing → script, library, stage_sets`; the checker compares
  the `%% arch:level-2 stories` diagram in `docs/modules/stories.md` with the part graph (a block in the code missing
  from the diagram, or a code arrow not drawn, is a violation).

```mermaid
flowchart LR
  subgraph stories_["stories"]
    one_tap["one_tap (new part)<br/>Create a story chooser, OneTapStory, OneTapSession<br/>OneTapController, OneTapScreen, CreateStoryChoices<br/>LibraryStoryDoors (moved)"]
    subgraph writing_["writing (changed)"]
      WS["WriteStory (new use case)<br/>request, writer, sources rule, draft, save,<br/>change round, new version"]
      SMC["StoryMakerController (changed: screen state only)"]
      TRIP["library_trip.dart (changed: + LibraryTripCollector, LibraryTripBar)"]
    end
    library["library"]
    stage_sets["stage_sets"]
    script["script"]
  end
  SMC -- "write, keep, change, newVersion" --> WS
  one_tap -- "WriteStory, maker door, problems, widgets, trip" --> writing_
  one_tap -- "StoryBrief, Story" --> library
  one_tap -- "StageSetFromPictures, limits" --> stage_sets
  one_tap -- "DrawingRef" --> script
  WS -- "StoryLibrary.save" --> library
```

## Decisions
Settled with `isaqb-software-architect` in planning mode (it wrote nothing; its work is in the tasks).

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | `WriteStory`'s shape (E2) | `final class WriteStory` in `writing/domain/write_story_use_case.dart`, constructed with `StoryRequestSource material`, `ScriptAuthor author`, `StoryLibrary library`, `DateTime Function() clock = DateTime.now`, `String Function() newId = newStoryId`. What to write is a value `StoryToWrite` (`brief`, `language`, `pictures` (the base sources), `making`, `withLibrary`, `kept` marks), with `StoryToWrite.of(MakerInputs)` (= `briefOf(inputs)`, its language, pictures, making, switch, `keptMarks`). Operations: `request(brief, {language, withLibrary, script})` → `Future<StoryRequestBuild>`; `estimateUsd(request, {changing, changes})`; `maxCostUsd(language)`; `write(StoryToWrite, {Future<StoryRequestBuild>? request, bool Function()? waiting})` → `WriteEnd`; `keep(AuthoredStory, StoryToWrite, StoryRequest?)` → `Written`; `change(Story, List<ChangeRequest>, {required Future<StoryRequestBuild> request, bool Function()? waiting})` → `ChangeEnd`; `applyChange(Story, AuthoredStory, StoryRequest?, {bool keepTitle = false})` → `Changed`; `saveAgain(Story draft)` → `Future<Story?>`; `newVersion(Story)` → `Future<Story?>`. Results (sealed): `WriteEnd` = `Written(story, authored, {required bool saved})` (stored, or the draft when the store failed) \| `WrittenLate()` (the caller stopped waiting; the draft was stored quietly, a failed store ignored) \| `WriteFailed(WriteFailure, {AuthorProblem? problem})` with `enum WriteFailure { tooMuch, author, failed }`; `ChangeEnd` = `Changed(story, authored, {required bool saved})` \| `ChangedLate(authored, request)` (stopped waiting: the caller places it) \| `ChangeFailed(WriteFailure, {problem})`. No `BuildContext`, `Ref`, widgets or Flutter imports. | The review's proposal (E2), with the late story and the change round inside the use case. `ChangedLate` goes back to the caller because where a late change lands depends on what the review shows now (the same story, renamed or not, or another one): screen state. Rejected: a progress stream (a write has one step that matters; the one-tap run already reports rows). |
| 2 | The drawing-collection rule (E2) | One place: `WriteStory`'s base sources = `pictures` ∪ `material.drawingsOf(brief.stageSets)` (in `write`: an error → `WriteFailed(failed)` before the writer is asked, as both paths do today; in `keep`: an error → the pictures alone, as `_safeDrawings`), then ∪ `material.drawingsOf(used.stageSets, figures: used.figures)` for `usedOptional(script, request)` when the request has optional material and something optional is used (an error → the sources it had). Used by `write`, `keep` and `applyChange` (from the story's own sources). Each drawing once, in that order. | Today the maker (`_withUsed`, early return) and the one-tap path (inline) compute the same set by two codes that already drifted once (560c248). |
| 3 | When "stopped waiting" is decided | `waiting` is asked once, right after the writer answered and the sources were collected, before the save, exactly where `_keep` compares the generation today; and in `change` right after the writer answered. A writer failure while not waiting: `AuthorOwnLinesLost` with a story → that story is kept quietly (`WrittenLate`) or returned as `ChangedLate`; any other failure → `WriteFailed`/`ChangeFailed` (the controller ignores it for a stale generation, as `_fail` does). | Keeps today's order; the controller passes `() => generation == _generation`. |
| 4 | What stays in the controller | The request cache (`request()` with its key; the estimates and the send share one build) calls `WriteStory.request`; `write`, `keepWithoutLostLines`, `sendChanges`, `_changedWhileAway`, `newVersion` call the use case and only set screen state and problems (`makerProblemOf` maps `WriteFailed`'s problem; `tooMuch` → `MakerTooMuch`, `failed` → `MakerFailed`, `saved: false` → `MakerNotSaved`). `rename`, `done`, `throwAway`, `answerBackground` stay as they are (one store call each, not the write process). Constructor: `StoryMakerController({required WriteStory writer, required StoryLibrary library, required StageSetLibrary stageSets, required MakerInputs inputs})` (clock and ids move into `WriteStory`). A new `writeStoryProvider` in `writing_providers.dart` (watching `storyMaterialProvider`, `scriptAuthorProvider`, `storyLibraryProvider`) feeds the three construction sites. `makeNewVersion` (top level) goes; `story_doors.dart` uses `writeStoryProvider`'s `newVersion`. | The ADR-0002 amendment: controllers keep UI state. The one ordering change: the screen state of a written story or an applied change is set after the local save returns instead of just before it (no notification happens in between today, so nothing visible changes; a rename typed during that local write lands on the story as shown before it). |
| 5 | `OneTapStory` on `WriteStory` | Constructor `OneTapStory({required FindFigures findFigures, required FigureCatalog figures, required StageSetFromPictures stageSets, required WriteStory writer, DateTime Function() clock = DateTime.now, int Function(int)? pick})` (the clock stays for the stage set draft). `write` and `writeIdea`/`_goIdea` build a `StoryToWrite` and call `writer.write`, mapping `Written(saved: true)` → `OneTapDone`, `Written(saved: false)` → `OneTapWriteFailed(notSaved, story: draft)`, `WriteFailed` → `OneTapWriteFailed(tooMuch|author|failed)`; a failed request build → `failed`, as today. `ideaRequest` and `estimateUsd` use `writer.request`/`estimateUsd`/`maxCostUsd`; `keep` and the retry in `_finishWriting` use `writer.saveAgain`. `_writeBuilt` goes. | One write path (E2); the one-tap ends, rows and keys stay as they are. |
| 6 | The part `one_tap` (E1) | `lib/features/stories/one_tap/` with `domain/` (`one_tap_session.dart`, `one_tap_story_use_case.dart`), `data/` (`create_story_choices.dart`), `presentation/` (`create_story_screen.dart`, `one_tap_controller.dart`, `one_tap_screen.dart`, `one_tap_providers.dart` with `createStoryChoicesProvider` and `oneTapStoryProvider`, `library_doors.dart` with `LibraryStoryDoors`) and the entry `one_tap/one_tap.dart` (exports with `show`, never `data/`). `architecture-rules.json`: `"one_tap": ["script", "library", "stage_sets", "writing"]` (only the arrows the code uses). `writing/writing.dart` drops the moved names and exports with `show` what `one_tap` needs (`WriteStory` and its results, `StoryToWrite`, `makerProblemOf` and the `Maker…` problems, the shared widgets of `writing_widgets.dart`, `openStoryMaker`, `briefOf`, `MakerInputs`, `surpriseSeed`, `maxMakerPromptLength`, …). `stories.dart` exports `openCreateStory` and `LibraryStoryDoors` from `one_tap/presentation/…`; its exported names stay the same. | The review's recommended option, decided by the owner. `one_tap` is the part for the ways to start a story without steps; it sits above `writing` because it calls the writer and opens the maker. Rejected: a sub-folder without a boundary (the checker wouldn't see the seam). |
| 7 | Where `LibraryStoryDoors` goes | Into `one_tap` (`one_tap/presentation/library_doors.dart`), because its home form hands the tabs the "Create a story" chooser, which now lives in `one_tap`. `LibraryTripCollector` and `LibraryTripBar` move into `writing/presentation/library_trip.dart` beside `LibraryTrip` and `VisitLibrary` (they don't need the chooser). `lib/app` stays unchanged (it imports `stories.dart` only). | Leaving the doors in `writing` needs `writing → one_tap`, a cycle. Rejected: the composition root passing `openCreateStory` into the doors (puts a door's choice back into `lib/app`, the opposite of E6). The trip's collecting rule and its bar stay `writing`'s; which doors the library shows on a trip is decided with all doors in one place, still inside `stories` (ADR-0018 note). |
| 8 | Docs | ADR-0018 amendment "The part `one_tap` and one write path" (E1, E2, Decision 7); the ADR-0002 amendment's list of built use cases gains `WriteStory` if it lists them; `docs/modules/stories.md`: "Internal layout" (five parts), "Structure (level 2)" with the `one_tap` node and arrows, the `writing` part section (WriteStory, the trip names) and a new "One tap (part)" section (moved text); architecture §5 `stories` row if it names the parts, §11 sizes; `CLAUDE.md` parts line for `stories` and the "Batches" line; `TASKS.md`; `docs/log.md`. No new ADR. | Refines decided ones (ADR-0018, ADR-0002 amendment). |

Nonblocking assumption: a test that constructs `StoryMakerController` or `OneTapStory` directly gets the new
constructor and nothing else; any expectation change beyond that is a behaviour change and stops the task (note it,
find the cause).

## Tasks
Commit after each task (Conventional Commits, scope `stories` or `docs`; no Co-Authored-By or session lines) and
append a line to the execution notes.

### T1 — E2: the `WriteStory` use case and its tests
- Behavior: Decisions 1–3. Pure Dart; reuse `draftOf`, `storyWith`, `newVersionOf`, `usedOptional`.
- Paths: `lib/features/stories/writing/domain/write_story_use_case.dart` (new), `writing/writing.dart` (exports),
  `writing/presentation/writing_providers.dart` (`writeStoryProvider`), new
  `test/features/stories/writing/write_story_test.dart` (with `FakeScriptAuthor`, `StoryMaterial` over fakes or a fake
  `StoryRequestSource`, an in-memory `DriftStoryLibrary`): written and stored with brief, marks, sources; the sources
  rule (pictures, the stage sets' drawings, the used optional candidates' drawings, each once, in order; nothing
  optional used → no extra read; a failing optional read keeps the base); too much → `tooMuch`; a writer problem →
  `author`; a failing base read → `failed`; a failing store → `Written(saved: false)` with the draft; not waiting →
  `WrittenLate` and the draft stored; own lines lost while not waiting → its story stored; `keep`; `change` and
  `applyChange` (sources joined, `keepTitle`); `ChangedLate`; `saveAgain`; `newVersion`.
- Check: `flutter test test/features/stories/writing/write_story_test.dart` → pass.

### T2 — E2: the maker's controller and `OneTapStory` call it
- Behavior: Decisions 4–5; no behaviour change. Remove `_withUsed`, `_safeDrawings`, `_keep`'s draft and save code,
  `makeNewVersion`, `OneTapStory._writeBuilt`; update the class doc comments.
- Paths: `writing/presentation/story_maker_controller.dart`, `story_maker_screen.dart`, `story_review_screen.dart`,
  `story_doors.dart`, `writing/domain/one_tap_story_use_case.dart`, `writing_providers.dart`, tests
  `story_maker_controller_test.dart`, `one_tap_story_test.dart` (constructors only), `test/eval/one_tap_eval.dart`
  (constructor, if it builds one), adjacent tests that construct either. Add to `write_story_test.dart` (or a new
  `test/features/stories/writing/write_paths_test.dart`) a parity group: for one `AuthoredStory` that casts a library
  candidate, the maker's write, the maker's change round, `keepWithoutLostLines`, `OneTapStory.write` and
  `OneTapStory.writeIdea` store the same sources rule's result.
- Check: `flutter test test/features/stories` → all pass; `wc -l` of the controller smaller than 647.

### T3 — E1: the part `one_tap`
- Behavior: Decisions 6–7; `git mv` the files (history), fix imports to go through entries
  (`../../writing/writing.dart`, `../../library/library.dart`, …), keep every key and text. Move the one-tap tests to
  `test/features/stories/one_tap/` (`one_tap_story_test.dart`, `one_tap_screen_test.dart`,
  `create_story_choices_test.dart`, `library_doors_test.dart`; shared fakes stay in `test/features/stories/writing/`
  and are imported from there); `story_types_screen_test.dart` stays (it covers the maker too) with fixed imports.
- Paths: `lib/features/stories/one_tap/**` (new), `lib/features/stories/writing/**` (moved out, entry and providers
  trimmed, `library_trip.dart` gains the collector and bar), `lib/features/stories/stories.dart` (export paths and the
  library comment naming the parts), `architecture-rules.json`, tests above, `test/app/app_test.dart`,
  `integration_test/one_tap_story_test.dart`, `integration_test/one_tap_idea_test.dart`, `test/eval/one_tap_eval.dart`
  (imports from `one_tap/one_tap.dart`).
- Check: `python3 scripts/check_boundaries.py` → only the level-2 diagram violation for `one_tap` until T4 (note it),
  `flutter analyze` clean, `flutter test test/features/stories test/app` → pass.
- Stop if: a moved file needs a `writing` internal that can't be exported through the entry without exporting `data/`.

### T4 — Docs, sizes and the decisions
- Behavior: Decision 8. Measure hand-written lines (`find lib/features/stories/<part> -name '*.dart' ! -name '*.g.dart' ! -name '*.steps.dart' | xargs wc -l`)
  for `writing`, `one_tap` and `stories`; write them into architecture §11 (with the date) and the ADR-0018 amendment.
  `docs/modules/stories.md` level-2 diagram: node `one_tap` with arrows to `writing`, `library`, `stage_sets`,
  `script` (and `drawings` as the other part rows show it). `CLAUDE.md`: the `stories` parts line (`one_tap` →
  `writing`, `library`, `stage_sets`, `script`) and "Batches" (this plan done once merged is noted by the close-out,
  not here; name it as current). `TASKS.md`: tick "E1 + E2" with a link to this plan and the measured lines; tick D9's
  "revisit `stories`" if `writing` < 8,000, otherwise say how far it is; the review line ticked if both of its plans are
  done. `docs/log.md` entry for 2026-12-21.
- Paths: `docs/modules/stories.md`, `docs/architecture/architecture.md`, `docs/architecture/adr/0018-parts-of-stories.md`,
  `docs/architecture/adr/0002-*.md` (if it lists the use cases), `CLAUDE.md`, `TASKS.md`, `docs/log.md`, the glossary
  if a term names `writing` for a moved concept ("One picture, one tap", "Create a story").
- Check: `python3 scripts/check_boundaries.py` → 0 violations (diagrams included); docs validator → conformant, 2 known
  warnings.

### T5 — Documentation impact (document-with-okf)
- Run `document-with-okf` as an impact check on the branch diff and apply its targeted updates (e.g. architecture §6's
  one-tap runtime view naming `writing`, module pages naming `OneTapStory`'s place).
- Check: docs validator; boundary check.

### T6 — Gates, review, device run, delivery
- Local gates (worktree, PATH from CLAUDE.local.md): `flutter pub get`; `python3 scripts/fetch_assets.py --check`;
  `dart run build_runner build` (no diff); `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`;
  `flutter analyze`; `flutter test`; `python3 scripts/check_boundaries.py`; `python3 scripts/check_spdx.py`;
  `scripts/check_licenses.sh`; the docs validator.
- `/code-review` at medium effort on the branch; fix confirmed findings (list unfixed ones in the PR).
- Device run: an own clone of the `Pixel_7` AVD (never the owner's AVDs or devices), cold boot, animations off,
  `DEVICE_SETTLE=".github/scripts/android_settle.sh <serial>"`, build once (`.github/scripts/write_test_entry.sh`,
  `flutter build apk --debug --target integration_test/suite_entry.dart`), run with `APP_BINARY=…
  .github/scripts/run_integration_tests.sh` the affected files: `one_tap_story_test`, `one_tap_idea_test`,
  `make_story_test`, `story_trip_test`, `story_versions_test`, `screen_hints_test`, `app_test`. Stop only processes
  this session started; delete the clone afterwards.
- Delivery: note the intent, push `feat/write-story-one-tap-part`, open the PR (title
  `refactor(stories): one WriteStory use case and the part one_tap`; body from `pr-summary`, links in head-commit
  form, no "Generated with" line), note the PR URL in the execution notes as a local, unpushed commit. Don't merge; the
  coordinator watches CI.

## Verification
| Acceptance | Check |
| --- | --- |
| E2: one write path, one sources rule | `write_story_test.dart` and the parity group (T1, T2); `grep` finds no `_withUsed`/`_writeBuilt`/`drawingsOf` call outside `WriteStory` and `StoryMaterial` in `writing` and `one_tap` |
| E2: no behaviour change | `story_maker_controller_test.dart`, `one_tap_story_test.dart`, the screen tests unchanged but for constructors and imports; the device run |
| E1: enforced part | `check_boundaries.py` 0 violations with `one_tap` in the map and the diagram |
| E1: no behaviour change | the moved widget tests (phone and tablet sizes), `app_test`, the device run |
| D9 | measured lines in §11, ADR-0018 and `TASKS.md` |
| All | CLAUDE.md gates; `/code-review`; CI `checks` and `platform` (Android) green on the PR (pending at hand-back) |

iOS: no native change, so the nightly run covers iOS (CLAUDE.md "Targets").

## Authority
Repository edits to the paths above plus adjacent tests and generated files; the local checks above; the Android
emulator clone (created and deleted by this session). VCS: branch `feat/write-story-one-tap-part`, commits, push, one
PR. No dependency change, no money, no accounts, no repo settings. Stop and hand back if a step needs an owner decision
CLAUDE.md reserves (a new top-level module, moved data ownership, an incompatible public interface change, money,
accounts). Blocking questions: none.

## Review
Revision 1 — self-review done (stranger test); approved by the owner's message of 2026-12-21 quoted above.

## Execution notes (nonbinding)
- Step 1 (before the plan): the plan review-fixes-one-tap-story closed on this branch (notes commit cherry-picked,
  `Done` line, old branch deleted after checking only its plan file differed).
- T1 done: `WriteStory` (`writing/domain/write_story_use_case.dart`), `StoryToWrite`, the end types,
  `writeStoryProvider`; `write_story_test.dart` 18 tests pass; `FakeScriptAuthor.castOptionalInWrite` added for the
  sources rule.
- T2 done: `StoryMakerController` (647 → 542 lines) and `OneTapStory` (577 → 512) call `WriteStory`;
  `makeNewVersion` and `_writeBuilt` gone, `story_doors.dart` uses `writeStoryProvider`'s `newVersion`; constructors
  of the two tests adapted; parity group "one write path (review E2)" in `one_tap_story_test.dart` (one-tap run, its
  "Try again", the maker's write and change round, the idea: same sources). `flutter test test/features/stories`:
  941 passed before the parity group, the three changed files 60 passed after it. Decision: the maker passes its cached
  request as `Future.sync(request)` so a synchronous throw still ends as `failed`.
- T3 done: the part `one_tap` (`one_tap/one_tap.dart`, domain: session and `OneTapStory`; presentation: the chooser,
  controller, screen, `oneTapStoryProvider`, `LibraryStoryDoors`), `parts.stories` gains `one_tap → script, library,
  stage_sets, writing`; `LibraryTripCollector` and `LibraryTripBar` moved into `writing/presentation/library_trip.dart`;
  tests moved to `test/features/stories/one_tap/`. Deviation from Decision 6: `CreateStoryChoices` and
  `createStoryChoicesProvider` stay in `writing` (the maker's own library switch uses them; `one_tap` reads them
  through the entry). `flutter analyze` clean; `flutter test test/features/stories test/app test/architecture`: 1,079
  passed; boundary check: only the expected level-2 diagram violation before T4.
- T4 + T5 done: `docs/modules/stories.md` (layout with five parts, the level-2 diagram with `one_tap`, "One write path",
  the session's ports, a new "One tap (part)" section holding "Create a story and the one-tap story"), ADR-0018
  amendment, ADR-0002 amendment's example, architecture §5 row, §6 (one-tap and trip runtime views, glossary rows) and
  §11 sizes, `CLAUDE.md` (parts line, Batches), `TASKS.md` (E1 + E2 ticked with the sizes, D9's line, the review line
  ticked), `docs/log.md`. Impact check (document-with-okf's targeted search over the bundle): no other page names the
  moved files. Sizes (hand-written, no generated files): `writing` 7,812 (from 9,422; below the mark), `one_tap` 1,885,
  `stories` 24,020. Docs validator conformant (2 known warnings); boundary check 0 violations.
- T6 review: `/code-review` medium found 2 important findings, both confirmed and fixed: (1) "Keep it without the
  line" on a first write lost the "Stop waiting" check (`keep` now takes `waiting` and returns `WrittenLate` after a
  quiet store, as `_keep` did); (2) a late change round in the review set the screen state only after the save, so a
  send started during the save could be overtaken (`WriteStory.changedStory` builds the changed story without storing
  it; `_changedWhileAway` shows it first, then stores it, as before). Tests: `keep` with `waiting`, `changedStory`.
- T6 gates: `fetch_assets.py --check` (20 verified), `build_runner build` (no diff), `dart format` (0 changed),
  `flutter analyze` (no issues), `flutter test` (3378 passed, 17 skipped, after the review fixes),
  `check_boundaries.py` (0 violations, 5 parts in `stories`), `check_spdx.py`, `check_licenses.sh` (permissive only),
  docs validator (conformant, 2 known warnings).
- T6 device run: own AVD `WriteStory_Phone` (config of `Pixel_7`, fresh data), cold boot, animations off,
  `DEVICE_SETTLE` (settled after 1 s); the suite built once after the review fixes; the affected files run with the
  CI runner (a copy that takes the file list): `app_test`, `make_story_test`, `one_tap_idea_test`,
  `one_tap_story_test`, `screen_hints_test`, `story_trip_test`, `story_versions_test` all passed on the first
  attempt. Emulator stopped, AVD deleted.
- Before push: intent to push `feat/write-story-one-tap-part` and open the PR.
- Pushed 89961a0 to `feat/write-story-one-tap-part`; PR https://github.com/AlSherif/kritzel-theater/pull/165 opened;
  CI run 50863210997, Platform run 50863211159 (CLA 50863211360). Merge and the `Done` line follow once CI is green.
- Done: merged as PR #165 (0cfd10e) after main (#163, #170) was merged in; CI and Platform green on 873f335. Not to be resumed.
