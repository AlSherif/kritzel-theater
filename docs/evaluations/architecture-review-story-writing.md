---
type: Evaluation
title: "Architecture review of the M4 batch \"Story writing\""
description: "Review of what the batch 'Story writing' (PRs #116 audio-voices, #120 theater-performance, #121 story-modifiers-spike, #122 script-format-v3, #125 script-author, #129 speech-recognition, #133 prompt-screen, #134 record-in-place, #135 manual-adjustment, #137 sample-stories, #128 background-clean-up-spike) changed: the seven-module structure of ADR-0023 (the new editor module, story_script folded into stories/script, theater → stories), the parts of audio, theater and stories, data ownership (stories.sqlite v4, audio.sqlite, the sample pack install in lib/app), the ports (StoryStage, StoryEditing, Dictation, Recorder, RecordingCatalog, SampleFiles/SampleDrawings/SampleStageSets/SampleStories, ScriptAuthor), docs against code, sizes (stories 10,339 → 17,931 lines), the status of the previous review's findings C1–C11, and the structural prerequisites of the next batches 'One-tap story', 'Lighting & looks', free models and easy AI access; 9 findings (1 high, 3 medium, 5 low) with evidence, a proposed fix and its placement."
tags: [evaluation, architecture, review, stories, editor, audio, theater, drawings, ai_access, resources, story-writing, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T20:00:00Z }
---

