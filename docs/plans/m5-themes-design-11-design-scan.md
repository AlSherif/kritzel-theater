---
type: Plan
title: "M5 · Themes & design · 11/15 · The look on scanning and review"
description: "Seventh plan of the batch: the scan flow in the new look. Scan with its steps, the paper crop with drawn corner handles, the review with its canvas, tools and figure panel, the AI results pager, find parts and the figure chooser. The scissors moment when a figure is cut. Solves U7, U8, U33 and U34."
tags: [plan, themes, design, drawings, scanning, review, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: design-scan
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 11/15 · The look on scanning and review

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 11. Inputs: the [design system](../design-system.md)
(sections 9, 10 and 12), plans 1 to 10 as delivered (plan 10's "Conversion steps for a screen" and "Checks for a
converted screen" hold here), the [usability review](../evaluations/usability-review.md) (U7, U8) and the
[UI/UX exploration](../evaluations/ui-exploration-story-spike.md) (U33, U34).

Mode **detailed** by size and by the canvas work (hit areas, overlays on a drawing). No diagram: screens take
existing components; no new flow or boundary.

**When and where:** after plan 10 is merged; worktree `../kritzel-theater-next`, branch `feat/design-scan`. Open
layout questions go to a session running on Fable, as in plan 10.

## Outcome and scope
- **Outcome:** from "Scan a picture" to the saved figures, every screen of `drawings` is in the look, and four
  layout findings are gone.
- **Acceptance:**
  - scan: one `ScreenHeading` per step with the step's own title (never the fallback "Scan picture" during work),
    the instruction as a paper note under the heading (U7);
  - paper crop: the corner handles are drawn marks in the medium with a hit area of at least 48 points that lies
    inside the picture area and never under the instruction; after "Turn" the up mark is whole (U7);
  - review: indicators (the split mark, counts, states) are drawn marks without a paper piece and take no taps;
    whatever acts is a `KritzelButton` or `DrawnTile` (U8); on a tablet in portrait the tools are a bottom strip and
    the canvas takes the width (U34);
  - find parts: a number badge is anchored inside its own figure's outline, with a lead line when the figure is
    smaller than the badge (U33);
  - revision 2: the scan ends on "What next" (plans 7 and 8) as `DrawnTile`s with drawn icons; "Not a figure"
    is one `KritzelButton` wording in the review, the AI results and the Picture page, never an icon alone;
  - the drawing itself is never tinted, textured or framed by the theme: the canvas shows the photo on a neutral
    mat (light themes: paper; Nachtmarker: a dark grey mat with a thin light edge);
  - when a figure is cut, a dashed line runs along its outline in the medium and the figure lifts with the theme's
    shadow or sticker edge; with reduced motion it is simply shown cut;
  - the checks of plan 10, "Checks for a converted screen"; the review's brush, lasso and cut keep their frame
    times: the bench's review case is not slower than before the plan (measured before T3 and after).
- **Non-goals:** the "Cover the name" step and the suggestion to turn a sideways photo (their own `TASKS.md` lines,
  before the beta; this plan leaves the scan's step list open for them and draws the sticker piece they will
  use); a live camera preview; any change to cutting, masks or the AI scan.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Canvas overlays | Handles, outlines, badges and the dashed cut line are painted by the review's and the crop's own canvas code with `themes/media`'s painter for the stroke; their geometry stays in `drawings` | The geometry is the review's rule; only the stroke is the look | ADR-0031 |
| 2. Colours on a drawing | Overlay strokes use the preset's two strongest palette colours with a dark or light under-stroke, so they read on any drawing | A child's drawing can have any colour | design system §8 |
| 3. The scissors moment | Once per newly cut figure, at most 600 ms, skipped when more than six figures are cut at once (then they lift together) | FIRST_DRAFT "Scissors moment"; a scan with many figures must not take long | FIRST_DRAFT |
| 4. Tools on a phone | The review's tool row stays at the bottom, as `DrawnTile`s with labels; no change of what the tools do | Out of scope | scope |
| 5. Speed | The canvas repaints as today; the look adds no per-frame painter work while a brush moves (overlay strokes are cached pictures) | TASKS: review tools run on the UI isolate; no extra load | TASKS.md |

## Tasks
### T1 — Scan and paper crop
- `lib/features/drawings/scanning/presentation/` (`scan_screen`, `find_figures_step`, `paper_crop_screen`,
  `corner_editor`), the scan's end "What next"; U7.
- Check: plan 10's checks; a widget test of the corner handles' hit areas and of the up mark after "Turn" at phone
  portrait in German; `scan_test.dart`, `segmentation_test.dart`.

### T2 — AI results and consent surfaces
- `drawings/ai_scan/presentation/` (`ai_results_pager`, `ai_scan_widgets`, `figure_assessment_widgets`,
  `figure_parts_widgets`, `parts_overlay`), and the surfaces of `ai_access` the scan opens
  (`gateway/presentation/consent_dialog`, `ai_send_notice`, `ai_limit_message`, `ai_problem_message`).
- Check: plan 10's checks; `ai_scan_test.dart`, `stage_set_drafts_test.dart`.

### T3 — Review and the figure chooser
- Measure the bench's review case first. `drawings/review/presentation/` (`review_screen`, `review_canvas`,
  `figure_panel`, `figure_thumb`, `drawing_figure_chooser`, `cut_out_model_licence`); U8, U34; the scissors moment.
- Check: plan 10's checks; a widget test of the tablet portrait layout; the bench again; `review_test.dart`,
  `cut_out_model_test.dart`, `manual_adjustment_test.dart`.

### T4 — Find parts
- `drawings/library_tabs/presentation/find_parts_screen.dart`; U33.
- Check: plan 10's checks; a widget test with two touching made-up figures; `figure_parts_test.dart`.

### T5 — Docs and delivery
- `docs/modules/drawings.md` where a screen's structure changed, the design system (section 12: U7, U8, U33, U34
  solved), `TASKS.md` (the findings; a note on the "Cover the name" line that its slot and sticker piece exist),
  `docs/log.md`.
- Batch pipeline; next branch `feat/design-stories-editor`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. Deferred to the owner: one scan from the
camera to saved figures on the iPhone and on the iPad in portrait, in the kids' and the teens' look.

## Authority
Repository edits in `lib/features/drawings/**/presentation/**`, `lib/features/ai_access/gateway/presentation/**`,
`lib/features/themes/**` (icon ids, small component fixes), `assets/themes/icons/**`, `lib/core/l10n/*.arb`,
`tool/themes_gallery/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No domain or data code, no
format, no new dependency, no AI spend (the AI scan's tests use the fake). VCS writes as the batch pipeline
describes. Blocking questions: none.

## Execution notes (nonbinding)

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 7): the scan's end "What next" and the one wording "Not a figure" in the review and the AI results are converted here (one acceptance line, T1's file list).

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
