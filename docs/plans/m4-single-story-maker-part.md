---
type: Plan
title: "M4 · Single plan · The part maker in stories"
description: "The second of three single plans for the architecture review of the batch 'Lighting & looks' (owner, 2026-12-23: 'f1: yes ... plan in all of the fixes as recommended'): F1, the review's recommended option. A seventh enforced part stories/maker above writing gets 'Make a story' and its review, the controller, the maker's shared widgets and problems, the doors, the library trip, 'Translate this story's screen and the remembered way to create a story (about 2,750 lines). writing keeps the writer and the translator: ports, request, LLM formats, adapters, WriteStory, TranslateStory, the maker session's pure rules (about 7,300 lines, below D9's mark). one_tap uses maker. No behaviour change, no format change, no new module or module dependency; ADR-0018 amendment, parts.stories, the level-2 diagram and CLAUDE.md's parts line follow. Before M5 plan 2 at the latest, so M5's plans are revised against the new layout."
tags: [plan, review-fixes, stories, writing, maker, parts, d9, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T10:00:00Z }
contract_version: 3
plan_id: story-maker-part
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: aa0574f1f505fbaec78e33e8f86e2a14f19267f7
---
# M4 · Single plan · The part maker in stories

Ticket: none. Source: [architecture review "Lighting & looks"](../evaluations/architecture-review-lighting-looks.md)
(PR #186), finding F1. **The owner's decision**, 2026-12-23: "f1: yes F6: sure why not. plan in all of the fixes as
recommended". That approves F1's recommended option, a part `maker` above `writing`
(`maker → writing, library, stage_sets, script`; `one_tap → maker`), with no behaviour change. It is the second of
three single plans:
1. [review-fixes-lighting-looks](m4-single-review-fixes-lighting-looks.md);
2. this plan;
3. [editor-scene-looks](m4-single-editor-scene-looks.md).

It runs after plan 1 merges and before the M5 batch. It must merge before M5 plan 2 at the latest, which changes the
maker's screens. It also settles "Revisit `stories/writing` (D9)" in `TASKS.md`.

Mode **detailed**: a new enforced part (the part map, the level-2 diagram, `CLAUDE.md`, an ADR-0018 amendment), moves
of about 2,750 lines across a part boundary, and a part entry's exports split in two. No new top-level module, no new
module dependency, no data ownership change, no persisted format change. `stories.dart`'s exported names stay the
same; only the files they come from change. Runs in the worktree `../kritzel-theater-next`, branch
`feat/story-maker-part` from `origin/main`. The baseline above predates replace-real-drawings and plan 1; the executor
works on `main` as it is when it starts (T0).

## Outcome and scope
1. **The part `maker`**, `lib/features/stories/maker/`, holds the screens and the screen state around the writer:
   - "Make a story" (`StoryMakerScreen`), its review (`StoryReviewScreen`, `storyReviewRoute`) and its controller
     (`StoryMakerController` with the `Maker…` problems and `makerProblemOf`);
   - the shared writing widgets (`WritingProblemCard`, `writingColumn`, …);
   - the doors (`openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom`);
   - the library trip (`LibraryTrip`, `VisitLibrary`, `LibraryTripCollector`, `LibraryTripBar`, its provider and
     overrides);
   - "Translate this story"'s screen (`TranslateStoryScreen`, `openTranslateStory`, `translateStoryFrom`,
     `translateLabel`);
   - the remembered way to create a story (`CreateStoryChoices`, `createStoryChoicesProvider`).
   It uses `writing`, `library`, `stage_sets` and `script` through their entries.
