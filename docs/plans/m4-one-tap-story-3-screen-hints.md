---
type: Plan
title: "M4 · One-tap story · 3/8 · Spoken screen hints"
description: "Every screen the family uses explains in one or two sentences, spoken in the narrator's voice, what to do there (the owner, 2026-12-19); German and English; a hint plays by itself the first time a screen opens on the device, a small speaker button replays it, a setting turns hints off and one plays them all again. audio gets a new part hints (the ScreenHint widget, the 'heard once' memory, the setting) and a sound focus in playback so a hint stops when dictation, a recording or a show starts; the arrow drawings → audio is added (review D2, approved in ADR-0002's amendment) to architecture-rules.json, the level-1 diagram and CLAUDE.md; the hints setting and the dictation switch move with the voices into one 'Sound and speech' page the settings hub composes, so voices stops importing dictation. No AI, no format change."
tags: [plan, audio, drawings, stories, editor, theater, app, ui, hints, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: screen-hints
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 3/8 · Spoken screen hints

Ticket: none. TASKS.md, M4, "Batch "One-tap story", second". Inputs: the owner, 2026-12-19 (FIRST_DRAFT.md, "Effects,
lighting and cut-outs"): "Story generation, cut out screen, etc. all user facing screens should have a spoken sentence
in the narrator voice to explain what to do on the screen, just 1-2 Sentences, not detailed instructions for now.";
"2.yes" (plays the first time, a speaker button replays, a setting turns them off); the
[review](../evaluations/architecture-review-story-writing.md) D2; [ADR-0002](../architecture/adr/0002-module-layout.md)'s
amendment (the arrow `drawings → audio` allowed, the hint mechanism in `audio`, added when the first `drawings` file
imports `audio`); [ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md), ADR-0021. Plans 1 and 2 are
done before it; plan 1's "Rules for every plan of this batch" apply. Batch plan 3 of 8. Mode **detailed**: a new module
arrow, a new part, a settings restructure and audio that must never talk over the microphone.

## Outcome and scope
- **Outcome:**
  - `audio/hints` (new part, `parts.audio.hints: ["voices", "playback"]`): `domain/hint_memory.dart` (port: whether a
    hint id was heard, mark it, forget all; hints on or off), `data/prefs_hint_memory.dart` (shared_preferences),
    `presentation/screen_hint.dart` (`ScreenHint(id:, text:)`: a speaker `IconButton` (at least 48 dp, tooltip "Hear the
    hint again"), plays `text` once by itself after the screen's first frame when hints are on and the id wasn't heard,
    replays on tap, stops when its route is covered or disposed and when the sound focus goes elsewhere),
    `presentation/hint_voice.dart` (one hint at a time through `deviceVoiceProvider`, the narrator speaker, the app's
    language), `presentation/hint_setting_card.dart` ("Spoken hints" on/off, "Play all hints again").
  - `audio/playback/domain/sound_focus.dart`: who holds the speaker and the microphone (a hint, dictation, a recording,
    a show); claiming it stops a running hint. `dictation` (new part arrow `dictation → playback`), `recordings` and the
    hint voice claim it; the theater's show start claims it through `audio.dart`'s export.
  - Hints on these screens (id, gist; the texts are written in T3):
    `home` (play a story, create a story; the scan, the library and the sample show below), `createStory` (the
    chooser from plan 2: the ways to create a story), `oneTap` (say or type an idea, then take a photo), `scan.pick` (take a photo of the drawing or pick some), `scan.adjust` (drag the corners to the paper's edge),
    `scan.done` (find the figures), `review` (check the cut-outs, tap one to fix it, save), `aiResults` (check what the
    AI says about the picture and the figures), `findParts`, `library` (the tabs: stories, figures, stage sets, pictures,
    sounds), one per tab (`library.stories`, `library.figures`, `library.stageSets`, `library.images`, `library.sounds`),
    `stageSetFromImage` (tap figures to take them out of the picture), `stageSetEditor`, `maker` (pick, say an idea,
    write), `storyReview` (listen, change a scene, done), `storyEditor`, `tryOnStage`, the record sheet (`record`).
    Not on: the settings hub and its pages, the parent gate and the consent (grown-ups' screens), the theater while a
    show plays (it speaks itself).
  - "Sound and speech" (`lib/app/sound_and_speech_screen.dart`, the hub's tile replacing "Voices"): the voices section
    (`voices` exports its body as a section widget; `VoiceSettingsScreen` stays for its other callers or is replaced),
    the dictation card (`dictation`), the hints card (`hints`), composed by the shell; `voices` no longer imports
    `dictation` (`parts.audio.voices: ["playback"]`).
  - Rules and docs: `architecture-rules.json` (`drawings: [ai_access, audio, resources]`; `parts.audio` as above), the
    level-1 diagram (`drawings → audio`), `audio.md`'s level-2 diagram, `CLAUDE.md` "Allowed module dependencies" and
    "Parts inside a module" (audio), ADR-0019 amendment.
- **Acceptance:** on a fresh install the home's hint is spoken once (a fake voice in the test records the line and its
  language); opening the scan speaks its hint; going back and in again doesn't; the speaker button replays; "Spoken
  hints" off: nothing plays by itself, the button still works; "Play all hints again" makes each play once more; a hint
  stops when the family taps the dictation button, opens the record sheet or starts a show, and when the screen is left;
  German and English texts in the app language; every listed screen shows the button (widget tests at phone and
  tablet, portrait and landscape); `python3 scripts/check_boundaries.py` 0 violations with the new arrow and parts.
- **Non-goals:** no hint in the parent's settings; no recorded or AI-written hints (synthesized from ARB text); no
  per-screen setting; no visual tour; no hint while a show plays.

## Repository and architecture
- `audio` today: parts `playback`, `voices → playback, dictation`, `recordings → playback`, `dictation`;
  `deviceVoiceProvider` (a `VoiceSource` per show: `RoutingVoice` over the own neural voice or the device's TTS);
  `SpokenLine(text, language, NarratorSpeaker())`; `voices/presentation/voice_settings_screen.dart` (622 lines, imports
  `dictation/presentation/dictation_setting_card.dart`); `dictation/presentation/dictation_button.dart`;
  `recordings/presentation/record_sheet.dart`.
- Screens: see the list above (`lib/app/app.dart` home, `library_home_screen.dart`, the "Create a story" chooser
  (`writing/presentation/create_story_screen.dart`, plan 2; its hint names the entries there at the time, plan 4 adds
  one), `drawings` scan, review, AI results,
  find parts and its tabs, `stories` stage sets, maker, review, one-tap, `editor`'s story editor, `theater`'s try on
  stage). `lib/core` may not import a module, so the shell's home uses `audio.dart` directly (allowed for `lib/app`).
- The theater plays shows with its own `VoiceSource` from `deviceVoiceProvider`; a show screen covers the route, so
  `ScreenHint` stops; the show start also claims the sound focus (belt and braces).

```mermaid
flowchart LR
  subgraph audio
    H["hints (new part): ScreenHint, memory, setting"] --> V["voices: deviceVoiceProvider"]
    H --> P["playback: SoundFocus (new)"]
    D["dictation (changed: claims focus)"] --> P
    R["recordings (claims focus)"] --> P
    V --> P
  end
  DR["drawings screens"] -->|"ScreenHint (new arrow drawings → audio)"| H
  ST["stories, editor, theater screens"] -->|"ScreenHint"| H
  APP["lib/app: home, Sound and speech page (new)"] --> H
  APP --> V
  APP --> D
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The arrow | `drawings → audio`, only for `ScreenHint` (and later a figure's sounds); `audio` depends only on `resources`, no cycle | Approved by the owner in ADR-0002's amendment; rejected: a hint port in `lib/core` (a speaking port in the technical layer) | owner, review D2 |
| 2. A part of its own | `audio/hints → voices, playback`; not inside `voices` (the voice engine) | One cohesive concern with its own memory and setting; keeps `voices` from growing a third responsibility | isaqb |
| 3. Sound focus | `SoundFocus` in `playback` (the bottom part, pure domain with a stream); hint, dictation, recording and the show claim it; a hint stops on any other claim; a hint never starts while another owner holds it | A hint must never be recorded by the microphone or talk over a show; the bottom part avoids a cycle (`hints → voices → …`) | isaqb |
| 4. When a hint plays | By itself once per screen id per device, after the first frame, when hints are on and no other sound owns the focus; marked heard when it starts; the button replays always | The owner's "2.yes"; per device, not per language (owner, 2026-12-20, as recommended) | owner |
| 5. Voice and language | The narrator's voice as the family chose it (own voice or the device's), the app's language (`de-DE`, `en-US` as the voices map them), normal tempo; a voice that can't speak shows the button disabled with a tooltip, no error | "in the narrator voice" | owner |
| 6. Which screens | Every screen the family uses (list above); not the settings, parent gate, consent or a running show | Grown-ups' screens need no spoken hint | owner (2026-12-20, as recommended) |
| 7. Settings | One "Sound and speech" page in `lib/app` composing the voices section, the dictation card and the hints card; the hub's "Voices" tile becomes it; `voices` stops importing `dictation` | Review D2's second point; the composition root composes | review D2 |
| 8. Tests stay quiet | Hints default to "heard" in widget and integration tests through a test override of the memory (a fake that reports every id heard), except the hint tests; a fake `VoiceSource` records lines | Existing tests must not depend on a voice; real engines aren't in widget tests | rule |
| 9. Texts | One or two short sentences for listening (no UI labels in quotes, no "tap the blue button"), German and English, in the ARB files as `hint…` keys with descriptions; the PR lists all texts for the owner | "just 1-2 Sentences, not detailed instructions" | owner |
| 10. Docs | ADR-0019 amendment (hints part, sound focus), `audio.md` (part and level-2 diagram), architecture §5 (level-1 arrow, the rows), `CLAUDE.md` (allowed dependencies, audio's parts), glossary ("screen hint", "sound focus"), `TASKS.md`, `docs/log.md` | Keep docs in step | rule |

## Tasks
### T1 — Sound focus and the hints part
- Paths: `lib/features/audio/playback/domain/sound_focus.dart` (new), `playback/playback.dart`,
  `lib/features/audio/hints/**` (new), `audio.dart` (exports with `show`), `dictation/presentation/dictation_button.dart`,
  `recordings/presentation/record_sheet.dart` (claim the focus), `architecture-rules.json` (`parts.audio`), unit and
  widget tests in `test/features/audio/hints/` and `playback/` (plays once, replays, off, play all again, stops on cover,
  dispose and a focus claim, never starts while the focus is held).
- Check: `flutter test test/features/audio`; `python3 scripts/check_boundaries.py`.

### T2 — Sound and speech page
- Paths: `lib/app/sound_and_speech_screen.dart` (new), `lib/app/settings_screen.dart`,
  `voices/presentation/voice_settings_screen.dart` (its body as an exported section; no `dictation` import),
  `dictation/presentation/dictation_setting_card.dart` (exported), `audio.dart`, `architecture-rules.json`
  (`voices: ["playback"]`), widget tests at the four sizes, `integration_test/voice_settings_test.dart` and
  `dictation_test.dart` adjusted to the new page.
- Check: `flutter test test/app test/features/audio`.

### T3 — Hints on every screen
- Paths: the screens listed in the outcome (`lib/app/**`, `lib/features/drawings/**/presentation/**`,
  `lib/features/stories/**/presentation/**`, `lib/features/editor/presentation/**`,
  `lib/features/theater/performance/presentation/try_on_stage_screen.dart`, `audio`'s Sounds tab and record sheet),
  `architecture-rules.json` (`drawings: ["ai_access", "audio", "resources"]`), `CLAUDE.md`, l10n (`hint…` keys in
  `app_en.arb` and `app_de.arb`), the theater's show start claiming the focus, the test override of Decision 8 in the
  test support and the integration tests' setup; widget tests per screen that the button is there (four sizes, both
  languages).
- Check: `flutter test`; `python3 scripts/check_boundaries.py` (also compares the level-1 diagram).

### T4 — Integration test
- Paths: `integration_test/screen_hints_test.dart` (new: fresh memory, a fake voice; home, scan, back, again, button,
  off, play all again, dictation stops a hint; phone and tablet, German and English).
- Check: the file on an Android phone and tablet emulator locally; CI runs it.

### T5 — Docs and delivery
- Decision 10. Batch pipeline: branch `feat/screen-hints`, `/code-review` medium, PR (with every hint text in both
  languages), CI green, merge, next branch `feat/story-types-b-c`. No local iOS run (no native change; the voices'
  plugins are unchanged).

## Verification
All gates of `CLAUDE.md` "Build & test"; the hints' unit and widget tests; every listed screen's widget test; the new and
adjusted integration tests on Android in CI; the boundary check with the new arrow and parts. Owner acceptance (pending,
listed in the PR): listen to the hints on the phone and the tablet in both languages with the own voice and the device
voice; the texts read well aloud.

## Authority
Repository edits as listed, including `architecture-rules.json`, `CLAUDE.md` (allowed dependencies and audio's parts:
the owner approved the arrow in ADR-0002's amendment), `lib/app`, every listed screen, l10n, tests and docs. No new
dependency (shared_preferences is already one). No AI. VCS writes as the batch pipeline describes. Blocking questions:
none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): questions 6 and 7 as recommended; question 5 (the home, plan 2) changes the `home` hint's
gist and adds the `createStory` hint; question 8 ("a, b, and c should not be in settings at all, they are just choices
you make during story creation"): the `createStory` hint names the ways as choices (two when this plan runs; plan 4
adds a sentence for "One idea, one tap").

1. **"Heard once" per device**, with "Play all hints again", as recommended.
2. **Which screens:** the family's screens, not the settings, the parent gate, the consent or a running show, as
   recommended.
3. **Robustness:** On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" For this plan: the hints' memory and setting keep screen ids they don't know (a hint
   removed in a later version, or a newer app's) and ignore them (ADR-0026); the memory is a plain set of ids with no
   fields or version, so rule (2) has nothing more to keep there.

Approved by the owner 2026-12-20 with the answers above.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the hints are their own
part of `audio` (`hints → voices, playback`), the sound focus sits in the bottom part to avoid a cycle with `dictation`,
the arrow `drawings → audio` is the owner's approved one, the settings page is composed in `lib/app`. Revised the same
day after the owner's answers: the home's hint and the chooser's hint; the robustness rule for the hints' memory.
Approved by the owner 2026-12-20 with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/screen-hints` from `origin/main` 59e6c18 (plan 2 merged as PR #153) plus plan 2's two
  notes commits; baseline fe5f95c (since then plans 1 and 2; nothing the plan relies on changed); worktree clean.
- T1 done (ee707eb): `SoundFocus`/`SoundClaim`/`SoundUse` (`playback/domain/sound_focus.dart`, last claim wins, a
  sync broadcast of changes) and `soundFocusProvider`; part `hints`: `HintMemory` + `InMemoryHintMemory` (`.allHeard`),
  `PrefsHintMemory` (`audio.hints.on`, absent = on; `audio.hints.heard`, a string list kept with unknown ids; reads
  never fail: off and heard), `ScreenHints` (`hints/domain/screen_hints_use_case.dart`: `playFirstTime` waits while
  another hint holds the focus, skips while dictation/recording/show holds it, marks heard when it starts; `play`;
  `stop`; `canSpeak` false after `VoiceUnavailable`), `hintVoiceProvider` (a fresh `deviceVoiceProvider` voice per
  hint: each device voice takes over the TTS callbacks), `ScreenHint` (48 dp, `hint-<id>` key, stops when its route
  is no longer current or it is disposed), `HintSettingCard`. Dictation (tap → end), the record sheet (recording and
  listening, not opening: its own hint `record` plays) and the theater (while open) claim the focus.
  Decisions: (1) `ScreenHint` takes an optional `lead` line (the library's overview before the tab's hint) instead
  of two buttons on one screen; (2) parts `dictation → playback` and `recordings → playback, hints` (the record
  sheet's hint), diagram updated; (3) the family's tempo applies to hints as to the narrator in a show (forcing
  "normal" would need a change in every voice; the plan's "normal tempo" read as the narrator's normal shape);
  (4) the tests' quiet default is a `@visibleForTesting` seam `defaultHintMemory` set by the new
  `test/flutter_test_config.dart` (Riverpod has no global override; hundreds of scopes otherwise); (5) the button is
  disabled with "Hints can't be spoken on this device" after the voice failed once (no probe before). Tests:
  `flutter test test/features/audio test/features/theater/stage/theater_screen_test.dart` 361 passed;
  `check_boundaries` 0 violations.
- T2 done (6ce2b7d): `VoiceSettingsScreen` became `VoiceSettingsSection` (`voice_settings_section.dart`, its
  heading "Voices", no Scaffold, no `dictation` import; `parts.audio.voices: ["playback"]`); `lib/app/sound_and_speech_screen.dart`
  composes it with `DictationSettingCard` and `HintSettingCard` (newly exported by `audio.dart`); the hub's tile
  `settingsSoundAndSpeech` ("Sound and speech" / "Ton und Sprache") replaces "Voices"; `settingsVoicesHint` removed.
  Tests moved to the section (`voicesPage` helper), `test/app/sound_and_speech_screen_test.dart` (four sizes, en/de),
  integration `voice_settings_test` and `dictation_test` use the new tile. `flutter test test/app test/features/audio`
  451 passed; `check_boundaries` 0 violations.
- T3 done (832b6de): `ScreenHint` on every family screen (ids: `home`, `createStory`, `oneTap`, `scan.pick`/`scan.adjust`/
  `scan.done` by the scan's phase, `scan.adjust` also on the one-tap crop and `scan.done` on "Find the figures",
  `review`, `aiResults`, `findParts`, `library` as the lead of `library.<tab>` in `lib/app`'s library screen,
  `stageSetFromImage`, `stageSetEditor`, `maker`, `storyReview`, `storyEditor`, `tryOnStage`, `record`); the arrow
  `drawings → audio` in `architecture-rules.json`, the level-1 diagram and `CLAUDE.md`. Decisions: (6) the tab hints
  live in the shell's library screen, which owns the tabs, not in the tab bodies; (7) on the review, the stage set
  editor and "stage set from an image" the button follows the title (`roomyTitle(trailing:)`, `lib/core`; the row
  ends without its padding, 56 high at least): their actions already filled a phone's bar (an overflow of 2.9 dp and a
  title shrunk below the 2.0-text-scale check otherwise); (8) integration tests stay quiet through
  `integration_test/support/quiet_hints.dart`. Widget tests per screen check the button; `test/core/widgets/roomy_title_test.dart`.
  Affected tests (review, stage sets, core, ai_scan) passed.
- T4 done (432d585): `integration_test/screen_hints_test.dart` (fresh memory, a recording fake voice, on-device fake
  dictation; English: home, scan, back stops, again, button, off + play all again, on again, chooser, writer, the
  microphone stops the writer's hint; German: home and scan). Locally on own Android 34 emulator clones (Pixel 7 phone,
  Pixel Tablet): `screen_hints_test`, `voice_settings_test` and `dictation_test` passed on both; the first German run
  failed on `pageBack` (it looks for the English tooltip), fixed with the app bar's `BackButton`.
- T5 docs done (e0117aa): ADR-0019 amendment, `audio.md` "Spoken hints (part `hints`)" and the voices/dictation
  texts, architecture §5 rows and glossary, `drawings`/`stories`/`editor`/`theater` pages, `TASKS.md` ticked,
  `docs/log.md`; OKF validator conformant (2 tolerated warnings, as before).
- `/code-review` medium (on e0117aa): 4 findings. Fixed (f96c614): (a) the button spoke into an open dictation or
  recording: `play` now refuses while dictation, a recording or a show holds the focus; (b) one `VoiceUnavailable`
  (e.g. a cold engine's timeout) silenced hints for the run: the button stays tappable with a muted speaker and
  "Hints can't be spoken on this device", a tap retries, a spoken hint clears it (revises decision 5); (c) a hint whose
  voice failed was marked heard: lines count as heard once spoken or stopped, not on failure. Not confirmed: (d) a
  hint's stop silencing the theater's first line through the shared own voice: the stop reaches `NeuralVoice` (its
  generation and stop signal) synchronously in the theater's claim, and the playback's stop goes down the same
  platform channel before any later play, so it can't land after the show's first line; with (a) no hint starts
  during a show.
- Local gates on f96c614 (2026-12-21): `dart format` clean, `flutter analyze` clean, `flutter test` +3108 ~12 (all
  passed), `check_boundaries` 0 violations, `check_spdx` 0, `check_licenses.sh` passed, `fetch_assets.py --check`
  20 verified; `screen_hints_test` again on both emulators after the review fixes: passed. Emulator clones deleted.
  Intent: push `feat/screen-hints` (upstream `origin`) and open the PR; no merge (the coordinator merges after CI).
- Pushed `feat/screen-hints` (head 3f7134d); PR #154 https://github.com/AlSherif/kritzel-theater/pull/154 (body from
  `pr-summary` with head-commit links and every hint text in both languages). Runs on 3f7134d: CI 50705782521,
  Platform 50705782467, CLA 50705782470 (passed). Not merged: the coordinator watches CI and resumes for the merge and
  the close-out (next branch `feat/story-types-b-c`). This notes commit stays local.
- Done: PR #154 merged into main as 79d7521 (head 3f7134d, CI green); branch deleted locally and on GitHub, `main`
  pulled; the next plan's branch `feat/story-types-b-c` carries these notes. Not to be resumed.
