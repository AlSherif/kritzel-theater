---
type: Plan
title: "M5 · Themes & design · 10/15 · The look on home and the library"
description: "Sixth plan of the batch: the first screens in the new look. Home (logo, written name, three paper strips, the small actions, the child's figures as decoration), the library with its five tabs, grids, cards, doors, figure and story sheets, and the shared widgets in lib/core/widgets (sheets, leave dialog, chips, search field, labels). Solves U13 (phone landscape), U31 and U32. Sets the conversion steps and the checks the next three plans reuse. Revision 2 (usability round 5): the screens are converted as the functional plans 6 to 9 left them, with the filter bar, marks, pick bar, the item pages (the Picture page in place of the action sheet) and 'Carry on' on home."
tags: [plan, themes, design, home, library, drawings, stories, audio, core, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-home-library
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 10/15 · The look on home and the library

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 10; with plans 11 to 13 it replaces the M5 line "Apply the
design to every screen". Inputs: the [design system](../design-system.md) (sections 9, 10 and 12), plans 1 to 9 as
delivered (the functional plans 6 to 9 built their new screens on the components already), the [usability review](../evaluations/usability-review.md) (U13) and the
[UI/UX exploration](../evaluations/ui-exploration-story-spike.md) (U31, U32).

Mode **detailed** by size and reach (five modules' presentation code and the shared widgets), not by new design:
the contracts are plan 3's components. No diagram: screens take existing components; no new flow or boundary.

**When and where:** after plan 9 is merged; worktree `../kritzel-theater-next`, branch `feat/design-home-library`.
Layout questions that the design system leaves open (the tablet home, the library's side rail) are settled by a
session running on Fable (`CLAUDE.md`, "UX and design work") inside this plan and recorded in the execution notes.

## Outcome and scope
- **Outcome:** home and the whole library look and move as designed in all four presets, on phones and tablets,
  both ways round.
- **Acceptance:**
  - home: the preset's logo, "Kritzel-Theater" written on two lines, the three main actions as primary actions with
    two-line labels, settings and the hint as drawn icons, up to three of the family's latest figures as decoration
    in `CutOutFrame`s (none on a fresh install: the made-up sample pack's figures); landscape: title left, actions
    right; tablet: a larger logo and the decoration, not a stretched phone;
  - the library: `DrawnTabs` (top on portrait and tablets, a side rail in phone landscape, so the grid keeps at
    least 60 % of the height: U13); figures in `CutOutFrame`s; story cards and stage set cards as paper cards,
    pages or neon panels; the doors as `DrawnTile`s; every sheet a `PaperSheet` (a full-height side panel in phone
    landscape: U13);
  - revision 2, on every tab: the `FilterBar` (search field, targets button, filter and sort buttons, the tab's
    door), the filter marks and the empty result in each theme's form (design system, section 9), the `PickBar`;
    the filter sheet as a bottom sheet in phone portrait and as a side panel in phone landscape and on tablets;
    the tab order Stories, Pictures, Figures, Stage sets, Sounds;
  - revision 2, the item pages of plan 7 (Picture, Figure, Stage set, Story, Sound) on `ItemPage`: zones under
    the picture when narrow, beside it when wide; "Made from" and "Made into" as `RelationRow`s; the Picture
    page stands where the 11-action sheet was (U24);
  - revision 2, home: "Carry on" (plan 9) with the small actions, as a drawn icon with its label;
  - notes such as "saved" appear at the top edge and cover no action (U13);
  - a figure's main colours show one drawn swatch per distinct colour, each name once (U31);
  - leave dialogs are `PaperDialog`s: actions in one row or one column, the safe choice last (U32);
  - no `Icons.` and no `AppBar` title text is left in the files this plan converts (a grep in the PR), except
    glyphs registered as an icon id's last fallback;
  - the checks under "Checks for a converted screen".
- **Non-goals:** the scan, review and find-parts screens (plan 11); story making and the editors (plan 12); settings
  and the theater (plan 13); new icon drawings (plan 14: until then some icons show the common form); no change of
  what a screen does, its texts (beyond what a finding needs) or its navigation.

## Conversion steps for a screen
These hold for plans 10 to 13.
1. The screen's scaffold sits on `PaperGround`; its title is a `ScreenHeading` with a stable `screenId`, marked
   `pictures: true` where a picture is the point (home, library tabs, covers, the theater frame).
2. Every `Icon(Icons.x)` becomes `DrawnIcon(KIcons.y)`; a missing meaning gets a new id in `KIcons` with its
   common form or a registered glyph.
3. Primary and secondary actions become `KritzelButton`s; Material's text and outlined buttons stay only inside
   forms. Tiles and choosers become `DrawnTile`s.
4. Sheets and dialogs go through `showPaperSheet` and `PaperDialog`; routes through `themedRoute`.
5. Figures outside the stage are shown in `CutOutFrame`s; drawings and photos keep their own paper.
6. Keys stay on the tappable widget; a test that found a widget by icon or tooltip finds it by key.
7. New or changed strings go into `app_en.arb` and `app_de.arb`.
8. The module imports `themes` only from `presentation/`.

## Checks for a converted screen
- Widget tests at phone (390 × 844) and tablet (1024 × 1366) sizes, portrait and landscape, in German and English,
  at text scale 1.0 and 2.0: no overflow, every action reachable, touch targets at least 48 × 48 points.
- For the library (revision 2): goldens of the filter sheet as bottom sheet and as side panel, of a tab with two
  filter marks and of the empty result, in each preset at phone size.
- One golden per screen at phone and tablet size in the kids' preset, and one golden of the group's main screen in
  each other preset at phone size; all with made-up drawings.
- The screen's integration tests pass on the Android phone and tablet in CI; a new step where a finding was solved.
- The screen is added to the bench's screen list (`tool/themes_gallery`, plan 2) for plan 15.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Order | Home, then the library's frame and tabs, then each tab's body (Figures, Images, Stage sets, Stories, Sounds), then the shared widgets' remaining users | The owner's build order: the home screen first | owner |
| 2. Home decoration | The family's latest figures through the shell's existing read port; tapping one makes it wave once (a small rotation), no sound | FIRST_DRAFT "the child's own figures as decoration"; cheap with `CutOutFrame` | FIRST_DRAFT |
| 3. Shared widgets | `lib/core/widgets/full_sheet.dart`, `leave_dialog.dart`, `removable_chip.dart`, `search_field.dart`, `field_row.dart`, `roomy_title.dart`, `used_in.dart`, `usage_unknown.dart` keep their APIs and get the look through Material's theme only; where one needs a component, its users call `themes` directly and the widget shrinks or goes | `lib/core` imports no module, `themes` included | architecture §5 |
| 4. The parent gate | Stays in `lib/core`, themed through Material; its layout fix (U13: "Cancel" touching the circle) is moot since plan audience-setting made it a maths question; check the new gate in phone landscape here and fix its spacing if needed | Repo state after M5 plan 2 | repo |
| 5. Tab bodies' owners | `FiguresTab`, `ImagesTab` (`drawings/library_tabs`), `StageSetsTab` (`stories/stage_sets`), `StoriesTab` (`stories/library`), `SoundsTab` (`audio/recordings`) are converted in their own modules; the frame in `lib/app/library_home_screen.dart` | Each module owns its screens | architecture |

## Tasks
### T1 — Home
- `lib/app/app.dart` (the start screen), its hint and the decoration; tablet and landscape layouts.
- Check: the checks above; `integration_test/app_test.dart`.

### T2 — The library's frame, sheets and dialogs
- `lib/app/library_home_screen.dart` with `DrawnTabs` and the side rail; the shared widgets (Decision 3); notes at
  the top edge; the parent gate's check (Decision 4).
- Check: the checks above; `integration_test/library_views_test.dart`; a widget test of phone landscape (the grid's
  height share, a sheet as side panel).

### T3 — Figures and Images
- `lib/features/drawings/library_tabs/presentation/` (`figures_tab`, `images_tab`, `picture_page` and the figure's
  page of plan 7, `analyze_drawing`, the tabs' filter adapters of plan 6), `library/presentation/` (`library_widgets`, `figure_sprite`, `drawing_thumbnail`,
  `role_tiles`, `tag_editor`, `orientation_choice`, `leave_unreviewed`), the AI labels and fields shown in the
  figure sheet (`ai_scan/presentation/ai_labels`, `figure_fields`, `drawing_fields`, `light_fields`); U31.
- Check: the checks above; `figure_parts_test.dart`, `library_views_test.dart`, `library_find_test.dart`,
  `item_pages_test.dart`, `plates_test.dart`.

### T4 — Stage sets, Stories, Sounds
- `lib/features/stories/stage_sets/presentation/stage_sets_tab.dart`, `stage_set_users.dart`;
  `stories/library/presentation/stories_tab.dart`; `stories/one_tap/presentation/library_doors.dart`,
  `stories/maker/presentation/story_doors.dart`; `lib/features/audio/recordings/presentation/sounds_tab.dart`.
- Check: the checks above; `stories_test.dart`, `story_versions_test.dart`, `stage_preview_test.dart`,
  `voice_test.dart`.

### T5 — Docs and delivery
- The modules' pages where a screen's structure changed, the design system (sections 10 and 12: U13, U31, U32
  solved), the usability findings' status in `TASKS.md` (U13, U24, U31, U32), `docs/log.md`.
- Batch pipeline; next branch `feat/design-scan`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. Deferred to the owner (PR and
`TASKS.md`): home and the library on the iPhone and the iPad, both ways round, in all four presets; phone landscape
for U13.

## Authority
Repository edits in `lib/app/**`, `lib/core/widgets/**`, `lib/core/l10n/*.arb`, the presentation folders named in
T3 and T4, `lib/features/themes/**` (new icon ids, small component fixes found here), `assets/themes/icons/**`,
`tool/themes_gallery/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No domain or data code, no
format, no new dependency, no AI spend. VCS writes as the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)
- 2026-12-30, start: executed on Fable (a design plan). Baseline `06016929` → `09186bf9` (`origin/main` `c02a91ca`
  plus plan 9's two notes commits); working tree clean, nothing of the owner's to preserve. Since the plan was written
  main gained plans 6 to 9 as built (the find bar, the item pages, one tap from anywhere, "Made together" and "Carry
  on"), the model entries (ADR-0040) and the image check (ADR-0042); the plan is adapted to them, each adjustment
  below. No persisted format is touched.
- T1 done: home on the look's components (`lib/app/app.dart`, the public `StartScreen`; the decoration in
  `lib/app/home_figures.dart`). Layout decisions (Fable, as the plan says):
  - **The three main actions are "Play a story", "Create a story" and "Library"** (the look check's home, in the
    order plan one-tap-story set); "Scan a picture" and "Play the sample show" are the two smaller ways in, as
    secondary strips under them, one below the other (side by side their labels came out at two different sizes).
  - **Phone portrait:** the small actions' row ("Carry on" left, the hint and the settings right), the logo beside
    the name on two lines, the tagline, the actions, the figures. **Wider than high** (phone and tablet): the title
    with the figures on the left, the actions on the right; "Library" is on a sideways phone's first screen (U13).
    **Tablet:** everything at the component scale (logo, name, strips of a strip's width, figures), not stretched.
  - **"Carry on"** is a secondary action with the drawn mark `carryOn` and its label, still in the small actions'
    row, which is as high with it as without it; the figures' row keeps its room when empty. Nothing moves when
    either comes or goes (`carry_on_test.dart` checks it as before).
  - **The decoration** reads the library's read port (`homeFiguresProvider` → `figureCatalogProvider`): the three
    newest figures with the role actor; a new install shows the sample pack's, which are in the library. A tapped
    figure swings twice around its feet (700 ms), not with reduced motion. **No sound.**
  - Home declares its visit itself (`VisitLog.declare('home', pictures: true)`): its title is the logo and the
    name, not a `ScreenHeading`.
  - **New in `themes`: `IconAction`**, an action shown as its drawn icon alone (label for the screen reader and as a
    tooltip, a target of at least 48 points): what an `IconButton` becomes. Its tooltip is not in the semantics (the
    label is), so tests find such an action by key or by `actionSaying(label)` (`test/support/finding.dart`), not
    by `find.byTooltip`.
  - **New in `lib/core/widgets`: `Glyph` and `GlyphLook`** (Decision 3 made concrete): the shared widgets' marks
    (close, undo, redo, the row's arrow, the speaker) are drawn by a `ThemeExtension` that `themes` puts into its
    `ThemeData`; a theme without it shows the Material glyph registered as the fallback. `lib/core` still imports
    no module. The spoken hint's button (`audio/hints`) uses it, so it is drawn on every screen without its tests
    needing the look.
  - Tests: `test/app/home_look_test.dart` (four sizes × English and German × text scale 1.0 and 2.0, the three
    other presets, U13, the tablet, the wave), goldens `screen_home_*` (kids at phone, sideways phone and tablet;
    the other presets at phone size; three made-up figures) in `test/features/themes/screens/`, whose harness
    `screen_golden.dart` the next screens reuse. `app_test.dart` follows the new order.
- T2 done: the library's frame (`lib/app/library_home_screen.dart`) on `PaperGround`, `ScreenHeading` (screen id
  `library`, `pictures: true`) and `DrawnTabs`; the shared widgets; notes at the top edge; the leave dialog.
  Decisions and adjustments:
  - **The side rail** (`libraryTabsAtSide`): where the screen is wider than high and lower than 600 points (a phone
    held sideways) the tabs stand at the side, beside the heading and the tab's body; a tablet keeps the row on top
    both ways round. Measured in `library_home_screen_test.dart`: under the find bar the grid keeps at least 60 % of
    a 390-point height, and the filter sheet opens as a full-height side panel (U13). The tab bar no longer scrolls:
    every tab has an equal share and its label takes two lines before it shrinks (the old `_labelsFit` is gone).
  - **Notes at the top edge are a new component, `showNote`** (`themes/components/presentation/notes.dart`): the
    look's paper note in the app's top overlay, above sheets and dialogs too. Material's snack bar can only sit at
    the foot of a `Scaffold`, so it could not be moved by the theme. On a phone the note leaves 56 points free at
    each side (the back mark and a heading's action stay reachable); a tap takes it away, it goes after 4 s (7 s
    with an action), a new note replaces the one on screen, and the screen reader is told it. **No sound.** The
    screens this plan converts use it; the screens of plans 11 to 13 keep their snack bars until their turn.
  - **`lib/core/widgets/usage_unknown.dart` is gone** (Decision 3, "the widget shrinks or goes"): its seven callers
    show the note themselves (key `usageUnknown` kept).
  - **`askToLeave` moved into `themes`** (`leave_dialog.dart`, with `LeaveChoice`; the core file is gone): a
    `PaperDialog` can't be built in `lib/core`. Its four users (the review, the scan, the stage set editor, the
    story editor) get the look's dialog now, ahead of their own plans; keys unchanged.
  - **Deviation for the owner: the leave dialog's button sizes.** The old dialog had three 56-point buttons on a
    phone. In the look "Save" is the primary action (at least 64 points) and "Cancel" and "Discard" are secondary
    ones (at least 48), as design system section 9 sets it; `review_screen_test.dart` asserts those sizes now.
    Raising them would mean changing the secondary action's size everywhere.
  - **`PaperDialog` scrolls as a whole** when its actions in a column are higher than the screen (found here: a
    phone held sideways at text scale 2.0 overflowed by 210 points).
  - **`DrawnIcon` answers intrinsic and dry layout itself** (a `SizedOverflowBox` of its size): its picture is laid
    out by a layout builder, which broke the parent gate's `AlertDialog` as soon as its erase mark was drawn. Every
    drawn icon is now safe inside dialogs, menus and list tiles.
  - **`LinkTile` takes a `placeholder` widget** instead of an `IconData`; the shared widgets' own marks are `Glyph`s.
  - **The parent gate (Decision 4):** stays in `lib/core`, themed through Material; `test/core/parent_gate_test.dart`
    (all 49 questions at every size, keys of at least 48) passes with the drawn erase mark; no spacing change needed.
  - `test/architecture/search_field_guard_test.dart` knows the search mark in its three forms (`Icons`, `GlyphId`,
    `KIcons`).
  - Tests: `notes_test.dart` (the note and the leave dialog at four sizes, four presets, text scale 2.0),
    `test/core/widgets/glyph_test.dart`, the frame's tests adapted and the U13 test added; the story editor's test
    app got the look. Full suite after T2: 6,034 passed before these fixes, the 29 failures all from the changes
    above and fixed.
- T3 done: the Figures and Pictures tabs, the figure's and the picture's page, "Find parts", their sheets and
  dialogs (`drawings/library_tabs/presentation`, `drawings/library/presentation`, the fields of
  `drawings/ai_scan/presentation`). Decisions and adjustments:
  - **New in `themes`: `PaperScreen`** (the ground, the heading with its actions and the body in the safe area: what
    a `Scaffold` with an `AppBar` becomes; step 1 and 2 of the conversion steps in one widget) and **`PaperCard`**
    (the look's card surface with a tap and a long press, a chosen one marked: what a `Card` with an `InkWell`
    becomes). The next design plans reuse both.
  - **`LinkTile` moved from `lib/core/widgets/used_in.dart` into `themes`** (`pages.dart`): it is drawn on the
    look's card; `used_in.dart` keeps only `usedInText`.
  - **`LookChoiceTile`** (exported from `drawings`) is the role and view chooser's tile as a `DrawnTile`; the
    Material `ChoiceTile` stays for the three screens of plan 12 that pass it an `IconData` (the add-scene dialog,
    the stage set editor's figure panel, the way sheet) and goes with them.
  - **U31:** a figure's colours are swatches (`ColourSwatches`), one blob in the look's medium per distinct colour
    and each name once; no repeated labels.
  - **A new icon id `KIcons.date`** with its common drawing (`assets/themes/icons/common.json`) and its fallback
    glyph: the Pictures tab's "by date" view had only a Material glyph. 140 ids now.
  - **`GlyphId.ai`** joins the shared widgets' marks (the AI badge of a field).
  - **Notes instead of snack bars** also in `figure_fields.dart`, `drawing_fields.dart`, `put_figure_back.dart`
    and the story doors: these widgets are shown on plan 11's and 12's screens too, which so get the top-edge note
    for these messages ahead of their plans. A note's action goes under its words where a line has no room for
    both (found by the parts' "Undo" on a phone: 58 points too wide).
  - **Dialogs:** the name dialog, "Analyze again?", the analysis' progress and result, "Not a figure", the
    tags-to-add and the leave-unreviewed question are `PaperDialog`s; their cancel actions got keys
    (`layoutNameCancel`, `tagsToAddCancel`). The result dialog's actions read "Cut out the figures the AI found",
    "Close", "Check", the primary one last.
  - **Still Material, on purpose** (the theme gives them their colours and shapes): chips (`InputChip`,
    `FilterChip`), popup menus, `CheckboxListTile`, `SwitchListTile`, `SegmentedButton`, text fields, the
    orientation heading's round arrow buttons, the progress indicators. Their icons are drawn.
  - The acceptance grep (`Icons.` and `AppBar` in converted files) is in the PR.
- T4 done: the Stage sets, Stories and Sounds tabs, the stage set's, story's and sound's page, "Made together"
  and the library's doors (`stories/stage_sets/presentation`, `stories/library/presentation`,
  `stories/one_tap/presentation`, `stories/maker/presentation/story_doors.dart`, `audio/recordings/presentation`,
  `lib/app/item_links.dart`). Decisions and adjustments:
  - Every page is a `PaperScreen` with its own screen id (`stageSetPage`, `storyPage`, `soundPage`,
    `madeTogether`, `figurePage`, `picturePage`, `findParts`); the routes that open them are `themedRoute`s.
  - **A story's row:** the card opens the story's page (`playStory-<id>` as before); "play" is an `IconAction`
    with its own key (`playStoryButton-<id>`) and a label that names the story.
  - **The audience chip** draws the look's icons (`forLittle`, `forKids`, `audience`, `forGrown`) until plan 14
    brings the audience icons.
  - **"Made together"** (left by plan 9): the heading, the rows as `LinkTile`s on the look's card, "Try again" as
    a `KritzelButton`; home's "Carry on" was done in T1.
  - **Still Material, on purpose:** the stories' popup menu and the versions sheet's frame (`showFullSheet`, also
    the maker's picture sheet, plan 12), the pick bars' `Material`.
  - **The bench's screen list** (`tool/themes_gallery/bench_screens.dart`): the nine screens of this plan with
    their sources, for plan 15's speed check to pump.
  - Tests: finders follow the look (a written label is found by its semantics label, a drawn icon by
    `drawnIcon(KIcons.x)`, an icon action by `actionSaying(label)`), shared widgets' tests get the look through
    `lookScoped`; the library harness can seed recordings and real small pictures for the goldens
    (`library_golden_test.dart`: the five tabs and seven pages in kids at phone and tablet, the Figures tab in the
    other presets, per preset the filter sheet as bottom sheet and side panel, two filter marks, the empty result;
    made-up drawings only).
- T3 and T4, found while checking the goldens and the tests (Fable's judgement, each also in the PR):
  - **A story's tile:** its name and date stand above its row of actions (edit, more, delete) and the tile is
    higher (0.78 instead of 0.9): on the look's card three 48-point actions left the name no room (the old tile
    gave it 28 points). The round "Play" button stands on a disc of the card's paper, so it reads on any picture.
    For the owner: keep this, or move "Edit" and "Delete" into the tile's menu (`TASKS.md`).
  - **A picture has no frame of its own** (`DrawingThumbnail` was a grey Material card with a dark line): it lies
    on the card or page it is shown on.
  - **The library's cards grow with the screen** (`libraryGridOf`: the component scale, up to 1.4 ×): on a tablet
    the tiles were a phone's size under headings and tabs 1.7 × as large.
  - `LookChoiceTile` is as high as its icon and two lines of label need at the screen's component scale (a
    tablet overflowed by 2 points).
  - Tests: `screen_parts_test.dart` (`PaperScreen`, `PaperCard`, `IconAction`, `LinkTile` at four sizes, four
    presets, German, text scale 2.0), `colour_swatches_test.dart` (U31), `library_golden_test.dart`; a `backMark()`
    finder for tests that leave a screen converted or not.
- Local device run before the review (own Android emulator `kt_plan10_phone`, Pixel 7 profile, API 34, cold boot,
  animations off, `--flavor play`, one build): 24 of 26 affected files passed; `made_together_test` and
  `stage_sets_from_image_test` failed with a `RangeError` in `makeStageSetFromImages`: the step's route builder read
  the loop's counter, and the route builds its page once more while it leaves, after the counter moved on (it did
  not show on `main`, where nothing rebuilt the leaving page). Fixed in
  `stories/stage_sets/presentation/stage_set_from_images.dart`: each step keeps its own picture and number.
- `/code-review` at medium on `c6d72d3a`: seven findings, all confirmed and fixed, each with a test:
  1. turning the phone threw away the library's tab states and read home's figures again (the tree changed its
     shape): one state both ways round (`GlobalKey`s on the tabs' bodies and on `HomeFigures`);
  2. a `DrawnIcon` in a place larger than itself was stretched (the model picker's search mark, the picture
     page's placeholder, a recording's tile): it keeps its size, in the middle;
  3. the library's tab names shrank without a limit (German, a narrow phone, large text) where the old tab bar
     scrolled: `DrawnTabs` gives every tab an equal share where each name has room at four fifths of its size or
     more, else each tab the width its name needs with the rest shared out, and where even that has no room the
     row scrolls and brings the chosen tab into view. Checked with the looks' real fonts in German at 390 points
     for all four presets (`library_golden_test.dart`); the other tests measure the test font;
  4. home's figures overflowed on a 320-point phone with three wide figures: the row shrinks to fit;
  5. a `PaperCard` was two stops for the screen reader: its gesture detector is out of the semantics;
  6. a framed figure whose picture can't be read showed nothing: `CutOutFrame` takes a `placeholder`;
  7. home's "Carry on" was scaled down as a whole on a narrow phone at text scale 2.0 (below 48 points): the
     button fits its label itself and keeps its height.
- Local device run after the fixes (the same emulator, the app built again): `made_together_test`,
  `stage_sets_from_image_test`, `library_find_test`, `library_views_test`, `item_pages_test`, `stories_test`,
  `one_tap_from_library_test`, `wide_stage_sets_test`, `stage_set_drafts_test`, `look_setting_test` and
  `look_motion_test` passed. `app_test` passed 6 of 7 runs; once it failed after both its tests had passed, with
  drift's `ConnectionClosedException` (the library was closed at the test's end while its start-up work still
  waited for the database to open; the test ends four seconds after the start). Not from a converted screen; left
  as it is and reported in the PR (a rerun passes). The tablet runs in CI only. The emulator's AVD is deleted.
- Local gates on the final code (`9fca5c0e`): `flutter test` 6,097 passed, 223 skipped (the goldens' comparison,
  off Linux), 0 failed; `dart format --set-exit-if-changed` clean; `flutter analyze` no issues;
  `check_boundaries.py` 0 violations (size marks: `stories/stage_sets` at 10,525 lines, mark 10,500, 10,536
  before this plan, its named next cut stays the stage set editor's screens; `stories/writing` unchanged);
  `check_spdx.py`, `check_licenses.sh`, `check_website.py`, `check_store_texts.py` and the docs validator pass.
  `document-with-okf` as an impact check: the pages of `themes`, `drawings`, `stories` and `audio`, the
  architecture's section 8, the design system (sections 9, 10 and 12), `TASKS.md` and `docs/log.md` updated.
- Intent: push `feat/design-home-library`, run `goldens.yml` on it for the new goldens (home's and the library's),
  commit them, open the pull request. No merge by this session.
- Pushed (`2da64e70`, then `f1f6b49c`). `goldens.yml` run 52770634127 wrote the goldens but three grown-ups' screens
  did not read back the same: that look's graphite is chosen "at random" per visit, and the screen goldens' visit
  log was not seeded. Seeded (`screen_golden.dart`); run 52772203692 green. Its artifact `look-goldens` committed:
  49 new goldens (home's 6, the library's 43) and 15 changed ones, each looked at: the four `comp_icons_common_*`
  (the new `date` icon), the five `comp_finding_*` (the search mark at its own size, not stretched), the five
  `comp_tabs_*` (tabs as wide as their names need) and `comp_surfaces_teens_tablet`.
- Intent: push the goldens and open the pull request; hand back with the run ids. No merge by this session.
- Pushed `15ff2d16`; pull request https://github.com/AlSherif/kritzel-theater/pull/298 opened. `main` had moved
  (PRs #285, #290, #294 to #296) and the pull request conflicted in `TASKS.md` and `docs/log.md` only, so no run
  started. Merged `origin/main` (`45841a04`; both sides' lines kept); after the merge: format, `flutter analyze`,
  the boundary and SPDX checks pass, and the 15 test files `main` changed plus `test/architecture` and `test/app`
  pass (540 tests). The full suite's last local run was before the merge. Intent: push the merge, hand back with
  the run ids.
- Pushed `c7432878` (the merge of `main` and its note); the pull request is mergeable. Runs on that head: CI
  52774452644, Platform 52774452672, Goldens 52774452819 (all started). Handed back to the coordinator, who
  watches them; this note is not pushed (a push would run the platform jobs again). Not merged by this session.
- The pull request's first Platform run (52774452672) failed in the device tests; fixed after the hand-back, at
  the coordinator's request:
  - **A real bug (phone 3/3, tablet 3/3):** "A MediaHost was used after being disposed". When the whole tree goes
    away while a screen still draws in (a test's end; an app that closes), the elements end their drawing first;
    on a slow emulator that end is what finds the device slow, and `MediaHost.drawingEnded` then told its
    listeners after the frame, when the scope had already disposed the host. The host now tells nobody once it is
    disposed (`picture_cache_scope.dart`); a widget test disposes the scope with a drawing pending
    (`drawn_box_test.dart`; it failed before the fix). More screens draw in since this plan, which is why it
    showed now.
  - **Not a timing failure (tablet 2/3, `sample_stories_test`, and the same in `voice_settings_test` on tablet
    3/3):** the tap on "Play the sample show" missed. On a tablet held sideways (1280 × 740) the five actions at
    1.7 times a phone's sizes were higher than the screen, so the fifth lay wholly below the edge. Decision (own
    judgement, layout): a tablet held sideways draws the actions smaller until all five stand on the first screen
    (from a component scale of 1.4 on and without enlarged text; a phone and enlarged text keep their sizes and
    scroll), `lib/app/app.dart`; widget tests in English and German at 1280 × 740 and with text scale 2.0
    (`home_look_test.dart`). Both device tests now bring the button into reach and check the tap can hit it. No
    golden changes (no golden shows a tablet sideways).
  - Phone 2/3 lost its emulator: infrastructure, nothing changed.
  - Device run on an own tablet emulator (`kt_plan10_tablet`, Pixel Tablet profile, API 34, cold boot, settled,
    animations off, play flavour): `look_motion_test`, `voice_settings_test`, `sample_stories_test`,
    `sample_show_test`, `story_audience_test`, `speaker_cues_test` and `app_test` pass, no tap missed. Emulator
    stopped, AVD deleted. Not rerun on a phone emulator (the phone's only real failure was the disposed host).
- Gates on the fixes: format, analyze, boundary check (0 violations; `stories/stage_sets` still past its mark,
  unchanged), SPDX and the docs validator pass; `flutter test`: 6,136 passed, 231 skipped, 0 failed. Pushed
  `999931e1`; the pull request is mergeable, its description names the fixes. Runs on that head: CI 52788732719,
  Platform 52788732789, Goldens 52788732639. Handed back to the coordinator; this note is not pushed. Not merged
  by this session.
- After the fixes, tablet 2/3 lost its emulator (infrastructure, rerun green); then PR #300 merged first and the PR
  conflicted in `docs/log.md`: the coordinator merged `origin/main` in (both sides kept; analyze, the boundary check with
  the new closure rule and `test/architecture` pass) and pushed. Merged by the coordinator as PR #298, merge commit
  `71c3eb32`; branch deleted remotely and locally.
- Done: PR #298 merged on 2026-12-30 (`71c3eb32`). Not to be resumed.

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 6): it runs after the functional plans 6 to 9 and converts the screens as they left them; acceptance gains the filter bar, marks, empty result and pick bar on every tab, the filter sheet as bottom sheet and side panel, the item pages with the Picture page in place of the action sheet, the new tab order and "Carry on" on home; goldens of the filter sheet and marks; T3's files and tests.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
