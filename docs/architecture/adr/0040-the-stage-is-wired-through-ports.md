---
type: Decision
title: "ADR-0040: The stage is wired through ports and also runs in a browser"
description: "Accepted 2026-12-30 with plan web-stage-spike (revision 3). The theater's five stage parts reach other modules only through pure model entries: `stories_model.dart` (the script model, the Story model with StoryAudience, the stage set model and the storage format's reader decodeStory) and `audio_model.dart` (the voice, playback and sound focus ports), beside the pure `resources.dart`. A module model entry is pure by its compile closure (every import and export, whatever `show` names), checked by `scripts/check_boundaries.py`. What the stage needs from the device to make sound comes through its own port StageSound, which the composition root wires; a stage entry `theater_stage.dart` serves composition roots outside the modules, and the web stage becomes a second composition root. Takes up, for `stories` and `audio`, the per-module pure entry ADR-0023 rejected, because the web compile is the trigger ADR-0023 named. No web version of the app."
tags: [adr, theater, stage, stories, audio, ports, entries, purity, web, composition-root, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-30T20:00:00Z }
---

# ADR-0040: The stage is wired through ports and also runs in a browser
Status: **accepted** 2026-12-30 with plan [web-stage-spike](../../plans/m5-single-web-stage-spike.md), revision 3
(the owner: "1. yes"), and **built** in its first pull request (branch `refactor/stage-ports`). The web stage itself,
the second composition root, is built in the plan's second pull request (branch `spike/web-stage`); its result is below. An
amendment to [ADR-0002](0002-module-layout.md) (one public entry per module) for `stories` and `audio`; it takes up
the alternative [ADR-0023](0023-theater-performs-stories-keep-formats.md) rejected ("a second, pure public entry per
module … revisit if domain code must run under plain `dart test`") for these two modules. Prompted by the
[architecture review of the module entry points](../../evaluations/architecture-review-module-entry-points.md)
(findings M1, M2 and M4; PR #279).

## Context
The owner wants a web demo player that plays stored stories on the real stage in a browser, and set the rule
(2026-12-30): "the stage should access other modules via their external interfaces/ports - if that holds then all we
have to do is replace their implementation in the webplayer. It should otherwise use the app code."

The stage was already written against ports (`TheaterImages`, `VoiceSource`, `AudioPlayback`, `SoundFocus`) and the
script model, but it imported the barrels `stories.dart` and `audio.dart`. A Dart import loads the imported library
and everything it imports, whatever its `show` list names, and the barrels export provider files that bind adapters.
So `theater_screen.dart` compiled 682 files with 158 `data/` files of other modules, and a Flutter web build of a
screen showing `TheaterScreen` failed on `dart:ffi` (OpenCV through `opencv_dart`, drift's native SQLite; plan T1).
`theater_screen.dart` also read three of `audio`'s adapters as defaults (`deviceVoiceProvider`,
`soundFocusProvider`, `DevicePlayback`). The storage format's reader `decodeStory` named only pure things but
compiled 461 files, because the Story model imported `stage_sets/stage_sets.dart show StageSetId`.

The checker's domain purity rule follows `show` lists (ADR-0023), so it passed all of this.

Drivers: the owner's rule; one stage, no fork; a failing check instead of a web build job (owner: no CI job builds
the web until the web stage is on a deployed website); no change to what the app does or to any barrel's names.

## Decision
1. **Module model entries for `stories` and `audio`.** `lib/features/stories/stories_model.dart` exports the script
   model whole, the Story model with `StoryAudience` (through the part model entry `library/library_model.dart`), the
   stage set model (through the new part model entry `stage_sets/stage_sets_model.dart`) and the storage format's
   reader `decodeStory` with its exception (ADR-0003: the formats are serializers of the central contract).
   `lib/features/audio/audio_model.dart` exports the voice, playback and sound focus ports (through the part model
   entries `voices/voices_model.dart` and `playback/playback_model.dart`). `resources.dart` is pure already and is its
   own model entry. The barrels keep every name they export; modules may import either entry.
2. **Purity is the compile closure** for a module model entry: `scripts/check_boundaries.py` (`moduleModelEntry`)
   walks every import, export and part of every file the entry reaches, ignoring `show` and `hide`, and fails on a
   `domainForbidden` library, a `presentation/` file or a `data/` file. The one exception is a reader named in
   `modelEntryReaders` (`stories/library/data/story_storage_codec.dart`) with the format files beside it, which it
   reaches. Other modules and the code outside the modules may import a model entry; the module's own parts and its
   public entry may not. The Story model and the format reader read `StageSetId` from `stage_sets_model.dart`, which
   brought `decodeStory`'s closure from 461 to 46 files. The existing `show`-aware walk for `domain/` files and the
   existing part model entries stay as they are; the module-wide rule is ADR-0041 in the later plan
   `module-model-entries`.
3. **The stage parts import only model entries.** The 43 files of `stage`, `lighting`, `effects`, `looks` and
   `weather` that imported `stories.dart` or `audio.dart` import `stories_model.dart` and `audio_model.dart` (import
   lines only, 15 of them in `domain/`).
4. **The stage's sound port.** `StageSound` with `stageSoundProvider` in
   `theater/stage/presentation/stage_sound.dart`: `VoiceSource Function() voice`, `SoundFocus focus` and
   `StagePlayback Function() playback` (the player for a show's recorded lines and how to release it). Unwired, the
   provider throws a `StateError`. `TheaterScreen` reads it where it read `audio`'s three defaults; its constructor is
   unchanged. The app wires it in `lib/app/stage_wiring.dart` (`stageSoundOverrides()`, part of `stageOverrides()`
   and so of `appOverrides()`) from `audio`'s voice of a show, its sound focus and its device player; the developer
   story player and the tests that build a stage themselves use `stageSoundOverrides()` alone
   (`test/support/stage_sound.dart`).
5. **The stage entry.** `lib/features/theater/theater_stage.dart` exports the stage alone for a composition root:
   `TheaterScreen`, `TheaterProbe`, `TheaterImages` and its value types, `TheaterClips`, `StageSound`,
   `stageSoundProvider`, `ShowAudience`, the styles a caller may pass and `StageDetail`, from the five stage parts,
   never `performance`. Only code outside `lib/features` may import it (`rootEntries` in `architecture-rules.json`);
   modules keep using `theater.dart`, which also exports the sound port. `test/architecture/stage_closure_guard_test.dart`
   checks its compile closure: of another module only what its model entry compiles, of `data/` only the named reader,
   no `performance`, none of `dart:io`, `dart:ffi`, `dart:isolate`, `dart:html`, and only the packages `flutter`,
   `flame`, `flutter_riverpod`, `material_ui`, `shared_preferences`, `intl`, `collection`, `meta`. Measured: 182
   files.
6. **Two composition roots, one stage.** The app (`lib/main.dart`, `lib/main_fdroid.dart`, `lib/app`) and, with the
   plan's second pull request, the web stage in `webplayer/webstage` (its own package), which fills the stage's ports
   with its own implementations (pictures from a bundle, the operating system's voices through the browser) and owns
   no business rule. The app never imports it. **No web version of the app**: no scan, library, writer, editor or
   settings in the browser.

## Alternatives
- *Conditional imports with stubs at the adapters* (the plan's revision 1): hides the coupling instead of removing
  it and leaves dead twins to maintain. Rejected by the owner's rule.
- *Splitting every barrel into two files every importer must choose between:* an incompatible change for all modules.
  Rejected; the model entry is added beside the barrel.
- *Required constructor parameters for the sound on `TheaterScreen`:* every caller, the editor included, would carry
  audio wiring. Rejected for the provider a root fills, the pattern of `showAudienceProvider`.
- *A model entry for every module now, and wiring entries:* the review's full target; left to the plans
  `module-model-entries` (ADR-0041) and `wiring-entries`, which the owner approved as follow-ups.

## Result (2026-12-30, the second pull request)
The web stage (`webplayer/webstage`) is built: a Flutter package of its own whose `main.dart` wires the stage's
ports for a browser (`FetchedBundleImages`, `BrowserVoice` over `speechSynthesis` with local voices only, a silent
`AudioPlayback`) and imports the app only through `theater_stage.dart`, the model entries and the generated strings
(guard part (c) in `test/architecture/stage_closure_guard_test.dart`). Nothing in `lib/` changed for it. The real
stage plays the stored stories in headless Chrome at 60 Hz (mean frame interval 16.7 to 17.1 ms on three stories,
first frame 0.33 to 0.55 s locally), from its own origin only; the default build is dart2js with CanvasKit, and
`--wasm` works but makes the site too big for an artifact. Numbers, voices and what does not work on the web:
[evaluation](../../evaluations/web-stage.md).

## Consequences
- The level-1 building block view keeps its blocks and arrows: `theater` still depends on `stories`, `audio` and
  `resources`, now through their model entries. No module is added and no data changes owner.
- A web build of a screen that shows `TheaterScreen` through `theater_stage.dart` compiles (dart2js and `--wasm`,
  plan T3); before, it failed on `dart:ffi`.
- A stage built without the app's wiring fails loudly (`StateError`); tests that build a stage themselves add
  `stageSoundOverrides()`.
- `stories.dart` and `audio.dart` don't re-export their model entries yet, so a file may import both; the later
  plan `module-model-entries` makes the barrels re-export them and moves the part model entries to compile-closure
  purity.
