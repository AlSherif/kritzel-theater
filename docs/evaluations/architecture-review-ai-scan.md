---
type: Evaluation
title: "Architecture review of the M3 batch \"AI scan\""
description: "Review of what the batch 'AI scan' (PRs #78, #79, #81, #83, #85, #86, #87) changed in structure, boundaries, data ownership, interfaces and persisted formats, docs against code, module sizes, domain purity, privacy mechanics and the never-cut rule; 14 findings (1 high, 6 medium, 7 low), each with evidence, a proposed fix, its size and the plan it fits. The first review under the owner's rule of an architecture review after each batch."
tags: [evaluation, architecture, review, drawings, stories, ai_access, ai-scan, boundaries, privacy, m3, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T22:00:00Z }
---

# Architecture review of the M3 batch "AI scan"
Status: review done 2026-12-17 on `main` at 9e7fde4 (the batch closed with PR #88), with the `isaqb-software-architect`
lens. It reports findings only. Which of them go into `TASKS.md` or into the plans of the "Story spike" batch is the
owner's call. Scope: `git diff 0ee9a6c..9e7fde4` (418 files; code in `drawings`, `stories`, `ai_access`, `lib/core`,
`lib/app`), [ADR-0017](../architecture/adr/0017-ai-scan.md) and its five amendments, ADR-0014 and ADR-0015 notes, the
module pages, [architecture.md](../architecture/architecture.md) and the seven plans' execution notes
(`docs/plans/m3-ai-scan-*.md`).

