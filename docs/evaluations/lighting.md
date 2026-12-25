---
type: Evaluation
title: "Lighting: glows, the night by brightness, focus, directed light, scene weather and transitions without curtains"
description: "The lighting spike of M4 (plan lighting-spike, single plan alongside the batch 'Story writing'). The owner's lighting ideas of 2026-12-19 as prototypes in the theater's effects part and a lighting lab in the debug-only developer player, in paper and crayon: glows per light-source kind (sun, moon, star, lamp, candle, fire, window, other light) by day and night, from the box or the drawn shape; the small corner moon and sun; the night darkening lighter colours more (an image-filter shader over the scenery and the figures); weather dimming the glows and the stage; thunder and a rainbow; the focus on what a line talks about with four hints; the stage darkening around the speaker; directed coloured light; directed particles (magic, impacts, smoke); five transitions replacing the curtains with pace, colour and edge; a scene weather (neutral, sunny, clear, cloudy, foggy, rainy, snowy, stormy) grading the whole stage, with mood presets and a family setting 'Weather looks' (revision 3). The light-source tags of a scan variant measured on the six real photos with the default model and Haiku (both 4/4 in two runs, 0.0303 USD); frame times on the iPhone simulator and the Android emulator (worst combination 3.0 ms raster p50 on the simulator); the parameters format v4 must hold and the next batch's lines. No format change, nothing wired into the show."
tags: [evaluation, theater, effects, lighting, glow, shader, transitions, weather, ai-scan, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:00:00Z }
---

