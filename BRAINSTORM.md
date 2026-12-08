# Project brainstorm

_Started 2026-12-03. Working name: `agpl-mobile-app` (placeholder, rename freely)._

> **Status (updated 2026-12-08):** this file is the early brainstorm and is kept as a record. The decisions made since
> live in `FIRST_DRAFT.md` (product) and in the ADRs under `docs/architecture/adr/` (architecture). Where this file
> disagrees with them, they win. Summary of what was decided:
> - **Name and repo:** Kritzel-Theater, public on GitHub from day one (`kritzel-theater`); domain `kritzeltheater.app`.
> - **What the app does:** photograph a child's drawing, cut out the figures on the device, name them with a vision
>   LLM, generate a short story script, and play it as a live paper-puppet theater (Flame) with captions and
>   on-device text-to-speech. For parent and child together.
> - **No own backend** (ADR-0001): one Flutter app; AI calls go straight to OpenRouter with the parent's own key
>   (OAuth PKCE, kept in secure storage, ADR-0005). A Cloudflare proxy or hosted tier may come later, so the backend
>   and hosting sections below are not pursued for now.
> - **Licence and contributions:** AGPL-3.0 with SPDX headers and a licence check in CI; **CLA** (Harmony CLA, CLA
>   Assistant Lite) before the first outside PR, to keep App Store builds and dual licensing possible.
> - **F-Droid-friendly:** no Firebase, Google Play Services or ML Kit in the default build.
> - **Privacy:** drawings stay on the device; only the cropped paper area goes to OpenRouter, after parent consent, with
>   `data_collection: deny`; no accounts, no analytics.
> - **Platforms:** Android and iOS, phones and tablets; German and English from day one.
> - **Business model:** free first, a paid hosted tier later, then maybe dual licensing.
> - **Structure:** a modular monolith in one Flutter app (ADR-0002), not the monorepo with a backend sketched below.

## Decided so far
- License: **AGPL-3.0**
- Parts: **mobile app** + **backend**
- Frontend: **Flutter** (idea, leaning yes)
- Domain + DNS: **Cloudflare** (idea, leaning yes; hosting route still open, see below)
- AI: via **OpenRouter** (idea, backend-only, provider configurable, see below)

## AGPL points to settle early
1. **App Store.** Apple's terms are widely seen as conflicting with GPL-family licenses (VLC was pulled in 2011).
   Workaround: hold **all copyright** and publish your own builds under different terms. That requires a
   **CLA** from every outside contributor. Decide before the first external PR. Google Play and F-Droid are less of a problem.
2. **CLA or DCO.** A CLA keeps App Store builds, dual licensing (AGPL + paid commercial) and relicensing possible.
   A DCO is lighter but gives those options up.
3. **Same license for app and backend?** AGPL on both is simplest. Alternative: AGPL backend + GPL or MPL app.
4. **Proprietary dependencies.** Firebase / Google Play Services (FCM, Crashlytics) get the app rejected by F-Droid.
   Keep them optional (build flavor) or use open alternatives: UnifiedPush / ntfy for push, Sentry / GlitchTip for crashes.
5. **Complying with Section 13.** "Source code" link in the app's About screen, plus a `/source` link or endpoint
   on the backend pointing to the exact running version (git tag or commit).
6. **Housekeeping.** `LICENSE` file, SPDX headers, license check in CI.

## Backend options
| Option | Pros | Cons |
|---|---|---|
| Dart (Serverpod or Dart Frog) | One language end to end, shared models, Serverpod generates a typed client | Smaller ecosystem, fewer developers to hire |
| TypeScript (NestJS or Fastify) | Huge ecosystem, matches existing Node experience | Two languages, models synced via OpenAPI codegen |
| Go or Kotlin | Fast and solid under heavy load | More boilerplate early on |
| Self-hosted backend service (Supabase, PocketBase, Appwrite) | Login, database, file storage out of the box | Logic has to fit its model; check each license and hosting needs |

First instinct: **Dart + Serverpod** or **TypeScript + OpenAPI codegen**.

## Hosting idea: Cloudflare (domain + hosting)
Using Cloudflare for the domain (registrar at cost, DNS, CDN, TLS) is an easy yes. For **backend hosting** there are two routes:

| Route | What it means | Fits | Watch out |
|---|---|---|---|
| **A. Cloudflare-native** (Workers + D1/R2/KV/Queues/Durable Objects) | Backend runs on the Workers runtime | **TypeScript** (e.g. Hono). Dart/Serverpod does **not** run here | Code is tied to Cloudflare bindings, so self-hosting gets harder. `workerd` is open source, but D1/R2 need stand-ins (SQLite, MinIO/S3) |
| **B. Cloudflare in front** (DNS + Tunnel/proxy, backend in a container on a VPS or Cloudflare Containers) | Ordinary container backend behind Cloudflare | Any stack, including **Dart + Serverpod** | You run a server or pay for containers. Self-hosting stays simple: the same image runs under Docker Compose |

- Route A pushes the backend choice toward **TypeScript**. Keep a thin storage interface so a self-hosted Node/SQLite build stays possible.
- Route B keeps Serverpod in the running and fits the "Docker Compose for self-hosting" plan with no extra work.
- AGPL is fine either way. The Section 13 `/source` endpoint is a single route on both.
- Cloudflare Pages can host the Flutter web build and a project or landing site for free.

## AI idea: OpenRouter
One OpenAI-compatible API, one key, many models (Claude, GPT, Gemini, Llama, ...), so models can be swapped through config.

- **Calls go through the backend only.** Never ship the API key in the app, because keys can be pulled out of app binaries.
- **Provider-agnostic config:** `AI_BASE_URL`, `AI_API_KEY`, `AI_MODEL`. OpenRouter is the default, but self-hosters can point it at
  a provider directly or at a **local model** (Ollama, LM Studio, vLLM all speak the OpenAI API). Matters for an AGPL / self-hosting project.
- **AI optional:** a feature flag, so the app works fully without it (also helps F-Droid and privacy-minded users).
- **Cost control:** per-user rate limits and quotas, plus a monthly spend cap on the OpenRouter key. Possibly
  "bring your own key" for power users, or AI as a paid feature on the hosted instance.
- **Privacy:** user data goes to third-party model providers. Say so in the privacy policy and get consent in the app.
  OpenRouter can be set to route only to providers that don't keep or train on data.
- **Fits Cloudflare:** works from Workers (fetch + streaming). **Cloudflare AI Gateway** can sit in front for caching, logs,
  rate limits and analytics. **Workers AI** is a cheap fallback for small tasks.
- **AGPL:** no conflict. Prompts and AI glue code in the repo are AGPL like everything else. Model outputs aren't covered.
- Open: **which AI features?** Depends on what the app does (summaries, smart search, chat assistant, categorization, ...).

## Project structure ideas
- Monorepo: `app/` (Flutter), `backend/`, `packages/shared/` (models, API client), managed with **melos**.
- CI on GitHub Actions: tests, license checks, Flutter builds, backend container images.
- Docker Compose for self-hosting.

## Open questions
1. **What does the app do?** (Biggest open question; drives most other choices.)
2. Who's it for: consumers, businesses, a community?
3. Business model: purely open, dual license, hosted SaaS, donations?
4. Offline support? Push notifications? User accounts and login?
5. Platforms: iOS, Android, maybe web or desktop?
6. Self-hostable by users, or one central instance?
