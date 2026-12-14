---
type: Module
title: ai_access
description: The access and privacy gate for AI providers - owns the OpenRouter connection (OAuth PKCE or a pasted key, kept in secure storage), parent consent and the model per slot, and applies the privacy policy to every request that leaves the device through one AiGateway.
tags: [module, generic, privacy, ai, openrouter]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T23:00:00Z }
---

# ai_access
**Responsibility:** the access and privacy gate for AI providers. Owns the OpenRouter connection, parent consent and
the model per slot, and applies the privacy policy to every request that leaves the device. Not a feature: prompts and
the meaning of results stay with the adapters in `drawings` and `stories`
([ADR-0005](../architecture/adr/0005-ai-behind-adapters.md), [ADR-0016](../architecture/adr/0016-ai-access-gate.md)).

**Status:** connection, model choice and the gateway are built (plan
[connect-openrouter](../plans/m3-stable-base-ai-access-3-connect-openrouter.md)); consent follows with plan
[parent-consent](../plans/m3-stable-base-ai-access-4-parent-consent.md). Until then the gateway refuses every request
with `AiNoConsent`, so nothing leaves the device. The kid-safe system prompt and the output check come with the
consumers (batch "AI scan", M4).

**Owns data:** the OpenRouter key (`flutter_secure_storage`, one entry); the parent's model per slot
(`shared_preferences`, `ai_access.model.<slot>`); consent state (plan 4). Defaults per slot in
`assets/ai_access/models.json`. Nothing about requests (prompts, images, results) is stored or logged.

**Public interface:** `lib/features/ai_access/ai_access.dart` (exports with `show`):
- `AiGateway`: `complete(AiRequest) → Future<AiResult>` and `estimate(AiRequest) → Future<CostEstimate?>`.
- `AiRequest` (`slot`, `instructions`, `parts`, `schemaName`, `jsonSchema`, `maxOutputTokens`), `AiPart` (`AiText`,
  `AiImage` with bytes and MIME type), `AiModelSlot` (`vision`; `text` joins in M4).
- `AiResult` (`json`, `model`, `usage`), `AiUsage` (`inputTokens`, `outputTokens`, `costUsd` when reported),
  `CostEstimate` (`minUsd` … `maxUsd`: the parts' input plus 0 … `maxOutputTokens` output).
- `AiFailure` (sealed): `AiNotConnected`, `AiNoConsent`, `AiInvalidKey`, `AiNoCredit`, `AiRateLimited`, `AiOffline`,
  `AiProviderUnavailable`, `AiModelUnsupported`, `AiInvalidOutput`. No automatic retries: each call may cost money,
  the consumer offers "try again".
- `AiSettingsScreen` (connect by login or pasted key, connection with label, limit and usage, model per slot with
  prices, disconnect; opened from the app's settings hub behind the parent gate).
- Providers `aiGatewayProvider`, `aiConnectionProvider` (tests override them).

**Depends on:** no module; OpenRouter over HTTPS (`https://openrouter.ai/api/v1`).

**Invariants:**
- No AI request without the parent's current consent: the check runs before any key is read or byte is sent. The
  parent's own settings may talk to OpenRouter before consent: the key check and the public model list, without
  kids' data.
- Every OpenRouter chat request sets `provider: {data_collection: "deny", require_parameters: true}` and
  `response_format` with a strict JSON Schema; a base URL other than OpenRouter's gets no `provider` field.
- The key lives only in secure storage; it is checked with `GET /key` before it is stored, and a failed check of a
  pasted key stores nothing. Disconnecting deletes it (the parent can also delete the key on OpenRouter's keys page).
- Nothing about requests is logged (`test/architecture/no_logging_guard_test.dart`); only `ai_access/data` uses network
  APIs, including the login's loopback server (`test/architecture/network_guard_test.dart`).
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

**Internal layout:** `domain/` request, result, failure and estimate types, the gateway policy and the ports for key
store, consent, model settings and provider; `data/` the hand-written `OpenRouterClient` (`http`; chat completions,
`GET /key`, `GET /models`, `POST /auth/keys`), `PkceLogin`, `SecureKeyStore`, `ModelSettings`; `presentation/` the
settings screen, the model picker and the providers. Contract tests run the client against recorded responses in
`test/fixtures/openrouter/` (written from OpenRouter's API reference, no keys or prompts).

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