2. **`writing` keeps the writer and the translator:**
   - the `ScriptAuthor` and `StoryTranslator` ports;
   - `StoryRequest`, modifiers, own lines, library candidates, look choices;
   - `WriteStory` and `TranslateStory`;
   - the maker session's pure rules (`story_session.dart`: `MakerInputs`, `briefOf`, `draftOf`, …; `WriteStory` uses
     them);
   - `StoryMaking`;
   - the LLM formats and adapters in `data/`;
   - its providers (`scriptAuthorProvider`, `storyMaterialProvider`, `writeStoryProvider`, `storyTranslatorProvider`,
     `translateStoryProvider`, `lookVocabularyProvider` and plan 1's overrides).
   It has no screens.
3. **`one_tap`** uses `maker` (the widgets, problems, doors, the review route, the trip bar and collector, the
   remembered choice) and `writing` (`WriteStory`, `StoryToWrite`, `MakerInputs`, …).
4. **No behaviour change:** same screens, keys, texts, routes, marks, costs and failure handling; the existing unit,
   widget and integration tests pass with only import changes (and file moves for the tests of moved code).
5. **D9 settled:** `writing` measured after the split against the mark of about 8,000 lines; the next mark recorded.

**Out of scope:** any change to what the writer is sent or how it answers; M5's gateway loop (M5 plan 1 later drops the
writer's and the translator's send-retry-repair loops from `writing/data`); the `sharing` part; renaming the moved
widgets (`writing…` names stay, Decision 4).

## Repository and architecture
- **The part today** (at the baseline; plan 1 changes `story_request.dart`, `story_material.dart`, `staging_mapping.dart`
  and `look_vocabulary_provider.dart` a little): `lib/features/stories/writing/`, 10,040 hand-written lines.
  - Its entry `writing/writing.dart` (139 lines) exports the names `one_tap`, `stories.dart` and the tests use.
  - `one_tap` imports `writing.dart` only.
  - `stories.dart` exports from `writing/presentation/…`: `openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom`,
    `translateStoryFrom`, `LibraryTrip`, `VisitLibrary`, `LibraryTripBar`, `LibraryTripCollector`,
    `visitLibraryProvider`, `visitLibraryOverrides`, `StoryMakerScreen`, and from `writing/domain`/`presentation` the
    writer's providers and `lookVocabularyOverrides`/`lookVocabularyProvider`/`UnwiredLookVocabulary`.
  - `lib/app` uses these names through `stories.dart` only (`library_home_screen.dart`, `library_trip_wiring.dart`,
    `app.dart`).
- **To move, with their lines at the baseline:**

  | File | Lines |
  | --- | --- |
  | `writing/presentation/story_maker_screen.dart` | 796 |
  | `story_review_screen.dart` | 653 |
  | `story_maker_controller.dart` | 548 |
  | `writing_widgets.dart` | 230 |
  | `translate_story_screen.dart` | 187 |
  | `story_doors.dart` | 172 |
  | `library_trip.dart` | 95 |
  | `writing/data/create_story_choices.dart` | 61 |
  | `createStoryChoicesProvider` (from `writing_providers.dart`) | 2 |
  | **Total** | about 2,750 |
- **Couplings that decide the cut** (found with `grep -rlw` over `lib/`):
  - `translate_story_screen.dart` opens `storyReviewRoute` after a translation, and the review opens it. So the screen
    must sit with the review, while the translation's port, use case, LLM format and adapter stay in `writing`.
  - `writing_widgets.dart`'s `WritingProblemCard` takes a `MakerProblem` (declared in `story_maker_controller.dart`).
    Its other users are the maker's screens, the translate screen and `one_tap`. So the widgets and the problems move
    together.
  - `story_session.dart` (`MakerInputs`, `briefOf`, `draftOf`, `storyWith`, `newVersionOf`, `canWrite`, `surpriseSeed`,
    `maxMakerPromptLength`) is used by `WriteStory` and `one_tap`. It stays in `writing`.
  - `StoryMaking` is used by `WriteStory`'s `StoryToWrite`. It stays in `writing`.
  - `createStoryChoicesProvider` and `CreateStoryChoices` (a device preference) are used only by the maker's screen, the
    doors and `one_tap`. They move.
  - After the move nothing left in `writing` imports a moved file (T2 checks it with a grep).
