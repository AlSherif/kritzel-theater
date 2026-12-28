---
type: Plan
title: "M5 · Lights & stage · 7/8 · Figure balancing"
description: "Seventh plan of the batch: a pure balancing rule in stories/stage_sets brings a stage set's actors to between 14 and 46 % of the stage height, keeps part of the drawn size differences, fits the widest row and the cast's area into the picture, lets props follow and leaves scenery alone. It runs when a stage set is made from pictures or from the AI scan's drafts and behind a 'Balance sizes' button in the stage set editor, never during a show; the sample pack is rebalanced once; the writer's size steps are limited on the stage. No format change: only placement values in new or rebalanced stage sets."
tags: [plan, stories, stage-sets, theater, figures, layout, samples, editor, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T23:30:00Z }
contract_version: 3
plan_id: figure-balancing
milestone: M5
batch: "Lights & stage"
revision: 1
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 7/8 · Figure balancing

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 7. Inputs:
- the lights round's report, section 6 ("Figure scale"): over the 39 committed stories (117 scenes, 616 placements)
  the height as a share of the stage has a median of 0.13 and a 90th percentile of 0.85; 281 placements are under
  0.10, 25 over 1.0; the tallest role is 7.2 times the smallest in the median scene; the size classes don't match the
  sizes. Its rule is `tools/balance.py` (`../kritzel-theater-work/lights-round/tools/`, local; copied below);
- the owner, 2026-12-25 (FIRST_DRAFT.md, "Lights round (owner, 2026-12-25)"), Q6: balancing when a stage set is
  made, plus a "Balance" button in the editor, never during a show; rebalance the sample pack once: "yep".

Mode **detailed**: a rule that changes every new stage set's placements and the shipped sample pack.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended").

**When and where:** after plan 6 is merged; worktree `../kritzel-theater-next`, branch `feat/figure-balancing`
from `origin/main`. It doesn't depend on plans 1 to 6 in code (the picture's rectangle comes from the quick wins);
its place in the batch keeps the stage's look changing in one go.

## Outcome and scope
- **Outcome:**
  - a stage set made from a picture (`makeStageSetFromImages`) or from the AI scan's drafts starts with a cast that
    can be seen and fits: no actor smaller than 14 % or taller than 46 % of the stage height (a `huge` one up to
    80 %), the figures inside the picture, neighbours hardly overlapping;
  - the stage set editor has "Balance sizes" ("Größen ausgleichen"), which applies the same rule to the open screen
    and can be undone;
  - a show never rebalances: it plays the stored placements;
  - the sample pack's nine stage sets and their stories are rebalanced once and ship as pack 3;
  - on the stage, the writer's size steps and the effects `figure:grow` and `figure:shrink` keep a figure between
    10 % and 100 % of the stage height.
- **Acceptance:**
  - unit tests of the rule: the lights round's five sets within ±0.01 of its table (below); a cast of one; no
    actors (nothing changes); a `huge` actor; a row wider than the picture; a tall picture (43 % of the stage width);
    props never enlarged and never under 6 %; scenery untouched; the result always inside the picture with the
    margins; the rule applied twice changes nothing the second time (within 0.005);
  - `makeStageSetFromImages` and the drafts use it (tests assert the actors' heights of the made-up kitchen and
    knights drawings); a stage set made before this plan is unchanged until the button is used;
  - widget tests at phone and tablet sizes, portrait and landscape: the button in the stage set editor, its undo,
    its disabled state for a screen without actors;
  - `integration_test/stage_sets_from_image_test.dart`, `stage_set_drafts_test.dart` and `sample_stories_test.dart`
    pass on Android phone and tablet in CI; a sample story's first scene has every actor between 0.14 and 0.46 of
    the stage height (through the probe);
  - the inventory of section 6 (`scale_inventory.py`'s numbers, re-run on the rebuilt sample stories by a Dart
    test in `tool/sample_stories/`) shows no placement under 0.06 or over 1.0 in the sample pack.
- **Non-goals:** rebalancing families' existing stage sets or stories automatically; a zoom for tall pictures (its
  own `TASKS.md` line: the owner agreed to keep the black bars and "plan zoom for later"); changing where the scan
  thinks a figure is; depth (larger figures behind smaller ones stays as it is).

