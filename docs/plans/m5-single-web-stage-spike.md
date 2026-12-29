---
type: Plan
title: "M5 · Single plan · Web stage (spike)"
description: "A 0 USD spike off the critical path (owner, 2026-12-29: 'can you build a webbased demo player that can play these stories? ... it can be checked into the repo as webplayer/webstage'): does a Flutter web build play a stored story on the real stage (lights, weather, looks, captions, figure motion) entirely in the browser? A second composition root in its own Flutter package webplayer/webstage that uses the app's modules through their barrels; the native-only adapters (OpenCV, ONNX, drift's native database) kept out of the web build by conditional imports at the adapters, never by forking the stage; the browser's own speech for the voices; a host-built bundle of the 24 eval test inputs' stories (made-up drawings only, built locally, never committed); measured in Chrome and Safari; a static page with a play button per story, handed to the coordinator for a private artifact. Result docs/evaluations/web-stage.md and ADR-0040."
tags: [plan, spike, web, theater, stage, flutter-web, canvaskit, speech, demo, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T09:00:00Z }
contract_version: 3
plan_id: web-stage-spike
milestone: M5
batch: single
revision: 1
mode: detailed
baseline: 0d39fd7b
---
# M5 · Single plan · Web stage (spike)

Ticket: none. `TASKS.md`, M5, the line "Web stage (spike)". Inputs, the owner, 2026-12-29:
- "can you build a webbased demo player that can play these stories? or can flutter do that? I feel like some of the
  stories might be good if you have half decent stage play for them."
- "yes have Fable write the web demo player spike now. it can be checked into the repo as webplayer/webstage. if it
  runs in the browser entirely maybe we can even put it on the web pages with the 6 best demo stories later".

Mode **detailed**: a new root folder with its own package, a rule for how native adapters are wired, and a change to
shipped provider files.

**Approval:** not approved yet. The owner's questions with a recommendation each are in "Questions for the owner";
the plan is written with the recommended answers, so "as recommended" approves revision 1 as it stands.

**When and where:** a single plan alongside, **off the critical path**, before the beta. 0 USD, no AI requests, no
emulators or devices. Its own worktree `../kritzel-theater-web-stage`, branch `spike/web-stage` from `origin/main`,
removed after its PR merges. **Executed on Opus** (a technical plan); any question about the look of the page or
about stage direction goes to a Fable subagent, with its answer recorded in the execution notes.

**Why a spike:** nobody has compiled the stage for the web yet. The static check done while planning (Decision 3)
says a plain web build cannot compile today, and shows where to cut. Whether the stage then looks right and runs
fast enough in a browser is only known once it plays.

## Outcome and scope
- **Outcome 1, the answers** in `docs/evaluations/web-stage.md` (type Evaluation):
  - does a stored story play on the real stage in the browser, and what differs from a device: one line each for
    figure motion, captions and speaker cues, lights and shadows, weather, scene looks, the three fragment shaders
    (`shaders/stage_grade.frag`, `stage_transition.frag`, `filter_probe.frag`), scene transitions, travel, mouths;
  - what blocked the web build (each library and file) and how each was kept out;
  - the voices: the browser's speech in German and English per browser, and the cheap check of the own ONNX voices;
  - the numbers (Decision 9): load size, time to first frame, frame times of three stories, in Chrome and Safari;
  - **"What does not work on the web"**, a plain list;
  - the page on a private artifact: loads or not, and why (filled in after the coordinator's publish);
  - what the public website would need later (Decision 11), and a recommendation for the owner: keep and extend,
    keep as a developer tool, or drop in favour of screen recordings.
- **Outcome 2, the player:** `webplayer/webstage/` builds with `python3 scripts/build_web_stage.py` into
  `build/web_stage/site/`: a static folder that lists the stories and plays one on `TheaterScreen` at a tap, with
  no request to any other server.
- **Acceptance:**
  1. `flutter build web` of `webplayer/webstage` succeeds, and the app's own gates stay green (`flutter analyze`,
     `flutter test`, the boundary check, SPDX, licences, the Android device jobs of the PR).
  2. In Chrome and in Safari on this Mac, served from a sub-path of a local static server, the list shows every
     bundled story and at least three stories (Decision 9) play from the first scene to the end with figures,
     captions, the scene's look, weather and lights. A part that fails is listed under "What does not work",
     with a screenshot; a stage that does not draw at all is a finding, not a reason to fork (stop condition S2).
  3. The page's resource list (Decision 9) holds only its own origin: no CDN, no font download, no network voice.
  4. The numbers of Decision 9 are in the evaluation, reproducible with the commands written beside them.
  5. `build/web_stage/site/` and `build/web_stage/publish.json` are handed to the coordinator (T7).
