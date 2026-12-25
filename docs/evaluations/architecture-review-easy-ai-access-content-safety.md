---
type: Evaluation
title: "Architecture review of the M5 batch \"Easy AI access & content safety\""
description: "Review of what the batch 'Easy AI access & content safety' (PRs #199 provider-port, #201 audience-setting, #202 language-check, #203 build-flavours, #205 key-service, #206 kritzel-ai-provider, #208 subscription, #211 privacy-and-store-texts, close-out #212) and the side fixes #204, #207 and #210 changed: the five enforced parts of ai_access (safety, gateway, settings and the store-only kritzel_ai and purchases), the store entry and its checker rules (storeEntry, storeWiring, storeParts), the F-Droid closure guard, the second deployable services/key_service with its generated OpenAPI spec and the generated Dart client, the ManagedAiAccess port and the subscription slot, the gateway's language check, metadata guard and one repair loop, the audience limits on the stage, data ownership, docs against code and sizes (ai_access 3,465 → 9,530 hand-written lines plus 4,540 generated; theater/stage 9,767 past its mark of about 9,000; stories/writing 8,116 past D9's mark of about 8,000); 10 findings (2 medium, 8 low) with evidence, a proposed fix and its size."
tags: [evaluation, architecture, review, ai_access, key-service, build-flavours, fdroid, content-safety, theater, stories, drawings, easy-ai-access-content-safety, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-25T22:30:00Z }
---

