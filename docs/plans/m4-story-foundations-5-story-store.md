---
type: Plan
title: "M4 · Story foundations · 5/5 · Story store and where things are used"
description: "Stories are saved, loaded, listed and deleted in stories.sqlite through the storage codec, validated before every save; a story_uses index written in the same transaction answers 'where is this used' through the ResourceUsage port of ADR-0020, wired in lib/app for drawings and inside stories for stage sets. With it: 'used in' on figures and a Figures view by story (the 'Library view by story' line), delete dialogs that name the users behind the parent gate, the owner's 'Overwrite' or 'Save as a new copy' when a used stage set is edited, a Stories tab that lists, plays and deletes stories with the source picture as thumbnail, and stories that always play in their own language's voices."
tags: [plan, stories, resources, drawings, drift, storage, usage, language, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T22:00:00Z }
contract_version: 3
plan_id: story-store
milestone: M4
batch: "Story foundations"
revision: 1
mode: detailed
baseline: dc6733f
---
# M4 · Story foundations · 5/5 · Story store and where things are used

Ticket: none. TASKS.md, M4: "Story store" (save/load in `stories.sqlite` through the storage codec, `validateScript`
before save), "Library view by story", "Story card shows its source drawing" (the thumbnail; the ids are stored since
plan 4), the resources spike's decisions 5 and 6 and slicing step "Story store" ([report](../evaluations/architecture-spike-resources-audio.md);
owner 2026-12-18: "we should know the relations: which picture did which figures come from, which stagesets own which
figures and sounds etc."), the owner's rule for used stage sets (review B4, ADR-0022), and the owner's addition of
2026-12-18: a story always plays in its own language. Batch plan 5 of 5 (the last): after plan 4 is merged; closes the
batch. Mode **detailed**: a new persisted table set with a migration, a cross-module port wired in the composition
root, delete and edit dialogs.

