---
type: Evaluation
title: "Overlapping lights: how engines keep them from burning out, and four ways for our stage"
description: "Research and prototypes (M5, 2027-01-02, 0 USD) after the owner found the soft light limit better but not quite right: what 3D and 2D engines do with many lights, what is wrong in our shader and where it comes from, and four variants photographed with the real shader in the same scenes. Built with the owner's yes: variant D, each light takes a share of the dark, with a small hot core and a wide soft body; a drawn moon lights a plain night."
tags: [evaluation, theater, lighting, shader, research, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T02:30:00Z }
---

# Overlapping lights: how engines keep them from burning out, and four ways for our stage

The owner on the pictures of the [soft light limit](effect-looks.md#the-soft-light-limit-2027-01-02), 2027-01-02:
"they look better but not quitr right. Please research how 3d lighting engines usually solve these issues, or other 2d
enginrs with live lighting."

**Short answer.** Engines add lights in linear light, let them fall off from a small hot core into a long tail, and
bend the sum softly to the screen's white at the very end. Our shader does none of the three: it adds screen (sRGB)
values, its lamps are flat discs, and until now the sum was cut off. The soft limit repaired only the third point.
Round 1 recommended variant B, which does all three in the same pass.
Round 2 recommended variant D ([below](#round-2-variant-d)): C's golden lamp with nearly B's brightness. **The owner said
yes (2027-01-02), and D is built** with three changes ([as built](#as-built)).

![Eight scenes, five columns: now, soft limit, A, B, C](light-overlap-research/variants.jpg)

Rows: lamp, glow and two fires; one lamp; campfire; drawn night camp; room; four coloured lights; pitch black; a lamp's
glow by day.

## What engines do

**They add in linear light.** Renderers must be linear because they sum several lights; lighting done on non-linear
values shifts hues, makes light edges too sharp and makes brightness hard to tune [1]. Godot's HDR 2D mode works "on
linear values" and converts just before the screen [2].

**They allow more than white and bend it back at the end.** The curve at the end is the tone mapper:

| Curve | What it does | For flat, pale drawings |
| --- | --- | --- |
| Clamp | "unnaturally clips bright values, causing bright lighting to look blown out" [3]; strong hue skews in highlights [4] | what we had |
| Reinhard, extended Reinhard [5] | c ÷ (1 + c), or with a white point; on the luminance it keeps hue | darkens everything, a drawing in daylight too |
| Hable, ACES [3][5] | a film curve; ACES bleaches bright colours on purpose, as film and eyes do | paper white comes out grey, colours fade [4] |
| AgX [3] | keeps hues better than the others, desaturates like ACES | the same, and the slowest in Godot |
| Khronos PBR Neutral [6] | nearly 1:1 up to about 0.8, then only the brightest part is compressed, hue kept | **the right idea**: the drawing's own colours stay |

Our curve takes PBR Neutral's idea (1:1 up to 0.8, then a shoulder by the brightest channel) without its fade to white
and without its small offset, and bends the *light*, not the lit picture, so paper stays paper.

**Automatic exposure** measures the whole picture and adapts over time [7]. Not for us: a fire starting would darken
the rest of the stage, and it needs another pass.

**Light falls off with the square of the distance, cut softly to 0 at a radius.** Unreal:
`saturate(1 − (d ÷ r)⁴)² ÷ (d² + 1)`, and its author calls the change, "particularly in scenes with many local light
sources", "likely the largest bang for buck" [8]. Frostbite took the same window, so that no edge shows at the radius
[9]; glTF recommends nearly the same [10]. A bounded form for games is `(1 − s²)² ÷ (1 + F s²)` [11], the form our
pitch black already uses.

**2D engines mostly have our problem too.**

| Engine | How lights meet | Against burning out |
| --- | --- | --- |
| Godot [12][13] | each light is added (`color += light × base`); also Subtract and Mix; `CanvasModulate` for the dark | nothing by itself; HDR 2D with tone mapping, or Mix |
| Unity URP 2D [14][15] | lights are added into a light texture, which multiplies the sprite; a second "additive" style is added on top | overlap "Alpha Blend" instead of adding; an HDR scale for the texture |
| Phaser 3 [16] | `ambient + Σ colour × (1 − d² ÷ r²) × intensity`, then multiplied | nothing |
| Defold [17] | its forum describes a light map that multiplies, plus an additive pass | nothing named |

A Godot user asks exactly the owner's question, lights that never get brighter than the unlit texture; the best answer
there is one combined light field that mixes dark into lit [18]. That is our variant C. For LÖVE, GameMaker and the
light maps of Ori or Rayman we found no source good enough to cite.

**Illustrated looks** keep the local colour and change mostly the hue: Gooch shading goes from cool to warm and leaves
the extreme lights and darks to lines and highlights [19]; Team Fortress 2 bends its light through a painted ramp
before it multiplies the texture [20]. For us: the light brings the drawing up to "as drawn", in its own colour, and
no further.

**Night.** Night pictures shift to blue, in film, in painting and, the authors argue, in the eye [21]. A lamp's light
at about 2,400 to 2,550 K is orange-yellow [22]. So a white sheet beside a lamp in a blue night belongs cream or
amber. Ours was pink-white.

## What is wrong in our picture

Read from `stage_grade.frag` and measured in the pictures (the empty sky straight above the lamp in "one lamp", 900 pixels high; numbers 160 pixels from its middle).

| What one sees | Where it comes from |
| --- | --- |
| The sky around a lamp is **pink-white** (232, 207, 221), not cream | **Adding sRGB values.** The night's strong blue is added at full weight to the lamp's colour. In linear light it is (238, 196, 177) |
| A **large flat bright disc** with a visible rim | **The light's shape.** `1 − smoothstep(inner, 1, r)` is full up to `inner` (0.35 for a lamp): between 120 and 220 pixels from the lamp the sky loses 3 % of its brightness, in B 23 %. The soft limit flattens overlaps further into a plateau |
| **Haze far into the sky** | The shape again, and that the sky is flat paper: our light falls on it as on a wall. A shader pass over the whole picture cannot tell sky from ground |
| **Coloured lights meet in white** | sRGB adding makes the overlap too bright, then the **end curve** cuts it. The soft limit starts only at 1.0, so the plateau is still near white (6.7 % white pixels; A, B and C: 0) |
| **White core** of a moon, the yellow-white discs at a lamp and at a drawn window | **Glow sprites above the shader** (`LightGlow`, drawn with additive blending). A, B and C do not touch them: 0.66 to 0.79 % white pixels remain in every column after the first. D caps them |

Corrected in round 2: the white "bulb" in the scene with two fires is a tree cut-out that the picture test marks as a
moon, and the disc between the fires is the glow of a drawn window. Round 1 took the disc for the owl's magic glow,
which lies behind the figure and is not white.

## The three variants

All replace only the function `withPracticals` in the shader, with the same uniforms and the same single pass. The sun,
the moon, the ambient and the weather are not touched.

- **A, linear light:** today's shapes. Each light is as bright as now, in its own colour, added in linear light
  (gamma 2: square in, root out); then the shoulder from 0.8 to 1.
- **B, linear light and an engine's falloff:** A, and lamps, candles and fires fall off as
  `1.8 × (1 − r²)² ÷ (1 + 6 r²)`. Spots keep their edge; pitch black keeps its own falloff.
- **C, mix and bloom:** each light takes away a share of the night and turns the picture towards "as drawn" in its
  colour; the shares can never exceed the whole. A small warm bloom lies over it.

| Scene | White ≥ 250 now | Soft limit | A | B | C |
| --- | ---: | ---: | ---: | ---: | ---: |
| Lamp, glow and two fires | 2.41 % | 0.79 % | 0.71 % | 0.68 % | 0.66 % |
| Four coloured lights | 13.74 % | 6.73 % | 0 | 0 | 0 |
| A lamp's glow by day | 32.52 % | 32.52 % | 19.86 % | 20.57 % | 19.12 % |

Mean change against now, in steps of 255 (largest single change in brackets):

| Scene | A | B | C |
| --- | ---: | ---: | ---: |
| One lamp | 9 (50) | 15 (70) | 23 (97) |
| One fire | 2 (33) | 2 (33) | 5 (55) |
| Campfire | 5 (39) | 6 (47) | 11 (62) |
| Drawn night camp | 16 (109) | 21 (107) | 30 (146) |
| Room | 21 (77) | 32 (111) | 50 (149) |
| Pitch black | 0.8 (8) | 0.8 (8) | 0.4 (19) |
| Sunset, sunny day | 0 | 0 | 0 (1) |

**What the pictures show, and what is still off**
- **A** mends the colour: cream instead of pink, no white. The flat discs stay; "one glow" looks like a big peach sun,
  and the room turns evenly orange.
- **B** looks most like light: a bright middle, a soft way out, two lamps in a room that read as two, and the figures
  beside the light stay readable. Still off: a peach-mauve haze remains in the sky, though smaller; a little flat spot
  stays in the middle of a strong glow; where a red and a blue light meet, a faint curved edge shows (the brightest
  channel changes there).
- **C** has the finest golden lamp and the calmest sky, but the figures beside it get clearly darker (the fox at the
  lamp, the owl at the fire) and the room becomes gloomy. It departs furthest from the looks approved before.
- **In all three** the white moon core and the glow discs are as before, and by day a lamp's glow is nearly invisible.
  That is how a lamp in the sun behaves, and the fox no longer turns lemon yellow, but a story that plays `light:lamp`
  by day shows less.

## Round 2: variant D

C had the most natural lamp, but figures and rooms went too dark; B kept them readable, but one lamp still showed a flat
peach disc with a rim. D joins the two.

![Twelve scenes, four columns: now, B, C, D](light-overlap-research/round-2.jpg)

Rows: lamp, window and two fires; one lamp; campfire; drawn night camp; room; one strong glow; four coloured lights; a
drawn moon and a lamp; a pencil photo on grey-shaded paper; pitch black; a story's lamp glow by day; a drawn lamp by day.

**How it works**
- **Shape and mixing (shader):** as in C, each light takes a share of the night, and the shares never exceed the whole.
  The share is a wide soft body, `(1 − r²)²`, plus a small core, `1 ÷ (1 + 14 r²)`; it is nowhere flat and ends without
  an edge. The reach is 1.12 times today's radius.
- **Colour (shader):** the light's own colour at the source, deeper further out. Where lights of different colours meet,
  the brightness is held by a soft maximum of the channels, so the curved edge between red and blue is gone.
- **Glow sprites (`LightGlow`):** the core is laid over with `screen` instead of `plus`, in a deeper golden tone. A
  cut-out moon is drawn over its own halo, tinted by its light, with a small soft core: its strokes stay visible. The
  sun and the stars keep their glow as it is.
- **By day:** where nothing can get brighter, the light tints its place a little.

**Brightness near the lights** (mean brightness of a box around the figure, 0 to 255):

| Place | Now | B | C | D |
| --- | ---: | ---: | ---: | ---: |
| One lamp: fox | 83 | 65 | 56 | 67 |
| Room: boy / shelf | 69 / 158 | 54 / 119 | 47 / 93 | 56 / 111 |
| Night camp: boy / girl | 95 / 205 | 67 / 166 | 57 / 148 | 71 / 154 |
| Campfire: owl / hedgehog | 85 / 118 | 75 / 109 | 64 / 91 | 75 / 100 |
| One fire: fox | 105 | 95 | 78 | 87 |
| One strong glow: fox and owl | 120 | 89 | 70 | 82 |

So D is as bright as B or a little brighter at some distance from the light, and 7 to 8 % darker right beside it.

**White and change:** practically no white (≥ 250) is left in any night scene, at most 49 of 1.44 million pixels (the scene with two fires: now 2.41 %, B 0.68 %,
C 0.66 %). Sunset and sunny day stay as they are (1 step of 255 at most), pitch black nearly (mean change 0.8; up to 26
in the lamp's disc, which the capped sprite makes calmer).

**The fire's flicker** does not jump. Over 12 frames at 1/12 second, the largest step in the mean brightness of the sky
above the fire was 6.4 now, 5.4 in B, 3.6 in C and 2.6 in D. These are stills put in a row, not a film on a device.

**Grey paper:** the glow and the fire stay golden, the pencil lines stay readable, nothing turns white. D reaches
further over the sheet than C.

**Where D loses**
- **Against C:** the lamp's centre is a little paler and less bright (253, 237, 189 against 255, 255, 177), and the
  ceiling lamp's yellow strokes fade slightly under it. The tan haze in the sky is wider: with one lamp, 37 % of the sky
  is visibly lit, 28 % in C, 33 % in B and 36 % now. The darkest, calmest sky is C's.
- **Against B:** figures right beside a light are 7 to 8 % darker. Coloured lights lose character: where red, blue and
  green overlap, D turns to one cream field, and B shows them most clearly apart.
- **The drawn window** glows slightly green-yellow and a little stronger than in B and C.
- **A cut-out moon** is golden and smaller to the eye; whoever liked the bright white moon loses it. In the night camp
  the moon's spot is still whitish in every variant: its marked box lies beside the drawn moon, a fault of the scene.
- **Cost:** the most arithmetic of all (below).

**Cost.** Arithmetic operations per pixel with six lights, counted as in round 1: now 333, soft limit 376, B 544, C 426,
**D 662 (+99 %)**. The count adds up all branches, the night's, the pitch-black's and the spots'; a pixel runs one of them
per light, and a pixel out of a light's reach ends early. No new pass, texture or uniform. It compiles for Metal, Vulkan,
OpenGL ES, OpenGL ES 3 and SkSL. Two savings are open: the squared colours can come ready from Dart, and the soft maximum
can use fourth instead of eighth powers. The sprites: a lamp draws the same two images; a cut-out moon has two blurred
layers instead of three, plus one picture and one unblurred layer.

## As built
The owner, 2027-01-02: "1. yes", with three changes: coloured lights kept apart as in B, the lamp's middle a little
brighter, the glow in the sky smaller. The rules are in
[ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md), "Amendment (2027-01-02)".

![Now and as built: lamp, fire, four colours, two fires, moon, moon and lamp, kitchen, pitch black](light-overlap-research/as-built.jpg)

Each pair: left now, right as built.

| Measured | Now | B | C | D | As built |
| --- | ---: | ---: | ---: | ---: | ---: |
| One lamp: fox | 83 | 65 | 56 | 67 | 61 |
| Room: boy / shelf | 69 / 158 | 54 / 119 | 47 / 93 | 56 / 111 | 51 / 102 |
| Campfire: owl / hedgehog | 85 / 118 | 75 / 109 | 64 / 91 | 75 / 100 | 69 / 97 |
| One fire: fox | 105 | 95 | 78 | 87 | 84 |
| One strong glow: fox and owl | 120 | 89 | 70 | 82 | 75 |
| Sky visibly lit by one lamp | 36 % | 33 % | 28 % | 37 % | 32 % |
| Largest flicker step above a fire | 6.4 | 5.4 | 3.6 | 2.6 | 2.0 |
| Arithmetic per pixel, six lights | 333 | 544 | 426 | 662 | 502 |

- Sunset and the sunny day change by one step of 255 at most, pitch black by 1.0 on average (28 at most, in the lamp's
  disc). Practically no white (250 and more) is left in the night scenes: at most
  31 of 1.44 million pixels. A moon still shines through a figure or a cloud in front of it, as before.
- The smaller glow costs brightness: figures beside a light are 6 to 16 % darker than in B, and brighter than in C.
- The lamp's very middle is a little brighter than D's and still paler than C's (253, 239, 198). More would wash out the
  strokes of a drawn lamp, which are fainter than today already.
- The drawn window is warm now: its glow is deeper, so the blue night no longer turns it green.
- The arithmetic fell because the squared colours come from Dart, the soft maximum uses fourth powers, and the spots' and
  the dark's falloff share one function. It is a count; what it costs on a device is [below](#on-the-emulators).

**The drawn moon.** The owner: "I noticed that the moon was glowing on one pic but didnt really spread light and was also
not the source of the shadow." A plain night had no moonlight at all: the moon's halo was a picture of its own, and the
shadow came from the lamp. A drawn moon now gives a plain night a gentle cool light (0.15, a moonlit night has 0.34),
soft shadows away from it and a wide halo.
The first built shadows were right in direction but flat: with the moon 18 % from the picture's edge the tip moved 7 % of
the figure's height. It moves 47 % now (88 % with a low moon, none with a moon in the middle). At dusk it gives 0.10 and only a faint shadow under the feet. In the blue hour
the sky is still too light for it. A figure has one shadow, its strongest light's. A fire of the effects lights figures
but casts no shadow, as before, so beside it the moon's faint shadow shows.

## On the emulators
2027-01-02, Android 14, the real shader on OpenGL ES, a phone (Pixel 7) and a tablet (Pixel Tablet, 2560 × 1600 px, 60 Hz).
The frames are in [effects](effects.md#the-lights-that-take-a-share-on-the-android-tablet-emulator-2027-01-02).

- **Speed: nothing lost at the tablet's own size.** 56 cases, two runs per build: +0.8 frames in 4 s on average. The
  heaviest scene went from 214.5 to 241 frames.
- **The first build was slower, and the cause was not the shader.** The heaviest scene lost a tenth of its frames (at four
  times the pixels a third). Switched off one by one, the shader and the moon's light cost nearly nothing; the glows over
  the lamp, the window and the moon did, because they were drawn with `BlendMode.screen`. Where the GPU can't read the
  picture back, Impeller copies the whole of it for each such draw. The same light in two plain draws (`modulate`, then
  `plus`) needs no copy, and the blurs of a cut-out light are now drawn once instead of in every frame (and
  anew in small steps only while its strength changes; that part came after the measurement, with pixel-equal pictures
  once it has settled).
- **The picture stayed the same:** 30 scenes before and after that change differ by at most 0.3 of 255 on average, and by
  3 to 14 in a handful of pixels inside a moon or a lamp. No step back to variant B was needed.
- **Same look as on the host.** Four night scenes, photographed on the tablet and in the picture test: the two without a
  fire differ by 0.2 and 0.3 of 255 on average. The two with fires differ by 2.3 and 4.3, where the flames and their
  flicker are at another moment; beside the fires the colours are equal.
- **The moon lights a plain night there too:** in the kitchen story, played as outdoors, the sun travels to 184°, then the
  moon in the window takes over (73°, strength 0.15) and lights the child.

## Recommendation: D

D has no disc, no rim and no white core, it keeps the figures about as readable as B, and its fire is the calmest. The
price is the arithmetic, so it goes in only after a measurement on the tablet emulator; if a slow tablet loses frames, B
with D's sprites is the fallback. Before the build, one thing is worth another try: keeping coloured lights further
apart, by mixing less of the deeper colour where their hues differ.

**It changes approved looks:** every lamp, candle and fire at night becomes golden and softer, and a drawn moon golden
instead of white. The work is the plan below with D in place of B; its step 3 is prototyped now.

## Round 1's recommendation: B

It repairs all three causes in the shader, keeps the figures readable, leaves every picture without a lamp or a fire
unchanged, and gives lamps and fires at night the falloff our pitch black already has.

**It changes approved looks:** every lamp, candle and fire at night, a single one too, becomes warmer and narrower, and
a lamp's glow by day nearly vanishes. Sunset and sunny day stay the same to the pixel, pitch black almost (8 steps at
most).

**Cost on a slow tablet.** No new pass, texture or uniform. Arithmetic operations per pixel with six lights, counted in
the compiled SPIR-V: now 333, soft limit 376 (+13 %), A 405 (+22 %), B 544 (+63 %), C 426 (+28 %). B's number counts
its night and its pitch-black branch, of which a pixel runs one, so the real rise is smaller. An empty light slot ends
early, and slow devices get three or four lights. This is a count, not a frame rate: B must be measured on the tablet
emulator before it goes in. All variants compile for Metal, Vulkan, OpenGL ES, OpenGL ES 3 and SkSL.

**Goldens:** the committed stage goldens are drawn without shader filters, so a change of the shader alone leaves them
as they are. They change if the fallback follows, or with D's sprites where a
golden shows a glowing lamp, window or moon.

**The work, one small plan (size S to M):**
1. B into `stage_grade.frag` in place of the soft limit, its branches tidied, the faint edge between coloured lights
   smoothed (limit by a soft maximum of the channels); the Dart copy in `soft_light_limit_test.dart` rewritten.
2. The fallback for devices without shader filters and the rule that picks the lights worth a slot
   (`practical_choice.dart`) get the same falloff, so they do not drift apart; the goldens of the fallback.
3. The glow sprites: cap the additive core of `LightGlow` so a moon keeps a pale yellow and a lamp's disc blends into
   its light. Prototyped in round 2 (D). Without it the white cores stay.
4. Lights cases of "Measure all" on the phone and tablet emulators; the lights device tests; new pictures for the owner.

**Open for the owner:** D or B; whether the golden moon is right; whether the faint glow of a lamp by day is enough.

## Not checked
No real phone or tablet, only Android emulators on the Mac's GPU. The pictures are stills; the flicker of a fire was looked
at frame by frame, not as a film. All numbers are set by eye on made-up drawings; the grey paper is a made-up photo too. D's sprites
were not tried with a story's other glows (a magic glow on a figure is not changed).

## How to repeat it
As built: `KRITZEL_LIGHT_PICTURES=<folder> flutter test --enable-impeller test/eval/looks/light_pictures_test.dart`. The
variants' shader texts and the script that swapped them in (`test/eval/looks/light_variants/`) are in the history at commit
`8a96995e`. Made-up drawings only.

## Sources
1. NVIDIA, [GPU Gems 3, chapter 24, "The Importance of Being Linear"](https://developer.nvidia.com/gpugems/gpugems3/part-iv-image-effects/chapter-24-importance-being-linear)
2. Godot, [Viewport, `use_hdr_2d`](https://docs.godotengine.org/en/stable/classes/class_viewport.html)
3. Godot, [Environment and post-processing, tonemap modes](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html)
4. Google, [model-viewer, tone mapping](https://modelviewer.dev/examples/tone-mapping)
5. M. Taylor, [Tone mapping](https://64.github.io/tonemapping/) (formulas of Reinhard, Hable, ACES)
6. Khronos, [PBR Neutral: specification](https://github.com/KhronosGroup/ToneMapping/blob/main/PBR_Neutral/README.md) and [code](https://github.com/KhronosGroup/ToneMapping/blob/main/PBR_Neutral/pbrNeutral.glsl)
7. Epic, [Auto exposure in Unreal Engine](https://dev.epicgames.com/documentation/en-us/unreal-engine/auto-exposure-in-unreal-engine) (read as a search summary only)
8. B. Karis, [Real Shading in Unreal Engine 4, course notes 2013](https://blog.selfshadow.com/publications/s2013-shading-course/karis/s2013_pbs_epic_notes_v2.pdf), equation 9
9. S. Lagarde, C. de Rousiers, [Moving Frostbite to PBR, course notes 2014](https://seblagarde.wordpress.com/wp-content/uploads/2015/07/course_notes_moving_frostbite_to_pbr_v32.pdf), equation 26
10. Khronos, [glTF KHR_lights_punctual](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_lights_punctual/README.md)
11. N. Lisitsa, [Point light attenuation](https://lisyarus.github.io/blog/posts/point-light-attenuation.html)
12. Godot, [2D lights and shadows](https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html)
13. Godot 4.4, [`canvas.glsl`, `light_blend_compute`](https://github.com/godotengine/godot/blob/4.4-stable/servers/rendering/renderer_rd/shaders/canvas.glsl)
14. Unity, [2D light blending](https://docs.unity.com/en-us/engine/current/manual/unity2d/2d-urp/2d-index/2d-light-blend-modes) and [HDR emulation scale](https://docs.unity3d.com/Packages/com.unity.render-pipelines.universal@15.0/manual/HDREmulationScale.html)
15. Unity, [`CombinedShapeLightShared.hlsl`](https://github.com/Unity-Technologies/Graphics/blob/master/Packages/com.unity.render-pipelines.universal/Shaders/2D/Include/CombinedShapeLightShared.hlsl)
16. Phaser 3.88, [`Light.frag`](https://github.com/phaserjs/phaser/blob/v3.88.2/src/renderer/webgl/shaders/src/Light.frag)
17. Defold forum, [Simple 2D lighting](https://forum.defold.com/t/simple-2d-lighting/14545) (read as a search summary only)
18. Godot forum, [2D light not to overexpose](https://forum.godotengine.org/t/2d-light-not-to-overexpose/134024)
19. A. Gooch and others, [A Non-Photorealistic Lighting Model for Automatic Technical Illustration, 1998](https://users.cs.northwestern.edu/~bgooch/PDFs/gooch98.pdf) (read as a search summary only)
20. J. Mitchell, M. Francke, D. Eng, [Illustrative Rendering in Team Fortress 2, 2007](https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf)
21. H. W. Jensen and others, [Night Rendering, 2000](https://users.cs.utah.edu/docs/techreports/2000/pdf/UUCS-00-016.pdf)
22. Wikipedia, [Color temperature](https://en.wikipedia.org/wiki/Color_temperature) (read as a search summary only)
