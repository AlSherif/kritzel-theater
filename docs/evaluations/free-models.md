---
type: Evaluation
title: "Free models on OpenRouter for the AI scan, the parts and the writer"
description: "The free-model spike (plan free-scan-model-spike, alongside the batch 'Story writing', 2026-12-20, 0 USD). OpenRouter's 14 free models of the day listed through its public model and endpoint lists and each probed under data_collection deny (a synthetic drawing for the vision models, a text request for all): the Nvidia vision models and two text models refuse deny ('Free model training'); Gemma 4 31B and 26B :free accept deny but their only provider (Google AI Studio) rate-limited every image probe for about 17 hours (9 passes, 160 upstream 429s), so no real photo was sent and the scan, the parts and the cut assist could not be measured: no free vision model passes on this day. Gemma's text answers in JSON mode come in a Markdown code fence, which the app's client rejects. For the writer, z-ai/glm-5.3:free (through ~z-ai/glm-latest:free) wrote 3/3 valid stories after two rounds lost to upstream 429s, kept the family's own lines, but took 128-203 s each (the app times out at 120 s); recursive/flint-v1.1:free timed out on 6/6. The section 'Requirement check for the app' is the input for the plan 'free models as a preferred choice'."
tags: [evaluation, ai, openrouter, free-models, vision, ai-scan, story-writer, json-mode, rate-limits, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T20:30:00Z }
---

# Free models on OpenRouter for the AI scan, the parts and the writer
Status: measured 2026-12-20 (02:30–19:50 UTC) with plan [free-scan-model-spike](../plans/m4-single-free-scan-model-spike.md),
on the owner's eval key, 0 USD (only `:free` slugs; every recorded answer reported cost 0). The scan and parts runs
(T2) and the cut assist (T3) found nothing to measure: no free vision model answered a probe under
`data_collection: deny` on this day. Earlier free-model facts: [AI scan](ai-scan.md), "Free models: data policy" and
"The free model: `meta/muse-ember-1.1:free`".

## In short
- **No free vision model passes today.** Of the four free vision models, the two Nvidia models refuse
  `data_collection: deny` ("Free model training"). Gemma 4 31B and 26B `:free` accept deny: their text probes answered
  under deny, and their image probes were routed to the provider and turned away with 429s, not with the instant 404 of
  the data policy. But their one provider, Google AI Studio, rate-limited **every** image probe from 02:30 to 19:50 UTC
  (9 passes, each request tried 6 times over 27.5 minutes; 160 upstream 429s for the two Gemmas). So no real photo
  went to a free model, and boxes, roles, names, tags, parts and the cut assist stay unmeasured. **Verdict for both
  Gemmas: "not usable in practice"** (Decision 6): a family would meet the same refusals.
- **Gemma answers in JSON mode come in a Markdown fence** (```` ```json … ``` ````, 4 of 4 text answers), which the
  app's client rejects (`AiInvalidOutput`). JSON mode for Gemma would need the adapter to take a whole-answer fence
  off (measured offline: the inner object matched the schema each time).
- **One free text model can write stories, slowly.** `z-ai/glm-5.3:free` (asked as `~z-ai/glm-latest:free`, served by
  Decart) wrote 3 of 3 valid stories in JSON mode with one send each and kept the family's two own lines word for
  word. But each took **128–203 s** (7,000–12,000 reasoning tokens), beyond the app's 120 s timeout, and its first two
  rounds (6 stories) were lost to upstream 429s ("temporarily rate-limited upstream"). `recursive/flint-v1.1:free`
  timed out on 6 of 6 stories (no answer within 240 s), although it answered the short probe in 6–10 s.
- **The free tier itself was never the limit:** no per-minute or daily 429 from OpenRouter (22 free requests of the
  key's 1,000 a day were used; a 429 doesn't count), no 402. Every 429 came from the provider behind the free endpoint
  (210 in all). That is the limit a family meets, and buying credits doesn't lift it (the error suggests the
  provider's own key: "add your own provider key to use your own limits").
