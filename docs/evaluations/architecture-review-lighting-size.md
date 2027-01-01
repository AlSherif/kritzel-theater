---
type: Evaluation
title: "Architecture review of the lighting code's size and structure"
description: "Focused review (owner, 2026-12-31) of the part theater/lighting at fc16576c (PR #306), where it passes its size mark with 6,068 of 6,000 lines: raise the mark or extract? Answer: extract, keep the mark. The part holds two subjects that only meet in the stage: the scene's look (scene look layer and drawn clouds, 1,335 lines) and the drawn lights, steps and shadows. Moving the first into a part scene_look, a pure move tried against the boundary checker, leaves about 4,700 lines. The proposed move of the window rules into effects/domain is not recommended. 8 findings (2 medium, 5 low, 1 trivial), per-frame work by reading only, nothing measured."
tags: [evaluation, architecture, review, theater, lighting, size-marks, windows, performance, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2026-12-31T18:00:00Z }
---

# Architecture review of the lighting code's size and structure
Status: review done 2026-12-31. It reports only; what goes into `TASKS.md` or a plan, and every size mark, is the
owner's decision. Carried out since (owner, 2026-12-31: "as recommended"): S1, S7 and S8 on 2026-12-31, S2 to S4 on
2027-01-01 ([theater, "Lights"](../modules/theater.md#lights)). Open: S5 (with plan B's fire) and S6 (when `stage`
needs room).

**Question** (owner, 2026-12-31): "make an architecure review to see how to optimize the lighting code and if we should
raise the limit or sensibly extract parts."

**Reviewed code:** commit `fc16576c`, the head of PR #306 (`feat/window-light`) at the time of the review. All paths
are under `lib/features/theater/` and all line numbers belong to that commit. The branch changes after it (the beam's
width at the window), which the review does not cover. Read against
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md), ADR-0036, ADR-0037, the page
[theater](../modules/theater.md) and the review ["Lights & stage"](architecture-review-lights-stage.md) (H3, H8).

## Recommendation
**Extract, and keep the mark at 6,000.** Move the scene's look into its own part `scene_look`: `SceneLookLayer`,
`DrawnClouds` and the cloud values, 1,335 lines. `lighting` drops to about 4,700. It is a pure move along a seam the code
already has, with no change in behaviour.

Do it as a small plan of its own after PR #306 and `feat/design-settings-theater` are merged and before plan B
"Effect pieces and props". PR #306 need not wait: a mark only warns, and its PR names this cut.

Then, before the next work on windows, give the windows one owner and split `stage_lights.dart` inside the part. That is
for clarity and does not lower the count. The shadows are the named cut after that.

The proposed move of the window rules into `effects/domain` is not recommended.

## What is in the part
6,068 lines: `presentation/` 5,611, `domain/` 398, the two entries 59, no `data/`. About 4,470 are code, the rest
comments and blank lines.

| Subject | Files | Lines |
| --- | --- | --- |
| Drawn lights | `stage_lights.dart` 1,835, `stage_light_source.dart` 62 | 1,897 |
| The scene's look | `scene_look_layer.dart` 969, `drawn_clouds.dart` 198, `stage_cloud.dart` 168 | 1,335 |
| Lighting steps and effects | `lighting_steps.dart` 871, `light_twins.dart` 93 | 964 |
| Shadows | `stage_shadows.dart` 656 | 656 |
| Light on figures | `sprite_light.dart` 209, `figure_light_glow.dart` 148, `contour_glows.dart` 63, `figure_lighting.dart` 54 | 474 |
| Wiring and ports | `stage_lighting.dart` 285, `lit_sprite.dart` 52, `lit_backdrop.dart` 48, `stage_setting_reader.dart` 15 | 400 |
| Covers over painted sky bodies | `sky_patch.dart` 153, `plate_sky_cover.dart` 130 | 283 |

**Growth.** 3,011 lines when the part was made (2026-12-26), 5,150 before the stars, sky bodies and windows of
2026-12-30/31, 6,068 now. Of the last 918 lines, 512 went into `stage_lights.dart` and none into the scene's look.

**What changes together** (53 commits on the theater since the part exists): `stage_lights.dart` changed in 22,
`scene_look_layer.dart` in 14, both in 8. The ten commits that added stars, sky bodies and windows changed
`stage_lights.dart` each time and `scene_look_layer.dart` never. `stage_lights.dart` changes most often with
`stage/presentation/stage_effect_player.dart` (12 of 22).

**Is the size a symptom?** Partly. The part holds two subjects (S1), and one file and one concept inside it have
outgrown their shape (S2, S3). The boundaries themselves are sound: nothing imports `stage`, the ports are narrow and
the rig has one writer.

## Findings
Sizes as in the earlier reviews (XS, S, M, L).

