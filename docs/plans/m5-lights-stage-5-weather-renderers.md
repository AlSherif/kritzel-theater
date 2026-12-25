---
type: Plan
title: "M5 · Lights & stage · 5/8 · Weather without crayon: rain, snow, sparks and forked lightning"
description: "Fifth plan of the batch: new renderers that draw light, not paper: layered rain streaks lit by the sky with glints and splashes, soft snow in three depths with sparkles, hot sparks and magic glints with additive blending, forked lightning built by midpoint displacement with re-strikes and the rig's flash, hail and a soft fog; the stage draws no clouds of its own (the sky's top darkens). The crayon style no longer changes weather, light or sparks. Counts follow the detail levels; flashing stays under three a second. Research and a mock-up: docs/evaluations/weather-renderers.md."
tags: [plan, theater, effects, weather, rain, snow, sparks, lightning, clouds, performance, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
contract_version: 3
plan_id: weather-renderers
milestone: M5
batch: "Lights & stage"
revision: 1
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 5/8 · Weather without crayon: rain, snow, sparks and forked lightning

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 5. Inputs:
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"): "I am not sure if we want that crayon
  look at all. some beautifully rendered glittering rain and snow might be nicer, spark definitely no crayon";
  clouds "the only thing where it may be okay, but they should definitely look better too, or maybe we don't even
  need to show clouds if none were drawn. We use indirect effect as before and the sky just darkens and spawns the
  rain"; "please look for nice effects for rain, snow, sparks"; "for super special effects or scary strong storms
  some forked lightning would be great, maybe you can reconstruct that effect with the engine";
- the research with its sources, the recipes and the mock-up:
  [weather-renderers](../evaluations/weather-renderers.md), https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo
  (private to the owner);
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (nothing added to the picture; lightning and
  sparks are lights of the rig), [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md) (counts by
  level), ADR-0022 (the caps 300 and 150).

Mode **detailed**: every weather effect's look, flashing and the cost on slow devices.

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
  - the stage draws no clouds: `weather:clouds`, `cloudy`, `rainy`, `snowy` and `stormy` darken the top of the sky
    (plan 2's sky band, by the cloud variant); drawn clouds are plan 6;
  - `StoryStyle.crayon` and the setting "Effects look" change none of the above.
- **Acceptance:**
  - unit tests: the bolt builder with a seed (65 points on the channel, forks within the level's cap, every point
    inside the picture, the channel ends on the ground band); the stroke schedule (at most three strokes, the later
    ones dimmer, never more than three flashes in any second, bolts at least 2.5 s apart; one soft flash with reduced
    motion); every recipe's count at each level within ADR-0022's caps; the rain's colour from a rig;
  - widget tests at phone and tablet sizes, portrait and landscape: `rainy`, `snowy` and `stormy` scenes mount the
    new components with their layer counts at `full` and `lean`; no `PaperShape.cloud`, `dash` or crayon hatch is
    drawn; a `child` story's storm plays sheet lightning;
  - `integration_test/effects_round_2_test.dart` and `lights_stage_test.dart` (a storm scene with a forked bolt and
    a spark burst) pass on Android phone and tablet in CI; the particle count the probe reports stays within the
    caps;
  - cost: iPad simulator at `full`: each weather case within today's case of the same name + 1.0 ms raster p90.
    Low-end tablet (the coordinator's run): at `lean`, rain at night with shadows and four figures at or under
    18.2 ms raster p90; the first use of each renderer has no frame over 100 ms (the atlas is built before the
    show; today "rainbow glowing" stalls 1.3 s).
- **Non-goals:** drawn clouds (plan 6); families' own pieces for rain, snow or lightning (plan B "Effect pieces and
  props": its `effect:` tags replace a renderer's sprite, and these renderers keep a sprite slot for that); sounds
  (the audio spike); the rainbow, hearts, confetti, leaves and fireflies (they keep their looks, see Decision 6); the
  epilepsy setting.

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
| 6. The crayon style | It no longer changes light, darkness, rain, snow, hail, fog, sparks, sparkles or lightning. The other kinds (hearts, confetti, leaves, fireflies, rising stars, the rainbow, wind's leaves) keep their paper and crayon looks for now. **Owner question (not blocking):** retire the crayon style for those too (they would play their paper look, the setting "Effects look" would go, the story's `style` field would stay and be ignored)? Recommended: yes, after the owner has seen this plan's result | The owner: "not sure if we want that crayon look at all"; the story's `style` is a format field, so it stays either way | owner 2026-12-25 |
| 7. Counts | By `DetailBudget`, within ADR-0022's caps; glints and splashes only at `full` | ADR-0037 | ADR-0037 |
| 8. The writer's hints | The cloud variants' and the rain's writer hints are reworded to what plays ("the sky darkens") in this plan; the menu's structure is untouched | A hint must not promise clouds the stage doesn't draw; plan 8's live check reads the result | ADR-0030 |
| 9. Plan B's pieces | Each renderer keeps one sprite slot a family piece can fill later | The owner's direction of 2026-12-23 ("all effects that use images or sprites should be modifiable") | FIRST_DRAFT.md, "Effects round 2 …" |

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

### T5 — Remove the old looks, measure, docs, delivery
- Remove the paper and crayon weather recipes and shapes; the labs' effect pages and "Measure all" cases renamed
  where a case's renderer changed (the old numbers stay in the evaluation as the "before").
- Measure on the iPad simulator at each level; the tablet's run by the coordinator, pending in the PR until it
  exists; numbers into [effects](../evaluations/effects.md) ("Weather renderers").
- Docs: `docs/effects-catalog.md` (every weather and particle row: renderer, sprites, per level), the
  [evaluation](../evaluations/weather-renderers.md) ("Built": what differs from the recipes),
  `docs/modules/theater.md`, ADR-0036 (consequences: the crayon style), `TASKS.md` (the follow-up "rainbow glowing
  stalls 1.3 s": the atlas warm-up covers the weather; the rainbow's own warm-up stays open unless fixed here),
  `docs/log.md`.
- Batch pipeline; next branch `feat/drawn-clouds`.

## Verification
All gates of CLAUDE.md "Build & test"; `effects_round_2_test`, `lights_stage_test`, `sample_stories_test`,
`shadows_test` on Android phone and tablet in CI. Deferred: the owner compares the app's rain, snow, sparks and
forked lightning with the mock-up on a phone and a tablet and answers Decision 6's question; the tablet's "Measure
all".

## Authority
Repository edits in `lib/features/theater/**`, `assets/theater/looks/**`, `tool/story_player/**`, `test/**`,
`integration_test/**`, `docs/**`, `TASKS.md`. No story format change (ids and the `style` field stay), no
dependency, no paid request. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the renderers stay in
the bottom part; the rig lights them through one small value; the detail budget is read, not re-decided).
Submitted for the owner's approval with the batch.
