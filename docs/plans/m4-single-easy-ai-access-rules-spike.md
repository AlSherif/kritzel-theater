---
type: Plan
title: "M4 · Single plan · Easy AI access: vendor rules, German business rules and the Kids question"
description: "A desk-research follow-up to the easy AI access spike, asked for by the owner on 2026-12-21 ('can you start a spike to research that?', 'research please what the rules are in germany'): the vendor questions V1–V8 as far as public terms, docs and FAQs answer them (OpenRouter, Google Play, Apple), with ready-to-send messages for what only the vendors can answer; whether a child's drawing without metadata is personal data under the GDPR, Apple's Kids Category rules and COPPA, and whether the app belongs in the Kids Category; and what selling credits or a subscription as a private person in Germany needs (Gewerbe or freiberuflich, 'Ich-AG' then and now, Kleinunternehmer, side business, Impressum, DSA trader, consumer law, what the stores cover and what is left). 0 USD, no accounts, no vendor contact, no legal or tax advice. Result docs/evaluations/easy-ai-access-rules.md."
tags: [plan, spike, ai-access, monetisation, privacy, kids, business, germany, research, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T12:00:00Z }
contract_version: 3
plan_id: easy-ai-access-rules-spike
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: 0b5cecd
---
# M4 · Single plan · Easy AI access: vendor rules, German business rules and the Kids question

Ticket: none. A follow-up to the [easy AI access spike](m4-single-easy-ai-access-spike.md) and its report
[easy AI access](../evaluations/easy-ai-access.md). The owner's answers of 2026-12-21 to the report's twelve decisions,
verbatim:

> "ai access:
> 2. okay, sounds fine
> 3. can you start a spike to research that?
> 4. okay.
> 6. we should always make sure to clean the images we send from any extra metadata, related to device, location etc.
> then i don't think sending drawings would count as personally identifiable information would it? unless sending
> images based on photos in general is not valid
> 8. research please what the rules are in germany. Do i have to register a business, is the "ich-AG" thing enough?
> What do i need to do to be able to offer subscription or credit purchases? "A bit more work" how much do the
> platforms cover and how much do we need to do?
> 9.ok
> 12. fine"

Mode **detailed**: the subjects are money, accounts, children's data and the owner's legal status, which only the owner
decides (with a tax adviser and a lawyer where the report says so). The spike decides nothing; it researches and
recommends.

**When and where:** now, alongside the batch "One-tap story" (its plan 8 runs in `../kritzel-theater-next`). In its own
worktree `../kritzel-theater-rules` from `origin/main`, branch `docs/easy-ai-access-rules`. It shares `TASKS.md` and
`docs/log.md` with plan 8's branch, so the coordinator merges the two in order. No file in `lib/`, `test/`, `assets/`,
`scripts/` or `pubspec.yaml` changes.

## Outcome and scope
- **Outcome:** `docs/evaluations/easy-ai-access-rules.md` (type Evaluation): "In short" in plain language; a checklist
  "What you have to do, in order" (what the stores do, what the app and the key service do, what the owner does); the
  vendor questions V1–V8, each *answered* (with its source), *partly answered* or *only the vendor can answer*, with a
  short ready-to-send English message per vendor; question 6 (personal data, Kids Category, COPPA, the on-device crop,
  a recommendation); question 8 (Germany: registration, "Ich-AG", Kleinunternehmer, side business, tax numbers,
  Impressum, DSA, consumer law, privacy duties, what the stores cover, the steps with rough costs, what a tax adviser or
  lawyer must confirm); subscriptions vs consumables; updated recommendations for decisions 5, 6, 7 and 8.
- **Also:** the owner's answers recorded in `FIRST_DRAFT.md` (a dated section, verbatim), in the easy AI access report's
  "The owner's decisions" (decided, open, or researched here) and in `TASKS.md`; the metadata stripping checked in the
  code, with a proposed test line if no test pins it.
