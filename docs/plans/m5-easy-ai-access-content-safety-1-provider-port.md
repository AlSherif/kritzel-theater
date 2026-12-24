---
type: Plan
title: "M5 · Easy AI access & content safety · 1/8 · The provider port, one repair loop and free models in the settings"
description: "First plan of the batch 'Easy AI access & content safety' (ADR-0027): ai_access gets enforced parts (gateway, settings), a provider port with provider definitions as data (today's OpenRouter connection becomes the first definition), the review's D3 (the gateway chooses each model's output mode, runs the consumer's answer check and one repair send that estimate counts) with E4 (the translator's and the writer's copies of the send-retry-repair loop go), the 'free model busy' message, and the parent-gated setting that shows unmeasured free models with a warning (the picker otherwise offers only measured models). No service, no new provider yet. Live check up to 0.10 USD on the owner's eval key."
tags: [plan, ai_access, provider, gateway, repair, free-models, settings, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: provider-port
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 1/8 · The provider port, one repair loop and free models in the settings

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 1 (replaces the D3 bullets under the
postponed free-models line, the review's E4 placement, and the "show unmeasured free models" line). Inputs:
[ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md) (decision 1: providers behind a port, as data where
possible); the "Story writing" review's D3 ([review](../evaluations/architecture-review-story-writing.md)); the
"One-tap story" review's E4 ([review](../evaluations/architecture-review-one-tap-story.md)); the owner on free models
(2026-12-20: "add a setting, which enables display of unknown or unmeasured free models, with an explicit warning";
2026-12-21, decision 11: "we can allow free models via the settings", the clarification approved on 2026-12-21, "The rest as
recommended": FIRST_DRAFT.md, "Easy AI access: the owner's decisions"). Mode **detailed**: the gateway's public behaviour and every
AI consumer's send path change.

**When and where:** first plan of the batch, after the architecture review of "Lighting & looks" is merged; worktree
`../kritzel-theater-next`, branch `feat/provider-port` from `origin/main` (record the SHA; the planning baseline above
is older: "Lighting & looks" and the review fixes land in between, re-read what they changed in `ai_access` and in the
writer first).

## Outcome and scope
- **Outcome:**
  - `ai_access` has two enforced parts, `gateway` (today's request, consent, cost gate, policy gateway, output check,
    OpenRouter client, consent dialog, `ensureAiSend`, `AiSendNotice`) and `settings` (`AiSettingsScreen`, the model
    picker; `settings → gateway`), reached through `ai_access.dart` as today;
  - one provider port with the first provider definition (the family's own OpenRouter key);
  - one send-check-repair loop in the gateway, used by every consumer;
  - the free models' setting and messages.
- **Acceptance:**
  - every existing AI consumer (scan, parts, assessment, stage set description, writer, translator, one-tap) works
    unchanged for the family;
  - the writer's and the translator's own send-retry-repair loops are gone (only the writer's domain repair, lost own
    lines, stays);
  - `estimate` counts the repair send;
  - a 429 on a `:free` model from upstream reads "This free model is busy; try again in a few minutes or use the paid
    model" (German too), the daily limit keeps its message;
  - with the new setting off the picker lists only the models of `assets/ai_access/models.json`, with it on it also
    lists OpenRouter's other free models under a warning;
  - the boundary check enforces `parts.ai_access`;
  - all gates of CLAUDE.md "Build & test".
- **Non-goals:**
  - no Kritzel AI provider or key service (plans 5, 6);
  - no own endpoint (the offline batch; this plan only makes it a definition away);
  - no audience or word check (plans 2, 3);
  - no renaming of the `OpenRouter…` adapters in `drawings` and `stories` (A13, with the own endpoint);
  - no free model as a preferred choice (postponed until one passes the 0 USD recheck).

## Repository and architecture
- Today: `lib/features/ai_access/{domain,data,presentation}/` (about 3,460 lines): `policy_gateway.dart` (the
  gateway's order: consent → key → limits → preamble → model → provider → output check), `open_router_client.dart`
  (the only HTTP client, `data_collection: deny`, `require_parameters`, reasoning per model), `ai_settings_screen.dart`,
  `model_settings.dart`, `ai_limit_message.dart`, `ai_problem_message.dart`. Consumers with their own loops:
  `lib/features/stories/writing/data/openrouter_script_author.dart` (up to three sends with a repair) and
  `openrouter_story_translator.dart` (E4's copy). The network guard (`test/architecture/network_guard_test.dart`)
  allows `package:http` only in `ai_access/data`; the channel home guard already accepts a part's `data/`.
- **Parts** (isaqb, planning mode): `gateway` (bottom) and `settings` (→ `gateway`) now; later plans add `safety`
  (plan 2, below `gateway`), `kritzel_ai` (plan 6, → `gateway`) and `purchases` (plan 7, → `kritzel_ai`, `gateway`).
  `architecture-rules.json` gains `parts.ai_access` and `partDiagrams.ai_access`; the network guard allows
  `package:http` in `ai_access/<part>/data/`.
- **The provider port** (in `gateway/domain/`, pure):

```dart
/// One AI provider the gateway can send to. Definitions are data (ADR-0026, ADR-0027 decision 1).
final class AiProviderDefinition {
  final String id;              // 'openrouter-own' now; 'kritzel-ai' (plan 6), 'own-endpoint' (offline batch)
  final Uri baseUrl;            // https://openrouter.ai/api/v1
  final String keyEntry;        // secure-storage entry the key is read from
  final Map<String, Object?> providerFields; // {'data_collection': 'deny', 'require_parameters': true}
  final bool allowsFreeModels;  // false for 'kritzel-ai' (decision 11)
  final JsonExtras extras;      // unknown keys kept
}

abstract interface class AiProvider {
  AiProviderDefinition get definition;
  Future<ProviderAnswer> send(ProviderRequest request); // one HTTP send, no retries
  Future<KeyStatus> keyStatus();                         // GET /key: label, limit, usage, remaining
  Future<List<ModelInfo>> models();                      // the live model list with capabilities and prices
}
```

  `assets/ai_access/providers.json` holds the definition(s) (envelope `{"format": "kritzel-theater.ai-providers",
  "version": 1, "providers": [...]}`, unknown keys kept); the chosen provider id lives in `shared_preferences`
  (`ai_access.provider`, default `openrouter-own`). `OpenRouterClient` becomes the adapter `OpenAiCompatibleProvider`,
  built from a definition. The consent stays bound to the provider (today its base URL; from now its id, with a
  migration that maps a stored base URL to `openrouter-own`).
- **D3, one loop in the gateway:**
  - `AiRequest` gains `check` (an `AnswerCheck`: the consumer's pure check of the parsed answer, returning problems as
    short English sentences);
  - the gateway chooses the output mode from the model's capabilities: a strict JSON schema where `models()` reports
    structured outputs, otherwise JSON mode with the schema in the instruction plus the structural output check;
  - it sends, runs the output check and the consumer's check, and on problems sends **one** repair (the answer plus
    the problems);
  - `estimate` counts both sends (`maxUsd` with two outputs);
  - the cost gate and today's spend count every send;
  - a second failure returns `AiInvalidOutput` with the last answer kept in the failure (never dropped: the owner's
    "never cut or drop AI output").
- **Slot requirements in one place:** `SlotRequirements` (image input for `vision`, structured or JSON output, the
  minimum context) decides what the picker may offer and what the gateway accepts.
- **The picker:** by default only the slot's models in `models.json` (recommended first, as today). A parent-gated
  switch "Show unmeasured free models" (`ai_access.showUnmeasuredFree`, off) adds OpenRouter's other `:free` models
  that meet the slot's requirements, under a warning: quality not checked; may be slow, busy or gone; the data policy
  checked by a text probe only. Paid models not in `models.json` stay hidden (the line as decided 2026-12-20). A
  definition with `allowsFreeModels: false` never lists or sends `:free` models (used by plan 6).

```mermaid
flowchart LR
  consumers["drawings, stories consumers (changed: no own loops)"] -->|AiRequest with check| gw["gateway part (changed): consent, limits, preamble, mode, check, one repair"]
  gw --> port["AiProvider port (new)"]
  port --> oa["OpenAiCompatibleProvider (changed from OpenRouterClient)"]
  defs[("providers.json (new)")] --> oa
  settings["settings part (new folder): picker, free-models switch (new)"] --> gw
  oa --> or[[OpenRouter]]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Parts in `ai_access` | `gateway` and `settings` now; `safety`, `kritzel_ai`, `purchases` from plans 2, 6, 7 | The batch roughly doubles the module (about 3,500 → 8,000 lines); parts keep each concern graspable like `drawings`, `stories`, `audio` and `theater`; a new top-level module for purchases is not needed while credits are AI budget (I2) | isaqb |
| 2. Providers as data | `providers.json` with definitions, one adapter `OpenAiCompatibleProvider` | ADR-0026 (open, definition-driven), ADR-0027 decision 1; the own endpoint and Kritzel AI become definitions, not new clients | ADR-0027 |
| 3. One repair in the gateway | The consumer passes a pure `AnswerCheck`; the gateway sends at most one repair; the writer keeps only its domain repair (lost own lines) on top | D3 (accepted 2026-12-20), E4; today's writer allows three sends: the live check (Decision 6) shows whether one gateway repair plus the domain repair keeps validity | review |
| 4. Free models | With the family's own key: measured models by default, a parent-gated switch shows the unmeasured free ones with a warning; with Kritzel AI (plan 6): none | The owner's setting (2026-12-20) and decision 11 as clarified (decided 2026-12-21: "The rest as recommended") | owner |
| 5. "Free model busy" | An upstream 429 on a `:free` model (no daily-limit headers, not the key's daily count) → `AiRateLimited(freeModelBusy: true)`, message "This free model is busy; try again in a few minutes or use the paid model" with the AI settings as the way out | [free-models](../evaluations/free-models.md): 210 upstream 429s; "your limit is used up" was wrong | owner 2026-12-20 |
| 6. Live check | The writer (flow c, 6 stories) and the translator (3 translations) on the default model through the new loop, compared with the stored rounds' validity; up to **0.10 USD** on the owner's eval key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, read only inside the command, never printed; about 2.4 USD left), usage noted before and after | The repair loop moves; validity must not drop | owner budget |

## Tasks
### T1 — Parts and guards
- Move `ai_access`'s files into `gateway/` and `settings/` (`git mv`, no behaviour change); `ai_access.dart` exports the
  same names; `architecture-rules.json` `parts.ai_access` and `partDiagrams`; the level-2 diagram on
  `docs/modules/ai_access.md`; network guard and any test paths.
- Check: `python3 scripts/check_boundaries.py` 0 violations; `flutter test`; `flutter analyze`.

### T2 — Provider port and definitions
- `AiProviderDefinition`, `AiProvider`, `KeyStatus`, `ModelInfo` in `gateway/domain/`; `providers.json` + its reader
  (unknown keys kept, tests for a newer version and an unknown provider kind); `OpenAiCompatibleProvider` in
  `gateway/data/`; the chosen provider in `shared_preferences`; the consent bound to the provider id with the stored
  base URL migrated; `appOverrides()` wires it.
- Check: unit tests of the reader, the adapter (a fake HTTP client: deny fields sent, reasoning only where configured)
  and the consent migration.

### T3 — Output mode, answer check, one repair
- `AnswerCheck` on `AiRequest`; the mode choice from `ModelInfo`; the loop with one repair; `estimate` with two sends;
  spend counted per send; `AiInvalidOutput` keeps the last answer. Consumers: `OpenRouterScriptAuthor` and
  `OpenRouterStoryTranslator` pass their checks and lose their loops (the writer keeps its domain repair);
  `drawings`' analyzers pass their checks where they re-ask today.
- Check: gateway unit tests (valid at once, valid after a repair, invalid twice, repair counted in `estimate` and in
  the spend); the writer's and translator's tests updated; `flutter test`.

### T4 — Slot requirements, the picker, the free-models switch and message
- `SlotRequirements`; the picker filtered by `models.json` unless the switch is on; the switch with its warning (parent
  gate, as the settings hub already is); the `freeModelBusy` case in `ai_problem_message.dart` and
  `ai_limit_message.dart`; ARB strings in `app_en.arb` and `app_de.arb`.
- Check: widget tests of the AI settings at phone and tablet sizes (portrait and landscape): switch off lists only
  `models.json`, on lists a fake free model with the warning; a message test for the busy 429.

### T5 — Live check, docs, delivery
- Decision 6; results in [story-generation](../evaluations/story-generation.md) (a short "Gateway repair" section).
- Docs: `docs/modules/ai_access.md` (parts, provider port, the loop, the switch), [ADR-0016](../architecture/adr/0016-ai-access-gate.md)
  amendment (provider port, one repair, output mode), architecture §5 (`ai_access` row: parts), `CLAUDE.md` "Parts
  inside a module" (`ai_access` parts), `TASKS.md` (this line ticked; the D3 bullets under the postponed free-models
  line point here), `docs/log.md`.
- Batch pipeline (CLAUDE.md): `/code-review` medium, PR, CI green, merge, next branch `feat/audience-setting`.
- Check: OKF validator (2 known warnings), boundary check 0.

## Verification
All gates of CLAUDE.md "Build & test"; the integration tests that send to a fake gateway (`ai_settings_test`, the
scan and story tests) on the Android phone and tablet in CI. Deferred: the owner's look at the free-models switch on a
phone (with the eval key).

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/stories/writing/**`, `lib/features/drawings/**` (only
the consumers' send paths and checks), `lib/app/app_overrides.dart`, `assets/ai_access/**`, `lib/core/l10n/*.arb`,
`test/**`, `integration_test/**`, `architecture-rules.json`, `docs/**`, `CLAUDE.md`, `TASKS.md`. Agreed extension: paid
OpenRouter requests (text only) within 0.10 USD on the owner's eval key (Decision 6). No new dependency. VCS writes as
the batch pipeline describes. Blocking questions: none (decision 11's yes changes only plan 6).

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21; the parts, the provider
port as data, D3's placement). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: the free models' decision marked as decided; the numbering. No change of scope.

## Execution notes (nonbinding)
- Pre-existing changes at start (2026-12-24): none (working tree clean on `feat/provider-port` at `b4175da9` = `origin/main` `e41f17d3` + plan shadows' four unpushed close-out commits, kept as CLAUDE.md describes). Planning baseline `e2b967d` predates the history rewrite of 2026-12-23; re-read `ai_access`, the writer and the translator on `e41f17d3`: since the plan, effects-round-2 (#196) raised `maxTextCharacters` to 22,000 and the writer's LLM format to 3, the review fixes (#192–#194) moved "Make a story" into `stories/maker`; nothing changes the plan's design. Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session (launch message).
- T1 done: `ai_access/gateway/{domain,data,presentation}` (everything but the settings screen) and `ai_access/settings/presentation/ai_settings_screen.dart` (`git mv`, no behaviour change); part entries `gateway/gateway.dart` (domain + presentation, no `data/`) and `settings/settings.dart`; `ai_access.dart` exports the same names; `architecture-rules.json` `parts.ai_access` (`gateway`, `settings → gateway`) and `partDiagrams.ai_access`; the level-2 diagram on `docs/modules/ai_access.md`; the network guard allows `ai_access/<part>/data/`; test, eval, tool and integration-test imports moved. Boundary check 0 violations; `flutter analyze` clean; architecture, ai_access and app tests pass (389).
- T2 done: the provider port (`definition`, `send(apiKey:, model:, request:, mode:)`, `keyStatus`, `models`, `exchangeCode`), definitions as data (`assets/ai_access/providers.json`, `readProviderCatalog`: unknown fields and newer versions kept with a note, broken/non-https/duplicate entries left out, an unknown kind kept but unusable), `ProviderSettings` (`ai_access.provider`, default and fallback `openrouter-own`) and `ChosenProvider`, `OpenAiCompatibleProvider` (was `OpenRouterClient`, `git mv`), `aiProviderProvider` (was `openRouterClientProvider`), the consent stored with the definition's id (an old base-URL consent migrated), the key entry from the definition. Decisions: `KeyInfo` and `AiModelInfo` keep their names (they already are the plan's key status and model info; a rename only churns files); the port takes the key as a parameter (the connection checks a pasted key before storing it); `definition()` is async (an asset) and `ChosenProvider` loads lazily; the provider is wired inside `ai_access`, not in `appOverrides()` (no cross-module port); the consent id of the default comes without reading the asset (widget tests can't load assets in fake async); definitions must be https (the offline batch may relax it for an own LAN endpoint).
- T3 done: `PolicyGateway`'s one loop (`AiRequest.check`/`repair`, `AnswerVerdict` with blocking or soft problems, `AiResult.sends`/`problems`/`repair`/`otherAnswer`, `AiInvalidOutput` with the last answer, `AiFailure.lastAnswer` on a failed repair), the output mode from the model list (kept 30 min; JSON mode puts the schema in the instructions), `SlotRequirements` (images, structured or JSON output, 32,000 tokens of context when named, no `:free` where the definition allows none), `estimate` counts the repair; the writer and the translator pass their checks and repair requests, their own loops gone (the writer keeps its domain repair for lost own lines, its own extra send). Decisions: only requests with a check are repaired, the scan, parts, assessment and stage set description send once (their readers keep what they can't map, ADR-0026, so there is nothing blocking to repair, and an extra send would only cost); a consumer may pass its own repair wording, else the gateway's generic one; soft vs blocking keeps the writer's "a hints-only answer is kept" behaviour; a repair's failure is rethrown with the first answer (the family sees the real cause, the answer is never dropped); the eval harnesses count each send through a provider hook (`test/eval/send_hooks.dart`) since one `complete` may send twice. Tests: `gateway_repair_test.dart` (18), `provider_port_test.dart` (16), the consumers' fakes on the real gateway (`ScriptedGateway`).
- T4 done: `AiRateLimited.freeModelBusy` (a 429 on a `:free` model without `X-RateLimit-*` headers, or inside a 200 body, and no daily limit), `AiProblem.freeModelBusy`, `AuthorAiProblem.freeModelBusy`, `StageSetAnalysisProblem.freeModelBusy` (deviation: `stories/stage_sets` is outside the plan's authority list, but it is an AI consumer the acceptance names and its exhaustive mapping needs the case), `AnalysisRateLimited.freeModelBusy`; the message "This free model is busy; try again in a few minutes or use the paid model" (de too), leading to the AI settings; the picker lists only `models.json`'s default and recommended models plus the one in use (so a choice never vanishes), the switch "Show unmeasured free models" (`ai_access.showUnmeasuredFree`, in `ModelSettings`; below the slots, behind the settings hub's parent gate; hidden when the definition allows no free models) adds the `:free` models meeting `SlotRequirements` under a warning, marked "Unmeasured". Widget tests at four sizes in en and de, the busy message tests, `ai_settings_test` (integration) adapted: Haiku instead of the unlisted Qwen, the switch and the warning. T2–T4 are one commit: they share files (the gateway loop changes the consumers' fakes, the busy case runs through the same mappings) and don't build apart.
- T5 live check and docs done: 6 writer stories (flow c, Muse Ember 1.1 `low`, made-up drawings) 6/6 valid, one after the gateway's repair, and 3 translations 3/3 valid in one send, 0.0092 USD of the 0.10 cap by the harness's count (key usage 0.6881 → 0.6960 USD right after, the translations not yet booked); `KRITZEL_EVAL_SAMPLES` added to the translation eval for the three samples. Results in `docs/evaluations/story-generation.md` ("Gateway repair"). Docs: `docs/modules/ai_access.md` (parts, provider port and definitions, the loop, the output mode, the switch, data, internal layout), the ADR-0016 amendment of 2026-12-24, architecture §5 (`ai_access` row with its parts) and the network-guard mentions (§1 quality table, §8), `CLAUDE.md` (the `ai_access` parts; the client's path), `TASKS.md` (plan line and the unmeasured-free-models line ticked; the D3 bullets annotated: B12's image answer not built, no consumer yet; the scan, parts, assessment and stage set description pass no check, with the reason), `docs/log.md`, `docs/modules/stories.md` and the writer's and translator's port comments (the loop is the gateway's). The doc edits of `CLAUDE.md`, `TASKS.md`, the ADR, architecture, log and the module page went into the T2–T4 commit by an early `git add -A`; this commit adds the rest. OKF validator conformant with 3 warnings (all pre-existing: the two `FIRST_DRAFT.md` links and `made-up-drawings.md`'s link into `test/`), boundary check 0.
- Code review (`/code-review` medium on the branch), 5 findings, 4 fixed: (1) a failed repair send lost the paid send's cost and counted sends by guess: `AiFailure` carries `sends` and `costUsd` (`withRun`), the writer and the translator pass them on; (2) a parent's earlier choice with less than 32,000 tokens of context would have been refused on every send and vanished from the picker: the gateway checks `SlotRequirements.sendable` (all but the context minimum), the picker keeps the model in use; (4) a repair answer over the output check replaced the checked first answer: the first stays the failure's answer, the repair's goes to `AiInvalidOutput.otherAnswer`; (5) `data_collection: deny` hung on data: on OpenRouter's host the adapter always sends `data_collection: deny` and `require_parameters: true`, and a definition whose `providerFields` aren't an object is left out. Not changed: (3) an unreadable first answer uses the one extra send, so a resent answer that breaks a rule gets no repair (at most two sends per request is the plan's Decision 3; the live check kept 6/6; documented on the module page). Tests added for each fix.
- Gates on `f14438df`: `dart format` clean, `flutter analyze` no issues, `flutter test` 4,269 passed (26 skipped), boundary check 0 violations (`parts.ai_access` enforced), SPDX 0 missing, licences allowlisted (no dependency change), OKF validator conformant (3 pre-existing warnings); `build_runner` not needed (no drift file changed); no iOS run needed (no native or `ios/` change). Intent: push `feat/provider-port` and open the PR (not merged by this session).
- Pushed `b83fb4d5`; PR #199 opened (https://github.com/AlSherif/kritzel-theater/pull/199). This note stays local (no notes-only push).
- CI run 51635468232 (Platform): `android-test (phone 2/3)` failed in `ai_settings_test` "in de" at the new step back from the picker (`pageBack` looks for the tooltip 'Back', German 'Zurück'; the English run passed): a real bug of the test, fixed by tapping the `BackButton` (fix 1 of 2 allowed). Intent: push the fix.
- CI on `35202993`: CI `checks` green (run 51639606452); Platform run 51639606510: five Android shards green, `android-test (tablet 1/3)` hit the 70-minute step limit after every one of its files had passed (slow emulator: shadows 366 s, stage_set_drafts 277 s, ai_scan 226 s), infrastructure; rerun once with `gh run rerun 51639606510 --failed`.
- Rerun green: Platform run 51639606510 attempt 2, `android-test (tablet 1/3)` passed (31 min), `platform` pass; PR #199 head `35202993` all checks green, mergeable, not merged (left to the orchestrator). Notes after the green head stay local (no notes-only push).
- Done: merged as PR #199 (merge commit 1463e105) on 2026-12-24 by the coordinator; CI and Platform green at 35202993; 0.0092 of 0.10 USD spent. Not to be resumed.