Context taken as decided (not re-proposed): `drawings` stays one module with enforced inner parts (plan
`m4-story-spike-1-drawings-inner-parts`, PR #89), and the `stories` seam (stage sets as a `stage` module) is settled
in the story spike (plan 3 of that batch). Findings that should change those plans say which one.

## Summary
The batch delivered what it promised without breaking the top-level structure. The boundary check reports 0
violations, no module dependency was added (`stories → ai_access` was already allowed and is used for the first time),
the only network access is still `ai_access/data`, every request goes through the gateway with consent and
`data_collection: deny`, and the four persisted changes (drawings schema 7 → 10, stories schema 1 → 2, description
format 2, scan format 2) are additive and come with migrations and tests. `stories` keeps its AI rules in pure domain
code and is a good model for the rest.

The debt is inside `drawings`, which grew by 56 % (about 13,800 → 21,500 hand-written lines). Most of it is the AI scan
part (about 5,900 lines, more than twice `ai_access`). Its types are tangled with the library's: metadata and the scan
contract import each other, and the `DrawingLibrary` port carries the AI record. As written, plan 1 of the Story
spike will hit its own stop condition (a cycle between parts). That is the one high finding (A1). Next come
business rules in the store and in a controller (A2), a gateway check that can throw away a paid answer (A3), OpenCV
outside `drawings` (A4), AI plumbing copied per consumer (A5, the story writer will be the third copy), a wide port
handed to `stories` (A6) and paid sends without a parent gate (A7).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| A1 | high | `drawings`' library and AI scan parts import each other; plan 1's part map would hit its cycle stop | M | Story spike plan 1 (revision before it runs) |
| A2 | medium | "Whose value wins" for AI values lives in the drift store and the review controller, not in the domain | M | Story spike plan 2 (T1 touches the review save) |
| A3 | medium | The gateway's output check discards a whole paid answer for one string over 500 characters | S | Story spike plan 3 (per-field lengths, Q9) |
| A4 | medium | OpenCV in `stories` (contact sheet) breaks ADR-0008 and is outside the OpenCV memory guard | S | Plan 1 (guard path), plan 3 (move) |
| A5 | medium | Each AI consumer copies the failure mapping, schema builder and answer reading, and the copies already differ | M | Story spike plan 3 / M4 before `ScriptAuthor` |
| A6 | medium | `stories` gets the whole `DrawingLibrary` port (28 methods, 7 new AI writes) | M | Story spike plan 3 (seam) |
| A7 | medium | After the one-time consent, paid requests start without the parent gate | S | Owner decision; plan 3's stop or rest of M4 |
| A8 | low | A row a newer app version wrote is overwritten (scan record, parts record, stage set description) | S | Story spike plan 2 |
| A9 | low | Stage set draft rules live in `stories/presentation` | S | Story spike plan 3 |
| A10 | low | AI tags have two representations (`TagSet` in `drawings`, `category:word` strings in `stories`) | S | Story spike plan 3 |
| A11 | low | `DriftDrawingLibrary` (1,462 lines) implements every part's storage | M | After plan 1 (rest of M4) |
| A12 | low | Docs drift: §9 lacks ADR-0017, `FigureNamer`, the privacy goal's payload, §11 and §12 | S | Story spike plan 1, T3 |
| A13 | low | Adapters named `OpenRouter…` are provider-neutral gateway adapters | XS | Offline batch (own endpoint) |
| A14 | low | `drawings`' scan contract carries the stage set concepts "stage set title" and "setting" | XS | Story spike plan 3 (note only) |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 5 modules; `architecture-rules.json` unchanged by the batch.
- Hand-written lines (no `*.g.dart`, no `*.steps.dart`), before → after the batch:

| Module | domain | data | presentation | total |
| --- | --- | --- | --- | --- |
| `drawings` | 3,511 → 5,464 | 5,529 → 7,886 | 4,737 → 8,199 | 13,777 → 21,549 (85 files) |
| `stories` | 1,397 → 1,838 | 1,457 → 2,209 | 3,701 → 4,456 | 6,555 → 8,503 |
| `ai_access` | 647 → 654 | 650 → 792 | 1,036 → 1,137 | 2,333 → 2,583 |

- The AI scan part of `drawings` as the module page lists it: about 5,900 lines. Largest files:
  `data/drift_drawing_library.dart` 1,462, `presentation/figure_fields.dart` 740, `domain/drawing_analysis.dart` 702,
  `presentation/review_controller.dart` 613; `stories/presentation/stage_set_editor_screen.dart` 1,294.
- The `DrawingLibrary` port: 21 → 28 methods.
- Answers in the evaluation (`docs/evaluations/ai-scan/`, all models): the largest parsed answer is 6.3 KB and the
  longest string 247 characters (A3).

## Findings

### A1 (high): library and AI scan parts import each other; plan 1 would stop on a cycle
**Evidence.**
- `lib/features/drawings/domain/metadata.dart:8-9` imports `DrawingFindings, FigureFinding, PartFinding, SizeClass,
  TagSet` from `drawing_analysis.dart`, and `drawing_analysis.dart:8` imports `metadata.dart`. The description
  vocabulary (`SizeClass`, `TagCategory` with its fixed word lists, `TagSet`, also used by `stories` and `ai_labels`)
  is declared in the scan contract file (`drawing_analysis.dart:232-420`) next to the port, the failures and
  `AnalysisLimits`.
- `FigureDescription` stores the AI's own `PartFinding` as its parts (`metadata.dart:172, 199`), so the library's
  description model is the scan's wire-near type.
- `data/metadata_codec.dart:7` imports `analysis_codec.dart`, and `data/analysis_codec.dart:12` imports
  `metadata_codec.dart`.
- The `DrawingLibrary` port (library) imports `drawing_analysis.dart` and `stored_analysis.dart` and carries the scan
  record and parts record (`domain/drawing_library.dart:7, 12, 153-189`). The store applies the record inside its
  transaction with `matchFindings` and the `stored_analysis` rules (`data/drift_drawing_library.dart:17, 23,
  1053-1235`).
- The shared field widgets the library's figure sheet uses (`presentation/figure_sheet.dart:10` →
  `figure_fields.dart`) are listed under the AI scan part.

Plan 1 (Decision 1) puts the shared types in `library`, lets every part use `library`, and assigns `stored_analysis`,
`finding_match`, `analysis_codec`, `parts_record_codec`, `figure_fields` and `drawing_fields` to `ai_scan` (module
page table). With those assignments `library → ai_scan → library` is a cycle, and plan 1's T2 stops on it ("a cycle
… it can't remove by moving a file to its owning part is a stop").

**Proposal.** Add this to plan 1 (revision 2) before it runs, so the executor moves files rather than stopping:
1. The description vocabulary (`SizeClass`, `TagCategory` and its word lists, `TagSet`, `NormRect`, `NormPoint`) moves
   to `library/domain` (e.g. `description_vocabulary.dart`). `FigureDescription.parts` gets a library-owned part type
   (or `PartFinding` moves with the vocabulary). Then `metadata.dart` no longer imports the scan contract.
