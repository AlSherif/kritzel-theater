---
type: Plan
title: "M6 · Single plan · The figures' light owned by lighting"
description: "Review 'Lights & stage' H5, before the basic figure animation: the part lighting owns each figure's light (the light map, the glow, the contour glow, the night lift, a sky body's fade) as one object, SpriteLight, that the figure mounts at one hook; the port LitSprite shrinks from 20 members with five setters to 11 read-only ones with one art reference; FigureComponent stops baking and drawing the light map. No visual change, proved by exact stage goldens taken before the change and by the device tests; the low-end tablet's 'Measure all' before and after."
tags: [plan, review-fixes, theater, lighting, stage, ports, goldens, performance, m6]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T12:00:00Z }
contract_version: 3
plan_id: figure-light-owned-by-lighting
milestone: M6
batch: "Single plan"
revision: 2
approval: "approved by the owner 2026-12-30, revision 1 with all five recommended answers"
mode: detailed
baseline: a5425480
---
# M6 · Single plan · The figures' light owned by `lighting`

Ticket: none. TASKS.md, M6: "Before the basic figure animation: the figures' light owned by `lighting`". Source: the
[architecture review](../evaluations/architecture-review-lights-stage.md) of the batch "Lights & stage", finding H5
("the `LitSprite` port runs both ways"), accepted by the owner on 2026-12-28 with the review's other findings ("doing
H5 before the figure animation"). Written on 2026-12-29 after the owner's "feel free to already write the additional
plans for which all necessary conditions have already been met."

**Approval:** approved by the owner on 2026-12-30. The answers to the five questions were "1. As recommended",
"2. Okay", "3. Explain in more detail", "4. As recommended" and "5. Okay". After the coordinator's explanation of
question 3, the owner answered "Yes" to "Should the figure create its own light, as recommended?". So the plan runs now,
alongside "Themes & design". The tablet's "Measure all" runs before the merge, on the baseline and the branch the same
day: the coordinator asks the owner to connect the tablet when the branch is ready. The figure builds its light. A sky
body's fade and the contour glow's bake move too. The seven exact goldens stay. Revision 2 changes no task. It records
the approval and uses the figure roles' words of 2026-12-30: scenery is still a cut-out figure, drawn as part of the
background. It also notes the owner's rule of the same day: no migrations until the public release. This plan changes
no format, so the rule does not affect it.

Mode **detailed**: the port between two parts of `theater` changes shape, a CI workflow gains a job, and the proof
that nothing looks different needs its own design. No new module, part or arrow, no data moving, no story, stage set,
scan or looks format change, no new package, no user-facing string. **Size: M** (5 tasks, about a day and a tablet
run). **Budget: 0 USD** (no AI call). **Executes on Opus** (a technical plan; no design or writer task in it).

**When and where:** at once (owner, 2026-12-30), alongside the batch "Themes &
design" (question 1), in its own worktree `../kritzel-theater-h5` from `origin/main`, branch
`feat/figure-light-owned-by-lighting`. It shares `TASKS.md`, `docs/log.md`, `docs/plans/index.md` and
`docs/modules/theater.md` with other running work: chain the PRs (merge one, rebase the other), never in parallel.

## Outcome and scope
1. **`lighting` owns a figure's light.** A new class `SpriteLight` in `lighting` holds everything the lights do to one
   figure: the key's light map (the lit edge and halves), the glow behind the art, the contour glow's strength and
   bake, the night lift on the art's paint, and how much of a sky body shows. `lighting` writes to its own object, not
   to the figure.
2. **The figure mounts it at one hook.** `FigureComponent` builds one `SpriteLight` from its art, puts its two layers
   into the layer that turns and mirrors the art (one under the art, one over it) and fades by the value the light
   reports. It no longer bakes, draws or stores any light.
3. **The port is read-only.** `LitSprite` keeps the geometry (`role`, `isMounted`, `stageBounds`, `absolutePosition`,
   `currentWidth`, `currentHeight`, `lift`, `view`, `mirror`), one art reference (`art`) and the hook (`light`): 11
   members, no setter (20 with five setters today).
4. **Nothing looks different.** Seven stage frames, taken as exact golden files from the code before the change,
   still match after it; the device tests of the lights, the shadows, the mouths and the rainbow pass unchanged.
5. **Nothing gets slower.** "Measure all" on the low-end tablet, run the same day on the baseline and on the branch,
   keeps ADR-0037's acceptance (at least 30 frames a second for every case) and shows no case slower than the run's
   noise.

