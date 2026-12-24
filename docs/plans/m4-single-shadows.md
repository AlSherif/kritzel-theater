---
type: Plan
title: "M4 · Single plan · Shadows"
description: "The follow-up plan 'Shadows' to effects-round-2 (owner, 2026-12-23: 'a real shadow effect where figures create a shadow against a light source and shadow without a source as effect at will'; Q3 of plan A answered 'ok': figures cast shadows by default from placed lights). Revision 2, approved by the owner 2026-12-24 with a two-level default: every figure on stage casts a real shadow on the ground away from the strongest real light at it (the low sun of a sunrise or sunset, the moonlight, a beam, a light effect with a placed source, a drawn lamp, candle, fire or window that keeps a pool in the dark), and a mild soft shadow under its feet when a sun is visible (a drawn sun, the corner sun, a sun light effect) or the weather is sunny; none by plain daylight without a visible sun or from indirect light. New effect ids in the open vocabulary: shadow:cast (force one, also from a virtual source as a contact shadow), shadow:none, shadow:looming (a role's big silhouette on the backdrop, also of a role not yet on stage) and shadow:passing (a bird, wings, a cloud, a blob or a role's silhouette sweeping across). No format bump (the ids are open, ADR-0030); one script rule: a shadow effect may name a role off stage. A frame-time check on the tablet emulator against the current worst case, a count and screenshots of how the default looks on the sample and test stories (to tune after the owner's device check), an integration test, and writer rounds up to 0.20 USD."
tags: [plan, effects, shadows, lights, theater, stories, writer, eval, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-24T18:00:00Z }
contract_version: 3
plan_id: shadows
milestone: M4
batch: "Single plan"
revision: 2
mode: detailed
baseline: ab433952
---

# M4 · Single plan · Shadows

Ticket: none. Sources: the owner's request of 2026-12-23 (verbatim in `FIRST_DRAFT.md`, "Effects round 2", and in
[effects-round-2](m4-single-effects-round-2.md), "The owner's answers"), plan A's approval (Q1 "okay": only the shadow
area there, this plan right after; Q3 "ok": cast shadows by default from placed lights), plan A's Decision 17, the
counts in [effect words](../evaluations/effect-words.md) (T1: 21 shadow wishes in 890 kept answers, all with the plain
word shadow / Schatten; rounds 3 and 4: a shadow asked in 4 jobs per model was written as `shadow:area` in 3 to 4, and
the ghost's shadow and the shadow play asked, in the stage wish and the looks, for a figure's own shadow against a light:
the cast shadow is what the writers reach for), the [effects catalog](../effects-catalog.md) (Wanted: "Cast shadows",
"Looming and passing shadows") and the owner's direction of 2026-12-23 (well-named parameters the AI can use; the format
follows what writers put out; tested against AI and real stories, not only cuddly ones).

Mode **detailed**: a script validation rule changes, new stage components draw every frame (performance), new effect
definitions reach the writer's menu, and ADR-0030 gets an amendment. No new module, part or module dependency, no data
moving, **no story format bump** (Decision 2). **Size: M, at its upper end** (12 tasks: the geometry, two stage
components, the moving shapes, the definitions, the writer, a count and screenshots, a bench, the checks, the rounds and
the docs; about half of plan A). **Budget: up to 0.20 USD** on the eval key (Decision 12).

**What revision 2 changes** (the owner's answers of 2026-12-24, below): drawn lamps, candles, fires and windows that
pool in the dark cast real shadows (Q1); a two-level default replaces "none by daylight": a visible sun or sunny
weather gives mild shadows under the feet, a real or directed light gives real shadows (Q2, Outcome 1, Decision 1,
"Behaviour that binds"); T6 also counts how the default would show on the sample and test stories and takes
screenshots, to tune after the owner's device check; T7 gains a sunny worst case; the cap is 0.20 USD with bigger
rounds and an optional third one (Q3, Decision 12, T9).

**Milestone M4, single plan** (CLAUDE.md "Plan names"): it finishes M4's lighting and effects work and runs before the
M5 batch "Easy AI access & content safety".

**When and where:** right after effects-round-2 (merged as PR #196, `ab433952`) and this plan's docs PR. Worktree
`../kritzel-theater-next`, branch `feat/shadows` from `origin/main`.

## Outcome and scope
1. **Cast shadows by default, on two levels** (Q1, Q2; one shadow per figure, the real one winning):
   - **Real shadows** from a real light that lights the scene, especially a directed one: the low sun of a sunrise or
     sunset (`lowSunAt`, a drawn sun first), the moonlight of a moonlit night (the drawn or corner moon), a beam (a
     light step, a light effect with `shape:beam`), a light effect with a placed source (a drawn light source, a role,
     a figure, a point), and a drawn lamp, candle, fire or window (a plate light, a light layer, a canvas item or a
     glowing cast figure) that keeps a pool in the dark (night, moonlit night, `darkRoom`; `keepsPool`). The shadow is
     the figure's silhouette, darkened, blurred, squashed onto the ground at the foot line and sheared away from the
     light: longer the lower and nearer the light, fainter the farther a point light is.
   - **Mild shadows** when a sun is visible or the weather is very sunny: a soft, short shadow under the feet, as
     `shadow:cast` gives without a placed light, nudged away from the sun when the sun's place is known. "Visible sun",
     from what the stage already knows: a drawn sun shown on stage (a plate light, light layer, canvas item or cast
     figure whose light word is `sun`, `lightsource:sun` in the tags, while the time shows it, `skyBodyShown`), the
     corner sun shown (`CornerSky` with a sun: by day, no drawn sun, weather `sunGlow` ≥ 0.5), or a `light:sun` effect
     playing from `scene` or `sky`; "very sunny": the weather look `sunny` by day (`time:day`, `morning`, or a scene
     without a time). Sunrise and sunset suns cast real shadows instead.
   - **None** by plain daylight without a visible sun (a cloudy, foggy, rainy, snowy or stormy day hides the corner
     sun) and from indirect light (`scene`, `sky`).
   Shadows lie inside the grade, so the night darkens them with the stage. Because the corner sun shows in most clear
   day scenes, mild shadows will be common by day; T6 counts how common, and the owner decides after the device check
   whether the corner sun keeps counting ("Let's try that and see how it works out").
2. **Shadows the writer asks for** (ids in the open vocabulary, ADR-0030):
   - `shadow:cast`: forces cast shadows on its target (or every figure) from its `source` (`lightsource:<word>`, a role,
     a point) whatever the time; from `scene`, `sky` or no source a soft contact shadow under the feet. Settings
     `length` (`short`, `normal`, `long`), `edge` (`soft`, `hard`), strength. Lasting.
   - `shadow:none`: no cast shadow on its target (or any figure); "the vampire has no shadow". Lasting.
   - `shadow:looming`: a role's silhouette, big, on the backdrop behind it (away from a placed light if one shines,
     else straight behind), growing in and swaying a little; also of a role **not on stage** (the monster's shadow
     before it enters; Decision 4); without a role, a shape. Settings `size` (`big`, `huge`), `shape`, strength, `x`/`y`.
     Lasting.
   - `shadow:passing`: a shape sweeping across the stage from a side: `shape` `bird`, `wings`, `cloud`, `blob` (also
     as details: `shadow:passing:bird`) or the target role's silhouette (on stage or not), `height` (`high`, `middle`,
     `low`), the side and seconds. A burst of 2.5 s by default.
   - `shadow:area` (plan A) stays as it is; the category's default stays `shadow:area`.
3. **The writer** sees the new ids in its menu (generated from `effects.json`) and one sentence on shadows; a shadow
   effect may name a role off stage.
4. **Measured:** frame time on the Android tablet emulator against the current worst case (raster p90 18.3 ms);
   writers on shadow prompts in two small rounds (half not cuddly); how often written stories would show cast shadows.
5. **Documentation:** the ADR-0030 amendment "Shadows", the module pages, the glossary, the effects catalog, the
   evaluations, `TASKS.md`, `docs/log.md`.

