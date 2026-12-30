---
type: Plan
title: "M5 · Effect pieces and props · 3/4 · Default props, replaced by the family's own"
description: "Third plan of the batch: 40 common things drawn for the app (food, treasure, nature, play, tools, make-believe, party and camp), grouped into four prop sets; no open states (opening is a part animation of the figure parts work). Each is replaced automatically by a matching figure of the scene's stage set, else of the same picture, else of the family's library by its tag, and by hand in the story editor and the System tab. The drawings are made by a recipe in the repository, never from a real child's drawing. No format change."
tags: [plan, theater, stories, drawings, props, assets, looks, tool, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T18:00:00Z }
contract_version: 3
plan_id: default-props
milestone: M5
batch: "Effect pieces and props"
revision: 2
approval: "approved by the owner 2026-12-30 with the answers to revision 1's questions (quoted in \"The owner's answers\"); the scope is revision 1's minus the four open states (the owner's addition of the same day: no open step)"
mode: detailed
baseline: 242db758
---
# M5 · Effect pieces and props · 3/4 · Default props, replaced by the family's own

Ticket: none. `TASKS.md`, M5, "Plan B 'Effect pieces and props'", line 3. Inputs:
- the owner, 2026-12-28 (FIRST_DRAFT.md, "Default props, and plan B as a small batch"): "things like treasure
  chests, cookie, pizza, (common foods), sticks, stones etc. can be used in all stories. we can offer default props
  that can be replaced manually or are replaced automatically if found in a stageset or picture."; "yes, add
  default props and split plan B as proposed."; the props are "drawn in the app's crayon style for the app (never
  from real children's drawings; CC0 drawings second; AI image generators only where their terms allow shipping in
  an open-source app)";
- plan 2 of this batch (revision 2): a prop is a role, the steps `show`, `appear` and `vanish` for every figure,
  `resolveProp`, the gatherer, the raise of a prop that is scenery, the tab "Theater box" (`SystemTab`) and its
  port, the ADR "Pieces and props are bound late, by tag; a prop is a role";
- plan [figure-roles](m5-single-figure-roles.md): main actor, scene figure, scenery; scenery a story uses is
  painted out of that scene's background;
- `tool/made_up_drawings/` (the recipe-driven generator of the made-up drawings, CC0, rebuilt byte for byte).

Mode **detailed**: shipped assets with their origin rule, a matching rule that decides what families see.

**Executes on Opus** (a mixed plan): the 40 drawings (T2) are design work and go to a Fable subagent, which also
checks them on the stage beside the sample figures.

**When and where:** after plan 2 is merged; worktree `../kritzel-theater-next`, branch `feat/default-props` from
`origin/main`.

**Revision 2 (2026-12-30)** against revision 1: the owner's answers are recorded; the four open states and
`openFile` are gone (40 pictures, not 44); a prop is a role (plan 2), so a default prop moves, bounces and is lit
like every figure; the matching rule speaks the three figure roles' words and says what it is for now that the
scan marks props; no migration appears (the plan changes no format); the baseline follows `main` at `242db758`.

## The owner's answers to revision 1's questions (2026-12-30)
1. The list of 40 props and four sets: yes; "for now lets add more if writers ask for it" (plan 4 counts the
   kinds writers invent). The four open states, also approved here, were taken out again by the owner's addition
   of the same day (verbatim in plan 2, answer 6): "the open step is basically just an animation with a part of
   the figure moving no? Maybe we can fold that into parts and animation instead of defining an extra step." A
   chest that opens is a figure with a lid part, moved by a part animation: the figure parts spike and M6's
   parts and animation work (`TASKS.md`).
2. A figure may stand in for a prop without a `prop:` tag when it is on the scene's own stage set or picture and
   its kind says so: yes. The owner added: "Yes, but the scan should already mark it a prop no?" It does, from
   plan 2 on: a newly scanned pizza carries `prop:pizza`. The rule without a tag is the safety net for what the
   scan missed and for figures scanned before plan 2.

