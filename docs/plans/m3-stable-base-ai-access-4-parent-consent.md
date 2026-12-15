---
type: Plan
title: "M3 · Stable base & AI access · 4/4 · Parent consent and the request rules"
description: "The one-time parent consent (versioned, revocable, asked right after connecting and before a first send) and the rest of the gateway's policy from ADR-0016 - a request without the current consent never leaves the device, every request starts with the kid-safe system prompt, outputs are checked for shape, size and stray characters, a send notice with the estimated cost for consumers; closes the batch."
tags: [plan, ai_access, privacy, consent, policy, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T17:00:00Z }
contract_version: 3
plan_id: parent-consent
milestone: M3
batch: "Stable base & AI access"
revision: 2
mode: detailed
baseline: fdfe8e1
---
# M3 · Stable base & AI access · 4/4 · Parent consent and the request rules

Ticket: none. TASKS.md, M3: "Parent consent before first upload; `data_collection: deny`". Batch plan 4 of 4 (closes
the batch). Builds on [connect-openrouter](m3-stable-base-ai-access-3-connect-openrouter.md) and its ADR-0016
(decision 5 is implemented here). Mode **detailed**: the privacy gate for kids' drawings (a hard rule), persisted
consent state, the gateway's behaviour for every later AI feature.

## Outcome and scope
- **Outcome:** after connecting, a grown-up reads a short consent in plain words and agrees (or not); the AI settings
  show it and let them withdraw it. `AiGateway.complete` sends nothing without the current consent, opens every
  request with the kid-safe system prompt, and hands out only outputs that pass the check. Consumers get
  `ensureAiConsent(context)` (asks behind the parent gate if missing) and an `AiSendNotice` widget (what goes out and the
  estimated cost) for their send buttons.
- **Acceptance:** tests below; `checks` and `platform` green; owner reviews the consent and notice wording in German
  and English (pending, from the screenshots).
- **Non-goals:** a content check of the AI's words (offensive or scary words) stays the M5 line "Parent gate,
  kid-safe prompt + output check" (the scan describes the family's own drawing; a content check needs its own design
  before story generation, see the batch summary); any consumer (batch 2); legal review of the wording (before the
  beta, with the privacy policy of "Website, stage 1").

## Repository and architecture
- After plan 3: `ai_access` with `AiGateway`, `ConsentCheck` (always false), `AiSettingsScreen`, `estimate`,
  `shared_preferences` model settings, the logging guard. If plan 3 changed names, follow its module page.
- Parent gate: `confirmByParent(context, action:)` in `lib/core/widgets/parent_gate.dart`.
- Facts that bind the wording: FIRST_DRAFT Q7 (only the cropped paper area is sent, never the raw photo; one-time
  consent plus a small notice on each scan; no automatic or background uploads), decision 6 (`data_collection:
  deny`, kid-safe system prompt plus output check, no accounts, no analytics), CLAUDE.md "Kids' privacy" (no logging
  of images, prompts or story text).

