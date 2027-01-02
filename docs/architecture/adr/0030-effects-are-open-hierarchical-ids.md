---
type: Decision
title: "ADR-0030: Effects are open hierarchical ids with named settings"
description: "Accepted - every stage and figure effect is an open, hierarchical EffectId (category[:word…], one to five segments, general to specific) defined by the theater in assets/theater/looks/effects.json with aliases, named settings, details and renderer parts; one pure resolver in stories/script (resolveEffect) reads the most specific known id, falls back by trimming from the right, reads the tail as details and setting values, and keeps and reports what it can't read; steady states (time:, dark:) are looks and look steps built from the times, changes of light are transition: effects; light has a tint derived by data rules when the writer gives none and never darkens; the LookVocabulary port gains effects(). Story format v6 and the writer's LLM format 3. Amendment Shadows (2026-12-24): cast shadows are a stage default derived from the lights (real and mild), shadow:cast, shadow:none, shadow:looming and shadow:passing are open ids, an effect of the category shadow may name a role off stage. Amendment Light sources and shapes (2026-12-27): a light's colour comes from its source's Kelvin (a bare light neutral), the light settings kelvin, from, radius and beam and the shapes side and patch say what a light does to the rig, the ids light:torch, light:cool and light:lightning; all stage-only (offered false) until the writer's plan."
tags: [adr, stories, script, theater, effects, looks, lights, format, writer, extensibility, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-24T12:00:00Z }
---

# ADR-0030: Effects are open hierarchical ids with named settings
Status: **accepted** 2026-12-23 by the owner with plan [effects-round-2](../../plans/m4-single-effects-round-2.md)
(revision 2, Decisions 1, 2, 4–9, 11 and 14); built 2026-12-24 by the same plan; checked with
`isaqb-software-architect` in planning mode (findings G1–G7 and H1–H7, folded in). Under
[ADR-0026](0026-robustness-and-extensibility.md) (open by default) and [ADR-0028](0028-looks-are-data.md) (looks are
data), which it amends; amends [ADR-0022](0022-story-script-format-v2.md) (amendment "v6").

## Context
Until format v5 the stage and figure effects were two closed enums in the script (`StageEffectKind`, 10 values;
`FigureEffectKind`, 11): every new effect was a format bump, the writer's words were matched by regexes in the mapper,
and the writer's strength, place, side, length and colour never reached the stage (everything played at 0.6). The
effect wishes evaluation (1,041 kept writer answers) and the owner's answers of 2026-12-23 asked for an open vocabulary
"from unspecific to more detailed" (`weather:storm:rain`), accurate aliases in German and English, light that is not
always warm, darkness with a source (night or an unlit room), steady states apart from changes of light, storms and
stories that are not only cuddly. The structure was to be "tested against AI and real stories".

## Options
1. **Keep closed enums, add values**: simple, checked, but a format bump per effect and no room for detail.
2. **Flat open ids `category:word`** referring to theater definitions: open, but every variant needs its own id and
   the writer has no way to say more than one word.
3. **Hierarchical open ids with named settings, resolved by trimming** (chosen): `weather:storm:rain:lightning` means
   the most specific defined id, and every deeper id has a meaning before it is defined.

Round 1 of the plan's structure rounds compared flat ids (S1), hierarchical ids with settings as words (S2) and as
`name:value` (S3) with both story models on real stories: exact or trimmed 83.9 % (S1), 98.4 % (S2), 100 % (S3);
S2 was chosen (S3 not better by more than 5 points, the owner asked for hierarchy;
[effect words](../../evaluations/effect-words.md), "Structure rounds").

## Decision
- **The id.** `EffectId` (`stories/script/domain/effect_id.dart`, an extension type over the string, its own type
  beside `LookId`): segments joined by `:`, each `[a-z][a-z0-9]*(-[a-z0-9]+)*`, one to five segments, at most 80
  characters. The first segment is the category; a one-segment id (`light`) is the category's own definition; a
  definition's parent is its id without the last segment. It differs from `LookId` (lower camel, one dot) because its
  depth carries meaning; both live in one catalog, keyed per axis. The ids the script and the v5 → v6 migration name
  are `EffectIds`.
