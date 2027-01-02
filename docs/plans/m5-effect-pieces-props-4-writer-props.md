---
type: Plan
title: "M5 · Effect pieces and props · 4/4 · The writer's words for fire, dust, impacts, trails, pieces and props, their check and the batch close-out"
description: "Fourth plan of the batch, story work on Fable: the new effects (fire, dust, smoke, sparks, impact and trail with a material), the props (roles that are things, taking every figure step), prop sets, the steps show, appear and vanish for every figure and an effect's piece are offered to the playwright and the stager; a live check with the story models, up to 1.00 USD on the eval key: with the default story models at the time it runs: use, the right moment and wrong uses on 48 cells that invite the effects, overuse on 24 that don't, props that move and figures that are shown, appear or vanish counted, blind pairs with and without the new words, a comparison page of every effect and 'Measure all' (at least 30 fps on the low-end tablet); then the final assess-and-adjust round, both story models on the real drawings (local, counts only), and the batch close-out."
tags: [plan, stories, writing, playwright, theater, effects, props, pieces, writer, prompt, eval, budget, close-out, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T18:00:00Z }
contract_version: 3
plan_id: writer-props
milestone: M5
batch: "Effect pieces and props"
revision: 2
approval: "approved by the owner 2026-12-30 with the answers to revision 1's questions (quoted in \"The owner's answers\"); the scope is widened as plan 2's (a prop is a role, show, appear and vanish for every figure, no open step); the budget stays up to 1.00 USD"
mode: detailed
baseline: 242db758
---
# M5 · Effect pieces and props · 4/4 · The writer's words for fire, dust, impacts, trails, pieces and props, their check and the batch close-out

Ticket: none. `TASKS.md`, M5, "Plan B 'Effect pieces and props'", line 4. Inputs:
- the owner, 2026-12-28 (FIRST_DRAFT.md, "Fire, impacts, dust and trails"): "This is a lot more choice for the ai
  but i think makes for very good story tools. Can we evaluate that?"; "yes, up to 1.00 USD for plan B's writer
  check"; the evaluation as described there (about 48 stories on inviting cells, about 24 on others, the same cells
  with and without the new words read blind in pairs, a comparison page, "Measure all");
- the owner, 2026-12-28 ("Default props …"): the writer "gets the props by name and picks them like the effects";
  the check "also tests that it uses a prop where the story has one and does not hand props out everywhere";
- the owner, 2026-12-23: "Everything you create should be checked against ai for real usage at some point";
  "maybe we merge those two as final assessment and adjustment" (the round on the real drawings with marked
  pieces, props and prop sets against stories with only what is in the scene);
- the owner's rules for evaluations: pairs use identical inputs, shown on the page, and the page says what differs;
  every run's inputs (names, casts, prompts) are read before its results are trusted;
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md) (the play first, then the staging), plans 1 to 3
  of this batch, plan [writer-lights](m5-lights-stage-8-writer-lights.md) (how the last such check ran);
- two open follow-ups this round takes in: the storm labels of the effect structure eval, with Haiku 5.5's states
  and changes (`TASKS.md`, plan effects-round-2, T12), and the shadow wishes (plan shadows, T9).

**Revision 2 (2026-12-30)** against revision 1: the owner's answers are recorded; the stager's words follow
plan 2's revision 2 (a prop is brought on by using it, takes every action a figure takes; `show`, `appear` and
`vanish` for every figure; no `open`); the check uses the default story models at the time it runs and counts
props that move, the new steps on figures, props given a line and wishes for something to open; the role words
are the figure roles plan's; the baseline follows `main` at `242db758`.

## The owner's answers to revision 1's questions (2026-12-30)
1. Stay within 1.00 USD (pairs on 24 of the 72 cells, 12 stories on three real pictures): yes.
2. On the models: the check uses the default story models at the time it runs (the owner may change the default
   writer after the five-writer comparison), and it counts props that move and the new `show`, `appear` and
   `vanish` uses on figures.
3. From plan 2's answers (verbatim there): a prop "can just be another role, it‘s a role that comes in as needed
   and is removed as needed without being explicitly added as a role or figure. And props should definetely be
   able to move etc."; the steps but `open` "should also be available for all figures"; and, the same day, "the
   open step is basically just an animation with a part of the figure moving no? Maybe we can fold that into
   parts and animation instead of defining an extra step."
