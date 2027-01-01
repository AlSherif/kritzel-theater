---
type: Evaluation
title: "The effect looks: lit paper and light beside the paper and crayon cut-outs"
description: "The comparison of plan effect-looks (M5, 2027-01-01, 0 USD): hearts, confetti, leaves, wind, the built-in impact, fireflies, rising stars, magic and smoke before and after, and the new fire, dust, smoke, sparks, impacts and trails, by day and at night on made-up drawings; what the reading of the frames found and what was tuned once before the old looks were deleted."
tags: [evaluation, theater, effects, particles, paper, fire, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-01T22:30:00Z }
---

# The effect looks: lit paper and light beside the paper and crayon cut-outs
Plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md), T5. The owner saw six pictures of the new looks
before this comparison ("The pictures look good."), so the looks were kept and only refined. The old looks are deleted;
this page is their last record. Speed: [effects](effects.md), "The new effect looks on the Android tablet emulator".

**How the pictures were made.** The comparison rig (`test/eval/looks/crayon_comparison_test.dart`) plays one script per
kind on the built stage: same scene, same made-up drawings, same steps and moments in both looks; only the look differs.
Each strip shows six frames in a row in time. "New" is the look after the tuning. The rig draws the grade with its
fallback (no shader), so the light of fires is softer on a device.

## What the reading found
Read by the executing session against the plan's points (lit side, dark side, bright edge, turning, glint, night
colours); the owner let it run on Opus instead of a Fable subagent (2027-01-01).

| Point | Found | Done |
| --- | --- | --- |
| Lit side, dark side, bright edge, glint | read well on paper by day | kept |
| Night colours | confetti, leaves and wind sank into the night | paper takes more of the night sky's light; in pitch black it stays dark |
| Turning | a piece showed its thin edge for a quarter of the time, so leaves and wind looked like slivers | pieces linger on their faces (about a seventh of the time on edge) |
| The built-in impact | scraps small, pale and close together | larger, faster, further apart |
| Fires beside each other at night | on a device their lights added up and burned the sky white | they share their light |
| Fire, bursts, smoke, fireflies, stars, magic | read well by day and at night | kept |

**Left as it is:** a trail draws in front of every figure, so it covers a face for a moment when a figure turns round; a
leaf's back is paler than its front. At night leaves are still quieter than the old cut-outs, which ignored the light.

## Fires beside each other, on a device
![Two fires, a lamp and a glow at night: left without, right with shared light](effect-looks/night-fires-shared-light.jpg)

The developer lab's first scene of the effect looks on an Android 14 tablet emulator with the real shader: a lamp and a
glow with two fires beside them, left without and right with the shared light. Pure white went from 6 to 7 % of the
picture to 3 to 4 %. It is not gone: the grade still adds lamps and glows up, and sharing those as well would change
every night scene with a lamp.

## Decided: the built-in impact is paper
Paper scraps or sparks as before: the owner saw both, by day and at night, and chose the paper scraps (2027-01-01).
`impact:sparks` still plays sparks where a story asks for them.

## Paper
**Hearts**

![Hearts: day and night, six moments](effect-looks/hearts.jpg)

**Confetti**

![Confetti: day and night, six moments](effect-looks/confetti.jpg)

**Leaves**

![Leaves: day and night, six moments](effect-looks/leaves.jpg)

**Wind**

![Wind: day and night, six moments](effect-looks/wind.jpg)

**The built-in impact**

![The built-in impact: day and night, six moments](effect-looks/impact.jpg)

## Light and smoke
**Fireflies**

![Fireflies: day and night, six moments](effect-looks/fireflies.jpg)

**Rising stars**

![Rising stars: day and night, six moments](effect-looks/stars.jpg)

**The magic stream**

![The magic stream: day and night, six moments](effect-looks/magic.jpg)

**The built-in smoke**

![The built-in smoke: day and night, six moments](effect-looks/smoke.jpg)

## The new effects
They had no look before.

**`fire` as flames on a spot**

![`fire` as flames on a spot: day and night, six moments](effect-looks/fire-flames.jpg)

**`fire` on a figure**

![`fire` on a figure: day and night, six moments](effect-looks/fire-figure.jpg)

**`fire` as breath**

![`fire` as breath: day and night, six moments](effect-looks/fire-breath.jpg)

**`fire` as a burst**

![`fire` as a burst: day and night, six moments](effect-looks/fire-burst.jpg)

**`dust`**

![`dust`: day and night, six moments](effect-looks/dust.jpg)

**`smoke`, lasting**

![`smoke`, lasting: day and night, six moments](effect-looks/smoke-lasting.jpg)

**`sparks`**

![`sparks`: day and night, six moments](effect-looks/sparks.jpg)

**`impact:dust`**

![`impact:dust`: day and night, six moments](effect-looks/impact-dust.jpg)

**`impact:smoke`**

![`impact:smoke`: day and night, six moments](effect-looks/impact-smoke.jpg)

**`impact:sparks`**

![`impact:sparks`: day and night, six moments](effect-looks/impact-sparks.jpg)

**`trail:fire`**

![`trail:fire`: day and night, six moments](effect-looks/trail-fire.jpg)

**`trail:smoke`**

![`trail:smoke`: day and night, six moments](effect-looks/trail-smoke.jpg)

**`trail:dust`**

![`trail:dust`: day and night, six moments](effect-looks/trail-dust.jpg)

**`trail:sparks`**

![`trail:sparks`: day and night, six moments](effect-looks/trail-sparks.jpg)
