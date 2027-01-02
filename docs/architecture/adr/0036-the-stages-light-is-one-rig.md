---
type: Decision
title: "ADR-0036: The stage's light is one rig"
description: "Accepted - every scene has one light rig: an ambient pair (sky above, ground below), one key light on the sun's arc (side and height by the time of day, moving during a change of time), an edge glow and up to six practical lights. Light multiplies the drawing in the grade's one pass; nothing is painted over it as a shape. Times of day and weathers are rig definitions (looks format v2), sources have a colour temperature, shadows remove the key only, and the stage adds no sun, moon, stars or clouds of its own."
tags: [adr, theater, lighting, looks, effects, shadows, weather, format, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
---

# ADR-0036: The stage's light is one rig
Status: **accepted** 2026-12-26 with the owner's approval of the batch "Lights & stage" ("alright as recommended";
proposed 2026-12-25; plans
[light-rig](../../plans/m5-lights-stage-2-light-rig.md),
[lit-figures-and-shadows](../../plans/m5-lights-stage-3-lit-figures-and-shadows.md),
[light-sources-and-shapes](../../plans/m5-lights-stage-4-light-sources-and-shapes.md) and
[weather-renderers](../../plans/m5-lights-stage-5-weather-renderers.md)).
Checked with `isaqb-software-architect` in planning mode (findings L1–L7 below). Under
[ADR-0026](0026-robustness-and-extensibility.md) and [ADR-0028](0028-looks-are-data.md) (looks are data), which it
amends (amendment "the rig"); builds on [ADR-0030](0030-effects-are-open-hierarchical-ids.md) (the light effects'
ids and settings stay).

