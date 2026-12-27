---
type: Plan
title: "M5 · Story quality · 5/11 · Plain-text answers and the writer's own model slot"
description: "Fifth plan of the batch, in `ai_access`: a request may ask for plain text with a character cap (consent, cost gate, word check, cut-off resend and data_collection deny as for every request), and a second story slot `writer` stands beside `story` (the stager) with its own default, recommended list and efforts; the AI settings show the writer's model with the cheaper ones as fallbacks; the estimate and Kritzel AI's cost per story follow; 0 USD."
tags: [plan, ai_access, gateway, settings, models, slot, kritzel-ai, cost, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: writer-slot
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 5/11 · Plain-text answers and the writer's own model slot

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 5. Inputs:
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decision 5 and findings P3 and P4;
- round 1's decision record ([story-quality](../evaluations/story-quality.md), "Round 1") and the owner's answers
  to its questions (the default writer model; what Kritzel AI uses);
- the owner, 2026-12-26, Q5, verbatim: "what is round 1? if the better model is obviously better then we will use
  that as default, but keep the previous ones as cheaper fallback option.";
- `lib/features/ai_access/gateway/domain/ai_request.dart` (`AiModelSlot`, `AiRequest`), `ai_model.dart`
  (`SlotRequirements`, `typicalStoryRequest`), `policy_gateway.dart`, `output_check.dart`, `answer_reader.dart`,
  `gateway/data/model_settings.dart`, `open_ai_compatible_provider.dart`, `assets/ai_access/models.json`,
  `assets/ai_access/kritzel_ai.json`, `settings/presentation/ai_settings_screen.dart`.

Mode **detailed**: a public interface of `ai_access` changes (a new slot, a new answer kind), and the privacy
mechanics must hold for the new kind.

**When and where:** after plan 4 and the owner's answers to its questions. It doesn't touch `theater` or
`stories/writing`; it can run alongside "Lights & stage" and "Themes & design" (whose plan 13 restyles the settings
pages: whichever merges second adapts its screen code). Skipped, with a note in `TASKS.md`, if round 1 confirmed
variant A or B (no text step) and no dearer writer: then only T3's config remains and moves into plan 6.
Branch `feat/writer-slot`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - `AiRequest` has an answer kind: `AiAnswerKind.structured` (today's, the default) or `AiAnswerKind.text` with
    `maxAnswerCharacters`; a text request needs no schema; `AiResult` carries the text;
  - for a text request the gateway does everything it does today: the audience preamble first, the word check on
    outgoing text and on the answer (one word retry), consent, the cost gate and the daily limit,
    `provider.data_collection: "deny"`, one resend for an answer cut off at the token cap, the consumer's `check`
    (now of the text) with one repair; an answer over `maxAnswerCharacters` is refused (`AiInvalidOutput`), never cut;
  - `AiModelSlot.writer`: text in, text out; no image input, a context of at least 32,000 tokens, no
    structured-output requirement; `story` keeps its meaning (the stager);
  - `models.json` (version raised as its reader requires) has `writer` with a default, a recommended list (the
    default first, then the cheaper fallbacks, the free one where it qualifies) and efforts; a family that picked a
    story model before has it as the writer too until they pick one;
  - the AI settings show two rows, "Writes the story" (the slot `writer`) and "Sets the stage" (the slot `story`),
    each with the price of a typical request and the recommended list; German and English;
  - `typicalWriterRequest` gives the price shown beside a writer model; the story estimate callers get sums the
    steps (plan 6 uses it);
  - Kritzel AI: `storyCostUsd` and the models Kritzel AI uses follow the owner's decision after round 1.
- **Acceptance:**
  - unit tests in `test/features/ai_access/gateway`: a text request passes consent, the cost gate and the word check
    in the same order as a structured one (the existing order test extended); `data_collection: deny` is in the
    sent body; a cut-off text is asked once more; a text over the cap is `AiInvalidOutput`; the answer's word check
    retries once; the estimate counts a possible resend;
  - the network guard (`test/architecture`) and the contract test of the hand-written client pass with a text
    response fixture;
  - `SlotRequirements.of(writer)` accepts a model without structured outputs and refuses one with a context under
    32,000; the picker lists it;
  - the migration test: a stored `ai_access.model.story` choice and no `…writer` choice gives that model for both;
  - widget tests of the AI settings at phone and tablet sizes, portrait and landscape: both rows, the picker per
    slot, the labels in German and English;
  - `integration_test/` AI settings flow passes on Android phone and tablet in CI (the existing test extended by
    picking a writer model);
  - `python3 scripts/check_boundaries.py`; the F-Droid closure guard (nothing of `kritzel_ai` leaks).
- **Non-goals:** any story text request (plan 6 sends the first); subscription terms, prices or the allowance (the
  owner's; this plan only sets `storyCostUsd` to a measured cost and the Kritzel AI models to what was decided);
  the key service (unchanged: it knows no models).

## Repository and architecture
- **Domain** (`gateway/domain/`): `ai_request.dart` (the kind, the cap; the constructor refuses a text request with
  a schema and a structured one without), `ai_result.dart` (`text`), `output_check.dart` (the text path: the cap,
  the word check over the whole text), `answer_reader.dart` (reads `choices[0].message.content` as text, the
  finish reason as today), `policy_gateway.dart` (the same pipeline for both kinds), `ai_model.dart`
  (`SlotRequirements`, `typicalWriterRequest`: about 2,300 tokens in and 1,000 out, to be set from round 1's
  measured means), `ai_ports.dart` if the provider port's signature names a schema.
- **Data**: `open_ai_compatible_provider.dart` (no `response_format` for text; reasoning effort per slot as today),
  `model_settings.dart` (the slot's key, the fallback to the story choice).
- **Every `switch` over `AiModelSlot`** is found with `grep -rn "AiModelSlot\." lib test` and completed; `drawings`
  and `stage_sets` only name `vision` and `story` and don't switch.
- **Settings** (`settings/presentation/ai_settings_screen.dart`, `free_models.dart`): the second row; `app_en.arb`,
  `app_de.arb`.
- **Config**: `assets/ai_access/models.json`; `assets/ai_access/kritzel_ai.json` (`storyCostUsd`); the provider
  definition of Kritzel AI if it pins models (read `ai_provider_definition.dart` and the definitions' assets).

```mermaid
flowchart LR
  consumer["a consumer (plan 6: stories/playwright)"] -->|"AiRequest kind text (new)"| gateway["PolicyGateway (changed): one path for both kinds"]
  gateway --> checks["preamble, word check, consent, cost gate (unchanged)"]
  checks --> provider["OpenAiCompatibleProvider (changed): no response_format for text"]
  provider --> out["output check (changed): cap, word check, cut-off resend"]
  settings["AI settings (changed): writer and stager rows"] --> prefs["model_settings (changed): slot writer"]
  prefs --> gateway
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. One request type, two kinds | A kind on `AiRequest`, not a second request class or a second gateway method | Every policy step is written once; a second path is where a check gets forgotten | ADR-0038, P4 |
| 2. A second slot, not a model per step | `writer` for plan, play and edit; `story` for staging. A model per step in the settings was rejected: three more choices no parent can judge | The owner picks "the model that writes"; the stager is plumbing that should stay cheap | ADR-0038, decision 5 |
| 3. The default and its fallbacks | The default of `writer` is the model round 1 confirmed by plan 4's Decision 5 (the default model if none was "clearly better"); the recommended list keeps Muse Ember 1.1 (and its free form) and Haiku 5.5 below it as the cheaper choices, each with its typical price | The owner, Q5: "… we will use that as default, but keep the previous ones as cheaper fallback option." | owner 2026-12-26 |
| 4. Kritzel AI | Set from the owner's answer to plan 4's question (a: the best writer that fits 0.0072 USD a story; b: the dearer writer and fewer stories; c: the dearer model for plan and play only; d: other terms). `storyCostUsd` becomes the measured 90th-percentile cost of a whole story on Kritzel AI's models, rounded up to two significant digits; the app then shows the stories it yields. **If the owner hasn't answered, option (a) is built** and nothing about the allowance changes | Subscription terms are the owner's; (a) changes none of them | owner 2026-12-26; ADR-0027 |
| 5. No silent truncation | A text over the cap is refused and the cap is three times what is asked for (asked: 4,000 characters for a full play; cap 12,000) | Owner, 2026-12-15: nothing is cut; "request lower limits than storage" | project memory; ADR-0016 |
| 6. Labels | "Writes the story" / "Schreibt die Geschichte" and "Sets the stage" / "Richtet die Bühne ein" | Says what each does; "writer" and "stager" are our words | proposal |

## Tasks
### T1 — The text kind
- Domain and provider changes with their unit and contract tests.
- Check: `flutter test test/features/ai_access test/architecture`.

### T2 — The slot
- The enum value, the requirements, the typical request, the settings store with the fallback, every switch.
- Check: `flutter analyze` (no non-exhaustive switch); the migration test.

### T3 — Config
- `models.json`, `kritzel_ai.json` per Decisions 3 and 4; the eval's `test/eval/story_models.json` gains the
  writer's models.
- Stop if: the owner's answer to plan 4's Decision 5 names a model outside those measured in round 1 (it must be
  measured first).
- Check: the config's reader tests; the subscription row's test (`subscription_view`) with the new cost.

### T4 — Settings
- The second row, the strings, widget tests at the four sizes, the integration test.
- Check: `flutter test test/features/ai_access/settings`; CI's Android phone and tablet runs.

### T5 — Docs
- `docs/modules/ai_access.md` (the kinds, the slots, the config), ADR-0016 (an amendment "plain-text answers and
  the slot writer"), ADR-0038 (status of decision 5), `docs/services/key-service.md` only if `storyCostUsd` is
  named there, the privacy texts only if they name "structured" answers (`python3 scripts/check_store_texts.py`),
  `docs/log.md`, `TASKS.md`, FIRST_DRAFT.md (the owner's model decision). Run `document-with-okf`.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test"; the AI settings integration test on Android phone and tablet in CI. No
native change: no local iOS run.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/core/l10n/*.arb`, `assets/ai_access/**`, `test/**`,
`integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. An incompatible change to `ai_access`'s public
interface (the slot, the request's kind): approved with the batch. No dependency, no paid request, no change to
the key service, its deployment, the store products or any price. VCS writes as the batch pipeline describes.

**Blocking questions:** the owner's answers to plan 4's Decisions 5 (the default model; Kritzel AI's choice a–d).
Without them the plan builds Decision 3 with the default model and Decision 4's option (a), and says so.

## Review
Revision 1: self-review (2026-12-26): the text kind goes through every existing check, the enum change is listed
with how to find its uses, and nothing about the subscription is decided here. Approved by the owner 2026-12-26
with the batch.

## Execution notes (nonbinding)
- Baseline (2026-12-27): branch `feat/writer-slot` from `origin/main` 8f09dda8 with plan 4's two notes commits, clean. The owner's answers to plan 4's questions arrived through the coordinator during T1 (2026-12-27): Flash for plan and play (Decision 3), Kritzel AI option (c) (Decision 4), full length as a choice (plan 6), the reworded child preamble with every later check covering all audiences (plan 7); built with them, no fallback.
- T1 + T2 (2026-12-27, 69bff102): `AiRequest.text` (the kind, `maxAnswerCharacters`, `TextCheck`/`TextRepair` wrapped into the one check and repair), `AiResult.kind` and `.text`, `checkTextOutput`, the gateway's one path (a text request runs the check loop even without a consumer's check, so a cut-off text is asked once more and the estimate counts it), the provider's text body and answer, `CostEstimate.sum`, `AiModelSlot.writer` with `SlotRequirements.structured`, `typicalWriterRequest`, the writer's fallback to the story choice, `models.json`'s writer. Tests: `test/features/ai_access/gateway/text_answers_test.dart` (26), the contract test with `chat_completion_text.json`, the migration tests; `flutter test test/features/ai_access test/architecture` passes. Adjustments, each with its reason:
  - **One commit for T1 and T2:** the new enum value must be handled in every switch (the settings tile's included) for the tree to compile, so the slot, its two strings and `models.json`'s writer came with the text kind.
  - **A text answer travels as `{"text": …}`** through the gateway (the kept answers of failures, `otherAnswer`, `flaggedAnswer`), read with `AiResult.text` and `textOfAnswer`: every keep-what-was-paid path of the structured answer works unchanged.
  - **The structured constructor stays as it is** (schema required, now refused when empty) and the text request is the named constructor `AiRequest.text` without schema parameters: no call site changes. Two eval and test sites passed an empty schema and now pass `{"type": "object"}`.
  - **A structured request in the slot `writer`** needs a model with a strict schema or JSON mode (`PolicyGateway.answers`), since the slot itself doesn't require one.
  - **The writer's default choice is stored as an empty choice**, so a writer picked by the parent no longer follows the story choice, even when the pick is the default.
  - **`typicalWriterRequest`: 8,000 characters in and 1,000 tokens out** (round 1's means: 2,000 input tokens and an answer of about 950 tokens without reasoning). Counting the reasoning (3,200 on average) would show Flash, which doesn't reason at low effort, at three times its measured cost; the default stager's reasoning (about 2,500 tokens) is not in the writer's shown price.
  - **The new tests live in `test/features/ai_access/gateway/`** as the plan names it, beside the flat older ones.
- T3 (2026-12-27): `models.json`'s writer came with T1 + T2: Gemini 3.8 Flash at low effort, then Muse Ember 1.1, its free form and Claude Haiku 5.5 as the cheaper choices, each at low (round 1's efforts); the stager unchanged. Kritzel AI (choice (c)): it takes the same defaults (its definition pins no model), so it writes with Flash and stages with Muse Ember 1.1; the 90th-percentile cost of a whole story on these models is 0.0071 USD (round 1's 27 valid Flash stories of sets M and R, the play's cost plus the stage's, read locally), rounded up to two significant digits 0.0072: `kritzel_ai.json` is unchanged and 150 stories a month stay; the config's test says so. `test/eval/story_models.json` gains `writer` (the four writers round 1 measured). Stop condition not met: Flash was measured in round 1.
- T4 (2026-12-27): the rows came with T1 + T2 (`settingsSlots`: pictures, "Writes the story", "Sets the stage", in the order the steps run; the labels of Decision 6 with a hint each, German and English; the writer's price per story from `typicalWriterRequest`). Tests: the widget test at the four sizes in both languages (both rows and their order, the writer's text-only model in its picker and not in the stager's, a writer pick stored for the writer alone), the earlier story choice shown as the writer, every slot shown once; `integration_test/ai_settings_test.dart` checks the writer's default Gemini 3.8 Flash above the stager and picks Muse Ember 1.1 for the writer (Flash added to its fake model list). `flutter test test/features/ai_access`: passes. The Android device runs are CI's.
- T5 (2026-12-27, 569767cf): [ai_access](../modules/ai_access.md) (the kinds, the slots and their labels, the writer's defaults and its one-time copy, the text path of the output check and the loop), ADR-0016 (amendment "plain-text answers and the slot writer"), ADR-0038 (decision 5 built), architecture §5 and §9, the glossary's model slot, `docs/log.md`, `TASKS.md` (the plan's line ticked; round 1's line with the owner's answers), FIRST_DRAFT.md and the evaluation page (the owner's three answers and the round 1 pairs `KT-r1-LLLRLRLRRRLR-IN`: full length 5 of 6, Flash 5 of 6, 8 of 11 with the panel; commit 15900854, asked by the coordinator). `docs/services/key-service.md` doesn't name `storyCostUsd`; the privacy and store texts don't name structured answers: unchanged. The documentation impact check was done by hand against the bundle's index (no new module, part, file layout or dependency; the module page's structure list is unchanged).
- Gates (2026-12-27): format, `flutter analyze`, `flutter test` (the whole suite; three failures in the first run were test files edited while it compiled, they pass on the final state), boundaries (0 violations), SPDX, licences, website and store texts, the OKF validator (conformant): all pass. `/code-review` at medium effort on the branch: three findings, all fixed (98874146): the writer followed the stager's choice on every read, so a stager pick in the settings moved the writer and left its row stale; it is now a one-time copy (the first read of the writer, or before a story model is chosen); a cut-off plain text is readable, so the provider keeps it with the failure and the repair asks for a shorter one instead of the same request.
- Delivery intent (2026-12-27): push `feat/writer-slot` (with plan 4's two notes commits) to `origin` and open the PR to `main`; not merged here, the coordinator watches CI.
- Delivery result (2026-12-27): pushed b01e0320, PR https://github.com/AlSherif/kritzel-theater/pull/235 (CLA run 52120240435 passed). The PR conflicted with `main` (plan lit-figures-and-shadows of "Lights & stage" merged meanwhile: `docs/log.md`); `origin/main` merged into the branch (both log entries kept; theater only otherwise, no overlap with `ai_access`); after the merge `flutter analyze`, boundaries, the OKF validator and `flutter test test/features/ai_access test/architecture` pass; pushed again. Not merged here: the coordinator watches CI and merges.
- Done: merged 2026-12-27 as PR #235 (merge commit 7e6a6bbc); built with the owner's answers (Flash writes, Muse Ember stages, Kritzel AI option (c), 0.0072 USD a story); the owner's device check of the two settings rows is open. Not to be resumed.
