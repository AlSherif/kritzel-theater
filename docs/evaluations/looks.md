---
type: Evaluation
title: "Looks: a darker night, times of day, seasons, mood looks, effect variants, magic glows and the effect toolkit"
description: "The looks spike of M4 (plan looks-spike, plan 1 of the batch 'Lighting & looks', 2026-12-21). The owner's second round of lighting ideas as prototypes in the theater's effects part and a looks lab in the debug-only developer player, from draft look definitions (data, not code): a much darker night in three strengths, the times of day sunrise, sunset and moonlit night (a sky-region grade, a low directed sun or moonlight), four seasons as a second axis next to the weather, stronger mood looks (grade, split tone, vignette, glow and particle scaling, effect variants) for nine moods, a sarcastically funny 'unbearably boring', effect variants per renderer (lightning diagonal, forked, sheet and lame; clouds, rain, snow, stars, sun, moon, rainbow), a rainbow that glows, a magic glow per colour hint, optional lights, and the effect toolkit (a parametric colour wash and parametric particles, with a figure or a piece of the backdrop as sprite). The writer models picked looks and filled the toolkit for 12 scenes (48 answers, all valid, 0.0346 USD). Frame times of the new worst combination on the iPhone simulator and the Android emulator. Binding for plans 2–6: the definition format, the parameters format v5 must hold, the defaults per tone and the scary variants with their gentle counterparts. No format change, nothing wired into the show."
tags: [evaluation, theater, effects, lighting, looks, shader, toolkit, definitions, ai, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T23:00:00Z }
---

