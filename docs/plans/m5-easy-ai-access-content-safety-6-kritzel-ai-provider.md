---
type: Plan
title: "M5 · Easy AI access & content safety · 6/8 · Kritzel AI in the app"
description: "Sixth plan of the batch (ADR-0027): the provider 'Kritzel AI' in ai_access's new part kritzel_ai. It covers: an anonymous install id; App Attest through an own iOS channel and Play Integrity through an own channel in the play flavour; registration with an optional invite code behind the parent gate, through a Dart client generated from the key service's OpenAPI spec; the per-install key and install secret in secure storage; Kritzel AI as the default way for a store build without an own key, with the own key kept as a choice; the allowance left shown as stories; its own consent version naming the project and OpenRouter; the 'allowance used up' message. Architecture §3, §5 (level 1) and §6 updated. Test doubles until owner step e; 0 USD on the eval key; the live end-to-end check is deferred to the project's account."
tags: [plan, ai_access, kritzel-ai, key-service, app-attest, play-integrity, consent, openapi, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: kritzel-ai-provider
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 6/8 · Kritzel AI in the app

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 6 (the report's plan line 3). Inputs:
[ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md); plans 1 (provider port), 4 (flavours) and 5 (the
service and its `openapi.json`); decisions 1, 2, 4 (owner, 2026-12-21) and 11 as clarified (**decided 2026-12-21**: "The rest as recommended"); the
[rules research](../evaluations/easy-ai-access-rules.md) (Apple 5.1.2(i): name the third party and get explicit
permission). Mode **detailed**: a new provider, native code on both platforms, a new consent, a generated client.

**When and where:** after plan 5 is merged; worktree `../kritzel-theater-next`, branch `feat/kritzel-ai-provider`.
Needs no account: the service runs locally (`wrangler dev` with the fake provisioner) or as a fake in tests.

## Outcome and scope
- **Outcome** (the Play and iOS builds):
  - the AI settings open with "How the app reaches the AI": **Kritzel AI** ("No account needed. Run by the
    Kritzel-Theater project with OpenRouter.") or **Your own OpenRouter account** (today's connect);
  - the first AI use in a store build without an own key offers Kritzel AI: the parent gate, the Kritzel AI consent,
    an optional invite code, then registration;
  - the AI settings show "About N stories left this month" (or "left", for the starter) and the invite code entry;
  - the F-Droid build shows only the own account (and the own endpoint later).
- **Acceptance:**
  - unit tests of the registration use case with a fake service and a fake attestation (first registration, a lost key
    rotated with the secret, a 403/410/429/503 each giving its message);
  - a test that the install id, key and secret are only in secure storage and never in logs;
  - the gateway sends with the Kritzel AI key, the definition's `providerFields` (deny) and no `:free` model (the picker
    hides them, the gateway refuses one);
  - consent tests: the Kritzel AI consent is its own version, bound to the provider id, and its text names the project
    and OpenRouter; withdrawing it stops Kritzel AI sends;
  - `AiNoCredit` with Kritzel AI reads "This month's AI allowance is used up" with the ways out (the subscription when
    plan 7 offers it, the own account);
  - widget tests of the settings and the first-use flow at phone and tablet sizes (portrait and landscape);
  - an integration test of the first-use flow against a fake service;
  - the generated client is current (CI check);
  - the boundary check enforces `kritzel_ai → gateway`;
  - the F-Droid closure guard passes (no attestation or Kritzel AI code reachable from `main_fdroid.dart`);
  - local iOS simulator run of the affected integration tests (native change: `ios/`);
  - all gates.
- **Non-goals:**
  - no purchases (plan 7);
  - no image or word checks (plans 3, 8);
  - no live call to the deployed service or to OpenRouter with a project key (owner step e; deferred acceptance);
  - no own endpoint (offline batch).

## Repository and architecture
- **Part `kritzel_ai`** (→ `gateway`, `safety`) in `ai_access`:
  - `domain/`: `InstallId`, `KritzelAiRegistration` (use case: ensure install id → challenge → attest → register →
    store; rotate on a lost key), the ports `InstallAttestation` and `KeyService`, `AllowanceView` (remaining USD →
    stories);
  - `data/`: the generated client and an adapter on it, the attestation channels' Dart side, the secure-storage
    entries;
  - `presentation/`: the provider choice card, the invite code sheet, the allowance row.

  The definition `kritzel-ai` joins `assets/ai_access/providers.json` (base URL OpenRouter, key entry
  `ai_access.kritzelAi.key`, deny fields, `allowsFreeModels: false`). `assets/ai_access/kritzel_ai.json` holds
  `serviceUrl` (`https://keys.kritzeltheater.app`) and `storyCostUsd` (0.0072: about 150 stories for the 1 EUR ≈
  1.08 USD allowance, FIRST_DRAFT.md "Easy AI access: the owner's decisions").
- **Native channels** (native code home rule):
  - iOS `kritzel/ai_access/app_attest`: `ios/Runner/AiAccessAppAttestChannel.swift` with `DCAppAttestService`
    (`isSupported`, `generateKey`, `attestKey` with the challenge's hash, `generateAssertion`); the App Attest
    entitlement (`com.apple.developer.devicecheck.appattest-environment`, development, switched to production by the
    owner's release step).
  - Android `kritzel/ai_access/play_integrity`: `android/app/src/play/kotlin/…/AiAccessPlayIntegrityChannel.kt` with
    `playImplementation("com.google.android.play:integrity:<current>")` (a Google library: Play flavour only, plan 4's
    rule); registered from a `play`-flavour `MainActivity` hook, absent in `fdroid`.
  - Unsupported devices register with `kind: none` and get the starter only when the service allows it (an invite
    works without).
- **The generated client:**
  - `scripts/generate_key_service_client.sh` runs openapi-generator (Apache-2.0 tool, pinned version, run through
    `npx @openapitools/openapi-generator-cli`, Java on the runner) with the `dart` generator (plain `package:http`, no
    `dio`, no `built_value`);
  - its output goes into `lib/features/ai_access/kritzel_ai/data/key_service_api/` with the SPDX header added by the
    script;
  - it is excluded from `dart format` checks and `analyze` only if the generator's style needs it (listed in
    `analysis_options.yaml`, like other generated code);
  - CI regenerates it and fails on a diff.
  - If the generator's output can't meet the network guard (http only in `ai_access/<part>/data/`) or the licence
    rule, stop and report.
- **Provider choice:** stored as `ai_access.provider` (plan 1). Kritzel AI becomes the default in store builds when no
  own key is stored. `aiAccountConnectedProvider` becomes "AI available" (an own key or a Kritzel AI key), so the
  one-tap screens offer the AI with either.
- **Consent:**
  - a second consent text and version for Kritzel AI (the parent consents to the Kritzel-Theater project sending the
    cropped paper area and the story text to OpenRouter, its processor, without storage for training (deny), no
    account, an anonymous install id);
  - the own-key consent keeps its version;
  - the wording is drafted here and finalised in plan 8 with the privacy policy.

```mermaid
sequenceDiagram
  participant P as Parent
  participant A as app: ai_access/kritzel_ai (new)
  participant N as attestation channel (new)
  participant K as key service
  participant O as OpenRouter
  P->>A: first AI use (parent gate, Kritzel AI consent, optional invite code)
  A->>K: GET /v1/challenge
  A->>N: attest(challenge) (App Attest or Play Integrity)
  A->>K: POST /v1/installs (install id, attestation, invite)
  K->>O: create key, guardrail, limit
  K-->>A: key and install secret (once)
  A->>A: secure storage
  A->>O: AI requests with the key, data_collection deny
  A->>O: GET /key (remaining → about N stories)
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Default way in store builds | Kritzel AI when no own key is stored; the own account stays one tap away | The beta's goal: no OpenRouter account needed (Q9 changed) | owner |
| 2. Allowance shown as stories | `floor(remaining / storyCostUsd)` rounded down to tens below 100 ("about 40 stories"), "fewer than 10" near the end; a note "An AI background clean-up uses about 12 stories" | The coordinator's recommendation: stories, not euros (decided 2026-12-21; numbers are config) | coordinator |
| 3. Install id | 128 random bits from `Random.secure`, hex, in secure storage with the key and the secret; deleted with "Disconnect Kritzel AI" (which also asks the service to delete the key: a later plan line if not needed for the beta) | No personal account (ADR-0027 decision 7) | ADR-0027 |
| 4. Generator | openapi-generator's `dart` generator over the committed spec | CLAUDE.md: consumers use generated clients; Apache-2.0 tool, plain `http` output fits the network guard | CLAUDE.md |
| 5. Test doubles | Fakes for `KeyService` and `InstallAttestation` in unit, widget and integration tests; a local end-to-end run against `wrangler dev` (fake provisioner) by the executor, reported in the PR | Accounts come at owner step e (CLAUDE.md: money and accounts wait for the owner) | owner |
| 6. Live acceptance | Deferred to owner step e: register with a test invite on a phone and an iPad, scan one drawing and write one story with Kritzel AI on the project's account, up to **0.10 USD** from the project's prepaid balance | The project pays Kritzel AI, not the owner's eval key | budget |

## Tasks
### T1 — The generated client
- The generation script, the generated folder, the CI check in `ci.yml` (`checks` job), SPDX on generated files.
- Check: `scripts/generate_key_service_client.sh && git diff --exit-code lib/features/ai_access/kritzel_ai/data/key_service_api`;
  `flutter analyze`.

### T2 — Part, registration, storage
- `kritzel_ai` part per the layout above, `parts.ai_access` updated, the definition and `kritzel_ai.json`, the use case
  and its tests, the secure-storage entries, the network guard and the no-logging guard extended to the part.
- Check: `flutter test test/features/ai_access/`; boundary check.

### T3 — Attestation channels
- iOS channel and entitlement; Android channel in the `play` source set with its Gradle dependency (licence: Google's
  Play Core terms, which the Play flavour may carry per CLAUDE.md's F-Droid rule; the `fdroid` APK's dex check of plan 4
  must still pass); the channel home guard.
- Check: both flavours build; iOS simulator build; the F-Droid closure guard and dex check.

### T4 — Settings, first use, consent, messages
- The provider choice card, the invite code sheet (parent gate), the allowance row, the first-use flow in
  `ensureAiSend`, the Kritzel AI consent version and dialog text, `AiNoCredit` for Kritzel AI, ARB de and en.
- Check: widget tests (Acceptance) at phone and tablet sizes; `integration_test/kritzel_ai_test.dart` with a fake
  service.

### T5 — Local end-to-end, iOS run, docs, delivery
- Decision 5's local run; the integration tests on a local iPhone and iPad simulator (native change), results in the
  PR.
- Docs:
  - architecture §3: the context diagram gains the key service as part of the system boundary ("Kritzel-Theater:
    app + key service"), with OpenRouter's management API, the stores and the attestation services outside;
  - §5 level 1: an external node `keys[[Kritzel key service]]` with the arrow `ai_access -- "register, invite (Kritzel
    AI)" --> keys`, kept in step with the boundary checker;
  - §6: the registration sequence above, without the new/changed marks;
  - `docs/modules/ai_access.md` (part `kritzel_ai`, data owned: install id, key, secret, provider);
  - [ADR-0016](../architecture/adr/0016-ai-access-gate.md) note (a third provider, its own consent version);
  - the glossary ("Kritzel AI", "Install id", "Allowance");
  - `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/subscription`.

## Verification
All gates of CLAUDE.md "Build & test" (with `--flavor play`); the generated-client check; Android device tests in CI;
the local iOS run of `kritzel_ai_test`, `ai_settings_test` and the one-tap test (native change). Deferred: Decision 6
after owner step e.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/app/**`, `ios/Runner/**` (the channel, the entitlement),
`android/app/**` (the `play` source set and Gradle dependency), `assets/ai_access/**`, `lib/core/l10n/*.arb`,
`scripts/**`, `analysis_options.yaml`, `.github/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. Agreed
extensions: running openapi-generator through `npx` (download of the pinned tool), the Play Integrity Gradle
dependency in the `play` flavour only. No call to the deployed service, OpenRouter's management API or a store. VCS
writes as the batch pipeline describes. **Licence note:** the Play Integrity library is Google's proprietary SDK, outside
the licence allowlist; decision 10 ("10. okay") and ADR-0027 decision 6 allow it in the `play` flavour only, which
the owner confirmed with the batch's approval (2026-12-21, "The rest as recommended"; CLAUDE.md, "Hard rules"). Any
other licence outside the allowlist is still the owner's stop. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: Kritzel AI inside
`ai_access` as a part, no new module; the key service as an external node of the app's level 1 and a deployable of
§7; the generated client over the committed spec). Submitted with the batch for the owner's approval.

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
This revision: decision 11 and the Play Integrity licence exception marked as decided; the privacy plan is plan 8. No change of scope.

## Execution notes (nonbinding)
- Start 2026-12-25 on `feat/kritzel-ai-provider` (from main `06016929` with plan 5's two closing notes commits, kept); no
  uncommitted changes before the first edit. Planning baseline `e2b967d` predates the history rewrite; re-read on
  `06016929`: `ai_access` has the parts `safety`, `gateway`, `settings` (plans 1–3), the provider port and definitions
  as data (plan 1), the store builds and `lib/app/store_wiring.dart` (plan 4), the key service with its OpenAPI 3.0.3
  spec (plan 5: `installId` is a UUID, error codes an open string, 409 `install_busy`, a rotation needs only the
  install secret). Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this
  session.
- T1 done: `scripts/generate_key_service_client.sh` (openapi-generator-cli 2.45.0 via npx, generator 7.29.0, `dart`
  generator, only its `lib/` kept, SPDX header added, `dart format`), the generated client in
  `lib/features/ai_access/kritzel_ai/data/key_service_api/` (22 files), the CI step "The key service client is the
  generated one" in `checks` (regenerate, diff). Decisions: the folder is excluded from `analyze` (generator style;
  `analysis_options.yaml`), formatted by the script so the format check passes; `collection` and `meta` become direct
  dependencies (`any`, pinned by the SDK, BSD-3; the generated library imports them; they were transitive); the
  generator merges the spec's `oneOf` attestation into one class with every field required, so the adapter (T2) sends
  each variant's own generated model through a thin subclass (the service's zod objects would strip extra keys
  anyway, but no empty fields are sent). Running the script twice gives no diff.
- T2 done (`e68adbee`): the part `kritzel_ai` (→ `gateway`, `safety`) with `InstallId`, the ports, the use case
  `KritzelAiRegistration`, `AllowanceView`, `GeneratedKeyService`, `SecureKritzelAiVault`, `KritzelAiConfig`,
  `PlatformAttestation`, `KritzelAiAccess`, the invite dialog and the settings section; the definition `kritzel-ai`
  and `assets/ai_access/kritzel_ai.json`; the way card, the managed consent, the allowance message. Decisions (one line
  each):
  - **Store entry:** the part is reached only through `lib/features/ai_access/ai_access_store.dart`, which only
    `lib/app/store_wiring.dart` may import (new optional `storeEntry`/`storeWiring`/`storeParts` in the checker, with
    self-tests; the F-Droid closure guard also fails on any `<module>_store.dart` or `ai_access/kritzel_ai/` file):
    the plan's "wired only in store builds" needs a rule the checker can enforce, and no new module or module
    dependency was added.
  - **`ManagedAiAccess` port in `gateway`** (null in the F-Droid build): the gateway and the settings must start the
    set-up and show its section without importing the store-only part.
  - **Install id is a UUID v4** from `Random.secure` (the plan said 128 bits hex): the service's spec requires
    `format: uuid`.
  - **Consent per provider:** the own account keeps the legacy keys `ai_access.consent.*`, other providers get
    `ai_access.consent.<id>.version|givenAt` with their own version (Kritzel AI 1): no migration of stored consents.
  - **"AI available" (`aiAccountConnectedProvider`) is true while the way is Kritzel AI**, set up or not: screens that
    offer the AI only with an account must reach the first-use flow.
  - **Allowance rounding:** to tens for every count of 10 and more ("about 150"), "fewer than 10" below; the plan named
    tens below 100 only, but "about 153 stories" reads falsely exact (decision 2's intent).
  - **`monthly` stored in secure storage** with the key: the settings' text ("this month") needs it offline.
  - **A rotation sends attestation `none`** (the service ignores it with the install secret), so no attestation is
    asked twice.
  - **Disconnect is local only:** the service has no delete route (`TASKS.md` follow-up).
  - **`inviteCode` absent, not null:** the generated `RegisterRequest` writes `"inviteCode": null`, which zod's
    `.optional()` rejects (400); the adapter drops null keys.
  - **Lenient reading (ADR-0026):** an unknown allowance kind or error code is kept as a string; the generated closed
    enums are read through a fallback.
  - **Consumer call sites outside the plan's paths** (`drawings/ai_scan`, `figure_parts`, `figure_assessment`,
    `stories/stage_sets`, `stories/maker` presentation) pass `allowance: aiUsesAllowance(context)` to their failure
    message: the acceptance criterion "a used-up allowance says so" can't be met inside `ai_access` alone.
  - Checks: `flutter test test/features/ai_access test/architecture` 461 passed; boundaries 0 violations, self-test
    passed; analyze clean.
- T3 done (`7b35215a`): `ios/Runner/AiAccessAppAttestChannel.swift` (isSupported, generateKey, attestKey,
  generateAssertion), `Runner.entitlements` (`appattest-environment` development) in the three Runner configurations;
  `android/app/src/play/…/AiAccessPlayIntegrityChannel.kt` and `FlavourChannels.kt` (an empty one in `src/fdroid/`),
  `MainActivity` registers it; `playImplementation("com.google.android.play:integrity:1.7.0")` (the current release).
  Decisions: a `FlavourChannels` object per flavour so `src/main` never names a Play class; the clientDataHash is the
  SHA-256 of the challenge's UTF-8 bytes, computed in Dart (`crypto`). Checks: `flutter build apk --debug --flavor
  play` and `--flavor fdroid -t lib/main_fdroid.dart` built; `check_fdroid_apk.py` on the fdroid APK: 14,878 classes,
  no Google proprietary class (the play APK has them, as allowed); channel home guard passed;
  `platform_attestation_test.dart` 4 passed. The iOS simulator build follows with T5's local runs.
- T4 done (`f4be8f11`): `kritzel_ai_ui_test.dart` (29 widget tests: the way card and the Kritzel AI section not set
  up and ready, the first use through gate, managed consent, invite and registration at phone and tablet sizes,
  portrait and landscape, en and de; "device can't be checked" without a code; a set-up install sends at once; set
  up from the settings with a used-up allowance and "use your own account"; invite and disconnect from the settings;
  the allowance message of `AiNoCredit`), `integration_test/kritzel_ai_test.dart` (fake key service and OpenRouter,
  real secure storage). Decision: the seven integration tests that preset the own account's consent now also preset
  the way `openrouter-own` (the store build's default would otherwise be Kritzel AI), and `ai_settings_test` chooses
  the own account in the way card first: the device tests run the store build.
- T5 (part): local end-to-end (decision 5) passed against `wrangler dev --local` (local D1 in the scratchpad, a fake
  OpenRouter management API on 127.0.0.1:8790, dummy local vars on the command line, invites from `make_invites.ts`
  with `--max-uses 1`; no `.dev.vars`, nothing written to the repository): 403 without attestation or code, 201 with
  an invite (key created and assigned to the guardrail), the same code again 200 (no second use), a rotation 201 (a
  new key, the old one deleted, the install secret kept, as the service is built), a second code redeemed. The test
  (`key_service_local_e2e_test.dart`) is skipped unless `KRITZEL_KEY_SERVICE_LOCAL` and `KRITZEL_KEY_SERVICE_INVITES`
  are set and refuses any host but localhost. Two of its first expectations were wrong about the service (a repeated
  code is no new use; a rotation keeps the secret) and were corrected to the service's behaviour. Docs: architecture
  §3, §5, §6, §7, §8, §12; ADR-0016 note; `docs/modules/ai_access.md`; `docs/glossary.md`; `fdroid/README.md`;
  CLAUDE.md "Project specifics" (the `ai_access` parts; outside the plan's paths, kept in step as CLAUDE.md asks);
  `TASKS.md` (ticked, follow-ups); `docs/log.md`. OKF validator conformant (3 old warnings).
- Code review (`/code-review` medium, origin/main...branch): three findings, all confirmed and fixed (`df84a9be`): (1)
  a store build whose own key was found without a stored way switched to Kritzel AI when the key was disconnected:
  the found own way is now stored; (2) an install the service no longer knows (403 or 401 on a rotation) could never
  set up again: it starts over once as a new install with an attestation, like `install_secret_mismatch`; (3) a
  secure-storage or channel error escaped the set-up as an uncaught error: every non-service error is now
  `KritzelAiProblem.failed`. Tests added for each.
- Local iOS runs (native change), suite binary built from this branch, a fresh install per file: iPhone 18 Pro (iOS
  27.2) and iPad Pro 13-inch (M5) (iOS 27.2), `kritzel_ai_test`, `ai_settings_test`, `one_tap_story_test`: all six
  passed. `flutter build ios --simulator --debug` built. Gates: format, analyze, full `flutter test` (4,519 passed, 28
  skipped; the `ai_access` and architecture tests again after the review fixes), build_runner (no diff), generator
  (no diff), boundaries and self-test, SPDX, licences, OKF validator. Intent: push `feat/kritzel-ai-provider` and open
  the PR (not merged by this session).
- Pushed `96fa76c1` and opened PR #206 (https://github.com/AlSherif/kritzel-theater/pull/206); runs CI 51805587578,
  Platform 51805587559, CLA 51805587616 (passed). This line is a local notes commit, not pushed (each push reruns the
  platform run); it goes on with the next plan's branch.
- CI fix after PR #206's first platform run (51805587559: every Android device job failed; the store build now
  defaults to Kritzel AI): (1) `FindFiguresStep` offered the AI scan by default while Kritzel AI was the way but not
  set up, so "Find figures" opened the set-up in every scan test (review, plates, stage sets from an image, wide stage
  sets, scan, stage preview). Decision: new `aiNeedsSetUpProvider` (Kritzel AI is the way and has no key); the scan's
  switch starts off then until the family turns it on, so a scan never opens the set-up unasked (`4b2c177a`, widget
  test added). (2) The library-story world (one-tap idea, story versions, AI wishes, story trip) seeded the own
  account's consent without the way: one helper `integration_test/support/own_ai_account.dart` now seeds the way and
  the consent for all eight files that need it (`f15c2425`). (3) The update case is covered at the wiring level: an
  install with an own key and no stored way keeps the own account (way, key, consent) also after the key goes; a fresh
  store install starts on Kritzel AI not set up; the F-Droid wiring has no managed way. Checks: `flutter analyze`;
  `flutter test` of `ai_access`, `drawings`, `architecture`, `app` (1,908 passed); local AVD `kt_langcheck_phone`
  (play suite binary built as CI builds it, a fresh install per file): one_tap_idea, review, scan, stage_preview,
  plates, stage_sets_from_image, wide_stage_sets, story_versions, ai_wishes, story_trip, kritzel_ai: 11 of 11 passed.
  Intent: push the fix with the notes commit `5dcfb630`.
- Done: merged as PR #206 (merge commit f7e0b01e) on 2026-12-25 by the coordinator; CI and Platform green at 4c89cc3e (tablet 3/3 rerun once after an asset download 503); 0 USD. Not to be resumed.
