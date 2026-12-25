---
type: Evaluation
title: "Looks: a darker night, times of day, seasons, mood looks, effect variants, magic glows and the effect toolkit"
description: "The looks spike of M4 (plan looks-spike, plan 1 of the batch 'Lighting & looks', 2026-12-21). The owner's second round of lighting ideas as prototypes in the theater's effects part and a looks lab in the debug-only developer player, from draft look definitions (data, not code): a much darker night in three strengths, the times of day sunrise, sunset and moonlit night (a sky-region grade, a low directed sun or moonlight), four seasons as a second axis next to the weather, stronger mood looks (grade, split tone, vignette, glow and particle scaling, effect variants) for nine moods, a sarcastically funny 'unbearably boring', effect variants per renderer (lightning diagonal, forked, sheet and lame; clouds, rain, snow, stars, sun, moon, rainbow), a rainbow that glows, a magic glow per colour hint, optional lights, and the effect toolkit (a parametric colour wash and parametric particles, with a figure or a piece of the backdrop as sprite). The writer models picked looks and filled the toolkit for 12 scenes (48 answers, all valid, 0.0346 USD). Frame times of the new worst combination on the iPhone simulator and the Android emulator. Binding for plans 2–6: the definition format, the parameters format v5 must hold, the defaults per tone and the scary variants with their gentle counterparts. No format change, nothing wired into the show."
tags: [evaluation, theater, effects, lighting, looks, shader, toolkit, definitions, ai, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T23:00:00Z }
---

