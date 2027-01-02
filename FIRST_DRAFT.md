# Plan: Drawing-to-Story app (Flutter, app-only + OpenRouter)

## Context
The project folder only holds `BRAINSTORM.md` (AGPL-3.0, Flutter, Cloudflare + OpenRouter ideas). The product is now defined:
families photograph or upload **kids' drawings** → the app **extracts figures** (people, houses, animals, ...) as transparent
sprites → **classifies** them → the user gives a **prompt and/or script** (narrator + character lines) → the app
generates and **plays an animated story** (moving figures, scenery, captions, spoken text).

User decisions:
- Audience: **families / kids' drawings** (privacy matters: COPPA / GDPR-K). Widened by the owner on 2026-12-20: kids 0–12
  as the core group and older, anyone who wants to tell a story with simple means or bring drawings to life (see
  "UI design, round 2").
- Playback: **live in-app player**, no rendered video in v1
- Voices: **on-device TTS** first; **user-recorded lines** later as an option
- Architecture: **app only + OpenRouter**, no own backend for now

Guiding goal (owner, 2026-12-10): **Ease of Use.** Parent and kid get from a drawing to a show with as few and as
simple steps as possible; when two options are close, the one that needs less effort from the family wins (e.g. a
one-tap figure cut-out over manual mask editing).

## Key design decisions
1. **No backend, no embedded key → "Connect OpenRouter" via OpenRouter's OAuth PKCE flow.** The parent signs in to
   their own OpenRouter account and the app receives a user API key, kept in `flutter_secure_storage`. That avoids
   shipping a key that could be pulled out of the binary. Fallback: paste your own key. A Cloudflare Worker proxy can be added
   later for a hosted or free tier.
2. **Hybrid extraction: on-device computer vision for pixels, a vision LLM for meaning.** Kids' drawings on paper are high
   contrast, so classic CV works well and runs offline for free:
   - `opencv_dart` (Apache-2.0, AGPL-compatible): optional perspective/paper crop → adaptive threshold → morphology
     close → connected components / contours → per-element mask → transparent PNG sprite + bounding box.
     Small blobs are merged and paper texture filtered out.
   - **Manual touch-up**: tap to merge or split candidates, plus brush/lasso to fix masks (kids' drawings overlap).
   - **Classification**: send the **cropped paper area** (never the raw photo, see Q7; aligned 2026-12-07) with numbered candidate boxes drawn on it to an OpenRouter vision model, using
     structured JSON output: `{id, label, kind: character|prop|scenery|background, suggestedName, facing}`.
     The user can edit everything. LLMs place boxes poorly, so the masks always come from CV.
   - Optional later: Apple Vision foreground instance masks on iOS 17+ as a better segmenter. ML Kit is avoided
     (needs Play Services, breaks F-Droid).
3. **Story Script DSL (JSON, versioned, schema-validated)** sits at the center. The LLM writes it, the player plays it,
   and users can edit it:
   - `cast` (actor id → sprite asset, voice settings), `scenes[]` → `background` (drawing photo, scenery sprite,
     color/gradient), `actors` placement, `timeline[]` of steps: `say {speaker|narrator, text}`, `move`,
     `enter/exit`, `jump/bounce/wiggle/spin/flip/scale`, `wait`, with parallel groups.
   - Generation: prompt and/or script (lines optional) + library of classified sprites → OpenRouter model with JSON
     schema output → validate → auto-repair or re-ask on errors. A user script with exact lines is kept word for word, and the LLM
     only adds staging.
4. **Player: Flame engine inside Flutter.** Cut-out (paper-puppet) animation: tweens on whole sprites (move, rotate,
   squash-and-stretch walk bob), scene transitions, captions or speech bubbles. A timeline runner waits for
   `flutter_tts` completion events so voice and action stay in sync. Each character gets its own pitch/rate/voice for distinct voices.
   Limb rigging comes later.
5. **Local-first storage**: `drift` (SQLite) for library, stories and scripts; files for sprites. Stories can be shared as
   a `.story` bundle (zip: script JSON + PNGs). State management with Riverpod. Android + iOS first, **phones and tablets** (iPad / Android tablets).
6. **Kids and privacy**: everything stays on device except calls to OpenRouter. Before the first upload: parent gate + consent screen.
   OpenRouter requests use `provider.data_collection: "deny"`. A kid-safe system prompt plus output check. No accounts, no analytics.
   About screen with an AGPL "Source code" link (Section 13).
7. **Model choice is config, not hard-coded** (one cheap vision model, one stronger story model), picked at
   implementation time and editable in settings, since prices and models change.

## Project layout (single Flutter app for now)
> **Superseded (2026-12-07):** this sketch was not a deliberate choice. The module layout is decided in
> `docs/architecture/adr/0002-module-layout.md` (domain modules `ai`, `drawings`, `stories`, `story_script`, `theater`). Kept for history.

**Provisional, not a decision (2026-12-07):** this folder list was a first sketch. The module layout is decided in the
architecture design (`TASKS.md`, Foundation) and recorded as an ADR in `docs/architecture/adr/`.
```
app/ (or repo root)
  lib/
    core/        openrouter_client.dart (OAuth PKCE, chat+vision, JSON-schema), settings, secure storage
    capture/     camera/gallery (image_picker), paper crop
    extract/     cv_segmenter.dart (opencv_dart), mask_editor/, classifier.dart (vision LLM)
    library/     drift db, sprite repository
    story/       script_model.dart (+ JSON schema), script_validator.dart, story_generator.dart
    player/      flame_story_game.dart, timeline_runner.dart, tts_service.dart, captions
    ui/          screens: Home, Scan, Review elements, Library, New story, Player, Settings/About
  test/fixtures/drawings/   sample kids'-drawing photos for segmentation tests
LICENSE (AGPL-3.0), SPDX headers, BRAINSTORM.md (updated with decisions)
```

## Milestones
- **M0 Setup**: `git init`, `flutter create`, AGPL LICENSE + SPDX headers, lints, GitHub Actions (analyze, test,
  license check), tasks per milestone in `TASKS.md` (no beads). Update BRAINSTORM.md with the decisions above.
- **M1 Script + Player first** (highest risk to the "wow" result, and needs no AI): hand-written sample script with
  placeholder sprites → Flame player with moves, scene change, captions, TTS sync.
- **M2 Capture & extract**: photo/gallery → CV segmentation → review screen with mask editing → save sprites to library.
- **M3 Connect OpenRouter + AI scan**: OAuth PKCE, one vision call per drawing for names, descriptive metadata, orientation, style and cut hints; all editable. No roles (owner, 2026-12-10): the AI suggests roles when a figure is placed in a stage set.
- **M2.5 Figure model & library** (owner feedback 2026-12-09): everything is a figure, orientation in every direction, backdrops as saved items, tags and library views, local metadata.
- **M2.6 Library & stage sets** (owner, 2026-12-10): role-free figures, the background plate as a figure, stage sets in `stories` (roles only there, several screens), library tabs; see "Library and stage sets".
- **M4 Story generation**: prompt/script screen → LLM → validated DSL → play, regenerate, small edits, record a line in place, export/share a story.
- **M5 Family polish**: parent gate, consent, per-character voices, audio snippets and import, About/source link.
- **Later**: figure animation and transformation (limbs,
  deformation, morphing; see the brainstorm section, research first), AI-generated backdrops (see "Story from a single
  drawing"), video export,
  optional Cloudflare proxy/backend + sync, web build on Cloudflare Pages.

## Verification
- Unit tests: script JSON parsing/validation (good and bad fixtures), timeline runner ordering with a fake TTS,
  OpenRouter client against a mocked HTTP server (structured output, error and repair path).
- Segmentation tests on `test/fixtures/drawings/`: expected number of elements within a tolerance, masks non-empty,
  transparency correct. Golden image tests for sprite output.
- Widget/golden tests for player frames at fixed timestamps.
- Manual end-to-end on Android emulator + iOS simulator, on **phone and tablet** sizes (e.g. iPhone + iPad, phone + 10" Android tablet): scan a real drawing → review → connect OpenRouter →
  "a story where the girl visits the house" → story plays with motion, captions and voice.
- CI green: `flutter analyze`, `flutter test`, license check.

## Brainstorm ideas (after first draft)
### Figure animation and transformation (requirement, 2026-12-08): **PLANNED, research first**
Owner decision: animating and transforming the figures themselves is a planned feature, beyond whole-figure puppet
motion (Q5 keeps v1 at whole-figure motion; the milestone follows the research). Examples: limbs that swing, a body that
bends or squashes, a figure that grows a part or turns into another figure ("the caterpillar becomes a butterfly").

Routes to research (quick check 2026-12-08; licences and feasibility still to verify in the research task):
- **Raster mesh deformation (lead candidate):** triangulate the cut-out sprite, deform the mesh (bones with skinning, or
  as-rigid-as-possible), draw it with Flutter's `Canvas.drawVertices` + `ImageShader`. Keeps the child's exact pixels and
  crayon texture, needs no new dependency, works in Flame. The same idea Animated Drawings uses on its rig.
  `dragonbones_flutter` shows skinned meshes and free-form deformation on a Flutter canvas (licence unchecked).
- **Vector figures:** vectorize the cut-out (VTracer, MIT, Rust: on-device use needs FFI or a port; potrace is GPL and
  excluded) and animate paths: crisp scaling, per-part animation, path morphing for transformations. Risks: crayon
  texture lost, kids' drawings trace into many messy paths, morphing between unlike shapes is hard. Rendering:
  `flutter_svg` / `flame_svg` (MIT). Possibly a hybrid: vector outline for the mesh and parts, raster texture on top.
- **Authoring runtimes for effects, not for the child's figures:** Rive (Flutter runtime MIT, `rive_native` licence
  unchecked, editor proprietary) or Lottie (`lottie`, MIT) for prepared effects such as a magic puff that hides a swap.
  Spine is excluded (proprietary runtime licence).
- **Rigging:** Animated Drawings (see the evaluation below) for humanoid limb animation. Since 2026-12-10 its two
  halves are evaluated separately: finding joints in the figure parts spike (on the device), the rig, mesh and the
  retargeting of its motion-capture moves (walk, wave, jump) in the animation research.
- **Cheap transformations without rigging:** squash/stretch and bend via mesh, cross-fade or puff effect for "turns into".

Consequences to settle in the research: how figure parts are found (CV split, the family marks joints, or the vision
LLM suggests parts with CV masks), where the representation lives (`drawings` owns figures; the script keeps referring
to them by `FigureRef`, so the script model stays representation-agnostic), new timeline steps (e.g. limb poses,
`transform into`) as a storage-format version bump, and the effect on the LLM format.

### Video generation model (idea, 2026-12-03): **PARKED**
Status: not on the roadmap. Evaluate first:
- **Cost and availability** of image-to-video models (per second / per resolution, which providers, through OpenRouter or not).
- **Lower resolution / shorter clips** as a way to cut cost (e.g. 480p, a few seconds per scene).
- **Passing the cost on to the user:** only works if the cost can be **predicted before generating**
  (scenes × seconds × price per second at the chosen resolution) and shown as a quote the parent confirms.
  Fits the OpenRouter "parent's own account" model, or a paid hosted tier later.

Feed story prompt + drawings / cut-out figures into an image-to-video model and get a real video.
- **Pros:** much richer motion than paper-puppet tweens (walking, waving, camera moves). Big "wow" factor. An MP4 is easy to share.
- **Cons:**
  - Cost (roughly cents to tens of cents per generated second) and slow (minutes per clip).
  - Clips are short (around 5–10 s), so a story has to be stitched together.
  - **Characters drift:** the model tends to "beautify" the child's drawing and lose its look.
  - Not editable, and voice/caption timing has to be laid over afterward.
  - Long-running jobs (start, then poll for the result).
  - Kids' drawings go to yet another provider. Needs output moderation.
- **Best fit: layered on the Story Script, not instead of it.** The script stays the storyboard. Per scene, the
  Flame player renders the **first frame** (background + placed cut-outs), which goes to image-to-video with
  that scene's actions as the motion prompt. The clips are stitched together and TTS/captions are added on top, in the app or at export.
- **Fallback:** if generation fails, is too expensive or is switched off, the puppet player still plays the same script.
- **Providers:** check at implementation time which video models OpenRouter offers. Otherwise use a dedicated API
  (fal / Replicate style), which reintroduces a key or proxy question. Open-weight models (e.g. Wan) could suit self-hosters.

### Simpler models that run locally or on own server (idea, 2026-12-03)
Goal: "good enough" quality without per-call cloud costs. Also fits AGPL self-hosting.
Hardware and license claims below are from memory and **must be checked in the evaluation**.

| Task | On the phone | On own server (GPU or CPU) |
|---|---|---|
| **Animate figures** | puppet tweens (already planned) | **Meta "Animated Drawings"** (open source, MIT): built exactly for **kids' drawings**. Detects a humanoid figure, segments it, finds joints, rigs it and plays motion-capture moves (walk, wave, jump). Solves the "no limbs" problem without video generation. Humanoids mainly |
| **Video generation** | not realistic at usable quality | open-weight image-to-video, e.g. **Wan** (Apache-2.0, small variant at 480p on a consumer GPU), LTX-Video (fast; check license), CogVideoX-2B. Rented GPU per hour could bring a short low-res clip down to cents or less |
| **Segmentation** | OpenCV (planned), MobileSAM-style models | SAM 2, BiRefNet / rembg background removal |
| **Classify figures** | small vision models are possible but heavy | small open VLMs (Qwen-VL small, Moondream, SmolVLM) |
| **Write the story script** | small LLM (around 1–4B) via llama.cpp / MediaPipe: OK for short stories, weaker at strict JSON | 7–14B open model, good with JSON-schema / grammar-constrained output |

- **Effect on architecture:** anything "server" brings back a **backend** (the Cloudflare-in-front + container route from
  BRAINSTORM.md, with a GPU host for video or Animated Drawings). On-phone models keep the app-only setup but make the app
  much larger (models of hundreds of MB to several GB).
- **Provider abstraction:** treat "AI backend" as configurable per task (OpenRouter / own server / on device) so models can be swapped.
- **Decision (2026-12-03):** all four tasks (animation, video, story + classify, segmentation) are **options**. Next step is
  a **cost-effectiveness evaluation** per task: quality on real kids' drawings vs cost per story for
  cloud (OpenRouter / APIs), own server (rented GPU per hour, utilization) and on device (app size, speed, battery).
- **Animated Drawings = top evaluation candidate:** spike on a set of real kids' drawings. Measure detection and rig success
  rate, render time per clip, hosting cost, and how well its output fits into the player (frames/sprite sheet vs live rig).
- **Weight licenses** differ from code licenses (some ban commercial use or certain regions). Check each before relying on it.

## Grilling decisions (2026-12-04)
- **Q1 v1 scope: thin end-to-end.** Scan one drawing → cut-outs → classify → prompt → a 30–60 s story plays with puppet
  motion, captions and on-device TTS. Rough everywhere, whole loop works. Evaluations (Animated Drawings, local models,
  video) run alongside, not inside v1.
- **Q2 Users: parent and kid together.** A big, playful UI for the whole flow, used side by side. Parent gate only on
  settings, OpenRouter connection, costs, sharing and deleting.
- **Q3 Business: free + paid hosted tier later, then maybe dual license** (AGPL + commercial for edtech etc.).
  So we keep a **CLA** from the first outside contribution (needed for dual licensing and App Store builds).
- **Q4 Platforms: Android + iOS together in v1.** The owner holds all copyright for now, so the App Store is fine.
  The CLA must be in place **before the first outside PR**. Android: Play Store + F-Droid-friendly build.
  **Target devices: phones and tablets** (decided 2026-12-04). Responsive layout (phone: one column; tablet: library/editor
  side by side, landscape player), player stage scales to the screen with fixed aspect + letterbox, larger touch targets for
  kids, mask editing benefits from tablet + stylus. iPad and Android tablets are listed as supported in the stores.
- **Q5 Motion: whole-figure puppet motion only in v1.** Limb animation comes later, depending on the Animated Drawings evaluation.
- **Q6 Languages: German + English from day one.** Stories are generated in the app language. A separate story language comes later.
- **Q7 AI data: only the cropped paper area is sent**, never the raw photo. One-time parent consent is required, plus a small
  notice on each scan. No automatic or background uploads.
- **Q8 Story size: small and capped.** 1–3 scenes, 30–90 s, up to 4 characters + narrator. Hard cap in the schema and prompt.
  *Changed by the owner on 2026-12-10:* up to **6 scenes** (a stage set has up to six screens, and a show visits each);
  the length and the four characters stay; the character cap is raised with the M4 script format change (see
  "Library and stage sets", "Owner answers").
- **Q9 v1 users: private beta.** Owner + a few friendly families via TestFlight + Play internal testing. OpenRouter
  onboarding friction is acceptable there. Public release comes after the beta.
  *Changed by the owner on 2026-12-20:* OpenRouter onboarding friction is **no longer acceptable** at the beta; beta
  families get the full functionality without knowing OpenRouter (see "Easy AI access for the beta").
- **Q10 Input: type or speak a prompt.** Text field + mic button (on-device speech-to-text, DE/EN). A simple script mode
  in v1: plain lines like `Narrator: …` / `Dragon: …`, kept word for word, with the LLM adding only the staging.
- **Confirmed:** v1 uses **no AI video**. AI only produces text (figure names, story script). The player is a live
  puppet theater (Flame), not a video player: it performs the script with the child's real cut-outs, captions and TTS.
- **Q11 Editing: regenerate (whole story or one scene) + edit line text + swap figure↔role.** No timeline or motion editor in v1.
  *Changed by the owner on 2026-12-13:* scenes are adjusted **by AI in v1**: the family reviews the generated
  scenes and writes change requests, which the AI carries out (see "Scenes and AI scan output").
- **Q12 Order: player first.** Script format + puppet player with a hand-written script and hand-cut figures → scan & cut out
  → AI naming → AI script writing.
- **Q13 Repo: public on GitHub from day one**, with LICENSE (AGPL-3.0), CLA bot and SPDX headers from the first commit.
- **Q14 Name: "Kritzel-Theater"** (folder/repo `kritzel-theater`). Check trademarks and App Store / Play Store names before the beta.
  Quick check 2026-12-04: no app or product found with that name, no GitHub repos, and no DNS for kritzel-theater / kritzeltheater
  on .de/.com/.app (probably free). Similar names: "Kritzel Klub" (kids' drawing website), Theater LaKritz (Berlin).
  **Still to do:** trademark search (DPMAregister, EUIPO/TMview, classes 9/41/42), search both stores directly, register domains.

### Backgrounds, scene transitions and travel (requirement, 2026-12-08)
Owner decision: each scene has a static backdrop: a whole scanned drawing, or a canvas (empty paper, a color or
gradient, optionally composed of placed figures). Scenes are joined by a transition: cut, fade, curtain (default), or a
pan in which figures that are in both scenes glide fluidly into the next scene. A scene may open with a *travel*: a
repeating tile (e.g. woods, tundra) scrolls for a number of screens and stops on the scene's own backdrop, where the
interaction takes place; narration and steps can play while it scrolls. Modelled in `story_script`
(docs/plans/m1-single-script-model.md).

### Story from a single drawing (idea, 2026-12-08): **PLANNED, in two stages**
Owner idea: one drawing is enough for a story. The app finds the figures, decides what is an **actor** (moves, may
speak), a **prop** or part of the **background**, guesses a **theme** from the objects and the drawing style, and writes a
script in which the actors play in front of a backdrop made from the non-actor parts of the same drawing. Backdrops
may also come from a bundled library or be AI-generated, each allowed or disallowed in the settings.
- **Stage 1 (with the prompt, M4):** drawing + prompt, where the prompt may assign roles in plain language, e.g. "The
  castle and the tree are the background, the bush is an actor and can speak. The knight and the dragon too. Write a
  funny script." The roles from the prompt are shown as editable choices before the script is written.
- **Stage 2 (no prompt, M5):** "Surprise me": drawing only. Roles come from classification (user can correct), the theme
  from the elements and style.
- **Evaluation:**
  - Most of it reuses planned parts: classification already returns `kind: character|prop|scenery|background`
    (decision 2), the script model already has canvas backdrops built from placed figures, and image backdrops from a whole
    drawing. Theme and style can come from the **same** vision call (extra JSON fields), so no extra upload and no extra cost.
  - Stage 2 is mostly prompt work on top of stage 1, which is why stage 1 comes first.
  - **New piece, on device:** a backdrop from the drawing with the actors removed, otherwise actors appear twice
    (painted on the backdrop and as cut-outs). Fill the cut-out areas with the paper colour or OpenCV inpainting
    (`opencv_dart`, already planned) and store the result as a derived drawing, so the script refers to it by `DrawingRef`.
  - **Identification without AI:** code can pre-sort by size and position (large or edge-touching areas → background), but
    can't reliably tell actor from prop; offline, the user assigns roles (big, kid-friendly toggles: actor / prop /
    background, can speak).
  - **Library backdrops:** own or CC0 artwork in a crayon look (also needed for travel tiles), tagged by theme, installed as
    regular drawings so the script model needs no change; the story model picks from the tag list. Offline and free.
  - **AI-generated backdrops:** costs money per image, can clash with the child's style and outshine the drawing, needs a
    kid-safety check. Generate from a text description (theme + style) only, so no drawing is uploaded for it; off by
    default, parent-gated, cost shown. Evaluate first (was "AI backgrounds" under Later).

### Several drawings, backdrop sets and touching figures (requirement, 2026-12-08)
Owner decisions:
- **A story can use several drawings.** Figures and background elements from all scanned drawings live in the library;
  a story picks from any of them (M2 scans and stores several drawings; M4 generates from a selection).
- **Background elements and backdrop sets.** The user marks which elements belong to the background. Several backdrops
  can be built from different subsets (e.g. 9 background elements → 2 scenes). M2: by hand (pick a subset, auto layout,
  drag to adjust; stored as canvas backdrops, which the script model already supports). M4: the prompt or the AI's best
  guess picks the subsets per scene.
- **The scan is kept** (owner, 2026-12-08): the cropped, straightened drawing is the permanent original of a scan and is
  never overwritten; with each figure's box and mask it rebuilds the original setup, so a drawing can be reopened as a
  scene, other figures dropped in, and a story made from it (M2 without AI, M4 with). It also serves as the story's
  thumbnail: "this is the picture, here is your story" (M4). Only the uncropped camera photo is discarded (privacy).
- **Touching or overlapping figures** are separated automatically where possible, and the user can adjust a figure's
  edges in detail in the review. Recommendation (2026-12-08): in M2 stay with OpenCV, which is already planned and needs
  no new dependency: distance transform + watershed to split touching shapes, GrabCut to snap a roughly drawn edge to the
  real one, plus zoom, brush, lasso and a cut line by hand. A learned, promptable segmenter (tap a figure → mask:
  MobileSAM, EfficientSAM or SAM 2 tiny, Apache-2.0 weights, on device via ONNX Runtime; Apple Vision instance masks on
  iOS 17+) is evaluated first: app size (~40 MB model), speed, quality on kids' line drawings and the F-Droid build.
  Avoid models with non-commercial licences (e.g. EdgeSAM). Kids' drawings are mostly outlines, which classic CV handles
  well; the learned model mainly helps where lines cross.
- **Tap-to-segment, owner (2026-12-10):** leans yes, because of the guiding goal "Ease of Use" (one tap per figure
  instead of mask editing); re-evaluated with the measured results of plan `segmentation-refinement` (how far seed
  taps get on the six real photos), then the owner decides app size versus quality.
- **Tap-to-segment, owner's decision (2026-12-10): yes, a spike right after the M2.5 batch and before M3.** MobileSAM or
  EfficientSAM-Ti via ONNX Runtime behind `FigureCutter`, measured against the same 18 actors as the seed taps
  (`expected.json`); the seed taps stay as the fallback and for F-Droid (ONNX Runtime ships prebuilt native libraries:
  the F-Droid build compiles it from source or ships without the model). Whether a model goes into the app is decided
  on the spike's numbers; the weights' and training data's licences (SAM, SA-1B) are checked in the spike.

### Voice quality (owner feedback, 2026-12-08): **PLANNED, in two stages**
The voice is correct but sounds like a poor computer voice: the app only sets the language, so the platform uses its
default (on iOS usually a "compact" voice). Decisions (2026-12-08):
- **Stage 1 (M2 batch, plan `voice-quality`):** use the best installed on-device voice per language, a voice picker with
  preview and a tempo setting, and explain how to install better free voices (iOS Premium/Enhanced voices). Never a
  network voice: the story text stays on the device.
- **Stage 2 (evaluation right after the M2 batch):** an own neural voice in the app (Piper via `sherpa_onnx`): same
  sound on every device, offline, helps per-character voices; costs app size, a native build for F-Droid, and maybe a
  voice download. It is decided before the recorded-lines ADR in M4, since both shape how the theater plays audio.
- Cloud voices are not pursued (cost per story, network, the story text would go to another provider).
- **Stage 2 evaluated (2026-12-10):** [evaluation](docs/evaluations/neural-voice.md). The
  runtime (sherpa-onnx, Apache-2.0) is fast and allowed, but there is no permissive German phonemizer (espeak-ng is GPL;
  the English lexicon drops unknown words such as kids' names) and Thorsten and most voices are fine-tuned from a
  research-only voice. Recommendation: no own voice yet; play lines as audio clips from M4 on (draft ADR-0010). The owner decided on
  2026-12-10 (next bullet).
- **Owner decisions on stage 2 (2026-12-10):** the owner listened: the Piper voice "Thorsten" sounds clearly better
  than the premium system voices, is available at once without a manual download, and sounds the same on iOS and
  Android. Decisions: a) playing lines as clips with a known duration (the ADR-0010 direction) is the prerequisite for
  any neural voice and for recorded lines: yes; b) no GPL exception for espeak-ng; c) no voices derived from the
  research-only lessac voice; instead a clean path: train Thorsten from scratch on its CC0 dataset. Next: the
  evaluation "Clean German neural voice" (TASKS.md, Evaluations; before the M4 audio ADR): a permissively licensed
  phonemizer for German and English including kids' names, the cost and effort of training Thorsten from scratch (the
  owner approves the estimate before anything is booked), bundling versus download on demand (a download changes a
  hard rule), and a wider search for other open TTS engines and models with permissive code, weight and dataset
  licences (including Thorsten-Voice's own models). Until then the system voices stay.
- **Voice decision (owner, 2026-12-17):** after the evaluation "Clean German neural voice"
  ([evaluation](docs/evaluations/clean-german-voice.md)) and listening to its samples: the **German default voice is
  Piper-Thorsten-CC0 with the apptor-g2p-de phonemizer** ("pretty good, let's ship it as German default"). The owner
  accepts the grey zone of apptor-g2p-de (Apache-2.0 as its publisher states, learned from espeak-ng's readings; no
  espeak-ng code or data ships). No training. Taken as recommended, the owner may revise: no CC BY-SA data in the app,
  the voice bundled with the app, built after M4's story flow as a clip source (ADR-0010). English: LJSpeech is "not
  very good"; maybe another good platform-independent English default later; a quick check of other English voices
  followed the same day, the English default is open until the owner has listened to it.
- **Final voice choice (owner, 2026-12-17, replaces the German choice above):** after listening to all samples:
  **German default: rhasspy's Thorsten medium** (retrained on 2026-11-09 from the clean "rdh" base, not lessac) **with
  apptor-g2p-de**; the CC0 Thorsten voice is not used. **English default: Piper `en_US-hifi_tts_92` medium with
  CMUdict + northlight G2P** (CC BY 4.0 data: credit Hi-Fi TTS and Cori Samuel on the app's licences/about page).
  "Ship them and make them the defaults." **When:** built first in the rest of M4, together with recorded lines (both
  play through the clip port of ADR-0010). **Distribution:** the owner wants the voices offered as downloads in the
  app without a server of our own; the options (store-hosted asset packs, a third-party host, the F-Droid build) are
  settled in that increment's plan (see the evaluation, "Distribution as in-app downloads").
- **The parent's Personal Voice (owner, 2026-12-17; built 2026-12-18, plan
  [personal-voice](docs/plans/m4-story-spike-5-personal-voice.md)):** the owner's own Apple Personal Voice can't be
  shipped with the app (iOS keeps it on its owner's devices), but the app uses it there: on iPhone and iPad (iOS 17+)
  the theater settings offer "Use my Personal Voice", which asks iOS once; the Personal Voice is then listed first in
  its language and speaks either every part or, with "Narrator only", only the narrator while the figures keep their
  voice. It stays a local system voice (ADR-0009); Android and devices without one don't show the option.
- **Own voices built (2026-12-19, plan [own-neural-voice](docs/plans/m4-story-foundations-1-own-neural-voice.md)):**
  the two default voices ship bundled in every build (owner, 2026-12-18: bundle now, store downloads later; app size
  accepted) and speak by default, offline, the same on every device; the system voices and the Personal Voice stay
  choosable. Every synthesized voice gives each role its own pitch and speed (owner, 2026-12-18); recordings are never
  changed. The settings hub gains "Language" (device, German, English) at the top, behind the parent gate, and
  "Licences" with the voices' credits. F-Droid: a follow-up (prebuilt ONNX Runtime).
- **iOS 16.0 minimum (owner, 2026-12-19, "Option 1 of course"):** the own voices need ONNX Runtime, and the only
  allowlisted binding with downloadable iOS builds (`flutter_onnxruntime`, MIT) needs iOS 16. The app's minimum goes
  from iOS 15.0 to 16.0; iPhone 6s, 6s Plus, 7, 7 Plus and SE (1st generation), iPad Air 2 and iPad mini 4 can no
  longer install updates. On Android the bundled models are copied once into app storage (about 150 MB, once per voice
  pack version), accepted the same day.

### Owner feedback after the M2 batch (2026-12-09): **PLANNED, see TASKS.md**
Tested on an iPhone and the Android emulator: premium voices, choosing figures and backdrops and playing work well;
cutting out works well on simple drawings with few figures, poorly where lines run into each other; the UI is not bad
but needs a design pass (look and feel, also UX). Requirements and their evaluation:

**0. Cutting out where lines run into each other: local first, AI only for hints.** Vision LLMs place boxes roughly and
can't draw pixel masks, so masks stay on the device. Local steps, cheapest first:
- *Seed taps:* the family taps once on each figure; a marker-based watershed / GrabCut between the seeds separates
  figures joined by scribbles (existing OpenCV, no new dependency). Best effort-to-gain ratio.
- *Colour and stroke cues:* a figure drawn in other crayons than the scribble it touches splits by colour clusters;
  thin bridges (single scribble lines) are cut by stroke-width analysis.
- *Tap-to-segment model on the device* (MobileSAM / EfficientSAM / SAM 2 tiny via ONNX Runtime; licences and size to
  check): one tap gives a mask; the strongest local option, costs app size (tens of MB).
- *AI scan as a hint (M3):* the vision call returns one rough box per figure, which seeds the local cut.
- Also reported: the cut-out options seemed to differ between iOS and Android; it is only the layout by screen size
  (owner confirmed).

**1. Orientation in every direction, not just left/right.** A boat seen from above, a spaceship in space, a figure
seen from the front. Proposal: a figure stores its *view* (side, top, front) and its *heading* (the direction it is
drawn pointing, in degrees; side view: right = 0°, left = 180°), or "no direction". The theater turns a figure towards
its motion by its view: side view → mirror, top view → rotate to the heading of the motion, front view → no turn.
Today's `left`/`right` maps to side view 180°/0°, so old data and scripts keep working (migration). Settled in an ADR.

**2. Everything cut out is a figure.** Characters, props and scenery are all figures with name, orientation and
(later) metadata; whether a figure acts in a story is decided by the script alone. Today's kind
(character/prop/scenery) becomes a *suggested role* (from the pre-sort or the AI), not a property that limits use.
Changes who owns the role (from `drawings` to the story): an ADR with a migration.
- **Superseded (owner, 2026-12-10, later the same day):** figures carry no role at all; roles exist only where a
  figure is placed in a stage set (see "Library and stage sets"). The decision below is kept as history.
- **Owner decision (2026-12-10):** the suggested role stays figure data in `drawings` and the script decides use
  (ADR-0011, plan `figure-roles`). The role marking matters mainly as *input*: is this figure an actor, a prop, part
  of the background, or a *movable part of the background*? It is a prominent choice in the review, and the AI uses
  it when writing. Example: a scenery with a castle as a fixed part of the backdrop (placed by the family or the AI);
  the castle's gate is cut out as its own figure but still belongs to the castle, and so to the backdrop, and can be
  animated. Prompt "A knight conquers the castle": the knight hits the gate, the gate wobbles and opens, the knight
  walks in. This works like figure parts: a figure can be *part of* another figure or a backdrop (with an anchor and
  a part label such as "gate"), and a saved backdrop can keep such parts as live layers instead of flattening them,
  so a script can animate them (wobble, open by rotating, sliding or scaling, hide). Lower priority than the rest of
  M2.5, but the M2.5 design must not block it: ADR-0011 and ADR-0013 carry the hooks; marking parts, the script steps
  for parts and the AI using them are later tasks (TASKS.md, M6, next to "movable parts").

**3. Backdrops as their own saved items.** a) From a drawing: the family marks per figure what is removed and what
stays (today all actors are removed); b) from an existing backdrop plus more figures → a new backdrop. Backdrops are
saved and marked as backdrops; recommendation: keep each backdrop's recipe (source + placed figures) so it stays
editable, plus a flattened image for the player.
Owner, 2026-12-10 (later): saved backdrops become *stage sets* owned by `stories` (see "Library and stage sets").

**4. Tags and views for organisation.** User tags on figures and backdrops (for organising, not describing). The
"hierarchy" (by source drawing, by story, by tag) is a view in the library, not a storage structure: the source
drawing is already recorded, story use comes from `stories` by id; the library switches the grouping (by drawing,
by story, by tag).

