---
type: Plan
title: "M5 · Themes & design · 7/15 · A page for every thing, links both ways, and 'Not a figure' everywhere"
description: "Seventh plan of the batch, the second functional plan from usability round 5: one page per kind of thing with the same three zones (what it is, what it belongs to, what you can do); the Picture page replaces the 11-action sheet; 'Made from' and 'Made into' as rows that open the other thing's page, across modules through two doors the shell fills (ADR-0033); flows end on the page of what they made, with 'What next'; 'Not a figure' wherever a cut-out shows, for every cut-out, with a question that names its users and without the parent gate, and the plates that hid the figure are painted again (ADR-0034); the AI scan's language-check fix 'Rename the figure' through the same door (review finding G9). No new dependency, no format change, 0 USD."
tags: [plan, themes, design, library, navigation, drawings, stories, audio, plates, parent-gate, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
contract_version: 3
plan_id: item-pages-and-links
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 7/15 · A page for every thing, links both ways, and "Not a figure" everywhere

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 7. Inputs: usability round 5 (findings R5-04, R5-05,
R5-08, R5-09, R5-13; proposals P2, P6, P8; FIRST_DRAFT.md, "Usability round 5"), the owner's answers 1 and 3 of
2026-12-25, [ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md),
[ADR-0034](../architecture/adr/0034-a-figure-put-back-plates-follow.md), the
[UI/UX exploration](../evaluations/ui-exploration-story-spike.md) (U24, U28), the [design system](../design-system.md)
(section 9: `ItemPage`, `RelationRow`), plans 1 to 6 as delivered, and finding G9 of the
[architecture review of "Easy AI access & content safety"](../evaluations/architecture-review-easy-ai-access-content-safety.md)
(`TASKS.md`, the language-check follow-up).

Mode **detailed**: a new interface between the modules and the shell, a changed rule for plates and a changed
parent gate rule.

**When and where:** after plan 6 is merged; worktree `../kritzel-theater-next`, branch
`feat/item-pages-and-links`. Layout questions go to a session running on Fable, as in plan 6.

## The owner's answers this plan builds (2026-12-25)
- The Picture page replaces the action sheet; rarely used actions go under "⋯": "ok".
- "Not a figure" may put any cut-out back without the parent gate, after a question that says where the figure is
  used; deleting keeps the gate: "yes". `CLAUDE.md` "Targets" records the rule.
- The words "Keine Figur" / "Not a figure": "yes".
- Earlier the same day: an open, logical UI with screens reused and related options linked; a figure removable from
  a bad scan at any time, even after a stage set exists; every step's output available separately.

## Outcome and scope
- **Outcome:** from any thing the family reaches what it was made from and what was made from it in one tap, a
  flow ends on what it made, and a wrong cut-out can be put back from wherever it shows.
- **Acceptance:**
  - **every kind has one page** built on `ItemPage`, with three zones in the same order: what it is (picture,
    name, the facts), what it belongs to ("Made from", "Made into" as `RelationRow`s of the real things with a
    small picture and the title), what you can do (one primary action, the others in a fixed order, "Delete"
    last); on a phone in landscape and on tablets the picture is left and the zones are right;
  - **Picture:** the sheet with its cut-outs outlined, its figures as a row, its stage sets and stories as rows;
    primary "Make a stage set" (plan 8 puts "Story in one tap" first), then "Cut more"; under "⋯": the AI look,
    rename, tags, "Try on stage", delete. The 11-action sheet is gone (U24);
  - **Figure:** today's sheet as a page: "From this picture" opens the picture; each "Used in" entry opens that
    stage set or story; "Not a figure" above "Delete";
  - **Stage set:** "Made from" its pictures; its stories; one play button with "Try with other figures" beside it
    (R5-13); the tag field moved below the links; "Make a story" stays the primary action;
  - **Story** (the card's page and the story review): "Made from" its stage sets, figures and pictures;
  - **Sound:** each "Used in" entry opens that story's page;
  - **a link** opens the other thing's page and back returns; a thing already open below is returned to, never
    opened twice; the library trip shows the same pages without the doors it hides today;
  - **flows end on what they made:** the scan ends on "What next" (see the figures, make a stage set, scan more;
    plan 8 adds "Story in one tap"), "stage set from an image" ends on the stage set's page (U28), a flow started
    from a page returns to that page, a cancelled flow to where it began; things made in this app run carry a
    "New" mark in their tab until opened;
  - **"Not a figure"** on every cut-out's page, on the Picture page (tap a cut-out), in the stage set editor's
    figure panel and in the story review's cast, with the same words everywhere; it asks once, naming the stage
    sets and stories that use the figure; no parent gate; it is not offered for a background plate. "Delete" keeps
    the parent gate. A cut-out not found by the AI is put back as well;
  - **"Rename the figure" from the AI scan (G9):** when the language check blocks a figure's name in the AI scan's
    own screens (the scan card, "Find parts", "Ask the AI again"), its dialog offers "Rename the figure", which
    opens that figure's page in `library_tabs` through `drawings`' own `ItemLinks` door (`openFigure`); the figure
    sheet stays where it is, no second rename dialog, and the blocked step can be tried again after the rename;
  - **after it,** the picture shows the figure's area again on its automatic plate and on every plate a stage set
    of that picture uses; those stage sets' pictures are painted again;
  - widget tests at phone and tablet sizes, portrait and landscape, German and English, text scale 1.0 and 2.0 for
    each page; the integration tests below on the Android phone and tablet in CI.
- **Non-goals:** one tap from a picture or a stage set (plan 8); the page "Made together" and its links (plan 9);
  a sound's "Used in" opening the editor at the line (needs a place in `ResourceUse`: a `TASKS.md` line); a
  router or deep links; any change to what the scan or the cut does.

## Repository and architecture
```mermaid
flowchart LR
  subgraph shell["lib/app"]
    links["item_links.dart (new): open and preview by ResourceRef"]
  end
  subgraph drawings
    pp["library_tabs: picture page (new), figure page (changed)"]
    fd["library: FigureDeleter (changed): repaints chosen plates"]
    pb["putFigureBack (new, exported): question + put back"]
  end
  subgraph stories
    sp["stage_sets: stage set page (changed)"]
    st["library: story page, maker: review's Made from (changed)"]
  end
  audio["audio/recordings: sound row links (changed)"]
  usage["resources: ResourceUsage (unchanged)"]
  pp -->|"Made into"| usage
  audio -->|"Used in"| usage
  pp -->|"open, preview"| links
  audio -->|"open, preview"| links
  sp -->|"open, preview"| links
  links -->|"openPicture, openFigure"| pp
  links -->|"openStageSet, openStory"| sp
  sp -->|"Not a figure"| pb
  st -->|"Not a figure"| pb
  pb --> fd
```
```dart
// declared in each module with pages (same shape), default: titles without pictures, nothing opens
typedef OpenItem = Future<void> Function(BuildContext context, ResourceRef item);
typedef ItemPreview = Widget Function(ResourceRef item, {double size});
final class ItemLinks { const ItemLinks({required this.open, required this.preview}); … }
final itemLinksProvider = Provider<ItemLinks>((ref) => const ItemLinks.unwired());

// drawings.dart (new exports)
Future<void> openPicture(BuildContext context, DrawingId picture);
/// Asks once, naming the figure's users; true when it was put back.
Future<bool> putFigureBack(BuildContext context, WidgetRef ref, FigureId figure);
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Links across modules | `ItemLinks` filled by `lib/app/item_links.dart`; "Made into" from `ResourceUsage` | ADR-0033; no `drawings → stories` | ADR-0033 |
| 2. One opener per kind | `openPicture`, `openFigure`, `openStageSet`, `openStory`, `openSound`, exported by the owners; the two that exist (plan language-check) are reused | Reuse rule | repo |
| 3. A thing opened twice | The shell's `open` pops back to it when its page is on the stack | Round 5, 4.1; no loops through links | round 5 |
| 4. The Picture page replaces the sheet | Yes | Owner, answer 1 | owner |
| 5. "Not a figure" for every cut-out | One function in `drawings` (`putFigureBack`) used by `drawings`' and `stories`' screens; the three old wordings (`aiResultsToBackground`, `reviewDelete`, `deleteFigureQuestion`'s put-back half) become one | Owner, answer 3; R5-05 | owner |
| 6. The gate | Put back: a question, no gate. Delete: the gate, as today | Owner, answer 3; `CLAUDE.md` "Targets" | owner |
| 7. Plates | `FigureDeleter` repaints every plate of the drawing that had painted the figure out, in place | ADR-0034 | ADR-0034 |
| 8. "New" marks | A set of refs per owner kept for the app run, cleared per item when it is opened | Nothing stored; the owner's answer 7 on plan 6 holds here | round 5 |
| 10. The AI scan's rename (G9) | `drawings`' `ItemLinks` type and provider live in the `library` part (which `ai_scan` may import), so the door also serves the lower part `ai_scan`: its language-check dialog calls `open(context, figureRef)`, the shell routes it to `openFigure` in `library_tabs` | Review G9; the reuse rule; no new part edge (`parts.drawings` unchanged), no moved sheet | review G9 |
| 9. The story review's cast | "Not a figure" there puts the figure back and leaves the draft as it is; the review says the role has no picture and offers "Write again" | The draft is the writer's answer and is kept | owner's rule: never drop AI output |

## Tasks
### T1 — Record today, then the doors
- Write into the execution notes what a story shows today when a cast figure is gone (theater and review), and
  where each flow ends today (scan, stage set from an image, find parts, the maker); these are the before states.
- `ItemLinks` and its provider in `drawings` (in the `library` part, so `ai_scan` reaches it; Decision 10),
  `stories` and `audio`; `lib/app/item_links.dart`;
  `lib/app/app_overrides.dart`; a guard in `test/architecture/` that `item_links.dart` imports only module entries.
- "Rename the figure" in the AI scan's language-check dialog (G9): `drawings/ai_scan/presentation/` (the scan
  card, "Find parts", "Ask the AI again" where they name a blocked figure) opens the figure through the door; the
  ARB strings reuse the language check's "Rename the figure"; `TASKS.md`: tick the language-check follow-up.
- Check: unit tests of the shell's `open` (each kind, a page already on the stack); the guard test; a widget test
  that a blocked figure name in the AI scan's dialog offers "Rename the figure" and calls the door with that
  figure's ref; `python3 scripts/check_boundaries.py` with `parts.drawings` unchanged.

### T2 — The Picture and Figure pages
- `drawings/library_tabs/presentation/picture_page.dart` (new), `images_tab.dart` (opens the page),
  `figure_sheet.dart` (a page on `ItemPage`), `lib/core/widgets/used_in.dart` (rows that open);
  `lib/app/library_home_screen.dart` (the tab switches `_showFigures` and `_showStageSets` go; the page links).
- Check: widget tests of both pages (zones, rows, "⋯", narrow and wide); `figure_parts_test.dart`,
  `plates_test.dart`.

### T3 — The Stage set, Story and Sound pages
- `stories/stage_sets/presentation/stage_sets_tab.dart`, `stage_set_users.dart`; `stories/library/presentation/
  stories_tab.dart`; `stories/maker/presentation/story_review_screen.dart` ("Made from"); `audio/recordings/
  presentation/sounds_tab.dart`.
- Check: widget tests per page; `stories_test.dart`, `stage_preview_test.dart`, `voice_test.dart`.

### T4 — "Not a figure" and the plates
- `drawings/library/domain/figure_deleter.dart`, `background_plates.dart` (a refresh of a chosen plate with a
  smaller `removed` set), the plate backfill; `putFigureBack` and its question; its callers: the figure page, the
  Picture page, `drawings/ai_scan/presentation/ai_results_pager.dart`, `drawings/review/presentation/`,
  `stories/stage_sets/presentation/editor/figure_panel.dart`, `story_review_screen.dart`; the ARB strings (one
  wording); `CLAUDE.md` "Targets" already states the rule.
- Check: unit tests of `FigureDeleter` (a chosen plate that named the figure is painted again under its id and its
  recipe no longer names it; one that did not is untouched; a failed refresh is marked and redone); a test with
  made-up drawings that the stage set's flat image changes; widget tests that no gate is asked for a put-back and
  that the gate is asked for a delete; the question names users and does not go ahead when usage is unknown.
- Stop if: painting a chosen plate again needs a change of the stored plate's schema. Report it instead.

### T5 — Flows end on what they made
- "What next" at the end of the scan (`drawings/scanning/presentation/`), the returns of "stage set from an
  image", find parts and the maker; the "New" marks in the five tabs.
- Check: widget tests of "What next"; `scan_test.dart`, `stage_sets_from_image_test.dart`,
  `stage_set_drafts_test.dart`.

### T6 — Integration tests, docs, delivery
- New `integration_test/item_pages_test.dart`: Pictures → a picture's page → a figure → "From this picture" back
  → a stage set made from it → its story → back down the stack; "Not a figure" from the stage set editor with the
  question naming the stage set, then the figure is gone from the Figures tab and the picture shows it again;
  phone and tablet. `library_views_test.dart` adapted.
- `docs/modules/drawings.md`, `stories.md`, `audio.md` (the pages, the doors, the plates rule),
  `docs/architecture/architecture.md` §8 (navigation: tab, item page, flow), ADR-0033 and ADR-0034 status, the
  amendments in ADR-0013 and ADR-0015, the glossary ("Item page", "Not a figure"), the design system (section 12),
  `TASKS.md` (U24, U28; the line "a sound's Used in opens the line"), `docs/log.md`.
- Batch pipeline; next branch `feat/one-tap-from-anywhere`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. No native change. Deferred to the owner:
the Picture page and one "Not a figure" after a stage set exists, on the iPhone and the iPad.

## Authority
Repository edits in `lib/features/{drawings,stories,audio}/**` (the pages, the doors, `FigureDeleter` and the plates
it paints), `lib/features/themes/**` (small component fixes, icon ids), `lib/app/**`, `lib/core/widgets/**`,
`lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No schema or format change, no new
dependency, no new module dependency (`architecture-rules.json` unchanged), no AI spend (0 USD; tests use the fake
AI and made-up drawings). VCS writes as the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)
- 2026-12-30, start: executed on Fable in `../kritzel-theater-next`, branch `feat/item-pages-and-links` from
  `origin/main` 86a4d684 (plan 6 merged as PR #276) with plan 6's two notes commits on top; the plan's baseline
  06016929 is older (428 files of `lib/` changed since: "Lights & stage", "Story quality", plans 1 to 6), nothing
  the plan relies on is gone. The worktree was clean; no uncommitted work of the owner's.
- Adjustments to what plans 1 to 6 delivered (each with its reason):
  - plan 6 already removed the tab switches' own views: `_showFigures` and `_showStageSets` set the filter
    "From picture" and switch the tab. They go as planned; the Picture page shows the figures, stage sets and
    stories themselves.
  - the pages are routes (a `Scaffold` with `ItemPage` from plan 3), not sheets, so the shell can find a page that
    is open below: every owner's opener names its route `ItemLinks.routeName(ref)` and the shell's navigator
    observer (`ItemRoutes`, beside plan 4's `kritzelRouteObserver`) knows the open ones. Reason: Decision 3 needs
    the stack, and a `NavigatorObserver` reads it without any rule in the shell.
  - the three `ItemLinks` types have the planned shape with nullable doors (`ItemLinks.unwired()`: both null), so
    a row can tell "unwired" from "wired" without calling; the providers are named per module
    (`drawingsItemLinksProvider`, `storiesItemLinksProvider`, `soundItemLinksProvider`) because the shell and the
    tests import several barrels side by side. `stories`' sits in the part `stage_sets` (the lowest part with
    screens, every other part with screens may use it), `audio`'s in `recordings`.
  - G9: only the requests about one figure send a figure's name ("Find parts", "Ask the AI again"); the scan
    card's request sends the family's hint only (`scan_request.dart`), so it has no figure to rename and stays
    as it is. After the rename the run reads the figure again (`reread`), so "Try again" sends the new name.
- T1 before states, recorded as the plan asks (code read at 86a4d684):
  - **A story whose cast figure is gone, in the theater:** the role plays as a `PlaceholderSprite`, a paper
    silhouette in a colour made from the figure's id with the role's name on it (`theater_game.dart`, `_figure`);
    nothing tells the family why.
  - **The same in the story review:** the cast chip shows the role's name with an empty-picture icon as its
    avatar (`FigureSprite` without bytes); no note, no way out.
  - **The scan** ends where it began: scan screen → (replaced by) the figure review → (replaced by, when the AI
    looked) the AI's results → back on the Pictures tab, without a word about what was made.
  - **Stage set from an image** ends where it began (the Pictures tab or the AI's results) with a snack bar
    "Stage set saved" and "Open" (exploration U28); several drafts end with a snack bar only.
  - **Find parts** (`FindPartsScreen`) and "Find the figures" (`findFiguresIn`) pop back to where they began;
    from a picture that was the closed action sheet, i.e. the tab.
  - **The maker** is replaced by the story review; "Done" pops to where the maker began with a snack bar.
- T1 done: the doors (`ItemLinks` in `drawings/library`, `stories/stage_sets`, `audio/recordings`),
  `lib/app/item_links.dart` (`openItem`, `previewItem`, `ItemRoutes`), `appOverrides()`, the guard
  `test/architecture/item_links_guard_test.dart`, `test/app/item_links_test.dart`, G9's "Rename the figure" with
  its widget tests; `TASKS.md` follow-up ticked. `check_boundaries.py`: 0 violations, `parts.drawings` unchanged.
- T2 done: the Picture page (`picture_page.dart`, `openPicture`, `PictureDoors`) in place of the 11-action sheet,
  the Figure page (today's sheet on `ItemPage`, a route), `LinkTile` in `lib/core/widgets/used_in.dart`,
  `PicturePreview`, `putFigureBack` (in the part `library`, so `ai_scan`, `review` and `library_tabs` reach it; T4
  adds its other callers and the plates), the shell's `libraryDoorsProvider` (the home's or the trip's story doors,
  so a page opened through a link has the doors of the library it was opened from) and the picture kind in
  `openItem` and `previewItem`. Decisions and deviations:
  - the page's actions keep the sheet's keys (`drawingMakeStageSet`, `drawingCutMore`, `drawingReview`, …) and
    add `drawingRename`; "Make a stage set" is the filled action when its door is wired, else "Cut more";
  - no "tags" entry under "more": a picture has no tags of its own (the words the AI wrote are edited in "AI
    results"), so there is nothing to open; rename gives the picture its title (`DrawingDescription.title`,
    which the tabs already show);
  - "Existing figures" and "Existing stage sets" are gone with the sheet (their strings and
    `showFiguresOf` / `showStageSetsOf` removed): the page shows both as rows of links;
  - a flow started from the page returns to the page (the AI's results, "Cut more", "Find parts"), which follows
    the library and shows what the flow made;
  - `ItemPage.primary` is optional now (a plate's page has no first action) and `RelationRow` builds every item
    (a short row; a screen reader and a test find a link without scrolling first);
  - `FigureSprite` shows its empty mark when its file is going while it shows (a figure being put back);
  - `stories`' `ItemLinks` is `drawings`' type re-exported (one type for a file that reads both entries), `audio`
    keeps its own of the same shape.
  Checks: `flutter analyze` clean; `flutter test test/features/drawings test/app test/features/themes
  test/architecture` green after the adaptations (the image menu's tests reach their actions under "more").
- T3 done: the Stage set page (`stage_set_page.dart`: `openStageSet`, `StageSetDoors`, `StageSetPreview`) in
  place of the tab's action sheet, the Story page (`story_page.dart`: `openStory`, `StoryDoors`, `StoryPage`,
  `StoryMadeFrom`, `StoryPreview`), "Made from" in the story review, the Sound page (`sound_page.dart`:
  `openSound`), and every kind in the shell's `openItem` and `previewItem`. Decisions and deviations:
  - the Stage set page: "Make a story" first (on a trip "Add to my story", which then leads back to the
    library, where the trip's bar is), one "Play" for every stage set (it was "Play through", for several scenes
    only) with "Try with other figures" beside it and "Edit"; describe, duplicate, rename and delete under
    "more"; rows "Made from" (the pictures of its plates and figures), "Figures" and "Stories", the tags below;
  - the language check's "Change the stage set" keeps opening the editor at the description: that opener is
    `editStageSetDescription` now, `openStageSet` is the page's;
  - a story's card opens its page; the round "Play" button still plays; a draft's page is its review (the
    tab's and the shell's `openStory` both go there), which shows "Made from" as well. The card's key stays
    `playStory-<id>` (tests and device tests name it); `playStoryButton-<id>` is the round button;
  - a sound's card opens its page (a tap did nothing before): "Listen" first, rename and tags, "Used in" as
    links to the stories;
  - `TagEditor` got `commit()`: a page stays open under the editor it opens, so a typed tag is stored before
    (the sheet stored it when it closed).
  Checks: `flutter analyze` clean; `flutter test test/features/stories test/features/audio test/app
  test/architecture` green after the adaptations (new: `test/features/stories/item_pages_test.dart`, the sound
  page's tests in `sounds_tab_test.dart`).
- T4 done: "Not a figure" paints the plates again and is the one way everywhere. No schema change was needed
  (the stop condition did not apply): `DrawingLibrary.storePlate(..., replace: id)` already replaces a plate's
  picture and recipe under its id. Delivered and decided:
  - `BackgroundPlates.forgetGone(drawing)`: every plate made on request whose recipe names a figure that is no
    longer a cut-out is painted again in place (same id, the recipe without the gone figures; none left: the
    whole drawing). Runs per drawing one after another. `FigureDeleter` calls it after the automatic plate's
    refresh, under the same mark; `PlateBackfill` redoes it for marked drawings. The stage sets' flat images
    follow by their stamp (it hashes the plate's picture), without any change in `stories`.
  - the figure review's save calls it too: a cut-out removed there ("Edit cut-outs") leaves the same patch on a
    chosen plate. Reason: the same defect by another way; ADR-0034 names the figure being gone, not the button.
  - the AI's results use `putFigureBack` for every cut-out (it was AI-found ones only), with the shared question;
    the button's key `aiResultsToBackground` stays, the dialog keys are `notAFigure*`, the strings
    `aiResultsToBackground*` are gone; the review tool's label is "Not a figure" (key `reviewDelete` kept, its
    string removed);
  - the stage set editor's figure panel: `stageSetNotAFigure` (cut-outs only); after a yes the figure leaves
    every screen of the stage set being edited;
  - the story review's cast (Decision 9): a role's chip opens "Open the figure" (when the door is wired) and
    "Not a figure"; afterwards the draft is as it was, and under the cast `reviewRoleNoPicture-<role>` says the
    role has no picture and offers "Write again" (`reviewRoleWriteAgain-<role>`).
  Checks: `figure_deleter_test.dart` (a chosen plate painted again under its id without the figure, another
  untouched, two figures of which one stays painted out, a failed repaint marked and redone by the backfill, the
  flat image's stamp changes), `ai_results_test.dart`, `stage_set_editor_test.dart`,
  `story_maker_screen_test.dart`, `review_screen_test.dart`: green; `flutter analyze` clean.
- T5 done: flows end on what they made. Delivered and decided:
  - the scan ends on "What next?" (`scanning/presentation/what_next_screen.dart`, `ScanWhatNextScreen`): the new
    figures and the pictures as links to their pages (through `drawings`' door), "Make a stage set", "Scan more"
    and "Done". "See the figures" is the row of figures on that screen itself, each a tap from its page. Reason:
    `scanning` lies below `library_tabs` and cannot switch the library's tab, and the figures are what the family
    wants to see. The review and the AI's results got `then` (a `WidgetBuilder`): finishing goes on to it in
    their place, back leaves to where the flow began. "Done" on the scan screen without finding figures closes
    as before (nothing but the pictures was made; they carry the "New" mark).
  - "stage set from an image" ends on the saved stage set's page, opened through `stories`' door on top of where
    the flow began, with the note "Stage set saved"; the note's "Open" is gone. The story maker's own way to a
    stage set (`showPage: false`) goes on writing instead. Several stage sets at once ("one per photo") keep
    their note and carry "New" marks.
  - find parts, "Find the figures" and the maker already return to the screen they began on, which is now the
    thing's page (the pages are routes): no change.
  - "New" marks (Decision 8): a thing is new when it was made since the app started (`createdAt` against
    `newSinceProvider`, which the shell reads at start and restarts after the sample pack's install, so the
    samples are not new) and was not opened yet (`openedItemsProvider`, set by the pages' openers). Nothing is
    stored. `drawings` owns the marks of pictures and figures and `stories` uses the same ones for stage sets and
    stories (it already uses `drawings`' `ItemLinks`); `audio` has its own (`newSoundsSinceProvider`), since it
    may not use `drawings`. Deviation from "a set of refs per owner": the set holds what was opened, not what was
    made, so no flow has to remember to mark what it makes. The mark is `NewPill` in `lib/core/widgets`, laid
    over the tile's corner without taking room; its look is plain (plan design-home-library restyles the tiles).
  Checks: `what_next_test.dart` (four sizes, English and German, text scale 2.0), the "New" mark's tests in
  `picture_page_test.dart`, `review_screen_test.dart` and `ai_results_test.dart` ("then"),
  `stage_set_drafts_test.dart` and `stage_set_from_image_test.dart` adapted to the page: green.
- T6, tests and docs: `integration_test/item_pages_test.dart` (picture → figure → "From this picture" → stage set
  → story → back down the stack; a plate made on request, then "Not a figure" in the stage set editor: the
  question names the stage set and the story, no gate, the plate is painted again under its id) and
  `integration_test/support/item_pages.dart` (`reach`, `openMoreFor`, `leavePage`, `backToLibrary`). Adapted, not
  run locally (they run in CI): `ai_scan`, `figure_parts`, `library_views`, `make_story`, `plates`,
  `record_in_place`, `review`, `stage_preview`, `stage_set_drafts`, `stage_sets_from_image`, `stories`,
  `story_trip` (through `library_story.dart`) and `wide_stage_sets`: a page's rarer actions are under "more", a
  flow returns to its page, the scan ends on "What next?", a story's round button plays, and the way home uses the
  system back. Docs: `docs/modules/{drawings,stories,audio}.md`, architecture §8, ADR-0033 and ADR-0034 built,
  amendments in ADR-0013 and ADR-0015, the glossary, `TASKS.md` (the plan's line ticked, the owner's checks, three
  follow-ups), `docs/log.md`; `document-with-okf` as an impact check found the three module pages' public
  interface lines and one stale opener name, fixed. The design system's section 12 already names plan 7 for these
  findings: no change.
- T6, gates: `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` (all green),
  `check_boundaries.py` (0 violations, `architecture-rules.json` unchanged; `PAST MARK lib/features/stories/writing`
  9,124 of 9,000 as before this plan, which did not touch it),
  `check_spdx.py`, `check_licenses.sh`, `check_website.py`, `check_store_texts.py`, the docs validator
  (conformant). No new dependency, no schema or format change, 0 USD. No new UI sound.
- T6, `/code-review` at medium on the branch: six findings, all confirmed and fixed:
  1. a run started from the figure's own page sent the figure as it was when the page opened: "Find parts" and
     "Ask the AI again" read it again first;
  2. a draft could open in two reviews: the review's route carries the story's page name, so a link returns to it;
  3. a figure's page could stay open below for a figure that was put back from its picture's page: the picture's
     page opens figures through the door, and the figure's page closes itself when its figure is gone;
  4. a page whose thing was deleted popped the top route, not itself: `closeOwnRoute` (`lib/core/widgets`) removes
     the page's own route;
  5. the figure review's save set no mark, so a repaint that never finished was not redone: the plate backfill
     now repaints every drawing with a plate that names a gone figure, marked or not;
  6. a link to a page open far below closed a flow in between unasked (the story maker, a library trip): the
     shell returns to an open page only across pages and their dialogs (`ItemRoutes.canReturnTo`), else it opens
     the page anew on top.
  Known limit after fix 6: "Rename the figure" from a run started on the figure's own page opens a second page
  of that figure above the run; the lower page's name field shows the old name until it is opened again (its AI
  runs send the stored name). Tests: `close_route_test.dart`, `item_links_test.dart` (a flow in between),
  `figure_deleter_test.dart` (an unmarked gone figure). The full `flutter test` ran green again on this state.
- T6, delivery: about to push `feat/item-pages-and-links` and open the pull request (2026-12-30); CI is watched
  and the merge done by the coordinating session.
- T6, delivery: pushed at bae38c92, PR #288 (https://github.com/AlSherif/kritzel-theater/pull/288). It conflicted
  with `main` (PRs #280 to #286 merged meanwhile: the stage ports and model entries): `origin/main` 9d4f0e3f merged
  into the branch, two docs conflicts resolved keeping both sides (`docs/log.md`, the public interface line of
  `docs/modules/stories.md`); analyze, format, boundaries, SPDX, the docs validator and the full `flutter test`
  run again on the merge before the second push. No CI run started on the conflicting head.
- T6, resumed after CI (2026-12-30): second push bac1df4a; Platform run 52670770281 failed in the device tests
  (phone 2/3, phone 3/3, tablet 2/3), all in the tests, none in the app:
  - a note ("… saved") floats over the bottom edge of every screen, exactly where `ensureVisible` left the page's
    "more" button or "Edit" (`ai_scan`, `review`, `stage_set_drafts`): `bringIntoReach` in
    `integration_test/support/item_pages.dart` centres the widget and takes a covering note away; every adapted tap
    uses it;
  - `item_pages_test`: the room had the fox as its only cut-out, so "all but the fox" was rightly the automatic
    plate (`makePlate`'s rule), not one made on request: the room gets a second cut-out, the hare. "Not a figure"
    was not at fault;
  - `stage_preview`: a wait for the stage set's page stood after saving a new stage set from the tab, which ends
    on the tab (my edit had landed twice): removed.
  Checked on an emulator of my own (API 34, Pixel 7 profile, cold boot, animations off, `--flavor play`; created
  for this and deleted afterwards): `item_pages`, `review`, `ai_scan`, `stage_set_drafts`, `stage_preview`,
  `stage_sets_from_image`, `stories` and `make_story` pass. Not run locally (the disk neared its 10 GB floor):
  `plates`, `figure_parts`, `wide_stage_sets`, `library_views`, `record_in_place`, `story_trip`, and no tablet.
  Gates again: format, analyze, `test/architecture`, SPDX (only `integration_test/` and this plan changed since
  the full suite). About to push for the third time.
- Result: run 52679532260 on `5f642f85` green; merged by the coordinator as PR #288, merge commit `0d77ef3c`; `feat/item-pages-and-links`
  deleted remotely and locally.
- Done: PR #288 merged on 2026-12-30 (`0d77ef3c`). Not to be resumed.

## Review
Revision 2 (2026-12-26): finding G9 of the architecture review of "Easy AI access & content safety" (merged as
PR #214) folded in, as the review proposed: "Rename the figure" from the AI scan's language-check dialog through
`drawings`' own door (acceptance item, Decision 10, T1). Nothing else changed.

Revision 1 (2026-12-25): written from usability round 5 and the owner's answers of the same day; self-review and
the `isaqb-software-architect` check in planning mode (questions A3, A6, A7: doors filled by the shell, the plates
stay `drawings`' rule, the gate rule is the owner's). The plan itself has not been read by the owner yet.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
