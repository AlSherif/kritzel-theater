---
type: Evaluation
title: "Architecture review of the M4 batch \"Story spike\""
description: "Review of what the batch 'Story spike' (PRs #92, #94–#97, #99, the single plan ai-review-fixes #98 and the close-out #100) changed in structure, boundaries, data ownership, interfaces and ports, docs against code, module and file sizes and test seams, and whether the decisions for the rest of M4 (ADR-0018, the format change list, the writer) are sound and in the right order; 12 findings (1 high, 3 medium, 8 low) with evidence, a proposed fix and its placement, plus the status of the previous review's findings A1–A14."
tags: [evaluation, architecture, review, stories, drawings, theater, ai_access, story-spike, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T16:00:00Z }
---

# Architecture review of the M4 batch "Story spike"
Status: review done 2026-12-18 on `main` at f910c7c (the batch closed with PR #100), with the
`isaqb-software-architect` lens. It reports findings only; which of them go into `TASKS.md` or into the plans of the
rest of M4 is the owner's call. Scope: `git diff 2f1355f..f910c7c` (the baseline of plans 1–3): plans 1–5 of the
batch (PRs #94 drawings-inner-parts, #96 scan-follow-ups, #97 story-generation-spike with its eval tooling and
`tool/story_player_main.dart`, #92/#95 clean-german-voice, #99 personal-voice with the iOS method channel), the
single plan ai-review-fixes (#98) and the close-out (#100); [ADR-0018](../architecture/adr/0018-parts-of-stories.md),
the notes and amendments on ADR-0005, ADR-0009, ADR-0016 and ADR-0017, the module pages,
[architecture.md](../architecture/architecture.md), and the rest-of-M4 decisions in `FIRST_DRAFT.md`, `TASKS.md` and
the [story generation evaluation](story-generation.md).

Context taken as decided (not re-proposed): `stories` gets enforced parts and no `stage` module (ADR-0018, accepted
by the owner 2026-12-18); a scene refers to its stage set screen by id and only an exported `.story` file carries a
snapshot (owner, 2026-12-18); the cost gate is opt-in (owner, 2026-12-17). Findings that refine these say how.

## Summary
The batch did what the previous review asked for. Twelve of its fourteen findings are fixed or placed with a plan;
A1 (the part cycle in `drawings`, the one high finding) is gone, the boundary check now enforces six parts of
`drawings` with its own self-test, and `ai_access` gives every consumer the same schema builder, answer reader,
failure messages, per-field output limits and cost gate. `flutter analyze` is clean and the boundary check reports 0
violations. No module, module dependency or persisted format outside `drawings.sqlite` (schema 11, additive with a
migration) changed. The theater got its second port (`PersonalVoicePort`) with a small native adapter, and the spike
kept its prototype writer and player outside `lib/`.

The risks now sit in the plans, not in the code. The decided order of the rest of M4 puts recorded lines first,
although recording a line needs a saved story and a script format field that come later (B1, the one high finding).
The first plan of the rest of M4 also carries system-level decisions (audio ownership, the first download outside
`ai_access`, the clip port) that should be settled before it is planned (B2). ADR-0018 names the parts of `stories`
but not which part may use which, and the scene → stage set reference will create a usage relation in both
directions (B3); its semantics on edit and delete are still open (B4). The rest are small: the `FigureCatalog` list
misses four reads (B5), the voice port grows by flags (B6), the cost gate relies on each consumer (B7), the LLM format
lives in `test/` (B8), plus a misplaced use case (B9), native code without a rule (B10), docs drift (B11) and an
image-output gap for the background spike (B12).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| B1 | high | Recorded lines are ordered first, but need a saved story (story store) and a recording reference (format bump) that come later; the story store is in no step of the order | XS (re-order) | Owner decision; `TASKS.md` and `FIRST_DRAFT.md` decision 10 |
| B2 | medium | The first rest-of-M4 plan (own neural voice) carries three system-level decisions: who owns audio, voice download outside `ai_access` (and F-Droid), the clip port | S | `isaqb` pass before that plan is written |
| B3 | medium | ADR-0018 has no allowed part dependencies; scene references and "used by stories" checks will run `library` ↔ `stage_sets` both ways | XS | Amend ADR-0018 in the plan "Parts of `stories`" |
| B4 | medium | A scene's reference to a stage set screen has no rule for edits and deletes, nor for where it is resolved (the theater must stay ignorant of stage sets) | S | The format change plan's ADR (under ADR-0003) |
| B5 | low | ADR-0018's `FigureCatalog` lacks reads `stories` uses today (`drawingBytes`, `maskBytes`, `allTags`) and the chosen plate's delete | XS | Plan "Parts of `stories`" |
| B6 | low | `VoiceSource.speak` grows one flag per voice rule (`narrator`); own voices and clips need the speaker | S | Own neural voice plan |
| B7 | low | The cost gate is enforced only where a consumer calls `ensureAiSend`; the writer's automatic retries and repairs must be in the tap's estimate | XS | Writer plan |
| B8 | low | The LLM format lives in `test/eval/story_format.dart` (952 lines); `tool/` imports `stories`' private codec; neither folder is checked | S | Writer plan |
| B9 | low | `FigureDeleter`, a use case with a rule, sits in `library/presentation` and drops plate errors silently | XS | With A11 (rest of M4) |
| B10 | low | Native code has no home rule (Personal Voice in `AppDelegate.swift`); the Dart guards don't see it | XS | Own neural voice plan (docs) |
| B11 | low | Docs drift: §5 rows of `ai_access` and `theater`, the line counts in ADR-0018 and §11, §12 terms, a stale `TASKS.md` line | S | Plan "Parts of `stories`" (docs task) |
| B12 | low | `AiGateway` returns JSON only; the AI background clean-up spike needs image output | XS | The background clean-up spike plan |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 5 modules and 6 parts in `drawings`; `--self-test`
  passes; `flutter analyze`: no issues. `architecture-rules.json` gained `parts.drawings` and `partDiagrams`.
- Hand-written lines in `lib/features` (no `*.g.dart`, no `*.steps.dart`), before → after the batch:

| Module | domain | data | presentation | total |
| --- | --- | --- | --- | --- |
| `drawings` | 5,464 → 5,918 | 7,886 → 7,777 | 8,199 → 8,551 | 21,654 → 22,504 (86 → 103 files) |
| `stories` | 1,838 → 1,849 | 2,209 → 2,078 | 4,456 → 4,487 | 8,529 → 8,440 |
| `ai_access` | 654 → 1,099 | 792 → 855 | 1,137 → 1,379 | 2,618 → 3,374 |
| `theater` | 551 → 638 | 340 → 461 | 3,322 → 3,597 | 4,227 → 4,710 |
| `story_script` | 1,022 | – | – | 1,089 (unchanged) |

- `drawings` by part: `library` 9,456 (47 files), `review` 5,819, `ai_scan` 3,785, `scanning` 1,674,
  `library_tabs` 1,208, `rendering` 449.
- `stories`: about 7,470 of its 8,440 hand-written lines are stage set code (about 88 %); the story side is the model,
  the storage codec, the database and a placeholder tab (about 970 lines).
- Largest files: `drawings/library/data/drift_drawing_library.dart` 1,397, `stories/presentation/stage_set_editor_screen.dart`
  1,294, `drawings/review/domain/review.dart` 941, `drawings/ai_scan/presentation/figure_fields.dart` 853,
  `theater/presentation/voice_settings_screen.dart` 806, `ai_access/presentation/ai_settings_screen.dart` 799.
- The `DrawingLibrary` port: 27 → 29 methods (`canStoreAnalysis`, `canStoreParts`); still exported to `stories` (A6).
- Outside `lib/`: `test/eval/story_*.dart` about 2,530 lines (the prototype writer, its format and inputs),
  `tool/story_player_main.dart` 203, `ios/Runner/AppDelegate.swift` +86.

## Findings

### B1 (high): recorded lines are ordered before the things they need
**Evidence.**
- The decided order: "own voices and recorded lines first (2026-12-17), then the parts of `stories` with
  `FigureCatalog`, the format change, the writer, the prompt screen with review and change round, manual adjustment"
  (`FIRST_DRAFT.md:721-722`; `TASKS.md:181` "after the own voices and recorded lines"; ADR-0018 status line).
- Recording a line needs a stored story: "in a saved story's script, tap a `say` line" and "the script line gets an
  optional recording reference (`story_script` + storage format bump + migration)" (`TASKS.md:208`);
  `FIRST_DRAFT.md:912-913`: "Planned for M4, right after stories can be saved (it needs a stored story to attach to)".
- No story can be saved today: the Stories tab is a placeholder (`stories/presentation/stories_tab.dart`, 35 lines)
  and "Story store: save/load stories in `stories.sqlite`" (`TASKS.md:205`) appears in none of the ten steps of the
  order.
- The format change is meant as one bump: "the action-effect step and the recording reference join the same bump if
  they are due" (`TASKS.md:187`).

Done first, recorded lines would have to bring the story store and a script view into `stories` before its parts
exist (the growth ADR-0018 wants to steer), and add a second storage bump with its own migration ahead of the M4 format
change.

**Proposal.** Split "own voices and recorded lines" and order the rest of M4 as:
1. Own neural voice (theater only: a voice or clip adapter and the voice delivery; no story store, no format change),
   with the audio ADR (B2).
2. Parts of `stories` with `FigureCatalog` (A6, A9, B3, B5).
3. The M4 format change, with the recording reference in the same bump (A10, A14, B4).
4. Story store (the `library` part: save, load, list; `validateScript` before save), unless the writer plan takes it
   as its first task.
5. Story modifiers spike, then the writer (B7, B8).
6. Prompt screen, review and change round.
7. Record a line in place, with the story editor v1 (it needs a saved story and a script view).
8. Manual adjustment.

Size XS (the order in `TASKS.md` and `FIRST_DRAFT.md`), but the owner set the order, so it is the owner's decision.

### B2 (medium): the first rest-of-M4 plan carries system-level decisions
**Evidence.**
- Own neural voice: "offered as downloads in the app without our own server … store-hosted asset packs on Google
  Play and the App Store, recommended; the F-Droid build bundles the voices" (`TASKS.md:209`). `TASKS.md:100` already
  noted "a download is a new network access outside `ai_access`". Architecture §8 (`architecture.md:132`) and the
  network guard state network access only for AI providers in `ai_access/data`.
- "ADR: who owns audio items (a new module next to `drawings` or `stories`; a new top-level module is the owner's
  decision)" (`TASKS.md:207`), due "after the Piper evaluation" (done 2026-12-17), so before the own voice.
- ADR-0010 asks for a clip port and one playback adapter; the theater has only `VoiceSource` (TTS) today.

CLAUDE.md's batch rule makes an executing session stop for a new top-level module or moved data ownership. If these
are left to the plan, the first plan of the rest of M4 is likely to stop half-way.

**Proposal.** Before the own neural voice plan is written, one `isaqb-software-architect` pass that settles and
records:
- the audio ADR (owner): recommendation, recordings and synthesized clips owned by `stories` (they attach to story
  lines; `stories.sqlite` plus a file folder), voice models owned by `theater` (a device resource like the TTS
  voices), no new module until an audio library needs one;
- voice delivery: platform asset packs (Play Asset Delivery, On-Demand Resources) keep the Dart code free of network
  APIs, so the guard holds; §8 and quality goal 1 say that the stores' asset delivery carries no family data; the
  F-Droid build bundles the voices (a build flavour, with its APK size in §11);
- the port: whether the neural voice is a `VoiceSource` adapter (synthesize, then play) or a clip source behind
  ADR-0010's clip port, and how both meet the `TimelineRunner` (see B6).

Size S. Placement: before planning the own neural voice.

### B3 (medium): ADR-0018 lacks the part dependencies
**Evidence.** ADR-0018 Decision 1 names `stage_sets`, `writing`, `sharing` and `library` and requires "other parts
use it only through that barrel, checked by `parts.stories`", but gives no allowed dependencies. For `drawings` the
part map was the core of the plan (`architecture-rules.json`, `parts.drawings`). The decided features create
relations both ways between `library` (stories) and `stage_sets`:
- a scene refers to a stage set screen (`library` → `stage_sets`);
- deleting a stage set or screen that stories use has to know about them (`stage_sets` → `library`), as deleting a
  figure already makes stage sets "skip it";
- the `.story` snapshot reads both (`sharing` → `library`, `stage_sets`).

Without a decided direction the executing session meets a part cycle, which the checker rejects.

**Proposal.** Add the map to ADR-0018 (and `architecture-rules.json`) in the plan "Parts of `stories`":
`stage_sets: []`, `library: [stage_sets]`, `writing: [library, stage_sets]`, `sharing: [library, stage_sets]`.
`stage_sets` learns "used by N stories" through a small port it declares (e.g. `StageSetUsage`), implemented in
`library` and wired in `stories`' providers, the same pattern as `MakeStageSetDrafts` between modules. Create
`writing` and `sharing` when their first file lands, not as empty folders. The story model and storage codec go to
`library`. Size XS.

### B4 (medium): the scene → stage set screen reference has no edit, delete or resolution rule
**Evidence.**
- Decided: "a scene refers to its stage set screen by id; only an exported `.story` file carries a snapshot (plate
  and figures)" (`FIRST_DRAFT.md`, decision 4; evaluation, owner's answer 4). The evaluation's seam table says
  "`story_script` gets a stage set screen reference next to `DrawingRef`. The theater gets the images through the
  existing images port".
- A screen's flat image is content-keyed: `recipeJson` with the library's `stamp` (`stories/domain/stage_set_flats.dart:44-58`),
  and only fixed silent figures are painted into it; live figures are played from the script's placements.
- The family can edit and delete stage sets today (`stage_set_editor_screen.dart`, `stage_sets_tab.dart`).
- `theater` depends only on `story_script` (ADR-0002); it can't know what a stage set screen is.

So it is open what a stored story plays after the family moves a fixed figure, makes a live figure fixed, removes a
screen or deletes the set; and whether `story_script` should hold a stage set concept at all.

**Proposal.** In the format change's ADR (under ADR-0003's rules):
- `story_script` holds an opaque backdrop reference (`ScreenRef`, a string like `DrawingRef`); `stories` resolves it
  before `validateScript` into the screen's current flat image through `TheaterImages`, so the theater stays as it is.
