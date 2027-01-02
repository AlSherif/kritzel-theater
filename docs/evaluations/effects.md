---
type: Evaluation
title: "Stage and figure effects in the paper and crayon style"
description: The effects spike of M4 (plan effects-spike). An inventory of every effect request and stage wish in the story spike's 184 answers (171 effect steps, 141 wishes), clustered by kind, target, strength and timing; Flame prototypes for eight stage kinds (sparkle, night, day, lamp light, rain, wind, clouds, snow) and eleven figure effects, built from procedurally drawn paper cut-outs, crayon strokes, tints and one fragment shader, coloured from the drawing's main colours and paced by a mood; an effects lab and a story overlay in the debug-only developer player; frame times on the Android emulator and the iPhone simulator, and since plan tablet-effects "Measure all" over every lab with reference numbers from the iPad simulator and the Android tablet emulator (the owner's real iPad pending, Android on a real older device a gap); the recommended looks and the parameter list the M4 script format change must hold. No AI spend, no format change.
tags: [evaluation, theater, effects, flame, particles, shader, style, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T09:00:00Z }
---

# Stage and figure effects in the paper and crayon style
Status: built and measured 2026-12-19 with plan [effects-spike](../plans/m4-story-foundations-3-effects-spike.md)
(batch "Story foundations", 3/5). **Merged with the recommended looks and parameters** (owner, 2026-12-18, question 6:
watching is non-blocking); the owner's later choices of look change only presentation code, never the parameters.
Plan 4 ([script-format-change](../plans/m4-story-foundations-4-script-format-change.md)) put the effect steps into
the format and wired these components into the stage (2026-12-19). **Current state (2026-12-23):** what plays today
and what is wanted is listed in the [effects catalog](../effects-catalog.md). Since
[effects-round-2](../plans/m4-single-effects-round-2.md) (2026-12-24, format v6,
[ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)) the kinds below are open ids
(`magic:sparkle`, `weather:rain`, `transition:day-to-night`, `figure:bow` …) played from `effects.json`; the
components measured here are its renderers.

## Summary
- **What the stories asked for** (all 184 answers of the story spike): 171 `effect` steps (121 on the stage, 50 on a
  figure) and 141 stage wishes. Sparkle leads by far (62 stage, 34 on a figure), then night (21 steps, 26 wishes), day
  and warm light (40 and 33 wishes), rain (17 + 17), clouds, wind and snow; the figure effects asked for were bow (11),
  stretch (3), shake and fall over (1 each). Strength words are mostly soft ("soft", "gentle", "sanft": 53; "warm": 41;
  "little": 33; "bright", "extra": 29). Effects come at a scene's start (58) or end (71) more than in its middle (42).
- **Looks:** every kind has a working prototype in two styles: **paper** (cut-outs with a crayon edge and a soft
  shadow, moving in steps of 1/12 s like a stop-motion puppet show; lights as flat tints with paper cut-outs) and
  **crayon** (crayon strokes moving smoothly with a wobble; night and lamp light hatched by a fragment shader).
  Recommended default: **paper** for every kind, crayon kept as a style a story may choose later (story modifiers).
- **Colours** come from the scene drawing's main colours (`drawings`' own measurement) by one rule per kind, with a
  crayon fallback palette for paper scenes; **mood** (calm, cheerful, exciting, spooky-but-kind) sets speed, easing,
  overshoot and darkness.
- **Cost:** no effect, and not the worst combination at the 300-particle cap, moved the frame times measurably above
  the idle stage on either the Android emulator or the iPhone simulator (see [Cost](#cost)). Caps: 150 particles per
  effect, 300 in total.
- **For the format change:** a `StageEffectStep` and a `StageEffectEnd`, a `FigureEffectStep` (with a `rest` kind to
  get up again), their fields and rules below ([Parameters for the format change](#parameters-for-the-format-change)).

## Inventory
`test/eval/story_effects_inventory.dart` reads every committed answer (`docs/evaluations/story-generation/raw/`, the
repaired answer where there is one), every `effect` step (who, text, scene, place in the scene, rough start from the
scene start, what it plays together with) and every non-empty `stageWish`, and maps them to kinds: every effect text
by a hand-checked table (all 30 distinct texts), the wishes by German and English keyword rules with hand-checked
overrides for the 17 the keywords got wrong (a drawn rainbow cloud, evening light that is warm light and not night,
hearts that float away: a step, not an effect). It writes effects/inventory.json (text only,
from committed answers); `flutter test test/eval/story_effects_inventory_test.dart` checks that file is current and
reproduces the story evaluation's counts. *(Removed 2026-12-23: the answers were written on the real children's
drawings, so the inventory, which quotes them, and the overrides' quoted texts left the repository with them (plan
[replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); the counts below stay as the record.)*

**The evaluation's counts reproduce** (flow c, 120 stories: sparkle 44, light 16, weather 16, other 2, figure 19,
wishes 65). Counted by target as written, two sparkles move from the stage to a figure (42 and 21): their role was over
the spike mapping's 4-role cap, so the mapping counted them as stage effects.

| Stage effect steps (121) | Count | Figure effect steps (50) | Count | Stage wishes (141, several kinds each) | Count |
| --- | --- | --- | --- | --- | --- |
| sparkle | 62 | sparkle (around the figure) | 34 | day, sun | 40 |
| night ("night falls", "lamp goes dark") | 21 | bow | 11 | light (warm, soft, golden, lamp) | 33 |
| rain | 17 | stretch (and "wacht auf") | 3 | sparkle, glow | 29 |
| wind | 10 | shake | 1 | night, dim, stars | 26 |
| day ("sun comes back", "rain stops") | 5 | fall over | 1 | clouds, grey sky | 17 |
| snow | 3 | | | rain | 17 |
| clouds | 3 | | | rainbow | 12 |
| thunder | 2 | | | props (pennants, a picnic blanket) | 10 |
| a shaking stage | 1 | | | snow | 9 |
| | | | | wind | 7 |
| | | | | motion (hearts float away) | 6 |
| | | | | thunder | 2 |
| | | | | other | 2 |

- **By language:** German stories asked for weather (rain 17, wind 9, clouds) and day light; English ones for night
  (12 steps, 18 wishes) and snow; sparkle in both.
- **By model:** Muse Ember 1.1 `low` (27 stage, 21 figure, 58 wishes) and Haiku 5.5 `low` (29, 3, 51) asked most;
  Gemini 3.8 Flash put most effects on figures (12).
- **Together:** 23 effect steps play together with another step: with another effect (13, e.g. rain with wind), a
  bounce (4), a line (3), a spin, a wiggle or a move.
- **Strength:** soft 53, warm 41, little 33, strong 29 (stage wishes and texts together): the stories want gentle
  effects; intensity should default low and go up only when asked.
- **Timing:** starts 39, again (comes back) 19, then 19, stops 17, slowly 10, at the end 5, keeps 4: lights and weather
  are changes that last ("night falls", "rain starts" … "rain stops"), sparkles are moments.
- **Unmapped:** thunder (2 steps, 2 wishes), rainbow (12 wishes), props the drawing should show (10), figures that
  should move (6: steps), a shaking stage (1: every figure shakes together).

## Looks
All looks are drawn in code (no images, no third-party art), in `lib/features/theater/presentation/effects/`. The
screenshots are from the effects lab on the iPhone simulator (iPhone 18 Pro, debug build) with the demo meadow and the
demo fox (no family drawing), intensity 0.8, cheerful, colours from the drawing, each caught mid-effect.

### Stage kinds
| Kind | Paper (recommended) | Crayon | Layer |
| --- | --- | --- | --- |
| sparkle | a burst of star and dot cut-outs that twinkle, turn and drift up, 2.4 s ![](effects/sparkle-paper.jpg) | outlined stars and asterisks ![](effects/sparkle-crayon.jpg) | over everything; around a figure when aimed at one ![](effects/sparkle-on-figure.jpg) |
| night | the stage multiplied toward the drawing's darkest blue, a paper moon rising into the sky and a few slowly twinkling paper stars ![](effects/night-paper.jpg) | the darkness hatched in crayon by the `paper_light.frag` shader ![](effects/night-crayon.jpg) | tint over everything; moon and stars behind the figures |
| light (lamp, spot) | the night's darkness with a soft pool of warm light around a point (default upper middle) and a warm glow in it ![](effects/light-paper.jpg) | the hatched darkness with the same pool ![](effects/light-crayon.jpg) | over everything |
| day | a soft warm wash (screen) and a paper sun with rays turning slowly; it lifts a night that fades out under it ![](effects/day-paper.jpg) | a crayon sun ![](effects/day-crayon.jpg) | wash over everything; sun behind the figures |
| rain | paper drops falling slanted, a third smaller and paler behind the figures, and a grey sky wash ![](effects/rain-paper.jpg) | crayon dashes ![](effects/rain-crayon.jpg) | 1/3 behind, 2/3 in front |
| wind | leaves and paper scraps tumbling across in the wind's direction ![](effects/wind-paper.jpg) | crayon swooshes and leaves ![](effects/wind-crayon.jpg) | over everything |
| clouds | big paper clouds drifting slowly across the top, a light grey wash ![](effects/clouds-paper.jpg) | scribbled clouds ![](effects/clouds-crayon.jpg) | behind the figures |
| snow | paper flakes swaying down, a cool wash ![](effects/snow-paper.jpg) | crayon asterisks ![](effects/snow-crayon.jpg) | 1/3 behind, 2/3 in front |

### Figure effects
Every figure effect moves a `FigureEffectLayer` between the figure's foot point and its art, so it turns and scales
about the feet (a spin about the middle); amplitude from the intensity, easing and overshoot from the mood. One look
each (transforms only; bending waits for the M6 mesh).

| Effect | Motion | Ends |
| --- | --- | --- |
| bow | leans forward up to 26° about the feet, holds, comes back ![](effects/figure-bow.jpg) | at rest |
| stretch | taller and thinner (volume kept), springs back ![](effects/figure-stretch.jpg) | at rest |
| squash | pressed flat fast, held, pops back with a spring ![](effects/figure-squash.jpg) | at rest |
| tilt | leans to a side up to 16° ![](effects/figure-tilt.jpg) | keeps the pose |
| shake | quick sideways jitter that dies down ![](effects/figure-shake.jpg) | at rest |
| wobble | jelly-like rocking and squishing ![](effects/figure-wobble.jpg) | at rest |
| hop | crouch, jump (12 % of the stage height), land with a squash ![](effects/figure-hop.jpg) | at rest |
| fall over | a tall figure tips about the foot edge onto its side; a wide one (an animal from the side) rolls onto its back; a small bounce ![](effects/figure-fallOver.jpg) | keeps the pose |
| grow, shrink | to 1.5× or 0.6× with an overshoot ![](effects/figure-grow.jpg) ![](effects/figure-shrink.jpg) | keeps the size |
| spin | one turn about the middle (exists as `SpinStep`) ![](effects/figure-spin.jpg) | at rest |

### Colours and mood
- **Colours** (`effect_palette.dart`, pure Dart): from the drawing's main colours as `drawings` measures them
  (`MeasuredDrawing.colours`; the bundle builder and the lab call the same `measureDrawingSync` /
  `measureDrawingInBackground`):
  sparkle in the lightest strong colour of the drawing plus gold and cream; night toward the drawing's darkest blue
  (else a crayon night blue) with a cream moon; day in its warmest yellow or orange (else sun yellow); lamp light with
  the night's colour around a warm glow; rain in its blue (else crayon blue) and crayon grey; wind leaves in its strong
  colours (else autumn leaves); clouds white and grey toward its blue; snow white and ice blue. A paper scene gets the
  fallback colours. Only the colours' order matters (the shares are not used), so the port plan 4 adds can return
  ARGB values.
- **Mood** (`EffectMood`): calm (speed 0.7, smooth), cheerful (1.0, light overshoot), exciting (1.4, overshoot 0.2),
  spooky-but-kind (0.8, 25 % darker colours and night, no fast flicker: stars twinkle at 0.3 Hz at most). The moods
  are open for the story modifiers spike. The night in each mood:

  | calm | cheerful | exciting | spooky but kind |
  | --- | --- | --- | --- |
  | ![](effects/night-mood-calm.jpg) | ![](effects/night-mood-cheerful.jpg) | ![](effects/night-mood-exciting.jpg) | ![](effects/night-mood-spookyButKind.jpg) |

- **Reduced motion:** falling and flying particles become at most 8 still cut-outs that only fade
  ![](effects/snow-reduced-motion.jpg); lights fade without the moon rising; figure one-shots (bow, stretch, squash,
  shake, wobble, hop, spin) don't move; lasting poses (tilt, fall over, grow, shrink) are taken in 0.2 s without
  overshoot.

## Cost
Measured with the lab's own benchmark (`--dart-define=EFFECTS_LAB_AUTO=bench`): each effect alone at intensity 1, and
the worst combinations, 4 s after 1 s to settle, one-shots replayed while measured; frame build and raster times from
Flutter's `FrameTiming` (p50 / p90 / max, ms). Debug builds (emulators and simulators run no profile builds), so build
times include debug overhead; on both hosts the raster time follows the host's display sync, so the useful reading is
the difference to the idle stage, not the absolute value.

| Case | Particles (peak) | Android emulator build | Android raster | iPhone sim build | iPhone raster |
| --- | --- | --- | --- | --- | --- |
| idle | 0 | 0.8 / 1.6 / 2.7 | 16.4 / 17.4 / 23.1 | 1.1 / 1.3 / 2.0 | 0.7 / 0.9 / 1.1 |
| sparkle paper | 133 | 0.9 / 1.8 / 4.0 | 16.4 / 17.5 / 27.6 | 0.9 / 1.2 / 4.3 | 0.7 / 0.9 / 1.4 |
| sparkle crayon | 135 | 1.0 / 1.8 / 4.3 | 16.5 / 17.8 / 20.1 | 1.1 / 1.2 / 2.7 | 0.7 / 1.0 / 1.6 |
| rain paper | 227 | 0.9 / 1.6 / 2.7 | 16.4 / 17.8 / 20.6 | 1.1 / 1.3 / 1.6 | 1.3 / 1.7 / 2.2 |
| rain crayon | 228 | 0.9 / 1.7 / 2.5 | 16.6 / 17.7 / 18.8 | 0.9 / 1.3 / 2.5 | 1.3 / 1.8 / 2.4 |
| snow paper | 172 | 0.9 / 1.5 / 2.3 | 16.6 / 17.8 / 110.6 | 1.0 / 1.2 / 2.0 | 1.4 / 1.8 / 2.7 |
| snow crayon | 177 | 0.8 / 1.3 / 2.7 | 16.5 / 17.8 / 21.4 | 1.0 / 1.2 / 1.9 | 1.5 / 1.8 / 2.4 |
| wind paper | 36 | 0.8 / 1.4 / 3.0 | 16.5 / 18.2 / 21.5 | 0.7 / 0.9 / 1.6 | 0.7 / 0.9 / 1.3 |
| wind crayon | 36 | 0.8 / 1.4 / 2.7 | 16.6 / 18.0 / 20.9 | 0.8 / 0.9 / 1.2 | 0.7 / 1.0 / 1.4 |
| clouds paper | 4 | 0.7 / 1.2 / 4.0 | 16.6 / 17.9 / 22.8 | 0.8 / 0.9 / 1.4 | 1.4 / 1.6 / 2.1 |
| clouds crayon | 4 | 0.7 / 1.1 / 2.1 | 16.5 / 18.0 / 20.8 | 0.6 / 0.9 / 1.7 | 1.4 / 1.6 / 1.9 |
| night paper | 0 | 0.7 / 1.2 / 2.6 | 16.5 / 18.4 / 21.3 | 0.8 / 0.9 / 1.5 | 1.4 / 1.7 / 2.3 |
| night crayon | 0 | 0.7 / 1.3 / 3.0 | 16.5 / 17.6 / 20.6 | 0.8 / 0.9 / 3.5 | 1.5 / 1.7 / 2.0 |
| light paper | 0 | 0.7 / 1.1 / 2.8 | 16.6 / 17.6 / 19.8 | 0.7 / 0.9 / 1.2 | 1.7 / 2.0 / 2.7 |
| light crayon | 0 | 0.7 / 1.1 / 2.2 | 16.6 / 17.7 / 22.5 | 0.8 / 0.9 / 2.1 | 1.8 / 2.1 / 2.3 |
| day paper | 0 | 0.7 / 1.2 / 2.5 | 1.8 / 2.3 / 4.1 | 0.6 / 0.9 / 5.5 | 1.4 / 1.7 / 3.8 |
| day crayon | 0 | 0.7 / 1.1 / 2.2 | 16.4 / 17.7 / 20.2 | 0.6 / 0.8 / 1.3 | 1.4 / 1.6 / 2.1 |
| worst: rain + night + hop | 227 | 0.7 / 1.1 / 2.6 | 16.5 / 17.6 / 20.5 | 0.8 / 1.0 / 3.3 | 1.9 / 2.1 / 2.7 |
| worst shader: rain + night (shader) + hop | 226 | 0.7 / 1.2 / 2.6 | 16.6 / 17.9 / 20.5 | 0.9 / 1.0 / 2.0 | 1.9 / 2.2 / 2.6 |
| cap: rain + snow + wind + clouds + sparkle + lamp (shader) + hop | 300 | 0.7 / 1.2 / 2.2 | 16.6 / 17.8 / 24.4 | 0.4 / 0.6 / 3.8 | 2.1 / 2.6 / 8.3 |

- **iPhone simulator** (iPhone 18 Pro, Xcode 27.3, on an Apple-silicon Mac): the raster time is the useful number;
  idle 0.7 ms (p50), the heaviest single effect (lamp light) 1.7 ms, the cap case with every kind at once, 300
  particles and the shader 2.1 ms p50, 2.6 ms p90, 8.3 ms worst frame: far inside a 16.7 ms frame. The shader adds
  about 0.1 ms over the flat tint.
- **Android emulator** (Pixel 7 image, arm64, host GPU): raster times sit at the emulator's frame sync (16.4–16.6 ms
  p50 in every case, the idle stage included; one run of "day paper" ran unsynced at 1.8 ms), so they show no
  difference between effects; build times are the same for every case (0.7–1.0 ms p50). One 110 ms frame in
  "snow paper" is a one-off (the atlas build and a garbage collection; it did not repeat in "snow crayon" or the cap
  case).

- **Particles:** a stream keeps its count steady (at intensity 1: rain about 140 in front and 90 smaller drops behind
  the figures, snow about 110 and 65, wind 36, clouds 4–5; a sparkle burst 70 plus twinkling stars); each field stays
  under 150, and the cap case held exactly 300.
- **Why it is cheap:** each particle field draws in one `drawRawAtlas` call from one atlas image of cut-outs built once
  (`Picture.toImageSync`), the paper style rebuilds its transforms only 12 times a second, and the lights are a single
  rectangle each (the lamp adds one layer).
- **Budget kept:** 150 particles per effect, 300 in total ([ParticleBudget]); plan 4 keeps them. A real older tablet is
  still unmeasured (no device was connected); "Measure all" and its reference numbers are in "On a tablet" below.

## On a tablet
Plan [tablet-effects](../plans/m4-single-tablet-effects.md), 2026-12-22, after the batch "Lighting & looks". **Measure
all** in the developer player (the gauge in the app bar, or `--dart-define=KRITZEL_LAB=bench-all`) runs every benchmark
in turn on the demo meadow with the demo figures: the effects lab (20 cases), the lighting lab (18), the looks lab (18)
and the lights on the built stage (6 scenes of a format v5 show through the real `TheaterScreen`); about eight minutes.
Each case settles, then is measured for 4 s; build and raster times from Flutter's `FrameTiming` (p50 / p90 / max, ms);
"over" counts the frames whose build or raster took longer than 16.7 ms (the 60 Hz budget; the two run in parallel, so
either one alone makes a frame late). The summary (device, OS, build mode, screen, one Markdown row per case, the cases
whose build or raster p90 is over 16.7 ms, a lab that failed or was closed) shows on screen with a copy button and is
printed as one `EFFECTS_BENCH summary` block. Landscape is held for the whole run; going back on a lab's page stops it.
The labs' own `bench` modes and their log lines are unchanged. The developer player now runs in profile builds too
(only release builds refuse it); it still lives outside `lib/`.

### The owner's iPad: pending
Not measured yet: the iPad was not connected during the session (2026-12-22, `xcrun devicectl list devices` listed only
simulators and the owner's iPhone). The iPhone was not used either: the developer player then had the app's bundle id,
so it would have replaced the owner's installed test build there. Since 2026-12-25 it is the developer lab with its own
bundle id (`app.kritzeltheater.kritzelTheater.lab`, "Kritzel Lab"; see "How to watch the effects") and installs beside
the app. The owner's steps:
1. Connect the iPad to this Mac by cable, unlock it and tap "Trust"; if iOS asks, switch on Developer Mode (Settings →
   Privacy & Security → Developer Mode) and restart.
2. Check that `xcrun devicectl list devices` lists the iPad as `available (paired)` and `flutter devices` shows its id.
3. Signing is already set (automatic, with the team in `ios/Runner.xcodeproj`); if the run says the device is not
   registered, or the lab's bundle id has no profile yet, open `ios/Runner.xcworkspace` in Xcode, pick the scheme Lab →
   Runner → Signing & Capabilities and let Xcode register it.
4. In the checkout, on power, iPad unlocked and left alone for about ten minutes (one line):
   `flutter run --profile --flavor lab -t tool/story_player_main.dart --dart-define=KRITZEL_LAB=bench-all --dart-define=BENCH_DEVICE="<iPad model and year>" -d <iPad id>`
5. When the iPad shows "Done", tap the copy icon and paste the summary into a message (or copy the terminal's
   `EFFECTS_BENCH` block). The next session adds it here and a `TASKS.md` line (a lighter variant for slow devices) for
   every case under "Build or raster p90 over 16.7 ms".
6. The lab ("Kritzel Lab") stays installed beside Kritzel-Theater; the app and its data are untouched.

### Reference: the iPad simulator and the Android tablet emulator
Debug builds (neither runs profile builds), so build times include debug overhead; both run on this Mac's GPU, so
neither says what a slower device can play. **Reference only.**
- **iPad simulator** (iPad Air 11-inch (M4), iOS 27.2, Xcode 27.3, Apple-silicon Mac; 1640 × 2360 px at 2.0, 60 Hz; the
  simulator stayed in portrait, the stage letterboxes): raster p50 0.4–4.9 ms, p90 at most 9.0 ms (the lights' worst
  case), so no case is over budget; 6 of 14,939 frames over 16.7 ms: two in "night paper" (raster max 24.8 ms, a
  one-off), one in the lights' wash and confetti scene (build 18.5 ms) and three in the lights' worst case (build max
  69.8 ms as its particle atlases build). The heaviest rasters: lightning (forked p90 7.1 ms, max 12.5), the looks' and
  the lights' worst combinations (p90 7.1 and 9.0 ms), the lights at night (p90 4.5–4.9 ms). These are the cases to
  watch on the iPad.
- **Android tablet emulator** (Pixel Tablet image, `sdk_gphone64_arm64`, Android 14, 2560 × 1600 px at 2.0, 60 Hz, host
  GPU): the raster time sits at the emulator's frame sync (16.5–16.7 ms p50 in nearly every case, the idle stage
  included; p90 17.1–19.6 ms), so every case reads as over budget and about 40 % of the frames as late: an emulator
  artefact, not a cost of the effects (as in "Cost" above). Build times 0.4–1.2 ms p50; single long frames in the
  lights' worst case (raster 166 ms, build 72 ms) and two looks cases (300.8 ms in the looks' idle at the lab's start,
  122 ms in "stormy"): first frames and atlas builds.

