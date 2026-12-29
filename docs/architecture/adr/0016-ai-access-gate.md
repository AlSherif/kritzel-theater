---
type: Decision
title: "ADR-0016: The AI access gate: one gateway, OpenRouter login through a localhost callback, consent before any request"
description: Accepted - every AI task goes through one public AiGateway.complete(AiRequest) with typed results and failures; the client speaks the OpenAI-compatible chat-completions format against a base URL (OpenRouter now, an own endpoint later) and adds provider.data_collection deny for OpenRouter; the parent connects by OAuth PKCE with a localhost callback served by the app or pastes a key; the key lives only in secure storage; models are configuration per generic slot; no request without the current parent consent (plan 4).
tags: [adr, ai, privacy, openrouter, oauth, consent, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T23:00:00Z }
---

# ADR-0016: The AI access gate: one gateway, OpenRouter login through a localhost callback, consent before any request
Status: **accepted** by the owner on 2026-12-14 with the approval of the M3 batch "Stable base & AI access" (plan
[connect-openrouter](../../plans/m3-stable-base-ai-access-3-connect-openrouter.md) writes it and builds items 1–4, 6
and 7; plan [parent-consent](../../plans/m3-stable-base-ai-access-4-parent-consent.md) builds item 5, done 2026-12-15:
the consent is stored with its version, date and the provider's base URL; see the
[module page](../../modules/ai_access.md)).

## Context
[ADR-0005](0005-ai-behind-adapters.md) put AI behind ports in the domains, with `ai_access` as the one gate off the
device, and a hand-written OpenRouter client. FIRST_DRAFT.md sets the rules the gate enforces: decision 1 (the parent
connects their own OpenRouter account), decision 6 (`provider.data_collection: "deny"`, kid-safe prompting, no
logging), decision 7 (models are configuration) and Q7 (only the cropped paper area is sent, one-time parent consent,
a notice on each send, nothing in the background). The owner's answers of 2026-12-14 ("AI access" in FIRST_DRAFT.md):
an app return address (`kritzeltheater://`) ended on the OpenRouter homepage in the owner's test, so the login needs a
return address OpenRouter documents; the app suggests a 5 USD limit on the key it creates; the client takes a base URL
so an own OpenAI-compatible endpoint can follow.

OpenRouter's login (docs `use-cases/oauth-pkce`, read 2026-12-14): `https://openrouter.ai/auth?callback_url=…&
code_challenge=…&code_challenge_method=S256`, optional `key_label`, `limit` (USD, prefilled, the user can change it),
`expiration` and `state` (returned on the callback); the code is exchanged with `POST /api/v1/auth/keys`
(`{code, code_verifier, code_challenge_method}` → `{key}`), valid 10 minutes, once. Callbacks are documented as
`https://` and `http://localhost` on any port.

## Decision
1. **One public gateway** `AiGateway.complete(AiRequest) → AiResult` for every task; consumers build prompts and map
   results (ADR-0005). The request carries the model slot, the consumer's instructions, text and image parts, a JSON
   Schema and an output cap; the result carries the parsed JSON object, the model used and the usage (tokens, cost in
   USD when the provider reports it). Failures are typed (`AiFailure`), never raw HTTP. `estimate(AiRequest)` gives a
   cost range from the model's prices before a send.
2. **Provider behind a base URL:** the client speaks the OpenAI-compatible chat-completions format against a
   configurable base URL (`https://openrouter.ai/api/v1` now; an own endpoint later, same gateway and consent).
   OpenRouter-only fields (`provider.data_collection: "deny"`, `provider.require_parameters`) are added only for
   OpenRouter.
3. **Login:** OAuth PKCE (S256) with `state`; the app listens on a random port on the loopback addresses only, the
   callback is `http://localhost:<port>/callback`, the server lives only while one login waits (at most 10 minutes)
   and accepts one callback with the right `state` (others get a failure page, nothing is exchanged); the auth page opens in an in-app browser (SFSafariViewController / Custom Tabs).
   Fallback: paste a key. A pasted or received key is checked with `GET /key` before it is stored.
