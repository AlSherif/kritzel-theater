---
type: Plan
title: "M5 · Effect pieces and props · 1/4 · The effect looks: lit paper, fire, dust, impact and trails"
description: "First plan of the batch: hearts, confetti and leaves become lit paper with turning frames, fireflies and rising stars become light, and the paper and crayon looks with the setting 'How do the effects look?' retire; new effects drawn as light: fire in three forms (flames, directed fire, a fire burst), dust, impact with a material and a trail behind a moving figure, each lighting the stage. Every look is compared with today's on the comparison rig and measured in 'Measure all' before it replaces it. No story format change; the new words stay hidden from the writer until plan 4."
tags: [plan, theater, weather, effects, particles, fire, lit-paper, looks, performance, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T18:00:00Z }
contract_version: 3
plan_id: effect-looks
milestone: M5
batch: "Effect pieces and props"
revision: 2
approval: "approved by the owner 2026-12-30 with the answers to revision 1's questions (quoted in \"The owner's answers\"); the scope is revision 1's"
mode: detailed
baseline: 242db758
---
# M5 · Effect pieces and props · 1/4 · The effect looks: lit paper, fire, dust, impact and trails

Ticket: none. `TASKS.md`, M5, "Plan B 'Effect pieces and props'", line 1. Inputs:
- the owner, 2026-12-28 (FIRST_DRAFT.md, "Lit paper for the remaining effects": "yes, build lit paper in plan B as
  recommended"; "Fire, impacts, dust and trails": "yes, add fire to plan B as proposed. Also let's try to add some
  more practical things like an 'impact' …");
- the owner, 2026-12-28: "30 fps is totally sufficient" (ADR-0037's acceptance: at least 30 frames a second on the
  low-end tablet for every case of "Measure all");
- the comparison rig: the local branch `spike/crayon-comparison`, commit `fe884a92`
  (`test/eval/looks/crayon_comparison_test.dart`, 170 lines, one file);
- the part `weather` of `theater` (ADR-0023's amendment "The part `weather`", 2026-12-29);
- [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md) (open effect ids),
  [ADR-0036](../architecture/adr/0036-the-stages-light-is-one-rig.md) (one rig),
  [ADR-0037](../architecture/adr/0037-stage-detail-by-measured-speed.md) (detail levels).

Mode **detailed**: new renderers on the stage's frame budget, a family setting removed, a script field that stops
having an effect.

**Executes on Opus** (a technical plan), with one design task handed to a Fable subagent: T5's reading of the
comparison frames against the owner's mock-ups (CLAUDE.md, "Who writes and who executes a plan").

**When and where:** after the batch "Themes & design" is closed (its plan 13 restyles the stage settings page this
plan removes a row from) and after the single plans [figure-roles](m5-single-figure-roles.md) and
[figure-light-owned-by-lighting](m6-single-figure-light-owned-by-lighting.md) are merged (both approved
2026-12-30 and running before this batch). This follows the owner's order of 2026-12-28 (plan B before the figure parts spike and the
basic figure animation); the older note "after the extensibility spike" is superseded: that spike now runs later,
before the beta, and this batch does not wait for it. Worktree `../kritzel-theater-next`, branch `feat/effect-looks`
from `origin/main`.

**Revision 2 (2026-12-30)** against revision 1: the owner's answers are recorded; the size mark for `weather` is
set by this plan (answer 3); the trail and the flames follow a figure through the read-only `LitSprite` port of
the plan figure-light-owned-by-lighting; a role may be a prop from plan 2 on, which changes nothing here; no
migration appears in this plan (it changes no format); paths, sizes and the baseline follow `main` at
`242db758`. No task changed otherwise.

## The owner's answers to revision 1's questions (2026-12-30)
The owner said yes to each recommendation:
1. The session does not wait for the owner's look at the comparison page before the old looks are removed: yes.
2. The emulator's measurement is enough to merge, the low-end tablet's run follows: yes.
3. A size mark of 7,000 lines for the part `weather`, with the engine as the named next cut: yes. Setting a
   mark is the owner's call; this is it.

## Outcome and scope
- **Outcome:**
  - hearts, confetti, falling leaves and wind's leaves play as **lit paper**: shaded pieces with a lit side, a dark
    side and a bright edge toward the key light, turning in the air on pre-drawn frames, a short glint as a piece
    faces the light, coloured by the scene's light (darker at night, a cool moon edge; hearts with a soft glow at
    night);
  - fireflies and rising stars play as **light** (`LitParticles`: pulsing points with a bloom, four-point glints);
    the magic stream between two figures and the focus marker's shimmer follow;
  - new effects, each drawn as light and each lighting the stage where it burns or glows:
    - **fire** in three forms: flames on a figure or a spot (small, normal, big; sparks and smoke each optional),
      directed fire from a figure toward a direction or a figure, a fire burst;
    - **dust**, beside smoke and sparks;
    - **impact** with a material: dust, smoke, sparks or paper;
    - a **trail** behind a moving figure: dust, sparks, smoke or fire;
  - the setting "How do the effects look?" is gone; a story's `style` stays in the format and no longer changes
    anything (a story that says `crayon` or `paper` loads and plays the new looks);
  - every kind was compared with today's look on the same scene and measured before it replaced it; the numbers
    are in the effects evaluation.
