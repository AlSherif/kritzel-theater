---
type: Evaluation
title: "Architecture review of the module entry points"
description: "Focused review (owner, 2026-12-30: 'Yes') of what the eight modules' public entries export and what importing them compiles, prompted by the web stage spike and the owner's rule that the stage reaches other modules only through their interfaces and ports. Measured on main 559412e6 with a static import walk: every barrel but resources' and themes' exports provider files whose default binding is a data/ adapter, and a Dart import loads a library's whole closure whatever `show` names, so the theater's 117 stage files compile 676 of the app's 779 files with 155 data/ files of other modules (OpenCV, ONNX, drift, dart:ffi); 59 of 235 domain/ files (25 %) and two part model entries have forbidden libraries in their compile closure, because the purity check follows `show` lists while the compiler does not. 9 findings (2 high, 3 medium, 4 low), a target structure of three entry kinds per module (model and ports, the module's interface for the app, wiring for composition roots), how the web stage plan's revision 2 fits it (it does, with two corrections), a proposed ADR-0041 after the web stage's ADR-0040, and two follow-up plans."
tags: [evaluation, architecture, review, entries, barrels, ports, wiring, riverpod, domain-purity, web, theater, stories, audio, drawings, ai_access, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-30T16:00:00Z }
---

# Architecture review of the module entry points
Status: review done 2026-12-30 on `main` at 559412e6 with the `isaqb-software-architect` lens (and the method of
`architecture-review`). It reports findings only; which go into `TASKS.md` or into plans is the owner's call.

**Why now.** The owner wants a web demo player that plays stories on the real stage in a browser, and set the rule
(2026-12-30): "the stage should access other modules via their external interfaces/ports - if that holds then all we
have to do is replace their implementation in the webplayer. It should otherwise use the app code. The stubs can also
be maintained in the app code but not used. We want to have a solid decoupled easily maintainable structure." The web
stage spike's revision 2 (`docs/plans/m5-single-web-stage-spike.md` on the branch `docs/plan-web-stage`, aa2dac06, not
approved yet) found that the barrels pull in adapters. The owner approved this focused review the same day ("Yes").

**Question.** Should every module's entry be split, for example into a "model and ports" entry for other modules and
a "wiring" entry only the composition roots import? Or is there a better structure that fits Flutter and Riverpod and
the rules already in place (part model entries `<part>/<part>_model.dart`, the domain purity check over the import
closure, the ports `StoryStage`, `StoryEditing`, `TheaterImages`, `VoiceSource`)?

**Read against** [ADR-0002](../architecture/adr/0002-module-layout.md) with its amendment,
[ADR-0018](../architecture/adr/0018-parts-of-stories.md), [ADR-0019](../architecture/adr/0019-sounds-and-voices-live-in-audio.md),
[ADR-0020](../architecture/adr/0020-resources-share-a-vocabulary.md), [ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md),
[ADR-0031](../architecture/adr/0031-themes-module.md), [architecture.md](../architecture/architecture.md) §4 and §5,
`architecture-rules.json`, `scripts/check_boundaries.py` and the eight module pages, and checked against the code.

## Summary
The modules' **interfaces are mostly right; their packaging is not.** What the barrels export is, by type, already
ports: of the 53 exported providers, those that serve a capability are typed by a domain port
(`Provider<FigureCatalog>`, `Provider<VoiceSource Function()>`, `Provider<StageSetCatalog>`, `Provider<AiGateway>`);
the rest are notifiers and flags (the look choice, the library focus, the audience, "AI connected").
The stage itself is written against ports (`TheaterImages`, `VoiceSource`, `AudioPlayback`, `SoundFocus`) and the
script model. But each of those providers is declared in the same file that binds it to its adapter, and the barrels
export those files. A Dart import loads the imported library and everything it imports, whatever its `show` list
names; `show` narrows the names in scope, not the libraries the compiler must load. So importing one type from
`stories.dart` compiles OpenCV, ONNX Runtime and drift.

Measured from the theater's five stage parts (`stage`, `lighting`, `effects`, `looks`, `weather`; 117 files): their
compile closure is **676 of the app's 779 Dart files**, among them **155 `data/` files of other modules** (all of
`drawings/data`, `stories/data` and `audio/data`) and the native libraries (`dart:ffi`, `opencv_dart` in 15 files,
`flutter_onnxruntime` in 2, `drift` in 17). The stage uses none of it: its names from other modules are the script
model, `StoryAudience`, audio's domain ports and two words of `resources`, plus three audio defaults in one file
(M4). With the imports pointed at pure entries the same closure is about **155 files with no native library**
(simulated, see "Measurements").