# Architecture review of the M4 batch "Story writing"
Status: review done 2026-12-20 on `main` at fe83337 (plans 1–11 merged; the close-out PR #138 changes only
`CLAUDE.md`, `FIRST_DRAFT.md`, `TASKS.md`, `docs/log.md` and plan 11), with the `isaqb-software-architect` lens. It
reports findings only; which of them go into `TASKS.md` or into the plans of the next batch is the owner's call.
Scope: `git diff e259f3c..fe83337` (main after the batch's plans were merged as PR #114) for the batch's PRs #116
audio-voices, #120 theater-performance, #121 story-modifiers-spike, #122 script-format-v3, #125 script-author, #129
speech-recognition, #133 prompt-screen, #134 record-in-place, #135 manual-adjustment, #137 sample-stories and plan 10,
the background clean-up spike (#128); [ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md) (and its
amendment), [ADR-0022](../architecture/adr/0022-story-script-format-v2.md) (v3 amendment),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md) (amendment and note),
[ADR-0024](../architecture/adr/0024-speech-recognized-on-the-device.md), the module pages,
[architecture.md](../architecture/architecture.md), `architecture-rules.json` and `CLAUDE.md` "Project specifics".
The size counts include the single plans merged in the same range (cut-out fix #123, library polish #126; the
spikes #119, #124, #131 changed no app structure).

Context taken as decided (not re-proposed): the seven modules and their arrows of ADR-0023 (owner, 2026-12-19); the
voice engine in `audio` (ADR-0019); the platform speech service only by a parent's choice (ADR-0024, the owner's
exception); the cut assist's on-device model (ADR-0025); "One-tap story" now runs before "Lighting & looks", one after
the other, not in parallel (owner, 2026-12-20; PR #138).

## Summary
The batch carried out the biggest restructuring since M1 and kept the structure intact. `story_script` became the
part `stories/script`, the theater turned around (`theater → stories`, `drawings`, `audio`) and owns the show
screens, `stories` reaches the theater and the new `editor` only through two ports the shell wires (`StoryStage`,
`StoryEditing`), the voice engine moved into `audio` with its own `SpokenLine`, and `audio` got recordings
(`audio.sqlite`) and on-device dictation behind own channels. The boundary check reports 0 violations across seven
modules and 17 enforced parts (4 in `audio`, 6 in `drawings`, 4 in `stories`, 3 in `theater`); it now checks domain
purity over the whole import closure and compares four level-2 diagrams. Ten of the previous review's eleven findings
are fixed, as are B7, B8, B9 and A11; C3 is half done and C9's index stays deferred.

The risks moved to the next batch. **The one-tap story** needs the scan → AI scan → cut → stage set → story chain
as code without screens, and today every link of that chain is a screen or a `ChangeNotifier` in `presentation/`,
partly taking a `BuildContext` (D1, the high finding; it is also the owner's current pain: "i still have separate
steps"). **Spoken screen hints** need `audio` on `drawings`' screens, which may not use `audio` (D2). **Free models and
easy AI access** will otherwise copy the writer's repair round into every AI consumer (D3), and a third bundled model
is coming without a common delivery path (D4). The rest is small: edit no-op rules in the editor's controller (D5),
unwired port defaults that fail in different ways (D6), sample pack updates without a rule (D7), docs drift and four
packages the purity check doesn't know (D8), and the sizes to watch (D9).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| D1 | high | The one-tap flow has no code to call: scanning, the AI scan, the cut assist, "stage set from a picture" and the maker's doors are chained by screens and controllers in `presentation/` (`BuildContext`, `Navigator`); `drawings` exports no AI scan or cut use case | M–L | "One-tap story" planning: an `isaqb` pass, an ADR-0017 amendment, the first tasks of plan 1 |
| D2 | medium | Spoken screen hints: `drawings`' screens (scan, review, library tabs) can't reach `audio` (`drawings: [ai_access, resources]`); a new module arrow is a stop-and-ask item | XS (decision), S (build) | "One-tap story" planning, before the hints plan |
| D3 | medium | `ai_access` has one provider and one output mode (strict schema); the repair round lives only in the writer's adapter; JSON mode for free models and a project provider would be copied into each of five or six consumers | M | The free-models plan (alongside "One-tap story"), before the easy AI access batch |
| D4 | medium | C3's second half grew: voices (about 150 MB) and the cut-out model (106 MB) are bundled, LaMa (106 MB) is decided as an optional download, each "optional download before the beta" is planned on its own | M–L | One delivery decision (`isaqb` + ADR) before the plan that adds LaMa; built before the beta |
| D5 | low | The editor's controller decides which edit is no edit (`StoryEditorController.moveRole` … `swapSceneBackdrop`, `_sameFill`); the script types have no value equality | S | With the first editor change of "One-tap story" ("Edit a figure and ask the AI again" or versions) |
| D6 | low | Unwired port defaults differ (some throw, `resourceUsageProvider` and `stageSetUsageProvider` answer "unused"); `recordingUsageProvider`'s wiring and `editorOverrides()` in `main` are not tested; each batch adds a port (`LookVocabulary`, hints) | XS | One-tap plan 1 (it adds wiring), or a small PR now |
| D7 | low | Sample pack updates have no rule (an installed id is never installed again), so the v4 rewrite after "Lighting & looks" would not reach installs; `SystemMark` sits in `resources` with one user | XS–S | The plan that rewrites the samples in v4 (after "Lighting & looks") |
| D8 | low | Docs and checker drift: §11 sizes, §4 "later `ScriptAuthor`", `CLAUDE.md` "later `writing` … created by its first file"; `domainForbidden` misses `material_ui`, `record`, `audioplayers`, `url_launcher` | XS | Docs pass with One-tap plan 1, or a follow-up of this report |
| D9 | low | Sizes to watch: `stories` +73 % (now the module with the most work ahead), the 1,529-line stage set editor screen, `theater_game.dart` (1,132) before mouths and looks | XS (rules) | Batch planning of "One-tap story" and the revision of the "Lighting & looks" plans |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 7 modules, 4 parts in `audio`, 6 in `drawings`, 4 in
  `stories`, 3 in `theater`; `--self-test` passes. Docs validator: conformant, the 2 known warnings
  (`FIRST_DRAFT.md` links outside the bundle). `flutter test test/architecture test/app/usage_wiring_test.dart
  test/app/stage_wiring_test.dart`: 22 tests pass.
- `architecture-rules.json`: `story_script` gone; `audio: [resources]`, `theater: [stories, drawings, audio,
  resources]`, `editor: [theater, stories, drawings, audio, resources]`; `parts.audio` (`playback`, `voices →
  playback, dictation`, `recordings → playback`, `dictation`), `parts.stories` with `script` at the bottom,
  `parts.theater` (`effects`, `stage → effects`, `performance → stage, effects`); `partDiagrams` for four modules;
  `speech_to_text` and `flutter_onnxruntime` in `domainForbidden`.
- Hand-written lines in `lib/features` (no `*.g.dart`, no `*.steps.dart`), before → after (48,376 → 65,601):

| Module | domain | data | presentation | total (files) |
| --- | --- | --- | --- | --- |
| `stories` (with `script`) | 2,192 + 1,353 → 5,475 | 2,862 → 5,011 | 5,179 → 7,081 | 10,339 + 1,434 → 17,931 (52 + 7 → 85) |
| `theater` | 1,004 → 2,025 | 2,824 → 55 | 6,152 → 8,488 | 9,998 → 10,652 (58 → 54) |
| `audio` (new) | 888 | 3,361 | 2,286 | 6,690 (52) |
| `editor` (new) | 73 | – | 1,167 | 1,255 (6) |
| `drawings` | 5,975 → 6,591 | 7,817 → 9,041 | 8,921 → 9,173 | 22,978 → 25,133 (107 → 122) |
| `ai_access` | 1,112 → 1,135 | 854 | 1,402 → 1,406 | 3,409 → 3,436 |
| `resources` | 192 → 473 | – | – | 218 → 504 (4 → 7) |

- By part: `stories` `stage_sets` 7,736, `writing` 5,439 (new), `library` 2,790, `script` 1,864; `theater` `effects`
  4,774, `stage` 4,587, `performance` 1,261; `audio` `voices` 3,791 (the neural stack 1,543), `recordings` 1,810,
  `dictation` 814, `playback` 206; `drawings` `library` 10,552, `review` 6,913 (the cut-out model added), `ai_scan`
  3,813. `lib/app` 1,192 → 1,475 (`sample_install.dart` 223, three wiring files), `lib/core` 887 → 1,167
  (`pinned_assets.dart`).
- Largest files: `stories/stage_sets/presentation/stage_set_editor_screen.dart` 1,529 (unchanged),
  `theater/stage/presentation/theater_game.dart` 1,132, `stories/library/data/story_storage_codec.dart` 1,065,
  `drawings/review/data/imaging/opencv_figure_cutter.dart` 1,050, `drawings/review/domain/review.dart` 941;
  `drift_drawing_library.dart` fell 1,426 → 763 (A11).
- Barrel width (names exported): `drawings` 108, `stories` about 140 (the script whole plus 63), `audio` 51,
  `ai_access` 35, `resources` 18, `theater` 17, `editor` 2.
- Persisted formats: story storage format v3 (`story.v3.schema.json`, v2 → v3 migration and fixtures),
  `stories.sqlite` schema 4 (marks and "based on" as columns), `audio.sqlite` schema 1 (new), the sample pack's
  `manifest.json` format 1 (new, shipped, read by `lib/app`); `drawings.sqlite` unchanged in this batch.
- New dependencies: `record` (BSD-3-Clause, `audio/recordings/data`); own channels `kritzel/audio/dictation` (Swift,
  Kotlin) and the moved `kritzel/audio/personal_voice`.

## Findings

### D1 (high): the one-tap flow has no code to call
**Evidence.**
- The next batch starts with "a one-tap story from a picture: scan with the AI, stage set, roles and story in one flow,
  with an optional prompt that may name roles and figures" (`TASKS.md`, batch "One-tap story", first). The owner met
  the separate steps on a new picture (2026-12-20: the phone finds figures, the AI scan marks boxes, the phone repairs
  with the local model, "i still have separate steps").
- Every link of that chain is UI today:
  - the scan session (`drawings/scanning/presentation/scan_session.dart`, a `ChangeNotifier`) and the AI scan run
    (`ai_scan/presentation/ai_scan_run.dart`);
  - the cut assist runs inside the review's controller (`review/presentation/review_controller.dart:241-262`, which
    calls `assistCut` with the findings, the cutter and `FigureModel`);
  - the image menu's AI flow is `analyzeDrawingWithAi(BuildContext …)` and `cutAiFound(BuildContext …)`
    (`library_tabs/presentation/analyze_drawing.dart:18, 208`);
  - "stage set from a picture" is `makeStageSetFromImages(BuildContext …)` with `Navigator.of(context)`
    (`stories/stage_sets/presentation/stage_set_from_images.dart:33-37`), as is `makeStageSetDrafts`;
  - the maker's doors `openStoryMaker` and `_stageSetOf` take a `BuildContext` (`writing/presentation/story_doors.dart:28, 54`).
- `drawings.dart` exports the scan ports (`PaperScanner`, `PhotoSource`, `Segmenter`) but not `DrawingAnalyzer`, the
  cut assist or `FigureModel`. `stories` may use `drawings` (the arrow exists), but has nothing to call between
  "a photo" and "saved figures with a scan record".
- The owner's reuse rule (CLAUDE.md, "Reuse screens and flows") forbids a second version of these flows. A one-tap
  plan written against the code as it is must either drive screens programmatically or rebuild the chain in `stories`;
  both break a rule. The domain rules exist and are pure (`assistCut`, `cut_repair.dart`, `PaperCorners`, the
  stage set rules); only the orchestration is missing.

**Proposal.** One `isaqb` pass in the planning of "One-tap story", recorded as an ADR-0017 amendment, and the first
tasks of plan 1:
- **`drawings` gets one use case for the whole chain** ("find the figures in a photo"): straightened drawing →
  local presort → AI scan (optional, with an optional hint text from the prompt) → cut assist with the model and the
  repair → figures, plate and scan record saved; progress as a stream, cancellable, every failure falling back as the
  screens do today. It lives in the part that already sits above `ai_scan` and `review` (`scanning`, whose part map
  allows `library`, `ai_scan`, `review`), as a domain service over the existing ports with its provider in
  `scanning/presentation`, and is exported as a port through `drawings.dart`. The scan screen, the review's "Cut out
  the figures the AI found" and the image menu call the same use case; that also gives the manual path the one flow
  the owner asked for.
- **`stories/stage_sets` gets the core of "stage set from pictures" without a `BuildContext`** (pictures → saved
  stage set with default roles, the same rules as `makeStageSetFromImages`), which the existing screens wrap.
- **The orchestrator lives in `stories/writing`**: the maker's session gains a "from a photo" start, calls the two
  use cases, then the writer, and opens the review; one `ensureAiSend` with the summed estimate (the scan plus the
  writer's three sends, the rule of review B7); the optional prompt goes to the writer and, as names and roles, into
  the scan's hint (text with the image, inside `ai_access` and the consent as today). No new module arrow.
- Where the UI lives (a progress screen in `writing` that shows the steps, the review at the end) is the plan's
  decision; the existing screens stay the way to correct each step.
Size M–L. Placement: planning of "One-tap story", plan 1 (it blocks the batch's first plan).

### D2 (medium): spoken screen hints need `audio` where `drawings` may not go
**Evidence.** The batch's second item: "all user facing screens should have a spoken sentence in the narrator voice
… a hint plays automatically the first time a screen opens, a small speaker button replays it, a setting turns hints
off" (`TASKS.md`, "One-tap story", second). The narrator voice is `audio`'s (`deviceVoiceProvider`, `VoiceSource`).
`theater`, `stories` and `editor` may use `audio`; `drawings` may not (`allowedDependencies.drawings: [ai_access,
resources]`), yet it holds the scan, review, AI results and the Figures and Images tabs. `lib/core` may not import a
module. A new module dependency is one of the batch rule's stop items. Inside `audio`, the Voices settings screen
already pulls a second part only for one card (`voices → dictation`, the single import in
`voices/presentation/voice_settings_screen.dart:10`); the hints setting would be a third.

**Proposal.** Decide in the planning, with the owner's approval cited in the plan:
- **Recommended:** the arrow `drawings → audio`. `audio` depends only on `resources`, so no cycle is possible; a
  figure's sounds or a recording attached to a figure would need it later anyway. `audio` gets the hint mechanics in
  one place (a `ScreenHint` widget with the speaker button, the "heard once" memory and the setting), each module
  passes its own ARB text; the shell's home uses the same widget.
- **Alternative:** a hint widget in `lib/core` that speaks through a provider the shell overrides with `audio`'s
  narrator (keeps `drawings` free of `audio`, but puts a speaking port into the technical layer).
- The hints setting and the dictation switch go into one "Sound and speech" page composed by the settings hub (or a
  small settings part in `audio`), so `voices` stops importing other parts for settings cards.
Size XS for the decision, S for the build. Placement: planning of "One-tap story", before the hints plan.

### D3 (medium): `ai_access` is ready for one provider and one output mode only
**Evidence.**
- `AiGateway` has `complete` and `estimate` (`ai_access/domain/ai_ports.dart:11-20`); the slots are `vision` and
  `story` (`ai_request.dart:7-13`, `assets/ai_access/models.json`); the client is OpenRouter's
  (`data/open_router_client.dart`, `pkce_login.dart`); answers are strict-schema JSON (`PortableSchema`).
- The send-check-repair loop with its cost rule lives in the writer's adapter
  (`stories/writing/data/openrouter_script_author.dart:19-22, 84-122`: one retry, one repair, "at most three sends per
  tap, which `estimateCostUsd` covers"). The scan, the parts request and the stage set description have no repair
  round.
- Coming next: free models as a preferred choice per slot, "JSON mode with the schema in the instruction plus the
  answer check and a repair round" (`TASKS.md`, alongside "One-tap story"); a project provider ("Kritzel AI") from the
  easy AI access spike; an image answer for the background clean-up (B12's draft amendment in
  [background clean-up](background-clean-up.md)); translation and "ask the AI again" in "One-tap story". Each consumer
  (scan, parts, stage set description, writer, translation, image edit) would otherwise add its own repair loop, its
  own schema-in-instruction text and its own cost multiplier.

**Proposal.** An ADR-0016 amendment in the free-models plan (`isaqb` pass when it is planned):
- an output mode per model, chosen in `ai_access` from the model's capabilities (strict schema, or JSON with the
  schema in the instruction), never by the consumer;
- the check and one repair send in the gateway: the consumer passes its answer check, the gateway resends with the
  problems and counts the repair in `estimate`; the writer's adapter keeps only its domain repair (lost own lines);
- per slot, the capabilities a model must have (image input, an endpoint under `data_collection: deny`, an output
  mode) checked in one place, which the model picker uses to list free models;
- the provider behind a port inside `ai_access` (OpenRouter now), so the easy AI access batch adds an adapter instead
  of a second client; B12's image answer as a further result type there.
Size M. Placement: the free-models plan, before the easy AI access batch; the One-tap plans keep using `complete`.

### D4 (medium): model and voice delivery has no common path
**Evidence.** C3's wiring point is done (`voicePacksProvider`), its delivery half is open and grew: about 150 MB of
voices (`audio`) and 106 MB for EfficientSAM-S (`drawings`, ADR-0025) are bundled, both copied once more into app
storage on Android; LaMa with fp16 weights (106 MB) is decided as the local fill, "an optional download before the
beta" ([inpainting models](inpainting-models.md)); ADR-0025 and the voices each carry their own "optional download
before the beta" line, and `TASKS.md` keeps the store delivery of the voices (Play's base module limit) and the
F-Droid problem of prebuilt ONNX Runtime apart. The shared part exists only as a helper for locks and checked copies
(`lib/core/pinned_assets.dart`). Three owners building three download paths would mean three consent texts, three
Wi-Fi rules and three integrity checks.

**Proposal.** One decision (`isaqb` pass and ADR) before the plan that adds LaMa: a technical asset-pack source in
`lib/core` (bundled, downloaded from a pinned host with SHA-256 and resume, a mobile-data prompt, absent) behind which
each owner's port reads its files (`VoicePacks`, the cut-out model's files, the fill model), per-flavour asset sets
(the F-Droid build without prebuilt ONNX Runtime falls back as today), and the measured budget per store. Built before
the beta. Size M–L.

### D5 (low): the editor's controller decides which edit is no edit
**Evidence.** `StoryEditorController` (`editor/presentation/story_editor_controller.dart:136-195`) returns "unchanged"
before calling the pure operations when the place, size, figure or backdrop is the same, with its own `_sameFill`
comparison; the last fix of the batch was one of these rules ("don't count a stage change to what is there already as
an edit", 26923f7). The script types have no value equality (only `LinePath` defines `==` in
`stories/script/domain/script_edits.dart`). ADR-0023: "every rule of a valid story and the basic edit operations are
pure functions in `stories/script`; the editor holds only the session". A second editor (the review, "Edit a figure
and ask the AI again") would repeat them.

**Proposal.** The operations in `script_edits.dart` return an `Unchanged` result (a third `EditResult`) when the edit
changes nothing, decided over value equality of `StagePoint`, `Placement`, `Backdrop` and `Fill`; the controller only
applies results. Size S. Placement: the first plan of "One-tap story" that touches the editor.

### D6 (low): unwired ports fail in different ways
**Evidence.** `StoryStage` and `StoryEditing` default to `Unwired…` and throw; `recordingUsageProvider` fails safe
(the tidier keeps everything, `audio/recordings/presentation/recording_providers.dart:47-65`); `drawings`'
`resourceUsageProvider` and `stageSetUsageProvider` default to `NoResourceUsage`, so an unwired entry point deletes a
used figure without naming its stories. `test/app/usage_wiring_test.dart` checks drawings and stage sets, not
`recordingUsageProvider`; no unit test checks that `main` applies `editorOverrides()` (only integration tests use
it). "Lighting & looks" adds `LookVocabulary` (plan 4), D2 may add a hint port.

**Proposal.** One `appOverrides()` in `lib/app` used by `main.dart` and the tests that build the app, one test that
every port provider is wired in it, and fail-safe unwired defaults everywhere (an error, never "unused"). Size XS.
Placement: One-tap plan 1, which adds wiring anyway, or a small PR now.

### D7 (low): sample pack updates have no rule
**Evidence.** `installSamples` installs only ids never installed (`lib/app/sample_install.dart:136-165`; a deleted
sample stays remembered); plan 11 promised "without overwriting a resource the family changed", but nothing updates
one it didn't change. `TASKS.md` (after "Lighting & looks"): "the sample stories written again with looks and lights in
format v4"; with the same ids they would never reach an installed app, with new ids the v3 copies would stay beside
them. Separately, `SystemMark` (`resources/domain/system_marks.dart`) has one user (`stories`), against ADR-0020's
admission rule, and "sample" is said twice (drawings by origin demo, stories by mark and origin).

**Proposal.** In the plan that rewrites the samples: each owner's sample port gets an update (replace a sample that
still carries its mark and is unchanged since install, by a content hash kept in the sample memory; keep an edited
one; never bring back a deleted one), the orchestration stays in `lib/app`; when `.story` sharing comes, the pack
becomes a set of `.story` bundles read by the same import. Move `SystemMark` into `stories` until a second kind stores
marks, or note the exception in ADR-0020. Size XS–S.

### D8 (low): docs and checker drift
**Evidence.**
- Architecture §11: "`stories` … about 11,400 hand-written lines (`stage_sets` 7,750, `library` 2,130, `script`
  1,440)", now 17,931 with `writing` 5,439; "`theater` … about 7,350 lines … (`effects` 2,120)", now 10,652 with
  `effects` 4,774; no entry for `audio` (6,690 lines, two native channels, a database).
