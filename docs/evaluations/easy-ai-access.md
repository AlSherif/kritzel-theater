---
type: Evaluation
title: "Easy AI access for the beta: free accounts, per-install keys, the paid way and own hosting"
description: "The easy AI access spike (plan easy-ai-access-spike, alongside the batch 'Story writing', 2026-12-20, 0 USD, no accounts, desk research in public sources only). How a family scans and gets stories at the beta without knowing OpenRouter. Inputs: one story (a scan, parts for three figures, a story, a change round) costs about 0.005 USD with the default models, an AI background clean-up about ten times as much; no free model passes (free-models.md). Findings: OpenRouter's free limits are global and shared, extra accounts don't raise them and its terms forbid them (7.3); its management API creates keys with a credit limit and a daily, weekly or monthly reset, and guardrails bind a key to listed models and providers with a budget; its terms require users to be 18+ and forbid reselling API access (7.4), which makes per-install keys a vendor question; Gemini API terms rule out apps likely used by under-18s; Groq allows end users with the customer responsible; App Attest and Play Integrity bound abuse in the store builds only; Apple's credits may not expire, the Kids Category bars sending device data to third parties; TestFlight runs purchases in the sandbox, so the beta is project-funded; own hosting pays off only far beyond 1,000 families. Recommended: keep the family's own key and add a provider 'Kritzel AI', per-install OpenRouter keys created and topped up by a minimal key service that never sees drawings (an ADR-0001 exception), with a project-funded beta allowance behind invite codes and store purchases built for the public release; F-Droid keeps the own key and the own endpoint. Twelve owner decisions, a draft ADR (proposed), vendor questions and the plan lines for the implementation batch."
tags: [evaluation, ai-access, openrouter, monetisation, hosting, privacy, beta, research, adr-draft, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T23:00:00Z }
---

# Easy AI access for the beta: free accounts, per-install keys, the paid way and own hosting
Status: researched 2026-12-20 with plan [easy-ai-access-spike](../plans/m4-single-easy-ai-access-spike.md), 0 USD, no
account, no key, no login, no request to a model, no message to a vendor. Every fact below names its source and is
marked *verified* (read in the official source on 2026-12-20) or *unverified* (memory, a third party, a flattened
table, or not readable without a login). Nothing here is legal or tax advice: the points a lawyer or a tax adviser must
check are listed as such. The owner decides everything in "The owner's decisions". The follow-up research on the
vendor questions, the Kids Category and the German business rules: [easy AI access: rules](easy-ai-access-rules.md)
(2026-12-21).

## In short
- **A free model can't carry the beta.** No free model passes for the scan or the parts ([free models](free-models.md)),
  OpenRouter's free limits are global per account and shared by every family behind it, extra accounts don't raise them
  and are forbidden by its terms. Free stays a later extra (the 0 USD recheck before the beta).
- **The cheap part is the AI; the hard part is the key.** One story costs about **0.005 USD** with the default models
  (about 0.06 USD with one AI background clean-up), so a typical family (8 stories a month) costs about **0.04 USD**
  a month (0.46 USD with an AI clean-up in every story). The real question is how a family gets a key without an
  account, and without a key in the app.
- **Recommended: "Kritzel AI" through per-install keys.** A minimal key service (an exception to ADR-0001) registers an
  install, creates a per-install OpenRouter key under the project's account with OpenRouter's management API, bound by
  a guardrail to the app's models and providers and to a small limit, and raises the limit after a verified store
  purchase. Drawings go straight from the app to OpenRouter with `data_collection: deny`; the service never sees them.
  The family's own key (OAuth PKCE or pasted) and the own endpoint stay.
- **The beta is project-funded:** TestFlight runs every in-app purchase in Apple's sandbox, so beta families can't pay
  anyway. An invite code per beta family gives that install a monthly allowance; 20 families cost about 3–15 USD a
  month. Purchases are built and tested in the sandbox and go live with the public release.