- **For the plan "free models as a preferred choice":** the hard requirements can be read from the model list and the
  endpoints API except the data policy, which needs a probe (a text request answers it: the refusal is OpenRouter's
  routing, before any provider). The quality can't be read anywhere, and the free models' availability changes by the
  hour. Recommendation below: offer only free models that were measured, keep the paid default as the fallback, and
  treat a free model's upstream 429 as "busy, try later or use the paid model", not as a failure of the family's key.

## Method
- **Discovery (Decision 1):** `GET /api/v1/models` (public, no key): every model with a `:free` slug or zero prices
  and text output, without `openrouter/free` (a router to a random model); per model
  `GET /api/v1/models/{author}/{slug}/endpoints` for its providers, `supported_parameters`, context and output caps,
  status and uptime. Recorded in [`free-models/raw/candidates.json`](free-models/raw/candidates.json).
- **Probes:** per candidate, through the app's own `PolicyGateway` and `OpenRouterClient` (kid-safe preamble, limits,
  output check, `provider.data_collection: "deny"`, `require_parameters: true`) with an eval transport that rewrites
  the body for JSON mode (`response_format: {type: json_object}`, the request's JSON Schema appended to the system
  message; Decision 3): for vision models the app's scan request on a **synthetic drawing** the harness paints (no
  child's drawing), and for every model a text request (three colours as a JSON object). The strict schema mode is
  probed too where a vision model lists `structured_outputs` and answered. **Gate:** the scan step refuses a model
  whose image probe didn't answer under deny; no real photo goes out before that.
- **Rate limits (Decision 6):** one request at a time, at least 4 s apart (12 s for the second process that ran the
  writer); on a 429 its kind is recorded (OpenRouter's per-minute or daily limit from `X-RateLimit-*`, or the provider
  named in the error's metadata) and the request is tried again after 30 s, 2, 5, 10 and 10 minutes (6 sends, 27.5
  minutes); undecided candidates were probed again every 30 minutes. Each 429 in
  [`free-models/raw/rate-limits.jsonl`](free-models/raw/rate-limits.jsonl).
- **Cost (Decision 7):** the transport refuses any slug without `:free` and stops on any reported cost or a 402; the
  tripwire `KRITZEL_EVAL_BUDGET_USD=0.01`. Every recorded answer reported 0.