- **Boundaries:** `architecture-rules.json` `parts.stories` today has:
  - `script`, `ai_wishes` (both at the bottom);
  - `stage_sets → script`;
  - `library → script, stage_sets`;
  - `writing → script, library, stage_sets, ai_wishes`;
  - `one_tap → script, library, stage_sets, writing`;
  - `sharing → script, library, stage_sets`.
  The checker compares the `%% arch:level-2 stories` diagram in `docs/modules/stories.md` with the part graph.
- **Tests at the baseline:** `test/features/stories/writing/` holds the maker's tests:
  - `story_maker_controller_test.dart`;
  - `story_maker_screen_test.dart`;
  - `story_types_screen_test.dart`;
  - `create_story_choices_test.dart`;
  - `versions_and_translation_test.dart` (the translate screen, the review's "new version" and `translateStoryFrom`).
  It also holds the writer's tests and the shared fakes (`fake_script_author.dart`, `fake_find_figures.dart`,
  `writing_fixtures.dart`, `look_vocabulary_fixture.dart`). `test/features/stories/one_tap/` imports from `writing`'s
  files.
  Integration tests (`make_story_test`, `story_trip_test`, `story_versions_test`, `one_tap_*`) use the app or
  `stories.dart`.

```mermaid
flowchart LR
  subgraph stories_["stories"]
    one_tap["one_tap (changed: + maker)"]
    maker["maker (new part)<br/>StoryMakerScreen, StoryReviewScreen, StoryMakerController<br/>Maker problems, writing widgets, doors, library trip<br/>TranslateStoryScreen, CreateStoryChoices"]
    writing["writing (changed: no screens)<br/>ScriptAuthor, StoryRequest, modifiers, own lines, candidates<br/>WriteStory, TranslateStory, StoryTranslator, maker session rules<br/>data/: LLM formats, adapters"]
    library["library"]
    stage_sets["stage_sets"]
    script["script"]
    ai_wishes["ai_wishes"]
  end
  one_tap -- "widgets, problems, doors, review route, trip, choices" --> maker
  one_tap -- "WriteStory, StoryToWrite, MakerInputs" --> writing
  maker -- "WriteStory, TranslateStory, session rules, providers" --> writing
  maker -- "Story, StoryLibrary" --> library
  maker -- "StageSetLibrary, StageSetId" --> stage_sets
  maker -- "script model" --> script
  writing --> library
  writing --> stage_sets
  writing --> script
  writing --> ai_wishes
```

