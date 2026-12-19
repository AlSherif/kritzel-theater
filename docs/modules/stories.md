---
type: Module
title: stories
description: Writes, edits, keeps, shares and plays the family's stories and keeps their stage sets; owns the Story model with its metadata, the persisted story formats and stage sets.
tags: [module, supporting, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T06:00:00Z }
---

# stories
**Responsibility:** writes, edits, keeps, shares and plays the family's stories, and keeps the stage sets they play in. Owns `Story`: metadata for every kind (title, dates, language, cast figures, tags for search) plus a sealed `StoryContent`, in v1 only `ScriptedStory` ([ADR-0003](../architecture/adr/0003-story-model-first.md)); owns stage sets ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)).
**Owns data:** `stories.sqlite` (drift, schema v3 since plan story-store: stage sets, their tags, their flat images' index and the AI's descriptions of them; the stories in the storage format with what each uses) and `<app documents>/stories/` (the stage sets' flat images under `flats/`; later attachments such as recorded lines) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/stories/stories.dart`: the Story model `Story`, `StoryId`, `StoryContent`, `ScriptedStory` (now); `StageSetId`; `TryOnStageScreen` with its `ShowChoice` (`PaperShow`, `ImageShow`, `StageSetShow`; opened by the app shell and the library); the library's tab bodies `StageSetsTab` (with a `TryStageSet` callback) and `StoriesTab` (the stored stories: list, play, delete), hosted by the shell's `LibraryHomeScreen`; "where is this used" for the composition root (`storiesResourceUsageProvider`, `storiesUsageOverrides`; [Story store](#story-store)); story screens (new story, edit) later in M4. The storage codecs and the database in the parts' `data/` are private.
**Depends on:** `story_script` (script model, validation), `resources` (the family's tag rules), `drawings` (figures through the narrow `FigureCatalog` port (`figureCatalogProvider`; ADR-0018), sprites, background plates and the chosen plate's delete (`BackgroundPlates`), `FlatImages`, `ContactSheets`, the `BackdropHandover`, the shared library widgets, the AI scan's descriptions and tag categories, `AiTagChips`; `.story` import/export later), `theater` (play), `ai_access` (only from the adapters of its AI ports: `StageSetAnalyzer` now, `ScriptAuthor` in M4); on-device speech-to-text and the share sheet.
**Invariants:** loading checks the format only; script rules are checked at save (the store validates before it writes) and at play (`ValidScript`), so a story saved under older limits still loads and can be repaired; a story of a newer format is listed but never overwritten; a stored story plays with the voices of its own language ([ADR-0006](../architecture/adr/0006-story-storage-format.md)); the storage format is versioned and every older version has a migration; the family's own lines are kept word for word and the LLM only adds staging (Q10); a failed generation gets one repair round-trip, then a clear error. Stage sets: the parts' `domain/` use only `story_script` and `resources` types (`FigureRef`, `Fill`, the tag rules), never `drawings` types; a placed figure starts with its figure's default role, read in `presentation/`, and placed from the chooser at its start size; the stage set analysis never overwrites a value the family set; a stored description a newer app version wrote is never replaced (analysis, edit and undo throw a `StateError` and write nothing; the describe dialog asks `canStoreDescription` before it sends, so nothing is paid for, and shows "That didn't work" without "try again", `StageSetAnalysisProblem.notStored`; architecture review A8), while a broken one may be; a stored flat image is used only while its recipe is unchanged; a fixed figure never moves on stage.
**Internal layout:** two parts so far, each a folder `lib/features/stories/<part>/` with `domain/`, `data/` and `presentation/` as it needs and an entry `<part>/<part>.dart` ([Structure (level 2)](#structure-level-2) has the allowed dependencies and the table owners).
- `stage_sets/`: `domain/` the stage set model (`stage_set.dart`), the `StageSetLibrary` port with `FlatId` and `FlatSlot` (`stage_set_library.dart`), flat recipes and `StageSetFlats` with the `FlatPainter` port (`stage_set_flats.dart`), `PlateTidier` with the `PlateStore` port (`stage_set_plates.dart`), the play-through of a stage set (`stage_set_show.dart`: `stageSetCasting`, `buildStageSetShow`), start sizes (`start_size.dart`: `StartSize`, `startSizeOf`, `startScale`, `placedStartScale`), the draft rules (`stage_set_drafts.dart`: `DraftHint`, `draftHintOf`, `draftRun`, `draftTitleAndSetting`), the stage set analysis (`stage_set_analysis.dart`: `StageSetAnalyzer` port, `StageSetAnalysis`, `StageSetDescription`, `applyStageSetAnalysis`, `undoStageSetField`, `redoStageSetField`), `buildPreviewScript` (`stage_preview.dart`); `data/` `StoriesDatabase` (drift, generated `stories_database.g.dart` and `stories_database.steps.dart`, schema dump in `drift_schemas/stories/`; exported to other parts' `data/` only by `stage_sets_data.dart`), `stage_set_codec.dart` (screens JSON, version 1), `DriftStageSetLibrary`, `LibraryFlatPainter` (on `FlatImages`), `LibraryPlateStore` (on `FigureCatalog` and `BackgroundPlates`), `BackdropImport` (the handover), `stage_set_description_codec.dart`, `ai/` (`OpenRouterStageSetAnalyzer`, which lays the scenes out with `drawings`' `ContactSheets`, `stage_set_request.dart` with its schema from `ai_access`' `PortableSchema`, its stored field limits and its parser on `AnswerReader` and `TagSet.fromAnswer`, `stage_set_input.dart`); `presentation/` the providers (`stage_sets_providers.dart`: `storiesDatabaseProvider` (the one shared database), `stageSetLibraryProvider`, `stageSetUsageProvider` (no users until wired), `stageSetFlatsProvider`, `plateTidierProvider`, `stageSetAnalyzerProvider`, `stageSetAnalysisInputProvider`), `StageSetsTab`, `StageSetEditorScreen` with `StageSetCanvas` and the path strip and way sheet (`stage_set_path.dart`), `playStageSet` and `openShow` (`stage_set_play.dart`), `StageSetFromImageScreen` (with `takenOutFigures`), `makeStageSetFromImages`, `makeStageSetDrafts` and `draftHints` (`stage_set_from_images.dart`), `describeStageSetWithAi` (`stage_set_ai.dart`), `TryOnStageScreen`, `resolveBackdrop`, `StageTheaterImages`.
- `library/`: `domain/` `Story`, `StoryContent`, `ScriptedStory`, `StoryId` (`story.dart`), screen resolution (`screen_resolution.dart`: `ScreenResolver`, `ResolvedScreen`, `resolveScreens`, `PlayableScript`), the `StoryLibrary` port with `StorySummary`, `StoryNotSaved`, `StoryUnreadable` (`story_library.dart`), `storyUses` (`story_uses.dart`), `storyVoiceLanguage` (`story_language.dart`); `data/` the story storage codec (`story_storage_codec.dart`) with its JSON Schemas (`schema/story.v1.schema.json`, `story.v2.schema.json`), the `StageSetScreenResolver` (`stage_set_screen_resolver.dart`), `DriftStoryLibrary` on the part's drift accessor `StoryStoreAccess`, `StoriesResourceUsage`; `presentation/` `StoriesTab`, `playStoredStory` (`story_play.dart`), the providers (`story_providers.dart`: `storyLibraryProvider`, `storiesResourceUsageProvider`, `storiesUsageOverrides`).
- Later parts: `writing` (the `ScriptAuthor` port, the LLM format, prompt and review screens, the change round) and `sharing` (the `.story` export and import with the snapshot), created by their first file.

## Structure (level 2)
Refines the `stories` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
`stories` is one module with one database (`stories.sqlite`) and one public entry (`stories.dart`), split into
**parts** ([ADR-0018](../architecture/adr/0018-parts-of-stories.md) and its amendment, plan
[stories-parts](../plans/m4-story-foundations-2-stories-parts.md), 2026-12-19), as `drawings` is. Each part is a folder
`lib/features/stories/<part>/` with its own `domain/` (pure), `data/` (private to the part) and `presentation/` as it
needs, and an entry `<part>/<part>.dart` (exports with `show`, never `data/`) that the other parts use. `stage_sets`
also has a data entry, `stage_sets/stage_sets_data.dart`, exporting the database to the other parts' `data/` only.
`stories.dart` exports from the parts' files directly.

`python3 scripts/check_boundaries.py` enforces the parts (config `parts.stories` in `architecture-rules.json`: the full
map, `writing` and `sharing` included before their folders exist): a part imports another only through its entry and
only along the arrows below, no cycles, no file outside a part; it also compares this diagram with the code.

```mermaid
%% arch:level-2 stories
flowchart LR
  subgraph stories_["stories (level-1 block; public entry stories.dart)"]
    library["library<br/>Story model, storage codec and JSON Schema<br/>story store, story_uses, StoriesResourceUsage<br/>StoriesTab, play in the story's language"]
    stage_sets["stage_sets<br/>StageSet model, StageSetLibrary: drift_stage_set_library, stories_database<br/>flats, plates, show, drafts, start size, analysis + ai/<br/>editor, tab, from an image, try on stage, play"]
    writing["writing (later)<br/>ScriptAuthor, LLM format, prompt and review"]
    sharing["sharing (later)<br/>.story export and import"]
  end
  library -- "screens to resolve, stage sets' uses, shared database" --> stage_sets
  writing -.-> library
  writing -.-> stage_sets
  sharing -.-> library
  sharing -.-> stage_sets
  stage_sets -- "FigureCatalog, plates, flat images" --> drawings[["drawings"]]
```
Dashed: parts that don't exist yet, with their allowed dependencies.

**Tables of `stories.sqlite` and their owners** (one database, declared in `stage_sets/data/stories_database.dart`;
only the owning part's store queries a table, checked in review since the checker can't see it):

| Table | Owner | Since |
| --- | --- | --- |
| `stage_sets` | `stage_sets` | schema v1 (ADR-0015) |
| `stage_set_tags` | `stage_sets` | schema v1 |
| `stage_set_flats` | `stage_sets` | schema v1 |
| `stage_set_descriptions` | `stage_sets` | schema v2 (plan stage-set-drafts) |
| `stories` | `library` | schema v3 (plan story-store), through `library`'s drift accessor `StoryStoreAccess` |
| `story_uses` | `library` | schema v3 (plan story-store), the same accessor |

## Story model
`Story` (`library/domain/story.dart`) holds id, title, language (BCP 47), `createdAt`/`updatedAt` (UTC once stored), tags,
`sources` (the drawings it came from, `DrawingRef`s, for the story card), `origin` (`ResourceOrigin`: made here,
imported or a demo) and a sealed `StoryContent`. v1 has one kind, `ScriptedStory`, holding a raw `StoryScript` (not a `ValidScript`, see
ADR-0006). `Story.figures` is derived from the content: cast figures in cast order, then per scene the placements'
own figures, the transformations' figures and the canvas items of its backdrop and of its travel tile, each figure
once.

## Storage format v2
Codec: `library/data/story_storage_codec.dart` (`encodeStory`, `decodeStory`, `StoryFormatException`,
`storyFormatVersion = 2`). Schemas:
[`story.v2.schema.json`](../../lib/features/stories/library/data/schema/story.v2.schema.json) (current) and
[`story.v1.schema.json`](../../lib/features/stories/library/data/schema/story.v1.schema.json) (kept); fixtures in
`test/fixtures/stories/v1/` and `v2/` (good and bad). Rules ([ADR-0006](../architecture/adr/0006-story-storage-format.md),
[ADR-0022](../architecture/adr/0022-story-script-format-v2.md)):
- Envelope `{"format": "kritzel-theater.story", "version": 2, "story": {…}}`; the story has `id`, `title`,
  `language`, `createdAt`, `updatedAt`, `tags`, `sources`, `origin` (`"madeHere" | "imported" | "demo"`), `content`
  (`{"type": "scripted", "script": {"cast", "scenes", "mood", "style"}}`).
- Every key is written and required, nullable ones as `null` (`scene.travel`, `scene.stageWish`, `placement.figure`,
  `say.recording`, an effect's optional fields); unknown keys are rejected; no defaults are filled in on read.
- Durations are integer milliseconds (`durationMs`), counts integers, colors `#AARRGGBB`, dates ISO 8601 UTC ending in
  `Z`, sides `"left" | "right"`, directions `"left" | "right" | "up" | "down"`, facing `"left" | "right" |
  "asDrawn"`; sealed types carry a `"type"` discriminator (speaker: `{"type": "narrator"}` or `{"type": "role",
  "role"}`; backdrops `image`, `canvas`, `screen`; steps include `figureEffect`, `transform`, `stageEffect`,
  `stageEffectEnd`).
- Decoding is structural: shape and types only. Errors are `StoryFormatException` with a problem kind (`notAStory`,
  `newerVersion`, `invalid`) and the JSON path of the first offending value; messages never contain story text.
- **Migration v1 → v2** (on a copy, before the current mapping): `sources: []`, `origin: "madeHere"`,
  `mood: "cheerful"`, `style: "paper"`, scenes `stageWish: null`, placements `scale: 1.0` and `figure: null`,
  travels `travellers` = the scene's placed roles (v1's "roles keep their places"). A v1 document holding something
  only v2 knows (a v2 key, step or backdrop type, `up`, `down`, `asDrawn`) is rejected at its path. Every v1 fixture
  migrates to its v2 counterpart (tested).
- **Screens:** a scene on a stage set screen stores `{"type": "screen", "screen": "<stageSetId>/<screenId>"}`
  (`screenRefOf`/`screenOfRef` in `stage_sets`). Before validating and playing, `resolveScreens` turns each screen into
  the screen's current flat image (asked once per screen through the `ScreenResolver`; the `StageSetScreenResolver`
  reads the stage set, its stored flat image (painted again when its recipe changed) and the palette: a paper fill's
  colour or gradient, a plate's drawing's measured colours). An unresolvable screen or a failing lookup plays paper.
  The resolved script is a play-time copy with its palettes for `StageTheaterImages`; it is never stored. The
  Stories tab's play (`playStoredStory`) is its first caller.

```mermaid
flowchart LR
  json[("storage JSON v1 / v2")] -->|decodeStory, v1 migrated| codec["stories/library/data story_storage_codec"]
  codec -->|encodeStory, v2| json
  schema["story.v2.schema.json (+ v1)"] -. documents, checked in tests .- json
  codec --> story["Story + ScriptedStory (stories/library/domain)"]
  story --> script["StoryScript (story_script)"]
  script -->|resolveScreens, play-time copy| playable["script + palettes"]
  playable -->|"validateScript, at save and play"| valid["ValidScript"]
  valid --> theater["theater"]
```

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).

## Story store
Plan [story-store](../plans/m4-story-foundations-5-story-store.md) (2026-12-19). `StoryLibrary`
(`library/domain/story_library.dart`), stored by `DriftStoryLibrary` in two tables of `stories.sqlite` (schema v3,
migration v2 → v3 adds them; dump `drift_schemas/stories/drift_schema_v3.json`):
- `stories`: id, title, language, `created_at`, `updated_at` (copies for the list), `document_json` (the whole story in
  the storage format) and `format_version`.
- `story_uses`: story id, kind (a `ResourceKind` name) and ref, one row per resource the story uses (`storyUses`:
  figures, the drawings of image backdrops and travel tiles and the sources, screens `<stageSetId>/<screenId>` with
  their stage sets, recordings); index `story_uses_by_ref` on kind and ref; gone with the story by cascade.
- `save(story)` checks the script with `validateScript` and refuses an invalid one (`StoryNotSaved` with the issues;
  a screen reference validates whatever it names, so the check needs no resolving and paints nothing), keeps a stored
  creation time, sets the update time, and writes the row and its uses in one transaction. It never overwrites a
  story of a newer format (`StoryUnreadable`). `story(id)` decodes (older formats migrated); a newer or damaged row
  throws `StoryUnreadable` and is listed with its `problem` by `stories()` (newest first). `delete`, `deleteAll`.
- `storiesDatabaseProvider` (in `stage_sets`) opens `stories.sqlite` once; both libraries use it and leave closing to
  it (two drift instances on one file would race the migration).

**Where used** ([ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md)): `StoriesResourceUsage`
(`library/data`) implements `resources`' `ResourceUsage`: the stage sets that show a figure or plate
(`StageSet.usedFigures`) first, then the stories from `story_uses`; `changes` follows both libraries. The composition
root wires it: `lib/main.dart` applies `usageOverrides()` (`lib/app/usage_wiring.dart`): `storiesUsageOverrides()`
points `stage_sets`' `stageSetUsageProvider` at `storiesResourceUsageProvider`, and `drawings`' `resourceUsageProvider`
gets the same. Unwired (tests), both answer "no users".

**Used stage sets** (ADR-0022, Decision 10): saving a stored stage set compares each stored screen with the edited one
(its encoded form; title, setting and tags don't count) and, when stories play a changed or dropped screen, asks
"Overwrite (N stories play the change)", "Save as a new copy" (a new name; the edited version becomes a new stage set
with new ids, the original and its description stay for the stories) or Cancel. Deleting a stage set (behind the
parent gate) or a screen (the editor's own confirmation) names the stories that play it; they play paper there.

**Stories tab:** cards with the first source picture (`DrawingThumbnail` of `drawings`, else paper), title, language
and date; tapping plays (`playStoredStory`: load, `resolveScreens`, `validateScript`, `TheaterScreen` with
`storyVoiceLanguage(story.language)`, so a German story speaks German in an English app; the theater's chrome follows
the app language); a story that can't be read or breaks a rule shows "This story can't be played"; deleting is behind
the parent gate. Without stories it says the story writer will make them. Stories come only from the developer
player's debug "Copy into my stories" (`tool/story_player_main.dart`) until the writer exists.

## Stage sets
A *stage set* ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md), plan
[stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md)) is what the family builds and keeps to play stories
in: an optional title (typed up to 40 code points; up to 1,000 when it comes from the AI, nothing is cut), a setting
text (typed up to 500, stored up to 1,000; given to the story writer in M4), tags (the family's tag
rules of `resources`, the same as for figures) and 1–6 screens. A *screen* has a base, the paper fill
(`PaperScreenBase`, a `story_script` `Fill`) or a background plate (`PlateScreenBase` with its `FigureRef`), up to 24
placed figures back to front, and from the second screen on the *way* in from the previous one (`ScreenWay`: a
direction and an optional repeating tile; see "Path of screens" below). A *placed figure* has a stable id, its library figure
(`FigureRef`), x (centre) and y (foot line) in 0..1, a scale, the wanted look, a stage role and "makes sounds", plus an
optional name (typed 40, stored up to 1,000 so an AI name stays whole) and description (200) that overrule the
figure's for this set. A figure placed from the editor's chooser starts at its *start size*: the height of its size
class (`StartSize`: tiny 0.12, small 0.22, medium 0.35, large 0.55, huge 0.8 of the stage height) over the base
figure height (`StageFrame.figureHeightShare`), clamped to its role's range; without a size class at 1.
- **Stage roles:** *fixed* (painted into the screen's flat image; with "makes sounds" a still live layer that speaks but
  never moves), *movable* (a live prop) and *actor* (live, makes sounds by default). Live and painted figures share
  the script's scale range 0.1–3.0 (`PlacedFigure.scaleRange`; live ones were clamped to 0.5–2.0 before format v2); `withRole` sets "makes sounds"
  to whether the new role is actor, and the switch can change it afterwards.
- **Defaults** (owner, 2026-12-11; plan [default-roles](../plans/m2.6-library-stage-sets-4-default-roles.md)): a newly
  placed figure starts with its figure's `DefaultRole` (fixed, movable, actor: the same three words, one to one) and
  its `makesSounds`, copied once; a background plate is fixed and silent. Changing a figure's default role later
  changes no stage set; the stage set's role is the only one a story uses. `startingRole` in the editor reads them
  through the drawings barrel.
- **Storage** (`stories.sqlite` v2; v1 → v2 only adds `stage_set_descriptions`): `stage_sets` (id, title, setting, `screens_json` with its `screens_version`,
  times), `stage_set_tags`, and `stage_set_flats` (one row per stage set, screen and slot (`screen` or `tile-<i>`):
  the canonical recipe JSON and the flat image's file `flats/<id>.jpg`). The screens JSON (`stage_set_codec.dart`,
  version 1; ways in all four directions since format v2) writes every key, rejects unknown ones and unknown versions
  with a `FormatException`. Saving is an upsert
  that keeps `createdAt`, sets `updatedAt`, replaces the tags and deletes the flat images of screens that are gone;
  deleting a stage set deletes its tags, flat rows and files, and its description.
- **The AI's description** (plan [stage-set-drafts](../plans/m3-ai-scan-6-stage-set-drafts.md), ADR-0017 amendment
  "stage sets"): "Let the AI describe this stage set" in a stage set's sheet and in the editor (there only without
  unsaved changes) sends one request on the `vision` slot through the `StageSetAnalyzer` port: one contact sheet of
  the scenes, each painted with all its placed figures (`FlatPainter`), numbered, 1/2/3 columns, long side 1,536 px (`drawings`' `ContactSheets`, `contactSheetsProvider`: OpenCV stays in
  `drawings`, architecture review A4);
  and the scene count, the ways and per placed figure its name, stage role and the scan's what, description and tags
  (under 16,000 characters). The answer (description, tags in the drawing-level categories, title, setting) is kept
  whole and stored in `stage_set_descriptions` (one row per stage set: `description_json` with the summary,
  the tags and the whole analysis, version 2 since plan script-format-change: tags as a `TagSet` written
  `{"words": {category: [...]}, "extra": {...}}`; version 1's `category:word` list is read and rewritten as v2 on the
  next store, review A10; `family_edited`; `analysed_at`; `model`; `applied_json` with each changed field's
  value before and after). Applying (`applyStageSetAnalysis`, one transaction with the title and setting): the title
  and setting where empty or still the previous analysis's value and not the family's, the description and tags
  unless the family set them. The editor shows title, setting, description and the AI's tags as `FieldRow`s
  (`lib/core/widgets/field_row.dart`) with an undo while a field holds the AI's value; an undo or an edit is written at
  once and marked as the family's. After an undo the row shows a redo while the field holds the value from before the
  AI and that differs from the AI's (`StoredStageSetDescription.canRedo`/`redone`, `redoStageSetField`,
  `StageSetLibrary.redoAnalysis`; the same pure rule as the drawings' fields, plan
  [exploration-fixes](../plans/m4-single-exploration-fixes.md), U21): it writes the AI's value as the family's, and
  while the editor stays open its undo shows again (`afterRedo`), so undo and redo take turns; a hand edit ends both. A described stage set's card shows a small mark; the question before sending shows
  the send notice and, for one described before, when. The family's own tags (`stage_set_tags`) are never touched.
