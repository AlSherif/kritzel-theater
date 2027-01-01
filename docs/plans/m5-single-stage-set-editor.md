---
type: Plan
title: "M5 · Single plan · The stage set editor: time and weather per scene, several figures as one character, one name, rename a role"
description: "The owner's decision of 2027-01-01, before the beta: a scene of a stage set gets a time of day and a weather from picture tiles, shown on the editor's stage at once, used by 'Try on stage' and the play-through and told to the writer as the scene's start, which the story may change; 'Let the story decide' stays the default. Figures of several pictures can play one character: a link between figures in drawings, set by hand, suggested for equal names, counted as one role; of one character one figure is on stage at a time. One name per character, kept in the library and changeable on each of its figures; a name changed in the stage set editor asks whether it counts everywhere or only in this stage set. A role of a finished story can be renamed. Stage set format, drawings and stories databases each take their next free version, without a migration; no story format change. Live check up to 0.30 USD."
tags: [plan, stories, stage-sets, editor, drawings, characters, looks, weather, time, writer, theater, persisted-format, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-01T18:00:00Z }
contract_version: 3
plan_id: stage-set-editor
milestone: M5
batch: single
revision: 2
approval: 'approved by the owner 2027-01-01 with two changes ("i approve it with aboves changes"): a changed name asks "everywhere" or "only in this stage set"; only the first scene in a place starts with the family''s choice, for now; including up to 0.30 USD for the live check'
mode: detailed
baseline: 9ca3eaaa
---
# M5 · Single plan · The stage set editor: time and weather per scene, several figures as one character, one name, rename a role

Ticket: none. `TASKS.md`, M5, the line "Improve the stage set editor" with its four items. Decisions:
`FIRST_DRAFT.md`, "The stage set editor first, the story editor on top of it (owner, 2027-01-01)".

Written on Opus, the owner's exception for this plan. **Executes on Opus; T1 (design), T7 (the writer) and T9 (the
live check) go to a Fable subagent** (`CLAUDE.md`, "Who writes and who executes a plan").

Mode detailed: three persisted formats get a new version, two modules' interfaces and the writer's request change.

**Approval:** approved by the owner on 2027-01-01 with two changes, which revision 2 works in ("The owner's answers").
No further approval is needed.

## Order, and what to check at the start

1. **After** [figure roles](m5-single-figure-roles.md) is merged. It changes the same panel, formats and writer
   sheets. This plan is written against what that plan says it delivers: the roles `mainActor`, `sceneFigure` and
   `scenery`, the ability tags, `sceneFigures(script, scene)`, `ScreenResolver.resolve(screen, {onStage})`,
   `StageSetFlats.flatOf(…, raised:)`. The code read here (baseline) still has `actor`, `movable`, `fixed`.
2. **Beside** [own lines with speakers](m5-single-own-lines-speakers.md) (a branch exists). The only shared
   format is the sample pack, whose version that branch already sets to 5: whichever merges second takes the next
   free one and rebuilds the pack. It also does the join: the speaker picker lists a character once (T7).
3. **Before** story plan [10](m5-story-quality-10-story-keeps-its-making.md),
   [plan B](m5-effect-pieces-props-2-family-pieces-and-props.md), [picture zones](m5-single-picture-zones.md), the
   figure animation and story plan 11.
   - Plan B part 2 adds to `resolveScreens` and brings the next story format: see follow-up F1.
   - Picture zones adds a line to each place of the writer's request, beside this plan's line. Its plan names
     ADR-0043, which is taken since then. It takes the next free number.

| Format | At the baseline | After figure roles | This plan: next free, expected |
| --- | --- | --- | --- |
| stage set `screens_json` (`screensFormatVersion`) | 1 | 2 | **3** |
| `drawings.sqlite` | 13 | 14 | **15** |
| `stories.sqlite` | 4 | 5 | **6** |
| sample pack (`samplePackVersion`) | 3 | 4 (own lines: 5) | **5 or 6** |
| story format | 7 | 7 (own lines: 8) | **none** |
| LLM format (`storyLlmFormatVersion`) | 4 | 4 | none |
| ADR | 0043 | its own | the next free |

At the start: pull `main`, replace the baseline, reread the files named here, read the real version numbers, and
record in the execution notes what figure roles delivered differently.

## Outcome and scope

**Today** (read in the code at the baseline):
- A stage set scene has no time and no weather. "Try on stage" and "Play through" give every scene the same look:
  night if a moon or stars are drawn without a sun, else plain day (`showLook`, `stage_preview.dart`).
- The editor's picture is a canvas of its own (`StageSetCanvas`), not the theater's stage. It can't show weather.
- A role is one figure. The princess of picture 1 and the princess of picture 2 are two roles and two voices. The
  writer calls them "Princess" and "Princess 2" (`speakerNames`).
- A figure has a name in the library, and a placed figure has another one, copied when it is placed and edited
  apart. The two parts of the writer disagree: the play uses the library's name first, the staging the placed one.
- A finished story's role keeps the name the writer gave it. The story editor can't change it.

**After this plan:**
1. **Time and weather.** "Time and weather" in the editor opens picture tiles. Times: "Let the story decide", noon,
   sunrise, sunset, night, moonlit night. Weather: "Let the story decide", clear, sunny, cloudy, fog, rain, snow,
   storm. Each is chosen apart.
   - The editor's stage shows the choice at once. "Try on stage" and "Play through" play it. A drawn sun, moon and
     stars follow the time, as in every story.
   - A scene without a choice behaves exactly as today.
   - A new story starts the scene with the choice. The story may change it later.