- **Named settings.** `EffectSettings` (name, lower camel ≤ 40 → a word ≤ 40 or a finite number; at most 12):
  what a definition declares beyond the step's own fields (`tint`, `shape`, `flicker`, `edge`, `region` …). The script
  checks the form only; the theater reads the names its definition declares and ignores the rest; `more` keeps the
  writer's words nothing could read. A step's own fields (`strength`, `at`, `direction`, `duration`, `target`,
  `source`, `colour`, `variant`) keep their meaning for every effect.
- **The definitions are theater data** (`assets/theater/looks/effects.json`, axis `effect`, the looks envelope at
  version 1, the schema extended additively): the categories (aliases, a default id), and per id the labels, a writer
  hint, German and English aliases, `on` (stage or figure), `lasting`, `seconds`, declared `settings` (allowed words or
  a number range, a default, plain-word synonyms), `details` (tail words naming a setting value or a variant),
  `replaces` (what a new lasting part replaces; the shadow area keys by its place, at most three) and `plays`, a list of
  renderer parts over the existing renderers plus `light`, `timeChange`, `hail`, `leaves` and `float`. A child
  inherits its parent's settings, details and parts unless it gives its own. The tint rules live under the category
  `light`. A definition whose renderer the theater doesn't know is skipped with a note; a missing parent is a note.
- **One resolver.** `resolveEffect(words, vocabulary)` (`stories/script/domain/effect_resolution.dart`, pure) reads
  the id (or the words an alias names), repairs a category alias or a missing category (`storm:rain` →
  `weather:storm:rain`), descends while the next segment is a child's last word or alias, reads the remaining segments
  and the words after the id as details, setting values, `name:value`, `lightsource:<word> [n]`, strength, place,
  speed or colour words, and falls back by a word stem within the category or the category's default. It returns how
  it resolved (`exact`, `trimmed`, `alias`, `stem`, `categoryDefault`, `categoryRepaired`, `unknownCategory`) and the
  unknown tail. The writer's mapper calls it at write time (to map and report), the theater at play time (to play): one
  rule and one word list (the definitions' aliases). The stored effect keeps the writer's id, form-repaired only, so a
  later definition improves an old story. An unknown category is kept and not played.
- **Steady states are looks, changes of light are effects.** The time definitions in `times.json` carry `tags` (their
  state ids: `sunset` is `time:evening`, `night` is `time:night` and `dark:night`, the new time `darkRoom` is
  `dark:room`) and `aliases`; `effects.json` declares `time` and `dark` as state categories without definitions, and
  the theater builds their entries from the times, so a time's words have one home (isaqb H1). A state written before
  a scene's first line becomes the scene's look time, later a `LookStep`; a stored state effect plays as that look
  step. A change of light is a `transition:` effect (`day-to-night`, `night-to-day`, `sunset`, `sunrise`,
  `lights-out`, `lights-on`) with a path over its duration while the scene plays on. `darkRoom` sits on the time axis
  though it is no time of day: the axis means "the scene's light" (isaqb H6).
- **Light.** `light` and its presets (candle, fire, lamp, sun, moon, star, magic, window) with the settings source,
  shape (wash, pool, glow, beam), tint, flicker and edge. A light adds light (glow blend) and never darkens; darkness
  comes from the night, a dark room or a change to them. The source is a light source of the scene (by word and
  place), a role or figure, or a virtual source: `scene` (indirect light on everything; the default) or `sky`. A tint
  the writer doesn't give is derived by the rule table (the source's glow colour, the preset, the mood, the weather and
  the time for `scene` and `sky`; warm last), data the theater evaluates at play time (`effects/domain/light_tint.dart`).
- **The port.** `LookVocabulary` gains `Future<EffectVocabulary> effects()`; the theater implements it from its
  catalog (`TheaterLookVocabulary`), the writer puts its menu into the request (LLM format 3) and the mapper resolves
  the answer's effect texts with it (ADR-0028 amendment "effects").
- **Reporting.** What the resolver can't read is kept (`settings.more`, or the id itself) and reported as an AI wish
  (ADR-0029: kinds `effect` for an unknown id, `effectTail` for an unread word).
- **What stays closed.** The renderers (code), a change's kind, pace, colour and edge, a scene look's night strength,
  a step's targets, the figure moves a renderer can play; a new step kind is still a format bump (none was added:
  lights, changes of light, storms and the shadow area are stage effects; the peek is a field of the enter step).