**5. Descriptive metadata for figures, backdrops and whole drawings.** What a figure shows, e.g. "girl" (what),
"human" (category), "young", "dress", "yellow dress" (attributes), "yellow" (colours); for a drawing or backdrop:
title, style, colours, brightness, mood. Kept apart from user tags. Purpose: the story model gets everything it needs
for a good script. Local first where it works: colours, brightness and size are measured on the device (OpenCV);
what a figure *is* needs a model: one AI scan per drawing (M3, the call that already names figures) returns names,
descriptive tags, orientation, suggested role, the drawing's title, style and mood, and rough boxes as cut hints; an
on-device classifier is an evaluation (licences of small vision models to check). All fields stay editable.

**6. Movable parts (later, a definite goal).** With metadata, a figure can carry parts: head, arms, legs as masks with
actions that depend on its class (head: turn/mirror; arm: raise, lower, reach; legs: walk, kick). Actions are fixed
patterns per class that a script applies to the marked parts. Parts can be suggested by the AI scan (optional) with
masks from CV or the family. Belongs to M6 (figure animation), together with the Animated Drawings evaluation.
Refined on 2026-12-10, see "Figure parts and action effects".

**7. AI cost, hosting and monetisation (evaluations, after the first AI story type works, repeated for each new story
type or major feature).**
- *7.1 Fixed-cost AI hosting:* own or rented model hosting (rented GPU by the month, serverless GPU, flat-rate APIs)
  with fixed cost and a quota instead of pay per call; measured against real calls per story from M4. "Backend" here
  means AI only: the server runs the models and stores nothing (owner, 2026-12-09); further backend features (sync,
  accounts, storage) are evaluated later, only when needed. Consequences: ADR-0001 (no backend) gets an AI-only
  exception, children's drawings pass through our server for processing (privacy, data processing agreements, kids'
  data law), operations.
- *7.2 Monetisation:* pass AI cost plus margin on, or low fixed costs that scale little. Options: credits bought in
  the app (cost + margin per story; store fees 15–30 %, digital goods need in-app purchase), subscriptions with a
  quota, a one-time "Pro" purchase for own keys (OpenRouter) or a local, self-configured AI over standard APIs
  (OpenAI-compatible). Free AGPL source and the F-Droid build stay; ties in with Q3 (free + paid hosted tier, dual
  licence).
- An own endpoint (OpenAI-compatible base URL) is technically small and can come with M3 in `ai_access`, behind the
  same consent; whether it is paid is part of 7.2.

**8. Export and share a story.** A story becomes one compressed file (ZIP: the versioned story JSON plus folders for
figures, backdrops and recordings) sent by messenger or email and opened in the app from Telegram, WhatsApp, Mail or
Files. Needs: an own file extension and MIME type registered on iOS (exported type, document types) and Android
(intent filters for the MIME type and extension), import that validates and migrates (schema, size limits, no path
traversal in the ZIP), sharing behind the parent gate (drawings and the child's voice). Moved from M5 to M4, right
after the story store, so beta families can swap stories.

### Owner feedback, part 2 (2026-12-09): **PLANNED, see TASKS.md**
**Cut tools: removed parts become figures.** Erasing or cutting a part away from a figure in the review should not
throw the pixels away: the removed part becomes a figure of its own (above a minimum size), so it can be joined with
other cut-out parts, e.g. into a new background element (joining already works). Small specks are still dropped.

**9. AI story generation (essential, builds on the AI scan).** Already planned in M4 (`ScriptAuthor` port + LLM
adapter); widened to three input types, built in this order:
- *Type a, the family's material:* one or more drawings, with or without a story prompt (plot, mood, style, maybe
  exact lines), with or without extra figures and backdrops, with or without roles for figures and how elements are
  used (also stated inside the prompt), with or without audio to use (for roles, scenes, effects, or without a stated
  purpose), with or without recording lines afterwards.
- *Type b, a plus the library:* the AI may add elements (figures, backdrops, drawings, audio) from the library based on
  their metadata and the prompt ("a dark story in pencil style with knights" → pencil-drawn knights and dragons whose
  metadata note dark colours or a dark mood). The app pre-selects candidates locally by metadata and sends only their
  text metadata (no images), the AI chooses.
- *Type c, prompt only:* the AI builds the story from all resources by their metadata (same local pre-selection).
- *After generation, a story editor:* navigate the story's main elements and change them without regenerating:
  lines (edit text, record, move timing), sound effects and music (swap, record anew, move timing), figures, props
  and backdrops (swap where possible). Regenerating the story or one scene stays possible.
- The quality of the AI scan (names, metadata, orientation, style) decides the quality of the scripts, so M3 comes
  first and its metadata is what types b and c search.

**10. Audio as library items, like figures.** Recordings and imported files are audio items without a fixed role but
with metadata, usable in many ways:
- *Spoken lines* of actors (first and most important; for the first versions, recording lines is enough).
- *Background music:* belongs to a scene or backdrop by default but can be used anywhere in a script; a first version
  assigns music to fixed points: whole story, start, end, a scene, a scene transition (easy to set by hand and to
  change after generation).
- *Sound effects:* like lines, a timeline step.
- *Every sound has an actor:* lines, effects and possibly music each belong to an actor; the backdrop (or the scene)
  can be an actor too. This goes into the script model early, so the speaker cues (11) work for every sound.
- Recorded in the app or imported (upload), with metadata set by hand or automatically (e.g. a transcript from
  on-device speech-to-text). One efficient internal format (AAC in `.m4a`, mono; see "Recorded lines").
- Who owns the audio items (a new module next to `drawings`, or `stories`) is an ADR before the first recording feature;
  a new top-level module is the owner's decision.

**11. Speaker cues: show who is speaking or making a sound.** While a line or sound plays, its actor gets a visual
cue. Start simple and neutral so it fits drawings and stories of every style, chosen per story, and looks natural:
- *Outline glow:* a soft, pulsing halo along the figure's outline (from its mask), in a light neutral colour or the
  figure's own main colour; for a backdrop as actor, a gentle brightness pulse or a soft vignette of the whole stage.
- *Wiggle:* a small left/right rock (a few degrees) or a little bob; for recordings it can follow the audio's loudness,
  for TTS a steady speech rhythm.
- *Spotlight:* the other figures dim slightly while the actor stays bright (a soft light cone as a variant); very
  neutral, works with any style.
- More proposals: a "breathing" scale pulse, a small hop when a line starts, the caption as a speech bubble pointing at
  the speaker.
- Later, for AI-written scripts, a wider range chosen from the metadata of the sound and the actor: tints, colour
  shifts, shape changes, e.g. thunder on a landscape → the backdrop or the whole scene flashes.
- First version as soon as possible: it needs no AI. `say` steps already name their speaker, so the cues can come as
  theater code with a story-wide style; a per-story field (and per-step effects for AI scripts) comes with the next
  script format change.
- **Decision (owner, 2026-12-09; planned 2026-12-10 as `docs/plans/m2.5-figure-model-library-1-speaker-cues.md`):** v1 is an app setting for the
  default cue style, "none" plus five styles (outline glow, wiggle, spotlight, breathing scale pulse, a small hop when
  a line starts), with a live preview; the wiggle follows loudness only where real audio exists, otherwise a steady
  speech rhythm. The caption style is a separate setting (bottom band or speech bubble with its tail pointing at the
  speaker), because it combines with any cue. Both sit next to the voice settings, behind the parent gate. When the
  narrator (later also the backdrop) speaks: a gentle vignette pulse for glow and spotlight, nothing for the motion
  styles. A per-story override comes with the next story or script format change (M4 story store); no format change
  in v1.

### Figure parts and action effects (owner, 2026-12-10): **PLANNED, see TASKS.md**
Owner request: use *part of* for animation, both for parts of things (a door, a gate) and for body parts (head, arms,
legs); the AI scan should identify such parts; check how far we get without it. Three routes were named: (1) cut parts
out as sub-figures (`partOf`), (2) note movable parts in the metadata and move them by transformation, (3) note them
in the metadata first and, when needed, either cut them out as a sub-figure or animate them by transformation. Also
whole-body transformations that express story actions, especially for AI scripts: the knight hits the dragon on the
head with his sword, and the dragon's head bends down, or the whole dragon is briefly squashed flat.

**Decision (owner, 2026-12-10): route 3.** A part is recorded once as figure metadata and used in two ways:
- **Part description (metadata, `drawings`):** a label ("head", "arm", "gate"), a region (rough box from the AI
  scan, refined to a mask on the device), a pivot or anchor point, and a motion class (bend, swing, open, slide,
  wobble). It costs nothing until a story uses it, and it gives the AI the words to write with ("the gate opens").
- **On demand, one of two renderings.** *In place by mesh deformation* (`drawVertices`; bend the head, swing an arm
  a little, a gate that wobbles): no hole in the figure, the child's pixels stay as they are, best for small motions.
  *Cut out as a sub-figure* (`partOf` with the anchor, ADR-0011's hook): for large motions or when something lies
  behind (a gate that opens shows the dark inside; an arm lifted away leaves a gap that is filled with the figure's
  own colour or the paper). The script describes the motion; the player picks the rendering (see "Who decides
  what" below).
- **Whole-body action effects** are their own step, independent of parts: squash flat, stretch, tilt, bend, shake,
  wobble, spin, hop, fall over, grow and shrink, anchored at the figure's feet. Most need only transforms (scale,
  rotate, skew), which Flame does today, so they can come early (M4, with the script format change) and give AI
  scripts a strong vocabulary at once. Bend needs the mesh (M6).
- **Who decides what (owner question and decision, 2026-12-10).** Three levels: the *intent* ("the knight hits the
  dragon on the head"), the *motion* (the sword arm swings forward at 2.0 s; the dragon's head bends down 30° at
  2.2 s for 0.4 s and springs back) and the *technique* (deform a mesh, or cut the head out and rotate it). The AI
  writes the motion concretely into the script, so motions fit together in timing, direction and strength; the
  metadata offers it the motions each part supports, with ranges ("head: bend up to 40°, nod, turn"; "gate: wobble,
  swing open outwards"). The technique stays with the player: the AI cannot see the pixels (whether a cut leaves a
  visible gap, whether a part is already cut out), and a script that names no technique survives swapping a figure
  in the story editor. Most motions imply the technique anyway (a gate swinging open by 90° must be cut out, a head
  bending by 30° can be deformed in place); where it is open, the AI may add a hint (detach or in place) that the
  player follows when it can. **Macros** such as "hit" (wind-up, strike, reaction) expand into concrete steps in
  `story_script` before validation: the AI may use them as shortcuts or spell everything out, the player only ever
  plays concrete steps, and the editor shows them.
- **Graceful fallback:** a script step aimed at a part the figure doesn't have falls back to a whole-body effect
  ("hit on the head" → the head bends if a head is known, otherwise the whole dragon squashes). Scripts never fail
  for a missing part, and the LLM format offers effects for whole figures from the start.

**How far we get without the AI scan (assessment 2026-12-10; to measure in the parts spike):**
- *Geometry finds candidate parts, not names.* Skeleton and distance transform of the figure's mask show thin
  protrusions (arms, legs, tails, a sword) with their joints where they meet the body; a roundish blob on top of a
  humanoid is a likely head; closed shapes inside a figure (contour hierarchy) are likely doors and windows. This
  works on simple and stick figures with free limbs, and poorly on dresses, filled shapes and parts drawn over the
  body. Names stay generic ("upper part", "protrusion", "inner shape"), which is enough for some motions (an upper
  part that bends reads as a nodding head), but not for the AI to write with.
- *Pose models for kids' drawings:* Animated Drawings (code MIT) finds the joints of humanoid drawings with trained
  models; on the device that needs an ONNX export of its models (weight licences to check). Humanoids only.
- *The family marks parts:* a tap on the part (with tap-to-segment or the seed taps it becomes a mask) and a tap on
  the joint. Always works, and the tap-to-segment spike makes it cheap.
- *Semantic labels* ("head", "sword", "gate") come from the AI scan (M3: label, rough box and pivot hint per part)
  or from the family; masks always stay local. Without the AI scan, parts are a manual or semi-automatic feature,
  which is fine for the family's own figures and a good offline fallback.

### Library and stage sets (owner, 2026-12-10): **PLANNED, batch M2.6, see TASKS.md**
After the M2.5 batch the owner reworked the figure model once more: the library holds role-free things, and the
setup a story starts from becomes its own composed item, the *stage set* (German UI "Kulisse", English UI "Stage
set", code and docs `StageSet`). Plans: TASKS.md, M2.6; architecture: ADR-0015 (drafted in plan
`background-plates`).

1. **Figures are role-free library items.** A cut-out is saved once, with its metadata (ADR-0014), orientation
   (ADR-0012) and tags; it has no role and no "can speak". More rounds on the same image create extra or combined
   figures through an explicit "Cut more from this image". The review loses its role panel and "Check the roles".
   *Why:* a figure's role depends on the story setup it is used in (a bush is background in one stage set and a
   talking actor in the next); a role on the figure was either wrong for half the uses or had to be overridden.
2. **The background plate is a figure.** Each extraction also saves the image's background with all cut figures
   removed and the holes filled believably, as a figure of its own. v1 fills holes with OpenCV's inpainting (already
   used since M2: `cv.inpaint`, Telea, in the `photo` module of ADR-0008) combined with the paper colour and texture;
   learned inpainting (LaMa, MI-GAN) is a separate evaluation. *Refined by the owner the same day, see "Hole filling"
   below: the fill comes from the surroundings, not from the paper.* *Why:* a stage set is composed from figures, so the
   drawing's background must be one too; a believable fill matters because the actors move away from where they were
   drawn.
