---
type: Evaluation
title: "Overlapping lights: how engines keep them from burning out, and three ways for our stage"
description: "Research and prototypes (M5, 2027-01-02, 0 USD) after the owner found the soft light limit better but not quite right: what 3D and 2D engines do with many lights, what is wrong in our shader and where it comes from, and three variants photographed with the real shader in the same scenes. Recommended: variant B, adding in linear light with a hot core and a soft tail."
tags: [evaluation, theater, lighting, shader, research, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-02T02:30:00Z }
---

# Overlapping lights: how engines keep them from burning out, and three ways for our stage

The owner on the pictures of the [soft light limit](effect-looks.md#the-soft-light-limit-2027-01-02), 2027-01-02:
"they look better but not quitr right. Please research how 3d lighting engines usually solve these issues, or other 2d
enginrs with live lighting."

**Short answer.** Engines add lights in linear light, let them fall off from a small hot core into a long tail, and
bend the sum softly to the screen's white at the very end. Our shader does none of the three: it adds screen (sRGB)
values, its lamps are flat discs, and until now the sum was cut off. The soft limit repaired only the third point.
**Recommended: variant B**, which does all three in the same pass. The owner decides; nothing is merged.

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
| **White core** of the drawn moon, the yellow-white discs at a lamp and at the owl's magic glow | **Glow sprites above the shader** (`LightGlow` and the figures' glow, drawn with additive blending). No shader variant touches them: 0.66 to 0.79 % white pixels remain in every column after the first |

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

## Recommendation: B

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
as they are. They change only if the fallback follows.

**The work, one small plan (size S to M):**
1. B into `stage_grade.frag` in place of the soft limit, its branches tidied, the faint edge between coloured lights
   smoothed (limit by a soft maximum of the channels); the Dart copy in `soft_light_limit_test.dart` rewritten.
2. The fallback for devices without shader filters and the rule that picks the lights worth a slot
   (`practical_choice.dart`) get the same falloff, so they do not drift apart; the goldens of the fallback.
3. The glow sprites: cap the additive core of `LightGlow` so a moon keeps a pale yellow and a lamp's disc blends into
   its light. Not prototyped here. Without it the white cores stay.
4. Lights cases of "Measure all" on the phone and tablet emulators; the lights device tests; new pictures for the owner.

**Open for the owner:** B, or C's golden colour with B's brightness; and whether a lamp by day should stay visible
(then the limit by day starts higher).

## Not checked
No device or emulator run and no frame rate. The pictures are stills; the flicker of fires was not watched. The numbers
1.8, 6 and 0.8 are set by eye on made-up drawings; real photographs with grey paper were not tried.

## How to repeat it
`python3 test/eval/looks/light_variants/light_variants.py <folder>` swaps each variant's `.glsl` into the shader, runs
`test/eval/looks/light_pictures_test.dart` with the real shader and puts the shader back. Made-up drawings only.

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
