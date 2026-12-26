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

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 8): four ways in "Create a story"; the one-tap screen with its start tiles, figure row, two switches and `StepRow`s; the page "Made together"; the review's "Made from"; the Stage set page; T1's files and tests.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
