---
type: Plan
title: "M5 · Lights & stage · 1/8 · The part lighting in theater"
description: "First plan of the batch: the stage's lights, light steps, shadows and scene look layer (about 2,960 lines) move from theater/stage into a new enforced part theater/lighting between looks and stage, behind two narrow ports (LitSprite, LitBackdrop) the stage's components implement; the light source values move with them. No behaviour change. It answers finding G2 of the architecture review of 'Easy AI access & content safety' and is the owner's decision (alternatives: a part for the stage's screens, or a new size mark); the batch's rig plans then build in the new part."
tags: [plan, theater, lighting, stage, structure, parts, refactor, review, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
contract_version: 3
plan_id: lighting-part
milestone: M5
batch: "Lights & stage"
revision: 1
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 1/8 · The part lighting in theater

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 1. Inputs:
- the architecture review of the batch "Easy AI access & content safety"
  (`docs/evaluations/architecture-review-easy-ai-access-content-safety.md`, PR #214), finding **G2**: `theater/stage`
  has 9,767 lines, past its mark of about 9,000 (architecture §11, review "Lighting & looks" F6); the candidate part
  `lighting` can't sit below `stage` as it is;
- `TASKS.md`, follow-up of plan shadows (T11): "decide the split";
- the batch: plans 2 to 4 rewrite exactly this code (the rig, the figures' light, the shadows, the sources).

Mode **detailed**: a new enforced part and two ports inside a module.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended"), and with it the decision on review finding G2: option (a), the part `lighting` with the ports `LitSprite` and
`LitBackdrop` (Decision 1).

**When and where:** after the single plan lights-quick-wins is merged; worktree `../kritzel-theater-next`, branch
`feat/lighting-part` from `origin/main`. The quick wins removed the time's cone, `CornerSky` and the hatch; line
counts below are from the baseline and will be a little lower.

**This plan is an owner decision (G2).** It runs only with the owner's choice of option (a). See "Blocking
questions".

## Outcome and scope
- **Outcome:** `theater` has five parts: `effects`; `looks → effects`; **`lighting → effects, looks`**;
  `stage → lighting, effects, looks`; `performance → stage, lighting, effects, looks`. The lights know the stage's
  components only through two ports. `stage` drops to about 6,800 lines, `lighting` starts at about 3,000.
- **Acceptance:**
  - `python3 scripts/check_boundaries.py` passes with `lighting` in `parts.theater` and the level-2 diagram; no file
    in `lighting/` imports from `stage/`;
  - every existing test passes with changed import paths only (no expectation changes); a new unit test plays
    `StageLights` and `StageShadows` against fake `LitSprite`s without a `FigureComponent`;
  - the integration tests `shadows_test`, `effects_round_2_test`, `sample_stories_test` and `stage_preview_test`
    pass on Android phone and tablet in CI;
  - `wc -l` of `stage` and `lighting` is recorded in `docs/modules/theater.md` and architecture §11 with the new
    marks.
- **Non-goals:** no behaviour change, no renamed public name of `theater.dart`, no new rule or renderer (plans 2 to
  5), no move of the stage's screens.

## Repository and architecture
What moves (baseline lines): `stage/presentation/stage_lights.dart` (1,081), `lighting_steps.dart` (568),
`scene_look_layer.dart` (544), `stage_shadows.dart` (459), `stage_lighting.dart` (164), `figure_light_glow.dart`
(143) → `lighting/presentation/`. Their tests move to `test/features/theater/lighting/`.

What they use from `stage` today, and where it goes:

| Used today | By | After |
| --- | --- | --- |
| `FigureComponent` (`stageBounds`, `currentWidth`, `currentHeight`, `artSize`, `lift`, `visibility`, `isMounted`, `absolutePosition`, `role`, `id`, `orientation`, `artComponent`, `lightGlow`) | lights, shadows, lighting | the port `LitSprite`, implemented by `FigureComponent` |
| `BackdropComponent` (`backdrop`, `items`, `lightItems`, `drawingRect`, `absolutePosition`, `isMounted`) | lights | the port `LitBackdrop`, implemented by `BackdropComponent` |
| `StageLightSource`, `PlateLight`, `LayerLight`, `LightWords` (`stage/domain/theater_images.dart`) | lights, lighting, `performance` | `lighting/domain/stage_light_source.dart`; `TheaterImages.lights` (stays in `stage`) imports them |
| `SpriteView`, `SpriteBox` (`theater_images.dart`) | shadows, `PlateLight` | `effects/domain/sprite_geometry.dart` (pure geometry; `stage` and `lighting` both read it) |
| `StageStyle`'s `EffectsLook`, `WeatherLooks` | lights, look layer | not imported: the stage passes the resolved `EffectStyle` and a `bool looksOn` |
| `script_twins.dart` | light steps | its light twins (`LightStrength`, `FocusHint`, the wash and particle mappings) move to `lighting/presentation/light_twins.dart`; the rest stays in `stage` |
| `stage_tween.dart` | look layer, `TheaterGame` | `effects/presentation/stage_tween.dart` |

```dart
// lighting/domain/lit_sprite.dart — what a light needs to know about something standing on the stage.
abstract interface class LitSprite {
  String get litId;                 // the role id or the layer's key
  bool get isLit;                   // mounted and shown
  ui.Rect get stageBounds;          // stage units, as drawn now
  double get lift;                  // above its foot line, stage units
  SpriteView get view;              // side, front, top (for its shadow)
  ui.Image? get pixels;             // the sprite as drawn (shadow bakes); null while loading
  set lightGlow(FigureGlow? glow);  // the glow hook
}
// lighting/domain/lit_backdrop.dart — the picture the stage stands on, for the lights.
abstract interface class LitBackdrop {
  Backdrop get backdrop;
  ui.Rect get drawingRect;          // where the picture lies on the stage
  Iterable<LitSprite> get lightLayers; // light figures played as layers over it
  bool get isLit;
}
```
The members listed are the ones used today; the executor may add one the code needs and removes none it does not
(the port stays the list of what a light reads). `ui.Image` in a `domain/` file is not pure Dart: the ports are
Flame-facing and live in `lighting/presentation/` if the boundary check objects; the light source values stay in
`lighting/domain/`.

`lighting/lighting.dart` (the part's entry, exports with `show`): `StageLighting`, `SceneLookLayer`, `StageShadows`,
`LightingSteps`, `LitSprite`, `LitBackdrop`, the light source values. `theater.dart` exports from the parts' files
directly, as today; its public names don't change.

```mermaid
flowchart LR
  performance["performance"] --> stage["stage (changed): components implement the ports"]
  performance --> lighting
  stage --> lighting["lighting (new): StageLighting, StageLights, LightingSteps, StageShadows, SceneLookLayer, LitSprite, LitBackdrop"]
  stage --> looks["looks"]
  stage --> effects["effects (changed): sprite geometry, stage tween"]
  lighting --> looks
  lighting --> effects
  looks --> effects
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. How `stage` is cut (G2) | **(a)** a part `lighting` with the ports | The lights are where `stage` grows (plans 2 to 5 here, plan B later); the port stops the lights from knowing the components' insides. (b) a part for the stage's screens (`theater_screen.dart`, `scene_start_view.dart`, `stage_preview.dart`, the two settings files, about 1,440 lines; size S, no port): the growth stays in `stage`, which passes the mark again in this batch. (c) a new mark of about 11,000 lines: no work, and plans 2 to 5 add to a part already past its mark | **decided by the owner 2026-12-26: (a)** ("alright as recommended"); the review and this plan recommended it |
| 2. Where the light source values live | `lighting/domain` | They describe lights; `TheaterImages` only delivers them. `performance` gains the edge to `lighting` (it builds them from the stage sets) | isaqb |
| 3. The look layer moves too | yes | It composes the scene's look into the grade and the lights; plan 2 turns it into the rig's one writer | review G2 names it as the wider cut |
| 4. Before the rig, not after | first plan of the batch | Plans 2 to 4 rewrite these files; moving them afterwards would move them twice in review. The review placed the split after "Themes & design"; the owner moved the lights batch before it | owner (lights first) |
| 5. New marks | `stage` revisited at about 9,000 again, `lighting` at about 6,000; `theater_game.dart` keeps its 1,250 rule | The rig and the weather add about 2,000 lines to `lighting` and `effects` in this batch | repo |

## Tasks
### T1 — Values and helpers down
- `SpriteView` and `SpriteBox` to `effects/domain/sprite_geometry.dart`, `stage_tween.dart` to
  `effects/presentation/`; `effects.dart` and `effects_model.dart` export them; `theater.dart` keeps exporting the
  same names.
- Check: `flutter analyze`; `flutter test test/features/theater`.

### T2 — The part and its ports
- Create `lib/features/theater/lighting/` (`lighting.dart`, `domain/stage_light_source.dart`, the two ports);
  `architecture-rules.json` (`parts.theater`: `lighting: [effects, looks]`, `stage` and `performance` gain
  `lighting`); `FigureComponent implements LitSprite`, `BackdropComponent implements LitBackdrop` (members that
  exist keep their names where they match; adapters are getters, no new state).
- Check: boundary check (it fails until T3 moves the users; run it after T3).

### T3 — Move the six files
- Move them and their tests with `git mv`; replace component types by the ports; pass `EffectStyle` and `looksOn`
  instead of importing `stage_style.dart`; split `script_twins.dart` (the test `twin_enums_test.dart` covers both
  halves).
- New test `test/features/theater/lighting/lit_sprite_port_test.dart`: lights and shadows against fakes.
- Check: `flutter test`; `python3 scripts/check_boundaries.py`; `dart format`; `flutter analyze`.
- Stop if: a light needs more than three further members of a component (the port would mirror the component: report
  it, don't widen silently).

### T4 — Docs and delivery
- `docs/modules/theater.md` (level-2 diagram with `%% arch:level-2 theater`, the parts table, sizes and marks),
  architecture §5 (the `theater` row) and §11, `CLAUDE.md` (the parts line of `theater`),
  [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md) amendment "the part `lighting`",
  the glossary if it names the files, `TASKS.md` (this line, the shadows follow-up T11 closed, G2), `docs/log.md`.
- Batch pipeline; next branch `feat/light-rig`.

## Verification
All gates of CLAUDE.md "Build & test". CI: Android phone and tablet integration tests (the four named in Acceptance
are the ones that light a stage). No iOS run needed (Dart only). No device check by the owner: nothing visible
changes.

## Authority
Repository edits in `lib/features/theater/**`, `lib/app/demo/demo_images.dart` (imports), `tool/story_player/**`
(imports), `test/features/theater/**`, `integration_test/**` (imports), `architecture-rules.json`, `docs/**`,
`TASKS.md`, `CLAUDE.md`. No dependency, no format, no remote service. VCS writes as the batch pipeline describes.

**Blocking questions:** none. G2 is decided: option (a) (the owner, 2026-12-26; Decision 1).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the parts stay a chain
without a cycle; the light source values belong to `lighting`, the sprite geometry to the bottom part; the ports list
only what is read today). Submitted for the owner's approval with the batch.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"): G2 is option (a), the part `lighting`
with the `LitSprite` port. Revision 1 stands; plan 4 (revision 3) adds one field to the port, `contourGlow`.
