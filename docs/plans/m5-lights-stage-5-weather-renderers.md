---
type: Plan
title: "M5 · Lights & stage · 5/8 · Weather without crayon: rain, snow, sparks, forked lightning and a rainbow of light"
description: "Fifth plan of the batch: new renderers that draw light, not paper: layered rain streaks lit by the sky with glints and splashes, soft snow in three depths with sparkles, hot sparks and magic glints with additive blending, forked lightning built by midpoint displacement with re-strikes and the rig's flash, hail and a soft fog; a rainbow made of light (a primary bow opposite the key light, a fainter reversed secondary, the dark band between them, shimmering; no sprite, built before the show so nothing stalls; a rainbow the family drew is used in its place and glows); the stage draws no clouds of its own (the sky's top darkens). The crayon style no longer changes weather, light or sparks. Counts follow the detail levels; flashing stays under three a second. Research and a mock-up: docs/evaluations/weather-renderers.md."
tags: [plan, theater, effects, weather, rain, snow, sparks, lightning, rainbow, clouds, performance, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T12:00:00Z }
contract_version: 3
plan_id: weather-renderers
milestone: M5
batch: "Lights & stage"
revision: 2
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 5/8 · Weather without crayon: rain, snow, sparks, forked lightning and a rainbow of light

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 5. Inputs:
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"): "I am not sure if we want that crayon
  look at all. some beautifully rendered glittering rain and snow might be nicer, spark definitely no crayon";
  clouds "the only thing where it may be okay, but they should definitely look better too, or maybe we don't even
  need to show clouds if none were drawn. We use indirect effect as before and the sky just darkens and spawns the
  rain"; "please look for nice effects for rain, snow, sparks"; "for super special effects or scary strong storms
  some forked lightning would be great, maybe you can reconstruct that effect with the engine";
- the owner's follow-up, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's follow-up (2026-12-26)"): "if
  possible add a rainbow effect based on lighting, multicolored shimmering arcs like a real rainbow?
  no figures/sprites unless prop or figure by the families, in that case it is used and emanates."
  (revision 2: "The rainbow" below, Decisions 6 and 10 to 13, T5);
- the research with its sources, the recipes and the mock-up:
  [weather-renderers](../evaluations/weather-renderers.md), https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo
  (private to the owner);
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (nothing added to the picture; lightning and
  sparks are lights of the rig), [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md) (counts by
  level), ADR-0022 (the caps 300 and 150).

Mode **detailed**: every weather effect's look, flashing and the cost on slow devices.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").
Decided with it: whether the remaining crayon looks are retired is decided after this plan's result (Decision 6).
Decision 11 (the rainbow appears by itself after rain under a low sun) got no explicit answer: it is built as
recommended and stays a default with the owner's question open.

**When and where:** after plan 4 is merged; worktree `../kritzel-theater-next`, branch `feat/weather-renderers`
from `origin/main`.