2. The scan **record** belongs to the library, because the store applies it in its own transaction and the "whose value
   wins" rule is about the library's fields. So `stored_analysis.dart`, `finding_match.dart`, `analysis_codec.dart`,
   `parts_record_codec.dart` and the value types of `DrawingAnalysis` / `FigureParts` that the record holds go to
   `library`. The field widgets (`figure_fields.dart`, `drawing_fields.dart`, `ai_labels.dart`) also go to `library`
   (the sheet uses them).
3. `ai_scan` keeps the `DrawingAnalyzer` port, its failures and limits, the request/answer code (`data/ai/`), the AI
   image, the runs and their screens (`AiScanRun`, `FigurePartsRun`, `AiResultsPager`, `FindPartsScreen`) and the cut
   assist. Allowed: `ai_scan → library`, `review → ai_scan` (cut assist), `review → library`; `library` uses no other
   part.

Size M, all of it moves. It keeps plan 1 a no-behaviour-change refactor.

**Comment on the decided context.** The sizes support "enforce inner parts". The AI scan part is the natural first
candidate for a real split later, and only after this untangling does its dependency on the library run one way.

### A2 (medium): "whose value wins" lives in the store and the review controller
**Evidence.** The rule of ADR-0017 amendment 1 item 3 (the family's value wins, a name the previous analysis set may be
replaced, the "before" stays the value from before the AI) is spread over three layers:
- the drift adapter: `DriftDrawingLibrary._applyFinding` decides per field what the AI may set
  (`data/drift_drawing_library.dart:1163-1235`); `applyAnalysis` merges the drawing description
  (`:1053-1110`); `analysis()` reopens findings whose figure was deleted (`:1018-1050`);
- the controller: `ReviewController._draft` decides which fields count as the family's at save
  (`presentation/review_controller.dart:523-556`);
- the domain: `AppliedFigure.canUndo`/`firstBefore` (`domain/stored_analysis.dart`) and
  `FigureDescription.mergedWith` (`domain/metadata.dart`).

The same rule for stage sets is one pure function in `stories/domain/stage_set_analysis.dart`
(`applyStageSetAnalysis`, `undoStageSetField`), with the store only persisting it. CLAUDE.md, "Placement": business
rules don't belong in adapters or controllers. This rule had three fix rounds in the batch (code reviews of plans 3, 5
and 7), all in the adapter.

**Proposal.** A pure `applyFinding(figure, description, finding, previous) → (figure, description, AppliedFigure)` and
`applyDrawingFindings(...)` in the domain (next to `stored_analysis.dart`), and `draftOf(ReviewFigure, FigureCut)` in
`domain/review.dart`. The store only reads, calls and writes; the unit tests move from the database to plain Dart.
Size M. Plan 2 T1 changes the review save (the stored "found by the AI" mark) and so touches `_draft`; start T1 with
this move. If plan 1 takes A1's record move, the function lands in `library/domain`.

### A3 (medium): the gateway's output check discards a whole paid answer
**Evidence.** `ai_access/domain/output_check.dart:10-13, 30, 54`: an answer over 64 KiB, or any string over 500
characters, throws `AiInvalidOutput` before the consumer sees it. The scan record therefore never stores it, although
ADR-0017 amendment 1 item 1 says "stored the moment it arrives, so a paid answer is never lost". The owner's rule is
"never cut or drop AI output; request lower limits than storage". The store limits set for that margin (names, stage
set titles and settings 1,000 characters, `FigureLimits.maxNameLength`, `StageSetLimits`) can't be reached, because
501 characters already fails. The margin is wide today (largest answer 6.3 KB, longest string 247 characters in all
evaluation answers), so this is a rule conflict, not an observed loss. Story texts will be longer.

**Proposal.** Make the string cap a property of the request (`AiRequest.maxStringLength`, default 500 for spoken
story lines; the scan and the stage set analysis set their store limit, 1,000). Alternatively the gateway returns
an over-long answer marked as such, and the consumer stores it in its record before reporting the failure. Size S.
It fits Story spike plan 3, whose question 9 (per-field lengths, asked vs stored) decides the same thing for story
fields.

### A4 (medium): OpenCV in `stories`, outside ADR-0008 and the memory guard
**Evidence.** `lib/features/stories/data/ai/contact_sheet.dart:7` imports `opencv_dart` and has its own Mat tracking
(`:48-99`). ADR-0008 (`docs/architecture/adr/0008-opencv-from-source.md:37`): "All OpenCV access stays in
`drawings/data` behind domain ports". The OpenCV memory guard checks only `lib/features/drawings/data/`
(`test/architecture/opencv_memory_guard_test.dart:13`), and `opencv_memory.dart` is private to `drawings`. ADR-0015
keeps rendering in `drawings` (`FlatImages`). `docs/modules/stories.md` doesn't list OpenCV as a dependency.

