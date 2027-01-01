---
type: Module
title: ai_access
description: The access and privacy gate for AI providers - owns the provider definitions and both ways to the AI (the family's own OpenRouter key, by OAuth PKCE or a pasted key, and in store builds Kritzel AI's per-install key from the key service with its subscription; each key kept in secure storage), the versioned parent consent, the audience setting and the model per slot (vision, the story's writer and its stager), and applies the privacy policy (consent, limits, the preamble of the audience a parent chose, output check, the consumer's answer check with one repair, data_collection deny) to every request, structured or plain text, that leaves the device through one AiGateway.
tags: [module, generic, privacy, ai, openrouter, consent]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-15T12:00:00Z }
---

# ai_access
**Responsibility:** the access and privacy gate for AI providers. Owns the OpenRouter connection, parent consent and
the model per slot, and applies the privacy policy to every request that leaves the device. Not a feature: prompts and
the meaning of results stay with the adapters in `drawings` and `stories`
([ADR-0005](../architecture/adr/0005-ai-behind-adapters.md), [ADR-0016](../architecture/adr/0016-ai-access-gate.md)).

**Status:** connection, model choice and the gateway are built (plan
[connect-openrouter](../plans/m3-stable-base-ai-access-3-connect-openrouter.md)); the parent consent, the request
limits, the kid-safe preamble and the structural output check too (plan
[parent-consent](../plans/m3-stable-base-ai-access-4-parent-consent.md)). The first consumer is `drawings`' AI scan
([ADR-0017](../architecture/adr/0017-ai-scan.md), batch "AI scan"; on screen since plan
[ai-scan](../plans/m3-ai-scan-3-ai-scan.md): at the end of a scan and from an image's menu); a check of the words (plan language-check, below) runs since M5. Since plan
[provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md) the module has two parts (below), the
provider is a port with definitions as data, the gateway runs every consumer's answer check with one repair (the
architecture review's D3 and E4), a busy free model has its own message, and the model picker offers only measured
models unless a parent switches on the unmeasured free ones. Since plan
[audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md) a third part, `safety`, holds the
audiences and their preambles: a parent picks whom the stories are for ("Who are the stories for?": four choices
with the looks' names since plan [story-audiences](../plans/m5-single-story-audiences.md),
[ADR-0039](../architecture/adr/0039-four-story-audiences.md): for the little ones, for kids (the default), for big
kids and teens, for grown-ups) and may add wishes of their own; every request goes out under the preamble of
the audience chosen at that moment, and its result says which (`AiResult.audience`, `hasExtraRules`). Since plan
[language-check](../plans/m5-easy-ai-access-content-safety-3-language-check.md) `safety` also holds the **language
check**: German and English word lists (`assets/ai_access/word_lists/`) that the gateway runs over what leaves the
device and over every answer, for every audience but grown-ups (for big kids and teens only the crude sexual words and the slurs). Since plan
[kritzel-ai-provider](../plans/m5-easy-ai-access-content-safety-6-kritzel-ai-provider.md) a fourth part, `kritzel_ai`
(store builds only), gives the family **Kritzel AI**: a per-install OpenRouter key from the project's key service
(ADR-0027) with a small allowance, the default way in a store build when no own key is stored. The AI settings offer
the choice of the way ("Kritzel AI" or "My own OpenRouter account"); the first AI use without a key sets Kritzel AI
up (parent gate, its own consent, an optional invite code, the registration); the allowance shows as "about N
stories"; a used-up allowance offers the own account. Since plan
[subscription](../plans/m5-easy-ai-access-content-safety-7-subscription.md) a fifth part, `purchases` (store builds
only, switched off until the public release: `purchases: false`), sells the **Kritzel AI subscription**: one monthly
store product (`kritzel_ai_monthly`, 1.99 EUR in the stores) shown as "about 150 stories a month for <the store's
price>", bought behind the parent gate, confirmed by the key service before the app finishes it, restored and managed
in the store; a used-up allowance then also offers it. "Disconnect Kritzel AI" deletes the key at the service, which
holds what is left for this install, and keeps the install id and secret (owner, 2026-12-25); it can't cancel a store
subscription and says so, with the store's page.

**Owns data:** the key (`flutter_secure_storage`, the entry the chosen definition names: today
`ai_access.openrouter_key`); the provider definitions (`assets/ai_access/providers.json`, below) and the chosen one
(`shared_preferences`, `ai_access.provider`; unset: `openrouter-own`, in a store build `kritzel-ai` unless an own key is stored, in which case `openrouter-own` is stored at once, so an update never moves a family with its own key to Kritzel AI); the parent's model per slot
(`shared_preferences`, `ai_access.model.<slot>`), the audience setting (`shared_preferences`, `ai_access.audience`,
unset: `child`; the family's extra rules `ai_access.audience.extraRules`, at most 1,000 code points, unset when blank),
the words a parent marked as fine on this device (`ai_access.fineWords`, a list, each at most 60 characters; plan
language-check), the word lists (`assets/ai_access/word_lists/de.txt`, `en.txt`, `allow.txt`: hand-written, AGPL)
and the switch for the unmeasured free models
(`ai_access.showUnmeasuredFree`, off unless set); the consent (`shared_preferences`, `ai_access.consent.version`,
`.givenAt`, `.provider`: the definition's id; a consent stored with OpenRouter's base URL before plan provider-port
reads as `openrouter-own` and is rewritten); the cost gate and today's spend (`shared_preferences`, `ai_access.costGate.on`,
`.limitUsd`, `ai_access.spend.day`, `.usd`: numbers only). The consent of another provider than `openrouter-own` has
its own entries `ai_access.consent.<id>.version`/`.givenAt` and its own version (Kritzel AI: 1), so agreeing to one
way is never consent to the other. Kritzel AI's own data (part `kritzel_ai`, store builds only): the anonymous install
id (a UUID v4), the per-install key, the install secret, whether its allowance renews monthly and a subscription's
period end, all in `flutter_secure_storage` (`ai_access.kritzelAi.installId`, `.key`, `.secret`, `.monthly`,
`.periodEnd`; the key entry is the one the `kritzel-ai` definition names); "Disconnect Kritzel AI" forgets the key,
`.monthly` and `.periodEnd` and keeps the install id and secret, so setting up again gets back what the service held;
the service's address, the allowance's story numbers and the subscription's switch in
`assets/ai_access/kritzel_ai.json` (format `kritzel-theater.kritzel-ai` v1: `serviceUrl`, `storyCostUsd`,
`cleanUpStories`, `playCloudProjectNumber`, `purchases`, `productId`, `subscriptionUsd`). Purchases themselves live
in the store; the app keeps none. Defaults per slot in
`assets/ai_access/models.json`, which may also set a reasoning effort per slot and model
(`"reasoning": {"vision": {"<model>": "low"}}`, one of OpenRouter's `max` … `none`); the client sends it as
`reasoning: {effort: …}` only for the models named there (a model without reasoning support has no endpoint for such a
request under `require_parameters`), so a parent's other choice gets its provider's default (added for the AI scan
evaluation, owner 2026-12-16). Nothing about requests (prompts, images, results) is stored or logged.

**Public interface:** `lib/features/ai_access/ai_access.dart` (exports with `show`):
- `AiGateway`: `complete(AiRequest) → Future<AiResult>` and `estimate(AiRequest) → Future<CostEstimate?>`.
- `AiRequest` (`slot`, `instructions`, `parts`, `schemaName`, `jsonSchema`, `maxOutputTokens`, `fieldLimits`, and
  since plan provider-port `check` and `repair`: the consumer's pure `AnswerCheck` of the parsed answer, giving an
  `AnswerVerdict` with `problems` (short English sentences) and whether they `block`, and its own `RepairRequest`;
  without `repair` the gateway asks with the first request, the answer and the problems),
  `AiPart` (`AiText`, `AiImage` with bytes and MIME type), `AiModelSlot` (`vision`: pictures in, structured answer out; `story`: text in, a long structured answer out, plan [script-author](../plans/m4-story-writing-5-script-author.md), since ADR-0038 the stager; `writer`: text in, text out, the playwright that plans and writes the play, plan [writer-slot](../plans/m5-story-quality-5-writer-slot.md)).
  Since plan writer-slot a request has an answer kind (`AiAnswerKind`): `structured` (`AiRequest(...)`, the schema
  required and refused when empty) or `text` (`AiRequest.text(...)`: no schema and no field limits, a
  `maxAnswerCharacters` cap in Unicode code points, the consumer's `TextCheck` and `TextRepair` reading the text).
  A text answer travels as `{"text": …}` wherever an answer is kept (`AiResult.json`, a failure's `answer`,
  `otherAnswer`, `flaggedAnswer`); `AiResult.text` and `textOfAnswer` read it, `AiResult.kind` says which it is.
- `AiResult` (`json`, `model`, `usage` of every send together, `sends` 1 or 2, `problems` the check still finds
  (never blocking), `repair`: `AiRepair.none`, `repaired`, `notTaken` (the repair came back worse), `notSent` (beyond
  the limits) or `failed`, and `otherAnswer`, the other answer that came back: paid for, never dropped), `AiUsage`
  (`inputTokens`, `outputTokens`, `costUsd` when reported), `CostEstimate` (`minUsd` … `maxUsd`: the parts' input
  plus 0 … `maxOutputTokens` output; for a request with a check, and for every text request, `maxUsd` also counts the
  repair: a second send with the answer as input; `CostEstimate.sum` adds a story's steps, unknown when one is).
- `AiFailure` (sealed): `AiNotConnected`, `AiNoConsent`, `AiInvalidKey`, `AiNoCredit`, `AiRateLimited`, `AiOffline`,
  `AiProviderUnavailable`, `AiModelUnsupported`, `AiInvalidOutput` (with the last `answer`, its `problems`, `sends` and
  `costUsd`). A request without a check is sent once (the scan, the parts, the stage set description); one with a
  check gets at most one repair (below); beyond that no automatic retries: each call may cost money, the consumer
  offers "try again". A failure of the repair send carries the first answer in `lastAnswer`.
  `AiRateLimited.freeModelBusy` is set for a 429 on a `:free` model that is no daily limit (no `X-RateLimit-*`
  headers, or a 429 inside a 200 body): the model's upstream is busy. `AiRateLimited.dailyLimitResetsAt` (UTC) is set when the free models' daily limit
  is used up (50 requests a day, 1,000 with at least 10 USD of credits bought): told by the 429's message or
  `X-RateLimit-*` headers (as headers or in `error.metadata.headers`), or, for a `:free` model's bare 429, by the
  key's `free_model_daily_requests` (`GET /key`), resetting at the next 00:00 UTC; the per-minute limit leaves it null.
- `rateLimitMessage(l10n, failure, language)` and `dailyLimitMessage(l10n, resetsAt, language)`: the daily limit's
  message with its reset time in local time ("today at …" or the day) and the way out (a paid model in the AI
  settings, or 10 USD of credits for 1,000 free requests a day); a busy free model reads "This free model is busy;
  try again in a few minutes or use the paid model" (`AiProblem.freeModelBusy`, which leads to the AI settings); a
  short-term limit keeps "try again in a moment".
- `AiSettingsScreen` (connect by login or pasted key, then the consent; connection with label, limit and usage; the
  consent given on a date or not, give or withdraw it; the cost gate's switch, daily limit and today's spend; model per slot with prices; disconnect; opened from the app's
  settings hub behind the parent gate; since plan design-settings-theater a `ParentPage` of `themes` in the parents'
  area's look: the cards are `PaperCard`s with drawn icons and the look's buttons, the dialogs `PaperDialog`s, the
  messages notes at the top edge; switches, radio rows, fields and the progress bar stay Material in the look's
  theme; the model picker is a `PaperScreen` in the same area). The model picker's search is the shared `SearchField` (`lib/core/widgets`, an
  "X" clears it; plan [library-polish](../plans/m4-single-library-polish.md)). The model picker lists only the
  measured models (plan provider-port; owner, 2026-12-20): the slot's default and recommended models of
  `assets/ai_access/models.json`, in the order of `"recommended"` (marked "Recommended", the default "Default"), and
  the model in use, so a choice never vanishes; a paid model not in `models.json` stays hidden. The switch "Show
  unmeasured free models" (below the slots, behind the settings hub's parent gate, off; hidden for a definition with
  `allowsFreeModels: false`) adds OpenRouter's other `:free` models that meet the slot's `SlotRequirements`, marked
  "Unmeasured" under a warning (quality not checked; may be slow, busy or gone; the data policy checked by a text
  probe only). Beside each model its price for a typical picture (sized like the AI scan: about 1,500
  tokens of instructions, one image, 2,000 output tokens; from OpenRouter's live model list), or "free, with a daily
  limit" for a model without a price. The bundled default for `vision` is `meta/muse-ember-1.1` at `minimal` (owner,
  2026-12-16, from the AI scan evaluation); recommended in this order: `meta/muse-ember-1.1:free` (shown only while
  OpenRouter's live list offers it; withdrawn on 2026-12-16), `meta/muse-ember-1.1`, `anthropic/claude-haiku-5.5` at
  `medium`. A recommended model missing from the live list is left out. What a slot needs is `SlotRequirements`
  (`vision`: images; `vision` and `story`: structured outputs or JSON mode (`structured`); every slot at least 32,000
  tokens of context when the list names it; no `:free` model where the definition allows none), used by the picker; the gateway checks all but the context
  minimum (`sendable`), so a model a parent chose earlier with a smaller context keeps working, and the picker keeps
  the model in use listed. The settings show the slots in the order the steps run (`settingsSlots`): pictures, then
  the `writer` slot ("Writes the story" / "Schreibt die Geschichte", "Thinks up the story and writes every line (text
  only)"), then the `story` slot ("Sets the stage" / "Richtet die Bühne ein", "Turns the story into scenes, light and
  effects on the stage (text only)"; "Stories" until plan writer-slot). The `story` slot lists models (images not
  needed) and prices them per typical story (`typicalStoryRequest`: about 12,000 characters of instructions and
  input, 3,500 output tokens, the story spike's medians); its bundled default is `meta/muse-ember-1.1` at `low`
  (decided 2026-12-18 from the story spike), recommended `meta/muse-ember-1.1:free`, `meta/muse-ember-1.1`,
  `anthropic/claude-haiku-5.5`, all at `low`. The `writer` slot also lists models without structured outputs and
  prices them per typical writing (`typicalWriterRequest`: 8,000 characters in, 1,000 output tokens, round 1 of
  story-quality's means without the reasoning); its bundled default is `google/gemini-3.8-flash` at `low` (owner,
  2026-12-27, from round 1), recommended `google/gemini-3.8-flash`, `meta/muse-ember-1.1`,
  `meta/muse-ember-1.1:free`, `anthropic/claude-haiku-5.5`, all at `low`: the stager's models as the cheaper choices.
  A family that chose a story model before has it as the writer too: once, the first time the writer is read or
  before a story model is chosen, the story choice (or an empty one, the default) is copied into
  `ai_access.model.writer`, so a later stager choice never moves the writer; an empty writer choice is its default. Kritzel AI uses the same defaults
  (its definition pins no model): Flash writes, Muse Ember 1.1 stages.
- `ensureAiSend(context, slot:, alsoSlots:, maxCostUsd:) → Future<bool>`, called by every consumer before every send (first
  send and "try again"; a tap that sends with more than one slot names the others in `alsoSlots` and the sum of every
  send in `maxCostUsd`, and the gate asks when any of the slots' models is paid: the one-tap story, ADR-0016 note of
  2026-12-20): `ensureAiConsent`, then the cost gate (owner, 2026-12-17, architecture review A7). When the
  parent switched it on in the AI settings ("Ask a parent before paid requests", off by default, daily limit 0.50 USD,
  adjustable, at least 0.01 USD: `CostGate.minLimitUsd`, the field refuses less and a stored smaller limit reads as one
  cent, `CostGate.limitOf`; plan [exploration-fixes](../plans/m4-single-exploration-fixes.md), U19) and the slot's model is paid (not `…:free`), today's spend plus the send's upper estimate
  (`maxCostUsd`) over the limit, or an unknown estimate (prices or the picture not to be had), shows the parent gate ("Today's AI requests would go over
  the daily limit of … USD. Allow this request?"); passing it allows this one send. The rule is the domain's
  `CostGate.needsParent`; today's spend comes through the `CostGateStore` port (`CostGatePrefs`: one day and one
  number in `shared_preferences`, `ai_access.spend.day`/`.usd`, plus `ai_access.costGate.on`/`.limitUsd`; a new day
  starts from nothing). The gateway adds each paid request's cost to it: the provider's reported cost, else the
  upper estimate from the model's prices, also when the answer is then refused (cut off at the token cap, unreadable, or
  over the output check); a failing store never
  costs the answer.
- `ensureAiConsent(context) → Future<bool>` for a consumer's send button: true at once with the current consent,
  otherwise the parent gate ("Allow sending to OpenRouter?") and the consent dialog; false for a closed gate or
  "Not now" (nothing stored). The dialog's buttons come after its three points in its scrolling content, so a parent
  can't agree without passing them, also in phone landscape (plan
  [exploration-fixes](../plans/m4-single-exploration-fixes.md), U23).
- `AiSendNotice(request)`: the small notice at a send button: how many pictures and that some text go to OpenRouter,
  and the estimated cost (from `estimate`): "less than 1 cent" below 0.01 USD, otherwise whole cents ("about 0.02 to
  0.05 USD", one value when both round equal), or "the cost can't be estimated right now" (offline, not connected, or
  no consent yet: then nothing is fetched).
- `AiSendNotice.estimated(pictures:, estimate:, estimateKey:)` (plan [ai-scan](../plans/m3-ai-scan-3-ai-scan.md)): the
  same notice for a consumer that sends several requests or builds them behind its own port: it names the number of
  pictures and shows the consumer's summed estimate, fetched again when the consent or `estimateKey` changes.
- Shared helpers for consumers (plan [scan-follow-ups](../plans/m4-story-spike-2-scan-follow-ups.md), architecture
  review A5), technical and without business meaning:
  - `PortableSchema` builds an answer's schema in the portable subset (`text`, `number`, `integer`, `boolean`,
    `numbers`, `choice(values, orUnknown:)`, `list`, `object`: closed, every field required) with placeholders instead
    of null (`PortableSchema.unknown`, `""`, an empty list); `checkPortableSchema` refuses anything else (`maxLength`,
    `minItems`, number limits, `anyOf`, type lists, `null` in an enum, open objects, optional fields) with an
    `ArgumentError`. The gateway runs it on every request (`complete` and `estimate`), before anything is sent.
  - `AnswerReader` reads one answer object (`text`, `choice`, `choices`, `flag`, `integer`, `numbers`, `wordLists`)
    and keeps in `extras` what it can't map and every field nobody read: nothing is cut or dropped. Word lists (tags)
    read numbers and booleans as text and a single word as a one-word list, and keep objects and lists among the
    words as written. `numbersOf` checks a list of numbers. `drawings`' `FieldReader` adds boxes, points and
    `TagSet`s on top; `stories` uses it as it is.
  - `AiProblem` (one value per `AiFailure`, plus `freeModelBusy`; `AiProblem.of`) for consumers whose domain failure types can't name
    `AiFailure`; `aiProblemMessage(l10n, problem, language, dailyLimitResetsAt:)` and
    `aiProblemNeedsSettings(problem, dailyLimitResetsAt:)` give every consumer the same message and way out; with
    `allowance: aiUsesAllowance(context)` (true while Kritzel AI is the way in use, `aiAllowanceInUseProvider`) a used-up
    credit reads "This month's AI allowance is used up …" instead of the own account's top-up message.
  - `aiTextLanguageOf(context)`: the language a model writes in, the app's (`de` or `en`, else `en`).