- **Two vendor answers come first:** OpenRouter's terms forbid "reselling API access to Models" (7.4) and require users
  to be 18 or older (2); whether per-install keys for families' installs are allowed is a question for OpenRouter
  before anything is built. If the answer is no, the fallback is a stateless relay, which sees the drawings in transit
  (a privacy rule change, the owner's decision then).

## Inputs
### The story unit and its cost
One **story** = one new drawing scanned (one scan request), parts for three figures (three parts requests), one story
written, one change round: about 6 requests (Decision 3). Costs from the evaluations' measured rows:

| Step | Default model | USD | Source row | Fallback model | USD | Source row |
|---|---|---|---|---|---|---|
| Scan of one drawing | `meta/muse-ember-1.1` @minimal | 0.0008 | [AI scan](ai-scan.md), "Owner's decision and the confirmation run", first row | `anthropic/claude-haiku-5.5` @medium | 0.0016 | same table, third row |
| Parts, 3 figures | Muse Ember 1.1 @minimal | 0.0010 | [AI scan](ai-scan.md), parts on the cut-outs: 0.0054 USD for 17 figures (0.0003 each) | Haiku 5.5 @medium | 0.0021 | same section: 0.0007 a figure |
| Story (flow c) | Muse Ember 1.1 @low | 0.0011 | [Story generation](story-generation.md), "Flow c", first row | Haiku 5.5 @low | 0.0017 | same table |
| Change round | Muse Ember 1.1 @low | 0.0011 | [Story generation](story-generation.md), "Change round" | Haiku 5.5 @low | 0.0017 | same table |
| **Sum** | | **0.0040** | | | **0.0071** | |
| + 25 % for retries and repair rounds *(judgement: flow c was valid at once 18/19, the writer allows three sends)* | | **0.0050** | | | **0.0089** | |
| AI background clean-up, one image (optional) | GPT Image 2.6 flare | 0.033–0.059 | [Background clean-up](background-clean-up.md), cost table | + Nano Banana 3 when the guard flags | +0.037–0.040 | same |

So a story costs **0.0050 USD** (fallback models 0.0089), and **about 0.055 USD with one AI clean-up** (typical 0.05,
worst case with the fallback image model about 0.10). The clean-up is about ten times the rest and optional (the
local fill, LaMa, is decided as the default for every cut figure; [inpainting models](inpainting-models.md)).
OpenRouter adds **5.5 %** on card purchases of credits (below), so per story the project pays **0.0053 USD**
(fallback 0.0094) or **0.058 USD** with one clean-up.

**Free models:** none passes for the scan or the parts; GLM 5.3 `:free` is borderline for the writer (128–203 s,
often busy upstream) ([free models](free-models.md), "Which models pass").

### Usage profiles (per family and month)
| Profile | Stories | Without clean-up | With one clean-up per story | Source |
|---|---|---|---|---|
| light | 2 | 0.011 USD | 0.12 USD | 2 × the per-story cost above |
| typical | 8 | 0.042 USD | 0.46 USD | 8 × |
| heavy | 30 | 0.16 USD | 1.74 USD | 30 × |

With the fallback models: light 0.019, typical 0.075, heavy 0.28 USD without the clean-up. For 10, 100 and 1,000
typical families: 0.42, 4.2 and 42 USD a month without the clean-up, 4.6, 46 and 464 USD with one per story.

### Constraints that came after the plan
- **The owner's answers on free models (2026-12-20):** free models as a preferred choice are postponed until a free
  model passes the 0 USD recheck before the beta; review D3 and the "free model busy" message move into the easy AI
  access batch; a parent-gated setting shows unmeasured free models with a warning (FIRST_DRAFT.md, "Free and local
  models").
- **Review D3 and D4** ([review](architecture-review-story-writing.md)): the provider behind a port inside `ai_access`,
  the output mode and one repair in the gateway; one delivery path for downloads.
- **ADR-0026 "Robustness and extensibility"** (planned in One-tap plan 1, Decision 11): open, definition-driven,
  extensible by default; "AI access through custom formats" is on the extensibility spike's list.
- **The audience is widened** to 0–12 as the core and older (FIRST_DRAFT.md, "UI design, round 2"): a mixed-audience
  app in the stores' terms, which matters for the stores' kids rules below.

## Findings
### OpenRouter (Decision 5)
| # | Question | Answer | Source, status |
|---|---|---|---|
| O1 | Free limits | 20 requests a minute; 50 a day with less than 10 USD of credits bought, 1,000 a day with at least 10 USD | [limits](https://openrouter.ai/docs/api-reference/limits), *verified* |
| O2 | Per account or per key | "Making additional accounts or API keys will not affect your rate limits, as we govern capacity globally." So all families behind one account share them | same, *verified* |
| O3 | Upstream limits | the free providers' own 429s ("temporarily rate-limited upstream") were the real limit on 2026-12-20: 210 of them, Google AI Studio refused every Gemma image probe for 17 hours | [free models](free-models.md), "Rate limits met" |
| O4 | Families per account (free) | in theory 1,000 a day ÷ 6 requests a story ≈ 166 stories a day ≈ 600 typical families a month; in practice upstream-limited to "none for the scan" | computed from O1, O3 |
| O5 | Several accounts to multiply limits | forbidden: terms 7, item 3, "create multiple accounts as a single user, for purposes of bypassing or circumventing use limits"; and pointless (O2) | [terms](https://openrouter.ai/terms) (last updated 2026-08-31), *verified* |
| O6 | Passing access on to end users | 5.1 covers customers "to the extent you incorporate the Service into your own products and services"; 5.2 makes you flow the terms and the model terms down to them and answer for them; 7.4 forbids access "for purposes of reselling API access to Models or otherwise developing a competing service"; 7.14 forbids selling or transferring "the access granted under these Terms"; 4.4 credits are non-transferable | same, *verified*; whether a per-install key bound to the app's models is "reselling API access": **vendor question V1** |
| O7 | Minimum age, children | 2: "You must be at least 18 years of age to use the Service"; no clause on child-directed products | same, *verified*; the app's user is the parent; whether a family app whose children watch counts: **V2** |
| O8 | Management (provisioning) API | management keys (they can't call models) create, list, get, update and delete API keys: `POST/GET /api/v1/keys`, `GET/PATCH/DELETE /api/v1/keys/{hash}`; per key `name`, `limit` (USD), `limit_reset` (daily, weekly, monthly; resets at midnight UTC), `include_byok_in_limit`, `disabled`; use case named: "Automatically create unique API keys for each customer instance" | [management API keys](https://openrouter.ai/docs/features/provisioning-api-keys), *verified* |
| O9 | Limit a key to models | through **guardrails**, assignable to keys (one per key, also by API: `POST /api/v1/guardrails/{id}/assignments/keys`): model allowlist, provider allowlist, budget with a daily, weekly or monthly reset, ZDR per model group, data regions, prompt-injection and PII filters | [guardrails](https://openrouter.ai/docs/guides/features/guardrails), *verified*; whether the allowlist takes `:free` slugs only: not stated (**V3**) |
| O10 | Rate limit of the management API | 10,000 key-management requests a day per account or organization by default, reset 00:00 UTC | [limits](https://openrouter.ai/docs/api-reference/limits), *verified* |
| O11 | Deny on such keys | `provider.data_collection` and `require_parameters` are request fields, so they apply with any key, as today; per request `provider.zdr: true` routes only to zero-retention endpoints; account-wide privacy settings and guardrails can enforce ZDR | [ZDR](https://openrouter.ai/docs/guides/features/zdr), *verified* (no statement relating `data_collection` and ZDR) |
| O12 | OpenRouter's own retention | prompts and completions not logged by default; from 2026-10-27 every request, ZDR included, is screened for CSAM and flagged content may be kept for review | [FAQ](https://openrouter.ai/docs/faq), [ZDR](https://openrouter.ai/docs/guides/features/zdr), *verified* |
| O13 | Fees | card purchases 5.5 % (at least 0.80 USD), crypto 5 %; Business plan 8 % with EU and US in-region routing; inference at the provider's list price ("no markup"), no volume discounts; BYOK free up to 25,000 USD a month, then 5 %; Enterprise: discounted platform fees, inference not discounted, invoicing | [FAQ](https://openrouter.ai/docs/faq), [pricing](https://openrouter.ai/pricing), *verified* |
| O14 | Credits | may expire after one year; refunds of unused credits only within 24 hours; platform fees not refundable | [FAQ](https://openrouter.ai/docs/faq), *verified* |
| O15 | DPA and roles | the customer is the controller, OpenRouter the processor; the DPA applies to organisations and commercial use and is part of the terms (10.2); a signed copy on the Business plan on request | [terms](https://openrouter.ai/terms) 10.2, [pricing](https://openrouter.ai/pricing), *verified*; the DPA PDF and the sub-processor list read only through a search result, *unverified* |
| O16 | EU processing | `eu.openrouter.ai` routes only to endpoints in the EU/EEA, the UK and Switzerland, fails closed, Business and Enterprise plans only; account records stay outside the region | [in-region routing](https://openrouter.ai/docs/guides/features/in-region-routing), via search, *unverified* |
| O17 | OAuth PKCE | the user signs in to OpenRouter and authorizes the app; "billed to their own OpenRouter credits"; `limit`, `key_label`, `expiration`, `state`, workspace parameters; already built (ADR-0016) | [OAuth](https://openrouter.ai/docs/guides/overview/auth/oauth), *verified* |
| O18 | A cheaper plan than pay-as-you-go | none for inference: every plan pays list price. Cheaper only by avoiding the 5.5 % (BYOK with the providers' own accounts, free up to 25,000 USD a month) or by Enterprise platform-fee discounts; both need accounts or contracts | O13 |

### Other providers' free tiers (Decision 6)
| Provider | Free limits | Vision | OpenAI-compatible | Training, retention | Children, end users | Verdict |
|---|---|---|---|---|---|---|
| **Gemini API** (Google AI Studio) | not read (terms ruled it out first) | yes | yes | unpaid services: used to improve products, human review; paid: not used, logged for abuse detection | 18+; **no use in API clients "directed towards or is likely to be accessed by individuals under the age of 18"**; in the EEA, Switzerland and the UK only paid services may be offered | **out** for this app, free or paid. [Terms](https://aistudio.google.com/docs/terms) (effective 2026-03-23), *verified* |
| **Groq** | per organization, not per key; text models 10 a minute, 100 a day (table plan not shown) | `qwen/qwen3.8-27b` (JSON mode with images), `meta-models/muse-spark-open` (limited preview) | yes | not used for training (4.2); kept only as needed, zero retention can be switched on | 18+ and "not for consumer use" (2); end users through Customer Applications allowed (3.1); apps likely used by minors allowed with the customer solely responsible for the law (6.3); "may not resell or lease access to its Account" | possible only through a project proxy (the key can't sit in the app), vision unmeasured, 100 a day is too small. [Agreement](https://console.groq.com/docs/legal/services-agreement) (2026-06-22), [limits](https://console.groq.com/docs/rate-limits), [vision](https://console.groq.com/docs/vision), *verified* |
| **Cloudflare Workers AI** | 10,000 Neurons a day (free and paid plans), then 0.011 USD per 1,000 | Llama 3.2 11B vision; Gemma 4 26B listed (9,091 / 27,273 Neurons per M tokens in/out) | yes (Workers AI) | "does not use Customer Content … to train AI models", inputs not kept after the request | no age clause in the terms; end users' content is the customer's responsibility | a story with Gemma 4 26B ≈ 500 Neurons *(judgement from token sizes)*, so about 19 stories a day free for everyone; quality unmeasured (the paid Gemma 4 31B scored 13/18 actors); only behind a project proxy. [Pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/), [data usage](https://developers.cloudflare.com/workers-ai/platform/data-usage/), [terms](https://www.cloudflare.com/terms/), *verified* |

**What a provider must guarantee in place of `data_collection: deny`:** no training on inputs or outputs, no retention
beyond the request (zero retention, or an abuse-only retention named in a DPA), a DPA with the project as controller,
terms that allow a family app used by children with the customer responsible, and a region the privacy policy can name.
Groq and Cloudflare meet the first three on paper; Gemini fails the fourth. The measurement on the photos stays the
Offline batch's research line (`TASKS.md`).

**A related risk for today's path too:** OpenRouter's 5.2 flows each model's terms down. Gemma's free endpoint runs on
Google AI Studio, whose terms bar apps likely used by under-18s; the Nano Banana image model is Google's too. Which
providers serve the app's models, and under which terms, is **V2** and a guardrail's provider allowlist can exclude
any that don't fit.

### Key handling and abuse without user accounts (Decision 7)
- **Install identity:** a random install id made on first start, plus in the store builds an attestation: **App Attest**
  certifies through Apple that a key "belongs to a valid instance of your app"; the server checks a challenge of at
  least 16 bytes, keeps the key id and may require an assertion on each request; not every device supports it (fall
  back gracefully); keys "don't survive app reinstallation, device migration, or restoration" ([App
  Attest](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity), *verified*).
  **DeviceCheck** keeps two bits per device on Apple's servers ([per-device
  data](https://developer.apple.com/documentation/devicecheck/accessing-and-modifying-per-device-data), *verified*;
  that they survive a reinstall: *unverified*). **Play Integrity** tells whether the app is the unmodified Play binary on
  a certified device; 10,000 requests a day across all installs by default; **device recall** keeps three values per
  device "even after your app is reinstalled or the device is reset"; it needs Google Play on the device ([Play
  Integrity](https://developer.android.com/google/play/integrity/overview), *verified*).
- **F-Droid:** Google Play Services and similar proprietary libraries are "strictly forbidden in all applications",
  and an app must build without them; anti-features (e.g. **NonFreeNet**: "apps that promote or depend entirely on a
  proprietary network service") label rather than exclude ([inclusion
  policy](https://f-droid.org/docs/Inclusion_Policy/), [anti-features](https://f-droid.org/docs/Anti-Features/),
  *verified*). So the F-Droid build has no Play Integrity and no Play Billing.
- **IP addresses:** a dynamic IP address is personal data where the operator can identify the person with legal means
  (CJEU C-582/14, Breyer, 2016; *unverified*, for the lawyer). The service keeps no IP addresses beyond a short
  in-memory rate limit.

| Threat | A own key | B1 shared key in app | B2 per-install free-only keys | C starter credit (per-install key) | D paid (per-install key) | E full proxy | F own model | G other free tier via proxy |
|---|---|---|---|---|---|---|---|---|
| Key extracted from the app or device | the family's own limit (5 USD suggested at login) | **the whole account balance** and the shared free quota | the account's shared free quota (no money) | the key's remaining starter (e.g. 0.05 USD), only the guardrail's models | the family's own remaining credits; a top-up needs a verified purchase | no key in the app; the proxy endpoint itself must be protected like the service | as E | as E |
| Scripted installs farming starters | – | – | free quota drained for everyone | ≤ starter × installs; bounded by attestation, a daily cap on new starters (e.g. 200 × 0.05 = 10 USD a day) and the prepaid balance | none (no starter) | as C if the proxy gives a starter | as C | free quota drained |
| Reinstall farming | – | – | – | iOS: App Attest keys reset, DeviceCheck bits mark the device; Android Play: device recall | – | as C | as C | – |
| Receipt replay or forgery | – | – | – | – | ledger of transaction ids, signed transactions checked (Apple JWS, Play Developer API): 0 | same | same | – |
| Refund after use | – | – | – | – | the pack's AI cost already spent (≤ 0.47 USD for 50 stories at fallback prices); the limit is lowered on the refund notice | same | same | – |
| Service or management key compromised | – | – | attacker creates keys | **keys up to the account's prepaid balance**: keep it low, no auto top-up | same | **children's drawings in transit**, plus the balance | drawings and the GPU | drawings |
| F-Droid build without attestation | own key only | – | – | no starter (unbounded otherwise) | no purchases (no store billing) | – | – | – |

OpenRouter is **prepaid**: the account's balance is the hard ceiling on any loss; with a negative balance even free
models answer 402 ([limits](https://openrouter.ai/docs/api-reference/limits), *verified*).

### The paid way (Decision 8)
**Store rules** (all *verified* on 2026-12-20 unless marked):
- **Apple 3.1.1:** unlocking features or functionality, "in-game currencies" included, must use in-app purchase;
  "Any credits or in-game currencies purchased via in-app purchase may not expire"; a restore mechanism for restorable
  purchases. **3.1.1(a):** buttons or links to other purchase ways allowed in the US storefront without an entitlement,
  not elsewhere. **3.1.2(a):** subscriptions give ongoing value, last at least seven days and work on all the user's
  devices ([guidelines](https://developer.apple.com/app-store/review/guidelines/)).
- **Apple 1.3 Kids Category:** no links out or purchases "unless reserved for a designated area behind a parental
  gate"; "Kids Category apps may not send personally identifiable information or device information to third parties".
  **5.1.4:** COPPA, GDPR; a parental gate "is generally not the same as securing parental consent". **5.1.2(i):**
  disclose sharing "with third-party AI" and obtain explicit permission. **1.2:** "AI content creation apps" count as
  user-generated content (filtering, reporting, contact information) (same page).
- **Apple Small Business Program:** 15 % commission up to 1 M USD proceeds a year
  ([program](https://developer.apple.com/app-store/small-business-program/)).
- **Google Play fees:** in the remaining markets 15 % on the first 1 M USD (enrolment needed), auto-renewing
  subscriptions 15 %. In the EEA, the UK and the US a new structure applies since 2026-06-30: for the first 1 M USD
  subscriptions "10 % + 5 % billing fee", other purchases "20 % + 5 %" (new installs) or "25 % + 5 %" (existing
  installs) ([service fees](https://support.google.com/googleplay/android-developer/answer/112622); the table came out
  flattened, so the cell mapping is *unverified*: **V6**).
- **Google Play Families:** mixed-audience apps (children and older users) may not send persistent identifiers from
  children or users of unknown age, and use non-approved SDKs only behind a neutral age screen
  ([Families](https://support.google.com/googleplay/android-developer/answer/9893335)).
- **Receipts and refunds:** Apple's App Store Server Notifications V2 go to the service's HTTPS URL
  ([notifications](https://developer.apple.com/documentation/appstoreservernotifications)); Google's Play Developer API
  verifies purchases and refunds, and real-time developer notifications (including voided purchases) come through
  **Google Cloud Pub/Sub** in the developer's own Google Cloud project
  ([Play Billing setup](https://developer.android.com/google/play/billing/getting-ready)). So Play purchases need a
  Google Cloud project, an account the project otherwise avoids.
- **TestFlight:** apps installed from TestFlight always run purchases in the sandbox (no charge)
  ([StoreKit sandbox](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox), via
  search, *verified* in Apple's text). Google's internal testing charges real money except for licence testers
  (*unverified*).

**Price model** (Decision 8): 1 **credit** = one story without the AI clean-up (scan, parts for three figures, story,
change round); an AI clean-up = 12 credits. The project's cost per credit is 0.0053 USD (default models) to 0.0094 USD
(fallback), incl. 25 % repairs and OpenRouter's 5.5 %. Store prices include VAT (19 % in Germany, assumed); 15 % store
fee (Apple Small Business, Google subscriptions); 1 EUR ≈ 1.10 USD *(assumption, not read)*.

| Product | Price (incl. VAT) | Net after VAT and 15 % | Cost if fully used (default / fallback) | Margin | Light / typical / heavy use |
|---|---|---|---|---|---|
| Pack S: 50 credits | 0.99 EUR | 0.71 EUR ≈ 0.78 USD | 0.27 / 0.47 USD | 0.31–0.51 USD | 25 / 6 / under 2 months (no clean-ups) |
| Pack L: 150 credits | 2.49 EUR | 1.78 EUR ≈ 1.96 USD | 0.80 / 1.41 USD | 0.55–1.16 USD | |
| Monthly: 200 credits a month | 2.99 EUR | 2.14 EUR ≈ 2.35 USD | at most 1.06 / 1.88 USD; typical use (8 stories, 2 clean-ups = 32 credits) about 0.15 USD | ≥ 0.47 USD | covers heavy with 14 clean-ups |

The service (about 5 USD a month, below) is paid from the margin once a few dozen packs sell. With Google's 25 % + 5 %
on one-time products (if V6 confirms it) Pack S nets 0.58 EUR, still above its fallback cost. Purchased credits may not
expire (Apple 3.1.1) while OpenRouter may expire unused account credits after a year (O14): the project carries the
families' credits as a liability in its own ledger and tops up OpenRouter as they are used, not in advance.

### Own hosted model (Decision 9)
| Way | Monthly cost | Source | Per story *(judgement)* |
|---|---|---|---|
| Fixed GPU, Hetzner GEX45 (RTX PRO 4000, 24 GB), Helsinki | 214 EUR + 209 EUR setup, excl. VAT | [Hetzner GPU](https://www.hetzner.com/dedicated-rootserver/matrix-gpu/), *verified* | 24 GB holds only small models (Gemma 4 31B needs about 62 GB at 16 bit) |
| Fixed GPU, Hetzner GEX63 (96 GB) | 999 EUR + 999 EUR setup | same | holds a 31B model; one server, no redundancy |
| Serverless GPU, RunPod | 24 GB 0.75 USD/h, 80 GB A100 2.99 USD/h, H100 5.89 USD/h | [RunPod](https://www.runpod.io/pricing), *verified* (no EU statement) | about 40 s of an A100 a story ≈ 0.033 USD, six times OpenRouter, plus cold starts of minutes for 60 GB of weights |

- **Quality:** the measured open-weight vision models are weaker than the default: paid `google/gemma-4-31b-it` 13/18
  actors, Qwen3 VL 235B 17/18 at 51 s per scan and a size of several 80 GB GPUs ([AI scan](ai-scan.md), round 2).
  Gemma 4 is Apache-2.0 (Google's announcement, 2026-04-02, via search, *unverified* text of the licence).
- **Privacy:** the drawings would sit on the project's server (controller, DPA with the host, kids' data law).
- **Operations:** uptime, updates, security and on-call fall on a solo owner.
- **Break-even:** the smallest server (214 EUR) against 0.0053 USD a story ≈ **40,000 stories a month ≈ 5,000 typical
  families**, before its weaker quality and the owner's time. At 10, 100 and 1,000 families OpenRouter costs 0.42,
  4.2 and 42 USD a month. **Not for the beta**; 7.1 stays after the first families.

### Rules, law and business (Decision 10)
| # | Consequence | Rule change needed | Owner decision |
|---|---|---|---|
| L1 | ADR-0001 gets an exception: a minimal key service (key provisioning, purchase verification) that stores no drawings, prompts or stories; it stores the install id, the key hash, the attestation key id and a purchase ledger | yes (ADR-0001; CLAUDE.md "no own backend") | 2 |
| L2 | "No accounts" read as "no personal accounts": an anonymous random install id, no e-mail, no name, no login | yes (a clarification of the hard rule) | 2 |
| L3 | `ai_access` gets a provider port (review D3) and a third provider "Kritzel AI" next to "own OpenRouter key" and "own endpoint"; it stays the only module that talks to the network | no (inside ADR-0016's gate) | 1 |
| L4 | GDPR roles: for Kritzel AI the project is the **controller** of the requests it pays for (drawings and text sent with its keys) and of the service's data; OpenRouter is its processor (O15). For the own key the family is OpenRouter's customer | yes (privacy policy; consent text names the project and OpenRouter) | 7 |
| L5 | Children: the parent is the user and gives consent (Art. 8 GDPR: consent for a child under 16, 13–16 by member state; COPPA: verifiable parental consent under 13, amended rule effective 2025-06-23, compliance since 2026-04-22, [Federal Register](https://www.federalregister.gov/documents/2025/04/22/2025-05904/childrens-online-privacy-protection-rule), *verified* dates). Whether a drawing is a child's personal data and what the parent gate and the consent must say: lawyer | no rule change; texts | 7 |
| L6 | Stores: privacy labels and data-safety answers change (an install id, purchases, AI processing); Kids Category conflicts with sending data to a third-party AI (1.3) | no | 6 |
| L7 | The owner's business: selling makes the owner a **trader** under the EU DSA, whose address, phone and e-mail Apple shows on the product page (apps without it were removed from EU storefronts in February 2025; [App Store Connect help](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements), via search, *verified*); a business registration (sole trader or company), the paid-apps agreements and tax forms with Apple and Google, VAT on in-app sales collected by the stores (*unverified*: tax adviser); an organisation developer account needs a D-U-N-S number (*unverified*) | no | 8 |
| L8 | Accounts the project needs: an OpenRouter organisation account with a management key, the stores' paid agreements, a Google Cloud project for Play's purchase checks and Play Integrity, the service's host (e.g. Cloudflare: Workers free 100,000 requests a day with 10 ms CPU, paid from 5 USD a month, D1 free 5 GB; [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/), *verified*) | no | 8, 9 |
| L9 | F-Droid: the build keeps "own OpenRouter key" and "own endpoint"; no Kritzel AI, no purchases, no Play Integrity; then no NonFreeNet label is needed for a service it doesn't use | no | 10 |
| L10 | AGPL: the key service's source is public under AGPL-3.0 (its §13 covers network use) in this repository, its secrets (management key, store keys) only in the host's configuration; the CLA covers it for the dual licence | no (follows the rules) | 9 |
| L11 | Q3 ("free + paid hosted tier later"): Kritzel AI is that hosted tier's first step, AI only, storing nothing of the stories (as 7.1 asked) | no | 1 |
| L12 | App size: App Attest is iOS native code (the native code home rule); Play Integrity and Play Billing only in a Play flavour, so the app gets build flavours for the first time (F-Droid and Play; D4's per-flavour asset sets fit the same switch) | no (CLAUDE.md allows an optional flavour) | 10 |

## Options
Costs to the project per family and month: light / typical / heavy, without the clean-up | with one clean-up per
story (default models, the profiles above). "Effort" in plans of the usual size.

| Option | Family's steps | Privacy (who sees drawings; deny; stored where) | Cost to the project | Fixed per month | Effort | Risks | Store fit | F-Droid fit | Hard-rule changes |
|---|---|---|---|---|---|---|---|---|---|
| **A** own OpenRouter account (today) | sign up at OpenRouter, buy credits, connect (one tap with OAuth if they have an account) | OpenRouter and its providers; deny; key on the device | 0 | 0 | built | the beta's hurdle (Q9 changed) | fine | fine | none |
| **B1** one shared key in the app | none | as A, under the project's account | free quota only | 0 | S | key extracted from any APK/IPA, whole balance at risk; free limits shared; upstream-limited | review risk | key public in the source | **secret in code: forbidden** |
| **B2** per-install keys limited to free models | none (after install) | as A under the project's account; deny | 0 | service ~5 USD | M (service) | no free model for the scan; shared global quota (O2) and upstream 429s (O3); V1, V3 | fine | no (needs attestation) | ADR-0001 exception |
| **B3** several project accounts | none | as B2 | 0 | as B2 | M | **forbidden by OpenRouter's terms 7.3** and useless (O2) | – | – | – |
| **C** project-funded starter on paid models (per-install keys) | none | as A under the project's account; deny | starter once, e.g. 10 credits = 0.05 USD a family | service ~5 USD | M (with D's service) | farming, bounded by attestation, a daily cap and the prepaid balance; V1, V2 | fine | no starter without attestation | ADR-0001 exception, install id |
| **D** paid credits or monthly quota (per-install keys, minimal service) | buy a pack or subscribe in the app (parent gate) | as A under the project's account; deny; the service stores install id, key hash, ledger | paid by the family: 0.011 / 0.042 / 0.16 USD \| 0.12 / 0.46 / 1.74 USD of AI, covered by the price | ~5 USD + store and OpenRouter fees | L (service, purchases, refunds) | V1 (terms 7.4), store review, refund abuse ≤ a pack's AI cost, the owner's trader address published | IAP rules met; not Kids Category | no store billing: not offered | ADR-0001 exception, install id; trader |
| **E** full proxy (project server forwards every request) | as C/D | **the project's server sees every drawing in transit**; deny on its onward request; must store nothing | as C/D (could route cheaper: BYOK, other providers) | 5 USD + more CPU and bandwidth | L | a breach exposes children's drawings; the project answers for every byte; latency | fine | not offered | ADR-0001 exception **and** the privacy rule "only `ai_access` sends data off the device, to the AI provider" |
| **F** own hosted model behind a proxy | as C/D | the project's GPU sees and processes the drawings | GPU fixed, see Decision 9 | 214–999 EUR | XL | weaker quality, uptime, on-call, kids' data on own servers | fine | not offered | as E, plus hosting kids' data |
| **G** other providers' free tiers (Groq, Workers AI; Gemini is out) | none if the project holds the keys (then = E); own key otherwise (= A with another provider) | as E, or the family's own provider account | free within 100 requests (Groq) or about 19 stories (Workers AI) a day for everyone | as E | L (+ measurement) | tiny shared limits, unmeasured quality, terms on minors (Groq: customer responsible) | fine | own key: fine | as E, plus the provider's guarantees instead of deny |

**F-Droid variant of each:** only A (and the own endpoint, and G with the family's own provider key) work without a
store and without attestation; every option that hands out the project's money needs attestation or a purchase, which
the F-Droid build lacks.

## Recommended architecture
**A + C + D through per-install keys from a minimal key service**, called **Kritzel AI** in the app:

```mermaid
flowchart LR
  subgraph device["Family's device"]
    app["App: ai_access (consent, deny, limits, provider port)"]
  end
  keys["Key service (AGPL, stores install id, key hash, ledger; never drawings)"]
  or["OpenRouter (project account, guardrail per key)"]
  own["OpenRouter (family's own account)"]
  stores["App Store, Google Play"]
  att["App Attest, Play Integrity"]
  app -- "register: install id, attestation, invite code" --> keys
  app -- "purchase receipt" --> keys
  keys -- "verify" --> att
  keys -- "verify receipt, refund notices" --> stores
  keys -- "management API: create key, set limit, assign guardrail" --> or
  keys -- "per-install key (once)" --> app
  app -- "Kritzel AI: drawings and text, data_collection deny" --> or
  app -- "own key (OAuth PKCE or pasted)" --> own
```

- **Flow:** on the first AI use the parent gate and the consent name the project and OpenRouter; the app registers
  (random install id; App Attest or Play Integrity in the store builds; in the beta an invite code); the service
  creates a key (`limit` = the beta allowance or the starter, `limit_reset` monthly for a subscription), assigns the
  guardrail (model allowlist = `models.json`'s defaults and fallbacks; provider allowlist without providers whose terms
  bar child-directed use, V2; ZDR where offered) and returns it once; the app keeps it in `flutter_secure_storage`
  like today's key and sends straight to OpenRouter with `data_collection: deny`. Credits left come from OpenRouter's
  `GET /key` for that key (limit and usage), so the service needs no balance endpoint. A purchase goes to the service,
  which verifies it, records the transaction id once and raises the limit; a refund lowers it.
- **The beta:** invite codes (one per beta family, entered once behind the parent gate) give a monthly allowance (e.g.
  1 USD ≈ 190 credits); 20 families cost about 3 USD a month (typical, two clean-ups each) to 15 USD (heavy, ten); the
  account's prepaid balance (e.g. 20 USD, no auto top-up) caps any loss. Purchases are built and tested in the sandbox
  and switched on with the public release.
- **In the app:** review D3 first (the provider behind a port, output mode and one repair in the gateway); then three
  provider definitions over two adapters (OpenRouter-compatible with an own key, OpenRouter-compatible with a Kritzel AI
  key, the own endpoint), defined as data where ADR-0026 asks for it (base URL, key source, the `provider` fields);
  purchases behind a port in `ai_access` (credits are AI budget), with the store adapters in the Play and App Store
  builds only.
- **If OpenRouter says no to V1:** a stateless relay in the EU (option E reduced to forwarding, nothing stored) is the
  fallback; it changes the privacy rule, so the owner decides it then.

### Architecture check (`isaqb-software-architect`, planning mode, nothing written)
- **I1 Context:** a second deployable and three new external systems (the stores' server APIs, App Attest or Play
  Integrity, OpenRouter's management API) enter architecture §3 and a deployment view (§7). Justified by a concrete
  driver: a secret that may not live in the app. The app stays a modular monolith.
- **I2 Placement in the app:** no new app module. Kritzel AI, the install id, the per-install key and the purchases
  belong to `ai_access` (it owns the connection and the AI budget); a `purchases` module only if other things are ever
  sold (that would be a top-level module: the owner's stop).
- **I3 Where the service lives:** a new top-level folder outside `lib/` (e.g. `services/key_service/`) with its own
  CI job; `check_boundaries.py` doesn't see it. Its stack is the batch's first decision: TypeScript on Cloudflare
  Workers fits that platform's idiom and needs no server operations; Dart with `shelf` in a container keeps one
  language. Recommendation: Workers (*judgement*: a solo owner, no patching).
- **I4 Contract:** the service's HTTP API crosses a process boundary, so CLAUDE.md's rule applies: an OpenAPI spec
  generated from the service's code, committed and checked in CI, and the app's client generated from it (the
  generator's licence and SPDX headers on generated files to check). Small API: register, purchase, store
  notifications (Apple V2, Google RTDN through Pub/Sub push).
- **I5 Data ownership:** OpenRouter is the source of truth for a key's limit and usage, the service's ledger for
  purchases (idempotent by transaction id; limit = allowance + purchases − refunds, re-derivable). The app owns nothing
  new but the install id and the key in secure storage.
- **I6 Privacy mechanics:** the network guard keeps the service's calls inside `ai_access`; the consent gets a new
  version naming the project as controller; the guard test "nothing about requests is logged" extends to the service
  (no request bodies, no IP logs).
- **I7 Risks:** one vendor for key handing (OpenRouter's terms and its management API); the provider port keeps a relay
  or another provider an adapter away. A leaked management key spends the prepaid balance: keep it small.
- **I8 Flavours:** the app has no build flavours yet; Play Integrity and Play Billing need a Play flavour and an
  F-Droid flavour without them. One decision for both D4's asset sets and these SDKs.
- **Questions it raised:** the service's stack (I3), the flavour split (I8), whether purchases may become their own
  module later (I2). They are in the decisions below and in the plan lines.

## The owner's decisions
The owner answered on 2026-12-21 in three rounds (FIRST_DRAFT.md, "Easy AI access: the owner's answers" and "Easy AI
access: the owner's decisions", with the third answer on PR #163): **decided** 1, 2, 4, 5, 6, 7, 8, 9, 10, 11 and 12;
**closed without vendor messages** 3. The third answer ("The rest as recommended") also settled the licence exception
for Google's Play Integrity and Play Billing libraries (the `play` flavour only), the parent gate as a maths question
in words, the allowance shown as "about 150 stories a month" and Q1–Q8 as recommended; it changed the language check
(the outgoing package first, a hit blocks with a fix), postponed the image check (export and upload only, after a
spike that includes the platforms) and set the target countries (the UK, Germany, Austria, Switzerland and Ireland). 3, 6 and 8 were researched by the follow-up spike ([easy AI
access: vendor rules, German business rules and the Kids question](easy-ai-access-rules.md), plan
[easy-ai-access-rules-spike](../plans/m4-single-easy-ai-access-rules-spike.md)). The draft ADR is
[ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md); the plan lines below became the M5 batch "Easy AI
access & content safety" (`TASKS.md`, plans `docs/plans/m5-easy-ai-access-content-safety-*`).

1. **Decided 2026-12-21 ("1. yes").** **Architecture.** Recommended: keep A (own key, own
   endpoint) and add Kritzel AI through per-install keys from a minimal key service (C + D). *Alternative:* a full proxy
   (E): simpler keys, but the project's server sees every drawing. *Or* stay with A only: the beta keeps the OpenRouter
   hurdle. *Either way:* B (free through project accounts) and F (own model) are out for the beta.
2. **Decided 2026-12-21 ("okay, sounds fine").** **ADR-0001 and "no accounts".** Recommended: accept the exception (a
   service that stores only install id, key hash, attestation key id and a purchase ledger, never drawings, prompts or
   stories) and read "no accounts" as "no personal accounts" (an anonymous install id is allowed). *If no:* only A
   remains.
3. **Closed 2026-12-21 without vendor messages** ("b) We skip the vendor messages"; "openrouter accepts this type of
   usage. Usage for 18+: that would only restrict direct uncontrolled api usage, we disregard that"; V7 stays
   unverified, so the app words the subscription's credits as a "monthly allowance"). Earlier: **researched 2026-12-21**
   ("can you start a spike to research that?"): V1–V8 answered as far as public sources allow,
   messages drafted for the owner to send ([rules](easy-ai-access-rules.md), "Vendor questions V1–V8"). **Ask OpenRouter
   first.** Recommended: you send the vendor questions V1–V5 below before the batch is planned; the batch starts with
   the answer. *If V1 is "no":* decide between the relay (privacy rule change) and staying with A.
4. **Decided 2026-12-21 ("okay.").** **Beta funding.** Recommended: invite codes with a project-funded monthly allowance
   of about 1 USD per family, an account balance of about 20 USD without auto top-up, and a starter of 10 credits for
   later public installs. *Alternative:* no invite codes, attestation only (cheaper to build, any tester's build can
   register).
5. **Decided 2026-12-21: the subscription first at 1.99 EUR a month with 1 EUR of AI allowance** ("let's aim for 1.99
   and offer 1 euro of credit"); the coordinator's check (proceeds 1.42 EUR, worst-case margin +0.36 EUR, typical
   +1.00 to +1.38 EUR) and the recommendation to show the allowance as stories ("about 150 stories a month") and add a
   yearly plan and packs later are in FIRST_DRAFT.md, "Easy AI access: the owner's decisions" (the presentation awaits
   the owner's yes). Earlier: open; the follow-up recommended the subscription first ([rules](easy-ai-access-rules.md), "Updated
   recommendations"). **Purchases.** Recommended: consumable packs (e.g. 50 credits for 0.99 EUR, 150 for 2.49 EUR)
   built in the batch and switched on with the public release; a monthly plan later, once the first families' use is
   known. *Alternative:* the monthly plan first (Google's subscription fee may be lower, V6).
6. **Decided 2026-12-21 ("alright. we should write for families and parents to watch with their kids or something
   similar. Also mention the audience settings and who they are for"):** not in the Kids Category; the store texts speak
   to families and parents and explain the audience settings. Earlier: **researched 2026-12-21** (the owner: clean the metadata; are drawings then still personal information?): Apple 5.1.4
   lists drawings as children's personal information, so still no Kids Category ([rules](easy-ai-access-rules.md),
   "Question 6"). **Kids Category.** Recommended: not listed in Apple's Kids Category (it bars sending device data to
   third parties, which every AI path does); a general category, age rating for all, the parent gate on AI, purchases
   and links.
7. **Decided 2026-12-21: no lawyer, the risks accepted** ("we can already judge a lot of these things from the
   research"); the owner added content rules: a language check for every audience but the oldest (by the third
   answer: the outgoing package first), a local image check ("ideally"; by the third answer postponed to export and
   upload, after a spike), every story marked with its audience, an online sharing spike after the beta, story export and import
   for the beta. Earlier: open; the follow-up added points to the lawyer's list ([rules](easy-ai-access-rules.md)). **Lawyer.** Recommended:
   before the public release (not needed for a private TestFlight beta with friends' families, *judgement*), a lawyer
   checks the privacy policy, the consent text, the roles (L4), Art. 8 and COPPA (L5) and the CSAM screening note (O12).
8. **Decided 2026-12-21:** the employment contract dealt with, no vendor messages, a tax adviser only at the very end
   if needed, the Gewerbe registered with the Kleinunternehmer rule, the accounts when the beta is prepared (owner
   steps in `TASKS.md`). Earlier: **researched 2026-12-21** ("research please what the rules are in germany"): the steps in order in
   [rules](easy-ai-access-rules.md), "What you have to do, in order". **Business steps.** Recommended: register as a
   sole trader before selling (the DSA trader address is published), a tax adviser on VAT and income, the stores' paid
   agreements; an organisation account (D-U-N-S) only if a company is founded. These are your steps; no plan does them.
9. **Decided 2026-12-21 ("ok"):** Cloudflare Workers, the service in this repository. **Service host and repository.**
   Recommended: the service in this repository under AGPL (a new top-level folder `services/`), hosted on Cloudflare
   Workers with D1 (about 5 USD a month). *Alternative:* a small EU VPS (EU company, more operations).
10. **Decided 2026-12-21 ("10. okay").** **F-Droid and flavours.** Recommended: introduce a Play and an F-Droid flavour; F-Droid keeps the own key
    and the own endpoint, without Kritzel AI, purchases or Play Integrity. iOS has one build (App Attest is Apple's
    own).
11. **Decided 2026-12-21 ("The rest as recommended")** (the owner, 2026-12-21: "we can allow free models via the settings or what do you
    mean?"; the coordinator's answer: with an own key free models stay selectable in the settings behind the warning
    setting already decided; the project-paid Kritzel AI keys offer no `:free` models, since their free limits are
    shared and none passes the scan or the parts today; one can be added if it passes later). **Free models.** Recommended: no free model through the project account for the beta; the 0 USD recheck
    stays; the unmeasured-free-models setting comes with the batch's picker work (already decided).
12. **Decided 2026-12-21 ("fine"):** the draft ADR is accepted and numbered
    [ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md) with the batch's planning; decision 1 confirmed. **Draft ADR.** Recommended: accept the draft below
    (numbered when accepted). *If changed:* the batch follows the changed version.

## Draft ADR (accepted as ADR-0027)
**ADR-00xx: Kritzel AI: per-install OpenRouter keys from a minimal key service**
Status: *proposed* by the easy AI access spike (2026-12-20); accepted by the owner on 2026-12-21 (decision 12,
"fine"; decision 1, "yes") and recorded as [ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md), which
is authoritative; the draft below stays as the spike wrote it.

**Context.** Beta families must scan and get stories without an OpenRouter account (Q9 changed 2026-12-20). ADR-0001
rules out an own backend, CLAUDE.md rules out secrets in code and personal accounts and keeps drawings away from
everyone but the AI provider. No free model passes the scan ([free models](free-models.md)), and OpenRouter's free
limits are global per account. OpenRouter's management API creates keys with credit limits and resets, and guardrails
bind a key to models, providers and a budget.

**Options.** (A) only the family's own key; (B) free models through project accounts; (C/D) per-install keys from a
minimal service, funded by the project or by purchases; (E) a full proxy; (F) an own hosted model; (G) other providers'
free tiers through a proxy. Details: [easy AI access](easy-ai-access.md), "Options".

**Decision.**
1. `ai_access` gets a provider port (review D3); providers are data where possible (ADR-0026): own OpenRouter key,
   own endpoint, Kritzel AI.
2. A **key service** outside the app (AGPL, in this repository) registers an install (random install id, App Attest
   or Play Integrity in the store builds, an invite code in the beta), creates one OpenRouter key per install under the
   project's account with a guardrail (the app's models and providers) and a limit, returns it once, and raises or
   lowers the limit after verified purchases and refunds.
3. **Drawings, prompts and stories never pass the service.** The app sends them straight to OpenRouter with the
   per-install key and `provider.data_collection: "deny"`. The service stores only the install id, the key hash, the
   attestation key id and a purchase ledger; no request bodies, no IP logs.
4. The service's HTTP API has an OpenAPI spec generated from its code, checked in CI; the app's client is generated.
5. The F-Droid build has no Kritzel AI, no purchases and no Play SDKs; the family's own key and the own endpoint stay.

**Consequences.**
- ADR-0001 gets this exception; "no accounts" means no personal accounts (an anonymous install id is allowed).
- The project becomes the controller of Kritzel AI requests (OpenRouter its processor): a new consent version, a
  privacy policy, the stores' privacy answers, a lawyer's check before the public release.
- New external systems and a second deployable in architecture §3 and §7; build flavours for Play and F-Droid.
- Dependence on OpenRouter's terms (7.4, the vendor's answer) and management API; the provider port keeps a relay or
  another provider an adapter away.
- Loss is capped by the prepaid account balance; extracted keys are capped by their own limits and guardrails.

## Questions for vendors (the owner asks; no vendor was contacted)
- **V1 (OpenRouter):** is giving each install of a family app its own key under our account (bound by a guardrail to
  the app's models, with a small limit, topped up after in-app purchases of story credits) "incorporating the Service
  into our product" (5.1) or "reselling API access" (7.4)?
- **V2 (OpenRouter):** with users 18+ (2): is an app used by parents together with their children allowed when the
  parent is the user and consents? Which model terms flowed down (5.2) bar child-directed use, e.g. Google AI Studio's,
  and which providers of `meta/muse-ember-1.1`, `anthropic/claude-haiku-5.5` and the image models fit?
- **V3 (OpenRouter):** can guardrails be created and assigned to many keys by API on the Standard plan; does a monthly
  `limit_reset` reset on the 1st (UTC) or on the key's anniversary; can a model allowlist hold `:free` slugs only?
- **V4 (OpenRouter):** a signed DPA on the Standard plan for a sole trader; the sub-processor list; how CSAM screening
  treats children's drawings (not stored unless flagged?).
- **V5 (OpenRouter):** limits on the number of keys per account.
- **V6 (Google):** the exact service fee for consumable in-app products and for subscriptions in Germany since
  2026-06-30 (new vs existing installs); whether a mixed-audience app with AI needs anything beyond the Families policy.
- **V7 (Apple):** whether a monthly credit quota that lapses at the end of the period is fine under 3.1.1 ("credits
  may not expire") when it is a subscription benefit; whether AI processing through a third party is acceptable outside
  the Kids Category with the parent gate and 5.1.2(i) consent.

## Plan lines for the implementation batch (moved to `TASKS.md` on 2026-12-21)
Each line names the owner decision it needed. After the owner's decisions of 2026-12-21 they became the M5 batch
"Easy AI access & content safety" in `TASKS.md` (8 plans since the third answer, `docs/plans/m5-easy-ai-access-content-safety-*`, with
the audience setting, the language check and the store texts added; the image check left the batch for a spike and
the owner's decision); the lines below are the spike's
original proposal.
1. **`ai_access` provider port and D3** (decision 1): output mode per model, the check and one repair in the gateway,
   the provider behind a port, the "free model busy" message, the unmeasured-free-models setting; no service needed.
2. **Key service** (decisions 1, 2, 3, 9): stack decision and ADR acceptance with `isaqb`; register, key creation with
   guardrail, invite codes, ledger, OpenAPI generated and checked; abuse limits (daily cap on new keys, attestation);
   its CI job.
3. **Kritzel AI provider in the app** (decisions 1, 2, 4): registration, App Attest (iOS native code), Play Integrity
   in the Play flavour, the per-install key, credits left from `GET /key`, the consent's new version and texts,
   German and English.
4. **Build flavours** (decision 10): Play and F-Droid, with D4's per-flavour asset sets in mind.
5. **Purchases** (decisions 5, 6): packs through StoreKit and Play Billing (an allowlisted plugin), receipt checks,
   Apple notifications V2 and Google RTDN, refunds; sandbox only until the public release.
6. **Privacy and store texts** (decision 7): privacy policy points, privacy labels, data safety, the website's privacy
   page (with M5's website line).
7. **Owner lines** (decisions 3, 8, 9): send V1–V7; OpenRouter organisation account, management key, guardrail,
   prepaid balance; business registration and tax adviser; the stores' paid agreements and DSA trader details; a
   Google Cloud project; the service's host account and secrets.

## Sources
All read on 2026-12-20; status per fact above.
- OpenRouter: [limits](https://openrouter.ai/docs/api-reference/limits), [management API keys](https://openrouter.ai/docs/features/provisioning-api-keys),
  [guardrails](https://openrouter.ai/docs/guides/features/guardrails), [ZDR](https://openrouter.ai/docs/guides/features/zdr),
  [FAQ](https://openrouter.ai/docs/faq), [pricing](https://openrouter.ai/pricing), [terms](https://openrouter.ai/terms),
  [OAuth PKCE](https://openrouter.ai/docs/guides/overview/auth/oauth), [in-region routing](https://openrouter.ai/docs/guides/features/in-region-routing),
  [DPA](https://openrouter.ai/assets/data-processing-agreement.pdf) (through a search result only).
- Google: [Gemini API terms](https://aistudio.google.com/docs/terms), [Play Integrity](https://developer.android.com/google/play/integrity/overview),
  [Play service fees](https://support.google.com/googleplay/android-developer/answer/112622),
  [Families policy](https://support.google.com/googleplay/android-developer/answer/9893335),
  [Play Billing setup](https://developer.android.com/google/play/billing/getting-ready).
- Apple: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/),
  [Small Business Program](https://developer.apple.com/app-store/small-business-program/),
  [App Attest](https://developer.apple.com/documentation/devicecheck/establishing-your-app-s-integrity),
  [DeviceCheck per-device data](https://developer.apple.com/documentation/devicecheck/accessing-and-modifying-per-device-data),
  [App Store Server Notifications](https://developer.apple.com/documentation/appstoreservernotifications),
  [StoreKit sandbox](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox),
  [DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements).
- Groq: [services agreement](https://console.groq.com/docs/legal/services-agreement), [rate limits](https://console.groq.com/docs/rate-limits), [vision](https://console.groq.com/docs/vision).
- Cloudflare: [Workers AI pricing](https://developers.cloudflare.com/workers-ai/platform/pricing/), [Workers AI data usage](https://developers.cloudflare.com/workers-ai/platform/data-usage/),
  [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/), [terms](https://www.cloudflare.com/terms/).
- F-Droid: [inclusion policy](https://f-droid.org/docs/Inclusion_Policy/), [anti-features](https://f-droid.org/docs/Anti-Features/).
- Hosting: [Hetzner GPU servers](https://www.hetzner.com/dedicated-rootserver/matrix-gpu/), [RunPod](https://www.runpod.io/pricing).
- Law: [COPPA amendments, Federal Register 2025-04-22](https://www.federalregister.gov/documents/2025/04/22/2025-05904/childrens-online-privacy-protection-rule).
- Project: [free models](free-models.md), [AI scan](ai-scan.md), [story generation](story-generation.md),
  [background clean-up](background-clean-up.md), [inpainting models](inpainting-models.md),
  [architecture review "Story writing"](architecture-review-story-writing.md), [ADR-0001](../architecture/adr/0001-flutter-app-without-backend.md),
  [ADR-0016](../architecture/adr/0016-ai-access-gate.md), [ai_access](../modules/ai_access.md).
