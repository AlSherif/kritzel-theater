---
type: Plan
title: "M4 · Story foundations · 3/5 · Effects spike"
description: "Finds how stage effects (sparkle and magic, day, night and light, rain, wind, clouds, snow) and figure effects (bow, stretch, squash, shake, jump and the rest of the action effects v1 list) look in the app's hand-made paper and crayon style, close to each story's own drawings: an inventory of every effect request and stage wish in the story spike's answers, Flame prototypes (particles of procedurally drawn paper cut-outs, tints, simple shaders) coloured from the drawing's main colours and paced by the story's mood, an effects lab and story overlay in the debug-only developer player for the owner's phone, and docs/evaluations/effects.md with the chosen looks and the parameters the M4 script format change must hold. No AI spend, no format change."
tags: [plan, theater, effects, flame, particles, style, spike, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T22:00:00Z }
contract_version: 3
plan_id: effects-spike
milestone: M4
batch: "Story foundations"
revision: 1
mode: detailed
baseline: dc6733f
---
# M4 · Story foundations · 3/5 · Effects spike

Ticket: none. TASKS.md, M4: "Spike: stage and figure effects" (new line, owner 2026-12-18: "Do we have effects planned
in already? if not we need a spike for that, maybe some particle effect and whatever else is possible, of course it
should try to stay as close to the style of a story as possible"), feeding "M4 script format change" (FIRST_DRAFT.md
"Decided after the story spike", decision 4: stage effects sparkle, day and night, rain, wind; figure effects bow,
stretch, shake, jump) and "Action effects on whole figures v1" (squash flat, stretch, tilt, shake, wobble, spin, hop,
fall over, grow and shrink, anchored at the feet). Batch plan 3 of 5, after plan 2. Mode **detailed**: a spike whose
result fixes the format change's parameters; it adds rendering code to `theater` that plan 4 wires in.

## Outcome and scope
- **Outcome:**
  1. An inventory of every effect request (`effect` steps and their free text) and every non-empty `stageWish` in the
     story spike's committed answers (`docs/evaluations/story-generation/raw/**`, 184 files, 120 flow-c stories plus
     flows a, b and change), clustered by kind, target (stage or figure), strength words and timing, with counts per
     language and model (the evaluation counted sparkle 44, light 16, weather 16, figure effects 19, stage wishes 65).
  2. Prototype looks in Flame for each stage kind (sparkle/magic, night, day, lamp or spot light, rain, wind, clouds,
     snow) and each figure effect (bow, stretch, squash flat, tilt, shake, wobble, jump/hop, fall over, grow, shrink;
     spin exists), two looks where the style question is open, all built from procedurally drawn paper cut-outs,
     crayon-like strokes, tints and at most simple fragment shaders: no third-party art, no images in the repo.
  3. Colours from the drawing's main colours (`MeasuredDrawing.colours`, AI scan metadata) with a fallback palette;
     strength and speed from an intensity and a mood (calm, cheerful, exciting, spooky-but-kind: the mood list links
     to the later story modifiers spike).
  4. The developer player (`tool/story_player_main.dart`, debug-only guard stays) gets an **effects lab** (pick a
     plate or paper, a figure, an effect, intensity, mood, palette; play, repeat, reduced motion on/off) and a **story
     overlay** mode (a bundle story plays with its scenes' requested stage effects layered over the stage at the
     requested step), so the owner can watch on the phone.
  5. `docs/evaluations/effects.md` (type Evaluation): inventory, looks with screenshots on **demo drawings or paper
     only** (never the real photos), frame times, recommendations, and the parameter list the format change must hold.
- **Non-goals:** no change to `story_script`, the storage or LLM format, `StagePort` or the theater barrel; no effect
  in the app's own shows yet (plan 4 wires them); no paid requests; no mouths (TASKS "Mouths": a parts and theater
  feature without a format change); no part-level motions (M6 mesh).

## Repository and architecture
- Stage: `theater/presentation/theater_game.dart` (761 lines), `figure_component.dart` (552: Flame `MoveEffect`,
  `RotateEffect`, `ScaleEffect`, `SequenceEffect` for the existing gestures, the speaker glow), `backdrop_component.dart`,
  `curtain_component.dart` (gradients), `stage_vignette.dart`; `SpeakerCueStyle.shown(reduceMotion:)` already maps
  moving styles to a still one under reduced motion (`theater/domain/stage_style.dart`).
- Crayon drawing helper for the demo art: `lib/app/demo/crayon.dart` (in the composition root; the theater can't import
  it).
