---
type: Evaluation
title: "Architecture review of the M4 batch \"Story foundations\""
description: "Review of what the batch 'Story foundations' (PRs #107 own-neural-voice, #108 stories-parts, #109 effects-spike, #110 script-format-change, #111 story-store and the close-out #112) changed in structure, part and module boundaries, data ownership in stories.sqlite, ports (ResourceUsage, FigureCatalog, ScreenResolver, TheaterClips, VoiceSource, VoicePacks), domain purity, docs against code, sizes (theater 4,710 → about 10,000 lines) and app size, whether it followed the resources and audio spike, and whether the batch 'Story writing' can start; 11 findings (1 high, 3 medium, 7 low) with evidence, a proposed fix and its placement, plus the status of the previous review's findings B1–B12."
tags: [evaluation, architecture, review, stories, theater, resources, drawings, story_script, voice, story-foundations, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T18:00:00Z }
---

# Architecture review of the M4 batch "Story foundations"
Status: review done 2026-12-19 on `main` at b29a27d (the batch closed with PR #112), with the
`isaqb-software-architect` lens. It reports findings only; which of them go into `TASKS.md` or into the plans of the
batch "Story writing" is the owner's call. Scope: `git diff ddcd7f7..b29a27d` (main before the batch, the merge of
PR #106): PRs #107 own-neural-voice (own Piper voices, role voices, the app language setting, the Personal Voice
channel), #108 stories-parts (the parts `stage_sets` and `library`, the new module `resources`, `FigureCatalog`), #109
effects-spike (effect prototypes in `theater/presentation/effects`, `lib/core/crayon.dart`, the developer player),
#110 script-format-change (script and storage format v2 with its migration, `ScreenResolver`, `TheaterClips`,
`TheaterImages.palette`), #111 story-store (`stories.sqlite` schema 3, `StoryLibrary`, `ResourceUsage` wired in
`lib/app/usage_wiring.dart`, "Used in" and "By story", the story's own language) and #112; ADR-0018 (amendment and
note), [ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md),
[ADR-0021](../architecture/adr/0021-spoken-lines-clips-voice-packs.md),
[ADR-0022](../architecture/adr/0022-story-script-format-v2.md), the module pages,
[architecture.md](../architecture/architecture.md), `CLAUDE.md` "Project specifics", and the decisions of the
[resources and audio spike](architecture-spike-resources-audio.md).

Context taken as decided (not re-proposed): `audio` is a top-level module created by "Record a line in place"
(ADR-0019 reserved), voice models and clips stay in `theater`, `resources` is a vocabulary and not a store, usage is
answered by the using module (owner, 2026-12-18, "all as recommended"); the voices are bundled for now and iOS 16 is
the minimum (owner, 2026-12-19); one `stories.sqlite` held by the bottom part `stage_sets` (ADR-0018 amendment).

## Summary
The batch built what the spike decided, in the decided order and slicing: `resources` with the tag rules and
`ResourceRef` (the tag copy in `stories` is gone), `SpokenLine` instead of the `narrator` flag, `AudioPlayback`,
`VoicePacks`, `TheaterClips` with the runner's clip branch, the opaque `ScreenRef` resolved by `stories` so the theater
still knows nothing of stage sets, one storage bump (v2) with a migration, the JSON Schema and fixtures, the
`story_uses` index written in the story's transaction, and "where used" wired once in `lib/app`. The boundary check
reports 0 violations across six modules, six parts of `drawings` and two of `stories`; `flutter analyze` is clean; the
four architecture guards (network, no logging, OpenCV memory, the new channel home guard) pass. Ten of the previous
review's twelve findings are fixed or built; B7, B8 and B12 stay placed in the coming plans, B9 is still open.

The risks moved to two places. **The theater** doubled in one batch (4,710 → about 10,000 lines, 29 → 58 files): it
now holds a stage with effects and a complete on-device voice engine, without inner boundaries, and the voice packs
have no single wiring point although the store-ready delivery (+172 MB on Android, +194 MB on iOS) will need another
adapter (C2, C3). **The next batch** carries one decision nobody has taken yet: the prompt screen's on-device
speech-to-text, where a platform recognizer can send a child's voice off the device outside `ai_access` (C1, the one
high finding); and the story editor v1 with "Record a line in place" has no decided part home (C5). The rest is small:
a rule in the stage set editor widget (C4), a term clash for "mood" and "style" (C6), domain files that reach Flutter
through part barrels (C7), table ownership checked only in review (C8), usage lookups without an index (C9), the flaky
`settle` tests (C10) and docs drift (C11).

