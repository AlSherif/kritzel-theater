---
type: Plan
title: "M5 · Lights & stage · 3/8 · Lit figures, shadows in the ambient's colour and detail by device speed"
description: "Third plan of the batch: every figure gets a lit edge and a lit and a far half from the rig's key (one small light map baked per sprite, drawn with a colour matrix, no layer and no shader per figure); cast shadows remove the key only, so they take the ambient's colour; and the stage measures its own raster times and plays at one of three detail levels (full, lean, minimal) that switch the shadows' fallbacks, the lit edge and the particle counts (ADR-0037). The low-end tablet's shadow cases must fit its 18.2 ms frame at lean."
tags: [plan, theater, lighting, figures, shadows, performance, devices, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
contract_version: 3
plan_id: lit-figures-and-shadows
milestone: M5
batch: "Lights & stage"
revision: 1
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 3/8 · Lit figures, shadows in the ambient's colour and detail by device speed

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 3. Inputs:
- the lights round's model (report 4.1): "Figures get a lit edge on that side (about 5 px at 1600×900, key colour,
  45 %) and are 12 % brighter on the lit half, 22 % darker on the far half. Cast shadows remove the key, not the
  ambient, so a shadow takes the ambient's colour"; "at blue hour and darker, figures are 8 % brighter than the
  backdrop";
- the owner, 2026-12-25: "moving shadows"; the coordinator's task: "the shadows' fallbacks should switch on by
  measured device speed";
- the low-end tablet ([effects](../evaluations/effects.md#a-real-low-end-android-tablet-2026-12-25)): 55 Hz,
  shadows 19.6–24.0 ms raster p90, heavy combinations 28–40 ms; plan shadows' unbuilt fallbacks (half-resolution
  bakes, oval contact shadows beyond four figures);
- [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) and
  [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md) (proposed with this batch).

Mode **detailed**: how every figure is drawn, and a device preference that changes rendering.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").

**When and where:** after plan 2 is merged; worktree `../kritzel-theater-next`, branch
`feat/lit-figures-and-shadows` from `origin/main`.

## Outcome and scope
- **Outcome:**
  - a figure standing in a key light shows a thin bright edge on the key's side, is a little brighter on that half
    and darker on the other; the edge moves round the figure as the sun travels;
  - a shadow on the ground has the ambient's colour (blue at sunset, never grey or black);
  - from blue hour on, figures stay 8 % brighter than the backdrop, so thin pencil figures read at night;
  - the stage plays at `full`, `lean` or `minimal` detail, chosen from its own measured frame times and kept per
    device.
- **Acceptance:**
  - unit tests: the light map's weights by arc (left, overhead, right, mirrored sprite); `DetailBudget`'s table; the
    meter's rule (windows of 120 frames, 0.9 of a frame steps down once, never up within a show, three good shows
    step up, a new app version steps up once);
  - widget tests at phone and tablet sizes, portrait and landscape: with a key from the left the probe reports each
    figure's light (`side`, `strength`), with `cloudy` weather none; at `lean` a scene with five figures has four
    silhouette shadows and one oval; at `minimal` no figure has a light map and every shadow is an oval;
  - `integration_test/shadows_test.dart` and `lights_stage_test.dart` pass at a pinned `lean` and at `full` on
    Android phone and tablet in CI, and report the level through the probe;
  - cost: iPad simulator, `full`: the shadows lab's cases within their numbers of plan 2's run + 1.0 ms raster p90.
    Low-end tablet (the coordinator's run): at `lean` every shadows case and every rig case at or under 18.2 ms
    raster p90; at `minimal` every "Measure all" case except the cap combinations.
- **Non-goals:** a family-facing "detail" setting (ADR-0037); the weather particles' own levels (plan 5 reads the
  budget this plan defines); normal maps; a figure lit by practical lights from their side (the practicals light
  figures through the grade as they light the picture).

