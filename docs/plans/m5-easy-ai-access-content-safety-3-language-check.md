---
type: Plan
title: "M5 · Easy AI access & content safety · 3/9 · The language check and reporting AI output"
description: "Third plan of the batch: an on-device check for improper language in ai_access/safety, for every audience but the oldest (child and teen). It covers all AI text (stories, changes, translations, figure names, descriptions) and the family's typed or dictated input to the AI. It uses German and English word lists owned by the project plus the audience's model instruction. A hit in the input asks a parent before sending; a hit in the answer gets one silent retry, then 'not suitable for this audience' with a parent-gated 'show anyway' that uses the kept answer. A 'Report this' action sends a mail draft to the support address (the text only if the parent includes it). False positives are measured offline on every stored AI answer of the evaluations. Live check up to 0.10 USD."
tags: [plan, ai_access, safety, language-check, word-list, reporting, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: language-check
milestone: M5
batch: "Easy AI access & content safety"
revision: 1
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 3/9 · The language check and reporting AI output

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 3 (replaces "Parent gate, kid-safe prompt
+ output check … open: a check of the answer's words"). Inputs:
- the owner, 2026-12-21: "we need to add checks for improper language for all but the oldest audience setting";
- the coordinator's Q2 (recommended, **the owner's confirmation pending**): FIRST_DRAFT.md, "Easy AI access: the owner's
  decisions";
- Apple 1.2 and Google's AI-generated content policy (a way to report offensive AI output):
  [rules research](../evaluations/easy-ai-access-rules.md), "Images derived from photos".

Mode **detailed**: a new failure kind every consumer must handle, and a policy on children's content.

**When and where:** after plan 2 is merged; worktree `../kritzel-theater-next`, branch `feat/language-check`.

## Outcome and scope
- **Outcome:**
  - `ai_access/safety` holds `WordCheck` with the project's word lists;
  - the gateway checks the request's text (the family's words included) and every string of the answer for `child`
    and `teen`, never for `adult`;
  - consumers show the new outcomes through one shared helper;
  - "Report this" exists on the story review, the Stories tab's card menu and the AI results' pages.
- **Acceptance:**
  - unit tests: German and English hits (case, umlauts and ß, letter spacing like "s c h …", leetspeak digits, German
    compounds for the strong words), no hits on the allowlisted false friends (e.g. "Schimmel", "Kuckuck", "Hahn",
    "Meerbusen" …: the executor builds the list from the measurement);
  - the app's own instructions pass the check for `child` (a test sends every consumer's fixed instructions through it);
  - gateway tests: an input hit returns `AiUnsuitableInput` without any send; an answer hit triggers exactly one retry
    (counted by `estimate` and the spend); a second hit returns `AiUnsuitableContent` with the answer kept;
  - the override sends again, or shows the kept answer, only after the parent gate;
  - the offline measurement (Decision 6) reports the false-positive count on the stored answers, with every hit listed
    and judged;
  - all gates.
- **Non-goals:**
  - no check of the family's own lines typed in the story editor (they don't go to the AI);
  - no image check (plan 8);
  - no server-side moderation;
  - no list for other languages (the app speaks German and English).

## Repository and architecture
- `ai_access/safety/domain/word_check.dart` (pure), with the lists in `assets/ai_access/word_lists/de.txt` and `en.txt`.
  Format: one entry per line, `<word or stem><TAB><level>`; level `mild` (blocked for `child`) or `strong` (blocked for
  `child` and `teen`); a trailing `*` marks a stem that also matches inside compounds; `#` comments; `allow.txt` holds
  false friends that never match. A header names the licence (Decision 2). Loaded once through a port
  `WordListSource` (asset adapter in `safety/data/`), so tests use small lists.
- **The gateway's order** (after plan 1's loop):
  1. consent;
  2. key;
  3. limits;
  4. **input check** of the instructions and text parts → `AiUnsuitableInput(hits)` unless
     `AiRequest.allowFlaggedInput`;
  5. preamble (plan 2);
  6. mode;
  7. send;
  8. output check;
  9. answer check with one repair (plan 1);
  10. **word check of every string** → one retry with the instruction "Your previous answer used words not suitable
      for <audience>: <hits>. Write it again without them." → on a second hit `AiUnsuitableContent(hits, answer)`.

  At most three sends per request (send, repair, word retry); `estimate.maxUsd` counts three outputs.
- **New failures** in the sealed `AiFailure`: `AiUnsuitableInput` (the hits) and `AiUnsuitableContent` (the hits and the
  kept answer as `AiResult`). `AiProblem` gains `unsuitable`. A shared presentation helper `resolveUnsuitable(context,
  failure)` shows "This isn't suitable for <audience>" with the words named and "Change the text" / "Send anyway"
  (input) or "Try again" / "Show anyway" (answer); both overrides pass `confirmByParent` first. "Show anyway" returns
  the kept `AiResult`, so no paid request is repeated and nothing the AI wrote is dropped.
- **Consumers** (`drawings`' scan, parts, assessment; `stories`' writer, translator, stage set description, one tap):
  each passes `AiUnsuitableContent` to the helper and, on "Show anyway", continues with the kept answer as if it had
  succeeded; the one-tap flow stops at the failing step with the same choice.
