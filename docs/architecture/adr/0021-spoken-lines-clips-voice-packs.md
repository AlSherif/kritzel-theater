---
type: Decision
title: "ADR-0021: Spoken lines, clips and voice packs"
description: Accepted - the theater's VoiceSource speaks a SpokenLine (text, language, narrator or role with its effective voice) and may prepare a show's lines; the app's own Piper voices are bundled voice packs behind a VoicePacks port, rendered on the device by ONNX Runtime (flutter_onnxruntime) into WAV clips in a cache and played unchanged through ADR-0010's AudioPlayback; a RoutingVoice dispatches each line to the own voice or the system voice by the domain's choice rule; every synthesized voice gives each role its own pitch and speed, recordings never change; own platform channels follow a home rule.
tags: [adr, theater, voice, tts, piper, onnx, audio, native, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T12:00:00Z }
---

# ADR-0021: Spoken lines, clips and voice packs
Status: **accepted** 2026-12-19 with plan [own-neural-voice](../../plans/m4-story-foundations-1-own-neural-voice.md)
(drafted in the [resources and audio spike](../../evaluations/architecture-spike-resources-audio.md), owner
2026-12-18 "all as recommended"; runtime and iOS 16 minimum: owner, 2026-12-19). Amends
[ADR-0010](0010-lines-as-audio-clips.md), with a note on [ADR-0009](0009-on-device-voices-only.md).

## Context
The owner chose the app's own neural voices as the default (2026-12-17; [evaluation](../../evaluations/clean-german-voice.md)):
German Thorsten (rhasspy Piper, medium) with the apptor-g2p-de phonemizer, English Piper hi-fi TTS 92 (Cori Samuel)
with CMUdict and the northlight G2P, the same on every device and offline. Recorded lines (plan 4 of the batch) will
also play audio. `VoiceSource.speak` had grown a flag per rule (`narrator`), and roles should sound different with every
synthesized voice (owner, 2026-12-18), never with a recording. The voices must be offered without our own server.

## Decision
- **Port.** `theater/domain`: `VoiceSource.prepare(Iterable<SpokenLine>)` and `speak(SpokenLine)`, `stop()`.
  `SpokenLine(text, language, speaker)` with `LineSpeaker` sealed: `NarratorSpeaker`, `RoleLineSpeaker(RoleId, Voice)`.
  The `TimelineRunner` applies the role-voice rule (`roleVoices`, a pure rule in `theater/domain`: standard roles get
  distinct defaults from a fixed table in cast order, a script voice of its own wins, the narrator stays standard) once
  per show, calls `prepare` with all lines in order at the start and `speak` per line.
- **Clips.** `Clip(path, format, duration)`, `ClipFormat {wav, m4a}`, `AudioPlayback.play(Clip)`/`stop()` as ADR-0010
  decided; the adapter `AudioPlayerPlayback` (`audioplayers`, MIT) plays a clip unchanged, never in another pitch or
  rate. `TheaterClips` and `ClipRef` (recorded lines) come with plan 4.
- **Voice packs.** `VoicePacks` port (`packs()` present on this device, `files(pack)` as openable paths);
  `BundledVoicePacks` reads them from the build's assets (fetched at build time by `scripts/fetch_voices.py`, pinned by
  SHA-256 in `assets/voices/voices.lock.json`, not in git). On iOS the files are opened where they lie in the app
  bundle; on Android they are copied once per pack version into app storage, checked against the lock, older versions
  deleted. Store downloads come later as further adapters; no third-party host at run time.
- **Neural voice.** `NeuralVoice` (`theater/data`): text → normalizer → G2P → Piper ids → VITS model on ONNX Runtime
  (`flutter_onnxruntime`, MIT, ORT 1.28; one runtime for the voice and both G2P models) → float PCM → pitch by
  resampling after rendering at a compensated length scale → 16-bit WAV in the clip cache
  (`<app cache>/theater/voice-clips/`, 50 MB, least recently used first, named by a hash, never logged or exported).
  Lines render one after another in the order `prepare` got them; models stay loaded while the app runs. No word is
  ever dropped: unknown words go through the G2P model, then letter by letter.
- **Routing.** `RoutingVoice` (`theater/data`) sends each line to the own voice or to `FlutterTtsVoice` by
  `chooseLineVoice` (domain) over the app voices (`VoiceOption.app`, ranked above every system voice and chosen
  automatically) and, when the family picked a system voice or a Personal Voice, the device's voices. After an own-voice
  failure the rest of the show uses the system voice; the runner's timed captions stay the last fallback.
