---
type: Plan
title: "M4 · Single plan · Effects round 2: words, lights, weather and changes of light"
description: "The owner's effects round 2 (2026-12-23), built on the effect wishes evaluation of 1,041 kept writer answers: one open effect vocabulary of tag-style ids (category:word) with German and English aliases in the theater's definitions, unknown ids played as the nearest known one of their family and reported; settings as words after the id, and the step's strength, place, side, length and colour finally reach the stage; a warm light from a source (candle, fire, lamp, sun, moon, or the virtual sources scene and sky) that keeps the stage bright; the figure tag category light becomes lightsource; changes of light within a scene (day-to-night, night-to-day, sunset, sunrise) and the cover colours day and sunset; five storms with accurate bilingual aliases; falling leaves, float, peek, a move along an arc and a roll; yellow, orange and a colourful palette. Story format v6 with migration, ADR-0030, the writer's LLM format 3, a live writer check of real use (up to 0.15 USD, after the owner's eval-key top-up)."
tags: [plan, effects, lights, weather, transitions, vocabulary, format, writer, theater, stories, resources, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T18:00:00Z }
contract_version: 3
plan_id: effects-round-2
milestone: M4
batch: "Single plan"
revision: 1
mode: detailed
baseline: 7da9a92fde694ff77033c198acbe67cd431b1ad8
---
# M4 · Single plan · Effects round 2: words, lights, weather and changes of light

Ticket: none. Sources: the owner's request and answers of 2026-12-23 (recorded verbatim in `FIRST_DRAFT.md`,
"Effects round 2: open vocabulary, light sources, changes of light, storms, pieces and props"), the effect wishes
evaluation (0 USD, 1,041 kept writer answers, counts in the [effects catalog](../effects-catalog.md)), and the
[effects catalog](../effects-catalog.md) (what exists, what is wanted). Pieces and props (the owner's point 1 and
answer 5) are plan B, not planned in detail here (`TASKS.md`).

Mode **detailed**: the persisted story format changes (v6 with a migration), a tag category is renamed, the writer's
LLM format changes, a port gains an operation and a new ADR settles the open effect vocabulary. No new module, part or
module dependency; no data moves between modules. **Size: L** (13 tasks; the format, the vocabulary and the renderers
belong together, see Q4); up to 0.15 USD (T10 only).

**Milestone M4, single plan** (CLAUDE.md "Plan names"): the work extends M4's story generation, the batch "Lighting &
looks" and the writer (its task line sits under M4 after the review fixes), and it runs before the M5 batch. It is
not an M5 task like replace-real-drawings, which belongs to the beta preparation.

**When and where:** after replace-real-drawings, its history rewrite and the three review-fix plans
(review-fixes-lighting-looks → story-maker-part → editor-scene-looks), before the M5 batch "Easy AI access & content
safety". Worktree `../kritzel-theater-next`, branch `feat/effects-round-2` from `origin/main`. The baseline above
predates all four plans; see "Adapting to what came before".

## Outcome and scope
1. **One open effect vocabulary.** Every stage and figure effect is an `EffectId` of the form `category:word`
   (`weather:thunderstorm`, `light:candle`, `transition:sunset`, `figure:fall-over`), defined in the theater's
   definitions with labels, a writer hint, German and English aliases and named settings. A new effect is a definition
   (plus renderer code only when no existing renderer fits). An unknown well-formed id is kept and stored, played as
   the nearest known id of its category, and reported as an AI wish (ADR-0029); an unknown category is kept and not
   played. Nothing the writer wrote is dropped.
2. **Parameters reach the stage.** The writer's `strength`, `x`/`y`, `side`, `seconds`, `to` and colour words set the
   stored step's strength, point, direction, length and colour for every effect (today all play at 0.6 with no place,
   direction or length). Settings beyond the step's fields are words after the id in the step's text
   (`light:candle shape:pool flicker:soft warm`), as the scene look already reads them (owner, answer 4). Strength
   picks a weather variant when none is named (rain soft → drizzle, strong → downpour).
3. **Warm light from a source.** One light effect, `light:<preset>` (`warm`, `candle`, `fire`, `lamp`, `sun`,
   `moon`), with the settings `source`, `shape` (`wash`, `pool`, `glow`, `beam`), `tint`, `flicker` and strength. It
   adds light and never darkens the stage; darkness comes only from a night time or `transition:day-to-night`. The old
   stage effect `light` becomes `light:warm`.
4. **Light source tags.** The figure tag category `light:` becomes `lightsource:` (same words: sun, moon, star, lamp,
   candle, fire, window, rainbow, magic, other_light); the old id is read as the new one. A light effect's `source`
   is a tagged light source of the scene (by word and place among those of its word), a role or figure, or a virtual
   source: `scene` (ambient, the default) or `sky` (from above). No `lightsource:background` (Decision 9, Q1).
5. **Changes of light within a scene.** `transition:day-to-night`, `transition:night-to-day`, `transition:sunset`
   (day → sunset colours → night) and `transition:sunrise` (night → sunrise colours → day) change the scene's colours
   and lighting over their length while the scene plays on. Writer words map to them by aliases (night falls / es wird
   Nacht; evening, dusk / Abend; morning, dawn / Morgen). Scene changes get the cover colours `day` and `sunset`. The
   time ids of the scene look get aliases (evening → `sunset`, morning → `sunrise`, moonlight → `moonlitNight`). The
   alias tables are checked first against the kept real stories (T1).
6. **Storms.** `weather:strong-wind`, `weather:thunderstorm`, `weather:rainstorm`, `weather:snowstorm`,
   `weather:hailstorm`, each a composite of existing renderers (plus a hail stream), with semantically accurate
   aliases: Sturm, gale, Orkan → strong wind; Gewitter → thunderstorm; Schneesturm, blizzard → snowstorm; a bare
   "storm" is a strong wind with dark clouds, a thunderstorm only with lightning or thunder words.
