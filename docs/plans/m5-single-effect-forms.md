---
type: Plan
title: "M5 · Single plan · Effect forms: every material stays, bursts, hits and trails"
description: "The owner's decision of 2027-01-01, a step of its own between plan effect-looks and part 2 of \"Effect pieces and props\": twelve materials (fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves, water, snow, bubbles), each in four forms (it stays, it bursts, an impact, a trail behind a moving figure). 16 of the 48 exist and keep their ids, 32 are new. One mechanism: two short lists in effects.json that the catalog crosses into effect ids, and one recipe per material and form in theater/weather. Water, snow and bubbles are new; sparks become visible by day; dust becomes many tiny beige and brown puffs that fade fast, low at the ground. Nothing is offered to the writer yet; no story format change, no new dependency, no module, 0 USD."
tags: [plan, theater, weather, effects, particles, materials, water, snow, dust, sparks, performance, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-01T23:50:00Z }
contract_version: 3
plan_id: effect-forms
milestone: M5
batch: single
revision: 1
approval: "approved by the owner 2027-01-01 (\"very good assessment, implement as proposed.\"); the scope is the coordinator's proposal, quoted in \"The owner's words\", with the owner's description of the dust of the same day"
mode: detailed
baseline: b1e4ce97
---
# M5 · Single plan · Effect forms: every material stays, bursts, hits and trails

Ticket: none. `TASKS.md`, M5, under "Plan B 'Effect pieces and props'", the line "Effect forms". Decision:
`FIRST_DRAFT.md`, "Every effect material in four forms (owner, 2027-01-01)".

Mode **detailed**: new renderers on the stage's frame budget, a new shape of the effect definitions, two approved looks
next to two that change.

**Written and executed on Opus.** The owner decided on 2027-01-01 that Opus plans and builds this step, an exception to
`CLAUDE.md`, "Who writes and who executes a plan". The executing session reads the pictures itself; the owner sees them
before the merge (T7).

**When and where:** after PR #321 (plan [effect-looks](m5-effect-pieces-props-1-effect-looks.md)) is merged and before
part 2 of the batch ([family-pieces-and-props](m5-effect-pieces-props-2-family-pieces-and-props.md)). Worktree
`../kritzel-theater-forms`, branch `feat/effect-forms`. It was cut from `feat/effect-looks` at the baseline; at the
start, `git fetch` and `git rebase origin/main`, so only this plan's commits remain, and note the new base. PR #321
may still change files named here: read them again first.

## The owner's words (2027-01-01)
- The request: "wasn't the impact supposed to have multiple variations too? dust, sparks etc.? also you built the fire
  trail but left the dust and spark trail? i think we have a set of basic particle effects: fire, smoke (maybe fire +
  smoke as well or thats just a combination?), sparks, hearts, stars, dust (you maybe forgot that one?) and possibly
  others? i think we should for each of them have the trail and impact and stationary effects, maybe also the burst that
  we had for fire. please assess that"
- The proposal he approved: dust, smoke and spark trails and impacts exist already; fill every gap of the table; add
  water (jumping into a puddle), snow (a snowball hit) and bubbles (under water); the writer picks a material and a form
  instead of learning 48 effects; improve sparks (almost invisible by day) and dust (pale, too much like smoke); a small
  step of its own before part 2; the writer learns the words in part 4; no AI cost; paper scraps are the impact when a
  story names no material.
- The approval: "very good assessment, implement as proposed."
- The dust, binding in all four forms: "okay, as mentioned, the dust should be a bit more yellow, beige, brownish and it
  should be more like multiple tiny clouds that disperse faster to differentiate it from the smoke."
- Approved before and kept as they look ("The pictures look good."): hearts, leaves, stars, the burning figure, the fire
  burst, the fire trail.

## What exists, read in the code
| Material | stays | burst | impact | trail |
| --- | --- | --- | --- | --- |
| fire | `fire` | `fire:burst` | **new** | `trail:fire` |
| smoke | `smoke` | **new** | `impact:smoke` | `trail:smoke` |
| sparks | **new** | `sparks` | `impact:sparks` | `trail:sparks` |
| dust | **new** | `dust` | `impact:dust` | `trail:dust` |
| hearts | **new** (1) | **new** | **new** | **new** |
| stars | `magic:rising-stars` | **new** | **new** | **new** |
| sparkles | **new** (2) | `magic:sparkle` | **new** | **new** |
| paper | **new** (3) | `magic:confetti` (3) | `impact:paper` | **new** |
| leaves | **new** (4) | **new** | **new** | **new** |
| water, snow, bubbles | **new** | **new** | **new** | **new** |