The same mechanism hides a second problem: **the domain purity rule is checked by names, while the compiler works by
libraries.** `check_boundaries.py` follows `show` lists, so a `domain/` file that imports a barrel `show SomeType`
passes. 59 of 235 `domain/` files (25 %) have Flutter, plugins or drift in their real compile closure, 51 of them
native or `dart:io` libraries; even the part model entries `theater/effects/effects_model.dart` and
`theater/lighting/lighting_model.dart` compile 574 and 578 files. `drawings` is the exception that shows the way: all
46 of its domain files are pure, because its parts use model entries.

**Recommendation.** Not a split of every barrel that every importer must choose between, but three entry kinds per
module, added step by step and enforced by the checker:
1. `<module>_model.dart`, **model and ports**: domain files only, pure by compile closure; what other modules'
   domain and data code and any second composition root import. Only where the barrel is not pure already
   (`resources.dart` is its own model entry).
2. `<module>.dart`, the **module's interface for the app**, as today: it re-exports the model entry and adds the
   widgets other modules show and the port-typed providers; screens and controllers of other modules import it.
3. `<module>_wiring.dart`, **wiring for composition roots only**: the overrides that bind the module's `data/`
   adapters to its providers (`List<Override>`), composed in `appOverrides()`. Then the barrel's closure holds no
   adapter.

Steps 1 and the checker's switch to compile closures are small and cheap (about 10 new entry files and import lines
in about 85 files) and are all the web stage needs. Step 3 is the larger, optional hygiene step (24 provider files),
best after the batch "Themes & design". The web stage plan's revision 2 is the first slice of this target and fits it,
with two corrections (see "The web stage plan, revision 2").

## Measurements
Method: a static walk over `lib/` (Python, about 120 lines, run from the scratchpad, not committed): each file's
`import`, `export` and `part` directives, resolved like `check_boundaries.py` resolves them (package and relative
URIs; there are no conditional imports in `lib/`). The **compile closure** follows every directive regardless of
`show` (what the compiler loads); the **show-aware closure** follows `show` lists the way the checker's purity rule
does. Generated l10n (`lib/core/l10n`, git-ignored) was not present in this worktree and counts as one outside URI.
Counts are files; "data" means a file under a `data/` folder.

**Modules** (Dart files, of them `data/`): `ai_access` 111 (47), `audio` 65 (27), `drawings` 154 (56), `editor` 6
(0), `resources` 9 (0), `stories` 190 (51), `theater` 128 (3), `themes` 75 (9); `lib/` 779 in all.

**What each entry exports and what importing it compiles:**

| Entry | Exports (files): domain / presentation | Exported providers | Compile closure | of it `data/` | Native or I/O libraries reached |
| --- | --- | --- | --- | --- | --- |
| `resources.dart` | 8 / 0 | 0 | 9 | 0 | none |
| `themes.dart` | through 4 part entries | 12 | 76 | 9 | none (`shared_preferences`) |
| `ai_access.dart` | 9 / 9 | 6 | 59 | 12 | `dart:io`, `http`, `flutter_secure_storage` |
| `audio.dart` | 12 / 14 | 9 | 76 | 27 | `dart:io`, `drift`, `flutter_onnxruntime`, `record` |
| `drawings.dart` | 23 / 18 | 12 | 294 | 95 | `dart:ffi`, `opencv_dart`, `drift`, `flutter_onnxruntime`, `image_picker`, `http`, … |
| `stories.dart` | the `script` and `ai_wishes` entries + 10 / 19 | 12 | 558 | 155 | all of the above |
| `theater.dart` | 2 / 11 | 2 | 686 | 158 | all of the above |
| `editor.dart` | 0 / 2 | 0 | 692 | 158 | all of the above |

- Per export: in `stories.dart` the script entry compiles 18 files and the stage set domain files about 30, but
  `library/domain/story.dart` already compiles 368 (110 `data/`), because it imports `stage_sets/stage_sets.dart`
  `show StageSetId` and that part entry exports `stage_sets_providers.dart` (366 files, 110 `data/`). In
  `drawings.dart` every domain export stays under 50 files with no `data/`; the provider and widget exports compile
  71 to 285 files with 37 to 93 `data/` files. In `audio.dart` the domain ports compile 1 or 2 files each;
  `voice_providers.dart` 33 (20 `data/`, ONNX), `recording_providers.dart` 26 (drift, `record`).
- Existing part model entries: `drawings/library/library_model.dart` 31 files, `review_model.dart` 40,
  `ai_scan_model.dart` 36, `stories/playwright/playwright_model.dart` 32, `ai_wishes_model.dart` 2,
  `themes/definitions/definitions_model.dart` 8, all with no `data/`; but `theater/effects/effects_model.dart` 574
  and `theater/lighting/lighting_model.dart` 578, each with 155 `data/` files (two `effects/domain` files import
  `stories.dart`).