**Proposal.** Move the contact sheet into `drawings`' rendering part behind the barrel (e.g.
`FlatImages.contactSheet(scenes)` or a small `ContactSheets` port; `stories` passes the painted scenes as today) and
use `MatScope`/`opencv_memory.dart` there. Or amend ADR-0008 and widen the guard to `lib/`. Size S. Plan 1 already
moves the guard's paths: widen it there to all of `lib/features/*/data/` (one line). The move fits plan 3 (stage seam)
or a small single plan.

### A5 (medium): AI consumer plumbing is copied per consumer, and the copies differ
**Evidence.**
- Failure mapping, three times per consumer: `AiFailure` → own failure type (`drawings/domain/drawing_analysis.dart:646-702`,
  10 classes; `stories/domain/stage_set_analysis.dart` `StageSetAnalysisProblem`, 10 values, mapped in
  `openrouter_stage_set_analyzer.dart:68-90`) → the same l10n strings and "needs the AI settings" rule
  (`drawings/presentation/ai_scan_widgets.dart:32-60`, `stories/presentation/stage_set_ai.dart:18-46`). The app
  language is also read twice (`analysisLanguageOf`, `_languageOf`).
- Schema building and answer reading: `stories/data/ai/stage_set_request.dart:137-143` (`_object`) and `:149-210`
  (`parseStageSetAnswer`) rewrite what `drawings/data/ai/answer_reading.dart` (`FieldReader`) does, with different
  behaviour. For an object inside a tag list, `stories` turns it into text (`'$v'`, `:175`), while `drawings` keeps it
  as written in the extras. A single word that isn't a list goes to the extras in `stories` but is read as a
  one-word list in `drawings`.
- ADR-0017 Decision 3 (the portable schema subset) is a provider rule, but nothing checks it centrally: each consumer
  has to remember it.

The M4 `ScriptAuthor` will be the third consumer.

**Proposal.** `ai_access` offers technical helpers without business meaning: a portable-schema builder plus a check in
the gateway that refuses a schema outside the subset (`maxLength`, `minItems`, `null` in an enum, open objects); an
extras-keeping answer reader; and in `presentation` `aiFailureMessage(l10n, problem)` and `aiFailureNeedsSettings`.
Consumers keep their own domain failure types (domain purity) but map through one shared `AiProblem`-style enum. Size M.
It fits Story spike plan 3 (its proposed LLM format for `ScriptAuthor`), or the first M4 plan that adds `ScriptAuthor`.

### A6 (medium): `stories` gets the whole `DrawingLibrary` port
**Evidence.** `drawings.dart` exports `DrawingLibrary` and `drawingLibraryProvider`. `stories` uses them in about a dozen places
(e.g. `stories/presentation/stage_set_editor_screen.dart:79, 152`, `stage_set_from_images.dart:177, 196`,
`data/ai/stage_set_input.dart:19`, `data/library_plate_store.dart:11`) and needs reads only (drawings, figures, sprite
bytes, metadata, changes) plus plate storage. The port went from 21 to 28 methods in this batch. Every new method is an
AI write (`applyAnalysis`, `applyAnalysisTo`, `applyParts`, `setFigureDescription`, `setDrawingDescription`), and all
of them are callable from `stories`.

**Proposal.** A narrow read port for other modules (e.g. `FigureCatalog`: `drawings`, `figures`, `figure`,
`spriteBytes`, `figureMetadata`, `drawingMetadata`, `changes`), plus the existing `BackgroundPlates`/`FlatImages` for
writes. Export it in place of `DrawingLibrary`. Size M (the barrel and about a dozen call sites in `stories`). Plan 1 keeps
the barrel's names unchanged by its Decision 5, so this belongs to Story spike plan 3, where the `stories`/`stage` seam
is designed.

### A7 (medium): paid requests after the one-time consent have no parent gate
**Evidence.** `ensureAiConsent` returns true at once when consent is stored
(`ai_access/presentation/ensure_ai_consent.dart`), and the parent gate in the AI screens guards only the way to the AI
settings (`drawings/presentation/ai_scan_widgets.dart:94`, `stories/presentation/stage_set_ai.dart:224`). So after the
consent, a child can start paid requests: an analysis of many pictures, parts per figure, "describe this stage set".
CLAUDE.md lists "costs" among the parent gate's places. FIRST_DRAFT.md asks for "parent gate + consent screen" before
the first upload only. The send notice shows the estimate, and the key limit (5 USD suggested) bounds the damage.