| Id | Severity | Finding | Fix | Size |
| --- | --- | --- | --- | --- |
| S1 | medium | The part holds two subjects that only meet in the stage | Part `scene_look` | S |
| S2 | medium | The windows' light is one concept in four files of three parts, with two drawers of shafts | One owner in `lighting` | S–M |
| S3 | low | `stage_lights.dart` has 1,835 lines and about nine jobs | Split inside the part, with S2 | M |
| S4 | low | "Does this drawn body show?" is written several times, and one copy misses the sky cover | Use `_Source.shown` everywhere | XS |
| S5 | low | `LightingSteps` keeps nine parallel maps under one key | One object per key | S |
| S6 | low | The player in `stage` decides how light effects light | Move to `lighting`, after S1 | M |
| S7 | low | `lighting` has a mark but no named next cut | Name it in the docs | XS |
| S8 | trivial | The comment for `PlateSkyCover` sits on `drawingPixels` | Move it | XS |

### S1 — Two subjects in one part
**Evidence.** `SceneLookLayer` resolves a scene's look and writes the rig (ADR-0036, L2). No other file in `lighting`
uses it: `TheaterGame` builds it and the effect player calls it. It imports `effects`, `looks`, `weather` and, from its
own part, only `stage_cloud.dart`. `DrawnClouds` is used only by the stage's backdrop. The lights learn about the look
through the grade and through functions `TheaterGame` passes them. The single link inside the part is
`StageLighting`, which also loads the drawings' clouds (`stage_lighting.dart` 211–252).
**Proposed fix.** The part `scene_look` → `effects`, `looks`, `weather`. `lighting` and `stage` may use it; `lighting`
needs it only for the cloud values, through its model entry. `theater` then has seven parts.
**Tried:** the move was made in a scratch copy and checked with `check_boundaries.py`: 0 violations, no cycle,
`lighting` 4,707 lines, `scene_look` 1,349 with its entries, `theater_game.dart` 1,240 of 1,250. The copy was not
compiled or tested, and it is deleted.

### S2 — The windows' light has no single owner
**Evidence.** About 640 lines: the look rule in `effects/domain/window_light.dart` (161), what is asked, the patches and
the shafts' place in `stage_lights.dart` (about 300; 1042–1148 and 1405–1610), the room's own shafts in
`lighting_steps.dart` (72; 722–790), the asked shafts in `stage_effect_player.dart` (108; 460–565).
Both drawers build the same `DirectedLight` (spread 18, priority −1): `lighting_steps.dart` 761–771 and
`stage_effect_player.dart` 536–546. The lights must subtract the shafts someone else draws to keep "at most two"
(`stage_lights.dart` 1566–1571), and they show three members only so that the player can place its shafts
(`windowBoxes`, `windowBoxOf`, `windowShaftColour`).
**Proposed fix.** One class in `lighting` (for example `WindowLights`) holds the requests, the patches and all shafts.
The player passes only what the story asks for: strength, colour, hard edge, target. It would also be the place for a
house's windows once the scan cuts them as parts (`TASKS.md`).

### S3 — `stage_lights.dart` does about nine jobs
**Evidence.** Drawn sources and their glows, where things are, hiding and covers, the key from a drawn sun or moon, the
windows, the night's stars, the practicals, the cast shadows' lights and what the probe reads. 1,835 lines, the longest
hand-written file in the app.
**Proposed fix.** With S2, split by job into classes with their own state: the drawn source (about 250 lines), the
windows (about 330), the night's stars (about 200). About 1,050 lines stay. No `part of` files: they would shorten
the file without separating its state. Rules that need no component (where a shaft lands, which sun counts twice, which
claim on the sky wins) go to `lighting/domain` in the same step. The part's count stays the same or grows slightly.

### S4 — One question, several answers
**Evidence.** `_Source.shown` (60) counts a painted body's sky cover. `_drawnBodies` (897–903), `_mildSun` (1727–1733)
and `suns` (1773–1778) ask `item?.opacity ?? 1` instead, which is always 1 for a painted body. `_mildSun` also asks
`_shows('sun')`; `suns` does not. So `suns` appears to report a painted sun that its cover hides at night, against its
own comment. Only the probe and tests read `suns`; no visible fault was found. From reading, not run.
**Proposed fix.** One predicate on `_Source`, with a test for a covered sun.

### S5 — Nine maps for one thing
**Evidence.** `lighting_steps.dart` 92–116: washes, beams, pools, casts, practicals, halos, keys, lifts and flashes, all
by the same effect key. `endEffectWash` (322) ends each in turn, except a lightning's flashes, which play to their end on
purpose.
**Proposed fix.** One object per key that holds what the effect gives, ended in one place, with that exception kept. Best when plan B adds
fire's light there.

### S6 — Light decisions in the stage's player
**Evidence.** `stage_effect_player.dart` (1,013 lines) turns an asked light into practicals, keys and casts
(`_lightOf`, 566–784), and holds the windows, stars, halo and shade: about 450 lines about light.
**Proposed fix.** Move them behind one class in `lighting`. Only after S1: `lighting` would then be at about 5,200.

