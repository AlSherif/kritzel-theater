---
type: Decision
title: "ADR-0005: AI behind adapters, ai_access as the privacy gate"
description: AI is an adapter concern - domains define ports implemented in their own data layer - and every request to an AI provider goes through the ai_access module, which owns connection, consent and privacy policy and uses a hand-written OpenRouter client.
tags: [adr, ai, privacy, openrouter, adapters]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:30:00Z }
---

# ADR-0005: AI behind adapters, `ai_access` as the privacy gate
Status: accepted (approved by the owner, 2026-12-07). The hand-written client (deviation from the
CLAUDE.md "generated clients" rule) was approved by the owner on 2026-12-07.

## Context
Two features need AI: naming figures (vision) and writing scripts (text). AI is external to the domain, like
persistence or UI: the domain should state *what* it needs ("write a script from this prompt and cast"), not *how* it's
produced. The evaluations may move single tasks to an own server or an on-device model. Privacy rules (Q7, decision 6)
must hold for every request that leaves the device: parent consent first, `provider.data_collection: "deny"`,
kid-safe system prompt, output check, no logging. The parent connects their own OpenRouter account via OAuth PKCE; the
key lives in `flutter_secure_storage`.

## Options
1. **Ports in the domains, adapters in the consuming modules, a shared access module for providers.** `stories`
   declares `ScriptAuthor`, `drawings` declares `FigureNamer`; their `data/` implement them. All adapters that call a
   provider go through `ai_access`, which owns connection, consent and policy.
2. **Ports in the domains, all AI adapters inside one AI module** (it implements the other modules' ports): all AI code
   in one place, but that module depends on `stories` and `drawings`, knows figures and scripts, and every change to
   the story model ripples into it.
3. **Policy in `lib/core`, each adapter calls the provider itself:** no extra module, but consent and privacy rules are
   business rules (forbidden in shared code) and would be applied in several places, easy to forget once.

## Decision
Option 1.
- **Domains define ports** in their `domain/`: `ScriptAuthor.writeScript(prompt, cast, ownLines)` in `stories`,
  `FigureNamer.nameFigures(croppedDrawing, candidates)` in `drawings`. Use cases call them; entities don't do I/O.
- **Adapters live in the consuming module's `data/`:** they build the prompts and map the LLM format into the model
  (ADR-0003). An on-device or own-server implementation is another adapter of the same port and needs `ai_access` only
  if it sends data off the device.
- **`ai_access` is not a feature but the access and privacy gate:** it owns the OpenRouter connection (OAuth PKCE, key in
  secure storage), parent consent, the model per task, and the policy applied to every request (consent check,
  `data_collection: deny`, kid-safe system prompt, output check, no logging). Its public API is a generic structured
  completion per task, plus the connect, consent and model settings screens. It knows nothing about figures or stories.
- **Hand-written client** in `ai_access/data` for the calls we use (PKCE key exchange, chat completions with images and
  JSON-schema output, optionally the model list), tested against recorded responses. The CLAUDE.md rule "consumers use
  clients generated from the spec" applies to APIs this project provides; this deviation was approved by the owner.

## Consequences
- The domains of `stories` and `drawings` stay free of AI details; their tests use fake ports.
- Privacy rules live in one place and are tested once (quality goal 1); a provider per task is swapped in `ai_access` or
  by another adapter of the port (goal 3).
- One extra hop for AI adapters; `ai_access` becomes critical, since a bug there affects both features.
- A future proxy or hosted tier (ADR-0001) is another provider inside `ai_access/data`.
- Contract drift with OpenRouter is caught by recorded-response tests, not by a generator.
- The rule "only `ai_access` sends data off the device" needs a network guard test (TASKS.md).

## Amendment: the ports that exist (2026-12-17, plan drawings-inner-parts, architecture review A12)
`FigureNamer` was never built. The ports as implemented: `DrawingAnalyzer` in `drawings` (the AI scan of a drawing
and the parts of a figure, [ADR-0017](0017-ai-scan.md); in the part `ai_scan`) and `StageSetAnalyzer` in `stories`
(a stage set's description). `ScriptAuthor` comes with M4. The rest of the decision is unchanged.

## Amendment: the writer's port (2026-12-19, plan [script-author](../../plans/m4-story-writing-5-script-author.md))
`ScriptAuthor` exists: the second AI port of `stories`, in its part `writing` (`writing/domain/script_author.dart`),
with its adapter `OpenRouterScriptAuthor` and the writer's LLM format in `writing/data/` on `ai_access`'s gateway (slot
`story`, text only). Its domain (the `StoryRequest` builder, the modifiers, own lines, the change round's merge) knows
no AI details; its tests use a fake gateway on answers written in the format.
