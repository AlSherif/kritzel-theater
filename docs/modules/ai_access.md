---
type: Module
title: ai_access
description: The access and privacy gate for AI providers - owns the OpenRouter connection, parent consent and the model per task, and applies the privacy policy to every request that leaves the device.
tags: [module, generic, privacy, ai]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T19:30:00Z }
---

# ai_access
**Responsibility:** the access and privacy gate for AI providers. Owns the OpenRouter connection, parent consent and the model per task, and applies the privacy policy to every request that leaves the device. Not a feature: prompts and the meaning of results stay with the adapters in `drawings` and `stories` ([ADR-0005](../architecture/adr/0005-ai-behind-adapters.md)).
**Owns data:** the OpenRouter key (`flutter_secure_storage`), consent state, model per task.
**Public interface:** `lib/features/ai_access/ai_access.dart`: structured completion for a task (vision or story) with a JSON Schema; connect, consent and model settings screens; from M3.
**Depends on:** nothing; OpenRouter over HTTPS.
**Invariants:** no request without parent consent; every request sets `provider.data_collection: "deny"` and the kid-safe system prompt; returned text is checked before it's handed out; nothing about requests is logged; no knowledge of figures or stories.
**Internal layout:** `domain/` request policy (consent, deny flag, task → model), ports for key store and provider; `data/` hand-written OpenRouter client, OAuth PKCE, secure storage; `presentation/` connect, consent and model settings screens.

Level 1 and the dependency rules: [architecture §5](../architecture/architecture.md#5-building-block-view).
