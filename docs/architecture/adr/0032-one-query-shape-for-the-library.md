---
type: Decision
title: "ADR-0032: One query shape for finding things, fields per owner"
description: "Accepted - what a family typed and chose to find things in a library tab (search text, the search targets, filter choices per group, sort and grouping) is one value type in resources, ResourceQuery, with the one text match every tab uses; each owning module describes its own fields (targets, filter groups, sort keys, groupings) and applies the query to its own items; the components in themes take plain values and know neither. Kept for the app run only: no new persisted data, no new module dependency."
tags: [adr, resources, library, search, filter, sort, themes, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
---

# ADR-0032: One query shape for finding things, fields per owner
Status: **accepted** 2026-12-26 by the owner with revision 2 of the batch "Themes & design" ("7. till 8. as
recommended"); proposed 2026-12-25 (usability round 5, question A1; the
owner's answers 6 and 7 of the same day). Checked with `isaqb-software-architect` in planning mode. Built 2026-12-29 by plan
[library-filter-sort](../../plans/m5-themes-design-6-library-filter-sort.md). Under
[ADR-0020](0020-resources-share-a-vocabulary.md) (its admission rule: only what is identical for two kinds of
resources) and [ADR-0031](0031-themes-module.md) (`themes` uses no module).

## Context
No library tab can be searched or sorted, and each narrows in its own way (chips, a segmented control, nothing;
round 5, R5-03). The owner wants one search field that reads several things at once, a small button beside it to
narrow what is searched, filters by every relevant property, and sorting as its own control, the same on five tabs
owned by three modules (`drawings`: Figures, Pictures; `stories`: Stories, Stage sets; `audio`: Sounds). The
components that show the bar live in `themes`, which may not know a module. `resources` already announces
`ResourceSearch` "with its first user".

## Options
1. **Each tab its own filter state and matching.** No shared code; five spellings of the same rules (how text is
   compared, how choices combine), and the trip and the choosers add more.
2. **The shape in `themes`, beside the components.** One place, but the rules of matching and combining would sit
   in presentation code of the look, and a module's domain code could not use them (`themes` is used from
   `presentation/` only).
3. **The shape in `resources`, the fields in each owner, plain values into `themes`** (chosen).
4. **`themes` depends on `resources`.** Saves three small adapters; a new module dependency for a look module.

## Decision
1. **`resources` owns the shape** (`lib/features/resources/domain/resource_query.dart`, pure Dart):
   - `ResourceQuery`: `text`, `targets` (the ids of the search targets switched on; empty means all), `chosen`
     (per filter group id the chosen option ids), `sort` (a sort key id and a direction), `group` (a grouping id or
     none). A value type with `isNarrowing` and the number of filter groups in use.
   - `ResourceFields<T>`: what one kind offers and how it is read: its search targets (id and
     `Iterable<String> Function(T)`), its filter groups (id, options, `Set<String> Function(T)` giving the options an
     item has), its sort keys (id and comparator) and its groupings (id and `List<String> Function(T)`).
   - `applyQuery(items, fields, query)`: the one rule. The text is split into words; every word must be found in at
     least one switched-on target (compared like tags: case-insensitive, a letter with a diacritic equal to its base
     letter, ß as ss); choices inside a group add up, groups narrow each other; then the sort; then the groups.
     An id the fields don't know is ignored, never an error (ADR-0026).
   - `optionCounts(items, fields, query)`: per option how many items would remain, for the sheet.
2. **Each owner describes its fields** in its own domain code (`figureFields`, `pictureFields` in `drawings`;
   `storyFields`, `stageSetFields` in `stories`; `soundFields` in `audio`) and applies the query to its own items
   in memory. Values that belong to another owner (a figure's stories, a picture's stage sets) come through the
   ports that exist (`ResourceUsage`, `stories` reading `drawings`), never through a new dependency.
3. **`themes` takes plain values.** `FilterBar`, `FilterSheet`, `FilterMark`, `SortButton` and `PickBar` receive
   labels, ids, counts and callbacks. Each owner has one small adapter in `presentation/` from its fields and
   localized labels to those values.
4. **State lasts for the app run** (owner, answer 7): one Riverpod notifier per tab in its owner, not disposed
   when the library closes; nothing is written to disk. Restart resets tab, query, targets, filters, sort and group.
5. `ResourceQuery` is not a storage format and not sent anywhere. A saved search would be a new decision.

## Consequences
- One matching rule for five tabs, the library trip and the makers' choosers; a new filter is one entry in an
  owner's fields.
- `resources` grows by one file of pure Dart and stays without storage or Flutter; its module page lists it and
  drops the announcement of `ResourceSearch` as a port (a port is not needed while every list is filtered in
  memory; libraries hold hundreds of items, not tens of thousands).
- Three adapters repeat about thirty lines each. Accepted as the price of `themes` knowing no module.
- No new module dependency, no persisted field, no format change.

## Risks
## As built (plan library-filter-sort, 2026-12-29)
- `ResourceQuery.descending` is `bool?`: null means the sort key's own first direction (`SortKey.descendingFirst`;
  "Newest" starts downwards, "Name" upwards), so a key is named by its value and the direction is one switch.
- Added beside `applyQuery` and `optionCounts`, all pure: `choicesOf` (what a bar shows, with counts), `dropsThatHelp`
  (the one drop that brings results back), `ResourceFields.searchAndSort()` (a chooser's fields) and `matchesText`.
- `themes` got one composite, `FindBar`, so an owner's adapter only names labels. `drawings` wrote the adapter once
  (`LibraryFindBar`); `stories` and `editor` use it through `drawings.dart`, `audio` has its own: two adapters, not three.
- A trip into the library scopes the tab and the five queries again (`visitLibrary`), so it never changes the
  library's own.

| Risk | Level | Answer |
| --- | --- | --- |
| Filtering in memory gets slow with a large library | low | plan 15 measures typing in the search field over 200 figures; a slow case moves the match off the UI isolate inside the owner |
| `ResourceFields` grows kind-specific helpers | medium | the admission rule: an extractor lives with its owner; `resources` holds only the shape and the one rule |
