---
type: Module
title: stories
description: Writes, edits, keeps, shares and plays the family's stories and keeps their stage sets; owns the Story model with its metadata, the persisted story formats and stage sets.
tags: [module, supporting, story-model]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T06:00:00Z }
---

# stories
**Responsibility:** writes, keeps and shares the family's stories and keeps their formats: the script model and its validation (the part `script`, [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)), `Story` with metadata for every kind (title, dates, language, cast figures, tags for search) plus a sealed `StoryContent`, in v1 only `ScriptedStory` ([ADR-0003](../architecture/adr/0003-story-model-first.md)), and the storage and LLM formats; keeps the stage sets the stories play in ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md)). Playing belongs to the theater, which reads what it needs from here; this module's screens open it through the `StoryStage` port.
**Owns data:** `stories.sqlite` (drift, schema v4 since plan prompt-screen: stage sets, their tags, their flat images' index and the AI's descriptions of them; the stories in the storage format with what each uses, their system marks and "based on" as columns) and `<app documents>/stories/` (the stage sets' flat images under `flats/`; later attachments such as recorded lines) ([ADR-0004](../architecture/adr/0004-data-ownership.md)).
**Public interface:** `lib/features/stories/stories.dart`: the script model whole ([Script (part)](#script-part)); the Story model `Story`, `StoryId`, `StoryContent`, `ScriptedStory`; the stage set model the theater plays (`StageSet`, `StageSetId`, `StageScreen`, `ScreenId`, `PlacedFigure`, `StageRole`, `ScreenWay`, `ScreenDirection`, the screen bases, `StageSetLimits`); the library's tab bodies `StageSetsTab` (with `TryStageSet` and `MakeStoryOnStageSet` callbacks) and `StoriesTab` (the stored stories: make, filter, list, play, open a draft, make a new story from one, delete; `OpenStory` callbacks), the things' pages (`StageSetPage` with `StageSetDoors` and `openStageSet`, `StoryPage` with `StoryDoors`, `openStory` and `StoryMadeFrom`, the previews `StageSetPreview` and `StoryPreview`, and `storiesItemLinksProvider`; plan item-pages-and-links; the doors of "Story in one tap" the shell fills: `stageSetOneTapProvider` (`StoryOnStageSetInOneTap`) and the library pickers' `pickForOneTapProvider` (`PickForOneTap`, `pickForOneTapOverrides`), plan one-tap-from-anywhere; "Made together": the page `MadeTogetherScreen` with `openMadeTogether`, `madeTogetherRoute` and `madeTogetherRouteName`, the chain's reader `MadeTogether` with `madeTogetherProvider` (the shell's "Carry on" asks it), the door `thingsOfPictureProvider` (`OpenThingsOfPicture`) from its rows to a library tab filtered by the picture, with the filters' ids `StoryFind` and `StageSetFind`, and the door of the row on a stage set's and a story's page, `storiesMadeTogetherProvider`; [Made together](#made-together), plan made-together), hosted by the shell's `LibraryHomeScreen`; the writer's doors `openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom` with `StoryMakerScreen` and `scriptAuthorProvider` ([Make a story](#make-a-story-and-the-review)), which the shell passes to the tabs; `StageSetFromImageScreen`, `makeStageSetFromImages`, `makeStageSetDrafts`; the port its screens open shows on (`StoryStage` with `ShowStage`, `UnwiredStoryStage`, `storyStageProvider`, `storyStageOverrides`; [Playing through the theater](#playing-through-the-theater)); what the theater reads (`playableStoriesProvider` with `PlayableStories` and `PlayableStory`, `stageSetCatalogProvider` with `StageSetCatalog` and `StageSetShowImages`, `stageSetCasting` with `StageSetCasting` and `ShowFigure`, `StageSetCanvas` and `ScreenCountBadge` for the Try on stage chooser); the editor's background chooser `showScreenChooser`; "where is this used" for the composition root (`storiesResourceUsageProvider`, `storiesUsageOverrides`; [Story store](#story-store)); the story store (`StoryLibrary`, `storyLibraryProvider`, `StoryNotSaved`, `StoryUnreadable`) and the port that opens the story editor (`StoryEditing`, `UnwiredStoryEditing`, `storyEditingProvider`, `storyEditingOverrides`; [Editing](#editing-through-the-editor)); the sample install's ports (`SampleStories`, `sampleStoriesProvider`, `SampleStageSets`, `sampleStageSetsProvider`; [Samples](#story-store)), with the developer entry's two narrow operations on `SampleStories` (`removeMarked`, `castOnDevice`; ADR-0029; the stage set write port `StageSetLibrary` stays inside the module since review "Lighting & looks" F4); "What the AI asked for" for the settings hub (`AiWishesScreen`, [AI wishes](#ai-wishes-part)); the looks the writer may name (`LookVocabulary` with `lookVocabularyProvider`, `UnwiredLookVocabulary` and `lookVocabularyOverrides` with `lookVocabularyOverridesFrom` in `writing/presentation/look_vocabulary_provider.dart`; the theater's `TheaterLookVocabulary.of` behind it, on the theater's look catalog provider, wired by the shell in `appOverrides()`; plan scene-looks, review "Lighting & looks" F5). The storage codecs and the database in the parts' `data/` are private.
**Model entry (ADR-0040):** `lib/features/stories/stories_model.dart`, for code that needs the model but not the
module's screens (the theater's stage parts, the web stage): the script model whole, the Story model (`Story`,
`StoryId`, `StoryContent`, `ScriptedStory`, `StoryBrief`, `StoryAudience`, `PlayableStory`, `StoryLibrary`, …; through
the part model entry `library/library_model.dart`), the stage set model (`StageSet`, `StageSetId`, `StageScreen`,
`StageSetCatalog`, `stageSetCasting`, …; through `stage_sets/stage_sets_model.dart`) and the storage format's reader
`decodeStory` with `StoryFormatException` and `StoryFormatProblem`. Pure by its compile closure (104 files; the only
`data/` files are the named reader `library/data/story_storage_codec.dart` and the format files beside it), checked by
`scripts/check_boundaries.py` (`moduleModelEntry`, `modelEntryReaders`); `stories.dart` keeps every name it exports.
The Story model and the format reader take `StageSetId` from `stage_sets_model.dart`, so `decodeStory` compiles 93
files, no adapter. Since plan [module-model-entries](../plans/m5-single-module-model-entries.md)
`stage_sets_model.dart` also exports the stage set domain that reads pictures (`StageSetFromPictures`,
`stageSetsShowing`) and therefore compiles `drawings`' pure model entry `drawings_model.dart`; the parts' `domain/`
files use each other only through the part model entries (`library_model.dart`, `stage_sets_model.dart`,
`writing_model.dart`) and `drawings` through `drawings_model.dart`, so their whole compile closure is pure Dart.
**Depends on:** `resources` (the family's tag rules, `TagSet` and `TagCategory`, "where used"), `drawings` (figures through the narrow `FigureCatalog` port (`figureCatalogProvider`; ADR-0018), sprites, background plates and the chosen plate's delete (`BackgroundPlates`), `FlatImages`, `ContactSheets`, the `BackdropHandover`, the shared library widgets, `AiTagChips`; `.story` import/export later), `audio` (the dictation button for the story wish, `DictationButton`; the screens' spoken hints, `ScreenHint`), `ai_access` (only from the adapters of its AI ports: `StageSetAnalyzer` and `ScriptAuthor`); on-device speech-to-text and the share sheet later. Not `theater` and not `editor` (ADR-0023): it reaches them only through the `StoryStage` and `StoryEditing` ports the app shell wires.
**Invariants:** loading checks the format only; script rules are checked at save (the store validates before it writes) and at play (`ValidScript`), so a story saved under older limits still loads and can be repaired; a story a newer app version wrote is listed, read as far as understood and never overwritten (an edit becomes a new story based on it, ADR-0026); a stored story plays with the voices of its own language ([ADR-0006](../architecture/adr/0006-story-storage-format.md)); the storage format is versioned; until the public release an older version has no migration and no reader (owner, 2026-12-30): such a story is listed as outdated and can only be deleted, never misread; the family's own lines are kept word for word and the LLM only adds staging (Q10); a failed generation gets one repair round-trip, then a clear error. Stage sets: the parts' `domain/` use only the script's and `resources`' types (`FigureRef`, `Fill`, the tag rules, `TagSet`), never `drawings` types (checked over the whole import closure, ADR-0023); a placed figure starts with its figure's default role, read in `presentation/`, and placed from the chooser at its start size; the stage set analysis never overwrites a value the family set; a stored description a newer app version wrote is never replaced (analysis, edit and undo throw a `StateError` and write nothing; the describe dialog asks `canStoreDescription` before it sends, so nothing is paid for, and shows "That didn't work" without "try again", `StageSetAnalysisProblem.notStored`; architecture review A8), while a broken one may be; a stored flat image is used only while its recipe is unchanged; a fixed figure never moves on stage.
**Internal layout:** nine parts so far, each a folder `lib/features/stories/<part>/` with `domain/`, `data/` and `presentation/` as it needs and an entry `<part>/<part>.dart` ([Structure (level 2)](#structure-level-2) has the allowed dependencies and the table owners).
- `script/`: `domain/` only, the script model and its validation ([Script (part)](#script-part)).
- `stage_sets/`: `domain/` the stage set model (`stage_set.dart`), the `StageSetLibrary` port with `FlatId` and `FlatSlot` (`stage_set_library.dart`), flat recipes and `StageSetFlats` with the `FlatPainter` port (`stage_set_flats.dart`), `PlateTidier` with the `PlateStore` port (`stage_set_plates.dart`), who plays in a stage set's show (`stage_set_show.dart`: `stageSetCasting`, `StageSetCasting`, `ShowFigure`), what the theater reads (`stage_set_catalog.dart`: the `StageSetCatalog` port with `LibraryStageSetCatalog`, `stageSetShowImages`), start sizes (`start_size.dart`: `StartSize`, `startSizeOf`, `startScale`, `placedStartScale`), the draft rules (`stage_set_drafts.dart`: `DraftHint`, `draftHintOf`, `draftRun`, `draftTitleAndSetting`), the use case `StageSetFromPictures` (`stage_set_from_pictures_use_case.dart`: `choose` a plate per picture with `PlateChoice`, `takenOutFigures` and `startingRole`, `draft`, `save` with the flat images; ADR-0015 note of 2026-12-20), which stage sets show a picture (`picture_stage_sets.dart`: `stageSetsShowing`), the stage set analysis (`stage_set_analysis.dart`: `StageSetAnalyzer` port, `StageSetAnalysis`, `StageSetDescription`, `applyStageSetAnalysis`, `undoStageSetField`, `redoStageSetField`); `data/` `StoriesDatabase` (drift, generated `stories_database.g.dart` and `stories_database.steps.dart`, schema dump in `drift_schemas/stories/`; exported to other parts' `data/` only by `stage_sets_data.dart`), `stage_set_codec.dart` (screens JSON, version 1), `DriftStageSetLibrary`, `LibraryFlatPainter` (on `FlatImages`), `LibraryPlateStore` (on `FigureCatalog` and `BackgroundPlates`), `BackdropImport` (the handover), `stage_set_description_codec.dart`, `ai/` (`OpenRouterStageSetAnalyzer`, which lays the scenes out with `drawings`' `ContactSheets`, `stage_set_request.dart` with its schema from `ai_access`' `PortableSchema`, its stored field limits and its parser on `AnswerReader` and `TagSet.fromAnswer`, `stage_set_input.dart`); `presentation/` the providers (`stage_sets_providers.dart`: `storiesDatabaseProvider` (the one shared database), `stageSetLibraryProvider`, `stageSetUsageProvider` (unwired: fails, so a delete doesn't go ahead), `stageSetFlatsProvider`, `stageSetFromPicturesProvider`, `stageSetCatalogProvider`, `plateTidierProvider`, `stageSetAnalyzerProvider`, `stageSetAnalysisInputProvider`), `StageSetsTab`, `StageSetEditorScreen` (the screen state; its panels in `editor/`: the layout, the toolbar, the figure tools and panel, the figure and base pickers, the stage set fields, the dialogs, `PaperPreset`) with `StageSetCanvas` and the path strip and way sheet (`stage_set_path.dart`), the `ShowStage` port (`show_stage.dart`: `ShowStage`, `UnwiredShowStage`, `showStageProvider`), `StageSetFromImageScreen`, `makeStageSetFromImages`, `makeStageSetDrafts` and `draftHints` (`stage_set_from_images.dart`; the screens call `StageSetFromPictures`), `describeStageSetWithAi` (`stage_set_ai.dart`).
- `library/`: `domain/` `Story`, `StoryContent`, `ScriptedStory`, `StoryId` (`story.dart`), the family's own lines with their speakers (`own_line.dart`: `OwnLine`, `LineSpeaker`, `goneSpeakers`, and `parseOwnLines` for recipes; ADR-0044), screen resolution (`screen_resolution.dart`: `ScreenResolver`, `ResolvedScreen`, `resolveScreens`, `PlayableScript`), the `StoryLibrary` port with `StorySummary`, `StoryNotSaved`, `StoryUnreadable` (`story_library.dart`), `storyUses` (`story_uses.dart`), `storyVoiceLanguage` (`story_language.dart`), `PlayableStories` with `PlayableStory` (`playable_story.dart`), a story's versions (`story_versions.dart`: `versionOf`, `storyChains`, `rebaseAfterDelete`, and the rules a new version follows for the writer and the translator alike, `newVersionOf` and `withAudience`), the places of a story's and its brief's texts in an AI request (`sent_texts.dart`: `SentTextKind`, `SentText`, `FlaggedText`); `data/` the story storage codec (`story_storage_codec.dart`, the entry, with `story_format_json.dart`, `story_format_reader.dart`, `story_format_writer.dart`, `story_format_lighting_reader.dart` and `story_format_lighting_writer.dart`; no migrations until the public release) with its JSON Schema (`schema/story.v8.schema.json`), the story's audience (`domain/story_audience.dart`), the `StageSetScreenResolver` (`stage_set_screen_resolver.dart`), `DriftStoryLibrary` on the part's drift accessor `StoryStoreAccess`, `StoriesResourceUsage`; `presentation/` `StoriesTab`, the `StoryStage` port (`story_stage.dart`: `StoryStage`, `UnwiredStoryStage`, `storyStageProvider`, `storyStageOverrides`), the `StoryEditing` port (`story_editing.dart`), the providers (`story_providers.dart`: `storyLibraryProvider`, `playableStoriesProvider`, `storiesResourceUsageProvider`, `storiesUsageOverrides`).
- `writing/` ([Writing (part)](#writing-part)): the writer, no screens. `domain/` the `ScriptAuthor` port with `AuthoredStory`, `ChangeRequest`, `OutlineEntry`, `AuthorProblem` and the change round's `mergeChangedScenes` (`script_author.dart`), `StoryRequest` and `buildStoryRequest` with `FigureFacts`, `StoryPlace`, `StoryFigure` (optional ones from the library), `suggestedLook`, `figuresTakenFromBackground`, `usedOptional`, `scriptUses` (`story_request.dart`; the input
text's rendering in its `part` file `story_request_text.dart`, review "Easy AI access & content safety" G3), the library's candidates (`library_candidates.dart`: `libraryCandidates`, `FigureCandidate`, `StageSetCandidate`, `LibraryChoice`), the tone, genre and story idea dealt from `playwright`'s craft cards, own lines by speaker (`own_lines.dart`: `askedLines`, `lostOwnLines`, `misgivenOwnLines`), `StoryMaking` (`story_making.dart`), the maker session's pure rules (`story_session.dart`: `MakerInputs`, `briefOf`, `draftOf`, `finishedOf`, `storyWith`, `changeRequestsOf`, `takenOutOfBackground`, the maker's limits; `newStoryId` moved to `library/domain/story.dart`, which the store uses for the copy of a newer story), the one write path `WriteStory` (`write_story_use_case.dart`, review E2: the request, the writer, the story's drawings, the draft and its store, the change round, a new version); `data/` `OpenRouterScriptAuthor`, `StoryMaterial` (a brief → its request, from `FigureCatalog` and the `StageSetLibrary`), `llm/` (the writer's format: schema, instructions, reader, mapping to the script and back); `presentation/` the providers only (`writing_providers.dart`: `scriptAuthorProvider`, `storyMaterialProvider`, `writeStoryProvider`; `look_vocabulary_provider.dart`). The model entry `writing_model.dart` exports the writer's use case `WriteStory` with `StoryRequest`, `MakerInputs`, `briefOf`, `StoryMaking` and their results to `one_tap`'s `domain/` (plan [module-model-entries](../plans/m5-single-module-model-entries.md)).
- `playwright/` ([Playwright (part)](#playwright-part), [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md),
  plan [craft-cards](../plans/m5-story-quality-3-craft-cards.md)): `domain/` `CraftCard` with `CardKinds`
  (`craft_card.dart`), `CraftDeck` (`craft_deck.dart`), the deal (`deal.dart`: `CardPicks`, `DealtCards`, `dealCards`,
  `surpriseIdea`), `ToneLooks` and `moodLooks` (`tone_looks.dart`), and since plan
  [writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md) the play: `PlayCommission` with `PlayLength`
  (`play_commission.dart`), `StoryPlan` (`story_plan.dart`), `Play` (`play.dart`), the checks on a play
  (`play_checks.dart`), the `Playwright` port with `WriterSteps`, `StepReceipt` and `PlaywrightProblem`
  (`playwright_port.dart`), the play's steps with `WriteProgress` (`write_play_use_case.dart`: `writePlay`), a
  script read back as a play (`play_of_script.dart`: `playOf`, `spokenLinesKept`, `isStagingRequest`), and since plan
  [fact-cards](../plans/m5-story-quality-8-fact-cards.md) the fact cards: `FactCard`, `FactSubject` and `FactDeck`
  (`fact_card.dart`) and the match (`fact_match.dart`: `matchFacts`), with `data/fact_deck_codec.dart`,
  `data/bundled_fact_deck.dart` and `presentation/fact_deck_provider.dart` (`factDeckProvider`); `data/` the
  card file's codec (`craft_deck_codec.dart`, schemas `schema/story-craft.v1.schema.json`, `…v2…` and `…v3…`), its loader
  (`bundled_craft_deck.dart`, with the device notes of `assets/stories/playwright/devices/`), the play's and the plan's text (`play_text.dart`, `plan_text.dart`), the prompts
  (`prompts/play_prompts.dart`) and the adapter `OpenRouterPlaywright` (`openrouter_playwright.dart`);
  `presentation/` `craftDeckProvider`, `playwrightProvider`, `writerStepsProvider`. The model entry
  `playwright_model.dart` exports the domain to the other parts' `domain/`.
- `translation/` ([Translate this story](#translate-this-story)): the translator, no screens, cut out of `writing` on
  2027-01-02. `domain/` the `StoryTranslator` port with `TranslatedTexts`, `TranslationProblem` and
  `TranslationAiProblem` (`story_translator.dart`) and the use case `TranslateStory` with `TranslationNotStored` and
  `withoutRecordings` (`translate_story_use_case.dart`); `data/` `OpenRouterStoryTranslator`
  (`openrouter_story_translator.dart`) and its LLM format (`translation_format.dart`); `presentation/` the providers
  (`translation_providers.dart`: `storyTranslatorProvider`, `translateStoryProvider`). No model entry: no other part's
  `domain/` uses it.
- `maker/` ([Maker (part)](#maker-part), review "Lighting & looks" F1): `data/` the remembered choices
  (`create_story_choices.dart`: the last way and each way's library switch, the maker's included; key and format
  unchanged); `presentation/` `StoryMakerController` with the `MakerProblem`s and `makerProblemOf`
  (`story_maker_controller.dart`, the screen state only, over `WriteStory`), `StoryMakerScreen`, `StoryReviewScreen`
  with `storyReviewRoute` and `openStoryInReview`, the shared cover and problem card (`writing_widgets.dart`: `WritingProblemCard`,
  `writingColumn`, …), the playbill (`playbill_controller.dart`, `playbill_text.dart`, `playbill.dart`:
  [The playbill](#the-playbill)), the doors (`story_doors.dart`: `openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom`), the
  trip into the library (`library_trip.dart`: `VisitLibrary`, `LibraryTrip`, `visitLibraryProvider`, the trip's
  `LibraryTripCollector` and `LibraryTripBar`, review E6), "Translate this story"'s screen
  (`translate_story_screen.dart`: `TranslateStoryScreen`, `openTranslateStory`, `translateStoryFrom`), and
  `createStoryChoicesProvider` (`maker_providers.dart`).
- `one_tap/` ([One tap (part)](#one-tap-part), review E1): `domain/` `OneTapSession`, the starts `OneTapStart` with `OneTapMaterial` ([one tap from anywhere](#one-tap-from-anywhere)) and the use case `OneTapStory`
  (`one_tap_story_use_case.dart`, writing through `writing`'s `WriteStory`), and the chain's reader `MadeTogether`
  (`made_together_use_case.dart`, [Made together](#made-together)); `presentation/` (on `maker`'s widgets, problems, doors and trip) the "Create a story"
  chooser (`create_story_screen.dart`), `OneTapController`, `OneTapScreen`, `oneTapStoryProvider` and the library
  pickers' door `pickForOneTapProvider` (`one_tap_providers.dart`) and the library tabs' story doors
  `LibraryStoryDoors` with `openOneTap` (`library_doors.dart`, from the home or on the trip).
- `ai_wishes/` ([AI wishes (part)](#ai-wishes-part), ADR-0029): `domain/` `AiWishKind`, `AiWish`, the filter
  `wishOf` and `wordsOf`, `AiWishCount`, `AiWishes`, the `AiWishLog` port (`ai_wish.dart`); `data/`
  `PreferencesAiWishLog`; `presentation/` `AiWishesScreen` and `aiWishLogProvider`. The model entry
  `ai_wishes_model.dart` exports the domain to the other parts' `domain/`.
- Later part: `sharing` (the `.story` export and import with the snapshot), created by its first file.

## Structure (level 2)
Refines the `stories` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
`stories` is one module with one database (`stories.sqlite`) and one public entry (`stories.dart`; beside it the pure model entry `stories_model.dart`, ADR-0040), split into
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
    library["library<br/>Story model, storage codec and JSON Schema<br/>story store, story_uses, StoriesResourceUsage<br/>StoriesTab, PlayableStories, StoryStage port"]
    stage_sets["stage_sets<br/>StageSet model, StageSetLibrary: drift_stage_set_library, stories_database<br/>flats, plates, casting, drafts, start size, analysis + ai/<br/>StageSetFromPictures (use case), stageSetsShowing<br/>editor (panels in editor/), tab, from an image, StageSetCatalog, ShowStage port"]
    script["script<br/>script model, validateScript, limits<br/>(pure, domain only)"]
    ai_wishes["ai_wishes<br/>AiWish, wishOf (privacy filter), AiWishLog port<br/>PreferencesAiWishLog (stories.aiWishes), AiWishesScreen"]
    playwright["playwright<br/>CraftCard, CraftDeck, dealCards (pure), ToneLooks<br/>PlayCommission, StoryPlan, Play, Playwright port, writePlay, WriteProgress<br/>data/: the card file's codec and loader (assets/stories/playwright/cards.json), OpenRouterPlaywright, the play's text and prompts<br/>craftDeckProvider, playwrightProvider"]
    writing["writing<br/>ScriptAuthor port, StoryRequest builder, own lines, change merge<br/>WriteStory (use case), maker session rules<br/>data/: OpenRouterScriptAuthor, LLM format (schema, instructions, parser, mapping)<br/>no screens"]
    translation["translation<br/>StoryTranslator port, TranslateStory (use case)<br/>data/: OpenRouterStoryTranslator, its LLM format<br/>no screens"]
    maker["maker<br/>StoryMakerScreen, StoryReviewScreen, StoryMakerController, Maker problems<br/>writing widgets, doors, the library trip<br/>TranslateStoryScreen, CreateStoryChoices"]
    one_tap["one_tap<br/>Create a story chooser, OneTapStory (use case), OneTapSession<br/>OneTapController, OneTapScreen, LibraryStoryDoors<br/>MadeTogether (use case), MadeTogetherScreen"]
    sharing["sharing (later)<br/>.story export and import"]
  end
  one_tap -- "the maker and review doors, problems, widgets, the trip, the remembered choice" --> maker
  one_tap -- "WriteStory, StoryToWrite, MakerInputs" --> writing
  one_tap -- "StoryBrief, Story" --> library
  one_tap -- "StageSetFromPictures, limits" --> stage_sets
  one_tap -- "DrawingRef" --> script
  one_tap -- "CraftDeck, surpriseIdea" --> playwright
  one_tap -- "FindFigures, FigureCatalog, the cut and find-parts openers" --> drawings
  library -- "screens to resolve, stage sets' uses, shared database, ShowStage" --> stage_sets
  library -- "script model, validate" --> script
  stage_sets -- "FigureRef, Fill, Facing" --> script
  maker -- "WriteStory, session rules, providers" --> writing
  maker -- "TranslateStory, its problems" --> translation
  maker -- "StoryBrief, StoryLibrary, StoryStage" --> library
  maker -- "StageSet, StageSetLibrary, limits" --> stage_sets
  maker -- "script model" --> script
  maker -- "the cards for the chips, surpriseIdea" --> playwright
  maker -- "FigureCatalog, pictures, choosers" --> drawings
  writing -- "StoryBrief, StoryLibrary" --> library
  translation -- "Story, newVersionOf, StoryLibrary, SentTextKind" --> library
  translation -- "storyTexts, withTexts" --> script
  writing -- "StageSet, screen refs, library" --> stage_sets
  writing -- "script model, validate" --> script
  writing -- "FigureCatalog (facts, from data/)" --> drawings
  writing -- "AiWish, AiWishLog" --> ai_wishes
  writing -- "CraftDeck, dealCards, ToneLooks, moodLooks, Playwright, writePlay, Play" --> playwright
  playwright -- "StoryMood, LookId" --> script
  sharing -.-> library
  sharing -.-> stage_sets
  sharing -.-> script
  stage_sets -- "FigureCatalog, plates, flat images" --> drawings[["drawings"]]
```
Dashed: parts that don't exist yet, with their allowed dependencies.

**Tables of `stories.sqlite` and their owners** (one database, declared in `stage_sets/data/stories_database.dart`;
only the owning part's store queries a table: a table's getter, companion and row class appear only in its owner's
`data/` and the database's own files, checked by `test/architecture/stories_tables_test.dart`, review C8):

| Table | Owner | Since |
| --- | --- | --- |
| `stage_sets` | `stage_sets` | schema v1 (ADR-0015) |
| `stage_set_tags` | `stage_sets` | schema v1 |
| `stage_set_flats` | `stage_sets` | schema v1 |
| `stage_set_descriptions` | `stage_sets` | schema v2 (plan stage-set-drafts) |
| `stories` | `library` | schema v3 (plan story-store), through `library`'s drift accessor `StoryStoreAccess` |
| `story_uses` | `library` | schema v3 (plan story-store), the same accessor |

## Script (part)
The part `script` holds the story script model and its validation, the contract between the writer, the editor and
the theater ([ADR-0003](../architecture/adr/0003-story-model-first.md)).

**Responsibility:** defines the story script model (cast, scenes with backdrops, transitions and scrolling travel, sealed timeline steps, clip and screen references; since format v2 also effects, transformations, journeys with travellers, mood and style, since v3 entrances up, down and at a size, since v5 looks by open ids, scene changes, the story's opening and closing and the lighting steps, since v6 effects by open hierarchical ids with named settings and their one resolver, [ADR-0022](../architecture/adr/0022-story-script-format-v2.md), [ADR-0028](../architecture/adr/0028-looks-are-data.md), [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)) and validates scripts. Pure Dart; knows no JSON and no format versions ([ADR-0003](../architecture/adr/0003-story-model-first.md)).
**Owns data:** none (the persisted format belongs to the part `library`).
**Entry:** `lib/features/stories/script/script.dart`, re-exported whole by `stories.dart` (implementation plan: [script-model](../plans/m1-single-script-model.md); a module of its own, `story_script`, until plan [theater-performance](../plans/m4-story-writing-2-theater-performance.md), [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)):
- Script: `StoryScript` (cast, scenes, `StoryMood` and `StoryStyle`, defaults cheerful and paper), `CastMember` (`RoleId`, display name, `FigureRef`, `Voice` pitch/speed), `Scene` (id, `SceneTransition`, `Backdrop`, `Placement`s on stage, optional `Travel`, timeline, optional `stageWish`: free text, kept, never played), `Placement` (role, `StagePoint`, `Facing`, `scale` 0.1–3, optional `figure`: the role's figure in this scene), `Facing` (the look on stage, "looks left/right", however the sprite is drawn; the theater turns the sprite by its orientation, [ADR-0012](../architecture/adr/0012-figure-orientation.md); `asDrawn`: unturned until the figure first moves), `StageSide` (a figure effect's side), `StageDirection` (left, right, up, down: pans, travels, and since format v3 the way a role enters from and exits toward).
- Backdrops: sealed `Backdrop` = `ImageBackdrop(DrawingRef)` (a whole scanned drawing or a flat image) | `CanvasBackdrop(Fill, BackdropItem[])` | `ScreenBackdrop(ScreenRef)` (a stage set screen; the opaque reference is resolved by `stories` before playing, an unresolved one plays paper); `Backdrop.paper` is the empty paper canvas. Sealed `Fill` = `SolidFill` | `GradientFill` (ARGB ints).
- Transitions: sealed `SceneTransition` = `Cut` | `Change` (default `Change.between`: a night fade at the normal pace) | `Pan`. A `Change` (format v5) has a `ChangeKind` (fade, crossFade, paperDissolve, iris, paperWipe), a `ChangePace` (quick 0.6 s, normal 1.1 s, slow 1.8 s), a `ChangeColour` (black, night, paper), a `ChangeEdge` (crisp, soft, dreamy), the iris's `at` and the wipe's `toward`. The script's `opening` (default a paper dissolve) and `closing` (default a slow fade) are `Change`s too; a cross-fade only goes between scenes.
- Looks (format v5, [ADR-0028](../architecture/adr/0028-looks-are-data.md)): `LookId` (an open id, checked by form; `LookIds` the built-in ones), the script's `StoryLook` (mood look, season) and each scene's `SceneLook` (weather, time, `TimeStrength`, the role the light falls on, `LightSources`, `SkyBodies`, renderer variants, a mood look and season of its own; a scene built without a look is a clear day: `SceneLook()`'s weather is `clear` and its time `day`, which the theater plays as `noon`, since plan [light-rig](../plans/m5-lights-stage-2-light-rig.md); a stored `neutral` stays as drawn, no migration). The pure port `LookVocabulary` (`LookAxis`, `LookEntry`) is how the writer learns the theater's looks; `lookVocabularyProvider` (`writing/presentation`) gives it, unwired an `UnwiredLookVocabulary` that throws `StateError('LookVocabulary not wired')`, wired by the shell (`lib/app/stage_wiring.dart`, `lookVocabularyOverrides`) with the theater's definitions.
- Timeline: sealed `TimelineStep` = `SayStep` (`Narrator` or `RoleSpeaker`, text, optional `ClipRef` recording) | `EnterStep` (`from` a direction, at its `scale` 0.1–3, default 1.0; format v3) | `ExitStep` (`toward` a direction) | `MoveStep` | `WaitStep` | sealed `GestureStep` (`BounceStep`, `WiggleStep`, `SpinStep`, `FlipStep`, `ScaleStep`, `FigureEffectStep` with an `EffectId`, strength, side, length and `EffectSettings` (v6), `TransformStep` with `TransformLook`) | `StageEffectStep` (v6: an `EffectId`, `strength`, `target`, `colour`, `at`, `direction`, `duration`, a `variant` look id, a light's `source` and `EffectSettings`; until v5 the closed `StageEffectKind`) | `StageEffectEnd` (an effect id or a category; neither: everything) | the lighting steps of format v5 (`lighting.dart`, each on a sealed `LightTarget`: `RoleTarget`, `PointTarget`, `LightSourceTarget`, `FigureTarget`): `LookStep` (changes the scene's look at its pace), `GlowStep`, `FocusStep` (`FocusKind`), `LightStep` (from, to, a colour id), `ParticlesStep` (`ParticlesKind` magic, impact, smoke or custom with a `ParticleSpec`), `WashStep` (a `WashSpec`), `LightingEnd`, with a `LookStrength` | `TogetherStep` | `OpaqueStep` (a step this version can't play, its JSON kept as `JsonExtras`;
valid, kept by the edits, skipped by the theater; what it may name counts in `storyUses` and `rolesOf`; format v4,
ADR-0026). Every object of the model carries `extras`
(`JsonExtras`, `json_extras.dart`: unknown keys with value equality); `unknownStepsIn(scene)` counts a scene's
opaque steps for the story editor.
- References into other modules' data are opaque ids: `FigureRef`, `DrawingRef` (drawings), `ClipRef` (a recorded line: the id of a recording in `audio`, resolved by the theater's `TheaterClips` port), `ScreenRef` (a stage set screen, owned and resolved by `stories`).
- Edit operations (`script_edits.dart`, plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md)): `LinePath(scene id, step index path, travel:)` addresses a line (into `TogetherStep`s and a travel's `during`); `linesWithPaths(scene)`, `lineAt(script, path)`; `setLineText` (trimmed; keeps the recording), `attachRecording`, `removeRecording` return `Edited(script)` or `EditRefused(EditRefusal: noSuchLine, emptyText, textTooLong, noRecording, breaksRule)`; an edit that brings in a blocking issue kind the script didn't have is refused (`breaksRule`). `scriptFromScene(script, index)` is the script from a scene on ("Play from this scene"; a first `Pan` becomes a `Cut`: the opening covers it). Plan [manual-adjustment](../plans/m4-story-writing-9-manual-adjustment.md) adds, by scene id: `moveStart(script, scene, role, StagePoint)` and `scaleStart(…, size)` (a role's start place and size: its `Placement`), `swapRoleFigure(script, role, FigureRef)` (the cast figure, for the whole story; name and voice stay; two roles may share a figure), `swapSceneFigure(script, scene, role, FigureRef?)` (the placement's figure; null or the cast figure = the cast figure) and `swapBackdrop(script, scene, Backdrop)` (a travel's tile stays), refused with `noSuchScene`, `noSuchRole`, `notPlaced` (a role that enters later has no start), `offStage` (outside 0..1) or `scaleOutOfRange` (outside 0.1–3), and `breaksRule` as above. A no-op (the same text, clip, place, size, figure, screen or fill) returns
`Unchanged(script)` instead (plan [versions-and-translation](../plans/m4-one-tap-story-5-versions-and-translation.md),
review D5): `StagePoint`, `Placement`, every `Backdrop` and `Fill` and `BackdropItem` have value equality, unknown
fields included; refusals come first.
- Texts (`script_texts.dart`, plan versions-and-translation): `storyTexts(script)` lists every text the family hears or
  reads as `ScriptText(id, kind, text)` (`ScriptTextKind` name, line or stage wish, each with its stored limit), ids by
  position (`n<i>` a cast name, `s<i>.d<j>` / `s<i>.t<j>[.<k>]` a travel's or the timeline's line, nested ones
  included, `s<i>.w` a stage wish; opaque steps and unknown fields are not texts); `withTexts(script, {id: text})`
  puts new texts back (trimmed) and returns `Edited`, `Unchanged` or `EditRefused` (`noSuchText`, `emptyText`,
  `textTooLong`, `breaksRule`; an empty stage wish removes it). A test walks every `good/` fixture's JSON and fails on
  a text field `storyTexts` doesn't list.
- `validateScript(StoryScript)` → sealed `ScriptValidation` = `ValidScript` (script, warnings, estimated length) | `InvalidScript` (all issues); `ScriptIssue` (`ScriptIssueKind`, location: scene, `ScenePart`, index, child, role); `estimateLength(StoryScript)`; `ScriptLimits`, `TimingDefaults`.

**Depends on:** nothing (the bottom part of `stories`; pure Dart).
**Invariants:**
- **Gate type:** only `validateScript` can create a `ValidScript` (private constructor), and the theater takes a `ValidScript`, so every script from any source (LLM, editor, `.story` import, older storage version) is validated here first. The model is deeply immutable: constructors copy their lists into unmodifiable lists.
- **Caps** (Q8 and `ScriptLimits`): 1–6 scenes (Q8 changed by the owner on 2026-12-10, from 1–3, for wide stage sets), up to 6 characters plus narrator (decision 4 after the story spike); an estimate above 200 s blocks (`ScriptLimits.maxLength`; 90 s until plan [writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md), raised for the full-length play; without the opening and the closing, `lengthForLimits`, so the frame format v5 added never makes a story that played before too long), below 30 s only warns. A stage set's play-through keeps 90 s (`ScriptLimits.maxPlayThroughLength`). Steps, transitions, voices, scales, counts, canvas items and travel are bounded too.
- **Scene order:** transition → travel (if any) → timeline. The show opens with the script's `opening` over the first scene (whose own transition isn't played; a `Pan` is not allowed there) and ends with its `closing`.
- **Pan carry-over:** the camera moves toward a direction (left, right, up or down); roles on stage at the end of the previous scene that are also in the new scene's `onStage` stay visible and glide to their new placement; other old roles leave with the old view, other new roles arrive with the new one. A pan into a travel scene pans to the travel's tile.
- **Travel:** the scene opens on the tile, which scrolls toward its direction for `screens` repeats and stops on the scene's backdrop; the `travellers` (placed roles) stay mid-stage and walk in place, the scene's other placements arrive with the backdrop. `during` steps start with the scroll; the travel ends when both have ended.
- **Stage state:** each scene starts from its `onStage` placements; `during` steps, then timeline steps change it (`EnterStep` adds, `ExitStep` removes). During a travel only the travellers are on stage. Entering a role on stage or acting with a role off stage is an error; a role speaking from offstage is a warning. Children of a `TogetherStep` are checked against the state before the group and their enters/exits apply after it; a group has 2+ children, no nested group, at most one line and one child per role. Every role reference must be in the cast; an unknown role reports only `unknownRole`.
- **Issue order:** script-level issues (in `ScriptIssueKind` order), then per scene: scene-level issues, then parts in `ScenePart` order, items and steps by index, children in order.
- **Lights (v5):** at most 24 lighting steps and 2 toolkit uses (washes, custom particles) a scene, 12 renderer variants (`tooManyLightingSteps`); the toolkit's ranges and a budget of 150 particles alive (`parameterOutOfRange`); look ids by form (`malformedLookId`); a light on a role not in the cast is `unknownRole`, on a role off stage the warning `lightTargetNotOnStage`; a cross-fade as the opening or closing is `crossFadeNotBetween`.
- **Length estimate:** the opening and closing by their pace, plus per scene transition duration (not the first scene's) + travel phase (the longer of the scroll and its `during` steps) + timeline steps. A line takes its word count at 150 words per minute times the speaker's voice speed; a together group takes its longest child; a look step its pace, the other lighting steps none; every other step takes its duration.
- **Effects (v6, [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)):** `EffectId` (`effect_id.dart`: `category[:word…]`, one to five segments of `[a-z][a-z0-9]*(-[a-z0-9]+)*`, at most 80 characters; `EffectIds` the ones the script and the migration name), `EffectSettings` (at most 12 named words or finite numbers; `more` keeps unread words), `EffectVocabulary` / `EffectCategory` / `EffectEntry` / `EffectSettingSpec` / `EffectDetail` (`effect_vocabulary.dart`, filled by the theater through `LookVocabulary.effects()`) and the one pure resolver `resolveEffect(words, vocabulary)` → `ResolvedEffect` (`effect_resolution.dart`: the most specific known id, trimmed from the right, the tail read as details, setting values (a named value holds against a detail's preset wherever it stands; an alias phrase's own words that are details of its definition count too: "starry sky"), `name:value`, `lightsource:<word> [n]`, strength, place, speed and colour words; how it resolved, `ResolvedHow`, and the unknown tail), used by the writer's mapper and the stage. Validation checks an id's form (`malformedEffectId`), settings' form, a target's role, the peek's off-stage rule (`peekOnStage`), `duration` ≤ 60 s and strength 0..1. A stage effect's timeline length is the effect fade (1 s) except the bursts the script names (`magic:sparkle` 2.4 s, `weather:thunder` 1 s, `shadow:passing` 2.5 s, plan [shadows](../plans/m4-single-shadows.md)) or its `duration`; an end no time. An effect of the category `shadow` may name a cast role that is not on stage (`StageEffectStep.mayTargetOffStage`: the monster's shadow before the monster; validation then checks only that the role is in the cast; every other effect's role must be on stage; ADR-0030 amendment "Shadows"). Every stage and figure effect the writer can name, with its settings, is listed in the [effects catalog](../effects-catalog.md). A figure effect lasts its kind's length unless given one; a kept pose lasts until `rest`, the next figure effect of the role or the scene end. Any stage effect may play around a role (`effectTargetNotAllowed` went with v6).
- **Texts:** stored limits in code points: a role name 1,000, a line 2,000, a stage wish 2,000 (`textTooLong`).
- Whether a referenced figure or drawing exists is checked by the other parts of `stories` against the library, not here. Rendering details (image fit, tile seams, sprite sizing) belong to the theater.

**Internal layout:** `domain/` only, runs under plain tests (`test/features/stories/script/`): `story_script.dart` (script, cast, scenes, ids), `backdrop.dart` (backdrops, transitions, travel), `scene_look.dart`, `look_id.dart`, `look_vocabulary.dart`, `lighting.dart` (targets, the toolkit's specs), `timeline_step.dart`, `script_limits.dart` (limits, timing defaults), `script_length.dart`, `script_validation.dart`, `script_edits.dart`, `script_texts.dart`.

### Model
Scene structure:
```mermaid
classDiagram
  direction LR
  StoryScript "1" *-- "0..6" CastMember : cast
  StoryScript "1" *-- "1..6" Scene : scenes
  StoryScript --> StoryLook : look
  StoryScript --> Change : opening, closing
  Scene --> SceneLook : look
  SceneLook --> LookId
  CastMember --> Voice
  CastMember --> FigureRef
  Scene --> SceneTransition : transition
  Scene --> Backdrop : backdrop
  Scene *-- Placement : onStage
  Scene --> "0..1" Travel : travel
  Scene *-- TimelineStep : timeline
  Travel --> Backdrop : tile
  Travel *-- TimelineStep : during
  SceneTransition <|-- Cut
  SceneTransition <|-- Change
  SceneTransition <|-- Pan
  Backdrop <|-- ImageBackdrop
  Backdrop <|-- CanvasBackdrop
  Backdrop <|-- ScreenBackdrop
  ScreenBackdrop --> ScreenRef
  Placement --> "0..1" FigureRef : figure
  Travel --> RoleId : travellers
  ImageBackdrop --> DrawingRef
  CanvasBackdrop --> Fill
  CanvasBackdrop *-- BackdropItem : items
  BackdropItem --> FigureRef
  ValidScript --> StoryScript : validated
```

Timeline steps:
```mermaid
classDiagram
  direction LR
  TimelineStep <|-- SayStep
  TimelineStep <|-- EnterStep
  TimelineStep <|-- ExitStep
  TimelineStep <|-- MoveStep
  TimelineStep <|-- WaitStep
  TimelineStep <|-- GestureStep
  TimelineStep <|-- TogetherStep
  TogetherStep *-- TimelineStep : steps
  GestureStep <|-- BounceStep
  GestureStep <|-- WiggleStep
  GestureStep <|-- SpinStep
  GestureStep <|-- FlipStep
  GestureStep <|-- ScaleStep
  GestureStep <|-- FigureEffectStep
  GestureStep <|-- TransformStep
  TimelineStep <|-- StageEffectStep
  TimelineStep <|-- StageEffectEnd
  TimelineStep <|-- LookStep
  TimelineStep <|-- GlowStep
  TimelineStep <|-- FocusStep
  TimelineStep <|-- LightStep
  TimelineStep <|-- ParticlesStep
  TimelineStep <|-- WashStep
  TimelineStep <|-- LightingEnd
  GlowStep --> LightTarget
  LightStep --> LightTarget : from, to
  ParticlesStep --> "0..1" ParticleSpec : spec
  WashStep --> WashSpec
  LightTarget <|-- RoleTarget
  LightTarget <|-- PointTarget
  LightTarget <|-- LightSourceTarget
  LightTarget <|-- FigureTarget
  TransformStep --> FigureRef : to
  SayStep --> Speaker
  Speaker <|-- Narrator
  Speaker <|-- RoleSpeaker
  SayStep --> ClipRef : recording
```

## Playwright (part)
Plan [craft-cards](../plans/m5-story-quality-3-craft-cards.md) (2026-12-26),
[ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decision 2. `playwright` is the role that plans,
writes and edits the play. It owns the **craft cards** and, since plan
[writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md) (2026-12-28), **the plan, the play and the port that
writes them** ([The play](#the-play-plan-writer-pipeline) below), while `writing` stays the write path and the
staging. It uses the part `script` only (`StoryMood`, `LookId`, `StoryScript` for a script read back as a play), so
the deal takes its own `CardPicks`, not a `StoryBrief` (the brief is `library`'s), and the play its own
`PlayCommission`, not a `StoryRequest` (the request is `writing`'s, which builds the commission from it).

**Entry:** `lib/features/stories/playwright/playwright.dart` (`CraftCard`, `CardKinds`, `CraftDeck`, `CardPicks`,
`DealtCards`, `dealCards`, `surpriseIdea`, `ToneLooks`, `moodLooks`, `craftDeckProvider`; the fact cards' `FactCard`,
`FactSubject`, `FactDeck`, `matchFacts`, `mostFacts` and `factDeckProvider`; the play's types, checks
and port, `writePlay`, `WriteProgress`, `playwrightProvider`, `writerStepsProvider`); the model entry
`playwright_model.dart` exports the same without the providers, for the other parts' `domain/`. Used by `writing` (the
request, the pipeline), `maker` (the chips, "Surprise me", the progress) and `one_tap` (an idea without a prompt, the
progress).

**The card file:** `assets/stories/playwright/cards.json`, format `kritzel-theater.story-craft`, version 3 since plan
[new-cards](../plans/m5-story-quality-7-new-cards.md) (version 2 since plan writer-pipeline, version 1 before; an
older file still reads), described
by `playwright/data/schema/story-craft.v3.schema.json` (draft 2020-12; `…v1…` and `…v2…` kept). One file with cards of open kinds
([ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md),
[ADR-0028](../architecture/adr/0028-looks-are-data.md)): a new tone is one file change. A card has its `kind`, its
`id` (stable: a story's brief stores it as a plain string; unique within its kind), `labels` by language (`en`, `de`;
in the file, not in the `.arb` files, as the looks' are), the `text` the writer is sent (English) and, for a tone, the
story `mood` it sets (funny → cheerful, exciting → exciting, spooky → spookyButKind, the rest → calm) and the `looks`
it starts from (mood look, weather, time, a note, the effect variants: ids of the theater's look definitions).
Version 2 adds the playwright's prompt cards, which no family picks: the craft core (kind `core`), an audience card
each for `child`, `teen` and `adult` (kind `audience`; an audience without its own card, `little` on this deck, gets
the child's), a language card for `de` and `en` (kind `language`) and seven step cards (kind `step`: `plan`, `play`,
`planAndPlay`, `edit`, and the lengths `lengthShort`, `lengthLittle`, `lengthFull`). Versions 1 and 2
held 8 tones, 7 genres and 25 story ideas (kind `idea`; the brief's field is still `seed`), every text
word for word what the Dart constants held (round 2's texts and four new ideas, plan modifiers-round-2,
[evaluation](../evaluations/story-modifiers.md#round-2)). **The order of the cards is the order of the chips.**

**Version 3, the study's deck** (plan new-cards, Decisions 1, 4, 14 and 15): the deck the craft study wrote and
round 1b of the [story-quality evaluation](../evaluations/story-quality.md) kept
(`test/eval/story_quality/cards/cards-2.json`; a test holds the shipped file equal to it, card by card, except the
steps `play`, `planAndPlay` and `edit`, which stay plan writer-pipeline's). 56 cards:

| Kind | Cards | Who gets it |
|---|---|---|
| `tone` | 9: the eight of before and `sarcastic` ("Sarcastic" / "Sarkastisch"; mood `cheerful`, `funny`'s start looks, the flat variants of `unbearablyBoring` on call) | a story that picked it, or "Surprise me" |
| `genre` | 8: the seven of before and `narrated` ("Narrated play" / "Erzähltheater": the narrator tells, the figures act without words) | a story that picked it |
| `idea` | 25, as open premises | a story that picked it, or a tap without a prompt |
| `core` | 1: the craft every play is written by | every play |
| `audience` | 4: `little`, `child`, `teen`, `adult` (an unknown audience gets the child's) | by the story's audience |
| `language` | 2: `de`, `en` | by the story's language |
| `step` | 7: `plan`, `play`, `planAndPlay`, `edit`, `lengthShort`, `lengthLittle`, `lengthFull` | by the pipeline's step |

A tone or a genre may say more to one audience (all three optional, and kept on a card of any kind):
- `byAudience`: a text added to the card's for that audience (`CraftCard.textByAudience`; five tones and three
  genres have one for `little`, `sarcastic` one each for `child`, `teen` and `adult`);
- `insteadFor`: a text in place of the card's own and its notes for that audience (`sarcastic` for `little`: a
  narrator who is kindly wrong, no irony);
- `devices`: the ids of the card's **device notes**, files `assets/stories/playwright/devices/<id>.md` (nine: a
  device in our own words, with where it comes from; nothing quoted, Decision 6). The loader reads the text after
  "Device:" and hands the notes to the deck; a note that is missing is a deck note (ADR-0026) and the card is sent
  without it.

`CraftDeck.textFor(card, audience)` is the text a story is sent: the card's text, what it adds for the audience and
its device notes, or the text it has instead. The playwright's wish sheet uses it (`prompts/play_prompts.dart`).
`WriteStory` asks the audience once per write, change round and estimate and hands every writer the request as that
audience reads it (`StoryRequest.forAudience`, which swaps the dealt cards for `CraftDeck.cardFor`'s): the stager's
sheet and the single-call writer then say what the playwright says. A request that would pass the input limit with
those texts stays on the common ones (the playwright still reads the audience's from the deck).

**Names in a play** (plan new-cards, the names check; [evaluation](../evaluations/story-quality.md), "The birthday
drawing"): the step card `play` tells the playwright that a listed name that only describes ("Kind in Grün", "der
Hund") is no name: it is written in the story's language, a figure that carries the story gets a short given name
and a trait, and stage business says once who it is, with the listed name in quotes, before its first speech. The
stager casts the figure under that name, so it is the role's name in the script (`cast[].name`; no format change),
and the quoted listed name keeps the figure in the stager's sheet (`figuresNamedIn`). The play reader
(`readPlay`) keeps a name alone on its line waiting for its words across stage business. The
labels families see for the old tones, genres and ideas are unchanged, and so are their ids, moods and start looks
(a test compares them with plan craft-cards' constants).

**Reading** (`decodeCraftDeck`, ADR-0026): an unknown key is kept (the file's in `CraftDeck.extras`, a card's in
`CraftCard.extras`) and reported in `CraftDeck.notes`; a card of a kind this version doesn't know needs only its kind
and id, is kept with all it carries and is dealt to nobody; a mood word this version doesn't know is kept and the
writer picks the mood; a file of a newer version is read as far as it is understood. `encodeCraftDeck` writes
everything back. A **broken file is refused whole** (`CraftDeckFormatException`: not JSON, another format, no version,
no card list, a card without a kind or id, a tone, genre or idea without both labels or its text, a wrong type, a
card defined twice), unlike the looks, where a broken definition is skipped: the cards are the writer's instructions,
and a story written from half of them would be another story. Round 1 dropped the kinds `spice` and `exemplar`
(plan new-cards, Decisions 6 and 7); fact cards have their own file ([Fact cards](#fact-cards-plan-fact-cards)).

**The deck and the deal** (pure): `CraftDeck` holds the cards in the file's order, unmodifiable (`tones`, `genres`,
`ideas`, `ofKind`, `card(kind, id)`). `dealCards(picks, deck, [pick])` gives a story's `DealtCards`: today exactly
what it asked for, its tone, genre and idea; an id the deck doesn't hold is listed in `DealtCards.unknown`, stays in
the brief and is left out of the request. With `CardPicks.surprise` the idea is another one than the picked, chosen by
`pick` (an index below the count: a random one in the app, a fixed one in tests); `surpriseIdea(deck, current, pick)`
is that for "Surprise me" and for "One idea, one tap" without a prompt.

**Loading:** `craftDeckProvider` (a `FutureProvider`) reads the shipped file from the asset bundle once per app run
(`loadBundledCraftDeck`) and is the one way to the cards. "Make a story" shows a progress wheel in place of the chips
until the deck is there; the writer's request (`StoryMaterial`) and `OneTapStory` take the deck as a function and
read it per request. A file that can't be read is the provider's error: no chips, and a write fails as it does
without the theater's looks. Widget tests override the provider with the deck read from the file
(`test/features/stories/playwright/craft_deck_fixture.dart`: `craftDeckOverrides()`), since a widget test's fake
clock doesn't wait for the asset bundle.

**What a change of the cards may not move** (`test/features/stories/playwright/request_golden_test.dart`): every
tone, genre and idea of plan craft-cards' deck (the old constants, `old_story_modifiers.dart`) is still there by id,
label, mood and start looks, in its order, with the new ones last, so a brief that stores an old id still works and
the chips stand where they stood. The SHA-256 of the single-call writer's whole request text per card, language and
a few combinations (`test/fixtures/stories/playwright/request_goldens.json`) is written again by a plan that changes
the texts on purpose (`KRITZEL_UPDATE_REQUEST_GOLDENS=1`; plan new-cards did). `request_size_test.dart` holds the
play step's request for the largest deal of every audience under 9,000 characters, and with the two longest facts
under 9,700 (the German deals pass 9,000 by the facts' room; the little ones' largest is about 9,600).

### Fact cards (plan fact-cards)
Plan [fact-cards](../plans/m5-story-quality-8-fact-cards.md) (2026-12-29); the checking record is
[Fact cards](../evaluations/fact-cards.md). A story may be given up to two **checked true facts** about what is in
its drawing; the app never asks a model for a fact, and the step card `play` tells the playwright that, apart from
the family's own words, nobody states a fact about the real world as true unless it stands under "True facts you
may use" (none from memory).

- **The file:** `assets/stories/playwright/facts.json` (format `kritzel-theater.story-facts`, version 1, schema
  `data/schema/story-facts.v1.schema.json`): 180 facts and a synonym table of 230 subjects. A fact has an id, the
  subjects it fits, its text in German and English (at most 140 characters), the audiences it suits (`little`,
  `child`, `teen`, `adult`; without a list: from `child` up), the tone and genre cards it suits best (`fits`), a
  one-line `hook` (English, a suggestion on how a play could use it, never shown or spoken), two sources of
  different organisations and the day both were read. A subject lists what it is called in each language (whole
  words and their other forms) and the tags that mean it (`kind:cat`, `lightsource:moon`).
- **Reading** (`decodeFactDeck`, ADR-0026): the app keeps what the deal needs (`FactCard`, `FactSubject`,
  `FactDeck`); the sources, the date and the groups are for the people who keep the list (the guard test
  `fact_cards_guard_test.dart` and the record read them). An unknown key, a subject a fact names that the table
  doesn't hold, and a newer version are reported in `FactDeck.notes`; another language's words are kept; an
  audience or a fit this version doesn't know is kept and matches nothing. A **broken file is refused whole**
  (`FactDeckFormatException`): these are told to children as true, and half a list is not the list that was
  checked.
- **The match** (`matchFacts(figures, language:, deck:, random:, audience:, fits:)`, pure): a fact matches when a
  figure names one of its subjects, by a whole word or run of words of its name or of what it is, in the story's
  language, or by a tag (a tag the table names, the word of its `kind:` tag, read in English in every story, or a
  tag of the family's own; a colour, style or setting tag's word names nothing; a figure's light word counts as
  its `lightsource:` tag). The table's `setting:` tags match nothing yet: the match reads figures, not places. Words are compared whole, the longest run first ("Starfish"
  and "sea star" are the starfish, never also the star). The family's own figures are read; the library's
  candidates only when there are no others. Only facts that suit the story's audience are dealt (an audience this
  version doesn't know reads as `child`); among the matching ones a fact whose `fits` names the story's tone or
  genre comes first, and a seeded random picks among equals. At most two (`mostFacts`), never two on one subject,
  never two that share a matched word or tag (the German "Eis" is ice and ice cream); with no match, none.
- **The deal and the commission:** `DealtCards.facts` (and `PlayCommission.facts`) hold a story's facts; their ids
  are what a story records of them (plan story-keeps-its-making stores them). `writing` deals them when it builds
  the commission ([Writing](#writing-part), "The commission").
- **The prompt** (`prompts/play_prompts.dart`): the wish sheet lists them after the cards under "True facts you may
  use (each was checked; let at most one matter, or none; add nothing to it and change nothing in it):", each in
  the story's language with its hook as "an idea for it, yours to ignore". The craft core's rule 11 says how a fact
  is used (once, in passing, never as a lesson). The edit step, where it runs, is given the facts' texts so that a
  rewrite keeps a checked fact's meaning, and a change round's task says the same of a fact that stands in the
  play. A fact is the list's text, not the family's: it is not among the
  texts the language check labels, and a test holds that no fact has a word the check blocks for an audience it
  suits.
- **Loading:** `factDeckProvider` reads the shipped file once per app run (`loadBundledFactDeck`);
  `storyMaterialProvider` hands it to `StoryMaterial`. A file that can't be read fails the write visibly, like the
  craft cards. Widget tests get it with `craftDeckOverrides()`.

### The play (plan writer-pipeline)
Plan [writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md) (2026-12-28),
[ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decisions 1 to 4. A story is written as a play
first: plain text with a title, spoken lines under their speakers, stage business in square brackets and `---`
between scenes, none of the stage grammar.

- **`PlayCommission`** is what the playwright is asked: the language, the audience id, the family's wish and own
  lines, the dealt cards, the figures as the play names them (name, what it is, summary, size, tags, `part`:
  `character`, `thing` or `scenery`, a hint and never a limit, since every figure may be given lines; "makes
  sounds": a mark that it has a noise of its own; ADR-0015, the reversal of 2026-12-29; optional), the places in plain words with their lights, the length (`PlayLength`: `short`, 60 to 90
  seconds, the default; `full`, two to three minutes; `little`, 45 to 60 seconds, every play for the little ones
  whatever was asked), and the texts the language check names when it flags the request. No id, position or stage
  vocabulary: those are the stager's.
- **`StoryPlan`** (premises, the obvious one, the choice, want, obstacle, turn, cost, last image, the running
  element, voices, beats, title; `plan_text.dart` reads its labels in English and German, keeps an unknown label
  and reports a plan without beats or a title) and **`Play`** (title, scenes of `PlayLine` and `StageBusiness`;
  `lines`, `words`, `text`, and `numberedText` with every spoken line numbered `L1`, `L2` … for the stager).
- **The play's reader** (`play_text.dart`, `readPlay`) is lenient and drops nothing a model wrote: Markdown marks
  go, a line that is no speech is stage business. A line without a speaker right below a speech is that
  speaker's next line (a verse runs on), the lines below a name alone on its line are that speaker's; a line read
  the first way is a guess and is reported to the repair. A heading without brackets ("Scene 2: At the pond") is
  stage business, never a spoken line.
- **The checks** (`playProblems`, pure): an own line of the family's missing or changed, or said by somebody it
  was not given to (`misgivenOwnLines`, [ADR-0044](../architecture/adr/0044-every-own-line-has-a-speaker.md): a
  speaker the commission does not list is not flagged, the play may rename), more words than the
  length band's most plus 15 %, fewer than half its fewest (not for a play around the family's own lines), a
  thing without a voice that speaks, more than six speakers or scenes, a figure speaking when the commission has none.
  None blocks: the play is asked again once with the problems named and kept when the second answer is no better.
  A kept play beyond the stage's limits is brought within them before it is staged (`stageable`, every word
  kept): the scenes after the sixth join the sixth, and the lines of the figures beyond six speakers (those with
  the fewest lines) are told by the narrator. A figure is called in a play by a name a play can write before a
  colon (`playName`: no colon or bracket, at most 40 characters).
- **The port `Playwright`**: `planAndWrite` (one answer with the plan, a line `=== PLAY ===` and the play),
  `plan`, `write`, `edit` (the cold edit, off), `revise` (a change round: the old play, the plan when the session
  has it, the family's requests), `estimateCostUsd` and `maxCostUsd`. **`WriterSteps`** says which steps write a
  story: `pipeline` (round 1's confirmed variant C: plan and play together, no edit), `planPlayEdit`,
  `singleCall`. Each result carries a `StepReceipt` (model, cost, sends, the audience and whether a parent's extra
  rules applied); every failure is a `PlaywrightProblem` with its receipt.
- **The adapter `OpenRouterPlaywright`** sends text requests on `ai_access`'s gateway, slot `writer`
  (`AiRequest.text`, a cap on the answer's characters, the check above with the gateway's one repair), under the
  gateway's audience preamble; the prompts are built from the deck's cards (`play_prompts.dart`: the craft core,
  the audience and language cards, the step card with the length, then the commission). A request or an answer
  the language check flags is `PlaywrightUnsuitableRequest` (with the flagged commission texts) or
  `PlaywrightUnsuitableAnswer` (with the play it holds).
- **`writePlay`** (`write_play_use_case.dart`, pure) runs the play's steps for `WriteStory` and reports each as a
  **`WriteProgress`** (`ProgressDealt` with the cards, `ProgressPlanned` with the title, `ProgressPlayed` with the
  first line, `ProgressEdited`, `ProgressStaged`); it stops between two steps when the caller no longer waits.
- **A script read back as a play** (`play_of_script.dart`): `playOf(script)` for a change round and
  `spokenLinesKept(play, script)`, the check that the stager changed no spoken word. `isStagingRequest` is the
  small rule on a change request's words (a staging word as a whole word with its endings, no story word, no
  quoted text, at most six words, and besides staging and small words at most one other: whom it is about).
  "Morgen hat der Hase Geburtstag" names a time of day and is a story wish.

## Writing (part)
Plan [script-author](../plans/m4-story-writing-5-script-author.md) (2026-12-19). The writer turns a story's brief
(`StoryBrief`: the family's prompt, own lines, tone, genre, story idea, chosen stage sets and figures) into a valid
script of format v3, and changes a written story in a round. The part has no screens: "Make a story", the review,
"Translate this story"'s screen, the doors and the trip are the part [`maker`](#maker-part)'s (plan
[story-maker-part](../plans/m4-single-story-maker-part.md), 2026-12-23).

**Request (text only, Decision 3):** `StoryMaterial` reads what the brief names (the stage sets as stored now, gone
ones left out; per figure, chosen or placed on a chosen screen, its name, default role, "makes sounds", what it is, its
summary, size class, tags, how it is drawn, start size and its drawing's title, `style:` and `technique:` tags; a chosen
figure gone from the library is left out) and `buildStoryRequest` builds the `StoryRequest`: places `p1`, `p2` … (the
screens in path order, with the way in, what stands on them and what is painted into them) and figures `f1`, `f2` …
(chosen first, then placed), opaque ids the answer echoes; no library id, no image, no system mark leaves the device.
The wish names the prompt (or asks the writer to make one up), the own lines, the dealt craft cards as label plus text
(`Tone (how the story feels): <English label>. <text>` …; [Playwright (part)](#playwright-part)), the tone's mood and the story's language (`de` or `en`,
whatever the inputs' language). An input over `maxStoryInputCharacters` (12,000 since plan effects-round-2, 11,000
before; the instructions grew to about 9,500 characters with the effect rules of LLM format 3, and both share the
gateway's 22,000, 20,000 before) is `StoryRequestTooMuch`: the family picks fewer. `suggestedLook` hints crayon when most chosen drawings are drawn with crayons, pencils or felt pens.

**Looks in the request (plan [writer-looks](../plans/m4-lighting-looks-6-writer-looks.md), Decision 1):** `StoryMaterial`
takes the `LookVocabulary` port (`script`; `storyMaterialProvider` watches `lookVocabularyProvider`, wired to the
theater's `TheaterLookVocabulary` by `appOverrides()`; unwired it throws, so a write fails visibly as
`WriteFailed(failed)`) and reads every axis into `LookChoices` (`StoryRequest.looks`) before the candidates.
`describeLookChoices` (`writing/domain/look_choices_text.dart`) lists them: weather, time of day, mood look, season,
the wash and particle presets, the glow colours, the variants per effect; every id always, the definitions' writer
hints while the text stays within `lookChoicesCap` (2,600 since plan effects-round-2, before 2,400; since plan [writer-lights](../plans/m5-lights-stage-8-writer-lights.md) the shipped looks take 2,579 with every time of day offered and its hint one short clause: its light's colour and side, "Low golden light from the right, long shadows."; `day`'s says "a morning, afternoon or goldenHour often tells more").
Each place lists its screen's lights (`screenLights` of `stage_sets` through `lightLookupProvider`: "lamp; window 1
(glows at night); window 2": an optional window of a place glows by itself at dusk and at night, owner, 2026-12-31; any other
optional light, and a figure's window, says "(optional: glows only with a glow step)"; a word outside the theater's kinds as `otherLight`, numbered as the
stage numbers it). Drawn sky bodies suggest a time (owner, 2026-12-31: "stars and moon are a hint that the time of
day is probably night"; `skyTimeHint` in the part `script`, the one rule the theater's automatic shows use too;
`StoryPlace.skyTime`): a place whose picture shows a moon or stars and no sun
says night; a sun says day, which a scene has anyway; both, or neither, say nothing. The request tells the writer
beside such a place's lights (`skyNightNote`, 74 characters, in the stager's request and the playwright's
commission: "Drawn moon or stars: a night scene, unless the play wants another time."), and the answer's mapping
(`sceneLookOf`'s `defaultTime`) gives a new scene on that place the night only when its look names no time and no `sunny` weather, or it has
no look; a time the writer names always holds, a change round never turns an existing scene to night, and the
playwright's note is decided over a stage set's places together. A story from the family's own lines takes the same
way (the writer stages it), so its scenes have the hint too. The place's default before this was the day in every
case. Each figure lists its light and glow words (`FigureFacts.light`,
`glow`, out of its tag list). The tone's start looks (`ToneLooks` on each tone card, `looks` in the card file: weather,
time, mood look, variants; `moodLooks` for a mood without a tone; both the part `playwright`'s) go into the wish; for one own place and no prompt
the wish asks for two or three scenes there (Decision 9, the owner 2026-12-22).

**Effects in the request and the answer (LLM format 3, plan [effects-round-2](../plans/m4-single-effects-round-2.md),
T10; [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md)):** `StoryMaterial` also reads the
theater's `EffectVocabulary` (`LookVocabulary.effects()`) into `StoryRequest.effects`; `describeEffectMenu`
(`writing/domain/effect_menu_text.dart`) writes it after the looks, by category with the words below each (the ids
written compactly, `weather: … storm, storm:rain …`), the settings with their words, and hints only while the menu fits
`effectMenuCap` (1,470 since the night's stars of 2026-12-30, whose settings `stars`, `shine` and `starlight` take the shipped menu to 1,464; 1,400 since plan [writer-lights](../plans/m5-lights-stage-8-writer-lights.md), 1,250 since plan [shadows](../plans/m4-single-shadows.md); the menu was 1,395 without hints then, with the light sources `torch`, `cool` and `lightning`, the shapes `side` and `patch`, the settings `kelvin`, `from left/right/above` (a free setting's word meanings are listed), `radius` and `beam` and every time's state). The evals' largest request was 11,997 of `maxStoryInputCharacters` 12,000 and the longest instructions with the largest input 21,989 of the gateway's 22,000 at plan writer-lights; measured again on 2026-12-30 (`story_eval_dry_run_test.dart`), the longest request text is 21,316 of 22,000 with the stars' settings (21,246 before). An addition to the request still needs a look at both limits. At these caps the menu shows no effect's hint: its ids and settings only. A figure's light is named `lightsource:<word>` with its
colours. The instructions carry the effect grammar (an id from general to specific, then plain words), the light rule
(plan writer-lights: "Light has a source and a side; name them": every light gets a tint, a source (`lightsource:<word>`, a role, `scene` for indirect light, `sky`) and its side (from left, right or above); a light never darkens; darkness from the night, `dark:room` or a change to it; `dark:pitch-black` only when the story needs total darkness), the shadow
sentence (plan shadows: a figure's own shadow comes by itself from a placed light; `shadow:looming` for a big shadow of
a role, also before it comes in, `shadow:passing` for one sweeping across, `shadow:area` for a dark patch,
`shadow:none` for none) and the states-vs-changes rule (a state before the scene's first line, a `transition:` at the line where the light changes). The
mapper (`writing/data/llm/effect_mapping.dart`) resolves every effect and end text with `resolveEffect`: strength words
when `strength` is normal (soft/gentle → 0.3, strong/heavy → 0.9), speed words when `seconds` is 0, place, tint and
setting words, `lightsource:<word>` → the step's `source` (`scene`/`sky` → `AmbientSource`); on a light (and only there) `from <role>`, `from <a light of the place>`, `from scene` and `from sky` name the source too (the stage reads only a side from `from`), `2800K` is `kelvin:2800` and "beam visible" sets the shape `beam` (plan writer-lights); a light that names `light:torch`, `light:cool` or `light:lightning`, a Kelvin, a radius, a side or a beam's width stays a light effect (a directed `LightStep` holds none of them); a transition's "from right" is a wipe toward the left; a state before the first
line becomes the scene look's time, later a `LookStep`; a light with `shape beam`, a source and a target a `LightStep`;
`wiggle` on a role a `WiggleStep`; a bare category in an `end` ends the category. An unknown id is kept and reported as
the AI wish kind `effect`, an unread word kept in `settings.more` and reported as `effectTail` (ADR-0029). The answer is
written back with ids, strength words, `lightsource:` and `name:value` settings (round trip tested); the format 2 words
stay aliases in the definitions.

**Modifiers (Decision 16):** the tones, genres and story ideas are craft cards since plan
[craft-cards](../plans/m5-story-quality-3-craft-cards.md): data of the part `playwright`
([Playwright (part)](#playwright-part)). `StoryMaterial` reads the deck once per request (`craftDeckProvider`, passed
in as a function) and `buildStoryRequest` takes it (`deck:`, required) and deals the brief's tone, genre and idea from
it.

**Own lines (Decision 4; [ADR-0044](../architecture/adr/0044-every-own-line-has-a-speaker.md), plan
[own-lines-speakers](../plans/m5-single-own-lines-speakers.md)):** the brief's own lines are rows with a speaker
(`OwnLine`, `LineSpeaker`, in `library/domain/own_line.dart`). `askedLines(request)` (`domain/own_lines.dart`)
resolves each speaker for the request (`AskedLine`, `AskedSpeaker`): a figure by its ref to the name the request
gives it, a name without a ref by the name itself, an unknown kind as "anyone". The instructions ask for the lines
word for word and by speaker (`- Name: words`, `- narrator: words`, `- one of A, B (you choose who fits): words`,
`- any figure (you choose who fits; the narrator only when no figure is on stage): words`); `lostOwnLines` checks
each appears verbatim and in order, `misgivenOwnLines` that the role that says it shows one of the speaker's figures
(a name without a ref is matched by the role's name; a line for anyone may be the narrator's only while no role is on
stage). Words that are said more than once count for the right speaker where they can (`linesSaidAt`, in
`playwright`). The single-call writer repairs a lost or misgiven line once; `WriteStory` checks the pipeline's staged
script the same way without a further send; what is left is `AuthorOwnLinesLost` (`lost`, `misgiven`, the story). A
story the language check flagged carries its misgiven lines too (`AuthorUnsuitableAnswer.misgiven`), named beside
"Show anyway". **A change round** asks for the lines as the story says them now (`ownLinesAsSaid`), so a speaker the
family kept is no mistake again, and spends no repair on who says a line (the family may have asked for somebody
else): it only tells. An own line is one line: a line break becomes a blank (`onOneLine`).
`parseOwnLines` and `ownLinesOf` (`Name: text`; `Erzähler:` / `Narrator:` or no name = the narrator) are the
notation of recipes and test matrices only (`library/domain`); no screen reads a line this way.

**The pipeline (plan [writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md), 2026-12-28,
[ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md)):** `WriteStory` writes a story in two paid steps:
the playwright's plan and play ([The play](#the-play-plan-writer-pipeline), slot `writer`), then the **stager**
(`ScriptAuthor.stage(request, play)`, slot `story`), which turns the play into the script below without typing a
spoken word.
- **The commission** (`play_commission_source.dart`: `commissionOf`) is built from the `StoryRequest`: the figures
  under the names the family gave them (never an id), the places with their lights, the wish, the own lines, the
  dealt cards, the story's audience (`currentAudienceProvider`'s effective one) and the length
  (`StoryToWrite.length`; null is short; nothing offers the full length to a family yet). It also deals the
  story's facts ([Fact cards](#fact-cards-plan-fact-cards)): `StoryMaterial` reads the fact deck and gives each
  request a seed (`StoryRequest.factDeck`, `factSeed`; a random one in the app), and `commissionOf` matches the
  request's figures for the audience, with the tone's and the genre's ids as the preference. One request deals
  the same facts for the cost estimate and the write; a change round is commissioned without facts (its play is
  written). The facts go to the playwright only: the stager's and the single-call writer's requests hold none.
- **Lines by reference (LLM format 4):** the stager's request shows the play with its lines numbered; a `say`
  step's `text` is `L4`, and `resolveLines` (`data/llm/line_references.dart`) fills in the words. A line named
  twice is kept once, one that names no line is left out (a number too long to be one too), a missing one is put
  back after its neighbour in its scene, lines out of the play's order are said in its order again by the same
  steps, the narrator's lines go to the narrator and a figure's to the role that speaks most of its lines; each is
  told to the stager in the gateway's one repair and counted in the story's `needs`, and none blocks. The one
  thing that blocks is a script that does not say every line of the play in order (`spokenLinesKept`).
  A staging-only change's cost estimate is taken from its own request (with the staging so far and the changes);
  a change round reruns the pipeline only for a story whose every scene speaks, and revises a play only when
  the stager has room for it.
- **The stager's instructions** (`stageInstructions`) are the writer's without the story-writing rules: the same
  stage, light, weather, effect and transition vocabulary and the same mapping (`from <role>`, Kelvin, beams, wipe
  directions). They add that what a line or the play's stage business shows is staged where it happens, and
  nothing is staged that the play doesn't show (round 1b's finding).
- **Sizes (review "Lights & stage" H2; the follow-up of plan writer-lights):** every request of the stage step has
  a budget per section within the gateway's 22,000 characters (`StageBudget` in `data/stage_requests.dart`:
  instructions 11,000 (10,718 used), the look and effect vocabulary 4,400 (3,979), the staging wish 600 (the tone's
  mood and start looks, at most 534), the play 2,400 or 4,400 at full length, the family's material the rest:
  3,600 or 1,600), and `test/eval/stage_budget_test.dart` fails when the longest instructions or the evals'
  largest inputs go over one, so a section that grows fails there and not at a family's. The room left is for
  what comes: format v7's brief, plan B's props, plan new-cards' deck (whose cards go to the playwright's request,
  not the stager's). The stage request leaves out what only the playwright needs (the family's wish and the
  cards' texts, the figures' tags); when the material is still too long the figures' sheet is cut in steps (a
  figure the play doesn't name without its description, a library candidate by id and name; then no
  description at all). A repair is counted
  without the answer it repairs: it sends a shorter sheet and, at last, the play's cues only, so the answer
  always has at least about 8,500 characters of room. A full-length play the stager has no room for is written
  short instead.
- **Progress, cost, cancel:** `write(story, progress:)` reports the `WriteProgress` steps (the maker's and the
  one-tap controllers keep them in order, `writeSteps`, for [the playbill](#the-playbill); `ProgressPlayed` carries
  the first line and its speaker). `estimateUsd` and `maxCostUsd`
  sum the steps, each with its repair; consent and the cost gate are asked once. When the caller stops waiting
  between two steps, the next step is not sent and nothing is stored (`WrittenLate(stored: false)` with the sends
  and their cost); inside the stage step a late story is stored as a draft, as before. `WriteFailed` and
  `WrittenLate` carry the sends and the cost so far.
- **A flagged play** (the language check found a word in the playwright's answer) ends the write as
  `AuthorUnsuitableAnswer` without a story: "Show anyway" has nothing to show, because the stager's request would
  carry the flagged words and the gateway refuses outgoing text with them. A flagged staging keeps "Show anyway".
- **Change rounds:** a request that only stages (`isStagingChange`) reruns the stage step on the story's own play
  (`playOf(script)`) with the staging so far and the requests; any other goes to `Playwright.revise` ("Scene n: …"
  for a scene's request), and the new play is staged. A story with steps this version doesn't know, or without a
  spoken line, changes with the round described below.
- **The single call stays** as the fallback until the final round confirms the pipeline: `writerStepsProvider`
  gives `WriterSteps.singleCall` in a build with `--dart-define=KRITZEL_WRITER=single` (or when a test or the
  developer lab overrides it), and `WriteStory` then writes and changes as before the pipeline.
- **The live check** (0.35 of 0.50 USD, [story-quality](../evaluations/story-quality.md), "The pipeline in the
  app: the live check"): 16 of 16 stories valid over the four audiences, no changed spoken word, no line
  reference wrong after the repair; median wait 19.5 s short, 36.0 s at full length.

**Writer (`OpenRouterScriptAuthor`, slot `story`; the single call, and with numbered lines the stager):** one request with the writer's format (`writing/data/llm/`,
format version 4 since plan writer-pipeline (the stager names lines by number), 3 since plan effects-round-2, 2 since plan writer-looks): title, mood, look (paper or crayon, Decision 13), the story's mood look,
season, opening and closing, outline, cast, scenes with ids, places and figures by their request ids, each scene's look
and transition, its toolkit (`washes`, `particles`: a name, a preset and a settings text), steps including `together`
groups, `end` steps and the lighting steps (`look`, `glow`, `focus`, `light`, `particles`, `wash`, with `to` and
`strength`; a target is a role, a figure, a place's light by kind and number, `sun`, `moon` or a point). The staging
part lives in `staging_format.dart` (schema parts, instructions) and `staging_mapping.dart` (answer ↔ v5); a
transition and a scene look are words (`"iris slow night dreamy"`, `"clear moonlitNight soft lightOn:mimi"`) and a
together's parts carry no `to` or `strength`, because Anthropic's structured outputs refuse a larger grammar; asked limits (title 40, role name 30, outline
summary 200, narration 160, dialogue 120, stage wish 160) in the instructions, stored limits as `fieldLimits`. The
instructions ask for an `end` step wherever weather or a light stops mid-scene (Decision 15); the scene's weather and
time are its look (no first weather step any more); "the story is king": the tone's looks are where the writer starts,
`neutral` only with a reason, optional lights glow only by a glow step, magic glows when the story makes a thing magic,
the toolkit sparingly; `thunder` and `rainbow` are stage effects, a variant id plays that variant. An older answer's
word transition (`fade`, `cut`, `pan`) still maps (`fade` to a paper fade, `curtain` to the night fade). A change
round sends the whole staging and holds back only steps this app can't show (`sentToWriter`, `sentPart`:
`OpaqueStep`s; a together without them, its one part alone when one is left); `keptThroughChange` puts those back
where they stood and keeps the scene's look only when the answer has none (an older answer). **Look ids
(Decision 4):** after mapping, `unknownLookIds(script, request.looks)` (`script/domain/look_choices.dart`) names every id
the vocabulary doesn't hold (a variant also of its effect kind; colours against the `glow` variants); these and the
mapping's staging hints (a light the place doesn't have) go into the one repair round and never block: left after it,
an id is kept (it plays as its axis's neutral look) and counted in the needs; in a change round only the answer's own
ids count. A repair round sends the answer without its unused fields (`compactAnswer`), so a long story still fits
the gateway's limit; a story whose only problems are hints and unknown ids is kept as written when its repair can't be
sent, fails or comes back worse (counted in the needs). A change round keeps the stored opening, closing, story look
and a changed scene's transition and look when the answer's words read the same (an iris point and unknown fields
stay, ADR-0026); a together's part carries no `to` or `strength`, so a change round sends such a lighting part as a
step of its own before the group. A toolkit entry is a preset or its own settings (a preset's values play). The mapping plays
what the format can't hold the nearest valid way (counted as needs; an unknown effect becomes a stage wish), maps sizes
over the figure's usual size (its placement, else its start size), a missing look to paper, and lets the tone's mood
win. The usual size is the one unit of every size the writer reads or writes (`usualScale` in
`writing/domain/story_request_text.dart`): the request shows a placed figure's size over it (`sizeOverUsual`: 1 where
it stands at its usual size, never its stage scale), the instructions call it size 1, and a start, entering or grow
size is multiplied by it (fix of 2026-12-30: the request showed the stage scale, and a writer that copied it played
the figure at its scale squared; `test/features/stories/writing/figure_size_test.dart`); an unknown place or figure is a problem. Flow (since plan
[provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md) the loop is `ai_access`'s gateway's: the
writer passes its check and its repair request): one answer, the gateway's one repair (the same request once more
for an answer cut off at the token cap or unreadable; the repair round with the problem list when the script breaks a
rule or loses an own line), then the writer's own domain repair when an own line is still lost, then
`AuthorInvalid` or `AuthorOwnLinesLost`; gateway failures one to one as `AuthorAiFailed`. Every problem after an
answer carries the last answer, the cost and the sends (paid for, never dropped); `AuthorOwnLinesLost` carries the valid
story without the lines. `estimateCostUsd` covers the
three sends of one tap (ADR-0016 amendment, review B7). `AuthoredStory` carries the script, title, language, outline,
the painted figures the story casts (`takenFromBackground`, Decision 8: the review asks before taking them out of the
background), the whole answer, the needs, the model and the cost, and what the AI asked for (`asked`: the
mapping's fallbacks as `AiWish`es through the privacy filter `wishOf`, [AI wishes](#ai-wishes-part)), which
`WriteStory` records in its `AiWishLog`.

**Change round (Decision 7):** `change(request, current, changes, title:)` sends the current story in the format with
the family's change requests (per scene or for the whole story); the answer holds the new outline and only the changed
and new scenes; `mergeChangedScenes` keeps every untouched scene as the same object, replaces changed ones, inserts new
ones where the outline puts them and drops removed ones; the merged script is validated (repair as above). Follow-up
requests list the places and figures the story uses in full and the others by id. A role keeps its voice unless the
answer names another voice word; two new scenes with the same number both stay. The merged story is checked against
the request's own lines: a change to one of them changes the brief first (prompt screen).

**Evaluation:** `test/eval/story_eval.dart` runs the app's builder and writer on the story spike's inputs (live, paid,
skipped in CI; dry run on a fake OpenRouter in every `flutter test`); the spike's committed records stay readable
through `test/eval/story_spike_records.dart`. Since plan writer-looks the requests carry the shipped looks and the real
photos' lights, and each job records its staging counts (`stagingCounts`, the unknown ids before and after the repair;
[evaluation](../evaluations/looks.md#written-plan-writer-looks-2026-12-22)).

**Story quality:** whether a story is good, not only valid, is measured by the harness in
`test/eval/story_quality/` (plan [quality-harness](../plans/m5-story-quality-1-quality-harness.md); test code only,
nothing in the app): code signals and a staging screen over any set of stories, a blind pairwise panel of judges
through the `ai_access` gateway, references and dull controls, a matrix of 60 cells, the owner's blind pairs and the
batch's budget ledger. Its dry runs on fake answers are part of every `flutter test`; the paid rounds are the batch's
later plans. Method and results: [Story quality](../evaluations/story-quality.md).

**Size (D9):** settled on 2026-12-23 by plan [story-maker-part](../plans/m4-single-story-maker-part.md) (review
"Lighting & looks" F1, the owner's decision of 2026-12-23): `writing` had 10,048 hand-written lines, past D9's mark of
about 8,000; the maker's screens and screen state (2,742 lines) moved to the part [`maker`](#maker-part), and `writing`
now has 7,283 (`find lib/features/stories/writing -name '*.dart' ! -name '*.g.dart' ! -name '*.steps.dart' | xargs wc
-l`), `maker` 2,790, `one_tap` 1,886. The next mark for `writing` is about 8,000 lines again, revisited by the
architecture review after the easy AI access batch, whose plan 1 (the gateway takes over the send-retry-repair loops)
lowered it first (the translator's adapter 92 lines). That review found `writing` at about 8,100 lines; the owner set
the next mark at **about 9,000 lines** (2026-12-26, plan
[review-fixes-easy-ai-access](../plans/m5-single-review-fixes-easy-ai-access.md)): 8,123 on 2026-12-26. The named next
cut was a part `translation` (→ `script`, `library`; the `StoryTranslator` port, `TranslateStory`, the translator's
adapter and its LLM format, about 590 lines), taken when `writing` reaches the mark or when the part `sharing` starts.
`story_request.dart` (859 lines) went under writer-looks' cap of 750 by moving its input text's rendering into the
`part` file `story_request_text.dart` (566 and 300 lines). Plan
[craft-cards](../plans/m5-story-quality-3-craft-cards.md) (2026-12-26) moved the modifier list (554 lines) out, into
the card file of the part [`playwright`](#playwright-part): `writing` had 7,560 lines, `playwright` 517. Plan
[writer-pipeline](../plans/m5-story-quality-6-writer-pipeline.md) (2026-12-28) put the play, its checks, its port,
its adapter and the play's steps into `playwright` (2,364 lines) and the stager, the line references, the request
budgets and the orchestration into `writing`: **8,974 lines, 26 below the mark**. The next addition to `writing`
(plan story-keeps-its-making's brief) needs the named cut first; plan playbill added nothing to it (the playbill
is `maker`'s). The marks are data since
plan [review-fixes-lights-stage](../plans/m5-single-review-fixes-lights-stage.md) (`sizeMarks` in
`architecture-rules.json`, reported by `scripts/check_boundaries.py`): `writing` 9,000, `story_request.dart` 750 and
`stage_sets` **about 10,500** (review H8, owner 2026-12-28; 9,509 lines on 2026-12-28), whose named next cut is the
stage set editor's screens.

The part [`translation`](#translate-this-story) was cut out on 2027-01-02: `writing` **9,653 → 8,940 lines, 60 below the
mark**, `translation` 694, `library` 5,782 → 5,898 (the versions' rules and the sent texts' places moved there, which
both use, so that `translation` needs no `writing`). The named next cut is a part `request` below `writing` (→
`script`, `library`, `stage_sets`, `playwright`): what the writer is asked, closed in itself and without an arrow back
(`story_request.dart` with its text, `story_request_source.dart`, `required_cast.dart`, `own_lines.dart`,
`library_candidates.dart`, `play_commission_source.dart`, `look_choices_text.dart`, `effect_menu_text.dart` and
`data/story_material.dart`: about 2,410 lines, which leaves `writing` at about 6,530).

**One write path (`WriteStory`, review E2, plan
[write-story-one-tap-part](../plans/m4-single-write-story-one-tap-part.md)):** the use case
(`writing/domain/write_story_use_case.dart`, ports `StoryRequestSource`, `ScriptAuthor`, `StoryLibrary`) that "Make a
story" and both one-tap ways call. `write(StoryToWrite)` builds the request (or takes the caller's), asks the writer,
collects the story's drawings, makes the draft (`draftOf`) and stores it (`Written`, with `saved: false` and the draft
when the store failed); a story that arrives after the caller stopped waiting (`waiting`, asked once the writer
answered) is stored quietly (`WrittenLate`); failures are `WriteFailed` (`tooMuch`, `author` with the writer's
problem, `failed`). `keep` stores a story the writer already wrote (without the family's lost lines), `change` runs a
change round (`Changed`, `ChangedLate` for the caller to place, `ChangeFailed`), `applyChange` applies an answer to a
story, `saveAgain` and `newVersion` store a draft or a new version. **The sources rule** lives only here: the pictures,
then the drawings behind the brief's stage sets, then those of the library's candidates the story uses
(`usedOptional`), each once in that order (a failing read of the candidates' drawings keeps the rest).

### Everyone plays (the writer)
Plan [one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md) (2026-12-30),
[ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md). The rules are pure functions in
`writing/domain/required_cast.dart`:

- **Who must play** (`requiredCast(request)`): with the session's `everyonePlays`, the request's own figures (not
  the library's optional candidates) that can act or move, without those in `leftOut`, in the request's order, at
  most `ScriptLimits.maxCharacters` (6); `beyondRequiredCast` are those past the limit, who stay in the picture.
- **Said to the writer:** the stager's request ends its material with one line, "Everyone plays: the family asks
  that each of these figures is on stage at least once …", naming them by id and name; the play's commission marks
  them (`CommissionFigure.mustPlay`), and the playwright's cast sheet has the same paragraph by name. A figure need
  not speak: being placed in a scene or entering counts.
- **Checked** (`missingCast(request, script)`, `castMissing`): a required figure is missing when no cast member with
  it is placed in a scene's start or enters.
- **One repair** (`WriteStory._withEveryone`): when someone is missing, the writer is asked once to bring them on
  (`everyonePlaysRepair`; a story of the pipeline is only restaged, so no spoken word changes). The repaired story
  is kept only when fewer figures are missing in it, with the first answer's title, outline, background figures,
  wishes and cost; otherwise, and when the repair fails, the first answer stays. `WriteStory.estimateUsd` and
  `maxCostUsd(language, everyonePlays:)` count that possible send.
- **Shown:** `WriteStory.missingIn(story, request)` gives the review who is still missing: "Rex is not in the
  story." with the figure's picture and "Write again" (`reviewEveryoneMissing-<figure>`,
  `reviewEveryoneWriteAgain-<figure>`), which opens the maker with the brief, the switch still on.
- **Size:** the list adds one line to the request (324 characters for six figures); six pictures of eight figures
  each stay under the request's limit of 12,000 characters (11,759 measured).

## Maker (part)
The part `maker` (`lib/features/stories/maker/`, entry `maker/maker.dart`; review "Lighting & looks" F1, plan
[story-maker-part](../plans/m4-single-story-maker-part.md), 2026-12-23) holds the screens and the screen state around
the writer: "Make a story" and its review with their controller and its problems, the shared writing widgets, the doors
the library's tabs are given, the trip into the library, "Translate this story"'s screen, the way of creating a
story remembered on the device and [the playbill](#the-playbill), the wait while a story is written. It sits above `writing` and `translation`: its screens call the writer (`WriteStory`) and the translator
(`TranslateStory`) and use the maker session's pure rules, which stay in `writing` because `WriteStory` uses them. Two
couplings decide the cut: the translate screen opens the review and the review opens it, so the screen sits with the
review while the translation's port, use case, format and adapter are the part `translation`'s; `WritingProblemCard` takes a
`MakerProblem`, so the widgets move with the controller's problems. `one_tap` sits above both. The names stay as they
were (`writing_widgets.dart`, `WritingProblemCard`, `writingColumn`, …).

**Language check (plan [language-check](../plans/m5-easy-ai-access-content-safety-3-language-check.md)):** the writer
(`writing`) and the translator (`translation`) label every family text they send (`SentTextKind`, in `library`: `prompt`, `ownLine` with its
number, `figureName` and `stageSetName`/`stageSetDescription` with their ids, `storyLine` with the line's
`LinePath`, `storyTitle`, `changeRequest`; the stage set description: `StageSetTextKind.figureName` by the figure's
place) and map the gateway's check to their own failures (`AuthorUnsuitableRequest`/`Answer`,
`TranslationUnsuitable…`, `StageSetAnalysisProblem.unsuitable`). The maker shows them as `MakerUnsuitableRequest`
(no retry; "Show where": `writingPlaceOf` names each place and `WritingFixes` opens the screen that already edits it:
the idea or an own line on the maker screen with the word selected, an own line removed, a figure's sheet through
`drawings`' `openFigure`, a stage set's editor through `editStageSetDescription`, a story line in the editor through
`StoryEditing.edit(..., at:)`, the title or a change wish on the review) and `MakerUnsuitableAnswer` ("Show anyway"
behind the parent gate keeps the answer with no new request: `StoryMakerController.keepFlagged`,
`TranslateStory.keepFlagged`, `OneTapStory.keepFlagged`; one tap's "Show where" opens the idea in the story maker).
The review has "Report this" (`reviewReport`).

### Make a story and the review
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md), 2026-12-31): the maker, the review, the translation and the
library trip's bar are `PaperScreen`s with `KritzelButton`s, `DrawnTile`s in the choosers (sheets of
`showPaperSheet` with a close mark; title and find bar scroll with the things, the figure chooser's "Done" stays
in view under them; a tile per figure of the library fills in over the first frames through `themes`' `TileWrap`, and
the stage set editor keeps its choosers while a figure is dragged, `KeptWidget`, plan
[design-speed-check](../plans/m5-themes-design-15-design-speed-check.md)), `PaperDialog`s
and `showNote`; the wait (`WritingBusy`, the playbill) shows `themes`' `WaitingMark` over a written message; fields,
chips, switches and the language choice stay Material. The review's "Send changes" is a secondary button; "Play
the story" is the screen's primary action.

Plan [prompt-screen](../plans/m4-story-writing-7-prompt-screen.md) (2026-12-20). One screen, four doors (Decision 1):
the Stories tab, a stage set's sheet, picked figures on the Figures tab and a picture's actions on the Images tab
(`drawings`' `MakeStory`); `one_tap`'s `LibraryStoryDoors.home()` points them to `openStoryMaker`, and the shell's
`lib/app/library_home_screen.dart` passes them to the tabs. A picture
first becomes a stage set (Decision 2): one with stage sets offers them and "Make a new stage set"; one without, or
"new", opens the existing "stage set from an image" flow (`makeStageSetDrafts`, pre-filled once analysed), which
completes with the saved stage set; leaving it opens nothing. The pictures become the story's sources.

- **Maker** (`StoryMakerScreen`): the picked stage sets and figures as chips (more from choosers, each with the find
  bar's search and sort; what was made on a trip comes first), "My idea" (prompt,
  typed or said through `audio`'s `DictationButton` in the story's language) or "My own lines" (rows, each with its
  speaker picked first, see "My own lines" below), tone,
  genre and, without a prompt, a story idea ("Surprise me"), the story's language (the app's by default), the send
  notice (one send to the writer's estimate of three) and "Write the story". Writing asks whether the inputs fit
  (`StoryRequestTooMuch` says "pick fewer" before anything is asked), then consent and the cost gate (`ensureAiSend`,
  slot `story`); while the writer works [the playbill](#the-playbill) covers the screen and offers "Stop waiting"
  (a story that still arrives is stored as a draft: paid for, never dropped).
- **Session** (`StoryMakerController`, a `ChangeNotifier` over `WriteStory`, `StoryLibrary` and `StageSetLibrary`;
  it keeps only the screen state: inputs, the request it estimates and sends, busy, the problem, the review's outline,
  questions and typed changes): a written story is stored at once as a draft (`draftOf`: marked `draft`, made here,
  with its brief and sources); problems are `MakerProblem`s (too much, the AI's `AiProblem` with "AI settings" where the way out
  is there, invalid, own lines lost with "Keep it without the line" or said by somebody else with "Keep it as it
  is", each line named with its speaker, not saved).
- **My own lines** (`OwnLinesSection` in `own_lines_section.dart`, `pickSpeaker` in `speaker_picker.dart`;
  [ADR-0044](../architecture/adr/0044-every-own-line-has-a-speaker.md)): "Add a line" opens the speaker picker (a
  paper sheet of drawn tiles: the story's figures with their cut-outs, that is the chosen figures and those standing
  on the chosen stage sets, plates left out (`speakerChoicesOf`); then the narrator, "One of these …" with two or
  more figures to tick when the story has two, and "Anyone"); only a pick makes the row, which opens with its field
  focused. A row is a paper note: the speaker as a chip (a tap picks again), an arrow up and one down that move it
  one place and keep it in view (dragged by them it goes anywhere), delete, the words
  (at most `maxMakerLineLength`, kept as typed: nothing in them is read as a name) and the row's own microphone
  (said words join the row's). At `maxMakerOwnLines` rows no more can be added. A row whose figure the story no
  longer has (`goneSpeakers`) is marked and blocks "Write" until the family picks again or deletes it. Rows without
  words are not sent (`briefOf`). The section has its own spoken hint (`makerOwnLines`). The rows are kept while
  the family looks at "My idea".
- **Review** (`StoryReviewScreen`): the title (editable), a Yes/No per painted figure the story casts ("yes" makes the
  placed figure an actor in its stage set, which other stories using it see too; "no" asks the next change round to
  keep it in the background), who plays, what happens (the outline), the scenes as cards with the screen, the lines
  and the stage wish, a change field per scene and one for the whole story; "Change the story" sends one round
  (`mergeChangedScenes` keeps the untouched scenes); "Play the story" plays the draft as it is
  (`StoryStage.playDraft`); "Done" removes the mark; "Write again" goes back to the maker with the same inputs;
  "Make a new story from this" (`newVersionOf`: a new draft based on it) and "Throw away this draft" (a plain Yes/No,
  no parent gate: the family's unfinished work). Leaving keeps the draft; the Stories tab opens it again
  (`openStoryDraft`, the outline asked again with the next round).

```mermaid
sequenceDiagram
  actor Family
  participant Tab as Library tab (shell-wired door)
  participant Maker as StoryMakerScreen
  participant C as StoryMakerController
  participant Author as ScriptAuthor (ai_access)
  participant Store as StoryLibrary
  participant Stage as StoryStage (theater)
  Family->>Tab: Make a story
  Tab->>Maker: openStoryMaker(stage sets, figures, pictures)
  Family->>Maker: wish, tone, language, Write
  Maker->>C: fits(), ensureAiSend, write()
  C->>Author: write(request)
  Author-->>C: AuthoredStory
  C->>Store: save(draft)
  Maker->>Family: review
  Family->>Stage: Play the story (playDraft)
  Family->>C: change scene 2
  C->>Author: change(request, current, changes)
  C->>Store: save(merged draft)
  Family->>C: Done
  C->>Store: save(without the draft mark)
```

### The playbill
Plan [playbill](../plans/m5-story-quality-9-playbill.md) (2026-12-29; the owner, 2026-12-26, on a story that takes
20 to 30 s: "write it slowly in the theme heading style, add some more text, like input or something else that fits,
if it takes longer"). While a story is written, the wait is a small playbill, on "Make a story", the review's change
round and both one-tap ways (`PlaybillCover` in a `Stack` over the screen; the translation keeps the plain
`WritingBusy`):

- **At once:** the message with a small spinner, "Stop waiting" with its note, and the family's own material as the
  request holds it (`PlaybillBrief.of(StoryRequest)`): "With Mia, the red knight and the dragon" (every named figure
  the family picked or that stands on its stage sets, whatever its role: every figure may be given lines; up to four
  names, then "and others"; never the figures the library only offers) and the tone and genre ("Funny · A fairy
  tale"). The idea card is never shown: it would give the story away.
- **As the writer's steps arrive** (`WriteProgress`, kept in order by the controllers): the **title**, written out in
  the look's heading (`planned`), and under it the **first line** with its speaker (`played`). Both come from step
  answers the gateway's word check has passed; a refused answer reports no step.
- **Whenever it has been quiet for 8 s** and the story still isn't there: one more fitting text, each once, in this
  order: "You asked for: …" (the family's wish, up to 120 characters, cut at a word), "Did you know? …" (the first
  fact the story was dealt, in the screen's language), "Now the stage is being set…" (once the play is written). The
  shipped pipeline answers with the plan and the play in one step after the long wait, so these texts mostly fill
  the time before the title; the writer without steps (the fallback) shows only them.
- **When the story is there** the caller takes the playbill away at once: nothing waits for a text to finish.
- **A change round** shows "Changing your story…" and the title the story has (simply there, not written); a round
  that only restages (`isStagingChange`) shows the message alone. "Try again" on the one-tap screen has no "Stop".

```mermaid
stateDiagram-v2
  [*] --> Waiting: write starts (names, tone and genre)
  Waiting --> Title: planned(title)
  Title --> FirstLine: played(first line)
  FirstLine --> More: quiet for 8 s, story not there
  More --> More: quiet for 8 s, next fitting text
  Waiting --> More: quiet for 8 s (the long first step, the fallback writer)
  More --> Title: planned(title)
  Waiting --> [*]: story there or stopped
  Title --> [*]: story there or stopped
  FirstLine --> [*]: story there or stopped
  More --> [*]: story there or stopped
```

Three files in `maker/presentation/`:

- `playbill_controller.dart`, pure Dart: `PlaybillController` says which text is due when, from the steps and the
  time each arrived (the widget gives it the time, a test a made-up one). Its constants are the timing (Decision 6:
  12 characters a second, 8 s of quiet, a title at most 5 s); with reduced motion nothing takes time to write. A
  text that is due is never moved by a step arriving at that moment, and no extra text starts while the title or the
  first line is written. `PlaybillBrief` is the family's own material.
- `playbill_text.dart`, the seam to the look (Decision 2): `PlaybillLine` is the one place that knows how a line
  looks. The title is `themes`' `WrittenText` (heading size, with the pen), drawn in by the theme at its own writing
  pace (220 px/s, at most 5 s). The maker's screens have no `ScreenHeading` yet, so nothing counts their visits and a
  written text would simply be there: the line gives it its own look through `LookScope` (`drawIn: first`, itself as
  the visit). Every other line is the reading text; a written-out one reveals its characters over the controller's
  time while the layout is the whole text's from the start. Reduced motion (the device's, the family's "less motion",
  a slow device: `playbillIsStill`) shows every text whole with a short fade. Without a look above it (a widget test)
  the title is the Material heading style. `stories` imports `themes` here and nowhere else so far.
- `playbill.dart`: `Playbill` (the texts; a ticker is its clock) and `PlaybillCover` (the texts in the middle,
  scrolling with the newest in view when they are longer than the room, and under them, always in view, "Stop
  waiting"). One live region: the screen reader hears each text once, when it is complete; the lines themselves are
  hidden from it.

### More from the library: story types b and c
Plan [story-types-b-c](../plans/m4-one-tap-story-4-story-types-b-c.md) (2026-12-21). The chooser has three ways in
this order: "One picture, one tap", **"One idea, one tap"** and "Build from your library". The writer may now take
things from the family's library that the family didn't pick:

- **Candidates, chosen on the device** (`writing/domain/library_candidates.dart`, pure): `libraryCandidates` scores
  every cut-out figure (`FigureCatalog.figureEntries()`, one read with its and its drawing's metadata) and every stage
  set (with its stored description) against the idea's words: name, what it is, kind tags, stage set title and setting
  count most; other tags, their labels in the story's language (the fixed tag words, a bridge from a German idea to the
  English tag ids, ADR-0017) and the drawing's style and technique next; summaries and titles least. Words match by
  stem, shared prefix or as part of a compound. Ties go to the less used (`ResourceUsage` counts) and the newer. At
  most 24 loose figures, 3 stage sets and 4 figures per drawing; the way's own things, figures on own stage sets and
  plates are never candidates. Without an idea, a surprise idea's label is the scoring text.
- **Sent as optional text** (`buildStoryRequest`): the way's own things first (over the input limit, the request is
  `StoryRequestTooMuch` as before); candidates follow whole (stage sets with their screens' figures first, then
  figures) while the input stays within `maxStoryInputCharacters`; each is listed under "Optional … from the family's
  library", and the instructions say to use only those that fit and keep the family's own things central. Only text
  facts are sent, never an image. The drawings of the candidates the story uses (`usedOptional`) join its `sources`.
- **The switch** "The AI may add more from the library" on "One picture, one tap" and in the builder, remembered per
  way on the device (`CreateStoryChoices`, `stories.createStory.withLibrary.<way>`, off by default, owner 2026-12-25). A story made with
  it carries the mark `with-library-things`; "Write again" reads it back, and a derived story doesn't keep it.
- **One idea, one tap** (`StoryMaking.idea`, mark `made-from-idea`): the idea typed or said (or none, for a surprise
  idea from the writer's list), the language, one tap; `OneTapStory.runIdea` chooses (row "choosing") and writes (row
  "writing") with nothing of its own and the whole library as candidates; the review opens. Disabled with "Scan a
  picture first" while the library has no cut-out figure. A writer failure offers "Try again" and "Build from your
  library" (the maker with the idea and the switch on).
- **The trip from the builder** ("Get more from the library"): a door the builder defines (`VisitLibrary`,
  `visitLibraryProvider`, null = no button) and the app shell wires (`lib/app/library_trip_wiring.dart`) to the
  library screen in its trip form (`LibraryHomeScreen(doors: LibraryStoryDoors.trip(…))`): a bar "Back to my story"
  (`LibraryTripBar`), "Add to my story" on the Figures tab's pick bar and the stage set sheet (collected each once in
  order by `LibraryTripCollector`, a short note, the library stays open), no "Create a story", "Make a story", "Make a
  new story from this" or "Translate" doors (a draft plays instead of opening its review). These rules are `stories`'
  (`maker`'s collector and bar, the doors in `one_tap/presentation/library_doors.dart`; plans
  [review-fixes-one-tap-story](../plans/m4-single-review-fixes-one-tap-story.md), review E6, and
  [write-story-one-tap-part](../plans/m4-single-write-story-one-tap-part.md)); the shell's screen only composes the tabs with the doors it is given. Everything else in the library works as always, scanning a new picture and making a stage
  set included. Back in the builder (still on the stack below, its inputs alive), the collected stage sets and figures
  are picked, and what is new in the library since the trip began comes first in the choosers, marked "New".

### Translate this story
Plan [versions-and-translation](../plans/m4-one-tap-story-5-versions-and-translation.md) (2026-12-21). "Translate
into English" / "Ins Deutsche übersetzen" in a story card's menu (and its versions sheet) and in the review opens
`TranslateStoryScreen` (`translateStoryFrom`, `openTranslateStory`; hint `translate`): the explanation, the send
notice with the estimate, one big button, `ensureAiSend`, the writer's busy cover and problem card with "Try again".
The screen is `maker`'s (`maker/presentation/translate_story_screen.dart`); the use case, the port and the adapter are
the part `translation`'s (`lib/features/stories/translation/`, entry `translation/translation.dart`; → `script`,
`library`; cut out of `writing` on 2027-01-02, [ADR-0018](../architecture/adr/0018-parts-of-stories.md)).
- **Use case** `TranslateStory` (`translation/domain/translate_story_use_case.dart`): reads the story, sends its
  `storyTexts` and title through the port `StoryTranslator`, puts the answer back with `withTexts`, and keeps a new
  story: `newVersionOf(original)` (new id, `basedOn` the original, the `draft` mark, the other marks and unknown
  fields kept, `sample` dropped as for "Make a new story from this") with the translated title, the other language
  (`translationTargetOf`) and every recording removed (`withoutRecordings`; the lines are synthesized in the new
  language, the original keeps its recordings); the brief keeps the wish but not the own lines (they are in the
  original's language and a change round keeps own lines word for word). A story that can't be stored is kept in memory (`TranslationNotStored`)
  so "Try again" stores it without a new send. The new draft opens in the review.
- **Adapter** `OpenRouterStoryTranslator` (`translation/data`, format `translation_format.dart`, v1): text only, on the
  `story` slot; strict schema `{title, texts: [{id, text}]}`; each text is asked within the writer's limit for its kind
  (stated in this format, a test holds both together) or 1.5 times the original, below the stored one; it passes its check to the gateway, which sends one repair for an
  invalid answer, a missing title or id or a text over its stored limit (an unknown id is ignored; plan
  provider-port); the estimate counts both sends. Role names
  that are words are translated, given names kept. Problems: `TranslationAiFailed` (`TranslationAiProblem`, by `AiProblem`'s names),
  `TranslationInvalid`, `TranslationTooLong` (beyond the gateway's limits; nothing sent).
- **Role names in the story's language** (Decision 8): the writer's instructions ask for cast names in the story's
  language ("Igel" plays "Hedgehog" in an English story; a given name stays).

**Play a story:** the Stories tab's cards of a readable story that isn't a draft carry a 64 dp play button
(`playStoryButton-<id>`, "Play <title>"); drafts keep their edit symbol.

## One tap (part)
The part `one_tap` (`lib/features/stories/one_tap/`, entry `one_tap/one_tap.dart`; review E1, plan
[write-story-one-tap-part](../plans/m4-single-write-story-one-tap-part.md), 2026-12-21) holds the ways to start a
story: the "Create a story" chooser, "One picture, one tap", "One idea, one tap" ([story types b and
c](#more-from-the-library-story-types-b-and-c)) and the story doors the library's tabs are given (`LibraryStoryDoors`:
from the home every door goes to the writer, the chooser included; on the trip the collecting doors of `maker`'s
`LibraryTripCollector`). It sits above `maker` and `writing`: it writes through `writing`'s `WriteStory`, opens
`maker`'s maker and review, shares its widgets and problems, and reads the remembered choices
(`createStoryChoicesProvider`) from `maker`. Owns no data.

### Create a story and the one-tap story
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md)): the chooser's ways are `DrawnTile`s with their sentence under
each (a row when held sideways); the one-tap screen's start tiles, "Who plays", its notes and its steps are the
look's (`DrawnTile`, `CutOutFrame`, `StepRow`, whose running state is the `WaitingMark`); "Make the story" is the
primary action.

Plan [one-tap-story](../plans/m4-one-tap-story-2-one-tap-story.md) (2026-12-20). The home shows "Play a story" (the
Stories tab) and "Create a story" on top, "Scan a drawing" and "Library" below, the sample show at the bottom.
"Create a story" (the home, the Stories tab's button) opens one chooser (`CreateStoryScreen`, `stories.dart`'s
`openCreateStory`; its entries are the list `createStoryWays`, which later plans extend): "One picture, one tap" and
"From my library" (the maker). The way chosen last is remembered on the device (`CreateStoryChoices`,
`shared_preferences` key `stories.createStory.last`), marked "Last time" and focused.

**One picture, one tap** (`OneTapScreen` over `OneTapController`, the use case `OneTapStory` and its session
`OneTapSession` in `one_tap/domain/`): the family takes or picks 1 to 6 photos (one screen each, the stage set limit)
and may type a prompt ("Who is who, what should happen?") and pick the story's language. Each photo is straightened
through `drawings`' chain `FindFigures` (the crop step, `askPaperCorners`, only when the paper isn't found). "Make the
story" asks once (`ensureAiSend` with the slots `vision` and `story`, the scans' estimates plus the writer's bound
`WriteStory.maxCostUsd`), then runs without a stop: per picture the chain (the AI scan with the prompt as its hint,
the cut with the AI's boxes, the figures saved), then one stage set from all pictures (`StageSetFromPictures`: the
figures whose default role isn't `fixed` taken out, the rest painted; title and setting from the scan; a plate that
can't be made falls back to the picture as it is), then the writer through `writing`'s `WriteStory` (`MakerInputs` with
`StoryMaking.picture`, the brief) and the draft stored with the mark `made-from-picture`; the run ends on
["Made together"](#made-together), where the story's row opens the review.
The screen shows one row per step and picture (waiting, running, done, failed, stopped). Failures fall back: a failed
scan cuts without the AI; no figure leaves the stage set with the picture as its plate and the writer writes a
narrator story; a writer failure keeps the figures and the stage set and offers "Try again" (writes again, asking
again) and "Open the maker". "Stop" ends after the running step (while writing at once: a story that still arrives is
stored as a draft); what was made stays. While the writing step runs, [the playbill](#the-playbill) lies over the
steps (both one-tap ways; `OneTapStory.onWriting` tells the controller the request, `OneTapController.writing` says
when): its "Stop waiting" is the run's "Stop" (the list's own is hidden meanwhile).

### One tap from anywhere
Plan [one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md) (2026-12-30; usability round 5,
R5-20 and R5-21; [ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md)). The one-tap story
starts from whatever the family already has, and does only what is missing.

- **What a run starts from** (`OneTapStart`, sealed, in `one_tap/domain/one_tap_story_use_case.dart`):
  `FromNewPhotos` (the photos just straightened), `FromPictures` (1 to 6 saved pictures, each once) or
  `FromStageSet`. `OneTapStory.material(start)` reads it once, before anything is sent, as `OneTapMaterial`: the
  pictures with what each has (`drawings`' `FigureCatalog.progress` → `PictureProgress`), or the stage set, and the
  **players**: the figures that are there and can act or move (a picture's figures whose default role isn't `fixed`;
  a stage set's placed figures that the writer's `requiredCast` would ask for: those whose library role isn't
  `fixed` or that stand as an actor or movable on one of its screens, each once, in the screens' order). A picture
  or stage set that is gone is a `StateError`; the screen then says "The picture or stage set isn't there any more."
  (`oneTapGone`), also when it was deleted on its page while the screen was open (`OneTapController.reload`).
- **The skip rule** (`OneTapMaterial.needs`, one `OneTapPicture` per picture): a picture the AI looked at is not
  looked at again; a cut picture is not cut again; the parts step runs only for a cut picture whose actors lack
  parts (`FindFigures.findParts`), and a picture looked at but not cut runs the cut and the parts without a second
  look (`FindFigures.run(look: false)`). A stage set skips everything before the writing. `OneTapStory.estimate`
  and the cost question count only the steps that run; with nothing to look at only the text is sent (the notice and
  the gate's slot say so: `OneTapController.picturesSent`).
- **The session** (`OneTapSession.from`): a step that was there has the state `alreadyThere`, which no later event
  changes (not a stop either); every row carries `made`, the thing it made or found (`ResourceRef`: the picture, the
  stage set, the story).
- **The screen** (`OneTapScreen(from:)`): the tiles of what it starts from (`oneTapPicture-<id>`, `oneTapStageSet`;
  each opens its page), the row "Who plays" (`oneTapPlayer-<id>`: a tap leaves the figure out, struck through and
  named so for a screen reader; another tap takes it back), the switch "Everyone plays" (`oneTapEveryonePlays`), the
  send notice and "Make the story". Every step is the look's `StepRow` (`oneTapRow-<step>-<picture|all>`: waiting,
  running, done, "already there", partly, failed, open); the running one is scrolled into view. A row that is done or
  was there opens what it made through the item links (`storiesItemLinksProvider`) while the run goes on below; the
  rows stay after the run, after "Stop" and after a failure. When the story is written while the family is on such a
  page, nothing moves under it: back on the screen the rows show "The story is written." and "Open the story";
  otherwise ["Made together"](#made-together) takes the screen's place.
  While a run goes on (`oneTapRunningProvider`, counted by the screens), the shell's doors offer no second "Story in
  one tap" on those pages (`lib/app/one_tap_wiring.dart`): two runs on one picture would look and cut twice.
  The run also says which pictures it works on (`OneTapMaterial.worksOn`: the pictures it starts from; for a stage
  set the ones its backgrounds and placed figures were cut from), and `oneTapPicturesProvider` is the union over the
  runs that go on. On those pictures "Delete" and "Cut out more" wait, shown unavailable with a short note (owner,
  2026-12-30; [drawings](drawings.md), "Pages"), and "Made together"'s "Cut figures" waits too ("When the story in
  one tap is finished"). They are back when the run ends, fails or is stopped; "Try again" holds them again.
- **"Everyone plays"** is a switch of every story from pictures or a stage set: on by default there, off in the
  builder (where the family picks), not shown for "One idea, one tap"; remembered per way (`CreateStoryChoices`,
  key `stories.createStory.everyonePlays.<way>`). With more players than a story can cast
  (`ScriptLimits.maxCharacters`, 6) the screen says before sending "6 can have a role; the others stay in the
  picture" and names the six (`OneTapController.castWhenTooMany`). The writer's side is in
  [Everyone plays (the writer)](#everyone-plays-the-writer).
- **The doors**, all wired by the app shell (`lib/app/one_tap_wiring.dart`, part of `appOverrides()`), none shown on
  a trip from the story maker:
  - a picture's page: "Story in one tap" is its primary action; "Make a stage set" and "Cut out more" follow
    (`drawings`' `storyInOneTapProvider`);
  - the Pictures tab's pick bar, for 1 to 6 picked pictures (`imagesStoryInOneTap`);
  - "What next?" at the end of a scan (`whatNextStoryInOneTap`, the filled button; "Make a stage set" beside it);
  - a stage set's page (`stageSetStoryInOneTap`; `stage_sets`' `stageSetOneTapProvider`);
  - `LibraryStoryDoors.oneTapFromPictures` and `oneTapOnStageSet` (null on a trip) are what the shell points those
    providers to; `openOneTap(context, start)` opens the screen;
  - the chooser: "One picture, one tap" offers "Take a photo", "Choose photos" and "From my pictures", and a fourth
    way **"From a stage set"** (`createFromStageSet`, last in the list; without a stage set it says "Make a stage
    set first"). Both pick in the library's own tabs in their picker form (`ImagesTab(pickForStory:)`,
    `StageSetsTab(pickForStory:)`: pick mode only, one action, nothing to delete), which the shell hosts on a plain
    screen behind `pickForOneTapProvider` (`PickForOneTap`; unwired, neither is offered). "Last time" marks the card
    used last (`CreateStoryChoices.lastWay`, key `stories.createStory.lastWay`), since two cards now share a way.

### Made together
Plan [made-together](../plans/m5-themes-design-9-made-together.md) (2026-12-30; usability round 5, R5-02 and R5-16;
[ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md), decisions 4 to 6). One page shows the way
from a picture to its stories: what was made, and what could still be done, each open step with the one action that
does it. Nothing is stored for it: the chain is read from the libraries every time, so it is right for a picture
scanned long ago and after a delete. Since plan design-home-library the page is a `PaperScreen` with `LinkTile`s on
the look's card and "Try again" as a `KritzelButton`.

- **The reader** (`MadeTogether` in `one_tap/domain/made_together_use_case.dart`, `madeTogetherProvider`; ports in,
  rows out, no widgets): `chainOf(ResourceRef)` gives the rows of a picture or a story (`ChainRow`: `ChainDone` with
  what was made as `ChainThing`s (ref, own name, a picture's day), `partly` with `count` of `total` and the `action`
  that does the rest; `ChainOpen` with its `ChainAction`, the thing to start `on`, and `ready` false while an earlier
  step comes first). Anything else, or a thing that is gone, gives no rows.
  - **A picture's chain**, always six rows (`ChainStep`): the picture; its figures (open: "Cut figures"); mouths and
    parts (how many of its actors have them, `drawings`' `PictureProgress.actorsWithoutParts` and `isPartsActor`;
    partly or open: "Find mouths and parts"; a picture without an actor is done with nothing to find); the stage sets
    that show it (`stageSetsShowing`; open: "Make a stage set"); the stories that use it, something cut from it or
    one of those stage sets (`picturesOfStories` in `library/domain/picture_stories.dart`, from
    `StoryLibrary.allUses`: the one rule the Stories tab's filter "From picture" uses too; open: "Story in one tap",
    on its stage set when it has one, so
    no second stage set is made, else on the picture); recorded voices (how many of those stories' spoken lines
    carry a recording, counted from the scripts' `SayStep.recording`, so `audio` is not asked; "Record voices" opens
    the first of those stories that has a line without one).
  - **A story's chain**, upwards: its pictures (its `sources` and the pictures its figures were cut from), its
    figures, its stage sets (a row is left out when the story has nothing of that kind left), the story, its voices.
  - **`carryOn()`** for home: the newest readable draft; else the newest of the last 20 scanned pictures
    (`carryOnPictures`) whose figures, stage set or story step is open and ready; else nothing. Parts and voices
    don't count: nearly every picture lacks them, the button would never leave home.
  - `changes` merges the three libraries' change streams; a page and home read again on each.
- **The page** (`MadeTogetherScreen(subject:)`, `openMadeTogether`; route `item/madeTogether/<kind>/<id>`, named like
  a thing's page so the shell returns to one that is open): the subject's small picture and name, then one `StepRow`
  per row (`chainRow-<step>`: done, partly, open, waiting). A done row shows its things as small tiles
  (`chainThing-<kind>-<id>`), each opening its page through the item links; a row with one thing opens it by a tap on
  the row. With several figures, stage sets or stories of a picture, a tap on the row opens their library tab with
  the filter "From picture" set (owner, 2026-12-30; `thingsOfPictureProvider`, filled by the shell with
  `openThingsOfPicture` in `lib/app/library_home_screen.dart`): a library with its own tab and filters, as on a trip,
  so what the family set in the library stays; its route `item/library/<tab>/<picture>` is named like a thing's page.
  No such door on a trip from the story maker or while a one-tap run goes on. An open or partly done row carries its action (`chainAction-<action>`), which runs the existing flow and
  comes back here: the figure review and the find-parts screen (`drawings`' `cutFiguresOf`, `findPartsOf`), "Make a
  stage set" (`makeStageSetFromImages(showPage: false)`), "Story in one tap" (`openOneTap(returnsToChain: true)`,
  only where the shell's one-tap doors offer it: not on a trip from the story maker, not while a run goes on),
  "Record voices" (the story editor through `StoryEditing`). The page offers; it never runs a step by itself. A
  subject that is gone shows "This isn't in the library any more." (`madeTogetherGone`); when the libraries can't be
  read as the page opens it says so with "Try again" (`madeTogetherUnread`, `madeTogetherRetry`) instead of
  waiting, and a later read that fails keeps the rows as they were. Every row is built (at most six).
- **The ways in**, all through doors the shell fills in `lib/app/made_together_wiring.dart` (`openMadeTogetherPage`,
  part of `appOverrides()`; unwired, none shows):
  - the row "Made together" (`madeTogetherLink`, `lib/core/widgets/made_together_link.dart`) on a picture's and a
    figure's page (`drawings`' `drawingsMadeTogetherProvider`; a figure opens its picture's chain) and on a stage
    set's and a story's page (`stage_sets`' `storiesMadeTogetherProvider`; a stage set opens the chain of the first
    story that plays on it, without one that of its first picture, and has no row when it has neither);
  - **the end of a one-tap run**: after done, "Stop" and a stage set that couldn't be made, `OneTapScreen` closes
    and the page of the run's first picture opens (a run from an idea or on a stage set: of the story it wrote),
    through the shell's door from the screen below, so a page of that subject that is already open is returned to
    and not opened twice (unwired, the screen replaces itself with the page);
    a stopped or failed run says so in a note on the way (`oneTapEndNote`). After a writing problem the screen stays
    (only it offers "Try again" on the same stage set, "Show where" and "Show anyway") and has a "Made together"
    button (`oneTapToChain`) beside "Done". A run started from the page returns to it;
  - **the end of a show** of a stored story: "Edit" and "Made together" beside "Play again"
    ([theater](theater.md), `showEndDoorsProvider`);
  - **"Carry on" on home** (`homeCarryOn`, `_CarryOn` in `lib/app/app.dart`): one button in home's app bar while
    `carryOn()` names something; a draft opens in its review (the things' door), a picture on its page here.
- **Not built** (owner, 2026-12-25: "maybe plan for later"): stored session records (which pictures were scanned in
  one go, a run's cost and failed steps); `TASKS.md` holds the outline.

## AI wishes (part)
The screen "What the AI asked for" is a `PaperScreen` in the look (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md)); "Clear"
asks in a `PaperDialog`, "Copied" is a note.

Plan [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md) (2026-12-22),
[ADR-0029](../architecture/adr/0029-ai-wishes-and-developer-only-test-material.md). The bottom part `ai_wishes` (no
dependencies; used by `writing`) counts what the writer's AI asked for that the app lacks, so the owner can add the
options it keeps asking for.

- **What is a wish:** a kind (`AiWishKind`, an open id: `weather`, `time`, `mood`, `season`, `variant`, `colour`,
  `wash`, `particles`, `transition`, `action`, `effect`, `effectTail` (since plan effects-round-2), `storyMood`, `storyLook`; an unknown kind is kept and shown
  by its id) and an optional word. `writing`'s mapping reports one where it plays a fallback: an unknown look id
  (`unknownLooks`), a transition, change, pace, colour or edge word it doesn't know, a time strength, a wash or
  particle word, an unknown action, an effect id the vocabulary doesn't know (`effect`, its unread segment as a camel-case word) or an effect word nothing could read (`effectTail`), an unknown story mood, a story look the format lacks.
- **The privacy filter** (`wishOf`): the word is kept only when it is shaped like an id
  (`^[a-z][A-Za-z0-9]{0,31}`, at most one dotted part) and neither it nor a dotted part nor a camel-case word of
  them (`lenaNight`: `lena`, `night`; the writer joins "Lena night" that way) is a word (case ignored) of the
  family's texts the request carries (`StoryRequest.familyTexts`: the prompt, own lines, figure facts, stage set
  titles, settings and tags, placed figures' names, descriptions and tags, plate facts), of a change round's change
  texts, or of the story (title, outline, script texts); `OpenRouterScriptAuthor` builds the blocked words with
  `wordsOf`. Otherwise the kind alone counts; a compound with a common story word loses its name too.
- **Counted:** `WriteStory` records the distinct wishes of each write and change (`AuthoredStory.asked`; also of a
  story whose own lines were lost), in the background; a failure to record never fails a story.
- **Store:** `PreferencesAiWishLog`, `shared_preferences` key `stories.aiWishes` (version 1; at most 200 rows, then a
  new named wish counts in its kind's unnamed row; unknown keys and kinds kept, a newer version read and never
  written, a broken value read as empty).
- **Screen:** `AiWishesScreen` ("What the AI asked for", from the settings hub behind the parent gate): the rows by
  count, kind and word, since when; Copy (the list as text to the clipboard, by hand) and Clear (confirmed).

`Story` (`library/domain/story.dart`) holds id, title, language (BCP 47), `createdAt`/`updatedAt` (UTC once stored), tags,
`marks` (the app's system marks, `SystemMark` from `resources`: open words, the app acting on `draft` and `sample`;
kept apart from the tags, by name, each once), `sources` (the drawings it came from, `DrawingRef`s, for the story card), `origin` (`ResourceOrigin`: made
here, imported or a demo), `basedOn` (the `StoryId` it was made from, null for a first version), `brief` and a sealed
`StoryContent`, and since format v5 its `audience` (`StoryAudience`, `library/domain/story_audience.dart`: little, child, teen, adult (four known ids since plan [story-audiences](../plans/m5-single-story-audiences.md), ADR-0039; no format change, the id is open) or another well-formed word, `^[a-z][a-z0-9-]{0,31}$`, kept as read; default child; kept by `copyWith` and every copy; no drift column). Since plan
[audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md) the writer stamps it: every story and
every new version records the audience its text was written under (`AiResult.audience` through `storyAudienceOf`, on
`AuthoredStory` and `TranslatedTexts`), not the original's; the system mark `extra-audience-rules` (`StoryMarks`, not
kept by a copy) says the family's own extra rules were in force (`StorySession.withAudience` for a change round and a
translation). The sample stories are `child`. The Stories tab's cards, the versions sheet and the review show it as a
chip (`StoryAudienceChip`, `library/presentation/story_audience_chip.dart`: "Little ones", "Kids", "Teens",
"Grown-ups", an unknown id as "Unknown audience"; its tooltip and screen reader label are the choice's name, e.g.
"For kids"), and the theater plays a `little` story and one of an unknown audience with the little ones' limits, the
others as written
([theater](theater.md#looks)). v1 has one kind, `ScriptedStory`, holding a raw `StoryScript` (not a `ValidScript`, see
ADR-0006). Since format v4 the story, its brief, its content and every script object carry `extras` (what this version
doesn't read, written back unchanged), the story also `documentExtras` and `newerFormatVersion` (`madeByNewerVersion`);
`Story.copyWith` and `StoryContent.withScript` keep them (ADR-0026). `Story.figures` is derived from the content: cast figures in cast order, then per scene the placements'
own figures, the transformations' figures, the figures the lighting steps aim at or fly as particles, and the canvas
items of its backdrop and of its travel tile, each figure once.

- **Brief** (`StoryBrief`, format v3): what the family asked the writer for, kept so a later change round or a new
  version works from it: `prompt`, `ownLines` (rows of `OwnLine`: the words, word for word and in order, each with
  its `LineSpeaker`: `NarratorSpeaks`, `FigureSpeaks` (name and figure ref), `OneOfSpeaks`, `AnyoneSpeaks`, or
  `OtherSpeaker` for a kind this version does not know; format v8,
  [ADR-0044](../architecture/adr/0044-every-own-line-has-a-speaker.md)), `tone`, `genre` and `seed` (ids of the
  writer's craft cards as plain strings: an unknown id is kept and shown as it is), the chosen `stageSets` and
  `figures`, and since format v7 ([ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md))
  `everyonePlays` (the family asked that every figure that can act or move is on stage at least once) and `leftOut`
  (the figures a tap took out of that wish). Null for imported, sample and older stories; kept on the device (whether a `.story` export carries it is
  the sharing plan's decision). Stored text limits `StoryBriefLimits` (prompt and each line 2,000 code points, at most
  100 lines), checked by `withinLimits` when it is saved.
- **Versions** (`library/domain/story_versions.dart`): `versionOf(story, basedOn)` derives a story's version from its
  "based on" chain (1 for a story made from nothing; never stored); `rebaseAfterDelete(basedOn, deleted)` gives the
  new `basedOn` of every story based on a deleted one: the deleted story's own base, so the chain persists. The store
  applies it in the delete's transaction (plan [prompt-screen](../plans/m4-story-writing-7-prompt-screen.md)).

## Storage format v8
Codec: `library/data/story_storage_codec.dart` (`encodeStory`, `decodeStory`, `StoryFormatException`,
`storyFormatVersion = 8`), split by direction (review E8): `story_format_json.dart` (constants, paths, the object view
with extras, the read primitives), `story_format_reader.dart` and `story_format_writer.dart` with the lighting objects
in `story_format_lighting_reader.dart` and `story_format_lighting_writer.dart`. Schema:
[`story.v8.schema.json`](../../lib/features/stories/library/data/schema/story.v8.schema.json); fixtures in
`test/fixtures/stories/v8/` (`good` and `bad`; `newer_version.json` and `newer_broken.json` stand for a later version, v9; `older_version.json` is a v7 document). **No migrations and no reader for
older versions until the public release** (owner, 2026-12-30; plan
[one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md)): the migrations v1 → v6, the older
schemas and their fixtures are gone, and a document of an older version is `olderVersion`, see "Older documents"
below. v8 (plan [own-lines-speakers](../plans/m5-single-own-lines-speakers.md)) came the same way: no step from
v7, the fixtures and the sample pack rebuilt. Rules ([ADR-0006](../architecture/adr/0006-story-storage-format.md),
[ADR-0022](../architecture/adr/0022-story-script-format-v2.md) with its amendments "v3" to "v7",
[ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md),
[ADR-0044](../architecture/adr/0044-every-own-line-has-a-speaker.md),
[ADR-0028](../architecture/adr/0028-looks-are-data.md), [ADR-0030](../architecture/adr/0030-effects-are-open-hierarchical-ids.md),
[ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md)):
- Envelope `{"format": "kritzel-theater.story", "version": 8, "story": {…}}`; the story has `id`, `title`,
  `language`, `createdAt`, `updatedAt`, `tags`, `marks` (open words such as `"draft"` and `"sample"`, sorted, each
  once, at most 16), `sources`, `origin`
  (`"madeHere" | "imported" | "demo"`), `basedOn` (a story id or `null`), `brief` (`null` or `{"prompt", "ownLines",
  "tone", "genre", "seed", "stageSets", "figures", "everyonePlays", "leftOut"}`; v7, ADR-0035: `everyonePlays` a
  boolean, `leftOut` figure ids, each once; v8, ADR-0044: each item of `ownLines` is `{"speaker": {"kind",
  "figures": [{"name", "ref"}]}, "text"}` with `kind` `"narrator"`, `"figure"` (one figure), `"oneOf"` (two to twenty)
  or `"anyone"` (`figures` empty for the narrator and anyone, `ref` a figure id or `null`), or another well-formed
  word, whose speaker is kept with all its keys and asked of the writer as anyone; a known kind with the wrong
  number of figures, a figure without a name or a line without a speaker is rejected), `content` (`{"type": "scripted", "script": {"mood", "style", "cast", "scenes", "look", "opening", "closing"}}`),
  `audience` (v5). A scene has `look` after `stageWish`; a stage effect `variant` after `durationMs`.
- **Effects (v6, ADR-0030):** a stage effect is `{"type": "stageEffect", "effect": "<id>", "target", "strength",
  "colour", "at", "direction", "durationMs", "variant", "source", "settings"}`, a figure effect `{"type":
  "figureEffect", "role", "effect", "strength", "direction", "durationMs", "settings"}`, an end `{"type":
  "stageEffectEnd", "effect", "category"}` (both null: every lasting effect). An effect id is one to five lower-case
  segments joined by colons (`weather:storm:rain`, at most 80 characters); settings are at most 12 lower-camel names,
  each a word (at most 40 characters; `more`, the writer's unread words, at most 200) or a finite number. A malformed
  id, category or setting is invalid (broken, not unknown); a well-formed unknown id or setting is kept. A light step
  has `flicker` and `edge` (look ids or null), an enter `peek`, a move `arc` and `roll`; a light target may be
  `{"type": "ambient", "id": "scene" | "sky"}`; a change's colour may be `day` or `sunset`.
- **Scene changes (v5, Decision 11):** a `Change` is written as `{"type": "fade", "durationMs": <the pace's length>,
  "change": {"kind", "pace", "colour", "edge", "at", "toward"}}` (the shape that let an app of format v4 play a fade
  of that length; kept). The opening and closing are the plain change object.
- **Fallbacks (v5):** an unknown change kind, pace, colour or edge plays as fade, normal, paper or soft, a scene look's
  night strength, light sources and sky bodies as normal, auto and auto, a particle shape as a dot; each is written back
  as read. Inside a step an unknown value is invalid (in a newer document the step becomes opaque).
- Every key is written and required, nullable ones as `null` (`basedOn`, `brief` and its `prompt`, `tone`, `genre`,
  `seed`, `scene.travel`, `scene.stageWish`, `placement.figure`, `say.recording`, an effect's optional fields);
  no defaults are filled in on read.
- **What this version doesn't know is kept (v4, ADR-0026):** an unknown key of any object goes into its model
  object's `extras` (`JsonExtras`) and is written back after the known keys; a step of an unknown `type` is an
  `OpaqueStep` (valid, kept by every edit, named in the story editor, skipped by the theater); an unknown mark is kept
  (only `draft` and `sample` show and act); an unknown mood or style plays as `cheerful` or `paper` and is written
  back as read.
- **Older documents (owner, 2026-12-30):** a document of version 1 to 7 is not read: `decodeStory` rejects it as
  `olderVersion` at `version`, whatever it holds. The library lists such a row as `StoryRowProblem.outdated` ("From
  an older app version; it can't be opened any more"), never loads or plays it, lets the family delete it, and a
  save with its id replaces it; an outdated sample story is deleted and installed again. From the public release on
  a format change carries its migration again (`CLAUDE.md`, hard rules).
- **Newer documents:** read as far as understood (`Story.newerFormatVersion`, `madeByNewerVersion`; a known step
  that doesn't read becomes an `OpaqueStep`), written back with their own version; anything else that doesn't read
  rejects them as `newerVersion`. The Stories tab's card and the review say "Made by a newer version of the app; some
  things may be missing".
- Durations are integer milliseconds (`durationMs`), counts integers, colors `#AARRGGBB`, dates ISO 8601 UTC ending in
  `Z`, sides `"left" | "right"` (a figure effect's side), directions `"left" | "right" | "up" | "down"` (pan, travel,
  `enter.from`, `exit.toward`), facing `"left" | "right" | "asDrawn"`; an enter has its `scale`; sealed types carry a
  `"type"` discriminator (speaker: `{"type": "narrator"}` or `{"type": "role", "role"}`; backdrops `image`, `canvas`,
  `screen`; steps include `figureEffect`, `transform`, `stageEffect`, `stageEffectEnd`).
- Decoding is structural: shape and types only. Errors are `StoryFormatException` with a problem kind (`notAStory`,
  `newerVersion`, `olderVersion`, `invalid`) and the JSON path of the first offending value; messages never contain story text.
- **Screens:** a scene on a stage set screen stores `{"type": "screen", "screen": "<stageSetId>/<screenId>"}`
  (`screenRefOf`/`screenOfRef` in `stage_sets`). Before validating and playing, `resolveScreens` turns each screen into
  the screen's current flat image (asked once per screen through the `ScreenResolver`; the `StageSetScreenResolver`
  reads the stage set, its stored flat image (painted again when its recipe changed) and the palette: a paper fill's
  colour or gradient, a plate's drawing's measured colours). An unresolvable screen or a failing lookup plays paper.
  The resolved script is a play-time copy with its palettes for the theater's `StageTheaterImages`; it is never stored.
  `PlayableStories` (`playableStoriesProvider`) makes a stored story playable this way (`byId`; `of` for a draft); the
  theater's Play (`playStoredStory`, opened from the Stories tab through `StoryStage`) is its first caller.

```mermaid
flowchart LR
  json[("storage JSON v8 (newer: as far as understood; older: not read)")] -->|decodeStory| codec["stories/library/data story_storage_codec"]
  codec -->|encodeStory, v8 (a newer story: its own version)| json
  schema["story.v8.schema.json"] -. documents, checked in tests .- json
  codec --> story["Story + ScriptedStory (stories/library/domain)"]
  story --> script["StoryScript (stories/script)"]
  script -->|resolveScreens, play-time copy| playable["script + palettes"]
  playable -->|"validateScript, at save and play"| valid["ValidScript"]
  valid --> theater["theater"]
```

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).

## Story store
Plan [story-store](../plans/m4-story-foundations-5-story-store.md) (2026-12-19). `StoryLibrary`
(`library/domain/story_library.dart`), stored by `DriftStoryLibrary` in two tables of `stories.sqlite` (schema v3,
migration v2 → v3 adds them; dump `drift_schemas/stories/drift_schema_v3.json`; schema v4, plan prompt-screen):
- `stories`: id, title, language, `created_at`, `updated_at`, `marks` (the system marks, comma-separated by name) and
  `based_on` (copies for the list: drafts and the delete's count are listed without decoding), `document_json` (the
  whole story in the storage format) and `format_version`. Migration v3 → v4 adds `marks` and `based_on` and fills them
  from each readable document with SQLite's JSON functions; a damaged row gets `''` and null.
- `story_uses`: story id, kind (a `ResourceKind` name) and ref, one row per resource the story uses (`storyUses`:
  figures, the drawings of image backdrops and travel tiles and the sources, screens `<stageSetId>/<screenId>` with
  their stage sets, recordings); index `story_uses_by_ref` on kind and ref; gone with the story by cascade.
- `save(story)` checks the script with `validateScript` and refuses an invalid one (`StoryNotSaved` with the issues;
  a screen reference validates whatever it names, so the check needs no resolving and paints nothing), keeps a stored
  creation time, sets the update time, and writes the row and its uses in one transaction. A row's `format_version`
  is the version of the app that wrote it: a row a newer app wrote is never rewritten; saving an edit of it stores a
  new story (a new id, `basedOn` the original) that keeps what this version doesn't know and the newer version, which
  this app then owns (ADR-0026). `story(id)` decodes (a newer format as far as understood; an older one is not read, `outdated`); a
  damaged row, an outdated one, or a newer one whose known parts don't read, throws `StoryUnreadable` and is listed with its `problem`
  by `stories()` (newest first, with marks, `basedOn`, `isDraft` and `madeByNewerVersion`, an unreadable row from its
  columns, every well-formed mark kept). `save` refuses a brief over `StoryBriefLimits` (`ArgumentError`; the maker
  caps its fields below them). `delete` rebases the stories made from the deleted one (`rebaseAfterDelete`) in the
  same transaction (a child a newer app wrote or one that can't be read keeps its link); `deleteAll`.
- `storiesDatabaseProvider` (in `stage_sets`) opens `stories.sqlite` once; both libraries use it and leave closing to
  it (two drift instances on one file would race the migration).

**Where used** ([ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md)): `StoriesResourceUsage`
(`library/data`) implements `resources`' `ResourceUsage`: the stage sets that show a figure or plate
(`StageSet.usedFigures`) first, then the stories from `story_uses`; `changes` follows both libraries. The composition
root wires it: `runKritzelTheater` (both entry points) applies `usageOverrides()` (`lib/app/usage_wiring.dart`): `storiesUsageOverrides()`
points `stage_sets`' `stageSetUsageProvider` at `storiesResourceUsageProvider`, and `drawings`' `resourceUsageProvider`
gets the same. Unwired (tests), both answer "no users".

**Measured on a large library** (review C9, plan one-tap-story, 2026-12-20): `stage_set_usage_size_test.dart` fills a
`stories.sqlite` with 300 stage sets × 3 screens × 6 figures and 300 stories and asks `StoriesResourceUsage` on the
host (`flutter test`, debug JIT; medians): a stage set 0.15 ms, a screen 0.21 ms, a figure 18.6 ms and a plate 17.7 ms
(every stage set is read), `allUses` of a figure 25.7 ms. All stay under 100 ms, so no `stage_set_uses` index was built;
it stays the remedy when a library grows past that.

**Used stage sets** (ADR-0022, Decision 10): saving a stored stage set compares each stored screen with the edited one
(as values: `changedScreens` and, for the dirty check, `sameScreens` in `stage_sets/domain/stage_set_changes.dart`, review C4; title, setting and tags don't count; a figure gone from the library is no change) and, when stories play a changed or dropped screen, asks
"Overwrite (N stories play the change)", "Save as a new copy" (a new name; the edited version becomes a new stage set
with new ids, the original and its description stay for the stories) or Cancel. Deleting a stage set (behind the
parent gate) or a screen (the editor's own confirmation) names the stories that play it; they play paper there.

**Stories tab** (the library's first tab): the find bar (plan [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md); `storiesFindProvider`,
`storyFields` in `library/domain/story_fields.dart` over `StoryListing`: targets title, role names, the idea, the
lines; filters state (draft, finished, sample), language, made how, audience, own voices, stage set, figure, from
picture (owner, 2026-12-30; the pictures a story uses, its figures were cut from or its stage sets come from), newest
version only; sort last changed, newest, title, length; groups by stage set, picture and tag) with the door "Make a
story" (also in the empty state), the quick mark "Drafts" and pick mode (delete for all picked behind one parent
gate, which says how many other stories were made from them). What needs the whole story (lines, roles, stage sets,
figures, own voices, length) is read in the background after the cards show, and names from `drawings` only when a
story names something. While nothing is searched or filtered a chain of versions shares one card; otherwise every
story is listed;
cards with the first source picture (`DrawingThumbnail` of `drawings`, else paper), title, language, the marks as
chips and the date, "Edit" (a readable story; opens the story editor through `StoryEditing`) and a menu
(`storyMenu-<id>`) with "Make a new story from this", "Translate into …" and "Report this" (`reportStory-<id>`:
`reportStory` in `library/presentation/report_story.dart`, the parent gate and a mail draft through `ai_access`, the
story's texts only when included; plan language-check). Under "All" a chain of versions (the
stories linked by `basedOn`, `storyChains` in `library/domain/story_versions.dart`, numbered from the chain's start)
is one card: the newest version, a chip "Version n" that opens the versions sheet (every version with its number,
language, date and marks and the card's actions), and "EN · DE" when the chain has both languages; "Drafts" and
"Samples" list stories singly; tapping a draft opens it in the review, any other story plays through the `StoryStage` port (the theater's `playStoredStory`: `PlayableStories.byId`, which
loads and resolves the screens, then `validateScript`, `TheaterScreen` with the story's voice language
(`storyVoiceLanguage(story.language)`), so a German story speaks German in an English app; the theater's chrome follows
the app language); a story that can't be read or breaks a rule shows "This story can't be played"; deleting is behind
the parent gate, which says how many stories were made from it (they are rebased, not deleted). Without stories it
says where they come from and offers "Make a story". The shell passes the writer's doors (`onMakeStory`,
`onOpenDraft`, `onMakeNewFrom`, `onTranslate`): `library` doesn't use `maker` or `writing`.

**Samples** (plan [sample-stories](../plans/m4-story-writing-11-sample-stories.md)): `stories` installs its part of
the app's sample pack through two ports, called by the shell's sample install (`lib/app/sample_install.dart`) after
`drawings` installed the figures. `SampleStageSets` (part `stage_sets`; `PackSampleStageSets`, codec
`sample_stage_set_codec.dart`: `<id>.stage_set.json`, format 1, the screens in their stored JSON) saves each stage set
under its fixed id unless one with that id is there; after the install (`paintFlats`, plan
[sample-pack-artefacts](../plans/m5-single-sample-pack-artefacts.md)) it paints their screens' flat images with
`StageSetFlats`, screen by screen as saving a stage set made from pictures does, in the background once the shell has
remembered the install, so the stories never wait for them (a flat that fails is painted on first use).
`SampleStories` (part `library`; `PackSampleStories`) installs the
stage sets first, then each story file (`<id>.story.json`, the storage format) unless the library holds that id (also
an unreadable one); a story must carry the mark `sample`, origin demo, its own id and no `draft` mark, and goes
through the store's checks like any other. A story that fails is left out and tried again at the next start; the
shell remembers only what is in the library, so a sample the family deleted is never installed again. With a newer
pack, `replaceOutdated` replaces the installed sample stories that are stored in an older storage format (not read
until the public release) by the pack's; while one could not be replaced the shell doesn't remember the newer pack
and tries again at the next start. The same port
has the developer entry's two narrow operations (review "Lighting & looks" F4; ADR-0029): `removeMarked(mark,
stageSetIdPrefix:)` deletes every stored story with the mark and every stage set whose id starts with the prefix
(refusing the reserved marks `sample` and `draft` and an empty prefix; a guard test keeps its callers in
`lib/app/developer/`), and `castOnDevice(id)` says whether a stored, scripted story's cast figures are all in
`drawings`' `FigureCatalog` (the home's sample story and the packs' "can't play" counts). The pack is made
by `tool/sample_stories/` from eight made-up drawings (pack 2 since plan
[replace-real-drawings](../plans/m5-single-replace-real-drawings.md): 22 stories, 11 ideas in German and English, on
nine stage sets; pack 1 had eighteen on seven; pack 3, plan
[figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md), the same with its figures' sizes balanced once;
pack 4, plan [one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md), the same stories in
storage format v7, so samples installed in an older format are replaced; pack 5, plan
[own-lines-speakers](../plans/m5-single-own-lines-speakers.md), the same stories in storage format v8, the own
lines of `sample-story-our-lines` as rows whose speakers name their figures).
Since plan [sample-pack-artefacts](../plans/m5-single-sample-pack-artefacts.md) a sample picture has the rows and files
of a scanned picture used by the one-tap flow: the drawings bring their automatic plates, measured looks and the
actors' parts and mouths (asked once, recorded in `test/fixtures/drawings/photos/parts-answers/`), the stage sets'
flat images are painted after the install, every sample story carries `made-from-picks` beside `sample`, and the
sample figures carry English names (`tool/sample_stories/sample_names_en.dart`; the drawings' descriptions and the
stage sets' titles and settings stay German, as recorded).

## Stage sets
A *stage set* ([ADR-0015](../architecture/adr/0015-role-free-figures-and-stage-sets.md), plan
[stage-sets](../plans/m2.6-library-stage-sets-3-stage-sets.md)) is what the family builds and keeps to play stories
in: an optional title (typed up to 40 code points; up to 1,000 when it comes from the AI, nothing is cut), a setting
text (typed up to 500, stored up to 1,000; given to the story writer in M4), tags (the family's tag
rules of `resources`, the same as for figures) and 1–6 screens. A *screen* has a base, the paper fill
(`PaperScreenBase`, a script `Fill`) or a background plate (`PlateScreenBase` with its `FigureRef`), up to 24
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
- **Light layers** (plan [lights-and-toolkit](../plans/m4-lighting-looks-5-lights-and-toolkit.md), Decision 1):
  a fixed silent figure whose description has a `light` word (a sun, a moon, a lamp cut as a figure; the one-tap flow's
  sky bodies too) is left out of the flat image (`screenRecipe(screen, lights:)`; `StageSetFlats` asks its
  `LightLookup` port, `LibraryLightLookup` on `FigureCatalog`, its `figureLight` a `resources` `LightTags` read with
  `LightTags.of`, so every path paints the same key; its `plateLights` and `plateClouds` ask `drawings` for what that
  plate still shows, `FigureCatalog.lights` and `.clouds` with `plate:`, so a cut-out light a chosen plate kept painted
  is a plate light, review "Lights & stage" H4), so the theater can
  hide it by the time of day. A removed light word paints it back in. `StageSetFlats.lightsOf(screen)` gives the
  screen's lights (`screen_lights.dart`, sealed `ScreenLight` with its `light`, a `LightTags`: `PlacedScreenLight` as placed; `PlateScreenLight`, a light painted on the screen's plate, its box mapped into the screen), never stored. The
  theater reads them by flat image (`StageSetCatalog.flatLights`: the flat's owner screen through
  `StageSetLibrary.flatOwner`) and, for Play through's unstored previews, from `StageSetShowImages.lights`. Deviation
  from the plan's Decision 2 (carried by `ResolvedScreen` and `PlayableStory`): one lookup by flat image serves Play,
  Play through, Try on stage and the editor's scene start view alike.
- **A flat image's picture** (plan [lighting-part](../plans/m5-lights-stage-1-lighting-part.md), P2; ADR-0015,
  note "a flat image's picture"): where the plate lies in a plate screen's flat image (`PictureArea`, fractions of
  the image), the theater's stage opening. Computed, never stored: `FlatPainter.pictureArea(recipe)`
  (`LibraryFlatPainter` on `drawings`' `FlatImages.plateArea`, from the plate figure's box and the one contain rule),
  `StageSetFlats.pictureOf(screen)` and `tilePictureOf(screen)`; null for a paper base or a gone plate. The theater
  reads it the same way as the lights: by flat image (`StageSetCatalog.flatPicture`: the owner screen's plate for
  slot `screen`, its way's tile plate for slot `tile-0`) and, for a play-through's previews, from
  `StageSetShowImages.pictures`.
- **On stage** (`stage_set_show.dart`, plan [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md)):
  a stage set plays *through*, one scene per screen (see "Path of screens"). The cast (`stageSetCasting`) is the live
  figures over all screens as roles: the k-th live placement of a library figure on a screen plays that figure's k-th
  role, so the same figure on two screens is one cast member that glides across the pan. Roles are ordered actors,
  fixed figures that make sounds, movable figures, each by first appearance; at most six
  (`ScriptLimits.maxCharacters`) including figures the family adds; the roles that don't fit are painted into a
  preview flat image of each screen they stand on (`StageSetCasting.stillOn`). A fixed silent placement is painted
  into its screen's flat image even where the same figure is live elsewhere. Live figures stand at their places
  (`ShowFigure.moves` false for fixed figures, so they say their line but never exit). A stage set has no time of
  day: the show plays at the one the drawn sky of its screens and figures suggests (`skyTimeHint`; owner, 2026-12-31).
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
  (`ScreenCountBadge`, also in "try on stage") when there are several, and title. The tab starts with the find bar (plan [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md),
  [ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md); `stageSetsFindProvider`, `stageSetFields` in
  `stage_sets/domain/stage_set_fields.dart` over `StageSetListing`: targets title, setting, description, tags, its
  figures' names; filters scenes (one, several), base (a picture, paper), actors, tags, used, from picture (every
  scene's plate counts, `picturesOfStageSet`); sort last changed, name, scenes; groups by picture (the drawing of a screen's plate, paper sets under "Empty paper"), tag and
  story), with the door "New stage set" and pick mode (tags for all picked, delete behind one parent gate naming the
  stories once; not while the users are unknown). The screen chooser (`ScreenChooser`) has the bar with search and
  sort over the stage sets. A tap opens the stage set's page
  (`StageSetPage` in `stage_sets/presentation/stage_set_page.dart`, opened only by `openStageSet`; plan
  [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md),
  [ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md)): its picture and name; the rows "Made
  from" (the pictures of its plates and figures), "Figures" and "Stories", each a link through the doors
  (`storiesItemLinksProvider`, the `ItemLinks` type of `drawings`), with the tags below them; "Make a story" first
  (on a library trip "Add to my story"), one "Play" for every stage set with "Try with other figures" beside it, and
  "Edit"; "Let the AI describe", "Duplicate and edit", "Rename" and "Delete" (behind the parent gate) under "more".
  "Stage set from an image" ends on this page (exploration U28): `makeStageSetFromImages` opens it through the door
  once the editor saved, on top of where the flow began; the story maker's own way (`showPage: false`) goes on
  writing instead. The language check's "Change the stage set" opens the editor at the description
  (`editStageSetDescription`). Tiles of stage sets and stories made in this app run carry `drawings`' "New" mark
  until opened.
- **Editor** (`StageSetEditorScreen`): the path of screens (`StageSetPath`, see below) and a 16:9 canvas of the
  current screen (`StageSetCanvas`, live figures marked) with drag, pinch and tap to select; the selected figure's panel (to front, to back, remove, stage role, makes sounds, name,
  description, its figure's tags), the set's title, setting and tags, the base (paper presets, or any figure as a
  background, plates first, filtered by default role: `BackgroundFigures` in `stage_sets/presentation/background_figures.dart`,
  shared with the "Add scene" dialog), and the figure picker (filter by drawing: each chip shows
  the drawing's title, else its day from `drawingChipLabels`, with a 48 px thumbnail; drawings without figures are left
  out (exploration U27); or by tag). Opened after "Check the results" of a stage set description
  (`showDescription: true`), the editor scrolls to the described fields (exploration U22). The panel's order (usability review U11): notes; the arrange buttons,
  "Balance sizes" and the selected figure's settings (once the scene has figures); "Add figures"; the background; the scene's move and
  delete buttons; title and setting. Adding a figure selects it and scrolls the panel to its settings. Actors stay
  allowed as backgrounds (owner, 2026-12-14); the role filter hides them. Notes for a missing figure or plate (they are dropped on save) and
  a hint when more than six distinct figures are live over all screens. "Play through" (app bar) plays the unsaved
  draft. Leaving with unsaved changes (back, system back; a new set from an image always counts as changed) asks
  "Save", "Discard" or "Cancel" (`askToLeave` in `themes`, the look's `PaperDialog`, shared with the figure review).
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
  and its name, and then balanced (`balancedParts`, below); no title. In the editor a plate base with a recipe whose drawing still exists offers "Change what
  stays": the chooser opens again with the recipe's parts taken out (`AllCutOutsRemoved`: all current cut-outs);
  "Next" pops a `PlateChoice`, the editor swaps the base to the new plate, adds the newly taken-out parts at their
  places (parts already placed are not added twice) and removes the placed parts that went back into the background.
  It acts on the current screen; a replaced plate still shown by another screen of the draft is kept.
  **Balancing figures** (plan [figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md); the lights round's
  section 6): `balanceFigures` in `stage_sets/domain/balance_figures.dart`, pure, its numbers in `BalanceTuning`,
  brings a screen's cast to sizes that can be seen and fit into the picture (the plate's rectangle by `drawings`'
  `containedInFlat`, the whole stage on paper). Actors (role `actor`; a movable figure that makes sounds is a prop)
  decide: their middle height is the median, kept within 0.20–0.46 of the stage height; each becomes middle ×
  (drawn ÷ drawn median)^0.6, within 0.14–0.46 (`huge` size class: up to 0.80), the tallest at most 3 × the smallest;
  the widest row (foot lines within 0.10) takes at most 78 % of the picture's width and the cast's boxes at most 32 %
  of its area, otherwise all shrink (none under 0.12). Props change by the cast's mean factor, never enlarged and never
  shrunk under 0.06; fixed figures (scenery) stay. Actors and props then stand inside the picture (2 % margin, 5 %
  headroom), neighbours in the widest row overlapping by at most 15 %. A cast that already keeps these limits keeps its
  sizes, so balancing twice changes nothing the second time. `StageSetFromPictures.choose` balances its parts
  (`balancedParts`, with `hugeFigures` from the AI scan's size classes, a top-level function in
  `domain/start_size.dart` shared with the sample pack's builder), so every stage set made from pictures (one
  image, several, the AI scan's drafts, one-tap) starts balanced; the editor's "Balance sizes" (`BalanceSizesButton`
  in `presentation/balance_button.dart`, under the arrange buttons, disabled without an actor) balances the open
  screen through the use case `BalanceScreen` (`domain/balance_screen_use_case.dart`, review "Lights & stage" H7; the
  button keeps only its UI state) with a snack bar's "Undo". A show never balances: it plays the stored placements; stage sets made before
  stay as they are until the button is used. Where a figure was drawn stays `drawings`' fact (`originalPlace`); how
  big it stands is the stage set's. The sample pack 3 was rebalanced once by `tool/sample_stories` (its stories too:
  each role balanced once per screen, its placements and scale steps by the same factor).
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
**The look** (plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md)): the stage set editor and "stage set from an image" are
`PaperScreen`s; the editor's stage and the preview of the image flow lie on `drawings`' neutral `DrawingMat`; a
figure's role is a `LookChoiceTile`, "Save" and the show's mark stand beside the heading or under it, and a
running save, show or balance shows the busy mark on its button. The way sheet (usability U12) starts with nothing
chosen: the directions and the repeating piece are tiles, the chosen piece is shown three times side by side
(`WayTilePreview`) and the way's length as one frame per scene with a minus and a plus (`WayLength`). The add-scene
dialog is a `PaperDialog` of tiles. Layouts follow the screen's shape, not the room the keyboard leaves.

Plan [wide-stage-sets](../plans/m2.6-library-stage-sets-6-wide-stage-sets.md) (owner decisions 2026-12-10, trimmed
batch). A stage set's screens form a *path*: an ordered list of up to six, each the size of the stage; each way names
only its direction from the previous screen, so going right and then left reaches a new screen, not the first one.
A way may pass one *repeating tile* (a paper fill, or any figure, usually a background plate, shown contained and
centred on paper, without figures) that scrolls for 1–8 screens before the screen stops in view.

| Stage set | Script (the theater's `buildStageSetShow`) |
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
exceeds 90 s (`ScriptLimits.maxPlayThroughLength`; a story's own limit is 200 s since plan writer-pipeline), greetings after the first screen become wiggles, then the travels are shortened to fit (at least 1 s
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
beside them. The open keyboard doesn't count: a phone in portrait keeps its layout while typing (turning to the wide
layout rebuilt the field being typed into, which lost its focus and closed the keyboard on an iPhone), and only the panel
shows until the keyboard closes (the canvas and the strip are kept, not rebuilt), so a small phone or a large text size
still leaves the field room. A phone held sideways hides the strip while the keyboard is open, which leaves no height
for it; a tablet keeps it.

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

### The story's page
In the look since plan [design-home-library](../plans/m5-themes-design-10-design-home-library.md), as are the Stories
and Stage sets tabs and the stage set's page (`PaperScreen`, `PaperCard`, `IconAction`, notes at the top edge); the
audience chip draws the look's icons until plan audience-icons-logos.

Plan [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md). A story's card opens `StoryPage`
(`library/presentation/story_page.dart`, opened only by `openStory`; a draft's page is its review, reached through
`StoryDoors.onOpenDraft`); the card's round button still plays at once. The page: the title, the language and what
is wrong with a story that can't be read; "Made from" (`StoryMadeFrom`: its stage sets, the figures of its cast and
its pictures, as links); "Play" first, "Edit", and under "more" "A new story from this", "Translate", "Report" and
"Delete" behind the parent gate. The story review shows the same "Made from". In the review's cast a tap on a role
offers "Open the figure" and "Not a figure" (`putFigureBack` of `drawings`); afterwards the draft is as it was (the
writer's answer is kept), and under the cast a line says the role has no picture any more and offers "Write again".
The stage set editor's figure panel has "Not a figure" too; after a yes the figure leaves every screen of the stage
set being edited.

## Playing through the theater
`stories` doesn't use `theater` ([ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)): its
screens open shows through ports that the theater implements and the app shell wires (`lib/app/stage_wiring.dart`,
`stageOverrides()`, applied by `runKritzelTheater` like `usageOverrides()`):
- `ShowStage` (part `stage_sets`, `showStageProvider`): `playStageSet(context, set, available:, extras:, stored:)` (the
  Stage sets tab's and the editor's "Play through": the editor plays the unsaved draft with `stored: false`) and
  `tryOnStage(context, stageSet:)`.
- `StoryStage implements ShowStage` (part `library`, `storyStageProvider`): `playStory(context, StoryId)` (the Stories
  tab's tap). It sits in `library` because `StoryId` does; `storyStageOverrides(stage)` gives both providers the same
  instance. Unwired, every call throws `StateError('StoryStage not wired')` (`UnwiredStoryStage`, `UnwiredShowStage`).
- What the theater reads, in `stories`' own terms: `PlayableStories` (the story, its play-time script, palettes and
  voice language), `StageSetCatalog` (the stage sets, a stored flat image's bytes and its light layers
  (`flatLights`) and where its picture lies (`flatPicture`), a play-through's images, lights and pictures painted or looked up by `stageSetShowImages`) and `stageSetCasting` with `ShowFigure` (who plays: rules the stage set editor
  uses too). Try on stage, Play and Play through themselves are the theater's ([theater](theater.md#performance)).

## Editing through the editor
`stories` doesn't use `editor` (ADR-0023): the Stories tab's "Edit" (`editStory-<id>`) and the review's "Edit"
(`reviewEdit`; the draft is stored already, the review shows it as edited when the editor closes) call
`StoryEditing.edit(context, StoryId, {LinePath? at})` (part `library`, `storyEditingProvider`; `at` opens that line,
the language check's fix for a story line, plan language-check), which the app shell wires to the
editor's `EditorStoryEditing` (`lib/app/editor_wiring.dart`, `editorOverrides()`, applied by `runKritzelTheater`).
Unwired, it throws `StateError('StoryEditing not wired')` (`UnwiredStoryEditing`). The editor loads and saves through
`StoryLibrary`, edits with the script's pure operations ([Script (part)](#script-part)), shows a scene's screen as
`PlayableStories.of` resolves it, swaps a scene's background with `showScreenChooser` (part `stage_sets`: paper and
every stage set's screens on `StageSetCanvas`; it returns a `ScreenBackdrop` by `screenRefOf`, or paper; plan
[manual-adjustment](../plans/m4-story-writing-9-manual-adjustment.md)) and plays from a scene through
`StoryStage.playDraft`; `story_uses` indexes the recordings of the lines (`storyUses`), so `audio` learns where a
recording is used through `ResourceUsage`. Plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md); [editor](editor.md).

