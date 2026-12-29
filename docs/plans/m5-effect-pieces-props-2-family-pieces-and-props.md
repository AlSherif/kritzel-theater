---
type: Plan
title: "M5 · Effect pieces and props · 2/4 · The family's effect pieces and props, with the System tab"
description: "Second plan of the batch: a family's figure can stand in for an effect's built-in piece (a drawn star, drop, flake, leaf, cloud, sun, moon, lightning bolt, rainbow, heart) and be a prop on the stage. Tag categories effect:, prop: and prop-set:, set by hand or by the AI scan (whose answer key light becomes lightsource, measured again); the piece order: the effect's piece setting, else the story's, else the family's, else the built-in; a story's props with the steps show, appear, vanish and open; a cloud piece for weather:clouds; a library tab that shows the theater's own pieces and what the family put in their place. One story format bump, ADR 'Pieces and props are bound late, by tag'."
tags: [plan, theater, drawings, stories, resources, editor, ai-scan, tags, props, pieces, script-format, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T22:00:00Z }
contract_version: 3
plan_id: family-pieces-and-props
milestone: M5
batch: "Effect pieces and props"
revision: 1
approval: "pending (the owner approves the batch)"
mode: detailed
baseline: a5425480
---
# M5 · Effect pieces and props · 2/4 · The family's effect pieces and props, with the System tab

Ticket: none. `TASKS.md`, M5, "Plan B 'Effect pieces and props'", line 2; it folds in "The theater's own pieces as
library items". Inputs:
- the owner, 2026-12-23 (FIRST_DRAFT.md, "Effects round 2 …"): "all effects that use images or sprites should be
  modifiable by adding figures in the effects tab and marking them for an effect (ideally tags)"; answer 5: "we also
  want to have sets of props for specific usages … allow the ai scan to mark figures with those tags and then add
  them under props"; "we could also chain more words to specify further";
- the owner, 2026-12-20 (FIRST_DRAFT.md, "Sounds like figures, the theater's own pieces …"): the theater's pieces
  shown as figures in a "System" tab; families "replace or add to the defaults";
- the evidence: 747 stories use an effect that draws pieces, 48 ask for props, 14 for a box that opens
  ([effects catalog](../effects-catalog.md), "Pieces and props");
