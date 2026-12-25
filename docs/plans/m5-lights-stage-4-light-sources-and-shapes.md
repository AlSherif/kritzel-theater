---
type: Plan
title: "M5 · Lights & stage · 4/8 · Light sources by colour temperature, spot, side and patch, stars and pitch black"
description: "Fourth plan of the batch: every light source has a colour temperature (candle, fire, lamp, cool lamp, torch, moon, lightning, magic) and becomes a practical light of the rig with a radius and an edge; the light effects gain the settings kelvin, from, radius and beam and the shapes side (a second key) and patch (a window's light on the floor); scene.lightOn is a spot without a beam; a drawn sun or moon decides the key's side and travels in a change of time; drawn lights keep their brightness in the dark; stars are used when drawn and are tiny point lights when a story asks; the time pitchBlack shows only faint outlines; rooms get no sun. No story format change."
tags: [plan, theater, lighting, looks, effects, lights, stars, darkness, writer, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T12:00:00Z }
contract_version: 3
plan_id: light-sources-and-shapes
milestone: M5
batch: "Lights & stage"
revision: 2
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
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md),
  [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md) (ids, settings, tints).

Mode **detailed**: the light vocabulary's meaning, an addition to the `TheaterImages` port and scary looks for young
children.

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
  - the time `pitchBlack`: the stage is black except a faint outline of every figure and whatever a light step
    lights;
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
    drawn stars has no star lights, with `light:star` it has them inside the picture's sky; `pitchBlack` reports an
    ambient under luminance 0.05 and outlines on; a `child` story plays `pitchBlack` as a strong night;
  - `integration_test/lights_stage_test.dart` gains a scene: `pitchBlack`, then `light:torch` on a role; and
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

**Pitch black** (`times.json`): `pitchBlack`: ambient `#07080C` and `#0A0B10`, no key, no glow, `night: true`,
`sky: false`, `outline: 0.3`, `scary: true`, `gentle: night` (with the strength `strong`), tags `dark:pitch-black`,
aliases "pitch black", "pitch-black", "total darkness", "utter darkness", "blackout"; "stockfinster",
"zappenduster", "pechschwarz", "völlige dunkelheit". `darkRoom` keeps "pitch dark" and "stockdunkel" (a dark room is
the common meaning; plan 8's live check may move them). The outline is the figure's light map (plan 3) with all
three edge weights, screen blend, `#96AADC` at 0.3; at `minimal` (no light map) the sprite at 10 % instead. Drawn
lights are off in `pitchBlack` unless a step lights them; a light step works as everywhere (a torch in the dark).

**Rooms.** `TheaterImages` gains `Future<List<String>> setting(DrawingRef drawing)` (the drawing's or the stage
set screen's setting words; empty when unknown; `performance/presentation/stage_theater_images.dart` reads the stage
set's `setting` or the drawing's analysis). `effects/domain/indoors.dart`: a scene is indoors when its time is
`darkRoom` or a setting word is in `toolkit.json`'s `indoorWords` (room, bedroom, kitchen, cellar, cave, classroom,
castle hall, …). Indoors: no key, no edge glow, the ambient pair at 85 %, and each `lightsource:window` gives a
`patch` in the time's key colour.

