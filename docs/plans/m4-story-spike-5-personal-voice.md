---
type: Plan
title: "M4 · Story spike · 5/5 · The parent's Apple Personal Voice (iOS)"
description: "On iPhone and iPad (iOS 17+), the theater settings can use the parent's own Apple Personal Voice: the app asks iOS for permission once, the Personal Voice then appears in the voice picker for its language, and the family chooses whether it speaks every part or only the narrator. The voice never leaves the device and isn't part of the app; Android and devices without a Personal Voice don't show the option."
tags: [plan, theater, voice, tts, ios, personal-voice, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T23:00:00Z }
contract_version: 3
plan_id: personal-voice
milestone: M4
batch: "Story spike"
revision: 1
mode: detailed
baseline: 326a5f6
---
# M4 · Story spike · 5/5 · The parent's Apple Personal Voice (iOS)

Ticket: none. Owner, 2026-12-17: "I created my own english voice, can that be used and shipped with the app? it's
apples own voice function" → it can't be shipped (a Personal Voice stays on its owner's devices), but the app can use
it on those devices; "yes add the Personal Voice task, but add it to the current batch". Batch plan 5 of 5, after plan
3 (plan 4 runs in parallel). Mode **detailed**: native iOS code (a method channel), a new system permission prompt and
a new theater setting.

