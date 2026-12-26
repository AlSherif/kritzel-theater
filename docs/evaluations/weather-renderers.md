---
type: Evaluation
title: "Weather without crayon: rain, snow, sparks, clouds, forked lightning and a rainbow of light"
description: "Research for the batch 'Lights & stage' (2026-12-25, 0 USD): how rain, snow, sparks and lightning look in nature and how games and film draw them, what the stage takes from that, a renderer recipe per effect with its particle counts at three detail levels, and a live mock-up on a private artefact page. The owner asked for rendered, glittering rain and snow, sparks without crayon, no clouds unless drawn, and forked lightning for strong storms. Added 2026-12-26: a rainbow made of light (how real bows look, how games draw them, the stage's recipe), and pitch black (how film, theatre and games show darkness with readable figures; the contour glow and the lamp's short reach with their numbers)."
tags: [evaluation, theater, effects, weather, rain, snow, sparks, lightning, rainbow, clouds, darkness, research, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T12:00:00Z }
---

# Weather without crayon: rain, snow, sparks, clouds, forked lightning and a rainbow of light

Research and a mock-up for plan [weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md), 2026-12-25.
Cost 0 USD; web sources and a browser canvas, no app code and no measurement on a device. The owner (FIRST_DRAFT.md,
"Lights round (owner, 2026-12-25)"): "I am not sure if we want that crayon look at all. some beautifully rendered
glittering rain and snow might be nicer, spark definitely no crayon"; clouds "the only thing where it may be okay …
or maybe we don't even need to show clouds if none were drawn"; "for super special effects or scary strong storms
some forked lightning would be great". Added on 2026-12-26 after the owner's follow-up
(FIRST_DRAFT.md, "Lights & stage: the owner's follow-up (2026-12-26)"): "if possible add a rainbow effect based on
lighting, multicolored shimmering arcs like a real rainbow? no figures/sprites unless prop or figure by the families,
in that case it is used and emanates": the section "The rainbow" below, its recipe row and its sources.