4. **Storage:** the key only in `flutter_secure_storage`; the model per slot and the consent state (plan 4) in
   `shared_preferences`; nothing about requests is logged or stored (a guard test for all of `lib/`).
5. **Consent before any request** (built by plan 4): a one-time parent consent with a version number; a request
   without the current consent fails before anything is sent; each send is started by the family (never in the
   background) and the consumer shows a short notice with the estimated cost. Until then the gateway refuses every
   request with `AiFailure.noConsent`.
6. **Models are configuration, per generic slot:** `ai_access` knows model *slots* named by capability (`vision`:
   image and text in, structured JSON out; `text` joins in M4), never consumer features such as "scan" or "story"
   (ADR-0005: the gate knows nothing about figures or stories); a consumer names the slot in its request. Defaults per
   slot are in `assets/ai_access/models.json`, overridden by the parent's choice; the picker offers OpenRouter models
   that fit the slot (for `vision`: image input and structured outputs).
7. **Boundary:** consumers use `AiGateway` only in their `data/` adapters, behind ports their own domain defines
   (`drawings` e.g. a scan port); no consumer domain imports `ai_access`. The barrel exports only the request, result,
   usage, estimate and failure types, `AiModelSlot`, `AiGateway`, the settings screen and the providers (plan 4 adds
   `ensureAiConsent` and `AiSendNotice`); the client, the login, the key store, the model settings and the consent
   check stay private. Which bytes a consumer may send (only the cropped paper area, Q7) is the consumer's rule; the
   gateway enforces consent, limits and the provider settings.

## Options rejected
- **An app-address callback** (`kritzeltheater://openrouter`): not accepted by OpenRouter in the owner's test.
- **An `https://` callback on `kritzeltheater.app` with app links:** needs the website and the Apple team set up, and
  still falls back to the browser when the link isn't verified.
- **The headless "copy the code" mode:** clumsy for parents; paste-a-key covers the no-browser case.

## Consequences
- `ai_access/data` may open a loopback server (`HttpServer`); the network guard allows it there and nowhere else.
- The gateway is the one place to test the privacy rules (consent, `data_collection: deny`, no logging).
- A key that OpenRouter no longer accepts shows as "reconnect" in the settings.
- Release builds on Android need the `INTERNET` permission, and the in-app browser needs the Custom Tabs `<queries>`
  entry; iOS needs no ATS exception for the loopback callback the in-app browser opens.
- If OpenRouter changes its login (e.g. drops localhost callbacks), paste-a-key keeps working and the login is
  revisited (architecture §11).

## Amendment: what the batch "AI scan" added (2026-12-17, plan drawings-inner-parts, architecture review A12)
Recorded in [ADR-0017](0017-ai-scan.md) Decision 6 and [ai_access](../../modules/ai_access.md) at the time, collected
here so this ADR describes the gate as it is:
- **Estimated cost:** `AiGateway.estimate(AiRequest)` returns a `CostEstimate` (input only up to the full output cap),
  shown by `AiSendNotice` at the consumers' send buttons; null when it can't be estimated (offline, not connected, no
  consent).
- **Models as configuration:** `assets/ai_access/models.json` holds per slot the recommended models in order (listed
  first in the model picker) and, per model, an optional reasoning effort the client sends only for the models named
  there.
- **Failures:** `AiRateLimited.dailyLimitResetsAt` tells when the free models' daily limit resets (from the 429 or the
  key's usage), shown by `dailyLimitMessage` with the way out; an answer cut at the token cap
  (`finish_reason: "length"`) is `AiInvalidOutput`, never read as an answer; a 404 (no endpoint for the model and the
  request, or a withdrawn free model) is `AiModelUnsupported`.
- **Unchanged:** consent before anything is sent, `data_collection: deny`, the kid-safe preamble, the whole-answer
  output check (a string over 500 characters fails the answer; replaced by per-field limits, see the next amendment)
  and no logging.

