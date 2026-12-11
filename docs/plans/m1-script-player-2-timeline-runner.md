---
type: Plan
title: "M1 · Script + player · 2/4 · Timeline runner synced to text-to-speech in theater"
description: Pure timeline runner in theater/domain that plays a ValidScript through a StagePort and a VoiceSource port (next step only after the line is spoken), plus the flutter_tts voice adapter in theater/data.
tags: [plan, theater, timeline-runner, tts, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T16:00:00Z }
contract_version: 3
plan_id: timeline-runner
milestone: M1
batch: "Script + player"
revision: 1
mode: detailed
baseline: d031f1eb43c75aca689cad48609377511d67b181
---
# M1 · Script + player · 2/4 · Timeline runner synced to text-to-speech in theater

Ticket: none (the project uses no ticket system). TASKS.md, M1: "Timeline runner synced to `flutter_tts` (unit tests
with a fake TTS)". Batch plan 2 of 4 (owner-approved batch "rest of M1", 2026-12-08; after
[platform-ci](m1-script-player-1-platform-ci.md), then [flame-player](m1-script-player-3-flame-player.md), then [player-scenery](m1-script-player-4-player-scenery.md)); the
platform workflow from platform-ci is on `main` when this starts (baseline is then that `main`). Executed under the CLAUDE.md
"Batch pipeline" rule. Mode **detailed**: it adds a dependency, defines the ports the Flame stage (flame-player) implements,
and fixes the playing semantics every later player feature builds on.

## Outcome and scope
- **Outcome:** `theater/domain` has a `TimelineRunner` that plays a `ValidScript` in the order `story_script`
  documents (per scene: transition → travel with its `during` steps → timeline), through two ports: `StagePort`
  (all visuals and stage-clock waits) and `VoiceSource` (speaking a line). A line's next step starts only when the line
  has been spoken (theater invariant). `theater/data` has the `flutter_tts` adapter of `VoiceSource`.
- **Acceptance:** unit tests with a fake stage and a fake voice prove ordering, line sync, `together` and travel
  concurrency, the voice fallback and cancelling; all project gates pass.
- **Non-goals:** no Flame code, no widgets, no public screen (flame-player); no pause/resume (added to TASKS.md, M5); no
  recorded-line playback (`SayStep.recording` is ignored: later voice source); no change to `story_script`.

## Repository and architecture
- `lib/features/theater/` is empty today (barrel with doc comment; `.gitkeep` in `domain/`, `data/`, `presentation/`).
  Allowed dependency `theater → story_script` exists (barrel `lib/features/story_script/story_script.dart`).
- Layer rules: `domain/` pure Dart (`architecture-rules.json` forbids `flutter`, `flutter_tts`, `flame`, `dart:ui`,
  `dart:io` there); `data/` private, never exported. Tests may import `theater/domain/...` and `theater/data/...`
  directly.
- Script semantics to follow (code is authoritative): `lib/features/story_script/domain/story_script.dart` (`Scene`
  doc: transition → travel → timeline), `backdrop.dart` (`Travel`: ends when both scroll and `during` steps ended;
  `Pan` carry-over is the stage's job), `timeline_step.dart` (`TogetherStep`: children start together, group ends when
  all ended; a role may speak offstage). Line-length formula: `script_length.dart` `_lineLength` (private; the runner
  repeats it, see Decisions).
- Android manifest `android/app/src/main/AndroidManifest.xml` has a `<queries>` block (PROCESS_TEXT only).

