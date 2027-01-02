---
type: Decision
title: "ADR-0018: Parts of `stories`; stage sets stay in `stories`"
description: Accepted and built - stories gets enforced inner parts like drawings (stage_sets, writing, sharing, library), each with its own layers and a part barrel, checked by parts.stories in architecture-rules.json; the data stays in stories.sqlite with each table owned by one part; stories reads figures only through a narrow FigureCatalog port of drawings; no stage module and no .story sharing module for now.
tags: [adr, stories, structure, stage-sets, story-generation, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T10:00:00Z }
---

# ADR-0018: Parts of `stories`; stage sets stay in `stories`
Status: **accepted** by the owner on 2026-12-18 ("as recommended"), from the architecture check of the story spike
(plan [story-generation-spike](../../plans/m4-story-spike-3-story-generation-spike.md), Decision 10;
[evaluation](../../evaluations/story-generation.md), "Architecture: the `stories` seam"). **Built** on 2026-12-19 by
plan [stories-parts](../../plans/m4-story-foundations-2-stories-parts.md) with the amendment below (review B3 and B5 of
the [Story spike review](../../evaluations/architecture-review-story-spike.md)).

## Context
`stories` owns stories and, since [ADR-0015](0015-role-free-figures-and-stage-sets.md), stage sets. In December 2026
it has about 8,440 hand-written lines, about 88 % of them stage set code (an earlier count of 11,400 lines, 54 % stage
sets, included the generated drift code; review B11): model, editor, library tab, drafts
from the AI scan, the stage set AI and the `stage_set*` tables in `stories.sqlite`. The rest of M4 adds story writing
(a `ScriptAuthor` port with its own LLM format), a prompt screen, the review with change requests and a story editor,
roughly 6,000–8,000 more lines. The story spike showed what writing needs from the rest of the module:

- a scene refers to a stage set screen;
- the writer reads stage sets (screens, ways, placed figures) and figure metadata (names, roles, descriptions,
  character links);
- the `.story` export resolves a scene's stage set screen into a snapshot (plate and figures).

Only `stories` uses stage sets. Architecture §11 named two seams if the module grew: a `stage` module for stage sets
and a module for `.story` sharing. The architecture review of the batch "AI scan" found that `stories` sees the whole
`DrawingLibrary` port, including the AI writes (A6), and that stage set draft rules sit in `stories/presentation` (A9).

## Decision
1. `stories` gets **enforced inner parts**, like `drawings` (ADR-0017, plan drawings-inner-parts). Each part has its
   own `domain/`, `data/` and `presentation/` folders and a part barrel `lib/features/stories/<part>/<part>.dart`;
   other parts use it only through that barrel, checked by `parts.stories` in `architecture-rules.json`:
   - `stage_sets`: the stage set model, editor, library tab, drafts, the stage set AI;
   - `writing`: the `ScriptAuthor` port, the LLM format, the prompt and review screens, the change round;
   - `sharing`: the `.story` export and import with the snapshot;
   - `library`: the story list and the story storage.
2. The data stays in `stories.sqlite`; each table belongs to one part, which alone reads and writes it.
3. `stories` reads figures only through a narrow read port of `drawings`, `FigureCatalog` (`drawings`, `figures`,
   `figure`, `spriteBytes`, `figureMetadata`, `drawingMetadata`, `changes`, later the character links), exported by the
   `drawings` barrel in place of `DrawingLibrary`. Writes keep their own ports (`BackgroundPlates`, `FlatImages`)
   (review A6).
4. The stage set draft rules and the size class → start size mapping become pure functions in
   `stories/stage_sets/domain` (review A9).
5. No `stage` module and no `.story` sharing module for now.

## Alternatives
- **A `stage` module** (stage sets with their own `stage.sqlite`, `stories → stage`): a clearer level 1, but a new
  top-level module, moved data ownership, a table move between database files and a new module dependency, without a
  second user of stage sets. It stays the next step when one appears (for example a free-play stage) or stage sets need
  their own data file; the `stage_sets` part's barrel already is that seam.
- **A `.story` sharing module:** rejected; it needs stories, stage sets and figure snapshots, while `stories`' share
  button needs it, which makes a cycle or app wiring for one button.
- **No change:** rejected; M4's growth would land in a module without inner boundaries.

