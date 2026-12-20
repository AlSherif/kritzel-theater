---
type: Plan
title: "M4 · Single plan · Easy AI access for the beta (spike)"
description: "A research and design spike alongside the batch 'Story writing', after the free scan model spike reports: how a family scans and gets stories at the beta without knowing OpenRouter. Free access through accounts the project provides (OpenRouter's free limits and terms, a project-funded starter credit, other providers' free tiers), key handling without a key in the app (OpenRouter's provisioning API behind a minimal service that never sees drawings vs a full proxy, OAuth PKCE, abuse protection without user accounts, the F-Droid build), the paid way (credits or a subscription with a monthly quota, store rules incl. the Kids Category, receipt verification, a price model from the measured costs, cheaper routes than pay-as-you-go), an own hosted model, and the consequences for ADR-0001, the hard rules, privacy law and the owner's business steps. 0 USD, no accounts, no production code. Result docs/evaluations/easy-ai-access.md: options table, one recommended architecture with a diagram, the owner's decisions, a draft ADR and the plan lines for the implementation batch before the beta."
tags: [plan, spike, ai-access, openrouter, monetisation, hosting, privacy, beta, research, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
contract_version: 3
plan_id: easy-ai-access-spike
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: a19cc60
---
# M4 · Single plan · Easy AI access for the beta (spike)

Ticket: none. TASKS.md, M4: "Spike alongside the batch \"Story writing\", after the free scan model spike reports:
easy AI access for the beta". The owner, 2026-12-20 (FIRST_DRAFT.md, "Easy AI access for the beta"), verbatim:

> "Very important we need a user friedly way for making everything work at the beta. Most people won't create a new
> openrouter account if they don't know open router. We need a solution to offer them the full functionality anyway.
> 1. Free model through one or more app accounts (if possible) 2. paid solution: users buy credits or subscribe and
> get a fixed number of credits, and we use our own ai solution to provide answers, either via openrouter (ideally
> some better more cost efficient plan) or host our own specialized model. If the monetizing spike is after the beta
> we need a smaller spike with that focus before the beta so that people can even use the story generation."

Mode **detailed**: every option touches hard rules (no own backend, no accounts, no secrets in code, kids' privacy,
F-Droid) and money or accounts, which only the owner decides. The spike decides nothing of that; it researches,
compares and recommends.

**When and where (schedule):** alongside the batch "Story writing", starting once the
[free scan model spike](m4-single-free-scan-model-spike.md) has merged `docs/evaluations/free-models.md` (its passing
free models, rate limits met and requirement check are this spike's free-model numbers). Research only, 0 USD. In its
own worktree `../kritzel-theater-access` from `origin/main` (created again after this plan's docs worktree of the
same name is removed), branch `feat/easy-ai-access-spike`. It shares only `TASKS.md`, `docs/log.md` and
`docs/evaluations/index.md` with the other running work; its PR is chained, never merged in parallel with another PR
that touches them. The implementation becomes its own batch before the beta (`TASKS.md`, M5: "Easy AI access
(implementation batch, from the spike)"), planned after the owner has decided the spike's questions. No file in
`lib/`, `test/`, `assets/`, `scripts/` or `pubspec.yaml` changes.

## Outcome and scope
- **Outcome:** `docs/evaluations/easy-ai-access.md` (type Evaluation) with: in short (the recommendation in five
  lines); the inputs (usage profiles, cost per story, Decision 3); findings per research area (Decisions 5–10), each
  fact with its source (URL, publisher, date read) and marked *verified* (read in an official source that day) or
  *unverified* (memory, a third party, or behind a login); the **options table** (Decision 4 and 11); the
  **recommended architecture** with a Mermaid diagram; the **owner's decisions** it needs, each with a recommendation
  and what follows from either answer; a **draft ADR** (status *proposed*, not accepted, not in `docs/architecture/adr/`);
  **questions for vendors** the owner may ask (OpenRouter, the stores) where public sources don't answer; and the
  **plan lines** for the implementation batch before the beta.
- **Acceptance:** every research question of Decisions 5–10 answered or explicitly marked "not answerable from public
  sources" with the question for the owner; every option of Decision 4 scored in every column of Decision 11; the
  cost cells traceable to the evaluation files and the cited price pages; 0 USD spent; no account created, no key
  used, no login, no vendor contacted; the draft ADR checked with `isaqb-software-architect` in planning mode; the OKF
  validator shows only its known warnings.
- **Non-goals:** no implementation, no prototype service, no app change (the batch after the owner's decisions); no
  requests to any AI model (the free-model numbers come from `free-models.md`; the other providers' measurement on the
  photos stays the Offline batch's research line); no legal or tax advice (the spike lists what a lawyer or tax
  adviser must check); the full monetisation (7.2) and hosting (7.1) evaluations stay after the first families; the
  website and privacy policy texts (M5 lines) are inputs for later, not written here.

## Repository and architecture
- **Today's access path** ([ai_access](../modules/ai_access.md), [ADR-0016](../architecture/adr/0016-ai-access-gate.md)):
  the parent connects their own OpenRouter account by **OAuth PKCE** (a loopback callback, `limit=5`,
  `key_label=Kritzel-Theater`, `POST /auth/keys`) or pastes a key; the key lives in `flutter_secure_storage`. Every
  request goes through `PolicyGateway` (versioned consent given for the provider's base URL, limits, kid-safe preamble,
  output check) and `OpenRouterClient` (`provider: {data_collection: "deny", require_parameters: true}`, strict JSON
  Schema; another base URL gets no `provider` field). The cost gate (opt-in daily limit, `:free` never asks) and
  `AiRateLimited.dailyLimitResetsAt` (free daily limit: 50 a day, 1,000 with at least 10 USD of credits bought) exist.
  The own endpoint (an OpenAI-compatible base URL) is an Offline batch line.
- **Rules in force:** [ADR-0001](../architecture/adr/0001-flutter-app-without-backend.md) (no own backend; its
  consequence "OpenRouter onboarding is a hurdle … acceptable for the private beta (Q9)" no longer holds since the
  owner's change of Q9 on 2026-12-20; "a backend … can be added later behind `ai_access`"); CLAUDE.md hard rules
  (kids' privacy, `data_collection: deny`, only `ai_access` sends data off the device, no analytics, no accounts, no
  secrets in code, F-Droid without Google Play Services, AGPL with CLA and dual licence); FIRST_DRAFT.md Q3 (free +
  paid hosted tier later, maybe dual licence), 7.1 (AI-only backend that stores nothing), 7.2 (credits, subscription,
  one-time Pro; F-Droid/AGPL build stays free with an own key), and "Free and local models" (the demo's conflicts,
  now this spike's questions).
- **Measured costs** (the spike re-reads them and cites the rows): [ai-scan](../evaluations/ai-scan.md) (default
  `meta/muse-ember-1.1` at `minimal`: about 0.0008 USD per drawing, about 0.0003 USD per figure for its parts),
  [story-generation](../evaluations/story-generation.md) (one story 0.0008–0.029 USD by model, the default about
  0.0011 USD; a change round about as much as the story), [background-clean-up](../evaluations/background-clean-up.md)
  (an AI clean-up about 0.03–0.06 USD per image, GPT Image 2.6 flare or Nano Banana 3), and `free-models.md` (free
  models that pass, their limits).

The candidate architectures the spike compares (research subjects; nothing is built):

```mermaid
flowchart LR
  app["App: ai_access (consent, deny, limits)"]
  or["OpenRouter"]
  app -- "today: family's own key (OAuth PKCE or pasted)" --> or
  svc["candidate: minimal service (provisions per-install keys, verifies purchases, stores no drawings)"]
  app -- "install proof, store receipt" --> svc
  svc -- "provisioning API: create key, set credit limit" --> or
  app -- "candidate: drawings and text with a per-install key, deny" --> or
  stores["App Store, Google Play"] -- "receipt check, refunds" --> svc
  proxy["candidate: full proxy (sees drawings)"]
  app -.->|candidate| proxy
  proxy -.-> or
  proxy -.-> gpu["candidate: own hosted model"]
  other["candidate: other providers' free tiers via own endpoint"]
  app -.-> other
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Method | Desk research in official sources: provider docs, terms of service, privacy policies, pricing pages, store guidelines and developer docs, F-Droid's inclusion policy; each fact cited with URL and the date read, marked *verified* or *unverified*. Read with WebFetch/WebSearch, public pages only. Plus OpenRouter's public, unauthenticated `GET /api/v1/models` for prices and free slugs if `free-models.md` lacks a number. No sign-up, no login, no key (not even the owner's eval key), no request to a model, no message to a vendor (questions go to the owner's list) | 0 USD and no accounts (the coordinator); terms change, so dates matter | coordinator |
| 2. Start and inputs | Starts after `free-models.md` is merged and uses its passing models, rate limits and requirement check. If the owner asks for it earlier, the free-model cells use ai-scan.md's free-tier facts and are marked *provisional* | The free option's capacity depends on which free models pass | coordinator |
| 3. Usage profiles and the story unit | **One story** = one new drawing scanned (1 scan + parts for 3 figures), 1 story written, 1 change round; about 6 requests plus repairs; costed with and without one AI background clean-up. **Profiles per family and month:** light 2 stories, typical 8, heavy 30. Costs per story from the evaluations' default models (and the cheapest passing alternative), each cell citing its row; the spike may refine the unit (e.g. two drawings per story) with a recorded reason | Comparable numbers across options; the background clean-up dominates the cost (about 10× the rest) and is optional | spike |
| 4. Options compared | **A** today: the family's own OpenRouter account (OAuth PKCE, one tap for families who have one; the baseline). **B** free through app accounts: B1 one shared key in the app (listed to show why it is out: a secret in code, extractable), B2 per-install keys provisioned under the project's account, limited to free models (if a key can be limited so), B3 several project accounts to multiply free limits (only if OpenRouter's terms allow it; if not, said plainly). **C** a small project-funded starter credit on a paid model through per-install keys (e.g. N stories), vs free models. **D** paid through per-install keys: a minimal service raises the install's key limit after a verified purchase (credits or a monthly quota); drawings go straight from the app to OpenRouter. **E** a full proxy (the project's server forwards every request) through OpenRouter or a cheaper route. **F** an own hosted, specialised model behind a proxy. **G** other providers' free tiers (Groq, Gemini API, Cloudflare Workers AI) through the own endpoint. Each with its F-Droid variant. Combinations (e.g. B2 + D) are allowed as the recommendation | The owner's two ways, the key-handling choices behind them, and the existing baseline | owner, coordinator |
| 5. OpenRouter questions | Free models: limits per account vs per key (requests per minute, 50 or 1,000 a day, upstream limits from `free-models.md`), how many families one account serves at each profile; terms: several accounts to multiply limits, reselling or passing access on to end users, use in an app for families or children, minimum age, liability; **provisioning API**: does it exist as documented, create/list/update/delete keys, a credit limit per key and its reset (monthly?), limiting a key to models (or free models only), whether `data_collection: deny` and `require_parameters` apply per request on such keys as today, rate limits on the provisioning API; fees on buying credits, BYOK fees, enterprise or volume terms (public information only), invoicing; a DPA and OpenRouter's role (processor or independent controller) and where providers sit (EU?); OAuth PKCE as the "one tap with an existing account" path (already built, ADR-0016) | The owner's option 1 and "via openrouter (ideally some better more cost efficient plan)" | owner |
| 6. Other providers' free tiers | Groq, Gemini API, Cloudflare Workers AI: free limits, vision support, OpenAI-compatible base URL, training on inputs, retention, zero-retention options, EU and child-directed-use terms (Gemini's free quota is privacy-safe only in the EU, Switzerland and the UK per TASKS.md: verify); what a provider must guarantee in place of `data_collection: deny`. Terms only; no requests (the measurement stays the Offline batch's research line) | Option G and the owner's "free" goal | TASKS.md, Offline batch |
| 7. Key handling and abuse without user accounts | Per-install identity: a random install id plus a per-install key and limit; proof that the request comes from the real app: Apple App Attest (iOS) and Play Integrity (needs Google Play Services: only in the Play build, never in the F-Droid build, CLAUDE.md); what an attacker can do with an extracted per-install key (spend its limit, use free models within the account limit) and how limits bound it; reinstall abuse; whether IP-based limits are personal data under GDPR; the minimal service vs full proxy for privacy (does the service ever see drawings, prompts or stories: it must not, by design); what the F-Droid build keeps (own key, own endpoint; a free starter only if the risk without attestation is bounded) | The minimal-service design keeps the hard rule "drawings go only to the AI provider"; abuse is the main risk of any free tier | coordinator |
| 8. The paid way | Credits in the app vs a subscription with a monthly credit quota; App Store Review Guidelines (3.1.1 in-app purchase for digital goods, consumables vs auto-renewing subscriptions, 1.3 Kids Category: parental gate before purchases and links out, no third-party analytics or ads, 5.1.4) and Google Play policies (Payments, Families policy, Play Billing); fees 15/30 % and the small business programs (Apple Small Business Program, Play's 15 % on the first 1 M USD and for subscriptions); EU or US rules on outside payment links where they matter; receipt verification (App Store Server API and Server Notifications v2; Google Play Developer API and Real-time developer notifications, which run through Google Cloud Pub/Sub on the server side) and refunds (credit claw-back); a **price model**: cost per story (Decision 3) + store fee + OpenRouter fee + payment of the service and a margin, with example packs and a monthly plan at the three profiles; cheaper routes than OpenRouter pay-as-you-go (its fee, volume terms, direct provider contracts) as research only | The owner's option 2 and its wish for a cheaper plan | owner |
| 9. Own hosted model | Rough monthly cost of fixed GPU vs serverless GPU from public price pages; which open-weight models could do scan and stories (vision quality from ai-scan.md: the paid `google/gemma-4-31b-it` scored 13/18 actors; plus `free-models.md`), licence of weights; operations (uptime, updates, security, on-call for a solo owner); privacy (drawings on the project's server: DPA, kids' data law, location); the break-even against OpenRouter at the profiles and family counts (10, 100, 1,000 families) | The owner's "or host our own specialized model"; 7.1's question, sized for the beta | owner, FIRST_DRAFT 7.1 |
| 10. Rules, law and business | ADR-0001 exception (a minimal service: key provisioning and purchase verification, stores no drawings, prompts or stories; what it does store: install id, key id, credit balance, receipts); anonymous install identity vs "no accounts"; what changes in `ai_access` (a provider "Kritzel AI" next to "own OpenRouter key" and "own endpoint"; the consent names the project and OpenRouter; the cost gate and credit display; the module stays the only one that talks to the network); GDPR roles (the project as controller for the service's data and, under options E/F, for the drawings), Art. 8 GDPR and COPPA (the parent is the user; what the parent gate and consent must say), the privacy policy's new points, the stores' data-safety and privacy-label answers; the owner's steps: business entity (sole trader or company), tax (stores as merchant of record for VAT on in-app sales), Apple Developer and Google Play developer accounts (organisation accounts need a D-U-N-S number), the service's hosting account; F-Droid (anti-features such as NonFreeNet, a build without purchases) and AGPL (the service's source public under AGPL in this repository or its own; secrets only in the service's configuration) with the CLA and dual licence; whether the hosted tier fits Q3 | The owner decides every one of these; the report lists them with a recommendation each | coordinator, CLAUDE.md |
| 11. Options table columns | Per option and F-Droid variant: the family's steps (taps, sign-ups), privacy (who sees drawings; does deny hold; what is stored where), cost to the project per family and month at the three profiles (with and without the clean-up), fixed monthly cost, effort (rough size in plans, what the service needs), risks (abuse, terms, leaks, a free model disappearing, vendor dependence), store fit, F-Droid fit, hard-rule changes needed | The owner compares at a glance | coordinator |
| 12. Recommendation and draft ADR | One recommended architecture (a combination is fine) with its diagram (lasting in the evaluation), the owner's decisions it needs (each with a recommendation, the alternative and what it changes), and a draft ADR in the evaluation, status *proposed* (title, context, options, decision, consequences: ADR-0001's exception, `ai_access`'s new provider, the hard-rule changes it asks for), numbered only when the owner accepts it (other running plans may take the next numbers). Checked with `isaqb-software-architect` in planning mode (it writes nothing); its findings and questions are added to the report | ADRs are the project's record of structure and privacy mechanics; the owner accepts, not the spike | CLAUDE.md, memory |
| 13. Follow-up plan lines | The implementation batch before the beta as proposed lines in the report (e.g. the service, the `ai_access` provider, purchases, privacy-policy and store answers, abuse limits, the owner's account and business steps as owner lines), each with its owner decision as prerequisite. `TASKS.md` keeps the placeholder line until the owner decides; then the lines move there | No plan before the owner's decisions (they touch money, accounts and hard rules) | coordinator |

## Tasks
### T1 — Inputs
- Decisions 2, 3. Read `free-models.md`, ai-scan.md, story-generation.md, background-clean-up.md; build the story unit
  and the cost per story (defaults, cheapest passing alternative, free) and the three profiles' monthly cost per
  family, each cell citing its source row.
- Check: the inputs table in the execution notes; every number with its source.

### T2 — OpenRouter
- Decision 5. Its docs (free models and limits, provisioning API keys, OAuth PKCE, provider routing and data
  policies, pricing and fees), terms of service and privacy policy, any DPA page.
- Check: every question of Decision 5 answered with a source or listed as a vendor question.

### T3 — Other providers' free tiers
- Decision 6. Groq, Gemini API, Cloudflare Workers AI: pricing and limits pages, terms, data-use and retention policies.
- Check: a row per provider in the report's provider table.

### T4 — Key handling, abuse protection and F-Droid
- Decision 7. Apple App Attest and DeviceCheck docs, Play Integrity API docs, F-Droid inclusion policy and
  anti-features; the threat list (extracted key, reinstall, scripted calls) with each option's bound.
- Check: the threat table with each option's exposure in USD per incident.

### T5 — The paid way and the price model
- Decision 8. App Store Review Guidelines, Apple Small Business Program, App Store Server API and Notifications;
  Google Play Payments and Families policies, service fees, Play Developer API and RTDN; the price model at the three
  profiles.
- Check: the price model table (cost, fees, margin, price) and the store rules list with sources.

### T6 — Own hosted model
- Decision 9. Public GPU price pages (fixed and serverless), weights' licences, the quality evidence from the
  evaluations; break-even at 10, 100 and 1,000 families.
- Check: the hosting table and the break-even statement.

### T7 — Rules, law and business
- Decision 10. GDPR (Art. 8, roles), COPPA, the stores' privacy forms, the owner's business, tax and account steps,
  F-Droid, AGPL and Q3.
- Check: the consequences list, each with "rule change needed: yes/no" and the owner decision it needs.

### T8 — Report
- Decisions 4, 11, 12, 13. `docs/evaluations/easy-ai-access.md` (type Evaluation; sections: in short, inputs,
  findings per area, options table, recommended architecture with diagram, owner decisions, draft ADR, vendor
  questions, plan lines, sources); `isaqb-software-architect` in planning mode on the draft ADR and the
  recommendation, its findings added; `docs/evaluations/index.md`; this plan's line in `TASKS.md` ticked with the
  result, the subsumed demo exploration line ticked with it, the placeholder line "Easy AI access (implementation
  batch, from the spike)" linked to the report's plan lines; `docs/log.md`.
- Check: the OKF validator (known warnings only); every link resolves.

### T9 — Delivery
- Before each remote write the intent in the execution notes, afterwards the result. A docs-only PR with a
  `pr-summary` description (head-SHA links; Conventional Commits, no Co-Authored-By or session lines, no "Generated
  with Claude Code" line); `/code-review` at medium effort on the branch, confirmed findings fixed; CI green (the
  docs-only path skips the device jobs); merge with a merge commit; the `Done` line on this plan before merging;
  remove the worktree.

## Verification
- Local gates (in the worktree): the OKF validator
  (`/Users/patric.sherif/private/development/kritzel-theater/.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`
  from the worktree root: the known warnings only), `python3 scripts/check_boundaries.py` (0), `python3
  scripts/check_spdx.py` (0). No Dart code changes, so `flutter test` and `flutter analyze` are not needed; CI's
  `checks` and `platform` jobs must pass.
- The spike's evidence: every fact with URL and date; the options table complete (Decision 11); the cost cells traced
  to the evaluation rows; the draft ADR's isaqb check recorded; 0 USD, no account, no key used.
- Owner acceptance (deferred): the owner's decisions listed in the report; the draft ADR accepted, changed or
  rejected; then the implementation batch is planned.

## Authority
Edits: `docs/evaluations/easy-ai-access.md` (new; a folder `docs/evaluations/easy-ai-access/` only for a copied
source excerpt if a page is likely to change), `docs/evaluations/index.md`, `TASKS.md`, `docs/log.md`, this plan's
execution notes. Remote reads: public web pages (WebFetch/WebSearch) and OpenRouter's unauthenticated
`GET /api/v1/models`. No model request, no key, no login, no sign-up, no purchase, no message to a vendor or store.
VCS writes: its own branch and docs-only PR, merged once green. Stops and asks only for: anything that would need an
account, a login, a key or money; a source that can only be read after signing in (listed as a vendor question
instead). Blocking questions: none.

## Review
Revision 1 — self-review. Planning decisions with their reasons: research and design only with dated official
sources (the owner decides money, accounts and rule changes; terms change); it starts after the free scan model spike
reports (the free option's capacity depends on its passing models); usage profiles 2/8/30 stories a month with a
story unit of about six requests (comparable per-family costs; the background clean-up costed separately because it
dominates); per-install keys through OpenRouter's provisioning API behind a minimal service compared against a full
proxy (the only shape seen so far in which the project's server never sees drawings); a shared key in the app listed
only to show why it is out (a secret in code); the draft ADR kept in the evaluation and unnumbered until accepted
(other running plans may take the next numbers); the demo exploration subsumed (its free model through a project
account is option B, and its conflicts are this spike's questions, so researching them twice would waste a session).

Approved by the owner 2026-12-20 (revision 1; the owner asked for this spike): "Very important we need a user friedly
way for making everything work at the beta. Most people won't create a new openrouter account if they don't know open
router. We need a solution to offer them the full functionality anyway. 1. Free model through one or more app
accounts (if possible) 2. paid solution: users buy credits or subscribe and get a fixed number of credits, and we use
our own ai solution to provide answers, either via openrouter (ideally some better more cost efficient plan) or host
our own specialized model. If the monetizing spike is after the beta we need a smaller spike with that focus before
the beta so that people can even use the story generation."

## Execution notes (nonbinding)
- 2026-12-20: started in worktree `../kritzel-theater-access`, branch `feat/easy-ai-access-spike` from `origin/main`
  223e2c2 (baseline a19cc60; newer commits add the inputs this plan waits for: `free-models.md`, PR #148). Clean tree
  before the first edit. The coordinator's launch: implement, push and open the PR, **do not merge** (narrower than
  T9's "merge once green"; the merge and the worktree removal stay with the coordinator).
- T1 done: story unit = 1 scan (Muse Ember 1.1 @minimal 0.0008, ai-scan.md confirmation run) + parts for 3 figures
  (0.0003 each, ai-scan.md "parts-cutout") + 1 story (0.0011, story-generation.md flow c) + 1 change round (0.0011)
  = 0.0040 USD (Haiku 5.5 path 0.0071); +25 % for retries and repairs; AI clean-up 0.033–0.059 per image
  (background-clean-up.md). Profiles 2/8/30 stories a month. Free: none passes (free-models.md).
- T2 done: OpenRouter limits page, management API keys, guardrails (model and provider allowlists, budgets, ZDR,
  data regions, per key), FAQ (5.5 % card fee, no markup, no volume discount), pricing (Business 8 %, EU in-region
  routing), terms of 2026-08-31 (18+, 7.3 multiple accounts, 7.4 reselling API access, 5.2 flow-down), DPA
  (processor), OAuth PKCE, ZDR (CSAM screening from 2026-10-27). All read 2026-12-20.
- T3 done: Gemini API terms (no apps likely used by under-18s; EEA paid only), Groq services agreement and vision
  and limits pages, Cloudflare Workers AI pricing and data usage, Cloudflare terms.
- T4 done: App Attest (keys don't survive reinstall), DeviceCheck bits, Play Integrity (10,000 a day, device recall
  across reinstall, Play only), F-Droid anti-features and inclusion policy.
- T5 done: App Review Guidelines 1.3, 3.1.1 (credits may not expire), 3.1.2, 5.1.2(i), 5.1.4; Apple Small Business
  Program; Play service fees (new structure in EEA/UK/US since 2026-06-30, table flattened: marked so); Play Billing
  setup (Developer API, RTDN through Pub/Sub); App Store Server Notifications V2; TestFlight runs IAP in the sandbox.
- T6 done: Hetzner GPU servers (from 214 EUR a month), RunPod serverless and pods; Gemma 4 under Apache-2.0
  (secondary reports); break-even far beyond 1,000 families.
- T7 done: COPPA amendments (effective 2025-06-23, compliance 2026-04-22), DSA trader status on the App Store; GDPR
  Art. 8 and IP addresses from general knowledge, marked unverified, for the lawyer.
- T8 report written: `docs/evaluations/easy-ai-access.md`; isaqb check (planning mode) done inline, findings I1–I8 in the report.
- T8 done: index, TASKS.md (spike and the demo exploration ticked, the batch placeholder linked to the plan lines), log; OKF validator conformant (2 known warnings), boundaries 0, SPDX 0. No code changed, so no /code-review (coordinator: only if code changed).
- T9: intent: push `feat/easy-ai-access-spike` to origin (github.com/AlSherif/kritzel-theater) and open a docs-only PR to `main`; no merge (coordinator).
- T9: pushed `feat/easy-ai-access-spike` at 721de47; PR #150 (https://github.com/AlSherif/kritzel-theater/pull/150) opened; runs CI 50679226293, Platform 50679226307, CLA 50679226461 (success). Not merged (coordinator). This note is committed locally only, not pushed (no notes-only push on the PR head).
- Done: PR #150 merged as b88a8ba on 2026-12-20; the report is `docs/evaluations/easy-ai-access.md`; the owner's answers to its twelve questions are open and go into the implementation batch's planning. Not to be resumed.
