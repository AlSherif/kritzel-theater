---
type: Catalog
title: "Effects catalog: what the stage can show, and what is wanted"
description: "Every staging capability the writer and the stage share today (stage and figure effects, figure actions, lighting steps, scene and story looks, effect variants, toolkit presets, scene changes, drawn lights and sky bodies, staging tags, prop-like capabilities, stage settings), each with its ids and writer words, settings with ranges and defaults, whether it draws cut-out pieces, and where it lives in code; beside it every requested or desired effect, prop and feature from the effect wishes evaluation (1,041 kept writer answers, 2026-12-23) and the owner's answers, with evidence, status and a suggested id and settings."
tags: [catalog, effects, looks, lights, props, theater, stories, writer, roadmap]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-24T18:00:00Z }
---

# Effects catalog: what the stage can show, and what is wanted
Asked for by the owner on 2026-12-23: "make a list of existing effects and props etc. and beside it or in the same
list, a list of requested desired props and effects - all with accurate descriptions - to track what we have and where
we potentially want to be."

**How it stays current.** The code is authoritative; this page follows it. Every plan that adds, changes or removes an
effect, a look, a light, a scene change, a staging tag or a prop capability updates this page in the same pull request:
it moves a row from [Wanted](#wanted) to [What exists](#what-exists) with its code path, or changes the row. A new wish
(from an evaluation, a live check's AI wishes or the owner) gets a row under Wanted with its evidence. State at plan
[effects-round-2](plans/m4-single-effects-round-2.md) (2026-12-24; story format v6, writer LLM format 3); the lights at
plan [light-sources-and-shapes](plans/m5-lights-stage-4-light-sources-and-shapes.md) (2026-12-27), the weather at plan
[weather-renderers](plans/m5-lights-stage-5-weather-renderers.md) (2026-12-27: rain, snow, hail, sparks, sparkles,
lightning, fog and the rainbow drawn as light; no clouds drawn), the drawn clouds at plan
[drawn-clouds](plans/m5-lights-stage-6-drawn-clouds.md) (2026-12-28: a family's drawn clouds darken and drift with
the weather), the writer's menu at plan
[writer-lights](plans/m5-lights-stage-8-writer-lights.md) (2026-12-28: every time, light source, light shape and light
setting on this page is offered to the writer and the editor; nothing is "stage only" any more).

**Columns.** *Ids and writer words*: the stored id, and the word the writer's AI writes (LLM format 3: the effect ids
and plain words after them; the format 2 words stay aliases).
*Settings*: what can be set, with ranges and defaults. *Pieces*: whether it draws cut-out pieces — "built-in" (shapes
painted in code: lit paper of `LitPaperAtlas`, light sprites of `WeatherAtlas`, see
[theater](modules/theater.md#effects)), "figure" (a family figure's cut-out), or
"–". *Code*: the script type (`lib/features/stories/script/domain/`) and where the theater plays it
(`lib/features/theater/`). Strength words everywhere: soft 0.3, normal 0.6, strong 0.9.

**Evidence** under Wanted: stories out of 1,041 kept writer answers (one eval job each; the effect wishes evaluation,
2026-12-23, 0 USD, run locally because its sources include stories on the owner's child's drawings; only counts and
effect words are recorded here). Free-text word counts are out of 522 free texts (stage wishes and open effect texts).
Closed menus hid wishes, so counts of missing things are lower bounds.

## Summary
- **Exists:** 13 groups: 51 stage effect ids, 14 figure effect ids, 13 figure actions, 7 lighting steps, 8
  weathers, 14 times of day (with `darkRoom` and `pitchBlack`) and their scene-look words and states, 9 mood looks, 5 seasons, 38 effect variants (9 rows, one per
  renderer), 13 toolkit presets, 7 scene-change kinds and the travel, 6 stage-wide light and sky rules, 5 staging tag
  groups, 6 prop-like capabilities, 4 stage settings.
- **Built by [effects round 2](plans/m4-single-effects-round-2.md) (2026-12-24):** 42 rows moved from Wanted to
  [What exists](#built-by-effects-round-2-format-v6-writer-llm-format-3); the effect tables above are generated from
  `effects.json` (51 stage effect ids in 5 categories plus the `time`/`dark` states, 14 figure effect ids).
- **Built by plan [effect-looks](plans/m5-effect-pieces-props-1-effect-looks.md) (2027-01-01):** 17 ids in six
  new categories, not offered to the writer yet; lit paper, fireflies, stars and magic as light replaced the paper and crayon cut-outs.
- **Built by plan [effect-forms](plans/m5-single-effect-forms.md) (2027-01-02):** every of twelve materials in five
  forms, 60 pairs (17 under an id of before, 43 new), from two lists; water, snow and bubbles are new, dust and sparks
  have a new look ([table](#materials-and-forms-plan-effect-forms)). Not offered to the writer yet.
- **Wanted:** 15 rows: 8 in plan B (pieces and props; one of them how models use pieces and props), 7 ideas (some
  rows group several ids).
- **Biggest gaps by demand:** pieces from the family's figures (747 stories, plan B), props (48, plan B); effect
  settings, warm and tinted light, the time words, hierarchical ids and darkness with a source were built by effects
  round 2, cast, looming and passing shadows by plan "Shadows" (2026-12-24).

## What exists
### Stage effects (the `effect` step on the stage; format v6)
`StageEffectStep(effect: EffectId, target, strength 0..1 default 0.6, colour, at, direction, duration, variant, source,
settings)`, ended by `StageEffectEnd(effect | category)` (neither: every lasting one;
[ADR-0030](architecture/adr/0030-effects-are-open-hierarchical-ids.md)). The ids are open and hierarchical; the stage
resolves each with `resolveEffect` (`stories/script/domain/effect_resolution.dart`) over the definitions in
`assets/theater/looks/effects.json` (categories `weather`, `light`, `transition`, `magic`, `figure`, `shadow`, `time`, `dark` and, not offered to the writer yet, `fire`, `dust`, `smoke`, `sparks`, `impact`, `trail`, `lasting`, `once`, `burst`; `time` and `dark` are the steady
states built from `times.json`, see [Scene looks](#scene-looks-each-scenes-look)) and plays the definition's renderer
parts: `StageEffectPlayer` (`theater/stage/presentation/stage_effect_player.dart`, planned by `effect_plays.dart`) on
`StageEffects`, `SceneLookLayer` and `LightingSteps`. The writer's strength (field or words soft 0.3 / strong 0.9),
place, side, length (`seconds`, slowly ×2, quick ×0.5), tint and setting words reach the step; a detail's strength
(`drizzle` 0.3, `downpour` 0.9, snow `light` 0.3, `heavy` 0.9) is the step's when the step names none (a strength
word or the step's own strength wins); strength picks a weather variant when none is named. A child inherits its parent's settings, details and parts; an unknown deeper id plays
its nearest known ancestor and is kept; an unknown category is kept and not played. Light never darkens (glow blend); a
tint the writer doesn't give comes from the tint rules (`effects/domain/light_tint.dart`: the source's glow colour, the
preset, the mood, the weather and the time for `scene`/`sky`, warm last). Replacing: one stream per weather kind, one
light effect, one change of light, up to three shadow areas (by place); at most 150 particles per effect, 300 per
stage. Rows generated from the shipped `effects.json` (aliases: the first few English and German ones).

| Id | What it shows (writer hint) | Aliases (first few) | Settings and details (default) | Lasting? | Renderer parts |
| --- | --- | --- | --- | --- | --- |
| `weather` | Weather on the stage; name a kind (weather:rain). | – | – | until ended or replaced | clouds |
| `weather:clouds` | Clouds drift over the sky; dark ones for a gloomy or stormy sky. | clouds, cloudy, overcast, clouds gather, wolken, bewölkt, wolkig | details: dark, grey, gray, fluffy, dunkel, grau | until ended or replaced | clouds |
| `weather:rain` | Rain falls; drizzle soft, downpour strong. | rain, rain starts, raining, rainy, regen, es regnet, regnet | details: drizzle, downpour, niesel, nieselregen, platzregen | until ended or replaced | rain |
| `weather:rain:drizzle` | A fine soft drizzle. | drizzle, sprinkle, light rain, weather:drizzle, niesel, nieselregen, sprühregen | details: drizzle, downpour, niesel, nieselregen, platzregen | until ended or replaced | rain (variant rain.drizzle, strength 0.3) |
| `weather:rain:downpour` | Heavy pouring rain (a cloudburst), no storm. | downpour, pouring rain, heavy rain, cloudburst, platzregen, wolkenbruch, starker regen | details: drizzle, downpour, niesel, nieselregen, platzregen | until ended or replaced | rain (variant rain.downpour, strength 0.9) |
| `weather:snow` | Snow falls softly. | snow, snowing, snow falls, snowy, schnee, es schneit, schneit | details: flurry, heavy, light, gestöber | until ended or replaced | snow |
| `weather:snow:flurry` | A swirling snow flurry. | flurry, snow flurry, weather:flurry, schneegestöber, gestöber | details: flurry, heavy, light, gestöber | until ended or replaced | snow (variant snow.flurry) |
| `weather:wind` | Wind blows across the stage (side: where it blows). | wind, windy, breeze, wind blows, wind, windig, brise | – | until ended or replaced | wind |
| `weather:fog` | Fog or mist hides the stage softly. | fog, foggy, mist, misty, nebel, neblig, dunst | – | until ended or replaced | fog |
| `weather:leaves` | Leaves fall and drift. | leaves, falling leaves, autumn leaves, blätter, fallende blätter, laub | – | until ended or replaced | leaves |
| `weather:hail` | Small hail pellets bounce on the ground. | hail, hailing, hailstones, hagel, es hagelt, hagelkörner | – | until ended or replaced | hail (variant rain.hail) |
| `weather:thunder` | A thunderclap: one or two flashes and a short shake (a burst). | thunder, thunderclap, flash of lightning, lightning flash, donner, donnerschlag, blitz | details: forked, sheet | burst (1 s) | thunder |
| `weather:rainbow` | A rainbow of light opposite the sun; best with sun and rain or just after rain. | rainbow, regenbogen | – | until ended or replaced | rainbow |
| `weather:storm` | A storm: strong wind with dark fast clouds (a gale); name its kind for rain, snow, hail or thunder. | storm, gale, stormy, windstorm, sturm, orkan, stürmisch | details: lightning | until ended or replaced | wind (strength 0.9); clouds (variant clouds.storm) |
| `weather:storm:rain` | A storm with driving rain. | rainstorm, rain storm, driving rain, weather:rainstorm, regensturm, sturmregen, unwetter | details: lightning | until ended or replaced | wind (strength 0.9); clouds (variant clouds.storm); rain (variant rain.downpour) |
| `weather:storm:snow` | A snowstorm, a blizzard. | snowstorm, snow storm, blizzard, weather:snowstorm, schneesturm, blizzard | details: lightning | until ended or replaced | wind (strength 0.9); clouds (variant clouds.storm); snow (variant snow.heavy) |
| `weather:storm:hail` | A storm with hail. | hailstorm, hail storm, weather:hailstorm, hagelsturm, hagelunwetter | details: lightning | until ended or replaced | wind (strength 0.9); clouds (variant clouds.storm); hail (variant rain.hail) |
| `weather:storm:thunder` | A thunderstorm: rain, wind, dark clouds and lightning. | thunderstorm, thunder storm, lightning storm, lightning, gewitter, gewittersturm, blitze | details: lightning | until ended or replaced | wind (strength 0.9); clouds (variant clouds.storm); rain (variant rain.downpour); thunder |
| `light` | A light that adds light (never darkens), neutral white (4500 K, `#FFF1E4`) unless a tint, a Kelvin or a source colours it; its shape says what it does to the rig (plan [light-sources-and-shapes](plans/m5-lights-stage-4-light-sources-and-shapes.md)): `wash` lifts the ambient, `glow` a practical at its source with a halo, `pool` an ellipse on the floor, `beam` a spot on its target (the beam drawn only with `beam: visible`), `side` replaces the key, `patch` a window's light on the floor | light, a light, glow of light, light:warm-light, licht, ein licht, schein | source; shape: wash, pool, glow, beam (stage only: side, patch); tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful; flicker: none, soft, normal, strong, stutter; edge: soft, hard; stage only (`offered: false` until plan writer-lights): kelvin 1000–20000, from (left, right, above, a role, lightsource:<word>), radius 0.1–1.0, beam hidden (default) / visible; details: warm, cold | until ended or replaced | light |
| `light:warm` | A warm light (light with the tint warm). | warm light, warmlight, cosy light, cozy light, warmes licht, gemütliches licht | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful (warm); details: warm, cold | until ended or replaced | light |
| `light:candle` | The light of a candle: 1900 K (`#FFBB73`), radius 0.34 of the stage height, a soft 12 % flicker | candle, candlelight, candle light, candles, kerze, kerzen, kerzenlicht | as `light` | until ended or replaced | light |
| `light:fire` | The light of a fire: 2000 K (`#FFB262`), radius 0.55, a 25 % flicker | fire, firelight, campfire, fireplace, burning torch, feuer, feuerschein, lagerfeuer, fackel, kamin | as `light` | until ended or replaced | light |
| `light:lamp` | The light of a lamp or lantern: 2800 K (`#FFD0A7`), radius 0.6 (a drawn lamp up to 0.85 by its size), steady | lamp, lamplight, lantern, street lamp, lampe, lampenlicht, laterne, straßenlaterne | as `light` | until ended or replaced | light |
| `light:sun` | Sunlight: the key itself (golden, at sunrise and sunset orange); raises or tints it and with `from` moves its arc; mounts no sun, rays or second glow (one sun) | sunlight, sunshine, sunbeam, sun shines, sonnenlicht, sonnenschein, sonnenstrahl | as `light` | until ended or replaced | light |
| `light:moon` | Moonlight: the key itself in the moon's 4100 K (`#C9D9FF`); no second moon | moonlight, moonbeam, moon shines, mondlicht, mondschein, mondstrahl | as `light` | until ended or replaced | light |
| `light:star` | Asked-for stars at night: 12, 24 or 48 point lights (by strength) in the picture's top 40 % outside the figures, breathing; no practical | starlight, starshine, sternenlicht, sternenschein | as `light` | until ended or replaced | light |
| `light:magic` | A magical light in a colour or changing colours: radius 0.2–0.45, pulsing | magic light, magical light, enchanted light, zauberlicht, magisches licht | as `light` | until ended or replaced | light |
| `light:window` | Light through a window: a `patch` (0.22 × 0.09, inner 0.8) by the key's colour; indoors each drawn window lays one, and every window that lets light in shows a soft shaft down to its patch by itself (the two biggest; owner, 2026-12-31); `beam: visible` (`sunbeam`, `moonbeam`) draws the strong shaft in its place; a window's shaft is as wide as the window, with no dot at the window | window light, light from the window, fensterlicht, licht aus dem fenster | as `light` | until ended or replaced | light |
| `light:torch` | A hand torch (a flashlight; offered to the writer since plan writer-lights, whose live check kept the word "torch" for it): 6000 K (`#FFF9F2`), a hard-edged spot 0.17 × 0.26 on its target | torch, flashlight, torchlight, hand torch, torch light, taschenlampe, taschenlampenlicht, lichtkegel der taschenlampe | as `light` | until ended or replaced | light |
| `light:cool` | A cool LED or screen light (a drawn `other_light`; offered to the writer since plan writer-lights, not yet written by one): 5000 K (`#FFECDD`), radius 0.6 | cool light, led light, screen light, neon light, fluorescent light, kühles licht, led-licht, bildschirmlicht, neonlicht | as `light` | until ended or replaced | light |
| `light:lightning` | The light of a lightning flash (offered to the writer since plan writer-lights, not yet written by one): the whole stage +0.85 in `#DCE6FF`, two flashes | lightning light, lightning flash light, light of the lightning, blitzlicht, blitzschein | as `light` | a burst | light |
| `transition` | A change of light while the scene plays on. | – | – | a path over 2 s | timeChange (to night) |
| `transition:day-to-night` | Day turns to night while the scene plays (seconds: how long). | night falls, it gets dark, getting dark, darkness falls, es wird nacht, es wird dunkel, die nacht bricht herein | – | a path over 2 s | timeChange (to night) |
| `transition:night-to-day` | Night turns to day. | day breaks, it gets light, morning comes, the night ends, es wird tag, es wird hell, der morgen kommt | – | a path over 2 s | timeChange (to day) |
| `transition:sunset` | The sun sets: day, sunset colours, then night (transition:sunset:evening stops at the sunset colours). | the sun sets, sun sets, sunset, the sun goes down, die sonne geht unter, sonne geht unter, sonnenuntergang | – | a path over 6 s | timeChange (via sunset, to night) |
| `transition:sunset:evening` | The sun sets and stays at the sunset colours. | into the evening, until evening, transition:sunset-to-evening, transition:evening, bis zum abend | – | a path over 6 s | timeChange (to sunset) |
| `transition:sunrise` | The sun rises: night, sunrise colours, then day. | the sun rises, sun rises, sunrise, dawn breaks, die sonne geht auf, sonne geht auf, sonnenaufgang | – | a path over 6 s | timeChange (via sunrise, to day) |
| `transition:lights-out` | The lights go out: the room turns dark (an unlit room). | lights out, the lights go out, light goes out, lamp goes out, licht aus, das licht geht aus, die lichter gehen aus | – | a path over 0.6 s | timeChange (to darkRoom) |
| `transition:lights-on` | The lights go on: back from the dark room. | lights on, the lights go on, light goes on, switch on the light, licht an, das licht geht an, die lichter gehen an | – | a path over 0.6 s | timeChange (to back) |
| `magic` | Something magical happens. | – | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | until ended or replaced | sparkle |
| `magic:sparkle` | Sparkles twinkle once about who, or over the stage, with a soft light; coloured by day, light in the dark (also `once:sparkles`). | sparkle, sparkles, glitter, twinkle, funkeln, glitzern, funkeln und glitzern | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | burst (2.4 s) | sparkle |
| `magic:hearts` | One lot of little hearts floats up and is gone (also `once:hearts`; hearts that keep coming: `lasting:hearts`). | hearts, love hearts, herzen, herzchen | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | until ended or replaced | particles (preset particles.hearts) |
| `magic:fireflies` | Fireflies glow and drift. | fireflies, glow-worms, glühwürmchen, leuchtkäfer | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | until ended or replaced | particles (preset particles.fireflies) |
| `magic:confetti` | One burst of confetti that falls (also `burst:paper`; confetti that rains on: `lasting:paper`). | confetti, party confetti, konfetti | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | until ended or replaced | particles (preset particles.confetti) |
| `magic:rising-stars` | Little stars of light keep rising and fading, with a soft light (also `lasting:stars`). | rising stars, stars rise, little stars, aufsteigende sterne, sterne steigen auf | tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful | until ended or replaced | particles (preset particles.risingStars) |
| `shadow` | A shadow on the stage. | – | – | until ended or replaced | wash (blend shade) |
| `shadow:area` | A darkened area around who, at x and y, or on the ground, the sky or the stage. | shadow, shadows, dark area, shade, schatten, schattenfläche, schattig | region: ground, sky, stage | until ended or replaced | wash (blend shade) |
| `shadow:cast` | The figures' own shadows (who, or every figure) from a placed light (source), else soft under the feet; they come by themselves from a placed light. | cast shadow, casts a shadow, own shadow, long shadows, schattenwurf, wirft einen schatten, eigener schatten | source: a word; length: short, normal, long; edge: soft, hard; details long, short | until ended or replaced | castShadow |
| `shadow:none` | No shadow on who (or any figure): the vampire has no shadow. | no shadow, has no shadow, without a shadow, without shadow, kein schatten, keinen schatten, hat keinen schatten | – | until ended or replaced | castShadow (off) |
| `shadow:looming` | Who's big silhouette on the wall behind, growing in (also before who comes in); without who a shape. | looming shadow, looming, silhouette, big shadow, schattenriss, schattenspiel, großer schatten | size: big, huge; shape: figure, bird, wings, cloud, blob; details big, huge | until ended or replaced | loomingShadow |
| `shadow:passing` | A shadow sweeping across the stage (a burst): a bird, wings, a cloud, a blob or who's silhouette; high, middle or low. | passing shadow, shadow passes, shadow flits past, flits past, huscht vorbei, schatten huscht vorbei, vorbeihuschender schatten | shape: bird, wings, cloud, blob, figure; height: high, middle, low; details bird, wings, cloud, blob | burst (2.5 s) | passingShadow |

#### Fire, dust, smoke, sparks, impacts and trails (plan effect-looks)
Built by plan [effect-looks](plans/m5-effect-pieces-props-1-effect-looks.md), T3 (2026-12-31); **not offered to the
writer yet** (`offered: false`; the writer's words come with the batch's last plan). Until then `fire` and `feuer` in
the writer's vocabulary still mean `light:fire`; a stored `fire` plays the flames. Two figures can burn, smoke and
trail at once (these parts key by where they are); any other step of the same id at the same place replaces it.

| Id | What it does | Words | Settings | Lasts | Plays |
| --- | --- | --- | --- | --- | --- |
| `fire` | Flames burn on who, or at x and y. | burning, on fire, burns, ablaze, brennt, brennend, in flammen | size: small, normal, big; sparks: off, on; smoke: off, on | until ended or replaced | fire (flames) |
| `fire:flames` | Flames burn on who, or at x and y. | flame, burning flames, flamme, lodernde flammen | size: small, normal, big; sparks: off, on; smoke: off, on | until ended or replaced | fire (flames) |
| `fire:breath` | Who breathes fire toward a side or a character. | fire breath, breathes fire, spits fire, dragon fire, dragon's breath, feueratem, speit feuer, spuckt feuer, drachenfeuer | size: small, normal, big; to: left, right, up or a character's id | 1.4 s | fire (breath) |
| `fire:burst` | A ball of fire blows outward and dies down. | fire burst, fireburst, fireball, burst of fire, burst of flames, explosion, feuerball, feuerstoß, stichflamme, explosion | size: small, normal, big | 1.2 s | fire (burst) |
| `dust` | Many tiny beige and brown clouds puff up, low at the ground, and are gone within a second (also `burst:dust`). | dust cloud, cloud of dust, dusty, staubwolke, wolke aus staub, staubig | size: small, normal, big | 1 s | dust |
| `smoke` | Smoke rises from who, or at x and y. | smoking, smoke rises, cloud of smoke, raucht, rauchwolke, rauch steigt auf, qualmt | size: small, normal, big | until ended or replaced | smoke |
| `sparks` | Hot sparks fly. | sparks fly, flying sparks, shower of sparks, funken fliegen, funkenregen, funkenflug | – | 1 s | sparks |
| `impact` | Something hits: paper scraps fly. | hit, crash, bang, bump, thud, schlag, krach, knall, rums, zusammenstoß | – | 0.8 s | impact (paper) |
| `impact:paper` | A hit: paper scraps fly. | paper impact, papieraufprall | – | 0.8 s | impact (paper) |
| `impact:dust` | A fall: dust flies up. | dusty landing, impact with dust, aufprall mit staub, staubige landung | – | 0.8 s | impact (dust) |
| `impact:smoke` | A crash: a puff of smoke. | impact with smoke, puff of smoke, aufprall mit rauch, rauchwölkchen | – | 0.8 s | impact (smoke) |
| `impact:sparks` | Metal hits metal: sparks fly. | impact with sparks, swords clash, aufprall mit funken, schwerter klirren | – | 0.8 s | impact (sparks) |
| `trail` | Who leaves a trail behind while moving. | leaves a trail, zieht eine spur | – | until ended, the role leaves or the scene ends | trail (dust) |
| `trail:dust` | Dust flies up behind who while moving (a sprint). | trail of dust, dust trail, staubspur, spur aus staub | – | until ended, the role leaves or the scene ends | trail (dust) |
| `trail:sparks` | Sparks fly behind who while moving. | trail of sparks, spark trail, funkenspur, spur aus funken | – | until ended, the role leaves or the scene ends | trail (sparks) |
| `trail:smoke` | Smoke puffs behind who while moving (a train). | trail of smoke, smoke trail, rauchspur, rauchfahne, spur aus rauch | – | until ended, the role leaves or the scene ends | trail (smoke) |
| `trail:fire` | Flames shoot out behind who while moving (a rocket). | trail of fire, fire trail, rocket flames, feuerspur, feuerschweif, spur aus feuer | – | until ended, the role leaves or the scene ends | trail (fire) |

- **Light.** Flames, the breath, the burst and a trail of fire light the stage as a practical of the source `fire`
  (2000 K, a 25 % flicker, as wide as the fire); sparks and a spark impact flash one for their length; a trail of
  sparks glows softly. A burst's light stays within the audience's flash limit. Dust, smoke and paper give no light:
  the rig lights them.
- **Trails** are left only while the figure moves; a figure that stands or jumps to a new place leaves none. Fire
  leaves small flames standing on the ground where the figure went; they burn on for 1.5 to 2 s, the oldest go out first
  with a few embers, also after the trail's end or once the figure has left, and their faint light goes with them. Only
  behind a figure that flies (well above its foot line, or its feet above 0.6 of the picture's height) the flames stay in
  the air (owner, 2027-01-02).
- **Code.** `StageEffectPlayer._playMaterial`, `weather/presentation/` `Fire`, `Trail`, `materials.dart`,
  `weather/domain/fire.dart`; the bursts' lengths for the script `StageEffectStep.burstLengths`.

#### Materials and forms (plan effect-forms)
Built by plan [effect-forms](plans/m5-single-effect-forms.md) (2027-01-02; owner, 2027-01-01: every basic particle
effect also as a trail, an impact and a stationary effect). An id is `<form>:<material>`; `effects.json` holds the two
lists (`forms`, `materials`) with their words, and the 60 pairs are crossed from them. A pair that had an effect keeps
its id, written in brackets below. **Not offered to the writer yet.**

- **Forms.** `lasting` stays until it is ended (bare: sparkles); `once` is one soft lot that comes and goes (1 s;
  stars); `burst` blows outward (1.2 s; `sparks` and `dust` 1 s; stars); `impact` is a hit along its `direction`, without one up and
  to both sides (0.8 s; paper); `trail` is left behind by who moves (dust).
- **Place.** On who (it follows, and ends when who leaves) or at x and y. Without either, `lasting` and `once` of the
  light materials fill the stage; fire, smoke, sparks, dust and water play low in the middle.
- **Settings.** `size` small, normal, big; strength is the share of the pieces; a tint where the material has colours.

| Material | `lasting` | `once` | `burst` | `impact` | `trail` | Light |
| --- | --- | --- | --- | --- | --- | --- |
| `fire` | flames (`fire`) | flames flare up and die, a few embers | a ball of fire (`fire:burst`) | tongues and sparks, then a wisp of dark smoke | small flames on the ground that burn down, in the air behind who flies (`trail:fire`) | as the source `fire` |
| `smoke` | a rising column (`smoke`) | one wisp | a big round ball | a puff (`impact:smoke`) | puffs (`trail:smoke`) | – |
| `sparks` | a sparkler | a short spray | all around and up (`sparks`) | along the hit (`impact:sparks`) | `trail:sparks` | warm, 0.3 to 0.8 |
| `dust` | tiny clouds at the feet | a few | low, to both sides (`dust`) | low, where it hits (`impact:dust`) | behind the feet (`trail:dust`) | – |
| `hearts` | keep rising | one lot rises (`magic:hearts`) | fly to all sides | a few large ones | float behind | glow softly in the dark |
| `stars` | rising stars (`magic:rising-stars`) | a handful rises | stars of light to all sides | paper stars and a few sparkles (a bump on the head) | a comet's tail | soft, 0.2 to 0.35 |
| `sparkles` | twinkle about who | a twinkle (`magic:sparkle`) | shoot out | spray | fairy dust that sinks | soft, 0.15 to 0.3 |
| `paper` | confetti rain | a handful falls | confetti (`magic:confetti`) | scraps (`impact:paper`) | scraps whirl up | – |
| `leaves` | fall and circle | a handful falls | a heap thrown up | a heap hit | whirl up behind the feet | – |
| `water` | who drips; at a place a fountain | a few drops well up | drops to all sides | a puddle's crown and wide rings | drops from the heels | – |
| `snow` | white flakes of several sizes swirl down | a few flakes | a spray of fine white grains and a few clumps; some lie on the ground for a moment | a snowball: the same spray, upward | kicked up behind the feet | – |
| `bubbles` | rise, sway and pop | a few | rush out | large ones, most pop at once | rise behind (a diver) | – |

- **Dust is not smoke** (owner, 2027-01-01): sand, beige and brown, tiny clouds with a darker soft rim,
  apart from each other, that come up from the ground line, the last ones lingering low over it, gone in about a
  second; smoke is grey, one large soft cloud that rises for two to three.
- **Sparks by day** are bright yellow to pale gold with a nearly white core and a thin golden rim, a touch of orange only
  as they die; at night they are light, as before (owner, 2027-01-02: "too orange by day").
- **Snow is white** (owner, 2027-01-02: no "grey smoke cloud"): no powder puffs; a thin cool shade on a flake's lower
  side shows it on light paper, flakes melt instead of turning see-through, and a few tiny cold glints sparkle at the
  full level, ice-blue by day. The weather's snow (`weather:snow`) is another recipe and unchanged.
- **Light.** A burst's or a hit's light stays within the audience's flash limit; the soft lights are candidates for the
  practicals like a fire's (ADR-0036).
- **Code.** `weather/domain/material_looks.dart` (`materialLayers`, `materialGlow`), `material_recipes.dart`,
  `weather/presentation/materials.dart` (`MaterialField`), `trail.dart`, `particles/presentation/material_pieces.dart`;
  `stage/presentation/material_plays.dart` plays a pair from plain values, with or without a story step;
  `looks/domain/effect_materials.dart` crosses the lists.

### Figure effects (the `effect` step on a role; format v6)
`FigureEffectStep(role, effect: EffectId, strength 0..1 default 0.6, direction left/right or null = where it looks,
duration, settings)`; played by `FigureEffectLayer` (`effects/presentation/figure_effects.dart`) about the figure's
feet, by renderer name through `StageEffectPlayer.figure`. Own lengths in `TimingDefaults.figureEffects`. Kept poses
last until `figure:rest`, the role's next figure effect or the scene end. Pieces: none (the figure itself).
`figure:float:away` drifts out over the top and leaves the role off stage.

| Id | What it does (writer hint) | Aliases (first few) | Settings | Pose | Renderer |
| --- | --- | --- | --- | --- | --- |
| `figure` | An effect on a role. | – | – | one-shot | wobble |
| `figure:bow` | A bow. | bow, bows, takes a bow, verbeugt sich, verbeugung | – | one-shot | bow |
| `figure:stretch` | Stretches up (after sleeping). | stretch, stretches, wakes up, streckt sich, wacht auf | – | one-shot | stretch |
| `figure:squash` | Squashes down and springs back. | squash, squashes, staucht sich | – | one-shot | squash |
| `figure:tilt` | Tilts and keeps the pose until rest. | tilt, tilts, leans, neigt sich | – | one-shot | tilt |
| `figure:shake` | Shakes (cold, fear, laughter). | shake, shakes, trembles, shivers, zittert, schüttelt sich, bebt | – | one-shot | shake |
| `figure:wobble` | Wobbles. | wobble, wobbles, wiggle, wiggles, wackelt | – | one-shot | wobble |
| `figure:hop` | A small hop. | hop, hops, hüpft | – | one-shot | hop |
| `figure:fall-over` | Falls over and lies until rest. | fall over, falls over, faints, tumbles, fällt um, kippt um | – | one-shot | fallOver |
| `figure:grow` | Grows and stays big until rest. | grow, grows, wächst | – | one-shot | grow |
| `figure:shrink` | Shrinks and stays small until rest. | shrink, shrinks, schrumpft | – | one-shot | shrink |
| `figure:rest` | Back to rest. | rest, gets up, stands up, steht auf, ruhe | – | one-shot | rest |
| `figure:float` | Floats in the air, bobbing (figure:float:away drifts out). | float, floats, hovers, levitates, schwebt, schweben | – | one-shot | float |
| `figure:float:away` | Floats up and drifts out of the stage. | floats away, drifts away, figure:float-away, schwebt davon, schwebt weg | – | one-shot | float (away True) |

### Figure actions (timeline steps)
Played by `FigureComponent` through `StagePort.animate`; writer fields in LLM format 3: `who`, `x`, `y`, `side`,
`seconds`, `amount`.

| Writer action | Script step | What it does | Settings (writer) |
| --- | --- | --- | --- |
| `say` | `SayStep` | A role or the narrator speaks a line with a caption | text (asked ≤ 120 / 160 characters) |
| `enter` | `EnterStep` | Comes in from left, right, top or bottom to a point, at a size; `peek` (v6): looks in from the edge and stays there | side, x, y, amount = size (0.1–3 × base), seconds (1.5); text `peek` |
| `exit` | `ExitStep` | Leaves toward a side | side, seconds (1.5) |
| `move` | `MoveStep` | Walks to a point, in a straight line, in a bow (`arc`) or rolling over (`roll`, v6) | x, y, seconds (1.5); text `arc` or `roll` |
| `wait` | `WaitStep` | A pause | seconds (1) |
| `bounce` | `BounceStep` | Jumps up and down | amount = times 1–5 (2); length 1 s |
| `wiggle` | `WiggleStep` | Wiggles | none (length 1 s) |
| `spin` | `SpinStep` | Spins full turns | amount = turns 1–3 (1) |
| `turn` | `FlipStep` | Turns to look the other way | none (0.3 s) |
| `grow` | `ScaleStep` | Changes to a size and keeps it | amount = factor 0.3–3 (1.5) |
| `transform` | `TransformStep` | The role is played by another figure from now on, with a look `sparkle`, `spin` or `none` (the writer gets `sparkle`) | text = the new figure's id; 1.2 s |
| `together` | `TogetherStep` | Its parts start at once (one level, one line, one part per role) | parts |
| `end` | `StageEffectEnd` / `LightingEnd` | A lasting effect or a light stops here | text names what stops |

### Lighting steps (format v5, kept in v6)
Played by `LightingSteps` (`lighting/presentation/lighting_steps.dart`); targets (`LightTarget`): a role, a point, a light
source of the drawing by word and index ("lamp", "window 2"), a scenery figure, `sun`, `moon`. Each takes no time except
`look`; at most 24 a scene.

| Writer action | Script step | What it does | Settings | Pieces |
| --- | --- | --- | --- | --- |
| `look` | `LookStep` | Changes the scene's look from here (weather, time, night strength, season, mood, lights on/off, sky bodies) | the ids that change; pace quick 0.6 / normal 1.1 / slow 1.8 s | – |
| `glow` | `GlowStep` | A role glows magically, or a drawn light source is lit, dimmed or put out | target; colour (a glow colour, "" = its own); strength off/soft/normal/strong | – |
| `focus` | `FocusStep` | Draws the eye to a target for the next line | hint `glow`, `spotlight` (the stage darkens around it), `shimmer` (sparkles circle it), `pointer` (a paper arrow); strength | built-in sparkles, arrow |
| `light` | A light that adds light (never darkens), neutral white (4500 K, `#FFF1E4`) unless a tint, a Kelvin or a source colours it; its shape says what it does to the rig (plan [light-sources-and-shapes](plans/m5-lights-stage-4-light-sources-and-shapes.md)): `wash` lifts the ambient, `glow` a practical at its source with a halo, `pool` an ellipse on the floor, `beam` a spot on its target (the beam drawn only with `beam: visible`), `side` replaces the key, `patch` a window's light on the floor | light, a light, glow of light, light:warm-light, licht, ein licht, schein | source; shape: wash, pool, glow, beam (stage only: side, patch); tint: warm, cold, neutral, golden, white, silver, blue, green, pink, purple, red, yellow, orange, changing, colourful; flicker: none, soft, normal, strong, stutter; edge: soft, hard; stage only (`offered: false` until plan writer-lights): kelvin 1000–20000, from (left, right, above, a role, lightsource:<word>), radius 0.1–1.0, beam hidden (default) / visible; details: warm, cold | until ended or replaced | light |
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
| Weather (`weathers.json`) | `neutral` | As drawn: no light rig at the default time, not even the mood's colours (a scene built without a look is `clear` since plan [light-rig](plans/m5-lights-stage-2-light-rig.md)) |
| | `sunny` | Bright, warm, colourful, a strong key and a warm edge glow from the sun's side; at night many stars; after rain under a low sun a fainter rainbow by itself (`afterRain` 0.6) |
| | `clear` | Fair weather: the time's light rig as defined, the mood's colours (the default with `noon`); after rain under a low sun a fainter rainbow by itself (`afterRain` 0.6) |
| | `cloudy` | A bit grey, the sky's top darker (no clouds drawn since plan [weather-renderers](plans/m5-lights-stage-5-weather-renderers.md)); most stars hidden at night |
| | `foggy` | Pale and soft under the rig's fog veil (thicker low down); lamps and moon glow through it |
| | `rainy` | Rain of light for the whole scene, the sky's top dark grey |
| | `snowy` | Snow for the whole scene, cool and bright |
| | `stormy` | The darkest sky (the rig's sky band and the storm clouds' band), heavy rain, no shadows, lightning after 2 s and then every 11 s (bolts at least 2.5 s apart) |
| Time of day (`times.json`, light rigs since plan [light-rig](plans/m5-lights-stage-2-light-rig.md)) | `noon` | A clear day at noon: the key overhead, short shadows straight under the feet (the default; an unknown time plays it) |
| | `day` | Ordinary daylight: an alias of `noon` |
| | `sunrise` | Dawn's light with a stronger, higher sun from the left (an alias of `dawn`) |
| | `sunset` | Orange and pink, the key low on the right (arc 175), long shadows, the first lamps |
| | `night` | Dark blue ambient; a drawn moon is the key: gentle cool light from its place, soft shadows away from it, a wide halo; without one no key; lamps, candles, fire, windows and the moon glow; strength soft / normal / strong scales the ambient by 1.25 / 1 / 0.8 |
| | `dawn` | First light: cool blue, a peach glow low on the left (key 2400 K, arc 3) |
| | `morning` | Fresh light from the left (4000 K, arc 28), long soft shadows |
| | `afternoon` | Warm light from the right (4800 K, arc 142) |
| | `goldenHour` | Low golden light from the right (3400 K, arc 168), long shadows, a warm edge glow |
| | `blueHour` | After sunset: deep blue, no key, the lamps a little brighter |
| | `dusk` | Almost night: dim blue, no key (a drawn moon gives a faint one), lamps and windows glow |
| | all of them | Offered to the writer and the editor since plan [writer-lights](plans/m5-lights-stage-8-writer-lights.md); a change of time passes through them in the day's `order` |
| | `moonlitNight` | A big bright moon, soft stars, cool blue light; `lightOn:<role>` lets the moonlight fall on it |
| | `darkRoom` | An unlit room (plan effects-round-2): dark without sky (no sun, moon or stars); drawn lamps, candles, fire and windows glow and light a pool; strength as the night's |
| | `pitchBlack` | Total darkness (plan light-sources-and-shapes; offered to the writer since plan writer-lights, "only when the story needs it": no model used it unasked in the live check): the dark room's darker relative, faint contour glows on the figures, lights with a short reach and a fast fade; scary: a child's story plays a strong night |
| States (`tags`, `aliases` on each time) | `time:day`, `time:dawn`, `time:sunrise`, `time:morning`, `time:noon`, `time:afternoon`, `time:golden-hour`, `time:evening`, `time:sunset`, `time:blue-hour`, `time:dusk`, `time:night`, `time:moonlit-night`, `dark:night`, `dark:room`, `dark:pitch-black` | `time:morning` names `morning` since plan writer-lights (before: `sunrise`). The steady states the writer writes as effects (and their words: evening, Abend, dark cellar, Keller …); before a scene's first line they set its look time, later a look step |
| Other words | `soft` / `strong` | The night's darkness |
| | `lightOn:<role>` | Where the key's pool falls (the moonlight, the sun) |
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
| lightning (`thunder`, `stormy`) | `lightning.diagonal`* (a long jagged bolt of light, no forks), `.forked` (up to 6 / 4 / 2 forks by level, re-strikes; scary), `.sheet` (only the stage's flash, no bolt), `.lame` (a short weak zigzag) | built-in (baked bolt, `ThunderFlash`) |
| clouds | `clouds.fluffy`* (the sky's top a little darker, band 0.18), `.rain` (0.33), `.storm` (0.49; scary), `.plainGrey` (0.20), `.snow` (0.23): no clouds drawn, `CloudLook.skyBand` | – |
| rain | `rain.drizzle` (light, thin, no splashes), `.rain`* (ordinary, 150 / 90 / 53 streaks by level), `.downpour` (heavy, fast, slanting), `.hail` (pellets that bounce once) | built-in (weather atlas, `LitParticles`) |
| snow | `snow.light` (a few flakes), `.heavy`* (thick), `.flurry` (blown sideways); soft discs in three depths with sparkles at `full` | built-in (weather atlas, `LitParticles`) |
| stars | `stars.twinkling`*, `.soft`, `.many`, `.dull` | built-in |
| sun | `sun.bright`* (long rays), `.gentle` (short rays), `.lame` (five drooping rays) | built-in |
| moon | `moon.crescent`*, `.full` (strong glow), `.lame` | built-in |
| rainbow | `rainbow.bright`* (the main bow; at `full` the second bow, the darker sky between, the brighter inside; 14 / 8 / 0 glints), `.glowing` (1.3, both bows at `full` and `lean`, a glint every 3 s), `.pale` (0.55, no bloom, no glints); a bow of light (`LightBow`), or a drawn rainbow's glow raised | built-in (ramp in the weather atlas) |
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
| `particles.fireflies` | Glowing points that wander about a place | light |
| `particles.confetti` | One burst of paper confetti | built-in |
| `particles.risingStars` | Little stars of light that keep rising | light |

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
(`lighting/presentation/stage_lights.dart`); see [theater, Lights](modules/theater.md#lights).

| Capability | What it does | Settings |
| --- | --- | --- |
| Default glows | Every light source of a drawing glows by its kind (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other light), the time, the weather and the mood look; `optional` ones only after a glow step | the scene look's `lightsOff`; glow steps |
| Sky bodies by time | Drawn suns fade at night, moons and stars by day; sunrise and sunset show both. A drawn moon or stars without a sun give a scene nobody set a time for the night (a story's new scene, "Try on stage", "Play through") | `asDrawn`; the scene's time |
| ~~Corner sky~~ | Removed 2026-12-26 (plan lights-quick-wins): the stage adds no sun, moon or stars; only drawn ones show | – |
| The time's light | A spot on `lightOn` while it is on stage and the key shines, following it: an ellipse 0.2 × 0.34 of the stage height on the figure and the floor, inner 0.55, strength 0.85, the key's colour; no beam, no dot, nothing without `lightOn` (plan light-sources-and-shapes) | `lightOn:<role>` |
| Practical lights | The picture's own lights as the rig's practicals (plan light-sources-and-shapes, `StageLights._chooseLights`): the steps' pools, the light effects', `lightOn`'s spot and the drawn lights; the six strongest by strength × area light the picture (four at `lean`, three at `minimal`), the rest keep only their halo and are named by the probe (`TheaterProbe.practicals`) | – |
| Drawn lights lit | A drawn lamp, candle, fire, magic or other light that glows lifts its box to "as drawn" in the dark: a practical of its source's colour, reach and flicker whose strength is one minus the ambient's luminance (none by day); a drawn rainbow lights only itself (`StageLights.drawnRainbow`, for plan weather-renderers) | – |
| Drawn clouds | A family's drawn cloud reacts to the weather (plan [drawn-clouds](plans/m5-lights-stage-6-drawn-clouds.md), `DrawnClouds`): one cut out as a fixed figure of a stage set screen is a layer that drifts along the wind and wraps at the picture's edge; one painted on the plate darkens in place; rain darkens them a little (0.3), a storm strongly (0.62), a wind moves them (30, a storm's 60 units a second); fair weather leaves them as drawn; still with `asDrawn` and reduced motion; no colour matrix | `weathers.json` `cloudDark`, `cloudDrift`; the steps `weather:clouds`, `:rain`, `:snow`, `:hail`, `:wind`, `:storm` |
| The key from a drawn sun or moon | The larger drawn sun (by day) or moon (at night) is the key's place: `arcOfPlace(x, y)` in the picture (a sun top right ≈ 120°); in a change of time a sun or moon layer travels the key's arc (`placeOfArc`) and stands at its drawn place again at the next scene; one painted on the plate only dims | – |
| Asked-for stars | None are added by default; a `light:star` effect or a scene's `stars` variant (`stars.soft` 12, `stars.twinkling` 24, `stars.many` 48) adds point lights in the picture's top 40 % outside the figures, breathing at 0.15–0.5 Hz (`StarLights`), dimmed by the weather; drawn stars show as the drawing's | `light:star`, a scene's `stars` variant |
| Rooms | A scene whose time is `darkRoom` or `pitchBlack`, or whose drawing's setting names a room (`toolkit.json` `indoorWords`: room, kitchen, cellar, cave, castle hall, Küche, Höhle …; `TheaterImages.setting`) has no sun or moon key and no edge glow, the ambient at 85 %, and each drawn window lays a patch of the key's light, with a soft shaft from the window down to it (the two biggest windows; none where no light comes in, such as a moonless night) | – |
| Pitch black | `pitchBlack`: ambient `#06070B`/`#0A0B11`; point practicals at 0.7 of their reach with the steeper fade (`darkFade`, falloff 4); each figure a soft silver-blue contour glow (0.2, the speaker 0.32; `ContourGlows`) that fades where light reaches it; a child's story plays it as a strong night | `times.json` `dark` block |
| The stage opening | In a scene with a picture the picture is the stage opening: black beside it (as the letterbox), every light, weather, shadow and figure ends at its edge; in a stage set screen the picture is its plate inside the flat image; a role told to rest beside it stands inside it with its whole size (half its width or 4 % from a side, its height below a top) | – (plans lights-quick-wins, lighting-part) |
| The speaker's light | The stage darkens a little outside a soft ellipse around the speaker, evenly for the narrator | the speaker cue setting |
| The figure's light | A cut-out figure in a key with real shadows gets a lit edge on the key's side and a brighter and a darker half; the edge moves round it with the sun; none in dull weather, at night without a moon, for a sky body (plan lit-figures-and-shadows) | – (the rig's key) |
| The night lift | From blue hour on figures are up to 8 % brighter than the backdrop, so thin pencil figures read at night | – |
| Shadows in the ambient's colour | A key's cast shadow removes the key, not the ambient: blue at sunset, never grey or black | – |

### Detail levels (ADR-0037)
The stage plays at `full`, `lean` or `minimal`, measured from its own frame times and kept per device (plan
[lit-figures-and-shadows](plans/m5-lights-stage-3-lit-figures-and-shadows.md),
[ADR-0037](architecture/adr/0037-stage-detail-by-measured-speed.md); `DetailBudget` in
`theater/effects/domain/stage_detail.dart`). A story means the same at every level; every new renderer states what it
does at each level here.

| Renderer | full | lean | minimal |
| --- | --- | --- | --- |
| Cast shadows | every figure its silhouette, baked at 256 px | the four figures nearest the light their silhouette at 128 px, the others an oval under the feet | every figure an oval under the feet |
| The figure's light | lit edge, brighter lit half, darker far half (a half-size light map, two draws) | the lit edge only (a quarter-size map, one draw) | none (the grade still lights the figure with the picture) |
| The night lift | on | on | on |
| Weather particles | ×1 | ×0.6 | ×0.35 (plan weather-renderers) |
| Glints and splashes | on | off | off (plan weather-renderers) |
| Blurred glow passes | on | on | off (plan weather-renderers) |
| Practical lights | 6 | 4 | 3 (plan light-sources-and-shapes) |
| Flames | tongues, embers, bloom | tongues, bloom | tongues (plan effect-looks; asked-for sparks and smoke play at every level, thinned) |
| Fire breath, fire burst, dust, smoke, sparks, trails (flames on the ground too: farther apart) | ×1, bloom on fire | ×0.6, bloom on fire | ×0.35 (plan effect-looks) |
| Drops, snow clumps, bubbles | ×1, a drop's ring on the ground, a bubble's pop, snow's glints | ×0.6, no rings, pops or glints | ×0.35, no rings, pops or glints (plan effect-forms) |
| Lit paper | 8 frames a half turn, glints | 4 frames | 2 frames (plan effect-looks) |
| Contour glows (pitch black) | baked at a quarter of the figure's size | an eighth | an eighth |
| Asked-for stars | on (breathing) | on | on |

### Tags that matter for staging (`resources/domain/tag_set.dart`)
| Category | Words | What it does on stage |
| --- | --- | --- |
| `lightsource:` (fixed; `light:` until plan effects-round-2, still read) | `sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `rainbow`, `magic`, `other_light` | The figure (or a plate light found by the scan) is a light source: it glows by its kind, is a target by word ("lamp 2") and a light effect's `source` (`lightsource:lamp`) |
| `glow:` (fixed) | `optional`, `warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing`, and since plan effects-round-2 `yellow`, `orange`, `colourful`, `cold` | `optional`: glows only when the story says so; a colour hint: the glow's colour |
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
| Weather looks (`WeatherLooks`) | as the story says, off | Off: no tints for weather, seasons and moods; rain, snow, thunder and night stay |
| Reduced motion (the system's) | on / off | Still versions of particles, figure effects and changes |

### Lit paper and light (plan effect-looks)
What replaced the paper and crayon cut-outs on 2027-01-01 (pictures before and after:
[comparison](evaluations/effect-looks.md)). A story's `style` stays in the format and changes nothing on the stage.

| What | Before | Now |
| --- | --- | --- |
| Hearts, confetti, leaves, wind's scraps, the toolkit's paper shapes and `sprite` | flat or crayon cut-outs | lit paper: turning pieces with a lit side, a shaded back, a bright edge toward the light and a glint (`LitPaper`) |
| Fireflies, rising stars | cut-out dots and stars | light with a bloom (`LitParticles`) |
| `ParticlesStep` `magic` | cut-out sparks | a comet of glints along its curve that bursts where it lands (`MagicStream`) |
| `ParticlesStep` `impact`, `smoke` | hot sparks; paper puffs | lit paper scraps (`builtInImpact`; the owner's choice, 2027-01-01); lit smoke (`materials.dart`) |
| The focus shimmer | cut-out glitter | glints |

### Built by effects round 2 (format v6, writer LLM format 3)
The rows plan [effects-round-2](plans/m4-single-effects-round-2.md) built, moved here from [Wanted](#wanted) with
their code (2026-12-24); the ids and settings as shipped are in the tables above. Their evidence stays in the plan and
in [effect words](evaluations/effect-words.md).

| Group | What | What it does | Ids and settings | Code |
| --- | --- | --- | --- | --- |
| Words and parameters | Effect settings reach the stage | Strength, place, side, length and colour of every effect come from the writer (today all play at 0.6) | the step's `strength`, `x`/`y`, `side`, `seconds`, `to`; words after the id: soft/strong, around/above/sky/ground/from, slowly/quick, colour words, `name:value` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Open effect vocabulary | Every effect an id with German and English aliases; unknown ids play the nearest known one of their category and are reported | categories `weather`, `light`, `transition`, `magic`, `figure`, `shadow`; state categories `time`, `dark` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Hierarchical ids | Ids from general to specific, chained as far as needed (`weather:storm`, `weather:storm:rain`, `weather:storm:rain:lightning`); the most specific known id plays, the rest is read as details or settings or kept and reported | `category[:word…]`, 1–5 segments; details per definition (`weather:rain:downpour`, `light:lamp:cold`) | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Steady states apart from changes | "Evening" keeps a steady half-light for the whole scene, "day" daylight; only change words ("night falls", "the lights go out") start a change of light | states `time:day`, `time:evening` (the `sunset` look), `time:night`, `time:morning`, `time:moonlit-night`, `dark:night`, `dark:room` (a scene look or a look step); changes `transition:*` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Strength picks a variant | Soft rain drizzles, strong rain pours, soft snow is light, strong clouds are storm clouds | definitions' strength → variant | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | `wiggle` as an effect word | An `effect` "wiggle" on a role plays the wiggle without a wish | alias of the `wiggle` action | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Time words | evening, Abend → the steady `sunset` look; morning, dawn, Morgen → `sunrise`; moonlight, Mondlicht → `moonlitNight` (states, not changes) | `tags` and `aliases` on the times in `times.json` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | Colour words yellow, orange, cold, neutral | For glows, light tints and particles | `glow.yellow`, `glow.orange`, `glow.cold`, tag words; `tint:neutral` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Words and parameters | A colourful palette | Many colours at once (unlike `changing`, one at a time) | `colourful` colour word, `glow.colourful` | `resolveEffect` (`stories/script`), `effect_mapping.dart` (`stories/writing/data/llm`), `effect_plays.dart` (`theater/stage`) |
| Lights | Light with a tint | A light from a source that keeps the stage bright; its tint is a characteristic (warm, cold, neutral, a colour), not its meaning: `light` is not warm light | `light`, `light:warm` (= `light` with the tint warm); `source`, `shape` wash/pool/glow/beam, `tint`, `flicker`, `edge`, strength | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Lights | Light presets | Candle, fire, lamp, sun, moon, star, magic and window light with a fitting shape and flicker | `light:candle`, `light:fire`, `light:lamp`, `light:sun`, `light:moon`, `light:star`, `light:magic`, `light:window` | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Lights | Tint from context | Without a tint the light's tint follows its source (moon and star cold, candle and fire warm, a lamp by context), the mood look, the weather and the time; warm last | tint rules as data in `effects.json` | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Lights | Cold, red, harsh and failing light | Not only cuddly stories: a cold blue-white light, a red warning light, a harsh hard-edged light, a lamp that stutters | `tint:cold`, `tint:red`, `edge:hard`, `flicker:stutter` (also as tail words: `light:lamp:red`) | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Lights | Light source tags | The figure tag category `light:` becomes `lightsource:` so the writer and light effects can name a source | `lightsource:<sun, moon, star, lamp, candle, fire, window, rainbow, magic, other_light>`; written after a light id to pick its source | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Lights | Virtual light sources | `scene`: indirect light on everything (the default); `sky`: light from above | `source:scene` (or `lightsource:scene`), `source:sky`; no `background` | `StageEffectPlayer._light`, `effects/domain/light_tint.dart`, `ColourWash`, `DirectedLight` (`LightFlicker`, hard edge) |
| Changes of light within a scene | Night falls | Day to night: the stage darkens over a few seconds, through the times between (the key travels along its arc and sets on the right, the shadows turn; plan light-rig) | `transition:day-to-night`; seconds (2), strength = darkness | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Day comes | Night to day: the stage brightens | `transition:night-to-day`; seconds (2) | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Sunset | Day → red-orange sunset colours → night ("the sun sets"; a steady evening is the state `time:evening`) | `transition:sunset`; seconds (6); `transition:sunset:evening` stops at the sunset colours | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Sunrise | Night → peach and gold sunrise colours → day | `transition:sunrise`; seconds (6), `ends:morning` | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Lights out / lights on | An indoor change: the room goes dark (to `darkRoom`) or is lit again | `transition:lights-out`, `transition:lights-on`; seconds (0.6) | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Cover colour day | A scene change through a bright colour (Haiku writes it; today it plays the night colour) | `ChangeColour.day` | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Changes of light within a scene | Cover colour sunset | A scene change through warm orange-red | `ChangeColour.sunset` | `SceneLookLayer.changeTime` (`timeChange` parts), `StageTransition` (cover colours) |
| Weather | Storm (gale) | A gale: strong wind with dark fast clouds and things blowing by (a bare "storm", Sturm, Orkan, gale); a strong wind without clouds is `weather:wind` strong | `weather:storm` | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Thunderstorm | Storm clouds, downpour, wind and lightning now and then (Gewitter, thunderstorm, lightning storm) | `weather:storm:thunder` (`weather:storm:lightning` is its alias) | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Rainstorm | Rain slanting in a strong wind, no lightning (rainstorm, driving rain, Regensturm); a cloudburst / Wolkenbruch / Platzregen is heavy rain without a storm: `weather:rain:downpour` | `weather:storm:rain` | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Snowstorm | Thick snow blown sideways, wind, snow clouds (Schneesturm, blizzard) | `weather:storm:snow` | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Hailstorm / hail | Small white hailstones bouncing, with dark clouds and wind (hailstorm) or without (Hagel) | `weather:storm:hail`, `weather:hail` (a new `rain.hail` variant) | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Weather variants as details | Drizzle, downpour, a snow flurry, storm clouds named in the id | `weather:rain:drizzle`, `weather:rain:downpour`, `weather:snow:flurry`, `weather:clouds:storm` | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Falling leaves | Leaves drifting down from the top or around someone | `weather:leaves`; place, strength, colours, side | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Weather | Fog as an effect | Fog rolls in within a scene | `weather:fog` | `effects.json`, `variants.json` (`rain.hail`), `LitRecipes` (`weather_recipes.dart`), `LitParticles` (leaves: `LitPaper`) |
| Magic and particles | Sparkle as an id | Today's sparkle in the new vocabulary | `magic:sparkle`; place around/above, colours | `toolkit.json` particles, `LightingSteps.presetParticles` |
| Magic and particles | Hearts | Hearts floating up above someone | `magic:hearts` (over `particles.hearts`) | `toolkit.json` particles, `LightingSteps.presetParticles` |
| Magic and particles | Fireflies | Tiny glowing dots floating | `magic:fireflies` (a new toolkit preset) | `toolkit.json` particles, `LightingSteps.presetParticles` |
| Magic and particles | Confetti | Paper scraps and stars as a burst | `magic:confetti` (a new toolkit preset) | `toolkit.json` particles, `LightingSteps.presetParticles` |
| Magic and particles | Rising stars | Stars rising out of a thing | `magic:rising-stars` (a new toolkit preset) | `toolkit.json` particles, `LightingSteps.presetParticles` |
| Darkness and shadows | Darkness with a source | Darkness comes from the night or from an unlit room: inside without lamps it is dark (no sun, moon or stars), and a lamp lights a pool in it | the time `darkRoom` (`dark:room`; aliases dark room, cellar, cave, dunkles Zimmer, Keller, Höhle), `dark:night` (= `night`); strength soft/normal/strong | `times.json` (`darkRoom`, a time without `sky`), `StageEffectPlayer._shade` |
| Figures | Float / hover | A slow bob in place until rest; with a side it drifts away and leaves | `figure:float`, `figure:float:away`; strength = height, seconds, side | `FigureEffectLayer` (`EffectKind.float`), `TheaterGame.animate` (peek), `FigureComponent.walkTo` (arc, roll) |
| Figures | Peek | A role leans in partly from a side and goes back (stays off stage) | `enter` with `peek` | `FigureEffectLayer` (`EffectKind.float`), `TheaterGame.animate` (peek), `FigureComponent.walkTo` (arc, roll) |
| Figures | Move along an arc | Flies or jumps along a curve and lands | `move` with `arc` (soft/strong) | `FigureEffectLayer` (`EffectKind.float`), `TheaterGame.animate` (peek), `FigureComponent.walkTo` (arc, roll) |
| Figures | Roll | Rolls across (spins while moving) | `move` with `roll` | `FigureEffectLayer` (`EffectKind.float`), `TheaterGame.animate` (peek), `FigureComponent.walkTo` (arc, roll) |
| Lights | Flicker | A candle's or fire's light flickers; a beam may flicker; a failing lamp stutters | `flicker:` soft, normal, strong, stutter on light effects and beams | `LightFlicker` (`effects/domain`), `DirectedLight` |
| Darkness and shadows | Shadow area | A darkened shaped area at will: around someone, at a point, over the ground, the sky or the stage | `shadow:area`; target, x/y, `region:` ground, sky, stage; strength; up to three by place | `StageEffectPlayer._shade` over the shade wash |


### Built by plan "Shadows" (2026-12-24)
The two rows of [Wanted](#wanted) plan [shadows](plans/m4-single-shadows.md) built (ADR-0030 amendment "Shadows");
the ids and settings as shipped are in the stage effects' table above, the counts in
[effect words](evaluations/effect-words.md) ("Shadows", "Shadow rounds").

| Group | What | What it does | Ids and settings | Code |
| --- | --- | --- | --- | --- |
| Darkness and shadows | Cast shadows | By default every figure casts a shadow away from a real light (the low sun, the moon, a beam, a light effect from a placed source, in the dark a drawn lamp, candle, fire or window keeping a pool), or a mild one under the feet when a sun is visible or the weather is sunny; forced on or off per role | `shadow:cast` (`source`, `length`, `edge`), `shadow:none` | `castShadowOf` (`theater/effects/domain/cast_shadow.dart`), `StageShadows` (`theater/lighting/presentation/stage_shadows.dart`), `StageLighting.castLights()` |
| Darkness and shadows | Looming and passing shadows | A role's big silhouette (also before it comes in) or a shape grows on the back wall; a bird, wings, a cloud or a blob sweeps across | `shadow:looming` (who, `size` big or huge, `shape`), `shadow:passing` (`shape`, `height`, side, seconds; default 2.5 s) | `LoomingShadow`, `PassingShadow` (`theater/effects/presentation/shadow_shapes.dart`), `StageEffectPlayer` |


## Wanted
Status: the rows plan A ([effects round 2](plans/m4-single-effects-round-2.md)) built moved to
[Built by effects round 2](#built-by-effects-round-2-format-v6-writer-llm-format-3) on 2026-12-24, the two of plan
"Shadows" to [Built by plan "Shadows"](#built-by-plan-shadows-2026-12-24) the same day; **B** = plan B "Effect pieces and props" (`TASKS.md`,
with the System tab and the extensibility spike, before the beta; it ends with an assess-and-adjust round for pieces
and props); **Idea** = recorded, not planned. The separate spike "How models use effects, props and lights" was merged
into plan A's assess-and-adjust rounds and plan B's last task (owner, 2026-12-23). Suggested ids follow plan A's
hierarchical form `category[:word…]`, general to specific (`weather:storm:rain`): a reader plays the most specific
id it knows, trims unknown words from the right, and keeps and reports what it couldn't read.

### Words and parameters
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |

### Lights
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Glow motion on glow steps | A glow that pulses, blinks, fades in or out | 3 + 2 stories | Idea | glow step words `pulse`, `blink`, `fadeIn`, `fadeOut` |

### Changes of light within a scene
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |

### Weather
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Snow covers the ground | A white band along the ground that grows while it snows | 7 stories (one prompt) | Idea | `weather:snow-cover` |

### Magic and particles
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Light trails and glowing paths | Particles that follow a moving figure (built as `trail:` by plans effect-looks and effect-forms, in every material); a glowing path from one place to another | 5 stories | Idea | `magic:trail`, `magic:path` |

### Darkness and shadows
None open: cast, looming and passing shadows were built by plan "Shadows"
([Built by plan "Shadows"](#built-by-plan-shadows-2026-12-24)).

### Figures
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Appear / vanish in place | A thing or figure pops up or disappears where it stands | 6 stories | B | prop steps `appear`, `vanish`; look pop/fade/sparkle/grow |
| Fade / turn pale | A figure fades or turns pale | 2 stories | B | with `vanish` (look fade) |
| Expressions | Eyes open, a grin, looking happy | 7 stories | Idea (M6 figure parts) | – |
| The stage shakes | The whole stage shakes | 1 story | Idea | `magic:stage-shake` (thunder has a short shake) |
| A crowd | Many copies of one figure fill the room | 1 story | Idea | – |

### Pieces and props (plan B)
| Wanted | What it would do | Evidence | Status | Suggested id / settings |
| --- | --- | --- | --- | --- |
| Effect pieces from figures | Any figure tagged as an effect piece replaces a built-in sprite (stars, drops, flakes, leaves, clouds, sun, moon, lightning, rainbow, hearts); built-ins show as figures in a System or Effects tab; a cloud piece is what `weather:clouds` shows when a family has one (the clouds drawn in a picture already react to the weather since plan drawn-clouds) | 747 stories use an effect that draws pieces; owner, point 1 | B | `effect:star`, `effect:drop`, `effect:flake`, `effect:leaf`, `effect:scrap`, `effect:cloud`, `effect:sun`, `effect:moon`, `effect:lightning`, `effect:rainbow`, `effect:heart`; a `piece:<figure or tag>` setting |
| Props | Things the drawing lacks, shown on stage (a gift, a map, a cushion, a chest; garlands, balloons; a picnic blanket, a cake, a table) | 48 stories (objects 20, party 10, food 10) | B | `prop:<kind>` tags; a `show` step at x, y with a size |
| Prop sets | Sets of props for one occasion, picked together | owner, answer 5 | B | `prop-set:picnic`, `prop-set:birthday`, `prop-set:camping`, `prop-set:pirate-ship` |
| A box that opens | A box opens and shows something | 14 stories | B | `open` step, or `transform` into a figure tagged `state:open` |
| Scan sets the tags | The AI scan marks figures as effect pieces, props and prop sets; they show under Props / Effects in the library | owner, answer 5 | B | the scan's tag lists `effect`, `prop`, `prop-set` |
| Sounds | A creak, rustling, an animal's call as steps | 2 stories (no menu offered sounds) | Idea (TASKS: sound effects as timeline steps, the M5 audio spike) | `sound:<tag>` with an actor |
| How models use it | Do writers use marked light sources, pieces and props, or only what is in the scene? | owner, answer 5; merged into the assess-and-adjust rounds (owner, 2026-12-23) | B (pieces and props: plan B's last task); light sources measured by plan A's round 1: marked sources stay in the request (without them the writer named unmarked figures as sources) | – |
