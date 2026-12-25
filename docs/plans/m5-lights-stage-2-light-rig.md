---
type: Plan
title: "M5 · Lights & stage · 2/8 · The light rig, ten times of day and the moving sun"
description: "Second plan of the batch: one light rig per scene (ambient pair, key on the sun's arc, edge glow, practical lights) computed in stage_grade.frag so light multiplies the drawing; ten times of day and the weathers as rig definitions (looks format v2 with a schema and a read mapping for version 1); a change of time moves the key along the arc through the times between, and the cast shadows follow it; the rig's cost measured against today's grade, also on the low-end tablet. ADR-0036. No story format change."
tags: [plan, theater, lighting, looks, effects, shader, shadows, times, weather, format, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
contract_version: 3
plan_id: light-rig
milestone: M5
batch: "Lights & stage"
revision: 1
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
- the mock-up of the moving sun: https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo (private to the owner; source in
  `../kritzel-theater-work/lights-stage/page/`);
- the low-end tablet's numbers ([effects](../evaluations/effects.md#a-real-low-end-android-tablet-2026-12-25));
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (proposed with this batch).

Mode **detailed**: a definition format version, the stage's shader and every scene's look.

**When and where:** after plan 1 is merged; worktree `../kritzel-theater-next`, branch `feat/light-rig` from
`origin/main`. Paths assume plan 1's part `lighting`; if the owner chose otherwise for G2, the same files are in
`stage/presentation/`. Assumes the quick wins are merged (no cone, hatch, `CornerSky`; the picture's rectangle in
`StageGeometry` and the clip to it).

## Outcome and scope
- **Outcome:**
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
  - a new integration test `integration_test/lights_stage_test.dart` (Android phone and tablet in CI) plays a
    made-up two-scene story with `transition:day-to-night`: the probe's key arc rises monotonically from the start
    time's to beyond 180°, a figure's shadow offset changes sign once, and the stage ends at the night's rig;
  - cost: on the iPad simulator the rig's lab cases stay within the grade's raster p90 of the same run + 0.5 ms;
    on the low-end tablet (the coordinator's "Measure all", profile build) the lighting lab's median stays at or
    under 8.4 ms and no case that only uses the rig passes 18.2 ms. A miss is reported, not hidden (Stop rule in T6).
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
| `noon` | `#DDE6F5` | `#F0EEE6` | 5600 | 0.16 | 90 | none | 0.25 |
| `afternoon` (alias `day`) | `#C9D8F0` | `#F4E9D4` | 4800 | 0.30 | 142 | `#FFE6C2` | 0.38 |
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
| `sunny` | `#FFFFFF` | 1.15 | 1.1 | 1.04 | yes | none | 0 |
| `cloudy` | `#D3D9E1` | 0.15 | 0.78 | 0.92 | no | none | 0.15 |
| `foggy` | `#E3E6EA` | 0.3 | 0.62 | 0.8 | no | `#DADFE4`, 0.42 top to 0.16 bottom | 0 |
| `rainy` | `#B2BCCB` | 0 | 0.7 | 0.95 | no | none | 0.25 |
| `stormy` | `#7C879C` | 0 | 0.6 | 1.05 | no | none | 0.5 |
| `snowy` | `#EAF0F8` (ground × 1.06) | 0.6 | 0.85 | 0.95 | soft | none | 0.08 |

**The moving sun.** The scene look layer (`lighting/presentation/scene_look_layer.dart`) is the rig's one writer: it
holds the scene's rig, and a `timeChange` plays `mixRigs` along a path: from the current time through every time
whose `order` lies between the two (forward in the day: `day-to-night` passes `goldenHour`, `sunset`, `blueHour`,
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

## Tasks
### T1 — The rig and the Kelvin table
- `effects/domain/light_rig.dart`, `kelvin.dart`; exports in `effects.dart` and `effects_model.dart`.
- Check: `flutter test test/features/theater/effects/light_rig_test.dart kelvin_test.dart` (new).

### T2 — Definitions at version 2
- `times.json` and `weathers.json` per the tables (labels and writer hints in German and English for the seven new
  times; `tags` `time:dawn` … and aliases moved from `sunrise` and `sunset` where they name the new time, e.g.
  "dusk", "twilight" → `dusk`, "dawn" → `dawn`); `lookVersion = 2`, `looks.v2.schema.json`, `rigFromVersion1`,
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

### T6 — Measure, docs, delivery
- "Measure all" on the iPad simulator (profile, `tool/story_player_main.dart`); the numbers into
  [effects](../evaluations/effects.md) ("The rig"). The low-end tablet's run is the coordinator's step with the
  owner's device; its numbers are added when they exist and listed as pending in the PR until then.
- Docs: `docs/modules/theater.md`, `docs/effects-catalog.md` (times, weathers, the rows of the removed overlays),
  ADR-0036 set to accepted with the batch's approval, an ADR-0028 amendment "the rig" (looks version 2), the
  glossary ("Light rig", "Key light", "Ambient"), `TASKS.md`, `docs/log.md`.
- Stop if: the rig's pass is more than 1 ms slower (raster p90) than the grade it replaces on the simulator: report
  with the numbers before merging.
- Batch pipeline; next branch `feat/lit-figures-and-shadows`.

## Verification
All gates of CLAUDE.md "Build & test"; `sample_stories_test` (the upside-down guard) and the new
`lights_stage_test` on Android phone and tablet in CI. Deferred: the owner looks at the ten times and a day-to-night
change on a phone and a tablet; the tablet's "Measure all".

## Authority
Repository edits in `lib/features/theater/**`, `shaders/**`, `assets/theater/looks/**`, `tool/story_player/**`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No dependency. No paid request. VCS writes as the batch
pipeline describes. Blocking questions: none (Decision 6 runs as recommended; the owner may ask for the scene field
before the batch starts).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25; ADR-0036, findings
L1–L4 and L6: the rig in the bottom part, one writer, the looks version, the grades kept, the cost a budget).
Submitted for the owner's approval with the batch.
