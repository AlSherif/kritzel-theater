# Architecture decisions

* [ADR-0001: One Flutter app without own backend](0001-flutter-app-without-backend.md) - single Flutter app, given stack, no backend in v1.
* [ADR-0002: Feature modules by domain, Flutter layers inside](0002-module-layout.md) - five modules, barrel files, boundary check.
* [ADR-0003: Schema-first, versioned story script](0003-story-script-contract.md) - the script contract owned by story_script.
* [ADR-0004: One drift database and file folder per module](0004-data-ownership.md) - data ownership, references by id.
* [ADR-0005: All AI traffic through the ai module](0005-ai-gateway.md) - privacy gate and hand-written OpenRouter client.