```mermaid
flowchart LR
  defs["effects.json, toolkit.json, times.json (changed): sources, settings, shapes, pitchBlack"] --> looks["looks (changed): LightSourceLook"]
  images["TheaterImages (changed): setting(drawing)"] --> lights
  looks --> lights["StageLights, LightingSteps (changed): practicals, side, patch, drawn lights, the key from a drawn sun"]
  lights --> rig["LightRig (plan 2): practicals, key"]
  lights --> halo["LightGlow (changed): halos by source"]
  stars["StarLights (new)"] --> stage["the stage above the grade"]
  halo --> stage
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A light's colour | From its Kelvin; a bare light neutral | "light is NOT always warm"; a number the writer can name and the stage can mix | owner 2026-12-23, lights round 4.4 |
| 2. `light:torch` | A hand torch (flashlight); the alias "torch" moves from `light:fire`, which keeps "burning torch" and "Fackel" | In the UK and Ireland (target countries) a torch is a flashlight; the hard-edged ellipse is the look a child expects | lights round; reviewed in plan 8's live check |
| 3. More than six lights | The six strongest light the picture, the rest keep their halo; the probe and the developer overlay name them | A fixed uniform count keeps the pass's cost flat (ADR-0036); nothing is dropped silently | ADR-0026 |
| 4. Stars | Drawn ones used; none added by default; asked-for ones are point lights without a sprite | The owner's Q2 answer | owner 2026-12-25 |
| 5. Pitch black | A time id, not a fourth night strength | `TimeStrength` is a closed enum of the story format: a new value would be format v7; a time is an open id. It plays only when named | hard rule (formats), ADR-0028 |
| 6. Pitch black for young children | The gentle counterpart is a strong night | `limitsFor(child)` softens scary looks (plan audience-setting) | ADR-0036 L5 |
| 7. A drawn sun in a change of time | It travels when it is a figure; on a plate it only dims | The owner: "sun moving from left side morning to overhead … to right side evening". **Owner question (not blocking):** if a child's sun should never leave its place, say so and it only dims and brightens | owner 2026-12-25, recommended |
| 8. Indoors | By the time `darkRoom` or the setting's words, not by a window tag alone | A house drawn from outside has windows too | lights round 4.5, corrected |
| 9. Emissive drawn lights | A practical that lifts its box to "as drawn" | No extra draw or mask; the halo stays the visible glow | ADR-0036 |
| 10. One sun (revision 2) | `light:sun` and `light:moon` are the key, never a second body; the larger of two drawn suns decides the arc | The owner saw two suns; plan 2 tests the rule and this plan is where the light effects change | owner 2026-12-26 |
| 11. A drawn rainbow (revision 2) | An emissive glow, not a practical; reported for plan 5 | It gives no light to the ground; the owner: "it is used and emanates" | owner 2026-12-26 |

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
- `star_lights.dart`; `times.json` `pitchBlack`; the outline through `FigureLight`; `TheaterImages.setting` with its
  adapter and the fakes (`theater_fakes.dart`, `lib/app/demo/demo_images.dart`); `indoors.dart`; the audience limit.
- Check: the widget tests of Acceptance; `stage_preview_test` and `scene_start_view_test` (the editor shows
  `pitchBlack` with its outlines).

### T5 — Measure, docs, delivery
- The labs: a "Sources" page in the lighting lab (each source by day, dusk and night), cases in "Measure all" for
  six practicals and for `pitchBlack`; numbers into [effects](../evaluations/effects.md).
- Docs: `docs/effects-catalog.md` (every light row: id, settings, source, per level), `docs/modules/theater.md`,
  ADR-0030 amendment "Light sources and shapes" (the settings, `side`, `patch`, the tints), the glossary
  ("Practical light", "Pitch black"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/weather-renderers`.

## Verification
All gates of CLAUDE.md "Build & test"; `lights_stage_test`, `effects_round_2_test`, `sample_stories_test`,
`stage_preview_test` on Android phone and tablet in CI. Deferred: the owner's look at the sources by night, the
torch in pitch black and a travelling sun, on a phone and a tablet.

## Authority
Repository edits in `lib/features/theater/**`, `lib/app/demo/**`, `assets/theater/looks/**`, `tool/story_player/**`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. An additive method on `theater`'s `TheaterImages` port
(implemented inside `theater/performance` and the demo; no other module changes). No story or scan format change,
no dependency, no paid request. VCS writes as the batch pipeline describes. Blocking questions: none (Decision 7 runs
as recommended unless the owner says otherwise before the batch starts).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25; ADR-0036: sources are
data, drawn lights are practicals, `pitchBlack` a time so the story format stays; the port addition is compatible).
Submitted for the owner's approval with the batch.

Revision 2 (2026-12-26, the owner's follow-up): the one-sun rule written out for the light effects and the sun
variants with its test, and the drawn rainbow as an emissive glow that plan 5 uses. No new interface beyond
`StageLights.drawnRainbow`; no format change.