## Amendment: per-field limits in the output check (2026-12-17, plan scan-follow-ups, architecture review A3)
The output check refused a whole paid answer when one string was over 500 characters or the answer over 64 KB, so the
1,000 characters the stores hold could never be reached, against the owner's rule that nothing the AI returns is cut
or dropped (2026-12-15). Now:
- `AiRequest.fieldLimits` maps an answer field (a JSON key at any depth; a list's strings count for the list's field)
  to the longest text the consumer **stores** for it, in Unicode code points, the unit the stores cut by. Never sent:
  the instructions ask for far less (the asked limits stay below the stored ones).
- `checkOutput` refuses (`AiInvalidOutput`) only a string over its field's limit, or over `defaultFieldLimit` (4,000)
  for a field the request names no limit for, and an answer over `maxOutputBytes` (256 KiB). Nothing is cut; control
  characters still go.
- The scan names `name` (`FigureLimits.maxNameLength`), `stageSetTitle` and `setting` (`AnalysisLimits.maxTextLength`);
  the stage set analysis `title` and `setting` (`StageSetLimits`); the parts request none (stored whole).
- Counting moved from grapheme clusters (`package:characters`, dropped as a direct dependency) to code points: a
  string that passes is never cut when stored, whatever accents or joined emoji it holds.


## Amendment: the cost gate and the consumers' shared helpers (2026-12-17, plan scan-follow-ups, architecture review A7 and A5)
- **Cost gate (owner's decision, A7):** consumers call `ensureAiSend(context, slot:, maxCostUsd:)` before every send:
  the consent, then, when the parent switched on "Ask a parent before paid requests" in the AI settings (off by
  default, daily limit 0.50 USD), the parent gate for a paid send (a model not ending in `:free`) whose upper estimate
  would take today's spend over the limit, or whose cost can't be estimated; passing it allows that one send. The rule is `CostGate.needsParent` in
  `ai_access/domain`; today's spend is kept behind the `CostGateStore` port as one day and one number
  (`shared_preferences`), and the gateway adds each paid request's reported cost (else its upper estimate) to it, even
  when the answer is then refused (cut off, unreadable, over the output check). Nothing about the requests is kept; the parent gate stays
  press-and-hold (a code or a maths question is an M5 task).
- **Shared helpers (A5):** `PortableSchema` builds a consumer's answer schema in the portable subset (ADR-0017
  Decision 3) and `checkPortableSchema`, run by the gateway on every request, refuses anything outside it as a
  consumer bug (`ArgumentError`) before anything is sent; `AnswerReader` reads an answer and keeps whatever it can't
  map; `AiProblem` with `aiProblemMessage` and `aiProblemNeedsSettings` gives every consumer the same failure message
  and way out, while the consumers keep their own domain failure types (their domain code imports no other module).

## Amendment: one tap, every send (2026-12-19, plan [script-author](../../plans/m4-story-writing-5-script-author.md), review B7)
A consumer's `maxCostUsd` for `ensureAiSend` covers **every send one tap may cause**, not just the first: the story
writer sends up to three requests for one tap (the story, one retry when the answer is cut off or unreadable, one repair
round when it breaks a rule), so its `estimateCostUsd` is three times the first request's upper estimate, and the cost
gate decides once for the tap. The gateway still adds each paid request's reported cost to today's spend. The second
model slot `story` (text in, a long structured answer out) joins `vision`; slots stay named by capability.