## Amendment "Shadows" (2026-12-24, plan shadows)
Accepted by the owner with plan [shadows](../../plans/m4-single-shadows.md) (revision 2, Decision 11; the owner's
answers of 2026-12-24); checked with `isaqb-software-architect` (findings S1–S9). No new structure or technology, so an
amendment, not a new ADR.
- **Cast shadows are a stage default, not script steps.** The stage derives each figure's shadow from the lights it
  already draws, with one pure rule (`castShadowOf` in `theater/effects/domain/cast_shadow.dart`): real shadows from
  the low sun (sunrise, sunset), the moon, a beam (a light step, a light effect shaped `beam`), a light effect from a
  placed source and, in the dark, a drawn lamp, candle, fire or window that keeps a pool and a glowing cast figure;
  mild contact shadows under the feet when a sun is visible (a drawn sun, the corner sun of a day whose weather keeps
  at least 0.75 of the sun, a `light:sun` from `scene` or `sky`) or the weather is `sunny`; otherwise none. The mapper
  never writes a `shadow:cast` for a light; the stage's default improves old stories without a migration.
- **Four open ids, no format bump.** `shadow:cast` (settings `source`, `length`, `edge`: a shadow forced on, also from
  a light the stage wouldn't cast from), `shadow:none` (the same renderer with `off: true`), `shadow:looming` (a big
  shadow of a role or a shape on the back wall, `size` big or huge) and `shadow:passing` (a shape sweeping across,
  `bird`, `wings`, `cloud`, `blob`; a burst of 2.5 s). They are v6 effect ids with named settings; an older build plays
  an unknown `shadow:*` id as the shadow area (ADR-0026). The renderers `castShadow`, `loomingShadow` and
  `passingShadow` join `effectRenderers` with the settings they read.
