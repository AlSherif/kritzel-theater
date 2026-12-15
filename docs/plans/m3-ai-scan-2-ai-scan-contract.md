---
type: Plan
title: "M3 · AI scan · 2/6 · The AI scan's contract, the model comparison and the box evaluation"
description: "Defines what one AI scan of a drawing asks and returns (domain types behind a drawings port, the request with its JSON schema, the parser; tag categories with prefixes, a size class, rough boxes, room for parts and 'same as'), builds an evaluation that runs it on the six real photos for several paid and free vision models (boxes against expected.json, roles, names and tags, cost, time), lets the owner run it with their own key, fixes the tag categories from the results and makes the winner the vision default. Not yet in the app's UI (plan 3)."
tags: [plan, drawings, ai_access, ai, evaluation, openrouter, tags, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T18:00:00Z }
contract_version: 3
plan_id: ai-scan-contract
milestone: M3
batch: "AI scan"
revision: 1
mode: detailed
baseline: 0ee9a6c
---
# M3 · AI scan · 2/6 · The AI scan's contract, the model comparison and the box evaluation

Ticket: none. TASKS.md, M3: "**First plan of the batch "AI scan"**: vision model comparison …", "AI scan returns a rough
box per figure as a seed for the local cut …; its evaluation measures the boxes on the real photos against the actors
and the items … of `test/fixtures/drawings/real/expected.json`", "The AI scan's JSON schema and the metadata store leave
room for parts per figure", and the owner's decisions of 2026-12-15 (below). Batch plan 2 of 6. Mode **detailed**: a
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

## Outcome and scope
- **Outcome:** `drawings` has a domain port `DrawingAnalyzer` with typed results, implemented on `AiGateway`; an
  evaluation run on the six real photos is in `docs/evaluations/ai-scan.md`; the tag categories are fixed; the owner
  has confirmed the `vision` default in `assets/ai_access/models.json`; ADR-0017 records the contract.
- **Acceptance:** unit tests for the request, the parser and the adapter; the evaluation's dry run with a fake client
  passes in `flutter test`; the owner's real run is reported; CI green.
- **Non-goals:** no UI, no metadata writes, no matching to cut figures (plans 3–5); no request from the app yet; no
  image other than the straightened drawing is ever sent; no prompt-tuning beyond what the evaluation needs to get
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
     List<PartFinding> parts;  // reserved: empty until M6 (label, rough box, pivot hint)
   }
   enum SizeClass { tiny, small, medium, large, huge }
   final class TagSet { Map<TagCategory, List<String>> words; }  // shown as "style:elegant"
   sealed class AnalysisFailure  // notConnected, noConsent, invalidKey, noCredit, rateLimited, offline,
                                 // providerUnavailable, modelUnsupported, invalidOutput
   ```
   `NormRect` is `[x0, y0, x1, y1]` in 0..1 of the analysed image (the same convention as `expected.json`).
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
6. **Adapter (`openrouter_drawing_analyzer.dart`)** on `AiGateway` with slot `vision`; maps `AiFailure` to
   `AnalysisFailure` one to one; `estimate` delegates. Provider `drawingAnalyzerProvider` in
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
   - A dry run with a fake client (two canned answers, one malformed) runs in normal `flutter test` and checks the
     metrics code.
8. **ADR-0017 "AI scan"** (new, accepted with the batch approval): one request per drawing, port and types, the box
   convention, language, tag categories and size class, the reserved fields, the evaluation and how the default is
   chosen; plans 3–6 amend it (scan record and matching, cut assist, review, stage sets).

## Tasks
### T1 — Domain types and port
`lib/features/drawings/domain/drawing_analysis.dart` (+ export of what plan 3 needs from `drawings.dart` only when
plan 3 uses it; nothing exported here). Unit tests for `TagSet` (prefix form, limits) and `NormRect` helpers.
### T2 — Request and parser
`lib/features/drawings/data/ai/scan_request.dart`, `scan_response.dart`; tests with recorded-shape fixtures in
`test/fixtures/ai_scan/` (hand-written answers: valid, extra fields, inverted and out-of-range boxes, unknown enum
values, missing figures array, a 0–1000 answer) and a test that every schema string has a `maxLength` ≤ 500.
### T3 — Adapter and provider
`openrouter_drawing_analyzer.dart`, provider; tests with a fake `AiGateway`: request shape (one image, slot, schema),
failure mapping for every `AiFailure`, `estimate` passthrough, image scaling (long side ≤ 1280, under 2 MB).
### T4 — Evaluation harness
`test/eval/ai_scan_eval_test.dart`, `test/eval/ai_scan_models.json`, report writer; the fake-client dry run. Then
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
photos (owner runs it again; note the cost). **Stop for the owner** to confirm the default model (one message with the
table and the recommendation); then set it in `assets/ai_access/models.json`.
### T6 — Docs
ADR-0017 and `docs/architecture/adr/index.md`; `docs/evaluations/index.md`; `docs/modules/drawings.md` (the `data/ai`
folder in the level-2 view, the port); `docs/modules/ai_access.md` (the first consumer is coming; default chosen by the
evaluation); `TASKS.md` (tick the model-comparison line and the box-evaluation line with this plan's link; the parts
line stays open with "room reserved in the contract (ADR-0017)"); `FIRST_DRAFT.md` ("AI access": the default model as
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

## Review
Revision 1 — self-reviewed by the planning session, after the architecture check of the batch (2026-12-15).

## Execution notes (nonbinding)
