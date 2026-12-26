---
type: Decision
title: "ADR-0007: Theater stage: fixed 16:9, 1600 × 900, letterbox, landscape while playing"
description: The theater plays every story on a fixed 16:9 stage of 1600 × 900 logical units, letterboxed into any screen and locked to landscape while playing; figures are 35 % of the stage height, captions are a Flutter overlay, and the runner/port split from timeline-runner stays.
tags: [adr, theater, stage, player, story-model]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-08T20:00:00Z }
---

# ADR-0007: Theater stage: fixed 16:9, 1600 × 900, letterbox, landscape while playing
Status: accepted (approved by the owner with the plan [flame-player](../../plans/m1-script-player-3-flame-player.md), 2026-12-08).

## Context
A script places figures with `StagePoint`s, normalized to 0..1 on both axes (ADR-0003). The stored numbers only get
a meaning once the stage has a shape: the same story must look the same on a 19.5:9 phone, a 4:3 iPad and anything
between, in the story library today and in a `.story` file opened on another device years later. Kids watch on
phones as often as on tablets, and the parent and child hold the device together.

Forces: stored stories must not change their look per device; the stage should use as much of a phone screen as
possible; text must stay readable on a small phone; the player should stay simple (one coordinate system for
figures, scenery and transitions).

## Options
1. **Fixed 16:9 stage, letterboxed.** Fits phones in landscape with small side bars; 4:3 tablets get bars top and
   bottom. Every device shows the same composition.
2. **Fixed 4:3 stage, letterboxed.** Fits tablets exactly, but wastes about a quarter of a phone's width.
3. **Adaptive stage** (aspect follows the screen). Uses every pixel, but a stored point lands on different scenery per
   device, figures can leave the visible area, and scenery composition (canvas items, travels) can't be designed.

## Decision
- **Stage:** fixed 16:9, logical size 1600 × 900. A `StagePoint(x, y)` maps to (x·1600, y·900); y is a figure's foot
  line. The stage box is the largest 16:9 rectangle that fits the screen, centered; the rest is a dark letterbox. The
  Flame camera uses a fixed 1600 × 900 resolution.
- **Orientation:** landscape (both directions) and immersive mode while the theater is open, restored to the app
  defaults on close. Where the platform ignores the lock (iPadOS for apps that support multitasking, Android 16 on
  large screens) the letterboxed stage still fits a portrait screen.
- **Figures:** base height 35 % of the stage height (315 units), width from the sprite's aspect, anchored at the foot
  point; `ScaleStep` multiplies the base size. Sprites face right; `Facing.left` mirrors them.
- **Captions:** a Flutter overlay inside the stage box (bottom band, about 5 % of the stage height as font size, at
  most three lines), not Flame text, for real text layout, fonts and the system text size (capped).
- **Runner and stage stay split:** the pure `TimelineRunner` plays through `StagePort` (implemented by the Flame game)
  and `VoiceSource`, as decided in [timeline-runner](../../plans/m1-script-player-2-timeline-runner.md); all timing runs on the stage
  clock.

## Consequences
- A stored story looks the same on every device; scenery and figures can be composed once.
- Tablets show bars above and below the stage; phones show narrow bars at the sides.
- The aspect ratio is part of what a stored story means: changing it later changes how every stored story looks and
  needs a format decision (version bump with a migration that maps old points), not just a code change.
- The base figure height and the caption size are tunable constants in the theater; changing them changes the look
  of stored stories, not their data.
- **Note (2026-12-26, plan [lights-quick-wins](../../plans/m5-single-lights-quick-wins.md)):** the letterbox is
  black (`#000000`). In a scene whose backdrop is a picture, the picture's rectangle inside the stage is the stage
  opening: the stage paints the same black beside it (`StageOpeningMask`), and a figure told to rest beside it stands
  at its edge (`restInOpening`). The 16:9 stage, its units and the stored points are unchanged (no format change); a
  zoom for tall pictures is planned later.
