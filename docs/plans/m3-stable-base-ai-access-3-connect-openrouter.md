---
type: Plan
title: "M3 · Stable base & AI access · 3/4 · Connect OpenRouter (with ADR-0016)"
description: "ADR-0016 for the AI access gate and the first half of it - the parent connects their own OpenRouter account by OAuth PKCE with a localhost return address served inside the app (or pastes a key), the key lives in secure storage, a model per generic slot is chosen from OpenRouter's list, and the public `AiGateway` sends structured requests through a client built on a base URL, always with `data_collection: deny`, reporting tokens and cost; it refuses every request until plan 4 adds consent."
tags: [plan, ai_access, openrouter, oauth, pkce, secure-storage, adr, m3]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-14T17:00:00Z }
contract_version: 3
plan_id: connect-openrouter
milestone: M3
batch: "Stable base & AI access"
revision: 2
mode: detailed
baseline: fdfe8e1
---
# M3 · Stable base & AI access · 3/4 · Connect OpenRouter (with ADR-0016)

Ticket: none. TASKS.md, M3: "Connect OpenRouter (OAuth PKCE, paste-a-key fallback, secure storage)". Batch plan 3
of 4 (M3 "Stable base & AI access"). Mode **detailed**: the first code in `ai_access`, a public interface every
later AI feature uses, new dependencies, a secret, a login flow with a local server, native manifest changes.

## Outcome and scope
- **Outcome:** in the settings (behind the parent gate) a grown-up opens "AI (OpenRouter)" and either **connects**
  (OpenRouter's login opens in an in-app browser, the parent signs in with their own account and approves a key with
  a suggested 5 USD limit, the app comes back connected) or **pastes a key**. The screen shows the connection (key
  label, limit, used), lets the parent pick the **model per slot** (for now the `vision` slot the AI scan will use) with prices, and
  **disconnect**. Other modules get one public `AiGateway.complete(AiRequest)`; in this plan it refuses every request
  with `AiFailure.noConsent` (plan 4 adds consent), so nothing can leave the device yet.
- **Acceptance:** tests below; `checks` and the full `platform` matrix green (native change); owner's device check
  (pending): connect on an Android phone and an iPad by login and by paste, see limit and usage, disconnect.
- **Non-goals:** consent, the kid-safe system prompt and the output check (plan 4); an own endpoint's settings
  (batch 2, last plan; the client already takes a base URL); any consumer (the AI scan, batch 2); a model evaluation
  (batch 2 picks the default from measurements; this plan sets a first candidate).

## Repository and architecture
- `lib/features/ai_access/`: only the barrel `ai_access.dart` and empty `domain/`, `data/`, `presentation/`.
  Module page `docs/modules/ai_access.md`; ADR-0005 (ports in domains, adapters in consumers, `ai_access` the gate,
  hand-written client tested against recorded responses). Allowed deps: `drawings → ai_access`, `stories →
  ai_access`; `ai_access` depends on nothing (`architecture-rules.json`). Domain rules forbid `flutter`, `http`,
  `flutter_secure_storage`, `shared_preferences` in `domain/`.
- `lib/app/app.dart`: the settings button opens `VoiceSettingsScreen` behind `confirmByParent`
  (`lib/core/widgets/parent_gate.dart`).
- `test/architecture/network_guard_test.dart`: network APIs only in `lib/features/ai_access/data/`; its regex lacks
  `HttpServer`.
- `android/app/src/main/AndroidManifest.xml`: no `INTERNET` permission (Flutter adds it only to the debug
  manifest), so a release build can't reach OpenRouter today.