# Architecture review of the M5 batch "Easy AI access & content safety"
Status: review done 2026-12-25 on `main` at 3c1156a (the batch's plans 1–8 and its close-out PR #212 merged), with
the `isaqb-software-architect` lens. It reports findings only; which of them go into `TASKS.md` or into the plans of
the next batch is the owner's call.

Scope: `git diff e41f17d..3c1156a` (e41f17d is `main` right before PR #199) for the batch's PRs #199
[provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md), #201
[audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md), #202
[language-check](../plans/m5-easy-ai-access-content-safety-3-language-check.md), #203
[build-flavours](../plans/m5-easy-ai-access-content-safety-4-build-flavours.md), #205
[key-service](../plans/m5-easy-ai-access-content-safety-5-key-service.md), #206
[kritzel-ai-provider](../plans/m5-easy-ai-access-content-safety-6-kritzel-ai-provider.md), #208
[subscription](../plans/m5-easy-ai-access-content-safety-7-subscription.md) and #211
[privacy-and-store-texts](../plans/m5-easy-ai-access-content-safety-8-privacy-and-store-texts.md), and the side fixes
of the same period: #204 (the parent gate's fit), #207 (small owner fixes) and #210 (the sample pack's plates). Read
against [ADR-0027](../architecture/adr/0027-kritzel-ai-per-install-keys.md), the ADR-0016 amendments of 2026-12-24,
[ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md), [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md),
the module pages, the [key service's page](../services/key-service.md), [architecture.md](../architecture/architecture.md),
`architecture-rules.json` and `CLAUDE.md` "Project specifics". Not in scope: the docs PR #200 of the batch "Themes &
design" (ADR-0031 to ADR-0035 proposed there) and the sample pack plan PR #209; this review only says where their
plans meet its findings.

Context taken as decided (not re-proposed): ADR-0027 with its exception to ADR-0001 (a second deployable) and the
Play-only licence exception; the owner's decisions of 2026-12-25 (Disconnect deletes the key and the service holds
what is left, a daily clean-up of unused keys, the beta on invite codes only, purchases off until the public release);
the language check as the project's own word lists with one silent retry and no "send anyway"; the owner's earlier
size rules (review "Lighting & looks" F6: `theater_game.dart` under about 1,250 lines, `stage` revisited at about
9,000; D9: `stories/writing` revisited at about 8,000).

## Summary
The batch delivered a lot of new structure and kept the old one intact. `ai_access` went from one flat module to
five enforced parts, the new ones free of every other module (`safety` at the bottom, pure domain; `gateway` →
`safety`; `settings` → `gateway`, `safety`; `kritzel_ai` → `gateway`; `purchases` → `kritzel_ai`). Store-only code is
a first-class idea now: a module's second entry `ai_access_store.dart`, imported by one file (`lib/app/store_wiring.dart`),
which only `lib/main.dart` imports, checked by the boundary checker (`storeEntry`, `storeWiring`, `storeParts`) and by
a closure walk from `lib/main_fdroid.dart` (`test/architecture/fdroid_closure_test.dart`), with CI building and
checking the F-Droid APK. The gateway knows Kritzel AI only as the `ManagedAiAccess` port and Kritzel AI knows the
subscription only as the `KritzelAiSubscriptionSlot` port, both wired by the store entry through Riverpod overrides,
the same shape as `StoryStage` and `StoryEditing`. The second deployable is a clean hexagon (use cases in
`src/domain`, ports in `ports.ts`, adapters, one composition root in `index.ts`), its OpenAPI spec is generated from
the routes and checked in CI, and the app's client is generated from that spec and checked too, behind one adapter
(`GeneratedKeyService`). The gateway's request path holds the new rules in one place (language check, metadata guard,
the one repair loop, the audience's preamble), and the consumers label their texts in their own vocabularies. No new
module, no new module arrow, no persisted format change; the boundary check reports 0 violations across seven modules
and 27 enforced parts.

What needs attention: **the stage's audience limits fail open** below `TheaterScreen` (G1): the young children's
gentle variants are a parameter that defaults to "as written" in the stage's own API, so the editor's still scene
view already shows a child story's scary variants. **`theater/stage` stays past its revisit mark** (9,767 lines,
G2), and the named candidate part `lighting` can't be cut without a small port. The rest is low: `stories/writing`
crossed D9's mark again by a hair (G3), the gateway's part entry hands its data adapters to the other parts (G4),
the AI settings screen is the module's largest file right before "Themes & design" converts it (G5), the store-only
parts are listed in two places (G6), the generated client carries the stores' webhooks (G7), the service's hexagon is
unguarded (G8), the AI scan's language-check fix has no door to the figure sheet (G9), and docs drift (G10).

| Id | Severity | Finding | Fix | Size |
| --- | --- | --- | --- | --- |
| G1 | medium | The audience limits default to `AudienceLimits.asWritten` in `TheaterGame.useLooks`, `SceneLookLayer` and `resolveSceneLook`; only `TheaterScreen` passes `limitsFor(audience)`, so `SceneStartView` (the editor) and `StagePreview` play scary variants as written: fail-open, against `limitsFor`'s and the gateway's "unknown counts as young children" | Make the limits a required argument below the screen (no default), give `SceneStartView` the story's `StoryAudience` (the editor has it), let `StagePreview` choose explicitly; a test per stage entry | S |
| G2 | medium | `theater/stage` 9,767 lines, past the mark of about 9,000 since plan shadows (9,747); the candidate part `lighting` (`StageLights`, `LightingSteps`, `StageShadows`, `StageLighting`, `FigureLightGlow`: 2,415 lines) imports `FigureComponent`, `BackdropComponent`, `TheaterImages`, `StageStyle` and `script_twins.dart` from `stage`, so it can't sit below `stage` as is | Owner decides: a part `lighting` with a narrow `LitSprite` port that the components implement and the light vocabulary moved to `looks`/`effects` (recommended, M), or a part for the stage's screens above the engine (S), or a new mark | XS (decision), M (split) |
| G3 | low | `stories/writing` 7,684 → 8,116, past D9's mark again; plan 1's drop didn't come (`openrouter_script_author.dart` 513 → 670 with the language check's mapping); `story_request.dart` 859, past plan writer-looks' cap of 750 | Owner decides: a new mark of about 9,000 with the part `translation` (about 590 lines) as the named next cut (recommended), or that cut now; split `story_request.dart` either way | XS (decision), S (cut) |
| G4 | low | `gateway/gateway.dart:22` exports `ai_providers.dart` whole: providers typed with `data/` classes (`ProviderSettings`, `ModelSettings`, `ConsentStore`, `AudiencePrefs`) and the raw `AiProvider` with `send`, which skips consent, the language check, the limits and the cost gate; `settings` and `kritzel_ai` use them | A `show` list on the part entry; providers typed by the domain ports that already exist (`ModelChoice`, `ConsentCheck`, `AudienceSetting`) plus a read-only model catalogue instead of the raw provider; settings' direct store calls into notifiers | S |
| G5 | low | `ai_access` 3,465 → 9,530 lines (+175 %, plus 4,540 generated); `settings/presentation/ai_settings_screen.dart` 923 lines with about ten concerns, the module's largest file, which "Themes & design" plan 13 converts next; `PolicyGateway` 539 lines with six policies | Split the screen into its cards (the pattern `audience_card.dart` and `fine_words_card.dart` started); a rule that the next gateway policy is its own collaborator | S |
| G6 | low | The store-only parts live in two lists: `storeParts` in `architecture-rules.json` and a hard-coded `ai_access/(kritzel_ai\|purchases)` in `fdroid_closure_test.dart:44-45`; `parts.ai_access` declares `kritzel_ai → safety` and `purchases → gateway`, which no code uses | The test reads `storeEntry` and `storeParts` from the rules; drop the two unused part edges | XS |
| G7 | low | The app's generated client carries the stores' server-to-server webhooks (`appleNotification`, `googleNotification` and their four models in `key_service_api/`); the spec has no tags | Tag the routes (`app`, `store`, `ops`) and generate the Dart client for `app` only (openapi-generator's `FILTER` normalizer) | XS |
| G8 | low | The key service's hexagon is kept by convention: nothing stops `src/domain/` from importing an adapter, `hono` or `app.ts` (the app has `check_boundaries.py`; the service has only its privacy source test) | One more source test in the style of `privacy.test.ts` (or the bundled `check-boundaries.mjs`) | XS |
| G9 | low | A figure name blocked in the AI scan's own screens has no "Rename the figure" fix: `drawings/ai_scan` sits below `library_tabs`, which owns the figure sheet (`TASKS.md`, language-check follow-up) | Solve it with ADR-0033's doors (proposed in PR #200): plan 7 of "Themes & design" also opens `openFigure` from `ai_scan` through the module's door, instead of moving the sheet | XS (plan revision) |
| G10 | low | Docs drift: §5's `ai_access` row (two parts, old data and interface), the module page's description and "Depends on" (no key service, stores, attestation), §11 sizes (`theater` 17,907, `stage` 7,951; no `ai_access` or service line), `CLAUDE.md`'s Stack and "Outside the modules" lines, the level-1 diagram drawing the key service as external while §3 puts it inside the boundary, a superseded `TASKS.md` follow-up | One docs pass | XS |

Sizes: XS under an hour, S a few hours, M about a day or one plan task, L a plan of its own.

## Measurements
- `python3 scripts/check_boundaries.py`: 0 violations across 7 modules, 5 parts in `ai_access`, 5 in `audio`, 6 in
  `drawings`, 7 in `stories`, 4 in `theater` (27 enforced parts; 22 at the last review, then `maker` by PR #193 and
  the five of `ai_access` in this batch); "harness tool: 102 imports of module internals in 13 files"; `--self-test`
  passes (it covers the store entry, the store wiring and store-only parts). Docs validator: conformant, 3 known
  warnings.
- `architecture-rules.json`: `parts.ai_access` new (`safety: []`, `gateway: [safety]`, `settings: [gateway, safety]`,
  `kritzel_ai: [gateway, safety]`, `purchases: [kritzel_ai, gateway]`), `partDiagrams.ai_access`, `storeEntry`,
  `storeWiring`, `storeParts: {ai_access: [kritzel_ai, purchases]}`, `lib/main_fdroid.dart` among the
  `compositionRoots`. Module arrows unchanged; `ai_access` still depends on no module.
- Hand-written lines in `lib/features` (every `.dart` file; `*.g.dart`, `*.steps.dart` and the generated
  `key_service_api/` left out), before → after (94,618 → 102,402, +8 %):

| Module | domain | data | presentation | entries | total (files) |
| --- | --- | --- | --- | --- | --- |
| `ai_access` | 1,136 → 3,800 | 854 → 2,057 | 1,434 → 3,470 | 41 → 203 | 3,465 → 9,530 (30 → 75) |
| `stories` | 11,741 → 12,059 | 8,939 → 9,149 | 9,755 → 10,504 | 639 → 657 | 31,074 → 32,369 (148 → 152) |
| `drawings` | 8,392 → 8,448 | 10,399 → 10,442 | 10,397 → 10,595 | 402 | 29,590 → 29,887 (143 → 144) |
| `theater` | 5,298 → 5,384 | 303 | 15,307 → 15,326 | 275 → 277 | 21,183 → 21,290 (91 → 92) |
| `audio` | 1,194 | 3,422 | 2,591 | 185 | 7,392 (62) |
| `editor` | 73 | – | 1,139 → 1,159 | 15 | 1,227 → 1,247 (6) |
| `resources` | 649 | – | – | 38 | 687 (8) |

- By part: `ai_access` `gateway` 4,669 (domain 2,374, data 1,244, presentation 1,026), `kritzel_ai` 1,736 (plus the
  generated client, 4,540 lines in 30 files), `settings` 1,521, `purchases` 803, `safety` 697, the two module entries
  104; `stories` `stage_sets` 8,560 → 8,686, `writing` 7,684 → 8,116, `script` 4,794, `library` 4,682 → 4,823,
  `maker` 2,790 → 3,300, `one_tap` 1,886 → 1,972, `ai_wishes` 542; `theater` `stage` 9,750 → 9,767, `effects`
  8,525 → 8,591, `looks` 1,545 → 1,567, `performance` 1,319 → 1,321; `drawings` `ai_scan` 6,009 → 6,269, the other
  five almost unchanged (`library` 11,707). `lib/app` 2,252 → 2,681 (`about_screen.dart` 235 and `impressum.dart`
  97 new, `run_kritzel_theater.dart`, `store_build.dart`, `store_wiring.dart`), `lib/core` 1,203 → 1,304 (the parent
  gate's maths question), `tool/` 8,296 → 8,310. Entry points: `lib/main.dart` 16, `lib/main_fdroid.dart` 11.
- The key service (`services/key_service`): `src/` 3,424 lines (`app.ts` 510 with the routes and the spec,
  `adapters/d1.ts` 395, `domain/purchase_use_case.ts` 388, `domain/register_install_use_case.ts` 249, `ports.ts`
  207), tests 2,606, `openapi.json` 1,025 (8 operations), migrations 0001 and 0002 (six tables plus
  `subscriptions`). Dependencies `hono`, `@hono/zod-openapi`, `zod`; tests in the Workers runtime.
- Largest files: `tool/story_player/looks_lab.dart` 1,674, `lighting_lab.dart` 1,619; in the app
  `theater/stage/presentation/theater_game.dart` 1,223 (under the 1,250 rule), `stories/writing/data/llm/staging_mapping.dart`
  1,162, `stories/stage_sets/presentation/stage_set_editor_screen.dart` 1,090, `theater/stage/presentation/stage_lights.dart`
  1,081, `drawings/review/data/imaging/opencv_figure_cutter.dart` 1,050, `drawings/ai_scan/presentation/figure_fields.dart`
  1,028, `drawings/review/domain/review.dart` 958, `stories/writing/data/llm/story_llm_mapping.dart` 933,
  `ai_access/settings/presentation/ai_settings_screen.dart` 923 (814 before, then in `ai_access/presentation/`),
  `stories/maker/presentation/story_maker_screen.dart` 906, `stories/writing/domain/story_request.dart` 859.
- Barrel width (names exported with `show`): `ai_access` 36 → 66 (the language check's failures and dialogs,
  "Report this", `AiAudience`, `AudienceRules`, `startAiAccess`, `aiAllowanceInUseProvider`, `aiNeedsSetUpProvider`,
  `currentAudienceProvider`, `AiTextPart`, `AiTextOrigin`), `drawings` 132 → 133; the others unchanged. The store
  entry exports one function (`aiAccessStoreOverrides`).
- Persisted data: no format or database change (`drawings.sqlite` 13, `stories.sqlite` 4, `audio.sqlite` 1, story
  format v6 unchanged; the story's `audience` came with v5 and is now set and shown; the system mark
  `extra-audience-rules` is an open mark under ADR-0026). New in `ai_access`: `providers.json` (format
  `kritzel-theater.ai-providers` v1), `kritzel_ai.json` (format `kritzel-theater.kritzel-ai` v1), the word lists, the
  preferences `ai_access.provider`, `ai_access.audience`, `.audience.extraRules`, `ai_access.fineWords`,
  `ai_access.showUnmeasuredFree`, `ai_access.consent.<id>.*`, the secure entries `ai_access.kritzelAi.*`. New in the
  service: D1 (hashes, days, counters, the ledger, subscriptions). New in the shell: `assets/legal/impressum.json`.
- New dependencies: `in_app_purchase` and `in_app_purchase_android` (BSD-3-Clause, store builds only, listed in
  `fdroid/play_only_packages.txt`), `collection` and `meta` (for the generated client); natively the Play Integrity
  library in the `play` flavour (the owner's exception).
- Use cases (`…_use_case.dart`): 11 → 13 (`KritzelAiRegistration`, `SubscriptionPurchases`); the service has four
  (register, redeem an invite, purchases and notifications, release a key).
- New guards: `fdroid_closure_test.dart`, `language_check_labels_test.dart`, `language_check_instructions_test.dart`,
  `test/features/drawings/metadata_stripping_test.dart`; `network_guard_test.dart` widened to every part's `data/`;
  in the service `privacy.test.ts`, `spec.test.ts`, `schema.test.ts`; in CI the `key-service` job, the generated
  client's check, the F-Droid tools' self-tests and the `android-build (fdroid)` job with `check_fdroid_apk.py`.

## Findings

### G1 (medium): the stage's audience limits fail open
**Evidence.**
- The rule is right where it is decided: `limitsFor(StoryAudience)` gives the young children's limits for `child`
  and for every audience this version doesn't know (`theater/effects/domain/audience_limits.dart:58-64`), the same
  safe side the gateway takes ("a setting that can't be read counts as `child`", [ai_access](../modules/ai_access.md)).
  `TheaterScreen` defaults to `StoryAudience.child` (`theater/stage/presentation/theater_screen.dart:47`) and passes
  `limitsFor(widget.audience)` (`:173`); `story_play.dart:83` passes the story's audience.
- Below the screen the default is the other one: `resolveSceneLook(..., AudienceLimits limits = AudienceLimits.asWritten)`
  (`theater/looks/domain/resolve_scene_look.dart:44`, again at `:176`), `SceneLookLayer` (`stage/presentation/scene_look_layer.dart:75`,
  `:125`) and `TheaterGame.useLooks(..., AudienceLimits limits = AudienceLimits.asWritten)` (`stage/presentation/theater_game.dart:283`).
- So every stage entry that doesn't go through `TheaterScreen` plays the scary variants as written:
  `SceneStartView` (the editor's still scene view, `stage/presentation/scene_start_view.dart:189-202`: `useLooks`
  without limits) and `StagePreview` (`stage_preview.dart:107`, `:149`). The first is already a known gap
  (`TASKS.md`, follow-up of plan audience-setting: "shows a `child` story's scary variants as written"); the next
  stage entry (an item page's preview in "Themes & design" plan 7, a still for `.story` sharing) would inherit it.
- This is the batch's one content-safety rule outside `ai_access`, and the only one whose default is the permissive
  side.

**Proposal.** Make the limits a required argument wherever the stage resolves a look (`resolveSceneLook`,
`SceneLookLayer.use`, `TheaterGame.useLooks`), so every entry has to decide; `SceneStartView` takes the story's
`StoryAudience` (the editor holds the story; `story_editor_screen.dart:424` builds the view) and calls
`limitsFor`; `StagePreview` passes `AudienceLimits.youngChildren` or `asWritten` on purpose. One widget test per
entry that a `child` story's scary variant plays gentle. No format change. Size S. Placement: now, before "Themes &
design" plan 12 converts the editor's screens.

### G2 (medium): `theater/stage` stays past its revisit mark
**Evidence.**
- Rule (3) of review "Lighting & looks" F6 (architecture §11): "`stage` is revisited when it passes about 9,000
  lines, the candidate being a part `lighting`". Plan shadows took it to 9,747 (`TASKS.md`, follow-up of plan
  shadows, open since 2026-12-24); now 9,767. `theater` holds 21,290 lines; `theater_game.dart` keeps rule (1)
  (1,223 of about 1,250).
- The candidate is 2,415 lines (`stage_lights.dart` 1,081, `lighting_steps.dart` 568, `stage_shadows.dart` 459,
  `stage_lighting.dart` 164, `figure_light_glow.dart` 143), 2,959 with `scene_look_layer.dart` (544). It is where the
  stage grows: lights, glows, shadows, light steps; plan B and the effects catalog's wanted rows add more.
- It can't simply move below `stage`: `stage_lights.dart:28-32` imports `stage_style.dart`, `theater_images.dart`,
  `backdrop_component.dart` and `figure_component.dart`; `stage_shadows.dart:18-19` and `stage_lighting.dart:25-26`
  import `theater_images.dart` and `figure_component.dart`; `lighting_steps.dart:25` imports `script_twins.dart`.
  `TheaterGame` composes `StageLighting`, so a part above `stage` would be a cycle.

**Proposal.** The owner decides one of three, none with a new module or module arrow:
- **Recommended: a part `lighting` between `looks` and `stage`** (`lighting → effects, looks`; `stage → lighting`;
  `performance` unchanged): the five files move; what they need from the stage becomes a narrow port in `lighting`
  (`LitSprite`: where a sprite stands, its size, its pixels' view and a glow hook), implemented by `FigureComponent`
  and `BackdropComponent`; the light vocabulary of `theater_images.dart` (`LayerLight`, `PlateLight`) and
  `StageStyle` move to `looks` (or `effects`), the twin mapping with `lighting_steps.dart`. `stage` keeps about 7,350
  lines, `lighting` about 2,450. One entry in `parts.theater`, the level-2 diagram, `CLAUDE.md`'s parts line, an
  ADR-0023 amendment. Size M, no behaviour change. The port is the gain beyond size: the lights stop knowing the
  components' insides.
- **Alternative: a part for the stage's screens above the engine** (`theater_screen.dart`, `scene_start_view.dart`,
  `stage_preview.dart`, `stage_settings_section.dart`, `stage_settings_screen.dart`: about 1,440 lines): follows the
  dependency direction, no port, size S; but the growth stays in `stage`, which passes the mark again with plan B.
- **Alternative: a new mark** (about 11,000) and rule (2) as it is.
Placement: the decision now; the split as a single plan after "Themes & design" (whose plans restyle the stage's
screens, not its lighting) and before plan B.

### G3 (low): `stories/writing` passed D9's mark again, by a hair
**Evidence.**
- After the part `maker` (PR #193) `writing` held 7,283 lines; effects-round-2 took it to 7,684; this batch to
  8,116, past the mark of about 8,000 that §11 handed to this review ("revisited by the review after the easy AI
  access batch (its plan 1 drops the writer's send-retry-repair loops first)").
- The expected drop didn't come: the loops left, but the language check's mapping came in. `openrouter_script_author.dart`
  513 → 670 (the unsuitable input and answer mapped to `AuthorUnsuitableRequest` and `AuthorUnsuitableAnswer`, the
  kept answer checked for "Show anyway", `writing/data/openrouter_script_author.dart:148-178`), `story_request.dart`
  789 → 859 (the labelled outgoing texts; plan writer-looks' Decision 8 capped it at 750), `sent_texts.dart` 43 new.
- The part is still one flow plus translation: the writer (request, modifiers, LLM format, `WriteStory`, material)
  and translation with its own port and format (`translate_story_use_case.dart` 145, `story_translator.dart` 137,
  `openrouter_story_translator.dart` 124, `data/llm/translation_format.dart` 183: about 590 lines).

**Proposal.** The owner decides:
- **Recommended: a new mark of about 9,000** with the part `translation` (→ `script`, `library`; about 590 lines) as
  the named next cut, taken when the mark is reached or when `sharing` starts; and split `story_request.dart` now
  into the request builder and its text pieces (the labels with `sent_texts.dart`, like `look_choices_text.dart`).
  Size XS (decision) plus XS (the file).
- **Alternative: cut `translation` now** (size S, no behaviour change; `writing` about 7,530).
Placement: the decision now; the file split with G1's plan.

### G4 (low): the gateway's part entry hands out its data adapters
**Evidence.**
- `ai_access/gateway/gateway.dart:22` exports `presentation/ai_providers.dart` without a `show` list, so every other
  part of `ai_access` gets every provider: `providerSettingsProvider` typed `ProviderSettings` (`:26`, a `data/` class),
  `aiProviderProvider` typed `AiProvider` (`:37`: the raw port with `send`), `keyStoreProvider` (`:54`),
  `modelSettingsProvider` typed `ModelSettings` (`:60`, `data/`), `consentStoreProvider` typed `ConsentStore` (`:64`,
  `data/`), `costGateStoreProvider` (`:129`), `audiencePrefsProvider` typed `AudiencePrefs` (`:132`, `data/`).
- Used across parts: `settings/presentation/ai_settings_screen.dart:20` (`aiProviderProvider.models()`), `:32` and
  `:807` (`ModelSettings.choose`), `:371` (`spentToday`), `:499` (`ConsentStore.hasCurrentConsent`);
  `settings/presentation/free_models.dart:13`, `:18`, `:23`; `kritzel_ai/presentation/kritzel_ai_access.dart:76`.
- `data/` is private by the project's rule ("`data/` is never exported"); the checker sees only import paths, not a
  provider's type. The domain ports exist already: `ModelSettings implements ModelChoice`, `ConsentStore implements
  ConsentCheck`, `AudiencePrefs implements AudienceSetting`.
- `aiProviderProvider.send` skips everything `PolicyGateway` enforces (consent, the language check, the limits and
  metadata guard, the cost gate). Nobody calls it outside `gateway` today; consumers outside the module can't reach
  it (the barrel shows only the gateway). The risk is inside the module, where the next part (or the image check's
  later upload path) could take the short way.

**Proposal.** A `show` list on `gateway.dart`; the shared providers typed by the domain ports (`ModelChoice` gains
what settings needs: choose, the free models' switch), a read-only `AiModelCatalog` (definition, models, key status)
for the settings in place of the raw provider; `settings`' direct store calls move into the gateway's notifiers
(`aiConsentProvider` already has the consent's state). Size S, no behaviour change. Placement: with G5, before
"Themes & design" plan 13 converts the AI settings.

### G5 (low): `ai_access` grew 175 %; the AI settings screen is its largest file
**Evidence.**
- `ai_access` 3,465 → 9,530 hand-written lines plus 4,540 generated (the batch's whole growth of `lib/features` is
  7,784 lines, three quarters of it here). Five parts keep each level graspable; `gateway` holds half (4,669).
- `settings/presentation/ai_settings_screen.dart` 923 lines: the way choice, the connection (login, paste,
  disconnect), the consent, the cost gate with today's spend, the model per slot with prices, the unmeasured free
  models, the audience, the fine words, the Kritzel AI section and its subscription row. Three cards already have
  their own files (`audience_card.dart` 117, `fine_words_card.dart` 53, `free_models.dart` 119). "Themes & design"
  plan 13 (settings and theater) converts this screen next.
- `gateway/domain/policy_gateway.dart` 539 lines: consent, limits with the metadata guard, the output mode, the
  preamble, the language check's walks over the outgoing package and the answer (`_wordCheck`, `:122-216`), the cost
  accounting (`:262`), the one repair loop and the word retry (`_Run`, `:347-539`). Still one readable policy, but
  every new rule lands here.

**Proposal.** Split the screen into its cards (connection, consent, cost gate, model slot; the way card next to
them), leaving the screen as their column; and a rule in the module page: the next policy of the gateway (for example
the image answer of B12) comes as its own collaborator beside `_Run`, starting with the language check's walks
(`language_check_run.dart`). Size S. Placement: with G4, before "Themes & design" plan 13, so the conversion touches
small cards.

### G6 (low): the store-only parts are listed twice
**Evidence.** The checker reads `storeParts: {ai_access: [kritzel_ai, purchases]}` from `architecture-rules.json`;
the F-Droid closure guard has its own copy, `RegExp(r'^features/([a-z_]+)/\1_store\.dart$|^features/ai_access/(kritzel_ai|purchases)/')`
(`test/architecture/fdroid_closure_test.dart:44-45`). A new store-only part (say a store upload for sharing) needs
both edits, and the guard that actually protects the F-Droid build is the one that would be forgotten. Beside it,
`parts.ai_access` declares `kritzel_ai → safety` and `purchases → gateway`, which no file uses (`kritzel_ai` imports
only `gateway/gateway.dart`, `purchases` only `kritzel_ai/kritzel_ai.dart`); the level-2 diagram draws the code's
edges, `CLAUDE.md` the declared ones.

**Proposal.** The test reads `storeEntry` and `storeParts` from `architecture-rules.json` (plain JSON) and builds its
pattern from them; drop the two unused part edges from the rules and `CLAUDE.md` (they come back with their first
use). Size XS. Placement: with G1's plan.

### G7 (low): the app's generated client carries the stores' webhooks
**Evidence.** `services/key_service/openapi.json` has eight operations without tags; the Dart client is generated
from all of them, so the app ships `appleNotification` and `googleNotification`
(`ai_access/kritzel_ai/data/key_service_api/api/default_api.dart:29-64`, `:340-375`) with
`AppleNotificationRequest`, `PubSubPush`, `PubSubPushMessage` and `NotificationResponse`, server-to-server calls the
app must never make. Harmless today (the adapter `GeneratedKeyService` uses only the app's five), but it widens the
generated surface and puts webhook shapes into the app's tree.

**Proposal.** Tag the routes in `src/app.ts` (`app`: installs, invite, key, purchases, challenge; `store`: the two
notifications; `ops`: health) and generate the Dart client with openapi-generator's OpenAPI normalizer
`FILTER="tag:app"` in `scripts/generate_key_service_client.sh`; the spec stays whole. Size XS. Placement: with the
next key service change (the deletion route or the purchase binding before the public release).

### G8 (low): the key service's hexagon is unguarded
**Evidence.** The service follows ports and adapters well: `src/domain/*.ts` imports only `ports.ts` and other
domain files; `app.ts` (HTTP) and `index.ts` (composition) import the use cases and adapters. Nothing checks it: the
app has `check_boundaries.py`, the service has its privacy source test (`test/privacy.test.ts`: `console` only in
`log.ts`, one log call), which shows the pattern a rule would take.

**Proposal.** A source test beside `privacy.test.ts`: files under `src/domain/` import only `../ports.ts` and
`./*.ts`, never `adapters/`, `app.ts`, `index.ts`, `hono` or `zod`; `ports.ts` imports only domain types. Size XS.
Placement: with the next key service change.

### G9 (low): the AI scan's language-check fix has no door to the figure sheet
**Evidence.** `TASKS.md` (follow-up of plan language-check): a figure name blocked in the AI scan's own screens (the
scan card, "Find parts", "Ask the AI again") is named without a fix, because `drawings/ai_scan` can't reach
`library_tabs`' figure sheet (`parts.drawings`: `library_tabs` sits above `ai_scan`). `CLAUDE.md`'s "Reuse screens and
flows" asks for the existing sheet, not a second rename dialog. ADR-0033 (proposed in PR #200) gives every kind one
page in its owner and opens pages through doors the shell fills (`openFigure` among them).

**Proposal.** In the revision of "Themes & design" plan 7 (item pages and links): the door also serves a lower part
of the same module, so `ai_scan`'s unsuitable dialog offers "Rename the figure" through `drawings`' own `ItemLinks`
door (read from a provider, filled by the shell), the sheet stays in `library_tabs`. Size XS (a plan revision line).
Placement: before "Themes & design" starts (PR #200 is still open).

### G10 (low): docs drift
**Evidence.**
- `architecture.md:196` (§5, `ai_access` row): names two parts (`gateway`, `settings`); "Owns data" lacks the
  audience setting, the fine words, the word lists, Kritzel AI's secure entries and `kritzel_ai.json`; the interface
  lacks the language check's dialogs, "Report this", `AiAudience`/`AudienceRules` and `startAiAccess`.
- [ai_access](../modules/ai_access.md): the frontmatter description still says "today OpenRouter with the family's
  own key"; "Depends on" (line 174) names only OpenRouter, not the key service, the stores or App Attest and Play
  Integrity.
- §11: `theater` 17,907 and `stage` 7,951 (now 21,290 and 9,767; the theater page has the shadows numbers), the
  `stories` paragraph ends before effects-round-2; no size line for `ai_access` or the service.
- `CLAUDE.md` "Project specifics": the Stack line lacks `in_app_purchase` (store builds) and the service's stack
  (Hono with `@hono/zod-openapi`, D1); "Outside the modules" names `lib/main.dart` + `lib/app/` but not
  `lib/main_fdroid.dart` (architecture §5 and `compositionRoots` have it).
- The level-1 diagram draws `keys[[Kritzel key service]]` as an external system, while §3 puts the service inside
  the system boundary ("Kritzel-Theater: app + key service"); a line under the diagram should say that level 1 shows
  the app's blocks and the service is the second deployable (§7, its page).
- `TASKS.md`: the follow-up of plan script-format-v5 ("Write again" starts as `child`) is superseded by plan
  audience-setting's Decision 5 (a new text records the audience it was written under, `story_session.dart:188-239`);
  close it with that note.

**Proposal.** One docs pass with G1's plan (or alone, docs-only). Size XS.

## Status of the previous review's findings (F1–F8) and older open ones

| Id | Status | Evidence |
| --- | --- | --- |
| F1 | fixed, mark passed again by a hair | The part `maker` (PR #193, `writing` 7,283); `writing` 8,116 now (G3) |
| F2 | fixed | `LightTags` in `resources` is the one reading (PR #192); no new reader in this batch |
| F3 | fixed | The checker covers `lib/app`, `lib/main*.dart` and counts `tool/` as harness (102 imports in 13 files) |
| F4 | fixed | No stage set write port in the stories barrel (architecture §5) |
| F5 | fixed | One way to the look catalog: the theater's catalog provider, from which `lib/app/stage_wiring.dart` wires the writer's `LookVocabulary` |
| F6 | rules kept, mark passed | `theater_game.dart` 1,223 (rule 1); new stage features as their own components (`stage_shadows.dart`); `stage` past 9,000 (G2) |
| F7 | fixed, drifted again | PR #192's docs pass; new drift in G10 |
| F8 | fixed | `twin_enums_test.dart` maps every value |
| D4 | placed | Unchanged: one delivery path before LaMa and the beta (`TASKS.md`) |
| D7 | open | The sample pack's update rule waits for the sample pack plan (PR #209, not in scope) |
| A13 | open, less pressing | The adapters are still named `OpenRouter…`; both ways (own key, Kritzel AI) go to OpenRouter, so the name is true today; rename with the own endpoint (offline batch) |

## The new mechanisms as built
- **Store-only parts and entries.** `storeEntry: "{module}_store.dart"`, `storeWiring: "lib/app/store_wiring.dart"`
  and `storeParts` make "only the store builds compile this" a rule the checker enforces: only the wiring imports a
  store entry, nothing inside the module imports it, and a store-only part is reached only through it or from
  another store-only part along a declared edge (`scripts/check_boundaries.py:32-37`, `:393-395`, `:451-459`, with
  self-tests). The wiring is one function per module (`storeOverrides() => [...aiAccessStoreOverrides()]`), so a
  second module's store code is one line. Sound, generic, cheap. The second list in the closure guard is G6.
- **The F-Droid closure guard.** A walk over imports, exports, parts and conditional imports from
  `lib/main_fdroid.dart` that fails on a Play-only package, the store wiring or store-only code, plus a check that
  `lib/main.dart` brings the wiring and the F-Droid entry doesn't; three layers behind it (`fdroid_prepare.py`
  removes the packages from the F-Droid tree, `check_fdroid_apk.py` checks the APK's classes, the `android-build
  (fdroid)` job builds it). This is the right depth for a hard rule.
- **The second deployable.** `services/key_service` is outside `lib/` and owns its data (D1) alone; the app reaches
  it only through the generated client in `kritzel_ai/data`, behind the `KeyService` port and the adapter
  `GeneratedKeyService`, which maps the generated types to the domain's. The spec is generated from the routes (zod
  schemas with `@hono/zod-openapi`), committed and checked in CI (`npm run spec` and `git diff --exit-code`); the
  Dart client is generated from the committed spec at pinned generator versions and checked in `checks` on every
  run. That is the contract chain `CLAUDE.md` asks for, end to end. The CI job runs only when `services/` changes,
  and `checks` fails when it failed, so the one required check covers it. Privacy is pinned by source tests (one log
  line with the route template, status and duration). G7 and G8 are polish.
- **`ManagedAiAccess`.** One port in `gateway/presentation` with the managed way's id and consent version, whether
  it is set up, its set-up flow (`setUp(BuildContext)`), its settings section, its start-up and whether a
  subscription is offered; null in the F-Droid build and most tests. It keeps `gateway` and `settings` free of
  Kritzel AI, and the consent store gives the managed way its own consent version by provider id. It is a UI port
  (widgets and a `BuildContext`), which fits where it lives; the domain (`PolicyGateway`) doesn't know it. Two members
  (`start`, `offersSubscription`) only forward to the subscription slot, an acceptable price for keeping the
  subscription out of the gateway.
- **The subscription slot.** `KritzelAiSubscriptionSlot` (`kritzel_ai/presentation`) lets `purchases` put its row,
  its Disconnect note and its start-up into Kritzel AI's screens without `kritzel_ai` knowing `purchases`; the store
  entry wires `PurchasesSlot`. `purchases`' domain doesn't import `kritzel_ai`'s: the use case `SubscriptionPurchases`
  takes a confirmation port that `purchases_providers.dart` fills from the registration. Clean inversion. One data
  note: the subscription's switch, product id and price live in `kritzel_ai.json`, read by `kritzel_ai`'s
  `KritzelAiConfig`, so `purchases` reads its own configuration through `kritzel_ai`; fine while the two are one
  offer, worth splitting if purchases ever sell something else.
- **The gateway's metadata guard.** `imageMetadataOf` (`gateway/domain/image_metadata.dart`, pure Dart over JPEG
  segments and PNG chunks) runs with the request limits (`request_limits.dart:36-41`) and refuses an image with
  EXIF, XMP or IPTC as a consumer bug (`ArgumentError`), after the language check and consent and before anything is
  sent; the encoders that produce every sent image are pinned by `metadata_stripping_test.dart`. Belt and braces in
  the right place: the rule lives where every image passes.
- **The `resources`-free parts.** `ai_access` still depends on no module, and its parts depend only downwards
  (`safety` ← `gateway` ← `settings`, `kritzel_ai` ← `purchases`). The audience crosses modules only as an open id:
  the gateway's `AiAudience` becomes `StoryAudience(result.audience.id)` in the writer's adapter
  (`openrouter_script_author.dart:397`) and the stage reads `StoryAudience` from the stories barrel; no shared enum, no
  new arrow. The language check's place labels are each consumer's own vocabulary (`drawings/ai_scan/domain/sent_texts.dart`,
  `stories/writing/domain/sent_texts.dart`), pinned by a guard test, and the gateway sees only open `kind` and `ref`
  strings. The one key entry that two parts touch (`ai_access.kritzelAi.key`: `kritzel_ai` writes it, the gateway
  sends with it as the `kritzel-ai` definition's `keyEntry`) is inside one module and pinned by a test that both name
  the same entry.

## What the next batches need

| Batch item | Structure today | Prerequisite |
| --- | --- | --- |
| "Themes & design" plan 1 (the themes module, ADR-0031 proposed) | seven modules, `lib/core` holds the theme | the eighth module updates the level-1 diagram, `allowedDependencies` and `CLAUDE.md` in the same plan (the checker compares the diagram) |
| "Themes & design" plan 7 (item pages and links, ADR-0033 proposed) | doors exist for the library tabs; `ai_scan` can't open the figure sheet | G9 in its revision; a page preview of a story goes through `TheaterScreen` or gets G1's required limits |
| "Themes & design" plans 12 and 13 (the editor, settings and theater screens) | the editor's still view without the audience; the AI settings screen at 923 lines | G1 before plan 12; G4 and G5 before plan 13 |
| Plan B (effects, light sources) | `stage` 9,767 lines, the lights inside it | G2's decision; the split before plan B if the owner takes it |
| Before the public release (`TASKS.md`) | the service has no delete route, purchases aren't bound to the install, the starter is off, no App Attest assertion on install-scoped calls | each changes the spec, so the generated client and its check follow automatically; G7's tags and G8's rule come with the first of them |
| The offline batch (the own endpoint) | the provider port with definitions as data; one adapter kind | a new definition (and a new `kind` only for a non-OpenAI-compatible API); A13's renames then |
| The image check (on export and upload, `drawings`) | the gateway's metadata guard; no image check yet | stays in `drawings` and on the device, never in the gateway (the owner's decision); G4's narrow providers keep the upload path from taking the raw provider |
| `.story` sharing | the story's `audience` is in the format | an imported story's unknown audience plays as `child` (it does through `limitsFor`), which G1 extends to every stage entry |

## Verdict
The batch added the project's second deployable, a store-only build axis and the content-safety layer, and each of
them came with its guard: the checker's store rules and the F-Droid closure walk, the generated spec and client with
their CI checks, the language check's label and instruction tests, the metadata test. The structure of `ai_access` is
deeper and still graspable at each level. Nothing breaks a boundary, a data owner or a format rule. One thing should
be fixed before more stage entries arrive: the stage's audience limits must fail safe (G1). One decision is overdue:
how `theater/stage` is cut (G2). The rest is small and fits one short single plan.

## Recommended order
1. Now: the owner decides G2 (part `lighting` with a port, the screens part, or a new mark) and G3 (a new mark with
   `translation` as the next cut, or the cut now).
2. Before "Themes & design" starts: one single plan "review-fixes-easy-ai-access" with G1, G4, G5, G6, G10 and G3's
   file split (about a day; no behaviour change except G1's gentle variants in the editor's still view). It touches
   the editor's scene view (plan 12) and the AI settings screen (plan 13), so it runs first. G9 goes into the
   revision of "Themes & design" plan 7 while PR #200 is open.
3. After "Themes & design", before plan B: G2's split as a single plan, if the owner takes it.
4. Later, with the next key service change (before the public release): G7 and G8.

## In good shape
- **Boundaries:** 0 violations across 7 modules and 27 parts; `ai_access` depends on no module; the new parts'
  domains are pure (`kritzel_ai/domain` imports only `dart:math` and itself, `purchases/domain` only `dart:async`).
- **Store-only code:** a rule in the checker, a closure walk in the tests, a tree preparation and an APK check in CI;
  `in_app_purchase` and Play Integrity reach only the store builds.
- **Contracts:** the key service's spec from code, the app's client from the spec, both checked in CI; the hand-written
  OpenRouter client stays one adapter for every definition of its kind (ADR-0005's deviation).
- **One request path:** consent, the language check of the outgoing package, limits and the metadata guard, the
  audience's preamble, the output check, one repair, the word retry and the cost all in `PolicyGateway`; the writer's
  and the translator's own loops are gone.
- **Robustness:** the provider definitions, the Kritzel AI config and the audience setting read under ADR-0026
  (unknown fields and ids kept, an unknown audience goes out as `child`); a paid answer is never dropped (`otherAnswer`,
  `flaggedAnswer`, the kept answer of `AiUnsuitableContent`).
- **Privacy by construction:** the service logs one line without ids, keeps hashes, days and counters only; the app
  sends the service only the install id, attestation, an invite code and purchase proofs; images leave without
  metadata.
- **Use cases:** the registration and the subscription are use cases with ports (`KritzelAiRegistration`,
  `SubscriptionPurchases`), the service's four too; screens keep only UI state.

## Checks run
- `python3 scripts/check_boundaries.py` and `--self-test`: pass (0 violations; harness `tool`: 102 imports in 13 files).
- `okf_validate.py docs`: conformant, 3 known warnings.
- `flutter test` was not run locally for this report (the review worktree has no native build cache, and building it
  would need about 7 GB); the same commit's predecessor `9867ce4f` passed CI run 51847204569 (`checks`: format,
  analyze, `flutter test` with `test/architecture`, the key service job, the generated client's check) and the
  Platform run of PR #211 (Android phone and tablet, `android-build (play)` and `(fdroid)`).
- Line counts: `git show <rev>:<file>` over every `.dart` file in `lib/` and `tool/` at e41f17d and 3c1156a
  (`*.g.dart`, `*.steps.dart` and `key_service_api/` left out; the generated client counted apart); the service with
  `wc -l` over `src/` and `test/`. Imports and line numbers read from the files at 3c1156a.
