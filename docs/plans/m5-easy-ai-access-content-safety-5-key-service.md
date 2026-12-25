---
type: Plan
title: "M5 · Easy AI access & content safety · 5/8 · The key service"
description: "Fifth plan of the batch (ADR-0027): the minimal key service in services/key_service (AGPL, TypeScript on Cloudflare Workers with D1): register an anonymous install (random install id, App Attest or Play Integrity, an invite code in the beta), create one OpenRouter key per install with a guardrail and a limit through the management API, return it once with an install secret, rotate it on a re-registration, redeem an invite code later; D1 tables for installs, invites, the purchase ledger (used by plan 7) and a daily counter; abuse limits; no request bodies or IP addresses kept. OpenRouter, Apple and Google are behind ports with fakes until the owner opens the accounts (owner step e); nothing is deployed. The OpenAPI spec is generated from the code and checked in CI; the service gets its CI job, its docs page and the deployment view (architecture §7). 0 USD."
tags: [plan, key-service, cloudflare, workers, d1, typescript, openapi, ai_access, privacy, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: key-service
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 5/8 · The key service

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 5 (the report's plan line 2). Inputs:
[ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md); [easy AI access](../evaluations/easy-ai-access.md)
("Key handling and abuse", "Recommended architecture", the architecture check I1–I8); decisions 2, 4 and 9 (owner,
2026-12-21: invite codes with about 1 USD a beta family a month, an account balance of about 20 USD without auto
top-up, a 10-credit starter for public installs; Cloudflare Workers, the service in this repository); decision 11 as
clarified (no `:free` models on Kritzel AI keys, **decided 2026-12-21**: "The rest as recommended"). Mode **detailed**: a second deployable,
a new process boundary with a contract, secrets, money and abuse.

**When and where:** after plan 4 is merged; worktree `../kritzel-theater-next`, branch `feat/key-service`. It adds the
new top-level folder `services/` (decided by the owner in decision 9, "the service in this repository … `services/`").
It touches no app code.

## Outcome and scope
- **Outcome:** `services/key_service/` builds, tests and generates its OpenAPI spec locally and in CI.
  - `POST /v1/installs` registers an install and returns its OpenRouter key once.
  - `POST /v1/installs/{installId}/invite` redeems an invite code for an existing install.
  - `GET /v1/health` answers.
  - The purchase routes (plan 7) have their ledger table ready.
  - Every outside system is a port with a real adapter and a fake.
  - Nothing is deployed: the deploy is the owner's step with the owner's Cloudflare account (owner step e), described
    in the service's runbook.
- **Acceptance** (`npm test` with the Workers test pool on Miniflare, local only):
  - register with a valid invite code → 201 with a key, an install secret and the allowance; the fake provisioner got
    one create with the guardrail id and the limit;
  - the same install id again with the install secret → the old key is deleted and a new one returned (a lost key
    recovers);
  - without the secret → 409;
  - register without attestation and without an invite → 403;
  - with a valid attestation (fake verifier) → the 10-credit starter (`STARTER_USD`, default 0.05);
  - over the daily cap of new keys → 429;
  - an invite code used up or expired → 410;
  - a used invite code on another install of the same family within `max_uses` → accepted;
  - no route writes an IP address or a request body anywhere (schema test and a source test);
  - the generated `openapi.json` matches the committed one;
  - the licence check passes;
  - `python3 scripts/check_spdx.py` covers the service's sources.
- **Non-goals:**
  - no app code (plan 6);
  - no purchase verification or store notifications (plan 7);
  - no live call to OpenRouter, Apple or Google (owner step e first);
  - no deploy, no DNS, no Cloudflare account;
  - no admin UI (invite codes are made by a local script that prints SQL or calls `wrangler d1 execute`, run by the
    owner).

## Repository and architecture
- **Stack** (decision 9 and the report's I3: Workers' own idiom, no server operations):
  - TypeScript (strict) on Cloudflare Workers;
  - routes with **Hono** and `@hono/zod-openapi` (the spec generated from the route definitions);
  - storage in **D1** (SQL migrations in `migrations/`);
  - tests with **Vitest** and `@cloudflare/vitest-pool-workers` (Miniflare, local D1);
  - **wrangler** for local dev and, later, the owner's deploy.
  - Licences must be MIT, BSD, Apache-2.0, ISC, Zlib or MPL-2.0 (checked, T5); anything else is the owner's stop.
  - `package-lock.json` committed, Node LTS pinned in `.nvmrc`.
- **Layout** (hexagonal in the Workers idiom, small):

```
services/key_service/
  src/index.ts            Hono app, routes (OpenAPI definitions), wiring from env
  src/domain/             install, allowance and invite rules (pure: limits, caps, rotation)
  src/ports.ts            KeyProvisioner, AppAttestVerifier, PlayIntegrityVerifier, Clock, Store
  src/adapters/           openrouter.ts (management API), d1.ts, app_attest.ts, play_integrity.ts
  migrations/0001_init.sql
  test/                   route tests with fakes, domain tests, privacy tests
  openapi.json            generated, committed
  wrangler.toml           bindings, observability off, no secrets
  scripts/                spec.ts, check_licenses.mjs, make_invites.ts
```

- **The API (v1)**, JSON over HTTPS. Install-scoped calls authenticate with `Authorization: Bearer <install secret>`
  and, in the store builds when the install attested, an App Attest assertion header (iOS).

```text
POST /v1/installs
  { installId: uuid, platform: "ios" | "android",
    attestation: { kind: "appAttest", keyId, attestationObject, challenge } | { kind: "playIntegrity", token } | { kind: "none" },
    inviteCode?: string }
  201 { openRouterKey, installSecret, allowance: { kind: "invite" | "starter", limitUsd, resets: "monthly" | "never" } }
  403 no attestation and no invite · 409 install known, secret missing or wrong · 410 invite used up or expired
  429 daily cap of new keys · 503 OpenRouter unreachable (nothing stored)
POST /v1/installs/{installId}/invite   { inviteCode }  → 200 { allowance } | 410
GET  /v1/health → 200 { ok: true, version }
GET  /v1/challenge → 200 { challenge }   (App Attest's one-time challenge, kept 5 minutes in D1, then deleted)
```

- **Data (D1), nothing else:**
  - `installs(install_hash PK, platform, secret_hash, attest_key_id, openrouter_key_hash, allowance_kind, created_day)`;
  - `invites(code_hash PK, allowance_usd, monthly, max_uses, uses, expires_day)`;
  - `invite_uses(code_hash, install_hash)`;
  - `ledger(transaction_id PK, install_hash, product, kind, period_end_day, amount_usd, at_day)`: plan 7 writes it;
  - `new_keys(day PK, count)`;
  - `challenges(challenge PK, expires_at)`.

  Hashes are SHA-256 with a pepper from the host's secrets (`INSTALL_PEPPER`). Dates are days only. No IP address, no
  user agent, no body.
- **Limits on OpenRouter keys:**
  - invite keys: `limit = allowance_usd` (default 1.00 USD) with `limit_reset: "monthly"`;
  - starter keys: `limit = STARTER_USD`, no reset;
  - each key gets the guardrail `GUARDRAIL_ID`: the model allowlist is `models.json`'s non-`:free` defaults and
    fallbacks, the provider allowlist is set by the owner when creating it (owner step e, from the report's V2
    reasoning);
  - each key is named `kritzel-<first 8 of install_hash>`.
- **Abuse:**
  - `MAX_NEW_KEYS_PER_DAY` (default 200);
  - a starter only with a verified attestation;
  - invites with `max_uses` (default 3 devices per family);
  - a per-connection short-term limit through Workers' Rate Limiting binding (in memory at the edge, nothing stored);
  - the prepaid balance as the hard ceiling (no auto top-up; the owner's account setting).
- **Failure and consistency:**
  - OpenRouter is called before the D1 write;
  - if D1 fails after a key was created, the key is deleted again (best effort) and 503 returned;
  - a retried registration with the secret rotates, so the app never holds two live keys.
- **Privacy:**
  - `[observability] enabled = false` and no `console.*` outside `src/log.ts`, which logs only route, status and a
    duration;
  - a source test enforces this;
  - the privacy points go into plan 8's policy.
- **Secrets** (host only, never in the repository): `OPENROUTER_MANAGEMENT_KEY`, `GUARDRAIL_ID`, `INSTALL_PEPPER`; later
  (plan 7) the store keys. `wrangler.toml` holds only names and non-secret defaults.

```mermaid
flowchart LR
  app["app: ai_access (plan 6)"] -- "register, invite (HTTPS, generated client)" --> ks
  subgraph ks["services/key_service (new)"]
    routes["Hono routes + OpenAPI (new)"] --> dom["domain rules (new)"]
    routes --> ports["ports (new)"]
  end
  ports --> or[["OpenRouter management API"]]
  ports --> aa[["Apple App Attest root (verify locally)"]]
  ports --> pi[["Google Play Integrity decode API"]]
  ports --> d1[("D1: installs, invites, ledger (new)")]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Stack | TypeScript, Hono + zod-openapi, D1, Vitest with the Workers pool, wrangler | Decision 9 (Workers); Hono is the common Workers router with spec generation from code; Dart on Workers was rejected as against the platform's idiom (I3) | owner, isaqb |
| 2. The key handed out | Once at registration, with an install secret for later calls; a re-registration with the secret rotates the key | A key lost before it was stored must be recoverable without a second live key; the secret binds later calls to the install without an account | judgement |
| 3. Invite allowance | 1.00 USD a month (`limit_reset: monthly`, OpenRouter resets on the 1st UTC per its guardrail docs; the key reset date is V3, unverified, harmless for the beta), 3 devices per code, an expiry day | Decision 4 | owner |
| 4. Starter | 0.05 USD once, only with a verified attestation; none on F-Droid (it never registers) | Decision 4; farming bounded by attestation and the daily cap | owner |
| 5. No `:free` models | The guardrail's allowlist holds only paid model ids | Decision 11 as clarified (decided 2026-12-21): shared free limits, none passes the scan; free models stay with the own key | coordinator |
| 6. Attestation now | App Attest verified in the service per Apple's documented steps (CBOR attestation, the certificate chain to Apple's App Attest root, the nonce, the app id `TEAMID.app.kritzeltheater.kritzel_theater` from `APP_ID` config), tested with test vectors from a test CA; Play Integrity through Google's decode API behind the port, fake until owner step e (a Google Cloud project and a service account) | Both need the owner's accounts for a live check; the code and its tests don't | ADR-0027 |
| 7. Contract | `npm run spec` writes `openapi.json` from the routes; CI fails when it differs; the app's client is generated from it in plan 6 | CLAUDE.md "API contracts" | CLAUDE.md |
| 8. Services-only PRs | `classify_changes.sh` treats a change only under `services/` like docs for the device jobs (they don't touch the app); the `key-service` job in `ci.yml` runs on every PR that touches `services/` | Saves the ~35-minute device run for service changes | CLAUDE.md CI rules |
| 9. Deploy | Not in this plan and not in CI; a runbook in the service's page (wrangler login, D1 create, migrations, secrets, deploy, the custom domain `keys.kritzeltheater.app`); the owner runs it at owner step e | Accounts and money are the owner's (CLAUDE.md batch rules) | CLAUDE.md |

## Tasks
### T1 — Scaffold and domain
- `services/key_service/` with `package.json`, lockfile, `.nvmrc`, `tsconfig.json`, `wrangler.toml`, SPDX headers on
  every source (`// SPDX-License-Identifier: AGPL-3.0-or-later`, `-- …` in SQL); `src/domain/` rules (allowance per
  kind, daily cap, rotation, invite use) with unit tests; `scripts/check_spdx.py` covers `services/**/*.{ts,mjs,sql}`.
- Check: `npm ci && npm run typecheck && npm test` in `services/key_service`.

### T2 — Ports, adapters, D1
- `ports.ts`; `adapters/openrouter.ts` (`POST/PATCH/DELETE /api/v1/keys`, guardrail assignment; tested against
  recorded request shapes from OpenRouter's docs, no live call); `adapters/d1.ts` with `migrations/0001_init.sql`;
  `adapters/app_attest.ts` (with test vectors), `adapters/play_integrity.ts` (decode call shape; fake in tests).
- Check: `npm test`; a schema test that no table has a column named like `ip`, `agent` or `body`.

### T3 — Routes and the spec
- The four routes with zod schemas and OpenAPI metadata; error bodies `{ error: <code> }`; `scripts/spec.ts`;
  `openapi.json` committed; route tests for every Acceptance case with fakes.
- Check: `npm test`; `npm run spec && git diff --exit-code openapi.json`.

### T4 — Privacy and abuse tests, invite script
- Source test (no `console.*` outside `src/log.ts`, `observability` off in `wrangler.toml`); rate limiting binding
  declared; `scripts/make_invites.ts` (prints codes once and the SQL with their hashes; never stores codes in clear).
- Check: `npm test`.

### T5 — CI, licences, docs, delivery
- `ci.yml`: a `key-service` job (Node from `.nvmrc`, `npm ci`, typecheck, tests, spec check,
  `node scripts/check_licenses.mjs` against the allowlist), actions pinned by SHA, reported through `checks`;
  `classify_changes.sh` per Decision 8 (its self-test updated).
- Docs:
  - a page `docs/services/key-service.md` (what it stores and never stores, the API, the ports, the runbook with
    secrets and deploy, the invite script), linked from `docs/index.md`;
  - architecture §7 "Deployment view" (new): the app on devices, the key service on Cloudflare Workers with D1,
    OpenRouter, the stores, as a small diagram;
  - §3 table rows for the new external systems (OpenRouter's management API, App Attest, Play Integrity, Cloudflare);
    the context diagram stays as is until plan 6 connects the app;
  - §11 (risk: vendor dependence, the prepaid balance as the cap);
  - `CLAUDE.md` "Build & test" (the service's commands) and "Project specifics" (the service no longer "planned" once
    merged);
  - `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/kritzel-ai-provider`.
- Check: OKF validator (2 known warnings); boundary check 0; the PR's `checks` with the new job green.

## Verification
`npm test`, the spec check and the licence check in `services/key_service` locally and in CI; the app's gates (no app
change, so the device jobs skip per Decision 8 unless docs or app files changed). Deferred to owner step e: a deploy
and one live registration with a test invite against the project's OpenRouter organisation account (a key created,
its guardrail visible, then deleted: about 0 USD).

## Authority
Repository edits in `services/**` (new), `scripts/check_spdx.py`, `.github/**`, `docs/**`, `CLAUDE.md`, `TASKS.md`.
Agreed extensions: `npm ci` and package installs from the npm registry for the listed packages and their
dependencies, within the licence allowlist (a licence outside it is the owner's stop). No remote calls to OpenRouter,
Apple, Google or Cloudflare; no deploy; no account. VCS writes as the batch pipeline describes. Blocking questions:
none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: a second deployable
justified by a secret that may not live in the app; hexagonal in the Workers idiom; the spec from code; data
minimised to hashes and days). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: decision 11 (no `:free` models on Kritzel AI keys) marked as decided; the privacy plan is plan 8. No change of scope.

## Execution notes (nonbinding)
- Start 2026-12-25 on `feat/key-service` (from main `7ce5b434` with plan 4's three closing notes commits, kept); no
  uncommitted changes before the first edit. Planning baseline `e2b967d` predates the history rewrite; plans 1–4 touched
  no service code (plan 4 left `services/` alone), so nothing changes the design. Commit scope: `key_service` (the
  folder's name, like the module scopes).
- T1 done: `services/key_service/` (`package.json`, `package-lock.json`, `.nvmrc` 24, `tsconfig.json` strict,
  `wrangler.toml`, `vitest.config.ts`), `src/domain/rules.ts` (allowances, invite states, daily cap, rotation) and the
  use cases `register_install_use_case.ts` / `redeem_invite_use_case.ts` with `src/ports.ts`; `scripts/check_spdx.py`
  covers `services/**/*.{ts,mjs,sql}` (a header-less `.ts` was caught). Decisions: `@cloudflare/vitest-plugin` instead
  of `@cloudflare/vitest-pool-workers` (the plan's package is deprecated and renamed; same Miniflare pool, and its
  pinned old wrangler/miniflare carried known vulnerabilities, the successor has none: `npm audit` 0); Vitest 5,
  Hono 5, zod 4, TypeScript 7 (current majors that fit together); Node 24 LTS in `.nvmrc` (the machine's LTS; scripts
  run as `.ts` with Node's type stripping, no extra runner); no X.509 library: `@peculiar/x509` pulls `tslib`
  (0BSD, outside the allowlist), so a small DER reader in `src/adapters/x509.ts` does App Attest's chain check with Web
  Crypto (the shipped tree is MIT/ISC only); hashes are HMAC-SHA-256 with the pepper, separated by purpose (the plan's
  "SHA-256 with a pepper", done the keyed way); rotations are capped per install and month (`MAX_ROTATIONS_PER_MONTH`,
  default 1, two columns `rotated_month`, `rotations`) and a one-off allowance carries only what is left (OpenRouter
  counts usage per key, so an uncapped rotation would refill a monthly 1 USD each time up to the whole prepaid
  balance); rotations count toward the daily cap. Checks: `npm run typecheck` clean, `npm test` (rules) passed.
- T2 done: `src/adapters/` `openrouter.ts` (create with limit and `limit_reset`, guardrail assignment, a key without
  its guardrail deleted again; GET for `limit_remaining`; PATCH; DELETE with 404 as deleted), `d1.ts` (atomic
  reservations of the daily cap and invite uses, one-batch writes), `app_attest.ts` (Apple's steps against a root
  from config), `play_integrity.ts` (service-account JWT, decode call, verdict checks), `cbor.ts`, `x509.ts`,
  `secrets.ts`, `bytes.ts`; `migrations/0001_init.sql`; tests: adapter request shapes against a fake OpenRouter
  (shapes read from OpenRouter's API reference pages on 2026-12-25, documentation only, no API call), App Attest test
  vectors from a test CA made in the test (the valid case and each step broken once), Play Integrity with a fake fetch
  and a test service account, the schema test (exactly the planned tables, no column named like an address, agent,
  body, header, e-mail or name). Decisions: Apple's App Attestation Root CA is a `wrangler.toml` var
  (`APP_ATTEST_ROOT_CA`, empty until the owner sets it at deploy) instead of an embedded file, since fetching it from
  Apple was out of bounds; empty or broken it fails closed ("unavailable", no starter); the Play Integrity service
  account is a fourth host secret (`GOOGLE_SERVICE_ACCOUNT_JSON`); its decode call checks package, `PLAY_RECOGNIZED`,
  `MEETS_DEVICE_INTEGRITY`, a 10-minute freshness and takes the request's nonce, which must be one of the service's
  challenges (the plan's API has no challenge field for Play Integrity); the App Attest assertion header for later
  calls is not checked yet: it needs the attested public key and a counter, which the plan's data list doesn't hold,
  and the install secret already authenticates (follow-up for plan 6/7). `npm test` 63 passed, typecheck clean.
- T3 done: `src/app.ts` (the four routes with zod schemas and OpenAPI metadata, error bodies `{ error }`, 32 KB body
  limit, `Cache-Control: no-store`, the per-connection limit before every route but health), `src/index.ts` (the
  Worker: real adapters from env, missing secrets fail closed with 503), `scripts/spec.ts`, `openapi.json` (OpenAPI
  3.0.3, generated); tests: every acceptance case through the routes (`test/routes.test.ts`), the committed spec equals
  the generated one (`test/spec.test.ts`), the real Worker without secrets (`test/worker.test.ts`). Decisions: routes
  in `src/app.ts` and the wiring in `src/index.ts` (the plan had both in `index.ts`) so the spec and the tests build
  the routes without the Worker's env; OpenAPI 3.0.3 rather than 3.1 (wider Dart client generator support for plan 6);
  an unknown invite code answers 410 `invite_unknown` like a used-up or expired one (the plan lists 410 for those two;
  one status for "this code doesn't work" reveals nothing); the invite route answers 401 `unauthorized` for an unknown
  install or a wrong secret (the plan named only 200 and 410); error codes are an open string in the spec (ADR-0026:
  clients act on the status for codes they don't know); the rotated key keeps the install secret (the client sent it,
  the service keeps only its hash; a lost response can't lock the app out); with an invite, an App Attest
  attestation is optional and only its key id is kept when it verifies; Play Integrity or App Attest unreachable or not
  configured answers 503 (nothing stored). `npm test` 67 passed, typecheck clean.
- T4 done: `test/privacy.test.ts` (no `console` outside `src/log.ts`, the one log call passes only the route
  template, status and duration, the connection address is read only in `src/index.ts` to be hashed for the rate
  limiter, `[observability] enabled = false`, the `RATE_LIMITER` binding declared, no secret in `wrangler.toml`; a run
  that records every console line of a registration and an invite finds no install id, code, key, secret, address or
  user agent; a planted `console.log` in `d1.ts` made it fail), `scripts/make_invites.ts` with
  `test/make_invites.test.ts` (codes on stderr once, SQL with hashes only on stdout; a made code registers through the
  routes in any case, with or without dashes). Decisions: codes are 10 characters of Crockford base32 (50 random bits),
  shown as `XXXX-XXXX-XX`; the script prints the SQL for `wrangler d1 execute --file` rather than calling wrangler
  itself (it never needs the owner's Cloudflare login); the rate limiter's key is an HMAC of the address with the
  pepper, never the address (ADR-0027 allows the address in the short-term in-memory limit; hashing costs nothing).
  `npm test` 77 passed, typecheck clean.
- T5 done: `scripts/check_licenses.mjs` (shipped npm tree against the allowlist, SPDX expressions with OR/AND; the
  development tools are listed for information) with `test/check_licenses.test.ts`; `ci.yml` job `key-service`
  (setup-node v7.2.0 pinned by SHA, Node from `.nvmrc`, `npm ci`, typecheck, tests, spec diff, licences; its steps run
  when a pull request touches `services/`, always on `main`), and `checks` now `needs: key-service` with
  `if: !cancelled()` and a first step that fails unless key-service succeeded (a skipped required check would count
  as passed); `classify_changes.sh` treats `services/**` like docs, with a new self-test
  `.github/scripts/test_classify_changes.sh` (10 cases) run in `checks`. Docs: `docs/services/key-service.md` (new, with
  the runbook and the invite script) and `docs/services/index.md`, linked from `docs/index.md`; architecture §3 (a
  table of the service's external systems; the context diagram unchanged), §4 (ADR-0027's exception), §7 "Deployment
  view" (new), §11; CLAUDE.md "Build & test", "Project specifics" (no longer "planned", API contracts, commit scope
  `key_service`); `TASKS.md` (line ticked, follow-ups: App Attest assertions, the deploy items); `docs/log.md`.
  Decisions: the licence check follows `scripts/check_licenses.sh`'s rule (shipped packages only): the development
  tools carry sharp's LGPL `libvips` binaries (via wrangler and Miniflare), `tslib` (0BSD) and one CC0 package,
  never shipped (a question for the owner in the hand-back, not a stop); the key-service job reports through
  `checks` (no repository setting). OKF validator conformant (3 old warnings); boundary check 0.
- Code review (`/code-review` medium on the branch, 5 findings, all confirmed and fixed): two rotations at once could
  both win and leave a live key nothing points to; a redemption after a rotation refilled a one-off allowance; a failed
  redemption write kept the raised limit; a redemption during a rotation raised the old key; a spent one-off allowance
  made a key with limit 0. Fixes: a `version` column on `installs` that every rotation and redemption bumps and checks
  (the loser undoes its work and answers 409 `install_busy`); a redemption uses a code only if it makes the allowance
  better (monthly beats one-off, then the larger amount), sets a monthly limit or adds a one-off code's increase to
  the key's limit, and is written after the PATCH conditionally on the version, putting the limit back otherwise; a
  rotation with nothing left answers 410 `allowance_spent` without a key; `STARTER_USD` must be above 0; the port's
  `remainingUsd` became `limitOf` (limit, remaining, reset). Tests for each (86 in all).
- Gates on the branch: `flutter analyze`, `dart format`, `flutter test` (4,437 passed, 28 skipped), boundary check and
  its self-test, SPDX, `scripts/check_licenses.sh`, the runner self-test, the classifier self-test, OKF validator
  (conformant, 3 old warnings); in `services/key_service`: typecheck, `npm test` (86 passed), spec diff none, licences
  (7 shipped, 0 outside). Intent: push `feat/key-service` and open the PR (not merged by this session).
- Pushed `feat/key-service` at `b314348d`; PR #205 opened (https://github.com/AlSherif/kritzel-theater/pull/205), not merged by this session. CI run 51704899354, Platform run 51704899357 (both started; the Platform device jobs run because this PR also changes `scripts/`, `.github/` and `CLAUDE.md`). This note stays local (no notes-only push).
- Done: merged as PR #205 (merge commit 06016929) on 2026-12-25 by the coordinator; CI and Platform green at b314348d; 0 USD. Owner decision 2026-12-25 on question 1 ("okay"): wrangler, Miniflare and their non-allowlisted transitive packages (LGPL libvips binaries via sharp, 0BSD tslib, a CC0 package) are allowed as development tools only, never shipped; the licence checks cover shipped packages. Not to be resumed.