## Outcome and scope
- **Outcome:** in the theater settings (`VoiceSettingsScreen`, its voice picker), on iOS 17 or later, a row "Use my
  Personal Voice" / "Meine eigene Stimme verwenden" asks iOS for permission (`AVSpeechSynthesizer
  .requestPersonalVoiceAuthorization`, once; the system's own prompt). When granted, the device's Personal Voices are
  listed in the picker for their language, marked as "Personal Voice" / "Eigene Stimme", with the usual preview. A
  chosen Personal Voice speaks either **every part** of a story in that language (pitch and speed per role still
  apply) or **only the narrator** (a new choice "Narrator only" / "Nur die Erzählstimme"; the figures keep the
  automatic or chosen voice). Denied or unavailable: a short hint how to allow it in the iOS Settings; the rest of the
  picker works as before.
- **Never shipped, never sent:** the app contains no voice; the Personal Voice stays on the device and its use is
  local speech synthesis (ADR-0009 holds: a voice that needs the network is never listed).
- **Platforms:** iOS only. Android and iOS before 17, or a device without a Personal Voice, don't show the row
  (or, when permission was granted but no voice exists, say so: "No Personal Voice on this device").
- **Non-goals:** no own voice engine (that's the own-voice increment after M4's story flow); no per-figure voice
  choice beyond "every part" or "narrator only"; no change to the script format.

## Repository and architecture
- `theater`: `VoiceCatalog` (`data/voice_catalog.dart`, voices from `flutter_tts.getVoices`), `VoiceOption`
  (`domain/voice_choice.dart`: id, name, locale, quality, `requiresNetwork`, `installed`, `character`),
  `localVoicesFor`, `chooseVoice`, `VoicePreferences` (`shared_preferences`, keys `theater.*`: preferred voice per
  language, tempo), `FlutterTtsVoice` (`VoiceSource` adapter; narrator lines speak with `Voice.standard`),
  `VoiceSettingsScreen`. `flutter_tts` 4.2.5 has no Personal Voice support (checked 2026-12-17).
- iOS runner: `ios/Runner/AppDelegate.swift`, `SceneDelegate.swift`; a method channel registered there (no new
  plugin). Whether `flutter_tts`'s `getVoices`/`setVoice` see and use the Personal Voice after authorization (they use
  `AVSpeechSynthesisVoice.speechVoices()`) is checked first (T1); if not, the channel also lists the Personal Voices
  and speaks through `flutter_tts` with the voice identifier, or the executor finds the smallest working path and
  records it.

```mermaid
flowchart LR
  S["VoiceSettingsScreen (changed): Use my Personal Voice, narrator only"] --> PV["PersonalVoicePort (new, theater domain)"]
  PV --> MC["iOS method channel (new, ios/Runner): authorization status, request, personal voice ids"]
  S --> VC["VoiceCatalog (changed): marks personal voices"]
  VC --> VP["VoicePreferences (changed): narrator voice per language"]
  VP --> TTS["FlutterTtsVoice (changed): narrator vs figures voice"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Native access | A small method channel in the iOS runner (`kritzel/personal_voice`: `status`, `request`, `voices`), behind a `PersonalVoicePort` in `theater/domain` with the channel adapter in `theater/data`; Android and tests use an "unsupported" implementation | `flutter_tts` lacks it; a channel in the runner avoids a new dependency; the port keeps it testable | repo |
| When to ask | Only when the family taps the row (never at start-up); the screen is reached from settings (parent gate stays as today) | iOS prompts are one-shot; asking in context explains why | — |
| Narrator only | New preference `theater.narratorVoice.<lang>` (null = same as the figures); `FlutterTtsVoice` uses it for `Narrator` lines | The owner wants it "for the narrator and figures"; today one voice per language speaks all roles | owner |
| Marking | `VoiceOption.personal` (new field, default false); listed first in its language when present; never chosen automatically (like `character`) | The family chooses it consciously | — |
| Simulator limits | The simulator can't create a Personal Voice: tests use the fake port; the real voice is the owner's device acceptance | — | — |

## Tasks
### T1 — Spike the native path
- Check on the iPhone simulator (authorization flow, status values) and in code whether `flutter_tts` lists and speaks
  a voice with `voiceTraits.isPersonalVoice` after authorization; record the chosen path in the execution notes.
- Stop if: neither `flutter_tts` nor a direct `AVSpeechSynthesizer` call from the channel can speak it (then report;
  a native `VoiceSource` would be a bigger change).

### T2 — Port, channel, catalog, preferences, speaking
- Paths: `ios/Runner/AppDelegate.swift` (or a small Swift file it registers), `lib/features/theater/domain/…`,
  `data/voice_catalog.dart`, `data/voice_preferences.dart`, `data/flutter_tts_voice.dart`, the barrel if the screen
  needs new parameters for tests, unit tests (catalog marking, narrator-only choice, unsupported platform).
- Check: `flutter test` affected files; `flutter analyze`.

### T3 — Settings UI
- The row, the permission flow, the hint when denied (with what to do in iOS Settings), the "Narrator only" choice,
  ARB strings de/en; widget tests at phone and tablet sizes, portrait and landscape, de and en, with the fake port
  (unsupported, not determined, denied, granted without voices, granted with a voice).

### T4 — Checks, docs, delivery
- Native change: the **full** integration suite on the local iPhone and iPad simulators (CLAUDE.md "Targets"), list
  the results in the PR; Android integration tests in CI.
- Docs: `docs/modules/theater.md` (Personal Voice, the new preference key, the port); ADR-0009 gets a note (a
  Personal Voice is a local system voice); FIRST_DRAFT.md ("Voice"); TASKS.md line ticked; `docs/log.md`.
- Delivery: the batch pipeline (branch `feat/personal-voice`, `/code-review` medium, PR, CI green). If plan 4 has
  already merged, this plan is the last of the batch and closes it on `docs/close-story-spike` (CLAUDE.md; "Batches":
  the batch done, next the architecture review of the batch, then planning the rest of M4).

## Verification
All gates; the full local iOS suite on both simulators; CI green. Owner acceptance: on their own iPhone or iPad with
their Personal Voice: allow it, choose it for every part and for the narrator only, play the sample show.

## Authority
Repository edits including `ios/Runner/` Swift code and `Info.plist` only if iOS requires a usage string (it doesn't
for Personal Voice as of iOS 17; check); local checks and simulators as listed; VCS writes as the batch pipeline
describes. No new dependency. Blocking questions: none.

## Review
Revision 1 — added to the current batch by the owner on 2026-12-17 ("add it to the current batch").

## Execution notes (nonbinding)
- Start 2026-12-18 on `feat/personal-voice` (head d1c776d on main 1af60f6; the branch carries plan 3's close-out and the
  coordinator's docs commits). Working tree clean before the first edit. Since the baseline 326a5f6 the theater module
  changed only in `theater_game.dart` (not used by this plan); the voice code is as the plan describes.
- T1 (path, from code; the simulator check of the status values follows with T4's simulator build): flutter_tts 4.2.5
  lists voices from `AVSpeechSynthesisVoice.speechVoices()` (Apple: Personal Voices appear there once the app is
  authorized, with `voiceTraits.isPersonalVoice`) and `setVoice` finds a voice by `AVSpeechSynthesisVoice(identifier:)`
  first, then speaks it with `AVSpeechSynthesizer`: the documented local path, so no native `VoiceSource`. The runner's
  channel (`kritzel/personal_voice` in `AppDelegate.swift`, no new Swift file so `project.pbxproj` stays untouched)
  answers `status`, `request` and `voices` (the Personal Voices, maps like `getVoices`); the catalog marks a listed
  one and adds one flutter_tts misses. No `Info.plist` usage string: the Personal Voice API needs none.
- T2 done: `PersonalVoicePort` + `NoPersonalVoice` (`domain/personal_voice.dart`), `PersonalVoiceChannel` +
  `devicePersonalVoice()` (`data/personal_voice_channel.dart`), `VoiceOption.personal`/`asPersonal`, Personal Voices
  first in `localVoicesFor` and never automatic in `chooseVoice`, `preferredVoiceFor` (domain rule for the narrator's
  own voice), `VoicePreferences.narratorVoiceFor`/`setNarratorVoiceFor` (`theater.narratorVoice.<lang>`), catalog merge,
  `FlutterTtsVoice` picks the narrator's voice for narrator lines and reads the list again once for a choice not in it.
  Adjustment: `VoiceSource.speak` gets `bool narrator = false` (the plan's "FlutterTtsVoice uses it for Narrator lines"
  needs the runner to say which line is the narrator's; callers unchanged, the three test fakes take the parameter).
- T3 done: `PersonalVoiceCard` (own file, keeps `voice_settings_screen.dart` from growing further) below the voice
  hint: request row (asks iOS only on tap), denied hint with the iOS Settings path, "No Personal Voice on this device",
  ready note; nothing when unsupported. Personal Voices first in their language, labelled "Personal Voice"; the
  "Narrator only" switch (with its own preview) per language card. Decision: the Personal Voice speaks *either* every
  part (chosen in the list) *or* only the narrator (switch); turning one on ends the other (narrator only while it was
  chosen for every part sets every part back to Automatic), so the two preferences never disagree. Added: the screen
  checks the access again on app resume (coming back from the iOS Settings). `chooseLineVoice` (domain): a narrator
  voice that is gone falls back to every part's voice, not to Automatic. Widget tests: 40 state × size × language cases
  plus the flows (`personal_voice_settings_test.dart`); the voice settings integration test reports the access and
  checks on iOS that the runner's channel answers (it never taps the request: the system prompt would block the run).
  Strings de/en; the German iOS Settings names ("Apps erlauben, die Verwendung anzufordern") are checked on the owner's
  device.
- T1 simulator check: the build with the channel compiles (Xcode 27.3, iOS 27.2 simulator) and the runner's channel
  answers; `AVSpeechSynthesizer.personalVoiceAuthorizationStatus` on the iPhone simulator is `unsupported`, so the card
  stays hidden there (as on Android). `voice_settings_test.dart` on the iPhone 18 Pro simulator: passed ("personal
  voice: unsupported"). The not-determined → allowed path and speaking a real Personal Voice stay the owner's device
  acceptance; the T1 stop condition does not apply (flutter_tts's documented path, nothing found against it).

- `/code-review` medium on the branch: 2 findings, both confirmed and fixed (commit "fix(theater): list a Personal
  Voice created meanwhile…"): (1) on return from the iOS Settings the screen reloaded the voices only when the access
  changed, so a voice created meanwhile stayed hidden; now it reloads while authorized; (2) with a Personal Voice the
  catalog returned a non-empty list after a failed engine read, so `FlutterTtsVoice` cached it and lost its retry; now
  an empty engine list gives an empty catalog. Tests added for both. Gates after the fixes: format, analyze, affected
  tests; the full `flutter test` (1779 passed) ran before them.
- T4 iOS, full suite on the iPhone 18 Pro simulator (iOS 27.2, `run_integration_tests.sh`): 17 of 17 files passed
  at first attempt (the review fixes, Dart only, were committed while it ran: `ai_scan` and `ai_settings` ran on the
  code before them). Docs: theater module page ("Personal Voice (iOS 17+)", the preference key, the port), ADR-0009
  note, FIRST_DRAFT.md ("Voice quality"), TASKS.md line ticked plus an "Owner:" device-check line, `docs/log.md`.
- T4 iOS, full suite on the iPad Pro 13-inch (M5) simulator (iOS 27.2): 17 of 17 files passed at first attempt, on
  the final code ("personal voice: unsupported" there too). Both simulators shut down afterwards.
- Intent: push `feat/personal-voice` to `origin` and open the PR (Android CI runs on it; iOS runs nightly).
- Pushed `feat/personal-voice` (head 7d32300); PR #99 https://github.com/AlSherif/kritzel-theater/pull/99 (body via
  pr-summary, head-SHA links). Runs on 7d32300: CI 50202331471, Platform 50202331438, CLA 50202331594 (completed).
  Next: once green, merge with a merge commit, then the batch close-out on `docs/close-story-spike` (this is the
  batch's last plan; plan 4 merged as PR #92 with its close-out #95).
- 2026-12-18: PR #99 merged once green (merge commit 45aaeef; head 7d32300, CI, Platform with 6 Android shards and CLA
  green); remote branch deleted on merge, local `feat/personal-voice` deleted with `-D` (only this plan file differed),
  remote refs pruned. The batch close-out goes on `docs/close-story-spike` (this is the batch's last plan).
- Done: delivered and merged (PR #99); the owner's device check with a real Personal Voice is open (TASKS.md). Not to
  be resumed.