- **Non-goals:**
  - no change to what the shipped app does: the provider files change only where an adapter is made (Decision 3);
  - no web version of the app: no scan, no library, no writer, no editor, no settings, no saving;
  - no forked or simplified stage, no second renderer;
  - nothing on the public website (Decision 11), no deploy, no CI job that builds the web (Question 3);
  - no story, sprite, plate or other data in git (Decision 7);
  - the artifact itself: the coordinator creates it.

## Repository and architecture
What the code says today (baseline `0d39fd7b`, Flutter 3.50.2, no `web/` folder anywhere):
- `TheaterScreen` (`lib/features/theater/stage/presentation/theater_screen.dart`) takes everything a show needs as
  parameters: `script` (`ValidScript`), `language`, `images` (the port `TheaterImages`), `voice` (the port
  `VoiceSource`), `clips`, and `cueStyle`, `captionStyle`, `effectsLook`, `weatherLooks`, `looks`, `audience`,
  `detail`. With all of them given it reads only `soundFocusProvider` and, for `looks == null`,
  `lookCatalogProvider` (assets `assets/theater/looks/` through `rootBundle`). The developer story player
  (`tool/story_player_main.dart`, `tool/story_player/bundle.dart`) already plays a folder of stories this way, with a
  `TheaterImages` that reads files with `dart:io`.
- No file in `theater`, `themes`, `resources` or `stories/script` imports `dart:io`, `dart:ffi` or `dart:isolate`.
- But the stage's files import the barrels `stories.dart`, `drawings.dart` and `audio.dart`, and those export the
  provider files. So the import closure of `theater_screen.dart` is 672 files and reaches **19 files that import a
  library the web cannot compile**: `package:opencv_dart` (15 files in `drawings/**/data/imaging/`),
  `package:flutter_onnxruntime` (2: `audio/voices/data/neural/onnx_voice.dart`,
  `drawings/review/data/model/efficient_sam_figure_model.dart`; its `lib/src/onnxruntime.dart` imports `dart:io`,
  to be checked whether that alone blocks), `package:drift/native.dart` (3) and `dart:ffi` itself
  (`drawings/library/data/imaging/opencv_memory.dart`). All 19 are in `data/`. They are reached from 14 provider
  files and two data entries: `audio` (`recording_providers.dart`, `voice_providers.dart`,
  `voice_settings_section.dart`), `drawings` (`ai_scan_providers.dart`, `library_providers.dart`,
  `rendering_providers.dart`, `review_providers.dart`, `scanning_providers.dart`, `library/library_data.dart`),
  `stories` (`story_providers.dart`, `maker_providers.dart`, `stage_sets_providers.dart`, `writing_providers.dart`,
  `stage_sets/stage_sets_data.dart`) and `theater` (`look_providers.dart`, `theater_screen.dart`'s
  `stage_preferences.dart`; these two reach only `dart:io`-free code and are likely no cut).
- `dart:io` imports compile for the web (they fail only when called); `dart:ffi` imports do not (expected for both
  dart2js and dart2wasm; T1 confirms it with a real build before anything is changed).
- `decodeStory` (`lib/features/stories/library/data/story_storage_codec.dart`, pure Dart, migrates old versions) is
  not exported by the barrel; `validateScript` and `ValidScript` are.
- The plugins `flutter_tts` 4.2.5 and `flutter_onnxruntime` 1.10.0 both declare a web platform in their pubspecs.
- Root checks: `flutter analyze` at the root would also analyze a nested package's files; CI formats only `lib`,
  `test`, `integration_test`, `test_driver`; `scripts/check_spdx.py` covers every `.dart` and `.py` file;
  `scripts/check_licenses.sh` and `scripts/check_boundaries.py` look at the root package only.
