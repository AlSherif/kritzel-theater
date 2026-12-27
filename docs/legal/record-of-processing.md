---
type: Legal
title: "Record of processing activities (Art. 30 GDPR, draft)"
description: "The controller's record of processing (Art. 30(1) GDPR; also kept for the UK GDPR and Art. 12 revFADP): Kritzel AI's requests through OpenRouter, the key service on Cloudflare, store purchases (later), support e-mail and 'Report this', the website on GitHub Pages; what is not our processing (the app on the device, the family's own OpenRouter account, the platform speech recognition, the stores' own processing). Each with purposes, data subjects, data categories, recipients, transfers, retention and measures. Drafted without legal review."
tags: [legal, privacy, gdpr, art-30, record-of-processing, key-service, openrouter, cloudflare, draft, m5]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T18:00:00Z }
---

# Record of processing activities (draft)
**Drafted without legal review** (owner, decision 7). Art. 30(5)'s exemption for fewer than 250 employees doesn't apply
to processing that is not occasional, so the record is kept (rules research, "Duties towards the public").

**Controller:** the owner, as in [`assets/legal/impressum.json`](../../assets/legal/impressum.json) (the private fields
are placeholders there; their values come from the repository secrets or a git-ignored local file, never git). **Data protection officer:** none (Art. 37 GDPR and § 38 BDSG don't require one: no core activity of
large-scale monitoring or special categories, fewer than 20 people processing). **Representatives:** none appointed;
the UK (Art. 27 UK GDPR) is an owner question before the UK store offers Kritzel AI
([rules](../evaluations/easy-ai-access-rules.md), "The target countries UK and Switzerland").

## 1. Kritzel AI: AI requests through OpenRouter
| | |
|---|---|
| Purposes | Find and name figures, assess figures and parts, describe stage sets, write and translate stories, at the family's request |
| Legal basis | Consent (Art. 6(1)(a), Art. 8 GDPR) given by a grown-up behind the parent gate; consent version per provider (`ai_access`, Kritzel AI version 1) |
| Data subjects | Families using a store build: parents, and children whose pictures and names may appear |
| Data categories | The cropped picture (paper area, a cut-out figure, a contact sheet of stage sets), re-encoded without EXIF/XMP (`test/features/drawings/metadata_stripping_test.dart`; the gateway refuses metadata); the request's text (names, tags, ideas, own lines, a story, the audience's rules, extra rules); the install's OpenRouter key; the device's IP address |
| Recipients | OpenRouter, Inc. (processor, DPA of 2026-12-02); the AI model providers it routes to (sub-processors), limited by `provider.data_collection: "deny"` and the guardrail's provider allowlist; OpenRouter is an independent controller for "Transaction Data" (account, key, timestamps, IP, model, tokens) |
| Transfers | USA: EU SCCs (Module 2), the UK Addendum and Swiss amendments in OpenRouter's DPA |
| Retention | OpenRouter deletes inputs and outputs promptly (zero data retention, no prompt logging); its temporary output storage (up to 48 hours) is switched off by the owner (owner step); nothing is kept by us |
| Measures | Only after consent, never in the background; only the cropped picture; metadata stripped and checked; the audience's preamble in every request; the word check for the little ones and kids (every listed word) and for big kids and teens (crude sexual words, slurs and hateful words only); size and count limits; a per-install key with a small limit and the guardrail's model allowlist; no logging of pictures, prompts or text (`no_logging_guard_test.dart`) |