- Login facts (OpenRouter docs `docs/use-cases/oauth-pkce`, read 2026-12-14): auth URL
  `https://openrouter.ai/auth?callback_url=…&code_challenge=…&code_challenge_method=S256` with optional `key_label`,
  `limit` (USD, prefilled, the user can change it), `expiration`, `state` (returned on the callback); exchange
  `POST https://openrouter.ai/api/v1/auth/keys` with `{code, code_verifier, code_challenge_method: "S256"}` → `{key}`;
  code valid 10 min, single use; documented callbacks are `https://` and `http://localhost:<any port>`. An app address
  (`kritzeltheater://openrouter`) is not documented, and the owner's test (2026-12-14) ended on the OpenRouter homepage
  without a redirect, so the app serves a **localhost** callback.

### ADR-0016 (binding content; T1 writes it)
`docs/architecture/adr/0016-ai-access-gate.md`, title "ADR-0016: The AI access gate: one gateway, OpenRouter login
through a localhost callback, consent before any request", status **accepted** with the owner's approval of this
batch. Context: ADR-0005; FIRST_DRAFT decisions 1, 6, 7 and Q7; the owner's answers of 2026-12-14 (localhost
callback after the app-address test, 5 USD suggested limit, a base URL for a later own endpoint). Decision:
1. **One public gateway** `AiGateway.complete(AiRequest) → AiResult` for every task; consumers build prompts and
   map results (ADR-0005). The request carries the task, the consumer's instructions, text and image parts, a JSON
   Schema and an output cap; the result carries the parsed JSON object, the model used and the usage (tokens, cost
   in USD when the provider reports it). Failures are typed (`AiFailure`), never raw HTTP.
2. **Provider behind a base URL:** the client speaks the OpenAI-compatible chat-completions format against a
   configurable base URL (`https://openrouter.ai/api/v1` now; an own endpoint later, same gateway and consent).
   OpenRouter-only fields (`provider.data_collection: "deny"`, usage accounting) are added only for OpenRouter.
3. **Login:** OAuth PKCE (S256) with `state`; the app listens on a random port on the loopback addresses only, the
   callback is `http://localhost:<port>/callback`, the server lives only while one login waits (at most 10 min) and
   answers one request; the auth page opens in an in-app browser (SFSafariViewController / Custom Tabs). Fallback:
   paste a key. A pasted or received key is checked with `GET /key` before it is stored.
4. **Storage:** the key only in `flutter_secure_storage`; model per slot and consent state (plan 4) in
   `shared_preferences`; nothing about requests is logged or stored (a guard test).
5. **Consent before any request** (implemented in plan 4): a one-time parent consent with a version number; a
   request without the current consent fails before anything is sent; each send is started by the family (never in
   the background) and the consumer shows a short notice with the estimated cost.
6. **Models are configuration, per generic slot:** `ai_access` knows model *slots* named by capability (`vision`:
   image and text in, structured JSON out; `text` joins in M4), never consumer features such as "scan" or "story"
   (ADR-0005: the gate knows nothing about figures or stories); a consumer names the slot in its request. Defaults per
   slot in `assets/ai_access/models.json`, overridden by the parent's choice; the picker offers OpenRouter models
   that fit the slot (for `vision`: image input and structured outputs).
7. **Boundary:** consumers use `AiGateway` only in their `data/` adapters, behind ports their own domain defines
   (`drawings` e.g. a scan port); no consumer domain imports `ai_access`. The barrel exports only the request,
   result, usage, estimate and failure types, `AiModelSlot`, `AiGateway`, the settings screen and the providers (plan
   4 adds `ensureAiConsent` and `AiSendNotice`); the client, the login, the key store, the model settings and the
   consent check stay private. Which bytes a consumer may send (only the cropped paper area, Q7) is the consumer's
   rule; the gateway enforces consent, limits and the provider settings.
