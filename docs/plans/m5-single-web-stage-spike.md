---
type: Plan
title: "M5 · Single plan · Web stage (spike)"
description: "A 0 USD spike off the critical path (owner, 2026-12-29: 'can you build a webbased demo player that can play these stories? ... it can be checked into the repo as webplayer/webstage'): does a Flutter web build play a stored story on the real stage (lights, weather, looks, captions, figure motion) entirely in the browser? Revision 3 (ports first after the owner's answers of 2026-12-30, corrected by the architecture review of the module entry points). The stage reaches other modules only through pure model entries and its own ports (sound, images), the adapters are wired in the composition roots, and the web player in webplayer/webstage is a second composition root that supplies its own implementations (pictures from a bundle, the operating system's voices through the browser). A player page with a searchable story list that opens a story from the address, and a play button per story on the owner's ratings page; real drawings selectable in local runs only, never committed or published. Result docs/evaluations/web-stage.md and ADR-0040."
tags: [plan, spike, web, theater, stage, ports, flutter-web, canvaskit, speech, demo, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T18:00:00Z }
contract_version: 3
plan_id: web-stage-spike
milestone: M5
batch: single
revision: 3
mode: detailed
baseline: 559412e6
approval: 'approved by the owner 2026-12-30 ("1. yes"), revision 3 with both defaults'
---
# M5 · Single plan · Web stage (spike)

Ticket: none. `TASKS.md`, M5, the line "Web stage (spike)". Inputs, the owner:
- 2026-12-29: "can you build a webbased demo player that can play these stories? or can flutter do that? I feel like
  some of the stories might be good if you have half decent stage play for them."
- 2026-12-29: "yes have Fable write the web demo player spike now. it can be checked into the repo as
  webplayer/webstage. if it runs in the browser entirely maybe we can even put it on the web pages with the 6 best
  demo stories later".
