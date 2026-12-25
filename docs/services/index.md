# Services

The deployables outside the app (ADR-0027's exception to ADR-0001). Each has its own folder under `services/`, its own
CI job and its own page.

* [The key service](key-service.md) - per-install OpenRouter keys for Kritzel AI (TypeScript on Cloudflare Workers with D1): registration, invite codes, the guardrail and limits, the API contract and the deploy runbook.
