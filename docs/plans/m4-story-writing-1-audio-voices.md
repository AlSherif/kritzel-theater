---
type: Plan
title: "M4 · Story writing · 1/11 · The audio module takes the voice engine"
description: "First half of the module restructuring the owner agreed on 2026-12-19: a new top-level module audio (ADR-0019, written as accepted) with enforced parts playback and voices takes the whole voice engine out of theater (VoiceSource with its own SpokenLine free of script types, RoutingVoice, the own Piper voices on ONNX Runtime, voice packs behind one wiring point (review C3), the clip cache, AudioPlayback, the system voices, Personal Voice with its channel renamed kritzel/audio/personal_voice, the voice preferences with the same stored keys, the voice settings screen); theater keeps the stage, the role voice rule and the stage settings and now depends on audio; the settings hub shows Stage and Voices. No behaviour change for the family beyond the split settings entry."
tags: [plan, audio, theater, voices, architecture, restructuring, native, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: audio-voices
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 1/11 · The audio module takes the voice engine

Ticket: none. TASKS.md, M4: "Module structure, part 1: the `audio` module with the voice engine" (owner, 2026-12-19,
FIRST_DRAFT.md "Review of \"Story foundations\", the module structure and speech recognition"; the owner's words: "the
voice engine should go into audio no?"). With review C3's single wiring point
([review](../evaluations/architecture-review-story-foundations.md)). Batch plan 1 of 11. Mode **detailed**: a new
top-level module (approved by the owner 2026-12-18 and, with its new scope, 2026-12-19), a moved data ownership
(voice preferences, voice packs, clip cache: approved 2026-12-19), a renamed native channel.

## Outcome and scope
- **Outcome:** `lib/features/audio/` exists with the parts `playback` and `voices` (enforced like `stories`' parts) and
  the barrel `audio.dart`. Every voice file of `theater` lives there; `theater` keeps the stage, the timeline runner,
  the role voice rule (`role_voices.dart`), `TheaterClips`, the stage preferences and the stage settings, and uses
  `audio` through its barrel. `BundledVoicePacks` is constructed in exactly one place (C3). The settings hub has
  "Stage" (theater) and "Voices" (audio) where "Theater settings" was.
- **Acceptance:** a show sounds exactly as before (same voices, role voices, tempo, narrator voice, Personal Voice);
  the family's stored voice choices survive the update (same keys); boundary check 0 with `audio` and its parts; the
  full integration suite passes on Android in CI and on an iPhone and an iPad simulator locally (native change).
- **Non-goals:** no recordings, no dictation, no Sounds tab body (plans 6 and 8 add the parts `dictation` and
  `recordings`); no `story_script` move and no Play screen move (plan 2); no store voice delivery (M5 line); no change
  of the on-disk paths of the unpacked packs or the clip cache (Decision 5).

## Repository and architecture
- Voice files today (`lib/features/theater/`, about 4,050 lines): `domain/` `voice_source.dart`, `spoken_line.dart`,
  `audio_playback.dart`, `voice_packs.dart`, `voice_choice.dart` (uses `ScriptLimits.minVoice/maxVoice` in
  `applyTempo`), `personal_voice.dart`; `data/` `routing_voice.dart`, `neural_voice.dart` (`NeuralVoice.shared`
  builds `BundledVoicePacks()` at line 54), `neural/` (10 files), `bundled_voice_packs.dart`, `clip_cache.dart`,
  `audio_player_playback.dart`, `flutter_tts_voice.dart`, `voice_catalog.dart`, `personal_voice_channel.dart`,
  `voice_preferences.dart`; `presentation/` `voice_settings_screen.dart` (676 lines, holds the stage section too;
  `BundledVoicePacks()` at line 101), `personal_voice_card.dart`, `voice_licences.dart` (`BundledVoicePacks()` at
  line 7). `RoleLineSpeaker` carries the script's `Voice` and `RoleId`; the runner builds `SpokenLine`s
  (`timeline_runner.dart`).
- Native: `ios/Runner/TheaterPersonalVoiceChannel.swift` (`kritzel/theater/personal_voice`, registered in
  `AppDelegate.swift:20`, listed in `project.pbxproj` four times); `test/architecture/channel_home_guard_test.dart`.
- Users outside `theater`: `lib/main.dart` (`registerVoiceLicences`), `lib/app/settings_screen.dart`
  (`VoiceSettingsScreen`), `stories` (`VoiceSource` parameters of `StoriesTab`, `TryOnStageScreen`, `playStageSet`,
  `openShow`, `playStoredStory`, for tests), tests (`test/features/theater/*voice*`, `neural/`, `clip_cache`,
  `personal_voice_*`, `routing_voice`, `flutter_tts_voice`, `voice_*`), integration tests `voice_test.dart`,
  `voice_settings_test.dart`, `own_voice_test.dart`, `speaker_cues_test.dart`, `tool/story_player*`.
- Assets `assets/voices/` (fetched by `scripts/fetch_voices.py`, lock `assets/voices/voices.lock.json`) stay where they
  are; only their owner changes.

```mermaid
%% Level 1 after this plan, affected slice (new: audio and its arrows; theater -> audio replaces the voice code inside theater)
flowchart LR
  shell["app shell (lib/app)"] -- "settings hub: Stage, Voices" --> audio["audio (new)<br/>playback, voices"]
  stories -- "play" --> theater
  stories -- "voice for tests (until plan 2)" --> audio
  theater -- "speak lines, play clips" --> audio
  theater -- "read script" --> story_script
  audio -- "text-to-speech, audio out, Personal Voice" --> device[[Device platform]]
```

```mermaid
%% Level 2 of audio (new); dashed = parts created by later plans of this batch
flowchart LR
  voices["voices<br/>VoiceSource, SpokenLine, RoutingVoice, own Piper voices, packs, clip cache,<br/>system voices, Personal Voice, voice preferences, Voices settings"] -- "play clips" --> playback["playback<br/>AudioPlayback, Clip"]
  recordings["recordings (plan 8)"] -.-> playback
  dictation["dictation (plan 6)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Audio's own line type | `audio/voices/domain/spoken_line.dart`: `SpokenLine(text, language, speaker)`, `LineSpeaker` sealed: `NarratorSpeaker`, `RoleLineSpeaker(String role, VoiceShape shape)`; `VoiceShape(pitch, speed)` with `VoiceShape.standard`; `VoiceLimits.minSpeed/maxSpeed` (and pitch limits) with the same values as `ScriptLimits.minVoice/maxVoice`, used by `applyTempo`. `audio` imports no script type; `theater` maps `RoleId`/`Voice` to them in the runner, and a theater test checks the limits agree | Owner: "prefer audio speaking its own `SpokenLine` without script types"; keeps `audio → resources` only. Rejected: `audio → stories` (an upward dependency for two numbers) | owner, isaqb |
| 2. Parts | `playback` (`AudioPlayback`, `Clip`, `ClipFormat`, `PlaybackUnavailable`, `AudioPlayerPlayback`) and `voices` (everything else above); `parts.audio`: `playback: []`, `voices: [playback]`, `recordings: [playback]`, `dictation: []` (the last two listed ahead, created by plans 8 and 6); `partDiagrams.audio` → `docs/modules/audio.md` | The module starts at about 4,000 lines; parts now are a folder move (review C2's lesson); recordings will share playback | review C2 |
| 3. What stays in `theater` | `role_voices.dart` (a performance rule over the cast), `TheaterClips` (the stage's port for recorded lines; implemented in plan 2/8), `stage_preferences.dart` (`theater.cue`, `theater.caption`), `StageSettingsSection` and the live `StagePreview`, now hosted by a theater `StageSettingsScreen` ("Stage") | The stage settings are the theater's (owner) | owner |
| 4. One wiring point (C3) | `voicePacksProvider` in `audio/voices/presentation` is the only place that constructs `BundledVoicePacks`; `NeuralVoice` gets its packs from the caller (no static construction), `registerVoiceLicences(VoicePacks)` takes them, the Voices screen reads the provider; `lib/main.dart` creates a `ProviderContainer`, registers the licences with `container.read(voicePacksProvider)` and runs the app in an `UncontrolledProviderScope` (or an equivalent with one construction site). The theater's default voice comes from an audio factory or provider (`deviceVoiceProvider` or `RoutingVoice.device(packs)`), never from a second `BundledVoicePacks()` | Store and F-Droid flavours then differ in one line (review C3). Check: `grep -rn "BundledVoicePacks(" lib` lists one call | review |
| 5. Stored data | Keys unchanged: `theater.voice.<lang>`, `theater.narratorVoice.<lang>`, `theater.tempo` (now `audio`'s, documented as legacy names); the unpacked packs stay in `<app support>/theater/voice-packs/`, the clip cache in `<app cache>/theater/voice-clips/` | Owner: "the SAME stored keys"; moving the Android pack copy would copy about 150 MB again. Rejected: renaming with a migration | owner |
| 6. Native channel | Renamed to `kritzel/audio/personal_voice`; `ios/Runner/AudioPersonalVoiceChannel.swift` (enum `AudioPersonalVoiceChannel`), `AppDelegate.swift` and `project.pbxproj` updated; the Dart side in `audio/voices/data/personal_voice_channel.dart`; the guard test's expectations follow | Native code home rule (`kritzel/<module>/<name>`, one file per channel, ADR-0021) | ADR-0021 |
| 7. Settings hub | `lib/app/settings_screen.dart`: "Stage" (`StageSettingsScreen` from `theater`: speaker cue, caption style, live preview) and "Voices" (`VoiceSettingsScreen` from `audio`: tempo, voice hint, voice list, narrator voice, Personal Voice card, "Listen"); l10n keys for both titles and hints (de + en); the old "Theater settings" title goes | Owner: "the stage settings stay in theater; the settings hub shows both" | owner |
| 8. `stories` until plan 2 | `stories`' test parameters typed `VoiceSource` import `audio` (`stories → audio`, allowed in the target); nothing else in `stories` changes | Plan 2 moves those screens to `theater` | owner |
| 9. ADRs | ADR-0019 "The family's sounds and voices live in `audio`" written **accepted**: the spike's draft as changed by the owner on 2026-12-19 (voices, playback, packs, clip cache and voice settings in `audio`; recordings by plan 8; dictation by plan 6; `audio → resources` only; knows no stories, scripts, theater or AI). ADR-0021 amendment (the engine's home is `audio`; `SpokenLine` without script types; one wiring point), ADR-0009 and ADR-0010 notes (owner now `audio`) | Each ADR is written by the plan that builds it | spike |

## Owner's answers (revision 2)
- Decision 5 (the unpacked packs and the clip cache keep their paths) confirmed by the owner on 2026-12-19 ("okay").
  Nothing else changed.

## Tasks
### T1 — Scaffold `audio` and move `playback`
- Paths: `lib/features/audio/{audio.dart,playback/…}`, `architecture-rules.json` (`audio: [resources]`, `theater:
  [story_script, audio]`, `stories: [… , audio]`, `parts.audio`, `partDiagrams.audio`), `docs/modules/audio.md` (new,
  with the level-2 diagram marked `%% arch:level-2 audio`, needed by the checker), level-1 diagram in
  `docs/architecture/architecture.md` (block `audio`, arrows as above), tests moved to `test/features/audio/playback/`.
- `git mv` so history follows; behaviour unchanged.
- Check: format, analyze, `flutter test`, `python3 scripts/check_boundaries.py` 0 (and `--self-test`).

### T2 — Move `voices` (Decisions 1, 4, 5)
- Paths: `lib/features/audio/voices/**`, `lib/features/theater/**` (runner maps to audio's `SpokenLine`; imports),
  `lib/main.dart`, `lib/app/settings_screen.dart`, `lib/features/stories/**` (imports only), `tool/story_player*`,
  `test/features/audio/voices/**` (moved tests), `test/features/theater/**`, `integration_test/**` imports.
- Update the stale comment in `flutter_tts_voice.dart` ("whether iOS applies pitch to a Personal Voice is unverified"):
  verified lightly on the owner's iPhone, 2026-12-19.
- New tests: `VoiceLimits` agree with `ScriptLimits` (theater test); `SpokenLine` mapping of narrator and roles in the
  runner (extend `timeline_runner_test.dart` or `role_voices_test.dart`); a provider test that the Voices screen and
  the default voice share the one `VoicePacks`.
- Check: as T1; `grep -rn "BundledVoicePacks(" lib` exactly one hit; `grep -rn "story_script" lib/features/audio` empty.
- Stop if: a voice file needs a `theater` type that can't be passed in as data (report it).

### T3 — Settings split (Decision 7)
- Paths: `lib/features/theater/presentation/stage_settings_screen.dart` (new, hosts `StageSettingsSection` and the
  preview), `lib/features/audio/voices/presentation/voice_settings_screen.dart` (without the stage section),
  `lib/app/settings_screen.dart`, `lib/core/l10n/app_en.arb`, `app_de.arb`, widget tests at phone and tablet sizes
  (portrait + landscape) for both screens and the hub, `integration_test/voice_settings_test.dart` and
  `speaker_cues_test.dart` (new entries).
- Check: widget tests; the integration files above on an Android phone emulator locally if available (CI runs all).

### T4 — Native channel (Decision 6)
- Paths: `ios/Runner/AudioPersonalVoiceChannel.swift` (renamed with `git mv`), `ios/Runner/AppDelegate.swift`,
  `ios/Runner.xcodeproj/project.pbxproj`, `lib/features/audio/voices/data/personal_voice_channel.dart`,
  `test/architecture/channel_home_guard_test.dart` and the channel tests.
- Check: `flutter build ios --simulator --debug` builds; guard test passes; the full integration suite on an iPhone
  and an iPad simulator (`python3 .github/scripts/pick_simulator.py phone|tablet`), results in the PR.

### T5 — Docs
- ADR-0019 (new, accepted), ADR-0021 amendment, ADR-0009/0010 notes, ADR index; `docs/modules/audio.md` (owns, public
  interface, invariants, the voice sections moved from `theater.md` with "Voices" and "Personal Voice"), `theater.md`
  (voices removed, depends on `audio`, the Stage settings screen), `docs/modules/index.md`; architecture §2 stack
  (`flutter_onnxruntime`, `audioplayers` in `audio`), §3 table unchanged, §4 subdomain table (speech synthesis:
  generic, `audio`), §5 level-1 and rows (`audio` new, `theater` row), §8 native code (channel name), §9, §11 "The own
  voices" (owner `audio`), §12 terms (spoken line, clip, voice pack, app voice, narrator voice, Personal Voice now
  `audio`); `CLAUDE.md` "Project specifics" (modules, allowed dependencies, parts of `audio`, commit scope `audio`);
  `TASKS.md` line ticked; `docs/log.md`.
- Check: OKF validator conformant (2 known warnings); boundary check 0 (both diagrams compared).

### T6 — Delivery
- Batch pipeline: branch `feat/audio-voices`, `/code-review` medium, PR (the iOS simulator results listed), CI green,
  merge, next plan's branch `feat/theater-performance` with the `Done` line.

## Verification
All gates of CLAUDE.md "Build & test"; boundary check with a planted bad import (`audio` importing `story_script`;
`playback` importing `voices`), then reverted; full Android integration suite in CI; full iOS suite locally on an
iPhone and an iPad simulator (native change). Owner acceptance (pending, listed in the PR): on the iPhone, the voices
and the Personal Voice still speak as before and a chosen voice was kept over the update; the new "Stage" and "Voices"
entries.

## Authority
Repository edits as listed, including `ios/` (rename only), `architecture-rules.json` and `CLAUDE.md` "Project
specifics"; local checks and simulator runs. No new package dependency. VCS writes as the batch pipeline describes.
AI budget: none. Blocking questions: none.

## Review
Revision 1 — self-review; structure settled with `isaqb-software-architect` (planning mode) for the whole batch;
submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-19, baseline c6e61ec, branch `feat/audio-voices` from `origin/main` e259f3c (only docs and test helpers
  landed since the baseline); worktree clean before the first edit.
- T1 done: `lib/features/audio/` with `audio.dart` and the part `playback` (`AudioPlayback`, `Clip`, `ClipFormat`,
  `PlaybackUnavailable` moved with `git mv`); `parts.audio` with `recordings` and `dictation` ahead, `partDiagrams.audio`,
  level-1 block `audio`. Decision: the theater needs a player for recorded lines without reaching `audio/data`, so the
  playback part exports a small `DevicePlayback` (play, stop, dispose over the private `AudioPlayerPlayback`) instead
  of widening the port with `dispose`. Checks: analyze clean, boundaries 0 and self-test, theater and architecture tests
  pass.
- T2–T4 done together (one code commit: the old Voices screen hosted the stage section, and the channel guard fails
  while a `kritzel/theater/…` channel sits in `audio`, so no step compiles and passes alone). T2: `voices` moved with
  `git mv` (domain, data, `neural/`, presentation, tests); `SpokenLine` without script types (`RoleLineSpeaker(role,
  VoiceShape)`, `VoiceLimits`); the runner maps with `voiceShapeOf`; `flutter_tts_voice.dart` comment updated.
  Decisions: `VoicePacks` gains `registerLicences()` so the licence page takes the one instance
  (`registerVoiceLicences(VoicePacks)`, called in `main.dart` from a `ProviderContainer`); `NeuralVoice.shared` gave way
  to `NeuralVoice.device(packs:, playback:)` behind `ownVoiceProvider`; `deviceVoiceProvider` is a provider of a
  factory (each show gets its own `RoutingVoice` over the one own voice, as before); `TheaterScreen` became a
  `ConsumerStatefulWidget` to read it, so its tests and the developer player (`tool/story_player_main.dart`) got a
  `ProviderScope`. `grep -rn "BundledVoicePacks(" lib` shows the constructor declaration plus exactly one call
  (`voice_providers.dart`); `grep -rn story_script lib/features/audio` empty. Shared test fakes moved to
  `test/features/audio/voices/voice_fakes.dart` (re-exported by `theater_fakes.dart`). T3: `StageSettingsScreen` in the
  theater ("Stage", key `stageSettingsList`), `VoiceSettingsScreen` without the stage section ("Voices"); the hub's
  entries `settingsStage` and `settingsVoices` replace `settingsTheater`; the screens' own "Stage" and "Voice and
  tempo" headings dropped (the app bar now names them). T4: `AudioPersonalVoiceChannel.swift`,
  `kritzel/audio/personal_voice`; decision: the channel guard accepts a part's `data/`
  (`lib/features/<module>/<part>/data/`), as the plan's home rule implies for parts. Open for plan 2 (C7): `theater`'s
  domain imports the `audio` barrel, whose export closure includes Flutter widgets; plan 2's purity rule settles it.
  Checks: format (0 changed), analyze clean, `flutter test` 2206 passed / 3 skipped, boundaries 0 (planted
  `audio → story_script` and `playback → voices` imports found, 5 violations incl. cycle and both diagrams, reverted),
  SPDX, licences.
- T5 done: ADR-0019 (accepted), ADR-0021 amendment, ADR-0009/0010 notes, ADR index; `audio.md` (voices sections moved),
  `theater.md`, modules index; architecture §2, §4, §5, §8, §9, §11, §12; `CLAUDE.md` "Project specifics"; `TASKS.md`
  ticked; `docs/log.md`. OKF validator conformant (2 known warnings), boundaries 0 with both diagrams.
- `/code-review` medium on the branch: 1 finding, confirmed and fixed: the Voices screen read `ownVoiceProvider` (and
  `voicePacksProvider`) lazily after an `await`, so leaving it while a preview waited for its save threw "Using ref
  when a widget is … unmounted" (the load path's read was swallowed by its `try`). Both are now read in `initState`
  (the own voice only when no preview is injected), and a preview no longer starts once the screen is gone; a widget
  test fails on the old code and passes now. Checks after the fix: audio, app, theater, architecture tests 528 passed;
  analyze, format clean.
- Push intent: `git push -u origin feat/audio-voices` and a PR to `main` (local iOS and Android integration runs still going; their results go into the PR body).
- Pushed 6f4e97c (upstream set); PR https://github.com/AlSherif/kritzel-theater/pull/116; runs CI 50502843565, Platform 50502843566, CLA 50502843625 (passed).
- Local iOS run on the iPhone 18 Pro simulator found a bug on `main`, not from this plan: in phone landscape beside
  the notch's insets the stage set editor's drawing chips (U27, merged after the last nightly) overflow (RenderFlex
  in `stage_set_editor_screen.dart`), which fails `stage_preview_test`, `stage_set_drafts_test` and
  `stage_sets_from_image_test` on that simulator (Android CI and the nightly's iPhone passed them). Decision: fixed
  here in its own commit (one `Flexible` so the title shrinks with its ellipsis) with a widget test at 874 × 402 with
  62 px side insets that fails before the fix; tonight's nightly would have failed on it otherwise. Stage set tests
  259 passed.
- Push intent: the chip fix (CI run 50502843566 had two Android shards fail on a Maven Central download, infrastructure).
- Pushed cedab45; runs CI 50506126853, Platform 50506126893, CLA 50506124870.
- Platform 50506126893: all Android shards passed but phone 2/3 (Maven Central download failure, infrastructure); rerun of the failed job started.
- Local iOS (iOS 27.2 simulators, `run_integration_tests.sh`, all 19 files): iPad Pro 13-inch (M5) 19/19 passed
  without a retry (all with both fixes); iPhone 18 Pro 16/19 passed in the suite run (the review fix from file 3 on), the 3 stage set files failed on the chip overflow above and passed when rerun with the
  fix (`flutter drive`, one file each). Own voice on both: Thorsten and Cori load and speak, names PER de 0.0 % / en
  0.7 %, `voice_settings_test` (the "Voices" entry and the Personal Voice channel) and `speaker_cues_test` (the
  "Stage" entry) passed. `flutter build ios --simulator --debug` built. CI on cedab45: CI and Platform green (Android
  phone 2/3 rerun once after a Maven Central download failure).
- Local Android (emulators Pixel 7 and Pixel Tablet, `run_integration_tests.sh`, head with both fixes): phone 19/19
  and tablet 19/19 passed without a retry.
- PR #116 body updated with the fixes and the local iOS/Android results (links at cedab45). Head cedab45 is green (CI 50506126853, Platform 50506126893 after one Android rerun); the notes commits after it stay local (no notes-only push). Next: merge once the orchestrator confirms, then `feat/theater-performance` with these notes and the Done line.
- Merge intent: PR #116 with a merge commit at head cedab45 (orchestrator's go).
- Merge blocked: `main` moved (PRs #117, #118) and `docs/log.md` conflicted. Merged `origin/main` into the branch (log entries kept from both sides; `tool/story_player_main.dart` merged cleanly with the ProviderScope); analyze, format, boundaries, OKF and tool/eval/theater/audio/app/architecture tests (545 passed) pass. Push intent: the merged branch, then CI, then merge.
- Pushed f7a38e3 (merge of main); CI 50520014998 and Platform 50520015006 green. Merge intent: PR #116 at f7a38e3.
- Merged as PR #116 (merge commit 586420c, head f7a38e3) on 2026-12-19; branch `feat/audio-voices` deleted; next plan's branch `feat/theater-performance` from `main`.
- Done: audio-voices delivered (module `audio` with `playback` and `voices`, ADR-0019), PR #116 merged as 586420c; pending only the owner's iPhone check (voices and Personal Voice as before, chosen voice kept, Stage and Voices entries). Not to be resumed.
