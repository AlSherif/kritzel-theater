---
type: Plan
title: "M5 · Single plan · Pause the player"
description: "A big pause and go-on control on the theater's frame: the show holds in step (the timeline runner, every voice, the recorded lines, the stage's visuals and the caption pages) and goes on where it stopped; the app pauses the show by itself when it leaves the screen (background, a call). The voices' ports gain pause and resume: the app's own voices and recordings pause truly (audioplayers), the device's text-to-speech pauses at a word on iOS and goes on from the current word on Android 8+ (from the line's start on older engines). No skip, no new sound."
approval: 'pre-approved by the owner 2026-12-31: "plan a pause function soon for the player", then "okay for now let opus plan the pause function and implement that right away"'
tags: [plan, theater, audio, player, pause, accessibility, webstage, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-31T12:00:00Z }
contract_version: 3
plan_id: player-pause
milestone: M5
batch: "Single plan"
revision: 1
mode: detailed
baseline: 03d020d1
---
# M5 · Single plan · Pause the player

Ticket: none. `TASKS.md`, "Alongside M4" list: "Player pause/resume (TTS pause support differs per platform)".

**Written and executed on Opus** by the owner's exception (2026-12-31) to the rule that a session on Fable writes every
plan (CLAUDE.md, "Who writes and who executes a plan"). The plan is technical (ports, adapters, the runner, the
screen's state); its only look artefact is the `pause` icon's common form, two filled bars in the grammar of the
existing `play` glyph (Decision 9), which the owner may have redrawn on Fable.

Mode **detailed**: three ports gain methods (`StagePort`, `VoiceSource`, `AudioPlayback`), platform behaviour differs
per engine, and the screen gains app-lifecycle handling.

## Outcome and scope
- **Outcome:** a child can stop the show with one big tap and start it again where it stopped; everything on the
  stage, every voice and every caption page holds together and goes on together. Leaving the app holds the show.
- **Acceptance:**
  - while a show plays, the frame carries a pause mark (top right, opposite the close mark, at least 56 × 56 points,
    the frame's mark component from plan 13's `StageDress`); tapping it holds the show;
  - a held show: no stage time passes (`StageClock.played` stays), no step starts, the voice and the recorded line
    are silent, the caption page on screen stays; the stage is dimmed by a veil under the captions with a big
    primary "Go on" ("Weiter") in its middle; the frame mark shows "play"; the frame's marks don't fade;
  - "Go on", the frame's play mark, a tap anywhere on the veil, the space bar or the media play/pause key resume;
    the show goes on from where it was (own voice and recordings: from the same moment; device voice: see
    Decision 4) and reaches its end as before;
  - the app leaving the foreground (`AppLifecycleState` other than `resumed`: background, a call, the app switcher)
    holds the show; coming back it stays held until the family goes on;
  - closing a held show leaves at once, silent; there is no pause mark at a show's end;
  - screen reader: the mark is a button labelled "Pause" / "Go on" ("Pause" / "Weiter"); reduce motion shows and
    hides the veil without a fade;
  - the web stage builds and its checks pass; its browser voice pauses with `speechSynthesis.pause()`.
- **Non-goals:** skip or step back (a follow-up, Decision 7); pausing on an audio interruption that leaves the app in
  the foreground (another app's sound, an alarm: a follow-up, Decision 6); a pause sound (Decision 10); a pause
  inside the stage settings' preview or "Try on stage"'s static preview (no runner plays there); music and sound
  effects (none exist yet; their future players will take the same `AudioPlayback` pause).

## Repository and architecture
Facts (read at the baseline and on `feat/design-settings-theater` at `dc60d30c`):
- `lib/features/theater/stage/domain/timeline_runner.dart`: the runner has no timers; every wait goes through
  `StagePort` (the Flame stage's clock), lines through `VoiceSource.speak`, recorded lines through
  `AudioPlayback.play`. `cancel()` ends it through `_cancelSignal`.
- `TheaterGame` (`stage/presentation/theater_game.dart`) implements `StagePort`; all visuals (scene changes, travel,
  figure motion, mouths, effects, lights, weather, particles, the scene image wait) run on its `update`
  (`StageClock`), so `pauseEngine()` freezes all of them. It already pauses the engine for tests
  (`pauseWhen`, probe `resume()` → `resumeEngine()`). Flame's `pauseWhenBackgrounded` (default true) resumes the
  engine on `resumed` when it paused it itself.
- Only `TheaterScreen` runs a `TimelineRunner` (the app's sample show, `performance`'s story and stage set plays,
  the web stage): one place for the control.
- Voices: `RoutingVoice` → `NeuralVoice` (renders, then `AudioPlayback.play`) or `FlutterTtsVoice`
  (`flutter_tts` 4.2.5). Clips: `DevicePlayback` → `AudioPlayerPlayback` (`audioplayers` 6.8.1), with a wall-clock
  `Timer` for a clip's trim end and its grace, and `_endsNotBefore` (a `DateTime`).
- `flutter_tts` 4.2.5, read in its sources: **iOS** `pause` = `AVSpeechSynthesizer.pauseSpeaking(at: .word)`; the
  pending `speak` result is left unanswered; the next `speak` call on a paused synthesizer calls
  `continueSpeaking()` and answers at the utterance's end. **Android** `pause` stops the engine, answers the
  pending `speak` with 0 and keeps the text from the last `onRangeStart` (Android 8+, engines that report ranges);
  the next `speak` with the same text speaks that remainder (from the current word), otherwise the whole line.
- Plan 13 (`feat/design-settings-theater`, not merged at the baseline) rebuilds the frame: `StageDress` port
  (`stage/presentation/stage_dress.dart`, `StageMark { close, replay, turnDevice }`, `frameMark`, `endAction`),
  `lib/app/stage_dress.dart` (`LookStageDress`, `KIcons`), marks that fade 3 s after the last touch
  (`_marksShown`, `_marksTimer`), and `CaptionOverlay` turning a long line's pages with a wall-clock `Timer`
  (`_turn`, `pageTimes`). The frame's control is built on that code after its merge.
- Icons: `assets/themes/icons/common.json` has `play` (`f1s0 M16 10 L38 24 L16 38 Z`) but no `pause`; the
  audience forms hold only the look check's twenty ids; `KIcons` in
  `lib/features/themes/components/domain/icon_id.dart`.

Settled design:
- **The runner owns the pause** (use-case rule): `TimelineRunner.pause()`, `resume()`, `bool get paused`. Pause:
  ignored after the end or a cancel and when already paused; sets a gate, then `stage.pause()`, `voice.pause()`,
  `playback?.pause()`. Resume: the reverse, then opens the gate. Every port call of the runner (`beginScene`,
  `open`, `scroll`, `close`, each step) first waits at the gate (through `_guard`, so a cancel ends the wait). A
  pause before `play` holds the show before its first port call. `cancel()` works while paused (the voice's and the
  player's `stop` clear their pause).
- **Ports** (doc comments carry the contract):
  ```dart
  // StagePort (theater/stage/domain/stage_port.dart)
  void pause();   // the stage's clock stops: no visual moves, no wait passes
  void resume();
  // VoiceSource (audio/voices/domain/voice_source.dart)
  Future<void> pause();  // holds the current line, and a line asked for meanwhile, until resume;
                         // a source that can't hold a line ends it and speaks it again on resume
                         // (from where its engine can, at worst its beginning); never throws
  Future<void> resume();
  // AudioPlayback (audio/playback/domain/audio_playback.dart)
  Future<void> pause();  // holds the current clip where it is, and a clip asked for meanwhile
  Future<void> resume();
  ```
  A pending `speak` / `play` does not complete because of a pause; `stop` while paused ends it as before.
- **`TheaterGame`**: `pause()` sets `_showPaused` and `pauseEngine()`; `resume()` clears it and `resumeEngine()`;
  an override of `resumeEngine` keeps the engine paused while `_showPaused` (so the probe's test resume can't undo
  a family's pause). `TheaterScreen` sets `pauseWhenBackgrounded = false`: the show's pause takes over.
- **Wall-clock timers become pausable**: a small technical helper `lib/core/pausable_timer.dart`
  (`PausableTimer(Duration, void Function())`, `pause()`, `resume()`, `cancel()`, `remaining`), pure `dart:async`.
  Used by `AudioPlayerPlayback` (trim end and grace; `_endsNotBefore` shifts by the time held), `NeuralVoice`
  (`renderLimit` doesn't run out while held) and, after plan 13, `CaptionOverlay`'s page turn.
- **Adapters**:
  - `AudioPlayerPlayback`: `pause()` → `player.pause()` and the timer held; `resume()` → `player.resume()`; a `play`
    while paused waits for resume (or stop) before starting.
  - `NeuralVoice`: `pause()`/`resume()` forward to its `AudioPlayback` and hold `renderLimit`; a clip rendered while
    paused starts on resume (the player's gate).
  - `FlutterTtsVoice`: keeps the line being spoken (`_lineText`). `pause()`: marks paused, bumps a speak token (so
    Android's answer 0 to the paused `speak` is ignored, not an error), calls `_tts.pause()`. `resume()`: if the
    line is still open, `_tts.speak(sameText)` with a new token and the line completes on that answer (iOS
    continues, Android speaks the remainder). A `speak` while paused prepares, then waits for resume.
  - `RoutingVoice`: forwards both to the own voice and the system voice; a `speak` routes as before.
  - `DevicePlayback`: forwards to `AudioPlayerPlayback`.
  - Web stage: `SpeechEngine` gains `pause()`/`resume()` (`speechSynthesis.pause()` / `resume()` in
    `browser_page.dart`); `BrowserVoice` forwards; `SilentPlayback` does nothing.
- **Screen** (`TheaterScreen`, on plan 13's code): state `_paused`; `_pause()` / `_goOn()` call the runner and
  `setState`; an `AppLifecycleListener` pauses on any state but `resumed`; a pause requested before the runner
  exists is applied when `_play` creates it. The frame gets the pause/play mark top right (`StageMark.pause`,
  `StageMark.play`, new values; `LookStageDress` maps them to `KIcons.pause` / `KIcons.play`, `PlainStageDress` to
  `Icons.pause` / `Icons.play_arrow`); while paused the marks stay (no fade) and a veil (black at 35 %) lies over
  the stage under the captions with `dress.endAction(primary: true, label: "Go on", mark: StageMark.play)` in its
  middle; the veil's tap goes on. `CallbackShortcuts` for space and `mediaPlayPause` inside a focused `Focus`.
  `CaptionOverlay` gets `ValueListenable<bool> paused` and holds its page timer. The probe gains `bool get
  showPaused` (tests).

```mermaid
flowchart LR
  subgraph theater["theater · stage"]
    screen["TheaterScreen<br/>(changed: pause mark, veil, lifecycle)"]
    runner["TimelineRunner<br/>(changed: pause, resume, gate)"]
    game["TheaterGame : StagePort<br/>(changed: pause, resume)"]
    captions["CaptionOverlay<br/>(changed: page timer held)"]
    dress["StageDress<br/>(changed: StageMark.pause, .play)"]
  end
  subgraph audio["audio (ports in audio_model.dart)"]
    vs["VoiceSource<br/>(changed: pause, resume)"]
    ap["AudioPlayback<br/>(changed: pause, resume)"]
    tts["FlutterTtsVoice (changed)"]
    neural["NeuralVoice / RoutingVoice (changed)"]
    aplay["AudioPlayerPlayback (changed)"]
  end
  core["lib/core/pausable_timer.dart (new)"]
  screen --> runner
  screen --> captions
  screen --> dress
  runner --> game
  runner --> vs
  runner --> ap
  vs -.-> tts
  vs -.-> neural
  neural --> ap
  ap -.-> aplay
  aplay --> core
  neural --> core
  captions --> core
```

## Decisions
Pre-approved by the owner; each settled here with its reason.

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | Control | One pause/play mark on the frame, top right; while paused a big "Go on" in the stage's middle and a veil whose tap goes on | A corner mark is where families look for it and far from the close mark (no accidental close); the big middle button is the child's target. |
| 2 | Tap the stage to pause | No: a tap shows the frame's marks (plan 13); only the mark pauses | Children touch the stage all the time; a tap-to-pause would stop shows by accident. Going on by a tap on the veil is harmless. |
| 3 | Who orchestrates | `TimelineRunner.pause/resume` with a gate before every port call; the stage, voice and player ports each hold themselves | The runner is the show's use case (domain, ports in); a pause in the screen alone would leave a step starting while held. |
| 4 | Device voice | iOS: true pause at a word, continue. Android 8+: goes on from the current word (the plugin's remainder); older engines or engines without ranges: the line again from its start. Web: `speechSynthesis.pause/resume` | What `flutter_tts` 4.2.5 offers per platform (its sources); no plugin change, no new dependency. |
| 5 | Port shape | `pause()`/`resume()` on `VoiceSource`, `AudioPlayback` and `StagePort`, every fake updated | One explicit contract; an optional "pausable" side interface with a stop-and-repeat fallback would hide per-voice behaviour in the runner. Adding methods breaks only in-repo implementers (all updated; batch rules: interfaces are the session's to decide). No ADR: it extends the ports of ADR-0021/ADR-0040 without changing their direction. |
| 6 | Background, a call | Any lifecycle state but `resumed` holds the show; coming back stays held | A show must never talk on behind a call or come back mid-line unasked. Android multi-window losing focus also holds it (accepted). Audio interruptions without a lifecycle change: follow-up in `TASKS.md`. |
| 7 | Skip / step back | Not in this plan; a follow-up in `TASKS.md` | The owner asked for pause; skipping needs the runner to jump scenes with the stage's state (lights, figures) rebuilt, a plan of its own. |
| 8 | Marks while paused | They stay, no fade; the pause mark is hidden at a show's end and shown from the show's start | A child must find "go on"; at the end "Play again" is the way. |
| 9 | Pause icon | `pause` in `common.json` only, two filled bars `f1s0`, like `play`; `KIcons.pause` | `play`, `replay` and `close` have only the common form; drawn on Opus in the glyph's own grammar, no new look decision. |
| 10 | Sound on pause | None built | No new UI sound without the owner (memory "UI sounds realistic"); proposed in the PR as a question. |
| 11 | Keyboard | Space and the media play/pause key toggle | Tablets with keyboards and the web stage get it for a few lines. |
| 12 | Wall-clock timers | `lib/core/pausable_timer.dart` | A technical helper without business rules, used by `audio` data and `theater` presentation; domain code needs no timer. |
| 13 | Web stage | Same screen, so the same mark; `SpeechEngine.pause/resume` | Keeps the web stage compiling and its show in step. |

## Tasks
Worktree `/Users/patric.sherif/private/development/kritzel-theater-pause`, branch `feat/player-pause` from
`origin/main`. T1–T5 don't touch plan 13's files beyond the runner; T6 waits for plan 13's merge
(`GH_CONFIG_DIR="$HOME/.config/gh-private" gh pr list -R AlSherif/kritzel-theater --head feat/design-settings-theater --state all`),
then merges `origin/main` in.

### T1 — `PausableTimer`
- Paths: `lib/core/pausable_timer.dart` (new), `test/core/pausable_timer_test.dart` (new).
- Behavior: fires once after its duration of running time; `pause` holds, `resume` goes on with the rest; `cancel`;
  idempotent calls. Tests with `fake_async`.
- Check: `flutter test test/core/pausable_timer_test.dart`.

### T2 — Audio ports and adapters
- Paths: `lib/features/audio/voices/domain/voice_source.dart`, `lib/features/audio/playback/domain/audio_playback.dart`,
  `lib/features/audio/voices/data/{flutter_tts_voice,neural_voice,routing_voice}.dart`,
  `lib/features/audio/playback/data/audio_player_playback.dart`, `lib/features/audio/playback/presentation/device_playback.dart`,
  every `VoiceSource`/`AudioPlayback` implementer in `test/`, `integration_test/` and `lib/` (found with
  `grep -rln "implements[^{]*\(VoiceSource\|AudioPlayback\)"`), and tests in `test/features/audio/voices/`
  (`flutter_tts_voice_test.dart`: pause/resume on a fake `FlutterTts` for an iOS-like answer (none on pause) and an
  Android-like answer (0 on pause), a speak while paused, stop while paused; `neural_voice_test.dart`,
  `routing_voice_test.dart`: forwarding, the render limit held).
- Check: `flutter test test/features/audio`.

### T3 — Runner and stage
- Paths: `lib/features/theater/stage/domain/{timeline_runner,stage_port}.dart`,
  `lib/features/theater/stage/presentation/theater_game.dart`, `test/features/theater/stage/theater_fakes.dart`,
  new `test/features/theater/stage/timeline_runner_pause_test.dart` (pause holds the next step and calls the
  three ports once; resume releases; idempotent; pause before play; cancel while paused ends `play`; pause after the
  end is ignored; a recorded line and a voiceless line held), a `TheaterGame` test (pause stops `played`; the test
  resume can't undo it).
- Check: `flutter test test/features/theater`.

### T4 — Web stage
- Paths: `webplayer/webstage/lib/src/{page_port,browser_page,browser_voice,web_wiring}.dart`,
  `webplayer/webstage/test/{fake_page,browser_voice_test}.dart`.
- Check: `cd webplayer/webstage && flutter analyze && flutter test`.

### T5 — Pause icon and strings
- Paths: `assets/themes/icons/common.json` (`pause`), `lib/features/themes/components/domain/icon_id.dart`
  (`KIcons.pause`, in its tier-2 list if there is one), tests that count or list the ids;
  `lib/core/l10n/app_{en,de}.arb`: `theaterPause` "Pause"/"Pause", `theaterGoOn` "Go on"/"Weiter".
- Check: `flutter test test/features/themes`.

### T6 — The frame's control (after plan 13's merge)
- Paths: `lib/features/theater/stage/presentation/{theater_screen,stage_dress,caption_overlay,theater_probe}.dart`,
  `lib/app/stage_dress.dart`, new `test/features/theater/stage/theater_screen_pause_test.dart` (phone 844 × 390 and
  390 × 844, tablet 1180 × 820 and 820 × 1180: the mark's size and place, pause/go-on through the mark, the big
  button, the veil and the space key, lifecycle `paused` → held and stays held on `resumed`, marks don't fade while
  held, no mark at the end, semantics labels in en and de, reduce motion), a caption page held test.
- Check: `flutter test test/features/theater test/app`.

### T7 — Integration test
- Path: `integration_test/player_pause_test.dart` (new): from the home's sample show; at the first caption tap the
  pause mark; for 3 s `played` doesn't move and the caption stays; screenshots `pause-paused` and (after go on)
  `pause-playing`; a lifecycle `paused`/`resumed` round holds; "Go on" resumes and the show reaches "Play again".
  Played once with the voice the device routes to, reported (`RoutingVoice.onRoute`) in the summary.
- Check: on local Android emulators (phone, tablet) and iOS simulators (iPhone, iPad), see Verification.

### T8 — Docs and follow-ups
- Paths: `docs/modules/theater.md` (runner, screen, the stage port), `docs/modules/audio.md` (the ports' pause),
  `docs/log.md`, `TASKS.md` (the task line ticked with the plan link; follow-ups: skip and step back; pause on an
  audio interruption in the foreground), this plan's execution notes.
- Check: the OKF validator (5 known warnings), `document-with-okf` impact check.

Stop if: plan 13 changes the frame in a way that leaves no place for a corner mark (then ask a Fable session for the
placement); a port change would need a new module dependency.

## Verification
Local gates in the worktree (CLAUDE.md "Build & test"): `dart format --output=none --set-exit-if-changed lib test
integration_test test_driver`, `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`,
`python3 scripts/check_spdx.py`, the web stage's `flutter analyze && flutter test`, the OKF validator;
`scripts/check_licenses.sh` only if packages change (none planned). `/code-review` at medium on the branch, confirmed
findings fixed.

Device runs: own Android AVDs (phone and tablet, cold boot, animations off, `.github/scripts/android_settle.sh`,
`--flavor play`): `player_pause_test.dart`, `sample_show_test.dart`, `voice_test.dart`, `speaker_cues_test.dart`,
`mouths_test.dart`; iOS: `player_pause_test.dart` on the iPhone and iPad picked by
`.github/scripts/pick_simulator.py`. The PR changes `integration_test/`, so CI runs its Android emulator tests
without a label. Deferred: the owner's ear on a real phone (does the device
voice go on from the word on his Android phone and his iPhone).

## Authority
Edits to the paths above and adjacent tests, fixtures and generated files; the checks above. VCS: the worktree and
branch above, commits, push, one PR (not merged). No new dependency, no money, no repo settings. Blocking questions:
none.

## Review
Revision 1 — self-reviewed; pre-approved by the owner (see `approval`).

## Execution notes (nonbinding)
- 2026-12-31: started in `../kritzel-theater-pause` on `feat/player-pause` from `03d020d1`; no prior changes in planned files.
- 2026-12-31 (WIP, paused for the owner's tool update): written but NOT yet compiled or tested: T1 (`lib/core/pausable_timer.dart` + test), T2 (ports `VoiceSource`/`AudioPlayback` pause/resume; `AudioPlayerPlayback`, `DevicePlayback`, `NeuralVoice`, `RoutingVoice`, `FlutterTtsVoice`; every test/integration fake got pause/resume), T3 (`StagePort.pause/resume`, `TimelineRunner.pause/resume/paused` with the `_ready()` gate, `TheaterGame.pause/resume` + `resumeEngine` override, `FakeStage`, new `test/features/theater/stage/timeline_runner_pause_test.dart`), T4 (web stage `SpeechEngine.pause/resume`, `BrowserVoice`, `SilentPlayback`, fakes, a test), T5 partly (`pause` in `assets/themes/icons/common.json`, `KIcons.pause`; NOT yet in `KIcons.all`, no strings yet). Next: add `pause` to `KIcons.all` (after `close`), strings `theaterPause`/`theaterGoOn` in both arb files, then `flutter test test/core test/features/audio test/features/theater` and the web stage checks, fixing compile errors; tests in T2 for the TTS pause still to write. The first `flutter test` in this worktree was stopped mid-way while building OpenCV: if a native build fails, delete `.dart_tool/hooks_runner` and run again. Goldens: adding `pause` to `KIcons.all` changes `comp_icons_common_*`; regenerate with `goldens.yml` on the branch after plan 13's merge. T6 waits for plan 13's PR.
- 2026-12-31 (resumed): T1–T5 done and checked: `flutter analyze` clean, full `flutter test` passed (6349, 277 skipped goldens off Linux), theater and app tests again after moving the stage's pause into `StageClock` (`theater_game.dart` stays at 1,239 lines, under its mark of 1,250), the boundary check (0 violations; `stories/writing` past its mark as on `main`), SPDX, the web stage's analyze and tests (25 passed; its git-ignored copied assets and shaders put in place locally first). Adjustments: the show's pause lives in the `StageClock` mixin, not in `TheaterGame` (size mark); the web stage's speech limit restarts on resume instead of using `PausableTimer` (the web stage may import only the stage entry, the model entries and `core/l10n`); `flutter_tts`: an engine that answers 0 to `pause` is stopped so resume speaks the line once from its start. Docs: `docs/modules/theater.md` (runner pause), `docs/modules/audio.md` (section "Pause"). Commits `631ea489`..`7203b15e`. Next: T6 after plan 13's PR merges (none yet), then T7, T8, goldens via `goldens.yml`.
- 2026-12-31 (T6, T7): merged plan 13's pushed head `349da6a4` (PR #311, not yet merged then; its local-only `fb9f62c9` left out); T6 done (`ebaae348`): the pause mark top right through the dress (`StageMark.pause`/`play`), the veil with the big "Go on" (`show_pause.dart`), space and media keys, the caption page held, the pause when the app is hidden (`548fbb4b`). Adjustments: the show holds on `onHide`, not on every non-`resumed` state (Decision 6): Android passes through `inactive` when the theater turns the screen to landscape, which held every show at its start on the emulator; the `GameWidget` takes no focus (`autofocus: false`), else it swallows the space bar. `lib/features/theater/stage` is at 9,249+ lines, past its mark of 9,000; the named next cut: `captions` (the caption overlay and its layout as their own part). T7: `integration_test/player_pause_test.dart` (the device test takes its screenshots while pumping frames: Android captures the next frame, and a held stage asks for none; no pump while the app is hidden: it draws no frames).
- 2026-12-31 (`/code-review` at medium, six findings, all confirmed and fixed): (1) the web stage's speech limit kept running through a pause and gave the voice up after a long one: the pause cancels it now (`_BrowserSpeech._limit`); (2) the space bar was taken from a focused control (and at the end): `PauseKeys` handles space only while its own node has the focus and only while a show plays or is held; (3, 4, 6) the device voice no longer uses flutter_tts' pause: it stops the engine and speaks the rest from the last reported word (Decision 4 adjusted: iOS goes on from the current word too, instead of a true pause; a quick pause and resume, a pause as the line ends and a second pause before the rest reported a word all work now); (5) a pause in the moment between the show's end and its end screen no longer leaves the screen held (`_pause` checks that the runner holds). Next: the tablet and iOS runs, the full gates.
- 2026-12-31 (device runs): Android phone (own AVD, API 34, cold boot, animations off, settled): player_pause, sample_show, voice, speaker_cues and mouths passed (before the review's fixes); Android tablet: all five passed (after them). iPhone simulator: the iOS simulator answers 1 to a speak that `stop` cancelled (after the stop's own answer), which ended the held line; fixed by ignoring the stopped speak's answers once the stop has answered (`05d77edf` follow-up); then passed.
- 2026-12-31 (owner): the owner confirmed the pause decisions ("as recommended", recorded in `FIRST_DRAFT.md` on `main`): the mark top right and a big "Go on", no pause on a stage tap, leaving the app or a call holds the show and it stays held, no pause sound (the `TASKS.md` question dropped), no skipping for now. Merged `origin/main` at `44dcfe36` (PR #311 merged, with #306, #310, #312), no conflicts. Size: `lib/features/theater/stage` 9,279 lines on `main` at `44dcfe36`, 9,579 with this plan (+300; mark 9,000; the named next cut: `captions`, the caption overlay and its layout as a part of their own).
- 2026-12-31 (gates after the merge): format, analyze, the boundary check (0 violations; past their marks: `theater/stage` as above, `stories/writing` and `theater/lighting` as on `main`), SPDX, the OKF validator (5 known warnings), the web stage's analyze and tests (25), the full `flutter test` before the merge (6,539 passed, 301 skipped goldens off Linux; two writer tests failed only because the merge landed mid-run) and after it the affected suites (writing, theater, audio, themes, app, architecture, core: 2,805 passed). Intent: push `feat/player-pause` and open the PR.
- 2026-12-31 (pushed, PR): pushed `feat/player-pause`, PR #317 (https://github.com/AlSherif/kritzel-theater/pull/317). The goldens from its `Goldens` run 53025970726 are committed (`7186867d`, the four `comp_icons_common_*`; `screen_one_tap_players_kids_*` rewritten with small differences by the same run, not committed: they pass on CI and this plan doesn't touch that screen). The first CI run 53025970805 failed only on those four goldens. `main` moved to `403acf23` (part `scene_look`), so the PR conflicted (only `docs/log.md`, both entries kept); merged, theater, app and architecture tests passed, head `f0fa2c74`. Runs on the head: CI 53029352560, Platform 53029352621, Goldens 53029352573. Not merged: waits for CI and the owner.
- Done: PR #317 merged on 2026-12-31 (`c66da1cf`). Open: the owner's check on a real phone and tablet, and the follow-ups in `TASKS.md`. Not to be resumed.