- **Off stage by category.** `StageEffectStep.mayTargetOffStage` (`stories/script`): an effect of the category
  `shadow` may name a cast role that is not on stage (the monster's shadow before the monster); unknown roles stay an
  error. Validation and the theater's player ask the same predicate; no definition flag can drift from it.
- **Where it lives.** `StageShadows` (`theater/lighting/presentation/stage_shadows.dart` since plan lighting-part) gathers the casters and lights
  (`StageLighting.castLights()`: `StageLights` and `LightingSteps` through read-only getters) and draws; held by
  `StageLighting` and mounted in the grade under the figures. Shadows read lights; lights never read shadows. Each
  silhouette is baked once (at most 256 px, blurred, black) and drawn per frame with one matrix and an alpha; it is
  released exactly once.
- **Note (2026-12-27, plans [light-rig](../../plans/m5-lights-stage-2-light-rig.md) and
  [lit-figures-and-shadows](../../plans/m5-lights-stage-3-lit-figures-and-shadows.md); ADR-0036, ADR-0037).** The rig's
  key replaces the low sun, the moonlight and the corner sun as the whole-stage light that casts: the sun or the moon
  on its arc, a real shadow by the arc (straight under the feet at noon, long at the horizons), none in dull weather,
  soft in snow. A key's shadow is drawn in the ambient's colour (multiplied by ambient ÷ (ambient + key) at the feet:
  it removes the key, not the ambient); a lamp's or a beam's stays dark. The stage's detail level bakes the
  silhouettes at half size (`lean`) and gives the figures furthest from the light an oval under the feet (beyond four
  at `lean`, all at `minimal`). The rule and the ids are unchanged.

## Amendment "Light sources and shapes" (2026-12-27, plan light-sources-and-shapes)
[Plan light-sources-and-shapes](../../plans/m5-lights-stage-4-light-sources-and-shapes.md); within ADR-0036's rig.
- **A light's colour is its source's colour temperature.** `toolkit.json`'s `sources` give each source its Kelvin,
  on-stage colour, radius, inner edge and flicker (a bare `light` 4500 K, neutral). The category's colour order: an
  explicit tint word, a glow tag, `kelvin`, the source's Kelvin, the tint rules (their warm default removed: "light
  is not always warm"), the bare light's colour.
- **Settings.** `kelvin` (1000–20000), `from` (`left`, `right`, `above`, a role, `lightsource:<word>`), `radius`
  (0.1–1.0 of the stage height), `beam` (`hidden` default, `visible`); `shape` gains `side` (replaces the key while it
  lasts) and `patch` (a window's light on the floor). Every shape is the rig's light: `wash` lifts the ambient, `glow`,
  `pool`, `beam` and `patch` are practicals, `side` the key; a beam is drawn only with `beam: visible`.
  `light:sun` and `light:moon` are the key (one sun); `light:lightning` flashes the stage; `light:star` asks for stars.
- **Ids.** `light:torch` (a hand torch; "torch" moved from `light:fire`, which keeps "burning torch" and "Fackel"),
  `light:cool`, `light:lightning`.
- **Offered.** A definition, a setting (`offered: false`) or a setting's value (`unofferedValues`) can be defined for
  the stage before the writer is offered it: the stage's vocabulary (`LookCatalog.effects`) holds everything, the
  writer's (`LookCatalog.writerEffects`, `TheaterLookVocabulary.effects()`) only what is offered, so the writer's menu
  is unchanged until plan writer-lights offers them. Until then the words of an unoffered definition name its nearest
  offered ancestor in the writer's vocabulary ("torch", "flashlight", "Taschenlampe": a bare `light`), so they still
  play a light. Plan writer-lights (2026-12-28) offered them all; the mechanism stays for later definitions.

## Amendment "Materials and forms" (2027-01-02, plan effect-forms)
Plan [effect-forms](../../plans/m5-single-effect-forms.md): what an effect is made of and how it plays are two lists in
`effects.json`, `materials` and `forms`, each with its words per language; the sixty pairs are crossed from them
(`crossMaterials`), not written out.
- **The id is the form first:** `<form>:<material>` (`burst:hearts`), since a category says how an effect ends and keys,
  and `impact:` and `trail:` were built that way. `lasting`, `once` and `burst` are new categories.
- **A pair that had an effect is an alias of its id** (`once:hearts` is `magic:hearts`): stored stories keep playing the
  same definition, and there is one definition a look. Seventeen pairs are such.
- **The pair's words are the stage's only** (`pairAliases`) until the writer is offered the two lists; its vocabulary and
  its request are unchanged.
- A pair the stage doesn't know plays nothing and is reported, never another material.

## Consequences
- A new effect, alias, preset, detail or tint rule is a definition: no format bump, no migration. An older app keeps
  and stores a newer id and plays its nearest known ancestor or nothing.
- The story format went to v6 with a migration (kinds → ids, `intensity` → `strength`; ADR-0022 amendment "v6").
- The writer's request grew by the menu (about 1,050 characters) and the effect rules: the gateway's text limit went
  from 20,000 to 22,000 characters and `maxStoryInputCharacters` from 11,000 to 12,000 (plan effects-round-2, T10).
- `settings` is a loosely typed contract (isaqb G4): the mapper writes only declared names or `more`, and a test fails
  on a declared setting no renderer reads.
- The figure tag category `light` became `lightsource` (Decision 9; the scan's wire key stays `light` until plan B).
- Shadows (amendment): the writer's effect line gained one shadow sentence and the menu cap went from 1,100 to 1,250
  characters (the shipped menu is 1,215); the cast shadows' rule is tested pure (`cast_shadow_test.dart`), the stage's
  shadows in `stage_shadows_test.dart`, the off-stage rule in `script_validation_test.dart`.
- Writer lights (plan writer-lights, 2026-12-28): the menu gained `light:torch`, `light:cool`, `light:lightning`, the
  shapes `side` and `patch`, the settings `kelvin`, `from`, `radius` and `beam` and the states of every time of day
  (`time:dawn` … `time:dusk`, `dark:pitch-black`); its cap went from 1,250 to 1,400 characters (the shipped menu is
  1,395), the looks' cap stays 2,600 with shorter hints. The request is at its limits (the evals' largest 11,997 of
  12,000): the next vocabulary needs a cut elsewhere or a second request.
- Fire and the materials (plan [effect-looks](../../plans/m5-effect-pieces-props-1-effect-looks.md), 2026-12-31): six
  categories more, `fire`, `dust`, `smoke`, `sparks`, `impact` and `trail`, all `offered: false` until the batch's last
  plan; no format change. The script's bursts are a list with their lengths (`StageEffectStep.burstLengths`), kept
  equal to the definitions by a test. A category may share its name with its default definition (`fire`): that bare id
  then wins over another definition's alias of the word, and the writer's vocabulary leaves out a category nothing is
  offered of, so an offered alias (`fire` for `light:fire`) keeps its meaning there.
- Tests: the id form and the resolution steps (`test/features/stories/script/effect_*_test.dart`), the definitions'
  consistency (`test/features/theater/looks/`), the stage's plays (`effect_player_test.dart`), the mapping
  (`test/features/stories/writing/`) and the migration fixtures (`test/fixtures/stories/v6/`).