## Outcome and scope
- **Outcome:**
  - the app ships 40 props, each with a German and an English name and aliases, a size on the stage and its sets:

    | Group | Props |
    | --- | --- |
    | Food | cookie, pizza, cake, apple, ice cream, sandwich, carrot, bone, cup |
    | Treasure | chest, coin, key, crown, map |
    | Nature | stick, stone, flower, leaf, shell |
    | Play | ball, balloon, kite, book, hat |
    | Tools | bucket, rope, lantern, umbrella, letter, gift box, basket, candle |
    | Make-believe | wand, sword, shield, flag |
    | Party and camp | garland, cushion, picnic blanket, tent |

    (40 pictures; none has a second, open picture); the lantern and the candle are light sources (`lightsource:lamp`, `lightsource:candle`) and glow as drawn ones do;
  - four prop sets: `picnic` (picnic blanket, basket, sandwich, apple, cake), `birthday` (cake, gift box, balloon,
    garland, candle), `camping` (tent, lantern, stick, bucket, rope), `pirate-ship` (chest, map, coin, sword,
    flag); a family's figure tagged `prop-set:<set>` joins its set;
  - when a story plays, each prop is the first of: the figure a parent picked; a matching figure of the scene's
    stage set; a matching figure cut from the same picture; the family's figure by its tag; the built-in prop;
  - a built-in prop is a role on the stage like a family's (plan 2): it moves, takes figure effects and is lit
    and casts a shadow;
  - the tab "Theater box" lists the props and sets with what stands in for each on this device and lets a parent pick
    another figure or go back to the app's; the story editor does the same for one story's prop.
- **Acceptance:**
  - `props.json` loads whole, without notes; every picture it names exists, has its recorded hash and is at most
    512 px on its long side; the 40 pictures together are at most 2 MB; `python3 tool/props/build.py --check`
    rebuilds them byte for byte;
  - unit tests of the order with every source present and absent, and of the matching rule (Decision 3) on the
    made-up set's tags;
  - a fixture story with a pizza, a chest that appears and is moved and the set `picnic` plays with the
    built-ins; with a family's figure tagged `prop:pizza` it plays that figure; with a pizza on the scene's stage
    set it plays that one, and when that pizza is scenery there it is painted out of that scene's background and
    shows once (goldens);
  - widget tests at phone and tablet sizes for the tab's props and sets; the integration test of plan 2 extended:
    replace the built-in cookie by hand, play, go back to the app's;
  - `no_real_drawings_guard_test.dart` passes; a new guard checks that every file under `assets/theater/props/` is
    listed in `props.json` and built by the recipe.
- **Non-goals:** open states and anything that opens (answer 1); the writer's use of props (plan 4); props in the sample stories (the new demo and test stories,
  "Story quality" plan 11); a prop editor; sounds; more than one drawing style per prop (the look presets of
  "Themes & design" style the app's screens, not the stage).

## Repository and architecture
- **The definitions** (`assets/theater/looks/props.json`, new; the looks envelope, axis `prop`; part `looks`): per
  prop its id (`prop:<kind>`), labels and aliases in German and English, a one-line writer hint only where the
  name is not enough, `file`, `sha256`, `height` (its size on the stage against the base figure
  height, 0.15 to 0.9), `sets`, `lightsource`; per set its id, labels, aliases and a layout hint (`ground`,
  `hanging`). Read as ADR-0028 says: a broken entry is skipped with a note, an unknown key kept.
- **The pictures** (`assets/theater/props/<kind>.png`, with a `README.md` that states their
  origin): transparent PNGs in the crayon style of the made-up drawings, drawn by the recipe
  `tool/props/` (`build.py`, `props.py`: one function per prop over `tool/made_up_drawings/engine.py`'s strokes
  and fills; a fixed seed per prop). They are the project's own work under the repository's licence; nothing is
  taken from a real child's drawing, an image generator or a third party.
- **The order** (`stories/script/domain/stage_things.dart`, plan 2's `resolveProp`): this plan fills the sources
  `stageSet`, `picture` and `builtIn` in `stories/stage_sets/domain/stage_things_use_case.dart` and in the
  theater's `StageTheaterImages` (the built-in's bytes from the bundle).
- **The matching rule** (`resources/domain/stage_tags.dart`, `StageTags.matchesProp(tags, kind, aliases)`):
  - anywhere: a figure tagged `prop:<kind>` (a deeper kind matches its parent: `prop:pizza:slice` is a pizza);
  - only among the figures of the scene's own stage set and picture: also a figure whose `kind` words end in the
    prop's kind or one of its aliases, when its role is scenery or scene figure (never a main actor). The scan
    marks such things as props from plan 2 on; this is the safety net for its misses and for figures scanned
    before (answer 2);
  - a match that is scenery on the scene's screen is raised for that scene (plan 2's hook into the roles plan's
    `resolveScreens`): the background is painted without it;
  - several matches: the one placed on the screen wins over one only cut from the picture, then the larger.