**Not in this plan:**
- figure parts, the animation and any change to what a figure is (the basic figure animation's plans);
- props and scene figures on the stage, and the key the lights find a lit thing by (today a role; see "What later
  plans meet");
- `LitBackdrop`, which also hands out Flame components (`items`, `lightItems`): H5 names it as evidence, its fix is the
  figure's port only;
- the shadows' silhouette bakes, which stay in `StageShadows` and read the art reference;
- the speaker cue's own glow and dimming (`_Glow`, `setDimmed`), which belong to `stage`;
- any tuning of a light, glow or shadow value.

## Repository and architecture
Working directory: the repository root. Flutter 3.50, Flame. Paths under `lib/features/theater/`.

**Today (baseline `a5425480`).**
- `lighting/presentation/lit_sprite.dart`: `LitSprite`, 20 members. `lighting` writes five of them every frame:
  `FigureLighting.update` sets `lightDetail`, `light`, `nightLift`; `StageLights._hideSkyBodies` sets `visibility`;
  `StageLights._contourGlows` sets `contourGlow`; `StageLights._castGlows` writes `lightGlow.glow` and `.boost`.
- `stage/presentation/figure_component.dart` (956 lines): constructs `FigureLightGlow` (a `lighting` class), holds
  `light`, `_lightDetail`, `_nightLift`, `contourGlow`, sets the lift's `ColorFilter` on the art's and the mouth's
  paint, and bakes and draws the `SpriteLightMap` in its private `_LitLayer`. Its turn layer's children are, back to
  front: `lightGlow`, `_glow` (the speaker cue), the art, the mouth, `_lit`; `_TurnLayer.renderTree` fades by
  `visibility` and dims by `brightness` in one `saveLayer`.
- `lighting/presentation/contour_glows.dart`: `ContourGlows` (above the grade) keeps each figure's baked `ContourGlow`
  in a map by role and reads `figure.contourGlow`, `artComponent`, `artSize`, `visibility`.
- `lighting/presentation/stage_shadows.dart` reads `artComponent`, `artSize`, `visibility` and the geometry.
- `stage/presentation/theater_probe.dart` reads `figure.light`, `figure.lightMapped`, `figure.contourGlow`.
- The bakes live in `effects/presentation/` (`SpriteLightMap`, `ContourGlow`, `ShadowSilhouette`) and stay there.
- Size marks (`architecture-rules.json`): `theater_game.dart` 1,238 of 1,250, `stage` 7,824 of 9,000, `lighting`
  4,977 of 6,000. `lighting` imports nothing of `stage` (`parts.theater`).

**After.** New file `lighting/presentation/sprite_light.dart` with two classes, exported by `lighting/lighting.dart`:

```dart
/// What draws a figure, as the lights read it. Read-only for everyone but [SpriteLight]'s lift.
final class SpriteArt {
  const SpriteArt(this.component, this.size, {this.overlays = const []});
  final PositionComponent component;      // anchored at its centre at 0,0; may have children (a figure in parts)
  final Vector2 size;                     // its size at size 1 (stage units)
  final List<PositionComponent> overlays; // drawn over the art as part of the picture (the mouth)
  void paint(ui.Canvas canvas);           // the art in its own box (0,0)–(size), children included
}

/// The light on one figure. `lighting` writes it; the figure only mounts it.
final class SpriteLight {
  SpriteLight(this.art, {required double Function() mirror});
  final SpriteArt art;

  // The hook (what the figure uses):
  PositionComponent get behind;  // the glow; under the art
  Component get over;            // the light map; over the art and its overlays
  double get visibility;         // 0..1, the figure fades by it

  // Written by `lighting` only:
  FigureLight? key;              // FigureLighting
  FigureLightDetail detail;      // FigureLighting; a change releases the map
  double nightLift;              // FigureLighting; a colour scale on the paints of art + overlays
  double? contourGlow;           // StageLights
  FigureGlow? glow; double glowBoost; bool reduceMotion;   // StageLights
  set visibility(double value);  // StageLights, clamped 0..1

  // Read by the probe and tests:
  bool get mapped;               // a baked light map is held
  FigureLightGlow get glowLayer; // tests (level, shownStrength, colourNow)
  ContourGlow contour({required double sigma, required double scale}); // ContourGlows; baked on first use per scale
}
```

`LitSprite` after the change:

```dart
abstract interface class LitSprite {
  RoleId get role;
  bool get isMounted;
  ui.Rect get stageBounds;
  Vector2 get absolutePosition;
  double get currentWidth;
  double get currentHeight;
  double get lift;
  SpriteView get view;
  double get mirror;
  SpriteArt get art;      // replaces artComponent and artSize
  SpriteLight get light;  // the hook; replaces lightGlow and the five setters
}
```

**Binding rules.**
- **Same draws, same order.** The turn layer's children stay, back to front: `light.behind`, the speaker cue's glow,
  the art, the mouth, `light.over`. `behind` is today's `FigureLightGlow` (same size, anchor and priority -2); `over`
  draws what `_LitLayer` draws, with the same bake scales (0.5 with halves at full, 0.25 at lean, none at minimal) and
  `mirrored: mirror() < 0`.
- **The night lift** keeps its code: the same skip of steps under 0.001, the same matrix, `null` at 1. It is set on
  every `HasPaint` among `art.component`, `art.overlays` and their descendants (today: the art and the mouth), at the
  moment the value changes. This is the one write through the art reference; no other code sets `colorFilter` on a
  figure's art.
- **Visibility.** `_TurnLayer` reads `light.visibility` in place of its own field; the `saveLayer` and its matrix stay.
- **Lifetimes.** `over`'s `onRemove` releases the light map and the contour glow's bake (today: `FigureComponent.onRemove`
  and `ContourGlows`' map by role); a figure that comes back bakes again at its first lit draw. A new detail level
  releases the map; a new contour scale re-bakes the glow. `SpriteLightMap.baked` still counts one bake per figure and
  level.
- **`SpriteArt.paint`** draws `component.renderTree` after a translation by half the size, as `SpriteLightMap.bake`,
  `ContourGlow.ofArt` and `ShadowSilhouette.ofArt` already do. The glow's silhouette uses it in place of
  `_art.render`, so an art component with children draws whole. For today's art (a sprite or the placeholder, no
  children) both draw the same pixels; the goldens prove it.
- **Dependency direction.** `lighting` still imports nothing of `stage`; `stage` imports `SpriteArt`, `SpriteLight` and
  `LitSprite` from `lighting/lighting.dart`. `FigureLightGlow` leaves the entry's `show` list (no other part names it
  any more); `FigureGlow` stays only if another part still names it.
- **Who writes.** No file under `lib/features/theater/` outside `lighting/` assigns a member of a `SpriteLight`; a guard
  test checks it (T4).
- **`theater_game.dart` is not edited** (12 lines under its mark). The figure builds its light in its constructor, so
  the game's `_figure` needs no change.

The slice, with what changes:

```mermaid
flowchart LR
  subgraph stage_["stage"]
    FC["FigureComponent"]:::changed
    TL["_TurnLayer (fade, dim)"]:::changed
    PR["TheaterProbe"]:::changed
  end
  subgraph lighting_["lighting"]
    LS["LitSprite (port, 11 read-only members)"]:::changed
    SA["SpriteArt"]:::new
    SL["SpriteLight"]:::new
    FL["FigureLighting"]:::changed
    ST["StageLights"]:::changed
    CG["ContourGlows"]:::changed
    SH["StageShadows"]:::changed
  end
  subgraph effects_["effects"]
    BK["SpriteLightMap, ContourGlow, ShadowSilhouette"]
  end
  FC -->|implements| LS
  FC -->|builds once, mounts behind and over| SL
  TL -->|reads visibility| SL
  PR -->|reads key, mapped, contourGlow| SL
  LS -->|art| SA
  LS -->|light| SL
  FL -->|writes key, detail, nightLift| SL
  ST -->|writes glow, visibility, contourGlow| SL
  CG -->|reads contourGlow, draws its bake| SL
  SH -->|bakes silhouettes from| SA
  SL -->|bakes the map and the contour glow from| SA
  SL --> BK
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed. Every arrow between the two parts points from `stage` to `lighting`.

## The proof that nothing looks different
**Golden files, exact.** A new test `test/features/theater/stage/lit_figures_golden_test.dart` plays scenes on a
`TheaterGame`, renders a frame into a picture (as `figure_lighting_test.dart`'s `render` and
`theater_game_test.dart`'s `toImage` do) at 800 × 450 pixels and compares it with a PNG in
`test/features/theater/goldens/`. The figures are sprites drawn in code (made-up shapes with inner detail and
transparent parts; no fixture photo, no real drawing) and one placeholder figure. The frames:

| Golden | Scene | What it pins |
| --- | --- | --- |
| `lit-morning-full` | morning, the key from the left; three sprite figures, one of them mirrored, one from above; one placeholder | the lit edge and both halves, the mirror swap, the placeholder's map |
| `lit-morning-lean` | the same at `lean` | the edge only, the quarter-size bake |
| `lit-morning-minimal` | the same at `minimal` | no map, ovals |
| `night-lift-glows` | night; a talking figure with its mouth open, a lamp figure glowing by its light word, a role with a magic glow step, advanced 1 s | the lift on art and mouth, both glow kinds mid-fade |
| `pitch-black-contours` | pitch black for an adult audience; three figures, one speaking, a torch | the contour glows, the speaker's stronger one, the fade near a light |
| `dusk-sky-body-fade` | a change from day to night stopped part-way; a sun figure and a moon figure | a sky body's fade through the turn layer |
| `dimmed-sunset` | sunset; a spotlight cue on one figure, the others dimmed | the dim and the light map together |

Reduced motion on and fixed time steps (`game.update` with constant `dt`), so a frame is the same in every run.

- **Exact comparison.** The look's goldens allow 0.5 % of the pixels to differ; a lit edge on three figures is about
  0.2 % of a frame, so that tolerance would hide exactly what this plan must not change. These goldens compare with
  tolerance 0. `test/support/golden.dart` gains what that needs (a golden folder and a tolerance per call; the look's
  goldens keep theirs).
- **Linux is the reference** (the rule of `test/support/golden.dart`): the committed files are written by the
  workflow `goldens.yml` on Linux **from the baseline code**. The first pushed commit of the branch holds only the
  test, the harness change and the workflow change; the workflow's files are committed before any `lib/` change is
  pushed. CI's `checks` (Linux) then compares every later commit with them.
- **Locally** (macOS, where the comparison is skipped) the executor writes the same frames with
  `KRITZEL_GOLDEN_PREVIEW=build/golden-preview/before` at the baseline and `…/after` at the head and compares the two
  folders byte for byte (`cmp`); the result goes into the execution notes and the PR.
- A golden that differs after the change is a bug in the change. The files are never rewritten after T1; they stay
  in the repository as the guard the figure animation's plans build on.

**Device tests, unchanged.** `integration_test/lights_stage_test.dart`, `lights_samples_test.dart`, `lights_weather_test.dart`,
`lights_rainbow_test.dart`, `shadows_test.dart` and `mouths_test.dart` read the probe (`figureLights` with `mapped`,
`contourGlows`, `shadows`, `lights`) and screenshots on the Android phone and tablet emulators, with the shader
filters the unit tests lack. Their assertions are not edited; only code that names a removed member changes.

## Performance
The change moves state and two render methods between classes: the draws, their order, the bakes and the per-frame
writes stay the same, so the expected difference is none. It is measured all the same, because the figures' light
is on every frame of every show.

- **Where:** the low-end tablet of ADR-0037 (VALE V10E, 55 Hz), profile build of the developer lab
  (`python3 scripts/dev_build.py apk --lab -d <serial>`), "Measure all" (about eleven minutes, 118 cases, the built
  stage's at `full`, `lean` and `minimal`), as on 2026-12-28
  ([effects](../evaluations/effects.md#lights--stage-on-the-low-end-tablet-2026-12-28)).
- **Two runs the same day:** the baseline (`origin/main` at the branch point), then the branch head, the tablet
  cooled and charged alike; the numbers of 2026-12-28 are from older code and are not the comparison.
- **Acceptance:** (a) ADR-0037 as the owner set it: every case delivers at least 30 frames a second, the cap
  combination counted as it was on 2026-12-28 (116 to 120 frames in 4 s); (b) no built-stage case delivers more than
  5 % fewer frames than in the baseline run, and no lab's median raster p90 is more than 1 ms above the baseline's.
  A case past (b) is run again once on both builds before it counts.
- **Who and when:** the tablet is the owner's; the coordinator runs both builds with the owner's go, before the
  merge (question 2). The executor can't run it and reports it as pending until then.
- **Record:** a section "The figures' light owned by `lighting` (date)" in `docs/evaluations/effects.md` with both
  runs' table, and one line in this plan's execution notes.
- **Without the tablet** the executor checks what a unit test can: `SpriteLightMap.baked` and the contour glow's bakes
  still count one per figure and level (existing tests), and no new `saveLayer`, picture or image is created per frame
  (code review of T2).

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Who builds a figure's light | The figure builds `SpriteLight(art, mirror:)` in its constructor and exposes it as `LitSprite.light` | The light is in the figure's tree from its first frame, so no frame differs; `theater_game.dart` (12 lines under its mark) stays untouched; a figure built alone in a test has its light. Rejected: `lighting` creating the light for whatever `figures()` holds and calling `mountLight` (the review's wording): Flame mounts a child one tick after it is added, so a figure's first frame could lack its lit edge, and the game would need a call to avoid it | architecture check P1; owner's question 3 |
| 2 | Where the state lives | In `SpriteLight`; the figure keeps none | H5's point: the component must not carry the lights' state | review H5 |
| 3 | The hook's shape | Two layers, `behind` and `over`, and a read-only `visibility` | The art sits between the glow and the light map, so one component can't hold both unless the figure puts its art inside a `lighting` component, which would take the figure's layer order away from it | architecture check P2 |
| 4 | A sky body's fade | `visibility` moves into `SpriteLight`; the turn layer reads it | It is a value `lighting` writes every frame; left on the port it would stay a setter. The fade is still drawn by the figure's one `saveLayer`, so it costs nothing new | architecture check P3; owner's question 4 |
| 5 | The contour glow's bake | Held by `SpriteLight`, released with the figure; `ContourGlows` only draws | One owner per figure for everything baked from its light; `ContourGlows` loses its map by role and its identity check | architecture check P3; owner's question 4 |
| 6 | The night lift | A colour filter on the paints of the art, its overlays and their descendants, set by `SpriteLight` | "No extra draw" (ADR-0036): a `saveLayer` or a second pass per figure at night would cost raster time the low-end tablet doesn't have. The walk covers a figure in parts without the figure listing its paints | architecture check P4 |
| 7 | The art reference | `SpriteArt(component, size, overlays)` with `paint(canvas)` through `renderTree` | One reference in place of `artComponent` and `artSize`; `renderTree` draws children, which a figure in parts needs, and equals `render` for today's art | architecture check P5 |
| 8 | The shadows | Stay in `StageShadows`, reading `figure.art` | The task keeps "one read-only art reference for the shadows' bakes"; a shadow is cast onto the stage, not drawn in the figure's tree | TASKS.md line |
| 9 | Guarding the direction | A test that fails when code outside `lighting/` assigns a member of a figure's light | Dart has no part-private setter across files; without a check the next figure-like component would write the light itself | architecture check P6 |
| 10 | The record | The module page, a dated note in ADR-0023's amendment that names the ports; no new ADR | A port inside one module, no new arrow, part or contract | architecture check P7 |
| 11 | The goldens | Exact, Linux, written from the baseline code, kept afterwards | See "The proof"; the look's tolerance would hide a lost lit edge | owner's question 5 |

## What later plans meet
Two plans are being written in parallel and the animation follows; none is changed here.
- **Plan B "Effect pieces and props"** (its props, default props and prop steps `show`, `appear`, `vanish`, `open`):
  a prop that stands on the stage as its own piece and should get the lit edge, the night lift, a contour glow and a
  cast shadow implements `LitSprite` (11 read-only members) and builds a `SpriteLight`; it copies no light code. The
  open point is the **key**: `lighting` finds lit things through `Map<RoleId, LitSprite> Function() figures` and asks
  by role (`castsNone(role)`, `roleLight(role)`, the glow steps' `role:<id>`). A prop has no role. Plan B decides
  whether a prop gets an id of its own in that map or its own list; this plan keeps the role. The effect looks (fire,
  dust, impact, trails "each lighting the stage") are practical lights of the rig and don't touch a figure's light.
  If plan B's props ran before this plan they would have to implement today's 20-member port with its setters, so
  this plan should be merged first (question 1).
- **"Figure roles follow the story"** (scenery, scene figure, main actor): a scene figure that is its own piece and
  moves and speaks is the same case as a prop: the port and the hook fit, the key is open (a scene figure outside the
  cast has no role). Scenery (still a cut-out figure, drawn as part of the background) is lit with the background by the grade and needs no light of its own; once the story casts it, it is a scene figure. A canvas
  backdrop's items (`LitBackdrop.items`) are not lit by the key today; whether scene figures are is that plan's
  decision. A painted figure the story casts is a `FigureComponent` already and keeps its light.
- **The basic figure animation:** the art may become a component with children; `SpriteArt.paint` and the three
  bakes draw it whole. Open for that plan: the light map and the contour glow are baked once from the pose at the
  first lit draw, so a part that moves far needs either a light per part (`SpriteLight` takes any component as art)
  or a re-bake; the lift is set when its value changes, so a part added later gets it at the next change; the
  speaker cue's glow (`_Glow` in `stage`) still draws `art.render` and needs the same switch to `renderTree`.
- All three and this plan edit `TASKS.md`, `docs/plans/index.md` and `docs/log.md`: chain the docs PRs.

## Tasks
Tasks are internal steps of one PR. After each, append a line to "Execution notes (nonbinding)" and commit.

### T1 — The goldens, from the baseline code
- Behavior: the seven frames of "The proof" as a test; exact comparison on Linux, skipped with a note elsewhere.
- Paths: `test/features/theater/stage/lit_figures_golden_test.dart` (new), `test/features/theater/goldens/*.png`
  (new, from the workflow), `test/support/golden.dart` (`expectGolden` or a sibling for a `ui.Image`: an optional
  golden folder and tolerance; the look's calls unchanged), `.github/workflows/goldens.yml` (a second job or steps:
  `flutter test --update-goldens test/features/theater/stage/lit_figures_golden_test.dart`, read back once, artifact
  `stage-goldens`; path triggers for the new test and folder; actions pinned by SHA as they are), adjacent test
  helpers.
- Order: write the test and the harness with no `lib/` change; write the local frames
  (`KRITZEL_GOLDEN_PREVIEW=build/golden-preview/before flutter test test/features/theater/stage/lit_figures_golden_test.dart`);
  look at each PNG (the lit edge, the glows, the contour glows and the fade must be visible in it, else the frame
  proves nothing); commit; push this commit alone; run the workflow (it runs on the PR by its paths, or
  `gh workflow run goldens.yml --ref feat/figure-light-owned-by-lighting`); download `stage-goldens`
  (`gh run download <id> -n stage-goldens`); commit the PNGs. Note the push and the run id in the execution notes
  before and after.
- Depends on: nothing.
- Check: the workflow's read-back step passes; `flutter test test/features/theater/stage/lit_figures_golden_test.dart`
  locally (renders, comparison skipped on macOS); `test/architecture/no_real_drawings_guard_test.dart` passes.
- Stop if: two Linux runs of the unchanged code write different PNGs (the frames are not deterministic: find the
  moving part and fix the test, never add a tolerance without recording why and how large a lit edge it could hide);
  a frame can't show its effect without the shader filters (replace the frame by one that can, and say so).

### T2 — `SpriteArt` and `SpriteLight` in `lighting`
- Behavior: the two classes of "Repository and architecture"; `_LitLayer`'s render moves into `over`;
  `FigureLightGlow` becomes `behind` with `SpriteArt.paint` in its silhouette; the lift's code moves unchanged; the
  contour glow's bake with its scale; releases in `over.onRemove`. Nothing uses them yet.
- Paths: `lib/features/theater/lighting/presentation/sprite_light.dart` (new),
  `lighting/presentation/figure_light_glow.dart`, `lighting/lighting.dart` (exports),
  `test/features/theater/lighting/sprite_light_test.dart` (new: the map baked once per level and released; the lift's
  filter on art and overlay, dropped at 1, the small-step skip; `visibility` clamped; the contour bake per scale; a
  composite art's children drawn by `paint`).
- Depends on: T1 (so the goldens are from untouched code).
- Check: `flutter test test/features/theater/lighting`; `python3 scripts/check_boundaries.py` → 0 violations.
- Stop if: `SpriteLight` needs anything from `stage`.

### T3 — The port, the figure and the lights switch over
- Behavior: `LitSprite` as specified. `FigureComponent`: builds `SpriteArt(art, artSize, overlays: [mouth if any])`
  and `SpriteLight`, children order as in the binding rules, `_TurnLayer` reads `light.visibility`; removed:
  `lightGlow`, `light` (the key), `lightDetail`, `lightMapped`, `nightLift`, `contourGlow`, `visibility`'s setter,
  `_LitLayer`, the map's release in `onRemove`, the glow's `reduceMotion` line (`StageLights` sets
  `light.reduceMotion` with the glow). `FigureLighting`, `StageLights` (`_hideSkyBodies`, `_castGlows`,
  `_contourGlows` and the four `visibility` reads), `ContourGlows` (draws `figure.light.contour(...)`, keeps `baked`
  for tests as a view over the figures), `StageShadows` (`figure.art`, `figure.light.visibility`), `TheaterProbe`
  (same readouts, read from `figure.light`) follow. Tests and `tool/` callers that name a removed member read it from
  `figure.light`; no assertion changes its expected value.
- Paths: `lighting/presentation/lit_sprite.dart`, `figure_lighting.dart`, `stage_lights.dart`, `contour_glows.dart`,
  `stage_shadows.dart`; `stage/presentation/figure_component.dart`, `theater_probe.dart`;
  `test/features/theater/**` (`lit_sprite_port_test.dart`'s fake first: it shrinks to the 11 members),
  `integration_test/*` and `tool/story_player/*` where they name a removed member. **Not** `theater_game.dart`.
- Depends on: T2.
- Check: `flutter test test/features/theater`; the local frames again into `build/golden-preview/after` and
  `for f in build/golden-preview/before/*.png; do cmp "$f" "build/golden-preview/after/$(basename "$f")"; done` → no
  output; `wc -l lib/features/theater/stage/presentation/figure_component.dart` (expected about 885; record it).
- Stop if: a frame differs and the cause is not a mistake in the move (a draw that can't be kept identical is a
  decision for the owner, with both pictures); `theater_game.dart` would have to change by more than its 12 free
  lines.

### T4 — The guard and the docs
- Behavior: a guard test `test/architecture/sprite_light_writes_test.dart`: no file under `lib/features/theater/`
  outside `lighting/` assigns to a member of a figure's light (with a self-test that it finds one), and
  `lit_sprite.dart` declares no setter. Docs through `document-with-okf` as an impact check:
  `docs/modules/theater.md` (the `lighting` row: the port's 11 members, `SpriteArt`, `SpriteLight`; the level-2
  diagram's `lighting` label; "The figure's light", "Lights" and the pitch black paragraph where they name
  `LitSprite.light`, `LitSprite.contourGlow` or `FigureComponent` drawing the map; the sizes after this plan by
  `wc -l`), a dated note in `docs/architecture/adr/0023-theater-performs-stories-keep-formats.md` beside "Ports, not
  components" (the port is read-only since this plan, the light is `lighting`'s object), `docs/architecture/architecture.md`
  §11 where it names the port, `docs/log.md`,
  `docs/plans/index.md`, `TASKS.md` (the line ticked with what was built).
- Depends on: T3.
- Check: `flutter test test/architecture`; `python3 scripts/check_boundaries.py` (0 violations, no new `PAST MARK`;
  the diagram agrees); `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`.

### T5 — Gates, device tests, the tablet and delivery
- Project gates, from the repository root: `flutter pub get`,
  `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`,
  `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`,
  the OKF validator.
- Device tests: `lights_stage_test.dart`, `lights_samples_test.dart`, `lights_weather_test.dart`,
  `lights_rainbow_test.dart`, `shadows_test.dart`, `mouths_test.dart`, `sample_stories_test.dart` on the Android phone and tablet emulators if one is
  available (`--flavor play`, cold boot, animations off); CI's `platform` runs the whole suite on both in any case. A
  Dart-only change: no local iOS run, the nightly run covers iOS.
- The tablet run of "Performance": pending until the coordinator has run it; its numbers go into
  `docs/evaluations/effects.md` and the PR before the merge (or after it, by the owner's answer to question 2).
- Delivery (CLAUDE.md "Batch pipeline", single plan): push the branch, PR from `pr-summary` with head-commit links,
  `/code-review` at medium effort with confirmed findings fixed (unfixed ones listed), CI green (`checks`,
  `platform`), merge with a merge commit, delete the branch, pull `main`, the `Done` line.

## Verification
| Acceptance | Check |
| --- | --- |
| `lighting` owns the light, the figure holds none (Outcome 1, 2) | T2's unit tests; T3's removed members; `figure_component.dart` about 885 lines, without `SpriteLightMap` |
| The port is read-only (3) | T4's guard; `lit_sprite_port_test.dart`'s fake with 11 members |
| No visual change (4) | the seven exact goldens on Linux in CI, written from the baseline; the local byte comparison; the device tests with unedited assertions on Android phone and tablet |
| No slowdown (5) | the tablet's two runs against "Performance"'s acceptance; bake counters in the unit tests |
| Boundaries and sizes | the checker: 0 violations, `lighting` under 6,000, `stage` smaller, `theater_game.dart` unchanged |

Pending manual acceptance, listed in the PR: the tablet's "Measure all" (both runs). No new look for the owner to
check on a device: the plan's claim is that there is none.

## Authority
Edits to the paths named in the tasks, adjacent tests, `tool/` callers and the docs named in T4; the listed local
commands, emulator runs and their ordinary build outputs (`build/golden-preview/` included). Agreed extensions: one
CI workflow change (`goldens.yml`, T1), running that workflow and downloading its artifact; with the owner's go, two
lab builds installed on the owner's tablet for "Measure all". No AI call (0 USD), no new dependency, no account,
secret or repository setting, no persisted format change. VCS: branch, commits, push, PR and merge as in T5. Stop and
wait for the owner only for what CLAUDE.md lists and the tasks' stop conditions. Blocking questions: none.

## Questions for the owner (none blocks; each has the answer this plan builds on)
1. **When does it run?** Recommended: now, in its own worktree beside "Themes & design", so it is merged before plan
   B's props and before the figure animation. The other choice is to wait until just before the animation; plan B's
   props would then be built against the old port and changed again.
2. **The tablet run before or after the merge?** Recommended: before. It needs your tablet connected once for about
   forty minutes (two builds, two runs of eleven minutes). The other choice merges on green CI and measures later; a
   slowdown would then be found on `main`.
3. **Who builds a figure's light?** Recommended: the figure builds it and `lighting` writes it (Decision 1). The
   review's wording has `lighting` hand it to the figure; that risks a figure's first frame without its lit edge.
4. **Two things beyond the task line move too:** a sky body's fade and the contour glow's bake (Decisions 4 and 5).
   Recommended: yes, else the port keeps a setter and the contour glow two owners.
5. **Seven golden pictures of the stage stay in the repository** (800 × 450 pixels each), compared exactly on every
   pull request. Recommended: yes, they are the guard the figure animation needs. The other choice deletes them after
   this plan.

**Scope for the approval message.** This plan covers: the new `SpriteLight` and `SpriteArt` in `lighting`, the
read-only `LitSprite`, `FigureComponent` without light code, the lights, contour glows, shadows and the probe
following, seven exact stage goldens with their CI job, a guard test, the docs, and the tablet's "Measure all" before
and after. It leaves out: figure parts and the animation, props and scene figures and how the lights find them,
`LitBackdrop`, the shadows' bakes, the speaker cue's glow, and any change to how a light looks.

## Review
Revision 1 — self-review (2026-12-29) against the stranger test, with an `isaqb-software-architect` check in
planning mode over the port change. Its findings:
- **P1 Who builds the light (medium).** The review's `mountLight` puts creation in `lighting`, which polls
  `figures()` once a frame; Flame mounts an added child a tick later, so a new figure could be drawn once without its
  light layers, and avoiding it needs a call from `theater_game.dart`, which has 12 lines left under its mark. Fix:
  the figure builds the light at construction (Decision 1). The direction H5 asks for is kept by where the state and
  the writes are, not by who calls the constructor.
- **P2 One hook, two layers (low).** The art lies between the glow and the light map. A single wrapping component
  would make `lighting` the owner of the figure's layer order. Fix: `behind` and `over` (Decision 3).
- **P3 Leftover writes (medium).** The task line names four things; `visibility` is a fifth setter and the contour
  glow's bake a second per-figure store in `ContourGlows`. Left alone, the port would still run both ways. Fix: both
  move (Decisions 4 and 5).
- **P4 The lift writes through the art reference (low, accepted).** Setting a colour filter on the figure's paints is
  a write into `stage`'s components. The alternatives (a layer or a second draw per figure) cost raster time on the
  device ADR-0037 was written for. Accepted with the rule that only `SpriteLight` sets it.
- **P5 Fitness for figures in parts (medium).** The glow's silhouette draws `art.render`, which skips children; the
  bakes already use `renderTree`. Fix: one `SpriteArt.paint` (Decision 7). Left for the animation's plan: stale bakes
  when parts move, and the speaker cue's glow in `stage`.
- **P6 Nothing enforces the direction (low).** The boundary checker sees imports, not assignments. Fix: the guard
  test (Decision 9).
- **P7 Props and scene figures (note).** The port fits them; the role key (`Map<RoleId, LitSprite>`, `castsNone`,
  `roleLight`) does not. Not changed here: it is a decision of the plan that adds the first lit thing without a role.
- **P8 `LitBackdrop` (note).** It hands out Flame components too; no later plan steps on it yet. Left as it is.
- **Record:** no new module, part, arrow, data owner or contract; the module page and a note in ADR-0023 (Decision 10).
Revision 1 awaits the owner's approval.

## Execution notes (nonbinding)
- Start 2026-12-30 (Opus): worktree `../kritzel-theater-h5`, branch `feat/figure-light-owned-by-lighting` from `origin/main` `5672425c`; clean tree before the first edit. The plan's baseline `a5425480` is older: `git diff a5425480..5672425c` touches nothing under `lib/features/theater`, `test/support/golden.dart` or `goldens.yml` (only docs, library/sample-story tests and tools), so the plan applies unchanged. Baseline for the goldens and the tablet: `5672425c`.
- T1 test written: `test/features/theater/stage/lit_figures_golden_test.dart` (the seven frames, made-up figures drawn in code, a placeholder), `expectImageGolden` in `test/support/golden.dart` (folder and tolerance per call; the look's `expectGolden` unchanged), job `write-stage-goldens` in `goldens.yml` (artifact `stage-goldens`, path triggers for the test and the folder). Deviations, each for determinism or to show the effect: reduced motion is on except in `dusk-sky-body-fade` (reduced motion snaps a sky body's fade, so the frame couldn't stop part-way; nothing else moves there); the talking mouth is opened by hand (scale 1.3 on the mouth layer, found as the figure's top-centre-anchored sprite) because a talking mouth moves by `math.Random()`; "both glow kinds mid-fade" is the lamp's own glow going out (`GlowStep(lamp, off)`) and a strong blue magic glow coming in on the hedgehog, 0.4 s after both steps; `dimmed-sunset` calls `setDimmed(true)` on the two others (no production code dims a figure today: the spotlight darkens through the grade); pitch black's light near a figure is a torch figure (`fire`), the speaker is the fox through a caption. Local frames in `build/golden-preview/before` (two runs byte-identical with `cmp`); all seven looked at: the lit edge and halves (full), the edge only (lean), ovals and no map (minimal), the lift and both glows, the contour glows with the torch's pool, the sun half faded and the moon in, the dim with the spotlight and the lit edge. `no_real_drawings_guard_test` passes; every PNG comes from the code.
- T1 push intent: push the branch (`62d223dd` test only, `f048d9a0` notes) and run `goldens.yml` on it by `workflow_dispatch`.
- T1 pushed: `62d223dd` (test, harness, workflow) and the notes; `goldens.yml` run by hand on the branch: run 52655942153 (success; job `write-stage-goldens` wrote the seven files and read them back exactly: "7 tests passed", not skipped), a second run 52656300629 on the same commit wrote byte-identical files (`cmp` on both artifacts), so the frames are deterministic on Linux. All seven Linux PNGs looked at (the same pictures as the macOS preview, made-up figures only); committed as they came from the artifact. `no_real_drawings_guard_test` passes with them. T1 done.
- T1 goldens pushed (`8407b3a9`, before any `lib/` change) with the notes.
- T2 done: `lighting/presentation/sprite_light.dart` (`SpriteArt` with `paint` through `renderTree`; `SpriteLight` with `behind`, `over`, `visibility` and the lighting-written members; `_LightMapLayer` = `_LitLayer`'s render, releases map and contour bake in `onRemove`), exported by `lighting.dart`; `FigureLightGlow` takes a `SpriteArt` and draws its silhouette with `SpriteArt.paint`. To keep T2 compiling, `FigureComponent` and the port test's fake build their `FigureLightGlow` from a `SpriteArt` already (two one-line changes, replaced in T3). Added beside the plan's sketch: `SpriteLight.contourBake` (read-only, the bake held now) so `ContourGlows.baked` can stay a view for tests. `sprite_light_test.dart` (7 tests) and `flutter test test/features/theater/lighting` pass (100); `check_boundaries.py` 0 violations (one `PAST MARK` on `stories/writing`, 9,124 of 9,000, from `main`, not this plan); local frames after T2 byte-identical with `before`.
- T3 done: `LitSprite` has its 11 read-only members (`art`, `light` in place of the art pair, the glow, the key, the detail, the lift, the contour glow and the visibility setter); `FigureComponent` builds `SpriteLight(SpriteArt(art, artSize, overlays: [mouth]), mirror: () => _turn.scale.x)` in its constructor, turn layer children back to front `light.behind`, `_glow`, art, mouth, `light.over`, `_TurnLayer` reads `light.visibility`; `_LitLayer`, the light members and the map's release in `onRemove` are gone; it keeps `artSize` as its own (not the port's) member for `stage` and the tests. `FigureLighting`, `StageLights` (`_hideSkyBodies`, `_castGlows` now also sets `light.reduceMotion`, `_contourGlows`, four visibility reads), `ContourGlows` (draws `figure.light.contour(...)`, `baked` a view over the figures, no map by role, no `update`/`onRemove`), `StageShadows` and `TheaterProbe` follow. `FigureLightGlow` and `FigureGlow` left `lighting.dart`'s `show` list (nothing outside `lighting` names them; one test imports the file). Tests: five files read removed members from `figure.light` (no expected value changed); the port test's fake has the 11 members. `flutter analyze` clean, `flutter test test/features/theater` 954 passed (7 golden skips on macOS); frames into `build/golden-preview/after`, `cmp` against `before`: no output (all seven byte-identical). `figure_component.dart` 865 lines (plan: about 885). `theater_game.dart` untouched. `check_boundaries.py` 0 violations.
- T4 done: guard `test/architecture/sprite_light_writes_test.dart` (no write to a `SpriteLight` member through anything named `light` outside `lighting/`, plain or cascade; `lit_sprite.dart` declares no setter; a self-test with five writes and five non-writes); `flutter test test/architecture` 70 passed. Docs (`document-with-okf`, targeted update): `docs/modules/theater.md` (the `stage` layout line, the level-2 label: `FigureLightGlow` out, `SpriteLight, SpriteArt` in; the `lighting` row with the 11 members and `SpriteLight`; the glow, pitch black, the figure's light and light maps paragraphs; a size line: `theater` 28,709, `stage` 7,824 → 7,733, `lighting` 4,977 → 5,145, `figure_component.dart` 956 → 865, `theater_game.dart` 1,238 untouched), a dated note in ADR-0023 under "Ports, not components", architecture §11 (H5 fixed, the sizes), `docs/log.md`, `docs/plans/index.md`, `TASKS.md` (the line ticked with what was built; the tablet run named as before the merge). OKF validator: conformant, 5 warnings (all from `main`); `check_boundaries.py` 0 violations, no new `PAST MARK`, the diagrams agree.
- Tablet "Measure all": **pending, the coordinator's with the owner's tablet and go** (the executor touched no device). Steps, the same day, tablet cooled and charged alike before each run:
  1. Once: `export PATH="/Users/patric.sherif/private/development/tools/flutter/bin:$HOME/.pub-cache/bin:$PATH"`, `cd ../kritzel-theater-h5`, `python3 scripts/fetch_assets.py` (the worktree has no voices or cut-out model yet, about 260 MB; `--check` verifies), `adb devices` for the tablet's serial (VALE V10E).
  2. Baseline (`origin/main` at the branch point, `5672425c`): `git switch --detach 5672425c && flutter pub get && python3 scripts/dev_build.py apk --lab -d <serial>` (a profile build of the developer lab, installed beside the app, starts by itself). In Kritzel Lab: "Measure all" (about eleven minutes, 118 cases). Keep the log: `adb -s <serial> logcat -d | grep EFFECTS_BENCH > build/measure-baseline.txt` (or the summary's copy button).
  3. Branch head: `git switch feat/figure-light-owned-by-lighting && flutter pub get && python3 scripts/dev_build.py apk --lab -d <serial>`, "Measure all" again, `adb -s <serial> logcat -d | grep EFFECTS_BENCH > build/measure-branch.txt` (clear with `adb logcat -c` before each run).
  4. Acceptance ("Performance"): (a) every case at least 30 frames a second (the cap combination counted as on 2026-12-28: 116 to 120 frames in 4 s); (b) no built-stage case (lights, effects round 2, shadows, light sources, at full, lean, minimal) more than 5 % fewer frames than the baseline run, and no lab's median raster p90 more than 1 ms above the baseline's; a case past (b) is run again once on both builds before it counts.
  5. Record: a section "The figures' light owned by `lighting` (date)" in `docs/evaluations/effects.md` with both runs' table (as the section of 2026-12-28), one line here, and the PR body's pending item ticked.
- T5 gates (2026-12-30, on `fa0aee44` + notes): `flutter pub get` ok; `dart format --output=none --set-exit-if-changed lib test integration_test test_driver` 0 changed; `flutter analyze` no issues; `flutter test` all passed (+5961 ~181 skipped, the seven stage goldens among the skips on macOS); `check_boundaries.py` 0 violations (the `PAST MARK` on `stories/writing` is `main`'s); `check_spdx.py` 0 files without header; `scripts/check_licenses.sh` exit 0; OKF validator conformant (5 warnings from `main`). `/code-review` at medium on `origin/main...HEAD`: no important findings. Device tests not run locally (no emulator started; the brief says touch no device): CI's `platform` runs the whole suite on the Android phone and tablet emulators; a Dart-only change, so no local iOS run (nightly).
- Delivery intent: push the branch, open the PR (no merge: the coordinator watches CI, runs the tablet measurement with the owner, merges and cleans up).
- Delivered: pushed `93b648ab`; PR #285 (https://github.com/AlSherif/kritzel-theater/pull/285), runs on the PR: CI 52659581909, Platform 52659581976, Goldens 52659582017, CLA 52659582079 (completed). Not merged: the coordinator watches CI, runs the tablet's "Measure all" with the owner and merges. This line is committed locally only (no notes-only push while CI runs).
- Tablet "Measure all" (coordinator, owner's go 2026-12-30): baseline 1, branch 1, then rerun branch 2, baseline 2 on the
  VALE V10E; frames: no case below 96 % of the baseline, the cap case in the baseline's own range (121/114 vs 115/119);
  the 1 ms raster test is below the device's noise (the same baseline differs by up to 7.7 ms between its runs), missed
  strictly by lights and shadows (full) on the rerun while other labs are as far ahead. Recorded in
  `docs/evaluations/effects.md`; merge pending the owner's answer. `origin/main` `94901a40` merged in (docs conflicts only).
- The owner (2026-12-30, "yes"): merge, and later device checks compare frames as the mean of two runs per build
  (recorded in `docs/evaluations/effects.md`). `origin/main` merged in three more times (docs/log conflicts only;
  heads `dc4412cb`, `12df2530`, `c161b542`); an emulator dropout and one `ai_scan_test` flake on phone 2/3 were rerun
  green. Merged by the coordinator as PR #285, merge commit `4258b9f3`; branch deleted remotely and locally, worktree
  removed.
- Done: PR #285 merged on 2026-12-30 (`4258b9f3`). Not to be resumed.
