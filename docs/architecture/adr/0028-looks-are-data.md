---
type: Decision
title: "ADR-0028: Looks are data"
description: Accepted - the looks of a story (weathers, seasons, times of day, mood looks, effect variants, colour washes, particle presets, light colours and light source kinds) are referred to by open look ids (LookId, a lower camel case word with at most one dotted variant) in the story format; the script checks only an id's form, the theater owns the definitions and plays an unknown id as its axis's neutral look; a new look is a definition, not a format change. The writer reads the definitions through the pure LookVocabulary port of stories/script, which the theater implements and the app shell wires; a new step kind still is a format bump.
tags: [adr, stories, script, theater, looks, lighting, format, extensibility, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-22T12:00:00Z }
---

# ADR-0028: Looks are data
Status: **accepted** 2026-12-20 by the owner with the batch "Lighting & looks" ("The rest you got right, go ahead, make
the plans and implement as planned."); written and built 2026-12-22 by plan
[script-format-v5](../../plans/m4-lighting-looks-3-script-format-v5.md) (Decisions 1 and 6), the definitions and
their sources by plan [scene-looks](../../plans/m4-lighting-looks-4-scene-looks.md), checked with
`isaqb-software-architect` in planning mode. Under [ADR-0003](0003-story-model-first.md) (the story model is the
contract) and [ADR-0026](0026-robustness-and-extensibility.md) (rule 5: open by default); amends
[ADR-0022](0022-story-script-format-v2.md) (amendment "v5").

## Context
The batch "Lighting & looks" lets the writer choose a scene's weather, season, time of day and mood look, effect
variants (a forked lightning), colour washes and particle presets, the looks spike's parameter table. The owner wants
everything extensible now: a new weather or wash must not need an app update of every reader, nor a format bump. The
story format belongs to `stories`, the looks' parameters (colours, particles, light rules) to the theater, and
`stories` must not import the theater ([ADR-0023](0023-theater-performs-stories-keep-formats.md)).

## Options
1. **Closed enums in the script** for each axis: simple and checked, but every new look is a format bump, and an older
   app rejects or drops a newer app's looks.
2. **Look ids referring to theater definitions** (chosen): the format stores open ids, the theater keeps the
   definitions, the writer reads them through a port.
3. **The full parameters in the story** (colours, speeds, particle counts for every look): self-contained, but large,
   unsafe to play unchecked, and the looks of old stories could never improve.

## Decision
- **Open ids.** Weathers, seasons, times of day, mood looks, effect variants, wash and particle presets, light colours
  and light source kinds are `LookId`s (`stories/script/domain/look_id.dart`, an extension type over the string;
  `^[a-z][A-Za-z0-9]{0,39}(\.[a-z][A-Za-z0-9]{0,39})?$`). The script's validation checks the form only. The constants
  the script itself needs (each axis's neutral entry: `neutral` weather, `none` season and mood, `day`; the ids the v4 →
  v5 migration writes) are `LookIds`.
- **The theater owns the definitions** (plan 4 of the batch, scene-looks) and plays an unknown, well-formed id as its
  axis's neutral look; the id is kept and stored (ADR-0026, rule 2).
- **The vocabulary port.** `LookVocabulary` (`stories/script/domain/look_vocabulary.dart`, pure:
  `entries(LookAxis axis)` → `LookEntry(id, axis, labels, writerHint, {effectKind})`) is how the writer (`stories`)
  learns the looks; the theater implements it from its definitions and the app shell wires it, as `StoryStage`. The
  writer checks the ids it receives against it (plan 6, writer-looks); the pure gate can't.
- **What stays closed.** Values every renderer needs its own code for (a change's kind, pace, colour and edge, a scene
  look's night strength, light sources and sky bodies, a particle shape, a step's targets) are closed lists with a
  documented fallback (ADR-0026, rule 2a). A new step kind is still a format bump; older apps keep it as an opaque step.

## Definitions and sources
Added 2026-12-22 by plan [scene-looks](../../plans/m4-lighting-looks-4-scene-looks.md) (Decisions 1–4), within the
accepted decision: how the theater keeps its definitions.
- **A part `looks`** in `theater` holds them: the definition model, the `LookCatalog` with the fallbacks, the
  `LookSource` port and `resolveSceneLook` (pure, in `domain/`); the bundled source and the codec with its schema
  (`data/`); `lookCatalogProvider` and `TheaterLookVocabulary` (`presentation/`). It uses `effects`, whose renderers
  and parameter types stay there.
- **Versioned files.** `assets/theater/looks/{times,seasons,weathers,moods,variants,toolkit}.json`, each
  `{"format": "kritzel-theater.looks", "version": 1, "definitions": [...]}`, with
  `looks/data/schema/looks.v1.schema.json` (no `additionalProperties: false`). The codec follows ADR-0026: an unknown
  key stays with its definition and is ignored, a newer file is read as far as understood, a broken definition (a wrong
  type, a grade, sky, time, weather or style value out of range, an unknown renderer) is skipped and the rest load, and
  an unknown closed value takes its fallback; each note stays on the catalog (`LookCatalog.notes`), nothing is logged. The shipped files load whole, without
  notes (test). Ids are unique per axis.
- **Sources.** `LookSource.files()`; `LookCatalog.merge` reads the sources in order, the bundled one first and
  authoritative: a later source may add ids, never replace a built-in. Only `BundledLookSource` exists; uploaded
  definitions (and how they are checked) are the extensibility spike's question.
- **What stays code.** The renderers (the grade shader, clouds, rain, snow, thunder, rainbow, fog, shimmer,
  transitions; the corner bodies until 2026-12-26); a definition picks one by name and gives its parameters.

## Consequences
- A new look is a definition in the theater: no format bump, no migration; older apps keep and store it and play the
  neutral look.
- Old stories get better looks when the definitions improve.
- The writer's prompt and the checks of its answers depend on the vocabulary being wired (`appOverrides()`); without it
  the writer offers no looks.
- The writer reads the vocabulary (plan [writer-looks](../../plans/m4-lighting-looks-6-writer-looks.md), 2026-12-22):
  `StoryMaterial` puts every axis's entries into the request (`LookChoices`; every id, the writer hints up to 2,400
  characters), and an unwired vocabulary makes a write fail visibly instead of writing without looks. The ids the answer
  names are checked by `unknownLookIds` beside the port (`stories/script`), not by the pure gate: an unknown id gets one
  repair round and is then kept, counted in the answer's needs, and played as the axis's neutral look. A new definition
  reaches the writer without a schema change (the look ids are text in the writer's format, not enums).
- The light colours and light source kinds play through the same catalog (plan
  [lights-and-toolkit](../../plans/m4-lighting-looks-5-lights-and-toolkit.md), 2026-12-22): a glow's colour hint and a
  `light` step's colour pick the glow variant `glow.<hint>`, a wash or particle preset its toolkit definition, a
  weather's `sunGlow` factor how much a drawn sun glows in it; an unknown hint glows warm, an unknown preset plays the
  step's own values. A new colour hint or preset is a definition; a new light source kind still glows as "other light".
- Tests: the id syntax, the fallbacks, and that unknown ids round-trip through the codec (fixtures
  `every_feature_v5.json`, `newer_version.json`).
- **One stage mode (review "Lighting & looks" F6), 2026-12-23**, plan
  [editor-scene-looks](../../plans/m4-single-editor-scene-looks.md): the stage always plays looks. Until the
  definitions are given it holds the empty catalog, whose looks are the axes' neutral ones and whose variants and glows
  are the renderers' defaults; a definitions file the theater can't read leaves the show on that catalog (the error is
  reported) instead of switching the stage into a mode without looks. The story editor's stage view shows each scene's
  start with its look (owner, 2026-12-23).
- **Amendment "effects" (2026-12-24, plan [effects-round-2](../../plans/m4-single-effects-round-2.md), Decision 14,
  isaqb H5)** under [ADR-0030](0030-effects-are-open-hierarchical-ids.md): the catalog gains the axis `effect`
  (`assets/theater/looks/effects.json`: the effect categories, ids with aliases, settings, details, `replaces`, renderer
  parts and the light tint rules; the schema extended additively, envelope version 1). The `LookVocabulary` port gains
  `effects()` → `EffectVocabulary`, which `TheaterLookVocabulary` builds from the catalog, the state entries (`time:`,
  `dark:`) from the time definitions, which gain `tags` (their state ids) and `aliases` (`en`, `de`) so a time's words
  have one home. The new time `darkRoom` (dark without sky; drawn lamps, candles, fire and windows glow and pool) is a
  time definition. The writer's request carries the effect menu (LLM format 3); its look hints' cap went from 2,400 to
  2,600 characters.
- **Note (2026-12-26, plan [lights-quick-wins](../../plans/m5-single-lights-quick-wins.md)):** the stage adds no sky
  bodies: a time's `corner` and its light's `spreadDeg` are accepted and unused (ADR-0026; no format or schema change,
  `times.json` no longer carries them), and the sky bodies' corner-only values (`starCount`, `starSize`, `twinkle`,
  `moonScale`, `moonFull`) stay in the data, unused where a drawn moon doesn't read them. The time's light is a grade
  pool on the scene's `lightOn` role, no beam.