## Consequences
- Level 1 doesn't change: no new module, no new module dependency.
- `docs/modules/stories.md` gets a level-2 view of the four parts when they are built; the boundary check compares it
  with the code, as for `drawings`.
- The plan that carries this out moves files without changing behaviour, then later plans add to the parts.
- Moving `stage_sets` into a module later is a folder move plus a database split.
- `stories` loses access to `drawings`' AI writes (`applyAnalysis`, `setFigureDescription`, …), which only
  `drawings` itself needs.

## Amendment (2026-12-19, built by plan stories-parts)
- **Part map** (review B3), in `parts.stories` of `architecture-rules.json`: `stage_sets: []`, `library:
  [stage_sets]`, `writing: [library, stage_sets]`, `sharing: [library, stage_sets]`. `stage_sets` is the bottom part.
  `writing` and `sharing` are created by their first file (the boundary check ignores a part listed without a folder);
  today `library` holds the Story model, the storage codec with its JSON Schema and the Stories tab, `stage_sets`
  everything stage set. The module page has the level-2 view ([stories](../../modules/stories.md#structure-level-2)).
- **One database:** `StoriesDatabase` lives in `stage_sets/data/` and reaches other parts' `data/` only through the
  data entry `stage_sets/stage_sets_data.dart`. Every table belongs to one part, recorded on the module page; only the
  owning part's store queries it (from the story store on, through a drift accessor per part). The table classes of
  every part sit in (or are imported by) the database file, since a `stage_sets` file importing `library` would be a
  part cycle; ownership is therefore checked in review, not by the checker. Rejected: a separate bottom part `store`
  (a part without a domain every part would depend on) and the database in `library` (`stage_sets` may not use
  `library`).
- **`FigureCatalog` complete** (review B5): `changes`, `drawings`, `drawing`, `drawingBytes`, `figures`, `figure`,
  `spriteBytes`, `hasMask` (the one former `maskBytes` use), `allTags`, `figureMetadata`, `drawingMetadata`;
  `DrawingLibrary` implements it, `figureCatalogProvider` serves it, and the `drawings` barrel exports it in place of
  `DrawingLibrary` and `drawingLibraryProvider`. The chosen plate's delete is `BackgroundPlates.deletePlate(FigureId)`
  (only a plate made on request). `stories` makes no other write to `drawings` (its `save` calls are the stage set
  library's).
- **Usage across parts:** `stage_sets` learns which stories use a stage set through `ResourceUsage`
  ([ADR-0020](0020-resources-share-a-vocabulary.md)), implemented in `library` and wired by the module's providers,
  from plan 5 of the batch "Story foundations" (the story store); this replaces the `StageSetUsage` port review B3
  proposed.
- **Draft rules** (Decision 4): `stage_sets/domain/stage_set_drafts.dart` (which cut-outs start taken out, the
  six-scene rule with its one-per-photo exception, the first hinted title and setting) and
  `stage_sets/domain/start_size.dart` (size class → start size → start scale).

## Note (2026-12-19, plan story-store)
- The first tables of `library` (`stories`, `story_uses`) are declared in `stories_database.dart` as decided and
  queried only through `library`'s drift accessor `StoryStoreAccess` (`library/data/story_store_access.dart`);
  `stage_sets_data.dart` exports them (and their generated table types) to other parts' `data/`.
- One `StoriesDatabase` per app run: `storiesDatabaseProvider` in `stage_sets` opens it, and both the stage set library
  and the story store use it without closing it (two drift instances on one file would race the migration).
- The usage across parts is wired as decided: `stage_sets` reads `stageSetUsageProvider` (no users by default),
  `library`'s `storiesUsageOverrides()` points it at `StoriesResourceUsage`, and the composition root applies it.

## Amendment (2026-12-19, [ADR-0023](0023-theater-performs-stories-keep-formats.md))
`stories` gets a bottom part `script` (the former module `story_script`); the part map is `script: []`,
`stage_sets: [script]`, `library: [script, stage_sets]`, `writing` and `sharing`: `[script, library, stage_sets]`.
Playing moved to the theater: `stage_sets` declares the `ShowStage` port and the read port `StageSetCatalog`, `library`
the `StoryStage` port and `PlayableStories`; Try on stage and the show builders left `stage_sets` for the theater's
part `performance`. `stories` no longer depends on `theater`. Built by plan [theater-performance](../../plans/m4-story-writing-2-theater-performance.md).

## Amendment: `writing` built (2026-12-19, plan [script-author](../../plans/m4-story-writing-5-script-author.md))
The part `writing` exists, using `script`, `library` (the `StoryBrief`) and `stage_sets` (the chosen stage sets, screen
references, `placedStartScale`) through their entries and `drawings` through `FigureCatalog` (its `data/` reads the
figures' facts). It owns no table. Table ownership inside the one database is now checked by a test
(`test/architecture/stories_tables_test.dart`, review C8): a table's getter, companion and row class appear only in its
owning part's `data/` and the database's own files.

## Amendment: library candidates (2026-12-21, plan [story-types-b-c](../../plans/m4-one-tap-story-4-story-types-b-c.md))
`writing` may offer the writer things the family didn't pick: library candidates, text only, pre-selected on the
device. The pre-selection (`writing/domain/library_candidates.dart`) is pure domain code in the part that owns the
request; it reads text facts through `drawings`' `FigureCatalog` (one new bulk read, `figureEntries()`), the stage
sets and their descriptions through `stage_sets`' entry, and the usage counts through `library`'s
`storiesResourceUsageProvider`; the fixed tag words' labels come in as data. The writer chooses among the candidates;
the drawings of those it casts or plays on join the story's `sources`, as for the one-tap story. No new module
dependency, no table, no format change. The builder's trip into the library is a door `writing` defines
(`VisitLibrary`) and the composition root wires to the library screen, so `stories` and the library tabs stay
unaware of each other.

## Amendment: versions and translation (2026-12-21, plan [versions-and-translation](../../plans/m4-one-tap-story-5-versions-and-translation.md))
- **A translation is a new story** based on the original (`basedOn`, the other language, the `draft` mark, the
  original's other marks and unknown fields kept, every recording and the brief's own lines dropped), made like "Make a new story from this"
  (`newVersionOf`). No format change: a chain of versions is the stories linked by `basedOn`, grouped on the device
  (`library/domain/story_versions.dart`, `storyChains`); numbers count from the chain's start.
- **The translator is a port of `writing`** (`StoryTranslator`, use case `TranslateStory`), its adapter
  `OpenRouterStoryTranslator` in `writing/data` on the `story` slot of the wired `AiGateway` (no second client, no new
  `appOverrides()` entry). Which texts a story has and how new ones are put back is a rule of the contract:
  `storyTexts` and `withTexts` in `stories/script` (pure; an unknown id, an empty or too long text is refused, the
  result is checked like every edit). The texts go to the AI only after the parent's consent, with the send notice and
  `data_collection: deny`, as the writer's.
- `library` shows the chains and offers "Translate into …" through a door it defines (`onTranslate`), wired by the
  shell to `writing`'s `translateStoryFrom`, as "Make a new story from this"; the target language
  (`translationTargetOf`) lives in `library/domain/story.dart`, which both use.

## Note: the library trip's rules (2026-12-21, plan [review-fixes-one-tap-story](../../plans/m4-single-review-fixes-one-tap-story.md))
Review E6, decided by the owner 2026-12-21: what the builder's trip into the library collects (each stage set and
figure once, in order) and which doors it hides (the Stories tab's "Create a story", a draft's review, "Make a new
story from this" and "Translate", the Images tab's "Make a story"), its snack bar and its bar are `writing`'s rules
(`writing/presentation/library_doors.dart`: `LibraryStoryDoors.home()`/`.trip(…)`, `LibraryTripCollector`,
`LibraryTripBar`, exported through the barrel). The app shell's `LibraryHomeScreen` only composes the tabs with the
doors it is given, and `visitLibrary` only wires `VisitLibrary` to that screen. No new part or module dependency
(`writing → library, stage_sets` and `stories → drawings` exist).

## Amendment: the part `one_tap` and one write path (2026-12-21, plan [write-story-one-tap-part](../../plans/m4-single-write-story-one-tap-part.md))
Review E1 and E2 of the batch "One-tap story", decided by the owner 2026-12-21 ("E1–E8 -> fix everything as
recommended"):
- **One write path.** "Write a story" is the use case `WriteStory` in `writing/domain` (ADR-0002 amendment): the
  request, the writer, the story's drawings by one rule (the pictures, the drawings behind the brief's stage sets, those
  of the library's candidates the story uses), the draft and its store, a late story kept, the change round and a new
  version. The maker's controller keeps only screen state; the one-tap use case calls the same use case instead of its
  copy (the copies had drifted once, commit 560c248).
- **A fifth part `one_tap`** above `writing` (`one_tap → writing, library, stage_sets, script`): the "Create a story"
  chooser, "One picture, one tap", "One idea, one tap" and the library tabs' story doors (`LibraryStoryDoors`, whose
  home form hands the tabs the chooser; leaving it in `writing` would need `writing → one_tap`, a cycle). The trip's
  collector and bar and the remembered choices (the maker's library switch too) stay `writing`'s. No new module, no
  module arrow, no table, no format change; `stories.dart` exports the same names.
- **Sizes** (hand-written lines, 2026-12-21): `writing` 9,422 → about 7,810, below D9's mark of about 8,000; `one_tap`
  about 1,890; `stories` about 24,020. The mark stays: `stories` is revisited when `writing` passes about 8,000 lines
  again (with "Lighting & looks" plan 6 or the `sharing` part).

## Amendment: the part `maker` (2026-12-23, plan [story-maker-part](../../plans/m4-single-story-maker-part.md))
Review "Lighting & looks" F1, decided by the owner 2026-12-23 ("f1: yes ... plan in all of the fixes as recommended"):
`writing` had passed D9's mark again (10,048 hand-written lines after the batch "Lighting & looks").
- **A seventh part `maker`** above `writing` (`maker → writing, library, stage_sets, script`; `one_tap → maker` too):
  "Make a story" and its review with their controller and the `Maker…` problems, the shared writing widgets, the
  doors (`openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom`), the library trip, "Translate this story"'s screen and
  the remembered way to create a story (`CreateStoryChoices`, its preference key and format unchanged: the remembered
  choice survives the update, no migration). `writing` keeps the writer and the translator: the ports, the request, the
  LLM formats and adapters, `WriteStory`, `TranslateStory`, `StoryMaking` and the maker session's pure rules
  (`story_session.dart`, which `WriteStory` uses), and its providers; it has no screens. No `maker → ai_wishes` (the
  wishes stay inside `WriteStory`).
- **Two couplings decided the cut:** the translate screen opens the review and the review opens it, so the screen
  moved with the review (a callback seam was rejected); `WritingProblemCard` takes a `MakerProblem`, so the widgets
  moved with the controller's problems. Names stay (`writing_widgets.dart`, `WritingProblemCard`, …); only folders
  changed. No new module, no module arrow, no table, no format change; `stories.dart` exports the same names.
- **Sizes** (hand-written lines, 2026-12-23): `writing` 10,048 → 7,283, below the mark; `maker` 2,790; `one_tap` 1,886;
  `stories` 29,370. The next mark for `writing` is about 8,000 lines again, revisited by the architecture review after
  the easy AI access batch, whose plan 1 moves the writer's send-retry-repair loops to the gateway first. With `maker`,
  `stories` has seven parts (eight with the planned `sharing`).

## Amendment: the part `translation` (2027-01-02, no plan: the cut named since 2026-12-26)
`writing` was past its size mark again (9,653 of 9,000 lines), and the cut named for that case was taken, as a pure
move: no behaviour, prompt, format, string or table changed.
- **A part `translation`** beside `writing` (`translation → script, library`; `maker → translation` too; `one_tap`
  doesn't use it): the `StoryTranslator` port, the use case `TranslateStory`, the adapter
  `OpenRouterStoryTranslator` with its own LLM format, and the two providers. Its screen stays `maker`'s. `stories.dart`
  exports the same names.
- **No arrow between the translator and the writer.** What both used moved to where it belongs or is now each part's
  own: the rules a new version follows (`newVersionOf`, `withAudience`) and the places of a story's texts in a request
  (`sent_texts.dart`) are `library`'s; the translator has its own `TranslationAiProblem`, mapped one to one from
  `ai_access`'s failures, as the writer, the playwright and the analyzers have theirs; the lengths it asks for are
  stated in its own format, and a test holds them to the writer's. `translation → writing` was rejected: it would have
  needed the writer's private adapter helpers in its entry.
- **Sizes** (lines, 2027-01-02): `writing` 9,653 → 8,940, `translation` 694, `library` 5,782 → 5,898, `stories` 44,368.
  The mark stays 9,000; the named next cut is a part `request` below `writing` (what the writer is asked, about 2,410
  lines).