- **Writer (Decision 10):** the app's writer (`test/eval/story_eval.dart`, flow c, one retry and one repair round) on
  three of the story spike's inputs (`room-box` de, `animals-lines` en, `cat-hearts` de with two own lines), JSON mode,
  each send timed out after 240 s (twice the app's 120 s); stories kept locally in `build/eval/free-models/writer/`.
- **Harness:** `test/eval/free_models_eval.dart` (discovery, synthetic drawing, JSON-mode transport, schema check,
  repair round, back-off, scores and tables), its offline dry-run test (runs in every `flutter test`) and the live
  steps in `test/eval/free_models_eval_test.dart` (skipped without the key). The scan step can take a whole-answer
  Markdown fence off before the app's client reads it (`KRITZEL_FREE_UNFENCE=1`, the recorded shape stays `fenced`);
  it was never needed, since no scan ran.

## Candidates and probes
The public list on 2026-12-20 (unchanged from 02:30 to 18:18 UTC): 14 free models. "Params" are the list's
`supported_parameters` that matter here (`so` = `structured_outputs`, `rf` = `response_format`); status and uptime are
the endpoint's (`status` 0 = normal, negative = degraded; uptime of the last day in %).

| Model | Input | Endpoint (status, uptime) | Params | Context / max output | Image probe (deny) | Text probe (deny) |
|---|---|---|---|---|---|---|
| `google/gemma-4-31b-it:free` | image, text, video | Google AI Studio (0, 100) | rf | 262k / 32,768 | rate-limited upstream, 9 of 9 passes | answered in a fence once (07:32), else rate-limited |
| `google/gemma-4-26b-a4b-it:free` | image, text, video | Google AI Studio (0, 100) | rf | 262k / 32,768 | rate-limited upstream, 9 of 9 passes | answered in a fence 3 times, else rate-limited |
| `nvidia/nemotron-3.5-super-vl:free` | text, image, video | Nvidia (−2, 73) | so, rf | 1M / 131,072 | **refused (data policy)** | refused (data policy) |
| `nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` | text, audio, image, video | Nvidia (−5, 0.1) | – | 256k / 65,536 | **refused (data policy)** | refused (data policy) |
| `z-ai/glm-5.3:free` | text | Decart (−2, 79) | so, rf | 1M / 943,718 | – | answered, valid (11:14; rate-limited in 4 passes before) |
| `~z-ai/glm-latest:free` (alias of GLM 5.3) | text | as GLM 5.3 | so, rf | 1M / 943,718 | – | answered, valid (`z-ai/glm-5.3:free` answered) |
| `recursive/flint-v1.1:free` | text | Recursive (0, 100) | rf | 262k / 235,929 | – | answered, valid (9.5 s) |
| `~recursive/flint-latest:free` (alias) | text | as Flint 1.1 | rf | 262k / 235,929 | – | answered, valid (5.9 s) |
| `prime-intellect/intellect-4:free` | text | PrimeIntellect (0, 100) | so, rf | 1M / 131,072 | – | **refused (data policy)** |
| `liquid/lfm-3-1.7b:free` | text | Liquid (0, 100) | so, rf | 262k / 8,192 | – | **refused (data policy)** |
| `nvidia/nemotron-3.5-lightning:free` | text | Nvidia (0, 100) | – | 1M / 65,536 | – | **refused (data policy)** |
| `nvidia/nemotron-3-ultra-550b-a55b:free` | text | Nvidia (−5, 96) | – | 1M / 65,536 | – | **refused (data policy)** |
| `scaledown/toolcall:free` | text | ScaleDown (−2, 95) | – | 1M / 900k | – | unsupported (no `response_format`) |
| `scaledown/toolcall-fast:free` | text | ScaleDown (0, 100) | – | 100k / 90k | – | unsupported (no `response_format`) |

Not free: `google/lyria-*` (a price per request, audio out). Left out: `openrouter/free` (non-goal).

- **Data policy:** a refusal is OpenRouter's 404 "No endpoints found matching your data policy (Free model
  training)", answered in about 0.1 s before any provider sees the request. Where both probes were decided (the two
  Nvidia vision models), the text probe gave the same verdict as the image probe. The Gemmas' image probes never got a
  404, only the provider's 429 after routing, so their endpoint accepts deny for pictures too; only an answer was
  missing.
- **Output caps:** every vision candidate's output cap (32,768 and more) holds the app's caps (`scanMaxOutputTokens`
  and `partsMaxOutputTokens` 12,000, `storyMaxOutputTokens` 16,000); every context is far above the requests.
- **Strict schema:** no free vision model with a deny-accepting endpoint lists `structured_outputs`; the Gemmas offer
  only `response_format` (JSON mode). GLM 5.3 lists both, so the app's strict mode would reach it for the `story` slot
  (not measured: the writer ran in JSON mode).

## Results: scan, parts and cut assist
Not measured: the scan step's gate refused both Gemmas (no answered image probe under deny), and no other free vision
model accepts deny. Decision 2 allowed up to two more vision candidates; there were none. The harness, the tables and
the cut assist option (`KRITZEL_CUT_OUT_ANSWERS`, `KRITZEL_CUT_OUT_MASKS` in
`test/features/drawings/review/cut_out_quality_eval_test.dart`) are ready for a later run (see "Reproduce").