- plan 1 of this batch (the lit paper renderer takes its pieces from an atlas of frames);
- [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
  [ADR-0028](../architecture/adr/0028-looks-are-data.md),
  [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md),
  [ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md).

Mode **detailed**: a persisted format bump, new tag vocabularies, a changed AI request, a port between modules.

**Executes on Opus** (a mixed plan): the System tab's and the figure page's layout in the "Themes & design" look
(T9) goes to a Fable subagent; nothing here is story generation work (the writer's side is plan 4).

**When and where:** after plan 1 is merged; worktree `../kritzel-theater-next`, branch
`feat/family-pieces-and-props` from `origin/main`.

## Outcome and scope
- **Outcome:**
  - a figure can carry `effect:<piece>`, `prop:<kind>` and `prop-set:<set>` tags, set in its page or by the AI
    scan; the scan asks for `lightsource` instead of `light` and still reads `light`;
  - an effect that draws pieces draws the family's figure where one is marked for it, lit and turned like the
    built-in piece. The order: the effect's `piece` setting, else the story's piece, else the family's, else the
    built-in;
  - a cloud piece (`effect:cloud`) is what `weather:clouds` shows when the family has one; a sun or moon piece
    stands in the sky of a scene that has none drawn;
  - a story has **props**: things on the stage that are no role. Four steps: `show` (it stands there), `appear`
    (it pops, fades, sparkles or grows in; a role may appear too), `vanish` (the reverse) and `open` (a box
    opens);
  - a sixth library tab shows the theater's own pieces by group (effects, props, prop sets), each with the
    family's figures marked for it and the choice "ours", "ours and the app's" or "the app's";
  - the story editor lists a story's props and pieces, lets a parent pick the figure for each, and shows the four
    steps.
- **Acceptance:**
  - stories of every earlier format version load and play unchanged; the new version's schema, fixtures and
    migration tests pass; an older app keeps the new parts (ADR-0026: `props` and `pieces` as extras, the four
    steps as opaque steps);
  - a story that names an unknown piece word, prop kind or figure id plays: the built-in piece, or a placeholder
    for the prop, and the word is kept;
  - a scan answer with `light` and one with `lightsource` both read; an answer with `effect`, `prop` and
    `prop-set` words stores them; words of a category this version doesn't know stay in `extra`;
  - the scan's re-measure (T8) meets its thresholds or reports them;
  - widget tests at phone and tablet sizes (portrait and landscape) for the tab, the figure page's rows and the
    editor's rows; an integration test on Android phone and tablet in CI: mark a figure as the star piece in the
    tab, play a fixture story with rising stars and a prop that appears and opens;
  - `python3 scripts/check_boundaries.py` passes with no new module dependency; `theater_game.dart` stays under
    its mark.
- **Non-goals:** built-in props and the automatic search in the stage set and the picture (plan 3); the writer's
  words and its check (plan 4: until then only the editor and fixtures make stories with props); the default
  sounds as sounds in the tab (the audio spike); definition files a family uploads (the extensibility spike, which
  now runs after this batch); `.story` export; props moved by `move` or other figure steps (question 5).

## Repository and architecture
### Who owns what
| Thing | Owner | Where |
| --- | --- | --- |
| The tag categories and one reading of their words | `resources` | `domain/tag_set.dart` (`TagCategory.effect`, `prop`, `propSet` with the id `prop-set`; open word lists), `domain/stage_tags.dart` (new: `StageTags.of(TagSet?)` → piece words, prop kinds with their state, set words) |
| The family's figures and their tags | `drawings` | as today (`FigureMetadata.description`'s `TagSet`, the family's edits) |
| The built-in pieces: which exist, their labels, aliases, whether one or many show, their preview | `theater` | `assets/theater/looks/pieces.json` (new, the looks envelope, axis `piece`), part `looks` |
| The family's choice per piece ("ours", "both", "the app's"; which figure for a single piece) | `theater` | `stage/data/stage_preferences.dart` (`theater.stage.pieces`, an open map keyed by tag id; a stage setting of this device, like the speaker cue) |
| A story's props and pieces, the steps, the order rule | `stories` | part `script` (the model, validation, `stage_things.dart`), part `library` (the format), part `stage_sets` (gathering the candidates) |
| The tab | `drawings` | `library_tabs/presentation/system_tab.dart`, over a port the theater implements |

### The tags
- `effect:` words name a piece: `star`, `drop`, `flake`, `leaf`, `scrap`, `heart`, `cloud`, `sun`, `moon`,
  `lightning`, `rainbow` (the definitions' ids; a word the theater doesn't know is kept and plays nothing).
- `prop:` words name a kind, general to specific, a state last: `prop:chest`, `prop:chest:open`. Open words.
- `prop-set:` words name an occasion: `picnic`, `birthday`, `camping`, `pirate-ship`, or any other word.
- All three are open categories (ADR-0026, rule 5): `resources` holds no word list for them. The known words reach
  `drawings` (the scan's request, the chips' labels, the tab) through the port below and `stories` through
  `LookVocabulary`.

### The script (story format, next free version)
```dart
/// A thing on the stage that is no role. [kind] is a `prop:` tag id (`prop:chest`); [figure] is
/// the figure a parent picked for it, null: found when the story plays.
final class StageProp { PropId id; String name; StageTagId kind; FigureRef? figure; JsonExtras extras; }

// StoryScript gains:
final List<StageProp> props;            // ids unique across cast and props
final Map<String, FigureRef> pieces;    // piece word -> the story's figure for it

// New steps (who: a prop id; for appear and vanish also a role id):
ShowPropStep(prop, at, {size, facing});               // no time; allowed before a scene's first line
AppearStep(who, {at, size, look});                    // look: pop | fade | sparkle | grow; fallback pop
VanishStep(who, {look});
OpenStep(prop);                                       // shows the kind's `:open` figure if one is found,
                                                      // else a small hop and a sparkle; never fails
```
- `StageTagId`: `category:word[:word…]` in ADR-0030's segment grammar, its own extension type beside `EffectId`.
- The `piece` of one effect is an `EffectSettings` word (`piece: <figure id>` or `piece: <tag word>`); no schema
  change for it.
- Validation (`script_validation.dart`): ids unique across cast and props; a step's prop exists; a prop is shown
  before it vanishes or opens (a warning the repair can fix, not a rejection); limits in `ScriptLimits` (at most 12
  props a story, 8 on stage).
- **The format bump.** One version: `props`, `pieces`, the four step types; all optional; the migration only
  raises the version. Its number is the next free one on `main` when T4 starts: **v9 is expected** (v7 comes with
  "Themes & design" plan 8, v8 with "Story quality" plan 10). If plan 10 has not merged, this plan takes v8 and
  plan 10's session takes the next; whichever of the two merges second renames its schema file, fixtures and
  migration. The coordinator does not run both format tasks at the same time.

### The order rule and its candidates
```dart
// stories/script/domain/stage_things.dart (pure)
PieceChoice resolvePiece(String piece, {String? setting, Map<String, FigureRef> story,
    List<FigureRef> family, PieceMode mode});      // setting > story > family (by mode) > built-in
PropChoice resolveProp(StageProp prop, PropCandidates found);
    // prop.figure > found.stageSet > found.picture > found.family > built-in > placeholder
```
- `PropCandidates` are gathered once, by `stories/stage_sets` (`domain/stage_things_use_case.dart`: it knows a
  scene's stage set screen, its picture and, through `drawings`' `FigureCatalog`, the figures and their tags).
  The theater (`performance/presentation/stage_theater_images.dart`, which already holds both catalogs) and, in
  plan 4, the writer call the same use case, so what the writer was told is what plays.
- In this plan the sources are the pinned figure and the family's figure by tag (the newest when several match);
  plan 3 adds the stage set, the picture and the built-in.
- `TheaterImages` gains `Future<PropImage?> prop(StageProp prop, Scene scene, {bool open})` and
  `Future<List<FigureImage>> pieces(String piece, {String? setting, Map<String, FigureRef> story})`.

### The stage
- **Pieces from figures** (`weather`): plan 1's lit paper renderer and `WeatherAtlas` take a figure's image as a
  cell (turning frames by squashing it, shaded by the rig); many-piece kinds (`star`, `drop`, `flake`, `leaf`,
  `scrap`, `heart`) mix up to 8 of the family's figures; single kinds (`cloud`, `sun`, `moon`, `lightning`,
  `rainbow`) take one. A cloud piece drifts as plan drawn-clouds' clouds do (`lighting/presentation/drawn_clouds.dart`);
  a sun or moon piece is mounted at the key light's place only when the scene has no drawn one (one sun), and
  glows as its `lightsource` kind; a lightning piece flashes in place of the bolt; a rainbow piece is placed
  where the bow would stand, its glow raised.
- **Props** (`stage/presentation/stage_props.dart`, new): a component that owns the props' `FigureComponent`s and
  plays the four steps; `TheaterGame` gets one mount and one dispatch line. `StagePort.animate` takes the four
  steps; `TimelineRunner` sends them there. Props are lit, cast shadows and are sorted by their foot line like
  figures.

### The scan
- `drawings/ai_scan/data/ai/scan_request.dart`: scan format 4. The tag lists gain `effect` (the piece words from
  the port), `prop` (one or two words: what thing it is; a state word `open` or `closed` when it shows) and
  `prop-set` (an occasion, only when clear); the wire key `light` becomes `lightsource` (`scanTagKey` goes). The
  answer reader keeps accepting `light`. The stored analysis record keeps its version unless a stored shape
  changes (the words are entries of the existing map).
- The scan's rules for these tags, one sentence each: an effect piece only for a small simple thing drawn by
  itself (a star, a heart, a raindrop, a cloud), never for a character; a prop for a thing a character could hold,
  use, eat or open.

### The tab and the port
```dart
// drawings/library/domain/stage_pieces.dart (new; exported by drawings.dart)
abstract interface class StagePieces {            // implemented by theater, wired by the shell
  Future<List<StagePieceGroup>> groups();          // effects, props, prop sets: id, labels, entries
  Future<Uint8List?> preview(String tagId);        // the built-in's picture (PNG), null: none
  PieceChoiceView choiceOf(String tagId);
  Future<void> choose(String tagId, PieceChoiceView choice);
  Stream<void> get changes;
}
final class NoStagePieces implements StagePieces { … }   // the default: no groups (tests, unwired)
```
- `theater` implements it (`looks/presentation/theater_stage_pieces.dart`) from `pieces.json` and its stage
  preferences; `lib/app` overrides `drawings`' provider, as it wires `TryOnStage`. `theater → drawings` exists;
  `drawings` imports nothing new.
- `SystemTab`: per group a headed grid; each entry a tile with the built-in's preview, the family's figures
  marked for it, "Add one of our figures" (the pick mode of "Themes & design" plan 6; it sets the tag) and the
  choice. A figure's page (plan 7 of that batch) gets three rows "Effect piece", "Prop" and "Prop set" beside the
  light rows (`ai_scan/presentation/light_fields.dart` is the pattern). No parent gate: tagging is organising.
- `lib/app/library_home_screen.dart`: the tab after Sounds (question 2 names it).

```mermaid
flowchart LR
  scan["drawings: AI scan (changed): effect, prop, prop-set, lightsource"] --> figs["drawings: figures and their tags"]
  tab["drawings: SystemTab (new)"] --> figs
  tab -- "StagePieces (new port, wired in lib/app)" --> thea["theater: pieces.json, the family's choice (new)"]
  figs -- "FigureCatalog" --> gather["stories/stage_sets: gather candidates (new)"]
  gather --> rule["stories/script: resolvePiece, resolveProp (new)"]
  images["theater/performance: StageTheaterImages (changed)"] --> gather
  images --> stageProps["theater/stage: StageProps, four steps (new)"]
  images --> pieces["theater/weather: pieces from figures (changed)"]
  editor["editor: props, pieces, the four steps (changed)"] --> rule
```
Level 1 is unchanged (no new module, no new dependency): see
[architecture §5](../architecture/architecture.md#5-building-block-view).

## Architecture check (isaqb, planning mode, 2026-12-29)
- **P4 (high): props must not become cast members.** A prop as a `CastMember` would get a voice, count for
  "Everyone plays", appear in the play's speaking roles and in every loop over the cast. Decision: a list of its
  own with ids in the roles' id space; only `appear` and `vanish` take either.
- **P5 (high): bind late.** The story stores the kind, not the figure, unless a parent picked one; the figure is
  found when the story plays. A family that draws a pizza later gets it in every story; ADR-0030 already keeps
  the writer's effect id for the same reason. The cost: a story can look different on another device; a pinned
  figure and the story's `pieces` are the way to fix a look. Recorded as a new ADR.
- **P6 (medium): the built-ins are the theater's data, not figures in `drawings`.** Installed as figures (like the
  sample pack) they could be renamed or deleted, would show in every figure picker and count, and an app update
  would need a pack migration; they must exist as the last fallback. `drawings` keeps what the family made.
- **P7 (medium): one word list, one home.** A fixed `effect:` list in `resources` would repeat the theater's
  definitions (as `lightsource` does today). The three categories are open; the words come from the definitions
  through ports. The existing `lightsource` list stays as it is (no change of behaviour in this batch); making it
  follow the definitions is a `TASKS.md` follow-up for the extensibility spike.
- **P8 (medium): one gatherer.** The writer and the stage must agree on what a prop will be; both call
  `stories/stage_sets`' use case. `theater → stories` and `writing → stage_sets` exist.
- **P9 (low): `resources`' admission rule.** `StageTags` reads figure tags only (one kind of resource) but is read
  by three modules, as `SkyTags` is. ADR-0020 gets an amendment: a reading of `TagSet` words that more than one
  module needs lives beside `TagSet`.
- **P10 (medium): the marks.** `theater_game.dart` has 1,235 of 1,250 lines: the props come as their own
  component; a plan that would pass the mark stops and names the cut (the timeline's dispatch into a
  `StageSteps` helper). `stage` has 7,824 of 9,000; `stories/stage_sets` has a mark of 10,500 (check it in T5).
- **P11 (low): the choice is a device preference.** It is not exported with a story and is lost with the app's
  data; a figure that is gone makes the choice fall back by the rule. Accepted: a story fixes its look with its
  own `pieces`.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A new ADR | "Pieces and props are bound late, by tag" (the next free number, 0040 expected): P4 to P8, the order, the owners, the port; accepted with the batch's approval | The decisions outlive the plan | CLAUDE.md, "Decisions" |
| 2. A state is a tag word | `prop:chest:open`, no category `state:` | The owner: "we could also chain more words"; one category less | owner 2026-12-23 |
| 3. Several family figures for one piece | Many-piece kinds mix up to 8 (the newest); single kinds take the family's chosen one, else the newest | A sky of the family's own different stars; a rule that needs no setting to work | owner: "replace or add to the defaults" |
| 4. The choice's values | `mine` (the default once a figure is marked), `both`, `builtIn`; stored per tag id | The owner's "replace or add" | owner 2026-12-20; question 3 |
| 5. What `open` does without an open figure | A small hop and a sparkle; the story goes on | A show never fails for a missing image (the stage's rule) | `TheaterImages` |
| 6. The scan's re-measure | Up to **0.30 USD** on the eval key (question 1): the default scan model and the second one, before and after the new wording, on the 17 made-up photos (committed numbers) and on the real photos in `samples/` (`KRITZEL_PHOTOS_DIR`, numbers only). Thresholds on the default model: light sources found no fewer than before minus one; no `effect:` tag on a figure the ground truth calls a character; at least 70 % of the listed things tagged `prop:`; valid answers no fewer | The key changes for every scan; the last full recording of the default answers cost 0.0124 USD, a two-model round of this size about 0.05 USD | owner's rule: measured again |
| 7. The tab's place | In `drawings/library_tabs`, over the port | It lists and tags the family's figures, which only `drawings` writes; the alternative (the tab in `theater` with a write door into `drawings`) opens `drawings`' writes | P6, `drawings.dart`'s rule |
| 8. The design overlaps | The tab, the figure page's rows and the editor's rows are built with the `themes` components on what "Themes & design" left: plan 6's bar and pick mode, plan 7's figure page, plan 10's grids and tabs, plan 12's editor, plan 14's open icon vocabulary (new icon ids `system`, `effect-piece`, `prop`, `prop-set`, drawn in the common form), plan 15's bench (the new tab joins its list of screens) | One look; this batch runs after that one | design system |
| 9. No props under figure steps | `move`, `bounce` and the like keep taking roles only (question 5) | A thing that walks is a figure cast as a role; the assess round in plan 4 counts how often writers want more | scope |

## Tasks
### T1 — The ADR and the amendments
- `docs/architecture/adr/00NN-pieces-and-props-are-bound-late.md`, the ADR index; amendments to ADR-0020 (P9),
  ADR-0028 (the axis `piece`) and ADR-0030 (the setting `piece`).
- Check: the docs validator.

### T2 — The tags
- `resources/domain/tag_set.dart` (the three categories, an explicit id per category so `prop-set` reads),
  `stage_tags.dart`, `resources.dart`; tests for stored records that kept these words in `extra`.
- Check: `flutter test test/features/resources`.

### T3 — The theater's pieces
- `assets/theater/looks/pieces.json`, the looks schema and codec (axis `piece`), `LookVocabulary` gains
  `Future<StageThings> stageThings()` (`stories/script/domain/look_vocabulary.dart`), `TheaterLookVocabulary`.
- Check: `flutter test test/features/theater/looks`.

### T4 — The script and the format
- The model, validation, `script_edits.dart`, the format reader and writer, `story.vN.schema.json`, the migration,
  fixtures (a story with props, pieces and the four steps), the older app's view (a fixture read by the previous
  version's reader rules: extras and opaque steps).
- Check: `flutter test test/features/stories/script test/features/stories/library`.
- Stop if: another open PR bumps the story format (wait for it, then take the next number).

### T5 — The rule and the gatherer
- `stories/script/domain/stage_things.dart`, `stories/stage_sets/domain/stage_things_use_case.dart`, their
  entries; `TheaterImages`' two methods and `StageTheaterImages`.
- Check: unit tests of the order with every source present and absent.

### T6 — Pieces from figures on the stage
- `weather` (cells from images, the mix, single pieces), `lighting` (the cloud piece, the sky piece), the stage
  preference `theater.stage.pieces`, `StagePieces`' implementation.
- Check: goldens with a family's star, drop, leaf and cloud by day and at night; the caps; "Measure all" gains
  one case with figure pieces.

### T7 — Props on the stage
- `stage/presentation/stage_props.dart`, `StagePort`, `TimelineRunner`, the twins test.
- Check: `flutter test test/features/theater/stage`; `theater_game.dart` under 1,250 lines.

### T8 — The scan
- The request, the reader, `ai_labels.dart`, the dry-run eval (`test/eval/ai_scan_eval_dry_run_test.dart` with
  recorded answers of both key spellings), the default answers recorded again for the made-up set.
- The live re-measure of Decision 6 (prerequisite: the owner's answer to question 1; the key as in
  `test/eval/ai_scan_eval.dart`, never printed; usage noted before and after); the numbers into
  [ai-scan](../evaluations/ai-scan.md).
- Stop if: light sources found drop by more than one figure on the default model (keep `light` on the wire for
  it, report).

### T9 — The tab, the figure page, the shell
- `SystemTab`, the three rows, `library_home_screen.dart`, the ARB strings in German and English; the layout by a
  Fable subagent first (phone and tablet, portrait and landscape).
- Check: widget tests at the four sizes; `integration_test/system_tab_test.dart`.

### T10 — The editor
- `editor/presentation/`: a "Props and pieces" section (add, rename, remove a prop; pick its figure with
  `figure_chooser_sheet.dart`; pick a story's piece), rows for the four steps.
- Check: `flutter test test/features/editor`; the story editor's integration test.

### T11 — Docs and delivery
- `docs/modules/{theater,drawings,stories,resources,editor}.md`, `docs/effects-catalog.md` ("Tags that matter for
  staging", "Prop-like capabilities", the built rows), `docs/log.md`, `TASKS.md` (the follow-up of P7), CLAUDE.md's
  format sentence if it names a version. The local gates, `/code-review` at medium effort, the PR, CI, the merge,
  the next plan's branch.

## Verification
| Acceptance | Check |
| --- | --- |
| Old stories, the new version | T4's tests, `sample_stories_test.dart` |
| Unknown words play | T5 and T7's tests with an unknown piece, kind and figure |
| The scan | T8's dry run in CI; the live numbers against Decision 6 |
| The flows | T9 and T10's widget and integration tests on Android phone and tablet |
| Structure | `python3 scripts/check_boundaries.py` (parts, the level-2 diagrams, the marks) |

## Authority
- **Scope:** `lib/features/{resources,drawings,stories,theater,editor}/**`, `lib/app/**` (the wiring and the tab),
  `assets/theater/looks/**`, `lib/core/l10n/app_*.arb`, `test/**`, `integration_test/**`, `tool/story_player/**`,
  `docs/**`, `TASKS.md`, `CLAUDE.md` (facts only).
- **Paid:** the scan's re-measure, up to 0.30 USD on the eval key, only after the owner's answer.
- **VCS:** branch `feat/family-pieces-and-props`, commits, push, PR, merge commit, as the batch pipeline says.
- **Stop and ask:** a new module dependency; a second format bump; anything in a task's "Stop if".
- Blocking questions: question 1 before T8's live run; the others have defaults in the Decisions.

## Questions for the owner (with the recommended answer)
1. **The scan's re-measure: up to 0.30 USD?** Recommended: yes.
2. **What is the tab called?** Recommended: "Theater box" / "Theaterkiste", the sixth tab after Sounds; the docs
   keep calling it the System tab.
3. **The choice per piece: "ours", "ours and the app's", "the app's", ours by default once one is marked?**
   Recommended: yes.
4. **May a figure the scan marks as an effect piece replace the built-in at once, without a parent's tap?**
   Recommended: yes (the scan's findings already light and name figures); the tab shows it and one tap sets "the
   app's".
5. **Props only through the four steps for now?** Recommended: yes.

## Execution notes (nonbinding)
