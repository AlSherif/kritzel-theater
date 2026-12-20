---
type: Plan
title: "M4 · Single plan · A free model for the AI scan (spike)"
description: "A spike alongside the batch 'Story writing', starting at once: do free vision models on OpenRouter do the AI scan and the parts request well enough? Gemma 4 31B and 26B :free (they accept data_collection deny but only json_object, no strict json_schema) and any other free vision model that accepts deny at run time (listed through OpenRouter's public models and endpoints API, probed with a synthetic image first) on the six real photos, in JSON mode with the schema in the instruction, the app's parsers and one repair round; scored like ai-scan.md (boxes against expected.json, roles, names, tags, parts, the cut assist with the model path, time); rate limits handled and recorded (429s, the daily limit; spread over a day if needed); the story writer measured on a few inputs. 0 USD. Result docs/evaluations/free-models.md: which free models pass the app's requirements, and the requirement check the app needs for the plan 'free models as a preferred choice'. Test, tool and docs only."
tags: [plan, spike, ai-access, ai-scan, free-models, openrouter, json-mode, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T01:30:00Z }
contract_version: 3
plan_id: free-scan-model-spike
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: 40798f2
---
# M4 · Single plan · A free model for the AI scan (spike)

Ticket: none. TASKS.md, M4: "Spike alongside the batch \"Story writing\", now: a free model for the AI scan". The owner,
2026-12-20 (FIRST_DRAFT.md, "Free and local models (owner, 2026-12-20)"), after a probe the same day with a synthetic
test image (cost 0: Nemotron 3.5 Super VL :free and Nemotron 3 Nano Omni :free refuse `data_collection: deny` ("Free
model training"); Gemma 4 31B and 26B :free accept deny but only `json_object`, no strict `json_schema`, and were
rate-limited upstream at the time; `openrouter/free` routes to a random free model): "yes add the Gemma spike. But
also let's add the function to offer any free model that passes our requirements as a preferred choice in the app,
so that people who don't want to pay can use it." Mode **detailed**: real children's drawings to providers, a
requirement check a later app plan implements, rate limits.

**When and where:** at once, alongside the batch "Story writing", in its own worktree `../kritzel-theater-free` from
`origin/main`, branch `feat/free-scan-model-spike`. It doesn't wait for the
[inpainting models spike](m4-single-inpainting-models-spike.md) (which waited for PR #128, merged 2026-12-20): the free models' rate
limits make this spike a waiting game spread over up to a day, so an early start costs little session time, and the
plan "Free models as a preferred choice" waits for its result. The two share only `TASKS.md`, `docs/log.md` and
`docs/evaluations/index.md`; their PRs are chained, never merged in parallel. No file in `lib/` is changed or added.

## Outcome and scope
- **Outcome:** `docs/evaluations/free-models.md` (type Evaluation) with: the free vision models OpenRouter lists on the
  run day and what each offers (image input, endpoints, `supported_parameters`, data policy as far as the API shows
  it); the deny probe per candidate; per qualifying model the scan and parts results in the format of
  [ai-scan](../evaluations/ai-scan.md) (valid first try and after the repair, actors and items at IoU 0.5 and 0.3,
  mean IoU, roles, names, tags, parts valid and per figure, time, failures) plus the cut assist with the model path
  (whole figures of 18); the story writer on a few inputs; the rate limits met (429s by kind, the daily limit, upstream
  limits) and 402s if any; which models **pass** (Decision 4) with the evidence; the **requirement check** the app
  needs (what can be read from the model list and the endpoints API, what needs a probe, what only a measured list
  can say) and what the adapter needs for JSON mode, as the input for the plan "Free models as a preferred choice".
- **Acceptance:** every candidate listed with its probe result; every qualifying model (up to the cap of Decision 2)
  measured on all six photos and 18 actors at least once, a second run for any model that passes the first; every
  privacy check passed (each request carries `data_collection: deny`, the harness counts violations: 0); 0 USD spent;
  no existing `lib/` file changed; `flutter test` stays green (the paid/free runs skip without the key; the dry-run
  tests run offline).
- **Non-goals:** no app change (JSON mode in `ai_access`, the picker's free group, the requirement check: the plan
  "Free models as a preferred choice"); no paid request; no `openrouter/free` (it routes to a random model, so no
  requirement can be checked for it); no other providers' free tiers (the Offline batch's research line); no demo
  account (a later exploration).

## Repository and architecture
- **The app's request path:** `OpenRouterClient.chatBody` (`lib/features/ai_access/data/open_router_client.dart`)
  always sends `response_format: {type: json_schema, strict: true}` and
  `provider: {data_collection: "deny", require_parameters: true}`; the picker's model list (`AiModelInfo` from
  `GET /models`) keeps only models with `structured_outputs` and `response_format` in `supported_parameters` and, for
  `vision`, image input, so the free Gemmas are not offered today. `PolicyGateway` adds the kid-safe preamble, the
  limits and the output check. A 404 maps to `AiModelUnsupported`, a 429 to `AiRateLimited` (with the free daily limit's
  reset time read from headers or `GET /key`), 402 to `AiNoCredit` ([ai_access](../modules/ai_access.md)).
