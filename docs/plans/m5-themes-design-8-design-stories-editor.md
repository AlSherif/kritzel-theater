---
type: Plan
title: "M5 · Themes & design · 8/11 · The look on story making and the editors"
description: "Eighth plan of the batch: the stories' screens in the new look. 'Create a story', the one-tap ways, 'Make a story' and its review, translation, the stage set editor and 'stage set from an image' with the way sheet, the add-scene dialog, 'What the AI asked for', and the story editor with its record sheet and figure chooser. Solves U12."
tags: [plan, themes, design, stories, editor, audio, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-stories-editor
milestone: M5
batch: "Themes & design"
revision: 1
mode: detailed
baseline: 1463e105
---
# M5 · Themes & design · 8/11 · The look on story making and the editors

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 8. Inputs: the [design system](../design-system.md)
(sections 9, 10 and 12), plans 1 to 7 as delivered (plan 6's "Conversion steps for a screen" and "Checks for a
converted screen" hold here), the [usability review](../evaluations/usability-review.md) (U12).

Mode **detailed** by size (about 35 presentation files in three modules). No diagram: screens take existing
components; no new flow or boundary.

**When and where:** after plan 7 is merged; worktree `../kritzel-theater-next`, branch
`feat/design-stories-editor`. Open layout questions go to a session running on Fable, as in plan 6.

## Outcome and scope
- **Outcome:** every screen of `stories` and `editor` and the record sheet of `audio` is in the look.
- **Acceptance:**
  - "Create a story": the three ways as `DrawnTile`s with drawn icons; the one-tap progress as a heading that is
    written while the story is written (it repeats its last stroke gently while waiting; still with reduced motion);
  - "Make a story" and the story review: the wish field and the dictation button on a paper note, the modifiers as
    paper chips, the script's lines in the reading font, the audience chip of plan audience-setting kept;
  - the stage set editor: the canvas on a neutral mat as in plan 7, the tool row and panels as components; the stage
    stays 16:9 and unthemed;
  - the way sheet (U12): a drawn preview strip that repeats the chosen tile three times, no tile preselected, the
    length shown as a row of small stage frames ("1 stage set long" as one frame) with its label;
  - the story editor: scenes and lines on paper, the record sheet's button and level as drawn components, undo and
    redo as drawn icons;
  - the checks of plan 6, "Checks for a converted screen".
- **Non-goals:** the theater and "Try on stage" (plan 9); any change to writing, formats, validation or the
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
- `lib/features/stories/one_tap/presentation/` (`create_story_screen`, `one_tap_screen`).
- Check: plan 6's checks; `one_tap_story_test.dart`, `one_tap_idea_test.dart`.

### T2 — Make a story, review, translation, AI wishes
- `stories/maker/presentation/` (`story_maker_screen`, `story_review_screen`, `translate_story_screen`,
  `writing_widgets`, `library_trip`), `stories/ai_wishes/presentation/ai_wishes_screen.dart`; `audio`'s
  `dictation/presentation/dictation_button.dart`.
- Check: plan 6's checks; `make_story_test.dart`, `story_trip_test.dart`, `ask_the_ai_again_test.dart`,
  `dictation_test.dart`, `ai_wishes_test.dart`.

### T3 — Stage sets
- `stories/stage_sets/presentation/` (`stage_set_editor_screen`, `editor/*`, `stage_set_from_image_screen`,
  `stage_set_from_images`, `screen_chooser`, `stage_set_path` with the way sheet, `add_scene_dialog`,
  `background_figures`, `stage_set_canvas`, `show_stage`); U12.
- Check: plan 6's checks; a widget test of the way sheet (preview repeats, nothing preselected);
  `stage_sets_from_image_test.dart`, `wide_stage_sets_test.dart`, `stage_set_drafts_test.dart`.

### T4 — The story editor and the record sheet
- `lib/features/editor/presentation/` (`story_editor_screen`, `figure_chooser_sheet`),
  `lib/features/audio/recordings/presentation/record_sheet.dart`.
- Check: plan 6's checks; `record_in_place_test.dart`, `manual_adjustment_test.dart`.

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

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.