### Domain (`lib/features/theater/domain/`, new files; binding signatures)
```dart
// voice_source.dart
/// Speaks lines. Completes when the line has been spoken; throws VoiceUnavailable when it can't speak at all.
abstract interface class VoiceSource {
  Future<void> speak(String text, {required String language, required double pitch, required double speed});
  Future<void> stop();   // ends the current line at once; a pending speak() completes normally
}
final class VoiceUnavailable implements Exception { const VoiceUnavailable(this.reason); final String reason; }

// stage_port.dart
/// The visual stage. Every Future completes when the visual has ended (on the stage clock).
abstract interface class StagePort {
  Future<void> beginScene(int index, Scene scene);   // performs scene.transition into the scene: backdrop, onStage
  Future<void> scroll(Travel travel);                 // the travel's scroll only
  Future<void> animate(TimelineStep step);            // EnterStep, ExitStep, MoveStep, GestureStep only
  Future<void> wait(Duration duration);               // stage-clock wait (WaitStep, voice fallback)
  void showCaption(Caption caption);
  void clearCaption();
}
final class Caption { const Caption({required this.speakerName, required this.text}); final String? speakerName; /* null = narrator */ final String text; }

// timeline_runner.dart
class TimelineRunner {
  TimelineRunner({required StagePort stage, required VoiceSource voice, required String language});
  Future<void> play(ValidScript script);   // completes after the last step, or early after cancel()
  void cancel();                           // stops the voice; no further port calls; play() completes normally
}
```
Runner semantics (binding):
- Scenes in order: `await stage.beginScene(i, scene)`; if `scene.travel != null`:
  `await Future.wait([stage.scroll(travel), steps(travel.during)])`; then `await steps(scene.timeline)`.
- Steps one after another. `SayStep`: `showCaption(Caption(speakerName: role name or null, text))`, then
  `await voice.speak(text, language, pitch, speed)` with the speaker's `Voice` (narrator: `Voice.standard`; role: its
  cast member's voice), then `clearCaption()`. `WaitStep`: `stage.wait`. `TogetherStep`: `Future.wait` of its children
  (each child run like a top-level step). Every other step: `stage.animate(step)`.
- **Voice fallback:** if `speak` throws (any exception), the runner waits the line's estimated length on the stage
  clock instead (words × 60 s / (`ScriptLimits.wordsPerMinute` × speed), same formula as `script_length.dart`) and
  uses the fallback for all further lines of this run, so captions still play without a voice.
- **Cancel:** sets a flag checked after every await; calls `voice.stop()`; after cancel the runner makes no further
  port calls and `play` completes without error. `play` may be called once per runner.
- Errors from `StagePort` futures propagate out of `play` (stage bugs must surface in tests).

### Data (`lib/features/theater/data/flutter_tts_voice.dart`, new)
`FlutterTtsVoice implements VoiceSource` over `flutter_tts`: `awaitSpeakCompletion(true)`; per line set language
(BCP 47 from `language`; if `isLanguageAvailable` is false, throw `VoiceUnavailable`), pitch (`Voice.pitch`, plugin
range 0.5–2.0) and rate mapped so speed 1.0 = the platform's normal rate (verify the plugin's per-platform rate scale in
its source in `~/.pub-cache` and record the mapping in a comment); a speak result other than success throws
`VoiceUnavailable`. iOS: set the shared audio category to playback so the show is audible with the silent switch on.
Android: add the `android.intent.action.TTS_SERVICE` intent to the manifest's `<queries>` (needed on Android 11+).

