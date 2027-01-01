---
type: Decision
title: "ADR-0033: Item pages link across modules through doors the shell fills; the chain is read, not stored"
description: "Accepted - every kind of thing gets one page in its owning module; a link to another module's thing is a ResourceRef opened and previewed through one pair of doors (ItemLinks) the app shell implements, as the library tabs' doors are today; what was made from a thing comes from ResourceUsage, what it was made from from the owner's own data; what a picture already has is drawings' answer (PictureProgress); the page 'Made together' is a use case in stories/one_tap that reads these and stores nothing. No new module dependency, no new persisted data; stored session records are a later decision."
tags: [adr, navigation, library, drawings, stories, audio, resources, app-shell, accepted]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
---

# ADR-0033: Item pages link across modules through doors the shell fills; the chain is read, not stored
Status: **accepted** 2026-12-26 by the owner with revision 2 of the batch "Themes & design" ("7. till 8. as
recommended"); proposed 2026-12-25 (usability round 5, questions A2, A3
and A4; the owner's answers 1 and 4 of the same day). Checked with `isaqb-software-architect` in planning mode.
**Built** 2026-12-30 by plan item-pages-and-links (the doors, the five pages, the shell's `openItem` and
`previewItem`; `stories` uses `drawings`' `ItemLinks` type for its own provider, since both barrels are imported
side by side, and `audio` has its own).
Built by the plans [item-pages-and-links](../../plans/m5-themes-design-7-item-pages-and-links.md),
[one-tap-from-anywhere](../../plans/m5-themes-design-8-one-tap-from-anywhere.md) and
[made-together](../../plans/m5-themes-design-9-made-together.md). Under [ADR-0002](0002-module-layout.md),
[ADR-0004](0004-data-ownership.md), [ADR-0020](0020-resources-share-a-vocabulary.md) and
[ADR-0023](0023-theater-performs-stories-keep-formats.md).

## Context
A picture is cut into figures (`drawings`), which are placed on a stage set and cast in a story (`stories`), whose
lines may be recorded (`audio`). Today the links run one way and end in a tab switch or plain text (round 5, R5-04,
R5-08, R5-09). The owner wants an open, logical UI with related things linked, the Picture page in place of the
action sheet, and every step's result available on its own. `drawings` and `audio` may not know `stories`
(`stories → drawings, audio`); the shell already hands the library tabs their story doors and wires "where is this
used" (`ResourceUsage`).

## Options
- **A new module dependency** (`drawings → stories`): a cycle. Rejected.
- **The pages in the app shell:** the shell would hold what a page shows and which step is open, which are rules.
  Rejected.
- **A new top-level module for the chain:** nothing it would own; the chain is the one-tap chain seen afterwards.
  Rejected.
- **Pages in their owners, links through doors, the chain as a use case in `stories`** (chosen).

## Decision
1. **One page per kind, in its owner.** Picture and figure: `drawings/library_tabs`; stage set: `stories/stage_sets`;
   story: `stories/library`; sound: `audio/recordings`. Each exports one opener from its module's entry
   (`openPicture`, `openFigure`, `openStageSet`, `openStory`, `openSound`; two exist since plan language-check).
2. **`ItemLinks`: two doors per module, filled by the shell.** Each module with pages declares a provider of
   - `open(BuildContext, ResourceRef)`: opens that thing's page; opening one that is already on the stack returns to
     it instead of stacking a second copy (as built: only when nothing but other things' pages lies above it, so a
     flow's screen in between, e.g. the story maker, is never closed unasked);
   - `preview(ResourceRef, {double size})`: a small picture of it, built by its owner.
   The shell's one implementation (`lib/app/item_links.dart`) switches on `ResourceKind` and calls the owners'
   openers and preview widgets. Default when unwired: the row shows the title without a picture and does not open
   (as `UnwiredResourceUsage` answers today). The type is declared per module because `resources` is pure Dart and
   `lib/core` imports no module.
3. **Where a page's links come from.**
   - "Made into" (what uses this): `ResourceUsage.usesOf`, which gives the user's `ResourceRef` and title. Enough for
     a row with `preview` and `open`. `drawings` and `audio` need nothing else from `stories`.
   - "Made from" (what this was made of): the owner's own data. A figure knows its picture; a stage set its plates'
     and actors' pictures and a story its `sources`, stage sets and cast (`stories` reads `drawings` as it may).
4. **What a picture already has is `drawings`' answer.** `PictureProgress` (drawing id, whether the AI looked,
   the cut figures, how many actors have no parts yet) from `FigureCatalog.progress(DrawingId)`, exported by the
   barrel. `stories/one_tap` decides from it which steps a run skips; "Made together" shows from it which steps are
   open. Nobody else derives these facts.
5. **"Made together" is a use case in `stories/one_tap`** (`made_together_use_case.dart`): for a picture or a story
   it returns the chain as steps (done with the refs of what was made, or open with the flow that would do it). It
   reads `FigureCatalog`, the stage set and story libraries and the recordings' usage; it stores nothing. `one_tap`
   is the part that already owns the chain's steps and may reach every flow that closes an open one. Other modules
   reach its screen through a door the shell fills (`openMadeTogether(context, ref)`).
6. **No session is stored now** (owner, answer 4: "records would be good i think, maybe plan for later"). Which
   pictures were scanned in one go, and a run's cost and failed steps, cannot be shown. When wanted: a scan round id
   on a picture is new data of `drawings`; a run record (when, what it started from, each step's end, cost) is new
   data of `stories/one_tap`, in the stories database. Both are persisted schema changes and need their own decision.

## As built (decisions 5 and 6)
Plan [made-together](../../plans/m5-themes-design-9-made-together.md), 2026-12-30:
- The use case is `MadeTogether` (`chainOf`, `carryOn`, `changes`); the page is `MadeTogetherScreen`, opened by
  `openMadeTogether(context, ref)`. Its route is named like a thing's page, so the shell returns to one that is open.
- **The doors are one provider per module that shows the row or the buttons**, as the one-tap doors are:
  `drawingsMadeTogetherProvider`, `storiesMadeTogetherProvider` (in `stage_sets`, for the pages of the parts below
  `one_tap`) and the theater's `showEndDoorsProvider` ("Edit" and "Made together" after a stored story's show), all
  filled in `lib/app/made_together_wiring.dart` with the one `openMadeTogetherPage`.
- **The recordings are counted from the story's script** (`SayStep.recording`), not from the recordings' usage: a
  story the page reads already holds every line's clip, and `stories/one_tap` needs no call into `audio`.
- A done step leads to its things' pages (tiles and, for one thing, the row itself). Since 2027-01-01 (owner,
  2026-12-30: "makes sense - add the filter") the row of several things of a picture opens their library tab with the
  filter "From picture" set, through one more door the shell fills (`thingsOfPictureProvider`).
