---
type: Plan
title: "Library tabs: Stories, Figures, Stage sets, Images, Sounds"
description: The library becomes a screen of the app shell with five tabs hosted from each module's screens - Stories (placeholder until the M4 story store, from stories), Figures and Images (from drawings), Stage sets (today's saved backdrops from drawings until the stage-sets plan swaps in the stories tab) and Sounds (placeholder until audio items); today's LibraryScreen is split into tab widgets; the home's "My drawings" becomes "Library".
tags: [plan, app, drawings, stories, library, ui, m2.6]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-10T23:00:00Z }
contract_version: 3
plan_id: library-tabs
revision: 1
mode: detailed
baseline: 303046d
---
# Library tabs

Ticket: none. TASKS.md, M2.6: "Library tabs". Owner decision 2026-12-10 (FIRST_DRAFT.md, "Library and stage sets",
item 7). Batch plan 2 of 8, after [background-plates](background-plates.md) (the Figures tab shows plates). Mode
**detailed**: it moves a screen from a module into the composition root and changes two modules' public interfaces
(barrel exports); no persisted data changes.

## Outcome and scope
- **Outcome:** "Library" on the home opens one screen with five tabs, in this order: **Stories** (placeholder),
  **Figures**, **Stage sets**, **Images**, **Sounds** (placeholder). Figures, Images and Stage sets keep everything
  today's Figures, Drawings and Backdrops tabs do (views All / By drawing / By tag from PR #42, actions, parent gate).
  The screen opens on Figures and remembers the last tab while the app runs.
- **Acceptance:** tests below; `checks` and `platform` green; screenshots of each tab on phone and tablet.
- **Non-goals:** no stage sets yet (the Stage sets tab shows saved backdrops until [stage-sets](stage-sets.md) swaps
  its content; its strings still say "backdrop"), no story list (M4), no audio (M4/M5), no router change (the shell
  keeps `Navigator`; `go_router` arrives when routes need it).

## Repository and architecture
- `lib/app/app.dart`: `_StartScreen` with buttons `playSampleShow`, `scanDrawing`, `myDrawings` (opens
  `LibraryScreen(onTryOnStage: _tryOnStage)`).
- `lib/features/drawings/presentation/library_screen.dart` (≈860 lines): one `DefaultTabController` with
  `_drawingsTab`, `_figuresTab`, `_backdropsTab`, a shared `_load()` of drawings, figures, backdrops and tags,
  `LibraryView` + `figuresViewProvider` / `backdropsViewProvider`, `_viewChooser`, section helpers, `_NameDialog`,
  `_BackdropTile`, `_BackdropPreview`; `TryOnStage` typedef.
- Tests that open the library: `test/app/app_test.dart`, `test/features/drawings/{library_screen_test,
  library_views_test, scan_screen_test, review_screen_test}.dart`, `integration_test/{library_views_test, review_test,
  scan_test, stage_preview_test}.dart`.