- **A figure in place of a built-in** stands at the built-in's height (the balancing rule of plan
  figure-balancing, `stories/stage_sets/domain/start_size.dart`, with the prop's `height` as the target), so a
  huge drawn cookie doesn't fill the stage.
- **A prop set on the stage:** its props stand along the ground line around the step's point, the widest in the
  middle, hanging ones (the garland) at the top; the layout is a pure function beside `resolveProp`
  (`layOutSet`). A family's figures tagged for the set join at the ends, at most 8 things in all.
- **The tab "Theater box"** (`drawings/library_tabs/presentation/system_tab.dart`, plan 2): the groups "Props" and "Prop
  sets" now have entries from `StagePieces.groups()`; each tile shows the built-in and, when something stands in
  for it on this device, that figure with "by tag" or "picked". The choice per prop is plan 2's (`mine`,
  `builtIn`, a picked figure; `both` is offered for sets only).
- **The scan** (`drawings/ai_scan`): the request's `prop` line names the 40 kinds as examples ("one of these if it
  fits, else your own word"), from the port; no new format version (plan 2's scan format already carries the
  list's place). No paid run: the dry-run eval covers the longer list; plan 2's live numbers are the baseline, and
  the real use is measured in plan 4's round.

```mermaid
flowchart LR
  recipe["tool/props (new): recipe, build, check"] --> art["assets/theater/props/*.png (new)"]
  defs["assets/theater/looks/props.json (new)"] --> looks["theater/looks: catalog, axis prop (changed)"]
  art --> images["theater/performance: StageTheaterImages (changed): the built-in's bytes"]
  looks --> port["StagePieces: groups, previews (changed)"]
  port --> tab["drawings: SystemTab, props and sets (changed)"]
  gather["stories/stage_sets: candidates from the stage set and the picture (changed)"] --> rule["stories/script: resolveProp, layOutSet (changed)"]
  images --> gather
  match["resources: StageTags.matchesProp (new)"] --> gather
```

## Architecture check (isaqb, planning mode, 2026-12-29)
- **P12 (medium): matching by `kind` words is a guess.** Used across the whole library it would put a drawn
  dragon's "ball" into every story. Decision: `kind` words match only inside the scene's own stage set and picture,
  where the family put the thing on purpose; everywhere else only the explicit `prop:` tag does.
- **P13 (low): the app's size.** 40 PNGs, at most 2 MB, checked by a test; the pictures are decoded only when a
  story or the tab asks for one.
- **P14 (low): two recipe tools.** `tool/props/` reuses `tool/made_up_drawings/engine.py` and adds no second
  engine; both keep their own `--check`.
- **P15 (medium): the origin rule is a hard rule.** The guard test and the README make the pictures' origin
  checkable; a prop the recipe can't draw well is left out and reported, never replaced by found art.

- **Revision 2, R9 (low): no second picture per prop.** Without open states `props.json` has one file per prop
  and the stage one picture per role; what opens is a part of a figure, built once for every figure with parts
  instead of four times as pairs of pictures.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The list | The 40 props above, no open states (answer 1): the owner's 31, plus cup, hat, basket, candle, flag, garland, cushion, picnic blanket and tent from the 48 stories' wishes and the four sets | "About 30–40", "the final list settled in the plan"; "add more if writers ask for it" | owner 2026-12-28, 2026-12-30; effects catalog |