- **The consumers:** the scan and parts requests and their lenient parsers in `drawings/ai_scan/data/ai/`
  (`scan_request.dart`, `scan_response.dart`, `parts_*.dart`; `parseScan` fails only without a `figures` list, the
  readers keep what they can't map); the scan has **no repair round** in the app today. The writer
  (`stories/writing/data/openrouter_script_author.dart`) has one retry and one repair round (at most three sends).
- **Eval harnesses:** `test/eval/ai_scan_eval.dart` (+ `_test`, `_dry_run_test`; the app's gateway and client;
  `RecordingClient` wraps the `http.Client`, records each call and counts requests without deny; env
  `KRITZEL_EVAL_OPENROUTER_KEY`, `_MODELS`, `_PHOTOS`, `_PARTS`, `_BUDGET_USD`, `_CONCURRENCY`, `_OUT`), raw answers
  under `docs/evaluations/ai-scan/<model>/`; `test/eval/story_eval.dart` (through the app's writer, the story spike's
  nine inputs in `story_inputs.dart`); the cut assist check on recorded answers:
  `test/features/drawings/review/cut_out_quality_eval_test.dart` with `scripts/cut_out_sam.py --findings` for the
  EfficientSAM-S masks of a new answer set (host, throwaway venv; the model files through `scripts/fetch_assets.py`).
- **Earlier facts:** [ai-scan](../evaluations/ai-scan.md): the paid `google/gemma-4-31b-it` scored 13/18 actors at
  IoU 0.5 (weak boxes); the free Gemmas had no endpoint with structured outputs then; `meta/muse-ember-1.1:free` was
  as good as the best paid models and was withdrawn on 2026-12-16; free-tier limits 20 requests per minute and 50 a
  day (1,000 a day once 10 USD of credits were bought), 402 with a negative balance.

```mermaid
flowchart LR
  list["GET /models, /models/{id}/endpoints (public)"] --> cand["free vision candidates"]
  cand -- "synthetic image, deny, json_object" --> probe["deny + JSON-mode probe"]
  probe -- "qualifies" --> json["JSON-mode transport (new, test/eval): json_object + schema in the instruction"]
  photos["six real photos: straightened sheet only, consent rules as ai-scan"] --> json
  json --> gw["app's PolicyGateway + OpenRouterClient (unchanged)"]
  gw --> parse["app's parsers + schema check + one repair (new, eval only)"]
  parse --> score["scores as ai-scan.md + cut assist (model path) + writer on 3 inputs"]
  score --> report["free-models.md (new): passing models, requirement check for plan C"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Candidates and discovery | From OpenRouter's public `GET /api/v1/models` on the run day: every model with a `:free` slug (or zero prices) and image input; for each, `GET /api/v1/models/{author}/{slug}/endpoints` (providers, `supported_parameters`, any data-policy field the API offers). Then **one probe per candidate** with a synthetic image (drawn by the harness, no child's drawing), `data_collection: deny`, `json_object`: refused (404 "No endpoints found matching your data policy"), unsupported, rate-limited or answered. No real photo goes to a model before its probe answered under deny. Also probe once whether a **text-only** request gives the same deny verdict (a check the app could run without any picture) | Kids' privacy first; the model list changes daily | coordinator, CLAUDE.md |
| 2. Models measured | Gemma 4 31B and 26B `:free` (`google/gemma-4-31b-it:free`, `google/gemma-4-26b-a4b-it:free`) plus at most two other candidates that answered the probe, chosen by published vision quality; the rest listed with their probe result only | A bounded number of requests under the free limits | owner, spike |
| 3. Output mode | **JSON mode**: an eval-only `http.BaseClient` (next to `RecordingClient`, in `test/eval/`) rewrites the chat body the app's client builds: `response_format: {type: json_object}` instead of the strict schema, and the request's JSON Schema appended to the system message (after the consumer's instructions: "Answer with one JSON object that matches this JSON Schema: …"); `provider` stays as built (`data_collection: deny`, `require_parameters: true`). If a candidate also accepts strict `json_schema` on the run day, it is measured in the app's mode too. The answer goes through the app's gateway output check and the app's parsers | Measures exactly what an adapter change would send, with the app's policy intact; no `lib/` change | coordinator |
| 4. Requirements ("passes") | **Hard** (checkable without a child's picture): image input (scan and parts; not for `story`); an endpoint that answers under `data_collection: deny`; `response_format` support (strict `json_schema`, or `json_object` with the schema in the instruction); a context and output cap that fit the request (`scanMaxOutputTokens`, `partsMaxOutputTokens`, the writer's cap). **Quality** (measured here, from the bars of ai-scan.md): (Q1) scan answers valid on 6/6 photos after at most one repair round, in each run; (Q2) actors at IoU 0.5 ≥ 16/18 (the confirmed default reached 18/18; 16/18 is the lowest a recommended model showed, Haiku at `medium`) and at IoU 0.3 ≥ 17/18; (Q3) roles right on ≥ 90 % of the matches; (Q4) at most a third of the actors unnamed; (Q5) tags as the scan format asks (fixed-list words from the lists, open words in English) on ≥ 90 % of the figures; (Q6) parts valid for ≥ 16/18 actors; (Q7) the cut assist with the model path keeps ≥ 16/18 actors whole (`checkWholeFigure`; the default reaches 18/18); (Q8) mean time per scan ≤ 20 s, not counting time spent waiting on rate limits. A model that meets all is **"passes"**; one that misses only Q2–Q5 by one figure is reported as **"borderline"** for the owner. The spike may adjust a bar once with a recorded reason (e.g. a run-to-run spread) | Thresholds from the earlier evaluation, so "free" means "good enough for a family", not "anything that answers" | spike, ai-scan.md |
| 5. Schema check and repair | Each answer is checked **before** parsing against the request's schema (a small validator in `test/eval/` for the portable subset: types, required fields, enums, closed objects; `checkPortableSchema`'s subset), recorded as "valid first try"; an invalid one gets **one repair round** (an eval-only re-ask: the same request plus the answer and the validator's problem list), recorded as "valid after repair"; a second failure counts as invalid. The writer keeps its own retry and repair | The app parses leniently, so "parses" isn't "valid"; plan C needs to know whether JSON mode needs a repair round in the scan | spike |
| 6. Runs and rate limits | Concurrency 1; at least 4 s between requests (under 20 per minute); on a 429: record its kind (OpenRouter's per-minute limit, its daily limit with `X-RateLimit-*`, or an upstream provider's limit named in the error's metadata), back off (30 s, 2, 5, 10 min) and retry the same request up to five times (the eval retries; the app doesn't); a request still refused stays a failure of its kind. Spread over up to 24 hours if upstream limits keep refusing; a model that can't finish one run in that time is reported as "not usable in practice" with the numbers. Requests budget: about 30 per model and run (6 scans, 18 parts, repairs), under 300 in all, within the account's daily free limit (1,000) | The owner's probe met upstream limits; the report must say what a family would meet | spike, ai-scan.md |
| 7. Cost | **0 USD**: only `:free` slugs (the harness refuses any other slug); `KRITZEL_EVAL_BUDGET_USD=0.01` as a tripwire (any reported cost stops the run and is reported); the key's usage read before and after; a 402 (negative balance) is recorded and stops the run | Free models; a non-zero cost is a bug to find, not spend | coordinator |
| 8. Privacy | As in the AI scan evaluation: only the straightened sheet of the six real photos (public in the repository with the owner's consent), `data_collection: deny` on every request (counted), the key from `KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, read inside the command and never printed or written; raw answers committed under `docs/evaluations/free-models/raw/<model>/` (text only, as in `ai-scan/`); overlays local in `build/eval/free-models/` | Hard rules; the free endpoints' providers see the picture like paid ones, so deny is the gate | CLAUDE.md |
| 9. Cut assist | The recorded answers of each qualifying model run through the cut-out quality check with the model path: findings written by the eval test (`KRITZEL_EVAL_DETAILS=1` with the new answer set), EfficientSAM-S masks per finding from `scripts/cut_out_sam.py --findings` (host, throwaway venv with `numpy`, `opencv-python-headless`, `onnxruntime`, deleted afterwards), scored with `checkWholeFigure`; the default model's 18/18 as the reference | The family sees the cut, not the box; ai-scan's IoU alone let bad cuts pass | spike, ADR-0025 |
| 10. Story writer | Through the app's writer (`test/eval/story_eval.dart`, flow c) with the JSON-mode transport: the qualifying vision models plus at most two free **text** models that answer under deny (the `story` slot needs no image input), on three of the story spike's nine inputs (one with own lines), once each; valid after the writer's rounds, own lines kept, sends used, time; read by eye against the default's stories. Under about 45 requests | The owner wants free models per slot; cheap in requests | coordinator |
| 11. Output for plan C | The report's section "Requirement check for the app": which hard requirements the model list and the endpoints API answer (fields, with an example), whether a text-only deny probe predicts the image request's verdict (Decision 1), what JSON mode needs in `ai_access` (the body change, the schema text in the instruction, whether the scan needs a repair round, `AiModelInfo` knowing `json_object` support), how quality is handled for a free model nobody measured (recommendation: measured models from `models.json` first, others only as "free, untested" or not at all; the owner decides), and the user-facing notes (rate limits, daily cap, "may disappear", the fallback to the paid default) | Plan C is planned from this section | owner |

## Tasks
### T1 — Discovery and probes
- Decisions 1, 2, 7. Paths: `test/eval/free_models_eval.dart` (new: discovery over the public API, the synthetic probe
  image, the JSON-mode transport, the schema validator, the repair round, the retry and back-off), its dry-run test
  `test/eval/free_models_eval_dry_run_test.dart` (offline, runs in CI: body rewrite keeps deny, the schema text, the
  validator on recorded answers, the back-off without sleeping), `test/eval/free_models_eval_test.dart` (skips without
  the key). Small hooks in `test/eval/ai_scan_eval.dart` and `story_eval.dart` (an injectable transport, the model
  slug filter) are allowed.
- Check: dry-run test green offline; the candidate table and probe results in the execution notes; the key's usage
  before.

### T2 — Scan and parts (free)
- Decisions 3–6, 8. Runs on the six photos and 18 actors per qualifying model (parts on the cut-out figures on white,
  as the app sends them); raw answers in `docs/evaluations/free-models/raw/`.
- Check: per model and run the table of ai-scan.md's format plus "valid first try / after repair"; 429s and waits
  logged; privacy violations 0; cost 0.

### T3 — Cut assist with the model path
- Decision 9. Paths: `test/features/drawings/review/cut_out_quality_eval_test.dart` (an answer-set option, if it has
  none), `scripts/cut_out_sam.py` unchanged or with a small option; masks in gitignored `build/eval/`.
- Check: whole figures of 18 per qualifying model with the model path.

### T4 — Story writer (free)
- Decision 10. Through `test/eval/story_eval.dart` with the JSON-mode transport.
- Check: per model the three stories' validity, rounds and own lines; the stories kept locally for reading.

### T5 — Report
- Decisions 4, 11. `docs/evaluations/free-models.md` (type Evaluation: in short, method, candidates and probes,
  results, rate limits met, cut assist, writer, which pass, requirement check for the app, reproduce),
  `docs/evaluations/index.md`; a one-line pointer in `docs/evaluations/ai-scan.md`'s free-model section; this plan's
  line in `TASKS.md` ticked with the result, and the plan C line updated with what the report found (JSON mode needed
  or not, which models); `docs/log.md`.

### T6 — Delivery
- `/code-review` at medium effort on the branch (eval code), confirmed findings fixed; the local gates; PR (tests,
  scripts, docs only) with a `pr-summary` description, CI green, merge with a merge commit; the `Done` line on this
  plan before merging; remove the worktree and the throwaway venv.

## Verification
- Local gates (in the worktree): `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`,
  `flutter analyze`, `flutter test` (the new dry-run test runs; the key-bound runs skip), `python3
  scripts/check_boundaries.py` (0), `python3 scripts/check_spdx.py` (0), the OKF validator (the known warnings only).
- The spike's evidence: the probe table, the per-model tables, the rate-limit log, the key's usage before and after.
- Owner acceptance (deferred): which free models to offer (passes and borderline), and the quality rule for unmeasured
  free models in plan C.

## Authority
Edits in `test/eval/`, `test/features/drawings/review/cut_out_quality_eval_test.dart`, `scripts/cut_out_sam.py` (an
option only), `docs/`, `TASKS.md`; no change to existing `lib/` files and no new `lib/` file; no change to
`pubspec.yaml`. Remote: OpenRouter's public model and endpoint lists, and free-model requests with the owner's eval
key (`:free` slugs only, 0 USD), the six real photos as the straightened sheet only, after a synthetic probe under deny.
Local downloads: the throwaway venv of Decision 9 (outside the repository, deleted afterwards) and the cut-out model
through `scripts/fetch_assets.py`. VCS writes: its own branch and PR, merged once green. Stops and asks only for: any
spend; a candidate that answers only without `data_collection: deny` (it is excluded, never asked without deny).
Blocking questions: none.

## Review
Revision 1 — self-review. Planning decisions with their reasons: starts at once and may run in parallel with the
inpainting spike (rate limits make it wall-clock bound, and plan C waits for it); JSON mode through an eval transport
over the app's own client and gateway (measures what plan C would ship without touching `lib/`); thresholds from
ai-scan.md (Q2's 16/18 is the lowest a recommended model showed); a schema check plus one eval repair round (the app's
scan parser is lenient and has no repair round, which plan C must decide); the cut assist with the model path (since
ADR-0025 the family sees the model's cut).

Approved by the owner 2026-12-20 (revision 1): "yes add the Gemma spike. But also let's add the function to offer any
free model that passes our requirements as a preferred choice in the app, so that people who don't want to pay can use
it."

## Execution notes (nonbinding)
- Start 2026-12-20: worktree `../kritzel-theater-free` from `origin/main` 0be339e (plan baseline 40798f2; the commits
  between touch only docs and the background clean-up harness, nothing this plan relies on). No pre-existing changes
  in the worktree.
- Discovery (public list, 2026-12-20): free vision models `google/gemma-4-31b-it:free`, `google/gemma-4-26b-a4b-it:free`
  (both `response_format` only, one endpoint each: Google AI Studio), `nvidia/nemotron-3.5-super-vl:free`
  (`structured_outputs` too; Nvidia), `nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` (no `response_format`;
  Nvidia, status -5); the endpoints API has no data-policy field. `google/lyria-*` are not free (request price 0.08,
  audio out); `openrouter/free` left out (non-goal). Free text models: `prime-intellect/intellect-4:free`,
  `z-ai/glm-5.3:free`, `recursive/flint-v1.1:free`, `liquid/lfm-3-1.7b:free` and others.
- T1 (harness): `test/eval/free_models_eval.dart` (+ `_test`, `_dry_run_test`, green offline), a small hook in
  `story_eval.dart` (`StoryEvalConfig.completionTimeout`). Key before: usage 3.022327 USD, free requests a day 1,000
  (`free_model_daily_requests`, none used). First probe pass (2026-12-20 02:30 UTC): every Nvidia free model,
  `prime-intellect/intellect-4:free` and `liquid/lfm-3-1.7b:free` refused for the data policy (image and text probe
  alike); `scaledown/*` unsupported (no `response_format`); `recursive/flint-*` answered (text). The Gemmas and GLM
  met upstream 429s ("Provider returned error", Google AI Studio / Decart) and the app client's 120 s timeout wrapped
  the back-off waits, so they ended as unavailable: fixed (each send has its own 120 s timeout, the client above 1 h);
  probed again.
- Probe pass 2 (2026-12-20 03:00–04:36 UTC, killed with the session before it wrote its file; from its log):
  `~z-ai/glm-latest:free` text answered, valid; `z-ai/glm-5.3:free` text and `google/gemma-4-26b-a4b-it:free` image
  and text rate-limited upstream six times each (the whole back-off); Gemma 31B was in progress. Writer check of
  `recursive/flint-v1.1:free` (3 inputs, finished before the kill): 3/3 `AiProviderUnavailable` after one send each,
  ~243 s (the harness's 240 s per-send timeout, twice the app's 120 s): not usable for the writer.
- Resume 2026-12-20 04:45 UTC: the probe step now writes `candidates.json` after each candidate and every 429 to
  `rate-limits.jsonl` as it comes (80167c6), so a kill loses nothing. Restarted in the background: a driver probing
  `~z-ai/glm-latest:free` (to record it) and the undecided Gemmas and GLM 5.3 every 30 min (up to 20 h), then scan
  run 1 for the answered Gemma(s); a second process (spacing 12 s) runs the writer check for the GLM model once its
  probe is recorded. Logs in the session scratchpad (`free/driver2.log`, `probe<n>.log`, `scan1.log`, `story2.log`).
- Probe pass 3 (04:44 UTC on): `~z-ai/glm-latest:free` text answered under deny (recorded); GLM 5.3 and Gemma 26B
  (image and text) rate-limited upstream through the whole back-off again. Writer check of `~z-ai/glm-latest:free`
  (3 inputs, 18 sends): 3/3 `rateLimited` after the back-off (upstream, Decart: "z-ai/glm-5.3:free is temporarily
  rate-limited upstream"), ~27.7 min each. Retried every 2 h (with Flint) for up to 18 h (`free/story3.zsh`); each
  pass's `results.json` copied to `free/writer-results-<n>.json`. Key at 06:10 UTC: free requests used 7 of 1,000
  (429s don't count); usage 3.022327 → 3.028883 USD (+0.0066) although every response of this spike reported cost 0
  and only `:free` slugs were sent: the key is shared with other sessions' runs; to be checked at the end.
- Probe passes 4 and 5 (07:32–11:14 UTC): both Gemmas' **text** probes answered under deny, but in a Markdown code
  fence (```json … ```), which the app's client rejects (`AiInvalidOutput`); their image probes stayed rate-limited
  upstream. GLM 5.3 text answered, valid. Writer retry 4 (11:23 UTC): `~z-ai/glm-latest:free` 3/3 valid with one send
  each; Flint 3/3 `providerUnavailable` again.
- Deviation (in scope, eval only): the transport can take a whole-answer Markdown fence off before the app's client
  reads it (`KRITZEL_FREE_UNFENCE=1`; the recorded shape stays `fenced`, so "as the app reads today" stays countable).
  Reason: without it a fenced Gemma answer fails on format alone and the run says nothing about its boxes, roles and
  parts; stripping a fence is the one adapter step plan C would add. The Gemma scan runs with it. Content of a
  non-JSON answer is kept up to 60,000 characters (a fenced scan answer is longer than the earlier 6,000). Driver
  restarted as `free/driver3.zsh` (image probes of the Gemmas every 30 min, then scan run 1 with the fence step).
- Probe passes 6–9 (11:44–19:48 UTC): the Gemmas' image probes rate-limited upstream (Google AI Studio) through the
  whole back-off in every pass; 26B's text probe answered once more (fenced). Stopped at 19:51 UTC at the
  coordinator's request ("don't keep waiting for hours"): no Gemma image probe answered under deny in about 17 hours
  (9 passes, 210 upstream 429s in all), so no real photo was sent to any model and T2/T3 have nothing to measure: the
  result is "not usable in practice" for both Gemmas on this day. Key after: free requests used 22 of 1,000; usage
  3.022327 → 3.055485 USD (+0.0332) with every recorded response of this spike at cost 0 and only `:free` slugs sent
  (other sessions' runs share the key).
- T2/T3: nothing to measure (the gate refused both Gemmas; no other free vision model accepts deny); the harness, the
  tables and the cut assist option stay ready for a later run. T4: GLM 5.3 3/3 valid (128–203 s), Flint 0/6.
- T5: `docs/evaluations/free-models.md` (with "Requirement check for the app"), `docs/evaluations/index.md`, a pointer
  in `ai-scan.md`, `TASKS.md` (this line ticked, the plan C line updated), `docs/log.md`; OKF validator conformant
  (the 2 known warnings).
- Rebased onto origin/main aa8590a (conflicts in `TASKS.md` and `docs/log.md`, both sides kept). Gates on the rebased
  head: format, analyze, `flutter test` (2852 passed, 11 skipped), boundaries 0, SPDX 0, OKF conformant (2 known
  warnings). `/code-review` not run in this session (left for before the merge). Intent: push
  `feat/free-scan-model-spike` and open the PR (not merged).
- Pushed; PR #148 (https://github.com/AlSherif/kritzel-theater/pull/148). Main moved again (PR #146, CI and docs
  only), so origin/main was merged into the branch (no force push of the published branch): head 14790f7, PR body
  links refreshed. CI 50673778127, Platform 50673778190, CLA 50673774428 (pass). Not merged; `/code-review` and the
  `Done` line before the merge. (This note is a local commit, not pushed, to spare a platform rerun.)
- `/code-review` (medium) on the branch: five findings, all confirmed and fixed with dry-run tests: a cost or 402 in
  the strict probe now stops the probes; the 429 classifier tells the daily limit as the app's client does (a reset
  more than 10 minutes away) before the provider case; a timed-out send counts with its own time; an attempt refused
  before sending keeps nothing of the previous call; the key is redacted from a provider's echoed error before the
  429 log. None of them changed a recorded result (no strict probe ran, every 429 named the upstream, the report cites no time
  of a timed-out probe (pass 1's `AiProviderUnavailable` latencies are stale), no request beyond the limits, no key in the raw files). Intent: push with the held notes commit.
- Done: PR #148 merged as 223e2c2 on 2026-12-20 (the owner's answers recorded there: plan C postponed, a setting for unmeasured free models); no free model passes the scan or the parts today, GLM 5.3 is borderline for the writer. Not to be resumed.
