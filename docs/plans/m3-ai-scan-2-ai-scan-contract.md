---
type: Plan
title: "M3 · AI scan · 2/7 · The AI scan's contract, the model comparison and the box evaluation"
description: "Defines what one AI scan of a drawing asks and returns (domain types behind a drawings port, the request with its JSON schema, the parser; tag categories with prefixes, a size class, rough boxes, room for 'same as'; plus a separate parts request for one cut-out figure), builds an evaluation that runs both on the six real photos for several paid and free vision models (boxes against expected.json, roles, names and tags, parts for the owner to judge, cost, time), lets the owner run it with their own key, fixes the tag categories from the results, makes the winner the vision default and lets the owner decide whether the parts action (plan 7) goes ahead. Not yet in the app's UI (plan 3)."
tags: [plan, drawings, ai_access, ai, evaluation, openrouter, tags, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: ai-scan-contract
milestone: M3
batch: "AI scan"
revision: 2
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 2/7 · The AI scan's contract, the model comparison and the box evaluation

Ticket: none. TASKS.md, M3: "**First plan of the batch "AI scan"**: vision model comparison …", "AI scan returns a rough
box per figure as a seed for the local cut …; its evaluation measures the boxes on the real photos against the actors
and the items … of `test/fixtures/drawings/real/expected.json`", "The AI scan's JSON schema and the metadata store leave
room for parts per figure", and the owner's decisions of 2026-12-15 (below). Batch plan 2 of 7. Mode **detailed**: a
new contract with an external service, money spent on real requests, and the shape every later plan of the batch
builds on.

## Owner decisions (2026-12-15) this plan rests on
- **The AI scan helps with cutting, the cut stays local.** One request per drawing (the straightened sheet) returns,
  per figure, a rough box, a name, the default role, "makes sounds", the orientation, a **size class** (how big the
  thing is in its world, as a starting scale: a mouse is smaller than a house even when drawn the same size), what it
  is, a short description and tags; per drawing a title, a description, tags and a suggested stage set title and
  setting. No story prompt: a description, which flows into stories later. Masks never come from the AI.
- **Tags by category with a prefix** (`style:elegant`, `mood:sinister`): a small spike in this plan fixes the
  categories and, where it helps, a word list per category, from what the models actually return (T5).
- Role suggestions are the scan's default role; no separate role-suggestion call (TASKS line removed by the batch
  planning). Whether story generation may change roles is an M4 research line.