## Context
The lights round (2026-12-25; FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)") found that the stage paints light
over the picture: cones, pools, glows and washes are translucent shapes above the drawing, the night is a grey hatch,
every source is warm, a time of day is a tint plus a cone onto one figure, and the stage adds a sun, a moon and stars
of its own. The owner accepted the round's model ("all proposed visuals are great") and added: a change between day
and night must also move the light's direction, "sun moving from left side morning to overhead center at noon to right
side evening with moving shadows", no crayon look for light or weather, stars only when drawn or asked for, and a
"pitch black" setting. A real low-end Android tablet (55 Hz, 18.2 ms a frame) already runs the heavy light
combinations at 28–40 ms raster p90 ([effects](../../evaluations/effects.md#a-real-low-end-android-tablet-2026-12-25)).

## Options
1. **Keep the layers, retune them** (new colours, softer cones). Cheap, but light stays a shape over the picture,
   every new light is another blended layer (the cost the tablet shows), and direction has no home.
2. **A rig computed in the grade's pass (chosen).** One value describes the scene's light; the shader the stage already
   runs multiplies the picture by it. Lights cost uniforms, not layers.
3. **Normal maps and real 2D lighting** (a normal per sprite pixel). The best figures, but children's drawings have no
   normals, generating them needs a model, and the cost per figure is a shader pass each.

## Decision
- **The rig** (`theater/effects/domain/light_rig.dart`, pure): `LightRig` = an ambient pair (`sky`, `ground`), one
  `KeyLight` (colour, strength, `arc` in degrees along the sun's path: 0 the left horizon, 90 overhead, 180 the right
  horizon; beyond both the light is below the horizon and gone), an edge glow, up to six `Practical`s (place, colour,
  radius, strength, edge, an ellipse for a spot or a patch), the practicals' falloff (0 except in pitch black), a
  level and the weather's saturation and contrast.
  `mixRigs(a, b, t)` interpolates every field; the key moves along the arc, never across the stage.
- **Colour of a pixel** = drawing × (ambient(y) + key × side falloff × (1 − shadow) + practicals), then saturation and
  contrast, then air (fog veil, edge glow). `stage_grade.frag` computes it in the one pass it already is; without
  shader filters the fallback multiplies by the ambient's mean and draws the practicals as soft discs.
- **Light is never a painted shape.** No cone, hatch or pool ellipse; a beam is drawn only when a story asks
  (`beam: visible`). Things that give light themselves (a drawn sun, a lamp's shade, lightning, sparks, stars as point
  lights) are drawn above the grade and are practicals of the rig.
- **Times of day and weathers are rig definitions.** `times.json` entries carry `ambient`, `key` (`kelvin` or
  `colour`, `strength`, `arc`), `glow`, `night`, `sky` (whether it has one) and `order` (their place in the day);
  `weathers.json` entries carry `ambientMul`, `keyMul`, `saturation`, `contrast`, `shadows`, `fog`, `skyBand`. The
  closed `SceneTime` enum goes; its rules (`isNight`, `hasSky`) are those data keys. The looks envelope goes to
  **version 2** with its JSON Schema; a version 1 time or weather is read through a mapping (`night` and `grade`
  give the ambient pair, `light.side` and `height` the arc), so a definition file written for version 1 still plays.
- **The key's side.** A drawn sun or moon (a figure or plate area tagged `lightsource:sun` or `lightsource:moon`)
  decides the arc from its place in the picture; else a `light:sun` or `light:moon` effect's `from`; else the time's
  `arc`. During a change of time the key travels the arc from the first time to the second through the times between
  them in the day's order; a drawn sun that is a figure travels with it and returns to its drawn place at the next
  scene.
- **Shadows remove the key.** A cast shadow is drawn in the colour ambient ÷ (ambient + key) with a multiply blend
  before the grade, so the shadowed ground shows the ambient's colour. Their direction and length come from the key's
  arc ([ADR-0030](0030-effects-are-open-hierarchical-ids.md), amendment "Shadows", keeps its two levels and its rule
  for placed lights).
- **Sources have a temperature.** A light's colour is the black-body colour of its `kelvin` mixed toward white, or
  a named tint; a bare `light` is neutral (4500 K). The warm default goes.
- **The key is the sun** (owner, 2026-12-26). The key light replaces the sun the stage used to add in a corner:
  its edge glow is the sun's warm light from the sun's side, and it casts the figures' shadows (short under the feet
  at noon, long for a low key). A scene has one key, so it has one sun; a `light:sun` effect turns the key and draws
  nothing; the test probe counts the sun bodies shown and a test walks the sample and test packs.
- **The default is a clear day at noon** (owner, 2026-12-26). A scene that names no time and no weather is lit by
  `noon` × `clear`: `day` and an unknown time id play `noon`, a scene built without a look is `clear`. A stored
  `neutral` weather keeps meaning "as drawn" (no rig); old stories are not migrated (owner, 2026-12-26: "Dont bother
  for old stories.").
- **A rainbow is light** (owner, 2026-12-26): a colour ramp drawn along an arc opposite the key that tints the light
  on the picture and glows on a dark one; no sprite. It is a soft shimmer without bands or edges (the softness is
  baked into the ramp, never a blur per frame), with a brief bloom and a few glints from the weather atlas while it
  appears; the bow that comes by itself after rain plays at 0.6 of a requested one's strength. A rainbow the family
  drew is used in its place and glows.
- **Nothing is added to the picture.** No sun, moon, stars or clouds of the stage's own. Stars a story asks for are
  point lights in the picture's sky. Bad weather darkens the top of the sky (`skyBand`) and lets rain or snow fall.
- **Floors.** The ambient's luminance stays at or above 0.20 (0.25 for a night, 0.20 for a strong one), except the
  time `pitchBlack` (about 0.03), which plays only when a story names it.
- **Darkness keeps its lights** (owner, 2026-12-26: "light should still work … it will just struggle vs the missing
  ambient light and maybe not reach as far. this should be similar to dark room"). The two dark times, `darkRoom`
  and `pitchBlack`, share one mechanism: a `dark` block on the time's definition with the practicals' `reach` and
  `falloff` and the figures' `contourGlow` (the dark room: 1, 0 and none; pitch black: 0.7, 4 and 0.2, lowered from
  0.25 after the owner's look at the mock-up). Drawn lamps are lit in both (owner, 2026-12-26: "yes"). In pitch
  black a point practical fades by `(1 − s²)² ÷ (1 + falloff × s²)` over its shortened radius, a bright core with a
  fast fade that is 0 at the radius; spots keep their size; what stands inside a light's reach is lit by the pass
  like the rest of the picture. Every figure keeps a faint soft glow along its contour: its mask blurred once and
  baked, drawn above the grade with a plus blend, fading where light falls on the figure. It is not an outline, and
  it costs one image draw per figure
  ([light-sources-and-shapes](../../plans/m5-lights-stage-4-light-sources-and-shapes.md), "Darkness with a source";
  the research: [weather-renderers](../../evaluations/weather-renderers.md), "Pitch black").
- **No story format change.** New times are open look ids, `pitchBlack` is a time, the new light settings are named
  effect settings (format v6 keeps both open). A scene-level field for the key's side would be a format bump with a
  migration; it is added only if the batch's live check shows writers need it, as the owner's decision.

## Findings of the architecture check
- **L1 The rig's home.** The value and its maths are pure and read by the grade (`effects`), the definitions' reader
  (`looks`) and the lights (`lighting` or `stage`): they live in `effects/domain`, the bottom part.
- **L2 One writer of the rig.** Only the scene look layer composes time × weather × mood × steps into the rig; the
  light steps and effects hand it practicals. No second place computes ambient colours.
- **L3 The definitions' version.** The looks files are a format with a schema and a source port meant for families'
  uploads: the change of meaning needs version 2 and a read mapping, not silently new keys.
- **L4 The mood and season grades** (hue-selective saturation, split tone, vignette) stay as they are after the rig
  in the same pass: they are colour grading, not light.
- **L5 The audience limits** ([ADR-0028](0028-looks-are-data.md), `limitsFor`) apply to the rig: `pitchBlack` and the
  forked lightning are scary variants with gentle counterparts for young children.
- **L6 Cost is a budget, not a hope:** the rig's pass is measured against today's grade on the low-end tablet
  ([ADR-0037](0037-stage-detail-by-measured-speed.md)).
- **L7 The crayon style** (`StoryStyle.crayon`, the setting "Effects look") stays in the format and the settings and
  no longer changes light, darkness, rain, snow, sparks, lightning or the rainbow; what it still changes is listed in the effects
  catalog. (Retired on 2027-01-01, see the note below.)

## Consequences
- A new time of day, weather or source is a definition. The six old times stay as ids (`day` an alias of
  `noon`, the default; `sunrise` of `dawn`).
- `CornerSky`, the time's cone and hatch are gone with the quick wins; this decision removes the remaining painted
  lights (`ColourWash` for light, the pools as overlays).
- The looks lab, the lighting lab and the stage's tests change their expected values; the labs get the rig's
  inspector (the rig's numbers beside the stage).
- The stage sets, the story format and the scan record are untouched.

## Note (2026-12-27): the crayon style after plan weather-renderers
L7 is built for the weather: since plan [weather-renderers](../../plans/m5-lights-stage-5-weather-renderers.md)
`StoryStyle.crayon` draws rain, snow, hail, fog, sparks, sparkles, lightning and the rainbow exactly as `paper`
(light, not paper or crayon strokes; the crayon paths in the weather are gone). What the style still changed then: the
paper particles (hearts, confetti, leaves, fireflies, rising stars, wind's leaves) and the focus marker. Whether the style was retired for those too (they would play their paper
look, the setting "Effects look" would go, the story's `style` field would stay and be ignored) was the owner's
question after the device check (the plan's Decision 6); he said yes on 2026-12-28, and plan
[effect-looks](../../plans/m5-effect-pieces-props-1-effect-looks.md) retired it (2027-01-01). The clouds the stage drew are gone: a clouds variant
darkens the sky's top through the grade.

## Note (2026-12-26): the picture in stage-set screens
"The picture" this decision lights (the rig's `uRect`, the edge glow's reach, the side falloff's x, a source's place)
is the stage opening of plan lights-quick-wins. A stage set screen reaches the theater as a 16:9 flat image with its
plate contained and centred on paper, so the opening was the whole stage in every stage-set story. The owner chose to
carry the plate's rectangle to the theater first (2026-12-26, "Should I add (a) to the start of 'Lights & stage'?":
"yes"): plan [lighting-part](../../plans/m5-lights-stage-1-lighting-part.md), revision 2, P1 to P5. The rectangle is
computed from the plate's size by the flat images' one contain rule and never stored, so the consequence above holds:
the stage sets, the story format and the scan record are untouched. Plate lights and light layers keep their places in
the whole flat image.

## Note (2026-12-26): built in plan light-rig
Plan [light-rig](../../plans/m5-lights-stage-2-light-rig.md) built the rig, the looks format v2, the grade's one pass,
the travelling key and the key's shadows. Where it differs from the decision above, for now:
- **The shadows' colour** stays the shadow tuning's dark ellipse; the key decides their side and length (the shear
  from the arc, a contact shadow at noon). The colour ambient ÷ (ambient + key) comes with plan
  [lit-figures-and-shadows](../../plans/m5-lights-stage-3-lit-figures-and-shadows.md).
- **The practicals** are the grade's three pools (Decision 10 of the plan); `LightGlow` and `ColourWash` stay until
  plan [light-sources-and-shapes](../../plans/m5-lights-stage-4-light-sources-and-shapes.md), as do the effect `fog`'s
  paper fog and the drawn sun's place deciding the arc. A weather's fog and sunny edge glow are the rig's now.
- **The mood's tint and level** stay in the pass after the rig (L4): moods and seasons still use them.
- **Darkness** (what a night's pools, stars and lamps read) comes from the rig's ambient luminance:
  `clamp((0.9 − luminance) ÷ 0.75, 0, 1)`, so the night strengths stay apart.
- **The words of the times** (`tags`, `aliases`) stayed on the six offered times while the seven new ones were
  `offered: false`, so no writer word pointed at a time the writer was not offered. Plan
  [writer-lights](../../plans/m5-lights-stage-8-writer-lights.md) (2026-12-28) offered every time and gave each its
  words; `time:morning` names `morning` since then (before: `sunrise`), "dawn" names `dawn` and "dusk" `dusk`.

## Amendment (2027-01-02): the soft light limit
**Not decided yet.** The owner on the pictures, 2027-01-02: "they look better but not quitr right". The limit below is
in the code of its branch only; [the research](../../evaluations/light-overlap-research.md) recommends its
variant D instead (each light takes a share of the night, with a small hot core and a long soft tail), and this amendment is rewritten with the owner's choice.

The owner, 2027-01-02, asked "Should Opus build the soft light limit for night scenes as a small fix, with pictures for
you before it goes in?": "yes". The sum in "Colour of a pixel" let a lamp, a glow and a fire close together bleach the
drawing to white. `withPracticals` in `stage_grade.frag` now limits it, per place:
- **Only lights that overlap.** Nothing changes up to 1 (the drawing as drawn) and up to what the ambient, the key and
  the strongest practical give the place together. A scene with no or one practical, by day or at night, is the same to
  the pixel; so are a storm's flash, the sun and the moon.
- **Soft.** What the other practicals add beyond that rolls off within 0.15:
  `start + 0.15 × (1 − e^((start − peak) ÷ 0.15))`, as steep as the sum where it sets in, so no edge shows. The strongest
  practical is a soft maximum (the eighth root of the summed eighth powers): a plain one drew a crease between two equal
  lights (code review).
- **The colour stays.** The brightest channel is limited and the other two scale with it. Limiting each channel by
  itself would turn three fires white. No channel falls below what the strongest practical gives alone, so one more
  light never darkens a place.
- **The light is limited, not the lit picture**, so the lines and the strokes of a drawing keep their contrast, and the
  figures, the floor and the shadows on it get the same light.
- **No new uniform, no new pass.** Without shader filters the fallback's multiply layer already stops at the drawing as
  drawn. The halos, flames and light bodies drawn above the grade are not limited: a drawn moon still shines white.
