---
type: Plan
title: "M5 · Themes & design · 6/15 · Finding things: search, filters, sorting and one pick mode on every library tab"
description: "Sixth plan of the batch and the first of four functional plans from usability round 5: one bar on every library tab with a single search field that reads several things at once, a small button to narrow what is searched, a filter sheet with removable marks, sorting as its own control and grouping; the query shape in resources (ADR-0032), the fields in each owner; one pick mode with one bar on all five tabs, the library trip and the makers' choosers; the tab order Stories, Pictures, Figures, Stage sets, Sounds; everything kept for the app run and reset on restart. No persisted data, no new dependency, 0 USD."
tags: [plan, themes, design, library, search, filter, sort, resources, drawings, stories, audio, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
contract_version: 3
plan_id: library-filter-sort
milestone: M5
batch: "Themes & design"
revision: 1
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 6/15 · Finding things: search, filters, sorting and one pick mode on every library tab

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 6. Inputs: usability round 5 (2026-12-25: findings
R5-03, R5-10, R5-12, R5-15, R5-17, R5-18; proposals P1, P9, P10; recorded in FIRST_DRAFT.md, "Usability round 5"),
the owner's answers 5, 6 and 7 of the same day, [ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md),
the [design system](../design-system.md) (section 9: `FilterBar`, `FilterSheet`, `FilterMark`, `SortButton`,
`CountBadge`, `PickBar`), plans 1 to 5 as delivered.

Mode **detailed**: a new shared interface in `resources` and the same behaviour in three modules.

**When and where:** after plan 5 is merged; worktree `../kritzel-theater-next`, branch `feat/library-filter-sort`.
Layout questions the design system leaves open go to a session running on Fable (`CLAUDE.md`, "UX and design work").

## The owner's answers this plan builds (2026-12-25)
- Tab order and first tab: "okay" (Stories, Pictures, Figures, Stage sets, Sounds, opening on the tab used last).
- Search, filter and sort: "there should be a single search field where you can just type stuff the searches for
  multiple things, then maybe a tiny button for a dropdown to specify search targets if necessary. sort can be a
  separate dialog/ui element". Filters stay as proposed, fitted to this.
- What is remembered: "just keep everything in the same app run on restart it can be reset , tahts sufficient for
  now."
- Earlier the same day: filter and order on every tab by all relevant properties.

## Outcome and scope
- **Outcome:** every library tab is searched, narrowed, sorted, grouped and picked from in the same way.
- **Acceptance:**
  - **the bar**, the same on all five tabs, in this order: the search field; a small button at its end that opens a
    dropdown of the search targets (all on at first; at least one stays on; the button shows a mark when not all are
    on); the filter button with the number of filter groups in use; the sort button; then the tab's primary door;
  - **search:** typing narrows the grid at once; every word must be found in at least one switched-on target; upper
    and lower case, diacritics and ß/ss make no difference; the field has a clear mark;
  - **filters:** the filter button opens the sheet (a bottom sheet on phones in portrait, a side panel in phone
    landscape and on tablets) with the tab's filter groups and "Group by"; each option shows how many items would
    remain; choices inside a group add up, groups narrow each other; filters in use show as removable marks under
    the bar, with "Clear"; each tab has one quick mark that is always offered there (table below);
  - **sort:** the sort button opens a dialog with the tab's sort keys and the direction; the button's label names
    the key in use;
  - **an empty result** says which filter or search word to drop and offers "Clear";
  - **what is kept:** the tab, and per tab its search text, targets, filters, sort and grouping, for the app run,
    also when the library is closed and opened again; a restart starts on Stories with nothing set;
  - **the tab order** is Stories, Pictures, Figures, Stage sets, Sounds;
  - **pick mode:** a long press or "Pick" starts it on every tab; one `PickBar` shows the count, "All", "None",
    "Done" and the tab's actions; on the library trip the same bar says "Add to my story"; deleting several asks
    the parent gate once and names the users of all picked items once;
  - **the choosers** of the story maker and the editors that list figures or stage sets have the same search field
    and sort button, from the same fields;
  - today's views stay reachable: "By picture", "By tag" and "By story" are groupings; a picture's "Existing
    figures" sets the filter "From picture: <title>" as a mark;
  - screen readers hear "Filter, 2 on", "Sorted by name", "Searching in: name, tags" and for each mark "Remove
    filter …"; every target is at least 48 × 48 points;
  - widget tests at phone (390 × 844) and tablet (1024 × 1366) sizes, portrait and landscape, German and English,
    text scale 1.0 and 2.0: the bar never overflows (on a narrow phone the filter and sort buttons show icons
    only; the search field keeps at least 160 points); the integration tests below pass on the Android phone and
    tablet in CI.
- **Non-goals:** item pages and links (plan 7); "Story in one tap" in the pick bar (plan 8); "Carry on" on home
  (plan 9); the final look of the bar in each theme beyond what the components give (plan 10); saved searches;
  anything written to disk; new tag storage (several items are tagged at once only where the kind has family tags
  today).

## What each tab offers
The owner's fields. Ids are open strings; labels are ARB strings. "Used" and "most used" come from `ResourceUsage`.

| Tab (owner) | Search targets | Filter groups | Sort (default first) | Group by | Quick mark |
|---|---|---|---|---|---|
| Stories (`stories/library`) | title; role names; the idea (the brief's prompt); tags; lines | state (draft, finished, sample); language; made how (picture, idea, built, own lines); audience; with own voices; stage set; figure; newest version only | last changed; newest; title; length | none; stage set; picture; tag | Drafts |
| Pictures (`drawings/library_tabs`) | title; summary; tags; names of its figures | the AI looked; figures cut; has a stage set; has a story; tags; sample or own | newest; oldest; title; most figures | none; day scanned; tag | Nothing made yet |
| Figures (`drawings/library_tabs`) | name; what it is; summary; tags | kind (figure, background); starting role; speaks; tags by category; main colour; size; has mouth and parts; named or not; used or not; from picture | newest; name; most used; biggest | none; picture; tag; story | Not used yet |
| Stage sets (`stories/stage_sets`) | title; setting; names of placed figures; tags | tags; scenes (one, several); from a picture or on paper; has actors; used or not; from picture | last changed; newest; title; most scenes | none; picture; tag; story | Not used yet |
| Sounds (`audio/recordings`) | name; description; the words spoken; tags | kind (line, sound); tags; used or not; length; sample or own | newest; name; longest; most used | none; story; kind | Not used yet |

A field the owner's data does not hold today is left out and noted in the execution notes; no new data is stored
for a filter.

## Repository and architecture
```mermaid
flowchart LR
  rq["resources: ResourceQuery, ResourceFields, applyQuery (new)"]
  df["drawings: figureFields, pictureFields + tab state (new)"]
  sf["stories: storyFields, stageSetFields + tab state (new)"]
  af["audio: soundFields + tab state (new)"]
  th["themes/components: FilterBar, FilterSheet, FilterMark, SortButton, PickBar (plan 3)"]
  shell["lib/app/library_home_screen.dart (changed): tab order, tab kept for the run"]
  df --> rq
  sf --> rq
  af --> rq
  df -->|"plain values, presentation only"| th
  sf -->|"plain values, presentation only"| th
  af -->|"plain values, presentation only"| th
  shell --> df
  shell --> sf
  shell --> af
```
The interface, as [ADR-0032](../architecture/adr/0032-one-query-shape-for-the-library.md) decides it:

```dart
// lib/features/resources/domain/resource_query.dart (pure Dart, exported by resources.dart)
final class ResourceQuery {
  const ResourceQuery({this.text = '', this.targets = const {}, this.chosen = const {},
      this.sort, this.descending = false, this.group});
  final String text;
  final Set<String> targets;                 // empty: all
  final Map<String, Set<String>> chosen;     // filter group id -> option ids
  final String? sort;                        // null: the fields' first sort key
  final bool descending;
  final String? group;
  int get groupsInUse;
  bool get isNarrowing;
}
final class ResourceFields<T> {
  final List<SearchTarget<T>> targets;       // id, Iterable<String> Function(T)
  final List<FilterGroup<T>> filters;        // id, options or null for open options, Set<String> Function(T)
  final List<SortKey<T>> sorts;              // id, int Function(T, T)
  final List<Grouping<T>> groupings;         // id, List<String> Function(T)
}
List<ResourceGroup<T>> applyQuery<T>(Iterable<T> items, ResourceFields<T> fields, ResourceQuery query);
Map<String, Map<String, int>> optionCounts<T>(Iterable<T> items, ResourceFields<T> fields, ResourceQuery query);
bool matchesText(String text, Iterable<String> haystacks);   // the one text rule
```
Values of another owner (a figure's stories) are read before the fields are built and handed to the extractors as
a plain map, so `resources` and the fields stay synchronous and pure.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Where the shape lives | `resources`; the fields in each owner; `themes` takes plain values | ADR-0032; no new module dependency | ADR-0032 |
| 2. One search field, targets behind a small button | As the owner described; all targets on by default | Owner, answer 6; replaces round 5's "one Filter button holds everything" | owner |
| 3. Sort is its own control | A button with a dialog, not inside the filter sheet; grouping stays in the sheet | Owner, answer 6: "sort can be a separate dialog/ui element"; grouping changes what the grid shows, like a filter | owner |
| 4. What is kept | Riverpod notifiers per tab that live for the app run; nothing on disk; the trip and the choosers have their own state, so a trip does not change the tab's | Owner, answer 7; rejected: `shared_preferences`-style storage (not asked for) | owner |
| 5. First tab | Stories at the start of the app, the tab used last afterwards | Owner, answers 5 and 7 together | owner |
| 6. Today's group views | `LibraryView` and its chooser are replaced by the query's grouping; `showFiguresOf` and `showStageSetsOf` set the filter "from picture" | One way to narrow a tab; the reuse rule (`CLAUDE.md`, "Reuse screens and flows") | round 5 |
| 7. One pick mode | The four modes (Figures, Pictures, the maker's choosers, the trip) become one `PickBar` with actions handed in | R5-10, R5-15 | round 5 |
| 8. Filtering in memory | Each tab filters its loaded list; counts are computed with the list | Libraries are small; plan 15 measures 200 figures | ADR-0032 |
| 9. `lib/core/widgets/search_field.dart` | Its users (the model picker) move to `FilterBar`'s field or keep it; the three hand-made search buttons go | One search control (R5-10) | round 5 |

## Tasks
### T1 — The query in `resources`
- `lib/features/resources/domain/resource_query.dart`, exports in `resources.dart`; `docs/modules/resources.md`.
- Check: unit tests of `matchesText` (case, diacritics, ß, several words, an empty text), `applyQuery` (targets,
  groups add and narrow, unknown ids ignored, sort and direction, groupings with an item in several groups),
  `optionCounts`; `python3 scripts/check_boundaries.py` (pure Dart, no dependency).

### T2 — The fields and tab state per owner
- `drawings/library_tabs/domain/figure_fields.dart`, `picture_fields.dart`; `stories/library/domain/story_fields.dart`;
  `stories/stage_sets/domain/stage_set_fields.dart`; `audio/recordings/domain/sound_fields.dart`; one notifier per
  tab beside the tab's providers; `LibraryView`, `LibraryViewNotifier` and `LibraryViewChooser` removed with their
  callers changed.
- Check: unit tests per fields file with made-up items (every target, filter, sort and grouping of the table);
  notifier tests (kept when the library closes, separate for a trip).

### T3 — The bar on the five tabs
- One adapter per module in `presentation/` (fields and labels to the components' values); `figures_tab.dart`,
  `images_tab.dart`, `stage_sets_tab.dart`, `stories_tab.dart`, `sounds_tab.dart`; the empty result;
  `lib/app/library_home_screen.dart` (the tab order, the first tab, the focus calls); ARB strings in German and
  English.
- Check: the widget tests of the acceptance; semantics tests of the announced texts.

### T4 — One pick mode
- `PickBar` on all five tabs and in the trip (`stories/maker/presentation/library_trip.dart`,
  `stories/one_tap/presentation/library_doors.dart`); tag several, delete several with one gate and one usage
  question; the makers' and editors' choosers (`drawings/review/presentation/drawing_figure_chooser.dart`,
  `editor/presentation/figure_chooser_sheet.dart`, `stories/stage_sets/presentation/screen_chooser.dart`, the
  maker's choosers) get the search field and the sort button.
- Check: widget tests of the pick bar per tab and on the trip; a delete of several with a used item names its
  users once and does not go ahead when usage is unknown.

### T5 — Integration tests, docs, delivery
- `integration_test/library_views_test.dart` (changed: groupings in place of views, the focus from a picture) and
  a new `integration_test/library_find_test.dart`: type a word on Figures, narrow the targets, set and remove a
  filter, sort by name, close and reopen the library (all kept), pick two and tag them; phone and tablet.
- `docs/modules/resources.md`, `drawings.md`, `stories.md`, `audio.md`, the design system (sections 9 and 12),
  ADR-0032's status, the glossary ("Filter", "Search target", "Pick mode"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/item-pages-and-links`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green (Android phone and tablet). No native
change, so no local iOS run; the nightly run covers iOS. Deferred to the owner: finding a figure by a word and by a
filter on the iPhone and the iPad, both ways round.

## Authority
Repository edits in `lib/features/resources/**`, `lib/features/{drawings,stories,audio,editor}/**` (the tabs, the
choosers, their fields and state), `lib/features/themes/**` (small component fixes, icon ids), `lib/app/**`,
`lib/core/widgets/**`, `lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No data or
format change, no new dependency, no new module dependency (`architecture-rules.json` unchanged), no AI spend
(0 USD). VCS writes as the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)
- 2026-12-29, start: branch `feat/library-filter-sort` on `origin/main` `2fac779e` (plans 1–5 merged as #254, #260,
  #262, #266, #267), with plan 5's two unpushed notes commits; the working tree was clean, nothing of the owner's
  in it.
- T1 done (`feat(resources): one query shape …`): `resource_query.dart` with its tests (48 pass), boundary check 0
  violations. Decisions: `ResourceQuery.descending` is `bool?` (null = the sort key's own first direction,
  `SortKey.descendingFirst`; ADR-0032 sketched `false`), because "Newest" starts downwards and "Name" upwards and the
  sort dialog has one Ascending/Descending switch, so sort keys are named by value ("Date", "Last changed") and
  "oldest" is the direction, not a key. Added beyond the plan's interface, all pure: `choicesOf`/`QueryChoices` (what
  a bar offers, with counts), `dropsThatHelp` (which one drop brings results back, for the empty result),
  `ResourceFields.searchAndSort()` (a chooser's fields), the query's copy helpers, and `foldText` made public.
- T2 and T3 code done (`feat(app): one bar to search, filter, sort and pick on every library tab`): the fields per
  owner, the tab state per tab, the bar on the five tabs, the shell's tab order (Stories, Pictures, Figures, Stage
  sets, Sounds; Stories first, the last tab kept for the app run), `LibraryView*` and the two focus providers removed.
  Decisions and deviations:
  - The row types are `FigureListing`, `PictureListing`, `StageSetListing`, `StoryListing`, `SoundListing` (an item
    with what finding it reads), not `…Facts` or `…Row`: `stories/writing` already has a `FigureFacts`, and drift
    generates `FigureRow`, `StageSetRow` and `StoryRow` (guarded by `stories_tables_test.dart`).
  - `figure_fields.dart` sits in `drawings/library/domain`, not `library_tabs/domain`: the choosers in the editor and
    in `stories` use it, and `library` is the part they may use.
  - `themes` got a composite `FindBar` with `FindValues` and `NothingFound`, and `FilterBar` an optional filter
    button, a door width, the targets' mark and spoken texts; more than "small component fixes", but it keeps the
    owners' adapters to labels and keeps `themes` free of `resources`.
  - The adapter (`LibraryFindBar`, `FindLabels`, `findProvider`) is written once in `drawings/library/presentation`
    and `stories` uses it through `drawings.dart` (it already uses drawings' library widgets); `audio` may not use
    `drawings`, so the Sounds tab has its own small one.
  - Pictures: "sample or own" left out (a drawing doesn't record it; no data change in this plan); their tags are
    the described words (pictures have no family tags); "Nothing made yet" is the group `made`.
  - Stories: the fields that need the whole story (lines, roles, stage sets, figures, own voices, length) are read in
    the background after the cards show; "made how" comes from the brief; the version chains share one card while
    nothing is searched or filtered, otherwise every story is listed, with the filter "Newest version only".
  - Figures filtered "from picture" replaces the focus a picture set: `showFiguresOf` and `showStageSetsOf` set that
    filter, and it shows as a mark the family can remove.
  - A trip into the library has its own tab (it starts on Figures) and its own queries: a nested `ProviderScope`
    in `visitLibrary`.
- 2026-12-29, resumed after the Fable limit: the work in progress committed, the branch rebased onto `origin/main`
  `a5425480` (#269 the first start's audience, #270 the part `weather`, #271, #272; no conflict in this plan's files).
- T3 finished (`test: the look's scope …`, `feat(themes): a compact pick bar …`): the tabs' widget tests moved to the
  find bar (`test/support/finding.dart`, `lookOverrides`/`withLook` in `test/support/look_app.dart`), unit tests of
  the five fields files, `find_bar_test.dart` (the announced texts among them). Decisions:
  - `PickBar` shrinks "All", "None" and "Done", then its actions, to their icons where one line has no room: with
    words it was 280 px tall on a phone in portrait and covered the list. A component change in `themes`, kept small.
  - `choicesOf` keeps a chosen option that no item carries (count 0), so its mark and its chip stay removable.
  - Grouping "by story" is always offered (the old tab hid the view while no story used a figure): one rule for
    every grouping, and the empty case shows one group "Not in a story".
  - A picture's "Existing figures" / "Existing stage sets" is the removable filter "From picture"; a picture nothing
    was made from shows "Nothing fits" with "Show all" instead of the old note.
  - The Pictures tab keeps its big scan tile and has the bar's door too (the tile is the empty library's way in).
  - More pictures than a stage set takes can be picked (to delete them); "Make a stage set" is then off with a note.
  - The library opens on Stories, so `app_test.dart` and the device tests that went straight to a figure tap the
    Figures tab first; the trip starts on Figures (its first step is picking figures).
- T4 done (`test: pick mode on every tab …`): pick mode on the five tabs and through them on the trip, tags for
  several figures, stage sets and sounds, one gate per delete of several. Decisions and deviations:
  - Stories: pick mode offers delete only (stories have no family tags and no tag editor yet); the gate says how many
    other stories were made from the picked ones (`deleteStoriesBasedOn`). Follow-up in `TASKS.md`.
  - Sounds: deleting several does not go ahead while the users are unknown (as on the other tabs); deleting one
    keeps its old behaviour (an unknown answer names nobody), which this plan does not change.
  - `DrawingFigureChooser` got no search field: it is one picture with its cut-outs' outlines, not a list. The
    maker's two choosers, the screen chooser and the editor's figure chooser have search and sort.
  - "The three hand-made search buttons" the plan's Decision 9 names are "Show where" buttons of other screens,
    not searches; left as they are.
- T5: `library_views_test.dart` on groupings, `sample_stories_test.dart` on the filter "Samples",
  `look_motion_test.dart` taps the Figures tab, new `library_find_test.dart`; the module pages, the design system,
  ADR-0032 ("As built"), the glossary, `TASKS.md` (the owner's checks and three follow-ups), `docs/log.md`.
  `groupByDrawing`, `groupByTag` and `groupByStory` of `drawings` removed with their tests (dead after
  `applyQuery`), and thirteen unused strings.
  The level-1 diagram gained the edge `editor → resources` (allowed by `architecture-rules.json` since the editor
  exists, first used now: the figure chooser holds a `ResourceQuery`); the rules file is unchanged.
  Size marks: `lib/features/stories/writing` is past its mark as before (9,124 of 9,000 lines, untouched by this
  plan); no other marked path is past its mark.
- Local device runs (own emulators, API 34, animations off, `--flavor play`, one build): on the phone 16 files; two
  failed on the first run and passed after their fix: `stories_test` (still tapped the removed
  `libraryView-figures-story`) and the new `library_find_test`, whose second word never reached the search field:
  `typeInto` did not focus a field again that the test binding had focused before (`focusedEditable` is kept after
  an unfocus), fixed in `integration_test/support/typing.dart`; typing by hand through the same steps kept every word.
- `/code-review` at medium effort: six findings, all confirmed and fixed with tests:
  (1) an emptied Pictures tab with a kept grouping or filter lost its scan tile and bar: an empty library always
  shows the tile; (2) starting or ending pick mode rebuilt the list (it jumped to its start): `PickBack` in
  `lib/core/widgets` is always around the list; (3) tags added to a thing that already carries 20 were dropped
  without a word: `addTags` in `resources` says so and the tab shows a note (`findTagsNoRoom`); (4) the Pictures
  tab's word groups and word filter showed raw ids, a word "tag" even the grouping's name: `pictureWordLabels`;
  (5) a pick mode left open on a tab kept alive held the system's back on the other tabs: the shell tells each tab
  whether it is on screen (`ShownPage`); (6) stories grouped by stage set or picture, and the chips of open filter
  groups, came in id order: `groupsByLabel` in `resources`, open groups' chips by label, pictures that are gone as
  one group.
- Tablet emulator: the same 16 files passed. Rebased onto `origin/main` `0d39fd7b` (#273, #274 sample pack
  artefacts, #275 playbill; one conflict in `docs/log.md`, both sides kept); format, analyze, boundaries and SPDX
  clean again.
- Intent: push `feat/library-filter-sort` (with plan 5's two notes commits) and run `goldens.yml` on it: the boards
  of the finding components changed (`PickBar`, `FilterBar`), and the Linux goldens can only be made there.
- Pushed (head `28ff30ef` at that point); Goldens run 52621042417 passed: ten files changed (the nine
  `comp_finding_*` boards and `comp_tabs_kids_landscape`), the other 103 byte-identical; committed.
- Gates on the rebased branch: `flutter test` 5946 passed, 173 skipped; format, analyze, `build_runner` (no diff),
  boundaries (0 violations, the known `PAST MARK lib/features/stories/writing`), SPDX, licences, website, store and
  release texts (5 placeholders, as before), the runner's self-test and the docs validator (conformant, 5 known
  warnings) passed. After the rebase seven files ran again on the tablet emulator and passed; both own AVDs deleted.
- Intent: push the goldens and these notes, open the pull request (not merged here: the coordinator merges).
- Result: pushed, head `4d9aa1b5`; pull request #276 (https://github.com/AlSherif/kritzel-theater/pull/276) opened,
  not merged. Runs on that head: CI 52624848543 (passed), Goldens 52624848525 (passed), CLA 52624848616 (passed),
  Platform 52624848565 (failed, see below).
- 2026-12-30: Platform run 52624848565 failed in `android-test (phone 1/3)`, `stories_test.dart:264`: after "Save as
  a new copy" the stage sets' titles were the set `{Meadow}`, not `{Meadow, Meadow at night}` (the other eight device
  jobs and `checks` passed). Cause, from the code and the job's log, not reproduced here (10 runs of the file on an
  own cold-booted phone emulator, 4 of them under full CPU load, all passed): the name field opens focused with the
  old name, the test typed with `tester.enterText`, and the platform keyboard, shown late on the slow emulator, put
  the old name back (the case `typeInto` exists for), so the copy was saved as a second "Meadow", which a set of
  titles shows as one. A read racing the save is ruled out by the code: the editor shows its progress ring from the
  frame the name dialog closes until the save is done, and the test's settle waits for it. Fix: the test types with
  `typeInto` and compares the titles as a list (a same-named copy shows as such); the app is unchanged. Its line was
  not changed by this plan; the steps before it were (the filter sheet instead of a view chip).
- After the fix, on own emulators (cold boot, animations off): phone `stories_test` twice, `library_find_test` and
  the 14 other files of the list passed (the phone run that was missing after the rebase); tablet `stories_test`
  twice and `library_find_test` passed. Both AVDs deleted. `origin/main` `559412e6` (#277, the image check spike)
  merged in: one conflict in `docs/log.md`, both sides kept.
- Intent: push the fix and the merge to `feat/library-filter-sort`.
- Result: pushed, head `f87b3f6c`; the pull request's body refreshed. Runs on that head: CI 52635901124, Platform
  52635901021, Goldens 52635901018, CLA 52635894174 (passed). This note is not pushed (a push reruns the platform
  run); it goes onto the next plan's branch after the merge.
- Result: tablet 1/3 failed on the emulator's screenshot glitch ("Could not copy the pixels", `lights_samples_test`),
  rerun once: green. Merged by the coordinator as PR #276, merge commit `86a4d684`; `feat/library-filter-sort` deleted
  remotely and locally. Follow-ups in `TASKS.md`: the seven remaining raw `tester.enterText` calls move to `typeInto`;
  the `ai_settings_test` cost-gate stall flake.
- Done: PR #276 merged on 2026-12-30 (`86a4d684`). Not to be resumed.

## Review
Revision 1 (2026-12-25): written from usability round 5 and the owner's answers of the same day; self-review and
the `isaqb-software-architect` check in planning mode (question A1: the shape in `resources`, no `themes →
resources`). The owner agreed to run the functional plans before the screen plans ("hm ok"); the plan itself has
not been read by the owner yet.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
