---
type: Plan
title: "M3 · AI scan · 4/7 · The AI's boxes help the cut (cut assist)"
description: "Figures the AI found but the local search missed are cut out on the device inside their box (GrabCut from the rectangle, limited to ink), and a local figure that holds several AI figures is split at their centres with the existing watershed; both appear in the review marked 'found by the AI' with the AI's name and role. Masks never come from the AI. Measured offline on the six real photos with the recorded answers of plan 2."
tags: [plan, drawings, ai, segmentation, grabcut, review, evaluation, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: ai-cut-assist
milestone: M3
batch: "AI scan"
revision: 1
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 4/7 · The AI's boxes help the cut (cut assist)

Ticket: none. TASKS.md, M3: "AI scan returns a rough box per figure as a seed for the local cut (masks stay local)" and
the owner's decision of 2026-12-15: the AI scan helps with cutting, the cut itself stays on the device. Batch plan 4 of
6; builds on plan 2 (findings with boxes, the evaluation's recorded answers) and plan 3 (stored analysis with unmatched
findings, `finding_match.dart`, the review taking an analysis). Mode **detailed**: changes what the review proposes on
every analysed drawing; quality has to be measured, not assumed.

## Outcome and scope
- **Outcome:** in the review of an analysed drawing, AI findings without a local figure become figures cut inside their
  box, and local figures holding several findings are split; each is marked "found by the AI", carries the finding's
  name, role and "makes sounds", and can be removed or refined with the existing tools. An existing analysed drawing
  offers "Cut out the N figures the AI found" from its summary and its menu.
- **Acceptance:** on the six real photos, with the default model's recorded answers, the share of actors at
  *acceptable* (IoU ≥ 0.6 against `expected.json`, as in `real_photos.dart`) rises compared with the local presort
  alone, and no photo loses an actor it had; the numbers are in `docs/evaluations/ai-scan.md`. Unit, widget and
  integration tests; CI green.
- **Non-goals:** no new AI request (all from the stored analysis); no learned segmentation (tap-to-segment stays in the
  offline batch after M4); no change to masks of figures the family already saved, except through the family's own
  "Cut more" review.

## Repository and architecture
- `FigureCutter` (`review_ports.dart`): `prepare`, `refineEdge(image, mask)` (GrabCut with `GC_INIT_WITH_MASK`,
  `opencv_figure_cutter.dart`), `separate(image, figure, seeds)` (marker watershed on the outline relief), `cutOut`,
  `readMask`. Presort: `PresortRules` and `ReviewSession` in `review.dart`; the ink map from the segmenter.
- Plan 3: `StoredAnalysis.unmatchedFindings`, `finding_match.dart` (one-to-one), the review taking an analysis.
- Recorded answers: `docs/evaluations/ai-scan/<model-slug>/<photo>.json` (plan 2); ground truth and metrics in
  `test/support/real_photos.dart`.

```mermaid
flowchart LR
  F["unmatched finding (box)"] --> B["FigureCutter.cutInBox (new): GrabCut from the rectangle, AND ink, largest part"]
  M["local figure holding 2+ findings"] --> S["FigureCutter.separate (existing), seeds = finding centres"]
  B --> R["ReviewFigure, foundByAi, name and role from the finding (changed)"]
  S --> R
  R --> V["review screen (changed: mark, remove, refine)"]
```

## Decisions
1. **`FigureCutter.cutInBox(ReviewImage image, NormRect box) → Mask?`** (new port method): GrabCut initialised with the
   rectangle (`GC_INIT_WITH_RECT`, the box grown by 4 % per side, clamped), foreground AND the segmenter's ink map
   dilated by 2 px, the largest connected part; null if that part is under 15 % of the box area or touches more than
   three box sides along their full length (a background band). Through the `opencv_memory.dart` helpers, off the UI
   isolate.
2. **Merges (`finding_match.dart`, extended):** a local figure is a merge when it holds the centres of two or more
   findings whose boxes each cover less than 70 % of the figure's box; it is split with `separate` and the parts are
   matched one-to-one to those findings (by centre).
3. **Order in the review's presort:** local auto-found figures → merges split → matching (plan 3) → cut-in-box for the
   rest. Findings with role `fixed` are cut only if no local background element covers their centre (a sun the
   presort dropped is useful; a second copy of the ground is not).
4. **Marking:** `ReviewFigure.foundByAi` (shown as a small sparkle badge with a tooltip "found by the AI"); saved
   figures keep no such flag (after saving they are ordinary figures; the scan record knows which finding they came
   from).
5. **Measuring (`test/features/drawings/ai_cut_assist_eval_test.dart`, runs in `flutter test`, no network):** for each
   real photo, local presort alone vs presort + assist with the recorded answers of the confirmed default model;
   counts of actors and items at ideal (0.7) and acceptable (0.6); writes the table into
   `docs/evaluations/ai-scan.md` ("Cut assist") and a line into `docs/evaluations/tap-to-segment.md` (the baseline the
   offline spike must beat). If the recorded answers are missing (plan 2 not run), the test is skipped with a message.
   Tuning of Decision 1's thresholds against this test is allowed and recorded; the thresholds stay constants in one
   place.

## Tasks
### T1 — `cutInBox` and merges
`review_ports.dart`, `opencv_figure_cutter.dart`, `finding_match.dart`; unit tests on synthetic sheets (a figure the
presort misses, two touching figures, a background band refused).
### T2 — Review presort with assist
`review.dart`, `review_controller.dart`, `review_screen.dart`, strings; tests for the order and the marking; widget
tests at four sizes, both languages.
### T3 — Existing drawings
The plan-3 summary and the image menu offer "Cut out the N figures the AI found" (`drawingCutAiFound`), which opens
the review in "Cut more" mode with only those proposals; integration test in `integration_test/ai_scan_test.dart`
(fake analyzer) for a new photo and an existing image.
### T4 — Measuring
The evaluation test and the docs tables (Decision 5).
### T5 — Docs
ADR-0017 amendment (cut assist), `docs/modules/drawings.md`, `TASKS.md` (tick the rough-box line with this plan's link;
the tap-to-segment lines get the new baseline), `docs/log.md`.
### T6 — Delivery
Branch `feat/ai-cut-assist`; batch pipeline; close-out onto `feat/ai-results-review`. Local iOS: the affected
integration files on the iPhone and iPad simulators.

## Verification
Local gates, `flutter test` (includes the stress test of `opencv_memory` and the new eval test), integration files on
Android and the iOS simulators, CI `checks`, `platform`.

## Authority
Edits to the paths in T1–T5 and adjacent tests. No dependency changes, no network. Batch pipeline for VCS. Stop if the
measurement shows the assist makes the real photos worse overall and no threshold fixes it: report the numbers and
ask the owner whether to ship it off by default.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/ai-cut-assist` from origin/main 7b9332e (plans 1–3 merged as PRs #78, #79, #81; CI PR #80) with plan 3's three close-out commits. Files changed before the first edit: none. Adapted to plan 3: findings without a box match nothing; plates are not matched; the stored record's `unmatchedFindings` are the open findings.
- Answers used for the evaluation: the confirmed default `meta/muse-ember-1.1` @minimal (scan format 2, the confirmation run of 2026-12-16, kept locally until now: committed as `docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/`, asserted), and reported: `meta/muse-ember-1.1:free` @minimal (round 2, the same model) and `anthropic/claude-haiku-5.5` @medium (confirmation run, committed as `…/anthropic-claude-haiku-5.5-medium/`). The third recommended model's paid sibling `meta/muse-ember` is no longer recommended; left out.
- T1 done: `FigureCutter.cutInBox` (port), `cutInBoxSync` in `opencv_figure_cutter.dart` (GrabCut from the grown box on a crop around it, AND the segmenter's `inkMap` dilated 2 px, closing, the largest outer contour filled; null under 15 % of the box, along all 4 sides of the grown box, or without background), `findMerges` in `finding_match.dart`, `domain/cut_assist.dart` (`CutAssistRules`, `grownBox`, `assistCut`), `ReviewFigure.foundByAi`. Tests: `cut_assist_test.dart` (5, incl. two touching figures split with OpenCV), `findMerges` (3), `cutInBox` (5). Decisions after measuring (eval test, T4 numbers): (a) a merge is split with `separate` at the finding centres **inside the findings' grown boxes**, the rest of the figure (fence, ground) stays a figure of its own, and parts are matched to findings with `matchFindings` (the plan's whole-figure watershed pulled fences into the animals: 3/18 acceptable; boxed: 10/18); (b) **one** finding covering < 70 % of a figure's box makes it a merge, not two (the cat with its ground, the girl with the furniture: 13 instead of 10 of 18); (c) a background finding whose centre lies on a local background element neither splits it nor is cut (the plan's rule for the cut in the box, also for merges: else the ground is split by its own smaller box); (d) a cut in the box that is a figure already there (IoU ≥ 0.8) is left out; (e) the cut fills an outline's holes only when the box encloses it (a box cutting the outline open leaves a ring; measured acceptable). Box growth 0.04 kept (0 and 0.08: 12 and 10 of 18). Tried and dropped: GrabCut-in-box for merge members (11/18), the better of both by box agreement (12/18, 3× slower).
- T2 done: `review_controller.dart` (`_withAnalysis` runs `assistCut` with the stored record's open findings, in "Edit", "Cut more" (saved figures as `others`) and "Find figures again"), `review_canvas.dart` (sparkle badge `aiBadge-<key>` at the box's top left, tooltip "Found by the AI"), `review_screen.dart` (hint for a selected AI figure, before the split hint), strings `reviewFoundByAiBadge`, `reviewHintFoundByAi` (de + en). Tests: the review with the cut assist at four sizes × de/en (merge split, cut in the box, badges and tooltips, hint, delete, save; the removed finding stays open in the record), a session test for the mark; plan 3's review tests now tell the fake cutter that nothing is drawn where their third finding is. Decision: the mark stays through the family's edits (merge keeps the largest's) and is not saved (Decision 4).
- T3 done: `StoredAnalysis.findingsToCut` (open findings with a box), `ReviewController`/`FigureReviewScreen.aiFoundOnly` (a "Cut more" round proposing only figures that show one of the AI's open findings: cut in its box, split off, or a new local figure matching it), `cutAiFound` in `ai_scan_widgets.dart`; the image menu's `drawingCutAiFound` tile and the analysis result's `aiAnalyzeCutFound` button ("Cut out the N figures the AI found", de + en, N = open findings with a box). Tests: image menu and result at phone size en/de, the round at four sizes × de/en, `integration_test/ai_scan_test.dart` (c): the fake AI sees the first figure as two → split and marked on the device; one deleted → offered again from the menu. Decision: the German "Cut more" save label "Figuren hinzufügen" → "Hinzufügen" (the review's app bar overflowed by 82 px on a phone in portrait; found by the new de test, older than this plan).
- T4 done: `test/features/drawings/ai_cut_assist_eval_test.dart` (in `flutter test`, ~10 s; asserts for the default: more actors acceptable than the presort alone, none acceptable before lost; skipped with a message without the default's answers; `KRITZEL_EVAL_DETAILS=1` adds per-finding lines and overlays in `build/eval/cut-assist/`), the recorded answers of the default and of Haiku @medium committed, `docs/evaluations/ai-scan.md` ("Cut assist", first in the findings), `docs/evaluations/tap-to-segment.md` (the new baseline). Numbers (default model): actors acceptable 2 → 13 of 18, ideal 2 → 10, items acceptable 8 → 20 of 36, ideal 7 → 18; proposals 32 → 67. Free variant 11/18, Haiku 12/18. Stop condition not hit.
- T5 done: ADR-0017 second amendment (the cut assist: where, merges, cut in box, marking, later; deviations), `docs/modules/drawings.md` (layout, structure table, "The AI scan": the cut assist), `TASKS.md` (cut-assist line ticked with the numbers — the rough-box line was already ticked by plan 2 —, tap-to-segment lines with the new baseline, follow-up "Cut assist for a figure the local search split too finely"), `docs/log.md`. OKF validator: conformant (2 known warnings).
- Gates (2026-12-17, before the review fixes): `dart format` clean, `flutter analyze` no issues, `dart run build_runner build` no change, `check_boundaries` 0 violations, `check_spdx` 0 missing, `check_licenses` allowlisted only, OKF validator conformant (2 known warnings), full `flutter test` 1466 passed, 1 skipped, 2 failed: `drawing_figure_chooser_test` "numbers and outlines every cut-out" (tablet landscape/portrait) expected 3 mask reads, got 0, while the code review and two simulators ran beside it; passes alone (4/4), file untouched by this branch: a load flake. After the fixes: analyze clean, the affected files (cut_assist, review_screen, ai_scan, images_tab, drawing_figure_chooser) 129 passed.
- Code review (`/code-review` medium on the branch; a first run reviewed the main checkout's last merge by mistake and was discarded): 2 findings, both confirmed and fixed: (1) a failing split or cut (OpenCV outside the guarded GrabCut, a lost isolate) failed the whole review load → `_withAnalysis` falls back to `withFindings`, so the assist only adds (test: a throwing cutter still loads, names kept); (2) "Cut out the N figures the AI found" counted background findings that "Cut more" never cuts (on a saved background figure) → `findingsToCut({background})` and `aiFoundToCut` (saved fixed figures' boxes), used by the image menu and the analysis result (unit test). Left as is (listed in the PR): a finding whose cut fails (too small, the whole box) stays open and offered; recording "gave up" findings would change the persisted record.
- Push intent: `git push -u origin feat/ai-cut-assist`, then the PR.
- PR: https://github.com/AlSherif/kritzel-theater/pull/83 (head 3cd1b68; runs: CI 49953618248, Platform 49953618434, CLA 49953618401 completed). Local iOS after the review fixes (code of 06b91a0 = head): `ai_scan_test` and `review_test` passed on iPhone 18 Pro and iPad Pro 13-inch (iOS 27.2); simulators shut down. Waiting for CI; not merged.
- Owner decision (2026-12-17, through the coordinator, PR #83 open): the cut assist also joins a figure the local search split into several pieces ("Go for it, evaluate the results"); all 5 actors still missed (the pencil princesses) are over-split. Added before the merge: a join step (domain, unit-tested), evaluated with the same three answer sets per photo before and after; stop condition per photo; docs; rebase onto main (#82).
- Join done (owner's decision): step 0 of `assistCut` (before the split, so a join is never split and a split part never joined): `findJoins` (domain, `finding_match.dart`): fresh figures lying ≥ 80 % inside an open finding's grown box, two or more, whose box together overlaps the finding by IoU ≥ 0.5 and ≥ 0.1 more than the best piece, none another finding's better match (IoU ≥ 0.3); each piece once, best first. The pieces' pixels inside the grown box become one figure with the finding, marked found by the AI; what lies outside stays a figure of its own (kept-part rule) or goes with the join. Saved figures, plates, figures with a finding untouched. Evaluation (`ai_cut_assist_eval_test` now runs each answer set without and with the join and asserts for the default that the join makes no photo worse): default actors acceptable 13 → 15/18 (ideal 10 → 12), items unchanged 20/36 (18 ideal); free 11 → 13; Haiku 12 → 14; only the princesses change (default 0 → 2/5: the two large princesses), no photo worse for any model. Variants: unclipped union 14/18 (the large princess held the child's seed); clipped to the grown box 15/18 (kept); a second join pass for the rests: no change (dropped); inside 0.6/0.9, IoU 0.4/0.65, gain 0.05: same; gain 0.2: 14/18 (default), Haiku 12; split seeds in the box's upper third instead of its centre (for the two left girls): princesses 3/5 but family 5 → 4 and items 20 → 18 (dropped). Still missed: the two left girls (one figure split badly between them by the watershed: the left girl's head goes with her neighbour) and the faint child; follow-up.
- Join code review (`/code-review` medium on 469c151 and edf4c85): 2 findings, both confirmed and fixed: (1) a piece holding another finding's centre was joined and then never split (two overlapping figures after the box cut) → such a piece is not joined, the split takes it apart; (2) the 'another finding's better match' check saw only open findings, and presorted background pieces could join an actor → `findJoins` checks all findings (`open` says which join), and a background piece joins only a background finding. Tests added; evaluation unchanged (15/18). Gates after the join: format, analyze, build_runner (no change), boundaries, SPDX, licences, OKF validator; full `flutter test` 1475 passed, 1 skipped (before these two fixes; afterwards the affected files pass). iOS not rerun: the join changes only the domain's proposals, not the UI. Push intent: `git push` of feat/ai-cut-assist (merge of main #82/#84 instead of a rebase: the branch is published).
- Pushed 88613d9; PR #83 body refreshed (links at 88613d9). Runs on 88613d9: CI 49958928306, Platform 49958928322 (in progress), CLA 49958925237 (success); the runs on 3cd1b68 had passed (CI 49953618248, Platform 49953618434). Not merged.
- Merge intent: `gh pr merge 83 --merge` (CI green on 88613d9).
- Merged: PR #83 with merge commit 3736bbc (2026-12-17), after CI and Platform passed on 88613d9 (runs 49958928306, 49958928322).
- Done: ready-for-review → merged as PR #83 (3736bbc), 2026-12-17; the owner's device acceptance of the cut assist (real drawings, own key, phone and tablet) is open. Not to be resumed.