- **Acceptance:**
  - unit and golden tests: each new renderer at `full`, `lean` and `minimal`, by day and at night, with reduced
    motion; the particle caps (150 an effect, 300 a stage) hold with fire, a trail and weather at once;
  - `resolveEffect` reads every new id and its German and English aliases; an unknown deeper id plays its parent;
  - a stored story with `style: crayon`, the built-in `particles` kinds `impact` and `smoke`, and a toolkit particle
    of every shape plays (fixtures of format v6 and later);
  - "Measure all" lists every new case; on the Android tablet emulator in a profile build no new case is slower
    than today's slowest case of the same lab;
  - `integration_test/` passes on Android phone and tablet in CI (the stage settings test without the removed
    row).
- **Pending after the merge (the owner's):** the low-end tablet's "Measure all" (at least 30 fps for every case)
  and a look at the comparison page. A case under 30 fps is fixed first in the next plan of the batch.
- **Non-goals:** the family's own pieces in these effects (plan 2); offering the new words to the writer (plan 4:
  they ship with `offered: false`); sounds for fire or impacts (the audio spike); a story format change; snow cover,
  a stage shake, glow motion (ideas in the effects catalog).

## Repository and architecture
- **Where the renderers live.** `theater/weather` holds `LitParticles`, its atlas and recipes; rain, snow, sparks,
  sparkles and fog already play there. The new renderers join it:
  - `weather/domain/weather_recipes.dart`: recipes `dust`, `smoke`, `flame`, `ember`, `fireflies`, `risingStars`
    (`LitKind` gains the kinds it needs);
  - `weather/domain/fire.dart` (new, pure): the three forms' shapes over time (a flame's tongues, a breath's cone
    and landing point, a burst's growth and decay), their light (colour by Kelvin, radius, flicker);
  - `weather/domain/lit_paper.dart` (new, pure): a piece's turn phase, which frame shows, its lit and dark side and
    edge from the key light's direction, the glint's moment;
  - `weather/presentation/lit_paper.dart` (new): the renderer, one atlas of turning frames per shape (heart, leaf,
    scrap, star, dot; 8 frames a half turn, baked at load), `drawAtlas` as `LitParticles` does;
  - `weather/presentation/fire.dart`, `trail.dart` (new): the fire forms and the trail emitter (it reads a
    `LitSprite`'s position each frame, through the port's read-only geometry as the plan
    figure-light-owned-by-lighting leaves it, and emits only while the figure moves; the figure is found by its
    role, which from plan 2 on may be a prop);
  - `weather/presentation/variant_recipes.dart`: the toolkit's shapes `star`, `dot`, `scrap`, `heart` and `leaf`
    play as lit paper; `sprite` keeps its figure copies, now turned and lit like the paper pieces.
- **What leaves `effects`.** `effects/presentation/paper_particles.dart`, `paper_shapes.dart` and the paper and
  crayon branches of `directed_particles.dart` and `focus_marker.dart`, once nothing plays through them;
  `EffectStyle` (`effects/domain/effect_look.dart`) and its twin in `stage/presentation/script_twins.dart`;
  `EffectsLook` (`stage/domain/stage_style.dart`, `stage/data/stage_preferences.dart`: the stored value is no
  longer read, its key is removed when the preferences are next written), its rows in
  `stage/presentation/stage_settings_section.dart` and the ARB keys `effectsLook*`.