## 2. The key service (Cloudflare Workers and D1)
| | |
|---|---|
| Purposes | Give each install its own limited OpenRouter key without an account; redeem invite codes; hold the rest of an allowance on Disconnect; delete unused keys; later verify purchases; limit misuse and cost |
| Legal basis | Art. 6(1)(b) (Kritzel AI the family sets up) and (f) (limiting misuse and cost: the rate limit, the daily cap) |
| Data subjects | Installs of a store build that set up Kritzel AI |
| Data categories (D1 after migration 0002) | `installs`: install-id hash, platform, secret hash, App Attest key id (verified only), OpenRouter key id ("hash"), allowance kind, registration day, rotation month and count, held amount and its last day, usage mark and its day, version; `invites`: code hash, allowance, monthly, max and used uses, last day; `invite_uses`: code hash ↔ install hash; `subscriptions`: store-reference hash, install hash, store, product, sandbox, state, period end, allowance; `ledger`: event-id hash, install hash, product, kind, period end, amount, day; `new_keys`: day, count; `challenges`: challenge, expiry. In transit only: the install id, secret and code in clear, the attestation, the proof of purchase, the IP address (an HMAC of it in the in-memory rate limiter) |
| Never | Pictures, prompts, stories, IP addresses, user agents, headers, request bodies, keys, secrets or codes in clear; `[observability]` off; the only log line is route, status and duration (`privacy.test.ts`, `schema.test.ts`) |
| Recipients | Cloudflare, Inc. (processor, DPA version 6.4); OpenRouter's management API (creates, limits and deletes keys named `kritzel-<first 8 of the install hash>`); later Apple (local verification, no call) and Google (Play Developer API, Play Integrity decode, Pub/Sub push) |
| Transfers | USA: Cloudflare's Data Privacy Framework certification (EU, UK, Swiss) and SCCs; OpenRouter as above |
| Retention | A key: until Disconnect, a rotation or 60 days without use (the daily job); the held amount: until the period's or month's last day (a one-off: until spent); challenges: 5 minutes; an install's row, invite uses, ledger and subscription rows: **no end yet** (owner question; a follow-up proposes deleting key-less installs after a period and a delete route) |
| Measures | Peppered HMAC-SHA-256 per purpose; days and months only; secrets only in Cloudflare's secret store; the per-connection rate limit, the daily cap of new keys, rotation and reconnect caps, the prepaid balance as the hard ceiling; fails closed without its secrets |

## 3. Store purchases (from the public release; off in the beta)
| | |
|---|---|
| Purposes | Grant the subscription's allowance per period, handle renewals, refunds and restores |
| Legal basis | Art. 6(1)(b) |
| Data categories | The proof of purchase in transit; stored as in 2 (`subscriptions`, `ledger`) |
| Recipients | Apple and Google are independent controllers of the purchase itself (payment, invoice, refund, VAT) |
| Retention | As in 2 (no end yet); the stores' payout reports are the bookkeeping records (tax retention with the tax adviser, [StB]) |

## 4. Support e-mail and "Report this"
| | |
|---|---|
| Purposes | Answer questions, fix problems, act on reported AI output |
| Legal basis | Art. 6(1)(b) and (f) |
| Data categories | The sender's e-mail address and message; a report's facts (slot, model, date, audience) and, only if the family includes it, the AI text; never a picture (`ai_report.dart`) |
| Recipients | Cloudflare Email Routing (forwards mail for `kritzeltheater.app`, under Cloudflare's DPA, `TASKS.md` M0) and the owner's mailbox provider (processor; **owner to name it and accept its DPA**) |
| Retention | Until settled, at most one year, unless the law requires longer |

## 5. The website (GitHub Pages)
| | |
|---|---|
| Purposes | Publish what the app does, the privacy policy, the terms, help and the imprint |
| Legal basis | Art. 6(1)(f) |
| Data categories | Visitors' IP addresses in GitHub's server logs; no cookies, no trackers, no outside resources (`scripts/check_website.py`) |
| Recipients | GitHub, Inc. under its privacy statement |
| Transfers | USA (GitHub's terms) |

## Not our processing
- **The app on the device:** pictures, figures, stories, recordings and settings never leave it except as in 1; the
  device's own backup is between the family and Apple or Google.
- **The family's own OpenRouter account:** the family's contract with OpenRouter; we receive nothing (the app only
  sends, with `data_collection: deny`).
- **The platform speech recognition:** Apple's or Google's service, only when a parent switches it on (ADR-0024).
- **App Attest and Play Integrity:** Apple's and Google's services the app calls at the first set-up; the key service
  keeps only a verified App Attest key id. In the beta (invite codes only, the starter off) the service doesn't use
  the result for access.
- **The stores' own processing** (accounts, downloads, payments, reviews).

## Review
At every change of what leaves the device or what the key service stores (its schema test fails on a new column
first), and before the public release with purchases.
