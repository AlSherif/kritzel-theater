---
type: Plan
title: "M4 · One-tap story · 1/8 · The scan chain as use cases"
description: "Review D1's groundwork, without a visible change: the steps of the scan chain move out of screens and ChangeNotifiers into use cases (ADR-0002 amendment): in drawings the straightening of a photo (scanning), one AI scan of a drawing (ai_scan) and the figure proposals and their save with the cut assist (review); in stories the core of 'stage set from pictures' (the plates, the taken-out figures, the save with its flat images) without a BuildContext; the existing screens and controllers call them. The stage set editor screen (1,529 lines) is split into its panels (D9). One appOverrides() in lib/app for main.dart and the tests, a test that every port provider is wired, fail-safe unwired defaults (D6). A docs and checker pass (D8): architecture §4 and §11, CLAUDE.md's parts of stories, material_ui, record, audioplayers and url_launcher in domainForbidden with a self-test case. A docs-only ADR-0026 'Robustness and extensibility' (the owner's rule for the whole application, 2026-12-20) with a principle line in CLAUDE.md and the architecture doc, and its first implementation in the central contract: story format v4 (additive) whose reader keeps unknown fields and steps, opens a newer version's story as far as it understands it, and takes open system marks. No AI spend."
tags: [plan, drawings, stories, app, architecture, use-cases, refactor, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: chain-use-cases
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 1/8 · The scan chain as use cases

Ticket: none. TASKS.md, M4, "Batch "One-tap story", first" (its D1, D6 and D8 parts; the one-tap flow itself is plan 2)
and the batch line's D9 rules. Inputs: the [architecture review of "Story writing"](../evaluations/architecture-review-story-writing.md)
(D1, D6, D8, D9), [ADR-0002](../architecture/adr/0002-module-layout.md)'s amendment of 2026-12-20 (the use case rule,
the owner: "yes to the use case rule and D1–D9 as proposed. and make sure all findings have a planned fix somewhere in
the roadmap"), [ADR-0017](../architecture/adr/0017-ai-scan.md), [ADR-0025](../architecture/adr/0025-cut-assist-on-device-model.md),
[ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md). Batch plan 1 of 8. Mode **detailed**: it
moves processes across layers in two modules and changes how unwired ports fail; behaviour must stay the same.

**Why plan 1 of the backlog's item 1 is split in two (batch decision):** the TASKS line "the one-tap story from a
picture" holds D1 (M–L), D6, D8, C9 and the new flow. Moving the processes first, with the existing screens and tests
as the proof that nothing changed, keeps each PR reviewable and gives plan 2 a stable base; plan 2 then composes the
steps into the chain and builds the new flow. The batch has 8 plans: the backlog's 8 items with the first split in two,
and the last (the effects on a real older tablet) moved out to the single plan
[tablet-effects](m4-single-tablet-effects.md) after the batch "Lighting & looks" (owner, 2026-12-20).

## Rules for every plan of this batch
The other seven plans refer to this section.
- **Use case rule** (ADR-0002 amendment): a process a plan adds or changes runs as a use case in the owning module's or
  part's `domain/` (`…_use_case.dart`): plain Dart, its ports as constructor arguments, results or a progress stream,
  cancellable where long, typed failures, never a `BuildContext`, `Navigator`, widget or `Ref`. Screens and controllers
  keep only UI state (what is shown, screen order, dialogs, the parent gate). The provider that builds a use case lives
  in `presentation/` (or `lib/app` for ports the shell wires). A use case other modules call is exported with `show`.
- **D9:** a new flow in `stories/writing` gets its own session in `writing/domain` and its own controller (the pattern of
  `story_session.dart` and `story_maker_controller.dart`), not branches in the maker; mouths go into
  `theater/stage/presentation/figure_component.dart`, not `theater_game.dart`; the stage set editor screen is split into
  its panels by this plan; `stories` is revisited when `writing` passes about 8,000 hand-written lines (the close-out of
  plan 8 measures it).
- **UI:** every changed screen has widget tests at a phone and a tablet size, portrait and landscape, in German and
  English; every new user flow has an integration test in `integration_test/` (Android phone and tablet in the PR's CI;
  iOS in the nightly run; a local iOS run only for native changes). Strings only in `lib/core/l10n/app_en.arb` and
  `app_de.arb`. Big touch targets (at least 48 dp, the app's 64–80 dp for main actions).
- **AI:** every send goes through `ai_access` after `ensureAiSend` (consent and the cost gate, with an estimate that
  covers every send of the tap); only the cropped paper area or a cut-out figure and text leave the device, with
  `data_collection: deny`; nothing the AI returns is cut or dropped (owner's rule: request lower limits than storage).
  Paid live checks only within the plan's cap on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat
  ~/.config/kritzel-eval/openrouter.key)"`, never printed), the key's usage noted before and after in the execution notes;
  stop at the cap.
- **Formats:** one story storage format change in this batch: this plan's additive v4 (T7: open system marks, unknown
  fields and steps kept, newer versions opened as far as understood; the migration changes only the version number).
  No other script or story format change; the batch "Lighting & looks" bumps to v5 after it. Other persisted records (drift schemas, the parts record, a description format) may change with a version
  bump, a migration and tests, decided and documented by the executing session.
- **Robustness and extensibility** (ADR-0026, written by this plan, owner 2026-12-20): every reader this batch adds or
  changes (a saved format, an import, an AI answer, a definition file) accepts and keeps well-formed values it doesn't
  know (marks, tags, ids, kinds with a fallback) and fields it doesn't know (kept beside the typed model and written
  back unchanged), opens a newer version's document as far as it understands it, ignores what it can't use, and
  rejects only what is broken or unsafe; an exemption (a cache rebuilt from other data, a device preference) is named
  in the plan with its reason; new vocabularies are open ids with known constants, not closed enums, wherever that is safe.
