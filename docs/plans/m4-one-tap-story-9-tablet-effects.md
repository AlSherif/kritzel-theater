---
type: Plan
title: "M4 · One-tap story · 9/9 · Effects on a real older tablet, and the batch close-out"
description: "The effects follow-up the lighting work leaves: the effects lab's and the lighting lab's benchmarks of the developer player run in a profile build and write one summary (frame build and raster times p50/p90/max and missed frames per case); measured on the iPad simulator and the Android tablet emulator for reference and on a real older tablet when one is connected, otherwise the owner runs it from written steps; findings over the frame budget become TASKS lines; a line to measure the looks and lights again after the batch 'Lighting & looks'. The batch's close-out with the D9 size check of stories/writing. No AI, no app change."
tags: [plan, theater, effects, lighting, performance, tool, close-out, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: tablet-effects
milestone: M4
batch: "One-tap story"
revision: 1
mode: compact
baseline: fe5f95c
---
# M4 · One-tap story · 9/9 · Effects on a real older tablet, and the batch close-out

Ticket: none. TASKS.md, M4: "Effects follow-ups (effects spike, 2026-12-19): … what stays here: the effects and the
lighting measured on a real older tablet → batch "One-tap story", last". Inputs: [effects](../evaluations/effects.md)
("Cost": debug builds on the emulator and the simulator only) and [lighting](../evaluations/lighting.md) (the lighting
lab's `bench`); the developer player `tool/story_player_main.dart` with `tool/story_player/effects_lab.dart` and
`lighting_lab.dart`; plan 1's "Rules for every plan of this batch". Batch plan 9 of 9, the last: it closes the batch.
Mode **compact**: a debug tool's measurement and docs; no app code, contract or data change.

**Goal:** numbers for today's stage effects and the lighting spike's prototypes on a real older tablet in a profile
build, so the batch "Lighting & looks" knows its budget. **Acceptance:** one command builds the developer player in
profile mode and "Measure all" runs both labs' cases and shows one summary (copyable text: device, OS, build mode,
per case p50/p90/max build and raster ms, frames over 16.7 ms); the summary for the iPad simulator and the Android
tablet emulator is in `docs/evaluations/effects.md`, section "On a tablet"; the real tablet's numbers are there too when
a tablet was connected during the session, else the section gives the owner's steps and the result is listed as
pending; each case whose raster p90 exceeds 16.7 ms on the real tablet gets a `TASKS.md` line (a lighter variant for
slow devices). **Preserve:** the labs' existing `bench` modes and output. **Non-goal:** no change to the effects or the
stage; the looks of "Lighting & looks" don't exist yet (they come after this batch).

## Change
- `tool/story_player_main.dart`, `tool/story_player/effects_lab.dart`, `lighting_lab.dart`: a "Measure all" entry (and
  `--dart-define=KRITZEL_LAB=bench-all`) running both benches in sequence, collecting the results into one summary
  shown on screen with a copy button and printed as one `EFFECTS_BENCH` block; works in a profile build (no
  `kDebugMode`-only path on the way). A widget test of the summary's formatting (`test/tool/` or beside the labs' tests).
- Runs: `flutter run --profile -t tool/story_player_main.dart --dart-define=KRITZEL_LAB=bench-all -d <device>` on the
  iPad simulator and the Android tablet emulator (simulators run debug only: note the mode), and on a real tablet if
  `adb devices` or `xcrun devicectl list devices` shows one (the session asks nothing; it uses what is connected).
- Docs: `docs/evaluations/effects.md` "On a tablet" (numbers, device, mode, the owner's steps for a real tablet);
  `TASKS.md`: the effects follow-ups line ticked (or left with "real tablet pending"), lines for cases over budget, and
  under the batch "Lighting & looks" a line "measure the looks and lights with `bench-all` on the same tablet" (for its
  plan 5 or its close-out); `docs/log.md`.
- **Batch close-out** (batch pipeline, owner 2026-12-15): on `docs/close-one-tap-story` after this plan's merge:
  `TASKS.md` (the batch's lines ticked, the next steps: the architecture review of "One-tap story", then "Lighting &
  looks" with its plans 2 and 6 revised first, see the notes in plans 2, 4, 5, 6, 7 and 8 of this batch),
  `CLAUDE.md` "Batches" (this batch done with its PRs, next: its architecture review), `docs/log.md`; the D9 check:
  count `stories/writing`'s hand-written lines (no `*.g.dart`) and, above about 8,000, add the TASKS line "revisit
  `stories` (D9)" for the review; push, docs-only PR, merged once green without waiting for the owner.

## Check
In the batch worktree: `flutter analyze`; `flutter test` (the summary's test); the runs above with their summaries in
the evaluation; the OKF validator (2 known warnings); `python3 scripts/check_boundaries.py` 0 violations. Pending
manual acceptance (listed in the PR): the run on the owner's real older tablet if none was connected.

## Authority
Edits to `tool/story_player*`, its test, `docs/evaluations/effects.md`, `TASKS.md`, `CLAUDE.md` "Batches",
`docs/log.md`; local profile and debug runs on simulators, emulators and a connected device. No AI, no new dependency.
VCS writes as the batch pipeline describes, including the close-out branch and PR. Blocking questions: none.

## Open decisions (owner)
1. **The tablet.** Which real older tablet the owner has (Android or iPad, model, year). Default: the session measures
   on whatever tablet is connected; otherwise the owner runs the written steps once, and the numbers go into the
   evaluation with the architecture review of the batch.
2. **Measure now or after "Lighting & looks".** Default: now (today's effects and the lighting prototypes) and again
   after "Lighting & looks" with the same command. Alternative: move this plan after "Lighting & looks" and measure once.

## Review
Revision 1 — self-review (2026-12-20); no structural change, so the `isaqb-software-architect` check found nothing to
decide. Awaiting the owner's approval with the batch.
