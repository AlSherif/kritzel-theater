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
- 2026-12-30, start: executed on Fable (a design plan). Baseline `06016929` → `557738ea` (`origin/main` `71c3eb32`
  plus four notes and configuration commits of the coordinator's); working tree clean, nothing of the owner's to
  preserve. Since the plan was written main gained plan 10 as built (`PaperScreen`, `PaperCard`, `IconAction`,
  `showNote`, `LinkTile`, `askToLeave`, `LookChoiceTile`, the conversion steps and checks of design system section 10),
  ADR-0041 (domain purity over the compile closure) and the image check (ADR-0042); the plan is adapted to them, each
  adjustment below. No persisted format is touched, no domain or data code, no new dependency, no new sound, 0 USD.
- Adjustment (T3's speed check): the bench of `tool/themes_gallery` has no review case (it lists screens for plan 15),
  so the review's speed is measured by a case of its own, `test/features/drawings/review/review_canvas_speed_test.dart`
  (off unless `KRITZEL_REVIEW_BENCH=1`): a brush stroke of 240 frames over six figures of 300 × 350 working pixels on
  a tablet held upright, seven rounds, the UI thread's time per frame (build, layout, recording the paint; no raster
  time, which only a device measures: plan 15). Before any change, three runs: median 0.322, 0.320 and 0.323 ms.
- Adaptation to plan 10 (all tasks): the screens follow design system section 10's conversion steps: `PaperScreen`
  with the heading's `IconAction`s, `KritzelButton`, `DrawnTile`, `PaperDialog` and `showPaperSheet`, `showNote` in
  the snack bar's place, `themedRoute`, `askToLeave` as it was. Tests find written words by their semantics label
  (`saying`, new in `test/support/finding.dart`, also finds a field's text; `expectWholeHeading` in
  `test/support/whole_title.dart`); the device tests use `saying` and `goBack` of
  `integration_test/support/look_finders.dart`. Material stays for text fields, switches, the review's popup menu
  and the parts' check boxes in "Find parts" (step 6 of the conversion steps). No new icon id was needed, no sound.
- Decision (overlay colours, Decision 1 of the plan): no preset gets a new colour. `OverlayColours.of(preset)` takes
  the preset's strongest colour and the strong colour whose hue is farthest from it, each with an under-stroke (white;
  near-black under a light colour such as the teens' neon green). Choosing the rim by the higher contrast was tried
  and dropped: it put a dark rim under the kids' orange and blue, which sank into a colourful drawing. Figures alternate the two by their number; the selected one is
  filled with a heavier line. Reason: ten outline colours belonged to the old Material palette, and two colours with
  an under-stroke read on every drawing in every preset.
- Decision (components added to `themes`, inside the plan's authority): `OverlayMark`, `OverlayColours`,
  `StickerPiece` (`overlay_marks.dart`), `PaperNote`, `PaperScreen.note` and `PaperScreen.roomyActions` (labelled
  buttons and undo/redo stand beside the heading from 600 points of width, else in a row under it: a phone's heading
  has no room for "Save" beside the title). The neutral mat is `DrawingMat` in `drawings/library/presentation`
  (the drawing's own module; exported from the part's entry), not in `themes`: it is no look.
- T1 done (scan, paper crop, "Find figures" step, "What next"): one written title per step (new strings
  `scanAdjustTitle` "Mark the paper", `scanFindingTitle`, `scanSavingTitle`, `scanDoneTitle`; the title of a photo's
  step stays "Picture n of m"), the instruction as the paper note under the heading (its text unchanged), the photo
  on the mat with half a handle of room on every side so each corner's 56-point hit area lies inside the picture
  area, the handles as drawn rings, the up mark inside the paper (whole after "Turn"); the step's buttons under the
  photo or beside it when wide; with text at 2.0 they take at most 42 % of the height and scroll (else the photo
  had no height left on a phone). "What next" shows its actions as `DrawnTile`s. Checks: `scan_screen_test.dart`
  (with the new paper-step case at text scale 1.0 and 2.0, German), the `fits` cases of
  `test/features/themes/screens/scan_golden_test.dart`.
- T2 done (AI results, consent, "Send to the AI" notice, the report sheet, unknown things): the pager is a
  `PaperScreen`; its bar has "Back" as an icon action below 520 points of width and a secondary button above, the
  page dots drawn (up to 12, else "n / m") and "Next" as the primary action; "Not a figure" is a labelled secondary
  button with the icon `figureNotAFigure` everywhere (one wording, never the icon alone). The consent is a
  `PaperDialog` with "Agree" primary (64 high) and "Not now" secondary (48): the safe choice stays the smaller one,
  as plan 10's dialogs have it. Deviation: the parts overlay keeps its eight own colours (a part must be told from
  seven others, two colours can't), now over a white under-stroke.
- T3 done (review, figure panel, figure chooser's colours): the canvas on the mat, outlines in the overlay colours,
  the split and AI marks as `OverlayMark`s that take no taps (U8), the tools as `DrawnTile`s in a strip (a column
  when held sideways), "Undo", "Redo" and "Save" as roomy actions, the menu's entries with drawn icons, the "saved"
  note through `showNote` (key `reviewSaved` kept). Tablet upright (U34): the canvas has the full width, the tools
  are the bottom strip and the chosen figure's panel a strip of a fixed fifth of the screen's height (fixed, so choosing a
  figure doesn't resize the canvas under the finger). The scissors moment: 600 ms per new figure, staggered by
  120 ms, more than six together in 320 ms, none with reduced motion, no sound (`scissorsMoment`,
  `scissorsStagger`, `scissorsTogether`, `scissorsMostFigures`); what lifts is the figure's own pixels with the
  look's shadow or white rim (`cutOutEdge`). With enlarged text a tool tile grows by the room its two-line label
  needs. Speed (the case above, after): median 0.232, 0.233 and 0.237 ms, so not slower; the first conversion was
  (0.34 ms: every stroke frame repainted the screen's look), fixed by a repaint boundary around the figures' paint.
- T4 done (find parts, the chooser's numbers, U33): a badge sits at its figure's innermost point
  (`MaskShape.innermost`, a 3-4 chamfer distance over the mask) when the figure has room for it, else beside the
  figure on free room with a lead line; badges take no taps. Deviation: the chooser's smallest tap target stays 32
  points, not 48: with 48 the targets of small neighbouring figures overlap and a tap toggles the wrong one
  (`stage_set_from_image_test` showed it); the plan's 48 points hold for every button and handle.
- Screens' goldens and checks (plan 10's "Checks for a converted screen"): `scan_golden_test.dart` holds the goldens
  (scan's first step, paper step, after "Turn", the end, "What next", the AI's results' picture and figure page, the
  consent: phone and tablet in kids; the review: phone, tablet, phone sideways, with a brush, and in the three other
  presets; the paper step in the three other presets) and the `fits` cases (four sizes, English at 1.0 and German at
  2.0, no overflow, targets of 48 or more). All use the made-up picture `beach-day.jpg` and made-up figures. The
  screens are in `tool/themes_gallery/bench_screens.dart`; the new components have a demo `overlay` in the gallery
  and a golden board per preset (`comp_overlay_<preset>`).
- Device tests (own Android emulators, API 34 `google_apis` arm64, profiles `pixel_7` and `pixel_tablet`, cold boot,
  animations off, the settle hook, `--flavor play`, the suite's one APK and one file at a time as CI drives it; the
  AVDs deleted afterwards): the 20 files that touch the converted screens (`scan_test`, `review_test`,
  `ai_scan_test`, `figure_parts_test`, `segmentation_test`, `cut_out_model_test`, `manual_adjustment_test`,
  `stage_set_drafts_test`, `ask_the_ai_again_test`, `ai_settings_test`, `kritzel_ai_test`,
  `stage_sets_from_image_test`, `plates_test`, `item_pages_test`, `one_tap_story_test`,
  `one_tap_from_library_test`, `made_together_test`, `wide_stage_sets_test`, `stage_preview_test`,
  `image_check_test`) pass on the phone and on the tablet. Found and fixed on the way: the AI's results changed
  their layout when the keyboard took height away (the heading in the look is higher than the app bar was), which
  replaced the name field being typed into: the results and the review now choose their layout by the screen's
  shape, not by the room left; the tests' own harness apps (`ai_settings_test`, `kritzel_ai_test`) get the look's
  scope (`lookHarnessApp`); typed reads of `FilledButton` became `actionEnabled`. After the last fixes
  `review_test`, `ai_scan_test` and `stage_set_drafts_test` ran again on the tablet (pass), `scan_test`,
  `review_test`, `ai_scan_test`, `stage_set_drafts_test`, `ai_settings_test` and `kritzel_ai_test` on the phone
  before them (pass); the other files ran on the build before those fixes. iOS: no native change, left to the
  nightly run.
- `/code-review` at medium on `557738ea..HEAD`: three findings, all confirmed and fixed. (1) The figure's sheet on a
  phone had no padding for the keyboard (the name field was covered): padded and scrolling, and the review keeps a
  smallest height under it. (2) The results' "Back / Next" bar stood above the keyboard and took the fields' room
  on a phone held sideways: it hides while the keyboard shows. (3) The new goldens have no pictures yet: written by
  `goldens.yml` on the branch after the push, looked at and committed before the pull request (as plan 10 did).
  Both fixes are tested in the `fits` cases with the keyboard up. Not checked: the results at text scale 2.0 on a
  phone held sideways with the keyboard up (the heading leaves no room there; before the change neither).
- T5 done: `docs/modules/drawings.md` (scanning, canvas, name and look, the chooser), `docs/modules/themes.md`
  (the new components), `docs/design-system.md` sections 9, 10 ("The scan and the review, as built") and 12 (U7,
  U8, U33, U34 built), `TASKS.md` (the line ticked, the owner's checks and two decisions, the chooser's follow-up,
  the note on "Cover the name"), `docs/log.md`. `document-with-okf` as an impact check: no architecture change (no
  module, dependency, port or format), so the architecture document, the ADRs and the diagrams stay; the validator
  reports the bundle conformant. Gates on the final state: `dart format`, `flutter analyze` (no issues), the full
  `flutter test` (passes; goldens are compared on Linux only), `check_boundaries.py` (0 violations; the one `PAST
  MARK`, `stories/writing`, is not this plan's), `check_spdx.py`.
- Intent (remote writes): push `feat/design-scan` (with the coordinator's four commits under it), run `goldens.yml`
  on the branch, commit its pictures after looking at them, push, open the pull request. No merge by this session.
- Goldens: `goldens.yml` run 52849978996 on `40322056` wrote 192 pictures: 30 new (26 screens of this plan, the
  four `comp_overlay_<preset>` boards) and 2 changed (`screen_find_parts_kids_phone`, `_tablet`: the chooser's mat,
  colours and badges inside the figures, with oval masks in place of the harness's blocks); no other picture
  changed. Looked at before the commit. Seen there: in the grown-ups' look both overlay colours are near-black
  (noted for the owner in `TASKS.md`).
- Result (remote writes, 2026-12-30): pushed `feat/design-scan` at `915df75d`; pull request opened (number in the
  hand-back); runs on that head: CI 52851576762, Platform 52851576681, Goldens 52851576689 (a comparison run on the
  pull request), CLA 52851576701 (passed). Not merged by this session; the coordinator watches the runs. This notes
  commit stays local until the next push or the close-out.
- Phone 2/3 failed twice on infrastructure (an emulator dropout, then `lights_weather_test` could not take a screenshot
  on a stalling emulator, "Could not copy the pixels"; not this plan's test, every other file passed); rerun green the
  third time. Merged by the coordinator as PR #301, merge commit `40fcde4b`; branch deleted remotely and locally.
- Done: PR #301 merged on 2026-12-31 (`40fcde4b`). Not to be resumed.

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 7): the scan's end "What next" and the one wording "Not a figure" in the review and the AI results are converted here (one acceptance line, T1's file list).

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