7. **Small new effects.** `weather:falling-leaves`, `figure:float` (hovers; with a side it drifts away), a peek (an
   `enter` that comes partly in from a side and goes back; the role stays off stage), a move along an arc and a roll, `magic:hearts`, `magic:fireflies`, `magic:confetti`, `magic:rising-stars`; the
   colour words `yellow`, `orange` and `colourful` (a many-colour palette) for glows, light tints and particles;
   `wiggle` accepted as an effect word.
8. **Proof of real use.** A live writer check with the new vocabulary counts the use of every id, alias and setting
   (T10, up to 0.15 USD, after the owner's eval-key top-up).
9. **Documentation.** ADR-0030, the ADR-0022 amendment "v6", the effects catalog moved to the new state, the module
   pages, `TASKS.md`, `docs/log.md`.

**Out of scope:** plan B's pieces and props (`effect:`, `prop:`, `prop-set:` tags, the Effects and Props tabs, a
family's piece replacing a built-in sprite, prop steps show / appear / vanish / open, the AI scan setting those tags);
the later spike "How models use effects, props and lights"; a friendly shadow, snow on the ground, light trails, glow
motion on glow steps, sounds and expressions (catalog: "idea"); uploaded effect definitions (the extensibility spike);
renaming the AI scan's answer key (Decision 9, Q2); a new step kind besides the ones listed (none is added: the light
effect, the changes of light and the storms are stage effects).

## Repository and architecture
**Evidence at the baseline** (adapt per the next section):
- Script model: `lib/features/stories/script/domain/timeline_step.dart` (`StageEffectStep(kind, target, intensity,
  colour, at, direction, duration, variant)`, `StageEffectEnd(kind)`, `StageEffectKind` (10 values, `lasting`,
  `isLight`), `FigureEffectStep(role, kind, strength, direction, duration)`, `FigureEffectKind` (11 values,
  `keepsPose`, own durations), `MoveStep`, `LightStep`, `GlowStep`), `lighting.dart` (`LightTarget`: role, point,
  light source by word and index, figure), `look_id.dart` (`LookId`, lower camel with one dot), `look_vocabulary.dart`
  (`LookVocabulary.entries(LookAxis)`, `LookEntry`), `backdrop.dart` (`Change`, `ChangeColour {black, night, paper}`),
  `script_validation.dart:545–568` (sparkle-only target, burst kinds), `script_length.dart:65`, `script_limits.dart`
  (`defaultEffectStrength` 0.6, `TimingDefaults.sparkle` 2.4 s, `thunder` 1 s, `effectFade` 1 s).
- Storage: `lib/features/stories/library/data/story_format_json.dart:18` (`storyFormatVersion = 5`),
  `story_format_reader.dart:29–41, 417–453` (`figureEffect`, `stageEffect`, `stageEffectEnd` read by `enumValue`),
  `story_format_writer.dart:281–318`, `story_format_lighting_{reader,writer}.dart` (`light` step),
  `story_format_migrations.dart` (`_V4ToV5`), `schema/story.v5.schema.json`, fixtures `test/fixtures/stories/v1`–`v5`,
  the committed test stories `test/fixtures/test_stories/` (ADR-0029: a CI test keeps them loadable).
- Writer: `lib/features/stories/writing/data/llm/story_llm_format.dart` (`storyLlmFormatVersion = 2`,
  `stageEffectWords`, `figureEffectWords`, `stageEffectOf`, `lastingEffectsIn`, `stageEffectEndsOf`,
  `figureEffectOf`), `story_llm_mapping.dart:520–590` (the `effect` and `end` actions: only the kind is kept),
  `staging_format.dart` (`stagingInstructions`, `lightKindWords`, `stepStrengths`, transition colours),
  `staging_mapping.dart` (`_strength`, the `light` action → `LightStep`), `story_llm_instructions.dart`. AI wishes:
  `lib/features/stories/ai_wishes/domain/ai_wish.dart` (`AiWishKind`, an open extension type).
- Tags: `lib/features/resources/domain/tag_set.dart` (`TagCategory.light`, `.glow`, `lightCategories`, the fixed
  words), its readers in `drawings` (`drawing_analysis.dart:213–218`, `drawing_lights.dart`,
  `ai_scan/presentation/light_fields.dart`, `ai_labels.dart`), `stories/stage_sets/data/library_light_lookup.dart`,
  `theater/performance/presentation/stage_theater_images.dart:105`; labels `tagCategoryLight` in
  `lib/core/l10n/app_{en,de}.arb`. The scan's prompt (`drawings/ai_scan/data/ai/scan_request.dart:103`) and answer
  schema take the category ids as keys.
- Theater: definitions `assets/theater/looks/{times,weathers,moods,seasons,variants,toolkit}.json`
  (`looks/data/schema/looks.v1.schema.json`), the part `looks` (`look_definition.dart`, `look_catalog.dart`,
  `look_codec.dart`, `resolve_scene_look.dart`, `theater_look_vocabulary.dart`); `effects/domain/effect_look.dart`
  (`EffectKind`, `EffectLook` with intensity, palette, duration, direction, point), `effect_rules.dart`
  (`replacedBy`, `ParticleBudget` 150/300); renderers in `effects/presentation/` (`StageEffects`, `StageLight` with
  the lamp pool, `PaperParticles`, `variant_recipes.dart`, `DirectedLight`, `MagicGlow`, `ColourWash`,
  `ThunderFlash`, `PaperRainbow`, `PaperFog`, `FigureEffectLayer`, `StageTransition`); wiring in
  `stage/presentation/theater_game.dart:1060–1175` (`_look` maps a step to an `EffectLook`; intensity, colour, point
  and direction already play) and `scene_look_layer.dart:157–300` (thunder, rainbow, night/day as time changes,
  rain/snow/clouds variants).
- Eval: `test/eval/story_eval.dart`, `story_inputs.dart`, `ai_wishes_report.dart`; key
  `KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"` (never printed).