**Proposal.** An explicit owner decision, recorded in FIRST_DRAFT.md and ADR-0016: either "after consent, a paid send
needs no gate" (as now), or a gate per paid send above a threshold or once per session, in `ai_access`
(`ensureAiConsent` → `ensureAiSend(cost)`). Size S for the gate. Story generation (M4) sends more and costlier
requests, so the decision belongs in plan 3's owner stop or in the first M4 plan.

### A8 (low): rows a newer app version wrote are overwritten
**Evidence.** Plan 7 Task 0 made the figure and drawing descriptions refuse to overwrite a newer version's row. The
same case remains in three places. A scan record or parts record this version can't read reads as none
(`drawings/data/drift_drawing_library.dart:1018-1022`, `partsRecord`), and the next `applyAnalysis`/`applyParts`
replaces it with `insertOnConflictUpdate`. `stories` does the same with stage set descriptions
(`stories/data/drift_stage_set_library.dart:246-260` reads as none, `:273-296` writes over). It is reachable only
after a downgrade or a restore, but it loses a paid answer that a newer version stored.

**Proposal.** The descriptions' rule for the records too: an unreadable row of a newer version → `StateError`, the UI's
"That didn't work". Size S. It fits Story spike plan 2 (follow-ups; it touches `drawings.sqlite` anyway).

### A9 (low): stage set draft rules in `stories/presentation`
**Evidence.** `stories/presentation/stage_set_from_images.dart:196-217` (`draftHints`: which figures are taken out,
where title and setting come from), `:42-50` (at most six scenes, except one stage set per photo) and `:119-130`
(the first hinted title and setting win) are product rules in a presentation file. The same goes for `startScaleOf`'s mapping of
`SizeClass` → `StartSize` (`stage_set_editor_screen.dart:79-99`).

**Proposal.** A pure `stageSetDrafts(...)` and the size mapping in `stories/domain`; the presentation only navigates.
Size S. It fits Story spike plan 3: if stage sets become a `stage` module, they move with it.

### A10 (low): two representations of AI tags
**Evidence.** `drawings` keeps AI tags as `TagSet` (category → words, plus extras). `stories` keeps them as
`List<String>` of `category:word` (`StageSetDescription.tags`, `StageSetAnalysis.tags`, `SceneFigureText.tags` in
`stories/domain/stage_set_analysis.dart`), built with `TagSet.prefixed` and compared by list equality. A display or
search across both needs parsing back.

**Proposal.** `stories` stores and compares `TagSet` (already exported by `drawings`). This needs a format bump of
`stage_set_description_codec.dart` (version 1 → 2) that migrates the string form when it reads it. Size S. It fits Story spike plan 3.

### A11 (low): one store class for every part
**Evidence.** `DriftDrawingLibrary` (1,462 lines) implements `DrawingLibrary` and `BackdropHandover`: drawings,
figures, plates, tags, metadata, backfills, the scan record and the parts record
(`drawings/data/drift_drawing_library.dart:38`). Plan 1 moves files but not this class, so after plan 1 every part's
storage still sits in `library/data`.

**Proposal.** After plan 1: drift accessors (`DatabaseAccessor`) per part over the one `drawings.sqlite` (records,
handover, metadata), with `DriftDrawingLibrary` delegating. The data stays in one database. Size M. Fits the rest of
M4, or a real split of the AI scan part later.

### A12 (low): docs drift
**Evidence.**
- [architecture.md](../architecture/architecture.md) §9 (lines 174-190) lists ADR-0001 to ADR-0016; ADR-0017 is
  missing.
- §4 (line 69) and ADR-0005 still name the port `FigureNamer`. The code has `DrawingAnalyzer` (drawings) and
  `StageSetAnalyzer` (stories).