- **The stage** (the five stage parts, 117 files, 43 of which import a barrel, 15 of those in `domain/`): compile
  closure 676 files (`stories` 189, `drawings` 154, `themes` 75, `audio` 63, `ai_access` 57, `core` 12, `resources` 9,
  `theater` 117), with 155 foreign `data/` files and `dart:ffi` (1 file), `opencv_dart` (15), `flutter_onnxruntime`
  (2), `drift` (17), `path_provider` (8), `dart:io` (17), `record`, `image_picker`, `http`, `flutter_secure_storage`
  (1 each). The show-aware closure is barely smaller (665), because 17 of the theater's 34 presentation imports of
  `stories.dart` carry no `show`. `theater_screen.dart` alone: 671. The bottom part `effects`: 604.
- **Simulated fix:** the same walk with the stage's imports of `stories.dart` pointed at `script/script.dart` plus
  `library/domain/story_audience.dart`, of `audio.dart` at `voices/domain` and `playback/domain`, and the three audio
  defaults of `theater_screen.dart` behind a port: 155 files (`theater` 117, `stories` 19, `audio` 8, `resources` 9,
  `core` 2), no `data/` file of another module, packages `flutter`, `flame`, `flutter_riverpod`, `material_ui`,
  `shared_preferences` only.
- **Domain purity by compile closure:** 59 of 235 `domain/` files reach a `domainForbidden` library (`ai_access` 8 of
  28, `audio` 4 of 15, `stories` 22 of 75, `theater` 24 of 45, `editor` 1 of 1; `drawings` 0 of 46, `resources` 0 of
  8, `themes` 0 of 17); 51 of them reach native or I/O libraries. The root cause is **54 import lines in 43 files**
  (`stories` 24, `theater` 22, `audio` 4, `ai_access` 3, `editor` 1) that import a barrel or a part's main entry
  instead of a pure entry: `stories.dart` (19), `stories/library/library.dart` (9), `stories/stage_sets/stage_sets.dart`
  (8), `drawings.dart` (6), `ai_access/safety/safety.dart` (3), `audio/playback/playback.dart` (3), `audio.dart` (3),
  and one each of `voices.dart`, `writing.dart`, `theater/stage/stage.dart`. The other 16 are impure only through
  those, or through the two impure model entries.
- `python3 scripts/check_boundaries.py`: 0 violations across 8 modules and 34 parts; "harness tool: 132 imports of
  module internals in 17 files". The checker sees no problem in any of the above, by design (ADR-0023).
- Tests: 492 test files; 474 import module internals (allowed for tests), 360 a barrel, 74 build a `ProviderScope` or
  `ProviderContainer`.

**Providers read across modules** (a file of one module names another module's provider; the shell left out):

| Provider's module → reader | Files | Providers |
| --- | --- | --- |
| `drawings` → `stories` | 15 | `figureCatalogProvider`, `findFiguresProvider`, `photoSourceProvider`, `flatImagesProvider`, `contactSheetsProvider`, `backgroundPlatesProvider`, `backdropHandoverProvider` |
| `drawings` → `theater` | 4 (all `performance`) | `figureCatalogProvider` |
| `drawings` → `editor` | 1 | `figureCatalogProvider` |
| `stories` → `theater` | 4 (all `performance`) | `playableStoriesProvider`, `stageSetCatalogProvider` |
| `stories` → `editor` | 1 | `playableStoriesProvider`, `storyLibraryProvider`, `storyStageProvider` |
| `audio` → `theater` | 2 (`theater_screen.dart`, one `performance` file) | `deviceVoiceProvider`, `soundFocusProvider`, `recordingCatalogProvider` |
| `audio` → `editor` | 1 | `recordingTidierProvider` |
| `ai_access` → `stories` | 4 | `aiGatewayProvider`, `aiAccountConnectedProvider`, `currentAudienceProvider` |
| `ai_access` → `drawings` | 2 | `aiGatewayProvider`, `aiAccountConnectedProvider`, `aiNeedsSetUpProvider` |
| `theater` → `editor` | 1 | `theaterImagesProvider` |

All run along allowed arrows; all are typed by a port except two flags (`aiAccountConnectedProvider`,
`aiNeedsSetUpProvider`) and one notifier (`currentAudienceProvider`). `appOverrides()` in `lib/app` composes the
cross-module wiring (`usageOverrides`, `stageOverrides`, `editorOverrides`, `libraryTripOverrides`,
`lookSoundOverrides`, the store wiring); fail-safe defaults exist as `UnwiredStoryStage`,
`UnwiredShowStage`, `UnwiredStoryEditing`, `UnwiredResourceUsage`, `UnwiredLookVocabulary`. A module's own adapters,
in contrast, are bound inside the module: 24 `presentation/` files declaring 116 providers import `data/` directly
(`ai_access` 4 files / 39 providers, `stories` 8 / 26, `drawings` 5 / 24, `audio` 4 / 14, `themes` 2 / 12, `theater`
1 / 1).

**Widgets shown across modules:** `ai_access` → `drawings`, `stories` (`AiSettingsScreen`, `AiSendNotice`,
`ensureAiSend`); `audio` → `drawings`, `stories`, `editor` (`ScreenHint`, `DictationButton`, `showRecordSheet`);
`audio` → `theater` (`ScreenHint`, in `performance/try_on_stage_screen.dart`); `drawings` → `stories`, `editor`,
`theater` (`DrawingThumbnail`, `FigureSprite`, `DrawingFigureChooser`, `TagEditor`, `AiTagChips`,
`LibraryViewChooser`, `openFigure`; in `theater` only in `performance/try_on_stage_screen.dart`);
`stories` → `theater` (`StageSetCanvas`, `ScreenCountBadge`, in the same file), `editor` (`showScreenChooser`);
`theater` → `editor` (`SceneStartView`); `themes` → `stories` (`KritzelThemeScope`, `LookScope`, `PictureCacheScope`,
`WrittenText`). No stage part shows another module's widget.

## Findings

### M1 (high): importing any name from a barrel compiles the module's adapters
**Evidence.** The barrels of `ai_access`, `audio`, `drawings`, `stories`, `theater` and `editor` export provider and
widget files whose own imports reach `data/` (table above: 12 to 158 `data/` files per barrel). A Dart import loads
the whole library graph behind it; `show` changes nothing about that. So:
- the stage's 117 files compile 676 files and 155 foreign `data/` files, although every name they take is pure
  (the web stage plan's walk: 99 names from `stories`, all in `domain/`; 10 domain names and 3 defaults from `audio`;
  2 from `resources`; none from `drawings`, `themes` or `ai_access`);
- the stage's own ports are affected too: `theater/stage/domain/theater_images.dart` (the port a web root would
  implement) compiles 579 files, `theater_clips.dart` 559, because they import `stories.dart` and `audio.dart`;
