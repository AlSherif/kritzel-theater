---
type: Decision
title: "ADR-0001: One Flutter app without own backend"
description: Kritzel-Theater v1 is a single Flutter app for Android and iOS with the stack chosen in FIRST_DRAFT.md and no own backend.
tags: [adr, technology, deployment]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# ADR-0001: One Flutter app without own backend
Status: accepted (decided by the owner in FIRST_DRAFT.md, 2026-12-03/04; recorded here 2026-12-07)

## Context
Families with kids' drawings, parent and kid side by side, on Android and iOS phones and tablets. A solo owner with
agents. Kids' data must stay on the device where possible; AGPL and F-Droid rule out proprietary SDKs. The hard parts
are on-device image processing, 2D animation and speech.

## Options
1. **Flutter app only, AI via the parent's OpenRouter account** (bring your own key): no server to run or secure, data stays local.
2. App plus own backend (Cloudflare Worker proxy or container): hosted key, free tier, sync; but operations, cost and
   more personal data to protect.
3. Native Swift + Kotlin: best platform integration, double the work for a solo owner.

## Decision
Option 1. Stack: Flutter (Dart 3), Flame for the stage, Riverpod for state and wiring, drift (SQLite) for local data,
opencv_dart for segmentation, flutter_tts for voices, on-device speech-to-text; `go_router` for navigation. One
deployable: the app. Code is a modular monolith (ADR-0002).

## Consequences
- No server operations; everything except AI calls works offline.
- OpenRouter onboarding is a hurdle for families; acceptable for the private beta (Q9).
- A backend (proxy, hosted tier, own GPU models) can be added later behind the `ai_access` module (ADR-0005) without touching the others.
- Revisit when the hosted tier (Q3) or own-server models from the evaluations become real.