## Decisions
| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | The part and its arrows | `lib/features/stories/maker/` with `data/` (`create_story_choices.dart`), `presentation/` (the moved screens, controller, widgets, doors, trip, translate screen, and a new `maker_providers.dart` with `createStoryChoicesProvider`) and the entry `maker/maker.dart` (exports with `show`, never `data/`). `architecture-rules.json`: `"maker": ["script", "library", "stage_sets", "writing"]` (only arrows the code uses: if a moved file needs no `script` import, leave `script` out and say so); `one_tap` gains `"maker"`. No `maker → ai_wishes` (the wishes stay inside `WriteStory`). `CreateStoryChoices` keeps its preference key and format exactly (the remembered choice survives the update; no data migration, the data stays `stories`', isaqb G5). With `maker`, `stories` has seven parts and the planned `sharing`, eight: still graspable on one level. | The review's recommended option, decided by the owner. `maker` sits above `writing` because its screens call the writer and the translator; `one_tap` sits above both because its screens open the maker and share its widgets. |
| 2 | Where translation's screen goes | `translate_story_screen.dart` moves to `maker/presentation/`; `TranslateStory`, `StoryTranslator`, `OpenRouterStoryTranslator`, `translation_format.dart` and `translateStoryProvider` stay in `writing`. | The screen opens the review and the review opens it (a cycle if they are split across `maker` and `writing`). Rejected: a callback for the review route in the translate screen (adds a seam only to keep a screen in a part that otherwise has none). The review's alternative "a part `translation`" isn't needed: its logic is about 520 lines and M5 plan 1 shrinks it. |
| 3 | Where the maker's problems go | `MakerProblem` and its subclasses and `makerProblemOf` move with the controller to `maker/presentation/story_maker_controller.dart` (unchanged); the translate screen and `WritingProblemCard` move with them. | They describe what a screen shows (a widget picks texts by them); nothing in `writing` uses them after the move. |
| 4 | Names | Keep every class, function, key and file name (`writing_widgets.dart`, `WritingProblemCard`, `writingColumn`, …), only the folders change. | No behaviour change and the smallest diff to review; a rename is a separate concern if ever wanted. |
| 5 | Entries | `writing/writing.dart` drops the moved names and keeps (and, where `maker` needs them, adds with `show`) what `maker` and `one_tap` use from `writing` (e.g. `MakerInputs`, `briefOf`, `canWrite`, `surpriseSeed`, `maxMakerPromptLength`, `newVersionOf`, `StoryMaking`, `WriteStory` and its results, `TranslateStory`, `TranslationNotStored`, `withoutRecordings`, the translator's problem types, the providers). `maker/maker.dart` exports what `one_tap` and `stories.dart` use. `stories.dart` takes the moved names from `maker/…` paths; its exported names stay identical (checked by a diff of the export names, T3). `docs/modules/stories.md` "Internal layout" and the library comments of the entries name the parts. | The part pattern of ADR-0018 and E1. |
| 6 | Tests | `git mv` the maker's tests to `test/features/stories/maker/` (`story_maker_controller_test.dart`, `story_maker_screen_test.dart`, `story_types_screen_test.dart`, `create_story_choices_test.dart`, `versions_and_translation_test.dart`); the shared fakes stay in `test/features/stories/writing/` and are imported from there; `one_tap` tests fix their imports. No expectation changes. | Tests sit with the part they test; moving fakes would churn both folders. |
| 7 | Docs | ADR-0018 amendment "The part `maker`" (F1: what moved, the two couplings of Decisions 2 and 3, the sizes, the next mark); `docs/modules/stories.md` (internal layout with seven parts, the level-2 diagram with `maker` and its arrows and `one_tap → maker`, a new "Maker (part)" section with the text that now describes the maker inside "Writing (part)", "Size (D9)"); architecture §5 `stories` row and §11 sizes; `CLAUDE.md` parts line (`maker` → `writing`, `library`, `stage_sets`, `script`; `one_tap` → `maker`, `writing`, `library`, `stage_sets`, `script`) and "Batches" line; `TASKS.md` (tick F1 and D9's line with the sizes); `docs/log.md`. The next mark for `writing`: about 8,000 lines again, revisited by the review after M5 (the gateway's loop drops lines first). | Refines ADR-0018; no new ADR. |

Nonblocking assumption: a moved file that needs a `writing` internal not yet in `writing.dart` gets it exported with
`show`, as long as it isn't from `data/`. A file that would need `writing/data/` stops T2 (see "Stop if").

## Tasks
Commit after each task (Conventional Commits, scope `stories` or `docs`; no Co-Authored-By or session lines) and
append a line to the execution notes.

### T0 — Start
- Behavior: close plan 1 on this branch if its notes commit is unpushed (CLAUDE.md "Batch pipeline": cherry-pick, the
  `Done` line, `-D` of its local branch after checking that only its plan file differed). Create
  `feat/story-maker-part` from `origin/main`. Re-run the coupling greps of "Repository and architecture" on `main` and
  note any new user of a moved name (e.g. from plan 1 or replace-real-drawings).
- Check: `python3 scripts/check_boundaries.py` → 0 violations on `main`.

### T1 — Measure and list
- Behavior: write into the execution notes the hand-written line counts of `writing` and of each file to move
  (`find … ! -name '*.g.dart' ! -name '*.steps.dart' | xargs wc -l`), and the names `stories.dart` exports (a sorted list, to compare in T3).
- Check: the notes hold both lists.

### T2 — The part `maker`
- Behavior: Decisions 1–5. `git mv` the files (history kept). Fix imports to go through the entries
  (`../../writing/writing.dart`, `../../library/library.dart`, `../../stage_sets/stage_sets.dart`, `../../script/script.dart`).
  Move `createStoryChoicesProvider` into `maker/presentation/maker_providers.dart`. Keep every key and text.
- Paths: `lib/features/stories/maker/**` (new), `lib/features/stories/writing/**` (files moved out, entry and providers
  trimmed), `lib/features/stories/one_tap/**` (imports), `lib/features/stories/stories.dart` (export paths, library
  comment), `architecture-rules.json`.
- Check: `grep -rln "story_maker_screen\|story_review_screen\|story_maker_controller\|writing_widgets\|translate_story_screen\|story_doors\|library_trip\|create_story_choices" lib/features/stories/writing` → nothing;
  `python3 scripts/check_boundaries.py` → only the level-2 diagram violation for `maker` until T4 (note it);
  `flutter analyze` → no issues.
- Stop if: a moved file needs something from `writing/data/` (only `create_story_choices.dart` moves out of `data/`);
  or a file left in `writing` needs a moved one (a cycle). Note it and hand back: the cut is then wrong.

### T3 — Tests
- Behavior: Decision 6. Compare `stories.dart`'s exported names with T1's list: identical.
- Paths: `test/features/stories/maker/**` (moved), `test/features/stories/writing/**`, `test/features/stories/one_tap/**`,
  `test/app/**` and `test/eval/**` where they import moved files (imports only).
- Check: `flutter test test/features/stories test/app test/architecture` → pass with only import and path changes
  (`git diff -M --stat` shows the test files as renames with small changes).

### T4 — Docs, sizes and the decision
- Behavior: Decision 7. Measure `writing`, `maker`, `one_tap` and `stories` after the split, and write the numbers with
  the date.
- Paths: `docs/modules/stories.md`, `docs/architecture/architecture.md`, `docs/architecture/adr/0018-parts-of-stories.md`,
  `CLAUDE.md`, `TASKS.md`, `docs/log.md`, the glossary if a term names `writing` for a moved concept ("Make a story",
  "the library trip", "Translate this story").
- Check: `python3 scripts/check_boundaries.py` → 0 violations (diagrams included); the docs validator → conformant,
  the known warnings only.

### T5 — Documentation impact (document-with-okf)
- Run `document-with-okf` as an impact check on the branch diff and apply its targeted updates (e.g. architecture §6's
  runtime views that name `writing` for the maker or the trip; the M5 plans are not edited, see T6).
- Check: docs validator; boundary check.

### T6 — Notes for M5
- Behavior: add one line under the M5 batch in `TASKS.md`. It says that M5 plans 1–3 are revised against the new
  layout before they run, and that their paths in `writing/presentation/…` now lie in `maker/presentation/…`. It names
  the files. The M5 plans themselves are not edited here: their revision is the M5 batch's own step.
- Check: the line is there with links.

### T7 — Gates, review, device run, delivery
- Local gates: as in `CLAUDE.md` "Build & test" (`flutter pub get`, `fetch_assets.py --check`, `build_runner build` (no
  diff), `dart format …`, `flutter analyze`, `flutter test`, `check_boundaries.py` and `--self-test`, `check_spdx.py`,
  `check_licenses.sh`, the docs validator).
- `/code-review` at medium effort on the branch; fix confirmed findings (list unfixed ones in the PR).
- Device run (Android only; no native change):
  - an own clone of the `Pixel_7` AVD, cold boot, animations off, `DEVICE_SETTLE`;
  - build once (`write_test_entry.sh`, `flutter build apk --debug --target integration_test/suite_entry.dart`);
  - run with the CI runner the affected files: `make_story_test`, `story_trip_test`, `story_versions_test`,
    `one_tap_story_test`, `one_tap_idea_test`, `screen_hints_test`, `app_test`;
  - stop only the processes this session started, and delete the clone.
- Delivery:
  - note the intent in the execution notes;
  - push `feat/story-maker-part`;
  - open the PR: title `refactor(stories): the part maker above writing`, body from `pr-summary`, head-commit links, no
    "Generated with" line;
  - note the PR URL and run ids as a local, unpushed commit.
  Don't merge.

## Verification
| Acceptance | Check |
| --- | --- |
| Enforced part `maker` | `check_boundaries.py` 0 violations with `maker` in `parts.stories` and in the level-2 diagram |
| `writing` has no screens | `find lib/features/stories/writing/presentation -name '*.dart'` lists only providers; the grep of T2 |
| No behaviour change | the moved and existing tests unchanged but for imports; `stories.dart`'s names identical (T3); the device run |
| D9 | measured lines in §11, ADR-0018, `docs/modules/stories.md` and `TASKS.md`; `writing` below about 8,000 |
| All | `CLAUDE.md` gates; `/code-review`; CI `checks` and `platform` (Android) green on the PR (pending at hand-back) |

iOS: no native change; the nightly run covers it.

## Authority
- Edits: the repository paths above, plus adjacent tests and generated files.
- Checks: the local checks above; the Android emulator clone, created and deleted by this session.
- VCS: branch `feat/story-maker-part`, commits, push, one PR. No merge.
- Not allowed: dependency changes, money, accounts, repo settings.
- Stop and hand back on a cut that needs a cycle or `writing/data/` from `maker` (T2), or anything `CLAUDE.md` reserves
  for the owner.

Blocking questions: none.

## Open questions (with the default used if the owner doesn't answer)
- **Q1 · Translation's screen in `maker`:** the review counted translation (about 700 lines) as staying in `writing`.
  This plan moves its screen (187 lines) to `maker`, because the screen and the review open each other (Decision 2).
  The port, use case, format and adapter stay in `writing`. Default: as planned. The alternative is to keep the screen in
  `writing` and give it the review route as a callback: one seam more, and `writing` keeps one screen.

## Review
Revision 1 — self-review done (stranger test). `isaqb-software-architect` check in planning mode on 2026-12-23 over the three plans: sound, no new module, module arrow, cycle or data ownership change; `stories` stays at seven enforced parts (eight with the planned `sharing`). Six low findings, all folded in: G1 `removeMarked` refuses reserved marks and a guard test keeps it in `lib/app/developer` (plan 1, Decision 4); G2 `LightTags`' admission named by its two kinds (plan 1, Decision 1); G3 the writer's light source kinds named once in `stories/script` later (a `TASKS.md` line); G4 the exported `TheaterLookVocabulary` constructor and `TheaterProbe.active` changes recorded as intended (plans 1 and 3); G5 the remembered way to create a story keeps its preference key (plan 2, Decision 1); G6 `StageLighting` stays inside `stage` (plan 3, Decision 5). Approved by the owner's decision of
2026-12-23 quoted above; the open question has a default and blocks nothing.
The written plans with their defaults were approved by the owner on 2026-12-23 ("Okay", answering "Do you approve the three plans in PR #188 with these defaults?").

## Execution notes (nonbinding)
- T0 (2026-12-23): branch `feat/story-maker-part` from `origin/main` fd051e6d with plan 1's `Done` commit 7a48aee1 (its local branch already gone). Coupling greps on `main`: no new user of a moved name since the plan (plan 1 changed only files that stay in `writing`; `lib/app` reaches the moved names only through `stories.dart`; tests: `one_tap_story_test`, `one_tap_screen_test`, `story_eval_test`, `story_eval_dry_run_test` import `writing` files directly). Adjustment: `stories.dart` also exports `lookVocabularyOverridesFrom` (plan 1); it stays in `writing`. `check_boundaries.py` → 0 violations, 6 parts in `stories`. Pre-existing working-tree changes: none.
- T1: `writing` 10,048 hand-written lines (`find lib/features/stories/writing -name '*.dart' ! -name '*.g.dart' ! -name '*.steps.dart'`); to move: `story_maker_screen` 796, `story_review_screen` 653, `story_maker_controller` 548, `writing_widgets` 230, `translate_story_screen` 187, `story_doors` 172, `library_trip` 95, `data/create_story_choices` 61 = 2,742 (+ the 2-line provider); `one_tap` 1,885; `stories` 29,344. `stories.dart` exports 82 entries: `<all of script/script.dart>` AiWishesScreen LibraryStoryDoors LibraryTrip LibraryTripBar LibraryTripCollector MakeStoryOnStageSet OpenStory PaperScreenBase PlacedFigure PlacedFigureId PlacedScreenLight PlateScreenBase PlateScreenLight PlayableStories PlayableStory SampleStories ScreenBase ScreenCountBadge ScreenDirection ScreenId ScreenLight ScreenWay ScriptedStory ShowFigure ShowStage StageRole StageScreen StageSet StageSetCanvas StageSetCasting StageSetCatalog StageSetFromImageScreen StageSetId StageSetLimits StageSetShowImages StageSetsTab StoriesTab Story StoryAudience StoryBrief StoryBriefLimits StoryContent StoryEditing StoryId StoryLibrary StoryMakerScreen StoryNotSaved StoryStage StoryUnreadable TryStageSet UnwiredLookVocabulary UnwiredStoryEditing UnwiredStoryStage VisitLibrary lookVocabularyOverrides lookVocabularyOverridesFrom lookVocabularyProvider makeNewStoryFrom makeStageSetDrafts makeStageSetFromImages openCreateStory openStoryDraft openStoryMaker playableStoriesProvider sampleStoriesProvider scriptAuthorProvider showScreenChooser showStageSetsOf stageSetCasting stageSetCatalogProvider stageSetsFocusProvider storiesResourceUsageProvider storiesUsageOverrides storyEditingOverrides storyEditingProvider storyLibraryProvider storyStageOverrides storyStageProvider translateStoryFrom visitLibraryOverrides visitLibraryProvider.
- T2: `git mv` of the seven presentation files and `data/create_story_choices.dart` to `lib/features/stories/maker/`; `createStoryChoicesProvider` in the new `maker/presentation/maker_providers.dart`; the entry `maker/maker.dart`; `writing.dart` drops the moved names and adds to its `story_session.dart` show list what the moved files use (`backgroundFigureName`, `changeRequestsOf`, `finishedOf`, `keepInBackgroundRequest`, `linesOf`, `maxMakerLineLength`, `maxMakerOwnLines`, `speakerName`, `storyWith`, `takenOutOfBackground`, `withinMakerLimits`; all pure rules, none from `data/`); `one_tap` imports split between `maker.dart` and `writing.dart` (its domain file needs only `writing`); `stories.dart` export paths and library comment; `parts.stories` gains `maker → script, library, stage_sets, writing` (all four used: `script` by the maker screen, review, controller and doors) and `one_tap → … maker`. Comments naming `writing` for moved concepts fixed (`lib/app/library_trip_wiring.dart`, `one_tap.dart`, `library_doors.dart`, `stories_tab.dart`). Grep of T2 → nothing; `flutter analyze lib` → no issues (tests follow in T3); `check_boundaries.py` → 1 violation, the level-2 diagram lacks `maker` (until T4). No stop condition hit: no moved file needs `writing/data/`, nothing left in `writing` imports a moved file.
- T3: `git mv` of the five maker tests to `test/features/stories/maker/`; their fixture imports point to `../writing/…` (the shared fakes stay); package imports of the moved files fixed; `one_tap_story_test` and `one_tap_screen_test` import the moved files' new paths; `story_maker_controller_test` drops its now-redundant `story_session.dart` import (the names come through `writing.dart`). `git diff -M --stat`: 7 files, 16+/14-, all renames with import changes only. `stories.dart`'s exported names: identical to T1's list (82, diff empty). `flutter analyze` → no issues; `flutter test test/features/stories test/app test/architecture test/tool` → 1,407 passed.
- T4: measured after the split (2026-12-23, hand-written, no `*.g.dart`/`*.steps.dart`): `writing` 7,283, `maker` 2,790, `one_tap` 1,886, `stories` 29,370 (`stage_sets` 8,560, `library` 4,448, `script` 3,731, `ai_wishes` 536). Docs: ADR-0018 amendment "The part `maker`"; `docs/modules/stories.md` (seven parts in the internal layout with a `maker/` bullet and `writing/` without screens, the level-2 diagram with `maker` and its arrows, a new "Maker (part)" section heading the maker's three subsections, "Size (D9)" settled, the trip and one-tap texts name `maker`); architecture §5 `stories` row, §6 trip sequence (`stories/maker`), §11 sizes, the glossary rows "Make a story" and "Review" (part `maker`); `CLAUDE.md` parts line and "Batches" line (plan 1 merged as PR #192, this plan built); `TASKS.md` F1, D9 and the writer-looks follow-up ticked with the sizes; `docs/log.md`. Adjustment: the glossary lives in architecture §12 as well as `docs/glossary.md`; only §12 named the part. `check_boundaries.py` → 0 violations (7 parts in `stories`, diagrams included); OKF validator → conformant, the 3 known warnings.
- T5: `document-with-okf` impact check (targeted update) over the branch diff: searched `docs/` (plans, evaluations and the log left out as records) for the moved files' old paths and for `writing` naming the maker, the review, the trip or the doors: architecture §6 and the glossary rows were already fixed in T4; ADR-0005 and the §12 rows "Story request", "Own lines" and "Change round" name `writing` for the writer, still right; other module pages name no moved concept. One fix: the `maker/` bullet in `docs/modules/stories.md` names `openStoryInReview` again (dropped by T4's rewrite). Validator → conformant, 3 known warnings; boundary check → 0 violations.
- T6: one line under the M5 batch in `TASKS.md`: plans 1–3 are revised against the part `maker` before they run, naming the moved files (`maker/presentation/…`, `maker/data/create_story_choices.dart`), plan 2's review chip in `story_review_screen.dart`, plan 3's prompt screen fixes in `story_maker_screen.dart`, and what stays in `writing` (plan 1's adapters, `WriteStory`, `TranslateStory`, the providers); the M5 plans are not edited. Found by grep: the M5 plans name `stories/writing/presentation` once (plan 2, T2) and `stories/writing` for the prompt screen (plan 3).
- T7 gates (2026-12-23, on 4eac09c7): `flutter pub get` ok; `fetch_assets.py --check` 20 pinned files verified; `build_runner build` no diff; `dart format` 0 changed; `flutter analyze` no issues; `flutter test` 3,937 passed, 22 skipped; `check_boundaries.py` 0 violations (7 parts in `stories`) and `--self-test` passed; `check_spdx.py` 0 without header; `check_licenses.sh` permissive only; OKF validator conformant (3 known warnings). `/code-review` at medium effort on the branch: no findings.
- T7 device run (Android, no native change): an own AVD clone `Pixel_7_makerpart` (config of `Pixel_7`, fresh data, arm64 API 34), cold boot (`-wipe-data -no-snapshot`), animations off, `android_settle.sh` as `DEVICE_SETTLE`; one debug APK of `suite_entry.dart`; the CI runner (a copy limited to the affected files) → all 7 passed on the first attempt: `app_test` 10 s, `make_story_test` 46 s, `one_tap_idea_test` 18 s, `one_tap_story_test` 80 s, `screen_hints_test` 43 s, `story_trip_test` 21 s, `story_versions_test` 22 s; 15 screenshots. Emulator stopped, clone deleted.
- T7 delivery intent: push `feat/story-maker-part`, open the PR `refactor(stories): the part maker above writing`; no merge.
- T7 delivery result: pushed `feat/story-maker-part` at b0dc77ff0cbc017b1639eb06993b237f5d2f81cd; PR https://github.com/AlSherif/kritzel-theater/pull/193 (body from `pr-summary`, head-commit links); runs on that head: CI 51401393046, Platform 51401393381, CLA 51401393632 (completed). Not merged; this notes commit stays local and unpushed.
- Done: 2026-12-23, merged as PR #193 (merge commit fb8b51fe) after CI passed on b0dc77ff (the Android tablet 3/3 job reran once: `cut_out_model_test` hit its 30 s cut-assist wait on the emulator, an unrelated timing flake; green on the rerun); branch deleted, main pulled. Not to be resumed.