Where the proposal's table was wrong:
1. **Hearts don't stay.** `magic:hearts` plays the preset `particles.hearts` with `burst: true`: one lot rises for about
   2.6 s and is gone. Its definition only says that it lasts.
2. **Sparkles don't stay.** `magic` and `magic:sparkle` are one burst of 2.4 s (`LitRecipes.sparkle`, `burst: true`).
3. **Paper is the other way round.** `magic:confetti` is one throw upward (`burst: true`), so the burst is built and
   "stays" is missing. Nothing lets confetti rain.
4. **Leaves fall over the whole stage only** (`weather:leaves`, and `weather:wind` blows leaves and scraps across). Around
   a figure or at a place there are none. The same holds for snow.

So 16 of 48 exist and 32 are new. Two more findings:
- `materialBurst` has a case for fire, but it plays sparks, and no id reaches it.
- Dust looks like smoke because the same puff draws both: 26–58 units wide before it grows, and its light edge is mixed
  75 % toward white (`ParticleLight.puffEdge`). By day that edge is `#F2ECE4`, nearly the paper; at night dust's body is
  `#847D78`, a grey.

## Outcome and scope
- **Outcome:** every cell of the table plays, on a figure or at a place, by day and at night, lit like the rest of the
  stage. A material and a form are two words (`impact:snow`, "trail of hearts", „Spur aus Herzen"). Every id of today
  plays as before, except the looks of sparks and dust.
- **Burst or impact:**

  | | Burst | Impact |
  | --- | --- | --- |
  | What happens | It blows outward by itself | Something hits |
  | Where it starts | The middle of who, or the point | The point of the hit: the feet for dust, water, snow and leaves, the middle of who for the others |
  | Which way | All round | Along `direction`, a cone of 100°. Without one: flat to both sides and up, as from a landing |
  | How long (the step) | 1.2 s; it hangs and fades | 0.8 s; most of it flies in the first 0.2 s |
  | Pieces | many | fewer, larger and faster |

- **Fire with smoke** stays the setting `smoke: on` of `fire`, not a material.
- **Acceptance:**
  - all 48 pairs resolve from the id in both orders, from an English and from a German phrase, and play something;
  - the same ids and words as today resolve to the same effects, and the writer's request is byte for byte the same;
  - the dust test holds (T3): colour, lifetime, size and rise against smoke;
  - sparks by day differ clearly from light paper (T3's test);
  - 150 particles an effect and 300 a stage hold in every form;
  - every new case of "Measure all" delivers at least 30 frames a second (120 in 4 s), the mean of two runs, at each
    detail level on the Android tablet emulator;
  - `weather` stays under its mark of 7,000 lines;
  - the owner has seen the sheets and said yes before the merge.
- **Pending after the merge (the owner's):** the low-end tablet's "Measure all". A case under 30 frames a second is fixed
  first in the next plan.
- **Non-goals:** offering the words to the writer (part 4); the family's own pieces (part 2); sounds; a new magic stream;
  `magic:hearts` (it keeps its one rising lot) and `magic:fireflies`; the built-in `impact` particle step (paper scraps,
  the owner's choice).

## Repository and architecture

### One mechanism: two lists, crossed
`assets/theater/looks/effects.json` gains two arrays beside `categories`, as `sources` and `indoorWords` were added to
`toolkit.json`: optional keys, no new version of the look format. Nothing persisted changes, because effect ids are open
since story format v6.

```json
"forms": [
  {"id": "lasting", "default": "sparkles", "on": "stage", "lasting": true, "labels": {…}, "writerHint": "goes on until it is ended", "phrases": {"en": ["lasting {many}"], "de": ["anhaltend {many}"]}},
  {"id": "burst", "default": "stars", "on": "stage", "lasting": false, "seconds": 1.2, …, "phrases": {"en": ["burst of {many}", "{many} burst"], "de": ["schwall {many}"]}},
  {"id": "impact", "default": "paper", "on": "stage", "lasting": false, "seconds": 0.8, …, "phrases": {"en": ["impact with {many}"], "de": ["aufprall mit {many}"]}},
  {"id": "trail", "default": "dust", "on": "figure", "lasting": true, …, "phrases": {"en": ["trail of {many}", "{one} trail"], "de": ["spur aus {many}", "{one}spur"]}}],
"materials": [
  {"id": "hearts", "labels": {…}, "writerHint": "love, joy", "settings": ["size", "tint"],
   "words": {"en": {"one": "heart", "many": "hearts"}, "de": {"one": "herz", "many": "herzen"}},
   "cells": {"burst": {"aliases": {…}, "writerHint": "…"}}},
  {"id": "sparks", …, "cells": {"burst": {"is": "sparks"}, "lasting": {"aliases": {"en": ["sparkler"], "de": ["wunderkerze"]}}}}]
```
- **The ids** are `<form>:<material>`: `lasting:sparks`, `burst:hearts`, `impact:water`, `trail:leaves`. `lasting` and
  `burst` are two new categories; `impact` and `trail` exist. Form first, for three reasons: `impact:` and `trail:` are
  built that way; a trail belongs to a figure and a burst has a length, which are facts of the form; and
  `StageEffectStep.burstLengths` goes by prefix, so `sparks:lasting` would count as a burst.
- **A cell that exists keeps its id.** `"is"` names it: `burst:fire` is an alias of `fire:burst`, `lasting:stars` of
  `magic:rising-stars`, `burst:paper` of `magic:confetti`, and so on for the 16. A definition written in `definitions`
  always wins over a crossed one and keeps its labels, hint, aliases, settings and length.
- **The crossing** (`looks/domain/effect_materials.dart`, new, pure): `crossMaterials(forms, materials, written)` gives
  the missing cells as ordinary `LookDefinition`s with `offered: false`, and for every cell the phrases no written
  definition has, as aliases: `form:word` and `word:form` for each material word in both languages, and the filled
  `phrases`. `LookCatalog.merge` calls it, so the resolver, `effectPartsOf`, the labs and the editor see plain
  definitions. The catalog keeps `forms` and `materials` readable for part 4.
- **German words are written, not built:** `{one}spur` takes the stem given (`herz`, `staub`, `seifenblasen`), and a cell
  can name its own phrases (`impact:snow`: "snowball", "schneeball"; `impact:water`: "splash", "platsch";
  `lasting:water`: "fountain", "springbrunnen"; `lasting:bubbles`: "bubbles", "soap bubbles", "seifenblasen").
  The bare words of today stay where they are ("hearts" is `magic:hearts`, "snow" `weather:snow`, "leaves"
  `weather:leaves`, "confetti" `magic:confetti`, "explosion" `fire:burst`).
- **One renderer name** `material` with `material` and `form` replaces `dust`, `smoke`, `sparks`, `impact` and `trail` in
  `plays`; `fire` stays for its flames, breath and burst. Settings: `size` for every cell, `tint` (the list `magic` has)
  where the material's entry says so; `colour`, `direction` and `strength` are the step's own.
- **What replaces what:** a lasting material keys by material and place, so sparkles around one figure and bubbles around
  another play together; a figure has one trail, as today; the old presets (`magic:hearts`, `magic:confetti`,
  `magic:fireflies`, `magic:rising-stars`) key by their preset instead of sharing one stream, else a throw of confetti
  would end the stars.
- **The script** (`stories/script`): `EffectIds.burst` and one line in `burstLengths` (1.2 s), `TimingDefaults.materialBurst`;
  `dust` goes from 1.6 to 1.0 s with its shorter puffs, in the definition and in `TimingDefaults` alike.

### The recipes, in `theater/weather`
- `weather/domain/material_looks.dart` (new, pure): `EffectMaterial` (the twelve) and `EffectForm` move here, and
  `List<MaterialLayer> materialLayers(material, form, {scale, strength, directed})`. A layer is a `LitRecipe` or a
  `PaperRecipe` with its start area, delay and colours. `MaterialGlow? materialGlow(material, form)` is the light.
  The four forms are one table of shapes (spread, speed, drag, stream or burst), the materials one table of looks; a
  cell that needs its own numbers overrides them. The recipes of today (`dust`, `smoke`, `hotSparks`, `trailRecipe`,
  `PaperRecipes.impact`) move in with their numbers.
- `weather/presentation/materials.dart`: one component `MaterialField` (a `LitField`) plays the layers of a lasting, a
  burst or an impact cell; it follows who (its box each frame), stops as a whole and gives its `glow`.
  `materialBurst` and `smokeColumn` become thin calls of it. `Trail` reads the same table.
- `LitPaper` gains the `emitter` `LitParticles` has, for trails and for staying around a figure.
- `LitKind` gains `drop`, `bubble` and `clump`. What they draw goes into a new file beside `lit_particles.dart` (824
  lines), not into its big switch.
- **The atlas** keeps its 384 × 192 pixels and every cell of today. Free and used: bubble 48 × 48 at (288, 128), clump
  32 × 32 at (336, 128), two frames of a popping bubble 32 × 32 at (16, 92) and (48, 92), drop 16 × 32 at (80, 92). The
  ring on the ground is the rain's (`splash0`–`splash3`). The paper atlas needs nothing new.
- **Budget:** a new cell takes at most 60 particles at `full` (a lasting one 40), within 150 and 300. `LitParticles` thin out
  ×0.6 and ×0.35; lit paper keeps its pieces and saves turning frames, as in effect-looks, so a paper cell has at most
  40. Glints, rings and pops play at `full` only, blooms at `full` and `lean`.

### The looks
| Material | Drawn as | Stays | Burst | Impact | Trail |
| --- | --- | --- | --- | --- | --- |
| fire | flame tongues, sparks | as today | as today | tongues thrown along the direction, sparks, a little smoke after | as today |
| smoke | grey puffs, large, joined, rising | as today | a big round puff (a magician vanishes) | as today | as today |
| sparks | hot streaks with a dark casing by day | a steady spray upward or along `direction` (a sparkler, a grinding wheel) | as today, new look | as today, new look | as today, new look |
| dust | many tiny beige to brown puffs | puffs keep popping up along the ground | a ring of puffs, low | puffs to both sides or along the direction | puffs at the heels |
| hearts | lit paper, soft glow at night | rise from who, one after the other | fly out all round, then float up | 8 to 12, larger, thrown along the direction | float up where who went |
| stars | points of light with a bloom | as today | shoot out all round and fade | 6 to 9 paper stars tumble out (a bump on the head) with a few glints | a comet's tail |
| sparkles | four-point glints and dots | twinkle around who | as today | a quick spray (a wand touches) | fairy dust that sinks |
| paper | lit scraps in the confetti's colours | rains from above who or the place | as today | as today | scraps whirl up behind |
| leaves | lit paper leaves in autumn colours | fall and circle around who | a heap is thrown up | thrown up from the feet (a jump into the heap) | whirl up behind |
| water | drops with a light and a dark side, rings on the ground | a fountain from the place, or drips from who | drops all round | a crown of drops and a wide ring (a puddle) | drops and rings at the heels |
| snow | clumps and powder, white with a cool blue shade | flakes swirl around who | a puff of powder with clumps | clumps fly apart and powder hangs (a snowball) | powder at the heels (a sledge) |
| bubbles | a thin bright rim, a glint, hardly a body | rise and sway, each pops at the end | a crowd rushes out and rises | a few large ones, most pop at once | rise behind (a diver) |

- **Without who and without a place** the light materials (hearts, stars, sparkles, paper, leaves, snow, bubbles) fill the
  stage, falling from the top or rising from the ground; fire, smoke, sparks, dust and water play low in the middle, as
  `smoke` and `fire` do today.
- **By day on light paper** nothing may rely on white: drops are blue `#4F9FC8` with a light spot, snow's shade side is
  `#A9BFD8`, a bubble's rim `#6FA3D6` to `#B58AD0`. At night they take the rig's light (`ParticleLight`), water and
  bubbles a cool edge.
- **Sparks by day:** each streak gets a second, wider one under it in a dark orange to red (`#B8360E`), starts yellow
  instead of white and is half as wide again. At night it stays added light as today. The sparks inside fire (burst,
  trail, breath) keep today's look: the casing is a switch of the recipe, on for the material sparks only.
- **Reduced motion:** each layer shows at most eight still pieces that fade (`stillCount`), no spray and no pops.

### The dust beside the smoke (binding)
Colours: `#D9B36C`, `#C79A57` and `#A67C47` mixed per puff (sand, beige, brown). The light edge takes 25 % of a warm light
`#FFE9B8`, not 75 % white; at night a puff keeps 35 % of its own colour against the blue light, so it stays brown.

| | Smoke (as today) | Dust (new) | Dust against smoke |
| --- | --- | --- | --- |
| Puff at birth, stays | 26–46 units | 8–14 | about a third |
| Puff at birth, burst and impact | 26–46 | 8–16 | about a third |
| Puff at birth, trail | 20–40 | 7–13 | about a third |
| Puffs alive: stays, burst, impact, trail | 30, 16, 16, 32 | 36, 34, 26, 38 | more |
| Life, stays | 2.2–3.6 s | 0.7–1.2 s | a third |
| Life, burst and impact | 0.8–1.4 s | 0.35–0.65 s | under a half |
| Life, trail | 1–2 s | 0.35–0.7 s | about a third |
| Spreading | 2.2 to 2.8 times its size over its whole life | 2.6 times in the first half of it, thinning as it grows | faster |
| Rise | climbs all its life | at most 45 units above the ground, then sinks | staying: under a third; the other forms: under a half |
| Joined up | puffs overlap into one column | puffs start at least 1.2 widths apart, so gaps show | separate |

Smoke keeps its grey `#9C9B9B`, its size, its rise and its slowness.

### The light
Only the rig lights the stage (ADR-0036): a cell with a glow asks for one practical through
`LightingSteps.fireLight`, which becomes `fieldLight(key, glow, {colour, flicker, strongest})`.

| Material | Colour | Strongest: stays, burst, impact, trail |
| --- | --- | --- |
| fire | the source `fire` | as today; impact 0.7 |
| sparks | `#FFB262` | 0.3, 0.8, 0.8, 0.4 |
| stars | its own (gold), or the tint | 0.2, 0.35, 0.3, 0.2 |
| sparkles | its own, or the tint | 0.15, 0.3, 0.3, 0.15 |
| the others | – | none: the rig lights them |

Bursts and impacts stay within `AudienceLimits.maxFlash`. The existing choice of the strongest practicals (6, 4, 3 by
level) decides when there are too many; the soft ones lose first.

### The stage
`_playMaterial`, `_breath` and `_trail` (about 200 lines) leave `stage_effect_player.dart` (1,165 lines) for
`stage/presentation/material_plays.dart`: it finds the place, builds the field, asks for its light and hands the stop
back. The player keeps the keys and the ends.

### Sizes
`weather` has 5,526 of 7,000 lines at the baseline. This plan may add 1,200 at most. At 6,800 the executor stops adding
and reports; the mark is the owner's. The named cut stays the one of effect-looks: the engine (`LitParticles`,
`WeatherAtlas`, the recipe model) as a part of its own. **Part 2 adds to `weather` as well and will most likely need that
cut first** (see its notes). `stage` has 8,375 of 9,000, `looks` no mark.

```mermaid
flowchart LR
  lists["effects.json (changed): forms × materials"] --> cross["looks: crossMaterials (new)"]
  cross --> catalog["LookCatalog (changed): plain definitions"]
  catalog --> player["stage: StageEffectPlayer (changed)"]
  player --> plays["stage: material_plays (new)"]
  plays --> table["weather: material_looks (new), 12 materials × 4 forms"]
  plays --> field["weather: MaterialField, Trail (changed)"]
  table --> field
  field --> light["weather: LitParticles, LitPaper, atlas (changed)"]
  plays --> steps["lighting: LightingSteps.fieldLight (changed)"]
```

## Architecture check (isaqb, planning mode, 2027-01-01)
- **E1 (medium): 48 written definitions would repeat each fact up to twelve times.** A form's length and place and a
  material's words belong to the form and the material. Folded in: two lists and a crossing; only what is special to a cell
  is written at the cell.
- **E2 (medium): a material has two homes,** its words in `looks` (JSON) and its look in `weather` (Dart). That is the
  split of every renderer today, and `looks` may not use `weather`. The word joins them; a test in `stage` walks both
  tables in both directions, so neither side can have a pair the other lacks.
- **E3 (medium): `weather` nears its mark.** Accepted for this step with the limits under "Sizes". Raising the mark is
  not proposed: the cut is known and part 2 is the better place for it.
- **E4 (low): `stage_effect_player.dart` grows with every effect.** Folded in: `material_plays.dart`.
- **E5 (low): the script names one more burst** (`burst`), as it names the others (effect-looks, P2). The existing test
  keeps both alike.
- No new module, part, dependency or cycle; the level-2 diagram of `theater` stays as it is.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Ids | `<form>:<material>`; existing ids stay and the pair is their alias | See "One mechanism"; renaming would touch stored stories for nothing | ADR-0030 |
| 2. The word for "stays" | `lasting` | "steady" already means a time or darkness in ADR-0030; "stay" reads like an order | – |
| 3. Hearts and confetti as they are | `magic:hearts` stays one rising lot beside the four new forms; `magic:confetti` is the burst of paper | The owner approved both looks; making `magic:hearts` last would leave hearts on in every stored story | owner, "The pictures look good." |
| 4. Stars | Light when they stay, burst and trail; paper stars for the impact | The approved star is light; a bump on the head is a comic sign and needs a shape | proposal |
| 5. An impact without a material | Paper scraps | Unchanged | owner 2027-01-01 |
| 6. Dust's numbers | As in "The dust beside the smoke" | The owner's words; the test holds the difference, not each number | owner 2027-01-01 |
| 7. Snow and leaves beside the weather's | `weather:snow` and `weather:leaves` stay the weather over the stage; the forms play at who or a place | One is weather, the other something that happens | – |
| 8. The pictures | The owner sees them before the merge, outside the repository; after his yes the sheets go on an evaluation page | As he saw the last ones | coordinator |
| 9. Story style, formats | No story, stage set or scan format change, no look format version | Open ids, optional keys | CLAUDE.md |

## Tasks
Short paths are below `lib/features/theater/`. Each task ends with its check green, a line in "Execution notes" and a
commit; adjacent tests may be edited in every task.

### T1 — The two lists
- Behavior: "One mechanism": the arrays, the two categories with their bare definitions, the crossing, the renderer name
  `material`, the keys, the burst in the script.
- Paths: `assets/theater/looks/effects.json`, `looks/domain/{effect_materials (new),effect_definitions,look_catalog,look_source}.dart`,
  `looks/data/look_codec.dart`, `looks/data/schema/looks.v2.schema.json`, `looks/looks.dart`,
  `stage/presentation/{effect_plays,stage_effect_player}.dart`,
  `lib/features/stories/script/domain/{effect_id,timeline_step,script_limits}.dart`.
- Before the first edit, save what today's words resolve to: every alias and id of the vocabulary, every effect id in
  `test/` fixtures and the sample stories, and the writer's menu text.
- Check: `flutter test test/features/theater/looks test/features/stories/script test/features/stories/writing`, with new
  tests: 48 pairs resolve in both orders and from one phrase a language; the saved words resolve as before; the menu and
  the writer's instructions are unchanged byte for byte; no alias names two ids; a burst here is a burst in the script.
- Stop if: the resolver in `stories/script` has to change, or a stored effect would resolve to something else.

### T2 — The mechanism, nothing looks different
- Depends on T1. Behavior: `material_looks.dart`, `MaterialField`, `Trail` on the table, `LitPaper.emitter`,
  `LightingSteps.fieldLight`, `material_plays.dart`; only the 16 existing cells, with today's numbers and the same order
  of random draws. A commit of its own.
- Paths: `weather/**`, `stage/presentation/**`, `lighting/presentation/lighting_steps.dart`.
- Check: the rig before and after
  (`KRITZEL_CRAYON_SHOTS=build/eval/effect-forms/<before|after> flutter test test/eval/looks/crayon_comparison_test.dart`)
  writes identical PNG files; `flutter test test/features/theater`; `python3 scripts/check_boundaries.py`.
- Stop if: a kind differs and the reason isn't one line in the notes.

### T3 — Sparks by day, and the dust
- Depends on T2. Behavior: "Sparks by day" and "The dust beside the smoke", in every form that exists; the edge's share of
  white becomes the material's.
- Check: `flutter test test/features/theater/weather`, with two new tests:
  - **dust against smoke**, for each form they share by then (T4 adds the rest), by day, at night and under the moon: the
    mean puff at birth is at most 0.45 of smoke's, the mean life at most 0.5, the count higher, the highest point of a
    simulated run at most a third of smoke's when it stays and half in the other forms, and never more than 45 units above
    the ground (normal size); puffs start at least 1.2 widths apart; the drawn colour of
    body and edge lies at least 25 (CIE76) from smoke's, its hue between 25° and 50° with a saturation of at least 0.35,
    and by day at least 30 from the paper `#FBF7EA`;
  - **sparks by day**: the drawn casing lies at least 40 (CIE76) from that paper over the first 70 % of a spark's life.
- Stop if: dust can't keep its hue at night without glowing (show a picture of both).

### T4 — The new cells of fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves
- Depends on T2, T3. Behavior: their 20 new cells by the looks table, with light.
- Check: `flutter test test/features/theater`, with: every pair plays particles and is gone after its end or stop; who
  walks and the field follows; who leaves and it ends; a burst spreads to all sides, an impact stays inside its cone (and
  without a direction goes up and to both sides); caps with three lasting cells at once; still pieces under reduced
  motion; a burst's light within the little ones' limit of 0.6; a place outside the picture crashes nothing.

### T5 — Water, snow, bubbles
- Depends on T2. Behavior: the kinds `drop`, `bubble`, `clump`, their sprites in the free cells, 12 cells.
- Check: as T4, plus: a drop leaves its ring on the ground line of who or the place; a bubble pops inside the picture;
  every cell of today in the atlas is pixel for pixel the same; by day each of the three lies at least 25 (CIE76) from
  the paper.

### T6 — Goldens, device test, labs, speed
- Depends on T4, T5.
- Goldens: `test/features/theater/stage/effect_looks_golden_test.dart` gets three boards, each by day and at night at the
  three levels (18 files): staying and trailing paper and light; bursts and impacts of paper and light; water, snow,
  bubbles and dust beside smoke. They are written on Linux by `goldens.yml` after the first push, looked at, committed.
  Expected to change: the 6 files of the board `bursts` (dust). Any other changed golden is a mistake.
- Device test: `integration_test/effect_forms_test.dart` (new): a show in which every material plays at least once and
  every form with several, to its end, with four screenshots. Run on a local Android phone and tablet emulator with
  `lights_weather_test.dart` and `effects_round_2_test.dart`; CI runs both because `integration_test/` changes.
- Labs: the effect ids lab shows the crossed ids by itself (check it). `tool/story_player/lights_bench.dart` gets ten
  scenes: two or three materials each for staying (3), bursts again and again (2), impacts again and again (2), trails
  (2), and a cap case: a fire, sparkles and bubbles that stay, a trail of stars, rain. Every new cell is in one of them.
- Speed: "Measure all" twice on the Android tablet emulator, profile build, one boot, nothing else running; the mean of
  both into `docs/evaluations/effects.md`.
- Check: `flutter test test/tool`; the numbers against 120 frames in 4 s.
- Stop if: a case stays under 120 after its counts were cut once by a third (report numbers and options).

### T7 — The pictures, and the owner's look
- Depends on T6. The rig (`test/eval/looks/crayon_comparison_test.dart`) gets a kind per pair and writes, on the demo
  meadow with the made-up drawings only:
  - one sheet per material: four forms, each by day and at night, six moments in a row;
  - **dust beside smoke**: the same scene, the same moments, dust on the left and smoke on the right, for the four forms
    by day and at night;
  - sparks and dust before and after.
- The sheets stay in `build/eval/effect-forms/` (git-ignored). The session reads them against the looks table and the
  owner's words, tunes once, and hands the paths to the coordinator for the owner. Feedback from the owner is worked in
  and shown again.
- After his yes: `docs/evaluations/effect-forms.md` with the sheets as JPG files of at most 250 KB, what was read and what
  was tuned.
- Stop: no merge without the owner's yes.

### T8 — Docs
- `docs/effects-catalog.md`: the table material × form with ids, looks, lengths, light and detail levels; the corrected
  rows of `magic:hearts` and `magic:confetti`; the "Wanted" rows this fills. `docs/modules/theater.md`: `weather`,
  `looks`, `stage` and the sizes. ADR-0030: amendment "Materials and forms" (two lists crossed, form first, a pair as
  alias of an existing id). ADR-0036: one sentence, the soft lights. `docs/plans/m5-effect-pieces-props-2-…` and `-4-…`:
  their notes brought to what was built. `TASKS.md`, `docs/evaluations/index.md`, `docs/log.md`.
- Check: the docs validator (`.claude/skills/validate/scripts/okf_validate.py docs`).

### T9 — Delivery
- The local gates of `CLAUDE.md`, "Build & test"; `flutter analyze` and `flutter test` in `webplayer/webstage` (it plays
  the same stage and has no CI); `/code-review` at medium effort with confirmed findings fixed. Push, PR titled
  `feat(theater): every effect material stays, bursts, hits and trails`, its body with `pr-summary` and the emulator
  results. CI green, the owner's yes (T7), merge commit, branch and worktree removed.

## Verification
| Acceptance | Check |
| --- | --- |
| 48 pairs by id and by word; nothing old resolves differently; the writer's request unchanged | T1 |
| The approved looks unchanged | T2's identical frames; only the `bursts` goldens change |
| Dust is not smoke; sparks by day | T3's tests; T7's side-by-side sheet |
| Every pair plays, follows, ends, within caps and limits | T4, T5 |
| Phones and tablets, portrait and landscape | the device test; the goldens hold the stage |
| Speed | T6; the owner's tablet after the merge |
| Structure and size | `python3 scripts/check_boundaries.py`, `test/architecture/theater_entries_test.dart` |

## What the other parts of the batch need to know
- **Part 2 (the family's pieces).** A material names the piece word it draws (`hearts` → `heart`, `stars` → `star`,
  `water` → `drop`, `snow` → `flake`, `leaves` → `leaf`, `paper` → `scrap`), so a heart the family marked `effect:heart`
  plays in every form of hearts without more code. `bubble` is a new piece word for its `pieces.json`. A star the family
  drew plays as lit paper, not as a point of light. `weather` will be near its mark: the engine's cut comes first there.
- **Part 3 (default props).** Nothing changes. A prop is a role, so a form on `who` works on it.
- **Part 4 (the writer).** The two lists, one line each:
  - forms: `lasting` goes on until it is ended; `burst` blows outward once; `impact` is a hit, with a direction; `trail`
    is left behind by who moves;
  - materials: fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves, water, snow, bubbles.
  - The menu is full: 1,464 of 1,470 characters, and that plan allows 150 more. One line with both lists takes about 320;
    48 ids would take over 600. It has to free about 170 (the `magic` line can lose its hearts, confetti, stars and
    sparkles) or ask for a larger cap.
  - Once `burst` is offered it is a category word, and the resolver takes the first one in a phrase: "a burst of rain"
    would name the burst, not the rain. Test such phrases before offering it.

## Authority
- **Scope:** `lib/features/theater/**`, `lib/features/stories/script/domain/{effect_id,timeline_step,script_limits}.dart`,
  `assets/theater/looks/effects.json`, `tool/story_player/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`,
  `FIRST_DRAFT.md`. No change in `pubspec.*`, `shaders/`, `android/`, `ios/` or `architecture-rules.json`.
- **VCS:** branch `feat/effect-forms`, the rebase onto `origin/main` before the first push, commits, push, PR, the
  `goldens.yml` run, the merge commit after the owner's yes.
- **Devices:** local Android emulators (phone and tablet). No paid requests (0 USD).
- **Stop and ask:** a persisted format change; a new dependency; a raised mark; a new module or part; anything in a
  task's "Stop if".
- Blocking questions: none.

## Execution notes (nonbinding)
