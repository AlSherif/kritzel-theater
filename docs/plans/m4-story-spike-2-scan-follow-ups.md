---
type: Plan
title: "M4 · Story spike · 2/4 · Follow-ups from the AI scan"
description: "Three open items from the batch 'AI scan': figures the cut assist made keep a stored 'found by the AI' mark that the figure sheet and the AI results pager show; the flaky speaker-cue test (setState during build in the caption overlay) is fixed at its cause; and better split seeds for figures the local search merged badly are measured on the pencil princesses, kept only if no photo gets worse."
tags: [plan, drawings, theater, ai, cut-assist, flaky-test, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: scan-follow-ups
milestone: M4
batch: "Story spike"
revision: 1
mode: detailed
baseline: 9e7fde4
---
# M4 · Story spike · 2/4 · Follow-ups from the AI scan

Ticket: none. Three open TASKS.md lines under M3 (owner, 2026-12-17: "include the open items"): the missing "found by
the AI" mark (found by plan ai-results-review), the flaky `speaker_cues_test` (found by ci-hardening), and the cut
assist for one local figure the split divides badly (found by ai-cut-assist). Batch plan 2 of 4; builds on plan 1's
folder layout of `drawings` (use the part folders it created). Mode **detailed**: a drift schema bump and a change to
what the review proposes.

## Outcome and scope
1. **"Found by the AI" mark, stored.** A figure saved from the review with `ReviewFigure.foundByAi` keeps that mark;
   the figure sheet and the AI results pager's figure page show the existing sparkle badge "Found by the AI" / "Von der
   KI gefunden". The family can't set it; it stays when the family edits the figure (it records where the cut came
   from, not who named it).
2. **Speaker-cue flake fixed at its cause.** `speaker_cues_test` "glow + bubble, the narrator, then spotlight + band"
   failed twice on Android with "setState() or markNeedsBuild() called during build" on the
   `ValueListenableBuilder<Offset?>` in `lib/features/theater/presentation/caption_overlay.dart` (a listener notified
   while a `LayoutBuilder` builds). Find the notifier that is written during build or layout and move the write out of
   the build phase (e.g. post-frame, or compute the value where it is consumed); no retry or wait added to the test.
3. **Better split seeds, measured.** The cut assist splits a local figure at the AI findings' centres; on the pencil
   princesses the two left girls are divided badly (the left girl's head goes with her neighbour) and the faint child
   is found only as its legs. Try better seeds (several per finding, e.g. along the ink skeleton inside the box, or a
   seed band rather than a point; the executor may try one or two other ideas) in the offline evaluation
   `test/features/drawings/ai_cut_assist_eval_test.dart` (three answer sets). **Keep a variant only if** it raises the
   default model's acceptable actors and **no photo loses** an acceptable actor or item for any of the three answer
   sets (the test already asserts this for the join); otherwise record the numbers and leave the TASKS.md line open
   with them.
- **Non-goals:** no new AI request; no change to the scan's request or the stored analysis format; tap-to-segment stays
  in the offline batch.

## Repository and architecture
- Mark: `ReviewFigure.foundByAi` (`drawings` review domain), set by the cut assist (`cut_assist.dart`); the review's
  save writes figures through `DrawingLibrary`; schema `drawings.sqlite` v10 (`drawings_database.dart`, steps file,
  migration tests with data as in earlier bumps); `Figure` domain type; the badge widget used in the review; figure
  page in `ai_results_pager.dart`, `figure_fields.dart`, `figure_sheet.dart`.
- Flake: `caption_overlay.dart`, the speaker-cue code in `theater/presentation/`; `integration_test/speaker_cues_test.dart`.
- Seeds: `findMerges`/`findJoins` in `finding_match.dart`, `CutAssistRules`, `FigureCutter.separate` (watershed on the
  outline relief, `opencv_figure_cutter.dart`); evaluation numbers in `docs/evaluations/ai-scan.md` "Cut assist".

```mermaid
flowchart LR
  CA["cut assist (foundByAi)"] --> RS["review save (changed: writes the mark)"]
  RS --> DB[("figures.found_by_ai (new, schema 11)")]
  DB --> FS["figure sheet, AI results pager (changed: badge)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Where the mark lives | A column `figures.found_by_ai` (bool, default false), schema 10 → 11, additive migration; exposed on `Figure` as `foundByAi` | Deriving it from the scan record is not possible after the save (the record keeps findings and matches, not which cut came from the box); one column is the smallest change | repo |
| Existing figures | Stay false (no backfill): the mark can't be reconstructed | No data to derive it from | repo |
| Flake fix | At the cause, no test retry; if the cause turns out to be in a test helper, fix the helper | A retry would hide a real build-phase bug on slow devices | CLAUDE.md |
| Seeds | Measured offline only; rule as in Outcome 3 | Same stop condition as plan ai-cut-assist | owner (ai-cut-assist) |

## Tasks
### T1 — Store and show the mark
- Paths: the drawings library and database files (schema 11, steps, generated code), `Figure`, the review save, the
  figure sheet and AI results pager, ARB only if a new string is needed (the badge's strings exist), tests: migration
  test with data, library round trip, widget tests of sheet and pager (phone/tablet, portrait/landscape, de/en),
  `integration_test/ai_scan_test.dart` extended to see the badge after a cut-assist figure is saved.
- Check: `dart run build_runner build` (commit output), `flutter test` affected files.

### T2 — Fix the caption overlay flake
- Behavior: Outcome 2; a widget test that reproduces the build-phase write (e.g. resize during a cue change) fails
  before and passes after the fix.
- Check: the new widget test; `integration_test/speaker_cues_test.dart` on a local Android phone emulator (as plan
  stage-set-drafts did) several times in a row, and on the iPhone simulator once.
- Stop if: the cause can't be found; then report what was ruled out and leave the TASKS.md line open (no blind fix).

### T3 — Seeds
- Behavior: Outcome 3; numbers per variant per photo in `docs/evaluations/ai-scan.md` "Cut assist"; the TASKS.md line
  ticked or narrowed with the numbers.
- Check: `flutter test test/features/drawings/ai_cut_assist_eval_test.dart` (no network).

### T4 — Docs and delivery
- `docs/modules/drawings.md` (the mark, the seeds if kept), `docs/modules/theater.md` if the overlay's rule is worth a
  line, TASKS.md (three M3 lines), `docs/log.md`; batch pipeline (branch `feat/scan-follow-ups`, `/code-review`
  medium, PR, CI green; local iOS: the affected integration files on the iPhone and iPad simulators).

## Verification
All gates; the migration test; the three evaluations unchanged or better; CI green. Owner acceptance: the badge on a
device after a scan with the AI (joins the batch "AI scan" device checks).

## Authority
Repository edits and local checks as listed, local Android emulator and iOS simulators; VCS writes as the batch
pipeline describes. No AI requests, no key. Blocking questions: none.

## Review
Revision 1 — submitted for approval with the batch.

Approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).
