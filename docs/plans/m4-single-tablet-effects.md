---
type: Plan
title: "M4 · Single plan · Effects, looks and lights on a real older iPad"
description: "The effects follow-up the lighting work leaves, moved out of the batch 'One-tap story' by the owner (2026-12-20): after the batch 'Lighting & looks' and before its architecture review, the developer player's labs (effects, lighting, and the looks and lights 'Lighting & looks' adds) run in a profile build on the owner's mildly older iPad and write one summary (frame build and raster times p50/p90/max and missed frames per case); the iPad simulator and the Android tablet emulator give reference numbers only; without an older Android device, Android on a real device is a recorded gap. Findings over the frame budget become TASKS lines. No AI, no app change."
tags: [plan, theater, effects, lighting, looks, performance, tool, ipad, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: tablet-effects
milestone: M4
batch: "Single plan"
revision: 1
mode: compact
baseline: fe5f95c
---
# M4 · Single plan · Effects, looks and lights on a real older iPad

Ticket: none. TASKS.md, M4: "Effects follow-ups (effects spike, 2026-12-19): … what stays here: the effects and the
lighting measured on a real older tablet". Planned with the batch "One-tap story" as its plan 9 and moved out by the
owner on 2026-12-20 (question 14: "we have no older tablet? do we need a real one? we can use a mildly older ipad if
necessary. Why do e need to do that now?"; question 15: "Better to move it?"; then: "Measurements later as
suggested."). Inputs: [effects](../evaluations/effects.md) ("Cost": debug builds on the emulator and the simulator
only), [lighting](../evaluations/lighting.md) (the lighting lab's `bench`), the batch "Lighting & looks"
(`docs/plans/m4-lighting-looks-*`: the `theater/looks` part, the lights and the toolkit); the developer player
`tool/story_player_main.dart` with `tool/story_player/effects_lab.dart` and `lighting_lab.dart`. Mode **compact**: a
debug tool's measurement and docs; no app code, contract or data change.

**When:** after the batch "Lighting & looks" is closed and before its architecture review (so the review has the
numbers). The baseline is then `origin/main` of that day: the session adapts paths and lab names to what "Lighting &
looks" delivered and records each adjustment in the execution notes.

**Goal:** numbers for the stage effects, the looks and the lights on a real, mildly older iPad in a profile build, so
the architecture review of "Lighting & looks" and the beta know what a slower device can play. **Acceptance:** one
command builds the developer player in profile mode and "Measure all" runs every lab's cases and shows one summary
(copyable text: device, OS, build mode, per case p50/p90/max build and raster ms, frames over 16.7 ms); the iPad's
summary, plus the iPad simulator's and the Android tablet emulator's as reference (marked as such), is in
`docs/evaluations/effects.md`, section "On a tablet"; Android on a real older device is named there as a gap (no such
device; the emulator says nothing about a slow GPU); each case whose raster p90 exceeds 16.7 ms on the iPad gets a
`TASKS.md` line (a lighter variant for slow devices). **Preserve:** the labs' existing `bench` modes and output.
**Non-goal:** no change to the effects, the looks or the stage.

## Change
- `tool/story_player_main.dart`, `tool/story_player/effects_lab.dart`, `lighting_lab.dart` and the lab "Lighting &
  looks" adds for its looks (if any): a "Measure all" entry (and `--dart-define=KRITZEL_LAB=bench-all`) running every
  bench in sequence, collecting the results into one summary shown on screen with a copy button and printed as one
  `EFFECTS_BENCH` block; works in a profile build (no `kDebugMode`-only path on the way). A widget test of the
  summary's formatting (`test/tool/` or beside the labs' tests).
- Runs: `flutter run --profile -t tool/story_player_main.dart --dart-define=KRITZEL_LAB=bench-all -d <device>` on the
  owner's iPad (connected to this machine; `xcrun devicectl list devices` shows it) and, for reference, on the iPad
  simulator and the Android tablet emulator (simulators run debug only: note the mode). A profile build on a real iPad
  needs the owner's signing team in Xcode: if the iPad isn't connected or signing isn't set up, the session doesn't
  touch the account; it writes the owner's steps (connect, trust, select the team, the one command, paste the summary)
  and lists the run as pending.
- Docs: `docs/evaluations/effects.md` "On a tablet" (numbers, device and model year, OS, mode, the Android gap, the
  owner's steps); `TASKS.md`: the effects follow-ups line ticked (or left with "real iPad pending"), lines for cases over
  budget, the Android gap as a line before the beta ("measure on an older Android tablet when one is available");
  `docs/log.md`.

## Check
`flutter analyze`; `flutter test` (the summary's test); the runs above with their summaries in the evaluation; the OKF
validator (2 known warnings); `python3 scripts/check_boundaries.py` 0 violations. Pending manual acceptance (listed in
the PR): the run on the owner's iPad if it wasn't connected during the session.

## Authority
Edits to `tool/story_player*`, its test, `docs/evaluations/effects.md`, `TASKS.md`, `docs/log.md`; local profile and
debug runs on simulators, emulators and a connected device. No AI, no new dependency, no account or signing change.
Delivery as a single plan: branch `feat/tablet-effects` from `origin/main`, `/code-review` medium, PR from
`pr-summary`, CI green, merge, delete the branch. Blocking questions: none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): question 14: "we have no older tablet? do we need a real one? we can use a mildly older ipad
if necessary. Why do e need to do that now?"; question 15: "Better to move it?"; then: "Measurements later as
suggested."

1. **The tablet:** the owner's mildly older iPad; a real device is needed because the simulator and the emulator run on
   this machine's GPU and say little about a slower one. Android on a real older device stays a recorded gap.
2. **When:** once, after the batch "Lighting & looks" and before its architecture review, so the looks and lights are
   measured too and nothing is measured twice.

## Review
Revision 1 — self-review (2026-12-20); no structural change, so the `isaqb-software-architect` check found nothing to
decide. Moved out of the batch "One-tap story" the same day (was its plan 9 with the batch close-out; the close-out
moved to plan 8, [modifiers-round-2](m4-one-tap-story-8-modifiers-round-2.md)). Approved by the owner 2026-12-20 with the
answers above ("Measurements later as suggested."; "otherwise let's continue as proposed"), revision 1.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/tablet-effects` from `origin/main` `d3f60e1` (baseline was `fe5f95c`); clean tree, no
  pre-existing changes. Adjustments to what "Lighting & looks" delivered: there are four benches, not two: the effects
  lab, the lighting lab, the looks lab (`tool/story_player/looks_lab.dart`, plan looks-spike/scene-looks) and the lights
  on the built stage (`tool/story_player/lights_bench.dart`, plan lights-and-toolkit); "Measure all" runs all four.
- The owner's iPad is not connected (`xcrun devicectl list devices`: only the owner's iPhone 12 Pro Max, paired over
  Wi-Fi, and simulators). Not measured on the iPhone either: the developer player has the app's bundle id, so a run
  would replace the owner's installed test build on that phone. The real-iPad run is pending with the owner's steps.
- T1 done: "Measure all" (`tool/story_player/measure_all.dart`, the gauge in the app bar,
  `--dart-define=KRITZEL_LAB=bench-all`), the summary (`tool/story_player/bench_summary.dart`: Markdown table, copy
  button, one `EFFECTS_BENCH` block in the log), each lab's bench returns its cases (prints unchanged), the player
  runs in profile builds (it refused every non-debug build; now only release). Decisions: "frames over 16.7 ms" =
  frames whose build or raster took longer (the two run in parallel; DevTools' jank rule); the device name comes from
  `--dart-define=BENCH_DEVICE`, else the simulator's name or Android's `getprop` model (no device-info dependency);
  the summary's test is a unit test of the pure formatter (`test/tool/bench_summary_test.dart`) rather than a widget
  test: the page itself runs the real labs with shaders for minutes.
- T2 done (runs): the iPad simulator (iPad Air 11-inch (M4), iOS 27.2, debug; booted for this run and shut down
  after) and the Android tablet emulator (Pixel_Tablet AVD, Android 14, debug; started and stopped by this session),
  each "Measure all" from a debug build launched without `flutter run` (`simctl launch`, `adb install` + `monkey`), the
  summaries taken from the log. iPad simulator: no case's raster p90 over 16.7 ms (max 9.0 ms), 6 of 14,939 frames
  late; emulator: frame-synced raster (p90 17–20 ms in every case, idle included), so it says nothing. The simulator's
  run named the device "unnamed" (the `SIMULATOR_*` variables don't reach the app): fixed by the app's home folder
  (`/CoreSimulator/`), not rerun (eight minutes; the rule is the documented simulator container path). No TASKS line
  for cases over budget: none on the simulator, the iPad's run decides.
- T3 done (docs): `docs/evaluations/effects.md` "On a tablet" (method, the owner's steps, reference numbers, the
  Android gap, the full table), `docs/modules/theater.md` (the player in profile builds, "Measure all"), `TASKS.md`
  (the plan line and the effects follow-ups line marked "real iPad pending", the scene-looks follow-up "looks benchmark
  on the iPhone simulator" ticked as covered by the iPad simulator, the Android gap as a line before the beta),
  `docs/log.md`. The plan line stays open until the iPad's numbers are in.
- `/code-review` medium on the branch: 4 findings, all confirmed and fixed (`7e574fd`): a lab whose setup failed left
  "Measure all" waiting forever (the labs now complete a `Completer` with their cases or the error; the summary names
  a lab not measured); going back on a lab's page hung the run (it stops now); one lab's end unlocked landscape after
  the next one locked it (Measure all holds landscape, the labs leave it while measured); the slow-case list looked at
  raster p90 only (now build or raster p90, a stricter reading of the acceptance's "raster p90"). The reference
  numbers above were taken before these fixes (the simulator stayed portrait either way, the emulator tablet is
  landscape). Rebased on `origin/main` `d98f9a5` (PRs #183, #184 merged; `docs/log.md` conflict: both kept).
- Intent: push `feat/tablet-effects` and open the PR (pr-summary).
- Pushed `7c74f9f`, PR #185 (https://github.com/AlSherif/kritzel-theater/pull/185); runs CI 51164457454, Platform
  51164457189 (superseded by the next push).
- Check of the review fixes on the iPad simulator (debug, `BENCH_DEVICE="iPad Air 11-inch (M4)"`): all four labs ran in
  turn, 62 cases, summary printed, "none" over budget (raster p90 at most 9.4 ms). The simulator mark was still missing:
  `HOME` is not in the app's environment either (a probe build showed `HOME=null` and no `SIMULATOR_*`); fixed by the
  executable's path (`Platform.resolvedExecutable` contains `/CoreSimulator/`, shown by the same probe). The probe
  file was deleted, never committed.
- Intent: push the simulator fix and these notes.
- Pushed `f97eb2c` (PR #185, body refreshed): runs CI 51167742257, Platform 51167742352 (CLA 51167738574 green). This
  note is committed locally only (a push would restart the runs). Waiting for CI; then merge as the coordinator decides.
- Done: merged as PR #185 (2026-12-22) after CI and Platform passed; the measurement on the owner's real iPad is pending (the owner's steps are in `docs/evaluations/effects.md`, "On a tablet"); the notes were carried on `docs/architecture-review-lighting-looks`. Not to be resumed.
