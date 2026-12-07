---
type: Architecture
title: Kritzel-Theater architecture
description: Lean arc42 description of Kritzel-Theater, covering goals, constraints, context, solution strategy, building blocks, crosscutting rules, decisions, risks and glossary.
tags: [architecture, arc42]
status: draft
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-07T17:45:00Z }
sources:
  - id: first-draft
    resource: repository root, FIRST_DRAFT.md
    title: FIRST_DRAFT.md (product decisions and research)
---

# Kritzel-Theater: Architecture
Lean arc42. Sections are added when they have content. Status: designed 2026-12-07; the ADRs are
*proposed* until the owner accepts them.

## 1. Introduction and goals
Families photograph a kid's drawing. The app cuts out the figures on the device, names them with a vision LLM,
writes a short story script from a typed or spoken prompt (or the family's own lines), and performs it as a live
paper-puppet show with captions and on-device voices. Parent and kid use it together on a phone or tablet.[^first-draft]

**Quality goals** (in priority order):

| # | Quality | Scenario | How it's checked |
|---|---|---|---|
| 1 | Kids' privacy | Without parent consent, scanning a drawing makes no network request. With consent, the only outbound request carries the cropped paper image, `provider.data_collection: "deny"`, and nothing about it is logged. | `ai` tests against a fake HTTP server; only `ai/data` may talk to the network (boundary check + a network-import guard, see §11) |
| 2 | Robust story contract | A script from the LLM, a user edit, an imported `.story` file or an older format version is validated (and migrated) before the theater sees it. Invalid input leads to repair or a friendly error, never a crash on stage. | fixture tests in `story_script` (good, bad, old versions) |
| 3 | Swappable AI per task | Moving one task (naming figures or writing stories) from OpenRouter to an own server or an on-device model changes only `ai/data` and wiring. | review; boundary check keeps providers inside `ai` |
| 4 | Local-first, for phones and tablets | Scanning, cutting out, editing and playing saved stories work in airplane mode; every screen works on phone and tablet sizes. | manual airplane-mode run; widget/golden tests at phone and tablet sizes |

## 2. Constraints
- **AGPL-3.0** with a CLA for outside contributions; SPDX header in every source file; only AGPL-compatible dependencies.
- **F-Droid-friendly default build:** no Firebase, Google Play Services or ML Kit.
- **Kids' data (GDPR-K / COPPA):** no accounts, no analytics, uploads only after parent consent.
- **App only, no own backend** in v1; AI through the parent's own OpenRouter account (bring your own key).
- **Given stack:** Flutter + Flame, Riverpod, drift, opencv_dart, flutter_tts, on-device speech-to-text (ADR-0001).
- **Targets:** Android + iOS, phones and tablets; UI in German and English. Solo owner, agent-assisted development.

## 3. Context and scope
```mermaid
flowchart LR
  family([Parent and kid]) -- "drawing photos, prompts, own lines, watch stories" --> sys[Kritzel-Theater app]
  sys -- "cropped drawing + figure boxes, story requests" --> openrouter[[OpenRouter]]
  openrouter -- "figure names, story scripts as JSON" --> sys
  sys -- "camera, photos, TTS, speech-to-text, secure key storage" --> device[[Device platform]]
  sys -- ".story bundles via share sheet" --> others([Other families])
  sys -- "source code link, AGPL section 13" --> repo[[Source repository]]
```

| External system | Purpose | Protocol / format |
|---|---|---|
| OpenRouter | Connect account (OAuth PKCE returns a user API key); vision model names figures; text model writes scripts | HTTPS, OpenAI-compatible chat completions with JSON-schema output (ADR-0005) |
| Device platform | Camera and photo picker, text-to-speech, speech-to-text, Keychain/Keystore for the key, share sheet | Flutter plugins |
| Other families | Receive and import shared stories | `.story` file: zip with the script JSON and figure PNGs (ADR-0003) |
| Source repository | AGPL "Source code" link in About | browser link |

The app offers no API to other processes. Its only file format crossing devices is `.story`, whose contract is the story script JSON Schema.

## 4. Solution strategy
- **One Flutter app, a modular monolith** (ADR-0001): no backend; the deployable is the app on Android and iOS.
- **Feature modules by domain, Flutter's layers inside** (ADR-0002): `lib/features/<module>/` with `domain/` (pure Dart),
  `data/` (repositories, drift, plugins, HTTP; private) and `presentation/` (widgets, Riverpod providers). One barrel file
  `<module>.dart` per module is its public API. Riverpod for state and wiring, `go_router` for navigation (cheap to change, no ADR).
- **The story script is the central contract** (ADR-0003), owned by the pure `story_script` module: schema-first JSON,
  versioned, validated and migrated in one place. The theater depends on it and on nothing else.
- **Each module owns its data** (ADR-0004): its own drift database and file folder; other modules refer to its data by id.
- **One gate off the device** (ADR-0005): only `ai` talks to AI providers and enforces consent, `data_collection: deny`,
  kid-safe prompting and output checks; consumers express *what* they need through their own small ports.
- Quality goals: 1 and 3 by ADR-0005; 2 by ADR-0003; 4 by on-device CV/TTS/STT and local storage (ADR-0004).

| Subdomain | Type | Module |
|---|---|---|
| Story format and validation | core | `story_script` |
| Puppet performance | core | `theater` |
| Figure extraction from drawings | core | `drawings` |
| Story writing, editing, keeping, sharing | supporting | `stories` |
| AI access and privacy gate | generic (behind a policy) | `ai` |

## 5. Building block view
### Level 1
```mermaid
%% arch:level-1
flowchart LR
  subgraph app_[Kritzel-Theater app]
    shell["app shell (lib/app)"]
    stories[stories]
    drawings[drawings]
    theater[theater]
    story_script[story_script]
    ai[ai]
  end
  shell -- "routes, wiring, settings" --> stories
  stories -- "validate, migrate" --> story_script
  stories -- "cast figures, sprites, import/export" --> drawings
  stories -- "play" --> theater
  stories -- "write script" --> ai
  drawings -- "name figures" --> ai
  theater -- "read script" --> story_script
  ai -- "chat + vision, OAuth PKCE" --> openrouter[[OpenRouter]]
  drawings -- "camera, photos" --> device[[Device platform]]
  theater -- "text-to-speech" --> device
```
Solid arrow = call through the module's barrel file. The app shell (composition root) may use every module; only one
arrow is drawn to keep the diagram readable. `lib/core/` (shared technical code) is left out: every module may use it,
it uses no module.

| Block | Responsibility (one sentence) | Owns data | Public interface |
|---|---|---|---|
| [`story_script`](../modules/story_script.md) | Defines, validates and migrates the versioned story script format. | JSON Schema and fixtures (no runtime data) | `story_script.dart`: script model, `checkLimits`, later parse/validate/migrate |
| [`theater`](../modules/theater.md) | Performs a story script as a paper-puppet show with captions and voices. | none | `theater.dart`: theater screen taking a script and a sprite loader |
| [`drawings`](../modules/drawings.md) | Turns a photo of a drawing into named, cut-out figures and keeps them. | drawings, figure sprites and masks, names, kinds | `drawings.dart`: scan/review screens, figure lookup, sprite bytes, figure import |
| [`stories`](../modules/stories.md) | Writes, edits, keeps, shares and plays stories. | saved stories (script JSON, title, dates) | `stories.dart`: story screens, story list |
| [`ai`](../modules/ai.md) | Connects the parent's OpenRouter account and is the only way off the device for AI requests. | API key (secure storage), consent, model per task | `ai.dart`: AI gateway (structured completion per task), connect and consent screens |
| `app shell` (`lib/app`, `lib/main.dart`) | Composition root: router, home, settings hub, about, wiring. | app settings (language) | none |
| `core` (`lib/core`) | Technical helpers without business rules: storage paths, theme, l10n, parent gate. | none | imported directly |

**Dependency rules:** modules use only each other's barrel file `lib/features/<module>/<module>.dart`; inside a module,
`presentation → data → domain`, and `domain/` imports no Flutter, plugin, database or HTTP package and no `lib/core`;
`data/` is never exported; `lib/core` imports no module. Allowed module dependencies are exactly the arrows above; no cycles.
Enforced by `python3 scripts/check_boundaries.py` (config `architecture-rules.json`, which also compares this diagram with the code).

## 8. Crosscutting concepts
- **Privacy and logging:** no logging, crash reporting or analytics of images, prompts, names or story text in any module.
  Network access to AI providers exists only in `ai/data` (ADR-0005).
- **Language:** every user-facing string comes from l10n (German + English, `lib/core`); the story language follows the app language.
- **Phone and tablet:** layouts adapt by width (one column on phones, side by side on tablets); the stage keeps a fixed
  aspect ratio with letterboxing; touch targets are large enough for kids.
- **Parent gate:** settings, OpenRouter connection, costs, sharing and deleting sit behind the parent gate from `lib/core`;
  the router in the app shell marks which routes need it.
- **Licensing:** SPDX header `AGPL-3.0-or-later` in every source file; new dependencies are licence-checked before they are added.

## 9. Architecture decisions
- [ADR-0001](adr/0001-flutter-app-without-backend.md): one Flutter app without own backend; given stack.
- [ADR-0002](adr/0002-module-layout.md): feature modules by domain, Flutter layers inside, barrel files, boundary check.
- [ADR-0003](adr/0003-story-script-contract.md): schema-first, versioned story script owned by `story_script`.
- [ADR-0004](adr/0004-data-ownership.md): one drift database and file folder per module, references by id.
- [ADR-0005](adr/0005-ai-gateway.md): all AI traffic through the `ai` module; hand-written OpenRouter client.

## 11. Risks and technical debt
- **Segmentation quality on real drawings** (overlaps, pencil, coloured paper): mitigated by manual merge/split and mask
  editing; the `Segmenter` port keeps a better segmenter (Apple Vision, MobileSAM) a drop-in for `drawings/data`.
- **opencv_dart app size and build complexity** on both platforms: measure in M2; fall back to a smaller CV subset if needed.
- **LLM output reliability** (invalid JSON, broken caps, unsafe text): schema-constrained output, validation, one repair
  round-trip, then a clear error (ADR-0003, ADR-0005).
- **Voice and motion sync** depends on TTS completion events, which differ between Android and iOS: the timeline runner
  waits on a `Voice` port and is tested with a fake.
- **No network guard yet:** the rule "only `ai/data` talks to the network" is not machine-checked; add a test that fails
  when `package:http` (or `dart:io` HTTP) is imported outside `ai/data` (TASKS.md).
- **`stories` is the busiest module** (depends on four others). Seam if it grows: split `.story` sharing into its own module.

## 12. Glossary
| Term | Meaning |
|---|---|
| Drawing | The photographed paper, cropped to the sheet (`drawings`). |
| Candidate | A cut-out the segmenter found but the family hasn't confirmed yet (`drawings`). |
| Figure | A confirmed cut-out with a sprite (transparent PNG), mask, kind and name, kept in the library (`drawings`). |
| Cast member / role | A part in one story, played by a figure; refers to it by id (`story_script`). |
| Narrator | The voice telling the story; not a cast member. |
| Script | The versioned JSON document describing cast, scenes and timeline (`story_script`). |
| Story | A saved script plus title and dates, which the family can edit, play and share (`stories`). |
| Line | One `say` step: text spoken by a cast member or the narrator. |
| Stage | The theater's Flame canvas on which a script is performed. |

[^first-draft]: FIRST_DRAFT.md (product decisions and research)