- Edits follow: a story plays the screen as it is now; the live figures come from the story's own cast and
  placements, which the story keeps.
- A screen or stage set used by stories can't be deleted silently: the delete names the stories (B3's port) and asks,
  behind the parent gate as every delete. Or: the story keeps its last snapshot, but the owner chose snapshots only
  for exports, so asking is the default.
- A reference that can't be resolved (restore, import without snapshot) plays the paper fill, with the story editor
  offering to pick a screen.

Size S, part of the format change ADR.

### B5 (low): `FigureCatalog` misses reads `stories` makes today
**Evidence.** ADR-0018 Decision 3 lists `drawings`, `figures`, `figure`, `spriteBytes`, `figureMetadata`,
`drawingMetadata`, `changes`. `stories` also calls `drawingBytes` (`stage_set_from_image_screen.dart:140`,
`stage_theater_images.dart:41`), `maskBytes` (`stage_set_from_image_screen.dart:240`) and `allTags`
(`stage_set_editor_screen.dart:266`), and deletes a chosen-removed plate with `DrawingLibrary.deleteFigure`
(`stories/data/library_plate_store.dart:18-19`), a write ADR-0018 assigns to `BackgroundPlates`.

**Proposal.** Add the three reads to `FigureCatalog` (or `hasMask` for the one `maskBytes` use) and
`BackgroundPlates.deletePlate(FigureId)` for the plate. Size XS, in the plan "Parts of `stories`".