- §1, quality goal 1 (line 26): "the only outbound request carries the cropped paper image". Three kinds of image now
  go out: the straightened drawing, one cut-out on white for parts, and a contact sheet of a stage set's painted
  scenes. Texts go out too: figure names, "what", descriptions, tags. The consent text covers them ("text such as
  names and tags"); §1 and §8 don't say so.
- §5, the `drawings` row: it says "AI scan records" but not the parts records, and the public interface omits the new
  exports (`TagCategory`, `TagSet`, `SizeClass`, `AiTagChips`, `MakeStageSetDrafts`).
- §11 has no AI risks (free models withdrawn the day they were chosen, a model's box convention or schema support
  changing, the paid-answer rule of A3), and it doesn't mention `drawings`' growth (ADR-0017 Consequences point to
  the M4 list).
- §12 lacks the batch's domain terms (finding, open finding, scan record, cut assist, size class, part, extras).
  `docs/glossary.md` has some of them.
- ADR-0017's status paragraph says "Plans 3–7 of the batch amend it" twice (`0017-ai-scan.md:16`).
- ADR-0016 isn't amended for what `ai_access` gained (reasoning effort per slot and model, the recommended list,
  `AiRateLimited.dailyLimitResetsAt`, `finish_reason: length` as invalid output, 404 as an unsupported model).
  These are described only in ADR-0017 Decision 6 and `docs/modules/ai_access.md`.
- CLAUDE.md "Project specifics" writes the module as `ai` (`drawings → ai`, `stories → … ai`); the module is
  `ai_access`.

**Proposal.** One docs pass. Size S. Plan 1's T3 already edits architecture.md §5/§11 and CLAUDE.md "Project
specifics", so add these lines there.

### A13 (low): adapter names say "OpenRouter"
**Evidence.** `OpenRouterDrawingAnalyzer` (`drawings/data/ai/openrouter_drawing_analyzer.dart`) and
`OpenRouterStageSetAnalyzer` (`stories/data/ai/openrouter_stage_set_analyzer.dart`) use only `AiGateway`. Which
provider answers is `ai_access`'s business (ADR-0016). With the own endpoint (Offline batch) the names mislead.

**Proposal.** Rename to `GatewayDrawingAnalyzer` / `GatewayStageSetAnalyzer`. Size XS. Offline batch, with the own
endpoint.

### A14 (low): stage set concepts in `drawings`' scan contract
**Evidence.** `DrawingDescriptionField.stageSetTitle` and `setting` (`drawings/domain/metadata.dart:159`) and the scan
prompt ask `drawings` for a stories concept. `stories` reads them back for its drafts. This is acceptable as "what
the AI suggests for a stage set from this picture", and it saved a second request.

**Proposal.** Nothing now. When plan 3 designs the `stage` seam, record that these two fields are suggestions owned by
the drawing's description and copied once into a stage set (as the glossary's "Stage set draft" already says), so
nobody later treats them as a second source of truth. Size XS.

## In good shape
- **Boundaries and dependencies:** 0 violations; no new module dependency; `drawings` doesn't depend on `stories`.
  The drafts' wiring is a callback the app passes in (`MakeStageSetDrafts`), as planned.
- **Ports and domain purity:** `DrawingAnalyzer` and `StageSetAnalyzer` are pure-Dart ports with typed results and
  failures, and adapters on the gateway. `stories`' apply/undo rule is a pure function with unit tests (the model for
  A2).
- **Privacy:** only `ai_access/data` talks to the network (guard test). Consent is checked in the gateway before
  anything is sent. `data_collection: deny` and `require_parameters` are on every OpenRouter request, and the reasoning
  effort is sent only for listed models. `finish_reason: length` is never read as an answer. Parts and stage set
  requests are only ever started by the family, and none of the new code logs images, prompts or answers.
- **Never cut or drop:** the parsers trim only, keep unknown values and fields as extras, keep findings without a box
  and beyond the asked count, and convert boxes without losing the value as written. The records store whole
  answers. The store limits sit above the asked limits, and the typing limits grow to the shown value. The one
  conflict is A3.
- **Persisted formats:** every schema change is additive with `stepByStep` migrations, drift schema dumps (drawings v9,
  v10; stories v2) and migration tests with data. Description format 1 is migrated when read. The stage set format and
  the `.story` format are untouched.
- **Configuration over code:** model, recommended order and reasoning effort are in `assets/ai_access/models.json`,
  chosen by a reproducible evaluation that runs the app's own request path.
- **Reuse of flows:** stage set drafts open the existing "stage set from an image" flow; parts open the existing
  `DrawingFigureChooser`; the sheet and the results pager share one set of field widgets.
- **Docs in step:** ADR-0017 records each plan's decisions as amendments. The module pages for `drawings`, `stories`
  and `ai_access` match the code on schema versions, tables, ports and dependencies. The level-1 diagram matches the
  checker.