- Models compared include the free image models, which qualify only if they accept `provider.data_collection: "deny"`.
- **Parts are a separate request, not part of the scan** (owner, 2026-12-15: "the main scan stays focused and only
  where needed we do an additional scan"). It is run on one cut-out figure at a time, from an action on selected
  figures (plan 7). Per part: a label, a short description, a rough box, the point where it is attached, what it is
  attached to (the body or another part) and the kind of connection (joint, held, worn, fixed). This is the groundwork
  for both later uses: animating a part inside its figure, and cutting it out as a figure of its own that is attached
  again (M6 parts spike). This plan defines and evaluates the request; whether plan 7 builds the action is the owner's
  call after seeing the results (T5).
- **"Same as" stays reserved** in the scan's types: the character link across photos. Characters, roles that change
  their figure between scenes, and transformations are a spike first in M4 (owner, 2026-12-15).

## Outcome and scope
- **Outcome:** `drawings` has a domain port `DrawingAnalyzer` with typed results, implemented on `AiGateway`; an
  evaluation run on the six real photos is in `docs/evaluations/ai-scan.md`; the tag categories are fixed; the owner
  has confirmed the `vision` default in `assets/ai_access/models.json` and decided on the parts action (plan 7);
  ADR-0017 records the contract, the parts request included.
- **Acceptance:** unit tests for the request, the parser and the adapter; the evaluation's dry run with a fake client
  passes in `flutter test`; the owner's real run is reported; CI green.
- **Non-goals:** no UI, no metadata writes, no matching to cut figures (plans 3–5); no request from the app yet; no
  image other than the straightened drawing or a figure cut from it is ever sent; no prompt-tuning beyond what the evaluation needs to get
  valid output (one round of fixes after the run is allowed and recorded).

## Repository and architecture
- `ai_access` exports `AiGateway` (`complete`, `estimate`), `AiRequest` (`slot`, `instructions`, `parts`,
  `schemaName`, `jsonSchema`, `maxOutputTokens`), `AiImage`, `AiText`, `AiResult` (`json`, `model`, `usage`),
  `AiFailure` (sealed). The gateway adds the kid-safe preamble, checks consent and limits (4 images ≤ 2 MB, text ≤
  20,000 chars), sets `data_collection: deny`, and rejects strings over 500 characters (`AiInvalidOutput`). No
  consumer exists yet. Default `vision` model: `google/gemini-3.1-flash-lite` (placeholder).
- `drawings → ai_access` is an allowed dependency (`architecture-rules.json`). Adapters live in `drawings/data`;
  domain code stays pure (no `ai_access` types in `domain/`).
- Real photos: `test/support/real_photos.dart` (`loadTruth()`, `TruthPhoto` with corners, `quarterTurns`, actors,
  items, `normalized`, `boxIou`, `idealIou` 0.7, `acceptableIou` 0.6); the straightening is
  `OpenCvPaperScanner.straighten` (`drawings/data/imaging/`).

```mermaid
flowchart LR
  subgraph drawings
    P["domain: DrawingAnalyzer port + DrawingAnalysis types (new)"]
    A["data/ai: OpenRouterDrawingAnalyzer, scan request + parser (new)"]
  end
  G["ai_access: AiGateway (unchanged)"]
  E["test/eval: ai_scan_eval_test (new, owner-run)"]
  C["ai_access/data: OpenRouterClient (unchanged)"]
  OR[(OpenRouter)]
  A -- implements --> P
  A -- AiRequest --> G
  G --> C --> OR
  E -- "scan request + parser" --> A
  E -- "direct, key from env" --> C
```

## Decisions
1. **Port (domain, pure Dart), `lib/features/drawings/domain/drawing_analysis.dart`:**
   ```dart
   abstract interface class DrawingAnalyzer {
     Future<DrawingAnalysis> analyze(AnalysisInput input);   // throws AnalysisFailure
     Future<AnalysisCost?> estimate(AnalysisInput input);    // null: can't be estimated now
     Future<FigureParts> findParts(PartsInput input);        // throws AnalysisFailure; used by plan 7
     Future<AnalysisCost?> estimateParts(PartsInput input);
   }
   final class AnalysisInput { Uint8List jpeg; int width; int height; String language; } // 'de' | 'en'
   final class DrawingAnalysis {
     int formatVersion; String model; double? costUsd; String language;
     DrawingFindings drawing; List<FigureFinding> figures;
   }
   final class DrawingFindings { String? title; String? summary; TagSet tags; String? stageSetTitle; String? setting; }
   final class FigureFinding {
     NormRect box; String? name; DefaultRole? role; bool? makesSounds; FigureOrientation? orientation;
     SizeClass? sizeClass; String? what; String? summary; TagSet tags; List<ColourWord> colours;
     int? sameAs;              // reserved: index of the same character in an earlier photo of the session; not filled yet
   }
   final class PartsInput { Uint8List jpeg; int width; int height; String language; String? name; String? what; }
   final class FigureParts { int formatVersion; String model; double? costUsd; String language; List<PartFinding> parts; }
   final class PartFinding {
     String label; String? summary;
     NormRect box;             // in 0..1 of the figure image that was sent
     NormPoint? attach;        // where the part joins what it is attached to
     int? attachedTo;          // index of another part in the list; null = the figure's body
     PartLink? link;
   }
   enum PartLink { joint, held, worn, fixed }
   enum SizeClass { tiny, small, medium, large, huge }
   final class TagSet { Map<TagCategory, List<String>> words; }  // shown as "style:elegant"
   sealed class AnalysisFailure  // notConnected, noConsent, invalidKey, noCredit, rateLimited, offline,
                                 // providerUnavailable, modelUnsupported, invalidOutput
   ```
   `NormRect` is `[x0, y0, x1, y1]` in 0..1 of the analysed image (the same convention as `expected.json`); `NormPoint`
   is `[x, y]` in 0..1. Both are new, in this file.
   `DefaultRole`, `FigureOrientation` and `ColourWord` are the existing domain types. `AnalysisCost` is `minUsd`,
   `maxUsd`. Every field the model may leave out is nullable; a finding without a usable box is dropped by the parser.
2. **Language:** names, summaries and tag words in the app's language at scan time (`AnalysisInput.language`); tag
   category ids are fixed English keys, displayed localized. The analysis stores its language.
3. **Initial tag categories** (T5 fixes the final set from the run): figure: `kind`, `form`, `style`, `mood`,
   `character` (personality, actors only), `pose`; drawing: `theme`, `setting`, `style`, `mood`, `technique`. Word
   lists (enums in the schema) only where the run shows they help (expected: `style`, `mood`, `technique`); open words
   elsewhere. At most 6 words per category; words ≤ 30 characters.
4. **Request (`lib/features/drawings/data/ai/scan_request.dart`):** one `AiImage` (the stored straightened drawing,
   scaled to a long side of at most 1280 px, JPEG quality 85, always under the gateway's 2 MB), English instructions
   (format and meaning of every field, the box convention, the language for text, "only what is drawn"; the gateway
   adds the kid-safe preamble), `schemaName: 'drawing_analysis'`, a strict JSON schema with `maxLength` on every
   string (names 40, summaries 300, titles 60, tag words 30; all under the gateway's 500) and at most 24 figures,
   `maxOutputTokens` 3000 (T5 may adjust with evidence). A constant `scanFormatVersion = 1` is sent nowhere but stored
   with each result (plan 3).
5. **Parser (`scan_response.dart`):** maps `AiResult.json` to `DrawingAnalysis`; clamps boxes to 0..1, swaps inverted
   corners, drops boxes thinner than 1 % of a side, unknown enum values become null, unknown tag categories are
   dropped, duplicate words removed; a top-level shape it can't read is `AnalysisFailure.invalidOutput`. If the run
   shows a model answering in another box convention (e.g. 0–1000, y first) **consistently**, the parser may get a
   per-model normaliser keyed by the model id; record the evidence. No other model-specific code.
6. **Adapter (`openrouter_drawing_analyzer.dart`)** on `AiGateway` with slot `vision` for both requests; maps `AiFailure` to
   `AnalysisFailure` one to one; `estimate` and `estimateParts` delegate. Provider `drawingAnalyzerProvider` in
   `drawings/presentation/drawings_providers.dart`, built from `aiGatewayProvider`.
7. **Evaluation (`test/eval/ai_scan_eval_test.dart`):** skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set (CI never
   sets it). It uses `OpenRouterClient` directly with that key (read from the environment only; never written to a
   file, report or log), the same request builder and parser, and the same `data_collection: deny`. Models: env
   `KRITZEL_EVAL_MODELS` (comma-separated) or `test/eval/ai_scan_models.json`: the current default
   `google/gemini-3.1-flash-lite`, three paid candidates from different families picked by the executor from the live
   model list (image input, structured outputs, at most about 1 USD per million input tokens; e.g. a Gemini Flash, a
   Qwen VL, a small Claude or GPT), and the free ones `google/gemma-4-31b-it:free`, `google/gemma-4-26b-a4b-it:free`,
   `nvidia/nemotron-3.5-super-vl:free`, `meta/muse-ember-1.1:free`. Each free model first gets one request; if it is
   refused for the data policy it is reported as "doesn't qualify" and skipped. Each model × photo runs once. A budget
   guard stops the run when the summed reported cost passes `KRITZEL_EVAL_BUDGET_USD` (default 2.00).
   - **Metrics** per model (and per photo in an appendix): recall of the actors and of the items at IoU ≥ 0.5 and
     ≥ 0.3 (greedy one-to-one matching on `boxIou`), mean IoU of the matches, boxes matching nothing, role agreement
     (expected actor → `actor`; item `kind: prop` → `movable`; `scenery` → `fixed`; judgement calls listed in
     `README.md` count either way), valid-answer rate, latency, reported cost, failures by type.
   - **Output:** `docs/evaluations/ai-scan.md` (summary table, the free-model qualification, per photo the names and
     tags each model gave, side by side) and the raw parsed answers as
     `docs/evaluations/ai-scan/<model-slug>/<photo>.json` (text only; the photos are public fixtures).
   - **Parts:** after the scan runs, every model with valid scan answers on at least 4 of the 6 photos gets the parts
     request once for each expected actor of the six photos. The eval has no masks, so it sends the actor's expected
     box cut from the straightened photo on white; the app sends the cut-out figure (a difference to note in the
     report). There is no ground truth for parts. The report gives per model the valid-answer rate, parts per figure,
     attach points outside the image, broken `attachedTo` links, cost and time, and per actor the labels and links of
     each model side by side. For the owner's judgement the run draws every answer onto its crop (boxes, attach points,
     a line to the parent part, labels) as `build/eval/ai-scan-parts/<model-slug>/<photo>-<n>.png`. These are local
     only and never committed.
   - A dry run with a fake client (two canned answers, one malformed, plus one parts answer and one broken parts
     answer) runs in normal `flutter test` and checks the metrics code.
8. **ADR-0017 "AI scan"** (new, accepted with the batch approval): one request per drawing, port and types, the box
   convention, language, tag categories and size class, the reserved `sameAs`, the parts request, the evaluation and
   how the default is chosen; plans 3–7 amend it (scan record and matching, cut assist, review, stage sets).
9. **Parts request (`lib/features/drawings/data/ai/parts_request.dart`, `parts_response.dart`):** one `AiImage`, the
   figure cut out of the straightened drawing and laid on white (neighbouring figures don't show), long side at most
   768 px, JPEG quality 85; as text only the figure's name and `what` when known. English instructions: list the parts
   that could move on their own or be taken off or swapped (limbs, head, tail, wings, things held or worn), at most 8;
   boxes and attach points in 0..1 of this image. `schemaName: 'figure_parts'`, label ≤ 30 and summary ≤ 150
   characters, `maxOutputTokens` 1000, `partsFormatVersion = 1`, stored with each result (plan 7). The parser clamps
   boxes and points, drops parts without a usable box, and sets `attachedTo` to null when it points at a missing part,
   at the part itself or into a cycle. Same slot `vision`; a separate model for parts only if the run shows a clearly
   better one, and that needs a new slot in `ai_access` (ask first).

## Tasks
### T1 — Domain types and port
`lib/features/drawings/domain/drawing_analysis.dart` (+ export of what plan 3 needs from `drawings.dart` only when
plan 3 uses it; nothing exported here). Unit tests for `TagSet` (prefix form, limits) and `NormRect` helpers.
### T2 — Requests and parsers
`lib/features/drawings/data/ai/scan_request.dart`, `scan_response.dart`, `parts_request.dart`, `parts_response.dart`;
tests with recorded-shape fixtures in `test/fixtures/ai_scan/` (hand-written answers: valid, extra fields, inverted
and out-of-range boxes, unknown enum values, missing figures array, a 0–1000 answer; parts: valid, a cycle, a missing
parent, a part without a box) and a test that every schema string of both schemas has a `maxLength` ≤ 500.
### T3 — Adapter and provider
`openrouter_drawing_analyzer.dart`, provider; tests with a fake `AiGateway`: request shape (one image, slot, schema),
failure mapping for every `AiFailure`, `estimate` and `estimateParts` passthrough, image scaling (long side ≤ 1280
for a drawing, ≤ 768 for a figure, under 2 MB), the figure laid on white.
### T4 — Evaluation harness
`test/eval/ai_scan_eval_test.dart`, `test/eval/ai_scan_models.json`, report writer, the parts overlays; the
fake-client dry run. Then
**stop and hand back** with the exact command for the owner (run in the owner's own terminal, from the repo root, so
the key never enters a session):
`KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/ai_scan_eval_test.dart`
and the expected cost (estimate from the live prices; below the budget guard).
### T5 — After the owner's run: analysis, tag categories, default model
Resumed with the report in the working tree. Write the findings into `docs/evaluations/ai-scan.md`: the free models'
qualification; a ranking by box recall at 0.5 (the cut assist's input), role agreement, names and tags (judged against
the README's prose; mark judgement), cost per photo and time; a **recommendation** for the `vision` default with the
runner-up. The **tag-category spike:** from all answers, fix the categories and the word lists (Decision 3), update
schema, parser and tests; if that changes the request materially, one confirmation run of the top two models on two
photos (owner runs it again; note the cost). Parts: summarise the numbers, pick a few typical and a few bad overlays
for the owner, and recommend go or no-go for plan 7. **Stop for the owner** with one message: the table and the
recommendation for the default model, and the parts summary with the overlay folder to look at. The owner confirms
the default (then set it in `assets/ai_access/models.json`) and says whether plan 7 goes ahead. If not, record that in
plan 7's execution notes ("Dropped by the owner at plan 2 T5 … Not to be resumed.") and plan 6 closes the batch.
### T6 — Docs
ADR-0017 and `docs/architecture/adr/index.md`; `docs/evaluations/index.md`; `docs/modules/drawings.md` (the `data/ai`
folder in the level-2 view, the port); `docs/modules/ai_access.md` (the first consumer is coming; default chosen by the
evaluation); `TASKS.md` (tick the model-comparison line and the box-evaluation line with this plan's link; the parts
line stays open for plan 7, or goes back to the M6 parts spike with the evaluation's link if the owner dropped it); `FIRST_DRAFT.md` ("AI access": the default model as
confirmed, with date); `docs/log.md`.
### T7 — Delivery
Branch `feat/ai-scan-contract`. Batch pipeline (PR, `/code-review` medium, CI green, merge commit, close-out onto
`feat/ai-scan`). The PR lists the evaluation's cost and the owner's confirmation.

## Verification
- Local gates from CLAUDE.md "Build & test"; `flutter test` includes the dry run; `scripts/check_licenses.sh` only if a
  dependency is added (none planned).
- The owner's run is the evidence for the default; its report is committed. CI `checks` and `platform` (Android).
- Not needed: local iOS runs (no native change, no UI change).

## Authority
Edits to the paths in T1–T6, adjacent tests and fixtures. Agreed extensions (owner batch approval): **external reads**
of OpenRouter's public docs and model list; **money:** the owner's evaluation run(s) with the owner's key, budget 2 USD
by default (the session itself never holds a key and never calls OpenRouter); **VCS and remote** as in the batch
pipeline. Stop if: no model reaches an actor recall of 0.5 at IoU ≥ 0.3 (the cut assist of plan 4 would then be moot:
report and ask the owner how to continue), or a needed change touches `ai_access`'s public interface (ask first).
Poor parts results are not a stop: they go to the owner at T5.

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).
Revision 2 (2026-12-15) — the owner's parts decision: a separate parts request on one cut-out figure, defined and
evaluated here, built in the app by plan 7 if the owner says go at T5; `parts` removed from the scan's figure result.
Approved by the owner on 2026-12-15 (the batch of seven, with the evaluation run of up to 2 USD on the owner's key).

## Execution notes (nonbinding)
- Start: baseline 0ee9a6c, now on `feat/ai-scan-contract` from af05de9 (plan 1 `scan-session` merged as PR #78; it changed nothing this plan relies on: `ai_access` and `real_photos.dart` as planned). Files changed before the first edit: none.
- T1 done: `domain/drawing_analysis.dart` (port, inputs, results, `NormRect`/`NormPoint` with `sanitized`, `iou`, `toPixels`; `TagCategory` with figure and drawing categories; `TagSet` with prefix form; `AnalysisLimits`; sealed `AnalysisFailure`), 13 tests in `drawing_analysis_test.dart`. Decisions: `PartsInput.image` instead of `jpeg` (a figure's sprite is an RGBA PNG; the adapter lays it on white, T3); tag words longer than 30 characters are dropped, not cut (a cut word says something else); `AnalysisLimits` holds the schema limits (also setting ≤ 150, what ≤ 40, colours ≤ 3); nothing exported from `drawings.dart` yet (plan 3).
- T2 done: `data/ai/scan_request.dart`, `scan_response.dart`, `parts_request.dart`, `parts_response.dart`, shared field readers in `data/ai/answer_reading.dart` (`BoxConvention` + an empty `modelBoxConventions` map for a per-model normaliser if the run shows one); 10 hand-written answers in `test/fixtures/ai_scan/`; 21 tests in `ai_scan_parsing_test.dart` (strict schema, `maxLength` ≤ 500 on every free-text string; fixed choices are bounded by their `enum`). Decisions: schema fields are all required and nullable (`["string","null"]`, strict mode); the figure's orientation is `view` (`side_left`, `side_right`, `front`, `top`, `none`) plus `heading` for top views (a top view without a heading → null); an answer without `drawing` keeps empty drawing findings (only a missing `figures`/`parts` list is invalid output); texts over their limit are cut (≤ 500 is already enforced by the gateway); a cycle is broken at the first part (in list order) whose chain leads back to it; at most 8 parts are kept before links are re-indexed; the parts text names the figure as `The figure is called "<name>". It is: <what>.`.
- T3 done: `data/ai/openrouter_drawing_analyzer.dart` (both requests on `vision`, `analysisFailureOf` one to one, estimates passed through), image preparation in `data/imaging/opencv_ai_image.dart` (`aiImage`/`aiImageSync`: long side ≤ 1280 or ≤ 768, never enlarged, JPEG q85 without metadata, quality lowered in steps 70/55/40 if still over 2 MB, transparency composited on white), `drawingAnalyzerProvider` in `drawings_providers.dart` (not exported yet). 12 tests in `openrouter_drawing_analyzer_test.dart` with a fake gateway and real OpenCV. Decisions: the prepared image is cached per input object (`Expando`), so an estimate and the request that follows encode once; the preparer is injectable for tests; 1- and 4-channel images are handled, other formats are an `ArgumentError`.
- T4 done: `test/eval/ai_scan_eval.dart` (runner, metrics, report writer, raw answers, overlays), `ai_scan_eval_test.dart` (owner run; skipped without `KRITZEL_EVAL_OPENROUTER_KEY`, no timeout), `ai_scan_eval_dry_run_test.dart` (fake OpenRouter on two real photos: a valid and a malformed scan answer, a valid and a broken parts answer, a free model refused for the data policy; plus the budget guard and the metric helpers; 5 tests), `ai_scan_models.json`. Models picked from OpenRouter's public model list on 2026-12-15 (image input + structured outputs, ≤ ~1 USD/M input, different families): `google/gemini-3.8-flash` (0.825/4.125 per M), `qwen/qwen3.8-flash` (0.15/0.47), `anthropic/claude-haiku-5.5` (0.10/0.50), besides the default `google/gemini-3.1-flash-lite` (0.25/1.50) and the four free models of the plan (the two Gemma ones are listed without structured outputs, so they will likely be refused under `require_parameters`). Decisions: requests go through the app's own `PolicyGateway` + `OpenRouterClient` (eval-only consent/key/model stand-ins), so preamble, limits, output check and `data_collection: deny` are exactly the app's; a recording HTTP wrapper keeps per request only status, error message (key redacted), finish reason, tokens and cost (so failed answers are costed too and the report shows truncation and reasoning tokens) and counts any chat request without `data_collection: deny`; cost = reported `usage.cost`, else tokens × listed price; up to 4 models run side by side (the budget can be passed by at most 4 requests); text language `de` by default (`KRITZEL_EVAL_LANGUAGE`); extra env `KRITZEL_EVAL_PHOTOS` and `KRITZEL_EVAL_PARTS=0` for T5's confirmation run; parts eligibility = valid scans on ⅔ of the photos run (4 of 6); the parts request gets the actor's expected name as `what`; also local scan-box overlays in `build/eval/ai-scan-boxes/` (not in the plan; cheap and helps T5 judge the boxes). Estimated cost of the full run: about 0.15 USD typical, at most about 0.30 USD (all answers at their token caps).
- Checks after T4: format clean, `flutter analyze` no issues, `flutter test` 1329 passed, 1 skipped (the owner run), boundaries 0 violations, SPDX ok, docs validator conformant (2 known warnings).
- Stop (T4 → owner): waiting for the owner's run `KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/ai_scan_eval_test.dart` from the worktree root; T5 resumes with `docs/evaluations/ai-scan.md` and `docs/evaluations/ai-scan/` in the working tree.
- Intent: push `feat/ai-scan-contract` to origin as a backup (no PR yet; a branch push runs no CI).
- Pushed `feat/ai-scan-contract` at 688634f (backup, no PR). This result line stays local until the next push.
- Owner decision (2026-12-15, before the run): "Dropping an overlong field is idiotic. Increase the max length to a safe margin, you can still request a lower maxLength from the model than what we can store. We never want to drop or cut anything." Applied to T1–T4: the schemas still ask for the low limits (now `AnalysisLimits.asked…`: names 40, what 40, summaries 300, titles 60, setting 150, tag words 30, 6 words per category, 3 colours, ≤ 24 figures, ≤ 8 parts, part label 30, part summary 150), but the parsers keep everything above them: texts are only trimmed (no cut, no whitespace collapse), every figure, part and tag word is kept. The only limit on an answer is the gateway's whole-answer check (> 500 graphemes → `AiInvalidOutput`, owner 2026-12-14); `AnalysisLimits.maxTextLength = 1000` names the safe margin a store must hold (a test asserts it is ≥ the gateway's `maxOutputStringLength`). Decisions: (a) every finding, figure analysis and part has `extras` (`AnswerExtras`, a JSON map) holding, as written, whatever the parser couldn't map: unknown enum words (`role: "villain"`), values of the wrong type, fields the format doesn't have, the box or attach point as written when it was clamped/swapped or unusable, a link (`attachedTo`) that pointed at a missing part, itself or into a cycle, a heading that wasn't used, unknown colour words; top-level entries of `figures`/`parts` that aren't objects go into the analysis's or parts' `extras` under `figures`/`parts`; (b) `FigureFinding.box`, `PartFinding.box` and `PartFinding.label` are nullable: a finding without a usable box is kept without one (it matches nothing; the eval counts it as unmatched and lists it as "no box"); (c) tags of unknown categories are kept in `TagSet.extra` by their category id (bare words under `''`), shown after the known ones as `id:word`; known categories are kept wherever they appear (e.g. `kind` on the drawing); numbers and booleans among tag words become text; duplicates (case-insensitive) are merged, empty words left out; (d) known colours are merged (duplicates), the rest goes to extras. The eval's error messages are no longer shortened either. Tests and fixtures updated (`drawing_analysis_test` 16, `ai_scan_parsing_test` 23, dry run 5 with a figure without a usable box).
- **For plan 3 (stored limits):** whatever stores an analysis must hold at least what the parser accepts and never cut or drop it. Today `FigureLimits.maxNameLength` (40, `normalizeName` cuts), `TagLimits.maxLength` (30, `normalizeTag` cuts) and `TagLimits.maxPerItem` (20) are lower; plan 3 raises them with a safe margin (texts ≥ `AnalysisLimits.maxTextLength`, no count cap that drops AI tags), or stores the AI's findings in their own record (with their extras) apart from the family's edited name and tags, and gives the metadata codec the same limits.
- Checks after the owner decision: format clean, `flutter analyze` no issues, `flutter test` 1334 passed, 1 skipped (owner run), boundaries 0 violations, SPDX ok, docs validator conformant (2 known warnings). The owner's command is unchanged.
- Pushed `feat/ai-scan-contract` at 6de19e6 (owner decision applied; still no PR). Waiting for the owner's evaluation run; T5 next.
- Owner's first run (2026-12-15, spent $0.0091; report and raw answers deleted afterwards, the next run writes them again): mostly technical failures, so this is the plan's **one round of fixes after the run**. Per model: `gemini-3.1-flash-lite`, `gemini-3.8-flash`, `claude-haiku-5.5`: 6/6 `AiProviderUnavailable`, "Provider returned error", HTTP 400, 0 tokens (the provider rejected the request; its own message was not recorded); `qwen3.8-flash`: 2/6 valid, 4/6 `finish_reason: length` (about 2,000 of 2,600 output tokens were reasoning; the two valid answers looked good: cat box IoU 0.82 mean, roles 9/9, German names and tags); `meta/muse-ember-1.1:free`: 6/6 `length` (2,998 of 3,036 output tokens reasoning), but it does qualify (served with `data_collection: deny`); the Gemma free models: no endpoint with structured outputs; `nemotron-3.5-super-vl:free`: refused for the data policy (doesn't qualify).
- Fixes (round 1): (1) the eval's recording wrapper now keeps OpenRouter's `error.metadata.raw` and `provider_name` (also from an error inside a 200 answer) and the answering `provider`, in the raw JSON (`provider`, `providerError`) and in a new report section "Errors" (per model, distinct errors with counts); no `ai_access` change needed for this. (2) Portable schemas: removed every keyword a candidate provider rejects, sources: Anthropic structured outputs docs (platform.claude.com/docs/en/build-with-claude/structured-outputs, "JSON Schema limitations": string constraints `minLength`/`maxLength`, numerical constraints and array constraints beyond `minItems` 0/1 are not supported and answer 400; at most 16 union-type parameters), Gemini structured output docs (aistudio.google.com/docs/structured-output: `maxLength` silently stripped; type arrays with null supported) and OpenRouter's structured outputs page (strict mode support varies per endpoint). Removed: `maxLength` on all strings, `maxItems` on figures, parts, tag lists and colours, `minItems`/`maxItems` 4 and 2 on boxes and attach points, all union types (`["string","null"]`, `["integer","null"]`, `["array","null"]`) and `null` in enums. Kept: `type`, `properties`, `required` (all fields), `additionalProperties: false`, `items`, string `enum`s. Instead: the asked limits are in the instructions ("at most 40 characters", "At most 24", "up to 6 per category", …), unknown texts are `""`, unknown choices `"unknown"` (`unknownChoice`), a non-top view has `heading` 0, a part on the body has `attachedTo` -1 and an unclear attach point `[]`; the parser reads these as "not known" without extras. Format versions unchanged (nothing is stored yet). (3) `scanMaxOutputTokens` 3000 → 12000, `partsMaxOutputTokens` 1000 → 6000 (room for reasoning; the cap only bounds cost). `ai_access` has no reasoning-effort setting, none added (an option for the owner: a request field for it would change `AiRequest`, so ask first). Finish reason `length`: before, the client ignored `finish_reason` and a cut answer failed only because cut JSON doesn't parse; now `OpenRouterClient.complete` throws `AiInvalidOutput` for `finish_reason: "length"` even when the content is valid JSON (internal data-layer change, public interface unchanged; test added; `docs/modules/ai_access.md` updated for the schema subset and the length rule). (4) Probe: `KRITZEL_EVAL_PHOTOS=cat-by-tree-sideways` (one photo, its one actor's parts, all models); each run now deletes the previous run's raw answers and overlays first.
- New cost estimate (input about 3,200 tokens per scan as measured, 1,500 per parts request; outputs with reasoning): full run about 0.40 USD typical (Gemini 3.8 Flash about two thirds), at most about 1.25 USD with every answer at its cap; under the 2 USD guard. Probe: about 0.04 USD typical, at most about 0.13 USD.
- Checks after round 1: format clean, `flutter analyze` no issues, `flutter test` 1338 passed, 1 skipped, boundaries 0 violations, SPDX ok, docs validator conformant (2 known warnings).
- Pushed `feat/ai-scan-contract` at 4b3d61d (round 1 of fixes; no PR). Waiting for the owner's probe and full run; T5 next.
- Owner decision (2026-12-15), replacing "the key only in the owner's terminal" for this plan: "How about i give you a limited credit key, and you just do some live tests, each requests result can adjust the next so that you can hone in on sensible settings per model, instead of making multiple rounds with an inflexible script?" A credit-limited key (5 USD limit on the key) is in `~/.config/kritzel-eval/openrouter.key`, read only inside commands, never printed or written anywhere. Only the six public fixture photos are sent, always with `data_collection: deny`, through the app's own request path (eval harness); direct requests only to read an exact provider error or check a parameter. Total for tuning plus the full run within the approved 2 USD. Key usage before tuning: 0.0091 USD.
- Live tuning, step 1 (probe, one photo, five models: 0.020 USD): Gemini 3.8 Flash, Claude Haiku 5.5 and Muse Ember answered in shape; Qwen 3.8 Flash's provider (Alibaba) refused its own answer as "Output data may contain inappropriate content" (finish `error`, a 403 inside a 200), which the client read as `AiInvalidKey`; Muse Ember's parts answer hit the 6000-token cap (about 7,000 reasoning tokens). Changes: a provider's content filter ("inappropriate") now maps to `AiProviderUnavailable` (test added; `ai_access` data only, no interface change); `partsMaxOutputTokens` 6000 → 12000 (same as the scan).
- Live tuning, step 2 (all six photos, scan only, all models: about 0.12 USD): every paid model and Muse Ember gave 6/6 valid answers with finish `stop`; Qwen's content filter did not recur. Gemma 4 (both) have no endpoint with structured outputs and Nemotron none under `data_collection: deny`: not qualified, kept in the list so the report shows it. Gemini 3.1 Flash Lite found figures but 0/18 actor boxes: it ignores "not 0 to 1000" and writes most boxes in 0..1000, some with x in 0..1 and y in 0..1000 within one box. Rescored offline from the raw answers, reading an axis with a value above 1.5 in thousandths gives it 16/18 at IoU 0.5 and changes nothing for the other models (a 0..1-model never writes such a value). Change: `BoxConvention.unit` reads such an axis in thousandths (for every model, so a model picked later that slips into 0..1000 is read right too); `modelBoxConventions` stays empty (no model is consistently y-first or 0..1000). Reasoning effort: Qwen spends about 3,200 and Muse Ember about 5,500 reasoning tokens per scan (52 s and 37 s mean, Qwen up to 87 s of the client's 120 s timeout); `AiRequest` has no reasoning setting, so this stays a proposal (an optional `reasoningEffort` on `AiRequest`, sent as OpenRouter's `reasoning.effort`), not done here.
- Live tuning, step 3 (full run, all photos with parts: 0.32 USD by the harness; key usage 0.50 USD in all so far): Gemini 3.8 Flash and Claude Haiku 5.5 18/18 actors at IoU 0.5, all scans and parts valid; Gemini 3.1 Flash Lite 13/18 (its boxes mix 0..1 and 0..1000 even within one axis: `[0.026, 145, 0.194, 0.62]`); Qwen 3.8 Flash 4/6 scans and 11/18 parts (five 120 s timeouts, three answers refused by Alibaba's own content filter, one length finish); Muse Ember 5/6 scans and 16/18 parts (three length finishes at 12,000 tokens, all reasoning). Changes: the box reading is now per value (a value above 1.5 is in thousandths; rescored offline, Flash Lite 18/18, the others unchanged); no cap raise for Muse Ember (free and not a candidate; a higher cap would raise every paid model's shown maximum cost) and nothing for Qwen (needs a reasoning setting, see the proposal above).
- T5 tag-category spike (from 176 figure and 30 drawing answers of step 3): figure `style` dropped (answered the drawing's technique or "child-like" for every figure: Buntstift 45, gezeichnet 30, gemalt 22, kindlich 20); drawing `style` kept (plan 3 maps the stored v1 `style` to it) with a sharper hint ("beyond being a child's drawing"; empty if nothing stands out); `form` restricted to the outline shape (answers mixed in standing/drawn), `pose` to what the body does (not the view, which has its own field), `kind` general to specific (the answers already did: Tier + Katze); no word lists (enums): the words are in the app's language, `technique` already converged on three words (Buntstift, Bleistift, Filzstift) without one, and an enum would force a wrong word for an unlisted technique. Also asked for the language's own letters (one model wrote "moebel", "gemuetlich"). Final categories: figure kind, form, mood, character, pose; drawing theme, setting, style, mood, technique. This changes the request, so the confirmation run is a full run with the final request (instead of two models on two photos: it also replaces step 3's report, about 0.33 USD).
- Live tuning, step 4 (final full run with the final request, also the spike's confirmation run: 0.34 USD): Haiku 5.5 and Gemini 3.8 Flash 18/18 actors at IoU 0.5 (items 22/36 each), Flash Lite 17/18 with the per-value box reading (items 7/36), Muse Ember 18/18, Qwen 12/18 (timeouts, length); every paid model's parts 18/18 valid. Key usage after all live work: 0.852 USD (0.843 USD of it in this session; within the approved 2 USD). The key was read only inside commands; checked that it appears in no file of the worktree.
- T5 done up to its owner stop: findings, ranking, recommendation (`vision` default `anthropic/claude-haiku-5.5`, runner-up `google/gemini-3.8-flash`), the tag-category result and the parts summary with "go for plan 7" (with conditions: suggestions only, no parts request below about 200 px, re-measure on the cut-out on white) written into `docs/evaluations/ai-scan.md`; raw answers in `docs/evaluations/ai-scan/`; overlays (local only) in `build/eval/`. `assets/ai_access/models.json` is not changed until the owner confirms the default.
- Stop (T5 → owner): the owner confirms the `vision` default (then set it in `assets/ai_access/models.json`) and decides on plan 7 (go or drop). T6 and T7 follow.
- Push intent: push `feat/ai-scan-contract` with the tuning commits, the report and the raw answers.
- Pushed `feat/ai-scan-contract` at b81fc3a (no PR yet; a branch push runs no CI).
- Owner decision (2026-12-16), before choosing the default: "You can use what is left of the full limit of 5$ of the key. make another round with all the models mentioned above give every model the same images to make the comparison valuable. also try using "reasoning effort" to exert better control. The free model will be a great choice for many people if it works well enough." Taken as: the key's 5 USD limit may be used (stop at a reported usage of about 4.85 USD); one comparable round of every model (the five tested plus the cheap and large ones named by the coordinator) on the same six photos and 18 parts crops; an optional, additive reasoning-effort setting (config first) is approved, swept cheaply before the full round; the free model is assessed separately (quality, time, reliability, free-tier limits).
- Reasoning effort, implemented (approved by the owner 2026-12-16; config first): `assets/ai_access/models.json` may carry `"reasoning": {"<slot>": {"<model>": "<effort>"}}`; `ModelSettings.reasoningEffortFor` reads it (only OpenRouter's values `max` … `none`), `OpenRouterClient` takes an optional `reasoningEffort` lookup (wired in `openRouterClientProvider`) and sends `reasoning: {effort}` only for a model named there. Decision: per slot and model, no per-slot default, because under `require_parameters` a model without reasoning support has no endpoint for a request that carries `reasoning` (it would fail for a parent's other choice). No change to `AiRequest`, `AiProvider` or the gateway. Tests in `model_settings_test` and `open_router_client_test`; `docs/modules/ai_access.md` updated. The harness runs an entry `<model>@<effort>` with that effort (`KRITZEL_EVAL_OUT`, `KRITZEL_EVAL_CONCURRENCY` added for the sweep).
- Effort sweep (2 photos: cat and owl, 2 scans + 2 parts per variant, 29 variants of 15 models: 0.46 USD; report kept locally, its tables go into the evaluation): picks, by quality vs time vs cost: Haiku `low` (5 s instead of 8 s, same recall), Gemini 3.8 Flash `low` (9 s instead of 21 s, half the cost, fewer items: its default `medium` also runs in the round), Flash Lite `low` (found the owl only at `low`), Muse Ember `minimal` (4.7 s instead of 32 s at its default `max`, same results), Qwen 3.8 Flash `low` (still 40 s), GPT-6 Luna `low`, GLM 5.3 Flash `low` (6 s instead of 21 s; its default hit the length cap), DeepSeek V4 Flash vision `none` (`low` and its default time out at 120 s), Sonnet 5.5 `low`, GPT-6 Sol `none`, Gemini 3.1 Pro `low` (`medium` the same quality and cost); Gemma 4 31B, Mistral Small and Qwen3 VL 235B have no reasoning by default and run as they are. Key usage after the sweep: 1.34 USD.
- Round 2 (all models on the same six photos and 18 parts crops, each at its swept effort; 1.35 USD) and a repeat of the five candidates plus Haiku at `low` (0.11 USD, local only): see `docs/evaluations/ai-scan.md`. Findings rewritten for round 2 (round 1 summarised; its raw answers stay in commit b81fc3a). Recommendation now: `vision` default `anthropic/claude-haiku-5.5` at `medium` (18/18 in both full runs at that effort, all German; at `low` most actors unnamed), runner-up `meta/muse-ember` at `minimal`; free option `meta/muse-ember-1.1:free` at `minimal` (on par with the best paid models; no failure in 48 requests at `minimal`); large models no better at 10–25× the cost; parts: go, conditions unchanged. Tag categories unchanged. Key usage after all live work: 2.83 USD (of 5; stop line 4.85 not reached); the key appears in no file of the worktree.
- Follow-ups for `TASKS.md` (added in T6): the free model as a "free" choice in the AI settings with its effort; a clear message for a 429 on a `:free` model (the daily limit and its reset time, the way out) and for a lost data-policy endpoint; detecting tags in the wrong language (plan 3).
- Stop (T5 → owner, again): the owner confirms the `vision` default (then `assets/ai_access/models.json` gets the model and the `reasoning` entries proposed in the evaluation) and the free option, and decides on plan 7.
- Push intent: push `feat/ai-scan-contract` with the reasoning-effort setting, the round-2 report and raw answers.
- Pushed `feat/ai-scan-contract` at 4a7155c (no PR yet; a branch push runs no CI). Gates: format, analyze, boundaries, SPDX, `flutter test` (1341 passed, 1 skipped), OKF validator conformant (2 known warnings).
- Owner decisions (2026-12-16) at the T5 stop: "Plan 7 is okay as proposed, the normal scan should not scan for parts only by explicit request per figure or set of figures. default should be the free model, the price should be shown beside the model. it does not need a separate selector but it does need 'a clear message when the daily limit is reached, with the reset time and the way out.' as you say. So add that please. The model selection should be ordered by recommendation: muse-ember-1.1:free @minimal, muse-ember (paid) @minimal, claude-haiku-5.5 @medium." Scope added to this plan: the default and efforts in `assets/ai_access/models.json`, the model choice ordered by recommendation with a price beside each model, and the daily-limit message. Tag language: unchanged until the owner decides (T6 waits for that decision).
- Owner's T5 decisions implemented: `assets/ai_access/models.json` has `vision` = `meta/muse-ember-1.1:free`, `"recommended": {"vision": [free Muse Ember 1.1, paid Muse Ember, Claude Haiku 5.5]}` and their efforts (minimal, minimal, medium); `ModelSettings.recommendedFor`; the existing model picker (plan connect-openrouter, `_ModelPicker`) lists the recommended ones first in that order ("Recommended" chip; "Default" on the default) and then every other fitting model cheapest first (decision: keep them, the picker was always the full list); no separate free selector. Price beside each model: kept the existing "about USD … per picture" from OpenRouter's live model list (the client already fetches it; prices stay current, no dated config), with "free, with a daily limit" for a model without a price, and `typicalVisionRequest` resized to the AI scan as measured (≈1,500 instruction tokens, one image, 2,000 output tokens; Haiku shows ≈ USD 0.0013 vs 0.0017 measured). Daily limit: `AiRateLimited` gains an optional `dailyLimitResetsAt` (additive, `const AiRateLimited()` unchanged); the client sets it from the 429's message or `X-RateLimit-*` headers (limit ≥ 50 used up, or a reset more than 10 minutes away), and for a `:free` model's bare 429 from `GET /key` `free_model_daily_requests.remaining == 0` (reset 00:00 UTC); `rateLimitMessage`/`dailyLimitMessage` (exported) give the message with the local reset time and the way out (de + en); `AnalysisRateLimited` carries the time for plan 3's UI. Tests: client (six cases), messages (de/en, today/other day), model settings, picker at four sizes × de/en, analyzer mapping; `integration_test/ai_settings_test.dart` checks the free default and the order. `docs/modules/ai_access.md` updated.
- Owner decision on tags (2026-12-16): the coordinator proposed storing tags in English; the owner answered "Good proposal. we do not need to return words twice." Decided shape: fixed lists stored as English ids and shown translated by the app (ARB): role, orientation, size class, colours (already so) and the tag categories mood, style, technique, form, pose, character, each with a word list (schema enum) built from the recorded answers; an answer word outside a list is kept (never drop). Open tags stored as English words: kind, theme, setting (how the German UI shows them is still open, not this plan). Texts stay in the app's language: name, what, summary, drawing title, stage-set title, setting text; the family's own tags stay as typed. The model returns each word once.
- Tags in English (owner, 2026-12-16): `TagCategory.fixedWords` holds the fixed lists (form 17, style 14, mood 21, character 22, pose 19, technique 10 ids, snake_case English); built from every tag word the models answered in rounds 1 and 2 (1,357 figures, counted per category): synonyms merged into one child-friendly word (fröhlich/froh/glücklich/heiter/munter → cheerful; lieb/nett/gutmütig/brav → kind; Buntstift/Farbstift → coloured_pencil; …), size and colour words left out (own fields), "child-like" left out of style (every drawing is one), a few expected words added (sad, angry, scared; walking, jumping, dancing). The schema sends each list as an `enum` of the tag items; kind, theme and setting stay open text (English, lowercase, singular). The instructions ask for every tag word in English, once; texts stay in the app language. Parser: a fixed-list word written loosely ("Heart-shaped", "arms out") becomes its id; a word outside the list stays in its category as written (decision: a visible, filterable tag rather than a hidden extra; nothing dropped). `scanFormatVersion` 1 → 2 (the recorded round-1/2 answers are v1, German tags). Fixtures in English; tests for the enums, the ids and the loose mapping. No ARB strings yet: the display is plan 3/5's.
- Confirmation run (2026-12-16, scan only, six photos, `de`; $0.020, key usage 2.83 → 2.85): `meta/muse-ember-1.1:free` has been withdrawn by OpenRouter that day (no endpoint; 404 "This model is unavailable for free … use this slug instead: meta/muse-ember-1.1"), so its paid slug `meta/muse-ember-1.1` @minimal ran in its place (same model; $0.07/$0.35 per M, ≈0.08 cent per drawing). All three: every fixed-list tag word in its list, every open tag English, texts German; Muse Ember 1.1 and Muse Ember as good as in round 2, Haiku @medium 16/18 actors (run-to-run spread). Report updated (owner's decision, confirmation table, the withdrawal). Decision: the default stays `meta/muse-ember-1.1:free` as the owner decided (reason: a cost change for families is the owner's call); recommended to him: `meta/muse-ember-1.1` (paid) @minimal as default and first recommendation. Fix: any chat 404 now maps to `AiModelUnsupported` (was `AiProviderUnavailable` unless the message named a missing endpoint), so a withdrawn model sends the parent to choose another; fixture `error_404_free_withdrawn.json`.
- Notes for plans 3 and 5 (owner's tag decision): the codec v2 stores the English tag ids/words as the scan returns them (`TagCategory.fixedWords` for the fixed lists; kind, theme, setting open English words); the display translates the fixed lists via ARB (one string per id, de + en) and shows open words as stored until the open-tag display question is settled (TASKS.md); a word outside a fixed list is shown as stored. The family's own tags stay as typed.
- Owner decision (2026-12-16): open tags (kind, theme, setting) are shown in English for now ("Let's skip that for now and go with english"); the display-translation question becomes a low-priority research line in TASKS.md (T6: local glossary, on-device translator such as Bergamot, or an LLM, a free one if possible, with the other figures as context). The confirmation run the owner asked to start had already run (entry above).
- T6 done: ADR-0017 (with index), evaluations index, `docs/modules/drawings.md` (AI scan as the sixth level-2 part, `data/ai`, the port, `Depends on`), `docs/modules/ai_access.md` (first consumer, default, picker, daily limit), FIRST_DRAFT.md ("AI scan: model, parts, tags", 2026-12-16), TASKS.md (comparison, box evaluation and tag lines ticked; parts line noted "go"; new lines: the owner's default decision after the free model's withdrawal, English tags for plans 3/5, the scan's failure messages for plan 3, the low-priority open-tag translation research in the Offline batch), docs/log.md. Gates: format, analyze, boundaries (0), SPDX, `flutter test` 1367 passed / 1 skipped, OKF conformant (2 known warnings); key in no file. Next: T7 (push, PR, /code-review medium).
- T7 intent: push `feat/ai-scan-contract` and open the PR against `main`.
- /code-review medium on the branch: 3 findings. Fixed: (1) any 429 could read as the free models' daily limit (paid models, key check, an upstream provider's daily quota): now only a `:free` model's 429 is examined, every other is a short-term limit (test with a paid model's daily headers and message); (2) an image preparation error (unreadable, unhandled pixel format, too large at quality 40) escaped as ArgumentError/StateError and stayed cached: now `AnalysisImageUnusable` (new, additive; drawings' port is not exported yet) and the failed preparation is not kept (test). Not fixed, owner's call: (3) the default `meta/muse-ember-1.1:free` is withdrawn by OpenRouter (listed in TASKS.md and the PR).
- Gates after the review fixes: format, analyze, `flutter test` 1368 passed / 1 skipped. Pushing and opening the PR.
- Pushed `feat/ai-scan-contract` at 85e9c48; PR #79 (https://github.com/AlSherif/kritzel-theater/pull/79) opened against `main`; CI run 49779514682, Platform run 49779514651, CLA 49779514657 (completed). Not merged (coordinator: don't merge). This line stays local (no notes-only push).
- Owner decision (2026-12-16), after CI on #79 (head 85e9c48) was green: "We follow your recommendations as per above." Applied: `vision` default `meta/muse-ember-1.1` (paid) at `minimal` (about 0.08 cent per drawing; 0.07/0.35 USD per M tokens); recommended order `meta/muse-ember-1.1:free` @minimal (shown only while OpenRouter's live list offers it), `meta/muse-ember-1.1` @minimal, `anthropic/claude-haiku-5.5` @medium; the old paid `meta/muse-ember` leaves the recommended list (still listed among the others). A recommended model missing from the live list is left out (the picker filters the live list; new widget test at phone and tablet size). Tests: model settings, picker (four sizes × de/en), `integration_test/ai_settings_test.dart` (paid default, free first while listed). Docs: ADR-0017, ai_access page, FIRST_DRAFT.md, TASKS.md (decision line ticked, comparison line), the report's top section, evaluations index, log.
- Gates: format, analyze, boundaries 0, SPDX, OKF conformant (2 known warnings), `flutter test` 1370 passed / 1 skipped. Push intent: push `feat/ai-scan-contract` (with the pending notes commit) and refresh the PR body.
- Pushed `feat/ai-scan-contract` at 60ecc2e; PR #79 body refreshed (links at 60ecc2e, owner's default decision). CI run 49786861336, Platform run 49786861297 (in progress), CLA 49786856634 (completed). Not merged. This line stays local.
- Merge intent: merge PR #79 (head 60ecc2e, CI green) with a merge commit.
- Merged PR #79 as bf1d6191eaff7f73739cd3a5c4a1b0541ef290f5 (merge commit; state MERGED). Close-out on `feat/ai-scan` from origin/main: notes commits cherry-picked, `feat/ai-scan-contract` deleted locally, remote refs pruned.
- Done: plan ai-scan-contract delivered and merged (PR #79, bf1d619): the AI scan's contract (ADR-0017), the evaluation, English tags, the vision default `meta/muse-ember-1.1` at `minimal` with the recommended models and prices, the daily-limit message. Not to be resumed.