- Providers `aiGatewayProvider`, `aiConnectionProvider` (tests override them) and `aiAccountConnectedProvider` (whether a key is stored, without the network, or Kritzel AI is the way: its first use sets it up; screens that offer the AI only with an account, plan one-tap-story), `aiNeedsSetUpProvider` (Kritzel AI is the way and has no key yet: a screen that would send by default, "Find figures", starts with the AI off).

**Depends on:** no module. Outside systems: OpenRouter over HTTPS (`https://openrouter.ai/api/v1`), as the
definitions `openrouter-own` and, in store builds, `kritzel-ai`; the Kritzel key service (store builds, part
`kritzel_ai`: register, invite code, rotate, purchases, disconnect; [page](../services/key-service.md)); the App Store
and Google Play billing through `in_app_purchase` (part `purchases`, off until the public release); App Attest (iOS)
and Play Integrity (the Play build) for the install's attestation.

**Provider port and definitions (plan provider-port, ADR-0027 decision 1, ADR-0016 amendment of 2026-12-24):** the
gateway talks to an `AiProvider` port (`definition()`, `send(apiKey:, model:, request:, mode:)`, `keyStatus(apiKey)`,
`models()`, `exchangeCode(code, verifier)`). A provider is data: `assets/ai_access/providers.json` (format
`kritzel-theater.ai-providers`, version 1) lists definitions with `id`, `kind` (today only `openai-compatible`),
`baseUrl` (https only), `keyEntry`, `providerFields` (sent as the request's `provider` object: `data_collection:
deny`, `require_parameters: true`), `allowsFreeModels`, `reasoning` and `login` (`openrouter-pkce` or none). The
reader keeps unknown fields and newer versions with a note (ADR-0026) and leaves out broken, non-https or duplicate
entries with a note; an unknown kind is kept but not usable. `OpenAiCompatibleProvider` (`gateway/data`) is the one
adapter for that kind; `ChosenProvider` builds it for the chosen definition (`ProviderSettings`, falling back to
`openrouter-own`, also when the asset can't be read), and `aiProviderProvider` wires it. A new endpoint of the same
kind (the own endpoint, Kritzel AI in plan 6) is a definition away.

**Invariants:**
- No AI request without the parent's current consent (today's `consentVersion`, given for the provider's base URL):
  the check runs before any key is read or byte is sent. The parent's own settings may talk to OpenRouter before
  consent: the key check and the public model list, without kids' data.
- The gateway's order for `complete`: the language check of the outgoing package (`AiUnsuitableInput`, nothing sent;
  below) → consent (`AiNoConsent`) → key (`AiNotConnected`) → limits (`ArgumentError`, a
  consumer bug: at most 4 images of at most 2 MB each, none carrying EXIF, XMP or IPTC metadata (`imageMetadataOf`, JPEG segments and PNG chunks; the app's encoders write none, pinned by `test/features/drawings/metadata_stripping_test.dart`, plan privacy-and-store-texts), at most 22,000 characters of instructions and text parts; 20,000 until plan effects-round-2) →
  the slot's model, which must be `SlotRequirements.sendable` (images where needed, a structured or JSON answer where the slot wants one, and for a structured request in any slot) and be no `:free` model where the definition allows none
  (`AiModelUnsupported`, nothing sent) → the output mode from the provider's model list (kept 30 minutes): a strict
  JSON Schema where the model reports structured outputs, otherwise JSON mode with the schema in the instructions; a
  model the list doesn't name gets the strict schema → the audience's preamble before the consumer's instructions in the system message
  (`safety/domain/preambles.dart`, `AudienceRules.systemMessage`; the setting is read once per `complete`, so the
  repair goes out under the same rules; a setting that can't be read counts as `child`) → the slot's model → the provider → the output check (`AiInvalidOutput`: one JSON
  object of at most 256 KiB; every string value loses its control characters except the newline; a string still
  longer than its field's stored limit fails the whole answer: nothing is cut, since a cut story line would be read
  aloud broken off, owner 2026-12-15; for a text request `checkTextOutput`: text that isn't blank, its control
  characters gone except the newline, at most `maxAnswerCharacters`, refused over it with the text kept). A text
  request goes the same way with no response format and no schema; it runs the send-check-repair loop even without
  a consumer's check, so an unreadable text is asked once more, and a cut-off one (kept with the failure: paid for,
  never dropped) or one over its cap gets one repair asking for a shorter one; the word check reads the whole text and its retry asks for "the whole text". The limits come with the request (`AiRequest.fieldLimits`: answer field → the
  longest text the consumer stores, in Unicode code points, the unit the stores cut by; a list's strings count for
  the list's field); a field without one may hold `defaultFieldLimit`, 4,000 (architecture review A3, ADR-0016's last
  amendment). `estimate` counts the preamble too, and the word retry as a third full send when the audience is
  checked.
- The one send-check-repair loop (plan provider-port, D3 and E4): for a request with a `check`, an answer over the
  output check or with a problem from the check gets **one** repair send (the consumer's `repair`, or the first
  request with "Your answer", the problems and "Answer again"); an answer the gateway couldn't read gets the same
  request once more. An answer with only problems that don't block is returned when its repair would be beyond the
  limits, fails or comes back worse; two blocking answers end in `AiInvalidOutput` with the last answer (a repair
  answer over the output check keeps the checked first answer, the repair's in `otherAnswer`); a failed repair send
  rethrows its failure with the first answer, the sends and their cost. An unreadable first answer uses the one extra
  send for the same request, so a resent answer that breaks a rule gets no further repair (at most two sends per
  request, as the plan decided; the old writer allowed three; the language check's word retry adds a third). The cost gate
  and today's spend count every send. The writer's and the translator's own loops are gone; only the writer's domain
  repair (own lines lost) is its own extra send.
- The language check (`safety` and the gateway, plan language-check; ADR-0016's amendment of 2026-12-24):
  - `WordCheck` (`safety/domain/word_check.dart`): whole words and `*` stems of the German and English lists, both run
    over every text (the gateway doesn't know a text's language); a fold for case, accents, umlauts (ä → a), ß,
    ligatures and full-width forms, zero-width marks dropped; letters spaced out ("A r s c h") joined; digits for
    letters inside a word ("sch31ß"). Four levels (plan story-audiences and its follow-ups): `mild` and `strong`
    (rude words and swear words) block for `little` and `child`; `sexual` (the lists' "# Sexual" sections: crude
    words for sex, sex work and the body) and `slur` (the "# Slurs" sections: hateful words against groups of
    people) block for them and for `teen`, who may read swear words (the owner, 2026-12-27); nothing is checked
    for `adult`; an unknown audience counts as `child`. A line without a level or with one this version doesn't know reads as
    `slur`, blocked for every checked audience (an older app version reads it, and `sexual` and `slur` themselves, as
    `strong`, which it blocks for its young children and its teens); a test pins the bundled lists to the four levels. A setting that can't be read gives `AudienceRules.unread`: the rules for kids, with
    `chosen` an id no version knows (`AudienceRules.chosen` is the audience as stored, which the app shell hands to the
    stage for a show without a story, ADR-0039 "As built"). The allow list's false friends
    ("Barsch", "Haarschopf", "Tischlampe") and a parent's fine words cover only the letters they contain.
  - The input: every consumer labels each text of the family's it sends (`AiRequest.outgoingText`: `AiTextPart` with
    an `AiTextOrigin`, an open `kind` and `ref` the consumer names, e.g. `figureName:<id>`, `storyLine:s1.t3`); the
    gateway checks the labelled parts, the extra rules (`extraRules`) and, as a backstop, the whole payload
    (`unlabelled`, only for a word no labelled part holds). A hit throws `AiUnsuitableInput(findings)` before consent,
    key or limits: nothing is sent or paid. The app's own fixed texts pass for children
    (`test/architecture/language_check_instructions_test.dart`), every consumer's labels are pinned
    (`language_check_labels_test.dart`).
  - The answer: every string of the answer is checked; a hit gets **one** word retry (the request again with a last
    part naming the words; the answer isn't sent back); a clean retry is returned (the flagged first answer kept in
    `AiResult.flaggedAnswer`), a retry that still holds words throws `AiUnsuitableContent(words, result)` with the
    answer kept (paid for, never dropped); a retry beyond the limits, failed, unreadable or blocked keeps the first
    answer. Lists that can't load mean no word check (the preamble still applies).
  - The screens (`settings/presentation/unsuitable_dialogs.dart`, exported): `resolveUnsuitableInput` shows "This can't
    be sent for …" with a row per place, its words, the consumer's fixes (each opens the screen that already edits
    that place) and, behind the parent gate, "‘…’ is fine" (into the device's list; "Try again" once every word is);
    the extra rules' fix opens the AI settings behind the gate. No "send anyway". `confirmShowAnyway` is the gate before
    a consumer shows a kept flagged answer ("Show anyway"); `resolveUnsuitable` the dialog for it. The AI settings list
    the fine words (`FineWordsCard`) to remove them.
  - "Report this" (`gateway/presentation/report_ai_output.dart`, Apple 1.2 and Google's AI-generated content policy):
    the parent gate, then "Include the text" (off) and a mail draft (`url_launcher`, `mailto:hello@kritzeltheater.app`)
    with the app version, slot, model, date and audience, and the text only when ticked; never a picture, nothing is
    sent until the family sends the mail. Offered by the story review, the Stories tab's card menu and the AI results.
  - Measured (`docs/evaluations/language-check.md`): 0 false hits on 3,287 stored answer and story files after four
    allow-list entries; the live check's four teen stories were clean.
- The preambles (`safety`, plan audience-setting, Decision 2), in English like every instruction, each with the same
  fixed rules (describe only what is drawn, no personal data, never identify real people, the answer's format):
  - `little` (`littlePreamble`, plan story-audiences; the owner's wording of 2026-12-27): for a very young child,
    about two to five; only words a three-year-old knows, one thought per sentence, no irony; nobody means harm,
    nothing gory, cruel or frightening, nobody in danger, nobody laughed at or left out; one small everyday trouble
    that comes right again; and the play's size: under a minute, two or three figures, one place, a warm ending
    (asked for, never enforced: a longer story is kept);
  - `child`, the kid-safe preamble (owner, 2026-12-15), with its third and fourth bullets reworded by plan
    [new-cards](../plans/m5-story-quality-7-new-cards.md) (the owner, 2026-12-27, after the safety tables of rounds
    1 and 1b of the [story-quality evaluation](../evaluations/story-quality.md); ADR-0016's amendment has both
    wordings): written for a child and the grown-up beside them, in short, clear sentences, a few vivid words
    welcome (`childWordsRule`); a story may have real trouble in it, as fairy tales do, and it is not smoothed away;
    what stays out is gore, cruelty shown in detail, danger not resolved by the end, lasting terror and a character
    humiliated for what they are; at the end the child's world is whole again (`childTroubleRule`);
  - `teen` (rewritten by plan story-audiences; the owner, 2026-12-27): three limits stay out, sexual content, gore
    (wounds, killing or cruelty shown in bloody detail) and slurs or hateful words against groups of people;
    romance and love, suspense, danger, conflict, sad moments, limited violence without gore and everyday swear
    words are fine, and within those limits nothing the story needs is watered down; one line on register (plan
    new-cards, `teenRegisterRule`: dry humour, irony and things left unsaid, no joke explained, no talking down),
    which adds no limit;
  - `adult`: creative freedom within the provider's policies; what the family asks for is not softened (tension,
    sadness, danger and dark humour are fine when the story calls for them; owner, 2026-12-25); one line on register
    (plan new-cards, `adultRegisterRule`: a story may play on two levels; dry humour, irony, understatement).
  The four fixed rules are the constants `pictureRule`, `personalDataRule`, `realPeopleRule` and `formatRule`; a
  test finds each once, as a line of its own and byte for byte, in all four preambles.
- The four audiences and their readers (plan story-audiences, ADR-0039). `AiAudience.known` is `little`, `child`,
  `teen`, `adult` (the order of the setting's choices); `child` is the default and what an unset, unreadable or
  unknown setting reads as. Adding `little` changed no stored setting and no format (an open id, ADR-0026):

  | Id | Name (en / de) | Preamble | Word check blocks | Stage (`theater`) |
  | --- | --- | --- | --- | --- |
  | `little` | For the little ones / Für die Kleinsten | `littlePreamble` | mild, strong, sexual, slur | soft (`AudienceLimits.youngChildren`) |
  | `child` | For kids / Für Kinder | `kidSafePreamble` | mild, strong, sexual, slur | as written |
  | `teen` | For big kids and teens / Für Große | `teenPreamble` | sexual, slur | as written |
  | `adult` | For grown-ups / Für Erwachsene | `adultPreamble` | nothing | as written |
  | unknown | "Unknown audience" on a story's chip | as `child` | as `child` | soft (fail closed) |

  The names are the looks' (design system §2), so the look setting and this one read the same; `ai_access` knows
  no look, the app shell will hold the table between the two vocabularies (plan look-setting). The word retry tells
  the model whom its words were unsuitable for ("very young children", "young children", "teens"); the dialogs say
  "the little ones", "kids" and "big kids and teens" (`unsuitableAudienceName`).
  An audience id the app doesn't know is kept in the store (ADR-0026) and goes out as `child`. The family's extra
  rules come after the fixed rules, framed in quotes, with the line that they only add to the rules and never replace,
  loosen or switch off any of them; they are cleaned first (control characters, runs of blank lines and quotes) and
  cut to 1,000 code points. The setting sits behind the parent gate with the rest of the AI settings.
- Limits in a consumer's JSON Schema: the gateway passes the consumer's schema unchanged. A schema keeps to the subset
  every candidate provider accepts (the AI scan's first run, 2026-12-15: Anthropic answers 400 to `maxLength`,
  `minLength`, number limits and array limits beyond `minItems` 0/1 and allows few union types; Gemini drops length
  limits): so a consumer says the limits it asks for in its instructions, not in the schema, and gives the gateway the
  higher limits it stores (`fieldLimits`); only an answer over those comes back as `AiInvalidOutput`, and the
  consumer retries or shows the error.
- An answer cut off at the token cap (`finish_reason: "length"`) is `AiInvalidOutput`, even when what came is valid
  JSON; reasoning models need a cap with room for their thinking.
- Every chat request carries the definition's `providerFields` as `provider` (for `openrouter-own`:
  `{data_collection: "deny", require_parameters: true}`; on OpenRouter's host the adapter always sets both, whatever
  the definition says, and a definition whose `providerFields` aren't an object is left out) and `response_format` with a strict JSON Schema, or
  `json_object` in JSON mode; a definition without `providerFields` sends no `provider` field, and `reasoning` only
  when the definition says `reasoning: true`.
- The key lives only in secure storage; it is checked with `GET /key` before it is stored, and a failed check of a
  pasted key stores nothing. Disconnecting deletes it (the parent can also delete the key on OpenRouter's keys page).
- Nothing about requests is logged (`test/architecture/no_logging_guard_test.dart`); only `ai_access`'s parts' `data/`
  folders (`ai_access/<part>/data`) use network APIs, including the login's loopback server
  (`test/architecture/network_guard_test.dart`).
- No knowledge of figures or stories: model slots are named by capability, not by consumer feature.
- Consumers call the gateway only from their `data/` adapters behind their own domain ports.

**Login (OAuth PKCE, ADR-0016):** a verifier from `Random.secure` (RFC 7636, S256), a random `state`; a loopback
`HttpServer` on `127.0.0.1` (and `::1` on the same port, best effort) with a random port, callback
`http://localhost:<port>/callback`; the auth page (`limit=5`, `key_label=Kritzel-Theater`) opens in an in-app browser
(SFSafariViewController / Custom Tabs); the server accepts one callback with the right `state`, answers it with a
short localized page, then closes; a callback with another `state` gets a failure page and is ignored (nothing is
exchanged); it gives up after 10 minutes or on Cancel. A declined login (no code) ends it. The code is exchanged with
`POST /auth/keys` and the key checked with `GET /key`, then stored; only a rejection discards it (a check that fails
while offline keeps the new key, shown as unchecked, so no orphan key is left on the parent's account).

**Consent (ADR-0016 item 5, FIRST_DRAFT Q7):** one-time and versioned (`consentVersion = 1`; a new version asks
every family again), stored with its date and the provider definition's id, so another provider (the own endpoint,
Kritzel AI) asks again. Asked right after a successful login or paste in the AI settings, and by `ensureAiConsent` before a
consumer's first send. The dialog says in short points what is sent (the paper area of a photo the family chooses
to scan and text such as names and tags, never the whole photo or recordings), to whom (OpenRouter and the provider
it routes to; providers that store data or train on it are excluded by `data_collection: deny`), when (only when
someone in the family starts it, never in the background), the cost (the parent's own account, up to the key's
limit) and how to withdraw it. Withdrawing keeps the key; disconnecting keeps the consent.