| Id | Severity | Finding | Size | Fits |
| --- | --- | --- | --- | --- |
| C1 | high | The prompt screen's "on-device speech-to-text" has no decision; platform recognizers may send a child's voice to Google or Apple servers, outside `ai_access` and the network guard, and F-Droid devices may have none | S | `isaqb` pass and ADR (owner: kids' privacy) before the prompt screen plan |
| C2 | medium | `theater` doubled (about 10,000 lines, 58 files) with no inner boundaries: stage, effects and a voice engine of about 4,050 lines; pure effect rules sit in `presentation/`; no level-2 view | S–M | A single plan alongside "Story writing", before "Mouths" or the next effects work |
| C3 | medium | Voice delivery isn't store-ready and has no single wiring point: `BundledVoicePacks()` is built in three places, so a store adapter means editing the engine and the screens; +172 MB APK, +194 MB iOS, the Android copy again in storage | XS now, M before the store | The wiring point with C2; the delivery plan before the first store release (`TASKS.md:269`) |
| C4 | low | The overwrite-or-copy rule lives in the 1,529-line stage set editor widget and compares screens through the storage codec; the story editor v1 is about to repeat the pattern | S | The "Record a line in place / story editor v1" plan |
| C5 | medium | The next batch's structure is open: which part holds the story editor v1 and the review, which parts use `audio`, and the new top-level module with its microphone plugin would stop a session unless the owner's approval is cited | XS | Planning of the batch "Story writing" |
| C6 | low | "Mood" and "style" mean three things: the script's effect pace and paper/crayon look, the modifiers spike's tone and genre, the AI scan's tag categories | XS | Story modifiers spike |
| C7 | low | Domain purity holds only for direct imports: `stage_sets/domain` uses a `drawings` type (`TagSet`) against its module page, and `library/domain/story_uses.dart` reaches `flutter_tts` through the `stage_sets` barrel | S | Writer plan (it creates `writing/domain`), first task |
| C8 | low | Table ownership in `stories.sqlite` is "checked in review"; `library`'s tables are declared and migrated in `stage_sets/data` | XS | Writer plan, or the first plan that adds a table |
| C9 | low | Stage set usage has no index (every lookup decodes every stage set) and the "users of several resources" helper exists twice | XS–S | Later, when measured; the helper with C4 |
| C10 | low | The flaky `settle` tests: widget tests wait for real I/O with a pump count; five copies of the helper | XS | Fix now, test-only PR |
| C11 | low | Docs drift: §11 sizes, §4 subdomains, the stack lines, level-1 labels, three stale `TASKS.md` lines, the theater page | S | Docs pass with the batch's first plan (or with this report's follow-up) |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 6 modules, 6 parts in `drawings`, 2 parts in `stories`;
  `--self-test` passes. `flutter analyze`: no issues. `flutter test test/architecture test/app/usage_wiring_test.dart
  test/features/resources`: all pass (network guard, no-logging guard, OpenCV memory guard, channel home guard).
- `architecture-rules.json` gained `resources: []`, `drawings → resources`, `stories → resources`, `parts.stories`
  (`stage_sets: []`, `library: [stage_sets]`, `writing` and `sharing: [library, stage_sets]`) and the level-2 diagram
  of `stories`.
- Hand-written lines in `lib/features` (no `*.g.dart`, no `*.steps.dart`), before → after the batch:

| Module | domain | data | presentation | total |
| --- | --- | --- | --- | --- |
| `theater` | 638 → 1,004 | 461 → 2,824 | 3,597 → 6,152 | 4,710 → 9,998 (29 → 58 files) |
| `stories` | 1,894 → 2,192 | 2,095 → 2,862 | 4,539 → 5,179 | 8,554 → 10,339 (37 → 52 files) |
| `drawings` | 5,971 → 5,975 | 7,814 → 7,817 | 8,736 → 8,921 | 22,780 → 22,978 |
| `story_script` | 1,022 → 1,353 | – | – | 1,089 → 1,434 |
| `ai_access` | 1,112 | 854 | 1,402 | 3,409 (unchanged) |
| `resources` (new) | 192 | – | – | 218 (4 files) |

