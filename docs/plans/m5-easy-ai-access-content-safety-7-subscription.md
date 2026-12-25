---
type: Plan
title: "M5 · Easy AI access & content safety · 7/8 · The Kritzel AI subscription"
description: "Seventh plan of the batch (decision 5): one auto-renewing subscription, 1.99 EUR a month with 1 EUR of AI allowance a month shown as stories. It covers: in_app_purchase in the Play and iOS builds only (plan 4's rule); the parent gate before buying; restore and manage. The key service verifies Apple's signed transactions and Google's subscription state and keeps the ledger, idempotent by transaction id. Store notifications (Apple V2, Google RTDN through Pub/Sub push) set the key's limit to usage plus allowance on every renewal and to usage on a refund or expiry, so the monthly allowance lapses at the period's end. Sandbox purchases grant only a token allowance, so testers can't spend the project's money. Store APIs behind fakes until owner step e; purchases stay switched off until the public release. 0 USD."
tags: [plan, ai_access, purchases, subscription, key-service, storekit, play-billing, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: subscription
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 7/8 · The Kritzel AI subscription

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 7 (the report's plan line 5). Inputs:
decision 5 (owner, 2026-12-21: "maybe let's aim for 1.99 and offer 1 euro of credit") with the coordinator's check and
recommendation (FIRST_DRAFT.md, "Easy AI access: the owner's decisions": 1.42 EUR proceeds, worst-case margin +0.36
EUR; shown as "about 150 stories a month"; **the presentation decided 2026-12-21**: "The rest as recommended"); decision 6 (not Kids
Category; the parent gate on purchases); the [rules research](../evaluations/easy-ai-access-rules.md) ("What Apple and
Google cover, and what is left": verify each purchase, the ledger, restore, refunds, renewals; V7 unverified, so the
wording is "monthly allowance"); [ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md). Mode
**detailed**: money, store rules, a contract change, a Play-only plugin.

**When and where:** after plan 6 is merged; worktree `../kritzel-theater-next`, branch `feat/subscription`.

## Outcome and scope
- **Outcome:**
  - the app (Play and iOS builds) offers in the AI settings' Kritzel AI card, and in the "allowance used up" message,
    "Subscribe: about 150 stories a month for 1.99 EUR" (the price from the store), behind the parent gate;
  - "Restore purchases" and "Manage subscription" (the store's page);
  - the key service gains `POST /v1/purchases`, `POST /v1/notifications/apple` and `POST /v1/notifications/google`;
  - everything is switched off until the public release by `purchases: false` in `assets/ai_access/kritzel_ai.json`
    (the app) and `PURCHASES_MODE = "off"` (the service; `"sandbox"`, `"production"`).
- **Acceptance:**
  - service tests with fakes:
    - a verified first purchase raises the key's limit to usage + allowance;
    - the same transaction again → no second raise (idempotent);
    - a renewal notice for the next period → limit = usage + allowance (the unused rest lapses);
    - a refund or revoke → limit = usage;
    - an expiry → limit = usage;
    - a forged JWS or token → 400 and nothing changes;
    - a sandbox purchase grants only `SANDBOX_ALLOWANCE_USD` (default 0.01);
    - `PURCHASES_MODE = off` → 404 on the purchase routes;
  - app tests with a fake store:
    - the parent gate comes before the store sheet;
    - a purchase is finished (iOS) or acknowledged (Play) only after the service confirmed it;
    - a failed confirmation is retried on the next start from the store's pending purchases;
    - restore re-sends the active subscription;
    - F-Droid shows no subscription (closure guard and dex check of plan 4 pass with `in_app_purchase` listed as
      Play-only);
  - a StoreKit configuration file lets the iOS simulator buy in Xcode's local test store;
  - the OpenAPI spec and the generated client are current;
  - all gates.
- **Non-goals:**
  - no consumable packs and no yearly plan (later lines in `TASKS.md`);
  - no live store products (the owner creates them in App Store Connect and Play Console at owner step e);
  - no switch to production (the public release);
  - no receipt UI beyond the stores' own.

## Repository and architecture
- **App, part `purchases`** (→ `kritzel_ai`, `gateway`) in `ai_access`:
  - `domain/`: the port `StorePurchases` (products, buy, restore, a stream of purchase updates, finish), the use case
    `Subscribe` (gate → buy → confirm with the service → finish) and `SubscriptionView` (active, renews on, allowance
    as stories);
  - `data/store/`: the `in_app_purchase` adapter (BSD-3-Clause, Flutter team; its Android side pulls Google Play
    Billing, so it is Play-only: `fdroid/play_only_packages.txt` lists `in_app_purchase`, `in_app_purchase_android`,
    `in_app_purchase_storekit`, `in_app_purchase_platform_interface`), wired only by `lib/app/store_wiring.dart`;
  - `presentation/`: the subscribe row and the restore and manage buttons.

  Product id `kritzel_ai_monthly` (config in `kritzel_ai.json`).
- **Service:**
  - `src/adapters/apple_store.ts`: verify the signed transaction (JWS, x5c chain to Apple's root certificate, bundle
    id, product id, environment), and the App Store Server Notifications V2 payload the same way;
  - `src/adapters/google_play.ts`: `purchases.subscriptionsv2.get` through the Play Developer API with a service
    account (fake until owner step e); the RTDN push endpoint verifies the Pub/Sub push's OIDC token (audience, issuer)
    before reading the message;
  - `src/domain/allowance.ts`: the limit math (below);
  - the ledger table from plan 5 gets rows of kind `purchase`, `renewal`, `refund`, `revoke`, `expire`.
- **The limit math** (ADR-0027 decision 5: re-derivable):
  - subscription keys have no `limit_reset`;
  - on each verified period start the service reads the key's usage from OpenRouter and sets
    `limit = usage + ALLOWANCE_USD` (default 1.08 USD ≈ 1 EUR);
  - on a refund, revoke or expiry it sets `limit = usage`;
  - an invite or starter allowance on the same install is replaced by the subscription's while it runs.
  - This avoids depending on OpenRouter's monthly reset date (V3) and makes the allowance lapse with the store period,
    worded as a "monthly allowance" (V7 unverified, accepted).
- **Sandbox safety:** TestFlight and Play test purchases verify as sandbox; they grant only `SANDBOX_ALLOWANCE_USD`, so
  the flow is testable without spending the project's balance.

```mermaid
sequenceDiagram
  participant P as Parent
  participant A as app: ai_access/purchases (new)
  participant S as App Store or Google Play
  participant K as key service (changed)
  participant O as OpenRouter
  P->>A: Subscribe (parent gate)
  A->>S: buy kritzel_ai_monthly
  S-->>A: signed transaction or purchase token
  A->>K: POST /v1/purchases (install secret)
  K->>S: verify (JWS chain or Play Developer API)
  K->>O: read usage, set limit = usage + allowance
  K-->>A: allowance
  A->>S: finish or acknowledge
  S-)K: renewal, refund, expiry notifications
  K->>O: set limit
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Product | One auto-renewing monthly subscription, 1.99 EUR, 1 EUR of AI allowance a month | The owner's aim (decision 5); Google takes 15 % on subscriptions vs 25 % on one-time products (V6) | owner |
| 2. Presentation | "About 150 stories a month", with the clean-up's cost note; never euros of credit | The coordinator's recommendation (decided 2026-12-21); a monthly allowance, not bought credits (V7) | coordinator |
| 3. Plugin | `in_app_purchase` (BSD-3-Clause, allowlisted), Play-only in the F-Droid sense | Maintained by the Flutter team, StoreKit 2 and Play Billing; own channels would duplicate it. Its Android side brings Google's Play Billing library (proprietary, outside the allowlist): allowed in the `play` flavour by decision 10 and ADR-0027, **confirmed by the owner with the batch's approval** (2026-12-21; CLAUDE.md, "Hard rules") | owner, CLAUDE.md |
| 4. Finish after confirmation | The app finishes (iOS) or acknowledges (Play, within 3 days) only after the service raised the limit | No charge without an allowance; Play refunds unacknowledged purchases after 3 days | store rules |
| 5. Switches | `purchases: false` in the app config and `PURCHASES_MODE = off` in the service until the public release; the beta runs on invite codes (decision 4) | TestFlight purchases are sandbox anyway; nothing to sell in the beta | report |
| 6. Price changes | Set in the stores, never in the app; the app shows the store's localized price | Store rules | judgement |

## Tasks
### T1 — Service: verification, ledger, notifications
- Adapters, the allowance math, the three routes with OpenAPI metadata, `PURCHASES_MODE`, `ALLOWANCE_USD`,
  `SANDBOX_ALLOWANCE_USD`, the secrets' names (`APPLE_ISSUER_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` for the App Store
  Server API if needed, `GOOGLE_SERVICE_ACCOUNT_JSON`, `PUBSUB_AUDIENCE`) in the runbook only; tests for every Acceptance
  case with recorded payload shapes (Apple's and Google's documented examples, signed by a test chain).
- Check: `npm test`; spec regenerated and committed.

### T2 — App: port, adapter, use case
- The `purchases` part, `in_app_purchase` added (pubspec, `check_licenses.sh` passes for the Dart packages; the native
  Billing library noted in `fdroid/README.md`), listed Play-only, wired in `store_wiring.dart`; the generated client
  regenerated; `Subscribe`, pending-purchase recovery on start, restore.
- Check: unit tests with a fake `StorePurchases` and a fake service; the F-Droid closure guard and the dex check.

### T3 — UI and the local store test
- The subscribe row (parent gate), restore and manage, the "allowance used up" message's subscribe action, ARB de and
  en; `ios/Runner/KritzelAi.storekit` (the product at 1.99 EUR) for local simulator tests.
- Check: widget tests at phone and tablet sizes (portrait and landscape); a local iOS simulator run of a purchase in
  Xcode's test store with the service under `wrangler dev` (`PURCHASES_MODE = sandbox`, fake Apple verifier),
  reported in the PR.

### T4 — Docs and delivery
- `docs/modules/ai_access.md` (part `purchases`), `docs/services/key-service.md` (routes, math, secrets, the owner's
  store set-up steps: products, the App Store Server Notifications URL, the Pub/Sub topic and push subscription, the
  service account), architecture §6 (the purchase sequence without marks) and §7, the glossary ("Monthly allowance"),
  `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/privacy-and-store-texts`.

## Verification
All gates of CLAUDE.md "Build & test"; the service's tests and spec check; Android device tests in CI; the local iOS
run of T3 (native change: a StoreKit file and a plugin with native code). Deferred to owner step e and the public
release: products in both stores, one sandbox purchase on a phone and an iPad against the deployed service (0 USD),
then production at release.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/app/**`, `pubspec.yaml`/`pubspec.lock` (`in_app_purchase`),
`ios/Runner/**` (StoreKit file), `android/**` (if the plugin needs flavour settings), `fdroid/**`, `services/**`,
`assets/ai_access/**`, `lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `.github/**`, `docs/**`, `TASKS.md`.
Agreed extensions: adding `in_app_purchase` (BSD-3-Clause) and its federated packages; npm packages for JWS/x5c
verification within the licence allowlist. Stop for the owner: any other licence outside the allowlist. No store account, product or live call. VCS writes as the batch
pipeline describes. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: purchases stay in
`ai_access` while credits are AI budget; the ledger and OpenRouter as the two sources of truth; the store adapter only
in the store wiring). Submitted with the batch for the owner's approval.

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
This revision: the presentation ("about 150 stories a month") and the Play Billing licence exception marked as decided; the next plan is privacy-and-store-texts. No change of scope.

## Execution notes (nonbinding)
- Start 2026-12-25 on `feat/subscription` (from main `f7e0b01e` with plan 6's closing notes commit `bfff30a6`, kept);
  no uncommitted changes before the first edit. Planning baseline `e2b967d` predates the history rewrite; re-read on
  `f7e0b01e`: the key service of plan 5 (Hono + zod-openapi, D1, ports with fakes, OpenAPI 3.0.3) and the part
  `kritzel_ai` of plan 6 (generated client, vault, `ManagedAiAccess`, store entry `ai_access_store.dart`). Commits
  follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session.
- **Owner decisions of 2026-12-25 added to this plan** (relayed by the coordinator):
  1. Delete the key on disconnect, keeping the remaining credit. Owner: "ideally we delete the key on disconnect and
     unsubscribe but on disconnect we maybe need to hold the credit amount in storage if the user is subscribed".
     A service route deletes an install's key (install secret), holding what is left for the current period in D1;
     a reconnect or restore gets a key limited to it; the app's "Disconnect" calls it, keeps the install id and secret,
     and offers the store's manage-subscription link (the app can't cancel a store subscription).
  2. A scheduled Worker (cron trigger) deletes keys unused for two months, decided privacy-preservingly.
  3. Beta access is invite codes only. Owner: "we should just make a fixed set of codes with a limited amount of keys
     and that should be it for the beta". The starter is switchable off, OFF by default for the beta; a total cap if
     not covered by `max_uses` and `MAX_NEW_KEYS_PER_DAY`; the runbook shows 25 codes × 3 devices; App Attest and Play
     Integrity need not be live for the beta (the code stays).
  4. App Attest assertions on later calls: not added (the coordinator's recommendation after the owner's question;
     purchases carry store-signed receipts). The `TASKS.md` follow-up stays.
- T1 done (service): migration `0002_subscriptions.sql` (installs rebuilt: key-less installs, kind `subscription`,
  `held_usd`/`held_until_day`, `usage_mark`/`usage_mark_day`; table `subscriptions`), `src/domain/allowance.ts` (the
  limit math), `install_allowance.ts`, `purchase_use_case.ts` (confirm, Apple and Google notifications, restore moves),
  `release_key_use_case.ts` (delete route, clean-up), adapters `apple_store.ts` (JWS + x5c to `APPLE_ROOT_CA`),
  `google_play.ts` (subscriptionsv2, Pub/Sub OIDC), `google_auth.ts` (shared with Play Integrity); routes
  `POST /v1/purchases`, `POST /v1/notifications/apple`, `POST /v1/notifications/google`,
  `DELETE /v1/installs/{installId}/key`; the Worker's `scheduled` handler and `[triggers] crons`; `STARTER_ENABLED`
  ("false"), `PURCHASES_MODE` ("off"), `PRODUCT_ID`, `ALLOWANCE_USD` (1.08), `SANDBOX_ALLOWANCE_USD` (0.01),
  `APP_BUNDLE_ID`, `APPLE_ROOT_CA`, `PUBSUB_AUDIENCE`, `PUBSUB_SERVICE_ACCOUNT`, `UNUSED_KEY_DAYS` (60),
  `CLEANUP_BATCH` (20); service version 0.2.0, `openapi.json` regenerated. Decisions (one line each):
  - **No App Store Server API key** (`APPLE_ISSUER_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY` not needed): StoreKit 2's
    signed transactions and V2 notifications carry their own x5c chain and are verified locally, as Apple's library does.
  - **Apple Root CA - G3 as a var** (`APPLE_ROOT_CA`, empty until owner step e, fails closed with 503), like plan 5's
    App Attest root: fetching it from Apple was out of bounds.
  - **Store ids are hashed** (`store` purpose) in `subscriptions` and the ledger, like every other id in D1.
  - **One ledger row per event id** (`period:<transactionId>`, `<kind>:<transactionId>`); OpenRouter is changed before
    D1, so a lost write is repeated by the store's or the app's retry and the formula gives the same limit again.
  - **Allowance in the API:** kind `subscription`, resets `period`, optional `periodEnd` (the app keeps unknown values,
    ADR-0026); internally a period key has no `limit_reset`.
  - **A restore on another install moves the period's rest** there (ledger kind `transfer`, beyond the plan's five):
    one subscription, one install at a time; the old key is limited to its usage.
  - **An ended subscription limits the key to its usage** (the plan's rule), the invite is not restored; purchases are
    off while invites run (beta), so the two don't meet before the public release.
  - **Held credit for every allowance kind** on a key deletion (period rest until the period's end, a monthly invite's
    until the month's end, a one-off amount until spent): otherwise a reconnect would refill a monthly invite or lose
    a one-off amount. A key-less install's reconnect is no rotation (no rotation cap), since nothing is refilled.
  - **"Unused" = OpenRouter's total `usage` unchanged since the install's usage mark**; only marks older than 60 days
    are looked at (one GET per install per two months at most), at most `CLEANUP_BATCH` a run; no log, no IP.
  - **No new total cap:** with the starter off, every install needs an invite use, so installs ≤ Σ `max_uses` (25 codes ×
    3 = 75), each with at most one live key; `MAX_NEW_KEYS_PER_DAY` caps the rate. The owner's "if not already
    covered" applies.
  - **Without the starter, a registration without a code answers 403 `invite_required`** before any attestation is
    checked.
  - **A key-less install redeeming a code answers 409 `no_key`** (the app sets up again first).
  - **Notifications skip the per-connection limit** (Apple and Google send from few addresses, in bursts; they are
    authenticated by signature or OIDC); a conflicting write answers 503 so the store retries.
  Checks: `npm run typecheck` clean; `npm test` 133 passed (new: `purchases.test.ts`, `release_key.test.ts`,
  `store_adapters.test.ts`, `allowance.test.ts`); `npm run spec` written; licences 7 shipped, 0 outside.
- T2 + T3 code done (app): `in_app_purchase` ^3.3.2 and `in_app_purchase_android` added (BSD-3-Clause; listed
  Play-only with `in_app_purchase_storekit` and `in_app_purchase_platform_interface`; `fdroid_prepare.py` on a copy:
  removed, `pub get`, `--check` ok); the generated client regenerated; the part `purchases` (`domain/`:
  `StorePurchases`, `SubscriptionPurchases`, `SubscriptionView`; `data/`: `InAppPurchaseStore`,
  `ManageSubscriptionLink`; `presentation/`: providers, the subscribe/restore/manage row, the Disconnect note,
  `PurchasesSlot`), wired by `ai_access_store.dart`; `kritzel_ai` gains `deleteKey`/`confirmPurchase`, the period end
  in the vault, `clearKey`, the new problems and `KritzelAiSubscriptionSlot`; the gateway's `ManagedAiAccess` gains
  `start()` and `offersSubscription()`, `startAiAccess` runs after the first frame; `AiAllowanceUse` replaces the
  `allowance` flag of `aiProblemMessage` (drawings and stories callers changed, signature only);
  `ios/Runner/KritzelAi.storekit` (1.99 EUR, storefront DEU) referenced by the Runner scheme. Decisions:
  - **The subscription plugs into Kritzel AI's screens through a slot** (`KritzelAiSubscriptionSlot`, null unless the
    store entry wires it): `purchases` → `kritzel_ai` as the plan says, without `kritzel_ai` knowing `purchases`.
  - **The checker lets a store-only part import another store-only part** along its declared dependency
    (`scripts/check_boundaries.py`, with self-tests): the plan's `purchases` → `kritzel_ai` needs it; an ordinary part
    still can't (outside the plan's listed paths, but the plan's own structure requires it).
  - **The parent gate always comes before the store's sheet** (it spends money), restore and manage need none
    (restore buys nothing; manage opens the store, which asks its own questions).
  - **A purchase is finished only after the service confirmed it**; a failed confirmation leaves it unfinished, the
    next start sends it again (`startAiAccess` → `PurchasesSlot.start` → Play's unacknowledged purchases, iOS's
    re-delivered unfinished transactions); restore re-sends but never finishes (already finished).
  - **Disconnect calls `deleteKey` best-effort** (busy retried) and always forgets the key here: an offline
    Disconnect still disconnects this device; the key then stays until the service's clean-up. The dialog's text
    says the credit is kept for this device.
  - **"About 150 stories a month"** is `subscriptionUsd` (1.08) / `storyCostUsd`, the price is the store's localized
    one; config keys `purchases` (false), `productId`, `subscriptionUsd` in `kritzel_ai.json`, same format version
    (new optional keys, ADR-0026).
  - **A used-up allowance names the subscription** only when it is offered (`AiAllowanceUse.subscribable`); the action
    stays "open the AI settings", where the row is.
  - **The Play manage link** uses `https://play.google.com/store/account/subscriptions?sku=…&package=…`, Apple's
    `https://apps.apple.com/account/subscriptions`.
- T4 docs done: `docs/services/key-service.md` (routes, D1, limits, Disconnect, the clean-up, configuration, the beta
  runbook with 25 codes × 3 devices and no App Attest or Play Integrity needed, the store set-up runbook),
  `docs/modules/ai_access.md` (part `purchases`, level-2 diagram), architecture §3 (the stores as external systems),
  §5, §6 (the purchase sequence, Disconnect), §7, §11, the glossary ("Monthly allowance"), CLAUDE.md "Project
  specifics" and "Hard rules", `fdroid/README.md`, `TASKS.md` (line ticked; follow-ups: the public release's
  registration path, the store set-up, the manual Xcode test-store purchase), `docs/log.md`. OKF validator conformant.
- `/code-review` (medium) on the branch: 9 findings, 8 fixed, 1 left for the public release:
  - fixed: a monthly key reconnected with a held amount kept the small limit after OpenRouter's monthly reset → the
    reconnect stores a refill day and the daily job (`refillHeldKeys`, before the clean-up) gives the full limit back;
  - fixed: a restore's move capped the old key before saving, so a retry after a lost write moved 0 → the old key is
    read first and capped only after the save (a failed cap then leaves at most one period's rest on it, documented);
  - fixed: the old install kept its held amount after a move → `savePeriod` forgets it in the same transaction
    (`releaseHeldOf`);
  - fixed: an ended subscription also lost the install's monthly invite → the key falls back to the invite's monthly
    limit (allowance kind `invite`); a one-off or starter allowance stays replaced (decision changed from T1);
  - fixed: a refund of an earlier period ended the running one → Apple: only recorded when the refunded transaction's
    period end is before the subscription's; Google: a voided order is re-read and only recorded while the
    subscription is still active;
  - fixed: a Disconnect-reconnect loop could use up the daily cap of new keys → a reconnect counts on the rotation
    counter, with `RECONNECTS_PER_MONTH` (3) more than rotations;
  - fixed: `STARTER_ENABLED = "false"` zeroed the starter's amount for earlier starter installs → `STARTER_USD` is
    always read, the switch only gates new starters;
  - fixed: on Google Play the app never learned of a renewal and offered "Subscribe" again → once the stored period
    is over, the app's start quietly restores on Play and confirms again (`refreshRenewal`; iOS hands renewals over);
  - left (owner question, follow-up in `TASKS.md`): a purchase isn't bound to the install that bought it, so a leaked
    signed transaction or purchase token could move one period's rest elsewhere; binding with `appAccountToken` /
    `obfuscatedAccountId` changes what Apple and Google receive and the restore rules, so it waits for the public
    release (purchases are off until then).
  Service tests now 139 (T1's note said 133; the real count at T1 was 131).
- Local gates on the final code: `dart format` clean, `flutter analyze` no issues, `flutter test` 4570 passed
  (29 skipped), `build_runner` no diff, boundaries 0 violations (self-test passed), SPDX 0 missing,
  `check_licenses.sh` passed, the generated client current, key service `typecheck` clean, `npm test` 139 passed,
  spec unchanged, licences 0 outside; `fdroid_prepare.py --self-test` passed and `--check` on a prepared copy ok;
  OKF validator conformant. iOS simulator build of the suite passed; the iPhone and iPad suites run locally.
- Intent: push `feat/subscription` and open the PR (not merged by this session).
- Pushed `feat/subscription` at `c31c010b`; PR #208 https://github.com/AlSherif/kritzel-theater/pull/208 (open,
  not merged); runs on that head: CI 51830905456, Platform 51830905470, CLA 51830905607.
- CI run 51830905470: `android-build (fdroid)` failed: `fdroid_prepare.py` (plan build-flavours) checked
  `pubspec.lock` right after removing the packages, before `flutter pub get`, so the step stopped (the list was empty
  until now). Fixed: preparing checks only the closure, `--check` after `pub get` checks the lock (self-test
  adjusted); a prepared copy now exits 0. iPhone 18 Pro suite locally: 37/37 passed, all on the first attempt.
- Intent: push the fix.
- Pushed `f9c34eae`; runs on it: CI 51833592985, Platform 51833592958, CLA 51833591679 (passed).
- iPad Pro 13-inch (M5) suite locally: 35/37 passed; `shadows_test` ("clear day: not within 1:30") and
  `effects_round_2_test` ("dark room: not within 1:30") failed, also when rerun alone; pre-existing: the nightly
  run on main at 4625121 fails with the same two messages on the iPad (issue #68). PR body updated with the results
  and links to `f9c34eae`. Handed back to the coordinator with CI running (not merged); this notes commit stays local
  (no notes-only push).
- Done: merged as PR #208 (merge commit f395c9c6) on 2026-12-25 by the coordinator; CI and Platform green at f9c34eae; 0 USD. Owner questions (registration at the public release, purchase binding) passed to the owner. Not to be resumed.