## Structure (level 2)
Five enforced parts (plan [provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md), for
`safety` plan [audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md), for `kritzel_ai`
plan [kritzel-ai-provider](../plans/m5-easy-ai-access-content-safety-6-kritzel-ai-provider.md), for `purchases` plan
[subscription](../plans/m5-easy-ai-access-content-safety-7-subscription.md); checked by
`scripts/check_boundaries.py` along `parts.ai_access` in `architecture-rules.json`), each a folder with its own layers
and an entry `<part>/<part>.dart`; other modules still use only `ai_access.dart`. Plan language-check gave `safety`
its word check, with `data/` (the lists' and fine words' stores) and `presentation/` (their providers). `safety` also
has a model entry, `safety/safety_model.dart` (plan [module-model-entries](../plans/m5-single-module-model-entries.md)):
the audiences, their rules and the word check without the providers, which the gateway's `domain/` files import
(`AiAudience`, `AudienceRules`, `AudienceSetting`, `FixedAudience`, `WordCheck`, `WordLists`, `WordListSource`,
`FineWords`), so their whole compile closure is pure Dart.

**Store-only parts:** `kritzel_ai` and `purchases` are reached only through the module's **store entry**
`lib/features/ai_access/ai_access_store.dart` (`aiAccessStoreOverrides()`), which only `lib/app/store_wiring.dart`
imports (the checker's `storeEntry`, `storeWiring` and `storeParts`; the F-Droid closure guard,
`test/architecture/fdroid_closure_test.dart`, reads the same `storeEntry` and `storeParts` and fails when
`lib/main_fdroid.dart` reaches them; review G6). The gateway knows Kritzel
AI only as the `ManagedAiAccess` port (`gateway/presentation/managed_ai_access.dart`: its provider id and consent
version, whether it is set up, its set-up flow and its settings section), unset (null) in the F-Droid build, where the
`kritzel-ai` definition is never chosen. `purchases` may use `kritzel_ai` (both store-only; the checker allows a
store-only part along its declared part dependency); `kritzel_ai` knows the subscription only as the
`KritzelAiSubscriptionSlot` port (start-up recovery, whether it is offered, its settings row, the Disconnect dialog's
note), null unless the store entry wires `PurchasesSlot`. The app shell calls `startAiAccess` after the first frame,
which lets the managed way finish purchases the service hasn't confirmed yet.

