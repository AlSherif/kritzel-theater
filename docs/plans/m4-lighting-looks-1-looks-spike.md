---
type: Plan
title: "M4 · Lighting & looks · 1/6 · Looks round 2 and the effect toolkit (spike)"
description: "The first plan of the batch 'Lighting & looks' (owner, 2026-12-20): a spike that builds the second round of the lighting spike's looks as prototypes in the theater's effects part and the developer player's lab, and the draft of the look definitions every later plan builds from: a much darker night (adjustable), the times of day sunrise, sunset and moonlit night (directed sun and moon light, sky-region and whole-scene grades), the seasons (winter, spring, summer, autumn, none) as a second axis next to the weather, stronger mood looks that colour the whole scene, a sarcastically funny 'unbearably boring' (so boring it hurts: tiny centre-only glows, little reach, less colour but not grey, lame lightning, slow grey clouds), effect variants per mood (lightning diagonal and scary by default, clouds in several styles, darker and faster storm clouds, stars, sun, moon, rainbow, rain, snow), the rainbow and magic things glowing, and the effect toolkit (a parametric colour wash and parametric particles, a figure or a piece of background as a particle sprite) tried with the AI (text only, up to 0.50 USD). Result docs/evaluations/looks.md with the definition format (schema, versioning, loading, ids; ADR-0026: unknown keys kept, newer files read as far as understood), the parameters format v5 must hold, the defaults and the variants that read as scary for young children. No format change, nothing wired into the show."
tags: [plan, spike, theater, effects, lighting, looks, weather, seasons, toolkit, ai, evaluation, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: looks-spike
milestone: M4
batch: "Lighting & looks"
revision: 2
mode: detailed
baseline: 0cfd10e
---
# M4 · Lighting & looks · 1/6 · Looks round 2 and the effect toolkit (spike)

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 1. Input: the owner's feedback on the
[lighting spike](../evaluations/lighting.md) of 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks (owner, 2026-12-20)",
both messages verbatim there), among them: "night can be even darker by default (adjustable by writer)"; "I think
moods deserve stronger shaders that can color a whole scene … we have to offer the basic options, color schemes and
effects for moods"; "the lightningt is lame, make it a diagonal scary lightning or better yet: have multiple variants of
stars, sun, moon, rainbon, lightning, snow, rain etc. based on the mood"; "a cloudy rain or rainstorms needs more darker
clouds moving a bit more aggressively"; "give the writer an adjustable effect tool … shader with color spectrum,
particle effect with particle type, colors, speed, direction, frequence, reach. maybe even use a figure of the
background or other figure as sprite for an effect?"; seasons ("winter -> more cold colors … summer: golden glow …");
times of day ("sunset and sunrise … directed light from the sun and color shaders especially for the sky region …
moonlit night: strong moon glow softer stars, directed moonlight at the focus maybe (writer decides)"); and on
"unbearably boring": "make it so boring that it hurts, so that is sarcastically funny again". The owner agreed to one
combined spike ("1. okay one spike is fine"). Mode **detailed**: paid requests, and its results become the look
definitions and format v5 of plans 3–6 (v5, not v4: One-tap plan 1 took v4 for
[ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md), "Robustness and extensibility").

**When and where:** first plan of the batch, after the batch "One-tap story", its architecture review and the single
plans review-fixes-one-tap-story and write-story-one-tap-part are merged (all done 2026-12-21, `main` at `0cfd10e`);
worktree `../kritzel-theater-next`, branch `feat/looks-spike` from `origin/main` (record the SHA). It adds files to the theater's `effects` part, the developer player's lab and `test/eval/`,
and changes no stage, performance, runner, script or format code.

## Outcome and scope
- **Outcome:** `docs/evaluations/looks.md` (type Evaluation, like [lighting](../evaluations/lighting.md)) with, per
  item below, the look in paper and crayon with lab screenshots, the parameters and the recommended defaults, the cost
  (frame times), and three binding sections for plans 2–6: **"Definitions"** (the definition format: file envelope,
  version, JSON Schema draft, ids, axes, what each definition holds, loading and fallback rules, what stays code),
  **"Parameters for format v5"** (the steps and fields with values, defaults and rules, extending the lighting
  spike's [table](../evaluations/lighting.md#parameters-for-format-v4); plan 3 makes them v5) and
  **"Defaults per tone"** (weather, season, time of day, mood look and effect variants the writer starts from for
  each of the 8 tones, as One-tap plan 8 revised them in `stories/writing/domain/story_modifiers.dart`). The evaluation also lists the effect variants that
  read as scary for young children, each with a gentle counterpart: input for the batch "Easy AI access & content
  safety", whose plan 2 adds an optional `forYoungChildren` key to those definitions and caps them for the `child`
  audience that format v5 carries (no limit is built here).
- **Items** (each in the lab, paper and crayon, by day and night where it applies):
  1. **The night, darker:** a new default darkness well below the lighting spike's (the owner: "quite a lot darker"),
     in three strengths the writer picks (soft, normal, strong), keeping the curve 0.7 and the light pools; the stage
     stays readable on the six real sheets (the figures' outlines visible in the strong night).
  2. **Times of day:** `day`, `sunrise`, `sunset`, `night`, `moonlitNight` (names settled here): sunrise and sunset as
     a sky-region grade (the top of the stage warmer and more coloured) plus a whole-scene grade and directed sunlight
     low from one side (the drawn sun's position or the corner sun's); moonlit night as night with a strong moon glow,
     softer stars, a cool grade and optional directed moonlight onto a target (the writer decides).
  3. **Seasons:** `none` (neutral), `winter` (cold colours, blue and white, the rest dimmer), `spring` (green, white, a
     little yellow and gold), `summer` (golden glow, rich green and brown, stronger warm colours), `autumn` (a bit grey
     with stronger yellow, red, orange and brown): colour grades that combine with any weather and time of day (the
     order of the grades and how they mix is settled here).
  4. **Mood looks, stronger:** whole-scene colour schemes per mood (at least cheerful, exciting, calm, spooky, sad but
     hopeful, dreamy, serious, boring, and `none`), each a grade (saturation, contrast, tint or split tone, vignette)
     plus its effect tweaks (glow strength and reach, particle amount, transition pace, the effect variants it picks).
  5. **"Unbearably boring", sarcastically funny:** tiny light sources bright only in their centre with almost no reach,
     less colour in light sources and a little less overall but never plain grey, the sun and moon small, the lame
     lightning (the lighting spike's current bolt) and slow plain grey clouds; and whether a "lame scale" of the sky
     bodies or of the stage's effects reads as funny (the owner: "I know thats hard and vague"); the evaluation says
     which tricks read as the joke and which only as broken.
  6. **Effect variants per mood:** lightning (default: a diagonal, jagged, scary bolt with a sharp double flash and a
     dark sky; at least two more, e.g. forked and sheet lightning; the current one becomes boring's), clouds (at least
     fluffy, storm and plain grey; storm clouds darker and moving faster by default; grey ones very slow), stars,
     sun, moon, rainbow, rain (drizzle, rain, downpour), snow (light, heavy, flurry); each variant a parameter set of
     one renderer where possible (a new renderer only where parameters can't do it).
  7. **The rainbow and magic things glow:** the rainbow as a light source that lights itself (a soft glow along its
     bands); a magic glow for a figure in one colour or changing colours (a hue cycle), with defaults per colour hint
     (`warm`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing`); "optional" lights that
     glow only when the writer says so.
  8. **The effect toolkit:** a parametric **colour wash** (a shader with a colour spectrum of 2–5 colours over the
     whole stage, the sky region, the ground or around a target; still, drifting, pulsing or cycling; strength) and
     parametric **particles** (shape from a small set: star, dot, paper scrap, heart, leaf, drop, flake, spark, or a
     **figure's sprite or a piece of the background** cut by a box; 1–5 colours; speed; direction or toward a target;
     rate; reach; spread; lifetime; gravity; from a role, a stage point, a light source or a stage edge), within the
     shared `ParticleBudget` (150 per effect, 300 per stage); the ranges that keep it from looking broken.
  9. **Definitions (data, not code):** the moods, weathers, seasons, times of day, effect variants and toolkit presets
     of items 1–8 as draft definition files the lab reads, with the format described in "Definitions" (below,
     Decision 3); what can't be a definition stays a renderer in code, listed.
- **The toolkit with the AI** (Decision 5): can the writer's models fill the toolkit's parameters (and pick the looks
  from the definitions' ids) so that the result fits a scene? Measured on scene descriptions, text only.
- **Acceptance:** every item has a working prototype in the lab (paper and crayon) or a stated reason; the draft
  definition files load in the lab and every look of items 1–8 comes from them; the toolkit check ran on both models
  within 0.50 USD with a scored result; frame times of the new worst combination on the Android emulator and the
  iPhone simulator; the three binding sections are complete.
- **Non-goals:** no format change, no wiring into the stage, the runner, the writer or the scan; no audience-based
  limits (the batch "Easy AI access & content safety", plan 2, on format v5's story audience) and no epilepsy setting (later,
  `TASKS.md`); no sounds; no new dependency; no uploaded definitions (the extensibility spike, later).

## Repository and architecture
- The lighting spike's prototypes in `lib/features/theater/effects/`: `domain/light_rules.dart` (`glowFor`, kinds,
  `SkyTime`, `cornerSky`, `shadedGlow`), `domain/scene_weather.dart` (`SceneWeather`, `AirLook`, `airFor`,
  `moodLook`), `domain/effect_look.dart` (`EffectMood`, `EffectStyle`), `domain/effect_rules.dart`
  (`ParticleBudget`), `presentation/stage_grade.dart` (`StageGrade`, `shaders/stage_grade.frag`), `light_glow.dart`,
  `weather_extras.dart` (`PaperFog`, `GoldenShimmer`, `ThunderFlash`, `PaperRainbow`, `CornerSky`),
  `directed_light.dart`, `directed_particles.dart`, `paper_particles.dart`, `stage_transition.dart`; the lab in the
  developer player (`tool/story_player_main.dart`, `tool/story_player/`; `--dart-define=STORY_PLAYER_LIGHTING=1`,
  `LIGHTING_LAB_AUTO=tour|bench|motion`), the six real sheets via `KRITZEL_LIGHT_SHEETS=1`.
- The AI eval harness: `test/eval/` (the writer's adapter `OpenRouterScriptAuthor` and its LLM format in
  `stories/writing/data/llm/` after plan 5 of "Story writing", `story_eval.dart`, the budget guard
  `KRITZEL_EVAL_BUDGET_USD`); models per `assets/ai_access/models.json` slot `story`.
- Part rules: `theater/effects` uses no other part; `tool/` may import anything (debug only, outside `lib/`).

```mermaid
flowchart LR
  defs[("draft definition files (new, tool/story_player/looks/)")] -->|read| lab["lighting lab (changed, tool/story_player)"]
  lab --> proto["effects prototypes (changed: grades, variants, toolkit)"]
  eval["toolkit eval (new, test/eval/looks/)"] -->|text only| ai["OpenRouter via the writer's gateway"]
  eval -->|answers| lab
  lab --> report["docs/evaluations/looks.md (new)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. One spike | Looks round 2 and the toolkit in one spike | The owner: "1. okay one spike is fine" | owner |
| 2. Where the prototypes go | New look code in `theater/effects` (`domain/` pure rules and parameter types, `presentation/` components and shaders under `shaders/`), as the lighting spike did; the lab and the definition reader in `tool/story_player/` | The later plans build on these files; the stage stays untouched so the format plan can follow cleanly | lighting spike |
| 3. Definition format (draft) | JSON files with an envelope `{"format": "kritzel-theater.looks", "version": 1, "definitions": [...]}`, one file per axis (`moods`, `weathers`, `seasons`, `times`, `variants`, `toolkit`); each definition has `id` (lower camel case, unique per axis), `axis`, `labels` (`de`, `en`), `writerHint` (one English sentence the writer reads), and its parameters (grade, glow scaling, particle factor, variant picks, transition pace …); a JSON Schema draft next to them without `additionalProperties: false`. Under ADR-0026 (accepted 2026-12-20, after revision 1): an unknown key is kept with the definition and ignored (a debug note lists it), a file of a newer version is read as far as understood, a broken definition is skipped and the rest load; every known key is written; an unknown id at play time falls back to the axis's neutral entry. The spike settles the parameter names and states which renderers stay code | The owner: "make everything extensible now if you can … What cannot be done via definition files could be done via interfaces"; plan 4 turns the draft into the shipped definitions and their loader; ids (not enums) let a later upload add looks without a format bump | owner, isaqb, ADR-0026 |
| 4. Effect variants | A variant is a parameter set of an existing renderer (`lightning.diagonal`, `clouds.storm`, `rain.downpour` …), picked by the mood look or named by the writer; a renderer is code; the spike keeps the number of renderers small | Variants as data are the extensible part; a renderer per variant would multiply code | isaqb |
| 5. The toolkit check | `test/eval/looks/toolkit_eval.dart` (+ `_test.dart` skipped in CI, as the other evals): 12 scene descriptions (text only: the story spike's and modifiers spike's stored answers' scenes, plus 4 written here for a magic burst, a sunset, a moonlit night and a snowstorm) and the draft definitions' ids and the toolkit's parameter schema; each model (the `story` slot's default and its fallback, as `models.json` names them) answers per scene: the scene's look axes, effect variants and up to two toolkit uses; scored automatically (valid against the schema, within ranges, ids known) and read with a rubric (fits the scene, readable, not chaotic; 0–2 each) from lab screenshots of the answers; one tightening of the instructions within the budget | The owner: "experiment with the ai on what works"; text only keeps every drawing on the device | owner |
| 6. Budget | At most **0.50 USD** on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, read only inside the command, never printed), the key's usage noted before and after each run in the execution notes; stop at the cap and report what is left | The batch's budget (1.00 USD in all, FIRST_DRAFT.md "Lighting & looks"); text-only requests are cheap. On 2026-12-21 about 2.4 USD were left on the key, 0.35 of them reserved for the batch "Easy AI access & content safety", so the cap fits | owner |
| 7. Defaults | The spike chooses the defaults (glow shapes and strengths, night darkness, transitions, grades, variants per mood) with a one-line reason each; they bind plans 3–6 unless the owner changes them before plan 3 starts (the coordinator shows the evaluation to the owner) | The owner: "you choose some reasonable defaults for glow, transitions etc."; the batch is pre-approved and the story stays king | owner |
| 8. Cost | The lab's benchmark (`LIGHTING_LAB_AUTO=bench`) gains the new looks and a new worst combination (strong night, a season, a mood grade, a colour wash, storm clouds, the diagonal lightning, custom particles from a figure sprite, rain); debug builds on the Android emulator and the iPhone simulator, as the lighting spike measured | Same method, comparable numbers | lighting spike |

## Tasks
### T1 — Darker night, times of day, seasons and mood grades
- Items 1–4: pure rules and parameter types in `theater/effects/domain/` (extend `scene_weather.dart` and
  `light_rules.dart` or add `time_of_day.dart`, `season_look.dart`, `mood_look.dart`), the grade shader extended or a
  second pass (one pass preferred; measure), directed sun and moon light reusing `DirectedLight`; unit tests of the
  rules.
- Check: `flutter test test/features/theater/effects/`; the lab shows each look; `flutter analyze`.

### T2 — Unbearably boring and the effect variants
- Items 5–7: variants as parameter sets of the renderers (`ThunderFlash`, the clouds, stars, `CornerSky`,
  `PaperRainbow`, rain and snow in `paper_particles.dart`), the rainbow's own glow, magic glows with colour hints and
  the hue cycle, the boring look's tricks; unit tests of the variant parameter rules.
- Check: as T1.

### T3 — The toolkit
- Item 8: `ColourWash` (shader or the grade's extra pass) and `CustomParticles` (parameters as in item 8, sprite from
  a figure image or a box of the backdrop) in `theater/effects/presentation/`, their parameter types and ranges in
  `domain/`; unit tests of the ranges and the budget.
- Check: as T1; the worst combination stays within `ParticleBudget`.

### T4 — Draft definitions and the lab
- Item 9: `tool/story_player/looks/*.json` and `looks.v1.schema.json` (draft), a small reader in `tool/story_player/`
  (not in `lib/`), the lab's controls for every axis, variant and toolkit parameter, the tour (`LIGHTING_SHOTS`) for
  the evaluation's pictures on the demo meadow and the six real sheets; a test that every draft file validates
  against the schema.
- Check: `flutter test test/tool/` (or where the developer player's tests live); the tour runs on the iPhone simulator.

### T5 — The toolkit with the AI
- Decision 5: `test/eval/looks/toolkit_eval.dart`, `toolkit_eval_test.dart` (key from the environment only), a dry-run
  test without a key, answers under `docs/evaluations/looks/raw/`, the lab plays a stored answer
  (`--dart-define=LOOKS_ANSWER=<file>`).
- Check: dry run in CI; the live runs within 0.50 USD (Decision 6).
- Stop if: the key's usage would pass the cap.

### T6 — Measure, write up, deliver
- Decision 8; `docs/evaluations/looks.md` with the three binding sections, screenshots (kept small; derivatives of
  the six photos allowed, owner 2026-12-19), the recommendations and the owner's optional review points;
  `docs/evaluations/index.md`; `theater.md` ("Effects": the new prototypes, not wired); `TASKS.md` (this line ticked
  with the report link; adjust plans 2–6's lines if the spike changes their scope; the scary variants' list linked
  from the easy AI access batch's plan 2 line); `docs/log.md`.
- Batch pipeline: `/code-review` medium, PR, CI green, merge, next branch `feat/glow-tags`.
- Check: OKF validator conformant (2 known warnings), `python3 scripts/check_boundaries.py` 0.

## Verification
All gates of CLAUDE.md "Build & test". The spike's own acceptance (above). The owner's look at the evaluation and the
lab is optional and doesn't block plan 2 (Decision 7).

## Authority
Repository edits in `lib/features/theater/effects/**`, `shaders/**` (and `pubspec.yaml`'s shader list),
`tool/story_player*`, `test/eval/looks/**`, `test/features/theater/effects/**`, `docs/**`, `TASKS.md`. Agreed
extension: paid OpenRouter requests, text only, through the app's gateway with `data_collection: deny`, within
0.50 USD on the owner's key. No new dependency. VCS writes as the batch pipeline describes. Blocking questions: none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20; findings in plans 3–5
and the batch's PR); submitted with the batch.

Revision 2 (2026-12-21, before the batch runs) — self-review against what was delivered since:
- the format the spike prepares is v5 (One-tap plan 1 took v4);
- the draft definition format follows ADR-0026 (Decision 3);
- the defaults per tone start from round 2's tone texts;
- the evaluation lists the scary variants for the audience limits of the easy AI access batch's plan 2;
- the start point is `main` after the review fixes;
- the budget is checked against the key.

These changes only apply decisions the owner has already approved: the batch's approval of 2026-12-20, ADR-0026
(2026-12-20), the review fixes (2026-12-21) and the audience decision ("All stories must be marked with their intended
audience", 2026-12-21). The rest adapts the plan to delivered code, so the revision is covered by those approvals.
It changes no product behaviour beyond them.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions named above.

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/looks-spike` from `origin/main` at 97ca607 (the revision PR #171 merged; the plan's
  baseline 0cfd10e is its ancestor, nothing since touches the effects part); working tree clean before the first edit.
- T1–T3 (built together: they share the grade shader and the types): `effects/domain/` gains `look_grade.dart`
  (`LookGrade` with hue-band saturation, split tone, vignette; `combine` in the order time → season → weather → mood,
  saturation floor 0.45 so no stack turns grey; `SkyGrade`; `GlowScale`), `scene_time.dart` (`SceneTime` day, sunrise,
  sunset, night, moonlitNight; `NightStrength` 0.66 / 0.78 / 0.88, cap 0.92; `TimeLook`, `lowSunAt`), `look_style.dart`
  (`LookStyle` for seasons and mood looks, `variantFor`, `scaledGlow`), `effect_variants.dart` (lightning, clouds,
  rain/snow, sky bodies, rainbow, magic glow with `GlowHint`) and `toolkit.dart` (`ColourWashSpec`, `ParticleSpec` with
  ranges); `stage_grade.frag` + `StageGrade` gain the looks' uniforms in the same pass; `ThunderFlash` (lightning
  variants: diagonal, forked, sheet, dark sky; null keeps the spike's thunder), `PaperRainbow` (glow, two arcs, pale),
  `CornerSky` (body scale, rays and droop, full moon, star size, glow scale, low-sun position), `PaperShape` heart and
  spark, `PaperAtlas.sprite`, `PaperParticles` (`sprite`, `bounds`, recipe `spreadDeg`), `StageEffects.play` (optional
  recipe, tint and cloud band), new `ColourWash`, `MagicGlow`, `variant_recipes.dart` (`cloudRecipe`, `streamRecipe`,
  `customParticles`). All additions keep the existing behaviour when not used (the stage passes none of them).
  Tests: `test/features/theater/effects/looks_test.dart` (25), `flutter test test/features/theater/effects/` 144 passed.
  Decision: the night steps are code constants (like `LightStrength`), their share per time of day is data.
- T4 (code): draft definitions `tool/story_player/looks/{times,seasons,weathers,moods,variants,toolkit}.json` +
  `looks.v1.schema.json` (draft 2020-12, no `additionalProperties: false`); reader `tool/story_player/look_definitions.dart`
  (ADR-0026: unknown keys kept and noted, newer versions read, broken definitions skipped, unknown ids fall back to the
  axis's neutral entry, a variant to its renderer's default); `looks/looks_embedded.dart` (generated copy so the lab has
  the files on any device; `UPDATE_LOOKS=1 flutter test test/tool/look_definitions_test.dart`); the looks lab
  `tool/story_player/looks_lab.dart` (palette button, `STORY_PLAYER_LOOKS=1`, `LOOKS_LAB_AUTO=tour|bench|answers`,
  `LOOKS_DIR` to read edited files on a simulator) reusing `LightingLabGame`. Test `test/tool/look_definitions_test.dart`
  (12). Decisions: weather `neutral` and a family setting "Looks: off" drop the season, weather and mood grades but keep
  the time of day (night is a story event); the toolkit's reach range widened to 40..2400 (a stream from an edge must
  cross the 1600-unit stage with its margins; the first round of the eval told the models 1920 by mistake, fixed afterwards). The tour on the simulator follows with T6's measurements.
- T5 (code): `test/eval/looks/toolkit_eval.dart` (12 scenes: 8 read from the stored story-spike and modifiers-spike
  scripts, 4 written; one request per scene and model through `PolicyGateway` + `OpenRouterClient`, portable schema
  with the draft's ids as enums; automatic scoring; answers + the lab's `LOOKS_ANSWER` files), the live test
  `toolkit_eval_test.dart` (key from the environment only, skipped in CI) and `toolkit_eval_dry_test.dart` (6 tests,
  no key). Decision: the answer names variants per renderer with "auto" and the toolkit as `washes`/`particles` arrays
  (the portable subset has no `oneOf`), roles by name, which the lab maps to its three figures in order.
- T5 (runs): key usage before 3.5278 USD (limit 6); round 1 (both models, 12 scenes each) 0.0172 USD, round 2 (the one
  tightening: "neutral" only when asked, storms are "stormy", no toolkit use repeating a look, and a new `lightOn`
  field for the moonlight's or evening sun's target) 0.0175 USD; usage after 3.5624 USD (+0.0346, cap 0.50). All 48
  answers valid, ids known and within the ranges; toolkit uses 11/7 (r1) → 6/5 (r2); answers in
  `docs/evaluations/looks/raw/`. Decision: the lab plays `lightOn` for the moonlight and the evening sun.
- T6: two tours on an own iPhone 18 Pro simulator clone (128 + 10 crayon pictures) and the 48 answers played in the
  lab; fixes after the first tour (deeper night colour per strength, no sun pool at night, stronger mood and season
  grades, a magic glow keeps a pool at night, sun variants on a drawn sun, the dusk light aimed away from the sun,
  boring's shimmer halved, the forked flash 0.8) and after the answers (the night colour's least brightness per
  strength, `LookGrade.atNight` fades a mood's darkening and vignette with the night). Bench (`LOOKS_LAB_AUTO=bench`,
  18 cases) on an own Android emulator (Pixel 7 size, API 34, animations off) and the simulator: 60 fps everywhere,
  worst case iPhone raster p90 7.0 ms with 214 of 300 particles; emulator deleted afterwards. Report
  `docs/evaluations/looks.md` with 11 picture sheets (JPEG, quality 62), rubric 67–70 of 72, findings K1–K15.
  Decision: a separate `LOOKS_LAB_AUTO=bench` in the looks lab rather than extending `LIGHTING_LAB_AUTO` (the looks
  lab owns the looks' cases).
- Review (`/code-review` medium, 4 findings, all confirmed and fixed): the magic glow's halo now fades out at its oval's
  edge (gradient squeezed to the oval); the glowing rainbow's second arc sits outside the main one; `CloudLook.clamped`
  clamps a too-large or inverted size instead of throwing; sun and moon variants have their own `sunGlow` /
  `moonGlow` (a moon variant overrode the sun's glow in the lab), `glow` stays the mood's common factor.
- Gates on the head: format, analyze, `flutter test` (3423 passed, 19 skipped), boundaries, SPDX, licences,
  build_runner (no change), docs validator (2 known warnings). Own simulator clone and emulator deleted, own
  `build/eval/looks` and `build/eval/lighting` removed. Next: push `feat/looks-spike` and open the PR (intent).
- Pushed `feat/looks-spike` at 0f8f39e; PR #172 https://github.com/AlSherif/kritzel-theater/pull/172 opened; CI run
  50921696452, Platform run 50921696329 (CLA 50921696461 completed). Next: CI green, then merge (coordinator).
- Done: merged as PR #172 (3a30b55); CI and Platform green on 0f8f39e. Not to be resumed.
