---
type: Plan
title: "M4 · Story writing · 6/11 · Speaking a prompt: on-device dictation and the parent's speech setting"
description: "Review C1 as the owner decided it on 2026-12-19: the audio part dictation turns speech into text on the device (iOS SFSpeechRecognizer with requiresOnDeviceRecognition, Android's guaranteed on-device recognizer on Android 12+) through two small native channels; a parent setting, off by default, allows the device's own speech recognition, which may send the voice to Apple or Google; tapping the microphone where no on-device recognizer exists explains and offers to switch it on behind the parent gate. ADR-0024 (the twin of ADR-0009) and the hard-rule exception. A reusable microphone button for the prompt screen (plan 7). Native change: full iOS suite locally."
tags: [plan, audio, dictation, speech-to-text, privacy, native, adr, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: speech-recognition
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 6/11 · Speaking a prompt: on-device dictation and the parent's speech setting

Ticket: none. TASKS.md, M4: "Speech recognition setting" (owner, 2026-12-19, FIRST_DRAFT.md "Review of \"Story
foundations\", the module structure and speech recognition") and the mic half of "Prompt screen: text + mic"; review C1
([review](../evaluations/architecture-review-story-foundations.md)). Batch plan 6 of 11, after plan 5. Mode
**detailed**: kids' privacy (a hard-rule exception, decided by the owner), native code, permissions.

## Outcome and scope
- **Outcome:** `lib/features/audio/dictation/` with a `Dictation` port (`availability(language)` →
  `onDevice | deviceService | none`; `listen(language)` → a stream of partial and final text; `stop()`), the setting
  "Allow the device's speech recognition" (`audio.dictation.allowDeviceService`, default false) in the Voices settings
  screen, `ensureDictation(context, language)` (decides on-device, or explains and offers the setting behind the parent
  gate), and `DictationButton` (exported; a big microphone with listening state and live text) that plan 7 puts into the
  prompt screen. Native channels `kritzel/audio/dictation` on iOS and Android. ADR-0024.
- **Acceptance:** with the setting off, no recognizer that may use the network is ever started (unit tests over the
  decision rule; a native check that the iOS request sets `requiresOnDeviceRecognition` and the Android path uses
  `createOnDeviceSpeechRecognizer` only); with no on-device recognizer, the mic explains and the switch asks the parent
  gate; switching the setting off again takes effect at the next tap; typing always works; German and English.
- **Non-goals:** no own speech engine (a low-priority later line, owner 2026-12-19); no transcripts of recordings
  (later, `audio` recordings); no prompt screen (plan 7; a small harness screen is not shipped).

## Repository and architecture
- `audio` after plan 1: parts `voices`, `playback`; `parts.audio` lists `dictation: []` ahead. Native code home rule
  (§8, ADR-0021): one file per channel `ios/Runner/<Module><Name>Channel.swift`,
  `android/app/src/main/kotlin/…/<Module><Name>Channel.kt`, Dart side only in the module's `data/`, guard
  `test/architecture/channel_home_guard_test.dart`; precedent `AudioPersonalVoiceChannel.swift` (plan 1).
- Permissions today: none for the microphone (`ios/Runner/Info.plist`, `android/app/src/main/AndroidManifest.xml`).
- `domainForbidden` already lists `speech_to_text`. The network guard reads Dart only; an OS recognizer sends outside
  the app (the case ADR-0009 closed for voices).
- `lib/core/widgets/parent_gate.dart` (`confirmByParent`); `ensureAiConsent` in `ai_access` is the pattern for
  "explain, gate, switch on".

```mermaid
stateDiagram-v2
  [*] --> Tap
  Tap --> OnDevice: on-device recognizer for the language
  Tap --> Allowed: none on device, setting on, device service exists
  Tap --> Explain: none on device, setting off, device service exists
  Tap --> NoMic: no recognizer at all
  Explain --> Gate: parent wants it
  Gate --> Allowed: gate passed, setting saved on
  Gate --> [*]: cancelled
  Explain --> [*]: no thanks (type instead)
  OnDevice --> Listening
  Allowed --> Listening: device service (may use the network)
  Listening --> [*]: text into the prompt
  NoMic --> [*]: explains, type instead
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The rule | Speech is recognized on the device. The device's recognition service, which may send the voice to Apple or Google, is used only when a parent switched the setting on; even then an on-device recognizer is preferred when one exists for the language. Recognized text stays text in the app (it becomes the prompt and goes out only through `ai_access` like typed text) | Owner, 2026-12-19, verbatim in FIRST_DRAFT.md | owner |
| 2. Engine | Own small channels instead of a plugin: iOS `SFSpeechRecognizer(locale:)` + `SFSpeechAudioBufferRecognitionRequest` with `requiresOnDeviceRecognition = true` unless allowed, `supportsOnDeviceRecognition` for availability; Android `SpeechRecognizer.isOnDeviceRecognitionAvailable` and `createOnDeviceSpeechRecognizer` (API 31+), `createSpeechRecognizer` only when allowed. Rejected: the `speech_to_text` plugin (BSD-3), unless T1's source check shows it can force Android's on-device recognizer (it passes "prefer offline", which is no guarantee); if it can, the plan may use it and record that | The guarantee is the point; two files under the home rule, no new dependency | review C1 |
| 3. No recognizer | When neither an on-device recognizer nor (with the setting on) a device service exists for the language, the mic button stays visible and explains in one sentence that this device can't listen and typing works (no dead control); F-Droid devices often land here | A button that never appears confuses a parent who read about it | ux |
| 4. Setting | `audio.dictation.allowDeviceService` in `shared_preferences` (a key of `audio`); shown in the Voices settings screen (behind the settings hub's gate) as a switch with the sentence "May send the voice to Apple or Google"; switching it on from the mic passes `confirmByParent` first; switching it off needs no gate | Owner: "opt-in -> yes is behind the parental check" | owner |
| 5. Permissions | iOS `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` (German and English via `InfoPlist.strings`), asked at the first tap; Android `RECORD_AUDIO` (runtime) and the `RecognitionService` query; the texts name dictation and (from plan 8) recording | Platform rules | platform |
| 6. Languages | The app's language decides (`de-DE`, `en-US`); later the story language | One language per prompt | owner |
| 7. ADR-0024 | "Speech is recognized on the device; the platform service only by a parent's choice" (accepted): the rule, the engine, the setting, the exception to the kids' privacy rule (owner, 2026-12-19, "2. yes"), what the network guard can't see; ADR-0009 note; architecture §1 quality goal 1 and §8 privacy | Hard-rule change recorded as an ADR (like ADR-0009) | owner |

## Owner's answers (revision 2)
- No change beyond the batch's numbering.

## Tasks
### T1 — Check the platforms
- Read the APIs' availability on the CI emulator and the local simulators (on-device German and English on iOS 17+
  simulators; Android API 34 emulator usually without an on-device recognizer); check `speech_to_text`'s Android source
  only for Decision 2's exception. Record the findings in the execution notes.

### T2 — Domain and setting
- Paths: `lib/features/audio/dictation/{dictation.dart,domain/…,data/dictation_preferences.dart}`, unit tests.
- The decision rule as a pure function (`dictationRoute(availability, allowed)` → on-device / device service /
  explain / none), tested for every combination.

### T3 — Native channels
- Paths: `ios/Runner/AudioDictationChannel.swift`, `ios/Runner/AppDelegate.swift`, `project.pbxproj`,
  `android/app/src/main/kotlin/…/AudioDictationChannel.kt`, `MainActivity.kt` (registration), `Info.plist` +
  `InfoPlist.strings` (de, en), `AndroidManifest.xml`, `lib/features/audio/dictation/data/dictation_channel.dart`, guard
  test expectations. Native code logs no content and opens no connection itself.
- Check: `flutter build ios --simulator --debug`, `flutter build apk --debug`; guard test.

### T4 — UI
- Paths: `lib/features/audio/dictation/presentation/{dictation_button.dart,ensure_dictation.dart}`, the Voices settings
  section, l10n (de, en), widget tests at phone and tablet sizes (portrait and landscape) with a fake `Dictation`
  (every route of the state diagram), `integration_test/dictation_test.dart` (fake dictation through a provider
  override: the explain → gate → setting flow, and the setting in the Voices screen).
- Check: widget tests; the integration file on an Android emulator.

### T5 — Docs
- ADR-0024 (new), ADR-0009 note, ADR index; `audio.md` ("Dictation (part)", level 2: `dictation` solid), architecture
  §1 (quality goal 1 scenario), §2 stack, §3 context ("speech-to-text (on device; the device service only by a
  parent's choice)"), §5 `audio` row, §8 privacy and native code; `CLAUDE.md` "Project specifics" (stack line:
  on-device speech-to-text built); `TASKS.md`; `docs/log.md`.

### T6 — Delivery
- Batch pipeline: branch `feat/speech-recognition`, `/code-review` medium, the full integration suite locally on an
  iPhone and an iPad simulator (native change), PR with those results, CI green, merge, next branch
  `feat/prompt-screen`.

## Verification
All gates of CLAUDE.md "Build & test"; the route tests; full Android suite in CI; full iOS suite locally. Owner
acceptance (pending, listed in the PR): on the iPhone in flight mode, dictate a German and an English prompt (on
device); on an Android phone, see which route it takes; switch the setting on through the mic and off again.

## Authority
Repository edits as listed, including `ios/`, `android/` (two channel files, registration, permissions). No new
package dependency (Decision 2; the plugin only if T1 proves the guarantee, licence BSD-3 is allowlisted). The privacy
exception is the owner's decision of 2026-12-19, so it doesn't stop the session. VCS writes as the batch pipeline
describes. AI budget: none. Blocking questions: none.

## Review
Revision 1 — self-review; settled with `isaqb-software-architect` (planning mode); submitted for approval with the
batch.

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start (2026-12-20): branch `feat/speech-recognition` from origin/main 0b4c708 (plan 5 merged as PR #125) with plan 5's
  close commit 860ab8c; clean tree, no pre-existing changes. Baseline c6e61ec → main has plans 1–5, the cut-out fix
  (ADR-0025) and the lighting spike; nothing the plan relies on moved (audio parts `voices`/`playback`, `parts.audio`
  lists `dictation: []`, channel guard, `confirmByParent`, `AudioPersonalVoiceChannel.swift` precedent).
- T1 done: `speech_to_text` (main, `SpeechToTextPlugin.kt`) creates `createOnDeviceSpeechRecognizer` only when
  `onDevice` is set, API 31+ and `isOnDeviceRecognitionAvailable`; otherwise it silently falls back to
  `createSpeechRecognizer` (+ `EXTRA_PREFER_OFFLINE`, no guarantee) → Decision 2 stands: own channels, no plugin.
  The availability on the simulators and the emulators is read by `integration_test/dictation_test.dart` (the real
  channel's `availability` and `route` for de-DE/en-US go into the job summary) instead of a separate probe app
  (reason: the same reading then runs in CI on every Android run).
- T2 done: `dictation/domain/dictation.dart` (`Dictation` port, `DictationAvailability`, `DictationRoute`, `dictationRoute`, `DictationText`, `DictationFailure`, `NoDictation`), `data/dictation_preferences.dart`; route tests for all 6 combinations. Adjustment: `listen(language, {onDeviceOnly = true})` gets the route's choice as a named parameter defaulting to on-device only (reason: the adapter must know whether the device service is allowed, and the safe default needs no caller to remember it).
- T3 done: `ios/Runner/AudioDictationChannel.swift` (+ AppDelegate, pbxproj, `NSMicrophoneUsageDescription` and
  `NSSpeechRecognitionUsageDescription` in Info.plist and de/en `InfoPlist.strings`),
  `android/…/AudioDictationChannel.kt` (+ `MainActivity` registration and permission result, `RECORD_AUDIO`,
  `RecognitionService` query), `dictation/data/dictation_channel.dart` (`DictationChannel`, `deviceDictation()`).
  `flutter build apk --debug` and `flutter build ios --simulator --debug` pass. Decisions: one method channel both
  ways (native calls `text`/`error`/`done` back on it) instead of an extra event channel (reason: one channel per
  file under the home rule, the guard's `kritzel/<module>/<name>` form); a `route` method answers what `start` would
  use, so the integration test checks the native guarantee on real devices; `native_dictation_guard_test.dart`
  checks the sources (`requiresOnDeviceRecognition`, `createSpeechRecognizer` only on the allowed route, no logging);
  the channel guard test needed no new expectation (its rule is generic). Android availability: API 31+
  `isOnDeviceRecognitionAvailable`, on API 33+ narrowed by `checkRecognitionSupport`'s installed languages.
- T4 done: `dictation/presentation/` `dictation_providers.dart` (`dictationProvider`, `dictationPreferencesProvider`,
  `dictationLanguageFor`), `ensure_dictation.dart`, `dictation_button.dart`, `dictation_setting_card.dart`; part entry
  `dictation/dictation.dart`; `audio.dart` exports the port types, `DictationButton`, `ensureDictation`,
  `dictationProvider`, `dictationLanguageFor`; 22 strings in de/en; widget tests at four sizes (every route of the
  state diagram, switching off, stop by tap and by a pause, permission refused, German) and the setting in the Voices
  screen; `integration_test/dictation_test.dart` passes on an Android API 34 emulator (Pixel 7): `de-DE` →
  deviceService (route on device only: none), `en-US` → onDevice. Decisions: the setting card is a widget of
  `dictation` shown in `VoiceSettingsScreen`, so part `voices` now depends on `dictation` (`parts.audio`, level-2
  diagram; reason: the screen is the plan's place for it, and the setting stays owned by `dictation`); the button
  stops by itself 4 s after the last new words or 10 s without any (reason: iOS's buffer request never ends on
  silence); live text under the button can be turned off for the prompt screen (`showLiveText`).
- Running (2026-12-20): the full integration suite locally on own clones of the CI simulators ("KT-speech iPhone 18
  Pro" 699669CD…, "KT-speech iPad Pro 13" 667B0FBD…, iOS 27.2), results in the scratchpad; the clones are deleted
  afterwards.
- T5 done: ADR-0024 (new, `0024-speech-recognized-on-the-device.md`), ADR-0009 note, ADR index; `audio.md` (frontmatter,
  data, interface, invariants, layout, level 2 with `voices → dictation`, the section "Dictation (part dictation)" with
  the state diagram); architecture §1 quality goal 1, §2 stack, §3 context diagram and table, §4 strategy, §5 `audio`
  row and level-1 edge label, §8 privacy and native code, §9 list; `CLAUDE.md` stack line; `TASKS.md` (the setting
  ticked with the open owner checks; the prompt screen line notes the button); `docs/log.md`. OKF validator
  conformant (the 2 known warnings), boundary check 0 violations.
- Review (`/code-review` medium, 2026-12-20): 1 finding, confirmed and fixed (the setting card used `ref` after an await; a test that leaves early now covers it, failing before the fix). Own check: the iOS channel refuses to listen without a microphone input instead of raising in `installTap`.
- Checks (2026-12-20, after the rebase onto origin/main 40798f2, docs only on main): `dart format` clean, `flutter
  analyze` no issues, `flutter test` 2557 passed (7 skipped), boundary check 0 violations, SPDX 0 missing, licences
  allowlisted (no dependency change). Intent: push `feat/speech-recognition` to origin and open the PR against `main`.
- Pushed 3216ce2 to `origin/feat/speech-recognition`; PR #129 (https://github.com/AlSherif/kritzel-theater/pull/129) against `main`; runs: CI 50562838301, Platform 50562838264, CLA 50562838438 (passed). Local iOS suite still running; this note stays unpushed (no notes-only push).
- Platform 50562838264: android-test (tablet 2/3) failed on a Maven Central download (infrastructure, 'Could not HEAD … kotlin.android.gradle.plugin-2.4.20'); rerun with --failed. CI 50562838301 success.
- Local iOS suite done (2026-12-20): iPhone 18 Pro clone 21/21 passed, iPad Pro 13 clone 21/21 passed, all at the first
  attempt; the iOS channel answered `de-DE` and `en-US` onDevice on both. The simulator clones are deleted. Platform
  50562838264 attempt 2 green; PR #129 body updated with the iOS results. Not merged (the orchestrator merges).
- Merged origin/main 0be339e (PRs #126, #128, #130; docs/log.md kept both sides) as 46da271 and pushed only the merge; gates after it: format, analyze, `flutter test` 2602 passed (9 skipped), boundaries, SPDX, OKF validator clean. PR #129 body links refreshed to 46da271.
- Intent: merge PR #129 with a merge commit at head 46da271.
- Merged PR #129 with a merge commit as a19cc60 (head 46da271, CI and Platform green, iOS run locally); the remote
  branch was deleted on merge, the local one after checking that only this plan file differed; the notes moved to
  `feat/prompt-screen`.
- Done: ready-for-review → merged 2026-12-20 (PR #129, a19cc60); owner checks on real devices pending (German and
  English dictation on the iPhone in flight mode, the route on an Android phone, the setting on and off through the
  microphone). Not to be resumed.
