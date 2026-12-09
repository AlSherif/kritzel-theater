# Tasks

Open work for Kritzel-Theater. Plan and reasons: `FIRST_DRAFT.md`. Tick boxes as work is done; add new tasks under
the right milestone. Keep it short: one line per task.

## Now / before M0
The open items here are postponed until before the beta (owner, 2026-12-08).
- [x] Rename folder `agpl-mobile-app` → `kritzel-theater`
- [x] Decide GitHub repo visibility: public (Q13, confirmed 2026-12-07)
- [x] Register `kritzeltheater.app` (main)
- [ ] Register the redirect domains: `kritzeltheater.com` (Cloudflare), `kritzeltheater.de` + `kritzel-theater.de` (INWX/Namecheap)
- [ ] Trademark search: DPMAregister, EUIPO/TMview, classes 9/41/42
- [ ] Search App Store + Play Store for the name
- [x] Pick a CLA (text + CLA bot) before the first outside PR: Harmony CLA in `cla/`, CLA Assistant Lite
- [ ] Lawyer review of the CLA (outbound "no commitment" + statement of intent in `CONTRIBUTING.md`)
- [x] Set up `hello@kritzeltheater.app` (Cloudflare Email Routing)

## Foundation (before M0 coding)
- [x] `git init` locally (no remote yet) and commit the planning files (`CLAUDE.md`, `TASKS.md`, `FIRST_DRAFT.md`, `BRAINSTORM.md`)
- [x] Architecture design with `isaqb-software-architect` (input: `FIRST_DRAFT.md`): module layout as an ADR, `docs/` bundle with architecture document and ADRs, lean scaffold, boundary check, "Project specifics" in `CLAUDE.md`
- [x] Install the Flutter SDK (owner), when the scaffold or the first tests need it
- [x] Owner review of ADR-0002 to ADR-0005 (`docs/architecture/adr/`); set them to accepted or change them
- [x] Decide: hand-written OpenRouter client vs. the CLAUDE.md "generated clients" rule (ADR-0005)
- [x] Decide: naming sends the cropped paper area (Q7), not "the photo" (FIRST_DRAFT decision 2); align the wording
- [x] Validate the docs bundle with the `validate` skill (`.venv` with PyYAML)

## M0 Setup
- [x] Public repo https://github.com/AlSherif/kritzel-theater: secret scanning + push protection, Dependabot, private vulnerability reporting, rulesets for `main` (required CI, admin bypass) and `cla-signatures`
- [x] Optional: issue and pull request templates (GitHub community profile)
- [x] Explore: direct commits of working states to `main` instead of PRs. Decided 2026-12-08: PRs stay (batch pipeline, code review and platform tests run on PRs; admin bypass for emergencies)
- [x] `flutter create --platforms android,ios .` in the existing scaffold (app id `app.kritzeltheater.kritzel_theater`)
- [x] AGPL-3.0 `LICENSE` + SPDX headers (`scripts/check_spdx.py`)
- [x] Lints (`analysis_options.yaml`, flutter_lints)
- [x] GitHub Actions: format, `flutter analyze`, `flutter test`, boundary check, SPDX check
- [x] Dependency licence check in CI (`scripts/check_licenses.sh`, very_good_cli; no copyleft)
- [x] Network guard test: fail when `package:http` / `dart:io` HTTP is imported outside `ai_access/data`
- [x] i18n setup (DE + EN)
- [x] Fill in "Build & test" in `CLAUDE.md`
- [x] README, CONTRIBUTING (CLA), SECURITY, CODE_OF_CONDUCT (Contributor Covenant 3.0), Dependabot, CLA workflow
- [x] Update `BRAINSTORM.md` with the decisions from `FIRST_DRAFT.md`
- [x] Owner: add the platform jobs as required status checks in the `main` ruleset (done 2026-12-08)
- [x] Skip the device tests for docs-only PRs (they now wait ~35 min for required checks): one aggregate required check that passes when the tests pass or are skipped; needs the owner to swap the six required checks for it — job `platform` in `platform.yml` ([plan](docs/plans/theater-hardening.md), T7); the owner replaced the six required checks with `platform` (2026-12-08)
- [x] Spare the macOS runners (capacity): iOS per pull request = phone only; iOS tablet and simulator build for native changes, nightly on `main` (failure opens an issue) and on demand; delete pull-request caches on close, since the 10 GB cache budget evicted main's native caches (owner, 2026-12-08)
- [ ] If macOS queues still block merges: iOS tests only for native changes and nightly (owner, 2026-12-08: scale back further if needed)
- [x] Owner: allow the CLA workflow's `pull_request_target` trigger (done 2026-12-08). GitHub blocks it in public repositories by default (Actions event policy), which caused the `startup_failure` on every PR: Settings → Actions → Policies → new policy, enforcement active, scoped to `.github/workflows/cla.yml`, Restrict events: allow `pull_request_target` (and `issue_comment`). Needed before the first outside PR