- **Acceptance:** every claim marked *verified* (read in the primary source on 2026-12-21, linked) or *unverified*;
  0 USD; no account, login, key or vendor contact; the OKF validator shows only its two known warnings; the boundary
  check passes.
- **Non-goals:** no legal or tax advice (the report lists what a Steuerberater or a lawyer must confirm); no messages
  sent (drafts only, the owner sends them); no change to the recommended architecture beyond the four decisions'
  recommendations; no implementation.

## Decisions
| Decision | Choice | Why | Source |
| --- | --- | --- | --- |
| 1. Method | Desk research in primary sources: the vendors' terms, docs and FAQs; Apple's App Review Guidelines and App Store Connect help; Google Play policy and Console help; German law on gesetze-im-internet.de; IHK pages; the CFR for COPPA. WebSearch and WebFetch, public pages only. | 0 USD, no accounts (the owner's request and the coordinator) | coordinator |
| 2. Status of claims | *verified* = read in the primary source on 2026-12-21 and linked; *unverified* = a secondary source, a search snippet, memory or a judgement | Terms and law change; the owner must see what to double-check | coordinator |
| 3. Vendor questions | V1–V7 from the report plus V8 (does OpenRouter offer a way for app users to get keys or pay without our own key service); each answered, partly answered or vendor-only, with a draft message per vendor | Decision 3's spike | owner, coordinator |
| 4. Code fact for question 6 | Confirm that the images sent are re-encoded without metadata and whether a test pins it; propose a `TASKS.md` line if none does, but write no test | The owner's condition "always make sure to clean the images" | owner |
| 5. Decisions recorded | Settled: 2, 4, 9, 12 (12 implies the architecture of 1, which waits for the owner's confirmation). Researched here: 3, 6, 8. Open: 1, 5, 7, 10, 11. The plan lines stay in the report until 1, 5, 7, 10 and 11 are decided | The owner answered only some decisions | owner |

## Tasks
### T1 — Record the owner's answers
- `FIRST_DRAFT.md` section "Easy AI access: the owner's answers (owner, 2026-12-21)"; the easy AI access report's
  decisions marked; `TASKS.md`: this plan's line next to the spike's line, the implementation line noting the settled
  decisions.
- Check: the answers verbatim; every decision has a status.

### T2 — Vendor questions V1–V8
- OpenRouter terms, DPA, OAuth PKCE, management keys, guardrails, user tracking and external users; Google Play
  service fees and Families policy; Apple's guidelines 1.3, 3.1.1, 3.1.2, 5.1.2(i), 5.1.4.
- Check: each V with its status and source; draft messages for what only the vendor can answer.

### T3 — Question 6
- GDPR Art. 4(1) and Recital 26, Apple 1.3 and 5.1.4, COPPA's definitions (16 CFR 312.2), precedents in the App
  Store, the on-device crop and the code's metadata stripping.
- Check: an answer per sub-question and a recommendation.

### T4 — Question 8
- Gewerbe vs freiberuflich (§ 18 EStG, § 14 GewO, IHK), "Ich-AG" and § 93 SGB III, § 19 UStG, side business,
  tax numbers, § 5 DDG, DSA trader status, § 356 BGB and the withdrawal button, privacy duties, what Apple and Google
  cover (VAT, payments, refunds), the steps with rough costs.
- Check: every point with its status and who must confirm it.

### T5 — Report and delivery
- `docs/evaluations/easy-ai-access-rules.md`, `docs/evaluations/index.md`, a link from `easy-ai-access.md`,
  `docs/log.md`; the OKF validator and the boundary check; a docs-only PR (not merged by this session: the coordinator
  merges it in order with plan 8's PR).
- Check: validator with the two known warnings, boundaries 0.

## Verification
- `/Users/patric.sherif/private/development/kritzel-theater/.venv/bin/python
  /Users/patric.sherif/private/development/kritzel-theater/.claude/skills/validate/scripts/okf_validate.py docs` from
  the worktree root (two known warnings), `python3 scripts/check_boundaries.py` (0).
- No Dart code changes, so no `flutter test`; CI's `checks` and `platform` jobs pass on the docs-only path.

## Authority
Edits: `docs/evaluations/easy-ai-access-rules.md` (new), `docs/evaluations/easy-ai-access.md` (decision statuses and a
link), `docs/evaluations/index.md`, `FIRST_DRAFT.md`, `TASKS.md`, `docs/log.md`, this plan. Remote reads: public web
pages. No account, login, key, purchase or message to a vendor. VCS writes: its own branch and a docs-only PR, not
merged by this session.

## Review
Revision 1 — self-review. Desk research only, with each claim dated and marked, because the subjects (money, accounts,
children's data, the owner's legal status) are the owner's to decide with a tax adviser and a lawyer; drafts of the
vendor messages rather than sending them (no vendor contact without the owner); the plan lines of the implementation
batch stay in the report until the open decisions are made.

Approved by the owner 2026-12-21 (revision 1; the owner asked for this research): "3. can you start a spike to research
that?" and "8. research please what the rules are in germany. Do i have to register a business, is the "ich-AG" thing
enough? What do i need to do to be able to offer subscription or credit purchases? "A bit more work" how much do the
platforms cover and how much do we need to do?". Scope set by the coordinator: desk research only, 0 USD, no accounts,
no vendor contact, research and no legal or tax advice.

## Execution notes (nonbinding)
- 2026-12-21: started in worktree `../kritzel-theater-rules`, branch `docs/easy-ai-access-rules` from `origin/main`
  0b5cecd. Clean tree before the first edit. The coordinator's launch: push and open the PR, **do not merge** (plan 8,
  `feat/modifiers-round-2`, also changes `TASKS.md` and `docs/log.md`; the coordinator merges in order).
- T1 done: `FIRST_DRAFT.md` section, decision statuses in `easy-ai-access.md`, `TASKS.md` lines.
- T2 done: OpenRouter terms (2026-08-31), DPA (2026-12-02, effective 2027-01-10; read from the PDF), OAuth PKCE,
  management keys, guardrails (API, calendar resets), user tracking and external users (no billing), trust page; Google
  Play service fees (EEA since 2026-06-30), testing rule for new personal accounts, Families policy; Apple guidelines.
  V6 answered; V1, V3, V4, V5, V7, V8 partly; V2 only by the vendor.
- T3 done: Apple 5.1.4 names "drawings" as personal information from a minor; COPPA 312.2 definitions read; GDPR
  wording from memory (EUR-Lex served an empty page), marked unverified; one App Store precedent (an AI drawing app for
  children that sends drawings to Gemini, listed under Photo & Video). The code re-encodes every image it sends
  (`opencv_paper.dart`, `opencv_ai_image.dart`, `opencv_contact_sheet.dart`); no test pins the absence of metadata:
  proposed as a `TASKS.md` line.
- T4 done: § 18 EStG, § 14 GewO, § 93 SGB III, § 19 UStG, § 18a UStG, § 13b UStG, § 3 IHKG, § 11 GewStG, § 5 DDG,
  § 356 BGB read; IHK pages on side businesses and the withdrawal button; Apple and Google tax pages; DSA trader help.
- T5 done: report, index, link, log; OKF validator conformant (2 known warnings), boundaries 0.
- T5: intent: push `docs/easy-ai-access-rules` to origin and open a docs-only PR to `main`; no merge (coordinator).
- Done: report `docs/evaluations/easy-ai-access-rules.md` written and the owner's answers of 2026-12-21 recorded; the
  PR is opened by this session and merged by the coordinator; decisions 1, 5, 7, 10 and 11 and the vendor messages are
  the owner's. Not to be resumed.