- Inputs: the clean-inputs runs in `../kritzel-theater-evaldata/` (not in git): `claude-judges-2026-12-29/runs/`
  (`writers-S/s1`, `writers-H2/s1`) and `claude-direct-2026-12-29/runs/` (`writers-C`, …), the five-writer key
  `claude-judges-2026-12-29/five-inputs.key.json` (writers G, A, S, H2 and C on the same 24 inputs) and the judges'
  rankings in `claude-judges-2026-12-29/judges/`. A run file holds the story in the storage format (version 6,
  `story.story.content.script`), its `input` (a made-up drawing's name, e.g. `night-camp-with-moon`), figures as
  `night-camp-with-moon/7` and backdrops as stage set screens `night-camp-with-moon/s1`. The made-up drawings are
  committed in `test/fixtures/drawings/photos/` (17 photos with `truth.json` and masks). The same folder also holds
  stories from **real** drawings (`story-quality/real`, `test-pack/real-archive`, `samples*`): never read here.

The slice (new parts green, changed parts yellow); the browser part never touches the files on the left:

```mermaid
flowchart LR
  subgraph host ["On this Mac, VM, local only"]
    eval[("evaldata: five writers' stories on 24 inputs")] --> builder["web_stage_bundle_test.dart (new, test/eval)"]
    fixtures[("made-up drawings, test/fixtures")] --> builder
    builder --> bundle[("build/web_stage/site/data (never committed)")]
  end
  subgraph browser ["In the browser"]
    main["webplayer/webstage: main, story list (new)"] --> images["FetchedBundleImages implements TheaterImages (new)"]
    main --> voice["BrowserVoice implements VoiceSource (new)"]
    main --> screen["TheaterScreen (unchanged)"]
    images --> screen
    voice --> screen
    screen --> barrels["barrels: stories, drawings, audio"]
    barrels --> providers["provider files (changed: adapters behind conditional imports)"]
    providers -.->|"web: stub"| stubs["*_web.dart stubs (new)"]
    providers -.->|"devices: as today"| native["OpenCV, ONNX, drift native adapters (unchanged)"]
  end
  bundle -->|"HTTP, same origin"| images
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
  class builder,bundle,main,images,voice,stubs new
  class providers changed
```

The level-1 building block view (`docs/architecture/architecture.md`, §5) does not change: no module is added and
no module dependency changes. The web stage is a second composition root beside `lib/main.dart` and `lib/app/`.

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Where it lives | `webplayer/webstage/` at the repository root | The owner's words; covers the "new top-level folder" stop for this folder only | owner 2026-12-29 |
| 2 | How it relates to `lib/` | Its **own Flutter package** `kritzel_web_stage` (`webplayer/webstage/pubspec.yaml`, `web/`, `lib/`), depending on `kritzel_theater` by path (`../..`). It is a **composition root**: it wires the stage's ports and owns no business rule. It imports the app only through module barrels (`features/<module>/<module>.dart`) and `core/l10n/app_localizations.dart`. The app never imports it | Keeps the app's `pubspec.yaml`, lockfile, licence check and F-Droid build untouched, and the root does not become a web project. Rejected: a web entry in the root package (`tool/` plus a root `web/`): no asset copying, but the root gains a `web/` folder, `flutter build web` would default to `lib/main.dart`, and every app asset would be in the web build. **Fallback** if T2 shows the own package cannot load the looks, shaders or fonts under the app's asset keys: build the same sources as the root package (entry `webplayer/webstage/lib/main.dart`, the `web/` scaffold copied to the root by the build script and git-ignored there), recorded in the notes and ADR-0040 | isaqb check, Question 1 |
| 3 | Keeping native code out | **Conditional imports at the adapters**, as low as possible: a file that imports a blocked library (the 19 named above) is reached only through `import 'x.dart' if (dart.library.js_interop) 'x_web.dart';`. `x_web.dart` sits in the same `data/` folder, offers the same names and throws `UnsupportedError('not on the web')` when used (a factory function pair is preferred; where a provider needs the concrete class, a stub class with `noSuchMethod`). The default branch is today's file, so the VM tests and device builds compile exactly what they compile now. Where only an opener is native (drift's `NativeDatabase`), only the opener is cut. No barrel, port, domain file or stage file changes | The coordinator's rule: conditional imports or ports, never a fork. Rejected: stub packages through `dependency_overrides` (OpenCV's surface is large); web-only barrels (a second public entry per module, an ADR-0002 change) | isaqb check |
| 4 | Limit of that change | At most 20 changed files in `lib/` (stubs not counted), all in `data/` or `presentation/*_providers.dart` (plus `voice_settings_section.dart` and the two data entries). More, or any change in `domain/`, a barrel's exports or a widget's behaviour: stop (S1) | "nothing in the shipped app changes unless the spike needs a conditional import" | coordinator |
| 5 | Reading a story | `decodeStory` is exported through `stories/library/library.dart` and `stories.dart` (`show decodeStory`), a compatible addition; the web stage decodes, then `validateScript`, and plays only a `ValidScript` | The composition root reads a stored story through the public entry instead of importing `data/`; the later `sharing` part gets its own import use case and may take this over | isaqb check |
| 6 | Voices | `BrowserVoice implements VoiceSource` in the web stage, on the browser's `speechSynthesis` through `package:web` (already in the lockfile, BSD-3-Clause): voice by the story's language, pitch and speed from the line; **only voices with `localService == true`** (a network voice would send story text to the browser's maker); no fitting local voice: captions only, at the runner's reading pace. A sound switch on the page. The own ONNX voices: a desk check only (does `flutter_onnxruntime`'s web side load, what would the two voice models of about 60 MB each cost to load), no build | The owner agreed to browser voices; privacy rule "speech on the device". `flutter_tts`'s web side is not needed for two calls and is tried only if `package:web` fails | owner 2026-12-29, Question 4 |
| 7 | What is committed | Code, the build script, the guard test, docs. **Nothing from evaldata and no built data**: stories, sprites, plates, flats and the built site stay in `build/` (git-ignored). The asset folders the build script copies into the package (`webplayer/webstage/assets/`, `shaders/`, `fonts/`) are git-ignored there. No build output (`*.wasm`, `main.dart.js`) is ever committed (F-Droid's source scanner; repository size) | Owner rule on real drawings; the made-up set's stories could be committed, but the six website stories come from story-quality plan 11's T0 stories, not from this run | coordinator, hard rules |
| 8 | Which stories | All valid stories of the five writers on the 24 inputs (about 119), grouped by input, the Fable judges' first place on top and marked; the list shows title, drawing, language, audience and writer. Stories are small JSON; the pictures are shared per drawing | The owner wants to see which stories carry on a stage; the same inputs side by side (owner rule on comparisons) | Question 2 |
| 9 | Measuring | The page measures itself (`?bench=<story id>`): time to first frame (`performance.now()` from navigation start to Flutter's first frame), frame intervals over the whole story (mean, 90th and 99th percentile, share of frames over 33 ms), the page's resource list (`performance.getEntriesByType('resource')`: URLs and transferred bytes). It posts the result to `scripts/serve_web_stage.py` (a local static server with one `POST /result`, writing `build/web_stage/results/*.json`). Three stories: the lightest, a middle one, and the heaviest by lights, weather and figures. Browsers opened with `open -a "Google Chrome"` and `open -a Safari`. The default build (dart2js with CanvasKit) is the measured one; `--wasm` once, time-boxed to an hour, if it compiles | No browser automation to install; frame rate where the user sees it | judgement |
| 10 | Fit for an artifact | `flutter build web --release --no-web-resources-cdn --pwa-strategy=none`; the base address made relative after the build so the folder works at any path; default font bundled (no Roboto or fallback font download); data packed so the whole site stays **under 200 files, each under 32 MiB, under 60 MiB in all** (one data pack per drawing, the format the executor's choice); the app package's own assets pruned from the output (`assets/packages/kritzel_theater/`: sample pack, voices, cut-out model) | The publish tool takes 256 files, 32 MiB a file and 64 MiB a call | coordinator |
| 11 | The door to the website | Kept open, not built: the site folder is static and self-contained; the evaluation lists what `website/` would have to allow (scripts and WebAssembly, a Content-Security-Policy with `script-src 'self' 'wasm-unsafe-eval'`, new budgets in `scripts/check_website.py`, a build step in `scripts/build_website.py` and `pages.yml`) and what it costs in size. Today the website is "plain HTML and CSS, no scripts": changing that is the owner's decision, after this spike | owner: "maybe ... later" | owner 2026-12-29 |
| 12 | The guard | `test/architecture/web_stage_guard_test.dart` (runs in the existing `flutter test`): (a) files under `webplayer/webstage/lib/` import the app only through barrels and `core/l10n`; (b) walking the imports from the web entry, taking the web branch of every conditional import, reaches none of `dart:ffi`, `package:opencv_dart`, `package:dartcv4`, `package:flutter_onnxruntime`, `package:drift/native.dart`, `package:sqlite3`, `package:in_app_purchase*`; (c) every `*_web.dart` stub has its native twin. No CI job builds the web (Question 3) | A cheap check that keeps later plans from breaking the web build unnoticed, without a new CI job | isaqb check |
| 13 | ADR | **ADR-0040 "The stage also runs in a browser"**: the second composition root (Decision 2), the conditional-import rule for native adapters (Decision 3), the guard (Decision 12), no web version of the app. Written in T6 with the spike's numbers; accepted with the PR's merge (Question 1) | A structure rule later plans must follow | isaqb check |
| 14 | Budget and disk | 0 USD. Before every build and test run `df -g .`: below 10.5 GB free, clean `build/` of this worktree first; still below: stop (S4). The OpenCV host build may be cloned from the main checkout (`cp -c -R ../kritzel-theater/.dart_tool/hooks_runner .dart_tool/`, an APFS clone) instead of built again | 14 GB free while planning | coordinator |

### Inputs are read before they are trusted (owner rule)
The bundle builder takes a story only if all of this holds, and fails loudly otherwise:
- its run file is under `claude-judges-2026-12-29/runs/` or `claude-direct-2026-12-29/runs/` and is named in
  `five-inputs.key.json`; its `input` is one of the folder names in `test/fixtures/drawings/photos/`;
- it is `valid`, decodes with `decodeStory` and passes `validateScript`;
- every figure and screen it names resolves to that made-up drawing.

T3 reads the 24 inputs first (cast, names, language, audience, wish) and writes the table of what is bundled into
the evaluation. Nothing under `samples*`, `story-quality/real` or `test-pack/real-archive` is opened.

### Stop conditions
- **S1** The cut needs more than Decision 4 allows. Report the list; no partial seams are pushed.
- **S2** The stage compiles but cannot be made to draw without changing stage code. Record what fails, deliver the
  evaluation with the fallback (screen recordings from the simulator's story player) as the recommendation.
- **S3** A new dependency outside the licence allowlist, or any package not already in the root lockfile other than
  `web` and `flutter_web_plugins`: the owner decides.
- **S4** Disk below 10 GB free after cleaning.
- **S5** Anything that would send story text, pictures or any request to another server.

## Tasks
Each task ends with a line in "Execution notes" and a commit on the branch (Conventional Commits; scope `webstage`
for the new folder, the module's scope for a seam, `docs` for docs; no `Co-Authored-By`, no `Claude-Session`).

### T1 — Prove the blocker (no change to `lib/`)
- Worktree and branch; `flutter pub get`; scaffold `webplayer/webstage/` (`flutter create --platforms web
  --project-name kritzel_web_stage .`, then pared down: `pubspec.yaml` with the path dependency, `web/index.html`,
  `lib/main.dart` showing a `TheaterScreen` with an empty `TheaterImages`; SPDX headers; `analysis_options.yaml`).
- Root `analysis_options.yaml`: exclude `webplayer/**` (the package is analyzed by its own `flutter analyze`).
- `flutter build web` in the package: record every error (library, file, import path) in the notes, for dart2js and
  once with `--wasm`. Note whether the OpenCV build hook runs for a web build.
- Check: the error list matches or corrects the 19 files of "Repository and architecture"; root `flutter analyze`
  clean.

### T2 — The seams and the guard
- The conditional imports of Decision 3 within Decision 4's limit, part by part, lowest cut first; a stub
  `*_web.dart` per cut; `decodeStory` through the barrel (Decision 5).
- `test/architecture/web_stage_guard_test.dart` (Decision 12).
- Assets under the app's own keys: `scripts/build_web_stage.py` copies `assets/theater/looks/`, the three shaders
  and the fonts the stage and captions use into the package (git-ignored), declared in its `pubspec.yaml`.
- Check, repository root: `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`,
  `flutter test`, `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, all as before the change;
  in `webplayer/webstage`: `flutter analyze` and `flutter build web` succeed.
- Stop: S1, S3.

### T3 — The bundle, built on the host
- `test/eval/web_stage/web_stage_bundle_test.dart` (opt-in like the other evals: `KRITZEL_WEB_STAGE_BUNDLE=1`,
  `KRITZEL_EVALDATA=<path>`; a dry-run test on a committed test story runs in `flutter test`). It applies the input
  rules above, builds the made-up drawings' libraries the way the clean-inputs harness does
  (`test/eval/story_quality/clean_inputs.dart`, `test/eval/story_inputs.dart`, `tool/sample_stories/sample_build.dart`'s
  `SampleLibraries`), and asks the app's own `TheaterImages` (`theaterImagesProvider`'s implementation in
  `lib/features/theater/performance/presentation/stage_theater_images.dart`) for everything each story's stage will
  ask: `figure`, `drawing`, `palette`, `lights`, `clouds`, `picture`, `setting`. It writes the answers as data packs
  and `index.json` (per story: id, input, writer, judges' place, title, language, audience, file) into
  `build/web_stage/site/data/`.
- Check: the dry run in `flutter test`; the real run lists every bundled and every refused story with the reason;
  the table of inputs in the evaluation's draft.

### T4 — The player
- `webplayer/webstage/lib/`: `FetchedBundleImages implements TheaterImages` (same-origin `fetch`, relative URLs),
  `BrowserVoice` (Decision 6), the story list (grouped by input, a play button each, sound switch, German and
  English through `AppLocalizations` where a string exists, otherwise plain English: a developer page), the bench
  mode (Decision 9). `TheaterScreen` gets `cueStyle`, `captionStyle`, `effectsLook`, `weatherLooks`, `audience`
  and `detail` explicitly, so no preferences are read (a sandboxed frame may refuse `localStorage`).
- `scripts/build_web_stage.py` (`--check` runs its self-test): copy assets, build with Decision 10's flags, make
  the base address relative, prune the app package's assets, check the file and size limits, write
  `build/web_stage/publish.json` (`[{"as": "<served path>", "path": "<absolute path>"}]`).
  `scripts/serve_web_stage.py`: the local server of Decision 9, serving the site under `/s/webstage/`.
- Tests in the package (`flutter test` there, VM): the list from a fake index, a refused story's message,
  `FetchedBundleImages` against a fake fetch.
- Check: acceptance 2 by hand in Chrome and Safari; screenshots into `build/web_stage/shots/`. Up to six small
  ones may be committed under `docs/evaluations/web-stage/` (Question 5: they show made-up drawings and eval stories
  only); the rest stay local.
- Stop: S2, S5.

### T5 — Measure
- Decision 9 in both browsers, each story twice; load size (site total, and transferred bytes of the first load from
  the resource list); acceptance 3 from the same list. The desk check of the ONNX voices (Decision 6).
- Check: the result files exist and a second run is within 15 % on the mean frame interval.

### T6 — Write up
- `docs/evaluations/web-stage.md`, `docs/evaluations/index.md`; `docs/architecture/adr/0040-the-stage-also-runs-in-a-browser.md`
  and the ADR index; `docs/architecture/architecture.md` (§4 or §5 "outside the modules", §9: the web stage as a
  second composition root; §7 if it has a deployment view); the module pages whose provider files changed, one line
  each on the web twin; `CLAUDE.md` ("Outside the modules", "Build & test": the two scripts, the commit scope
  `webstage`); `TASKS.md` (this line ticked with the links; follow-ups under M5: the website decision of Decision 11,
  a CI build job if the owner wants one); `docs/log.md`. `document-with-okf` as the impact check.
- Check: the OKF validator (`.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`), the boundary
  check.

### T7 — Deliver
- Local gates of T2 once more; in `webplayer/webstage`: `flutter analyze`, `flutter test`,
  `very_good packages check licenses` with the allowlist of `scripts/check_licenses.sh`.
- Push, a PR (description from `pr-summary`: delivered, decisions, deviations, checks, the numbers, what is pending),
  `/code-review` at medium effort with confirmed findings fixed, CI green (the PR touches `lib/`, so the Android
  device jobs run).
- **Hand back to the coordinator before the merge** with: the PR, the path of `build/web_stage/site/`,
  `publish.json`, the file count and sizes. The coordinator publishes the private artifact and returns whether it
  loads (console errors included); the executor adds that to the evaluation in the same push as any review fix, then
  merges with a merge commit, deletes the branch, removes the worktree and writes the `Done` line.
- If the artifact refuses scripts or WebAssembly: recorded as the finding; the owner gets the local page
  (`python3 scripts/serve_web_stage.py`) and the recommendation of S2's fallback for sharing.

## Verification
| Acceptance | Check |
| --- | --- |
| 1 builds, app unchanged | T2's gates; the PR's `checks` and `platform` |
| 2 plays in Chrome and Safari | by hand on this Mac (T4), listed per stage part in the evaluation |
| 3 no outside request | the resource list of the bench result (T5) |
| 4 numbers | `build/web_stage/results/*.json`, quoted in the evaluation with the commands |
| 5 hand-over | `publish.json` within Decision 10's limits (`build_web_stage.py` fails otherwise) |

Not covered: no CI job builds the web stage (the guard test covers its import rule only); no device or emulator; the
artifact check is the coordinator's.

## Authority
- **Edits:** `webplayer/webstage/**` (new); `lib/features/**/data/**` and the provider files named above, within
  Decision 4; `lib/features/stories/library/library.dart`, `lib/features/stories/stories.dart` (one export);
  `test/architecture/web_stage_guard_test.dart`, `test/eval/web_stage/**`; `scripts/build_web_stage.py`,
  `scripts/serve_web_stage.py`; `analysis_options.yaml`, `.gitignore`; the docs of T6; adjacent tests and generated
  files.
- **Reads outside the repository:** `../kritzel-theater-evaldata/claude-judges-2026-12-29/` and
  `claude-direct-2026-12-29/` only; `../kritzel-theater/.dart_tool/hooks_runner` (clone).
- **Local runs:** the builds and tests named in the tasks; a local server on `127.0.0.1`; Chrome and Safari opened
  on local addresses. `flutter pub get` in the new package (downloads only packages the lockfile already pins,
  S3 otherwise).
- **VCS:** worktree, branch `spike/web-stage`, commits, push, PR, merge commit after green CI and the coordinator's
  artifact answer; branch and worktree removed.
- **Not allowed:** AI requests, any spend, emulators or devices, a deploy, publishing the artifact, changes to
  `website/`, repository settings, committing built or eval data.
- **Blocking questions:** none for the executor once the owner has answered or said "as recommended".

## Questions for the owner
1. **Its own small package, and the adapter change merged to `main`?** The player becomes its own Flutter package in
   `webplayer/webstage/` that uses the app's code; about 15 of the app's wiring files get a "native here, stub on the
   web" switch, which changes nothing on phones and tablets and is covered by all tests. *Recommended: yes, merge once
   green (ADR-0040).* The alternative, keeping it on a branch until you have seen the page, lets it go stale within
   days at the current pace.
2. **Which stories on the page?** *Recommended: all five writers' stories on the 24 inputs, grouped by input, the
   judges' favourite on top.* Alternative: only the 24 favourites (a shorter list, no comparing).
3. **A CI job that builds the web player on every pull request?** *Recommended: not yet.* A guard test in the
   existing test run keeps the import rule; a build job (a few minutes on Linux) follows only if the player goes on
   the website.
4. **Voices:** *Recommended: the browser's own voice, only voices that speak on the computer itself, with a sound
   switch; captions only where the browser has no such voice.* They will sound different in Chrome and Safari and
   worse than the app's own voices.
5. **Pictures in the report:** may up to six small screenshots of the web stage (made-up drawings, eval stories) be
   committed under `docs/evaluations/web-stage/`? *Recommended: yes*; the stories and sprites themselves stay local.

## Execution notes (nonbinding)
- 2026-12-30: plan written (revision 1), static import check done while planning; isaqb check: see Decisions 2, 3, 5,
  12 and 13. Not approved yet.