- **The stage's light.** A flame is a practical of the rig while it burns (2000 K, radius by size, a 25 % flicker,
  as `light:fire`); a fire burst, sparks and a spark impact flash one for their length (the hook
  `LightingSteps` already has for a burst's light). They count against the practical cap (6 / 4 / 3 by detail
  level); when the cap is full the nearest to the stage's centre stay. Dust and smoke give no light: the rig lights
  them.
- **The words** (`assets/theater/looks/effects.json`, all `offered: false` until plan 4; ADR-0030):

  | Id | Plays | Settings and details | Lasting? |
  | --- | --- | --- | --- |
  | `fire`, `fire:flames` | flames on who, or at x and y | `size`: small, normal, big; `sparks`: off, on; `smoke`: off, on | until ended |
  | `fire:breath` | directed fire from who | `to`: a role or left, right, up; ends in sparks where it lands | a burst (1.4 s) |
  | `fire:burst` | a ball of flame blowing outward and dying down, with sparks and smoke | `size` | a burst (1.2 s) |
  | `dust` | a lit cloud that puffs up and settles, at who or at x and y | `size` | a burst (1.6 s) |
  | `smoke` | smoke rising from who or at x and y | `size` | until ended |
  | `sparks` | hot streaks flung out, upward or along `direction` | – | a burst (1 s) |
  | `impact`, `impact:paper` | today's paper dashes and scraps, as lit paper | `direction` | a burst (0.8 s) |
  | `impact:dust`, `impact:smoke`, `impact:sparks` | the hit with that material | `direction` | a burst (0.8 s) |
  | `trail:dust`, `trail:sparks`, `trail:smoke`, `trail:fire` | on a role (`on: figure`): the material behind it while it moves | – | until ended, the role leaves or the scene ends |

  Six new categories (`fire`, `dust`, `smoke`, `sparks`, `impact`, `trail`), each with German and English aliases
  (Feuer, Flammen, Feueratem, Staub, Rauch, Funken, Aufprall, Spur …). The built-in `ParticlesStep` kinds `impact`
  and `smoke` play the same renderers as `impact:paper` and `smoke`.
- **The script** (`stories/script/domain/timeline_step.dart`, `effect_id.dart`): the new bursts join
  `StageEffectStep.isBurstEffect` and `stepDuration` (their lengths in `TimingDefaults`), the category names join
  `EffectIds`. Nothing persisted changes: effect ids are open since format v6.
- **Detail levels** (ADR-0037; the table in `effects/domain/stage_detail.dart` and in the effects catalog):

  | Renderer | full | lean | minimal |
  | --- | --- | --- | --- |
  | Lit paper | 8 frames a half turn, glints | 4 frames, no glints | 2 frames, no glints |
  | Flames | tongues, embers, bloom | tongues, bloom | tongues without bloom |
  | Dust, smoke, trails | particle factor ×1 | ×0.6 | ×0.35 |