4. On the default props (plan 3): "for now lets add more if writers ask for it": the check lists the kinds the
   models invent.

Mode **detailed**: the writer's request (a measured prompt), an LLM format change, paid requests, the batch's
close-out.

**Executes on Fable** (story generation work: the writer's prompts, the evaluation, reading the stories;
CLAUDE.md, "Story generation work").

**When and where:** after plan 3 is merged; worktree `../kritzel-theater-next`, branch `feat/writer-props` from
`origin/main`. The last plan of the batch: it ends with the close-out on `docs/close-effect-pieces-props`; the
batch's architecture review follows.

## Outcome and scope
- **Outcome:**
  - the **playwright** (plain text, no stage grammar) is told which things are at hand: the family's props first,
    then the app's, by name, in one capped line of the commission; its stage directions may name them and the
    new effects in plain words ("the pizza slides across the table", "dust flies up");
  - the **stager** gets the new effects in its menu (`offered: true`), the things at hand with their ids, the
    actions `show`, `appear` and `vanish` for every figure, and an effect's `piece`. A prop needs no entry in a
    list: the stager uses a thing's id as `who` in any action a figure takes (move, bounce, spin, a figure
    effect, a glow, a trail), and the thing is on stage from then on. Its format (the next LLM format version, 5
    expected, not stored) has them; it no longer asks for a story's `style`;
  - the rules, two sentences in the instructions: an effect or a prop belongs to a moment of the story (a fall,
    a race, a fight, a fire, a gift); most scenes need none. No rule says what a prop may not do: it may move,
    fly, vanish or be given a line if the story wants that ("Creativity must always be king");
  - a measured answer to: how often the models use each new word, whether at the right moment, what they misuse,
    whether stories without a reason get more effects than today, whether stories with the new words read as well
    as without them, which props and pieces they pick, how often they invent a kind the app doesn't have (the
    list for "add more if writers ask for it"), how often a prop moves or takes another figure step, how often
    `show`, `appear` and `vanish` are used on figures instead of `enter` and `exit`, how often a prop is given a
    line, how often a story wants something to open, to be held or to be handed over (the input for the figure
    parts work), and whether marking pieces and props helps against "only what is in the scene";
  - wording, aliases and hints adjusted once from it and measured again; a word the models ignore gets a clearer
    hint or is taken out of the menu and reported;
  - every new effect is on the comparison page and in "Measure all";
  - the batch is closed: docs, `TASKS.md`, CLAUDE.md's batch paragraph, the close-out PR.
- **Acceptance:**
  - unit tests: the menu, the props line and the instructions stay within their caps and the request within the
    writer's and the stager's input limits; the mapper maps the three steps on a cast figure and on a prop, a
    prop first named in any action (it lists it in the script's `props`), a set (expanded to its props with
    `layOutSet`), `piece`, and keeps an unknown prop kind as written (ADR-0026); the dry-run evals pass;
  - the check's thresholds on the default writer and stager, after the adjustment:
    - inviting cells: at least 60 % of the 48 stories use a fitting new effect or prop, and at least 80 % of the
      uses sit at the right moment (read by the session, blind to the arm);
    - other cells: effects a minute at most 1.25 times today's on the same cells; props in at most 2 of 24;
    - wrong uses (fire where nothing burns, an impact without a hit, a prop nobody uses, a figure that vanishes
      or appears without a reason in the story) in at most 10 % of all stories;
    - counted without a threshold: props that move or take another figure step, `show`, `appear` and `vanish`
      on figures, props given a line, wishes for something to open, to be held or handed over;
    - blind pairs: the stories with the new words lose fewer than 60 % of the decided pairs;
    - valid stories no fewer than the last recorded rate minus one story;
  - a missed threshold is reported with the numbers and the options, not tuned away by another paid round;
  - `integration_test/make_story_test.dart` and `one_tap_story_test.dart` pass (fake author) on Android phone and
    tablet in CI;
  - the owner's low-end tablet run of "Measure all" shows at least 30 fps for every case (pending acceptance if
    the tablet run comes after the merge).
- **Non-goals:** new effects or props (findings go to `TASKS.md`); an action for opening, holding or handing
  over (the figure parts work; the stager is not told of one); the staging screen's extension and the new
  demo and test stories ("Story quality" plan 11, which runs after this batch and the basic figure animation);
  sounds; a third paid round.