# Looks: a darker night, times of day, seasons, mood looks, effect variants, magic glows and the effect toolkit

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: built and measured 2026-12-21 with plan [looks-spike](../plans/m4-lighting-looks-1-looks-spike.md) (plan 1 of
the batch "Lighting & looks"). Its defaults bind plans 2–6 unless the owner changes them before plan 3 starts
(Decision 7); the owner's look at this page and the lab is optional ([Owner's review points](#owners-review-points)).
Plan 3 made the parameters format v5, plan 4 shipped the definitions and plan 5 the lights and the toolkit (all on the
stage since 2026-12-22); plan 6 (writer-looks) added the writer's live check with the looks:
[Written](#written-plan-writer-looks-2026-12-22). **Current state (2026-12-24):** the shipped looks are listed in the
[effects catalog](../effects-catalog.md); plan [effects-round-2](../plans/m4-single-effects-round-2.md) added the
time `darkRoom`, the times' state tags and aliases and the look axis `effect` (`effects.json`).

## Summary
- **Definitions, not code:** every look of this page comes from six draft JSON files
  (`tool/story_player/looks/`: times, seasons, weathers, moods, variants, toolkit; 73 definitions) with a JSON Schema
  (draft 2020-12) and a reader that follows ADR-0026 (unknown keys kept, newer files read, broken definitions skipped,
  unknown ids fall back). What stays code: eleven renderers (below). See [Definitions](#definitions).
- **The night, darker:** three strengths `soft`, `normal`, `strong` (darkness 0.66 / 0.78 / 0.88, cap 0.92) and, new,
  the night colour deepened with the strength (× 0.85 / 0.62 / 0.45): the first tour showed that the darkness alone
  cannot go below the night colour (the drawing's darkest blue, often a mid blue), so even 0.88 read barely darker
  than the lighting spike's 0.59. The deepened colour keeps a least brightness per strength (a pencil sheet's
  near-black would otherwise black the stage out), and a mood's darkening and vignette fade as the night deepens. The
  drawn sun lights no pool at night any more.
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
  target for the moonlight. The rubric (fits, readable, not chaotic) gave 67–70 of 72; the lost points come mostly
  from the renderers and faint drawings, not the answers. Spend **0.0346 USD** of 0.50. Recommended: let the writer pick looks and up to two toolkit
  uses per scene with round 2's instructions.
- **Cost:** every look and the worst combination kept 60 fps on an Android emulator and an iPhone simulator (debug);
  the lightning's flash is the costliest single look (iPhone raster p90 up to 6.8 ms), the worst combination p90 7.0 ms
  with 214 of 300 particles. No audience limit is needed for cost. See [Cost](#cost).

## Looks
Pictures: the lab's tour (`LOOKS_LAB_AUTO=tour`) on the iPhone simulator, 715 × 402 per picture, laid out as montages
(`test/eval/looks/montage_test.dart`, JPEG). The demo meadow (fox, owl and hedgehog from the demo drawings), plain
paper and two of the six real sheets (girl in her room, family on the meadow); paper look unless a label says crayon.

### 1 The night, darker
*(picture removed: The night: the lighting spike's night (0.59) and soft, normal, strong on the demo meadow and two real sheets; strong in crayon)*

The lighting spike's normal night ("old") against `soft`, `normal` and `strong`. The night keeps the curve 0.7
(lighter colours darken more) and up to three light pools; the darkness alone (0.66 / 0.78 / 0.88) could only pull a
white paper down to the night colour, a mid blue, so the first tour's strong night read barely darker than the old
one (finding K1). With the night colour deepened per strength (`nightTone`: its rgb × 0.85 / 0.62 / 0.45) `strong` is
a deep night; the figures' outlines and the sheets' pencil lines stay visible (the family sheet's are the faintest:
the cap 0.92 keeps them). Two guards came from the AI answers' scenes (finding K14): the deepened colour keeps a least
brightness per strength (relative luminance 0.16 / 0.11 / 0.075), since a pencil sheet's darkest colour is nearly
black, and a mood's own darkening (its level) and vignette fade as the night deepens (`LookGrade.atNight`), since a
spooky look over a strong night otherwise left the figures as shadows. The crayon look hatches the darkness as before. Recommended default: `normal`; `strong`
for a deep or spooky night, `soft` for a bedtime evening.

### 2 Times of day
*(picture removed: Times of day on the demo meadow, paper and the girl's room; sunset in crayon)*

`sunrise` and `sunset` grade the sky region (the top 52–56 % of the stage, a soft edge, the lower part keeping half)
peach-pink or orange, warm the whole scene a little (warm hue band, split tone) and darken it a little (night share
0.16 / 0.24), and send a low directed sun across the stage: from the drawn sun when the drawing has one, else from a
low corner sun on the time's side (sunrise left, sunset right), onto the figure farthest from it or the one the
writer names (`lightOn`), with a warm pool where it lands. `moonlitNight` is a night (share 0.9) with a cool grade, a
big full moon (× 1.4) with a strong glow (× 1.8), softer stars and moonlight from the moon onto a target. Paper,
crayon and the real sheets all read; the girl's room keeps its lamp glowing at night.

### 3 Seasons
*(picture removed: Seasons on the demo meadow and the family sheet, and with weather and time)*

The season grades work on the hue bands: `winter` cools (blue saturation × 1.35, warm × 0.62, green × 0.72, a blue
split tone), `spring` lifts the greens (× 1.35) with a little yellow, `summer` warms and saturates (warm × 1.3, a
golden tint), `autumn` greys a little (saturation 0.84) and pushes the warm colours (× 1.5) against the greens
(× 0.62). They combine with every weather and time (winter with snow, autumn with rain clouds, summer at sunset);
winter picks the light snow and the snow clouds, spring the drizzle, autumn the rain clouds.

### 4 Mood looks
*(picture removed: The nine mood looks by day, four at night, four in the girl's room)*

Each mood look is a grade (saturation, contrast, level, tint, split tone, vignette) plus its effect tweaks. The first
values (tint 4–14 %, split 6–18 %) were too timid on white paper (finding K3); the second round roughly doubled tint
and split tone and strengthened the vignettes: `cheerful` warm and bright, `exciting` saturated with high contrast,
blue shadows and dark edges, `calm` lilac and soft, `spooky` cool green-grey with violet shadows, a dark vignette and
a slightly darker night, `sadHopeful` cool and muted with warm highlights (the hope), `dreamy` pastel pink-lilac with
low contrast and wide glows, `serious` muted with firm contrast and dark edges, `boring` beige and flat. They read on
the real sheet too, and at night they still colour the dark.

### 5 Unbearably boring
*(picture removed: Boring against cheerful in the sun; boring in cloud, with its lightning, at night, on paper, in the girl's room)*

What reads as the joke: the lame lightning (one small yellow zigzag that barely flashes, beside the clouds), the
plain grey clouds that hardly move, the sun without its glow and with five drooping rays, glows that are only dots
(reach × 0.18, core 1), the tiny corner sun. What only reads as broken: the beige grade alone (a stage that just
looks washed out), and the golden shimmer of a `sunny` weather on top of it (big pale dots; halved now with the
particles, still odd). Recommended: the writer pairs `boring` with `cloudy`, the lame variants carry the joke, the
grade stays mild (saturation 0.66, never grey).

### 6 Effect variants
![Lightning: diagonal, forked, sheet and lame, during the first flash and just after](looks/lightning.jpg)

The **lightning** is the lighting spike's `ThunderFlash` with a bolt shape: `diagonal` (the new default storm
lightning: a long jagged bolt across the sky at 22°, a sharp double flash, the sky darkened by 0.32 between the
flashes, a short shake), `forked` (side forks, the darkest sky, the strongest flash: the most dramatic), `sheet` (no
bolt, the sky flashes softly: the gentle one) and `lame` (the old zigzag, one weak flash: boring's). Every variant
keeps at most two flashes, at least 0.38 s apart, at most 95 % white (no strobe).

![Clouds fluffy, rain, storm, plain grey, snow; rain drizzle, rain, downpour; snow light, heavy, flurry](looks/weather-variants.jpg)

**Clouds** (`fluffy` white and slow, `rain` grey and brisk, `storm` the darkest and fast, `plainGrey` flat and
almost still, `snow` pale blue), **rain** (`drizzle`, `rain`, `downpour` slanting and heavy) and **snow** (`light`,
`heavy`, `flurry` blown sideways) are parameter sets of the effects spike's `PaperParticles` (count, size, speed,
colours, slant, sway, the sky's shade); within the particle budget.

![Stars, moons, suns (drawn and in the corner), rainbows](looks/sky.jpg)

**Stars** (`twinkling`, `soft`, `many`, `dull`), **moon** (`crescent`, `full`, `lame`) and **sun** (`bright`,
`gentle`, `lame`) scale the corner sky's bodies and the glows of drawn ones (finding K5: the sun variant now reaches
a drawn sun's rays and glow too). The corner sun stays small (64 units), so its variants barely show there (finding
K9). The **rainbow** glows along its bands (`bright`), as a glowing double arc (`glowing`, also at night) or pale and
thin (`pale`).

### 7 Magic glows and optional lights
*(picture removed: Magic glows in ten hints at night and golden by day; the girl's windows without and with their optional light)*

`MagicGlow` puts a halo, a bright core and (for some hints) sparkles around a figure, pulsing slowly; `changing`
walks six colours at 0.25 Hz. At night the first tour lost it under the grade (finding K4): a magic glow is a light,
so it keeps a pool at its figure and its colour shows. Optional lights (the girl's two windows, marked optional in the
lighting spike's tags) stay dark until the writer switches them on.

### 8 The toolkit
![Colour wash presets and particle presets, a figure sprite and a piece of the backdrop as particles](looks/toolkit.jpg)

The **colour wash** (`ColourWash`): 2–5 colours as a linear spectrum (or a radial one around a target), still,
drifting, pulsing (55–100 %) or cycling, mixed as a tint (`color`), light (`screen`) or shade (`multiply`) over the
stage, the sky, the ground or a target. Readable up to 0.6 (tint), 0.5 (glow) and 0.45 (shade); above that the
drawing drowns. **Particles** (`customParticles`): nine shapes, a figure's sprite (the fox as confetti) or a box of
the backdrop (the drawn sun as flowers), from a role, a point, a light or an edge, toward a role or a direction, with
speed, rate, reach, spread, gravity, size and spin held in their ranges; a burst or a stream; at most 150 alive per
effect and 300 on the stage (the shared `ParticleBudget`). Out of range a field reads as broken (invisible specks, a
wall of sprites, particles gone before they are seen); the clamps keep every wild value inside.

### The crayon look
![Crayon: spooky by day, moonlit night, boring with clouds, downpour, a pink magic glow, the glowing rainbow, the diagonal bolt, hearts](looks/crayon.jpg)

The grades are the same in both looks; the crayon look hatches the night, draws the glows, the bolt, the clouds, the
rain and the particles with crayon strokes and the magic glow with a dashed ring. Every new look reads in crayon.

### 9 Definitions
Every look above comes from the draft definitions; the lab has no look values of its own (the lab's switches only
choose ids). See [Definitions](#definitions).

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

**Rubric** (Decision 5), read from the lab's pictures of every answer (the scene's backdrop, the lab's three demo
figures standing in for its roles, finding K10): *fits* the scene and tone, *readable* (figures and drawing stay
clear), *not chaotic* (no doubled or competing effects); 0–2 each, so 0–6 per scene and 72 per model and round.

| Scene | Muse r1 | Haiku r1 | Muse r2 | Haiku r2 | Notes |
| --- | --- | --- | --- | --- | --- |
| storm | 6 | 5 | 6 | 6 | Haiku r1 `rainy`: no lightning (fits 1) |
| lamp-box | 6 | 5 | 6 | 6 | Haiku r1 `neutral`: the funny mood's colours gone (fits 1) |
| spooky-fence | 5 | 5 | 5 | 5 | strong spooky night on a pencil sheet: deep, the figures read only at full size (readable 1; K14) |
| bedtime | 6 | 6 | 6 | 6 | soft night, the lamp and a warm glow |
| dance | 6 | 6 | 6 | 6 | sunny and saturated |
| owl-branch | 4 | 5 | 6 | 6 | Muse r1 put storm clouds over the drawing (readable 1, chaotic 1); Haiku r1 `neutral` (fits 1) |
| cat-song | 6 | 6 | 5 | 6 | Muse r2's strong night leaves the pencil cat faint (readable 1) |
| grey-day | 6 | 6 | 5 | 6 | Muse r2's clouds sit over the cat's head (readable 1) |
| magic-burst | 5 | 6 | 6 | 6 | Muse r1: aura wash and magic glow doubled (chaotic 1) |
| sunset | 6 | 6 | 6 | 6 | Muse r1's sunset sky wash doubles the time, barely visible |
| moonlit | 6 | 6 | 6 | 6 | round 2 aims the moonlight at the hedgehog |
| snowstorm | 5 | 5 | 5 | 5 | the drawn sun keeps glowing in the snow (fits 1; K15) |
| **Total** | **67** | **67** | **68** | **70** | of 72 |

Both models land close together; round 2's rules removed every fault that came from the answer (neutral weather,
the wrong storm, doubled effects). The remaining points come from the renderers (K14, K15) and from the drawings
(faint pencil at night), not from the models' choices.

Raw answers: `looks/raw/` (`<model>-r<round>.answers.json` with the scores' problems, and the lab's
`….lab.json`). Key usage before 3.5278 USD, after 3.5624 USD (+0.0346); the first round told the models the stage was
1920 units wide (it is 1600), fixed afterwards; no answer's speed or reach depended on it.

## Cost
Measured with the looks lab's benchmark (`--dart-define=LOOKS_LAB_AUTO=bench`), the way the effects and lighting
spikes measured (Decision 9): each look alone on the demo meadow, then the worst combination (strong night, winter,
spooky, the dream wash, storm clouds, forked lightning, downpour, figure confetti, the glowing rainbow and a magic
glow, at the 300-particle cap), 4 s after 1.5 s to settle, one-shots replayed while measured; frame build and raster
times from Flutter's `FrameTiming` (p50 / p90 / max, ms); frames in 4 s (60 fps = 240). Debug builds on an own
Android emulator (Pixel 7 size, API 34, animations off) and an own iPhone 18 Pro simulator clone; the grade shader ran
on both (Impeller). As before, the Android emulator's raster time sits at its display sync (16–17 ms), so there the
frame count and the worst frames are the reading, and on the simulator the difference to the idle stage.

| Case | Particles (peak) | Android frames | Android build | Android raster | iPhone frames | iPhone build | iPhone raster |
| --- | --- | --- | --- | --- | --- | --- | --- |
| idle | 0 | 236 | 1.1 / 1.9 / 4.0 | 16.3 / 18.1 / 21.7 | 236 | 0.4 / 1.1 / 1.9 | 0.4 / 0.7 / 0.8 |
| night strong (grade, corner moon, glows) | 0 | 245 | 1.2 / 1.6 / 2.9 | 16.2 / 17.2 / 19.3 | 240 | 1.2 / 2.0 / 5.5 | 0.9 / 1.2 / 1.6 |
| sunset (sky grade, low sun, directed light) | 0 | 242 | 1.1 / 1.5 / 2.0 | 16.3 / 17.2 / 19.8 | 244 | 1.3 / 1.6 / 6.1 | 1.5 / 1.8 / 2.6 |
| moonlit night (full moon, moonlight) | 0 | 241 | 1.1 / 1.4 / 1.9 | 16.3 / 17.3 / 21.1 | 236 | 0.9 / 1.8 / 3.1 | 1.6 / 2.1 / 3.0 |
| season winter (hue bands, split tone) | 0 | 246 | 1.0 / 1.3 / 2.2 | 1.6 / 16.7 / 59.6 | 242 | 0.4 / 1.2 / 1.9 | 0.6 / 1.1 / 1.6 |
| mood spooky (vignette, split tone) | 0 | 238 | 0.9 / 1.2 / 1.6 | 1.4 / 1.9 / 3.0 | 237 | 0.8 / 1.0 / 1.2 | 0.9 / 1.0 / 1.3 |
| mood boring (tiny glows, plain grey clouds) | 2 | 244 | 1.0 / 1.3 / 2.0 | 16.4 / 17.3 / 20.9 | 236 | 1.0 / 1.6 / 2.1 | 1.5 / 1.9 / 2.5 |
| lightning diagonal (repeated) | 0 | 239 | 1.0 / 1.5 / 2.1 | 16.5 / 17.4 / 24.9 | 240 | 0.7 / 1.1 / 2.0 | 0.8 / 4.4 / 6.8 |
| lightning forked (repeated) | 0 | 242 | 0.8 / 1.3 / 3.1 | 16.4 / 18.1 / 30.5 | 247 | 0.3 / 1.6 / 2.2 | 1.0 / 6.8 / 11.0 |
| stormy (storm clouds, downpour, diagonal lightning) | 249 | 238 | 1.0 / 1.3 / 2.0 | 16.4 / 17.3 / 23.4 | 235 | 0.4 / 1.4 / 2.2 | 1.9 / 4.9 / 7.3 |
| snow flurry | 172 | 241 | 1.0 / 1.3 / 2.1 | 16.4 / 17.6 / 20.8 | 244 | 0.9 / 1.4 / 4.7 | 1.6 / 2.0 / 2.3 |
| rainbow glowing | 0 | 245 | 0.9 / 1.4 / 3.9 | 16.4 / 17.9 / 20.0 | 236 | 0.7 / 1.4 / 4.8 | 0.8 / 1.2 / 1.4 |
| magic glow changing | 0 | 240 | 1.0 / 1.4 / 2.8 | 16.4 / 17.3 / 19.5 | 240 | 1.4 / 1.6 / 9.5 | 1.0 / 1.3 / 1.5 |
| wash dream cycle (stage) | 0 | 236 | 0.8 / 1.1 / 1.5 | 16.5 / 17.3 / 19.6 | 244 | 0.6 / 1.4 / 4.4 | 1.4 / 1.8 / 2.2 |
| wash magic aura (target, pulse) | 0 | 246 | 0.7 / 1.5 / 3.7 | 16.5 / 17.8 / 25.3 | 244 | 1.1 / 1.4 / 1.6 | 1.5 / 2.0 / 2.2 |
| particles hearts (repeated) | 54 | 244 | 0.8 / 1.2 / 2.5 | 16.4 / 17.5 / 22.7 | 243 | 1.2 / 1.3 / 1.7 | 1.1 / 1.3 / 1.6 |
| particles figure confetti (repeated) | 26 | 238 | 0.8 / 1.2 / 2.6 | 16.4 / 17.6 / 22.7 | 241 | 1.1 / 1.3 / 9.2 | 0.9 / 1.3 / 1.6 |
| worst: strong night, winter, spooky, dream wash, storm clouds, forked lightning, downpour, figure confetti, glowing rainbow, magic glow (300 cap) | 214 | 239 | 1.0 / 1.4 / 2.1 | 16.4 / 17.9 / 28.8 | 240 | 0.4 / 1.2 / 2.6 | 2.2 / 7.0 / 9.6 |

Every case kept 60 fps on both (235–247 frames in 4 s). The grade (now with sky region, split tone, hue bands and
vignette in the one pass) costs about 0.5–1 ms raster on the simulator over the idle stage; the lightning is the
costliest single look (its full-stage flash: iPhone raster p90 4.4–6.8 ms, max 11 ms with the forked bolt), the
worst combination reaches p90 7.0 / max 9.6 ms on the iPhone and a 28.8 ms worst frame on the emulator, within the
effects spike's budget (the 59.6 ms on Android `winter` is a single slow frame: p90 16.7 ms and 246 frames in the
same case, and the heavier worst case stayed under 29 ms). Build times stay at 1–2 ms (p90). The particle budget held: the
worst case peaked at 214 of 300. No look needs an audience limit for its cost; the real phone and tablet run is the
owner's check.

### Built (plan scene-looks, 2026-12-22)
The same benchmark after plan [scene-looks](../plans/m4-lighting-looks-4-scene-looks.md), with the looks lab reading the
shipped definitions (`assets/theater/looks/`) through the part `looks`: a debug build on an own Android emulator
(Pixel 7 size, API 34, animations off, Impeller, the grade shader on), while the machine was also running the unit
test suite. The iPhone simulator run was left out: this worktree has no cached OpenCV build for the simulator, and
compiling it would have taken the disk below its 10 GB floor; the iPad run of the single plan
[tablet-effects](../plans/m4-single-tablet-effects.md) measures the built stage on a device.

| Case | Particles (peak) | Android frames | Android build | Android raster | Spike (frames, raster p90 / max) |
| --- | --- | --- | --- | --- | --- |
| idle | 0 | 241 | 1.1 / 1.8 / 2.4 | 16.5 / 17.6 / 19.5 | 236, 18.1 / 21.7 |
| night strong | 0 | 241 | 1.2 / 1.9 / 3.7 | 16.5 / 17.8 / 22.9 | 245, 17.2 / 19.3 |
| sunset | 0 | 238 | 1.2 / 1.8 / 2.5 | 16.5 / 17.7 / 22.3 | 242, 17.2 / 19.8 |
| moonlit night | 0 | 235 | 1.4 / 1.9 / 3.3 | 16.5 / 17.9 / 24.7 | 241, 17.3 / 21.1 |
| season winter | 0 | 244 | 1.1 / 1.7 / 2.8 | 16.6 / 17.8 / 20.3 | 246, 16.7 / 59.6 |
| mood spooky | 0 | 238 | 1.1 / 1.8 / 2.9 | 16.5 / 17.5 / 21.3 | 238, 1.9 / 3.0 |
| mood boring | 2 | 244 | 1.0 / 1.6 / 3.0 | 16.6 / 17.8 / 20.8 | 244, 17.3 / 20.9 |
| lightning diagonal (repeated) | 0 | 241 | 1.0 / 1.6 / 3.5 | 16.4 / 17.9 / 65.3 | 239, 17.4 / 24.9 |
| lightning forked (repeated) | 0 | 238 | 0.8 / 1.4 / 7.5 | 16.4 / 18.3 / 37.8 | 242, 18.1 / 30.5 |
| stormy | 249 | 238 | 0.9 / 1.4 / 2.3 | 16.6 / 17.6 / 21.8 | 238, 17.3 / 23.4 |
| snow flurry | 172 | 237 | 0.7 / 1.0 / 1.4 | 16.5 / 17.7 / 20.2 | 241, 17.6 / 20.8 |
| rainbow glowing | 0 | 236 | 0.6 / 1.0 / 1.6 | 16.5 / 17.7 / 19.8 | 245, 17.9 / 20.0 |
| magic glow changing | 0 | 240 | 0.7 / 1.0 / 1.6 | 16.6 / 17.8 / 20.1 | 240, 17.3 / 19.5 |
| wash dream cycle | 0 | 245 | 0.7 / 1.0 / 1.6 | 16.6 / 17.4 / 19.0 | 236, 17.3 / 19.6 |
| wash magic aura | 0 | 235 | 0.6 / 0.8 / 1.4 | 16.6 / 17.6 / 21.2 | 246, 17.8 / 25.3 |
| particles hearts (repeated) | 55 | 242 | 0.5 / 0.9 / 2.7 | 16.6 / 18.0 / 20.1 | 244, 17.5 / 22.7 |
| particles figure confetti (repeated) | 26 | 236 | 0.6 / 0.9 / 1.7 | 16.6 / 17.8 / 22.0 | 238, 17.6 / 22.7 |
| worst combination (300 cap) | 214 | 241 | 0.8 / 1.3 / 2.1 | 16.6 / 17.8 / 24.6 | 239, 17.9 / 28.8 |

The worst scene look stays within the spike's numbers (± 20 %): 241 frames in 4 s, build p90 1.3 ms (spike 1.4),
raster p90 17.8 ms (17.9), worst frame 24.6 ms (28.8). Every case kept 60 fps (235–245 frames). The one outlier is a
single 65 ms frame in the repeated diagonal lightning (p90 17.9 ms in the same case, as in the spike's 59.6 ms
`winter` frame), taken while the unit tests ran beside it; the real-device measurement belongs to tablet-effects.

### Built: lights (plan lights-and-toolkit, 2026-12-22)
The lights and the lighting steps measured on the built stage, not in the lab: the developer player's lights
benchmark (`--dart-define=STORY_PLAYER_LIGHTS_BENCH=1`, `tool/story_player/lights_bench.dart`) plays a show on the demo
meadow through the real `TheaterScreen` (its drawn sun, a lamp, an optional window, the oak cut as a moon layer, the owl
as a magic light; six scenes, the script's limit), each scene measured for 4 s after 1.5 s; a debug build on an own
Android emulator (fresh AVD, Pixel 7, API 34, animations off with the bench's motion forced on, Impeller, the grade
shader on; deleted afterwards). Frame times p50 / p90 / max (ms).

| Case | Particles (peak) | Frames | Build | Raster |
| --- | --- | --- | --- | --- |
| idle (no look) | 0 | 238 | 1.4 / 2.0 / 8.1 | 16.3 / 17.4 / 22.9 |
| sunset: drawn sun, low sun light | 0 | 243 | 1.4 / 1.9 / 3.4 | 16.3 / 17.5 / 22.2 |
| strong night: lamp, window, moon layer, stars, magic glows on every role | 0 | 233 | 1.2 / 1.7 / 2.5 | 16.4 / 17.4 / 22.7 |
| moonlit night: moonlight, focus spotlight, directed light | 0 | 241 | 1.1 / 1.6 / 2.1 | 16.4 / 18.0 / 21.9 |
| wash dream cycle, figure confetti, magic particles | 182 | 236 | 1.1 / 1.7 / 23.1 | 16.4 / 18.4 / 22.2 |
| worst: strong night, winter, spooky, storm, every step (300 cap) | 300 | 229 | 1.1 / 1.9 / 74.3 | 16.5 / 18.0 / 29.1 |

The worst case stays within the spike's raster times (± 20 %): p90 18.0 ms (spike 17.9), worst frame 29.1 ms (28.8),
229 frames in 4 s; the particle budget held at its cap of 300. Its build p90 is 1.9 ms (spike 1.4, plan 4's 1.3), a
small absolute cost of the glows' and the steps' per-frame bookkeeping; its one 74 ms build frame falls when the
storm's streams, the confetti and the smoke start together. The iPhone simulator run was left out as in plan 4 (no
cached OpenCV build for the simulator in this worktree, the disk floor); the owner's iPad run in plan
[tablet-effects](../plans/m4-single-tablet-effects.md) measures the built stage on a device.

## Written (plan writer-looks, 2026-12-22)
The app's own writer (`OpenRouterScriptAuthor` on the app's gateway, `data_collection: deny`, text only) with plan
[writer-looks](../plans/m4-lighting-looks-6-writer-looks.md): the request carries the shipped looks
(`describeLookChoices`, at most 2,400 characters), each place's lights and each figure's light and glow words (from the
lighting spike's `lights.json` for the six real photos); the answer is the writer's LLM format 2 (a story's mood look,
season, opening and closing; each scene's look and transition; the toolkit's washes and particles; the lighting steps).
Runs: one story per eval input (nine prompts; `library-frog` is too much material as before, so the library input ran
as the one-idea type `library-c-de`), each of the eight tones on the girl's room without a prompt (one screen: Decision
9), one change round, on both models of the `story` slot (Muse Ember 1.1 and Haiku 5.5, effort low). Results:
`looks/written/round-1.json` and `round-2.json`.

**Before the first round, Anthropic refused the answer's grammar** ("The compiled grammar is too large"): the first
schema had the transitions and the scene look as objects, a toolkit entry with one field per setting and `to` and
`strength` in every step and part. Probes with a one-line prompt (about 0.0004 USD each) showed any two of three cuts
enough; the format now writes a transition and a scene look as words (`"iris slow night dreamy"`, `"clear moonlitNight
soft lightOn:mimi"`), a toolkit entry as a preset and a settings text, and a together group's parts have no `to` or
`strength`. Muse accepted every version.

| Count (36 jobs a round) | Muse round 1 | Muse round 2 | Haiku round 1 | Haiku round 2 |
| --- | --- | --- | --- | --- |
| Valid after repair (repaired) | 18 of 18 (1) | 18 of 18 (0) | 18 of 18 (0) | 18 of 18 (0) |
| Scenes, with a look, with a transition | 52, 52, 52 | 50, 50, 50 | 40, 40, 40 | 41, 41, 41 |
| Opening or closing as story text (not transition words) | 26 | **0** | 6 | **0** |
| Distinct weathers / times a story | 1.72 / 1.67 | 1.56 / 1.89 | 1.28 / 1.78 | 1.33 / 1.67 |
| Stories with a season | 3 | 3 | 3 | 3 |
| Unknown look ids before / after the repair | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Glows on optional lights (by a step) / other lights / lights the place lacks | 0 / 5 / 0 | 1 / 3 / 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| Magic glows (a role or figure in a colour) | 9 | 11 | 3 | 2 |
| Directed lights, focus steps, look steps | 0, 4, 0 | 1, 0, 0 | 0, 2, 1 | 0, 1, 1 |
| Toolkit: washes, custom particles, magic particles | 0, 4, 1 | 0, 1, 2 | 0, 0, 0 | 0, 0, 0 |
| Stories naming variants | 4 | 3 | 3 | 4 |
| Scenes on the room without a prompt (8 tones) | 3 each | 3 each | 2–3 (avg 2.75) | 2–3 (avg 2.75) |
| Spend | 0.0219 | 0.0230 | 0.0477 | 0.0479 |

- **The tightening** (one, Decision 5): Muse wrote the story's first and last sentence into `opening` and `closing`
  (26 of 36 fields) once they were text; the instructions now say "the transitions from and into the dark, in
  transition words (no story text)", and round 2 had none.
- **The looks follow the tones**: boring is `cloudy` with mood `boring` and the lame variants (`clouds.plainGrey`,
  `stars.dull`, Muse also `sun.lame` and `moon.lame` in round 1); spooky is `foggy` at night or a moonlit night; sad but
  hopeful goes from `rainy` to `cloudy` to a sunset or a glowing rainbow; dreamy picks a moonlit night and a sunrise;
  exciting has a storm with `lightning.forked`. The mood look is the tone's in all 32 tone stories.
- **More scenes from one picture** (Decision 9): every story on the girl's room without a prompt has 2–3 scenes (Muse
  3 in all 16, Haiku 3 in 12 and 2 in 4); One-tap plan 8 had one scene in 6 of 11 such Haiku stories. The scenes use
  the time to change the look (two or more times of day in 30 of the 32 stories, three in 14).
- **Lights:** the models light the room's lamps a few times and its optional windows once (Muse); both leave most
  lights to glow by themselves, as the instructions allow. No glow named a light the place doesn't have.
- **The toolkit stays rare**, as asked ("most scenes none"): Muse used custom particles 5 times in two rounds and no
  wash; Haiku none. Its validity is covered by the unit tests and the looks spike's 48 answers.
- **Needs left** (counted, never blocking): Haiku names the transition colour `day` (18 times in round 2; played as
  `night`, the default) and sometimes writes a scene look with only a time (8; played with the tone's weather); both
  models still write start sizes outside 0.1–3 (57), as before this plan.
- **The change round** kept the looks and the transitions of both models' stories (the room-box prompt asks to change
  the first and the last scene, so no scene stayed untouched; the unit tests cover untouched scenes).
- **The cost estimate** (`maxCostUsd`: three sends with the full output cap) stays well above the real cost: the
  dearest send of a round cost 37 % (Haiku) and 30 % (Muse) of its estimate. The writer's longest instructions are
  8,995 characters; with them the input is at most 11,000 (was 14,000), the looks at most 2,400 (planned about 3,000).

![Muse Ember 1.1's stories, each row one story's scenes](looks/written-muse.jpg)

![Haiku 5.5's stories, each row one story's scenes](looks/written-haiku.jpg)

The pictures come from the developer player's looks lab (`LOOKS_LAB_AUTO=answers`), which plays each scene's look
(weather, time, the night's strength, season, mood look, variants, a magic glow, the light on a role) on the demo
meadow, not the stories' own pictures: the player has no stage sets, and a real drawing is not committed (K10). Rows:
boring, spooky, sad but hopeful, calm or dreamy (all on the girl's room without a prompt), and the meadow storm. Taken
on an own Android emulator (API 34, swiftshader), whose capture comes out upside down: flipped with `sips`.

Spend of the live check: **0.1393 USD** of the 0.40 cap (the key's usage 3.5701 → 3.7094 USD), the probes included.

## What the AI asked for
Since plan [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md) (ADR-0029) the writer reports
what its answer named that the app lacks (a look id, a transition, change, pace, colour or edge word, a time strength,
a wash or particle word, an action, an effect without a kind, a story mood or look); the app counts it on the device
("What the AI asked for" in the settings), and **every live check adds a table here** (`wishes.md`, written by
`test/eval/story_eval.dart`, `test/eval/one_tap_eval.dart` and the test pack tool; `test/eval/ai_wishes_report.dart`).
The tables show the words as the AI wrote them on the evals' own prompts; the app keeps a word only when it is
id-shaped and no word of the story's or the family's texts.

**Rounds 1 and 2 of [Written](#written-plan-writer-looks-2026-12-22)** (read from their `needs` with
`wishesFromNeeds`, 0 USD): round 1 (38 jobs) asked in 20 stories, almost only "transitions" that were the story's
first or last sentence (`und`, `Es`, `ein`, `Kiste`, `Zimmer` …: 379 words, 212 distinct), the case that the
tightening ended and that the app's filter drops (story words), and 3 effects without a kind (Muse). Round 2 (36 jobs):

| Kind | Word | Stories | Models |
| --- | --- | ---: | --- |
| transition | `day` | 10 | Haiku 5.5 |
| effect | (no name) | 2 | Haiku 5.5, Muse Ember 1.1 |
| transition | `sunset` | 2 | Haiku 5.5 |

**The test stories** ([below](#test-stories-on-a-device), 30 stories):

| Kind | Word | Stories | Models |
| --- | --- | ---: | --- |
| transition | `day` | 8 | Haiku 5.5 |

Read: Haiku keeps naming `day` (and once `sunset`) as a scene change's colour, where the format has `night` (dark),
`paper` and `white`; that is the writer-looks follow-up "read `day` as `paper`" (`TASKS.md`). Muse asked for nothing
the app lacks in the test stories. No unknown look id in any of the three runs.

## Test stories on a device
Plan [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md), 2026-12-22 (owner: "make sure the
stories are kept this time"). The writer-looks live check's write jobs that play on one place, written again with the
app's own writer (`WriteStory`'s `OpenRouterScriptAuthor` on the app's gateway, `data_collection: deny`, text only) on
the sample pack's drawings and stage sets, which every device has: the six one-place prompts on their sample stage sets
(the animals' party, the cat's hearts, the meadow storm, the owl's night, the princess's heart, the room's box), the
path invitation on one extra stage set (`test-set-path`: the animals, the cat and the owl as three screens), and the
room without a prompt in each of the eight tones; 15 jobs on each model of the `story` slot (Muse Ember 1.1 and Haiku
5.5, effort low). Kept in `test/fixtures/test_stories/` (30 stories,
the stage set and `runs.json` with each story's model, cost, tokens, sends and wishes; 328 KB, text only).

| Count | Muse Ember 1.1 | Haiku 5.5 |
| --- | --- | --- |
| Valid (repaired) | 15 of 15 (0) | 15 of 15 (1: the owl's night) |
| Scenes (3 / 2 / 1 scenes a story) | 42 (12 / 3 / 0) | 34 (7 / 5 / 3) |
| Needs left: start sizes outside 0.1–3 / transition colour `day` / a scene look without a weather | 46 / 0 / 0 | 31 / 18 / 5 |
| Tokens in / out | 69,642 / 45,209 | 129,794 / 55,107 |
| Spend | 0.0179 USD | 0.0405 USD |

Spend: **0.0584 USD** of the plan's 0.10 (the key's usage 3.7213 → 3.7797 USD), every request with
`data_collection: deny` (privacy violations 0). Haiku wrote one scene in 3 of 15 stories (the animals' party, the
princess's heart, the room's box: prompts on one picture), as in One-tap plan 8; on the room without a prompt it wrote
2–3 scenes, as Decision 9 of writer-looks asks.

**On a device** (Android emulator, Pixel 7 image, API 34): a profile developer build (`python3 scripts/dev_build.py
apk --mode profile -d emulator-5554`), `python3 scripts/push_test_pack.py --android emulator-5554`, Settings →
Developer → "Load test stories": "30 test stories loaded, 0 removed before; 0 can't play". They show under the
samples (`[Haiku] …`, `[Muse] …`). Played: the meadow storm (Haiku: sun, then rain and clouds, the speaker's glow) and
the room by night (Haiku "Das Geheimnis in der Kiste": the moonlit night with the moon's light on the box). A
**release** build could not be checked on the emulator: it closes at start in `flutter_onnxruntime`'s native code
(`JNI DETECTED ERROR … java_class == null` in `OrtSession.run`), most likely R8 renaming the ONNX Runtime's Java
classes, which the release build shrinks and the profile build doesn't. A store release build (`flutter build apk
--release`, no define) closes the same way, so it is not caused by the developer code (a follow-up in `TASKS.md`). The push itself goes through `/data/local/tmp` and a shell copy, since `adb push` can't
create folders below `Android/data` on this Android version.

## How to watch the looks
The developer player (`tool/story_player_main.dart`, debug-only) has a **looks lab** (the palette in the app bar, or
`--dart-define=STORY_PLAYER_LOOKS=1`): the backdrop (demo meadow, paper, the six real sheets), look (paper, crayon),
light strength, time of day, the night's strength, season, weather, mood look, "Looks" on or off (the family setting:
only the time of day stays), a variant per renderer (`auto` shows which one plays), lightning, glows on light sources,
the rainbow, optional lights, a magic glow on the owl with its hint, moonlight on the owl, reduced motion, a colour
wash preset, a particle preset ("Particles"), a piece of the backdrop as particles ("Backdrop sprite"), "Measure".

1. The six real sheets (local only, not committed): `KRITZEL_LIGHT_SHEETS=1 flutter test
   test/eval/lighting/light_tags_test.dart` writes `build/eval/lighting/`.
2. iPhone or iPad simulator: `flutter run --flavor lab -t tool/story_player_main.dart -d <simulator>
   --dart-define=STORY_PLAYER_LOOKS=1 --dart-define=LIGHTING_DIR=$PWD/build/eval/lighting`.
3. The definitions: since plan [scene-looks](../plans/m4-lighting-looks-4-scene-looks.md) the lab reads the shipped
   files (`assets/theater/looks/`) through the theater's part `looks`, as the stage does;
   `--dart-define=LOOKS_DIR=$PWD/assets/theater/looks` reads them from the disk on a simulator instead (edit, restart
   the lab). `flutter test test/features/theater/looks` checks them against the schema.
4. `--dart-define=LOOKS_LAB_AUTO=tour` with `LOOKS_SHOTS=<folder>` writes every picture of this page
   (`LOOKS_TOUR_ONLY=<prefixes>` for a part); `bench` prints the frame times; `answers` with
   `LOOKS_ANSWER=<…lab.json>` plays an AI answer scene by scene.
5. The toolkit eval: `KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/looks/toolkit_eval_test.dart`
   (`KRITZEL_EVAL_ROUND=2` for the tightened instructions; skipped without a key); the dry run
   (`toolkit_eval_dry_test.dart`) runs in CI.

### On a test phone
Since plan [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md) the written stories play in
the app itself, on their stage sets ([Test stories on a device](#test-stories-on-a-device), ADR-0029):

1. A developer build (never a store build): `python3 scripts/dev_build.py run --mode release -d <device>` (Android or
   iOS; `apk --mode release [-d <serial>]` builds and installs an APK; `ios --mode release -d <id>` installs on an
   iPhone or iPad). It adds `--dart-define=KRITZEL_DEV=true`, which shows Settings → Developer.
2. The pack: `python3 scripts/push_test_pack.py --android [<serial>]` (or `--ios-simulator <udid>`, `--ios-device
   <id>`); it builds `build/test_pack/` from the kept stories first when needed (0 USD, no key).
3. In the app: Settings → Developer → "Load test stories". They appear with the samples in the Stories tab, titled
   `[Muse] …` and `[Haiku] …`; a new pack replaces them.

**The rule:** stories written for the test pack are kept in the repository, in `test/fixtures/test_stories/` (stories,
the extra stage set, `runs.json`), committed right after the live run; `build/` only holds what can be generated
again. A live check that writes stories for the pack runs `KRITZEL_TEST_PACK=1 KRITZEL_EVAL_OPENROUTER_KEY=… flutter
test tool/test_pack/test_pack_test.dart`, which writes only the missing answers (outside the repository) within
`KRITZEL_TEST_PACK_BUDGET_USD`.

## Findings
- **K1 The night could not get darker than its colour.** The grade mixes each pixel toward the night colour (the
  drawing's darkest blue, often a mid blue), so a darkness of 0.88 still left white paper a mid blue: the first tour's
  strong night read barely darker than the lighting spike's normal one. Fixed: `nightTone` deepens the night colour
  with the strength (× 0.85 / 0.62 / 0.45). The build keeps both numbers per strength (and the floor of K14).
- **K2 A drawn sun lit a light pool at night** (the night's brightest corner stayed day-bright). Fixed in the lab: a
  sun is no pool at night, its glow × 0.45 (night) and × 0.4 (moonlit night).
- **K3 The first mood and season grades were too timid** on white paper (tints 4–14 %); doubled tint and split tone,
  stronger vignettes. White paper takes a tint and a split tone's highlight colour best, so a mood's highlights carry
  its colour (spooky green-white, dreamy pink, sad-but-hopeful warm).
- **K4 A magic glow vanished at night** under the grade (it draws below the grade). Fixed: a magic glow is a light,
  so it keeps a light pool at its figure. The build counts it among the three pools (below K12).
- **K5 The sun variants reached only the corner sun.** Fixed: a drawn sun's glow takes the variant's rays, droop and
  glow too (a drawn sun keeps its drawn shape; only its glow changes).
- **K6 The dusk light aimed at the sun's own side** on the meadow (whose drawn sun is right, while the dawn's corner
  sun is left). Fixed: the low sun's light falls on the figure farthest from it, or on the writer's `lightOn`.
- **K7 Boring with a sunny weather** shows the golden shimmer as big pale dots (only broken, not funny); the shimmer
  now follows the particle factor (halved); the writer pairs boring with `cloudy` anyway.
- **K8 The forked lightning's flash whited out the stage** (0.9 with the brightest bolt); 0.8 now. A flash stays at
  most 95 % white for every variant.
- **K9 The corner sun is small** (64 units, the lighting spike's size), so `sun.bright`, `gentle` and `lame` look
  alike there; plan 5's corner sky (finding E1 of the effects spike) sizes it.
- **K10 The lab's figures are the three demo figures** on every backdrop, mapped to an answer's roles in order: the
  pictures of the AI answers judge the looks, not the stories' own cast.
- **K11 The toolkit eval told the models the stage was 1920 wide** (it is 1600 × 900) in both rounds; no answer's
  values depended on it (speeds and reaches stayed near the presets'). Fixed for later runs.
- **K12 Three light pools are few** once a scene has a lamp, the moon, a directed light and a magic glow; the lab puts
  the magic glow's pool first. The build orders them: the focus or magic target, the directed light's landing, then
  the strongest light sources.
- **K13 Crayon:** the grades are the same in both looks (one shader pass; crayon only hatches the darkness); the new
  renderers draw crayon versions (the bolt's jagged crayon strip, the magic glow's dashed ring, the particles' crayon
  shapes); the wash has no crayon form (a colour wash is light, not a stroke). See the crayon pictures.
- **K14 A spooky strong night on a pencil sheet is the darkest stage.** Played from the AI answers (the spooky
  fence: the animals' pencil sheet, `night` strong, mood `spooky`, darkness at the cap 0.92): the depth could deepen a
  near-black night colour to black, and the spooky look's level 0.9 and vignette 0.5 darkened what was left. Guarded:
  the night colour keeps a least brightness per strength, and a grade's darkening and vignette fade with the night's
  darkness (`LookGrade.atNight`; at full darkness the level is 1 and the vignette 30 %). The stage stays very dark
  (the figures read at full size, barely in a small picture); recommended for the writer: `strong` only without a
  darkening mood, or `normal` with `spooky`.
- **K15 A drawn sun keeps glowing through snow and storm** (the snowstorm and storm answers on the demo meadow): the
  weather greys the stage but not the drawn sun's glow. Recommended for plan 5: a weather scales the sun's glow
  (the sky bodies' `sunGlow` in the weather's definition, e.g. 0.3 for snowy, rainy and stormy, 0.6 for cloudy and foggy).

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
| `weather` | `neutral` (true: nothing of the looks plays), `grade`, `nightGrade`, `fog`, `nightFog`, `shimmer`, `nightShimmer`, `glow`, `nightGlow` (factors), `sunGlow` (a factor on a drawn sun's glow, plan lights-and-toolkit: no sun glows through snow and storm), `stars` (a factor), `streams` (`rain` or `snow` for the whole scene), `clouds`, `thunder` (booleans), `variants` |
| `variant` | `renderer` (required: `lightning`, `clouds`, `rain`, `snow`, `stars`, `sun`, `moon`, `rainbow`, `glow`), `default`, `scary`, `gentle` (the id of its gentle counterpart), and the renderer's parameters under its name (`lightning`, `clouds`, `rain`, `snow`, `rainbow`, `glow`) or `bodies` (stars, sun, moon) |
| `toolkit` | `wash` or `particles`: a preset's parameters ([Parameters for format v5](#parameters-for-format-v5)) |

A **grade**: `saturation`, `contrast`, `level` (factors around 1), `tint` and `tintAmount`, `warm`, `green`, `cool`
(the saturation of the warm, green and blue hue bands), `shadows`, `highlights` and `split` (the split tone),
`vignette` and `vignetteColour`. **Sky bodies**: `sunScale`, `moonScale`, `rays`, `droop`, `moonFull`, `starCount`,
`starSize`, `twinkle`, `glow` (a factor on every body's glow, a mood's), `sunGlow` and `moonGlow` (a sun or moon
variant's own, kept apart so a moon variant never changes the sun's glow).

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
(`sceneDarkness`, `nightTone`, `LookGrade.atNight`, `lowSunAt`, `variantFor`, `scaledGlow`, `LookGrade.combine`, the ranges and the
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
| a little spooky | `spooky` | `foggy` | `none` | `night` (`normal`; `strong` with `spooky` is the darkest stage, K14) or `moonlitNight` | lightning `forked`, clouds `storm`, moon `full`, stars `soft` (scary ones; gentle for young children) |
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