3. **Stage sets.** A separate composition step: compose from any figures (background plates included), then place
   further figures. Only in a stage set does a placed figure get a **role**: *fixed* (part of the background, never
   moves), *movable* (a prop the story can move) or *actor* (moves and speaks by default). Each placed figure also gets
   a switch **"speaks / makes sounds"** (on for actors, optional for fixed and movable) and a **name**, a
   **description** and **tags**, all scoped to that stage set and sent to the AI later as text. A fixed figure that
   speaks or makes sounds is **not flattened** into the flat image: it stays its own non-moving layer, so speaker cues
   can highlight it (ADR-0013's live-layer hook). Each stage set has a **title** and a **setting description** for the
   AI. A stage set is the starting setup of a story. *Why:* roles, names and descriptions belong to the setup a story
   starts from, not to the drawing, and the AI writes better scripts from a described setting.
4. **Stage set from an image directly:** mark the parts to take out; the rest becomes a fixed background plate (a
   figure) as the stage set's base. Builds on the M2.5 backdrop editor's keep/remove per figure (ADR-0013).
5. **Wide stage sets in the first batch.** A stage set can be an ordered row of screens (refined by the owner the same
   day: up to six screens, see "Owner answers" and "Trimmed batch" below), each the size of the stage,
   that figures move between. The script already has `Pan` (figures in both scenes glide across) and `Travel` (a
   repeating tile scrolls); a repeating tile between screens maps to `Travel`. Goal: no script format change (if one is
   needed, it is a storage format bump with migration). A play-through preview walks the screens with pans; a free,
   fluid camera comes later. *Why:* travelling stories ("the knight rides from the castle to the dragon's cave") are
   the most asked-for kind, and the player can already pan and travel.
6. **Ownership.** `stories` owns stage sets; saved backdrops move from `drawings` to `stories` and become stage sets,
   with a migration of existing data. `drawings` becomes the role-free asset library: images, figures (background
   plates included), their metadata and tags. Rendering a flat image needs OpenCV, so it stays a capability of
   `drawings` behind a port that `stories` calls (`stories → drawings` is already allowed). Existing suggested roles
   (ADR-0011) migrate as starting roles into the stage sets made from the existing saved backdrops and are then
   dropped from figures. A new ADR (0015) supersedes ADR-0011's role part and ADR-0013's ownership part.
7. **Overview:** the library gets the tabs **Stories** (placeholder until the M4 story store), **Figures**, **Stage
   sets**, **Images** and **Sounds** (placeholder until audio items in M4/M5). The app shell hosts the tabs from each
   module's screens. *Why:* one place to find everything a story can be made from, named as the family thinks of it.
8. **AI inputs (M3/M4, not planned yet).** A story can start from a stage set; a plain image (the AI splits and
   categorises); a stage set plus figures; or an image plus a stage set plus figures. The stage set's roles, names,
   descriptions and tags and the figures' metadata go as text only; the privacy rules stay as they are.
9. **Vector graphics: no change.** Raster stays the source of truth; OpenCV contours are the vector outlines, as
   derived data. Full vectorisation (VTracer) stays in the animation research, for "turns into" morphing. *Why:*
   kids' crayon textures are the charm and survive only as pixels; outlines are enough for glow, hit areas and parts.
10. **Order.** M2.6 runs right after M2.5, before M3 (the tap-to-segment spike moved to after M3, see "Trimmed
    batch"); the usability review with agent tooling follows the M2.6 batch. The M3 AI scan writes descriptive metadata only, no roles; the AI suggests roles
    when a figure is placed in a stage set or when it builds a stage set from an image.

**Owner answers to the M2.6 planning questions (2026-12-10):**
- **Screens:** up to **six** per stage set, with **upward movement** too ("maybe 6 screens… also we need the option
  to do upward movement through scenes"), and "a screen or set of screens which just keeps scrolling, repeating
  itself for a while" (the script's `Travel`). Consequences: Q8's scene cap goes from 3 to 6 (product decision,
  superseding the 3-scene part of Q8); the screens form a *path* in which each way goes left, right, up or down
  (planner's recommendation); `Pan` and `Travel` learn up and down and a travel may loop a segment of up to three
  tiles: a script and storage format change (v2 with migration), in M2.6 "as soon as possible". *Changed by the
  trimmed batch below:* M2.6 builds a horizontal path with one repeating tile; up, down and multi-tile loops come
  with the M4 script format change.
- **Cast cap:** raise it with M4. In M2.6 the editor shows no limit and a hint above four live figures; a show casts
  the first four (actors, then fixed figures that make sounds, then movable props) and paints the rest still.
- **Starting size:** no format change now; the editor keeps live figures within 0.5–2.0, and `Placement` gets a scale
  with the M4 script format change.
- **Order** of the batch: as planned (plates, tabs, stage sets, role-free figures, from an image, then the script
  change and wide stage sets, then the evaluation). *Changed by the trimmed batch below.*
- **Evaluation downloads:** yes, local only: Python packages and model weights in a gitignored throwaway folder,
  deleted afterwards; nothing enters the repository or the app.

**Hole filling (owner, 2026-12-10):** "filling in the holes of the cutouts needs to get some attention: we can not just
use paper style, who knows if the surrounding area looked like that? we need to find a better solution that blends
colors and patterns from the surrounding area maybe? add an evaluation of the results of your new plan and a spike to
research and test other options - later maybe we have the option to let the ai do it?" Decisions:
- The plate's holes are filled **from the surrounding area**: colours and patterns that run into a hole (sky, grass, a
  coloured wall, hatching) continue through it; paper colour or texture appears only where the surroundings are
  paper. v1 (plan `background-plates`): OpenCV inpainting (Telea) for thin holes and a patch-based exemplar fill for
  larger ones, because dartcv4 offers Telea and Navier–Stokes but no `xphoto` (FSR, shift-map), and an exemplar fill
  reuses the drawing's own crayon pixels. *Why:* the paper blend invents a colour the drawing may never have had, and
  a smeared or wrongly coloured hole shows exactly where an actor stood.
- The plan **evaluates its own result** on the six real photos and synthetic cases (colour boundary, hatching, plain
  paper) with before/after images and a short rubric (`docs/evaluations/background-fill.md`); the owner's visual
  review is its acceptance.
- A **spike "Hole filling: research and test"** (replacing the learned-inpainting evaluation) measures classical
  methods (Telea, Navier–Stokes, FSR, exemplar/PatchMatch), learned on-device models (LaMa, MI-GAN and others, with
  licences, size and speed) and describes AI image models through `ai_access` as a later option, on the same set and
  rubric, with a recommendation.
  *Note (2026-12-20):* the spike that ran it (plan 10 of "Story writing", background-clean-up-spike) left the learned
  models out by its Decision 4, because their training data (Places2, CelebA-HQ) is licensed for non-commercial
  research only; that decision predates the owner's acceptance of such training-data terms for EfficientSAM (SA-1B,
  2026-12-19). Hence the separate on-device inpainting models spike (see "Free and local models (owner, 2026-12-20)").
- **AI hole filling later** (after the AI is connected): only the cropped region around a hole, after parent consent,
  never in the background, with `data_collection: deny`, only through `ai_access`; its cost per image counts toward the
  monetisation evaluation; the spike decides whether it is worth doing.

**Trimmed batch (owner, 2026-12-10):** the M2.6 batch keeps the data-model work and drops the polish. *Why:* "the core
promise (photo → AI story → show) has never run end to end. The data-model work stays; polish waits until real AI
stories show what matters." Decisions:
- **Batch:** background plates (with the better fill and its evaluation) → library tabs → stage sets → role-free
  figures (default roles since 2026-12-11, see below) → stage set from an image → wide stage sets, which closes the batch.
- **No script format change in M2.6.** Vertical directions (`Pan` and `Travel` up and down) and travels that loop
  several tiles move into the **M4 script format change**, which already bundles `Placement.scale`, the raised cast cap
  and the speaker-cue style per story: one storage format bump, one migration. The planned script plan is dropped
  (its scope is the M4 line in TASKS.md).
- **Wide stage sets, smaller:** up to six screens (`ScriptLimits.maxScenes` 3 → 6: a limit, not a format change, so
  Q8's six scenes still come in M2.6), a horizontal path (each way left or right), a way with one repeating tile
  (`Travel`), a play-through with `Pan`. The stage-set format v1 keeps the general shape (ways up and down, loops of up
  to three tiles), so M4 needs no stage-set format bump; until then the editor offers left and right and one tile,
  and validation rejects the rest (planner's decision).
- **Hole-filling spike after M4**, not in the batch: an Evaluations line in TASKS.md with its scope and the approved
  local downloads (`opencv-contrib-python` included, for FSR and shift-map); it gets its plan when it is due, against
  the code of that time.
- **Tap-to-segment spike after M3:** re-evaluated once the AI scan's rough boxes can seed the cut.
- **Afterwards:** after M2.6 straight to M3 and M4 story type a; the usability review with agent tooling runs after
  M2.6.

**Default role per figure (owner, 2026-12-11)**, after checking M2.5 on the phone: "if i add figures to a stage set
they should not all become background, they will be what their suggested role is by default -> from that follows that
we can keep a suggested role or default role as tag or property on every figure. that's what they get when dropped
into a scene and no other info is available." Decisions (the owner chose to amend the batch now rather than later):
- Figures keep a **default role** (fixed / movable / actor, mapped from the suggestion: background element → fixed,
  prop → movable, actor → actor) and a default **"makes sounds"**; the scan's pre-sort sets them, the figure sheet
  edits them, M3's AI scan may fill them.
- A figure placed in a stage set starts with them (plates fixed and silent); in a stage set made from an image, a
  taken-out part whose default is fixed becomes movable. The stage set's role stays the only role a story uses.
- The review stops asking about roles (no role tiles, no "Check the roles").
- Plan 4 "Role-free figures" becomes "Default roles" (revision 2); plans 3 and 5 get revision 2; ADR-0015 is amended.

### Scenes and AI scan output (owner, 2026-12-13): **PLANNED, M3 + spike first in M4 (decided 2026-12-18), see TASKS.md**
Idea (owner): the AI scan gives a good first result; the family adjusts it and starts defining scenes. A scene is a stage
set (or one screen of it) plus figures with lines, sounds and actions over time. The AI generates scenes from the
family's input, so places and timings come out right without placing everything by hand; the family reviews each scene
and asks for changes. A whole story is then a series of such scenes, generated and reviewed the same way.

Facts at the time (code, M2.6): a stage set holds up to six screens, each with its own background (a plate or paper),
joined by ways that may carry a repeating tile; played, each screen becomes one scene of the script. So today one screen =
one background = one scene, and a stage set is a sequence of them.

**Decided for the M3 AI scan (owner, 2026-12-13):**
1. A scan session takes several photos; **one AI call per photo** (each photo its own consent, cost and retry; a simple
   output format). Recognising the same character in two photos may come later as a text-only step; the output leaves
   room for a "same as figure X" hint.
2. Output per photo: per figure a name, descriptive tags, orientation, rough box, **default role and "makes sounds"**,
   room for parts; per drawing a title, themes, style, mood **and a suggested stage set title and setting**.
3. **Stage set drafts are built on the device**, without another AI call, by the "stage set from an image" flow filled in
   by the AI: fixed parts stay in the plate; movable figures and actors are taken out and placed where they were drawn,
   with their default roles; the family adjusts and saves. With several photos the result is **one stage set with one
   screen per photo by default** (up to six screens), with a switch to **one stage set per photo**.
4. The stage set format stays as it is until the M4 format change (`stories.sqlite` v1). Changes such as a scrolling or
   transformed background, or several stage sets per scene, come out of the spike.

**Spike, first in M4 (owner, 2026-12-13), to answer for good before the rest of M4 is planned:**
- Scene and stage set: one screen = one scene (today), or one scene across several stage sets or screens? Is a stage set
  tied to one background, and what follows for the scan output (one stage set per image as the starting point)?
- Background behaviour as part of the stage set: scrolling (looped tile or wide image) and later transformations
  (day → night, weather).
- Story inputs: stage sets; or backgrounds and figures; or just one or more photos → a story of one or more scenes.
- Generation flow; the variants should be able to exist side by side if possible: (a) scene by scene from the user's
  input; (b) outline first, then scene by scene; (c) outline and all scenes in one call. **Starting point unless another
  variant is technically more sensible:** one call per story, then the family reviews all scenes, then one call per
  round of change requests for the whole story (only the changed scenes are regenerated). **Optional:** the AI first
  writes an outline with a scene overview for approval.
- Change requests: collected while reviewing scene by scene, carried out in one batch.
- Whether manual fine adjustment (dragging places, nudging timings) sits next to the AI adjustment in v1.
- The script and storage format this needs (a scene referring to a stage set instead of a copied backdrop, with a
  snapshot for `.story` export), as input to the M4 script format change; quality, cost and time per scene measured on
  the real photos.

**Decided after the story spike (owner, 2026-12-18; [evaluation](docs/evaluations/story-generation.md),
[ADR-0018](docs/architecture/adr/0018-parts-of-stories.md)):**
1. **Flow:** one call per story (outline and all scenes), the family reviews all scenes, one call per round of change
   requests; the outline is shown in the review, not approved separately. The app keeps untouched scenes itself.
2. **Story model:** Muse Ember 1.1 at `low` as the default, Claude Haiku 5.5 as the fallback, in a story slot of its
   own in the AI settings (model names stay configuration).
3. **Scene and stage set:** one scene = one stage set screen, optionally opening with a journey from the previous
   screen. Stage effects (sparkle, day and night, rain, wind) over the background. A background change within the
   story is a screen transition to another stage set screen that keeps the figures the story names (owner: "changing
   the background is also fine - that might be done by doing a screen transition while keeping the relevant
   figures").
4. **The M4 format change** holds: a placement scale (0.1–3), a cast cap of 6, stage effects and figure effects (bow,
   stretch, shake, jump), ways up and down, a `transform` step within a scene and a role's figure per scene, a scene
   referring to its stage set screen, stored text limits. In the app a scene refers to the stage set screen by id; only
   an exported `.story` file carries a snapshot (plate and figures), so it plays on a device without that stage set.
   Not now: loops inside a scene, a speaker-cue style per story.
5. **Characters:** a character link between figures ("the same being") lives in `drawings`, set by hand and suggested
   by the same name; a story role plays a figure per scene; stage set figures need no actor or character id.
6. **Role changes from the prompt:** generation may give a fixed figure a role; the review asks before it is taken out
   of the background. Figures a story leaves out stay on stage as placed.
7. **Manual adjustment in v1:** drag a figure's start place and pinch its size per scene; no manual timing (change
   requests cover it).
8. **Per-field limits** (asked in the schema / stored): title 40 / 1,000, role name 30 / 1,000, outline summary
   200 / 2,000, narration line 160 / 2,000, dialogue line 120 / 2,000, stage wish 160 / 2,000.
9. **Structure:** `stories` gets enforced inner parts (`stage_sets`, `writing`, `sharing`, `library`); no `stage`
   module for now (ADR-0018).
10. **Order of the rest of M4** (changed the same day, see "After the architecture review and the UI/UX
    exploration"): own voices and recorded lines first (2026-12-17), then the parts of `stories` with
    `FigureCatalog`, the format change, the writer, the prompt screen with review and change round, manual adjustment.
    Before the rest of M4 is planned: the agent's UI/UX exploration (after plan 5).

**From watching the stories on the iPhone (owner, 2026-12-18):**
- On a journey the travelling figure stays in the middle, hopping or walking, while the backgrounds move; the figures
  of the target screen belong to that screen and arrive with it.
- A figure keeps its scene scale while walking in and travelling, and changes size only when the story asks for it.
- The background between two screens shows what you travel through (a city, woods, or a generic moving or blending
  background, e.g. in the colours of the start and end screens), not versions of the same room.
- Mouths as figure parts, moved while the figure speaks (up and down, or a shake).
- A spike on an AI background clean-up: remove the figures from a background and generate a clean, empty one
  (paid image requests only with the owner's key and go-ahead). Otherwise figures look nicer on a separate background
  drawing without cut-outs.

**Story modifiers (owner, 2026-12-18):** stories from the same figures and the same basic prompt, or from no prompt at
all, should vary through general inputs: a mood or tone (funny, serious, sad, and a few more, e.g. exciting, calm
bedtime, spooky-but-kind), a style (e.g. fairy tale, rhyming, slapstick) and prepared prompts or story seeds to pick
from. A spike before the writer finds a small set of modifiers that clearly change the stories, measured with the story
spike's eval tooling on the same inputs (difference between modifiers, story validity, cost; paid requests within the
rest of the eval key, about 0.96 USD, or the owner's new key), including the "no prompt" case (figures and stage set
only). Its result, the modifier list and how the writer's prompt and the prompt screen take them, feeds the writer and
the prompt screen plans (TASKS.md, M4).

### Stage sets from images, and where things come from (owner, 2026-12-14): **PLANNED, see TASKS.md (M2.6 follow-ups)**
From the owner's phone check of the M2.6 batch.

**Principle: reuse screens and flows.** The app stays modular: a task that already has a screen or flow reuses it from
every place that needs it. It is not built a second time in another place or another way. New needs are met by making
the existing flows more accessible, clearer and better connected.

1. **"Screen" becomes "scene" in both languages** ("Szene" / "scene"). A screen of a stage set plays as one scene; if
   that ever changes, the word changes with it.
2. **"Add scene" is a dialog with two ways in.** From figures: the existing background list with a filter by default
   role. Any figure stays allowed as a background. From an image: the same "stage set from an image" screen as the
   image's "Make a stage set", whose result becomes the new scene.
3. **Several images make one stage set,** one scene per image (up to six), by running that same flow per image. The M3
   AI scan drafts (one stage set with one scene per photo) build on it.
4. **A stage set from an image doesn't need a cut.** The whole image can become the background, with nothing taken out.
5. **What comes from an image is one tap away.** The image's menu gets "Existing figures" and "Existing stage sets".
   They open the Figures or Stage sets tab in its "by image" view at that image. No new screen and no new data.
6. **Show:** the speaking glow must be clearly visible, and figures don't bounce in between unless something asks for
   it (a script step or a setting).
7. **Words:** a short glossary in the docs ([docs/glossary.md](docs/glossary.md)).

### AI access (owner, 2026-12-14): **PLANNED, M3 batch "Stable base & AI access"**
- **Models:** one model per task as a setting (M3: the scan's vision model; M4: the story model). The default for the
  scan is picked by the AI-scan evaluation on the real photos (quality, cost, time), and the owner confirms it.
- **Own endpoint:** wanted (an OpenAI-compatible base URL, e.g. a local server); the client takes a base URL from the
  start, the settings come as the last plan of the batch "AI scan".
- **Login:** the parent signs in with their own OpenRouter account; every install uses the same return address in the
  app. The owner's test of an app address (`kritzeltheater://`) ended on the OpenRouter homepage, so the app uses the
  documented localhost return address (ADR-0016, plan connect-openrouter).
- **Cost:** the app suggests a **5 USD limit** on the key it creates (the parent can change it); costs are estimated
  from the model's prices before a send and read from the response afterwards.
- **Cost gate (owner, 2026-12-17, architecture review A7):** after the one-time consent, paid requests need no parent
  by default. In the AI settings (behind the parent gate) the parent can switch on "Ask a parent before paid
  requests" with a daily limit (default 0.50 USD): a paid send whose estimate would take today's spend over the limit
  shows the parent gate first, and passing it allows that one send. Free models (`:free`) never ask. Today's spend is
  kept on the device as one number for the day (the provider's reported costs, else the estimate); nothing about the
  requests is kept. Built in plan scan-follow-ups; the gate as a code or a maths question is an M5 task.
- **Order:** "The story model receives all metadata" moves to M4 (it needs the `ScriptAuthor` port); the
  tap-to-segment spike is a single plan after the batch "AI scan".

### AI scan, details (owner, 2026-12-15): **PLANNED, M3 batch "AI scan"**
Answers while planning the batch "AI scan" (`docs/plans/m3-ai-scan-*`):
- **The AI scan helps with cutting; the cut stays on the device.** One request per drawing (the straightened sheet)
  returns rough boxes with names and roles; the phone cuts inside the boxes (GrabCut) and splits merged figures. Masks
  never come from the AI. Without this, scanning per figure or per stage set would have been the simpler way.
- **Output:** per figure a name, default role, "makes sounds", orientation, a size class as a starting scale (a mouse
  is smaller than a house even when drawn the same size), what it is, a short description and tags; per drawing a
  title, a description, tags and a suggested stage set title and setting. A description, not a story prompt: it flows
  into stories later.
- **Tags by category with a prefix** (`style:elegant`, `mood:sinister`, `form:…`), with a word list per category where
  it helps; a small spike on the evaluation's answers fixes them. They help story generation build a better story.
- **The step:** "Let the AI analyze and name the figures". Analysed drawings and stage sets are marked; analysing again
  asks first and shows the cost.
- **Results are applied directly**, then a simple pager through all elements: each field editable, with a small undo
  back to its value before the AI. What the family set itself is never overwritten.
- **Stage sets:** drafts from the scan through the "stage set from an image" flow; a hand-built stage set can be
  analysed as a whole composition (description and tags).
- **Role suggestions** are the scan's default role (the separate line is dropped); whether story generation may change
  roles is researched in M4.
- **Parts are a separate action, not part of the scan:** on one figure or on figures picked in an image, a request per
  cut-out figure returns its parts (label, short description, rough box, attach point, what it is attached to, the
  kind of connection: joint, held, worn, fixed). They are the groundwork for (a) animating a part inside its figure and
  (b) cutting it out as a figure of its own and attaching it again, with the attachment point on both figures and the
  kind of attachment, so characters can be recomposed and joints adjusted (M6 parts spike). The app action is built
  only if the evaluation's parts look useful to the owner.
- **Figure editor as a goal for the parts work:** build figures from different parts and define their relationships;
  explored with the M6 parts spike.
- **Same figure, characters and roles:** a figure is one cut-out; a character groups figures that are the same being
  (the scan's reserved "same as" across photos, set by hand, also from a stage set, or hinted by the same name); a role
  is a story's cast member and may later change its figure from scene to scene. Where these live, scene transitions
  for such changes, and whether stage set figures need an actor id are a spike with the first M4 spike; stage set
  figures get no actor id in M3 (stage sets are reused across stories, and their format stays until M4).
- **Offline batch after M4's story flow:** the own endpoint (plain http allowed only in the home network and on the
  device, behind the parent gate with a warning), the on-device tag classifier and the tap-to-segment spike, bundled as
  "offline" features.

### AI scan: model, parts, tags (owner, 2026-12-16): **DECIDED, plan ai-scan-contract**
After the evaluation ([ai-scan](docs/evaluations/ai-scan.md)):
- **Default model:** first the free `meta/muse-ember-1.1:free`; OpenRouter withdrew it the same day, so (owner,
  2026-12-16, "We follow your recommendations as per above"): default `meta/muse-ember-1.1` (paid, the same model,
  about 0.08 cent per drawing) at reasoning effort `minimal`. The model choice lists the recommended models first,
  in this order: `meta/muse-ember-1.1:free` at `minimal` (only while OpenRouter offers it), `meta/muse-ember-1.1` at
  `minimal`, `anthropic/claude-haiku-5.5` at `medium`; then the others. The price shows beside each model; no
  separate "free" selector.
- **Daily limit:** when a free model's daily limit is reached, a clear message with the reset time and the way out
  (a paid model, or 10 USD of credits for 1,000 free requests a day).
- **Parts (plan 7): go**, as proposed: the normal scan doesn't ask for parts; only an explicit request per figure or
  set of figures.
- **Tags in English** ("we do not need to return words twice"): fixed word lists, stored as English ids and shown
  translated by the app, for form, style, mood, character, pose and technique (as for role, orientation, size class
  and colours); open English words for kind, theme and setting, shown in English for now ("Let's skip that for now
  and go with english"; translating them is a low-priority research line). Names, descriptions, titles and the
  setting text stay in the app's language; the family's own tags stay as typed.

### M4 start: the story spike (owner, 2026-12-17): **PLANNED, M4 batch "Story spike"**
Answers while planning the first M4 batch (`docs/plans/m4-story-spike-*`):
- **The spike comes first and is the gate:** the rest of M4 is planned from its answers.
- **Budget:** the spike's story requests use the rest of the test key (about 2.13 USD); if that looks too little, the
  spike asks the owner for a new key.
- **Watching the results:** the generated stories play on the real stage through a developer-only player (outside the
  shipped app), so the owner judges them as a show, not as text.
- **`drawings` stays one module** with enforced inner parts (scanning, review, library, rendering, AI scan, handover);
  no data moves; a real split can follow those seams later.
- The open items of the batch "AI scan" (the "found by the AI" mark, the flaky speaker-cue test, better split seeds)
  and the clean German voice research join the same batch.
- **Architecture review after every batch** (`isaqb-software-architect`); its findings go into the next batch. The
  review of the batch "AI scan" found 14 issues; all are planned (plans 1–3 of "Story spike", TASKS.md).
- **Cost gate for paid AI requests (finding A7):** a setting in the AI settings, **off by default**: when switched on,
  the parent sets a daily limit, and a paid request that would go over it asks for the parent gate first. Free models
  never ask. The parent gate itself probably becomes a code or a maths question later (M5).

### AI scan device check (owner, 2026-12-18): **DECIDED, single plan ai-review-fixes; entry point PLANNED, M4**
After the owner's device check of the AI scan on the phone ("AI scan looks pretty good, parts scan too … Parental cost
gate looks fine too"):
- **Back into the background without a parent gate:** a figure the AI found wrongly can be put back into the picture's
  background from "Check the AI's results" (it is deleted and the picture's background plate painted again without
  it). "No parent gate, this is not a delete anyway it's a correction of a bad scan": a plain Yes/No confirmation
  guards against a mistaken tap; the Figures tab's delete keeps its parent gate. Editing a figure and sending it to the
  AI again is a later task.
- **Back goes to the previous picture** in a multi-photo scan and in the AI results, instead of leaving; **undo and
  redo** take turns on every value the AI set.
- **Story generation entry point:** the Stories tab has a "Generate story" button: a story from pictures, from stage
  sets or from figures, with or without a prompt (more options later); the same screen opens from the Pictures, Stage
  sets and Figures tabs (reuse-screens rule).

### After the architecture review and the UI/UX exploration (owner, 2026-12-18): **DECIDED; resources PLANNED as a spike**
After the architecture review of the batch "Story spike" ([report](docs/evaluations/architecture-review-story-spike.md))
and the agent's UI/UX exploration ([report](docs/evaluations/ui-exploration-story-spike.md)):
- **Order of the rest of M4** (review B1, "okay as proposed"; replaces decision 10 above): the fixes from the
  exploration (with "a figure put back into the background is never offered again", "fix that soon"), the resources and
  audio architecture spike, the own neural voice, the parts of `stories`, the M4 script format change with the
  recording reference, the story store, the story modifiers spike, the writer, the prompt screen with review and change
  round, record a line in place with the story editor v1, manual adjustment; the AI background clean-up spike alongside.
- **Recordings and resources** (review B2): "audio can be a toplevel module i guess. recordings should be handled
  similarly to drawings and figures. we should track which recordings are used where, similar to figures etc. so we can
  search for them. we probably should also be able to add tags to recordings. Maybe recordings and drawings etc. all
  fall under "resources" type with common things like owner, tags, name, description, story and stage relations etc."
  An architecture spike evaluates it before the own neural voice is planned; the owner decides from its report.
- **Editing a stage set that stories use** (review B4): the app asks "Overwrite" or "Save as a new copy"; a copy needs a
  new name and is then the saved, edited version, while the stories keep the original. Deleting one that stories use
  names them and asks, behind the parent gate.
- **Exploration findings:** U17–U21, U23, U25, U26 and U28 are fixed now (single plan exploration-fixes); U22, U24,
  U27, U29 and U30 in the rest of M4; U31–U35 go to the UI design exploration.

### Resources and audio (owner, 2026-12-18): **DECIDED, built in the rest of M4**
From the [resources and audio spike](docs/evaluations/architecture-spike-resources-audio.md), "all as recommended":
recordings are the family's own library items like drawings and figures (name, description, tags, where they are
used, searchable), in a new module `audio` (later also imported sounds, effects and music); downloaded voices and
spoken-line clips belong to the theater (changed 2026-12-19: the voice engine moves to `audio`, see "Review of "Story
foundations", the module structure and speech recognition"). Drawings, figures, stage sets and recordings share one vocabulary
("resources": name, description, tags, origin, where used) while each keeps its own data. Editing a stage set that
stories use asks "Overwrite" or "Save as a new copy" (later the same for recordings); deleting a used resource names
its users, behind the parent gate. The default voices ship inside the app for now; downloads from the app stores
come later. On the "owner" of a resource: "we should know the relations: which picture did which figures come from,
which stagesets own which figures and sounds etc. owner can come later, made by can also come later, might be a cute
feature." Only the origin (made here, from a shared story, demo) is recorded now.

### Batch "Story foundations" and languages (owner, 2026-12-18): **DECIDED, M4 batch "Story foundations"**
- **Effects spike before the format change:** "Do we have effects planned in already? if not we need a spike for that,
  maybe some particle effect and whatever else is possible, of course it should try to stay as close to the style of a
  story as possible." Stage effects (sparkle, light, weather) and figure effects get looks in the hand-made style, with
  colours from the drawing and strength from the story's mood; the owner watches them on the phone, the format change
  doesn't wait for that.
- **Languages:** the app gets its own language setting ("Like the device", Deutsch, English). A stored story keeps its
  language and always plays with the voices of that language; only the app's buttons and menus follow the app
  language. Later: a separate story language chosen when generating, and "translate this story" with the AI.
- **Role voices:** "roles sounding different, this should be used for all voices not only own voice. real uploaded or
  manually recorded audio excluded of course." Every synthesized voice (system voices, the own neural voice, Personal
  Voice) gives each role its own pitch and speed; recordings play as recorded.
- **Own voices bundled:** both default neural voices ship in every build (about 160 MB plus the runtime), fetched at
  build time with pinned hashes, not committed; store downloads later; the F-Droid build is a follow-up.

### Review of "Story foundations", the module structure and speech recognition (owner, 2026-12-19): **DECIDED, M4 batch "Story writing"**
After the [architecture review of the batch "Story foundations"](docs/evaluations/architecture-review-story-foundations.md)
(findings C1–C11) and a discussion of the module structure:
- **The review's findings, "mostly as recommended"** ("Okay mostly as recommended except: the voice engine should go
  into audio no? Theater can use story audio snd drawings."): C10 (one wall-clock `settle` helper for the widget
  tests) runs now as a separate test-only pull request; C11 (docs drift) goes into the restructuring's docs task; C6
  ("mood" and "style") into the story modifiers spike with glossary entries; C7 (domain purity of the import closure)
  and C3's single wiring point of the voice packs into the restructuring; C8 (table ownership test), B7 (the cost of
  every send a tap causes) and B8 (the LLM format out of `test/`) into the writer; C4 (the overwrite-or-copy rule out
  of the stage set editor widget) and C9's shared helper into the story editor plan; B12 (image answers) into the
  AI background clean-up spike; C3's store delivery before the first store release (its M5 line stays); C9's
  index once a real library is measured slow. C1 and C5 are settled below; C2 (parts for `theater`) is replaced by the
  restructuring.
- **The theater is where everything comes together** ("if theater is the player then it should know the audio, the
  drawings and the story and then play everything."; "\"Play\", \"Try on stage\", \"Play through\" are all obviously
  theater to me. A theater is where things come together, where any play is performed, the theater needs a stage,
  actors, lines, effects and props which are all mostly resources and of course the script. Story defines top level
  formats for everything and stores stories, including references to all they use. stage sets and scripts belong to
  stories"; "Review and story editor go into story, except that the story editor may also be composed from part of
  drawings and parts of audio, so that they own their own editing."; then "1: yes 2: maybe let'S just create an editor
  module? maybe we can even offer different editors later or people contribute new ones etc. 3:agreed"; and "yes,
  editor module as described, start planning Story writing."). The agreed target (this reverses "the theater depends
  on `story_script` only" of ADR-0003 and the spike's "voice models and synthesized clips stay in `theater`"):
  - **Seven top-level modules:** `ai_access`, `drawings`, `stories`, `theater`, `audio`, `resources`, `editor`.
    Dependencies (uses): the app shell uses all; `editor` → `theater`, `stories`, `drawings`, `audio`, `resources`;
    `theater` → `stories`, `drawings`, `audio`, `resources`; `stories` → `drawings`, `audio`, `ai_access`,
    `resources`; `drawings` → `ai_access`, `resources`; `audio` → `resources`; nothing uses the app shell; no cycles.
  - **`story_script` stops being a module:** it becomes the part `stories/script` (the pure formats, validation,
    limits and the basic edit operations every editor uses). It was separate only to break the cycle stories →
    theater → script, which the new direction removes.
  - **`theater` is the performance:** parts `stage` (the Flame stage, figures, lines played through `audio`),
    `effects` and `performance` (loads a story or a draft: script and stage set from `stories`, figures and pictures
    from `drawings`, voices and recordings from `audio`; owns the screens Play, Try on stage and Play through). Only
    the app shell and `editor` use it; the screens of `stories` reach it through navigation the app shell wires.
  - **`stories` keeps formats and stories:** parts `script`, `stage_sets` (stage sets stay here; the theater only
    reads them), `library` (the store, the Stories tab, what a story uses), `writing` (the writer, the prompt screen,
    the AI review and change round; its review plays a draft through the theater's Play screen) and `sharing`.
  - **`audio` owns sound and voice:** parts for the voices (own Piper voices, system voices, Personal Voice with its
    channel renamed `kritzel/audio/personal_voice`, role voice shapes, voice packs behind one wiring point), playback,
    recordings (record and trim; its own editing, reused by the editor) and the voice settings screen; the stage
    settings stay in the theater, the settings hub shows both. The voice preferences move from the theater to `audio`
    with the same stored keys (an approved move of data ownership).
  - **`editor`, a new top-level module** (approved 2026-12-19): one story editor now, composed of the theater's stage,
    the editing parts of `drawings` and the recorder of `audio`. It owns no stories: it loads and saves through
    `stories`, and every rule of a valid story and the basic edit operations are pure functions in `stories/script`,
    so a second editor later can't break a story; the editor holds only the session (selection, undo and redo, view).
    No editor registry or plug-ins until a second editor really exists; contributed editors would be modules in this
    repository under the CLA, never downloaded code. The stage set editor stays in `stories` for now (revisited once
    the story editor exists).
  - **Interfaces stay with their owners** (`FigureCatalog` in `drawings`, the story library in `stories`, voices and
    recordings in `audio`); `resources` keeps only shared terms and the ports where a call must go upward
    (`ResourceUsage`) and must not grow into a common-interfaces module. No other data changes owner
    (`stories.sqlite` keeps stories, stage sets and `story_uses`).
- **Speech recognition (review C1; a change of the kids' privacy rule, "2. yes")** ("For speech recognition we should
  add a setting to allow standard platform speech recognition even when sending data, if set to no then we only allow
  the on fone varisnts. Default no, but when microfone is clicked u can opt in, opt-in -> yes is behind the parental
  check. Summarized: offer existing platform solution for now, but as conscious choice. If low effort add option for
  local speech recognition by our engine soon, if possible but higher effort plan as low prio later improvement"):
  - a parent setting "Allow the device's speech recognition (it may send the voice to Apple or Google)", **off by
    default**; while off, only strictly on-device recognition is used (iOS `requiresOnDeviceRecognition`; Android only
    a guaranteed on-device recognizer, e.g. `createOnDeviceSpeechRecognizer` on Android 12+; "prefer offline" is no
    guarantee and counts as off-device);
  - where no on-device recognizer exists, tapping the microphone explains why and offers to switch the setting on;
    switching it on is behind the parent gate; typing always works;
  - the rules "only `ai_access` sends data off the device" and the kids' privacy rule get one exception: the
    platform speech recognition, only when a parent switched it on; the plan that builds it writes the ADR (like
    ADR-0009 for voices);
  - **an own on-device speech engine is not low effort** (recording, preprocessing and a decoder; ready-made engines
    bring their own ONNX Runtime; about 40–75 MB more on an app of about 200 MB): a low-priority later task.
- **Voices on the owner's iPhone** (device check of PR #107): "the personal voice works well and it seems like it is
  modulated lightly per role. our new default voices work perfectly including modulation per role." iOS applies the
  role pitch to a Personal Voice (lightly); the own voices (German "Thorsten", English "Cori") with their role
  voices are confirmed on a real iPhone. Still open: Android phone and tablet, the first-run time on a low-end Android
  phone, the frame rate on real iOS hardware.
- **Key for the batch's spikes:** the owner put a new OpenRouter key in place (2026-12-19) for the paid requests of the
  batch "Story writing"; each plan states its own budget.
- **Story creation entry points** (owner, 2026-12-18, unchanged): a "Make a story" button on the Stories tab; a story
  from pictures, stage sets or figures, with or without a prompt; the same screen opens from the Pictures, Stage sets
  and Figures tabs (one screen, reuse rule).

### Batch "Story writing": the owner's answers (owner, 2026-12-19): **DECIDED, plans at revision 2**
Answers to the questions of the batch's planning (PR #114); "The rest sounds very good, we will go with it."
- **A story from pictures:** a picked picture without a stage set first opens the "stage set from an image" flow (as
  recommended). "later(not too late) we want to have a fully automated story from image flow, with an optional
  prompt - the prompt might describe roles and names of figures too." That is the first plan of the next batch.
- **Format v3 now** (an entering role's size, ways in and out up or down, the story's brief), as recommended. Standing
  rule: "Also we should be open to add types of new effects, tags etc. whenever it makes sense." Each such addition
  goes through the usual format bump with its JSON Schema, fixtures and migration.
- **The brief is kept with a saved story** (on the device; not exported unless the sharing plan decides otherwise);
  **the batch continues with the modifiers spike's list** (the owner can change it later); **U24** is fixed with the
  prompt screen ("i guess yes"); the unpacked voice packs and the clip cache **keep their paths** ("okay").
- **Drafts survive a restart; stories are resources like the others** (tags, "Used in", search). The owner on drafts:
  "We already have system tags or not? which we use for certain things? with a prefix? this would be similar. a draft
  is just a version of a story that is not published, but every story should be usable as a basis for a new story just
  like a draft. Versions we already have for stories right? as linked copies, i guess that's okay for now, So I think
  we could actually handle a lot of things as a tag". Decided after the pros and cons:
  - **System marks:** one fixed, reserved set of marks in `resources` (`draft`, `sample`, later e.g. `favourite`), the
    same mechanism for every kind of resource, shown as chips and filters with translated labels, stored apart from
    the family's free tags (they can't be typed, renamed or confused with them, are never sent to the AI and don't
    count against the tag limit); each mark's rules sit next to it (a draft is not shared). A draft is a story with the
    `draft` mark; removing the mark makes it a normal story.
  - **Versions:** a story refers to the story it was made from ("based on", format v3); "Make a new story from this"
    works for every story, draft or not; version numbers come from the chain and are never stored as tags. "If a story
    is deleted, any stories based on it should be rebased to the story that the deleted story was based on, so that
    the linked chain may persist." Grouping versions in the library comes with the next batch.
- **Sample stories:** the background clean-up spike may send the six real photos (as recommended). "use the real test
  fotos to create sample stories too, which are always delivered with the app (for now) and showcase all basic
  functionality, effects, tones etc." A new last plan of the batch makes them from the six real photos in
  `test/fixtures/drawings/real` (public in the repository with the owner's consent), ships them with the `sample`
  mark, and they take over from today's crayon demo show; the rule that derivatives of real photos stay local is
  lifted for these six photos only. *(Withdrawn 2026-12-23: see "Made-up drawings in the repository, real ones
  locally"; sample pack 2 uses made-up drawings.)*
- **Budget:** the new key holds 4.00 USD: modifiers spike 1.20, the writer's live check 0.40, background clean-up
  spike 2.00 (fewer image models; the report says whether more spend is worth it), sample stories 0.40. Every plan that
  spends stops at its cap and reports.
- **Story language:** the family picks the story's language when making a story (default: the app language).
  "Translate this story" comes with the next batch, together with versions.
- **Library polish alongside the batch** (single plan): review B9, A11, exploration U29 and U30; English names a
  drawing "picture" everywhere, as German says "Bild" ("picture is okay").
- **Approval:** "1. ok 2.picture is okay. I approve as proposed": the batch at revision 2 (library polish at
  revision 1); a draft can be thrown away from its own review without the parent gate, deleting a story from the
  Stories tab keeps the gate.
- **Where the rest goes:** next batch: the one-tap story from a picture (first), story types b and c, grouping
  versions and "Translate this story", mouths, "Edit a figure and ask the AI again", the effects follow-ups. Before
  the beta: the offline batch ("can be pushed further back, before the beta", still its own batch), sharing a `.story`
  file ("before the beta"), store voice delivery, the C9 index (measured with a large test library first), the AI
  audience setting (with the parent-gate code and the output word check), "every sound has an actor" with the
  speaker-cue style (with music and sound effects), the sound library with music, imports and transcripts; after the
  first families: AI hosting and monetisation. M6: multi-tile loops, action macros, part fallbacks. Decided once the
  story editor exists: an editor registry or plug-ins, moving the stage set editor. Only if the background spike
  recommends it: AI hole filling.

### Effects, lighting and cut-outs (owner, 2026-12-19): **DECIDED; two spikes alongside the batch "Story writing"**
The owner's answers to the effects spike's four look questions ([effects](docs/evaluations/effects.md), "Owner's
choices": 1 paper or crayon; 2 keep the hatching shader for night and lamp light; 3 the paper moon and sun, finding
E1; 4 thunder and rainbow as kinds), with new ideas, verbatim:

> "1.allow both the ai can choose based on it'S available info? Allow a single setting to override it either way.
> 2. shader with lamp light is great, lighter colors must darken stronger than darker.
> 3. PAper moon and sun should have a glow and pe placed ate the very corners of the screen, as small and out of the
> way as possible. Important new requirement: the ai scan has to mark moon, sun and stars as such with special tags,
> the same goes for other recognized light sources. Any marked light sources should have a light glow by default.
> moon, sun, and stars have their own specialized glow. stars for example a very tight focussed glow. the moon
> brighter and shining a bit wider. the sun very wide and more goldenish. ideally these effects can also be modulated
> by strength and mood, maybe just a few limited settings for now or done by AI. I think the story generation probably
> should handle that. If moon or sun allready exists then they should glow stronger during day or night and no extra
> sun /moon added. stars can be added anyway i think. all stars should glow at night.
> 4. Yes, if there is bad weather the glow needs to dim, and maybe the screen too.
>
> Extra ideas: Story generation, cut out screen, etc. all user facing screens should have a spoken sentence in the
> narrator voice to explain what to do on the screen, just 1-2 Sentences, not detailed instructions for now.
> Also if not possible now it should be possible to not only highlight the speaker but also the thing that is
> currently talked about or thats the focus of the scene, the story generator should be able to set a glow or a focus
> with a hint for type of focus. Also: when we use the focus to mark the speaker then the whole screen should darken
> not only the other active characters, so that you can more easily pick out the speaker.
> In general we should offer a few more effects based on shading and lighting: directed colored light, directed
> particles  for magic,  impacts, smoke whatever. we can add an extra spike for that if necessary especially lighting
> is very powerful. Small: there should be an "X" to delete all text in any search or filter in the app, to reset the
> current search.
> Let's also change the ugly curtains before and play, lets just do dark screen and slow lightening, maybe use some
> shader or other nice effect to softly but not to slowly blend in the first scene.
> About the demo stories: in the storm stories, where the rain was supposed to stop, the rain effect persisted. Seems
> like a bug?
> The cut outs are still in some parts terrible, before the automated image to story flow, we need to imrpove that.
> no figure can have it face or middle or lower half cut off."

The coordinator proposed where each point goes; the owner accepted the placements and answered the two open points
("1. I updated the key it says 6$ but the balance is only 5.96. Either way it should suffice. 2.yes"):
- **Effect looks:** both paper and crayon. The writer picks the look per story from the drawings' information (their
  style and technique tags, `StoryScript.style`); one setting with the stage settings overrides it at play time:
  automatic (default), always paper, always crayon. The hatching shader stays for night and lamp light; at night
  lighter colours darken more than darker ones.
- **Moon, sun and stars:** the added paper moon and sun are small, sit at the very corners of the stage and glow. A
  drawn sun or moon glows stronger by day or by night instead, and no extra one is added; stars may be added anyway,
  and every star glows at night.
- **Light sources:** the AI scan marks a drawn sun, moon and stars and other light sources (lamps, candles, fire;
  the lighting spike settles the list) with reserved tags. A marked light source glows by default, each kind with its
  own glow: stars tight and focussed, the moon brighter and a bit wider, the sun very wide and golden. Strength and
  mood modulate the glows in a few fixed steps for now, set by the writer.
- **Weather:** thunder and a rainbow become effect kinds; bad weather dims the glows and possibly the whole stage.
- **Focus and the speaker:** the writer can put a glow or a focus, with a hint for the kind of focus, on the thing a
  line talks about or the scene's focus, not only on the speaker; a speaker cue darkens the whole stage around the
  speaker, not only the other figures.
- **More light and particles:** directed coloured light and directed particles (magic, impacts, smoke). These, the
  glows and the focus are found and tuned by a **lighting spike** (below), built in the next batch.
- **The curtains go:** a show starts from a dark screen that lightens softly into the first scene (a shader or
  another soft effect; not too slow). The spike shows the look; the next batch builds it.
- **Spoken screen hints:** every user-facing screen (making a story, cutting out figures, and so on) explains in one
  or two sentences, spoken in the narrator's voice, what to do there. Answer "2.yes": a hint plays automatically the
  first time a screen opens, a small speaker button replays it, and a setting turns hints off. German and English;
  next batch.
- **Clear a search:** every search and filter field in the app gets an "X" that clears its text (single plan
  [library-polish](docs/plans/m4-single-library-polish.md), revision 2).
- **The rain that didn't stop** was the developer player's old effects overlay (from the effects spike): it still
  layers effects over format-v2 stories and stops rain only on a line saying "stops", while the app's stage ends all
  effects at a scene start. A separate small fix corrects the developer player. Rule for the writer: when weather
  stops in the middle of a scene, the answer writes an explicit end step (plan
  [script-author](docs/plans/m4-story-writing-5-script-author.md), revision 3, with the look per story and the
  override setting).
- **Cut-outs first:** "no figure can have it face or middle or lower half cut off" becomes a measured pass or fail
  check on the six real photos. A **cut-out quality spike** starts now alongside the batch; the fix it recommends
  lands before the sample stories (plan 11) and before the one-tap story from a picture.
- **Budget:** the key now holds about 5.96 USD. On top of the batch's 4.00 USD (modifiers 1.20, writer 0.40,
  background clean-up 2.00, sample stories 0.40) the owner approved 1.20 USD: cut-out quality spike up to 1.00, the
  lighting spike up to 0.20 (5.20 USD in all).
- **The two spikes** (single plans, alongside the batch): [cut-out quality](docs/plans/m4-single-cut-out-quality-spike.md)
  now, in its own worktree, drawings code, eval tests and docs only; [lighting](docs/plans/m4-single-lighting-spike.md)
  after the batch's plan 2 (theater-performance), prototypes in the theater's effects part and the developer player's
  lab, no format change.
- **Next batch** (after "Story writing" and its architecture review), in this order: lighting and light sources (the
  AI scan's light-source tags with a scan-record version bump; format v4 with migration for glow, light and focus
  steps; the theater's looks; the curtain fade) → the one-tap story from a picture (after the cut-out fix) → spoken
  screen hints → story types b and c → grouping versions and "Translate this story" → mouths → "Edit a figure and ask
  the AI again" → the effects follow-ups the lighting work doesn't cover. (Replaced on 2026-12-20: "Lighting & looks"
  became its own batch, and the owner moved "One-tap story" before it; see the batch order under "Lighting & looks" below.)

The owner's answers on curtains, images and a segmentation model (2026-12-19), verbatim:

> "Curtains: gone everywhere, feel free to add an option later, choosing between different fading in and out and
> between scene options. Ideally, this too should be decided by the stroywriter. We just offer a couple of different
> choices with some adjustments - this could be part of the lighting spike maybe.
> Images: yes use those six at will.
> A segmentation model in the app: sure if it works and makes sense. better of course if we can do without, but if it
> solves our problem that's good."

- **Curtains:** gone everywhere, at the show's start and between scenes. The lighting spike (revision 2) prototypes a
  small set of transitions (fading in and out from dark, a few between-scene options, each with a few adjustments);
  the writer chooses them per story and scene (format v4: transition choices chosen by the writer); a family setting
  that overrides them may come later.
- **Images:** images derived from the six real photos in `test/fixtures/drawings/real/` (overlays, cut-outs, masks,
  plates) may be committed where they help an evaluation, kept small. *(Withdrawn 2026-12-23: see "Made-up drawings
  in the repository, real ones locally"; no picture of a real drawing is committed.)*
- **A segmentation model in the app:** only if it clearly solves the cut-out check where the model-free repairs
  don't; the model-free option is preferred when it passes (cut-out quality spike).

#### Cut-out model (owner, 2026-12-19): **DECIDED, single plan cut-out-fix**
The owner's answers to the cut-out quality spike's three questions ([evaluation](docs/evaluations/cut-out-quality.md),
"Owner decisions": 1 the region points, 2 the before and after cut-outs, 3 the recommendation), verbatim:

> "1. yes they look quite good, except for the owl where I can't see the bottom one. 2. the repaired ones all have a lot
> of background in them, the 3rd pics (repaired + sam-s?) is by far superior. it's almost perfect in all cases. only in
> case of the owl it skips the feet and keeps the hearts, but even there it looks good. Can we use this model at all?
> maybe as extra download or something? or does the licence make it impossible? 3. let's see about the model first, can
> we do it?"

(The third picture is EfficientSAM-S alone, prompted with the AI's box.) Then, on the licence, the delivery and the
hosting, verbatim:

> "1. yes 2. optional download, before the beta. for now we can add it into the app, or download if we can do it now.
> 3. sure that's fine"

- **Region points:** confirmed, except the owl's lower point, which the owner couldn't see: the fix plan checks it and
  re-renders the overlays.
- **The model:** EfficientSAM-S, prompted by each AI box and grown with the ink pieces it touches, cuts the AI's
  findings in the cut assist; the model-free repair stays as the fallback (no model in the build, a failure, a timeout).
- **Licence (answer 1):** EfficientSAM-S is used under Apache-2.0 although it was fine-tuned on SA-1B, whose terms say
  "research purposes only" (Meta ships SAM and SAM 2 weights trained on SA-1B under Apache-2.0; the full SA-1B licence
  text could only be read from a mirror). Recorded in an ADR and on the app's licence page.
- **Delivery (answer 2):** an optional download before the beta; for now the model is bundled in the app (fetched at
  build time, like the voices), with the download planned together with the voices' store-ready delivery.
- **Hosting (answer 3):** a GitHub release in the public repository `AlSherif/kritzel-theater` hosts the model files.
- **Plan:** [cut-out-fix](docs/plans/m4-single-cut-out-fix.md) (single plan alongside the batch "Story writing", before
  plan 11 and the one-tap story); int8 only if it still keeps all 18 actors whole.

### Story modifiers (owner, 2026-12-19): **DECIDED; the list stays open**
The owner's answer to the [story modifiers spike](docs/evaluations/story-modifiers.md) (its two open questions:
`serious` or `dreamy` as the sixth tone, and whether slapstick stays), verbatim:

> "2. slapstick sounds fun 1. is serious different from stories without modifier? actually i would tend to keep as many as possible customer can chose their favorites. let's one that is called boring, btw. the moods are what the user sees, internally they could add to the prompt wiht more than a word right? But if that has not been done we can explore it later again. for now keep serious and dream and also add "unbearably boring" as a fun choice. Story ideas to add: "rescue", "fight the dragon", "that's mine!" "Defense!", "Attack!" . let's try to add interesting things that might make for surprising or compelling stories, the very basic stories may not be that interesting so let's spice it up and stay open to add more. We can add another spike later to evaluate again, also with refined prompts per idea and maybe even per moode (for story generation). For the moods it would be good to define a set of effects or tweaks to all effects. simplest would be weather. Every scene should probably have a weather: cloude turns everything a bit gray, foggy create some gray fog effect if possible, sunny add light, brightness, golden shimmer and mor color depth etc. if we can'T do it now add it as another effect spike, but I think we still have one? add it there maybe. rhyme is a great iaddition for type btw. maybe we can add ballad as a type, that's a type that tries to rhyme but also tells a story, possibly heroic. Let's keep evolving."

- **Keep many, let families choose their favourites.** The spike's narrowing to six tones and six genres is lifted;
  what reads clearly stays in the list.
- **Tones (8):** `funny`, `exciting` (the revised text), `calm`, `spooky`, `sadHopeful`, `serious`, `dreamy` and the
  new `unbearablyBoring` ("Unbearably boring" / "Unerträglich langweilig", a fun choice). On the owner's question:
  `serious` did measure clearly different from the stories without a modifier (0.07 exclamations per line against
  0.69; word distance to the base 0.82 against the noise of 0.72; mood calm 18 of 18; read clearly 3 of 3).
- **Genres (7):** the spike's six (`fairyTale`, `rhyme`, `slapstick` – "sounds fun" –, `detective`, `fable`,
  `musical`) and the new `ballad` ("Ballad" / "Ballade": a rhyming heroic tale with a brave deed, child-friendly;
  owner's follow-up below).
- **Story seeds (21, the list stays open):** the spike's ten; the owner's `rescue` ("Rescue"), `fightTheDragon`
  ("Fight the dragon"), `thatsMine` ("That's mine!"), `defense` ("Defense!") and `attack` ("Attack!"); and the
  coordinator's proposals in the same spirit, for surprising and compelling stories: `spellGoesWrong`, `swapped`,
  `treasureMap`, `somethingEscapes`, `bigSecret`, `unexpectedVisitor`. Dark themes stay child-friendly: a dragon
  fight without harm, attack and defense as playful contests.
- **A label is more than a word:** each tone, genre and seed the family sees maps to its own instruction text the
  writer sends (as the spike measured), not to the word alone. The new entries get drafted texts in the style of the
  measured ones with the writer (plan [script-author](docs/plans/m4-story-writing-5-script-author.md), revision 4)
  and a small live check there; a second modifiers spike later refines the texts per idea and per mood and measures
  again (`TASKS.md`).
- **Mood looks and weather:** a set of looks per mood, weather first: every scene has a weather (cloudy greys
  everything a little, foggy adds a grey fog, sunny adds light, brightness, a golden shimmer and more colour depth).
  This went into the lighting spike (revision 3: per-scene weather sunny, cloudy and foggy with defaults per mood,
  feeding format v4). Until then the writer gives every scene a weather or light step from today's kinds (day,
  night, clouds, rain, snow, wind), its default from the mood.

The owner's follow-up the same day, verbatim:

> "1. change ballad to be a rhyming heroic tale. 2. weather: there can be a weather type which does not change
> anything, this is good to have as an option, not sure what to call it. maybe just weather:none or average. it should
> be an option for users who don't want to have to many effects, what do you think? i think by default the ai should
> not set it unless it has a good reason, but it might be good to have at least"

- **Ballad** is a rhyming heroic tale (above).
- **Neutral weather:** a weather value `neutral` ("No weather" / "Kein Wetter") that changes nothing on the stage.
  The writer chooses it only with a good reason and otherwise picks a real weather. Until format v4 a neutral scene
  is a scene without a weather or light step.
- **A family setting "Weather looks: automatic / off"** next to the effects look override (off: every scene plays as
  neutral), for families who want fewer effects; read at play time like the look override. It lands with format v4
  and the per-scene weather looks (lighting spike, revision 3): today's rain, snow or wind are events the story's
  text names, not a scene's weather, so switching them off now would contradict the lines.
  Owner, 2026-12-19, verbatim: "only the tints, rain and snow stay." "Off" removes only the weather tints (the
  per-scene greying, fog and sunny looks); rain and snow stay, since the lines name them.

The owner's writer feedback of 2026-12-20, verbatim: "\"Unbearably boring\" is supposed to be funny, don'T just make it
boring but make it so boring that it hurts, so that is sarcastically funny again, if you can manage that. also not all
stories need to be soft, we don'T have only tiny kids, but i guess we will adress that with the audience setting."

- **"Unbearably boring" is sarcastically funny:** so boring that it hurts and becomes funny again (the narrator
  over-explains trivial things with great seriousness, exciting setups fizzle into nothing, the figures sigh about how
  little happens), never merely dull; its instruction text is revised with a small live check in plan
  [prompt-screen](docs/plans/m4-story-writing-7-prompt-screen.md) (revision 3, up to 0.05 USD), and its looks (tiny
  centre-only glows, less colour but not grey, lame lightning, slow grey clouds) come with the batch "Lighting & looks"
  (section "Lighting & looks (owner, 2026-12-20)" below).
- **Not every story is soft:** how soft stories are follows the AI audience setting (before the beta, `TASKS.md`);
  grown-ups' and teens' stories are not softened (owner, 2026-12-25, section "Library switch off by default, stories
  not softened").

### Lighting & looks (owner, 2026-12-20): **DECIDED, M4 batch "Lighting & looks"**
The owner's feedback on the [lighting spike](docs/evaluations/lighting.md) and its lab, and on the cut-out fix's
pictures, in two messages, verbatim:

> "Lighting: - night can be even darker by default (adjustable by writer) - if a moon and stars are found and tagged
> they should be removed during daytime, the same for a tagged sun during nighttime - I would consider a rainbow also a
> source of light, even when it should just light itself. it's just like a magic thing and should glow. That's another
> thing: the ai scan(or the story?) should tag everything that should or could glow, magic items could also glow. they
> probably glow in a color or changing colors that fit the item and the setting, story, etc. so i guess the the scan
> might mark it if it's obvious otherwise the story generator can just mark a thing as magical or magical light if the
> magic is part of the story. The lighting looks decent otherwise. I think moods deserve stronger shaders that can
> color a whole scene, but we can improve that later. OR it's up to the story writer to add it where appropriate? But
> we have to offer the basic options, color schemes and effects for moods. The rainbow is not bad, the lightningt is
> lame, make it a diagonal scary lightning or better yet: have multiple variants of stars, sun, moon, rainbon,
> lightning, snow, rain etc. based on the mood if possible. the clouds definetely need some different styles too and a
> cloudy rain or rainstorms needs more darker clouds moving a bit more aggressively. Later we can maybe dynamically
> adjust effects via the ai to match a specificn scenes style and mood(research option for later)? The scene
> transitions look pretty good for now. The focus and directed light was very nice. "unbearably boring" should not just
> be gray thats lame, we want "unbearably boring" to be funny, so lamp glows and sun could be tiny, thinks might be
> scaled in a lame way (I know thats hard and vague), but for the weather I would suggest minimizing the glow and
> reach, or have only the center of the light source bright. Also reduce color saturation in light sources. maybe
> reduce color saturation overall but not just make it gray. btw similarly there can be summer and winter, spring and
> fall weather modificators in addition to the basic weather like cloudy and sunny. They can also just use shaders or
> similar to modify colors. For exmaple: winter -> more cold colors: blue and white all else dimmer, summer: golden
> glow, rich green and brown and stronger warm colors. spring: green, white, a bit yellow, golden. autumn: a bit grey
> but with stronger autumn colors: yellow, red, orange, brown. and of course when nothing is mentioned we can go with
> neutral again. Another idea for later: we should make everything extensible: export of stories to custom format, ai
> access via custom formats, same for weather, moods, and specific effects. Some things we should solve via interfaces
> in the code (export, ai access) other things maybe through definition files that are uploaded (effects, mood,
> weather, time of year). We can add that as a later spike to define those ports and what can be extended, but you can
> already have that in mind. About the optional light sources: we can mark them as exactly that: optional. they only
> glow if the writer says so. let'S call it creative freedom. in the same way the writer can also switch off
> everything else: all light sources, weather mood etc. when it fits the story at that point. the writer and the story
> are king. Glow shape: looked mild in general but not bad, we can keep all the different variations, you choose some
> reasonable defaults for glow, transitions etc. But again: I would say the story is king, let the writer and story
> decide and then have an optional override again. Night: should be quite a lot darker as i said. Transitions: fine but
> the writer can pick everything, including opening and closing. Looks: ... One thing that would be great: give the
> writer an adjustable effect tool, so that the writer (AI) can create an effect within certain parameters, shader with
> color spectrum, particle effect with particle type, colors, speed, direction, frequence, reach. maybe even use a
> figure of the background or other figure as sprite for an effect? Since that is a bit bigge maybe we should create a
> sprite [spike] for that to define a couple open tools and experiment with the ai on what works."

On the cut-outs (the cut-out fix's pictures), verbatim: "1. the images look good. the hear outline on the owl is the
only thing, but i guess thats ok. 2. i will check that later on the phone"

> "Writer feedback: "Unbearably boring" is supposed to be funny, don'T just make it boring but make it so boring that
> it hurts, so that is sarcastically funny again, if you can manage that. also not all stories need to be soft, we
> don'T have only tiny kids, but i guess we will adress that with the audience setting.
> 7. lighting should also have several variant but the default should look more diagonal and scary. The one you used
> fit with "unbearably boring". Storm clouds: again default a bit more aggressive, the basic clouds just in grey can
> when also moving very slowly, be a good fit for "unbearably boring" again.
> For the lighting limits etc. for children: this is only valid for that audience, we don't want everything to be
> boring by default (only for "uneblievably boring"), such limits only for the smallest audience. Also we can put an
> epilepsy setting in later that limits effect range in the theater, no matter what the story says. For now: creative
> freedom.
> Extensibility: yes make everything extensible now if you can, or set the groundwork. What cannot be done via
> definition files could be done via interfaces or uploaded resources. What exactly is what can be done in the spike,
> but what is obvious and possible now, do now.
> btw. time of day is also a good one: sunset and sunrise are also great opportunities for effects using directed
> light fromt the sun and color shaders especially for the sky region, but also the whole scene. another great thing:
> moonlit night: strong moon glow softer stars, directed moonlight at the focus maybe (writer decides). Add this as
> input.
> I think it makes sense to cut sun and moon etc as figures, they can then be marked background eh?
> About your questions: 1. okay one spike is fine 2. no, see above 3. sounds okay
> The rest you got right, go ahead, make the plans and implement as planned."

The coordinator's three questions were: 1 one combined spike "looks round 2 and effect toolkit"; 2 a fixed flash
limit under three per second that the writer can't lift; 3 the next batch split into "Lighting & looks" first, then
"One-tap story". The coordinator's reading of the feedback, which the owner confirmed ("The rest you got right"):
- **The story is king.** The writer decides per scene the weather, the season, the mood look, the time of day, each
  light source on or off (optional ones included: "creative freedom"), glow strength, the transitions including the
  opening and the closing; the app's values are defaults; the family's overrides stay possible (the effects look
  paper or crayon; "Weather looks: off" removes only tints).
- **The night is much darker** by default; the writer adjusts its strength.
- **Day and night agree:** figures tagged moon or star are hidden by day, a tagged sun at night. The AI scan cuts a
  drawn sun, moon and stars as figures of their own with the default role fixed (background, unmoving), so the stage
  can hide them.
- **Everything that glows is tagged** by the scan when it is obvious (lights, a rainbow, magic things), with a colour
  hint and "optional" for things that may glow; the writer can make any figure glow (magic: a colour or changing
  colours).
- **Moods get stronger whole-scene looks;** basic colour schemes and effects per mood are offered and the writer
  applies them.
- **"Unbearably boring" is sarcastically funny,** so boring it hurts: tiny glows bright only in the centre, little
  reach, less colour but not grey, lame scaling; the lame lightning and slow grey clouds belong to it.
- **Seasons** (winter, spring, summer, autumn; none = neutral) are a second axis next to the weather, as colour grades.
- **Times of day:** sunrise and sunset (directed sunlight, sky-region and whole-scene grades), the moonlit night
  (strong moon glow, softer stars, directed moonlight on the focus if the writer wants), day and night.
- **Effect variants per mood:** stars, sun, moon, rainbow, lightning (by default diagonal and scary, several
  variants), rain, snow; clouds in several styles; storm clouds darker and more aggressive by default.
- **An effect toolkit for the writer:** a parametric colour wash (a colour spectrum) and parametric particles (type,
  colours, speed, direction, frequency, reach), possibly a figure or a piece of background as the particle sprite;
  tried with the AI in the spike.
- **Limits (answer 2):** no fixed flash limit; effect limits only for the smallest audience, with the AI audience
  setting (before the beta), which also decides how soft stories are ("not all stories need to be soft"); an epilepsy
  setting in the theater later that limits effects whatever the story says (`TASKS.md`). For now: creative freedom.
- **Extensibility:** moods, weathers, seasons, times of day, effect variants and toolkit presets become data
  definitions (shipped definition files with parameters) now, with ports where they are obvious now; an
  extensibility spike (with `isaqb-software-architect`) later defines what else can be extended and how (export to
  custom formats, AI access through custom formats, uploaded definition files and resources).
- **Later research:** effects tuned by the AI to a scene's style and mood.
- **Cut-outs:** the cut-out fix's pictures are accepted (the owl's hair outline is fine); the owner checks on the phone
  later.

The batch "Lighting & looks" (approved by the owner 2026-12-20 with "go ahead, make the plans and implement as
planned"; plans `docs/plans/m4-lighting-looks-*`), the decisions with a one-line reason each:
1. [looks-spike](docs/plans/m4-lighting-looks-1-looks-spike.md): one spike (answer 1) for the darker night, the times
   of day, the seasons, the stronger mood looks, the funny boring look, the effect variants, the glowing rainbow and
   magic things, the toolkit (tried with the AI, text only, up to 0.50 USD) and the draft look definitions. Reason:
   every later plan builds on its parameters and definitions; its defaults bind unless the owner changes them before
   plan 3.
2. [glow-tags](docs/plans/m4-lighting-looks-2-glow-tags.md): two fixed tag categories, `light` (sun, moon, star, lamp,
   candle, fire, window, rainbow, magic, other light) and `glow` (a colour hint or changing colours, and optional);
   sun, moon and stars cut as figures with the default role fixed; the scan record to version 3; up to 0.10 USD.
   Reason: tags are corrected where families already correct tags, and search comes free.
3. [script-format-v5](docs/plans/m4-lighting-looks-3-script-format-v5.md) (planned as script-format-v4; v5 since
   One-tap plan 1 took v4, renamed 2026-12-21): format v4 with migration; looks referred to
   by open ids (a new look is data, not a format bump); the curtain gone everywhere. Reason: one bump for everything
   the writer chooses; extensible by definitions.
4. [scene-looks](docs/plans/m4-lighting-looks-4-scene-looks.md): the theater's new part `looks` owns the definition
   files (versioned, with a schema and a source port as the groundwork for uploads); "Weather looks: off" also
   neutralises season and mood tints. Reason: the looks are how the theater plays; one switch for all tints.
5. [lights-and-toolkit](docs/plans/m4-lighting-looks-5-lights-and-toolkit.md): glows, sky bodies hidden by time,
   the lighting steps and the toolkit on the stage; light figures leave a stage set's flat image. Reason: hiding needs
   them as layers.
6. [writer-looks](docs/plans/m4-lighting-looks-6-writer-looks.md): the writer writes v4 from the theater's vocabulary,
   with "creative freedom"; up to 0.40 USD. Reason: the definitions reach the writer without code.
- **The audience setting stays before the beta** (with the parent gate as a code and the output word check, as the
  owner placed it on 2026-12-19). Reason: "for now: creative freedom" needs no limits yet.
- **The extensibility spike** comes after the batch "One-tap story", before the offline batch and `.story` sharing,
  which it shapes (export to custom formats, AI access through custom formats).
- **Budget:** 1.00 USD for the batch (0.50 + 0.10 + 0.40), plus 0.05 USD for plan 7 of "Story writing". On the key
  (about 5.96 USD): about 1.05 USD used after plan 5 of "Story writing"; still reserved for that batch 2.45 USD
  (background clean-up spike 2.00, sample stories 0.40, the boring tone's check 0.05); with this batch about 4.50 USD
  at most, leaving about 1.46 USD.
- **Next batch "One-tap story"**, in this order: the one-tap story from a picture → spoken screen hints → story types b
  and c → versions and "Translate this story" → mouths → "Edit a figure and ask the AI again" → story modifiers round 2
  → the effects follow-ups (a real older tablet). Moved before "Lighting & looks" on 2026-12-20 (below).
- **Batch order after "Story writing" (owner, 2026-12-20):** "okay you can move the one-tap story before "Lighting &
  looks"". After the architecture review of "Story writing" comes the batch "One-tap story" (plans to be written), then
  "Lighting & looks" (its plans stay as written). The owner had tried a stage set from a new picture and met the
  separate steps (picture → AI scan → review); the one-tap flow from a picture doesn't depend on looks. The two batches
  don't run in parallel: both change the AI scan request (glow tags, mouths), the writer's instructions (looks,
  modifiers round 2) and the script format (v4), and batch plans run one after another. The sample stories written
  again in format v4 stay after "Lighting & looks". Suns, moons and stars need no change to the plans: plan 2's
  decision 4 already makes each its own fixed figure, cut like any finding (owner: "by default star moon and sun should
  be detected and marked and thereby cut by the figure finding ... no need to add").
- **More scenes from one picture (owner, 2026-12-22):** for a story from one picture with no prompt, the writer is asked
  for two or three scenes in the same place where the story allows it (for example as time passes, morning to night),
  so the scene looks and transitions have something to show. The owner, verbatim: "let's do as you recommend" (to the
  question "For a story from one picture with no prompt, should the AI be asked for two or three scenes in the same
  place? I recommend yes."). Built in plan [writer-looks](docs/plans/m4-lighting-looks-6-writer-looks.md), Decision 9.

### Free and local models (owner, 2026-12-20): **DECIDED; two spikes alongside the batch "Story writing"**
Two messages of the owner, verbatim. On the learned on-device inpainters (LaMa, MI-GAN), which plan 10 of "Story
writing" (the background clean-up spike) left out by its Decision 4 because Places2's terms allow non-commercial
research only:

> "uh okay, why didn't you include the local models? anyway let's add a spike to evaluate them. As far as i know you
> said the models are free to use just the training data is questionable."

On free models, after a probe the same day with a synthetic test image (cost 0): Nemotron 3.5 Super VL :free and
Nemotron 3 Nano Omni :free refuse `data_collection: deny` ("Free model training"); Gemma 4 31B and 26B :free accept
deny but offer only `json_object`, no strict `json_schema`, and were rate-limited upstream at the time;
`openrouter/free` routes to a random free model:

> "yes add the Gemma spike. But also let's add the function to offer any free model that passes our requirements as a
> preferred choice in the app, so that people who don't want to pay can use it. For later: let's explore a demo
> version where users can use a free model without signing up by using an account we provide."

Decisions:
- **On-device inpainting models (spike)** (plan [inpainting-models-spike](docs/plans/m4-single-inpainting-models-spike.md)):
  LaMa, MI-GAN and other candidates with permissive code and weights, measured on plan 10's cases and holes against the
  app's fill at 35 % (the owner's baseline for non-AI methods), GPT Image 2.6 flare and Nano Banana 3, on the host and
  on the simulators; 0 USD. Weights under a non-commercial licence are out; the training data's terms are recorded and,
  as with SA-1B for EfficientSAM, decided by the owner at shipping time. *Why:* the owner's message; plan 10's exclusion
  came before the SA-1B decision. After PR #128, which it reuses.
- **A free model for the AI scan (spike)** (plan [free-scan-model-spike](docs/plans/m4-single-free-scan-model-spike.md)):
  Gemma 4 31B and 26B :free and any other free vision model that accepts `data_collection: deny`, in JSON mode with the
  schema in the instruction, on the six real photos (scan, parts, the cut assist) and the writer on a few inputs; the
  requirements a free model must pass (deny, vision where needed, an output mode the adapter supports, quality bars
  from the AI scan evaluation); 0 USD. *Why:* the owner's message; the earlier free default was withdrawn on
  2026-12-16. Starts at once (rate limits spread it over up to a day).
- **Free models as a preferred choice** (planned after the free-model spike, alongside the batch "One-tap story"): the
  model picker offers every free model that passes the requirements as a preferred choice per slot (scan, parts,
  story), shown only while OpenRouter offers it, with a clear note on its limits (rate limits, the daily cap, it may
  disappear) and the paid default as the fallback; it needs JSON mode in `ai_access` if the spike says so. *Why
  alongside, not inside the batch:* it changes only `ai_access` (and the consumers' answer checks), doesn't depend on
  the one-tap flow, and families without a paid key benefit sooner; the one-tap story uses the same slots and gains
  from it.
- **Later: a demo without signing up** (exploration, before the beta, needs the owner's decisions before any plan;
  *subsumed on 2026-12-20* by the easy AI access spike, whose option "free through app accounts" is this demo and
  which answers the conflicts below, see "Easy AI access for the beta"):
  families try the app with a free model through an account the project provides, without their own OpenRouter
  account. The conflicts it raises:
  - **No own backend** (ADR-0001, CLAUDE.md): a shared account's key would have to sit somewhere; in the app it is a
    secret in code, which the hard rules forbid and anyone can extract from an APK or IPA; a proxy that holds the key is
    an own backend.
  - **Costs and abuse:** a leaked or proxied key can be used for anything the account allows; free models have
    account-wide limits (20 per minute, 50 or 1,000 a day), shared by every demo user; a negative balance stops even
    the free models (402); limits per install need an identity, which "no accounts" rules out.
  - **Kids' privacy:** the drawings would go through the project's account (the project becomes the party sending
    children's drawings to OpenRouter and its providers); consent, `data_collection: deny` and "no logging" must hold
    for a proxy too, and a privacy policy must say so.
  - **Stores and F-Droid:** an app that works only through the project's service is a different review case (App
    Store and Play data-safety forms; F-Droid flags network services and non-free dependencies); a demo key in the
    F-Droid build's source would be public.
  - **Possible directions** to explore: OpenRouter's provisioning keys (a key per install with its own limit, created
    by a small service, which is still a backend), a demo with the sample stories and no AI, or the "AI hosting at
    fixed cost" line (7.1, M5), which already weighs a backend.

The inpainting spike's open questions (its [report](docs/evaluations/inpainting-models.md), "The owner's
decisions": 1. ship LaMa with fp16 weights as the offline fill, 2. accept Places' training-data terms, 3. the
delivery, 4. `torch` in the throwaway venv for the PyTorch-only candidates), answered the same day:

> "1. yes 2. yes 3. optional download before the beta 4. yes"

- **LaMa local fill** (decided): LaMa big-lama with fp16 weights (106 MB, code and weights Apache-2.0) is the local
  fill for every cut figure; the 35 % fill stays the fallback without the model, the optional AI step stays on top.
  The PyTorch-only candidates measured after answer 4 (the anime/manga fine-tune of big-lama, AOT-GAN, MI-GAN 256)
  don't beat it, so big-lama stays the model.
- **Training data** (decided): Places' terms (and the other candidates' training data) are accepted as for SA-1B; the
  model's NOTICE records them.
- **Delivery** (decided): an optional download before the beta, with the cut-out model's (`TASKS.md`, M5: "LaMa local
  fill as an optional download before the beta"); not bundled now.
- **`torch`** (decided): allowed in the spike's throwaway venv only (outside the repository, never in the app), to
  export the PyTorch-only candidates to ONNX; the download rules stay (own empty folder, `python -I`,
  `torch.load(weights_only=True)` only, SHA-256 per file, licences of code and weights checked first).

On-device models for the AI scan and the writer, asked the same day after the inpainting spike:

> "Now we have good options for local models. Can we use any local model for the ai image scane or even for the story
> generation?"

and, after the proposal of a spike in the offline batch:

> "yes add the spike, wait for the offline batch"

- **On-device AI (spike, in the offline batch)** (`TASKS.md`, "Offline batch"; it replaces the line on an on-device
  classifier for descriptive tags): (a) the AI scan with 2–3 small vision models with permissive code and weight
  licences (e.g. Moondream 2, SmolVLM, Florence-2, Phi vision; what is current then) on the six real photos against
  `expected.json`, scored like the AI scan evaluation (names, tags, roles, title, boxes feeding EfficientSAM, JSON
  validity); (b) the story writer with Apple's on-device Foundation Models (iOS, Apple Intelligence devices; guided
  generation) and 1–2 open 3–4 B text models (e.g. Qwen3, Phi-4-mini; the Llama and Gemma licences are not on the
  allowlist; Gemini Nano needs Google Play Services, so an optional flavor at most) with the writer's inputs and LLM
  format v1; runtimes llama.cpp or ONNX Runtime GenAI; size, memory and speed on the simulators, the owner's phone
  check open; 0 USD. *Goal:* an offline and free option next to the paid models, not a replacement. *When:* it waits
  for the offline batch (not now).

The free scan model spike's report ([free-models](docs/evaluations/free-models.md), 2026-12-20) found no free model
that passes for the scan and the parts (the Nvidia vision models refuse deny; Google AI Studio rate-limited every
Gemma image probe for 17 hours) and only GLM 5.3 :free borderline for the writer (valid, but 128–203 s and often busy
upstream). Its two questions: 1. is the plan "free models as a preferred choice" worth doing now (recommended:
postpone it until a free model passes, move the reusable parts into the easy AI access batch, recheck the free models
before the beta), and 2. which quality rule applies to free models nobody measured. The owner's answer the same day:

> "your questions: 1. as recommended 2. add a setting, which enables display of unknown or unmeasured free models, with
> an explicit warning."

- **Free models as a preferred choice** (decided: *postponed*): until a free model passes a 0 USD recheck before the
  beta (`TASKS.md`, M5). The review's D3 (`ai_access` picks each model's output mode and runs the answer check and one
  repair) and the "free model busy, try later or use the paid model" message for a provider's 429 move into the easy
  AI access batch. *Why:* today it would offer nothing for the scan and the parts and at most a slow writer.
- **Unmeasured free models** (decided): the picker offers only measured models (from `models.json`) by default; a new
  parent-gated setting also shows unknown or unmeasured free models, with an explicit warning. It comes with the picker
  work of whichever plan builds it first (the free models' plan or the easy AI access batch).

### Easy AI access for the beta (owner, 2026-12-20): **DECIDED; a spike alongside the batch "Story writing"**
The owner, verbatim:

> "Very important we need a user friedly way for making everything work at the beta. Most people won't create a new
> openrouter account if they don't know open router. We need a solution to offer them the full functionality anyway.
> 1. Free model through one or more app accounts (if possible) 2. paid solution: users buy credits or subscribe and
> get a fixed number of credits, and we use our own ai solution to provide answers, either via openrouter (ideally
> some better more cost efficient plan) or host our own specialized model. If the monetizing spike is after the beta
> we need a smaller spike with that focus before the beta so that people can even use the story generation."

Decisions:
- **Q9 changes:** OpenRouter onboarding friction is no longer acceptable at the beta. A beta family scans and gets
  stories without creating an OpenRouter account or knowing what OpenRouter is. Connecting an own OpenRouter account
  (OAuth PKCE or a pasted key) and the own endpoint stay as choices.
- **Two ways the owner wants offered:** (1) a free model through one or more accounts the project provides, if
  OpenRouter's terms and limits allow it; (2) a paid way: credits bought in the app, or a subscription with a fixed
  number of credits a month, answered by the project's own AI access, through OpenRouter (ideally on a cheaper plan
  than pay-as-you-go) or an own hosted, specialised model.
- **A smaller spike before the beta:** the full monetisation (7.2) and AI hosting (7.1) evaluations stay after the
  first families; this spike, focused on what the beta needs, comes first (plan
  [easy-ai-access-spike](docs/plans/m4-single-easy-ai-access-spike.md)). Research and design only, 0 USD, no
  accounts: free access through app accounts (OpenRouter's limits and terms, other providers' free tiers), key
  handling without a key in the app (OpenRouter's provisioning API, a minimal service vs a full proxy, abuse
  protection without user accounts, what the F-Droid build keeps), the paid way (store rules for digital goods and
  the Kids Category, receipt verification, a price model from the measured costs, cheaper routes than
  pay-as-you-go), an own hosted model (cost, quality, privacy, when it pays off), and the consequences for ADR-0001,
  the hard rules, the privacy policy and the owner's business steps. It recommends one architecture with a draft ADR
  and the owner's decisions; the implementation becomes its own batch before the beta. *Why a spike first:* every way
  the owner named touches hard rules (no own backend, no accounts, no secrets in code, kids' privacy) and costs or
  accounts, which the owner decides; the numbers of the free scan model spike feed it, so it starts after that spike
  reports.
- **The demo exploration** of "Free and local models" is subsumed: its free model through an account the project
  provides is option 1 of this spike, and its conflicts are the spike's questions.

### Easy AI access: the owner's answers (owner, 2026-12-21): **PARTLY DECIDED; a research spike for 3, 6 and 8; completed in the next section**
The owner's answers to the twelve decisions of the [easy AI access](docs/evaluations/easy-ai-access.md) report,
verbatim:

> "ai access:
> 2. okay, sounds fine
> 3. can you start a spike to research that?
> 4. okay.
> 6. we should always make sure to clean the images we send from any extra metadata, related to device, location etc.
> then i don't think sending drawings would count as personally identifiable information would it? unless sending
> images based on photos in general is not valid
> 8. research please what the rules are in germany. Do i have to register a business, is the "ich-AG" thing enough?
> What do i need to do to be able to offer subscription or credit purchases? "A bit more work" how much do the
> platforms cover and how much do we need to do?
> 9.ok
> 12. fine"

What each means:
- **2 (decided):** ADR-0001 gets the exception for a minimal key service that stores only the install id, the key
  hash, the attestation key id and a purchase ledger, never drawings, prompts or stories; "no accounts" reads "no
  personal accounts" (an anonymous install id is allowed). CLAUDE.md's hard rules change with the batch's ADR.
- **3 (researched):** a desk-research spike answers the vendor questions V1–V7 (plus V8: can app users get keys or pay
  through OpenRouter without our service) as far as public sources allow and drafts the messages for the rest
  ([plan](docs/plans/m4-single-easy-ai-access-rules-spike.md), [result](docs/evaluations/easy-ai-access-rules.md)).
  The owner sends the messages.
- **4 (decided):** invite codes with a project-funded monthly allowance of about 1 USD a beta family, an account
  balance of about 20 USD without auto top-up, a starter of 10 credits for later public installs.
- **6 (researched, the owner's condition kept):** every image sent is cleaned of device and location metadata (the
  app re-encodes them already; a test is to pin it). Whether a drawing then still counts as personal information and
  whether the Kids Category fits: the spike's answer is that Apple's 5.1.4 lists drawings as children's personal
  information, so no Kids Category; the owner decides with that answer.
- **8 (researched):** the German rules (registration, "Ich-AG", subscriptions and credit purchases, what the stores
  cover and what is left) are in the spike's result; the steps are the owner's.
- **9 (decided):** the key service lives in this repository under AGPL (a new top-level folder `services/`) and runs
  on Cloudflare Workers with D1 (about 5 USD a month at most; the free tier likely suffices for the beta). GitHub Pages
  can't host it (static only).
- **12 (decided):** the draft ADR "Kritzel AI: per-install OpenRouter keys from a minimal key service" is accepted. It
  implies the architecture of decision 1 (keep the own key and the own endpoint, add Kritzel AI through per-install
  keys), so decision 1 waits only for the owner's confirmation; the ADR gets its number when the implementation batch
  is planned.
- **Still open:** 1 (confirmation, see 12), 5 (purchases; the spike now recommends the subscription first, e.g. about
  200 credits a month for 2.99 EUR: Google's fee is 15 % on subscriptions and 25 % on one-time products (V6, answered);
  a lapsing monthly allowance is Apple's to confirm (V7)), 7 (lawyer), 10 (F-Droid and flavours), 11 (free models).
  The implementation batch is planned once they are decided.
- **Earlier on 8 (in the same conversation):** the owner asked whether selling subscriptions only is looser. The
  answer: not legally (still a trader with the same steps), but the fees are lower and a lapsing monthly allowance is
  likely fine, so subscriptions first, pending V6 and V7.

### Easy AI access: the owner's decisions (owner, 2026-12-21): **DECIDED; M5 batch "Easy AI access & content safety" approved**
The owner's second answer on the twelve decisions of the [easy AI access](docs/evaluations/easy-ai-access.md) report
and on the [rules research](docs/evaluations/easy-ai-access-rules.md), verbatim:

> "alright AI Access, looks good:
> 1. yes
> 5. yes 2.99 or maybe 1.99 could be good, maybe let's aim for 1.99 and offer 1 euro of credit, please check and
> recommen for profitability and attractiveness.
> 6. alright. we should write for families and parents to watch with their kids or something similar. Also mention the
> audience settings and who they are for
> 7. we can already judge a lot of these things from the research: Gewerbeanmeldung with kleinunternehmer regelung is
> enough, openrouter accepts this type of usage. Usage for 18+: that would only restrict direct uncontrolled api usage,
> we disregard that. But we need to add checks for improper language for all but the oldest audience setting. Ideally
> we should also scan pictures locally for improper content. All stories must be marked with their intended audience.
> Plan that in where appropriate. if we have a database and a service anyway lets add a spike to upload and download
> complete stories, to browse and share between users. for the beta it's enough to have an export and import button
> for stories, later maybe for resources too.
>
> 8. okay that's all fine, I don'T think you need IHK chamber fee for Kleinunternehme Gewerbeanmeldung. a) Consider my
> employment contract dealt with. b) We skip the vendor messages. c)Tax advisor only at the very end if necessary. d)
> done e) will do that when we prepare the beta or a as soon as needed for velopment.
> plan the rest before beta
>
> 10. okay
> 11. we can allow free models via the settings or what do you mean?
> everything else as recommend. make plans for everything to have it ready before beta.
> We will do beta in germany. release: all german and english speaking countries in the eu."

On 8, (a)–(e) are the rules research's suggested order: a = the employment contract, b = the vendor messages, c = the
tax adviser, d = registering the business, e = the store agreements and the OpenRouter organisation account. 2, 4, 9
and 12 were decided earlier (section above).

What each means:
- **1 (decided):** keep the own key and the own endpoint, add "Kritzel AI" through per-install keys from a minimal key
  service; [ADR-0027](docs/architecture/adr/0027-kritzel-ai-per-install-keys.md) accepted and numbered.
- **3 (closed without vendor messages, 8b):** no message goes to OpenRouter, Apple or Google. The owner judged from the
  research that OpenRouter accepts per-install keys inside a product (the management API's "unique API keys for each
  customer instance", the DPA's "End Customers"). The 18+ rule binds whoever uses OpenRouter directly; in the app the
  parent is the user, so it is disregarded. V7 (whether a monthly allowance may lapse at the period's end) stays
  unverified: the app words it as a "monthly allowance".
- **5 (decided, the price recommended):** the subscription first, **1.99 EUR a month with 1 EUR of AI allowance a
  month** (the owner's aim). The coordinator's check:
  - 1.99 EUR gross, minus 19 % VAT (the stores remit it) = 1.672 EUR net; minus 15 % store fee (Google's EEA
    subscriptions, [rules research](docs/evaluations/easy-ai-access-rules.md) V6, *verified*; Apple's Small Business
    Program, *verified* in the [report](docs/evaluations/easy-ai-access.md)) = **1.42 EUR proceeds**. In the other
    release countries VAT is 17–23 % (Ireland's 23 % gives 1.38 EUR).
  - The 1 EUR allowance fully used, plus OpenRouter's 5.5 % = 1.06 EUR: **worst-case margin +0.36 EUR** a month.
  - Typical use (8 stories): about 0.04 EUR without the AI clean-up, about 0.43 EUR with one clean-up per story:
    **margin +1.00 to +1.38 EUR**.
  - 1 EUR is about 190 stories without clean-up, or about 18 with one clean-up each.
  - Cloudflare's free tier likely covers the beta; the paid plan (about 4.60 EUR a month) is covered by about 13
    full-use subscribers.
  - **Recommended, decided with the third answer below:** 1.99 EUR a month with a 1 EUR allowance, shown as stories
    ("about 150 stories a month"), not as euros, with a cost note for the AI clean-up (about 12 stories each); a yearly
    plan later (e.g. 19.99 EUR); consumable packs later as an add-on that never expires. Decision 4's 10-credit starter
    for public installs and the beta's invite-code allowance (about 1 USD a month) stay.
- **6 (decided):** not in the Kids Category; a general category, rated for all ages. The store texts speak to families
  and parents ("for parents to make and watch with their children"), not "for kids" (Apple 2.3.8), and explain the
  audience settings and whom each is for.
- **7 (decided, the risks accepted):** no lawyer. The owner accepts the remaining legal risk: Art. 8 GDPR wording, the
  withdrawal wording for store purchases, a DPIA and the record of processing are drafted from the research without a
  lawyer's check. Further:
  - a Gewerbe with the Kleinunternehmer rule is enough;
  - OpenRouter's terms fit this use;
  - OpenRouter's 18+ rule is disregarded (the parent is the user).
- **7, the owner's new content rules (decided; the details settled by the third answer below):**
  - **A check for improper language** for every audience but the oldest, on the device. It covers the AI's text and the
    family's typed or dictated input to the AI. Recommended: a German and English word list plus the model's
    instruction; on a hit one silent retry, then "not suitable for this audience" with a parent-gated override.
    *Changed by the third answer:* the outgoing package is checked first and a hit blocks the send with a fix.
  - **Pictures scanned on the device for improper content**, "ideally": a spike first for a small, permissively
    licensed on-device model (nudity, violence) that doesn't flag children's drawings falsely. Recommended: it runs
    before a picture goes to the AI and on import, a flagged picture isn't sent, a parent may override. *Changed by the
    third answer:* postponed; only on export or upload, decided after a spike that also looks at the platforms.
  - **Every story is marked with its intended audience.** Recommended: child (the default), teen, adult, plus an
    optional custom text added to the fixed rules; story cards show the audience; an import above the device's
    audience opens only behind the parent gate.
  - **Sharing stories online:** a spike to upload, browse and download complete stories through the service, after the
    beta (it brings the DSA's hosting duties: notice and action, moderation). For the beta an export and an import
    button for stories (the `.story` sharing line); resources later.
- **8 (decided):**
  - (a) the employment contract is dealt with;
  - (b) no vendor messages;
  - (c) a tax adviser only at the very end, if needed;
  - (d) the Gewerbe is registered, with the Kleinunternehmer rule;
  - (e) the store agreements, the OpenRouter organisation account, Cloudflare and the Google Cloud project when the
    beta is prepared, or earlier when development needs them;
  - "plan the rest before beta".

  The IHK: membership comes with the Gewerbe, but no fee is due at this size (§ 3 IHKG: none while the profit stays at
  or under 5,200 EUR, none in the first two years for a new founder). Recommended (decided with the third answer):
  - get a USt-IdNr when opening the accounts: a Kleinunternehmer still owes reverse-charge VAT on services bought abroad
    (OpenRouter, Cloudflare), § 13b UStG;
  - a postal address for the Impressum and the DSA trader details (the owner's own, or a business-address service).
- **10 (decided):** Android gets a `play` and an `fdroid` flavour; F-Droid keeps the own key and the own endpoint, without
  Kritzel AI, purchases or Play Integrity; iOS has one build.
- **11 (decided with the third answer, "The rest as recommended"):** with the family's own key, free models stay selectable in the AI settings behind the
  parent-gated "show unmeasured free models" setting with its warning (decided 2026-12-20). The project-paid Kritzel AI
  keys offer no `:free` models: their free limits are shared per account, and none passes the scan or the parts today;
  one can be added to Kritzel AI's guardrail if it passes the 0 USD recheck later.
- **"Everything else as recommended":** the rules research's recommendations for 5–8 apply where the owner said nothing
  else. The order before the beta (recommended, decided with the third answer):
  1. the review fixes (2 plans);
  2. the batch "Lighting & looks", the single plan tablet-effects and that batch's architecture review;
  3. the batch "Easy AI access & content safety" (8 plans since the third answer; the image check spike alongside,
     off the batch's path);
  4. the extensibility spike;
  5. the offline batch, `.story` export and import, the M5 audio spike and the system pieces, and the basic figure
     animation;
  6. the beta preparation: store texts, the website, TestFlight external testing and Google's closed test (12 testers
     for 14 days).
- **Beta and release countries:**
  - the beta runs in Germany;
  - the public release goes to the German- and English-speaking EU countries: Germany, Austria, Luxembourg, Belgium,
    Ireland and Malta (*replaced by the third answer:* the UK, Germany, Austria, Switzerland and Ireland);
  - the US (and COPPA) are out of scope.
- **The website (recommended):** a static project site on GitHub Pages (`kritzeltheater.app`, the website line's
  stage 1) with the Impressum, the privacy policy and the terms for the allowance and credits, drafted from the
  research; the owner provides the address.
- **The owner's third answer (2026-12-21, on PR #163; it approves the batch with the changes below), verbatim:**

  > "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
  > audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the
  > see the effort and barriers etc.
  > Language check: the check should first run on the prompt or rather on the data package that is sent to AI before
  > it is sent (block the request and propose a solution based on where the bad language was found). only after that
  > we send and check the response
  > scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
  > have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
  > check if ios and android offer anything in that regard.
  > The rest as recommended."

  What it means:
  - **Target countries:** the UK, Germany, Austria, Switzerland and Ireland; the beta stays in Germany. This replaces
    Germany, Austria, Luxembourg, Belgium, Ireland and Malta. English may go to more countries later. The texts are in
    German for Germany, Austria and Switzerland and in English for the UK and Ireland. The effort and barriers of the
    two non-EU countries got a first pass in the [rules research](docs/evaluations/easy-ai-access-rules.md) ("The
    target countries UK and Switzerland"): the UK GDPR, the ICO Children's Code and, only with online sharing, the
    Online Safety Act; the Swiss revFADP; Swiss VAT on Google Play is the developer's (likely none below the Swiss
    threshold, to confirm). The privacy plan checks the open points first.
  - **Language check:** before any request leaves, the whole outgoing package is checked (the prompt, the family's
    typed or dictated text, figure names, story text sent for a change or translation, the extra rules, any other
    text). A hit blocks the send and shows where the word was found, with a fix that opens the screen that edits that
    place (change the idea, rename the figure, change or remove the line). Only a clean package is sent; then the
    answer is checked as before (one silent retry, then the parent-gated choice with the kept answer).
  - **Pictures:** the image check is postponed; it runs only when a story or picture is exported or uploaded, never
    before an AI send. The image check spike assesses a local model and what iOS (SensitiveContentAnalysis) and Android
    (ContentSafetyManager, SafetyCore) offer; the owner decides afterwards. It left the batch, which now has 8 plans.
  - **"The rest as recommended"** settles: the licence exception for Google's Play Integrity and Play Billing libraries
    in the `play` flavour only (CLAUDE.md, "Hard rules"); decision 11 (free models only with an own key, through the
    setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
    stories a month"; Q1–Q8 as recommended, Q3 replaced by the picture answer (Q4's import rule stays; Q6 the website
    and the address; Q7 the USt-IdNr; Q8 the order before the beta).

### The home: play a story, create a story (owner, 2026-12-20): **DECIDED, built in plan one-tap-story**
The owner's answer to question 5 of the batch "One-tap story" (2026-12-20, verbatim): "play example should be at the
bottom. top should be a) "play a story", b) "create a story". a) can open the story tab, click on a story, should show
a prominent play button. This can be the normal story tab UI. b) should let you choose from the possible options of
creating a story."
- **The home's order:** "Play a story" and "Create a story" on top, then "Scan a drawing" and "Library", the sample
  show at the bottom.
- **Play a story** opens the library's Stories tab; each finished story's card has a large play button.
- **Create a story** opens one chooser with every way to make a story: "One picture, one tap" (photos and an optional
  prompt become figures, a stage set and a story draft in one run) and "From my library" (the maker). Later ways
  (one idea, one tap) join the same list. The chooser remembers the way chosen last.

### Ways to create a story, the library switch and the trip (owner, 2026-12-20): **DECIDED, built in plan story-types-b-c**
The owner's answer to question 8 of the batch "One-tap story" (2026-12-20, verbatim): "Q8: a, b, and c should not be
in settings at all, they are just choices you make during story creation. i am not sure if the story needs to know how
it was created, but i guess it makes sense to add a tag (or system tag, mark - whatever we already use). but yes, we can
have a choice "one-tap from picture", "build from stage set/resources", "one-tap from idea". "Also use things from the
library" could be a switch on the first two. The second option "build from stage set/resources" should allow to go
into resources and add different resources and even scan a new image and build new figures and stagesets and still
return to continue preparing for the story. Your question: the device can remember the last choice on creation and the
stories themselves know via tag/mark."
- **Three ways in "Create a story":** "One picture, one tap", "One idea, one tap" (an idea or none; the AI builds the
  story from the library; needs at least one cut-out figure) and "Build from your library".
- **The switch** "The AI may add more from the library" on the first and the third way, remembered per way on the
  device, on by default (off by default since 2026-12-25, section "Library switch off by default, stories not
  softened"); no setting. The device picks candidates by their text metadata; only text goes to the AI.
- **Marks:** `made-from-idea` and `with-library-things` (with `made-from-picture`, `made-from-picks`).
- **The trip:** "Get more from the library" in the builder opens the library (scan, cut, stage sets as always), "Add to
  my story" collects, "Back to my story" returns with everything kept; what is new is marked.

### Scan privacy, sideways photos and a paper-puppet guide (owner, 2026-12-22): **DECIDED, planned in M5**
Answers to the three items that the UI design exploration's round 3 listed as "still open, not about looks":
- **"Cover the name" before an AI scan** (owner: "okay we can add that with a 'Don't ask again' option and
  setting"):
  - Children often write their name on a drawing. Before a picture goes to the AI scan, the app asks whether a name is
    written on it.
  - The parent drags stickers or blur boxes over it. Only the covered copy is sent; the drawing on the device and its
    cut-outs stay as they are.
  - The step can be skipped with one tap. It is shown every time until "Don't ask again"; a parent setting turns it
    back on.
  - No on-device text detection at first: ML Kit is not allowed in the default build, and a model of our own is
    a later question.
- **Suggest turning a sideways photo** (owner: "yes"): when a photo looks like it was taken sideways, the app
  suggests turning it upright before the scan.
- **A paper-puppet guide for parents** (owner: "sure why not"): how to print and cut the family's figures for a
  real paper stage. No date set; not needed for the beta.

### What the AI asks for, and test stories on a test phone (owner, 2026-12-22): **BUILT**
Plan [ai-wishes-and-test-stories](docs/plans/m4-single-ai-wishes-and-test-stories.md), ADR-0029; approved by the owner
2026-12-22: "yes, approved with Q1, and add the beta task. make sure the stories are kept this time."
- **What the AI asks for** (owner: "let'S log the looks and other missing things that the ai requests, that could be a
  hint for additional options are worth adding"): when the writer names a look, transition, action or effect the app
  lacks, the app counts it on the device: the kind and, only when it is an id-like word that appears nowhere in the
  story or the family's texts, the word. Never story text or prompts; nothing leaves the device. Settings (behind the
  parent gate) → "What the AI asked for" lists them by count, with Copy (by hand) and Clear. Each live check's report
  has the same table.
- **Test stories on a test phone** (owner: "will the stories be added on the phone as example stories? that would be
  better than using the demo player."): the live check's stories are written again on the sample drawings every
  device has (both writer models, every eval prompt and tone; within 0.10 USD) and kept in the repository as text
  (owner: "make sure the stories are kept this time"). A developer build (`--dart-define=KRITZEL_DEV=true`, also as a
  release build that runs unplugged; owner: "yes") shows Settings → Developer → "Load test stories", which loads a
  pack pushed from the computer; they appear with the samples, titled `[Muse] …` and `[Haiku] …`.
- **Never in store builds:** the developer entry and the test material exist only in developer builds; a CI guard and
  a bundle check on the built app make sure of it. Store builds come only from `flutter build` without the define
  (a beta preparation task).

### Made-up drawings in the repository, real ones locally (owner, 2026-12-22 and 2026-12-23): **BUILT**
The repository is public. The owner (2026-12-22): "let fable create a bunch of realistic sample images to replace the
real ones first", "okay, remove the drawings from the git history"; and (2026-12-23): "ideally you still use the real
pictures locally for spikes etc. and also for demo stories. the generated stories can go into the tests. but for
anything that flows into our development, finetuning, spikes etc. please use the local stories".
- **Rule:** no real child's drawing, nor anything made from one (photos, crops, masks, AI answers, stories), is
  committed. Committed tests and the shipped sample pack use the 17 made-up photos in `test/fixtures/drawings/photos/`
  (CC0, generated by `tool/made_up_drawings/`). Demos, spikes, evaluations and fine-tuning use the real drawings from
  the local, git-ignored `samples/` folder in the owner's checkout; only their numbers are committed. The exception of
  2026-12-19 for the six photos is withdrawn.
- **Sample pack 2:** eight made-up drawings (knights, dog, elephant, robots, tanks, kitchen, boats, street), nine stage
  sets and 22 stories in German and English; the first pack (on the real drawings) stays on the owner's machine as a
  demo pack, loaded in developer builds with Settings → Developer → "Load demo pack".
- **History:** the real drawings and everything made from them are removed from the git history after the merge
  (plan [replace-real-drawings](docs/plans/m5-single-replace-real-drawings.md), "After the merge: history rewrite").
- Measured on the made-up set: [Made-up drawings](docs/evaluations/made-up-drawings.md).

### The scene's look in the story editor (owner, 2026-12-23): **DECIDED, built**
The architecture review of "Lighting & looks" (F6) asked: "should a scene's start in the editor show its look?" The
owner: "F6: sure why not. plan in all of the fixes as recommended".
- The story editor's stage view shows each scene's start with its look, as the show's first frame after a cut. That
  means the colours of its time of day, season, weather and the story's mood, the drawn lights' glows, sun, moon and
  stars by the time, and the corner sky. Rain, snow and fog show as a still frame.
- The family's stage setting "Weather looks" counts there as in the show.
- Not shown: the look changes later in the scene, the speaker's light, thunder, and the opening's cover. The look is
  not edited there.
- With it the stage always plays looks; there is no stage without them any more.
- Plan: [editor-scene-looks](docs/plans/m4-single-editor-scene-looks.md), after the review fixes and the part `maker`,
  before the M5 batch. Built 2026-12-23 (the stage setting "Effects look" counts there too; the owner's check on a
  phone and a tablet is open).

### Effects round 2: open vocabulary, light sources, changes of light, storms, pieces and props (owner, 2026-12-23): **DECIDED; plan A and "Shadows" BUILT (2026-12-24)**, plan B planned
After the effects spike's short summary, the owner asked (verbatim):
> 1. all effects that use images or sprites should be modifiable by adding figures in the effects tab and marking them
> for an effect (ideally tags). 2. every effect should have some modifiable parameters beside the possible
> sprite/image - they need to be named well so the ai can use them at will. 3. try to orient the format and content on
> what the story generators put out, so as to be most accurate and effective (where possible without other drawbacks -
> ask me when in doubt) 4. please evaluate the findings and compile a list of new effects and features to add based on
> the most commonly asked types

The effect wishes evaluation (0 USD, 1,041 kept writer answers, counts in the
[effects catalog](docs/effects-catalog.md)) asked seven questions. The owner's answers (verbatim; the bracketed notes
say which question an answer refers to):
> 1.Try to be as open as possible for new input always. warm light means light with warm colors: yellow, red tints etc.
> it's probably always connected to something, where does the light come from? warm light can come from a lamp or fire
> or the sun or a candle. it can be a directed or undirected or localized glow effect with warm color tint that can be
> used for any of the above. if you need to create presets thats fine. Everything you create should be checked against
> ai for real usage at some point. 2. transition day probably means it changes to daylight, which would imply being
> dark before. sunset implies darkening with reddish orange tints or similar. i don'T care about migrations, we don'T
> even have beta now. you have to analyze this with real stories and be as accurate as possible using tags
> Transition:day-to-night, transition:naight-to-day, transtions:sunset (implies day to night). these would be changes in
> the scenes color and lighting right, from what i can tell. 3. okay [colourful = a new many-colour palette] 4. alright
> [settings as words after the effect's kind, not new schema fields] 5. this is good [tags for effect pieces] - we also
> want to have sets of props for specific usages, we then also add figures that match the props automatically via
> scan? we can allwo the ai scan to mark figures with those tags and then add them under props? similarly lightsoruces
> should be marked similarly: lightsource:sun, :moon, :star etc. then we have a standardized tag structure for the
> story writer to use and light effects could choose a source. Default sources maybe lightsource:scene or
> lightsource:background, lightsource:sky? does that make sense? see what we can take from that for now and maybe plan
> a new spike later to reevaluate with models for how they respond and use different effects, props, lights etc. with
> marked light sources or just by using what's in the scene etc. 6. you need more options: strong wind, lightning
> storm, rainstorm, snowstorm etc. mayb use the tag format again try to also find accurate aliases so that different
> descriptions may also lead to the right effect. semantically it should be accurate and correct.

And:
> make sure documentation is up to date especially make a list of existing effects and props etc. and beside it or in
> the same list, a list of requested desired props and effects - all with accurate descriptions - to track what we have
> and where we potentially want to be.

What follows from it:
- **Open effect vocabulary.** Effects are tag-style ids, `category:word` (`weather:thunderstorm`, `light:candle`,
  `transition:sunset`), with German and English aliases so that different descriptions lead to the right effect; an
  unknown id plays as the nearest known one of its category and is reported, never dropped. Every effect has named
  settings the writer writes as words after the id (strength, place, side, length, colour, and its own, such as a
  light's source, shape, tint and flicker).
- **Light** comes from a source: a candle, a fire, a lamp, the sun, the moon, or the whole scene or the sky; it
  may be directed (a beam), undirected (a wash) or localized (a pool or a glow), with presets. Its tint is a
  characteristic, not its meaning (owner, answers to plan A revision 1, below): warm, cold, neutral or a colour, given
  by the writer or derived from the source, the mood, the weather and the time, warm last. It keeps the stage bright;
  darkness has a source (night, or an unlit room).
- **Light sources are tagged** `lightsource:<word>` (the figure tag category formerly `light:`); the virtual sources are
  `scene` (indirect light on everything, the default; the owner: "background or scene either is ok, we just need one")
  and `sky` (from above); no `background`.
- **Changes of light within a scene:** `transition:day-to-night`, `transition:night-to-day`, `transition:sunset` (day
  to night through red-orange) and `transition:sunrise`, changes of the scene's colours and lighting; analysed against
  the real stories first. Scene changes may go through a bright `day` or a `sunset` colour.
- **Storms:** strong wind, thunderstorm, rainstorm, snowstorm and hailstorm as `weather:` ids with accurate aliases (a
  bare "storm" / Sturm is a strong wind; a thunderstorm needs thunder or lightning).
- **Colourful** is a new many-colour palette; yellow and orange join the colour words.
- **Migrations:** not a concern before the beta (the owner); the story format still gets its version bump, schema and
  migration as the project's rules ask, which keeps the sample and test stories playing.
- **Pieces and props (later, plan B):** effects that draw sprites take figures marked with `effect:` tags in an
  Effects tab; props are `prop:` figures, prop sets `prop-set:` (picnic, birthday, camping, pirate ship); the AI scan
  may set these tags and the figures show under Props; plan B ends with an assess-and-adjust round for them.
- **Real use:** everything new is checked against the AI (plan effects-round-2's four assess-and-adjust rounds, plan
  B's last round; the separate spike was merged into them, below).
- **Documentation:** the [effects catalog](docs/effects-catalog.md) lists what exists and what is wanted, with
  evidence and status, and every plan that changes effects keeps it current.
- Plan: [effects-round-2](docs/plans/m4-single-effects-round-2.md) (plan A), after the review fixes of "Lighting &
  looks", before the M5 batch; plan B in `TASKS.md` (M5, before the beta).
- **Built (2026-12-24)** by plan A: story format v6 with open effect ids and settings, the theater's `effects.json`,
  light tints, darkness with a source (`darkRoom`), changes of light within a scene, storms, hail, peeking, rolling,
  floating, flicker and a shadow area; the writer's LLM format 3 ([ADR-0030](docs/architecture/adr/0030-effects-are-open-hierarchical-ids.md),
  [effects catalog](docs/effects-catalog.md), [effect words](docs/evaluations/effect-words.md)).

**The owner's answers to plan A, revision 1 (2026-12-23, verbatim; the numbers refer to the plan's seven points: 1 the
open tag vocabulary, 2 `light` read as warm light, 3 `lightsource:background` vs `scene`, 4 the changes of light day
and sunset, 5 tags for pieces, 6 the storm kinds and the peek, 7 the live writer check):**
> about plan A(the original posting):
> Everything needs to be tested against AI and real stories to find the best structure etc. as mentioned. also keep in
> mind that we don'T only want to have cuddly baby stories. We can also have red light. gloomy mood etc. etc.
> Btw another cool effect: shadows, a real shadow effect where figures create a shadow against a light source and
> shadow without a souce as effect at will. I assume this would be a darkened shaped area.
> 1. sounds good. one extension maybe: we can offer more detailed descriptions than just category:word , we can also
> do like weather:storm:rain for example. from unspecific to more detailed or also add more details maybe:
> storm:rain:lighting etc. IS that already how it's planned?
> 2. light is not always warm light. we can have light with characterist "warm" or we can have "light" and
> "warmlight". it's not the same. moonlight is different. lamplight is also not always warm, especially when we move
> away from cuddly stories. star light, moon light are generally cool, lamp light is also sometimes cool so it depends
> a bit, ideally the ai specifies warm or cold. if unspecified we can also adjust by mood and weather and time of day.
> warm as default is acceptable for now. settings and presets are okay.
> Darkness can also come from the story: inside rooms are dark if there are no lamps etc. so there could also be
> weather environment or background light effects: darkness with source: night or with source: unlit room for example.
> 3. fine. background or scene either is ok, we just need one to mean indirect light on everything
> 4. yes sounds good. we just have to be careful that sometimes maybe the idea is to keep the sceen constant -> evening
> meaning constant half-light, day just meaning daylight for the whole scene etc. i hope we have that still covered.
> for transitions and changes that all sounds good.
> 5. sounds good, as mentioned above we could also chain more words to specify further.
> 6. sure
> 7. that is essential, you can use also more of the credits if sensible.
> Plan B: sounds good
> The spike sounds similar to play A point 7? maybe we merge those two as final assessment and adjustment?

Also (2026-12-23): the eval key has 10 USD; "for charging 10 $ we have to pay 2.5 $ in tax approximately".

What follows from it (plan effects-round-2, revision 2):
- **Hierarchical ids:** `category[:word…]`, general to specific (`weather:storm`, `weather:storm:rain`,
  `weather:storm:rain:lightning`); the most specific known id plays, unknown words are trimmed from the right, read as
  details or settings, or kept and reported.
- **Light is not warm light:** `light` has a tint (warm, cold, neutral, red, …); moon and star light are cool, candle
  and fire warm, a lamp depends on the story; the writer is asked to give it, otherwise mood, weather and time decide,
  warm last. Red, cold, harsh and flickering light and gloomy scenes are expressible, and half of the test prompts are
  not cuddly.
- **Darkness with a source:** the night, or an unlit room (`dark:room`, a new time look `darkRoom`): inside without
  lamps it is dark, and a lamp lights a pool.
- **Steady states stay apart from changes:** "evening" is a steady half-light for the whole scene and "day" daylight;
  only change words ("night falls", "the sun sets", "the lights go out") start a change of light.
- **One indirect source:** `scene`.
- **Shadows:** a free shadow area (`shadow:area`) in plan A; cast shadows from a light source and moving shadows
  (looming, passing) in their own plan "Shadows" right after it.
  **Built (2026-12-24)** by plan [shadows](docs/plans/m4-single-shadows.md), with the owner's answers of 2026-12-24
  ("When we have a sun that actually produces light or a direct light source we should have shadows. also
  potentially in very sunny weather etc. I think when a sun is visible, mild shadows under the feet … When there is an
  actuall lightsource that lights the scene or especially directed light, then we should have real shadows. Let's try
  that and see how it works out."): two levels by default (real shadows from the low sun, the moon, beams, placed
  lights and drawn lamps in the dark; mild ones under the feet when a sun is visible or the weather is sunny; none
  otherwise), `shadow:cast` / `shadow:none` to force them, `shadow:looming` and `shadow:passing`. Whether the corner
  sun alone should give mild shadows waits for the owner's device check.
- **Assess and adjust:** the structure itself is tested against both story models on real stories in four rounds
  (structure, adjust, the finished writer, adjust), up to 0.80 USD; the spike on how models use effects, props and
  lights is merged into those rounds (light sources) and plan B's last task (pieces and props).

### Library switch off by default, stories not softened (owner, 2026-12-25): **DECIDED, built**
The owner's words (2026-12-25, verbatim): "the option to use other figures from lib should be default off in story gen"
and, on stories that are not softened for grown-ups, "this must also apply for teens though, within limits".
- **The library switch starts off:** "The AI may add more from the library" on "One picture, one tap" and in "Build
  from your library" is off until the family switches it on; the device still remembers the last state per way, so a
  family that switched it on keeps it on. "One idea, one tap" still always uses the library. (Replaces "on by default"
  in "Ways to create a story, the library switch and the trip" above.)
- **Not softened, by audience:** the grown-ups' preamble asks the writer not to soften what the family asks for
  (tension, sadness, danger and dark humour are fine when the story calls for them); the teens' preamble asks it not to
  water down the suspense, danger, conflict or sadness a story needs, within its limits (no gore or cruelty in detail,
  no sexual content, no slurs, mild words only). The young children's preamble is unchanged. (Follows "Not every story
  is soft" in "Story modifiers" above.)

### Lights round (owner, 2026-12-25): **DECIDED; quick wins BUILT (2026-12-26), "Lights & stage" after M5**
The lights round (2026-12-25, research and concept, no repository change, 0 USD) looked at the lights, the colours, the
stage's frame and the figures' sizes on today's stage and proposed a lighting model: one rig per scene (a sky and a
ground ambient colour, a key light with a side, an edge glow), ten times of day as palettes, weather as changes to the
rig, light sources by colour temperature, no light-source figure added by the stage, a black frame with the picture as
the stage opening, and a rule that balances figure sizes. Its seven questions and the owner's answers (verbatim):

- **Overall:** "Overall very good, very impressive. all proposed visuals are great. Incase it's not planned: a
  transition(day<->night) should not only cover colours but also the direction: sun moving from left side morning to
  overhead center at noon to right side evening with moving shadows etc."
- **Q1, remove the crayon hatching from light and darkness?** "absolutely. even for for other things: I am not sure if
  we want that crayon look at all. some beatifully rendered glittering rain and snow might be nicer, spark definetely
  no crayon. Clouds is the only thing where it may be okay, but they should definetyl look better too, or maybe we
  don'T even need to show clouds if none were drawn. We use indirect effect as before and the sky are just darkens and
  spawns the rain, etc. if clouds are drawn they should be found by the scan and be darkened during storm and moved
  maybe. please look for nice effects for rain, snow, sparks. for lightning the flashing is goods, but for super
  special effects or scary strong storms some forked lightning would be great, maybe you can reconstruct that effect
  with the engine, again look at images and videos for inspiration."
- **Q2, stars at night?** "if there are stars, they should be used, if not we can skip them. if stars were added as
  figures they should be used. if stars were added as prop, they may be used during night. and if the story asks for it
  we can always add stars but maybe we just go for tiny emanating point lights or whatever fits, without a sprite or
  figure:"
- **Q3, ten times of day in place of six?** "perfect"
- **Q4, visible beams only on request?** "ok"
- **Q5, tall pictures leave wide black bars: keep, or zoom?** "agreed, plan zoom for later"
- **Q6, balancing when a stage set is made and through a "Balance" button, never during a show?** "yep"
- **Q7, how dark may night get (about a quarter of full brightness, never black)?** "okay. but maybe add an extra
  setting for "pitch black" where only the outlines are visible faintly? only if the story asks for something like
  that"
- **What happens when:** "Quick wins now -> ok"; ""Lights & stage" plan after M5 -> ok".

What follows from it:
- **Quick wins now, BUILT 2026-12-26** (plan [lights-quick-wins](docs/plans/m5-single-lights-quick-wins.md), the
  round's items 1 to 3; its three notes for the owner built as their defaults, open for the device check):
  the time's light cone and the crayon hatch of light and darkness go; the stage adds no sun, moon or stars; the area
  outside the picture's rectangle is black and the stage is clipped to the picture, in the show, the editor and the
  previews. The black bars beside a tall picture stay; the zoom is planned later (Q5).
- **"Lights & stage", planned separately after M5:** the rig and the ten times (Q3); the day ↔ night path with the sun
  moving from the left in the morning over the middle at noon to the right in the evening, with moving shadows; no
  crayon look for rain, snow and sparks, with nicer, glittering ones looked up from pictures and videos (Q1); clouds
  only when drawn: found by the scan, darkened and maybe moved in a storm, otherwise the sky just darkens and the rain
  starts (Q1); forked lightning for strong or scary storms, the flash stays (Q1); drawn stars (figures, and props at
  night) used, and stars a story asks for as tiny point lights without a sprite (Q2); beams hidden unless asked for
  (Q4); the night at about a quarter of full brightness and a "pitch black" setting with faint outlines, only when a
  story asks for it (Q7).
- **Figure balancing** (Q6): its own task, when a stage set is made and through a "Balance" button in the editor.

**The writer's lights: built 2026-12-28** (plan writer-lights, the batch's last). The story writer is offered every
time of day from dawn to dusk, pitch black ("only when the story needs it"), the hand torch and the light settings,
and is told that light has a source and a side. The live check (two rounds of 16 made-up-drawing stories on three
models, 0.14 of 0.30 USD): on the default model every light names its source and side, under half of the scenes play
at plain day or night, pitch black comes only where a story asks for total darkness, and all stories stay valid. The
word "torch" stays the hand torch. Two sample stories show it: the boats (a morning shower, a rainbow, then night
falls) and the knights (the golden hour); all samples are written anew later (story-quality plan 11).

### Lights & stage: the batch (planned 2026-12-25): **PLANNED, approved by the owner 2026-12-26**
The owner's feedback on the lights round is recorded under "Lights round (owner, 2026-12-25)" (written by the single
plan lights-quick-wins); this batch builds its items 4 to 9 and the feedback's additions. What it settles as product
behaviour, each from that feedback:
- a change of time moves the light's direction and the shadows (the sun rises on the left, stands overhead at noon,
  sets on the right); a drawn sun that is a figure travels with it (decided 2026-12-26: yes);
- weather, light and sparks are rendered, not crayon; the stage draws no clouds, suns, moons or stars of its own;
  drawn clouds darken in a storm and drift; forked lightning for strong storms, never for young children;
- stars: drawn ones are used; asked-for ones are tiny point lights;
- "pitch black" exists as a time of day a story must name (its look changed on 2026-12-26, see "Lights & stage:
  pitch black and the approval");
- figures are balanced when a stage set is made and on a button, never during a show;
- zoom for tall pictures is its own later task (`TASKS.md`).

Plans: `docs/plans/m5-lights-stage-*` (8); decisions: ADR-0036 and ADR-0037 (proposed); the weather research and the
mock-up: `docs/evaluations/weather-renderers.md`. Decided 2026-12-26: review finding G2 (how `theater/stage` is
cut) is option (a), the part `lighting`; the live check's budget is up to 0.30 USD.

### Lights & stage: the owner's follow-up (2026-12-26): **BUILT** (the sun rules 2026-12-26, the rainbow 2026-12-27)
The owner, on the batch "Lights & stage" (verbatim):
- On the sun: "'Your rule stays: mild shadows when a sun is visible or the weather is sunny, real shadows from real and directed light' -> this only makes sense if we replace the previous sun with a directed light or similar which casts shadows, as in 'the Lights, colours, frame and figure scale proposals' according to Times of day and also 'clear' 'moonlit light' etc. default should probably be a clear day (noon). Just trying to make sure we are on the same page and going with the proposals and not regressing our nice sun effects."
- On a rainbow: "Also: if possible add a rainbow effect based on lighting, multicolored shimmering arcs like a real rainbow? no figures/sprites unless prop or figure by the families, in that case it is used and emanates."
- From the manual review on the tablet: "the performance was fine for most things. in some cases there were two suns added for some scenes - but i hope we have none now."

What follows from it (plans 2, 4, 5, 6 and 8 of the batch at revision 2):
- **The key light is the sun.** The rig's key replaces the corner sun the stage used to add: its warm edge glow
  comes from the sun's side and it casts the shadows, mild (short, under the feet) under a clear sky at noon, real
  for a low or strong key. The weathers and times shape it.
- **The default is a clear day at noon.** A scene that names no time and no weather plays `noon` × `clear`; a story
  that names a time or a weather keeps it. (The first plan had made `day` an afternoon lit from the right.)
- **One sun.** The stage never adds a sun; a sunlight effect turns the key and draws none; a test walks the sample
  and test packs so that no scene shows two. Between the quick wins and the rig the stage has no visible sun glow
  unless a sun is drawn, and keeps its shadows.
- **A rainbow made of light.** A bow opposite the key light, red outside, with a fainter reversed second bow, the
  darker band between them and a slow shimmer, drawn without a sprite and without the crayon look; it plays when a
  story asks and by itself when rain ends under a low sun; a rainbow the family drew is used in its place and glows.
  No story, scan or stage set format change.

Built (2026-12-26, plan [light-rig](docs/plans/m5-lights-stage-2-light-rig.md)): the first three points, the key
light as the sun, the default clear day at noon and one sun per scene (the probe and the pack test). The rainbow
comes with plan 5.

Built (2026-12-27, plan [weather-renderers](docs/plans/m5-lights-stage-5-weather-renderers.md)): the rainbow made of
light, a soft shimmer opposite the key with the fainter second bow and the darker sky between, a bloom and glints when
it appears, by itself at 0.6 after rain under a low sun, a drawn rainbow glowing in its place; no sprite, no crayon,
built before the show. The owner's look on a phone and a tablet is open (`TASKS.md`).

Open for the owner (neither blocks): whether the rainbow may appear by itself after rain (plan 5, Decision 11), and
whether stories that stored the weather `neutral` by default should be migrated to `clear` (plan 2, Decision 13).
Both were answered on 2026-12-26, see "Lights & stage: the owner's answers on the mock-up (2026-12-26)".

### Lights & stage: pitch black and the approval (2026-12-26): **PLANNED, approved; plans 4 and 8 at revision 3** (plan 4 since at revision 4)
The owner, answering the open decisions (verbatim):
- On pitch black: "The outlines for pitch black dont look good. what we want is a very dark scene with the figures having a light faint glow or emanation around the contours, but light should still work, if there is a light source it will still light the area, it will just struggle vs the missing ambient light and maybe not reach as far. this should be similar to dark room. feel free to research some examples from images and videos."
- On the batch (the question: approve "Lights & stage" with option (a) for G2 and the 0.30 USD live check, plus the recommendations that don't block): "3. alright as recommended"

What follows from it:
- **The batch "Lights & stage" is approved** (2026-12-26). It runs after the single plans lights-quick-wins and
  review-fixes-easy-ai-access and before "Themes & design".
- **Decided with it:** review finding G2 is option (a), a part `lighting` in `theater` with the `LitSprite` port; the
  writer's live check may spend up to 0.30 USD; a drawn sun that is a figure travels with the time of day; whether
  the remaining crayon looks are retired is decided after the weather plan's result; "torch" means a hand torch
  (`light:torch`) unless the live check shows the story models mean a burning one.
- **Pitch black is a darker dark room.** Almost no light is left (about 3 % of full brightness, cool). Every figure
  keeps a faint, soft glow along its contour (a silvery blue, strongest at the edge, fading over about 3 % of the
  stage height), not a drawn outline. Lights still work: a lamp, a fire or a torch lights what is near it with a
  small bright core and a fast fade and reaches about 0.7 times as far as in a dark room; a figure inside that reach
  is lit like the picture around it and loses its glow; the figure that speaks glows a little more. Drawn lamps are
  lit. It still plays only when a story asks for it, and young children get a strong night in its place.
- **Built as recommended, the owner's question still open** (no explicit answer; neither blocks): the rainbow
  appears by itself after rain under a low sun; stories from a family's own lines keep the stored weather `neutral`
  ("as drawn"); and new with this change: a drawn lamp is lit in pitch black (say so if it should stay dark until the
  story lights it). All three were answered the same day, see the next section.

### Lights & stage: the owner's answers on the mock-up (2026-12-26): **PLANNED; plans 4 and 5 at revision 4, plan 2 at revision 3**
The owner, after looking at the mock-up, on the four questions that were still open (verbatim):
- P1, whether drawn lamps light up by themselves in pitch black: "yes"
- P2, the pitch black look and its numbers: "looks okay the figures are maybe glowing a tiny bit too much, thats ok for now."
- R1, whether the rainbow appears by itself after rain under a low sun: "yes but maybe a bit fainter"
- On the rainbow's look (written under "R2"): "can your inprove more? Lines look almost like drawn. Should be more like a shimmer maybe eve with some sparkle or glow when appearing. Idea: if we want two rainbows shown maybe the first looks like the second now, the scond becomes even more faint and diffuse."
- R2, whether stories from a family's own lines, which stored the weather `neutral`, should be migrated to `clear`: "Dont bother for old stories."

What follows from it:
- **Drawn lamps are lit in pitch black** (plan 4, Decision 13: decided).
- **Pitch black keeps its numbers; the contour glow is a touch lower:** 0.2 at the contour (before 0.25) and 0.32
  for the figure that speaks (before 0.4). Both are definition values, and the owner judges them on the tablet in
  the device check.
- **The rainbow comes by itself after rain, fainter:** at 0.6 of the strength of a rainbow a story asks for, and
  with one bow (plan 5, Decision 11: decided).
- **The rainbow is a shimmer, not stripes** (plan 5, Decision 14). Its colours run into each other without bands,
  its edges fade into the sky, its brightness wanders along and across the arc. The main bow is as faint as the
  second bow was; the second is fainter and more diffuse still. When it appears, its colours swell for a moment and
  settle and a few glints travel along the arc. It keeps its place opposite the key light, the 42° and 51° geometry
  and the reversed colours of the second bow, and costs no blur per frame on the low-end tablet. The owner has not
  seen the new look yet: it is in the mock-up and in the device check.
- **Old stories are left alone** (plan 2, Decision 13: decided). A stored `neutral` weather keeps meaning "as
  drawn"; no migration, no story format bump; only new scenes built without a look get `clear`.
- With these answers the batch has no open owner question left; what remains for the owner are the device checks
  (`TASKS.md`).

### UI design (requirement, 2026-12-09): **PLANNED, after the core features**
The app must look polished, cuddly and child-friendly, ideally built on the theme of the hand-made drawings. Plan:
explore with Claude Design alongside M3/M4 (mood board, two or three directions, clickable prototypes of the key
screens; the owner picks one), then build the design system and apply it in M5, before the beta, so test families
see the real look. Until then screens stay plain Material with big touch targets.
Ideas for signature touches (to pick from in the exploration):
- **Line boil:** outlines of buttons, frames and the title are redrawn with a new crayon seed a few times a second,
  like hand-drawn animation; still when the system asks for reduced motion. The crayon painter already exists
  (`lib/app/demo/crayon.dart`).
- **Paper world:** paper-texture backgrounds, masking-tape corners and polaroid frames for drawings in the library,
  sticky notes for hints, a cork board or a fridge door as the "My drawings" wall.
- **Scissors moment:** after a scan, a dashed line runs along each found figure, then the figure lifts off the paper
  with a shadow and a small wobble (the review screen's big moment).
- **The child's own figures as decoration:** the latest cut-outs peek in from the screen edges on the home screen and
  wave when tapped; empty states use them too.
- **Theater dressing:** a fabric curtain that opens on start, footlights, a bow and applause at the end, story cards
  as theater tickets with the source drawing as the poster.
- **A small guide:** a paper puppet or a pencil character for empty states, loading and the first steps.
- **Sounds:** paper rustle, scissors snip, curtain swoosh (own or CC0 recordings), off with the device's mute switch.
- **Two zones:** the playful kid area and a calm, grown-up parent area behind the parent gate.
Constraints: big touch targets and readable contrast stay first; German and English; phone and tablet. Fonts: most
hand-lettered fonts use the SIL Open Font License, which is not on the licence allowlist (an owner decision when one is
chosen; drawing our own lettering is the alternative).
- **Design and branding (owner, 2026-12-20):** the UI design exploration starts right after the batch "Story writing";
  its directions include a logo idea and app icon sketches; the final logo, app icon and store graphics come before
  the beta, after the trademark search.
- **UI design, round 2 (owner, 2026-12-20, after round 1's [design page](https://claude.ai/artifact/KaM3up6uiX9zT1QQCXXmke); verbatim):**
  > okay, so i checked the design... One important thing: as mentioned in the target audience setting, the app comes
  > primarily from the idea to make stories out of smaller kids drawings. But by no mean should we reduce all styles to
  > that. kids can be 0 - 12 as core group and even older. anyone who want to visualize a story with simple means or
  > who want to bring their drawings to life. So the look should be based on the styles of any drawings and paintings
  > of that group. We could even have a theme per screen (pur pencil outlines, aquarell, pencil shaded, crayon, oil,
  > wax, acryllic whatever) everything should feel open, relaxed  and fun. Font: Gaegu and Chewy seem more in the
  > direction i was thinking of.
  > We can even use handwriting for button, also we should use icons whereever we can, icon should be handdrawn, can
  > be different style.
  > We don't want straight lines and strict forms etc. everything should feel flowing and open, fun and adeventurous.
  > I did not really like any of the styles, the colors were okay but maybe also a bit too muted. I want a new run.

  What follows:
  - **Audience:** the core is kids aged 0 to 12, and older users too.
  - **Round 1:** none of its three directions is taken.
  - **Round 2** explores a look per drawing medium:
    - the media: pencil outline, pencil shaded, crayon, watercolour, chalk, wax crayon, finger paint, oil and acrylic;
    - themes per screen or per story, as definition files that can be extended (ADR-0026);
    - two concept looks: a child's drawing block whose screens turn like pages, and a children's book;
    - variants per audience, eye-catching for older users;
    - hand-drawn icons wherever possible, in several media;
    - handwriting on buttons;
    - the theater's effects and transitions reused in the UI: buttons written in, icons drawn in, particles, highlights;
    - brighter colours;
    - the fonts Gaegu (SIL OFL, so the allowlist decision is still open) and Chewy (Apache-2.0).
  - The curtain and footlight ideas above were already dropped (no curtains, owner, 2026-12-19).

### UI design, rounds 3 and 4 and the look check (owner, 2026-12-22 to 2026-12-24): **DECIDED, planned as the batch "Themes & design"**
The owner's notes on the private design canvases (rounds 3 and 4), the answers to the Flutter look check and the
answers after its run on an iPhone. The canvases and the look check stay private, because they show cut-outs of real
drawings; the [design system](docs/design-system.md) is the committed specification.
- **Direction (2026-12-22):** "Themes / design directions: very good, very nice all of them, we can go with that."
  Three themes: Zeichenblock, Bilderbuch, Nachtmarker. "The logos and icons: Very Good now, we can go this way."
  "Fonts per audience looks good." No theme change per screen ("I would not offer theme change per screen yet, maybe
  never. medium change per screen could be good").
- **Presets (2026-12-22):** "I want all 4 audience presets"; one medium each at launch ("We could also just go with
  4 presets and one medium for each"): little ones = Bilderbuch + finger paint, kids = Zeichenblock + coloured
  pencil filled, teens = Nachtmarker + neon ("neon should be early together with the teen preset"), grown-ups =
  Zeichenblock + graphite as line only and shaded. Parents can pick any preset for anyone.
- **Answers of round 3:** OFL-1.1 fonts: "yes" (the licence allowlist gains OFL-1.1 for fonts); a first-start
  question "Who is the app for?": "sure"; the page turn only from a tab or the page corner: "as proposed"; icon with
  a word: "whatever is more efficient"; a module for media, themes and presets: "yes. maybe a new themes module";
  the logo from the child's owl: "yes"; the name on two lines: "yes"; grown-ups' font: "Playpen Sans / Coming Soon";
  the theater's text: "follow the theme /preset as proposed - it would be nice if you can still override it and set
  it in the story possibly"; sounds: "on - find good quality sounds that are not obnoxious and play them not to
  loudly".
- **Notes of round 4 (2026-12-23):** figures on Nachtmarker get a sticker edge ("Accepted", "yes"); finger paint
  "All very good"; coloured pencil outlines "Agreed" (icons outlined in the fill's own colour, nothing large
  outlined); graphite: "do both variants per settings: alternating randomly or usage by screen content type";
  writing speed: "maybe a tny bit faster but not much" (220 px/s); icons: "they should be drawn always but maybe
  slow the first time and later a bit faster. It's a great effect let's not waste it"; "we should have a different
  font per audience preset"; the module: "themes is fine"; "We need no round 5 now".
- **Answers to the look check (2026-12-23):** strip labels on two lines ("as recommended"); coming back to a
  screen: "yes icons drawn in at faster pace and headings too"; "slow once per app start, faster after that" (per
  screen: "per screen is ok for now"); the grown-ups' alternating pencil: "I prefer random"; a new logo for the
  grown-ups ("Please create a new Logo, and don't use this one in either medium"): "I was thinking more of a
  drawing block of an artist or architect. so let's go with B for now" (the easel with a drawing block).
- **For later, low priority (2026-12-23):** "if possible it would be great to have a setting to render the stories
  in the neon style or dark style somehown."
- **Planning (2026-12-24):** "yes, start planning the design batch now". The batch "Themes & design" (11 plans) runs
  after "Easy AI access & content safety" and before plan B; it needs the owner's approval of ADR-0031.
- **Approval (2026-12-25):** the owner approved the batch. Its questions: the module `themes` (ADR-0031): yes; the
  look and the AI audience as two separate settings: yes; Hershey Sans with its credit line: allowed; generated
  sounds: yes; the parents' area always in the grown-ups' look: yes; four forms for the tier 1 icons only: yes;
  OFL-1.1 for fonts: yes. Usability round 5 is folded in before it is built (next section).
- **The look check's result:** on an iPhone 12 Pro Max in a profile build every preset ran at a steady 60 frames
  a second, on the first and on later visits.

### Usability round 5 (owner, 2026-12-25): **DECIDED, planned as plans 6 to 9 of the batch "Themes & design"**
An evaluation of the app's flows before the design batch is built (private pages; made-up figures only). The
owner's requirements of the day and the answers to the round's ten questions:
- **Requirements:** filter and order on every tab by all relevant properties; an open, logical UI with screens
  reused and related options linked; scanned images are artefacts that can enter one tap without scanning again;
  a one-tap story from a stage set; a switch "use all figures or a subset"; "use other figures from the library"
  off by default; a figure removable from a bad scan at any time, even after a stage set exists; every one-tap
  step's output available separately.
- **1. A picture's own page replaces the action sheet** on the Pictures tab, rarely used actions under "⋯": "ok".
- **2. "Everyone plays":** on by default when starting from a picture or a stage set, off in the story builder;
  "plays" means on stage at least once, not necessarily speaking; with more than six figures the app says so
  before sending: "ok".
- **3. "Not a figure"** may put any cut-out back into the picture without the parent gate, not only the ones the
  AI found, after a question that says where the figure is used; deleting keeps the gate: "yes". This widens the
  rule of 2026-12-18 (`CLAUDE.md`, "Targets").
- **4. "Made together"** reads what is already stored; real session records: "records would be good i think,
  maybe plan for later." (a `TASKS.md` line with an outline).
- **5. Tabs:** Stories, Pictures, Figures, Stage sets, Sounds, opening on the tab used last: "okay".
- **6. Search, filter and sort:** "there should be a single search field where you can just type stuff the
  searches for multiple things, then maybe a tiny button for a dropdown to specify search targets if necessary.
  sort can be a separate dialog/ui element". Filters by tag, type and so on stay, fitted to this.
- **7. What is remembered:** "just keep everything in the same app run on restart it can be reset , tahts
  sufficient for now." (tab, search, filters, sort and grouping).
- **8. A single figure may be left out** by tapping it on the one-tap screen: "sure".
- **9. Order:** the four functional plans run after design plans 1 to 5 and before the screen plans: "hm ok".
- **10. Words:** "Zusammen entstanden" / "Made together", "Keine Figur" / "Not a figure", "Alle spielen mit" /
  "Everyone plays", "Weitermachen" / "Carry on": "yes".
- **Icons:** on the round's icon page: "it'S okay for now."
- **Format (owner, 2026-12-26):** asked "format: (a) story format v7, recommended; (b) no bump; (c) don't save",
  the owner answered "7. till 8. as recommended": the story storage format goes to **v7** for the brief's
  `everyonePlays` and `leftOut` (ADR-0035 accepted, plan one-tap-from-anywhere). v7 is this batch's; any later bump
  of the story format is v8.
- **Approval of revision 2 (owner, 2026-12-26):** "7. till 8. as recommended": the batch "Themes & design" at
  revision 2 (15 plans) is approved, ADR-0032 to ADR-0035 accepted. Plan 7 also takes finding G9 of the
  architecture review of "Easy AI access & content safety" ("Rename the figure" from the AI scan through the door).
- **Order (2026-12-26):** the batch "Lights & stage" runs first, then "Themes & design", then plan B "Effect pieces
  and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.

### Props are roles that come and go; opening is a part animation (owner, 2026-12-30): **DECIDED, for plan B and the parts work**
- **Decision (owner, 2026-12-30, verbatim):** "i think prop can just be another role, it's a role that comes in as
  needed and is removed as needed without being explicitly added as a role or figure. And props should definetely be
  able to move etc. Also all the four steps except for „ooen" should also be available for all figures no? Maybe not
  scenery but u get the idea." Then: "the open step is basically just an animation with a part of the figure moving
  no? Maybe we can fold that into parts and animation instead of defining an extra step. Basically the scan shows the
  parts and possibly suggests the joints and one or more possible animations like gate part and castle -> gate opens;
  lid part and chest -> chest opens etc."
- **So:**
  - A prop is a kind of role. A step that uses it brings it on stage; nobody adds it to the cast or the library by
    hand.
  - A prop takes every figure step (move, bounce, spin and the like).
  - `show`, `appear` and `vanish` work for every figure; scenery the story shows or lets appear becomes a scene figure.
  - There is no `open` step and no open states. Opening is a part animation: the scan names parts and suggests joints
    and named animations ("gate opens", "chest opens"), which the writer calls as steps.
  - Holding a prop and handing it over come with the parts work as well.
- **Plan B's other answers (2026-12-30):** the new library tab is "Theater box" / "Theaterkiste"; "ours" means exactly
  the figures marked for a piece; a mark the scan sets counts without a tap; the writer check stays within 1.00 USD.

### The image check: option C, step 1 the local model (owner, 2026-12-30: "Image check as recommended"): **DECIDED, built**
- **Decision (owner, 2026-12-30, verbatim):** "Image check as recommended". That is option C of the image check
  spike ([image-check](docs/evaluations/image-check.md#recommendation)), in two steps.
- **Step 1, the local model** (plan [image-check](docs/plans/m5-single-image-check.md)): Marqo's
  `nsfw-image-detection-384` (ViT-Tiny, Apache-2.0, 22.5 MB) in `drawings`, in both Android flavours and on iOS, run
  on every picture of a `.story` export and of a later online upload.
- **What blocks and what warns:** the threshold is 0.8 for every audience.
  - A flagged picture **blocks** an online upload.
  - A flagged picture **warns** on an export; a grown-up may "share anyway" behind the parent gate.
- **Privacy:** the result never leaves the device, is not stored and is not logged. The check never runs before an AI
  send, at scan time or in the background.
- **What it catches and misses:** it catches photographed or drawn explicit nudity (published recall about 0.95 at
  0.8). It misses graphic violence and a child's crude drawing of a naked figure. The model's training data is
  proprietary and unpublished, a provenance risk recorded with the model, as with SA-1B and Places.
- **Step 2, later:** Apple's SensitiveContentAnalysis on iOS, once the owner has enabled the entitlement in the paid
  developer account. Step 1 does not wait for it.
- **Waits:** Android's ContentSafetyManager, until Android 17 QPR2 is common and the role holder is clear.
- **Answers to the plan's questions (owner, 2026-12-30: "image check plan: approved as recommended", the defaults
  of Q1–Q4):** Q1, the unchanged 22.5 MB fp32 file is bundled now, no int8; Q2, an export whose pictures could not be
  checked goes on with the note "The pictures could not be checked on this device." at the parent gate, an upload is
  blocked; Q3, the flagged pictures are shown only to a grown-up after the gate (the child's warning shows no picture
  and names no reason); Q4, whether the pictures of an imported `.story` are checked is decided in the export and
  import plan. Built by plan [image-check](docs/plans/m5-single-image-check.md), [ADR-0042](docs/architecture/adr/0042-pictures-are-checked-on-the-device-before-sharing.md).

### No migrations until the public release; outdated stories are thrown away (owner, 2026-12-30): **DECIDED**
- **Decision (owner, 2026-12-30, verbatim):** "And again: backwards compatibility is irrelevant until release" (on
  the figure roles plan), then: "yes please. Dont waste work on migration etc. Outdated stories can also just be thrown
  away. Thats why i would suggest trying to reach advanced beta format before creating too many new stories outside
  for what is needed."
- **So:** until the public release, a change to a saved format bumps its version and updates its schema and fixtures,
  but needs no migration; data in an older format is skipped or reset, never misread (`CLAUDE.md`, hard rules). The
  formats in reach (story format v7 in "Themes & design" plan 8, v8 in "Story quality" plan 10, the figure roles, plan
  B) run without migrations.
- **Stories:** keep new stories to what is needed (tests, evaluations, the owner's checks) until the formats are close
  to their beta shape; the demo and developer test stories (plan 11's first task) come after v7 and v8, as already
  ordered. Stories in an outdated format are written again or dropped, not converted.

### Details the scan sees become parts, and parts may come off (owner, 2026-12-30): **DECIDED, for the figure parts work**
- **Why:** stories used things drawn on a figure as if they were separate (the red flag on the knights' castle tower
  taken down, or ending up stuck on a knight), but the stage moves only whole cut-outs.
- **Decision (owner, 2026-12-30, verbatim):** "We go with „the figure parts work could cut such details out as
  separate parts.“. Remove the „drawn details can't come off“ idea. Creativity must always be king, if the writer can
  perceive the flag separately then it should also be addressable as a separate part. We can see here that it may be
  necessary for parts to come off sometimes too."
- **So:** no writer rule that a figure's drawn details stay on it. Whatever the scan names as a detail of a figure
  (the flag on the tower, a hat, a sword) is meant to become a part the writer can address on its own; and a part may
  come off its figure (be taken, dropped, handed over, stuck on another figure), not only move in place. The figure
  parts spike and the M6 parts work plan for both; until then such moments are only spoken.

### The Android emulator tests run only when needed, and every night (owner, 2026-12-31): **DECIDED, built**
- **Decision (owner, 2026-12-31, verbatim):** "maybe we should run the android emulators a bit more sparingly too,
  that might help. only when necessary or at night like iOS.", then "yes go ahead with the emulator change".
- **So:** every pull request still runs `checks` and both Android APK builds; the emulator tests run on a pull request
  only when it changes native code, shaders, the on-device models, the device tests, CI or the packages, or carries the label
  `device-tests`; never on a push to `main`; every night with iOS. A session that changes screens or flows runs the
  affected integration test files on local Android emulators, phone and tablet, and reports them in its pull request
  (`CLAUDE.md`, "Targets").

### Windows, lighting, the order and look sounds (owner, 2026-12-31, evening): **DECIDED**
The owner, to a numbered list of open questions: "1-6 as recommended 7. we don't have decent sounds yet but i guess we
can implement the playing part already? 8.ok 9. sounds good".
- **Windows:** the drawn windows' light and the default indoor beams, as wide as the window without the dot, may be
  merged (PR #306).
- **Lighting code:** the sky cover is made once, then the scene's look gets its own part with 2,000 lines; `lighting`
  keeps its 6,000. Both on Opus.
- **Order:** the speed check of "Themes & design" (plan 15) measures and fixes before the icons (plan 14) and closes the
  batch after them; plan B's first plan starts after the pause button and the lighting clean-up.
- **Plan 13's looks stay as built:** the parent gate in the look of the place that asks; a phone's subtitle on the
  picture; bubbles may cover scenery; the frame's marks fade after three seconds; the end's buttons under the stage
  where there is room; the teens' captions in capitals.
- **Pause:** the button top right and a big "Go on"; a tap on the stage doesn't pause; leaving the app or a call pauses
  and the show stays paused; no pause sound, no skipping.
- **Look sounds on iPhone and iPad:** the playing part comes now (a small plan first); the sounds stay off by default until better ones
  exist.
- **"Carry on"** keeps counting figures, a stage set and a story only.
- **The effects catalog** is kept current by a rule in `CLAUDE.md`.
- **The module wiring clean-up** (follow-up 3 of the module entry points' review): asked again once "Themes & design" is
  closed.

### Small answers on the open reviews (owner, 2026-12-31): **DECIDED**
- **The look of story making and the editors** (plan design-stories-editor, its seven decisions as built): "plan 12
  looks fine". The note that covered a heading's buttons on wide screens is fixed in plan design-settings-theater.
- **A play the language check flags** stays unwritten, as today ("okay for now"); a way for a parent to release it is
  looked at again if the beta shows it happening.
- **The legal texts** (privacy policy, terms, imprint, help, store texts) are read by the owner once the beta is ready.
- **The sample pack for the beta** is decided at the final sample check ("yes").
- **The Boost Software License 1.0 is allowed for development-only packages** ("allow boost"): `json_schema` has been
  a dev dependency under it since M1 and was found on its update (PR #256). It is permissive and never ships; the
  allowlist for shipped packages stays as it is.
- **The names check's 28 optional pairs are dropped** ("yes"): its numbers decided the names fix, and the final round
  reads the writers again.

### The nightly rerun, the captions' mark and the story editor (owner, 2027-01-01): **DECIDED**
The owner's answers to three questions:
- **A nightly run that only lacked runners is rerun once by itself** ("ok. do these mac runs run only at night? if not
  consider making them nightly too, to reduce the load."): only when every failed job never got a runner, so it can't
  hide a real failure; `actions: write` is the only new permission. The iOS jobs already run on GitHub only at night
  (since 2026-12-14).
- **The theater's part `captions` gets a size mark of 2,000 lines** ("ok").
- **The time and weather choice goes into one task "Improve the story editor"** ("well, we do have a task to improve the
  editor no? this task could go in there unless you consider it very low effort"): it isn't low effort, since a choice
  per scene has to fit the scene's look, the lights and a drawn sky. There was no such task yet, only single lines; the
  new one collects them (the choice, renaming a role and, later, a sound's "Used in" opening the
  editor at its line). Fable writes the plan, and the owner sees it before it is built. The figure editor and the
  editor registry stay tasks of their own.
- **Later the same day: that task goes after the beta** ("The improve story editor can go after the beta."), with
  everything it collects, renaming a role included. (Changed the same day, see the next section.)
- **The new effect looks are good** ("The pictures look good.", on the pictures of plan B plan 1, 2026-12-31: stars,
  hearts, leaves, a burning figure, a fire burst and a fire trail): the plan's comparison keeps them and only refines.
- **The name is searched in the app stores and the web** ("yes, do the trademark research"): no app is called
  Kritzel-Theater. The trademark registers don't allow automated searches, so the owner searches them by hand.

### The stage set editor first, the story editor on top of it (owner, 2027-01-01): **DECIDED**
The owner's words: "maybe lets just improve the stage editor for now? we can set the weather there maybe? and also the
rolename and id per scene? so that we can already set up multiple figures playing the same character?", and for the
story editor "maybe an editor above the stage set that allows you to jump into editing the stage sets per scene?".
Decided on a short proposal ("questions as recommended", "Add it to the roadmap and write the plan"):
- **Before the beta, the stage set editor:** a time of day and weather per scene, several figures that play one
  character, one name per character; and a role of a finished story can be renamed (moved back before the beta).
- "Let the story decide" stays the default, and the story may change the weather within a scene: the family's choice is
  the scene's start, never a limit for the writer.
- **The character link lives between figures in `drawings`**, as decided on 2026-12-18, so it works in every stage set.
  Families see names and pictures, never an id. The app suggests a link for equal names and never links by itself.
- **Two figures of one character in the same scene:** only one is on stage at a time, and the editor explains it. Twins
  stay two characters.
- **After the beta, the story editor as an overview:** the scenes in a row, each opening the same stage set editor, with
  the question "Only in this story" or "Everywhere" when other stories use the stage set.
- The plan is written on Opus, as an exception the owner made for this plan.
- **The plan is approved with two changes** (owner, 2027-01-01: "i approve it with aboves changes"), up to 0.30 USD for its
  live check included:
  - **A changed name asks where it counts** ("if the name is changed, ask if the name change should take effect everywhere
    or only in that stageset/scene"): a stage set may have its own name for a character, and without one it follows the
    character's name. It counts for the whole stage set, since a role has one name in a show.
  - **Only a story's first scene in a place starts with the family's time and weather** ("for now we can go with only the
    first scene"); later scenes there are free.
- **An idea for the later story editor** (owner, 2027-01-01: "i think if we have the manual editor then you could also add
  mutple scenes, every scene being a stageset and each having their own setting"): the family adds scenes to a story by
  hand, each a stage set of its own with its own time and weather.

### Every effect material in five forms (owner, 2027-01-01): **DECIDED**
- The owner asked: "wasn't the impact supposed to have multiple variations too? dust, sparks etc.? also you built the
  fire trail but left the dust and spark trail? i think we have a set of basic particle effects: fire, smoke (maybe fire
  + smoke as well or thats just a combination?), sparks, hearts, stars, dust (you maybe forgot that one?) and possibly
  others? i think we should for each of them have the trail and impact and stationary effects, maybe also the burst that
  we had for fire. please assess that"; on the proposal: "very good assessment, implement as proposed."
- **Twelve materials, five forms:** fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves and, new, water
  (jumping into a puddle), snow (a snowball hit) and bubbles (under water); each **stays**, comes **once**, **bursts**, is
  an **impact** or a **trail** behind a moving figure. The dust, smoke and spark trails and impacts existed already; 43 of
  the 60 pairs are new. Fire with smoke stays a setting of fire.
- **The fifth form, "once",** came the same day, on the hearts that rise one time: "the one time thingy is a bit like
  impact? or we use an extra form for it "spawn" or whatever so that everything again exists in all forms." One soft lot
  appears, moves as the material does when it stays, and is gone; an impact is a hit and a burst blows out hard. Today's
  hearts and sparkles are this form.
- **The writer picks a material and a form** instead of learning 60 effects. It learns the words in plan B's last part.
- **An impact without a material** is paper scraps.
- **Two looks change:** sparks, almost invisible by day on light paper, and dust: "the dust should be a bit more yellow,
  beige, brownish and it should be more like multiple tiny clouds that disperse faster to differentiate it from the
  smoke." The looks he approved (hearts, leaves, stars, the burning figure, the fire burst, the fire trail) stay.
- A small step of its own, after the effect looks and before the family's own pieces
  (`docs/plans/m5-single-effect-forms.md`), planned and built on Opus, an exception the owner made; no AI cost.

### Actions that set off effects (owner, 2027-01-01): **IDEA, for the figure parts spike and the animation research**
The owner (verbatim): "what about using actor actions like, jump, run, walk and maybe adding some minimal physics? a figure
that jumps can cause a small impact based on their size and weight? should we add that to our parts and animation
research?" It goes into that research (M6). The coordinator's proposal for it, still to be examined:
- **Actions set off small effects by themselves:** a jump's landing an impact, running a trail, walking hardly anything,
  falling a bigger impact; also squash on landing and stretch on take-off.
- **Minimal rules, no physics engine:** the weight comes from the figure's size on stage and a word for its kind (light,
  normal, heavy, floating; from the scan's tags, changeable by the family); a landing's strength from weight and height.
  Only a very heavy figure shakes the stage a little; a balloon or a ghost lands without anything.
- **The material comes from what is under the figure:** the picture zones' ground, water and floor, and words like snow,
  sand and leaves: dust on earth, a splash in water, powder in snow.
- **The story's word always wins:** an effect the writer asks for replaces the automatic one; the writer or the family can
  switch it off; calm and bedtime stories keep it quiet; all within the particle budget and the flash limit.
- **The spike answers:** how it reads on drawings (the made-up set in the repository), whether it is part of the "basic"
  animation before the beta, and what it costs on a slow tablet.
- It needs the effect materials and forms (above), the picture zones and the figure roles' ability tags.

### The writer says what, the stage works out how (owner, 2027-01-02): **IDEA, for the same research**
The owner (verbatim): "we can use actions too to let the write animate actors without handling the details: there are fixes speeds and animations for "move to" and the writer just says move to the flag at the castle and "grab" and then the player will use "walk" and "jump" and "grab" at the correct coordinates and maybe even plan the path around water or obstacles? does our flutter engine support things like that? we are getting into game engine territory but it might actually take load of the writer and automatically add some fun effects?"
The coordinator's proposal for it, still to be examined:
- **Actions with a goal instead of coordinates:** go to, grab, give, put down, jump over, hide behind, chase, look at;
  the goal is a role, a prop, a named thing in the picture or a zone; an optional manner (sneaks, rushes).
- **A director step in our own code** turns an action into the basic steps of today (move, jump, turn, effects) before
  the scene plays: speed from size and kind, the same story always plays the same, and pausing, captions and the checks
  keep working. Coordinates stay allowed, so nothing the writer can do today is lost.
- **Ways, simple rules first:** walkers keep to the ground, flyers fly straight, swimmers cross water; small obstacles
  are jumped over, large ones passed in front or behind; a path search on a coarse grid only if the rules don't do.
- **What the engine gives (Flame 1.38.2, read in its source):** moving along a path, sequences, rotating, scaling,
  collision shapes; no path search, and no knowledge of what a figure can do. Both would be our own pure Dart code.
- **What is missing:** where things and obstacles are (scan, picture zones), holding a thing (one figure attached to
  another), hands that reach (figure parts). Without parts, a grabbed thing just sticks to the figure.
- **The research answers:** which actions stories need most, whether the writer's stories get better and its
  instructions shorter, and which first set ("go to" and "grab and carry") fits before the final writer round.
- **The owner's answer** (2027-01-02, verbatim): "Important: we also want to cover stages that are shown from the top or
  like semi isometric. normally that info should come from the backgrund image but probably the stage set has the final
  say. otherwise good recommendation, go to in different speeds and grab and carry and jump should come first, also things
  like wobble, spin, fall over etc. could maybe go in already. at least into the research and assessment. face towards is
  also a very useful one that could be implemented as head movement or figure movement and possibly flipping the figures
  direction. And "Picture zones" should already identify collision zones, it probably makes sense to make every object
  with a collision zone into at least a scenery actor, if that would not happen anyway."
- **The coordinator's assessment of it** (the owner said yes to planning it, below):
  - a place has a view: from the side, from above, or slanted; the scan suggests it, the stage set decides; it changes the
    ways, the sizes with distance, who stands in front, jumps and shadows. Figures drawn from the side stay upright
    puppets on a map; only figures drawn from above rotate (ADR-0012 stores that per figure already);
  - areas come from the scan (ground, water, wall), obstacles from the cut-outs: a thing blocks with its foot in a side or
    slanted view and with its whole outline from above, worked out on the device; whatever blocks becomes at least a
    scenery figure; gates, bridges and tunnels are passable;
  - a first set that needs no figure parts: go to (slow, normal, fast), face towards, jump over or onto, grab, carry and
    put down; wobble, spin, fall over and the like exist as steps and effects already and join it;
  - face towards: flip (side view), rotate (from above), a small lean (front view); the head alone comes with figure parts.
- **Decided by the owner (2027-01-02, verbatim):** "yes, add the bonus too as a setting per scene/stage set and possibly
  per story. give the writer control over that setting but also the "look at" and "look away" options. as default we can
  do everything looks at the speaker." The yes is to: extend the picture zones plan (the place's view, what blocks the
  way) and write a plan for the first actions, built after it and before the figure parts research, both written by Fable
  from 2027-01-03 and approved by the owner before anything is built. The bonus is: figures look at whoever speaks.
  - **Looking at the speaker** is on by default, a setting of the story and of a scene or stage set; the writer can set it;
  - **look at** (a role, a thing, a place) and **look away** (from one) are the writer's own actions.
  - **Also decided** (owner, 2027-01-02: "yes do it as suggested."): the writer's "look at" or "look away" holds until its next one or the
    scene's end and beats the automatic look; what a family sets by hand in a stage set beats the writer's setting;
    nobody turns for the narrator; things, sleeping or lying figures and figures on their way don't turn; turns are
    slightly staggered and only happen where a figure really looks the wrong way.

### The story tests' inputs, languages, and who says an own line (owner, 2026-12-29): **DECIDED**
- A read-only check of every story test's inputs (2026-12-29, 0 USD; its numbers are on
  `docs/evaluations/story-quality.md`, "The input check") found six faults in the inputs and in how the tests were
  laid out, two of which changed what was compared: figures marked "silent" may not speak although the mark only
  says whether a thing makes a noise; the family's own lines were handed over without a speaker and went to the
  narrator; every scan answer was German, also under English stories; language was tied to the drawing; four
  drawings carried almost everything; the judges were not told the order.
- **Checking inputs** (the owner): "it's quite terrible that we have been evaluating techniques and models on bad
  input. make sure to always check input for any test or evaluation cases properly, otherwise the results may be
  totally wrong." Every test and evaluation from now on reads its inputs before it trusts its results and states
  which inputs were checked (the checklist on the story-quality page).
- **Languages** (the owner): "Should we not just english everything force english stories and german everything for
  german stories? This should be the normal usecase and should provide a clean test setup." English stories get
  English scan answers (names, the stage set's title, the setting), German stories German ones; each drawing still
  appears in both languages.
- **Own lines** (the owner): "i think lines need to be set separately and always be tied to an actor or the narrator
  or possibly a set of possible speakers. Any of, all of, only, whatever works. I dont see why adding an orphaned
  line should be possible."
  - The coordinator's proposal, approved: each own line is its own row; the speaker is picked first (a figure of
    the chosen picture or stage set, the narrator, "one of these" for two or more figures, or "anyone"); the text
    is typed or dictated and kept word for word; rows can be moved and deleted.
  - "All together" (a chorus) is a later step: the stage and the voices cannot play one line from several figures
    at once.
  - The story format: carried by v8 together with story plan 10; a migration gives old nameless lines to the
    narrator explicitly.
  - Its own single plan, run before story plan 10 (`docs/plans/m5-single-own-lines-speakers.md`); the picker's
    look is design work on Fable.
- **The approval** (the owner): "Yes go ahead", to: (1) the speaker-per-line own lines as their own plan before
  story plan 10; (2) the fix of the test inputs and of the "silent" rule, with up to 1.60 USD from the reserve
  `dearer-final-run` (5.70 to 4.10 USD): `docs/plans/m5-single-eval-inputs.md`.
- **Who may speak** (part of that fix, measured before it is kept): every figure with the role actor may speak; a
  thing's "makes sounds" means a noise of its own, not words.
  **Reversed in part by the owner the same day,** after the fix had also taken lines from every thing: "clean
  inputs: i don't see a purpose in forbidding the story writer from letting objects speak, you twisted the meaning of
  my setting. I think our main choices were: background, unmovable and movable and acting no? i don't think we need
  the extra sound setting, do we? even the nonmovable is questionable as the object probably still should be able to
  move but maybe just stay in the scene, setting? Like an interactable scene object or character, if that makes
  sense? compared to the active actors which are the main actors? … we can have an extra setting to mark, "can make
  noise" and separately "can speak". I feel like they should always be on by default. so maybe make them tags:
  "can't speak" , "can't make any noise" whcih families can use, but by default all is possible so that the writer
  can build the best possible story." Then: "okay, do it like that. One thing I would like possible: if the writer
  thinks the house on the hill should speak, he can make it a scene figure. so that roles can follow the story if
  sensible". And on figures painted into a background: "if it's a figure then it is already cut out. if it stays
  marked "fixed" it may be painted in the background by the player, but only then do we know right? during story
  writing, if the writer get's the figure info he can still make it a scene figure, no?"
  - **Every figure may be given lines and may make a noise** (fix things-may-speak, 2026-12-29): the writer's craft
    decides when a talking thing serves the story; no sheet and no check forbids it.
  - **To be planned:** three roles, scenery (painted into the background), scene figure (its own piece, stays in
    its scene, can move a bit, speak and make noise) and main actor (the cast); abilities on by default, with the
    opt-out tags "can't speak" and "can't make any noise" in place of the switch "Speaks / makes sounds"; the writer
    may raise a figure's role when the story needs it (`TASKS.md`, "Figure roles follow the story").
- The plan "V4 Pro as the teen writer" waits for the re-run of V4 Pro against Gemini on the corrected inputs, for
  all four audiences.

### Names for nameless figures, the teen writer, and comparisons on the same inputs (owner, 2026-12-28): **DECIDED**
- The owner, on the second DeepSeek test's pairs (code `KT-ds2-RRLLLLRRLLLRRLLRRRRLRLLR-35`: V4 Pro in 10 of 24, teens 5
  of 6, grown-ups 0 of 6): "the stories with the birthday candles and cake and dog are basically all terrible, is the
  prompt maybe bad or something like that?". The coordinator found the made-up set's figure names in German in English
  plays (`Kind in Grün`, `der Hund`), a crowded and faceless cast, and one obvious plot.
- **The writer may give a figure that has only a description a short name of its own**, which the family can change in
  the editor (the owner: "1. sure"); it also translates descriptive names into the story's language and keeps real
  names. Looked into and tested in plan new-cards with a hint against the drawing's one obvious plot, before and after in
  blind pairs, within its 1.00 USD.
- **Tested and built (2026-12-28, plan new-cards; the owner on the budget: "the bigger version is okay", 0.60 USD,
  0.59 spent):** 56 stories of the made-up set, four arms on the same inputs, two samples each
  (`docs/evaluations/story-quality.md`, "The birthday drawing"). The writer now writes a descriptive name in the
  story's language, gives a figure that carries the story a short name and a trait, and says once in the stage
  business who it is, so the right figure plays it; the name is the role's name in the story (no format change).
  English roles that kept the German description: 43 of 44 before, 0 of 39 after; the blind critic's score for
  names: 1.4 before, 3.9 after. The hint against the picture's own plot showed no gain and is not built. Open: the
  editor cannot rename a role yet (a task of its own); the plays of one picture still tell one story, and the
  writer picks the same names every time (the dog is "Barnaby" in 21 of 56 plays): for the improvement round, the
  app deals whose story it is and a few names.
- **V4 Pro as the teen writer is planned as its own plan after plan new-cards** (the owner: "2. okay"; the bar set
  before the test, five or six of the six teen pairs, is met; with the first test the owner preferred V4 Pro for teens in
  8 of 9 pairs, the critic Gemini in 5 of 6): a writer per audience, step cards per writer model, a pinned provider or a
  highest price, with one more round of teen pairs on the new cards before the switch.
- **Comparisons on the same inputs** (the owner: "btw. when you give me comparisons they should be on the same inputs,
  otherwise it's random"): every pairs page and side-by-side gives both sides the same input (drawing, request,
  audience, language, tone, genre, idea), shows it above each pair, says what differs, and prefers more than one sample
  a side or names single-sample luck. The second test's pairs did share their inputs (only the model and its fitted
  step cards differed), but the page did not show them.

### Story quality (owner, 2026-12-26): **PLANNED as the batch "Story quality", approved by the owner 2026-12-26**
The owner's brief (2026-12-26, as recorded by the research session of that day): the test stories on Android were
"very boring"; only ballad, rhyme and unbearably boring were "semi okay". "Good stories first, kids stories second."
A new tone "sarcastic". Everything in the story creation structure may change. A large test run against known,
successful stories, with the best and the worst shown at the end. And: "fable to be used for all story generation
work, as this is the core of our app" (CLAUDE.md, "Story generation work").

**The diagnosis in short** (the research report is local; its numbers are from the 39 committed stories): one
request writes plot, dialogue and stage directions at once, and one sentence of its 9,800 characters is about
writing; without a tone the writer re-enacts the prompt; softeners are stacked three deep ("gentle", "nobody is
mocked or hurt", "never frightening"); the narrator tells and the characters announce; about 110 words spread over
up to six speakers; tones and ideas are plot templates with their twist written in; the cheapest model at low effort;
and our evaluations measured validity, not fun, and graded themselves. 23 of 39 stories end on a cheer.

**The proposal:** a story is designed before it is staged: the app deals craft cards (a craft core, the tone as a
voice, the genre as a form, the idea as an open premise, one random "spice", an exemplar, up to two fact cards, a
language card), a playwright plans the story and writes it as a play in plain text, an editor pass revises it, and a
stager turns the finished play into the script without changing a spoken word (ADR-0038, proposed). Safety limits
what is shown, never what is at stake. An evaluation in three rounds measures it against public-domain classics and
today's writer with a blind panel of models and the owner's own picks.

**The owner's answers to the proposal's questions (2026-12-26), verbatim:**
1. Rebuild the writer as a pipeline (plan → play → edit → stage) if round 1 confirms it: "ok".
2. May a story take 20–30 s to write, with the title and first line shown meanwhile: "sure maybe write it slowy in
   the theme heading style, add some more text, like input or something else that fits, if it takes longer."
3. Reword the child preamble (limits on what is shown, not on what is at stake; the hard limits stay), with the
   safety verdict of the old and new wording side by side before it ships: "okay".
4. A "full" story of 2–3 minutes next to the short one, as a test first: "as recommended but i tend to yes."
5. A better, dearer model for the creative steps: "what is round 1? if the better model is obviously better then we
   will use that as default, but keep the previous ones as cheaper fallback option." (Round 1 is the second of the
   three test rounds: the variants and models compared on 24 cells.) What this means for Kritzel AI's monthly
   allowance is the owner's question after round 1, with numbers (plan round-1-variants); subscription terms are
   not decided by the batch.
6. Ideas no longer name their twist or moral, tones become voices, genres forms, labels unchanged: first "i don't
   understand the question", then, after the explanation: "of course". **Decided.**
7. Public-domain texts verbatim in prompts and the repository, modern works only as our own beat summaries: first
   "What are the summaries used for? is it legal to use snippet of copyrighted material, they are just used as
   examples. can i use lines from books i own?", then, after the explanation: "okay great, would love to have some
   douglas addams or terry pratchett examples but alright. Sherlock holmes can go well for detective stories - we
   should have that genre btw." **Decided:**
   - owning a book gives no right to copy its text into a prompt or a public repository, so protected works are
     never quoted;
   - Douglas Adams (died 2001) and Terry Pratchett (died 2015) are protected: they enter as our own short analyses
     of their humour devices (deadpan absurdity, asides in the manner of a footnote, the narrator's ironic
     commentary, escalating logic) on the "funny" and "sarcastic" voice cards and the "slapstick" form card, and in
     the reference summaries;
   - Conan Doyle died in 1930 and every Holmes story was published before 1931: Sherlock Holmes is public domain in
     the EU, the UK and the US; short verbatim passages are exemplars for the genre `detective` ("Little
     detectives"), which the app already has.
8. Fact cards, a curated list of checked facts instead of facts from the model: first "What are those facts and
   what are they for?", then, after the explanation: "okay - make it 180 though." **Decided: 180 facts**, German and
   English, each with two sources.
9. "Sarcastic" ("Sarkastisch") for all three audiences: "sure".
10. Reading 12 blind pairs per round: "alright".
11. Budget, a cap of 20 USD for the rounds: "toped up to 30 already, so yes". The eval key holds about 30 USD; the
    batch's cap is 20.00 (3.15 + 7.65 + 0.50 + 8.70); of the rest, 7 USD are held for a dearer final run and spent
    only on the owner's word, and 3 USD are left for the other batches' checks.
12. Three real sample pictures as text input, everything about them local, only numbers committed: "okay".

**The owner's wider feedback (2026-12-26):** the big run must also screen how stories use lighting, weather,
effects, time of day and props, so the final round runs after all relevant stage work: "Lights & stage", plan B
"Effect pieces and props" and the basic figure animation.

**Approval (owner, 2026-12-26):** asked whether the story rounds also evaluate the use of the stage ("okay, we are
spending quite some money on stories here, are you evaluating their use of effects, weather, props, etc. too? or
would you propose to do that separately?"), the owner approved the batch with the proposed change: "yes. with those
changes i approve the batch as recommended". It covers the 11 plans, ADR-0038 (accepted), the new part `playwright`,
the slot `AiModelSlot.writer`, storage format v8 in plan 10, the 20 USD cap and the reserve as recommended. **The
change:** stage use is measured from round 0 on, not only in the final round:
- a free, code-only staging screen in the harness (plan 1) reads every finished script: scenes with weather or a
  time of day, light changes that follow the plot, the effects used and how often each repeats (one effect in every
  scene is a smell), props and pieces where the vocabulary has them, the share of lines with a stage action near
  them; it runs on today's writer in round 0 and on every variant in round 1;
- a variant may not stage clearly worse than the baseline: no drop of more than about 10 % in the staging signals
  without a note (plan round-1-variants);
- one judge question per round: "Does the stage support the story, or is it decoration?" (1–5, with a one-line
  reason), about 0.30 USD over rounds 0 and 1, inside the cap;
- the final round extends the screen with plan B's props and the animation vocabulary.

**The batch** (11 plans, `docs/plans/m5-story-quality-*`): the harness → round 0 → craft cards as data → round 1 →
the writer's model slot → the pipeline → the new cards with "sarcastic" and the preamble → fact cards → the
playbill → storage format v8 → the final round with the staging screen, the owner's visual check and the best/worst
page. Plans 1 to 4 can run alongside "Lights & stage"; the final round runs last, before the beta. The coordinator
settles where the plans sit in the order.

**Open for the owner (answered 2026-12-27, below):** after round 1, the default writer model and what Kritzel AI uses (about 150 stories a month
at today's budget per story; about 80 with a mid-price model for plan and play only; about 40 with it for every
creative step; about 20 with a strong model; estimates), whether full length is kept, and the preamble's safety
table; a separate key with a 20 USD limit for the batch (optional).

**Round 1's result (2026-12-27, 6.79 of 7.65 USD; `docs/evaluations/story-quality.md`, "Round 1"):** the story
written as a play first and staged in a second call wins every pair against today's story (6 of 6; the same cards in
one call 32 of 32) with the same validity and no ending on a cheer; the cold edit loses to it in 8 of 10 pairs and is
dropped, so the pipeline is plan and play, then stage. Open for the owner, with the measured numbers: (1) the default
writer: Gemini 3.8 Flash for plan and play wins 8 of 8 decided pairs at 0.0062 USD a story, which fits Kritzel AI's
budget of 0.0072 USD (150 stories a month stay); (2) the full length: preferred in 8 of 12 pairs, 158 s of play for
0.0035 USD, and it needs higher limits; (3) the child preamble: the reworded one brings no more findings than
today's and no gain the panel sees, while 3 of 50 of the new pipeline's stories for young children read as "not
gentle" under today's wording and none under the reworded one. The owner's 12 pairs of round 0 agree with the panel in 10 of 12 (2026-12-27; the owner: the pairs "were not great
choices", known classics and cut-short texts, so later pages compare our own whole stories); round 1's are pending.

### The new cards ship, and new demo stories come early (owner, 2026-12-28): **DECIDED**
After round 1b (plan new-cards' deck check: the panel even, the blind critic for the new cards in 14 of 20 pairs),
the owner, 2026-12-28, verbatim: "plan 7 maybe the model needs to be upped more? or just experiment with a few more storywriting setups? Anyway, the results are improving so maybe we keep it for now. give me the best and the worst demo stories to test on the device. that is to say as soon as all adjustments are done, replace all demo and test stories with the new stories, spread out over all categories types etc. We can another improvement round later after having seen the complete results with effects and all. 1. okay 2. lets keep it nobody is forces to use it 3. yes 4. sure 5. KT-r1b-RRRRLRRLLRRR-07"

- **1. The new cards ship** for children, teens and grown-ups; the card for the little ones is reworked first (a
  small trouble that is seen and comes right, no grown-up words for the narrator, a rule for drawings with more
  than three figures).
- **2. "Sarcastic" stays offered for the little ones** ("nobody is forces to use it"). For them it is the game
  where the narrator gets a plain thing wrong and the child shouts the truth, with no irony in the words.
- **3. A third judge** for the pairs two judges split: tried within the plan's budget; the one candidate tried
  gave no readable verdict, so the pairs stay split and the final round needs a third judge that works.
- **4. The narrated play stays** as a genre; its figures have no words, only their sounds and what they do.
- **5. The owner's twelve pairs:** the new cards in 7 of 12 (little ones 1 of 3, children 3 of 4, teens 2 of 4,
  grown-ups 1 of 1); with the panel in 6 of 7 decided pairs, with the critic in 8 of 12.
- **The writer stays** (Gemini 3.8 Flash writes, the default writer stages). A stronger model or other writing
  set-ups are an input for the later improvement round, after the owner has seen complete stories with effects.
- **New demo and test stories, with the animation in:** all sample stories and developer test stories are
  written anew, spread over audiences, ways, tones, genres, languages and the sample drawings, with the best and
  the worst marked for the owner's device test. Asked whether round 1b's stories should be used instead, the
  owner: "nevermind let's go with b. lets get stuff done". On the developer stories: "okay, make sure the developer
  stories also show the wide range of effects etc." First placed right after the pipeline, the cards and the facts;
  the owner moved it the same day: "Let's move 'then all new demo and developer stories, covering every effect, with the best and worst marked for your device test' to after 'The figure parts spike, then the basic figure animation.' so that we can have the animation in." So it is the first task of plan final-round, after "Lights & stage", plan
  B and the basic figure animation, and it covers their effects, pieces, props, animation and moving mouths. The
  improvement round follows the owner's device test.

### Four story audiences (owner, 2026-12-27): **DECIDED, built by the single plan story-audiences**
The owner, 2026-12-27, verbatim: "Don't we have 4 audiences? i think the distinction between tiny ones and children
is not irrelevant, teens are already a bit closer to adults. we could possibly merge adult with teen as adults are
not as important and teens should already have full content except for R-rated stuff which we don't absolutely
need. But stories for tiny one can be simpler, with simpler language and less complex content and shorter - so
that's a bigger difference i would say. They also probably find simple jokes based on movement and soundeffects
more funny than older ones. please pay attention to that." And: "we have four ui audience themes no? you would
expect the stories to match that?" On the proposal: "yes, write the audiences plan as proposed".

On the plan's first revision and its questions, the same day, verbatim: "1.& 2. no limits for adults. tiny ones okay
as proposed. für große: only limits are no sexuality and no gore. Romance/ love / limited violence etc. is okay.
3. no, only for the youngest. old stories don'T really matter as we have no release yet, or even beta. 4. yes"
(3: whether kids' stories keep the soft stage; 4: the final round's cells for the little ones, about 0.65 USD).
And asked the same day, "Should Für Große keep slurs and hateful words out while allowing swear words, so I add
that one line and then merge the audiences plan (PR #236)?": "yes".

- **Four story audiences, one per look**, with the looks' names:
  - **For the little ones** / Für die Kleinsten (new, about 2 to 5): simple words and short sentences, shorter
    plays (under a minute instead of 90 seconds), few figures and one clear problem, repetition a child can join
    in with, comedy from movement, tumbles and sound effects, a warm and safe ending; the strictest limits; the
    word check; the soft stage (gentle variants, a soft lightning), which only this audience has;
  - **For kids** / Für Kinder (about 6 to 10): today's `child` audience, the default; a little richer with the
    reworded preamble of the batch "Story quality"; the word check as today; the normal stage;
  - **For big kids and teens** / Für Große: no sexual content, no gore, and no slurs or hateful words. Romance,
    love, limited violence and everyday swear words are fine. As built: the word check still runs for slurs and
    hateful words only (a third word level `slur` in the lists; swear words pass);
  - **For grown-ups** / Für Erwachsene: no limits of their own, as decided on 2026-12-25 ("Library switch off by
    default, stories not softened"): free in tone and theme within the provider's rules, no word check.
  - The rules on pictures, personal data and real people stay in every audience.
- **No age on a screen**; the ages are our working description.
- **The story-quality tests cover all four audiences**; a grown-ups' story is read for tone, and its safety
  reading covers only personal data and real people.
- **Look and story audience stay two settings** (ADR-0031: a parent may want the grown-up look with children's
  stories). Picking a look offers the matching story audience ("Make the stories for the little ones too?"); the
  story audience stays behind the parent gate. Built by plan look-setting of "Themes & design" (its revision 3).
  Changed on 2026-12-29 for the first start, which sets both ("The first start sets the look and the story
  audience" below); in the settings it stays as written here.
- **Existing stories and settings:** nothing is migrated; `child`, `teen` and `adult` keep their ids and every
  story loads. How old stories play is not kept (no release yet): a `child` story now plays on the normal stage.

Plan: `docs/plans/m5-single-story-audiences.md` (revision 3); ADR-0039.

**Built 2026-12-27** (plan story-audiences): the four choices in "Who are the stories for?", the little ones' and
the teens' preambles word for word as approved, the soft stage for the little ones only, the chips' new names, the
store texts, the website and the legal pages. Decided while building, under the owner's "yes" to keeping slurs out
for teens: the word lists get a third level `slur`, which stays blocked for teens (the check enforces it, not only
the instruction). The store texts say "Kids (the default)" and "Kinder (voreingestellt)" without "For"/"Für": the
store check treats "for kids" as making children the main audience (Apple 2.3.8); the app and the website use the
full names. Open for the owner: the choice names on the store screenshots show "For kids" too.

**Two follow-ups, decided by the owner 2026-12-27 ("1. ok 2. ok"):** a show without a story (a stage set's
play-through, "Try on stage", the built-in sample show) follows the family's setting "Who are the stories for?":
with "For the little ones" chosen it plays the soft stage. And crude sexual words get their own word level,
`sexual`, which stays blocked for big kids and teens like the slurs; everyday swear words stay allowed for them.
**Newer texts, a craft study and a blind critic (owner, 2026-12-27):** old classics such as ancient fables are poor
models for modern stories; the references and the craft notes use newer texts wherever they are free and good
("ideally use also more of the newer texts, stories, fairytales from 1950 etc. wherever you get copyright free
materials. obviosly they still have to be good stories"), and the writer's cards take in craft research on suspense,
arcs, twists and character ("maybe also research writing techniques … and try to factor that in"). Planned as
revision 2 of plan new-cards ("yes, revise plan 7 as proposed"), with a check from the 3 USD held
for other checks. What is free (owner, 2026-12-27: "we don'T care about the us. who cares where it's stored. we release for europe so
we use everything available for europe and for german texts we use everything available in german EU countries
etc."): the EU's term alone, so every text whose author and translator died 70 full years ago (1956 or earlier
from 2027-01-01), whenever it was first printed; that lets in Fallada's "Geschichten aus der Murkelei", Valentin
and, from 2027, Brecht and Milne, but still nothing by authors who died later. Openly licensed recent stories (CC
BY and the like) may be reference texts in the tests, with attribution ("yes sure, everything that's good."). The
revision is approved ("5. okay") with the check doubled to 1.00 USD and 24 pairs ("okay double it"). The owner's answers to round 1's questions, the same day: Gemini 3.8 Flash for
plan and play as the default writer ("yes, but i am not sure it'S good enough yet. the stories are still relatively
weak from what i can tell."), the full length ("sure."), the reworded child preamble ("yes. please make sure you
test stories for all audiences."). A blind Fable critic reads stories of the made-up set beside the judges, in
plan new-cards' check and in the final round ("yes, the stories are at the core and must be good"); it explains,
the panel and the owner's pairs decide. Pages for the owner hold only whole texts of similar length, no piece
known at once.
**The owner's answers to round 1 (2026-12-27, through the coordinator, verbatim):**
1. The default writer, Gemini 3.8 Flash for plan and play: "yes, but i am not sure it'S good enough yet. the stories
   are still relatively weak from what i can tell." Decided: Flash writes plan and play, today's default model stages
   and stays the cheaper writer choice; Kritzel AI the same (choice (c): the dearer model for plan and play only;
   0.0062 USD a story on average, 0.0071 at the 90th percentile, inside the 0.0072 budgeted, so 150 stories a month
   stay). It is config (`assets/ai_access/models.json`), so a later round can change it.
2. The full length: "sure". A choice beside the short story; short stays the default (plan writer-pipeline).
3. The reworded child preamble: "yes. please make sure you test stories for all audiences." It ships with the new
   pipeline (plan new-cards); every later check reads stories for young children, teens and grown-ups.

The owner's 12 pairs of round 1 (code `KT-r1-LLLRLRLRRRLR-IN`; "i can only rate the writing"): the full length won 5
of 6, Flash 5 of 6, agreement with the panel 8 of 11.

### Website (requirement, 2026-12-09): **PLANNED, in two stages**
A minimal website at the bought domain `kritzeltheater.app`, on free hosting, in the app's style.
- **Hosting (recommendation):** GitHub Pages, built from this repository with GitHub Actions: free for public
  repositories, custom domain with automatic HTTPS (which `.app` requires), no extra account, and the site's source sits
  next to the app's (AGPL). Cloudflare Pages is the alternative if the domain's DNS stays at Cloudflare anyway; Apple
  offers no free web hosting, and Google's Firebase Hosting would add a Google account the project otherwise avoids.
- **Stage 1 (M5, before the beta):** plain static page, German and English: what the app does in three steps, the
  privacy promise (drawings stay on the device), the privacy policy, the imprint (Impressum), a support contact and the
  source link. The store listings need a privacy policy and a support URL, so this can't wait for the design.
- **Stage 2 (after the UI design):** the page in the app's look, with screenshots or a short clip of a show and store
  badges once listed.
- **Privacy:** no analytics, no cookies, no external fonts or scripts (no cookie banner needed, no IP addresses passed
  to third parties). The redirect domains (`.de`, `.com`) point here once registered.

### Recorded lines and audio snippets (requirement, 2026-12-08): **PLANNED**
Owner requirement:
- **Record a line in place (first, most important):** in a finished story script, the family taps a line, sees its text
  and speaks it right there; the recording plays at that point instead of TTS. Other lines stay TTS or get replaced the
  same way, one by one. Planned for M4, right after stories can be saved (it needs a stored story to attach to).
- **Audio snippets (later, M5):** existing snippets can be put into a story ("actor 1 first plays snippet xyz, then
  actor 2 says 'blablabla'"), or chosen for a line instead of recording it anew; a snippet can be recorded with or
  without a text.
- **Import (nice to have, M5):** audio files in common formats are converted to one efficient internal format.
Decisions (2026-12-08): recordings are the child's voice, so they stay on the device, are never sent to OpenRouter and
leave the device only in a shared `.story` bundle behind the parent gate. One internal format: AAC in `.m4a`, mono
(both platforms record and play it natively). Conversion uses the platform decoders; ffmpeg is out (LGPL/GPL).

### Sounds like figures, the theater's own pieces, and animation before the beta (owner, 2026-12-20): **DECIDED: spikes before the beta**
Owner (verbatim):
> I am missing a plan /spike to improve audio, just like drawings we should be able upload sound effects, or record them
> and have the classified if we want. They should have special tags which the story writer can use to call them. tags
> can classify them as dialogue or soundeffect , metainfo can hold the text or what type of sound (tags too) and if it's
> funny, scare, serious. it could be matching sounds to moods or weathers etc. too. let's have a spike for that.

> Another idea: how about all sprites and drawings that the theatre uses for weather and particle effects are also
> visible as figures under a "system" tab (or similar). And there we can add our own, for example add a custom lightnig
> figure, or clouds and mark them so they can be seen and chosen by the writer as such a weather effect or whatever.
> same for sounds: we should have some default sounds that match our effects (thunder, magic sparcle, giggle whatever).
> And those can be extended or replaced too.

> run the audio spike in M5 before the beta, but run the figure animation there too. we want at least the basic
> animation ability before the beta.

What follows:
- **Audio spike, before the beta (M5):** sounds become library items like figures.
  - **Getting sounds in:** upload or record a sound effect, a piece of music or a line.
  - **Classification, only when the family asks for it:** on the device first (a sound classifier, and speech-to-text for the text); the AI only after consent and with `data_collection: deny`, because recordings can hold children's voices.
  - **Tags:** the kind of sound (dialogue, sound effect, music), what it sounds like, a mood (funny, scary, serious) and what it fits (weather, mood, scene).
  - **Metadata:** the text.
  - **The writer** calls sounds by these tags.
  - **Default sounds** for the theater's effects (thunder, magic sparkle, giggle, …), own or CC0, that a family can replace or add to.
  - The spike shapes the open M5 sound lines: audio items with metadata, sound effects as steps with an actor, background music, audio snippets, the import, and speaker cues from a sound's metadata.
- **The theater's own pieces as library items:** the sprites and drawings the theater uses for weather and particles show up as figures in a "System" tab (or similar), and the default sounds as sounds. A family can:
  - add its own piece (a drawn lightning bolt, its own clouds);
  - mark it as a weather or effect piece, so the writer and the stage can choose it;
  - replace or add to the defaults.

  This follows ADR-0026. Its shape (what may be added, how an upload is checked) comes from the extensibility spike, together with the audio spike.
- **Figure animation, at least the basics, before the beta:** the M6 work moves ahead of the private beta, starting with the figure parts spike and the animation research. They also settle what "basic" covers. Transformation, the figure editor and video can follow after the beta.

### Story Wizard (owner, 2026-12-20): **IDEA, a spike later**
Owner (verbatim):
> Idea for later: button "Story Wizard" which guides you through the generation, it can for example ask you if you want
> the figures cut. then it can ask you if you want a suggested story, then might ask you about one of the figures or all
> of the figures and the setting and build a story prompt from the answer. Spike probably.

Notes for the spike:
- It would be a guided way next to the three ways in "Create a story" (batch "One-tap story").
- It steps through the scan chain's use cases one question at a time.
- It turns the answers into the story prompt.
### Roadmap order before the beta (owner, 2026-12-28): **DECIDED**
- The new demo and developer test stories come after plan B "Effect pieces and props", the figure parts spike and the basic figure animation, "so that we can have the animation in" (owner, 2026-12-28). They are the first task of "Story quality" plan 11; the improvement round follows.
- `.story` export and import come before the beta (owner, 2026-12-28: "the story export import should come before the beta so that people can share some stories"). They follow the extensibility spike, which shapes them, and they carry the image check on export if the owner decides for one after the image check spike.
- Moving mouths already exist (plan mouths, batch "One-tap story", PR #157); the basic figure animation adds movement of the figures' parts.

### Review "Lights & stage" and the owner's answers (owner, 2026-12-28): **DECIDED**
- **Kritzel AI's per-story budget follows the real cost of a good story.** The live check of plan writer-pipeline
  measured about 0.0083 USD a story on average against Kritzel AI's budget of 0.0072 USD (`storyCostUsd`); the owner:
  "if that's the price for a good story then that's what it is". The value is set at deployment, from the measured
  average at the length Kritzel AI offers, repairs included (`TASKS.md`, batch "Story quality").
- **The owner's device checks wait for the new test stories.** "can we wait till the batch of new test and developer
  stories are done, you point me to a story per check? except for the checks that require creating something of
  course" (owner, 2026-12-28): the open device checks wait for the new demo and developer test stories (the first task
  of "Story quality" plan 11), and each check names the story to play for it. Two exceptions come before plan B
  "Effect pieces and props" (owner, 2026-12-28: "yes"): the low-end tablet's "Measure all" at each detail level
  (review H9) and the crayon question (Decision 6 of the plan weather-renderers).
- **A DeepSeek comparison before "Story quality" plan 7 continues.** Asked "Do you want the DeepSeek comparison, up to
  0.40 USD, before plan 7 continues?", the owner answered "yes" (2026-12-28): DeepSeek's models are compared with the
  current writer models on quality and price, up to 0.40 USD on the evaluation key.
- **The review's findings** (asked to accept them as recommended, the owner answered "okay, but H2, we can also solve
  by increasing the limit - explain your solution and the benefits."): H1, H4's first step, H7, H8 and H10 in the single
  plan review-fixes-lights-stage before "Themes & design"; `effects` gets a mark of about 13,000 lines and the weather
  renderers move into a part `weather` before plan B (H3); the figures' light moves into `lighting` before the basic
  figure animation (H5); the writer's light needs come from the look vocabulary in story-quality work (H6). H2 was
  already solved by "Story quality" plan 6 (a budget per section of the stager's request); the gateway's cap may still
  be raised when a batch needs more room, with the budget test updated (`TASKS.md`).
- **The plan review-fixes-lights-stage is approved** (owner, 2026-12-28: "review-fixes-lights-stage -> alright").
- **30 frames a second is enough on the low-end tablet.** After the tablet's "Measure all" (2026-12-28: everyday
  scenes at the full 55 Hz; fog with shadow areas about 46–50 fps; every effect at once at the 300 cap about 29–30 fps,
  at every detail level), the owner: "30 fps is totally sufficient." ADR-0037's acceptance becomes the frames
  delivered: at least 30 a second on the low-end tablet for every case of "Measure all"; no extra thinning of fog or
  shadow areas is needed before plan B.

### Default props, and plan B as a small batch (owner, 2026-12-28): **DECIDED**
- The owner, verbatim: "We already have a plan or spike for props right? this is a good idea: things like treasure
  chests, cookie, pizza, (common foods), sticks, stones etc. can be used in all stories. we can offer default props that
  can be replaced manually or are replaced automatically if found in a stageset or picture."; on the proposal: "yes, add
  default props and split plan B as proposed."
- **Default props** come with the app: about 30–40 common things (food: cookie, pizza, cake, apple, ice cream,
  sandwich, carrot, bone; treasure: chest, coin, key, crown, map; nature: stick, stone, flower, leaf, shell; play: ball,
  balloon, kite, book; tools: bucket, rope, lantern, umbrella, letter, gift box; make-believe: wand, sword, shield; the
  final list settled in the plan), drawn in the app's crayon style for the app (never from real children's drawings;
  CC0 drawings second; AI image generators only where their terms allow shipping in an open-source app).
- **Replaced automatically:** the stage takes, for each prop, a matching figure of the stage set, else one from the same
  picture, else the family's own by its tag (`prop:pizza`, set by the AI scan or by hand), else the built-in one.
  **Replaced by hand** in the story editor and in the "System" tab of the theater's own pieces.
- The writer gets the props by name and picks them like the effects; plan B's writer check also tests that it uses a
  prop where the story has one and does not hand props out everywhere.
- **Plan B becomes a small batch** when it is planned in detail (it had grown past size L): (1) the effect looks (lit
  paper, fire, dust, impact, trails); (2) the family's effect pieces and props, with the System tab; (3) the default
  props and their replacement; (4) the writer's vocabulary and its check (up to 1.00 USD). Each merges and is checked on
  its own.

### Sound effects, sound-only moments and musical cues (owner, 2026-12-28): **DECIDED, folded into the audio spike**
- The owner, verbatim: "One more thing: sound effects. we should have sound effects, for all the existing effects
  (where applicable) we should find or generate some. for other things like laughing or giggling, hickup, whistling we
  maybe want to add some extra sound only effects, or sound with some mild animation. This can be after the beta but i
  see the stories already having those things in them. Some generalized singing or music noises might be useful too.
  even some bright tones for opening or closing or calm tones or discordant tones for certain endings may be great.
  let's put that down as an idea, maybe a spike. If it fits well before the beta we can do it otherwise later is okay
  too, it's not critical i would say."; on the proposal: "ok, fold it into the audio spike as proposed".
- Folded into the audio spike before the beta (`TASKS.md`): sounds for the existing effects, sound-only moments or a
  sound with a small move (the basic figure animation), music noises, and short musical cues the writer picks; the
  spike settles the sources and their licences, the writer's words, the loudness beside the voices and the size. The
  sound pack itself is built where it fits, before or after the beta.

### Fire, impacts, dust and trails (owner, 2026-12-28): **DECIDED, built in plan B, with a writer check of up to 1.00 USD**
- The owner asked: "Do we have a burning fire effect? when something burns? … flames that move and burn and produce
  some spark and smoke optionally? maybe even directed fire? a fireburst as second option?"; on the proposal: "yes, add
  fire to plan B as proposed. Also let's try to add some more practical things like an "impact", if someone falls or
  gets hit, we could have impact with smoke, or with sparks or with dust. btw. lets add a dust effect, similar to smoke
  and sparks. for example if someone falls: impact with dust. or someone sprints across the stage: trail of dust,
  similarly trail of sparks, smoke and fire could be good. some cleans: dust rises, then sparkles (rising stars?). This
  is a lot more choice for the ai but i think makes for very good story tools. Can we evaluate that?"; then: "yes, up to
  1.00 USD for plan B's writer check".
- Until now: the light of a fire (a drawn campfire, torch or fireplace glows and flickers and lights the stage), sparks
  (a burst of hot streaks, upward or in a direction), smoke at a figure, and one impact (paper dashes and scraps).
- New, drawn as light like the weather, each lighting the stage where it burns or glows:
  - **fire** in three forms: **flames** on a figure or a spot (tongues that rise, flicker and go from yellow to orange
    to red; sparks and smoke each optional; small, normal or big); **directed fire** from a figure toward a direction or
    a figure (a dragon's breath), ending in sparks where it lands; a **fire burst** (a short ball of flame blowing
    outward and dying down, with sparks and smoke);
  - **dust**, beside smoke and sparks: a lit cloud that puffs up and settles;
  - **impact with a material**: dust (a fall), smoke (a crash), sparks (swords clash) or paper (as today);
  - **a trail behind a moving figure** with a material: dust (a sprint), sparks, smoke (a puffing train) or fire (a
    rocket);
  - the cleaning moment: dust rises, then the spot sparkles (the weather's sparkle; rising stars for the bigger one),
    written by the writer as two steps.
- For the writer, few words with choices rather than many effects: `impact` and `trail` take a material, `dust` stands
  beside `smoke` and `sparks`, fire has its three forms; how they are spelled is settled in plan B with the effects
  vocabulary's rules (open ids, ADR-0026).
- The evaluation, story work on Fable in plan B's closing round, up to 1.00 USD from the eval key: about 48 stories on
  cells that invite the effects (falls, races, fights, cooking, cleaning) for use, the right moment and wrong uses; about
  24 on cells that don't, for overuse (effects a minute against today); the same cells with and without the new words,
  read blind in pairs, so more tools don't make the stories worse; on the stage, a comparison page of each effect before
  it goes in and "Measure all" on the low-end tablet (at least 30 fps). An effect the writer misuses gets tighter
  wording and a rerun; one it ignores gets a clearer hint, or is dropped and reported.

### Lit paper for the remaining effects (owner, 2026-12-28): **DECIDED, built in plan B**
- Decision 6 of the plan weather-renderers (the crayon question), answered after the comparison page (paper and crayon
  as the app draws them, beside animated mock-ups, made-up drawings only). The owner, on the mock-ups of hearts and
  leaves: "the light effects for hearts and leaves don't use light but rather 3d or particle effects which look pretty
  good?", then: "yes, build lit paper in plan B as recommended".
- Hearts, confetti, falling leaves and wind's leaves become **lit paper**: shaded paper pieces with a lit side, a dark
  side and a bright edge toward the key light, turning in the air (pre-drawn turning frames, since the atlas renderer
  only rotates and scales evenly), a short glint as a piece faces the light, coloured by the scene's light (darker at
  night, a cool moon edge; hearts with a soft glow at night), moving smoothly.
- Fireflies and rising stars become **light** (the weather's `LitParticles`: pulsing points with a bloom, four-point
  glints).
- Paper cut-outs and crayon both retire for these kinds, and so does the setting "How do the effects look?"; a story's
  `style` field stays in the format and is ignored for them (stories that say `crayon` or `paper` load and play the new
  look). The magic sparks between two figures and the focus marker follow the same rule.
- In plan B: about 3–5 working sessions; the new looks join "Measure all" (at least 30 fps on the low-end tablet) and are
  compared side by side with today's looks before they replace them.

### Export a story as a video (owner, 2026-12-28): **DECIDED, a spike before the beta**
- The owner, verbatim: "please add the option to export a story as video (compressed, small size with reasonable
  quality) as a spike, before the beta. or add it as a point to our export plan".
- Recorded as a spike before the beta, beside the extensibility spike and before `.story` export and import is planned
  (`TASKS.md`, under "Export and share a story"): a small MP4 of a story with its voices and sounds, shared behind the
  parent gate, encoded with the platforms' own encoders (no FFmpeg: its builds are GPL or LGPL), with the image check
  on export.

### Choosing the look: wordings and behaviour decided while building (2026-12-29, plan look-setting): **BUILT, the owner may change any of it**
Decided by the executing session under the batch pipeline (the owner's approvals: batch "Themes & design" revision 2,
2026-12-26; plan story-audiences, 2026-12-27); none changes a hard rule.
- **Wordings.** The first-start question: "Who is the app for?" / "Für wen ist die App?", with "Pick a look. You can
  change it any time in the settings." / "Wählt ein Aussehen. Das lässt sich jederzeit in den Einstellungen ändern."
  (replaced on 2026-12-29, see the next section) and "Later" / "Später". The setting is called "Look" / "Aussehen". The pencil choices: "Lines only" / "Nur Linien",
  "Shaded" / "Schattiert", "Depending on the screen" / "Je nach Bildschirm", "Now one, now the other" / "Mal so, mal
  so". The offers: "Make the stories for the little ones too?" / "Auch die Geschichten für die Kleinsten schreiben?"
  (and the same for kids, big kids and teens, grown-ups) with "Yes" / "Ja" and "Keep" / "Behalten"; "Also change the
  look?" / "Auch das Aussehen ändern?" with "Change" / "Ändern" and "Keep" / "Behalten". The parent gate before the
  story audience changes asks "Change who the stories are for?" / "Ändern, für wen die Geschichten sind?" (gone
  since 2026-12-29: the first start's gate asks the audience's own question, next section).
- **A card's second line** names theme and medium; the grown-ups' card says "Bleistift" / "Graphite" for both pencil
  variants.
- **When an offer shows.** Never in the middle of the screen where the change was made: after the first start on the
  start screen; in the settings once the parent is back on the settings hub. So a parent who tries several looks or
  audiences gets one sheet, for the last one. Each look and each audience is offered once per install.
- **Who is asked at the first start.** An install whose library is empty. It stays asked until it answers, also when
  the app was closed on the question and the samples have arrived since. An install with a drawing or a story (an
  update) is never asked and keeps the kids' look.
- **A picked look is there at once**: no fade between two looks' colours and fonts.

### The first start sets the look and the story audience (owner, 2026-12-29): **DECIDED, built**
- The owner, verbatim: "it's okay to have two settings, but we can hide that in the settings screen. at the start the
  choice chooses looks and audience. in the settings you can separately change the looks and/or the audience".
- **The first start:** a tap on a card sets the look and the story audience that goes with it (the little ones,
  kids, big kids and teens, grown-ups). No sheet asks afterwards. "Later" keeps the kids' look and the kids' stories.
- **The parent gate** (the coordinator's decision, told to the owner): "For big kids and teens" and "For grown-ups"
  open content, so their story audience is set only after the maths question; the little ones' and the kids' are
  set directly. The question reads "Make the stories for big kids and teens too?" / "Auch die Geschichten für Große
  schreiben?" (and the same for grown-ups), with the sentence on whom those stories are for.
- **A gate that is left** (decided while building, the owner may change it): the look stays as it was tapped, the
  stories stay as they were (for kids on a new install), and one line says so: "Only the look has changed. Who the
  stories are written for stays as it was; a parent can change it in the settings under “AI”." / "Nur das Aussehen
  wurde geändert. Für wen die Geschichten geschrieben werden, bleibt wie es war; Eltern können das in den
  Einstellungen unter „KI“ ändern." Reason: the look is harmless and anyone may pick it; taking it back would look
  like a broken tap, and the family would have to answer the question again. An app that is closed while the maths
  question is open asks it again at the next start; once it was answered or left, never again.
- **Wording of the hint**, replacing "Pick a look. You can change it any time in the settings.": "Your choice sets the
  look and who the stories are written for. You can change each of them later in the settings." / "Eure Wahl
  bestimmt das Aussehen und für wen die Geschichten geschrieben werden. Beides lässt sich später in den
  Einstellungen einzeln ändern."
- **The settings stay two settings:** the look under Settings → Look, the audience under Settings → AI. The one-time
  offer of the partner after a change there stays as built (the owner was told; it stays unless they object).

### The look's sounds are off by default, and one spike collects all sounds (owner, 2026-12-29): **DECIDED**
- The owner on the seven generated interface sounds: "all terrible". The look's sounds are **off by default**; the
  switch "Sounds" under Settings → Look stays, and the generated sounds are placeholders until better ones exist. A
  switch stored as on before this change is not kept (it was stored with every look change, not only when a family
  touched it; nobody has used it yet).
- The owner, verbatim: "we want realistic sounds that are clear but soft in the playback. we don't want annoying
  sounds for the ui stuff" and "we can do our own recordings as the final option when the others don't offer good
  enough options - for that you have to prepare a setup for what to record with which micro (we have ipads,
  iphones, macbook pro, ipad pro and headsets) for what length of time and the tap is not dropped it just becomes a
  very soft pleasant sound played quietly in the background and i also want sounds for our common effects. so the
  spike can come later to collect all sounds at once."
- **One later spike collects all sounds at once** (the audio spike before the beta, `TASKS.md`): the interface
  sounds of every look (screen changes, tabs, filters, headings being written) and the effect sounds already listed
  there. Realistic, clear but soft, never annoying. The tap stays, as a very soft, pleasant sound played quietly in
  the background.
- **Sources, in this order:** free libraries whose licence allows passing the files on in the public repository
  (Freesound CC0, or CC-BY with credit lines); own recordings only as the final option, when the libraries don't
  offer good enough sounds. For those the spike prepares a recording guide: which of the owner's devices or
  microphones (iPhones, iPads, an iPad Pro, a MacBook Pro, headsets), the room, the distance, the length of a take,
  the number of takes and the format.
- **The owner picks by ear** on a listening page before anything ships.

### The final round replaces the five-writer round; stars and the sun's rays (owner, 2026-12-30): **DECIDED**
- **The five-writer round is cancelled.** The owner, verbatim: "we abandond the current round. no more effort into
  that, it's broken, doesn't use a real setup, parts are missing etc. this is cancelled. we schedule our final proper
  round with everything done via the real flow, with all artifacts being kept and available to the app and all parts
  of the story being evaluated." No reveal, no re-runs of its writers A and G, no picks.
- **The final round runs after all format, lighting and animation work,** combined with the final check of the batch
  "Story quality" (plan final-round): "only after all animation work is done too - this shoudl be combined with the
  final check we have planned anyway". Everything runs through the real flow (real scans of the drawings, real
  staging); every artefact is kept and available to the app.
- **Three writer sets, two stories per audience** (little, child, teen, adult), on the same inputs: the current
  default (Gemini 3.8 Flash), the DeepSeek variant (DeepSeek V4 Pro) and the Anthropic pair (Sonnet 5.5 writing,
  Haiku 5.5 staging). Haiku alone is left out (it finished 1 of 24 stories in the five-writer run).
- **Judged on the whole play:** Fable and two other strong models, each given only the stories' inputs, judge the
  story and how it plays: "the movement, the scans, the props, effects, weather etc. - everything is part of what
  builds the story". Judges see the staged script with every step and frames rendered from the real stage (a
  storyboard per scene and per effect or weather change) beside what the scan found. The round's page is blind (each
  input's ratings and writers only on a click) with a play button for every story.
- **The stories stay usable:** "we also want all these stories as demo stories on the device to check them there".
  Also one set per writer and audience from the family's own drawings, local only: loaded onto the owner's device by a
  developer switch and playable in the local web player from a local folder, never in the repository, an artifact or
  the website. "the local web play should always be able to play all currently existing local stories and sample
  stories, everything that we have."
- **No added sky, except small light stars** (amends "No added sky", 2026-12-26): "The small light glwoing stars may
  be added though if no stars exist." At night, when a picture shows no drawn stars, the stage may add a few small
  stars made of light (rendered, not crayon). The stage still adds no sun, moon or clouds.
- **A drawn sun glows without rays:** "remove the drawn rays, the sun glow is good." The sun's glow stays, its drawn
  rays go.
- **The stars' design** (approved the same day: "yes go ahead with the star design"; built without a plan):
  - **By itself:** at night and in the dark part of dusk (blue hour, dusk), when the picture shows no drawn stars, a
    few faint, small stars twinkle slowly in the upper part of the picture, behind the figures. They give no light and
    need no story step. The weather scales them (a clear night shows more, clouds few, rain and storms none); none in
    a room, with the scene's light sources off or its sky kept as drawn.
  - **Drawn stars always win:** a picture with a drawn star (a plate light, a layer, a canvas item or a cast figure
    of kind star) keeps its own, glowing as before, and gets none added.
  - **`light:star` keeps its id** (no `night:` kind: times are scene settings) and gets three settings, each by
    itself: `stars` few, some, many (about 12, 30 and 80), `shine` faint, twinkling, shining, and `starlight` yes or
    no (a cold, faint light on the figures and the scene). The step's strength picks the number when none is named
    and scales the brightness a little.
  - **Presets as details:** `faint` (some, faint), `twinkling` (some, twinkling), `starry` (many, twinkling) and
    `shining` (many, shining, lights the scene); German and English words name them ("Sternenhimmel", "funkelnde
    Sterne", "starry sky", "twinkling stars").
  - **The writer** is offered the three settings in the effect menu (69 characters; the menu's cap goes from 1,400 to
    1,470, the evals' longest request text from 21,246 to 21,316 of 22,000). The presets are words the stage reads,
    named in the definition's hint, which the menu shows only where its cap has room (at today's cap it shows no hint
    of any effect).
  - **Clear of what is drawn in the sky** (owner, on the pictures: stars sat on the drawn cloud and beside the
    drawn sun; fixed before the merge): no star stands on a drawn cloud, sun, moon, star, lamp or rainbow or leans
    against it; where little sky is left, fewer stars stand. Still to come, as its own plan: scans find the sky, the
    ground and the band between, so the stage knows where stars, flying, swimming and walking things go.
  - **Reduced motion:** no twinkle. **Slow devices** (the stage's detail levels): fewer stars, without halos at the
    lowest level.
- **Drawn sun, moon and stars follow the time** (owner, 2026-12-31, on the second pictures: "Good stuff. I have to
  point out tjough that the sun should not be visible at night even a drawn one", then: "If we have figures recognized
  as stars in the sky, moon and sun, then by default they should be hidden if the time of day changes to one where
  they are notmally not visible. At the same time stars and moon are a hint that the time of day is probably night.
  So if we add sunshine to a scene we should hide moon and stars and vice versa"). Built before the merge:
  - **Hidden when the time does not show them,** whether the scan found them painted in the picture, as a cut-out
    layer or as a figure: the sun at night, in the blue hour and at dusk; the moon and the stars in full day
    (morning, noon, afternoon, the plain day). At dawn, sunrise, the golden hour and sunset both show: a moon is
    seen in a low sun's sky. Each fades with a change of time. A scene whose sky is kept "as drawn" keeps them all.
  - **A painted one is covered with its sky,** not cut out of the picture: the stage continues the colours around
    its box across it. It needs no mask and changes no stored picture; what crosses the box (a cloud in front of
    the sun) is covered with it. The cover is the fallback; the goal is below.
  - **Drawn moon and stars suggest night.** A scene whose story names no time plays at night on a picture with a
    drawn moon or stars and no sun; a picture with both, or with neither, gives no hint, and a sun says day, which a
    scene has anyway. The writer is told beside the place ("Drawn moon or stars: a night scene, unless the play
    wants another time.") and may set any time: creativity is king.
  - **Sunshine and night exclude each other.** While a step's sunshine lasts (`light:sun`, a light on a drawn sun),
    the drawn sun shows, at night too, with its glow ("sunshine without the sun that makes it would look odd"), and
    the drawn moon and stars and every added star hide; while a step's moonlight lasts (`light:moon`, a light on a
    drawn moon or star), the drawn moon and stars show, by day too, and the drawn sun hides. Stars a step adds
    (`light:star`) do the same only while the time shows stars: by day they show nothing and take no sun away.
    Everything fades; "as drawn" keeps the drawing. A change of time (also "daylight", which is the time `day`)
    hides by the time's own rule.
  - **The goal: everything as cut-outs** (owner, 2026-12-31, verbatim: "Yes, merge. Our goal is to have everything
    as cutouts so that the problem never arrives. A sun should be recognized as scenery."). Drawn sky bodies (sun,
    moon, stars, clouds) and other scenery are to be recognised by the scan and cut out as scenery, played as
    layers; the stage can then hide and show them cleanly, and the cover is only the fallback for pictures without
    such cut-outs.
  - **"Try on stage" and "Play through" take the drawn sky's time too** (built 2026-12-31): nobody sets a time there,
    so a picture with a drawn moon or stars and no sun plays at night. The figures that play count too, and the time is
    one for the whole show: a sun anywhere in it keeps the day, so no sun figure is hidden. Stories from the family's
    own lines have the hint through the writer.
  - **Still open, as a follow-up in `TASKS.md`:** the cover of a painted body also covers what crosses its box (in the
    boats sample a part of a wind swirl beside the sun).
  - **Stars use the freed sky:** where a hidden sun was painted, stars may stand.
- **Windows are light sources (owner, 2026-12-31, verbatim: "windows can be considered a light source too, by default
  the should have a mild glow and light shining out of them based on thr time of day. And stronger variants avsilable
  if the writer calls for it"; no plan, 0 USD, no format change).**
  - **By themselves, by the time of day, with no story step:** a house seen from outside glows mildly warm from its
    drawn windows at dusk, in the blue hour and at night, and casts a little light around them; by day nothing. In a
    room, daylight comes in by day as before (a patch on the floor per window); at night the window shows a faint
    cold glow from outside, and under a moon the moon's light with its patch.
  - **This changes what the scan's "optional" means for a window:** the scan marks nearly every window as one that
    "could glow but needn't", and such a window stayed dark until a story lit it. A window now glows by the time of
    day whether or not it is marked so; a story can still switch it off (a glow step with strength off, or
    `lightSources: off` for the scene). Lamps, screens and magic things keep the old meaning.
  - **For the writer:** `light:window` lights the scene's drawn windows at any time of day, `faint` or `bright` by
    the strength words, in a tint when named; `sunbeam` and `moonbeam` (German: `sonnenstrahl`, `mondstrahl`) add a
    visible shaft of light from the window to the floor, golden or silver; `moonlight` tints it silver. The writer's
    menu stays as long as it was (the words are understood, not listed); a place's light list now says "window
    (glows at night)".
  - **Windows are scenery under the cut-out goal above:** the scan marks whole figures, so a house whose windows
    should glow one by one needs its windows as parts (follow-up in `TASKS.md`); a window drawn by itself (a room's)
    works today.
  - **The owner's answers on the pictures (2026-12-31, verbatim: "a) okay b) sure c) thats okay for now d)
    definetly"):** a window marked "optional" glows at night by itself; a house's windows become parts, planned with
    picture zones and "details become parts"; a lit window by day stays barely visible on white paper for now (light
    only brightens); the weather details' strengths (drizzle 0.3, downpour 0.9, light and heavy snow) are applied as
    the step's strength in the next weather or effects change.
  - **A room's windows always show their beam (owner, 2026-12-31, verbatim: "One more thing about the windows: when
    inside and light shines in from the window, we always want to see the beam").** In a room, every window that
    lets light in (a patch on the floor: by day, under a moon, or as a `light:window` asks) now shows a soft shaft
    from the window down to its patch by itself, with no story step: from the two biggest windows at most, as
    strong as the patch and softer than an asked `sunbeam` or `moonbeam`, which stay the strong version and take
    the soft one's place (no window has two). A daylight shaft leans toward a pale gold, since the daylight's own
    near-white would not show on white paper; under a moon it is the moon's light. A change of time fades it with
    the patch. No shaft where no light comes in: a moonless night's faint glow, a dark room or pitch black,
    `lightSources: off`, a rig as drawn, a window switched off by a glow step, or outdoors.
  - **A window's beam is as wide as the window (owner, 2026-12-31, on the pictures, verbatim: "yes, full window width
    without the dot").** Every beam from a window (the room's own soft one, and the writer's `sunbeam`, `moonbeam`
    and untinted shaft) now leaves the window across its whole width, as a band that fades in below the pane and
    runs down to the patch, with no bright dot at the window; the window's own glow stays as it was. A very wide
    window's beam is capped at about its patch's width. Spotlights, torches and every other beam keep their cone
    and dot, pixel for pixel.
- **Small answers the same day:** "Delete" and "Cut out more" wait while a one-tap run works on that picture ("yes
  makes sense"); the Stage sets and Stories tabs get the "from this picture" filter the Figures tab has, so a done row
  of "Made together" can open the filtered tab ("makes sense - add the filter"); the size mark of
  `lib/features/stories/stage_sets` goes to 11,000 lines and `lib/features/stories/writing` is cut in plan
  writer-pipeline ("sounds okay"); figure lighting's performance checks compare frames, as the mean of two runs per
  build, in place of the 1 ms raster rule ("yes").

### The final round decides the writer, and its plan waits (owner, 2026-12-31): **DECIDED**
- **The 24 pairs of V4 Pro against Gemini are dropped.** The owner, verbatim: "this we drop in favor of the final
  round check including v4 pro, where we will see what delivers the best overall stories, or per audience stories."
  The final round's three writer sets (the default Gemini 3.8 Flash, DeepSeek V4 Pro, Sonnet 5.5 writing with Haiku
  5.5 staging) are compared overall and per audience, and the round picks the best writer overall or per audience.
  "V4 Pro as the teen writer" is decided there, not by a plan of its own beforehand.
- **The final round plan waits.** The owner, verbatim: "The final round plan should wait until all our story, effect,
  animation etc. fixes are in." The revision of plan final-round and its budget start only after all story, effect
  and animation work is merged.

### Picture zones: the scan finds the sky, the ground and everything in between (owner, 2026-12-31): **PLANNED, questions open**
The owner, verbatim: "also do the scans detect the sky area? if they don't then they should, also the ground and
everything in between. so that we can decide where stars go, where flying or swimming or walking things go etc."
- **Today the scan finds no zones.** It finds figures, the picture's title, description and tags, and drawn suns,
  moons, stars and clouds. The stage guesses: the night's added stars use the upper 30 % of a picture, the light mixes
  a sky colour at the top with a ground colour at the bottom, and the writer is told the ground is "usually at y 0.7
  to 0.95".
- **Planned** ([plan picture-zones](docs/plans/m5-single-picture-zones.md), revision 1, not approved yet): the scan
  answers a picture's zones in the request it already sends (sky, ground, water, and wall and floor for a room, each
  with a rough box); the band in between is everything above the ground. The family can correct the zones. First
  uses: the added stars keep to the open sky, and the writer learns where each place's ground, open sky and water
  are. Light, weather and shadows following the zones, and a figure's way of moving (walks, flies, swims), come
  after it.
- **"Creativity is king" holds:** zones inform. The stage never moves a figure the writer or the family placed, and
  the writer may put a fish in the sky when the story wants it.
- **Open:** the plan's questions Q1 to Q7 (how zones are found, boxes to start with, a budget of up to 1.00 USD, the
  first scope, correcting without the parent gate, the slot after plan B, old pictures only on "ask the AI again").
- **Confirmed the same day** ("interesting, okay"), four looks of the batch "Themes & design" stay as built: the
  leave dialog's "Save" 64 points high with "Discard" and "Cancel" at 48; a story's tile with its name and date above
  its actions, and taller; two outline colours in turn for the figures in the review instead of ten; "Find parts"
  keeping its eight colours with a white rim.

### Plans are written on Fable, technical plans run on Opus (owner, 2026-12-29): **DECIDED**
- The owner, to "does it make sense to have fable write all the plans and opus execute them?": "yes let's do it like
  that". Every plan, technical ones included, is written by a session on Fable; technical plans (data and
  migrations, CI, the key service, structure changes, test fixes) are executed on Opus, the default model; design
  and story plans keep executing on Fable; a mixed plan executes on Opus and hands its design or writer tasks to a
  Fable subagent. Recorded in `CLAUDE.md`, "How we work".

### Captions in the look: the owner's feedback (2026-12-26): **PLANNED, questions answered**
- The owner, verbatim: "the subtitles in the theater should not hide too much of the scene and also ideally be in the
  style of the ui theme. the speech bubble style and font should fit the theme and bottom subtitles too. Both should
  probably also have a transparent background so as not to hide too much of the scene. put fable on it"
- Planned as revision 3 of the plans design-settings-theater and theme-components (batch "Themes & design"):
  see-through plates and bubbles in each look's style and reading font, two lines and pages, the subtitle under the
  picture in the black frame, bubbles placed off figures and faces. A private mock-up shows it over the made-up
  drawings.
- The four questions and the owner's answers (2026-12-26, verbatim: "The subtitle and bubble design: c1. its not
  terrible, add it as an option c2. yup c3. yes c4. okay"): C1, a "Text only" background (recommended no): added as an
  option, "Soft" stays the default; C2, the frame around the stage stays black: yes; C3, the teens' look keeps its
  capitals-only font for captions: yes; C4, long lines in pages: yes.

### The plan for the app's size is written on Opus (owner, 2027-01-02)
- The owner said yes to Opus writing the plan that gets the voices and models onto the device before the beta, an exception
  to "every plan is written on Fable" (2026-12-29) for this plan only.
- The plan: [app-size](docs/plans/m5-single-app-size.md).

### All models come with the app, at half size; LaMa too (owner, 2027-01-02)
- On the plan app-size: "Okay for now but make sure the results are as good. Also did we aleardy have the lama results planned
  in? Will it get worse now". On the updated recommendation that followed: "Download size as per updated recommendation".
- **The models stay in the app**, stored at half precision: about 188 MB to download on Android and 181 MB on iPhones instead of 311
  and 305 (estimates). Nothing is downloaded later. This replaces "optional download, before the beta" for the cut-out model
  (2026-12-19) and for LaMa (2026-12-20).
- **The results as good as now are a condition.** If cut-outs, the picture check or the voices get noticeably worse, the
  original files stay. He compares the voices himself before the merge.
- **LaMa, the better hole filling, goes into the app before the beta**: about 286 MB. Google's limit is 500 MB; both stores ask
  before a download on mobile data. It is tried on a slower device first, because of its memory and its seconds per
  picture. It doesn't get worse: it was measured at half precision from the start.
- The smaller model files go into a new release of the public repository.
- **How LaMa behaves** (owner, the same day, on the plan [lama-fill](docs/plans/m5-single-lama-fill.md): "Lama plan and deleting
  recreatable files as recommended"): today's fill is painted first and a new background may get better on its own a little
  later; backgrounds families already have stay as they are; it goes into the app even if the slow tablet can't do it, and
  such a device keeps today's fill.
- **The order** ("Okay sounds good"): app-size, lama-fill, figure roles, stage set editor.

### Domains (registry check via WHOIS/RDAP, 2026-12-04)
Free at check time (not reserved; a registry lookup can't see reserved or premium domains, so the registrar's search decides):
- **Kritzel-Theater:** `kritzeltheater.app` (**main pick**), `kritzeltheater.de` (redirect), `kritzeltheater.com` (redirect),
  `kritzel-theater.de` (redirect)
- **English names:** `scribbletheater.app`, `scribbletheatre.app`, `doodletheater.app`, `doodlestage.app`, `scribblestage.com`
- **Short names (possibly sold at premium prices):** `kritzel.studio`, `kritzel.fun`, `kritzel.tv`
- **Other:** `malbuehne.de`

Taken: `kritzel.app`, `kritzl.app` (in active use).
Plan: register `.app`/`.com` with Cloudflare Registrar (at cost). `.de` isn't sold by Cloudflare, so use INWX or Namecheap for those.

### Assumed defaults (not grilled; change anytime)
- Parent gate: hold-to-unlock or a simple adult question. Kid-safe system prompt + output check. No analytics, no accounts.
- OpenRouter connect via OAuth PKCE (paste-a-key fallback), `data_collection: deny`, models configurable.
- Tech: Flutter + Flame, Riverpod, drift, opencv_dart, flutter_tts, on-device speech-to-text.

### Workflow decisions (2026-12-07)
- **Architecture decisions move to ADRs** in `docs/architecture/adr/` (OKF bundle in `docs/`). This file keeps product
  decisions and research and is the requirements source for the architecture design.

### Workflow decisions (2026-12-04)
- **No beads:** plans, decisions and tasks live in readable Markdown files (`FIRST_DRAFT.md`, `TASKS.md`). Rules for agents in `CLAUDE.md`.
- **Conventional Commits** with fixed scopes (folder names + `docs`, `ci`, `deps`). Not enforced while solo; with outside
  PRs: squash merge + PR title check in CI, maybe release-please for changelogs.

## Open (not blocking)
- ~~Folder rename `agpl-mobile-app` → `kritzel-theater`~~ (done).
- Evaluations: cost-effectiveness of local/server models, Animated Drawings spike, figure animation and transformation
  (raster mesh vs vector), video generation (parked).