| Model | Probe under deny | Q1–Q8 | Verdict |
|---|---|---|---|
| `google/gemma-4-31b-it:free` | accepted (routed), never answered on an image | not measured | not usable in practice (2026-12-20) |
| `google/gemma-4-26b-a4b-it:free` | accepted (routed), never answered on an image | not measured | not usable in practice (2026-12-20) |
| `nvidia/nemotron-3.5-super-vl:free` | refused | – | fails the hard requirements |
| `nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` | refused | – | fails the hard requirements |

What is known about Gemma's quality comes from the paid `google/gemma-4-31b-it` in [AI scan](ai-scan.md): 13 of 18
actors at IoU 0.5 (weak boxes), below Q2's 16 of 18. The free variant serves the same weights, so even when Google AI
Studio answers, the 31B scan is likely "fails Q2"; the 26B was never measured.

## Rate limits met
| Model | Step | 429s | Kind | Provider | Answered sends |
|---|---|---|---|---|---|
| `google/gemma-4-31b-it:free` | probes (9 passes) | 84 | upstream | Google AI Studio | 1 (text, fenced) |
| `google/gemma-4-26b-a4b-it:free` | probes (9 passes) | 76 | upstream | Google AI Studio | 3 (text, fenced) |
| `z-ai/glm-5.3:free` and its alias | probes | 18 | upstream | Decart | 3 |
| `~z-ai/glm-latest:free` | writer, rounds 1 and 2 | 32 | upstream | Decart | 3 (round 3) |
| all | – | 0 | per-minute or daily (OpenRouter) | – | – |

- The error was the same each time: 429 "Provider returned error", raw "… is temporarily rate-limited upstream.
  Please retry shortly, or add your own provider key to use your own limits". OpenRouter's own limits (20 a minute;
  1,000 a day for this key, which has bought credits) were never reached: 22 free requests counted all day.
- Google AI Studio's free Gemma turned away every image request for 17 hours in a row (four short text requests got
  through). Decart's GLM answered some short probes but turned away the writer's long requests until 11:23 UTC. A
  pattern by time of day can't be told from one day.
- No 402. The key's usage rose from 3.0223 to 3.0555 USD between 02:31 and 19:51 UTC while every response of this
  spike reported cost 0 and only `:free` slugs were sent; other sessions' paid runs share this key.

## Writer
`~z-ai/glm-latest:free` (answered by `z-ai/glm-5.3:free` through Decart), JSON mode, round 3 (11:23 UTC):

| Input | Valid | Sends | Time | Output (reasoning) tokens | Scenes | Own lines | Notes |
|---|---|---|---|---|---|---|---|
| `room-box` (de) | yes | 1 | 127.5 s | 9,803 (7,085) | 3 | – | a song in rhyme, a sensible ending; one scene without weather |
| `animals-lines` (en) | yes | 1 | 202.9 s | 15,501 (12,000) | 3 | – | the prompt's two lines kept as the first two lines; hide and seek through to "your turn" |
| `cat-hearts` (de, two own lines) | yes | 1 | 193.2 s | 14,625 (12,000) | 3 | 2 of 2 kept word for word | the lines in order, the narrator line as narrator |

- Read by eye against the default's stories (story spike): short, warm, on topic and in the asked language; the
  names come from the figures; nothing unsuitable. The writer's check reported starting sizes outside 0.1–3 as needs
  (3, 3 and 6 per story); not compared with the paid models' counts.
- **Time is the problem:** 128–203 s, all three above the app's 120 s timeout, so in the app today all three would
  fail with "provider unavailable". The reasoning took 7,000–12,000 tokens; a lower reasoning effort (in
  `models.json`) might bring it under the timeout, not measured.
- Rounds 1 (05:00 UTC) and 2 (08:09 UTC): 6 of 6 stories lost to upstream 429s after the full back-off (about 27.7
  minutes each).