## Repository and architecture
**The figure's light map** (`effects/presentation/sprite_light_map.dart`, beside `shadow_silhouette.dart`): baked
once per sprite when its image is ready, at half the sprite's resolution (a quarter at `lean`): an image whose
channels are weights, R = lit from the left, G = lit from the right, B = lit from above, A = the sprite's alpha. A
weight is the edge (the alpha minus the alpha shifted 5 stage pixels away from that side, × 0.45) plus the half ramp
(a linear ramp across the sprite's box toward that side, × 0.12). Drawing a lit figure is the sprite, then:

1. the map with `BlendMode.plus` through a `ColorFilter.matrix` whose alpha row is
   `strength × (max(cos arc, 0), max(−cos arc, 0), sin arc)` over R, G, B and whose colour is the key's: the lit
   edge and the lit half;
2. at `full` only, the map again with `BlendMode.srcOver` and a matrix that takes the opposite side's ramp as black
   at 0.22 × strength: the far half.

No `saveLayer`, no fragment shader per figure; the key's arc and colour change two matrices, so the moving sun costs
nothing more. A mirrored sprite (`sprite_turn.dart`) swaps R and G. The lighting part sets it through the port:
`LitSprite.light = FigureLight(arc, colour, strength)` (null: none), next to `lightGlow`; `FigureComponent` draws.
The 8 % lift from blue hour on is a `ColorFilter` scale on the sprite's paint (the figure's existing paint, no
extra draw).

**Shadows in the ambient's colour** (`lighting/presentation/stage_shadows.dart`): the baked silhouette is drawn with
`BlendMode.multiply` and a colour filter to `ambient(y at the feet) ÷ (ambient + key × falloff)` per channel, at the
shadow's alpha; under the grade that leaves drawing × ambient where the shadow lies (ADR-0036). The mild contact
shadow uses the same colour at its own alpha.

**Detail by measured speed** (ADR-0037):

```dart
// effects/domain/stage_detail.dart (pure)
enum StageDetail { full, lean, minimal }
final class DetailBudget {
  final double shadowBakeScale;   // 1, 0.5, — (ovals)
  final int silhouetteShadows;    // unlimited, 4, 0: figures beyond it get an oval
  final FigureLightDetail figureLight; // edgeAndHalves, edgeOnly, none
  final double particleFactor;    // 1, 0.6, 0.35
  final bool glints;              // true, false, false (glints, splashes)
  final bool blurredGlow;         // true, true, false
  final int practicals;           // 6, 4, 3
  static DetailBudget of(StageDetail level);
}
StageDetail nextDetail(StageDetail now, List<double> rasterMs, double frameMs); // one window
StageDetail startDetail({StageDetail? kept, String? keptVersion, required String version, required int goodShows});
```
`stage/presentation/stage_pace.dart` (`StagePace`): registers `SchedulerBinding.addTimingsCallback` while a show
plays, reads the refresh rate from `FlutterView.display` (60 when unknown), applies `nextDetail` at a scene change
or after a window without a running one-shot, and writes the level through `stage/data/stage_preferences.dart`
(`theater.stage.detail`, `theater.stage.detail.version`, `theater.stage.detail.goodShows`). `TheaterGame` hands the
`DetailBudget` to `StageLighting` and `StageEffects`; `TheaterProbe.detail` reports it; a `TheaterScreen` parameter
pins it for tests and the labs. Tests and `flutter test` have no frame timings: the level stays where it starts.

