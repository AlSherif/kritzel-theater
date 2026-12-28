---
type: Decision
title: "ADR-0037: The stage adapts its detail to the measured device speed"
description: "Accepted - the stage measures its own raster times against the display's frame length and plays at one of three detail levels (full, lean, minimal): shadow bakes and ovals, the figures' lit edge, particle counts, glints, splashes and blurred glows follow the level. The level is a device preference, never part of a story, and the story's meaning (what is lit, what the weather is) is the same at every level."
tags: [adr, theater, performance, shadows, effects, devices, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
---

# ADR-0037: The stage adapts its detail to the measured device speed
Status: **accepted** 2026-12-26 with the owner's approval of the batch "Lights & stage" ("alright as recommended";
proposed 2026-12-25; plan
[lit-figures-and-shadows](../../plans/m5-lights-stage-3-lit-figures-and-shadows.md), used by
[weather-renderers](../../plans/m5-lights-stage-5-weather-renderers.md)).
Checked with `isaqb-software-architect` in planning mode. Beside [ADR-0022](0022-story-script-format-v2.md) (the
particle caps 300 and 150) and [ADR-0036](0036-the-stages-light-is-one-rig.md).

## Context
The first measurement on a real low-end Android tablet (VALE V10E, 55 Hz, 18.2 ms a frame, 2026-12-25;
[effects](../../evaluations/effects.md#a-real-low-end-android-tablet-2026-12-25)): the raster thread is the limit;
heavy combinations take 28–40 ms raster p90, every shadow case but the dark room 19.6–24.0 ms. Plan shadows named
fallbacks (half-resolution bakes, oval contact shadows beyond four figures) but nothing switches them on. An iPad
plays the same cases in under 9 ms. A fixed budget is either wasteful on the iPad or too slow on the tablet.

## Options
1. **One fixed budget for all devices** (the tablet's). Simple; the good devices lose the glints, the soft shadows
   and the full rain for nothing.
2. **A list of device models.** Exact for known devices, wrong for the thousands of others, and a list to maintain.
3. **Measure and adapt (chosen).** The stage knows its own frame times.
4. **A setting only.** Families would have to diagnose a slow stage themselves.

## Decision
- **Three levels**, `StageDetail` (`theater/effects/domain/stage_detail.dart`, pure): `full`, `lean`, `minimal`. What
  each level changes is one table in that file (`DetailBudget`): shadow bakes (full size, half size, ovals), ovals
  beyond four figures from `lean`, the figures' lit edge (edge and halves, edge only, none), the factor on particle
  counts (1, 0.6, 0.35; within ADR-0022's caps), glints and splashes (on, off, off), blurred glow passes (on, on, off),
  practical lights (6, 4, 3).
- **The meter** (`stage/presentation/stage_pace.dart`): while a show plays it reads the engine's frame timings
  (`SchedulerBinding.addTimingsCallback`, `FrameTiming.rasterDuration`) and the display's refresh rate. Over windows
  of 120 frames: a raster p90 above 0.9 of a frame steps one level down; a level changes at most once per window and
  only at a scene change or after a window without a running one-shot, so nothing pops mid-effect. It never steps up
  during a show.
- **The level is kept per device** (`StagePreferences`: `theater.stage.detail`, with the app version that measured
  it): the next show starts there. After three shows in a row whose raster p90 stayed under 0.6 of a frame the next
  show starts one level up. A new app version starts one level up once (renderers change).
- **Never part of a story.** A story, a stage set or an export carries no level; the same script is lit the same way
  and has the same weather at every level. Reduced motion and the audience limits are separate and apply first.
- **Visible to developers and tests:** `TheaterProbe` reports the level; the developer labs can pin one; "Measure
  all" runs each case at each level and reports them apart. No family-facing setting in this batch.

## Consequences
- The low-end tablet's acceptance is a number: at `lean` every shadow case and the rig's cases stay at or under
  18.2 ms raster p90, at `minimal` every case of "Measure all" but the cap combinations.
- Every new renderer states what it does at each level (a column in the effects catalog).
- A show's first seconds on a new slow device run at `full` until the first window has been measured (about 2 s);
  the level kept from then on avoids it.
- The epilepsy setting (a later task) is a different axis: it limits what is shown for safety, whatever the speed.

## Note: what was built (2026-12-27)
Built by plan [lit-figures-and-shadows](../../plans/m5-lights-stage-3-lit-figures-and-shadows.md): the levels and the
table in `theater/effects/domain/stage_detail.dart` (`StageDetail`, `DetailBudget`, `nextDetail`, `startDetail`, pure
Dart), the meter `StagePace` in `theater/stage/presentation/stage_pace.dart` (owned by `TheaterScreen`, fed by
`SchedulerBinding.addTimingsCallback`), the kept level with its app version and the count of good shows in
`StagePreferences`, the app version as the constant `stageAppVersion` (a test keeps it equal to `pubspec.yaml`; no new
dependency). A pending step down waits for a scene change or for a window that ends while nothing one-shot runs (no
opening, change, pan or travel, no sparkle burst). The level is written only after a show that measured at least one
window, so `flutter test` and a show left in its first seconds keep it. Consumed so far: the shadows (bake size, ovals)
and the figures' light; the particles, glints, blurred glows and practicals by plans light-sources-and-shapes and
weather-renderers. The tablet's numbers per level (2026-12-28, review H9; [effects](../../evaluations/effects.md#lights--stage-on-the-low-end-tablet-2026-12-28)):
everyday scenes keep the 55 Hz pace at every level, `full` included; the acceptance above is not met as written,
because fog, shadow areas, a looming shadow and the 300-cap combinations stay at 25–39 ms raster p90 at every level
(the levels don't thin them yet), and because a raster p90 near the frame length also counts cases that keep the
screen's pace. Follow-ups: the levels thin those layers too, and the acceptance adds the frames delivered (at least
95 % of the screen's pace).
