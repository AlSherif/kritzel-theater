---
type: Plan
title: "M2 · Capture & extract · 5/8 · Voice quality: the best on-device voice, a voice picker and tempo"
description: The theater speaks with the best installed on-device voice per language instead of the platform's default, the family can pick a voice and a tempo with a preview, and the app explains how to install better free voices; network voices are never used.
tags: [plan, theater, voice, tts, settings, m2]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T19:00:00Z }
contract_version: 3
plan_id: voice-quality
milestone: M2
batch: "Capture & extract"
revision: 1
mode: detailed
baseline: f8c0e1e0c04914b93f85637f8926d9773e232f17
---
# M2 · Capture & extract · 5/8 · Voice quality: the best on-device voice, a voice picker and tempo

Ticket: none. TASKS.md, M2: "Voice quality, stage 1 …". Owner request 2026-12-08: the voice is correct but sounds
like a poor computer voice; option A ("best voice on the device") goes straight into the M2 batch, option B (own
neural voice, Piper via sherpa_onnx) is an evaluation (TASKS.md, Evaluations). Executed under the CLAUDE.md "Batch
pipeline"; its place in the order is in CLAUDE.md "Current batch". Mode **detailed**: a new user-facing settings
screen, a new dependency and a privacy rule (no network voices).

## Outcome and scope
- **Outcome:** the sample show (and every later show) speaks with the best installed voice for its language; a parent
  can pick another voice and a tempo, hear a preview, and learns how to install better free voices.
- **Acceptance:** tests below; `platform` green; on the owner's iPhone with a German "Premium" voice installed, the
  sample show uses it without any setting (manual, pending).
- **Non-goals:** no own TTS engine or model (option B), no per-character voices (M5), no recorded lines (M4), no
  change to the script model (`Voice(pitch, speed)` stays the per-role multiplier).

## Repository and architecture
- `lib/features/theater/data/flutter_tts_voice.dart`: `FlutterTtsVoice implements VoiceSource`; per line it calls
  `isLanguageAvailable`, `setLanguage`, `setPitch`, `setSpeechRate(speechRate(speed))`; it never calls `setVoice`, so
  the platform picks its default (on iOS usually a "compact" voice). `TheaterScreen` builds `FlutterTtsVoice()` when no
  voice is passed (`theater_screen.dart`).
- `lib/app/app.dart`: start screen with "Play the sample show"; no settings screen exists yet. The parent gate arrives
  later in this batch (`backdrops-and-preview`, `lib/core`).
- flutter_tts 4.2.5 `getVoices`: each voice is a map with `name`, `locale`; iOS adds `quality`, `gender`,
  `identifier`; Android adds `quality`, `latency`, `network_required`, `features` (pub.dev API docs). The executor
  checks the exact value types in the plugin sources before mapping them.

### Behavior (binding)
- **Voice choice per line language** (pure Dart rule in `theater/domain`, e.g. `chooseVoice(options, language,
  preferredId)`):
  1. the family's preferred voice for that language, if still installed and local;
  2. otherwise the best local voice for the exact locale (`de-DE`), then for the same language (`de-*`);
     quality order premium > enhanced > default/normal > compact/low; ties by name (stable);
  3. otherwise none: the adapter keeps today's behaviour (`setLanguage` only).
- **Never a network voice:** a voice that needs the network (Android `network_required`, or an engine that streams)
  is never chosen or listed: the story text would leave the device (CLAUDE.md privacy rule; record as an ADR).
- **Tempo:** one family setting, slower 0.8 / normal 1.0 / faster 1.2, multiplied with the script's per-role speed
  before `speechRate`; the result stays within `ScriptLimits` voice bounds.
- **Voice settings screen** (theater presentation, exported through the barrel, opened from a settings button on the
  start screen in `lib/app`): per app language (German, English) the list of local voices with quality labels, the
  current choice marked ("Automatic: best voice" first); a preview button speaks one short sample sentence in that
  language; the tempo choice; a hint card when the best installed voice is below "enhanced" (iOS) or the engine has
  no high-quality local voice (Android), with the steps to install free better voices (iOS: Settings → Accessibility
  → Spoken Content → Voices → language → a "(Premium)" or "(Enhanced)" voice; Android: the TTS engine's settings →
  install voice data). Big touch targets; phone and tablet, portrait and landscape; German and English strings.
- **Persistence:** preferred voice id per language and tempo in `shared_preferences` under keys prefixed `theater.`
  (owned by `theater`, ADR-0004). A missing or uninstalled preferred voice falls back to "Automatic".