- **Sizes.** `weather` has 3,168 lines and no mark; this plan adds an estimated 2,000 to 2,500 and sets its mark
  at 7,000 (`sizeMarks` in `architecture-rules.json`; the owner's answer 3). `effects` (9,076 of 13,000) loses
  about 900. The architecture check's finding P1 is below.

```mermaid
flowchart LR
  defs["effects.json (changed): fire, dust, smoke, sparks, impact, trail"] --> player["stage: StageEffectPlayer (changed)"]
  player --> fire["weather: fire, trail (new)"]
  player --> paper["weather: lit paper (new)"]
  fire --> lit["weather: LitParticles, recipes (changed)"]
  paper --> rigRead["effects: LightRig, key light (read)"]
  fire --> steps["lighting: LightingSteps, a practical while it burns (changed)"]
  old["effects: PaperParticles, PaperShapes, EffectStyle (removed)"]
  rigView["stage: script twins, stage settings (changed)"] --> old
```

## Architecture check (isaqb, planning mode, 2026-12-29)
- **P1 (medium): `weather` becomes "everything drawn as lit particles".** Fire, dust and lit paper use its engine
  on every line; a part of their own would import `LitParticles`, the atlas and the recipes and add a boundary
  without hiding anything. Decision: they join `weather`; its module page says what it holds. The named next cut,
  when the part passes its mark: the engine (`LitParticles`, `WeatherAtlas`, the recipe model) as a part of its own
  under `weather` and the fire and paper renderers. The mark for `weather` is 7,000 lines (the owner's answer 3).
- **P2 (low): the script names its bursts in code** (`isBurstEffect`), while the definitions also carry `lasting`
  and `seconds`. Two homes for one fact, kept because the pure timeline needs a step's length without the
  theater's catalog. This plan adds to the script's list and adds a test that every definition with
  `lasting: false` is a burst for the script and the reverse.
- **P3 (low): `style` is a dead field after this plan.** This plan changes no format, so the field stays here
  and is ignored. Revision 2: plan 2's format bump removes it (no migration until the public release, so a dead
  field need not be carried); the writer's format stops asking for it in plan 4.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Compare, then replace | Each new look is built beside today's (a lab switch), captured on the rig and measured; only then it becomes the default and the old renderer is deleted, in the same plan | The owner: "compared side by side with today's looks before they replace them". Keeping both looks for another plan is baggage | owner 2026-12-28 |
| 2. Who compares | The executing session and a Fable subagent against the owner's mock-ups; the page is linked in the PR; the owner's look is pending acceptance, not a stop (answer 1) | The owner already decided for lit paper on the mock-ups; the batch pipeline stops only for its listed reasons | batch pipeline |
| 3. The words | As in the table: fire's three forms under `fire`, `dust`, `smoke` and `sparks` as their own categories, `impact` and `trail` with the material as the second word | The owner: "few words with choices rather than many effects"; plan 4 measures them with the story models and adjusts aliases | owner 2026-12-28, ADR-0030 |
| 4. A bare `impact` | Plays `impact:paper`, today's look | Stories written before this plan keep their look | compatibility |
| 5. A trail's end | With an `end`, when its role leaves the stage, or with the scene; it emits only while the figure moves | A forgotten trail on a standing figure shows nothing | – |
| 6. Fire and the audiences | No form is withheld from an audience; a burst's flash follows the rule `audience_limits.dart` has for thunder's flash | The owner's rule: defaults stay permissive, a setting is never narrowed | memory, owner 2026-12-27 |
| 7. The rig's frames | 640 × 360 parts of the 1280 × 720 stage at 12 a second, on the demo meadow (made-up drawings), by day and at night; the page with a contact sheet per kind goes to `docs/evaluations/effect-looks/` | The demo images are made up, so the frames may be committed | hard rule "no real drawings" |
| 8. The tablet | The merge is gated by the emulator's numbers and the caps; the owner's low-end tablet run follows the merge (answer 2) | The tablet is the owner's device; a session can't run it | ADR-0037 |

## Tasks
### T1 — The rig and the baseline
- Cherry-pick `fe884a92` from `spike/crayon-comparison` (`test/eval/looks/crayon_comparison_test.dart`). Extend it:
  a look switch per kind (today's, new), the kinds of this plan, the output folder per look. Capture today's
  frames for hearts, confetti, leaves, wind, fireflies, rising stars, the magic stream, impact and smoke.
- Check: `KRITZEL_CRAYON_SHOTS=build/eval/effect-looks flutter test test/eval/looks/crayon_comparison_test.dart`
  writes the frames; without the variable the test is skipped.

### T2 — Lit paper and the kinds that become light
- `weather/domain/lit_paper.dart`, `weather/presentation/lit_paper.dart`, the recipes `fireflies` and
  `risingStars`; `StageEffects` and `StageEffectPlayer` play the new renderers behind the lab switch; the toolkit's
  shapes in `variant_recipes.dart`.
- Check: `flutter test test/features/theater/weather test/features/theater/effects`; goldens by day and night at
  the three levels.

### T3 — Fire, dust, smoke, sparks, impact and trails
- The recipes, `fire.dart`, `trail.dart`, the practical while a fire burns (`lighting/presentation/lighting_steps.dart`),
  the definitions in `effects.json` with aliases (`offered: false`), the script's bursts and timings, the renderer
  names in `stage/presentation/stage_effect_player.dart` and `effect_plays.dart`.
- Check: `flutter test test/features/theater test/features/stories/script`; the definitions' schema test; the
  burst test of finding P2.

### T4 — The labs and "Measure all"
- `tool/story_player/effects_lab.dart` and `measure_all.dart`: a case per new renderer and the combined cap case
  (fire, a trail, rain and confetti at once), at each detail level.
- Check: `flutter test test/tool`; "Measure all" in a profile build on the Android tablet emulator
  (`python3 scripts/dev_build.py run --lab --mode profile -d <emulator>`), the block pasted into
  [effects](../evaluations/effects.md).

### T5 — Compare and replace
- Capture the new looks on the rig; build the page (`docs/evaluations/effect-looks.md` with a contact sheet per
  kind in `docs/evaluations/effect-looks/`). A Fable subagent reads the frames against the owner's mock-ups'
  points (lit side, dark side, bright edge, turning, glint, night colours) and names what to tune; tune once.
- Then: the new looks become the default; delete the lab switch, `PaperParticles`, `PaperShapes`, `EffectStyle`,
  `EffectsLook` with its setting, preference and ARB keys; `style` stays in the script and is ignored.
- Check: `flutter analyze`; `flutter test`; `grep -rn "EffectStyle\|EffectsLook" lib` finds nothing;
  `python3 scripts/check_boundaries.py`.
- Stop if: a new look is slower than 30 fps on the emulator at `minimal` in the cap case (report the numbers and
  the options; the old look stays until then).

### T6 — Docs and the mark
- `architecture-rules.json`: `"lib/features/theater/weather": 7000` in `sizeMarks`.
- `docs/effects-catalog.md` (the new rows, the detail table, "Stage settings" without the effects look, the
  "Wanted" rows this plan built), `docs/modules/theater.md` (`weather`, `effects`, sizes), ADR-0030's amendment
  (the six categories, the bursts), ADR-0028's note (the effect style retired), ADR-0023's amendment (what
  `weather` holds), `docs/log.md`, `TASKS.md`.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`.

### T7 — Delivery
- The local gates (CLAUDE.md, "Build & test"), `/code-review` at medium effort, the PR with `pr-summary`, CI
  green, merge, the next plan's branch as the batch pipeline says.

## Verification
| Acceptance | Check |
| --- | --- |
| The looks | goldens (T2, T3), the comparison page (T5) |
| Old stories play | `flutter test test/features/stories/library` (fixtures), `sample_stories_test.dart` |
| Speed | "Measure all" on the emulator (T4); the owner's tablet run after the merge |
| No setting left | the stage settings widget and integration tests |
| Boundaries and marks | `python3 scripts/check_boundaries.py` |

## Authority
- **Scope:** `lib/features/theater/**`, `lib/features/stories/script/domain/{timeline_step,effect_id}.dart` and
  their tests, `assets/theater/looks/effects.json`, `lib/core/l10n/app_*.arb`, `tool/story_player/**`,
  `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `architecture-rules.json` (the one mark).
- **VCS:** the cherry-pick of `fe884a92`; branch `feat/effect-looks`, commits, push, PR, merge commit, as the batch
  pipeline says. No paid requests (0 USD).
- **Stop and ask:** a persisted format change; a new dependency; anything in "Stop if".
- Blocking questions: none (answered 2026-12-30).

## Questions for the owner
None open. Revision 1's three questions are answered in "The owner's answers".

## Execution notes (nonbinding)

- Start (2026-12-31): the start condition changed: the owner decided on 2026-12-31 that this plan runs on Opus right
  after the pause button, the lighting clean-up and the captions split, before "Themes & design" closes and before
  figure-roles (`FIRST_DRAFT.md`, "Windows, lighting, the order and look sounds"); all three are merged (PRs #317,
  #318, #319). This run does T1, T2, T3 and the code of T4; it stops before T5 (the Fable subagent has no quota until
  2027-01-03), so today's looks stay the default and nothing is removed. Nothing is pushed.
- Start: `main` moved from the baseline `242db758` to `77e1dd6d`: the parts `scene_look` and `captions`, the weather's
  strengths, windows as lights and the pause (the Flame engine stops). The plan's paths hold; the new renderers move
  only in `update`, so they stand still while the show is paused. The uncommitted state before the first edit: clean.
- T1 done (2026-12-31): the rig cherry-picked from `fe884a92` and extended (`test/eval/looks/crayon_comparison_test.dart`):
  the switch today/new, the kinds, `<look>/<kind>-<time>/NNN.png` and one contact sheet per kind and time; each clip
  checks its script and that particles played. Today's frames of the nine kinds (and a plain stage) by day and at
  night are in `build/eval/effect-looks`. Decisions: the lab switch is `EffectLooksLab.newLooks` in `weather`
  (off by default, read when a stage is built; T5 deletes it with the old looks); bursts play twice in a clip (one
  alone fills less than half of it); both figures stand closer together, so the magic stream fits the frame.
  Finding: today's built-in impact (`ParticlesStep(impact)`) plays hot sparks since plan weather-renderers, not paper
  dashes, as this plan's text says.
- T2 done (2026-12-31), behind the switch: lit paper (`weather/domain/lit_paper.dart`, `presentation/lit_paper.dart`)
  for hearts, confetti, leaves, wind, the toolkit's `star`, `dot`, `scrap`, `heart`, `leaf` and `sprite`; fireflies and
  rising stars as light; the magic stream as a comet of glints (`magic_stream.dart`); the focus shimmer as glints; the
  built-in impact and smoke as lit paper and lit smoke (`materials.dart`). Decisions:
  - one interface `LitField` (alive, stopping, stop) for every field, so the hosts stop them all the same way;
  - a glow (`LitBlend.glow`) is drawn over by day and added from a darkness of 0.35 on: added light is invisible on
    white paper; by day it takes a deeper, warmer halo;
  - eight frames a half turn are four widths, front and back; the edge toward the light and the shade across from it are
    cells of their own, mixed per piece by the light's direction, so one atlas serves every direction;
  - the presets `particles.fireflies` and `particles.risingStars` become light, a story's own `dot` or `star` shape is
    paper (the plan's table names the shapes); at a figure hearts and fireflies start in a wider box than today;
  - without a key (a night without a drawn moon) a weak light from above stands in, cool in the dark: the "moon edge".
  - The part `effects` can't import `weather`, so the focus marker draws its glints itself.
  Goldens: written with T3's; they can only be made on Linux (`goldens.yml`), so their files come with the first push.
- T3 done (2026-12-31): fire in three forms, dust, smoke, sparks, impacts and trails (`weather/domain/fire.dart`,
  `weather/presentation/{fire,trail}.dart`), played by `StageEffectPlayer._playMaterial`; seventeen definitions in six
  categories, all `offered: false`; the script's bursts as one list with their lengths (`TimingDefaults`), kept equal
  to the definitions by a test (P2). The new effects play from stored ids, not behind the switch: they replace nothing.
  Decisions:
  - fire's tongues are drawn over the scene at night too, only the bloom adds light: added tongues burned out to white;
  - when more lights play than the level allows, the existing rule stays (`choosePracticals`: the strongest by
    strength and reach), not "the nearest to the stage's centre" as the plan says: one rule for every light;
  - fires, smokes and trails key by their role or point, so two figures burn at once; the old particle effects
    (hearts, confetti, fireflies, rising stars) still share one stream, as before: the newest replaces the others;
  - `fire` and `feuer` stay aliases of `light:fire` (an alias names one id). A definition's own bare id wins over
    another's alias in the stage's vocabulary, and the writer's leaves out a category nothing is offered of, so
    nothing changes for the writer until plan 4;
  - an unknown deeper id of a category whose name is also a setting (`smoke:thick`) is read as words when the id
    itself resolves to nothing, so it plays its parent;
  - a breath aims by its setting `to` (a role's id, left, right, up), else the step's direction, else the way the
    figure looks; a trail starts on a moving figure only, and a jump is no move;
  - `LightingSteps.burstLight` takes a strength and a length, so sparks flash for theirs, within the audience's limit.
  Goldens: 18 boards (`test/features/theater/stage/effect_looks_golden_test.dart`, day and night × three levels) and
  `goldens.yml` extended for them; **their PNGs are pending**: they are written on Linux after the first push, and the
  unit-test job that holds the file is red until they are committed. Two local runs gave the same pictures.
- T4's code done (2026-12-31): `LightsBench(materials: true)` with a case per new renderer and the cap case (fire with
  sparks and smoke, a fire trail, rain, confetti), in "Measure all" at full, lean and minimal, in the new looks; the
  switch "New looks" in the effects lab and the effect ids lab. The cases are on the built stage rather than in the
  effects lab, whose own stage doesn't follow the detail level. "Measure all" itself ran on 2027-01-01, see below.
- T6 prepared for what is built (2026-12-31): the mark of 7,000 for `weather`, the effects catalog, the theater page,
  ADR-0030's and ADR-0023's amendments, the log. Left for after T5: "Stage settings" without the effects look, ADR-0028's
  note, `TASKS.md`'s tick.
- Checks on 2026-12-31 (local, macOS): `flutter test` 6,638 passed, 466 skipped (the goldens, compared on Linux only,
  and the opt-in evaluations); after the last edits again `test/features/theater`, `test/features/stories/script`,
  `test/architecture` and `test/tool`; analyze, format, boundaries (0 violations; `weather` 5,575 of 7,000 lines) and
  SPDX clean. The rig: both looks' frames of every kind in the git-ignored `build/eval/effect-looks`.
- After T4 (2026-12-31): `origin/main` merged (PR #320, tests only). The coordinator looked at the sheets; checked:
  - `trail-fire-night`, fixed: the trail's light was a tight disc and switched on and off within a frame. It is now
    nearly twice as wide, fades in and out over 0.3 s and glides round as the figure turns.
  - `trail-fire-night`, flames at the fox's face: no bug. They were left behind the tail before the fox turned round on
    the spot; the new flames start on the other side, behind it.
  - `leaves-day`, fixed: a stream's pieces faded over the last 30 % of their life (about three seconds of pale leaves
    in mid-air; today's stay opaque). They now stay opaque and fade within 0.3 s; a burst still thins out over 30 %.
  - The breath's light had the same tight disc and is wider now too.
- `/code-review` at medium effort on the branch (2026-12-31): seven findings, all confirmed. Six fixed, each with a
  test: still smoke, fireflies and stars faded away for good under reduced motion; the sparks of a breath and a burst
  only flew upward; a breath's last tongues vanished in mid-air; flames or a trail stopped while loading burned on;
  a figure as confetti never kept its own colours; the trail's light snapped on and off (as above). Still open: the 18
  goldens have no PNGs yet, so `flutter test` on Linux fails until `goldens.yml` has written them.
- **For T5's reading** (taste, not changed):
  - leaves and edge-on slivers: a piece turns evenly, so it shows its narrowest frame (20 % wide) for a quarter of the
    time and its half-wide frame (56 %) for another quarter; a leaf's back is 28 % paler. If leaves should read more
    clearly: let them rock instead of turning round, or widen the narrowest frame;
  - a trail draws in front of every figure, so for a moment it covers the face of a figure that turns round;
  - the built-in impact is hard to see on the fox in both looks: today thin sparks, the new one scraps of 14 to 44
    units (the fox is about 315 high) that stay close together. Larger, brighter or further-flung scraps are the levers.
- **Open question for the owner at T5** (the coordinator asks it with pictures): should the built-in impact
  (`ParticlesStep(impact)`) become paper scraps, as this plan says, or keep the hot sparks it has played since plan
  weather-renderers? `impact:paper` and `impact:sparks` exist either way. Recommendation: decide on the pictures.
- Full `flutter test` on `56b046e9`, with no edits during the run (2026-12-31): 6,653 passed, 0 failed, 466 skipped (on
  macOS the goldens aren't compared). Format, analyze, boundaries, SPDX and the docs validator pass.
- 2026-12-31 (goldens): draft PR #321 opened; the 18 goldens written by its golden job (run 53050247313), looked at as one sheet (day and night at the three detail levels) and committed; the other stage goldens are unchanged. Open: T5 to T7.
- **T4 done (2027-01-01): "Measure all" on an Android tablet emulator**, profile build, two runs, 154 cases each; numbers
  and reading in [effects](../evaluations/effects.md), "The new effect looks on the Android tablet emulator".
  - The stop condition is not met: the cap case at `minimal` delivers 240.5 frames in 4 s (60 a second; limit 30).
  - The slowest new case is lit paper at `full`, 231.5 frames against 242.5 in today's look; at `lean` and `minimal`
    the looks are level. Small cost or noise: two runs can't tell. To watch on the owner's low-end tablet.
  - Added to the bench: the same six scenes in today's looks (lab `materials today`), because the other labs' cases
    play other steps. It goes with the lab switch in T5.
  - For T5's reading: at night the light of overlapping fires, glows and lamps burns the sky out to white.
- Next: T5 on Fable from 2027-01-03, with the owner's question on the built-in impact.
- **Exception (2027-01-01):** the owner decided that this plan is finished (T5 to T7) on Opus instead of waiting for Fable
  ("do A and B as recommended"; B: a final comparison, then replacing the old effects, with pictures of the one open
  choice shown to the owner before merging). The executing session reads the frames itself. He had seen six pictures of
  the new looks before ("The pictures look good."), so T5 refines and keeps the looks.
- `main` merged (#324 to #332; `f78f4751`): `WindowLights`, `DrawnSource` and `NightStars` are out of `stage_lights.dart`.
- **T5 done (2027-01-01).** The comparison with a strip per kind: [effect-looks](../evaluations/effect-looks.md).
  - Reading: the lit side, the dark side, the bright edge and the glint read well by day; fire, bursts, smoke, fireflies,
    stars and magic by day and at night. Weak: paper sank into the night, leaves and wind showed their thin edge too
    often, the impact's scraps were small and close together.
  - Tuned once: paper takes more of the night sky's light (not in pitch black), pieces linger on their faces
    (`paperTurn`), the impact's scraps are larger, faster and further apart.
  - Fixed: fires beside each other share their light (`shareFireLight`). The grade's shader adds its lights up; the
    tests' fallback clamps them, so it shows only on a device.
  - Deleted: the lab switch, `PaperParticles`, `PaperShapes`, `DirectedParticles`, the old sparks recipe, `EffectStyle`,
    `EffectsLook` with its setting and strings. The preference's old key is taken away with the next write of the stage
    settings. `style` stays in the script and is ignored. The rig stays, for one look.
- **The built-in impact is paper scraps (owner, 2027-01-01):** he saw paper and sparks side by side, by day and at night,
  and took the plan's default ("very good assessment, implement as proposed"). `builtInImpact` stays one word.
- T6 done (2027-01-01): the catalog, the theater page with its sizes, the glossary, the architecture, notes in ADR-0028
  and ADR-0036, the log. `TASKS.md` is ticked when the pull request merges.
- **Device check of the shared fire light (2027-01-02):** the lab's night scene (a lamp, a glow, two fires) on the tablet
  emulator, with and without the fix: pure white 6 to 7 % of the picture before, 3 to 4 % after. The rest comes from lamps
  and glows, which the shader adds up as well; sharing those would change every night scene with a lamp, so it stays a
  proposal to the owner.
- **Code review (2027-01-01, medium)** on this run's commits: two findings, both fixed (`d9a36e62`). The story's mood no
  longer set the pace of wind, magic, impact and smoke (lost with the old particles; the fields have a `pace` now). The
  looks lab showed the light presets as paper when a figure was at hand.
- A read of docs and comments against the code found 13 places that still described the old looks; corrected.
- **Device tests (own AVDs, Android 14, play flavour, debug):** phone and tablet passed all eleven files: speaker_cues,
  effects_round_2, lights_stage, lights_weather, lights_rainbow, lights_samples, shadows, sample_show, sample_stories,
  stage_preview, player_pause. lights_weather failed first on the phone: it waited for sparks from the built-in impact,
  which is paper now; it asks for `impact:sparks` by name.
- **T7, local part (2027-01-02):** format, analyze, the web stage's own checks (25 tests), boundaries, SPDX and licences
  pass. `flutter test` on `c416715d` passed: 6,686 passed, 0 failed, 418 skipped (the goldens, compared on Linux only, and the
  opt-in evaluations). The run before it had one failure in `usage_views_test.dart` (drawings, untouched here): passed
  three times alone and in the last full run. Boundaries report `stories/writing` past its mark, which comes from `main`.
- Next: push, the golden job (the `effect-*` goldens and the stage settings' change), CI, merge.
- Done: merged as PR #321 (`dcd826ca`) on 2027-01-02, CI green after one rerun (a tablet job ended by an internal error of GitHub). Not to be resumed.