- `stories` by part: `stage_sets` 8,210 (79 %), `library` 2,092. `theater` by area: the voices (ports, `NeuralVoice`,
  `RoutingVoice`, packs, clip cache, playback, TTS, Personal Voice, settings) about 4,050 lines, of them the neural
  stack in `data/neural/` 1,543 (German and English text normalizers and G2P, Piper config, PCM, ONNX); the effects in
  `presentation/effects/` 2,036; `theater_game.dart` 761 → 1,089.
- Largest files: `stories/stage_sets/presentation/stage_set_editor_screen.dart` 1,294 → 1,529,
  `drawings/library/data/drift_drawing_library.dart` 1,426 (A11), `theater/presentation/theater_game.dart` 1,089,
  `drawings/review/domain/review.dart` 941, `stories/library/data/story_storage_codec.dart` 925.
- Persisted formats: story storage format v2 (`story.v2.schema.json`, v1 kept, migration and fixtures),
  `stories.sqlite` schema 3 (additive, with dump and migration test); `drawings.sqlite` unchanged.
- New dependencies: `flutter_onnxruntime` (MIT, prebuilt ONNX Runtime) and `audioplayers` (MIT), both only in
  `theater/data`; a fragment shader `shaders/paper_light.frag`; voices fetched at build time by
  `scripts/fetch_voices.py`, pinned in `assets/voices/voices.lock.json`.
- App size (release, plan own-neural-voice, execution notes): APK arm64-v8a 34.3 → 206.3 MB (+172.0), armeabi-v7a
  +163.8, x86_64 +177.9; iOS `Runner.app` 32.6 → 226.7 MB (+194.1: voice files about 152 MB, ONNX Runtime linked
  statically 35 MB). On Android the packs are copied once more into app storage (about 150 MB).

## Findings

### C1 (high): the prompt screen's speech-to-text has no decision, and the obvious one leaks a child's voice
**Evidence.**
- The batch "Story writing" contains "Prompt screen: text + mic (on-device speech-to-text, DE/EN)" (`TASKS.md:195`);
  `FIRST_DRAFT.md` Q10 and §2/§4 of the architecture list on-device speech-to-text as planned. No ADR, evaluation or
  plan says which engine, which module owns it, or how "on-device" is enforced.