- Developer player: `tool/story_player_main.dart` (debug-only, outside `lib/`, reads `build/eval/story-player/` built by
  `KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart`, which cuts the six local real photos;
  on this machine a bundle exists in `../kritzel-theater-next/build/eval/story-player/`). The bundle's stories are
  mapped scripts (effects were dropped in the mapping and recorded as needs); the raw answers keep them.
- LLM format prototype: `test/eval/story_format.dart` (`effect` action: who = role or "stage", text = the effect's
  name; `stageWish` per scene).

```mermaid
flowchart LR
  raw[("story-generation/raw answers")] --> inv["effects inventory (new, test/eval)"]
  inv --> sidecar["bundle sidecar: requested effects per story and scene (new)"]
  bundle["story_player_bundle_test (changed): + palettes"] --> player
  sidecar --> player["developer player (changed): effects lab + story overlay"]
  player --> fx["theater/presentation/effects (new): stage and figure effect components"]
  fx --> eval["docs/evaluations/effects.md (new)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Where the prototypes live | `lib/features/theater/presentation/effects/`: Flame components and effects parameterised by a theater-internal `EffectLook` (kind, intensity 0..1, palette as ARGB list, speed, duration, direction, target layer: behind figures / over everything / on a figure), not exported by the barrel, not used by the runner. Plan 4 maps the format's steps onto them | The chosen looks become production code without a rewrite; nothing in the app plays them until plan 4 | repo |
| 2. How the player reaches them | The developer player imports the effects folder directly (like its existing import of `stories`' codec, review B8: acceptable for a debug tool outside `lib/`); the lab hosts its own small `FlameGame` with a backdrop and figure sprites; the story overlay stacks a transparent effects layer over `TheaterScreen` and times stage effects from the scene start (an approximation is fine for a look check) | Keeps the theater's public interface unchanged before plan 4 decides it | repo |
| 3. Style | Paper-cut particles: shapes drawn with jittered paths (stars, drops, flakes, leaves, cloud blobs) with a darker crayon edge and a slight paper grain; motion slightly stepped or wobbly rather than physically smooth; light as tints (multiply / screen blend) with a soft vignette or a cut-paper moon/sun; at most one fragment shader per kind, only where a tint can't do it (try it for night and lamp light), with a tint fallback. Procedural shapes and a shared crayon stroke helper live in `theater/presentation/effects/`; if that duplicates `lib/app/demo/crayon.dart`, move the generic stroke code to `lib/core/` (technical, no rules) and use it from both | "close to the style of a story"; no third-party art | owner |
| 4. Colours | Default from the scene drawing's main colours (`MeasuredDrawing.colours`, up to three, with shares); a rule per kind (e.g. sparkle in the lightest strong colour plus gold, rain from the drawing's blue or a crayon grey, night tint toward the darkest blue) and a fallback palette for paper scenes; the bundle builder adds each plate's drawing palette to `index.json` through `drawings`' own measurement code (no new colour code) | The drawing's colours keep effects in its style | owner |
| 5. Mood and intensity | Intensity 0..1 sets particle count, size spread and tint strength; mood scales speed and easing (calm slower and softer, exciting faster with overshoot, spooky-but-kind darker tint without fast flicker). The mood list stays open for the modifiers spike | Owner: strength and speed by mood | owner |
| 6. Budget | Particle cap per effect and in total (measure; start at 150), frame time under 16 ms on the Android emulator and the iPhone simulator with two stage effects and a figure effect at once; reduced motion turns falling and flying particles into a still tint or a few static cut-outs | Kids' tablets are not new; accessibility | CLAUDE.md |
| 7. Owner viewing | Non-blocking (**owner question 6**): the spike merges with recommended looks and parameters; plan 4 builds on the parameters; the owner's later choices of look change only presentation code | Keeps the batch moving; parameters are look-independent | — |

## Tasks
### T1 — Inventory
- `test/eval/story_effects_inventory.dart` + a test runnable without a key (`flutter test test/eval/story_effects_inventory_test.dart`)
  reading the raw answers: every `effect` step (who, text, scene, position, together with what) and every `stageWish`;
  a hand-checked mapping table text → kind (keep it in the Dart file, small), counts; writes
  `docs/evaluations/effects/inventory.json` (text only, from committed answers) and prints the summary.
- Check: the counts reproduce the evaluation's (sparkle 44, light 16, weather 16, figure 19, wishes 65) or the
  difference is explained.

### T2 — Effect components
- Decisions 1, 3–6: stage effects and figure effects in `theater/presentation/effects/`, each one-shot or lasting (with
  a fade out), anchored at the figure's feet for figure effects; flame tests (`flame_test`) that each builds, runs to
  its end, removes itself, honours the particle cap and reduced motion.
- Check: `flutter test test/features/theater/effects/`; analyze clean.

### T3 — Developer player and bundle
- `tool/story_player_main.dart` (lab + overlay, Decision 2; split into files under `tool/story_player/` if it grows),
  `test/eval/story_player_bundle_test.dart` (palettes, the effects sidecar per story from T1).
- Check: the lab and a story with effects run on an Android emulator and the iPhone simulator; screenshots for the
  evaluation from demo drawings (`lib/app/demo/`) or paper only.

### T4 — Measure
- Frame times and particle counts per effect and for the worst combination (Decision 6) on the Android emulator and the
  iPhone simulator (and a connected phone if available), with and without the shader variants; record.

### T5 — Evaluation and docs
- `docs/evaluations/effects.md`: inventory summary; per kind the look(s), screenshots, colour and mood rules, cost;
  recommendations; **the parameter list for the format change**: per kind its target (stage, a role), intensity,
  colour (explicit ARGB or "from the drawing"), start (a step in the timeline, or `together` with another), duration
  or lasting until the scene ends or until replaced, direction and angle where it applies (wind, fall over, tilt),
  layering, how two stage effects combine, which kinds the LLM format should offer and which free-text wishes stay
  unmapped; the owner's choices to make. Linked from `docs/evaluations/index.md`; `docs/modules/theater.md` gets a
  short "Effects (prototypes)" note; `TASKS.md` spike line ticked with the result; `docs/log.md`.
- Check: OKF validator conformant.

### T6 — Delivery
- The batch pipeline: branch `feat/effects-spike`, `/code-review` medium, PR (owner's watching instructions: how to
  build the bundle and run the player on the phone), CI green, merge; next plan's branch `feat/script-format-change`
  with the `Done` line.

## Verification
All gates; the inventory test and the effect component tests in `flutter test`; the lab on an Android emulator and the
iPhone simulator (runtime evidence: screenshots and frame times in the evaluation). No native change, no local iOS
suite. Owner acceptance (non-blocking, pending in the PR): watching the lab and two or three stories with effects on
their phone.

## Authority
Repository edits as listed (`lib/features/theater/presentation/effects/`, `lib/core/` only for the shared crayon
helper, `tool/`, `test/eval/`, `test/features/theater/`, docs); local simulators, emulators and a connected device;
reading the local photo bundle (never committed). No new dependency (Flame's particle system and Flutter's fragment
shaders are already available; a shader file under `shaders/` declared in `pubspec.yaml` is allowed). No paid
requests. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review; architecture check with `isaqb-software-architect` (planning mode) on the batch, findings
folded in; submitted for approval with the batch.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 with the recommendations; plan 1 at revision 2 for role voices on every synthesized voice.
- Start 2026-12-19 in the worktree `kritzel-theater-next`, branch `feat/effects-spike` (from origin/main 2e0662b, 3 unpushed docs commits of plan 2's close kept); clean tree before the first edit. Adapted to plans 1 and 2: neither touched `theater/presentation` beyond voices, `stories` parts and `resources` are not involved; the developer player's import of the story codec now reads `stories/library/...` (plan 2 already changed it).
- T1 done: `test/eval/story_effects_inventory.dart` + `_test.dart`, `docs/evaluations/effects/inventory.json` (184 answers, 171 effect steps, 141 wishes). The evaluation's counts reproduce from the stored needs (44/16/16/2/19/65); by target as written, 2 sparkles move from stage to figure (their role was over the spike mapping's 4-role cap): 42/16/16/2/21/65. Decision: the test checks the committed inventory is current and rewrites it only with `KRITZEL_EFFECTS_INVENTORY=1` (no file writes in CI).
- T2 done: `lib/features/theater/presentation/effects/` (`effect_look.dart`, `effect_palette.dart` (both pure Dart, so they can move to the domain with plan 4), `paper_shapes.dart`, `paper_particles.dart`, `stage_light.dart`, `stage_effects.dart`, `figure_effects.dart`), `shaders/paper_light.frag` (declared in `pubspec.yaml`), the generic `Crayon` moved to `lib/core/crayon.dart` (`lib/app/demo/crayon.dart` re-exports it and keeps the demo paper); `test/features/theater/effects/effects_test.dart` 45 passed, analyze clean, boundaries 0, SPDX 0. Decisions: own particle field (struct-of-arrays, one `drawRawAtlas` per field) instead of Flame's `ParticleSystemComponent` (one draw call, a shared budget, stop-motion steps); the two looks are `EffectStyle.paper` (cut-outs in 1/12 s steps, flat tints) and `EffectStyle.crayon` (strokes moving smoothly, the hatched shader for night and lamp); the shader loads in `flutter test` too; caps 150 per effect, 300 in total (to be measured in T4); reduced motion: 8 still cut-outs per field, figure one-shots skipped, lasting poses taken in 0.2 s.
- T3 done: effects lab and story overlay in the developer player (`tool/story_player/`: `bundle.dart`, `effects_lab.dart`, `story_overlay.dart`; `tool/story_player_main.dart`); the bundle builder writes plate colours and story effects into `index.json` (178 stories, 132 with effects or wishes). Run on the Android emulator (Pixel 7) and the iPhone simulator (iPhone 18 Pro): the lab's tour of every kind, style, figure effect, mood and reduced motion, and a story with effects on each (`library-winter-c` snow on Android, `meadow-storm-c` rain plus clouds on iOS; screenshots of family drawings stay local). Look fixes after the first screenshots (commit 09c1a22): bigger paper sparkles and snowflakes, the lamp's darkness in the night colour instead of orange, the shader's hatching without the visible cell grid (smooth value noise), and a wide figure (an animal from the side) falls onto its back about its middle instead of tipping onto its nose (decision: no extra field). The overlay label lost its debug underline. Known in the tool only: the overlay draws over the player's close button (it passes taps through).
- T4 done: frame times with `EFFECTS_LAB_AUTO=bench` (debug builds; emulators and simulators run no profile builds) on both: iPhone simulator raster idle 0.7 ms p50, every single effect ≤ 1.8 ms, the cap case (every kind, 300 particles, the lamp shader, a hop) 2.1 / 2.6 / 8.3 ms p50/p90/max; the shader costs about 0.1 ms over the flat tint. The Android emulator's raster sits at its frame sync (16.4–16.6 ms p50 for every case, idle included), so it shows no difference between effects; one 110 ms one-off frame. Caps kept: 150 per effect, 300 per stage (the cap case held exactly 300). A real older tablet is unmeasured (none connected): a follow-up line in TASKS.md and the owner's phone run.
- T5 done: `docs/evaluations/effects.md` (inventory, looks with 33 screenshots of the demo meadow and fox in `docs/evaluations/effects/`, colours and moods, cost, how to watch, findings E1–E6, recommendations, the parameter list for script-format-change, the owner's non-blocking choices), linked from `docs/evaluations/index.md`; `docs/modules/theater.md` section "Effects (prototypes)" and the internal layout; `architecture.md` §5 names the `Crayon` toolkit in `lib/core`; TASKS.md spike line ticked plus a follow-up line (E1 sky placement, older tablet, thunder and rainbow); `docs/log.md`. OKF validator: conformant (the 2 known warnings).
- Gates on the final code: `dart format` (lib, test, integration_test, test_driver, tool) clean; `flutter analyze` no issues; `flutter test` 2014 passed, 3 skipped (before the review fixes; after them the effects tests 49 passed, analyze clean); `check_boundaries` 0 violations; `check_spdx`; `check_licenses.sh`; `build_runner` no diff; OKF validator conformant (2 known warnings). Integration tests `sample_show_test` and `app_test` (the `Crayon` move and the shader asset) passed on the Android phone (Pixel 7) and tablet (Pixel Tablet) emulators; iOS left to the nightly run (no native change).
- `/code-review` medium on the branch: 3 findings. Fixed (ad14918): a figure effect after a kept pose snapped upright (now blends from the kept pose; test), a lasting stage effect with a duration ended only its particles (now ends as a whole, a replaced one not by the old timer; 2 tests). Not confirmed: "the overlay's multiply tints cover the stage" (a separate `GameWidget` layer): a night story in the overlay darkens the plate visibly on both the iPhone simulator and the Android emulator (screenshots local, family drawings).
- Intent: push `feat/effects-spike` with upstream (`git push -u origin feat/effects-spike`) and open the PR.
- Pushed `feat/effects-spike` (head 1816da5, upstream set); PR #109 https://github.com/AlSherif/kritzel-theater/pull/109 (body from pr-summary, head-SHA links, watching instructions); CI runs: CI 50450742386, Platform 50450742488, CLA 50450742414. This note is a local commit, not pushed (the head stays 1816da5 while CI runs).
- Done: merged as PR #109 (merge 2619bf2, 2026-12-19); CI green at head 1816da5; the owner's phone viewing and look choices, the older-tablet measurement and the follow-ups in TASKS.md stay open. Not to be resumed.
