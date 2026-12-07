---
type: Module
title: ai
description: Connects the parent's OpenRouter account and is the only way off the device for AI requests, enforcing consent and privacy rules.
tags: [module, generic, privacy]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
---

# ai
**Responsibility:** Connects the parent's OpenRouter account and is the only way off the device for AI requests, enforcing consent and privacy rules.
**Owns data:** the OpenRouter key (`flutter_secure_storage`), consent state, model per task.
**Public interface:** `lib/features/ai/ai.dart`: AI gateway: structured completion for a task (vision or story) with a JSON Schema; connect and consent screens; from M3.
**Depends on:** nothing; OpenRouter over HTTPS.
**Invariants:** no request without parent consent; every request sets `provider.data_collection: "deny"` and the kid-safe system prompt; returned text is checked before it's handed out; nothing about requests is logged ([ADR-0005](../architecture/adr/0005-ai-gateway.md)).
**Internal layout:** `domain/` request policy (consent, deny flag, task → model), ports for key store and provider; `data/` hand-written OpenRouter client, OAuth PKCE, secure storage; `presentation/` connect, consent and model settings screens.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