- The platform recognizers are not on-device by default. On Android, `SpeechRecognizer` uses the device's
  recognition service (usually Google's, which may send audio to its servers); "prefer offline" is a hint, and a
  forced on-device recognizer exists only on newer API levels. Many F-Droid devices have no recognition service at
  all. On iOS, `SFSpeechRecognizer` sends audio to Apple unless `requiresOnDeviceRecognition` is set and the language
  supports it. The common Flutter plugin (`speech_to_text`) passes an "on device" wish through, but cannot guarantee
  it on Android.
- The hard rule: only `ai_access` sends data off the device, after consent. The network guard
  (`test/architecture/network_guard_test.dart`) reads Dart only; an OS recognizer sends from outside the app, exactly
  the case ADR-0009 closed for text-to-speech ("network voices are never chosen or listed").
- The spike's `audio` module plans transcripts "from on-device speech-to-text" too
  ([spike](architecture-spike-resources-audio.md), section 1), so two features depend on the same open choice.

A prompt screen planned as "add the plugin, tap the mic" would send the child's spoken prompt to a cloud recognizer.
The batch rule makes the executing session stop at a change to the privacy rules, so leaving it to the plan stops
the batch half-way.

**Proposal.** One `isaqb-software-architect` pass before the prompt screen is planned, with an ADR for the owner
(hard rule):
- **The rule**, ADR-0009's twin: speech is recognized only on the device; a recognizer that may use the network is
  never used, and where none is available the mic button is not shown (typing always works).
- **The engine**, two options to measure in a short spike: (a) the platform recognizers in strict on-device mode
  (iOS `requiresOnDeviceRecognition`; Android's on-device recognizer where the API level has it, else no mic), small
  but uneven across devices and absent on F-Droid; (b) an own model (e.g. Whisper tiny/base or a sherpa-onnx model) on
  the ONNX Runtime the app ships already, the same on every device and F-Droid-clean, but tens of MB more (see C3) and
  slower on old phones.
- **Ownership:** a `SpeechToText` port declared by its consumer (`stories/writing/domain`, "dictate a prompt"), the
  adapter in `writing/data`; `audio` later uses the same engine for transcripts through its own adapter (a library
  dependency, not a module dependency). The microphone permission text names both uses.
Size S (the ADR); the spike, if (b) is in question, M. Placement: before the prompt screen plan.

### C2 (medium): `theater` doubled without inner boundaries
**Evidence.**
- 4,710 → 9,998 hand-written lines, 29 → 58 files in one batch (Measurements). `presentation/` has 18 files plus
  `effects/` with 7; `data/` 11 plus `neural/` with 10; `domain/` 13.
- It now holds three mechanisms that change for different reasons: the stage and timeline (Flame game, components,
  runner), the effects (2,036 lines: stage light, particles, figure effects, palettes) and the voices (about 4,050
  lines: `VoiceSource` adapters, `RoutingVoice`, `NeuralVoice` with German and English normalizers and G2P, packs,
  clip cache, playback, Personal Voice, voice settings). The neural stack is a generic subdomain (text to phonemes to
  PCM) inside a core module.
- Pure rules sit in `presentation/`: `effect_look.dart` and `effect_palette.dart` are documented as "pure Dart"
  (`docs/modules/theater.md`, "Effects") and imported by `test/eval` and `tool/`; the effect lifetimes ("one light at a
  time", one stream per weather kind, the particle caps 150/300 of ADR-0022) live in
  `presentation/effects/stage_effects.dart`, while the runner only forwards `StageEffectStep` to `StagePort.effect`
  (`domain/timeline_runner.dart:121`).
- The module page has no level-2 view; `drawings` got its parts at about 21,500 lines, after its parts had started
  to import each other (review A1).

**Proposal.** Give `theater` enforced parts now, while it is a folder move: `stage` (runner, stage port, game,
components, effects; the effect look and palette rules and the effect lifetimes moved into `stage/domain`) and
`voices` (the `VoiceSource` adapters, `neural/`, packs, clip cache, playback, Personal Voice, voice settings), with
`stage → voices` only through `voices`' entry (the runner needs `VoiceSource`, `AudioPlayback`, `TheaterClips`), a
`parts.theater` entry and a level-2 view on the module page that the checker compares. Alternative for the neural
stack: a local package under `packages/` with no app imports, if the owner wants it reusable. Size S–M, a single plan
alongside "Story writing" (which barely touches the theater), before "Mouths" (`TASKS.md:216`) or the next effects work.

### C3 (medium): voice delivery isn't store-ready and has no single wiring point
**Evidence.**
- ADR-0021 and the spike: "store downloads come later as further adapters [of `VoicePacks`] … without touching the
  engine". In the code the bundled adapter is constructed in three places: `NeuralVoice.shared`
  (`theater/data/neural_voice.dart:53-58`, a static singleton), `VoiceSettingsScreen`
  (`presentation/voice_settings_screen.dart:101`, `widget.voicePacks ?? BundledVoicePacks()`) and
  `registerVoiceLicences` (`presentation/voice_licences.dart:7`); `RoutingVoice.device()` builds the rest
  (`data/routing_voice.dart:36-47`), and `TheaterScreen` falls back to it (`presentation/theater_screen.dart:94`). A
  second adapter means editing an engine file and two screens, or a flag in each.
- Sizes: +172 MB per Android APK and +194 MB on iOS; Google Play caps the base module at about 200 MB compressed, and
  iOS asks before downloads over 200 MB on mobile data (`TASKS.md:269`). On Android the packs are copied once more into
  app storage (about 150 MB, ADR-0021, accepted). The F-Droid build can't take the prebuilt ONNX Runtime
  (`TASKS.md:267`).
- The voices are Flutter assets in `pubspec.yaml`, so every build flavour carries them; nothing selects per flavour.

**Proposal.**
- Now (XS, with C2): one place that chooses the `VoicePacks` adapter, e.g. a `theater` setup object or provider
  that the composition root fills (`lib/main.dart`) and that `NeuralVoice`, the voice settings and the licences read;
  no `BundledVoicePacks()` outside it. Then store and F-Droid flavours differ in one line.
- Before the first store release (M, its own plan, `TASKS.md:269`): flavour-conditioned assets (Flutter can tie an
  asset to a flavour) and per store one adapter: on Play an install-time asset pack, which Android reads through its
  `AssetManager` (whether that needs Google's closed asset-delivery library is the plan's first check; the spike ruled
  that library out of the default build); on iOS the voices stay in the app (App Store thinning; 200 MB is a prompt,
  not a limit) or move to On-Demand Resources; F-Droid bundles or ships system voices only. Measure quantized (int8)
  models in the same plan: they could halve the packs, at a quality cost the owner has to hear.
- If C1 picks an own speech model, its size joins this budget.

### C4 (low): a rule of ADR-0022 lives in the stage set editor widget
**Evidence.** "Saving a used stage set asks Overwrite or Save as a new copy" (ADR-0022, decision 10) is decided in
`_askUsed` of `stories/stage_sets/presentation/stage_set_editor_screen.dart:571-596`: a screen counts as changed when
`encodeScreens([s])` (the storage codec, `stage_sets/data/stage_set_codec.dart`, imported at line 15) differs after
dropping figures deleted in the library. The editor grew 1,294 → 1,529 lines, the largest file in `lib/`, and also
decides the dirty state by codec output (lines 216, 239). CLAUDE.md: business rules belong in domain code, not in
widgets. The next batch builds a second editor (story editor v1, review, record in place) with the same "used
elsewhere" questions for recordings (ADR-0020, "later the same for recordings").

**Proposal.** `changedScreens(StageSet stored, StageSet edited, {living})` as a pure function in
`stage_sets/domain` over value equality of `StageScreen` (not JSON text), called by the editor; move the dirty check
the same way. The story editor v1 starts with a controller and its edit rules in `writing/domain` (the pattern of
`drawings/review/presentation/review_controller.dart` with `review/domain/review.dart`), not in the screen. Size S,
in the plan that builds the story editor v1.

### C5 (medium): the next batch's structure is not decided
**Evidence.**
- ADR-0018 gives `writing` "the `ScriptAuthor` port, the LLM format, the prompt and review screens, the change round"
  and `library` "the story list and the story storage". The story editor v1 (`TASKS.md:211`: navigate scenes, edit
  text, record, swap figures, drag start places, pinch sizes) and "Record a line in place" (`TASKS.md:223`) are in
  neither. The owner's reuse rule suggests the review after generation and the editor v1 are one screen.
- "Record a line in place" creates the `audio` module (ADR-0019 reserved), a new module dependency
  `stories → audio`, a new plugin with native code (recording) and the microphone permission. The batch rule stops a
  session for "a new top-level module" unless the owner has decided it; the owner did on 2026-12-18 (the spike,
  "all as recommended"), but only a plan that cites it avoids the stop.
- Which parts may use `audio` is open: the part map constrains parts, not modules. `library` plays stored stories and
  so is the natural `TheaterClips` implementation; the editor records; `sharing` will export recordings.
- `TASKS.md:223` still says "an ADR on who owns the audio files (proposal: `stories`)" and lists the recording
  reference as a format bump still needed; both are settled (ADR-0019 reserved, `SayStep.recording: ClipRef` in v2).

**Proposal.** In the planning of "Story writing" (one `isaqb` pass, as for this batch):
- The review after generation and the story editor v1 are one flow in `writing` (prompt → draft → review/edit →
  change round → save through `library`), the change round keeping untouched scenes by their `Scene.id`.
- `audio` as ADR-0019 says, citing the owner's decision of 2026-12-18 in the plan; `TheaterClips` implemented in
  `library` (play), recording in `writing` (editor), export later in `sharing`; ADR-0019 states that.
- The recording plugin's licence and native code through the allowlist and the home rule (§8); the iOS check on
  simulators as for native changes.
- Fix `TASKS.md:222-223` when the plan is written. Size XS.

### C6 (low): "mood" and "style" mean three things
**Evidence.** `StoryScript.mood` (`StoryMood {calm, cheerful, exciting, spookyButKind}`, "the pace, easing and
darkness of its effects") and `StoryScript.style` (`StoryStyle {paper, crayon}`, how effects are drawn)
(`story_script/domain/story_script.dart:26-41`, "Open for the story modifiers spike"); the modifiers spike asks for
"mood/tone (funny, serious, sad …), style (fairy tale, rhyming, slapstick)" as writer inputs (`TASKS.md:207`); the AI
scan's tag categories `mood:` and `style:` describe drawings (ADR-0017). The glossary (§12) has no entry for either.
One word, three meanings inside the same bounded contexts (`stories`, the LLM format) will produce wrong mappings in
the writer and the prompt screen.

**Proposal.** The modifiers spike decides and records: the writer's modifiers are named "tone" and "genre" (or the
spike's words) and belong to the story's writing input (a `Story` field if kept, never the script, as the theater
doesn't need them), with a fixed mapping tone → `StoryMood` for the effects; glossary entries for story mood, effect
style, tone and genre. Size XS.

### C7 (low): domain purity holds only for direct imports
**Evidence.**
- `stories/stage_sets/domain/stage_set_analysis.dart:5` and `stage_set_library.dart:5` import
  `drawings/drawings.dart show TagSet` (new in this batch, description format v2). The module page says the opposite:
  "Stage sets: the parts' `domain/` use only `story_script` and `resources` types …, never `drawings` types"
  (`docs/modules/stories.md:15`).
- `stories/library/domain/story_uses.dart:7` imports the `stage_sets` part barrel for `screenOfRef`; that barrel
  exports providers and `StageTheaterImages`, so the domain file's import closure reaches `theater` and
  `flutter_tts`. The `drawings` barrel likewise reaches `flutter_riverpod`.
- A script following every import of each `domain/` file (in this review's scratch space, not committed) finds 13
  domain files whose closure reaches Flutter or a plugin: the 8 in `drawings` through `library/library.dart`
  (which exports `TagEditor`) since drawings-inner-parts, and 5 in `stories`, all new in this batch. Before the batch
  `stories`' domain had none. `check_boundaries.py` checks direct imports only.
`show` keeps the names out, so no domain code uses a Flutter type today; the cost is that the rule can't be checked,
domain code can't run under plain `dart test`, and the documented invariant is already false.

**Proposal.** In the writer plan, before `writing/domain` imports `library` and `stage_sets`:
- Extend `check_boundaries.py` (with a self-test case) so a `domain/` file's import closure must stay free of the
  forbidden packages.
- Meet it with pure entries: move `TagSet` (used by two kinds, drawing and stage set descriptions: the admission rule
  of `resources`) into `resources`, or keep it in `stage_sets/data` and give the domain its own type; give a part
  whose barrel exports widgets a pure model entry (e.g. `stage_sets/stage_sets_model.dart`) for other parts' domain
  code, and the same for `drawings/library`.
Size S.

### C8 (low): table ownership in `stories.sqlite` is checked in review only
**Evidence.** `StoriesDatabase` (`stories/stage_sets/data/stories_database.dart`) declares and migrates all six
tables, including `library`'s `stories` and `story_uses` (step `from2To3`); `stage_sets_data.dart` exports them to
other parts' `data/`. The ADR-0018 amendment and the module page say "only the owning part's store queries a table,
checked in review since the checker can't see it". `writing` (drafts, change rounds) and `sharing` (imports) may add
tables, and `audio` attachments may add links; each such change edits the bottom part's data folder.

**Proposal.** A small architecture test: the table getters and companions of `library`'s tables (`stories`,
`storyUses`, `StoriesCompanion`, `StoryUsesCompanion`) appear only in `library/data/`, the stage set tables only in
`stage_sets/data/`, and every later part gets a line when its first table lands; each migration step names the part
whose tables it changes. The decision itself (one database in the bottom part) stands. Size XS, in the writer plan or
the first plan that adds a table.

### C9 (low): stage set usage has no index; one helper exists twice
**Evidence.**
- `StoriesResourceUsage.usesOf` (`stories/library/data/stories_resource_usage.dart:47-55`) loads and decodes every
  stage set for each figure or plate asked; `allUses` does the same and runs on every change in the Figures tab
  (`drawings/library_tabs/presentation/figures_tab.dart:58`); a drawing's delete dialog asks per figure
  (`usesOfAll`). Stories use the `story_uses` index, as ADR-0020 decided ("an index table written with the user's own
  transaction"); stage sets don't.
- `usesOfAll` (`drawings/library/presentation/usage_names.dart:16-30`) and `storiesUsing`
  (`stories/stage_sets/presentation/stage_set_users.dart:10-25`) are the same loop (users of several resources, a
  failure counts as none), one filtering stories.

**Proposal.** Keep the scan until it is measured slow on a real library (a few dozen stage sets is fine); then a
`stage_set_uses` index written with the stage set, as `story_uses`. Move the helper into `resources` (`usesOfAll(usage,
refs, {kinds})`, identical for two users) with C4. Size XS–S.

### C10 (low): the flaky `settle` tests
**Evidence.** `TASKS.md:189`: `review_screen_test.dart` (cut assist) and `stage_set_from_image_test.dart` time out in
`pumpAndSettle` on CI and pass on rerun. Both run real I/O (a drift database on files, OpenCV, a temp folder) inside
widget tests and wait for it with a pump count: about 100 × 60 ms in `review_screen_test.dart:248-260`, 10 to 200 ×
70 ms for three spinner keys in `library_tab_harness.dart:258-272`, then an unbounded `pumpAndSettle`. There are five
copies of such a helper (`scan_screen_test.dart:160`, `try_on_stage_screen_test.dart:131`,
`ai_settings_screen_test.dart:94` and the two above). On a loaded runner the real I/O outlasts the count, a spinner
still turns, and `pumpAndSettle` times out.

**Proposal.** One shared helper in `test/support/` that waits for real I/O by wall-clock (`runAsync` in small slices
until no progress indicator is shown or a deadline of, e.g., 20 s passes, then fails with the busy widget's key), used
by all five; and the rule that new widget tests use in-memory stores and fake painters, leaving real I/O to data
tests and integration tests. Size XS, a test-only PR now (each flake reruns the checks).

### C11 (low): docs drift
**Evidence.**
- Architecture §11 (`architecture.md`, "`stories` is the busiest module"): "about 8,440 hand-written lines, about 88 %
  stage set code"; now 10,339, `stage_sets` 79 %. `theater` (about 10,000 lines, the voice engine) has no §11 entry.
- §4's subdomain table lacks `resources` (shared kernel) and speech synthesis (generic, inside `theater`); §2 "Given
  stack" and `CLAUDE.md` "Stack" lack `flutter_onnxruntime` and `audioplayers`.
- The level-1 diagram labels `stories → resources` and `drawings → resources` "refs, tags", but both use the
  `ResourceUsage` port too ("refs, tags, usage", as the spike drew it). §9 lists ADR-0021, ADR-0022, then ADR-0020.
- `TASKS.md:230` still says "the output check rejects … any string longer than 500 characters" (review B11; the
  limit is per field since scan-follow-ups); `TASKS.md:222-223` (C5).
- `docs/modules/theater.md`, "Effects": `effect_look.dart` and `effect_palette.dart` are called pure Dart but sit in
  `presentation/` (C2).

**Proposal.** One docs pass (S), with the first plan of "Story writing" or as a follow-up of this report; the §11
and level-2 parts of the theater with C2.

## Did the batch follow the resources and audio spike?

| Spike decision | Built | Note |
| --- | --- | --- |
| 1. `audio` module, created by "Record a line in place" | reserved (ADR-0019), not scaffolded | as decided; C5 for the plan |
| 2. Voice models and clips stay in `theater` | yes (packs, clip cache in `theater`) | |
| 3. `resources`, a vocabulary, no store | yes: `ResourceRef`, `ResourceKind`, `ResourceOrigin`, tag rules, `ResourceUsage` | `ResourceInfo` and `ResourceSearch` wait for their first users (story types b and c) |
| 4. Origin only | yes (`Story.origin`) | |
| 5. Usage answered by the user, wired in `lib/app` | yes (`usage_wiring.dart`, tested) | stage sets without an index (C9) |
| 6. Overwrite or copy; deletes name users | yes | the rule sits in the widget (C4) |
| 7. Bundled voices behind `VoicePacks` | yes | no single wiring point (C3) |
| 8. `SpokenLine`, `AudioPlayback`, `TheaterClips` | yes, with the runner's clip branch tested with a fake | |
| 9. Native code home rule | yes (`TheaterPersonalVoiceChannel.swift`, `kritzel/theater/personal_voice`, guard test) | |
| 10. Slicing | followed exactly | |

## Status of the previous review's findings (B1–B12)

| Id | Status | Evidence |
| --- | --- | --- |
| B1 | fixed | The owner's order (2026-12-18) was followed: own voices → parts → effects spike → format change with the recording reference → story store |
| B2 | fixed | The resources and audio spike (PR #103), ADR-0020, ADR-0021, ADR-0019 reserved |
| B3 | fixed | `parts.stories` in `architecture-rules.json`, the ADR-0018 amendment, usage across parts through `ResourceUsage` |
| B4 | fixed | ADR-0022 decisions 9 and 10: opaque `ScreenRef`, resolved per play, never stored resolved; overwrite or copy; deletes name stories, then paper |
| B5 | fixed | `FigureCatalog` with 11 members, `BackgroundPlates.deletePlate`; `stories` no longer sees `DrawingLibrary` |
| B6 | fixed | `VoiceSource.speak(SpokenLine)` with `prepare` (ADR-0021) |
| B7 | open, placed | Writer plan (the cost estimate covers retry and repair) |
| B8 | open, placed | Writer plan; `test/eval/story_format.dart` and the developer player (`tool/`, now with the effects lab) still read private layers |
| B9 | open | `FigureDeleter` is still in `drawings/library/presentation/library_providers.dart:72` |
| B10 | fixed | §8 native code rule, `channel_home_guard_test.dart` |
| B11 | mostly fixed | §5 rows, §12 terms, ADR-0018 numbers corrected; §11 numbers stale again and the `TASKS.md` 500-character line remains (C11) |
| B12 | open, placed | The AI background clean-up spike (`ai_access` unchanged in this batch) |

Of the older findings, A11 (`DriftDrawingLibrary`, 1,426 lines) stays open and A13 placed in the offline batch.

## Is the code ready for the batch "Story writing"?
- **Story modifiers spike:** ready; it should settle C6.
- **Writer (`ScriptAuthor`):** ready. `parts.stories` already allows `writing → library, stage_sets`;
  `FigureCatalog`, stage sets, `Story.sources`, `Scene.id` and the v2 format (scale, effects, transformations, journeys,
  stage wishes, mood and style) are what the spike's LLM format maps to (169 of 1,726 needs left, `TASKS.md` format
  follow-ups). Do C7 and C8 first, take the LLM format into `writing/data` (B8) and count every send of a tap (B7).
- **Prompt screen, review and change round:** blocked on C1 for the mic only; typing can be planned now. C5 for where
  the review lives.
- **Record a line in place with the story editor v1:** the format (`SayStep.recording`), `TheaterClips`, the runner's
  clip branch, `story_uses` for recordings and the `ResourceKind.recording` are in place; `audio` per ADR-0019 with C5;
  C4 for the editor's rules.
- **Manual adjustment:** the format has placement scale and figure per scene.
- **AI background clean-up spike:** independent; B12 applies.

## Verdict
The batch is sound and followed its decisions closely; no boundary, data-ownership or format rule is broken in the
code, and the story model as the central contract got its second version the way ADR-0003 asks. Two things should
not wait: decide speech-to-text before the prompt screen is planned (C1, kids' privacy), and decide the editor's home
and cite the `audio` approval when the batch is planned (C5). The theater's growth (C2, with C3's wiring point) is
the next structural step and is cheapest now, while nobody else is changing the theater.

## Recommended order
1. Now, small PRs: C10 (test helper), C11 (docs pass, without the theater parts).
2. In the planning of "Story writing": C5 (editor home, `audio` citing the owner's decision, `TASKS.md:222-223`) and
   C1 (the `isaqb` pass and ADR, the owner's decision; a spike if an own model is in question).
3. In the batch: C6 in the modifiers spike; C7, C8, B7 and B8 in the writer plan; C4 and C9's helper in the editor
   plan; B12 in the background clean-up spike; B9 with A11 when `drawings`' library is next touched.
4. Alongside the batch: C2 with C3's wiring point as one single plan (theater parts), before "Mouths" or more effects.
5. Before the first store release: C3's delivery plan (`TASKS.md:269`, with `TASKS.md:267`); C9's index when measured.

## In good shape
- **Boundaries:** 0 violations; the new module `resources` has no dependencies and passes its admission rule (only
  references, tags, origin and the usage port, each used by two modules); the level-1 diagram and both level-2
  diagrams are checked against the code.
- **The contract:** script and storage format v2 in one bump, with the JSON Schema per version, fixtures, a migration
  on a copy and the v1 decoder's strictness kept; a story of a newer format is listed but never overwritten.
- **The theater stays ignorant:** stage sets reach it as resolved images and palettes, recordings as an opaque
  `ClipRef` through `TheaterClips`; it still depends on `story_script` only.
- **Usage without a cycle:** `drawings` and `stage_sets` ask a `ResourceUsage` they don't implement; `stories` answers
  from its own data; the composition root wires it, with a test that the wiring is applied.
- **Native code and privacy:** the voice runs on the device, the voice files are fetched at build time with pinned
  hashes, the clip cache is never logged or exported, and the native channel follows the home rule with a guard.
- **Spike hygiene:** the effects lab and the developer player stay in `tool/`; the effects reached `lib/` only with
  the format change that plays them.