- **Flat images** (`StageSetFlats`): a screen's recipe is its base and its fixed silent figures in list order;
  `flatOf(set, screen)` returns the stored flat image while its key is unchanged, otherwise paints one through
  the `FlatPainter` port (`LibraryFlatPainter` on `FlatImages` of `drawings`) and stores it; concurrent requests for
  the same key share one run. The key is the recipe JSON plus the painter's *stamp* of it (`FlatImages.stamp`: per
  figure and plate whether it exists, its orientation and an FNV-1a hash of its image), so a deleted or re-cut figure
  or a refreshed automatic plate paints a new flat image. Names, tags, the setting and the live figures change none.
  A flat image is stored only while its stage set still has that screen. `previewFlat`
  paints a screen with extra live figures painted in, without storing it. A way's plate tile has its own flat image
  in slot `tile-0` of the screen the way leads into (`tileFlatOf`; recipe `tileRecipe`: the plate, no figures;
  `previewTile` paints it unstored); a paper tile needs none.
- **On stage** (`stage_set_show.dart`, plan [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md)):
  a stage set plays *through*, one scene per screen (see "Path of screens"). The cast (`stageSetCasting`) is the live
  figures over all screens as roles: the k-th live placement of a library figure on a screen plays that figure's k-th
  role, so the same figure on two screens is one cast member that glides across the pan. Roles are ordered actors,
  fixed figures that make sounds, movable figures, each by first appearance; at most six
  (`ScriptLimits.maxCharacters`) including figures the family adds; the roles that don't fit are painted into a
  preview flat image of each screen they stand on (`StageSetCasting.stillOn`). A fixed silent placement is painted
  into its screen's flat image even where the same figure is live elsewhere. Live figures stand at their places
  (`ShowFigure.moves` false for fixed figures, so they say their line but never exit).
  `StageTheaterImages` (the theater's `TheaterImages`) looks a `DrawingRef` up in the stage set flat images first,
  then in the preview images, then as a drawing. `playStageSet` (`stage_sets/presentation/stage_set_play.dart`) paints or looks
  up the images (`stageSetShowImages`: stored flats for a saved set, unstored previews for the editor's draft or a
  screen with roles over the limit), builds, validates and opens the theater.
- **Handover** (`BackdropImport`, started by `stageSetLibraryProvider` without waiting): every saved backdrop
  `drawings` still has (`BackdropHandover.pending`) becomes a stage set with the same id, name and tags and one screen:
  a paper fill, or the automatic plate of its drawing (made by `BackgroundPlates.refresh` if missing) with the kept
  figures as fixed placed figures behind its items (paper if the plate can't be made, also on an error); items keep their ids and take their figure's default role
  and "makes sounds" one to one, at most 24. Then `finish` deletes the
  backdrop in `drawings`. Idempotent (an upsert), stoppable, one at a time; a failure is retried at the next start.
- **Library tab** (`StageSetsTab`, kept alive, loading again on changes of both libraries): "New stage set", then the
  stage sets with their first screen's live look (base and every placed figure), an "N screens" badge
  (`ScreenCountBadge`, also in "try on stage") when there are several, and title; "All | By drawing | By tag" (*by drawing*: the drawing
  of a screen's plate, paper sets under "Empty paper"). A tap opens the action sheet: tags, "Try on stage", "Play
  through" (several screens), "Edit", "Duplicate and edit", "Rename", "Delete" (behind the parent gate).
- **Editor** (`StageSetEditorScreen`): the path of screens (`StageSetPath`, see below) and a 16:9 canvas of the
  current screen (`StageSetCanvas`, live figures marked) with drag, pinch and tap to select; the selected figure's panel (to front, to back, remove, stage role, makes sounds, name,
  description, its figure's tags), the set's title, setting and tags, the base (paper presets, or any figure as a
  background, plates first, filtered by default role: `BackgroundFigures` in `stage_sets/presentation/background_figures.dart`,
  shared with the "Add scene" dialog), and the figure picker (filter by drawing: each chip shows
  the drawing's title, else its day from `drawingChipLabels`, with a 48 px thumbnail; drawings without figures are left
  out (exploration U27); or by tag). Opened after "Check the results" of a stage set description
  (`showDescription: true`), the editor scrolls to the described fields (exploration U22). The panel's order (usability review U11): notes; the arrange buttons
  and the selected figure's settings (once the scene has figures); "Add figures"; the background; the scene's move and
  delete buttons; title and setting. Adding a figure selects it and scrolls the panel to its settings. Actors stay
  allowed as backgrounds (owner, 2026-12-14); the role filter hides them. Notes for a missing figure or plate (they are dropped on save) and
  a hint when more than six distinct figures are live over all screens. "Play through" (app bar) plays the unsaved
  draft. Leaving with unsaved changes (back, system back; a new set from an image always counts as changed) asks
  "Save", "Discard" or "Cancel" (`askToLeave` in `lib/core/widgets/leave_dialog.dart`, shared with the figure review).
  "Save" stores the set and paints its flat images (every screen's, and the plate tiles'); the editor pops with
  the saved `StageSet` (keeping the tags stored meanwhile, e.g. from the tab's sheet). A copy gets a new id and new
  placed-figure ids. A stored stage set whose screens can't be read (a newer version) is left out of the lists.
- **Drafts from the AI scan** (`makeStageSetDrafts`, plan
  [stage-set-drafts](../plans/m3-ai-scan-6-stage-set-drafts.md)): the last page of "Check the AI's results" (wired by
  the app through `drawings`' `MakeStageSetDrafts` callback) makes a stage set from the pictures shown. `draftHints`
  reads per analysed picture the figures whose default role isn't fixed (preselected as taken out in the chooser below,
  with a hint that the AI chose them) and the applied stage set title and setting (the first picture's that has them);
  with "One stage set per photo" each picture's plate is made at once and one stage set per picture is saved with its
  own title and setting (a snackbar says how many), without opening the editor. The flow runs on top of the pager's
  last page, so discarding or saving comes back to it (plan [exploration-fixes](../plans/m4-single-exploration-fixes.md),
  U28).
- **From an image** (`StageSetFromImageScreen`, plans
  [stage-set-from-image](../plans/m2.6-library-stage-sets-5-stage-set-from-image.md) and
  [add-scene-dialog](../plans/m2.6-single-add-scene-dialog.md)): the Images tab's "Make a stage set" (one image) or
  its selection mode (several images, up to six, in tap order; both wired by `LibraryHomeScreen` through
  `MakeStageSet`) start `makeStageSetFromImages` (`stage_sets/presentation/stage_set_from_images.dart`), which opens the screen
  once per image ("Image 2 of 3" under the title). The screen opens the drawing in the `DrawingFigureChooser` of `drawings`, every cut-out
  outlined and numbered; a tap takes a part out (hatched) or puts it back, "Take all out" and "Keep all" help. Nothing
  is taken out at first, and that is a valid choice: the whole image becomes the background. A preview shows the background with the taken-out parts painted out
  (`BackgroundPlates.preview`, 500 ms after the last change, only the newest result shown, a spinner meanwhile); phone
  portrait shows it below the chooser (preview and controls scroll within 55 % of the height at large text sizes),
  tablets and landscape side by side. "Next" makes the plate (`BackgroundPlates.makePlate`:
  a `ChosenRemoved` plate, empty if nothing is taken out; the automatic plate if every part is taken out) and pops a
  `PlateChoice`; back pops null. The screen only chooses; its callers decide what the choice becomes. The runner, after
  the last image, opens the editor on a new, unsaved stage set (`StageSetEditorScreen.fromImage` with `madePlates`):
  one scene per image on its plate, joined by ways to the right; back on an image returns to the one before with
  its choice preselected (a replaced plate is deleted), back on the first cancels the run and deletes the plates made
  in it. Leaving the editor without saving returns to the screen the flow started from; saving returns there too,
  with "Stage set saved" and "Open", which opens the saved stage set in the editor (the editor pops the saved
  `StageSet`; plan [exploration-fixes](../plans/m4-single-exploration-fixes.md), U28). Each scene's parts painted out
  are placed by `originalPlaces`
  (larger ones behind, at most 24), each with its figure's default role and "makes sounds" (`startingRole`), a fixed
  one becoming movable (taking it out means it stays live), its scale clamped to the live range 0.1–3.0, its drawn look
  and its name; no title. In the editor a plate base with a recipe whose drawing still exists offers "Change what
  stays": the chooser opens again with the recipe's parts taken out (`AllCutOutsRemoved`: all current cut-outs);
  "Next" pops a `PlateChoice`, the editor swaps the base to the new plate, adds the newly taken-out parts at their
  places (parts already placed are not added twice) and removes the placed parts that went back into the background.
  It acts on the current screen; a replaced plate still shown by another screen of the draft is kept.
  **Plate lifetime** (`PlateTidier` in `stage_sets/domain/stage_set_plates.dart` with the `PlateStore` port, implemented by
  `LibraryPlateStore` over `drawings`' `FigureCatalog` and `BackgroundPlates.deletePlate`; `plateTidierProvider`): a `ChosenRemoved` plate made for the editor
  (or by "Change what stays") is deleted when the editor is left without saving (after a save in flight ends) or when
  "Change what stays" replaces it; another plate "Change what stays" replaces (e.g. one picked from the library) is
  deleted only after a save; each time only if no stored stage set shows it (`StageSetLibrary.showsFigure`: bases,
  loop tiles and placed figures, `StageSet.usedFigures`; a row a newer version wrote counts if its stored screens
  mention the id). A plate made while its screen is being left is deleted again. The automatic plate is never deleted
  here. A saved stage set's plate stays
  in the library as a figure (deletable there; the set then shows paper and says so).

## Path of screens
Plan [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md) (owner decisions 2026-12-10, trimmed
batch). A stage set's screens form a *path*: an ordered list of up to six, each the size of the stage; each way names
only its direction from the previous screen, so going right and then left reaches a new screen, not the first one.
A way may pass one *repeating tile* (a paper fill, or any figure, usually a background plate, shown contained and
centred on paper, without figures) that scrolls for 1–8 screens before the screen stops in view.

| Stage set | Script (`buildStageSetShow`) |
| --- | --- |
| screen *k* | scene *k* on `ImageBackdrop(flat of screen k)` (paper if it has none) |
| first screen | `Curtain`; the narrator's opening line; extras from "try on stage" enter here and go along |
| way into screen *k* | `Pan(toward: left/right)`; the narrator's "On we go!" opens the scene |
| way with a tile | `Travel(tile, screens: loopScreens, toward)`: a paper tile is a `CanvasBackdrop` fill, a plate tile its `tile-0` flat |
| live figure on screen *k* | `onStage` placement of its role (the same figure on two screens glides across the pan) |

Each role's first appearance says hello (makes sounds) or wiggles, with that placement's name; nobody bounces in
between (owner, 2026-12-14: a figure jumps only when a script step or a setting asks for it); the last scene ends with
the ending line and the exits of the actors, movable figures (by that screen's own placement: a figure fixed on a
screen stays put there) and extras. A built script always validates: if the estimate
exceeds 90 s, greetings after the first screen become wiggles, then the travels are shortened to fit (at least 1 s
each), then every greeting becomes a wiggle. The scene cap is six (`ScriptLimits.maxScenes`, a limit, not a format
change). Figures stand at their stage set size from the start (`Placement.scale`; no start `ScaleStep` since format
v2). A travel's travellers are the roles that stood on the screen before; the others arrive with the new screen.
**Limits:** ways go left, right, up or down (`StageSetLimits.wayDirections`, format v2); the stage-set format v1 holds
loops of up to three tiles, but `StageSetLimits` allows one tile (multi-tile loops: owner, not now); the show builder
rejects anything else.

**Editor:** the path strip (`StageSetPath` in `stage_sets/presentation/stage_set_path.dart`) shows the screens' thumbnails in
order with an arrow between each pair for the way's direction (a loop mark and the count when it passes a tile); the
current screen is highlighted, a tap edits another. "Add scene" (up to six) opens a dialog (`showAddSceneDialog` in
`stage_sets/presentation/add_scene_dialog.dart`; full screen on a phone, at most 720 wide on a tablet): left or right (right
first), then the background: "Same background" (added at once), "A figure" (`BackgroundFigures`, filtered by default
role) or "From an image" (the same `StageSetFromImageScreen`; back returns to the dialog). The new scene goes after
the current one and becomes current; a plate made from an image is placed with its taken-out parts and is the
editor's to tidy like any other it made. "Earlier", "Later" (the screens change
places, the ways stay where they are: `screensMoved`) and "Delete screen" (after a confirmation, never the last one;
`screensWithout`) act on the current screen. A tap on an arrow opens the way sheet (`showWaySheet`): a button per
allowed direction (from `StageSetLimits.wayDirections`, so M4 adds up and down without a redesign), the repeating
tile on or off, the tile (paper fills or any figure, plates first) and a 1–8 stepper. Phone portrait: the strip
scrolls sideways between the canvas and the panel; tablet portrait likewise; landscape: under the canvas, the panel
beside them.

How the flows reuse one screen (plan add-scene-dialog):

```mermaid
flowchart LR
  subgraph drawings
    IT["ImagesTab<br/>(one image or a selection)"]
  end
  subgraph app
    W["LibraryHomeScreen<br/>(wires MakeStageSet)"]
  end
  subgraph stories
    R["makeStageSetFromImages"]
    F["StageSetFromImageScreen<br/>(pops a PlateChoice)"]
    E["StageSetEditorScreen"]
    D["showAddSceneDialog"]
  end
  IT -- "MakeStageSet(list of DrawingId)" --> W --> R
  R -- "once per image" --> F
  R -- "draft, one scene per image" --> E
  E -- "Add scene" --> D
  D -- "From an image" --> F
  E -- "Change what stays" --> F
```

## Try on stage
The first `stories` screen (M2, nothing is saved): the family picks a backdrop (`ShowChoice`: plain paper, a stage
set or a whole drawing; M2.5's "original setup" is gone with plan default-roles: placing figures is the stage set
editor's job) and up to four figures from any drawings, then "Play" builds a script, checks it with `validateScript`
and plays it in `TheaterScreen`. Plans
[backdrops-and-preview](../plans/m2-capture-extract-8-backdrops-and-preview.md), [stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md), [default-roles](../plans/m2.6-library-stage-sets-4-default-roles.md), [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md).
- `resolveBackdrop` turns paper or a drawing into a scene backdrop (a drawing becomes an `ImageBackdrop`). A stage
  set plays through as described above ("Path of screens"), its live figures over all screens preselected as cast
  cards, the chosen extras entering on its first screen; a wide one carries the "N screens" badge.
- The cast choice offers every figure ([ADR-0011](../architecture/adr/0011-figures-with-suggested-roles.md): the
  script decides who acts): figures whose default role is actor first, then the rest; figures placed in the chosen
  stage set are left out, so none shows twice. A chosen figure `speaks` if it makes sounds (`showFigure`). Unnamed
  figures are numbered ("Figure 1", "Figure 2"); on paper or a drawing "Play" stays off, with the hint "Tap at least one
  figure", until someone is chosen (a stage set plays with its own figures). The backdrop heading says "Background", as
  everywhere else (usability review U15).
- `buildPreviewScript` (pure): curtain, a narrator line, figures in place start there at their mapped size
  (`Placement.scale`, `placementScale` clamps it to 0.1–3.0), the others enter from alternating sides;
  each cast figure says a localized hello with its name ("Hi, I'm {name}!", a fallback without a name) if it `speaks`,
  otherwise it wiggles; figures in place that don't act only stand; nobody bounces; the narrator ends and every
  figure that moves exits (`ShowFigure.moves` false: it stays). The cast is at most `ScriptLimits.maxCharacters` (6).
- `StageTheaterImages` implements the theater's `TheaterImages` on the `FigureCatalog` and the `StageSetLibrary`
  (with `palette`: a resolved screen's palette, else the drawing's measured colours, `drawingColours`):
  `FigureRef(id)` / `DrawingRef(id)` name `FigureId(id)` / `DrawingId(id)` (or a stage set flat image or a preview);
  a sprite comes as `FigureImage` with the figure's orientation mapped to the theater's `SpriteOrientation`
  (`spriteOrientation`); missing files read as null (the theater shows placeholders). Show figures carry their wanted
  look (`scriptFacing`; a figure in place: its drawn look).