- 2026-12-30, on revision 1's five questions:
  1. "the stage should access other modules via their external interfaces/ports - if that holds then all we have to
     do is replace their implementation in the webplayer. It should otherwise use the app code. The stubs can also be
     maintained in the app code but not used. We want to have a solid decoupled easily maintainable structure."
  2. "I want my ratings page with a play button per story that opens the play page (new tab?). The player page itself
     can just have a player with a searcheable dropdown for stories, for the local runs our real drawings do not „need
     to be protected". They can also be selected."
  3. "Not necessary, if we add it to the website and the website is deployed then this can come"
  4. "Ok, can the browser call on the os voices, they might be good?"
  5. "What report?" (the spike's evaluation page `docs/evaluations/web-stage.md`; the coordinator explains it).

Mode **detailed**: a new root folder with its own package, new public entries of three modules, a new port of the
stage and a rule in the boundary check.

**Approval:** approved by the owner on 2026-12-30, revision 3 with both defaults ("1. yes"; the play button opens the
player in a layer over the ratings page with a "new tab" link inside, and the published player stays blind: "Story A"
to "Story E", no writer names in the published files). The same day the owner approved the review's follow-ups 1 (this
plan's PR 1) and 2 (the single plan `module-model-entries`), with follow-up 3 (`wiring-entries`) decided after "Themes &
design" ("2. Yes"). Revision 2 carried the owner's answers; revision 3 applies the two corrections of the architecture
review of the module entry points (`docs/evaluations/architecture-review-module-entry-points.md`, PR #279).

**When and where:** a single plan alongside, **off the critical path**, before the beta. 0 USD, no AI requests, no
emulators or devices. Its own worktree `../kritzel-theater-web-stage`, removed after the last PR merges. **Executed
on Opus** (a technical plan); any question about a page's look or about stage direction goes to a Fable subagent,
its answer recorded in the execution notes.

**Two pull requests, one plan** (the decoupling is not split into a plan of its own: it is mechanical and measured,
see "Size of the decoupling"):
1. `refactor/stage-ports`: the stage decoupled, the guard, ADR-0040. Useful by itself, also if the web stage fails.
2. `spike/web-stage`, from `main` after PR 1 merged: the web package, the bundle builder, the pages, the evaluation.

## Outcome and scope
- **Outcome 1, a decoupled stage** (PR 1): the theater's stage parts (`stage`, `lighting`, `effects`, `looks`,
  `weather`) import other modules only through pure model entries; what the stage needs from the device comes
  through its own ports, wired by the composition root. Nothing the app does changes.
- **Outcome 2, the player** (PR 2): `python3 scripts/build_web_stage.py` builds `webplayer/webstage` into a static
  folder with two pages:
  - **the player page:** one stage and a searchable list of all stories, grouped by input; it opens the story named
    in the address (`#story-<id>`);
  - **the ratings page:** the owner's page "Five writers: clean inputs" with a play button per story, which opens
    the player on that story without saying who wrote it.
- **Outcome 3, the answers** in `docs/evaluations/web-stage.md` (type Evaluation):
  - does a stored story play on the real stage in the browser, and what differs from a device: one line each for
    figure motion, captions and speaker cues, lights and shadows, weather, scene looks, the three fragment shaders
    (`shaders/stage_grade.frag`, `stage_transition.frag`, `filter_probe.frag`), transitions, travel, mouths;
  - what kept the web build from compiling before PR 1, and what the decoupling cost;
  - the voices each browser offers on this Mac (Decision 7) and the desk check of the own ONNX voices;
  - load size, time to first frame and frame times of three stories in Chrome and Safari (Decision 10);
  - **"What does not work on the web"**, a plain list;
  - the artifact: loads or not, the play button, sound (filled in after the coordinator's publish);
  - what the public website would need later (Decision 12) and a recommendation: keep and extend, keep as a
    developer tool, or drop in favour of screen recordings;
  - up to six small screenshots of the web stage, made-up drawings only, in `docs/evaluations/web-stage/`.
- **Acceptance:**
  1. PR 1: every gate of the app green (`flutter analyze`, `flutter test`, the boundary check with its self-test,
     SPDX, licences, the Android device jobs); `test/architecture/stage_closure_guard_test.dart` passes.
  2. PR 2: `flutter build web` of `webplayer/webstage` succeeds with no change to `lib/` beyond PR 1.
  3. In Chrome and in Safari on this Mac, served from a sub-path of the local server: the player lists every bundled
     story, the search narrows the list, `#story-<id>` opens that story, and at least three stories (Decision 10)
     play from the first scene to the end with figures, captions, the scene's look, weather, lights and a voice. A
     part that fails is listed under "What does not work"; a stage that does not draw at all is a finding (S2).
  4. A play button on the ratings page opens the player on that story; neither the button, the address nor the
     player names the writer in the published build.
  5. The published site's resource list (Decision 10) holds only its own origin: no CDN, no font download, no
     network voice. The publish build contains nothing from a real drawing, and the test of Decision 9 proves the
     builder refuses one.
  6. The numbers are in the evaluation with the commands that reproduce them.
  7. `build/web_stage/publish/site/` and `build/web_stage/publish/publish.json` are handed to the coordinator (T8).
- **Non-goals:**
  - no web version of the app: no scan, library, writer, editor, settings or saving;
  - no forked or simplified stage, no second renderer, no stubs of native adapters;
  - nothing on the public website, no deploy, **no CI job that builds the web** (owner, answer 3: it comes when the
    web stage is on a deployed website);
  - no story, sprite, plate or built file in git (Decision 9);
  - creating or publishing the artifact: the coordinator's.

## Repository and architecture
What the code says (baseline `559412e6`, Flutter 3.50.2, no `web/` folder anywhere), from a static import walk:
- **Why a web build cannot compile today.** `theater_screen.dart` imports the barrels `stories.dart` and
  `audio.dart`. A Dart import takes a barrel's whole closure, whatever names are used, and the barrels export the
  provider files. So the closure is 672 files and reaches 19 adapter files the web cannot compile:
  `package:opencv_dart` (15), `package:flutter_onnxruntime` (2), `package:drift/native.dart` (3), `dart:ffi` (1 of
  them), all in `data/`, through 14 provider files. T1 confirms this with one real build before anything changes.
- **What the stage really uses from other modules** (the five stage parts, 117 files, 43 of them import a barrel):

  | From | Names used | Where they are defined | Files |
  | --- | --- | --- | --- |
  | `stories` | 99 | all in `domain/`: the part `script` (98) and `library/domain/story_audience.dart` (`StoryAudience`) | 43 |
  | `audio` | 10 | `domain/`: `VoiceSource`, `SpokenLine` and its speakers, `AudioPlayback`, `Clip`, `SoundFocus`, `SoundClaim`, `SoundUse` | 3 |
  | `audio` | 3 | `presentation/`: `deviceVoiceProvider`, `soundFocusProvider`, `DevicePlayback`, **all in `theater_screen.dart`**, as defaults when the caller passes none | 1 |
  | `resources` | 2 | `domain/` (the barrel `resources.dart` is pure) | 4 |
  | `drawings`, `themes`, `ai_access` | 0 | | 0 |

  So the stage is already written against ports (`TheaterImages`, `VoiceSource`, `AudioPlayback`, `SoundFocus`) and
  the script model. Only its import lines and three defaults tie it to the adapters.
- The stage parts import no `dart:io`, `dart:ffi` or `dart:isolate`; their packages are `flutter`, `flame`,
  `flutter_riverpod`, `material_ui` and `shared_preferences` (`stage/data/stage_preferences.dart`); from `lib/core`
  they use `l10n/app_localizations.dart`, `crayon.dart` and `widgets/tile_label.dart`.
- `theater.dart` also exports the part `performance`, which loads a show from the family's library through
  `figureCatalogProvider`, `stageSetCatalogProvider`, `recordingCatalogProvider` and other modules' widgets. That
  part belongs to the app, not to the web player.
- Precedents: the shell already wires a stage port, `showAudienceProvider`, in `lib/app/stage_wiring.dart`
  (`stageOverrides()`, part of `appOverrides()`); part model entries `<part>/<part>_model.dart` exist and are checked
  by `scripts/check_boundaries.py` (`partModelEntry`; ADR-0023); `stories/script/script.dart` exports `domain/` only.
- 15 of the 43 barrel-importing stage files are `domain/` files (`stage` 7, `lighting` 3, `looks` 3, `effects` 2).
- `decodeStory` (`stories/library/data/story_storage_codec.dart` with its `story_format_*` files) names only pure
  things, but **compiles 375 files today, OpenCV and drift among them** (the review's measurement): 
  `stories/library/domain/story.dart` and `stories/library/data/story_format_reader.dart` import
  `stage_sets/stage_sets.dart show StageSetId`, and a `show` does not narrow what is compiled. It is not exported by
  any entry today.
- The checker's purity walk follows `show` lists, so it passes entries that are impure as compiled: the part model
  entries `theater/effects/effects_model.dart` and `lighting_model.dart` are such cases today (the review, M2).
- `TheaterScreen(...)` is built in 2 files of `performance`, 1 of `lib/app`, 2 of `tool/`, 9 test files under
  `test/` and 9 under `integration_test/` (those start the app through `appOverrides()`).
- The ratings page: generator `test/eval/story_quality/pairs_page.dart` (the five-way page: per input a section
  `data-n`, the stories at the letters A to E, picks kept in `localStorage`), its key
  `../kritzel-theater-evaldata/claude-judges-2026-12-29/five-inputs.key.json` (letter → `writers-X.sN~<input>`).
- Inputs: the clean-inputs runs in `../kritzel-theater-evaldata/` (not in git): `claude-judges-2026-12-29/runs/` and
  `claude-direct-2026-12-29/runs/`. A run file holds the story in the storage format (version 6), its `input` (a
  made-up drawing's name), figures as `night-camp-with-moon/7`, backdrops as stage set screens
  `night-camp-with-moon/s1`. The made-up drawings are committed in `test/fixtures/drawings/photos/` (17). The same
  evaldata folder holds stories from **real** drawings (`story-quality/real`, `test-pack/real-archive`, `samples*`).
- The artifact host (its guide, read while planning): a multi-file artifact may load its own files by relative path;
  scripts must be inline, its own files or a few named CDNs; requests to other hosts are blocked; **only a plain
  `#name` (letters, digits, hyphens) passes into the page's address, no query string and no `#key=value`**;
  `window.open` fails for most viewers; service workers are refused; `localStorage` may throw; audio only after a
  click. Whether WebAssembly compiles under its policy and whether `speechSynthesis` speaks in its frame is not
  stated: T8 finds out.

The slice after both PRs (new green, changed yellow). Read it left to right: two composition roots, one stage.

```mermaid
flowchart LR
  subgraph approot ["App: lib/main.dart, lib/app"]
    wiring["stage_wiring.dart (changed: wires stageSoundProvider)"]
    perf["theater/performance (unchanged)"]
  end
  subgraph webroot ["Web: webplayer/webstage (new package)"]
    wmain["main, player page (new)"]
    wimg["FetchedBundleImages implements TheaterImages (new)"]
    wvoice["BrowserVoice implements VoiceSource (new)"]
  end
  subgraph stage ["theater: stage, lighting, effects, looks, weather"]
    entry["theater_stage.dart (new entry)"]
    screen["TheaterScreen (changed: sound through its port)"]
    port["StageSound, stageSoundProvider (new port)"]
  end
  smodel["stories_model.dart (new: script model, StoryAudience, decodeStory)"]
  amodel["audio_model.dart (new: VoiceSource, AudioPlayback, SoundFocus)"]
  adapters["audio, drawings, stories adapters: OpenCV, ONNX, drift (unchanged)"]
  bundle[("bundle built on the host, never committed")]
  wiring --> port
  wiring --> adapters
  perf --> entry
  perf --> adapters
  wmain --> entry
  wmain --> smodel
  wimg --> entry
  wvoice --> amodel
  wmain --> port
  entry --> screen
  screen --> port
  screen --> smodel
  screen --> amodel
  bundle -->|"HTTP, same origin"| wimg
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
  class wmain,wimg,wvoice,entry,port,smodel,amodel,bundle new
  class wiring,screen changed
```

The level-1 building block view (`docs/architecture/architecture.md`, §5) keeps its blocks and arrows: `theater`
still depends on `stories`, `audio` and `resources`, now through their model entries; no module is added.

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Where it lives | `webplayer/webstage/` at the repository root, its **own Flutter package** `kritzel_web_stage` depending on `kritzel_theater` by path. A **second composition root**: it wires the stage's ports and owns no business rule. The app never imports it | The owner's folder; the app's `pubspec.yaml`, lockfile, licence check and F-Droid build stay untouched and the root does not become a web project. Fallback if the package cannot load the looks, shaders or fonts under the app's asset keys: the same sources built as the root package with the `web/` scaffold copied in by the build script; recorded in the notes and the ADR | owner 2026-12-29, isaqb |
| 2 | Ports first | The stage parts import other modules **only through a module's model entry**: `lib/features/stories/stories_model.dart`, `lib/features/audio/audio_model.dart` (new) and `resources.dart` (pure already). A model entry exports only files whose whole import closure is pure Dart (the `domainForbidden` rule): `domain/` files, through part model entries or domain-only part entries (new `stories/library/library_model.dart`, `stories/stage_sets/stage_sets_model.dart`, `audio/<part>/<part>_model.dart` as needed; `show` on a barrel does not narrow a closure, so never through a part's widget entry). The barrels keep exporting every name they export today | The owner's answer 1. Rejected: conditional imports with stubs at the adapters (revision 1: it hides the coupling instead of removing it, and leaves dead twins to maintain); splitting each barrel into two files that every importer must choose between (an incompatible change for all modules) | owner 2026-12-30, isaqb |
| 3 | The stage's sound port | `StageSound` with `stageSoundProvider` in `theater/stage/presentation/stage_sound.dart`: `VoiceSource Function() voice`, `SoundFocus focus`, `AudioPlayback Function() playback` (with what `TheaterScreen` needs to release the player it made). The provider throws `StateError` when not wired. `TheaterScreen` reads it where it reads `deviceVoiceProvider`, `soundFocusProvider` and `DevicePlayback` today; its constructor and its `voice`/`playback` parameters stay as they are. Wired in `lib/app/stage_wiring.dart` (`stageOverrides()`) from `audio`'s providers, in the developer player (`tool/story_player_main.dart`), in a shared test helper, and in the web root | Same pattern as `showAudienceProvider`; Riverpod's own mechanism for a port a root fills. Rejected: required constructor parameters (every caller, the editor included, would carry audio wiring) | isaqb |
| 4 | The stage's public entry | `lib/features/theater/theater_stage.dart`: the stage for a composition root (`TheaterScreen`, `TheaterProbe`, `TheaterImages` and its value types, `TheaterClips`, `StageSound`, `stageSoundProvider`, the styles a caller may pass, `StageDetail`), exported from the five stage parts only. `theater.dart` keeps all its exports (it may re-export this file). Only code outside `lib/features` may import `theater_stage.dart`; modules keep using `theater.dart` | The web root must not pull in `performance`. One more named entry, checked, instead of a deep import | isaqb |
| 5 | Reading a story | `stories_model.dart` also exports `decodeStory`: the storage format's reader is the public way to turn a stored story into the model (ADR-0003: the formats are serializers of the central contract). To make it pure as compiled, PR 1 adds the part model entry `stories/stage_sets/stage_sets_model.dart` (`StageSetId` and the stage set domain types) and points `library/domain/story.dart` and `library/data/story_format_reader.dart` at it instead of `stage_sets.dart` (import lines only). The checker accepts the export because the rule is purity of the compile closure, and names this one `data/` file in `architecture-rules.json`. The web root decodes, runs `validateScript`, and plays only a `ValidScript`. The later `sharing` part may take the reading over | The web player must use the app's reader, not a copy. If the codec's compile closure is still not pure after those two import changes: stop (S1) | isaqb |
| 6 | Where the web implementations live | In the web package: `FetchedBundleImages implements TheaterImages`, `BrowserVoice implements VoiceSource`, a silent `AudioPlayback` and a simple `SoundFocus` (or `audio`'s own pure one if the model entry offers it). Not in `lib/` | The owner allows them in the app code "but not used"; in the web root they need no dead code in the app and no `package:web` dependency there. A second root's adapters belong to that root | owner 2026-12-30, isaqb |
| 7 | Voices: the operating system's | Yes: the browser's `speechSynthesis.getVoices()` lists the operating system's installed voices (macOS and iOS: the system voices with the downloaded "Enhanced" and "Premium" ones; Windows: its own) with `localService == true`. They speak on the computer, no text leaves it. `BrowserVoice` (through `package:web`, already in the lockfile, BSD-3-Clause) uses **only** those; network voices (Chrome's "Google …", `localService == false`) are never offered. Per language it prefers Premium, then Enhanced, then the default; the page has a voice picker and a sound switch; no local voice for the language: captions only at the runner's reading pace. Pitch and speed come from the line. The evaluation lists the voices Chrome and Safari offer on this Mac, notes how they compare with the app's own voices (the owner listens), and notes that Siri's voices are not offered to web pages. The own ONNX voices: a desk check only (does `flutter_onnxruntime`'s web side load, what would two models of about 60 MB cost), no build | The owner's answer 4; the privacy rule "speech on the device" | owner 2026-12-30 |
| 8 | The two pages | **Player** (`player/index.html`, the Flutter build): a stage, a searchable list grouped by input, a play button (sound needs a click inside the page), the voice picker. It opens the story in `location.hash`, written as a plain name `#story-<id>` (letters, digits, hyphens: the only form the artifact host passes), and follows `hashchange`. **Ratings page** (`index.html`): `pairs_page.dart`'s five-way page gets an optional play button per story (`data-play="<id>"`); a click opens the player **in a layer over the page** (an `<iframe src="player/index.html#story-<id>">` of the artifact's own file, with a close button), so the picks and the scroll place stay; the layer also shows a plain link "open in its own tab" (`target="_blank"`), which works locally and on a host that allows it. **Blind:** in the published build a story's id is `<input>-<letter>` in lower case, as on the ratings page; the published index holds no writer name, and the player shows "Story A" to "Story E". The local build may show the writers (`--writers`) | The owner's answer 2. A new tab cannot be relied on in the artifact's frame (`window.open` fails for most viewers), so the layer is the default and the tab link the extra. One multi-file artifact, because a link between two artifacts cannot carry the story | owner 2026-12-30, the artifact guide |
| 9 | Two builds, one hard line | `scripts/build_web_stage.py --publish` → `build/web_stage/publish/`: **made-up drawings only**. The bundle builder takes a story only if its run file is named in `five-inputs.key.json`, its `input` is a folder of `test/fixtures/drawings/photos/`, it is valid, decodes and validates, and every figure and screen resolves to that drawing; anything else makes the build fail. `publish.json` is written only there. `--local` → `build/web_stage/local/`: the same plus, when `KRITZEL_REAL_DRAWINGS` names the owner's local folder, the stories from real drawings found in evaldata (`story-quality/real`, `test-pack/real-archive`, `samples*`), as far as their pictures resolve, listed under their own heading; for `localhost` on the owner's Mac only. **Nothing from evaldata, nothing from a real drawing and no built file is committed**; nothing from a real drawing is published or put on the website. A test (`test/eval/web_stage/publish_refusal_test.dart`, in `flutter test`) gives the builder a story on a drawing outside the made-up set in publish mode and expects the refusal; the build script checks the publish index once more against the made-up names | The owner's answer 2 ("for the local runs our real drawings do not need to be protected") and the hard rule on real drawings | owner 2026-12-30, hard rules |
| 10 | Measuring | The player measures itself when the address is `#bench-<id>`: time to first frame, frame intervals over the whole story (mean, 90th and 99th percentile, share over 33 ms), the page's resource list (URLs and transferred bytes). It posts the result to `scripts/serve_web_stage.py` (a local static server with one `POST /result`, writing `build/web_stage/results/*.json`). Three stories: the lightest, a middle one, the heaviest by lights, weather and figures; each twice, in Chrome and Safari (`open -a`). The default build (dart2js with CanvasKit) is measured; `--wasm` once, time-boxed to an hour | No browser automation to install | judgement |
| 11 | Fit for an artifact | `flutter build web --release --no-web-resources-cdn --pwa-strategy=none`, output under `player/`; the base address made relative; a bundled default font (no Roboto or fallback font download); no `localStorage` needed (styles passed to `TheaterScreen` explicitly); data as one pack per drawing; the app package's own assets pruned from the output (`assets/packages/kritzel_theater/`); the whole site **under 200 files, each under 32 MiB, under 60 MiB in all**; `index.html` carries the `<meta name="claude:search">` line the host asks for | The publish tool's limits (256 files, 32 MiB a file, 64 MiB a call) and the host's rules | the artifact guide |
| 12 | The door to the website | Kept open, not built. The evaluation lists what `website/` would have to allow (scripts and WebAssembly, a Content-Security-Policy with `script-src 'self' 'wasm-unsafe-eval'`, budgets in `scripts/check_website.py`, a build step in `scripts/build_website.py` and `pages.yml`, **and then the CI job that builds the web stage**), with the six best demo stories from story-quality plan 11's T0 stories only | owner: "maybe ... later"; answer 3 | owner |
| 13 | The guards | (a) `scripts/check_boundaries.py` and `architecture-rules.json`: a module model entry (`moduleModelEntry: "{module}_model.dart"`, importable by other modules instead of the barrel), **pure by its compile closure**: the checker walks every import and export of whole files from the entry, ignoring `show` and `hide`, and fails on any `domainForbidden` library or any `presentation/` file (and any `data/` file but the named reader). The existing `show`-aware walk and the existing part model entries stay as they are in this plan (the later plan `module-model-entries` moves them); and the stage entry (importable only from outside `lib/features`), each with self-test cases. (b) `test/architecture/stage_closure_guard_test.dart`: the import closure of `theater_stage.dart` holds no file of another module outside its model entry's closure, no `data/` of another module but the one named reader, none of `dart:io`, `dart:ffi`, `dart:isolate`, `dart:html`, and only the packages `flutter`, `flame`, `flutter_riverpod`, `material_ui`, `shared_preferences`, `intl`, `collection`, `meta`. (c) In PR 2, the same test: files under `webplayer/webstage/lib/` import the app only through `theater_stage.dart`, the model entries, `resources.dart` and `core/l10n` | A failing check instead of a web build job | isaqb, answer 3 |
| 14 | ADR | **ADR-0040 "The stage is wired through ports and also runs in a browser"**, in PR 1: the model entries of `stories` and `audio` (an amendment to ADR-0002; it says plainly that it takes up, for these two modules, the alternative ADR-0023 rejected, a pure model entry per module, because the web compile is the trigger ADR-0023 named), purity as the compile closure for them, the stage's sound port, the stage entry, the two composition roots, the guards, no web version of the app. PR 2 adds the measured result. The module-wide rule (every module's model entry, domain purity by compile closure, wiring entries) is **ADR-0041 in the later plan `module-model-entries`**, not here | A rule later plans must follow; the review's ADR advice | isaqb, review PR #279 |
| 15 | Budget and disk | 0 USD. Before every build and test run `df -g .`: below 10.5 GB free, clean this worktree's `build/` first; still below: stop (S4). The OpenCV host build may be cloned from the main checkout (`cp -c -R ../kritzel-theater/.dart_tool/hooks_runner .dart_tool/`, an APFS clone) | 14 GB free while planning | coordinator |