### Android on a real older device: a gap
There is no older Android tablet to measure on. The emulator runs on this Mac's GPU and paces itself to its own frame
sync, so it says nothing about a slow GPU. Recorded as a line before the beta in `TASKS.md` ("measure on an older
Android tablet when one is available", with the same "Measure all").

| Lab | Case | iPad sim build | iPad sim raster | over | Android emu build | Android emu raster | over |
| --- | --- | --- | --- | --- | --- | --- | --- |
| effects | idle | 0.2 / 0.9 / 1.0 | 0.5 / 0.7 / 1.3 | 0 | 0.8 / 1.3 / 2.6 | 16.5 / 17.2 / 20.4 | 87 |
| effects | sparkle paper | 0.2 / 0.3 / 1.1 | 0.4 / 0.6 / 0.9 | 0 | 0.8 / 1.3 / 3.2 | 16.5 / 17.3 / 19.2 | 86 |
| effects | sparkle crayon | 0.2 / 0.4 / 1.0 | 0.6 / 0.7 / 2.0 | 0 | 0.7 / 1.1 / 1.6 | 16.5 / 17.1 / 18.7 | 81 |
| effects | rain paper | 0.3 / 0.4 / 0.9 | 1.2 / 1.5 / 1.7 | 0 | 0.7 / 1.2 / 2.0 | 16.5 / 17.3 / 19.6 | 89 |
| effects | rain crayon | 0.2 / 0.4 / 1.4 | 1.1 / 1.4 / 1.8 | 0 | 0.7 / 1.1 / 1.9 | 16.5 / 17.3 / 20.6 | 87 |
| effects | snow paper | 0.2 / 0.3 / 0.9 | 1.2 / 1.4 / 1.8 | 0 | 0.6 / 1.0 / 1.6 | 16.5 / 17.1 / 17.9 | 86 |
| effects | snow crayon | 0.2 / 0.6 / 1.2 | 1.2 / 1.4 / 2.2 | 0 | 0.6 / 0.9 / 2.1 | 16.6 / 17.1 / 18.4 | 92 |
| effects | wind paper | 0.2 / 0.4 / 1.3 | 0.5 / 0.7 / 1.1 | 0 | 0.6 / 0.9 / 1.9 | 16.5 / 17.3 / 18.6 | 82 |
| effects | wind crayon | 0.2 / 0.6 / 1.2 | 0.6 / 0.7 / 1.1 | 0 | 0.6 / 0.9 / 1.7 | 16.5 / 17.3 / 20.3 | 80 |
| effects | clouds paper | 0.2 / 0.5 / 1.1 | 1.1 / 1.3 / 1.8 | 0 | 0.6 / 0.9 / 2.1 | 16.6 / 17.3 / 40.9 | 82 |
| effects | clouds crayon | 0.1 / 0.3 / 0.7 | 1.0 / 1.4 / 1.7 | 0 | 0.4 / 0.7 / 1.1 | 16.5 / 18.5 / 21.2 | 103 |
| effects | night paper | 0.2 / 0.7 / 1.3 | 1.1 / 1.5 / 24.8 | 2 | 0.4 / 0.7 / 1.3 | 16.5 / 18.4 / 21.9 | 104 |
| effects | night crayon | 0.4 / 0.6 / 1.7 | 1.3 / 1.7 / 2.5 | 0 | 0.4 / 0.7 / 1.1 | 16.6 / 18.4 / 21.0 | 102 |
| effects | light paper | 0.3 / 0.4 / 0.8 | 1.5 / 2.0 / 2.8 | 0 | 0.4 / 0.7 / 2.0 | 16.6 / 18.2 / 20.8 | 106 |
| effects | light crayon | 0.3 / 0.4 / 0.6 | 1.7 / 2.1 / 2.6 | 0 | 0.4 / 0.7 / 1.1 | 16.6 / 18.2 / 24.2 | 104 |
| effects | day paper | 0.3 / 0.5 / 0.7 | 1.3 / 1.6 / 2.3 | 0 | 0.4 / 0.6 / 1.5 | 16.6 / 18.8 / 26.3 | 111 |
| effects | day crayon | 0.3 / 0.5 / 0.6 | 1.1 / 1.3 / 1.4 | 0 | 0.5 / 0.9 / 3.2 | 16.4 / 18.8 / 38.8 | 92 |
| effects | worst: rain + night + hop | 0.4 / 0.6 / 1.4 | 1.6 / 2.1 / 2.7 | 0 | 0.5 / 0.7 / 1.1 | 16.6 / 18.5 / 21.3 | 108 |
| effects | worst shader: rain + night (shader) + hop | 0.4 / 0.6 / 1.0 | 1.5 / 2.0 / 2.5 | 0 | 0.6 / 1.1 / 2.4 | 16.6 / 17.9 / 21.4 | 110 |
| effects | cap: rain + snow + wind + clouds + sparkle + lamp (shader) + hop | 0.4 / 0.6 / 0.8 | 2.6 / 3.0 / 3.9 | 0 | 0.6 / 1.0 / 6.6 | 16.5 / 18.2 / 28.1 | 104 |
| lighting | idle | 0.4 / 0.6 / 4.7 | 0.9 / 1.1 / 1.8 | 0 | 0.7 / 1.3 / 1.9 | 16.6 / 19.1 / 21.6 | 101 |
| lighting | glows day (sun, corner sky) | 0.4 / 0.7 / 3.9 | 0.9 / 1.1 / 1.5 | 0 | 0.6 / 1.2 / 1.9 | 16.5 / 18.8 / 22.3 | 106 |
| lighting | night flat (curve 0) + glows + corner moon and stars | 0.6 / 0.8 / 5.6 | 1.0 / 1.2 / 1.6 | 0 | 0.7 / 1.3 / 1.9 | 16.5 / 18.7 / 21.0 | 104 |
| lighting | night by brightness (shader grade) + glows | 0.5 / 0.8 / 1.5 | 0.9 / 1.2 / 1.7 | 0 | 0.7 / 1.4 / 2.8 | 16.6 / 18.9 / 26.2 | 106 |
| lighting | night crayon (hatched grade, crayon glows) | 0.3 / 0.6 / 5.3 | 0.6 / 1.1 / 1.3 | 0 | 0.6 / 0.9 / 1.6 | 16.6 / 19.6 / 24.0 | 107 |
| lighting | mask glow (night) | 0.3 / 0.5 / 0.8 | 2.1 / 2.6 / 3.0 | 0 | 0.6 / 1.1 / 3.4 | 16.6 / 19.0 / 35.3 | 110 |
| lighting | speaker spotlight | 0.4 / 0.5 / 1.0 | 0.9 / 1.0 / 1.3 | 0 | 0.6 / 1.1 / 1.6 | 16.6 / 18.8 / 21.4 | 102 |
| lighting | directed light (night) | 0.5 / 0.9 / 5.3 | 1.5 / 1.9 / 4.1 | 0 | 0.7 / 1.3 / 3.1 | 16.5 / 18.3 / 21.1 | 104 |
| lighting | magic stream (repeated) | 0.4 / 0.7 / 1.4 | 0.8 / 1.0 / 1.6 | 0 | 0.6 / 1.2 / 2.0 | 16.5 / 19.3 / 23.0 | 110 |
| lighting | impact (repeated) | 0.5 / 0.7 / 1.4 | 0.9 / 1.1 / 4.2 | 0 | 0.6 / 1.1 / 2.5 | 16.5 / 18.2 / 22.2 | 99 |
| lighting | smoke (repeated) | 0.3 / 0.5 / 0.8 | 0.9 / 1.1 / 1.4 | 0 | 0.7 / 1.1 / 1.9 | 16.6 / 18.4 / 22.6 | 105 |
| lighting | stormy (rain, thunder, grade) | 0.5 / 0.7 / 0.9 | 1.6 / 2.1 / 4.0 | 0 | 0.6 / 1.2 / 2.6 | 16.6 / 18.2 / 61.6 | 104 |
| lighting | sunny (grade + golden shimmer) | 0.5 / 0.7 / 5.8 | 1.0 / 1.3 / 1.6 | 0 | 0.6 / 1.1 / 1.6 | 16.5 / 18.3 / 20.6 | 94 |
| lighting | foggy (grade + fog layers + clouds) | 0.4 / 0.5 / 4.8 | 0.9 / 1.1 / 2.3 | 0 | 0.6 / 1.2 / 2.4 | 16.5 / 18.5 / 26.8 | 102 |
| lighting | rainbow | 0.3 / 0.5 / 2.9 | 0.9 / 1.1 / 1.6 | 0 | 0.6 / 1.0 / 1.9 | 16.5 / 18.1 / 21.6 | 86 |
| lighting | transition paper dissolve (repeated) | 0.4 / 0.6 / 2.0 | 1.0 / 1.3 / 1.8 | 0 | 0.5 / 0.8 / 1.5 | 16.5 / 19.0 / 21.3 | 98 |
| lighting | transition iris (repeated) | 0.4 / 0.6 / 1.1 | 1.0 / 1.2 / 1.8 | 0 | 0.5 / 0.8 / 1.5 | 16.4 / 19.0 / 22.0 | 101 |
| lighting | worst: crayon night foggy grade + fog + mask glows + speaker + directed light + rain + snow + magic + smoke + rainbow, 300 cap | 0.6 / 0.8 / 2.4 | 3.3 / 3.8 / 4.6 | 0 | 0.7 / 1.3 / 1.8 | 16.5 / 17.6 / 26.1 | 88 |
| looks | idle | 0.3 / 0.5 / 1.3 | 0.7 / 0.9 / 1.4 | 0 | 0.9 / 2.3 / 6.7 | 15.0 / 19.1 / 300.8 | 60 |
| looks | night strong (grade, corner moon, glows) | 0.4 / 0.6 / 1.1 | 0.9 / 1.2 / 1.6 | 0 | 0.6 / 1.1 / 1.7 | 16.4 / 18.5 / 20.9 | 95 |
| looks | sunset (sky grade, low sun, directed light) | 0.4 / 0.6 / 5.7 | 1.5 / 1.9 / 3.1 | 0 | 0.5 / 0.7 / 1.1 | 16.6 / 18.7 / 21.4 | 101 |
| looks | moonlit night (full moon, moonlight) | 0.5 / 0.6 / 5.8 | 1.6 / 2.0 / 2.7 | 0 | 0.6 / 0.9 / 2.7 | 16.6 / 18.5 / 23.8 | 107 |
| looks | season winter (hue bands, split tone) | 0.3 / 0.5 / 5.8 | 0.9 / 1.2 / 1.8 | 0 | 0.5 / 0.9 / 1.8 | 16.5 / 18.6 / 22.2 | 101 |
| looks | mood spooky (vignette, split tone) | 0.4 / 0.5 / 1.7 | 0.9 / 1.1 / 1.5 | 0 | 0.5 / 0.9 / 2.2 | 16.5 / 18.4 / 23.5 | 105 |
| looks | mood boring (tiny glows, plain grey clouds) | 0.3 / 0.4 / 2.4 | 1.5 / 1.8 / 2.1 | 0 | 0.4 / 0.7 / 1.9 | 16.7 / 18.3 / 22.3 | 116 |
| looks | lightning diagonal (repeated) | 0.3 / 0.5 / 0.8 | 0.9 / 4.2 / 8.4 | 0 | 0.6 / 1.1 / 2.2 | 16.7 / 18.5 / 49.2 | 115 |
| looks | lightning forked (repeated) | 0.3 / 0.5 / 0.9 | 0.9 / 7.1 / 12.5 | 0 | 0.6 / 1.0 / 1.6 | 16.6 / 18.3 / 45.4 | 111 |
| looks | stormy (storm clouds, downpour, diagonal lightning) | 0.4 / 0.5 / 0.7 | 2.1 / 5.5 / 7.9 | 0 | 0.5 / 0.9 / 4.9 | 16.7 / 18.3 / 122.2 | 109 |
| looks | snow flurry | 0.4 / 0.5 / 3.3 | 1.5 / 1.8 / 2.2 | 0 | 0.6 / 1.5 / 9.4 | 16.6 / 17.7 / 59.0 | 104 |
| looks | rainbow glowing | 0.3 / 0.5 / 0.8 | 0.8 / 0.9 / 1.0 | 0 | 0.8 / 1.7 / 2.7 | 16.6 / 18.8 / 75.9 | 110 |
| looks | magic glow changing | 0.4 / 0.5 / 1.1 | 0.8 / 0.9 / 1.4 | 0 | 0.6 / 0.9 / 2.5 | 16.2 / 19.5 / 48.0 | 87 |
| looks | wash dream cycle (stage) | 0.4 / 0.6 / 1.1 | 1.2 / 1.6 / 1.9 | 0 | 0.5 / 0.8 / 1.4 | 2.7 / 17.2 / 32.3 | 49 |
| looks | wash magic aura (target, pulse) | 0.4 / 0.6 / 2.4 | 1.2 / 1.5 / 1.9 | 0 | 0.4 / 0.7 / 1.4 | 16.7 / 18.1 / 25.2 | 117 |
| looks | particles hearts (repeated) | 0.3 / 0.5 / 1.9 | 0.7 / 0.9 / 1.0 | 0 | 0.8 / 1.8 / 3.6 | 16.5 / 19.5 / 28.9 | 107 |
| looks | particles figure confetti (repeated) | 0.3 / 0.5 / 2.7 | 0.7 / 0.9 / 1.6 | 0 | 1.2 / 1.9 / 2.8 | 16.5 / 19.4 / 27.6 | 103 |
| looks | worst: strong night, winter, spooky, dream wash, storm clouds, forked lightning, downpour, figure confetti, glowing rainbow, magic glow (300 cap) | 0.4 / 0.8 / 4.9 | 2.3 / 7.1 / 12.5 | 0 | 0.6 / 1.1 / 2.0 | 16.6 / 18.6 / 73.0 | 102 |
| lights | idle (no look) | 0.7 / 1.0 / 3.8 | 1.4 / 1.7 / 2.0 | 0 | 1.2 / 2.1 / 4.2 | 16.5 / 18.8 / 43.3 | 107 |
| lights | sunset: drawn sun, low sun light | 0.6 / 0.9 / 1.1 | 3.0 / 4.0 / 5.3 | 0 | 0.9 / 1.3 / 2.2 | 16.6 / 17.9 / 22.6 | 94 |
| lights | night strong: lamp, window, moon layer, stars, magic glows on every role | 0.6 / 0.9 / 1.6 | 3.6 / 4.5 / 7.7 | 0 | 0.8 / 1.2 / 2.1 | 16.5 / 18.6 / 21.3 | 105 |
| lights | moonlit night: moonlight, focus spotlight, directed light | 0.5 / 0.7 / 2.7 | 3.7 / 4.9 / 6.6 | 0 | 0.8 / 1.2 / 1.7 | 16.6 / 17.3 / 21.7 | 77 |
| lights | wash dream cycle, figure confetti, magic particles | 0.5 / 0.9 / 18.5 | 1.7 / 2.3 / 3.0 | 1 | 0.7 / 1.2 / 20.0 | 16.6 / 17.4 / 19.8 | 84 |
| lights | worst: strong night, winter, spooky, storm, every step (300 cap) | 0.5 / 0.7 / 69.8 | 4.9 / 9.0 / 14.9 | 3 | 0.8 / 1.4 / 72.1 | 16.5 / 17.7 / 166.0 | 65 |


### Effects round 2 on the stage
Plan [effects-round-2](../plans/m4-single-effects-round-2.md), T9, 2026-12-24. "Measure all" gains a sixth bench, the
effects of format v6 on the built stage (`LightsBench(round2: true)`, alone with
`--dart-define=STORY_PLAYER_LIGHTS_BENCH=round2`, log lines `EFFECTS2_BENCH`): six scenes through the real
`TheaterScreen` on the demo meadow, each measured for 4 s after 1.5 s to settle. Android tablet emulator (Pixel Tablet,
debug, host GPU), the lights' bench run right after for comparison. Build and raster p50 / p90 / max in ms. **Every new
case's raster p90 (17.5–17.9 ms) stays within the existing worst case's (the lights' worst, 18.3 ms in the same run;
17.1–19.6 ms in the reference table above)**; the emulator's frame sync again sets the raster time, so the numbers say
nothing about a slow device. The first case ran below the frame sync (raster p50 1.7 ms) for reasons of the emulator. The
new effects are to be watched on the owner's iPad with the same "Measure all".

| Case | Particles (peak) | Build | Raster |
| --- | --- | --- | --- |
| dark room: a red stuttering lamp pool, drawn lamp and window glow | 0 | 1.1 / 1.7 / 4.8 | 1.7 / 2.1 / 32.4 |
| thunderstorm with hail, falling leaves | 211 | 1.2 / 1.8 / 51.7 | 16.4 / 17.6 / 126.5 |
| sunset change of light, fog, three shadow areas | 0 | 1.2 / 1.8 / 4.3 | 16.2 / 17.7 / 33.0 |
| night: a cold moon beam with a hard edge, fireflies, rising stars | 56 | 1.0 / 1.4 / 6.8 | 16.4 / 17.5 / 23.7 |
| colourful confetti, hearts, a colourful glow, a float | 64 | 1.3 / 1.9 / 10.9 | 16.4 / 17.9 / 23.3 |
| worst: dark room, storm with hail, candle glow, shadow, sparkles | 176 | 1.0 / 1.5 / 10.8 | 16.4 / 17.6 / 25.7 |
| *(lights, same run)* worst: strong night, winter, spooky, storm, every step | 300 | 1.2 / 1.9 / 75.6 | 16.3 / 18.3 / 122.6 |

The single long frames (a raster max of 126.5 ms in the thunderstorm, build 51.7 ms) are first frames as the hail's and
the leaves' particle atlases build, as in the lights' worst case.

### Shadows on the stage
Plan [shadows](../plans/m4-single-shadows.md), T7, 2026-12-24. "Measure all" gains a seventh bench, the cast,
looming and passing shadows on the built stage (`LightsBench(shadows: true)`, alone with
`--dart-define=STORY_PLAYER_LIGHTS_BENCH=shadows`, log lines `SHADOWS_BENCH`): six scenes through the real
`TheaterScreen` on the demo meadow with four or six figures, each measured for 4 s after 1.5 s to settle. Android tablet
emulator (Pixel Tablet AVD, read-only boot, debug, host GPU), run twice with the lights' bench between them for the
same-run reference. Build and raster p50 / p90 / max in ms, first run / second run. **Every case's raster p90
(17.1–17.9 ms) stays within the same run's worst case plus 0.5 ms (the lights' worst, 18.0 ms; limit 18.5 ms)**, so
neither fallback (half-resolution bakes, oval contact shadows beyond four figures) was needed. The emulator's frame sync
sets the raster time again; the shadows are to be watched on the owner's iPad with the same "Measure all".