- **Parent gate:** the settings button opens the screen directly until the gate exists; when
  `backdrops-and-preview` adds the gate it puts this screen behind it (note that in its plan's execution notes).

### Diagram
```mermaid
flowchart LR
  app["lib/app start screen (changed: settings button)"] --> screen["VoiceSettingsScreen (new, theater/presentation)"]
  screen --> prefs["VoicePreferences (new, theater/data, shared_preferences)"]
  screen --> catalog["VoiceCatalog (new, theater/data, flutter_tts getVoices)"]
  tts["FlutterTtsVoice (changed)"] --> choose["chooseVoice (new, theater/domain)"]
  tts --> prefs
  tts --> catalog
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Approach | best installed voice + picker + tempo | free, offline, no model; own neural voice is evaluated separately (option B) | owner 2026-12-08 |
| Network voices | never | the story text would leave the device | CLAUDE.md privacy rule |
| Storage | `shared_preferences` (BSD-3) | small key-value settings; drift is too heavy for two values; secure storage is for secrets | planner |
| Owner of voice settings | `theater` | it owns the voice adapter; the screen is exported through its barrel | ADR-0004 |
| Download better voices | instructions only | apps can't install system voices | Apple forum thread on voice quality |

## Tasks
### T1: Voice choice and adapter
- Paths: `lib/features/theater/domain/` (voice option type, `chooseVoice`), `lib/features/theater/data/`
  (`VoiceCatalog` over `getVoices`, `VoicePreferences`, `flutter_tts_voice.dart` sets the chosen voice and applies the
  tempo), `pubspec.yaml`/`pubspec.lock` (`shared_preferences`).
- Tests: `chooseVoice` (preferred, quality order, exact vs language match, network voices excluded, none → null);
  the adapter with a fake `FlutterTts` calls `setVoice` with the chosen voice, falls back to `setLanguage` only, caches
  the voice list, applies the tempo within bounds; preferences round-trip (`SharedPreferences.setMockInitialValues`).
- Check: `flutter test test/features/theater` passes; `scripts/check_licenses.sh` passes.

### T2: Voice settings screen
- Paths: `lib/features/theater/presentation/` (screen, providers), barrel, `lib/app/app.dart` (settings button),
  `lib/core/l10n/app_en.arb`, `app_de.arb`.
- Tests: widget tests at phone and tablet sizes, portrait and landscape: lists voices from a fake catalog with quality
  labels, "Automatic" first, choosing a voice and a tempo persists them, the preview speaks the sample sentence through
  a fake voice, the hint card appears only for low-quality catalogs.
- Integration test `integration_test/voice_settings_test.dart`: open the settings from the start screen, the voice
  list shows at least "Automatic", pick the slower tempo, go back, play the sample show to its end (the CI simulators
  and emulators have default voices). Screenshot of the settings screen.
- Check: `flutter test` passes; the new integration test passes in `platform`.

### T3: Docs
- ADR (next free number) "Only on-device text-to-speech voices": network voices are excluded; option B
  (own neural voice) would keep this rule.
- `docs/modules/theater.md` (voice choice, settings, the diagram without new/changed marks), architecture §8 or §11 if
  affected, `docs/log.md`, `TASKS.md` (tick the line, link this plan).

### T4: Delivery (batch pipeline)
Branch `feat/voice-quality` (prepared by the previous close-out, or from `main`). CLAUDE.md batch pipeline; close-out
onto the next plan's branch in the batch order.

## Verification
Local gates (format, analyze, `flutter test`, boundaries, SPDX, licences, docs validator); `ci.yml` and the `platform`
check green, including the new integration test and its screenshot. Manual (owner, pending): on the iPhone with a
German Premium voice installed, the sample show uses it; the picker shows it and the preview sounds right; tempo
"slower" is noticeably calmer.

## Authority
Edits to the paths in T1–T3 and adjacent tests and fixtures; the checks above. Agreed extensions (owner, 2026-12-08,
added to the M2 batch): **dependency** `shared_preferences` (pub download, pubspec and lockfile change; stop if its
licences fail the check); **external runs:** GitHub Actions runs on this branch and PR, `gh run download`;
**VCS and remote:** branch `feat/voice-quality`, commits, push, one PR to `main`, CI status reads, merge with a merge
commit after green required checks, local branch deletion, `main` pull, prune, creating the next plan's local branch
for the close-out; **judgement** as in the CLAUDE.md batch pipeline. No force push, no push to `main`, no repo
settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 ("option A straight into the batch"; executed under the CLAUDE.md
"Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-08: worktree `kritzel-theater-next` on `feat/voice-quality` = `main` 9f54c8e + 4 drawing-capture notes commits; clean, no pre-existing changes. Baseline f8c0e1e is older; nothing the plan relies on changed (voice adapter, start screen as described, plus the drawing-capture buttons).
- T1 done: `theater/domain/voice_choice.dart` (`VoiceOption`, `VoiceQuality`, `Tempo`, `applyTempo`, `localVoicesFor`, `chooseVoice`), `theater/data/voice_catalog.dart`, `voice_preferences.dart`, `FlutterTtsVoice` sets the chosen voice after `setLanguage` and applies the tempo; `shared_preferences` 2.5.6 (BSD-3, licence check passes); tests in `test/features/theater/`. Decisions: (1) plugin values are all strings (checked in flutter_tts 4.2.5): iOS quality default→normal, enhanced, premium; Android very high→premium, high→enhanced, normal/unknown→normal, low/very low→compact; (2) Android voices with the feature `notInstalled` count as not local, `networkTts` like `network_required` as network voices; (3) iOS novelty and Eloquence voices (identifier prefixes `com.apple.speech.synthesis.voice.`, `com.apple.eloquence.`) are listed and selectable but never chosen automatically: otherwise "ties by name" would pick "Albert" for en-US on a device with only standard voices; (4) the voice list is cached per adapter, preferences are read per line (the preview follows a new choice at once); (5) `shared_preferences` added to the domain-forbidden imports in `architecture-rules.json`.
- T2 done: `VoiceSettingsScreen` (theater/presentation, barrel export), gear button top right on the start screen (AppBar action, 64 px, opens the screen directly until the parent gate exists), strings in both arb files, widget tests (4 sizes) and app tests, `integration_test/voice_settings_test.dart` (screenshot `voice-settings-en`, voices per language in the job summary). Decisions: (6) constructor injection like `TheaterScreen` (catalog, preferences, preview; nulls = device), no Riverpod providers: one `FlutterTts` per screen, because each `FlutterTts` takes over the plugin's callbacks; (7) the app language's list comes first; the "Automatic" row shows the voice it picks now; voice rows show quality and locale; (8) the hint shows when the automatic pick is below "enhanced" or absent, with iOS steps on iOS and Android steps otherwise.
- T3 done: ADR-0009 "Only on-device text-to-speech voices" (next free number), `docs/modules/theater.md` (owns data, interface, layout, invariant, new "Voices" section with the diagram), architecture §5 table row, §8 privacy bullet, §9, ADR index, `docs/log.md`, `TASKS.md` ticked; parent-gate note added to the execution notes of `m2-capture-extract-8-backdrops-and-preview.md`. Docs validator conformant (the one known warning).
- T4: intent: push `feat/voice-quality` and open one PR to `main` (code review running in parallel).
- T4: pushed `feat/voice-quality` (21cea12), PR https://github.com/AlSherif/kritzel-theater/pull/18 opened.
- Code review (medium, 6 findings): fixed (1) empty voice list was cached for the adapter's lifetime: now read again while empty, with a test; (5) German "Verbessert" → "Erweitert" (the iOS term in the hint); (2) test comment: tempo applies to speech only (caption fallback keeps the normal pace, as the plan scopes tempo to `speechRate`). Not changed, listed in the PR: (3) tempo clamped at the script voice bounds (binding in the plan); (4) settings compute "Automatic" for `de-DE`/`en-US`, the tags the shows use today (`sampleShowVoiceLanguage`); (6) no parent gate yet (plan defers it to backdrops-and-preview; note added there). Intent: push the fix.
- Pushed 0459b23; runs: CI 48176422858, Platform 48176422488; superseded runs on 21cea12 cancelled (CI 48175884643 by concurrency, Platform 48175884671 by hand).
- CI 48176422858 green (checks). Waiting on Platform 48176422488.
- Platform 48176422488 green (all six device jobs, voice_settings_test passed on iOS and Android phone and tablet; no reruns needed). Intent: merge PR #18 with a merge commit.
- Merged PR #18 as e8cf3b7 (merge commit); remote branch deleted by GitHub; close-out on local `feat/figure-segmentation` from `main` e8cf3b7 with these notes cherry-picked; local `feat/voice-quality` deleted after checking only this plan file differed.
- Done: merged 2026-12-09 (PR #18, e8cf3b7); pending manual acceptance on the owner's iPhone (German Premium voice used without a setting, picker and preview, slower tempo). Not to be resumed.