## Outcome and scope
- **Outcome:**
  - `StoryLibrary` (port in `stories/library/domain`, drift store in `library/data`): `changes`, `stories()` (summaries
    newest first: id, title, language, dates, sources), `story(id)`, `save(story)` (validates the screen-resolved
    script with `validateScript` and refuses an invalid one with its issues; writes the story and its `story_uses` rows
    in one transaction), `delete(id)`, `deleteAll()`. A story saved under older limits still loads (ADR-0006).
  - **Where used:** `ResourceUsage` (in `resources`: `usesOf(ResourceRef) → List<ResourceUse>` with the user's ref
    and title, and `allUses(ResourceKind) → Map<ResourceRef, List<ResourceUse>>` for grouped views), implemented by
    `stories` from `story_uses` (stories) and from stored stage sets (figures and plates on screens; `StageSet.usedFigures`).
    `drawings` asks it for figures, plates and drawings (wired in `lib/app`); `stage_sets` asks it for stage sets and
    screens (wired inside `stories`).
  - **Library:** a figure's sheet shows "Used in" (stage sets and stories); the Figures tab gets a view "By story"
    (next to the existing views); deleting a used figure, drawing, stage set or screen names its users in the parent
    gate's dialog ("Used in 'Dragon trip', 'Bedtime' and 2 more"), then proceeds; users fall back (placeholder figure,
    paper fill).
  - **Used stage sets (owner):** saving a stage set that stories use asks "Overwrite (N stories play the change)" or
    "Save as a new copy" (asks a new name; the copy is the saved edited version; the original stays for the stories).
    No gate (it changes, doesn't delete).
  - **Stories tab:** lists the stored stories as cards (title, the first source picture as thumbnail or a paper
    placeholder, date), plays one, deletes one behind the parent gate; an empty state explains that stories come from
    the story writer. "Delete all data" includes stories.
  - **Story language (owner, 2026-12-18):** a stored story plays with the voices of its own `language` (narrator, app
    voice, Personal Voice of that language), never the app's current language; only the UI around it follows the app
    language. New stories get the app's language (the writer will set it; tests and the sample show as today).
- **Acceptance:** store, migration and usage unit tests; widget tests of the Stories tab, the figure sheet, the dialogs
  at phone and tablet sizes (portrait, landscape; de, en); an integration test that seeds stories through the store
  and walks list → play → delete, and figure delete with users; boundary check 0.
- **Non-goals:** no way to create a story in the app yet (the writer, after the modifiers spike; **owner question 9**),
  no story editor, no `.story` export or import, no `ResourceSearch` and no `ResourceInfo` beyond what the dialogs need
  (their first users are the writer's pre-selection and the library search), no recordings (`audio`, "Record a line in
  place"), no "made by" (M5 line), no separate story language choice and no translation (new TASKS lines, owner
  2026-12-18).

## Repository and architecture
- `stories.sqlite` schema 2 (`StageSets`, `StageSetTags`, `StageSetFlatEntries`, `StageSetDescriptions`) in
  `stories/stage_sets/data/stories_database.dart` after plan 2 (Decision 2 there: shared database file, tables owned
  per part); migration helpers and dumps in `drift_schemas/stories/`, `test/features/stories/**/migration_test.dart`.
- Storage codec v2 and `resolveScreens` (plan 4) in `stories/library`; `Story.sources`, `Story.language`.
- `StageSetLibrary.showsFigure` and `StageSet.usedFigures`; the stage set editor's save path and `StageSet.copied`
  (duplicate in the Stage sets tab); `confirmByParent` (`lib/core/widgets/parent_gate.dart`); `FigureDeleter`
  (`drawings/library/presentation/library_providers.dart`, review B9: a use case in presentation; leave its place, add
  the users dialog around it).
- Cross-module wiring precedent: `MakeStageSetDrafts` declared by `drawings`, passed in by
  `lib/app/library_home_screen.dart`.
- Language today: `stage_set_play.dart:131` and `lib/app/app.dart:125` pass the app locale's language to
  `TheaterScreen(language:)`; plan 1 routes voices per `SpokenLine.language`.

```mermaid
flowchart LR
  subgraph stories
    lib_part["library part: StoryLibrary + story_uses (new), Stories tab (changed)"]
    ss["stage_sets part: editor save dialog (changed), delete dialog (changed)"]
    usage["StoriesResourceUsage (new): stories + stage sets"]
  end
  res["resources: ResourceUsage, ResourceUse (new)"]
  drw["drawings: figure sheet 'Used in', Figures view 'By story', delete dialogs (changed)"]
  app["lib/app (changed): wires usage into drawings"]
  usage -- implements --> res
  ss -- asks --> res
  drw -- asks --> res
  app -- "passes StoriesResourceUsage" --> drw
  lib_part --> usage
  ss --> usage
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Tables | Schema 3 (drift `stepByStep` with dump and migration test): `Stories` (id, title, language, created, updated, `documentJson` in the storage format, `formatVersion`), `StoryUses` (story id, kind, ref; index on kind + ref; cascade on story delete). Declared in the shared database file, owned by `library` and reached only through its `DriftAccessor` | ADR-0018 Decision 2, plan 2 Decision 2 | ADR |
| 2. Save rule | `save` resolves screens on a copy (plan 4's `resolveScreens`), runs `validateScript` on it, refuses on blocking issues (`StoryNotSaved(issues)`), then encodes the **unresolved** story (its `ScreenRef`s kept) with the storage codec and writes the row and its uses in one transaction; `story(id)` decodes and migrates older versions; a row of a newer version reads as "needs an app update" (shown, never overwritten) | ADR-0006, review A8's rule for newer records | ADR |
| 3. What `story_uses` holds | cast figures, scene figures and transform targets (`figure`), canvas items (`figure`), image backdrops and sources (`drawing`), screen refs (`screen` and their `stageSet`), recordings (`recording`, none yet) | Owner: know the relations | owner |
| 4. `ResourceUsage` | In `resources` (first user): `ResourceUse(user: ResourceRef, title)`, `usesOf`, `allUses`; `ResourceRef` for a screen is `screen:<stageSetId>/<screenId>` (the same opaque form as `ScreenRef`). Implemented once by `stories` (`StoriesResourceUsage`, in the `library` part: stories from `story_uses`, stage sets through the `stage_sets` barrel), exported by the `stories` barrel. `drawings` declares a provider `resourceUsageProvider` with a "no users" default; `stage_sets` declares its own with the same default. The `stories` barrel exports one `storiesUsageOverrides(...)` (a list of Riverpod overrides: `stage_sets`' provider → `StoriesResourceUsage`) and `StoriesResourceUsage` itself; `lib/main.dart` (the `ProviderScope`) applies `stories`' overrides and overrides `drawings`' provider with the same instance; integration tests use the same helper. No part cycle (`stage_sets` never imports `library`), no "used by" copies in providers | Spike decision 5; composition root wires modules (architecture check) | spike, owner, isaqb |
| 5. Dialogs | Delete (figure, drawing, stage set, screen): the existing parent gate dialog gets the users line when there are any; the delete then proceeds (no cascades across modules, no blocking). Edit of a used stage set: Decision 10 of plan 4 / ADR-0022, asked on save in the editor, only when the save changes a screen that a story uses (title, tags and description edits don't ask) | Owner's rule; spike decision 6 | owner |
| 6. Figures "By story" | A new `LibraryView` value in `drawings`' Figures tab, grouping figures under the stories that use them (via `allUses(figure)`); figures used by none under "Not in a story"; shown only when stories exist | TASKS "Library view by story" | TASKS |
| 7. Story language | `Story.language` (BCP 47 primary tag) decides the voice language (`de` → `de-DE`, `en` → `en-US`, others as given; the mapping is one pure function in `stories/library/domain`, tested); the Stories tab's play passes it to `TheaterScreen(language:)`; the caption chrome and buttons stay in the app language. `stage_set_play.dart` "try on stage" and the sample show keep the app language (they are not stored stories) | Owner, 2026-12-18 | owner |
| 8. Creating stories before the writer | None in the app (empty state); tests seed through the store; the developer player gets a debug-only "Copy into my stories" for bundle stories (figures it doesn't find play as placeholders) so the owner can check the tab on the phone (**owner question 9**) | The writer follows in two plans | owner question |

## Tasks
### T1 — Store and migration
- Decisions 1–3; `stories/library/{domain,data}/…`, the database file, `drift_schemas/stories/`, migration test from
  schema 1 and 2, store tests (save refuses invalid, round trip, uses rows, delete cascades, newer version untouched).
- Check: `dart run build_runner build` and `drift_dev make-migrations` clean; `flutter test test/features/stories`.

### T2 — `ResourceUsage`
- Decision 4; `resources/domain/resource_usage.dart`, `StoriesResourceUsage`, providers and overrides, `lib/app`
  wiring; unit tests (stage sets and stories as users; screen refs).
- Check: tests green; boundary check 0 (no part cycle, no new module dependency: `drawings → resources` and
  `stories → resources` exist since plan 2).

### T3 — Library: used in, view by story, delete dialogs
- Decisions 5, 6; `drawings` figure sheet, Figures tab view chooser, the delete flows of figures and drawings
  (`FigureDeleter` callers), `stage_sets` delete flows (stage set, screen); ARB strings.
- Check: widget tests at phone and tablet sizes, portrait and landscape, de and en.

### T4 — Used stage set: overwrite or copy
- Decision 5 in the editor's save (`stage_sets/presentation/stage_set_editor_screen.dart` or a small dialog file);
  `askLibraryName` (or the existing name dialog) for the copy; tests for both answers and for edits that don't ask.

### T5 — Stories tab and language
- Decisions 7, 8; `library/presentation/stories_tab.dart` (cards, thumbnail through `FigureCatalog.drawingBytes` of
  the first source, play with resolve + validate, delete behind the gate, empty state), "Delete all data" if it exists,
  the developer player's debug-only copy action.
- Check: widget tests (empty, a list, a story in the other language plays with that language's voice: a fake voice
  records `SpokenLine.language`).

### T6 — Integration tests
- `integration_test/stories_test.dart` (new): seed two stories (de, en) through the store; list, play (the voice probe
  reports the story's language), delete behind the gate; a figure used by a story: its sheet shows "Used in", deleting
  it names the story; a used stage set: edit → "Save as a new copy" with a new name.
- Check: Android phone and tablet in CI; no native change, no local iOS run.

### T7 — Docs and batch close
- ADR-0020 amendment (`ResourceUsage` built, `ResourceUse`), ADR-0006 amendment (the store validates before writing;
  `story_uses`), ADR-0018 note (the usage wiring between parts); `docs/modules/stories.md` (story store, tables per
  part, usage), `drawings.md` (used in, view by story, delete dialogs), `resources.md`; architecture §5 rows (data:
  stories, uses; shell wiring) and the level-1 label `shell -- "routes, wiring, settings, usage ports" --> stories`,
  §8 "Language" (a stored story keeps and plays its own language; the UI follows the app language), §12 terms (story
  store, where used); `TASKS.md`: "Story store", "Library view by
  story" and "Story card shows its source drawing" ticked (the two story language lines added by the planning
  stay open); `docs/log.md`.
- Check: OKF validator conformant.

### T8 — Delivery and batch close-out
- The batch pipeline: branch `feat/story-store`, `/code-review` medium, PR, CI green, merge. As the last plan of the
  batch it closes the batch on `docs/close-story-foundations` (CLAUDE.md: `Done` line, "Batches" line: the batch
  done, next the architecture review of the batch with `isaqb-software-architect`, then the story modifiers spike and
  the writer), docs-only PR merged once green.

## Verification
All gates; migration test from every older schema; the store's refusal of an invalid script; Android integration
tests in CI. Owner acceptance (pending in the PR): on the phone, the developer player copies two bundle stories into
the app; the Stories tab lists them, plays them in their language, deletes one; a used figure's "Used in" and delete
dialog.

## Authority
Repository edits as listed (including `lib/app/` wiring and `tool/story_player_main.dart`); local checks, simulators
and emulators. No new dependency. A `stories.sqlite` schema bump with migration is decided here. VCS writes as the
batch pipeline describes, including the batch close-out. Blocking questions: none.

## Review
Revision 1 — self-review; architecture check with `isaqb-software-architect` (planning mode) on the batch, findings
folded in; submitted for approval with the batch.

## Execution notes (nonbinding)
- Approved by the owner 2026-12-18 with the recommendations; plan 1 at revision 2 for role voices on every synthesized voice.
- Started 2026-12-19 on `feat/story-store` (from `origin/main` 5f47704 with plan 4's two close-out notes commits,
  kept for this PR); the worktree was clean (no foreign changes). Adapted to plans 1–4: the store's tables go into
  plan 2's shared `stage_sets/data/stories_database.dart`; the play path uses plan 4's `resolveScreens` +
  `StageSetScreenResolver` (its first caller) and `StageTheaterImages(palettes:)`; `Story.sources`/`language` as
  plan 4 left them.
- T1 done: schema 3 (`Stories`, `StoryUses` with index `story_uses_by_ref`, cascade), dump `drift_schema_v3.json`,
  `generated/schema_v3.dart`, migration tests v2 → v3 (and every upgrade path); `StoryLibrary` port
  (`library/domain/story_library.dart`: `StorySummary` with `problem` newer/damaged, `StoryNotSaved`,
  `StoryUnreadable`, `usersOf`/`allUses`), `storyUses` (Decision 3) and `storyVoiceLanguage` (Decision 7) in
  `library/domain`; `DriftStoryLibrary` (`library/data`); 13 store tests, uses and language tests. Decisions:
  (a) `save` runs `validateScript` on the story's own script, **without resolving screens first**: validation
  accepts a `ScreenBackdrop` whatever it names, so the resolved copy validates the same, and resolving at save would
  paint flat images as a side effect (resolution stays at play, plan 4's rule); (b) one shared `StoriesDatabase`
  (`storiesDatabaseProvider` in `stage_sets`, `StoriesDatabase.onDevice()`): two drift instances on one file would
  race the schema migration; both libraries take `closeDatabase: false` from it; (c) `stories()` reads `sources`
  by decoding each document (no extra column); a newer row shows with its row's title, language and dates.
- T2 done: `ResourceUsage`, `ResourceUse`, `NoResourceUsage` in `resources` (with a `changes` stream, so the
  Figures tab's view by story reloads when stories change); `StoriesResourceUsage` (`library/data`: stage sets
  first via `usedFigures`, then stories; a plate is a figure of `drawings`, so both kinds find both);
  `storyLibraryProvider`, `storiesResourceUsageProvider`, `storiesUsageOverrides()` (stage_sets'
  `stageSetUsageProvider` → the stories' answer); `drawings`' `resourceUsageProvider` (default no users);
  `lib/app/usage_wiring.dart` `usageOverrides()` applied in `lib/main.dart`. Decision: the stories barrel exports
  the provider `storiesResourceUsageProvider` instead of the class (the composition root needs "the same
  instance", which a provider gives; nobody constructs the class outside). Tests: 7 usage tests, 2 wiring tests;
  boundary check 0.
- T3 done: `confirmByParent(detail:)` and `usedInText` (`lib/core`: "Used in “A”, “B” and 2 more.", up to three
  named); the figure sheet's "Used in" (stage sets and stories as chips, or "Not in a stage set or story yet");
  `LibraryView.byStory` + `groupByStory` (`drawings/library/domain/usage_groups.dart`; stories by title, then "Not
  in a story"); `LibraryLoader(alsoOn:)` reloads on usage changes; figure and drawing deletes name their users
  (a drawing: its own users and those of its figures and plates, which go with it); the stage set delete and the
  editor's screen delete name the stories. Decisions: "By story" shows once a story uses a figure (not merely when
  stories exist: with none of the library's figures in a story the view would hold only "Not in a story"); a
  chosen "By story" shows as "All" when it disappears; the Stage sets tab treats it as "All". The editor's screen
  delete keeps its own confirmation (no parent gate: it changes a draft, saved only with the editor) and names the
  stories there. The users line names stage sets and stories by title (untitled: "My stage set"/"My story").
- T4 done: the editor's save of a stored stage set compares each stored screen with the edited one (its encoded
  form, so ways, bases and figures count; title, setting and tags don't) and asks only when stories play a changed
  or dropped screen: "Overwrite (N stories play the change)", "Save as a new copy" (`askLibraryName`, then
  `StageSet.copied` with the new title; the original with its description stays) or Cancel (back in the editor).
  While asking, the save button shows no spinner (`_asking`). Tests: 16 in `used_stage_sets_test.dart`.
- T5 done: Stories tab (cards: the first source picture via `FigureCatalog.drawing` + the library's
  `DrawingThumbnail`, else paper; title, language chip, date; play; delete behind the gate; empty state; a newer
  or damaged story shows its problem and doesn't play); `playStoredStory` (`resolveScreens` with
  `StageSetScreenResolver`, `validateScript`, `TheaterScreen(language: storyVoiceLanguage(story.language))`,
  `StageTheaterImages(palettes:)`); the developer player's "Copy into my stories" (`tool/story_player_main.dart`,
  debug only, on `StoriesDatabase.onDevice()`). Decisions: the thumbnail uses `DrawingThumbnail` (the stored JPEG
  thumbnail) instead of `drawingBytes` (smaller, the same look as the Images tab); a list card's id is the row's
  id; no "Delete all data" exists in the app yet, so only `StoryLibrary.deleteAll()` is built (tested).
  `storiesPlaceholder` removed from both ARB files. Tests: 15 in `stories_tab_test.dart` (empty, list at four
  sizes, a German story in an English app speaks `de-DE`, delete behind the gate, newer and invalid stories).
- T6 done: `integration_test/stories_test.dart` seeds a drawing with the fox, the stage set "Meadow" (the fox on its
  screen) and two stories (German "Drachenreise" on the meadow screen, English "Bedtime") through the store, then:
  the Stories tab lists both; the German one plays in the English app with `TheaterScreen.language == 'de-DE'`
  (read from the widget instead of a voice probe: the integration test runs the real voices, and the widget's
  language is what reaches them; the fake voice's `SpokenLine.language` is asserted in the widget test); the English
  one is deleted behind the gate; the fox's sheet shows "Used in" with the stage set and the story, "By story" shows
  it under the story, its delete dialog says "Used in “Meadow” and “Drachenreise”."; the used screen edited →
  "Overwrite (1 story plays the change)" offered → "Save as a new copy" with a new name, the original kept.
  `library_views_test` gets an empty in-memory story store (it visits the Stories tab). Android phone (Pixel 7
  emulator): both pass.
- T7 done: ADR-0020 amendment, ADR-0006 amendment, ADR-0018 note; module pages `stories` (new "Story store"
  section, tables per part, level-2 label), `drawings` ("Used in", "By story", delete dialogs), `resources`
  (`ResourceUsage`); architecture §5 (rows, the shell's arrow "routes, wiring, settings, usage ports"), §8 (language,
  parent gate, migrations), §12 (where used, story store, story language); `TASKS.md` three lines ticked;
  `docs/log.md`; the stories barrel and the library home doc comments. Adjustment: the story tables are queried
  through a drift accessor of `library` (`StoryStoreAccess`), as ADR-0018's amendment asked ("through a drift
  accessor per part"); `stage_sets_data.dart` exports the table classes and their generated types for it. OKF
  validator conformant (the 2 known warnings).
- Checks (2026-12-19): format, `flutter analyze` (no issues), `flutter test` (2196 passed, 3 skipped, before the
  review fixes; after them `test/features/stories test/core test/app` 514 and `test/features/drawings` passed),
  boundaries 0, SPDX 0, licences (allowlisted only), `build_runner` no diff, OKF conformant (2 known warnings);
  integration tests `stories_test` and `library_views_test` on the Android Pixel 7 and Pixel Tablet emulators: all
  passed. No native change: no local iOS run.
- `/code-review` medium on the branch: 3 findings, all confirmed and fixed: (1) an untitled story (or stage set) was
  named `“”` where it is used; `StoriesResourceUsage` now gives a blank title as none, so the asker shows "My story"
  (test); (2) a story's play only caught `StoryUnreadable`: now any load or resolve failure shows "This story can't
  be played", and the tab starts one show per tap (a double tap opened two theaters; the in-memory test store
  finishes in microtasks, so the race is not reproducible in a widget test); (3) the editor counted a placed figure
  deleted in the library as a change to a used screen and asked "Overwrite or copy" after a mere retitle: the
  stored screens are now compared after the same filter (test, which fails without the fix).
- Push intent: `git push -u origin feat/story-store`, then the PR "feat(stories): story store and where things are
  used".
- Pushed `feat/story-store` (head 7c1a8c4) and opened PR #111
  (https://github.com/AlSherif/kritzel-theater/pull/111); runs: CI 50471164934, Platform 50471164904, CLA
  50471164869. Next: CI green → merge (merge commit), then the batch close-out on `docs/close-story-foundations`.
- Done: merged as PR #111 (18f905b), 2026-12-19; the batch "Story foundations" is closed on
  `docs/close-story-foundations`. Not to be resumed.
