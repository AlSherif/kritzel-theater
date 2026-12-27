---
type: Plan
title: "M5 · Lights & stage · 2/8 · The light rig, ten times of day and the moving sun"
description: "Second plan of the batch: one light rig per scene (ambient pair, key on the sun's arc, edge glow, practical lights) computed in stage_grade.frag so light multiplies the drawing; the key replaces the old corner sun (its warm glow from the sun's side, its shadows); ten times of day and the weathers as rig definitions (looks format v2 with a schema and a read mapping for version 1); a scene that names no time and no weather plays a clear day at noon; the stage never adds a sun, checked over the sample and test packs; a change of time moves the key along the arc through the times between, and the cast shadows follow it; the rig's cost measured against today's grade, also on the low-end tablet. ADR-0036. No story format change."
tags: [plan, theater, lighting, looks, effects, shader, shadows, times, weather, format, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T18:00:00Z }
contract_version: 3
plan_id: light-rig
milestone: M5
batch: "Lights & stage"
revision: 4
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 2/8 · The light rig, ten times of day and the moving sun

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 2. Inputs:
- the lights round (2026-12-25): its report's sections 4.1 to 4.3 and 5 (items 4 and 8) and the numbers in
  `page/palette.json` (`../kritzel-theater-work/lights-round/`, local; the tables are copied into this plan), page
  https://claude.ai/artifact/Rwe9sKVJg5DLWBmZTuszSh;
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"): "all proposed visuals are great"; ten
  times of day: "perfect"; night at about a quarter, strong a fifth: "okay"; and **new**: "a transition (day<->night)
  should not only cover colours but also the direction: sun moving from left side morning to overhead center at noon
  to right side evening with moving shadows etc.";
- the owner's follow-up, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's follow-up (2026-12-26)"), see
  "Revision 2" below;
- the mock-up of the moving sun: https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo (private to the owner; source in
  `../kritzel-theater-work/lights-stage/page/`);
- the low-end tablet's numbers ([effects](../evaluations/effects.md#a-real-low-end-android-tablet-2026-12-25));
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (proposed with this batch).

