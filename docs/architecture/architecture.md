---
type: Architecture
title: Kritzel-Theater architecture
description: Lean arc42 description of Kritzel-Theater, covering goals, constraints, context, solution strategy, building blocks, crosscutting rules, decisions, risks and glossary.
tags: [architecture, arc42]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T23:30:00Z }
sources:
  - id: first-draft
    resource: repository root, FIRST_DRAFT.md
    title: FIRST_DRAFT.md (product decisions and research)
---

# Kritzel-Theater: Architecture
Lean arc42. Sections are added when they have content. Status: designed 2026-12-07; ADR-0001 to ADR-0005
accepted by the owner the same day.

## 1. Introduction and goals
Families photograph a kid's drawing. The app cuts out the figures on the device, names them with a vision LLM,
writes a short story script from a typed or spoken prompt (or the family's own lines), and performs it as a live
paper-puppet show with captions and on-device voices. Parent and kid use it together on a phone or tablet.[^first-draft]

**Quality goals** (in priority order):

| # | Quality | Scenario | How it's checked |
|---|---|---|---|
| 1 | Kids' privacy | Without parent consent, scanning a drawing makes no network request. With consent and only when the family starts it, a request carries the straightened paper image (the AI scan), one cut-out figure on white (its parts) or a contact sheet of a stage set's painted scenes (its description), plus text metadata (figure names, what they are, descriptions, tags); every request has `provider.data_collection: "deny"`, and nothing about it is logged. A spoken prompt is recognized on the device; the device's recognition service (which may send the voice to Apple or Google) listens only after a parent switched it on ([ADR-0024](adr/0024-speech-recognized-on-the-device.md), the owner's exception). | `ai_access` tests against a fake HTTP server; only `ai_access`'s parts' `data/` folders may talk to the network (`test/architecture/network_guard_test.dart`); the dictation route tests, `native_dictation_guard_test.dart` and the channel's `route` checked on every device (`integration_test/dictation_test.dart`) |
| 2 | Robust story model | A script from the LLM, a user edit, an imported `.story` file or an older storage version is decoded (and migrated) into the model and validated before the theater sees it. Invalid input leads to repair or a friendly error, never a crash on stage. | validation tests in `stories/script`; codec fixtures (good, bad, old versions) in `stories` |
| 3 | Swappable AI per task | Moving one task (naming figures or writing stories) from OpenRouter to an own server or an on-device model means a new adapter of that task's port, or a provider change in `ai_access`; no domain code changes. | review; domains depend only on their ports |
| 4 | Local-first, for phones and tablets | Scanning, cutting out, editing and playing saved stories work in airplane mode; every screen works on phone and tablet sizes. | manual airplane-mode run; widget/golden tests at phone and tablet sizes |

## 2. Constraints
- **AGPL-3.0** with a CLA for outside contributions; SPDX header in every source file; only AGPL-compatible dependencies.
- **F-Droid-friendly default build:** no Firebase, Google Play Services or ML Kit; with ADR-0027 only the Android
  `play` flavour may carry Play Integrity and Play Billing, the `fdroid` flavour carries none (§8 "Builds").