### Size of the decoupling (PR 1), stated plainly
- 43 stage files change **one or two import lines** each (barrel → model entry), nothing else; 15 of them are
  `domain/` files. Two files of `stories` (`library/domain/story.dart`, `library/data/story_format_reader.dart`)
  change one import line each (Decision 5).
- New files: `stories_model.dart`, `audio_model.dart`, `stories/library/library_model.dart`,
  `stories/stage_sets/stage_sets_model.dart`, up to four part model entries in `audio`, `theater_stage.dart`,
  `stage/presentation/stage_sound.dart`.
- Changed code: `theater_screen.dart` (three reads), `lib/app/stage_wiring.dart`, `tool/story_player_main.dart`,
  `theater.dart` (re-export), a test helper and the tests that build a `TheaterScreen` without sound (up to 9 files
  under `test/`), `scripts/check_boundaries.py`, `architecture-rules.json`.
- **Limit:** at most 60 files in `lib/` with import-only changes and 10 with other changes. No change to a
  `domain/` file beyond its import lines, to what a barrel exports, to `TheaterScreen`'s constructor or to anything in `performance`,
  `drawings` or the editor. Beyond that: S1.

### Stop conditions
- **S1** The decoupling needs more than the limit above, a new module, moved data ownership, a new dependency
  between modules, or an incompatible change to a public interface (a barrel losing a name, `TheaterScreen`'s
  constructor, a port's shape); or a stage file turns out to need a name that is not pure; or a model entry cannot be made pure by its compile
  closure with import-line changes alone. Report the list; push
  nothing partial.
- **S2** The stage compiles but cannot be made to draw without changing stage code beyond PR 1. Record what fails;
  deliver the evaluation with screen recordings from the simulator's story player as the recommendation.
- **S3** A new dependency outside the licence allowlist, or a package not already in the root lockfile other than
  `web` and `flutter_web_plugins`.
- **S4** Disk below 10 GB free after cleaning.
- **S5** Anything that would send story text, pictures or a request to another server, or that would put anything
  from a real drawing into git or into `build/web_stage/publish/`.

## Tasks
Each task ends with a line in "Execution notes" and a commit (Conventional Commits; scope `theater`, `stories`,
`audio` or `app` for PR 1, `webstage` for the new folder, `docs` for docs; no `Co-Authored-By`, no `Claude-Session`).

### PR 1 — branch `refactor/stage-ports`
**T1 — Prove the blocker and the cut** (no change to `lib/`)
- In a scratch folder outside the repository: a minimal Flutter web app with a path dependency on the app that shows
  a `TheaterScreen`; `flutter build web`, dart2js and once `--wasm`. Record every error (library, file) in the notes.
  Note whether the OpenCV build hook runs for a web build.
- Rerun the static walk (names used per stage file, defining file) and compare with the table above.
- Check: the notes hold the error list and a per-file list of the imports to change. A name that is not pure: S1.

**T2 — Model entries and the checker**
- `stories_model.dart`, `audio_model.dart` and the part model entries they need, `stage_sets_model.dart` among them;
  the two import lines of Decision 5; `decodeStory` exported.
- `scripts/check_boundaries.py`, `architecture-rules.json` (Decision 13a) with self-test cases: a model entry with an
  impure export fails; **a model entry whose export is pure by its `show` list but impure as compiled fails**; a
  module importing another module's model entry passes; a module importing `theater_stage.dart` fails. The checker
  change lands after the entries it checks, so every commit stays green.
- Check: `python3 scripts/check_boundaries.py` and its self-test; the compile closure of `stories_model.dart` and
  `audio_model.dart` listed in the notes (file count, no `data/` but the reader, no plugin).

**T3 — The stage on ports**
- The 43 import changes; `stage_sound.dart`, `theater_screen.dart`, `theater_stage.dart`, `theater.dart`;
  `lib/app/stage_wiring.dart`; `tool/story_player_main.dart`; the test helper and the tests.
- `test/architecture/stage_closure_guard_test.dart` (Decision 13b).
- Check, repository root: `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`,
  `flutter analyze`, `flutter test`, the boundary check, `python3 scripts/check_spdx.py`; the scratch app of T1 now
  builds for the web.
- Stop: S1.

**T4 — ADR, docs, deliver PR 1**
- `docs/architecture/adr/0040-the-stage-is-wired-through-ports.md` and the ADR index; `docs/architecture/architecture.md`
  (§5: the model entries and the stage entry in the module table, §8 or §9 as the document places such rules);
  `docs/modules/theater.md`, `stories.md`, `audio.md` (the new entries; the theater's level-2 diagram if the stage
  port shows there); `CLAUDE.md` ("Project specifics": the model entries, the stage entry, the stage's sound port).
  `document-with-okf` as the impact check; the OKF validator.
- Push, PR (`pr-summary`), `/code-review` at medium effort with confirmed findings fixed, CI green (the Android
  device jobs run), merge with a merge commit, delete the branch, pull `main`.

### PR 2 — branch `spike/web-stage`, from `main` after PR 1
**T5 — The package and the bundle**
- `webplayer/webstage/`: `pubspec.yaml` (path dependency; assets, shaders and fonts under the app's keys, copied in
  by the build script and git-ignored), `web/index.html`, `lib/` with SPDX headers, `analysis_options.yaml`; the root
  `analysis_options.yaml` excludes `webplayer/**`.
- `test/eval/web_stage/web_stage_bundle_test.dart` (opt-in: `KRITZEL_WEB_STAGE_BUNDLE=publish|local`,
  `KRITZEL_EVALDATA`, `KRITZEL_REAL_DRAWINGS`; a dry run on a committed test story and the refusal test of Decision 9
  run in `flutter test`). It builds the drawings' libraries the way the clean-inputs harness does
  (`test/eval/story_quality/clean_inputs.dart`, `test/eval/story_inputs.dart`, `SampleLibraries` in
  `tool/sample_stories/sample_build.dart`) and asks the app's own `TheaterImages`
  (`theater/performance/presentation/stage_theater_images.dart`) for everything each story's stage will ask
  (`figure`, `drawing`, `palette`, `lights`, `clouds`, `picture`, `setting`); it writes the answers as one pack per
  drawing and an `index.json` (per story: id, input, letter, title, language, audience; the writer only in the local
  build with `--writers`).
- **Read the inputs first** (owner rule): the 24 inputs' casts, names, languages, audiences and wishes; the table of
  what is bundled and what was refused, with the reason, goes into the evaluation's draft.
- Check: the dry run and the refusal test in `flutter test`; a publish and a local bundle built.

**T6 — The player and the ratings page**
- `webplayer/webstage/lib/`: the web root (`ProviderScope` with `stageSoundProvider`), `FetchedBundleImages`,
  `BrowserVoice` (Decision 7), the player page (Decision 8), the bench mode (Decision 10). Strings: a developer page
  in plain English, the stage's own texts through `AppLocalizations`.
- `test/eval/story_quality/pairs_page.dart`: the optional play button and the layer (Decision 8), with its tests in
  `pairs_page_test.dart`; the page without the option is byte-for-byte what it is today.
- `scripts/build_web_stage.py` (`--publish`, `--local`, `--check` for its self-test): copy the assets, build, make
  the base address relative, prune, write the ratings page as `index.html` from the five-way page's inputs, check
  Decision 9 and Decision 11, write `publish.json` (`[{"as": "<served path>", "path": "<absolute path>"}]`).
  `scripts/serve_web_stage.py`: serves either build under `/s/webstage/` on `127.0.0.1`.
- Tests in the package (`flutter test` there): the list and its search from a fake index, opening a story from the
  hash, an unknown id's message, `FetchedBundleImages` against a fake fetch, `BrowserVoice`'s choice among fake
  voices (Premium before Enhanced before default, never a network voice).
- The guard's part (c) (Decision 13).
- Check: acceptance 3 and 4 by hand in Chrome and Safari, on the publish build and on the local build; screenshots
  into `build/web_stage/shots/`.
- Stop: S2, S3, S5.

**T7 — Measure and write up**
- Decision 10; the voices of Decision 7; load size (site total and the first load's transferred bytes).
- `docs/evaluations/web-stage.md` with up to six screenshots (made-up drawings only) and `docs/evaluations/index.md`;
  ADR-0040's result paragraph; `docs/architecture/architecture.md` (the second composition root, §7 if it has a
  deployment view); `CLAUDE.md` ("Outside the modules", "Build & test": the two scripts; the commit scope
  `webstage`); `TASKS.md` (this line ticked with the links; follow-ups: the website decision, with it the CI build
  job); `docs/log.md`.
- Check: a second bench run within 15 % on the mean frame interval; the OKF validator; the boundary check.

**T8 — Deliver PR 2**
- The gates of T3; in `webplayer/webstage`: `flutter analyze`, `flutter test`, `very_good packages check licenses`
  with the allowlist of `scripts/check_licenses.sh`.
- Push, PR, `/code-review` at medium effort, CI green.
- **Hand back to the coordinator before the merge** with the PR, `build/web_stage/publish/site/`, `publish.json`,
  the file count and sizes, and what to check on the artifact: does the player load (WebAssembly under the host's
  policy), does a play button open the layer on the right story, does the tab link work, does a voice speak after a
  click, is any request refused. The coordinator publishes one multi-file artifact (the ratings page as `index.html`,
  the player under `player/`) and returns the answers; the executor adds them to the evaluation with any review fix,
  merges with a merge commit, removes branch and worktree and writes the `Done` line.
- If the host refuses WebAssembly or the frame: recorded as the finding; the owner uses the local pages
  (`python3 scripts/serve_web_stage.py`), and the evaluation recommends S2's fallback for sharing.

## Verification
| Acceptance | Check |
| --- | --- |
| 1 stage decoupled, app unchanged | T3's gates, the guard test, PR 1's `checks` and `platform` |
| 2 web build | `scripts/build_web_stage.py --publish` |
| 3 plays, lists, opens by address | by hand in Chrome and Safari (T6), per stage part in the evaluation; the package's widget tests |
| 4 play button, blind | `pairs_page_test.dart`; the publish index searched for writer names by the build script |
| 5 own origin only, no real drawing | the bench result's resource list; `publish_refusal_test.dart`; the build script's check |
| 6 numbers | `build/web_stage/results/*.json`, quoted with the commands |
| 7 hand-over | `publish.json` within Decision 11's limits |

Not covered: no CI job builds the web stage (the guards cover its import rules); no device or emulator; the artifact
check is the coordinator's; how the voices sound is the owner's ear.

## Authority
- **Edits, PR 1:** the import lines of the stage parts under `lib/features/theater/` (domain files included) and of
  the two `stories` files of Decision 5; the new entries and files named
  in "Size of the decoupling"; `lib/app/stage_wiring.dart`; `tool/story_player_main.dart`; `scripts/check_boundaries.py`,
  `architecture-rules.json`; tests; the docs of T4.
- **Edits, PR 2:** `webplayer/webstage/**`; `test/eval/web_stage/**`; `test/eval/story_quality/pairs_page.dart` and
  its test; `scripts/build_web_stage.py`, `scripts/serve_web_stage.py`; `analysis_options.yaml`, `.gitignore`; the
  docs of T7; adjacent tests and generated files.
- **Reads outside the repository:** `../kritzel-theater-evaldata/` (the two clean-inputs runs for the publish build;
  the real-drawing folders for the local build only); the folder `KRITZEL_REAL_DRAWINGS` names (the local build
  only); `../kritzel-theater/.dart_tool/hooks_runner` (clone).
- **Local runs:** the builds and tests named in the tasks; a scratch app outside the repository; a server on
  `127.0.0.1`; Chrome and Safari on local addresses; `flutter pub get` in the new package (S3).
- **VCS:** the worktree; the two branches, commits, pushes, PRs and merge commits after green CI (PR 2 also after the
  coordinator's artifact answer); branches and worktree removed.
- **Not allowed:** AI requests, any spend, emulators or devices, a deploy, publishing an artifact, changes to
  `website/`, repository settings, committing built or eval data, anything from a real drawing outside
  `build/web_stage/local/`.
- **Blocking questions:** none for the executor once the owner has approved revision 3.

## Questions for the owner
1. **Play button: a layer over the ratings page, with a "new tab" link inside it.** The artifact's frame usually
   refuses new tabs, so the plan opens the player on top of the ratings page (your picks stay) and offers the tab
   link as an extra; locally the tab link always works. *Default: as described.*
2. **Blind on the player too.** In the published build the player says "Story A" to "Story E" and holds no writer
   names, so playing a story cannot give the writer away; the ratings page unveils as before. In local runs the
   writers can be shown. *Default: as described.* Say so if the published player should carry the names behind an
   "unveil" button too.

## Execution notes (nonbinding)
- 2026-12-30: plan written (revision 1); static import check while planning.
- 2026-12-30: revision 2 after the owner's answers: ports first instead of conditional imports (Decisions 2 to 6),
  two pages and the local build with real drawings (Decisions 8 and 9), the operating system's voices (Decision 7),
  no CI build job until a deployed website (Decision 12), two PRs. Rebased onto `559412e6`; the numbers re-measured
  there. isaqb check on the changed structure: Decisions 1 to 6, 13 and 14; the level-1 view keeps its blocks and
  arrows. Not approved yet.
- 2026-12-30: revision 3 after the architecture review of the module entry points (PR #279): import-line changes
  allowed in `domain/` files (15 of the 43), `stage_sets_model.dart` so that `decodeStory` is pure as compiled
  (375 files today), model entry purity checked on the compile closure, ADR-0040 names ADR-0023's rejected
  alternative as taken up for `stories` and `audio`; the module-wide rule is ADR-0041 in the later plan
  `module-model-entries`. The owner's two open defaults are unchanged. Not approved yet.
- 2026-12-30, execution (Opus), PR 1 only in this run (the coordinator: PR 2 in a later run after PR 1 merges; the
  coordinator watches CI and merges, so T4's merge, branch removal and pull are not this run's). Worktree
  `../kritzel-theater-web-stage`, branch `refactor/stage-ports` from `origin/main` 242db758 (the plan's baseline
  559412e6 plus "Themes & design" plan 6 `library-filter-sort`, PR #276, and docs). What moved under the plan's paths:
  `stories/library/domain/story_fields.dart`, `stories/stage_sets/domain/stage_set_fields.dart` and
  `audio/recordings/domain/sound_fields.dart` are new; `stage_sets.dart` and `library.dart` export more names, among
  them presentation names (`stage_sets_tab.dart`'s `stageSetListingsOf`, `stageSetsFindProvider`). Nothing the plan
  relies on changed; the numbers grew a little (below). No uncommitted work in the worktree before the first edit.
  OpenCV host build cloned from the main checkout (`cp -c -R`, APFS clone); 21 GB free.
- T1 done (no change to `lib/`): scratch app `web_probe` in the session's scratchpad (path dependency on this
  worktree, `ProviderScope` + `MaterialApp` naming `TheaterScreen` through `theater.dart`).
  - `flutter build web --release --no-web-resources-cdn --pwa-strategy=none` (dart2js): **fails** after 49 s with
    about 26,000 errors, all from `dart:ffi` being unavailable on the web: `package:dartcv4` (72 files, through
    `opencv_dart`), `package:sqlite3` (5, through `drift/native.dart`), `package:ffi` (4) and one app file,
    `drawings/library/data/imaging/opencv_memory.dart` (6 errors: `NativeFinalizer`, `sizeOf`, `Pointer`). The
    first chain the compiler names: `theater.dart` → `looks/presentation/theater_look_vocabulary.dart` →
    `stories.dart` → `library/domain/playable_story.dart` → `library/domain/story.dart` →
    `stage_sets/stage_sets.dart` → `stage_sets/domain/picture_stage_sets.dart` → `drawings.dart` →
    `drawings/library/presentation/library_providers.dart` → `drawings/library/data/drift_drawing_library.dart` →
    `drift/native.dart` → `sqlite3` → `dart:ffi`. `flutter_tts`' web side compiles (only wasm lint warnings);
    `flutter_onnxruntime` and `dart:io` raise no error under dart2js. No native build hook ran for the web build
    (none in the log).
  - `--wasm` once: `dart2wasm` and the dart2js fallback both fail in 22 s on the same libraries (166 "Dart library
    is not available" lines).
  - Static walk again on 242db758 (compile closure, `show` ignored): `theater_screen.dart` 682 files, 158 `data/`
    (plan: 671); `story_storage_codec.dart` 461 files, 126 `data/` (plan: 375), all through `story.dart` and
    `story_format_reader.dart`'s `stage_sets.dart show StageSetId`; `effects_model.dart` 585. The stage's imports of
    other modules are the plan's table: 43 files (15 `domain/`, 1 `data/`: `looks/data/look_codec.dart show
    EffectId`), importing `stories.dart` (43 lines, 4 of them `as script`), `audio.dart` (3: `theater_clips.dart
    show Clip`, `timeline_runner.dart`, `theater_screen.dart`) and `resources.dart` (4, pure already). Files to
    change: every stage file importing `stories.dart` or `audio.dart` (the list is `grep -rln
    "features/\(stories\|audio\)/" lib/features/theater/{stage,lighting,effects,looks,weather}`, 43 files). Every
    domain name they use is defined in `stories/script`, `stories/library/domain/story_audience.dart`,
    `audio/playback/domain` or `audio/voices/domain`; the presentation names are the three defaults of
    `theater_screen.dart`. No impure name: no S1.
- T2 done: `stories_model.dart` (the script entry whole, `library/library_model.dart`, `stage_sets/stage_sets_model.dart`
  and `decodeStory` with `StoryFormatException`, `StoryFormatProblem` from `library/data/story_storage_codec.dart`),
  `audio_model.dart` (`playback/playback_model.dart`, `voices/voices_model.dart`: two part model entries in `audio`,
  not four; the recordings, dictation and hints domain stay for `module-model-entries`). The model entries carry the
  pure domain names their barrels export; the part model entries leave out what is still impure as compiled
  (`story_fields.dart`, `picture_stage_sets.dart`, `stage_set_from_pictures_use_case.dart`, `start_size.dart`, all
  through `drawings.dart`), named in their doc comments. Decision: the barrels `stories.dart` and `audio.dart` stay
  byte-for-byte as they are (they do not re-export the model entries, so the barrel gains no name, `decodeStory`
  included); the review's "barrel re-exports the model entry" is left to `module-model-entries`. The two import
  lines of Decision 5 changed (`story.dart`, `story_format_reader.dart` → `stage_sets_model.dart`). Compile closures
  (walk with `show` ignored): `stories_model.dart` **55 files**, 7 `data/` (the reader `story_storage_codec.dart` and
  the six `story_format_*` files beside it), no `presentation/`, only `dart:collection`, `dart:convert`, `dart:math`,
  `dart:typed_data`; `audio_model.dart` **9 files**, `dart:async` only; `decodeStory`'s codec 461 → **46**.
  Checker: `moduleModelEntry`, `modelEntryReaders` (the one reader), `rootEntries` (`theater_stage.dart`) in
  `architecture-rules.json`; `model_entry_problems` walks every directive whatever `show`/`hide` says and fails on a
  `domainForbidden` library, a `presentation/` file or an unnamed `data/` file; other modules and the code outside
  the modules may import a model entry, the module's own parts and its public entry may not; a root entry only from
  outside `lib/features`. 11 new self-test cases (among them "pure by its show list but impure as compiled fails",
  "a module imports another module's root entry fails"). The existing `show`-aware domain walk and part model entries
  are unchanged. `check_boundaries.py`: 0 violations; self-test passed. The pre-existing `PAST MARK
  lib/features/stories/writing: 9,124 lines (mark 9,000)` is not this plan's (no file of `writing` changes).
  Commits: the checker first (green without the entries), then the `stories` and `audio` entries.
- T3 done: the 42 other stage files import `stories_model.dart` / `audio_model.dart` (import lines only; the formatter
  rewrapped a few `show` lists); `stage/presentation/stage_sound.dart` (`StageSound`: `voice`, `focus`, `playback`
  returning a `StagePlayback` record `(player, release)`; `stageSoundProvider` throws `StateError` unwired);
  `theater_screen.dart` reads the port at its three former defaults (constructor unchanged); `theater.dart` also
  exports `StagePlayback`, `StageSound`, `stageSoundProvider` (no name lost; it does not re-export `theater_stage.dart`,
  since the checker forbids a module's own entries to import its root entry); `theater_stage.dart` (the stage alone:
  `TheaterScreen`, `TheaterProbe`, `TheaterImages` and value types, `TheaterClips`, the sound port, `ShowAudience`,
  the four styles, `LookCatalog`, `StageDetail`); `lib/app/stage_wiring.dart` `stageSoundOverrides()` (inside
  `stageOverrides()`, so `appOverrides()` and the marionette entry have it); `tool/story_player_main.dart` uses it.
  Decision: the "shared test helper" is `test/support/stage_sound.dart`, which re-exports the app's
  `stageSoundOverrides()`, so tests run the stage wired as the app wires it and their own overrides of
  `deviceVoiceProvider` / `soundFocusProvider` still apply. Deviation from the plan's count: the plan expected the 9
  test files that build a `TheaterScreen`; the first full `flutter test` showed 17 more failures (all
  `stageSoundProvider is not wired`) in tests that open the theater through the app or a tab without `appOverrides()`:
  `test/app/app_test.dart`, `sample_home_test.dart`, `theater/performance/try_on_stage_screen_test.dart` and, through
  the shared `drawings/library_tabs/library_tab_harness.dart`, `play_draft_test`, `stories_tab_test` and
  `wide_stage_sets_test`; fixed by adding the wiring there (13 test files and the helper). The plan's premise that all 9
  integration tests building a `TheaterScreen` start through `appOverrides()` was wrong for 3 (`mouths_test`,
  `lights_stage_test` one of three, `story_audience_test` build a bare `ProviderScope`): wired the same way (the
  others use `kritzelAppContainer`, which has `appOverrides()`). Not a `lib/` change, so within the plan's limit.
  `test/architecture/stage_closure_guard_test.dart` (Decision 13b, with four self-test cases on a planted tree; a
  reverted import in `stage_cloud.dart` makes it fail). Sizes: `lib/` 44 files with import-only changes (limit 60),
  3 existing files with other changes (`theater_screen.dart`, `theater.dart`, `stage_wiring.dart`; limit 10), 8 new
  entry/port files; no `domain/` change beyond import lines, no barrel loses a name, `TheaterScreen`'s constructor and
  `performance`, `drawings`, the editor untouched. Measured on 242db758 → now (compile closure, `show` ignored):
  `theater_screen.dart` 682 → 181 files, foreign `data/` 155 → 7 (the named reader), native/IO libraries (`dart:ffi`,
  `dart:io`, `dart:isolate`, drift, ONNX, OpenCV) → none; `theater_stage.dart` 182; `effects_model.dart` 585 → 71,
  `lighting_model.dart` 589 → 75, the port `theater_images.dart` 590 → 76; `domain/` files impure by compile closure
  61 → 35 of 239. The scratch app of T1, now on `theater_stage.dart`, **builds for the web**: dart2js in 37 s, `--wasm`
  in 23 s. Checks: `dart format` clean, `flutter analyze` no issues, `flutter test` (first full run 17 failures, all
  fixed; the affected files rerun: 146 passed), boundary check 0 violations and self-test, SPDX, licences.
- T4: ADR-0040 and its index line; `architecture.md` §5 (dependency rules: model entries, the stage entry; the app
  shell's `stage_wiring.dart` row) and §9; `docs/modules/theater.md` (public interface, a "Stage entry" paragraph,
  "Lines and voices", the level-2 text), `stories.md` and `audio.md` ("Model entry" paragraphs); `CLAUDE.md` ("Project
  specifics": model entries and the stage entry); `docs/log.md`. `document-with-okf` impact check: added an amendment
  note to ADR-0002, a pointer in ADR-0023's rejected alternative, and the barrels' doc comments (`stories.dart`,
  `audio.dart`: "or the pure model entry"; their exports unchanged). OKF validator: conformant (5 known warnings).
  `/code-review` at medium on the branch: no important findings. Gates on the final state: `dart format` clean,
  `flutter analyze` no issues, `flutter test` **5,956 passed, 174 skipped, 0 failed**, `check_boundaries.py` 0
  violations (the pre-existing `PAST MARK stories/writing` warning) and self-test, `check_spdx.py`, `check_licenses.sh`.
  `origin/main` moved to 5672425c meanwhile (docs only: CLAUDE.md's no-migrations rule, plan
  `figure-light-owned-by-lighting`); the branch merges cleanly, so no merge. Intent: push `refactor/stage-ports` to
  `origin` (GitHub AlSherif/kritzel-theater) and open a PR to `main`; the coordinator watches CI and merges.
- Pushed `refactor/stage-ports` at 9c1a3f6a; PR #284 (https://github.com/AlSherif/kritzel-theater/pull/284), body
  from `pr-summary`. CI runs on that head: Platform 52658671626, CI 52658671650, CLA 52658671742. Handed back to the
  coordinator (it watches CI and merges); this note is committed locally only, not pushed (a push would rerun CI).
  PR 2 (`spike/web-stage`) is the next run's, from `main` after #284 merges.
- PR 1 result: CI green on `9c1a3f6a`; merged by the coordinator as PR #284, merge commit `db46938c` (2026-12-30).
  `refactor/stage-ports` deleted remotely and locally; PR 2 continues on `spike/web-stage` from `db46938c`.
- T5 done (PR 2): the package `webplayer/webstage` (`kritzel_web_stage`; `flutter pub get` there resolved to the
  root lockfile's versions, nothing new: S3 clear) and the bundle builder `test/eval/web_stage/` (dry run on the
  committed made-up fixture `knights-dry-run.story.json` and the refusal test in `flutter test`; the full build
  opt-in). Decisions: the drawings are cut per **story language** (the de and en scan answers of a photo differ in
  boxes and sometimes counts, and each story names the findings of its own language's answer), so one pack per
  drawing and language (12 packs); the cut-out model's recorded masks are matched to a scan's boxes by box overlap
  (IoU ≥ 0.5 with the German finding they were recorded on), and mouths (parts answers) only for the German
  findings; each story is pre-resolved on the host by the app's own `PlayableStories` (`resolveScreens` is not in
  a model entry, and the stage plays a `ScreenBackdrop` as paper), so the bundle holds the stories as the stage
  plays them; the pictures come from the app's own `StageTheaterImages`. **Finding (read the inputs):** the
  five-way page's run files of writers-A and writers-G are gone (they lived in a `build/eval/story-quality/
  eval-inputs` folder that no longer exists; only the five-way page itself keeps their texts), and writers-H2's
  `teen-pair-unbearablyBoring-rhyme` was never written there; so 71 of the 120 stories are bundled (writers-S 24,
  writers-C 24, writers-H2 23), every one valid, none refused, no picture missing. Publish bundle: 35 MB of packs,
  544 KB of stories, 5 minutes. The ratings page is the owner's existing `five-inputs.html` with the play buttons
  added by `withPlayButtons` (the same function `fivePage(..., play:)` uses), because the page cannot be made again
  without the A and G texts.
- T6 done: the player (list grouped by input with search, `#story-<id>` and `#bench-<id>`, Play after a click,
  Detail, voice picker, sound switch), `scripts/build_web_stage.py` (with `--check`) and `scripts/serve_web_stage.py`,
  the play buttons and layer on the five-way page (`withPlayButtons`, tests in `pairs_page_test.dart`), 22 package
  tests, and the guard's part (c) in `stage_closure_guard_test.dart`. Found and fixed on the way: Flutter's hash URL
  strategy rewrote `#story-<id>` to `#/` (now `setUrlStrategy(null)`, `flutter_web_plugins` from the SDK, already in
  the lockfile); Chrome lists its network voices first and the Mac's own a moment later, and Safari marks every
  voice as the default and both name the novelty voices in German ("Glocken"), so the choice now goes by `voiceURI`
  and names in both languages and the voice list follows `voiceschanged`. Publish site: 118 files, 54.7 MiB (the
  text-cluster CanvasKit, debug symbols, the other renderers and the app package's own assets pruned). **Checked by
  hand:** the screen is locked tonight, so a visible Chrome or Safari window draws no frames; the checks ran in
  headless Chrome driven over the DevTools protocol (a stdlib script in the scratchpad, nothing installed): list,
  search, `#story-` opening, Play, the stage with lights and weather, the ratings page's play button opening the
  layer on the right story (`player/index.html#story-little-tone-funny-e`), its tab link and close; Safari only for
  its voice list (71 local voices, none network). Safari playing and listening are the owner's (pending).
- T7 done: measured in headless Chrome 160 (the screen was locked, so visible windows drew no frames): three
  stories twice each (lightest `little-idea-01-e`, middle `little-genre-rhyme-b`, heaviest
  `adult-pair-sadhopeful-ballad-e`), mean frame interval 16.7 to 17.1 ms, second runs within 2 %; `--wasm` once
  (works, 10.1 to 12.4 MB first load, but the site grows to 69.7 MiB, over the artifact limit). Voices listed in
  Safari (71 local) and Chrome (180 local, 19 network); no Premium or Enhanced voice on this Mac. Own neural voices:
  desk check only. `docs/evaluations/web-stage.md` with six screenshots (made-up drawings only, each read before
  committing), the evaluations index, ADR-0040's result, architecture §5 and §7, CLAUDE.md (outside the modules,
  build and test, scope `webstage`), `TASKS.md` (ticked, two follow-ups: writers A and G again, the CI job),
  `docs/log.md`. OKF validator conformant (5 known warnings), boundary check 0 violations (the known `PAST MARK
  stories/writing`). Pending for the owner: Safari playing, the voices by ear.
- Local build: `KRITZEL_REAL_DRAWINGS=…/samples/demo_pack python3 scripts/build_web_stage.py --local --writers`
  builds (118 files, 54.7 MiB, writers shown) but holds no real-drawing story: the local pack is sample drawing
  format 1 and the app reads format 2 (no migrations before the release), so it does not install; the builder now
  counts what it skips in its report (1,760 files: 1,432 older story formats, 328 figures not in a library).
  Recorded in the evaluation and as a `TASKS.md` follow-up (make the local pack again); not fixed here.
- `/code-review` at medium on the branch: six findings, all fixed. (1) The publish build now also drops
  `KRITZEL_PHOTOS_DIR`, and the builder refuses publish mode off the committed photos. (2) The publish check also
  scans the ratings page and the packs for writer names; it found that the owner's `five-inputs.html` carries a
  hidden reveal (writers, the judge's readings, the overall table), so the published page is made with
  `withoutReveal` (tested: equal to a page made without a reveal); the local build with `--writers` keeps it.
  (3) The voice looks the browser's list up at every line (`BrowserVoice.live`) and Play waits up to 3 s for the
  list. (4) A speaking utterance is held until it ends, with a timeout from the text's length. (5) A failed pack
  fetch is not cached. (6) A bench run restores the sound switch when it ends.
- T8 gates on the final state: `dart format` clean, `flutter analyze` no issues, root `flutter test` 5,964 passed,
  175 skipped, 1 failed (the real-drawings guard on a real drawing's name in the refusal test, fixed with invented
  names, then `test/architecture`, `test/eval/story_quality`, `test/eval/web_stage` 245 passed), boundary check 0
  violations (and self-test), `check_spdx.py`, `check_licenses.sh`; in `webplayer/webstage`: `flutter analyze` no
  issues, `flutter test` 24 passed, `very_good packages check licenses` (direct and transitive) within the
  allowlist; `build_web_stage.py --check`; OKF validator conformant. `origin/main` (docs only, #287, #289) merged
  in, `TASKS.md` conflict resolved (both sides kept). Publish site rebuilt: 118 files, 54.6 MiB. Intent: push
  `spike/web-stage` to `origin` and open a PR to `main`; the coordinator makes the artifact, watches CI and merges.
- Pushed `spike/web-stage` at 2e055d50; PR #290 (https://github.com/AlSherif/kritzel-theater/pull/290), body from
  `pr-summary`. CI runs on that head: CI 52676324446, Platform 52676324544, CLA 52676324578 (done). Handed back to
  the coordinator with the publish folder (`build/web_stage/publish/site/`, `publish.json`) for the artifact; not
  merged. This note is committed locally only (a push would rerun CI).
- Owner's check of story C ("Die Fahne ganz oben", `little-tone-funny-c`): no background, huge figures, an added sun.
  Reproduced in headless Chrome on the publish build (`build/web_stage/shots/c-before-9s.png`: plain paper, the
  figures up to 88 % of the stage height, the cut-out sun with its glow alone in the sky). (1) No background, web
  only: the stage's `decodeSprite` sized a drawing through `ImageDescriptor.encoded(...).width`, which the web
  engine doesn't know (it throws), and the catch made every drawing plain paper; now
  `instantiateImageCodecWithSize`, which every engine answers (a small fix inside the stage; native behaviour
  unchanged). Tests: `fittedSize` in `scenery_test.dart`, a guard in `stage_closure_guard_test.dart` (no
  `ImageDescriptor.encoded(` in the stage entry's closure), and `webplayer/webstage/test/web_decode_test.dart`
  (`@TestOn('browser')`, run by hand with `--platform chrome`: the old decoder gives null there, the new one a
  2048-pixel sprite). Background shows (`build/web_stage/shots/c-decode-9s.png`).
- (3) The added sun, bundle only: the builder stood the screen on the plate with only the live cut-outs painted out,
  but placed every cut-out on it (the harness shows the fixed ones to the writer where they were drawn). The app's
  screen rule (`stories/stage_sets/domain/screen_lights.dart`, plate lights from `LibraryLightLookup.plateLights`,
  which keeps the lights a chosen plate didn't paint out) takes a placed figure as gone from its plate: a fixed
  light plays as a layer, a fixed cloud too, the rest is painted back by the flat image. So the sun stood twice
  (painted and lit as a plate light, and as the layer), as did the lamps, stars, moon and clouds: 18 pack drawings,
  every one of the 71 stories. The app's own "make a stage set" places only what its plate painted out, so the app
  shows one sun. Fixed: the screen stands on the plate with every cut-out painted out (one plate per drawing now);
  the dry run checks the knights' sun is one layer and no plate light (it fails on the old builder). (2) Huge
  figures, app (writer), not fixed here: the request shows a placed figure as `size <its scale>`
  (`stories/writing/domain/story_request_text.dart`, `placedText`), the instructions say size 1 is the usual size,
  and the mapping multiplies the answer's size by the usual scale (`usualScale` in `story_llm_mapping.dart`); the
  writers copied the shown number, so a start size is the usual scale squared (story C: 1.59 → 2.52). 348 of 495
  start placements, 62 of 71 stories; the eval inputs (`test/eval/story_inputs.dart`) also skip the app's figure
  balancing, so 46 stories have a figure over the balancing's height limit. The app's stage (widget test on the same
  story and pack files, `build/web_stage/shots/app-little-tone-funny-c-9s.png`) shows the same sizes. Publish site
  rebuilt: 118 files, 54.2 MiB; story C and five more render with their backgrounds and one sun
  (`build/web_stage/shots/c-after-9s.png`, `after-*-9s.png`).
- Gates after the owner's-check fixes: `dart format` clean, `flutter analyze` no issues (root and
  `webplayer/webstage`), `flutter test test/architecture test/features/theater test/eval/web_stage` 1,030 passed
  (1 skipped: the by-hand bundle), `webplayer/webstage` 24 passed (`web_decode_test.dart` runs only with
  `--platform chrome`: passed), boundary check 0 violations (the known `PAST MARK`), `check_spdx.py`, OKF validator
  conformant (5 known warnings). The evaluation's screenshots 4 to 6 taken again on the fixed build; follow-ups for
  the writer's start sizes and the eval inputs' balancing in `TASKS.md`. Intent: push `spike/web-stage` (PR #290);
  the coordinator watches CI and merges.
- Pushed 941f39dd; PR #290 then conflicted with `main` (only CLA ran): merged `origin/main` (`docs/log.md`, both
  sides kept). `main` brought story format 7, which reads no older version, so the publish build would refuse every
  run story (format 6) and the player every bundled one: the builder now rebuilds a run's format 6 story in format 7
  (`asCurrentStoryFormat`: version 7 and, in a brief, `everyonePlays: false` and `leftOut: []`, the same rebuild
  the committed fixtures had; tested, a format 5 story is still refused), the dry-run fixture and the player's test
  story are format 7. Gates on the merge: `flutter analyze` (root and package) no issues, `flutter test
  test/architecture test/features/theater test/eval/web_stage` 1,050 passed (1 skipped), package 24 passed, format,
  boundary check 0 violations, `check_spdx.py`. Publish site rebuilt: 118 files, 54.2 MiB, 71 stories, all format 7;
  over the bundle no layer stands on its own plate copy (0 of 0 drawings), the start sizes as before (writer
  follow-up). Intent: push `spike/web-stage` again; the coordinator watches CI and merges.
- Pushed `spike/web-stage` at f1f997bf (PR #290, mergeable). CI runs on that head: CI 52736828113, Platform
  52736828073, CLA 52736820117 (done). Handed back to the coordinator with the rebuilt publish folder
  (`build/web_stage/publish/site/`, `publish.json`); not merged. This note is committed locally only.
- The owner's check on the private artifact (2026-12-30): the stage loads, the right story plays, the Premium voice
  speaks; "Open in its own tab" is blocked by the host's sealed frame (works on the website; "Full screen" for an artifact,
  a task for the website's stage 2). Recorded in `docs/evaluations/web-stage.md`, "Fit for a shared page".
- Result: main merged into the branch (`f33cb59f`, `TASKS.md`: writers A and G dropped, the round is cancelled); CI and
  Platform green (the `checks` job's first run hit the old 45-minute limit, rerun green); merged by the coordinator as
  PR #290, merge commit `1c479121`; `spike/web-stage` deleted remotely and locally, worktree removed.
- Done: PR #290 merged on 2026-12-30 (`1c479121`). Not to be resumed.