## Outcome and scope
- **Outcome:**
  - rain, drizzle, downpour and storm rain are streaks of light in three depths, coloured by the scene's sky, with
    glints and splash rings on a fast device;
  - snow is soft discs in three depths that sway, with sparkles in the key's colour;
  - a sparkle is glints of light, sparks (an impact, a fire's embers, the particle shape `spark`) are hot streaks
    that cool from white to red; both light the stage for a moment;
  - forked lightning: a jagged channel with forks, one or two re-strikes, the whole stage lit by it; the default
    storm lightning keeps its diagonal bolt in the new drawing; sheet lightning stays the gentle variant;
  - hail is bright pellets that bounce once; fog is the rig's veil with three large soft drifts;
  - a rainbow is light: a bow opposite the key light with red outside and violet inside, on a fast device a fainter
    second bow with the colours reversed, a darker band of sky between the two and pale fringes inside the main bow;
    its brightness wanders along the arc; it fades in and out; it plays when a story asks and, by itself, when rain
    ends under a low sun; a rainbow the family drew (a figure or a part of the picture the scan named a rainbow) is
    used in its place and glows; its first use doesn't stall;
  - the stage draws no clouds: `weather:clouds`, `cloudy`, `rainy`, `snowy` and `stormy` darken the top of the sky
    (plan 2's sky band, by the cloud variant); drawn clouds are plan 6;
  - `StoryStyle.crayon` and the setting "Effects look" change none of the above.
- **Acceptance:**
  - unit tests: the bolt builder with a seed (65 points on the channel, forks within the level's cap, every point
    inside the picture, the channel ends on the ground band); the stroke schedule (at most three strokes, the later
    ones dimmer, never more than three flashes in any second, bolts at least 2.5 s apart; one soft flash with reduced
    motion); every recipe's count at each level within ADR-0022's caps; the rain's colour from a rig;
  - the rainbow, unit tests: `bowOf` (the bow stands on the side away from the key: a key at arc 28 puts its centre
    right of the middle, at 142 left of it, at 90 in the middle; its top is higher for a low key; every point of the
    main bow's top lies inside the picture; a drawn sun's arc is used when there is one), the ramp (red at the main
    bow's outer edge, violet at its inner edge, the second bow at 1.21 times the radius with the order reversed, the
    band between them darker than both sides), `afterRainBow` (yes for rain ending into `clear` or `sunny` at
    `morning`, `afternoon`, `goldenHour` and `sunset`; no at `noon`, at night, indoors, in a scene that already had
    one, and when a rainbow is drawn in the scene), the strips per level (2, 1, 1), the shimmer (never faster than
    0.2 Hz, none with reduced motion);
  - the rainbow, widget tests at phone and tablet sizes, portrait and landscape: `weather:rainbow` mounts one
    `LightBow` behind the figures and inside the picture's clip, with no `PaperRainbow`, no blur and no layer; in a
    scene with a drawn rainbow it mounts none and the drawn rainbow's glow is raised while the effect lasts; the
    three variants differ as their table says; `crayon` and `paper` styles draw the same;
  - widget tests at phone and tablet sizes, portrait and landscape: `rainy`, `snowy` and `stormy` scenes mount the
    new components with their layer counts at `full` and `lean`; no `PaperShape.cloud`, `dash` or crayon hatch is
    drawn; a `child` story's storm plays sheet lightning;
  - `integration_test/effects_round_2_test.dart` and `lights_stage_test.dart` (a storm scene with a forked bolt and
    a spark burst) pass on Android phone and tablet in CI; the particle count the probe reports stays within the
    caps;
  - cost: iPad simulator at `full`: each weather case within today's case of the same name + 1.0 ms raster p90.
    Low-end tablet (the coordinator's run): at `lean`, rain at night with shadows and four figures at or under
    18.2 ms raster p90; the first use of each renderer, the rainbow included, has no frame over 100 ms (the atlas and the
    bow's colour ramp are built before the show; today "rainbow glowing" stalls 1.3 s); the lab's "rainbow glowing"
    case at `lean` is at or under 18.2 ms raster p90, and on the iPad simulator at `full` at or under today's case.
- **Non-goals:** drawn clouds (plan 6); families' own pieces for rain, snow or lightning (plan B "Effect pieces and
  props": its `effect:` tags replace a renderer's sprite, and these renderers keep a sprite slot for that); sounds
  (the audio spike); hearts, confetti, leaves and fireflies (they keep their looks, see Decision 6); a family's
  rainbow piece from the library that is not in the scene (plan B's `effect:rainbow`; the bow keeps a slot for it);
  the scan's wording; the epilepsy setting.

## Repository and architecture
All in `theater/effects` (the bottom part); the stage and lighting parts only mount and feed them.

- **`effects/presentation/weather_atlas.dart` (new):** one image built once per game from pictures: a streak (soft,
  bright head), three soft discs (sharp, medium, out of focus), a four-point glint, a hot dot, a hail pellet, four
  splash ring frames, a very large soft disc (fog). Built in `onLoad` of the stage's effects (before the curtain
  opens), so no first-use stall. A cell is reserved per kind for a family's own piece (plan B).
- **`effects/presentation/lit_particles.dart` (new):** `LitParticles`, a particle component like `PaperParticles`
  (struct-of-arrays, one `drawRawAtlas` per layer) with: depth layers (speed, size and alpha factors; the far layer
  mounts behind the figures, the others in front, as today's one third and two thirds), a blend mode per recipe
  (`screen` for rain and snow, `plus` for sparks and glints), a colour by age ramp, stretch along the velocity,
  glints (a per-particle timer) and landings (a splash at the particle's ground line inside the picture). Its
  colour input is `ParticleLight` (the rig's sky ambient lifted toward white, the key's colour, the flash), set by
  the lighting part each frame the rig changed.
- **`effects/domain/weather_recipes.dart` (new, pure):** `LitRecipe` per kind and variant (the table in the
  evaluation: counts, speeds, slant, layers, life), scaled by `DetailBudget.particleFactor`; `variants.json`'s
  `rain.*`, `snow.*` entries keep their ids and gain `streak`, `slant`, `glint`, `splash`.
- **`effects/domain/bolt.dart` (new, pure):** `buildBolt(seed, from, to, {forks})` (midpoint displacement, six
  levels, the offset × 0.52 per level; a fork at a joint with probability 0.25, 12 to 30 % of the stage height long,
  four levels) and `strokesOf(strength, {reduceMotion})`. `ThunderRules` keeps the shake and takes the schedule.
- **`effects/presentation/weather_extras.dart` (changed):** `ThunderFlash` draws the bolt from two images baked once
  per flash at half size (the channel; the forks), each with glow, body and core (`#7896FF` 0.16 at 22 px,
  `#B4C8FF` 0.4 at 8 px, `#FAFCFF` at 2.6 px), with `BlendMode.plus` at the stroke's brightness; its dark overlay
  and white flash go: the flash is `LightRig`'s lightning light (plan 4's `light:lightning`, +0.85, decaying over
  110 ms). The crayon paths (`core/crayon.dart` imports here) go.
- **The rainbow** (`effects/domain/light_bow.dart`, new, pure; `effects/presentation/light_bow.dart`, new;
  `PaperRainbow` in `weather_extras.dart` goes with its blurred bands):
  - **Where it stands** (`bowOf(arc, picture)`): opposite the key. With the picture's rectangle (x0, y0, w, h) and
    the rig's key arc (the drawn sun's when there is one, the time's also when the weather has taken the key away):
    centre x = x0 + w × (0.5 + 0.3 × cos arc), so a morning sun on the left puts the bow on the right; radius of the
    main bow's red edge R = 0.56 h; its top at y0 + h × (0.04 + 0.16 × sin arc), higher for a low sun; the legs fade
    out between 40 % and 56 % of the picture's height (the stage knows no horizon); clipped to the picture.
  - **Its colours** (`bowRamp(variant, level)`, one 256 × 2 pixel image built with the weather atlas): across the
    radius, from inside to outside: pale fringes at 0.845 to 0.885 R (pink-violet and green, alpha 0.09 to 0.16),
    the main bow from violet at 0.897 R through blue, green, yellow and orange to red at R (alpha 0.6 to 0.76, soft
    edges), the dark band from 1.04 to 1.17 R (a blue grey at 0.09), the second bow from red at 1.216 R to violet at
    1.335 R (1.21 = 51° ÷ 42°; alpha 0.2 to 0.3). Nature's main bow is about 2° of 42° wide (5 % of its radius); the
    stage's is 10 % so a child sees the colours on a phone. Under a moon key the colours are mixed 0.6 toward
    `#EBF0FF` (a moonbow looks nearly white).
  - **How it is drawn:** `LightBow` draws the ramp along the arc as a triangle strip (`Canvas.drawVertices` with the
    ramp as an image shader; 48 segments at `full`, 24 at `lean`, 16 at `minimal`). The first strip uses
    `BlendMode.multiply`: light multiplies the drawing (ADR-0036), and on white paper a bow can only show as colour
    taken out of the light, so it tints the light that falls on the picture (the mock-up's first try with a screen
    blend was invisible on the paper). The second strip uses `BlendMode.screen` at 0.4: the bow's glow, what shows on
    a dark picture and at night. `full` draws both; `lean` and `minimal` draw one (multiply where the ambient's
    luminance is 0.5 or more, screen below). No fragment shader of its own, no `saveLayer`, no blur, nothing built
    at first use. It mounts in the looks' back layer (behind the figures, inside the grade), where `PaperRainbow`
    is mounted today.
  - **The shimmer:** the strip's vertex colours carry a brightness per point along the arc: 0.66 to 1, from two slow
    waves (0.1 and 0.17 Hz) that move along the bow in opposite directions, as rain drifting through it; at `lean`
    the whole bow breathes by 10 % at 0.1 Hz; at `minimal` and with reduced motion it is still. Far below any
    flashing limit.
  - **Coming and going:** it fades in over 1.5 s and out over 2.5 s; an effect's bow stays as long as the effect, the
    automatic one 8 s.
  - **Variants** (`variants.json`, ids unchanged; keys `secondary`, `fringes`, `band`, `strength`, `width`, `pale`,
    `shimmer` replace `alpha`, `glow`, `twoArcs`, `bandWidth`; the version 1 keys are read through the mapping of
    plan 2):

    | Variant | Bows | Strength | Extras |
    | --- | --- | --- | --- |
    | `rainbow.bright` (default) | the main bow; at `full` a faint second one (0.5) | 0.8 | the dark band at `full` |
    | `rainbow.glowing` | both bows, the second at full strength | 1.0 | fringes, the dark band, the glow strip at 0.6, the strongest shimmer |
    | `rainbow.pale` | the main bow at 0.8 of its width, mixed 0.45 toward white | 0.45 | none (the boring look) |

  - **When it shows** (`afterRainBow`, read from `weathers.json`'s `afterRain` on `clear` and `sunny`): a story's
    `weather:rainbow` effect always plays, in any weather and at any time (at night at 0.45, as a glow). By itself
    the bow appears once per scene when rain ends inside that scene (a look step, or the end of a rain effect) into
    `clear` or `sunny`, the time has a sky, the scene is not indoors (plan 4's rule), and the key stands lower than
    42° (arc up to 42 or from 138: `dawn`, `morning`, `afternoon`, `goldenHour`, `sunset`), as in nature, where no
    bow is seen with a higher sun. So a default scene (noon) gets none by itself.
  - **A drawn rainbow wins.** The scan already names a drawn rainbow (the `lightsource` word `rainbow`, plan
    glow-tags; `LightTags` in `resources`, `LightWordKind.rainbow` in `effects/domain/light_sources.dart`), whether it
    was cut out as a figure, stands in a stage set or is part of the plate, and the stage already makes it glow along
    its bands. `StageLights` reports `drawnRainbow` (shown in this scene); then neither the effect nor the automatic
    rule mounts a `LightBow`: the drawn rainbow's glow rises to 1.6 times its strength for the effect's time, with
    the slow shimmer on the glow. No tag, scan, stage set or story format change.
- **Removed:** the rain, snow, sparkle and clouds recipes of `recipeFor` in `paper_particles.dart` and their crayon
  halves; `PaperShape.cloud` and `dash`. `PaperParticles` stays for hearts, confetti, leaves, fireflies, rising
  stars and custom particle steps with paper shapes.
- **Where they are mounted:** `effects/presentation/stage_effects.dart` (`StageEffects.back` and `front`), by the
  renderer names the definitions already use (`rain`, `snow`, `particles`, `thunder`, `hail`, `fog`, `clouds`): no
  definition id changes. The script's particle shapes `spark`, `flake` and `drop` (`ParticlesStep`) play through
  `LitParticles`.

```mermaid
flowchart LR
  recipes["weather_recipes.dart, bolt.dart (new, domain)"] --> lit["LitParticles (new)"]
  atlas["WeatherAtlas (new): built before the show"] --> lit
  budget["DetailBudget (plan 3)"] --> recipes
  rig["LightRig (plan 2)"] --> light["ParticleLight (new): sky colour, key colour, flash"]
  light --> lit
  recipes --> thunder["ThunderFlash (changed): baked forked bolt, re-strikes"]
  thunder --> rigflash["the rig's lightning light (plan 4)"]
  rig --> bow["LightBow (new): a ramp along the arc, opposite the key"]
  atlas --> bow
  drawn["StageLights: a drawn rainbow (unchanged tags)"] -. "wins: no LightBow, its glow rises" .-> bow
  bow --> looksback["the looks' back layer (changed: no PaperRainbow)"]
  lit --> stage["StageEffects back and front (changed)"]
  thunder --> stage
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. What rain and snow are made of | Sprites of light from one atlas, blended with screen or plus, lit by the rig | The research: streaks and soft discs that take the scene's light; one draw call per layer keeps the cost of today. Rejected: a full-screen rain shader (a second full-screen pass on the tablet), paper shapes | [weather-renderers](../evaluations/weather-renderers.md) |
| 2. Clouds | The stage draws none; the sky's top darkens | The owner's answer | owner 2026-12-25 |
| 3. The forked bolt | Built once per flash, baked into two images, drawn with plus | A blurred path per frame is a layer per frame; the bake is two image draws | the tablet's numbers |
| 4. Re-strikes and flashing | At most three strokes, later ones dimmer; never more than three flashes in a second; bolts at least 2.5 s apart; reduced motion: one soft flash | Real lightning flickers (dart leaders); today's rule and WCAG 2.3.1 set the limit | research; `ThunderRules` |
| 5. Scary variants | `lightning.forked` stays `scary` with `lightning.sheet` as its gentle counterpart; a `child` story never gets the forked bolt | The audience limits | plan audience-setting |
| 6. The crayon style | It no longer changes light, darkness, rain, snow, hail, fog, sparks, sparkles, lightning or the rainbow (revision 2). The other kinds (hearts, confetti, leaves, fireflies, rising stars, wind's leaves) keep their paper and crayon looks for now. Whether the crayon style is retired for those too (they would play their paper look, the setting "Effects look" would go, the story's `style` field would stay and be ignored) is **decided after the owner has seen this plan's result** (the owner, 2026-12-26: "alright as recommended"); the plan's delivery asks for that look | The owner: "not sure if we want that crayon look at all"; the story's `style` is a format field, so it stays either way | owner 2026-12-25 |
| 7. Counts | By `DetailBudget`, within ADR-0022's caps; glints and splashes only at `full` | ADR-0037 | ADR-0037 |
| 8. The writer's hints | The cloud variants' and the rain's writer hints are reworded to what plays ("the sky darkens") in this plan; the menu's structure is untouched | A hint must not promise clouds the stage doesn't draw; plan 8's live check reads the result | ADR-0030 |
| 9. Plan B's pieces | Each renderer keeps one sprite slot a family piece can fill later | The owner's direction of 2026-12-23 ("all effects that use images or sprites should be modifiable") | FIRST_DRAFT.md, "Effects round 2 …" |
| 10. What the rainbow is made of (revision 2) | A small colour ramp drawn along the arc as one or two triangle strips: multiply to tint the light, screen for the glow | The owner: "based on lighting, multicolored shimmering arcs like a real rainbow". Games read a rainbow's colours from a lookup texture by the angle to the sun (NVIDIA's "Rainbows and fogbows"); on a flat stage the arc is known, so the lookup is a strip. Rejected: a fragment shader over the bow's box (a second large pass on the tablet, and a shader built at first use is the kind of stall measured today); blurred paths (today's `PaperRainbow`: the stall); terms in `stage_grade.frag` (the bow would lie over the figures) | [weather-renderers](../evaluations/weather-renderers.md), "The rainbow" |
| 11. When it shows by itself (revision 2) | Once per scene, when rain ends into fair weather under a key lower than 42°; a story's `weather:rainbow` always plays | Real bows need the sun behind the viewer, rain in front and a sun lower than 42°; a Skyrim weather mod and Cinema 4D's sky use the same gate (rain to clear, a low sun). **Default, owner question open (not blocking; no explicit answer with the approval of 2026-12-26):** say so if the bow should appear only when a story asks; then `afterRain` is left out of the two weathers and nothing else changes | owner 2026-12-26; research |
| 12. A family's rainbow (revision 2) | A drawn rainbow in the scene is used and glows; the stage's bow is not drawn beside it | The owner: "no figures/sprites unless prop or figure by the families, in that case it is used and emanates". It is found through the light tags that exist; the `SkyTags` of plan 6 are not needed for it. A library piece that is not in the scene is plan B's `effect:rainbow` | owner 2026-12-26; plan glow-tags |
| 13. Formats (revision 2) | None changes: `weather:rainbow` and the three variant ids exist in story format v6; the new keys are look definitions at version 2 (plan 2) | Hard rule (formats); ADR-0028 | repo |

## Tasks
### T1 — Recipes, the bolt and the schedule (pure)
- `weather_recipes.dart`, `bolt.dart`, `ThunderRules`; `variants.json` keys; `looks.v2.schema.json`.
- Check: `flutter test test/features/theater/effects/weather_recipes_test.dart bolt_test.dart` (new),
  `test/features/theater/looks`.

### T2 — The atlas and `LitParticles`
- `weather_atlas.dart`, `lit_particles.dart`, `ParticleLight`; rain, drizzle, downpour, storm rain, hail, snow,
  flurry, fog.
- Check: `effects_test.dart` (counts, layers, the caps through `ParticleBudget`), a widget test per weather at
  phone and tablet sizes.

### T3 — Sparks and sparkles
- The `sparkle` renderer and `DirectedKind.impact` through `LitParticles`; the burst's practical light (0.4 s,
  `#FFB262` or the effect's tint); the script's particle shapes `spark`, `flake`, `drop`.
- Check: `effect_player_test.dart`, `runner_effects_clips_test.dart`; `integration_test/effects_round_2_test.dart`.

### T4 — Lightning
- `ThunderFlash` per "Repository and architecture"; the variants `lightning.diagonal` (no forks), `forked`, `sheet`,
  `lame`; the flash through the rig.
- Check: `lighting_test.dart`, `scene_looks_test.dart`; the widget tests of Acceptance; reduced motion.
- Stop if: the bake of a bolt takes more than one frame on the simulator (then bake at a quarter size and report).

### T5 — The rainbow
- `effects/domain/light_bow.dart` (`bowOf`, `bowRamp`, `afterRainBow`, `BowLook` from the variant's keys),
  `effects/presentation/light_bow.dart` (`LightBow`), the ramp in `weather_atlas.dart`; `variants.json` (the three
  rainbow variants' keys), `weathers.json` (`afterRain` on `clear` and `sunny`), `looks.v2.schema.json`,
  `look_values.dart` (`rainbowOf`); `lighting/presentation/scene_look_layer.dart` (`rainbow()` mounts `LightBow`
  or raises the drawn rainbow's glow; the automatic bow when the rain ends), `StageLights.drawnRainbow`;
  `TheaterProbe.look.rainbow` keeps its meaning (a bow or a raised drawn rainbow plays) and gains `rainbowDrawn`;
  `PaperRainbow` removed; the lab's rainbow cases keep their names ("rainbow", "rainbow glowing").
- Before removing `PaperRainbow`: one timeline of the lab's "rainbow glowing" case on the simulator, to record what
  the first frame spends its time on (the expected cause: each band's wide blur is rasterised on first draw); the
  finding goes into [effects](../evaluations/effects.md).
- Check: `flutter test test/features/theater/effects/light_bow_test.dart` (new), `scene_looks_test.dart`,
  `stage_lights_test.dart`; the widget tests of Acceptance; `integration_test/lights_stage_test.dart` gains a scene:
  `morning`, rain that ends, the bow appears by itself, then `weather:rainbow` with `rainbow.glowing` (Android phone
  and tablet in CI).
- Stop if: `drawVertices` with an image shader and vertex colours draws wrongly on one backend (Impeller on Android
  or iOS, or the fallback without shader filters): draw the strip as `drawAtlas` quads from the same ramp instead
  (48 small rotated quads) and note it; no shader and no blur either way.

### T6 — Remove the old looks, measure, docs, delivery
- Remove the paper and crayon weather recipes and shapes; the labs' effect pages and "Measure all" cases renamed
  where a case's renderer changed (the old numbers stay in the evaluation as the "before").
- Measure on the iPad simulator at each level; the tablet's run by the coordinator, pending in the PR until it
  exists; numbers into [effects](../evaluations/effects.md) ("Weather renderers").
- Docs: `docs/effects-catalog.md` (every weather and particle row: renderer, sprites, per level), the
  [evaluation](../evaluations/weather-renderers.md) ("Built": what differs from the recipes),
  `docs/modules/theater.md`, ADR-0036 (consequences: the crayon style), `TASKS.md` (the follow-up "rainbow glowing
  stalls 1.3 s" is closed by T5 once the tablet's first-use number exists), FIRST_DRAFT.md's section "Lights &
  stage: the owner's follow-up (2026-12-26)" marked as built for the rainbow, `docs/log.md`.
- Batch pipeline; next branch `feat/drawn-clouds`.

## Verification
All gates of CLAUDE.md "Build & test"; `effects_round_2_test`, `lights_stage_test`, `sample_stories_test`,
`shadows_test` on Android phone and tablet in CI. Deferred: the owner compares the app's rain, snow, sparks,
forked lightning and rainbow with the mock-up on a phone and a tablet and answers the questions of Decisions 6 and
11; the tablet's "Measure all" with the rainbow's first use.

## Authority
Repository edits in `lib/features/theater/**`, `assets/theater/looks/**`, `tool/story_player/**`, `test/**`,
`integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. No story format change (ids and the `style` field stay), no
dependency, no paid request. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the renderers stay in
the bottom part; the rig lights them through one small value; the detail budget is read, not re-decided).
Submitted for the owner's approval with the batch.

Revision 2 (2026-12-26, the owner's follow-up): the rainbow joins this plan as rendered light (research with sources
in the evaluation, a variant in the mock-up, made from the made-up boats sample only); the mock-up showed that an
added (screen) bow is invisible on white paper, so the bow tints the light and only glows on dark pictures; a drawn
rainbow is used through the light tags that exist; no format changes. Self-review: `LightBow` and its rules stay in
the bottom part `effects` like the other renderers, the look layer stays the one place that mounts it, and it reads
the rig's key through the same small value as the particles.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"); revision 2 stands. Decision 6's
question is settled as recommended (decided after this plan's result); Decision 11 is the default with the owner's
question open.