- §4: "domains declare ports (`DrawingAnalyzer` …, `StageSetAnalyzer` …, later `ScriptAuthor`)"; `ScriptAuthor`
  exists.
- `CLAUDE.md` "Parts inside a module": "later `writing` and `sharing` → all three, created by their first file";
  `writing` exists. (The batch line is fixed by PR #138.)
- `architecture-rules.json` `domainForbidden` lists `flutter`, `flame`, `drift`, `flutter_onnxruntime` and others, but
  not `material_ui` (the app's Material, `package:material_ui`, which `^package:flutter/` doesn't match), `record`,
  `audioplayers` or `url_launcher`, all in `pubspec.yaml`. No domain file imports them today (checked), but the
  checker wouldn't see it.

**Proposal.** One docs pass with One-tap plan 1 or as a follow-up of this report, and the four packages added to
`domainForbidden` (with a self-test case for `material_ui`). Size XS.

### D9 (low): sizes to watch
**Evidence.** `stories` grew 73 % in one batch and gets most of "One-tap story" (the one-tap orchestration, story
types b and c, versions and translation, modifiers round 2) in `writing`, whose maker already has a 613-line screen
and a 583-line controller. The stage set editor screen is still the largest file (1,529 lines; C4 moved its rule,
not its size). `theater_game.dart` (1,132) is where mouths and the looks would land.

**Proposal.** No split now. Three rules for the planning: a new flow in `writing` gets its own session in
`writing/domain` and its own controller (the pattern of `story_session.dart` and `story_maker_controller.dart`),
not branches in the maker; the stage set editor screen is split into its panels when a plan next touches it; mouths
go into `figure_component.dart` and the looks into the planned `theater/looks` part, not into `theater_game.dart`.
Revisit `stories` when `writing` passes about 8,000 lines.

## Status of the previous review's findings (C1–C11) and older open ones

| Id | Status | Evidence |
| --- | --- | --- |
| C1 | fixed | ADR-0024: `audio/dictation`, own channels with `requiresOnDeviceRecognition` and `createOnDeviceSpeechRecognizer`, the parent's setting, `native_dictation_guard_test.dart`; the hard rule names the owner's exception |
| C2 | fixed | ADR-0023: `parts.theater` (`effects`, `stage`, `performance`), the pure effect rules in `effects/domain`, the level-2 view checked; the voice engine left the theater (ADR-0019) |
| C3 | half | The one wiring point `voicePacksProvider` is built; the store-ready delivery is open and grew (D4) |
| C4 | fixed | `changedScreens` in `stage_sets/domain/stage_set_changes.dart`; the editor's no-op rules repeat the pattern (D5) |
| C5 | fixed | ADR-0023 (`editor`, owns no stories, `StoryEditing`), ADR-0019 amendment (`recordings`), `RecordedClips` in the theater |
| C6 | fixed | Tone and genre in the brief, never in the script; glossary entries for tone, genre, story mood and effect style |
| C7 | fixed | The checker follows each `domain/` file's import closure; `TagSet` and `TagCategory` in `resources`; `library/library_model.dart` |
| C8 | fixed | `test/architecture/stories_tables_test.dart` (and `drawings_tables_test.dart`) |
| C9 | half | The shared helper is `usesOfAll` in `resources`; the stage set usage index stays deferred until measured (the one-tap flow makes a stage set per picture, so measure it there) |
| C10 | fixed | `test/support/real_io.dart` (`settleRealIo`), PR #115 |
| C11 | fixed, drifted again | The listed items were fixed; §11 and two lines drifted again (D8) |
| B7 | fixed | The writer's estimate covers three sends per tap |
| B8 | fixed | The LLM format is in `stories/writing/data/llm`; `test/eval/story_eval.dart` runs the app's adapter |
| B9 | fixed | `FigureDeleter` in `drawings/library/domain/figure_deleter.dart` |
| B12 | placed | The draft ADR-0016 amendment for an image answer is in the background clean-up evaluation, not applied (owner's decision 5); with D3 |
| A11 | fixed | `DriftDrawingLibrary` 1,426 → 763 lines, one drift accessor per concern (library polish) |
| A13 | placed | Offline batch, unchanged |

## What the next batches need

| Batch item | Structure today | Prerequisite |
| --- | --- | --- |
| One-tap story from a picture | every link is UI | D1 (blocking), D6 with its wiring |
| Spoken screen hints | `drawings` can't use `audio` | D2 (the owner's go for an arrow) |
| Story types b and c | `FigureCatalog` (metadata, tag counts), `StageSetCatalog`, `RecordingCatalog` exist; `stories` may use all three owners | a metadata query on `FigureCatalog` and a local pre-selection in `writing/domain`; `ResourceSearch` in `resources` only if a screen searches across kinds |
| Versions and "Translate this story" | `basedOn` and marks in schema v4, the story's own language | translation as a new story with `basedOn` needs no format bump; a language version inside one story would (decide in the plan); the send through the writer's port, D3 later |
| Mouths | the parts request and `FigureParts` in `drawings`; the runner knows when a line starts and ends | the mouth through `TheaterImages`/`FigureCatalog`; no amplitude from `audio` needed for an up-and-down move |
| Edit a figure and ask the AI again | the parts request is per figure | a per-figure scan request in `ai_scan`, through D1's use case; D5 if the editor is touched |
| Story modifiers round 2 | evaluation only | none |
| "Lighting & looks" (after "One-tap story") | plans at revision 1 written against fe83337 | revise plans 2 (scan request, scan record v3) and 6 (the writer's instructions) after "One-tap story" changed both; `LookVocabulary` joins D6's `appOverrides()`; the new `theater/looks` part as planned; one format bump (v4) there, so "One-tap story" should avoid a format change |
| Free models as a preferred choice | one output mode, the repair in the writer | D3 |
| Easy AI access (before the beta) | one provider, OpenRouter's client and login | D3's provider port; D4 if downloads come from the project |

## Verdict
The batch is sound: the restructuring of ADR-0023 and ADR-0019 landed as decided, with no boundary, data-ownership or
format rule broken, and the checker is stronger than before (import closure, four level-2 diagrams, table ownership
tests). The new `editor` is small and owns nothing, `audio` speaks without script types, and the theater still plays
only a `ValidScript`. One thing should not wait: the one-tap story needs the chain from photo to story as code without
screens before its first plan is written (D1). D2 needs a decision from the owner in the same planning; D3 and D4 are
the groundwork for the free and easy AI access and for the beta's size.

## Recommended order
1. Now or with One-tap plan 1: D6 (wiring test, fail-safe defaults), D8 (docs pass).
2. In the planning of "One-tap story": D1 (the `isaqb` pass, ADR-0017 amendment, plan 1's first tasks), D2 (the owner's
   decision on `drawings → audio`), D9's rules.
3. In the batch: D5 with the first editor change; C9's index measured in the one-tap flow.
4. Alongside: D3 in the free-models plan.
5. Before "Lighting & looks" starts: revise its plans 2 and 6 against what "One-tap story" changed.
6. Before the plan that adds LaMa, and before the beta: D4. D7 with the samples' v4 rewrite.

## In good shape
- **Boundaries:** 0 violations across 7 modules and 17 parts; domain purity checked over the import closure; the
  level-1 and four level-2 diagrams are compared with the code; table ownership has tests in both databases.
- **The turn of the theater:** no cycle; `stories` plays and edits through `StoryStage` and `StoryEditing`, wired once
  in `lib/app`; the theater reads stage sets through the narrow `StageSetCatalog` and the playable story.
- **The contract:** format v3 in one bump with schema, fixtures and migration; edits are pure functions returning
  `Edited` or `EditRefused`, refusing an edit that brings in a blocking issue.
- **Privacy:** dictation on the device by default with native guards and a per-device route check; recordings never
  leave the device; the writer sends text only, through `ai_access`, with the cost gate covering every send of a tap.
- **Data ownership:** `audio.sqlite` and the recordings' files in `audio`, the store's v4 in `stories`, each sample
  owner installing its own part through its own port; `lib/app` only orders the installs and remembers ids.
- **Spike hygiene:** the modifiers and background clean-up spikes changed no app structure; their code is in
  `test/eval` and their decisions in the evaluations.

## Checks run
- `python3 scripts/check_boundaries.py` and `--self-test`: pass (0 violations).
- `okf_validate.py docs`: conformant, 2 known warnings.
- `flutter test test/architecture test/app/usage_wiring_test.dart test/app/stage_wiring_test.dart`: 22 tests, all pass (network, no-logging, OpenCV memory, channel home,
  search field and table ownership guards; the usage and stage wiring).