Options rejected: an app-address callback (not accepted by OpenRouter in the owner's test); an `https://` callback on
`kritzeltheater.app` with app links (needs the website and the Apple team set up, and still falls back to the browser
when the link isn't verified); the headless "copy the code" mode (clumsy for parents; paste-a-key covers the
no-browser case). Consequences: `ai_access/data` may open a loopback server (network guard updated); the gateway is
the one place to test privacy rules; a stale OpenRouter key shows as "reconnect".

### Interfaces (binding shape; names may be refined, documented in the module page)
```dart
// domain/ (pure Dart)
enum AiModelSlot { vision }              // `text` joins in M4 (story writing)
sealed class AiPart {}                   // AiText(String text), AiImage(Uint8List bytes, String mimeType)
final class AiRequest { AiModelSlot slot; String instructions; List<AiPart> parts;
  String schemaName; Map<String, Object?> jsonSchema; int maxOutputTokens; }
final class AiUsage { int inputTokens; int outputTokens; double? costUsd; }
final class AiResult { Map<String, Object?> json; String model; AiUsage usage; }
sealed class AiFailure implements Exception {}  // notConnected, noConsent, invalidKey, noCredit, rateLimited,
                                                // offline, providerUnavailable, modelUnsupported, invalidOutput
abstract interface class AiGateway { Future<AiResult> complete(AiRequest request); }
abstract interface class ConsentCheck { Future<bool> hasCurrentConsent(); }  // plan 3: always false
final class CostEstimate { double minUsd; double maxUsd; }  // from model prices: parts + 0 … maxOutputTokens
// gateway extra: Future<CostEstimate?> estimate(AiRequest request)
```
- `presentation/`: `AiSettingsScreen` (connect, paste key, connection state, model per slot, disconnect), Riverpod
  providers `aiGatewayProvider`, `aiConnectionProvider`; the barrel exports exactly what ADR-0016 item 7 lists, with
  `show`. `ConsentCheck` is internal (not exported).
- `data/`: `OpenRouterClient` (`http`; `POST /chat/completions` with `response_format: {type: json_schema,
  json_schema: {name, strict: true, schema}}`, `provider: {data_collection: "deny", require_parameters: true}`,
  `usage: {include: true}`; `GET /key`; `GET /models`), `PkceLogin` (verifier from `Random.secure`, challenge with
  `crypto`, loopback `HttpServer`, `state` check, exchange), `SecureKeyStore`, `ModelSettings`. HTTP status mapping:
  401/403 → `invalidKey`, 402 → `noCredit`, 429 → `rateLimited`, 5xx and timeouts → `providerUnavailable`,
  `SocketException` → `offline`, 400 naming an unsupported parameter → `modelUnsupported`, unparsable content →
  `invalidOutput`. No automatic retries (each call may cost money; the consumer offers "try again").

```mermaid
sequenceDiagram
  actor P as Parent
  participant S as AiSettingsScreen (new)
  participant L as PkceLogin + loopback server (new)
  participant B as In-app browser
  participant O as OpenRouter
  participant K as Secure storage (new)
  P->>S: Connect
  S->>L: start (verifier, state, port)
  L->>B: open /auth?callback_url=http://localhost:port/callback&limit=5&key_label=Kritzel-Theater&state=…
  B->>O: sign in, approve key
  O-->>B: redirect to localhost callback (code, state)
  B->>L: GET /callback?code&state
  L-->>B: "Connected – back to the app" page, then the browser closes
  L->>O: POST /api/v1/auth/keys (code, verifier)
  O-->>L: key
  L->>O: GET /api/v1/key (check)
  L->>K: store key
  S-->>P: connected: label, limit, used
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| Callback | localhost loopback server | app address not accepted in the owner's test; documented by OpenRouter | owner 2026-12-14 |
| Suggested limit | `limit=5` (USD), `key_label=Kritzel-Theater`, no expiration | small enough that a mistake stays cheap; the parent can change it on the page | owner 2026-12-14 |
| New dependencies | `http`, `crypto`, `flutter_secure_storage`, `url_launcher` (all BSD-3-Clause, no Play Services) | allowlisted licences; `scripts/check_licenses.sh` must pass | planner, CLAUDE.md allowlist |
| Gateway refuses until plan 4 | `ConsentCheck` that is always false in production | nothing leaves the device before consent exists, even between the two PRs | planner |
| `data_collection: deny` here | in every OpenRouter request body from the first commit | a hard rule; cheaper than adding it later | CLAUDE.md hard rules |
| Model slots | generic slots (`vision` now, `text` in M4) instead of feature tasks | keeps consumer features out of the gate; a new consumer reuses a slot | architecture check 2026-12-14 |
| Model defaults | `assets/ai_access/models.json` (slot → model id); first candidate for `vision` picked by the executor from `GET /models`: image input, `structured_outputs` supported, low price; recorded with the reason in the notes | "model names are config"; batch 2's evaluation replaces it by measurement | FIRST_DRAFT decision 7, planner |
| Settings hub | the settings button opens a small `SettingsScreen` in `lib/app` (Voices, AI) behind the existing parent gate | two settings areas now; one gate for both | planner |
| Recorded responses | JSON fixtures written from OpenRouter's API reference (source noted in the fixture folder's README), no keys or prompts | no paid call needed in CI; the owner's device check exercises the real API | ADR-0005, planner |

## Tasks
### T1 — ADR-0016 and docs
- Write `docs/architecture/adr/0016-ai-access-gate.md` from the binding content (frontmatter as ADR-0015's, tags
  `[adr, ai, privacy, openrouter, oauth, consent, accepted]`); ADR index; `docs/architecture/architecture.md` §8
  (privacy: consent and the gateway), §9 (ADR-0016 line), §11 if a risk applies (key loss, OpenRouter changing the
  login); `docs/modules/ai_access.md` (status, public interface, data, invariants).
- Doc drift found by the architecture check (2026-12-14), fixed here because this plan adds the settings hub to the
  shell: architecture §4 and `CLAUDE.md` "Project specifics" (Stack, Outside the modules) name `go_router` and
  on-device speech-to-text as used, though neither is a dependency yet: mark them "planned" (router when the app
  needs deep links or many routes; speech-to-text with the M4 prompt screen); architecture §5 app shell row and the
  doc comment of `KritzelTheaterApp` (`lib/app/app.dart`): "router" and "about" as planned (about: M5), the settings
  hub as built by this plan (Voices, AI). Check: docs validator conformant.

### T2 — Domain and client
- Paths: `lib/features/ai_access/domain/*.dart`, `lib/features/ai_access/data/{open_router_client.dart,
  secure_key_store.dart, model_settings.dart, …}`, `assets/ai_access/models.json` (+ `pubspec.yaml` assets), `pubspec.yaml`
  / `pubspec.lock` (the four dependencies), `test/features/ai_access/` (unit and contract tests with
  `package:http/testing.dart` `MockClient`), `test/fixtures/openrouter/` (+ README with sources).
- Tests: request body (schema, strict, `data_collection: deny`, `require_parameters`, usage, image as base64 data
  URL, the model of the task); usage and cost parsed; each HTTP status mapped; the gateway fails with `noConsent`
  without any HTTP call while `ConsentCheck` is false; `notConnected` without a key; `estimate` from model prices
  (with and without image price); base URL honoured (a non-OpenRouter base URL gets no `provider` field).
- Network guard: add `HttpServer` to the regex. New `test/architecture/no_logging_guard_test.dart` for all of `lib/`
  (the crosscutting rule in architecture §8; `lib/` has no such call today): no `print(`, `debugPrint(`,
  `dart:developer` import or `developer.log`; a plain `log(` only if not `math.log(` (comments ignored).

### T3 — Login and key
- Paths: `data/pkce_login.dart`, `data/secure_key_store.dart`, presentation provider wiring;
  `android/app/src/main/AndroidManifest.xml` (`INTERNET` permission; `<queries>` for `android.support.customtabs
  .action.CustomTabsService` as `url_launcher` documents); iOS: nothing expected (loopback needs no ATS exception for
  the in-app browser; add `NSAllowsLocalNetworking` only if a device run shows it is needed).
- Behavior: verifier/challenge per RFC 7636; `state` random and checked (mismatch → error, no exchange); server on
  `127.0.0.1` and `::1` (same port, best effort for IPv6), one request, then closed; 10 min timeout and a Cancel
  button; the callback page is a minimal localized HTML "Connected – you can go back to the app"; the in-app browser is
  closed with `closeInAppWebView()` where supported; key exchanged, checked with `GET /key`, stored. Paste: trimmed,
  checked with `GET /key`, stored. Disconnect: key deleted, a hint that the key can also be deleted on OpenRouter's
  keys page.
- Tests: PKCE vectors (RFC 7636 appendix B), state mismatch, timeout, callback without code (denied), exchange error
  codes (400/403/405), server closed afterwards (a second request fails), key check failure keeps nothing stored.
  `PkceLogin` takes the browser opener as a function so tests drive the callback with a real loopback HTTP request.

### T4 — Settings screens
- Paths: `lib/features/ai_access/presentation/ai_settings_screen.dart` (+ widgets), `lib/app/settings_screen.dart`
  (new hub), `lib/app/app.dart` (settings button → hub), `lib/core/l10n/app_{en,de}.arb`.
- Behavior: states "not connected" (Connect, Paste a key), "waiting for OpenRouter" (Cancel), "connected" (label,
  limit, used, model per slot with a price estimate per image where available, Disconnect), "key no longer valid"
  (Reconnect). Model picker: OpenRouter's list filtered as decided, searchable, the default marked; offline → the
  stored choice stays, a message. Big touch targets; German and English.
- Tests: widget tests at phone and tablet sizes, portrait and landscape, both languages, for each state (fake
  gateway/connection providers); hub opens both screens.
- Integration: `integration_test/ai_settings_test.dart`: home → settings (parent gate) → AI → paste a key (fake
  provider override, no network) → connected → choose a model → disconnect; screenshots `ai-settings-<state>-<locale>`.

### T5 — TASKS and log
- `TASKS.md`: tick "Connect OpenRouter" and its doc-drift line. `docs/log.md` entry. `document-with-okf` impact check.

### T6 — Delivery
Branch `feat/connect-openrouter`. CLAUDE.md batch pipeline (PR, `/code-review` medium, CI green, merge commit,
close-out onto the next plan's branch `feat/parent-consent`). The PR lists the owner's pending device check.

## Verification
- Local gates from CLAUDE.md "Build & test" (format, analyze, `flutter test` incl. both guards, boundaries, SPDX,
  docs validator) and `scripts/check_licenses.sh` (dependencies changed).
- CI: `checks`; full `platform` matrix (manifest and pubspec are native changes).
- Owner (pending, needs the owner's OpenRouter account; no paid call): connect by login and by paste on an Android
  phone and an iPad, limit 5 USD shown, a model chosen, disconnect; recorded in this plan's notes by the next session.

## Authority
Edits to the paths in T1–T5, adjacent tests, generated files and l10n. Agreed extensions (owner batch approval,
CLAUDE.md "Batch pipeline"): **dependencies** `http`, `crypto`, `flutter_secure_storage`, `url_launcher` at current
stable versions via `flutter pub add` (licence check must pass; any transitive licence outside the allowlist: stop and
ask); **external reads:** OpenRouter's public docs and `GET https://openrouter.ai/api/v1/models` (no key, no data
sent) to pick the first model candidate and write fixtures; **no call with a key and no paid call**; **external runs:**
GitHub Actions on this branch and PR; **VCS and remote:** branch `feat/connect-openrouter`, commits, push, one PR to
`main`, CI status reads, merge with a merge commit after green `checks` and `platform`, local branch deletion, `main`
pull, prune, the next plan's local branch for the close-out; **judgement** as in the batch pipeline. No force push,
no push to `main`, no accounts, no secrets in the repo. Stop if: OpenRouter's docs now contradict the login facts above
(e.g. localhost callbacks removed). Blocking questions: none.

## Review
Revision 1 — self-reviewed by the planning session; approved by the owner 2026-12-14.
Revision 2 — after the owner-requested architecture check (`isaqb-software-architect`, 2026-12-14): generic model
slots instead of feature tasks, the barrel's exact exports and the consumer rule (ADR-0016 item 7), a lib-wide
no-logging guard, the defaults file under `assets/ai_access/`, the doc drift on router, speech-to-text and about (T1); approved by the owner 2026-12-14.

## Execution notes (nonbinding)
- Start 2026-12-14: worktree `kritzel-theater-next`, branch `feat/connect-openrouter` = `origin/main` 6727163 (after the baseline fdfe8e1: plan 1 ci-hardening PR #67, plan 2 native-crash PR #73 with OpenCV moved to `drawings/data/imaging/`, drift 2.36.0 PR #72; none touches `ai_access`, `lib/app` settings or the manifest) plus the two local notes commits closing plan 2; working tree clean before the first edit. OpenRouter's docs re-read (OAuth PKCE, `GET /key`, errors, provider routing): the login facts hold (localhost on any port, `limit`, `key_label`, `state`, exchange 400/403/405, 10 min).
- T1 done: ADR-0016 (`docs/architecture/adr/0016-ai-access-gate.md`) and the ADR index; architecture §4 (`go_router` and speech-to-text planned), §5 (app shell row: settings hub built, router and about planned; `ai_access` row), §8 (AI access and consent, the no-logging guard, the parent gate guards the hub), §9, §11 (key and login risk); `CLAUDE.md` "Project specifics" (Stack, Outside the modules); `docs/modules/ai_access.md` rewritten with the planned interface (refined after T4 if names change). Decision: the `KritzelTheaterApp` doc comment changes with the hub in T4 (same file). OKF validator conformant.
- T2 done: dependencies via `flutter pub add`: `crypto` 3.0.8, `flutter_secure_storage` 11.2.0, `http` 1.7.0, `url_launcher` 6.3.3 (new transitive: the plugins' platform packages, `ffi_leak_tracker`, `win32`); `scripts/check_licenses.sh` passes (BSD-3-Clause, MIT, Apache-2.0, BSD-2-Clause). Domain (`ai_request`, `ai_result`, `ai_failure` with one subclass per failure, `ai_model` with `estimateCost`, `ai_ports`, `policy_gateway` with `NoConsentYet`), data (`open_router_client`, `secure_key_store`, `model_settings`), `assets/ai_access/models.json`, fixtures + README, 25 unit/contract tests; network guard gains `HttpServer`; new `no_logging_guard_test.dart` (with a pattern self-test; `lib/` was already clean). Decisions: (1) first `vision` candidate `google/gemini-3.1-flash-lite` (from `GET /models` 2026-12-14: image input, `structured_outputs` and `response_format`, 0.25/1.50 USD per million tokens in/out, stable id without preview suffix, among the cheapest current Gemini models with vision; batch 2's evaluation replaces it). (2) No `usage: {include: true}` in the body: OpenRouter's usage-accounting page (2026-12-14) says usage with `cost` is always included and the parameter is deprecated without effect. (3) `estimate` returns null without consent (it would fetch `GET /models`: no request before consent, quality goal 1); plan 4 may revisit. (4) OpenRouter's `pricing.image` is "cost per image input" without a unit and often equals the token price, so an image is estimated as the higher of that price and 1500 assumed input tokens; a `request` price is added. (5) 403 refined: "limit/credit" → `AiNoCredit`, moderation/guardrail → `AiProviderUnavailable`, else `AiInvalidKey`; 404 "no endpoints found" (from `require_parameters`) → `AiModelUnsupported` like the 400; errors inside a 200 body are mapped too. (6) The key on iOS uses `first_unlock_this_device` (no iCloud Keychain, no device migration). Checks: `flutter test test/features/ai_access test/architecture` pass, `flutter analyze` clean, boundaries 0, SPDX 0.
- T3 done: `data/pkce_login.dart` (RFC 7636 verifier/challenge, 16-byte `state`, loopback `HttpServer` on 127.0.0.1 plus ::1 on the same port when free, random port, one callback answered then closed, 10 min timeout, `cancel()`), `data/in_app_browser.dart` (`LaunchMode.inAppBrowserView`, `closeInAppWebView` where `supportsCloseForLaunchMode`), `domain/ai_connection.dart` (`AiConnectionState`: disconnected, waiting, connected with optional key info, rejected; `LoginFailure`; `AiConnectionService`: check before store, trim, disconnect), `presentation/ai_providers.dart` (client, key store, model settings, consent, browser, gateway, connection notifier); Android manifest: `INTERNET` and the `<queries>` for Custom Tabs plus https `VIEW`; iOS unchanged (checked on the simulators in the delivery). Decisions: the callback page is written and flushed before the servers close (otherwise a forced close could cut it off); other paths (e.g. `/favicon.ico`) get a 404 and don't end the login; a declined login (`error` in the callback) counts as `denied`; the browser's `VIEW https` query added beside Custom Tabs as url_launcher documents it for the fallback. Checks: 13 new tests (`pkce_login_test` with real loopback requests, `ai_connection_service_test`) pass, analyze clean, boundaries 0, guards pass.
- T4 done: `presentation/ai_settings_screen.dart` (`AiSettingsScreen`: states not connected / waiting (Cancel) / connected (label, limit, used; offline: "couldn't be checked") / key rejected (Connect again); paste dialog with an obscured field; disconnect dialog with the keys-page hint; one card per slot with the model, a "Default" chip and "about X per picture" (`estimateCost` of a typical request: one image, ~500 tokens of instructions, 1000 output tokens); the model picker: vision-capable models cheapest first, searchable, default marked, offline message), `aiModelsProvider`, `aiSlotModelProvider`; `lib/app/settings_screen.dart` (hub: Theater, AI) and `app.dart` (settings button → hub, tooltip "Settings", doc comment: router and about planned); barrel exports exactly ADR-0016 item 7; 49 strings in `app_en.arb`/`app_de.arb`. Tests: `ai_settings_screen_test.dart` (each state at phone and tablet sizes, portrait and landscape, en and de; paste, rejected key, failed login, disconnect, model picker at two sizes, offline, USD format), `ai_connection_notifier_test.dart` (real notifier and service with a fake OpenRouter and a browser that calls the real loopback callback; cancel; paste and disconnect; the wired gateway refuses), `test/app/settings_screen_test.dart` (hub opens both screens, 4 sizes × 2 languages), `app_test.dart` and the integration tests `voice_settings_test`/`speaker_cues_test` go through the hub; new `integration_test/ai_settings_test.dart` (en and de; real secure storage, fake OpenRouter; screenshots `ai-settings-{disconnected,connected,models}-<locale>`). Decisions: `InAppBrowser` is a plain class so tests can fake it; amounts as "USD" with 2–6 decimals by size (`formatUsd`); `pageBack` doesn't find the back button in German with `material_ui`, so the hub test taps `BackButton`. Checks: `flutter test` 1203 passed, format clean, analyze clean, boundaries 0, SPDX 0.
- T5 done: `TASKS.md` "Connect OpenRouter" and its doc-drift line ticked; `docs/log.md` entry; `document-with-okf` impact check by hand over the bundle (grep for settings, OpenRouter, consent, key, model, router, speech-to-text): the module page already matches the code (names as built), architecture §3/§5 diagrams unchanged (no new module, dependency or external system; secure key storage was already in the context view), glossary gains "Settings and AI" (settings hub, AI (OpenRouter), key, model slot); no other module page affected. OKF validator conformant (2 tolerated warnings).
- `/code-review` medium on the branch (before the first push): 6 findings plus a nit, all confirmed and fixed: (1) the model picker used `ref`/`pop` after an await without a `mounted` check → checked, `maybePop`; (2) a key fresh from the login exchange was dropped when `GET /key` failed for a temporary reason, leaving an orphan key on the parent's account → the login path keeps the key unless the check rejects it (shown as connected, unchecked); (3) an `Error` (not `Exception`) during login or paste left the screen on "waiting" → the notifier catches everything and restores the state; (4) any request to `/callback`, even with a wrong `state`, ended the login → a wrong-`state` callback gets a failure page and is ignored, the login keeps waiting for the real redirect (`LoginError.stateMismatch` removed; still no exchange; ADR-0016 item 3 and the module page say so); (5) the paste dialog could be dismissed while the key was checked, hiding a rejection → not dismissible, `PopScope` while checking; (6) `estimate` threw when the defaults lacked a slot → returns null, `complete` documents the `StateError`; nit: the "no request before consent" comment now says that the parent's settings (key check, public model list, no kids' data) may talk to OpenRouter, also in the module page's invariants. Tests added for (2), (3), (4), (6). `flutter test test/features/ai_access test/app/settings_screen_test.dart test/architecture` 99 passed, analyze clean.
- Local gates on 4e995e2: `dart format` clean (279 files), `flutter analyze` no issues, `flutter test` 1206 passed, `check_boundaries.py` 0 violations, `check_spdx.py` 0 missing, `check_licenses.sh` passed (T2; no dependency change since), OKF validator conformant; `build_runner` not run (no drift change). `origin/main` still 6727163.
- Delivery (T6): intent: push `feat/connect-openrouter` (with the two notes commits closing plan 2) and open the PR to `main`.
- Delivery: pushed e259026; PR #74 opened: https://github.com/AlSherif/kritzel-theater/pull/74 (`feat(ai_access): connect OpenRouter by PKCE login or a pasted key`, body via pr-summary, links at e259026). Runs: CI 49407641709, Platform 49407641564 (Android phone and tablet; iOS skipped as intended). These notes stay local until the next code push.
- Checks on PR #74 (head e259026): CI 49407641709 `checks` pass; Platform 49407641564 `platform` pass (Android phone 29m45s, tablet 33m55s; iOS skipped as intended), green on the first run. Local iOS (native change, CLAUDE.md "Targets"): full suite of 15 files on the iPhone 18 Pro (`pick_simulator.py phone`) and iPad Pro 13-inch (M5) (`tablet`) simulators, iOS 27.2: all pass (iPhone 43–176 s per file, iPad 38–255 s); `ai_settings_test` passes with the real secure storage; its iPhone run had started before the review fixes and passed again on the final code (58 s). Simulators shut down. PR body updated with the results. Pending: merge (coordinator), close-out onto `feat/parent-consent`, the owner's device check (Android phone and iPad: login, paste, 5 USD limit and usage, model, disconnect).
- Merge: PR #74 green on the first run (Platform 49407641564: Android phone and tablet pass, iOS skipped as intended; CI 49407641709 pass); still merged cleanly after `main` gained PR #71 (material_ui 1.13.0); merged with a merge commit as c9f8f3f by the coordinator, 2026-12-15.
- Done: `ai_access` connects OpenRouter by PKCE login or a pasted key (secure storage, model per slot, `AiGateway` with no request before consent, ADR-0016), settings hub and AI settings screen; merged as PR #74 (c9f8f3f). Pending manual acceptance: the owner's device check with their own OpenRouter account on an Android phone and an iPad. Not to be resumed.
- Manual acceptance (owner, 2026-12-15): device check passed on the owner's iPhone (release build): PKCE login with the 5 USD limit prefilled, limit and usage shown, model chosen, disconnect, pasted key. Still open: a real Android phone (none at hand) and an iPad.
