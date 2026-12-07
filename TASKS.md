# Tasks

Open work for Kritzel-Theater. Plan and reasons: `FIRST_DRAFT.md`. Tick boxes as work is done; add new tasks under
the right milestone. Keep it short: one line per task.

## Now / before M0
- [x] Rename folder `agpl-mobile-app` → `kritzel-theater`
- [ ] Decide GitHub repo visibility (private until domains are registered, or public as in Q13)
- [ ] Register domains: `kritzeltheater.app` (main), `kritzeltheater.com` (Cloudflare), `kritzeltheater.de` + `kritzel-theater.de` (INWX/Namecheap)
- [ ] Trademark search: DPMAregister, EUIPO/TMview, classes 9/41/42
- [ ] Search App Store + Play Store for the name
- [ ] Pick a CLA (text + CLA bot) before the first outside PR

## Foundation (before M0 coding)
- [x] `git init` locally (no remote yet) and commit the planning files (`CLAUDE.md`, `TASKS.md`, `FIRST_DRAFT.md`, `BRAINSTORM.md`)
- [x] Architecture design with `isaqb-software-architect` (input: `FIRST_DRAFT.md`): module layout as an ADR, `docs/` bundle with architecture document and ADRs, lean scaffold, boundary check, "Project specifics" in `CLAUDE.md`
- [ ] Install the Flutter SDK (owner), when the scaffold or the first tests need it
- [ ] Owner review of ADR-0002 to ADR-0005 (`docs/architecture/adr/`); set them to accepted or change them
- [x] Decide: hand-written OpenRouter client vs. the CLAUDE.md "generated clients" rule (ADR-0005)
- [x] Decide: naming sends the cropped paper area (Q7), not "the photo" (FIRST_DRAFT decision 2); align the wording
- [x] Validate the docs bundle with the `validate` skill (`.venv` with PyYAML)

## M0 Setup
- [ ] Create the GitHub repo and push (after the visibility decision)
- [ ] `flutter create --platforms android,ios .` in the existing scaffold (keeps `lib/`, adds platform folders)
- [ ] AGPL-3.0 `LICENSE` + SPDX headers
- [ ] Lints (`analysis_options.yaml`)
- [ ] GitHub Actions: `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`, license/dependency check
- [ ] Network guard test: fail when `package:http` / `dart:io` HTTP is imported outside `ai_access/data`
- [ ] i18n setup (DE + EN)
- [ ] Fill in "Build & test" in `CLAUDE.md`
- [ ] Update `BRAINSTORM.md` with the decisions from `FIRST_DRAFT.md`

## M1 Script + player (no AI)
- [ ] Script model in `story_script` (cast, scenes, sealed timeline steps, media references) + validation (caps from Q8, role references)
- [ ] `Story` + sealed `StoryContent` (`ScriptedStory`) in `stories`; storage format v1 codec + JSON Schema + good/bad fixtures
- [ ] Hand-written sample script with placeholder sprites
- [ ] Flame player: enter/exit, move, bounce/wiggle/spin/flip/scale, scene change, captions
- [ ] Timeline runner synced to `flutter_tts` (unit tests with a fake TTS)
- [ ] Stage scales to phone + tablet (fixed aspect, letterbox)

## M2 Capture & extract
- [ ] Camera/gallery + paper crop
- [ ] CV segmentation (opencv_dart) → transparent sprites + bounding boxes
- [ ] Review screen: merge/split candidates, brush/lasso mask fixes
- [ ] Save sprites to library (drift)
- [ ] Segmentation tests on `test/fixtures/drawings/`

## M3 OpenRouter + classify
- [ ] Connect OpenRouter (OAuth PKCE, paste-a-key fallback, secure storage)
- [ ] Parent consent before first upload; `data_collection: deny`
- [ ] Vision classification with structured JSON; editable labels and names

## M4 Story generation
- [ ] Prompt screen: text + mic (on-device speech-to-text, DE/EN) + simple script mode
- [ ] `ScriptAuthor` port + LLM adapter (own LLM format and schema) → validated script, auto-repair / re-ask on errors
- [ ] Regenerate story or one scene, edit line text, swap figure↔role

## M5 Family polish + private beta
- [ ] Parent gate, kid-safe prompt + output check
- [ ] Per-character voices
- [ ] Share/import `.story` bundle
- [ ] About screen with AGPL source link
- [ ] TestFlight + Play internal testing for a few families

## Evaluations (alongside, not blocking)
- [ ] Cost-effectiveness of local / own-server models
- [ ] Animated Drawings spike (limb animation)
- [ ] Video generation (parked)