**Adapting to what came before** (not on `main` at the baseline). Before T2 the executor reads `main` and records in
the execution notes what each plan delivered, then works on that state:
- *review-fixes-lighting-looks*: `LightTags` in `resources` (the one reader of the light and glow words; T4 renames
  its category there), `lookCatalogProvider` as the one catalog source (T5 adds the effects to that catalog), the
  exhaustive switches over the twin enums (T2 removes `StageEffectKind` and `FigureEffectKind` from those switches and
  from the enum test).
- *story-maker-part*: `stories/maker` above `writing`; the writer's format and mapper stay in `writing` (T8).
- *editor-scene-looks*: the lighting wiring left `theater_game.dart` for a `StageLighting` helper and the stage
  always plays looks; T6/T7 put the effect play there or in `SceneLookLayer`, never back into `theater_game.dart`
  (CLAUDE.md, F6's rule).
- *replace-real-drawings*: the real material is in the owner's checkout, local and git-ignored:
  `/Users/patric.sherif/private/development/kritzel-theater/samples/` (`real-set/`, `demo_pack/`, `test_pack/`, and
  `eval-records/` with the removed evaluation records under their `docs/evaluations`-relative paths, e.g.
  `eval-records/story-modifiers/…`); `KRITZEL_PHOTOS_DIR` points harnesses at a photo folder (default the committed
  made-up set `test/fixtures/drawings/photos/`); raw output of runs on real material goes only to
  `../kritzel-theater-evaldata/` or `build/`. The test stories in `test/fixtures/test_stories/` are pack 2's.

```mermaid
flowchart LR
  subgraph resources_["resources"]
    TC["TagCategory.lightsource (renamed from light)<br/>glow words + yellow, orange, colourful"]
  end
  subgraph stories_["stories"]
    W["writing/data/llm: LLM format 3 (changed)<br/>effect words → EffectId + settings, aliases"]
    S["script: EffectId, EffectSettings, AmbientSource (new)<br/>StageEffectStep / FigureEffectStep v6 (changed)<br/>LookVocabulary.effects(), effectIdOf (new)"]
    L["library/data: format v6 + migration v5→v6 (changed)"]
    AW["ai_wishes: kinds effect, effectSetting"]
  end
  subgraph theater_["theater"]
    LK["looks: effects.json, EffectDefinition,<br/>nearestEffect, TheaterLookVocabulary.effects (new)"]
    ST["stage: StageLighting / SceneLookLayer play effect parts (changed)"]
    EF["effects: light effect, time path, hail, leaves,<br/>float, peek, arc/roll, colourful (new)"]
  end
  W --> S
  W --> AW
  L --> S
  LK -.implements LookVocabulary.-> S
  ST --> LK
  ST --> EF
  TC --> W
  TC --> ST
```

**Binding model (format v6):**
```dart
// stories/script/domain/effect_id.dart
extension type const EffectId(String id) {
  // category:word, lower case, words joined by hyphens, at most 60 characters.
  static final _pattern = RegExp(r'^[a-z][a-z0-9]*:[a-z][a-z0-9]*(-[a-z0-9]+)*$');
  String get category; String get word; bool get wellFormed;
}
abstract final class EffectIds { /* what the migration and the script need: magic:sparkle, transition:day-to-night,
  transition:night-to-day, light:warm, weather:rain|wind|clouds|snow|thunder|rainbow, figure:bow … figure:rest */ }

/// Named settings beyond the step's fields: name (lower camel, ≤ 40) → a word (≤ 40) or a number.
/// Open: the theater reads the names its definition declares and ignores the rest; `more` keeps the writer's
/// words the mapper could not read (never dropped).
final class EffectSettings { final Map<String, Object /* String | num */> values; … }

final class StageEffectStep extends TimelineStep {
  final EffectId effect;
  final RoleId? target;          // around whom it plays (any effect; the theater decides how)
  final double strength;         // 0..1, default 0.6 (was intensity)
  final int? colour;             // ARGB; colour words go to settings.tint / settings.colours
  final StagePoint? at;          // a point (a burst's centre, a pool)
  final double? direction;       // degrees
  final Duration? duration;      // how long it plays; for a change of light: how long the change takes
  final LookId? variant;
  final LightTarget? source;     // a light effect's source; null = AmbientSource('scene')
  final EffectSettings settings;
}
final class StageEffectEnd extends TimelineStep { final EffectId? effect; final String? category; } // both null: all
final class FigureEffectStep extends GestureStep { RoleId role; EffectId effect; double strength;
  StageSide? direction; Duration? duration; EffectSettings settings; }
final class AmbientSource extends LightTarget { final LookId id; } // `scene`, `sky`; unknown plays `scene`
// MoveStep: + arc (0..0.5 of the stage height, 0 = straight), + roll (bool).  EnterStep: + peek (bool).
// LightStep: + flicker (LookStrength? null = none).  ChangeColour: + day, + sunset.
// LookVocabulary: + Future<List<EffectEntry>> effects();
final class EffectEntry { EffectId id; Map<String,String> labels; String writerHint;
  Map<String, List<String>> aliases; Map<String, EffectSettingSpec> settings; EffectPlace on; /* stage | figure */ }
EffectId? effectIdOf(String words, List<EffectEntry> entries); // exact id, then alias, then word stems; pure
```
Stored JSON v6: `{"type": "stageEffect", "effect": "light:candle", "strength": 0.3, "source": {"type": "lightSource",
"kind": "candle", "index": 0}, "settings": {"shape": "pool", "flicker": "soft"}}`; `{"type": "figureEffect", "role": "mimi",
"effect": "figure:float", "strength": 0.6, "settings": {}}`; `{"type": "stageEffectEnd", "category": "weather"}`; an ambient source is `{"type": "ambient", "id": "sky"}`.

**Behaviour that binds:**
- *Resolution (theater, pure, `looks/domain/`):* `nearestEffect(EffectId, catalog)` → the definition to play: the exact
  id; else an alias or a word stem of its word within its category (`weather:sandstorm` → `weather:strong-wind` by
  "storm"); else the category's `familyDefault` (`weather` → `weather:clouds`, `light` → `light:warm`, `transition` →
  `transition:day-to-night`, `magic` → `magic:sparkle`, `figure` → `figure:wobble`); an unknown category plays nothing
  and keeps the step. Resolved at play time, so a later definition plays an old story's unknown id properly.