- `recursive/flint-v1.1:free`: 6 of 6 stories without an answer within 240 s (rounds 1 and 2), one send each; it
  answers short requests in 6–10 s, so long outputs seem to stall. Not usable for the writer.

## Which models pass
| Slot | Free model | Verdict (Decision 4) |
|---|---|---|
| scan (`vision`) | none | no free vision model accepted deny and answered on 2026-12-20 |
| parts | none | as the scan |
| story | `z-ai/glm-5.3:free` | **borderline** for the owner: valid 3/3, own lines kept, good stories; too slow for the app's 120 s timeout and often busy upstream |
| story | `recursive/flint-v1.1:free` | fails (no answer within 240 s) |

So a free choice in the model picker would today have nothing to offer for the scan and the parts, and at most GLM
5.3 for the writer, with a longer timeout or a lower reasoning effort, and a clear "busy" message.

## Requirement check for the app
The input for the plan "Free models as a preferred choice" (`TASKS.md`, alongside the batch "One-tap story").

**1. What the model list and the endpoints API answer** (public, no key; the picker already fetches `GET /models`):

| Requirement | Where | Field | Example (`google/gemma-4-31b-it:free`) |
|---|---|---|---|
| free | `GET /models` | `id` ends with `:free`, `pricing.prompt` = `pricing.completion` = `"0"` (and no `pricing.request`) | `"pricing": {"prompt": "0", "completion": "0"}` |
| image input (scan, parts) | `GET /models` | `architecture.input_modalities` contains `image` | `["image", "text", "video"]` |
| output mode | `GET /models` (union of providers), `…/endpoints` (per provider) | `supported_parameters`: `structured_outputs` + `response_format` for the strict mode, `response_format` alone for JSON mode | `["include_reasoning", "max_tokens", "reasoning", "response_format", "seed", …]` |
| output cap | both | `top_provider.max_completion_tokens` / endpoint `max_completion_tokens` ≥ the slot's cap (12,000 scan and parts, 16,000 story) | `32768` |
| context | both | `context_length` | `262144` |
| health | `…/endpoints` | `status` (0 normal, negative degraded), `uptime_last_1d` | `0`, `100` |

**2. What needs a probe:** the **data policy**. Neither API has a data-policy field (checked on 2026-12-20: no
`data_collection` or training field in the model or the endpoint), and the free endpoints that log prompts for
training are refused only at request time (404 "No endpoints found matching your data policy (Free model
training)"). A **text-only request** under `data_collection: deny` gives that verdict without any picture: the refusal
is OpenRouter's routing decision (about 0.1 s, before any provider), and where both were decided the text and the
image probe agreed. So the app can check the data policy with a tiny text request (no drawing, a few tokens, free)
before it offers a free model, and again when a 404 of that kind comes back. Caveat: a busy provider answers that
probe with a 429, which says "accepted but busy" (a refusal would have been the 404); the app may treat a 429 on the
probe as "accepted for now".

**3. What only a measured list can say:** the **quality** (boxes, roles, names, tags, parts, the cut assist, the
writer's stories), the **time** (the writer's 128–203 s), whether **JSON mode needs a repair round** and how often a
provider is **busy**. None of it can be read from the API, and one day's run says little about the next.
Recommendation (the owner decides): offer as "free" only models measured against the bars of Decision 4 and listed in
`models.json` (with their mode, effort and a timeout), shown only while the live list offers them and the text probe
passes; other free models either not at all or only behind "free, untested" in the full list. Since today no free
vision model passes, the scan and parts slots would show no free choice.

**4. What JSON mode needs in `ai_access`** (from this run and the probes; an ADR-0016 amendment):
- the body change: `response_format: {type: json_object}` instead of the strict schema, the request's JSON Schema as
  text after the consumer's instructions ("Answer with one JSON object that matches this JSON Schema: …"), `provider`
  unchanged (`data_collection: deny`, `require_parameters: true`);