## Repository and architecture
- **Definitions** (`assets/theater/looks/effects.json`, `props.json`, `pieces.json`): `offered: true`; hints of
  one line each, written for a model ("`impact:dust`: someone falls or lands: a puff of dust where they hit").
- **The playwright** (`stories/playwright/domain/play_commission.dart`, `stories/writing/domain/play_commission_source.dart`,
  the prompts in `stories/playwright/data/prompts/`): `PlayCommission` gains `things` (names in the story's
  language; the family's tagged figures and the scene's own first, then the app's props; capped at 400
  characters). `playwright` still knows no id or coordinate.
- **The stager** (`stories/writing/data/llm/`: `story_llm_format.dart` to format 5, `staging_format.dart`,
  `staging_mapping.dart`, `effect_mapping.dart`, `story_llm_instructions.dart`; `stories/writing/domain/effect_menu_text.dart`
  and a new `stage_things_text.dart`): actions `show`, `appear` and `vanish` with `who` (any role: a cast
  figure or a thing's id), `x`, `y`, `amount` (size) and `text` (the look); every existing action with a `who`
  takes a thing's id too; no `props` list in the answer: the mapper (`staging_mapping.dart`) lists a thing in the
  script's `props` when an action first names it, with the kind and name the things line gave, and keeps a `who`
  that is neither cast nor at hand as a prop of that word (a placeholder on stage, the word kept); `piece` as an
  effect setting word. The sheets use the figure roles plan's words (main actor, scene figure, scenery); a
  scenery figure the stager shows or lets appear is raised like one it lets enter. The built-in `particles` texts `impact` and `smoke` leave the
  instructions (the ids replace them; the mapper still reads them).
- **What the writer is told is what plays:** the props line and the stager's list come from
  `stories/stage_sets`' gatherer (plan 2), the same the stage uses.
- **Sizes:** `stories/writing` is past its mark (9,124 of 9,000 lines; `TASKS.md`, "Story quality", plan
  fact-cards' follow-up). This plan adds about 300; the text goes into the new file, `story_request.dart` (mark
  750) gets wiring only. If the follow-up's cut has not happened, the PR names it again; no mark is raised here.
- **The eval** (`test/eval/story_quality/props_effects_check.dart` with its test and a dry run on recorded
  answers): it reuses the harness's sends, clean inputs (`clean_inputs.dart`), judges, pairs page and ledger.
  Counters by code: each new id and step per story, effects a minute, props per story, unknown kinds, the pieces
  and tags chosen, storm ids with their accepted alternatives, shadow wishes. The right moment and wrong uses are
  read by the executing session on a page that hides the arm.
- **The budget's line:** `test/eval/story_quality/budget.json` gets a round `effect-pieces-props` of 1.00 USD,
  moved from the reserve `other-batches` (which names "plan B's round"); every paid run starts and ends through
  the ledger.

```mermaid
flowchart LR
  defs["effects.json, props.json, pieces.json (changed): offered, hints"] --> vocab["TheaterLookVocabulary"]
  gather["stories/stage_sets: the gatherer (plan 2)"] --> things["writing: stage_things_text (new)"]
  vocab --> things
  things --> play["playwright: PlayCommission.things (changed)"]
  things --> stager["stager: LLM format 5 (changed)"]
  stager --> models["story models (paid)"]
  models --> check["props_effects_check (new): counters, blind pairs"]
  check --> adjust["one adjustment: hints, aliases, the menu"]
  adjust --> defs
  check --> docs["effect-words, story-generation, effects catalog (changed)"]
```

## The check
All arms of a comparison use the same cells, drawings, casts, prompts and models; the page lists them and says
what differs (only the new words in the request). Before a run counts, its inputs are read (the cells' prompts,
each job's cast and things).

| Step | What | Inputs | Stories | Estimate |
| --- | --- | --- | --- | --- |
| A. Use and overuse | The default writer and stager at the time the check runs, new words offered | 48 inviting cells (falls, races, fights, fire and cooking, cleaning, gifts and picnics, chests and treasure), 24 others from the matrix; the made-up drawings (set M), half German, half English | 72 | 0.60 USD |
| B. Without the words | The same request with the menu and things of `main` before plan 1 | 24 of A's cells (16 inviting, 8 others), the same drawings and languages | 24 | 0.20 USD |
| C. Blind pairs | A against B on those 24 cells: the harness's two screen judges, and the session reading the shuffled pairs page | – | – | 0.04 USD |
| D. One adjustment | Hints, aliases, the menu; rerun of the cells that failed | at most 6 cells | 6 | 0.05 USD |
| E. The real drawings | The default stager at the time and the second story model of effects round 2 (Muse Ember 1.1 and Haiku 5.5 unless a default changed), each as the stager behind the default writer, on the three real pictures of set R: once with marked pieces, props and sets, once with only what is in the scene; local, counts only | 3 drawings × 2 models × 2 arms | 12 | 0.10 USD |
| | | | **114** | **0.99 USD** |

- E answers the merged spike's questions from its two arms: which pieces, props and tags the models choose, how
  often they invent one, which descriptions help. It also counts Haiku's states and changes again and the storm
  ids with the widened labels.
- **The models.** The session reads the default writer and stager from the app's configuration when T3 starts
  and names them on the page and in the notes; it does not pin today's. If the default writer changed after the
  five-writer comparison, the estimate is redone with its measured price before the first send; if it no longer
  fits 1.00 USD, D is cut, then E's second model, then B and C shrink to 16 cells, and the session says so.
- The estimate uses the pipeline's measured 0.0083 USD a story. The ledger stops a run that would pass the cap;
  D is cut first, then E's second model.
- Raw answers stay in `build/eval/` (git-ignored). Numbers go into
  [effect-words](../evaluations/effect-words.md) and [story-generation](../evaluations/story-generation.md); the
  pairs page of the made-up drawings may be committed under `docs/evaluations/effect-pieces-props/`, nothing from
  the real drawings but counts.

## Architecture check (isaqb, planning mode, 2026-12-29)
- **P16 (medium): `stories/writing` is past its mark** and this plan adds to it. No mark is raised; the cut the
  open follow-up names (the commission's source and the stager's requests) is the next one, and the PR says so.
- **P17 (low): the playwright stays free of stage grammar.** It gets names, never ids, steps or coordinates
  (ADR-0038, decision 2); the stager alone maps a named thing to a prop.
- **P18 (low): a set is expanded when the story is written,** into its props with their places, so the stage and
  the editor know only single props. A family that adds a figure to the set later sees it in new stories, not in
  stored ones; accepted, because a stored scene's layout would otherwise change under the family's hands.

- **Revision 2, R10 (low): one way to bring a prop on.** A `props` list in the stager's answer and a use in an
  action would be two statements of one fact that can disagree. The action is the statement; the mapper derives
  the list (plan 2, R6).
- **Revision 2, R11 (low): the model's name is configuration.** The check reads the defaults when it runs
  (CLAUDE.md: "Model names are config, not hard-coded") and records them with the numbers.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget | Up to **1.00 USD** on the eval key, with the sizes of "The check" | Approved by the owner on 2026-12-28; answer 1 (2026-12-30): stay within it | owner |
| 10. The models | The default story models at the time the check runs, read from the configuration and named on the page | Answer 2 | owner 2026-12-30 |
| 11. No prop rules | The stager is told what is at hand and that a thing is used like a figure; no sentence forbids a use | "Creativity must always be king"; the owner's standing rule that writer defaults are permissive | owner |
| 2. Pairs on 24 cells | Not on all 72 | 72 pairs would cost about 0.60 USD more; 24 cells show a clear difference or none | budget |
| 3. Who reads the pairs | The harness's screen judges and the executing Fable session, blind to the arm; not the panel of three strong models | The panel would take most of the budget; reading stories is Fable's work in this project | CLAUDE.md |
| 4. One adjustment | Assess, adjust once, measure the failed cells again; then report | Plan writer-lights' pattern | – |
| 5. A word the models ignore | A clearer hint first; taken out of the menu (still resolvable by alias) if the rerun still shows no use, and reported | The owner: "one it ignores gets a clearer hint, or is dropped and reported" | owner 2026-12-28 |
| 6. A word the models misuse | Tighter wording and the rerun | The owner, same place | owner 2026-12-28 |
| 7. The request's size | The menu and the things stay within their caps by shortening hints; a cap may rise by at most 150 characters while the stager's input stays under its limit | A longer request costs every story | plan writer-lights, Decision 3 |
| 8. `style` | Dropped from the stager's format; the mapper writes the default; a stored value stays | Plan 1 retired the looks | plan 1, P3 |
| 9. The storm labels | `weather:storm:rain` with `weather:thunder`, and `weather:wind strong` for a gale, count as hits; rounds 3 and 4 of effects round 2 are counted again with the same labels from their kept answers (0 USD) | The open follow-up | `TASKS.md` |

## Tasks
### T1 — Offer the words
- The definitions, the texts, `PlayCommission.things`, the prompts, the next LLM format version, the mapper (the
  three steps, a prop by use), the set's expansion.
- Check: `flutter test test/features/stories test/features/theater/looks`; the request's length tests; the
  dry-run evals.

### T2 — The check's harness
- `props_effects_check.dart`, its dry run, the cells (a list beside `matrix.json`, each with why it invites or
  doesn't), the counters (the new ones of "Outcome" included), the blind page, the ledger line.
- Check: `flutter test test/eval/story_quality`.

### T3 — Steps A to D
- Prerequisite: read the inputs of every job (cells, casts, things) and note it in the execution notes. Run A and
  B, build the pages, read the pairs, write the numbers; adjust once; run D; write the comparison.
- Stop if: the ledger stops a run; valid stories drop by more than two against the last recorded rate after A
  (report before adjusting); the inputs show a cell that can't carry its test (fix the cell first, at 0 USD).

### T4 — Step E, the real drawings
- With `KRITZEL_PHOTOS_DIR` pointing at `samples/`: mark pieces and props on the local library as the scan of
  plan 2 would, run both models in both arms, count and compare; the storm labels (Decision 9).
- Check: only counts are staged (`git status`, `no_real_drawings_guard_test.dart`).

### T5 — The comparison page and "Measure all"
- Every new effect and a prop scene on plan 1's rig (`docs/evaluations/effect-looks.md`); "Measure all" with a
  story of step A that uses the most at once; the emulator's block into [effects](../evaluations/effects.md); the
  owner's tablet run listed as pending if it is not at hand.

### T6 — Docs and the close-out
- `docs/effects-catalog.md` (what is offered, what was dropped), the evaluations, `docs/modules/stories.md`,
  `FIRST_DRAFT.md` (the round's result, dated), `TASKS.md` (the follow-ups, the ticked lines, the two folded
  follow-ups; the invented prop kinds as candidates for more default props; the counts of opening, holding and
  handing over under M6's figure parts lines), `docs/log.md`. The local gates, `/code-review` at medium effort, the PR, CI, the merge.
- The close-out on `docs/close-effect-pieces-props`: CLAUDE.md's batch paragraph, the `Done` lines, the owner's
  device checks (each naming what to look at), the note that the batch's architecture review is next.

## Verification
| Acceptance | Check |
| --- | --- |
| The request and the mapper | T1's unit tests, the dry runs |
| Use, moment, overuse, pairs | T3's numbers against the thresholds |
| The real drawings | T4's counts |
| Speed | T5; the owner's tablet run |
| The flows | the two integration tests on Android phone and tablet |

## Authority
- **Scope:** `lib/features/stories/{writing,playwright}/**`, `assets/theater/looks/**`,
  `assets/stories/playwright/**` (prompt cards only if a rule moves there), `test/**`, `tool/story_player/**`,
  `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`, `CLAUDE.md` (the batch paragraph).
- **Paid:** up to 1.00 USD on the eval key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`,
  never printed), through the ledger; `data_collection: deny` as every request. The real drawings' material is
  sent as text only, as in the story-quality rounds.
- **VCS:** branch `feat/writer-props`, then `docs/close-effect-pieces-props`; commits, push, PRs, merge commits,
  as the batch pipeline says.
- **Stop and ask:** more budget; a story format change; anything in a task's "Stop if".
- Blocking questions: none (answered 2026-12-30).

## Questions for the owner
None open. Revision 1's question is answered in "The owner's answers".

## Execution notes (nonbinding)
- Input from plan [effect-forms](m5-single-effect-forms.md) (built 2027-01-02, before this plan starts): what there is to
  offer is two lists, five forms and twelve materials, with their hints in `effects.json` (`writerHint`), not sixty ids.
  Its section "What the other parts of the batch need to know" has the menu's numbers (1,464 of 1,470 characters are
  used; one line with both lists takes about 330), the pair of words to watch (`once` and `burst`) and the phrases to
  test before they are offered ("a burst of rain"). The pairs' words are kept out of the writer's vocabulary by
  `pairAliases`; offering them means letting those in.