- **Native code home.** Prefer allowlisted plugins; own platform code is one file per channel next to the runner
  (`ios/Runner/<Module><Name>Channel.swift`, `android/app/src/main/kotlin/…/<Module><Name>Channel.kt`), channel
  `kritzel/<module>/<name>`, Dart side only in that module's `data/` (guard test
  `test/architecture/channel_home_guard_test.dart`); native code logs no content and opens no network connection.

## Consequences
- The app grows by the voice packs (about 150 MB of models) and the runtime (numbers in the plan's execution notes); on
  Android the one-time copy needs the same space again in app storage (owner, 2026-12-19: accepted).
- **iOS 16.0 minimum** (owner, 2026-12-19): `flutter_onnxruntime` is the only allowlisted binding with working,
  downloadable ONNX Runtime builds for iOS today (Microsoft's own iOS archives are offline); iPhone 6s/7/SE (1st
  generation) and iPad Air 2 / mini 4 can no longer install updates.
- Builds depend on a public download from Hugging Face (and CMUdict on GitHub) at pinned revisions; CI caches the files
  by the lock file, a cache miss during an outage fails the build visibly.
- F-Droid: the runtime ships prebuilt native libraries; a follow-up builds ONNX Runtime from source for that flavour or
  ships it without the own voice (`TASKS.md`).
- Every synthesized voice (own voice, system voices, Personal Voice) gets each role's pitch and speed; whether iOS
  applies pitch to a Personal Voice is checked on the owner's device. Recordings keep their own sound.

## Note: `TheaterClips` and `ClipRef` built (2026-12-19, plan script-format-change)
`MediaRef` is now `ClipRef` (`story_script`; stored key `say.recording` unchanged) and `TheaterClips.clip(ClipRef)` is
in `theater/domain`. The runner plays a line's clip through `AudioPlayback` when one resolves, raced against the stage
clock (its duration plus 1 s), else the voice; `TheaterScreen(clips:)` is optional and nothing provides clips until
"Record a line in place" ([ADR-0022](0022-story-script-format-v2.md), decision 11).

## Amendment (2026-12-19, plan audio-voices): the engine's home is `audio`
Built by plan [audio-voices](../../plans/m4-story-writing-1-audio-voices.md) as [ADR-0019](0019-sounds-and-voices-live-in-audio.md)
decides: everything above that says `theater/domain` or `theater/data` for the voices now lives in `audio` (parts
`voices` and `playback`); `TheaterClips` and the role voice rule stay in `theater`.
- `SpokenLine` carries no script types: `RoleLineSpeaker(String role, VoiceShape shape)`; `VoiceShape(pitch, speed)`
  and `VoiceLimits` (0.5–2.0, equal to `ScriptLimits.minVoice`/`maxVoice`, checked by a theater test) replace the
  script's `Voice` there; the runner maps a role's effective voice with `voiceShapeOf`.
- One wiring point: `voicePacksProvider` constructs the voice packs; `NeuralVoice` gets them from its caller
  (`ownVoiceProvider`, no static instance), and `registerVoiceLicences` takes them.
- The native channel is `kritzel/audio/personal_voice` (`ios/Runner/AudioPersonalVoiceChannel.swift`); the home rule's
  guard accepts a part's `data/` (`lib/features/<module>/<part>/data/`).
- iOS applies the role pitch to a Personal Voice, lightly (the owner's iPhone, 2026-12-19).

## Note (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
`ClipRef` now lives in `stories/script` (the former `story_script`), reached through `stories.dart`; `TheaterClips` is
in the theater's part `stage`. Nothing else changes.

## Note (2026-12-19, plan cut-out-fix, [ADR-0025](0025-cut-assist-on-device-model.md))
The voice packs' lock reading, Android copy and licence texts moved without a change in behaviour into the technical
helper `lib/core/pinned_assets.dart`, which `drawings`' cut-out model uses too; `scripts/fetch_voices.py` became
`scripts/fetch_assets.py` (both locks). The store-ready delivery before the beta covers the voices and the model.

## Amendment (2027-01-02, plan app-size, [ADR-0045](0045-models-come-with-the-app.md)): the voices stay in the app
"Store downloads come later" and the store-ready delivery no longer hold: the voices come with every build. Their two
voice models and the German phonemizer are stored at half precision, so the packs are about 90 MB instead of 159 MB (and
their Android copies the same), at pack version 2. `BundledVoicePacks` reads them through `PinnedPack` (`lib/core`).