### Diagram
```mermaid
sequenceDiagram
  participant R as TimelineRunner (new)
  participant S as StagePort (new port)
  participant V as VoiceSource (new port)
  Note over V: FlutterTtsVoice in theater/data (new)
  R->>S: beginScene(i, scene)
  S-->>R: transition done
  par travel
    R->>S: scroll(travel)
  and during steps
    R->>S: animate / showCaption
    R->>V: speak(line)
  end
  R->>S: showCaption(name, text)
  R->>V: speak(text, language, pitch, speed)
  V-->>R: spoken (or throws, then S.wait(estimate))
  R->>S: clearCaption()
  R->>S: animate(step) for enter, exit, move, gestures
```
All parts are new. No module, module dependency or external system changes (flutter_tts is an on-device plugin), so
the level-1 diagram is unchanged. This sequence is copied without markings into the theater module page in T4.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Plan split for the rest of M1 | 4 plans: platform CI, runner (this), Flame player with stage scaling and sample show, scenery | Platform tests first (owner rule); runner is pure and testable; the stage implements its port; scenery extends the stage | planner, batch approved by owner 2026-12-08 |
| Port name | `VoiceSource`, not `Voice` | `story_script` already exports `Voice` (voice settings) and `Speaker`; "voice source" is the term the architecture uses for TTS and recorded audio | planner |
| Timing through the stage | All waits go through `StagePort.wait` (stage clock) | Domain has no timers; tests run instantly; a later pause freezes one clock | planner |
| Runner covers all script semantics | Transitions and travel are port calls already now | flame-player can render them as cut/plain wait, player-scenery adds visuals without touching the runner | planner |
| Voice failure | Fall back to timed captions for the rest of the run | A device without the language or engine still plays the show with captions; no crash | planner |
| Line-length formula | Repeated in theater (one function), not exported from `story_script` | Avoids changing another module's public interface for three lines; both cite `ScriptLimits.wordsPerMinute` | planner |
| Pause | Not in v1 player; TASKS.md M5 gets "Player pause/resume (TTS pause support differs per platform)" | `flutter_tts` pause is platform-dependent; stop + replay is enough for the beta | planner |
| Dependency | `flutter_tts` (pub.dev, MIT expected), version as resolved | Named in the stack (FIRST_DRAFT, CLAUDE.md) | owner (stack), batch |

## Tasks
### T1 — Ports and runner
- Paths: `lib/features/theater/domain/voice_source.dart`, `stage_port.dart`, `timeline_runner.dart` (new, SPDX
  header); remove `lib/features/theater/domain/.gitkeep`.
- Behavior: as in *Domain*. Check: `flutter analyze` → no issues.

### T2 — flutter_tts adapter
- Run `flutter pub add flutter_tts`; check licences: `scripts/check_licenses.sh` must pass (stop per the batch rule if a
  licence is outside the allowlist); no existing dependency version may change (else stop).
- Paths: `pubspec.yaml`, `pubspec.lock`, `lib/features/theater/data/flutter_tts_voice.dart` (new), remove
  `lib/features/theater/data/.gitkeep`, `android/app/src/main/AndroidManifest.xml` (`TTS_SERVICE` query).
  `ios/Runner/` only if the plugin's docs require it (record in notes).
- Check: `flutter analyze` → no issues; `test/architecture/network_guard_test.dart` still passes.

### T3 — Tests
- Paths: `test/features/theater/timeline_runner_test.dart`, `test/features/theater/flutter_tts_voice_test.dart`, shared
  fakes in `test/features/theater/` (new).
- Runner (fake stage records calls in order; fake voice completes lines via `Completer`s the test controls):
  scene order and per-scene order transition → travel → timeline; the step after a line isn't started before the
  line completes; caption shown before speak and cleared after; narrator caption has `speakerName == null`, role caption
  the cast name; role voice pitch/speed passed through, narrator 1.0/1.0, language passed through; `together` starts
  all children before any completes and ends after the last; travel `during` steps start together with `scroll` and the
  timeline waits for both; a throwing voice → `stage.wait` with the estimated length, and later lines don't call the
  voice again; `cancel()` during a line stops the voice, no port call follows, `play` completes; a stage error
  propagates. Use `sampleScript()` from `test/features/story_script/sample_script.dart` for one end-to-end order test.
- Adapter: mock the plugin's method channel (`TestDefaultBinaryMessengerBinding`) and check it sets language, pitch
  and rate before `speak`, and maps an unavailable language or failed speak to `VoiceUnavailable`.
- Check: `flutter test test/features/theater` → all pass.

- On-device check: `integration_test/voice_test.dart` (new) creates `FlutterTtsVoice` and speaks one short English
  line on the simulator/emulator; it passes if `speak` completes or throws `VoiceUnavailable` (emulators may lack a
  TTS engine), and fails on any other exception or a hang (timeout 30 s). The outcome per device goes into the job
  summary. Runs in `platform.yml` on iOS and Android, phone and tablet.