2. **One character, several figures.** A figure offers "Plays the same character as …" with other figures as
   pictures, first those with the same name. The app never links by itself and never shows an id.
   - Linked figures are one role with one name and one voice, in every stage set, and count once within the six
     roles.
   - Two figures of one character in one scene: one is on stage at a time. The editor says so on the second one.
     Twins are simply not linked.
3. **One name, and one of its own in a stage set if the family wants it.** A name belongs to the character. Changed on
   a figure's own page, it changes on all the character's figures. Changed in the stage set editor, the app asks on
   "Save": everywhere, or only in this stage set.
4. **Rename a role** in the story editor, on request also in the spoken lines.

**Acceptance:**
- A scene without a choice and a figure without a link: the play-through script, the writer's requests and the
  stored flat images' recipes are the same as before this plan (goldens, byte for byte).
- Each tile changes the editor's stage without leaving the editor, on phone and tablet, portrait and landscape.
- A stage set with the same character on two screens from two pictures plays through with one role that changes its
  figure between the screens, and shows nobody twice.
- A name changed in the editor asks once, on "Save". After "only in this stage set" the library and every other stage set
  are unchanged, and the play-through, the play and the staging of a story on this stage set all use the new name.
  After "everywhere" the figure's page shows it too.
- The live check's bar (T9) is met.
- All gates of `CLAUDE.md`, "Build & test".

**Non-goals:**
- Step 2, the story editor as an overview of the scenes, and a finished story's weather (after the beta; `TASKS.md`).
- A mood, a season, the night's strength, or the times and weathers without a tile. The writer still uses them all.
- Linking by itself, from the scan or by comparing pictures. `FigureFinding.sameAs` stays reserved and unread.
- A character page or a list of characters. A name per single scene of a stage set. Changing a name in finished stories
  from here: a stored script stays as it is (a role is renamed in the story editor).
- A migration (owner, 2026-12-30).

## The owner's answers (2027-01-01, verbatim)

To revision 1's questions: "editor questions: 1. no. if the name is changed, ask if the name change should take effect
everywhere or only in that stageset/scene: 2. good question. i think if we have the manual editor then you could also
add mutple scenes, every scene being a stageset and each having their own setting. for now we can go with only the first
scene. i approve it with aboves changes."

- **1, the name** → "The name" below. "stageset/scene" is read as **the stage set**: a stage set's scenes are played by
  the same roles, and a role has one name in a show. A name per scene would call one role two names.
- **2, a second scene in the same place** → only the first scene there starts with the family's choice; later ones are
  free. The idea of several scenes, each a stage set of its own with its own setting, belongs to the later story editor
  (`TASKS.md`, "Improve the story editor").

Settled before and not asked: where the link lives, hand-made links, one figure of a character at a time, "Let the story
decide" as the default, the budget.

## Repository and architecture

Checked with `isaqb-software-architect` in planning mode; findings in "Architecture check".

```mermaid
flowchart TB
  subgraph drawings
    FIG["Figure.character, one name per character (changed)"]
    CH["port FigureCharacters: link, unlink, rename (new)"]
    PICK["character row and picker (new)"]
  end
  subgraph stories
    SS["stage_sets: StageScreen.look, own names, KnownFigures, casting per character (changed)"]
    ED["stage set editor: tiles, live look, name question (changed)"]
    WR["writing: place start, one entry and one name per character (changed)"]
    SC["script: renameRole (new)"]
  end
  TH["theater performance: looks per screen, still screen (changed)"]
  EDM["editor: rename a role (changed)"]
  CH --> FIG
  PICK --> CH
  ED --> PICK
  ED --> SS
  FIG -->|"FigureCatalog"| SS
  SS --> WR
  TH -->|"reads stage sets"| SS
  TH -.->|"fills the port ShowStage"| ED
  EDM --> SC
  classDef new fill:#dff5df,stroke:#2e7d32
  classDef changed fill:#fff4d6,stroke:#b26a00
  class CH,PICK,SC new
  class FIG,SS,ED,WR,TH,EDM changed
```

No new module, no new dependency between modules or parts.

### A screen's look (`stories/stage_sets`)

```dart
/// What the family chose for the start of a scene on this screen; null on an axis: the story decides.
final class ScreenLook {
  const ScreenLook({this.weather, this.time});
  static const open = ScreenLook();
  final LookId? weather;
  final LookId? time;
}
// StageScreen gains `final ScreenLook look` (default open) and withLook(ScreenLook).
```
- Kept by `withChanges`, `withWay` and `copied`.
- **Stored** in `screens_json` as the key `look`: `{"weather": id or null, "time": id or null}`, always written.
  `decodeScreens` reads the new version only. Ids are open: a well-formed unknown id is kept and written back, a
  malformed one is a `FormatException` (ADR-0026).
- **Compared** by `sameScreen` (leaving the editor asks to save). **Not** counted by `changedScreens`: a finished
  story holds its own look in its script, so no "overwrite or copy" question for a weather. The same goes for a figure's
  name here, which a finished story holds in its cast. `changedScreens` therefore compares without the look and the
  names (`samePicture`, which `sameScreen` uses and extends by both).
- **Never in `screenRecipe`:** a look paints no new flat image.
- "Add scene" on the same background takes the look over (the same place). A new base elsewhere starts open. Stage
  sets the app makes from a picture start open.

