---
type: Plan
title: "M5 · Lights & stage · 5/8 · Weather without crayon: rain, snow, sparks, forked lightning and a rainbow of light"
description: "Fifth plan of the batch: new renderers that draw light, not paper: layered rain streaks lit by the sky with glints and splashes, soft snow in three depths with sparkles, hot sparks and magic glints with additive blending, forked lightning built by midpoint displacement with re-strikes and the rig's flash, hail and a soft fog; a rainbow made of light (revision 4: a soft, translucent shimmer without bands or edges opposite the key light, a still fainter and more diffuse reversed second bow, a brief bloom and a few glints when it appears; fainter when it comes by itself after rain; no sprite for the bow, built before the show so nothing stalls; a rainbow the family drew is used in its place and glows); the stage draws no clouds of its own (the sky's top darkens). The crayon style no longer changes weather, light or sparks. Counts follow the detail levels; flashing stays under three a second. Research and a mock-up: docs/evaluations/weather-renderers.md."
tags: [plan, theater, effects, weather, rain, snow, sparks, lightning, rainbow, clouds, performance, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T18:00:00Z }
contract_version: 3
plan_id: weather-renderers
milestone: M5
batch: "Lights & stage"
revision: 4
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
- the owner on the mock-up's rainbow, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's answers on the
  mock-up (2026-12-26)"): the bow by itself after rain: "yes but maybe a bit fainter"; its look: "can your inprove
  more? Lines look almost like drawn. Should be more like a shimmer maybe eve with some sparkle or glow when
  appearing. Idea: if we want two rainbows shown maybe the first looks like the second now, the scond becomes even
  more faint and diffuse." (revision 4: "The rainbow" below, Decisions 10, 11 and 14, T5);
- the research with its sources, the recipes and the mock-up:
  [weather-renderers](../evaluations/weather-renderers.md), https://claude.ai/artifact/Df8DQVZhY5hwB4D6WKuPdo
  (private to the owner);
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (nothing added to the picture; lightning and
  sparks are lights of the rig), [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md) (counts by
  level), ADR-0022 (the caps 300 and 150).