**Out of scope:** more than one shadow per figure; coloured shadows; shadows of the drawing's own objects and of
backdrop items (canvas items); shadows falling on other figures or bending up a wall; a stage setting to turn shadows
off; a family's drawn figure standing in for a passing shape (plan B's `effect:` tags; the shape names are its hook,
Decision 10); the AI scan finding where light comes from; the sample pack's missing light findings (its own `TASKS.md`
follow-up); a new step kind or a story format version.

## Repository and architecture
**Evidence at the baseline (`ab433952`):**
- Stage wiring: `lib/features/theater/stage/presentation/stage_lighting.dart` (`StageLighting` builds and holds
  `StageLights` and `LightingSteps`, has `sprite(FigureRef)`, `figures()`, `figureOf(RoleId)`); `theater_game.dart`
  (1,215 lines, limit 1,250: CLAUDE.md, review F6) mounts `_grade` with `_scenery`, `_looks.back`, `effects.back`
  (priority −1) and the figures (`_grade.add(figure)`), then `_lights`, `_steps` and the front layers over it;
  `beginScene` calls `_lights.begin()`, `_steps.endScene()`, `_effectPlayer.endScene()`.
- The lights to read: `stage_lights.dart` (`_timeLight` a `DirectedLight` from `_timeLightFrom` (low sun or moon),
  `timeLight` getter; `_sources` with `glow` and `keepsPool`; `_castLooks` for glowing cast figures; `_pools`);
  `lighting_steps.dart` (the light step's `DirectedLight`, `effectWashes`, `effectBeams`, `pools`); the light effect in
  `stage_effect_player.dart` (`_light`: wash, glow, pool, beam on `lighting.steps`), `_shade` (the shadow area),
  `maxShadowAreas` 3, `_playPart`, `play` (skips a step whose target is not on stage).
- Figure: `figure_component.dart` (`this → effect → hop → cue → talk → heading → turn → art, mouth`; `stageBounds`,
  `lift`, `sizeFactor`, `mirror`, `turnAngle`, `orientation`, `visibility`); `figure_light_glow.dart` renders the art
  through a blurring, tinting `saveLayer` every frame (the pattern to avoid for every figure, see Decision 7).
- Pure rules: `lib/features/theater/effects/domain/` (pure Dart, no `dart:ui`; `scene_time.dart` `lowSunAt`,
  `light_sources.dart` `keepsPool`, `light_tint.dart`).
- Definitions: `assets/theater/looks/effects.json` (`shadow` category, default `shadow:area`; `shadow` and
  `shadow:area` with `plays: [{renderer: wash, blend: shade}]`, `replaces`); `looks/domain/effect_definitions.dart`
  (`effectRenderers`: renderer → the settings it reads; an unknown renderer skips the definition); schema
  `looks/data/schema/looks.v1.schema.json`; `effect_plays.dart` (`planStageEffect`, part keys, `replaces`).
- Script: `lib/features/stories/script/domain/timeline_step.dart` (`StageEffectStep.isBurstEffect`: `magic:sparkle`,
  `weather:thunder`; `stepDuration`), `effect_id.dart` (`EffectIds`), `script_validation.dart:555–580` (a
  `StageEffectStep`'s target through `_checkOnStage`: `roleNotOnStage`, blocking), `script_limits.dart`
  (`TimingDefaults`).
- Writer: `lib/features/stories/writing/domain/effect_menu_text.dart` (`effectMenuCap` 1,100; shipped menu 1,044),
  `writing/data/llm/story_llm_instructions.dart` (effect and "States and changes" lines; the longest dry-run request
  20,510 of the gateway's 22,000), `writing/data/llm/effect_mapping.dart` (an effect's `who` becomes the step's
  target), `storyLlmFormatVersion = 3` (stays: the menu is data, ADR-0028's pattern).
- Bench and lab: `tool/story_player/lights_bench.dart` (`LightsBench(round2: true)`,
  `--dart-define=STORY_PLAYER_LIGHTS_BENCH=round2`, log `EFFECTS2_BENCH`), `tool/story_player/effect_ids_lab.dart`
  (every effect id as a chip), "Measure all" (`tool/story_player/measure_all.dart`); reference numbers in
  `docs/evaluations/effects.md` ("Effects round 2 on the stage": worst raster p90 18.3 ms, Pixel Tablet AVD, debug).
- Tests to model on: `test/features/theater/stage/effect_player_test.dart`, `stage_lights_test.dart`,
  `stage_lights_screen_test.dart` (phone and tablet sizes), `integration_test/effects_round_2_test.dart` (sample pack,
  code-built v6 show, landscape and turned upright, `pauseWhen` checkpoints on `TheaterGame`).
- Eval: `test/eval/effect_structure_eval.dart` (arm `app`, job sets J16/J30, `EffectLabels` with `shadow`, scoring,
  `scoreWrittenStories`), `test/eval/story_inputs.dart`, `KRITZEL_PHOTOS_DIR` for the local real set
  (`/Users/patric.sherif/private/development/kritzel-theater/samples/real-set/`, named `real:1` … in anything
  committed); raw output of plan A's rounds in `../kritzel-theater-evaldata/effects-round-2/`; the key
  `KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"` (never printed); about 0.002 USD a story.

```mermaid
flowchart LR
  subgraph stories_["stories"]
    SV["script: shadow targets may be off stage,<br/>shadow:passing a burst (changed)"]
    WR["writing: menu cap, one shadow sentence (changed)"]
  end
  subgraph theater_["theater"]
    EJ["looks: effects.json shadow:cast, none,<br/>looming, passing, effectRenderers (changed)"]
    CS["effects/domain: cast_shadow.dart<br/>light choice and geometry (new)"]
    SS["effects/presentation: ShadowSilhouette,<br/>LoomingShadow, PassingShadow (new)"]
    SL["stage: StageLighting.castLights (changed)"]
    SH["stage: StageShadows in the grade (new)"]
    EP["stage: StageEffectPlayer shadow renderers (changed)"]
    TG["stage: TheaterGame mounts it (changed, under 1,250 lines)"]
  end
  WR --> SV
  EP --> SV
  EP --> EJ
  EP -->|"force, suppress, loom, pass"| SH
  SL -->|"holds"| SH
  SH -->|"reads lights"| SL
  SH --> CS
  SH --> SS
  TG -->|"mounts in the grade"| SH
```

**Binding model:**
```dart
// theater/effects/domain/cast_shadow.dart (pure Dart, stage units 1600 × 900, y down)
enum CastLightKind { point, lowSun, moon, beam, sun /*a visible sun or sunny weather: the mild level*/ }
typedef CastLight = ({CastLightKind kind, double x, double y, double strength /*0..1*/,
    double? reach /*point and beam: how far it lights; null: the whole stage*/, String? owner /*role or source key*/});
// A `sun` light has x and y when its place is known (a drawn or corner sun), else NaN (sunny weather alone).
typedef ShadowCaster = ({String role, double footX, double footY, double width, double height, double lift,
    CasterView view /*side, front, top*/, bool castsNone /*a sky body, a light's own figure*/});
enum ShadowMode { auto, forced, none }
typedef CastShadow = ({int light /*index, -1: contact*/, double shear /*x per y, ±2.5*/, double squash /*0.2..0.6*/,
    double alpha /*≤ 0.5*/, double blur /*stage units*/, double dx, double dy /*top views: an offset drop shadow*/});
/// The one rule (Decision 3): which light casts the figure's shadow and how it lies; null: none.
CastShadow? castShadowOf(ShadowCaster caster, List<CastLight> lights,
    {ShadowMode mode = ShadowMode.auto, CastLight? forcedFrom, ShadowLength length = ShadowLength.normal,
     bool hardEdge = false});
typedef LoomingPlace = ({double x, double y, double scale, double dx});
LoomingPlace loomingOf(ShadowCaster? caster, CastLight? light, {required double size /*big 1.8, huge 2.6*/,
    double? atX, double? atY});

// stories/script/domain/timeline_step.dart
static bool mayTargetOffStage(EffectId effect) => effect.category == EffectIds.shadow; // Decision 4
static bool isBurstEffect(EffectId e) => … || e.startsWith(EffectIds.shadowPassing);   // TimingDefaults.shadowPassing 2.5 s
```

**Behaviour that binds:**
- *Which lights cast real shadows (Q1, Q2):* the time's light (low sun at sunrise or sunset, `lowSun`; moon in a
  moonlit night when a moon shows, `moon`; `reach` null, strength from the time's light × weather glow); a beam
  (`beam`, from its origin, the figures inside its lit ellipse); a light effect with a placed source (`point`, from the
  source's centre, `reach` from its pool or glow radius × 2.5); a drawn lamp, candle, fire or window keeping a pool in
  the dark (`point`, from its box centre, `reach` its pool radius × 2.5). Not: `scene`, `sky`, glows by day, a light
  that is fading out.
- *The mild level (Q2):* one `sun` light when a sun is visible (Outcome 1: a drawn sun shown, the corner sun shown, a
  `light:sun` effect from `scene` or `sky`; strength 0.6, its place when known) or the weather is `sunny` by day
  (strength 0.8, no place). It gives every figure a contact shadow (squash 0.15, alpha 0.25 × strength, blur 4 % of
  the figure's height, shifted 10 % of its width away from the sun's x when known); a real shadow at the figure wins.
  The signals and numbers are constants in `cast_shadow.dart`, so the owner's device check can tune them in one place.
- *Per figure:* one shadow: the real one from the light with the highest strength × falloff at its feet (point and beam: falloff
  `1 − d / reach`, clamped 0..1; time lights: 1); below an effective 0.15 the mild one if a `sun` light is there, else
  none. The figure that is the light's owner
  (the role carrying the candle, the glowing cast figure) and sky-body figures (`sun`, `moon`, `star`) cast none.
- *Geometry:* anchored at the foot point; `shear` = (footX − lightX) / max(60, footY − lightY), clamped ±2.5 (a light
  below the feet: ±2.5 by side); `squash` 0.35 normal, 0.2 short, 0.55 long, × 1.4 for a low sun (clamped 0.6);
  `alpha` 0.45 × effective strength (cap 0.5); `blur` 3 % of the figure's height (hard edge 1 %); a top view gets an
  offset drop shadow (`dx`/`dy` 4 % of its size away from the light, no shear or squash); a lifted figure's shadow stays
  on the foot line, its alpha × max(0, 1 − lift / (0.6 · height)) and its width × (1 + lift / height). Contact shadow
  (forced from a virtual source): squash 0.12, no shear, alpha 0.3. The numbers are starting values; T4 may tune them
  by screenshots (each change an execution-notes line), the rule's shape stays.
- *Forced and suppressed:* `shadow:cast` and `shadow:none` share the `replaces` key `shadow:cast` per target (no target:
  `all`); the later wins; a per-target one wins over `all`; both end with an `end` of the id, of the category
  `shadow`, every effect, or the scene.
- *Looming:* the role's sprite (on stage: its figure's art and mirror; off stage: the cast figure's sprite through
  `StageLighting.sprite`, as drawn), scaled `size`, standing on the backdrop with its feet at the ground line behind
  the role (off stage: at `x`/`y`, else from the side it will come in by its next enter in the scene, else the middle),
  shifted away from a placed light; alpha soft 0.3, normal 0.45, strong 0.6; grows in over 1.2 s, sways ±2 % at
  0.3 Hz, fades out over 0.8 s; at most two at once (`replaces` by target, a third ends the oldest).
- *Passing:* a shape (paper-cut paths for `bird`, `wings`, `cloud`, `blob`; `figure`, or a target role: its silhouette)
  sweeping across from the step's side (default from the left) at `height` (high 0.2, middle 0.45, low 0.75 of the
  stage height) over the step's seconds (default 2.5, a burst), slightly blurred, alpha as looming; a bird and wings
  flap (scale y 0.7 ↔ 1 at 3 Hz).
- *Reduced motion:* cast shadows unchanged (they move only with their figures); looming without sway and growth (it
  fades in); passing as a still shape fading in and out in the middle over its length.
- *Drawing:* cast shadows inside the grade, above the scenery, the looks' back layer and the back effects, under every
  figure; looming shadows on the backdrop under the cast shadows; passing shadows above the cast shadows, under the
  figures. A shadow area (`wash`, blend shade) stays where plan A put it.
- *Failure:* a shadow whose sprite is missing uses the placeholder's silhouette; an unknown shape plays `blob` and is
  kept (`settings.more`, reported as plan A does); a looming or passing target that is not in the cast is a validation
  error (unknown role), as today.

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Cast shadows by default | Two levels: real shadows from real and directed lights (drawn lamps that pool in the dark included), mild shadows under the feet when a sun is visible or the weather is sunny; none by plain daylight without a visible sun or from `scene`/`sky`; `shadow:cast`/`shadow:none` override | Plan A Q3 "ok"; this plan's Q1 "yes" and Q2 (2026-12-24): "when a sun is visible, mild shadows under the feet … When there is an actual lightsource that lights the scene or especially directed light, then we should have real shadows. Let's try that and see how it works out." The visible-sun signals are what the stage already draws (drawn sun, corner sun, sun light effect) plus the weather `sunny` | owner |
| 2 | Stored form | No format bump: the four ids are open v6 effect ids with settings; old stories play with shadows where their lights are placed; an older build plays an unknown `shadow:*` id as `shadow:area` (ADR-0026) | ADR-0030 made ids open for exactly this. A v7 would add a migration for nothing | ADR-0030 |
| 3 | One rule, pure | `castShadowOf` and `loomingOf` in `theater/effects/domain/cast_shadow.dart`; `StageShadows` only gathers inputs and draws | Testable without Flame; the stage's default is not written into stories (the mapper never adds a `shadow:cast` for a light) | isaqb S2 |
| 4 | Off-stage shadows | `StageEffectStep.mayTargetOffStage`: an effect of the category `shadow` may name a cast role that is not on stage (unknown roles stay an error); the theater's player asks the same predicate | The monster's shadow before the monster is the not-cuddly case writers asked for; one predicate in the script, read by validation and the stage (no definition flag that could drift). No released build reads v6 yet (no beta, no `.story` export), so the looser rule breaks no reader | isaqb S1, S5 |
| 5 | Where it lives | `StageShadows` (`theater/stage/presentation/stage_shadows.dart`), built and held by `StageLighting` next to the lights and steps, mounted in the grade by `TheaterGame`; `StageLighting.castLights()` gathers the lights from `StageLights` and `LightingSteps` through small read-only getters; `StageEffectPlayer` calls `lighting.shadows` for the three shadow renderers | Lighting's wiring already holds what shadows read (figures, sprites, lights); shadows read lights, lights never read shadows (no cycle); `theater_game.dart` stays under 1,250 | isaqb S3, S4 |
| 6 | Definitions | `shadow:cast` and `shadow:none` (renderer `castShadow`, a part parameter `off: true` for none), `shadow:looming` (`loomingShadow`), `shadow:passing` (`passingShadow`, `lasting: false`, `seconds` 2.5, details `bird`, `wings`, `cloud`, `blob`); `effectRenderers` gains them with the settings they read; aliases en/de from the rounds' words (silhouette, Schattenriss, a big shadow on the wall, Schattenspiel → looming; flits past, huscht vorbei → passing; long shadows → cast long; no shadow, ohne Schatten → none) | Looks are data (ADR-0028); the menu follows from the file | ADR-0028, ADR-0030 |
| 7 | Drawing cost | Each figure's silhouette is baked once into a small image (≤ 256 px on the longer side, dark, blurred) and drawn per frame with one matrix (shear, squash, mirror, the turn angle) and an alpha; re-baked only when the figure's art changes; disposed exactly once (on removal, art change and scene end) | A per-frame blurred `saveLayer` per figure (as `FigureLightGlow`) is what made lines slow under software rendering (theater.md, "The speaker's light"); the double dispose found in PR #196 (`LightGlow.onRemove`) is tested against | repo, isaqb S6 |
| 8 | Writer | The menu grows from `effects.json` (`effectMenuCap` raised as far as the shipped menu needs, the request stays within 22,000); one sentence in the effect line: a figure's own shadow comes by itself from a placed light; `shadow:looming` for a big shadow of a role (also before it comes in), `shadow:passing` for one sweeping across, `shadow:area` for a dark patch, `shadow:none` for no shadow. LLM format stays 3 | Plan A's round 4 changed instructions without a bump; the answer's schema does not change | ADR-0028 |
| 9 | Performance gate | Each new bench case's raster p90 within the same run's existing worst case (reference 18.3 ms) + 0.5 ms; otherwise the fallback (T7) | The constraint the coordinator set; the emulator's frame sync makes smaller differences noise | owner, repo |
| 10 | Passing shapes and plan B | Shapes are named (`bird`, `wings`, `cloud`, `blob`) and drawn by code now; plan B's `effect:`-tagged family figures can stand in by the same names later | The owner's direction: effects with sprites modifiable through tagged figures; nothing of plan B built here | owner |
| 11 | ADR | An amendment "Shadows" to ADR-0030 (cast shadows are a stage default derived from placed lights, not script steps; the category-level off-stage rule; the shadow renderers), not a new ADR | It extends ADR-0030's id design; no new structure or technology | isaqb S9 |
| 12 | Rounds | Job set JS16 (16 jobs, 10 on the local real set, 6 on made-up drawings, 8 not cuddly), both story models (Muse Ember 1.1 low, Haiku 5.5 low), arm `app`: round S1 (32 stories, ≤ 0.07 USD), one adjustment, round S2 (32 stories, ≤ 0.07 USD), and only if S2 misses a threshold one more adjustment and round S3 on the jobs it missed (≤ 0.04 USD), reserve 0.02 for repairs = **0.20 USD** (about 0.25 with tax); text only, `provider.data_collection: "deny"`; plus the 0-USD counts of T6 | The owner: everything checked against AI and real stories; Q3 (2026-12-24): "that's ok, you can go to 0.20$". The extra buys four sunny and directed-light jobs (the two levels need the writer to give a sun, sunny weather or a placed light) and a third round where it is needed. Plan A's rounds cost about 0.002 USD a story | owner |

## Tasks
Each task ends with a commit on the branch and an execution-notes line (CLAUDE.md "stays resumable"). The paid task
notes before it starts the key's usage (OpenRouter's key endpoint, never the key) and the cap, after it the usage, the
spend, the number of requests, that every request was text only with `data_collection: deny`, and that `git status`
shows no raw answer.

### T0 — Start
- Behaviour: branch `feat/shadows` from `origin/main` (with this plan's docs PR merged); record the baseline SHA,
  `theater_game.dart`'s line count, that `samples/real-set/` and `../kritzel-theater-evaldata/effects-round-2/round-3/`
  and `round-4/` exist, and the eval key's limit and usage (expected about 0.54 of 10 USD used).
- Check: `git log --oneline -3`; the key endpoint answers.
- Stop if: the real set is missing (ask the owner) or the key has less than 0.50 USD left.

### T1 — The rule (pure)
- Behaviour: `lib/features/theater/effects/domain/cast_shadow.dart` with the binding model and "Behaviour that binds"
  (light choice, falloff, owner and sky bodies, geometry, lift, top views, contact, forced and none, looming place),
  exported through the effects model entry the stage uses (`effects_model.dart` / `effects.dart`, with `show`).
- Paths: that file, the effects barrels, `test/features/theater/effects/cast_shadow_test.dart`.
- Check: `flutter test test/features/theater/effects`; tests: a lamp left of a figure shears its shadow right and a lamp
  right of it left; a visible sun gives a mild contact shadow nudged away from it, sunny weather alone one straight
  under the feet, a cloudy day without a sun none; a real light at the figure wins over the mild level; a nearer lamp wins over a farther stronger one by the falloff; the candle's own role casts none; a
  low sun gives a longer shadow than a point light above; daylight with only `scene` and no sun gives none, forced from `sky` a
  contact shadow; `none` beats auto; a lifted figure's shadow fades; a top view gets an offset only; no light → null.

### T2 — Script and writer rules
- Behaviour: `StageEffectStep.mayTargetOffStage` and the validation (a shadow effect's cast role may be off stage);
  `EffectIds.shadow`, `shadowPassing` and its burst length (`TimingDefaults.shadowPassing` 2.5 s, `isBurstEffect`); the
  writer's mapper keeps an off-stage `who` on a shadow effect as its target; `effectMenuCap` as Decision 8; the shadow
  sentence in `story_llm_instructions.dart`; LLM fixtures and request-size tests follow.
- Paths: `lib/features/stories/script/domain/{timeline_step,effect_id,script_validation,script_limits}.dart`,
  `lib/features/stories/writing/{domain/effect_menu_text,data/llm/story_llm_instructions,data/llm/effect_mapping}.dart`,
  tests under `test/features/stories/script/**` and `test/features/stories/writing/**`, `test/fixtures/stories/llm/`.
- Check: `flutter test test/features/stories`; tests: `shadow:looming` on an off-stage cast role validates, on an
  unknown role fails, `shadow:area` around an off-stage role validates (it plays at its region default), any other
  category's off-stage target still fails; `shadow:passing` takes 2.5 s in the timeline; the mapper keeps the off-stage
  target; the instructions plus the longest input stay within 22,000.

### T3 — Definitions
- Behaviour: Decision 6 in `assets/theater/looks/effects.json` (labels de/en, writer hints, aliases, settings,
  details, `replaces`, `plays`); `effectRenderers` += `castShadow` {`source`, `length`, `edge`, `off`},
  `loomingShadow` {`size`, `shape`}, `passingShadow` {`shape`, `height`}; the schema only if a new part parameter needs
  it (additive, version 1); the effects lab shows the new ids (it lists every id).
- Paths: `assets/theater/looks/effects.json`, `lib/features/theater/looks/**`, the schema, tests under
  `test/features/theater/looks/**`, `test/features/stories/script/effect_resolution_test.dart` if a resolution case
  needs the shipped file.
- Check: `flutter test test/features/theater/looks test/features/stories`; tests: every declared setting is read by a
  renderer (plan A's G4 test); "a big shadow of the cat on the wall" → `shadow:looming`; "shadow:passing bird" →
  shape bird; "Schatten huscht vorbei" → passing; "the vampire has no shadow" → `shadow:none`; `shadow:looming:huge`
  → size huge.

### T4 — Cast shadows on the stage
- Behaviour: `ShadowSilhouette` (`lib/features/theater/effects/presentation/shadow_silhouette.dart`: bakes a
  component's art once into a dark blurred image, draws it with a matrix and alpha, disposes once); `StageShadows`
  (`lib/features/theater/stage/presentation/stage_shadows.dart`): every frame, for each figure on stage, a
  `ShadowCaster` from its bounds, lift, orientation and light words, `castShadowOf` over `StageLighting.castLights()`,
  then the drawing; `force(target?, source?, length, edge)`, `suppress(target?)`, `endScene()`; `StageLighting` builds
  and holds `shadows`, gathers `castLights()` (read-only getters on `StageLights` for the time light's origin and the
  pooled sources, the drawn sun shown and the corner sun, on `LightingSteps` for beams and light effects with a placed source; the light effect records its
  source's centre where `StageEffectPlayer._light` plays it, and a `light:sun` from `scene` or `sky`; the weather
  `sunny` from `SceneLookLayer`'s look) and forwards the scene's begin; `StageEffectPlayer`
  plays `castShadow` parts on `lighting.shadows` and lets a shadow step with an off-stage target through
  (`mayTargetOffStage`); `TheaterGame` mounts `shadows` in the grade between the back effects and the figures and
  exposes `shadows` for tests (stay under 1,250 lines).
- Paths: those files, `lib/features/theater/stage/presentation/{stage_lighting,stage_lights,lighting_steps,stage_effect_player,theater_game}.dart`,
  `test/features/theater/stage/stage_shadows_test.dart`, `effect_player_test.dart`.
- Check: `flutter test test/features/theater`; tests: a sunset scene gives each figure a shadow away from the low sun; a
  dark room with a light effect from a point gives the near figure a shadow and the far one none; a dark room with a
  drawn lamp gives the figure near it a real shadow; a clear day with the corner sun gives mild shadows, a sunny day
  too, a cloudy day without a drawn sun none;
  `shadow:none` on one role removes only its shadow, an end brings it back; `shadow:cast` from `sky` gives contact
  shadows by day; a figure's transformation re-bakes its silhouette once and the old image is disposed once; removing
  the layer twice disposes nothing twice; screenshots at phone and tablet sizes in the execution notes for the tuning.

### T5 — Looming and passing
- Behaviour: `LoomingShadow` and `PassingShadow` (`lib/features/theater/effects/presentation/`, paper-cut paths for
  bird, wings, cloud, blob; a silhouette from `ShadowSilhouette`), placed and driven by `StageShadows.loom(...)` and
  `pass(...)` with `loomingOf`; `StageEffectPlayer` plays `loomingShadow` and `passingShadow` parts (looming lasting by
  target, at most two; passing a burst); reduced motion as bound.
- Paths: those files, `stage_shadows.dart`, `stage_effect_player.dart`, tests.
- Check: `flutter test test/features/theater`; tests: a looming shadow of an off-stage role appears with the cast
  figure's silhouette and ends with an `end`; a third looming ends the oldest; a passing bird crosses from the left in
  2.5 s and is gone; under reduced motion nothing moves; an unknown shape plays as a blob and is kept.

### T6 — How the default shows, measured for free ("Let's try that and see how it works out")
- Behaviour: `test/eval/shadow_casting_inventory.dart` (dry-run test on a made-up fixture) reads three sets and counts,
  per scene, which level the default gives (real, mild, none) and by which signal (low sun, moon, beam, light effect
  with a placed source, drawn lamp in the dark; drawn sun, corner sun alone, sun light effect, sunny weather), using
  T1's rule with the scene's look and the drawings' light findings where the set has them: (1) the sample pack 2
  stories and (2) the test stories (`test/fixtures/test_stories/`, committed, made-up drawings), (3) plan A's round-3
  and round-4 scripts from `../kritzel-theater-evaldata/effects-round-2/` (skips when absent; the drawings' lights are
  not in the scripts, so drawn lamps and drawn suns count apart as "if the drawing has one"); also the shadow ids and
  shadow stage wishes written. JSON to `build/shadow_inventory/`; counts only to `docs/evaluations/effect-words.md`
  ("Shadows"). Then screenshots on the local Android emulators (phone and tablet) of four sample-pack scenes, one per
  level and signal (a clear day with the corner sun, a sunny day, a sunset, a night or dark room with a light), and of
  two scenes of the owner's local demo pack (`samples/demo_pack/`, real drawings) through the developer player; all
  screenshots stay out of the repository (sample pack ones in `build/shadow_looks/`, real ones in
  `../kritzel-theater-evaldata/shadows/looks/`), and the PR lists them for the owner. Each tuning change of T1's
  numbers from the screenshots is an execution-notes line; the corner sun's weight is a question for after the owner's
  device check, not changed here.
- Check: the dry run passes; the counts are in the evaluation page; `git status` shows no raw answer and no screenshot.

### T7 — Frame time
- Behaviour: `LightsBench` gains a shadows round (`--dart-define=STORY_PLAYER_LIGHTS_BENCH=shadows`, log
  `SHADOWS_BENCH`, in "Measure all"): (1) a dark room with a light effect from a point and four figures casting; (2) a
  sunset with four figures walking; (3) a moonlit night with four figures and a moon beam; (4) a looming shadow of an
  off-stage role, a passing bird and three shadow areas; (5) worst: a dark room, a storm with hail, a candle light, six
  figures casting, a looming and a passing shadow, sparkles; (6) worst sunny: a sunny day with a drawn sun, six figures with mild shadows, a beam on one of them
  (a real shadow) and a passing bird. Measured on the Android tablet emulator (Pixel Tablet AVD,
  read-only boot, debug, as plan A's T9), with the existing worst case (the lights' worst) in the same run.
- Paths: `tool/story_player/**`, its tests, `docs/evaluations/effects.md` ("Shadows on the stage").
- Check: every case's raster p90 within the same run's worst case + 0.5 ms (Decision 9); numbers in the execution notes
  and the evaluation. Fallback if not: (a) bake at half resolution, (b) beyond four casting figures draw an oval contact
  shadow instead of the silhouette, re-measure after each.
- Stop if: still over after (a) and (b): report the numbers and stop for the owner (no further design change here).

### T8 — User-facing checks
- Behaviour: `integration_test/shadows_test.dart` on the sample pack (offline, as `effects_round_2_test.dart`): a
  code-built v6 show on the kitchen story's cast and stage with four scenes: a clear day with the corner sun (mild
  shadows under every figure); a dark room with a light effect from a
  point and two roles casting, then `shadow:none` on one; a sunset walk with long shadows and a bird passing; a moonlit
  night with the cat's looming shadow before it enters, then the cat entering; checkpoints with `pauseWhen` on
  `TheaterGame.shadows` (which roles cast, from which side, the looming and passing shapes present and gone); played in
  the theater's landscape and turned upright; screenshots `shadows-dark-room` and `shadows-sunset` (fresh image view).
  Widget test `test/features/theater/stage/stage_shadows_screen_test.dart`: the theater screen with a sunset scene at
  phone and tablet sizes, portrait and landscape, shows one cast shadow per figure inside the stage box.
- Check: the widget test passes; the integration file passes on the local Android emulators (Pixel 7 and Pixel
  Tablet); CI's Android jobs on the PR. No native or shader change, so iOS runs in the nightly job.

### T9 — Shadow rounds (paid, at most 0.20 USD)
- Behaviour: job set JS16 in `effect_structure_eval.dart` (labels: the shadow kind asked, `looming` / `passing` /
  `cast` / `none` / `area` / not asked, an off-stage looming role, the passing shape, the placed light a cast shadow
  needs): a monster's shadow on the wall before it comes in, a thief's shadow passing the window at night, a ghost's
  shadow, a vampire without a shadow, a candle in a cellar with two figures, a dark corner (not cuddly); a shadow play
  with hands, a bird's shadow over a picnic, a sunset walk with long shadows, a moonlit dance, a cloud's shadow over the
  meadow, and one control job without any shadow wish; plus four for the two levels: a sunny beach day and a hot
  desert noon (the writer should give a sun, sunny weather or a `light:sun`), a torch beam in a cave and a flashlight
  after the lights go out (a beam or a light with a placed source); 10 on the local real set (`KRITZEL_PHOTOS_DIR`),
  6 on made-up photos (JS16). Dry run first (0 USD).
  - **Round S1** (≤ 0.07 USD): 32 stories. Scores per model: well-formed, exact or trimmed, shadow kind right, the
    looming role off stage where asked, the passing shape, a placed light present where cast shadows were asked, a
    visible sun or sunny weather where a sunny scene was asked,
    shadow stage wishes, shadow ids where none was asked, valid after repair, unread tails; the request size.
  - **Round S2** (≤ 0.07 USD): one adjustment by S1's misses (instructions, aliases, details or menu wording; each change
    an execution-notes line, tests follow), then JS16 again.
  - **Round S3** (≤ 0.04 USD, only if S2 misses a threshold): one more adjustment, then only the jobs behind the miss.
  - Thresholds (round S2): well-formed ≥ 95 %, exact or trimmed ≥ 85 %, shadow kind right ≥ 75 %, a placed light where
    cast shadows were asked ≥ 75 %, a visible sun or sunny weather where a sunny scene was asked ≥ 75 %, shadow stage wishes ≤ 1 per model, shadow ids where none was asked ≤ 1 per model,
    valid after repair ≥ 98 %. A miss after the last round is listed in the PR and in `TASKS.md` with its numbers.
  - Raw answers only in `../kritzel-theater-evaldata/shadows/round-<n>/`; counts to `docs/evaluations/effect-words.md`
    ("Shadow rounds"); never a story sentence, title or figure name; real photos by place (`real:1` …).
- Check: spend and privacy lines in the execution notes; `git status` shows no raw answer.
- Stop if: a round would pass its cap plus the unspent caps before it, or the total would pass 0.20 USD.

### T10 — Documentation
- Behaviour: ADR-0030 amendment "Shadows" (Decision 11) and the ADR index; `docs/modules/theater.md` ("Lights": a
  "Shadows" part with the rule, the drawing order and `StageShadows`; "Effects": the shadow renderers; "Image
  lifecycle": the baked silhouettes; the parts table: the new files); `docs/modules/stories.md` (the off-stage rule, the
  burst, the writer's shadow sentence and the menu cap); `docs/glossary.md` ("Cast shadow", "Looming shadow", "Passing
  shadow" beside "Shadow area"); `docs/effects-catalog.md` (the generated tables from `effects.json`, the two Wanted
  rows moved to "What exists" with code paths); `docs/evaluations/effects.md` (T7) and `effect-words.md` (T6, T9);
  `FIRST_DRAFT.md` (the shadows line marked built); `TASKS.md` (the line ticked, follow-ups); `docs/log.md`;
  `document-with-okf` as an impact check.
- Check: the OKF validator passes; `python3 scripts/check_boundaries.py` passes.

### T11 — Gates and delivery
- Behaviour: all gates of CLAUDE.md "Build & test"; the line counts of `theater_game.dart`, `theater/stage`,
  `theater/effects` in the execution notes; `/code-review` at medium on the branch, confirmed findings fixed; push, PR
  (pr-summary, head-commit links, the bench numbers, the rounds' numbers and spend, pending device checks), Android CI
  green; then as CLAUDE.md's single-plan pipeline says (merge with a merge commit by the session or the coordinator,
  as the launch message says; cleanup; the `Done` line).
- Check: the PR's checks pass.

## Verification
- Local gates (T11): `flutter pub get`, `dart run build_runner build` (no drift change expected), `dart format
  --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`, `flutter test`,
  `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the OKF validator
  (`/Users/patric.sherif/private/development/kritzel-theater/.venv/bin/python
  /Users/patric.sherif/private/development/kritzel-theater/.claude/skills/validate/scripts/okf_validate.py docs`).
- Acceptance → checks: real shadows from real lights, mild ones by a visible sun or sunny weather, none otherwise (T1,
  T4 tests; T6 counts and screenshots); direction and length (T1); `shadow:cast`/`none`
  (T4); looming off stage and passing (T2, T5); definitions and aliases (T3); writers use the ids (T9 thresholds);
  frame time (T7); the user-facing flow at phone and tablet sizes (T8); old stories still play (the full `flutter
  test`, the test stories' test).
- Deferred, the owner's real-device checks (listed as pending in the PR): on the iPad and an Android phone with a
  developer build (`python3 scripts/dev_build.py run`): the effects lab's shadow chips and "Measure all" with the
  shadows bench (numbers into `docs/evaluations/effects.md`); the T8 show (shadows in the dark room point the right
  way, long at sunset, the cat's looming shadow, the bird); mild shadows on a clear and a sunny day (whether the
  corner sun should keep counting, T6's counts beside it); a few test stories with sunsets and nights (Settings →
  Developer → "Load test stories"); whether shadows look right while figures hop, float and walk; smoothness.

## Authority
Repository edits to the paths in the tasks, adjacent tests and generated files; the local checks above; reading the
owner's `samples/real-set/` and `../kritzel-theater-evaldata/effects-round-2/` read-only; raw output to
`../kritzel-theater-evaldata/shadows/` and `build/`. Agreed extensions (with the owner's approval of this revision):
OpenRouter calls with the eval key in T9 only, text only, `data_collection: deny`, at most 0.20 USD in total and each
round within its cap; git branch, commits, push, one PR and its merge as CLAUDE.md's single-plan pipeline and the
launch message say. No new dependency, no repository setting, nothing from `samples/` or the evaldata folder committed.
Blocking questions: none (the owner answered all three on 2026-12-24).

## Architecture check
`isaqb-software-architect` in planning mode on revision 1 (2026-12-24, nothing written): no new module, part or module
dependency, no cycle, no data moving; the new files sit in existing parts (`effects` domain and presentation, `stage`
presentation) along `parts.theater`; the boundary check and the level-2 diagrams stay as they are. Findings, all folded
in:
- **S1 (medium)** the off-stage rule in two places (a script rule and a theater definition flag) would drift: one
  predicate `StageEffectStep.mayTargetOffStage` in `stories/script`, read by validation and the stage (Decision 4).
- **S2 (medium)** the default must not leak into stories: cast shadows are a stage rule derived from placed lights; the
  mapper writes no `shadow:cast` for a light; the rule is pure in `effects/domain` (Decision 3).
- **S3 (low)** `StageShadows` reads three sources of light: `StageLighting.castLights()` gathers them through read-only
  getters; lights never read shadows; `StageEffectPlayer` reaches shadows only for the shadow renderers (Decision 5).
- **S4 (low)** `theater_game.dart` at 1,215 of 1,250: only the mount and a getter there (T4).
- **S5 (low)** relaxing a validation rule changes what a v6 reader accepts: acceptable because no released build reads
  v6 (no beta, no `.story` export); recorded in the ADR-0030 amendment, so `.story` export later checks it (Decision 4).
- **S6 (low)** baked silhouettes are images with an owner: `StageShadows` owns and disposes each once; theater.md's
  "Image lifecycle" says so; a test removes the layer twice (Decision 7, T4).
- **S7 (low)** `effectRenderers` must name every setting the new definitions declare, or plan A's G4 test fails (T3).
- **S8 (low)** passing shapes as names keep plan B's door open without building it (Decision 10).
- **S9 (low)** an amendment to ADR-0030, not a new ADR: no new structure or technology (Decision 11).

## The owner's answers (2026-12-24, verbatim; binding)
On revision 1's three questions (1 drawn lamps in the dark, 2 daylight, 3 the AI cap):
> 1. yes
> 2. When we have a sun that actually produces light or a direct light source we should have shadows. also potentially
> in very sunny weather etc. I think when a sun is visible, mild shadows under the feet , like shadows:cast sound slike,
> is good. When there is an actuall lightsource that lights the scene or especially directed light, then we should
> have real shadows. Let's try that and see how it works out.
> 3. that's ok, you can go to 0.20$ .
> Go ahead

Applied in revision 2: Q1 in Outcome 1 and "Behaviour that binds" (drawn lamps, candles, fires and windows that pool in
the dark cast real shadows); Q2 as the two levels (Outcome 1, Decision 1, the mild level in "Behaviour that binds", T1,
T4, T6's counts and screenshots, T7's sunny worst case, T8's clear-day scene, the deferred device check); Q3 as
Decision 12 and T9 (cap 0.20 USD, JS16, an optional round S3). No open questions remain.

## Review
Revision 1 — self-review done (stranger test: paths checked against `ab433952`, the diagram against the tasks);
checked with `isaqb-software-architect` in planning mode (S1–S9 folded in); submitted for the owner's approval
(PR #197).
Revision 2 (2026-12-24) — the owner's answers applied (above); no structural change (the mild level is part of the same
pure rule in `effects/domain/cast_shadow.dart` and reads only what `StageLights` and the scene look already know), so
S1–S9 stand; self-review done.
Approved by the owner on 2026-12-24 ("Go ahead"), with Q1 "yes", Q2 the two-level default (mild shadows under the feet
when a sun is visible or the weather is very sunny, real shadows from a real or directed light; "Let's try that and see
how it works out") and Q3 the cap 0.20 USD.

## Execution notes (nonbinding)
- Pre-existing changes at start (2026-12-24): none (working tree clean on `feat/shadows` at `01d4d512`, = `origin/main` with this plan's docs PR #197). Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session (launch message).
- T0 done: baseline `01d4d512` (plan baseline `ab433952` + the plan's docs PR); `theater_game.dart` 1,215 lines; `samples/real-set/` and `../kritzel-theater-evaldata/effects-round-2/round-3/` and `round-4/` exist; eval key limit 10 USD, usage 0.5383 (9.46 left). Cap for this plan 0.20 USD.
- T1 done: `theater/effects/domain/cast_shadow.dart` (`castShadowOf`, `effectiveAt`, `mildSunOf`, `loomingOf`, `ShadowTuning` with every number), exported through `effects_model.dart` and `effects.dart`; 19 tests in `cast_shadow_test.dart` (effects tests 168 pass). Deviations from the binding model (additive): `CastLight` carries a beam's lit ellipse (`lit`: the figures inside it cast, Behaviour that binds) and a `castLight(...)` helper with defaults; `CastShadow` carries `widen` (a lifted figure's shadow is wider) and `mild` (the level, for drawing and counting); a forced shadow from a placed light outside the list has `light: -1` like the contact shadow. Shadow geometry: the silhouette is mirrored below the foot line (toward the viewer: the lights stand in the backdrop), squashed, and sheared by x per y in stage space, so the tip lies on the ray from the light through the feet.
- T2 done: `StageEffectStep.mayTargetOffStage` (category `shadow`) read by the validation (an off-stage cast role validates, an unknown role fails, other categories still `roleNotOnStage`); `EffectIds.shadow`, `EffectIds.shadowPassing`, `TimingDefaults.shadowPassing` 2.5 s, `isBurstEffect`; the mapper already kept an off-stage `who` as the target (test added); the shadow sentence in the effect line of `story_llm_instructions.dart` (+273 characters, the longest instructions 9,809; + 12,000 input within 22,000, tested); `effectMenuCap` 1,100 → 1,250 (the shipped menu 1,215 with T3's ids). Stories, writing, script and looks tests pass (387 in the touched folders).
- T3 done: `effects.json` + `shadow:cast` (renderer `castShadow`; settings `source`, `length`, `edge`; details `long`, `short`), `shadow:none` (`castShadow` with `off: true`; both `replaces: shadow:cast`), `shadow:looming` (`loomingShadow`; `size` big/huge, `shape`; details `big`, `huge`), `shadow:passing` (`passingShadow`, `lasting: false`, `seconds` 2.5; `shape`, `height`; details bird, wings, cloud, blob), labels de/en, writer hints, aliases (silhouette, Schattenriss, big shadow, shadow on the wall, Schattenspiel → looming; flits past, huscht vorbei → passing; long shadows → cast; no shadow, ohne Schatten → none); `effectRenderers` gains the three renderers. No schema change (a part's extra parameter is already allowed). The category default stays `shadow:area`. Decision: `shadow:looming`'s `shape` also lists `figure` (a role's silhouette is the default with a target). The effects lab lists the new ids by itself. Tests: the resolutions of T3's list (a new test in `effect_definitions_test.dart`), the G4 test (every declared setting read) passes.
- T4 done: `ShadowSilhouette` (`effects/presentation/shadow_silhouette.dart`: bakes an art, sprite or path once into a black blurred image ≤ 256 px, drawn with one matrix and an alpha, disposed once) and `StageShadows` (`stage/presentation/stage_shadows.dart`, in the grade after the back effects at priority −1, under the figures; casts in a child layer so T5's looming shadows lie under and passing ones over them): per frame a `ShadowCaster` per figure, `castShadowOf` over `StageLighting.castLights()` (= `LightingSteps.castLights`: the light step's directed light and light-effect beams with their lit ellipse, light effects with a placed source or a point recorded by `StageEffectPlayer._light` through `effectWash(cast:)`, a `light:sun` from `scene`/`sky` as the mild sun; + `StageLights.castLights()`: the time's low sun or moon, drawn sources and glowing cast figures keeping a pool in the dark, the mild sun from a drawn sun shown, the corner sun or sunny weather); `force`/`suppress`/`endScene`; `StageEffectPlayer` plays `castShadow` parts and lets shadow steps with an off-stage target through; `StageLighting.begin()` forwards the scene's begin; `TheaterGame` mounts it and exposes `shadows` (1,215 → 1,219 lines). Silhouettes bake in `update` (not while drawing), are released when a figure leaves (a transformation's old figure), at the scene's end and on removal (twice is safe). Tuning and decisions: `reachPerRadius` 2.5 → 4 (2.5 reached only a figure inside the pool); a light effect's cast reach is its glow wash's radius (its `pool` shape: the pool radius) × 4; the corner sun counts only while the weather's sun glow ≥ 0.75 (`ShadowTuning.minCornerSunGlow`: the code keeps the corner sun on cloudy and foggy days at sun glow 0.6, which the plan assumed hidden; the plan's "a cloudy day without a drawn sun: none" holds); `FigureComponent.artComponent` getter added (the silhouette's source). Render check of the geometry on code-built scenes (sunset, clear day, drawn lamp, point light) to `build/shadow_looks/t4-*.png` (not committed); device screenshots follow in T6. Tests: `stage_shadows_test.dart` (7) and a plan-key test in `effect_player_test.dart`; theater tests pass.
- T5 done: `LoomingShadow` and `PassingShadow` (`effects/presentation/shadow_shapes.dart`, with the paper-cut paths bird, wings, cloud, blob); `StageShadows.loom` (a role's silhouette from its figure on stage, its sprite off stage, else the placeholder's card; or a shape; `size` big 1.8 / huge 2.6; off stage at the step's point, else on the side of the role's first enter in the scene (`StageShadows.enterSideOf` over the scene's steps, which `TheaterGame` hands the player: 1,220 lines), else the middle; away from the strongest placed light; follows the role once it is on stage; at most two, a third ends the oldest) and `pass` (from the step's side, default left; heights 0.2/0.45/0.75; the step's length, default 2.5 s; a bird and wings flap; an unknown shape plays a blob, the step keeps its word); `StageEffectPlayer` plays `loomingShadow` (lasting by target) and `passingShadow` (burst); alpha soft 0.3 / normal 0.45 / strong 0.6; reduced motion: looming without growth and sway (fades in), passing still in the middle fading in and out. Each owns and releases its silhouette once (on removal, at the scene's end). Tests: 4 more in `stage_shadows_test.dart` (11 pass).
- T6 counted: `test/eval/shadow_casting_inventory.dart` + dry run (`shadow_casting_inventory_test.dart`: a code-built made-up story and the committed sets; the full run with `KRITZEL_SHADOW_INVENTORY=1`); real/mild/none per set: sample pack 2 22/34/12 of 68 scenes, test stories 13/26/10 of 49, round 3 57/31/30 of 118, round 4 61/29/24 of 114; mild by the corner sun alone 16/11/19/17; counts in `effect-words.md` ("Shadows"). Deviation: the made-up fixture is built in code (no new JSON fixture), the same check. Screenshots follow with T8's emulator runs.
- T7 done: `LightsBench(shadows: true)` (`STORY_PLAYER_LIGHTS_BENCH=shadows`, `SHADOWS_BENCH`, in "Measure all"; six cases, a test keeps the show valid). Pixel Tablet AVD, read-only boot, debug, shadows / lights / shadows in one boot: the cases' raster p90 17.1–17.9 ms (run 1: 17.1–17.8, run 2: 17.1–17.9), build p90 1.4–2.8 ms; the lights' worst in the same boot 18.0 ms (its night strong 18.3), so every case stays within 18.5 ms; no fallback needed. Numbers in `effects.md` ("Shadows on the stage"). Deviation: the sixth figure is a second role on the demo fox's art (`wolf`, also the off-stage looming role) as the demo set has five cut-outs.
- T8 done: `integration_test/shadows_test.dart` (a code-built v6 show on the sample pack's kitchen: a clear day with mild shadows under every figure by the corner sun; the dark kitchen with a lamp's light from a point, real shadows of the child and the cake, then `shadow:none` on the cake; a sunset walk with long shadows away from the low sun and a bird passing; a moonlit night with the cat's shadow looming off stage before it enters; landscape and upright; screenshots `shadows-clear-day`, `shadows-dark-room`, `shadows-sunset`, `shadows-moonlit`) passed on the local Pixel Tablet and Pixel 7 emulators (read-only boots; 12 checkpoints each); `test/features/theater/stage/stage_shadows_screen_test.dart` (a sunset with three figures at phone and tablet sizes, portrait and landscape: one real shadow per figure from the low sun, the stage in its 16:9 box) 4 pass. Deviations: the integration test takes four screenshots (the plan named two) so the T6 looks of the sample pack come from it (the moonlit night stands in for the plan's "sunny day"); the dark room's light comes from a point at the child's chest with the default glow shape, which leaves the floor dark, so its shadows are faint on the screenshot (they lie under the darkness; a pool-shaped light keeps the floor lit): noted for the owner's check and as a follow-up.
- T9 round S1 (2026-12-24): JS16 × Muse Ember 1.1 low and Haiku 5.5 low, arm app, text only with `provider.data_collection: "deny"` (the app's gateway), real-set jobs with `KRITZEL_PHOTOS_DIR` on the local real set; 32 stories, 0.0600 USD by the key's usage (0.538 → 0.598; the records sum 0.0647); raw answers only in `../kritzel-theater-evaldata/shadows/round-1/`. Per model (Haiku / Muse): well-formed 100 / 100 %, exact or trimmed 100 / 100 %, shadow kind right 81.8 / 90.9 %, looming role off stage 1/1 / 1/1, passing shape 2/2 / 1/2, a light for cast shadows 50 / 100 % (Haiku: no lamp in the hand play, a moon from the scene, a flashlight without a source), sunny 100 / 100 %, shadow stage wishes 8 / 9 (they repeat the shadow effects), shadow ids where none was asked 0 / 0, valid after repair 100 / 93.8 % (one Muse story with a placement scale out of range, not a shadow), unread tails 6 / 14 (Muse writes `source:`, `edge:`, `region:` on looming and passing, which don't declare them). Misses against S2's thresholds: shadow stage wishes, a light for cast shadows (Haiku), valid after repair (Muse). Adjustment for S2 (one, instructions only): the shadow sentence now says figures cast shadows by themselves from a placed light (not scene or sky), at evening and by moonlight, and "No shadows in the stageWish."; shortened so the longest instructions with the largest input stay within the gateway's 22,000 (21,999).
- T9 round S2 (2026-12-24): JS16 again on the adjusted writer, 32 stories, 0.0590 USD by the key (0.598 → 0.657; records 0.0589), raw answers in `../kritzel-theater-evaldata/shadows/round-2/`. Per model (Haiku / Muse): well-formed 100 / 90 % (Muse copied the sentence's `shadow:looming:` colon into three ids), exact or trimmed 100 / 90 %, shadow kind right 63.6 / 90.9 %, looming role off stage 1/1 / 0/1, passing shape 1/2 / 2/2, a light for cast shadows 66.7 / 100 %, sunny 100 / 100 %, shadow stage wishes 2 / 2 (from 8 / 9; two are the hand play's animal shapes, which the stage can't draw), shadow ids where none was asked 0 / 0, valid after repair 100 / 100 %, unread tails 4 / 14. Misses: well-formed (Muse), shadow kind right and a light for cast shadows (Haiku: a candle without a source, no `shadow:none` for the vampire, an area for the cloud, a looming for the dark corner), shadow stage wishes. Adjustment for S3 (one, instructions only, same length budget): the sentence names the shadow ids without a colon after them ("shadow:looming is …"), says who is the role, and that the light needs a lightsource or a role; "at evening and by moonlight" dropped for room (the low sun and the moon come from the scene's time anyway).
- T9 round S3 (2026-12-24): the seven jobs behind S2's misses (candle cellar, hand play, vampire, dark corner, monster wall, ghost, cloud) × both models, 14 stories, 0.0308 USD by the key (0.657 → 0.688; records 0.0262), raw answers in `../kritzel-theater-evaldata/shadows/round-3/` (and S2 with S3's reruns in `merged-2-3/`). S2 with S3's reruns (Haiku / Muse): well-formed 100 / 100 %, exact or trimmed 100 / 100 %, shadow kind right 81.8 / 90.9 %, a light for cast shadows 83.3 / 100 %, sunny 100 / 100 %, shadow stage wishes 1 / 2, shadow ids where none was asked 0 / 0, valid after repair 100 / 100 %. One miss after the last round: Muse's 2 shadow stage wishes (listed in TASKS.md and the PR). Total AI spend of the plan: 0.1498 USD (key usage 0.538 → 0.688) of 0.20. Privacy: text only, `data_collection: deny`, raw answers only outside the repository; the committed page carries counts only. Counts in `effect-words.md` ("Shadow rounds").
- T11 line counts (hand-written `.dart`, `*.g.dart` left out): `theater_game.dart` 1,220 (1,215 on main); `theater/stage` 9,747 (8,992 on main; past the revisit mark of about 9,000: a TASKS.md follow-up for the part `lighting`), `theater/effects` 8,521, `theater` 21,176. Gates so far: format (987 files, 0 changed), analyze clean, SPDX 0 missing, boundaries 0 violations (a T4/T5 import of the effects part's internals fixed: the shadow files are now exported from `effects/effects.dart`), licenses ok, build_runner no change, OKF conformant.
- T11 /code-review (medium, main...feat/shadows): 5 findings. Fixed (4): a fourth shadow area ended a `shadow:none` or a looming shadow (the cap counts only `shadow:area@` keys now); an end of `shadow:none` ended a `shadow:cast` on every figure (they share their key; an end matches a cast-shadow part by its id only); a forced shadow from a role's own light (`shadow:cast` with `lightsource:<role>`) gave that role a shadow from it (now the auto rule or a contact shadow); a passing shadow written "right" came from the left (the mapper turns the writer's side, where it comes from, into the opposite direction; the script's `direction` stays "where it goes"). Tests for each (effect_player_test 2, cast_shadow_test 1, story_llm_format_test 1). Not fixed (1, as planned): an off-stage role on `shadow:area` or bare `shadow` validates and plays at the area's region default; the approved plan's Decision 4 and its T2 test ask exactly that (listed in the PR). Real-drawing looks on the local demo pack (screenshots only in `../kritzel-theater-evaldata/shadows/looks/tablet/`, not committed): the meadow sunset's long shadows reach far to the left, past the drawing's edge; the lit room's figures stay in the dark outside a glow light from a point (the T8 follow-up): both for the owner's device check.
- T11 gates on the final state: format (966 files, 0 changed), analyze clean, full `flutter test` 4,205 passed, 26 skipped, 1 failed (the new passing-shadow test, read while it was being written; it and stories, theater, eval, tool and architecture pass on a rerun: 2,130 passed, 25 skipped), boundaries 0, SPDX 0, licenses ok, build_runner no change, OKF conformant. Intent: push `feat/shadows` and open the PR.
- Intent: open the PR for `feat/shadows` (head d367e421).
- PR opened: https://github.com/AlSherif/kritzel-theater/pull/198 (head d367e421).
- CI on head d367e421 green: CI run 51617792502 (checks pass), Platform run 51617792331 (android-build, android-test phone 1–3/3 and tablet 1–3/3, platform pass; iOS skipped on PRs), CLA 51617792420 pass. Not merged (the coordinator merges); these notes commits stay local (no notes-only push on a green head).
- Done: merged as PR #198 (merge commit e41f17d3) on 2026-12-24 by the coordinator; CI and Platform green at d367e421; 0.1498 of 0.20 USD spent. Not to be resumed.