- **Kids' data (GDPR-K / COPPA):** no accounts, no analytics, uploads only after parent consent.
- **App only, no own backend** in v1; AI through the parent's own OpenRouter account (bring your own key).
- **Given stack:** Flutter + Flame, Riverpod, drift, opencv_dart, flutter_tts, on-device speech-to-text (ADR-0001;
  built as own channels over the platforms' recognizers in `audio`, ADR-0024);
  `flutter_onnxruntime` (the own voices) and `audioplayers` (clips) in `audio` (ADR-0021, ADR-0019);
  `flutter_onnxruntime` also in `drawings` (the cut-out model, ADR-0025; the image check's model, ADR-0042).
- **Targets:** Android + iOS, phones and tablets; UI in German and English. Solo owner, agent-assisted development.
- **Minimum versions:** iOS 16.0 (owner, 2026-12-19: the own voices' ONNX Runtime binding needs it, ADR-0021); Android
  `minSdk` = Flutter's default (24).

## 3. Context and scope
```mermaid
flowchart LR
  family([Parent and kid]) -- "drawing photos, prompts, own lines, recorded lines, watch stories" --> sys
  subgraph boundary[Kritzel-Theater: app + key service]
    sys[Kritzel-Theater app]
    keys[Kritzel key service]
  end
  sys -- "install id, attestation, invite code, store purchase proofs (Kritzel AI; never drawings, prompts or stories)" --> keys
  keys -- "a per-install key, its allowance" --> sys
  sys -- "the straightened drawing, story requests (own key or the Kritzel AI key)" --> openrouter[[OpenRouter]]
  openrouter -- "names, roles, descriptions, boxes; story scripts as JSON" --> sys
  keys -- "create, limit, delete keys" --> management[[OpenRouter's management API]]
  keys -- "decode the integrity verdict" --> play[[Google Play Integrity]]
  sys -- "buy, restore, finish the Kritzel AI subscription (store builds)" --> stores[[App Store, Google Play]]
  stores -- "renewal, refund, expiry notifications; subscription state" --> keys
  sys -- "camera, photos, microphone (recordings), TTS, speech-to-text (on device; the device service only by a parent's choice), secure key storage, App Attest, Play Integrity" --> device[[Device platform]]
  sys -- ".story bundles via share sheet" --> others([Other families])
  sys -- "source code link, AGPL section 13" --> repo[[Source repository]]
  sys -- "links in About and legal: privacy policy, terms, help, imprint" --> website[[Website kritzeltheater.app]]
```

| External system | Purpose | Protocol / format |
|---|---|---|
| OpenRouter | Connect account (OAuth PKCE returns a user API key); vision model describes a drawing and names its figures (AI scan, ADR-0017) and describes a stage set from one contact sheet of its scenes (`stories`, ADR-0017 amendment); text model writes scripts | HTTPS, OpenAI-compatible chat completions with JSON-schema output, hand-written client (ADR-0005) |
| Kritzel key service (ours, inside the system boundary) | Kritzel AI (plan kritzel-ai-provider): registers an install (anonymous install id, attestation or an invite code) and answers its own OpenRouter key with an allowance; redeems an invite code later; confirms a store subscription and deletes the key on Disconnect (plan subscription); never receives drawings, prompts or story text (ADR-0027) | HTTPS JSON, client generated from the committed OpenAPI spec (`services/key_service/openapi.json`) |
| Device platform | Camera and photo picker, microphone (recorded lines, kept on the device), text-to-speech, speech-to-text (on the device; the platform's recognition service, which may send the voice to Apple or Google, only when a parent switched it on, ADR-0024), Keychain/Keystore for the keys, share sheet; App Attest (iOS) and Play Integrity (Play build only) for Kritzel AI's registration | Flutter plugins (the recorder: `record`); own method channels (Personal Voice, dictation, App Attest, Play Integrity) |
| App Store, Google Play (store builds) | The Kritzel AI subscription (plan subscription, off until the public release): the store sells and renews it, the app buys, restores and finishes it through `in_app_purchase` (Play Billing in the `play` flavour only) | StoreKit 2, Play Billing; the app sends the signed transaction or purchase token to the key service |
| Other families | Receive and import shared stories | `.story` file: zip with the story in the versioned storage format, figure PNGs and attachments (ADR-0003) |
| Source repository | AGPL "Source code" link in "About and legal" | browser link |
| Website `kritzeltheater.app` (ours, published from `website/`) | The privacy policy, the allowance terms, help and the imprint in German and English, linked from "About and legal" and the store listings; plain HTML and CSS with no scripts, cookies or outside requests, built by `scripts/build_website.py` with the imprint from `assets/legal/impressum.json` (the owner's private details from the repository secrets via the git-ignored `impressum.local.json`, never committed), checked by `scripts/check_website.py` and deployed to GitHub Pages by `.github/workflows/pages.yml` once the owner enables it (plan [privacy-and-store-texts](../plans/m5-easy-ai-access-content-safety-8-privacy-and-store-texts.md)) | browser link (`url_launcher`); the app sends nothing to it |

The key service ([page](../services/key-service.md), [ADR-0027](adr/0027-kritzel-ai-per-install-keys.md); built,
used by the app's store builds since plan kritzel-ai-provider, not yet deployed) talks to these systems:

| External system (key service) | Purpose | Protocol / format |
|---|---|---|
| Cloudflare (Workers, D1) | hosts the service and its database of hashes, days and counters | the Workers runtime; D1 (SQLite) through a binding |
| OpenRouter's management API | creates one key per install with a limit, assigns the project's guardrail, reads what is left, changes and deletes keys; the management key can't call models | HTTPS JSON, `/api/v1/keys`, `/api/v1/guardrails/{id}/assignments/keys` |
| Apple App Attest | the iOS app's attestation, verified in the service against Apple's App Attestation Root CA (no call to Apple) | CBOR attestation object with an X.509 chain |
| Google Play Integrity | the Play build's integrity verdict, decoded through Google's API with a service account | HTTPS JSON, `decodeIntegrityToken`, OAuth JWT bearer |
| App Store (plan subscription) | signed transactions and App Store Server Notifications V2, verified in the service against Apple Root CA - G3 (no call to Apple, no API key) | JWS (ES256) with an `x5c` chain; notifications POSTed to `/v1/notifications/apple` |
| Google Play Developer API, Cloud Pub/Sub (plan subscription) | a subscription's state (`purchases.subscriptionsv2`) with the same service account; real-time developer notifications pushed by Pub/Sub with an OIDC token | HTTPS JSON; Pub/Sub push to `/v1/notifications/google` |

The app offers no API to other processes. Its only file format crossing devices is `.story`, whose contract is the versioned storage format owned by `stories` (documented by a JSON Schema per version).

## 4. Solution strategy
- **One Flutter app, a modular monolith** (ADR-0001): no backend for the app's data; the deployable is the app on Android and iOS. One exception (ADR-0027): the minimal key service for Kritzel AI (`services/key_service`, Cloudflare Workers with D1), which hands out per-install OpenRouter keys and never sees drawings, prompts or stories (§7).
- **Feature modules by domain, Flutter's layers inside** (ADR-0002): `lib/features/<module>/` with `domain/` (pure Dart),
  `data/` (repositories, drift, plugins, HTTP; private) and `presentation/` (widgets, Riverpod providers). Processes run as **use cases** in the owning module's `domain/` (pure Dart, ports in, no
  `BuildContext`), called by thin controllers; no central application layer (ADR-0002, amendment 2026-12-20). The
  first ones are the scan's steps (`drawings`: `StraightenPhoto` in `scanning`, `AnalyzeDrawing` in `ai_scan`,
  `FigureProposals` in `review`; ADR-0017 amendment) and "make a stage set from pictures" (`stories`:
  `StageSetFromPictures` in `stage_sets`; ADR-0015 note), each called by the screens and controllers that ran it before
  (plan [chain-use-cases](../plans/m4-one-tap-story-1-chain-use-cases.md)); "Balance sizes" is `BalanceScreen` in
  `stories/stage_sets` (review "Lights & stage" H7). The ports between modules are wired in one
  place, `appOverrides()` in `lib/app`, and an unwired one fails safe. A module has up to three kinds of entry
  ([ADR-0041](adr/0041-three-kinds-of-module-entry.md)): the barrel `<module>.dart`, its interface for the app (the
  widgets other modules show, the port-typed providers, the model); where the barrel is not pure, a model entry
  `<module>_model.dart` (the model and ports, pure by its compile closure, for other modules' domain code and for
  composition roots); and later a wiring entry `<module>_wiring.dart` (the adapter bindings for composition roots;
  named, not built). Riverpod for state and wiring; navigation with plain `Navigator` routes for now, `go_router` planned for when the app needs deep links or many routes (cheap to change, no ADR).
- **The story model comes first** (ADR-0003): `stories` owns the formats: the script model and its validation (the pure
  part `stories/script`, ADR-0023) and `Story` (metadata plus a sealed `StoryContent`, v1 only `ScriptedStory`). Every
  JSON format (storage and `.story`, the LLM format) is a serializer in a part's `data/`. New ways to perform a story
  extend the theater (voice sources, renderers), not the model.
- **The theater performs, stories keep the formats** (ADR-0023): the theater loads what a show needs (the script and the
  stage sets from `stories`, figures and pictures from `drawings`, voices and recordings from `audio`, which speaks
  lines and plays clips without knowing scripts, ADR-0019) and owns the screens Play, Try on stage and Play through;
  `stories`' screens reach them through the `StoryStage` port the app shell wires, so `stories` doesn't use `theater`.
  The `editor` module composes the story editor from `stories` (load, save, the script's pure edit operations, play
  through `StoryStage`, the screen chooser), `audio` (the record sheet), the theater's `SceneStartView` (a scene's
  start as the show draws it, with its look since plan editor-scene-looks, with drag and pinch; plan
  manual-adjustment) and `drawings`' figure chooser, and owns
  no stories; `stories`' screens open it through the
  `StoryEditing` port the shell wires.
- **Robustness and extensibility** (ADR-0026, the owner's rule for the whole application, 2026-12-20): readers accept
  and keep well-formed values, fields and steps they don't know, open a newer version's document as far as they
  understand it, reject only what is broken or unsafe and report unknown elements; new vocabularies are open ids or
  definition files, not closed enums, wherever that is safe.
- **Each module owns its data** (ADR-0004): its own drift database and file folder; other modules refer to its data by id.
- **AI behind adapters, one gate off the device** (ADR-0005): domains declare ports (`DrawingAnalyzer` in `drawings`, `StageSetAnalyzer`, `Playwright` and `ScriptAuthor` in `stories`),
  implemented by adapters in the consuming module's `data/`. Every adapter that calls a provider goes through
  `ai_access`, which owns connection and consent and enforces `data_collection: deny`, the audience's preamble (kid-safe by default) and output checks.
- **Bundled models, pinned at build time** ([ADR-0045](adr/0045-models-come-with-the-app.md)): the own voices (`audio`,
  ADR-0021, about 90 MB), the cut assist's model EfficientSAM-S (`drawings`, ADR-0025, 53 MB; about 1 GB of memory while
  it runs, sessions closed after each drawing) and the image check's model (`drawings/image_check`, ADR-0042, 11 MB) come
  with every build; the app downloads none. The large files store their weights at half precision
  (`scripts/shrink_models.py`). They are not in git: `scripts/fetch_assets.py` fetches them from pinned hosts (Hugging Face
  revisions, the repository's releases `cut-out-model-v1` and `half-precision-models-v1`) and checks them by SHA-256
  against their locks; the modules read them through the technical helper `PinnedPack` (`lib/core/pinned_pack.dart`, over
  `pinned_assets.dart`). A build without them falls back (system voice; the cut assist without the model; the image check
  not available: an export goes on with a note, an upload is blocked), but fails the release check unless it is F-Droid's
  (`scripts/check_release_bundle.py`); `scripts/check_app_size.py` checks the download size against the owner's marks.
- Quality goals: 1 and 3 by ADR-0005 and ADR-0016; 2 by ADR-0003; 4 by on-device CV/TTS and local storage (ADR-0004);
  speech-to-text on the device (`audio`'s part `dictation`, ADR-0024).

| Subdomain | Type | Module |
|---|---|---|
| Story script model and validation | core | `stories` (part `script`) |
| Puppet performance | core | `theater` |
| Story editing (the session of one editor) | supporting | `editor` |
| Speech synthesis, playback, dictation, recordings | generic | `audio` |
| Figure extraction from drawings | core | `drawings` |
| Story writing, keeping, sharing; stage sets | supporting | `stories` |
| The shared vocabulary of the family's things (references, tags, "where used") | shared kernel | `resources` |
| AI access and privacy gate | generic (behind a policy) | `ai_access` |
| The app's look: presets, themes, media, fonts, the family's choice (ADR-0031) | supporting | `themes` |

## 5. Building block view
### Level 1
```mermaid
%% arch:level-1
flowchart LR
  subgraph app_[Kritzel-Theater app]
    shell["app shell (lib/app)"]
    editor[editor]
    theater[theater]
    stories[stories]
    drawings[drawings]
    audio[audio]
    resources[resources]
    ai_access[ai_access]
    themes["themes<br/>(used by the presentation of every module with screens)"]
  end
  shell -- "routes, wiring (StoryStage, StoryEditing, usage), settings" --> theater
  editor -- "load, save, edit operations, play from a scene (StoryStage)" --> stories
  editor -- "record sheet, recordings, screen hint" --> audio
  editor -- "scene start view (stage), its images" --> theater
  editor -- "figure chooser" --> drawings
  theater -- "story to play, stage sets, script model, validate" --> stories
  theater -- "figures, pictures, palettes" --> drawings
  theater -- "voices, playback, sound focus, screen hint" --> audio
  stories -- "FigureCatalog, plates, flat images, backdrop handover" --> drawings
  stories -- "AI: write script, describe stage sets" --> ai_access
  stories -- "dictation (the story wish), screen hints" --> audio
  stories -- "refs, tags, usage" --> resources
  drawings -- "refs, tags, usage" --> resources
  audio -- "refs, tags, usage" --> resources
  theater -- "tags (light words)" --> resources
  editor -- "the figure chooser's query" --> resources
  drawings -- "AI scan: describe, name, find figures" --> ai_access
  drawings -- "spoken screen hints" --> audio
  ai_access -- "chat + vision, OAuth PKCE" --> openrouter[[OpenRouter]]
  ai_access -- "register, invite, purchases, disconnect (Kritzel AI)" --> keys[[Kritzel key service]]
  drawings -- "camera, photos" --> device[[Device platform]]
  audio -- "text-to-speech, audio out, voice packs, Personal Voice, speech-to-text, microphone" --> device
```
Solid arrow = call through the module's barrel file (`editor` since plan
[record-in-place](../plans/m4-story-writing-8-record-in-place.md), ADR-0023; `editor → theater` and `editor →
drawings` since plan [manual-adjustment](../plans/m4-story-writing-9-manual-adjustment.md); `theater → resources`, an
allowed dependency, used since plan [lights-and-toolkit](../plans/m4-lighting-looks-5-lights-and-toolkit.md) to read a
figure's light and glow words; `editor → resources`, an allowed dependency too, used since plan
[library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md) for the figure chooser's search). The app shell (composition root) may use
every module; only one arrow is drawn to keep the diagram readable. Level 1 shows the app's blocks; the Kritzel key
service is the system's second deployable ([§3](#3-context-and-scope), [§7](#7-deployment-view),
[its page](../services/key-service.md)), drawn beside them only as the end of `ai_access`'s arrow. `lib/core/` (shared technical code) is left out: every module may use it,
it uses no module. `themes` (the look, [ADR-0031](adr/0031-themes-module.md), plan
[themes-module](../plans/m5-themes-design-1-themes-module.md)) is drawn as a block with its note instead of six arrows:
it uses no module, and `ai_access`, `audio`, `drawings`, `stories`, `theater` and `editor` may use it from their
`presentation/` code (`foundationModules` in `architecture-rules.json`: the checker wants the block, not the arrows
into it).

| Block | Responsibility (one sentence) | Owns data | Public interface |
|---|---|---|---|
| [`theater`](../modules/theater.md) | The performance: loads a story or a stage set (script and stage sets from `stories`, figures and pictures from `drawings`, voices and clips from `audio`) and plays it as a paper-puppet show with captions and each scene's look; owns Play, Try on stage and Play through (ADR-0023) and the look definitions (ADR-0028). Level 2: enforced parts (`performance`, `stage`, `captions`, `lighting`, `scene_look`, `looks`, `weather`, `particles`, `effects`), [structure](../modules/theater.md#structure-level-2). | stage settings (speaker cue, caption style, weather looks) and the device's measured detail level (`theater.stage.detail`, ADR-0037); the look definitions (`assets/theater/looks/`, read-only) | `theater.dart`: `TheaterScreen` (a `ValidScript`, the story language, `TheaterImages` for sprites, drawings and their palettes, optional `VoiceSource` and `TheaterClips`; default voice from `audio`), the `TheaterClips` port (ADR-0022), `StageSettingsScreen` ("Stage"), `TryOnStageScreen` with `ShowChoice`, `TheaterStoryStage` (its side of `stories`' `StoryStage`, wired by the shell), `TheaterLookVocabulary` (its side of `stories`' `LookVocabulary`, wired by the shell) |
| [`editor`](../modules/editor.md) | The story editor: a stored story's scenes and lines, edit a line's text, record a line in place, play from a scene, a scene's stage (drag a role's start place, pinch its size, swap the figure for the story or one scene, swap the background), undo and redo; composed of `stories`, `audio`, the theater's `SceneStartView` and `drawings`' figure chooser; owns no stories, holds only the session (ADR-0023). | none (the session) | `editor.dart`: `StoryEditorScreen`, `EditorStoryEditing` (behind `stories`' `StoryEditing`, wired by the shell) |
| [`audio`](../modules/audio.md) | The family's sounds and voices: plays clips as they are and speaks lines with the own voices, the device's text-to-speech or the Personal Voice (ADR-0019). Turns speech into text on the device (ADR-0024). Keeps the family's recordings (record sheet, Sounds tab). Speaks the screens' hints under one sound focus (plan screen-hints). Level 2: enforced parts (`playback`, `voices`, `dictation`, `recordings`, `hints`), [structure](../modules/audio.md#structure-level-2). | voice choices (preferred and narrator voice per language, tempo; legacy keys `theater.*`), the own voices' packs (bundled; unpacked copies on Android) and the clip cache (ADR-0021); the dictation setting `audio.dictation.allowDeviceService`; the hints' memory `audio.hints.on`, `audio.hints.heard`; the recordings (`audio.sqlite`, AAC `.m4a` files in `<app documents>/audio/`, ADR-0019 amendment) | `audio.dart`: the `VoiceSource` port with `SpokenLine`, `VoiceShape`, `VoiceLimits` (no script types), `deviceVoiceProvider`, `voicePacksProvider` (the one wiring point of the voice packs), `registerVoiceLicences`, `VoiceSettingsSection`, `DictationSettingCard`, `HintSettingCard` (composed by the shell's "Sound and speech" page), `ScreenHint` with `HintLine`, `SoundFocus` with `soundFocusProvider`, `AudioPlayback` with `Clip`, `DevicePlayback`; the `Dictation` port with `dictationRoute`, `dictationProvider`, `ensureDictation`, `DictationButton`; `Recording`, the `RecordingCatalog` read port, `Recorder`, `showRecordSheet`, `SoundsTab`, `RecordingTidier`; model entry `audio_model.dart` (ADR-0040, ADR-0041) |
| [`drawings`](../modules/drawings.md) | Turns a photo of a drawing into named, cut-out figures and background plates and keeps them; paints flat images; checks the pictures a family is about to export or upload on the device (ADR-0042). Level 2: seven enforced parts, [structure](../modules/drawings.md#structure-level-2). | drawings, figure sprites and masks, background plates, names, default roles, tags, metadata, AI scan records, parts records and assessment records (`drawings.sqlite`), the cut-out model and the image check's model (bundled; checked copies on Android) | `drawings.dart`: scan/review screens, the library's tab bodies (`FiguresTab`, `ImagesTab`) and shared library widgets, `DrawingFigureChooser`, the read port `FigureCatalog` (figures, drawings, bytes, metadata, tag counts, `lights`: a plate's light sources as `DrawingLight` with `resources`' `LightTags`; ADR-0018), `BackgroundPlates` (plates, the chosen plate's delete), `FlatImages` (paints a fill or plate with placed figures), `ContactSheets` (a stage set's scenes on one sheet for its analysis), `BackdropHandover` (old saved backdrops, read once), the AI scan's vocabulary (`SizeClass`, `AiTagChips`; `TagSet` comes from `resources`), `MakeStageSetDrafts`, the `SampleDrawings` port (installs the sample pack's drawings with fixed ids, plan sample-stories), `resourceUsageProvider` ("Used in", "By story", delete dialogs; wired by the shell), the image check (`CheckPictures`, `decideShare`, `sharePicturesAfterCheck` for the `.story` export and the upload; ADR-0042), figure import (M5); model entry `drawings_model.dart` for other modules' domain code (ADR-0041) |
| [`stories`](../modules/stories.md) | Writes, keeps and shares stories and keeps their formats (the script model and its validation, `Story`, the storage and LLM formats) and the stage sets. Level 2: enforced parts (`script`, `stage_sets`, `library`, `writing`: the stager (`ScriptAuthor` on `ai_access`), the one write path `WriteStory` that runs the writer's pipeline, no screens; `translation`: the translator (`StoryTranslator` on `ai_access`, `TranslateStory`), no screens; `maker`: "Make a story" and the review, the doors, the library trip, "Translate this story"'s screen (review "Lighting & looks" F1); `one_tap`: the "Create a story" chooser, the one-tap ways and the library tabs' story doors; `ai_wishes`: what the writer's AI asked for, ADR-0029; `playwright`: the craft cards (tones, genres, story ideas, the playwright's prompt cards) as data and the deal, the plan and the play with the `Playwright` port on `ai_access`, ADR-0038; later `sharing`), [structure](../modules/stories.md#structure-level-2). | stage sets with their tags, flat images and the AI's descriptions (`stories.sqlite`, ADR-0015, ADR-0017); stories in the storage format (v6, ADR-0022, ADR-0026: unknown parts kept, newer stories read as far as understood; ADR-0028: looks by open ids; ADR-0030: effects by open hierarchical ids) with what each uses, their marks and "based on" (schema v4, plan prompt-screen), attachments (M4); what the writer's AI asked for (`shared_preferences` key `stories.aiWishes`, ADR-0029) | `stories.dart`: the script model whole (`StoryScript`, `validateScript` → `ValidScript`, limits; format v6, ADR-0022, ADR-0028, ADR-0030); Story model (`Story`, sealed `StoryContent`, `ScriptedStory`, `StoryBrief`); the `StoryStage` port (`storyStageOverrides`, wired by the shell), what the theater reads (`playableStoriesProvider`, `StageSetCatalog`, `stageSetCasting`, `ShowFigure`, the stage set canvas); the library's `StageSetsTab` and `StoriesTab` (the stored stories: make, filter, play in their language, open a draft, make a new story from one, delete), the writer's doors `openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom` (passed by the shell to the tabs), `StageSetFromImageScreen`, `makeStageSetFromImages` and `makeStageSetDrafts` (drafts from the AI scan), `storiesResourceUsageProvider` and `storiesUsageOverrides` (its `ResourceUsage` answer for the shell to wire); the script's pure edit operations (`LinePath`, `setLineText`, `attachRecording`, `removeRecording`), `StoryLibrary` and the `StoryEditing` port (`storyEditingOverrides`, wired by the shell); the `SampleStories` and `SampleStageSets` ports (install the sample pack's stories and stage sets, plan sample-stories; `SampleStories.removeMarked` and `castOnDevice` for the developer entry, ADR-0029); `AiWishesScreen` ("What the AI asked for", for the settings hub; ADR-0029); no stage set write port: other modules read stage sets only through `StageSetCatalog` (review "Lighting & looks" F4); model entry `stories_model.dart` (ADR-0040, ADR-0041) |
| [`ai_access`](../modules/ai_access.md) | Access and privacy gate for AI providers: both ways to the AI (the family's own key, Kritzel AI in store builds), connection, consent, the audience's preamble and the language check, policy on every request, the consumers' answer checks with one repair. Level 2: five enforced parts (`safety`: the audiences, their preambles, the word check; `gateway`: the gateway, the provider port with definitions as data, consent, cost gate; `settings`: the AI settings screen and its cards, the model picker, the language check's dialogs; store-only `kritzel_ai`: Kritzel AI's registration and key; store-only `purchases`: its subscription; plans provider-port, audience-setting, kritzel-ai-provider, subscription), [structure](../modules/ai_access.md#structure-level-2). | API key (secure storage), the provider definitions (`assets/ai_access/providers.json`) and the chosen one, consent, model per slot (ADR-0016), the free models' switch, the cost gate's setting and today's spend, the audience setting with the extra rules, the fine words (`shared_preferences`); the word lists (`assets/ai_access/word_lists/`); Kritzel AI's config (`assets/ai_access/kritzel_ai.json`) and its secure entries (install id, install secret, key; store builds) | `ai_access.dart`: `AiGateway` (structured or plain-text completion per model slot with the consumer's answer check and one repair, cost estimate), request, result and failure types, `AiProblem` with its messages, `PortableSchema` and `checkPortableSchema`, `AnswerReader`, `AiSettingsScreen` (the way, connect, consent, daily limit, who the stories are for, fine words, model per slot), `ensureAiConsent`, `ensureAiSend`, `AiSendNotice`, the language check's dialogs (`resolveUnsuitable`, `resolveUnsuitableInput`, `confirmShowAnyway`), "Report this" (`reportAiOutput`, `reportThisLabel`), `AiAudience` and `AudienceRules`, `startAiAccess`, providers; the store entry `ai_access_store.dart` (`aiAccessStoreOverrides`, only for `lib/app/store_wiring.dart`) |
| [`themes`](../modules/themes.md) | How the app looks, for whom, and paints it (ADR-0031): the look's definitions (presets, themes, media) as data, the family's chosen look, the rules of pace, first visit and the graphite variant, the bundled fonts with their licences, and the painter (part `media`: four renderers, pen fonts, drawing in stroke by stroke into a kept picture, a picture cache with a byte budget; plan media-painter) and the components (part `components`: the scope around `MaterialApp` with a Material theme built from the preset, three shape languages, the components screens are built from, the icon files, the caption components and the cut-out frame; plan theme-components) and choosing the look (part `settings`: the first-start question "Who is the app for?" and the settings section "Look"; plan look-setting). Uses no module; used only from `presentation/` code and the app shell. Level 2: enforced parts (`definitions`, `media`, `components`, `settings`), [structure](../modules/themes.md#structure-level-2). | the definitions (`assets/themes/themes.json`, `media.json`, `presets.json`, read-only), the reading fonts and the pen fonts' stroke data with their licences (`assets/themes/fonts/`, `assets/themes/strokes/`), the icon forms and logos (`assets/themes/icons/`, `assets/themes/logos.json`), the family's choice (`shared_preferences`: `themes.preset`, `themes.graphite`, `themes.lessMotion`, `themes.sounds`) and what the app remembers about choosing it (`themes.firstStartDone`, `themes.firstStartAsked`, `themes.offeredFor`, `themes.offeredAudienceFor`) | `themes.dart`: the model (`PresetId`, `LookPreset`, `ThemeDefinition` with `ThemeShapes`, `MediumDefinition` with `MediumRenderer`, `LookCatalog`, `DefinitionProblem`, the `LookSource` port), the choice (`LookChoice`, `GraphiteUse`, the `LookChoiceStore` port), the rules (`paceFor`, `fitWriting`, `writingSeconds`, `ScreenVisits`, `graphiteVariantFor`), the providers (`lookCatalogProvider`, `lookChoiceProvider`, `currentPresetProvider`, `initialLookChoiceProvider`, `lookChoiceStoreProvider`, `lookSourceProvider`) and `registerThemeLicences` |
| [`resources`](../modules/resources.md) | The vocabulary the modules share about the family's things: resource references, the tag rules (ADR-0020) and the one query shape for finding things (ADR-0032). | none | `resources.dart`: `ResourceRef`, `ResourceKind`, `ResourceOrigin`, `TagLimits`, `normalizeTag(s)`, `tagKey`, `compareTags`, `countTags` with `TagCount`, `SampleFiles` (how an owner reads its part of the sample pack), `LightTags` (the one reading of the light and glow words, review "Lighting & looks" F2), the `ResourceUsage` port with `ResourceUse` and `NoResourceUsage` ("where used", answered by the using module); later `ResourceInfo`, `ResourceSearch` |
| `app shell` (`lib/app`, `lib/main.dart`, `lib/main_fdroid.dart`) | Composition root: the two entry points (`lib/main.dart` for Play and the App Store with the store-only adapters of `store_wiring.dart`, `lib/main_fdroid.dart` for F-Droid; both call `runKritzelTheater(StoreBuild)`, §8 "Builds"), home, the library screen (`LibraryHomeScreen`: tabs Stories, Pictures, Figures, Stage sets, Sounds, bodies from the modules; it opens on Stories and then on the tab used last, `libraryTabProvider`; a trip into the library scopes the tab and the tabs' queries again, plan library-filter-sort), the first-start question before home for a new install (`themes`' `LookFirstStart`; `look_start.dart` reads the look and its memory before the first frame and decides: an empty library is asked, an install with a drawing or a story never; plan look-setting), the settings hub (`SettingsScreen`: Language, Look, Stage, Sound and speech, AI, About and legal; behind the parent gate; `LookSettingsScreen` shows `themes`' `LookSettingsSection`; `look_offer.dart` holds the table look ↔ story audience and offers the partner of the one a parent changed, once each: the matching story audience after a look was picked, written through `ai_access`'s `currentAudienceProvider` only after "Yes" and, outside the settings, the parent gate; the matching look after the story audience was changed; ADR-0031's amendment, ADR-0039; `SoundAndSpeechScreen` composes `audio`'s voices section, dictation card and hint card), the home's and the library's spoken hints (`audio`'s `ScreenHint`), wiring (`usage_wiring.dart`: `stories`' "where used" answer into `drawings` and `stories`' `stage_sets`; `stage_wiring.dart`: the theater as `stories`' `StoryStage` and its look definitions as the writer's `LookVocabulary`, from the theater's `lookCatalogProvider`, the one way to them (review "Lighting & looks" F5), and the family's audience setting of `ai_access` as the theater's `ShowAudience` (whom a show without a story plays for; ADR-0039, "As built") and `audio`'s voice of a show, sound focus and device player as the stage's `StageSound` (`stageSoundOverrides()`, ADR-0040); `editor_wiring.dart`: the editor as `stories`' `StoryEditing`; `look_sound_wiring.dart`: `themes`' `InterfaceSounds` on `audio`'s `QuietPlayback` under the one `SoundFocus`, at a fixed low gain (plan motion-and-sound); the answer into `audio`'s recordings), the sample install (`sample_install.dart`: after the first frame each owner installs its part of the sample pack once, the home plays its sample story), the hub's "What the AI asked for" (`stories`' `AiWishesScreen`) and, only in `KRITZEL_DEV` developer builds, the developer entry (`lib/app/developer/`: "Load test stories", ADR-0029); "About and legal" (`about_screen.dart`: the Impressum from `assets/legal/impressum.json` through `impressum.dart`, the privacy summary, the allowance terms in store builds (`storeBuildProvider`), help, the source link and the licences page; plan privacy-and-store-texts); planned: a router (deep links, many routes). | app settings (language), the library's last tab (in memory), the installed sample ids and pack version (`shared_preferences`) | none |
| `core` (`lib/core`) | Technical helpers without business rules: storage paths, l10n (the app's look is the module `themes`'), parent gate, the `Crayon` drawing toolkit (the demo drawings, the stage's focus pointer), pinned asset files (`pinned_pack.dart` over `pinned_assets.dart`: the packs of the voices, the cut-out and the image check's model with their locks, checked copies and licence texts, ADR-0045), a timer that can be held (`pausable_timer.dart`: the player's pause, plan player-pause). | none | imported directly |

**Dependency rules:** modules use only each other's barrel file `lib/features/<module>/<module>.dart` or its **model
entry** `lib/features/<module>/<module>_model.dart` (ADR-0040, [ADR-0041](adr/0041-three-kinds-of-module-entry.md):
`stories_model.dart`: the script model, the Story model, the stage set model and the format reader `decodeStory`;
`audio_model.dart`: the voice, playback and sound focus ports and the recordings' catalog port;
`drawings_model.dart`: the drawing and figure model, the stage layout, the flat image rule and `FindFigures`;
`resources.dart` is pure itself). Who imports which entry: `domain/` code of another module imports a model entry (or
an entry pure as a whole); `presentation/` code and the composition roots use the barrel; composition roots may also
import model entries and root entries. **Domain purity is the compile closure** (ADR-0041): every `domain/` file,
every part model entry and every module model entry compiles no Flutter, plugin, database or HTTP library, no
`presentation/` file and no `data/` file but the reader named in `modelEntryReaders`, whatever `show` names; the
checker names the shortest chain. A barrel shows only providers typed by a `domain/` type or named exceptions
(`test/architecture/port_providers_test.dart`); a module model entry shows only names its barrel shows
(`test/architecture/model_entries_test.dart`). Inside a module,
`presentation → data → domain`, and `domain/` imports no Flutter, plugin, database or HTTP package and no `lib/core`;
`data/` is never exported; `lib/core` imports no module. Allowed module dependencies are exactly the arrows above,
plus `themes` for `ai_access`, `audio`, `drawings`, `stories`, `theater` and `editor`, from their `presentation/` code
only (ADR-0031; guard `test/architecture/themes_use_guard_test.dart`); no cycles.
The app shell (`lib/main.dart`, `lib/main_fdroid.dart`, `lib/app/`, any Dart file under `lib/` outside the modules and `lib/core`) uses a module
only through its barrel file (or a model entry) too, checked since review "Lighting & looks" (F3); `tool/` is harness
code (§8). The theater's **stage entry** `theater_stage.dart` (the stage alone, without `performance`, with its sound
port `StageSound` that the composition root fills in `stage_wiring.dart`; ADR-0040) is imported only from outside
`lib/features` (`rootEntries`); its compile closure is guarded by `test/architecture/stage_closure_guard_test.dart`.
A **second composition root** outside `lib/` is the web stage (`webplayer/webstage/`, its own Flutter package
`kritzel_web_stage` depending on the app by path; plan [web-stage-spike](../plans/m5-single-web-stage-spike.md)): it
wires the stage's ports for a browser (pictures from a bundle, the operating system's voices through
`speechSynthesis`, a silent player) and owns no business rule; it imports the app only through `theater_stage.dart`,
the model entries and the generated strings (the same guard), and the app never imports it.
A module may have **parts** (`drawings` since plan
[drawings-inner-parts](../plans/m4-story-spike-1-drawings-inner-parts.md), `stories` since plan
[stories-parts](../plans/m4-story-foundations-2-stories-parts.md), `audio` since plan
[audio-voices](../plans/m4-story-writing-1-audio-voices.md), `theater` since plan
[theater-performance](../plans/m4-story-writing-2-theater-performance.md), `ai_access` since plan
[provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md), `themes` since plan
[themes-module](../plans/m5-themes-design-1-themes-module.md)): folders `<module>/<part>/` with their own
layers, reached only through the part's entry `<part>/<part>.dart` (or its pure model entry `<part>/<part>_model.dart`)
along the allowed part dependencies, no cycles. A `domain/` file's whole compile closure stays free of Flutter,
plugins, databases, HTTP and other `presentation/` and `data/` files (ADR-0041: `show` lists do not count), so domain
code takes another part's types through that part's model entry.
Enforced by `python3 scripts/check_boundaries.py` (config `architecture-rules.json`, which also compares this diagram
and the parts' level-2 diagram with the code; `--self-test` checks the checker).

## 6. Runtime view
**Make a story** (plan [prompt-screen](../plans/m4-story-writing-7-prompt-screen.md)): a library tab's door (Stories,
a stage set, picked figures, a picture; the shell passes `stories`' `openStoryMaker` to `drawings`' tabs as a
callback) opens the maker; a picture first becomes a stage set through the existing "stage set from an image" flow.
"Write the story" checks that the inputs fit, asks `ai_access` for consent and the cost gate (`ensureAiSend`), sends
two text-only requests (since plan writer-pipeline: the play through the `Playwright` port on the model slot
`writer`, then its staging through the `ScriptAuthor` port on the slot `story`; gateway → OpenRouter), and stores the valid script at once as a
draft; the review plays it through the `StoryStage` port (the theater), sends change rounds the same way and removes
the draft mark on "Done". The sequence is in [stories, Make a story](../modules/stories.md#make-a-story-and-the-review).

**One-tap story** (plan [one-tap-story](../plans/m4-one-tap-story-2-one-tap-story.md)): "Create a story" → "One picture,
one tap" takes or picks 1 to 6 photos and an optional prompt; `stories/one_tap`'s `OneTapStory` use case runs
`drawings`' chain per picture, then the stage set core and the writer through `writing`'s `WriteStory`, the one write
path the maker uses too (review E2); one consent and cost question covers every send.

```mermaid
sequenceDiagram
  participant S as OneTapScreen and controller (stories/one_tap)
  participant U as OneTapStory (stories/one_tap/domain)
  participant F as FindFigures chain (drawings/scanning)
  participant P as StageSetFromPictures (stories/stage_sets)
  participant W as WriteStory over ScriptAuthor (stories/writing)
  S->>F: straighten each photo (crop step only if the paper isn't found)
  S->>S: ensureAiSend(vision + story, scan estimates + writer bound)
  S->>U: run(pictures, prompt, language)
  loop each picture
    U->>F: run(drawing, analyze, hint = prompt, save)
    F-->>U: progress, figures saved
  end
  U->>P: choose plates (non-fixed taken out), draft, save
  U->>W: write(request from the brief)
  W-->>U: draft stored (made-from-picture)
  U-->>S: progress done
  S->>S: open the story's review
```

**More from the library** (plan [story-types-b-c](../plans/m4-one-tap-story-4-story-types-b-c.md)): "One idea, one tap"
and the switch "The AI may add more from the library" let the writer take things the family didn't pick. `stories/writing`
pre-selects candidates on the device (`libraryCandidates` over `drawings`' `FigureCatalog.figureEntries()` and the stage
sets' descriptions, text only) and lists them as optional in the one text request; the writer uses those that fit.

**Build with a trip into the library**: the builder's "Get more from the library" goes through a door it defines
(`VisitLibrary`); the app shell wires it to the library screen in its trip form, so `stories` knows no library screen
and the library tabs know no builder (no new module dependency). What the trip collects and which doors it hides are
`stories`' rules (`maker`'s `LibraryTripCollector`, `one_tap`'s `LibraryStoryDoors`, review E6 and E1); the shell's screen composes the tabs with
them.

```mermaid
sequenceDiagram
  participant M as StoryMakerScreen (stories/maker)
  participant A as App shell (visitLibrary)
  participant L as LibraryHomeScreen, trip form (app) with the tabs of drawings and stories
  M->>A: visitLibraryProvider(context)
  A->>L: push the library with LibraryStoryDoors.trip (stories/one_tap)
  L->>L: scan, cut, make stage sets as always
  L->>L: "Add to my story" collects figure and stage set ids
  L-->>A: "Back to my story": LibraryTrip(stageSets, figures)
  A-->>M: the trip
  M->>M: re-read the library, pick what was added, mark what is new
```

**Kritzel AI's registration** (plan [kritzel-ai-provider](../plans/m5-easy-ai-access-content-safety-6-kritzel-ai-provider.md),
ADR-0027): in a store build without an own key the gateway's way is Kritzel AI. The first AI send (`ensureAiSend`), or
"Set up Kritzel AI" in the AI settings, passes the parent gate, asks Kritzel AI's own consent, offers an invite code
and registers the install; the key and the install secret go to the secure storage only, and every AI request then
goes straight to OpenRouter with that key and `data_collection: deny`. The key service never sees a drawing, a prompt
or a story.

```mermaid
sequenceDiagram
  participant P as Parent
  participant A as app: ai_access/kritzel_ai
  participant N as attestation channel (App Attest, Play Integrity)
  participant K as key service
  participant O as OpenRouter
  P->>A: first AI use (parent gate, Kritzel AI consent, optional invite code)
  A->>K: GET /v1/challenge
  A->>N: attest(challenge)
  A->>K: POST /v1/installs (install id, attestation, invite code)
  K->>O: create key, guardrail, limit
  K-->>A: key and install secret (once)
  A->>A: secure storage
  A->>O: AI requests with the key, data_collection deny
  A->>O: GET /key (what is left → about N stories)
```

**The Kritzel AI subscription** (plan [subscription](../plans/m5-easy-ai-access-content-safety-7-subscription.md),
off until the public release): "Subscribe" in Kritzel AI's settings passes the parent gate, the store sells the
product, and the app sends the store's proof to the key service; only after the service raised the key's limit does
the app finish the purchase (Play: acknowledge within three days), so nobody pays without an allowance. A purchase
the service didn't confirm stays unfinished and is sent again at the next start. Renewals, refunds and expiries reach
the service from the stores directly.

```mermaid
sequenceDiagram
  participant P as Parent
  participant A as app: ai_access/purchases
  participant S as App Store or Google Play
  participant K as key service
  participant O as OpenRouter
  P->>A: Subscribe (parent gate)
  A->>S: buy kritzel_ai_monthly
  S-->>A: signed transaction or purchase token
  A->>K: POST /v1/purchases (install secret)
  K->>S: verify (JWS chain, or the Play Developer API)
  K->>O: read usage, set limit = usage + allowance
  K-->>A: allowance (subscription, period end)
  A->>S: finish or acknowledge
  S-)K: renewal, refund, expiry notifications
  K->>O: set limit
```

**Disconnect** (owner, 2026-12-25): "Disconnect Kritzel AI" calls `DELETE /v1/installs/{id}/key`; the service holds
what is left of the period's allowance and deletes the key; the app forgets the key and keeps the install id and
secret, so setting up again gets back the held amount, not a fresh one. A daily cron of the service deletes keys
unused for two months the same way.

**A screen's visit and the look's sounds** (plan [motion-and-sound](../plans/m5-themes-design-4-motion-and-sound.md)):
a screen's `ScreenHeading` tells the scope's `VisitLog` that the screen is there; everything on the route then draws
in at the visit's pace (slowly the first time since the app started, twice as fast afterwards and on coming back,
which the shell's `kritzelRouteObserver` reports). What happens in the look (a heading starts being written, a
screen changes, a tab, a filter mark, a tap) is one sound at most every 80 ms, through `themes`' port; the shell's
wiring plays it on `audio` only while nobody holds the sound focus. `themes` uses no module.

```mermaid
sequenceDiagram
  participant S as Screen (any module)
  participant H as ScreenHeading / VisitLog (themes)
  participant D as DrawnBox (themes/media)
  participant P as InterfaceSounds port (themes)
  participant A as audio: QuietPlayback, SoundFocus (wired by lib/app)
  S->>H: build with a screen id
  H->>H: first visit since app start?
  H->>D: draw in, first or later pace
  D->>P: a text starts being written
  P->>A: play quietly if the focus is free
  A-->>P: played or skipped
```

## 7. Deployment view
Two deployables (ADR-0001 with ADR-0027's exception): the app on the family's devices and the key service on
Cloudflare. Drawings, prompts and stories go from the app straight to OpenRouter; the key service only hands out and
manages per-install keys and never sees them. The service is not deployed yet (the owner's step, runbook on its
[page](../services/key-service.md)); the app's store builds use it since plan kritzel-ai-provider (its address in
`assets/ai_access/kritzel_ai.json`).

```mermaid
flowchart LR
  subgraph device["Phone or tablet (Android, iOS)"]
    app["Kritzel-Theater app (play or fdroid build; iOS one build)"]
  end
  subgraph cf["Cloudflare"]
    ks["key service (Worker, services/key_service)"] --> d1[("D1: hashes, days, counters")]
  end
  app -- "AI requests with the family's or the install's key, data_collection deny" --> or[["OpenRouter"]]
  app -- "register, invite, purchases, disconnect (HTTPS, generated client; not the F-Droid build)" --> ks
  ks -- "management API: create, limit, guardrail, delete" --> or
  ks -- "decode integrity token" --> pi[["Google Play Integrity"]]
  ks -- "subscriptionsv2 (Play Developer API)" --> gp[["Google Play"]]
  stores -- "App Store Server Notifications, Pub/Sub push" --> ks
  cron(["Cloudflare cron trigger, daily"]) --> ks
  app -. "App Attest (Apple), Play Integrity (Google), StoreKit and Play Billing on the device" .-> stores[["Apple, Google"]]
```

| Node | Runs | Built and shipped by |
|---|---|---|
| Device | the app (Flutter); Android flavours `play` (Kritzel AI) and `fdroid` (own key, own endpoint), one iOS build | the stores, F-Droid; CI builds debug builds only |
| Cloudflare Workers + D1 | the key service, its secrets in Cloudflare's secret store | the owner with `wrangler deploy` (never CI); CI runs its tests, spec and licence checks |
| OpenRouter | the models; the project's organisation account with a prepaid balance and a guardrail | a vendor |
| A browser on the owner's computer (or a private artifact page) | the web stage (`webplayer/webstage`): the stage and a story player, static files, no server logic | `scripts/build_web_stage.py`, by hand; no CI build and no deployment (plan web-stage-spike; [evaluation](../evaluations/web-stage.md)) |

## 8. Crosscutting concepts
- **Privacy and logging:** no logging, crash reporting or analytics of images, prompts, names or story text in any module.
  Network access to AI providers exists only in `ai_access`'s parts' `data/` folders (ADR-0005). Text-to-speech uses only on-device voices,
  so story text never leaves the device through the voice ([ADR-0009](adr/0009-on-device-voices-only.md)). Speech is
  recognized on the device; the platform's recognition service, which may send the voice to Apple or Google, listens
  only when a parent switched it on in the "Sound and speech" settings or behind the parent gate from the microphone (the owner's
  exception to the kids' privacy rule, [ADR-0024](adr/0024-speech-recognized-on-the-device.md)). The network guard
  reads Dart only: what an OS recognizer sends is kept in check by the native code (`requiresOnDeviceRecognition`,
  `createOnDeviceSpeechRecognizer`), a source guard test and the channel's `route` on every device.
  A guard test (`test/architecture/no_logging_guard_test.dart`) keeps `print`, `debugPrint` and `dart:developer`
  logging out of all of `lib/`. **Pictures carry no metadata:** every picture sent to an AI is re-encoded by the app's
  encoders (`straightenSync`, `aiImageSync`, the contact sheet), which write no EXIF (device, GPS) or XMP; a test pins
  it (`test/features/drawings/metadata_stripping_test.dart`) and the gateway refuses an image that carries any
  (`imageMetadataOf` in `checkRequestLimits`; plan privacy-and-store-texts). The published privacy policy, the stores'
  privacy answers and the record of processing (`docs/legal/`) describe exactly these flows; a change to what leaves
  the device updates them. Recordings (`audio`'s part `recordings`) are made only when the family taps record,
  stay on the device in `audio.sqlite` and `<app documents>/audio/`, go to no AI and no network and are never logged;
  only a later `.story` export behind the parent gate may carry them (ADR-0019 amendment).
  **The image check** ([ADR-0042](adr/0042-pictures-are-checked-on-the-device-before-sharing.md)): the pictures an
  export or upload would send are checked by a model on the device, only then (never before an AI send, at scan time
  or in the background); the result (flag, score, which picture) never leaves the device, is never stored and never
  logged (`test/architecture/image_check_guard_test.dart`).
  **AI wishes** ([ADR-0029](adr/0029-ai-wishes-and-developer-only-test-material.md), plan
  [ai-wishes-and-test-stories](../plans/m4-single-ai-wishes-and-test-stories.md)): when the writer's answer names an
  option the app lacks, `WriteStory` counts it on the device (`stories/ai_wishes`, `shared_preferences` key
  `stories.aiWishes`, at most 200 rows): the kind, and the word only when it is shaped like an id and neither it nor
  any of its parts is a word of the family's texts the request carries, of a change text or of the story (`wishOf`);
  never story text.
  The list ("What the AI asked for") sits in the settings hub behind the parent gate; it leaves the device only when a
  parent copies it by hand.
- **Samples** (plan [sample-stories](../plans/m4-story-writing-11-sample-stories.md)): the app ships a versioned
  sample pack in `assets/samples/` (a manifest with each file's size and SHA-256; per owner its own files in its own
  format: `drawings/` the drawings, figures and plates, `stories/` the stage sets and stories). It is made offline by
  `tool/sample_stories/` from eight of the made-up photos in `test/fixtures/drawings/photos/` (pack 5: the stories in storage format v8, plan own-lines-speakers; pack 4: storage format v7, plan one-tap-from-anywhere; pack 3, its sizes
  balanced once by plan [figure-balancing](../plans/m5-lights-stage-7-figure-balancing.md); pack 2 from plan
  [replace-real-drawings](../plans/m5-single-replace-real-drawings.md): no real child's drawing is committed) with the app's own code: the
  recorded scan answers, the cut assist, the writer (paid once, on the owner's key; the answers are kept outside the
  repository) and a polish recorded as code. After the first frame the shell asks each owner to install its part
  through its own port (`SampleDrawings`, `SampleStageSets`, `SampleStories`) under fixed ids; installed ids are
  remembered, so a sample the family deleted never comes back, and a newer pack adds only its new ids. Samples are
  ordinary library items (stories with the mark `sample` and origin demo) with every artefact a scanned picture used
  by the one-tap flow has (plan [sample-pack-artefacts](../plans/m5-single-sample-pack-artefacts.md): plates,
  measured looks, the actors' parts and mouths, the making mark), so the first start paints and measures nothing; the
  stage sets' flat images are painted right after the install, in the background. Before a pack ships, every image is checked on
  contact sheets and every AI-given name and text is read, and the owner confirms (Decision 4 of the plan).
- **Developer builds** ([ADR-0029](adr/0029-ai-wishes-and-developer-only-test-material.md)): a build made with
  `--dart-define=KRITZEL_DEV=true` (`python3 scripts/dev_build.py run|apk|ios [--mode debug|profile|release] [-d
  <device>]`) shows "Developer" in the settings hub (`lib/app/developer/`, the one switch `kritzelDev`); its "Load test
  stories" reads a test pack pushed from the computer (`python3 scripts/push_test_pack.py --android [<serial>]`, into
  the app's external files folder, every build mode; `--ios-simulator <udid>` into Documents; `--ios-device <id>` with
  `devicectl` for development-signed installs), checks every file's size and SHA-256 first, replaces the stories with
  the `test` mark (and the `test-` stage sets) through `stories`' narrow `SampleStories.removeMarked` (review "Lighting
  & looks" F4; the stage set write port stays inside `stories`, and a guard test,
  `test/architecture/test_material_guard_test.dart`, keeps its callers in `lib/app/developer/`) and installs the pack's
  stories (marks `sample` and `test`, ids `test-…`) through the sample install.
  The pack is generated (`build/test_pack/`) from the kept test stories in `test/fixtures/test_stories/` (text on the
  sample pack's ids, written by `tool/test_pack/`, checked by a format test). Three guard layers keep it out of store
  builds: nothing ships (no test asset), nothing is reachable without the define (a compile-time constant), and no
  tracked file sets the define outside the developer scripts (`test/architecture/developer_build_guard_test.dart`);
  `scripts/check_release_bundle.py <apk|aab|ipa|Runner.app>` proves it on a built app (and that a store build bundles
  the owner's Impressum details from the git-ignored `assets/legal/impressum.local.json`, and that every build holds its
  pinned voices and models as locked; `--fdroid` skips the first and only notes a missing model, `--without-impressum`
  skips the first for CI's release APK, which the job `android-release` checks this way). Store builds come only from
  `flutter build appbundle --flavor play` (F-Droid: `fdroid/README.md`) / `flutter build ipa` without the define,
  each checked; never an Xcode archive after a developer run (`Generated.xcconfig` keeps the last `DART_DEFINES`). Its "Load demo pack" installs a sample pack kept
  outside the repository (the owner's pack 1 on the real drawings, `scripts/push_test_pack.py --demo`) through the same
  checks and `installSamples`, with a memory that forgets, so it never touches the shipped pack's memory; the guard
  `test/architecture/no_real_drawings_guard_test.dart` keeps the real drawings' names and the local `samples/` folder
  out of the tracked files.
- **Builds** (plan [build-flavours](../plans/m5-easy-ai-access-content-safety-4-build-flavours.md),
  [ADR-0027](adr/0027-kritzel-ai-per-install-keys.md) decision 6): Android has two product flavours, dimension
  `store`, with one application id: `play` (Google Play) and `fdroid` (F-Droid); iOS has one build. The entry point
  chooses the store build: `lib/main.dart` (`flutter run --flavor play` on Android, plain `flutter run` on iOS) starts
  `runKritzelTheater(StoreBuild.play | appStore)` with the store-only adapters of `lib/app/store_wiring.dart` (Kritzel AI
  since plan kritzel-ai-provider, through `ai_access`'s store entry `ai_access_store.dart`; the purchases join there),
  `lib/main_fdroid.dart` (`--flavor fdroid -t
  lib/main_fdroid.dart`) starts `runKritzelTheater(StoreBuild.fdroid)` without them; `appOverrides(storeBuild:,
  storeWiring:)` wires them only for a store build. Flutter registers every plugin for every flavour, so a Play-only
  package is listed in `fdroid/play_only_packages.txt` and removed from the F-Droid tree by `scripts/fdroid_prepare.py`;
  three guards keep Google's proprietary code out of the F-Droid build: `test/architecture/fdroid_closure_test.dart` (nothing
  `lib/main_fdroid.dart` reaches imports a listed package, the store wiring, a module's store entry
  `<module>_store.dart` or a file of a store-only part, `ai_access/kritzel_ai/` and `ai_access/purchases/`, both read
  from `storeEntry` and `storeParts` in `architecture-rules.json`, the boundary checker's list), the prepare script's check (the same,
  and `pubspec.lock` without the listed packages) and `scripts/check_fdroid_apk.py` (no class under
  `com/google/android/gms`, `com/google/android/play`, `com/android/billingclient` or `com/google/firebase` in the
  APK), the last two in CI's `android-build (fdroid)`. The device tests run the `play` flavour. Details:
  `fdroid/README.md`. A third flavour, `lab` (owner, 2026-12-25), is no store build: the developer story player
  (`tool/story_player_main.dart`) with its own application id (suffix `.lab`) and label "Kritzel Lab", so it installs
  beside the app; it has no release variant and no Google library of its own (an empty `FlavourChannels` in
  `src/lab/`). iOS mirrors it with the build configurations Debug-Lab and Profile-Lab and the scheme Lab (bundle id
  `app.kritzeltheater.kritzelTheater.lab`, no entitlements), which Flutter picks with `--flavor lab`; plain builds keep
  using the scheme Runner. Built with `scripts/dev_build.py --lab`. Chosen over a second iOS target or a renamed
  copy: flavours are Flutter's own way to vary the id per build, and the store builds keep their ids, names and contents.
- **Harness code** (`tool/`, review "Lighting & looks" F3): the labs, benches and pack builders (`tool/story_player/`,
  `tool/sample_stories/`, `tool/test_pack/`, …) may import module internals to measure renderers or build packs
  directly; they never ship. `architecture-rules.json` declares `tool` a `harness`: `scripts/check_boundaries.py`
  applies no module rule to it and prints how many imports of module internals it holds (98 in 12 files on
  2026-12-23), never a violation.
- **AI access and consent** ([ADR-0016](adr/0016-ai-access-gate.md)): every AI request goes through `ai_access`'s one
  `AiGateway`; it first runs the language check over what would leave the device (each consumer labels the family's
  texts with their place; plan language-check: a listed word blocks the request before consent, key or cost, and the
  consumer offers the screen that edits that place), refuses a request without the parent's current consent
  (versioned, bound to the provider) before anything is sent, checks the request limits, opens every system message with the preamble of the audience a parent
  chose (`child`, the kid-safe preamble, by default; plan audience-setting), adds
  `provider.data_collection: "deny"` to every OpenRouter request, hands out only answers that pass the structural
  output check (per-field stored limits) and the language check (one word retry, then the answer kept behind the
  parent gate's "Show anyway"), and keeps the OpenRouter key only in `flutter_secure_storage`. Consumers call
  `ensureAiSend` before every send (the consent behind the parent gate, then the opt-in cost gate: a paid send over
  the parent's daily limit asks for the parent gate; architecture review A7; its `maxCostUsd` covers every send one tap
  may cause, e.g. the writer's story, retry and repair, review B7) and show `AiSendNotice` (what goes out,
  the estimated cost) at their send button; they build schemas with `PortableSchema` (checked by the gateway) and
  read answers with `AnswerReader` (architecture review A5). The parent connects their own account by OAuth PKCE with a
  localhost callback the app serves for one login, or pastes a key. Which bytes a consumer may send (the straightened
  paper, a cut-out on white, a stage set's contact sheet, text metadata; §1) is the consumer's rule.
- **Language:** every user-facing string comes from l10n (German + English, `lib/core`); a new story's language follows the app language, and a stored story plays in its own language (its voices; `storyVoiceLanguage`, plan story-store), whatever the app language; the theater's chrome follows the app.
  The app language is a setting of the shell (`lib/app/app_language.dart`, owner 2026-12-18): "Device" (default),
  German or English, read before the first frame and applied as `MaterialApp.locale`, so the UI, the sample show and
  new AI texts follow it at once.
- **Native code** ([ADR-0021](adr/0021-spoken-lines-clips-voice-packs.md)): prefer allowlisted plugins; own platform
  code is one file per channel next to the runner (`ios/Runner/<Module><Name>Channel.swift`,
  `android/app/src/main/kotlin/…/<Module><Name>Channel.kt`), channel name `kritzel/<module>/<name>`, Dart side only in
  that module's `data/` or one of its parts' `data/` (`test/architecture/channel_home_guard_test.dart`; today
  `kritzel/audio/personal_voice`, `ios/Runner/AudioPersonalVoiceChannel.swift`, ADR-0019; `kritzel/audio/dictation`,
  `ios/Runner/AudioDictationChannel.swift` and `android/…/AudioDictationChannel.kt`, registered by `AppDelegate` and
  `MainActivity`, ADR-0024; `kritzel/ai_access/app_attest`, `ios/Runner/AiAccessAppAttestChannel.swift` with the App
Attest entitlement in `ios/Runner/Runner.entitlements`, and `kritzel/ai_access/play_integrity`,
`android/app/src/play/…/AiAccessPlayIntegrityChannel.kt`, registered by the flavour's `FlavourChannels`, plan
kritzel-ai-provider); native code logs no content and opens no network connection. Play-only native code (a
  channel over a Google library, plans kritzel-ai-provider and subscription) sits in the `play` flavour's source set
  `android/app/src/play/kotlin/…`, its library a `playImplementation(...)` dependency; its Dart side stays in the
  module's `data/` and is wired only through `lib/app/store_wiring.dart` (§8 "Builds").
- **Phone and tablet:** layouts adapt by width (one column on phones, side by side on tablets); the stage keeps a fixed
  aspect ratio (16:9) with letterboxing ([ADR-0007](adr/0007-theater-stage.md)); touch targets are large enough for kids.
- **Navigation: tab, item page, flow** ([ADR-0033](adr/0033-item-pages-link-through-the-shell.md), plan
  [item-pages-and-links](../plans/m5-themes-design-7-item-pages-and-links.md)): the library's five tabs list things;
  a tap on a thing opens its *item page* (a route in the module that owns the thing, built on `themes`' `ItemPage`:
  what it is, what it belongs to, what you can do); a *flow* (scan, review, make a stage set, write a story) starts
  from a tab or a page and ends on what it made (the scan on "What next?", "stage set from an image" on the stage
  set's page) or, when left, where it began. A link from one thing to another is a `ResourceRef` opened and pictured
  through the doors `ItemLinks` that each of `drawings`, `stories` and `audio` declares and the app shell fills
  (`lib/app/item_links.dart`); a page that is already open below with only other pages above it is returned to,
  not opened twice (a flow's screen in between stays: the page then opens on top). What a thing was made from or
  into is read through `ResourceUsage`, never stored. Things made since the app started carry a "New"
  mark in their tab until opened (kept for the app run only). "Story in one tap" starts from a picture's or a stage
  set's page, the Pictures tab's pick bar and the end of a scan through doors of the same kind
  (`lib/app/one_tap_wiring.dart`), and the run does only what the picture lacks (plan
  [one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md)). The way from a picture to its
  stories is one page, "Made together" (`stories/one_tap`), read from the libraries and never stored: done steps
  lead to what they made, each open step has the one action that does it. The things' pages, the end of a one-tap
  run and the end of a stored story's show lead there through doors of the same kind
  (`lib/app/made_together_wiring.dart`), and home's "Carry on" opens the newest draft or the newest picture with
  an open step (plan [made-together](../plans/m5-themes-design-9-made-together.md)).
- **Parent gate:** settings, OpenRouter connection, costs (paid AI sends over the opt-in daily limit), sharing and
  deleting sit behind the parent gate from `lib/core`; a delete's dialog names the users of what goes
  (`confirmByParent(detail:)` with `usedInText`, [ADR-0020](adr/0020-resources-share-a-vocabulary.md)).
  "Not a figure" (a cut-out put back into its picture) is a correction of the scan and has no gate: one question
  that names the users, for every cut-out, through `drawings`' `putFigureBack`
  ([ADR-0034](adr/0034-a-figure-put-back-plates-follow.md)).
  The gate is `confirmByParent` in `lib/core/widgets/parent_gate.dart`: a dialog with an adult wording and a
  multiplication asked in words, answered on a number pad (owner, 2026-12-17). `lib/core` imports no module, so the
  gate takes the look through Material's theme: `themes` puts a `ParentGateLook` into every `ThemeData` it builds
  (like `GlyphLook`), and the gate then opens with `showPaperDialog` in the look of the place that asks and sits on
  the look's dialog paper (plan design-settings-theater); a theme without it shows Material's dialog. On a short
  screen (phone landscape) and on a wide one that is not tall (a 16:10 tablet held sideways) the pad lies beside the
  texts.
- **Shared chip and field widgets** (`lib/core/widgets`, plan exploration-fixes; every sheet opens with `themes`'
  `showPaperSheet`, and `full_sheet.dart` and `roomy_title.dart` were removed by plan design-settings-theater once
  no screen used them):
  chips with a remove "×" use `RemovableChip` (`removable_chip.dart`, a 48 × 48 target).
  Every search and text filter is `SearchField` (`search_field.dart`, plan
  [library-polish](../plans/m4-single-library-polish.md), owner 2026-12-19): the search icon and, while it holds text,
  an "X" (48 × 48, "Clear search") that clears it, tells the screen and keeps the focus; today the model picker's
  search, later the Stories tab's and the pickers'. `test/architecture/search_field_guard_test.dart` finds a search
  field built outside it. Chip filters hold no text and keep their "All" chip as the reset.
- **Story format and stage sets** ([ADR-0022](adr/0022-story-script-format-v2.md)): a stored story refers to a stage
  set screen by an opaque `ScreenRef`; `stories` resolves it to the screen's current flat image and palette for each
  play (a copy, never stored), so a story plays an edited screen as it is now. The theater plays only scripts validated
  by `stories/script` (`ValidScript`); it reads the playable story and the stage sets through `stories`' narrow ports
  (`PlayableStories`, `StageSetCatalog`, [ADR-0023](adr/0023-theater-performs-stories-keep-formats.md)).
  A deleted screen plays paper. Saving a stage set whose used screens change asks "Overwrite" or "Save as a new copy";
  deleting one names the stories behind the parent gate (plan story-store).
- **State:** Riverpod providers in each module's `presentation/`, overridden in tests; the container in `runKritzelTheater` (`lib/app/run_kritzel_theater.dart`), started by both entry points.
- **Format changes before the public release (owner, 2026-12-30):** a change to a persisted format (stories,
  `.story` files, databases, stage sets, scan records, sample packs) bumps its version and updates its schema and
  fixtures, but carries no migration and no reader for old versions; a reader meets an older version cleanly (it
  skips or resets that data and reports it, never crashes or misreads it). First applied by story format v7 (plan
  [one-tap-from-anywhere](../plans/m5-themes-design-8-one-tap-from-anywhere.md)): an older story is listed as
  outdated and can only be deleted. From the public release on every format change carries its migration again.
- **Database migrations:** a module's drift schema change raises `schemaVersion`, adds a `stepByStep` migration step and
  runs `dart run drift_dev make-migrations` (configured per database in `build.yaml`): schema dumps in
  `drift_schemas/<database>/`, generated test helpers, and a migration test that upgrades data from every old version
  (first used by `drawings` schema v2, [ADR-0011](adr/0011-figures-with-suggested-roles.md); v3 in
  [ADR-0012](adr/0012-figure-orientation.md)). Three databases so far: `drawings.sqlite` (`drawings`), `stories.sqlite`
  (`stories`, v2 since the AI's stage set descriptions, v3 since the story store, v4 since the prompt screen) and
  `audio.sqlite` (`audio`'s recordings, v1 since plan record-in-place). Data that changes owner moves through a port of the old owner, never by reading its
  tables: saved backdrops reach `stories` through `drawings`' `BackdropHandover` (pending, then finished per item;
  idempotent, run once at start), and the legacy rows are dropped before the beta.
- **Licensing:** SPDX header `AGPL-3.0-or-later` in every source file; new dependencies are licence-checked before they are added.
- **Testing:** unit tests for domain and data code, widget tests at phone and tablet sizes (`ci.yml`: the suite runs
  split by file in three `unit-tests` shards side by side, `.github/scripts/test_shard.sh`; the static checks run in
  `static-checks`; the one required check `checks` passes only when both and `key-service` passed,
  `.github/scripts/checks_result.sh`), and integration
  tests in `integration_test/` that run on an iOS simulator and an Android emulator, each as phone and tablet, in
  `.github/workflows/platform.yml` ([plan](../plans/m1-script-player-1-platform-ci.md)); screenshots, an Android debug APK and an iOS
  simulator app are uploaded as run artifacts. Its job `platform` sums the platform jobs up as one check and lets
  docs-only pull requests skip them ([plan](../plans/m2-capture-extract-3-theater-hardening.md)). A pull request
  runs Android only: the APK builds always, the emulator tests only when it changes native code, shaders, the on-device
  models, the device tests, CI or the packages, or carries the label `device-tests` (owner, 2026-12-31;
  `.github/scripts/classify_changes.sh`); a push to `main` builds without them, the nightly run tests everything. A release
  build differs from the tested debug builds (R8 renames and removes classes), so the job `android-release (play)` builds
  a release APK without secrets and starts it on an emulator, nightly and on a pull request that changes Android's native
  code, Gradle files, R8 rules, the packages or the job itself: `.github/scripts/check_release_start.py` passes only when
  the own voice rendered the home's hint (so the ONNX Runtime loaded and ran a model), the process lives on and logcat
  shows no crash or hang of the app and no plugin that failed to register; Android's dialog about another app that
  hangs, as the launcher does now and then while the emulator boots, is sent away. It covers neither the other ABIs, the cut-out model nor the
  F-Droid flavour. The iOS tests and simulator build run on GitHub only nightly on `main` (owner, 2026-12-14:
  macOS runner capacity), and a change that needs an iOS check runs the integration tests locally on an iPhone and an
  iPad simulator and reports them in its pull request; the iOS suites run in four parallel shards per device
  ([plan](../plans/m3-stable-base-ai-access-1-ci-hardening.md)). Each device job builds the app once, from a generated
  entry that imports every test file, and runs each file of its shard on that binary, the host driver selecting the
  file at run time ([plan](../plans/m4-single-device-tests-build-once.md)); an app restart after the selection (an
  Android activity recreated on a cold emulator) ends the attempt, which is retried in a new process. Every
  integration test starts the app through `integration_test/support/start_app.dart`, which applies `appOverrides()`,
  so it runs the wired app (review E5; `test/architecture/integration_app_guard_test.dart`), taps with `tapWhenFree`
  (`support/tapping.dart`) and types with `typeInto` (`support/typing.dart`), which wait out the platform's keyboard
  and still fail for a button that is missing, covered or disabled. Tests outside
  `theater` observe the stage only through its `@visibleForTesting` `TheaterProbe`.
  Architecture tests in `test/architecture` guard rules the compiler can't: the network guard (only `ai_access/<part>/data`
  uses network APIs, including the login's loopback `HttpServer`), the no-logging guard (no `print`, `debugPrint` or
  `dart:developer` logging in `lib/`) and the OpenCV memory guard (in every `data/` folder, Mat pixels only through `opencv_memory.dart`, and OpenCV
  imported only in `drawings`' `data/` folders, [drawings](../modules/drawings.md#opencv-memory)), the drawings tables
  guard (each table of `drawings.sqlite` queried only by its one accessor) and the search field guard (every search is
  `SearchField`).

- **Robustness and extensibility** ([ADR-0026](adr/0026-robustness-and-extensibility.md)): every reader of a saved
  format, an import, an AI answer or a definition file keeps what it doesn't know. Open vocabularies (system marks,
  tags, definition ids) accept any well-formed value; an unknown field of a known object goes into an extras map beside
  the typed model and is written back unchanged; an unknown step is an opaque step, valid, kept by every edit and
  skipped by the theater. A document of a newer version opens as far as the app understands it, with a notice, and an
  edit of it is saved as a new story in its chain, never as a downgrade. Readers reject only malformed or unsafe input
  (wrong types, patterns, limits). Unknown elements are reported to the family on import and after an AI scan. First
  built in the story format v4 (`stories`, plan [chain-use-cases](../plans/m4-one-tap-story-1-chain-use-cases.md)).

- **Looks are data** ([ADR-0028](adr/0028-looks-are-data.md), format v5): a story refers to its looks (weather,
  season, time of day, mood look, effect variant, wash and particle preset, light colour, light source kind) by open
  look ids; the script checks only their form, the theater owns the definitions and plays an unknown id as its axis's
  neutral look, and the writer learns them through the pure `LookVocabulary` port of `stories/script`, implemented by
  the theater and wired by the app shell. A new look is a definition, not a format change; a new step kind still is.
  The definitions are the theater's versioned data files (`assets/theater/looks/`, a JSON Schema, read under ADR-0026:
  unknown keys kept, a newer file read as far as understood, a broken definition skipped), merged from `LookSource`s
  with the bundled one authoritative; a definition picks a renderer by name and gives its parameters, the renderers
  (the grade shader, clouds, rain, snow, thunder, rainbow, fog, shimmer, transitions) stay code in
  `theater/effects`. An unknown id plays its axis's neutral look; the family's "Weather looks: off" plays the tints
  neutral and keeps the rain, the thunder and the night ([theater, "Looks"](../modules/theater.md#looks)).

- **Effects are open hierarchical ids** ([ADR-0030](adr/0030-effects-are-open-hierarchical-ids.md), format v6): an
  effect step names an `EffectId` (`category[:word…]`, general to specific, `weather:storm:rain`) with free settings;
  the script checks only their form, one pure resolver in `stories/script` (`resolveEffect`) reads an id over the
  `EffectVocabulary` (the theater's `effects.json` through `LookVocabulary.effects()`): the most specific known id
  plays, unknown words are trimmed from the right and kept in the settings, an unknown deeper id plays its nearest
  known ancestor, an unknown category is kept and reported, not played. States (`time:`, `dark:`) set a scene's look;
  changes (`transition:`) move it at a line; light never darkens, darkness comes from the night or an unlit room
  (`darkRoom`). A new effect is a definition with renderer parts, not a format change.

- **The look** ([ADR-0031](adr/0031-themes-module.md), the [design system](../design-system.md), module
  [`themes`](../modules/themes.md)): how the app's screens look is one module's, and data. A family chooses a
  **preset** (little ones, kids, teens, grown-ups; default `kids`), which names a **theme** (ground, shapes, screen
  changes), a **medium** (how lines and fills are painted), a reading font, a pen font, an icon form and a logo. The
  definitions are versioned files in `assets/themes/` read under ADR-0026 (unknown keys kept, a broken definition or an
  unknown renderer or shape language skipped and reported); what needs code is a closed list with a fallback (a
  medium's renderer, a theme's shape language), the rest open ids. A preset that names something missing, and an
  unknown stored choice, show `kids`; a missing `kids` is replaced by the built-in one, so there is always a look. The
  choice lives in `shared_preferences` (`themes.*`). Only `presentation/` code and the app shell use the module;
  domain and data carry no look. The look is not the story audience: `ai_access` keeps "Who are the stories for"
  behind the parent gate (ADR-0031 with its amendments, ADR-0039). The first start sets both with one choice
  (owner, 2026-12-29): the app shell writes the picked look's story audience, the two older ones only after the
  parent gate. In the settings choosing a look never changes the audience by itself: the shell offers the matching
  story audience after a look was picked and the matching look after the audience was changed, each once
  (`lib/app/look_offer.dart`). A new install chooses its look and audience at the first start, an update keeps
  `kids` until a parent changes it (plan look-setting). The stage is not
  themed. Fonts may be Apache-2.0 or OFL-1.1; every font and stroke file sits beside its licence and credit and is on
  the licences page (`registerThemeLicences`, guarded by a test). Since plan theme-components the look is on the
  whole app: `KritzelThemeScope` wraps `MaterialApp`, whose `ThemeData` is built from the preset (the same preset, the
  identical theme), with the choice read before the first frame; screens are built from the module's components
  (design system §9), which take plain values, read the look from the scope and never choose a theme; the one
  exception is the area behind the parent gate (`ParentAreaScope`: always the grown-ups' look). Since plan
  motion-and-sound the Material theme also carries the theme's screen change on every platform
  (`LookPageTransitionsBuilder`: a sheet laid on and torn off, a page turn, a flicker; a cut with reduced motion; the
  system's back gestures move it), a screen with a `ScreenHeading` counts its visits, and the look's sounds leave the
  module only through the `InterfaceSounds` port. An icon is an open id
  (`IconId`): the preset's form, else the common form, else a Material glyph. Every search field stays the one
  `SearchField` of `lib/core`, which the filter bar gives the look's marks. The shared widgets of `lib/core/widgets`
  draw their marks as `Glyph`s, which the look fills through a `ThemeExtension` (`GlyphLook`), so `lib/core` still
  imports no module; notes on converted screens are the look's `showNote` at the top edge, not snack bars (plan
  design-home-library, which also sets the steps and checks for converting a screen: design system §10). Golden tests of the look use the bundled fonts and a
  tolerant comparator (`test/support/golden.dart`); Linux is their reference, because macOS rasterizes the fonts
  differently: only a Linux run (CI's `unit-tests` shards) compares them, a macOS run skips the comparison with a note, and the
  workflow `goldens.yml` writes them (by hand, or on a pull request that changes them) as an artifact to commit.

## 9. Architecture decisions
- [ADR-0001](adr/0001-flutter-app-without-backend.md): one Flutter app without own backend; given stack.
- [ADR-0002](adr/0002-module-layout.md): feature modules by domain, Flutter layers inside, barrel files, boundary check.
- [ADR-0003](adr/0003-story-model-first.md): story model first (sealed `StoryContent`, script model in `story_script`, since ADR-0023 the part `stories/script`), serializers as adapters.
- [ADR-0004](adr/0004-data-ownership.md): one drift database and file folder per module, references by id.
- [ADR-0005](adr/0005-ai-behind-adapters.md): AI behind adapters, `ai_access` as the privacy gate; hand-written OpenRouter client.
- [ADR-0006](adr/0006-story-storage-format.md): story storage format: explicit fields, structural decoding, raw script in `ScriptedStory`, rules checked at save and play.
- [ADR-0007](adr/0007-theater-stage.md): theater stage fixed at 16:9 (1600 × 900) with letterbox, landscape while playing; figure base height 35 %; captions as overlay.
- [ADR-0008](adr/0008-opencv-from-source.md): OpenCV built from source by the dartcv4 hook with only core, imgproc, imgcodecs and photo; no prebuilt binaries; hook output cached in CI.
- [ADR-0009](adr/0009-on-device-voices-only.md): only on-device text-to-speech voices; network voices are never chosen or listed.
- [ADR-0010](adr/0010-lines-as-audio-clips.md): lines play as audio clips with a known duration when one exists (clip port + one playback adapter), TTS otherwise.
- [ADR-0011](adr/0011-figures-with-suggested-roles.md): every cut-out is a figure; `drawings` keeps a suggested role (actor, prop, background element) and `speaks` as figure data and AI input; the story's script alone decides who acts. Partly superseded by ADR-0015 (role part; since schema v8 a default role fixed/movable/actor and `makes_sounds`).
- [ADR-0012](adr/0012-figure-orientation.md): a figure's orientation is a view (side, top, front, none) and a heading in degrees, owned by `drawings`; the theater learns it through `TheaterImages` and mirrors, rotates or keeps a figure by view; the script's `Facing` means the look on stage.
- [ADR-0013](adr/0013-saved-backdrops.md): a saved backdrop is a recipe (paper or drawing base with per-figure keep or remove, placed figures with stable ids) plus a flattened 16:9 image the stage plays, owned by `drawings`; scenery layouts migrate into it; parts can later stay live layers instead of being flattened. Partly superseded by ADR-0015 (ownership part).
- [ADR-0014](adr/0014-figure-and-drawing-metadata.md): figure knowledge comes in three kinds kept apart: fields the app acts on, user tags for organising and metadata that only describes; metadata is one row per figure and drawing with a `measured` section (colours, brightness, size; OpenCV on the device, recomputable) and a `description` section (M3 AI scan or the family), versioned JSON behind a typed codec; part descriptions later become a section.
- [ADR-0015](adr/0015-role-free-figures-and-stage-sets.md): figures are library items without a story role (amended 2026-12-11: a default role and "makes sounds" stay as placing defaults, renamed in schema v8; amended 2026-12-29: "makes sounds" is a noise mark and no right to speak; the limit on things was reversed by the owner the same day: every figure may be given lines); every scanned drawing keeps an automatic background plate, a figure with its cut-outs painted out and the holes filled from the surroundings; stage sets (screens with a base, placed figures with roles and the way between screens) are owned by `stories` in `stories.sqlite`; rendering stays in `drawings` (`FlatImages`, `BackgroundPlates`); saved backdrops are handed over to `stories`.
- [ADR-0016](adr/0016-ai-access-gate.md): the AI access gate: one public `AiGateway` with typed results and failures; an OpenAI-compatible client behind a base URL that adds `data_collection: deny` for OpenRouter; OAuth PKCE with a localhost callback the app serves (or a pasted key), checked and kept only in secure storage; models per generic slot (`vision`, `story`, since plan writer-slot `writer`) as configuration; since 2026-12-27 plain-text answers beside structured ones, through the same policy; no request without the current parent consent.
- [ADR-0017](adr/0017-ai-scan.md): the AI scan: one request per straightened drawing through `drawings`' `DrawingAnalyzer` port with a portable strict schema, a parser that keeps everything, English tags by category; the scan record (applied in the store's transaction, the family's values win, undo), the cut assist (the AI's box, the cut stays on the device), checking the results, stage set drafts and descriptions (`stories`' `StageSetAnalyzer`, one contact sheet), finding a figure's parts on request.
- [ADR-0018](adr/0018-parts-of-stories.md): `stories` gets enforced inner parts (`stage_sets`, `writing`, `sharing`, `library`) with part barrels checked by the boundary check, one `stories.sqlite` with tables owned per part, figures read through `drawings`' narrow `FigureCatalog` port; no `stage` module and no `.story` sharing module for now (accepted 2026-12-18, built 2026-12-19: `stage_sets` and `library`).
- [ADR-0019](adr/0019-sounds-and-voices-live-in-audio.md): the family's sounds and voices live in a top-level module `audio` (`audio → resources` only; parts `playback`, `voices`, `dictation`, `recordings`); the voice engine moved from `theater` with its own `SpokenLine` without script types; one wiring point for the voice packs; stored keys and paths unchanged (accepted 2026-12-18, changed by the owner and built 2026-12-19; amended 2026-12-20: recordings built, `audio.sqlite`, the `record` package behind a `Recorder` port, stored trim points).
- [ADR-0020](adr/0020-resources-share-a-vocabulary.md): a pure module `resources` with `ResourceRef`, `ResourceKind` and the family's tag rules, used by `drawings` and `stories`; only what is identical for two kinds; usage answered by the using module, search per owner, no central store (accepted 2026-12-18, built 2026-12-19).
- [ADR-0021](adr/0021-spoken-lines-clips-voice-packs.md): `VoiceSource.speak(SpokenLine)` with `prepare`; role voices for every synthesized voice (recordings unchanged); the own Piper voices as bundled voice packs behind `VoicePacks`, rendered on the device by ONNX Runtime (`flutter_onnxruntime`, iOS 16 minimum) into WAV clips and played through ADR-0010's `AudioPlayback`; `RoutingVoice` by the domain's choice rule; the native code home rule (accepted 2026-12-19; the engine's home is `audio` since ADR-0019).
- [ADR-0022](adr/0022-story-script-format-v2.md): story script format v2 in one bump with a v1 → v2 migration: placement scale and figure, cast six, stage and figure effects, ways up and down, transformations, journeys with travellers, `asDrawn`, screen references resolved by `stories` and never stored resolved, `ClipRef` with `TheaterClips`, stage wishes and stored text limits, mood and style, sources and origin; the overwrite-or-copy rule for used stage sets. Amended (v3, 2026-12-19): entrances up, down and at a size, the story's brief, system marks and "based on", with a v2 → v3 migration. Amended (v4, 2026-12-20, ADR-0026): open marks, unknown keys kept as extras, opaque steps, newer documents read as far as understood. Amended (v5, 2026-12-22, ADR-0028): looks by open ids, scene changes instead of fades and curtains (written so a v4 app plays them as fades), the story's opening, closing and audience, the lighting steps. Amended (v6, 2026-12-24, ADR-0030): effects by open hierarchical ids with settings, with a v5 → v6 migration. Amended (v7, 2026-12-30, ADR-0035; v8, 2026-12-31, ADR-0044): the brief's `everyonePlays` and `leftOut`, then every own line with its speaker, both without a migration.
- [ADR-0023](adr/0023-theater-performs-stories-keep-formats.md): module structure: the theater performs (parts `performance`, `stage`, `effects`, since plan scene-looks also `looks`, by its amendments `lighting` (2026-12-26), `weather` (2026-12-29), `scene_look` and `captions` (both 2026-12-31), `particles` (2027-01-02); uses `stories`, `drawings`, `audio`; owns Play, Try on stage and Play through), `stories` keeps the formats (`story_script` became its part `script`) and reaches the theater only through the `StoryStage` port the shell wires; a narrow `StageSetCatalog` and the playable story for the theater; an `editor` module that owns no stories (built 2026-12-20 by plan record-in-place, with the `StoryEditing` port); domain purity over the import closure (accepted 2026-12-19).
- [ADR-0024](adr/0024-speech-recognized-on-the-device.md): speech is recognized on the device (part `dictation` of `audio`, own channels: iOS `requiresOnDeviceRecognition`, Android `createOnDeviceSpeechRecognizer`); the platform's recognition service only when a parent switched the setting on (off by default, behind the parent gate from the microphone), an on-device recognizer always first; the owner's exception to the kids' privacy rule; no `speech_to_text` plugin (accepted 2026-12-19, built 2026-12-20).
- [ADR-0025](adr/0025-cut-assist-on-device-model.md): the cut assist cuts the AI's findings with EfficientSAM-S (fp32, Apache-2.0) on the device through `flutter_onnxruntime`, box prompts grown with ink and arbitrated between findings, the model-free repair as the fallback; bundled now from the repository's release `cut-out-model-v1`, pinned by SHA-256 (`lib/core/pinned_assets.dart`, shared with the voice packs), the optional download before the beta; licence, provenance and the SA-1B note with the files (accepted 2026-12-19).
- [ADR-0026](adr/0026-robustness-and-extensibility.md): robustness and extensibility for the whole application: readers accept and keep unknown well-formed values, fields (extras) and steps (opaque), open newer versions as far as understood (an edit becomes a new story in the chain), reject only what is broken or unsafe, report unknown elements; open ids or definition files instead of closed enums; first in the story format v4 (accepted 2026-12-20).
- [ADR-0028](adr/0028-looks-are-data.md): looks are data (accepted 2026-12-20, built 2026-12-22 by plans script-format-v5 and scene-looks): open look ids in the story format, checked by form; the theater's definitions; the `LookVocabulary` port for the writer; closed lists with documented fallbacks.
- [ADR-0027](adr/0027-kritzel-ai-per-install-keys.md): Kritzel AI (accepted 2026-12-21, an exception to ADR-0001, built by the batch "Easy AI access & content safety"): per-install OpenRouter keys from a minimal key service outside the app (`services/key_service`, Cloudflare Workers with D1) that never sees drawings, prompts or stories; anonymous install id, attestation, invite codes, a purchase ledger; OpenAPI generated, client generated; Play and F-Droid flavours.
- [ADR-0030](adr/0030-effects-are-open-hierarchical-ids.md): effects are open hierarchical ids (accepted 2026-12-24, plan effects-round-2): format v6 with `EffectId` and `EffectSettings`, the theater's `effects.json`, one resolver in `stories/script`, states and changes of light, light that never darkens, the writer's LLM format 3 with a compact effect menu; the gateway's text limit 22,000 and the writer's input 12,000.
- [ADR-0029](adr/0029-ai-wishes-and-developer-only-test-material.md): AI wishes stay on the device (accepted 2026-12-22, plan ai-wishes-and-test-stories): the writer's wishes for options the app lacks, filtered (kind plus an id-shaped word that is no word of the story's or family's texts), in the part `stories/ai_wishes`, shown and copied by hand behind the parent gate; test stories kept as text on the sample pack's ids and loaded only by `KRITZEL_DEV` developer builds from a pushed folder; three guard layers and `check_release_bundle.py` keep both out of store builds.
- [ADR-0031](adr/0031-themes-module.md): the look lives in a top-level module `themes` (accepted 2026-12-25, batch "Themes & design"; the module, its parts, the definitions, the family's choice and the fonts built 2026-12-28 by plan themes-module, the painter by plan media-painter, the components and the look on the whole app 2026-12-29 by plan theme-components; the settings come with plan look-setting): it uses no module, every module with screens may use it from presentation code, drawn on level 1 as a foundation block (`foundationModules`); definitions as data with closed renderers and shape languages; sounds through a port; the look and the story audience are two settings.
- [ADR-0032](adr/0032-one-query-shape-for-the-library.md): one query shape for finding things (`ResourceQuery` in `resources`), fields per owner (accepted 2026-12-26, batch "Themes & design"; built by plan library-filter-sort, 2026-12-29: the find bar, the filter sheet, sorting, grouping and one pick mode on the five library tabs, search and sort in the choosers).
- [ADR-0033](adr/0033-item-pages-link-through-the-shell.md): item pages link across modules through doors the shell fills; the chain is read, not stored (accepted 2026-12-26, batch "Themes & design"; not built yet).
- [ADR-0034](adr/0034-a-figure-put-back-plates-follow.md): a figure put back into its picture: the plates that hid it are painted again (accepted 2026-12-26, batch "Themes & design"; not built yet).
- [ADR-0035](adr/0035-what-the-family-asked-everyone-plays.md): "Everyone plays" and figures left out are part of what the family asked, story format v7 (accepted 2026-12-26, batch "Themes & design"; built 2026-12-30 by plan one-tap-from-anywhere, without a migration by the owner's rule of that day).
- [ADR-0036](adr/0036-the-stages-light-is-one-rig.md): the stage's light is one rig (accepted 2026-12-26, batch "Lights & stage"): an ambient pair, one key on the sun's arc, an edge glow and practical lights multiply the drawing in the grade's pass; times and weathers as rig definitions (looks version 2); no story format change.
- [ADR-0037](adr/0037-stage-detail-by-measured-speed.md): the stage adapts its detail to the measured device speed (accepted 2026-12-26, batch "Lights & stage"): three levels chosen from the stage's raster times, kept per device, never part of a story.
- [ADR-0038](adr/0038-a-story-is-a-play-first.md): a story is written as a play first, then staged (accepted 2026-12-26, batch "Story quality"; the part `playwright` with the craft cards built by plan craft-cards, decision 5 (plain-text answers, the slot `writer`) by plan writer-slot, the pipeline (decisions 1 to 4, as round 1 confirmed them: plan and play as one text, then the stager, lines by number) by plan writer-pipeline on 2026-12-28; the playbill and the stored plan not built): craft cards as definition files in a new part `stories/playwright`, plan → play → edit as plain text on the slot `writer`, staging by reference on the slot `story`; built only as far as round 1 of the story-quality evaluation confirms it.
- [ADR-0039](adr/0039-four-story-audiences.md): four story audiences (`little`, `child`, `teen`, `adult`) with their own ids (accepted and built 2026-12-27, plan story-audiences).
- [ADR-0040](adr/0040-the-stage-is-wired-through-ports.md): the stage is wired through ports and also runs in a browser (accepted 2026-12-30, plan web-stage-spike; built in its first pull request): pure model entries for `stories` and `audio`, pure by their compile closure; the stage's sound port; the stage entry `theater_stage.dart`; the web stage as a second composition root.
- [ADR-0041](adr/0041-three-kinds-of-module-entry.md): three kinds of module entry, and purity is a compile closure (accepted 2026-12-30, plan module-model-entries): model entries where needed in every module, pure by their compile closure; the barrel unchanged as the interface for the app; the wiring entry named, not built (follow-up 3); domain purity checked on the compile closure; barrels show port-typed providers only; no pub workspace packages for now.
- [ADR-0042](adr/0042-pictures-are-checked-on-the-device-before-sharing.md): pictures are checked on the device before sharing (accepted 2026-12-30, plan image-check): Marqo's nsfw-image-detection-384 as a pinned pack in the part `drawings/image_check`; flagged at 0.8 for every audience; an export warns ("share anyway" behind the parent gate), an upload is blocked; the result is never stored, logged or sent; never before an AI send or at scan time.
- [ADR-0043](adr/0043-the-stage-is-dressed-through-a-port.md): the stage is dressed through a port (accepted 2026-12-31, plan design-settings-theater): the frame's marks and notes and the captions' plates, bubbles, fonts and colours come through `StageDress` (`stageDressProvider`), filled by the app with the family's look (`lib/app/stage_dress.dart`), plain when unwired; the theater keeps every caption rule. Amended the same day: the port and the rules live in the part `captions`.
- [ADR-0044](adr/0044-every-own-line-has-a-speaker.md): every own line has a speaker (accepted 2026-12-29, plan own-lines-speakers): rows with the speaker picked first (a figure, the narrator, one of several, anyone; an open kind), in the brief and story format v8, the writer asked and checked by speaker.
- [ADR-0045](adr/0045-models-come-with-the-app.md): models come with the app, in one kind of pack (accepted 2027-01-02, plan app-size): half precision where the results stay as good, one reader `PinnedPack` in `lib/core`, no download, release builds checked for their models and their size.

## 11. Risks and technical debt
- **Segmentation quality on real drawings** (overlaps, pencil, coloured paper): mitigated by manual merge/split and mask
  editing; the `Segmenter` port keeps a better segmenter (Apple Vision, MobileSAM) a drop-in for `drawings/data`.
- **opencv_dart app size and build complexity** on both platforms: OpenCV is built from source with a module subset
  ([ADR-0008](adr/0008-opencv-from-source.md)). Measured with drawing-capture (2026-12-08, first
  cold builds): `libdartcv.so` adds 10.9 MB (arm64-v8a), 6.8 MB (armeabi-v7a) and 14.4 MB (x86_64) to the debug APK
  (zipped artifact 82.0 → 106.3 MB); the iOS simulator app size is in PR #13. Cold build times on the GitHub runners:
  `flutter test` step 0.5 → 6.4 min (Linux), Android x86_64 debug build 6.3 min, debug APK for three ABIs 1.6 →
  15.0 min, iOS simulator debug build 35.9 min (CMake's Xcode generator); locally (Apple silicon, 10 cores) the
  macOS host build for `flutter test` takes 5.2 min. Mitigation: the CI cache of the hook output (only the first run
  after a dependency or toolchain change builds OpenCV); drop modules that a plan no longer needs; a faster CMake
  generator (Ninja) for iOS if cold builds become frequent.
- **Native memory through FFI (OpenCV):** a Mat's pixels are freed by its finalizer once the Mat is unreachable, and a
  pixel view keeps nothing alive; reading one from a temporary Mat crashed a worker isolate and flaked a test (plan
  [native-crash](../plans/m3-stable-base-ai-access-2-native-crash.md)). Mitigation: the "OpenCV memory" rule of
  [drawings](../modules/drawings.md#opencv-memory) (scoped disposal, copies only through `opencv_memory.dart`), its
  guard test and a stress test with parallel isolates; a new SIGSEGV in the nightly drive logs reopens the question.
- **OpenRouter key and login** ([ADR-0016](adr/0016-ai-access-gate.md)): the key lives only in the device's secure
  storage, so a new device, a reinstall or a cleared Keychain means connecting again (by design: no account, no cloud
  copy); a key the parent deletes on OpenRouter shows as "reconnect". The login depends on OpenRouter accepting
  `http://localhost` callbacks; if that changes, paste-a-key keeps working and the login is revisited.
- **Kritzel AI's key service** ([ADR-0027](adr/0027-kritzel-ai-per-install-keys.md), [page](../services/key-service.md)):
  the project depends on OpenRouter's terms and its management API (the provider port keeps a relay or another
  provider an adapter away) and on Cloudflare as the host. Loss is capped by the prepaid OpenRouter balance (about
  20 USD, no auto top-up), each key's own limit and guardrail, the daily cap on new keys, the monthly cap on rotations
  and invite codes (the beta: invite codes only, the starter off, so at most the codes' total uses); a leaked
  management key spends at most that balance. Purchases (plan subscription) need a registered install: with the
  starter off only a code registers, so the public release needs the starter or another path first (`TASKS.md`).
  A purchase isn't bound to the install that bought it: whoever holds a family's signed transaction or purchase token
  could move that period's rest to another install (at most one period's allowance; a follow-up binds purchases with
  `appAccountToken` and `obfuscatedAccountId` before the public release, `TASKS.md`). A lost `INSTALL_PEPPER` orphans every
  install (they register again). The real adapters have never called OpenRouter, Apple or Google: the owner's live
  check after the deploy is the first time (debt until then).
- **LLM output reliability** (invalid JSON, broken caps, unsafe text): schema-constrained output in the LLM format,
  validation in `stories/script`, one repair round-trip, then a clear error (ADR-0003, ADR-0005).
- **The own voices** ([ADR-0021](adr/0021-spoken-lines-clips-voice-packs.md); owned by `audio`, ADR-0019): about 90 MB of voice models in every
  build (half precision since plan [app-size](../plans/m5-single-app-size.md)), and on Android the same
  again once in app storage (ONNX Runtime opens models by path); builds depend on a public download (Hugging Face,
  CMUdict on GitHub) at pinned revisions: the CI cache keyed by the lock file bridges an outage, a cache miss during one
  fails the build visibly. The ONNX Runtime binding ships prebuilt native libraries, which F-Droid doesn't accept (a
  follow-up in `TASKS.md`), and iOS builds depend on the binding's GitHub-hosted ORT build (Microsoft's own iOS archives
  went offline in December 2026).
- **The cut-out model** ([ADR-0025](adr/0025-cut-assist-on-device-model.md); owned by `drawings`): about 53 MB more
  in every build (on Android the same again once in app storage) and about 1 GB of memory while the encoder runs, which
  older phones may not have or take long for (a failure or 30 s fall back to the model-free cut); builds depend on the
  repository's own release (cached in CI by the lock). Its weights were fine-tuned on SA-1B, whose terms grant the
  images for research; the owner accepted the model under its Apache-2.0 licence (NOTICE in the build and the release).
- **The app's size** ([ADR-0045](adr/0045-models-come-with-the-app.md)): the models are most of it. Above 200 MB both stores
  ask on mobile data, which the owner accepted; the app is at about 185 MB (Android arm64) and 182 MB (iPhone), estimates of
  2027-01-02; the hard limits (Google 500 MB, Apple 4 GB) are far. CI estimates the download
  of its release APK (each file packed by itself) and warns at 300 MB, fails at 330 (`scripts/app_size_limits.json`; only the
  owner raises a mark). The real sizes show only in the stores' consoles after the first upload, and Apple's encryption of
  the code can add up to about 46 MB.
- **Voice and motion sync** depends on TTS completion events, which differ between Android and iOS: the timeline runner
  waits on a `VoiceSource` port, is tested with a fake, and falls back to timed captions when the voice fails.
- **iOS simulator launch hang in CI:** the Flutter tool's simulator log reader can start after the app's one-time VM
  service line, so `flutter drive` waits forever (a tool race, not app code; plan
  [theater-hardening](../plans/m2-capture-extract-3-theater-hardening.md)). It hits about one launch of
  seven. The platform runner's guard kills such an attempt after 45 s (a line that is seen comes within 13 s), retries
  it after a simulator reboot (a failing test is never retried), and saves evidence in the drive logs.
- **Big answers between the app and the host driver:** `integration_test` sends all screenshots of a file in the one
  answer with its result, each as a JSON list of numbers: over 300 million characters for `library_views_test`, for
  which the app and the development service between it and the driver need over 4 GB. On a CI runner that took so long
  that the driver's own watcher, whose connection answered no ping for 15 s, took the running app for gone (nightly run
  53116952966: `library_views_test` and `ai_scan_test`, whose tests had passed). On the prebuilt app the driver
  therefore fetches every screenshot as it is taken (`integration_test/support/screenshot_handover.dart`,
  `test_driver/select_test_file.dart`), and the watcher pings no more. An app that goes away all the same is named in
  the results ("app gone", or "answer lost" when its tests had passed, which never counts as a pass).
- **macOS runners for the nightly iOS run:** GitHub cancels a macOS job that gets no runner within 15 minutes ("not
  acquired by Runner"; 10 of 25 iOS jobs from 27 to 31 December 2026), and runs at most five at a time. The iOS suites
  run in four shards per device, at most four at a time beside `ios-build`. A night with such a job still fails; when
  nothing else failed, `.github/workflows/nightly-followup.yml` reruns its failed jobs once (owner, 2027-01-01).
  `.github/scripts/nightly_rerun.py` decides from the jobs' data: cancelled, no steps, no runner, given up after 14
  minutes or more; any other failure, a time limit or an unknown result means no rerun. That workflow reports the first
  attempt in the issue "Nightly platform run failed" unless it started the rerun; `platform.yml` reports a rerun that
  fails again. In the recorded nights of 24 December to 1 January a real failure stood beside every lost job, so none
  of them would have been rerun.
- **Android `flutter drive` hang in CI:** on the emulator the driver sometimes never exits, mostly after the device
  reported "All tests passed!" (plan [ci-hardening](../plans/m3-stable-base-ai-access-1-ci-hardening.md)). The runner counts a
  reported result after a grace period and retries an attempt without a result once after an adb and app restart, also
  one whose emulator dropped off adb in the middle of the test;
  `test_run_integration_tests.sh` covers these paths with a fake `flutter`.
- **The Android emulator's process ends in the middle of a shard** (Platform runs 53135091901 and 53136844908 on
  1 January 2027, `sample_stories_test` both times; 53051622215 the day before, `scan_test`): 18 to 27 minutes after
  its boot the emulator falls silent for 42 to 56 s and is gone, without a word in its output. Why is not proven. It is
  intermittent (the same app passed before and after), and of the two lost runs of `sample_stories_test` one was as fast
  as the fastest that passed. An emulator of the same version on a Mac grew from 5.9 to 7.2 GB over this shard without a jump at that test,
  and Gradle's and Kotlin's daemons, which the jobs kept after the build, held another 3.7 GB there; a runner has
  16 GB. So the jobs now end the daemons before the emulator starts, and write the host's memory down every 10 s
  (`host-memory.log` in the drive logs). If the emulator is lost all the same, the runner saves how its process ended,
  the kernel's out-of-memory lines and its output (`….device-evidence.txt`), boots the same AVD again
  (`.github/scripts/android_emulator.sh`, at most twice per shard and only within the time budget) and retries the file
  once; if it can't, it says so once and lists the remaining files as not run. Self-tests: `test_android_emulator.sh`
  and `test_run_integration_tests.sh`.
- **A cold-booted emulator is slow for minutes:** after "boot completed" the Android emulator keeps starting and
  compiling its own apps; a file that ran about two minutes after the boot missed the app's own time limit (the
  cut-out model's 30 s, `cut_out_model_test`), and the first file of a shard hung or failed more often
  (`ai_settings_test`). The runner's `DEVICE_SETTLE` hook (Android: `android_settle.sh`) waits before the first file
  until the 1-minute load is below 2 (at most 240 s) and notes the wait in the job summary (plan
  [ask-the-ai-again](../plans/m4-one-tap-story-7-ask-the-ai-again.md)).
- **AI providers change under the app** (ADR-0017): a free model chosen by the evaluation was withdrawn the day it was
  picked, models change their box convention (0..1 vs 0..1000) or their schema support, and providers differ on what a
  strict schema may hold. Mitigation: models are configuration with a recommended order (`assets/ai_access/models.json`),
  a reproducible evaluation that runs the app's own request path, a portable schema subset, parsers that keep
  everything and convert boxes without losing the value as written.
- **A paid answer can be refused by the gateway's output check** (architecture review A3): resolved by plan
  [scan-follow-ups](../plans/m4-story-spike-2-scan-follow-ups.md) (2026-12-17): the check refuses only a string over
  its field's stored limit (default 4,000 code points) or an answer over 256 KiB, never one a store could hold
  ([ADR-0016](adr/0016-ai-access-gate.md), last amendment).
- **`drawings` grows** (about 21,500 hand-written lines after the AI scan, ADR-0017 Consequences; about 25,450 on
  2026-12-20; about 29,010 on 2026-12-21 after "One-tap story": `library` 11,350, `review` 7,120, `ai_scan` 5,790,
  `scanning` 2,540, `library_tabs` 1,630, `rendering` 450; the barrel exports 131 names): since plan
  [drawings-inner-parts](../plans/m4-story-spike-1-drawings-inner-parts.md) (2026-12-17) it has six parts that the
  boundary check enforces (one database, one barrel). A real split is due when a part needs its own data or is used
  by another module on its own; `ai_scan` is the first candidate, reconsidered when it gets a fourth kind of record
  (review E8; today the scan, parts and assessment records). The one store class (`DriftDrawingLibrary`) queries
  through one drift accessor per concern since plan [library-polish](../plans/m4-single-library-polish.md) (review A11
  done, 2026-12-20; [drawings](../modules/drawings.md#data-access-architecture-review-a11)); the accessors stay in
  `library/data` until a part gets its own data.
- **`stories` is the busiest module** (depends on five others, and owns stage sets since ADR-0015; about 8,440
  hand-written lines, about 88 % stage set code, with M4's story writing still to come; an earlier count of 11,400
  lines and 54 % included the generated drift code, review B11). Decided after the story spike
  ([ADR-0018](adr/0018-parts-of-stories.md), 2026-12-18): enforced inner parts (`stage_sets`, `writing`, `sharing`,
  `library`) instead of new modules, built 2026-12-19 (`stage_sets` and `library` so far); a `stage` module stays the
  next step once another module needs stage sets on their own or they need their own data file.
  Since plan [theater-performance](../plans/m4-story-writing-2-theater-performance.md) (ADR-0023, 2026-12-19) it
  depends on four modules (no longer on `theater`) and holds the script model as its part `script`; the show builders
  and Try on stage moved to the theater. Measured after plan
  [chain-use-cases](../plans/m4-one-tap-story-1-chain-use-cases.md) (2026-12-20; hand-written lines, generated drift
  code left out): about 18,440 (`stage_sets` 8,250, `writing` 5,430, `library` 2,790, `script` 1,860). `writing`
  takes most of "One-tap story"; each new flow there gets its own session and controller, and `stories` is revisited
  when `writing` passes about 8,000 lines (review D9). After the batch "One-tap story" `writing` holds about 9,270 lines and
  `stories` about 23,580 (`stage_sets` 8,300, `library` 3,490, `script` 2,410; 2026-12-21), past that mark: the owner
  decided the part `one_tap` above `writing` and one `WriteStory` use case (review E1, E2), before "Lighting & looks"
  plan 6. Built by plan [write-story-one-tap-part](../plans/m4-single-write-story-one-tap-part.md) (2026-12-21):
  `writing` about 7,810 lines (below the mark), `one_tap` about 1,890, `stories` about 24,020 (hand-written, no
  generated drift code); the next mark for `writing` stays about 8,000 lines. The stage set editor screen was split into its panels
  (`stage_sets/presentation/editor/`, 1,545 → about 1,070 lines of screen state). After the batch "Lighting & looks"
  (the writer's LLM format 2) `writing` passed the mark again: 10,048 hand-written lines, `stories` 29,348 (`stage_sets`
  8,560, `library` 4,452, `script` 3,731, `one_tap` 1,885, `ai_wishes` 536; measured 2026-12-23 on the branch of plan
  [review-fixes-lighting-looks](../plans/m4-single-review-fixes-lighting-looks.md), `*.g.dart` and `*.steps.dart` left
  out). The owner decided the part `maker` above `writing` (review "Lighting & looks" F1): plan
  [story-maker-part](../plans/m4-single-story-maker-part.md) moved "Make a story" and its review, the doors, the trip and
  "Translate this story"'s screen there (2,742 lines; 2026-12-23): `writing` 7,283 lines (below the mark), `maker`
  2,790, `one_tap` 1,886, `stories` 29,370 (`stage_sets` 8,560, `library` 4,448, `script` 3,731, `ai_wishes` 536). The
  next mark for `writing` stays about 8,000 lines, revisited by the review after the easy AI access batch (its plan 1
  drops the writer's send-retry-repair loops first). That review (G3) found `writing` at about 8,100 lines; the owner
  set the next mark at **about 9,000 lines** (2026-12-26). Measured on 2026-12-26 on the branch of plan
  [review-fixes-easy-ai-access](../plans/m5-single-review-fixes-easy-ai-access.md) (hand-written lines, `*.g.dart` and
  `*.steps.dart` left out): `stories` 32,376 (`stage_sets` 8,686, `writing` 8,123, `library` 4,823, `script` 4,794,
  `maker` 3,300, `one_tap` 1,972, `ai_wishes` 542). The named next cut is a part `translation` (→ `script`,
  `library`; the `StoryTranslator` port, `TranslateStory`, the translator's adapter and its LLM format, about 590
  lines), taken when `writing` reaches the mark or when the part `sharing` starts. `story_request.dart` went under
  writer-looks' cap of 750 lines by a pure move (its input text's rendering in the `part` file
  `story_request_text.dart`). Measured on 2026-12-28 after plan
  [review-fixes-lights-stage](../plans/m5-single-review-fixes-lights-stage.md) (the reviews' method): `stories` 36,637
  (`stage_sets` 9,509, `writing` 8,974, `library` 4,826, `script` 4,805, `maker` 3,332, `playwright` 2,478, `one_tap`
  2,028, `ai_wishes` 542). `stage_sets`, `stories`' largest part, has a mark of **about 10,500 lines** (review H8,
  owner 2026-12-28); its named next cut is the stage set editor's screens. `writing` is 26 lines under its mark of
  9,000: the next change that adds to it is reported past the mark until the part `translation` is taken.
  Taken on 2027-01-02: `writing` 9,653 → 8,940 lines, `translation` 694, `library` 5,898, `stories` 44,368
  ([ADR-0018](adr/0018-parts-of-stories.md)); the named next cut is a part `request` (what the writer is asked, about
  2,410 lines, below `writing`).
- **`theater` holds the performance** (ADR-0023): 17,907 hand-written lines in four enforced parts (`stage` 7,951,
  `effects` 7,397, `performance` 1,319, `looks` 1,196; measured 2026-12-23 on the branch of plan
  [editor-scene-looks](../plans/m4-single-editor-scene-looks.md); 17,661 the same day before it, 15,200 on 2026-12-22
  before plan lights-and-toolkit; `effects` grew with the lighting and looks spikes' renderers), depending on
  `stories`, `drawings`, `audio` and `resources`. The `editor` (plan record-in-place) composes the story editor instead
  of growing it. `theater_game.dart` was to get no more than about 1,250 lines (review D9: mouths in
  `stage/presentation/figure_component.dart`, the looks in the part `looks` and the stage's `SceneLookLayer`); plan
  lights-and-toolkit took it to 1,353 with the lighting wiring, and plan editor-scene-looks brought it back to 1,245
  (the wiring in `StageLighting`, the image loading helpers in `stage_image_loading.dart`). Rules (review "Lighting &
  looks" F6): (1) the lighting wiring left `theater_game.dart` (done, plan editor-scene-looks), and the file stays
  under about 1,250 lines; (2) a new stage feature comes as its own layer or component, not into the game; (3) `stage`
  (7,951) is revisited when it passes about 9,000 lines, the candidate being a part `lighting` with `StageLighting`,
  `StageLights`, `LightingSteps`, `FigureLightGlow` and `SceneLookLayer` (about 2,000 lines). The stage has one mode
  since that plan: it always plays looks (the empty catalog's neutral ones until the definitions come, ADR-0028).
  Measured on 2026-12-26 after plan [lights-quick-wins](../plans/m5-single-lights-quick-wins.md) (the review's
  method): 20,681 hand-written lines (`stage` 9,634, `effects` 8,115, `looks` 1,567, `performance` 1,321);
  `theater_game.dart` 1,280 lines, over rule (1)'s 1,250, and `stage` past rule (3)'s 9,000: both are the subject of
  the batch "Lights & stage" plan 1 (the part `lighting`, review "Easy AI access & content safety" G2), not decided
  here. The audience limits are required below `TheaterScreen` (review G1, plan
  [review-fixes-easy-ai-access](../plans/m5-single-review-fixes-easy-ai-access.md)). Plan
  [lighting-part](../plans/m5-lights-stage-1-lighting-part.md) (2026-12-26) took both: a fifth enforced part
  `lighting` (between `looks` and `stage`; the lights, the lighting steps, the shadows and the scene look layer behind
  the ports `LitSprite` and `LitBackdrop`, ADR-0023 amendment) and the stage opening in `StageOpenings`. Measured
  after it (`wc -l`, `*.g.dart` left out): 21,017 lines (`stage` 6,829, `lighting` 3,011, `effects` 8,222, `looks`
  1,567, `performance` 1,344); `theater_game.dart` 1,211. New marks: rule (1) stays at about 1,250 lines; rule (3)
  revisits `stage` again at about 9,000 (the next candidate: its screens) and `lighting` at about 6,000. After the
  batch "Lights & stage" its review (H1, H3) found `theater_game.dart` at 1,381 and `effects` at about 12,300; plan
  [review-fixes-lights-stage](../plans/m5-single-review-fixes-lights-stage.md) brought the game back to 1,235 (the
  probe's readouts in `stage_readouts.dart`, the room decision in `StageLighting`, the rainbow warm-up in
  `SceneLookLayer.use`, the speaker head's write in `SpeakerHeadWriter`). Measured on 2026-12-28 after it: `theater`
  28,692 (`effects` 12,345, `stage` 7,785, `lighting` 4,975, `looks` 2,116, `performance` 1,422). `effects` has a mark
  of **about 13,000 lines** (the owner's H3 decision, 2026-12-28) with the part `weather` as its named cut, before plan
  B. **The marks are data** since that plan: `sizeMarks` in `architecture-rules.json` (the five above, `effects` and
  `stories/stage_sets`), and `scripts/check_boundaries.py` prints every mark past it as a warning (a mark whose path is
  gone fails the check); a plan that leaves a marked path past its mark records it with the named next cut, and
  setting or raising a mark is the owner's decision. The cut was taken on 2026-12-29 (review H3, ADR-0023's amendment
  "The part `weather`"): a sixth enforced part `weather` → `effects` with the weather renderers, their recipes and the
  stage effects player, read by `lighting` and `stage`; both `effects` entries trimmed to what the other parts use
  (181 → 138 and 108 → 50 names, guard `test/architecture/theater_entries_test.dart`). Measured after it: `theater`
  28,626 (`effects` 9,070, `weather` 3,168, `stage` 7,824, `lighting` 4,977, `looks` 2,116, `performance` 1,422).
  Review H5 ("the `LitSprite` port runs both ways") was fixed on 2026-12-30 by plan
  [figure-light-owned-by-lighting](../plans/m6-single-figure-light-owned-by-lighting.md): the port is read-only (11
  members, the art reference `SpriteArt` and the hook `SpriteLight`), a figure's light is `lighting`'s object, which the
  figure builds and mounts and only `lighting` writes (guard `test/architecture/sprite_light_writes_test.dart`), and
  seven exact stage goldens guard how a figure is lit. Measured after it: `stage` 7,733, `lighting` 5,145. When
  `lighting` passed its mark, the [review of the lighting code](../evaluations/architecture-review-lighting-size.md)
  (2026-12-31) kept the mark at 6,000 and cut a seventh enforced part `scene_look` → `effects`, `looks`, `weather` out
  of it (S1, ADR-0023's amendment "The part `scene_look`"): the scene look layer and the drawn clouds, with a mark of
  2,000. Measured after it: `theater` 32,019 (`stage` 9,264, `lighting` 4,785, `scene_look` 1,380). `lighting`'s next
  named cut is the shadows (S7). The same day `stage`, past its mark at 9,564 lines, gave up an eighth enforced part
  `captions` → `effects` (ADR-0023's amendment "The part `captions`"): the caption rules, the overlay and the port
  `StageDress`, with a mark of 2,000 (the owner's decision, 2027-01-01). Measured after it: `theater` 32,365 (`stage`
  8,327, `captions` 1,286). S2 to S4 of the review of the lighting code followed on
  2027-01-01, a split inside `lighting`: the windows' light has one owner (`WindowLights`) and `stage_lights.dart` went
  from 1,846 to 948 lines; `lighting` is at 5,134. On 2027-01-02 plan [effect-forms](../plans/m5-single-effect-forms.md)
  brought `weather` to 6,970 of its 7,000 lines and took its named cut: a ninth enforced part `particles` → `effects`
  (ADR-0023's amendment "The part `particles`"), the engine that moves and draws particles. Measured after it:
  `weather` 4,069, `particles` 2,956 (no mark yet).
- **`ai_access` holds both ways to the AI** (ADR-0016, ADR-0027): 9,677 hand-written lines in five enforced parts
  (`gateway` 4,755, `kritzel_ai` 1,736, `settings` 1,582, `purchases` 803, `safety` 697; measured 2026-12-26), plus
  the key service client generated from `services/key_service/openapi.json` (`kritzel_ai/data/key_service_api/`, 29
  files, 4,540 lines, left out of the count). The gateway part's entry hands the other parts port-typed providers only
  (review G4); the AI settings screen is a column of cards, one file each (review G5). Rule (review G5, owner
  2026-12-26): `PolicyGateway` (539 lines) grows no further rules; the gateway's next policy (for example the image
  answer of B12) comes as its own class beside `_Run`, starting with the language check's walks
  (`language_check_run.dart`).
- **`services/key_service`, the second deployable** (ADR-0027, [page](../services/key-service.md)): about 3,420 lines
  of TypeScript in `src/` (Hono with `@hono/zod-openapi`, D1 on Cloudflare Workers), about 200 in `scripts/` and about
  2,610 lines of tests (Workers runtime on Miniflare; measured 2026-12-26). Not deployed from CI or by an agent: the
  deploy is the owner's. Its two open review findings (G7, G8) come with the next key-service change (`TASKS.md`).
- **`audio` keeps sounds and voices** (ADR-0019): about 7,390 lines in five enforced parts (`voices` 3,790, `recordings`
  1,830, `dictation` 830, `hints` 580, `playback` 290; measured 2026-12-21), with two native channels (on-device dictation,
  ADR-0024) and its own database (`audio.sqlite`). The own voices are about 150 MB of bundled models (see above).

- **Two drawing toolkits** (ADR-0031, T8, accepted): the demo drawings and the stage's focus pointer keep the small `Crayon`
  toolkit in `lib/core`, the app's look has its own painter in `themes/media` (plan media-painter, built). Unifying them means moving
  both onto the new painter; not planned. `themes` may pass 6,000 lines as the batch "Themes & design"
  adds the painter and the components (T9): it has four parts from the start, and the batch's architecture review
  looks at its size.

## 12. Glossary
| Term | Meaning |
|---|---|
| Drawing | The photographed paper, cropped to the sheet (`drawings`). Shown as "picture" in the English UI, "Bild" in German (exploration U29). |
| Speaker cue | How the stage shows who is speaking while a line plays (glow, wiggle, spotlight, breathe, hop or none; the narrator gets a vignette; spotlight and glow darken the stage around the speaker, plan lights-and-toolkit); an app setting of `theater`. |
| Candidate | A cut-out the segmenter found but the family hasn't confirmed yet (`drawings`). |
| Figure | Any confirmed cut-out, with a sprite (transparent PNG), mask, name, default role and orientation, kept in the library (`drawings`); any story may use it in any part. A background plate is a figure too (an opaque image, no mask). |
| Background plate | A drawing with cut figures painted out and the holes filled from the surrounding area, kept as a figure: the automatic plate (all cut-outs removed, one per scanned drawing, refreshed on every save) or one made on request with chosen figures removed (`drawings`, ADR-0015). |
| Orientation | How a figure is drawn: a view (from the side, from above, from the front, no direction) and, for side and top views, the heading in degrees it points at (`drawings`, ADR-0012); the theater mirrors, rotates or keeps a figure by view. |
| Default role | What a figure starts with when it is placed in a stage set: fixed, movable or actor, plus "makes sounds"; set by the scan's pre-sort (later the AI scan), changed in the figure sheet, copied once on placing; the stage set's role is the only one a story uses, and it never limits use (`drawings`, ADR-0011, ADR-0015 as amended 2026-12-11). Formerly "suggested role" (actor, prop, background element). |
| Cast member / role | A part in one story, played by any figure; refers to it by id. Being in the cast is what makes a figure act (`stories/script`). |
| Backdrop | The static background of a scene: a whole scanned drawing or a canvas (paper, color or gradient, optionally with placed figures) (`stories/script`); the library's backdrops are played as an image (a drawing or a stage set screen's flat image). |
| Saved backdrop | The old, single-screen form of a stage set (recipe plus flat image, ADR-0013); handed over to `stories` as stage sets once and no longer made (ADR-0015). |
| Stage set | A set the family builds and keeps for its stories: a title, a setting text, tags and one or more screens (`stories`, ADR-0015). |
| Screen | One 16:9 view of a stage set: a base (paper fill or background plate) and placed figures; up to six form a path and play as one scene each (`stories`). |
| Way | How a screen is reached from the previous one on a stage set's path: a direction (left, right, up or down) and optionally one repeating tile that scrolls for 1–8 screens; plays as a pan, with a travel over the tile (`stories`). |
| Play-through | The automatic show of a whole stage set: its screens in path order joined by pans and travels, a figure on two screens gliding across (`stories`). |
| Spoken line | One line as the voice gets it: text, language and speaker (narrator, or a role with the pitch and speed it speaks with in this show, its voice shape) (`audio`, ADR-0021, ADR-0019). |
| Clip | A sound file played as it is: a line the own voice rendered or a recorded line, from its trim start to its trim end (`audio`, ADR-0010, ADR-0021). |
| Screen hint | One or two sentences a family screen speaks in the narrator's voice to say what to do there: once by itself the first time the screen opens on the device, again on its speaker button; a parent can switch them off (`audio`, part `hints`, plan screen-hints). |
| Sound focus | Who holds the app's speaker and microphone right now (a hint, dictation, a recording, a show); the last claim wins and a spoken hint stops when anything else claims it (`audio`, part `playback`). |
| Recording | A sound the family recorded with the microphone, kept in `audio` as a library item with a name, tags and "Used in"; a line plays it instead of the voice (`SayStep.recording`, a `ClipRef` holding the recording's id). Listed in the Sounds tab. |
| Trim | The start and end of a recording that play, stored with it; the file itself is never cut (`audio`). |
| Story editor | The `editor` module's screen for a stored story: scenes, lines, edit a line's text, record a line in place, play from a scene, a scene's stage (move and size a role's start, swap figures and the background), undo and redo. |
| Edit operation | A pure change of a story script in `stories/script` (`setLineText`, `attachRecording`, `removeRecording`), addressed by a `LinePath`; returns the new script or why it was refused. |
| Voice pack | One of the app's own voices with its phonemizer files, bundled in the build (`audio`, ADR-0021). |
| App voice | The own voice of a language as the voice list offers it: listed first and chosen automatically while its pack is present (`audio`). |
| Stage set draft | A stage set made from analysed pictures at the end of "Check the AI's results": per picture the figures the AI didn't call fixed are taken out and placed where drawn, the title and setting from the first picture's analysis; one for all pictures or one per picture (`stories`, ADR-0017 amendment). |
| Suggested stage set title and setting | What the AI scan suggests for a stage set made from a picture, kept with the drawing's description (`drawings`); copied once into a stage set draft and never read back: the stage set's own title and setting are the source of truth (ADR-0017, note of 2026-12-19). |
| Start size | The height a figure placed from the editor's chooser starts at, from its size class (tiny to huge: 0.12 to 0.8 of the stage height); copied once on placing (`stories`). |
| Stage set description | What the AI says about a whole stage set from one contact sheet of its scenes and its figures' texts: a description, tags by category and a title and setting where the family left them empty; kept apart from the stage set, with undo (`stories`, ADR-0017 amendment). |
| Placed figure | A library figure put on a screen with position, scale, facing, a stage role, "makes sounds" and an optional name and description; it starts with its figure's default role (`stories`). |
| Stage role | What a placed figure does on stage: fixed (painted into the flat image, or a still live layer if it makes sounds), movable (a live prop) or actor (`stories`). |
| Live layer | A placed figure that stays a cast member on stage instead of being painted into the flat image: actors, movable figures and fixed figures that make sounds (these speak but never move); at most four per show, the rest is painted in (`stories`). |
| Tag | A word the family gives a figure or stage set to organise the library (by tag); never acted on by the app's rules and never sent anywhere; one set of rules for every kind (`resources`, ADR-0020), kept by each owner (`drawings` for figures, `stories` for stage sets). |
| Resource | Anything the family keeps and uses in stories: a drawing, figure, plate, stage set, screen, story or (later) recording; each is owned by one module (ADR-0020). |
| Resource reference | A resource's kind and its owner's id as one value (`ResourceRef`, `resources`), for references across modules. |
| Where used | Which stage sets and stories use a resource, asked through `ResourceUsage` and answered by the using module from its own data (`stories`' `story_uses`; ADR-0020); shown as "Used in" on a figure, as the library's "By story" view and in delete dialogs. |
| Story store | Where the family's stories are kept: each story as one document in the storage format, checked by the script rules before it is written (`stories`, ADR-0006). |
| Story language | The language a story is written in; it plays with that language's voices, whatever the app language (`stories`). |
| Tone | How a story feels, picked by the family when it asks for a story (funny, exciting, calm for bedtime, a little spooky, a little sad but hopeful, serious): an input of the writer, kept with the story's brief and never in the script; it sets the story mood by a fixed table ([story modifiers](/evaluations/story-modifiers.md); the list lives in `stories/writing`). |
| Genre | What kind of story the family asks for (fairy tale, in rhymes, slapstick, little detectives, fable, with songs): an input of the writer, kept with the brief; no script field ([story modifiers](/evaluations/story-modifiers.md)). |
| Story seed | A prepared story idea for a family without a prompt ("something lost is found"): the writer sends its instruction instead of a prompt, and "Surprise me" picks one ([story modifiers](/evaluations/story-modifiers.md)). |
| Craft card | A piece of the writer's craft a story is dealt: today a tone, a genre or a story idea, with its id (stored in the brief), its labels, the text the writer is sent and, for a tone, its mood and start looks; data in `assets/stories/playwright/cards.json` with open kinds and ids, loaded as the `CraftDeck` of `stories`' part `playwright` ([ADR-0038](adr/0038-a-story-is-a-play-first.md)). |
| Story mood | `StoryScript.mood` (`StoryMood`: calm, cheerful, exciting, spooky-but-kind): the pace, easing and darkness of a story's effects; set from the tone, or chosen by the writer when no tone was picked (`stories/script`, ADR-0022). Not the AI scan's `mood:` tags, which describe drawings. |
| Effect style | `StoryScript.style` (`StoryStyle`: paper, crayon), how a story's effects were drawn until plan [effect-looks](../plans/m5-effect-pieces-props-1-effect-looks.md); still in the format, picked by the writer and ignored by the stage (`stories/script`, ADR-0022). Not the AI scan's `style:` tags, which describe drawings. |
| Part (of a module) | A folder inside a module with its own layers and an entry file, used by the module's other parts only through that entry and along allowed part dependencies (`drawings`, `stories`; architecture §5); not to be confused with a figure's parts. |
| Cost gate | The parent's optional daily limit on AI spending, checked before every paid send (`ai_access`, ADR-0016). |
| Portable schema | The subset of JSON Schema every AI provider accepts for a strict answer; requests are checked against it (`ai_access`, ADR-0017). |
| Narrator voice | The voice the narrator speaks with, chosen per language in the voice settings ("Voices"); it stays standard while roles get their own pitch and speed (`audio`, ADR-0021). |
| Sample pack | The sample drawings, stage sets and stories shipped in `assets/samples/`, versioned by a manifest and installed once into the libraries by each owner (plan sample-stories). |
| Sample | One installed item of the sample pack: an ordinary library item with a fixed `sample-…` id; a sample story carries the mark `sample` and origin demo and is listed under the Stories tab's "Samples" filter. |
| Personal Voice | Apple's on-device voice made from the parent's own recordings; offered by the voice settings where iOS allows it and never leaves the device (`audio`). |
| Metadata | What the app knows to describe a figure or drawing, apart from its fields and tags: measured locally (main colours with colour words, brightness, size) and, from M3, a description by the AI scan or the family; no app rule acts on it (`drawings`, ADR-0014). |
| Finding | What the AI scan says about one figure it sees in a drawing: a rough box, name, default role, "makes sounds", orientation, size class, what it is, colours, description and tags; matched to a cut-out figure or left open (`drawings`, ADR-0017). |
| Open finding | A finding no cut-out figure was matched to; the cut assist offers to cut it out (`drawings`). |
| Scan record | What `drawings` keeps of an analysis: the whole answer, when and with which model, and what it changed on the drawing and each figure (before and after), so the family can check and undo (`drawings`, ADR-0017). |
| Light source | A figure or finding that gives light or could glow: its `light` tag word says what kind (sun, moon, star, lamp, candle, fire, window, rainbow, magic, other light), set by the AI scan or the family (`drawings`, `resources`; plan glow-tags). One the family didn't cut stays on the drawing's plate (`FigureCatalog.lights`). Every module reads the words one way, as `resources`' `LightTags` (kind = the first light word, the glow words, `optional`, a colour; review "Lighting & looks" F2). |
| Glow | How a light source glows: its `glow` tag words, `optional` and a colour hint (warm, golden, white, silver, blue, green, pink, purple, red, changing) (`resources`; plan glow-tags). |
| Optional light | A light source marked `glow:optional` (a window, a TV, a lantern that may be off): it glows only when the story says so (plan glow-tags; the writer's `glow` step, plan script-format-v5). |
| Light layer | A stage set screen's light figure (a fixed silent figure with a `light` word: a sun, a moon cut as a figure) that its flat image leaves out, so the stage draws it as a layer over the drawing and hides a sun at night and a moon by day (`stories` `ScreenLight`, the theater's `LayerLight`; plan lights-and-toolkit). |
| Sky body | A drawn sun, moon or star: the AI scan asks for each as a figure of its own with the role fixed, so the stage can hide it by day or night (plan glow-tags). |
| Cut assist | Cutting out a figure the AI found: the cut is made on the device inside the finding's box; the AI never draws a mask (`drawings`, ADR-0017). |
| Size class | How big a figure is meant to be in its world (tiny, small, medium, large, huge); sets the start size when it is placed (`drawings`, `stories`). |
| Part | A named piece of a figure (a head, a wing) the AI found on request, with its box and what it is attached to (`drawings`, ADR-0017); not to be confused with the parts of the `drawings` module (folders, architecture §5). |
| Extras | Whatever an AI answer said that the parser couldn't map, kept as written so nothing is lost (`drawings`, `stories`). |
| Scene transition | How a scene is entered: cut, fade, curtain or pan; in a pan, roles in both scenes glide to their new places (`stories/script`). |
| Travel | Optional opening of a scene: a repeating tile scrolls for a number of screens and stops on the scene's backdrop (`stories/script`). |
| Traveller | A role that stays mid-stage, walking in place, while a travel moves the backgrounds; the scene's other roles arrive with the backdrop (`stories/script`, ADR-0022). |
| Screen reference | A scene's backdrop as a stage set screen (`ScreenRef`, opaque to the script part and the theater); `stories` resolves it to the screen's current flat image before each play and never stores the result (ADR-0022). |
| Stage effect | Weather, light, a change of light, magic or a shadow area on the stage or around a figure, named by an open id (`weather:storm:rain`, `light:candle`, `transition:sunset`, `magic:sparkle`, `shadow:area`) with settings; lasting ones last until ended, replaced or the scene ends (`stories/script`, `theater`, ADR-0022, ADR-0030). |
| Figure effect | A move of one figure's whole body about its feet (`figure:bow`, stretch, squash, tilt, shake, wobble, hop, fall-over, grow, shrink, float, rest); a kept pose lasts until rest (`stories/script`, `theater`, ADR-0022). |
| As drawn | A placement's facing that shows the figure exactly as drawn (no mirror, no turn) until it first moves (`Facing.asDrawn`, ADR-0022). |
| Stage wish | What the writer wishes the stage showed but the steps can't (thunder, a rainbow, props): kept with the scene as free text, never played (`stories/script`). |
| Narrator | The voice telling the story; not a cast member. |
| Script | Cast, scenes and timeline of a scripted story, as a Dart model; validated it is a `ValidScript` (`stories/script`, the bottom part of `stories`, ADR-0023). |
| Story | What the family keeps, plays and shares: metadata (title, dates, figures, tags) plus content (`stories`, which keeps the formats; the theater plays it). |
| Story content | The sealed part that varies by kind: v1 only `ScriptedStory`; later e.g. `UploadedVideo`. |
| Brief | What the family asked the writer for (prompt, own lines word for word and each with its speaker (ADR-0044), tone, genre, seed, the chosen stage sets and figures), kept with the saved story for a later change round or a new version; on the device only (`StoryBrief`, `stories`, format v3, ADR-0022). |
| Own line | A line the family wrote itself for a story: its words, kept word for word, and its speaker, picked before the words: a figure of the story, the narrator, one of several figures or anyone (`OwnLine`, `LineSpeaker`, `stories/library`, format v8, ADR-0044). |
| System mark | A word the app sets on a resource (it acts on `draft` and `sample` and keeps any other well-formed one, ADR-0026), kept apart from the family's tags: never typed, renamed or sent to the AI (`SystemMark`, `resources`, ADR-0020). |
| Based on | The story a story was made from ("Make a new story from this"); a story's version is derived from this chain, and deleting a story rebases the stories based on it onto its own base (`Story.basedOn`, `versionOf`, `rebaseAfterDelete`, `stories`). |
| Attachment | A media file on a step or scene, e.g. a recorded line or a rendered scene video; not a story kind. |
| Storage format | The versioned JSON of a story in the database and in `.story` files (`stories`); migrations from the public release on. |
| Line | One `say` step: text spoken by a cast member or the narrator. |
| Stage | The theater's Flame canvas on which a script is performed, with its runner, captions and voices (the theater's part `stage`). |
| Performance | A show the family starts: Play (a stored story), Try on stage, Play through (a stage set); the theater loads the script, the stage sets, the figures and the voices and plays them (the theater's part `performance`, ADR-0023). |
| Editor | The module `editor`: one story editor composed of `stories`, `audio`, the theater's stage view and `drawings`' figure chooser; it owns no stories, only the session (ADR-0023). |
| Story request | What the writer is sent for a brief: text only, the chosen stage sets' screens as places `p1` … and the figures as `f1` … (opaque ids the answer echoes), their names, roles and descriptions, the drawings' style and technique, the family's wish, own lines and modifiers, and the story's language (`StoryRequest`, `stories`' part `writing`). |
| Own lines | Lines the family wrote themselves (`Name: text`); the writer keeps them word for word and in order and only adds staging (`stories`' part `writing`, Q10). |
| Make a story | The one screen where the family asks the writer for a story: picked stage sets and figures, a wish (an idea, typed or said, or their own lines), tone, genre or a story idea, the story's language; reached from the Stories tab, a stage set, picked figures or a picture (`StoryMakerScreen`, `stories`' part `maker`). |
| Draft | A written story the family hasn't finished: stored at once with the system mark `draft`, listed under "Drafts", opened in the review; "Done" removes the mark (`stories`). |
| Review | The screen after writing: title, who plays, what happens, the scenes with a change field each, play, change, done, write again, make a new story from this, throw away (`StoryReviewScreen`, `stories`' part `maker`). |
| Change round | The family asks for changes to a written story (per scene or for the whole story); the writer answers only the changed and new scenes with the new outline, and the app keeps every untouched scene as it was (`stories`' part `writing`). |
| One-tap story | "Create a story" → "One picture, one tap": 1 to 6 photos and an optional prompt become figures, one stage set and a written story draft without a stop in between; one consent and cost question covers every send; the prompt is also the scan's hint for names and roles; the story carries the mark `made-from-picture` (`stories`' part `one_tap`, `drawings`' chain `FindFigures`). |
| Create a story | The one chooser for every way to make a story (one picture, one tap; from the library), reached from the home and the Stories tab; it remembers the way chosen last (`stories`' part `one_tap`). |
| Scene look | A scene's weather, time of day (with its night strength), season and mood look, the role its light falls on, whether the backdrop's light sources glow and its sky bodies show by time, and its renderer variants (`SceneLook`, format v5; ids in ADR-0028). |
| Time of day | A scene's time look (day, night, a sunset, …), with a night strength soft, normal or strong (`stories/script`, played by the theater). |
| Season | The story's season look, which a scene may override (spring, summer, autumn, winter, none). |
| Mood look | The colouring of a story mood (cheerful, exciting, calm, spooky), the story's or a scene's own. |
| Effect variant | A look id that picks a renderer's variant of an effect, e.g. a forked lightning (`lightning.forked`). |
| Colour wash | A toolkit effect: a spectrum of colours laid over the stage, the sky, the ground or a target, still or moving, tinting, glowing or shading (`WashStep`). |
| Custom particles | A toolkit effect: particles of a shape or a figure's cut-out in chosen colours, speed, direction, rate and reach, within a budget of 150 alive (`ParticlesStep` with a `ParticleSpec`). |
| Opening / closing | How the show starts and ends (`StoryScript.opening`, `closing`): a scene change from and to a covered stage (default a paper dissolve and a slow fade). |
| Scene change | How one scene gives way to the next: a fade, cross-fade, paper dissolve, iris or paper wipe at a pace, through black, the night or paper (`Change`, format v5; it replaced the curtain). |
| Audience | Who a story is for: little, child, teen, adult (one per look, ADR-0039) or another word (`StoryAudience`, format v5; `child` is the default). |
| Weather looks | A stage setting: the weather, season and mood looks colour the stage as each story says, or off (no tints, fog or shimmer; the rain, snow, thunder and the time of day stay) (`theater`). |
| Preset (look) | What a family chooses for the app's look (little ones, kids, teens, grown-ups; default kids): a theme, a medium, a reading font, a pen font, an icon form, a logo, the colours and the pace, as a definition in `assets/themes/presets.json` (`themes`, ADR-0031). Not the story audience, which `ai_access` keeps. |
| Theme | The ground, the shapes of surfaces and buttons and the way screens change (Zeichenblock, Bilderbuch, Nachtmarker), a definition in `assets/themes/themes.json`; its shape language is a closed list (`themes`). |
| Medium | How a line, a fill and a written word are painted (finger paint, coloured pencil, graphite line only and shaded, neon), a definition in `assets/themes/media.json` on one of four renderers (`themes`). |
| Look (of the app) | The preset a family chose with its graphite setting and the "Less motion" and "Sounds" switches (`LookChoice`, `themes`); not a scene look, which is the stage's (`theater/looks`). |
| Pen font | Stroke data for written text (headings, button labels), drawn stroke by stroke in the preset's medium; four, made from single-line fonts, with the project's own strokes for letters a font lacks (ẞ, „; `assets/themes/strokes/`, `themes`). |
| Look definition | One weather, season, time of day, mood look, effect variant or toolkit preset as data: an id, labels, a writer hint and its renderer's parameters, in the theater's versioned look files (`theater/looks`, ADR-0028). |
| Kritzel AI | The project's own way to the AI (ADR-0027, plan kritzel-ai-provider): a per-install OpenRouter key with a small allowance from the Kritzel key service, the default way in a store build without an own key; never in the F-Droid build (`ai_access`, part `kritzel_ai`). |
| Install id | An anonymous random UUID made on the device for Kritzel AI's registration, kept in the secure storage with the key and the install secret; no personal account (`ai_access`, ADR-0027 decision 7). |
| Monthly allowance | What the Kritzel AI subscription gives each store period: the key's limit is set to its usage plus `ALLOWANCE_USD` (about 1 EUR) at every renewal and to its usage when the subscription ends; shown as "about 150 stories a month", never as euros of credit (`ai_access`, part `purchases`; the key service). |
| Allowance | What a Kritzel AI key may spend: an invite's monthly allowance, the subscription's monthly allowance or the one-off starter allowance, shown as "about N stories" (what is left divided by a story's typical cost, from `assets/ai_access/kritzel_ai.json`) (`ai_access`). |
| Rig | The stage's light for a scene as one value (`LightRig`): an ambient pair (sky and ground), one key light on the sun's arc, an edge glow and up to the detail level's practical lights, multiplied into the drawing in the grade's pass; times and weathers are rig definitions (`theater`, ADR-0036). |
| Key light | The rig's one directed light: the sun's or the moon's on an arc over the picture, placed by a drawn sun or moon when the picture shows one; it lights the figures' edges and casts their shadows (`theater`, ADR-0036). |
| Practical | A light inside the picture that the grade draws as a pool: a drawn lamp, window or candle, an effect's light, a story's `lightOn` spot (`theater`, plan light-sources-and-shapes). |
| Detail level | How much the stage draws (`full`, `lean`, `minimal`), chosen from the device's measured raster times and kept per device, never part of a story (`theater`, ADR-0037). |
| Pitch black | The darkest time, a darker dark room: short, steep practicals and a contour glow on every figure (`theater`, plan light-sources-and-shapes). |
| Drawn cloud | A cloud the AI scan found in a picture: painted on the plate it darkens in place with the weather; cut out and placed back as a fixed figure it also drifts with the wind (`theater`, plan drawn-clouds). |
| Figure balancing | "Balance sizes": a screen's figures resized and placed so the cast can be seen and fits into the picture (the actors decide, the props follow, a huge figure may stand taller); the `BalanceScreen` use case of `stories/stage_sets` (plan figure-balancing). |
| Size mark | The size in lines the owner set for a file or a folder of the code, kept as `sizeMarks` in `architecture-rules.json`; the boundary check reports every mark past it (review "Lights & stage" H8). |

[^first-draft]: FIRST_DRAFT.md (product decisions and research)