- *A definition* (`assets/theater/looks/effects.json`, axis `effect`, the looks envelope at version 1, the schema
  extended additively): `id`, `labels`, `writerHint`, `aliases` (`en`, `de` lists), `on` (stage or figure),
  `lasting` (bool), `seconds` (its default length), `familyDefault`, `settings` (name → allowed words or a number
  range, default, a short hint the writer sees), and `plays`: a list of renderer parts, each `{renderer, variant?,
  strength?, …renderer parameters}`; renderers are the existing ones by name (`sparkle`, `clouds`, `rain`, `snow`,
  `wind`, `thunder` with an optional repeat, `rainbow`, `fog`, `particles` with a toolkit preset, the eleven figure
  moves) plus the new `light`, `timeChange`, `leaves`, `hail` (a `rain` recipe), `float`. A part replaces the
  lasting part of the same renderer (today's rule: one stream per weather kind; one light effect at a time; one
  change of light at a time); `end` of an effect ends its parts, of a category every lasting effect of it.
- *Strength and variants:* a part without a named variant picks one by the step's strength where the definition
  says so (rain: soft drizzle, strong downpour; snow: soft light, strong heavy; clouds: soft fluffy, strong storm).
- *Light effect:* `source` resolved like a light step's target (a light source by word and index, a role, a figure,
  `scene`, `sky`; a named source the scene lacks plays as `scene`, counted in the stage's notes); `shape` default:
  `glow` on a drawn source plus `pool` when the stage is dark, `wash` over the stage when it is bright and the source
  is `scene` or `sky` (`sky` washes from above); `tint` a colour word (default `warm`; `cold` = blue-white); `flicker`
  `none|soft|normal|strong` (candle and fire default `soft`/`normal`); it adds light (glow blend, never shade or
  multiply), so it never darkens. A beam (`shape:beam`, a source and a target) is stored as a `LightStep` with the
  tint as its colour and the new `flicker`, so a beam has one stored form (Decision 6).
- *Changes of light:* `timeChange` crossfades the scene's time along its path (`day-to-night`: day → night;
  `night-to-day`: night → day; `sunset`: day → sunset → night; `sunrise`: night → sunrise → day) over the step's
  `duration` (definition defaults: 2 s, 2 s, 6 s, 6 s), with `ends:evening` (sunset stops at the sunset colours) and
  `ends:morning` (sunrise stops at the sunrise colours); strength sets the night's darkness (soft, normal, strong); the
  step takes 1 s in the timeline and the change plays on; its `end` brings the scene's earlier time back (as today's
  night and day effects); under reduced motion it changes at once.
- *Script rules without knowing every effect:* the step's timeline length is `TimingDefaults.effectFade` except for
  the bursts the script names (`magic:sparkle` 2.4 s, `weather:thunder` 1 s, or `duration` when given), so the length
  estimate stays an estimate; validation checks the id's form, a target's role (in the cast, on stage), a figure
  effect's role, `duration` ≤ `maxEffectDuration`, strength 0..1, settings' name and value forms and at most 12
  settings; `effectTargetNotAllowed` goes. Every figure effect needs its role on stage; the peek is an `EnterStep`
  with `peek: true` (the role must be off stage and stays off stage), so the gate needs no knowledge of single ids
  (isaqb G2).
