---
type: Evaluation
title: "Weather without crayon: rain, snow, sparks, clouds and forked lightning"
description: "Research for the batch 'Lights & stage' (2026-12-25, 0 USD): how rain, snow, sparks and lightning look in nature and how games and film draw them, what the stage takes from that, a renderer recipe per effect with its particle counts at three detail levels, and a live mock-up on a private artefact page. The owner asked for rendered, glittering rain and snow, sparks without crayon, no clouds unless drawn, and forked lightning for strong storms."
tags: [evaluation, theater, effects, weather, rain, snow, sparks, lightning, clouds, research, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
---

# Weather without crayon: rain, snow, sparks, clouds and forked lightning

Research and a mock-up for plan [weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md), 2026-12-25.
Cost 0 USD; web sources and a browser canvas, no app code and no measurement on a device. The owner (FIRST_DRAFT.md,
"Lights round (owner, 2026-12-25)"): "I am not sure if we want that crayon look at all. some beautifully rendered
glittering rain and snow might be nicer, spark definitely no crayon"; clouds "the only thing where it may be okay …
or maybe we don't even need to show clouds if none were drawn"; "for super special effects or scary strong storms
some forked lightning would be great".

- **Mock-up** (private to the owner): https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo. One stage with a made-up
  sample drawing (the sample pack's boats): the time slider moves the sun and the shadows; rain, downpour, snow and
  a thunderstorm; sparks on click; forked lightning; a drawn cloud that darkens and drifts; stars as point lights;
  pitch black; the three detail levels. Its source is kept locally in `../kritzel-theater-work/lights-stage/page/`.
- **What it is not:** the app's pixels. The canvas shows the model, the motion and the look to aim for; the app's
  renderers are Flame components drawing sprites from an atlas.

## Today
Rain is 140 blue paper drops or crayon dashes of one size and speed, snow 110 paper flakes, a sparkle 70 paper stars
and dots (crayon: stars and flakes), clouds seven large paper shapes drifting over the cast, lightning a zigzag strip
(a forked variant exists as `lightning.forked`, drawn as a flat strip with a glow). Nothing takes the scene's light
(`effects/presentation/paper_particles.dart`, `weather_extras.dart`, `paper_shapes.dart`).

## Findings

| Effect | What the references say | What the stage takes |
| --- | --- | --- |
| Rain | A drop is seen as a streak: its length is its speed times the exposure of the eye or camera; drops fall at about 2 m/s (drizzle) to 9 m/s (large drops); a drop is brighter than a dark background because it refracts the sky, and its brightness depends little on what is behind it (Garg and Nayar). Rain drawn as stretched particles looks wrong when it ignores the scene's light; splashes and ripples where it lands sell it (Tatarchuk). Games layer it by depth (PC Gamer) | Streaks, not drop shapes; length from speed; three depth layers; the colour from the rig's sky ambient, brightened by lightning; a few glints; splash rings where the near layer lands |
| Snow | Flakes fall at about 0.5 to 1.5 m/s and drift (Eos); depth comes from layers that differ in size, speed and focus, large soft discs reading as flakes near the lens (the multilayer snowfall shader, compositing practice) | Soft discs in three layers, the near one large and faint; sway; a flake sparkles for about a tenth of a second in the key's colour when it "turns" |
| Sparks | Stretch along the velocity, additive blending, a colour ramp over the lifetime from white hot to red, gravity (GameDev.net, Real Time VFX, Defold's particle manual) | Streak sprites with `BlendMode.plus`, colour by age, gravity and drag; the burst is a short practical light of the rig |
| Magic sparkle | The same additive glints, but slow: four-point stars that fade in and out, with tiny drifting points | Glints from the same atlas, in the effect's tint (gold by default) |
| Forked lightning | A stepped leader grows down in jumps and branches; the return stroke carries more than 99 % of the light; after 20 to 50 ms dart leaders reuse the channel without branches, which is the flicker; a flash has 3 or 4 strokes on average (US National Weather Service, Government of Canada). Games build the path by midpoint displacement with the offset halved per level and forks spawned along it, drawn additively with a glow (Tuts+, Krazydad) | One path per flash (six levels, forks at a quarter of the joints, shorter and dimmer), drawn as glow, body and core; the first stroke shows the forks, one or two weaker strokes repeat the channel; the flash is the rig's lightning light over the whole stage |
| Clouds | The owner: none unless drawn | The sky's top darkens (the rig's sky band); a drawn cloud darkens and drifts (plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)) |

**Flashing.** The stage keeps today's rule (`ThunderRules`: "no strobe: well under three flashes a second") and
WCAG 2.3.1's threshold of three flashes in any one second: a bolt has at most three strokes, the later ones dimmer,
and bolts are at least 2.5 s apart; with reduced motion one soft flash without a bolt's flicker; young children get
sheet lightning (the gentle variant) as today. The epilepsy setting (`TASKS.md`) will cap this further.

## Recipes

| Effect | Sprites (one weather atlas, built once) | Blend | Layers | Count at full, lean, minimal |
| --- | --- | --- | --- | --- |
| Rain | a soft streak with a bright head; a splash ring (4 frames) | screen | far (0.5× speed and size, behind the figures), middle, near (1.6×) | 150, 90, 50 (drops and splashes together, within ADR-0022's cap of 150 per effect) |
| Downpour, storm rain | the same, longer and slanted (0.18 and 0.34) | screen | the same | 150, 90, 50, with the storm's wind |
| Hail | a small white pellet with a highlight, one bounce | source over | near and middle | 110, 65, 40 |
| Snow | a soft disc at three focus levels; a four-point glint | screen | far, middle, near (2.1×, faint) | 140, 85, 45 |
| Sparks | a streak; a hot dot | plus | one | 70, 45, 25 per burst |
| Sparkle | the glint; a point | plus | one | 70, 45, 25 per burst |
| Lightning | no sprite: a path baked once per flash into two half-size images (channel, forks) | plus | above the grade | up to 6, 4, 2 forks; no glow blur at minimal |
| Fog | three very large soft discs drifting over the rig's veil | screen | one | 3, 3, 0 |

Every layer is one `drawRawAtlas` call (as `PaperParticles` does today), so rain costs three draw calls. Glints and
splashes are off below `full` (ADR-0037).

## Recommendation
Build the recipes as plan weather-renderers describes, measure them on the low-end tablet at each detail level, and
let the owner compare the app with the mock-up on a phone and a tablet. Open for the owner: whether the remaining
paper and crayon kinds (hearts, confetti, leaves, fireflies, the rainbow) keep their crayon variant (the plan's
question).

## Sources
- Natalya Tatarchuk, "Artist-directable real-time rain rendering in city environments", SIGGRAPH 2006:
  https://advances.realtimerendering.com/s2006/Tatarchuk-Rain.pdf
- Kshitiz Garg and Shree Nayar, "Photometric model of a rain drop" (Columbia technical report) and "Vision and rain"
  (IJCV 75, 2007): https://www.cs.columbia.edu/CAVE/publications/pdfs/Garg_TR04.pdf; secondary: "Rain rendering for
  evaluating and improving robustness to bad weather", https://arxiv.org/pdf/2009.03683
- PC Gamer, "How developers make perfect rain in games": https://www.pcgamer.com/how-developers-make-perfect-rain-in-games
- Godot Shaders, "Multilayer snowfall shader": https://godotshaders.com/shader/multilayer-snowfall-shader/
- Eos, "Moving at the speed of snow": https://eos.org/articles/moving-at-the-speed-of-snow
- GameDev.net, "Sparks effect": https://gamedev.net/forums/topic/643071-sparks-effect/
- Real Time VFX forum, "Looking for Paragon VFX" (sparks stretched by speed): https://realtimevfx.com/t/looking-for-paragon-vfx/10990
- Defold manual, "Particle FX": https://defold.com/manuals/particlefx/
- Tuts+, "How to generate shockingly good 2D lightning effects":
  https://code.tutsplus.com/how-to-generate-shockingly-good-2d-lightning-effects-in-unity-javascript--cms-22174t
- Krazydad, lightning by midpoint displacement: https://krazydad.com/bestiary/bestiary_lightning.html
- US National Weather Service, "Understanding lightning: continuing current, dart leaders": https://www.weather.gov/safety/lightning-science-dart-leaders
- Government of Canada, "How lightning works": https://www.canada.ca/en/environment-climate-change/services/lightning/science/how-lightning-works.html
- W3C, WCAG 2.2, success criterion 2.3.1 "Three flashes or below threshold": https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html
