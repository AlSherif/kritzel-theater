---
type: Plan
title: "M5 · Lights & stage · 4/8 · Light sources by colour temperature, spot, side and patch, stars and pitch black"
description: "Fourth plan of the batch: every light source has a colour temperature (candle, fire, lamp, cool lamp, torch, moon, lightning, magic) and becomes a practical light of the rig with a radius and an edge; the light effects gain the settings kelvin, from, radius and beam and the shapes side (a second key) and patch (a window's light on the floor); scene.lightOn is a spot without a beam; a drawn sun or moon decides the key's side and travels in a change of time; drawn lights keep their brightness in the dark; stars are used when drawn and are tiny point lights when a story asks; the time pitchBlack is a darker relative of the dark room: almost no ambient light, a faint soft glow along every figure's contour, and lights that still light their surroundings with a shorter reach and a faster fade (revision 3); rooms get no sun. No story format change."
tags: [plan, theater, lighting, looks, effects, lights, stars, darkness, writer, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T18:00:00Z }
contract_version: 3
plan_id: light-sources-and-shapes
milestone: M5
batch: "Lights & stage"
revision: 4
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 4/8 · Light sources by colour temperature, spot, side and patch, stars and pitch black

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 4. Inputs:
- the lights round's report, sections 4.4, 4.5 and 4.7 and items 6 and 7 of its outline;
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"):
  - stars: "if there are stars, they should be used, if not we can skip them. if stars were added as figures they
    should be used. if stars were added as prop, they may be used during night. and if the story asks for it we can
    always add stars but maybe we just go for tiny emanating point lights or whatever fits, without a sprite or
    figure";
  - beams only on request: "ok";
  - "maybe add an extra setting for 'pitch black' where only the outlines are visible faintly? only if the story
    asks for something like that";
- the owner's follow-up, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's follow-up (2026-12-26)"): "we replace the previous sun with a
  directed light or similar which casts shadows … not regressing our nice sun effects"; "in some cases there were
  two suns added for some scenes"; a rainbow: "no figures/sprites unless prop or figure by the families, in that case
  it is used and emanates" (revision 2: "One sun" under "Drawn lights", Decisions 10 and 11, T3);
- the owner, 2026-12-23 (FIRST_DRAFT.md, "Effects round 2 …"): "light is NOT always warm"; named settings the AI can
  use; a source for every light;
- the owner on pitch black, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: pitch black and the approval
  (2026-12-26)"): "The outlines for pitch black dont look good. what we want is a very dark scene with the figures
  having a light faint glow or emanation around the contours, but light should still work, if there is a light source
  it will still light the area, it will just struggle vs the missing ambient light and maybe not reach as far. this
  should be similar to dark room." (revision 3: "Darkness with a source" below, Decisions 12 to 14, T4; the research
  with its sources: [weather-renderers](../evaluations/weather-renderers.md), "Pitch black");
- the owner on the mock-up's pitch black, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's answers on the
  mock-up (2026-12-26)"): drawn lamps that are lit in pitch black: "yes"; the look: "looks okay the figures are maybe
  glowing a tiny bit too much, thats ok for now." (revision 4: Decision 13 decided; the contour glow 0.2 and 0.32);
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md),
  [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md) (ids, settings, tints).