- Decision 6 stands: nothing is stored; the outline of the session records is a "Later" line in `TASKS.md`.

## Consequences
- No new module dependency, no cycle, no new persisted data, no format change.
- `lib/app` gains `item_links.dart`; `appOverrides()` wires it with the usage ports.
- A door also serves a lower part of the same module (architecture review "Easy AI access & content safety", G9):
  `drawings`' `ItemLinks` sits in its `library` part, so `ai_scan` opens a figure's page ("Rename the figure" after
  the language check) without reaching `library_tabs`; plan item-pages-and-links builds it.
- `FigureCatalog` gains one read method; `drawings`' module page lists `PictureProgress`.
- A `ResourceUse` names a story, not a line in it: a sound's "Used in" opens the story's page, not the editor at
  that line. Opening at the line needs a place in `ResourceUse` (an interface change of `resources`), left for later.
- `one_tap` holds two things about the chain (run it, show it). If the part passes the size the architecture review
  flags, the reading half moves into a part of its own above `one_tap`; no interface changes then.

## Risks
| Risk | Level | Answer |
| --- | --- | --- |
| The shell's `open` grows rules | medium | it only maps a kind to an opener and finds a page on the stack; a guard test keeps `lib/app/item_links.dart` free of imports from any module's inside |
| A chain read from links shows a step as open that was done another way | low | every step states what it looked for; the page offers, it never runs by itself |
