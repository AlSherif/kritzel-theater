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
- [x] iOS tests only for native changes and nightly (owner, 2026-12-09: the macOS queues kept blocking merges)
- [x] Owner: allow the CLA workflow's `pull_request_target` trigger (done 2026-12-08). GitHub blocks it in public repositories by default (Actions event policy), which caused the `startup_failure` on every PR: Settings → Actions → Policies → new policy, enforcement active, scoped to `.github/workflows/cla.yml`, Restrict events: allow `pull_request_target` (and `issue_comment`). Needed before the first outside PR

## M1 Script + player (no AI)
- [x] Script model in `story_script` (cast, scenes, sealed timeline steps, media references) + validation (caps from Q8, role references) — [plan](docs/plans/script-model.md)
- [x] `Story` + sealed `StoryContent` (`ScriptedStory`) in `stories`; storage format v1 codec + JSON Schema + good/bad fixtures — [plan](docs/plans/story-storage-format.md)
- [x] Platform tests in GitHub Actions (iOS simulator + Android emulator, phone + tablet, screenshots, debug builds) — [plan](docs/plans/platform-ci.md)
- [x] Device toolchain on the owner's Mac (Xcode + CocoaPods; Android Studio later) and a first local simulator run — the owner ran the sample show in the iOS simulator on 2026-12-08 (Xcode 27 replaced the Simulator app with Device Hub); CocoaPods integration committed ([plan](docs/plans/theater-hardening.md), T6)
- [x] Owner: watch the sample show on a real iPhone (done 2026-12-08, crayon drawings, voice, scenery, replay, close)
- [x] Owner: watch the sample show on Android (done 2026-12-09 in the emulator; a real phone is optional): voice in the app language, scenery, replay, close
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
- [x] Paper finding on real photos: `animals-in-enclosures` (thin table strip) falls back to the inset; tune with the owner in the refinement session (found in drawing-capture) → [plan](docs/plans/segmentation-refinement.md)
- [x] CV segmentation (opencv_dart) → transparent sprites + bounding boxes ([plan](docs/plans/figure-segmentation.md))
- [x] Split touching or overlapping figures automatically (distance transform + watershed); the review shows the split ([plan](docs/plans/figure-segmentation.md); the badge comes with figure-review)
- [x] Review screen: merge/split candidates, brush/lasso mask fixes ([plan](docs/plans/figure-review.md))
- [x] Detailed edge editing in the review: zoom, brush add/erase, cut line to split, "refine edge" snapping (OpenCV GrabCut) ([plan](docs/plans/figure-review.md))
- [x] Role assignment UI: actor / prop / background element, can speak; offline pre-sort by size and position, user decides ([plan](docs/plans/figure-review.md))
- [x] Save sprites to library (drift) — store: plan [drawing-library](docs/plans/drawing-library.md); review: plan [figure-review](docs/plans/figure-review.md)
- [x] Review: leaving with unsaved changes asks first (back and system back close the review without a prompt today; found in figure-review) → [plan](docs/plans/review-removed-parts.md)
- [x] Review: masks are edited at ≤ 1024 px and scaled up nearest-neighbour on save, so sprite edges of a 2048 px drawing step in 2 px; smooth the edge (or refine at full size) on save (found in figure-review) → [plan](docs/plans/review-removed-parts.md)
- [ ] Review: cut, brush and lasso run on the UI isolate over working-size masks (up to 1024 × 1024); move them off the UI isolate or onto the figure's box if mid-range phones stutter (code review of figure-review)
- [x] Real photos README: once `cat-by-tree-sideways` is turned upright, the grey pencil "trunk" lies under the cat like ground and is what the cat merges with; check the description with the owner in the refinement session (found in figure-review) → [plan](docs/plans/segmentation-refinement.md)
- [x] Backdrop from a whole scanned drawing (`DrawingRef` lookup in `drawings`) — [plan](docs/plans/backdrops-and-preview.md)
- [x] Backdrop with the actors removed: fill cut-out areas (paper colour or OpenCV inpaint), stored as a derived drawing — [plan](docs/plans/backdrops-and-preview.md)
- [x] Backdrop composer: several backdrops from different subsets of background elements (e.g. 9 elements → 2 scenes), auto layout + drag — [plan](docs/plans/backdrops-and-preview.md)
- [x] Keep the cropped scan as the original (never overwritten) and rebuild its setup: reopen a drawing as a scene (actor-free backdrop + figures at their original places), drop in figures from other drawings — [plan](docs/plans/backdrops-and-preview.md)
- [x] Owner: photos of real paper drawings for `test/fixtures/drawings/` (6 provided 2026-12-08, in `test/fixtures/drawings/real/` with expected results)
- [x] Owner: M2 acceptance on an iPhone and the Android emulator (2026-12-09): scan, review, backdrops, try on stage and voices work; cutting out is weak where lines run into each other (see FIRST_DRAFT.md, "Owner feedback after the M2 batch")
- [x] Check the reported difference in the cut-out options between iOS and Android: only the layout by screen size (roles as a side panel or a bottom sheet), as intended (owner, 2026-12-09)
- [x] Segmentation refinement with the owner on the real photos: add approximate actor boxes or masks, tune thresholds, make the README's "ideal"/"acceptable" lines pass criteria, manual test on a phone (after the M2 batch) → [plan](docs/plans/segmentation-refinement.md) (owner's phone check and ground-truth confirmation pending)
- [ ] Theater: a cast member's starting size (`Placement` has no scale, so the original setup grows/shrinks figures with a `ScaleStep` at the start, limited to 0.5–2.0; needs a script format change) — found in [backdrops-and-preview](docs/plans/backdrops-and-preview.md); figures drawn facing left are solved by [figure-orientation](docs/plans/figure-orientation.md)
- [ ] Theater: a figure drawn from above that stands without moving (a placement, an original setup, a backdrop item) points right or left, not as drawn, because the script's `Facing` has no "as drawn" (ADR-0012, consequences); an original setup's boat drawn pointing up shows turned until it moves. Options: an "as drawn" look in the script (format change) or a heading in `Placement`/`BackdropItem` — found in [figure-orientation](docs/plans/figure-orientation.md)
- [x] Review canvas repaints every outline on every rebuild (`shouldRepaint` compares a fresh `Set` from `ReviewSession.selected`; use `setEquals`) — code review of [backdrops-and-preview](docs/plans/backdrops-and-preview.md), code from figure-review → [plan](docs/plans/review-removed-parts.md)
- [x] Composer: a layout may hold 24 items but a script canvas only 12 (the front 12 are played); align the limits or warn in the composer — found in [backdrops-and-preview](docs/plans/backdrops-and-preview.md) → [plan](docs/plans/saved-backdrops.md) (saved backdrops play as a flattened image)
- [x] Segmentation: a figure that touches three or more sheet borders (e.g. a big figure filling the page) is dropped as border junk; keep it when it is large and not edge-shaped (code review of figure-segmentation, kept as the plan's rule) → [plan](docs/plans/segmentation-refinement.md)
- [ ] Android integration screenshots show images blank (converted surface; `scan-library` thumbnails and `segmentation-*`): find a capture that includes images, or document the gap (found in figure-segmentation)
- [x] Segmentation tests on `test/fixtures/drawings/` ([plan](docs/plans/figure-segmentation.md): synthetic set with the quality bar; real photos as smoke tests)
- [ ] Drawing thumbnails as JPEG once OpenCV `imgcodecs` is in (the library stores PNG thumbnails: `dart:ui` has no JPEG encoder; found in drawing-library)
- [x] Voice quality, stage 1: the best installed on-device voice per language (never a network voice), voice picker with preview and tempo, how to install better free voices — [plan](docs/plans/voice-quality.md)
- [x] Voice settings: a short hint on how to install premium voices, always shown (today the card appears only when the automatic pick is below "enhanced"); the system voices stay until the clean neural voice (owner, 2026-12-10) → [plan](docs/plans/speaker-cues.md)

## M2.5 Figure model & library (owner feedback 2026-12-09, before M3)
Details and reasons: FIRST_DRAFT.md, "Owner feedback after the M2 batch" and "Owner feedback, part 2". Comes before M3 so the AI scan fills a model that is ready for it. Planned as the M2.5 batch (2026-12-10; order in CLAUDE.md once approved).
- [x] Speaker cues v1 (as soon as possible, no AI needed): while a `say` line plays, its speaker gets a cue: outline glow, wiggle, spotlight (others dim), breathing or a hop; captions as a bottom band or a speech bubble; both chosen in app settings next to the voice settings with a live preview (owner, 2026-12-09); narrator: a gentle vignette or nothing; theater code only, no script format change — [plan](docs/plans/speaker-cues.md)
- [x] Review: a part erased or cut away from a figure becomes a figure of its own (above a minimum size) instead of being thrown away, so it can be joined with other parts — [plan](docs/plans/review-removed-parts.md)
- [x] Cutting out joined figures, local: seed taps (tap each figure → marker watershed between the seeds), colour and stroke-width cues; measured on the real photos (with the refinement session) — [plan](docs/plans/segmentation-refinement.md)
- [ ] After the M2.6 batch, before M3 (owner, 2026-12-10: M2.6 comes first): tap-to-segment spike (owner, 2026-12-10): MobileSAM or EfficientSAM-Ti via ONNX Runtime behind `FigureCutter`, measured against the same 18 actors in `test/fixtures/drawings/real/expected.json` (acceptable count, taps, time per tap, memory, app size); the seed taps stay as the fallback and for F-Droid; whether a model goes into the app is decided on the spike's numbers. F-Droid: ONNX Runtime ships prebuilt native libraries, so the F-Droid build either compiles it from source or ships without the model (taps only). Licences to check: the weights' and the training data's (MobileSAM is distilled from SAM, which was trained on SA-1B; EfficientSAM likewise builds on SAM and SA-1B) → [evaluation](docs/evaluations/tap-to-segment.md)
- [ ] Real photos: 13 actors stay below *acceptable* with one tap each (12 with extra background taps): animals inside fences, merged or over-split princesses, people joined to the rainbow and hill line; revisit with the tap-to-segment spike (found in segmentation-refinement, numbers in `test/fixtures/drawings/real/README.md`)
- [x] ADR + plan: everything cut out is a figure; character/prop/scenery becomes a suggested role, the story's script decides who acts (owner, 2026-12-10: the suggestion stays figure data in `drawings` as a prominent input for the AI, nothing moves to `stories`; hooks for movable parts; drift migration, no `.story` change) — [plan](docs/plans/figure-roles.md) (ADR-0011)
- [x] ADR + plan: orientation model: view (side / top / front / none) + heading in degrees replaces `FigureFacing.left/right` (migration: side 0°/180°); the theater turns figures towards their motion by view (mirror, rotate, none); covers figures drawn facing left (replaces the M2 follow-ups on facing) — [plan](docs/plans/figure-orientation.md) (ADR-0012)
- [x] Backdrops as saved items: from a drawing with per-figure keep/remove; from an existing backdrop plus more figures → a new backdrop; saved and marked as backdrops, recipe kept for editing plus a flattened image; hooks for live parts (owner, 2026-12-10) — [plan](docs/plans/saved-backdrops.md) (ADR-0013)
- [x] User tags on figures and backdrops; library views by drawing and by tag (by story comes with the M4 story store) — [plan](docs/plans/tags-and-library-views.md)
- [x] Local metadata: colours, brightness, size per figure and drawing (OpenCV), stored next to the descriptive metadata the AI scan adds in M3 — [plan](docs/plans/local-metadata.md) (ADR-0014)
- [ ] Native crash (SIGSEGV in a DartWorker isolate) once during scan/cut-out in `stage_preview_test` on the Android phone emulator (Platform run 48569669104, attempt 1; passed on rerun): find the cause in the OpenCV/FFI path (Mat lifetimes and finalizers across isolates, buffers freed while native code still reads them), add a stress test if possible; lead (code review of local-metadata): `_spritePng` and `softAlpha` leave temporary OpenCV Mats to Dart's garbage collector instead of disposing them in `finally`

## M2.6 Library & stage sets (owner, 2026-12-10, right after M2.5, before the tap-to-segment spike and M3)
Details and reasons: FIRST_DRAFT.md, "Library and stage sets"; architecture: ADR-0015 (drafted in the first plan).
Planned as the M2.6 batch (2026-12-10; order accepted by the owner the same day, in CLAUDE.md once approved), in this order; the batch also runs the
spike "Hole filling: research and test" (Evaluations) as its last plan.
- [ ] ADR-0015 (role-free figures, stage sets owned by `stories`, rendering stays in `drawings`, handover of saved backdrops) and the background plate as a figure: every scanned drawing keeps its background with all cut figures painted out as a figure, the holes filled from the surrounding area (Telea for thin holes, a patch-based exemplar fill for larger ones; no assumed paper colour, owner 2026-12-10); plates with chosen parts removed; schema v7; backfill; evaluation of the fill on the real photos and synthetic cases (`docs/evaluations/background-fill.md`, owner's visual review pending) — [plan](docs/plans/background-plates.md)
- [ ] "Cut more from this image": a review round that adds further or combined figures without touching the existing ones — [plan](docs/plans/background-plates.md)
- [ ] Library tabs: Stories (placeholder until M4), Figures, Stage sets, Images, Sounds (placeholder until audio items), hosted by the app shell from each module's tab bodies — [plan](docs/plans/library-tabs.md)
- [ ] Stage sets in `stories` (`stories.sqlite`): title, setting, a plate or paper base, placed figures with role (fixed, movable, actor), "speaks / makes sounds", name, description and tags; fixed figures that make sounds stay live layers; editor, Stage sets tab, try on stage; saved backdrops move from `drawings` with their suggested roles as starting roles — [plan](docs/plans/stage-sets.md)
- [ ] Role-free figures: drop the suggested role and `speaks` from figures (schema v8, snapshot for pending imports); the review loses its role panel and "Check the roles" — [plan](docs/plans/role-free-figures.md)
- [ ] Stage set from an image: take parts out, the rest becomes the background plate of a new stage set — [plan](docs/plans/stage-set-from-image.md)
- [ ] Script: pans and travel up and down, a travel looping a segment of up to three tiles, up to six scenes (owner, 2026-12-10, Q8 changed); storage format v2 with JSON Schema, fixtures and migration — [plan](docs/plans/script-directions-and-loops.md)
- [ ] Wide stage sets: a path of up to six screens, each way left, right, up or down with an optional looping segment (`Travel`), a play-through with pans — [plan](docs/plans/wide-stage-sets.md)
- [ ] After the batch: usability review with agent tooling (owner, 2026-12-10; after the M2.6 batch, moved here from Evaluations and from "after the M2.5 batch" by the owner on 2026-12-10; before the UI design exploration): the owner sets up the Dart and Flutter MCP server (`dart mcp-server`, ships with the Dart SDK: runtime and layout errors, widget tree) and Marionette MCP (LeanCode; drives the running app: tap, scroll, enter text, screenshots; licence reported as Apache-2.0, to verify); Marionette's app binding `marionette_flutter` stays a dev dependency, initialised only from a separate debug entry point outside `lib/` (e.g. `tool/marionette_main.dart`), so it never reaches release or F-Droid builds; then the core flows (scan, review with orientation, cut more, library tabs, stage set editor and from an image, play-through, try on stage, theater settings, sample show) are walked on iPhone and iPad simulators in portrait and landscape, in German and English, and the findings are reported by severity; they feed the UI design exploration and follow-ups here

## M3 OpenRouter + AI scan
- [ ] Connect OpenRouter (OAuth PKCE, paste-a-key fallback, secure storage)
- [ ] Parent consent before first upload; `data_collection: deny`
- [ ] AI scan: one vision call per drawing with structured JSON: per figure a name, descriptive tags (what, category, attributes, colours) and orientation (view + heading); per drawing a title, theme(s), style, mood; all editable, stored as metadata; no roles (owner, 2026-12-10: figures are role-free, ADR-0015; was "and a suggested role")
- [ ] The AI scan writes the `description` section of `figure_metadata` / `drawing_metadata` through ADR-0014 (codec version bump for new fields, `setDescription` on the port, `editedByFamily` keeps the family's corrections); the measured colour words may go along as text, never image data
- [ ] AI scan returns a rough box per figure as a seed for the local cut (masks stay local)
- [ ] The AI scan's JSON schema and the metadata store leave room for parts per figure (label, rough box, pivot hint), filled from M6 on (owner, 2026-12-10; FIRST_DRAFT.md, "Figure parts and action effects")
- [ ] AI hole filling for background plates (owner, 2026-12-10; only if the hole-filling spike says it is worth it): an AI image model fills a plate's holes through `ai_access`; only the cropped region around a hole is sent, after parent consent, never in the background, with `provider.data_collection: "deny"`; the family sees and accepts the result; the cost per image counts toward the monetisation evaluation (7.2)
- [ ] Own AI endpoint: an OpenAI-compatible base URL (local or self-hosted model) next to OpenRouter in `ai_access`, same consent rules; whether it is a paid feature is decided in the monetisation evaluation
- [ ] ~~AI pre-fills the suggested roles (actor / prop / background element, can speak); the user corrects~~ superseded (owner, 2026-12-10, M2.6): figures carry no role; see the next line
- [ ] AI suggests roles when a figure is placed in a stage set or when it builds a stage set from an image: role (fixed, movable, actor), "speaks / makes sounds", name and description per placed figure, title and setting for the stage set; text metadata only, the family corrects (owner, 2026-12-10)
- [ ] The story model receives all metadata (figures, stage sets, drawings: names, descriptive tags, orientation, style, colours, mood; the stage set's roles, names, descriptions, tags, title and setting) for script writing

## M4 Story generation
- [ ] Prompt screen: text + mic (on-device speech-to-text, DE/EN) + simple script mode
- [ ] Story inputs (owner, 2026-12-10): a story starts from a stage set; a plain image (the AI splits and categorises it, building a stage set); a stage set plus figures; or an image plus a stage set plus figures. The stage set's roles, names, descriptions and tags and the figures' metadata go as text only; privacy rules unchanged
- [ ] Raise the cast cap (`ScriptLimits.maxCharacters`, Q8: 4) with the M4 script format change (owner, 2026-12-10): every live figure of a stage set (actor, movable prop, fixed figure that makes sounds) is a cast member; until then a show casts the first four and paints the rest still
- [ ] `Placement` gets a scale with the M4 script format change (owner, 2026-12-10), so live figures of a stage set start at their size without a scale step and outside 0.5–2.0 (same change as the M2 line "a cast member's starting size")
- [ ] Roles from the prompt ("the castle is background, the bush can speak") → shown as editable role choices before writing (since M2.6: the roles of the stage set the story starts from)
- [ ] Story model builds backdrops from the drawing's non-actor parts (since M2.6: a stage set on the drawing's background plate with fixed figures)
- [ ] Story from several drawings: the user picks drawings or elements; the story uses actors and background elements from all of them
- [ ] Backdrop subsets per scene from the prompt ("castle and tree in scene 1, the lake in scene 2") or the AI's best guess
- [ ] `ScriptAuthor` port + LLM adapter (own LLM format and schema) → validated script, auto-repair / re-ask on errors; the LLM format sends the stage set's placed figures (role, speaks or makes sounds, name, description, tags), its title and setting, and the figures' metadata, and gets the cast back (ADR-0015; was: each figure's suggested role and `speaks`, ADR-0011)
- [ ] Story type a (first): the family's material: one or more drawings, optional prompt (plot, mood, style, exact lines), optional extra figures and backdrops, optional roles and element use (also from the prompt), optional audio to use; the script uses the AI scan's metadata
- [ ] Story editor v1 after generation: navigate scenes and lines; edit text, record, move timing; swap figures, props and backdrops without regenerating (sound effects and music join when audio items exist)
- [ ] Story type b: a + the AI adds library elements chosen by metadata and prompt (local pre-selection by metadata, only text metadata sent)
- [ ] Story type c: prompt only; the AI builds the story from all resources by their metadata (same pre-selection)
- [ ] Script model: every sound has an actor (lines today; sound effects and music later; the backdrop or scene can be the actor), so speaker cues work for every sound; with the next script format change: the speaker-cue style per story
- [ ] Action effects on whole figures v1 (owner, 2026-12-10): squash flat, stretch, tilt, shake, wobble, spin, hop, fall over, grow and shrink, anchored at the figure's feet, transforms only (bend follows with the mesh in M6); an effect step in `story_script` with the M4 script format change (storage format bump with migration) and in the LLM format, with concrete parameters chosen by the AI (direction, angle, strength, start, duration), so AI scripts express actions that fit together ("the knight hits the dragon, the dragon is squashed flat"); macros (e.g. "hit": wind-up, strike, reaction) expand into concrete steps in `story_script` before validation; rule: a later step aimed at a part the figure lacks falls back to a whole-body effect
- [ ] Regenerate story or one scene, edit line text, swap figure↔role
- [ ] Story store: save/load stories in `stories.sqlite` (drift) through the storage codec, `validateScript` before save
- [ ] Library view by story (owner, 2026-12-09; deferred from M2.5 because no stories are saved before the story store): a port in `drawings` implemented by `stories` and wired in `lib/app` (`drawings` must not depend on `stories`) lists which stories use a figure (stage sets are `stories` data since M2.6 and list their stories directly)
- [ ] ADR: who owns audio items (a new module next to `drawings` or `stories`; a new top-level module is the owner's decision), designed for the audio library (lines, music, effects, metadata) even though M4 only records lines; after the Piper evaluation
- [ ] Record a line in place (first and most important part of recorded lines): in a saved story's script, tap a `say` line → its text is shown large → record, listen, re-record or delete; the recording plays instead of TTS at that point, every other line stays TTS. Recordings stay on the device. Needs: the script line gets an optional recording reference (`story_script` + storage format bump + migration), an ADR on who owns the audio files (proposal: `stories`) and how the theater plays them (a clip port next to `TheaterImages`), microphone permission, one internal format (AAC in `.m4a`, mono)
- [ ] Export and share a story: one ZIP file (versioned story JSON + folders for figures, backdrops, recordings) with an own extension and MIME type, opened in the app from Telegram, WhatsApp, Mail or Files (iOS exported type + document types, Android intent filters); import validates and migrates (schema, size limits, no path traversal); sharing behind the parent gate (moved from M5, owner 2026-12-09)
- [ ] Story card shows its source drawing as thumbnail ("this is the picture, here is your story"): the story keeps its source drawing ids (storage format bump + migration)

## M5 Family polish + private beta
- [ ] Parent gate, kid-safe prompt + output check
- [ ] "Surprise me": story from just a drawing, no prompt (roles from classification, theme from elements + style)
- [ ] Backdrop library: own/CC0 crayon-style backdrops and travel tiles, tagged by theme, picked by the story model; setting to allow it
- [ ] AI-generated backdrops from theme + style text (no drawing upload): parent setting, off by default, cost shown — after the evaluation
- [ ] Per-character voices
- [ ] Player pause/resume (TTS pause support differs per platform)
- [ ] Audio items with metadata (owner, 2026-12-09): recordings and imports are library items without a fixed role (lines, music, sound effects), metadata by hand or automatic (transcript from on-device speech-to-text); searchable for story types b and c
- [ ] Background music v1: assign music to the whole story, start, end, a scene or a scene transition; changeable after generation
- [ ] Sound effects as timeline steps with an actor
- [ ] Speaker cue glow in the figure's main colour (from its measured look, ADR-0014) instead of one fixed colour (found in local-metadata)
- [ ] Speaker cues, wider range for AI scripts: tints, colour shifts, flashes (e.g. thunder → the backdrop flashes), chosen from the metadata of sound and actor
- [ ] Audio snippets: a story's (or family's) list of recorded snippets; use an existing snippet for a line or add a line that is only a snippet ("actor 1 plays snippet xyz, then actor 2 says …"); record a snippet with or without a text
- [ ] Import audio files (e.g. m4a, mp3, wav, ogg/opus) as snippets, converted to the internal format with the platform's own decoders (AVFoundation, MediaCodec); no ffmpeg (LGPL/GPL builds conflict with the licence rules)
- [ ] Shared stories include audio snippets once they exist (the bundle from M4 gains a folder; recorded lines are in from M4)
- [ ] About screen with AGPL source link
- [ ] F-Droid build: compile SQLite from source in the `sqlite3` package's build hook instead of its hash-checked prebuilt download (found in drawing-library)
- [ ] F-Droid build: pre-fetch the OpenCV and KleidiCV sources that the `dartcv4` build hook downloads during the build (ADR-0008, found in drawing-capture)
- [ ] Live camera preview with the paper outline (`camera` plugin) instead of the system camera (drawing-capture non-goal)
- [ ] UI design system from the chosen direction (before the beta): theme tokens (paper colours, crayon palette), crayon-drawn components (wobbly outlines from the shared crayon painter, moved from `lib/app/demo` to `lib/core`), hand-lettered headings, motion and sound rules, reduced-motion support; golden tests at phone and tablet sizes
- [ ] Apply the design to every screen, with the signature touches the owner picks (ideas in FIRST_DRAFT.md, "UI design")
- [ ] Website, stage 2 (after the UI design): the page in the app's look (paper, crayon outlines, the child's figures as decoration), screenshots or a short clip of a show, store badges once the app is listed
- [ ] Website, stage 1 (before the beta): a minimal static page at `kritzeltheater.app` in German and English with what the app does, the privacy policy, the imprint (Impressum) and a support contact (the store listings need a privacy policy and support URL; Play asks for one because of the camera permission); built from the repo with GitHub Actions and served by GitHub Pages (free, no new account); no trackers, no cookies, no external fonts or scripts. Owner steps: enable Pages, set the DNS records at the registrar, have the privacy policy and imprint checked
- [ ] Drop the legacy tables `backdrops`, `backdrop_tags` and `legacy_figure_roles` from `drawings.sqlite` before the beta, once no install from before M2.6 can exist (found in M2.6 planning, plans stage-sets and role-free-figures)
- [ ] TestFlight + Play internal testing for a few families

## M6 Figure animation & transformation (after the research)
- [ ] ADR: figure representation for animation (raster mesh, vector or hybrid), owner `drawings`
- [ ] Part descriptions as figure metadata (owner, 2026-12-10, route 3 in FIRST_DRAFT.md, "Figure parts and action effects"; goal since 2026-12-09): label, region (rough box, refined to a local mask), pivot or anchor, motion class and the motions the part offers with their ranges (the AI chooses from them); body parts (head: turn, nod; arm: raise, lower, reach; legs: walk, kick) and parts of things (a castle's gate, a door, a window); marked by the family (tap the part, tap the joint) or suggested by CV candidates and the AI scan; the family confirms
- [ ] Parts rendered on demand: in place by mesh deformation (small motions, no hole, the child's pixels unchanged) or cut out as a sub-figure (`partOf` with an anchor and the part label, hook from ADR-0011; large motions, the gap filled with the figure's colour or the paper, an opened gate shows the dark inside); stage sets keep such parts as live layers instead of flattening them (hook from ADR-0013, owner ADR-0015 since M2.6); the script describes the motion concretely (part, motion, parameters, timing) with an optional hint (detach or in place), the player picks the technique (FIRST_DRAFT.md, "Who decides what")
- [ ] Script steps for parts: bend, swing, wobble, open (rotate, slide or scale about the anchor), hide, addressed by part label with concrete parameters and timing, falling back to a whole-body effect when the figure has no such part; `story_script` + storage format bump with migration + LLM format
- [ ] The AI scan names parts per figure (label, rough box, pivot hint; masks stay local) and the AI uses part labels when writing ("the knight hits the gate, the gate wobbles and opens"; "the sword hits the dragon's head, the head bends down")
- [ ] Find parts without the AI scan: CV candidates from the figure's mask (skeleton and distance transform: thin protrusions with their joints, a roundish top blob as a likely head, closed inner shapes as likely doors and windows), plus whatever the figure parts spike recommends (pose model for humanoids, tap-to-segment for marking)
- [ ] Mesh deformation in the player (`drawVertices`): bend (also as a whole-body effect), limb swing, part motions in place
- [ ] Transformation: "turns into" (cross-fade/puff effect first, morphing if the research supports it)
- [ ] New timeline steps (poses, transform) in `story_script` + storage format version bump with migration + LLM format

## Evaluations (alongside, not blocking)
- [ ] UI design exploration with Claude Design (alongside M3/M4, after the M2 batch): mood board and two or three directions for the hand-made look (paper, crayon, cut-outs, theater), clickable prototypes of the key screens (home, scan, review, library, voice settings, theater); the owner picks a direction, which becomes the plan for the M5 design work
- [ ] AI hosting at fixed cost (7.1): own or rented model hosting (monthly GPU, serverless GPU, flat-rate APIs) with a quota vs pay per call; based on real calls per story from M4; includes the backend and privacy consequences (ADR-0001, children's drawings on a server). **When:** after the first AI story type works (end of M4), then again for each new story type or major feature
- [ ] Monetisation (7.2): credits (cost + margin per story, in-app purchase and store fees), subscription with quota, one-time Pro purchase for own keys or a local AI endpoint; F-Droid/AGPL build stays free with own key; ties in with Q3 (free + paid hosted tier, dual licence). **When:** together with 7.1
- [ ] On-device classifier for descriptive tags (small vision models: licences, size, quality on kids' drawings), as an offline alternative to the AI scan
- [ ] Figure parts spike (owner, 2026-12-10; before planning M6, after the tap-to-segment spike): how far parts get without the AI scan, measured on the real photos and synthetic figures: CV candidates (protrusions and joints, top blob, inner shapes), Animated Drawings' pose models for humanoid drawings (code MIT, weight licences to check, ONNX on the device; the joint-finding half of the former Animated Drawings spike; its animation half is in the animation research below), and marking by tap with tap-to-segment
- [ ] Research figure animation & transformation: raster mesh deformation vs vectorization (VTracer) vs hybrid, licences, on-device performance on real drawings (FIRST_DRAFT brainstorm, 2026-12-08); Animated Drawings as reference and candidate for the animation half (owner, 2026-12-10): its rig and mesh deformation, and retargeting its motion-capture moves (walk, wave, jump) onto our figures as ready-made motions (code MIT; data and weight licences to check)
- [ ] Video generation (parked)
- [x] Own neural voice on device (voice quality, stage 2): Piper voices via `sherpa_onnx` (Apache-2.0; German voice "Thorsten" CC0, English voices' dataset licences to check): sound, size (~60 MB per voice, bundled or downloaded; a download is a new network access outside `ai_access`), speed on older devices, sync with the stage, F-Droid build (prebuilt native libraries). **When:** right after the M2 batch, before M3 planning; it must be done before the ADR for recorded lines in M4, because both decide how the theater plays audio → [evaluation](docs/evaluations/neural-voice.md) (2026-12-10): not yet (no permissive German phonemizer, most voices built on research-only data); proposed: lines as audio clips from M4 on (draft ADR-0010). Owner (2026-12-10): Thorsten sounds clearly better than the premium voices (no manual download, same on iOS and Android); lines as clips with a known duration: yes; no GPL exception for espeak-ng; no voices derived from lessac; next: the evaluation "Clean German neural voice" below; until then the system voices stay
- [ ] Clean German neural voice (owner, 2026-12-10). **When:** before the M4 audio ADR. Find and test a permissively licensed phonemizer for German and English, kids' names included (candidates to check, e.g. gruut, a small G2P model trained on a freely licensed lexicon); estimate the cost and effort of training Piper Thorsten from scratch on its CC0 dataset (costs money: the owner approves the estimate before anything is booked); weigh bundling against download on demand (a download changes a hard rule); search explicitly for other options: other open TTS engines and models with permissive code and weight licences, Thorsten-Voice's own models included, checking each weight and dataset licence
- [ ] AI-generated backdrops: OpenRouter image models, cost per image, style match with kids' drawings, kid safety
- [ ] Hole filling: research and test (owner, 2026-12-10; last plan of the M2.6 batch; replaces the learned-inpainting evaluation): classical (Telea, Navier–Stokes, FSR, shift-map, exemplar/PatchMatch), learned on device (LaMa, MI-GAN and others: licences of code, weights and training data, size, speed), AI image models through `ai_access` as a later option; measured on the background-plates set and rubric against the app's fill; recommendation → [plan](docs/plans/hole-filling-spike.md)