- **Delivery:** the batch pipeline of `CLAUDE.md` (branch `feat/<plan_id>`, resumable execution notes, `/code-review`
  at medium effort, PR from `pr-summary` with head-commit links, CI green, merge commit, next plan's branch).

## Outcome and scope
- **Outcome:**
  - `drawings`:
    - `scanning/domain/straighten_photo_use_case.dart`: a photo (`PickedPhoto`) and optional corners → paper found
      (`findPaper`), straightened (`straighten`) and stored (`DrawingLibrary.addDrawing`); results `Straightened(drawing)`,
      `PaperNotFound(detection)` (no corners given and `found == false`), `PhotoUnreadable`; the photo is discarded as
      today. `ScanSession` calls it for its find and save steps (its queue, back and skip rules stay in the session).
    - `ai_scan/domain/analyze_drawing_use_case.dart`: one drawing → `estimate` and `analyze` (`canStoreAnalysis` →
      `DrawingAnalyzer.analyze` → `DrawingLibrary.applyAnalysis`), results `Analysed(StoredAnalysis)` or
      `AnalyzeFailed(AnalysisFailure)` (`AnalysisNotStored`, `AnalysisImageUnusable` as today). `AiScanRun` keeps its
      list state and calls it per picture.
    - `review/domain/figure_proposals_use_case.dart`: `proposeFigures(drawing, {mode, aiFoundOnly, references})`
      (prepare → segment → `figuresFromCandidates` → `assistCut` with the stored record and the `FigureModel`, the
      fallback `withFindings`) and `saveFigures(drawing, figures, {mode})` (`cutOut` → `saveFigures`/`addFigures` →
      `applyAnalysisTo` → the plate refresh). `ReviewController.load`, `findAgain` and `save` call them; the editing
      session, tools and notes stay in the controller.
  - `stories/stage_sets`:
    - `domain/stage_set_from_pictures_use_case.dart`: per picture a `PlateChoice` from the parts taken out
      (`BackgroundPlates.makePlate`, `takenOutFigures`), a stage set draft from choices and hints (`draftTitleAndSetting`,
      one screen per picture, ways to the right), and `save` (store, then paint each screen's flat and tile images, as
      `_saveEach` and the editor's save do), returning the saved `StageSet`; `takenOutFigures` and `startingRole` move
      from `presentation/` to `domain/`. `makeStageSetFromImages` (both paths), `StageSetFromImageScreen._next` and the
      editor's save call it.
    - `domain/picture_stage_sets.dart`: the pure query "which stage sets show this picture" (now in `_stageSetOf` of
      `writing/presentation/story_doors.dart`), used by the doors.
    - `presentation/stage_set_editor_screen.dart` split into its panels (D9), no behaviour change.
  - `lib/app/app_overrides.dart`: `appOverrides()` = today's `usageOverrides()`, `stageOverrides()`, `editorOverrides()`;
    `lib/main.dart` and every integration test that wires the app use it; `test/app/app_overrides_test.dart` checks that
    each port provider resolves to a wired implementation; unwired defaults fail (D6).
  - **Story format v4** (T7, Decision 12, ADR-0026's first implementation): open system marks, unknown fields kept,
    unknown steps kept and skipped, a newer version's story opened read-and-play with a notice.
  - D8: architecture §4 and §11, `CLAUDE.md` ("Parts inside a module": `writing` exists), `architecture-rules.json`
    `domainForbidden` with `material_ui`, `record`, `audioplayers`, `url_launcher`, and a `material_ui` case in
    `scripts/check_boundaries.py --self-test`.
- **Acceptance:** every existing unit, widget and integration test passes unchanged (except imports and the wiring
  call); each new use case has unit tests with fakes of its ports (success, each failure, cancellation where it has
  one); no `BuildContext`, `Navigator`, widget or `Ref` in any new `domain/` file (the boundary check's purity rule);
  an unwired `resourceUsageProvider` or `stageSetUsageProvider` makes a delete fail with the "couldn't check where it is
  used" message instead of deleting; `python3 scripts/check_boundaries.py` 0 violations, `--self-test` passes with the
  new case.
- **Acceptance (T7):** the v4 fixtures with an unknown mark, an unknown field at every level that keeps extras, an
  unknown step kind and a v5-like newer document round-trip byte-equal in their unknown parts through load, save, copy
  and the schema test; a newer document whose known parts don't validate is rejected with "This story needs a newer
  version of the app"; the theater skips an opaque step (a stage test); the Stories tab shows the newer-version notice;
  v1–v3 fixtures and the sample pack load unchanged.
- **Non-goals:** no new screen, flow, AI request or export from a module barrel (plan 2 composes the steps into the
  chain "find the figures in a photo" and exports it); no change to what the scan, the review, the image menu or the
  stage set flows do or show.

## Repository and architecture
- `drawings` parts (`architecture-rules.json` `parts.drawings`): `scanning → library, ai_scan, review`; `review →
  library, ai_scan`; `ai_scan → library`. So the AI scan step lives in `ai_scan`, the cut steps in `review`, the
  straightening in `scanning`; plan 2's chain lives in `scanning` and composes all three. A `domain/` file imports
  another part only through its model entry or `show` (ADR-0023's purity rule over the import closure); if a needed
  type is only reachable through a barrel that also exports widgets, add a `<part>/<part>_model.dart` entry as
  `library/library_model.dart` does.
- Today's processes: `scanning/presentation/scan_session.dart` (`save`: straighten + `addDrawing`),
  `ai_scan/presentation/ai_scan_run.dart` (`_send`), `review/presentation/review_controller.dart` (`load`,
  `_withAnalysis`, `_find`, `findAgain`, `save`), `library_tabs/presentation/analyze_drawing.dart` (uses `AiScanRun`),
  `stories/stage_sets/presentation/stage_set_from_images.dart` (`makeStageSetFromImages`, `_saveEach`,
  `makeStageSetDrafts`, `draftHints`), `stage_set_from_image_screen.dart` (`takenOutFigures`, `_next`),
  `stage_set_editor_screen.dart` (`startingRole`, the save with flats), `writing/presentation/story_doors.dart`
  (`_stageSetOf`).
- Ports used: `PhotoSource`, `PickedPhoto`, `PaperScanner` (scanning), `DrawingLibrary`, `BackgroundPlates`
  (library), `DrawingAnalyzer` (ai_scan), `Segmenter`, `FigureCutter`, `FigureModel` (review); `FigureCatalog`,
  `BackgroundPlates`, `FlatImages` through `drawings.dart`, `StageSetLibrary`, `stageSetFlatsProvider`'s port (stories).
- Wiring today: `lib/app/usage_wiring.dart`, `stage_wiring.dart`, `editor_wiring.dart`, applied in `lib/main.dart`
  and in 8 test files; unwired defaults: `UnwiredStoryStage`, `UnwiredStoryEditing`, `UnwiredShowStage` (throw),
  `NoResourceUsage` for `resourceUsageProvider` (drawings) and `stageSetUsageProvider` (stories) ("unused"), the
  recordings' fail-safe default (keeps everything).

```mermaid
flowchart LR
  subgraph drawings
    SS["ScanSession (changed: calls)"] --> SP["StraightenPhoto use case (new, scanning/domain)"]
    AR["AiScanRun (changed: calls)"] --> AD["AnalyzeDrawing use case (new, ai_scan/domain)"]
    RC["ReviewController (changed: calls)"] --> FP["FigureProposals use case (new, review/domain)"]
  end
  subgraph stories
    MS["makeStageSetFromImages, from-image screen, editor save (changed: call)"] --> SF["StageSetFromPictures use case (new, stage_sets/domain)"]
    SE["stage set editor screen (changed: split into panels)"]
  end
  SF -->|"plates, flats, figures (ports)"| drawings
  APP["lib/app appOverrides() (new)"] -->|"wires ports"| drawings
  APP -->|"wires ports"| stories
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Steps, not yet the chain | This plan builds the step use cases and switches today's callers to them; the chain (photo → AI scan → cut → saved figures, a progress stream) is plan 2's, built from these steps | A chain nobody calls would be scaffolding; behaviour-preserving moves are proven by the existing tests | isaqb (planning), CLAUDE.md |
| 2. Where each step lives | Straighten in `scanning/domain`, the AI scan of one drawing in `ai_scan/domain`, proposals and save in `review/domain`; each part owns its step, the composition goes up the part map | The part arrows allow only this placement without new part arrows; the review can't call `scanning` | rules |
| 3. Cancellation | `proposeFigures` takes `bool Function()? cancelled` and passes it to `FigureModel.cutBoxes` (which already supports it); a paid AI answer is stored even when the caller left (`applyAnalysis` before any check) | Same rule as today (`AiScanRun`: "stored even when the family left") | ADR-0017 |
| 4. Stage set core | One use case class with `choose(drawing, takenOut)`, `draft(choices, hints, {onePerPhoto})`, `save(stageSet)` (flats painted after the store; a failed flat is painted on first use, as today); the screens keep the per-picture chooser, the editor and the snack bars | Plan 2's one-tap needs exactly these three steps without screens | D1 |
| 5. Editor screen split | `stage_set_editor_screen.dart` keeps the screen state; its panels (the path strip, the screen canvas area, the figure panel, the stage set fields with the AI description, the toolbar and sheets) go to files of their own in `stage_sets/presentation/editor/`; no logic moves into widgets; the save calls Decision 4's use case | D9 rule: split when a plan next touches it (this plan touches its save) | review D9 |
| 6. One wiring entry | `lib/app/app_overrides.dart` `appOverrides()` returns the three lists; the three files stay as its parts (or fold into it; executor's choice); `lib/main.dart` and the integration tests call only `appOverrides()` | One place that later batches extend (`LookVocabulary`, plan 3's hint ports) | review D6 |
| 7. Fail-safe defaults | `resourceUsageProvider` and `stageSetUsageProvider` default to `UnwiredResourceUsage` (new in `resources/domain/resource_usage.dart`, pure), whose `usesOf` throws `StateError('not wired')`; every delete path already treats an error as "can't check" (verify; fix a path that doesn't, so nothing is deleted on an error); `NoResourceUsage` stays for tests; the recordings' default stays as it is (it already keeps everything) | An unwired entry point must never delete a used figure or stage set | review D6 |
| 8. Wiring test | `test/app/app_overrides_test.dart`: a `ProviderContainer(overrides: appOverrides())` resolves `storyStageProvider`, `storyEditingProvider`, `showStageProvider`, `resourceUsageProvider`, `stageSetUsageProvider` and `recordingUsageProvider` to non-`Unwired…`, non-`NoResourceUsage` implementations; `usage_wiring_test.dart` and `stage_wiring_test.dart` are folded into it | review D6 | review |
| 9. Checker | `domainForbidden` gains `material_ui|record|audioplayers|url_launcher` in the package alternation; `--self-test` gains a fixture domain file importing `package:material_ui/material_ui.dart` that must be reported | No domain file imports them today (checked by the review), but the checker would not see it | review D8 |
| 10. ADR | An ADR-0017 amendment "The scan's steps are use cases" (this plan: the three step use cases and who calls them; plan 2 adds the chain); ADR-0015 note (the stage set core); the use case rule needs no new ADR (ADR-0002's amendment) | Decisions belong in ADRs; the rule itself is already recorded | isaqb |
| 11. ADR-0026 "Robustness and extensibility" | A new ADR (the next free number, 0026; the batch "Lighting & looks"' "Looks are data" then takes the next one), status accepted (the owner, 2026-12-20), written by T6, docs only. Its content, settled here with the `isaqb-software-architect` view in planning mode: **(1) Accept and keep:** every reader of a saved format, an import, an AI answer or a definition file accepts a well-formed value it doesn't know in an open vocabulary (system marks, tags, definition ids, kinds that have a safe fallback), keeps it unchanged through load, save, copy, translation and export, and ignores it where it can't use it; features react only to the values they know. **(2) Unknown fields and newer versions (owner: "yes", 2026-12-20):** an unknown field (key) in a known object is kept in an extras map beside the typed model, written back unchanged on save, copy, translation and export, and otherwise ignored; a document of a newer version opens as far as the app understands it (the known fields read, unknown fields, values and steps kept), with the notice "Made by a newer version of the app; some things may be missing"; it plays and can be read, and an edit never rewrites it: the edit is saved as a new story in its chain (`basedOn` the original) that keeps the unknown parts and the newer version number, never a downgraded one, so the newer app's original stays byte-for-byte (an older app can't know how its edit interacts with parts it doesn't understand); deleting stays possible behind the parent gate. A newer document whose known parts don't validate is rejected with a clear message ("This story needs a newer version of the app"). **(2a) Reject only what is broken or unsafe:** malformed JSON, a wrong type for a known field, a value outside its pattern, limits passed (limits exist only against broken or hostile input); an unknown value in a closed list outside a step (a mood, a style) uses the list's documented fallback when it has one and keeps the raw value in the extras, otherwise the document is rejected as above. **(3) Plays only what is valid:** the theater plays only scripts validated by `stories/script`; an unknown step kind, or a known step that doesn't read in a newer document, is kept as an opaque step (its JSON unchanged), valid for the gate, shown in the story editor as "a step this app can't show", kept by every edit operation, and skipped when the story plays. **(4) Tell the family:** unknown elements are reported, never silently lost: on story import (with `.story` sharing, before the beta) a short list of what this app version doesn't know, and after an AI scan a short note on what the AI said that the app doesn't use (plan 2); never cut or drop AI output (owner's rule, 2026-12-15). **(5) Open by default:** a new vocabulary is an open id with a pattern and known constants, or a definition file (ADR "Looks are data"), not a closed enum, wherever an unknown value has a safe meaning; a closed enum stays only where every value needs its own code, and then rule (3) or a documented fallback applies; the extensibility spike reviews the remaining closed lists app-wide. **(6) Where it applies now:** the story format v4 (this plan, T7: marks, fields, steps, newer versions), the parts record v2 and description v3 (plan 6), the assessment record (plan 7), the hints' memory (plan 3); exempt with their reason: the create-story choices (a device preference: an unknown stored value means no default and is overwritten by the next choice) and the drift tables' indexed columns (derived from the documents and rebuilt from them); not changed by this batch, so they adopt the rule at their next change: the scan record (the batch "Lighting & looks", its v3), the stage set format, the drawings' metadata codec; the AI scan's kept extras and unknown tag categories (already so, ADR-0017) with plan 2's note, look ids (the batch "Lighting & looks"); a table of the known closed lists for the spike. Consequences: more fixtures (unknown values round-trip), slightly larger readers; a newer app's files keep working in older ones as far as their values go | The owner's two messages of 2026-12-20 (quoted under "Owner answers"); an ADR because it constrains every reader and format of every module (CLAUDE.md "Decisions"); written in plan 1 so it applies from the batch's first reader change on | owner, isaqb |
| 12. Story format v4 here, as groundwork | T7 implements ADR-0026 in the story format: `SystemMark` as an open, well-formed word (pattern `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`, at most 40 characters, at most 16 marks; `SystemMarks.draft` and `.sample` in `resources`; the open type stays in `resources` as a rule identical for every kind, ADR-0020 amendment, D7's move withdrawn), extras (`JsonExtras`: an unmodifiable JSON map with value equality, pure, in `stories/script/domain/json_extras.dart`) on every object the codec reads (the document, the story, the brief, the script, cast members and their voice, scenes, placements, backdrops and fills, transitions, steps), `OpaqueStep(json)` in `stories/script` (valid, kept, skipped by the theater, kept by the edit operations with value equality, D5), the newer-version reading of rule (2) in `story_storage_codec.dart` and `drift_story_library.dart`, the "new story in the chain" save for a newer story, the notice on the Stories tab's card and in the review; JSON Schema `story.v4.schema.json` without `additionalProperties: false` (unknown keys allowed, required keys and the known fields' types still checked) and with an opaque-step branch (`type` a string not among the known kinds), `unevaluatedProperties` not needed because no object composes subschemas for its keys; the migration v3 → v4 changes only the version. Plan 2 sets the marks of how a story was made on it | In plan 1, not plan 2: it is groundwork with no flow of its own, written next to ADR-0026 by the session that knows the rule, and it keeps plan 2 (the one-tap flows, the home, the chooser, the manual path, C9, a live check) from growing past L; plan 1 grows from L to L+ (T7 is its own commit, so an interrupted session resumes there). Rejected: extras only at a few levels (a newer app's field in a placement would be lost on save, against the owner's "yes"); an in-place save of a newer document (could leave it inconsistent for the newer app) | owner, isaqb |

## Tasks
### T1 — Straighten and analyze as use cases
- Paths: `lib/features/drawings/scanning/domain/straighten_photo_use_case.dart` (new),
  `scanning/presentation/scan_session.dart`, `scanning/presentation/scanning_providers.dart` (its provider),
  `lib/features/drawings/ai_scan/domain/analyze_drawing_use_case.dart` (new), `ai_scan/presentation/ai_scan_run.dart`,
  `ai_scan/presentation/ai_scan_providers.dart`; model entries if Decision 2 needs them; unit tests in
  `test/features/drawings/scanning/` and `test/features/drawings/ai_scan/`.
- Behaviour: as today (the session's photo discarding, the run's "stored even when the family left", the failures).
- Check: `flutter test test/features/drawings`; `integration_test/scan_test.dart` and `ai_scan_test.dart` locally on
  an Android emulator (or left to CI).

### T2 — Figure proposals and save as use cases
- Paths: `lib/features/drawings/review/domain/figure_proposals_use_case.dart` (new), `review/presentation/
  review_controller.dart`, `review/presentation/review_providers.dart`; tests in `test/features/drawings/review/`
  (with the recorded host masks the cut-out fix uses for the model path, and the fallback path).
- Check: `flutter test test/features/drawings/review`; the cut-out eval tests (`flutter test test/eval/cut_out`) still
  report 18/18 with the model and at least 17/18 without.
- Stop if: the review's undo, "Find figures again" or "Cut more" behaves differently in a widget test (keep the
  behaviour; report what couldn't be moved).

### T3 — Stage set from pictures as a use case, and the editor split
- Paths: `lib/features/stories/stage_sets/domain/stage_set_from_pictures_use_case.dart` (new),
  `domain/picture_stage_sets.dart` (new), `domain/stage_set_drafts.dart` (`takenOutFigures`, `startingRole` moved here
  or beside it), `presentation/stage_set_from_images.dart`, `stage_set_from_image_screen.dart`,
  `stage_set_editor_screen.dart` and `presentation/editor/**` (new panel files), `stage_sets_providers.dart`,
  `stories/writing/presentation/story_doors.dart`; tests in `test/features/stories/stage_sets/`.
- Check: `flutter test test/features/stories`; `integration_test/stage_sets_from_image_test.dart`,
  `stage_set_drafts_test.dart`, `wide_stage_sets_test.dart` in CI.

### T4 — Wiring and fail-safe defaults (D6)
- Paths: `lib/app/app_overrides.dart` (new), `lib/app/usage_wiring.dart`, `stage_wiring.dart`, `editor_wiring.dart`,
  `lib/main.dart`, `lib/features/resources/domain/resource_usage.dart`, `resources/resources.dart` (export),
  `lib/features/drawings/library/presentation/library_providers.dart`, `lib/features/stories/stage_sets/presentation/
  stage_sets_providers.dart`, the delete paths that read them (verify), `test/app/**`, the integration tests that call
  the three wiring functions.
- Check: `flutter test test/app test/features/resources test/features/drawings/library_tabs`.

### T5 — Docs and checker (D8)
- Paths: `architecture-rules.json`, `scripts/check_boundaries.py` (self-test case only), `docs/architecture/
  architecture.md` (§4: `ScriptAuthor` exists, the use case rule's examples; §11: sizes of `stories` with `writing`,
  `theater` with `effects`, an `audio` entry, measured with the review's method), `CLAUDE.md` ("Parts inside a module":
  `writing` → `script`, `library`, `stage_sets`; later `sharing`), ADR-0017 amendment, ADR-0015 note, `docs/modules/
  drawings.md` and `stories.md` (the use cases in "Structure (level 2)"), `docs/log.md`, `TASKS.md`.
- Check: `python3 scripts/check_boundaries.py` and `--self-test`; the OKF validator (2 known warnings).

### T6 — ADR-0026 "Robustness and extensibility" (docs only)
- Paths: `docs/architecture/adr/0026-robustness-and-extensibility.md` (new, Decision 11's content, with the owner's
  two messages of 2026-12-20 quoted), `docs/architecture/adr/index.md`, `docs/architecture/architecture.md` (§4 a
  principle line, §8 a crosscutting concept "Robustness and extensibility", §9 the ADR row), `CLAUDE.md` "Architecture"
  (a principle line: "**Robustness and extensibility (owner, 2026-12-20, ADR-0026):** readers accept and keep
  well-formed values they don't know and reject only what is broken or unsafe; unknown elements are reported, never
  silently dropped; new vocabularies are open ids or definition files, not closed enums, wherever that is safe."),
  `docs/log.md`.
- Check: the OKF validator (2 known warnings); `python3 scripts/check_boundaries.py` (the docs comparison).

### T7 — Story format v4: open marks, unknown fields and steps, newer versions (Decision 12)
- Paths: `lib/features/resources/domain/system_marks.dart` (the open type, `isWellFormed`, limits, `SystemMarks`),
  `resources/resources.dart`; `lib/features/stories/script/domain/json_extras.dart` (new), the model files of
  `script/domain/` (an `extras` field on the objects Decision 12 names; `OpaqueStep` in `timeline_step.dart`; value
  equality), `script_validation.dart` (opaque steps valid), `script_edits.dart` (keep extras and opaque steps),
  `script/script.dart` and `script/script_model.dart` (exports); `stories/library/domain/story.dart` (extras on `Story`
  and `StoryBrief`, `madeByNewerVersion`), `story_library.dart`; `library/data/story_storage_codec.dart` (`object`
  keeps unknown keys as extras instead of failing; writes them back; `storyFormatVersion = 4`; the v3 → v4 migration;
  the newer-version path), `library/data/schema/story.v4.schema.json` (new), `drift_story_library.dart` (a newer row
  reads as far as understood; `marksOf` keeps every well-formed name; a write to a newer story becomes a new story in the
  chain), `pack_sample_stories.dart` (known marks only), `library/presentation/stories_tab.dart` (chips for known marks
  only; the newer-version notice), `writing/presentation/story_review_screen.dart` (the notice), the theater's step
  dispatch (skip `OpaqueStep`: `theater/performance` or `stage`, where steps are dispatched today), the story editor's
  step list (`editor`: "a step this app can't show"), l10n; fixtures `test/fixtures/stories/v4/` (unknown mark, unknown
  fields at each level, an unknown step, a newer document, a newer document with broken known parts), codec, schema,
  migration, drift, validation, edit-operation and stage tests; ADR-0022 amendment "v4", ADR-0020 amendment, ADR-0006
  note (unknown fields kept), `stories.md` ("Storage format v4"), `theater.md` (opaque steps skipped).
- Check: `flutter test test/features/stories test/features/resources test/features/theater test/features/editor`;
  `integration_test/stories_test.dart` and `sample_stories_test.dart` in CI.
- Stop if: keeping extras on a model object breaks value equality or an edit operation in a way the tests can't pin
  (report the objects; the rule stays).

### T8 — Delivery
- Batch pipeline: branch `feat/chain-use-cases`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/one-tap-story`. No local iOS run (no native change).

## Verification
All gates of `CLAUDE.md` "Build & test"; the whole unit and widget suite unchanged in behaviour; the Android integration
suite in CI (scan, review, AI scan, stage sets from images, drafts, make story); the cut-out eval numbers unchanged.
Nothing to accept on a device except the newer-version notice (T7), shown by its widget test.

## Authority
Repository edits as listed (`drawings`, `stories`, `resources`, `lib/app`, `lib/main.dart`, tests, integration tests'
wiring calls, `architecture-rules.json`, the checker's self-test, `CLAUDE.md` as T5 and T6 say, docs, the new
ADR-0026, `theater`'s step dispatch and `editor`'s step list for opaque steps). The story format v4 (Decision 12,
additive, with schema, fixtures and migration). No AI spend, no new dependency. VCS writes as the batch pipeline describes. Blocking questions: none.

## Owner answers (2026-12-20)
None of its own. Owner answers (2026-12-20): questions 1 and 2 as recommended (the split of the first item; the budget
of 0.75 USD, which grows to 0.80 USD with question 11's parts step in plan 6, see that plan); questions 14 and 15:
"Better to move it?", then "Measurements later as suggested.": the tablet measurement left the batch, which now has 8
plans, plan 8 closing it; question 8: the ways of creating a story are choices, not settings (plans 2 and 4). On the
marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" Hence ADR-0026 (Decision 11, T6). Then the coordinator asked: "Should the robustness rule keep unknown fields too, and open newer-version files as far as the app understands them?" The owner: "yes", so rule (2) keeps unknown fields and
opens newer versions, and the story format v4 with open marks, extras, opaque steps and newer versions moves here as
groundwork (Decision 12, T7); plan 2 sets the marks on it.

Approved by the owner 2026-12-20 with the answers above.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the step use cases
follow the part map without new part arrows; the chain is composed one level up in plan 2 (no unused scaffolding);
`UnwiredResourceUsage` sits in `resources` beside `ResourceUsage` (identical for every kind, ADR-0020); the editor
split is mechanical. Revised the same day with the owner's robustness rule: ADR-0026's content (Decision 11) and its
docs-only task (T6); then with the owner's "yes" to keeping unknown fields and opening newer versions: rule (2)
rewritten, the story format v4 here as T7 (Decision 12), size L → L+. Approved by the owner 2026-12-20 with the
answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-20: branch `feat/chain-use-cases` from `origin/main` 6908c8a (baseline fe5f95c; since then only CI,
  docs and #144's editor keyboard fix, which T3 keeps); worktree clean before the first edit; assets present.
- T1 done: `StraightenPhoto` (`scanning/domain/straighten_photo_use_case.dart`: `findPaper`, `store`, `call` with
  `Straightened`/`PaperNotFound`/`PhotoUnreadable`, null when cancelled) and `AnalyzeDrawing`
  (`ai_scan/domain/analyze_drawing_use_case.dart`: `inputOf`, `estimate`, `call` → `Analysed`/`AnalyzeFailed`);
  `ScanSession` and `AiScanRun` keep their constructors and build the use cases from their ports (so their tests stay
  unchanged); providers `straightenPhotoProvider`, `analyzeDrawingProvider` for plan 2. `flutter test
  test/features/drawings/{scanning,ai_scan,library_tabs}` 340 passed.
- T2 done: `FigureProposals` (`review/domain/figure_proposals_use_case.dart`: `prepare` → `PreparedDrawing`,
  `savedFigures`, `proposeFigures(drawing, prepared, {firstKey, references, previous, aiFoundOnly, cancelled})`,
  `saveFigures(drawing, bytes, figures, {mode})` → `SavedFigures`); `ReviewMode` moved to it (re-exported by
  `review_controller.dart`, so `review.dart` and the tests are unchanged); `assistCut` takes `cancelled` and passes it
  to the model's run (Decision 3). Decision: `proposeFigures` takes the prepared drawing (the controller keeps it for
  "Find figures again"), so the plan's `{mode, references}` became `references`/`previous` (mode only decides which
  references the caller passes). Tests: fakes for each port plus one real photo with the recorded scan answer and the
  recorded model masks (model path and fallback equal the eval's `assistCut`). `flutter test
  test/features/drawings/review` 293 passed (the cut-out eval's 18/18 model, ≥17/18 fallback assertions included).
- T3 done (0aeb673): `StageSetFromPictures` (`choose`, `draft`, `save`) in `stories/stage_sets/domain/
  stage_set_from_pictures_use_case.dart` with `PlateChoice`, `startingRole`, `takenOutFigures` and `PlateNotMade` moved
  there, and `stageSetsShowing` (`picture_stage_sets.dart`); the from-image screen, `makeStageSetFromImages` and the
  editor's save call it. The editor screen split into `presentation/editor/` (layout, toolbar, tools, figure panel,
  pickers, fields, dialogs, `PaperPreset`): 1,545 → about 1,070 lines; #144's keyboard layout kept (the layout gets the
  screen's own `viewInsets`). Decision: the editor's save now stores, then paints the flats, then tidies the plates
  (before: store, tidy, paint), because `save` paints with the stored stage set; the tidy step stays in the screen.
  `flutter test test/features/stories` 681 passed.
- T4 done (c349f4e): `appOverrides({stage})` in `lib/app/app_overrides.dart` used by `main.dart` and the integration
  tests that build the app (make_story, stories, sample_stories, manual_adjustment, record_in_place, wide_stage_sets;
  the last also gets an in-memory story library so its stage set deletes stay hermetic); `UnwiredResourceUsage` and
  `UsageUnknown` in `resources`, `usesOfAll(failOnUnknown:)`; the figures, images and stage sets tabs stop a delete with
  "Couldn't check where this is used" (`showUsageUnknown`, l10n `usageUnknown`). The old `stage_wiring_test` and
  `usage_wiring_test` became `test/app/app_overrides_test.dart` (every port wired, unwired ones fail safe,
  `recordingUsageProvider` included). The library tab harness passes "used nowhere" by default (`figureUsage`,
  `stageSetUsage`). Decision: the Sounds tab (`audio`) is outside the plan's paths and keeps its delete; follow-up in
  `TASKS.md`. Full suite before the harness fix: 5 delete tests failed as expected; after it `flutter test
  test/features/drawings/library_tabs test/features/stories/stage_sets test/app test/features/resources` 444 passed.
- T5 done (f8d2091): `domainForbidden` + self-test cases (the four packages against the repository's own list),
  ADR-0017 amendment, ADR-0015 note, architecture §4/§11 (sizes measured with `wc -l` without generated files: stories
  18,440, theater 10,650, audio 6,690, drawings 25,450), CLAUDE.md parts line, module pages, log, TASKS follow-up.
  `check_boundaries` 0 violations, `--self-test` passed, OKF validator conformant (2 known warnings).
- T6 done (0d51ed1): ADR-0026 with the owner's messages quoted, ADR index, architecture §4/§8/§9, CLAUDE.md principle
  line, log.
- T7 done (341e4ca, docs 678317f): story format v4. `SystemMark` is an extension type on `String` (open, `isWellFormed`,
  `maxCount` 16, `known`, `isKnown`); `JsonExtras` (`script/domain/json_extras.dart`) on every model object the codec
  reads (envelope via `Story.documentExtras`, story, brief, content, script, cast member, voice, scene, placement,
  point, backdrop, canvas item, fill, transition, travel, step, speaker); `OpaqueStep`; `Story.newerFormatVersion`,
  `copyWith`, `StoryContent.withScript`; the codec reads v1–v3 strictly as before and v4 leniently, a newer version as
  far as understood (a broken known step → opaque, anything else → `newerVersion` at its path); v3 → v4 only bumps the
  version; schema v4 generated from v3 (no `additionalProperties: false`, opaque branch, marks by pattern). The store
  keeps a row a newer app wrote (`format_version` = the writer's version) and saves an edit of it as a new story
  (`newId`, default `newStoryId`, moved from `writing/domain/story_session.dart` to `library/domain/story.dart`);
  delete never rebases such a row. Stories tab: chips for known marks only, "Made by a newer version of the app; some
  things may be missing" (`storyNewer-<id>`); the review shows it too (`reviewNewerVersion`); the editor names opaque
  steps (`editorUnknownSteps`, `unknownStepsIn`); the theater skips them; the writer's change round doesn't send them.
  Decisions: the known marks stay `SystemMark.draft`/`.sample` (static members of the extension type) instead of the
  plan's `SystemMarks.draft` (fewer changes, same meaning); `pack_sample_stories` unchanged (it already acts only on the
  known marks; rejecting unknown marks there would go against rule 1); an unknown mood/style is kept in the script's
  extras under its own key and written back only while the model keeps the default; "Make a new story from this" keeps
  unknown marks besides `draft`. Tests: fixtures `test/fixtures/stories/v4/` (v3 ones migrated, `unknown_parts.json`,
  `newer_version.json`, bad `newer_broken.json`, `bad_mark.json`, `too_many_marks.json`), codec/schema/drift/tab/
  edit/runner/editor tests. `flutter test test/features/stories test/features/resources test/features/theater
  test/features/editor test/app test/tool`: 1,290 passed, 1 failed (my new runner test, fixed; 18 passed after).
- T8 checks (local, on 1744c12): `dart format --set-exit-if-changed` clean, `flutter analyze` no issues, full `flutter test`
  2,943 passed, 9 skipped (on 4db541b; the review fixes' files rerun after: writing + story uses all passed),
  `check_boundaries.py` 0 violations, `check_spdx.py` 0, `check_licenses.sh` passed, `fetch_assets.py --check` 20
  pinned files verified, OKF validator conformant (2 warnings, as on main). `/code-review` medium on the branch: 4
  findings, all confirmed and fixed in 1744c12 (the review screen goes on with the new story an edit of a newer app's
  story was saved as; `newVersionOf` keeps at most 16 marks; `rolesOf` counts every string of an opaque step, so a
  change round keeps its cast; `storyUses` counts `recording`/`figure`/`to` strings of an opaque step). No build_runner
  change (no drift table changed). Integration tests not run locally (no native or iOS-specific change; Android on CI).
- Push intent: push `feat/chain-use-cases` to origin and open the PR (merging is left to the coordinator).
- Pushed `feat/chain-use-cases` (head de785fe) and opened PR #151
  (https://github.com/AlSherif/kritzel-theater/pull/151); runs on de785fe: CI 50682240798, Platform 50682240786, CLA
  50682240822 (passed). Merge left to the coordinator; this notes commit stays local (no notes-only push on the head).
- Done: PR #151 merged into `main` as b6fcb97 (merge commit, head de785fe, CI green) on 2026-12-20; branch
  `feat/chain-use-cases` deleted locally and on the remote; these notes carried to `feat/one-tap-story`. Not to be resumed.