## M1 Script + player (no AI)
- [x] Script model in `story_script` (cast, scenes, sealed timeline steps, media references) + validation (caps from Q8, role references) — [plan](docs/plans/script-model.md)
- [x] `Story` + sealed `StoryContent` (`ScriptedStory`) in `stories`; storage format v1 codec + JSON Schema + good/bad fixtures — [plan](docs/plans/story-storage-format.md)
- [x] Platform tests in GitHub Actions (iOS simulator + Android emulator, phone + tablet, screenshots, debug builds) — [plan](docs/plans/platform-ci.md)
- [x] Device toolchain on the owner's Mac (Xcode + CocoaPods; Android Studio later) and a first local simulator run — the owner ran the sample show in the iOS simulator on 2026-12-08 (Xcode 27 replaced the Simulator app with Device Hub); CocoaPods integration committed ([plan](docs/plans/theater-hardening.md), T6)
- [x] Owner: watch the sample show on a real iPhone (done 2026-12-08, crayon drawings, voice, scenery, replay, close)
- [ ] Owner: watch the sample show on a real Android phone (debug APK from a Platform run on `main`): voice in the app language, scenery, replay, close
- [x] CI format check also covers `integration_test/` and `test_driver/` (`ci.yml` and the `CLAUDE.md` command list check only `lib` and `test`) → [plan](docs/plans/demo-drawings.md)
- [x] Hand-written sample script with placeholder sprites — [plan](docs/plans/flame-player.md)
- [x] Flame player: enter/exit, move, bounce/wiggle/spin/flip/scale, parallel (`together`) groups, scene change, captions — [plan](docs/plans/flame-player.md)
- [x] Player: backdrops (image, canvas with items), scene transitions (cut, fade, curtain, pan with carry-over), scrolling travel — [plan](docs/plans/player-scenery.md)
- [x] Timeline runner synced to `flutter_tts` (unit tests with a fake TTS) — [plan](docs/plans/timeline-runner.md)
- [x] Stage scales to phone + tablet (fixed aspect, letterbox) — [plan](docs/plans/flame-player.md)
- [x] Demo drawings for the sample show (meadow backdrop, cast figures), so its image backdrop shows a drawing instead of plain paper → [plan](docs/plans/demo-drawings.md)
- [x] Theater memory: decode drawings per scene instead of all up front; skip drawing off-screen travel views ([plan](docs/plans/theater-hardening.md))
- [x] Theater test hook (`@visibleForTesting`) through the barrel, so integration tests stop importing `theater_game.dart` ([plan](docs/plans/theater-hardening.md))
- [x] Root cause of the intermittent iOS simulator launch hang in CI (no VM Service URL; the runner's guard resets and retries) — a race in the Flutter tool: its simulator `log stream` starts after the app's one-time VM service line ([plan](docs/plans/theater-hardening.md), [log](docs/log.md)); the guard stays
- [ ] CI: remove `.github/scripts/ios_settle.sh` (theater-hardening experiment 2 did not prevent the launch hang) or replace it with something that addresses the log-stream race

## M2 Capture & extract
- [x] Camera/gallery + paper crop ([plan](docs/plans/drawing-capture.md))
- [x] Several drawings per session: scan more than one drawing; the library keeps the elements of all of them ([plan](docs/plans/drawing-capture.md))
- [ ] Move the scan-session rules (photo queue, discard after each step, skip/save/unreadable) from `ScanScreen` into a session controller in `drawings` with unit tests (code review of drawing-capture)
- [ ] Paper finding on real photos: `animals-in-enclosures` (thin table strip) falls back to the inset; tune with the owner in the refinement session (found in drawing-capture)
- [x] CV segmentation (opencv_dart) → transparent sprites + bounding boxes ([plan](docs/plans/figure-segmentation.md))
- [x] Split touching or overlapping figures automatically (distance transform + watershed); the review shows the split ([plan](docs/plans/figure-segmentation.md); the badge comes with figure-review)
- [x] Review screen: merge/split candidates, brush/lasso mask fixes ([plan](docs/plans/figure-review.md))
- [x] Detailed edge editing in the review: zoom, brush add/erase, cut line to split, "refine edge" snapping (OpenCV GrabCut) ([plan](docs/plans/figure-review.md))
- [x] Role assignment UI: actor / prop / background element, can speak; offline pre-sort by size and position, user decides ([plan](docs/plans/figure-review.md))
- [x] Save sprites to library (drift) — store: plan [drawing-library](docs/plans/drawing-library.md); review: plan [figure-review](docs/plans/figure-review.md)
- [ ] Review: leaving with unsaved changes asks first (back and system back close the review without a prompt today; found in figure-review)
- [ ] Review: masks are edited at ≤ 1024 px and scaled up nearest-neighbour on save, so sprite edges of a 2048 px drawing step in 2 px; smooth the edge (or refine at full size) on save (found in figure-review)
- [ ] Review: cut, brush and lasso run on the UI isolate over working-size masks (up to 1024 × 1024); move them off the UI isolate or onto the figure's box if mid-range phones stutter (code review of figure-review)
- [ ] Real photos README: once `cat-by-tree-sideways` is turned upright, the grey pencil "trunk" lies under the cat like ground and is what the cat merges with; check the description with the owner in the refinement session (found in figure-review)
- [x] Backdrop from a whole scanned drawing (`DrawingRef` lookup in `drawings`) — [plan](docs/plans/backdrops-and-preview.md)
- [x] Backdrop with the actors removed: fill cut-out areas (paper colour or OpenCV inpaint), stored as a derived drawing — [plan](docs/plans/backdrops-and-preview.md)
- [x] Backdrop composer: several backdrops from different subsets of background elements (e.g. 9 elements → 2 scenes), auto layout + drag — [plan](docs/plans/backdrops-and-preview.md)
- [x] Keep the cropped scan as the original (never overwritten) and rebuild its setup: reopen a drawing as a scene (actor-free backdrop + figures at their original places), drop in figures from other drawings — [plan](docs/plans/backdrops-and-preview.md)
- [x] Owner: photos of real paper drawings for `test/fixtures/drawings/` (6 provided 2026-12-08, in `test/fixtures/drawings/real/` with expected results)
- [ ] Segmentation refinement with the owner on the real photos: add approximate actor boxes or masks, tune thresholds, make the README's "ideal"/"acceptable" lines pass criteria, manual test on a phone and a tablet (after the M2 batch)
- [ ] Theater: a cast member's starting size (`Placement` has no scale, so the original setup grows/shrinks figures with a `ScaleStep` at the start, limited to 0.5–2.0) and figures drawn facing left (the theater assumes sprites face right when it turns them on moves) — found in [backdrops-and-preview](docs/plans/backdrops-and-preview.md)
- [ ] Review canvas repaints every outline on every rebuild (`shouldRepaint` compares a fresh `Set` from `ReviewSession.selected`; use `setEquals`) — code review of [backdrops-and-preview](docs/plans/backdrops-and-preview.md), code from figure-review
- [ ] Composer: a layout may hold 24 items but a script canvas only 12 (the front 12 are played); align the limits or warn in the composer — found in [backdrops-and-preview](docs/plans/backdrops-and-preview.md)
- [ ] Segmentation: a figure that touches three or more sheet borders (e.g. a big figure filling the page) is dropped as border junk; keep it when it is large and not edge-shaped (code review of figure-segmentation, kept as the plan's rule)
- [ ] Android integration screenshots show images blank (converted surface; `scan-library` thumbnails and `segmentation-*`): find a capture that includes images, or document the gap (found in figure-segmentation)
- [x] Segmentation tests on `test/fixtures/drawings/` ([plan](docs/plans/figure-segmentation.md): synthetic set with the quality bar; real photos as smoke tests)
- [ ] Use the figure's recorded facing when placing sprites (theater assumes right-facing)
- [ ] Drawing thumbnails as JPEG once OpenCV `imgcodecs` is in (the library stores PNG thumbnails: `dart:ui` has no JPEG encoder; found in drawing-library)
- [x] Voice quality, stage 1: the best installed on-device voice per language (never a network voice), voice picker with preview and tempo, how to install better free voices — [plan](docs/plans/voice-quality.md)

## M3 OpenRouter + classify
- [ ] Connect OpenRouter (OAuth PKCE, paste-a-key fallback, secure storage)
- [ ] Parent consent before first upload; `data_collection: deny`
- [ ] Vision classification with structured JSON; editable labels and names
- [ ] Same call also suggests theme(s) and drawing style (extra JSON fields, no extra upload)
- [ ] AI pre-fills the role assignment from M2 (actor / prop / background element, can speak); the user corrects

## M4 Story generation
- [ ] Prompt screen: text + mic (on-device speech-to-text, DE/EN) + simple script mode
- [ ] Roles from the prompt ("the castle is background, the bush can speak") → shown as editable role choices before writing
- [ ] Story model builds backdrops from the drawing's non-actor parts (actor-free drawing or canvas with scenery cut-outs)
- [ ] Story from several drawings: the user picks drawings or elements; the story uses actors and background elements from all of them
- [ ] Backdrop subsets per scene from the prompt ("castle and tree in scene 1, the lake in scene 2") or the AI's best guess
- [ ] `ScriptAuthor` port + LLM adapter (own LLM format and schema) → validated script, auto-repair / re-ask on errors
- [ ] Regenerate story or one scene, edit line text, swap figure↔role
- [ ] Story store: save/load stories in `stories.sqlite` (drift) through the storage codec, `validateScript` before save
- [ ] Record a line in place (first and most important part of recorded lines): in a saved story's script, tap a `say` line → its text is shown large → record, listen, re-record or delete; the recording plays instead of TTS at that point, every other line stays TTS. Recordings stay on the device. Needs: the script line gets an optional recording reference (`story_script` + storage format bump + migration), an ADR on who owns the audio files (proposal: `stories`) and how the theater plays them (a clip port next to `TheaterImages`), microphone permission, one internal format (AAC in `.m4a`, mono)
- [ ] Story card shows its source drawing as thumbnail ("this is the picture, here is your story"): the story keeps its source drawing ids (storage format bump + migration)

## M5 Family polish + private beta
- [ ] Parent gate, kid-safe prompt + output check
- [ ] "Surprise me": story from just a drawing, no prompt (roles from classification, theme from elements + style)
- [ ] Backdrop library: own/CC0 crayon-style backdrops and travel tiles, tagged by theme, picked by the story model; setting to allow it
- [ ] AI-generated backdrops from theme + style text (no drawing upload): parent setting, off by default, cost shown — after the evaluation
- [ ] Per-character voices
- [ ] Player pause/resume (TTS pause support differs per platform)
- [ ] Audio snippets: a story's (or family's) list of recorded snippets; use an existing snippet for a line or add a line that is only a snippet ("actor 1 plays snippet xyz, then actor 2 says …"); record a snippet with or without a text
- [ ] Import audio files (e.g. m4a, mp3, wav, ogg/opus) as snippets, converted to the internal format with the platform's own decoders (AVFoundation, MediaCodec); no ffmpeg (LGPL/GPL builds conflict with the licence rules)
- [ ] Share/import `.story` bundle (including recorded lines, behind the parent gate: they are the child's voice)
- [ ] About screen with AGPL source link
- [ ] F-Droid build: compile SQLite from source in the `sqlite3` package's build hook instead of its hash-checked prebuilt download (found in drawing-library)
- [ ] F-Droid build: pre-fetch the OpenCV and KleidiCV sources that the `dartcv4` build hook downloads during the build (ADR-0008, found in drawing-capture)
- [ ] Live camera preview with the paper outline (`camera` plugin) instead of the system camera (drawing-capture non-goal)
- [ ] UI design system from the chosen direction (before the beta): theme tokens (paper colours, crayon palette), crayon-drawn components (wobbly outlines from the shared crayon painter, moved from `lib/app/demo` to `lib/core`), hand-lettered headings, motion and sound rules, reduced-motion support; golden tests at phone and tablet sizes
- [ ] Apply the design to every screen, with the signature touches the owner picks (ideas in FIRST_DRAFT.md, "UI design")
- [ ] Website, stage 2 (after the UI design): the page in the app's look (paper, crayon outlines, the child's figures as decoration), screenshots or a short clip of a show, store badges once the app is listed
- [ ] Website, stage 1 (before the beta): a minimal static page at `kritzeltheater.app` in German and English with what the app does, the privacy policy, the imprint (Impressum) and a support contact (the store listings need a privacy policy and support URL; Play asks for one because of the camera permission); built from the repo with GitHub Actions and served by GitHub Pages (free, no new account); no trackers, no cookies, no external fonts or scripts. Owner steps: enable Pages, set the DNS records at the registrar, have the privacy policy and imprint checked
- [ ] TestFlight + Play internal testing for a few families

## M6 Figure animation & transformation (after the research)
- [ ] ADR: figure representation for animation (raster mesh, vector or hybrid), owner `drawings`
- [ ] Find figure parts and joints (CV split, family marks joints, or LLM suggests parts with CV masks)
- [ ] Mesh deformation in the player (`drawVertices`): squash/stretch, bend, limb swing
- [ ] Transformation: "turns into" (cross-fade/puff effect first, morphing if the research supports it)
- [ ] New timeline steps (poses, transform) in `story_script` + storage format version bump with migration + LLM format

## Evaluations (alongside, not blocking)
- [ ] UI design exploration with Claude Design (alongside M3/M4, after the M2 batch): mood board and two or three directions for the hand-made look (paper, crayon, cut-outs, theater), clickable prototypes of the key screens (home, scan, review, library, voice settings, theater); the owner picks a direction, which becomes the plan for the M5 design work
- [ ] Cost-effectiveness of local / own-server models
- [ ] Animated Drawings spike (limb animation)
- [ ] Research figure animation & transformation: raster mesh deformation vs vectorization (VTracer) vs hybrid, licences, on-device performance on real drawings (FIRST_DRAFT brainstorm, 2026-12-08)
- [ ] Video generation (parked)
- [ ] Own neural voice on device (voice quality, stage 2): Piper voices via `sherpa_onnx` (Apache-2.0; German voice "Thorsten" CC0, English voices' dataset licences to check): sound, size (~60 MB per voice, bundled or downloaded; a download is a new network access outside `ai_access`), speed on older devices, sync with the stage, F-Droid build (prebuilt native libraries). **When:** right after the M2 batch, before M3 planning; it must be done before the ADR for recorded lines in M4, because both decide how the theater plays audio
- [ ] AI-generated backdrops: OpenRouter image models, cost per image, style match with kids' drawings, kid safety
- [ ] Tap-to-segment on device: MobileSAM / EfficientSAM / SAM 2 tiny (Apache-2.0 weights) via ONNX Runtime: size, speed, quality on kids' drawings, F-Droid build; Apple Vision instance masks (iOS 17+)