# Lighting: glows, the night by brightness, focus, directed light, scene weather and transitions without curtains

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: built and measured 2026-12-19 with plan [lighting-spike](../plans/m4-single-lighting-spike.md) (single plan
alongside the batch "Story writing", after its plan 2). **Owner's choices open** (see [Owner's choices](#owners-choices)):
the looks below, the light-source ground truth on the overlays, and the defaults of the transitions. Nothing here is
wired into the show; the next batch's "Lighting and light sources" builds it with format v4.

## Summary
- **Light-source tags:** a variant of the AI scan's request (in `test/eval/` only; the app's request is untouched)
  asks per figure for a light kind (`sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `other_light` or
  `none`) and whether it is drawn shining. On the six real photos, two runs each, **both the default Muse Ember 1.1
  and Haiku 5.5 marked all 4 expected light sources with the right kind in both runs**; Muse Ember called a pink
  house a window once (1 false alarm in 24 answers); the windows, the TV and nothing else were marked as optional
  lights. "Shining" is unreliable (Muse Ember 7/8, Haiku 4/8): not worth storing. Spend **0.0303 USD**.
- **Glows:** every light source glows by kind (stars tight and twinkling at 0.3 Hz, the moon brighter and a bit wider,
  the sun very wide and golden with soft rays, lamps, candles and fire warm, candles and fire breathing at 0.8 Hz,
  windows only at night), in three strengths, dimmed by weather, shifted a little by mood; a drawn sun glows stronger
  by day, a drawn moon and all stars by night. A glow around the **box** reads well on every drawing; a glow from the
  **drawn shape** (the plate cut at the box with its ink kept, or a cut-out's art) follows the shape but is faint on
  pencil line art. Recommended: the box glow, the mask glow for cut-out figures with filled colour.
- **Night by brightness:** one image-filter shader (`stage_grade.frag`) over the scenery and the figures darkens
  lighter colours more than darker ones (curve 0.7: white loses the whole darkness, black 30 % of it), keeps up to
  three light pools lit (lamps, the moon, the directed light), hatches the darkness for the crayon look, darkens the
  stage around the speaker or a focus and dims it for bad weather. The glows are drawn over it, undimmed.
- **Speaker and focus:** the speaker's spotlight darkens the whole stage around a soft ellipse on the speaker (scenery
  and other figures alike); a glow cue darkens a little so the halo shows; moving cues darken nothing; the narrator
  darkens the stage evenly a little. The focus on what a line talks about takes a figure or a stage point and one of
  four hints: `glow`, `spotlight`, `shimmer`, `pointer`.
- **More light:** directed coloured light (a soft cone from a point or a light source to a figure, with a pool where
  it lands), directed particles (a magic stream from one figure to another ending in a burst, an impact burst in a
  direction, smoke puffs rising and drifting), thunder (at most two soft flashes, a paper bolt and a short shake; no
  strobe) and a rainbow (seven paper bands or crayon strokes).
- **Transitions instead of curtains:** five kinds (`fade`, `crossFade`, `paperDissolve`, `iris`, `paperWipe`) with
  three paces (0.6, 1.1, 1.8 s), three colours (black, the drawing's night, paper) and three edges (crisp, soft,
  dreamy). Recommended defaults: the show opens with a **paper dissolve** from the drawing's night at the normal pace
  ("softly but not too slowly"), ends with a slow **fade** to it, and scenes change with a **fade through dark**.
- **Scene weather** (revision 3): `neutral` (no weather), `sunny` (brighter, warmer, more colour and contrast, a
  golden shimmer), `clear`, `cloudy` (greyer), `foggy` (a drifting paper fog), `rainy`, `snowy`, `stormy`, each a
  grade of the whole stage and its glows; defaults per story mood and per tone; a family setting "Weather looks: off"
  removes the tints and keeps rain and snow (owner, 2026-12-19).
- **Cost:** the worst combination (300 particles, the foggy night grade with fog, mask glows, the speaker's shade,
  the directed light, rain, snow, magic, smoke and a rainbow) 3.0 ms raster p50 on the iPhone simulator; on the
  Android emulator 222 of 240 frames in 4 s (debug builds); see [Cost](#cost).

## Light-source tags
**Method** (plan Decision 2). Ground truth `test/fixtures/drawings/real/lights.json` (separate from `expected.json`
on purpose): 4 expected light sources (the sun with rays on the meadow, the pale sun of the enclosures, the ceiling
lamp with a lit bulb and the bedside lamp with yellow rays in the girl's room) and 7 optional judgement calls (the
owl sheet's black spider or star, the stars drawn on two princesses' dresses, the girl's two windows, the TV and the
orange thing in her hand). The overlays for the owner to confirm: meadow,
enclosures, girl's room,
owl, princesses,
cat.

The variant (`test/eval/lighting/light_tags.dart`) is the app's scan request with two more fields per figure after
the box (`light` from the fixed list or `none`, and `shining`), and one sentence asking that every drawn sun, moon,
star, lamp, candle or fire be a figure of its own, even a small one. It runs through the app's gateway and client
(`data_collection: deny`, only the straightened paper, the kid-safe preamble), with the key from the environment only
(`light_tags_eval_test.dart`, skipped in CI); the answers are under lighting/raw/. A mark counts on an
expected light source when its box's centre lies inside the source's box (grown by 2 % of the sheet) or the boxes
overlap with an IoU of at least 0.3; `flutter test test/eval/lighting/light_tags_test.dart` scores the recorded
answers.

| Model | Run | Hits (right kind) | Wrong kind | Missed | False alarms | Optional marked | Shining right | Valid answers | Cost (USD) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Muse Ember 1.1 `minimal` (default) | 1 | 4/4 | 0 | 0 | 1 | 2 | 4/4 | 6/6 | 0.0045 |
| Muse Ember 1.1 `minimal` (default) | 2 | 4/4 | 0 | 0 | 0 | 3 | 3/4 | 6/6 | 0.0041 |
| Haiku 5.5 `medium` | 1 | 4/4 | 0 | 0 | 0 | 3 | 2/4 | 6/6 | 0.0116 |
| Haiku 5.5 `medium` | 2 | 4/4 | 0 | 0 | 0 | 2 | 2/4 | 6/6 | 0.0102 |

- **Kinds:** every hit had the right kind (2 suns, 2 lamps per run). Both models marked both windows as `window` in
  every run, Muse Ember the TV as `other_light` once and Haiku once; the false alarm was Muse Ember's "rosa Haus" as a
  window (run 1). No hearts, no stars on dresses, nothing on the cat or the owl sheet.
- **Shining:** Haiku called the ceiling lamp not shining (its lit bulb is a small yellow dot) and the pale sun shining
  in both runs; Muse Ember the pale sun shining in run 2. Not reliable enough to steer a glow; the kind and the
  time of day are enough.
- **Spend:** 0.0160 + 0.0143 = **0.0303 USD** of the 0.20 USD cap (per-call costs from the provider). The key's usage
  rose from 0.0503 to 0.4526 USD during the run, almost all of it from the spikes running in parallel.

**Recommendation for the scan** (next batch): a new fixed tag category **`light`** for figures, with the words above
(`other_light` as the catch-all), set by the scan and editable by the family like any tag (so a family can mark a
drawn candle the scan missed, or unmark a window); no `shining`. It lives in `resources`' `TagSet` (a new category:
the tag set's stored form and the scan format go to their next versions, old records read as "no light" and a rescan
fills it). The stage needs, per drawing, the boxes of the light sources that stay on the plate (the scan record's
findings with a `light` tag that were not cut out), and per figure its `light` tag: both reach the theater through
`TheaterImages` (a `lights(DrawingRef)` and the light kind on `FigureImage`), **not** through the script. A
separate field on the finding was the alternative; a tag wins because the family can correct it in the place they
already correct tags, and because search and filters ("everything that glows") come for free.

## Looks
All looks are drawn in code (no images, no third-party art), in `lib/features/theater/effects/` (pure rules in
`domain/light_rules.dart`, the components in `presentation/`), and none is wired into the stage. Screenshots: the
lighting lab on the iPhone simulator (iPhone 18 Pro, debug build), the stage only, with the demo meadow, paper or the
six real sheets and three demo figures (fox, owl, hedgehog); normal strength, cheerful mood, curve 0.7 unless named.
The real sheets' pictures are derivatives of the owner's photos (allowed by the owner, 2026-12-19).

### 1 Glows per light-source kind
![Demo meadow: day paper, day crayon; night paper, night crayon; night with the glow from the drawn shape, night strong](lighting/glows-meadow.jpg)
*(picture removed: Girl's room (real sheet): day, night paper, night crayon, the drawn shape, soft and strong at night)*
*(picture removed: Family on the meadow (real sheet): day paper and crayon, night paper and from the drawn shape)*

- **Paper:** a soft coloured halo over the paper (it shows by day) and light added in its middle (it shows at night);
  the sun has twelve soft rays, a star a four-point sparkle, candles and fire breathe (0.8 Hz), stars twinkle
  (0.3 Hz). **Crayon:** a softer halo under short diagonal crayon strokes that stay near the source. Reach (share of
  the source's size beyond it): sun 1.7, lamp and fire 1.6, moon 1.2, candle and other light 1.2, window 0.9, star 0.6;
  × 0.7 + 0.5 · strength.
- **Day and night** (`glowFor`): by day the sun × 1.35, moon × 0.45, stars × 0.35, lamps × 0.6, windows off; at night
  the moon and stars × 1.4, lamps, candles and fire × 1.35, windows × 1.3, the sun × 0.35. The drawn sun on the girl's
  wall is gone at night, the lamps carry the room.
- **Box or drawn shape** (Decision 3): the glow from the drawn shape (the plate cut at the box, ink kept: pixels
  clearly darker or more colourful than paper, blurred and drawn three times) follows a filled shape well (the demo
  sun) but is faint around pencil line art (the girl's lamps, the family's sun). **Recommended:** v4 needs only the
  box (from the scan's finding) for light sources on the plate and the figure id for cut-outs; the theater draws the box
  glow, and the mask glow for cut-out figures whose art is mostly filled colour (a measure the theater can take once).

### 2 The corner moon and sun
![Corner sun by day, corner moon and stars by night on paper](lighting/corner-sky.jpg)

A small paper (or crayon) sun in the top-left corner by day and a moon in the top-right one at night, each 64 units
with its own glow, only when the drawing has none marked (`cornerSky`); 3–7 stars at night by strength, fewer with
clouds or fog. When a drawn light source sits in the top-right corner the moon takes the other one (finding E1 of the
effects spike).

### 3 The night by brightness
*(picture removed: Night curve 0 (today's flat multiply), 0.7 and 1 on the demo meadow, the girl's room and the enclosures; bottom row crayon at 0.7)*

`nightFactor(L, d) = 1 − d · ((1 − c) + c · L)`: with the curve c = 0 every colour loses the same share (the effects
spike's multiply, the left column), at c = 1 black keeps its value. Paper and sky (light) take the whole darkness at
any curve; the figures' oranges and browns and the drawings' pencil lines keep more of themselves at 0.7 and 1, so the
night stays readable. 0.7 and 1 differ little; **0.7 recommended** (dark colours still darken a bit, so the night is
one picture). The crayon look hatches the darkness (the effects spike's strokes, now in the same pass).

### 4 Weather dimming
The scene weather replaced the plain weather dimming of the first tour; see [Scene weather and mood
looks](#scene-weather-and-mood-looks). The glows dim by weather (rain × 0.55, storm × 0.45), the stage with it.

### 5 Thunder and the rainbow
![Rainbow paper and crayon; thunder paper and crayon (the bolt during the first flash)](lighting/thunder-rainbow.jpg)

Thunder: at most two soft white flashes (0.14 s each, 0.38 s apart; no strobe), a paper or crayon zigzag bolt in the
sky during the first, the stage shaking sideways for 0.5 s; reduced motion: one weak flash, no shake. The rainbow:
seven paper bands with a shadow, or seven crayon strokes, fading in over 2 s behind the figures.

### 6 Focus
![Focus hints on the hedgehog: glow, spotlight, shimmer, pointer; a glow on the drawn sun](lighting/focus.jpg)

Four hints, each on a figure, a stage point or a light source: `glow` (a warm halo behind the target, pulsing gently),
`spotlight` (the stage darkens around it like the speaker cue, with a faint rim), `shimmer` (paper stars circling it,
twinkling), `pointer` (a paper arrow bobbing above it). A focus lasts for one line.

### 7 The speaker darkening the whole stage
![Speaker cue spotlight normal and strong, spotlight at night on the fox; glow normal and strong; the narrator](lighting/speaker.jpg)

The spotlight cue darkens scenery and figures outside a soft ellipse around the speaker (0.25 + 0.4 · strength); light
sources outside the speaker's light darken with the stage (a bright sun would otherwise steal the speaker's place); the
glow cue darkens a little (0.1 + 0.25 · strength) and puts a halo **behind** the speaker (over it, the halo washed out
its colours); motion cues darken nothing; the narrator darkens the whole stage evenly a little (0.1 + 0.15 ·
strength), so a narrated line reads as "everyone listens". The light moves to the next speaker in 0.35 s.

### 8 Directed coloured light
![Directed light by day and at night, paper and crayon; a pink light at night](lighting/directed-light.jpg)

A soft cone from a point or a light source to a figure, with a pool where it lands and a bright spot at the origin,
swaying a little; the paper look is a soft gradient, the crayon look hatched strokes. It also lights a pool in the
night grade. By day it is faint (light on light paper); at night it carries a scene.

### 9 Directed particles
![Magic paper and crayon; impact paper and crayon; smoke paper and crayon](lighting/particles.jpg)

`magic`: a stream of small paper stars and dots along a curve from one figure to another, ending in a burst;
`impact`: a burst of paper scraps, dots and stars within ±40° of a direction, with drag and gravity, and a pale star
flash where it hits; `smoke`: grey paper cloud puffs rising, growing and fading. All from the shared `ParticleBudget`
(150 per effect, 300 per stage); reduced motion: a few still cut-outs.

### 10 Transitions instead of curtains
![Half way through: fade, cross-fade, paper dissolve, iris, paper wipe](lighting/transitions.jpg)

One shader (`stage_transition.frag`) covers the stage with one colour, shaped by the kind: `fade` (even), `paperDissolve`
(the dark breaks up like soaked paper drying, three octaves of paper-fibre noise), `iris` (a soft circle with a torn
edge, from the stage's middle or a point), `paperWipe` (a frayed torn edge pulled across); `crossFade` fades the old
scene out over the new one. Each with pace (`quick` 0.6 s, `normal` 1.1 s, `slow` 1.8 s for the whole change),
colour (`black`, `night`: the drawing's darkest colour, darkened; `paper`) and edge (`crisp`, `soft`, `dreamy`).
Recommended defaults (the owner's "softly but not too slowly"): the show opens with a paper dissolve from the night
colour at the normal pace (1.1 s), ends with a slow fade (1.8 s) that stays dark, and scenes change with a fade
through the night colour (1.1 s, the new scene swapped in at the darkest point). The motion is easier to judge than a
still: the lab's "Start", "Next scene" and "End" play each one.

### 11 Scene weather and moods
![Scene weather by day on the demo meadow: neutral, clear, sunny, cloudy, foggy, rainy, snowy, stormy](lighting/weather.jpg)
![More weather: sunny, cloudy and foggy in crayon; at night clear, cloudy, foggy, rainy; weather looks off: foggy, rainy](lighting/weather-more.jpg)
*(picture removed: On a real sheet: clear, sunny, cloudy, foggy)*
![Mood presets: cheerful (sunny), exciting (clear, strong), calm (clear, soft), spooky-but-kind (foggy)](lighting/moods.jpg)

See [Scene weather and mood looks](#scene-weather-and-mood-looks) for the values.

## Scene weather and mood looks
Added with revision 3 (owner, 2026-12-19: "Every scene should probably have a weather: cloude turns everything a bit
gray, foggy create some gray fog effect if possible, sunny add light, brightness, golden shimmer and mor color depth").
`effects/domain/scene_weather.dart` (pure) gives each scene weather an `AirLook`; the grade shader applies its
saturation, contrast and tint to the scenery and the figures together (`stage_grade.frag`, one pass with the night;
a colour matrix where shader filters are missing), and two new components add what a grade can't: `PaperFog` (three
wide fog bands drawn once, drifting slowly and wrapping, plus a thin veil in front of the figures; torn tissue paper
or long grey crayon strokes) and `GoldenShimmer` (36 warm motes rising through a sunny day, twinkling; soft dots
with a glint, or tiny crayon crosses). The falling weather is the effects spike's (rain, snow, cut-out clouds).

| Scene weather | By day | At night (the night grade darkens) | Glows | Plays |
| --- | --- | --- | --- | --- |
| `neutral` ("No weather" / "Kein Wetter") | unchanged, not even the mood's colour shift | unchanged | × 1.0 | – |
| `sunny` | saturation 1.18, contrast 1.08, brightness 1.04, golden tint 10 %, golden shimmer | a clear night with more stars (× 1.6), no shimmer | × 1.0 (the sun's own day rule makes it shine) | – |
| `clear` (fair weather) | only the mood's small colour shift | the same | × 1.0 | – |
| `cloudy` | saturation 0.72, contrast 0.94, brightness 0.93, cool grey tint 10 % | grey tint, most stars hidden (× 0.3) | × 0.75 | cut-out clouds |
| `foggy` | saturation 0.7, contrast 0.85, pale grey tint, fog 0.6 | blue-grey tint, fog 0.45, few stars (× 0.2) | × 0.7 | the fog layers |
| `rainy` | saturation 0.7, brightness 0.86, blue-grey tint 12 % | no stars | × 0.55 | rain |
| `snowy` | saturation 0.8, brightness 0.98, cool tint 12 % | few stars | × 0.7 | snow |
| `stormy` | saturation 0.6, brightness 0.74, dark grey tint 16 % | brightness 0.9, no stars | × 0.45 | rain and thunder |

`neutral` came from the owner (2026-12-19: "a weather type which does not change anything … an option for users who
don't want to have to many effects … by default the ai should not set it unless it has a good reason"): the writer
picks it only with a reason (a scene that must look exactly as drawn, e.g. a family's photo-like drawing), never as
its default. For families who want fewer effects, a **stage setting "Weather looks: automatic / off"** (the theater's
stage settings, beside the speaker cue and reduced motion). **Decided by the owner** (2026-12-19: "only the tints,
rain and snow stay."): off removes the weather's tints (sunny gold and brightness, cloudy grey, the fog layer, the
golden shimmer, the glows' weather dimming) and plays the look of `neutral`; rain, snow and thunder still play, as
story events the lines may talk about ("it starts to rain"); reduced motion is the setting that calms them. In the lab
(`airFor(…, looks: false)`, the switch "Weather looks") the rain still brings the effects spike's own grey rain sky
(its `StageTint`); with the setting off the build drops that tint too and keeps only the drops (finding L9).

The mood shifts every weather a little (cheerful × 1.04 and exciting × 1.06 saturation, calm × 0.96,
spooky-but-kind × 0.9 and a quarter more fog). The **mood presets** (`moodLook`) are what the theater uses when a
scene has no weather (a migrated v3 story) and what the writer starts from:

| Story mood (`EffectMood`) | Default weather | Glow strength | Particles | Transition pace |
| --- | --- | --- | --- | --- |
| cheerful | `sunny` | normal | × 1.0 | normal |
| exciting | `clear` | strong | × 1.3 | quick |
| calm | `clear` | soft | × 0.7 | slow |
| spooky-but-kind | `foggy` | normal | × 0.8 | slow |

The tones of the story modifiers spike map to a story mood (funny → cheerful, exciting → exciting, calm, a little sad
but hopeful, serious, dreamy → calm, a little spooky → spooky-but-kind; "unbearably boring" is coming); because four
tones share `calm`, the writer gets a **default weather per tone** in its instructions and may change it per scene:

| Tone | Default weather | Notes for the writer |
| --- | --- | --- |
| funny | `sunny` | slapstick (a genre) likes impacts and smoke puffs |
| exciting | `clear` | a storm for the climax scene, sun after it |
| calm (bedtime) | `clear` | the last scene at night with soft glows |
| a little spooky | `foggy` | fog at night; the moon and lamps glow through it |
| a little sad but hopeful | `cloudy` | rain where it is sad, `sunny` (and a rainbow) in the last scene |
| serious | `clear` | `cloudy` where it is heavy |
| dreamy | `foggy` | a thin fog by day, soft glows, `dreamy` transition edges |
| unbearably boring | `cloudy` | grey all through, soft glows, few particles: the joke is that nothing shines |

## Cost
Measured with the lab's benchmark (`--dart-define=LIGHTING_LAB_AUTO=bench`), as the effects spike did (Decision 9):
each look alone on the demo meadow at normal strength, and the worst combination, 4 s after 1.5 s to settle, one-shots
replayed while measured; frame build and raster times from Flutter's `FrameTiming` (p50 / p90 / max, ms); frames in
4 s (60 fps = 240). Debug builds (emulators and simulators run no profile builds); the grade shader ran on both
(Impeller). As in the effects spike, the Android emulator's raster time sits at its display sync, so there the frame
count and the worst frames are the reading, and on the simulator the difference to the idle stage.

| Case | Particles (peak) | Android frames | Android build | Android raster | iPhone frames | iPhone build | iPhone raster |
| --- | --- | --- | --- | --- | --- | --- | --- |
| idle | 0 | 238 | 1.3 / 2.0 / 4.2 | 16.5 / 17.7 / 28.6 | 238 | 1.1 / 1.3 / 4.1 | 0.9 / 1.0 / 1.4 |
| glows day (sun, corner sky) | 0 | 239 | 1.1 / 1.8 / 3.3 | 16.5 / 17.8 / 25.1 | 237 | 1.0 / 1.2 / 5.3 | 0.9 / 1.0 / 5.4 |
| night flat (curve 0) + glows + corner moon and stars | 0 | 232 | 1.2 / 2.1 / 5.4 | 16.1 / 17.9 / 43.2 | 237 | 1.1 / 1.3 / 1.9 | 1.0 / 1.1 / 1.8 |
| night by brightness (shader grade) + glows | 0 | 239 | 1.4 / 2.1 / 3.5 | 1.9 / 16.9 / 22.7 | 237 | 1.0 / 1.2 / 3.6 | 0.9 / 1.1 / 1.4 |
| night crayon (hatched grade, crayon glows) | 0 | 237 | 1.6 / 2.4 / 4.7 | 16.4 / 18.3 / 35.6 | 238 | 0.9 / 1.0 / 5.8 | 1.0 / 1.1 / 1.8 |
| mask glow (night) | 0 | 235 | 1.6 / 2.5 / 4.6 | 16.5 / 17.8 / 20.3 | 245 | 0.5 / 1.0 / 2.7 | 1.8 / 2.4 / 3.0 |
| speaker spotlight | 0 | 235 | 1.3 / 2.0 / 3.8 | 16.6 / 18.0 / 23.4 | 243 | 0.7 / 0.9 / 5.9 | 0.9 / 1.0 / 11.3 |
| directed light (night) | 0 | 221 | 1.7 / 3.8 / 17.5 | 16.5 / 19.5 / 60.9 | 245 | 1.0 / 1.1 / 3.8 | 1.5 / 1.7 / 2.2 |
| magic stream (repeated) | 123 | 222 | 1.7 / 3.4 / 10.1 | 16.2 / 20.3 / 56.1 | 243 | 0.8 / 1.1 / 4.1 | 0.9 / 1.1 / 1.5 |
| impact (repeated) | 30 | 239 | 1.5 / 2.7 / 4.6 | 16.3 / 18.6 / 54.4 | 240 | 0.7 / 1.5 / 4.2 | 0.9 / 1.1 / 1.5 |
| smoke (repeated) | 27 | 232 | 1.6 / 2.9 / 5.6 | 15.8 / 19.5 / 36.2 | 238 | 0.7 / 0.8 / 1.1 | 0.9 / 1.0 / 1.6 |
| stormy (rain, thunder, grade) | 178 | 243 | 1.7 / 2.7 / 6.6 | 16.2 / 17.9 / 35.9 | 243 | 0.9 / 1.7 / 3.9 | 1.5 / 2.3 / 3.3 |
| sunny (grade + golden shimmer) | 0 | 241 | 1.4 / 2.0 / 4.3 | 2.8 / 17.4 / 33.9 | 243 | 0.8 / 0.8 / 1.0 | 1.0 / 1.1 / 1.5 |
| foggy (grade + fog layers + clouds) | 0 | 236 | 1.5 / 2.5 / 18.8 | 2.2 / 16.0 / 23.4 | 244 | 0.7 / 0.8 / 1.8 | 1.0 / 1.1 / 1.4 |
| rainbow | 0 | 237 | 1.4 / 2.3 / 13.8 | 16.5 / 18.9 / 46.4 | 237 | 0.6 / 0.8 / 1.5 | 0.9 / 1.0 / 1.5 |
| transition paper dissolve (repeated) | 0 | 241 | 1.4 / 2.5 / 12.1 | 16.5 / 18.5 / 40.8 | 238 | 0.7 / 0.8 / 5.1 | 1.0 / 1.2 / 5.5 |
| transition iris (repeated) | 0 | 199 | 1.9 / 5.1 / 16.0 | 15.7 / 25.3 / 77.0 | 245 | 0.7 / 0.8 / 5.5 | 1.1 / 1.2 / 3.5 |
| **worst**: crayon night, foggy grade and fog, mask glows, speaker spotlight, directed light, rain, snow, magic, smoke, rainbow (300 cap) | 300 | 222 | 2.4 / 4.0 / 10.8 | 16.2 / 21.8 / 46.6 | 238 | 0.6 / 0.7 / 2.6 | 3.0 / 3.3 / 4.9 |

- **iPhone simulator** (iPhone 18 Pro, Xcode 27.3, Apple-silicon Mac): idle 0.9 ms raster (p50); the night grade adds
  almost nothing (the shader is one pass over the stage); the heaviest single looks are the glow from the drawn shape
  (1.8 ms: blurred images) and the directed light (1.5 ms, a blurred cone); the stormy scene 1.5 ms; the worst
  combination with 300 particles, the foggy grade, mask glows, the speaker's shade and the directed light 3.0 ms p50,
  3.3 ms p90, 4.9 ms worst frame: far inside a 16.7 ms frame. The first measurement found the rainbow at 93 ms raster
  (the paper bands' crayon strokes and blurred shadows replayed from a picture every frame); drawn once into an image
  it costs nothing (0.9 ms).
- **Android emulator** (Pixel 7 image, arm64, host GPU): raster at the frame sync (about 16.5 ms p50) in nearly every
  case, full 60 fps in most; the worst combination kept 222 of 240 frames (worst frame 47 ms), the iris transition 199
  (its worst frame 77 ms, the first frame of each replay, when the shader's layer is set up), the directed light and
  the magic stream about 220. Build times 1.1–2.4 ms p50 everywhere. A real older tablet stays open (TASKS.md,
  effects follow-ups).
- **Particles:** the directed effects stay small (magic 120, impact 30, smoke 27 at their peak); the stormy scene's
  rain 178; the worst case held exactly 300.
- **Why it is cheap:** the night, the shade, the pools and the weather's colour are one shader pass; glows, fog bands,
  the crayon glow, the rainbow and the corner bodies are images drawn once; particles draw in one `drawRawAtlas` per
  field.
- **AI spend:** 0.0303 USD for the light-source tags (two runs, two models, six photos), of the 0.20 USD cap; nothing
  for the rest.

## How to watch the lighting
The developer player (`tool/story_player_main.dart`, debug-only, outside `lib/`) has a **lighting lab** (the bulb in
the app bar, or `--dart-define=STORY_PLAYER_LIGHTING=1`): the backdrop (demo meadow, paper, the six real sheets), time
(day, neutral, night), look (paper, crayon), strength, mood, the night's curve, weather, glows on or off, the glow from
the drawn shape, the corner sky, the rainbow, reduced motion, the speaker (a figure or the narrator) with its cue, the
focus (a figure or the first light source) with its hint, the directed light (target and colour), the particles
(magic, impact, smoke), thunder, and the transitions (kind, pace, colour, edge; "Start", "Next scene", "End").

1. The six real sheets (local only, not committed): `KRITZEL_LIGHT_SHEETS=1 flutter test
   test/eval/lighting/light_tags_test.dart` writes `build/eval/lighting/` (the straightened sheets and `lights.json`).
2. iPhone or iPad simulator: `flutter run --flavor lab -t tool/story_player_main.dart -d <simulator>
   --dart-define=STORY_PLAYER_LIGHTING=1 --dart-define=LIGHTING_DIR=$PWD/build/eval/lighting`. Without the folder the
   lab has the demo meadow and paper.
3. `--dart-define=LIGHTING_LAB_AUTO=tour` (with `LIGHTING_SHOTS=<folder>`) writes every picture of this page;
   `bench` prints the frame times; `motion` plays the transitions and the moving looks for a screen recording.

## Findings
- **L1 The crayon glow was too busy.** The first crayon glow (140 radial strokes over the whole reach) read as
  confetti around the sun; now a soft halo carries the reach and fewer, shorter diagonal strokes stay near the source.
  Fixed in the spike.
- **L2 The mask glow is faint on pencil line art** (few ink pixels to grow from): box glow for plate light sources,
  the mask glow only for filled cut-outs (Decision 3, see look 1).
- **L3 Glows over the grade stay bright under the speaker's shade** unless they darken with it: `shadedGlow` darkens
  every light source outside the speaker's (or focus's) light. Fixed in the spike; the build keeps the rule.
- **L4 A halo over the speaker washes out its colours** (plus blend over the figure): the speaker's and the focus's
  glow go behind the figure. Fixed in the spike.
- **L5 The impact's flash showed a blank paper scrap** (the first shape in the atlas was the scrap): a star now. Fixed.
- **L6 The paper wipe streaked** (edge noise along y only): frayed with paper fibres in both directions. Fixed.
- **L7 A letterboxed real sheet** (portrait photos) leaves the stage's side bands outside the grade: the lab now lays
  the stage's paper under the drawing so night and weather tint the bands too; the stage must do the same.
- **L8 Fog at night is faint**: the back fog is darkened by the night grade with everything else, the front veil is
  thin; enough for "a little spooky", a denser night fog is a tuning step of the build.
- **L9 "Weather looks: off" and the rain's own sky**: the effects spike's rain plays a grey sky tint of its own
  (`StageTint`); with the setting off (only the tints go, the owner) the build plays the rain without it.
- **L10 Shader filters only on Impeller**: the grade and the transitions are image-filter shaders
  (`ImageFilter.shader`); the widget tests (and any Skia fallback) take the flat multiply with a colour matrix for the
  weather and an alpha fade for the transitions. Both platforms run Impeller in the simulator and the emulator.
- **L11 "Shining" is not worth asking** (see the tags): the kind and the time of day decide the glow.

## Parameters for format v4
Format v4 (the next batch's "Lighting and light sources") holds the writer's choices; everything the theater can
work out from the drawing, the time of day and the weather stays out of the format. Steps and fields, with the
effects spike's conventions (strength `soft` 0.3, `normal` 0.6, `strong` 0.9; the four `EffectMood`s; the story's
look `paper` or `crayon`, picked by the writer per story, a setting overrides it):

| Field or step | Values | Default | Rules |
| --- | --- | --- | --- |
| Story `opening` | a transition (below) | `paperDissolve`, `normal`, `night`, `soft` | the show fades in from the cover colour; no `crossFade` |
| Story `closing` | a transition | `fade`, `slow`, `night` | the show ends dark and stays dark until the player leaves |
| Scene `transition` (replaces `Curtain`; `Cut` and `Pan` stay) | `fade`, `crossFade`, `paperDissolve`, `iris` (with an optional stage point), `paperWipe` (with a direction) | `fade`, `normal`, `night` | `crossFade` only between scenes; pace `quick` 0.6 s, `normal` 1.1 s, `slow` 1.8 s (the whole change); colour `black`, `night` (the drawing's darkest colour, darkened), `paper`; edge `crisp`, `soft`, `dreamy`; migration: a v3 `Curtain` reads as `fade`, `normal`, `night`; a v3 `Fade` keeps its colour `paper` and the nearest pace |
| Scene `weather` (revision 3: "every scene has a weather") | `neutral` (only with a reason), `sunny`, `clear`, `cloudy`, `foggy`, `rainy`, `snowy`, `stormy` | from the story mood (`moodLook`); the writer's default per tone | required in v4 (the writer always sets it); the v3 → v4 migration sets it from the scene's lasting stage effects (rain → `rainy`, snow → `snowy`, clouds → `cloudy`) or else the story mood; `rainy`, `snowy` and `stormy` play their rain or snow for the whole scene, so the separate `rain` and `snow` steps stay for a change within a scene; the time of day stays the `night` and `day` effects; the family setting "Weather looks: off" (a stage setting, not in the format; owner, 2026-12-19: "only the tints, rain and snow stay.") removes the tints (and the fog layer and shimmer) and keeps rain, snow and thunder |
| Step `glow` | target: a role, or a light source of the scene's drawing by kind (`sun`, `moon`, …); strength | `normal` | lasting until its end step, a new glow on the same target or the scene's end; a role's glow is its light kind's (or warm `other_light`) |
| Step `focus` | target: a role, a stage point or a light source by kind; hint `glow`, `spotlight`, `shimmer`, `pointer`; strength | `glow`, `normal` | lasts for the next line (or until its end step); one focus at a time; `spotlight` darkens the stage around the target like the speaker cue |
| Step `light` (directed) | from: a role, a stage point or a light source by kind; to: a role; colour `warm`, `pink`, `blue`, `green` (the four the lab tries; a few more are cheap); strength | `warm`, `normal` | lasting until its end step or the scene's end; a new one replaces it; it lights a pool where it lands |
| Step `particles` | `magic` (from a role or point to a role or point), `impact` (at a role or point, toward a direction), `smoke` (at a role or point); strength | `normal` | one-shot; from the shared `ParticleBudget` (150 per effect, 300 per stage) |
| Stage effect `thunder` (new kind) | strength | `normal` | one-shot: at most two soft flashes (0.14 s, 0.38 s apart), a paper bolt, a short shake (0.5 s; none with reduced motion); dims the glows and the stage like the worst weather while it lasts |
| Stage effect `rainbow` (new kind) | strength | `normal` | lasting like a light: until its end step, a replacement (`night` ends it) or the scene's end |

Without a format field (the theater's own rules, in `light_rules.dart`):
- The glow of every marked light source by kind, time of day (`night` and `day` stage effects; neutral without
  either), weather and the story's mood; windows only at night; stars twinkle, candles and fire breathe.
- The corner moon and sun: a moon at night, a sun by day, only when none is drawn; a few stars at night; the other
  corner when a drawn light source sits in the first.
- The night by brightness (curve 0.7) with up to three light pools (lamps, the moon, the directed light), the crayon
  hatching in the crayon look.
- Weather: clouds 0.75 / 0.92, snow 0.7 / 0.95, rain 0.55 / 0.85, thunder 0.45 / 0.75 (glows / stage); the dimmest
  playing weather wins.
- The speaker cue (stage setting): spotlight darkens 0.25 + 0.4 · strength around the speaker, glow 0.1 + 0.25 ·
  strength with a halo behind the speaker, motion cues none, the narrator 0.1 + 0.15 · strength evenly; the cue
  setting gains no new choice, its darkening reaches the whole stage (scenery and the glows outside the speaker's
  light included).

## Owner's choices
1. **Light-source ground truth:** confirm (or correct) the 4 expected and 7 optional light sources on the overlays
   (`lighting/truth-*.jpg`; green = expected, orange = optional): are the windows, the TV and the orange thing in the
   girl's hand light sources? the owl sheet's black spider or star? the princesses' dress stars?
2. **Where the mark lives:** a fixed tag category `light` with the eight words (recommended), or a field of the
   scan's finding.
3. **Looks per item, paper and crayon** (both stay, the writer picks per story; owner 2026-12-19): anything to change
   in the glows, the corner sky, the night, the focus hints (the four and their names), the speaker darkening, the
   directed light, the particles, thunder, the rainbow, the weather and the transitions? Watch the motion in the lab.
4. **Glow shape:** the box glow everywhere and the mask glow only for filled cut-outs (recommended), or the mask glow
   wherever there is a shape.
5. **Night curve 0.7** (recommended) or 1.
6. **Transitions:** the five kinds and the defaults (open with a paper dissolve from the night colour at 1.1 s, end
   with a slow fade, scenes through a fade), and whether the writer may pick per scene (recommended) or only per story.
7. **Scene weather:** the seven weathers plus `neutral`, the values in the table, the mood presets and the default
   weather per tone (including "unbearably boring" → grey all through).

## Light and glow tags in the app
Plan [glow-tags](../plans/m4-lighting-looks-2-glow-tags.md), Decision 7, 2026-12-22. The app's own requests (no
variant): the scan at format 3 (`light` and `glow` words in each figure's tags, the `LIGHTS:` paragraph asking for
every drawn sun, moon and star as a figure of its own with the role `fixed`) on the six real photos, two runs, and
"Ask the AI again" (the assessment at format 2) on four figures, all with the `vision` slot's default model (Muse Ember
1.1, `minimal`), through the app's gateway and client (`data_collection: deny`, only the straightened paper; for the
assessment the figure's box cut from the straightened sheet, the paper around it left as it is, where the app sends
the sprite on white). Answers under lighting/raw/app-run-1/, `app-run-2/` and
`app-assess/`; `flutter test test/eval/lighting/glow_tags_test.dart` scores them with the spike's rules
(`light_tags.dart`) on the kinds the app answers. `lights.json` gained one optional entry: the rainbow over the cloud
on the meadow sheet (a light since this plan; optional because the spike's kinds have no rainbow).

| Run | Answers | Expected lights, right kind | Wrong kind | Missed | False alarms | Drawn suns as own figures (role `fixed`) | Sky bodies marked (`fixed`) | Optional sources marked (with `optional`) | Rainbow / magic marks |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6/6 valid | 4 of 4 | 0 | 0 | 1 | 2 (2) | 2 (2) | 2 (2): the TV, the rainbow | 1 / 0 |
| 2 | 6/6 valid | 4 of 4 | 0 | 0 | 1 | 2 (2) | 2 (2) | 1 (1): the rainbow | 1 / 0 |

- **Kinds:** both suns and both lamps found with the right kind in both runs; both suns are figures of their own with
  the role `fixed`. The meadow's rainbow over the cloud is `light:rainbow` with `glow: optional, changing` in both
  runs. The one false alarm per run is the enclosure sheet's small pink house as `window` with `optional` (a house
  with a window can glow at night; the spike's variant called it a window too). Nothing on the cat, the owl or the
  princesses.
- **Glow words:** the suns `golden` (once with `warm`, once `white` and `warm`), the lamps `warm` (in run 2 with
  `optional`), the TV `optional` and `green`. In run 2 the TV had `glow` words but no `light` word, so it is no
  light (Decision 1); the family sees the glow row and can clear it or pick a light.
- **Windows:** the girl's two windows with curtains read as "pictures on the wall" in both runs, so they got no light
  words (the spike's variant, which listed "window" right after the box, marked them in every run). Reported, not
  forced: the family can mark them (`light: window`, `glow: optional`); a sentence about windows in the request is a
  follow-up in `TASKS.md`.
- **Ask the AI again** (four figures): the meadow's sun `light: sun`, `glow: golden`; the ceiling lamp `light: lamp`,
  `glow: warm`; the left window (cut as a box with its curtains) seen as "a house with curtains", no light words; the
  cat none. 3 of 4 as expected; the window is the same reading as in the scan.
- **Cost:** 0.0077 USD by the per-call costs (12 scans 0.0071, 4 assessments 0.0006), of the 0.10 USD cap; the eval
  key's usage rose from 3.5624 to 3.5680 USD (0.0056, read right after the run; the per-call sum is the upper of the
  two figures).