## Note: two slots in one gate (2026-12-20, plan [one-tap-story](../../plans/m4-one-tap-story-2-one-tap-story.md))
One tap may send with more than one slot: the one-tap story scans every picture with `vision` and writes the story with
`story`. `ensureAiSend(slot:, alsoSlots:, maxCostUsd:)` asks once for all of them: `maxCostUsd` is the sum of every
send (the scans' estimates plus the writer's three sends at its largest request, `ScriptAuthor.maxCostUsd`, since the
figures don't exist yet), and the parent is asked when any of the slots' models is paid and the sum passes the daily
limit. `aiAccountConnectedProvider` says whether a key is stored (no network), for the screens that only offer the AI
when an account exists.

## Amendment: the provider port, one repair in the gateway, the output mode (2026-12-24, plan [provider-port](../../plans/m5-easy-ai-access-content-safety-1-provider-port.md), architecture reviews D3 and E4, ADR-0027 decision 1)
- **Provider port, definitions as data.** The gateway talks to an `AiProvider` port (`definition`, `send`,
  `keyStatus`, `models`, `exchangeCode`); a provider is a definition in `assets/ai_access/providers.json` (id, kind,
  https base URL, key entry, the `provider` fields every request carries, whether free models are allowed, reasoning,
  login), read robustly (ADR-0026). Today's OpenRouter connection is the first definition, `openrouter-own`, served by
  the one adapter `OpenAiCompatibleProvider`; the consent is stored with the definition's id (a consent stored with
  OpenRouter's base URL is migrated, so no family is asked again). `ai_access` gets two enforced parts, `gateway` and
  `settings`.
- **One send-check-repair loop.** A consumer passes its pure answer check (and, if it wants its own wording, its repair
  request) with the request; the gateway runs it after the output check and sends **one** repair (for an answer it
  couldn't read, the request once more). `estimate` counts the repair send, the cost gate and today's spend count
  every send, and a second failure ends in `AiInvalidOutput` with the last answer kept. A problem that doesn't block
  (a hint) keeps its answer when the repair can't be sent, fails or comes back worse. This replaces the "no automatic
  retries" of the first decision for checked requests only: the scan, the parts and the stage set description send
  once, as before. The writer's and the translator's own loops are gone; the writer keeps its domain repair (own
  lines lost), so its one tap still sends at most three requests (the amendment of 2026-12-19 stands).
- **The output mode per model.** A strict JSON Schema where the provider's model list reports structured outputs,
  otherwise JSON mode with the schema in the instructions; what a slot needs (`SlotRequirements`: images, structured
  or JSON output, the context) is decided in one place for the gateway and the model picker.
- **Free models.** A 429 on a `:free` model that is no daily limit reads "This free model is busy" with the way out;
  the picker offers only measured models unless a parent switches on the unmeasured free ones (owner, 2026-12-20); a
  definition with `allowsFreeModels: false` never lists or sends them (Kritzel AI, plan 6).

## Amendment: the preamble per audience (2026-12-24, plan [audience-setting](../../plans/m5-easy-ai-access-content-safety-2-audience-setting.md))
- **Who the stories are for.** A parent picks the audience behind the parent gate (`child`, the default; `teen`;
  `adult`) and may add extra rules of their own. `ai_access` gets a third enforced part, `safety` (pure domain, the
  bottom part: `AiAudience`, `AudienceRules`, `AudienceSetting`, the preambles); `gateway → safety`,
  `settings → gateway, safety`. The kid-safe preamble of the first decision is the `child` preamble, word for word;
  `teen` allows suspense and conflict (no gore, no sexual content, no slurs), `adult` creative freedom within the
  provider's policies. Every preamble keeps the fixed rules: describe only what is drawn, no personal data, never
  identify real people. An audience the app doesn't know goes out as `child`.
- **Read per request.** `PolicyGateway` reads the setting once per `complete` (and per `estimate`), so a repair goes
  out under the rules of its first send, and a setting that can't be read counts as `child`. The family's extra rules
  follow the fixed rules, cleaned, framed and cut to 1,000 code points, with the line that they only add to the rules.
  `AiResult` says which audience a result was written under and whether extra rules were in force; `stories` records
  both on the story ([ADR-0022](0022-story-script-format-v2.md), amendment of 2026-12-24).
- A check of the answer's words is still to come (plan language-check, in `safety`; done, see the next amendment).
- **Amended 2026-12-27** (plan [story-audiences](../../plans/m5-single-story-audiences.md),
  [ADR-0039](0039-four-story-audiences.md)): the audiences are four, `little`, `child` (the default), `teen` and
  `adult`. `little` has its own preamble (simpler and stricter than `child`'s, with the play's size); `teen`'s is
  rewritten to three limits (no sexual content, no gore, no slurs or hateful words; swear words allowed); `child`'s
  and `adult`'s are unchanged.

## Amendment: the language check (2026-12-24, plan [language-check](../../plans/m5-easy-ai-access-content-safety-3-language-check.md))
- **One word check, in the gate.** `safety` gets `WordCheck` with hand-written German and English lists
  (`assets/ai_access/word_lists/`, AGPL, no outside list), an allow list of false friends and the words a parent marked
  as fine on the device; `safety` now has `data/` and `presentation/` layers for their stores and providers (still the
  bottom part). Mild words block for `child`, strong ones for `child` and `teen`, nothing for `adult`.
- **Before anything else.** `PolicyGateway.complete` checks the outgoing package first, before consent, key and limits:
  the texts each consumer labels with their place (`AiRequest.outgoingText`, `AiTextOrigin` with an open kind and
  ref), the extra rules, and the whole payload as a backstop. A hit is `AiUnsuitableInput(findings)`: nothing is sent.
  Each consumer turns the findings into its own failure and offers a fix that opens the screen that already edits the
  place (CLAUDE.md, "Reuse screens and flows"); `stories` reaches the editor through `StoryEditing.edit(..., at:)` (a
  compatible extension) and `drawings` exports `openFigure`.
- **Every answer.** A hit gets one word retry; a retry still with words is `AiUnsuitableContent` with the answer kept, so
  a parent may still see it behind the parent gate ("Show anyway") and nothing paid for is dropped. With the retry a
  request sends at most three times (the writer's one tap at most four); `estimate` counts the retry.
- **Report this.** `reportAiOutput` opens a mail draft to the project's address, the text only when a parent includes
  it (the app stores' rules for AI-generated content). No server, no account.
- The check of the answer's words the last amendment left open is done; the measured false
  hits are in [the evaluation](../../evaluations/language-check.md).
- **Amended 2026-12-27** (plan [story-audiences](../../plans/m5-single-story-audiences.md),
  [ADR-0039](0039-four-story-audiences.md), "As built"): the lists have a third level, `slur` (hateful words against
  groups of people). Mild and strong words block for `little` and `child` (and an unknown audience); slurs block
  for them and for `teen`, who may read swear words; nothing blocks for `adult`. A line without a level or with an
  unknown one reads as `slur` (blocked for every checked audience); a version before this one reads it as `strong`.
  The same day a fourth level followed, `sexual` (crude words for sex, sex work and the body), blocked like `slur`
  (ADR-0039, "As built").

## Note: Kritzel AI, a second way with its own consent (2026-12-25, plan [kritzel-ai-provider](../../plans/m5-easy-ai-access-content-safety-6-kritzel-ai-provider.md), ADR-0027)
- The store builds have a second provider definition, `kritzel-ai` (`"managed": true`): OpenRouter with a per-install
  key from the key service, `allowsFreeModels: false`, the same `data_collection: deny` and `require_parameters`. The
  gateway and its policy are unchanged: every request still goes through the one gateway with consent, limits,
  preamble, language check and output check.
- **Its own consent:** the consent is recorded per provider with that provider's version
  (`ai_access.consent.<id>.version`/`.givenAt`; the own account keeps its legacy entries); Kritzel AI starts at
  version 1 with its own dialog text (who: the Kritzel-Theater project, which hands out the key, and OpenRouter, which
  receives the requests; the cost: the project's allowance, not the family's money). Consent to one way is not consent
  to the other; withdrawing it stops that way's sends.
- **The gate's first step:** `ensureAiConsent` (and so `ensureAiSend`) sets Kritzel AI up when it is the way in use
  and not set up yet, behind the parent gate, before the consent check; the cost gate still follows.
- **Which definition can be chosen:** a managed definition is used only when the build wires its `ManagedAiAccess`
  (store builds); the F-Droid build reads it from the bundled file and never chooses it.

## Amendment: plain-text answers and the slot writer (2026-12-27, plan [writer-slot](../../plans/m5-story-quality-5-writer-slot.md), [ADR-0038](0038-a-story-is-a-play-first.md) decision 5)
- **Two answer kinds, one path.** `AiRequest` has a kind: `structured` (as before; the schema is required and an
  empty one is refused) or `text` (`AiRequest.text`: no schema, no field limits, a `maxAnswerCharacters` cap in
  Unicode code points). The gateway's steps are the same for both: the language check of the outgoing package,
  consent, key, limits, the slot's model, the audience's preamble first, `data_collection: deny`, the output check,
  the consumer's check with one repair, the word check of the answer with one retry, the spend. A text request asks
  for no response format; its output check (`checkTextOutput`) wants text that isn't blank, drops control characters
  but the newline, and refuses a text over its cap with the text kept: nothing is cut (owner, 2026-12-15; ADR-0038
  P4); the consumer asks for about a third of the cap. A text request runs the repair loop even without a
  consumer's check: an unreadable text is asked once more, and a cut-off text (readable, unlike cut-off JSON, so kept
  with the failure) or one over the cap gets one repair asking for a shorter one;
  `estimate` counts that second send. A text answer travels as `{"text": …}` wherever an answer is kept, so every
  "paid for, never dropped" path holds for it too.
- **A third slot, by capability.** `AiModelSlot.writer`: text in, text out, no structured-output requirement
  (`SlotRequirements.structured` is false), at least 32,000 tokens of context; `story` keeps its requirements and
  becomes the stager. A structured request needs a model with a strict schema or JSON mode in any slot, so a writer
  model without either can't receive one. A family's earlier story choice is copied once into the writer's choice; later stager choices don't move the writer.
  The settings show "Writes the story" above "Sets the stage". The defaults are config (`models.json`): the writer
  `google/gemini-3.8-flash`, the stager `meta/muse-ember-1.1` (owner, 2026-12-27, from round 1 of story-quality).
- Nothing about the key service changes: it knows no models.

## Amendment: the child preamble's wording, 2026 (2026-12-28, plan [new-cards](../../plans/m5-story-quality-7-new-cards.md), Decision 2)
- **What changed.** The child preamble's third and fourth bullets; nothing else in it. The owner, 2026-12-27
  ("yes. please make sure you test stories for all audiences."), after the safety judge read the stories of rounds 1
  and 1b of the [story-quality evaluation](../../evaluations/story-quality.md) for every audience against its own
  limits: no more findings with the new wording than with the old, none against a hard limit.
  - Third bullet, old: "Use friendly, simple words a young child understands." New: "Write for a child and the
    grown-up beside them. Short, clear sentences; a few vivid, unusual words are welcome when the scene makes their
    meaning plain."
  - Fourth bullet, old: "Keep everything gentle and suitable for young children: a little suspense, as in a fairy
    tale, is fine; nothing gory, cruel or truly frightening, and no mockery." New: "Stories for children may have
    real trouble in them, as fairy tales and good picture books do: things get lost or broken, plans fail,
    characters are selfish, afraid, jealous or wrong, a rascal is truly sly, somebody loses. Do not smooth this
    away. What stays out: gore, cruelty shown in detail, danger that is not resolved by the end, lasting terror, and
    a character humiliated for what they are. Teasing between equals and a boaster getting their comeuppance are
    fine. At the end the child's world is whole again, even when something has changed."
- **Why.** The old wording asked for gentleness twice and the writer smoothed every trouble away (the owner: the
  stories are boring). The new one says what stays out and leaves the rest to the story. The young ones have their
  own audience and preamble (`little`, ADR-0039), so "children" stands where round 1's text said "young children".
- **What did not change.** The four fixed rules (pictures, personal data, real people, the answer's format) are
  shared constants, byte for byte the same in all four preambles (a test compares them); the word check, the
  parent's extra rules, `littlePreamble` and the teens' three limits. The scan is sent under the same preamble: its
  rule for pictures is the first fixed rule, and its dry runs pass unchanged.
- **Register.** The teens' and the grown-ups' preambles gain one line each on how to write (dry humour, irony,
  things left unsaid; for grown-ups a story on two levels). A line on register adds no limit and removes none.