- **"Report this":** `ai_access` exports `reportAiOutput(context, ReportContext)`: parent gate, then a sheet with
  "Include the text" (off by default) and a mail draft (`url_launcher`, `mailto:hello@kritzeltheater.app`) with the app
  version, the slot, the model, the date, the audience and, only if ticked, the text. Never a picture. Offered on the
  story review, the Stories tab's card menu and the AI results' pages.

```mermaid
sequenceDiagram
  participant C as consumer (drawings or stories)
  participant G as gateway (changed)
  participant W as safety WordCheck (new)
  participant P as provider
  C->>G: complete(request)
  G->>W: check input (child or teen)
  alt input hit and not allowed
    G-->>C: AiUnsuitableInput(hits)
  else clean
    G->>P: send
    P-->>G: answer
    G->>W: check every string
    opt hit
      G->>P: one retry, the words named
      P-->>G: answer 2
      G->>W: check again
    end
    G-->>C: result, or AiUnsuitableContent(hits, answer kept)
  end
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Scope | All AI text and the family's input to the AI, for `child` and `teen`; `adult` unchecked | The owner's rule; Q2 recommended (pending) | owner, Q2 |
| 2. The lists' licence | Written for this project in the repository (AGPL, like the code); an outside list only as a seed when it is MIT, BSD, Apache-2.0, ISC, Zlib or CC0, named in the file's header; a CC-BY or other list (e.g. LDNOOBW, CC-BY-4.0) is the owner's stop | CLAUDE.md's licence rule applies to bundled data too; an own list also fits the app's audiences better | CLAUDE.md |
| 3. On an input hit | Ask before sending: the words named, change the text or "Send anyway" behind the parent gate | Nothing improper is sent unasked; the family keeps control | Q2 |
| 4. On an answer hit | One silent retry naming the words; then the choice with the kept answer | Q2; the owner's "never cut or drop AI output" (the answer is kept, shown only after the gate) | Q2, owner |
| 5. Matching | Unicode NFKC, lower case, ß/ss and umlaut folding, separators and digits normalised (`0→o`, `1→i`, `3→e`, `4→a`, `5→s`), whole words, stems with `*` inside compounds, `allow.txt` first | Children's names and German compounds cause false hits; stems only for strong words | judgement |
| 6. Measurement, 0 USD | Run the check over every stored AI answer in `docs/evaluations/**/raw/` (story generation, modifiers rounds 1–2, translations, scans, parts) for `child` and `teen`; report counts and list each hit with a verdict; tune `allow.txt` until the false hits on child-safe stories are 0 | The real corpus is the measured answers; no paid request needed | judgement |
| 7. Live check | The retry path on the default model: 4 requests that ask for a scene with a "bad word" in the family's prompt, sent with the input override (parent gate in a test harness), checked for the retry's effect; up to **0.10 USD** on the owner's eval key (never printed) | The retry must actually clean the answer | budget |
| 8. Reporting | A mail draft to the support address, the text only when the parent includes it, never pictures | Apple 1.2, Google's AI content policy; privacy (nothing leaves without the parent) | rules research |

## Tasks
### T1 — `WordCheck` and the lists
- `safety/domain/word_check.dart`, `WordListSource` and its asset adapter, the three list files with licence headers,
  unit tests (Acceptance).
- Check: `flutter test test/features/ai_access/safety/`.

### T2 — The gateway and the failures
- Input check, the word retry, `AiUnsuitableInput`, `AiUnsuitableContent` (answer kept), `allowFlaggedInput`,
  `estimate` with three outputs, spend per send; `AiProblem.unsuitable` with messages (ARB de and en).
- Check: gateway unit tests (Acceptance); the instructions-pass test.

### T3 — Consumers and the shared helper
- `resolveUnsuitable` (presentation, `gateway` part) and its use in every consumer listed above; the one-tap flow's
  step failure.
- Check: widget tests per consumer for both outcomes and the override at phone and tablet sizes (portrait and
  landscape); one integration test (the writer with a fake gateway answering a hit twice, then "Show anyway").

### T4 — "Report this"
- `reportAiOutput` and its three entry points; ARB strings.
- Check: widget tests (gate first, text excluded unless ticked; the mail URI built as expected).

### T5 — Measurement, live check, docs, delivery
- Decisions 6 and 7; results in a new evaluation `docs/evaluations/language-check.md` (type Evaluation: method, counts,
  every hit with its verdict, the retry's live result, the lists' licence statement), `docs/evaluations/index.md`.
- Docs: `docs/modules/ai_access.md`, [ADR-0016](../architecture/adr/0016-ai-access-gate.md) amendment (input and word
  checks in the gateway's order), architecture §8 (privacy and safety concept: the checks), the glossary ("Language
  check"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/build-flavours`.

## Verification
All gates of CLAUDE.md "Build & test"; the integration test of T3 on Android phone and tablet in CI. Deferred: the
owner reads the evaluation's hit list.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/drawings/**` and `lib/features/stories/**` (the
consumers' failure handling and the report entry points), `assets/ai_access/word_lists/**`, `lib/core/l10n/*.arb`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. Agreed extension: paid OpenRouter requests, text only, within
0.10 USD on the owner's eval key. No new dependency (`url_launcher` exists in `ai_access`). VCS writes as the batch
pipeline describes. Stop for the owner: a word list under a licence outside Decision 2. Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: the check belongs to the
gate, which every AI path already passes; the answer kept for the override). Submitted with the batch for the owner's
approval.