- **Amendment "the rig" (2026-12-26, plan [light-rig](../../plans/m5-lights-stage-2-light-rig.md),
  [ADR-0036](0036-the-stages-light-is-one-rig.md))**: the looks files go to **version 2**
  (`lib/features/theater/looks/data/schema/looks.v2.schema.json`). A time of day is a light-rig definition (`ambient` sky and
  ground, `key` with `kelvin` or `colour`, `strength` and `arc`, `glow`, `night`, `sky`, `order`, `moon`, `offered`,
  `aliasOf` with its own `key` over the other time's); a weather carries the rig's multipliers (`ambientMul`,
  `groundMul`, `keyMul`, `saturation`, `contrast`, `shadows`, `fog`, `skyBand`, its edge glow). The closed `SceneTime`
  goes; `isNight` and `hasSky` are data. A version 1 time or weather is read through a mapping (`rigFromVersion1`,
  `weatherFromVersion1`: the night colour and grade give the ambient pair, `light.side` and `height` the arc) and the
  catalog notes that it was. The axis' neutral time is `noon`; `day` is its alias and `sunrise` dawn's. Seven new
  times (`dawn`, `morning`, `noon`, `afternoon`, `goldenHour`, `blueHour`, `dusk`) are defined; a definition with
  `offered: false` resolves by id but is left out of the writer's and the editor's vocabulary. The story format is
  unchanged: times stay open look ids.
- **Note (2027-01-01, plan [effect-looks](../../plans/m5-effect-pieces-props-1-effect-looks.md)):** the effect style is
  retired. The stage has one look for each effect; the setting "How do the effects look?" and its preference are gone,
  and a story's `style` ([ADR-0022](0022-story-script-format-v2.md), Decision 13) stays in the format and is ignored
  until the next format version drops it. A toolkit preset names its shape; whether it plays as lit paper or as light
  is the renderer's.
