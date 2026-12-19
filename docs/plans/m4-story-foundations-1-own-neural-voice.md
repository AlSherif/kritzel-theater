---
type: Plan
title: "M4 · Story foundations · 1/5 · Own neural voice"
description: "The app's own offline voices become the default: German rhasspy Thorsten medium (rdh base) with apptor-g2p-de, English Piper hifi_tts_92 medium with CMUdict and northlight G2P, bundled in every build behind a VoicePacks port in theater. VoiceSource.speak takes a SpokenLine with the speaker (review B6), lines render to clips that play through ADR-0010's AudioPlayback, ADR-0021 is written as accepted, native code gets its home rule (review B10; the Personal Voice channel leaves AppDelegate.swift), every synthesized voice gives each role its own pitch and speed (owner, revision 2), the CC BY 4.0 credits go on a licences page, the voice settings keep system voices and Personal Voice, and the settings hub gets an app language setting. Theater only: no story store, no format change."
tags: [plan, theater, voice, tts, piper, onnx, audio, licence, settings, language, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T22:00:00Z }
contract_version: 3
plan_id: own-neural-voice
milestone: M4
batch: "Story foundations"
revision: 2
mode: detailed
baseline: dc6733f
---
# M4 · Story foundations · 1/5 · Own neural voice

Ticket: none. TASKS.md, M4: "Own neural voice in the app" (owner, 2026-12-17), with the architecture review's B6 and
B10 ([report](../evaluations/architecture-review-story-spike.md)) and the resources and audio spike's decisions 2, 7, 8
and 9 ([report](../evaluations/architecture-spike-resources-audio.md), owner 2026-12-18 "all as recommended"); the app
language setting added by the owner on 2026-12-18 ("okay, lets go"). Batch plan 1 of 5; it runs after the single plan
exploration-fixes is merged and starts from the `main` of that time (adapt paths that plan moved; record it). Mode
**detailed**: new native-backed dependencies, about 190 MB of bundled data, a changed theater port, native code.