## Repository and architecture
The rule is pure domain code of the part that owns placements:
`stories/stage_sets/domain/balance_figures.dart`.

```dart
enum BalanceKind { actor, prop, scenery }
typedef BalanceFigure = ({
  PlacedFigureId id, double x, double y,   // centre and foot line, 0..1 of the stage
  double height,                           // share of the stage height
  double aspect,                           // sprite width ÷ height
  BalanceKind kind, bool huge,
});
/// The same figures with new x, y and height. [picture] is the picture's rectangle on the stage (0..1).
List<BalanceFigure> balanceFigures(List<BalanceFigure> figures, ({double l, double t, double r, double b}) picture);
abstract final class BalanceTuning { /* the numbers below, in one place */ }
```

The rule (heights as shares of the stage height; the lights round's numbers):
1. Actors only decide. Middle height = the cast's median, clamped to 0.20..0.46.
2. New height = middle × (drawn ÷ the drawn median)^0.6, clamped to 0.14..0.46 (`huge`: up to 0.80).
3. The widest row (foot lines within 0.10) takes at most 78 % of the picture's width, and all actors' boxes
   together at most 32 % of the picture's area; otherwise all shrink by one factor, not under 0.12.
4. Props change by the cast's mean factor, are never enlarged and never under 0.06. Scenery is untouched.
5. Everything inside the picture: 2 % margin, 5 % headroom; neighbours in a row overlap by at most 15 % of the
   narrower one (pushed apart, kept inside).

| Sample set | Heights today (% of the stage) | Balanced |
| --- | --- | --- |
| elephant | 70, 38, 26, 20 | 46, 25, 17, 13 |
| robots | 69, 57, 55, 52, 24 | 46, 46, 46, 44, 28 |
| kitchen | 45, 14, 15, 11, 4 | 36, 18, 15, 11, 4 |
| tanks | 43, 24, 18, 9, 8, 7 | 32, 23, 19, 12, 12, 12 |
| knights | 42, 55, 47, 35 | 37, 39, 39, 33 |

Who calls it:
- `stories/stage_sets/domain/stage_set_from_pictures_use_case.dart` after `originalPlaces` (`drawings` keeps
  `originalPlace`: where a figure was drawn is the drawing's fact; how big it stands on a stage is the stage set's);
- the drafts from the AI scan (`stage_set_drafts.dart`);
- `stories/stage_sets/presentation/stage_set_editor_screen.dart`: the button (in the screen's tool row; a snackbar
  with "Undo"); the screen file is at 1,090 lines, so the button, its state and the mapping to `BalanceFigure` come
  as `presentation/balance_button.dart`;
- `tool/sample_stories/` rebuilds the sample sets and stories; `assets/samples/manifest.json` goes to pack 3.

A placed figure's kind for the rule: `actor` when its role acts or speaks, `prop` when it is movable, `scenery` when
fixed; `huge` from the figure's size class (`startSizeOf`, as `start_size.dart` reads it). A scale outside
`PlacedFigure.scaleRange` after balancing is clamped to the range (and the rule's result re-checked for the margins).

On the stage (`theater/stage/presentation/figure_component.dart`, where size steps apply): the figure's height after
a size step or a grow or shrink effect is clamped to 0.10..1.00 of the stage height (`effects/domain/effect_rules.dart`
holds the two numbers).

```mermaid
flowchart LR
  pictures["makeStageSetFromImages, scan drafts (changed)"] --> rule["balanceFigures (new, stories/stage_sets/domain)"]
  button["Stage set editor: Balance sizes (new)"] --> rule
  tool["tool/sample_stories (changed): rebuild, pack 3"] --> rule
  rule --> sets[("stage sets: placement values")]
  sets --> show["a show plays the stored placements (unchanged)"]
  steps["size steps, grow, shrink"] --> clamp["the stage's limit 0.10..1.00 (new)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. When | At making and on the button, never in a show | The owner's answer; a show that resizes would move what the family placed | owner Q6 |
| 2. Where the rule lives | `stories/stage_sets/domain` | Stage sets own placements (ADR-0015); `drawings` keeps the drawn place | isaqb |
| 3. Existing stage sets and stories | Untouched; the button is the way | No silent change of the family's work; no migration | owner ("a Balance button") |
| 4. The sample pack | Rebuilt once, pack 3; installed samples update as a new pack does today | The owner: "rebalance the sample pack once" | owner Q6 |
| 5. Formats | None changes: scales and places are values of the stage set format and the story format as they are | Hard rule: a bump only for a format change | repo |
| 6. Size steps | Limited at play time on the stage | The inventory's 3.15 came from a size step; the script stays as written (ADR-0026) | lights round section 6 |
| 7. The button and "Themes & design" | Built with the editor's existing controls; plan 12 of "Themes & design" (stories and editor screens) restyles it with the rest | That batch runs after this one | batch order |

## Tasks
### T1 — The rule
- `balance_figures.dart` with `BalanceTuning`; export in the part's entries as needed.
- Check: `flutter test test/features/stories/stage_sets/balance_figures_test.dart` (new; Acceptance's cases).

### T2 — Making a stage set
- The use case and the drafts call the rule (the picture's rectangle from the drawing's size, as `originalPlace`
  computes its fit).
- Check: `flutter test test/features/stories/stage_sets`; `integration_test/stage_sets_from_image_test.dart`.

### T3 — The editor's button
- `balance_button.dart`, the editor's wiring, ARB strings (German and English), the undo.
- Check: widget tests of Acceptance (`test/features/stories/stage_sets/`), `flutter analyze`.

### T4 — The stage's limit on size steps
- `effect_rules.dart`, `figure_component.dart`.
- Check: `test/features/theater/stage/theater_game_test.dart` (a size step past the limit), `effect_player_test.dart`.

### T5 — The sample pack, docs, delivery
- Rebuild with `tool/sample_stories` (its test `sample_stories_test.dart` and the pack's manifest hashes); the
  inventory test; `scripts/` checks that read the manifest.
- Docs: `docs/modules/stories.md` (the rule, the button), `docs/modules/theater.md` (the limit),
  `docs/modules/drawings.md` (a line: `originalPlace` is the drawn place only), the glossary ("Balance sizes"),
  `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/writer-lights`.

## Verification
All gates of CLAUDE.md "Build & test"; the three integration tests of Acceptance on Android phone and tablet in CI.
Deferred: the owner's look at the nine sample stories on a phone and a tablet, and at "Balance sizes" on a stage set
of his own.

## Authority
Repository edits in `lib/features/stories/stage_sets/**`, `lib/features/theater/**`, `lib/core/l10n/*.arb`,
`assets/samples/**`, `tool/sample_stories/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No format
change, no dependency, no paid request. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-25: the rule is the stage
sets' domain rule; `drawings` keeps the drawn place; no new dependency). Submitted for the owner's approval with the
batch.

Approved by the owner 2026-12-26 with the batch ("alright as recommended"); revision 1 stands.

Note (2026-12-26, no revision): the owner chose option (a) for the flats gap of plan lights-quick-wins ("Should I add (a) to the start of 'Lights & stage'?": "yes"); plan 1 (revision 2) makes the picture's rectangle the plate's rectangle in stage-set screens. T2's picture rectangle ("from the drawing's size, as `originalPlace` computes its fit") may use `drawings`' `containedInFlat` from plan 1's P1, the flat images' one contain rule. Nothing in this plan's tasks changes.

## Execution notes (nonbinding)
- Start 2026-12-28 on `feat/figure-balancing` (from `origin/main` 56ff73ec plus plan 6's two notes commits); the working tree was clean. The offline rebuild of the sample pack on `main` reproduces `assets/samples` byte for byte (checked first, so a pack 3 diff shows only this plan's change).
- T1 done: `stories/stage_sets/domain/balance_figures.dart` (`balanceFigures`, `BalanceTuning`, `balancePlacedFigures` for a screen's placed figures; the picture is the part's `PictureArea`), `test/.../balance_figures_test.dart` (16 tests). Decisions: (1) the lights round's rule is not stable when run twice (the kept-difference power compresses again), against Acceptance's "applied twice changes nothing": the rule keeps a cast whose sizes already keep its limits, caps the spread at 3 × (tallest ÷ smallest, `huge` left out) and re-measures the row and the area after the 0.12 floor; on the five sets it stays within 0.0074 of the lights round's numbers, and a random check (20,000 casts) found it stable except one overfull row of floor-sized actors. (2) Actor = role `actor` only (a movable figure that makes sounds is a prop): the table's kitchen clock needs it. (3) The middle-height floor is the plan's 0.20 and the shrink floor 0.12 (the lights round's tool used 0.196 and 0.119).
- T2 done: `StageSetFromPictures.choose` balances its parts (`balancedParts`: the picture is the plate's rectangle by `drawings`' `containedInFlat`, a part's aspect its cut-out's box, `huge` from the AI scan's size class through `hugeFigures`); every way to make a stage set from pictures (the from-image screen, several images, the AI scan's drafts, one-tap) goes through `choose`, so `stage_set_drafts.dart` (only the hints) needed no change. Tests: `balanced_sample_drawings_test.dart` (the made-up kitchen and knights of the sample pack through the use case: 0.36/0.18 and 0.37/0.39/0.39/0.33), `stage_set_from_image_test.dart` updated (Mia, the only actor, now 0.46 instead of her drawn 0.6), and the two integration tests check every actor between 0.12 and 0.46.
- T3 done: `presentation/balance_button.dart` (`BalanceSizesButton`, `balanceScreen`), wired under the figure tools of the editor's panel (shown when the screen has figures; disabled without an actor, and while it works); a snack bar "Sizes balanced" with "Undo" (it puts the screen back only if nothing else changed it), "The sizes fit already" when nothing changes; ARB strings in English and German (`stageSetBalance`, `stageSetBalanced`, `stageSetBalancedAlready`; the undo reuses `editorUndo`). Test `balance_button_test.dart` at the four sizes. The editor grew by 25 lines (the undo closure) to 1,115.
- T4 done: `FigureHeightLimits` in `effects/domain/effect_rules.dart` (0.10 and 1.00, the size factor's clamp and a grow/shrink's range); `theater_game.dart` limits a placement's scale (scene start, pan, enter) and a scale step; `FigureEffectLayer` takes the figure's size (`sizeFactor`) and keeps a grow or shrink inside the range (its spring too). Decision: the placements' scales are limited too, not only the scale steps: the writer's "size" lands in a placement's scale (`usualScale` × size). Tests: `theater_game_test.dart` (a size step past both limits), `effect_player_test.dart` (grow at 0.84, shrink at 0.105).
- T5 (pack and docs) done: `tool/sample_stories` balances the stage sets as `choose` does (`balancedParts`) and the stories once (`sample_balance.dart`: every role of a story is an actor there, balanced once per screen from its first spot; its placements, enter steps and scale steps change by one factor, so the writer's size steps stay; then `placeFigures`, the rule's step 5, keeps them inside the picture; stored sizes within the stage's limits); pack 3 (`samplePackVersion`), rebuilt offline from the kept answers: only the 9 stage sets, 22 stories and the manifest changed (the drawings byte for byte). Inventory `tool/sample_stories/sample_inventory_test.dart` (offline, prints section 6's numbers): story placements 0.12–0.50, scale steps as played within 0.10–1.00, stage set actors 0.12–0.46, median tallest ÷ smallest 2.78 (was 7.2). Decisions: (1) Acceptance's "no placement under 0.06" holds for the stories; the kitchen's prop 12 in its stage set stays at its drawn 0.04, as the lights round's own table keeps it (a prop is never enlarged); (2) the inventory reads a scale step's factor as the size the stage plays (the theater's `scaleTo(factor)` takes the base size, not the current one; the lights round's 3.15 multiplied them); (3) the scene start view's pinch (the story editor's stage) is clamped to the stage's limits too, so the editor writes what the show plays; (4) installed samples keep pack 2: a newer pack installs only new ids (Decision 4, "as a new pack does today"). The integration test `sample_stories_test.dart` checks the first scene's actors between 0.14 and 0.46 through the probe's new `figureHeights`. Docs: stories, theater, drawings, glossary, `TASKS.md`, log.
- `/code-review` (medium) on the branch: one finding, confirmed and fixed: "Balance sizes" awaited the size class reads and then applied the result to whatever screen was open (another scene could get the first scene's figures, a drag made meanwhile was overwritten). The button keeps the screen it balanced, drops the result when the open screen changed, and the editor applies it only onto that screen unchanged (`onBalanced(from, balanced)`); a widget test with a slow catalog switches scenes mid-way (fails without the fix).
- `document-with-okf` impact check: four gaps fixed (the architecture's and the stories page's "pack 2", the probe's `figureHeights`, the scene start view's pinch limits); OKF validator conformant (5 known warnings).
- Device check on a CI-like temporary tablet AVD (API 34, swiftshader, cold boot, animations off, suite APK `--flavor play`): `sample_stories_test` (with the first scene's heights), `stage_sets_from_image_test`, `stage_set_drafts_test` all passed; screenshots looked at: the editor with "Balance sizes" (kitchen from an image, the boy and the cat balanced inside the picture), the drafts' editor (owl and fox balanced, the tree as drawn), the sample kitchen at night in the show, the library's samples. The AVD was deleted afterwards.
- "Measure all" on the iPad Pro 13-inch (M5) simulator (debug), `main` 56ff73ec's `lib/` against this branch: 118 cases, raster p90 within ±0.5 ms (median change 0.0 ms), frames over 16.7 ms only the first-frame build spikes of the confetti and worst cases that `main` shows too. The plan draws nothing new; the clamps cost nothing measurable.
- Local gates on the final state (2026-12-28): `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` (5176 passed, 32 skipped, before the review fix; the affected files again after it), `check_boundaries` (0 violations), `check_spdx`, `check_licenses.sh` (allowlisted only), `check_website` and `check_store_texts`, `fetch_assets --check`, build_runner (no change). Intent: push `feat/figure-balancing` and open its PR; the coordinator watches CI and merges.
- Pushed `feat/figure-balancing` (head d1780891) and opened PR #244 (https://github.com/AlSherif/kritzel-theater/pull/244); runs: CI 52221968376, Platform 52221968391, CLA 52221968517. This note stays local (no notes-only push).
- Platform run 52221968391 failed in android-test (phone 2/3): `lights_stage_test`'s "weather-storm-rain: not within 1 min" (plan 5's wait for rain > 100 alive). From the code: the storm's downpour field keeps at most its target (150 × the detail level's factor × the intensity, capped at 150), at most 85 % of it as drops beside the splashes, which on a slow emulator last about a frame. So the count settles near 100–130 and a fixed 100 passes only sometimes. Fix: the probe's `weather` gains `rainTarget` (the rain fields' own targets), and the wait is rain ≥ 0.6 × rainTarget. This is independent of the detail level and the frame rate, with no time guess. A unit test in `scene_looks_test` checks rain within 0.6 × target..target. The file's other weather waits are latched maxima (the bolt, the sparks) or tweened strengths with fixed ends (the bows, the clouds), so they were left as they are. On a CI-like Pixel 7 emulator (API 34, swiftshader, cold boot, animations off, settled, `--flavor play`), `lights_stage_test` passed three times: once with the old wait, twice with the new one. The storm screenshot looked right (thin streaks on the stormy street). Gates: format, analyze, theater and tool tests (952), boundaries, SPDX. Intent: push with the held notes commit and refresh the PR body's links.
- Pushed head acc0718c (with the held notes commit) and refreshed the PR #244 body's links; runs: CI 52229951079, Platform 52229951091, CLA 52229947107. This note stays local.
- Done: merged 2026-12-28 as PR #244 (merge commit ae765e7f; one CI fix on the way: the storm screenshot waits for the rain's own target, `rainTarget`, instead of a fixed count); the owner's device checks are open (the nine sample stories of pack 3 on a fresh install, "Balance sizes" and Undo on an own stage set, a new stage set from an own picture starting balanced, on a phone and a tablet). Not to be resumed.