| Case | Particles (peak) | Build | Raster |
| --- | --- | --- | --- |
| dark room: a light from a point, four figures casting | 0 | 1.5 / 1.9 / 2.9 · 1.9 / 2.8 / 14.7 | 16.2 / 17.8 / 22.9 · 16.2 / 17.4 / 40.6 |
| sunset: four figures walking with long shadows | 0 | 1.3 / 1.7 / 3.3 · 1.7 / 2.3 / 8.9 | 16.2 / 17.4 / 24.2 · 16.2 / 17.1 / 34.4 |
| moonlit night: four figures, a moon beam | 0 | 1.4 / 2.0 / 2.6 · 1.3 / 1.8 / 2.8 | 16.3 / 17.3 / 21.0 · 16.3 / 17.9 / 20.2 |
| a looming shadow of a role off stage, a passing bird, three shadow areas | 0 | 1.1 / 1.7 / 3.4 · 1.6 / 2.1 / 3.9 | 16.4 / 17.4 / 26.5 · 16.3 / 17.6 / 23.7 |
| worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 178 | 1.0 / 1.4 / 10.6 · 1.1 / 1.6 / 10.1 | 16.3 / 17.3 / 35.9 · 16.3 / 17.1 / 22.9 |
| worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 0 | 1.2 / 1.8 / 2.6 · 1.3 / 1.8 / 2.4 | 16.4 / 17.1 / 23.5 · 16.4 / 17.5 / 19.5 |
| *(lights, same boot)* worst: strong night, winter, spooky, storm, every step | 300 | 1.2 / 1.8 / 75.4 | 16.3 / 18.0 / 104.4 |
| *(lights, same boot)* night strong: lamp, window, moon layer, stars, magic glows | 0 | 1.5 / 2.1 / 3.0 | 16.2 / 18.3 / 21.9 |

The single long frames (a raster max of 40.6 ms, build 14.7 ms in the first case) are the first frames as the
silhouettes bake (once per figure and light kind).

### A real low-end Android tablet (2026-12-25)
"Measure all" on a VALE V10E (Android 16, about 3.8 GB RAM, Unisoc ums512 with a Mali GPU, 1280 × 736 px, **55 Hz**,
so a frame has 18.2 ms), profile build of `main` at f7e0b01e, all 74 cases, run by the coordinator on the owner's
tablet. This is the first real low-end Android measurement; the Android emulator's numbers follow its frame sync and
say nothing about speed. Raster p90 per lab (median, range, cases over 18.2 ms):

| Lab | Cases | Median | Range | Over 18.2 ms |
| --- | --- | --- | --- | --- |
| effects | 20 | 5.4 ms | 3.2–28.0 ms | 1 |
| lighting | 18 | 8.4 ms | 6.2–28.0 ms | 4 |
| looks | 18 | 9.1 ms | 5.5–34.0 ms | 6 |
| lights (built stage) | 6 | 10.8 ms | 7.9–39.6 ms | 2 |
| effects round 2 | 6 | 15.2 ms | 8.9–29.7 ms | 3 |
| shadows | 6 | 20.4 ms | 8.5–24.0 ms | 5 |

- Build p90 is at most 6.7 ms everywhere; the raster thread is the limit.
- Worst: the lights' worst case (300 cap) 39.6 ms (about 28 fps), the looks' worst case 34.0 ms, the effects round 2
  worst combinations about 29.7 ms, the effects cap combination 28.0 ms.
- About ten cases sit at a raster p50 of 18.0 ms whatever they draw (sunny, rainbow, magic glow changing, both washes,
  the shadows' sunset, moonlit and sunny cases) and still reach 216–224 frames in 4 s: they run at about the screen's
  pace.
- First use: "rainbow glowing" had one 1317.7 ms frame (probably a shader or atlas being built), lightning about 50 ms.
- Shadows: every case but the dark room is over 18.2 ms (19.6–24.0 ms); by the shadows plan's rule (the same run's
  lights worst case + 0.5 ms) they pass, but in real time the plan's fallbacks (half-resolution bakes, oval contact
  shadows beyond four figures) look needed on this class of device.
- Compared with the iPad simulator (raster p90 at most 9.0 ms), the middle cases are about 2–4× slower and the heavy
  combinations 3–5×. The lights rework should keep its rig within these numbers (follow-ups in `TASKS.md`).

