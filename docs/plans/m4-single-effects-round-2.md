---
type: Plan
title: "M4 · Single plan · Effects round 2: words, lights, darkness, weather and changes of light"
description: "The owner's effects round 2 (2026-12-23), revision 2 after the owner's answers to revision 1: one open effect vocabulary of hierarchical tag ids (category:word[:word…], general to specific, e.g. weather:storm:rain) in the theater's definitions with German and English aliases and named settings; one pure resolver in stories/script reads the most specific known id, falls back by trimming from the right and keeps and reports the unknown tail; the writer's strength, place, side, length and colour reach the stage; a light effect with a tint (warm, cold, neutral, red and the other colour words) that the writer is asked to give and that is otherwise derived from the source, the mood look, the weather and the time, warm last; darkness with a source (night, or an unlit room as the new time darkRoom) where a lamp lights a pool; steady states (evening = steady sunset light for the scene, day = daylight) apart from the changes of light (transition:day-to-night, night-to-day, sunset, sunrise, lights-out, lights-on), told apart by the writer's words; scene as the one indirect light source; the tag category light becomes lightsource; storms as weather:storm and its children; falling leaves, float, peek, arc, roll, colourful; a free shadow area (shadow:area); cast and moving shadows in a follow-up plan. Story format v6 with migration, ADR-0030, the writer's LLM format 3. The structure itself is tested against both story models on real stories in four assess-and-adjust rounds (up to 0.80 USD), stories that are not only cuddly included."
tags: [plan, effects, lights, darkness, shadows, weather, transitions, vocabulary, format, writer, theater, stories, resources, eval, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-23T21:00:00Z }
contract_version: 3
plan_id: effects-round-2
milestone: M4
batch: "Single plan"
revision: 2
mode: detailed
baseline: 1c69bff9b26281a3efe9b2b791a030a60d0d37c3
---
# M4 · Single plan · Effects round 2: words, lights, darkness, weather and changes of light

Ticket: none. Sources: the owner's request and answers of 2026-12-23 (verbatim below and in `FIRST_DRAFT.md`, "Effects
round 2: open vocabulary, light sources, changes of light, storms, pieces and props"), the effect wishes evaluation (0
USD, 1,041 kept writer answers, counts in the [effects catalog](../effects-catalog.md)), and the catalog itself (what
exists, what is wanted). Pieces and props are plan B (`TASKS.md`); cast and moving shadows are the follow-up plan
"Shadows" (`TASKS.md`, Decision 17).

Mode **detailed**: the persisted story format changes (v6 with a migration), a tag category is renamed, the writer's
LLM format changes, a port gains an operation and a new ADR settles the open effect vocabulary. No new module, part or
module dependency; no data moves between modules. **Size: L** (15 tasks; the format, the vocabulary, the renderers and
the assess rounds belong together; Q1). **Budget: up to 0.80 USD** on the eval key, in four rounds (Decision 15).

**Milestone M4, single plan** (CLAUDE.md "Plan names"): the work extends M4's story generation, the batch "Lighting &
looks" and the writer, and runs before the M5 batch.

**When and where:** after the three review-fix plans of "Lighting & looks" (review-fixes-lighting-looks →
story-maker-part → editor-scene-looks), before the follow-up plan "Shadows" and the M5 batch "Easy AI access & content
safety". Worktree `../kritzel-theater-next`, branch `feat/effects-round-2` from `origin/main`. replace-real-drawings
and its history rewrite are on `main` at the baseline (PRs #190, #191); the three review-fix plans are not (see
"Adapting to what came before").

## The owner's answers (2026-12-23, verbatim; binding)
On the effect wishes evaluation (the numbers refer to its seven questions; recorded in revision 1):
> 1.Try to be as open as possible for new input always. warm light means light with warm colors: yellow, red tints etc.
> it's probably always connected to something, where does the light come from? warm light can come from a lamp or fire
> or the sun or a candle. it can be a directed or undirected or localized glow effect with warm color tint that can be
> used for any of the above. if you need to create presets thats fine. Everything you create should be checked against
> ai for real usage at some point. […] 6. you need more options: strong wind, lightning storm, rainstorm, snowstorm etc.
> mayb use the tag format again try to also find accurate aliases so that different descriptions may also lead to the
> right effect. semantically it should be accurate and correct.

(The full text of those answers is in `FIRST_DRAFT.md`.) On revision 1 of this plan ("plan A"; the numbers refer to its
seven points: 1 the open tag vocabulary, 2 `light` read as warm light, 3 `lightsource:background` vs `scene`, 4 the
changes of light day and sunset, 5 tags for pieces, 6 the storm kinds and the peek, 7 the live writer check):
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