- taking a **whole-answer Markdown fence** off before the output check (Gemma fenced 4 of 4 answers; the inner object
  was valid), and nothing more lenient;
- a **schema check** of the answer (the portable subset: types, required fields, enums, closed objects), since JSON
  mode doesn't enforce the schema; whether the scan then needs a repair round could not be measured (no scan ran). The
  writer has its own repair round already; GLM didn't need it (3 of 3 valid first try);
- `AiModelInfo` knowing the mode a model supports (`structured_outputs` or only `response_format`), so the picker's
  filter (today: both parameters required) admits JSON-mode models where the slot allows it;
- a **per-model timeout** (or a lower reasoning effort) for slow free models: the app's 120 s is too short for GLM 5.3.

**5. User-facing notes:**
- "Free models are shared and often busy": a provider's 429 (`AiRateLimited` without a daily reset) says "busy, try
  again in a few minutes or switch to the paid model", not "your limit is used up";
- the daily cap (50 free requests a day, 1,000 with 10 USD of credits bought) with the reset time, as today;
- "may disappear": a free model that is gone from the list or answers the data-policy 404 is hidden and the paid
  default is used, with a note;
- the paid default stays the fallback per slot.

**Owner's answers (2026-12-20):** "your questions: 1. as recommended 2. add a setting, which enables display of unknown
or unmeasured free models, with an explicit warning." So the plan "free models as a preferred choice" waits until a
free model passes a 0 USD recheck before the beta; D3 (the output mode and the check-and-repair round in `ai_access`)
and the "free model busy" message go into the easy AI access batch; and the picker shows only measured models by
default, with a parent-gated setting that also shows unknown or unmeasured free models with an explicit warning
(`TASKS.md`, FIRST_DRAFT.md "Free and local models (owner, 2026-12-20)").

**For the beta (FIRST_DRAFT.md, "Easy AI access for the beta"):** free models through an account the project provides
would meet the same upstream limits as here, shared by every family using that account; on 2026-12-20 that would
have meant no scan at all and stories only after hours. A free model is not a reliable way to give every family the
full function; it is at most an extra for the writer.

## Reproduce
From the worktree root, one step at a time (the key is read inside the command and never printed):

```sh
# the key's usage and free counter
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" KRITZEL_FREE_STEP=key \
  flutter test test/eval/free_models_eval_test.dart --plain-name "live step"
# list and probe (KRITZEL_FREE_PROBE_ONLY=<ids> probes only these again)
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" KRITZEL_FREE_STEP=probe \
  flutter test test/eval/free_models_eval_test.dart --plain-name "live step"
# scans and parts on the six photos (refuses a model without an answered image probe)
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" KRITZEL_FREE_STEP=scan \
  KRITZEL_EVAL_MODELS=google/gemma-4-31b-it:free KRITZEL_FREE_RUN=1 KRITZEL_FREE_UNFENCE=1 \
  flutter test test/eval/free_models_eval_test.dart --plain-name "live step"
# the writer on three inputs
KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" KRITZEL_FREE_STEP=story \
  KRITZEL_EVAL_MODELS=z-ai/glm-5.3:free flutter test test/eval/free_models_eval_test.dart --plain-name "live step"
# the tables from the raw files (offline)
KRITZEL_FREE_STEP=tables flutter test test/eval/free_models_eval_test.dart
```

The cut assist on a new answer set: `KRITZEL_EVAL_DETAILS=1 KRITZEL_CUT_OUT_ANSWERS=docs/evaluations/free-models/raw/<model>/run-1`
with `flutter test test/features/drawings/review/cut_out_quality_eval_test.dart`, then
`python -I scripts/cut_out_sam.py --findings . <name> <encoder.onnx> <decoder.onnx> <out-dir>` in a throwaway venv
(`numpy`, `opencv-python-headless`, `onnxruntime`), then the test again with `KRITZEL_CUT_OUT_MASKS=<out-dir>`.