Mode **detailed**: a definition format version, the stage's shader and every scene's look.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").
Decision 13 (stories from a family's own lines keep the stored weather `neutral`) is **decided by the owner
2026-12-26**: "Dont bother for old stories." A stored `neutral` keeps meaning "as drawn"; there is no migration and
no story format bump; only new scenes built without a look get `clear` (revision 3).

**When and where:** after plan 1 is merged; worktree `../kritzel-theater-next`, branch `feat/light-rig` from
`origin/main`. Paths assume plan 1's part `lighting`; if the owner chose otherwise for G2, the same files are in
`stage/presentation/`. Assumes the quick wins are merged (no cone, hatch, `CornerSky`; the picture's rectangle in
`StageGeometry` and the clip to it). **The picture's rectangle is the stage opening** (revision 4): since plan 1
(revision 2, P1 to P5) it is the plate's rectangle in a stage set screen's flat image (`BackdropComponent.pictureRect`,
`StageOpenings`), not the flat's `drawingRect`. `uRect`, the edge glow's reach and every "0..1 of the picture" here
(`sideFalloff`'s x, a practical's place from a drawn source) read the opening; plate lights' boxes and light layers stay
in the flat's fractions (`drawingRect`). If the lights read it through the part `lighting`, `LitBackdrop` gains
`pictureRect` (plan 1 lets a plan add a member the code needs).

## Revision 2 (owner, 2026-12-26)
The owner, on the batch: "'Your rule stays: mild shadows when a sun is visible or the weather is sunny, real shadows from real and directed light' -> this only makes sense if we replace the previous sun with a directed light or similar which casts shadows, as in 'the Lights, colours, frame and figure scale proposals' according to Times of day and also 'clear' 'moonlit light' etc. default should probably be a clear day (noon). Just trying to make sure we are on the same page and going with the proposals and not regressing our nice sun effects."

We are on the same page; revision 1 meant it and did not say it. Revision 2 writes it down and changes one thing:
- **the key light is the sun** (or the moon): it replaces the old corner sun's light. "The sun's look, piece by
  piece" below lists what each old sun effect becomes;
- **the default is a clear day at noon** (changed: revision 1 made `day` an alias of `afternoon`, so every scene
  without a time would have been lit from the right): "The default" below, Decision 11, T2 and T6;
- **the stage never adds a sun, and no scene shows two**: "One sun" below, Decision 12 and T6;
- the weathers and times shape the key (unchanged, now said in the tables' lead);
- the integration test's first scene names `morning`, so the shadow still changes its side once.

## Context: between the quick wins and this plan
The owner saw two suns in some scenes on the tablet: most likely the stage's added corner sun beside a drawn sun
(or beside a `light:sun` effect's glow); the cause was not traced on the device. The single plan [lights-quick-wins](m5-single-lights-quick-wins.md) removes the
added sun, moon and stars, the time's cone and the hatch. Until this plan is merged the stage is in between:
- **no visible sun glow** unless the child drew a sun (a drawn sun keeps its glow and its pool); the corner sun's
  disc, rays and warm corner are gone and nothing stands in for them yet;
- **the shadows are kept**: mild under the feet on a clear day (the quick wins' `clearSky` signal in place of the
  corner sun), real from the low sun at `sunrise` and `sunset` and from the moon, none in bad weather;
- the time of day is still the grade's colours.

This plan closes the gap: the warm light comes back as the rig's key and its edge glow, from the sun's side, and the
same key casts the shadows.

## Outcome and scope
- **Outcome:**
  - the rig's key light replaces the old corner sun: it lights the picture from the sun's side, its warm edge glow
    comes from that side, and it casts the figures' shadows, mild under a clear sky at noon, real for a low or a
    strong key; the stage adds no sun of its own, so no scene shows two suns;
  - a scene that names no time and no weather plays **a clear day at noon** (the owner's default); a story that
    names a time or a weather keeps it;
  - every scene is lit by one `LightRig`; the picture is multiplied by it in the grade's pass; nothing light-like is
    painted over the stage by the time of day or the weather;
  - ten times of day (`dawn`, `morning`, `noon`, `afternoon`, `goldenHour`, `sunset`, `blueHour`, `dusk`, `night`,
    `moonlitNight`) plus `darkRoom`; `day` and `sunrise` keep playing (aliases);
  - the weathers change the rig (ambient, key, saturation, contrast, shadows, fog, a darker band at the top of the
    sky);
  - a change of time (`transition:…`) moves the key along the sun's arc through the times between, and the figures'
    shadows swing and change length with it;
  - a night is blue and readable: ambient luminance about 0.25, `strong` about 0.20, `soft` about 0.31.
- **Acceptance:**
  - unit tests: `mixRigs` (every field, the arc monotonic), the Kelvin table against the lights round's values
    (±4 per channel), each of the eleven times and eight weathers resolves to the tables below, the floors, the
    version 1 mapping (the six version 1 times give a rig within 0.05 luminance of their version 2 entry);
  - the definitions' consistency tests (`test/features/theater/looks/`) pass with `looks.v2.schema.json`; a
    version 1 file still loads (fixture kept);
  - widget tests at phone and tablet sizes, portrait and landscape: each time and each weather on the built stage,
    `TheaterProbe.rig` equals the resolved rig; no component of the removed overlays is mounted;
  - the default: unit tests that `day`, a missing time and an unknown time id all resolve to `noon`'s rig, that a
    scene built without a look (`SceneLook()`) is `clear` and `day`, and that its rig is the tables' `noon` × `clear`
    (key 5600 K at 0.16, arc 90, shadows on); a widget test that such a scene shows a short shadow under each figure
    and no edge glow, and with `sunny` weather a soft warm glow from above; `sunrise`, `sunset`, `night` and
    `moonlitNight` scenes of the committed stories resolve to the same time ids as before this plan;
  - one sun: `TheaterProbe.suns` lists the sun bodies shown (origin `plate`, `layer` or `figure`, with their boxes);
    a test builds the start of every scene of the sample pack (`assets/samples/stories`) and the test pack
    (`test/fixtures/test_stories`) and expects at most one sun and exactly one key per scene, no sun component of
    the stage's own in any of them, and no sun body mounted by a `light:sun` effect (its glow becomes the key itself in plan 4); `sample_stories_test.dart` expects
    the same from the probe at every scene start on the devices;
  - a new integration test `integration_test/lights_stage_test.dart` (Android phone and tablet in CI) plays a
    made-up two-scene story whose first scene names `morning`, with `transition:day-to-night`: the probe's key arc
    rises monotonically from the start
    time's to beyond 180°, a figure's shadow offset changes sign once, and the stage ends at the night's rig;
  - cost: on the iPad simulator the rig's lab cases stay within the grade's raster p90 of the same run + 0.5 ms;
    on the low-end tablet (the coordinator's "Measure all", profile build) the lighting lab's median stays at or
    under 8.4 ms and no case that only uses the rig passes 18.2 ms. A miss is reported, not hidden (Stop rule in T7).
- **Non-goals:** the figures' lit edge, the shadows' colour and the detail levels (plan 3); sources by Kelvin, spot,
  `side`, `patch`, stars, `pitchBlack`, the indoor rule (plan 4); weather particles (plan 5); the writer's menu and
  prompt (plan 8: the seven new times are defined here with `"offered": false` and are switched on there).

## Repository and architecture
**The rig** (`theater/effects/domain/light_rig.dart`, pure Dart; ADR-0036):

```dart
final class KeyLight {
  final int colour;        // ARGB, from kelvin or a colour
  final double strength;   // 0..1, 0 = no key
  final double arc;        // degrees on the sun's path: 0 left horizon, 90 overhead, 180 right horizon
}
final class Practical {    // a light at a place
  final double x, y;       // 0..1 of the picture
  final double rx, ry;     // radii as shares of the stage height (rx == ry: a point light)
  final int colour; final double strength;
  final double inner;      // 0..1: where the falloff starts (0.35 soft, 0.55 a spot, 0.9 a hard edge)
}
final class LightRig {
  final int sky, ground;            // the ambient pair
  final KeyLight key;
  final int? glow; final double glowReach;   // the edge glow at the key's side, 0.4..0.6 of the width
  final List<Practical> practicals;          // at most LightRig.maxPracticals (6)
  final double saturation, contrast;
  final double skyBand;             // 0..1: the darker top of a bad-weather sky
  final int fog; final double fogTop, fogBottom;
  final bool shadows;               // whether the key casts
}
LightRig mixRigs(LightRig a, LightRig b, double t);          // every field; colours in linear light
LightRig rigOf(TimeLook time, WeatherLook weather, {required NightStrength strength});
double sideFalloff(double arc, double x);                    // 1 at the key's side to 0.45 at the far side
int kelvinColour(double kelvin, {double toWhite = 0.25});    // effects/domain/kelvin.dart
```

**The pass** (`shaders/stage_grade.frag`, `effects/presentation/stage_grade.dart`): colour = drawing ×
(mix(sky, ground, y) × weather + key × `sideFalloff` + Σ practicals), clamped; then saturation and contrast; the
mood's and season's hue saturation, split tone and vignette as today; the fog veil; the edge glow as a screen term;
the speaker's shade as today. Uniforms `uSkyAmb`, `uGroundAmb`, `uKey` (rgb × strength, cos of the arc), `uGlow`,
`uP0`…`uP5` and `uC0`…`uC5` (place and radii; colour × strength and inner), `uAir`, `uBand`, `uFog`, `uRect` (the
picture's rectangle); `uNight`, `uCurve`, `uHatch`, `uUnit`, `uStage`, `uPool0`…`2`, `uTint`, `uSky`, `uSkyShape` go.
Without shader filters (`StageGrade`'s fallback): a multiply by the ambient's mean plus the key at the middle, the
practicals as soft discs with `BlendMode.softLight`.

**The definitions** (`assets/theater/looks/times.json`, `weathers.json`; `looks/data/look_codec.dart`,
`looks/data/schema/looks.v2.schema.json`, `looks/domain/look_values.dart`): the envelope's `version` becomes **2**.
A time: `ambient: {sky, ground}`, `key: {kelvin | colour, strength, arc}`, `glow`, `night` (bool), `sky` (bool: has
one), `order` (its place in the day, 0..1; `darkRoom` has none), `offered` (default true), beside `labels`,
`writerHint`, `tags`, `aliases`, `glows` as today. A weather: `ambientMul`, `keyMul`, `saturation`, `contrast`,
`shadows`, `fog`, `skyBand`, beside its streams and variants. A version 1 definition (no `ambient`) is read through
`rigFromVersion1` (its `night`, `nightColour` and `grade.tint` give the pair, `light.side` and `light.height` the
arc); a note says so. `SceneTime` (the closed enum in `effects/domain/scene_time.dart`) goes: `TimeLook.isNight` and
`hasSky` are the data keys, and code that switched on the enum reads `TimeLook`.

| Time | Sky ambient | Ground ambient | Key K | Strength | Arc | Edge glow | Order |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `dawn` (alias `sunrise`: strength 0.35, arc 6) | `#8B9AD2` | `#F0C4BC` | 2400 | 0.16 | 3 | `#FFB59A` | 0.00 |
| `morning` | `#BFD3F2` | `#F6EAD6` | 4000 | 0.30 | 28 | `#FFE2B8` | 0.12 |
| `noon` (alias `day`: the default) | `#DDE6F5` | `#F0EEE6` | 5600 | 0.16 | 90 | none (`sunny`: `#FFEFD0`) | 0.25 |
| `afternoon` | `#C9D8F0` | `#F4E9D4` | 4800 | 0.30 | 142 | `#FFE6C2` | 0.38 |
| `goldenHour` | `#A9B4E0` | `#F2D6AE` | 3400 | 0.50 | 168 | `#FFC98A` | 0.50 |
| `sunset` | `#7C78C2` | `#EBA98A` | 2300 | 0.50 | 175 | `#FFA15C` | 0.58 |
| `blueHour` | `#566FC0` | `#8B93D2` | none | 0 | 184 | `#F08C8C` | 0.66 |
| `dusk` | `#3D4C8C` | `#6C649E` | none | 0 | 190 | none | 0.74 |
| `night` | `#2B3870` | `#3A4A84` | none | 0 | 200 | none | 0.86 |
| `moonlitNight` | `#2F3F7A` | `#40548F` | 4100 (shown as `#C9D9FF`) | 0.34 | 40 (the moon's own arc) | `#B9CCFF` | 0.86 |
| `darkRoom` | `#2A2733` | `#34303C` | none | 0 | none | none | none |

| Weather (id today) | Ambient × | Key × | Saturation | Contrast | Shadows | Fog | Sky band |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `neutral` | as drawn: the rig is skipped, as today | | | | | | |
| `clear` | `#FFFFFF` | 1.0 | 1.0 | 1.0 | yes | none | 0 |
| `sunny` (edge glow × 1.25; a time without one gets `#FFEFD0` at reach 0.4) | `#FFFFFF` | 1.15 | 1.1 | 1.04 | yes | none | 0 |
| `cloudy` | `#D3D9E1` | 0.15 | 0.78 | 0.92 | no | none | 0.15 |
| `foggy` | `#E3E6EA` | 0.3 | 0.62 | 0.8 | no | `#DADFE4`, 0.42 top to 0.16 bottom | 0 |
| `rainy` | `#B2BCCB` | 0 | 0.7 | 0.95 | no | none | 0.25 |
| `stormy` | `#7C879C` | 0 | 0.6 | 1.05 | no | none | 0.5 |
| `snowy` | `#EAF0F8` (ground × 1.06) | 0.6 | 0.85 | 0.95 | soft | none | 0.08 |

The times give the key its colour, strength and place; the weathers scale it (`clear` leaves it as the time made
it, `sunny` strengthens it, clouds, rain and storm take it away, `moonlitNight`'s key is the moon). `neutral` stays
what it is today, the writer's "leave the stage exactly as drawn": no rig, and by day the mild shadow under the feet.

**The sun's look, piece by piece.** Nothing of the old sun is dropped without a successor:

| What the old sun gave | After the quick wins | With the rig |
| --- | --- | --- |
| The corner sun: a disc with rays in a top corner, added by the stage | Gone | Not replaced by a picture. A drawn sun is shown as drawn with its halo (plan 4); the stage adds none |
| The warm corner around it, and `sunny`'s golden shimmer | The shimmer stays; no warm corner | The edge glow: a warm screen term from the key's side (left in the morning, right from the afternoon on, from above under `sunny` at noon), in the time's colour, reaching 0.4 to 0.6 of the width; `sunny` makes it stronger. The shimmer overlay goes |
| The time's cone onto one figure | Gone | The key lights the whole picture from its side (`sideFalloff`: 1 at the sun's side to 0.45 at the far side); the figures' lit edge is plan 3 |
| Mild shadows on a clear day | Kept (`clearSky`) | The key's own shadow: at noon the key stands overhead, so the shadow is short and lies under the feet |
| Real shadows from the low sun and the moon | Kept | The key's shadow by its arc: long and to the far side for a low key, stronger for a strong one |
| A drawn sun's glow and pool | Kept | Kept as its halo; its place decides the key's side (plan 4) |

**The default.** A scene that names no time and no weather plays a clear day at noon:
- today (`looks/domain/look_definition.dart`, `look_catalog.dart`, `resolve_scene_look.dart`,
  `stories/script/domain/scene_look.dart`, `stories/writing/data/llm/staging_mapping.dart`): a missing or unknown
  time plays `day` (`neutralIds`), whose definition is empty (no grade, no light side): the picture as drawn. A
  writer's scene without a weather gets `clear` (nothing added but the mood's colours); a scene built without a look
  (`SceneLook()`: the family's own lines, a code-built script) gets `neutral` (as drawn, not even the mood). The
  stored format always writes both ids (`story.v6.schema.json` requires them). In the committed packs 110 of 150
  scene looks are `day`, so what `day` plays is what most scenes look like;
- with this plan: `day` is an alias of `noon` (not of `afternoon`), `neutralIds[time]` becomes `noon`, and
  `SceneLook()`'s weather becomes `LookIds.clear`. `LookIds.day` stays the script's id for "no special time": no
  story format change, no migration, stored stories keep their ids. A story that names `sunrise`, `sunset`, `night`,
  `moonlitNight` or `darkRoom` keeps that time (`sunrise` plays as the alias it is in the table); a stored `neutral`
  weather keeps meaning "as drawn" (Decision 13);
- what the default looks like: the key overhead at 5600 K and strength 0.16, the sky and ground ambient of `noon`,
  a short shadow under each figure, no edge glow (the sun is above the picture); `sunny` adds the warm glow from
  above and a stronger key. With a drawn sun the key comes from the drawn sun's side (plan 4), so a sun in the top
  right corner leans the shadows a little to the left, as faint as the noon key is.

**One sun.** The key is the scene's one sun (at night its one moon). The stage mounts no sun, moon or star of its
own: the quick wins removed `CornerSky` and `SkyCutouts`, and this plan adds none back. A `light:sun` effect draws
no sun; from plan 4 on it is the key itself (its strength, colour and, with `from`, its side) with no glow of its
own, and until then it keeps today's glow. A drawn sun is shown
once: a sun cut out as a figure that still stands on the plate where the plate shows the same sun (boxes overlapping
by more than half) is one sun to the probe and is reported by the pack test as a stage set to repair, not hidden.
`TheaterProbe.suns` and the pack test of Acceptance keep it that way.

**The moving sun.** The scene look layer (`lighting/presentation/scene_look_layer.dart`) is the rig's one writer: it
holds the scene's rig, and a `timeChange` plays `mixRigs` along a path: from the current time through every time
whose `order` lies between the two (forward in the day: `day-to-night` from the default noon passes `afternoon`, `goldenHour`, `sunset`, `blueHour`,
`dusk`; `night-to-day` passes `dawn`, `morning`, `noon`), each leg taking a share of the change's seconds. The key's
arc therefore travels left to overhead to right; below the horizon (arc under 0 or over 180) its strength is 0.
`moonlitNight`'s key is the moon: it fades in from its own arc while the sun's fades out. With reduced motion the
change is the cross-fade of today (no travelling), over the same time.

**The shadows follow** (`effects/domain/cast_shadow.dart`, `lighting/presentation/stage_shadows.dart`): the
kinds `lowSun`, `moon` and `sun` become one kind `key` that carries the rig's arc and effective strength (strength ×
the weather's key factor): at or above `ShadowTuning.minEffective` the shadow is real, its shear `cos(arc) ÷
max(sin(arc), 0.16)` (clamped to `maxShear`) and its squash by the height; below it, or with `shadows: false`, the
mild contact shadow of today. Shadows are baked silhouettes drawn with a matrix (plan shadows, Decision 7), so a
moving key costs a matrix per figure and frame, no new bake.

```mermaid
flowchart LR
  times["times.json, weathers.json (changed): rig definitions, looks v2"] --> looks["looks (changed): TimeLook, WeatherLook, v1 mapping"]
  looks --> layer["SceneLookLayer (changed): the rig's one writer, timeChange along the arc"]
  rig["effects/domain light_rig.dart, kelvin.dart (new)"] --> layer
  layer --> grade["StageGrade + stage_grade.frag (changed): the picture × the rig"]
  layer --> shadows["StageShadows, cast_shadow.dart (changed): the key's arc"]
  layer --> probe["TheaterProbe.rig (new)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Where light is computed | In the grade's one pass | Lights become uniforms, not blended layers (the tablet's heavy cases are layers); rejected: retuned overlays, normal maps (ADR-0036, options) | ADR-0036 |
| 2. The key's direction | One number, the arc (0 to 180°) | Interpolating it moves the sun over the top, as the owner described; a side word (left, right, above) can't be animated | owner 2026-12-25 |
| 3. The path of a change of time | Through the times between, by `order` | Colours and direction then pass golden hour and sunset on the way to night without a new effect id; `transition:sunset` and `sunrise` keep their ids and are legs of the same path | owner, ADR-0030 |
| 4. Looks format | Version 2 with a schema and a read mapping for version 1 | The keys' meaning changes, and the source port is meant for families' files (ADR-0036, L3); rejected: adding keys at version 1 and reading old ones differently | hard rule (format versions) |
| 5. Story format | Unchanged (v6) | Times are open look ids; a v6 story naming `sunrise` or `day` plays the alias. `SceneLook.lightOn` keeps its meaning (plan 4 turns it into a spot) | ADR-0028 |
| 6. The key's side per scene | From a drawn sun or moon (plan 4), else the time's arc; no scene field | A scene field would be format v7; the writer can already place a `light:sun` with `from` (plan 4). Revisited with plan 8's live check; a v7 bump then is the owner's decision | ADR-0036 |
| 7. Night strengths | Factors on the time's ambient: soft 1.25, normal 1, strong 0.8, never under luminance 0.20 | The owner's "a quarter, strong a fifth"; the old darkness curve and night colour from the drawing go (the grey night) | owner Q7 |
| 8. Mood and season grades | Unchanged, after the rig | Colour grading, not light (ADR-0036, L4) | isaqb |
| 9. The seven new times and the writer | Defined, resolved by id and alias, `offered: false` until plan 8 | The writer's menu changes only with a live check (the owner: "everything … checked against ai for real usage") | owner 2026-12-23 |
| 10. Existing glows and pools in this plan | The grade's three pools become practicals (same places, colours as today); `LightGlow` and `ColourWash` stay until plan 4 | Keeps this plan to the rig; plan 4 converts the sources | scope |
| 11. The default scene (revision 2) | A clear day at noon: `day` and an unknown time play `noon`; a scene built without a look is `clear` | The owner: "default should probably be a clear day (noon)". Rejected: `day` as `afternoon` (revision 1: most scenes lit from the right with long shadows, the opposite of "no special time"); a new stored default (format v7 for nothing) | owner 2026-12-26 |
| 12. One sun (revision 2) | The key is the only sun; the stage adds none; a `light:sun` effect turns the key; the probe counts sun bodies and a test walks the packs | The owner saw two suns on the tablet; a rule that is not tested comes back | owner 2026-12-26 |
| 13. A stored `neutral` weather (revision 2) | Keeps meaning "as drawn": no rig, mild shadows by day. No migration to `clear` | The writer's hint for `neutral` says exactly that, and the file can't tell a chosen `neutral` from a defaulted one. **Decided by the owner 2026-12-26: "Dont bother for old stories."** Stories made from a family's own lines before this plan stored `neutral` by default and stay as drawn until their look is changed in the editor; no v6 → v7 migration, no format bump; only new scenes built without a look get `clear` | owner 2026-12-26; repo; ADR-0028 |

## Tasks
### T1 — The rig and the Kelvin table
- `effects/domain/light_rig.dart`, `kelvin.dart`; exports in `effects.dart` and `effects_model.dart`.
- Check: `flutter test test/features/theater/effects/light_rig_test.dart kelvin_test.dart` (new).

### T2 — Definitions at version 2
- `times.json` and `weathers.json` per the tables (labels and writer hints in German and English for the seven new
  times; `tags` `time:dawn` … and aliases moved from `sunrise` and `sunset` where they name the new time, e.g.
  "dusk", "twilight" → `dusk`, "dawn" → `dawn`; `day`, "daytime", "daylight" and their German words → `noon`, with
  `noon`'s writer hint saying it is the default); `neutralIds[DefinitionAxis.time]` becomes `noon`; `sunny`'s edge
  glow keys; `lookVersion = 2`, `looks.v2.schema.json`, `rigFromVersion1`,
  `TimeLook` and `WeatherLook` in `look_values.dart`; `offered` read by `TheaterLookVocabulary`; the other look files
  (`effects.json`, `variants.json`, `moods.json`, `seasons.json`, `toolkit.json`) only raise their `version`.
- `SceneTime` removed; its users read `TimeLook` (`light_sources.dart`, `stage_look.dart`, `resolve_scene_look.dart`,
  the labs in `tool/story_player/`).
- Check: `flutter test test/features/theater/looks test/features/theater/effects`; a version 1 fixture file loads.
- Stop if: an alias moved between times changes what `resolveEffect` returns for a word a committed story uses
  (`test/fixtures/stories/`, `assets/samples/stories`): keep that alias where it was and note it.

### T3 — The grade
- `shaders/stage_grade.frag` and `StageGrade` per "The pass"; the fallback; `filter_orientation.dart` untouched.
- Check: `flutter test test/features/theater/effects/lighting_test.dart`; the looks lab and the lighting lab build
  (`flutter build apk --debug -t tool/story_player_main.dart` is not needed: `flutter analyze` covers `tool/`).

### T4 — The look layer writes the rig; changes of time travel
- `SceneLookLayer`: `rigOf`, the path of a `timeChange`, reduced motion; `TheaterProbe.rig`; the labs show the rig's
  numbers.
- Check: `flutter test test/features/theater/lighting test/features/theater/stage`; widget tests of Acceptance.

### T5 — Shadows follow the key
- `cast_shadow.dart` (`CastLightKind.key`, the shear from the arc), `StageShadows` reads the rig each frame.
- Check: `cast_shadow_test.dart` (a table of arcs → shear and squash; noon gives the contact shadow),
  `stage_shadows_test.dart`, `integration_test/shadows_test.dart` adjusted, `lights_stage_test.dart` new.

### T6 — The default and one sun
- `stories/script/domain/scene_look.dart`: `SceneLook()`'s weather default `LookIds.clear` (the doc comment of
  `SceneLook.plain` with it); the mapper's fallbacks (`staging_mapping.dart`) are already `clear` and `day` and stay.
  No schema, fixture or migration changes: the stored format writes both ids.
- `TheaterProbe.suns` (the lighting record; `StageLights` reports the sun bodies shown with origin and box, a figure
  over the same plate sun counted once and flagged); `test/features/theater/lighting/one_sun_test.dart` over the
  sample and test packs; `integration_test/sample_stories_test.dart` reads the probe at every scene start.
- Check: the default's and the one-sun tests of Acceptance; `flutter test test/features/stories/script
  test/features/stories/writing` (expectations that named `neutral` for a scene without a look).
- Stop if: the pack test finds a made-up scene with two suns: repair that stage set or story in the pack
  (`tool/sample_stories`, `test/fixtures/test_stories`), list it in the PR, and add a `TASKS.md` line if the cause is
  in how stage sets are made (a sun cut out but left on the plate).

### T7 — Measure, docs, delivery
- "Measure all" on the iPad simulator (profile, `tool/story_player_main.dart`); the numbers into
  [effects](../evaluations/effects.md) ("The rig"). The low-end tablet's run is the coordinator's step with the
  owner's device; its numbers are added when they exist and listed as pending in the PR until then.
- Docs: `docs/modules/theater.md`, `docs/effects-catalog.md` (times, weathers, the rows of the removed overlays),
  ADR-0036 set to accepted with the batch's approval, an ADR-0028 amendment "the rig" (looks version 2), the
  glossary ("Light rig", "Key light", "Ambient"), `TASKS.md`, `docs/log.md`.
- `docs/modules/stories.md` (the script part: a scene without a look is a clear day), FIRST_DRAFT.md's section
  "Lights & stage: the owner's follow-up (2026-12-26)" marked as built for its items 1 to 3.
- Stop if: the rig's pass is more than 1 ms slower (raster p90) than the grade it replaces on the simulator: report
  with the numbers before merging.
- Batch pipeline; next branch `feat/lit-figures-and-shadows`.

## Verification
All gates of CLAUDE.md "Build & test"; `sample_stories_test` (the upside-down guard) and the new
`lights_stage_test` on Android phone and tablet in CI. Deferred: the owner looks at the ten times and a day-to-night
change on a phone and a tablet; the tablet's "Measure all".

## Authority
Repository edits in `lib/features/theater/**`, `shaders/**`, `assets/theater/looks/**`, `tool/story_player/**`,
`lib/features/stories/script/domain/scene_look.dart` (the one default of T6; no interface or format change),
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. No dependency. No paid request. VCS writes as the batch
pipeline describes. Blocking questions: none (Decision 13 is decided: no migration; Decision 6 runs as recommended, and
the owner may ask for the scene field before the batch starts).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25; ADR-0036, findings
L1–L4 and L6: the rig in the bottom part, one writer, the looks version, the grades kept, the cost a budget).
Submitted for the owner's approval with the batch.

Revision 2 (2026-12-26, the owner's follow-up): the key named as the old sun's successor with the table "The sun's
look, piece by piece"; the default changed from `day` = `afternoon` to a clear day at noon after reading the code
(`neutralIds`, `SceneLook()`, the mapper, the stored format); the one-sun rule with its probe and pack test; the gap
after the quick wins stated. Self-review: the default touches one line of `stories/script`'s domain (a constructor
default, no interface, format or dependency change), the rig, its one writer and the looks version are as the
architecture check of revision 1 found them.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"); revision 2 stands. Decision 13 was then
a default and is decided since revision 3. Plan 4 (revision 3) adds the `dark` block to `darkRoom` and `pitchBlack`,
`LightRig.practicalFalloff` and the uniform `uDark`; this plan's rig and `darkRoom`'s numbers stay as they are.

Revision 3 (2026-12-26, the owner's answer): Decision 13 is decided, "Dont bother for old stories.": a stored
`neutral` weather keeps meaning "as drawn", old stories are not migrated, the story format is not bumped, and only
new scenes built without a look get `clear`. This is what revision 2 built as its default; nothing else changes.

Revision 4 (2026-12-26, the owner's answer on the flats gap of plan lights-quick-wins): asked "Should I add (a) to
the start of 'Lights & stage'?" (the resolved screen carries the plate's rectangle to the theater), the owner
answered **"yes"**. Plan 1 (revision 2) builds it first; this plan's picture rectangle is that opening ("When and
where"). Nothing else changes.

## Execution notes (nonbinding)
- Start 2026-12-26 on `feat/light-rig` from `origin/main` fe180c59 (PR #227 merged; baseline 3c1156a5, the newer
  commits are plan 1's, which this plan builds on), with plan 1's two notes commits (cea7fec5, 330b9f90). No files
  had local changes before the first edit.
- T1 done: `effects/domain/light_rig.dart` (`LightRig`, `KeyLight`, `Practical`, `RigShadows`, `TimeLook`,
  `WeatherLook`, `NightStrength`, `rigOf`, `mixRigs`, `sideFalloff`, `glowFrom`, `lumaOf`) and `kelvin.dart`;
  `light_rig_test.dart`, `kelvin_test.dart`. Decision: `LightRig.darkness = clamp((0.9 − luminance) ÷ 0.75)`, so the
  night strengths stay apart (0.85 ÷ 0.6 saturated them at 1). `mixRigs` eases colours in linear light, fades sun to
  moon one after the other, and travels the arc forward under the stage from night (arc ≥ 180) to morning.
- T2 done: looks version 2 (`times.json`, `weathers.json` per the tables, the other files' `version`),
  `looks.v2.schema.json`, `rigFromVersion1` (mixing in sRGB, `lerpArgb`, so the mapped rigs stay within 0.05 of the
  tables) and `weatherFromVersion1`, `times.v1.json` and `weathers.v1.json` fixtures; `neutralIds` time `noon`;
  `offered` read by the catalog's vocabulary and `TheaterLookVocabulary`; `SceneTime` and `SkyGrade` removed.
  Deviation (the stop rule's spirit, Decision 9): the `tags` and `aliases` stay on the six offered times and `day`,
  `sunrise` keep theirs; moving "dusk", "dawn" … to the new, unoffered times would route writer words to times the
  writer isn't offered and turn them into `unknownLookIds` repairs. They move with plan 8. `sunrise` is dawn's ambient
  with its own key (`aliasOf` overrides the key only, as the plan's table says).
- T3 done: `shaders/stage_grade.frag` and `StageGrade` rewritten (114 uniform floats, the test reads the shader's
  declarations); the three pools are white practicals by darkness; the fallback multiplies by the ambient's mean,
  then fog and glow. Decision 8 kept the mood's `uTint` and `level` (moods and seasons still use them). The weathers'
  `PaperFog` and `GoldenShimmer` are no longer mounted (the rig's fog veil and edge glow); the effect `weather:fog`
  keeps `PaperFog` until plan 5; the lighting lab still shows `GoldenShimmer`.
- T4 done: `SceneLookLayer` writes the rig (`rigOf`; `StageLook.rig`, `darkness` from it); a change of time travels
  `timePath` by `order`, leg by leg with easeInOut and weights by order distance; the scene's time follows each leg;
  a look step during a journey keeps it; reduced motion goes straight to the last time. Neutral weather plays as
  drawn only at the neutral time (Decision 13). The labs show the rig's numbers (looks lab: rigOf per case; lighting
  lab: the night colour's share as its "Night colour" slider).
- T5 done: `CastLightKind.key` with its `arc`; `keyShadowShape` (shear from the arc, a contact shadow at noon);
  `StageLights.castLights` adds the key (from a drawn sun or moon's place when one shows, else x NaN), none in dull
  weather, soft (capped) in snow; the moon's key casts without a drawn moon (replaces the old "only a drawn moon"
  rule, per the key rule); `light:sun` turns the key; the mild sun only without a rig. Tests and
  `integration_test/shadows_test.dart` adjusted (a clear day: the key's straight shadow), `lights_stage_test.dart` new.
- T6 done: `SceneLook()`'s weather `clear` (commit 7e72319f); `StageLights.suns` and `TheaterProbe.rig`/`suns`;
  `one_sun_test.dart` (both packs, 117 scenes, 35 with a sun, none with two: the knights' sun is a movable screen
  figure, not painted into the flat, and the cast role stands in for it); `sample_stories_test` reads the probe's suns
  at the first two scene starts; a widget test of the probe's rig. Stop rule: not triggered.
- Gates (2026-12-26, at ebc1df69 + docs): `dart format` clean, `flutter analyze` no issues, `flutter test` 4695
  passed (29 skipped), `check_boundaries.py` 0 violations, `check_spdx.py`, `check_licenses.sh`, `check_website.py`,
  `check_store_texts.py`, the OKF validator conformant (7 warnings, none from this plan).
- `/code-review` medium on the branch: five findings, all confirmed and fixed (246b36be, with tests): a `via` behind
  the scene's time (a sunrise in a day scene) ran round the clock through the night, now a fade; from below the
  horizon the sun came back over the right for a noon (arc 90), now forward for every time with the sun up; the
  version 1 mapping was chosen by the keys a definition had, now by the file's `version` (`LookDefinition.version`);
  `use()` during a change of time stopped it on its way, now the journey goes on; looming shadows no longer stood
  away from a drawn sun or moon (the key at a drawn body counts again, not the mild sun). After the fixes: theater,
  stories and eval tests 2215 passed.
- T7 done: "Measure all" on the iPad Pro 13-inch (M5) simulator, before (fe180c59) and after, alternating twice
  (74 cases each): no lab slower beyond the runs' own noise, per case at most +0.3 ms raster p90; the stop rule (1 ms)
  not hit; numbers in [effects](../evaluations/effects.md), "The rig" (raw summaries local in
  `build/eval/light-rig/`). The low-end tablet's run is pending (the coordinator with the owner's device). Docs:
  `docs/modules/theater.md`, `docs/modules/stories.md`, `docs/effects-catalog.md`, the glossary, ADR-0036 (a note on
  what this plan built and where it differs for now), ADR-0028 amendment "the rig", `TASKS.md` (the plan's line and
  the mild-shadows line ticked), `docs/log.md`, FIRST_DRAFT.md (items 1 to 3 built). ADR-0036 was already accepted.
- Merged `origin/main` (b1431690, PR #228 quality-harness) into the branch: one conflict in `docs/log.md` (both
  lines kept); the harness's `staging_test` and `signals_test` built scenes with `SceneLook()` and expected the old
  `neutral` default: their helpers now name `neutral` (the question whether the harness should count the default
  `clear` as a chosen weather goes to the story-quality batch, Fable's).
- Push intent: push `feat/light-rig` and open the PR (no merge; the coordinator watches CI).
- Pushed `feat/light-rig` and opened PR #230 (https://github.com/AlSherif/kritzel-theater/pull/230); main had moved
  again (PR #229), merged in (`docs/log.md` conflict, both lines kept), pushed: head c1f311bf. CI 51922618190,
  Platform 51922618116 (running at hand-back).
- Platform 51922618116 failed on Android phone and tablet in `lights_stage_test` (10 arcs, "it travelled" wanted
  more), `speaker_cues_test` (the narrator's line never held 20 frames) and `effects_round_2_test` ("sunset" never
  seen). Cause: since a scene without a look is a clear day at noon, every stage is graded through the full-stage
  shader, which CI's swiftshader emulators draw at about 3 frames a second (app_time_stats 200–350 ms, against
  about 25 ms for the ungraded sample show on `main`); on such frames the travel passes several times at once and a
  20-frame hold takes seconds. Not a hang: the change of time ends at the night. Fix in the tests (not the stage):
  the day-to-night change takes 8 s with at least 5 arcs seen and the night compared with the night scene's rig;
  the sunset check accepts the times on the sunset's half of the way; the cue hold is 20 frames or 0.6 s over three;
  a unit test plays a change of time in 0.9 s frames. On a local Pixel 7 emulator (swiftshader, cold boot,
  animations off) the three files pass; the local emulator draws at about 27 ms, so CI's slowness is only covered
  by the unit test and the looser holds. On GPUs the graded stage costs about 1 ms (the iPad simulator); slow
  devices get plan 3's detail levels.
- Pushed the fix: head 5f16ac31. CI 51928192982, Platform 51928192985 (running at hand-back).
- Coordinator: PR #230 conflicted in `docs/log.md` after #231 merged; merged `origin/main` (both entries kept; analyze, boundaries, OKF and 1,674 story/eval/architecture tests passed), pushed 89973439, CI green.
- Done: merged as PR #230 (6ad1de07) on 2026-12-27; the owner's device checks (the times of day and a day-to-night change on a phone and a tablet; "Measure all" on the low-end Android tablet) are on the batch's list in `TASKS.md`. Not to be resumed.
