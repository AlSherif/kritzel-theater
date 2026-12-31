---
type: Plan
title: "M5 · Themes & design · 12/15 · The look on story making and the editors"
description: "Eighth plan of the batch: the stories' screens in the new look. 'Create a story', the one-tap ways, 'Make a story' and its review, translation, the stage set editor and 'stage set from an image' with the way sheet, the add-scene dialog, 'What the AI asked for', and the story editor with its record sheet and figure chooser. Solves U12."
tags: [plan, themes, design, stories, editor, audio, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-stories-editor
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 12/15 · The look on story making and the editors

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 12. Inputs: the [design system](../design-system.md)
(sections 9, 10 and 12), plans 1 to 11 as delivered (plan 10's "Conversion steps for a screen" and "Checks for a
converted screen" hold here), the [usability review](../evaluations/usability-review.md) (U12).

Mode **detailed** by size (about 35 presentation files in three modules). No diagram: screens take existing
components; no new flow or boundary.

**When and where:** after plan 11 is merged; worktree `../kritzel-theater-next`, branch
`feat/design-stories-editor`. Open layout questions go to a session running on Fable, as in plan 10.

## Outcome and scope
- **Outcome:** every screen of `stories` and `editor` and the record sheet of `audio` is in the look.
- **Acceptance:**
  - "Create a story": the four ways (revision 2: "From a stage set" added by plan 8) as `DrawnTile`s with drawn
    icons; the one-tap screen with what it starts from as tiles, the figure row (a left-out figure struck
    through by a drawn line), the two switches and the steps as `StepRow`s; the progress as a heading that is
    written while the story is written (it repeats its last stroke gently while waiting; still with reduced
    motion);
  - revision 2: the page "Made together" (plan 9) as `StepRow`s on paper, the story review's "Made from" as
    `RelationRow`s, the Stage set page (plan 7) with its one play button;
  - "Make a story" and the story review: the wish field and the dictation button on a paper note, the modifiers as
    paper chips, the script's lines in the reading font, the audience chip of plan audience-setting kept;
  - the stage set editor: the canvas on a neutral mat as in plan 11, the tool row and panels as components; the stage
    stays 16:9 and unthemed;
  - the way sheet (U12): a drawn preview strip that repeats the chosen tile three times, no tile preselected, the
    length shown as a row of small stage frames ("1 stage set long" as one frame) with its label;
  - the story editor: scenes and lines on paper, the record sheet's button and level as drawn components, undo and
    redo as drawn icons;
  - the checks of plan 10, "Checks for a converted screen".
- **Non-goals:** the theater and "Try on stage" (plan 13); any change to writing, formats, validation or the
  editor's operations; a story's own text style on the stage (a later `TASKS.md` line).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Waiting on the AI | A written heading and one drawn figure that is redrawn slowly, no spinner; the existing texts and cancel stay | The design's "written, not rendered"; a wait of many seconds needs motion that does not flicker | design system §6 |
| 2. Long texts | Story text, scripts and lists use the reading font at the user's text scale, never the pen font | Legibility | design system §5 |
| 3. U12's missing explanation | The length is shown as frames; the wording "1 Bühnenbild lang" stays unless the picture needs a new one | The finding asks for an explanation, not a rename | usability review |
| 4. Forms | Fields, sliders and switches in the editors stay Material, themed (plan 3, Decision 1) | Scope | plan 3 |

## Tasks
### T1 — Create a story and the one-tap ways
- `lib/features/stories/one_tap/presentation/` (`create_story_screen`, `one_tap_screen`, `made_together_screen`).
- Check: plan 10's checks; `one_tap_story_test.dart`, `one_tap_idea_test.dart`, `one_tap_from_library_test.dart`,
  `made_together_test.dart`.

### T2 — Make a story, review, translation, AI wishes
- `stories/maker/presentation/` (`story_maker_screen`, `story_review_screen`, `translate_story_screen`,
  `writing_widgets`, `library_trip`), `stories/ai_wishes/presentation/ai_wishes_screen.dart`; `audio`'s
  `dictation/presentation/dictation_button.dart`.
- Check: plan 10's checks; `make_story_test.dart`, `story_trip_test.dart`, `ask_the_ai_again_test.dart`,
  `dictation_test.dart`, `ai_wishes_test.dart`.

### T3 — Stage sets
- `stories/stage_sets/presentation/` (`stage_set_editor_screen`, `editor/*`, `stage_set_from_image_screen`,
  `stage_set_from_images`, `screen_chooser`, `stage_set_path` with the way sheet, `add_scene_dialog`,
  `background_figures`, `stage_set_canvas`, `show_stage`); U12.
- Check: plan 10's checks; a widget test of the way sheet (preview repeats, nothing preselected);
  `stage_sets_from_image_test.dart`, `wide_stage_sets_test.dart`, `stage_set_drafts_test.dart`.

### T4 — The story editor and the record sheet
- `lib/features/editor/presentation/` (`story_editor_screen`, `figure_chooser_sheet`),
  `lib/features/audio/recordings/presentation/record_sheet.dart`.
- Check: plan 10's checks; `record_in_place_test.dart`, `manual_adjustment_test.dart`.

### T5 — Docs and delivery
- The modules' pages where a screen's structure changed, the design system (section 12: U12 solved), `TASKS.md`,
  `docs/log.md`.
- Batch pipeline; next branch `feat/design-settings-theater`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. Deferred to the owner: one story made
from a wish and one by one tap, a stage set from an image with a way, and a line recorded in the editor, on the
iPhone and the iPad.

## Authority
Repository edits in `lib/features/stories/**/presentation/**`, `lib/features/editor/presentation/**`,
`lib/features/audio/**/presentation/**`, `lib/features/themes/**` (icon ids, small component fixes),
`assets/themes/icons/**`, `lib/core/l10n/*.arb`, `tool/themes_gallery/**`, `test/**`, `integration_test/**`,
`docs/**`, `TASKS.md`. No domain or data code, no format, no new dependency, no AI spend (tests use the fake AI).
VCS writes as the batch pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)
- 2026-12-31, start: executed on Fable (a design plan), in the worktree `../kritzel-theater-next` on
  `feat/design-stories-editor`. Baseline `06016929` → `470d77bd` (`origin/main` `40fcde4b`, plan 11 merged as PR
  #301, plus the coordinator's two notes commits of plan 11, which go up with this branch's first push); working tree
  clean, nothing of the owner's to preserve. Since the plan was written main gained plans 10 and 11 as built
  (`PaperScreen` with `roomyActions` and `note`, `PaperCard`, `IconAction`, `showNote`, `LinkTile`, `askToLeave`,
  `LookChoiceTile`, `OverlayMark`, `StickerPiece`, `PaperNote`, `DrawingMat`, the conversion steps and checks of
  design system section 10), ADR-0041 and the story format v7; the plan is adapted to them, each adjustment below.
  No persisted format is touched, no domain or data code, no new dependency, no new sound, no icon id, 0 USD.
- Adaptation to plans 10 and 11 (all tasks): the screens follow design system section 10's conversion steps.
  Tests find written words with `saying` (a written text, a `Text` or a field's text) and a button by its label with
  `actionSaying`, `actionLabel` and `actionEnabled` (`test/support/finding.dart`); the device tests use `shown`
  (new in `integration_test/support/look_finders.dart`: a written text, a `Text`, a field's text or an action's
  label) and `goBack` (which now also knows the editor's line sheet). Material stays for text fields, chips,
  switches, sliders, segmented buttons, popup menus and list rows in menus (step 6; the plan's "modifiers as paper
  chips" are the themed Material chips, as on every converted screen).
- Decision (waiting, the plan's Decision 1; components added to `themes`, inside the plan's authority):
  `WaitingMark` is a drawn icon that is drawn again every 2.8 seconds (`Redrawing`: a timer that gives its child a
  new first visit; still where the look is still), over the wait's message as a written title. The plan's
  acceptance line "it repeats its last stroke gently while waiting" is not built: the drawing-in knows whole
  drawings, not single strokes, and a whole mark drawn again reads as "working" without flicker; reason and
  alternative for the owner in `TASKS.md`. `KritzelButton.busy` and `IconAction.busy` show the waiting icon in a
  `Redrawing` in the icon's place and take no tap (the stage set editor's "Save" and show mark, "Next" of "stage
  set from an image", "Balance sizes"); a running `StepRow` shows the `WaitingMark` (before: a spinner). Tests tell
  a wait by `isBusyMark` (`test/support/real_io.dart`: a spinner or a `Redrawing`), the device tests by
  `busyMarks()` (new `integration_test/support/busy.dart`; 21 device tests waited for "no spinner" before).
- Decision (more small component changes in `themes`): `showPaperSheet(closeKey:)` (a close mark at the sheet's
  top, for the sheets that had `showFullSheet`'s), `PaperScreen.resizesForKeyboard` (the story editor keeps its
  size under the keyboard, as before), the entry exports `DrawnLine` and `Pressable`.
- Decision (outside the plan's paths, small and needed): `lib/features/drawings/drawings.dart` exports
  `DrawingMat` (the stage set screens lay their stage and preview on it) and no longer `ChoiceTile`; the Material
  `ChoiceTile` is removed from `drawings/library/presentation/role_tiles.dart` (plan 10 left it for this plan's three
  screens, which now use `LookChoiceTile` and `DrawnTile`). `lib/core/widgets/full_sheet.dart` and
  `roomy_title.dart` have no user left in these screens and stay in place (`lib/core` is outside the plan's paths;
  `TASKS.md`).
- T1 done ("Create a story", one tap): the chooser's four ways are `DrawnTile`s with their sentence under each, in a
  row when the screen is wider than high; the one-tap screen's start tiles, "Who plays" (a left-out figure under a
  drawn line, its name struck through), the two switches (Material), notes and buttons are the look's; the
  straightening wait and the running step are `WaitingMark`s. "Made together" was already in the look (plans 9 and
  10). Checks: `one_tap_screen_test.dart`, `one_tap_from_screen_test.dart`, `story_types_screen_test.dart`, the
  goldens of `stories_golden_test.dart`.
- T2 done ("Make a story", the review, the translation, "What the AI asked for", the dictation button): the wish
  field and the dictation button lie on a paper note; the dictation button is a `StickerPiece` with an `IconAction`
  (72 points); the choosers are paper sheets of `DrawnTile`s whose title and find bar scroll with the things, and the figure
  chooser's "Done" stays in view under them (beside the title it overflowed a tablet's sheet, and the fixed parts
  left no room on a phone held sideways with large text); the
  review's "Play the story" is the primary action, "Send changes", "Edit" and the rest secondary; the playbill's
  wait is the mark over the written message and "Stop waiting" a secondary button (the `TASKS.md` line of plan
  playbill; `PlaybillLine` keeps its own `LookScope`). Adjustment: the playbill is always in the look now, so
  `playbill_test.dart` pumps it under the look and reads a heading's text from its `WrittenText` (the theme's
  drawing-in is tested in `themes`); body lines are revealed as before.
- T3 done (stage sets): the editor and "stage set from an image" are `PaperScreen`s with "Save", the show mark and
  "Next" as `roomyActions`; the editor's stage and the image flow's preview lie on `DrawingMat`; roles are
  `LookChoiceTile`s; layouts are chosen by the screen's shape (lesson of plan 11). The way sheet (U12) starts with
  nothing chosen, shows the piece three times (`WayTilePreview`) and the length as one frame per scene with a minus
  and a plus (`WayLength`; new strings `stageSetWayShorter`, `stageSetWayLonger`, `stageSetWayPreview`; the wording
  "1 stage set long" stays, Decision 3). The add-scene dialog is a `PaperDialog` of tiles. Fix found by the tests:
  the notes "Stage set saved" and "… stage sets saved" were shown with the navigator's own context, which is above
  the overlay a note lies on, so they never showed; they take the context of the route on top
  (`stage_set_from_images.dart`). Checks: `test/features/stories/stage_sets` (392 tests), the new
  `way_sheet_test.dart`. Test adjustments: `stage_set_from_image_test.dart` taps a figure near its lower edge (the
  fixture's Sun lies around the Ball, whose edge ran exactly through the Sun's middle in the new layout) and waits
  for the replaced plate instead of a fixed 200 ms.
- T4 done (the story editor, the record sheet): a `PaperScreen` with undo, redo and "Save" as `roomyActions`; lines
  are cards that open the line's sheet; notes are `showNote` (`editorNote`); "Swap figure" asks in a `PaperDialog`
  ("This scene" first, "The whole story" last, both secondary); a phone held sideways (wider than high and lower
  than 500 points) puts the scenes, the view switch and "Play" in one row, else one line showed. The record sheet
  opens with `showPaperSheet`; record, stop and play are sticker pieces with an `IconAction` of 88 points; the level
  is drawn (`RecordLevel`). Adjustment: `story_editor_stage_test.dart` waits for the "saved" note to go before it
  taps "Undo" (on a wide screen the note lies over the heading's buttons for about four seconds; `TASKS.md`).
- Goldens (plan 10's checks): `test/features/themes/screens/stories_golden_test.dart` (the chooser, one tap's
  start and "Who plays" with one left out, the maker with its end, its wait and the review, the stage set editor
  with its panel, the way sheet, the add-scene dialog, "stage set from an image", kids at phone and tablet size; the
  editor and the chooser on a phone held sideways; the maker in the three other presets) and `editor_golden_test.dart`
  (the story editor, its line sheet and the record sheet); made-up pictures and figures only. The gallery has a
  `waiting` demo; the bench lists ten screens of this plan (`bench_screens.dart`, plan 15).
- Goldens, the `fits` cases (plan 10's checks, in the two golden test files): a phone and a tablet, both ways round,
  English at text scale 1.0 and German at 2.0, no overflow and targets of at least 48 points, for the chooser and
  one tap, one tap from a saved picture, the maker with its figure chooser, the stage set editor with the way sheet
  and the add-scene dialog, "stage set from an image", and the story editor with its line sheet and record sheet.
- `/code-review` at medium on the branch (2026-12-31): four findings, all confirmed and fixed. (1) The record
  sheet's drawn level always showed a full bar (an `Align` under tight constraints): it is positioned by the level
  now, with a test at 0, 0.5 and 1. (2) A recorded line was no longer announced as recorded in the editor (the
  line's `Pressable` hides its child from the screen reader): the line carries it as its hint. (3) A sheet with a
  close mark kept the 88 % height cap with the keyboard up, which the old full sheet did not have: with the
  keyboard up a sheet takes all the room left (tested on a 375 × 667 phone). (4) "Create a story" no longer put the
  keyboard's focus on the way used last: `Pressable` and `DrawnTile` take `autofocus`.
- Device tests on the agent's own emulators (Android 34, `kt12_phone` as a Pixel 7 and `kt12_tablet` as a Pixel
  Tablet, cold boot, animations off, `--flavor play`, one build of the suite entry): 21 affected files each; the
  results are in the PR. Found there: `integration_test/dictation_test.dart` built the button without the look's
  scope (now `lookHarnessApp`).
- Size marks: `lib/features/stories/writing` stays at 9,410 lines (mark 9,000; untouched by this plan, its cut is
  plan writer-pipeline's); `lib/features/stories/stage_sets` grew by 39 lines and stays under its mark of 11,000.
  PR #299 (stars) touches `theater` and `stories/writing`: no file of this plan.
- Local gates on the final state (2026-12-31): `dart format` (0 changed), `flutter analyze` (no issues),
  `flutter test` (6,278 passed, 277 skipped: the goldens' comparison, which runs on Linux only; 0 failed),
  `check_boundaries.py` (0 violations; the one `PAST MARK` above), `check_spdx.py` (0), the OKF validator
  (conformant), the device runner's self-test. Device tests, own emulators: phone 21 of 21 and tablet 21 of 21
  passed (`dictation_test` after its harness fix, and `make_story`, `story_trip`, `record_in_place`,
  `manual_adjustment` and `one_tap_story` once more on the build with the review's fixes); the AVDs are deleted.
  The docs' impact check was done by hand on the pages the change touches (design system, five module pages, the
  architecture's note on the shared sheet, the log).
- Intent (remote writes): push `feat/design-stories-editor` (with the coordinator's two notes commits of plan 11
  under it), run `goldens.yml` on the branch, look at the new and changed goldens and commit them, then open the
  pull request. No merge by this session.
- Result: pushed `feat/design-stories-editor` at `9515c0c6`. Goldens: `goldens.yml` run 52888786052 on `9515c0c6`
  wrote 231 pictures: 39 new (this plan's screens) and 16 changed, each looked at. Changed: the eight `comp_steps_*`
  (the running step shows the waiting mark, which at the picture's first moment has not drawn a stroke yet; a dot
  stood there before) and `screen_library_stageSets`, `screen_picture_page`, `screen_stage_set_page` and
  `screen_story_page` (phone and tablet: the role mark on a stage set's figure is drawn, no Material icon). No
  other picture changed.
- Intent (remote writes): push the goldens' commit and open the pull request.
- Result: the goldens' commit pushed (`cb9cb905`); pull request #304 opened
  (https://github.com/AlSherif/kritzel-theater/pull/304). It conflicted with `main` in `docs/log.md` (main had gained
  the picture-zones plan's docs, PR #302): `origin/main` merged into the branch, both log entries kept, pushed as
  `37fe2d56` (docs only from main, so the local gates stand); the body's links point at that head. Runs on
  `37fe2d56`: CI 52890819700, Platform 52890819695, Goldens 52890819691 (CLA 52890816336 passed). Of the 16
  changed goldens the two kinds were looked at on one picture each (`comp_steps_kids_phone`,
  `screen_stage_set_page_kids_phone`), the new ones as local previews and three of the Linux pictures. Handed back
  to the coordinator, who watches CI; not merged by this session.
- After the push, PR #299 merged first and the PR conflicted in `docs/log.md`: the coordinator merged `origin/main` in
  (both sides kept; analyze, the boundary check and the stories, theater and architecture tests, 2,668, pass) and pushed
  `74d6fa79`. Two Android device jobs failed on infrastructure ("Could not copy the pixels" in lighting tests this plan
  does not touch); each passed on a rerun. Merged by the coordinator as PR #304, merge commit `1be861e7`; branch deleted
  remotely and locally.
- Done: PR #304 merged on 2026-12-31 (`1be861e7`). Not to be resumed.

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 8): four ways in "Create a story"; the one-tap screen with its start tiles, figure row, two switches and `StepRow`s; the page "Made together"; the review's "Made from"; the Stage set page; T1's files and tests.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
