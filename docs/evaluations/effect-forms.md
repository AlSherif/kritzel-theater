---
type: Evaluation
title: "The effect forms: twelve materials that stay, come once, burst, hit and trail"
description: "The pictures of plan effect-forms (M5, 2027-01-02, 0 USD): fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves, water, snow and bubbles in five forms by day and at night on made-up drawings; what the owner said on them, and what changed in the two rounds after."
tags: [evaluation, theater, effects, particles, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T08:00:00Z }
---

# The effect forms: twelve materials that stay, come once, burst, hit and trail
Plan [effect-forms](../plans/m5-single-effect-forms.md), T7. Speed: [effects](effects.md), "The effect forms on the Android
tablet emulator".

**How the pictures were made.** The comparison rig (`test/eval/looks/crayon_comparison_test.dart`) plays one script per
pair on the built stage: the demo meadow, two made-up figures, the same moments for every material. Each sheet shows the
five forms, each by day and then at night, six moments in a row; the trail runs up to 4 s. The rig draws the grade with
its fallback (no shader), so light at night looks different on a device (see "On a device").

## What the owner said
On the first sheets of all twelve materials (2027-01-02, verbatim):

> new effects: The sparks are too orange by day. The fire trail should leave a trail on the floor that stays burning a
> bit. Dust should also come up from the floor and linger a bit near the floor maybe. Though the dust looks ok on the
> pics for now. The snow is not great, dont use this grey smoke cloud use white snow maybe a few more particles and i
> little sparkle if possible. The rest looks ok for now

| His words | What changed |
| --- | --- |
| "The sparks are too orange by day" | bright yellow to gold, a nearly white core, a thin golden rim so they read on light paper; orange only in the last fifth of their life; the sparks at night as they were |
| "leave a trail on the floor that stays burning a bit" | small flames stand on the ground where the figure went, burn 1.5 to 2 s, shrink, and end in a few embers, with a faint light at night; behind a figure that flies they stay in the air |
| "come up from the floor and linger a bit near the floor" | the clouds start at the ground line; a third of them is slow and stays low for longer. Still clearly shorter than smoke |
| "dont use this grey smoke cloud use white snow … more particles and … little sparkle" | no cloud; many fine white grains and a few clumps with a thin cool shade, some lie on the ground for a moment; a few glints at the full detail level |

Smoke, hearts, stars, sparkles, paper, leaves, water, bubbles and fire's other forms stayed as they were.

Before that, a first round made the dust sandier, with a soft darker rim and a little longer, and gave `magic:sparkle`
a coloured look by day, because both were hard to see on the first sheets.

![Before and after the owner's words: sparks and the fire trail](effect-forms/round-2-sparks-fire.jpg)

![Before and after the owner's words: dust and snow](effect-forms/round-2-dust-snow.jpg)

## Dust beside smoke
"more like multiple tiny clouds that disperse faster to differentiate it from the smoke" (owner, 2027-01-01).

![Dust on the left, smoke on the right, the five forms by day and at night](effect-forms/dust-beside-smoke.jpg)

## The materials
**Fire**

![Fire in five forms, day and night](effect-forms/fire.jpg)

**Smoke**

![Smoke in five forms, day and night](effect-forms/smoke.jpg)

**Sparks**

![Sparks in five forms, day and night](effect-forms/sparks.jpg)

**Dust**

![Dust in five forms, day and night](effect-forms/dust.jpg)

**Hearts**

![Hearts in five forms, day and night](effect-forms/hearts.jpg)

**Stars**

![Stars in five forms, day and night](effect-forms/stars.jpg)

**Sparkles**

![Sparkles in five forms, day and night](effect-forms/sparkles.jpg)

**Paper**

![Paper in five forms, day and night](effect-forms/paper.jpg)

**Leaves**

![Leaves in five forms, day and night](effect-forms/leaves.jpg)

**Water**

![Water in five forms, day and night](effect-forms/water.jpg)

**Snow**

![Snow in five forms, day and night](effect-forms/snow.jpg)

**Bubbles**

![Bubbles in five forms, day and night](effect-forms/bubbles.jpg)

## On a device
On Android 14 emulators, phone (Pixel 7 size) and tablet (Pixel Tablet size), with the real shader (2027-01-02):

- **The three device tests pass on both:** `effect_forms_test.dart`, `effects_round_2_test.dart` and
  `lights_weather_test.dart`. The first failed once on the phone: its script never ended a trail, and a trail lasts until
  a step ends it or the next scene begins. The test's script ends it now; the app didn't change.
- **Speed:** nothing comes near the plan's limit, no number of pieces was lowered ([effects](effects.md), "The effect
  forms on the Android tablet emulator").
- **At night** the lab's night scenes were looked at on the tablet, `full` only. They always hold a lamp, a window and a
  glowing owl, which alone bleach 0.9 % of the picture to white.

![Night with the real shader on the tablet emulator: hits with snow and with sparks, the fire trail, and the trail as it burns down](effect-forms/night-device.jpg)

| At night, real shader | Picture bleached to white |
| --- | --- |
| no effect playing | 0.9 % |
| a hit with fire, with snow, with sparks | 0.9 to 1.0 % |
| a fire trail behind one walker, past the glowing owl | 1.2 to 1.4 % |
| trails of fire, sparks and snow at once, the glowing owl beside the lamp | up to 3.2 % |

Snow stays white and keeps its shape, sparks are fine streaks, and the fire trail's flames read as flames and light the
grass softly. What bleaches is the known case: a lamp, a glow and fire in one place add up in the stage's shader. Since
then each light [takes a share of the dark](light-overlap-research.md#as-built) instead. Staying and bursting effects were only looked at as small
pictures; nothing stood out there.

## Open
- The owner's yes on these pictures; the merge waits for it.
- "Measure all" on the owner's low-end tablet, after the merge.
