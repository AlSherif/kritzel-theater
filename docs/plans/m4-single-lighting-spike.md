---
type: Plan
title: "M4 · Single plan · Lighting spike"
description: "A spike alongside the batch 'Story writing', after its plan 2 (theater-performance): finds the looks and parameters of the owner's lighting ideas of 2026-12-19 the way the effects spike did (Flame and shader prototypes in the theater's effects part and the developer player's lab, paper and crayon, the drawing's colours, mood): glows per light-source kind (star, moon, sun, lamp and other) and the tags the AI scan must add for them (checked on the six real photos within 0.20 USD), the focus on what a line talks about with a hint for its kind, the whole stage darkening around the speaker, directed coloured light, directed particles (magic, impacts, smoke), bad weather dimming the glows and the stage, the night darkening lighter colours more, the small corner moon and sun, thunder and rainbow, and the curtains gone everywhere: a small set of transitions (fading in and out from dark, a few between-scene options, each with a few adjustments) for the writer to choose per story and scene (revision 2, owner 2026-12-19); a scene weather and light look per mood (sunny, cloudy, foggy and how rain, snow, storm and night combine; revision 3, owner 2026-12-19). Result docs/evaluations/lighting.md with the parameters format v4 must hold and the next batch's lines. No format change, nothing wired into the show."
tags: [plan, spike, theater, effects, lighting, glow, shader, ai-scan, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:55:00Z }
contract_version: 3
plan_id: lighting-spike
milestone: M4
batch: "Single plan"
revision: 3
mode: detailed
baseline: e259f3c
---
# M4 · Single plan · Lighting spike

Ticket: none. TASKS.md, M4: "Spike alongside the batch \"Story writing\", after its plan 2 (theater-performance) …
lighting", feeding "Next batch, first … lighting and light sources" and the effects follow-ups. The owner's ideas and
answers of 2026-12-19 (FIRST_DRAFT.md, "Effects, lighting and cut-outs"), among them: "Any marked light sources should
have a light glow by default. moon, sun, and stars have their own specialized glow. stars for example a very tight
focussed glow. the moon brighter and shining a bit wider. the sun very wide and more goldenish"; "when we use the focus
to mark the speaker then the whole screen should darken"; "directed colored light, directed particles for magic,
impacts, smoke whatever. we can add an extra spike for that if necessary especially lighting is very powerful"; "lets
just do dark screen and slow lightening"; and (2026-12-19, revision 2) "Curtains: gone everywhere, feel free to add an
option later, choosing between different fading in and out and between scene options. Ideally, this too should be
decided by the stroywriter. We just offer a couple of different choices with some adjustments - this could be part of
the lighting spike maybe." Mode **detailed**: paid requests with real children's drawings, a shader,
and its parameters become the next format change (v4).

**When and where:** after the batch's plan 2 (theater-performance) is merged, so the theater's parts (`stage`,
`effects`, `performance`) exist; in its own worktree `../kritzel-theater-lighting` from `origin/main`, branch
`feat/lighting-spike`; it records the `origin/main` SHA it starts from (the planning baseline above is older). It
adds files to the theater's `effects` part and the developer player's lab and changes no stage, performance, runner
or format code, so the batch's plans 3–9 can run meanwhile; it rebases on `main` before its PR. If the cut-out quality
spike is still open, the two chain their PRs (both touch `TASKS.md`, `docs/log.md` and possibly `test/eval/`).

## Outcome and scope
- **Outcome:** `docs/evaluations/lighting.md` (type Evaluation, like [effects](../evaluations/effects.md)) with: a
  look per item below in paper and crayon, screenshots from the lab, the parameters and defaults, the cost (frame
  times), the light-source tags the AI scan must add and how well two models set them on the six photos, the
  parameters format v4 must hold (steps, fields, defaults, rules; the transition choices the writer picks), the theater's looks that need no format field, and
  the next batch's lines in `TASKS.md` (the "Lighting and light sources" line refined or split).