```mermaid
flowchart LR
  timings["engine frame timings"] --> pace["StagePace (new): windows of 120 frames"]
  pace --> prefs[("StagePreferences (changed): detail, version, good shows")]
  pace --> budget["DetailBudget (new, effects/domain)"]
  budget --> shadows["StageShadows (changed): bake size, ovals, the ambient's colour"]
  budget --> figures["FigureComponent (changed): the light map draws"]
  budget --> effects["StageEffects (plan 5 reads it)"]
  rig["LightRig (plan 2)"] --> shadows
  rig --> figures
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. How a figure is lit | A baked light map and colour matrices | No layer or shader per figure: an `ImageFilter.shader` per figure is a layer each, the class of cost the tablet shows at 28–40 ms; works in `flutter test` without Impeller; animates with the arc for free. Rejected: a fragment shader per sprite, normal maps | ADR-0036 option 3, the tablet's numbers |
| 2. Shadow colour | Multiply by ambient ÷ (ambient + key) | Exactly "removes the key"; one image draw as today | lights round 4.1 |
| 3. Levels | `full`, `lean`, `minimal`, measured (ADR-0037) | A fixed budget wastes the iPad or fails the tablet; a device list can't be kept | ADR-0037 |
| 4. When the level changes | At a scene change or after a calm window; never up within a show | No pop in the middle of an effect; no flapping | ADR-0037 |
| 5. No setting for families | Developer labs and tests can pin it | The stage should just play well; a setting comes only if device checks ask for it (a `TASKS.md` line) | isaqb |
| 6. The first show on a slow device | Starts at `full` until the first window is measured | About two seconds; the kept level avoids it afterwards. Rejected: a benchmark at app start (delays the first screen) | ADR-0037 |
| 7. Figures on the plate (not cut out) | Not lit individually | They are part of the picture; the rig lights the picture | scope |

## Tasks
### T1 — The detail rule and the meter
- `effects/domain/stage_detail.dart`, `stage/presentation/stage_pace.dart`, the three preference keys,
  `TheaterProbe.detail`, the pin on `TheaterScreen`, `StageSettingsSection` untouched.
- Check: `flutter test test/features/theater/effects/stage_detail_test.dart` (new),
  `test/features/theater/stage/stage_preferences_test.dart`.

### T2 — Shadows: colour and fallbacks
- `StageShadows`: the multiply colour; bakes at `shadowBakeScale`; ovals beyond `silhouetteShadows` (the nearest
  figures to the key keep their silhouettes) and for all at `minimal`; a re-bake only when the level changes.
- Check: `stage_shadows_test.dart`, `stage_shadows_screen_test.dart` (phone and tablet), `cast_shadow_test.dart`.

### T3 — The light map and the lit figure
- `sprite_light_map.dart`; `FigureLight` and the port's setter; `FigureComponent` draws per the budget; the 8 % lift;
  `StageLighting` sets each figure's light from the rig each frame the key changed.
- Check: `test/features/theater/effects/sprite_light_map_test.dart` (new: weights on a synthetic sprite),
  `stage_lights_screen_test.dart`, `speaker_cue_test.dart` (the speaker's glow and the lit edge together).
- Stop if: the light map's two draws cost more than 1.0 ms raster p90 for eight figures on the simulator: fall back
  to the edge only at `full` and report.

### T4 — Measure, docs, delivery
- "Measure all" per level on the iPad simulator; the labs get a level picker; the numbers into
  [effects](../evaluations/effects.md) ("Detail levels"); the tablet's run by the coordinator, pending in the PR
  until it exists.
- Docs: `docs/modules/theater.md` ("Detail levels", the figure's light), `docs/effects-catalog.md` (a column for
  what each renderer does per level, filled for shadows and the figure's light), ADR-0037 set to accepted with the
  batch's approval, an ADR-0030 note in its amendment "Shadows" (the key replaces the low sun and the moon), the
  glossary ("Detail level"), `TASKS.md` (the tablet follow-ups of 2026-12-25 on shadows closed or updated),
  `docs/log.md`.
- Batch pipeline; next branch `feat/light-sources-and-shapes`.

## Verification
All gates of CLAUDE.md "Build & test"; `shadows_test`, `lights_stage_test`, `sample_stories_test` and
`speaker_cues_test` on Android phone and tablet in CI. Deferred: the owner's look at lit figures on a phone and a
tablet; the tablet's "Measure all" at each level; whether `lean` is reached by itself on the VALE tablet within the
first scene.

## Authority
Repository edits in `lib/features/theater/**`, `tool/story_player/**`, `test/**`, `integration_test/**`, `docs/**`,
`TASKS.md`. Three new `shared_preferences` keys of `theater` (device preferences, no migration; an unknown value
reads as none). No dependency, no paid request. VCS writes as the batch pipeline describes. Blocking questions:
none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25; ADR-0037: the rule pure
in the bottom part, the meter in `stage`, the level a device preference and never story data). Submitted for the
owner's approval with the batch.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"); revision 1 stands. Pitch black no
longer uses this plan's light map (plan 4, revision 3: a contour glow of its own).

## Execution notes (nonbinding)
- Start 2026-12-27 on `feat/lit-figures-and-shadows` from `origin/main` 6ad1de07 (PR #230 merged; baseline 3c1156a5,
  the newer commits are plans 1 and 2, which this plan builds on), with plan 2's Done commit (c432fc11). No files had
  local changes before the first edit.
- T1 done: `effects/domain/stage_detail.dart` (`StageDetail` with `up`/`down`, `FigureLightDetail`, `DetailBudget.of`,
  `nextDetail`, `startDetail`, `goodShow`, `goodShowsAfter`, `p90`), `stage/presentation/stage_pace.dart`
  (`StagePace`), `StagePreferences.detail()`/`setDetail` (`theater.stage.detail`, `.version`, `.goodShows`),
  `TheaterScreen.detail` (the pin), `TheaterProbe.detail`, `TheaterGame.detail` and `calmForDetail`,
  `StageEffects.detail` (read by plan 5) and `bursting`. Decisions: the app version is a constant `stageAppVersion`
  that a test keeps equal to `pubspec.yaml`'s (no `package_info_plus`: the plan allows no dependency); a "one-shot" is
  a scene change, pan, travel or a sparkle burst; the meter notices a scene change at the next batch of frame
  timings; a show left early counts as no good show but keeps a step down; nothing is written when no window was
  measured (`flutter test`, very short shows).
- T2 done: `StageShadows`: a key's shadow (and the mild one) multiplied by `shadowTintAt` (new in `light_rig.dart`:
  ambient ÷ (ambient + key × falloff) at the feet, the shader's encoded channels and smoothstep); bakes at
  `shadowBakeScale` (`ShadowSilhouette.bake(side:)`); ovals beyond `silhouetteShadows`, nearest to the casting light
  first (a key without a place: from its side); a re-bake only when the bake size changes; `ovals`, `paintOf`.
  Decision (in the plan's spirit, Decision 2): the drawn alpha is the black shadow's alpha divided by how much the
  tint darkens (capped at 1), so a shadow darkens as much as before but never past removing the key; at the plan's
  literal alpha the noon shadow would have darkened 3 % instead of 20 %. A lamp's or beam's shadow stays black (the
  formula removes only the key; under the grade it takes the pool's colour, darker). The oval is one shared baked
  silhouette (64 px), drawn halfway along the shadow's lie.
- T3 done: `effects/domain/figure_light.dart` (`FigureLight`, `figureLightOf`, `lightMapWeights`, `nightLiftOf`,
  `FigureLightTuning`), `effects/presentation/sprite_light_map.dart` (`SpriteLightMap`: the bake on the GPU through
  layers, an opaque weight map masked by the art's alpha; `litMatrix`, `farMatrix`), the port's `light`,
  `lightDetail`, `nightLift`, `lighting/presentation/figure_lighting.dart` (`FigureLighting`, mounted by the game,
  sets every figure each frame; the figure compares), `FigureComponent`'s `_LitLayer` over the art and mouth.
  Decisions: the strength is the key's shining ÷ 0.3 (morning, afternoon, evening and the moon light fully, noon
  about half); only a key with real shadows lights figures (not snow's soft one); sky bodies and self-glowing light
  figures are neither lit nor lifted; the far half is the lit channel turned around (`k·A − k/0.12·R`, the matrix's
  clamp keeps the lit edge undarkened), so one map serves both passes; lean bakes without the ramps (edge only) at a
  quarter; the 8 % lift eases in between darkness 0.40 and 0.50 (sunset 0.40, blue hour 0.52), on the art's and the
  mouth's paint (placeholders keep theirs). Tests: `stage_detail_test`, `stage_pace_test`, `sprite_light_map_test`,
  `figure_lighting_test`, `lit_figures_screen_test` (12 sizes × levels), the new cases in `stage_shadows_test`,
  `light_rig_test`, `speaker_cue_test`, `stage_preferences_test`; theater and tool tests 785 passed, analyze clean,
  boundary check 0 violations.
- T4 docs: `docs/modules/theater.md` (Lights: the figure's light, "Detail levels", the shadows in the ambient's
  colour; "Image lifecycle": half-size bakes, the shared oval, light maps; "For tests"), `docs/effects-catalog.md`
  (three rows under the stage's own light, a "Detail levels" table with a column per level), the glossary (Figure's
  light, Detail level), ADR-0037 (already accepted; a note on what was built), ADR-0030's amendment "Shadows" (a note:
  the key replaces the low sun, the moon and the corner sun), `TASKS.md` (the plan's line and the tablet's shadow
  follow-up ticked; the family setting stays the "Later" line that exists), `docs/log.md`. Gates: format, analyze,
  full `flutter test` (4876 passed, 31 skipped), boundaries, SPDX, licences, website and store texts, OKF validator
  (conformant, 5 known warnings).
- `/code-review` medium: six findings; fixed with tests: at `lean` a figure keeps its silhouette until another stands
  8 % of the stage width nearer the light (no swapping while two walk past each other); a faint key's shadow fades
  (alpha ÷ max(removed, 0.02)) instead of being cut at 0.02; the night lift drops its filter on reaching 1; the
  meter follows a new refresh rate; the lab's "measured" menu item works (a null value counted as a cancel).
  Not taken: "multiply over a transparent destination outside the picture": the shadows draw inside the grade over
  the opaque scenery, and the opening mask covers everything beside the picture.
- Android emulator (Pixel 7, API 36, cold boot, animations off, `--flavor play`): `shadows_test` passed (2 tests).
- Android emulator: `lights_stage_test` passed too (2 tests, full and lean). Both device tests ran before the modulate
  change below (a draw path, no probe or test change); CI runs them on it.
- T4 measured: "Measure all" on the iPad Pro 13-inch (M5) simulator, alternating before (light-rig's build) and
  after, six runs; numbers in [effects](../evaluations/effects.md), "Detail levels". Found: the shadows' multiply
  blend cost 0.8 to 1.5 ms raster p90 per case with key shadows (at every level; it reads the destination back);
  decided: draw the tint as `BlendMode.modulate` with `ShadowSilhouette.tintMatrix` (the same picture, pixel-tested
  in `shadow_silhouette_test.dart`): per case at most +0.5 ms over the baseline (noise), the shadows within plan
  2's numbers + 0.4 ms; the light map's stop rule not hit (about 0.3 ms for six lit figures). The levels barely
  differ on the simulator; the low-end tablet's run per level is pending (the coordinator, the owner's device).
- Merged `origin/main` (8f09dda8, PR #232 round-1-variants): one conflict in `docs/log.md` (both lines kept);
  analyze clean, `test/eval` 179 passed.
- Push intent: push `feat/lit-figures-and-shadows` and open the PR (no merge; the coordinator watches CI).
- Pushed `feat/lit-figures-and-shadows` at ce0b8143; PR #233 (https://github.com/AlSherif/kritzel-theater/pull/233);
  runs: CI 52115247043, Platform 52115247094 (CLA 52115247055 passed). Not merged; the coordinator watches CI.
  This note stays local (no notes-only push).
- Done: merged 2026-12-27 as PR #233 (merge commit a9f50d60); the low-end tablet's "Measure all" per level and the owner's look at lit figures and tinted shadows are open (device checks). Not to be resumed.