- *Failure behaviour:* a malformed id is a validation error (the mapper never writes one: an unreadable effect text
  becomes a stage wish, as today); a well-formed unknown id plays its nearest; an unknown setting name or word is kept
  and ignored; a number out of a setting's range is clamped by the theater.

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Effect ids | `EffectId` `category:word` (hyphenated words), its own type beside `LookId`; categories at start `weather`, `light`, `transition`, `magic`, `figure` | The owner asked for the tag format ("Transition:day-to-night …"; "use the tag format again"). `LookId`'s camel case can't hold it; variants and presets stay `LookId`s. Rejected: closed enums (every new effect a format bump, against ADR-0026 rule 5 and "as open as possible") | owner, ADR-0026 |
| 2 | Where effects are defined | Theater data, `assets/theater/looks/effects.json` in the part `looks`, through the same codec, catalog and source port; the writer reads them through `LookVocabulary.effects()` | Looks are data already (ADR-0028); one catalog, one wiring. Rejected: a second catalog or a new part (duplicates the codec and the fallbacks) | ADR-0028, repo |
| 3 | Stored form | Format v6: `stageEffect`/`figureEffect` carry `effect` (id) and `settings`; the old `kind`s migrate (v5→v6, table in T3); `intensity` is renamed `strength`; schema, fixtures and the test stories follow | The owner: "i don'T care about migrations, we don'T even have beta now"; CLAUDE.md still asks for a bump, a schema and a migration, and the migration is a table, so old stories (the samples on phones, the test stories) keep playing. An old `light` plays as `light:warm` (brighter than before, intended) | owner, CLAUDE.md |
| 4 | Settings in the writer's answer | Words after the id in `text` (`name:value` for declared settings, plain words for strength, place, colour and speed); the existing fields `who`, `to`, `x`, `y`, `side`, `seconds`, `strength` keep their meaning; no new schema field | Owner, answer 4 ("alright"); a together part has no `strength` or `to` field, words work there too | owner |
| 5 | Nearest known effect | Exact → alias or word stem within the category → the category's default; resolved by the theater at play time; reported by the writer's mapper at write time (AI wish kind `effect` with the id, `effectSetting` with an unread setting word, both through ADR-0029's filter) | "Unknown ids play as the nearest known one of their family and are reported, never dropped" (the adjusted proposal the owner answered "okay"); play-time resolution lets later definitions improve old stories (as ADR-0028) | owner, ADR-0029 |
| 6 | One light effect | `light:<preset>` with `source`, `shape`, `tint`, `flicker`, strength; presets warm, candle, fire, lamp, sun, moon; never darkens; a beam is stored as the existing `LightStep` (+ `flicker`); the writer's `light` action stays as the short way to a beam | The owner: warm light comes "from a lamp or fire or the sun or a candle … directed or undirected or localized glow … presets fine"; 147 stories want warm light, `light` was written in 51 scenes without night. One stored form per shape; rejected: migrating every `LightStep` into the effect (churn in the lighting steps and their ends for no gain) | owner, evaluation |
| 7 | Changes of light | Four `transition:*` effects as time paths (Outcome 5), aliases checked in T1; the old `night` and `day` effects migrate to `day-to-night` and `night-to-day` | The owner, answer 2 ("these would be changes in the scenes color and lighting"); `transition:` as the tag prefix the owner wrote. Within a scene only; between scenes the cover colours `day` and `sunset` | owner |
| 8 | Cover colours | `ChangeColour.day` (a bright warm white) and `.sunset` (orange-red) for scene changes; the scene's own look still decides its time; T1 measures how often a scene after a `day` or `sunset` cover names no matching time, and if that is more than a quarter of those scenes, the mapper sets the time (`day`; `sunset` for the sunset colour) | Haiku writes the colour `day` in 20 stories, `sunset` in 3; today they play the night colour, the opposite of what was asked. The inference only where the real stories show it is needed | evaluation, owner |
| 9 | Light source tags | `TagCategory.light` → `lightsource` (id `lightsource`; `TagCategory.byId('light')` returns it; written as `lightsource:`); words unchanged; UI label "Light source" / "Lichtquelle"; the AI scan keeps its wire key `light` (mapped on reading) until plan B changes and re-measures the scan (Q2); virtual sources `scene` and `sky` are words of the light effect's `source`, not tags; no `lightsource:background` (Q1) | The owner, answer 5: "lightsource:sun, :moon, :star … Default sources maybe lightsource:scene or lightsource:background, lightsource:sky?" — `light:` as a tag would clash with the `light:` effect category. A backdrop lamp is found by the scan as a source of its own (plate light), and "the background" as a whole is the ambient `scene` | owner, repo |
| 10 | Storms | Five `weather:*` composites (Outcome 6) with aliases; a bare storm / Sturm = `weather:strong-wind` with dark clouds; thunderstorm only with thunder or lightning words (Gewitter, Blitz, Donner, thunder, lightning); Unwetter → thunderstorm; drizzle / Nieselregen → `weather:rain` soft | The owner, answer 6 ("strong wind, lightning storm, rainstorm, snowstorm etc. … accurate aliases … semantically accurate"); writers used storm words in at most 5 free texts and hail, blizzard or downpour in none, so these are the owner's wish, not measured demand | owner, evaluation |
| 11 | Colours | Colour words: warm, golden, white, silver, blue, green, pink, purple, red, changing, + yellow, orange, colourful (+ cold for light tints); `colourful` = five colours at once (particles pick among them, a glow shows them in bands), unlike `changing` (one colour at a time); glow variants `glow.yellow`, `glow.orange`, `glow.colourful`; the glow tag words gain the three | Owner, answer 3 ("okay"); free texts: colourful 31, yellow 9, orange 2 | owner, evaluation |
| 12 | Writer format | LLM format 3: the effect menu comes from the vocabulary (ids, a short hint, their settings), old words stay aliases, no schema change | ADR-0028's pattern: a new definition reaches the writer without a schema change | ADR-0028 |
| 13 | Analysis on real stories | T1 reads `samples/eval-records/` locally (0 USD) and commits counts only; T10 writes on the real drawings (`samples/real-set/`) and, for weather and sky, on the made-up set; raw output only in `../kritzel-theater-evaldata/effects-round-2/` | The owner: real pictures "for anything that flows into our development, finetuning, spikes"; newly generated pictures "to test … any new features … if they fit better" | owner |
| 14 | ADR | New ADR-0030 "Effects are open ids with named settings" (accepted with this plan's approval); ADR-0022 amendment "v6"; a note in ADR-0028 (effects are definitions in `looks`) | A persisted contract and an extensibility rule change | CLAUDE.md |

## Tasks
Each task ends with a commit on the branch and an execution-notes line (CLAUDE.md "stays resumable").

### T0 — Read what came before
- Behaviour: confirm the four earlier plans are merged (each plan's `Done` line); note in the execution notes what
  they changed in the paths above (`LightTags`, `StageLighting`, `lookCatalogProvider`, `test_photos.dart`,
  `samples/eval-records/`).
- Check: `git log --oneline origin/main` shows their merges.
- Stop if: one of them isn't merged (this plan waits), or `samples/eval-records/story-modifiers/` is missing (ask the
  owner where the kept writer answers are before T1).

### T1 — The alias tables against the kept real stories (0 USD, local)
- Behaviour: a harness `test/eval/effect_words_inventory.dart` (with a dry-run test on a tiny made-up fixture) reads
  the writer answers under `KRITZEL_EVAL_RECORDS_DIR` (the owner's `samples/eval-records/`; unset: the test skips) and
  counts, per candidate alias and per model: transition colours `day`/`sunset` with the next scene's look time (named
  or not, matching or not); in-scene night/day/evening/morning/moonlight/dim/brighter words and whether a night was
  already playing; `light` with and without a night; storm, gale, hail, blizzard, downpour, thunder and lightning
  words and what else the scene shows (rain, snow, wind); strength, place, colour and speed words per effect kind.
  Writes JSON counts to `build/effect_words/`. Counts only: no story sentence, figure name or title is committed.
- Then fixes the alias tables of T5 (`aliases` per id, the time aliases) and Decision 8's inference by these counts;
  every change from the defaults above is a line in the execution notes with its count.
- Paths: `test/eval/effect_words_inventory.dart`, `test/eval/effect_words_inventory_test.dart`, a small fixture under
  `test/eval/fixtures/effect_words/` (made up), `docs/evaluations/effect-words.md` (new: method and counts).
- Check: `flutter test test/eval/effect_words_inventory_test.dart` passes; the real run
  `KRITZEL_EVAL_RECORDS_DIR=<owner's samples/eval-records> flutter test test/eval/effect_words_inventory_test.dart
  --dart-define=EFFECT_WORDS_REAL=1` (or the harness's equivalent switch) writes counts; `git status` shows no file
  from `samples/`.

### T2 — The script model of format v6
- Behaviour: `EffectId`, `EffectIds`, `EffectSettings`, `AmbientSource`, the v6 fields of `StageEffectStep`,
  `StageEffectEnd`, `FigureEffectStep`, `MoveStep` (`arc`, `roll`), `LightStep` (`flicker`), `ChangeColour.day` and
  `.sunset`; `EffectEntry`, `EffectSettingSpec`, `LookVocabulary.effects()` and the pure `effectIdOf`; validation and
  length as in "Behaviour that binds"; `StageEffectKind` and `FigureEffectKind` leave the script (their users move to
  ids; the theater's `EffectKind` stays its renderer list). The barrel exports the new types with `show`.
- Paths: `lib/features/stories/script/**`, every compile-affected user in `lib/`, `test/`, `tool/` (mechanical moves
  to ids), the twin-enum test of review-fixes-lighting-looks.
- Check: `flutter analyze`; `flutter test test/features/stories/script`; new tests for the id form, `effectIdOf`
  (exact, alias de and en, stems, none), settings forms, the peek's off-stage rule, the burst lengths (estimate
  only: the theater's definition is authoritative for the real length).

### T3 — Storage format v6
- Behaviour: reader and writer for the v6 fields; `storyFormatVersion = 6`; `schema/story.v6.schema.json`; migration
  v5 → v6 (older versions chain through it): stage kinds sparkle → `magic:sparkle`, night → `transition:day-to-night`,
  day → `transition:night-to-day`, light → `light:warm`, rain/wind/clouds/snow/thunder/rainbow → `weather:<kind>`;
  `intensity` → `strength`; figure kinds → `figure:<kebab-case>` (`fallOver` → `figure:fall-over`);
  `stageEffectEnd.kind` → `effect` by the same table (null stays null). Unknown keys stay extras (ADR-0026). Fixtures
  `test/fixtures/stories/v6/` (good: every new field, an unknown id, unknown settings; bad: malformed id, settings
  over 12, a number setting not finite); every v1–v5 fixture migrates; the test stories in
  `test/fixtures/test_stories/` load through the migration (rewrite them in v6 with the codec if their CI test asks
  for the current version). `docs/modules/stories.md` "Storage format" becomes v6.
- Paths: `lib/features/stories/library/data/**`, `test/fixtures/stories/v6/`, `test/features/stories/library/**`,
  `test/fixtures/test_stories/` (only a mechanical migration), `docs/modules/stories.md`.
- Check: `flutter test test/features/stories` and the test stories' format test pass.

### T4 — Light source tags and colour words
- Behaviour: `TagCategory.lightsource` (id `lightsource`, `byId('light')` → it); `lightCategories`, `LightTags` and
  every reader follow; glow words + `yellow`, `orange`, `colourful`; labels `tagCategoryLightsource` ("Light source" /
  "Lichtquelle"; the old key removed); the scan request keeps the wire key `light` and reads it into `lightsource`
  (one mapping beside the request, with a test); the writer's request names a figure's light words as
  `lightsource:<word>` and a place's lights as today; the light source words are named once in `stories/script`
  (beside `LightSourceTarget`) and `story_request.dart`'s `_lightKinds`/`lightKindWord` use them (the `TASKS.md`
  follow-up "isaqb G3 on the review-fixes plans", which asked for it with the next writer change).
- Paths: `lib/features/resources/domain/tag_set.dart` (and `LightTags`' file), `lib/features/drawings/**` (labels,
  `light_fields.dart`, `drawing_analysis.dart`, the scan request/answer mapping), `lib/features/stories/**` readers,
  `lib/features/theater/performance/presentation/stage_theater_images.dart`, `lib/core/l10n/app_{en,de}.arb`, tests.
- Check: `flutter test test/features/resources test/features/drawings test/features/stories`; a stored description
  with `light:lamp` reads as `lightsource:lamp` and is written back as `lightsource:lamp`.

### T5 — The effect definitions
- Behaviour: `assets/theater/looks/effects.json` with every id of Outcomes 1–7 (the ten migrated stage effects, the
  eleven figure effects, the light presets, the four changes of light, the five storms, `weather:fog`,
  `weather:falling-leaves`, `figure:float`, the four `magic:` presets), each with labels, writer hint,
  aliases (T1's tables), settings and `plays`; the schema gains the `effect` axis (additive, version 1); the codec
  reads it (an unknown renderer skips the definition with a note; the shipped file loads without notes);
  `LookCatalog` holds effects by `EffectId` with `nearestEffect`; `TheaterLookVocabulary.effects()`; `times.json`
  gains `aliases` (evening, dusk → sunset; morning, dawn → sunrise; moonlight → moonlitNight) read by the scene look
  words; `variants.json` gains `glow.yellow`, `glow.orange`, `glow.colourful`, `rain.hail`; `toolkit.json` gains
  `particles.fireflies`, `particles.confetti`, `particles.risingStars`.
- Paths: `assets/theater/looks/*.json`, `lib/features/theater/looks/**`, `test/features/theater/looks/**`.
- Check: `flutter test test/features/theater/looks`; tests: every id well formed and unique, every alias maps to one id
  per language, every category has one `familyDefault`, `nearestEffect` cases (exact, alias, stem, default, unknown
  category), the vocabulary lists every effect, and every setting a definition declares is read by its renderer
  (a test over the shipped file: a declared name no renderer reads fails; isaqb G4).

### T6 — The stage plays effects by id with their parameters
- Behaviour: the stage resolves each `StageEffectStep`/`FigureEffectStep` through `nearestEffect` into parts and plays
  them on the existing renderers with the step's strength, point, direction, length, colour, `target` (any effect
  around a role: particles from it, a pool on it) and settings; replace and end rules by renderer; strength picks
  variants; `StagePort.effect` completes after the definition's step time. Figure effects map to
  `FigureEffectLayer` moves by renderer name.
- Paths: `lib/features/theater/stage/**` (the `StageLighting` helper or `SceneLookLayer`; not
  `theater_game.dart` beyond the call that hands steps over), `lib/features/theater/effects/domain/**`, tests.
- Check: `flutter test test/features/theater`; tests: a soft and a strong rain differ in variant and count, a sparkle
  around a role plays at it, a figure effect's side and length reach the layer, an unknown `weather:sandstorm` plays
  as strong wind, an end by category ends every weather part.

### T7 — New renderers
- Behaviour: the light effect (wash / pool / glow over `ColourWash`, the pool of `StageLight` without its darkness,
  `LightGlow`; `scene` and `sky` sources; tint; flicker as a brightness wobble on the stage clock), the beam's flicker
  on `DirectedLight`; `timeChange` (time paths over a length in `SceneLookLayer`); `hail` (a `rain` recipe: small white
  pellets, fast, bouncing on the ground line) and `leaves` (a stream of `PaperParticles` leaves from the top or around
  a role, autumn colours); `float` (a slow bob until rest, with a side a drift out of the stage that leaves the role
  off stage) and the peek (an enter partly in from the side, a pause, back out); a move's arc and roll in the
  figure's move;
  `colourful` palettes for particles and `MagicGlow`; cover colours `day` and `sunset` in `StageTransition`'s colour
  rule. Reduced motion: still versions (a change of light at once, flicker off, float and peek as a short fade).
- Paths: `lib/features/theater/effects/**`, `lib/features/theater/stage/**` (as T6), `shaders/` only if the grade
  needs a uniform, tests; the developer player's effects lab (`tool/story_player/`) shows every effect id.
- Check: `flutter test test/features/theater`; the lab's "Measure all" on the Android emulator keeps every new case's
  raster p90 within the existing worst effect's (numbers in the execution notes and in `docs/evaluations/effects.md`).

### T8 — The writer's LLM format 3
- Behaviour: `storyLlmFormatVersion = 3`; the instructions' effect line lists the vocabulary's effects by category
  (id, a short hint, settings with their words) instead of `stageEffectWords`/`figureEffectWords`, plus the settings
  grammar (Decision 4), the warm-light rule (warm light keeps the stage bright; darkness only from night or
  `transition:day-to-night`), the changes of light and the storms; the mapper reads `text` as id or words
  (`effectIdOf` over the vocabulary; the old words and free texts as aliases), so the definitions' aliases are the one
  word list: `stageEffectOf`, `lastingEffectsIn` and `figureEffectOf` lose their word regexes (an end clause's grammar,
  "stops" / "hört auf", stays in `stageEffectEndsOf`, the kinds it ends come from the vocabulary; isaqb G1), settings words into the step's fields
  and `settings` (strength words soft/gentle/little/a few → 0.3, strong/bright/heavy/big/many → 0.9 when `strength` is
  normal; slowly ×2 and quick ×0.5 of the default when `seconds` is 0; place words around, above, sky, ground, from;
  colour words; `name:value`); a light effect's beam becomes a `LightStep`; `wiggle` on a role becomes a
  `WiggleStep`; `move` text `arc`/`curve`/`Bogen` (soft 0.1, normal 0.2, strong 0.35) and `roll`/`rollt`; `end` words
  end by id or category ("the storm stops" → `weather`, "the light goes out" → `light` and the beam); unread words go
  to `settings.more` and are reported; the scene look and transition words read the time aliases and the colours
  `day`/`sunset`. LLM fixtures and the mapping tests follow.
- Paths: `lib/features/stories/writing/data/llm/**`, `lib/features/stories/writing/domain/story_request.dart` (the
  effect choices beside the look choices, within the request's size budget), `test/features/stories/writing/**`,
  `test/fixtures/stories/llm/`.
- Check: `flutter test test/features/stories/writing`; mapping tests for every alias of the storms, the changes of
  light and the light presets (German and English), strength/colour/place words, unknown id kept and reported,
  unread word in `more`.

### T9 — A user-facing check
- Behaviour: an integration test `integration_test/effects_round_2_test.dart` plays a code-built v6 story on the
  made-up set's pack (a candle light, a sunset, a thunderstorm and its end, a float, a peek) to its end on phone and
  tablet, portrait and landscape, and checks the probe's lighting and effects state at three points; the figure sheet
  shows "Light source" (widget test at phone and tablet sizes).
- Paths: `integration_test/effects_round_2_test.dart`, `test/features/drawings/**` widget tests.
- Check: the file passes locally on the Android emulator (phone and tablet); CI's Android jobs on the PR.

### T10 — Live writer check (paid, at most 0.15 USD)
- **Precondition (blocking this task only):** the owner has topped up the eval key by about 0.15 USD. Until then T11
  and T12 may run; the plan waits before its merge.
- Behaviour: with `story_eval.dart` at format 3, both models of the `story` slot write: one story per input of the real
  set (`KRITZEL_PHOTOS_DIR=<owner's samples/real-set>`) without a prompt and with one prompt per family that invites
  a change of light, a storm or a warm light, and two weather/sky prompts on fitting made-up photos. Counts per id,
  alias, setting word and model; unknown ids and unread words before and after repair; light effects with darkness;
  the AI wishes table (`ai_wishes_report.dart`). One tightening of the instructions within the budget if a count is
  poor (e.g. a storm id never chosen where a storm is asked for). Raw answers only in
  `../kritzel-theater-evaldata/effects-round-2/`; the counts go to `docs/evaluations/effect-words.md` ("Live check").
- Check: usage before and after in the execution notes (never the key); `git status` shows no raw answer.
- Stop if: the run would pass 0.15 USD.

### T11 — Documentation
- Behaviour: ADR-0030 (Decisions 1–6, 9, 14: the id form and why it differs from `LookId`, the definitions and their
  `plays` composites over code renderers, settings declared by the definitions, nearest, reporting, the extended
  `LookVocabulary` port, what stays closed; isaqb G3, G7); ADR-0022 amendment "v6"; ADR-0028 note; `docs/effects-catalog.md`: every row this plan built moves to
  "Existing" with its code path, the desired rows' status updated; `docs/modules/theater.md` ("Effects", "Looks",
  "Lights"), `stories.md` (script, writing, storage), `resources.md` and `drawings.md` (the tag rename);
  `docs/glossary.md` ("Light source", "Effect", "Change of light" apart from "Scene change", "Light effect" apart
  from the directed light; isaqb G6); `docs/evaluations/effects.md` and `looks.md` status lines;
  `docs/architecture/architecture.md` §8 only if a rule there names the old kinds; `FIRST_DRAFT.md` section status
  "BUILT"; `TASKS.md` ticks and follow-ups; `docs/log.md`. Run `document-with-okf` as an impact check.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` (from the owner's checkout's venv)
  passes; `python3 scripts/check_boundaries.py` passes.

### T12 — Gates and delivery
- Behaviour: all gates of CLAUDE.md "Build & test"; the line counts of `stories/writing`, `theater/stage` and
  `theater_game.dart` in the execution notes (G7); `/code-review` at medium on the branch, confirmed findings fixed;
  push, PR (pr-summary, head-commit links), Android CI green; merge with a merge commit after T10 has run (or, if the
  owner says so, without it and T10 as a follow-up line); cleanup and the `Done` line as the single-plan pipeline
  says.
- Check: the PR's checks pass.

## Verification
- Local gates (T12): `flutter pub get`, `dart run build_runner build` (no drift change expected), `dart format
  --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`, `flutter test`,
  `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the OKF
  validator.
- Acceptance → checks: open ids and nearest (T5, T6 tests); parameters on stage (T6 tests); warm light never darkens
  (a T7 test: the grade's brightness with `light:warm` is not below the scene's without it); light source tags read
  and written (T4); changes of light with their paths and ends (T6/T7 tests, T9); storms and aliases (T8 mapping
  tests); old stories play (T3 migration tests, the test stories' test); real use (T10).
- Deferred: the owner watches the new effects on a phone and a tablet (developer build, the effects lab and the T9
  story; listed in the PR as pending manual acceptance); iOS runs in the nightly job (no native change here).

## Authority
Repository edits to the paths in the tasks, adjacent tests and generated files; the local checks above; reading the
owner's `samples/eval-records/` and `samples/real-set/` read-only by absolute path; raw output to
`../kritzel-theater-evaldata/effects-round-2/` and `build/`. Agreed extensions: T10's OpenRouter calls with the eval
key, at most 0.15 USD, after the owner's top-up; git branch, commits, push, one PR and its merge as CLAUDE.md's
single-plan pipeline says. No new dependency, no repository setting, nothing from `samples/` committed.
Blocking questions: none (the open questions below have defaults).

## Architecture check
`isaqb-software-architect` in planning mode on revision 1 (2026-12-23; nothing written): no new module, part or module
dependency, no cycle, no data moving between owners; `theater → stories` and `stories → resources` already exist.
Findings, all folded into the plan:
- **G1 (medium)** two word lists for the same effects (the mapper's regexes and the definitions' aliases) would drift:
  the aliases are the one list (T8).
- **G2 (medium)** a gate rule for one id (`figure:peek` off stage) puts single-effect knowledge into the open-id
  script: the peek is a field of the enter step instead (Outcome 7, T2, T7).
- **G3 (low)** two id syntaxes in one catalog (`LookId`, `EffectId`): acceptable, keyed per axis; ADR-0030 says why.
- **G4 (medium)** `settings` is an untyped contract between `stories` and the theater: the mapper writes only names the
  vocabulary declares (or `more`), and a test fails on a declared name no renderer reads (T5).
- **G5 (low)** the tag rename leaves stored `light:` words in `drawings.sqlite` and `stories.sqlite` until the next save:
  acceptable under ADR-0026 (the reader alias), no database migration; the scan's wire key stays (Decision 9).
- **G6 (low)** "light" (the effect category, the directed light step, a lighting end's kind) and "transition" (a change
  of light vs a scene change) invite confusion: glossary rows and the writer instructions name them apart (T11, T8).
- **G7 (low)** `LookVocabulary` is a public port: its fakes in tests and `TheaterLookVocabulary` change together; size
  watch: `stories/writing` (after the part `maker`) and `theater/stage` grow; T12 notes their line counts against D9's
  mark and `theater_game.dart`'s 1,250 lines.

## Open questions for the owner (defaults apply unless answered)
1. **`lightsource:background`?** Recommended: **drop it.** The scan already marks a lamp, window or fire painted in a
   background as a light source of its own, so a light can come from it by name; "the background" as a whole is the
   ambient `scene` source (light from everywhere), and `sky` covers light from above. A third virtual source would
   mean the same as `scene` and make the writer guess between them.
2. **The AI scan's answer key:** keep `light` on the wire until plan B changes and re-measures the scan (recommended),
   or rename it to `lightsource` now (a prompt change without a measurement)?
3. **Peek:** the role starts off stage and leans in from a side and back (recommended; "peeks in"), or an on-stage
   figure ducks behind the edge and comes back ("hides")?
4. **One plan or two:** one plan and one PR (recommended: format v6 and its renderers belong together, and a split
   would ship ids the stage can't play yet), or vocabulary + format first and the new renderers as a second plan?

## Review
Revision 1 — self-review done; checked with `isaqb-software-architect` in planning mode ("Architecture check",
G1–G7 folded in); submitted for the owner's approval.