- **Items:** (1) glows per light-source kind: star (tight and focussed, twinkling), moon (brighter, a bit wider), sun
  (very wide, golden), lamp and other light sources (warm; the spike settles the list, e.g. lamp, candle, fire,
  lantern, window); by day and night (a drawn sun glows stronger by day, a drawn moon by night, all stars at night);
  strength and mood in a few fixed steps; whether a glow follows the figure's mask or a soft shape around its box;
  (2) the small paper moon and sun at the very corners with a glow, added only when the drawing has none; stars may be
  added; (3) the night darkening lighter colours more than darker ones (paper tint and crayon shader), with the
  lamp-light pool; (4) bad weather (rain, clouds, snow, thunder) dimming the glows and possibly the stage; (5) thunder
  (a flash, a short shake; the rumble later with sounds) and a rainbow (a paper or crayon arc) as kinds; (6) the focus
  on what a line talks about or the scene's focus: on a figure or a stage point, with a small set of focus hints (e.g.
  a soft glow, a spotlight, a magic shimmer; the spike settles the set and the names), timed with a line; (7) the
  speaker cue darkening the whole stage around the speaker, not only the other figures (which cue styles, how much,
  the narrator); (8) directed coloured light (a beam or cone from a point or a light-source figure, with a colour and
  a direction); (9) directed particles: magic (a stream from one point or figure to another), impacts (a burst with a
  direction), smoke (puffs rising and drifting); (10) transitions without curtains, everywhere (revision 2): a small set of
  choices for the show's start and end (fading in and out from dark: a dark screen lightening softly into the first
  scene, "softly but not too slowly", and darkening at the end) and for scene changes (a few between-scene options,
  e.g. a fade through dark, a cross-fade, a soft shader reveal), each with a few adjustments (duration, colour or
  softness); the writer chooses one per story and scene; a family setting that overrides them is a later option;
  (11) a scene weather and light look (revision 3) that tints the whole stage and its effects: sunny (more light and
  brightness, a golden shimmer, more colour depth), cloudy (everything a bit grey), foggy (a soft grey fog layer,
  drifting if cheap; a new effect), and how rain, snow, storm and night combine with it; a mood → look preset table
  (default weather and light, glow strength and particle tweaks per `StoryMood`, for the tones of the story
  modifiers spike, "unbearably boring" included) and the per-scene weather field format v4 needs ("every scene has a
  weather", the writer chooses it, the default comes from the mood); no extra AI spend.
- **Acceptance:** every item has a working prototype in the lab in paper and crayon (or the report says why one look
  doesn't apply), with screenshots; the light-source tags measured on the six photos within 0.20 USD; frame times of
  the worst combination measured on the Android emulator and the iPhone simulator; the parameter list for v4 complete.
- **Non-goals:** no format change, no change to the AI scan's request in the app, no wiring into the stage, the runner
  or the speaker cue setting; no sounds; no new dependency.

## Repository and architecture
- Effects: after plan 2 in `lib/features/theater/effects/` (the effects spike's components: `stage_effects.dart` with
  `StageEffects.back`/`front`, `stage_light.dart` (night, day, lamp), `paper_particles.dart`, `paper_shapes.dart`,
  `effect_palette.dart`, `effect_look.dart`, the shader `paper_light.frag`, `ParticleBudget` 150 per effect and 300 in
  all, `EffectMood`, reduced motion); format v2 steps `StageEffectStep`, `StageEffectEnd`, `FigureEffectStep`
  (ADR-0022), `StoryScript.mood` and `style`.
- Speaker cues: the stage's figure cue (glow, wiggle, spotlight that dims the other figures, breathing, hop) and the
  narrator's vignette (`stage_vignette.dart`); the show's curtain (`curtain_component.dart`, the `Curtain` scene
  transition in the script).
- Developer player (debug-only, `tool/story_player_main.dart`): the effects lab (`tool/story_player/effects_lab.dart`:
  backdrop, figure, effect, paper or crayon, intensity, mood, colours, reduced motion, "Measure") and the story view.
- AI scan: `drawings/ai_scan` (`DrawingAnalyzer`, scan format 2, tag categories with fixed word lists, ADR-0017); the
  eval harness `test/eval/ai_scan_eval.dart` (straightened paper only, `data_collection: deny`, a budget cap); the six
  real photos `test/fixtures/drawings/real/` (drawn suns on the meadow and the enclosures, a ceiling lamp and a
  bedside lamp in the girl's room, a star or spider on the owl's sheet).

```mermaid
flowchart LR
  ideas["owner's lighting ideas (2026-12-19)"] --> proto["prototypes in theater/effects (new files, not wired)"]
  proto --> lab["developer player lab: paper, crayon, mood, strength, weather, day/night"]
  lab --> shots["screenshots + frame times"]
  photos["six real photos"] -- "paper only, consent, data_collection deny, ≤ 0.20 USD" --> tags["light-source tags variant (test/eval)"]
  truth["lights.json (new ground truth)"] --> tags
  shots --> report["lighting.md: looks, v4 parameters, scan tags, next batch lines"]
  tags --> report
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Code home | New files in `lib/features/theater/effects/` (presentation, not exported beyond what the lab needs, not used by the stage); pure rules (glow parameters per kind, dimming, the corner rule) in the part's pure files as `effect_look.dart` does; new shaders registered in `pubspec.yaml` under `flutter: shaders:` (no new dependency); existing effect files changed only where a prototype needs a hook, and never the stage, the runner, the cue setting or the format | Same pattern as the effects spike, whose components the format change later wired in; leaves the batch's plans free | effects spike |
| 2. Light-source tags | Measure a scan request variant (in `test/eval/` only) that marks each figure finding that is a light source with one word from a fixed list (starting list: `sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `other_light`; the spike settles it) and whether it is drawn as shining; against a new ground truth `test/fixtures/drawings/real/lights.json` (the light sources the spike finds on the six photos, confirmed by the owner on an overlay); precision and recall for the default `meta/muse-ember-1.1` and Haiku 5.5; the report recommends where the mark lives (a new fixed tag category `light`, a field of the finding, or reserved marks like the system marks of `resources`) and what the scan-record version bump needs | The owner: "the ai scan has to mark moon, sun and stars as such with special tags"; a separate ground-truth file keeps clear of the cut-out spike's `expected.json` change | owner, spike |
| 3. Glow shape | Compare a glow from the figure's alpha mask (blurred, coloured, additive) with a soft radial glow around the finding's box; for a light source painted on the background plate (not a cut-out), the box from the scan; the report says whether v4 needs a box, a mask or only the figure id | The glow must work on cut-outs and on plate scenery | spike |
| 4. Steps and strength | Every new look gets 3 strength steps (`soft`, `normal`, `strong`, as the effects spike's 0.3, 0.6, 0.9) and follows the four `EffectMood`s (open for the modifiers spike's tones); the writer sets them (the owner: "maybe just a few limited settings for now or done by AI. I think the story generation probably should handle that") | Few fixed steps are easy for the LLM and the family | owner |
| 5. Day, night, weather | Rules, as pure functions: a drawn sun glows stronger by day, a drawn moon by night, all stars at night; the added moon or sun only when no drawn one is marked; weather kinds dim glows (and the stage, if the screenshots say so) by a factor per kind | The owner's rules; one place for them | owner |
| 6. Night by brightness | A luminance-dependent darkening (lighter colours darken more) for the paper tint and in the crayon shader, compared with today's flat multiply on the demo meadow and two real plates | The owner: "lighter colors must darken stronger than darker" | owner |
| 7. Focus and speaker | The focus as a target (a role or a stage point) with a hint kind and a duration tied to a line; the speaker's whole-stage darkening shown for the spotlight cue and tried for the other cue styles and the narrator; the report proposes the cue setting's change (the cue lives in the stage; built in the next batch) | The owner: "the story generator should be able to set a glow or a focus with a hint for type of focus"; "the whole screen should darken" | owner |
| 8. Transitions (revision 2) | The curtains go everywhere, at the start and between scenes. The lab prototypes a small set of transitions: show start and end (fade in from and out to black or the stage's darkest drawing colour, a soft shader reveal such as a paper-grain dissolve or an iris, 0.8–2.0 s) and between scenes (e.g. a fade through dark, a cross-fade, the soft reveal), each with a few adjustments (duration, colour, softness) in fixed steps; the report lists them as the transition choices format v4 holds for the writer to pick per story and scene (replacing `Curtain`, with a migration), and a later family setting as an option; recommendation with the owner's words "softly but not to slowly" | The owner, 2026-12-19: "Curtains: gone everywhere … choosing between different fading in and out and between scene options. Ideally, this too should be decided by the stroywriter. We just offer a couple of different choices with some adjustments" | owner |
| 9. Cost | The lab's benchmark (as the effects spike: debug builds, p50/p90/max build and raster times, particles), the worst combination with glows, the shader, directed particles and weather at the 300-particle cap | Same yardstick as the effects spike | effects spike |
| 10. Budget | At most **0.20 USD** on the owner's key (owner, 2026-12-19, on top of the batch's 4.00 USD) (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, read only inside commands, never printed); the key's usage recorded before and after; stop at the cap | Six photos, two models, a repeat: a few cents | owner |
| 11. Images | Screenshots from the lab with the demo drawings, and with the real photos' plates where it helps (the owner lifted the derivatives rule for the six photos, 2026-12-19), committed as small JPEGs under `docs/evaluations/lighting/` | As the effects spike | effects spike |

## Tasks
### T1 — Light-source tags (paid part)
- Decision 2. Paths: `test/fixtures/drawings/real/lights.json` (new), a request variant and its run beside
  `test/eval/ai_scan_eval.dart` (new file; the app's request untouched), answers under
  `docs/evaluations/lighting/raw/`, an overlay per photo (local) for the owner.
- Check: precision and recall per model; spend in the execution notes.

### T2 — Glows, corner moon and sun, day and night
- Decisions 1, 3, 4, 5. Paths: `lib/features/theater/effects/` (new files), the lab, unit tests for the pure rules
  in `test/features/theater/effects/`.

### T3 — Night by brightness, weather dimming, thunder, rainbow
- Decisions 5, 6. Shader changes in a new shader file; the lab's controls.

### T4 — Focus, speaker, directed light and particles
- Decision 7, items 6–9. Directed particles share `ParticleBudget`.

### T5 — Transitions
- Decision 8. A lab mode that plays the start and end of a show and a scene change with each transition choice and
  its adjustments.

### T6 — Cost and report
- Decisions 9, 11. `docs/evaluations/lighting.md`, `docs/evaluations/index.md`; `TASKS.md` (this spike's line
  ticked, the next batch's lighting line refined or split, the effects follow-ups trimmed to what's left);
  `docs/log.md`; module page `theater.md` (the effects part's prototypes).

### T7 — Delivery
- `/code-review` at medium effort, PR, CI green, merge with a merge commit; the `Done` line on this plan in the PR
  branch before merging; remove the worktree.

## Verification
All gates of CLAUDE.md "Build & test" (format, analyze, `flutter test`, boundary check, SPDX, licences); unit tests of
the pure rules; widget tests only if a prototype is reachable from the app (it shouldn't be); OKF validator. The lab
runs and screenshots on the iPhone simulator and the Android emulator are the spike's evidence. Owner acceptance:
watch the looks in the lab (iPhone or iPad simulator, or the owner's phone) and confirm the light-source ground truth.

## Authority
Edits: new files in `lib/features/theater/effects/` and hooks in its existing files as Decision 1 allows,
`pubspec.yaml` (shader registration only), `tool/story_player*`, `test/`, `docs/`, `TASKS.md`; no change to the
stage, the performance, the runner, the cue setting, the AI scan's request in the app or any format; no new
dependency; paid requests within 0.20 USD on the owner's key. VCS writes: its own branch and PR. Blocking questions:
none.

## Review
Revision 1 — self-review. Planning decisions with their reasons: after plan 2 and in the effects part only (Decision 1:
the parts exist then, and the batch's stage changes stay untouched); light ground truth in its own file (Decision 2:
no conflict with the cut-out spike's `expected.json`); the speaker darkening and the show start only in the lab
(Decisions 7, 8: the cue setting and the curtain are stage and format code the next batch changes with v4).

Revision 2 — the owner's answer of 2026-12-19 on the curtains: "Curtains: gone everywhere, feel free to add an option
later, choosing between different fading in and out and between scene options. Ideally, this too should be decided by
the stroywriter. We just offer a couple of different choices with some adjustments - this could be part of the
lighting spike maybe." Item 10, Decision 8 and T5 now prototype a small set of transitions (start, end, between
scenes) with a few adjustments each for the writer to choose; format v4 holds the choices; a family setting later.

Revision 3 — the owner's addition of 2026-12-19 (owner, 2026-12-19, through the coordinator): "For the moods it would be
good to define a set of effects or tweaks to all effects. simplest would be weather. Every scene should probably have
a weather: cloude turns everything a bit gray, foggy create some gray fog effect if possible, sunny add light,
brightness, golden shimmer and mor color depth etc. if we can'T do it now add it as another effect spike, but I think
we still have one? add it there maybe." Item 11 adds the scene weather and light look (prototypes in
`theater/effects` and the lab, paper and crayon, with frame times and screenshots), the mood → look preset table and
the per-scene weather field for v4; no extra AI spend; everything else unchanged. Two follow-ups of the owner the same
day: a weather that changes nothing ("there can be a weather type which does not change anything, this is good to have
as an option … i think by default the ai should not set it unless it has a good reason"): the value `neutral` ("No
weather"), and a family setting "Weather looks: automatic / off"; on what off removes: "only the tints, rain and snow
stay." (owner, 2026-12-19): off removes the weather's tints (sunny gold and brightness, cloudy grey, the fog layer and
the like); rain, snow and the other falling weather the lines name still play.

Approved by the owner 2026-12-19 (revision 1; coordinator's proposal, owner: "2.yes" / "Either way it should suffice").
Approved by the owner 2026-12-19 (revision 2: "Curtains: gone everywhere, feel free to add an option later, choosing
between different fading in and out and between scene options. Ideally, this too should be decided by the
stroywriter.").

## Execution notes (nonbinding)
- Start 2026-12-19: worktree `../kritzel-theater-lighting`, branch `feat/lighting-spike` from `origin/main` ea565c8 (PR #120 merged; no uncommitted changes before the first edit). Adjustments to what main has: the effects part is `lib/features/theater/effects/` with `domain/` (effect_look, effect_palette, effect_rules) and `presentation/` (reason: plan 2 split theater into parts); the new pure rules go to `effects/domain/light_rules.dart`, the prototypes to `effects/presentation/`, not exported by `effects.dart` (only the lab uses them); the lab is a new page `tool/story_player/lighting_lab.dart` beside the effects lab (reason: keeps the effects lab as it is). Voices copied from the owner's checkout (verified by `fetch_voices.py --check`, nothing fetched).
- T1 done: `test/fixtures/drawings/real/lights.json` (4 expected light sources: 2 suns, 2 lamps; 7 optional judgement calls), the variant `test/eval/lighting/light_tags.dart` (light kind + shining per figure, after the box line; the app's request untouched), the paid run `light_tags_eval_test.dart` and the offline scoring `light_tags_test.dart`; two runs × 2 models × 6 photos, all 24 answers valid; both models 4/4 hits in both runs, Muse Ember one false alarm (a house as window) in run 1; spend 0.0160 + 0.0143 = **0.0303 USD** (per-call costs; the key's usage went 0.0503 → 0.4526 USD meanwhile, mostly the parallel spikes); truth overlays `docs/evaluations/lighting/truth-*.jpg` for the owner.
- T2–T5 done: `effects/domain/light_rules.dart` and the prototypes `StageGrade` (`shaders/stage_grade.frag`), `LightGlow`, `CornerSky`, `DirectedLight`, `DirectedParticles`, `ThunderFlash`, `PaperRainbow`, `FocusMarker`, `StageTransition` (`shaders/stage_transition.frag`) in `effects/presentation/` (not exported), the lighting lab `tool/story_player/lighting_lab.dart` (tour writes its own pictures through a `RepaintBoundary`, `LIGHTING_SHOTS`), 62 tests in `test/features/theater/effects/lighting_test.dart`. Tuned after the first look on the iPhone simulator (L1–L7 in the evaluation): smaller sun and moon reach, crayon glow with a soft halo under fewer strokes, `shadedGlow` (light sources outside the speaker's light darken; reason: the bright sun stole the speaker's place), speaker and focus glow behind the figure, star as the impact flash, frayed wipe, paper under a letterboxed sheet; the rainbow drawn once into an image (reason: 93 ms raster replaying the picture).
- Revision 3 done (the owner's scene weather, `neutral` and "Weather looks", relayed by the coordinator 2026-12-19): `effects/domain/scene_weather.dart` (`SceneWeather`, `airFor`, `moodLook`), the grade's saturation, contrast and tint (shader and colour-matrix fallback), `PaperFog` and `GoldenShimmer`; the lab's weather control, the switch and "from the mood"; no AI spend.
- T6 done: frame times on the iPhone simulator (worst 3.0 ms raster p50) and the Android emulator (worst 222/240 frames), screenshots as montages under `docs/evaluations/lighting/` (3.0 MB with the overlays), `docs/evaluations/lighting.md`, index, theater page, TASKS.md (spike ticked, the next batch's lighting line split in three, effects follow-ups trimmed), log. A screen recording of the motion mode (iPhone simulator, 97 MB) stays outside the repo.
- Checks 2026-12-19: format, `flutter analyze`, `flutter test` (2297 passed, 6 skipped; after the rebase on `origin/main` c7a8b3c the theater and lighting tests again, 360 passed), boundary check, SPDX, licences, OKF validator (conformant, 2 old warnings). `/code-review` medium on the branch: 7 findings, all fixed in `fix(theater): settle the review findings …` (the day sun's corner, the show's end calling done once, the speaker's light between the narrator and a figure, the glow disposing its mask; in the lab the cross-fade's old backdrop, a stale lights rebuild, thunder shaking the whole stage); checked again on the iPhone simulator (transitions, thunder, mask glow, narrator). My simulator clone deleted and my emulator stopped. Rebased on `origin/main` (PR #121 merged; `docs/log.md` kept both entries). Intent: push `feat/lighting-spike`, open the PR (no merge; the coordinator watches CI).
- Pushed `feat/lighting-spike` at e5244c7, opened PR #124 (https://github.com/AlSherif/kritzel-theater/pull/124); CI run 50543188243, Platform run 50543187999, CLA 50543188138 (completed). Not merged: the coordinator watches CI and resumes.
- Rebased on `origin/main` 51ab696 (format v3, PR #122; cut-out fix, PR #123; `TASKS.md` and `docs/log.md` kept both sides), with the cut-out fix's Done line and the Maven Central CI follow-up on top; force-pushed a43543d; CI green (one Android shard rerun after a Maven Central 429). Merged as PR #124 with a merge commit, de8cf59 (2026-12-20).
- Done: merged 2026-12-20 (PR #124, merge commit de8cf59); the owner's choices are listed in the evaluation (docs/evaluations/lighting.md, "Owner's choices"); the looks are built with format v4 in the next batch. Not to be resumed.