### Lights quick wins (2026-12-26)
Plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md), T1 and T7. "Measure all" on the iPad Pro 13-inch
(M5) simulator (iOS 27.2, debug, reference only), all 85 cases, before the change (`origin/main` 1e7a2e2a) and after it
(the branch with the black frame, no added sun, moon or stars, no time's beam and no crayon hatching). Each side ran twice. Five cases were
renamed with the change and are compared by their old names: "glows day (drawn sun)", "night flat (curve 0) +
glows", "night crayon (grade, glows)", "night strong (grade, glows)" and "sunset (sky grade, low sun)". The table shows the
median raster p90 per lab in ms, as before 1 / before 2 → after 1 / after 2:

| Lab | Cases | Before | After |
| --- | --- | --- | --- |
| effects | 20 | 1.4 / 1.3 | 1.4 / 1.4 |
| lighting | 18 | 1.1 / 1.1 | 1.1 / 1.1 |
| looks | 18 | 1.4 / 1.4 | 1.05 / 1.1 |
| lights (built stage) | 6 | 3.2 / 4.0 | 3.0 / 3.7 |
| effects round 2 | 6 | 2.6 / 3.4 | 3.1 / 3.2 |
| shadows | 6 | 2.35 / 3.1 | 2.95 / 2.95 |

- No build or raster p90 is over 16.7 ms on either side (the worst raster p90 is 7.3–7.8 ms, the looks' worst case).
- The two runs of the same code differ by up to 0.8 ms per lab median (effects round 2: 2.6 and 3.4 ms). Every lab
  stays within the plan's limit (the baseline + 0.5 ms) against the second baseline, and the "after" runs differ from
  the first baseline by no more than that noise. The black frame costs nothing on these benches: their demo meadow fills the
  stage, so the mask paints nothing. Dropping the hatching and the time's beam saves a little in the night cases
  (looks 1.4 → 1.1 ms).
- A single frame over 16.7 ms (counted in "Over") came up now and then on both sides (2 to 7 frames per lab in a run,
  none on most). This is the simulator, not the change.
- The physical tablet and iPad were not measured: the low-end tablet's numbers above remain the reference. The change
  removes a blurred layer, a component and a shader branch, and adds one path (the black frame, only beside a picture
  that leaves part of the stage free). A new run on the tablet is the owner's or the coordinator's.

### The rig (2026-12-26)
Plan [light-rig](../plans/m5-lights-stage-2-light-rig.md), T7. "Measure all" on the iPad Pro 13-inch (M5) simulator
(iOS 27.2, debug, reference only), all 74 cases, before the change (`origin/main` fe180c59) and after it (the branch:
the grade's one pass with the rig's 114 uniforms, the ambient pair, the key, the edge glow, up to six practicals and
the fog veil; the weathers' paper fog and golden shimmer no longer mounted). The runs alternated before, after,
before, after on one simulator (the lab built with `--flavor lab`, `KRITZEL_LAB=bench-all`, `simctl install` and
`launch`, the summary from `log stream`). Median raster p90 per lab in ms:

| Lab | Cases | Before 1 / 2 | After 1 / 2 |
| --- | --- | --- | --- |
| effects | 20 | 1.4 / 1.45 | 1.4 / 1.5 |
| lighting | 18 | 1.1 / 1.05 | 1.05 / 1.1 |
| looks | 18 | 1.1 / 1.1 | 1.15 / 1.1 |
| lights (built stage) | 6 | 3.65 / 3.7 | 3.6 / 3.65 |
| effects round 2 | 6 | 3.3 / 3.25 | 3.05 / 3.3 |
| shadows | 6 | 3.05 / 3.0 | 2.55 / 3.1 |

- **Not slower.** No lab's median moves by more than the two runs of the same code differ (up to 0.55 ms in the
  shadows' bench). Per case, the mean of the two after runs is at most 0.3 ms over the mean of the two before runs
  (the glowing rainbow, 0.8 → 1.1 ms; a storm with hail and leaves, 2.8 → 3.1 ms) and up to 0.5 ms under it (the
  looks' and effects round 2's worst cases): far inside the plan's stop rule of 1 ms. The worst raster p90 is
  7.0–7.5 ms after, 7.7 ms before (the looks' worst case and the forked lightning).
- A few single frames over 16.7 ms on both sides (2 to 6 per run, the forked lightning's first bolt mostly): the
  simulator, not the change.
- The physical tablet and iPad were not measured; the low-end tablet's run of "Measure all" on this build is the
  coordinator's step with the owner's device and stays pending until then (ADR-0036, L6).

### Detail levels (2026-12-27)
Plan [lit-figures-and-shadows](../plans/m5-lights-stage-3-lit-figures-and-shadows.md), T4 ([ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md)).
"Measure all" on the iPad Pro 13-inch (M5) simulator (iOS 27.2, debug, reference only), the lab built with
`--flavor lab`, `KRITZEL_LAB=bench-all`; the baseline is plan light-rig's build (`origin/main` after PR #230). The
benches on the built stage (lights, effects round 2, shadows) now run at each level, so a run has 110 cases. The runs
alternated on one simulator: before, after (the shadows multiplied with `BlendMode.multiply`), before, after
(modulate), before, after (modulate). Median raster p90 per lab in ms:

| Lab | Cases | Before 1 / 2 / 3 | Multiply | Modulate 1 / 2 |
| --- | --- | --- | --- | --- |
| effects | 20 | 1.5 / 1.5 / 1.5 | 1.5 | 1.3 / 1.5 |
| lighting | 18 | 1.1 / 1.1 / 1.1 | 1.1 | 1.1 / 1.1 |
| looks | 18 | 1.1 / 1.15 / 1.1 | 1.1 | 1.1 / 1.1 |
| lights (built stage), full | 6 | 3.7 / 3.5 / 3.65 | 4.0 | 2.9 / 3.6 |
| effects round 2, full | 6 | 3.35 / 3.0 / 3.25 | 3.95 | 3.15 / 3.3 |
| shadows, full | 6 | 3.1 / 3.15 / 3.15 | 3.6 | 2.7 / 3.15 |
| lights, lean / minimal | 6 | – | 3.55 / 3.8 | 3.7, 3.6 / 3.65, 3.6 |
| effects round 2, lean / minimal | 6 | – | 3.6 / 3.6 | 3.5, 3.5 / 3.5, 3.5 |
| shadows, lean / minimal | 6 | – | 3.7 / 3.75 | 3.15, 3.25 / 3.05, 3.1 |

- **A multiply blend is dear; modulate is not.** The first build drew a key's shadow with `BlendMode.multiply`:
  every case with key shadows got 0.8 to 1.5 ms slower (the sunset's four walking figures 3.3 → 4.4 ms, the sunny
  worst case with six figures 2.5 → 3.8 ms, even the idle stage 1.7 → 2.5 ms, its default noon casting), at every
  level, ovals included: a multiply ("advanced") blend reads the destination back, which costs a copy of the target
  per draw where the GPU can't fetch the framebuffer. Drawn as `BlendMode.modulate` (fixed-function) with the
  silhouette's alpha turned into an opaque factor by a colour matrix (`ShadowSilhouette.tintMatrix`), the same
  picture costs nothing measurable: per case the mean of the two modulate runs is at most 0.5 ms over the mean of
  the three before runs (the storm worst case of effects round 2, whose before runs spread 2.8 to 3.7 ms), most
  cases equal or under.
- **The plan's acceptance holds.** The shadows' cases at `full` stay within plan light-rig's numbers + 1.0 ms
  (at most +0.4 ms, the sunny worst case's six lit figures). The light map's stop rule (two draws at most 1.0 ms
  for eight figures) is not hit: six lit figures cost at most about 0.3 ms over the baseline, so eight about 0.4 ms.
- **On this simulator the levels barely differ** (lean and minimal within 0.5 ms of full, sometimes over it, by the
  run's order): its GPU has room to spare, so the levels' savings show only on a slow device. The low-end tablet's
  run at each level (and whether it steps down to `lean` by itself within the first scene) is the coordinator's step
  with the owner's device and stays pending.
- No case over 16.7 ms raster or build p90 in any run. Raw summaries local in `build/eval/lit-figures/`.

### Light sources (2026-12-27)
Plan [light-sources-and-shapes](../plans/m5-lights-stage-4-light-sources-and-shapes.md), T5. The bench "Light sources
on the stage" (`LightsBench(sources: true)`, in "Measure all" at each level, or alone with
`STORY_PLAYER_LIGHTS_BENCH=sources`): six figures on the demo meadow with more drawn lights than six practicals (a
lamp, a candle, a fire, another light, a second lamp, a window, the oak as a moon, the owl as magic) and a candle
effect, in the dark room and in pitch black (the six figures' contour glows), by moonlit night with a torch on the
hedgehog and the time's spot on the fox, and by night with 48 asked-for stars and a lightning light. Run alone twice
on the iPad Pro 13-inch (M5) simulator (iOS 27.2, debug, reference only; the lab built with `--flavor lab`). Raster
p50 / p90 / max in ms:

| Case | Run 1 | Run 2 |
| --- | --- | --- |
| dark room, six figures, more lights than six practicals | 1.2 / 1.5 / 2.0 | 1.3 / 1.6 / 1.9 |
| pitch black, six contour glows, the same lights | 1.2 / 1.6 / 1.9 | 1.4 / 1.6 / 2.0 |
| moonlit night, a torch, the time's spot | 2.4 / 2.9 / 3.4 | 2.6 / 3.2 / 4.2 |
| night, 48 stars, lightning | 2.6 / 3.3 / 4.7 | 2.5 / 3.4 / 5.3 |

- **Pitch black costs what the dark room costs:** at most 0.1 ms raster p90 over the dark room's case in the same run
  (the plan's limit on the low-end tablet: 1.5 ms, and under the frame's 18.2 ms), so the glow's bake stays at a
  quarter at `full`. Build p90 at most 1.1 ms. The six practicals are one shader pass whatever their number.
- **Looked at in the screenshots** (local, not committed): pitch black shows the soft contour glows and the lamps'
  short reach. Two things for the owner's device check: with seven drawn lights the dark room gets bright over most
  of the picture (each drawn light is lit "as drawn", strength one minus the ambient's luminance, and the practicals
  add up; a real drawing has fewer); and, **already on `main`** (a build of `origin/main` 7e6a6bbc shows it in the
  lights bench too, so not from this plan), in some cases on this simulator the cut-out figures draw black and their
  shadows as light rectangles (the lights bench's dream-wash case by day; here the two night cases). Whether a device
  shows it is part of the batch's device check; it is reported, not fixed here.
- The low-end tablet's run of "Measure all" (now with these cases at each level) stays the owner's step.

### Weather renderers (2026-12-27)
Plan [weather-renderers](../plans/m5-lights-stage-5-weather-renderers.md), T5 and T6. **The old "rainbow glowing"
first use** (one 1317.7 ms frame on the low-end tablet, see "A real low-end Android tablet"): the plan asked for a
simulator timeline of it before `PaperRainbow` went. Not taken: an iOS simulator runs debug builds only, whose
timeline doesn't show a release build's raster cost. The code shows the cause instead: `PaperRainbow` baked, in its
`onLoad`, two images the size of the whole stage (1600 × 900) with `toImageSync`, one of them with a wide
`MaskFilter.blur` per band (a sigma of twice the band's width) plus crayon strokes and blurred shadows; the GPU
rasterizes such an image synchronously on the first frame that draws it. `LightBow` builds nothing at first use: its
ramps (256 × 2 pixels, blurred once on the CPU) are made with the weather atlas before the show, warmed in
`useLooks` for every catalog rainbow, and each frame draws one or two `drawVertices` without blur or layer. The
first-use number on the tablet stays the owner's step (`TASKS.md`).

**iPad Pro 13-inch (M5) simulator, "Measure all"** (debug build, reference only; before: `main` b72d2d44, after: this
plan's branch; raster p50 / p90 in ms; no frame over 16.7 ms at p90 in either run):

| Case | Before | After |
| --- | --- | --- |
| looks: stormy (clouds, downpour, diagonal lightning → sky band, lit downpour, bolt) | 5.6 / 42.8 | 1.6 / 1.7 |
| looks: lightning forked (repeated) | 6.8 / 18.3 | 1.0 / 1.2 |
| looks: worst (night, winter, spooky, dream wash, storm, forked lightning, downpour) | 7.2 / 43.2 | 2.6 / 3.3 |
| lighting: stormy (rain, thunder, grade → lit rain, bolt, grade) | 1.8 / 3.8 | 1.5 / 1.9 |
| effects2: thunderstorm with hail, falling leaves (full) | 3.2 / 4.5 | 2.1 / 3.2 |
| lights: worst, 300 cap (full / lean) | 5.7 / 6.7, 5.7 / 12.5 | 5.1 / 6.2, 5.0 / 5.7 |
| effects: rain, snow (paper → light) | 1.4 / 1.8, 1.3 / 1.8 | 1.3 / 1.5, 1.2 / 1.9 |
| lighting / looks: rainbow, rainbow glowing | 0.9 / 1.1, 0.9 / 1.1 | 1.7 / 2.2, 1.8 / 2.1 |

The baked bolt and the sky band take away the old lightning's and storm clouds' spikes; the lit rain and snow cost
about what the paper ones did; the rainbow of light costs about 1 ms more raster than the baked paper bow (its
strips are drawn every frame), still far below the frame budget.

### Drawn clouds (2026-12-28)
Plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md). The lights bench's meadow (`_LitDemoImages`, used by
the lights, effects round 2, shadows and sources benches) gains two drawn clouds: the tree cut as a cloud layer and a
cloud painted on the plate, so every case of those benches draws them, darkened and drifting in the storms.

**iPad Pro 13-inch (M5) simulator, "Measure all"** (debug build, reference only; before: `main` 95bec1d4 without
clouds, after: this plan's branch; raster p50 / p90 in ms at `full`; frames over 16.7 ms unchanged in every case):

| Case | Before | After |
| --- | --- | --- |
| lights: worst (strong night, winter, spooky, storm, every step, 300 cap) | 4.0 / 5.4 | 4.2 / 5.5 |
| effects2: thunderstorm with hail, falling leaves | 2.1 / 2.5 | 2.3 / 2.7 |
| effects2: worst (dark room, storm with hail, candle glow, shadow, sparkles) | 2.0 / 2.4 | 2.3 / 2.9 |
| shadows: worst (dark room, storm with hail, six casting, looming, passing) | 2.0 / 2.4 | 2.2 / 2.6 |
| lights: idle (no look; the clouds as drawn) | 1.5 / 1.7 | 1.5 / 1.7 |
| sources: pitch black, six contour glows | 1.5 / 1.7 | 1.4 / 1.7 |

The storm cases cost about 0.2–0.5 ms more raster at p90 (one more sprite with a colour filter and one gradient
ellipse, inside the grade's layer), the fair-weather cases nothing measurable; the `lean` and `minimal` levels moved
the same way (effects2's worst 2.5 → 2.9 and 2.6 → 2.9 ms p90). Far below the frame budget; the low-end tablet's run
stays the owner's step with the batch's "Measure all".

### "Lights & stage" on the low-end tablet (2026-12-28)
"Measure all" on the VALE V10E (Android 16, Unisoc ums512 with a Mali GPU, 1280 × 736 px, **55 Hz**, so a frame has
18.2 ms), profile build of the developer lab (flavour `lab`, installed beside the app) from `main` at 1e4068fa, after
the batch "Lights & stage" and the writer pipeline; 118 cases, the built stage's at each detail level; run by the
coordinator on the owner's tablet with the owner's go (review H9). A case runs 4 s, so the screen's pace is about
220 frames. Raster p90 per lab (median, range, cases over 18.2 ms):

| Lab | Cases | Median | Range | Over 18.2 ms | 25 Dec median |
| --- | --- | --- | --- | --- | --- |
| effects | 16 | 4.0 ms | 3.3–18.8 ms | 1 | 5.4 ms |
| lighting | 18 | 7.5 ms | 5.4–23.9 ms | 2 | 8.4 ms |
| looks | 18 | 8.1 ms | 5.9–25.2 ms | 1 | 9.1 ms |
| lights (built stage), full / lean / minimal | 6 each | 17.9 / 15.4 / 15.4 ms | 8.1–38.8 ms | 3 / 3 / 3 | 10.8 ms |
| effects round 2, full / lean / minimal | 6 each | 10.9 / 19.1 / 15.2 ms | 8.5–27.6 ms | 2 / 4 / 3 | 15.2 ms |
| shadows, full / lean / minimal | 6 each | 10.8 / 15.0 / 10.6 ms | 7.7–27.3 ms | 2 / 3 / 2 | 20.4 ms |
| light sources, full / lean / minimal | 4 each | 14.9 / 9.6 / 9.3 ms | 7.9–19.0 ms | 2 / 1 / 0 | – |

- **Everyday scenes play at the screen's full pace at every level, `full` included** (215–226 frames in 4 s): a day,
  a sunset with long shadows, a moonlit night, a strong night with lamps and stars, a torch, 48 stars with lightning,
  confetti and hearts, a thunderstorm with hail, pitch black with six figures. Build p90 is at most 6.9 ms; the raster
  thread is the limit, as before.
- **Many "over" cases are the screen's pace, not their cost:** they sit at a raster p50 of 18.0 ms whatever they draw
  (the idle built stage at `lean` and `minimal`, the dark room with six figures, a stuttering lamp) and still deliver
  216–225 frames. The same case reads 7.5 ms at one level and 18.0 ms at the next. ADR-0037's acceptance (raster p90
  within 18.2 ms) sits too close to the frame length to tell these apart; the frames delivered tell them apart.
- **Below the screen's pace, at every level:**

  | Case | Frames in 4 s (full / lean / minimal) | Raster p90 |
  | --- | --- | --- |
  | lights: strong night, winter, spooky, storm, every step (300 cap) | 120 / 116 / 120 (about 30 fps) | 38.8 / 38.6 / 36.8 ms |
  | effects round 2: sunset change of light, fog, three shadow areas | 189 / 188 / 201 | 27.6 / 27.2 / 25.1 ms |
  | shadows: a looming shadow, a passing bird, three shadow areas | 184 / 186 / 184 | 27.3 / 27.1 / 26.7 ms |
  | looks: the worst combination (300 cap) | 168 (no levels) | 25.2 ms |
  | lighting: the worst combination (300 cap) | 187 (no levels) | 23.9 ms |
  | lights: wash dream cycle, figure confetti, magic particles | 204 / 204 / 210 | 19.5 / 19.9 / 18.6 ms |

  The levels change these cases by at most about 2 ms: what is left is fog, the shadow areas and a looming shadow,
  and the stacked full-stage layers of the cap combinations, which the levels don't thin today (they switch the
  shadow bakes and ovals, the lit edge, particle counts, glints, splashes and blurred glows).
- **Shadows got cheaper:** the shadows lab's median went from 20.4 ms (25 Dec, the old shadows) to 10.8 ms at `full`;
  the four-figure sunset and the moonlit night now take about 11 ms.
- **First use:** "rainbow glowing" now has no stall (its slowest frame 9.3 ms; 1,317.7 ms on 25 Dec): the weather
  atlas built before the show (plan weather-renderers) fixed it.
- **ADR-0037's acceptance as written** (raster p90 within 18.2 ms at `lean` for every shadow and rig case, at
  `minimal` for every case but the caps) is not met: the shadow-area and looming cases stay at 25–27 ms. **The owner
  (2026-12-28): "30 fps is totally sufficient."** The acceptance becomes the frames delivered, at least 30 a second for
  every case; this run meets it (the slowest case, every effect at once at the 300 cap, 116–120 frames in 4 s), so no
  extra thinning is needed before plan B.

### The figures' light owned by `lighting` on the low-end tablet (2026-12-30)

The plan [figure-light-owned-by-lighting](../plans/m6-single-figure-light-owned-by-lighting.md) measured the code
before the change (`5672425c`) and the branch (`93b648ab`'s code) with "Measure all" on the VALE V10E (2023),
Android 16, profile builds of the developer lab, all 118 cases.

- **Order:** baseline 1, then branch 1, then, because the comparison was unclear, branch 2, then baseline 2. The
  tablet was cooled between runs, on USB power at 77–90 % battery.
- **Frames:** no case of the branch has fewer than 96 % of the baseline's frames (best of two runs each).
  - The closest cases are "wash magic aura" (looks; baseline 227/221, branch 218/218) and the lighting lab's worst
    case (186/187 against 180/181).
  - The heaviest case, the lights lab's "every step (300 cap)", delivered 121 and 114 frames in 4 s on the baseline
    and 115 and 119 on the branch: the same range. The baseline's own second run was the lowest.
  - Every other case stays at 30 frames a second or more.
- **Raster p90, the median per lab (ms):**

| Lab | Baseline 1 | Branch 1 | Branch 2 | Baseline 2 |
| --- | --- | --- | --- | --- |
| effects | 7.90 | 7.50 | 4.20 | 4.40 |
| effects2 (full / lean / minimal) | 14.7 / 19.0 / 19.2 | 15.2 / 18.9 / 10.4 | 13.9 / 15.4 / 15.1 | 18.7 / 18.8 / 19.0 |
| lighting | 7.95 | 7.55 | 7.80 | 7.75 |
| lights (full / lean / minimal) | 12.4 / 11.5 / 15.7 | 15.6 / 11.8 / 12.0 | 19.2 / 15.7 / 12.0 | 17.0 / 15.5 / 15.7 |
| looks | 8.20 | 18.80 | 7.90 | 7.90 |
| shadows (full / lean / minimal) | 9.9 / 11.2 / 11.3 | 10.7 / 11.0 / 19.1 | 14.9 / 10.9 / 10.0 | 10.7 / 14.8 / 19.0 |
| sources (full / lean / minimal) | 9.6 / 9.3 / 9.5 | 14.9 / 14.9 / 9.4 | 9.4 / 9.5 / 10.6 | 9.3 / 14.9 / 15.0 |

- **Reading:** a lab's median p90 jumps between about 9, 15 and 19 ms in both builds. On a 55 Hz screen, that is one
  or two refreshes.
  - The same baseline code differs between its own two runs by up to 7.7 ms (shadows, minimal) and 4.6 ms (lights,
    full).
  - The differences between the builds point both ways, even between detail levels of the same lab: lights minimal
    is 3.7 ms faster on the branch, lights full 2.8 ms slower.
  - The plan's raster test ("no lab's median p90 more than 1 ms above the baseline's") is therefore below this
    device's noise. Taken strictly on the rerun, it is missed by lights (full, +2.3 ms) and shadows (full, +4.3 ms),
    while other labs are as far ahead.
  - The labs that light figures without that quantization, effects and lighting, are the same on both builds within
    0.4 ms.
- **Result:** no slowdown beyond the device's noise. Frames hold, and acceptance (a) is unchanged from the baseline.
  The coordinator recommends merging and replacing the 1 ms raster test, for later plans, with one that compares
  frames and the mean of two runs per build.
- **The owner's decision** (2026-12-30, "yes"): merged, and from now on a device performance check compares the
  **frames** each lab delivers, as the **mean of two runs per build** (baseline, branch, branch, baseline), not a
  1 ms raster p90 limit; the raster times stay in the report as context. FIRST_DRAFT.md, "The final round replaces
  the five-writer round", records it with the day's other answers.

### The new effect looks on the Android tablet emulator (2027-01-01)
Plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md), T4: fire, dust, smoke, sparks, impacts, trails,
lit paper and the kinds that became light, before they replace today's looks. "Measure all", **two runs, the mean of
both frame counts** (the owner's rule of 2026-12-30), 154 cases each, none left out.

- **Setup:** a new Android 14 tablet emulator (Pixel Tablet size, 2560 × 1600 px, 60 Hz, cold boot, no window, host
  GPU) on an Apple M2 Pro; profile build of the developer lab, app code of `7540231c`. Both runs in one boot, one after
  the other, with no other `flutter` command.
- **Load of the Mac (1-minute average):** 2.6 before run 1 and 3.3 before run 2; 2.7 and 2.6 on average during the runs.
  Run 1 had one short peak of 11.3 from macOS's own services.
- **Same scenes, both looks:** in the same runs the six scenes also play in today's looks (lab `materials today`). Fire,
  dust, smoke, sparks and trails have no look of today: they play alike in both, so those scenes show the noise. What
  differs is paper, fireflies, rising stars and the magic streams.

| Scene (frames in 4 s, mean of two runs) | full: new / today | lean: new / today | minimal: new / today |
| --- | --- | --- | --- |
| flames on a figure and a spot, sparks, smoke (night) | 238 / 242 | 241 / 235.5 | 237.5 / 240 |
| bursts: breath, burst, dust, sparks, impacts | 240 / 240.5 | 235.5 / 239 | 238.5 / 241 |
| trails of fire and sparks, a column of smoke | 238 / 241 | 243 / 237 | 238 / 237.5 |
| lit paper: leaves, wind, hearts, figure confetti | 231.5 / 242.5 | 241 / 239 | 235.5 / 235.5 |
| fireflies, rising stars, magic streams (night) | 244.5 / 239.5 | 238.5 / 237.5 | 240.5 / 239.5 |
| **cap:** fire, sparks, smoke, a fire trail, rain, confetti | 241.5 / 241 | 236.5 / 240 | 240.5 / 240 |

A case runs 4 s, so 60 frames a second are about 240 frames and 30 are 120.

| Lab on the built stage | Slowest case, frames (full / lean / minimal) | Raster p90, worst (ms) |
| --- | --- | --- |
| lights (today) | 211 / 224 / 225.5 | 30.7 / 29.3 / 29.1 |
| effects round 2 (today) | 234 / 235.5 / 237.5 | 18 / 18.1 / 17.8 |
| shadows (today) | 234.5 / 235 / 236 | 18 / 17.8 / 17.9 |
| light sources (today) | 237 / 237 / 239 | 17.7 / 17.7 / 17.8 |
| the effect looks' scenes in today's looks | 239.5 / 235.5 / 235.5 | 18 / 18.2 / 17.8 |
| the effect looks' scenes in the new looks | 231.5 / 235.5 / 235.5 | 18 / 17.8 / 17.9 |

- **The plan's stop condition is not met:** the cap case at `minimal` delivers 240.5 frames (60 a second), the limit is
  30 a second. No case of either run falls below 210 frames.
- **The slowest case is one of today's:** "every step (300 cap)" in the lights lab, 211 frames (53 a second).
- **The slowest new case** is lit paper at `full`: 231.5 frames (58 a second), against 242.5 for the same scene in
  today's paper. Both runs were lower (230 and 233 against 242 and 243). At `lean` and `minimal` the two looks are level.
  The same case differs by 3 frames between the two runs in the median and by 14 at most, so this may be a small cost
  or noise; two runs can't tell. It is the case to watch on the tablet.
- **The plan's acceptance** ("no new case slower than today's slowest case of the same lab") holds against today's cases
  on the built stage (211 frames). Against the same six scenes in today's looks it holds at `lean` and `minimal`, not at
  `full` (231.5 against 239.5 frames).
- **Fewer hitches when an effect starts:** today's paper bakes its atlas while the show runs, a longest build of 10 to
  14 ms in the two scenes with paper, fireflies and stars. In the new looks no build takes longer than 2.4 ms.
- **Lit paper keeps its number of pieces at every level** (about 198 in its scene), as the plan decided; `lean` and
  `minimal` only save turning frames and glints. Fire, dust, smoke and trails thin out (the flames scene 143, 77 and 45
  particles).

- **Looked at** (a third, unmeasured pass with screenshots, `full` only): every new effect of the first five scenes
  plays; the cap scene and the lower levels were not looked at on the emulator. One thing stands out: at night, where the
  light of two fires, the owl's glow and a lamp overlap, the sky and the lit figure burn out to white. For T5's reading.

**What this emulator can and can't tell.** Drawing runs on the Mac's GPU, and the raster time sits at the emulator's own
frame sync (about 16.5 ms for nearly every case, the empty stage included), so "over 16.7 ms" says nothing. It shows that
the new looks run through at every level, don't stall and aren't grossly heavier than today's. It can't show how close a
case comes to the limit of the owner's low-end tablet: there today's "every step (300 cap)" ran at about 30 frames a
second, here at 53 to 56. **Only the tablet's own "Measure all" answers that** (after the merge, as planned).

The block, both runs in one table (times in ms):

| Lab | Case | Frames (run 1 / run 2 / mean) | Build p50 / p90 / max, run 1; run 2 | Raster p50 / p90 / max, run 1; run 2 |
| --- | --- | --- | --- | --- |
| effects | idle | 243 / 242 / 242.5 | 0.3 / 0.6 / 1.3; 0.5 / 0.7 / 1.3 | 16.6 / 17.6 / 21.5; 1.3 / 2.4 / 3.4 |
| effects | sparkle (light) | 239 / 244 / 241.5 | 0.4 / 0.6 / 1.1; 0.4 / 0.6 / 1.5 | 16.4 / 18.1 / 24.5; 16.5 / 17.4 / 20.7 |
| effects | rain (light) | 239 / 236 / 237.5 | 0.3 / 0.5 / 0.8; 0.3 / 0.5 / 0.9 | 16.5 / 17.6 / 19.0; 16.6 / 17.5 / 20.0 |
| effects | snow (light) | 242 / 239 / 240.5 | 0.3 / 0.5 / 1.0; 0.3 / 0.5 / 1.4 | 16.6 / 17.5 / 19.1; 16.5 / 17.3 / 20.5 |
| effects | clouds (light) | 244 / 237 / 240.5 | 0.3 / 0.6 / 1.2; 0.3 / 0.6 / 1.1 | 16.5 / 17.5 / 19.7; 16.5 / 17.5 / 20.9 |
| effects | wind paper | 245 / 241 / 243 | 0.4 / 0.6 / 1.4; 0.4 / 0.6 / 1.1 | 16.5 / 17.7 / 20.1; 16.5 / 17.6 / 23.4 |
| effects | wind crayon | 245 / 243 / 244 | 0.4 / 0.6 / 1.0; 0.4 / 0.6 / 1.5 | 16.5 / 17.3 / 19.4; 16.5 / 17.5 / 19.8 |
| effects | night paper | 235 / 242 / 238.5 | 0.3 / 0.5 / 1.0; 0.3 / 0.4 / 0.7 | 16.5 / 17.7 / 21.5; 16.6 / 17.5 / 20.6 |
| effects | night crayon | 239 / 248 / 243.5 | 0.3 / 0.4 / 0.7; 0.3 / 0.4 / 1.0 | 16.6 / 17.7 / 21.0; 16.6 / 17.5 / 19.6 |
| effects | light paper | 246 / 238 / 242 | 0.2 / 0.4 / 0.7; 0.2 / 0.4 / 1.0 | 16.5 / 17.3 / 19.1; 16.6 / 18.0 / 21.9 |
| effects | light crayon | 242 / 241 / 241.5 | 0.2 / 0.3 / 0.7; 0.2 / 0.4 / 0.9 | 16.6 / 17.4 / 19.8; 16.6 / 17.3 / 21.1 |
| effects | day paper | 238 / 235 / 236.5 | 0.3 / 0.4 / 1.0; 0.3 / 0.5 / 0.9 | 16.5 / 17.5 / 20.6; 16.5 / 17.6 / 21.5 |
| effects | day crayon | 241 / 240 / 240.5 | 0.3 / 0.4 / 0.7; 0.3 / 0.5 / 0.7 | 16.6 / 17.6 / 21.5; 16.5 / 17.6 / 22.3 |
| effects | worst: lit rain + night + hop | 244 / 240 / 242 | 0.3 / 0.4 / 0.7; 0.3 / 0.5 / 0.8 | 16.5 / 17.6 / 20.2; 16.5 / 17.4 / 19.1 |
| effects | worst shader: lit rain + night (shader) + hop | 242 / 234 / 238 | 0.3 / 0.4 / 0.8; 0.3 / 0.4 / 1.2 | 16.6 / 17.4 / 20.0; 16.5 / 17.6 / 21.4 |
| effects | cap: lit rain + lit snow + wind + sky band + lit sparkle + lamp (shader) + hop | 241 / 235 / 238 | 0.3 / 0.5 / 0.8; 0.3 / 0.5 / 0.9 | 16.5 / 17.3 / 18.9; 16.6 / 17.7 / 21.0 |
| lighting | idle | 238 / 243 / 240.5 | 0.3 / 0.5 / 1.0; 0.3 / 0.5 / 0.7 | 1.3 / 1.6 / 2.0; 16.5 / 17.7 / 22.4 |
| lighting | glows day (drawn sun) | 246 / 245 / 245.5 | 0.4 / 0.6 / 1.1; 0.3 / 0.5 / 0.9 | 1.4 / 1.7 / 2.0; 16.5 / 17.6 / 21.0 |
| lighting | night flat (curve 0) + glows | 242 / 242 / 242 | 0.3 / 0.5 / 0.8; 0.3 / 0.5 / 0.9 | 1.3 / 1.7 / 2.4; 16.6 / 17.6 / 20.5 |
| lighting | night by brightness (shader grade) + glows | 244 / 244 / 244 | 0.3 / 0.5 / 1.0; 0.3 / 0.5 / 0.9 | 1.2 / 1.6 / 2.3; 16.6 / 17.5 / 19.9 |
| lighting | night crayon (grade, glows) | 243 / 239 / 241 | 0.3 / 0.5 / 0.9; 0.3 / 0.5 / 0.8 | 1.3 / 1.6 / 2.1; 16.5 / 17.5 / 19.7 |
| lighting | mask glow (night) | 243 / 240 / 241.5 | 0.3 / 0.4 / 1.0; 0.3 / 0.5 / 0.8 | 16.5 / 17.3 / 20.1; 16.6 / 17.6 / 23.0 |
| lighting | speaker spotlight | 235 / 235 / 235 | 0.3 / 0.5 / 0.9; 0.3 / 0.4 / 1.1 | 16.5 / 17.3 / 20.3; 16.5 / 17.7 / 20.7 |
| lighting | directed light (night) | 242 / 241 / 241.5 | 0.3 / 0.6 / 1.0; 0.3 / 0.5 / 0.7 | 16.5 / 17.4 / 19.2; 16.5 / 17.9 / 21.5 |
| lighting | magic stream (repeated) | 248 / 241 / 244.5 | 0.3 / 0.5 / 1.1; 0.3 / 0.6 / 1.4 | 16.5 / 17.5 / 20.3; 16.5 / 17.4 / 22.7 |
| lighting | impact sparks of light (repeated) | 241 / 244 / 242.5 | 0.3 / 0.5 / 1.1; 0.3 / 0.5 / 0.7 | 16.5 / 17.8 / 19.7; 16.5 / 17.3 / 20.8 |
| lighting | smoke (repeated) | 236 / 241 / 238.5 | 0.3 / 0.6 / 1.0; 0.3 / 0.6 / 1.0 | 16.5 / 17.8 / 20.0; 16.5 / 17.7 / 22.4 |
| lighting | stormy (lit rain, bolt, grade) | 246 / 244 / 245 | 0.3 / 0.4 / 0.8; 0.3 / 0.4 / 0.7 | 16.6 / 17.6 / 20.0; 16.6 / 17.6 / 19.6 |
| lighting | sunny (grade + golden shimmer) | 235 / 237 / 236 | 0.4 / 0.6 / 1.0; 0.4 / 0.7 / 1.2 | 16.6 / 17.4 / 19.1; 16.5 / 17.3 / 19.7 |
| lighting | foggy (grade veil) | 241 / 237 / 239 | 0.3 / 0.5 / 0.9; 0.3 / 0.6 / 1.0 | 16.6 / 17.5 / 19.3; 16.5 / 17.4 / 21.2 |
| lighting | rainbow | 243 / 243 / 243 | 0.3 / 0.4 / 0.7; 0.3 / 0.4 / 0.7 | 16.6 / 17.7 / 20.0; 16.6 / 17.5 / 19.5 |
| lighting | transition paper dissolve (repeated) | 234 / 242 / 238 | 0.3 / 0.5 / 0.8; 0.3 / 0.5 / 0.8 | 16.5 / 17.6 / 19.5; 16.5 / 17.5 / 19.1 |
| lighting | transition iris (repeated) | 243 / 242 / 242.5 | 0.3 / 0.4 / 1.1; 0.3 / 0.5 / 1.0 | 16.5 / 17.6 / 20.8; 16.6 / 17.5 / 19.3 |
| lighting | worst: crayon night foggy grade + fog + mask glows + speaker + directed light + rain + snow + magic + smoke + rainbow, 300 cap | 212 / 211 / 211.5 | 0.4 / 0.5 / 0.9; 0.4 / 0.6 / 0.9 | 19.0 / 32.9 / 39.6; 19.1 / 31.7 / 36.9 |
| looks | idle | 243 / 242 / 242.5 | 0.3 / 0.6 / 1.0; 0.4 / 0.6 / 1.2 | 16.6 / 18.0 / 22.1; 16.6 / 18.2 / 21.0 |
| looks | night strong (grade, glows) | 243 / 243 / 243 | 0.3 / 0.5 / 1.0; 0.3 / 0.5 / 1.1 | 16.6 / 17.5 / 21.3; 16.5 / 17.5 / 20.5 |
| looks | sunset (sky grade, low sun) | 237 / 244 / 240.5 | 0.3 / 0.6 / 1.1; 0.3 / 0.5 / 0.9 | 16.5 / 17.5 / 23.9; 16.5 / 17.6 / 20.9 |
| looks | moonlit night (full moon, moonlight) | 243 / 236 / 239.5 | 0.3 / 0.6 / 1.1; 0.3 / 0.5 / 1.1 | 16.6 / 17.7 / 22.7; 16.6 / 17.6 / 20.0 |
| looks | season winter (hue bands, split tone) | 236 / 244 / 240 | 0.3 / 0.6 / 1.0; 0.3 / 0.6 / 1.1 | 16.5 / 18.1 / 23.1; 16.6 / 17.5 / 21.3 |
| looks | mood spooky (vignette, split tone) | 242 / 238 / 240 | 0.3 / 0.6 / 4.4; 0.3 / 0.5 / 0.9 | 16.4 / 17.5 / 20.9; 16.5 / 17.6 / 21.8 |
| looks | mood boring (tiny glows, plain grey sky band) | 242 / 243 / 242.5 | 0.4 / 0.6 / 1.4; 0.3 / 0.5 / 0.9 | 16.5 / 17.7 / 22.0; 16.6 / 17.3 / 20.8 |
| looks | lightning diagonal (repeated) | 247 / 244 / 245.5 | 0.3 / 0.7 / 1.0; 0.3 / 0.5 / 1.0 | 16.5 / 17.6 / 22.6; 16.5 / 17.3 / 21.2 |
| looks | lightning forked (repeated) | 245 / 243 / 244 | 0.3 / 0.5 / 1.5; 0.4 / 0.7 / 1.2 | 16.5 / 17.4 / 19.4; 16.5 / 17.6 / 22.2 |
| looks | stormy (storm sky band, lit downpour, diagonal bolt) | 244 / 241 / 242.5 | 0.3 / 0.5 / 0.8; 0.3 / 0.6 / 0.9 | 16.6 / 17.4 / 19.5; 16.5 / 17.1 / 20.1 |
| looks | lit snow flurry | 243 / 235 / 239 | 0.3 / 0.4 / 0.8; 0.4 / 0.6 / 1.6 | 16.5 / 17.6 / 19.7; 16.5 / 17.7 / 21.5 |
| looks | rainbow glowing | 235 / 234 / 234.5 | 0.3 / 0.4 / 0.7; 0.3 / 0.4 / 0.8 | 16.6 / 17.3 / 18.7; 16.6 / 17.5 / 22.3 |
| looks | magic glow changing | 240 / 241 / 240.5 | 0.3 / 0.5 / 1.2; 0.3 / 0.5 / 0.9 | 16.6 / 17.7 / 20.0; 16.6 / 17.5 / 20.7 |
| looks | wash dream cycle (stage) | 241 / 239 / 240 | 0.2 / 0.4 / 0.8; 0.3 / 0.4 / 0.7 | 16.5 / 17.4 / 19.5; 16.6 / 17.8 / 22.4 |
| looks | wash magic aura (target, pulse) | 244 / 243 / 243.5 | 0.3 / 0.4 / 0.7; 0.3 / 0.4 / 0.6 | 16.6 / 17.7 / 29.9; 16.6 / 17.5 / 20.2 |
| looks | particles hearts (repeated) | 245 / 242 / 243.5 | 0.3 / 0.5 / 0.9; 0.3 / 0.5 / 1.2 | 16.5 / 17.1 / 20.1; 16.5 / 17.7 / 20.4 |
| looks | particles figure confetti (repeated) | 242 / 243 / 242.5 | 0.3 / 0.5 / 1.1; 0.3 / 0.6 / 0.9 | 16.5 / 17.7 / 19.6; 16.5 / 17.5 / 20.3 |
| looks | worst: strong night, winter, spooky, dream wash, storm sky band, forked bolt, lit downpour, figure confetti, glowing rainbow, magic glow (300 cap) | 243 / 238 / 240.5 | 0.4 / 0.5 / 0.9; 0.4 / 0.6 / 0.8 | 16.6 / 17.2 / 18.7; 16.5 / 17.3 / 18.8 |
| lights | idle (no look) | 247 / 233 / 240 | 0.4 / 0.7 / 1.4; 0.4 / 0.6 / 1.1 | 16.6 / 17.6 / 21.3; 16.5 / 17.7 / 21.7 |
| lights | sunset: drawn sun, low sun light | 237 / 236 / 236.5 | 0.4 / 0.7 / 2.2; 0.5 / 0.8 / 1.4 | 16.5 / 17.5 / 41.5; 16.5 / 17.7 / 21.8 |
| lights | night strong: lamp, window, moon layer, stars, magic glows on every role | 243 / 243 / 243 | 0.5 / 0.9 / 1.7; 0.5 / 0.7 / 1.0 | 16.5 / 17.5 / 19.7; 16.5 / 17.8 / 23.9 |
| lights | moonlit night: moonlight, focus spotlight, directed light | 246 / 244 / 245 | 0.4 / 0.6 / 1.0; 0.4 / 0.5 / 0.9 | 16.5 / 17.5 / 19.6; 16.5 / 17.7 / 21.9 |
| lights | wash dream cycle, figure confetti, magic particles | 235 / 237 / 236 | 0.4 / 0.5 / 11.0; 0.4 / 0.6 / 10.7 | 16.5 / 17.7 / 25.3; 16.5 / 17.4 / 21.4 |
| lights | worst: strong night, winter, spooky, storm, every step (300 cap) | 212 / 210 / 211 | 0.5 / 0.7 / 20.6; 0.5 / 0.8 / 22.0 | 18.2 / 30.5 / 37.0; 18.2 / 30.7 / 38.1 |
| effects2 | dark room: a red stuttering lamp pool, drawn lamp and window glow | 235 / 241 / 238 | 0.5 / 0.7 / 1.2; 0.4 / 0.7 / 1.4 | 16.5 / 17.5 / 21.7; 16.5 / 17.3 / 18.7 |
| effects2 | thunderstorm with hail, falling leaves | 242 / 245 / 243.5 | 0.4 / 0.6 / 5.3; 0.4 / 0.5 / 5.9 | 16.5 / 17.5 / 22.4; 16.5 / 17.3 / 18.6 |
| effects2 | sunset change of light, fog, three shadow areas | 239 / 237 / 238 | 0.4 / 0.6 / 1.2; 0.4 / 0.6 / 0.9 | 16.6 / 17.6 / 32.6; 16.6 / 17.7 / 32.4 |
| effects2 | night: a cold moon beam with a hard edge, fireflies, rising stars | 233 / 235 / 234 | 0.4 / 0.7 / 5.7; 0.5 / 0.8 / 5.3 | 16.5 / 18.0 / 31.5; 16.5 / 18.0 / 37.2 |
| effects2 | colourful confetti, hearts, a colourful glow, a float | 242 / 236 / 239 | 0.4 / 0.6 / 7.6; 0.4 / 0.7 / 7.6 | 16.4 / 17.5 / 23.3; 16.5 / 17.6 / 27.5 |
| effects2 | worst: dark room, storm with hail, candle glow, shadow, sparkles | 243 / 239 / 241 | 0.4 / 0.6 / 1.1; 0.4 / 0.5 / 0.8 | 16.5 / 17.1 / 19.8; 16.4 / 17.7 / 22.0 |
| shadows | dark room: a light from a point, four figures casting | 237 / 248 / 242.5 | 0.5 / 0.7 / 1.0; 0.4 / 0.7 / 1.2 | 16.5 / 17.5 / 19.9; 16.5 / 18.0 / 20.6 |
| shadows | sunset: four figures walking with long shadows | 241 / 240 / 240.5 | 0.5 / 0.7 / 1.0; 0.4 / 0.7 / 1.5 | 16.5 / 17.3 / 19.3; 16.5 / 17.5 / 20.2 |
| shadows | moonlit night: four figures, a moon beam | 235 / 243 / 239 | 0.5 / 0.7 / 1.0; 0.5 / 0.6 / 1.5 | 16.5 / 17.2 / 19.4; 16.6 / 17.4 / 19.7 |
| shadows | a looming shadow of a role off stage, a passing bird, three shadow areas | 232 / 237 / 234.5 | 0.4 / 0.5 / 0.8; 0.4 / 0.6 / 1.0 | 16.8 / 17.3 / 34.5; 16.7 / 17.4 / 31.3 |
| shadows | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 240 / 234 / 237 | 0.4 / 0.6 / 1.0; 0.4 / 0.6 / 3.1 | 16.5 / 17.6 / 38.3; 16.6 / 17.7 / 40.2 |
| shadows | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 245 / 239 / 242 | 0.5 / 0.7 / 1.4; 0.5 / 0.7 / 1.3 | 16.4 / 17.5 / 22.1; 16.5 / 17.5 / 19.4 |
| sources | dark room: six figures, more lights than six practicals | 241 / 245 / 243 | 0.5 / 0.7 / 1.2; 0.5 / 0.9 / 1.8 | 16.5 / 17.5 / 20.1; 16.5 / 17.7 / 21.0 |
| sources | pitch black: six figures with contour glows, more lights than six practicals | 239 / 235 / 237 | 0.5 / 0.7 / 1.3; 0.5 / 0.7 / 1.2 | 16.5 / 17.6 / 22.7; 16.5 / 17.6 / 20.8 |
| sources | night: a torch on the hedgehog, more lights than six practicals | 240 / 240 / 240 | 0.5 / 0.8 / 1.3; 0.5 / 0.7 / 1.0 | 16.5 / 17.3 / 22.7; 16.5 / 17.7 / 20.2 |
| sources | night: 48 asked-for stars, lightning flashes | 243 / 239 / 241 | 0.5 / 0.8 / 1.6; 0.5 / 0.8 / 1.3 | 16.5 / 17.4 / 21.7; 16.4 / 17.6 / 19.5 |
| materials | night: flames on a figure and on a spot, with sparks and smoke | 242 / 234 / 238 | 0.5 / 0.6 / 1.2; 0.6 / 0.9 / 1.5 | 16.5 / 17.7 / 19.7; 16.5 / 17.8 / 20.2 |
| materials | bursts: fire breath, fire burst, dust, sparks, impacts | 240 / 240 / 240 | 0.5 / 0.7 / 1.0; 0.5 / 0.7 / 1.5 | 16.6 / 17.6 / 20.3; 16.6 / 17.6 / 19.3 |
| materials | trails of fire and sparks behind two walkers, a column of smoke | 237 / 239 / 238 | 0.5 / 0.8 / 1.7; 0.6 / 0.9 / 1.2 | 16.5 / 17.4 / 20.4; 16.5 / 17.1 / 19.0 |
| materials | lit paper: leaves, wind, hearts, a figure as confetti | 230 / 233 / 231.5 | 0.5 / 0.8 / 1.1; 0.5 / 0.8 / 1.1 | 16.5 / 18.0 / 21.9; 16.5 / 17.5 / 19.7 |
| materials | night: fireflies, then rising stars, magic streams | 247 / 242 / 244.5 | 0.5 / 0.8 / 1.1; 0.5 / 0.6 / 1.2 | 16.5 / 17.6 / 21.3; 16.5 / 17.7 / 20.0 |
| materials | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 238 / 245 / 241.5 | 0.5 / 0.7 / 1.2; 0.5 / 0.7 / 1.2 | 16.5 / 17.7 / 27.3; 16.5 / 17.2 / 27.8 |
| materials today | night: flames on a figure and on a spot, with sparks and smoke | 239 / 245 / 242 | 0.5 / 0.7 / 1.3; 0.5 / 0.7 / 1.4 | 16.5 / 17.5 / 20.7; 16.4 / 17.5 / 19.4 |
| materials today | bursts: fire breath, fire burst, dust, sparks, impacts | 241 / 240 / 240.5 | 0.5 / 0.7 / 1.4; 0.5 / 0.8 / 1.2 | 16.5 / 17.3 / 20.4; 16.5 / 17.4 / 21.7 |
| materials today | trails of fire and sparks behind two walkers, a column of smoke | 240 / 242 / 241 | 0.5 / 0.7 / 1.3; 0.5 / 0.7 / 1.3 | 16.5 / 17.4 / 18.6; 16.5 / 17.7 / 20.7 |
| materials today | lit paper: leaves, wind, hearts, a figure as confetti | 242 / 243 / 242.5 | 0.5 / 0.9 / 7.5; 0.4 / 0.6 / 10.3 | 16.5 / 17.5 / 24.3; 16.6 / 18.0 / 21.9 |
| materials today | night: fireflies, then rising stars, magic streams | 239 / 240 / 239.5 | 0.4 / 0.7 / 12.7; 0.5 / 0.7 / 13.2 | 16.5 / 17.5 / 19.3; 16.5 / 17.6 / 19.9 |
| materials today | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 245 / 237 / 241 | 0.5 / 0.7 / 1.6; 0.5 / 0.6 / 2.8 | 16.5 / 17.3 / 24.1; 16.5 / 17.6 / 24.0 |
| lights (lean) | idle (no look) | 242 / 242 / 242 | 0.5 / 0.6 / 1.3; 0.4 / 0.6 / 0.9 | 16.6 / 17.4 / 20.1; 16.6 / 17.8 / 22.5 |
| lights (lean) | sunset: drawn sun, low sun light | 235 / 234 / 234.5 | 0.4 / 0.6 / 1.0; 0.4 / 0.6 / 0.8 | 16.5 / 17.6 / 20.4; 16.5 / 17.4 / 19.8 |
| lights (lean) | night strong: lamp, window, moon layer, stars, magic glows on every role | 239 / 243 / 241 | 0.5 / 0.7 / 1.1; 0.4 / 0.6 / 1.2 | 16.5 / 17.5 / 19.5; 16.5 / 17.4 / 20.1 |
| lights (lean) | moonlit night: moonlight, focus spotlight, directed light | 240 / 239 / 239.5 | 0.4 / 0.7 / 1.1; 0.4 / 0.6 / 1.1 | 16.5 / 17.5 / 19.0; 16.5 / 17.4 / 20.0 |
| lights (lean) | wash dream cycle, figure confetti, magic particles | 243 / 236 / 239.5 | 0.4 / 0.6 / 10.5; 0.4 / 0.5 / 10.9 | 16.5 / 17.5 / 19.5; 16.5 / 17.6 / 18.7 |
| lights (lean) | worst: strong night, winter, spooky, storm, every step (300 cap) | 227 / 221 / 224 | 0.4 / 0.7 / 21.9; 0.5 / 0.6 / 21.4 | 17.4 / 29.3 / 35.3; 17.4 / 29.0 / 37.3 |
| effects2 (lean) | dark room: a red stuttering lamp pool, drawn lamp and window glow | 239 / 242 / 240.5 | 0.4 / 0.7 / 1.2; 0.4 / 0.6 / 1.1 | 16.5 / 17.4 / 21.7; 16.5 / 17.7 / 21.6 |
| effects2 (lean) | thunderstorm with hail, falling leaves | 232 / 239 / 235.5 | 0.4 / 0.6 / 5.4; 0.4 / 0.5 / 5.1 | 16.5 / 17.4 / 22.2; 16.5 / 17.3 / 18.7 |
| effects2 (lean) | sunset change of light, fog, three shadow areas | 236 / 243 / 239.5 | 0.4 / 0.6 / 1.1; 0.4 / 0.6 / 0.9 | 16.5 / 17.7 / 32.2; 16.6 / 17.6 / 33.6 |
| effects2 (lean) | night: a cold moon beam with a hard edge, fireflies, rising stars | 240 / 239 / 239.5 | 0.5 / 0.8 / 6.2; 0.4 / 0.7 / 4.6 | 16.5 / 18.1 / 33.9; 16.5 / 17.7 / 25.9 |
| effects2 (lean) | colourful confetti, hearts, a colourful glow, a float | 239 / 241 / 240 | 0.5 / 0.7 / 7.4; 0.5 / 0.7 / 7.2 | 16.5 / 17.7 / 22.3; 16.5 / 17.4 / 19.6 |
| effects2 (lean) | worst: dark room, storm with hail, candle glow, shadow, sparkles | 243 / 242 / 242.5 | 0.4 / 0.6 / 0.9; 0.4 / 0.5 / 1.0 | 16.5 / 17.3 / 23.0; 16.5 / 17.4 / 21.3 |
| shadows (lean) | dark room: a light from a point, four figures casting | 236 / 240 / 238 | 0.5 / 0.8 / 1.3; 0.4 / 0.7 / 1.1 | 16.5 / 17.8 / 22.4; 16.5 / 17.6 / 19.8 |
| shadows (lean) | sunset: four figures walking with long shadows | 239 / 242 / 240.5 | 0.5 / 0.8 / 1.0; 0.4 / 0.6 / 1.3 | 16.5 / 17.2 / 22.9; 16.5 / 17.5 / 20.2 |
| shadows (lean) | moonlit night: four figures, a moon beam | 242 / 243 / 242.5 | 0.6 / 0.8 / 1.2; 0.5 / 0.7 / 1.0 | 16.5 / 17.4 / 22.3; 16.5 / 17.3 / 21.1 |
| shadows (lean) | a looming shadow of a role off stage, a passing bird, three shadow areas | 238 / 242 / 240 | 0.4 / 0.8 / 1.4; 0.4 / 0.6 / 1.2 | 16.7 / 17.5 / 32.7; 16.6 / 17.4 / 32.4 |
| shadows (lean) | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 232 / 238 / 235 | 0.5 / 0.7 / 0.9; 0.4 / 0.5 / 1.0 | 16.6 / 17.5 / 38.9; 16.5 / 17.5 / 37.9 |
| shadows (lean) | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 238 / 240 / 239 | 0.4 / 0.7 / 0.9; 0.5 / 0.8 / 1.2 | 16.5 / 17.7 / 23.2; 16.5 / 17.5 / 20.6 |
| sources (lean) | dark room: six figures, more lights than six practicals | 234 / 241 / 237.5 | 0.4 / 0.7 / 1.3; 0.4 / 0.7 / 1.6 | 16.5 / 17.7 / 21.9; 16.5 / 17.6 / 19.5 |
| sources (lean) | pitch black: six figures with contour glows, more lights than six practicals | 244 / 233 / 238.5 | 0.5 / 0.7 / 0.9; 0.5 / 0.7 / 1.0 | 16.5 / 17.4 / 22.2; 16.5 / 17.7 / 19.2 |
| sources (lean) | night: a torch on the hedgehog, more lights than six practicals | 240 / 241 / 240.5 | 0.6 / 0.8 / 1.1; 0.5 / 0.8 / 1.3 | 16.4 / 17.1 / 22.9; 16.5 / 17.2 / 19.4 |
| sources (lean) | night: 48 asked-for stars, lightning flashes | 236 / 238 / 237 | 0.5 / 0.8 / 1.2; 0.5 / 0.7 / 1.1 | 16.5 / 17.3 / 21.0; 16.5 / 17.4 / 18.9 |
| materials (lean) | night: flames on a figure and on a spot, with sparks and smoke | 235 / 247 / 241 | 0.5 / 0.6 / 1.2; 0.5 / 0.7 / 1.6 | 16.6 / 17.1 / 20.6; 16.5 / 17.5 / 19.1 |
| materials (lean) | bursts: fire breath, fire burst, dust, sparks, impacts | 235 / 236 / 235.5 | 0.5 / 0.7 / 1.3; 0.4 / 0.7 / 1.0 | 16.5 / 17.2 / 19.0; 16.5 / 17.6 / 19.7 |
| materials (lean) | trails of fire and sparks behind two walkers, a column of smoke | 246 / 240 / 243 | 0.6 / 0.8 / 1.2; 0.5 / 0.8 / 1.1 | 16.5 / 17.6 / 23.8; 16.4 / 17.8 / 21.3 |
| materials (lean) | lit paper: leaves, wind, hearts, a figure as confetti | 236 / 246 / 241 | 0.7 / 0.9 / 1.3; 0.6 / 0.9 / 1.4 | 16.4 / 17.3 / 23.0; 16.5 / 17.4 / 22.0 |
| materials (lean) | night: fireflies, then rising stars, magic streams | 236 / 241 / 238.5 | 0.6 / 0.9 / 1.5; 0.5 / 0.7 / 1.3 | 16.5 / 17.2 / 23.8; 16.5 / 17.6 / 19.2 |
| materials (lean) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 236 / 237 / 236.5 | 0.5 / 0.8 / 1.2; 0.5 / 0.7 / 1.0 | 16.5 / 17.6 / 24.1; 16.5 / 17.1 / 29.1 |
| materials today (lean) | night: flames on a figure and on a spot, with sparks and smoke | 235 / 236 / 235.5 | 0.6 / 0.8 / 2.2; 0.6 / 0.8 / 7.3 | 16.5 / 17.5 / 53.7; 2.3 / 16.7 / 28.3 |
| materials today (lean) | bursts: fire breath, fire burst, dust, sparks, impacts | 241 / 237 / 239 | 0.5 / 0.9 / 1.5; 0.5 / 0.8 / 1.1 | 16.5 / 17.4 / 22.7; 16.5 / 17.0 / 22.7 |
| materials today (lean) | trails of fire and sparks behind two walkers, a column of smoke | 240 / 234 / 237 | 0.6 / 0.9 / 1.3; 0.5 / 0.7 / 1.1 | 16.4 / 17.5 / 20.8; 16.5 / 17.3 / 19.2 |
| materials today (lean) | lit paper: leaves, wind, hearts, a figure as confetti | 237 / 241 / 239 | 0.6 / 0.9 / 9.9; 0.5 / 0.8 / 10.8 | 16.5 / 17.9 / 22.6; 16.5 / 17.4 / 21.2 |
| materials today (lean) | night: fireflies, then rising stars, magic streams | 235 / 240 / 237.5 | 0.5 / 0.8 / 13.1; 0.5 / 0.9 / 13.0 | 16.5 / 18.2 / 20.7; 16.5 / 17.8 / 22.1 |
| materials today (lean) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 240 / 240 / 240 | 0.5 / 0.7 / 1.6; 0.4 / 0.5 / 1.1 | 16.4 / 17.9 / 22.7; 16.6 / 17.7 / 23.2 |
| lights (minimal) | idle (no look) | 240 / 234 / 237 | 0.5 / 0.9 / 1.4; 0.4 / 0.6 / 1.0 | 16.6 / 17.7 / 23.9; 16.5 / 17.8 / 21.4 |
| lights (minimal) | sunset: drawn sun, low sun light | 245 / 239 / 242 | 0.4 / 0.8 / 1.1; 0.5 / 0.8 / 3.9 | 16.5 / 17.7 / 21.2; 16.5 / 17.1 / 20.1 |
| lights (minimal) | night strong: lamp, window, moon layer, stars, magic glows on every role | 245 / 241 / 243 | 0.5 / 0.8 / 1.1; 0.4 / 0.6 / 1.1 | 16.5 / 17.7 / 21.6; 16.5 / 17.4 / 24.5 |
| lights (minimal) | moonlit night: moonlight, focus spotlight, directed light | 240 / 244 / 242 | 0.5 / 0.8 / 1.4; 0.4 / 0.6 / 0.9 | 16.5 / 17.5 / 23.4; 2.6 / 3.1 / 7.2 |
| lights (minimal) | wash dream cycle, figure confetti, magic particles | 240 / 236 / 238 | 0.4 / 0.6 / 10.6; 0.4 / 0.5 / 10.5 | 16.5 / 17.4 / 21.7; 16.5 / 17.7 / 19.7 |
| lights (minimal) | worst: strong night, winter, spooky, storm, every step (300 cap) | 222 / 229 / 225.5 | 0.4 / 0.7 / 21.6; 0.5 / 0.7 / 20.7 | 17.3 / 29.1 / 35.5; 17.3 / 29.1 / 35.4 |
| effects2 (minimal) | dark room: a red stuttering lamp pool, drawn lamp and window glow | 245 / 243 / 244 | 0.4 / 0.7 / 1.2; 0.5 / 0.8 / 1.4 | 16.5 / 17.4 / 20.8; 16.5 / 17.0 / 18.7 |
| effects2 (minimal) | thunderstorm with hail, falling leaves | 236 / 239 / 237.5 | 0.4 / 0.6 / 5.3; 0.4 / 0.5 / 4.9 | 16.5 / 17.6 / 22.6; 16.5 / 17.5 / 19.0 |
| effects2 (minimal) | sunset change of light, fog, three shadow areas | 244 / 243 / 243.5 | 0.5 / 0.8 / 1.1; 0.4 / 0.6 / 0.8 | 16.6 / 17.8 / 32.0; 16.6 / 17.4 / 32.5 |
| effects2 (minimal) | night: a cold moon beam with a hard edge, fireflies, rising stars | 244 / 239 / 241.5 | 0.4 / 0.8 / 4.6; 0.4 / 0.7 / 4.5 | 16.5 / 17.6 / 35.7; 16.5 / 17.8 / 20.6 |
| effects2 (minimal) | colourful confetti, hearts, a colourful glow, a float | 241 / 237 / 239 | 0.4 / 0.6 / 6.3; 0.4 / 0.7 / 6.1 | 16.4 / 17.8 / 20.8; 16.5 / 17.6 / 22.5 |
| effects2 (minimal) | worst: dark room, storm with hail, candle glow, shadow, sparkles | 243 / 238 / 240.5 | 0.4 / 0.6 / 0.9; 0.5 / 0.7 / 0.9 | 16.6 / 17.3 / 27.3; 16.5 / 17.3 / 18.6 |
| shadows (minimal) | dark room: a light from a point, four figures casting | 243 / 240 / 241.5 | 0.4 / 0.6 / 1.0; 0.4 / 0.6 / 1.0 | 16.5 / 17.5 / 19.8; 16.5 / 17.3 / 19.1 |
| shadows (minimal) | sunset: four figures walking with long shadows | 236 / 236 / 236 | 0.4 / 0.7 / 0.9; 0.4 / 0.6 / 1.0 | 16.5 / 17.4 / 20.9; 16.5 / 17.5 / 19.5 |
| shadows (minimal) | moonlit night: four figures, a moon beam | 239 / 242 / 240.5 | 0.4 / 0.7 / 1.0; 0.5 / 0.7 / 1.3 | 16.5 / 17.7 / 22.3; 16.5 / 17.3 / 19.6 |
| shadows (minimal) | a looming shadow of a role off stage, a passing bird, three shadow areas | 244 / 243 / 243.5 | 0.4 / 0.6 / 1.2; 0.3 / 0.5 / 1.0 | 16.7 / 17.5 / 32.0; 16.7 / 17.4 / 34.3 |
| shadows (minimal) | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 240 / 234 / 237 | 0.4 / 0.5 / 1.1; 0.4 / 0.6 / 1.1 | 16.6 / 17.9 / 36.3; 16.5 / 17.5 / 44.0 |
| shadows (minimal) | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 235 / 240 / 237.5 | 0.4 / 0.8 / 2.1; 0.5 / 0.8 / 1.7 | 16.4 / 17.8 / 61.9; 16.4 / 17.4 / 24.0 |
| sources (minimal) | dark room: six figures, more lights than six practicals | 239 / 239 / 239 | 0.5 / 0.8 / 1.4; 0.5 / 0.9 / 1.5 | 16.5 / 17.4 / 22.7; 16.4 / 17.4 / 20.7 |
| sources (minimal) | pitch black: six figures with contour glows, more lights than six practicals | 236 / 243 / 239.5 | 0.5 / 0.8 / 1.3; 0.6 / 0.8 / 1.1 | 16.5 / 17.4 / 23.4; 16.5 / 17.4 / 23.4 |
| sources (minimal) | night: a torch on the hedgehog, more lights than six practicals | 239 / 242 / 240.5 | 0.5 / 0.8 / 1.3; 0.6 / 0.8 / 1.1 | 16.5 / 17.4 / 22.9; 16.4 / 17.3 / 22.3 |
| sources (minimal) | night: 48 asked-for stars, lightning flashes | 244 / 236 / 240 | 0.6 / 0.8 / 1.6; 0.6 / 0.9 / 1.3 | 16.4 / 17.8 / 20.0; 16.4 / 17.8 / 23.4 |
| materials (minimal) | night: flames on a figure and on a spot, with sparks and smoke | 236 / 239 / 237.5 | 0.5 / 0.8 / 1.4; 0.5 / 0.9 / 1.8 | 16.5 / 17.8 / 22.1; 16.5 / 17.5 / 23.4 |
| materials (minimal) | bursts: fire breath, fire burst, dust, sparks, impacts | 238 / 239 / 238.5 | 0.5 / 0.8 / 1.2; 0.4 / 0.8 / 1.5 | 16.5 / 17.9 / 21.4; 16.5 / 17.7 / 23.5 |
| materials (minimal) | trails of fire and sparks behind two walkers, a column of smoke | 240 / 236 / 238 | 0.6 / 0.9 / 1.6; 0.6 / 0.9 / 1.3 | 16.5 / 17.3 / 19.1; 16.5 / 17.3 / 22.0 |
| materials (minimal) | lit paper: leaves, wind, hearts, a figure as confetti | 236 / 235 / 235.5 | 0.6 / 1.0 / 1.4; 0.7 / 1.0 / 2.4 | 16.5 / 17.7 / 24.0; 16.4 / 17.3 / 23.5 |
| materials (minimal) | night: fireflies, then rising stars, magic streams | 237 / 244 / 240.5 | 0.6 / 0.9 / 1.4; 0.6 / 0.9 / 1.3 | 16.4 / 17.7 / 23.9; 16.4 / 17.5 / 21.5 |
| materials (minimal) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 240 / 241 / 240.5 | 0.5 / 0.7 / 1.2; 0.5 / 0.8 / 1.2 | 16.4 / 17.2 / 27.5; 16.4 / 17.2 / 25.5 |
| materials today (minimal) | night: flames on a figure and on a spot, with sparks and smoke | 240 / 240 / 240 | 0.6 / 0.9 / 1.2; 0.5 / 0.8 / 1.3 | 16.4 / 17.4 / 21.1; 16.5 / 17.6 / 19.8 |
| materials today (minimal) | bursts: fire breath, fire burst, dust, sparks, impacts | 241 / 241 / 241 | 0.5 / 0.7 / 1.2; 0.5 / 0.7 / 1.2 | 16.4 / 17.6 / 21.8; 16.5 / 17.5 / 22.4 |
| materials today (minimal) | trails of fire and sparks behind two walkers, a column of smoke | 235 / 240 / 237.5 | 0.5 / 0.8 / 1.1; 0.4 / 0.7 / 1.0 | 16.5 / 17.4 / 23.1; 16.6 / 17.4 / 19.9 |
| materials today (minimal) | lit paper: leaves, wind, hearts, a figure as confetti | 237 / 234 / 235.5 | 0.5 / 0.8 / 10.6; 0.5 / 0.7 / 10.3 | 16.4 / 17.4 / 22.3; 16.5 / 17.7 / 20.8 |
| materials today (minimal) | night: fireflies, then rising stars, magic streams | 237 / 242 / 239.5 | 0.5 / 0.8 / 12.4; 0.5 / 0.8 / 13.7 | 16.4 / 17.8 / 19.4; 16.5 / 17.5 / 22.2 |
| materials today (minimal) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 245 / 235 / 240 | 0.5 / 0.8 / 1.3; 0.5 / 0.7 / 1.3 | 16.5 / 17.7 / 23.5; 16.5 / 17.7 / 53.0 |

### The effect forms on the Android tablet emulator (2027-01-02)
Plan [effect-forms](../plans/m5-single-effect-forms.md), T6: the eleven new scenes with the twelve materials in five
forms, and every older scene against `main`. "Measure all", **two runs per build, the mean of both frame counts** (the
owner's rule of 2026-12-30): 130 cases on `main`, 163 on the branch, none left out.

- **Setup:** a new Android 14 tablet emulator (Pixel Tablet size, 2560 × 1600 px, 60 Hz, cold boot, no window, host
  GPU) on an Apple M2 Pro; profile builds of the developer lab, `main` at `f077b8e6` and the branch at `ecf01082` (the
  same `main` merged in). One boot, in the order main, branch, branch, main, so that a drift would hit both.
- **Load of the Mac (1-minute average during runs 1 to 4):** 2.6, 3.6, 3.8 and 4.1, with peaks of 9.0, 8.0, 7.0 and 8.0:
  another session's host tests ran at times.

| New case (frames in 4 s, mean of two runs) | full | lean | minimal |
| --- | --- | --- | --- |
| staying: sparks, dust, stars, sparkles | 236.5 | 239 | 238 |
| staying: hearts, paper, leaves | 241 | 238 | 241.5 |
| staying: water, snow, bubbles | 236.5 | 244.5 | 236.5 |
| bursts again and again: smoke, hearts, stars, sparkles, leaves | 237 | 227.5 | 240.5 |
| bursts again and again: water, snow, bubbles, paper, sparks | 238 | 240 | 240.5 |
| once again and again: smoke, dust, stars, paper, bubbles | 239.5 | 240.5 | 241.5 |
| impacts again and again: fire, hearts, stars, sparkles, leaves | 241.5 | 240.5 | 241.5 |
| impacts again and again: water, snow, bubbles, dust, sparks | 239 | 240 | 239.5 |
| trails of stars, water and leaves behind three walkers | 239 | 238.5 | 242.5 |
| trails of hearts, snow and bubbles behind three walkers | 238.5 | 242 | 241 |
| cap: fire, sparkles and bubbles that stay, a trail of stars, rain (300 cap) | 241 | 233.5 | 238 |

A case runs 4 s, so 60 frames a second are about 240 frames and 30 are 120.

- **The plan's stop condition is not met:** the limit is 120 frames. No new case's mean is below 227.5, no single run of
  one below 217 (the soft bursts at `lean`: 217 and 238). **No number of pieces was lowered.**
- **Snow, the case to watch** (up to 112 pieces in one effect, more than the plan's 60), runs with water and bubbles:
  staying 236.5, bursts 238, impacts 239, trails 238.5 at `full`, and 236.5 to 244.5 at the lower levels.
- **The cap** (fire, sparkles and bubbles that stay, a trail of stars, rain, 300 pieces): 241, 233.5 and 238.
- **No older scene got slower as far as two runs can tell.** The 130 shared cases differ by 0.0 frames on average; single
  cases by up to 15 frames in one direction and 20 in the other, while two runs of the same build differ by up to 32.

| Lab | Cases | Mean frames: main / branch | Slowest case: main / branch |
| --- | --- | --- | --- |
| effects | 11 | 239.8 / 240.7 | 237 / 235 |
| lighting | 17 | 239.7 / 238.9 | 226 / 224.5 |
| looks | 18 | 240 / 241.4 | 233 / 236.5 |
| lights | 6 | 235.7 / 235.4 | 212 / 214 |
| effects2 | 6 | 240 / 238.5 | 235.5 / 235 |
| shadows | 6 | 240.4 / 240.2 | 238.5 / 238 |
| sources | 4 | 238.5 / 239.9 | 236.5 / 239 |
| materials | 6 | 239.4 / 240.2 | 235 / 238 |
| lights (lean) | 6 | 234.9 / 239.9 | 221 / 236.5 |
| effects2 (lean) | 6 | 238.5 / 240 | 235.5 / 237.5 |
| shadows (lean) | 6 | 240.8 / 238.1 | 238.5 / 235 |
| sources (lean) | 4 | 238.9 / 239.8 | 237.5 / 236.5 |
| materials (lean) | 6 | 239.9 / 240.2 | 236 / 235.5 |
| lights (minimal) | 6 | 239.6 / 232.8 | 237.5 / 230 |
| effects2 (minimal) | 6 | 240.2 / 239.8 | 237 / 238.5 |
| shadows (minimal) | 6 | 237.5 / 236.2 | 236 / 233 |
| sources (minimal) | 4 | 240.1 / 240.8 | 237.5 / 239 |
| materials (minimal) | 6 | 239.8 / 240.4 | 237.5 / 238.5 |

- **The one lab that is lower throughout is `lights (minimal)`:** 232.8 against 239.6 frames, its worst scene 230 against
  244.5. Its empty stage, where nothing of the branch plays, is lower by as much (232.5 against 239), and at `lean` the
  same scenes are higher on the branch (239.9 against 234.9), so this is most likely noise; two runs can't prove it.
  Look at it on the tablet.
- **The slowest case of all is an older one on both builds:** "every step (300 cap)" in the lights lab, 212 frames on
  `main` and 214 on the branch.

**What this emulator can and can't tell.** As for the effect looks above: drawing runs on the Mac's GPU and the raster
time sits at the emulator's own frame sync, so it shows that nothing stalls and nothing is grossly heavier, not how close
a scene comes to the limit of the owner's low-end tablet. **Only the tablet's own "Measure all" answers that** (after the
merge).

The block, all four runs in one table (frames in 4 s; times in ms):

| Lab | Case | main: run 1 / run 4 / mean | branch: run 2 / run 3 / mean | Raster p50 / p90 / max, branch run 2; run 3 |
| --- | --- | --- | --- | --- |
| effects | idle | 236 / 241 / 238.5 | 242 / 237 / 239.5 | 16.5 / 18.0 / 22.5; 1.3 / 1.9 / 2.4 |
| effects | sparkle (light) | 240 / 239 / 239.5 | 243 / 237 / 240 | 16.4 / 17.5 / 22.0; 16.5 / 17.4 / 19.1 |
| effects | rain (light) | 236 / 242 / 239 | 244 / 245 / 244.5 | 16.4 / 17.8 / 21.8; 16.6 / 17.7 / 19.7 |
| effects | snow (light) | 242 / 241 / 241.5 | 235 / 235 / 235 | 16.5 / 17.4 / 20.2; 16.5 / 18.0 / 24.8 |
| effects | clouds (light) | 235 / 239 / 237 | 242 / 240 / 241 | 16.4 / 17.5 / 21.3; 16.4 / 17.7 / 23.4 |
| effects | wind | 237 / 239 / 238 | 244 / 242 / 243 | 16.5 / 17.4 / 22.1; 16.4 / 17.3 / 21.5 |
| effects | night | 238 / 240 / 239 | 237 / 244 / 240.5 | 16.5 / 17.9 / 19.8; 16.6 / 17.9 / 22.0 |
| effects | light | 244 / 244 / 244 | 243 / 234 / 238.5 | 16.6 / 17.6 / 23.1; 16.6 / 17.4 / 21.6 |
| effects | day | 241 / 243 / 242 | 241 / 245 / 243 | 16.5 / 17.7 / 22.2; 16.6 / 17.1 / 47.6 |
| effects | worst: lit rain + night + hop | 239 / 240 / 239.5 | 243 / 242 / 242.5 | 16.6 / 17.5 / 21.8; 16.6 / 17.7 / 23.1 |
| effects | cap: lit rain + lit snow + wind + sky band + lit sparkle + lamp + hop | 239 / 241 / 240 | 239 / 242 / 240.5 | 16.6 / 17.4 / 21.1; 16.5 / 17.9 / 21.7 |
| lighting | idle | 239 / 238 / 238.5 | 238 / 235 / 236.5 | 16.5 / 17.4 / 22.3; 16.5 / 17.5 / 19.5 |
| lighting | glows day (drawn sun) | 241 / 243 / 242 | 244 / 241 / 242.5 | 16.5 / 17.5 / 22.8; 16.6 / 17.7 / 21.3 |
| lighting | night flat (curve 0) + glows | 246 / 240 / 243 | 236 / 242 / 239 | 16.5 / 17.7 / 22.0; 16.6 / 17.5 / 22.0 |
| lighting | night by brightness (shader grade) + glows | 243 / 240 / 241.5 | 243 / 236 / 239.5 | 16.5 / 17.7 / 22.1; 16.5 / 17.6 / 20.1 |
| lighting | mask glow (night) | 235 / 247 / 241 | 237 / 240 / 238.5 | 16.5 / 18.0 / 21.5; 16.5 / 17.6 / 19.8 |
| lighting | speaker spotlight | 243 / 240 / 241.5 | 243 / 241 / 242 | 16.5 / 17.8 / 22.3; 16.5 / 17.4 / 19.9 |
| lighting | directed light (night) | 238 / 240 / 239 | 239 / 241 / 240 | 16.5 / 18.2 / 22.6; 16.6 / 17.5 / 19.7 |
| lighting | magic stream (repeated) | 244 / 244 / 244 | 246 / 242 / 244 | 16.5 / 17.7 / 19.9; 16.6 / 17.5 / 19.6 |
| lighting | impact (repeated) | 239 / 241 / 240 | 236 / 241 / 238.5 | 16.5 / 17.2 / 23.0; 16.6 / 17.6 / 20.0 |
| lighting | smoke (repeated) | 238 / 234 / 236 | 245 / 241 / 243 | 16.5 / 17.5 / 24.2; 16.6 / 17.7 / 21.2 |
| lighting | stormy (lit rain, bolt, grade) | 236 / 238 / 237 | 242 / 241 / 241.5 | 16.6 / 17.3 / 22.3; 16.6 / 17.4 / 19.3 |
| lighting | sunny (grade + golden shimmer) | 244 / 239 / 241.5 | 239 / 236 / 237.5 | 16.5 / 18.4 / 22.9; 16.6 / 17.8 / 20.3 |
| lighting | foggy (grade veil) | 244 / 242 / 243 | 239 / 236 / 237.5 | 16.5 / 17.5 / 21.3; 16.6 / 17.9 / 21.2 |
| lighting | rainbow | 243 / 239 / 241 | 239 / 243 / 241 | 16.6 / 17.4 / 21.6; 16.5 / 17.1 / 21.3 |
| lighting | transition paper dissolve (repeated) | 238 / 245 / 241.5 | 241 / 232 / 236.5 | 16.5 / 17.7 / 20.7; 16.6 / 17.7 / 35.1 |
| lighting | transition iris (repeated) | 241 / 237 / 239 | 236 / 241 / 238.5 | 16.6 / 17.4 / 40.5; 16.6 / 17.3 / 20.3 |
| lighting | worst: night foggy grade + fog + mask glows + speaker + directed light + rain + snow + magic + smoke + rainbow, 300 cap | 210 / 242 / 226 | 210 / 239 / 224.5 | 19.2 / 32.8 / 38.5; 16.5 / 17.1 / 19.9 |
| looks | idle | 242 / 239 / 240.5 | 246 / 245 / 245.5 | 16.5 / 17.6 / 20.9; 16.5 / 17.9 / 21.3 |
| looks | night strong (grade, glows) | 240 / 242 / 241 | 241 / 241 / 241 | 16.5 / 17.7 / 23.0; 16.5 / 17.4 / 20.3 |
| looks | sunset (sky grade, low sun) | 240 / 237 / 238.5 | 242 / 242 / 242 | 16.6 / 17.6 / 21.6; 16.5 / 17.5 / 22.4 |
| looks | moonlit night (full moon, moonlight) | 237 / 238 / 237.5 | 237 / 236 / 236.5 | 16.5 / 17.5 / 20.7; 16.5 / 17.4 / 22.2 |
| looks | season winter (hue bands, split tone) | 244 / 245 / 244.5 | 244 / 241 / 242.5 | 16.5 / 17.6 / 20.3; 16.5 / 17.4 / 23.1 |
| looks | mood spooky (vignette, split tone) | 244 / 238 / 241 | 239 / 244 / 241.5 | 16.5 / 17.4 / 22.0; 16.5 / 17.3 / 24.2 |
| looks | mood boring (tiny glows, plain grey sky band) | 236 / 240 / 238 | 245 / 236 / 240.5 | 16.5 / 17.2 / 20.5; 16.5 / 17.8 / 20.4 |
| looks | lightning diagonal (repeated) | 246 / 241 / 243.5 | 239 / 244 / 241.5 | 16.5 / 17.1 / 18.9; 16.6 / 17.5 / 20.4 |
| looks | lightning forked (repeated) | 244 / 242 / 243 | 243 / 242 / 242.5 | 16.5 / 17.3 / 19.9; 16.6 / 17.6 / 19.9 |
| looks | stormy (storm sky band, lit downpour, diagonal bolt) | 241 / 241 / 241 | 235 / 245 / 240 | 16.6 / 17.5 / 19.8; 16.5 / 17.3 / 19.9 |
| looks | lit snow flurry | 234 / 238 / 236 | 242 / 236 / 239 | 16.5 / 17.8 / 22.7; 16.5 / 17.4 / 20.3 |
| looks | rainbow glowing | 243 / 242 / 242.5 | 240 / 243 / 241.5 | 16.6 / 17.7 / 22.9; 16.5 / 17.7 / 19.8 |
| looks | magic glow changing | 241 / 244 / 242.5 | 238 / 239 / 238.5 | 16.6 / 17.4 / 21.2; 1.4 / 2.0 / 2.4 |
| looks | wash dream cycle (stage) | 243 / 239 / 241 | 241 / 247 / 244 | 16.6 / 17.6 / 21.2; 16.6 / 17.5 / 22.2 |
| looks | wash magic aura (target, pulse) | 238 / 242 / 240 | 239 / 245 / 242 | 16.6 / 17.6 / 19.7; 16.5 / 17.8 / 23.7 |
| looks | particles hearts (repeated) | 242 / 236 / 239 | 240 / 246 / 243 | 16.5 / 17.4 / 19.6; 16.5 / 18.1 / 21.3 |
| looks | particles figure confetti (repeated) | 232 / 244 / 238 | 242 / 242 / 242 | 16.6 / 17.7 / 21.3; 16.5 / 17.6 / 23.5 |
| looks | worst: strong night, winter, spooky, dream wash, storm sky band, forked bolt, lit downpour, figure confetti, glowing rainbow, magic glow (300 cap) | 224 / 242 / 233 | 243 / 239 / 241 | 16.6 / 17.9 / 27.9; 16.6 / 17.7 / 21.9 |
| lights | idle (no look) | 247 / 241 / 244 | 234 / 236 / 235 | 16.6 / 17.7 / 22.7; 16.5 / 17.5 / 20.1 |
| lights | sunset: drawn sun, low sun light | 242 / 235 / 238.5 | 240 / 241 / 240.5 | 16.5 / 17.8 / 20.9; 16.5 / 17.9 / 22.5 |
| lights | night strong: lamp, window, moon layer, stars, magic glows on every role | 246 / 241 / 243.5 | 238 / 234 / 236 | 16.5 / 17.7 / 21.2; 16.5 / 17.4 / 21.8 |
| lights | moonlit night: moonlight, focus spotlight, directed light | 239 / 236 / 237.5 | 241 / 244 / 242.5 | 16.5 / 17.5 / 21.1; 16.5 / 18.0 / 22.9 |
| lights | wash dream cycle, figure confetti, magic particles | 239 / 238 / 238.5 | 244 / 245 / 244.5 | 16.5 / 17.3 / 19.2; 16.5 / 17.5 / 22.4 |
| lights | worst: strong night, winter, spooky, storm, every step (300 cap) | 213 / 211 / 212 | 213 / 215 / 214 | 18.6 / 30.9 / 38.4; 18.8 / 32.4 / 39.8 |
| effects2 | dark room: a red stuttering lamp pool, drawn lamp and window glow | 243 / 237 / 240 | 235 / 246 / 240.5 | 16.5 / 17.6 / 22.2; 16.5 / 17.8 / 22.0 |
| effects2 | thunderstorm with hail, falling leaves | 233 / 238 / 235.5 | 239 / 236 / 237.5 | 16.5 / 17.6 / 21.8; 16.5 / 17.5 / 21.4 |
| effects2 | sunset change of light, fog, three shadow areas | 242 / 238 / 240 | 242 / 233 / 237.5 | 16.5 / 17.7 / 20.7; 16.5 / 17.9 / 32.9 |
| effects2 | night: a cold moon beam with a hard edge, fireflies, rising stars | 244 / 241 / 242.5 | 238 / 232 / 235 | 16.5 / 17.2 / 22.2; 16.6 / 18.0 / 32.3 |
| effects2 | colourful confetti, hearts, a colourful glow, a float | 243 / 241 / 242 | 240 / 242 / 241 | 16.5 / 17.6 / 20.6; 16.6 / 17.4 / 19.4 |
| effects2 | worst: dark room, storm with hail, candle glow, shadow, sparkles | 244 / 236 / 240 | 240 / 239 / 239.5 | 16.5 / 17.5 / 21.4; 16.6 / 17.8 / 20.9 |
| shadows | dark room: a light from a point, four figures casting | 243 / 240 / 241.5 | 242 / 234 / 238 | 16.6 / 17.4 / 22.1; 16.5 / 17.6 / 20.7 |
| shadows | sunset: four figures walking with long shadows | 244 / 241 / 242.5 | 242 / 242 / 242 | 16.5 / 17.3 / 23.4; 16.5 / 17.2 / 21.5 |
| shadows | moonlit night: four figures, a moon beam | 240 / 240 / 240 | 243 / 241 / 242 | 16.4 / 17.2 / 23.2; 16.5 / 17.4 / 21.8 |
| shadows | a looming shadow of a role off stage, a passing bird, three shadow areas | 242 / 237 / 239.5 | 243 / 239 / 241 | 16.5 / 17.7 / 21.4; 16.5 / 17.4 / 18.4 |
| shadows | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 239 / 242 / 240.5 | 238 / 240 / 239 | 16.5 / 17.6 / 31.9; 16.5 / 17.9 / 22.1 |
| shadows | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 240 / 237 / 238.5 | 238 / 240 / 239 | 16.5 / 17.7 / 21.8; 16.5 / 17.5 / 27.7 |
| sources | dark room: six figures, more lights than six practicals | 236 / 237 / 236.5 | 239 / 240 / 239.5 | 16.4 / 17.9 / 21.6; 16.5 / 17.8 / 32.5 |
| sources | pitch black: six figures with contour glows, more lights than six practicals | 240 / 242 / 241 | 242 / 240 / 241 | 16.4 / 17.6 / 19.6; 16.5 / 17.8 / 23.0 |
| sources | night: a torch on the hedgehog, more lights than six practicals | 239 / 236 / 237.5 | 240 / 240 / 240 | 16.4 / 17.6 / 21.0; 2.0 / 15.1 / 35.1 |
| sources | night: 48 asked-for stars, lightning flashes | 244 / 234 / 239 | 243 / 235 / 239 | 16.5 / 17.7 / 20.0; 16.5 / 17.6 / 34.7 |
| materials | night: flames on a figure and on a spot, with sparks and smoke | 248 / 243 / 245.5 | 238 / 238 / 238 | 16.4 / 17.6 / 24.0; 16.5 / 17.4 / 38.1 |
| materials | bursts: fire breath, fire burst, dust, sparks, impacts | 233 / 237 / 235 | 243 / 240 / 241.5 | 16.5 / 17.7 / 20.9; 1.5 / 17.3 / 39.1 |
| materials | trails of fire and sparks behind two walkers, a column of smoke | 245 / 237 / 241 | 248 / 235 / 241.5 | 16.5 / 17.6 / 21.6; 16.5 / 17.5 / 20.6 |
| materials | lit paper: leaves, wind, hearts, a figure as confetti | 240 / 233 / 236.5 | 242 / 240 / 241 | 16.5 / 17.1 / 23.0; 16.4 / 17.4 / 23.5 |
| materials | night: fireflies, then rising stars, magic streams | 238 / 237 / 237.5 | 242 / 240 / 241 | 16.5 / 17.3 / 19.8; 16.5 / 17.9 / 21.3 |
| materials | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 243 / 239 / 241 | 238 / 238 / 238 | 16.5 / 17.3 / 25.5; 16.5 / 17.5 / 25.0 |
| forms | staying: sparks, dust, stars, sparkles | – | 238 / 235 / 236.5 | 16.4 / 17.4 / 18.5; 16.5 / 17.9 / 21.5 |
| forms | staying: hearts, paper, leaves | – | 240 / 242 / 241 | 16.4 / 17.1 / 19.6; 16.4 / 17.6 / 19.7 |
| forms | staying: water, snow, bubbles | – | 232 / 241 / 236.5 | 16.5 / 17.5 / 19.7; 16.6 / 18.0 / 21.7 |
| forms | bursts again and again: smoke, hearts, stars, sparkles, leaves | – | 236 / 238 / 237 | 16.5 / 17.6 / 20.3; 16.5 / 17.8 / 21.9 |
| forms | bursts again and again: water, snow, bubbles, paper, sparks | – | 243 / 233 / 238 | 16.5 / 17.3 / 19.7; 16.6 / 17.6 / 18.9 |
| forms | once again and again: smoke, dust, stars, paper, bubbles | – | 240 / 239 / 239.5 | 16.5 / 17.4 / 34.4; 16.6 / 17.3 / 20.1 |
| forms | impacts again and again: fire, hearts, stars, sparkles, leaves | – | 236 / 247 / 241.5 | 16.5 / 17.3 / 22.9; 16.5 / 17.6 / 20.0 |
| forms | impacts again and again: water, snow, bubbles, dust, sparks | – | 233 / 245 / 239 | 16.5 / 17.4 / 18.5; 16.5 / 17.8 / 22.4 |
| forms | trails of stars, water and leaves behind three walkers | – | 238 / 240 / 239 | 16.5 / 17.2 / 21.5; 16.5 / 17.9 / 23.6 |
| forms | trails of hearts, snow and bubbles behind three walkers | – | 237 / 240 / 238.5 | 16.5 / 17.4 / 22.3; 16.5 / 17.8 / 19.6 |
| forms | cap: fire, sparkles and bubbles that stay, a trail of stars, rain (300 cap) | – | 241 / 241 / 241 | 16.5 / 17.3 / 41.8; 16.5 / 17.7 / 21.7 |
| lights (lean) | idle (no look) | 236 / 240 / 238 | 241 / 242 / 241.5 | 16.5 / 17.7 / 22.4; 16.5 / 17.9 / 20.6 |
| lights (lean) | sunset: drawn sun, low sun light | 243 / 233 / 238 | 242 / 237 / 239.5 | 16.5 / 17.5 / 46.3; 16.5 / 17.3 / 20.8 |
| lights (lean) | night strong: lamp, window, moon layer, stars, magic glows on every role | 239 / 237 / 238 | 237 / 236 / 236.5 | 16.5 / 17.4 / 30.8; 16.5 / 17.7 / 54.7 |
| lights (lean) | moonlit night: moonlight, focus spotlight, directed light | 234 / 239 / 236.5 | 240 / 239 / 239.5 | 16.5 / 17.3 / 22.0; 16.5 / 17.7 / 19.9 |
| lights (lean) | wash dream cycle, figure confetti, magic particles | 235 / 241 / 238 | 239 / 245 / 242 | 16.5 / 17.5 / 24.4; 16.5 / 17.5 / 21.0 |
| lights (lean) | worst: strong night, winter, spooky, storm, every step (300 cap) | 222 / 220 / 221 | 243 / 238 / 240.5 | 16.4 / 17.5 / 29.2; 16.5 / 17.4 / 19.2 |
| effects2 (lean) | dark room: a red stuttering lamp pool, drawn lamp and window glow | 238 / 243 / 240.5 | 240 / 240 / 240 | 16.5 / 17.7 / 22.3; 16.5 / 18.0 / 21.9 |
| effects2 (lean) | thunderstorm with hail, falling leaves | 243 / 236 / 239.5 | 236 / 243 / 239.5 | 16.5 / 17.4 / 19.8; 16.6 / 17.6 / 21.0 |
| effects2 (lean) | sunset change of light, fog, three shadow areas | 234 / 237 / 235.5 | 243 / 241 / 242 | 16.5 / 17.6 / 23.0; 16.4 / 17.6 / 21.6 |
| effects2 (lean) | night: a cold moon beam with a hard edge, fireflies, rising stars | 241 / 236 / 238.5 | 244 / 238 / 241 | 16.5 / 17.9 / 20.6; 16.5 / 18.0 / 25.4 |
| effects2 (lean) | colourful confetti, hearts, a colourful glow, a float | 234 / 240 / 237 | 236 / 239 / 237.5 | 16.5 / 17.6 / 21.8; 16.3 / 17.4 / 33.3 |
| effects2 (lean) | worst: dark room, storm with hail, candle glow, shadow, sparkles | 240 / 240 / 240 | 242 / 238 / 240 | 16.4 / 17.5 / 24.5; 16.5 / 17.7 / 47.8 |
| shadows (lean) | dark room: a light from a point, four figures casting | 237 / 241 / 239 | 234 / 236 / 235 | 16.5 / 17.7 / 21.7; 16.6 / 17.7 / 22.1 |
| shadows (lean) | sunset: four figures walking with long shadows | 241 / 239 / 240 | 239 / 236 / 237.5 | 16.6 / 17.6 / 21.9; 1.8 / 2.1 / 2.5 |
| shadows (lean) | moonlit night: four figures, a moon beam | 238 / 239 / 238.5 | 241 / 240 / 240.5 | 16.5 / 17.7 / 23.7; 16.5 / 17.8 / 23.4 |
| shadows (lean) | a looming shadow of a role off stage, a passing bird, three shadow areas | 240 / 245 / 242.5 | 239 / 239 / 239 | 16.5 / 18.0 / 36.4; 16.5 / 18.0 / 20.9 |
| shadows (lean) | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 243 / 240 / 241.5 | 238 / 237 / 237.5 | 16.5 / 17.5 / 65.9; 16.5 / 17.6 / 21.8 |
| shadows (lean) | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 246 / 240 / 243 | 239 / 239 / 239 | 16.5 / 17.5 / 45.3; 16.5 / 17.3 / 52.9 |
| sources (lean) | dark room: six figures, more lights than six practicals | 242 / 235 / 238.5 | 240 / 235 / 237.5 | 1.4 / 1.7 / 3.5; 16.6 / 18.0 / 21.7 |
| sources (lean) | pitch black: six figures with contour glows, more lights than six practicals | 240 / 235 / 237.5 | 237 / 244 / 240.5 | 16.5 / 17.4 / 21.7; 16.5 / 17.7 / 21.5 |
| sources (lean) | night: a torch on the hedgehog, more lights than six practicals | 243 / 237 / 240 | 245 / 244 / 244.5 | 16.5 / 17.8 / 30.4; 1.9 / 2.1 / 2.8 |
| sources (lean) | night: 48 asked-for stars, lightning flashes | 235 / 244 / 239.5 | 233 / 240 / 236.5 | 2.0 / 16.4 / 18.3; 16.5 / 17.4 / 20.1 |
| materials (lean) | night: flames on a figure and on a spot, with sparks and smoke | 242 / 238 / 240 | 235 / 236 / 235.5 | 2.1 / 16.8 / 43.4; 16.5 / 17.8 / 21.6 |
| materials (lean) | bursts: fire breath, fire burst, dust, sparks, impacts | 233 / 239 / 236 | 245 / 240 / 242.5 | 16.6 / 17.7 / 21.5; 16.5 / 17.9 / 22.0 |
| materials (lean) | trails of fire and sparks behind two walkers, a column of smoke | 238 / 240 / 239 | 243 / 243 / 243 | 16.5 / 17.7 / 22.3; 16.5 / 17.5 / 38.4 |
| materials (lean) | lit paper: leaves, wind, hearts, a figure as confetti | 241 / 245 / 243 | 241 / 238 / 239.5 | 16.5 / 17.9 / 70.6; 1.5 / 17.1 / 21.6 |
| materials (lean) | night: fireflies, then rising stars, magic streams | 241 / 243 / 242 | 246 / 241 / 243.5 | 16.6 / 17.6 / 22.5; 16.5 / 17.7 / 22.4 |
| materials (lean) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 245 / 234 / 239.5 | 235 / 239 / 237 | 16.5 / 17.8 / 21.8; 16.5 / 17.8 / 22.7 |
| forms (lean) | staying: sparks, dust, stars, sparkles | – | 236 / 242 / 239 | 16.5 / 17.4 / 20.6; 16.5 / 17.8 / 22.5 |
| forms (lean) | staying: hearts, paper, leaves | – | 237 / 239 / 238 | 16.5 / 17.5 / 23.1; 16.5 / 17.3 / 22.0 |
| forms (lean) | staying: water, snow, bubbles | – | 246 / 243 / 244.5 | 16.2 / 17.2 / 54.0; 16.5 / 17.9 / 22.8 |
| forms (lean) | bursts again and again: smoke, hearts, stars, sparkles, leaves | – | 217 / 238 / 227.5 | 16.5 / 18.7 / 73.1; 16.6 / 18.4 / 23.8 |
| forms (lean) | bursts again and again: water, snow, bubbles, paper, sparks | – | 236 / 244 / 240 | 16.6 / 17.3 / 19.3; 15.9 / 17.6 / 59.5 |
| forms (lean) | once again and again: smoke, dust, stars, paper, bubbles | – | 243 / 238 / 240.5 | 1.5 / 16.8 / 35.5; 16.0 / 17.8 / 51.3 |
| forms (lean) | impacts again and again: fire, hearts, stars, sparkles, leaves | – | 240 / 241 / 240.5 | 16.5 / 17.7 / 20.3; 16.4 / 17.2 / 41.3 |
| forms (lean) | impacts again and again: water, snow, bubbles, dust, sparks | – | 245 / 235 / 240 | 16.5 / 17.3 / 23.2; 16.5 / 17.5 / 21.3 |
| forms (lean) | trails of stars, water and leaves behind three walkers | – | 240 / 237 / 238.5 | 16.5 / 17.4 / 21.2; 16.5 / 17.8 / 63.2 |
| forms (lean) | trails of hearts, snow and bubbles behind three walkers | – | 244 / 240 / 242 | 16.6 / 17.9 / 23.0; 16.5 / 17.4 / 46.2 |
| forms (lean) | cap: fire, sparkles and bubbles that stay, a trail of stars, rain (300 cap) | – | 231 / 236 / 233.5 | 16.4 / 19.1 / 84.2; 16.5 / 17.2 / 24.1 |
| lights (minimal) | idle (no look) | 245 / 233 / 239 | 232 / 233 / 232.5 | 16.4 / 19.6 / 55.6; 16.5 / 17.8 / 38.8 |
| lights (minimal) | sunset: drawn sun, low sun light | 240 / 240 / 240 | 220 / 244 / 232 | 16.2 / 19.6 / 55.9; 2.0 / 16.9 / 56.2 |
| lights (minimal) | night strong: lamp, window, moon layer, stars, magic glows on every role | 239 / 239 / 239 | 228 / 238 / 233 | 15.4 / 18.3 / 53.2; 16.5 / 17.4 / 22.9 |
| lights (minimal) | moonlit night: moonlight, focus spotlight, directed light | 241 / 234 / 237.5 | 231 / 235 / 233 | 16.1 / 17.9 / 51.1; 16.4 / 17.3 / 23.7 |
| lights (minimal) | wash dream cycle, figure confetti, magic particles | 236 / 239 / 237.5 | 236 / 237 / 236.5 | 16.4 / 18.5 / 56.9; 16.5 / 17.6 / 22.1 |
| lights (minimal) | worst: strong night, winter, spooky, storm, every step (300 cap) | 245 / 244 / 244.5 | 222 / 238 / 230 | 16.4 / 18.1 / 89.7; 16.9 / 26.9 / 34.2 |
| effects2 (minimal) | dark room: a red stuttering lamp pool, drawn lamp and window glow | 238 / 236 / 237 | 238 / 239 / 238.5 | 16.2 / 17.4 / 42.9; 16.5 / 17.8 / 21.4 |
| effects2 (minimal) | thunderstorm with hail, falling leaves | 237 / 242 / 239.5 | 242 / 237 / 239.5 | 16.5 / 17.6 / 21.8; 16.5 / 17.5 / 19.9 |
| effects2 (minimal) | sunset change of light, fog, three shadow areas | 243 / 241 / 242 | 243 / 239 / 241 | 16.5 / 17.5 / 19.9; 16.5 / 17.7 / 57.5 |
| effects2 (minimal) | night: a cold moon beam with a hard edge, fireflies, rising stars | 240 / 241 / 240.5 | 241 / 240 / 240.5 | 16.5 / 17.4 / 19.4; 16.5 / 17.8 / 31.6 |
| effects2 (minimal) | colourful confetti, hearts, a colourful glow, a float | 241 / 237 / 239 | 239 / 242 / 240.5 | 16.5 / 17.6 / 22.3; 16.5 / 17.7 / 24.2 |
| effects2 (minimal) | worst: dark room, storm with hail, candle glow, shadow, sparkles | 246 / 240 / 243 | 238 / 240 / 239 | 16.4 / 17.7 / 20.9; 16.5 / 17.6 / 22.9 |
| shadows (minimal) | dark room: a light from a point, four figures casting | 236 / 236 / 236 | 240 / 241 / 240.5 | 16.5 / 17.4 / 19.4; 16.5 / 17.6 / 21.8 |
| shadows (minimal) | sunset: four figures walking with long shadows | 236 / 237 / 236.5 | 234 / 239 / 236.5 | 16.4 / 17.6 / 66.4; 16.4 / 17.5 / 23.0 |
| shadows (minimal) | moonlit night: four figures, a moon beam | 237 / 246 / 241.5 | 227 / 239 / 233 | 16.2 / 19.0 / 69.8; 16.5 / 18.2 / 22.1 |
| shadows (minimal) | a looming shadow of a role off stage, a passing bird, three shadow areas | 235 / 238 / 236.5 | 231 / 236 / 233.5 | 16.2 / 18.6 / 56.7; 16.5 / 17.6 / 22.0 |
| shadows (minimal) | worst: dark room, storm with hail, candle, six casting, looming, passing, sparkles | 235 / 239 / 237 | 232 / 239 / 235.5 | 16.3 / 18.3 / 62.7; 16.5 / 17.2 / 19.3 |
| shadows (minimal) | worst sunny: drawn sun, six mild shadows, a beam on one, a passing bird | 236 / 239 / 237.5 | 235 / 241 / 238 | 15.5 / 17.6 / 50.3; 16.5 / 17.5 / 21.5 |
| sources (minimal) | dark room: six figures, more lights than six practicals | 241 / 235 / 238 | 237 / 247 / 242 | 1.6 / 2.1 / 51.8; 16.5 / 18.7 / 23.2 |
| sources (minimal) | pitch black: six figures with contour glows, more lights than six practicals | 240 / 235 / 237.5 | 241 / 243 / 242 | 16.6 / 17.7 / 19.9; 16.5 / 17.7 / 23.0 |
| sources (minimal) | night: a torch on the hedgehog, more lights than six practicals | 240 / 244 / 242 | 237 / 243 / 240 | 16.6 / 17.6 / 20.9; 16.5 / 17.6 / 24.4 |
| sources (minimal) | night: 48 asked-for stars, lightning flashes | 246 / 240 / 243 | 238 / 240 / 239 | 16.5 / 17.4 / 19.3; 16.5 / 17.6 / 23.4 |
| materials (minimal) | night: flames on a figure and on a spot, with sparks and smoke | 238 / 237 / 237.5 | 241 / 238 / 239.5 | 16.5 / 17.6 / 20.1; 16.6 / 18.9 / 23.9 |
| materials (minimal) | bursts: fire breath, fire burst, dust, sparks, impacts | 236 / 241 / 238.5 | 245 / 235 / 240 | 16.6 / 17.4 / 21.0; 16.5 / 17.6 / 22.4 |
| materials (minimal) | trails of fire and sparks behind two walkers, a column of smoke | 242 / 239 / 240.5 | 243 / 244 / 243.5 | 16.5 / 17.7 / 20.5; 16.5 / 17.4 / 21.6 |
| materials (minimal) | lit paper: leaves, wind, hearts, a figure as confetti | 237 / 246 / 241.5 | 241 / 243 / 242 | 16.5 / 17.3 / 19.9; 16.4 / 18.1 / 23.2 |
| materials (minimal) | night: fireflies, then rising stars, magic streams | 239 / 236 / 237.5 | 243 / 235 / 239 | 16.5 / 17.6 / 20.3; 16.5 / 17.9 / 23.4 |
| materials (minimal) | cap: fire with sparks and smoke, a fire trail, rain, confetti (300 cap) | 242 / 245 / 243.5 | 238 / 239 / 238.5 | 16.5 / 17.7 / 20.7; 16.4 / 18.1 / 24.0 |
| forms (minimal) | staying: sparks, dust, stars, sparkles | – | 236 / 240 / 238 | 16.5 / 17.5 / 24.8; 16.4 / 17.5 / 21.4 |
| forms (minimal) | staying: hearts, paper, leaves | – | 241 / 242 / 241.5 | 16.6 / 17.8 / 19.3; 16.4 / 17.8 / 20.8 |
| forms (minimal) | staying: water, snow, bubbles | – | 239 / 234 / 236.5 | 16.5 / 17.5 / 19.2; 16.5 / 17.6 / 21.8 |
| forms (minimal) | bursts again and again: smoke, hearts, stars, sparkles, leaves | – | 242 / 239 / 240.5 | 16.6 / 17.6 / 20.3; 16.5 / 17.8 / 21.1 |
| forms (minimal) | bursts again and again: water, snow, bubbles, paper, sparks | – | 245 / 236 / 240.5 | 16.4 / 17.7 / 20.0; 16.5 / 17.4 / 21.1 |
| forms (minimal) | once again and again: smoke, dust, stars, paper, bubbles | – | 237 / 246 / 241.5 | 16.5 / 17.8 / 21.8; 16.5 / 18.9 / 23.8 |
| forms (minimal) | impacts again and again: fire, hearts, stars, sparkles, leaves | – | 241 / 242 / 241.5 | 16.4 / 17.7 / 22.5; 16.4 / 18.4 / 21.8 |
| forms (minimal) | impacts again and again: water, snow, bubbles, dust, sparks | – | 243 / 236 / 239.5 | 16.5 / 18.0 / 22.4; 16.6 / 17.5 / 66.8 |
| forms (minimal) | trails of stars, water and leaves behind three walkers | – | 242 / 243 / 242.5 | 16.5 / 17.6 / 20.5; 16.5 / 17.3 / 22.5 |
| forms (minimal) | trails of hearts, snow and bubbles behind three walkers | – | 239 / 243 / 241 | 16.5 / 17.6 / 21.1; 16.5 / 17.5 / 21.7 |
| forms (minimal) | cap: fire, sparkles and bubbles that stay, a trail of stars, rain (300 cap) | – | 238 / 238 / 238 | 16.5 / 17.9 / 21.6; 16.5 / 17.4 / 23.3 |

### The lights that take a share on the Android tablet emulator (2027-01-02)
Each light takes a share of the dark, and a drawn moon lights a plain night
([ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md), "Amendment (2027-01-02)"). The cases with lights of
"Measure all" (labs "Lights", "Effects round 2", "Shadows", "Light sources" and "Materials") at `full` and `lean`:
56 cases, **two runs per build, the mean of both frame counts**.

- **Setup:** a new Android 14 tablet emulator (Pixel Tablet size, 2560 × 1600 px, 60 Hz, cold boot, no window, host GPU)
  on an Apple M2 Pro; profile builds of the developer lab. "Before" is the branch of the effect forms (`026e0d81`), so the
  difference is the lighting alone. One boot, in the order before, after, after, before.
- **Load of the Mac (1-minute average during runs 1 to 4):** 2.6, 3.1, 3.2 and 3.8, with peaks of 3.6, 4.8, 5.1 and 5.0.

| Cases (frames in 4 s, mean of two runs) | Before | After | Slowest before | Slowest after |
| --- | --- | --- | --- | --- |
| Lights, full (6) | 235.1 | 239.8 | 214.5 | 237 |
| Effects round 2, full (6) | 239.6 | 236.5 | 237 | 230 |
| Shadows, full (6) | 240.3 | 240.5 | 237.5 | 238 |
| Light sources, full (4) | 238.9 | 239.0 | 237 | 235.5 |
| Materials, full (6) | 239.7 | 241.5 | 237 | 239.5 |
| Lights, lean (6) | 237.1 | 242.0 | 224.5 | 238.5 |
| Effects round 2, lean (6) | 239.3 | 238.4 | 235.5 | 233 |
| Shadows, lean (6) | 241.6 | 240.2 | 237 | 238.5 |
| Light sources, lean (4) | 239.1 | 240.2 | 236.5 | 239 |
| Materials, lean (6) | 240.0 | 240.2 | 235 | 237.5 |

- **No case got slower as far as two runs can tell:** +0.8 frames on average; single means differ by −9 to +8, and two runs
  of one build by up to 12. The limit is 120 frames; the lowest mean is 230.
- **The heaviest scene got faster** (a strong winter night with storm and every step, 300 pieces): 214.5 → 241 at `full`,
  224.5 → 242 at `lean`. Its glows' blurs are drawn once now.

At its own size the emulator waits for the display, so a small cost stays hidden. The two heaviest scenes were therefore
also played at **four times the pixels** (5120 × 3200), three times in each of two runs per build, `full`:

| Frames in 4 s, mean of six plays | Before | First build, `BlendMode.screen` | As built |
| --- | --- | --- | --- |
| Heaviest scene | 118 | 80 | 114 |
| Cap scene (300 pieces) | 150 | 93 | 138 |

- **What is left is small:** 3 % and 8 % fewer frames where the GPU is the limit, the price of the glows' second draw.
  Without the shader's new arithmetic or the moon's light the counts stay the same within 3 frames.
- **Still open:** a real slow tablet. The owner's low-end tablet plays the heaviest scene at 114 to 121 frames, so right at
  the limit; "Measure all" there decides.
- Each build was run on the same emulator and day; the middle column comes from an earlier series of that day, whose
  "before" was 118 and 149.

## How to watch the effects
The developer player (`tool/story_player_main.dart`, debug builds, since plan tablet-effects profile builds too; outside `lib/`) has two new parts.
Since 2026-12-25 (owner: "can you give the effects lab its own id?") it is built as the developer lab, the flavour
`lab` on Android and iOS: application id `app.kritzeltheater.kritzel_theater.lab`, bundle id
`app.kritzeltheater.kritzelTheater.lab` (Xcode scheme Lab), shown as "Kritzel Lab". It installs beside the app, never
over it, and has its own documents folder; it is never a store build (no release variant on Android, no Release-Lab
configuration on iOS).
- **Effects lab** (the flask in the app bar; works without a bundle): pick the backdrop (demo meadow, paper, or a
  bundle plate), a figure (demo fox, owl, hedgehog, or a bundle cut-out), an effect, paper or crayon, intensity, mood,
  colours from the drawing or the fallback, sparkle around the figure, reduced motion, repeat one-shots; "Play",
  "Stop all", "Measure" (the benchmark, results in the log). Frame times and particles show under the stage.
- **Story overlay:** every story plays with its answer's requested stage effects layered over the stage, at their
  rough time from the scene start (line lengths estimated), and (switchable) the scenes' stage wishes at the scene
  start; a label bottom right names what just started. The sparkle menu in the app bar picks the style and the mood.
  "With effects" filters the list. Figure effects only show as a label: the overlay can't reach the show's figures
  before the format change.
- **Since format v2** (plan [script-format-change](../plans/m4-story-foundations-4-script-format-change.md),
  2026-12-19): the bundle maps the spike's recorded answers to format v2 (no requests), so the stage itself plays the
  effect steps, transformations, sizes and journeys and ends them at every scene change; the overlay plays no effects
  over such a story (2026-12-19: the wishes' keyword kinds, e.g. rain for "der Regen ist vorbei", played rain over
  the stage's sunshine), it only names the scene's stage wish in its label (switchable). A recorded "rain stops"
  becomes an end step of the rain (before: a new rain, or only the sun with the rain going on). Stories
  with effects to watch: `anthropic-claude-haiku-5.5-low/library-frog-c` (a transformation), `room-goodnight-change`
  (haiku; stretch, then night falls), `z-ai-glm-5.3-free-low/meadow-dance-c` (fall over, a sparkle).

Run it:
1. Build the bundle (local only): `KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart`
   (now also writes each plate's colours and each story's effects into `index.json`).
2. iPhone or iPad simulator: `flutter run --flavor lab -t tool/story_player_main.dart -d <simulator>
   --dart-define=STORY_PLAYER_DIR=$PWD/build/eval/story-player`; `--dart-define=STORY_PLAYER_LAB=1` opens the lab at
   once.
3. Phone or tablet (Android, iPhone or iPad), connected to the Mac: install the lab with
   `python3 scripts/dev_build.py apk --lab -d <adb serial>` (Android) or `python3 scripts/dev_build.py ios --lab -d <device id>`
   (iPhone, iPad), both profile builds that start on their own and install over an older lab, never over the app
   (`run --lab -d <device>` for a debug run attached to the Mac). Then push the bundle with
   `python3 scripts/push_test_pack.py --story-player --android <adb serial>` or `--ios-device <device id>` and reopen
   Kritzel Lab; the labs need no bundle.

**Good stories with effects:** `z-ai-glm-5.3-free-low/library-winter-c` (snow at once), `anthropic-claude-haiku-5.5-low/room-screen-c`
(sparkle at once), `anthropic-claude-haiku-5.5-low/owl-night-c` (wind), `anthropic-claude-sonnet-5.5-low/room-goodnight-c`
(night falls), `meadow-storm` by any model (clouds, rain, sun again; the rain ends at a scene change or where the
answer asked for its end, so in the one-scene storms whose answer never did, e.g. Gemini 3.8 Flash's, it rains to
the end).

## Findings
- **E1 A drawn sun or moon and the cut-out one can overlap.** The demo meadow has a drawn sun where the paper moon
  rises (top right). The sky cut-outs stand at a fixed place now; a later step could place them in the emptiest part
  of the sky (from the drawing's ink map) or leave them out when the drawing has one (the AI scan names a drawn sun).
  Recommendation: keep the fixed places for plan 4; a follow-up line in `TASKS.md`.
- **E2 The crayon night is busy.** The hatching reads as drawn darkness on the phone screenshots, but over a busy
  drawing it competes with the child's own strokes; the flat paper tint keeps the drawing readable. Recommendation:
  paper by default, the shader kept for the crayon style.
- **E3 Sparkles on a figure are frequent** (34 steps, a third of all effect steps): they should be a first-class
  target of the sparkle (a role), not a figure effect.
- **E4 Lights are changes that last.** "night falls" … "sun comes back", "rain starts" … "rain stops": the format needs
  lasting stage effects with an end step, not only timed ones.
- **E5 The overlay's timing is rough** (estimated line lengths, no figure access); plan 4's runner times effects on the
  stage clock exactly.
- **E6 Fall over needs two shapes:** tipping onto the side looks right for a standing person, wrong for a fox; a wide
  figure rolls onto its back instead (decided in the prototype; the step needs no extra field).

## Recommendations
1. Paper look for every kind by default; crayon (with the shader for night and lamp) as a per-story style later, with
   the story modifiers.
2. The kinds below, the colour rules and the mood table as built; intensity default 0.6, "soft" ≈ 0.3, "strong" ≈
   0.9.
3. Plan 4 mounts `StageEffects.back` between the scenery and the roles and `StageEffects.front` above the roles (below
   the curtain), and inserts `FigureEffectLayer` into `FigureComponent`'s chain (`this → effect → hop → cue → …`).
4. `effect_look.dart` and `effect_palette.dart` are pure Dart: they move to `theater/domain` when the format change
   makes their rules part of a script's meaning.

## Parameters for the format change
**Stage effect** `StageEffectStep`:

| Field | Values | Default / rule |
| --- | --- | --- |
| `kind` | `sparkle`, `night`, `day`, `light`, `rain`, `wind`, `clouds`, `snow` | required |
| `target` | the stage, or a role (only `sparkle`: around that figure) | the stage |
| `intensity` | 0..1 | 0.6 |
| `colour` | ARGB, or none = from the scene's drawing by the kind's rule | none |
| `at` | a stage point 0..1 (`light`: the pool's centre; `sparkle`: the burst's centre) | the kind's default |
| `direction` | degrees, clockwise from "to the right" (`wind`, `rain`) | wind 0°, rain about 82° |
| `duration` | seconds; none = a sparkle's own 2.4 s, a lasting kind until ended | none |
| start | its place in the timeline; `together` with the step it groups with | — |

- **Lasting:** night, day, light, rain, wind, clouds, snow last until a `StageEffectEnd(kind?)` (none = all), until
  replaced, or until the scene ends (a new scene starts clear; a story that wants the night to go on asks again).
  Sparkle is a burst.
- **Combining:** one light at a time (a new night, day or lamp fades the old out while it fades in; "sun comes back" =
  `day`); one of each weather kind (a new rain replaces the rain); weather kinds stack with each other and with a
  light; sparkles stack; all particles share the 300 cap, each effect at most 150.
- **Layering:** clouds and the sky cut-outs behind the figures; tints, wind and sparkles in front; rain and snow 1/3
  behind, 2/3 in front; all below the curtain and the captions.
- **Per story, not per step:** the mood (`calm`, `cheerful`, `exciting`, `spookyButKind`; open for the modifiers spike)
  and the style (`paper`, `crayon`); until then cheerful and paper.

**Figure effect** `FigureEffectStep`:

| Field | Values | Default / rule |
| --- | --- | --- |
| `role` | a cast role on stage | required |
| `kind` | `bow`, `stretch`, `squash`, `tilt`, `shake`, `wobble`, `hop`, `fallOver`, `grow`, `shrink`, `rest` | required (`spin` stays `SpinStep`) |
| `strength` | 0..1 | 0.6 |
| `direction` | `left`, `right` (bow, tilt, fall over) | the figure's facing |
| `duration` | seconds | the kind's own (bow 1.3, stretch 1.1, squash 1.5, tilt 0.6, shake 0.8, wobble 1.3, hop 0.75, fall over 0.9, grow and shrink 0.8) |

- tilt, fall over, grow and shrink keep their pose until `rest` (gets up), another figure effect (which blends from
  the kept pose: a shake after a fall gets the figure up first), or the scene end;
  the others return to rest by themselves. The existing `BounceStep`, `WiggleStep`, `SpinStep`, `ScaleStep` stay.
- **LLM format:** offer the eight stage kinds with `target` (stage or role) and an `end` for lasting ones; the figure
  kinds above with `strength` as words (`soft`, `normal`, `strong` → 0.3, 0.6, 0.9) and `left`/`right`.
- **Stays free text** (`stageWish`): thunder, rainbow, props the drawing should show, a shaking stage (the writer can
  shake every figure together instead).

## Owner's choices
**Answered by the owner on 2026-12-19** (FIRST_DRAFT.md, "Effects, lighting and cut-outs"): both looks, the writer
picks one per story and a setting overrides it; the shader stays (at night lighter colours darken more); a small
glowing moon and sun at the very corners, none added when the drawing has its own; thunder and a rainbow become
kinds. The [lighting spike](../plans/m4-single-lighting-spike.md) finds the looks and parameters. The questions were
(non-blocking; the spike merged with the recommendations):
1. Paper or crayon as the default look (recommended: paper), per kind if wanted.
2. Keep the crayon shader (recommended: keep, for the crayon style) or drop it.
3. The sky cut-outs (moon, sun, stars): keep at fixed places, place them smartly later (E1), or leave them out.
4. Whether thunder (a flash and a rumble, with sounds later) and a rainbow become kinds.