### B6 (low): the voice port grows one flag per rule
**Evidence.** `VoiceSource.speak(text, language:, pitch:, speed:, narrator:)` (`theater/domain/voice_source.dart:12-18`),
called with `narrator: speaker is Narrator` (`theater/domain/timeline_runner.dart:115`). The adapter decides the voice
from the flag and the preferences (`chooseLineVoice`). Coming next: own neural voices, the LLM format's voice per role
(`deep`/`normal`/`high`), recorded and synthesized clips per line (ADR-0010).

**Proposal.** When the own voice changes the port anyway: pass who speaks and how, e.g. a `LineVoice`
(narrator or role id, the role's `Voice`, the line's position for a clip), and let the adapters map it. Size S, own
neural voice plan.

### B7 (low): the cost gate depends on each consumer
**Evidence.** `ensureAiSend` (`ai_access/presentation/ensure_ai_consent.dart:38`) is called at seven send buttons. The
gateway adds every paid request to today's spend (`policy_gateway.dart`, `_addSpent`) but never refuses one. The
writer will send more than once per tap: "one retry on an output-cap stop" and the repair round
(`TASKS.md`, `ScriptAuthor` line), and the change round.

**Proposal.** In the writer plan: the `maxCostUsd` passed to `ensureAiSend` covers every send one tap can cause (the
first answer, one retry, one repair), and ADR-0016's cost gate amendment says so. A gateway-side check is not needed
while the overrun is bounded by one tap. Size XS.