- the editor's one domain file, `editor_session.dart`, compiles 559.

**Proposed fix (S–M).** A model entry `<module>_model.dart` per module whose barrel is impure (`stories`, `audio`,
`drawings`, `ai_access`; later `theater`, `themes` if another module's domain needs them), exporting only domain
files through pure part model entries; the barrel re-exports it, so no importer has to change. Other modules' code
that needs only types and ports imports the model entry. About 10 new entry files (with part model entries such as
`stories/library/library_model.dart`, `stories/stage_sets/stage_sets_model.dart`, `audio/playback/playback_model.dart`,
`audio/voices/voices_model.dart`, `ai_access/safety/safety_model.dart`, `ai_access/gateway/gateway_model.dart`,
`drawings/scanning/scanning_model.dart`, `drawings/rendering/rendering_model.dart`) and import lines in about 85 files.

**Web player.** This is the blocker: `dart:ffi` and the FFI code of `opencv_dart` and of drift's native backend
cannot compile for the web, and the rest of the adapters (file system, `dart:io`, `dart:isolate`) would only compile
as stubs that throw. With the fix the stage compiles from pure entries (simulated: 155 files, no native library); the
web stage plan's T1 confirms the exact errors with one real build.

### M2 (high): domain purity is checked by names, but Dart compiles by libraries
**Evidence.** ADR-0023 ("Domain purity covers the import closure") and `check_boundaries.py` (`forbidden_chain`)
follow `show` lists: a `domain/` file that imports a barrel or a part entry `show SomeType` passes if the exports that
can carry `SomeType` are pure. ADR-0023 rejected per-module pure entries ("would keep the full compile closure of
domain code pure … revisit if domain code must run under plain `dart test`"). Today 59 of 235 domain files (25 %)
compile Flutter, plugins or drift; 51 reach `dart:ffi`, `opencv_dart`, drift or ONNX. Examples:
`stories/library/domain/story.dart` and `playable_story.dart` (368 and 373 files, through `stage_sets.dart show
StageSetId`), `audio/hints/domain/screen_hints_use_case.dart` (39 files, ONNX, through `voices.dart`),
`audio/recordings/domain/recording.dart` (`dart:io`, through `playback.dart show ClipFormat`),
`ai_access/gateway/domain/ai_failure.dart` (through `safety.dart show AiAudience`), `theater/effects/domain/audience_limits.dart`
(564 files, through `stories.dart`). The "pure" model entries `effects_model.dart` and `lighting_model.dart` compile
574 and 578 files: the checker checks that a model entry exports only `domain/` files, not that their closure is pure.
`architecture.md` §5 says "A `domain/` file's whole import closure stays free of Flutter, plugins, databases and
HTTP", which is true of names only. `drawings` (0 of 46) shows the convention that works: domain code imports part
model entries, never part entries.

**Proposed fix (S, with M1).** The checker computes the compile closure (all directives, `show` ignored) for every
`domain/` file and every model entry, and fails on a `domainForbidden` library or a `data/` file of any module in it
(the `show`-following walk stays only to name the chain in the message). Domain and data code reach another part or
module only through its model entry, or through an entry that is pure as a whole (`script/script.dart`,
`resources.dart`). The 54 root-cause import lines in 43 files change; nothing else does. The checker change goes in
last within the plan that fixes the lines, so `main` stays green. This supersedes ADR-0023's rejected alternative:
the web compile is the trigger it named (domain code that must compile without Flutter's plugins).

**Web player.** Needed for the stage: 15 of its 43 barrel-importing files are `domain/` files, and `decodeStory`
(which the web root uses to read a stored story) compiles 375 files today, through `story.dart` and
`story_format_reader.dart` importing `stage_sets.dart show StageSetId`.

### M3 (medium): the adapter binding lives in the providers the barrels export
**Evidence.** The exported providers that serve a capability are ports by type (see "Measurements"), but each is declared with
its adapter as the default: e.g. `drawings/library/presentation/library_providers.dart` declares
`drawingLibraryProvider` over `DriftDrawingLibrary` and `figureCatalogProvider` on it, and imports
`opencv_actor_remover.dart`; `audio/voices/presentation/voice_providers.dart` binds the ONNX voice. 24
`presentation/` files with 116 providers import `data/`. So the composition root wires only the ports *between*
modules, while each module wires its own adapters out of sight of the root, and the barrel is interface and wiring in
one file. In Riverpod's idiom a provider is the injection point and a `ProviderScope` override replaces it; the app
already uses that for its cross-module ports (`appOverrides()`, with `test/app/app_overrides_test.dart` checking
that each port resolves).

**Proposed fix (L, after "Themes & design").** Per module, the providers that bind a `data/` adapter keep their name
and type but get a fail-safe or throwing default (the `Unwired…` pattern already in use), and a wiring entry
`<module>_wiring.dart` returns the overrides that bind the adapters (`List<Override> drawingsWiring()`), composed by
`appOverrides()`, by the developer lab and by a test helper. Order: `audio` (4 files, 14 providers), `stories`,
`drawings`, `ai_access`, `themes`; one pull request each. Then a check: a module listed as wired has no `data/` file
in its barrel's compile closure. Risk: tests that relied on the default binding (74 test files build a scope or a
container) need the helper; the order keeps each step small.

**Web player.** Not needed for the stage (M1, M2 and M4 suffice). Needed if a second root ever shows more than the
stage (a library, the editor), and it is what makes the owner's "replace their implementation" true for every
module, not only for the stage's own ports.

### M4 (medium): the stage reaches audio's concrete playback
**Evidence.** `theater/stage/presentation/theater_screen.dart` is the only stage file that takes names from `audio`'s
`presentation/`: `deviceVoiceProvider` and `soundFocusProvider` as defaults when the caller passes no voice, and
`DevicePlayback` (a concrete class over `audioplayers`) when the caller passes clips but no playback. These are
defaults of the stage's constructor, so even a caller that passes its own voice compiles `voice_providers.dart` (33
files, ONNX).

**Proposed fix (S).** The stage declares what it needs as its own port, wired by the composition roots, as it does
for the audience (`showAudienceProvider` in `lib/app/stage_wiring.dart`). This is the web stage plan's `StageSound`
with `stageSoundProvider` (Decision 3): endorsed. The rule it follows, worth stating in the ADR: a module that must
run under more than one composition root declares what it needs from other modules' adapters as its own port; it
reads another module's provider only where every root can serve it.

**Web player.** Required: the web root wires the browser's voices and a silent or web playback through it.

### M5 (medium): no entry offers "just the stage"
**Evidence.** `theater.dart` exports the stage (`TheaterScreen`, `TheaterImages`, `SceneStartView`, the settings
screen) and the performance (`TheaterStoryStage`, `TryOnStageScreen`, `ShowChoice`, `theaterImagesProvider`). The
performance is the app's: it reads `figureCatalogProvider`, `playableStoriesProvider`, `stageSetCatalogProvider`,
`recordingCatalogProvider` and shows `drawings`' and `stories`' widgets. A second root that imports `theater.dart`
takes all of that.

**Proposed fix (S).** A stage entry for composition roots, `theater/theater_stage.dart`, exporting from the five
stage parts only (`TheaterScreen`, `TheaterProbe`, `TheaterImages` with its value types, `TheaterClips`, the stage's
sound port, the style types a caller may pass, `StageDetail`), importable only from outside `lib/features`; modules
keep `theater.dart`. This is the web stage plan's Decision 4: endorsed. Once M3 is done for `drawings` and `stories`,
`theater.dart` would compile for the web as well, but the narrow entry stays the right door for a root that plays
and nothing else.

**Web player.** Required: the web root imports `theater_stage.dart`, the model entries and `resources.dart`.

### M6 (low): providers read across modules fit the idiom; pin that they are ports
**Evidence.** 35 module files read 20 providers of other modules (table above), all along allowed arrows, all but
three typed by a port (two flags and the audience notifier). That is Riverpod's way of injecting a dependency; constructor injection through every screen would be a
style transplanted from another stack (ADR-0023 already rejected callbacks for `StoryStage` for that reason). One
module pins the rule: `test/architecture/gateway_entry_test.dart` (review G4) checks that `ai_access`'s gateway entry
exports only port-typed providers. The other barrels have no such guard.

**Proposed fix (S).** Keep reading other modules' port providers. Generalize the G4 guard: an exported `…Provider` is
typed by a domain type of its module (or a function returning one), never by a `data/` class; notifiers and plain flags
(`currentAudienceProvider`, the focus notifiers, `aiAccountConnectedProvider`) are named exceptions.

**Web player.** None directly; it keeps the ports the web root overrides small and typed.

### M7 (low): widgets shown across modules fit the feature-first layout
**Evidence.** Thirteen module pairs show another module's widget or dialog (list above), all through barrels and
along allowed arrows, none in the stage parts. Screens composed from the owners' widgets are the reuse rule at work
(owner, 2026-12-14). Their cost is the closure: `DrawingFigureChooser` compiles 103 files with OpenCV and ONNX for the
editor.

**Proposed fix.** None beyond M3, which takes the adapters out of those closures.

**Web player.** None; the stage shows no foreign widget.

### M8 (low): the checker cannot express the entry kinds yet
**Evidence.** `check_boundaries.py` knows a module's public entry, a store entry, part entries, part model entries
(checked by layer, not by closure) and part data entries. It also has an unused `wiringEntry` option ("only
composition roots may import"), but as one literal file name, not per module, and for files outside the modules it
allows only the barrel and the store entry, so `lib/app` could not import a wiring or a stage entry. It walks
`show`-aware closures only. A compile-closure walk exists already, in `test/architecture/fdroid_closure_test.dart`
(the F-Droid build's guard).

**Proposed fix (S).** In the checker, with self-test cases: `moduleModelEntry: "{module}_model.dart"` (pure by
compile closure, importable by any module along the allowed arrows); a compile-closure purity rule for `domain/`
files and every model entry (M2); `wiringEntry: "{module}_wiring.dart"` importable only by the composition roots
(`lib/main*.dart`, `lib/app/`), and a list of modules whose barrel closure must hold no `data/` file (M3);
`rootEntries` such as `theater/theater_stage.dart`, importable only from outside `lib/features`. Named exceptions in
`architecture-rules.json` for a pure `data/` file a model entry may export (`decodeStory`, M2), checked by closure.

**Web player.** The checker covers `lib/`; the web package's own imports are covered by the plan's
`stage_closure_guard_test.dart` (Decision 13c), the same compile-closure idea.

### M9 (low): docs drift on entries and ports
**Evidence.**
- `architecture.md` §4 says "One barrel file `<module>.dart` per module is its public API", and §5 "modules use only
  each other's barrel file", while `ai_access_store.dart` is a second entry already and the model and stage entries
  will follow.
- §5 and ADR-0023 claim a domain file's "whole import closure" is pure (M2: by names only).
- `theater.dart`'s own doc comment lists the parts "`performance`, `stage`, `looks` and `effects`" (no `lighting`,
  no `weather`).
- `docs/modules/theater.md` lists `TheaterScreen(… cueStyle: SpeakerCueStyle?, captionStyle: CaptionStyle?,
  effectsLook: EffectsLook?, …)` as public interface, but `theater.dart` exports none of the three style types; only
  tests and `tool/` pass them, through internals.
- ADR-0002 still says "Move modules to pub workspace packages when hard compile-time boundaries are worth the extra
  setup", with no decision either way.

**Proposed fix (S).** With the ADR below: §4 and §5 name the entry kinds and the compile-closure rule; ADR-0023 gets
a note that its rejected alternative is taken up; `theater.dart`'s comment names its six parts; the stage entry
exports the style types; ADR-0002 gets a note pointing to the new ADR's decision on packages.

**Web player.** The style types matter: the web root passes the styles explicitly (no stored settings in a page).

## Recommended target structure
Three entry kinds per module, each with one audience; parts keep their entries as they are.

```
lib/features/<module>/
  <module>_model.dart     model and ports: domain files only, pure by compile closure (Dart core, no Flutter,
                          no plugin, no data/); for other modules' domain and data code and for any composition
                          root. Only where the barrel is not pure (resources.dart is its own model entry).
  <module>.dart           the module's interface for the app: re-exports the model entry, plus the widgets and
                          screens other modules show and the port-typed providers (declarations). Imported by
                          other modules' presentation/ code and by the shell.
  <module>_wiring.dart    binds the module's data/ adapters to its providers (List<Override>); imported only by
                          composition roots (lib/main*.dart, lib/app/, a later web root). After M3.
  <module>_store.dart     ai_access only, unchanged (store builds).
  <part>/<part>.dart, <part>_model.dart, <part>_data.dart   unchanged; model entries pure by compile closure.
lib/features/theater/theater_stage.dart   the stage for composition roots (web stage plan).
lib/app/                  composition root: appOverrides() = the cross-module ports + each module's wiring.
webplayer/webstage/       second composition root (web stage plan): model entries, theater_stage.dart and its own
                          adapters (pictures from a bundle, the browser's voices).
```

```mermaid
flowchart LR
  roots["composition roots: lib/app, webplayer/webstage"]
  pres["another module's presentation code"]
  dom["another module's domain and data code"]
  subgraph mod ["one module"]
    wiring["module_wiring.dart: binds data/ adapters"]
    barrel["module.dart: widgets and port providers"]
    model["module_model.dart: model and ports, pure"]
    data["data/ adapters, private"]
  end
  roots -->|"applies overrides"| wiring
  roots -->|"may use"| barrel
  pres -->|"shows widgets, reads port providers"| barrel
  dom -->|"names types and ports"| model
  wiring -->|"binds"| data
  wiring -->|"overrides"| barrel
  barrel -->|"re-exports"| model
  data -->|"implements"| model
```

**Rules, checked by `check_boundaries.py`:**
1. A `domain/` file and every model entry are pure by compile closure: no `domainForbidden` library and no `data/`
   file of any module (named pure readers excepted).
2. `domain/` and `data/` code reach another module only through its model entry (or a barrel that is pure as a
   whole); `presentation/` code may use the barrel.
3. A wiring entry is imported only by composition roots; a module marked as wired has no `data/` file in its barrel's
   closure.
4. A root entry (`theater_stage.dart`) is imported only from outside `lib/features`.
5. A barrel exports providers typed by its module's ports (M6).

**Why this and not the alternatives.**
- *Split every barrel now, every importer chooses:* the same end, but an incompatible change for every module at
  once. The model entry is additive (the barrel re-exports it), so each module moves when it is touched and `main`
  stays green. The web stage plan rejects the forced split for the same reason.
- *Conditional imports with web stubs at the adapters:* hides the coupling instead of removing it and leaves twins to
  maintain (the plan's revision 1, rejected by the owner's answer 1).
- *Pub workspace packages per module (ADR-0002's open note):* the compiler would enforce the boundaries, but each
  module would need its own asset keys (`packages/<name>/…` for the looks, fonts and voices), its own l10n and drift
  code generation, and CI, F-Droid preparation and the licence check would change. The checker plus the closure
  guards give the same safety for a fraction of the cost. Revisit if a second app grows beyond the stage.
- *Constructor injection everywhere:* a transplant; Riverpod's overrides are the stack's mechanism (§4).
- *Keep `show`-following and add one closure guard per root:* cheapest, but the domain rule would stay untrue and the
  model entries unreliable (M2).

## The web stage plan, revision 2
Revision 2's PR 1 (`refactor/stage-ports`) is the first slice of this target and fits it:
- **Module model entries** `stories_model.dart`, `audio_model.dart`, pure by closure, barrels unchanged (Decision 2):
  rule 1 and 2 of the target, for the two modules the stage needs. Fits.
- **`StageSound`** with `stageSoundProvider`, wired in `lib/app/stage_wiring.dart` (Decision 3): M4's fix. Fits.
- **`theater_stage.dart`** for composition roots (Decision 4): M5's fix, rule 4. Fits.
- **`decodeStory` exported through `stories_model.dart`** (Decision 5): fits ADR-0003 (the formats are serializers of
  the central contract) as a named pure `data/` export, checked by closure (M8).
- **The guards** (Decision 13): the checker's `moduleModelEntry` and the compile-closure guard of the stage entry are
  M8's first two items. Fits.

**Two corrections before it runs:**
1. **Its limit forbids what it must do.** "No change to a `domain/` file" (section "Size of the decoupling") conflicts
   with its own 43 import changes: 15 of the 43 stage files are in `domain/` (`stage` 7, `lighting` 3, `looks` 3,
   `effects` 2). And `decodeStory` is not pure by compile closure today (375 files, OpenCV and drift), because
   `stories/library/domain/story.dart` and `stories/library/data/story_format_reader.dart` import
   `stage_sets/stage_sets.dart` `show StageSetId`; Decision 5's stop condition S1 would fire at T2. The limit should
   read "no change to a `domain/` file beyond its import lines", and PR 1 adds `stories/stage_sets/stage_sets_model.dart`
   (exporting `StageSetId` and the stage set domain types) and points those two files at it.
2. **The model entry's purity must be a compile-closure check**, not the checker's `show`-aware walk, or the new
   entries pass while impure, as `effects_model.dart` does today. Decision 2 already says "`show` on a barrel does not
   narrow a closure"; Decision 13a should say the checker walks the compile closure for model entries.

Otherwise, after PR 1, `theater`'s stage parts satisfy rules 1, 2 and 4 of the target; the follow-up plans below
extend rule 1 and 2 to every module, then rule 3.

## Proposed ADR
**ADR-0041 "Three kinds of module entry, and purity is a compile closure"** (proposed; numbered after the web stage
plan's ADR-0040 "The stage is wired through ports and also runs in a browser", which comes first, in its PR 1).
- **Context:** M1, M2, M3; the web stage's second composition root; ADR-0023's rejected alternative and its
  "revisit" condition; ADR-0002's open note on packages.
- **Decision:** the target structure above (three entry kinds, the five rules), applied module by module, the checker
  enforcing each rule as its modules move; providers stay Riverpod's injection points, declared by type in the barrel,
  bound to adapters in the wiring entry; a module that must run under more than one root declares what it needs as
  its own port (M4); no pub workspace packages for now.
- **Consequences:** the barrels stay the modules' interface for the app (no importer forced to change); domain code is
  pure in fact, so it could run under plain `dart test`; every adapter binding is visible in one place
  (`appOverrides()`); tests apply a wiring helper where they relied on default bindings; ADR-0002's "one barrel per
  module" and ADR-0023's purity paragraph get notes pointing here.
- **Relation to ADR-0040:** not merged. ADR-0040 decides the stage's ports, its entry, the second root and the first
  two model entries; ADR-0041 generalizes the model entries to every module, moves domain purity to the compile
  closure and adds wiring entries. ADR-0040 should name ADR-0023's rejected alternative as taken up for `stories`
  and `audio`; ADR-0041 then extends it. If the owner prefers one ADR, ADR-0040 can carry the module-wide rule and
  the web stage becomes its first application; the follow-up plans stay the same.

## Follow-up plans
Each written by a session on Fable (`plan-feature`), executed on Opus (technical plans), 0 USD, no AI request.
1. **Web stage spike, PR 1** (already planned, revision 2): with the two corrections above. ADR-0040.
2. **`module-model-entries`** (single plan, S–M; after the web stage's PR 1, alongside other work): `drawings_model.dart`
   and `ai_access_model.dart`; the part model entries still missing (`audio` playback, voices, recordings;
   `ai_access` safety, gateway; `drawings` scanning, rendering; `stories` library and stage sets if PR 1 did not
   add them); the remaining root-cause import lines of M2 (of the 54 in 43 files, those PR 1 leaves); the checker's
   compile-closure purity for every `domain/` file and model entry, switched on last (M2, M8); the G4 guard
   generalized (M6); the docs of M9; ADR-0041. Size: about 8 new entry files, import lines in about 35 files, the
   checker about 60 lines with self-tests. Risk low: no behaviour changes, no barrel loses a name.
3. **`wiring-entries`** (single plan, L, five pull requests; after the batch "Themes & design" closes, because that
   batch touches providers and screens in most modules): M3 module by module, `audio`, `stories`, `drawings`,
   `ai_access`, `themes`; `wiringEntry: "{module}_wiring.dart"` and the barrel-closure rule switched on per module
   (M8); a test helper with all modules' wiring. Risk medium (tests that relied on default bindings). Optional for
   the web stage; the owner may also decide to keep the bindings where they are and stop after plan 2.

**Order that keeps `main` green:** entries first (additive), then import lines, then the checker rule that would
fail on the old lines; per module, never all at once. The checker's size marks are untouched.

## In good shape
- The exported providers that serve a capability are ports by type; the store entry and its F-Droid guard show the checker can carry an
  extra entry kind with a closure guard.
- `drawings`' domain is pure in fact (0 of 46), thanks to its part model entries; `resources` is pure as a whole.
- The stage is written against ports and the script model; nothing in its five parts uses `drawings`, `ai_access`
  or `themes`, and no stage part shows another module's widget.
- Cross-module ports are wired in one place with fail-safe defaults and a test that each resolves.

## Checks run
- `python3 scripts/check_boundaries.py`: 0 violations across 8 modules and 34 parts; harness `tool`: 132 imports in
  17 files.
- The import walk described under "Measurements" (compile closure and `show`-aware closure, per entry, per export,
  per domain file, for the stage parts, and the simulated fix), on 559412e6 in the worktree of this review.
- `okf_validate.py docs`: conformant, with the bundle's known warnings.
- No build, no test run, no AI request; the web compile errors themselves are left to the web stage plan's T1.
