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
picture to 3 to 4 %. Since 2027-01-02 each light takes a share of the dark instead of being added up, so nothing bleaches
and fires keep their strength beside each other ([as built](light-overlap-research.md#as-built)). Before that came:

### The soft light limit (2027-01-02)
The owner found it better but not quite right (2027-01-02); it is replaced, see
[how engines do it, four variants and what was built](light-overlap-research.md).

![Before and after the limit: a lamp, a glow and two fires; a drawn camp with a fire and a lantern](effect-looks/soft-light-limit.jpg)

The shader limited practicals where they overlap. Left before, right
after, with the real shader at the same moment (`test/eval/looks/light_pictures_test.dart`, run with
`--enable-impeller`; made-up drawings only). "White" counts pixels whose three channels are all 250 or more.

| Scene (1600 × 900) | White before | White after | Pixels changed |
| --- | ---: | ---: | ---: |
| Lamp, glow and two fires at night | 2.41 % | 0.79 % | 14.5 % |
| Four lights overlapping: red, blue, green, warm | 13.74 % | 6.73 % | 30.4 % |
| The drawn night camp: fire and lantern | 0 | 0 | 28.0 % |
| A room at night: lit window, lamp, candle | 0 | 0 | 7.5 % |
| One lamp, one glow or one fire at night; a campfire with six figures | 0 | 0 | none |
| Pitch black with a lamp; sunset | 0 | 0 | none |
| Sunny day; a day with a lamp's glow | 39.33 %; 32.52 % | the same | none |

What stays white in the first scene is the drawn moon and the owl's magic glow: they are drawn above the grade.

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
