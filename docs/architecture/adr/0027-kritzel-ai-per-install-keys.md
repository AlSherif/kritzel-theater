---
type: Decision
title: "ADR-0027: Kritzel AI: per-install OpenRouter keys from a minimal key service"
description: Accepted 2026-12-21 - an exception to ADR-0001. ai_access keeps the family's own OpenRouter key and the own endpoint and adds a third provider, Kritzel AI. A minimal key service outside the app (services/key_service, AGPL, TypeScript on Cloudflare Workers with D1) registers an install by an anonymous random install id (App Attest or Play Integrity in the store builds, an invite code in the beta), creates one OpenRouter key per install under the project's account with a guardrail and a limit, returns it once, and raises or lowers the limit after verified store purchases, renewals and refunds. Drawings, prompts and stories never pass the service; the app sends them straight to OpenRouter with data_collection deny. The service's HTTP API has an OpenAPI spec generated from its code and a generated client in the app. The F-Droid build has no Kritzel AI, no purchases and no Play SDKs. "No accounts" means no personal accounts.
tags: [adr, ai_access, openrouter, key-service, backend, privacy, purchases, flavours, cloudflare, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
---

# ADR-0027: Kritzel AI: per-install OpenRouter keys from a minimal key service
Status: **accepted** 2026-12-21 by the owner (the easy AI access report's decision 12, "fine", decision 2, "okay, sounds
fine", decision 9, "ok", and on 2026-12-21: "alright AI Access, looks good: 1. yes … everything else as recommend").
Proposed by the [easy AI access spike](../../evaluations/easy-ai-access.md) ("Draft ADR"), researched further by the
[rules spike](../../evaluations/easy-ai-access-rules.md); numbered when the implementation batch "Easy AI access &
content safety" was planned (2026-12-21, plans `docs/plans/m5-easy-ai-access-content-safety-*`). Checked with
`isaqb-software-architect` in planning mode. Amends [ADR-0001](0001-flutter-app-without-backend.md) (an exception) and
extends [ADR-0016](0016-ai-access-gate.md) (a third provider behind the gate). Not built yet: the batch builds it.

## Context
Beta families must scan and get stories without an OpenRouter account (Q9 changed 2026-12-20; FIRST_DRAFT.md, "Easy AI
access for the beta"). ADR-0001 rules out an own backend; CLAUDE.md rules out secrets in code and accounts, and keeps
drawings away from everyone but the AI provider. No free model passes the scan
([free models](../../evaluations/free-models.md)), and OpenRouter's free limits are global per account. OpenRouter's
management API creates keys with a credit limit and a reset; guardrails bind a key to listed models and providers with a
budget. OpenRouter's terms (7.4 "reselling API access") and its 18+ rule were vendor questions; the owner judged from
the research that the usage fits (the management API names "unique API keys for each customer instance" as its use case,
its DPA knows "End Customers") and that the 18+ rule binds the parent, who is the app's user; no vendor message is sent
(owner, 2026-12-21: "openrouter accepts this type of usage. Usage for 18+: that would only restrict direct uncontrolled
api usage, we disregard that", "b) We skip the vendor messages").

## Options
- (A) only the family's own key;
- (B) free models through project accounts;
- (C/D) per-install keys from a minimal service, funded by the project or by purchases;
- (E) a full proxy;
- (F) an own hosted model;
- (G) other providers' free tiers through a proxy.

Details and the threat table: [easy AI access](../../evaluations/easy-ai-access.md), "Options".

## Decision
1. **Providers.** `ai_access` gets a provider port (review D3); providers are data where possible (ADR-0026): the
   family's own OpenRouter key (OAuth PKCE or pasted), the own endpoint (the offline batch), and **Kritzel AI**. It stays
   the only module that sends anything off the device.
2. **A key service outside the app** (`services/key_service/`, AGPL-3.0 in this repository, TypeScript on Cloudflare
   Workers with D1):
   - registers an install: an anonymous random install id the app makes on first use, App Attest (iOS) or Play
     Integrity (the Play build) where the device supports it, an invite code in the beta;
   - creates one OpenRouter key per install under the project's organisation account through the management API, with
     a guardrail (the app's models and providers from `models.json`, no `:free` models) and a limit (USD);
   - returns the key once;
   - raises or lowers the key's limit after verified store purchases, renewals and refunds (Apple's signed
     transactions and App Store Server Notifications V2; Google's Play Developer API and real-time developer
     notifications).
3. **Drawings, prompts and stories never pass the service.** The app sends them straight to OpenRouter with the
   per-install key and `provider.data_collection: "deny"`. The service stores only:
   - the install id;
   - the key's hash (OpenRouter's key id);
   - the attestation key id;
   - an invite code's hash and use;
   - a purchase ledger (transaction ids, product, period, amounts).

   No request bodies are logged and no IP address is kept beyond a short in-memory rate limit.
4. **Contract.** The service's HTTP API has an OpenAPI spec generated from its code, committed and checked in CI; the
   app's client is generated from it (CLAUDE.md, "API contracts"). The store notifications are the stores' formats,
   verified by their signatures.
5. **Sources of truth.** OpenRouter holds each key's limit and usage (the app reads credits left from `GET /key` with its
   own key, so the service needs no balance endpoint); the service's ledger holds purchases, idempotent by transaction id,
   so a limit can always be derived again (allowance + purchases − refunds); the app holds only the install id, the key
   (secure storage) and the chosen provider.
6. **Builds.** Android gets two flavours: `play` (Kritzel AI, Play Integrity, Play Billing) and `fdroid` (the own key
   and the own endpoint only; no Kritzel AI, no purchases, no Play SDKs). iOS has one build (App Attest is Apple's own).
7. **"No accounts"** means no personal accounts: no e-mail, name, login or password anywhere. An anonymous random
   install id is allowed.

## Consequences
- **ADR-0001 gets this exception:** besides the app there is one minimal service. It is not a backend for the app's
  data: everything except the AI calls keeps working offline, and the family's own key works without the service.
- **The project becomes the controller of Kritzel AI requests** (OpenRouter its processor):
  - a new consent version naming the project and OpenRouter;
  - a privacy policy for the app and the service, an Impressum;
  - the stores' privacy answers.
  The owner accepted the remaining legal risk without a lawyer (2026-12-21, FIRST_DRAFT.md, "Easy AI access: the
  owner's decisions").
- **Architecture docs:** a second deployable and new external systems (OpenRouter's management API, the stores'
  server APIs, App Attest, Play Integrity, Cloudflare) enter architecture §3 and a new deployment view (§7); the
  service gets its own page and its own CI job; the app gets build flavours. The batch's plans do these updates.
- **Vendor dependence:** the project depends on OpenRouter's terms and its management API. The provider port keeps a
  relay or another provider an adapter away.
- **Loss is capped:**
  - by the project account's prepaid balance (about 20 USD in the beta, no auto top-up);
  - an extracted key, by its own limit and guardrail;
  - farming of starter keys, by attestation, a daily cap on new keys and invite codes.
- The service's secrets (the management key, the store keys) live only in the host's secret store, never in the
  repository; the app holds no project secret.

## Alternatives
- **A only:** rejected: the beta keeps the OpenRouter hurdle (Q9 changed).
- **B (free through project accounts):** rejected: no free model passes the scan; OpenRouter's free limits are shared
  per account, and extra accounts are forbidden (terms 7.3).
- **E (full proxy):** rejected for now: the project's server would see every drawing in transit, a change to the
  privacy rule. It stays the fallback if OpenRouter ever refuses per-install keys (the owner's decision then).
- **F (own hosted model):** rejected for the beta: weaker quality, operations for a solo owner, children's drawings on
  own servers; pays off only far beyond 1,000 families (7.1 stays after the first families).
- **G (other free tiers via a proxy):** rejected: tiny shared limits, unmeasured quality, and a proxy as in E.