### T4 — Docs and roadmap
- `docs/modules/theater.md`: public interface unchanged for now (screen arrives with flame-player); internal layout names the
  runner, `StagePort`, `VoiceSource`, `FlutterTtsVoice`; add a "Playing a script" section with the runner semantics
  and the sequence diagram (no markings); invariant "voice failure falls back to timed captions"; update `generated`.
- `docs/plans/index.md`: add this plan if not yet listed. `docs/log.md`: dated entry.
- `TASKS.md`: link this plan on the runner line and tick it; add under M5 "Player pause/resume".
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → conformant, no new warnings.

### T5 — Delivery (batch pipeline)
- Branch `feat/timeline-runner` from current `main` (the plan files and CLAUDE.md rules were committed by
  [platform-ci](m1-script-player-1-platform-ci.md)).
- Commits (Conventional Commits, attribution as the session requires): `build(deps): add flutter_tts`,
  `feat(theater): add timeline runner with stage and voice ports` (domain, data adapter, manifest, unit and
  integration tests),
  `docs: …` (T4), and a final execution-notes commit.
- Then the CLAUDE.md batch pipeline: all *Verification* gates, `/code-review` at medium effort on the branch (fix
  confirmed findings, list unfixed ones in the PR), push, one PR to `main` (`GH_CONFIG_DIR="$HOME/.config/gh-private"`;
  `gh api user --jq .login` must print `AlSherif`; description via `pr-summary` plus a "Decisions and answered
  questions" section and the voice-test outcome per device), wait for `ci.yml` **and** `platform.yml` to be green
  (`gh pr checks <n> --watch`), merge with a merge commit
  (`gh pr merge <n> --merge --match-head-commit <sha>`) only when CI is green, then `git switch main`,
  `git pull --ff-only`, `git branch -d feat/timeline-runner`, `git fetch --prune`.

## Verification
Repository root, Flutter on PATH (CLAUDE.local.md):
```bash
dart format --output=none --set-exit-if-changed lib test   # exit 0
flutter analyze                                            # No issues found
flutter test                                               # all pass, network guard included
python3 scripts/check_boundaries.py                        # 0 violations
python3 scripts/check_spdx.py                              # 0 files without header
scripts/check_licenses.sh                                  # passes
.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs   # conformant
```
On GitHub: `ci.yml` and `platform.yml` green on the PR (the iOS and Android builds now include the `flutter_tts`
plugin; `voice_test.dart` runs on all four devices). Deferred, manual (owner): hearing the voice on a real device
happens with the sample show ([flame-player](m1-script-player-3-flame-player.md)).

## Authority
Edits to the paths in T1–T4 and adjacent tests under `test/features/theater/`; the checks above and their ordinary
outputs. Agreed extensions (owner, batch approval 2026-12-08, CLAUDE.md "Batch pipeline"):
- **Dependency:** `flutter_tts` from pub.dev via `flutter pub add`/`flutter pub get`, with the `pubspec.yaml`/
  `pubspec.lock` change. No other dependency changes, no global installs.
- **External runs:** GitHub Actions runs (both workflows) on this branch and PR; `gh run download` of its artifacts.
- **VCS and remote:** branch `feat/timeline-runner`, commits, push of that branch to `origin`
  (`AlSherif/kritzel-theater`), one PR to `main`, reading its CI status, merging it with a merge commit after green CI,
  deleting the local branch, pulling `main`, pruning remote-tracking refs.
- **Judgement:** the executor adapts this plan to the code it finds and resolves open questions itself, recording each
  in the execution notes and the PR; it stops only for the CLAUDE.md hard-stop list.

No force push, no push to `main`, no change to repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval with platform-ci, timeline-runner, flame-player,
player-scenery; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- rev 1; baseline d031f1e → start HEAD 7f06b47 (main 47f2e82 + the platform-ci closing-notes commit, kept for this PR).
  No pre-existing uncommitted work (`git status` clean). main CI run 47985256228 green; main Platform run 47985256254
  still in progress at start (watched in the background).
- T1 done — `theater/domain/{voice_source,stage_port,timeline_runner}.dart`, `.gitkeep` removed; `flutter analyze` clean.
  Decisions: `cancel()` also wakes a pending `play` at once (each port future is raced against a cancel signal), so
  `play` completes promptly even if the stage never finishes a visual after cancel (plan: "completes early after
  cancel"); a second `play()` throws `StateError` (plan: "may be called once"); the voice fallback catches any thrown
  object, not only `VoiceUnavailable` (plan: "any exception"); `Caption` got value equality for tests; `lineLength`
  is a public top-level function of the domain file (not exported from the barrel) so tests can use it.
- T2 done — `flutter_tts` 4.2.5 (MIT), no other version changed; `check_licenses.sh` exit 0; commit 589f1b3
  `build(deps): add flutter_tts`. `flutter pub add` also generated `ios/Podfile` and the Pods `#include?` lines in
  `ios/Flutter/{Debug,Release}.xcconfig` (first iOS plugin): committed with the dependency (standard Flutter files);
  `Podfile.lock`/pbxproj Pods integration not generated locally (no `pod install` run, CI does it per build).
  Manifest: `TTS_SERVICE` query added. No `ios/Runner/` change (plugin README requires none).
  Adapter decisions (from the plugin sources): rate = 0.5 × speed capped 0–1 (0.5 = normal on both platforms);
  the adapter completes a line itself on `stop()` and on the cancel/error callbacks, because iOS never answers a
  stopped `speak`, Android answers 0 after stop and never answers a failed line; engine setup calls bounded by 10 s
  → `VoiceUnavailable` (no engine on an emulator must not hang the show); iOS category `playback`, no options.
- T3 done — `test/features/theater/{theater_fakes,timeline_runner_test,flutter_tts_voice_test}.dart` (15 runner + 13
  adapter tests, pass; two runner mutations checked to fail them), `integration_test/voice_test.dart`; commit c6e1a8f.
  Voice test decision: two cases (a line; stop during a long line), each passes when the line completes or throws
  `VoiceUnavailable` and fails on any other exception or a hang (30 s / 5 s), because CI simulators/emulators may lack
  an engine or voice. Outcome per device: the test reports `summary` lines, `test_driver/integration_test.dart` appends
  them to `results.txt` (job summary). CI limits raised for the second test file (commit 45b4450): iOS test step
  35 → 55 min, job 60 → 90; Android step 30 → 55, job 60 → 80 (ATTEMPT_TIMEOUT unchanged). The iOS audio category is
  unit-tested through an injected `FlutterTts` subclass (the plugin sends it only on iOS, checked with `dart:io`).
- Local gates on 45b4450: format, analyze, `flutter test` (134 pass), boundaries 0, SPDX 0, licences exit 0.
- Intent: push `feat/timeline-runner` to origin and open one PR to `main` (draft body, final body after CI).
- Pushed `feat/timeline-runner` (4664a8a) to origin; opened PR #4 https://github.com/AlSherif/kritzel-theater/pull/4.
- T4 done — `docs/modules/theater.md` (layout, "Playing a script" + sequence diagram, voice-fallback invariant),
  `docs/architecture/architecture.md` §11 risk note now names `VoiceSource` (was `Voice` port; reason: the plan's
  port name), `docs/log.md`, `TASKS.md` (runner ticked + plan link, M5 "Player pause/resume"); `docs/plans/index.md`
  already listed the plan. Validator: conformant, only the known `../FIRST_DRAFT.md` warning.
- /code-review medium on main...feat/timeline-runner: 7 candidates. Fixed: (1) late engine cancel ending the next
  line → cancel callback dropped (cancels only follow our own stop); (2) failed/timed-out setup cached forever →
  retried next line; (3) stop during setup waited up to 10 s / could throw → raced against a stop signal; (6) iOS step
  limit ignored one reset per file → 62 min (job 95); (7) `ios/Podfile` lacked the SPDX header → added. Not fixed:
  (4) "Android speak returns 0 right after stop" — not confirmed: the plugin's private `stop()` resets `speaking`
  synchronously (FlutterTtsPlugin.kt:689); (5) fallback waits the full estimate after a slow voice failure — kept,
  the plan specifies waiting the estimated length (nit, listed in the PR). Gates rerun: 135 tests pass, all clean.
- CI on head 6375f1c: CI run 47987441571 green; Platform run 47987441566: android-build, ios-build, android-test
  (phone, tablet) green — voice outcome on both emulators: "voice line (en-US): spoken", "voice stop: line ended";
  ios-test (phone, tablet) still running at checkpoint. main Platform run 47985256254 (47f2e82) green.
- Checkpoint (session handed back early): next = wait for run 47987441566 iOS jobs; if green, push this notes commit
  (it re-runs CI: wait for green on the new head), write the final PR body (pr-summary), merge with
  `gh pr merge 4 --merge --match-head-commit <head>`, clean up, then the Done line on `feat/flame-player`.
- Resumed 2026-12-08 04:48 UTC (fresh session): local head 65f2788 (notes only, not pushed); ios-test (tablet) of
  Platform run 47987441566 still running, ios-test (phone) green. Plan: watch it; if the run is green, do NOT push the
  notes commits (would restart the platform run), replace PR #4's body, merge with `--match-head-commit 6375f1c`, then
  carry the notes commits onto `feat/flame-player` (cherry-pick) and add the Done line there.
- Platform run 47987441566 (6375f1c) finished: all jobs green except `ios-test (tablet)` (job 147211539901, iPad Pro
  13-inch (M5), iOS 26.5): app_test passed (attempt 1); voice_test timed out on both attempts (720 s each, simulator
  reset between). Drive logs: build ok, `simctl launch` ok (pid shown), then "Waiting for VM Service port" with no URL
  until the kill ("The log reader failed unexpectedly") — the app starts paused, so no Dart (voice) code ran; same
  signature as platform-ci's intermittent iPad launch hang (2 of 3 runs there). Voice outcome so far: iPhone, Android
  phone and tablet: "voice line (en-US): spoken", "voice stop: line ended"; iPad: no result (launch hang).
- Repair attempt 1 (diagnostic, no code change): intent `gh run rerun 47987441566 --failed` to test the intermittent
  hypothesis on the same head.
- Repair attempt 1 result: rerun (run 47987441566 attempt 2, job 147229452226) green; iPad passed app_test and
  voice_test on attempt 1 ("voice line (en-US): spoken", "voice stop: line ended", from artifact 16137289466). So the
  launch hang was intermittent; no code change. Whole Platform run (attempt 2) + CI run 47987441571 green on 6375f1c.
  Voice outcome: all four devices "spoken" / "line ended". Follow-up (for TASKS.md, not done here): make the hang
  guard detect a missing VM Service connection early and retry more often (two test files now hit the iPad hang).
- Intent: replace PR #4's body (pr-summary + decisions, deviations, unfixed review findings, checks, voice table,
  pending acceptance), then `gh pr merge 4 --merge --match-head-commit 6375f1c`; notes commits stay unpushed and
  move to `feat/flame-player`.
- PR #4 body replaced (pr-summary + decisions, deviations, unfixed review findings #4/#5, accepted iPad-hang CI risk,
  checks with run links, voice table, pending manual acceptance). Merged with
  `gh pr merge 4 --merge --match-head-commit 6375f1c` → 93584659c8c9a6b71610d42a4ae5fad9b49b8d27 (2026-12-08 05:33 UTC).
  `main` pulled; the four unpushed notes commits (65f2788, 3ab8bca, 389bc94, ba94198) cherry-picked onto the new
  branch `feat/flame-player` (from main 9358465), followed by this closing commit; local `feat/timeline-runner`
  deleted with `-D` (its unmerged commits touch only this file and are carried over), `git fetch --prune` run.
- Done: merged as 93584659c8c9a6b71610d42a4ae5fad9b49b8d27 (PR #4), 2026-12-08. Not to be resumed.