Mode **detailed**: every weather effect's look, flashing and the cost on slow devices.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").
Decided with it: whether the remaining crayon looks are retired is decided after this plan's result (Decision 6).
Decision 11 (the rainbow appears by itself after rain under a low sun) is **decided by the owner 2026-12-26**: "yes
but maybe a bit fainter"; the bow that comes by itself plays at 0.6 of a requested bow's strength. Revision 4
redesigns the bow's look at the owner's word (a shimmer, not drawn lines; a sparkle when it appears); the owner
has not yet seen the new mock-up and judges it and the app's result in the device check. (Revision 3 was the
batch's approval round, which left this plan's content unchanged.)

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
  - a rainbow is light: a soft, translucent shimmer opposite the key light, red outside and violet inside, whose
    colours run into each other without bands and whose edges fade into the sky; on a fast device a second bow
    outside it, fainter and more diffuse still, with the colours reversed and a slightly darker sky between the two;
    its brightness wanders along the arc and across it; when it appears its colours swell for a moment and settle
    and a few glints travel along the arc; it fades out; it plays when a story asks and, fainter, by itself when
    rain ends under a low sun; a rainbow the family drew (a figure or a part of the picture the scan named a
    rainbow) is used in its place and glows; its first use doesn't stall;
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
    main bow's top lies inside the picture; a drawn sun's arc is used when there is one), the ramp (softness: its
    first and last texels are clear, no two neighbouring texels differ by more than 0.02 in alpha or by more than
    12 of 255 in a colour channel, so there is no band and no edge; the main bow's alpha peaks at 0.30 at 0.95 R,
    is under 0.01 at 0.86 R and at 1.04 R, and its hue runs from violet inside to red outside; the second bow peaks
    at 0.12 at 1.275 R, at most 0.4 of the main bow's peak, is wider than the main bow at half its peak and has
    the order reversed; the sky between them is darker than both sides by at most 0.05), `afterRainBow` (yes for
    rain ending into `clear` or `sunny` at `dawn`, `morning`, `afternoon`, `goldenHour` and `sunset`; no at `noon`,
    at night, indoors, in a scene that already had one, and when a rainbow is drawn in the scene; its strength is
    0.6 of the requested bow's and it has no second bow), the strips per level (2, 1, 1), the shimmer (between 0.62
    and 1, no wave faster than 0.25 Hz, none with reduced motion), the appearing (`bowAppear(t)`: the strength is 0
    at 0 s, at most 1.5 times at 1.2 s and exactly 1 from 2.6 s on; with reduced motion it never passes 1; the
    glints: 14, 8 and 0 by level, the first born at 0.2 s, the last gone by 2.3 s, none with reduced motion, every
    one inside the picture and on the bow's bright part);
  - the rainbow, widget tests at phone and tablet sizes, portrait and landscape: `weather:rainbow` mounts one
    `LightBow` behind the figures and inside the picture's clip, with no `PaperRainbow`, no blur and no layer; the
    probe reports glints during the first 2.3 s and none after 3 s; a bow that came by itself reports the strength
    0.6 and one bow; in a scene with a drawn rainbow it mounts none and the drawn rainbow's glow is raised while
    the effect lasts; the three variants differ as their table says; `crayon` and `paper` styles draw the same;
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
    case at `lean` is at or under 18.2 ms raster p90, and on the iPad simulator at `full` at or under today's case;
    the case starts with the bow's appearing, so its glints and bloom are inside the measured frames.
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
  - **Its look (revision 4): a shimmer, not stripes.** The owner on revision 2's mock-up: "Lines look almost like
    drawn. Should be more like a shimmer". A real bow has no lines either: the spectrum is continuous and the bands
    are the eye's doing, the sun's disc (0.5° against a bow 2° wide) blurs it, smaller drops make it broader and
    pastel, a thin curtain of rain makes it faint, and it is rarely even along its arc (the sources:
    [weather-renderers](../evaluations/weather-renderers.md), "The rainbow", "How soft a real bow is"). So each bow
    is a **bell of alpha over a continuous hue**, with no plateau and no edge.
  - **Its colours** (`bowRamp(variant, level)`, one 256 × 2 pixel image built with the weather atlas, premultiplied,
    covering 0.60 R to 1.42 R; after it is filled it is blurred once along its length with a Gaussian of 0.014 R,
    4.4 texels, so the softness is in the texture and costs nothing per frame). Across the radius, from inside to
    outside:

    | Part | Where (shares of R) | Colour | Alpha |
    | --- | --- | --- | --- |
    | the brighter inside (`full`) | 0.62 to 0.95 | white | rises to 0.04 at 0.88, gone at 0.95 |
    | the main bow | centre 0.95 | one continuous hue, violet at 0.885 to red at 1.015 | a bell (cos²) with the peak 0.30 and the half-width 0.095: 0 at 0.855 and at 1.045 |
    | the darker sky between (`full`) | centre 1.095 | a blue grey, `#46506E` | a bell with the peak 0.05 and the half-width 0.045 |
    | the second bow | centre 1.275 (1.21 = 51° ÷ 42° times the main bow's) | the same hue reversed, red at 1.20 to violet at 1.35, mixed 0.25 toward white | a bell with the peak 0.12 and the half-width 0.13: 0 at 1.145 and at 1.405 |

    The main bow now has the strength of revision 2's second bow (its alpha was 0.2 to 0.3; revision 2's main bow
    had 0.6 to 0.76 with edges 0.017 R wide), and the second bow is at 0.4 of that and a third wider, as the owner
    proposed: "the first looks like the second now, the scond becomes even more faint and diffuse". The pale
    fringes of revision 2 are gone (they were four thin lines; in nature they show only when the drops are alike).
    The visible bow is about 19 % of its radius wide, its colours 13 % (nature: 5 %), so a child sees the colours
    on a phone. Under a moon key the colours are mixed 0.35 toward `#EBF0FF` (revision 2: 0.6, which hid the
    fainter bow in the mock-up). At night (no key) the strength is 1.5: the bow lies under the night's light, which
    dims it with the picture, and shows as a faint tint in the dark (revision 2: 0.45, invisible at the new
    strength in the mock-up).
  - **How it is drawn:** `LightBow` draws the ramp along the arc as a triangle mesh (`Canvas.drawVertices` with the
    ramp as an image shader): four rings of vertices at 0.60, 0.90, 1.00 and 1.42 R at `full` (48 segments, 288
    triangles), two rings at `lean` (24 segments) and `minimal` (16). The first strip uses `BlendMode.multiply`:
    light multiplies the drawing (ADR-0036), and on white paper a bow can only show as colour taken out of the
    light, so it tints the light that falls on the picture (the mock-up's first try with a screen blend was
    invisible on the paper). The second strip uses `BlendMode.screen` at 0.8 (revision 2: 0.4): the bow's glow,
    what shows on the dark parts of a picture. `full` draws both; `lean` and `minimal` draw one (multiply where
    the ambient's luminance is 0.5 or more, screen below). No fragment shader of its own, no `saveLayer`, no blur
    per frame, nothing built at first use. It mounts in the looks' back layer (behind the figures, inside the
    grade), where `PaperRainbow` is mounted today.
  - **The shimmer** (vertex colours, so no extra draw): along the arc (s from 0 to 1) the brightness is
    0.82 + 0.10 sin 2π(1.5 s − 0.10 t) + 0.06 sin 2π(2.5 s + 0.17 t) + 0.04 sin 2π(7 s − 0.23 t), between 0.62 and
    1: two slow waves that pass through each other, as rain drifting through the bow, and a finer one that makes
    it glisten. Across the arc the brightness leans: the ring at 0.90 R is multiplied by 1 + 0.12 sin 2π(0.07 t + s)
    and the ring at 1.00 R by 1 − the same, so the bright part wanders between the bow's inside and outside. At
    `lean` the whole bow breathes between 0.9 and 1 at 0.1 Hz; at `minimal` and with reduced motion it is still.
    The fastest wave is 0.23 Hz, far below any flashing limit.
  - **Appearing: a bloom and a few glints** (`bowAppear(t)`, pure; the owner: "some sparkle or glow when
    appearing"). The bow fades in over 1.8 s. While it does, its strength swells to 1.5 times at 1.2 s and settles
    to 1 by 2.6 s (one slow swell, not a flash). And a few glints travel along the arc from the key's side to the
    other end: 14 at `full`, 8 at `lean`, none at `minimal`; one is born every 1.6 s ÷ the count from 0.2 s on, at
    a radius between 0.90 and 1.00 R; each lives 0.45 s (0.12 s in, 0.33 s out), is 1.2 to 2.5 % of the stage
    height large, drifts 2° along the arc and has the bow's colour at its radius. They are the weather atlas's
    four-point glint and soft disc (no new sprite), drawn by one `drawRawAtlas` call with `BlendMode.multiply` at
    0.85 (on white paper a sparkle, too, can only show as colour) and at `full` a second with `BlendMode.plus` at
    0.55, mixed 0.6 toward white (what sparkles on a dark picture); `lean` draws the one its strip uses. The last
    glint is gone 2.25 s after the bow began; after that the bow draws its strips only. With reduced motion: the
    plain fade, no swell, no glints. The glints count against the scene's particle cap (ADR-0022).
  - **Going:** it fades out over 2.5 s; an effect's bow stays as long as the effect, the automatic one 8 s.
  - **By itself it is fainter** (the owner, 2026-12-26: "yes but maybe a bit fainter"): the bow that comes after
    rain plays at 0.6 of the strength a story's `weather:rainbow` has (`afterRain.strength` in `weathers.json`,
    tunable), with the main bow only and its glints at 0.6: a main bow of at most 0.18. Why 0.6: a requested bow is
    what the scene is about, the one that comes by itself is a gift in the background the story did not write and
    must not pull the eye from the figures; the rain that makes it has just thinned out, and a thin curtain of
    drops gives a fainter bow in nature too (WMO Cloud Atlas). 0.6 is a judgement from the mock-up's render (the
    bow is still readable on the paper and clearly fainter than the requested one); it is not measured on a device,
    and the owner judges it in the device check. The second bow would be at 0.07 and is left out.
  - **Variants** (`variants.json`, ids unchanged; keys `secondary`, `band`, `lift`, `strength`, `width`, `soft`,
    `pale`, `shimmer`, `bloom`, `sparkle` replace `alpha`, `glow`, `twoArcs`, `bandWidth`; the version 1 keys are
    read through the mapping of plan 2). `strength` multiplies the ramp's alphas:

    | Variant | Bows | Strength | Extras |
    | --- | --- | --- | --- |
    | `rainbow.bright` (default) | the main bow; at `full` the second bow, the darker sky between and the brighter inside | 1.0 (the main bow at most 0.30) | the shimmer, the bloom, 14 / 8 / 0 glints |
    | `rainbow.glowing` | both bows at `full` and `lean`, the second at 1.5 times (0.18) | 1.3 (the main bow at most 0.39) | the glow strip at 1.0, the shimmer's waves 1.5 times as deep, a bloom to 1.7 times, 20 / 10 / 0 glints, and at `full` one glint every 3 s while it stands |
    | `rainbow.pale` | the main bow at 0.8 of its width, mixed 0.45 toward white | 0.55 | no bloom, no glints, the shimmer half as deep (the boring look) |

  - **When it shows** (`afterRainBow`, read from `weathers.json`'s `afterRain` on `clear` and `sunny`): a story's
    `weather:rainbow` effect always plays, in any weather and at any time (at night as a faint tint, see above). By itself
    the bow appears once per scene when rain ends inside that scene (a look step, or the end of a rain effect) into
    `clear` or `sunny`, the time has a sky, the scene is not indoors (plan 4's rule), and the key stands lower than
    42° (arc up to 42 or from 138: `dawn`, `morning`, `afternoon`, `goldenHour`, `sunset`), as in nature, where no
    bow is seen with a higher sun. So a default scene (noon) gets none by itself. Decided by the owner 2026-12-26
    ("yes but maybe a bit fainter"): it plays at 0.6 of the strength, see "By itself it is fainter".
  - **A drawn rainbow wins.** The scan already names a drawn rainbow (the `lightsource` word `rainbow`, plan
    glow-tags; `LightTags` in `resources`, `LightWordKind.rainbow` in `effects/domain/light_sources.dart`), whether it
    was cut out as a figure, stands in a stage set or is part of the plate, and the stage already makes it glow along
    its bands. `StageLights` reports `drawnRainbow` (shown in this scene); then neither the effect nor the automatic
    rule mounts a `LightBow`: the drawn rainbow's glow rises to 1.6 times its strength for the effect's time, with
    the slow shimmer on the glow; the bloom applies to that glow (1.6 times swells to 2.4 times and settles), and
    no glints are drawn over a family's rainbow. No tag, scan, stage set or story format change.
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
  rig --> bow["LightBow (new): a soft ramp along the arc, opposite the key; glints from the atlas while it appears"]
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
| 6. The crayon style | It no longer changes light, darkness, rain, snow, hail, fog, sparks, sparkles, lightning or the rainbow (revision 2). The other kinds (hearts, confetti, leaves, fireflies, rising stars, wind's leaves) keep their paper and crayon looks for now. Whether the crayon style is retired for those too (they would play their paper look, the setting "Effects look" would go, the story's `style` field would stay and be ignored) is **decided after the owner has seen this plan's result** (the owner, 2026-12-26: "alright as recommended"); the plan's delivery asks for that look. **Decided by the owner 2026-12-28** ("yes, build lit paper in plan B as recommended"): hearts, confetti and leaves become lit paper, fireflies and rising stars light, paper and crayon and the setting retire for them; built in plan B (FIRST_DRAFT.md, "Lit paper for the remaining effects") | The owner: "not sure if we want that crayon look at all"; the story's `style` is a format field, so it stays either way | owner 2026-12-25 |
| 7. Counts | By `DetailBudget`, within ADR-0022's caps; glints and splashes only at `full` | ADR-0037 | ADR-0037 |
| 8. The writer's hints | The cloud variants' and the rain's writer hints are reworded to what plays ("the sky darkens") in this plan; the menu's structure is untouched | A hint must not promise clouds the stage doesn't draw; plan 8's live check reads the result | ADR-0030 |
| 9. Plan B's pieces | Each renderer keeps one sprite slot a family piece can fill later | The owner's direction of 2026-12-23 ("all effects that use images or sprites should be modifiable") | FIRST_DRAFT.md, "Effects round 2 …" |
| 10. What the rainbow is made of (revisions 2 and 4) | A small colour ramp drawn along the arc as one or two triangle strips: multiply to tint the light, screen for the glow. Since revision 4 the ramp is soft: bells of alpha over a continuous hue, blurred once when it is built | The owner: "based on lighting, multicolored shimmering arcs like a real rainbow". Games read a rainbow's colours from a lookup texture by the angle to the sun (NVIDIA's "Rainbows and fogbows"); on a flat stage the arc is known, so the lookup is a strip. Rejected: a fragment shader over the bow's box (a second large pass on the tablet, and a shader built at first use is the kind of stall measured today); blurred paths (today's `PaperRainbow`: the stall); terms in `stage_grade.frag` (the bow would lie over the figures) | [weather-renderers](../evaluations/weather-renderers.md), "The rainbow" |
| 11. When it shows by itself (revision 2; decided, revision 4) | Once per scene, when rain ends into fair weather under a key lower than 42°, at 0.6 of a requested bow's strength and with the main bow only; a story's `weather:rainbow` always plays at its full strength | Real bows need the sun behind the viewer, rain in front and a sun lower than 42°; a Skyrim weather mod and Cinema 4D's sky use the same gate (rain to clear, a low sun). **Decided by the owner 2026-12-26: "yes but maybe a bit fainter".** 0.6: a bow nobody asked for stays in the background, and a thinning rain gives a fainter bow in nature too; the factor is a judgement from the mock-up, not a device measurement, and `afterRain.strength` is a definition value the device check can change | owner 2026-12-26; research |
| 12. A family's rainbow (revision 2) | A drawn rainbow in the scene is used and glows; the stage's bow is not drawn beside it | The owner: "no figures/sprites unless prop or figure by the families, in that case it is used and emanates". It is found through the light tags that exist; the `SkyTags` of plan 6 are not needed for it. A library piece that is not in the scene is plan B's `effect:rainbow` | owner 2026-12-26; plan glow-tags |
| 14. The bow's look (revision 4) | A soft, translucent shimmer: no bands, no edges; the main bow at the strength of revision 2's second bow (at most 0.30), the second at 0.12 and a third wider; brightness that wanders along and across the arc; on appearing a bloom to 1.5 times and 14 glints that travel along the arc for 2 s | The owner, 2026-12-26: "Lines look almost like drawn. Should be more like a shimmer maybe eve with some sparkle or glow when appearing … the first looks like the second now, the scond becomes even more faint and diffuse". Real bows are soft for the reasons the research names. The softness is baked into the ramp and into the mesh's vertex alphas, the sparkle is a handful of atlas sprites for two seconds. Rejected: a blur or a `saveLayer` per frame (the tablet's cost, and today's stall), a fragment shader for the bow, particles along the whole arc for as long as it stands (it would read as glitter, not light), keeping revision 2's pale fringes (thin lines again) | owner 2026-12-26; [weather-renderers](../evaluations/weather-renderers.md), "How soft a real bow is" |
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
- `effects/domain/light_bow.dart` (`bowOf`, `bowRamp` with its bells and its one blur, `bowShimmer`, `bowAppear`
  with the glints' schedule, `afterRainBow`, `BowLook` from the variant's keys),
  `effects/presentation/light_bow.dart` (`LightBow`: the mesh, the strips and the glints' atlas draw), the ramp in
  `weather_atlas.dart`; `variants.json` (the three rainbow variants' keys), `weathers.json` (`afterRain` with its
  `strength` 0.6 on `clear` and `sunny`), `looks.v2.schema.json`,
  `look_values.dart` (`rainbowOf`); `lighting/presentation/scene_look_layer.dart` (`rainbow()` mounts `LightBow`
  or raises the drawn rainbow's glow; the automatic bow when the rain ends), `StageLights.drawnRainbow`;
  `TheaterProbe.look.rainbow` keeps its meaning (a bow or a raised drawn rainbow plays) and gains `rainbowDrawn`,
  `rainbowStrength`, `rainbowBows` and `rainbowGlints`;
  `PaperRainbow` removed; the lab's rainbow cases keep their names ("rainbow", "rainbow glowing").
- Before removing `PaperRainbow`: one timeline of the lab's "rainbow glowing" case on the simulator, to record what
  the first frame spends its time on (the expected cause: each band's wide blur is rasterised on first draw); the
  finding goes into [effects](../evaluations/effects.md).
- Check: `flutter test test/features/theater/effects/light_bow_test.dart` (new), `scene_looks_test.dart`,
  `stage_lights_test.dart`; the widget tests of Acceptance; `integration_test/lights_stage_test.dart` gains a scene:
  `morning`, rain that ends, the bow appears by itself at 0.6 with one bow, then `weather:rainbow` with
  `rainbow.glowing` at its full strength with its glints (Android phone and tablet in CI).
- Stop if: `drawVertices` with an image shader and vertex colours draws wrongly on one backend (Impeller on Android
  or iOS, or the fallback without shader filters): draw the strip as `drawAtlas` quads from the same ramp instead
  (48 small rotated quads) and note it; no shader and no blur either way. If the ramp shows steps on a device
  (texture precision or filtering): build it 512 texels long and report it.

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
forked lightning and rainbow with the mock-up on a phone and a tablet (the rainbow: its softness, its shimmer, the
bloom and the glints when it appears, the fainter bow after rain, the second bow, a bow at night) and answers the
question of Decision 6; the tablet's "Measure all" with the rainbow's first use.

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
question is settled as recommended (decided after this plan's result); Decision 11 was then a default and is
decided since revision 4.

Revision 4 (2026-12-26, the owner's answers on the mock-up; revision 3 was the batch's approval round and changed
nothing here): Decision 11 is decided ("yes but maybe a bit fainter": the bow by itself at 0.6, single), and the
bow's look is redesigned at the owner's word (Decision 14): bells of alpha over a continuous hue in a ramp that is
blurred once when it is built, the main bow at revision 2's second bow's strength (0.30), the second at 0.12 and
wider, the shimmer along and across the arc in the vertex colours, and on appearing a bloom and up to 14 glints from
the atlas for two seconds. The mock-up was rebuilt and rendered headlessly (a morning, the appearing at four
moments, the bow by itself, a night, a moonlit night, the lean level); in those renders the bow at night was
invisible at the new strength until it was raised to 1.5, and the moonbow until it was mixed less toward white
(0.35). The glints multiply because added light does not show on white paper (the rule revision 2 found for the
bow). All numbers come from the browser mock-up; none is measured in the app or on a device, and the owner has not
yet seen the new mock-up. Self-review: everything stays in the bottom part `effects`; one new pure function
(`bowAppear`), no new port, no format change; the cost per frame is the same one or two `drawVertices` calls, plus
one or two atlas draws of at most 20 sprites during the first 2.3 s.

Note (2026-12-26, no revision): the owner chose option (a) for the flats gap of plan lights-quick-wins ("Should I add (a) to the start of 'Lights & stage'?": "yes"); plan 1 (revision 2) makes the picture's rectangle the plate's rectangle in stage-set screens. The rainbow's place (`bowOf(arc, picture)`) reads that rectangle. Nothing in this plan's tasks changes.

## Execution notes (nonbinding)
- Start 2026-12-27 on `feat/weather-renderers` from `origin/main` 450a62f1 (PR #237 merged; baseline 3c1156a5,
  the newer commits are plans 1 to 4, which this plan builds on), with plan 4's notes and Done commits. No files had
  local changes before the first edit. The GPU fix `fix/lit-figure-blends` (Impeller drops a paint's blend mode
  when an image is drawn through a matrix colour filter) is open in another worktree: no renderer here pairs a
  colour matrix with a blend mode.
- T1 done: `effects/domain/bolt.dart` (`buildBolt`: 65 points, forks at a quarter of the joints within the level's
  cap; `strokesOf`, `boltAt`, `boltFlashAt`), `ThunderRules.maxStrokes`, `boltGapSeconds` 2.5, `flashDecaySeconds`
  0.11, `mayStrike`; `effects/domain/weather_recipes.dart` (`LitRecipe`, `LitLayer`, `LitRecipes`, `ParticleLight`,
  `sparkColourAt`); `StreamLook` gains `streak`, `slant`, `glint`, `splash` (variants.json, schema); the rainbow's
  domain (`light_bow.dart`, T5's) is written with it because `BowLook` replaces `RainbowLook` in the look values
  (`rainbowOf` reads the paper rainbow's keys through a mapping), `weathers.json` `afterRain` 0.6 on `clear` and
  `sunny` (`WeatherValues.afterRain`). Decisions: counts are the variant's count × the level's particle factor
  (rain 150/90/53); `rain.rain` count 140 → 150 and `rain.downpour` speed 1.5 → 1.3 (the mock-up's 1500 against
  1150); three keys beyond the plan's list for the bow (`secondaryLean`, `glintEvery`, `glowStrip`: the glowing
  variant's second bow at lean, its glint every 3 s and its glow strip at 1.0), `sparkle` a pair (full, lean).
  The cloud and rain writer hints reworded (Decision 8).
- T2 done (2026-12-27): `weather_atlas.dart` (one 384 × 128 white sprite atlas, built before the show by
  `StageEffects.load()` from `TheaterGame.onLoad`, disposed with the stage; the bow's ramp images cached there) and
  `lit_particles.dart` (`LitParticles`: arrays, one `drawRawAtlas` per depth layer, colours through
  `BlendMode.modulate`, the field's blend screen/plus/over in the paint, never a colour filter); rain, drizzle,
  downpour, storm rain, hail, snow, flurry and fog play through it, the far layer in `effects.back` (inside the
  grade), the others in front; `ParticleLight` from the rig in `SceneLookLayer._setGrade`, lightning's flash through
  `StageEffects.flash` (the grade's). Decisions: clouds draw nothing, the grade gets a `cloudBand` (the larger of it
  and the rig's band plays; `CloudLook.skyBand` = 0.1 + 1.3 × shade, at most 0.5, × the step's strength) eased over
  1.5 s; the fog part is the grade's veil (`effectFog`, the larger of it and the rig's) plus three drifting soft
  discs of light in front, `PaperFog` removed; the rain and snow effects keep their stage tint (so light streaks
  read on white paper). Probe: `TheaterProbe.weather` (rain, snow, hail, sparks alive, fog, cloud band, flash, bolt).
  Checks: `effects_test.dart` (counts per level 150/90/53, the parts add up, far layer behind, splashes only at full,
  the shared cap, reduced motion, crayon = paper), `weather_renderers_screen_test.dart` (rainy, snowy, stormy at four
  screen sizes, full and lean), `scene_looks_test.dart` (cloud band, the weather's rain as light, fog veil).
- T3 done (2026-12-27): sparkles are a burst of `LitParticles` (plus, the effect's palette), `DirectedKind.impact`
  flings sparks (`LitRecipes.sparks`, plus) with a burst light (`LightingSteps.burstLight`: a practical, 0.8 of
  `#FFB262` fading out over 0.4 s, through `effectLight`, so it counts against the six practicals); the toolkit's
  spark, flake and drop shapes play as light (`customLitParticles`, `isLitShape`; a figure's sprite stays paper).
  Decision: `PaperShape.cloud` became `puff` (smoke keeps it), `dash` is gone (impact: sparks; its paper fallback
  takes `scrap`). Checks: `stage_lights_test.dart` (impact sparks, burst light gone after 0.4 s, custom sparks as
  light), `effect_player_test.dart`, `format_v2_stage_test.dart` (the sparkle bursts as light).
- T4 done (2026-12-27): `ThunderFlash` rewritten: the bolt from `buildBolt` baked once into two half-size images
  (channel; forks) with glow/body/core (core only where the level has no blurred glow), drawn with `BlendMode.plus`
  at the stroke's brightness; strokes from `strokesOf`; the flash goes to the grade (`StageGrade.boltFlash`, added to
  the light effects' `flash`; `totalFlash` feeds the shader, the fallback and the contour glows) through `onFlash`;
  no dark overlay, no white rectangle. Variants: none = sheet (flash only), zigzag = lame (short, 0.6), diagonal (no
  forks), forked (6/4/2 forks by level). Bolts keep 2.5 s apart (`ThunderRules.mayStrike` in `SceneLookLayer`; one
  asked too soon strikes when the gap has passed, not dropped). Deviation: the variants' `darkSky` no longer draws (the
  stormy weather's sky band darkens instead); the lightning writer hints reworded. Bake time not measured yet (T6's
  measurement). Checks: `lighting_test.dart`, `looks_test.dart` (forks, sheet without bolt), `scene_looks_test.dart`
  (flash through the grade and back to 0, reduced motion one soft flash without forks, a child's storm plays sheet
  lightning).
- T5 done (2026-12-27): `effects/presentation/light_bow.dart` (`LightBow`: the ramp from the atlas drawn with
  `drawVertices` along four rings × 48 segments at full (288 triangles), two rings × 24 / 16 at lean / minimal;
  strips multiply + screen at full, one by the ambient's luminance at lean/minimal; shimmer, lean, bloom, fade-out and
  the legs' fade as vertex colours over a ramp stored twice as strong (`WeatherAtlas.rampHeadroom`), so the bloom and
  the night's 1.5× need no second ramp; glints from the atlas's glint and soft disc, multiply 0.85 and at full plus
  0.55 mixed to white, lent from the particle budget while they play); `SceneLookLayer.rainbow()` mounts it in the
  looks' back layer, or, with a drawn rainbow in the scene (`StageLights.drawnRainbow`, now also a cast figure with
  the rainbow word), raises the drawn one's glow (`MagicGlow.boost`, `FigureLightGlow.boost`, `StageLights.rainbowBoost`:
  1.6×, with the bloom 2.4× at its top, the slow shimmer, easing back over 2.5 s); the bow by itself when rain ends
  (a look step to a dry weather or the end of a rain step) through `afterRainBow` with `StageLook.afterRain`, once
  per scene, 8 s; every catalog rainbow ramp (and its by-itself version) warmed in `useLooks`; `PaperRainbow`
  removed; probe `look.rainbowDrawn`, `rainbowStrength`, `rainbowBows`, `rainbowGlints`; the labs' "rainbow" and
  "rainbow glowing" cases draw `LightBow` under their names. Decisions: a step's strength is not applied to a
  requested bow (it plays at its variant's strength); the night factor applies where no key shines and the stage is
  not as drawn (a night, a room). Deviations: the second bow's peak is 0.118 (the plan's 0.12 was above 0.4 of the
  main bow's after the one blur, which lowers the narrower main bow more); the shimmer is clamped at 1.0 (the plan's
  waves add up to 1.02); the main bow's alpha at 0.86 R and 1.04 R is 0.013 with the plan's own blur of 0.014 R (the
  plan's "under 0.01" can't hold with it; the softness kept, the test checks under 0.015). The simulator timeline of
  the old "rainbow glowing" was not taken: an iOS simulator runs debug builds only, whose timeline doesn't show the
  raster cost; the code shows the cause (finding in `docs/evaluations/effects.md`, "Weather renderers"). Checks:
  `light_bow_test.dart` (19), `scene_looks_test.dart` (rainbow step, the bow by itself once, none at noon, the drawn
  rainbow's raised glow), `weather_renderers_screen_test.dart` (the glowing bow with glints, none after 3 s, the bow
  by itself 0.6 with one bow, four sizes); `integration_test/lights_stage_test.dart` gains the weather test (storm
  rain, forked bolt, sparks; the bow by itself; the glowing bow with glints and a screenshot pixel check).
- T6 (2026-12-27, in progress): the old paper and crayon weather recipes, `PaperRainbow` and `PaperFog` are gone (no
  reference left in `lib`, `test`, `tool`); the labs' measure cases renamed where their renderer changed (effects lab:
  `sparkle|rain|snow|clouds (light)` replace their paper and crayon pairs, the worst and cap cases say "lit"; lighting
  lab: "impact sparks of light", "stormy (lit rain, bolt, grade)", "foggy (grade veil)"; looks lab: "mood boring (tiny
  glows, plain grey sky band)", "stormy (storm sky band, lit downpour, diagonal bolt)", "lit snow flurry", the worst
  case's names; the rainbow cases keep their names so the first use compares directly; the lights bench's names
  describe scenes, not renderers, and stay). Fog's drifts now 3 / 3 / 0 as the recipe (T1's count gave 1 at minimal).
  Docs: the effects catalog, the theater page ("The weather renderers"), the evaluation's "Built", effects
  "Weather renderers" (the old first-use stall's cause), ADR-0036's note on the crayon style, the glossary and §12's
  "Effects look", FIRST_DRAFT.md (the follow-up built), `TASKS.md` (the plan ticked, the stall follow-up open until
  the tablet's number, Decision 6 in the device checks), `docs/log.md`. `origin/main` (docs only, PR #236) merged.
  Code review (medium) found four issues, all fixed with tests (b48c7c44): a bolt held back by the gap struck in the
  next scene; a clouds part with a length left the sky dark; a drawn rainbow counted while its glow was off; the
  toolkit's edge sources ignored their edge. The probe's `weather.bolt` now stays until the flash has gone (a stroke
  lasts 0.05–0.09 s, which CI's 3 fps frames step over). Android emulator (Pixel 7 API, cold boot, animations off,
  settled, `--flavor play`): `lights_stage_test` passes; screenshots looked at: the bow by itself (faint, soft, glints)
  and the glowing double bow (soft colours, second bow, glints) draw right on the GPU (the pixel check: colour change
  52 at its top, 68 on a leg); the figures draw as black silhouettes there, the known regression of
  `fix/lit-figure-blends`, not this plan. Found, not this plan's: on the street sample the cut-out sun still painted
  on the plate is no light source, so the key keeps the morning's arc and the bow stands under the drawn sun.
- T6 (continued, 2026-12-27): merged `origin/main` with fix lit-figure-blends (PR #238; `docs/log.md` conflict kept
  both entries); the bolt's draw is guarded with its `ImageDrawRecorder` (no colour matrix, plus only). On the
  emulator rain still showed nothing: a `drawRawAtlas` with the advanced blend screen drew no rain under Impeller
  while the plus-blended glints showed, and a streak was scaled by its length alone (about one device pixel wide);
  streaks now take their width from the recipe's size and the lit fields draw screen as plus (a test keeps advanced
  blends out). `weather-storm-rain.png` now shows the rain as thin light streaks on the stormy sky (flash 0.5, forks,
  130 rain, 59 sparks). The bow-after-rain check now allows its bloom (0.55–0.95; seen 0.74). Emulator stopped.
  iPad simulator "Measure all" before (`origin/main` b72d2d44) and after: see the effects evaluation.
- Code review (medium) of the streak and blend changes: three findings, all fixed with tests: a long streak
  (variant `streak` 3) was cut short by the cell's 128 rows (now drawn a little wider instead), a short streak kept
  only its bright head (the atlas now bakes the streak in four lengths, a cut keeps at least half its fade), and the
  rainbow's glint pass still drew multiply through `drawRawAtlas` (now source-over; `ImageDrawRecorder` records atlas
  blends and the bow's test checks them).
- Final gates on a64e56a1: format, analyze, boundaries, SPDX, OKF validator, `flutter test` 5066 passed (licences,
  website and store texts passed on 2145bdfb, no dependency or text change since). Intent: push
  `feat/weather-renderers` and open the PR (not merged by this session).
- Pushed `feat/weather-renderers` at 1967e837; PR #240 opened (https://github.com/AlSherif/kritzel-theater/pull/240);
  CI run 52167951732, Platform run 52167951625. This line is committed locally only (no notes-only push).
- Platform run 52167951625 failed in android-test (tablet 2/3): the storm's check sampled the stage's flash once per
  frame, and at CI's 3 fps the flash (gone in a tenth of a second) was stepped over (0.03 seen). Fix: `ThunderFlash`
  latches each stroke's peak as its time comes (`struck`), the probe reports it with the bolt and the check reads it;
  a unit test steps a bolt with 0.4 s frames (frames see under 0.2, `struck` the brightest stroke's peak). The glowing
  bow's check also waits until it has seen a glint (they show for about two seconds). Sparks (0.5–1.3 s) and the bow
  after rain hold longer than a slow frame. Merged `origin/main` with story-audiences (PR #239; `docs/log.md` and the
  glossary row in the architecture kept both sides). A fresh Pixel Tablet emulator (swiftshader, cold boot, animations
  off, settled, `--flavor play`) passed `lights_stage_test` three times; the frames saw a flash of only 0.09–0.17 each
  time (the old check would have failed), `struck` 0.71. The storm's screenshot now waits for rain > 100 alive:
  thin light streaks on the stormy sky, sparse (130 across the stage). A visual "brighter during the bolt" check was
  not added: at 3 fps no frame reliably falls on the flash.
- Platform run 52178414050 failed in android-test (tablet 3/3): `sample_show_test`'s replay opening timed out
  ("scenery opening: not within 2 min"; the same flake hit PR #239's first run). From the code: the stage can't step
  over a progress moment (its tweens report their last frame with the activity before going idle, and each report
  checks a pending pause; a unit test steps the opening with 0.5 s and 3 s frames and pauses inside it), so the gap was
  in the test: the pause was armed only after the replay's tap and first frame, and on a slow emulator that frame (the
  log shows a large JIT compile right then) can outlast the whole opening. `sceneryAt` now arms its pause before what
  leads to the moment (the tap, the screenshots before the pan and the fade). The other `pauseWhen` users arm while
  the stage is frozen or wait for lasting states. Merged `origin/main` with the story-audiences follow-ups (PR #241;
  `docs/log.md` kept both sides).
- Done: merged 2026-12-28 as PR #240 (merge commit 439b035b; two CI fixes on the way: the lightning flash latched as `struck`, the sample show's scenery pauses armed before their trigger); the owner's device checks are open (rain, snow, sparks, forked lightning, the rainbow; the rain reads faint on the tablet emulator, a look to judge), Decision 6's crayon question and the tablet's "Measure all". Not to be resumed.