| 2. How they are drawn | By a recipe in the repository over the made-up drawings' engine, reviewed on the stage by a Fable subagent | The owner's first choice ("drawn … for the app"); rebuilt byte for byte, so the origin is provable | owner 2026-12-28; hard rule |
| 3. Matching | As in "The matching rule" (answer 2: yes; the safety net behind the scan's marks) | P12 | isaqb, owner 2026-12-30 |
| 4. The order | Picked by hand, stage set, picture, the family's by tag, built-in | The owner's order, with the hand's pick first | owner 2026-12-28 |
| 5. The family's "the app's" choice | A parent can set a prop back to the app's picture on this device even when a tagged figure exists; a figure on the scene's own stage set still wins (it is drawn there) | The stage set is the story's place; the tab's choice is about the library | plan 2, Decision 4 |
| 6. No scan run | 0 USD in this plan | The list is examples in a request plan 2 measured; plan 4 measures the whole chain | budget |
| 7. Light | The lantern and the candle glow as `lightsource` figures do; they are optional lights (`glow:optional`), lit by the story | A lantern on a picnic at noon should not glow | plan glow-tags |

## Tasks
### T1 — The definitions
- `props.json` with every prop and set (labels, aliases, heights, sets), the schema and the codec's axis `prop`,
  `LookVocabulary.stageThings()` returns the props and sets.
- Check: `flutter test test/features/theater/looks`.

### T2 — The pictures
- `tool/props/` and the 40 PNGs, by a Fable subagent: each drawn, built, looked at on the demo meadow beside the
  sample figures (a contact sheet in `docs/evaluations/default-props/`), redrawn once where it doesn't read at
  stage size. The README, the guard test.
- Check: `python3 tool/props/build.py --check`; `flutter test test/architecture`; the size test.

### T3 — The order's new sources and the matching rule
- `StageTags.matchesProp`, the gatherer's stage set and picture sources, the built-in source,
  `StageTheaterImages`, the size rule, `layOutSet`.
- Check: the unit tests and goldens of Acceptance.

### T4 — The tab and the editor
- The tab's props and sets, "picked" and "by tag", back to the app's; the editor's prop row shows what the prop
  will be and why.
- Check: widget tests at the four sizes; the extended integration test.

### T5 — The scan's examples
- The request's `prop` line from the port; the dry-run eval's recorded answers.
- Check: `flutter test test/eval/ai_scan_eval_dry_run_test.dart test/features/drawings/ai_scan`.

### T6 — Docs and delivery
- `docs/effects-catalog.md` (a section "Default props" generated from `props.json`), `docs/modules/theater.md`,
  `stories.md`, `drawings.md`, `resources.md`, the ADR's amendment (the matching rule), `docs/log.md`, `TASKS.md`.
  The local gates, `/code-review` at medium effort, the PR, CI, the merge, the next plan's branch.

## Verification
| Acceptance | Check |
| --- | --- |
| The assets and their origin | T2's checks, the guard tests |
| The order and the matching | T3's unit tests and goldens |
| The flows | T4's widget and integration tests on Android phone and tablet |
| Structure | `python3 scripts/check_boundaries.py` |

## Authority
- **Scope:** `assets/theater/{looks,props}/**`, `tool/props/**`, `lib/features/{theater,stories,drawings,resources,editor}/**`,
  `lib/core/l10n/app_*.arb`, `pubspec.yaml` (the asset folder only), `test/**`, `integration_test/**`, `docs/**`,
  `TASKS.md`.
- **Paid:** nothing (0 USD). **Dependencies:** none new; the recipe uses what `tool/made_up_drawings/requirements.txt`
  already names.
- **VCS:** branch `feat/default-props`, commits, push, PR, merge commit, as the batch pipeline says.
- **Stop and ask:** a prop that can only be had from found or generated art; a new dependency; a format change.
- Blocking questions: none (answered 2026-12-30).

## Questions for the owner
None open. Revision 1's two questions are answered in "The owner's answers".

## Execution notes (nonbinding)
