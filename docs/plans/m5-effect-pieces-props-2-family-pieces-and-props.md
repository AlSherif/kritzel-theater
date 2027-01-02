---
type: Plan
title: "M5 · Effect pieces and props · 2/4 · The family's effect pieces and props, with the System tab"
description: "Second plan of the batch: a family's figure can stand in for an effect's built-in piece (a drawn star, drop, flake, leaf, cloud, sun, moon, lightning bolt, rainbow, heart) and be a prop on the stage. Tag categories effect:, prop: and prop-set:, set by hand or by the AI scan (whose answer key light becomes lightsource, measured again); the piece order: the effect's piece setting, else the story's, else the family's, else the built-in. A prop is a kind of role: it lives in the roles' id space, comes on stage when the story needs it, takes every figure step and is lit like every figure; the new steps show, appear and vanish work for every figure; there is no open step (opening is a part animation, left to the figure parts work); the step dispatch moves out of theater_game.dart. A cloud piece for weather:clouds; the library tab 'Theater box' shows the theater's own pieces and what the family put in their place. One story format bump without a migration, ADR 'Pieces and props are bound late, by tag; a prop is a role'."
tags: [plan, theater, drawings, stories, resources, editor, ai-scan, tags, props, pieces, script-format, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T18:00:00Z }
contract_version: 3
plan_id: family-pieces-and-props
milestone: M5
batch: "Effect pieces and props"
revision: 2
approval: "approved by the owner 2026-12-30 with the answers to revision 1's questions (quoted in \"The owner's answers\"); the scope is widened by the answer to question 5 (a prop is a role, props take every figure step, show, appear and vanish work for every figure) and narrowed by the owner's addition of the same day (no open step)"
mode: detailed
baseline: 242db758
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
- plan [figure-roles](m5-single-figure-roles.md) (runs before this batch): the roles main actor, scene figure and
  scenery, the raise (scenery a story casts is drawn out of that scene's background), the ability tags, scan
  format 4;
- plan [figure-light-owned-by-lighting](m6-single-figure-light-owned-by-lighting.md) (runs before this batch): a
  figure builds its `SpriteLight`, the lights find lit things through the role map; its "What later plans meet"
  leaves the prop's key to this plan;
- the owner, 2026-12-30: no migrations until the public release (FIRST_DRAFT.md, "No migrations until the
  public release"; CLAUDE.md with the docs change of branch `docs/no-migrations-before-release`, which may merge
  after this plan was written: the owner's word holds either way); "Details the scan sees become parts, and parts may come off";
  "Creativity must always be king";
- [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
  [ADR-0028](../architecture/adr/0028-looks-are-data.md),
  [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md),
  [ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md).

Mode **detailed**: a persisted format bump, new tag vocabularies, a changed AI request, a port between modules,
new steps for every role.

**Executes on Opus** (a mixed plan): the tab's and the figure page's layout in the "Themes & design" look
(T10) goes to a Fable subagent; nothing here is story generation work (the writer's side is plan 4).

**When and where:** after plan 1 is merged (and so after the plans figure-roles and
figure-light-owned-by-lighting); worktree `../kritzel-theater-next`, branch `feat/family-pieces-and-props` from
`origin/main`.

**Revision 2 (2026-12-30)** against revision 1: the owner's answers are recorded; a prop is a role instead of a
thing beside the roles (the model, the steps, the stage, the editor and the lights follow); `show`, `appear` and
`vanish` work for every figure; the `open` step and the open state are gone; the step dispatch is cut out of
`theater_game.dart` first (T7); every migration is gone; the plan builds on the three figure roles and on
`SpriteLight`; the scan format is 5 (the roles plan takes 4); paths, sizes and the baseline follow `main` at
`242db758`.

## The owner's answers to revision 1's questions (2026-12-30)
The owner said yes to the recommendation unless stated otherwise.
1. The scan's re-measure, up to 0.30 USD: yes.
2. The tab's name: "Theater box" / "Theaterkiste".
3. The choice per piece ("ours", "ours and the app's", "the app's", ours by default once one is marked): yes. The
   owner first asked: "maybe change or add „our selection“ so that users can add specific figures etc. Without
   allowing others. Or is that already covered by „ours“ or is it not possible to add figures? That should be our
   goal", and accepted "ours" once it was explained as exactly that: only the figures the family marked for the
   piece play, each added and removed by itself.
4. A figure the scan marks replaces the built-in without a parent's tap: "yes scan marks without tap". A scan
   mark counts like a hand mark; the tab shows it and lets any single mark be removed.
5. Props only through the four steps: **no, option B, widened** (verbatim): "i think prop can just be another
   role, it‘s a role that comes in as needed and is removed as needed without being explicitly added as a role or
   figure. And props should definetely be able to move etc. Also all the four steps except for „ooen“ should also
   be available for all figures no? Maybe not scenery but u get the idea. So i guess we are at B"
   So:
   - a prop is a kind of role: it lives in the roles' id space, comes in and goes as the story needs, and is
     never added to the cast or the library by hand;
   - props take every figure step (move, bounce, spin and the like);
   - `show`, `appear` and `vanish` work for every figure: main actors and scene figures, and scenery once the
     story raised it (using it in a step is the raise);
   - the lights find a prop through the role map, since it is a role.
6. **The owner's addition, the same day: no `open` step** (verbatim): "the open step is basically just an
   animation with a part of the figure moving no? Maybe we can fold that into parts and animation instead of
   defining an extra step. Basically the scan shows the parts and possibly suggests the joints and one or more
   possible animations like gate part and castle -> gate opens; lid part and chest -> chest opens etc."
   So this batch has no `open` step and no open state of a prop. A chest that opens is a figure with a lid
   part, moved by a part animation. That is input for the figure parts spike and M6's parts and animation work,
   recorded in `TASKS.md` under those lines and not planned here: the scan names a figure's parts; it suggests
   joints and one or more named animations (a castle with a gate part: "gate opens"; a chest with a lid: "chest
   opens"); the writer calls such an animation as a step; it fits "details become parts, and parts may come off".

## Outcome and scope
- **Outcome:**
  - a figure can carry `effect:<piece>`, `prop:<kind>` and `prop-set:<set>` tags, set in its page or by the AI
    scan; the scan asks for `lightsource` instead of `light` and still reads `light`;
  - an effect that draws pieces draws the family's figure where one is marked for it, lit and turned like the
    built-in piece. The order: the effect's `piece` setting, else the story's piece, else the family's, else the
    built-in;
  - a cloud piece (`effect:cloud`) is what `weather:clouds` shows when the family has one; a sun or moon piece
    stands in the sky of a scene that has none drawn;
  - a story has **props**: roles that are things. A prop comes on stage when a step first needs it and leaves
    with a step or with its scene; nobody adds it to the cast or the library. It walks, moves, bounces, spins,
    takes figure effects, a glow, a trail and a fire like every role, and is lit and casts a shadow like every
    figure;
  - three new steps for **every** figure, props included: `show` (it stands there at once), `appear` (it pops,
    fades, sparkles or grows in) and `vanish` (the reverse);
  - a sixth library tab, "Theater box" / "Theaterkiste", shows the theater's own pieces by group (effects, props,
    prop sets), each with the family's figures marked for it, by hand or by the scan, each mark removable by
    itself, and the choice "ours" (only the marked figures), "ours and the app's" or "the app's";
  - the story editor lists a story's props and pieces, lets a parent pick the figure for each, offers `show`,
    `appear` and `vanish` for every role, and lists props in every figure step's role picker.
- **Acceptance:**
  - the new format version's schema and fixtures pass; a story of an older version is skipped and reported,
    never misread, and the app starts and plays (no migration; Decision 10); the sample stories and the test
    stories are in the new version;
  - a story that names an unknown piece word, prop kind or figure id plays: the built-in piece, or a placeholder
    for the prop, and the word is kept (ADR-0026);
  - unit tests: every step that takes a role plays on a prop (enter, exit, move, the gestures, a figure effect, a
    transformation, a glow and a focus on it, a trail and flames on it); `show`, `appear` and `vanish` play on a
    main actor, a scene figure and a prop; a prop named by a step while it is off stage comes on; a line given to
    a prop is spoken with the default voice under the prop's name;
  - a stage golden: a prop by day and at night with the lit edge, the night lift and its cast shadow, beside a
    cast figure; a glow step on `role:<prop id>` glows it;
  - a prop or a shown figure that is scenery on its scene's screen is drawn once: that scene's background is
    painted without it (the roles plan's raise);
  - the stage goldens and the device tests that exist before T7 pass unchanged after the dispatch moved;
  - a scan answer with `light` and one with `lightsource` both read; an answer with `effect`, `prop` and
    `prop-set` words stores them; words of a category this version doesn't know stay in `extra`;
  - the scan's re-measure (T8) meets its thresholds or reports them;
  - widget tests at phone and tablet sizes (portrait and landscape) for the tab, the figure page's rows and the
    editor's rows; an integration test on Android phone and tablet in CI: mark a figure as the star piece in the
    tab, remove the mark again, play a fixture story with rising stars, a prop that appears and moves and a cast
    figure that vanishes;
  - `python3 scripts/check_boundaries.py` passes with no new module dependency; `theater_game.dart` is smaller
    than before this plan and under its mark.
- **Non-goals:** built-in props and the automatic search in the stage set and the picture (plan 3); the writer's
  words and its check (plan 4: until then only the editor and fixtures make stories with props); the default
  sounds as sounds in the tab (the audio spike); definition files a family uploads (the extensibility spike, which
  now runs after this batch); `.story` export; any migration or reader for older formats (Decision 10);
  **something that opens** (a chest's lid, a castle's gate): a part animation of the figure parts work (answer
  6); **holding a prop or handing it from one figure to another**: attaching one figure to another, which also
  comes with the figure parts work ("parts may come off"). Both are named in `TASKS.md` under M6's lines as the
  later steps. Until then a prop is moved beside the figure that carries it, and a thing that should open gets
  what the stage has (a figure effect, a sparkle, a transformation to a second drawing if the family has one).

## Repository and architecture
### Who owns what
| Thing | Owner | Where |
| --- | --- | --- |
| The tag categories and one reading of their words | `resources` | `domain/tag_set.dart` (`TagCategory.effect`, `prop`, `propSet` with the id `prop-set`; open word lists), `domain/stage_tags.dart` (new: `StageTags.of(TagSet?)` → piece words, prop kinds, set words) |
| The family's figures and their tags | `drawings` | as today (`FigureMetadata.description`'s `TagSet`, the family's edits) |
| The built-in pieces: which exist, their labels, aliases, whether one or many show, their preview | `theater` | `assets/theater/looks/pieces.json` (new, the looks envelope, axis `piece`), part `looks` |
| The family's choice per piece ("ours", "both", "the app's"; which figure for a single piece) | `theater` | `stage/data/stage_preferences.dart` (`theater.stage.pieces`, an open map keyed by tag id; a stage setting of this device, like the speaker cue) |
| A story's props and pieces, the steps, the order rule | `stories` | part `script` (the model, validation, `stage_things.dart`), part `library` (the format, the screens resolved with the props), part `stage_sets` (gathering the candidates) |
| Playing a step on a role, a prop included | `theater` | `stage/presentation/figure_steps.dart` (new: the dispatch cut out of `theater_game.dart`) |
| A prop's light | `theater` | part `lighting`, unchanged: the prop is a `FigureComponent` in the role map and builds its `SpriteLight` like every figure |
| The tab ("Theater box"; `SystemTab` in code and docs) | `drawings` | `library_tabs/presentation/system_tab.dart`, over a port the theater implements |

### The tags
- `effect:` words name a piece: `star`, `drop`, `flake`, `leaf`, `scrap`, `heart`, `cloud`, `sun`, `moon`,
  `lightning`, `rainbow` (the definitions' ids; a word the theater doesn't know is kept and plays nothing).
- `prop:` words name a kind, general to specific: `prop:chest`, `prop:chest:pirate`. Open words; no state words
  (answer 6).
- `prop-set:` words name an occasion: `picnic`, `birthday`, `camping`, `pirate-ship`, or any other word.
- All three are open categories (ADR-0026, rule 5): `resources` holds no word list for them. The known words reach
  `drawings` (the scan's request, the chips' labels, the tab) through the port below and `stories` through
  `LookVocabulary`.

### The script (story format, next free version)
```dart
/// A role that is a thing, not a character. It is never cast by hand: the writer or the editor names
/// it in a step and the script lists it from then on. [kind] is a `prop:` tag id (`prop:chest`);
/// [figure] is the figure a parent picked for it, null: found when the story plays.
final class StageProp { RoleId id; String name; StageTagId kind; FigureRef? figure; JsonExtras extras; }

// StoryScript gains:
final List<StageProp> props;            // ids unique across cast and props: one id space
final Map<String, FigureRef> pieces;    // piece word -> the story's figure for it
bool hasRole(RoleId id);                // a cast member or a prop
StageProp? propOf(RoleId id);
String roleName(RoleId id);             // the cast member's or the prop's name, else the id

// New steps. `role` is any role: a cast member or a prop.
ShowStep(role, at, {scale, facing});              // no time: it stands there
AppearStep(role, at, {scale, look, duration});    // look: pop | fade | sparkle | grow (open word, fallback pop)
VanishStep(role, {look, duration});               // the reverse; the role is off stage afterwards
```
- **A prop is a role.** Every existing step that names a role (`EnterStep`, `ExitStep`, `MoveStep`, every
  `GestureStep`, `FigureEffectStep`, `TransformStep`, a `Placement` in a scene's `onStage`, a travel's
  travellers, the `role:<id>` of a glow or focus, a trail's or a fire's `who`) takes a prop's id. No step type
  gets a second variant for props, and no step exists for props alone.
- **A prop is not a cast member.** `cast` stays the characters: the voices (`roleVoices`), "Everyone plays"
  (`everyonePlays`, format v7), the playbill and the writer's cast sheet read `cast` only and are untouched. A
  line given to a prop is not rejected: it is spoken with the default voice, the caption shows the prop's name
  (`roleName`).
- **It comes in as needed.** A step that names a prop which is not on stage brings it on first: at the step's
  target (`show`, `appear`, `enter`, `move`), else on the ground line at the stage's middle. The validator's
  stage state knows this rule, so such a step is no issue; a prop leaves with `vanish`, `exit` or its scene.
  Cast members keep today's rule (`roleNotOnStage`).
- **`show`, `appear`, `vanish` on a figure.** For a cast member they are what `enter` and `exit` are, without
  the walk from the edge: the same stage state (on stage after `show` and `appear`, off after `vanish`), the
  same issue kinds (`roleAlreadyOnStage`, `roleNotOnStage`). The roles plan's `sceneFigures(script, scene)`
  (`script/domain/scene_figures.dart`) counts the roles of `ShowStep` and `AppearStep` beside `EnterStep`, so
  scenery a story shows or lets appear is raised like scenery it lets enter. Scenery no step names stays in the
  background: there is nothing to show or vanish.
- `StageTagId`: `category:word[:word…]` in ADR-0030's segment grammar, its own extension type beside `EffectId`.
- The `piece` of one effect is an `EffectSettings` word (`piece: <figure id>` or `piece: <tag word>`); no schema
  change for it.
- Validation (`script_validation.dart`): its role set is cast and props; ids unique across both; the budgets in
  `ScriptLimits` (at most 12 props a story, 8 on stage at once), reported as warnings like the cast's.
- **The format bump (Decision 10).** One version: `props`, `pieces`, the three step types; the story's `style`
  leaves the format and the model (plan 1 retired the looks it chose). Its number is the next free one on `main`
  when T4 starts: **v9 is expected** (v7 comes with "Themes & design" plan 8, v8 with "Story quality" plan 10);
  if one of them has not merged, this plan takes the lower number and the other session the next. The
  coordinator does not run two format tasks at the same time. **No migration and no reader for older
  versions:** the reader reads this version; a stored story of an older one is skipped and reported. The plan
  follows the way the bump before it set up on `main`; if none did, a schema step of `stories.sqlite` deletes
  the stored stories' rows (the stage sets in the same database stay; they hold no story format) and the app
  says once that older stories were removed. The sample stories and the test stories are rebuilt in the new
  version; fixtures, schema files, migration steps and their tests for older versions are deleted.

### The order rule and its candidates
```dart
// stories/script/domain/stage_things.dart (pure)
PieceChoice resolvePiece(String piece, {String? setting, Map<String, FigureRef> story,
    List<FigureRef> family, PieceMode mode});      // setting > story > family (by mode) > built-in
PropChoice resolveProp(StageProp prop, PropCandidates found);
    // prop.figure > found.stageSet > found.picture > found.family > built-in > placeholder
    // PropChoice: a figure (FigureRef), the built-in of a kind, or the placeholder
```
- `PropCandidates` are gathered once, by `stories/stage_sets` (`domain/stage_things_use_case.dart`: it knows a
  scene's stage set screen, its picture and, through `drawings`' `FigureCatalog`, the figures and their tags).
  The theater (`performance/presentation/stage_theater_images.dart`, which already holds both catalogs) and, in
  plan 4, the writer call the same use case, so what the writer was told is what plays.
- In this plan the sources are the pinned figure and the family's figure by tag (the newest when several match);
  plan 3 adds the stage set, the picture and the built-in.
- A prop is resolved **per scene** (plan 3's first source is the scene's own stage set), once, when the story is
  made playable: before its screens are resolved, never during a show.
- **The raise.** `stories/library/domain/screen_resolution.dart` (`resolveScreens`, per scene since the roles
  plan) adds the figures the scene's props resolved to to `onStage`, beside `sceneFigures(script, scene)`. A prop
  that turns out to be scenery on its scene's screen is then painted out of that scene's background by the roles
  plan's raised flat images, and shows once. `library → stage_sets, script` exists.
- `TheaterImages` gains `Future<FigureImage?> prop(StageProp prop, Scene scene)` (a prop's picture is a
  `FigureImage` like every role's: orientation, mouth, light words) and
  `Future<List<FigureImage>> pieces(String piece, {String? setting, Map<String, FigureRef> story})`.

### The stage
- **Pieces from figures** (`weather`): plan 1's lit paper renderer and `WeatherAtlas` take a figure's image as a
  cell (turning frames by squashing it, shaded by the rig); many-piece kinds (`star`, `drop`, `flake`, `leaf`,
  `scrap`, `heart`) mix up to 8 of the family's figures; single kinds (`cloud`, `sun`, `moon`, `lightning`,
  `rainbow`) take one. A cloud piece drifts as plan drawn-clouds' clouds do (`lighting/presentation/drawn_clouds.dart`);
  a sun or moon piece is mounted at the key light's place only when the scene has no drawn one (one sun), and
  glows as its `lightsource` kind; a lightning piece flashes in place of the bolt; a rainbow piece is placed
  where the bow would stand, its glow raised.
- **The step dispatch leaves the game first (T7).** `theater_game.dart` has 1,238 of its 1,250 marked lines
  (before the plan figure-light-owned-by-lighting; measured again when T7 starts), and three more cases don't
  fit. `TheaterGame.animate` and `_transform` (about 110 lines) move into
  `stage/presentation/figure_steps.dart`:
  ```dart
  /// Plays the steps that act on one role (a cast member or a prop) on the figures on stage.
  final class FigureSteps {
    FigureSteps(StageFigures figures, {required wait, required effects, required openings});
    Future<void> play(TimelineStep step);   // what StagePort.animate promises
  }
  /// The game's figures on stage, as the steps need them: narrow, implemented by TheaterGame.
  abstract interface class StageFigures {
    FigureComponent? onStage(RoleId role);
    FigureComponent place(RoleId role, Vector2 at, Facing facing);   // builds, mounts, registers
    void swap(RoleId role, FigureComponent next);                    // a transformation
    void leave(RoleId role, FigureComponent figure);                 // off stage, speaker cue told
    void setScale(RoleId role, double scale); double limited(double scale);
    SpriteOrientation orientationOf(RoleId role);
  }
  ```
  The maps (`_onStage`, `_arriving`, `_sceneFigure`, `_sceneScale`) stay the game's; the executor may shape
  `StageFigures` differently as long as `FigureSteps` holds the whole switch and the game only forwards
  `animate`. The move is its own commit with no behaviour change, proved by the existing stage tests, the seven
  exact stage goldens of the plan figure-light-owned-by-lighting and the device tests. The basic figure
  animation (part animations as steps, "gate opens") will add its cases to the same class.
- **Props on the stage.** A prop is a `FigureComponent` in the game's role map under its `RoleId`; no component
  type, no second list. The game finds a role's picture as today (`_sceneFigure[role] ?? _cast[role]?.figure`)
  and, for a prop, through `TheaterImages.prop`; a prop without any picture gets the placeholder sprite. Sorting
  by the foot line, mirroring, the speaker cue and the mouth work as for every figure.
- **The three steps** are cases of `FigureSteps.play`: `show` places the figure; `appear` places it and plays
  the look in (pop: a quick grow with an overshoot; fade; sparkle: the transformation's sparkle; grow: from a
  point); `vanish` plays the look out and takes the figure off. `StagePort.animate`'s doc names them;
  `TimelineRunner` sends them there with the figure steps, and reads a speaker's name through `roleName`.
- **The lights.** Nothing changes in `lighting`: it finds lit things through `Map<RoleId, LitSprite> Function()
  figures`, and a prop is in that map. `castsNone(role)`, `roleLight(role)`, a glow step's `role:<id>`, the lit
  edge, the night lift, the contour glow and the cast shadow hold for props. This settles the open "key" of the
  plan figure-light-owned-by-lighting ("What later plans meet"): the role, no own list. A prop whose figure
  carries `lightsource` words glows as that figure does.
- Sizes: `stage` has 7,824 of 9,000 lines; this plan adds about 300.

### The scan
- `drawings/ai_scan/data/ai/scan_request.dart`: scan format 5 (the roles plan takes 4; the next free number
  when T9 starts). The tag lists gain `effect` (the piece words from the port), `prop` (one or two words: what
  thing it is) and `prop-set` (an occasion, only when clear); the wire key `light` becomes `lightsource` (`scanTagKey` goes). The
  answer reader keeps accepting `light`: the recorded answers the packs and tests are rebuilt from (0 USD) were
  given to the old request; this is reading a request's answer, not old stored data. The stored analysis record
  keeps its version unless a stored shape changes (the words are entries of the existing map); if it changes,
  its version is bumped without a reader for the old one.
- **A scan mark counts like a hand mark** (answer 4): a figure the scan tagged `effect:star` plays as a star
  piece at once. The tab shows every marked figure, says which marks the scan set, and removes any single mark
  (it removes the tag from that figure; no parent gate, as for every tag).
- The scan's rules for these tags, one sentence each: an effect piece only for a small simple thing drawn by
  itself (a star, a heart, a raindrop, a cloud), never for a character; a prop for a thing a character could hold,
  use or eat.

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
- `SystemTab` (the tab "Theater box" / "Theaterkiste"): per group a headed grid; each entry a tile with the
  built-in's preview, the family's figures marked for it (a scan's mark with the "Found by the AI" badge), "Add
  one of our figures" (the pick mode of "Themes & design" plan 6; it sets the tag), "Remove" on each marked
  figure, and the choice. "Ours" plays exactly the marked figures: the family's own selection (answer 3). A figure's page (plan 7 of that batch) gets three rows "Effect piece", "Prop" and "Prop set" beside the
  light rows (`ai_scan/presentation/light_fields.dart` is the pattern) and the roles plan's role tiles and ability chips. No
  parent gate: tagging is organising. A figure's role (main actor, scene figure, scenery) and its `prop:` tag
  are independent: the role says how it stands in a stage set, the tag what it can stand in for.
- `lib/app/library_home_screen.dart`: the tab after Sounds.

```mermaid
flowchart LR
  scan["drawings: AI scan (changed): effect, prop, prop-set, lightsource"] --> figs["drawings: figures and their tags"]
  tab["drawings: SystemTab, the Theater box (new)"] --> figs
  tab -- "StagePieces (new port, wired in lib/app)" --> thea["theater: pieces.json, the family's choice (new)"]
  figs -- "FigureCatalog" --> gather["stories/stage_sets: gather candidates (new)"]
  gather --> rule["stories/script: StageProp as a role, resolvePiece, resolveProp (new)"]
  rule --> screens["stories/library: resolveScreens raises a prop that is scenery (changed)"]
  images["theater/performance: StageTheaterImages (changed)"] --> gather
  images --> steps["theater/stage: FigureSteps (new, cut out of TheaterGame): every role step, show, appear, vanish"]
  steps --> lit["theater/lighting: the role map finds the prop (unchanged)"]
  images --> pieces["theater/weather: pieces from figures (changed)"]
  editor["editor: props, pieces, the new steps for every role (changed)"] --> rule
```
Level 1 is unchanged (no new module, no new dependency): see
[architecture §5](../architecture/architecture.md#5-building-block-view).

## Architecture check (isaqb, planning mode, 2026-12-29)
- **P4 (high): props must not become cast members.** A prop as a `CastMember` would get a voice, count for
  "Everyone plays", appear in the play's speaking roles and in every loop over the cast. Decision: a list of its
  own with ids in the roles' id space. (Revision 2, R1: the list stays, and every step takes either.)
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
- **P10 (medium): the marks.** `theater_game.dart` has 1,238 of 1,250 lines. Revision 2 plans the cut instead
  of waiting for the mark (R3). `stage` has 7,824 of 9,000; `stories/stage_sets` has 9,968 of 10,500 (the
  gatherer adds about 250; check it in T5).
- **P11 (low): the choice is a device preference.** It is not exported with a story and is lost with the app's
  data; a figure that is gone makes the choice fall back by the rule. Accepted: a story fixes its look with its
  own `pieces`.

### Revision 2 (isaqb, planning mode, 2026-12-30): props as roles, the steps for every figure
- **R1 (high): one concept "role", two kinds, one id space.** The owner's "a prop is another role" could be
  built as `CastMember` with a kind. Rejected: a cast member has a figure and a voice, and about 50 files read
  `cast` for exactly that (voices, "Everyone plays", the playbill, the cast sheet, the roles plan's raise); a
  prop has neither until it plays. Decision: `props` beside `cast`, one id space, one lookup on `StoryScript`
  (`hasRole`, `propOf`, `roleName`); the steps and the stage know only `RoleId`. What P4 protected stays
  protected, and no step type is doubled.
- **R2 (high): late binding meets the raise.** A prop can resolve to a figure that is scenery on its scene's
  screen (plan 3's first source). Without care it would show twice, which the roles plan removes for cast
  figures. Decision: props are resolved before the screens, per scene, and their figures join `onStage` of
  `resolveScreens`; one mechanism for both.
- **R3 (medium): the dispatch outgrows the game.** `TheaterGame` is 12 lines under its mark and the plan
  figure-light-owned-by-lighting edits it before this one. Decision: `FigureSteps` takes the whole switch
  before a step is added (its own commit, no behaviour change); the game shrinks by about 100 lines. A second
  component for props (revision 1's `StageProps`) is gone: it would have copied placing, sorting and lighting.
- **R4 (medium): the lights' key.** `lighting` asks by role. A prop in the role map needs no change in
  `lighting` and no second list; the `LitSprite` port and `SpriteLight` are used as built.
- **R5 (medium): three ways on stage, one stage state.** `enter`, `show` and `appear` put a role on stage,
  `exit` and `vanish` take it off; the validator, the roles plan's `sceneFigures` and the stage use one rule for
  all of them, so nothing reads "on stage" from `EnterStep` alone. The executor greps for `EnterStep` and
  `ExitStep` and checks every reader (the validator, `scene_figures.dart`, the editor, `script_length.dart`,
  the writer's mapping and repairs).
- **R6 (low): "comes in as needed" is a rule of the script, not of the stage alone.** If only the stage
  brought a prop on, the validator and the editor would report steps that play fine. The rule lives in
  `stories/script` (the stage state), and the stage follows it.
- **R7 (low): no step for one kind of role.** `open` would have been the only step a prop takes and a figure
  does not, with a picture swap as its mechanism; the owner folded it into part animations, which every figure
  with parts gets (a castle's gate as much as a chest's lid). The vocabulary stays "steps act on roles".
- **R8 (medium): a format bump without a migration.** The reader must meet an older story cleanly; the stage
  sets in the same database must survive a story format bump. Decision 10. The migration rule returns at the
  public release (the ADR says so).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. A new ADR | "Pieces and props are bound late, by tag; a prop is a role" (the next free number; 0041 expected, the roles plan takes 0040): P4 to P8, R1 to R8, the order, the owners, the port; accepted with the batch's approval | The decisions outlive the plan | CLAUDE.md, "Decisions" |
| 2. No state of a prop | No `open` step, no `:open` tag word, no category `state:`; kind words may still chain (`prop:chest:pirate`) | The owner, answer 6: opening is "an animation with a part of the figure moving"; it comes with the parts and animation work for every figure | owner 2026-12-30, 2026-12-23 ("chain more words") |
| 3. Several family figures for one piece | Many-piece kinds mix up to 8 (the newest); single kinds take the family's chosen one, else the newest | A sky of the family's own different stars; a rule that needs no setting to work | owner: "replace or add to the defaults" |
| 4. The choice's values | `mine` (the default once a figure is marked, by hand or by the scan; exactly the marked figures play), `both`, `builtIn`; stored per tag id | The owner's "replace or add"; "ours" is the family's own selection, each figure added and removed by itself | owner 2026-12-20; answers 3 and 4 |
| 5. A prop without any picture | The placeholder sprite under its name; the story goes on | A show never fails for a missing image (the stage's rule) | `TheaterImages` |
| 6. The scan's re-measure | Up to **0.30 USD** on the eval key (answer 1: yes): the default scan model and the second one, before and after the new wording, on the 17 made-up photos (committed numbers) and on the real photos in `samples/` (`KRITZEL_PHOTOS_DIR`, numbers only). Thresholds on the default model: light sources found no fewer than before minus one; no `effect:` tag on a figure the ground truth calls a character; at least 70 % of the listed things tagged `prop:`; valid answers no fewer | The key changes for every scan; the last full recording of the default answers cost 0.0124 USD, a two-model round of this size about 0.05 USD | owner's rule: measured again |
| 7. The tab's place | In `drawings/library_tabs`, over the port | It lists and tags the family's figures, which only `drawings` writes; the alternative (the tab in `theater` with a write door into `drawings`) opens `drawings`' writes | P6, `drawings.dart`'s rule |
| 8. The design overlaps | The tab, the figure page's rows and the editor's rows are built with the `themes` components on what "Themes & design" left: plan 6's bar and pick mode, plan 7's figure page, plan 10's grids and tabs, plan 12's editor, plan 14's open icon vocabulary (new icon ids `system`, `effect-piece`, `prop`, `prop-set`, drawn in the common form), plan 15's bench (the new tab joins its list of screens) | One look; this batch runs after that one | design system |
| 9. A prop is a role | As "The script" says: one id space, every figure step, never cast by hand, in the lights' role map | The owner's answer 5 (option B, widened); R1, R4 | owner 2026-12-30 |
| 10. No migration | The format is bumped with its schema and fixtures; no migration, no reader for older versions; an older story is skipped and reported; `style` leaves the format in the same bump | The owner, 2026-12-30: "Dont waste work on migration etc. Outdated stories can also just be thrown away." A dead field need not wait for a later bump when no bump costs a migration | owner 2026-12-30 |
| 11. `show`, `appear`, `vanish` for every figure | Steps on a role, a cast member or a prop; on scenery the story uses, the roles plan's raise applies | The owner's answer 5 | owner 2026-12-30 |
| 12. A prop that is given a line | Spoken with the default voice under the prop's name; it stays a prop | "by default all is possible"; a rejection would lose the story. Plan 4 counts how often it happens | owner's standing rule |
| 13. A prop comes on by use | A step on a prop that is off stage brings it on (R6); no declaration step is required | "comes in as needed … without being explicitly added" | owner 2026-12-30 |
| 14. Opening, holding and handing over | Not here: with the figure parts spike and M6's parts and animation work, recorded in `TASKS.md` under those lines (T12) | A lid is a part that moves, a held thing a figure attached to another; "parts may come off" builds both | owner 2026-12-30 |

## Tasks
Each task ends with its checks green, a line in the execution notes and a commit.

### T1 — The ADR and the amendments
- `docs/architecture/adr/00NN-pieces-and-props-are-bound-late.md` (with "a prop is a role", the role lookup, the
  rule "comes on by use", why there is no `open` step, the note that no migration is written until the public
  release), the ADR index; amendments to ADR-0020 (P9), ADR-0028 (the axis `piece`) and ADR-0030 (the setting
  `piece`).
- Check: the docs validator.

### T2 — The tags
- `resources/domain/tag_set.dart` (the three categories, an explicit id per category so `prop-set` reads),
  `stage_tags.dart`, `resources.dart`.
- Check: `flutter test test/features/resources`.

### T3 — The theater's pieces
- `assets/theater/looks/pieces.json`, the looks schema and codec (axis `piece`), `LookVocabulary` gains
  `Future<StageThings> stageThings()` (`stories/script/domain/look_vocabulary.dart`), `TheaterLookVocabulary`.
- Check: `flutter test test/features/theater/looks`.

### T4 — The script and the format
- The model (`StageProp`, the lookup, the three steps), validation with the stage state of R5 and R6,
  `scene_figures.dart`, `script_edits.dart`, `script_length.dart`, the format reader and writer,
  `story.vN.schema.json`, `StoryStyle` and `style` removed, fixtures (a story with props that move, pieces and
  the three steps on a cast member and on a prop, a prop with a line), the clean meeting of an older story
  (Decision 10), the sample stories and test stories rebuilt offline in the new version.
- Check: `flutter test test/features/stories/script test/features/stories/library`; a test that an older
  story is skipped and reported and the library opens.
- Stop if: another open PR bumps the story format (wait for it, then take the next number); the rebuild of the
  sample stories would need a paid request.

### T5 — The rule, the gatherer and the raise
- `stories/script/domain/stage_things.dart`, `stories/stage_sets/domain/stage_things_use_case.dart`, their
  entries; `resolveScreens` with the props' figures; `TheaterImages`' two methods and `StageTheaterImages`.
- Check: unit tests of the order with every source present and absent; a scene whose prop resolves to scenery
  of its screen gets a raised background image, another scene on the same screen the stored one.

### T6 — Pieces from figures on the stage
- `weather` (cells from images, the mix, single pieces), `lighting` (the cloud piece, the sky piece), the stage
  preference `theater.stage.pieces`, `StagePieces`' implementation.
- Check: goldens with a family's star, drop, leaf and cloud by day and at night; the caps; "Measure all" gains
  one case with figure pieces.

### T7 — The dispatch leaves the game
- `stage/presentation/figure_steps.dart` with `FigureSteps` and `StageFigures`; `TheaterGame.animate` forwards.
  No behaviour change, its own commit.
- Check: `flutter test test/features/theater` unchanged and green, the exact stage goldens included;
  `theater_game.dart` at least 80 lines smaller (`python3 scripts/check_boundaries.py`).
- Stop if: a golden differs.

### T8 — Props and the new steps on the stage
- Props in the role map, `TheaterImages.prop`, the three cases in `FigureSteps`, "comes on by use",
  `StagePort`'s doc, `TimelineRunner` (`roleName`, the default voice for a prop's line), the twins test, the
  probe (`theater_probe.dart` lists props with the figures).
- Check: `flutter test test/features/theater/stage test/features/theater/lighting`; the acceptance's unit tests
  and the lit prop's golden; "Measure all" gains a case with eight props beside a full cast.

### T9 — The scan
- The request (format 5), the reader, `ai_scan/presentation/ai_labels.dart`, the dry-run eval
  (`test/eval/ai_scan_eval_dry_run_test.dart` with recorded answers of both key spellings), the default answers
  recorded again for the made-up set.
- The live re-measure of Decision 6 (approved: up to 0.30 USD; the key as in `test/eval/ai_scan_eval.dart`,
  never printed; usage noted before and after); the numbers into [ai-scan](../evaluations/ai-scan.md).
- Stop if: light sources found drop by more than one figure on the default model (keep `light` on the wire for
  it, report).

### T10 — The tab, the figure page, the shell
- `SystemTab` with the marks' origin and "Remove", the three rows, `library_home_screen.dart`, the ARB strings
  in German and English ("Theater box" / "Theaterkiste"); the layout by a Fable subagent first (phone and
  tablet, portrait and landscape).
- Check: widget tests at the four sizes; `integration_test/system_tab_test.dart`.

### T11 — The editor
- `editor/presentation/`: a "Props and pieces" section (the story's props as they came by use; add, rename,
  remove; pick a prop's figure with `figure_chooser_sheet.dart`; pick a story's piece); rows for `show`,
  `appear` and `vanish` on every role; props in the role picker of every figure step.
- Check: `flutter test test/features/editor`; the story editor's integration test.

### T12 — Docs and delivery
- `docs/modules/{theater,drawings,stories,resources,editor}.md` (the theater's level-2 text names
  `FigureSteps`), `docs/effects-catalog.md` ("Tags that matter for staging", "Prop-like capabilities", the built
  rows), `docs/log.md`, `TASKS.md` (the follow-up of P7; under M6's figure parts lines what this plan learned
  for part animations and for holding and handing over), CLAUDE.md's format sentence if it names a version. The
  local gates, `/code-review` at medium effort, the PR, CI, the merge, the next plan's branch.

## Verification
| Acceptance | Check |
| --- | --- |
| The new version, older stories met cleanly | T4's tests, `sample_stories_test.dart` |
| Unknown words play | T5 and T8's tests with an unknown piece, kind and figure |
| A prop is a role | T4's and T8's unit tests, the lit prop's golden |
| Nothing changed by the cut | T7: the existing tests and exact goldens |
| Shown once | T5's raise test |
| The scan | T9's dry run in CI; the live numbers against Decision 6 |
| The flows | T10 and T11's widget and integration tests on Android phone and tablet |
| Structure | `python3 scripts/check_boundaries.py` (parts, the level-2 diagrams, the marks) |

## Authority
- **Scope:** `lib/features/{resources,drawings,stories,theater,editor}/**`, `lib/app/**` (the wiring and the tab),
  `assets/theater/looks/**`, `assets/samples/**` and the test stories (rebuilt in the new format),
  `drift_schemas/stories/**`, `tool/sample_stories/**`, `tool/test_pack/**`, `lib/core/l10n/app_*.arb`, `test/**`, `integration_test/**`, `tool/story_player/**`,
  `docs/**`, `TASKS.md`, `CLAUDE.md` (facts only).
- **Paid:** the scan's re-measure, up to 0.30 USD on the eval key (approved 2026-12-30).
- **VCS:** branch `feat/family-pieces-and-props`, commits, push, PR, merge commit, as the batch pipeline says.
- **Stop and ask:** a new module dependency; a second format bump; anything in a task's "Stop if".
- Blocking questions: none (answered 2026-12-30).

## Questions for the owner
None open. Revision 1's five questions and the owner's addition are answered in "The owner's answers".

## Execution notes (nonbinding)
- Input from plan [effect-forms](m5-single-effect-forms.md) (built 2027-01-02, before this plan starts):
  - a material names the piece word it draws: `hearts` → `heart`, `stars` → `star`, `water` → `drop`, `snow` → `flake`,
    `leaves` → `leaf`, `paper` → `scrap`; a family's piece then plays in every form of its material. `bubbles` → `bubble` is
    a new piece word for this plan's `pieces.json`. A star the family drew plays as lit paper, not as light;
  - today paper pieces come from `PaperPiece` (`heart`, `leaf`, `scrap`, `star`, `dot`) and drops, clumps and bubbles are
    drawn as light from `WeatherAtlas`: a family's drop needs the paper path for `water`, `snow` and `bubbles`, too;
  - `weather` has 6,926 of its 7,000 lines: **the named cut, the engine as a part of its own, comes first**.