### Structure (binding)
- **The shell hosts the tabs:** new `lib/app/library_home_screen.dart` with `LibraryHomeScreen` (Scaffold, AppBar
  title "Library", a `TabBar` with icon and label per tab, scrollable when the labels don't fit, `TabBarView`). The
  last chosen tab is kept in a Riverpod notifier in `lib/app` (initial: Figures). Sounds' placeholder is a private
  widget in `lib/app`, because no module owns audio yet (ADR in M4).
- **Modules provide tab bodies** (no Scaffold of their own; each loads its own data and reloads on
  `DrawingLibrary.changes`):
  - `drawings`: `FiguresTab()`, `ImagesTab({TryOnStage? onTryOnStage})`, `BackdropsTab({TryOnStage? onTryOnStage})`,
    in `presentation/figures_tab.dart`, `images_tab.dart`, `backdrops_tab.dart`; shared helpers (view chooser,
    section headers, grid delegate, action tile, name dialog) in `presentation/library_widgets.dart`.
    `library_screen.dart` and the `LibraryScreen` export go; `TryOnStage` moves to `library_widgets.dart` and stays
    exported. The Images tab starts with a large "Scan a drawing" tile that opens `ScanScreen`.
  - `stories`: `StoriesTab()` in `presentation/stories_tab.dart`, a placeholder ("Stories you make are kept here.
    Coming soon."), exported from `stories.dart`.
- **Home:** the `myDrawings` button becomes "Library" (key `library`, icon `Icons.collections`) and opens
  `LibraryHomeScreen`; strings `myDrawings*` that only named the old screen are renamed or removed.
- Diagram: none needed beyond the structure above (no flow, no data change); the level-1 diagram is unchanged (the
  shell already uses every module).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Where the tabs live | in the library screen opened from the home | the home stays a big, playful start (show, scan, library); tabs on the home would hide the sample show and scan | owner item 7 ("home or library"), planner |
| Tabs order and start tab | Stories, Figures, Stage sets, Images, Sounds; opens on Figures | the owner's order; opening on a placeholder would look empty | owner item 7, planner |
| Before plan 3 | Stage sets tab shows saved backdrops | lets plan 3 swap one widget in `lib/app` instead of rebuilding the screen | planner |
| Sounds placeholder owner | `lib/app` | no module owns audio before the M4 audio ADR | repo, planner |

## Tasks
### T1 — Split the library into tab bodies
- Paths: `lib/features/drawings/presentation/{figures_tab.dart, images_tab.dart, backdrops_tab.dart,
  library_widgets.dart}` (new), `library_screen.dart` (deleted), `drawings.dart` exports.
- Behavior: unchanged per tab (views, actions, parent gate, "Cut more", plate badge).
- Tests: move `test/features/drawings/library_screen_test.dart` and `library_views_test.dart` to per-tab tests
  (pump each tab inside a minimal Scaffold) at phone and tablet sizes, portrait and landscape; `scan_screen_test.dart`
  and `review_screen_test.dart` adjusted where they opened the library.

### T2 — Shell screen, placeholders, home
- Paths: `lib/app/{library_home_screen.dart (new), app.dart}`, `lib/features/stories/presentation/stories_tab.dart`
  (new), `lib/features/stories/stories.dart`, `lib/core/l10n/app_{en,de}.arb` (`library`, `tabStories`, `tabFigures`,
  `tabStageSets` "Stage sets" / "Kulissen", `tabImages` "Images" / "Bilder", `tabSounds` "Sounds" / "Geräusche",
  placeholder texts).
- Tests: `test/app/library_home_screen_test.dart` (five tabs in order, start tab, remembered tab, placeholders, each
  tab body appears) at four sizes; `test/app/app_test.dart` (home opens the library).
- Integration: `integration_test/library_views_test.dart`, `review_test.dart`, `scan_test.dart`,
  `stage_preview_test.dart` open the library through "Library" and the right tab; screenshot `library-tabs-<locale>`.

### T3 — Docs
- `docs/modules/drawings.md` (library section: tab bodies), `docs/modules/stories.md` (`StoriesTab`),
  `docs/architecture/architecture.md` §5 table (shell: library screen with tabs; drawings/stories interfaces),
  `docs/log.md`, `TASKS.md` (tick). `document-with-okf` impact check.

### T4 — Delivery
Branch `feat/library-tabs`. CLAUDE.md batch pipeline; close-out onto `feat/stage-sets`.

## Verification
- Local gates from CLAUDE.md "Build & test"; `python3 scripts/check_boundaries.py` (no new module dependency: the
  shell may use every module).
- CI: `checks`; `platform` Android phone + tablet; iOS nightly (pending in the PR).
- Manual (owner, pending): switching tabs on a phone in portrait and a tablet in landscape.

## Authority
Edits to the paths in T1–T3, adjacent tests and l10n; the checks above. Agreed extensions: as in
[background-plates](background-plates.md), for branch `feat/library-tabs`. No dependency changes, no force push, no
push to `main`, no repo settings. Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; submitted for the owner's approval with the M2.6 batch.
