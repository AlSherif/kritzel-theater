---
type: Plan
title: "M4 · Story spike · 2/4 · Follow-ups from the AI scan and its review"
description: "Three open items from the batch 'AI scan': figures the cut assist made keep a stored 'found by the AI' mark that the figure sheet and the AI results pager show; the flaky speaker-cue test (setState during build in the caption overlay) is fixed at its cause; and better split seeds for figures the local search merged badly are measured on the pencil princesses, kept only if no photo gets worse. Revision 2 adds the architecture review's A8 (no overwriting of records a newer app version wrote), A3 (the gateway never drops an answer for a long text: per-field limits), A5 (shared AI helpers in ai_access) and the owner's cost gate for paid requests (A7: off by default, a daily limit)."
tags: [plan, drawings, theater, ai_access, ai, cut-assist, flaky-test, evaluation, parent-gate, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: scan-follow-ups
milestone: M4
batch: "Story spike"
revision: 2
mode: detailed
baseline: 2f1355f
---
# M4 · Story spike · 2/4 · Follow-ups from the AI scan and its review

Ticket: none. Three open TASKS.md lines under M3 (owner, 2026-12-17: "include the open items"): the missing "found by
the AI" mark (found by plan ai-results-review), the flaky `speaker_cues_test` (found by ci-hardening), and the cut
assist for one local figure the split divides badly (found by ai-cut-assist). Batch plan 2 of 4; builds on plan 1's
folder layout of `drawings` (use the part folders it created). Mode **detailed**: a drift schema bump and a change to
what the review proposes.

Revision 2 (owner, 2026-12-17): the [architecture review of the batch "AI scan"](../evaluations/architecture-review-ai-scan.md)
adds A8, A3 and A5 ("plan fixes for all findings as proposed"), and the owner decided A7: "the parent gate only as a
default off setting. You can switch it on and set a daily limit that triggers it." A3 and A5 come before the story
spike (plan 3), whose prototype writer uses the shared helpers and the per-field limits.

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
4. **No overwriting of newer records (A8).** Plan figure-parts guarded figure and drawing descriptions written by a
   newer app version; do the same for the scan record (`drawing_analyses`), the parts record (`figure_part_analyses`)
   and the stage set description (`stage_set_descriptions`, `stories`): a write over a row whose format version is
   newer than the app understands is refused (`StateError` → the existing "That didn't work" message), never applied.
5. **Never drop an answer for a long text (A3; the owner's never-cut rule).** Today `output_check.dart` rejects a whole
   paid answer when one string exceeds `maxOutputStringLength` (500) or the answer exceeds `maxOutputBytes` (64 KiB),
   so the 1,000-character stored limits can never be reached. New rule: the request carries its own per-field limits
   (the **stored** limits, e.g. from its JSON schema's fields or an explicit map), which are higher than what the
   schema **asks** the model for; the gateway rejects only a string over its field's stored limit (or a default stored
   limit of at least 4,000 characters for unnamed fields) and an answer over a raised byte cap (e.g. 256 KiB); nothing
   is cut. The scan, parts and stage set requests pass their stored limits. Unit tests for each case; the
   `PolicyGateway` contract tests updated.
6. **Shared AI helpers (A5).** The failure mapping (`AiFailure` → the consumers' error types and messages), the
   portable JSON schema builder (with a central check that a schema uses only the portable subset: no
   `maxLength`/`maxItems`/nullable types, placeholders instead) and the answer reading (strings, numbers, tag lists:
   one rule for objects inside tag lists — keep them, as `drawings` does) move into `ai_access` as small helpers
   exported from its barrel; `drawings` and `stories` use them and their copies go. Behaviour stays as `drawings` has
   it where the copies differ (record the differences found).
7. **Cost gate (A7, owner's decision).** In the AI settings (behind the parent gate): a switch "Ask a parent before
   paid requests" / "Vor kostenpflichtigen Anfragen Eltern fragen", **off by default**; when on, a daily limit in USD
   (default 0.50, adjustable). Before a paid send (any model not ending in `:free`), if today's spend plus the send's
   estimated cost exceeds the limit, the parent gate shows (the existing `lib/core/widgets/parent_gate.dart`); passing
   it allows this one action. Today's spend is the sum of the costs the provider reported (`AiUsage.costUsd`, else the
   estimate) of today's requests, kept on the device as a number per day only (no prompts, no images, no model names
   logged; the hard rule "no logging" stays). Free models never trigger it. The check lives in `ai_access` (domain
   rule + a port for the day's total), called where the send notice is shown today, so every consumer gets it.
- **Non-goals:** no new AI request; no change to what the requests ask the model (prompts, schemas' fields) or to the
  stored analysis format; tap-to-segment stays
  in the offline batch. The parent gate stays the press-and-hold gate (turning it into a code or a maths question is a
  later task, TASKS.md M5).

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

- AI access: `ai_access/domain/output_check.dart` (`maxOutputBytes`, `maxOutputStringLength`),
  `policy_gateway.dart`, `ai_request.dart`, `ai_result.dart` (`AiUsage.costUsd`, `AiCostEstimate`),
  `presentation/ai_send_notice.dart`, `ai_settings_screen.dart`, `data/model_settings.dart` and `consent_store.dart`
  (where settings live today); the consumers' copies: `drawings` `ai/answer_reading.dart`, `scan_request.dart`,
  `parts_request.dart`, the failure mapping in the runs; `stories/data/ai/stage_set_request.dart` and its analyzer.
  The review report has the file:line evidence for A3, A5 and A8.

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

### T4 — A8: refuse writes over newer records
- Behavior: Outcome 4. Paths: the drawings library (scan and parts records), `stories` stage set library and its
  description codec; tests with a row carrying a newer format version for each.
- Check: the affected unit and widget tests.

### T5 — A3: per-field limits, nothing dropped
- Behavior: Outcome 5; ADR-0016 (or ADR-0005) amended with the new output rule; `docs/modules/ai_access.md`.
- Check: unit tests (a 900-character name in a field with a 1,000 limit passes; 1,001 is rejected; an unnamed field
  uses the default; a 100 KiB answer passes); the scan and stage set request tests show their limits.

### T6 — A5: shared helpers
- Behavior: Outcome 6; the copies removed; `docs/modules/ai_access.md` lists the helpers.
- Check: `flutter test` (the scan, parts and stage set request/response tests unchanged in outcome), boundary check 0;
  `flutter test test/eval/ai_scan_eval_dry_run_test.dart` still passes.

### T7 — A7: cost gate
- Behavior: Outcome 7; ARB strings de/en; FIRST_DRAFT.md ("AI access") records the owner's decision; CLAUDE.md
  "Targets" sentence on the parent gate says "costs (opt-in daily limit)".
- Paths: `ai_access` domain (the rule), data (the day's total), presentation (setting, the check before the send
  notice), consumers only if the send path needs a call.
- Check: unit tests of the rule (off; on and under; on and over; free model; day change); widget tests of the setting
  and the gate before a send (phone/tablet, portrait/landscape, de/en); `integration_test/ai_scan_test.dart` (or the
  AI settings test) extended: switch on with a tiny limit, a send asks for the gate.

### T8 — Docs and delivery
- `docs/modules/drawings.md` (the mark, the seeds if kept), `docs/modules/theater.md` if the overlay's rule is worth a
  line, `docs/modules/ai_access.md`, `docs/modules/stories.md` (A8), TASKS.md (three M3 lines; a new M5 line: "Parent
  gate as a code or a maths question instead of press-and-hold (owner, 2026-12-17)"), `docs/log.md`; batch pipeline (branch `feat/scan-follow-ups`, `/code-review`
  medium, PR, CI green; local iOS: the affected integration files on the iPhone and iPad simulators).

## Verification
All gates; the migration test; the three evaluations unchanged or better; CI green. Owner acceptance: the badge on a
device after a scan with the AI (joins the batch "AI scan" device checks); the cost gate switched on with a small
limit on a phone.

## Authority
Repository edits and local checks as listed, local Android emulator and iOS simulators; VCS writes as the batch
pipeline describes. No AI requests, no key. Blocking questions: none.

## Review
Revision 1 — submitted for approval with the batch.

Revision 2 (2026-12-17) — adds the architecture review's A8, A3 and A5 and the owner's cost gate (A7).

Revision 1 approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).

## Execution notes (nonbinding)
- Start 2026-12-17 in the worktree `kritzel-theater-next`, branch `feat/scan-follow-ups` from `main` 71a0a31 (plan 1 merged as PR #94; 3 notes commits for plan 1's file carried); files changed before the first edit: none. Baseline: plan 1's last full run (1631 passed, 1 skipped); my own baseline run was stopped because it overlapped the first edits.
- T1 done: `figures.found_by_ai` (bool, default false), schema 10 → 11 (`from10To11` adds the column, no backfill), `Figure.foundByAi` / `FigureDraft.foundByAi`; `saveFigures` keeps a kept figure's mark (draft's or its own), `addFigures` takes the draft's; `reviewFigureFromSaved` and `draftOf` carry it, so a reopened review keeps it; `withChanges`/`withFamilyEdited` keep it. The badge is one row in `FigureFields` (key `figureFoundByAi`: the review's sparkle plus "Found by the AI" / "Von der KI gefunden", the existing string), so the figure sheet and the pager's figure page both show it. Tests: migration v10 → v11 with data (2), library round trip, draft/reopen unit test, sheet (8) and pager (8) widget tests at four sizes × de/en, `integration_test/ai_scan_test.dart` cut-assist test counts the badge pages and checks the stored mark (run locally later). `flutter test test/features/drawings`: 868 passed.
- T2 done (code; device runs pending, see below): cause found. Flame's `GameWidget` (1.38.2, `game_widget.dart:402-417`) calls `game.update(0)` inside its `LayoutBuilder` builder whenever the GameWidget is rebuilt (any `setState` of the theater screen or the stage preview, e.g. the caption style loaded at start or a style picked in the settings) or resized (system bars). `TheaterGame.updateTree` then wrote `speakerHead`; when the speaker changed since the last tick (a new line started by the runner between the tick and the build), the notifier told the bubble's `ValueListenableBuilder<Offset?>` to rebuild while the LayoutBuilder built. Fix: `_setSpeakerHead` writes at once outside the build phase and, inside it (`SchedulerPhase.persistentCallbacks`, only while attached to a widget), after the frame (latest value wins; skipped if a tick wrote meanwhile or the stage was removed). No test retry. New `test/features/theater/speaker_head_build_test.dart` (phone and tablet landscape): failed before with "setState() or markNeedsBuild() called during build", passes after; theater tests 229 passed.
- T3 done: a variant is kept. Measured offline (`test/features/drawings/review/ai_cut_assist_eval_test.dart`, now under `review/` after plan 1) eight seedings against the centres (acceptable actors default · free · Haiku 15 · 13 · 14): upper third, a vertical band, each finding's own area (box pixels of the figure no other box covers), own area in the box's central half, the better of own area and centres by agreement with the AI's boxes, own area + a sliver rule; each lost the bunny or an owl item. **Kept:** own-area seeds for a merge of two or more figure findings (centres otherwise; an inner box keeps its pixels against a box holding it) plus the sliver rule (`CutAssistRules.minSplitIou` 0.4: a split part with less box IoU to its finding is no match, the finding is cut in its box and kept out of step 2's matching): 17 · 16 · 14 acceptable actors, items 20 · 19 · 17, no photo loses an acceptable actor or item for any answer set; the girls 0.34/0.02 → 0.89/0.95. Port change inside `review`: `FigureCutter.separate(..., {List<int>? groups})` (seeds of one group seed one part; `separateSync` and the test fakes honour it). The eval now asserts ≥ 17 acceptable actors and ≥ 20 items for the default. Numbers in `docs/evaluations/ai-scan.md` "Better split seeds"; TASKS.md line ticked, the faint child (0.30) left as a narrowed line. Unit tests for `splitSeeds` and the sliver rule (fails without it). `flutter test test/features/drawings test/eval`: 879 passed, 1 skipped.
- T4 done: a write over a scan record (`drawing_analyses`, either JSON with a `version` above `analysisRecordVersion`), a parts record (`figure_part_analyses`, above `partsRecordVersion`) or a stage set description (`stage_set_descriptions.version` above `descriptionFormatVersion`; checked in `_writeDescribed`, so analysis, edit and undo) throws a `StateError` and writes nothing. Decision: a broken (unreadable but not newer) row may still be replaced, as before (one line: it can't hold a newer app's data, and analysing again is the only repair). Decision: the refused write gets its own failure, `AnalysisNotStored` (drawings) and `StageSetAnalysisProblem.notStored` (stories), shown as the existing `actionFailed` ("That didn't work"); before, the scan/parts runs said the image couldn't be used and the stage set dialog that the answer couldn't be read. Tests: newer and broken rows for each record, the run's failure and both messages. `flutter test test/features/drawings/ai_scan test/features/stories test/features/drawings/library`: 668 passed.
- T5 done: `AiRequest.fieldLimits` (answer field, a JSON key at any depth; a list's strings count for the list's field → the stored limit), `checkOutput(answer, fieldLimits:)` refuses only a string over its field's limit or over `defaultFieldLimit` 4,000, and an answer over 256 KiB (was 500 characters per string, 64 KB). Scan: `name` 1,000 (`FigureLimits.maxNameLength`), `stageSetTitle` and `setting` 1,000 (`AnalysisLimits.maxTextLength`); stage set: `title`, `setting` (`StageSetLimits`); parts: none (stored whole, default applies). Decision: limits count Unicode code points, not grapheme clusters, because the stores cut by code points (`normalizeName`, `normalizeStageText`): a grapheme count would let through a name a store then cuts. So `package:characters` is no longer used; dropped as a direct dependency (it stays transitive through Flutter; `pubspec.lock` only changes its kind; CLAUDE.md stack line updated). ADR-0016 amended (new section), architecture §11 risk marked resolved, `docs/modules/ai_access.md` updated. Tests: 900 in a 1,000 field passes, 1,000 passes, 1,001 fails, unnamed field default, list strings, code points, 100 KiB passes and over 256 KiB fails, gateway passes `fieldLimits` on; request tests show the limits. `flutter test test/features/ai_access test/features/drawings/ai_scan test/features/stories test/eval/ai_scan_eval_dry_run_test.dart ...`: 592 passed; licences OK; docs conformant.
- T6 done: `ai_access` exports `PortableSchema` (builders) and `checkPortableSchema` (run by the gateway on every request in `checkRequestLimits`: `ArgumentError` for `maxLength`, `minItems`, number limits, `anyOf`, type lists, `null` in an enum, open objects, optional fields), `AnswerReader` + `numbersOf` (the generic part of `drawings`' `FieldReader`, which now extends it with boxes, points and tags), `AiProblem` (`AiProblem.of`), `aiProblemMessage`, `aiProblemNeedsSettings`, `aiTextLanguageOf`. `drawings` and `stories` use them; their copies of the messages, the settings rule, the language helper (`analysisLanguageOf`, `_languageOf`), the schema builders (`_object`, `_text`, `_choice`) and the stage set parser's own reading are gone. New domain factory `TagSet.fromAnswer` (drawings, exported with `TagSet`) maps an answer's word lists to tags for both. Schemas checked byte-identical to before (dumped at HEAD and after). Decision: the type mappings (`AiFailure` → `AnalysisFailure` / `StageSetAnalysisProblem`, and back to `AiProblem` for the message) stay one exhaustive switch per consumer: the consumers' domain failure types can't name `ai_access` types (domain purity), as the review's proposal says. Differences found and settled as `drawings` has it: in `stories` an object inside a tag list became a word (`'{odd: 1}'`), now it is kept in the extras; a single word instead of a list went to the extras, now it is a one-word list. Tests: `test/features/ai_access/ai_helpers_test.dart` (builders, refusals, the gateway refusal, reader, word lists, problems, messages, language), a stage set parser test for both differences. `flutter test` of ai_access, drawings ai_scan/library_tabs/scanning, stories and `test/eval/ai_scan_eval_dry_run_test.dart`: 713 passed (+12 new); boundary check 0 violations; analyze clean; docs conformant.
- T7 done (full `flutter test`: 1708 passed, 1 skipped): `ai_access` domain `CostGate` (off by default, `defaultLimitUsd` 0.50, `needsParent`), `isFreeModel` (`:free`), `DailySpend` (local day + one number; a new day starts from 0) and the `CostGateStore` port; data `CostGatePrefs` (`ai_access.costGate.on`/`.limitUsd`, `ai_access.spend.day`/`.usd`); the gateway adds each paid request's cost (reported, else the upper estimate from the model's prices; also when the answer then fails the output check; a failing store never costs the answer); `ensureAiSend(context, slot:, maxCostUsd:)` = consent, then the parent gate when on, paid and today + estimate > limit; the AI settings' "Costs" card (switch, daily limit field accepting "0,50"/"0.50", today's spend). All seven send paths (end of scan, image menu, scan retry, parts run, parts retry, stage set describe, its retry) call it; `AiScanRun`/`FigurePartsRun.estimate(only:)` for a retry's own estimate. Decisions: the estimate used is the upper bound (`maxUsd`, conservative); an unknown estimate counts as 0 (today's spend alone can still trigger it); the setting is shown whether connected or not. ARB de/en, FIRST_DRAFT.md "AI access", CLAUDE.md Targets sentence, ADR-0016 amendment (A5 + A7), architecture §8, `docs/modules/ai_access.md`. Tests: `test/features/ai_access/cost_gate_test.dart` (rule: off, on under/over, free, unknown estimate, day change; prefs; gateway bookkeeping; the gate before a send at 4 sizes × de/en; the setting at 4 sizes × de/en); `integration_test/ai_settings_test.dart` "the cost gate" (switch on, type a tiny limit with `typeInto`, a paid send shows the gate) — device run pending.
- T8 docs done: `docs/modules/drawings.md` (the stored mark, schema 11 in the migrations, the own-area seeds and `minSplitIou`, A8 for the scan and parts records), `theater.md` (the head point written after the frame during a build), `ai_access.md`, `stories.md`, ADR-0016 amendment (A5 + A7), glossary "Cost gate", TASKS.md (speaker-cue flake and found-by-AI lines ticked, the M5 parent gate line, the review line A3/A5/A7/A8 done), `docs/log.md`; rebased on `origin/main` (49b10e5, plan 4 merged) without conflicts.
- Code review (`/code-review` medium), three findings, all confirmed and fixed: (1) a run over a newer version's record paid for an answer it then refused and offered "try again" → the library ports got `canStoreAnalysis`/`canStoreParts`/`canStoreDescription`, asked before the send (nothing is sent), and "try again" is hidden for `AnalysisNotStored`/`notStored`; (2) a paid answer the client rejects (cut off at the token cap, not JSON) was never counted → the gateway adds its upper estimate before rethrowing `AiInvalidOutput`; (3) an unknown estimate (one picture not readable, prices missing) let a paid batch through → decision changed: with the gate on, an unknown cost asks the parent. Also found on the device: the integration test's and `typicalVisionRequest`'s bare `{'type': 'object'}` schema is outside the portable subset since T6 (estimate refused) → `PortableSchema.object(const {})`.
- Checks: `flutter analyze` clean; `flutter test` 1711 passed, 1 skipped; format, `build_runner` (no change), boundaries (0), SPDX (0), licences (permissive only), docs validator conformant (2 known warnings). Android emulator (Pixel 7): `speaker_cues_test` 3 runs in a row passed (cause fixed, T2), `ai_settings_test` and `ai_scan_test` passed after the fixes. iOS 27.2 simulators: iPhone 18 Pro and iPad Pro 13-inch (M5) `speaker_cues_test`, `ai_settings_test`, `ai_scan_test` passed (the iPhone's settings and scan files again on the final code); devices shut down.
- Push intent: `git push -u origin feat/scan-follow-ups`, then the PR (not merged by this session).
- PR #96 opened: https://github.com/AlSherif/kritzel-theater/pull/96 (head 4f67bca); runs CI 50079629456, Platform 50079629518, CLA 50079629464 (completed). Not merged: waits for CI and the orchestrator.
- Done: merged as PR #96 (merge commit b3bf88f) on 2026-12-17 after CI passed (checks and platform green; Platform run 50079629518 android-test phone 2/3 failed once on infrastructure, a corrupted emulator system-image download with no test run, and passed on `gh run rerun --failed`); this line is on `feat/story-generation-spike`. Owner device checks with a key pending (cost gate with a paid model, the badge after a real scan). Not to be resumed.