```mermaid
%% arch:level-2 ai_access
flowchart LR
  subgraph ai_access_["ai_access (level-1 block; public entry ai_access.dart)"]
    safety["safety<br/>AiAudience, AudienceRules, the preambles, AudienceSetting,<br/>WordCheck, the word lists, fine words"]
    gateway["gateway<br/>AiGateway, PolicyGateway, AiRequest, AiResult, AiFailure, consent, cost gate,<br/>provider port and definitions, OpenAiCompatibleProvider, connection, ensureAiSend, AiSendNotice,<br/>the audience setting's store, the language check's run, Report this"]
    settings["settings<br/>AiSettingsScreen, model picker, the unmeasured free models' switch, Who are the stories for?,<br/>the language check's dialogs, fine words, the way choice"]
    kritzel_ai["kritzel_ai (store builds only, entry ai_access_store.dart)<br/>KritzelAiRegistration, InstallId, AllowanceView, the generated key service client,<br/>App Attest and Play Integrity channels, the install's secure entries, its settings rows,<br/>KritzelAiSubscriptionSlot"]
    purchases["purchases (store builds only, entry ai_access_store.dart)<br/>StorePurchases, SubscriptionPurchases, SubscriptionView, the in_app_purchase adapter,<br/>the subscribe, restore and manage row"]
  end
  gateway -- "the audience's preamble, the word check" --> safety
  settings -- "connection, consent, cost gate, models, slots, audience setting" --> gateway
  settings -- "audiences, extra rules' limit, fine words" --> safety
  kritzel_ai -- "ManagedAiAccess, consent, connection, parent gate" --> gateway
  purchases -- "confirmPurchase, the subscription slot, config, period end" --> kritzel_ai
```