### S7 — No named next cut
**Evidence.** [theater](../modules/theater.md) names the cut for `effects` and for `stage`, none for `lighting`.
**Proposed fix.** The S1 plan records the shadows as the next cut and gives `scene_look` a mark (suggestion: 2,000,
the owner's decision).

## The options compared
| Option | Moves | `lighting` after | Effort | Risk | Verdict |
| --- | --- | --- | --- | --- | --- |
| Raise the mark only | 0 | 6,068 | none | S1 to S3 stay, and the next feature passes the new mark | No |
| Window rules into `effects/domain` | about 60–90 | about 5,980–6,010 | XS | low | No |
| Pure rules into `lighting/domain` | about 150–250 | unchanged | S | low | With S3, not for the count |
| Split `stage_lights.dart` inside the part | about 780 | unchanged or slightly more | M | medium: shared state per frame | Second step |
| **Part `scene_look`** | **1,335** | **about 4,700** | **S** | **low: a pure move** | **First step** |
| Part for the shadows | 656 | about 5,410 | M | medium | The next cut, later |
| Part for the drawn lights or windows | 300–1,900 | 4,200–5,800 | L | high: steps, practicals and lights change together | No |

- **Window rules into `effects/domain`.** `effects` would hold them without needing them: of the other parts, only
  `lighting` and `stage` use `window_light.dart`. The move gains almost no room and repeats what H3 found, `effects` as the
  place for everything. The existing `window_light.dart` can stay; S2 may bring it to `lighting/domain`.
- **The shadows.** `StageShadows` needs `LitSprite` from `lighting`, and the lights need `CastLight` from
  `effects/domain/cast_shadow.dart`. The part would sit above `lighting`, `cast_shadow.dart` would be split, and the wiring
  would move to `stage`. Possible, but more arrows for half the lines.

**Planned work.** Plan B's second plan names `lighting/presentation/drawn_clouds.dart` for a family's cloud piece; the
path becomes `scene_look/presentation/drawn_clouds.dart`. Its first plan adds fire's light to `lighting_steps.dart` and
needs the room S1 makes. Picture zones changes little in `lighting`; its follow-up on the rig's sky and ground belongs to
`scene_look`.

**The cut in `theater/stage`** (the part `captions`, named when `feat/design-settings-theater` passes 9,000 lines) does
not affect this one: neither moves a file of the other. Both edit `architecture-rules.json`, the
diagram in `theater.md` and imports in the stage, so do one after the other. Do not relieve `stage` through S6 before S1.

## Per-frame work, from reading
Nothing was measured, so no speed-up is claimed. The tablet runs of 2026-12-25 found the raster thread to be the limit,
not the Dart code ([effects](effects.md)).

**Clearly wasteful**
- `PlateSkyCover.render` (`plate_sky_cover.dart` 93–129) builds a new image shader, matrix and blur every frame for each
  covered body, although only its opacity changes. With a dozen painted stars by day that is a dozen blurred
  rectangles a frame. Build them once per size, or bake the soft edge into the patch.

**Worth measuring**
- A room's own shafts: `DirectedLight.render` (`effects/presentation/directed_light.dart` 88–145) draws each through a
  blurred layer. Since PR #306 up to two run all the time in a room by day, at every detail level, while ADR-0037 turns
  blurred glows off at `minimal`. No tablet run with them was found.
- `FigureLightGlow._silhouette` (`figure_light_glow.dart` 127–147) redraws and blurs the figure's art once or twice per
  glowing figure and frame. `ContourGlow` bakes its blur once and could be the model.

**Small, tidy with S2 and S3**
- `_roomWindows` runs twice a frame, for the patches and for the shafts. Each asked shaft filters and sorts all windows
  again (`stage_effect_player.dart` 515–550).
- `_windowOff` finds a window's key by filtering all sources, per window (`stage_lights.dart` 361, 1083).
- `_skyClaim` copies and reverses its map on each call, even when empty (676–682).

**What a measurement must show.** By the frames rule in [effects](effects.md): "Measure all" on the low-end tablet, the
mean of two runs per build in the order baseline, branch, branch, baseline, with the frames each lab delivers compared,
and at least 30 frames per second in every case. It needs a room with two windows by day and a drawing with many painted
stars by day.

## Order
1. Merge PR #306 with S1 as its named cut.
2. After `feat/design-settings-theater` and its `captions` cut: S1 with S7 and S8, before plan B.
3. Add the two cases above to the next tablet run; change the sky cover, and the shafts if the frames ask for it.
4. Before the next work on windows: S2, S3 and S4. S5 with plan B's fire. S6 when `stage` needs room again.

## Checks run
- `python3 scripts/check_boundaries.py` at `fc16576c`: 0 violations; past their marks: `theater/lighting` 6,068 (6,000)
  and `stories/writing` 9,457 (9,000). Again on the scratch copy with S1: 0 violations, `lighting` under its mark.
- Line counts with `wc -l`, co-change from `git log` without merges from `2ffe50bc` to `fc16576c`.
- `okf_validate.py docs`: conformant, with the bundle's known warnings.
- Not done: builds, tests, device runs. The splits in S2, S3 and S6 are estimates from reading.