```mermaid
flowchart TD
  C[consumer: complete request] --> K{key stored?}
  K -->|no| E1[AiFailure.notConnected]
  K -->|yes| Q{current consent version?}:::changed
  Q -->|no| E2[AiFailure.noConsent, nothing sent]
  Q -->|yes| S[size limits on the request]:::new
  S -->|too big| E3[ArgumentError before sending]:::new
  S --> B[body: kid-safe system prompt + consumer instructions, data_collection deny]:::changed
  B --> H[HTTP]
  H --> O{output check: JSON object, size, strings cleaned}:::new
  O -->|fails| E4[AiFailure.invalidOutput]
  O -->|passes| R[AiResult]
  classDef new fill:#d4f7d4,stroke:#2a7a2a
  classDef changed fill:#fff3c4,stroke:#a07800
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Consent model | one-time, versioned (`consentVersion = 1`), stored with the date **and the provider it was given for** (OpenRouter's base URL) in `shared_preferences`; a new version or another provider (the own endpoint, batch "AI scan") asks again; withdrawable in the AI settings (the key stays) | Q7 "one-time parent consent"; a version lets changed wording ask again | FIRST_DRAFT Q7, ADR-0016 |
| When asked | right after a successful connect (login or paste), and through `ensureAiConsent` before a consumer's first send | the parent sees it at the moment it matters; a consumer can't forget it (the gateway refuses anyway) | planner |
| Consent content | what is sent (the paper area of a photo the family chooses to scan, and text like names and tags; never the raw photo, never recordings), to whom (OpenRouter and the model provider it routes to; providers that store or train on data are excluded), when (only when the family starts it, never in the background), cost (on the parent's own OpenRouter account, its limit), withdraw anytime | exactly the binding facts, nothing promised beyond them | FIRST_DRAFT Q7, decisions 1, 6 |
| Kid-safe system prompt | a fixed preamble (`ai_access/domain/kid_safe_prompt.dart`, German/English not needed: the model instructions are English) placed before the consumer's instructions: the audience is a young child and their family; describe only what is drawn; friendly, simple words; no violence, fear, mockery or personal data; never guess who a real person is | ADR-0005/0016: the gateway owns it so no consumer can drop it | planner |
| Output check (M3) | the content is one JSON object; at most 64 KB; every string has control characters (except newline) removed and is cut at 500 characters; otherwise `invalidOutput` | protects the UI and storage from broken or runaway outputs; schema meaning stays with the consumer's parser (ADR-0005) | planner |
| Request limits | at most 4 images per request, each at most 2 MB, text parts at most 20,000 characters | a scan sends one cropped photo; limits stop accidental raw-photo or bulk sends | planner |
| Send notice | `AiSendNotice(request)` widget: one line with what goes out and the cost estimate from `estimate` (or "cost unknown") | Q7 "a small notice on each scan"; owned by `ai_access` so the wording stays in one place | FIRST_DRAFT Q7, planner |
| Content check | stays in M5 | see Non-goals | planner |

## Tasks
### T1 — Consent store and policy
- Paths: `lib/features/ai_access/domain/{consent.dart, kid_safe_prompt.dart, request_limits.dart,
  output_check.dart}`, `data/consent_store.dart` (implements `ConsentCheck`), the gateway (`data/` or `domain/`
  where plan 3 put the policy), `test/features/ai_access/`.
- Tests: no consent / old version / consent given for another base URL → `noConsent` and the `MockClient` sees no request; current consent → one request
  whose first system message starts with the kid-safe preamble and whose body has `provider.data_collection: "deny"`;
  limits throw before sending; output check cases (not an object, too large, control characters, long strings);
  withdraw → `noConsent` again; consent survives a restart (store re-read).

### T2 — Consent UI and send notice
- Paths: `presentation/{consent_dialog.dart, ensure_ai_consent.dart, ai_send_notice.dart}`,
  `ai_settings_screen.dart` (consent row: given on <date> / not given; Give / Withdraw), the connect flow (consent
  right after connecting), barrel exports (`ensureAiConsent`, `AiSendNotice`), `lib/core/l10n/app_{en,de}.arb`.
- Behavior: the dialog shows the content as short points with big "Agree" / "Not now"; `ensureAiConsent` returns true
  at once if consent is current, else asks behind `confirmByParent` and then the dialog; "Not now" returns false and
  stores nothing.
- Tests: widget tests at phone and tablet sizes, portrait and landscape, German and English: dialog, settings rows,
  the notice with a cost, without a cost, offline. Integration: extend `integration_test/ai_settings_test.dart`:
  paste a key (fake) → consent dialog → agree → settings show consent → withdraw; screenshots
  `ai-consent-<locale>`, `ai-send-notice-<locale>` (the notice shown in a test harness screen if no consumer exists).

### T3 — Docs, TASKS, batch close
- `docs/modules/ai_access.md` (consent, policy order, limits, output check, `ensureAiConsent`, `AiSendNotice`),
  `docs/architecture/architecture.md` §8 if plan 3 left consent as "plan 4"; `TASKS.md`: tick the consent line, and
  under M5's "Parent gate, kid-safe prompt + output check" note that the prompt and the structural check exist since
  M3 (content check open); `docs/log.md`; CLAUDE.md "Batches": the M3 batch "Stable base & AI access" is done (PRs),
  next: plan the batch "AI scan". `document-with-okf` impact check.

### T4 — Delivery (closes the batch)
Branch `feat/parent-consent`. CLAUDE.md batch pipeline (PR, `/code-review` medium, CI green, merge commit); as the
last plan of the batch, the close-out notes go on a local `docs/close-stable-base-ai-access` branch that the owner
lands.

## Verification
- Local gates from CLAUDE.md "Build & test" (format, analyze, `flutter test` incl. the guards, boundaries, SPDX,
  docs validator); `scripts/check_licenses.sh` only if a dependency changed (none planned).
- CI: `checks`; `platform` Android phone + tablet on the PR (iOS nightly).
- Owner (pending): the consent and notice wording in both languages, from the screenshots or on a device.

## Authority
Edits to the paths in T1–T3, adjacent tests and l10n. Agreed extensions (owner batch approval, CLAUDE.md "Batch
pipeline"): **no dependency changes**; **no call to OpenRouter**; **external runs:** GitHub Actions on this branch and
PR; **VCS and remote:** branch `feat/parent-consent`, commits, push, one PR to `main`, CI status reads, merge with a
merge commit after green `checks` and `platform`, local branch deletion, `main` pull, prune, the local close-out branch;
**judgement** as in the batch pipeline. No force push, no push to `main`. Stop if: a privacy rule would have to be
weakened to make something work (CLAUDE.md hard rules). Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; approved by the owner 2026-12-14.
Revision 2 — after the architecture check (2026-12-14): consent is bound to the provider it was given for, so the
later own endpoint asks again; approved by the owner 2026-12-14.

## Execution notes (nonbinding)
- Start 2026-12-15: worktree `kritzel-theater-next`, branch `feat/parent-consent` = `origin/main` c9f8f3f (after the baseline fdfe8e1: plan 1 ci-hardening PR #67, plan 2 native-crash PR #73, plan 3 connect-openrouter PR #74, drift 2.36.0, material_ui 1.13.0) plus four local notes commits closing plan 3; working tree clean before the first edit. Adjustments to what plan 3 delivered: the policy lives in `domain/policy_gateway.dart` (`PolicyGateway`), its placeholder `NoConsentYet` is replaced by the consent store; `estimate()` keeps returning null without consent (plan 3 decision 3, quality goal 1: no consumer path contacts OpenRouter before consent), so the send notice says "cost unknown" before consent.
- T1 done: `domain/consent.dart` (`consentVersion = 1`, `AiConsent` with version, date and provider), `domain/kid_safe_prompt.dart`, `domain/request_limits.dart`, `domain/output_check.dart`, `data/consent_store.dart` (`ConsentStore implements ConsentCheck`, `shared_preferences` keys `ai_access.consent.{version,givenAt,provider}`, read anew on every check, unreadable = no consent); `PolicyGateway` order: consent → key → limits → kid-safe preamble → model → provider → output check; `NoConsentYet` removed, `consentCheckProvider` replaced by `consentStoreProvider` (provider = the client's base URL) and `aiConsentProvider` (`give`/`withdraw`). Decisions: (1) the preamble says "when you describe a picture, describe only what is drawn" so it also fits M4's story requests; (2) the 20,000-character limit counts the consumer's instructions plus the text parts (not the preamble); (3) the output check runs in the gateway on the client's parsed object (size measured by re-encoding it, so the client stays unchanged), cleans string values only (keys belong to the consumer's schema), cuts by code points; it also removes tab and C1 controls; (4) `estimate` counts the preamble too (what is really sent). Tests: `consent_policy_test.dart` (no/old/other-provider consent sends nothing, one request with preamble and `data_collection: deny`, limits, output check, withdraw, restart), `policy_gateway_test`, the providers' gateway in `ai_connection_notifier_test`.
- T2 done: `presentation/consent_dialog.dart` (`AiConsentDialog`: intro and five points with icons: what, to whom, when, cost, withdraw; "Not now" / "Agree" at least 160×64; `askForAiConsent` stores it only on "Agree"), `presentation/ensure_ai_consent.dart` (checks the store like the gateway, then `confirmByParent` with "Allow sending to OpenRouter?", then the dialog), `presentation/ai_send_notice.dart` (`AiSendNotice(request)`: pictures and text going to OpenRouter plus the estimate from `AiGateway.estimate`, or "can't be estimated right now"; re-estimates when the consent changes), the AI settings' consent card (given on <date> / not given; "Read and agree" / "Withdraw consent", shown in every connection state so a consent can be withdrawn after disconnecting) and the consent right after a successful login or paste (not after a cancelled paste, not when the current consent is stored); barrel exports `ensureAiConsent`, `AiSendNotice`; 24 strings in `app_en.arb`/`app_de.arb`. Decisions: no extra parent gate in the settings (the hub's gate already guards them); withdrawing needs no confirmation (it only stops sending); disconnecting keeps the consent (it is bound to the provider, not the key). Tests: `consent_ui_test.dart` (dialog, settings row and notice with a cost / without consent / offline at phone and tablet sizes, portrait and landscape, en and de; "Not now"; `ensureAiConsent` current / gate passed + agree / "Not now" / gate closed / other provider), `ai_settings_screen_test` (consent after paste and login, none after a cancelled paste or with a current consent); integration `ai_settings_test.dart` extended (consent after paste, agree, withdraw; the notice in a harness screen; screenshots `ai-consent-<locale>`, `ai-send-notice-<locale>`). `flutter test test/features/ai_access test/app test/architecture` 204 passed, analyze clean.
- T3 done: `docs/modules/ai_access.md` (status, owned consent keys, `ensureAiConsent` and `AiSendNotice`, the gateway's order, limits, output check, a "Consent" section), architecture §5 row and §8 "AI access and consent", ADR-0016 status line (item 5 built), glossary ("Consent", "Send notice"), `TASKS.md` (consent line ticked; the M5 line notes that the preamble and the structural check exist since M3, the content check is open), `docs/log.md`, `CLAUDE.md` "Batches" (no batch current; M3 batch done as PRs #67, #73, #74 and #75, the number this PR is expected to get: checked after opening it). `document-with-okf` impact check by hand over the bundle (grep for consent, plan 4, kid-safe, output check, `NoConsentYet`): the ADRs keep their decision text (records); §3/§5 diagrams unchanged (no new module, dependency or external system). OKF validator conformant (2 tolerated warnings).
- `/code-review` medium on the branch (before the first push): 3 findings. Fixed: (1) `AiSendNotice` fetched a new estimate on every rebuild because it compared requests by identity (a consumer builds a new `AiRequest` per build) and flickered while loading → it compares the request's shape (slot, text lengths, image count and bytes, output cap) and keeps the last cost while a new one loads (widget test added); (2) the gateway contract said "throws an `AiFailure`" although the limits throw an `ArgumentError`, and `estimate` showed a cost for a request `complete` refuses → the `AiGateway` and `PolicyGateway` docs name the `ArgumentError` (a consumer bug, deliberately not an `AiFailure`, as the plan decides), and `estimate` checks the limits too (test added). Not fixed, by the plan's decision: (3) strings are cut at 500 code points without an opt-out and can split a grapheme cluster (e.g. a ZWJ emoji); the plan fixes 500 characters for M3, a consumer that needs longer fields (batch "AI scan" descriptions, M4 stories) revisits the limit with its schema. Also from the iPhone screenshots: the consent buttons stacked on phones (min width 160 → 120, now side by side), and the integration test's notice assertion passed before the estimate arrived (it now waits for the cost and checks for "USD").
- Local gates: `dart format` clean (289 files), `flutter analyze` no issues, `flutter test` 1256 passed (on 5266507; the review fixes touch only `ai_access`: `flutter test test/features/ai_access test/architecture` 141 passed afterwards), `check_boundaries.py` 0 violations, `check_spdx.py` 0 missing, OKF validator conformant; `check_licenses.sh` and `build_runner` not run (no dependency or drift change). Local iOS (no native change, so only the affected file): `integration_test/ai_settings_test.dart` on the iPhone 18 Pro (`pick_simulator.py phone`) and iPad Pro 13-inch (M5) (`tablet`) simulators, iOS 27.2, on the final code: both pass (170 s and 62 s; the first iPhone build after the deleted `hooks_runner` took 415 s); the notice screenshot needed a settle before the capture (test fix). Simulators shut down.
- Delivery (T4): intent: push `feat/parent-consent` (with the four notes commits closing plan 3) and open the PR to `main`; no merge (the owner reviews the consent wording first, the coordinator merges and does the close-out).
- Delivery: pushed bf2f7f0; PR #75 opened: https://github.com/AlSherif/kritzel-theater/pull/75 (`feat(ai_access): ask the parent's consent before any AI request`, body via pr-summary, links at bf2f7f0; the number matches the "#75" in `CLAUDE.md` "Batches"). Runs: CI 49538131258, Platform 49538132551 (Android phone and tablet; iOS nightly only), CLA 49538131327 passed. Waiting for CI and the owner's review of the consent and notice wording; the coordinator merges and does the close-out. These notes stay local until then.
- CI on PR #75 (head bf2f7f0): Platform 49538132551 failed on Android phone and tablet in `ai_settings_test` "… in en" (`Bad state: No element` at `ensureVisible(find.byKey('aiConsent-given'))`, the de variant passed). Cause: a test timing race, not a missing refresh. The legacy `SharedPreferences.setInt` updates its in-memory cache at once, so the test's `hasCurrentConsent()` was already true. `AiConsentNotifier.give()` sets its state only after the platform writes finish, and `pumpAndSettle` doesn't wait for platform calls, so on the slower emulator (cold first test) the card hadn't rebuilt yet. `withdraw` and the post-connect dialog had the same pattern. Fix: the integration test waits for the consent dialog, the "given" card and the "not given" card with a bounded poll (`waitFor`, 20 s, fails naming what didn't show). As a safeguard, `give`/`withdraw` let a first read that is still running finish before writing, so its result can't replace the new state. A unit test for that race was dropped: with this store the read takes its values after the write, so it passed without the change. Local: format clean, analyze clean, `flutter test test/features/ai_access test/architecture` 141 passed, `ai_settings_test` on the Android emulator `Pixel_7` (emulator-5554): all 5 tests pass (232 s with the build; the notice screenshot shows the cost); emulator shut down. Not pushed: waiting for the owner's wording review, so that any wording change goes out in the same push.
- Owner review of PR #75 (2026-12-15): consent and send-notice texts approved as they are, with four changes. (1) Kid-safe preamble softened (fbba38a): "Keep everything gentle and suitable for young children: a little suspense, as in a fairy tale, is fine; nothing gory, cruel or truly frightening, and no mockery." with personal data as its own rule; a test pins every rule. (2) The send notice shows no exact amounts (f8d8071): "less than 1 cent" / "weniger als 1 Cent" when the upper bound is below 0.01 USD, otherwise both bounds in whole cents ("about 0.02 to 0.05 USD" / "etwa 0,02 bis 0,05 USD", one value when they round equal; locale number format); new keys `aiSendNoticeCostAbout` and `aiSendNoticeCostUnderCent`, `aiSendNoticeCost` reworded; decision: a lower bound that rounds to 0 shows as 1 cent (so it never reads "0.00"). (3) Deviation from the plan's output check, owner decision: strings are no longer cut; a string longer than 500 user-perceived characters (grapheme clusters, `package:characters`) fails the whole answer with `AiInvalidOutput`, control characters are still removed first (5f9f3f7). `characters` 1.4.1 (BSD-3-Clause) became a direct dependency (it was transitive at the same version; allowed in `domain/` by the boundary rules). `AiRequest.jsonSchema` is the consumer's schema passed unchanged, so `maxLength` on string fields is the consumer's concern: documented on the module page (state it in the schema and the instructions; strict mode may not enforce it). (4) `TASKS.md` M4: "AI audience setting" and "Per-field length limits for AI output" in the owner's wording. Docs: module page (gateway order, preamble, schema limits, notice format), the consent task line, `docs/log.md`, `CLAUDE.md` Stack (`characters`). ADR-0016 says nothing about cutting, so it is unchanged.
- Checks after the owner's changes (on e036476): `dart format` clean, `flutter analyze` no issues, `flutter test` 1259 passed, `check_boundaries.py` 0 violations, `check_spdx.py` 0 missing, `check_licenses.sh` passed (`characters` BSD-3-Clause), OKF validator conformant; `ai_settings_test` passes on the Android emulator `Pixel_7` (54 s) and the iPhone 18 Pro simulator (175 s); the notice screenshots show "less than 1 cent" / "weniger als 1 Cent". Emulator and simulator shut down. Delivery: intent: push `feat/parent-consent` (b808709 … this commit) and refresh the PR #75 body; no merge.
- Delivery: pushed 0c709c1 (bf2f7f0..0c709c1); PR #75 body refreshed (links at 0c709c1; Android test fix and owner decisions under Review Decisions). Runs on 0c709c1: CI 49552305871, Platform 49552306294 (in progress), CLA 49552301674 passed. On bf2f7f0, CI 49538131258 passed and Platform 49538132551 failed (the test race, fixed). These notes stay local until the merge.
- Merge: PR #75 green after one rerun of `android-test (tablet)` (attempt 1: all 14 files passed, then the emulator action's "Terminate Emulator" hung 43 min into the 70-minute limit; infrastructure, TASKS line added); Platform 49552306294 attempt 2 `platform` pass, iOS skipped as intended; merged with a merge commit as e30edb0 by the coordinator, 2026-12-15, after the owner's wording review.
- Done: parent consent (version 1, bound to the provider), kid-safe preamble (softened by the owner), request limits, output check (rejects over-long strings, never cuts), send notice with cents-rounded cost; merged as PR #75 (e30edb0). Batch "Stable base & AI access" closed on `docs/close-stable-base-ai-access`. Not to be resumed.