### B8 (low): the LLM format lives in `test/`, and `tool/` reads a private layer
**Evidence.** The proposed LLM format is "the prototype's schema (`test/eval/story_format.dart`)" (evaluation,
question 10), a 952-line file next to `story_eval.dart` and `story_inputs.dart`. `tool/story_player_main.dart:26`
imports `stories/data/story_storage_codec.dart`, and `test/eval/story_eval.dart:8-13` imports `ai_access` internals.
The boundary check covers `lib/` only. The AI scan's evaluation runs the app's own adapter, so its numbers stay true for
the app.

**Proposal.** The writer plan moves the format into `stories/writing/data` and the story eval imports it from there
(as `ai_scan_eval.dart` does with the scan's request); the test copy is deleted. The developer player may keep its
import while it is a debug tool; once the story store exists it reads stories through it. Size S.

### B9 (low): `FigureDeleter` is a use case in `presentation`
**Evidence.** `FigureDeleter` (`drawings/library/presentation/library_providers.dart:58-81`) holds a rule: delete the
figure and, for a cut-out, paint the plate again; the plate refresh runs `unawaited` with errors dropped, so a failed
refresh leaves a plate with the figure's hole without a later retry. Its siblings (`BackgroundPlates`) are domain
classes over ports.

**Proposal.** Move the class to `library/domain` (it uses only the `DrawingLibrary` and `BackgroundPlates` ports) and
keep the provider in `presentation`; the plate backfill (`plate_backfill.dart`) can mark a drawing whose refresh failed.
Size XS, with A11.

### B10 (low): native code has no home rule
**Evidence.** The Personal Voice channel is an enum inside `ios/Runner/AppDelegate.swift` (+86 lines), registered in
`didInitializeImplicitFlutterEngine`. The network and no-logging guards (`test/architecture`) read Dart only. The own
neural voice (sherpa-onnx or similar) and recording lines will add native code.

**Proposal.** A few lines in architecture §8: one Swift/Kotlin file per channel next to the runner
(`ios/Runner/PersonalVoiceChannel.swift`), channel names `kritzel/<module>/<name>`, the Dart side only in the owning
module's `data/`, and native code that neither logs nor uses the network (checked in review). Size XS, in the own
neural voice plan.

### B11 (low): docs drift
**Evidence.**
- Architecture §5 (`architecture.md:117`): the `ai_access` row lists `ensureAiConsent` and `AiSendNotice` but not
  `ensureAiSend`, `PortableSchema`/`checkPortableSchema`, `AnswerReader`, `AiProblem` with its messages; its data lacks
  the cost gate's setting and today's spend (`shared_preferences`). The `theater` row (`:114`) lacks the narrator's
  voice per language. §8 and the module pages have them.
- ADR-0018 Context and §11 (`architecture.md:248`): "about 11,400 hand-written lines, about 6,200 of them (54 %)
  for stage sets". 11,400 counts the generated drift code (2,959 lines); `stories` has about 8,440 hand-written
  lines, about 88 % of them stage set code. The decision stands (the share is larger), but the numbers mislead the next
  sizing.
- §12 lacks the batch's terms: cost gate, Personal Voice, narrator voice, portable schema.
- `TASKS.md:215` still says "the output check rejects any string longer than 500 characters"; scan-follow-ups replaced
  that with per-field limits (4,000 by default). The story limits in the same line are still open.

**Proposal.** One docs pass. Size S. The plan "Parts of `stories`" edits §5, §11 and ADR-0018 anyway; the `TASKS.md`
line can be fixed with this report's PR follow-up.

### B12 (low): the gateway has no image output
**Evidence.** `AiGateway.complete` returns `AiResult` with parsed JSON (`ai_access/domain/ai_ports.dart:11-14`); the
output check, the cost estimate and `AiSendNotice` assume structured text answers. The AI background clean-up spike
(`TASKS.md:217`) tests "an AI image model that removes the figures and returns a clean, empty background".

**Proposal.** The spike calls the image model through `ai_access`' client in `test/eval` (as the story spike did) and
records what an image answer needs: an image result type, size and format checks, the price per image in the
estimate, and the outgoing image in quality goal 1. If the owner takes the result into the app, that is an ADR-0016
amendment. Size XS, in the spike plan.

## Status of the previous review's findings (A1–A14)

| Id | Status | Evidence |
| --- | --- | --- |
| A1 | fixed | Six parts with `library: []`; the description vocabulary, the scan record and its codecs live in `library` (`library/domain/description_vocabulary.dart`, `stored_analysis.dart`, `library/data/analysis_codec.dart`); 0 violations |
| A2 | fixed | Pure `applyFinding`/`applyDrawingFindings` (`library/domain/apply_rules.dart`), called by the store in its transaction; `draftOf` in `review/domain/review.dart:908` |
| A3 | fixed | Per-field stored limits, default 4,000 code points, answers up to 256 KiB (ADR-0016 amendment) |
| A4 | fixed | Contact sheet in `drawings/rendering` behind `ContactSheets`; the guard checks all of `lib/` for OpenCV outside `drawings`' `data/` |
| A5 | fixed | `PortableSchema` (checked by the gateway in `checkRequestLimits`), `AnswerReader`, `AiProblem` with shared messages; consumers keep their own domain failures |
| A6 | open, placed | ADR-0018 Decision 3, plan "Parts of `stories`"; the port grew to 29 methods meanwhile; see B5 |
| A7 | fixed (owner's decision) | Opt-in cost gate, `ensureAiSend` at every send button; see B7 for the writer |
| A8 | fixed | Newer-version records and descriptions are never overwritten (`StateError`) in both stores |
| A9 | open, placed | Plan "Parts of `stories`" (draft rules and the size mapping still in `stories/presentation/stage_set_from_images.dart` and `stage_set_editor_screen.dart:79`) |
| A10 | open, placed | The M4 format change |
| A11 | open | `DriftDrawingLibrary` 1,462 → 1,397 lines, still every part's store; `TASKS.md:180` |
| A12 | fixed | ADR-0017 in §9, ADR-0005 and ADR-0016 amended, §1 payload, §11 AI risks, §12 terms, CLAUDE.md `ai_access` |
| A13 | open, placed | Offline batch (rename with the own endpoint) |
| A14 | open, placed | The M4 format change's docs |

## Are the rest-of-M4 decisions sound?
- **ADR-0018 (parts, no `stage` module):** sound. With stage sets at about 88 % of `stories` the case for a `stage`
  module is stronger than the ADR's numbers say, but nothing outside `stories` uses stage sets, and a part barrel keeps
  the move a folder move plus a database split. It needs its part map (B3) and a complete `FigureCatalog` (B5).
- **Parts before the format change, the format change before the writer:** right. The writer's LLM format maps onto
  the new script features (placement scale, effects, transform, screen references), and the format change should land
  in a module with inner boundaries.
- **The format change list:** sound, as one bump with one migration, if the recording reference joins it (B1) and
  the screen reference gets its rules (B4).
- **The writer (flow c, story slot, field limits, one retry):** sound and additive in `ai_access` (`AiModelSlot.story`,
  per-field limits already there). It should take its LLM format out of `test/` (B8) and estimate all sends of a tap
  (B7).
- **The order:** not right yet for recorded lines and the story store (B1); the first plan needs its architecture
  decisions first (B2).

## In good shape
- **Boundaries:** 0 violations; no new module or module dependency; the level-1 diagram and the `drawings` level-2
  diagram are checked against the code; the checker has a self-test in CI.
- **Parts of `drawings`:** one-way part graph with `library` at the bottom, a data entry (`library_data.dart`) for the
  shared OpenCV and storage helpers only, and a level-2 view on the module page that the checker compares with the code.
- **`ai_access` as the shared AI base:** consumers build schemas, read answers and show failures the same way; the
  portable schema is enforced centrally; the output check never drops what a store can hold; spend is counted even
  for refused answers; nothing about requests is kept beyond one number a day.
- **Theater ports:** `PersonalVoicePort` is a pure interface with a no-op for Android and tests and a tested channel
  adapter; Personal Voices are never chosen automatically, and ADR-0009 got its note.
- **Spike hygiene:** the prototype writer, its inputs and the developer player stay out of `lib/` and the release
  build; real-photo derivatives are not committed.
- **Persisted formats:** `drawings.sqlite` schema 11 is additive with a dump and a migration test; nothing else
  changed.
- **Docs in step:** the module pages of `drawings`, `ai_access` and `theater` match the code (parts, cost gate,
  Personal Voice, `FigureDeleter`); ADR amendments record each plan's decisions.