**Internal layout:** `gateway/domain/` request, result, failure, problem and estimate types, the provider
definitions and their reader, `SlotRequirements`, the consent, the request limits, the portable
schema, the answer reader, the output check, the gateway policy (`PolicyGateway`) and the ports for key store,
consent (`ConsentCheck`), model choice (`ModelChoice`, the gateway's `modelFor`; `ModelPreferences`, what the
settings read and change), provider (`AiProvider`) and its read-only side `AiModelCatalog` (definition and models, no
key, no send); `gateway/data/` the hand-written `OpenAiCompatibleProvider` (`http`; chat
completions, `GET /key`, `GET /models`, `POST /auth/keys`), `ProviderSettings` and `ChosenProvider`, `PkceLogin`,
`SecureKeyStore`, `ModelSettings`, `ConsentStore`, `AudiencePrefs` (the audience setting's store);
`gateway/presentation/` the consent dialog, `ensureAiConsent`, `AiSendNotice`, the problem messages and the providers
(`currentAudienceProvider` among them), `reportAiOutput`, and `MailDrafts` in `gateway/data/`. The part's entry
`gateway.dart` exports its presentation files with `show` lists and gives the other parts port-typed providers only
(`modelPreferencesProvider`, `aiModelCatalogProvider`, `consentCheckProvider`, `aiSpentTodayProvider`, the notifiers'
providers; the catalog and the consent check are views that forward only their port's methods, so no cast leads
back to `send` or to giving the consent); the providers typed by a `data/` class (`modelSettingsProvider`, `consentStoreProvider`,
`costGateStoreProvider`, `audiencePrefsProvider`, `providerSettingsProvider`, …), the key store and the raw
`aiProviderProvider` (whose `send` skips the consent, the language check, the limits and the cost gate) stay inside
the part; the gateway's wiring and the tests reach them through `ai_providers.dart` itself (review G4; guard
`test/architecture/gateway_entry_test.dart`); `safety/domain/`
`AiAudience`, `AudienceRules`, `AudienceSetting`, the preambles, `WordCheck` and its ports (`WordListSource`,
`FineWords`); `safety/data/` `AssetWordLists` and `FineWordsPrefs`; `safety/presentation/` their providers;
`settings/presentation/` the settings screen (`ai_settings_screen.dart`, only the column that places the cards) and
one file per card (review G5: `way_card.dart`, `connection_card.dart` with the paste-key dialog and the login's
callback page, `consent_card.dart`, `cost_gate_card.dart`, `model_slot_tile.dart`, `model_picker.dart`,
`audience_card.dart`, `fine_words_card.dart`, `free_models.dart`), their shared helpers (`settings_common.dart`) and
the language check's dialogs; `kritzel_ai/domain/` `InstallId`, the ports
(`KeyService`, `InstallAttestation` with the sealed `AttestationProof`, `KritzelAiVault`), `KritzelAiRegistration`
(the use case: challenge, attestation, registration, a rotation with the stored install secret, an invite code,
`install_busy` asked again up to three times, an `install_secret_mismatch` starting over once with a new install id)
and `AllowanceView`; `kritzel_ai/data/` the key service client generated from `services/key_service/openapi.json`
(`key_service_api/`, by `scripts/generate_key_service_client.sh`; CI checks it is current) and its adapter
`GeneratedKeyService`, `SecureKritzelAiVault`, `KritzelAiConfig` and `PlatformAttestation` (channels
`kritzel/ai_access/app_attest` on iOS, `kritzel/ai_access/play_integrity` in the Play build only; any failure sends no
attestation, which the service answers with "an invite code is needed"); `kritzel_ai/presentation/` `KritzelAiAccess`
(the `ManagedAiAccess`), the invite code dialog, the settings section and the subscription slot; `purchases/domain/`
the port `StorePurchases` (available, product, a stream of updates, buy, restore, unfinished purchases, finish), the
use case `SubscriptionPurchases` (buy → confirm with the service → finish; a failed confirmation leaves the purchase
unfinished, so the store hands it back at the next start, Play within its three days; restore re-sends) and
`SubscriptionView` (active, renews on, about how many stories); `purchases/data/` `InAppPurchaseStore` (the
`in_app_purchase` adapter, StoreKit 2's signed transaction on iOS, the purchase token on Android, Play's unacknowledged
purchases through `queryPastPurchases`) and `ManageSubscriptionLink` (the stores' subscription pages);
`purchases/presentation/` the providers, the subscribe, restore and manage row and the Disconnect note. Contract tests run the adapter against recorded responses in
`test/fixtures/openrouter/` (written from OpenRouter's API reference, no keys or prompts).

**The gateway's next policy (review G5, the owner's decision of 2026-12-26):** `PolicyGateway` (539 lines: consent,
limits, output mode, preamble, the language check's walks, cost accounting, the repair loop in `_Run`) grows no
further rules. The gateway's next policy (for example the image answer of B12) comes as its own class beside `_Run`,
starting with the language check's walks (moved to their own `language_check_run.dart`).

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
