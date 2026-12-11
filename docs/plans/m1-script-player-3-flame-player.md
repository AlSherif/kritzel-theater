---
type: Plan
title: "M1 · Script + player · 3/4 · Flame player with letterboxed stage, captions and a sample show"
description: Theater screen with a fixed 16:9 Flame stage scaled with letterbox for phones and tablets, puppet figures with all moves and gestures, captions, cut scene changes, runtime placeholder sprites, and a hand-written sample show reachable from the start screen.
tags: [plan, theater, flame, player, stage, m1]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T16:00:00Z }
contract_version: 3
plan_id: flame-player
milestone: M1
batch: "Script + player"
revision: 1
mode: detailed
baseline: d031f1eb43c75aca689cad48609377511d67b181
---
# M1 · Script + player · 3/4 · Flame player with letterboxed stage, captions and a sample show

Ticket: none. TASKS.md, M1: "Hand-written sample script with placeholder sprites", "Flame player: enter/exit, move,
bounce/wiggle/spin/flip/scale, parallel (`together`) groups, scene change, captions" and "Stage scales to phone +
tablet (fixed aspect, letterbox)". Batch plan 3 of 4; **builds on [platform-ci](m1-script-player-1-platform-ci.md) and
[timeline-runner](m1-script-player-2-timeline-runner.md)** (merged before this one starts: baseline is then the `main` after those merges). Executed under the CLAUDE.md "Batch pipeline"
rule. Mode **detailed**: new public interface of `theater`, new dependencies, and the stage geometry gives the stored
`StagePoint` values their meaning (persisted-contract consequence, hence ADR-0007).

## Outcome and scope
- **Outcome:** the start screen has a big "play the sample show" button; it opens the theater, which performs a
  hand-written sample script on a 16:9 Flame stage with letterbox on any phone or tablet, landscape while playing:
  figures (placeholders until M2) enter, exit, move, bounce, wiggle, spin, flip and scale, `together` groups run in
  parallel, captions show who speaks and what, the device voice speaks, scenes change by cut, and at the end a replay
  button appears. A close button leaves at any time.
- **Acceptance:** widget and Flame tests below pass at phone and tablet sizes (portrait and landscape); the sample
  script validates; all project gates pass. Manual on real devices (owner, deferred): see *Verification*.
- **Non-goals:** backdrops other than plain paper, visual transitions (fade, curtain, pan) and the travel scroll are
  player-scenery (here: every transition is a cut, a travel waits its duration on paper); no pause; no story library or
  routing package; no sprite assets.

## Repository and architecture
- Runner and ports from timeline-runner: `lib/features/theater/domain/` (`TimelineRunner`, `StagePort`, `VoiceSource`,
  `Caption`), adapter `lib/features/theater/data/flutter_tts_voice.dart`. If timeline-runner landed with different names,
  follow the code and record it.
- App shell: `lib/app/app.dart` (`KritzelTheaterApp`, `_StartScreen` with title and tagline; no router, no Riverpod
  yet). Composition root may import every module barrel. UI strings in `lib/core/l10n/app_en.arb` / `app_de.arb`.
  Material from `package:material_ui/material_ui.dart`.
- Theater layout: `presentation/` holds the screen, the Flame game and components, caption overlay. `data/` stays
  private. Barrel `lib/features/theater/theater.dart` exports with `show`.

### Public interface (barrel; binding)
```dart
export 'presentation/theater_screen.dart' show TheaterScreen;
export 'domain/theater_images.dart' show TheaterImages;
export 'domain/voice_source.dart' show VoiceSource, VoiceUnavailable;

/// Image bytes for the stage; null = not found (the stage shows a placeholder).
abstract interface class TheaterImages {          // domain/theater_images.dart (pure Dart, Uint8List from dart:typed_data)
  Future<Uint8List?> figure(FigureRef figure);     // sprite PNG
  Future<Uint8List?> drawing(DrawingRef drawing);  // whole cropped drawing (used by player-scenery)
}

class TheaterScreen extends StatefulWidget {
  const TheaterScreen({super.key, required this.script, required this.language, required this.images, this.voice});
  final ValidScript script;
  final String language;        // BCP 47 tag of the story text, for the voice
  final TheaterImages images;
  final VoiceSource? voice;     // null = FlutterTtsVoice
}
```