## Outcome and scope
- **Outcome:** on Android and iOS, phone and tablet, a show speaks German and English lines with the app's own
  voices, the same on every device and offline: German `de_DE-thorsten-medium` (rhasspy, retrained 2026-11-09 from the
  clean "rdh" base) with the apptor-g2p-de phonemizer, English `en_US-hifi_tts_92` medium with CMUdict + northlight
  G2P ([evaluation](../evaluations/clean-german-voice.md), "Owner's answers"). They are the automatic default ("Ship
  them and make them the defaults"); the theater settings still offer every local system voice and, on iOS 17+, the
  Personal Voice (every part or narrator only). **Roles sound different with every synthesized voice** (owner,
  2026-12-18, revision 2): system voices, the own voice and the Personal Voice; recordings never change. If the own voice
  fails, the show goes on with the system voice, then with timed captions (today's fallback).
- **App language (owner, 2026-12-18):** the settings hub gets "Language": "Like the device" (default), "Deutsch",
  "English", persisted; `MaterialApp.locale` follows it, so the UI, the sample show, new AI texts (scan and stage set
  descriptions read the app locale today) and the voice settings' language order follow it at once.
- **Acceptance:** the sample show and "Listen" in the theater settings speak with the own voice on an Android
  emulator and an iOS simulator; kids' invented names are always spoken (never dropped); the stage doesn't stutter
  while lines render; the licences page lists the voice credits; boundary check 0; all gates green; app size measured.
- **Non-goals:** no story store, no script or storage format change, no recorded lines, no `TheaterClips` (plan 4),
  no `audio` or `resources` module, no voice downloads (store asset packs come later, "VoicePacks" keeps the seam), no
  per-role voice choice in the settings (M5 per-character voices), no F-Droid build (see Decision 11).

## Repository and architecture
- Theater today: `VoiceSource.speak(text, language:, pitch:, speed:, narrator:)` (`theater/domain/voice_source.dart`),
  called once per `SayStep` by `TimelineRunner._say` (`theater/domain/timeline_runner.dart`), which falls back to
  `lineLength` on the stage clock after a voice failure. Adapter `FlutterTtsVoice` (`theater/data/flutter_tts_voice.dart`)
  with `VoiceCatalog`, `VoicePreferences`, `chooseLineVoice` (`theater/domain/voice_choice.dart`); the settings screen
  `theater/presentation/voice_settings_screen.dart` (806 lines; split it if this plan grows it much further);
  `PersonalVoicePort` + `personal_voice_channel.dart` (channel `kritzel/personal_voice`, Swift inside
  `ios/Runner/AppDelegate.swift`). `TheaterScreen` builds `FlutterTtsVoice()` when no voice is passed
  (`theater_screen.dart:85`); `TryOnStageScreen` and `lib/app/app.dart` (sample show) open it.
- Network: only `ai_access/data` may use network APIs (`test/architecture/network_guard_test.dart`); the voices are
  bundled, so nothing changes there. iOS deployment target 15.0; Android `minSdk = flutter.minSdkVersion`.
- No licences page exists yet; `lib/app/settings_screen.dart` is the hub (behind the start screen's parent gate,
  `lib/app/app.dart:117`). No app language setting exists: `MaterialApp` follows the device locale.
- Reference outputs of the voice research (outside the repo, read-only): `../kritzel-voice-samples/results/`
  (`samples.json`, `en_samples.json`, `phon_bench.json`: the phonemes sent per line and name) and
  `../kritzel-voice-samples/samples/de-thorsten_rhasspy_rdh-apptor_g2p.wav`,
  `en-piper_hifi_tts_92-cmudict_northlight.wav` (what the owner approved).

```mermaid
flowchart LR
  runner["TimelineRunner (changed: SpokenLine, prepare)"] -- "speak(SpokenLine)" --> route["RoutingVoice (new, data)"]
  route -- "own voice chosen" --> neural["NeuralVoice (new, data): normalize, G2P, ONNX, WAV"]
  route -- "system / Personal Voice" --> tts["FlutterTtsVoice (changed)"]
  neural -- "files" --> packs["VoicePacks port (new) / BundledVoicePacks (new)"]
  neural -- "play(Clip)" --> playback["AudioPlayback port (new) / player adapter (new)"]
  neural -- "render in a worker isolate" --> onnx[["ONNX Runtime binding (new dependency)"]]
  playback --> device[["Device audio"]]
  settings["VoiceSettingsScreen (changed)"] --> packs
  hub["lib/app settings hub (changed): Language, Licences"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Port shape (ADR-0021, B6) | `theater/domain`: `SpokenLine(text, language, speaker)` with `LineSpeaker` sealed: `NarratorSpeaker`, `RoleLineSpeaker(RoleId, Voice)`; `VoiceSource.speak(SpokenLine)` and `prepare(Iterable<SpokenLine>)` (default no-op); `Clip(path, format, duration)`, `ClipFormat {wav, m4a}`; `AudioPlayback.play(Clip)` (completes at the clip's end or at once after `stop`), `stop()`; `VoicePacks` (`packs()` → `VoicePack(id, language, label, credits, version)`, `files(VoicePack)` → the model, its config and the G2P files, or null when missing). The runner calls `prepare` with all lines at the start of `play` and `speak(SpokenLine)` per line; the `narrator` flag goes | Spike decisions 5 and 8; no flag per rule | spike, owner |
| 2. Runtime | **One ONNX Runtime binding** runs the voice and both G2P models; our own small Piper pipeline in Dart (`theater/data/neural/`): text → normalized text → phonemes (G2P) → ids from the voice's `.onnx.json` `phoneme_id_map` → VITS model (`input`, `input_lengths`, `scales`) → float PCM → 16-bit WAV in the clip cache. Candidates: a maintained pub package on the allowlist that runs ONNX models on Android and iOS (e.g. `onnxruntime`, `flutter_onnxruntime`; both MIT as of the research; check now); `sherpa_onnx` (Apache-2.0) only if T1 shows it can take our phoneme ids and the G2P models can run without a second ONNX Runtime in the app | The G2P models need a general ONNX session anyway; two ONNX Runtimes in one app clash (duplicate native libraries) | evaluation "Integration notes", repo |
| 3. Audio player | One player package in `theater/data` behind `AudioPlayback` (candidates `just_audio`, `audioplayers`, both MIT; pick the one that plays local WAV and m4a files with a reliable completion event on both platforms; its transitive packages must pass `scripts/check_licenses.sh`). The same adapter will play recordings later (ADR-0010, plan 4) | ADR-0010 | ADR |
| 4. Voice files into the build | **Owner question 1**, default: fetched at build time, not committed: a lock file `assets/voices/voices.lock.json` (per file: URL at a pinned Hugging Face revision, SHA-256, size, licence), a script `scripts/fetch_voices.py` that downloads into `assets/voices/<pack>/` (gitignored except the lock file and a `README.md`), verifies the hash and fails on a mismatch; CI runs it before every build and integration-test job with `actions/cache` keyed by the lock file's hash; `CLAUDE.md` "Build & test" gets the line. A build without the files still works: the pack reads as missing and the system voice speaks | About 160 MB of binaries would stay in git history forever (Git LFS has bandwidth quotas that cost money); the download happens on the developer's or CI's machine, never in the app (the hard rule is about the app) | owner question |
| 5. Files per pack | German: `de_DE-thorsten-medium.onnx` + `.onnx.json` (the rhasspy file measured in the research, SHA-256 starting `fd270eb3`), apptor-g2p-de ONNX + its exception list; English: `en_US-hifi_tts_92-medium.onnx` + `.onnx.json`, CMUdict text, northlight G2P int8 encoder + decoder (the homograph model left out); each pack's licence texts and notices next to it. fp32 voices (int8 was 3.5× slower) | The owner's chosen samples; evaluation "Bundling vs download" | evaluation |
| 6. G2P and text | German: apptor-g2p-de (word level, with its exception list; port its preprocessing from the publisher's `g2p_de.py`) after a small German normalizer (digits 0–9999 and simple ordinals to words, `&`, `%`, common abbreviations); English: CMUdict lookup, northlight for unknown words, a US convention map as measured (evaluation, Phonemizers), digits to words. **No word is ever dropped:** an unknown symbol is spelled letter by letter; punctuation becomes Piper's pause tokens. Golden tests use the phoneme strings of `../kritzel-voice-samples/results/` (copied as small fixtures) | Owner: names must always be spoken | evaluation, owner |
| 7. Role voices (revision 2) | **A pure rule in `theater/domain`** (`role_voices.dart`: `roleVoices(List<CastMember>) → Map<RoleId, Voice>`; the theater owns how lines sound, `story_script` only holds the script's value): a role whose script `Voice` is the standard (1.0/1.0) gets a distinct default from a fixed table in cast order (e.g. pitch 1.0, 1.2, 0.85, 1.3, 0.78, 1.1 and slightly varied speeds within 0.9–1.1; at most six roles, the M4 cast cap), deterministic for the same cast; a non-standard script value always wins; the narrator keeps 1.0/1.0 (the family's narrator voice choice still applies). Size-based defaults (deeper for large figures, higher for small) wait for the placement scale of plan 4 and are left out. The **runner** applies the rule once per show and puts the effective `Voice` into `SpokenLine`, so every synthesized adapter gets the same values: `FlutterTtsVoice` (system voices) passes them to `setPitch`/`setSpeechRate` as today; the neural voice uses `length_scale` for speed and renders at a compensated length scale, then resamples the PCM by the pitch factor (duration kept); the Personal Voice as found in T1 (Decision 7a). Neural pitch clamped to 0.75–1.35 (tune by ear, record). **Clips never change:** a recording (plan 4's `TheaterClips`, later imported audio) plays at its own pitch and speed; `AudioPlayback` has no pitch or rate parameter | Owner's answer to question 4: "this should be used for all voices not only own voice. real uploaded or manually recorded audio excluded of course" | owner |
| 7a. Personal Voice pitch | T1 checks on the iPhone simulator (and the owner's device later) whether `AVSpeechUtterance.pitchMultiplier` and `rate` apply to a Personal Voice spoken through `flutter_tts`. If not: render the line to a buffer with `AVSpeechSynthesizer.write` in the theater's Personal Voice channel (Decision 10), resample like the neural voice and play it through `AudioPlayback`, if that works on iOS 17+. Otherwise the Personal Voice keeps one pitch for all roles: record the limitation in the execution notes, the PR and `docs/modules/theater.md` (no stop) | Owner, revision 2 | owner |
| 8. Choosing the voice | `chooseLineVoice` learns a voice option of source "app voice" (`VoiceOption` gets a source marker; quality above premium). Automatic = the app voice of the line's language when its pack is present, else today's rule. The family can pick a system voice per language as today; the Personal Voice (all or narrator only) works as today. A `RoutingVoice` in `theater/data` sends each line to `NeuralVoice` or `FlutterTtsVoice`; after an own-voice failure it uses the system voice for the rest of the show; the runner's caption fallback stays. The choice itself stays a pure rule in `theater/domain` (`chooseLineVoice` with the pack list as input); `RoutingVoice` only dispatches (architecture check) | Owner: own voices as defaults, system voices and Personal Voice kept | owner |
| 9. Rendering | `NeuralVoice` owns the ONNX sessions in one long-lived worker isolate (load once per pack, lazily on the first line of that language); `prepare` renders the show's lines in order in the background; `speak` awaits its line's clip and plays it. Clip cache `<app cache>/theater/voice-clips/`, key = hash(pack id + version, phonemes, length scale, pitch), at most 50 MB (oldest deleted first); never exported, never logged; "Delete all data" (if present) clears it | Phones are slower than the Mac (RTF 0.05 there); the stage must not stutter | spike decision 5 |
| 10. Native code home (B10, §8) | Prefer allowlisted plugins; own platform code only as one file per channel next to the runner (`ios/Runner/<Module><Name>Channel.swift`, `android/app/src/main/kotlin/…/<Module><Name>Channel.kt`), channel name `kritzel/<module>/<name>`, Dart side only in that module's `data/`; native code logs no content and opens no network connection. The Personal Voice channel moves to `ios/Runner/TheaterPersonalVoiceChannel.swift`, renamed `kritzel/theater/personal_voice` (both sides). A guard test in `test/architecture/` checks that every `kritzel/<module>/` channel string under `lib/` sits in `lib/features/<module>/data/` | Spike decision 9 | spike, owner |
| 11. F-Droid | Not built in this plan; the ONNX Runtime binding most likely ships prebuilt native libraries, which F-Droid doesn't accept. A follow-up line goes into `TASKS.md` (Offline batch or M5): build ONNX Runtime from source for the F-Droid flavour (like OpenCV, ADR-0008) or ship that flavour without the own voice | The hard rule (no Google services) holds; F-Droid packaging is later work | evaluation "F-Droid" |
| 12. Credits | A "Licences" entry in the settings hub opens Flutter's licence page; each pack registers its licence texts with `LicenseRegistry` (Thorsten-Voice / rhasspy: CC0 data, MIT repo; Hi-Fi TTS (NVIDIA) and Cori Samuel: CC BY 4.0; CMUdict: BSD; northlight: Apache-2.0 with NOTICE; apptor-g2p-de: Apache-2.0); the theater settings show one credit line under each app voice | CC BY 4.0 needs the attribution; an about screen is M5 | evaluation, owner |
| 13. App language | `lib/app` owns it (architecture §5: the shell owns "app settings (language)"): `AppLanguage {device, de, en}` in `shared_preferences` (`app.language`), a Riverpod provider read by `KritzelTheaterApp`, which sets `MaterialApp.locale` (null for "Like the device"). The row "Language" sits at the top of the settings hub with no gate of its own (the hub is behind the start screen's parent gate as today, CLAUDE.md: settings are gated; **owner question 5**) | Owner, 2026-12-18; the voices already work per language | owner |

## Tasks
### T1 — Runtime probe (decides Decisions 2 and 3)
- Behavior: on the branch, a throwaway integration test (not committed, or deleted before the PR) loads the German and
  English voice and both G2P models with each candidate ONNX binding, renders the evaluation's five lines per language
  and plays one through each candidate player, on an Android emulator and an iPhone simulator; measure RTF, first-line
  latency, memory, the size the runtime adds (APK arm64, iOS app), the minimum iOS and Android versions each needs, and
  run `scripts/check_licenses.sh` with it added. Record the choice and the numbers in the execution notes.
- Also (revision 2): whether a Personal Voice honours `pitchMultiplier` and `rate` through `flutter_tts`, and if not,
  whether `AVSpeechSynthesizer.write` delivers its buffer (Decision 7a); record the path taken.
- Stop if: no candidate within the allowlist runs on both platforms; or the best one needs an iOS target above 15.0 or
  a `minSdk` above Flutter's default (owner decision, with the numbers); or RTF on the emulator is above 1 (report).

### T2 — Voice files in the build
- Behavior: Decisions 4 and 5: lock file, fetch script (with a `--check` mode used in CI), `.gitignore`, pubspec asset
  folders, CI steps (`ci.yml` and `platform.yml`, actions pinned by SHA, cache keyed by the lock file), `CLAUDE.md`
  "Build & test" line.
- Check: the script fetches and verifies locally; a second run is a no-op; a corrupted file fails the check.
- Stop if: a file's licence differs from the evaluation's record.

### T3 — Ports, runner and role voices (Decisions 1, 7)
- Paths: `theater/domain/voice_source.dart` (+ `spoken_line.dart`, `audio_playback.dart`, `voice_packs.dart` as the
  executor splits them), `timeline_runner.dart`, `voice_choice.dart`, `flutter_tts_voice.dart` (maps `SpokenLine`;
  narrator rule from the speaker), `voice_settings_screen.dart` preview, `TryOnStageScreen`, the theater barrel (export
  the new public types other modules or tests need), all fakes in `test/` and `integration_test/support/`.
- Role voices: `theater/domain/role_voices.dart` with unit tests: distinct defaults for up to six standard roles,
  the same result for the same cast, a non-standard script value wins, the narrator unchanged; runner tests: the
  `SpokenLine`s carry the effective voices; `FlutterTtsVoice` test: the role's pitch and speed reach the engine.
- Check: `flutter test test/features/theater` green with the runner tests extended (prepare called once with the
  show's lines; narrator and role speakers; failure fallback unchanged).

### T4 — G2P and text normalization (Decision 6)
- Paths: `theater/data/neural/` (normalizers, CMUdict reader, the G2P model wrappers, phoneme → id mapping, WAV writer,
  resampler); unit tests with small fixtures (a CMUdict excerpt, the reference phoneme strings) for everything that
  needs no model; on-device tests (T8) for the model parts.
- Check: unit tests green; on the emulator the reference lines and the 30 names produce the reference phonemes
  (tolerance: the measured mismatch, record it).

### T5 — NeuralVoice, AudioPlayback, RoutingVoice (Decisions 3, 7, 8, 9)
- Paths: `theater/data/neural_voice.dart` (+ worker isolate), `theater/data/audio_player_playback.dart`,
  `theater/data/routing_voice.dart`, `theater/data/clip_cache.dart`, `TheaterScreen`'s default voice.
- Role voices in the neural voice: pitch by resampling with the compensated length scale (unit test: duration kept
  within one frame, pitch factor applied); the Personal Voice path of Decision 7a; a test that a `Clip` handed to
  `AudioPlayback` is played as is (no resampling, no rate change).
- Check: unit tests with fake sessions and a fake playback (ordering, cache hits, fallback to the system voice, stop
  mid-line); the sample show on the emulator speaks with the own voice.

### T6 — Packs, settings, credits, app language (Decisions 8, 12, 13)
- Paths: `theater/data/bundled_voice_packs.dart`, `voice_settings_screen.dart` (app voice entries first per language,
  "Automatic" naming the app voice, credit line, system voices and Personal Voice unchanged), `lib/app/settings_screen.dart`
  (Language row, Licences entry), `lib/app/app.dart` (locale), a small `lib/app/app_language.dart`, ARB strings de/en.
- Check: widget tests at phone and tablet sizes, portrait and landscape, de and en: the voice list with and without
  packs; the language row switches the UI language at once and survives a restart (fake preferences); the licences
  page opens and contains the voice credits.

### T7 — Native code home rule (Decision 10)
- Paths: `ios/Runner/AppDelegate.swift`, new `ios/Runner/TheaterPersonalVoiceChannel.swift` (added to the Xcode
  project), `theater/data/personal_voice_channel.dart`, `test/architecture/channel_home_guard_test.dart`.
- Check: the Personal Voice tests green; the guard test fails on a planted wrong-folder channel string (then removed).

### T8 — Integration tests
- `integration_test/voice_test.dart` and `voice_settings_test.dart` extended: the sample show plays with the app voice
  (a probe on the routing voice reports which source spoke, no audio assertion), the settings list the app voices, the
  language setting switches the app (or `app_test.dart`), the reference names render without a dropped word.
- Check: on Android phone and tablet in CI; locally the **full** suite on an iPhone and an iPad simulator (native
  change: new plugins and Swift), results in the PR.

### T9 — Docs
- ADR-0021 "Spoken lines, clips and voice packs" as **accepted** (from the spike report's draft, with Decisions 1–9;
  note that `TheaterClips` and `ClipRef` come with plan 4); ADR-0010 amendment (built: `AudioPlayback`; the neural
  voice is a `VoiceSource`); ADR-0009 note (the own voice runs on the device; bundled data, no network); ADR index (ADR-0019 stays
  reserved for the `audio` module from the spike, written by "Record a line in place"; the index says so).
- `docs/architecture/architecture.md`: §5 `theater` row (ports, data: voice packs, clip cache; also the narrator voice
  per language, review B11) and the shell row (language setting, licences page); level-1 diagram label
  `theater -- "text-to-speech, audio out, voice packs" --> device`; §8 native code rule and the "Language" bullet (the app
  language setting); §11 app size, the F-Droid risk and the build's dependence on the Hugging Face download (the CI
  cache bridges an outage; a cache miss during one fails the build visibly); §12 terms (spoken line, clip, voice pack, app voice). `docs/modules/theater.md`
  ("Voices": own voices, routing, rendering, cache, packs, credits). `FIRST_DRAFT.md` voice section: built (one line).
  `TASKS.md`: the "Own neural voice" line ticked with the outcome; the F-Droid follow-up line (Decision 11); a line
  "Voice downloads from the stores" if not already there (spike decision 7). `docs/log.md`.
- Check: OKF validator conformant; boundary check 0 (the diagram comparison passes).

### T10 — Delivery
- The batch pipeline (CLAUDE.md): branch `feat/own-neural-voice`, `/code-review` medium, PR (with the app size before
  and after, the RTF numbers, the iOS results), CI green, merge; then the next plan's branch
  `feat/stories-parts` with this plan's `Done` line.

## Verification
All gates of CLAUDE.md "Build & test" (format, analyze, `flutter test`, boundary, SPDX, licences, `build_runner`
clean), the voice fetch check in CI, Android integration tests in CI, the full local iOS suite on both simulators.
Runtime evidence, not mocks, for: the own voice speaking on a device or simulator, no dropped word on the 30 names, the
stage frame rate during rendering (Flutter's performance overlay or `FrameTiming` on the Android emulator; record).
Owner acceptance (pending, listed in the PR): listening on their phone and tablet with the own voice, a system voice
and the Personal Voice (roles tellable apart in each; German and English, a high and a
deep role), the app size, the licences page.

## Authority
Repository edits as listed, including `ios/Runner/`, `android/`, `.github/workflows/`, `pubspec.yaml`/`pubspec.lock`
and `CLAUDE.md` "Build & test". **Extensions to agree at approval:** adding the ONNX Runtime binding and the audio
player package chosen in T1 (allowlisted licences only, checked by `scripts/check_licenses.sh`); public downloads of the
voice and G2P files from their Hugging Face repositories at pinned revisions (no account, no payment), locally and in
CI. Local simulators, emulators and a connected device. VCS writes as the batch pipeline describes. Blocking
questions: none (the owner approved the recommendations on 2026-12-18; T1's stop conditions cover the dependency
risk).

## Review
Revision 2 (owner, 2026-12-18, answer to question 4) — role voices for every synthesized voice (Decisions 7, 7a; T1,
T3, T5); recordings unchanged. Revision 1 — self-review; architecture check with `isaqb-software-architect` (planning mode) on the batch, findings
folded in; submitted for approval with the batch.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 with the recommendations; plan 1 at revision 2 for role voices on every synthesized voice.
- 2026-12-19, start: worktree `kritzel-theater-next`, branch `feat/own-neural-voice` from origin/main ddcd7f7 (docs-only
  merges since the baseline dc6733f); clean working tree before the first edit. App size before (release, this
  machine): APK arm64-v8a 34.3 MB, armeabi-v7a 29.4 MB, x86_64 40.2 MB; iOS `Runner.app` 32.6 MB.
- T2 (partly, 8091d4e): `assets/voices/voices.lock.json` (16 files, pinned rhasspy/piper-voices f91ed70, apptor-tiny-tts
  0b69622, northlight 2df88f5; CMUdict from github.com/cmusphinx/cmudict 7479086, because it has no Hugging Face home:
  same kind of public pinned download), `scripts/fetch_voices.py` (fetch + verify; `--check` without network),
  `.gitignore`, per-pack `credits.txt`. Checked: fetch 8 s, second run no-op, a changed file fails `--check` and is
  repaired by a fetch; licences match the evaluation (Thorsten SHA-256 fd270eb3… as recorded). Still open in T2: CI
  steps (`ci.yml`, `platform.yml` with cache), `CLAUDE.md` line; pubspec asset folders are in the working tree.
- T1 probe (throwaway `integration_test/own_voice_probe_test.dart`, uncommitted): **stop condition hit on iOS.**
  - `onnxruntime_plus` 1.5.0 (MIT, FFI; Android ORT 1.22.0 16 KB-aligned, arm64 + armv7 only): on the arm64 Android
    emulator (Pixel 7, API 34) the whole pipeline runs: load 0.7 s per pack (assets read 0.4 s), German RTF 0.062
    (first line 0.34 s for 5.2 s audio), English RTF 0.052 (first line 0.20 s); phoneme mismatch against the
    evaluation's reference: German lines 0.0 %, names 0.0 %; English lines 0.0 %, names 0.7 % (Glitzerfee final iː,
    Trötofant flap); `audioplayers` 6.8.1 played a WAV and sent its completion event (2.0 s clip → 2.2 s). Needed a
    local compileSdk override for the plugin (it compiles against android-33; AGP's AAR check fails); no x86_64
    library, so the CI emulators (x86_64) would need Microsoft's `onnxruntime-android` AAR from Maven Central as well.
  - **iOS does not build with it:** its pinned ORT 1.15.1 binary
    (`onnxruntimepackages.z14.web.core.windows.net/pod-archive-onnxruntime-c-1.15.1.zip`) returns 404 (SPM and
    CocoaPods); all official ORT iOS pods 1.18–1.30 point to `download.onnxruntime.ai`, which serves a wrong TLS
    certificate (`*.azureedge.net`) and 404 today; official pods from 1.21 on need iOS 15.1. `onnxruntime` (gtbluesky)
    has the same dead 1.15.1 pod. `flutter_onnxruntime` 1.10.0 (MIT, ORT 1.28.0, iOS via a GitHub-hosted SPM fork,
    Android via Maven incl. x86_64) needs **iOS 16.0** (plan T1: owner decision). `sherpa_onnx` can't run the G2P models.
  - Personal Voice (7a): the simulator has none; Apple's forum reports that `AVSpeechSynthesizer.write` (buffer
    callback) is not supported for Personal Voices ("Cannot use AVSpeechSynthesizerBufferCallback with Personal
    Voices"), so the write path is out; flutter_tts passes pitch and rate to every voice already; whether iOS honours
    pitch for a Personal Voice is left to the owner's device check (record as limitation if not).
  - Working tree (uncommitted, kept for the resume): pubspec deps `onnxruntime_plus`, `audioplayers` + asset folders;
    domain ports (`spoken_line`, `role_voices`, `audio_playback`, `voice_packs`); `data/neural/` (normalizers,
    German/English G2P, Piper ids, PCM/WAV, `onnx_voice.dart` on onnxruntime_plus); `bundled_voice_packs`,
    `clip_cache`; fixture `test/fixtures/voices/reference_phonemes.json`; probe files. Stopped here for the owner.
- 2026-12-19, owner decision (relayed by the coordinator, verbatim "Option 1 of course"): raise the iOS minimum to 16.0
  and use `flutter_onnxruntime` (MIT) on both platforms; `onnxruntime_plus` and its Android workarounds are dropped.
  Devices dropped: iPhone 6s/7/SE (1st gen), iPad Air 2 / mini 4. Accepted cost: on Android the bundled models are
  copied once into app storage (~150 MB; copy once per pack version, verify size and hash, delete old versions).
  Personal Voice pitch: unverified, listed as a pending owner device check. Resuming at T1's choice.
- T1 done (2026-12-19, `flutter_onnxruntime` 1.10.0, MIT, ORT 1.28.0; `audioplayers` 6.8.1, MIT; licence check
  passes, 147 packages): iPhone 18 Pro simulator: packs used in place in the app bundle (open 1–63 ms), load 0.6 s
  (de) / 0.8 s (en), German RTF 0.059 (first line 0.34 s for 5.2 s), English RTF 0.049 (first line 0.18 s), player
  completion 2.1–2.8 s for a 2.0 s clip; Android emulator (Pixel 7, API 34, arm64): first open copies the pack
  (1.2–1.4 s, then 0 ms), load 0.5–0.7 s, German RTF 0.063–0.067, English RTF 0.054–0.060; phoneme mismatch on both:
  lines 0.0 %, names de 0.0 %, en 0.7 % (as with the first binding). Minimum versions: iOS 16.0 (raised, owner),
  Android minSdk 21 for the plugin (the app keeps Flutter's default 24). Personal Voice pitch: unverified (owner's
  device). iOS needs the plugin's Swift package (ORT xcframework from its GitHub fork, pinned in `Package.resolved`).
  Local note: SwiftPM's artifact download hung on a keychain prompt while the owner's Xcode held the shared cache;
  resolved once into a private package cache (`xcodebuild -resolvePackageDependencies -packageCachePath …`).
- T2 done: the pubspec lists the pack folders and the lock file; `platform.yml` restores, fetches, checks and saves the
  voice files in all four platform jobs (cache keyed by the lock file, actions pinned by SHA; the cache pruning treats
  `voices-<os>` as one family); `CLAUDE.md` "Build & test" line. Decision: `ci.yml` fetches nothing (no build or device
  job there; unit and widget tests use fake packs), so the `checks` job doesn't download 150 MB.
- T3–T5 done (one commit: the port change, the neural voice and the routing only compile together): `SpokenLine` with
  `LineSpeaker`, `VoiceSource.prepare/speak/stop`, `roleVoices` (table as planned), `AudioPlayback`/`Clip`,
  `VoicePacks`; `data/neural/` (normalizers, apptor and CMUdict/northlight G2P, Piper ids, PCM/WAV, `OnnxVoice`),
  `NeuralVoice` (renders in `prepare` order, clip cache 50 MB LRU), `AudioPlayerPlayback`, `RoutingVoice` (the
  theater's default voice), app voices in `chooseLineVoice` and the voice list with credit lines. Decisions: no own
  worker isolate (Decision 9 adjusted): `flutter_onnxruntime` runs inference on a native background queue, so the UI
  isolate only awaits; the CMUdict parse, the hash check and the WAV encoding run in `Isolate.run`; measured stage
  frames during a show with the own voice on the emulator: median 4.0 ms, 0.6 % over 16.7 ms. Speed scales the length
  scale, pitch is clamped 0.75–1.35 and applied by resampling after a compensated render. `registerVoiceLicences` lives
  in `presentation/voice_licences.dart` (the boundary check forbids exporting `data/`). The stage section of the
  settings screen moved to `stage_settings_section.dart` (file size). `flutter test`: 1948 passed, 3 skipped.
- T6 done: `lib/app/app_language.dart` (`AppLanguage {device, de, en}`, `app.language`, read in `main` before the first
  frame and given to the `ProviderScope`), `MaterialApp.locale` from it, the settings hub's "Language" segmented choice
  on top and "Licences" (Flutter's licence page with the packs' credits and licence texts) at the end; ARB strings de/en
  (in the previous commit). Widget tests at four sizes: switches at once, survives a restart, the licences page opens;
  the voice list with and without packs (theater tests). `KritzelTheaterApp` now needs a `ProviderScope` in tests.
- T7 done: the Personal Voice channel moved to `ios/Runner/TheaterPersonalVoiceChannel.swift` (in the Xcode project),
  renamed `kritzel/theater/personal_voice` on both sides; `AppDelegate` only registers it. Guard test
  `test/architecture/channel_home_guard_test.dart` (every `kritzel/<module>/` channel under `lib/` in that module's
  `data/`; a planted temp tree with three wrong channels fails it).
- T9 done: ADR-0021 (accepted, with the runtime change and the iOS 16 minimum), ADR-0010 amendment, ADR-0009 note, ADR
  index (ADR-0019/0020 reserved); architecture §2 (minimum versions), §5 (theater and shell rows, level-1 label), §8
  (Language, native code home), §9, §11 (own voices: size, Android copy, download dependence, F-Droid), §12 (four
  terms); `docs/modules/theater.md` "Voices"; FIRST_DRAFT.md (built; iOS 16 decision with the dropped devices);
  TASKS.md (ticked; F-Droid and store download lines); `docs/log.md`. OKF validator conformant (2 old warnings),
  boundary check 0.
- Code review (`/code-review` medium, main...feat/own-neural-voice): 9 findings, all confirmed and fixed: (1) a chosen
  system voice lost to the app voice while the device list read empty (now the system voice speaks that line);
  (2) a system or Personal Voice that came after the first read was not found (read once more per missing voice, like
  `FlutterTtsVoice`); (3) the clip memo ignored the tempo (keyed by line and tempo now); (4) a stop while a clip was
  starting let it play on; (5) a stop while a line was being routed still spoke it and (6) a cancelled `prepare` still
  queued the show (a stop counter in `RoutingVoice`); (7) abbreviations replaced inside words ("Jessica.", "Uhr." →
  "UHerr"; now only at a word start); (8) no limit on the first clip's wait (15 s, then `VoiceUnavailable` and the
  system voice); (9) a late completion event of the previous clip could end the next one (events before the clip's
  length minus 0.3 s are ignored). New unit tests for 1–3, 5–8; 4 and 9 sit in the plugin adapter (on-device tests).
- T8 local runs (2026-12-19, head 8187d15 code): full integration suite (18 files, `run_integration_tests.sh`) passed
  without a retry on the Android phone emulator (Pixel 7, API 34, arm64), the Android tablet emulator (Pixel Tablet,
  API 34) and the iPhone 18 Pro simulator (iOS 27.2); the iPad Pro 13-inch (M5) simulator run follows. On every device
  the sample show spoke all 11 lines with the app voice, names PER de 0.0 % / en 0.7 %, lines 0.0 %, RTF 0.053–0.082.
  Stage frames during the show with the own voice: Android phone median 3.2 ms, 0.6 % over 16.7 ms; tablet 3.3 ms,
  0.5 %; the iPhone simulator's 19.9 ms median is the simulator's software renderer while the emulator ran beside it
  (not representative). Gates: format, analyze, boundaries, SPDX, licences, `build_runner` (no diff), `flutter test`
  (before the review fixes: 1948 passed, 3 skipped; theater/app/architecture after them: 449 passed), OKF validator.
- App size (release, this machine): APK arm64-v8a 34.3 → 206.3 MB (+172.0), armeabi-v7a 29.4 → 193.2 MB (+163.8),
  x86_64 40.2 → 218.1 MB (+177.9); of that about 152 MB voice files and ONNX Runtime (`libonnxruntime.so` 28.6 MB
  uncompressed on arm64). iOS follows.
- iPad Pro 13-inch (M5) simulator (iOS 27.2): full suite (18 files) passed without a retry; sample show 11 lines by the
  app voice, RTF 0.049–0.058; its frame times (median 19.5 ms) again reflect the simulator's renderer: the frame rate
  on a real iPhone/iPad is an owner device check. iOS app size (release, `Runner.app`, no codesign): 32.6 → 226.7 MB
  (+194.1): voice files in `App.framework` (~152 MB) and ONNX Runtime linked statically into the `Runner` binary
  (0.9 → 35.8 MB). Before the store, App Store thinning and compression make the download smaller.
- Final gates on the head: `flutter test` 1955 passed, 3 skipped; analyze, boundaries, SPDX clean. Intent: push
  `feat/own-neural-voice` and open the PR (T10).
- Pushed `feat/own-neural-voice` at 39977f4; PR #107 https://github.com/AlSherif/kritzel-theater/pull/107; runs: CI
  50432136332, Platform 50432136344, CLA 50432136338 (completed). This note stays local (no notes-only push); waiting
  for CI, then merge and the hand-over to `feat/stories-parts`.
- Merged PR #107 (CI green at 39977f4: checks, platform, all six Android shards, android-build, cla) with merge commit
  af87e8c; next plan's branch `feat/stories-parts` created from main with these notes.
- Done: own voices bundled and speaking by default on Android and iOS, role voices for every synthesized voice,
  language setting and licences, iOS minimum 16.0; PR #107 merged as af87e8c; owner device checks pending (PR #107).
  Not to be resumed.