# Looks: a darker night, times of day, seasons, mood looks, effect variants, magic glows and the effect toolkit
Status: built and measured 2026-12-21 with plan [looks-spike](../plans/m4-lighting-looks-1-looks-spike.md) (plan 1 of
the batch "Lighting & looks"). Its defaults bind plans 2–6 unless the owner changes them before plan 3 starts
(Decision 7); the owner's look at this page and the lab is optional ([Owner's review points](#owners-review-points)).
Nothing here is wired into the show; plan 3 makes the parameters format v5, plan 4 ships the definitions.

## Summary
- **Definitions, not code:** every look of this page comes from six draft JSON files
  (`tool/story_player/looks/`: times, seasons, weathers, moods, variants, toolkit; 73 definitions) with a JSON Schema
  (draft 2020-12) and a reader that follows ADR-0026 (unknown keys kept, newer files read, broken definitions skipped,
  unknown ids fall back). What stays code: eleven renderers (below). See [Definitions](#definitions).
- **The night, darker:** three strengths `soft`, `normal`, `strong` (darkness 0.66 / 0.78 / 0.88, cap 0.92) and, new,
  the night colour deepened with the strength (× 0.85 / 0.62 / 0.45): the first tour showed that the darkness alone
  cannot go below the night colour (the drawing's darkest blue, often a mid blue), so even 0.88 read barely darker
  than the lighting spike's 0.59. The drawn sun lights no pool at night any more.
- **Times of day:** `day`, `sunrise`, `sunset`, `night`, `moonlitNight`; dawn and dusk grade the sky region (the top of
  the stage) and the whole scene and send a low directed sun across the stage from the drawn sun or a low corner sun;
  the moonlit night has a big full moon, softer stars, a cool grade and moonlight onto a target the writer names.
- **Seasons** (`none`, `winter`, `spring`, `summer`, `autumn`) are colour grades with hue bands (warm, green, cool
  saturation) and a split tone; they combine with every weather and time. Order: time → season → weather → mood.
- **Mood looks** for nine moods colour the whole scene (saturation, contrast, tint, split tone, vignette) and scale the
  glows, the particles, the transitions' pace and pick the effect variants. The first values were too timid on white
  paper; the second round roughly doubled tint and split tone.
- **"Unbearably boring"** reads as the joke where the effects are visibly lame (the one small zigzag lightning, the
  drooping five-ray sun, the plain grey clouds that hardly move, glows that are only dots), and as merely broken where
  it only desaturates (a beige stage alone looks like a bug). Recommended: the lame variants carry the joke, the grade
  stays mild.
- **Effect variants** are parameter sets of the existing renderers: lightning (`diagonal` default, `forked`, `sheet`,
  `lame`), clouds (`fluffy`, `rain`, `storm`, `plainGrey`, `snow`), rain (`drizzle`, `rain`, `downpour`), snow
  (`light`, `heavy`, `flurry`), stars, sun, moon, rainbow; picked by the mood, season or weather or named by the writer.
- **Magic glows** in ten colour hints (`changing` walks the hue at 0.25 Hz), a rainbow that glows along its bands,
  optional lights (the girl's windows) that glow only when the writer says so.
- **The toolkit:** a colour wash (2–5 colours over the stage, the sky, the ground or around a target; still, drift,
  pulse, cycle; tint, glow or shade) and parametric particles (nine shapes, a figure's sprite or a piece of the
  backdrop, from a role, a point or an edge, toward a role or a direction), within the `ParticleBudget`.
- **The toolkit with the AI:** both writer models (Muse Ember 1.1 and Haiku 5.5, effort low) answered 12 scenes in two
  rounds: **48 of 48 answers valid, every id known, every value in range**; the mood followed the tone 48/48. One
  tightening removed the misused `neutral` weather and the doubled effects (toolkit uses 11 → 6 and 7 → 5) and added a
  target for the moonlight. Spend **0.0346 USD** of 0.50. Recommended: let the writer pick looks and up to two toolkit
  uses per scene with round 2's instructions.
- **Cost:** see [Cost](#cost).

## Looks
Pictures: the lab's tour (`LOOKS_LAB_AUTO=tour`) on the iPhone simulator, 715 × 402 per picture, laid out as montages
(`test/eval/looks/montage_test.dart`, JPEG). The demo meadow (fox, owl and hedgehog from the demo drawings), plain
paper and two of the six real sheets (girl in her room, family on the meadow); paper look unless a label says crayon.

<!-- LOOKS:PICTURES -->

## The toolkit with the AI
Method (Decision 5): `test/eval/looks/toolkit_eval.dart`; 12 scenes as text: eight scenes of stored stories (the story
spike's `meadow-storm` and `room-box`, the modifiers spikes' spooky, calm, funny, exciting, sad-but-hopeful and
unbearably boring stories) and four written for the spike (a magic burst, a sunset, a moonlit night, a snowstorm);
per scene the tone, the roles on stage and up to ten lines. One request per scene and model through the app's
`PolicyGateway` and `OpenRouterClient` (kid-safe preamble, `data_collection: deny`, strict JSON Schema in the portable
subset with the draft's ids as enums). The answer: time and night strength, season, weather, mood look, a variant per
renderer (`auto` or an id), rainbow, a magic glow (target and hint), `washes` and `particles` (each from a preset or
`custom`, with every parameter), a reason; round 2 adds `lightOn`. Scored automatically (valid, ids known, values in
range, at most two toolkit uses, mood = the tone's, weather fits the tone) and read with the rubric from the lab's
pictures of the answers (`LOOKS_LAB_AUTO=answers` with `LOOKS_ANSWER`).

| Model | Round | Answers | Clean | Out of range | Unknown ids | Toolkit uses | Mood = tone | Weather fits tone | Cost (USD) | Median ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| meta/muse-ember-1.1 | 1 | 12/12 | 12 | 0 | 0 | 11 | 12 | 9 | 0.0053 | 2169 |
| anthropic/claude-haiku-5.5 | 1 | 12/12 | 12 | 0 | 0 | 7 | 12 | 9 | 0.0119 | 4345 |
| meta/muse-ember-1.1 | 2 | 12/12 | 12 | 0 | 0 | 6 | 12 | 10 | 0.0053 | 2220 |
| anthropic/claude-haiku-5.5 | 2 | 12/12 | 12 | 0 | 0 | 5 | 12 | 10 | 0.0122 | 4348 |

Round 1's faults, read from the answers: Haiku set the weather `neutral` twice (the funny room scene, the windy owl
branch), which switches the mood's colours off too; Muse Ember put a sunset sky wash on a `sunset` time (the sky
coloured twice), and a pulsing aura wash on characters that already had a magic glow; Haiku played a thunderstorm as
`rainy`; nobody could aim the moonlight (Haiku faked it with a blue glow wash on the hedgehog). The one tightening
(round 2) added five rules ("neutral" only when asked, a storm is `stormy`, no toolkit use repeating a look, `lightOn`,
variants only when asked) and the `lightOn` field. In round 2 neither model used `neutral`, storms were `stormy`, the
moonlight was aimed (both at the hedgehog the text names), no wash doubled a time or a glow.

<!-- LOOKS:RUBRIC -->

Raw answers: [`looks/raw/`](looks/raw/) (`<model>-r<round>.answers.json` with the scores' problems, and the lab's
`….lab.json`). Key usage before 3.5278 USD, after 3.5624 USD (+0.0346); the first round told the models the stage was
1920 units wide (it is 1600), fixed afterwards; no answer's speed or reach depended on it.

## Cost
<!-- LOOKS:COST -->

## How to watch the looks
The developer player (`tool/story_player_main.dart`, debug-only) has a **looks lab** (the palette in the app bar, or
`--dart-define=STORY_PLAYER_LOOKS=1`): the backdrop (demo meadow, paper, the six real sheets), look (paper, crayon),
light strength, time of day, the night's strength, season, weather, mood look, "Looks" on or off (the family setting:
only the time of day stays), a variant per renderer (`auto` shows which one plays), lightning, glows on light sources,
the rainbow, optional lights, a magic glow on the owl with its hint, moonlight on the owl, reduced motion, a colour
wash preset, a particle preset ("Particles"), a piece of the backdrop as particles ("Backdrop sprite"), "Measure".

1. The six real sheets (local only, not committed): `KRITZEL_LIGHT_SHEETS=1 flutter test
   test/eval/lighting/light_tags_test.dart` writes `build/eval/lighting/`.
2. iPhone or iPad simulator: `flutter run -t tool/story_player_main.dart -d <simulator>
   --dart-define=STORY_PLAYER_LOOKS=1 --dart-define=LIGHTING_DIR=$PWD/build/eval/lighting`.
3. The definitions: the lab reads its embedded copy (`tool/story_player/looks/looks_embedded.dart`, so it works on an
   Android device too); `--dart-define=LOOKS_DIR=$PWD/tool/story_player/looks` reads the files themselves on a
   simulator (edit, restart the lab). After an edit: `UPDATE_LOOKS=1 flutter test test/tool/look_definitions_test.dart`
   rewrites the embedded copy (the test fails while it is stale).
4. `--dart-define=LOOKS_LAB_AUTO=tour` with `LOOKS_SHOTS=<folder>` writes every picture of this page
   (`LOOKS_TOUR_ONLY=<prefixes>` for a part); `bench` prints the frame times; `answers` with
   `LOOKS_ANSWER=<…lab.json>` plays an AI answer scene by scene.
5. The toolkit eval: `KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/looks/toolkit_eval_test.dart`
   (`KRITZEL_EVAL_ROUND=2` for the tightened instructions; skipped without a key); the dry run
   (`toolkit_eval_dry_test.dart`) runs in CI.

## Findings
<!-- LOOKS:FINDINGS -->

## Definitions
Binding for plans 2–6 (plan 4 turns the draft into the shipped definitions and their loader).

**Files.** One JSON file per axis: `times.json`, `seasons.json`, `weathers.json`, `moods.json`, `variants.json`,
`toolkit.json`. Each is an envelope `{"format": "kritzel-theater.looks", "version": 1, "description": "…",
"definitions": [ … ]}`. The schema `looks.v1.schema.json` (JSON Schema draft 2020-12) describes version 1 with one
`$defs` entry per definition type and an `if`/`then` per axis; it sets no `additionalProperties: false`, so a newer
file still validates. A version bump only for an incompatible change (a key that changes meaning); new keys and new
definitions need none.

**Every definition** has `id`, `axis` (`time`, `season`, `weather`, `mood`, `variant`, `toolkit`), `labels` (`de`,
`en`: what the family sees) and `writerHint` (one English sentence the writer reads in its instructions). Ids are
lower camel case and unique per axis; variants and toolkit presets are `<renderer>.<name>` (`lightning.diagonal`,
`wash.sunsetSky`, `particles.hearts`). Ids, not enums: a later definition (or an upload, the extensibility spike) adds
a look without a format bump. Colours are `#RRGGBB`.

**What each axis holds** (every key optional unless named; an absent key is neutral):

| Axis | Keys |
| --- | --- |
| `time` | `night` (the night's share 0..1: 0 day, 0.16 sunrise, 0.24 sunset, 1 night, 0.9 moonlit), `nightColour` (overrides the drawing's darkest blue), `grade`, `sky` (`colour`, `amount`, `height`, `softness`, `keep`: the sky-region grade), `glows` (factors `sun`, `moon`, `stars`, `lamps`), `bodies` (sky bodies, below), `corner` (`sun`, `moon`: whether the corner sky shows them), `light` (`side` `none`, `left`, `right` or `moon`; `colour`, `strength`, `spreadDeg`, `height`, `pool`) |
| `season`, `mood` | `grade`, `glow` (a glow scale: `strength`, `reach`, `core`, `colour`, `rays`, `twinkle`), `particles` (a factor), `pace` (`quick`, `normal`, `slow`), `nightDarken`, `bodies`, `variants` (renderer → variant id), `motion` (the effects' `EffectMood`: `cheerful`, `exciting`, `calm`, `spookyButKind`; moods only), `tones` (the story tones it is the default of; moods only) |
| `weather` | `neutral` (true: nothing of the looks plays), `grade`, `nightGrade`, `fog`, `nightFog`, `shimmer`, `nightShimmer`, `glow`, `nightGlow` (factors), `stars` (a factor), `streams` (`rain` or `snow` for the whole scene), `clouds`, `thunder` (booleans), `variants` |
| `variant` | `renderer` (required: `lightning`, `clouds`, `rain`, `snow`, `stars`, `sun`, `moon`, `rainbow`, `glow`), `default`, `scary`, `gentle` (the id of its gentle counterpart), and the renderer's parameters under its name (`lightning`, `clouds`, `rain`, `snow`, `rainbow`, `glow`) or `bodies` (stars, sun, moon) |
| `toolkit` | `wash` or `particles`: a preset's parameters ([Parameters for format v5](#parameters-for-format-v5)) |

A **grade**: `saturation`, `contrast`, `level` (factors around 1), `tint` and `tintAmount`, `warm`, `green`, `cool`
(the saturation of the warm, green and blue hue bands), `shadows`, `highlights` and `split` (the split tone),
`vignette` and `vignetteColour`. **Sky bodies**: `sunScale`, `moonScale`, `rays`, `droop`, `moonFull`, `starCount`,
`starSize`, `twinkle`, `glow`.

**Loading and fallback (ADR-0026).** A file that is not JSON or not this format is skipped; a file of a newer version
is read as far as understood (a note says so); a definition without `id`, a known `axis`, both labels and a writer
hint, or with a value of the wrong type, is skipped and the rest load; a definition's unknown keys are kept with it
(for a later writer) and ignored (a note lists them); every known key is written back; a second definition with the
same id is skipped (the first stays). At play time an unknown id falls back to its axis's neutral entry (`day`, `none`,
`neutral`, `none`), an unknown variant to its renderer's default (the one marked `default`, else the first). The
reader collects notes (debug only), never fails the show.

**Combining.** Grades apply in the order time → season → weather → mood in one shader pass: factors multiply, a
tint, a split tone and the sky grade mix by amount (cover 1 − Π(1 − a)), the strongest vignette wins; saturation never
falls under 0.45 (never plain grey), level stays 0.45–1.2, contrast 0.7–1.35, a tint at most 0.45, a split 0.4, a
vignette 0.65. Glow scales multiply (season, then mood, then the time's and the weather's factor); particle factors
multiply. A variant is picked: the writer's → the mood's → the season's → the weather's → the renderer's default.
The weather `neutral` and the family setting "Looks: off" drop the season, weather and mood grades and their glow
scaling; the time of day stays (night is a story event), as do rain, snow and thunder (the owner's rule for
"Weather looks: off", 2026-12-19, extended to the new axes).

**What stays code** (renderers; a definition picks and parameterizes them): the grade shader (`stage_grade.frag`:
night by brightness, pools, hatching, shade, grade, hue bands, split tone, sky region, vignette), `LightGlow`,
`CornerSky` (sun, moon, stars), `DirectedLight`, `ThunderFlash` (bolt shapes `none`, `zigzag`, `diagonal`,
`forked`), `PaperRainbow`, `PaperFog`, `GoldenShimmer`, `PaperParticles` (clouds, rain, snow and the toolkit's
particles, with the shapes and the sprite atlas), `ColourWash` (new) and `MagicGlow` (new); the rules
(`sceneDarkness`, `nightTone`, `lowSunAt`, `variantFor`, `scaledGlow`, `LookGrade.combine`, the ranges and the
budget). A new renderer is a code change behind an id prefix; a new variant of one is a definition.

## Parameters for format v5
Format v5 (plan 3) holds the writer's choices and extends the lighting spike's
[v4 table](lighting.md#parameters-for-format-v4); everything the theater derives (the grades' values, the glows, the
picks of the variants) lives in the definitions. Ids are strings checked against the definitions at play time (an
unknown one falls back, ADR-0026), not enums in the schema.

| Field or step | Values | Default | Rules |
| --- | --- | --- | --- |
| Story `look` (mood look) | a `mood` id: `none`, `cheerful`, `exciting`, `calm`, `spooky`, `sadHopeful`, `dreamy`, `serious`, `boring` | the tone's ([Defaults per tone](#defaults-per-tone)); without a tone the story mood's (`cheerful`, `exciting`, `calm`, `spooky`) | per story; a scene may override it (`look` on the scene); the v4 → v5 migration sets it from the story mood |
| Scene `time` | a `time` id: `day`, `sunrise`, `sunset`, `night`, `moonlitNight` | `day` | the scene's time from its start; the `night` and `day` stage effects stay for a change within a scene (the migration turns a scene whose first steps make it night into `night`); `nightStrength` `soft`, `normal`, `strong` (default `normal`) for `night` and `moonlitNight` |
| Scene `lightOn` | a role | none | moonlitNight: the moonlight falls on it; sunset and sunrise: the low sun's light; none = across the stage, away from the sun (moonlit: no directed moonlight) |
| Story `season` | a `season` id: `none`, `winter`, `spring`, `summer`, `autumn` | `none` | per story, a scene may override it; the writer sets one only when the story names it or a scene shows it (snow, autumn leaves) |
| Scene `weather` | a `weather` id (v4's eight) | the tone's | as v4; `neutral` only with a reason |
| Scene `variants` | renderer → variant id (`lightning`, `clouds`, `rain`, `snow`, `stars`, `sun`, `moon`, `rainbow`) | none (the look picks) | only when the text asks for one; a scary variant falls back to its gentle one for the `child` audience (plan 2 of "Easy AI access & content safety") |
| Stage effect `rainbow` | strength; variant via `variants.rainbow` | `rainbow.bright` | glows along its bands (a light source); lasting as in v4 |
| Stage effect `thunder` | strength; variant via `variants.lightning` | the look's pick, else `lightning.diagonal` | at most two flashes (the second 70 %), at least 0.38 s apart, a flash at most 95 % white; shake none with reduced motion |
| Step `glow` on a role | v4's, plus `hint`: `warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing` | `warm` | a magic glow (halo, core, sparkles; `changing` walks six colours at 0.25 Hz, never faster than 0.5 Hz) |
| Step `glow` on an optional light | a light source marked optional by the scan (`optional` in the light-source tags, plan 2) | – | optional lights glow only when a step names them |
| Step `wash` (new) | `colours` 2–5; `region` `stage`, `sky`, `ground`, `target` (a role); `motion` `still`, `drift`, `pulse`, `cycle`; `blend` `tint`, `glow`, `shade`; `strength`; `speed` 0–12 cycles a minute; `angleDeg`; or a preset id | `still`, `tint`, 0.35 | strength at most 0.6 (tint), 0.5 (glow), 0.45 (shade); lasting until its end step or the scene's end; at most two toolkit uses (washes and particles) per scene |
| Step `particles` custom (new) | `shape` `star`, `dot`, `scrap`, `heart`, `leaf`, `drop`, `flake`, `spark`, `sprite`; `colours` 0–5 (none: the drawing's); `source` `role`, `point`, `light`, `edgeTop`, `edgeLeft`, `edgeRight`, `edgeBottom`; `from` (a role, point or light source), `to` (a role or point); `speed` 10–900 units/s; `directionDeg` (0 right, 90 down) or none; `rate` 1–60 /s; `reach` 40–2400; `lifetime` 0.4–10 s; `spread` 0–360°; `gravity` −600–1200; `size` 10–140 (sprite ≤ 90); `spin` 0–8; `burst`; `duration` 0.5–60 s; or a preset id | a preset's values | one-shot (`burst`) or a stream of `duration` (default 4 s); alive at once = rate × life (a burst: rate), never above 150 per effect, 300 per stage; a sprite is the role's figure (`from`) or a box of the backdrop |

## Defaults per tone
The writer starts from these per story and changes them per scene where the text asks (the tone texts of round 2,
`stories/writing/domain/story_modifiers.dart`). The look's own picks fill the variants the row leaves out.

| Tone | Mood look | Weather | Season | Time of day | Variants the look picks |
| --- | --- | --- | --- | --- | --- |
| funny | `cheerful` | `sunny` | `none` | `day` | lightning `sheet`, clouds `fluffy`, sun `bright`, stars `twinkling`, rainbow `bright` |
| exciting | `exciting` | `clear`, a storm (`stormy`) for the climax, `sunny` after it | `none` | `day` | lightning `diagonal`, clouds `storm`, rain `downpour`, snow `flurry` |
| calm (bedtime) | `calm` | `clear` | `none` | `day`, the last scene `sunset` or `night` (`soft`) | lightning `sheet`, stars `soft`, moon `full`, rain `drizzle`, snow `light` |
| a little spooky | `spooky` | `foggy` | `none` | `night` (`normal`) or `moonlitNight` | lightning `forked`, clouds `storm`, moon `full`, stars `soft` (scary ones; gentle for young children) |
| a little sad but hopeful | `sadHopeful` | `cloudy`, `rainy` where it is sad, `sunny` with a rainbow at the end | `none` | `day`, `sunset` for the comfort | lightning `sheet`, rain `drizzle`, clouds `rain`, rainbow `glowing` |
| serious | `serious` | `clear`, `cloudy` where it is heavy | `none` | `day` | lightning `diagonal`, clouds `rain`, rain `rain` |
| dreamy | `dreamy` | `clear` by day (the pastel grade carries it; fog washes the pastel out), `foggy` for a misty dream | `none` | `day`, `moonlitNight` for the magic | lightning `sheet`, stars `twinkling`, rainbow `glowing`, moon `full`, snow `light` |
| unbearably boring | `boring` | `cloudy` all through | `none` | `day` | lightning `lame`, clouds `plainGrey`, sun `lame`, moon `lame`, stars `dull`, rainbow `pale`, rain `drizzle` |

Changes against the lighting spike's [table](lighting.md#scene-weather-and-mood-looks): dreamy by day is `clear`
instead of `foggy`; every tone has its own mood look (four tones shared `calm` before).

## Scary variants and their gentle counterparts
Input for the batch "Easy AI access & content safety", plan 2 (an optional `forYoungChildren` key on these
definitions and a cap for the `child` audience format v5 carries; no limit is built here). Marked `scary: true` with
`gentle` in `variants.json`:

| Variant | Why it reads as scary for young children | Gentle counterpart |
| --- | --- | --- |
| `lightning.diagonal` | a long jagged bolt, a sharp double flash and a dark sky, a shake | `lightning.sheet` (the sky flashes softly behind the clouds, no bolt) |
| `lightning.forked` | the brightest flashes, side forks and the darkest sky | `lightning.sheet` |
| `clouds.storm` | the darkest clouds racing across the sky | `clouds.rain` |

Looks that are not variants but read as scary in combination, for the same plan: the `spooky` mood look at
`night` `strong` (the darkest stage with a dark vignette; gentle: `normal` or `soft`), `stormy` with
`rain.downpour` at night (gentle: `rainy` with `rain.rain`), the `shade` wash on the ground (`wash.spookyGround`;
gentle: none). The lame lightning and the `boring` look are not scary.

## Owner's review points
Optional (Decision 7); the defaults above stand unless the owner changes them before plan 3 starts.
1. **The night:** the three strengths with the deeper night colour (pictures "night"): dark enough, too dark on the
   real sheets?
2. **Times of day:** the dawn and dusk sky, the low sun's light, the moonlit night's moon and moonlight.
3. **Seasons and mood looks:** strong enough now? Which mood look reads wrong?
4. **Unbearably boring:** which trick is the joke (the lame lightning, the drooping sun, the plain clouds, the dot
   glows) and which only looks broken?
5. **Variants:** the diagonal lightning as the default storm lightning; the forked one; the sheet lightning as the
   gentle one.
6. **Magic glows and the toolkit:** the ten hints; the wash and particle presets; whether the writer may use the
   toolkit at all (recommended: yes, up to two uses per scene, with round 2's instructions).
7. **The scary list** above, for the young-children cap.
