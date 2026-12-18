---
type: Evaluation
title: "Architecture spike: resources and audio"
description: "Who owns audio (recordings, later effects and music, synthesized clips, voice models), whether drawings, figures, plates, stage sets and recordings share a common 'resource' concept (name, description, tags, creator, where used), how usage is tracked without a module cycle and how it meets the owner's overwrite-or-copy decision, how the neural voices are delivered without a server, the playback port, a home rule for native code, and the order of the rest of M4; recommendation: a new audio module, a small pure resources module as shared vocabulary with data staying at its owner, usage answered by the using module, voices bundled behind a VoicePacks port, VoiceSource.speak(SpokenLine) plus ADR-0010's clip port; three proposed ADRs and the level-1 diagram after the change."
tags: [evaluation, architecture, spike, audio, resources, tags, usage, voice, theater, stories, drawings, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-18T20:00:00Z }
---

# Architecture spike: resources and audio
Status: spike done 2026-12-18 on `main` at 588f354, with the `isaqb-software-architect` lens, from the owner's answer to
finding B2 of the [architecture review of the batch "Story spike"](architecture-review-story-spike.md) ("audio can be a
top-level module … recordings should be handled similarly to drawings and figures … track which recordings are used
where … tags … maybe recordings and drawings etc. all fall under a 'resources' type with common things like owner,
tags, name, description, story and stage relations"). It reports options and recommendations only; the owner decides,
and the decisions then go into `TASKS.md`, `FIRST_DRAFT.md` and the ADRs. Taken as decided: the order of the rest of
M4 as approved on 2026-12-18 (fixes, own voices, parts of `stories`, the format change with the recording reference,
story store, modifiers spike, writer, prompt screen with review and change round, record a line in place with the
story editor, manual adjustment), ADR-0018 (parts of `stories`), and B4 as answered: editing a stage set that a story
uses asks "overwrite" or "create a new copy"; a copy needs a new name and is the saved, edited version.

## Summary

| # | Question | Recommendation |
| --- | --- | --- |
| 1 | Who owns audio | A new top-level module `audio` owns the family's sounds (recordings now; imports, effects, music later): `audio.sqlite` + `<app documents>/audio/`. Voice models and synthesized clips stay in `theater` (engine resources and a cache, not library items). `stories → audio`; the theater stays ignorant of it. |
| 2 | A common "resource" concept | A small pure-Dart module `resources` as shared vocabulary (reference, tags, info, origin, usage and search ports); each module keeps its own data and entities; no central metadata store. Search: one search port per owner, aggregated by the consumer (the writer in `stories`, a library-wide search in `lib/app`). |
| 3 | Where used | The using module answers "who uses X?" through `ResourceUsage` (it holds the references anyway), wired in `lib/app` across modules and in `stories`' providers across parts; providers keep no "used by" copies. Edits of a used stage set ask overwrite or copy; deletes name the users behind the parent gate, then proceed with fallbacks. |
| 4 | Voice delivery | Bundle both default voices in every build now (no new network, F-Droid the same), behind a `VoicePacks` port in `theater`; store-hosted downloads later as adapters in store flavours once the owner has decided the Play library licence and the iOS 26 floor. No third-party host. |
| 5 | Playback port | `VoiceSource.speak(SpokenLine)` with the speaker instead of flags (B6); the neural voice is a `VoiceSource` adapter that renders a clip and plays it through ADR-0010's `AudioPlayback`; recordings come through `TheaterClips`. The runner decides per line: clip if there is one, voice otherwise. |
| 6 | Native code home | One Swift/Kotlin file per channel next to the runner, channel `kritzel/<module>/<name>`, Dart side only in the owning module's `data/`, prefer allowlisted plugins; no logging, no network. |
| 7 | Order and slicing | Own voices stays theater-only; `resources` comes with the parts of `stories` (a move of the tag rules); `TheaterClips` with the format change; `ResourceUsage` with the story store; `audio` is created by "Record a line in place". |

## What the code shows today
- **Tags exist twice:** `drawings/library/domain/tags.dart` (`TagLimits` 30 code points, 20 per item,
  `normalizeTags`, `compareTags`) and a copy in `stories/domain/stage_set_tags.dart` (91 lines, "kept here so
  `stories/domain` stays free of the drawings barrel"; a test checks that both agree). Audio would be the third copy.
- **Names and descriptions per module:** figures (`Figure.name`, `FigureLimits` 1,000 stored / 40 typed;
  `FigureDescription` with `editedByFamily` and the AI's provenance, ADR-0014), drawings (`DrawingDescription`), stage
  sets (title, setting, tags), placed figures (name, description and tags scoped to the stage set, `stage_set.dart:326`).
  The fields look alike, but their rules differ (AI provenance, typed vs stored limits, scoped copies).
- **Usage today:** `StageSet.usedFigures` (`stage_set.dart:171`) keeps a plate in use from being deleted with a draft;
  deleting a figure (`FigureDeleter`, `figures_tab.dart:202`) doesn't ask stage sets, and the stage set editor drops
  placed figures whose library figure is gone on save (`stage_set_editor_screen.dart:306, 426`). No story is saved yet,
  so nothing records story use. A stage set copy exists (`StageSet.copied`, `stage_set.dart:174`, "duplicate" in the
  Stage sets tab).
- **Cross-module precedent:** `drawings` declares `MakeStageSetDrafts` (`library/presentation/library_widgets.dart:31`),
  `lib/app/library_home_screen.dart:35` passes `stories`' implementation in. The Sounds tab is a placeholder in the
  shell because "no module owns audio" (`library_home_screen.dart:188`).
- **Voice:** `VoiceSource.speak(text, language:, pitch:, speed:, narrator:)` (`theater/domain/voice_source.dart:12-18`);
  `TimelineRunner._say` passes `narrator: speaker is Narrator` and falls back to the estimated line length when the
  voice fails (`timeline_runner.dart:98-126`). No clip port or audio player exists yet (ADR-0010 accepted, not built).
- **Network:** only `ai_access/data` may use network APIs (`test/architecture/network_guard_test.dart`, §8). iOS
  deployment target 15.0.

## 1. Who owns audio
Audio comes in four kinds with different natures: **recordings** (the child's voice, attached to lines, later reused as
snippets, tagged and searchable), **imported files, effects and music** (M5, library items without a fixed role,
FIRST_DRAFT decision 10), **synthesized clips** of the own neural voice (derived from text and a voice, regenerable)
and **voice models** (engine data, about 60 MB each, no family content).

| Option | For | Against |
| --- | --- | --- |
| a. `stories` owns recordings (the review's earlier proposal, B2) | No new module; recordings attach to story lines | The owner now wants recordings as library items like figures: tags, reuse across stories, "where used", the Sounds tab, later imports, effects and music. That is a second library inside a module that is already about 88 % stage set code (review, Measurements); the Sounds tab would come from a module named after stories |
| b. `theater` owns them | It plays audio | The theater would get a library, a recorder, metadata and storage; it must stay "performs a validated script, depends only on `story_script`" (ADR-0002, ADR-0003); the clip port would lose its point |
| c. **New `audio` module** | Mirrors `drawings`: material the family makes becomes library items, `stories` uses them by id (ADR-0004); one place for the child's voice (microphone, files, never sent); the Sounds tab comes from its owner; grows into the M5 audio library without touching `stories` | A new top-level module (owner) and one new dependency `stories → audio`; little code until the first recording, so it must not be scaffolded early |

**Recommendation: c**, which revises the review's B2 proposal in the light of the owner's new requirements. The
**voice models and synthesized clips stay in `theater`**: they belong to how the theater speaks (like the system voices
and the voice settings it owns, ADR-0009), have no tags, are not searched, not exported and can be rebuilt; putting
them into `audio` would make `audio` a playback engine as well as a library and force `theater → audio`.

**The `audio` module:**
- **Responsibility:** keeps the family's sounds: records (later imports) audio items and stores them with their name,
  description, tags and transcript, and hands out their clips by id.
- **Owns:** `audio.sqlite` (audio items: id, name, description, tags, transcript, kind hint (line, effect, music,
  open; a hint, not a fixed role), duration, format, origin, created) and `<app documents>/audio/` (AAC in `.m4a`,
  mono, FIRST_DRAFT 2026-12-08).
- **Public entry** `lib/features/audio/audio.dart`: `AudioId`, a read model `AudioItem`, an `AudioCatalog` read port
  (items, item, the clip's file and duration, search), a record sheet (record, listen, re-record; returns an
  `AudioId`), the Sounds tab body, delete; the microphone permission and the recording plugin stay in `audio/data`.
- **Allowed dependencies:** `audio → resources` only. No `ai_access`: transcripts come from on-device speech-to-text;
  whether a recording's text metadata may reach the writer is decided with story types b/c (M5) and then flows as text
  through `stories`. Users: `stories → audio` (attach a recording to a line, resolve clips for the theater, put
  recordings into a `.story` export and create them on import), `lib/app` (Sounds tab, wiring).
- **Never knows:** stories, scripts, stage sets, the theater, AI providers, the network; it never sends audio
  anywhere and never plays a show.
- **Level 1:** one new block `audio`, arrows `stories → audio` ("recordings, clips") and `audio → device`
  ("microphone"). The Sounds tab placeholder leaves the shell.

Both `audio` (preview in the Sounds tab) and `theater` (shows) play audio: the same player package in both `data/`
layers is a library dependency, not a module dependency, and is fine.

## 2. "Resources" as a common concept
What is truly common: a reference across modules, the family's tags (identical rules today), a name and a description
for listing, the origin, "where used" and "find by words". What is not: each kind's fields and rules (a figure's AI
provenance per field, a stage set's screens, a recording's duration), its storage and its lifecycle.

| Option | Cost now | Cost later | Risks |
| --- | --- | --- | --- |
| a. **Shared vocabulary in a small pure module `resources`** (domain only, no data): `ResourceRef` (kind + id), `ResourceKind`, the tag rules, `ResourceInfo` (a read projection: ref, name, description, tags, origin, dates), `ResourceUsage` and `ResourceSearch` ports. Each module keeps its entities and tables and projects them to `ResourceInfo` | S: move the tag rules from `drawings` and `stories` (stored as text already: no data or format change), about 150–250 lines | XS–S per new kind: a projection, a search and a usage implementation | Grows into a god-entity or a `common` dump. Admission rule: only what is identical for at least two kinds, no kind-specific field, no storage, no Flutter |
| a'. Convention only: each module copies the rules, agreement tests keep them equal (today's tag copy) | none | A copy and a test per kind and rule; search and usage interfaces invented per pair | Drift between copies; no common type for search or usage |
| b. A `resources`/`library` module that owns the metadata and tags of everything by id (`library.sqlite`) | L: moves data ownership (owner), migrations in `drawings.sqlite` and `stories.sqlite`, every module writes there | Every metadata change crosses two owners without a transaction (ADR-0004): orphaned rows on delete, the AI scan's apply rules (`applyFinding`, family edits win) split across databases | A shared god-entity; the boundary each module just got (parts, `FigureCatalog`) leaks again |
| c. Per module only | none | Search and "where used" built per consumer and pair; a third and fourth tag copy; diverging UI | Inconsistency the family sees |

**Recommendation: a**, in steps (section 7). Common UI (a tag editor, a name and description sheet) goes to
`lib/core` as parameterised widgets without rules (the rules come from `resources` through the module), since a module
barrel with widgets would pull Flutter into the domain code that imports `resources`. Name alternative if
"resources" reads like Flutter assets: `library_kernel`.

**Search across resources:** each owner implements `ResourceSearch` over its own data (figures with their AI
descriptions in `drawings`, stage sets in `stories`, recordings with transcripts in `audio`); the consumer aggregates:
the writer's local pre-selection in `stories` (types b and c) and, later, a library-wide search in `lib/app`, which may
use every module. A central index is not recommended now: it is a copy across owners that goes stale without
cross-module transactions; if measurements ever demand one, it is a rebuildable cache, never the owner.

**"Owner" of a resource.** The app has no accounts (hard rule), so "owner" can mean:
- **Origin** (recommended now): made in this app, imported from a shared `.story` (another family's drawings and their
  child's voice), the app's demo material. Needed anyway for the import and for privacy (an imported recording is
  another child's voice).
- **"Made by"** (owner question): a family member's first name from a small local list, chosen when drawing or
  recording. It is a child's name, so it stays on the device: never in AI requests (the writer sends metadata), not in
  a `.story` export unless the parent includes it.
- The device itself (implicit; nothing to store).

## 3. Usage tracking ("where used")
Users of resources are stories (figures, screens, recordings) and stage sets (figures, plates); providers are
`drawings`, `audio` and the `stage_sets` part. The relation already lives in the user's data (a script's references,
a stage set's placed figures).

**Recommendation, one pattern for all:**
1. **The using side answers.** `ResourceUsage.usesOf(ResourceRef) → List<ResourceUse>` (the user's ref and title),
   declared in `resources`, implemented by `stories` (its `library` part for stories, `stage_sets` for stage sets),
   combined and wired in `lib/app` for `drawings` and `audio`, and inside `stories`' providers for `stage_sets`
   (replaces B3's own `StageSetUsage`; same direction `library → stage_sets`, no part cycle).
2. **An index inside the user:** the story store writes a `story_uses` table (story, kind, ref) in the same transaction
   as the story, so the lookup is fast and never stale. Providers keep no "used by" counters (ADR-0004: no transaction
   across owners).
3. **Library views** show "used in" from the same port (the planned "Library view by story" becomes this port; no
   separate `drawings` port).
4. **Edit of a used resource (B4):** on save, the stage set editor asks the port; if stories use the set: "Overwrite
   (N stories play the change)" or "Save as a new copy" (asks a new name; `StageSet.copied` exists; the copy is the
   edited version, the original stays for the stories). No parent gate: it changes, doesn't delete. The same dialog
   later for a recording used in more than one place ("replace everywhere" / "new recording for this line"), and for
   figures if the owner wants it.
5. **Delete of a used resource:** behind the parent gate as every delete; the dialog names the users ("Used in
   'Dragon trip', 'Bedtime' and 2 more"); the delete then proceeds and the users fall back: a missing figure plays a
   placeholder (ADR-0004), a missing recording plays the voice, a missing screen plays the paper fill (review B4). No
   cascades across modules and no blocking, so a family never gets stuck.
6. **Exports are unaffected:** a `.story` carries snapshots (owner, 2026-12-18); the import creates new resources
   with origin "imported".

## 4. Voice delivery without our own server
Sizes from the [clean German voice evaluation](clean-german-voice.md#distribution-as-in-app-downloads): about 63 MB per
voice, about 160 MB for German and English with their phonemizers.

| Option | For | Against |
| --- | --- | --- |
| Bundle in every build (Play: in the bundle or an install-time asset pack; iOS: in the app; F-Droid: in the APK) | Offline at once, no new network access, same code everywhere, no voice-missing state | App about 160 MB larger; both languages for everyone |
| Store-hosted downloads (Play on-demand asset packs; Apple-hosted Background Assets) | Small install; the store or the system downloads like an app update, the app opens no connection | Play needs Google's asset-delivery library (closed licence, not on the allowlist): Play flavour only; Apple-hosted packs need iOS 26 (target 15.0 today); two platform channels; a "voice not there yet" state; store configuration is the owner's step |
| Public host (Hugging Face, GitHub Releases) | Works everywhere, F-Droid included | Network outside `ai_access`: changes a hard rule and the guard, reveals the device's IP address, needs pinned hashes |

**Recommendation:** bundle both default voices in the own-voices plan, behind a `VoicePacks` port in `theater/domain`
(which voices exist, their files, later "fetch") with a bundled adapter in `theater/data`. Store-hosted downloads then
come as adapters in store flavours without touching the engine, once the owner decides the Play library exception and
the iOS 26 floor. No third-party host. **Voice models belong to `theater`.** F-Droid: the bundle needs nothing more,
but the sherpa-onnx native libraries must build from source there (clean German voice evaluation, F-Droid).

## 5. The playback port
Recommended shape (theater domain, pure Dart):
- `VoiceSource.speak(SpokenLine line)` with `SpokenLine(text, language, speaker)`, the speaker being the narrator or a
  role id with the role's `Voice`; adapters map it (system TTS: the narrator choice and preferences, today's
  `chooseLineVoice`; neural: a voice per role, later from the LLM format's deep/normal/high). An optional
  `prepare(Iterable<SpokenLine>)` (no-op by default) lets the neural adapter render ahead. This removes the
  `narrator` flag (B6) and needs no new flag per rule.
- ADR-0010's ports: `AudioPlayback` (play a `Clip`, complete at its end, stop) with one adapter in `theater/data`;
  `TheaterClips` (`clip(ClipRef) → Clip?`, a `Clip` being a file, format and duration), implemented by `stories`, which
  resolves the script's opaque `ClipRef` through `AudioCatalog`, as it does images through `TheaterImages`.
- The **neural voice** is a `VoiceSource` adapter: it renders a line into a clip (cached by voice, text and speed in
  `theater`'s cache folder, never exported) and plays it through `AudioPlayback`. With a real-time factor of 0.05 on a
  Mac but slower phones, it renders the next lines while the current one plays.
- The **runner** decides once per `say` step: caption; if the line has a recording and `TheaterClips` returns it,
  `AudioPlayback.play(clip)` (timeout: its duration plus a margin); otherwise `voice.speak(line)`; on failure the
  estimated length as today. Later sound steps (effects, music; "every sound has an actor") use `TheaterClips` and
  `AudioPlayback` without the voice.
- `story_script`: `SayStep` gets an optional `recording: ClipRef` (an opaque string like `DrawingRef`) in the M4
  format change; referencing the recording directly (not a line id with a side table) makes reuse, export and
  `story_uses` simple.

Both paths meet in `AudioPlayback`, so the owner's "both play through the clip port" holds: recordings through
`TheaterClips`, synthesized lines through the same playback adapter.

## 6. Native code home rule (B10)
For architecture §8: prefer a maintained plugin on the licence allowlist (recording, playback, sherpa-onnx via FFI);
own platform code only where none fits, as one file per channel next to the runner
(`ios/Runner/<Module><Name>Channel.swift`, `android/app/src/main/kotlin/…/<Module><Name>Channel.kt`), channel name
`kritzel/<module>/<name>`, the Dart side only in that module's `data/`; native code doesn't log content and opens no
network connection (store asset delivery is the system's download, not ours); checked in review, and a small guard can
check that each `kritzel/<module>/` channel name appears only under `lib/features/<module>/data/`. The Personal Voice
channel moves out of `AppDelegate.swift` into `PersonalVoiceChannel.swift` with the own-voices plan.

## 7. Order and slicing
Before the own-voices plan only this report's decisions are needed; nothing must be built first.

| Step (approved order) | Architecture work it carries |
| --- | --- |
| Fixes | none |
| Own voices | Theater only: `SpokenLine` (B6), `AudioPlayback` with its adapter, the neural `VoiceSource` adapter with its cache, `VoicePacks` with the bundled adapter, the native code rule in §8 (B10); ADR-0021. Creates neither `audio` nor `resources` |
| Parts of `stories` | Creates `resources` with the tag rules and `ResourceRef` (a move: `drawings` and `stage_sets` use them, the agreement test goes); ADR-0020; level-1 diagram and `architecture-rules.json` gain `resources` |
| Format change | `SayStep.recording: ClipRef?` in the same bump; `TheaterClips` and the runner's clip branch, tested with a fake clip source |
| Story store | `story_uses` index, `ResourceInfo`, `ResourceUsage` (stage sets, figures), "used in" in the library views, B4's overwrite-or-copy dialog, delete dialogs that name users |
| Modifiers spike, writer, prompt screen | The writer's pre-selection searches through `ResourceSearch` of the owners it needs |
| Record a line in place | Creates `audio` (record sheet, `audio.sqlite`, files, `AudioCatalog`, microphone permission), `stories → audio`, `stories` implements `TheaterClips` through it, usage for recordings, a first Sounds tab body (list, play, name, tags, used in); ADR-0019 |
| Manual adjustment; later M5 | Imports, snippets, effects, music and the library-wide search extend `audio` and `lib/app` |

The common concept starts small (tags and references, a move without data changes) and grows only when a second user
needs the next piece; nothing in this order blocks option b later, should the owner ever want it.

## Decisions for the owner
1. New top-level module `audio` for the family's sounds (recordings now; imports, effects, music later): recommended yes.
2. Voice models and synthesized clips stay in `theater` (engine data and a cache, not library items): recommended yes.
3. "Resources" as a shared vocabulary in a small pure module `resources`, each module keeping its own data; no central metadata store: recommended yes.
4. "Owner" of a resource: record only the origin now (made here, from a shared story, demo); a local "made by" name later only if you want it, never sent to the AI or exported: your call.
5. "Where used" answered by the using module through one `ResourceUsage` port, wired in `lib/app`; no "used by" copies in providers: recommended yes.
6. Editing a used stage set asks "Overwrite" or "Save as a new copy" (your B4), later the same for recordings; deleting a used resource names its users behind the parent gate, then proceeds with fallbacks: recommended yes.
7. Voices bundled in every build now, behind a `VoicePacks` port; store-hosted downloads later after your decisions on the Play asset-delivery library (closed licence, Play flavour only) and the iOS 26 floor; no third-party host: recommended yes.
8. `VoiceSource.speak(SpokenLine)` with the speaker instead of flags; the neural voice as a `VoiceSource` that plays through `AudioPlayback`; recordings through `TheaterClips`: recommended yes.
9. Native code home rule in §8 (one file per channel, `kritzel/<module>/<name>`, Dart side in the module's `data/`): recommended yes.
10. Slicing: own voices theater-only; `resources` with the parts of `stories`; `TheaterClips` with the format change; `ResourceUsage` with the story store; `audio` created by "Record a line in place": recommended yes.

## Proposed ADRs

### ADR-0019 (proposed): The family's sounds live in an `audio` module
**Context.** Recordings of lines come in M4; imports, snippets, effects and music in M5. The owner wants them handled
like drawings and figures: library items with tags, reused across stories, with "where used". `stories` is mostly
stage set code (ADR-0018), and the theater must stay a performer of validated scripts.
**Decision.**
- A top-level module `audio` keeps the family's audio items: `audio.sqlite` and `<app documents>/audio/` (AAC `.m4a`,
  mono). Public entry `audio.dart`: `AudioId`, `AudioItem`, `AudioCatalog`, the record sheet, the Sounds tab body,
  delete.
- Dependencies: `audio → resources`; `stories → audio`; the composition root hosts its tab. `audio` knows no stories,
  scripts, theater, AI or network.
- Recordings never leave the device except inside a `.story` export behind the parent gate (FIRST_DRAFT 2026-12-08).
- Voice models and synthesized clips are not audio items: they stay in `theater` (ADR-0021).
**Consequences.** Level 1 gains `audio` with `stories → audio` and the device's microphone; the module is created by
the first plan that stores a recording, not earlier; "Delete all data" asks `audio` too.

### ADR-0020 (proposed): Resources share a vocabulary, not a store
**Context.** Figures, drawings, plates, stage sets, stories and recordings all have a name, description, tags and
users; the tag rules exist twice already. Story types b and c search the library; deletes and edits need "where used".
ADR-0004 gives each piece of data one owner and no transactions across modules.
**Decision.**
- A pure-Dart module `resources` (domain only, no data, no Flutter, no dependencies) holds `ResourceRef`,
  `ResourceKind`, the family's tag rules, `ResourceOrigin`, `ResourceInfo` and the ports `ResourceUsage` and
  `ResourceSearch`. Admission: only what is identical for at least two kinds.
- Every module keeps its entities, tables and rules and projects them to `ResourceInfo`.
- The using module answers `ResourceUsage` from its own data (an index table written with the user's own
  transaction); providers keep no copies. Across modules it is wired in `lib/app`, across parts in the module.
- Edits of a used resource ask "overwrite" or "save as a new copy"; deletes name the users behind the parent gate and
  proceed; users fall back (placeholder, voice, paper fill).
- Search is per owner, aggregated by the consumer; no central index.
- Shared metadata widgets live in `lib/core`, parameterised, without rules.
**Consequences.** `drawings`, `stories` and `audio` depend on `resources`; the tag copy in `stories` and its agreement
test go; a central metadata module stays possible later but is not planned.

### ADR-0021 (proposed): Spoken lines, clips and voice packs (amends ADR-0010, note on ADR-0009)
**Context.** The own neural voices (owner, 2026-12-17) and recorded lines both play audio; `VoiceSource.speak` grows a
flag per rule (`narrator`); the voices should be offered without our own server.
**Decision.**
- `VoiceSource.speak(SpokenLine)` carries text, language and speaker (narrator or role with its `Voice`), plus an
  optional `prepare`.
- ADR-0010's `TheaterClips` and `AudioPlayback` are built as decided; the neural voice is a `VoiceSource` adapter that
  renders clips into `theater`'s cache and plays them through `AudioPlayback`. The runner plays a line's recording when
  `TheaterClips` has it, otherwise the voice.
- `SayStep` gets an optional opaque `recording: ClipRef` in the M4 format change.
- Voice models are `theater` data behind a `VoicePacks` port; the default voices ship bundled in every build. Store
  downloads come later as adapters, after the owner's decisions; no third-party host. The neural voice runs on the
  device (ADR-0009 holds).
**Consequences.** One audio player and the sherpa-onnx runtime in `theater/data` (licences checked in the plan); the
app grows by about 160 MB; the F-Droid build compiles sherpa-onnx from source; architecture §8 gets the native code
rule.

## Level-1 diagram after the recommendation
```mermaid
%% arch:level-1
flowchart LR
  subgraph app_[Kritzel-Theater app]
    shell["app shell (lib/app)"]
    stories[stories]
    drawings[drawings]
    audio[audio]
    theater[theater]
    story_script[story_script]
    resources[resources]
    ai_access[ai_access]
  end
  shell -- "routes, wiring, settings, usage ports" --> stories
  stories -- "script model, validate" --> story_script
  stories -- "figures, sprites, plates, flat images" --> drawings
  stories -- "recordings, clips" --> audio
  stories -- "play" --> theater
  stories -- "AI: write script, describe stage sets" --> ai_access
  stories -- "refs, tags, usage" --> resources
  drawings -- "refs, tags, usage" --> resources
  audio -- "refs, tags, usage" --> resources
  drawings -- "AI scan: describe, name, find figures" --> ai_access
  theater -- "read script" --> story_script
  ai_access -- "chat + vision, OAuth PKCE" --> openrouter[[OpenRouter]]
  drawings -- "camera, photos" --> device[[Device platform]]
  audio -- "microphone" --> device
  theater -- "text-to-speech, audio out, voice packs" --> device
```
Solid arrow = call through the module's barrel file; the shell may use every module (one arrow drawn). The matching
`architecture-rules.json` change: `"resources": []`, `"audio": ["resources"]`, `"drawings": ["ai_access",
"resources"]`, `"stories": ["story_script", "drawings", "theater", "ai_access", "audio", "resources"]`; no cycles.
Eight blocks on level 1 stay within the 3–9 rule.
