---
type: Decision
title: "ADR-0005: All AI traffic through the ai module"
description: Only the ai module talks to AI providers and enforces consent, data_collection deny, kid-safe prompting and output checks; it uses a small hand-written OpenRouter client.
tags: [adr, ai, privacy, openrouter]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:00:00Z }
---

# ADR-0005: All AI traffic through the `ai` module
Status: proposed (2026-12-07). The hand-written client (deviation from the CLAUDE.md "generated clients" rule) was approved by the owner on 2026-12-07.

## Context
Two features need AI: naming figures (vision) and writing scripts (text). Privacy rules (Q7, decision 6) must hold for
every request: parent consent first, `provider.data_collection: "deny"`, kid-safe system prompt, output check, no
logging. The evaluations may move single tasks to an own server or an on-device model. The parent connects their own
OpenRouter account via OAuth PKCE; the key lives in `flutter_secure_storage`.

## Options
1. **One gateway module `ai`:** a generic "structured completion for task X" API that applies all policies and routes
   each task to a configured provider and model. Consumers keep their own semantic ports (`FigureNamer` in
   `drawings`, `ScriptAuthor` in `stories`), implemented in their `data/` on top of the gateway.
2. **Each feature calls OpenRouter itself:** fewer layers, but every policy duplicated and easy to forget.
3. **Gateway plus a client generated from OpenRouter's OpenAPI spec:** follows the CLAUDE.md rule "consumers use
   clients generated from the spec", but pulls in a large generated client (and usually dio) for three calls.

## Decision
Option 1, with a **small hand-written client** in `ai/data` for the calls we use (PKCE key exchange, chat completions
with images and JSON-schema output, optionally the model list), covered by tests against recorded responses.
`ai` owns the key, the consent state and the model per task. Prompts stay with the consumers; `ai` adds the kid-safe
system prompt and checks returned text.

**Deviation from CLAUDE.md (approved by the owner, 2026-12-07):** the rule "consumers use clients generated from the
spec" applies to APIs this project provides. For a third-party API used in a few calls, a hand-written client behind one
module plus contract tests is cheaper and keeps dependencies small. Switching to option 3 later would touch only `ai/data`.

## Consequences
- Privacy policies live in one place and can be tested once (quality goal 1); swapping a provider per task touches only `ai` (goal 3).
- `ai` knows nothing about figures or stories; `drawings` and `stories` know nothing about OpenRouter.
- A future proxy or hosted tier (ADR-0001) is another provider inside `ai/data`.
- Contract drift with OpenRouter is caught by recorded-response tests, not by a generator.
