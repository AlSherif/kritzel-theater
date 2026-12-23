---
type: Catalog
title: "Effects catalog: what the stage can show, and what is wanted"
description: "Every staging capability the writer and the stage share today (stage and figure effects, figure actions, lighting steps, scene and story looks, effect variants, toolkit presets, scene changes, drawn lights and sky bodies, staging tags, prop-like capabilities, stage settings), each with its ids and writer words, settings with ranges and defaults, whether it draws cut-out pieces, and where it lives in code; beside it every requested or desired effect, prop and feature from the effect wishes evaluation (1,041 kept writer answers, 2026-12-23) and the owner's answers, with evidence, status and a suggested id and settings."
tags: [catalog, effects, looks, lights, props, theater, stories, writer, roadmap]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T21:00:00Z }
---

# Effects catalog: what the stage can show, and what is wanted
Asked for by the owner on 2026-12-23: "make a list of existing effects and props etc. and beside it or in the same
list, a list of requested desired props and effects - all with accurate descriptions - to track what we have and where
we potentially want to be."

**How it stays current.** The code is authoritative; this page follows it. Every plan that adds, changes or removes an
effect, a look, a light, a scene change, a staging tag or a prop capability updates this page in the same pull request:
it moves a row from [Wanted](#wanted) to [What exists](#what-exists) with its code path, or changes the row. A new wish
(from an evaluation, a live check's AI wishes or the owner) gets a row under Wanted with its evidence. State at `main`
`1c69bff` (story format v5, writer LLM format 2).

**Columns.** *Ids and writer words*: the stored id or kind, and the word the writer's AI writes (LLM format 2).
*Settings*: what can be set, with ranges and defaults. *Pieces*: whether it draws cut-out pieces — "built-in" (shapes
painted in code by `PaperAtlas`, see [theater](modules/theater.md#effects)), "figure" (a family figure's cut-out), or
"–". *Code*: the script type (`lib/features/stories/script/domain/`) and where the theater plays it
(`lib/features/theater/`). Strength words everywhere: soft 0.3, normal 0.6, strong 0.9.

**Evidence** under Wanted: stories out of 1,041 kept writer answers (one eval job each; the effect wishes evaluation,
2026-12-23, 0 USD, run locally because its sources include stories on the owner's child's drawings; only counts and
effect words are recorded here). Free-text word counts are out of 522 free texts (stage wishes and open effect texts).
Closed menus hid wishes, so counts of missing things are lower bounds.

## Summary
- **Exists:** 123 rows in 13 groups: 10 stage effects, 11 figure effects, 13 figure actions, 7 lighting steps, 8
  weathers, 5 times of day and their scene-look words, 9 mood looks, 5 seasons, 38 effect variants (9 rows, one per
  renderer), 10 toolkit presets, 7 scene-change kinds and the travel, 6 stage-wide light and sky rules, 5 staging tag
  groups, 6 prop-like capabilities, 5 stage settings.
- **Wanted:** 59 rows: 42 planned in [effects round 2](plans/m4-single-effects-round-2.md) (plan A, revision 2), 2
  in the follow-up plan "Shadows", 7 in plan B (pieces and props), 1 shared by plan A and plan B (how models use light
  sources, pieces and props: their assess-and-adjust rounds), 7 ideas (some rows group several ids).
- **Biggest gaps by demand:** effect settings that reach the stage (795 stories), pieces from the family's figures (747,
  plan B), warm light (147), the time words evening and morning (84), props (48, plan B); the owner's wishes of
  2026-12-23 without measured demand yet: hierarchical ids, light tints beyond warm, darkness with a source, shadows.

## What exists
### Stage effects (the `effect` step on the stage)
`StageEffectStep(kind, target, intensity 0..1 default 0.6, colour, at, direction, duration, variant)`, ended by
`StageEffectEnd(kind)` (null: every lasting one). Played by `StageEffects` (`effects/presentation/stage_effects.dart`,
back layer behind the figures, front layer over them) and `SceneLookLayer` (`stage/presentation/scene_look_layer.dart`).
The writer sets only the kind today: intensity, colour, point, direction and length exist and play but the mapper never
sets them (every effect in the test stories plays at 0.6). Rules (`effects/domain/effect_rules.dart`): one light at a
time (night, day, light), one stream per weather kind, sparkles stack; at most 150 particles per effect, 300 per stage.

| Id / writer word | What it shows | Settings | Lasting? | Pieces | Code |
| --- | --- | --- | --- | --- | --- |
| `sparkle` | A burst of paper stars on the stage or around a role (the only kind that takes a target) | intensity, colour (from the drawing's palette), point, length (default 2.4 s) | burst | built-in stars | `StageEffects`, `PaperParticles` |
| `night` | Night falls: the stage darkens (the grade) and the time becomes night; moon and stars show | intensity | until ended or replaced; its end brings the earlier time back | built-in moon, stars | `SceneLookLayer.setTime`, `StageLight`, `SkyCutouts` |
| `day` | Daylight: the time becomes day; a paper sun with crayon rays | intensity | until ended or replaced | built-in sun | `SceneLookLayer.setTime`, `SkyCutouts` |
| `light` | A lamp in the dark: the night's darkness with one warm pool of light (often meant as warm light by writers: 51 of 66 scenes had no night) | intensity, point (the pool) | until ended or replaced | – | `StageLight` (lamp pool) |
| `rain` | Rain falling over the stage | intensity, direction, variant `rain.*` | until ended | built-in drops | `PaperParticles`, `variant_recipes.dart` |
| `wind` | Leaves and paper scraps tumbling across | intensity, direction | until ended | built-in leaves, scraps | `PaperParticles` |
| `clouds` | Paper clouds drifting behind the figures | intensity, variant `clouds.*` | until ended | built-in clouds | `PaperParticles` (back layer) |
| `snow` | Snow falling | intensity, direction, variant `snow.*` | until ended | built-in flakes | `PaperParticles`, `variant_recipes.dart` |
| `thunder` | A thunderstorm's flash: at most two soft flashes and a short shake (format v5) | variant `lightning.*` | burst (1 s) | built-in bolt | `ThunderFlash` |
| `rainbow` | A paper rainbow across the sky (format v5) | variant `rainbow.*` | until ended | built-in bands | `PaperRainbow` |

### Figure effects (the `effect` step on a role)
`FigureEffectStep(role, kind, strength 0..1 default 0.6, direction left/right or null = where it looks, duration)`;
played by `FigureEffectLayer` (`effects/presentation/figure_effects.dart`) about the figure's feet. The writer sets only
the kind today. Kept poses last until `rest`, the role's next figure effect or the scene end. Pieces: none (the figure
itself).

| Id / writer word | What it does | Own length | Keeps pose? |
| --- | --- | --- | --- |
| `bow` | Bows forward from the feet, toward its side | 1.3 s | no |
| `stretch` | Stretches tall and back | 1.1 s | no |
| `squash` | Squashes down and back | 1.5 s | no |
| `tilt` | Leans to a side | 0.6 s | yes |
| `shake` | Shakes quickly side to side (fear, cold) | 0.8 s | no |
| `wobble` | Wobbles back and forth | 1.3 s | no |
| `hop` | One small hop | 0.75 s | no |
| `fall over` (`fallOver`) | Falls to a side and stays lying | 0.9 s | yes |
| `grow` | Grows bigger and stays so | 0.8 s | yes |
| `shrink` | Shrinks and stays so | 0.8 s | yes |
| `rest` | Back to standing from a kept pose | 0.4 s | – |

### Figure actions (timeline steps)
Played by `FigureComponent` through `StagePort.animate`; writer fields in LLM format 2: `who`, `x`, `y`, `side`,
`seconds`, `amount`.

| Writer action | Script step | What it does | Settings (writer) |
| --- | --- | --- | --- |
| `say` | `SayStep` | A role or the narrator speaks a line with a caption | text (asked ≤ 120 / 160 characters) |
| `enter` | `EnterStep` | Comes in from left, right, top or bottom to a point, at a size | side, x, y, amount = size (0.1–3 × base), seconds (1.5) |
| `exit` | `ExitStep` | Leaves toward a side | side, seconds (1.5) |
| `move` | `MoveStep` | Walks in a straight line to a point | x, y, seconds (1.5) |
| `wait` | `WaitStep` | A pause | seconds (1) |
| `bounce` | `BounceStep` | Jumps up and down | amount = times 1–5 (2); length 1 s |
| `wiggle` | `WiggleStep` | Wiggles | none (length 1 s) |
| `spin` | `SpinStep` | Spins full turns | amount = turns 1–3 (1) |
| `turn` | `FlipStep` | Turns to look the other way | none (0.3 s) |
| `grow` | `ScaleStep` | Changes to a size and keeps it | amount = factor 0.3–3 (1.5) |
| `transform` | `TransformStep` | The role is played by another figure from now on, with a look `sparkle`, `spin` or `none` (the writer gets `sparkle`) | text = the new figure's id; 1.2 s |
| `together` | `TogetherStep` | Its parts start at once (one level, one line, one part per role) | parts |
| `end` | `StageEffectEnd` / `LightingEnd` | A lasting effect or a light stops here | text names what stops |

### Lighting steps (format v5)
Played by `LightingSteps` (`stage/presentation/lighting_steps.dart`); targets (`LightTarget`): a role, a point, a light
source of the drawing by word and index ("lamp", "window 2"), a scenery figure, `sun`, `moon`. Each takes no time except
`look`; at most 24 a scene.

| Writer action | Script step | What it does | Settings | Pieces |
| --- | --- | --- | --- | --- |
| `look` | `LookStep` | Changes the scene's look from here (weather, time, night strength, season, mood, lights on/off, sky bodies) | the ids that change; pace quick 0.6 / normal 1.1 / slow 1.8 s | – |
| `glow` | `GlowStep` | A role glows magically, or a drawn light source is lit, dimmed or put out | target; colour (a glow colour, "" = its own); strength off/soft/normal/strong | – |
| `focus` | `FocusStep` | Draws the eye to a target for the next line | hint `glow`, `spotlight` (the stage darkens around it), `shimmer` (sparkles circle it), `pointer` (a paper arrow); strength | built-in sparkles, arrow |
| `light` | `LightStep` | A directed coloured light from a target onto a target, with a pool where it lands; follows it | from, to; colour (default warm); strength | – |
| `particles` | `ParticlesStep` | Built-in `magic` (from a target to a target), `impact` (at a target toward a direction), `smoke` (a puff), a toolkit preset or custom particles | from, to, direction, strength, or a `ParticleSpec` | built-in; custom `sprite`: figure |
| `wash` | `WashStep` | One colour wash over the stage, the sky, the ground or around a target | a preset or a `WashSpec`; amount = strength 0.1–0.6 | – |
| `end` | `LightingEnd` | Ends glow, focus, wash, particles or the directed light on a target, or all lighting | kind, target | – |

### Scene looks (each scene's `look`)
`SceneLook` (`scene_look.dart`), played by `SceneLookLayer` from the definitions in `assets/theater/looks/`
([ADR-0028](architecture/adr/0028-looks-are-data.md)). Writer form: words, e.g. "clear moonlitNight soft lightOn:mimi".
Unknown ids play the axis's neutral look. Every stage plays them, the story editor's stage view too (each scene's
start, still; plan [editor-scene-looks](plans/m4-single-editor-scene-looks.md)); without readable definitions every
axis plays its neutral look.

| Axis | Ids (writer words) | What each does |
| --- | --- | --- |
| Weather (`weathers.json`) | `neutral` | No look at all, not even the mood's colours |
| | `sunny` | Bright, warm, colourful, a golden shimmer; at night many stars |
| | `clear` | Fair weather: only the mood's colours |
| | `cloudy` | A bit grey, drifting clouds; most stars hidden at night |
| | `foggy` | Pale and soft with drifting fog; lamps and moon glow through it |
| | `rainy` | Rain for the whole scene under dark grey clouds |
| | `snowy` | Snow for the whole scene, cool and bright |
| | `stormy` | The darkest sky, heavy rain, fast dark clouds, lightning after 2 s and then every 11 s |
| Time of day (`times.json`) | `day` | Ordinary daylight (the default) |
| | `sunrise` | Peach and pink sky, low golden light from the left |
| | `sunset` | Orange and pink sky, warm low light from the right, the first lamps |
| | `night` | Dark; lamps, candles, fire, windows and the moon glow; strength soft 0.66 / normal 0.78 / strong 0.88 darkness |
| | `moonlitNight` | A big bright moon, soft stars, cool blue light; `lightOn:<role>` lets the moonlight fall on it |
| Other words | `soft` / `strong` | The night's darkness |
| | `lightOn:<role>` | Where the moonlight or the low sun falls |
| | `lightsOff` / `lightSources: off` | Nothing glows without a glow step |
| | `asDrawn` / `skyBodies: asDrawn` | A drawn sun stays at night (default `auto`: sky bodies follow the time) |
| | `mood:<id>`, `season:<id>` | Override the story's mood look or season for this scene |
| | a variant id | The scene's pick for that renderer (at most 12) |

### Story looks (the story's `moodLook` and `season`)
| Axis | Ids | What each does |
| --- | --- | --- |
| Mood look (`moods.json`, applied last, colours everything; also scales glows and particles, sets the transitions' pace and picks variants) | `none` | The drawing's own colours |
| | `cheerful` | Warm, bright, colourful; gentle sheet lightning |
| | `exciting` | Strong colours and contrast, dark edges, quick changes, dramatic storms |
| | `calm` | Soft, a little lilac, slow; soft stars, drizzle |
| | `spooky` | Cool green-grey and violet, dark edges, darker nights, forked lightning |
| | `sadHopeful` | Cool and muted with warm light in bright places; drizzle, a rainbow at the end |
| | `dreamy` | Pastel pink and lilac, wide glows, twinkling stars, a glowing rainbow |
| | `serious` | Muted, firm contrast; storms are real storms |
| | `boring` | Beige, flat, tiny lights, a drooping sun, lame lightning (sarcastically funny) |
| Season (`seasons.json`, a grade combined with any weather and time) | `none` | Neutral |
| | `winter` | Blue and white stronger, warm colours dimmer |
| | `spring` | Green and white stronger, a little yellow and gold |
| | `summer` | A golden glow, rich greens and browns |
| | `autumn` | Yellow, red, orange and brown stronger, a bit grey |

### Effect variants (`variants.json`)
Picked by the scene, else the mood look, the season, the weather, else the default (marked *); a writer may name one in
an effect's text or the scene look. Each is a parameter set of one renderer.

| Renderer | Variants | Pieces |
| --- | --- | --- |
| lightning (`thunder`, `stormy`) | `lightning.diagonal`* (a long jagged bolt), `.forked` (side forks, darkest; scary), `.sheet` (the sky flashes softly, no bolt), `.lame` (a weak little zigzag) | built-in |
| clouds | `clouds.fluffy`* (white, slow), `.rain` (dark grey, brisk), `.storm` (darkest, racing; scary), `.plainGrey` (flat, hardly moving), `.snow` (pale blue-white) | built-in |
| rain | `rain.drizzle` (light, thin), `.rain`* (ordinary), `.downpour` (heavy, fast, slanting) | built-in |
| snow | `snow.light` (a few flakes), `.heavy`* (thick), `.flurry` (blown sideways) | built-in |
| stars | `stars.twinkling`*, `.soft`, `.many`, `.dull` | built-in |
| sun | `sun.bright`* (long rays), `.gentle` (short rays), `.lame` (five drooping rays) | built-in |
| moon | `moon.crescent`*, `.full` (strong glow), `.lame` | built-in |
| rainbow | `rainbow.bright`*, `.glowing` (a glowing double rainbow), `.pale` | built-in |
| glow (glow colours) | `glow.warm`*, `.golden`, `.white`, `.silver`, `.blue`, `.green`, `.pink`, `.purple`, `.red`, `.changing` (walks through the rainbow's colours, one at a time) | – |

### Toolkit presets (`toolkit.json`) and custom toolkit values
At most two toolkit uses a scene. Custom values: a wash takes 2–5 colours, region `stage|sky|ground|target`, motion
`still|drift|pulse|cycle`, blend `tint|glow|shade` (strength at most 0.6 / 0.5 / 0.45), speed 0–12 a minute, angle;
particles take a shape `star|dot|scrap|heart|leaf|drop|flake|spark|sprite`, 0–5 colours, source `target|edgeTop|
edgeLeft|edgeRight|edgeBottom`, speed 10–900, direction, rate 1–60, reach 40–2400, lifetime 0.4–10 s, spread 0–360°,
gravity −600–1200, size 10–140, spin 0–8, burst or a stream of 0.5–60 s (`lighting.dart`, `effects/domain/toolkit.dart`).
Writers rarely use them: 0 washes in the 72 writer-looks jobs and the 30 test stories.

| Id | What it shows | Pieces |
| --- | --- | --- |
| `wash.sunsetSky` | Orange, pink and violet over the sky, drifting slowly | – |
| `wash.magicAura` | A pulsing pink-blue light around one character or place | – |
| `wash.underwater` | Blue-green light drifting over the whole stage | – |
| `wash.dreamCycle` | Pastel colours slowly cycling over the stage | – |
| `wash.spookyGround` | A green-violet shade creeping over the ground | – |
| `particles.hearts` | A burst of pink and red hearts rising from a character | built-in |
| `particles.fallingLeaves` | Autumn leaves drifting down from the top | built-in |
| `particles.sparksTo` | Golden sparks flying from one character to another | built-in |
| `particles.spriteConfetti` | Little copies of a figure bursting out like confetti | figure |
| `particles.flakesFromLeft` | Snowflakes blown in from the left edge | built-in |

### Scene changes (between scenes, the opening and the closing)
`SceneTransition` (`backdrop.dart`): `Cut`, `Pan` or a `Change`; played by `SceneChange` over `StageTransition`
(`shaders/stage_transition.frag`). Writer form: words, the kind first ("iris slow night dreamy"). The opening is a soft
paper dissolve from dark, the closing a slow fade to dark. Under reduced motion every change is a quick fade.

| Kind (writer word) | What it does | Settings |
| --- | --- | --- |
| `cut` | Switches at once | – |
| `pan` | The camera moves to a stage set's next screen; shared roles glide | toward left/right/up/down; 2 s |
| `fade` | An even fade through a colour | pace quick 0.6 / normal 1.1 / slow 1.8 s; colour `black`, `night` (the drawing's darkest, darkened), `paper` (warm paper); edge `crisp`/`soft`/`dreamy` |
| `crossFade` | The new scene shows through the old one (between scenes only) | pace, edge |
| `paperDissolve` | The cover breaks up in paper grain | pace, colour, edge |
| `iris` | A soft circle opens from a point | pace, colour, edge, point |
| `paperWipe` | A torn edge wipes across | pace, colour, edge, side |
| `journey: true` | A travel: the background scrolls by while the travellers walk in place | screens (1–8), toward, ≤ 30 s, its own steps |

### Drawn lights, sky bodies and the stage's own light
Rules in `effects/domain/light_sources.dart` and `light_rules.dart`, played by `StageLights`
(`stage/presentation/stage_lights.dart`); see [theater, Lights](modules/theater.md#lights).

| Capability | What it does | Settings |
| --- | --- | --- |
| Default glows | Every light source of a drawing glows by its kind (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other light), the time, the weather and the mood look; `optional` ones only after a glow step | the scene look's `lightsOff`; glow steps |
| Sky bodies by time | Drawn suns fade at night, moons and stars by day; sunrise and sunset show both | `asDrawn` |
| Corner sky | A small sun by day, a moon and a few stars by night when the scene has no drawn ones; none in snow, rain or storm | – (built-in sun, moon, stars) |
| The time's light | Sunrise and sunset shine a low sun onto `lightOn` (or the farthest figure); a moonlit night shines from the moon onto `lightOn` | `lightOn:<role>` |
| Pools | Up to three lit pools keep the night readable (focus, directed light, glow on a role, the time's light, the corner moon, the strongest sources) | – |
| The speaker's light | The stage darkens a little outside a soft ellipse around the speaker, evenly for the narrator | the speaker cue setting |

### Tags that matter for staging (`resources/domain/tag_set.dart`)
| Category | Words | What it does on stage |
| --- | --- | --- |
| `light:` (fixed) | `sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `rainbow`, `magic`, `other_light` | The figure (or a plate light found by the scan) is a light source: it glows by its kind, is a target by word ("lamp 2") |
| `glow:` (fixed) | `optional`, `warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing` | `optional`: glows only when the story says so; a colour hint: the glow's colour |
| Default role (`DefaultRole`) | fixed, movable, actor | How a figure starts in a stage set: scenery, prop, or a role the writer may cast |
| Makes sounds | yes / no | The figure may speak (and glows while it talks) |
| `kind:`, `pose:`, `mood:`, `character:`, `form:` | open or fixed lists | Read by the writer to pick and describe figures; no effect of their own |

### Prop-like capabilities (what stands in for props today)
| Capability | What it does | Pieces | Code |
| --- | --- | --- | --- |
| Optional library figures | The writer may cast figures and stage sets the family didn't pick (marked optional) | figure | `stories/writing` (`libraryCandidates`) |
| Placement figure | A role is played by another figure in one scene | figure | `Placement.figure` |
| Transform | A role turns into another drawn figure (a closed box into an open one, if both are drawn) | figure | `TransformStep` |
| Canvas scenery | Figures placed on a paper canvas as static scenery (never animated) | figure | `CanvasBackdrop`, `BackdropItem` |
| Stage set placements | Fixed, movable and actor figures standing on a stage set's screen | figure | `stories/stage_sets` |
| Sprite particles | A figure's cut-out as particles (`particles.spriteConfetti`, custom `sprite`) | figure | `variant_recipes.dart` |

### Stage settings (the family's, behind the parent gate)
| Setting | Values | What it changes |
| --- | --- | --- |
| Speaker cue (`SpeakerCueStyle`) | none, glow, wiggle, spotlight, breathe, hop | How the speaking figure is marked |
| Caption (`CaptionStyle`) | band, bubble | Where the line shows |
| Effects look (`EffectsLook`) | automatic, paper, crayon | How effects are drawn (the story's style, or always one) |
| Weather looks (`WeatherLooks`) | as the story says, off | Off: no tints for weather, seasons and moods; rain, snow, thunder and night stay |
| Reduced motion (the system's) | on / off | Still versions of particles, figure effects and changes |

## Wanted
Status: **A** = planned in [effects round 2](plans/m4-single-effects-round-2.md) (revision 2); **Shadows** = the
follow-up single plan "Shadows" right after plan A (`TASKS.md`); **B** = plan B "Effect pieces and props" (`TASKS.md`,
with the System tab and the extensibility spike, before the beta; it ends with an assess-and-adjust round for pieces
and props); **Idea** = recorded, not planned. The separate spike "How models use effects, props and lights" was merged
into plan A's assess-and-adjust rounds and plan B's last task (owner, 2026-12-23). Suggested ids follow plan A's
hierarchical form `category[:word…]`, general to specific (`weather:storm:rain`): a reader plays the most specific
id it knows, trims unknown words from the right, and keeps and reports what it couldn't read.

### Words and parameters
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Effect settings reach the stage | Strength, place, side, length and colour of every effect come from the writer (today all play at 0.6) | 795 stories have effect steps; soft/gentle in 243 free texts, warm/golden 140, little/tiny 104, bright/strong 74 | A | the step's `strength`, `x`/`y`, `side`, `seconds`, `to`; words after the id: soft/strong, around/above/sky/ground/from, slowly/quick, colour words, `name:value` |
| Open effect vocabulary | Every effect an id with German and English aliases; unknown ids play the nearest known one of their category and are reported | owner (2026-12-23); about 120 stories need an alias | A | categories `weather`, `light`, `transition`, `magic`, `figure`, `shadow`; state categories `time`, `dark` |
| Hierarchical ids | Ids from general to specific, chained as far as needed (`weather:storm`, `weather:storm:rain`, `weather:storm:rain:lightning`); the most specific known id plays, the rest is read as details or settings or kept and reported | owner, answers 1 and 5 on plan A rev 1 ("weather:storm:rain … chain more words") | A | `category[:word…]`, 1–5 segments; details per definition (`weather:rain:downpour`, `light:lamp:cold`) |
| Steady states apart from changes | "Evening" keeps a steady half-light for the whole scene, "day" daylight; only change words ("night falls", "the lights go out") start a change of light | owner, answer 4 on plan A rev 1 | A | states `time:day`, `time:evening` (the `sunset` look), `time:night`, `time:morning`, `time:moonlit-night`, `dark:night`, `dark:room` (a scene look or a look step); changes `transition:*` |
| Strength picks a variant | Soft rain drizzles, strong rain pours, soft snow is light, strong clouds are storm clouds | part of the 795 | A | definitions' strength → variant |
| `wiggle` as an effect word | An `effect` "wiggle" on a role plays the wiggle without a wish | 17 stories (21 times) | A | alias of the `wiggle` action |
| Time words | evening, Abend → the steady `sunset` look; morning, dawn, Morgen → `sunrise`; moonlight, Mondlicht → `moonlitNight` (states, not changes) | 84 stories use those times; evening in 30 free texts, morning 6, moonlight 14 | A | `tags` and `aliases` on the times in `times.json` |
| Colour words yellow, orange, cold, neutral | For glows, light tints and particles | yellow 9, orange 2 free texts; cold and neutral lamps (owner, answer 2 on plan A rev 1) | A | `glow.yellow`, `glow.orange`, `glow.cold`, tag words; `tint:neutral` |
| A colourful palette | Many colours at once (unlike `changing`, one at a time) | colourful/bunt in 31 free texts | A | `colourful` colour word, `glow.colourful` |

### Lights
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Light with a tint | A light from a source that keeps the stage bright; its tint is a characteristic (warm, cold, neutral, a colour), not its meaning: `light` is not warm light | 147 stories want warm light (90 wish for it; `light` written in 66 scenes, 51 without a night); owner, answer 2 on plan A rev 1 | A | `light`, `light:warm` (= `light` with the tint warm); `source`, `shape` wash/pool/glow/beam, `tint`, `flicker`, `edge`, strength |
| Light presets | Candle, fire, lamp, sun, moon, star, magic and window light with a fitting shape and flicker | lamps glow 39 stories, moonlight 25, "the drawn sun shines brighter" 21; candle 5 free texts | A | `light:candle`, `light:fire`, `light:lamp`, `light:sun`, `light:moon`, `light:star`, `light:magic`, `light:window` |
| Tint from context | Without a tint the light's tint follows its source (moon and star cold, candle and fire warm, a lamp by context), the mood look, the weather and the time; warm last | owner, answer 2 on plan A rev 1 ("ideally the ai specifies warm or cold … if unspecified … mood and weather and time of day") | A | tint rules as data in `effects.json` |
| Cold, red, harsh and failing light | Not only cuddly stories: a cold blue-white light, a red warning light, a harsh hard-edged light, a lamp that stutters | 1 story (cold); owner, plan A rev 1 ("We can also have red light. gloomy mood") | A | `tint:cold`, `tint:red`, `edge:hard`, `flicker:stutter` (also as tail words: `light:lamp:red`) |
| Light source tags | The figure tag category `light:` becomes `lightsource:` so the writer and light effects can name a source | owner (2026-12-23) | A | `lightsource:<sun, moon, star, lamp, candle, fire, window, rainbow, magic, other_light>`; written after a light id to pick its source |
| Virtual light sources | `scene`: indirect light on everything (the default); `sky`: light from above | owner, answer 3 on plan A rev 1 ("background or scene either is ok, we just need one") | A | `source:scene` (or `lightsource:scene`), `source:sky`; no `background` |
| Flicker | A candle's or fire's light flickers; a beam may flicker; a failing lamp stutters | flicker/blink 3 stories | A | `flicker:soft|normal|strong|stutter` on light effects and beams |
| Glow motion on glow steps | A glow that pulses, blinks, fades in or out | 3 + 2 stories | Idea | glow step words `pulse`, `blink`, `fadeIn`, `fadeOut` |

### Changes of light within a scene
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Night falls | Day to night: the stage darkens over a few seconds | night falls / night 176 stories; "the room grows dim" 20 | A | `transition:day-to-night`; seconds (2), strength = darkness |
| Day comes | Night to day: the stage brightens | sunshine/day as an effect (part of 209); "the light gets brighter" 8 | A | `transition:night-to-day`; seconds (2) |
| Sunset | Day → red-orange sunset colours → night ("the sun sets"; a steady evening is the state `time:evening`) | evening light / sunset 75 stories | A | `transition:sunset`; seconds (6); `transition:sunset:evening` stops at the sunset colours |
| Sunrise | Night → peach and gold sunrise colours → day | morning / sunrise 11 stories | A | `transition:sunrise`; seconds (6), `ends:morning` |
| Lights out / lights on | An indoor change: the room goes dark (to `darkRoom`) or is lit again | "the room grows dim" 20 stories (part); owner, answer 2 on plan A rev 1 | A | `transition:lights-out`, `transition:lights-on`; seconds (0.6) |
| Cover colour day | A scene change through a bright colour (Haiku writes it; today it plays the night colour) | 20 stories | A | `ChangeColour.day` |
| Cover colour sunset | A scene change through warm orange-red | 3 stories | A | `ChangeColour.sunset` |

### Weather
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Storm (gale) | A gale: strong wind with dark fast clouds and things blowing by (a bare "storm", Sturm, Orkan, gale); a strong wind without clouds is `weather:wind` strong | owner; storm/gale words in at most 5 free texts | A | `weather:storm` |
| Thunderstorm | Storm clouds, downpour, wind and lightning now and then (Gewitter, thunderstorm, lightning storm) | thunder / storm 15 stories | A | `weather:storm:thunder` (`weather:storm:lightning` is its alias) |
| Rainstorm | Rain slanting in a strong wind, no lightning (rainstorm, driving rain, Regensturm); a cloudburst / Wolkenbruch / Platzregen is heavy rain without a storm: `weather:rain:downpour` | owner; no free text | A | `weather:storm:rain` |
| Snowstorm | Thick snow blown sideways, wind, snow clouds (Schneesturm, blizzard) | owner; no free text | A | `weather:storm:snow` |
| Hailstorm / hail | Small white hailstones bouncing, with dark clouds and wind (hailstorm) or without (Hagel) | owner; no free text | A | `weather:storm:hail`, `weather:hail` (a new `rain.hail` variant) |
| Weather variants as details | Drizzle, downpour, a snow flurry, storm clouds named in the id | part of the 795 | A | `weather:rain:drizzle`, `weather:rain:downpour`, `weather:snow:flurry`, `weather:clouds:storm` |
| Falling leaves | Leaves drifting down from the top or around someone | 29 stories (76 % on one drawing) | A | `weather:leaves`; place, strength, colours, side |
| Fog as an effect | Fog rolls in within a scene | fog / mist 7 stories | A | `weather:fog` |
| Snow covers the ground | A white band along the ground that grows while it snows | 7 stories (one prompt) | Idea | `weather:snow-cover` |

### Magic and particles
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Sparkle as an id | Today's sparkle in the new vocabulary | 409 stories | A | `magic:sparkle`; place around/above, colours |
| Hearts | Hearts floating up above someone | hearts above a head (part of 17) | A | `magic:hearts` (over `particles.hearts`) |
| Fireflies | Tiny glowing dots floating | 4 stories | A | `magic:fireflies` (a new toolkit preset) |
| Confetti | Paper scraps and stars as a burst | 3 stories | A | `magic:confetti` (a new toolkit preset) |
| Rising stars | Stars rising out of a thing | part of 15 ("particles out of a thing") | A | `magic:rising-stars` (a new toolkit preset) |
| Light trails and glowing paths | Particles that follow a moving figure; a glowing path from one place to another | 5 stories | Idea | `magic:trail`, `magic:path` |

### Darkness and shadows
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Darkness with a source | Darkness comes from the night or from an unlit room: inside without lamps it is dark (no sun, moon or stars), and a lamp lights a pool in it | owner, answer 2 on plan A rev 1 ("darkness with source: night or with source: unlit room") | A | the time `darkRoom` (`dark:room`; aliases dark room, cellar, cave, dunkles Zimmer, Keller, Höhle), `dark:night` (= `night`); strength soft/normal/strong |
| Shadow area | A darkened shaped area at will: around someone, at a point, over the ground, the sky or the stage | owner, plan A rev 1 ("shadow without a souce as effect at will … a darkened shaped area") | A | `shadow:area` (over the shade wash); target, x/y, `region:ground|sky|stage`, strength |
| Cast shadows | Figures cast shadows away from a light source: a drawn one, a light effect's source, a beam, the low sun or the moonlight; soft contact shadows under indirect light | owner, plan A rev 1 ("figures create a shadow against a light source"); 9 stories ask for a shadow (over 6 inputs) | Shadows | `shadow:cast`; `source`, strength, length, `edge`; `shadow:none` |
| Looming and passing shadows | A role's or figure's big silhouette grows on the backdrop; a shape (a blob, a cloud, wings, a figure) sweeps across the stage; spooky or funny | 9 stories (a shadow crossing a wall or the ground); owner, plan A rev 1 | Shadows | `shadow:looming` (who, side, size), `shadow:passing` (`shape:blob|cloud|wings|figure`, side, seconds) |

### Figures
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Float / hover | A slow bob in place until rest; with a side it drifts away and leaves | 17 stories | A | `figure:float`, `figure:float:away`; strength = height, seconds, side |
| Peek | A role leans in partly from a side and goes back (stays off stage) | peek or hide 8 stories | A | `enter` with `peek` |
| Move along an arc | Flies or jumps along a curve and lands | 4 stories | A | `move` with `arc` (soft/strong) |
| Roll | Rolls across (spins while moving) | 1 story | A | `move` with `roll` |
| Appear / vanish in place | A thing or figure pops up or disappears where it stands | 6 stories | B | prop steps `appear`, `vanish`; look pop/fade/sparkle/grow |
| Fade / turn pale | A figure fades or turns pale | 2 stories | B | with `vanish` (look fade) |
| Expressions | Eyes open, a grin, looking happy | 7 stories | Idea (M6 figure parts) | – |
| The stage shakes | The whole stage shakes | 1 story | Idea | `magic:stage-shake` (thunder has a short shake) |
| A crowd | Many copies of one figure fill the room | 1 story | Idea | – |

### Pieces and props (plan B)
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Effect pieces from figures | Any figure tagged as an effect piece replaces a built-in sprite (stars, drops, flakes, leaves, clouds, sun, moon, lightning, rainbow, hearts); built-ins show as figures in a System or Effects tab | 747 stories use an effect that draws pieces; owner, point 1 | B | `effect:star`, `effect:drop`, `effect:flake`, `effect:leaf`, `effect:scrap`, `effect:cloud`, `effect:sun`, `effect:moon`, `effect:lightning`, `effect:rainbow`, `effect:heart`; a `piece:<figure or tag>` setting |
| Props | Things the drawing lacks, shown on stage (a gift, a map, a cushion, a chest; garlands, balloons; a picnic blanket, a cake, a table) | 48 stories (objects 20, party 10, food 10) | B | `prop:<kind>` tags; a `show` step at x, y with a size |
| Prop sets | Sets of props for one occasion, picked together | owner, answer 5 | B | `prop-set:picnic`, `prop-set:birthday`, `prop-set:camping`, `prop-set:pirate-ship` |
| A box that opens | A box opens and shows something | 14 stories | B | `open` step, or `transform` into a figure tagged `state:open` |
| Scan sets the tags | The AI scan marks figures as effect pieces, props and prop sets; they show under Props / Effects in the library | owner, answer 5 | B | the scan's tag lists `effect`, `prop`, `prop-set` |
| Sounds | A creak, rustling, an animal's call as steps | 2 stories (no menu offered sounds) | Idea (TASKS: sound effects as timeline steps, the M5 audio spike) | `sound:<tag>` with an actor |
| How models use it | Do writers use marked light sources, pieces and props, or only what is in the scene? | owner, answer 5; merged into the assess-and-adjust rounds (owner, 2026-12-23) | A (light sources: round 1 compares requests with and without marked sources), B (pieces and props: plan B's last task) | – |