Mode **detailed**: the light vocabulary's meaning, an addition to the `TheaterImages` port and scary looks for young
children.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended"), in the
message that also asked for pitch black's new look; revision 3 builds that look. Decided with it: a drawn sun that is
a figure travels with the time of day (Decision 7: yes), and "torch" means `light:torch` with plan 8's rule
(Decision 2). Decided by the owner on the mock-up, 2026-12-26 (revision 4): a drawn lamp is lit in pitch black
(Decision 13: "yes"), and the look is accepted with the glow a touch lower ("looks okay the figures are maybe
glowing a tiny bit too much, thats ok for now").

**When and where:** after plan 3 is merged; worktree `../kritzel-theater-next`, branch
`feat/light-sources-and-shapes` from `origin/main`.

## Outcome and scope
- **Outcome:**
  - a candle, a fire, a lamp, a cool lamp, a torch, the moon, lightning and magic each light the picture in their own
    colour, with their own reach, edge and flicker; a bare `light` is neutral white;
  - a light effect can say where it comes from (`from`), how warm it is (`kelvin`), how far it reaches (`radius`),
    and whether its beam shows (`beam: visible`); `side` lights the scene from one side, `patch` is a window's light
    on the floor;
  - `scene.lightOn` lights its role with an ellipse of light on the figure and the floor, no beam, no dot;
  - the scene has one sun: a drawn sun is the key's place and keeps its halo, a `light:sun` effect turns the key and
    draws no sun, and the stage adds none (plan 2's rule, kept here where the sources change);
  - a drawn rainbow keeps glowing along its bands and is what a rainbow effect uses (plan 5);
  - a drawn sun or moon decides where the key comes from; in a change of time a drawn sun that is a figure travels the
    arc and sets, a drawn moon rises; a drawn lamp, window or fire keeps its brightness at night;
  - stars: drawn ones show at night (figures, plate areas and a stage set's placed stars); none are added, unless the
    story asks, and then they are tiny point lights in the picture's sky;
  - the time `pitchBlack` is a darker relative of the dark room: almost no light is left, every figure keeps a
    faint, soft glow along its contour, and a lamp, a fire or a torch still lights what is near it, with a small
    bright core, a fast fade and a shorter reach; a figure inside that reach is lit like the picture around it;
  - a room (the time `darkRoom`, or a drawing whose setting is indoors) has no sun or moon key and no edge glow.
- **Acceptance:**
  - unit tests: the source table (id → Kelvin, radius, inner edge, flicker), the tint rules (a bare `light` is 4500 K;
    `light:moon` cool; a tint word still wins over the Kelvin), `arcOfPlace(x, y)` (left, top, right), the choice of
    six practicals out of more (the strongest by strength × area keep lighting, the rest keep only their halo, and
    the probe names them), the indoor rule's word list;
  - the definitions' tests: every declared setting is read by a renderer (ADR-0030's guard), `light:torch`,
    `light:cool`, `light:lightning`, the shapes `side` and `patch` resolve;
  - widget tests at phone and tablet sizes, portrait and landscape: each source on the built stage gives the probe a
    practical of its colour and radius; `lightOn` gives one spot and no `DirectedLight` component; a night without
    drawn stars has no star lights, with `light:star` it has them inside the picture's sky; a `child` story plays
    `pitchBlack` as a strong night without contour glows;
  - pitch black (unit): `darkFade(s, falloff)` is 1 at the light, about 0.70 at a quarter of the reach, 0.28 at half,
    0.06 at three quarters and 0 at the reach for falloff 4; `reach` shortens point practicals and leaves spots;
    the contour glow's factor is 1 without light, 0 from a light level of 0.4 on, and the speaker's is higher;
  - pitch black (widget, phone and tablet sizes, portrait and landscape): the probe reports an ambient under
    luminance 0.05, a contour glow at its full strength on every figure (`TheaterProbe.contourGlows`) and no stroked
    outline; with a drawn lamp its practical has 0.7 of its dark-room radius and falloff 4, a figure beside the lamp
    has a light level of at least 0.6 and no contour glow, a figure across the stage keeps its glow; `darkRoom`'s
    rig is what it was before this plan (reach 1, falloff 0, no contour glow);
  - `integration_test/lights_stage_test.dart` gains a scene: `pitchBlack` with a drawn lamp, then `light:torch` on a
    role (the probe: the role lit, its glow gone, the others glowing); and
    `effects_round_2_test.dart` passes with the new light definitions (Android phone and tablet in CI);
  - the committed stories (`assets/samples/stories`, `test/fixtures/stories/`) still validate and play; a test lists
    every light effect they use with the practical it now gives;
  - one sun: plan 2's `one_sun_test.dart` and the probe's check in `sample_stories_test.dart` still pass; a widget
    test plays `light:sun` in a scene with a drawn sun and in one without: `TheaterProbe.suns` has one entry or none,
    the rig has one key and one edge glow, and no sun, disc or ray component is mounted by the effect; with two drawn
    suns the larger decides the arc and the probe names both.
- **Non-goals:** the writer's menu and prompt (plan 8: the new ids, settings and `pitchBlack` are defined here with
  `offered: false` where they would change the menu); the scan's wire key `light` (plan B); a scene-level field for
  the key's side (plan 2, Decision 6); coloured shadows from practicals.

## Repository and architecture
**Sources** (`assets/theater/looks/toolkit.json` gains `sources`, read by `looks/domain/look_values.dart` into
`LightSourceLook`; `effects/domain/light_rules.dart`'s `glowFor` reads it in place of its warm table):

| Source (light word, effect id) | K | On stage | Radius (share of stage height) | Inner | Flicker |
| --- | --- | --- | --- | --- | --- |
| `candle`, `light:candle` | 1900 | `#FFBB73` | 0.34 | 0.35 | soft, 12 % |
| `fire`, `light:fire` | 2000 | `#FFB262` | 0.55 | 0.35 | normal, 25 % |
| `lamp`, `light:lamp` | 2800 | `#FFD0A7` | 0.6 to 0.85, with a pool under it | 0.35 | none |
| `light:cool` (LED, screen, `other_light`) | 5000 | `#FFECDD` | 0.6 | 0.35 | none |
| `light:torch` (a hand torch, a flashlight) | 6000 | `#FFF9F2` | an ellipse 0.17 × 0.26 on its target | 0.5, hard | none |
| `moon`, `light:moon` | 4100 | `#C9D9FF` | the key | | none |
| `light:lightning` | 20000 | `#DCE6FF` | the whole stage, +0.85 | | two flashes |
| `magic`, `light:magic` | by tint | `#B58CFF`, `#6FE7D2`, `#FF8AC8`, `#9BE564` | 0.2 to 0.45 | 0.35 | pulse |
| `star`, `light:star` | 9000 | `#E6ECFF` | 0.02 each, see "Stars" | 0.2 | breathing |
| `window` | the key's colour by day, 2800 K at night | | a patch | 0.8 | none |
| a bare `light` | 4500 | `#FFF1E4` | 0.5 | 0.35 | none |

**Effect settings** (`assets/theater/looks/effects.json`, category `light`; open named settings of format v6, no
format change): `kelvin` (1000 to 20000), `from` (`left`, `right`, `above`, a role, `lightsource:<word>`), `radius`
(0.1 to 1.0), `edge` (`soft`, `hard`; exists), `beam` (`hidden` default, `visible`), `shape` gains `side` and
`patch` beside `wash`, `glow`, `pool`, `beam`. The category's `tints` rules: an explicit tint word, else `kelvin`,
else the source's Kelvin, else the scene's rule of today without its warm default. What each shape does to the rig
(`lighting/presentation/lighting_steps.dart`, `stage/presentation/stage_effect_player.dart`'s `_light()`):

| Shape | In the rig | Drawn |
| --- | --- | --- |
| `wash` | multiplies the ambient pair (region stage, sky or ground) | nothing |
| `glow` | a practical (point) at its source | the source's halo |
| `pool` | a practical ellipse on the floor under its target | nothing |
| `beam` | a practical ellipse on its target (a spot) | the beam only with `beam: visible` |
| `side` (new) | replaces the key while it lasts: colour, strength, arc from `from` | nothing |
| `patch` (new) | a practical with rx ≠ ry and inner 0.8 on the floor beside its window or source | nothing |

`ColourWash` stays for `shadow:area` and the tint washes that are not light; `DirectedLight` draws only a visible
beam; `LightGlow` keeps the halo (screen blend capped at 0.6, no crayon dashes, coloured by the source).

**Drawn lights.** A figure or plate area tagged `lightsource:<word>` is a practical at its place with its source's
values; at night its strength is raised so that ambient + practical reaches 1 inside its box (inner 0.9): the thing
is seen as drawn. A drawn sun or moon sets the key's arc: `arcOfPlace(x, y) = atan2(1 − y, 0.5 − x)` in degrees from
the picture's bottom centre (a sun at the top right gives about 120°). In a `timeChange` a sun or moon that is a
layer figure (`LayerLight`) moves along the arc's path across the picture and fades at the horizon, then stands at
its drawn place again when the next scene starts; one painted on the plate stays and only dims.

**One sun** (revision 2; plan 2, "One sun"). The key is the scene's sun. `light:sun` (and `light:moon`) is the key
itself: the effect raises or tints it and, with `from`, moves its arc; it mounts no body, no rays and no second edge
glow, also where today's effect draws a glow at a place in the sky. The sun variants (`sun.bright`, `sun.gentle`,
`sun.lame`) only scale a drawn sun's halo (`drawnOnly`, as under "Stars"). When a picture has two drawn suns
(a child may draw two) both are shown as drawn, the larger one decides the key's arc, and the probe names both; the
stage never draws one of its own beside them.

**A drawn rainbow** (the `lightsource` word `rainbow`, `LightWordKind.rainbow`) is no practical: it lights nothing
but itself. It keeps its glow along its bands (the halo of `LightGlow`, screen blend, no crayon dashes), is not
counted among the six practicals, keeps its drawn brightness at night like the other drawn lights, and reports
itself as `StageLights.drawnRainbow` for plan 5, which raises that glow when a story asks for a rainbow.

**Stars** (`effects/presentation/star_lights.dart`, new): drawn stars are used as today's rule says (shown from blue
hour on, hidden by day, `SkyBodies.asDrawn` keeps them); a stage set's placed star figures count as drawn. Without
drawn stars the night has none. A story's `light:star` effect or a scene's `stars` variant adds point lights: 12
(`stars.soft`), 24 (`stars.twinkling`), 48 (`stars.many`), placed by a seeded scatter in the top 40 % of the picture
outside every figure's box, each a 2 to 5 pixel core with a soft halo, breathing at 0.15 to 0.5 Hz (still with
reduced motion and at `minimal`), dimmed by the weather's star factor. They are emissive draws above the grade, not
practicals (they don't light the ground). The variants `stars.dull` and the sun and moon variants that drew bodies
are kept as ids and marked `drawnOnly` (they scale a drawn body).

**Darkness with a source: the dark room and pitch black** (revision 3; the owner, 2026-12-26). Films, theatre and
games never show darkness as black: a little cool light is left, a light from behind draws each figure's edge, and a
lamp is a small bright place that fades fast (the research with its sources:
[weather-renderers](../evaluations/weather-renderers.md), "Pitch black"). `pitchBlack` is the dark room's darker
relative and shares its mechanism: both are times without a sky, a key or an edge glow, and both carry a `dark` block
in `times.json` (looks version 2; `TimeLook.dark`, absent for every other time) that the scene look layer applies
when it composes the rig:

| | What it does | `darkRoom` | `pitchBlack` |
| --- | --- | --- | --- |
| the time's `ambient` | the light that is left | `#2A2733` and `#34303C` (plan 2) | `#06070B` and `#0A0B11`: luminance about 0.03, a fifth of the dark room's, cool |
| `dark.reach` | multiplies the radius of every point practical (a glow, a pool, a patch) | 1.0 | 0.7 |
| `dark.falloff` | how fast a point practical fades (below) | 0: the rig's edge as it is | 4 |
| `dark.contourGlow` | the most a figure's contour glow adds | 0: none | 0.2; 0.32 for the figure that speaks (revision 4; before 0.25 and 0.4) |
| `dark.glowColour` | its colour | | `#AFC0E6`, a silvery blue |
| `dark.glowWidth` | the blur's sigma as a share of the stage height | | 0.012: the glow is visible about 0.03 of the stage height around the contour (about 9 and 22 pixels on the low-end tablet) |

`pitchBlack` also has `night: true`, `sky: false`, no `order`, `scary: true`, `gentle: night` (with the strength
`strong`, and no contour glow), tags `dark:pitch-black`, aliases "pitch black", "pitch-black", "total darkness",
"utter darkness", "blackout"; "stockfinster", "zappenduster", "pechschwarz", "völlige dunkelheit". `darkRoom` keeps
"pitch dark" and "stockdunkel" (a dark room is the common meaning; plan 8's live check may move them). The dark
room's look does not change: its `dark` block holds the neutral values.

**The glow's strength (revision 4).** The owner on the mock-up: "looks okay the figures are maybe glowing a tiny bit
too much, thats ok for now." The numbers stand except the glow: 0.25 becomes 0.2 and the speaker's 0.4 becomes 0.32,
a fifth less for both, so the speaker keeps the same lead over the others (1.6 times). It is a small step on
purpose: the owner called the look okay, and a faint glow is all that separates a figure from the dark. Both values
are `dark.contourGlow` and `dark.speakerGlow` in `times.json`, read at start, so they can be tuned without a code
change, and the owner judges them on the tablet in the device check (the mock-up runs in a browser on a bright
screen; a tablet in a dim room shows a glow stronger).

- **Lights still work, and struggle.** `LightRig` gains `practicalFalloff` (0 by default; `mixRigs` interpolates it,
  so a change into pitch black tightens the lights over its seconds) and the grade one uniform, `uDark`. A point
  practical's strength at the distance s (0 at the light, 1 at its radius) is the rig's edge for falloff 0 and
  `darkFade(s) = (1 − s²)² ÷ (1 + falloff × s²)` above it (`effects/domain/light_rig.dart`, pure): close to the
  inverse square near the light and exactly 0 at the radius. With falloff 4 that is 0.70 at a quarter of the radius,
  0.28 at half and 0.06 at three quarters, so a lamp (radius 0.6 of the stage height in a dark room) reaches 0.42 of
  the stage height in pitch black, is at half strength 0.15 away and has a bright core of about 0.05. `reach` is
  applied where the rig is composed (a radius, no shader cost). At its place a light is as bright as in a dark room:
  ambient + practical reaches 1 in the core, so the lamp and what stands beside it are seen as drawn.
- **Spots keep their size.** A torch's ellipse, `lightOn`'s spot and a visible beam (`inner` 0.5 and more) are beams:
  they keep their radius and hard edge and light what they point at. Lightning lights the whole stage for its
  flashes as everywhere, sparks light their place, asked-for stars show.
- **Drawn lights are lit, as in the dark room**: a drawn lamp, candle or fire is a practical with pitch black's
  reach and falloff and lifts its own box to "as drawn". A drawn window gives no patch (nothing shines in), a drawn
  sun or moon gives no key. A story that wants darkness without any light has a picture without lamps, and a story
  can light one later with a light step as everywhere (a torch in the dark).
- **Figures inside a light's reach are lit properly**: they are part of the picture the pass multiplies, so the
  lamp's light falls on them as on the ground around them, and their contour glow fades out (below).
- **The contour glow** (`effects/presentation/contour_glow.dart`, new, beside `shadow_silhouette.dart` and baked the
  same way): the figure's mask in white at a quarter of the sprite's resolution (an eighth at `lean` and `minimal`),
  blurred by `glowWidth` with a margin of three sigma, then thinned inside the figure (the mask drawn again with
  `BlendMode.dstOut` at 0.8). What is left is a soft band that is strongest just outside the contour, fades outward
  and lies only faintly on the figure: a dark shape with a lit edge, not a stroked line. It is baked the first time a
  scene's time has a contour glow (a story without pitch black never bakes it; about 40 kB for a figure 300 pixels
  high) and drawn above the grade, where the things that give light themselves are drawn, by one component of the
  lighting part (`lighting/presentation/contour_glows.dart`): one image draw per figure with the figure's transform,
  `BlendMode.plus`, the colour through `ColorFilter.mode(glowColour, srcIn)` and the alpha 2 × the strength (the
  blurred mask is one half at the contour). No `saveLayer`, no shader, no stroke, nothing per frame but the draw. The
  lighting part sets the strength through the port: `LitSprite.contourGlow` (null: none) beside `light` and
  `lightGlow`.
- **Where light reaches, the glow goes**: strength = `contourGlow` × (1 − min(1, L ÷ 0.4)), L being the practicals'
  summed level at the middle of the figure's box plus a flash's level (`effects/domain/contour_glow_rule.dart`, pure;
  at most six practicals per figure and frame, in Dart). A figure lit by the lamp has no ghostly halo; a figure half
  in the light keeps a little of it.
- **Who speaks.** The speaker's shade can't show in the dark, so the speaking figure's glow rises to 0.32
  (`dark.speakerGlow`; through the speaker cue that exists; the other cue styles play as they do at night).
- **Cost.** Pitch black draws less than a moonlit night: no key, so no cast shadows and no light-map draws; one small
  image draw per figure and one division more per practical in the pass. All three detail levels draw the glow (it
  is cheaper than the lit edge it stands in for). Without shader filters (`StageGrade`'s fallback) the practicals
  are the fallback's soft discs with the shortened radius and a three-stop gradient from `darkFade`.

**Rooms.** `TheaterImages` gains `Future<List<String>> setting(DrawingRef drawing)` (the drawing's or the stage
set screen's setting words; empty when unknown; `performance/presentation/stage_theater_images.dart` reads the stage
set's `setting` or the drawing's analysis). `effects/domain/indoors.dart`: a scene is indoors when its time is
`darkRoom` or a setting word is in `toolkit.json`'s `indoorWords` (room, bedroom, kitchen, cellar, cave, classroom,
castle hall, …). Indoors: no key, no edge glow, the ambient pair at 85 %, and each `lightsource:window` gives a
`patch` in the time's key colour.

```mermaid
flowchart LR
  defs["effects.json, toolkit.json, times.json (changed): sources, settings, shapes, pitchBlack, the dark block"] --> looks["looks (changed): LightSourceLook, TimeLook.dark"]
  images["TheaterImages (changed): setting(drawing)"] --> lights
  looks --> lights["StageLights, LightingSteps (changed): practicals, side, patch, drawn lights, the key from a drawn sun"]
  lights --> rig["LightRig (plan 2): practicals, key"]
  lights --> halo["LightGlow (changed): halos by source"]
  stars["StarLights (new)"] --> stage["the stage above the grade"]
  lights --> glows["ContourGlows (new): a baked soft glow per figure in pitch black"]
  glows --> stage
  halo --> stage
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A light's colour | From its Kelvin; a bare light neutral | "light is NOT always warm"; a number the writer can name and the stage can mix | owner 2026-12-23, lights round 4.4 |
| 2. `light:torch` | A hand torch (flashlight); the alias "torch" moves from `light:fire`, which keeps "burning torch" and "Fackel" | In the UK and Ireland (target countries) a torch is a flashlight; the hard-edged ellipse is the look a child expects | lights round; **decided by the owner 2026-12-26** ("alright as recommended"): "torch" means `light:torch`, with plan 8's rule (its Decision 6) |
| 3. More than six lights | The six strongest light the picture, the rest keep their halo; the probe and the developer overlay name them | A fixed uniform count keeps the pass's cost flat (ADR-0036); nothing is dropped silently | ADR-0026 |
| 4. Stars | Drawn ones used; none added by default; asked-for ones are point lights without a sprite | The owner's Q2 answer | owner 2026-12-25 |
| 5. Pitch black | A time id, not a fourth night strength | `TimeStrength` is a closed enum of the story format: a new value would be format v7; a time is an open id. It plays only when named | hard rule (formats), ADR-0028 |
| 6. Pitch black for young children | The gentle counterpart is a strong night | `limitsFor(child)` softens scary looks (plan audience-setting) | ADR-0036 L5 |
| 7. A drawn sun in a change of time | It travels when it is a figure; on a plate it only dims | The owner: "sun moving from left side morning to overhead … to right side evening". **Decided by the owner 2026-12-26** ("alright as recommended"): yes, it travels | owner 2026-12-25 and 2026-12-26 |
| 8. Indoors | By the time `darkRoom` or the setting's words, not by a window tag alone | A house drawn from outside has windows too | lights round 4.5, corrected |
| 9. Emissive drawn lights | A practical that lifts its box to "as drawn" | No extra draw or mask; the halo stays the visible glow | ADR-0036 |
| 10. One sun (revision 2) | `light:sun` and `light:moon` are the key, never a second body; the larger of two drawn suns decides the arc | The owner saw two suns; plan 2 tests the rule and this plan is where the light effects change | owner 2026-12-26 |
| 11. A drawn rainbow (revision 2) | An emissive glow, not a practical; reported for plan 5 | It gives no light to the ground; the owner: "it is used and emanates" | owner 2026-12-26 |
| 12. Pitch black's look (revision 3) | Near-zero cool ambient and a soft glow along each figure's contour, a baked blur of the figure's mask; no outline | The owner: "The outlines for pitch black dont look good … a light faint glow or emanation around the contours". Film and theatre separate a figure from a dark background with a back light on its edge and never go fully black; the eye sees dim light as blue-grey. Rejected: the stroked outline of revisions 1 and 2; a signed distance field per figure (a second bake format for the same picture as a blur); a blur per frame (a layer per figure, the cost the tablet shows) | owner 2026-12-26; research |
| 13. Lights in pitch black (revision 3) | They work as in the dark room, with 0.7 of the reach and a steeper fade (falloff 4) through one `dark` block both times share; spots keep their size; drawn lights are lit | The owner: "light should still work … it will just struggle vs the missing ambient light and maybe not reach as far. this should be similar to dark room". A real lamp's light falls with the square of the distance; a bright scene hides that, a dark one shows it. Rejected: revision 2's rule that drawn lights are off until a step lights them (a lamp in the picture would be dark for no reason the family can see). **Decided by the owner 2026-12-26 on the mock-up: "yes"**, a drawn lamp lights up by itself in pitch black | owner 2026-12-26; research |
| 14. The glow where light falls (revision 3) | It fades out from a light level of 0.4 on; the speaker's glow is stronger (0.32 against 0.2, revision 4) | A lit figure with a halo looks like a ghost; in the dark the speaker's shade can't show who speaks | this plan |

## Tasks
### T1 — Sources, settings and tints as data
- `toolkit.json` (`sources`, `indoorWords`), `effects.json` (settings, shapes, the three new ids with labels,
  writer hints and aliases in German and English, `offered: false`), `looks.v2.schema.json`, `look_values.dart`,
  `effect_definitions.dart`, `light_tint.dart`, `light_rules.dart`.
- Check: `flutter test test/features/theater/looks test/features/theater/effects`;
  `test/features/stories/script/effect_resolution_test.dart` (aliases).

### T2 — Practicals from steps, effects and drawn lights
- `StageLights`, `LightingSteps`, `stage_effect_player.dart` (`_light()`), `LightGlow`, `DirectedLight`: per the
  shapes table; `lightOn` as a spot (0.2 × 0.34 of the stage height, inner 0.55, strength 0.85, the key's colour);
  the choice of six; flicker on the practical's strength.
- Check: `stage_lights_test.dart`, `stage_lights_screen_test.dart`, `effect_player_test.dart`,
  `stage_lighting_test.dart`.

### T3 — The key from a drawn sun or moon, and their journey
- `arcOfPlace`; `StageLights` hands the look layer the drawn body's arc; the layer figure's path in a `timeChange`.
- One sun: `light:sun` and `light:moon` through the key (`stage_effect_player.dart`'s `_light()`), the sun variants'
  `drawnOnly` values, the larger of two drawn suns; `StageLights.drawnRainbow`.
- Check: unit and widget tests (a sun top right at `morning` lights from the right; `day-to-night` moves the layer
  and returns it at the next scene).

### T4 — Stars, pitch black, rooms
- `star_lights.dart`; `TheaterImages.setting` with its adapter and the fakes (`theater_fakes.dart`,
  `lib/app/demo/demo_images.dart`); `indoors.dart`.
- Pitch black: `times.json` (`pitchBlack`, the `dark` block on it and on `darkRoom`), `looks.v2.schema.json` and
  `look_values.dart` (`TimeLook.dark`); `LightRig.practicalFalloff`, `darkFade` and `uDark` in the grade and its
  fallback; `reach` in the scene look layer; `contour_glow.dart` (the bake), `contour_glow_rule.dart`,
  `contour_glows.dart` and `LitSprite.contourGlow`; the glow's two strengths as definition values
  (`dark.contourGlow` 0.2, `dark.speakerGlow` 0.32); the speaker's stronger glow; the audience limit;
  `TheaterProbe.contourGlows`.
- Check: the unit and widget tests of Acceptance; `stage_preview_test` and `scene_start_view_test` (the editor shows
  `pitchBlack` with its glows and a lit lamp); `speaker_cue_test` (the speaker in pitch black).

### T5 — Measure, docs, delivery
- The labs: a "Sources" page in the lighting lab (each source by day, dusk and night), cases in "Measure all" for
  six practicals and for `pitchBlack` (six figures with their glows and six practicals; on the low-end tablet its
  raster p90 stays within 1.5 ms of the dark room's case in the same run and under the frame's 18.2 ms; if it does
  not, the glow's bake goes to an eighth at every level and the finding is reported); numbers into
  [effects](../evaluations/effects.md).
- Docs: `docs/effects-catalog.md` (every light row: id, settings, source, per level), `docs/modules/theater.md`,
  ADR-0030 amendment "Light sources and shapes" (the settings, `side`, `patch`, the tints), the glossary
  ("Practical light", "Pitch black"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/weather-renderers`.

## Verification
All gates of CLAUDE.md "Build & test"; `lights_stage_test`, `effects_round_2_test`, `sample_stories_test`,
`stage_preview_test` on Android phone and tablet in CI. Deferred: the owner's look at the sources by night, the
a lamp and a torch in pitch black (the contour glows and whether they are still too strong at 0.2 and 0.32, on the
tablet; the lamp's short reach) and a travelling sun, on a phone and a tablet.

## Authority
Repository edits in `lib/features/theater/**`, `lib/app/demo/**`, `assets/theater/looks/**`, `tool/story_player/**`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. An additive method on `theater`'s `TheaterImages` port
(implemented inside `theater/performance` and the demo; no other module changes) and an additive field on the
`LitSprite` port of plan 1 (`contourGlow`). No story or scan format change, no dependency, no paid request. VCS
writes as the batch pipeline describes. Blocking questions: none (Decisions 2, 7 and 13 are decided).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25; ADR-0036: sources are
data, drawn lights are practicals, `pitchBlack` a time so the story format stays; the port addition is compatible).
Submitted for the owner's approval with the batch.

Revision 2 (2026-12-26, the owner's follow-up): the one-sun rule written out for the light effects and the sun
variants with its test, and the drawn rainbow as an emissive glow that plan 5 uses. No new interface beyond
`StageLights.drawnRainbow`; no format change.

Revision 3 (2026-12-26, the owner on pitch black, and the batch's approval): the stroked outline is replaced by a
soft contour glow baked from the figure's mask; pitch black shares the dark room's mechanism through a `dark` block
(reach 0.7, falloff 4, near-zero ambient); drawn lights are lit; the glow fades where light falls and marks the
speaker. One additive port field (`LitSprite.contourGlow`), one rig field and one uniform; no format change. Approved
by the owner 2026-12-26 with the batch ("alright as recommended"); Decisions 2 and 7 decided with it.

Revision 4 (2026-12-26, the owner's answers on the mock-up): Decision 13 is decided ("yes": a drawn lamp lights up
by itself in pitch black); the look is accepted ("looks okay the figures are maybe glowing a tiny bit too much,
thats ok for now"), with the contour glow lowered a fifth (0.25 to 0.2, the speaker's 0.4 to 0.32), both definition
values in `times.json` and both in the owner's device check. The mock-up shows the new value. Nothing else changes.

## Execution notes (nonbinding)
- Start 2026-12-27 on `feat/light-sources-and-shapes` from `origin/main` a9f50d60 (PR #233 merged; baseline 3c1156a5,
  the newer commits are plans 1 to 3, which this plan builds on), with plan 3's notes and Done commits. No files had
  local changes before the first edit.
- T1 done: `toolkit.json` `sources` (the table, colours as listed) and `indoorWords`, read into `LookFile.sources` /
  `LookCatalog.lightSources` (`LightSourceLook`, `builtInLightSources` for the empty catalog) and `indoorWords`;
  `effects.json`: `kelvin`, `from`, `radius`, `beam`, shapes `side` and `patch`, `light:torch`, `light:cool`,
  `light:lightning`, all `offered: false` (settings `offered: false`, shape values `unofferedValues`); "torch",
  "torchlight", "flashlight", "Taschenlampe" moved to `light:torch`, "burning torch" added to `light:fire`; the warm
  default rule removed (`tintOf` null, `lightColourOf`: tint, glow tag, Kelvin, source Kelvin, rules, neutral).
  Decision: the writer gets `LookCatalog.writerEffects` (offered definitions, settings and values only; its menu is
  byte-identical to before, checked against the old `effects.json`), the stage `LookCatalog.effects` (everything,
  every time's tags); the stories' writer tests use `writerEffects`. Deviation: fire's writer hint keeps "a torch"
  (the menu stays identical; plan 8 adjusts hints), and until plan 8 offers `light:torch` the writer's mapper doesn't
  know the four moved words. `times.json`: `pitchBlack` and the `dark` blocks (T4's data, added here with the schema).
- T2 done (32bf76f9): `_light()` plays the shapes table: `wash` lifts the ambient pair (`StageGrade.skyLift`/
  `groundLift`), `glow`/`pool`/`patch`/`beam` are practicals (`LightingSteps.effectLight`, a halo `LightGlow` on a
  placed glow), `beam` draws its `DirectedLight` only with `beam: visible`, `side`/`light:sun`/`light:moon` replace the
  key (`StageGrade.keyEffect`), `light:lightning` flashes the ambient twice (`StageGrade.flash`, played to its end);
  `StageLights` chooses six (the detail level's `practicals`) out of the steps' pools, the effects', `lightOn`'s spot
  and the drawn lights (`grade.lights`; `litNames`, `haloOnly`; probe `practicals`); the grade's fallback and shader
  take `uDark` (118 floats). Decisions: an effect practical casts shadows over 2× its radius (`practicalCastReach`;
  the shadows' 4× counted a pool's core, with the sources' larger radii it reached across the stage); a drawn light
  practical's strength is 1 − the ambient's luminance (none by day), its inner edge its box (up to 0.9).
- T3 done (same commit): the larger drawn sun (by day) or moon (at night) sets `StageGrade.drawnArc` via
  `arcOfPlace` in the picture; on a change of time's way (`SceneLookLayer.journeying`) the key follows the time and a
  sun or moon layer travels `placeOfArc` (back home at the next scene); `StageLights.drawnRainbow`; `drawnOnly` on
  the sun, moon and `stars.dull` variants. `figure_lighting_test` places its drawn sun where its expected side lies
  (the drawn sun now decides).
- T4 done (8095f02b): stars only when asked (`light:star` 12/24/48 by strength, or a scene's `stars` variant) as
  `StarLights` point lights in the top 40 % outside the figures; rooms by the setting (`TheaterImages.setting`, an
  additive port method: a whole drawing's description, else the story's one stage set's or the played stage set's
  setting; `StageGrade.indoors`: no key, no edge glow, ambient × 0.85, windows as patches in the key's colour; the dark
  room and pitch black keep their rig); pitch black's dark block (`reach` 0.7 applied to point practicals and pools,
  spots keep their size; `uDark` falloff 4); `LitSprite.contourGlow` (additive) set by `StageLights` from
  `contourGlowOf(0.2 | 0.32 for the speaker, light level at the figure)`, drawn by `ContourGlows` from each figure's
  baked `ContourGlow` (quarter size at `full`, eighth below). Deviations: the glow rule lives in
  `practical_choice.dart` (no `contour_glow_rule.dart`); the speaker's glow is tested in `stage_lights_test` (through
  `lights.speaker`), not `speaker_cue_test`; the kitchen sample story ("Küche") now plays as a room (no key).
- T5 done: the player's "Light sources" page (`SourcesTour`: day, sunset, night with a torch and a cool light, the
  dark room, pitch black) and the bench `LightsBench(sources: true)` in "Measure all" at each level (four cases);
  docs: the theater page ("Lights"), the effects catalog, ADR-0030 amendment "Light sources and shapes", the glossary
  (Practical light, Pitch black), `TASKS.md` (ticked, the device checks extended), `docs/log.md`, the effects
  evaluation ("Light sources": pitch black at most 0.1 ms raster p90 over the dark room on the iPad simulator, so the
  bake stays a quarter). Decision: the "Sources" page is a page of the built stage in the developer player, not of
  the old lighting lab (that lab has its own game, not the rig). Gates: format, analyze, the full `flutter test`
  (4934 passed, 32 skipped, before the review fixes; theater, editor, writing, tool, app and architecture again after
  them: 1266 passed), boundaries, SPDX, licences, website, store texts, OKF validator (conformant, 5 known warnings).
- Code review (medium, 7 findings, all confirmed and fixed in 74c6e611): a whole drawing keeps its own setting (the
  stage set's only for flats and previews); a glow's halo follows its role; the contour glow is drawn along the art's
  own axes (turned figures); `light:sun` is never the moon; a lightning light flashes by its strength within the
  audience's `maxFlash`; by day a step's pool takes no practical's place and the grade keeps the detail budget; the
  writer's words of an unoffered definition name its nearest offered ancestor ("torch", "flashlight": a bare light,
  replacing the earlier deviation that they named nothing). Seen on the simulator and reported for the device check:
  seven drawn lights make the dark room bright; black figures with light shadow rectangles in some cases, already on
  `main` (7e6a6bbc), not from this plan.
- Merged `origin/main` 7e6a6bbc (writer-slot; one conflict in `docs/log.md`, both entries kept); after it format,
  analyze, boundaries, SPDX, OKF and the full `flutter test` (4986 passed, 32 skipped). Intent: push
  `feat/light-sources-and-shapes` and open the PR (no merge; the coordinator watches CI and merges).
- Pushed 2e452576; PR #237 (https://github.com/AlSherif/kritzel-theater/pull/237); CI runs: CI 52134732548, Platform
  52134732584, CLA 52134732633 (passed). This note is committed locally only (no push, so CI isn't rerun).
- CI fix (Platform 52134732584: `effects_round_2_test:192` and `sample_stories_test:271` on phone and tablet): the
  red lamp's light and the time's spot are rig practicals now, not grade pools, so both tests read
  `effectPracticals`/`litNames` and `grade.lights` (still waiting by time). One real regression found with it: a room
  (by its setting) showed no key, so a `lightOn` role lost the time's spot (the kitchen sample story's moonlit
  night): the spot now takes the time's own key in a room, like the windows' patches (test in `stage_lights_test`).
  Local Android emulator (Pixel 7, cold boot, animations off, settle hook, `--flavor play`): `effects_round_2_test`,
  `sample_stories_test` and `lights_stage_test` passed; theater, editor and app unit tests passed. The earlier local
  notes commit 5a077eb8 is pushed with this.
- Done: merged 2026-12-27 as PR #237 (merge commit 450a62f1), after a CI fix (outdated pool expectations; the room's lightOn spot took the time's key); the owner's device checks (light sources at night, pitch black glow strength, a drawn sun travelling, the kitchen as a room) and the low-end tablet's "Measure all" are open. Not to be resumed.