Tiles store these ids (all exist in `assets/theater/looks/`): `noon`, `sunrise`, `sunset`, `night`, `moonlitNight`;
`clear`, `sunny`, `cloudy`, `foggy`, `rainy`, `snowy`, `stormy`. The labels are the app's own strings
(`app_en.arb`, `app_de.arb`), since the theater's labels are written for the writer's vocabulary ("Fair"/"Heiter").
A stored id without a tile shows as a chosen extra tile, "Another look", and stays until the family picks
another. A test in `test/app` checks every tile's id against the theater's definitions.

### The stage shows it at once

- The port `ShowStage` (`stage_sets/presentation/show_stage.dart`) gains one method, the way `StageDress` hands a
  widget through a port (ADR-0043):
  ```dart
  /// [screen] as the theater's stage shows it when a scene starts on it: its picture, every placed
  /// figure, its time and weather. Still; takes no touches.
  Widget stillScreen({Key? key, required StageScreen screen, required KnownFigures figures});
  ```
  `TheaterStoryStage` builds it from `SceneStartView` (the story editor's still stage), with the pictures of
  `StageSetCatalog.showImages(…, stored: false)`, so the sky, the lights and the weather are the show's own code.
  Every figure shows, also the second one of a character and those past six, since the family is editing them.
  The audience is read as a show reads it (`showAudienceProvider`).
- `StageSetCanvas` gains `Widget? picture`: drawn in place of its own base and figures; its touch areas, badges and
  selection border stay and lie on top. Given only when the screen has a look and no gesture runs. While a finger
  moves a figure, the canvas draws the scene as today, and the look returns when the finger lifts.
- The flat picture is painted again only when `screenRecipe` changes, 300 ms after the last change, one at a time,
  the newest wins. A failed paint shows the plain canvas.
- Weather stands still in the editor, as in the story editor; it moves in "Try on stage" and the play-through.
- The size of the change for tests: about ten fakes of `StoryStage` get the method.

### The shows

`buildStageSetShow` gives each scene its screen's look over today's:
`weather = look.weather ?? clear`; `time = look.time ?? (weather is sunny ? day : showLook(lightKinds).time)`.
"Try on stage" with a chosen stage set plays through the same function.

### The character link (`drawings`, ADR of this plan)

- `Figure.character`: an opaque `CharacterId?`. Two figures with the same value are one character. A nullable column
  `figures.character_id`, indexed. Plates have none.
- **A character with one figure left is just a figure.** Every reader goes by who shares the value, so deleting a
  figure or a picture and "Not a figure" need no extra code and leave no broken link. Rescanning a picture
  (`saveFigures`) keeps a kept figure's row and with it the link.
- **The write port** (`library/domain/figure_characters.dart`, provider `figureCharactersProvider`, implemented by the
  drift library):
  ```dart
  abstract interface class FigureCharacters {
    /// [figure] and [other] play one character called [name]; their characters' other figures join. One transaction.
    Future<void> link(FigureId figure, FigureId other, {String? name});
    /// [figure] is a character of its own again and keeps the name.
    Future<void> unlink(FigureId figure);
    /// The name of [figure]'s character, on all its figures, marked as the family's.
    Future<void> rename(FigureId figure, String? name);
  }
  ```
  Linking a plate or a gone figure is an `ArgumentError`. Twins: unlinked figures, whatever their names.
- **One name is the library's rule, not the screen's:** every write of a figure's name (`updateFigure`, the scan's and
  the assessment's results, undo and redo) goes through one row helper that writes it to all figures of the
  character. A name the family set or kept while linking is marked family-edited, so the AI never replaces it. A
  new scan that finds another name for a linked, unnamed character names all its figures.
- **Suggestion** (`library/domain/character_suggestions.dart`, pure): figures with the same name, trimmed and without
  regard to case, that are not plates and not of this character yet. It orders the picker and shows one quiet line
  on the figure ("Also called Mia in 2 pictures"). No dialog opens by itself, and the line may be ignored: twins
  can share a name.
- **The flow, owned by `drawings`** (`library/presentation/character_link.dart`, as `putFigureBack` is): the row "Plays
  the same character as …" with the linked figures as pictures, and the picker. Two different names: it asks which
  name stays, both as choices, and a third one can be typed. One name: it is taken. "No longer the same character"
  takes a figure out. No parent gate: nothing is deleted, and it can be undone by hand. Linking takes effect at
  once, like "Not a figure"; it is not part of the stage set's "Save". It settles the library's name; what happens to a
  stage set's own name is in "The name".
  The flow is used by the figure's page (`FigureSheet`) and the stage set editor's figure panel.

### The name

**Two places, one rule.** The library holds the character's name. `PlacedFigure.name` stays, with a new meaning: **this
stage set's own name** for the character, null by default. Null shows the library's name and follows every later rename.

- **Stored** as today's nullable key `name` in `screens_json`, in the same new version as the look. Placing a figure, by
  hand or from a picture, no longer copies the library's name: it writes null, or the own name the character already
  has in this stage set. So the old copies end, and only names the family meant for this stage set are stored.
- **One name per role.** An own name counts for the character on all screens of the stage set, for each of its linked
  figures. One reader says it, and nobody else reads `PlacedFigure.name`: `KnownFigures.nameOn(set, figure)` = the first
  own name of the character in path order, else the library's name. Saving writes the own name to every placed figure of
  the character, so they agree again.
- **Typing** in the editor's name field changes the draft's own name, on all figures of the character. So the stage, "Try on
  stage" and "Play through" show it before anything is saved, and discarding the draft discards it. Typing the
  library's name, or emptying the field, goes back to the library's name (null). Under the field a small line says "Only
  in this stage set. Everywhere else: Mia" with the button "Use Mia here too". Taking a character's name away for good is
  done on the figure's page.
- **The question comes on "Save"**, also when saving on the way out, **once for all changed names together**: "Mia is now
  called Princess Mia. Where?" with "Only in this stage set" and "Everywhere". With several names the same dialog lists
  them, each with the two choices, "Only in this stage set" chosen first, since it changes nothing elsewhere. Closing the
  dialog goes back to the editor and saves nothing.
  - Why not on leaving the field: the field is also left to close the keyboard or to touch the next figure, and a name is
    often typed twice. The question would interrupt the play and ask about a name that may be discarded.
  - Asked for every character whose shown name differs from the one when the editor opened (for a figure added since: from
    the library's), also for a first name of a nameless figure. Not asked when the name went back to the library's.
    Pure rule: `changedNames(before, after, known)`.
- **"Only in this stage set"** keeps the own name. **"Everywhere"** renames the character in the library
  (`FigureCharacters.rename`) and sets this stage set's own name to null.
- **A later rename everywhere**, here or on the figure's page, leaves the own names of other stage sets alone: the family
  chose each of them for that stage set. The dialog says so in one sentence. Stage sets without an own name follow.
- **On the figure's own page** there is no question: it is the library, so it counts everywhere.
- **Linking** two figures with different library names asks which one stays, in the library. If they also have different own
  names in the open stage set, the one of the figure the link was made on is used for both there, shown in the field and
  changeable. In other stage sets the reader's rule holds (first in path order), until they are saved next. **Unlinking**
  leaves each figure the names it has.
- **"Save as a new copy":** first the name question, then "overwrite or copy"; nothing is written before both are answered. An
  own name goes into the copy only, and the original keeps what it had. "Everywhere" goes to the library either way.
- **Order of writing:** the library's names, then the stage set. A failed rename keeps the editor open with today's note and
  stores nothing; saving again is safe.
- The description and the tags stay per stage set, as today.

```dart
/// What the library knows of the figures on a stage set (pure, stage_sets/domain).
final class KnownFigures {
  bool has(FigureRef figure);                        // replaces the callback `available`
  Object characterOf(FigureRef figure);              // linked figures: the same key; else the figure itself
  String? nameOf(FigureRef figure);                  // the library's name
  String? nameOn(StageSet set, FigureRef figure);    // the own name there, else the library's
}

/// The characters whose name the family changed from [before] to [after], for the question on "Save".
List<({Object character, FigureRef figure, String? from, String to})> changedNames(
    StageSet before, StageSet after, KnownFigures known);
StageSet withOwnName(StageSet set, Object character, String? name, KnownFigures known);
```
`KnownFigures` is built from `Figure`s by one helper in `stage_sets/presentation`. It replaces `available` in `stageSetCasting`,
`ShowStage.playStageSet` and the theater's shows.

### One character, one role

- **Casting** (`stageSetCasting`): the role key is `(character, occurrence)`; the occurrence counts the same figure
  placed twice, as today. On one screen a character's other figures are left out of the show:
  `StageSetCasting.waiting(screen)`. Who plays: a main actor before a scene figure, then the one placed first. The
  cast member is the first placement; on a screen where another figure of the character stands, its `Placement.figure`
  names that one. The theater already swaps the figure on a pan and on a travel.
- **Nobody twice:** a screen's scenery that belongs to a character on stage in the scene is left out of the
  background, with figure roles' raised flat images: `StageSetScreenResolver` and the play-through pass as `raised` the
  scenery whose figure **or character** is on stage.
- **Six roles:** the editor's hint counts characters. Library figures of a character that is on the stage set are not
  offered again as extras in "Try on stage".
- **Name:** the show's cast and its greetings take `nameOn`, so both figures of a character say the same name.
- **Voice:** a role has one voice (`CastMember.voice`, `roleVoices`), so a character has one voice in a show or story
  without new code. Two stories may still give it different voices, as today.
- **The note:** the editor marks a waiting figure and says "Only one of them is on stage at a time. Mia is already
  here in another picture. A story can swap them." Scenery of the same character gets the same note.

### The writer (T7, Fable)

- **Places.** `StoryPlace.start` is the screen's look. The stager's place line and the playwright's place sentence
  say in plain words how the place starts, that it holds for the first scene there, and that the story may change it
  later. The family's time takes the place of the drawn-sky note. It goes before the tone's "Looks to start from".
- **Mapping** (`story_llm_mapping.dart`, `_mapScene`), for the **first new scene on a place** in the script, per axis the family
  chose:
  - no word in the answer: the family's choice;
  - the same look (or its alias, `sunrise` and `dawn`): as written;
  - another look: a hint for the gateway's one repair. If it stays, the scene starts with the family's choice and
    the writer's look follows as a `LookStep` after the scene's first line, and it is counted in `needs`. Nothing is
    dropped;
  - a state before the first line (`foldedTime`) stays a step instead of becoming the start.

  Later scenes on that place, and scenes a change round returns (`old != null`), stay the writer's. So "make it
  sunny" in "Ask the AI" works as today.
- `LookEntry` gains `LookId? sameAs` (filled from the definitions' `aliasOf`), for the comparison.
- **Names.** One function decides what a figure is called in a story (`storyNames(request)`, new file
  `writing/domain/story_names.dart`), and everything that names a figure reads it: the play (`speakerNames`), the stager's
  place lines and figure list, "Everyone plays", the repairs, the playbill, the review and the own-line speakers. So the play
  and the staging never differ again. Per character, the first that holds:
  1. the own name in a stage set the family chose for the story (the first in their order that has one);
  2. the library's name, when the family picked a figure of the character or it stands on a chosen stage set;
  3. the own name in a stage set the app only offers from the library, when the character comes from there;
  4. the library's name.

  A figure added to the story from the library is thus called by its library name, unless its character has an own name on a
  chosen stage set. Two characters that end up with the same name are numbered, as today. The word check still reads both
  names of a figure (`familyTexts`).
- **Characters.** `FigureFacts.character`. `speakerNames` gives linked figures one name; `commissionOf` makes one
  `CommissionFigure` per character (the most active role, all tags, "can't speak" only if every figure has it, the
  first figure's text). The stager's list keeps every figure and says "the same character as f1: one role; where a
  place shows one of them, start with that one". An empty `start.figure` takes the figure standing on the place.
- **Checks.** "Everyone plays" (`required_cast.dart`) asks for and counts characters. Two roles for one character: a
  hint for the repair; if it stays, it plays as written and is counted. The cast of the chooser, the playbill and
  the own-line speakers name a character once.
- Without a choice, a link and an own name every request stays byte for byte as it is. The added text is at most
  120 characters a place and 60 a linked figure; `stage_budget_test.dart` holds.

### Rename a role

- `stories/script/domain/script_edits.dart`, after the pattern of `swapRoleFigure`:
  `EditResult renameRole(StoryScript script, RoleId role, String name, {bool inLines = false})` and
  `({int lines, int recorded}) linesNaming(StoryScript script, RoleId role)`.
  - New refusals `emptyName`, `nameTooLong` (`ScriptLimits.maxNameLength`). The same name is `Unchanged`.
  - `inLines` replaces the old name as a whole word, in the same case, in every spoken line, also inside a travel and a
    together group. A line that would get too long refuses the edit. Word ends are Unicode letters, so "Mia" in
    "Miau" stays. "Mias" stays as well, and the screen says that only the exact name is replaced.
- The story editor: the chosen role shows "Rename" beside "Swap figure"; a dialog with the name and, when lines hold
  the old one, the switch "Also in the spoken lines (3)". A recorded line keeps its recording; the dialog says how
  many recordings still say the old name. One undo step.
- It renames the role of this story in this language version only. Not the figure, not the title, not other stories.
  Captions and the editor's line list read `cast[].name`, so they follow. No format change.

### Seams the later story editor reuses (Step 2)

The tiles (`look_tiles.dart` takes and returns a `ScreenLook`, knows no stage set), `ShowStage.stillScreen`, the
"overwrite or copy" question, the character row, `renameRole` and the port `StoryEditing`. Opening the stage set
editor for one scene needs a start screen for `StageSetEditorScreen`; that belongs to Step 2.

## Decisions

| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Where the look lives | On the stage set's screen, two open axes | A stage set is the place; the story's own look stays in its script | owner, 2027-01-01 |
| 2 | "Let the story decide" | Null per axis, the default | Rain without a time must be possible | owner |
| 3 | A look and finished stories | They keep theirs; no question on saving | The mini plan: finished stories keep their weather | owner |
| 4 | The live look | The theater's still stage through `ShowStage` | A weather painter in `stories` would be a second renderer; `stories` may not use `theater` | repo |
| 5 | The link | An opaque value on the figure's row | A table of characters would hold nothing but ids and need tidying on every delete | owner (place), repo (shape) |
| 6 | One name | Written to all figures of a character by the library | A name per character in its own table would give unlinked figures two sources | owner |
| 7 | A name of its own in a stage set | `PlacedFigure.name` stays as an optional own name for the whole stage set; null follows the library | "ask if the name change should take effect everywhere or only in that stageset/scene" | owner, 2027-01-01 |
| 8 | The second figure in a scene | Left out of the show, marked in the editor | Painted still it would show the character twice | owner |
| 9 | Writer starts elsewhere | Repair hint, then the family's start and the writer's look as a step | Never narrow the family's choice, never drop the writer's | standing rules |
| 10 | When the name question comes | On "Save", once for all changed names | On leaving the field it would interrupt and ask about names that are discarded | this plan |
| 11 | A rename everywhere | Leaves other stage sets' own names | Never narrow a family's setting | standing rule |
| 12 | The name in a story | The chosen stage set's own name, then the library's, by one function | The play and the staging read different names today | owner's answer 1, repo |
| 13 | Later scenes in the same place | Free; the first one starts with the family's choice | "for now we can go with only the first scene" | owner, 2027-01-01 |
| 14 | Old data | The bumped versions reset or are rejected, as in figure roles; no migration | `CLAUDE.md`, until the public release | owner, 2026-12-30 |
| 15 | A role that enters a scene later | Plays its cast figure, as today; no story format change here | `EnterStep` has no figure. F1 adds it with plan B's bump | repo |
| 16 | ADR | One new ADR: "A character is a link between figures, with one name; a stage set may have its own"; amendments to ADR-0015 (the placed name is an optional own name, no longer a copy; a screen has a look), ADR-0028 (a look of the family's as a start) and ADR-0023 (`ShowStage` hands out a widget) | The link is data ownership and outlives this plan; the rest extends existing decisions | architecture check |

## Tasks

One branch `feat/stage-set-editor`, one PR. After every task: its check green, a line in "Execution notes
(nonbinding)" and a commit. Adjacent tests, fixtures, goldens, generated l10n, `*.g.dart`, `*.steps.dart` and schema dumps may be edited in
every task. Short paths are below `lib/features/`.

### T1 — Design: tiles, character row, notes (Fable)
- Behavior: a design sheet in the look of `docs/design-system.md`, phone and tablet, portrait and landscape: the
  button "Time and weather" and where it sits in the editor's tools, the tiles with drawn pictures for the 12 looks
  and "Let the story decide", a small sign of the look on the path strip's scenes, the character row and picker, the
  "which name stays" question, the name question on "Save" (one name, several names), the line "Only in this stage set", the waiting figure's mark and note, the story editor's rename dialog. The wording in
  English and German. The pictures are drawn by the app's own painter or icon set (`themes`), no new asset licence.
  Made-up drawings only; the sheet is not committed.
- Check: the sheet covers every state named in T5, T6 and T8, and the two name questions can't be mistaken for each other; the session checks it against the plan before use.
- Stop if: it needs a new component kind outside `docs/design-system.md` that changes other screens.

### T2 — The screen's look and the formats
- Depends on: figure roles merged.
- Behavior: "A screen's look"; `stories.sqlite` next version with a reset step like figure roles' (its stored screens
  are of the old version).
- Paths: `stories/stage_sets/domain/screen_look.dart` (new), `stage_set.dart`, `stage_set_changes.dart`,
  `data/stage_set_codec.dart`, `sample_stage_set_codec.dart`, `stories_database.dart`, `stage_sets_model.dart`,
  `stage_sets.dart`, `stories/stories_model.dart`, `stories/stories.dart`, `presentation/add_scene_dialog.dart` and its
  caller, `drift_schemas/stories/`, fixtures, tests.
- Check: `flutter test test/features/stories/stage_sets` → green, with: round trip; unknown well-formed id kept; malformed
  id and old version rejected; an old database opens empty and usable; a look change is a change for the editor and
  none for `changedScreens`; the recipe of a screen with a look equals the one without.

### T3 — The character link in `drawings`
- Depends on: figure roles merged. Independent of T2.
- Behavior: "The character link" without its widgets.
- Paths: `drawings/library/domain/figure.dart`, `figure_characters.dart` (new), `character_suggestions.dart` (new),
  `drawing_library.dart`, `data/drawings_database.dart` (next version, reset step), `data/drift_drawing_library.dart` and
  the row helpers, `presentation/library_providers.dart`, `library.dart`, `library_model.dart`,
  `drawings/drawings_model.dart`, `drawings/drawings.dart`, `drift_schemas/drawings/`, the in-memory fakes in `test/`, tests.
- Check: `flutter test test/features/drawings test/architecture` → green, with: link, link of two groups, unlink; one
  name on all after `rename`, `updateFigure`, a scan and an assessment; a family's name never replaced by the AI;
  deleting a figure, its picture and "Not a figure" leave the others usable; a rescan keeps the link; a plate refused;
  suggestions ignore case and plates.
- Stop if: a name write can't be brought to one helper without changing `DrawingLibrary`'s public behavior for unlinked figures.

### T4 — One name, one role
- Depends on: T2, T3.
- Behavior: "The name" without its widgets, and "One character, one role". The own name belongs to the same new
  `screens_json` version as T2's look.
- Paths: `stories/stage_sets/domain/known_figures.dart` (new), `stage_set_names.dart` (new: `changedNames`, `withOwnName`),
  `stage_set.dart`, `stage_set_changes.dart`, `stage_set_show.dart`, `stage_set_from_pictures_use_case.dart` (a draft without
  copied names; `save` with the renames for everywhere), `data/stage_set_codec.dart`, `data/backdrop_import.dart`,
  `data/ai/stage_set_input.dart`, `presentation/show_stage.dart`, `stage_sets_tab.dart`, `stage_set_page.dart`,
  `stage_set_path.dart`, `stories/library/data/stage_set_screen_resolver.dart`,
  `theater/performance/domain/stage_set_show.dart`, `theater/performance/presentation/` (`stage_set_play.dart`,
  `show_choice.dart`, `try_on_stage_screen.dart`, `theater_story_stage.dart`), the sample pack
  (`tool/sample_stories/`, `tool/test_pack/`, `assets/samples/**`, JSON only, rebuilt offline as figure roles describes), tests.
- Check: `flutter test test/features/stories test/features/theater/performance test/app tool/sample_stories` → green, with:
  two screens, two linked figures, one role and the second `Placement.figure`; two linked figures on one screen, one
  waiting; the same figure twice still two roles; seven figures of six characters all cast; a linked scenery left out of
  the background; an own name on one screen counts on all and for both linked figures; a placed figure stores no copied name; a
  library rename reaches a stage set without an own name and not one with it; `changedNames` for: changed, back to the
  library's, first name, added figure, emptied; a name change is none for `changedScreens`; without links the script equals today's golden; the sample figures keep their English and German names.
- Stop if: the offline rebuild changes an image file or needs a paid request.

### T5 — Time and weather in the editor and the shows
- Depends on: T1, T2, T4.
- Behavior: "The stage shows it at once" and "The shows".
- Paths: `stories/stage_sets/presentation/editor/look_tiles.dart` (new), `editor/editor_tools.dart`, `editor/editor_layout.dart`,
  `stage_set_editor_screen.dart`, `stage_set_canvas.dart`, `stage_set_path.dart`, `show_stage.dart`,
  `stories/library/presentation/story_stage.dart`, `theater/performance/presentation/theater_story_stage.dart`,
  `theater/performance/presentation/still_screen.dart` (new), `theater/performance/domain/stage_set_show.dart`,
  `lib/core/l10n/app_en.arb`, `app_de.arb`, the fakes of `StoryStage`, tests, `test/app/look_tiles_test.dart` (new).
- Check: `flutter test test/features/stories/stage_sets test/features/theater/performance test/app` → green: widget tests at
  phone and tablet, portrait and landscape, in both languages: choose, change, "Let the story decide", an unknown id,
  drag under a look, a failed paint; a figure's foot in the still screen within 2 % of the canvas's place; each
  scene's look in the play-through; no overflow with the longest German labels.
- Measure on the local Android tablet emulator, with the bench of plan
  [design-speed-check](m5-themes-design-15-design-speed-check.md): the editor without a look no slower than before; with
  rain chosen, the look back within 1 s after a drag.
- Stop if: the still stage can't meet that, or the places differ by more than 2 %. Then report the numbers and this
  fallback: the look shows in a picture of its own beside the tiles, not under the finger.

### T6 — The character row, its picker and the name field
- Depends on: T1, T3, T4.
- Behavior: the flow of "The character link", the note on a waiting figure, the role count by character, the name field
  with its line and "Use … here too", the question on "Save", the line "Also called …".
- Paths: `drawings/library/presentation/character_link.dart` (new), `drawings/library/library.dart`, `drawings/drawings.dart`,
  `drawings/library_tabs/presentation/figure_sheet.dart`, `figures_tab.dart`,
  `stories/stage_sets/presentation/editor/figure_panel.dart`, `editor/editor_dialogs.dart`, `stage_set_editor_screen.dart`, both `.arb` files, tests.
- Check: `flutter test test/features/drawings test/features/stories/stage_sets` → green at the four sizes in both languages: link
  by suggestion, link by hand, two names, no name, unlink, a waiting figure; one changed name saved only here, and everywhere;
  three changed names in one question; the question closed (nothing saved, the draft kept); saved on the way out; back to the
  library's name without a question; the name question before "overwrite or copy", with the copy and the original right; discard
  keeps the old name; a failed rename; no question on the figure's page.

### T7 — The writer (Fable)
- Depends on: T2, T3, T4.
- Behavior: "The writer". The exact words are this task's; the play's card deck is not touched.
- Paths: `stories/writing/domain/` (`story_names.dart` (new), `story_request.dart`, `story_request_text.dart`, `play_commission_source.dart`, `required_cast.dart`,
  `library_candidates.dart`), `stories/writing/data/story_material.dart`, `stories/writing/data/llm/` (`story_llm_mapping.dart`, `staging_mapping.dart`,
  `story_llm_instructions.dart`), `stories/script/domain/look_vocabulary.dart`, `theater/looks/presentation/theater_look_vocabulary.dart`,
  `stories/maker/presentation/` and `stories/one_tap/presentation/` where a cast is listed by name, tests and request goldens.
- Check: `flutter test test/features/stories test/eval` → green, with: the goldens without a choice, a link and an own name unchanged; each
  mapping case; a change round left alone; one name for two linked figures; the own name in the commission, the play sheet, the place line,
  the figure list and the playbill alike; two chosen stage sets with different own names; a figure added from the library; an
  offered stage set's own name; "Everyone plays" met by either figure; the
  stage budget test.
- Note: `stories/writing` is past its size mark already; record the count with the named cut (`translation`).
- Stop if: the request can't stay within its budget without cutting other material.

### T8 — Rename a role in a finished story
- Depends on: T1.
- Behavior: "Rename a role".
- Paths: `stories/script/domain/script_edits.dart`, `stories/script/script.dart`, `stories/stories.dart`,
  `lib/features/editor/presentation/story_editor_controller.dart`, `story_editor_screen.dart`, `rename_role_dialog.dart` (new), both
  `.arb` files, tests.
- Check: `flutter test test/features/stories/script test/features/editor` → green: refusals, whole words with umlauts, a line in a
  travel and in a together group, recorded lines counted and kept, one undo; the dialog at the four sizes in both languages.

### T9 — Live check with the writer (Fable, up to 0.30 USD)
- Depends on: T7.
- Behavior: with the default writer, on the made-up drawings, every pair on the same inputs, shown with their inputs
  (the checklist on `docs/evaluations/story-quality.md` comes first):
  - 6 pairs with and without a chosen time and weather, two of them against the tone's own look and one with a wish that
    asks for a change ("until it gets dark");
  - 6 pairs with and without a link between two figures in two places; in two of them the character has an own name in the
    stage set, other than the library's.

  About 24 stories at about 0.01 USD each (the shipped writer's measured price). Each run starts through
  `test/eval/story_quality/ledger.dart` with its own line `stage-set-editor` of 0.30 in `budget.json`.
- Bar: every story valid; in all 6 the first scene on the place starts as chosen, in at least 5 without the mapping's
  help; the wished change happens; in at least 5 of 6 linked stories one role plays the character, and no story shows it
  twice; the own name is used in both stories that have one, and the library's never beside it; the reader finds no story worse for it.
- Paths: `test/eval/story_quality/`, `docs/evaluations/story-quality.md`.
- Stop if: the bar is missed after two rounds of wording, or the budget is used up. T1 to T8 don't merge before the owner saw
  the numbers.

### T10 — Device tests
- Depends on: T5, T6, T7, T8.
- Behavior: `integration_test/stage_set_look_test.dart` (new: choose rain and night, see it, play through, save, reopen),
  `integration_test/characters_test.dart` (new: link two figures of two pictures, rename only in this stage set, play through
  as one role with that name, check the figure's page still says the old one, rename everywhere, write a story with the fake
  author), and the rename in `integration_test/manual_adjustment_test.dart`.
- Check: these files and `stage_sets_from_image_test.dart`, `stage_set_drafts_test.dart`, `make_story_test.dart` and
  `stage_preview_test.dart` on a local Android phone and tablet emulator, results in the PR. `integration_test/` changes, so CI
  runs them too. No native change: iOS is left to the nightly run.

### T11 — Documentation
- Depends on: T2 to T10.
- Behavior: `document-with-okf` as an impact check, and:
  - the new ADR (next free number) and the amendments of Decision 16, `docs/architecture/adr/index.md`;
  - `docs/modules/drawings.md` (the character link, with a small diagram of figure, character and role),
    `stories.md` (screens format, `KnownFigures`, own names and the question, `storyNames`, casting, the place's start, `renameRole`), `theater.md` (looks per screen,
    `stillScreen`), `editor.md`; `docs/glossary.md` (character, role);
  - `docs/architecture/architecture.md` only where it names `ShowStage` or the figure's data;
  - `docs/effects-catalog.md`: no new effect; where a scene's time and weather come from, if it says so;
  - `TASKS.md` (the line and its four items ticked, F1 to F3 added), `docs/log.md`, the plan's line in `docs/plans/index.md`.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → conformant, no new warning.

### T12 — Delivery
- Depends on: T11.
- Behavior: `CLAUDE.md`'s pipeline for a plan: all gates, `/code-review` at medium effort with confirmed findings fixed, the PR
  from `pr-summary` with head-commit links, CI green, a merge commit, the `Done` line.
- Pending manual acceptance, listed in the PR: the owner's device check (a rainy night on a phone and a tablet; the
  princess of two pictures in one story; renaming a role).

## Follow-ups

- **F1.** `EnterStep` gets an optional `figure`, so a role that walks in later can do so as the figure of that place.
  Recommended for plan B part 2, which bumps the story format anyway (also for its new steps `show` and `appear`).
- **F2.** The next cut when `stories/stage_sets` passes its mark (11,000 lines; 10,629 at the baseline, and this plan adds
  about 700): the editor (`stage_set_editor_screen.dart`, `editor/`, the canvas and the path strip) becomes a part of its
  own, `stage_set_editor → stage_sets, script`. Step 2 opens it from a second place, which is the right moment.
- **F3.** Step 2, the story editor as an overview, with the owner's idea of several scenes, each a stage set of its own with its
  own setting (`TASKS.md`, "Improve the story editor").

## Rollout and risks

- **Old data:** both databases start empty once more on a device that has data, as with figure roles: clear the app's storage
  once. If no device gets a build between the two plans, this happens once in all. No family is affected before the beta.
- **The still stage is slow on a weak tablet.** Measured in T5, with a stop and a fallback.
- **The writer sticks to the family's weather all story long.** The place line says the story may change it; T9 has a case for it.
- **A wrong link** (twins joined) is undone with "No longer the same character"; the name stays on both.
- **A name differs between stage sets and the family wonders why.** The line under the field says where the name counts and what
  the character is called elsewhere.
- **Two questions in a row on "Save"** (the name, then "overwrite or copy"). Rarer than today: a name or weather alone no longer
  raises the second one.
- **A new reader takes `PlacedFigure.name` directly** and shows nothing where the name is null. The field's comment names
  `nameOn`, and T4 greps for other readers.
- **Merge conflicts** with own-lines-speakers in `play_commission_source.dart`, `story_request_text.dart` and the maker: the
  second one rebases.

## Verification

- Local gates: everything in `CLAUDE.md`, "Build & test", among them `dart run build_runner build` without a diff,
  `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, and the web stage's
  own checks (`webplayer/webstage`).
- CI: `checks` and `platform` green, with the Android phone and tablet tests.
- Evidence beyond mocks: T5's measurement, T9's live numbers, T10 on emulators.

## Authority

- Edits to the paths named in the tasks, adjacent tests, fixtures, schemas, goldens and generated files, and the local checks.
- Agreed extensions, with this plan's approval:
  - the version bumps of the table and the changed interfaces: `ShowStage`, `Figure.character`, `FigureCharacters`, `KnownFigures`,
    `PlacedFigure.name` as an optional own name, `LookEntry.sameAs`;
  - live AI requests with the evaluation key in T9, up to 0.30 USD, text only, made-up drawings only;
  - VCS: the branch `feat/stage-set-editor`, commits, pushes, one PR and its merge by the pipeline's rules.
- Not authorized: a story format change, a new dependency, a new module or part dependency, raising a size mark, more money. Each is
  a stop for the owner.
- Blocking questions: none.

## Architecture check

`isaqb-software-architect`, planning mode, on this revision:
- **A1, ownership:** the link and the name belong to `drawings`, the look to the stage set, a role's name to the script. Each
  has one owner. The placed name was a copy that went stale. It is now an override the stage set owns, with one reader
  (`nameOn`) and, for a story, one function above it (`storyNames`).
- **A2, interfaces:** `FigureCharacters` is narrow and hides the "one name" rule; `stories` never writes figure rows. `CharacterId`
  stays opaque outside `drawings`. `KnownFigures` replaces a callback and would otherwise have become three.
- **A3, the port that hands out a widget:** accepted with the precedent `StageDress`. Kept to one method on `ShowStage`, whose
  implementation is already wired, instead of a new port.
- **A4, deletion:** links that need tidying on every delete path would be missed by the next one. Hence "one figure left is just a
  figure".
- **A5, size:** `stage_sets` is near its mark; the named cut is F2. No dependency or cycle appears.

## Review

- Revision 1 (2027-01-01): self-review (stranger test) done; submitted with two questions.
- Revision 2 (2027-01-01): the owner's two answers worked in; approved with them. The baseline moved to `9ca3eaaa`: since
  revision 1 only `theater/lighting` and the stage's effect player were split (PR #331), and no path named here changed.

## Execution notes (nonbinding)