Also on 2026-12-23: the owner put 10 USD on the eval key ("for charging 10 $ we have to pay 2.5 $ in tax
approximately"), so every cent spent costs about 1.25 cents.

**What revision 2 changes, answer by answer:** (1, 5) ids are hierarchical, general to specific, and resolve by
trimming (Decision 1); (2) `light` is a light with a tint, not warm light, and darkness has a source (Decisions 6, 7);
(3) `scene` is the one indirect source (Decision 9); (4) steady states stay apart from changes (Decision 8); (6) the
peek as recommended, storms in the hierarchy (Decision 10); (7) and the spike: the live check becomes four
assess-and-adjust rounds that test the structure itself, and the separate spike is merged into plan A and plan B
(Decision 15); "not only cuddly": red, cold, harsh and flickering light, gloomy and dark scenes are expressible and are
half of the rounds' prompts; shadows: a free shadow area here, cast and moving shadows in the plan "Shadows"
(Decision 17). Rev 1's question 1 is answered (3), question 3 (peek) by 6; questions 2 and 4 got no answer and keep
their defaults (Q2, Q1).

## Outcome and scope
1. **One open, hierarchical effect vocabulary.** Every stage and figure effect is an `EffectId`
   `category[:word…]` (one to five segments; a one-segment id such as `light` is the category's own definition),
   from general to specific: `weather:storm`, `weather:storm:rain`,
   `weather:storm:rain:lightning`, `light:lamp:cold`, `transition:sunset:evening`. The theater's definitions declare
   the categories, the ids (a definition's parent is its id without the last segment), labels, a writer hint, German
   and English aliases, named settings and *details* (tail words with a meaning). One pure resolver reads the most
   specific known id, falls back by trimming from the right, and reads the remaining tail words as details or setting
   values; what it can't read is kept, stored and reported as an AI wish (ADR-0029). An unknown category is kept and
   not played. Nothing the writer wrote is dropped.
2. **Parameters reach the stage.** The writer's `strength`, `x`/`y`, `side`, `seconds`, `to` and colour words set the
   stored step's strength, point, direction, length and colour for every effect (today all play at 0.6 with no place,
   direction or length). Settings beyond the step's fields are tail segments or words after the id (`light:candle
   shape:pool flicker:soft`, `light:lamp:cold`). Strength picks a weather variant when none is named.
3. **Light with a tint.** `light` and its presets `light:candle`, `fire`, `lamp`, `sun`, `moon`, `star`, `magic`,
   `window`, with the settings `source`, `shape` (`wash`, `pool`, `glow`, `beam`), `tint`, `flicker` (`none`, `soft`,
   `normal`, `strong`, `stutter`), `edge` (`soft`, `hard`) and strength. The tint is a colour word: `warm`, `cold`,
   `neutral`, `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `yellow`, `orange`, `changing`,
   `colourful`. The writer is asked to give it; without one the theater derives it from the source, the mood look, the
   weather and the time by a rule table in the definitions (moon and star cold, candle and fire warm, a lamp by context;
   warm last). A light adds light and never darkens; red, cold, harsh (`edge:hard`) and failing (`flicker:stutter`)
   lights carry the gloomy and dramatic scenes. `light:warm` is `light` with the tint warm.
4. **Darkness with a source.** Darkness is a steady state with a source: the night (`night`, `moonlitNight`) or an
   unlit room, the new time `darkRoom` (dark without sky: no sun, moon, stars or corner sky; drawn lamps, candles, fire
   and windows glow; strength soft, normal, strong as the night's). A light in it, drawn or a light effect, lights a
   pool. Writer ids `dark:night`, `dark:room` (aliases dark room, cellar, cave, dunkles Zimmer, Keller, Höhle; T1 and
   round 1 settle the list).
5. **Steady states apart from changes.** A steady state (`time:day`, `time:evening` = the sunset look, `time:night`,
   `time:morning` = sunrise, `time:moonlit-night`, `dark:night`, `dark:room`) sets the scene's look (when written
   before the scene's first line) or changes it from that point at the look's pace (a `LookStep`); evening is a steady
   half-light for the whole scene, day is daylight for the whole scene. A change of light is a `transition:` effect with
   a path over seconds while the scene plays on: `day-to-night`, `night-to-day`, `sunset` (day → sunset colours →
   night; `:evening` stops at the sunset colours), `sunrise`, `lights-out` (to `darkRoom`), `lights-on` (back). The
   words decide: nouns and adjectives ("evening", "at night", "a dark cellar", "Abend") are states; change verbs ("night
   falls", "it gets dark", "the sun sets", "the lights go out", "es wird Nacht", "das Licht geht aus") are changes.
   Scene changes get the cover colours `day` and `sunset`.
6. **One indirect source.** A light's `source` is a tagged light source of the scene (by word and place among those of
   its word), a role or figure, or a virtual source: `scene` (indirect light on everything; the default) or `sky` (from
   above). No `background`. The figure tag category `light:` becomes `lightsource:` (words unchanged, plus none); the
   writer may write `lightsource:<word>` after a light id to name its source.
7. **Storms in the hierarchy.** `weather:storm` (a gale: strong wind with dark fast clouds; Sturm, Orkan, gale),
   `weather:storm:rain` (rainstorm), `weather:storm:snow` (snowstorm, blizzard, Schneesturm), `weather:storm:hail`
   (hailstorm), `weather:storm:thunder` (thunderstorm; Gewitter, lightning storm; `lightning` is its alias),
   `weather:hail`; variants as details (`weather:rain:drizzle`, `weather:rain:downpour`, `weather:snow:flurry`); a
   cloudburst / Wolkenbruch is `weather:rain:downpour`, not a storm. Aliases semantically checked against the real
   stories (T1) and the writers (rounds 1–4).
8. **Small new effects.** `weather:leaves` (falling leaves), `weather:fog`, `figure:float` (`:away` drifts out), the
   peek (an `enter` that comes partly in from a side and goes back; the role stays off stage), a move along an arc and
   a roll, `magic:hearts`, `magic:fireflies`, `magic:confetti`, `magic:rising-stars`; `wiggle` accepted as an effect
   word; the colour words yellow, orange, colourful, cold, neutral.
9. **A free shadow area.** `shadow:area`: a darkened shaped area around a role, a point or a region (ground, sky,
   stage) at will, over the existing shade wash; the category `shadow` is declared (default `shadow:area`), so a
   writer's `shadow:looming` plays as an area and is reported until the plan "Shadows" adds cast shadows
   (`shadow:cast`, from a light source, a drawn one or a virtual one) and moving shapes (`shadow:looming`,
   `shadow:passing`).
10. **The structure tested against AI.** Round 1 compares structures with both story models on real stories before the
    script model is fixed (flat vs hierarchical ids in the menu, settings as words vs `name:value`, with vs without
    marked light sources); round 2 adjusts and re-measures; round 3 runs the finished writer end to end; round 4
    adjusts and re-measures. Half the prompts are not cuddly (red light, a failing lamp, a gloomy rainy day, a dark
    cellar, a looming shadow, a storm at night). Counts only are committed.
11. **Documentation.** ADR-0030, the ADR-0022 amendment "v6", the ADR-0028 amendment, the effects catalog moved to the new
    state, the module pages, `TASKS.md`, `docs/log.md`.

**Out of scope:** plan B's pieces and props (`effect:`, `prop:`, `prop-set:` tags, the Effects and Props tabs, a
family's piece replacing a built-in sprite, prop steps, the AI scan setting those tags, hierarchical tag words); cast
and moving shadows (plan "Shadows"); snow on the ground, light trails, glow motion on glow steps, sounds and
expressions (catalog: "idea"); uploaded effect definitions (the extensibility spike); renaming the AI scan's answer key
(Q2); a new step kind (none is added: lights, changes of light, storms and the shadow area are stage effects; steady
states are looks and look steps).

## Repository and architecture
**Evidence at the baseline** (adapt per the next section):
- Script model: `lib/features/stories/script/domain/timeline_step.dart` (`StageEffectStep(kind, target, intensity,
  colour, at, direction, duration, variant)`, `StageEffectEnd(kind)`, `StageEffectKind` (10 values, `lasting`,
  `isLight`), `FigureEffectStep(role, kind, strength, direction, duration)`, `FigureEffectKind` (11 values), `MoveStep`,
  `LightStep`, `GlowStep`, `LookStep`, `WashStep` (region `stage|sky|ground|target`, blend `tint|glow|shade`)),
  `lighting.dart` (`LightTarget`: role, point, light source by word and index, figure; `WashSpec`), `look_id.dart`
  (`LookId`, lower camel with one dot), `look_vocabulary.dart` (`LookVocabulary.entries(LookAxis)`, `LookEntry`),
  `backdrop.dart` (`Change`, `ChangeColour {black, night, paper}`), `script_validation.dart:545–568` (sparkle-only
  target, burst kinds), `script_length.dart:65`, `script_limits.dart` (`defaultEffectStrength` 0.6,
  `TimingDefaults.sparkle` 2.4 s, `thunder` 1 s, `effectFade` 1 s).
- Storage: `lib/features/stories/library/data/story_format_json.dart:18` (`storyFormatVersion = 5`),
  `story_format_reader.dart` (`figureEffect`, `stageEffect`, `stageEffectEnd` read by `enumValue`),
  `story_format_writer.dart`, `story_format_lighting_{reader,writer}.dart`, `story_format_migrations.dart`
  (`_V4ToV5`), `schema/story.v5.schema.json`, fixtures `test/fixtures/stories/v1`–`v5`, the test stories
  `test/fixtures/test_stories/` (sample pack 2's, ADR-0029: a CI test keeps them loadable).
- Writer: `lib/features/stories/writing/data/llm/story_llm_format.dart` (`storyLlmFormatVersion = 2`,
  `stageEffectWords`, `figureEffectWords`, `stageEffectOf`, `lastingEffectsIn`, `stageEffectEndsOf`,
  `figureEffectOf`), `story_llm_mapping.dart:520–590` (only the kind is kept), `story_llm_instructions.dart:57` (the
  effect line), `staging_format.dart`, `staging_mapping.dart`; `writing/domain/story_request.dart` (`_lightKinds`,
  `lightKindWord`). AI wishes: `lib/features/stories/ai_wishes/domain/ai_wish.dart` (`AiWishKind`, open).
- Tags: `lib/features/resources/domain/tag_set.dart` (`TagCategory.light`, `.glow`, `lightCategories`, fixed words),
  its readers in `drawings` (`drawing_analysis.dart`, `drawing_lights.dart`, `ai_scan/presentation/light_fields.dart`,
  `ai_labels.dart`), `stories/stage_sets/data/library_light_lookup.dart`,
  `theater/performance/presentation/stage_theater_images.dart`; labels `tagCategoryLight` in
  `lib/core/l10n/app_{en,de}.arb`; the scan's prompt `drawings/ai_scan/data/ai/scan_request.dart` takes the category
  ids as keys.
- Theater: definitions `assets/theater/looks/{times,weathers,moods,seasons,variants,toolkit}.json` (schema
  `looks/data/schema/looks.v1.schema.json`; a time definition has `night`, `grade`, `sky`, `glows` per sky body and
  lamps, `corner` sun/moon, `light`), the part `looks` (`look_definition.dart`, `look_catalog.dart`, `look_codec.dart`,
  `resolve_scene_look.dart`, `theater_look_vocabulary.dart`); `effects/domain/effect_look.dart`, `effect_rules.dart`;
  renderers in `effects/presentation/` (`StageEffects`, `StageLight`, `PaperParticles`, `variant_recipes.dart`,
  `DirectedLight`, `MagicGlow`, `ColourWash`, `ThunderFlash`, `PaperRainbow`, `FigureEffectLayer`,
  `StageTransition`); wiring in `stage/presentation/theater_game.dart` (1,353 lines) and `scene_look_layer.dart`.
- Eval: `test/eval/story_eval.dart` (`rewriteRequest` rewrites the request's text parts, not its instructions),
  `story_inputs.dart` (inputs name the committed made-up photos; `storyInputsSkip` skips on another
  `KRITZEL_PHOTOS_DIR`), `story_effects_inventory.dart` (the effects spike's inventory), `story_spike_records.dart`,
  `ai_wishes_report.dart`, `test/support/test_photos.dart` (`photosDir`, `recordsDir`); the key
  `KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"` (never printed). Earlier writer runs
  cost about 0.0018 USD a story (Muse Ember 1.1) and 0.0021 (Haiku 5.5), repair included
  ([story modifiers](../evaluations/story-modifiers.md)).
- Real material (local, git-ignored, never committed): `/Users/patric.sherif/private/development/kritzel-theater/samples/`
  with `real-set/` (the six real photos in the made-up set's layout, `scan-answers/`, `lights.json`), `eval-records/`
  (the removed evaluation records under their `docs/evaluations`-relative paths, among them `story-generation/` and
  `story-modifiers/` with the kept writer answers) and `demo_pack/`; its `README.md` says how to point a harness at it.
  The committed made-up set `test/fixtures/drawings/photos/` (17 photos, `lights.json`) has sky, water, roads and a
  night camp.

**Adapting to what came before** (not on `main` at the baseline). Before T2 the executor reads `main` and records in
the execution notes what each plan delivered, then works on that state:
- *review-fixes-lighting-looks*: `LightTags` in `resources` (the one reader of the light and glow words; T6 renames its
  category there), `lookCatalogProvider` as the one catalog source (T7 adds the effects to it), the exhaustive switches
  over the twin enums (T4 removes `StageEffectKind` and `FigureEffectKind` from them and from the enum test).
- *story-maker-part*: `stories/maker` above `writing`; the writer's format and mapper stay in `writing` (T10).
- *editor-scene-looks*: the lighting wiring left `theater_game.dart` for a `StageLighting` helper and the stage always
  plays looks; T8/T9 put the effect play there or in `SceneLookLayer`, never back into `theater_game.dart`.

```mermaid
flowchart LR
  subgraph resources_["resources"]
    TC["TagCategory.lightsource (renamed from light)<br/>glow words + yellow, orange, colourful, cold, neutral"]
  end
  subgraph stories_["stories"]
    R["script: EffectId (hierarchical), resolveEffect,<br/>EffectEntry, EffectCategory (new)"]
    S["script: StageEffectStep / FigureEffectStep v6,<br/>AmbientSource scene|sky (changed)"]
    W["writing/data/llm: LLM format 3 (changed)<br/>states → look / LookStep, changes → transition"]
    L["library/data: format v6 + migration v5→v6 (changed)"]
    AW["ai_wishes: kinds effect, effectTail"]
  end
  subgraph theater_["theater"]
    LK["looks: effects.json (categories, ids, details,<br/>aliases, tint rules), times.json tags,<br/>aliases and darkRoom (new)"]
    ST["stage: StageLighting / SceneLookLayer<br/>play resolved effects (changed)"]
    EF["effects: light tint + flicker, timeChange,<br/>hail, leaves, float, peek, arc/roll,<br/>colourful, shadow area (new)"]
  end
  EV["test/eval: effect_structure_eval,<br/>rounds 1-4 (new)"]
  W --> R
  W --> S
  W --> AW
  L --> S
  LK -.->|"implements LookVocabulary.effects()"| R
  ST --> R
  ST --> LK
  ST --> EF
  TC --> W
  TC --> ST
  EV --> W
  EV --> R
```

**Binding model (format v6):**
```dart
// stories/script/domain/effect_id.dart
extension type const EffectId(String id) {
  // segments joined by ':', each [a-z][a-z0-9]*(-[a-z0-9]+)*; 1..5 segments; at most 80 characters.
  // The first segment is the category; a one-segment id is the category's own definition (`light`).
  String get category; List<String> get segments; EffectId? get parent; bool get wellFormed;
}
abstract final class EffectIds { /* what the migration and the script name: magic:sparkle, light:warm,
  transition:day-to-night, transition:night-to-day, weather:rain|wind|clouds|snow|thunder|rainbow, figure:bow … */ }

/// Named settings beyond the step's fields: name (lower camel, ≤ 40) → a word (≤ 40) or a number. Open: the theater
/// reads the names its definition declares; `more` keeps the writer's words nothing could read (never dropped).
final class EffectSettings { final Map<String, Object /* String | num */> values; … }

final class StageEffectStep extends TimelineStep {
  final EffectId effect;          // as written (repaired only in form, e.g. case); resolved at play time
  final RoleId? target;           // around whom it plays (any effect; the theater decides how)
  final double strength;          // 0..1, default 0.6 (was intensity)
  final int? colour;              // ARGB; colour words go to settings.tint / settings.colours
  final StagePoint? at;
  final double? direction;        // degrees
  final Duration? duration;       // how long it plays; for a change of light: how long the change takes
  final LookId? variant;
  final LightTarget? source;      // a light's source; null = AmbientSource('scene')
  final EffectSettings settings;
}
final class StageEffectEnd extends TimelineStep { final EffectId? effect; final String? category; } // both null: all
final class FigureEffectStep extends GestureStep { RoleId role; EffectId effect; double strength;
  StageSide? direction; Duration? duration; EffectSettings settings; }
final class AmbientSource extends LightTarget { final LookId id; } // `scene`, `sky`; unknown plays `scene`
// MoveStep: + arc (0..0.5 of the stage height, 0 = straight), + roll (bool).  EnterStep: + peek (bool).
// LightStep: + flicker (LookId? null = none), + edge (LookId? null = soft).  ChangeColour: + day, + sunset.

// stories/script/domain/effect_vocabulary.dart (pure; implemented by the theater through LookVocabulary)
// LookVocabulary: + Future<EffectVocabulary> effects();
final class EffectVocabulary { List<EffectCategory> categories; List<EffectEntry> entries; }
final class EffectCategory { String id; Map<String, List<String>> aliases; EffectId defaultId; }
final class EffectEntry { EffectId id; Map<String, String> labels; String writerHint;
  Map<String, List<String>> aliases;            // words, phrases and tag paths, per language
  Map<String, EffectSettingSpec> settings;      // name → allowed words or a number range, default, hint
  Map<String, EffectDetail> details;            // tail word → a setting value or a variant
  EffectPlace on;                               // stage | figure
  LookId? state; }                              // a steady state: the time look it sets (time:, dark:),
                                                // built from times.json, not from effects.json (isaqb H1)
final class ResolvedEffect { EffectEntry entry; EffectSettings settings; List<String> unknownTail;
  ResolvedHow how; }                            // exact | trimmed | alias | stem | categoryDefault |
                                                // categoryRepaired | unknownCategory
ResolvedEffect? resolveEffect(String words, EffectVocabulary vocabulary); // pure, see "Behaviour that binds"
```
Stored JSON v6: `{"type": "stageEffect", "effect": "light:lamp:cold", "strength": 0.3, "source": {"type":
"lightSource", "kind": "lamp", "index": 0}, "settings": {"flicker": "stutter"}}`; `{"type": "figureEffect", "role":
"mimi", "effect": "figure:float", "strength": 0.6, "settings": {}}`; `{"type": "stageEffectEnd", "category":
"weather"}`; an ambient source is `{"type": "ambient", "id": "scene"}`.

**Behaviour that binds:**
- *Resolution (`resolveEffect`, pure, in `stories/script`; the writer's mapper and the theater both call it with the
  vocabulary, so there is one rule and one word list):*
  1. Split the text into the id (the first token with a `:`, or the first words an alias names) and the words after it.
  2. Category: the first segment, or a category alias (`transitions` → `transition`, `lights` → `light`); if the first
     segment is no category but the second-level word of exactly one category, prefix it and mark `categoryRepaired`
     (`storm:rain:lightning` → `weather:storm:rain:lightning`); otherwise `unknownCategory` (kept, not played).
  3. Descend segment by segment while the next segment is a child's last word or one of a child's aliases
     (`weather:storm:lightning` → `weather:storm:thunder`).
  4. The remaining segments, then the words after the id, are read in order as: a detail of the reached definition
     (or of an ancestor), a value of exactly one of its declared settings (`cold` → `tint:cold`), `name:value` of a
     declared setting, `lightsource:<word>` (the source), a strength, place, speed or colour word; anything else goes to
     `unknownTail` and `settings.more`.
  5. If the reached node is the category itself and no word matched, an alias or word stem within the category
     (`weather:sandstorm` → `weather:storm` by "storm"), else the category's default (`categoryDefault`).
  6. Precedence of values: the step's own non-default field (`strength`, `seconds`, `x`/`y`, `side`) > an explicit
     `name:value` > a tail segment or a plain word > the definition's default > a derived value (the tint rules) > the
     final fallback. The stored `effect` keeps the writer's id (form-repaired only); the theater resolves again at play
     time, so a later definition improves an old story.
- *A definition* (`assets/theater/looks/effects.json`, axis `effect`, the looks envelope at version 1, the schema
  extended additively): a `categories` list (id, labels, aliases, default id) and `definitions` with `id`, `labels`,
  `writerHint`, `aliases` (`en`, `de`), `on`, `lasting`, `seconds`, `settings`, `details`, `replaces` (what a new
  lasting part of it replaces: by default the same renderer; `shadow:area` keys by target or region, at most three at
  once; isaqb H3), and `plays`: a list of renderer parts `{renderer, variant?, strength?, …parameters}`
  over the existing renderers (`sparkle`, `clouds`, `rain`, `snow`, `wind`, `thunder`, `rainbow`, `fog`, `particles`,
  `wash`, the figure moves) plus the new `light`, `timeChange`, `leaves`, `hail` (a `rain` recipe), `float`. A child
  inherits its parent's `settings`, `details` and `plays` unless it gives its own. Every definition's parent exists
  (the category's own definition for two-segment ids). A part replaces the lasting part of the same `replaces` key
  (one stream per weather kind, one light effect at a time, one change of light at a time); `end` of an effect ends its parts, of a category
  every lasting effect of it.
- *State entries live with the times (isaqb H1):* each definition in `times.json` gains `tags` (its state ids, e.g.
  `sunset`: `time:evening`, `time:sunset`; `night`: `time:night`, `dark:night`; `darkRoom`: `dark:room`) and `aliases`
  (`en`, `de`: evening, Abend, dark cellar, …); `effects.json` declares `time` and `dark` as state categories without
  definitions of their own, and `TheaterLookVocabulary.effects()` builds their `EffectEntry`s (with `state`) from the
  time definitions, so each time's words have one home and the scene look reader and the effect resolver read the
  same list.
- *Steady states vs changes:* a state id (`state` set) written as an effect before the scene's first `say` becomes the
  scene's look time (the mapper sets it; a written scene look time is overridden and the override counted); later it
  becomes a `LookStep` changing the time at the look's normal pace. If a stored story has a state id as an effect step
  (hand-written, or an older writer), the theater plays it as that look step. A `transition:*` effect plays a path over
  its `duration` (defaults: day-to-night 2 s, night-to-day 2 s, sunset 6 s, sunrise 6 s, lights-out 0.6 s, lights-on
  0.6 s) while the scene plays on; it takes 1 s in the timeline; its `end` brings the scene's earlier time back; under
  reduced motion it changes at once. A scene look word or look step may also use the state ids and their aliases
  (`evening`, `time:evening`, `dark:room`): the scene look reader resolves an unknown time word through the same
  vocabulary (the state entries above).
- *Light effect:* `source` resolved like a light step's target (a light source by word and index, a role, a figure,
  `scene`, `sky`); a named source the scene lacks plays as `scene` (counted in the stage's notes); `shape` default:
  `glow` on a drawn source plus `pool` when the stage is dark (night, `darkRoom`, a strong mood darkness), `wash` when
  it is bright and the source is `scene` or `sky` (`sky` from above); `edge:hard` sharpens the pool's and beam's rim
  and raises their contrast; `flicker` is a brightness wobble on the stage clock (`stutter`: irregular drop-outs); it
  adds light (glow blend, never shade or multiply). A beam (`shape:beam`, a source and a target) is stored as a
  `LightStep` with the tint as its colour and `flicker`/`edge` (Decision 6).
- *Tint when unset* (`effects/domain/light_tint.dart`, pure; rules as data in `effects.json` under the category
  `light`, first match wins): (1) the source figure's `glow:` colour tag; (2) the preset's tint (candle, fire warm;
  sun golden, at sunrise or sunset orange; moon, star cold; magic its glow colour or `changing`); (3) the mood look
  (`spooky` cold, `serious` and `boring` neutral, `exciting` neutral, `cheerful`, `calm`, `dreamy`, `sadHopeful` warm);
  (4) the weather for `scene` and `sky` sources (`rainy`, `foggy`, `stormy`, `snowy` cold); (5) the time for `scene` and
  `sky` (`night`, `moonlitNight` cold; `darkRoom` neutral); (6) warm. Rounds 1–4 may change the table (data only).
- *Shadow area:* `shadow:area` plays a `wash` part with blend `shade` (its existing strength cap 0.45) around the
  target, at the point, or over a region (`region:ground|sky|stage`), shape soft; strength soft 0.15, normal 0.3,
  strong 0.45.
- *Script rules without knowing every effect:* the step's timeline length is `TimingDefaults.effectFade` except for the
  bursts the script names (`magic:sparkle` 2.4 s, `weather:thunder` 1 s, or `duration` when given); validation checks
  the id's form, a target's role (in the cast, on stage), a figure effect's role on stage, `duration` ≤
  `maxEffectDuration`, strength 0..1, settings' name and value forms and at most 12 settings; `effectTargetNotAllowed`
  goes; the peek is an `EnterStep` with `peek: true` (the role must be off stage and stays off stage).
- *Failure behaviour:* a malformed id is a validation error (the mapper never writes one: an unreadable effect text
  becomes a stage wish, as today); a well-formed unknown id or tail plays its nearest and is kept; an unknown setting
  name or word is kept and ignored; a number out of a setting's range is clamped by the theater.

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Effect ids | `EffectId` `category[:word…]`, 1–5 segments (one segment: the category's own definition), general to specific, its own type beside `LookId`; a definition's parent is its id minus the last segment; categories at start `weather`, `light`, `transition`, `magic`, `figure`, `shadow`, and the state categories `time`, `dark` | The owner, answers 1 and 5: "weather:storm:rain … from unspecific to more detailed … chain more words". Trimming gives every deeper id a meaning even before it is defined. Rejected: flat `category:word` only (no room for detail), closed enums (ADR-0026) | owner, ADR-0026 |
| 2 | Where effects are defined | Theater data, `assets/theater/looks/effects.json` in the part `looks`, same codec, catalog and source port; the writer and the stage read it through `LookVocabulary.effects()` | Looks are data already (ADR-0028); one catalog | ADR-0028 |
| 3 | Stored form | Format v6 (table in T5); `intensity` → `strength`; schema, fixtures, test stories follow | CLAUDE.md asks for a bump, schema and migration; the owner doesn't mind migrations, and the table keeps old stories playing. An old `light` plays as `light:warm` | owner, CLAUDE.md |
| 4 | Settings in the writer's answer | Tail segments and words after the id in `text`; `name:value` for declared settings; the fields `who`, `to`, `x`, `y`, `side`, `seconds`, `strength` keep their meaning; no new schema field. Round 1 decides what the menu *shows* (words, `name:value`, or both); the reader accepts all | Owner, answer 4 of the evaluation; tested per the owner's "find the best structure" | owner |
| 5 | One resolver | `resolveEffect` in `stories/script/domain`, pure, used by the writer's mapper (write time: report) and the theater (play time: play); the definitions' aliases are the one word list | Two resolvers or word lists would drift (isaqb G1 of revision 1). Placed in the bottom part both already reach (`theater → stories`) | isaqb, ADR-0029 |
| 6 | Light | `light` with presets and the settings of Outcome 3; tint is a setting, not the meaning; never darkens; a beam is stored as `LightStep` (+ `flicker`, `edge`); the writer's `light` action stays the short way to a beam | The owner, answer 2: "light is not always warm light … ideally the ai specifies warm or cold … warm as default is acceptable". One stored form per shape | owner |
| 7 | Tint when unset | The rule table of "Behaviour that binds", data in `effects.json`, evaluated by the theater at play time; warm last | The owner: "if unspecified we can also adjust by mood and weather and time of day". Data, so rounds 1–4 tune it without code | owner |
| 8 | Steady vs change | States (`time:*`, `dark:*`) are looks and look steps; changes are `transition:*` effects; the aliases split by word class (Outcome 5); T1 counts where real writers put each word | The owner, answer 4: "evening meaning constant half-light, day just meaning daylight for the whole scene". Revision 1 mapped "evening" to a change; that was wrong | owner, evaluation |
| 9 | Light sources | `TagCategory.light` → `lightsource` (`byId('light')` returns it); words unchanged; UI "Light source" / "Lichtquelle"; virtual sources `scene` (indirect light on everything, the default) and `sky`; no `background`; the AI scan keeps its wire key `light` until plan B (Q2) | The owner, answer 3: "background or scene either is ok, we just need one to mean indirect light on everything" — `scene` because the writer already speaks of scenes and "background" is also a picture layer (`BackdropItem`) | owner |
| 10 | Storms and weather | `weather:storm` and its children (Outcome 7); variants as details; a bare storm / Sturm is a gale; a thunderstorm needs thunder or lightning words; cloudburst is a downpour | The owner: "semantically it should be accurate and correct"; writers used storm words in at most 5 free texts, so the rounds' storm prompts check the aliases | owner, evaluation |
| 11 | Darkness with a source | The time `darkRoom` in `times.json` (night 1, no sky bodies, no corner sky, lamps 1) with the ids `dark:room` and `dark:night` (= `night`); `transition:lights-out` / `lights-on` | The owner: "inside rooms are dark if there are no lamps … darkness with source: night or with source: unlit room". Data only (ADR-0028); not a new axis, so the scene look's format stays | owner, repo |
| 12 | Writer format | LLM format 3: the effect menu comes from the vocabulary (categories, ids, short hints, settings with their words), in the form round 1 picks; old words stay aliases; no schema change | ADR-0028's pattern | ADR-0028 |
| 13 | Colours | Colour words of Outcome 3; `colourful` = five colours at once, unlike `changing`; glow variants `glow.yellow`, `.orange`, `.colourful`, `.cold`; the glow tag words gain yellow, orange, colourful, cold | Owner, answer 3 of the evaluation; "red light" and cold lamps (answer 2 on rev 1) | owner |
| 14 | ADR | ADR-0030 "Effects are open hierarchical ids with named settings" (accepted with this plan's approval); ADR-0022 amendment "v6"; an ADR-0028 amendment (the `LookVocabulary` port gains `effects()`, the time definitions gain `tags` and `aliases`, the axis `effect`; isaqb H5) | A persisted contract, an extensibility rule and a changed public port | CLAUDE.md |
| 15 | Assess and adjust | Four rounds (T3: 1 structure, 2 adjust; T12: 3 the finished writer, 4 adjust), thresholds below, caps 0.02 pilot + 0.30 + 0.10 + 0.15 + 0.15 + 0.08 reserve = **0.80 USD**; the separate spike "How models use effects, props and lights" is merged: its light source and scene questions are round 1's, its props question is plan B's final assess-and-adjust task | The owner: "Everything needs to be tested against AI and real stories to find the best structure", "you can use also more of the credits if sensible", "maybe we merge those two as final assessment and adjustment". About 0.0022 USD a story with the longer menu: 128 + 32 + 60 + 60 stories + pilot ≈ 0.62, reserve for a third prototype round or repairs. Under the suggested 1.00 because that is enough and every cent costs 1.25 with tax | owner |
| 16 | Real stories | T1 reads `samples/eval-records/` (0 USD); the rounds write on the real set's photos (`samples/real-set/`, inputs built from its recorded scan answers, text only) and, for weather, sky, water and roads, on the made-up set; raw output only in `../kritzel-theater-evaldata/effects-round-2/`; committed: counts, never a story sentence, figure name or title | The owner: real pictures "for anything that flows into our development"; made-up ones "if they fit better" | owner |
| 17 | Shadows | Plan A: the category `shadow` with `shadow:area` over the shade wash, shadow prompts in every round (what words writers use); the plan "Shadows" (single plan after this one, before the M5 batch, size M, planned from round 1's counts): cast shadows of every figure away from the strongest placed light (a light effect's source, a beam, the time's low sun or moonlight; `shadow:cast` with a `source` forces one, a virtual source gives soft contact shadows) as the figure's silhouette darkened, skewed and blurred on the ground, and moving shapes (`shadow:looming`: a role's or figure's big silhouette on the backdrop; `shadow:passing`: a blob, cloud, wings or a figure's silhouette sweeping across) | A cast shadow needs a light direction from every kind of light, a per-figure silhouette pass and a frame-time check on a tablet (as `FigureLightGlow`, `figure_light_glow.dart`); with the moving shapes about four tasks, which would take plan A past L. The area costs no renderer and lets the rounds measure shadow words first | owner, repo |

## Tasks
Each task ends with a commit on the branch and an execution-notes line (CLAUDE.md "stays resumable"). Every paid round
notes before it starts: the key's usage (via OpenRouter's key endpoint, never the key), the round's cap, and after it:
the usage, the spend, the number of requests, that every request was text only with `data_collection: deny`, and that
`git status` shows no raw answer.

### T0 — Read what came before
- Behaviour: confirm the three review-fix plans are merged (each plan's `Done` line); note what they changed in the
  paths above (`LightTags`, `StageLighting`, `lookCatalogProvider`, the twin-enum switches); check that
  `samples/eval-records/story-modifiers/`, `samples/eval-records/story-generation/` and `samples/real-set/scan-answers/`
  exist; read the eval key's limit and usage (expected: limit 10 USD, about 0 used).
- Check: `git log --oneline origin/main` shows the merges; the key endpoint answers.
- Stop if: a review-fix plan isn't merged (this plan waits), the real material is missing (ask the owner), or the key
  has less than 1 USD left.

### T1 — Words on the kept real stories (0 USD, local)
- Behaviour: a harness `test/eval/effect_words_inventory.dart` (reusing `story_spike_records.dart`'s readers; a dry-run
  test on a tiny made-up fixture) reads the writer answers under `KRITZEL_EVAL_RECORDS_DIR` (the owner's
  `samples/eval-records/`; unset: the test skips) and counts, per word and per model: transition colours `day`/`sunset`
  with the next scene's look time; state words (evening, dusk, morning, night, moonlight, dark, dim, Abend, Nacht, …)
  and change phrases (night falls, gets dark, the sun sets, lights go out, es wird …) by position (before the scene's
  first line or later) and whether a night was already playing; `light` with and without a night, with its tint words
  (warm, cold, red, …); indoor darkness words (room, cellar, cave, lamp off); storm, gale, hail, blizzard, downpour,
  cloudburst, thunder and lightning words with what else the scene shows; shadow words; gloomy and dramatic words
  (gloomy, sinister, eerie, harsh, flicker, red); strength, place, colour and speed words per effect. JSON counts to
  `build/effect_words/`; committed: counts only.
- Then: fixes the first alias tables, the steady-vs-change word lists and Decision 8's cover-colour inference (if more
  than a quarter of the scenes after a `day` or `sunset` cover name no matching time, the mapper sets the time); every
  change from the defaults above is an execution-notes line with its count.
- Paths: `test/eval/effect_words_inventory.dart`, `test/eval/effect_words_inventory_test.dart`,
  `test/eval/fixtures/effect_words/` (made up), `docs/evaluations/effect-words.md` (new: method and counts).
- Check: the dry-run test passes; the real run writes counts; `git status` shows no file from `samples/`.

### T2 — Effect ids and their resolution (pure)
- Behaviour: `EffectId`, `EffectIds`, `EffectSettings`, `EffectVocabulary`, `EffectCategory`, `EffectEntry`,
  `EffectSettingSpec`, `EffectDetail`, `ResolvedEffect` and `resolveEffect` in `stories/script/domain` as "Behaviour
  that binds" says; `LookVocabulary.effects()` (the theater's implementation and the test fakes return an empty
  vocabulary until T7); the barrel exports them with `show`. No step or format change yet.
- Paths: `lib/features/stories/script/domain/effect_id.dart`, `effect_vocabulary.dart`, `effect_resolution.dart`,
  `look_vocabulary.dart`, `lib/features/stories/script/script.dart` (and the model entry), the theater's
  `theater_look_vocabulary.dart` (empty `effects()`), test fakes, `test/features/stories/script/effect_*_test.dart`.
- Check: `flutter test test/features/stories/script`; tests for every resolution step: exact, child by alias
  (`weather:storm:lightning`), trimmed with a detail (`weather:storm:rain:lightning`), setting value in the tail
  (`light:lamp:cold`), `name:value` and `lightsource:lamp` after the id, category alias (`transitions:sunset`),
  category repaired (`storm:rain`), stem (`weather:sandstorm`), category default, unknown category, unknown tail kept,
  precedence of values, five-segment limit.

### T3 — Assess rounds 1 and 2: the structure (paid, at most 0.42 USD with the pilot)
- Behaviour:
  - Harness `test/eval/effect_structure_eval.dart` with a dry-run test (recorded fake answers, no key): builds the
    app's real writer request (format 2) and replaces the effect line of the instructions and the matching staging
    lines with an *arm*'s menu (`rewriteRequest` gains an instructions rewrite, strict); reads each answer's `effect`,
    `end`, `look`, `light` and stage-wish texts and resolves them with T2's `resolveEffect` against a draft vocabulary
    `test/eval/fixtures/effect_structure/vocabulary.json` (the first draft of T7's `effects.json`: every id of this
    plan, the flat arm's ids such as `weather:rainstorm` as aliases of the hierarchical ones so both arms score on the
    same vocabulary; `shadow:looming`/`passing`/`cast` left out on purpose to see what writers invent).
  - Inputs for any photo folder: `story_inputs.dart` gains `folderInputs(photosDir)` (one single-stage-set input per
    photo from its recorded scan answer, the figures' tags and light words as the app would send them; no named
    figures), so the rounds run on `KRITZEL_PHOTOS_DIR=<samples/real-set>` without `storyInputsSkip`.
  - Job set J16: 4 jobs without a prompt on real-set inputs; 9 prompts on real-set inputs and 3 weather or sky prompts
    on made-up photos (`kite-over-the-meadow`, `boats-on-the-lake`, `road-by-the-river-sideways`), German and English
    alternating, in four families of three: *light* (a cosy candle-lit evening; a cold moonlit walk; a red warning
    light and a failing lamp in a cellar), *darkness and time* (a picnic in the evening for the whole scene; night
    falls during the story; the lights go out in a room), *weather* (a thunderstorm; a blizzard; drizzle that becomes a
    downpour), *shadow and gloom* (a looming shadow on the wall; a gloomy rainy day, sad; a spooky shadow passes).
    Each prompt carries a label of what it asks (steady or change, tint, darkness source, storm kind) for the scoring.
  - **Pilot** (≤ 0.02): 8 stories, one per arm and model, to check the rewrite, the scoring and the cost per story.
  - **Round 1** (≤ 0.30): four arms × both `story` models × J16 = 128 stories. Arms: *S1* flat ids `category:word`
    with settings as words; *S2* hierarchical ids with settings as words; *S3* hierarchical ids with settings as
    `name:value`; *S2u* S2 without marked light sources (the request's light words stripped).
  - Scores per arm and model: well-formed ids; resolved how (exact, trimmed, alias, stem, category default, unknown
    category); depth used; unknown tails; tint given when asked and matching; source named and correct (S2 vs S2u);
    steady vs change matching the label; light used where darkness was asked; the not-cuddly prompts' asked mood
    present (dark, red, cold, harsh, gloomy); storm kind matching; shadow words written (forms and counts, for the plan
    "Shadows"); answers valid after repair; cost.
  - Choice: the arm with the most effects resolved exactly or by trimming; S2 over S1 unless S1 is better by more than
    5 points (the owner asked for hierarchy); S3 only if better than S2 by more than 5 points; marked sources stay in
    the request unless S2u is not worse. The choice fixes Decision 4's menu form and Decision 12's menu.
  - **Round 2** (≤ 0.10): adjust the chosen arm's menu, aliases, tint table and steady/change wording by round 1's
    misses (each change an execution-notes line), then J16 × both models again (32 stories). Thresholds: well-formed ≥
    95 %; exact or trimmed ≥ 85 %; unknown category ≤ 2 %; steady/change right ≥ 80 %; tint right where asked ≥ 80 %;
    light where darkness was asked ≤ 5 %; the not-cuddly mood present ≥ 80 %; valid after repair ≥ 98 %. A missed
    threshold gets one more adjusted run from the reserve (≤ 0.08), then the best result stands and the miss is
    listed in the PR.
  - Raw answers in `../kritzel-theater-evaldata/effects-round-2/round-<n>/`; counts and the choice to
    `docs/evaluations/effect-words.md` ("Structure rounds"); the draft vocabulary as adjusted becomes T7's input, and once T7 ships `effects.json` the
    harness reads the shipped file through the codec and the draft fixture is deleted (one vocabulary; isaqb H4).
- Paths: `test/eval/effect_structure_eval.dart`, `test/eval/effect_structure_eval_test.dart`,
  `test/eval/effect_structure_eval_dry_run_test.dart`, `test/eval/fixtures/effect_structure/`,
  `test/eval/story_eval.dart` (instructions rewrite), `test/eval/story_inputs.dart` (`folderInputs`),
  `docs/evaluations/effect-words.md`.
- Check: the dry-run test passes; spend and privacy lines in the execution notes; `git status` shows no raw answer.
- Stop if: a round would pass its cap plus the unspent caps before it, or the total would pass 0.80 USD.

### T4 — The script model of format v6
- Behaviour: the v6 fields of `StageEffectStep`, `StageEffectEnd`, `FigureEffectStep`, `MoveStep` (`arc`, `roll`),
  `EnterStep` (`peek`), `LightStep` (`flicker`, `edge`), `AmbientSource`, `ChangeColour.day` and `.sunset`; validation
  and length as in "Behaviour that binds"; `StageEffectKind` and `FigureEffectKind` leave the script (users move to
  ids; the theater's `EffectKind` stays its renderer list).
- Paths: `lib/features/stories/script/**`, every compile-affected user in `lib/`, `test/`, `tool/` (mechanical moves to
  ids), the twin-enum test of review-fixes-lighting-looks.
- Check: `flutter analyze`; `flutter test test/features/stories/script`; tests for settings forms, the peek's off-stage
  rule, the burst lengths.

### T5 — Storage format v6
- Behaviour: reader and writer for the v6 fields; `storyFormatVersion = 6`; `schema/story.v6.schema.json`; migration
  v5 → v6 (older versions chain through it): stage kinds sparkle → `magic:sparkle`, night → `transition:day-to-night`,
  day → `transition:night-to-day`, light → `light:warm`, rain/wind/clouds/snow/thunder/rainbow → `weather:<kind>`;
  `intensity` → `strength`; figure kinds → `figure:<kebab-case>`; `stageEffectEnd.kind` → `effect` by the same table.
  Unknown keys stay extras. Fixtures `test/fixtures/stories/v6/` (good: every new field, a one-segment id `light`, a deep id, an unknown tail,
  unknown settings; bad: malformed id, six segments, settings over 12, a non-finite number setting); every v1–v5
  fixture migrates; the test stories load through the migration (rewritten in v6 by the codec if their test asks for
  the current version). `docs/modules/stories.md` "Storage format" becomes v6.
- Paths: `lib/features/stories/library/data/**`, `test/fixtures/stories/v6/`, `test/features/stories/library/**`,
  `test/fixtures/test_stories/` (only a mechanical migration), `docs/modules/stories.md`.
- Check: `flutter test test/features/stories` and the test stories' format test pass.

### T6 — Light source tags and colour words
- Behaviour: `TagCategory.lightsource` (id `lightsource`, `byId('light')` → it); `lightCategories`, `LightTags` and
  every reader follow; glow words + `yellow`, `orange`, `colourful`, `cold`; labels `tagCategoryLightsource` ("Light
  source" / "Lichtquelle"; the old key removed); the scan request keeps the wire key `light` and reads it into
  `lightsource` (one mapping beside the request, tested); the writer's request names a figure's light words as
  `lightsource:<word>` (if round 1 kept marked sources); the light source words are named once in `stories/script`
  (beside `LightSourceTarget`) and `story_request.dart`'s `_lightKinds`/`lightKindWord` use them (the `TASKS.md`
  follow-up "isaqb G3 on the review-fixes plans").
- Paths: `lib/features/resources/domain/tag_set.dart` (and `LightTags`' file), `lib/features/drawings/**` (labels,
  `light_fields.dart`, `drawing_analysis.dart`, the scan request/answer mapping), `lib/features/stories/**` readers,
  `lib/features/theater/performance/presentation/stage_theater_images.dart`, `lib/core/l10n/app_{en,de}.arb`, tests.
- Check: `flutter test test/features/resources test/features/drawings test/features/stories`; a stored `light:lamp`
  reads as `lightsource:lamp` and is written back as `lightsource:lamp`.

### T7 — The definitions
- Behaviour: `assets/theater/looks/effects.json` from T3's adjusted draft: the categories (with aliases and defaults:
  `weather` → `weather:clouds`, `light` → `light`, `transition` → `transition:day-to-night`, `magic` →
  `magic:sparkle`, `figure` → `figure:wobble`, `shadow` → `shadow:area`, `time` → `time:day`, `dark` → `dark:night`),
  every effect id of Outcomes 1–9 with labels, writer hint, aliases, settings, details, `replaces` and `plays`, and the
  tint rules; the schema gains the `effect` axis and the `categories` list (additive, version 1); the codec reads them (an
  unknown renderer skips the definition with a note; a definition without its parent is a note; the shipped file loads
  without notes); `LookCatalog` holds the vocabulary; `TheaterLookVocabulary.effects()` returns it with the state entries built
  from the times; `times.json` gains `darkRoom` and, on every time, `tags` and `aliases` (T1's and T3's lists); `variants.json` gains `glow.yellow`, `.orange`, `.colourful`, `.cold`, `rain.hail`; `toolkit.json` gains
  `particles.fireflies`, `.confetti`, `.risingStars`.
- Paths: `assets/theater/looks/*.json`, `lib/features/theater/looks/**`, `test/features/theater/looks/**`.
- Check: `flutter test test/features/theater/looks`; tests: every id well formed and unique, every parent exists, every
  alias resolves to one id per language, each category has a default that exists, every state names a time that
  exists, every setting a definition declares is read by its renderer (a declared name no renderer reads fails), every
  detail names a declared setting value or a variant, the tint rules cover every preset.

### T8 — The stage plays resolved effects with their parameters
- Behaviour: the stage resolves each `StageEffectStep`/`FigureEffectStep` with `resolveEffect` and plays its parts on
  the renderers with the step's strength, point, direction, length, colour, `target` and settings; replace and end
  rules by `replaces` key; strength picks variants; a state id plays as its look step; the tint comes from
  `light_tint.dart` when unset; `StagePort.effect` completes after the definition's step time. Figure effects map to
  `FigureEffectLayer` moves by renderer name.
- Paths: `lib/features/theater/stage/**` (the `StageLighting` helper or `SceneLookLayer`; not `theater_game.dart`
  beyond the call that hands steps over), `lib/features/theater/effects/domain/**` (`light_tint.dart` new), tests.
- Check: `flutter test test/features/theater`; tests: soft and strong rain differ in variant and count; a sparkle
  around a role plays at it; a figure effect's side and length reach the layer; `weather:sandstorm` plays as a storm;
  `weather:storm:rain:lightning` plays rain, wind, dark clouds and lightning; an end by category ends every weather
  part; tint rules (moon cold, candle warm, a lamp in `spooky` cold, a lamp without context warm, an explicit `red`
  wins); `dark:room` as an effect plays the `darkRoom` look.

### T9 — New renderers
- Behaviour: the light effect (wash / pool / glow over `ColourWash`, `StageLight`'s pool without its darkness,
  `LightGlow`; `scene` and `sky`; tint; flicker incl. `stutter`; `edge:hard`), flicker and edge on `DirectedLight`;
  `timeChange` (time paths in `SceneLookLayer`, incl. lights-out and lights-on to and from `darkRoom`); the `darkRoom`
  time read by the stage lights (no sky bodies, no corner sky; drawn lights pool); `hail` (a `rain` recipe: small white
  pellets bouncing on the ground line) and `leaves`; `float` (a slow bob until rest; `:away` drifts out and leaves the
  role off stage) and the peek; a move's arc and roll; `colourful` palettes for particles and `MagicGlow`; cover
  colours `day` and `sunset` in `StageTransition`; `shadow:area` over the shade wash. Reduced motion: still versions.
- Paths: `lib/features/theater/effects/**`, `lib/features/theater/stage/**` (as T8), `shaders/` only if the grade needs
  a uniform, tests; the effects lab (`tool/story_player/`) shows every effect id.
- Check: `flutter test test/features/theater`; a test that `light:*` never lowers the grade's brightness below the scene
  without it, and that `darkRoom` with a drawn lamp has a lit pool; the lab's "Measure all" on the Android emulator
  keeps every new case's raster p90 within the existing worst effect's (numbers in the execution notes and in
  `docs/evaluations/effects.md`).

### T10 — The writer's LLM format 3
- Behaviour: `storyLlmFormatVersion = 3`; the instructions' effect line becomes the vocabulary's menu by category in
  round 1's form (ids, a short hint, settings and their words), plus the settings grammar, the light rule (give a tint;
  a light never darkens; darkness comes from night, an unlit room or a change to them), the states vs changes rule,
  the storms and the shadow area; the menu stays within the request's size budget (the budget's numbers in the
  execution notes). The mapper resolves `text` with `resolveEffect` over the vocabulary: `stageEffectOf`,
  `lastingEffectsIn` and `figureEffectOf` lose their word regexes (the end clause's grammar, "stops" / "hört auf",
  stays in `stageEffectEndsOf`; the kinds it ends come from the vocabulary); strength words when `strength` is normal
  (soft/gentle/little/a few → 0.3, strong/bright/heavy/big/many → 0.9), speed words when `seconds` is 0 (slowly ×2,
  quick ×0.5), place and colour words, `name:value`, `lightsource:<word>`; a state id becomes the scene look time
  (before the first line) or a `LookStep`; a light's beam becomes a `LightStep`; `wiggle` on a role becomes a
  `WiggleStep`; `move` text `arc`/`curve`/`Bogen` and `roll`/`rollt`; `end` words end by id or category; the unknown
  tail goes to `settings.more` and is reported (AI wish kinds `effect` for an unknown id, `effectTail` for an unread
  word, through ADR-0029's filter); the scene look and transition words resolve state ids and the colours
  `day`/`sunset`. LLM fixtures and the mapping tests follow.
- Paths: `lib/features/stories/writing/data/llm/**`, `lib/features/stories/writing/domain/story_request.dart`,
  `lib/features/stories/ai_wishes/domain/ai_wish.dart` (two kinds), `test/features/stories/writing/**`,
  `test/fixtures/stories/llm/`.
- Check: `flutter test test/features/stories/writing`; mapping tests for the storms, the states and changes ("evening"
  → the scene's time `sunset`; "night falls" → `transition:day-to-night`; "the lights go out" → `lights-out`; German
  and English), the light presets and tints, strength/colour/place words, an unknown id kept and reported, an unread
  word in `more`.

### T11 — A user-facing check
- Behaviour: an integration test `integration_test/effects_round_2_test.dart` plays a code-built v6 story on the sample
  pack (a candle light, a red flickering lamp in `darkRoom`, a sunset, a thunderstorm and its end, a shadow area, a
  float, a peek) to its end on phone and tablet, portrait and landscape, and checks the probe's lighting and effects
  state at four points; the figure sheet shows "Light source" (widget test at phone and tablet sizes).
- Paths: `integration_test/effects_round_2_test.dart`, `test/features/drawings/**` widget tests.
- Check: the file passes locally on the Android emulator (phone and tablet); CI's Android jobs on the PR.

### T12 — Assess rounds 3 and 4: the finished writer (paid, at most 0.30 USD)
- Behaviour: with `story_eval.dart` at format 3 (the app's own instructions, mapper, validation, repair and AI wishes),
  both `story` models write job set J30 (J16 plus the other two real-set photos without a prompt and 12 more prompts
  of the four families, half not cuddly) on the real set (`folderInputs`) and the three made-up photos.
  - **Round 3** (≤ 0.15): 60 stories; T3's scores plus: steps that validate, ids the stage resolves only by category
    default, AI wishes (`ai_wishes_report.dart`), states folded into the scene look vs look steps, tints derived vs
    given, the request's size.
  - **Round 4** (≤ 0.15): one adjustment of the instructions, aliases, presets or tint table by round 3's misses (in
    the code and `effects.json`, each change an execution-notes line, tests follow), then J30 again; T3's thresholds
    must hold; a miss is listed in the PR with its numbers.
  - Raw answers in `../kritzel-theater-evaldata/effects-round-2/round-<n>/`; counts to
    `docs/evaluations/effect-words.md` ("Rounds 3 and 4"), with what the plan "Shadows" and plan B should take over.
- Check: spend and privacy lines in the execution notes; `git status` shows no raw answer.
- Stop if: a round would pass its cap plus the unspent caps before it, or the total would pass 0.80 USD.

### T13 — Documentation
- Behaviour: ADR-0030 (Decisions 1, 2, 4–9, 11, 14: the id grammar and why it differs from `LookId`, trimming and
  details, states vs effects, the definitions and their `plays` composites, settings declared by the definitions, the
  tint rules as data, the one resolver in `stories/script`, reporting, the extended `LookVocabulary` port, what stays
  closed); ADR-0022 amendment "v6"; ADR-0028 amendment (Decision 14); `docs/effects-catalog.md`: every row this plan built moves to "What
  exists" with its code path, the wanted rows' status updated (shadows: the plan "Shadows"); `docs/modules/theater.md`
  ("Effects", "Looks", "Lights"), `stories.md` (script, writing, storage), `resources.md` and `drawings.md` (the tag
  rename); `docs/glossary.md` ("Light source", "Effect", "Effect id", "State" vs "Change of light", "Change of light"
  apart from "Scene change", "Light effect" apart from the directed light, "Shadow area"); `docs/evaluations/effects.md`
  and `looks.md` status lines; `docs/architecture/architecture.md` §8 only if a rule there names the old kinds;
  `FIRST_DRAFT.md` section status "BUILT"; `TASKS.md` ticks and follow-ups; `docs/log.md`. Run `document-with-okf` as an
  impact check.
- Check: the OKF validator passes; `python3 scripts/check_boundaries.py` passes.

### T14 — Gates and delivery
- Behaviour: all gates of CLAUDE.md "Build & test"; the line counts of `stories/writing`, `theater/stage` and
  `theater_game.dart` in the execution notes; `/code-review` at medium on the branch, confirmed findings fixed; push,
  PR (pr-summary, head-commit links, the rounds' numbers and spend), Android CI green; merge with a merge commit;
  cleanup and the `Done` line as the single-plan pipeline says.
- Check: the PR's checks pass.

## Verification
- Local gates (T14): `flutter pub get`, `dart run build_runner build` (no drift change expected), `dart format
  --output=none --set-exit-if-changed lib test integration_test test_driver`, `flutter analyze`, `flutter test`,
  `python3 scripts/check_boundaries.py`, `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the OKF
  validator (`.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs`, the owner's checkout's venv).
- Acceptance → checks: hierarchical ids and their resolution (T2 tests); open ids played (T7, T8 tests); parameters on
  stage (T8 tests); a light never darkens and darkness has a source (T9 tests); tint rules (T8 tests); states vs
  changes (T10 mapping tests, rounds 2 and 4); light source tags (T6); storms and aliases (T10 tests, rounds); the
  structure chosen by measurement (round 1); real use (rounds 3 and 4 thresholds); old stories play (T5 migration
  tests, the test stories' test).
- Deferred: the owner watches the new effects on a phone and a tablet (developer build, the effects lab and the T11
  story; pending manual acceptance in the PR); iOS runs in the nightly job (no native change).

## Authority
Repository edits to the paths in the tasks, adjacent tests and generated files; the local checks above; reading the
owner's `samples/eval-records/` and `samples/real-set/` read-only by absolute path; raw output to
`../kritzel-theater-evaldata/effects-round-2/` and `build/`. Agreed extensions: OpenRouter calls with the eval key in T3
and T12, text only, `data_collection: deny`, at most 0.80 USD in total and each round within its cap; git branch,
commits, push, one PR and its merge as CLAUDE.md's single-plan pipeline says. No new dependency, no repository setting,
nothing from `samples/` committed. Blocking questions: none (the open questions below have defaults).

## Architecture check
`isaqb-software-architect` in planning mode on revision 1 (findings G1–G7, folded in) and on revision 2 (below).
Revision 1's findings, as they stand now:
- **G1 (medium)** two word lists would drift: the definitions' aliases are the one list, and since revision 2 the one
  resolver too (Decision 5).
- **G2 (medium)** no gate rule for single ids: the peek is a field of the enter step (Outcome 8, T4, T9).
- **G3 (low)** two id syntaxes in one catalog (`LookId`, `EffectId`): acceptable, keyed per axis; ADR-0030 says why.
- **G4 (medium)** `settings` is an untyped contract: the mapper writes only declared names (or `more`), and a test fails
  on a declared name no renderer reads (T7).
- **G5 (low)** stored `light:` tag words stay until the next save: the reader alias, no database migration.
- **G6 (low)** "light" and "transition" mean several things: glossary rows and the writer instructions name them apart
  (T13, T10).
- **G7 (low)** `LookVocabulary` is a public port (fakes change with it); size watch for `stories/writing`,
  `theater/stage` and `theater_game.dart` (T14).

Revision 2 (2026-12-23, planning mode, nothing written): no new module, part or module dependency, no cycle, no data
moving between owners. The resolver in `stories/script` (the bottom part, domain only) is reached by `writing` and, as
`theater → stories` already allows, by the stage; it takes the vocabulary as a parameter, so `stories` still knows no
theater type (ADR-0023), and the theater looks up its own definition by the resolved id to play it. Tint rules and the
time `darkRoom` are theater data (ADR-0028). Findings, all folded in:
- **H1 (medium)** the state ids' words (evening, dark room) were planned in `effects.json` while the times live in
  `times.json`: two homes for the time axis. The times carry `tags` and `aliases`; the vocabulary builds the state
  entries from them (Behaviour that binds, T7).
- **H2 (medium)** `EffectId` required two segments, but `light` (a light without a preset) and the category defaults
  are one-segment ids: one to five segments, a one-segment id is the category's own definition (Outcome 1, model).
- **H3 (medium)** "a part replaces the lasting part of the same renderer" would let a shadow area replace any other
  effect's wash part and allow only one shadow area: a per-definition `replaces` key (default the renderer;
  `shadow:area` by target or region, at most three).
- **H4 (low)** the round-1 draft vocabulary in `test/eval/fixtures/` would become a second vocabulary after T7: the
  harness switches to the shipped file and the draft is deleted (T3).
- **H5 (low)** `LookVocabulary.effects()` and the times' `tags`/`aliases` change ADR-0028's port and file shape: an
  ADR-0028 amendment rather than a note (Decision 14, T13).
- **H6 (low)** `darkRoom` sits on the time axis though it is no time of day: acceptable (no new axis, no format change,
  the axis already means "the scene's light"); ADR-0030 and the glossary say so (T13).
- **H7 (low)** the writer's menu grows by the effect vocabulary: the request's size budget is checked and noted (T10),
  round 3 measures the request size (T12).

## Open questions for the owner (defaults apply unless answered)
1. **Shadows and size:** plan A as one plan with the shadow area, and cast and moving shadows as the follow-up plan
   "Shadows" right after it (recommended: plan A stays L; the rounds tell the shadow plan which words writers use), or
   everything in plan A (about four more tasks, XL, one more PR's worth of review in one)?
2. **The AI scan's answer key** (revision 1's question 2, unanswered): keep `light` on the wire until plan B changes and
   re-measures the scan (recommended), or rename it to `lightsource` now (a prompt change without a measurement)?
3. **Cast shadows by default** (for the plan "Shadows", asked now so it starts clear): figures cast soft shadows
   automatically whenever a placed light shines (a light effect with a drawn source, a beam, the time's low sun or
   moonlight), none from `scene`, and `shadow:cast` / `shadow:none` override (recommended), or only when the writer
   asks for `shadow:cast`?

## Review
Revision 1 — self-review done; checked with `isaqb-software-architect` (G1–G7 folded in); submitted 2026-12-23 (PR
#189). The owner answered the same day (above).
Revision 2 — the owner's answers applied (hierarchical ids, light tint, darkness with a source, steady vs change, one
indirect source, the merged spike as four assess-and-adjust rounds, the budget, shadows); merged with `main` at
`1c69bff9` (replace-real-drawings, PRs #190 and #191: the real material is local, the paths above are checked against
it); self-review done; checked again with `isaqb-software-architect` in planning mode (H1–H7 folded in);
submitted for the owner's approval.
Approved by the owner on 2026-12-23 with Q1 "okay" (only the shadow area here, the plan "Shadows" right after),
Q2 "leave it until plan B" (the scan's request and answer keep the word `light`; the app reads it as `lightsource`;
the scan's wording changes and is measured once, in plan B) and Q3 "ok" (cast shadows by default from placed lights,
for the plan "Shadows"), and the cap: "cap is ok" (0.80 USD).

## Execution notes (nonbinding)
- Pre-existing changes at start (2026-12-24): none in the working tree; the branch carries three local commits (the previous plan's notes and `Done` line, a `TASKS.md` note on pack 2), kept for this PR. Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session (the coordinator merges, launch message).
- T0 done: review-fixes-lighting-looks (PR #192, `fd051e6d`), story-maker-part (PR #193, `fb8b51fe`) and editor-scene-looks (PR #194, `3d11f61e`) are merged with their `Done` lines; PR #195 (test flakes, `pumpUntilRealIo`) too. What they changed for this plan: `LightTags` in `resources` is the one light/glow tag reader (T6 renames its category there); `lookCatalogProvider` is the one way to the catalog and `TheaterLookVocabulary.of(ref)` / `lookVocabularyOverridesFrom` give the vocabulary (T7 adds the effects); `theater/stage/presentation/script_twins.dart` holds the exhaustive switches over the twin enums (T4 removes `StageEffectKind`/`FigureEffectKind` from it and from `twin_enums_test.dart`); `stories/maker` sits above `writing`, the writer's format and mapper stay in `writing/data/llm` (T10); `StageLighting` (`stage_lighting.dart`) and `SceneLookLayer` hold the lighting wiring, `theater_game.dart` is 1,245 lines (stay under 1,250: T8/T9 put the effect play outside it); the shaders take a measured `uFlip`; `integration_test/support/stage_orientation.dart` (`takeFreshScreenshot`, `expectGradeUpright`) for graded-stage screenshots on Android. Real material present: `samples/eval-records/story-modifiers/`, `story-generation/`, `samples/real-set/scan-answers/`. Eval key: limit 10 USD, usage 0.
- T1 done: `test/eval/effect_words_inventory.dart` (+ dry-run test on two made-up records in `test/eval/fixtures/effect_words/`) counted 890 kept answers (1,773 scenes; the plan's 1,041 included the looks/lighting spikes' and repaired answers; this counts the writer's first answer per job), counts only in `docs/evaluations/effect-words.md`. Deviation: reads the raw JSON maps, not `readStory` (that reader keeps neither `together` parts nor scene keys; one-line reason in the harness). Findings that keep the defaults: night as an effect before the first line 135 vs later 50 (+18 "night falls"), day 222 vs 22, "evening" a state 62 times (8 inside a change) → states before the first line set the scene look (Decision 8 confirmed); 71 light effects all without a tint word, wished tints warm 91, golden 31, red 13, yellow 10, colourful 9, cold 2; storms: only thunder (16); shadows 21; flicker 15. No alias or word list changed. Cover-colour inference can't be measured (no `day`/`sunset` cover in old answers): measured in round 1.
- T2 done: `EffectId`/`EffectIds`/`EffectSettings` (`effect_id.dart`), `EffectVocabulary`/`EffectCategory`/`EffectEntry`/`EffectSettingSpec`/`EffectDetail`/`EffectPlace` (`effect_vocabulary.dart`), `ResolvedEffect`/`ResolvedHow`/`resolveEffect` (`effect_resolution.dart`) in `stories/script/domain`, exported with `show`; `LookVocabulary.effects()` (theater: empty until T7; unwired: throws). Decisions: `ResolvedEffect.entry` is nullable (an unknown category plays nothing) and `ResolvedEffect.id` carries the id as read; a setting declares plain `words` (`rot` → `red`, `failing` → `stutter`) beside its `values`, and a value that is also a strength word (`strong`) is reached as a plain word only through `words` (so "strong light" stays a strength); filler words (articles, "starts", "beginnt") are skipped, not reported; each id's last word is an implicit alias where it is unique; a sixth segment and more are read as tail words. 30 resolution and id tests.
- T3 pilot starting: key usage 0 USD before, cap 0.02 USD; 8 stories (one real-set job × 4 arms × Muse Ember 1.1 low and Haiku 5.5 low), text only, data_collection deny, raw answers to ../kritzel-theater-evaldata/effects-round-2/pilot/.
- T3 pilot done: 8 stories, 0.0134 USD (harness; the key's usage read 0.0080 right after, it lags), about 0.0017 USD a story; every request text only with data_collection deny; the rewrite and scoring work (a bare category word now counts as a well-formed id). `git status`: no raw answer in the repository.
- T3 round 1 starting: key usage 0.0134 USD before, cap 0.30 USD; 4 arms × 2 models × J16 = 128 stories (real set 104 with KRITZEL_PHOTOS_DIR, made-up 24), raw to ../kritzel-theater-evaldata/effects-round-2/round-1/.
- T3 round 1 done: spent 0.2289 USD by the harness (real set 0.1855, made-up 0.0434; key usage 0.2357 after, cap 0.30), 128 stories, text-only requests with data_collection deny, raw answers only in ../kritzel-theater-evaldata/effects-round-2/round-1/ (git status shows none). Exact-or-trimmed pooled: S1 83.9 %, S2 98.4 %, S3 100 %, S2u 100 %; well-formed 99–100 %, unknown category 0, valid after repair 100 % everywhere. Choice: **S2** (hierarchical ids, settings as plain words): S3 is only 1.6 points better (rule: > 5), S1 is behind. Marked sources **stay**: S2u's exact rate is within noise of S2's, but where the drawing had a marked lamp S2 named it (lightsource:lamp 1) and S2u named unmarked figures (schirm, bildschirm, madchen) — source correctness, which the rule asks for, is worse without marks. Misses for round 2: steady/change 50–83 % (meta wrote transition:sunset for "night falls"; an evening scene as a night look), tint 67 % ("silver" moonlight for cold; one lamp warm where the prompt also had a red light), unknown tails "1" (lightsource:lamp 1), "pink" (magic:hearts), "forked" (thunder). Rescored with the round-2 scoring (tint families: silver/blue/white count for cold, golden/orange/yellow for warm) S2's tint is 100 %.
- T3 round 2 adjustments: resolver reads a number after lightsource:<word> as its place (lamp 1; test added); draft vocabulary: tint moves to the magic category (hearts, confetti … inherit it), thunder details forked/sheet → lightning variants; S2 menu: "always give a tint: the colour the story names (red warning light: red, moonlight: cold); one light effect per light"; states vs changes reworded (an evening/night/dark-cellar scene has the state before its first line; night falls = transition:day-to-night, the sun sets = transition:sunset, at the line where it happens); scoring counts a tint of the asked one's family. Round 2 starting: key usage 0.2357 USD before, cap 0.10, S2 × 2 models × J16 = 32 stories.
- T3 round 2 done: spent 0.0595 USD by the harness (real set 0.0482, made-up 0.0113; key usage 0.2952 after, cap 0.10), 32 stories, text-only with data_collection deny, raw answers only in ../kritzel-theater-evaldata/effects-round-2/round-2/ (git status shows none). Both models: well-formed 100 %, exact or trimmed 100 %, unknown category 0, steady/change 83 %, tint 100 %, light for darkness 0 %, not-cuddly present 100 %, valid after repair 100 %: every threshold met, the reserve run (0.08) is not used. Counts and the choice in docs/evaluations/effect-words.md ("Structure rounds"). Cover-colour inference: not measurable yet (the arms didn't offer day/sunset covers) → measured in round 3 (T12) on the format 3 writer; until then the mapper doesn't infer a time from a cover. T3 done.
- T4 done: the script model of format v6: `FigureEffectStep`/`StageEffectStep` carry an `EffectId` with `strength`, `source` and `EffectSettings` (the enums `StageEffectKind`/`FigureEffectKind` left the script); `StageEffectEnd(effect:|category:)`; bursts by id (`magic:sparkle` 2.4 s, `weather:thunder` 1 s); figure durations by id in `TimingDefaults.figureEffects`; `EnterStep.peek`, `MoveStep` arc (≤ 0.5) and roll, `LightStep` flicker and edge, `AmbientSource` (`scene`, `sky`), `ChangeColour.day`/`.sunset`; validation `malformedEffectId`, `peekOnStage`, settings form; `effectTargetNotAllowed` gone (an open id may target a role). Adjustment: until T8 the theater maps ids mechanically to its old plays (`StagePlay` and `figureEffectKindOf` by id prefix in `script_twins.dart`; an id it can't play waits its length), so stories play as before (reason: keeps every task green; T8 replaces the mapping). Adjustment: the writer stays on LLM format 2 until T10 and maps its words to ids (`stageEffectIds`, `figureEffectIds`; reason: T10 owns the menu).
- T5 done: storage format v6 (`storyFormatVersion = 6`, `story.v6.schema.json`, fixtures `test/fixtures/stories/v6/` good and bad, `every_feature_v6.json`, a v7 `newer_version.json`), the migration v5 → v6 (kinds → ids, `intensity` → `strength`, `source`/`settings`/`peek`/`arc`/`roll`/`flicker`/`edge` defaults, colliding keys aside to `<key>V5`), `docs/modules/stories.md` "Storage format v6". Decisions: a malformed id, category or setting is rejected as broken (ADR-0026: broken, not unknown); a kind version 5 didn't know is rejected by the migration at its path, before the reader (so a v4 document claiming v5 now fails at `…timeline[1].kind`, test path updated; reason: the migrations' established eager rejection); `arc` stored as a double. The effect structure harness names real-set photos by their place (`real:1` …), never by name (the guard test caught the names; reason: hard rule). Checks: `flutter analyze` clean, full `flutter test` green apart from two opencv dry runs that hit a native-asset rebuild mid-run and pass on rerun, boundaries, SPDX, format.
- T6 done: `TagCategory.lightsource` (`byId('light')` → it; written back as `lightsource`; `light` and `lightsource` keys of one record add up instead of overwriting), glow words + yellow, orange, colourful, cold (labels de/en), `tagCategoryLightsource` "Light source" / "Lichtquelle" (old key removed), the light chips' keys `lightsource-<word>`; the scan keeps the wire key `light` and its format-3 glow words (`scanTagKey`, `scanGlowWords`, `scanTagWords` beside the request, tested; Q2); the light source words named once in `stories/script` (`lightSourceKinds`, `otherLightKind`, `lightSourceKindOf` beside `LightSourceTarget`), used by `lightKindWord` and `lightKindWords`; the writer's request names a figure's light as `lightsource:<word> (colours)`; glossary line. Decision: no analysis/description record version bump (the tag form is unchanged; an older app keeps `lightsource` as an unknown category, ADR-0026). Checks: resources, drawings library and ai_scan, stories writing and stage_sets, theater performance tests pass (1,048); analyze, format, boundaries clean.
- T7 done: `assets/theater/looks/effects.json` (58 definitions from the round-2 draft, built by a transform: the 8 categories with aliases and defaults, `time` and `dark` as state categories, the tint rules under the `light` category, every definition with `plays` renderer parts, bursts `lasting: false` with `seconds`, the changes of light with their path lengths, `replaces` for light, transition and the shadow area); `times.json` with `tags` and `aliases` on every time and the new `darkRoom` (no sky bodies or corner sky, lamps 1.2); `variants.json` + `glow.yellow`, `.orange`, `.colourful`, `.cold`, `rain.hail`; `toolkit.json` + `particles.fireflies`, `.confetti`, `.risingStars`; the schema gains the `effect` axis, `effectId`, `categories` and the times' tags (additive, version 1); the codec reads categories (a broken one skipped with a note), effect ids and parts (an unknown renderer skips the definition with a note), the catalog notes a missing parent or category and builds `effects` (the script's `EffectVocabulary`, the states from the times) with `effectPartsOf` and `tintRules`; `TheaterLookVocabulary.effects()` returns it; the harness reads the shipped files (`shippedEffectVocabulary`) and the draft fixture is gone. Adjustments: `weather:storm:thunder`'s detail `lightning` (a setting nobody declared) became `weather:storm`'s detail naming `lightning.diagonal` (reason: every detail names a declared setting or a variant); `morgendämmerung` left `transition:sunrise` (a noun is the state `time:morning`); `light:warm` declares the tint with the default warm (a copy of light's spec, so its colour words still read); `lookChoicesCap` 2,400 → 2,600 (the new presets take the shipped ids to about 1,270; the gateway sum stays under 20,000). `darkRoom` is not yet a `SceneTime` (T9 reads it on the stage). Checks: `flutter test test/features/theater test/features/stories test/eval test/architecture` green but the look-choices cap test, fixed and rerun green; analyze, format, boundaries, SPDX clean.
- Checkpoint (2026-12-24, handed back at a task boundary because the session got long): T0–T7 done and committed on `feat/effects-round-2` (local only: not pushed, no PR). Spent 0.2884 USD by the harness (key usage 0.2952), rounds 3 and 4 (caps 0.15 + 0.15) still to run in T12. Next: T8. Hints for it: the interim mapping to replace is `StagePlay`, `stagePlayOf`, `stagePlaysEndedBy` and `figureEffectKindOf` in `theater/stage/presentation/script_twins.dart` (used by `theater_game.dart`'s `effect`/`_figureEffect`/`_look` and `scene_look_layer.dart`'s `plays`/`play`/`end`); the definitions come through `LookCatalog.effects` (resolve with `resolveEffect`), `effectPartsOf(id)` (own parts or the nearest ancestor's), `tintRules` (first match wins; `glow` means the source figure's glow colour) and `effectRenderers` (renderer → the settings it reads); a part's `variant`, `preset` (particles), `to`/`via` (timeChange), `blend` (wash), `away` (float) and `strength` are its parameters; `theater_game.dart` is at 1,248 of 1,250 lines, so the playing goes into `StageLighting`/`SceneLookLayer` or a new stage helper; `darkRoom` is not yet a `SceneTime`.
- T8 done: the stage plays resolved effects: `effect_plays.dart` (`planStageEffect`/`planFigureEffect`: the step's id plus its stored `more` words resolved with `resolveEffect` over `LookCatalog.effects`, the definition's parts with strength by precedence, variants by step > detail > part > strength (`strengthVariants`: rain drizzle/downpour, snow light/heavy, clouds fluffy/rain, lightning sheet/forked), a detail naming another renderer's variant adds that renderer (`weather:storm:rain:lightning` flashes), keys by `replaces` (a shadow area by its place); without definitions the v5 ids play their renderers) and `StageEffectPlayer` (`stage_effect_player.dart`: parts on `StageEffects`, `SceneLookLayer` (`playStream`, `thunder`, `storm`, `rainbow`, `fog`, `changeTime`, `endTime`) and `LightingSteps` (`effectWash` with pools, `presetParticles`); replace by key, end by id, category or the ended effect's part keys ("the rain stops" ends a storm's rain), a stream only the weather plays stops too; a state id plays its look step; tints from `effects/domain/light_tint.dart` (`tintOf`, plus `LightFlicker` for T9)). The interim `StagePlay`/`figureEffectKindOf` mapping is gone; `theater_game.dart` 1,248 → 1,202 lines (it only hands steps over). Behaviour change: `transition:day-to-night` takes its definition's 2 s (a scene-looks test waits 2.2 s). The light effect plays as a glow-blend wash for now (T9 adds pool, beam, flicker, edge). Checks: `flutter test test/features/theater test/architecture` 608 passed (17 new in `effect_player_test.dart`), analyze, format, boundaries, SPDX clean.
- T9 renderers done (performance measurement next): the light effect's shapes in `StageEffectPlayer._light` (`wash` / `sky` from above, `glow` around its source, `pool` with a `LightPool` the dark grade keeps, `beam` as a `DirectedLight` from its source to the step's target; default glow on a placed source, wash for `scene`/`sky`; tint by the rules; never darkens: glow blend only, a test over six presets × day, night, dark room keeps the grade); `LightFlicker` (none, soft, normal, strong, stutter) and the hard edge on `ColourWash` and `DirectedLight` (a light step's `flicker`/`edge` too); `SceneTime.darkRoom` (no sky bodies, no corner sky, lamps glow and pool); hail as bouncing pellets (`hailRecipe`, `ParticleRecipe.bounceAt`); leaves through `particles.fallingLeaves`; `EffectKind.float` (a slow lift and bob) and `figure:float:away` (drifts out over the top, off stage); the peek (a third of the way in and back, off stage); a move's `arc` and `roll` (`FigureComponent.walkTo`); colourful `MagicGlow` (all colours at once, a sweep) and the glow hints yellow, orange, colourful, cold; cover colours day and sunset were already in place from T4; reduced motion: no flicker, the change of light at once, the one-shot float still. The effects lab: `tool/story_player/effect_ids_lab.dart` (every effect id as a chip on the real stage, times, "End all"), `LightsBench(round2: true)` with six round-2 cases in "Measure all" (a test keeps both bench shows valid). `theater_game.dart` 1,214 lines. Checks: theater, tool, architecture, script tests 803 passed; analyze, format, boundaries, SPDX clean.
- T9 done: performance on the Android tablet emulator (Pixel Tablet AVD, read-only boot, debug): the six round-2 cases' raster p90 17.5–17.9 ms, build p90 1.4–1.9 ms, particles peak 211; the existing worst (the lights' worst, same run) raster p90 18.3 ms, so every new case stays within it; numbers in `docs/evaluations/effects.md` ("Effects round 2 on the stage"). `STORY_PLAYER_LIGHTS_BENCH=round2` runs the new bench alone. No shader or native change, so no iOS simulator run.
- T10 done: the writer's LLM format 3 (`storyLlmFormatVersion = 3`, no schema change). The request carries the theater's `EffectVocabulary` (`StoryRequest.effects`, read once per request through the port's `effects()` in `StoryMaterial`); its menu (`writing/domain/effect_menu_text.dart`, `describeEffectMenu`) goes into the input after the looks, by category with the words below each (round 1's S2 ids written compactly: `weather: … storm, storm:rain …`), the settings with their values, hints only while they fit `effectMenuCap` (1,100; the shipped menu 1,044, no hints); the instructions' effect, states-and-changes and end lines carry the grammar, the light rule (a tint and a source; never darkens; darkness from night, `dark:room` or a change) and the states-vs-changes rule; staging's transition colours gain `day`/`sunset`; `move` text `arc`/`roll`. The mapper (`writing/data/llm/effect_mapping.dart`) resolves every effect text with `resolveEffect`: the word regexes of `stageEffectOf`/`figureEffectOf`/`lastingEffectsIn` are gone (the end-clause grammar stays in `stageEffectEndsOf`, its kinds from the vocabulary; `effectEndsIn` for `end` texts, a bare category ends the category); strength (field soft/strong first, then the words), speed (×2/×0.5 when `seconds` is 0), place (wind's direction, `middle`), tint and settings words, `lightsource:<word>` → the step's `source` (`scene`/`sky` → `AmbientSource`); a state before the scene's first line becomes the scene look's time, later a `LookStep`; a light with `shape beam`, a source and a target becomes a `LightStep`; `wiggle` on a role a `WiggleStep`; a figure effect named for the stage ("the stage shakes") a wish in the stage wish; an unknown id kept and reported (`effect`, its unread segment as a camel-case word so ADR-0029's filter can keep it), an unread word kept in `more` and reported as the new wish kind `effectTail` ("Effekt-Wort" / "Effect word"); scene look words resolve states (`evening`, `dark:room`); the answer written back with ids, strength words, `lightsource:` and `name:value` settings (round trip tested). Fixtures to ids; the v2 words stay aliases. Decision (budget, H7): the evals' largest requests were already at the old limits (input up to about 10,050 of 11,000, instructions 8,995 of a 20,000 total); with the menu (+1,044) and the effect rules (instructions now about 9,100 write to 9,536 change) they reach 11,072 + 9,536, so the gateway's text limit (`ai_access` `maxTextCharacters`) goes from 20,000 to 22,000 and `maxStoryInputCharacters` from 11,000 to 12,000 (reason: the menu and rules are format 3's point, and cutting the looks or the family's material would lose more; cost: at most about 500 more input tokens a request); tests check instructions + input ≤ the limit and the evals' dry run checks every prompt. Adjustment: German aliases "die Lichter gehen aus/an" added to `transition:lights-out/on` in `effects.json` (reason: the mapping test's German case read "light"). The T3 harness rewrites only the lines still there. Checks: the whole suite 4,151 passed (25 skipped), analyze, format, boundaries, SPDX clean.
- Checkpoint (2026-12-24, handed back at a task boundary because the session got long): T0–T10 done and committed on `feat/effects-round-2` (local only: not pushed, no PR). Spent 0.2884 USD by the harness (key usage 0.2952); rounds 3 and 4 (caps 0.15 + 0.15) still to run in T12. Next: T11. Hints: the stage plays through `StageEffectPlayer` (`theater/stage/presentation/stage_effect_player.dart`; `TheaterGame.effectPlayer`, its `playing` keys, `lightingSteps.effectWashes`/`effectBeams`/`pools`, `grade`); `LightsBench(round2: true)`'s six scenes (`tool/story_player/lights_bench.dart`) are a ready code-built v6 show to borrow for `integration_test/effects_round_2_test.dart`; the "Light source" sheet label is T6's (`TagCategory.lightsource`). For T12, `test/eval/story_eval.dart` already builds requests with `effects: shippedLookCatalog.effects` (format 3) and the T3 harness (`effect_structure_eval.dart`) holds J16, the labels and the scoring to grow to J30; the request size is in `effect_menu_text_test.dart` and the dry run's "Longest request text" line. T13 also updates `docs/modules/stories.md` (the 8,995/20,000 budget line), `ai_access.md` is done.
- T12 round 3 starting: key usage 0.3019 USD before (0.2952 after round 2: the key's usage caught up), cap 0.15 USD; the app's own format 3 writer (arm `app`, no rewrites) × Muse Ember 1.1 low and Haiku 5.5 low × J30 (24 real-set jobs with KRITZEL_PHOTOS_DIR, 6 made-up) = 60 stories, text only, data_collection deny, raw answers and scripts to ../kritzel-theater-evaldata/effects-round-2/round-3/.
- T11 done: `integration_test/effects_round_2_test.dart` installs the sample pack (offline, in-memory libraries), builds a v6 show on the kitchen story's cast and stage (made playable with `playableStoriesProvider` like the app), and plays it to its end twice: in the theater's landscape and turned upright (portrait over the theater's lock); three scenes (the dark room with the cat's peek, a red stuttering lamp pool and a shadow area on the child; a candle light on the cake while the child floats and the sun sets; a thunderstorm ended by its category), four moments frozen with `pauseWhen` and checked on `TheaterGame` and the probe (look time and darkness, pools, the lasting parts' keys, the weather streams, the cat off stage, no sky in the room); screenshots `effects2-dark-room` (fresh image view) and `effects2-storm`. Passed on my read-only Android emulators: Pixel Tablet and Pixel 7, both legs (2 min 41 s each run). Deviation: the probe isn't extended; the test reads `TheaterGame` as `sample_stories_test` does (reason: no production change for a test view). Finding: the sample pack's plates keep no light findings (their scan predates them), so the kitchen's painted lamp is no light source on stage (`lighting.sources` empty) and the lamp's pool lies low in the middle; follow-up in `TASKS.md`. Widget test: `light_fields_test` now checks the literal "Light source" / "Lichtquelle" row at phone and tablet sizes, portrait and landscape (10 passed).
- T12 round 3 done: 0.1174 USD (real set 0.0929, made-up 0.0245; key usage 0.4193 after, so the plan has spent 0.4125 of 0.80), 60 stories, text only, data_collection deny, raw answers only in the evaldata folder (`git status`: none here). The app's own format 3 writer, scored per model (Haiku 5.5 low / Muse Ember 1.1 low): well-formed 98.0 / 98.1 %, exact or trimmed 93.9 / 96.2 % (yes: both still write the full S2 ids from the compact menu; depth 2–3, `how/exact` 44 of 49 and 50 of 52, one alias, one repaired category each: `storm:snow`), unknown category 0 / 0, valid after repair 100 / 100, tint right 85.7 / 100, light used for darkness 0 / 0, not cuddly present 91.7 / 100, light source named 100 / 92.9; below the line: steady or change right 70 / 60 % (Muse puts a change of light into a new scene with the other time instead of a transition at the line; Haiku writes candlelight as night) and storm right 66.7 / 83.3 % (strict labels: a thunderstorm as `weather:storm:rain` + `weather:thunder`, a gale as `weather:wind strong`, both played sensibly; labels kept for comparability). Unknown tails: Muse writes setting names as words before their values (`tint orange`, `source moon`: 9 of its 10 unknown tails). Mapper side (written stories): 3.1 / 0 % by category default, every light effect with a tint, 14 / 18 with a source, mean input 7,299 characters (max 8,965, under the writer's 12,000).
- T12 round 4 adjustment (one, in two places): the instructions' "States and changes" rule now says a change of light while the story goes on is one transition inside the scene at its line, not a new scene with the other time, and candlelight is evening (`story_llm_instructions.dart`; longest dry-run request 20,510 of 22,000); and the resolver reads a declared setting's name written before its value as `name:value` (`tint red`, `source lamp 2`; `effect_resolution.dart`, new test in `effect_resolution_test.dart`; 174 script tests pass, writing tests 178 pass). Reason: the two misses round 3 showed, both on our side of the contract.
- T13 docs (most): ADR-0030 (new), amendments to ADR-0022 (v6), ADR-0028 (axis `effect`, darkRoom, hints 2,600) and a note in ADR-0020 (`lightsource`), the ADR index; `docs/modules/stories.md` (v6 effects, resolver, LLM format 3 with the effect menu, the 12,000 / 22,000 budget line), `theater.md` (effect ids on the stage, `effects.json`), `resources.md`, `drawings.md`, `glossary.md`; `architecture.md` (§5 stories row v6, §8 "Effects are open hierarchical ids", §9 ADR-0030 and the v6 amendment, glossary rows); the effects catalog (stage and figure tables generated from `effects.json`, the 42 built Wanted rows moved to "Built by effects round 2" with code paths, tags `lightsource:`, `darkRoom` and the states, summary and state line); status lines of `evaluations/effects.md` and `looks.md`; FIRST_DRAFT.md section marked built; `TASKS.md` ticked with two follow-ups (the sample pack's plates without light findings; the eval's strict storm labels). `document-with-okf` impact check: no further doc disagrees with the branch (searched `format v5`, `LLM format 2`, `20,000`, `11,000`, the old kinds and the tag category across the bundle; the remaining mentions are history). OKF validator conformant (3 tolerated warnings), boundary check 0 violations. Still to come: `effect-words.md` rounds 3 and 4, `docs/log.md`.
- T12 round 4 done: 0.1190 USD (real set 0.0965, made-up 0.0225; key usage 0.5383 after: the plan has spent 0.5315 of 0.80, rounds 3 and 4 0.2364 of their 0.30), 60 stories as in round 3. Haiku / Muse: well-formed 97.9 / 100 %, exact or trimmed 95.8 / 100 %, unknown category 0 / 0, steady or change right 70 / 90 % (pooled 80 %, round 3 65 %), tint right 85.7 / 85.7 %, light for darkness 0 / 0, not cuddly present 83.3 / 91.7 %, storm right 83.3 / 66.7 %, valid after repair 100 / 100, unread tails 3 / 1 (round 3: 4 / 10). Below the plan's lines: Haiku's steady/change and the storms under strict labels; the four rounds are used up, both are follow-ups for plan B's assessment round (`TASKS.md`). Counts in `docs/evaluations/effect-words.md`, "Rounds 3 and 4"; `git status` shows no raw answer.
- T13 done: `effect-words.md` rounds 3 and 4 (with what plan "Shadows" and plan B take over), the evaluations index, `docs/log.md` (2026-12-24), the TASKS follow-up extended; OKF validator conformant.
- T14 gates: `flutter pub get`, `dart run build_runner build` (no change), `dart format --set-exit-if-changed` (956 files, 0 changed), `flutter analyze` (no issues), `flutter test` (4,155 passed, 25 skipped: the paid evals and platform-only tests; the real-drawings guard included), `check_boundaries.py` (0 violations), `check_spdx.py` (0 without header), `check_licenses.sh` (MIT, BSD, Apache only), OKF validator conformant. Sizes: `theater_game.dart` 1,215 lines (≤ 1,250), `stories/writing` 7,636, `theater/stage` 8,972, `theater/effects` 7,728, `stories/script` 4,729 (hand-written). `/code-review` at medium effort on the branch started.
- T14 `/code-review` (medium, branch): 11 findings, all confirmed and fixed, each with a test: (1) `figure:float:away` takes the role off stage in the validator too; (2) an `end` of a change of light ends only the change (`category: transition`), of a state nothing, instead of every effect; (3) a light without a source at a point or around a role glows there and in the step's colour (a migrated v5 light); (4) a lasting effect with a length ends after it (lights, shadows, fog), a change of light keeps its path; (5) a colon word that names no effect (`strength:strong`) is no id beside an alias phrase; (6) camel-case ids read as kebab case; (7) a burst played for a nearer id is stored under the burst's id, so the script's timing agrees with the stage; (8) a change round keeps peek, arc and roll; (9) a look step's time wins over a change of light still on its way; (10) a beam from `scene` or `sky` stays a light effect (a directed light needs a placed source); (11) a variant on an id whose words name no renderer (`weather:storm lightning`) is no unknown look.
- T14 after the fixes: format, analyze, boundary check clean; `flutter test` 4,161 passed, 25 skipped; `theater_game.dart` 1,215 lines. Intent: push `feat/effects-round-2` to origin and open the PR (not merge).
- T14 delivery: pushed `feat/effects-round-2` at `30d0e3f7`; PR #196 opened (https://github.com/AlSherif/kritzel-theater/pull/196), not merged. CI running.
- T14 CI run 1 (CI 51523910187 success; Platform 51523910272: android-test (tablet 2/3) failed, everything else passed): `effects_round_2_test` hit a double `Image.dispose` in `LightGlow.onRemove` at the dark room → sunset scene change on the slow CI tablet emulator (Flame removed a fading glow with its parent in the same frame), the stage's lifecycle then threw every frame and the storm checkpoint timed out; fix: `LightGlow.onRemove` releases its images once (test added; theater tests 588 pass). `ai_settings_test` on the same shard ("consent card did not show within 20 s") is unrelated to this branch (no change near the consent flow) and is watched on the rerun. Intent: push fix 1 of 2.
- T14 CI run 2 at `ea3dacab`: CI 51529654359 success, Platform 51529654406 success (all six Android shards, `effects_round_2_test` and `ai_settings_test` included), CLA 51529652162 success. PR #196 green, not merged (the coordinator merges). This note stays local (no notes-only push on a green head).
- Done: merged as PR #196 (merge commit ab433952) on 2026-12-24 by the coordinator; CI and Platform green at ea3dacab; 0.5315 of 0.80 USD spent. Not to be resumed.