### Stage geometry and look (binding; ADR-0007)
- Logical stage 1600 × 900 (16:9). `StagePoint(x, y)` → (x·1600, y·900); y is the figure's foot line.
- The stage box is the largest 16:9 rectangle that fits the screen, centered; the rest is letterbox (dark,
  theater-curtain color). The `GameWidget` fills that box; the Flame camera uses a fixed 1600 × 900 resolution.
- While the theater is open, orientation is locked to landscape (both directions); the previous preference is restored
  on close. Status/navigation bars hidden (immersive) while playing, restored on close.
- Figure size: base height = 35 % of stage height (315 units), width from the sprite's aspect; `scale` multiplies.
  Anchor bottom-center. Sprites are assumed to face right; `Facing.left` mirrors horizontally (M2 may record a
  figure's own facing: TASKS follow-up).
- Placeholder sprite (missing image or decode failure): generated at runtime, deterministic per `FigureRef`
  (color from a hash of the id, rounded paper-cut-out silhouette, the role name as label). No asset files.

### Stage behavior (binding)
`TheaterGame extends FlameGame implements StagePort`:
- `beginScene`: clears the previous scene's roles, places `scene.onStage` (role, point, facing), fills the stage with
  paper color (`Fill.paper`); completes at once (cut) for every transition kind in this plan.
- `scroll`: waits `travel.duration` on the stage clock (visual scroll: player-scenery).
- `animate`: Enter — starts just outside the stage on `from`, faces its walking direction, walks to `to`; Exit — walks
  fully off toward `toward`, then is removed; Move — walks to `to`, facing the direction if x changes. Walking adds a
  small vertical bob (puppet walk). Bounce — `times` jumps of 10 % stage height over the duration; Wiggle — rotation
  oscillating ±8°; Spin — `turns` full rotations about the figure's center; Flip — facing toggles via scaleX animated
  through 0; Scale — to `factor` × base over the duration, kept until the next ScaleStep of the role in the scene. Each
  Future completes when its effect ends. All timing on the game clock (`wait` too).
- Captions are a Flutter overlay inside the stage box (not Flame text): bottom band, paper color, font size ≈ 5 % of
  the stage height, max 3 lines; a role's line shows its name in bold before the text; narrator lines in italics
  without a name. `clearCaption` hides it.
- `TheaterScreen` creates the game and a `TimelineRunner(stage: game, voice: voice ?? FlutterTtsVoice(), language)`,
  starts `play` once the game is loaded, shows a replay button when `play` completes (replay = new runner, scene 0),
  and a close button (top-left, ≥ 48 dp, on the letterbox or overlay) that cancels the runner and pops. Disposing the
  screen cancels the runner.

### Sample show (`lib/app/demo/`, new)
- `sample_show.dart`: `StoryScript sampleShow(String languageCode)` — German for `de`, English otherwise; 3 scenes,
  ≤ 4 cast members, 30–90 s estimated length, using every step kind incl. `together`, narrator and role lines, and (for
  player-scenery to show) an image backdrop, a canvas with items, curtain, fade and pan transitions (the pan carries one role
  over: on stage at the end of the previous scene and in the next scene's `onStage`) and one travel.
  The story text is story content written in Dart (two language versions), not UI strings.
- `demo_images.dart`: `TheaterImages` returning null for everything (placeholders).
- `_StartScreen` gets a large "play the sample show" button (l10n key `playSampleShow`: en "Play the sample show",
  de "Beispiel-Theater abspielen"); it validates the sample (`validateScript`), and on `ValidScript` pushes
  `TheaterScreen` with `Localizations.localeOf(context).languageCode` (plain `Navigator.push`).

### Diagram
```mermaid
flowchart LR
  start["_StartScreen (lib/app)"]:::changed -->|"Navigator.push"| screen["TheaterScreen"]:::new
  demo["sampleShow + DemoImages (lib/app/demo)"]:::new --> start
  screen --> box["16:9 stage box + letterbox"]:::new
  box --> game["TheaterGame implements StagePort"]:::new
  box --> captions["caption overlay"]:::new
  screen --> runner["TimelineRunner (timeline-runner)"]
  runner --> game
  runner --> voice["VoiceSource: FlutterTtsVoice (timeline-runner)"]
  game --> figures["FigureComponent + placeholder"]:::new
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed. No module, module dependency or external system is added (composition root → theater
is allowed), so the level-1 diagram is unchanged. Copied without markings into the theater module page in T6.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Stage aspect | 16:9, logical 1600 × 900, letterbox | Fits phones in landscape with small bars; tablets (4:3) get bars top and bottom. 4:3 would waste most phone width. Recorded in ADR-0007 because stored `StagePoint`s depend on it | planner (flag to owner) |
| Orientation | Landscape lock while playing, restored on close | A portrait phone would show a tiny stage; FIRST_DRAFT Q4 "landscape player" | planner |
| Captions | Flutter overlay in the stage box | Real text layout, fonts and accessibility; scales with the box | planner |
| Figure base height | 35 % of stage height | Up to 4 figures side by side stay readable; tunable constant, documented in ADR-0007 | planner |
| Placeholders | Generated at runtime per `FigureRef` | No asset licensing, no binary files; same code serves the "missing sprite" invariant | planner |
| Sample show location | `lib/app/demo/`, button on the start screen | The theater stays content-free; `stories` will own real stories (M4); no router needed yet | planner |
| Navigation | `Navigator.push`, no go_router yet | One route doesn't justify a dependency; go_router arrives with the story library | planner |
| State management | `StatefulWidget`, no Riverpod yet | Nothing to share yet; Riverpod arrives when wiring needs it | planner |
| Replay / close | Replay at end, close any time; no pause | See timeline-runner (pause in M5) | planner |
| Dependencies | `flame` (MIT expected), dev `flame_test` (MIT expected), versions as resolved | Flame is the stack's engine; `flame_test` gives `testWithGame` for component tests | owner (stack), batch |

## Tasks
### T1 — Dependencies
`flutter pub add flame` and `flutter pub add --dev flame_test`; `scripts/check_licenses.sh` and
`very_good packages check licenses --dependency-type=direct-dev --allowed="MIT,BSD-2-Clause,BSD-3-Clause,Apache-2.0,MPL-2.0,Zlib,ISC"`
pass (else stop per batch rule); no existing version changes (else stop). Paths: `pubspec.yaml`, `pubspec.lock`.

### T2 — Stage, figures, captions, screen
- Paths: `lib/features/theater/domain/theater_images.dart`, `lib/features/theater/presentation/` (new files:
  `theater_screen.dart`, `theater_game.dart`, `figure_component.dart`, `placeholder_sprite.dart`,
  `caption_overlay.dart`, `stage_geometry.dart` or similar), remove `presentation/.gitkeep`, barrel exports.
- Behavior: as in *Public interface*, *Stage geometry and look*, *Stage behavior*.
- Check: `flutter analyze` → no issues.

### T3 — Sample show and start screen
- Paths: `lib/app/demo/sample_show.dart`, `lib/app/demo/demo_images.dart` (new), `lib/app/app.dart`,
  `lib/core/l10n/app_en.arb`, `app_de.arb`.
- Check: `flutter analyze` → no issues.

### T4 — Tests
- Paths: `test/features/theater/` (new files), `test/app/` (new files; existing `app_test.dart` updated if the start
  screen test needs it).
- Stage box: at 390×844 and 844×390 (phone) and 820×1180 and 1180×820 (tablet) logical sizes, the stage rect is 16:9,
  centered, inside the screen, and as large as possible (one side touches the screen edges).
- Flame components (`flame_test`): enter starts outside the stage on the given side and ends at `to`; exit removes the
  figure; move ends at `to`; flip toggles facing; scale ends at factor × base; spin/wiggle end at rotation 0; bounce
  ends on the foot line; each animate Future completes after its duration (advance the game clock); `wait` completes
  after its duration; a missing image gives a placeholder component.
- Captions: role caption shows the name and text, narrator caption no name; `clearCaption` hides it.
- Screen: with a fake `VoiceSource` that completes at once and null images, the sample show plays to the end and the
  replay button appears; close cancels and pops; the orientation lock is set and restored (mock `SystemChrome` channel).
- Sample: `sampleShow('de')` and `sampleShow('en')` are `ValidScript`s within 30–90 s `estimateLength` and use every
  step kind; the start screen button opens the theater (DE and EN labels from l10n).
- Check: `flutter test test/features/theater test/app` → all pass.
- **Integration test** `integration_test/sample_show_test.dart` (new; runs in `platform.yml` on iOS and Android,
  phone and tablet): start the app (en), tap the sample button, the theater is in landscape, the show plays with the
  real voice (or its caption fallback) until the replay button appears (timeout 3 min), replay starts again, close
  returns to the start screen. Screenshots: start screen, first scene with a caption, a `together` moment, the end
  with the replay button. If full Xcode is installed locally, also run it on a local simulator and attach one
  screenshot to the PR; otherwise the CI screenshots are the evidence.

### T5 — ADR-0007
`docs/architecture/adr/0007-theater-stage.md` (`type: Decision`, accepted with the batch approval): context (StagePoint
is normalized; screens vary), options (16:9, 4:3, adaptive stage), decision (16:9, 1600 × 900, letterbox, landscape
while playing, base figure height 35 %, captions as overlay, runner/ports split from timeline-runner), consequences (stored
stories look the same on every device; tablets show bars; changing the aspect later changes how stored stories look
and needs a format decision). Add to `docs/architecture/adr/index.md` and architecture §9.

### T6 — Docs and roadmap
- `docs/modules/theater.md`: public interface (`TheaterScreen`, `TheaterImages`, `VoiceSource`), stage geometry
  summary with a link to ADR-0007, the component diagram above without markings, invariants (placeholder for missing
  sprites; next step only after the line is spoken; stage clock drives all timing); `generated`.
- `docs/architecture/architecture.md`: §5 row for `theater` (public interface); `generated`.
- `docs/plans/index.md` (if this plan isn't listed yet), `docs/log.md` dated entry.
- `TASKS.md`: link this plan on the three task lines it covers and tick them; add under M2 "Use the figure's recorded
  facing when placing sprites (theater assumes right-facing)".
- Check: okf validator conformant, no new warnings.

### T7 — Delivery (batch pipeline)
Branch `feat/flame-player` from `main` (after timeline-runner's merge). Commits: `build(deps): add flame and flame_test`,
`feat(theater): add Flame stage, figures, captions and theater screen`, `feat(app): add sample show to the start
screen`, `docs: …` (T5, T6), final execution-notes commit. Then the CLAUDE.md batch pipeline exactly as in timeline-runner's T5
(gates, `/code-review` medium, push, PR with decisions and answered questions, wait for `ci.yml` and `platform.yml`
green, merge commit, `git switch main && git pull --ff-only`, delete local branch, `git fetch --prune`). The PR links
the sample-show screenshots of all four devices and the debug APK artifact.

## Verification
Same local gates as timeline-runner (format incl. `integration_test`, analyze, `flutter test`, boundaries, SPDX,
licences incl. the `direct-dev` check above, okf validator); on GitHub `ci.yml` and `platform.yml` green with
`sample_show_test.dart` passing on iOS and Android, phone and tablet. Deferred, manual (owner; pending in the PR):
install the debug APK on an Android phone and run on an iPhone or local simulator; the voice speaks in the app
language, close and replay work.

## Authority
Edits to the paths in T1–T6 and adjacent tests under `test/features/theater/`, `test/app/` and `integration_test/`; the checks above.
Agreed extensions (owner, batch approval 2026-12-08, CLAUDE.md "Batch pipeline"):
- **Dependencies:** `flame` and dev `flame_test` from pub.dev, with the `pubspec.yaml`/`pubspec.lock` change.
- **External runs:** GitHub Actions runs (both workflows) on this branch and PR; `gh run download` of its artifacts.
- **VCS and remote:** branch `feat/flame-player`, commits, push, one PR to `main`, CI status reads, merge with a merge
  commit after green CI, local branch deletion, `main` pull, prune.
- **Judgement:** as in timeline-runner (adapt, resolve, record; stop only for the CLAUDE.md hard-stop list).

No force push, no push to `main`, no change to repo settings. Blocking questions: none.

## Review
Approved by the owner: revision 1, 2026-12-08 (batch approval with platform-ci, timeline-runner, flame-player,
player-scenery; executed under the CLAUDE.md "Batch pipeline").

## Execution notes (nonbinding)
- Start 2026-12-08: branch `feat/flame-player` = `main` 9358465 + 5 notes-only commits for timeline-runner (kept);
  no pre-existing uncommitted work. `main` CI 47995252069 green; Platform 47995252095 still running at start.
- Deviation (outside the plan's paths; reason: the intermittent iPad launch hang blocks every PR of the batch):
  `ci:` commit 1c4e4de. `run_integration_tests.sh` kills an attempt whose log shows the launch ("Waiting for VM
  Service port") without "VM Service URL" within `LAUNCH_TIMEOUT` (iOS 120 s) and retries it up to twice
  (`LAUNCH_RETRIES`) after a simulator reset; a full `ATTEMPT_TIMEOUT` is still retried once, a failing test never;
  retries start only while attempt + reset fit into `TIME_BUDGET` (iOS 3900 s). Every hang/retry/skip goes to
  results.txt and as a warning/error. Tested locally with a fake `flutter` (pass, 2 launch hangs then pass, fail,
  3 launch hangs → error, 2 timeouts → error, budget exhausted, no reset configured; no leftover processes).
  Limits for the third test file: iOS step 62 → 70 min, job 95 → 100; Android step 55 → 70, job 80 → 95
  (Android attempt timeout 1500 s unchanged, no launch guard there: no reset, no observed hang).
- `main` Platform 47995252095 finished green (all jobs) — building on it.
- T1 done (8b872bc): `flame` 1.38.2 (MIT), dev `flame_test` 2.3.1 (MIT); lockfile only additions, no version changed;
  `check_licenses.sh` exit 0, `direct-dev` licence check ok (MIT 2, BSD-3-Clause 1).
- T2 done (58d9b5c): `TheaterImages` (domain), presentation `stage_geometry.dart`, `figure_component.dart`,
  `placeholder_sprite.dart`, `theater_game.dart`, `caption_overlay.dart`, `theater_screen.dart`; barrel exports
  `TheaterScreen`, `TheaterImages`, `VoiceSource`, `VoiceUnavailable`. Decisions: figure = foot-point component
  (scale = size factor, so scaling keeps the feet on the line) with a hop layer (walk bob, bounce) and a turn layer at
  the figure's center (wiggle, spin, mirror) — reason: each gesture pivots where the plan says; Flame effects with
  `onComplete` setting the exact end state — reason: Flame idiom, no drift from incremental effects; a figure removed
  mid-motion completes its pending futures — reason: no stuck runner after a scene change; sprites are decoded in
  `onLoad` before the show starts — reason: scene changes never wait for images; restore on close = empty preferred
  orientations and `SystemUiMode.edgeToEdge` — reason: Flutter can't read the previous preference and the app sets
  none; captions honour the system text size capped at 1.3× — reason: accessibility without overflowing three lines;
  play errors are reported via `FlutterError.reportError` and the replay button still appears — reason: no silent
  hang, no logging of story text; walk/move/exit use ease-in-out, bob 2 % stage height at 2.5 steps/s, wiggle about
  3 swings/s (tunable constants).
- T3 done (aeb1bf5, e543381): `lib/app/demo/sample_show.dart` (3 scenes: meadow with image backdrop + curtain;
  forest via pan carrying the fox, gradient canvas with tree items, a 2-screen travel during which the hedgehog
  enters; oak via fade, canvas with an oak item, owl on a branch), `demo_images.dart`, start-screen button
  (`playSampleShow`), l10n `theaterReplay`, `theaterClose`. Deviation: the screen gets `sampleShowVoiceLanguage`
  (`de-DE` / `en-US`) instead of the bare language code — reason: a language-only tag may not resolve to a voice on
  iOS. Foot line 0.78 instead of 0.85 — reason: a local render showed the caption band covering the feet.
- T4 done (4e42e4a, 16fa850): `test/features/theater/{stage_geometry,theater_game,caption_overlay,theater_screen}_test.dart`,
  `test/app/sample_show_test.dart`, `test/app/app_test.dart` (start button, phone + tablet, DE label),
  `integration_test/sample_show_test.dart`. The screen tests found a real bug (outer `Stack` sized to the close
  button, clipping the stage; fixed with `StackFit.expand`, committed with the tests). Decision: the integration test
  requires landscape on phones only and reports the tablet orientation — reason: iPadOS ignores orientation locks of
  apps that support multitasking (and Android 16 does on large screens); the letterboxed stage still fits portrait.
  Local: `flutter test` 193 passed, analyze clean, format clean, boundaries 0, SPDX 0. Local device run: not possible
  (no simulator runtime / Android SDK); CI is the evidence.
- Intent: push `feat/flame-player` (first push, carries the 5 timeline-runner notes commits) and open the PR to `main`.
- Push 1 result: `feat/flame-player` pushed (head 8ecfe6f), PR #5 https://github.com/AlSherif/kritzel-theater/pull/5;
  CI 47998053662 green, Platform 47998053780 running (both builds and both Android test jobs green incl.
  `sample_show_test`).
- T5 done (3208d5f): ADR-0007 `docs/architecture/adr/0007-theater-stage.md`, ADR index, architecture §9 and §8.
- T6 done (7416879): theater module page (interface, layout, "The stage" section with the unmarked diagram,
  invariants), architecture §5 row, log entry, TASKS.md (three M1 lines ticked with the plan link; M2 follow-up on the
  recorded facing). `docs/plans/index.md` already listed the plan. Validator conformant (known warning only).
- `/code-review medium` on PR #5: 1 important + 4 nits, all confirmed and fixed: time budget also before a file's first
  attempt (2ddfaf8, plus a shorter kill grace when the group is gone; fake-`flutter` tests rerun: skip, budget,
  launch-hang retries, timeouts, no leftovers); close relies on the pop handler, restore = `SystemUiMode.manual` with
  both bars (Flutter's default, not edge-to-edge), sprite images disposed in `TheaterGame.onRemove`, bounce/bob heights
  divided by the size factor (9dff90e). `flutter test` 195 passed, analyze/format/boundaries/SPDX clean.
- Platform 47998053780 (head 8ecfe6f) green on all six jobs. `sample_show_test` passed on iPhone, iPad, Android
  phone and tablet: voice spoken everywhere, show end ~36–42 s after the together moment, replay and close fine;
  orientation landscape on both phones and the Android tablet, portrait on the iPad (lock ignored, as expected;
  letterboxed stage fits). Hang guard proven: the iPhone job hit a launch hang on `app_test` (no VM Service URL
  120 s after launch), reset and passed on attempt 2. Screenshots reviewed (artifacts 16140632310 iOS phone,
  16141051684 iOS tablet, 16140084073 Android phone, 16139917971 Android tablet; APK 16140521259): placeholder labels
  broke mid-word → fixed in a follow-up commit (label font shrinks to fit one line).
- Intent: push the docs, review fixes and label fix (second platform run on the new head).
- Push 2 result: head 167d996 pushed; CI 48001056399 and Platform 48001056402 started.
- Checkpoint (session handed back while run 2 was in progress): next = wait for CI 48001056399 + Platform 48001056402
  on 167d996; if green, write the final PR #5 body (pr-summary draft in the session scratchpad; rebuild it from these
  notes if lost: delivered, decisions, deviations, no unfixed review findings, run links, screenshot artifact links,
  pending manual acceptance on a real phone/tablet), then `gh pr merge 5 --merge --match-head-commit 167d996…`, then
  the batch close-out (switch to main, pull, `feat/player-scenery`, cherry-pick unpushed notes commits, Done line,
  verify diff, delete `feat/flame-player`, prune; don't push `feat/player-scenery`). If red: fix, push, rerun.
  This commit stays local (no notes-only push while the run is in progress).
- Resumed (fresh session, 2026-12-08): CI 48001056399 green; Platform 48001056402 still running on 167d996 — waiting.
- Platform 48001056402 (head 167d996) green on all six jobs; CI 48001056399 green. No rerun needed.
- Run 2 screenshots reviewed (iOS phone 16143245754, Android tablet 16141746311): together and end frames correct (letterbox,
  placeholder labels on one line, replay button). The iPhone guard caught another `app_test` launch hang (reset, attempt 2
  passed). The iPhone `sample-caption` frame is taken during the push and rotation transition and looks distorted, same as in
  run 1: a capture-timing issue in the test, not an app defect (Android tablet caption frame correct) → follow-up.
- Intent: set the final PR #5 body, then `gh pr merge 5 --merge --match-head-commit 167d996…` (notes-only commits stay local).
- PR #5 body finalized (delivered, decisions, deviations, no unfixed review findings, run and artifact links, pending
  manual acceptance) and merged with a merge commit at head 167d996: merge 1ccec48 on `main` (2026-12-08 06:49 UTC).
  `main` pulled; `feat/player-scenery` created from it with the unmerged notes commits cherry-picked (tree identical to
  the old branch). Local `feat/flame-player` deleted, `git fetch --prune` removed `origin/feat/flame-player` (GitHub
  deleted it on merge). Follow-up for player-scenery: in `integration_test/sample_show_test.dart`, wait until the route
  transition and rotation have settled before the first caption screenshot (the iPhone frame is distorted).
- Done: merged as 1ccec48 (PR #5), 2026-12-08. Not to be resumed.
