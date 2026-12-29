---
type: Module
title: resources
description: The vocabulary the modules share about the things the family keeps - ResourceRef, ResourceKind, the family's tag rules and the one query shape for finding things (ADR-0032) - as pure Dart without data, Flutter or dependencies (ADR-0020).
tags: [module, shared-kernel, tags, resources]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T06:00:00Z }
---

# resources
**Responsibility:** the vocabulary every module uses about the things the family keeps (drawings, figures, plates,
stage sets, screens, stories, later recordings): a reference across modules and the family's tag rules. A shared
vocabulary, not a store ([ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md)).
**Owns data:** none. Each kind's entity, data and rules stay with its owner (`drawings`, `stories`, later `audio`).
**Public interface:** `lib/features/resources/resources.dart`:
- `ResourceKind` (`drawing`, `figure`, `plate`, `stageSet`, `screen`, `story`, `recording`) and `ResourceRef(kind,
  id)`, a value type; the id is the owner's id as a string (`FigureId('f1')` ↔ `ResourceRef(ResourceKind.figure,
  'f1')`).
- The family's tags (words for organising, kept on the device, never sent anywhere): `TagLimits` (30 code points, 20
  per item), `normalizeTag` (trimmed, inner whitespace collapsed, cut to 30 code points, null if empty),
  `normalizeTags` (each normalized, empty ones and case-insensitive duplicates dropped with the first spelling kept, at
  most 20, sorted), `tagKey` (case-insensitive identity), `compareTags` (alphabetical, case-insensitive, a letter with
  a diacritic next to its base letter, ß as ss, ties by exact spelling), `countTags` with `TagCount` (tags in use and
  how many items carry them, under the spelling that sorts first), `addTags(existing, added)` (the stored tags with
  the new ones and whether every new one had room: a full item keeps what it has; for tags added to several things).
- The descriptive tags by category (`tag_set.dart`): `TagCategory` (kind, form, style, mood, character, pose, technique,
  theme, setting, and since plan [glow-tags](../plans/m4-lighting-looks-2-glow-tags.md) light and glow (`lightCategories`;
  `light` renamed `lightsource` by plan [effects-round-2](../plans/m4-single-effects-round-2.md): `byId('light')`
  returns it, a stored `light:<word>` reads as `lightsource:<word>`; the glow words gained yellow, orange, colourful and
  cold);
  fixed English word lists for the closed ones) and `TagSet` (the words per category, English, `fromAnswer`,
  `category:word` strings, `withCategoriesFrom` and `sameIn` for some categories' words). Written by the AI scan for drawings and figures and by the stage set
  description for stage sets, so identical for two kinds; moved from `drawings` by plan
  [theater-performance](../plans/m4-story-writing-2-theater-performance.md)
  ([ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md)).
- `LightTags` (`light_tags.dart`, review "Lighting & looks" F2): the one reading of the light and glow words: `kind`
  (the first light word, as stored), `glow` (the glow words, as stored), `optional`, `colour` (the first glow word that
  isn't `optional`), value equality; `LightTags.of(TagSet?)` for a figure's tags, `LightTags.fromWords(light, glow)` for
  a scan finding's lists. Identical for two kinds (a figure's tags, a drawing's plate lights) and read by `drawings`,
  `stories` and `theater`; what a kind does on stage stays the theater's rule.
- `SkyTags` and `SkyKind` (`sky_tags.dart`, plan [drawn-clouds](../plans/m5-lights-stage-6-drawn-clouds.md)): the one
  reading of "this is a cloud": `SkyTags.of(TagSet?)` reads the open `kind` words (the AI scan's `[nature, cloud]`, the
  family's edits), `SkyTags.fromKindWords` a scan finding's; a kind word names `SkyKind.cloud` when its last word ends in
  `cloud`/`clouds` (`rain cloud`, `thundercloud`; a family's German `Wolke`/`Wolken` too), `cloudberry` names none. Open
  for later sky kinds without a format (a drawn rainbow is a light word). Read by `drawings` (the clouds a plate
  shows), `stories` (a screen's cloud figures) and `theater` (a figure played by the script).
- `ResourceOrigin` (`madeHere`, `imported`, `demo`): where a resource came from; stories record it first (story
  storage format v2, [ADR-0022](../architecture/adr/0022-story-script-format-v2.md)), drawings and recordings follow
  with their import.
- `SystemMark` (`system_marks.dart`): an open, well-formed word the app sets on a resource (`isWellFormed`: lower-case
  words joined by single hyphens, at most 40 characters; at most 16 per resource), kept apart from the family's tags
  (never typed, renamed or sent to the AI, not counted against `TagLimits`); the app reacts to the known ones
  (`SystemMark.draft`, `SystemMark.sample`, `known`, `isKnown`) and keeps the others; `SystemMark.sorted` gives the
  stored order (by name, each once). Stories store them first (story format v3, open since v4;
  [ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md) amendments "system marks" and "system marks are
  open", [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md)); a new mark needs no format change.
- `SampleFiles` (`sample_files.dart`, plan [sample-stories](../plans/m4-story-writing-11-sample-stories.md)): a
  function that reads one file of an owner's part of the app's sample pack by its path in that part; `drawings`'
  `SampleDrawings` and `stories`' `SampleStageSets` and `SampleStories` take it, so the same reader serves two owners
  (the admission rule of ADR-0020); the shell gives each owner its own folder.
- The port `ResourceUsage` ("where is this used", answered by the using module from its own data; plan
  [story-store](../plans/m4-story-foundations-5-story-store.md)): `usesOf(ref)` and `allUses(kind)` give
  `ResourceUse`s (the user's `ResourceRef` and its title, if it has one), `changes` fires when an answer may have
  changed; `NoResourceUsage` answers "no users". `stories` implements it (`StoriesResourceUsage`: stage sets and
  stories); the composition root wires it into `drawings`, into `stories`' `stage_sets` part and into `audio`'s
  recordings. `usesOfAll(usage, refs, {kinds})` collects the users of several resources, each once, in order (a
  failing answer names nobody), optionally only of some kinds; used by `drawings`, `stories` and `audio` (review C9,
  plan [record-in-place](../plans/m4-story-writing-8-record-in-place.md)).
- Finding things (`resource_query.dart`, plan [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md), [ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md)): what a
  family typed and chose in a library tab and the one rule that applies it, identical for five kinds:
  - `ResourceQuery`: `text`, `targets` (the search targets switched on; empty = all), `chosen` (per filter group the
    chosen options), `sort` with `descending` (null = the key's own first direction) and `group`; `isNarrowing`,
    `groupsInUse` and copy helpers (`withText`, `withTargets`, `toggled`, `withChosen`, `withSort`, `withGroup`,
    `cleared`). Kept in memory for the app run by its owner's notifier; never stored or sent.
  - `ResourceFields<T>`: what one kind offers and how an item is read: `SearchTarget`s, `FilterGroup`s (with fixed
    options, or open ones taken from the items), `SortKey`s (`descendingFirst`) and `Grouping`s (with an order of
    their own); `searchAndSort()` gives a chooser's smaller fields.
  - `applyQuery(items, fields, query)`: every word of the text in at least one switched-on target (`matchesText`,
    compared like tags through `foldText`), choices of one group add up, groups narrow each other, then the sort, then
    the groups (an item under each of its group keys, those without one last); an id the fields don't know is ignored
    (ADR-0026).
  - `optionCounts` (per option how many items remain when it is chosen too), `choicesOf` with `QueryChoices` (what a
    bar shows: targets, groups with counts, sort keys, groupings; a chosen option nobody carries stays listed with 0)
    and `dropsThatHelp` (which single drop, the text or one group, brings results back; for the empty result);
    `groupsByLabel` puts the groups of a grouping whose keys are ids in the order of their headings (those without a
    label after them, optionally as one group; the group without a key last).
  Each owner describes its own fields (`figureFields`, `pictureFields` in `drawings`; `stageSetFields`, `storyFields`
  in `stories`; `soundFields` in `audio`); a port `ResourceSearch` is not needed while every list is filtered in
  memory.
- Later, with its first user: `ResourceInfo`.

**Depends on:** nothing (no module, no package).
**Used by:** `drawings` (figure and saved backdrop tags, the AI scan's `TagSet`s, the tag editor, the library's tag counts, "Used in",
the fields and queries of the Figures and Pictures tabs), `stories` (stage set tags and their AI descriptions' `TagSet`s, the editor's tag suggestions, a story's origin, the story store's uses and its
`ResourceUsage`, the light words through `LightTags`, the cloud figures through `SkyTags`, the fields and queries of the
Stories and Stage sets tabs and the choosers); `theater` (a figure's and a
screen's light words through `LightTags`, a figure's sky kind through `SkyTags`); `audio` (references, the Sounds tab's fields and query); `editor` (the figure chooser's query).
**Invariants:** the admission rule: only what is identical for at least two kinds; no kind-specific field, no storage,
no Flutter, no dependencies. Shared widgets for these rules go to `lib/core`, parameterised, never here. Stored tags
are text normalized by these rules; changing a rule that changes stored tags needs a migration in every owner.
**Internal layout:** `domain/resource_ref.dart` (`ResourceKind`, `ResourceRef`), `domain/resource_usage.dart`
(`ResourceUse`, `ResourceUsage`, `NoResourceUsage`), `domain/tags.dart` (the tag rules), `domain/resource_query.dart` (finding things). Tests: `test/features/resources/`.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