- **Mock-up** (private to the owner): https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo. One stage with a made-up
  sample drawing (the sample pack's boats): the time slider moves the sun and the shadows; rain, downpour, snow and
  a thunderstorm; sparks on click; forked lightning; a drawn cloud that darkens and drifts; stars as point lights;
  pitch black; the three detail levels; since 2026-12-26 a rainbow (a button, and by itself when rain turns to clear
  in the morning or from the afternoon on) and the new pitch black ("Pitch black" with the lighthouse lamp lit: the
  figures' soft contour glow and a lamp with a short reach; see "Pitch black" below). Its source is kept locally in `../kritzel-theater-work/lights-stage/page/`.
- **What it is not:** the app's pixels. The canvas shows the model, the motion and the look to aim for; the app's
  renderers are Flame components drawing sprites from an atlas.

## Today
Rain is 140 blue paper drops or crayon dashes of one size and speed, snow 110 paper flakes, a sparkle 70 paper stars
and dots (crayon: stars and flakes), clouds seven large paper shapes drifting over the cast, lightning a zigzag strip
(a forked variant exists as `lightning.forked`, drawn as a flat strip with a glow). Nothing takes the scene's light
(`effects/presentation/paper_particles.dart`, `weather_extras.dart`, `paper_shapes.dart`). The rainbow
(`PaperRainbow`) is seven flat bands with a wide blur drawn "once" for its glow; "rainbow glowing" stalls 1.3 s on
its first use on the low-end tablet ([effects](effects.md#a-real-low-end-android-tablet-2026-12-25)), and the crayon
style redraws it as crayon strokes.

## Findings

| Effect | What the references say | What the stage takes |
| --- | --- | --- |
| Rain | A drop is seen as a streak: its length is its speed times the exposure of the eye or camera; drops fall at about 2 m/s (drizzle) to 9 m/s (large drops); a drop is brighter than a dark background because it refracts the sky, and its brightness depends little on what is behind it (Garg and Nayar). Rain drawn as stretched particles looks wrong when it ignores the scene's light; splashes and ripples where it lands sell it (Tatarchuk). Games layer it by depth (PC Gamer) | Streaks, not drop shapes; length from speed; three depth layers; the colour from the rig's sky ambient, brightened by lightning; a few glints; splash rings where the near layer lands |
| Snow | Flakes fall at about 0.5 to 1.5 m/s and drift (Eos); depth comes from layers that differ in size, speed and focus, large soft discs reading as flakes near the lens (the multilayer snowfall shader, compositing practice) | Soft discs in three layers, the near one large and faint; sway; a flake sparkles for about a tenth of a second in the key's colour when it "turns" |
| Sparks | Stretch along the velocity, additive blending, a colour ramp over the lifetime from white hot to red, gravity (GameDev.net, Real Time VFX, Defold's particle manual) | Streak sprites with `BlendMode.plus`, colour by age, gravity and drag; the burst is a short practical light of the rig |
| Magic sparkle | The same additive glints, but slow: four-point stars that fade in and out, with tiny drifting points | Glints from the same atlas, in the effect's tint (gold by default) |
| Forked lightning | A stepped leader grows down in jumps and branches; the return stroke carries more than 99 % of the light; after 20 to 50 ms dart leaders reuse the channel without branches, which is the flicker; a flash has 3 or 4 strokes on average (US National Weather Service, Government of Canada). Games build the path by midpoint displacement with the offset halved per level and forks spawned along it, drawn additively with a glow (Tuts+, Krazydad) | One path per flash (six levels, forks at a quarter of the joints, shorter and dimmer), drawn as glow, body and core; the first stroke shows the forks, one or two weaker strokes repeat the channel; the flash is the rig's lightning light over the whole stage |
| Clouds | The owner: none unless drawn | The sky's top darkens (the rig's sky band); a drawn cloud darkens and drifts (plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)) |

## The rainbow (2026-12-26)

**What a real rainbow is** (Wikipedia; UNSW Physclips; the University of Texas lecture notes; Physics World;
Atmospheric Optics):
- The primary bow is a circle of about 42° around the antisolar point, the point opposite the sun on the line from
  the sun through the viewer's eye: red at 42.4° on the outside, blue to violet at 40.6° on the inside. The bow is
  about 2° wide.
- The secondary bow lies about 10° outside it, at 50° to 53°, with the colours reversed (red inside). It is fainter:
  its light is reflected twice inside the drop and spread over a larger arc.
- Alexander's band: the sky between the two bows is darker, because no light leaves the drops at those angles. The
  sky inside the primary bow is brighter than outside it.
- Supernumerary bands: faint pastel fringes of pink, purple and green just inside the violet edge, from interference;
  clear only when the drops are small and alike.
- It needs the sun behind the viewer, low in the sky, and rain in front. With the sun higher than about 42° no bow
  stands above the horizon. From the ground at most half the circle shows, at sunrise or sunset.
- It comes and goes with the shower and the sun, and parts of it brighten and fade as the rain moves through. A
  moonbow is the same bow by moonlight and looks nearly white to the eye.

**How games and renderers draw it:**
- A lookup texture indexed by the angle between the view ray and the sun, computed once from Mie or Airy theory (a
  "Lee diagram"), added where there is moisture in the air: NVIDIA's "Rainbows and fogbows" demo. Sadeghi and others
  simulate the bow from Lorenz-Mie theory with non-spherical drops for film quality; that is the far end, not for a
  stage.
- A gate on the weather: a Skyrim weather mod shows its bows after a change from rain to clear when the sun is low;
  Cinema 4D's physical sky ties the bow to moisture and recommends "unobtrusive, transparent rainbows".
- On a flat stage the bow's arc is known, so the lookup shrinks to one colour ramp across the bow's width, drawn
  along the arc.

**What the mock-up taught.** A bow that is only added light (a screen blend) is invisible on a child's drawing:
the paper is already white. Light on paper shows as colour only when the other colours are taken away, which is
also the rig's rule (the drawing is multiplied by the light, ADR-0036). So the bow **tints the light** (multiply)
and a second, weaker pass **glows** (screen) for dark pictures and the night.

**What the stage takes:**

| From nature | On the stage |
| --- | --- |
| Opposite the sun | Opposite the key light: the bow's centre is mirrored from the key's side; a low key gives a high bow, a high key a low one |
| 42°, about 2° wide | The main bow's radius is 0.56 of the picture's height; its width 10 % of the radius (twice nature's share, to read on a phone) |
| Red outside, violet inside | The ramp's order; soft edges, no hard stripes |
| A second bow at 51°, reversed, fainter | At 51 ÷ 42 = 1.21 times the radius, reversed, at about a third of the strength; on a fast device, and always in the variant "glowing" |
| Alexander's band, the brighter inside | A blue grey at 0.09 between the bows (multiply); the glow pass lifts the inside a little |
| Supernumerary fringes | Four pale fringes inside the violet edge, in "glowing" on a fast device |
| Needs sun and rain, a sun under 42° | By itself only when rain ends into fair weather under a key lower than 42° (morning, afternoon, golden hour, sunset); never at noon. A story may ask for one at any time |
| Comes and goes, uneven | Fades in over 1.5 s and out over 2.5 s; its brightness wanders along the arc (0.1 to 0.2 Hz) |
| A moonbow is nearly white | Under a moon key the colours are mixed 0.6 toward white |
| | A rainbow the family drew is used in its place and glows (the scan's light word `rainbow` exists since plan glow-tags) |

**Flashing.** The stage keeps today's rule (`ThunderRules`: "no strobe: well under three flashes a second") and
WCAG 2.3.1's threshold of three flashes in any one second: a bolt has at most three strokes, the later ones dimmer,
and bolts are at least 2.5 s apart; with reduced motion one soft flash without a bolt's flicker; young children get
sheet lightning (the gentle variant) as today. The epilepsy setting (`TASKS.md`) will cap this further.

## Pitch black: darkness with readable figures (2026-12-26)
The owner (FIRST_DRAFT.md, "Lights & stage: pitch black and the approval (2026-12-26)"): "The outlines for pitch
black dont look good. what we want is a very dark scene with the figures having a light faint glow or emanation
around the contours, but light should still work, if there is a light source it will still light the area, it will
just struggle vs the missing ambient light and maybe not reach as far. this should be similar to dark room." Web
sources, 0 USD; the look is built by plan [light-sources-and-shapes](../plans/m5-lights-stage-4-light-sources-and-shapes.md),
"Darkness with a source".

**How films, theatre and games show darkness:**
- **Never black.** A night scene lit with no light is a black screen; the craft is to keep it reading as night while
  the audience sees what the story needs. Night light is hard, has a source, and falls off with distance: what is
  near the lamp is bright, the rest is dark (Videomaker).
- **A light on the edge.** A rim light stands behind the subject and "exposes the outline or rim of the subject with
  light"; against a dark background it is what separates a figure from it (StudioBinder, with *The Hateful Eight*'s
  dark cabin; rim lights are "a favorite for lighters of the night", Videomaker). In day for night the sun itself is
  used as the rim light, the picture is underexposed and tinted blue (Wikipedia, "Day for night").
- **Theatre.** A stage rarely goes fully dark with actors on it: a "blue-out" is "a fade to blue backlight only",
  called "better than a full blackout", and a back light is there "to sculpt and separate" actors from the background
  (Theatrecrafts glossary).
- **Why the leftover light is cool.** In dim light the eye's rods take over; they are most sensitive to blue-green
  and see almost no colour (the Purkinje effect, Wikipedia). Film made blue its sign for night; newer films grade
  moonlight to a silvery grey or grey-green (Neil Oseman, "The colour of moonlight").
- **Silhouette games.** Limbo and its relatives show black figures that stay readable only by their shape, against a
  ground that is a little lighter (Giant Bomb, "Silhouetted 2D"). INSIDE builds its dark scenes from hand-placed
  decals for rim light, bounce and shadows, and uses no real point-light shadows because they "would have been much
  too expensive" (Playdead, "The lighting of INSIDE"): the look is placed, cheap light, not simulation.
- **Lights that fight the dark.** A point light's brightness falls with the square of the distance; real-time
  renderers bound it with a radius so that it is exactly zero there. One such function, with s the distance over
  the radius and F the steepness, is A × (1 − s²)² ÷ (1 + F × s²): bright at the lamp, steep, zero at the radius
  (lisyarus; Yuksel's nonsingular point light for the same problem near the lamp).

**What the stage takes from it:**

| From the references | On the stage | Number |
| --- | --- | --- |
| Never black; the leftover light is cool | the ambient pair of `pitchBlack` | `#06070B` (sky), `#0A0B11` (ground): luminance about 0.03, a fifth of the dark room's |
| A rim light separates the figure from the dark | a soft glow along each figure's contour: its mask blurred and baked once, thinned inside the figure, drawn with a plus blend above the grade | colour `#AFC0E6`; 0.25 at the contour, 0.4 for the speaker; sigma 1.2 % of the stage height, visible about 3 % |
| Silhouettes read by their shape | the figure itself stays dark inside the glow | the glow inside the figure at a fifth |
| Light has a source and falls off | point practicals keep working with a shorter reach and a steeper fade | reach × 0.7; (1 − s²)² ÷ (1 + 4 s²): 0.70 at a quarter of the reach, 0.28 at half, 0.06 at three quarters, 0 at the reach |
| What is near the lamp is bright | a figure inside the reach is lit by the pass like the picture; its glow fades | the glow is gone from a light level of 0.4 on |
| A beam is not a bulb | a torch's ellipse and a spot keep their size and hard edge | unchanged |
| Placed, cheap light | no blur, layer or shader per frame: one small baked image per figure | one image draw per figure; one division per practical in the pass |

`darkRoom` uses the same mechanism with its neutral values (reach 1, falloff 0, no contour glow), so its look does
not change. In the mock-up: "Pitch black" with "Lighthouse lamp" on shows the lamp's core and short reach and the
other figures' glows; with the lamp off only the glows are left; lightning and sparks light the stage for their
moment.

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
| Rainbow | no sprite: one colour ramp (256 × 2 pixels, built with the atlas) drawn along the arc as a triangle strip | multiply (tints the light); a second strip with screen at 0.4 (the glow) | behind the figures, inside the grade | no particles; 2, 1, 1 strips of 48, 24, 16 segments; the second bow and the dark band only at full (in "glowing" also at lean) |

Every layer is one `drawRawAtlas` call (as `PaperParticles` does today), so rain costs three draw calls. Glints and
splashes are off below `full` (ADR-0037). The rainbow costs one or two `drawVertices` calls with no blur, no layer
and no shader of its own, and its ramp exists before the show, so its first use has nothing to build.

## Recommendation
Build the recipes as plan weather-renderers describes, measure them on the low-end tablet at each detail level, and
let the owner compare the app with the mock-up on a phone and a tablet. Decided by the owner on 2026-12-26: whether the
remaining paper and crayon kinds (hearts, confetti, leaves, fireflies) keep their crayon variant is decided after
that look. Still open as a default: the rainbow appears by itself after rain unless the owner wants it only when a
story asks.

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
- Wikipedia, "Rainbow" (angles, colour order, the secondary bow, Alexander's band, supernumerary bands, the brighter
  inside, moonbows): https://en.wikipedia.org/wiki/Rainbow
- UNSW Physclips, "Chromatic dispersion, rainbows and Alexander's dark band":
  https://animations.physics.unsw.edu.au/jw/light/chromatic_dispersion_rainbows_Alexanders_dark_band.htm
- Richard Fitzpatrick (University of Texas), lecture notes on the rainbow's angles and colours:
  https://farside.ph.utexas.edu/teaching/316/lectures/node131.html
- Physics World, "The subtlety of rainbows" (no bow with the sun above 42°; the fainter secondary):
  https://physicsworld.com/a/the-subtlety-of-rainbows/
- Physics Today, letter "Somewhere under the rainbow" (the dark band from geometrical optics):
  https://physicstoday.aip.org/letters/somewhere-under-the-rainbow
- Atmospheric Optics, supernumerary bows and drop sizes:
  https://www.atoptics.co.uk/blog/primary-secondary-rainbow-supernumeraries-opod/ and https://atoptics.co.uk/fz785.htm
- NVIDIA, "Rainbows and fogbows: adding natural phenomena" (a lookup texture from a Lee diagram):
  https://developer.download.nvidia.com/SDK/9.5/Samples/DEMOS/Direct3D9/src/HLSL_RainbowFogbow/docs/RainbowFogbow.pdf
- Iman Sadeghi and others, "Physically-based simulation of rainbows" (ACM Transactions on Graphics, 2011):
  https://graphics.unizar.es/papers/sadeghi11physically.pdf
- Nexus Mods, a Skyrim rainbow mod (bows after rain turns to clear under a low sun): https://www.nexusmods.com/skyrim/mods/64941
- Maxon, Cinema 4D physical sky, "Rainbow": https://help.maxon.net/c4d/r21/us/html/OSKYSHADER-ID_SKY_GROUP_RAINBOW.html
- StudioBinder, "What is a rim light" (the light behind a subject that shows its edge; *The Hateful Eight*):
  https://www.studiobinder.com/blog/what-is-a-rim-light-photography-definition/
- Videomaker, "Light the night: how to light a realistic night scene" (never all black, hard light with a source,
  falloff, rim lights, blue as the convention): https://www.videomaker.com/light-the-night-how-to-light-a-realistic-night-scene
- Wikipedia, "Day for night" (underexposure, the blue tint, the sun as a rim light): https://en.wikipedia.org/wiki/Day_for_night
- Neil Oseman, "The colour of moonlight" (blue as film's convention, silvery grey and grey-green in newer films):
  https://neiloseman.com/?p=11788
- Wikipedia, "Purkinje effect" (the eye's shift toward blue-green in dim light): https://en.wikipedia.org/wiki/Purkinje_effect
- Giant Bomb, "Silhouetted 2D" (Limbo and its relatives): https://www.giantbomb.com/silhouetted-2d/3015-5569/
- Playdead, "The lighting of INSIDE" (hand-placed rim, bounce and shadow decals; no point-light shadows):
  https://blog.playdead.com/articles/the_lighting_of_inside/lighting_of_inside.html
- Theatrecrafts, glossary of technical theatre terms ("blackout", "blue-out", "backlight"):
  https://www.theatrecrafts.com/pages/home/topics/lighting/glossary-beginners/
- lisyarus, "A better point light attenuation function": https://lisyarus.github.io/blog/posts/point-light-attenuation.html
- Cem Yuksel, "Point light attenuation without singularity" (SIGGRAPH 2020 talk): https://cemyuksel.com/research/pointlightattenuation/
- W3C, WCAG 2.2, success criterion 2.3.1 "Three flashes or below threshold": https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html
