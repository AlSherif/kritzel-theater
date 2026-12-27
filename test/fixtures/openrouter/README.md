# OpenRouter recorded responses

Contract fixtures for `lib/features/ai_access/gateway/data/open_ai_compatible_provider.dart` (ADR-0005, ADR-0016). They are
written by hand from OpenRouter's API reference, not captured from a paid call, and hold no keys, prompts or
images. Sources, read on 2026-12-14:

- `chat_completion.json`, `chat_completion_error_200.json`: API reference "Chat completion"
  (`https://openrouter.ai/docs/api-reference/chat-completion`), usage accounting
  (`https://openrouter.ai/docs/use-cases/usage-accounting`: usage with `cost` is always included) and errors
  (`https://openrouter.ai/docs/api-reference/errors`: errors during generation come with status 200 and an
  `error` object).
- `chat_completion_text.json` (plan writer-slot, 2026-12-27): a plain-text answer (a request without
  `response_format`), shaped like `chat_completion.json` with the play's text as the message content; the
  usage is round 1's mean of a Gemini 3.8 Flash plan-and-play call (docs/evaluations/story-quality.md), the
  text is made up.
- `key.json`: "Get current API key" (`https://openrouter.ai/docs/api-reference/api-keys/get-current-key`),
  trimmed to the fields the app reads plus a few it ignores.
- `models.json`: "List models" (`GET https://openrouter.ai/api/v1/models`, public, no key), five entries
  shaped like the real list of 2026-12-14 (ids, modalities, supported parameters and prices as listed there;
  descriptions shortened): a vision model with an image price, one without, a text-only model, a vision
  model without structured outputs, and a router with variable prices (-1).
- `auth_keys.json`: OAuth PKCE (`https://openrouter.ai/docs/use-cases/oauth-pkce`): `POST /api/v1/auth/keys`
  answers `{key}`; the key here is a placeholder.
- `error_*.json`: the error shape `{error: {code, message, metadata?}}` with the documented status codes (`error_403.json`: a used-up key limit, which OpenRouter reports as 403);
  `error_400_unsupported.json` and `error_404_no_endpoints.json` are the answers for a model that can't take
  the request's parameters (with `provider.require_parameters`).
- `error_404_free_withdrawn.json`: captured on 2026-12-16 from a one-line text request (no image) to
  `meta/muse-ember-1.1:free`, whose free endpoints were withdrawn that day; the account id OpenRouter adds
  (`user_id`) is left out.
