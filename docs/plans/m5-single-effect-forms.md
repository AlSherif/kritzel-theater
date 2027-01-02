---
type: Plan
title: "M5 · Single plan · Effect forms: every material stays, comes once, bursts, hits and trails"
description: "The owner's decision of 2027-01-01, a step of its own between plan effect-looks and part 2 of \"Effect pieces and props\": twelve materials (fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves, water, snow, bubbles), each in five forms (it stays, one soft lot comes and goes once, it bursts, an impact, a trail behind a moving figure). 17 of the 60 exist and keep their ids, 43 are new. One mechanism: two short lists in effects.json that the catalog crosses into effect ids, and one recipe per material and form in theater/weather. Water, snow and bubbles are new; sparks become visible by day; dust becomes many tiny beige and brown puffs that fade fast, low at the ground. Nothing is offered to the writer yet; no story format change, no new dependency, no module, 0 USD."
tags: [plan, theater, weather, effects, particles, materials, water, snow, dust, sparks, performance, m5]
generated: { by: claude-code/claude-opus-5-6, at: 2027-01-01T23:58:00Z }
contract_version: 3
plan_id: effect-forms
milestone: M5
batch: single
revision: 2
approval: "approved by the owner 2027-01-01 (\"very good assessment, implement as proposed.\"); the scope is the coordinator's proposal, quoted in \"The owner's words\", with the owner's description of the dust of the same day; revision 2 adds the fifth form `once` on the owner's words of the same day (\"the one time thingy is a bit like impact? or we use an extra form for it 'spawn' or whatever so that everything again exists in all forms.\"), settled by the coordinator"
mode: detailed
baseline: b1e4ce97
---
# M5 · Single plan · Effect forms: every material stays, comes once, bursts, hits and trails

Ticket: none. `TASKS.md`, M5, under "Plan B 'Effect pieces and props'", the line "Effect forms". Decision:
`FIRST_DRAFT.md`, "Every effect material in five forms (owner, 2027-01-01)".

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

**Revision 2 (2027-01-01):** the fifth form `once`, 12 cells more; `magic:sparkle` moves from "burst" to "once", where its
code puts it; `material_plays.dart` takes plain values, so the stage can play a cell without a story step. What figures set
off by their own actions is research of M6, not part of this plan.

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
- The dust, binding in every form: "okay, as mentioned, the dust should be a bit more yellow, beige, brownish and it
  should be more like multiple tiny clouds that disperse faster to differentiate it from the smoke."
- On the fifth form: "the one time thingy is a bit like impact? or we use an extra form for it "spawn" or whatever so that
  everything again exists in all forms." (The rest of that message, on jumping, running and weight, is in `TASKS.md`, M6.)
- Approved before and kept as they look ("The pictures look good."): hearts, leaves, stars, the burning figure, the fire
  burst, the fire trail.

## What exists, read in the code
| Material | stays | once | burst | impact | trail |
| --- | --- | --- | --- | --- | --- |
| fire | `fire` | **new** | `fire:burst` | **new** | `trail:fire` |
| smoke | `smoke` | **new** | **new** | `impact:smoke` | `trail:smoke` |
| sparks | **new** | **new** | `sparks` | `impact:sparks` | `trail:sparks` |
| dust | **new** | **new** | `dust` | `impact:dust` | `trail:dust` |
| hearts | **new** | `magic:hearts` (1) | **new** | **new** | **new** |
| stars | `magic:rising-stars` | **new** | **new** | **new** | **new** |
| sparkles | **new** | `magic:sparkle` (2) | **new** | **new** | **new** |
| paper | **new** | **new** | `magic:confetti` (3) | `impact:paper` | **new** |
| leaves | **new** (4) | **new** | **new** | **new** | **new** |
| water, snow, bubbles | **new** | **new** | **new** | **new** | **new** |

Where the proposal's table was wrong:
1. **Hearts don't stay.** `magic:hearts` plays the preset `particles.hearts` with `burst: true`: one lot rises for about
   2.6 s and is gone. Its definition only says that it lasts. That is the form "once".
2. **Sparkles don't stay, and they don't burst either.** `magic` and `magic:sparkle` are one lot of 2.4 s
   (`LitRecipes.sparkle`): glints appear all over who, hardly move (0–40 units a second), twinkle and fade. That is "once"
   too, although its hint says "burst".
3. **Paper is the other way round.** `magic:confetti` is one hard throw upward (320 units a second, falling back under
   gravity), so the burst is built and
   "stays" is missing. Nothing lets confetti rain.
4. **Leaves fall over the whole stage only** (`weather:leaves`, and `weather:wind` blows leaves and scraps across). Around
   a figure or at a place there are none. The same holds for snow.

The smoke puff inside `impact:smoke` and `fire:burst` flies apart at up to 240 units a second: the look of a burst, not of
"once". So 17 of 60 exist and 43 are new. Two more findings:
- `materialBurst` has a case for fire, but it plays sparks, and no id reaches it.
- Dust looks like smoke because the same puff draws both: 26–58 units wide before it grows, and its light edge is mixed
  75 % toward white (`ParticleLight.puffEdge`). By day that edge is `#F2ECE4`, nearly the paper; at night dust's body is
  `#847D78`, a grey.

## Outcome and scope
- **Outcome:** every cell of the table plays, on a figure or at a place, by day and at night, lit like the rest of the
  stage. A material and a form are two words (`impact:snow`, "trail of hearts", „Spur aus Herzen"). Every id of today
  plays as before, except the looks of sparks and dust and a soft light from stars and sparkles.
- **The three that end by themselves:**

  | | Once | Burst | Impact |
  | --- | --- | --- | --- |
  | What happens | One soft lot appears and is gone | It blows outward by itself | Something hits |
  | Where it starts | All over who, or around the point | The middle of who, or the point | The point of the hit: the feet for dust, water, snow and leaves, the middle of who for the others |
  | How it moves | As the material does when it stays: hearts rise, leaves sink, bubbles sway up, smoke drifts | All round, fast | Along `direction`, a cone of 100°. Without one: flat to both sides and up, as from a landing |
  | How long (the step) | 1.0 s; the pieces live on for 1 to 3 s while the story goes on | 1.2 s; it hangs and fades | 0.8 s; most of it flies in the first 0.2 s |
  | Pieces | few | many | fewer than a burst, larger and faster |

- **Fire with smoke** stays the setting `smoke: on` of `fire`, not a material.
- **Acceptance:**
  - all 60 pairs resolve from the id in both orders, from an English and from a German phrase, and play something;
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
  `magic:fireflies`; the built-in `impact` particle step (paper scraps, the owner's choice); effects that a figure's own
  actions set off (a landing, running; M6).

## Repository and architecture

### One mechanism: two lists, crossed
`assets/theater/looks/effects.json` gains two arrays beside `categories`, as `sources` and `indoorWords` were added to
`toolkit.json`: optional keys, no new version of the look format. Nothing persisted changes, because effect ids are open
since story format v6.

```json
"forms": [
  {"id": "lasting", "default": "sparkles", "on": "stage", "lasting": true, "labels": {…}, "writerHint": "goes on until it is ended", "phrases": {"en": ["lasting {many}"], "de": ["anhaltend {many}"]}},
  {"id": "once", "default": "stars", "on": "stage", "lasting": false, "seconds": 1.0, …, "writerHint": "one soft lot comes and goes", "phrases": {"en": ["{many} once", "a few {many}"], "de": ["einmal {many}", "ein paar {many}"]}},
  {"id": "burst", "default": "stars", "on": "stage", "lasting": false, "seconds": 1.2, …, "phrases": {"en": ["burst of {many}", "{many} burst"], "de": ["schwall {many}"]}},
  {"id": "impact", "default": "paper", "on": "stage", "lasting": false, "seconds": 0.8, …, "phrases": {"en": ["impact with {many}"], "de": ["aufprall mit {many}"]}},
  {"id": "trail", "default": "dust", "on": "figure", "lasting": true, …, "phrases": {"en": ["trail of {many}", "{one} trail"], "de": ["spur aus {many}", "{one}spur"]}}],
"materials": [
  {"id": "hearts", "labels": {…}, "writerHint": "love, joy", "settings": ["size", "tint"],
   "words": {"en": {"one": "heart", "many": "hearts"}, "de": {"one": "herz", "many": "herzen"}},
   "cells": {"once": {"is": "magic:hearts"}, "burst": {"aliases": {…}, "writerHint": "…"}}},
  {"id": "sparks", …, "cells": {"burst": {"is": "sparks"}, "lasting": {"aliases": {"en": ["sparkler"], "de": ["wunderkerze"]}}}}]
```
- **The ids** are `<form>:<material>`: `lasting:sparks`, `once:bubbles`, `burst:hearts`, `impact:water`, `trail:leaves`.
  `lasting`, `once` and `burst` are three new categories; `impact` and `trail` exist. Form first, for three reasons: `impact:` and `trail:` are
  built that way; a trail belongs to a figure and a burst has a length, which are facts of the form; and
  `StageEffectStep.burstLengths` goes by prefix, so `sparks:lasting` would count as a burst.
- **A cell that exists keeps its id.** `"is"` names it: `burst:fire` is an alias of `fire:burst`, `lasting:stars` of
  `magic:rising-stars`, `once:hearts` of `magic:hearts`, `once:sparkles` of `magic:sparkle`, `burst:paper` of
  `magic:confetti`, and so on for the 17. A definition written in `definitions`
  always wins over a crossed one and keeps its labels, hint, aliases, settings and length.
- **The crossing** (`looks/domain/effect_materials.dart`, new, pure): `crossMaterials(forms, materials, written)` gives
  the missing cells as ordinary `LookDefinition`s with `offered: false`, and for every cell the phrases no written
  definition has, as aliases: `form:word` and `word:form` for each material word in both languages, and the filled
  `phrases`. `LookCatalog.merge` calls it, so the resolver, `effectPartsOf`, the labs and the editor see plain
  definitions. The catalog keeps `forms` and `materials` readable for part 4.
- **German words are written, not built:** `{one}spur` takes the stem given (`herz`, `staub`, `seifenblasen`), and a cell
  can name its own phrases (`impact:snow`: "snowball", "schneeball"; `impact:water`: "splash", "platsch";
  `lasting:water`: "fountain", "springbrunnen"; `lasting:bubbles`: "bubbles", "soap bubbles", "seifenblasen";
  `once:smoke`: "wisp of smoke", "rauchwölkchen"; `once:dust`: "a little dust", "etwas staub"). What can't be counted
  (smoke, dust, water, snow, fire, paper) switches "a few" and „ein paar" off at the material.
  The bare words of today stay where they are ("hearts" is `magic:hearts`, "snow" `weather:snow`, "leaves"
  `weather:leaves`, "confetti" `magic:confetti`, "explosion" `fire:burst`).
- **One renderer name** `material` with `material` and `form` replaces `dust`, `smoke`, `sparks`, `impact` and `trail` in
  `plays`; `fire` stays for its flames, breath and burst. Settings: `size` for every cell, `tint` (the list `magic` has)
  where the material's entry says so; `colour`, `direction` and `strength` are the step's own.
- **What replaces what:** a lasting material keys by material and place, so sparkles around one figure and bubbles around
  another play together; a figure has one trail, as today; the old presets (`magic:hearts`, `magic:confetti`,
  `magic:fireflies`, `magic:rising-stars`) key by their preset instead of sharing one stream, else a throw of confetti
  would end the stars.
- **The script** (`stories/script`): `EffectIds.burst` and `EffectIds.once`, two lines in `burstLengths` (1.2 s and
  1.0 s), `TimingDefaults.materialBurst` and `materialOnce`. `magic:sparkle` keeps its 2.4 s. `magic:hearts` stays a lasting
  effect to the script, with the same step of 1.0 s: as a burst, a stored story that ends its hearts would fail the
  validation (`script_validation.dart` refuses the end of a burst), and ending a lot that is over does nothing.
  `dust` goes from 1.6 to 1.0 s with its shorter puffs, in the definition and in `TimingDefaults` alike.

### The recipes, in `theater/weather`
- `weather/domain/material_looks.dart` (new, pure): `EffectMaterial` (the twelve) and `EffectForm` move here, and
  `List<MaterialLayer> materialLayers(material, form, {scale, strength, directed})`. A layer is a `LitRecipe` or a
  `PaperRecipe` with its start area, delay and colours. `MaterialGlow? materialGlow(material, form)` is the light.
  The five forms are one table of shapes (spread, speed, drag, stream or burst), the materials one table of looks; a
  cell that needs its own numbers overrides them. The recipes of today (`dust`, `smoke`, `hotSparks`, `trailRecipe`,
  `PaperRecipes.impact`) move in with their numbers.
- `weather/presentation/materials.dart`: one component `MaterialField` (a `LitField`) plays the layers of a lasting, a
  burst or an impact cell; it follows who (its box each frame), stops as a whole and gives its `glow`.
  `materialBurst` and `smokeColumn` become thin calls of it. `Trail` reads the same table.
- **"Once" is the staying recipe with a short window.** Today's two ways to end don't give it: a stream with a `duration`
  fades every piece within 0.35 s of its end, in mid-air, and a burst starts all its pieces in the same moment. So both
  recipes gain `window` (seconds, default 0): a burst whose pieces start spread over that time and then each live out
  their life. 0 is today's burst, number for number. A "once" cell takes the speed, sway, drag and spread of its staying
  cell, 0.5 s as its window, about half its pieces and a life of at most 3 s. Only fire (flames that flare up and go out), water and bubbles need
  numbers of their own.
- `LitPaper` gains the `emitter` `LitParticles` has, for trails and for staying around a figure.
- `LitKind` gains `drop`, `bubble` and `clump`. What they draw goes into a new file beside `lit_particles.dart` (824
  lines), not into its big switch.
- **The atlas** keeps its 384 × 192 pixels and every cell of today. Free and used: bubble 48 × 48 at (288, 128), clump
  32 × 32 at (336, 128), two frames of a popping bubble 32 × 32 at (16, 92) and (48, 92), drop 16 × 32 at (80, 92). The
  ring on the ground is the rain's (`splash0`–`splash3`). The paper atlas needs nothing new.
- **Budget:** a new cell takes at most 60 particles at `full` (a lasting one 40, a "once" one 24), within 150 and 300. `LitParticles` thin out
  ×0.6 and ×0.35; lit paper keeps its pieces and saves turning frames, as in effect-looks, so a paper cell has at most
  40. Glints, rings and pops play at `full` only, blooms at `full` and `lean`.

### The looks
| Material | Drawn as | Stays | Once | Burst | Impact | Trail |
| --- | --- | --- | --- | --- | --- | --- |
| fire | flame tongues, sparks | as today | flames lick up and go out | as today | tongues thrown along the direction, sparks, a little smoke after | as today |
| smoke | grey puffs, large, joined, rising | as today | one wisp drifts up and thins out | a big round puff (a magician vanishes) | as today | as today |
| sparks | hot streaks with a dark casing by day | a steady spray upward or along `direction` (a sparkler, a grinding wheel) | a short crackle | as today, new look | as today, new look | as today, new look |
| dust | many tiny beige to brown puffs | puffs keep popping up along the ground | a few puffs lift and settle | a ring of puffs, low | puffs to both sides or along the direction | puffs at the heels |
| hearts | lit paper, soft glow at night | rise from who, one after the other | as today (`magic:hearts`) | fly out all round, then float up | 8 to 12, larger, thrown along the direction | float up where who went |
| stars | points of light with a bloom | as today | a handful rises, twinkles and fades | shoot out all round and fade | 6 to 9 paper stars tumble out (a bump on the head) with a few glints | a comet's tail |
| sparkles | four-point glints and dots | twinkle around who | as today (`magic:sparkle`) | glints shoot out all round and twinkle out | a quick spray (a wand touches) | fairy dust that sinks |
| paper | lit scraps in the confetti's colours | rains from above who or the place | a handful of scraps sinks | as today | as today | scraps whirl up behind |
| leaves | lit paper leaves in autumn colours | fall and circle around who | a few leaves sink, swaying | a heap is thrown up | thrown up from the feet (a jump into the heap) | whirl up behind |
| water | drops with a light and a dark side, rings on the ground | a fountain from the place, or drips from who | a few drops well up and fall, one ring | drops all round | a crown of drops and a wide ring (a puddle) | drops and rings at the heels |
| snow | clumps and powder, white with a cool blue shade | flakes swirl around who | a short flurry sinks | a puff of powder with clumps | clumps fly apart and powder hangs (a snowball) | powder at the heels (a sledge) |
| bubbles | a thin bright rim, a glint, hardly a body | rise and sway, each pops at the end | a few sway up and pop | a crowd rushes out and rises | a few large ones, most pop at once | rise behind (a diver) |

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
Colours: `#E3C27A`, `#C9A565` and `#A48452` mixed per puff (sand, beige, brown), each over a darker soft rim (`#8A6A3A`) a
third wider. The light edge takes 25 % of a warm light `#FFE9B8`, not 75 % white; at night a puff keeps half of its own
colour against the blue light, so it stays brown. (Numbers of 2027-01-02, after the first sheets; see the execution notes.)

| | Smoke (as today; "once" is new) | Dust (new) | Dust against smoke |
| --- | --- | --- | --- |
| Puff at birth, stays and once | 26–46 units | 10–18 | under a half |
| Puff at birth, burst and impact | 26–46 | 10–19 | under a half |
| Puff at birth, trail | 20–40 | 8–15 | under a half |
| Puffs alive: stays, once, burst, impact, trail | 30, 15, 16, 16, 32 | 40, 22, 36, 28, 52 | more |
| Life, stays and once | 2.2–3.6 s | 0.7–1.1 s, the low third to 1.36 | under a half |
| Life, burst and impact | 0.8–1.4 s | 0.66–0.88 s, the low third to 1.09 | ends sooner |
| Life, trail | 1–2 s | 0.45–0.8 s, the low third to 1 | under a half |
| Spreading | 2.2 to 2.8 times its size over its whole life | 2.5 times in the first half of it, thinning in the second | faster |
| Rise | climbs all its life | at most 60 units above the ground, then sinks | staying and once: under a third; the other forms: under a half |
| Joined up | puffs overlap into one column | puffs start at least 1.2 widths apart, so gaps show | separate |

Smoke keeps its grey `#9C9B9B`, its size, its rise and its slowness.

### The light
Only the rig lights the stage (ADR-0036): a cell with a glow asks for one practical through
`LightingSteps.fireLight`, which becomes `fieldLight(key, glow, {colour, flicker, strongest})`.

| Material | Colour | Strongest: stays, once, burst, impact, trail |
| --- | --- | --- |
| fire | the source `fire` | as today; once 0.5, impact 0.7 |
| sparks | `#FFB262` | 0.3, 0.3, 0.8, 0.8, 0.4 |
| stars | its own (gold), or the tint | 0.2, 0.2, 0.35, 0.3, 0.2 |
| sparkles | its own, or the tint | 0.15, 0.15, 0.3, 0.3, 0.15 |
| the others | – | none: the rig lights them |

"Once", bursts and impacts stay within `AudienceLimits.maxFlash`. The existing choice of the strongest practicals (6, 4, 3 by
level) decides when there are too many; the soft ones lose first.

### The stage
`_playMaterial`, `_breath` and `_trail` (about 200 lines) leave `stage_effect_player.dart` (1,165 lines) for
`stage/presentation/material_plays.dart`: it finds the place, builds the field, asks for its light and hands the stop
back. The player keeps the keys and the ends, and turns a step and its plan into plain values:

```dart
/// Plays [material] in [form]; the stop of a lasting one or a trail, null for one that ends by itself.
void Function()? play(EffectMaterial material, EffectForm form,
    {RoleId? who, ui.Offset? at, double? directionDeg, double strength = 0.5, double size = 1, int? colour});
```
**The seam for M6:** no step, plan or setting word in that signature, and `size` is a number (the words `small`, `normal`,
`big` become 0.6, 1, 1.6 in the player). So the stage could later play a landing's dust by itself, as strong as the figure is
heavy. This plan builds no such caller; a test plays a cell through it without a step. Today's `_playMaterial` could not:
it takes the `StageEffectStep` and the `EffectPlan`.

### Sizes
`weather` has 5,526 of 7,000 lines at the baseline. The estimate is 950 to 1,100 more (the fifth form about 120 of
them: a recipe line per cell, `window` in two engines), so 6,500 to 6,650. At 6,800 the executor stops adding
and reports; the mark is the owner's. The named cut stays the one of effect-looks: the engine (`LitParticles`,
`WeatherAtlas`, the recipe model) as a part of its own. **Part 2 adds to `weather` as well and will most likely need that
cut first** (see its notes). `stage` has 8,375 of 9,000, `looks` no mark.

```mermaid
flowchart LR
  lists["effects.json (changed): forms × materials"] --> cross["looks: crossMaterials (new)"]
  cross --> catalog["LookCatalog (changed): plain definitions"]
  catalog --> player["stage: StageEffectPlayer (changed)"]
  player --> plays["stage: material_plays (new)"]
  plays --> table["weather: material_looks (new), 12 materials × 5 forms"]
  plays --> field["weather: MaterialField, Trail (changed)"]
  table --> field
  field --> light["weather: LitParticles, LitPaper, atlas (changed)"]
  plays --> steps["lighting: LightingSteps.fieldLight (changed)"]
```

## Architecture check (isaqb, planning mode, 2027-01-01)
- **E1 (medium): 60 written definitions would repeat each fact up to twelve times.** A form's length and place and a
  material's words belong to the form and the material. Folded in: two lists and a crossing; only what is special to a cell
  is written at the cell.
- **E2 (medium): a material has two homes,** its words in `looks` (JSON) and its look in `weather` (Dart). That is the
  split of every renderer today, and `looks` may not use `weather`. The word joins them; a test in `stage` walks both
  tables in both directions, so neither side can have a pair the other lacks.
- **E3 (medium): `weather` nears its mark.** Accepted for this step with the limits under "Sizes". Raising the mark is
  not proposed: the cut is known and part 2 is the better place for it.
- **E4 (low): `stage_effect_player.dart` grows with every effect.** Folded in: `material_plays.dart`.
- **E5 (low): the script names two more bursts** (`burst`, `once`), as it names the others (effect-looks, P2). The
  existing test keeps both alike.
- **E6 (low): `play` with plain values** is a seam for work that is only researched. Accepted: it is the narrower
  interface anyway, since the recipes need nothing of a step.
- No new module, part, dependency or cycle; the level-2 diagram of `theater` stays as it is.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Ids | `<form>:<material>`; existing ids stay and the pair is their alias | See "One mechanism"; renaming would touch stored stories for nothing | ADR-0030 |
| 2. The word for "stays" | `lasting` | "steady" already means a time or darkness in ADR-0030; "stay" reads like an order | – |
| 3. Hearts, sparkle and confetti as they are | `magic:hearts` and `magic:sparkle` are "once"; `magic:confetti` is the burst of paper | The owner approved both looks; making `magic:hearts` last would leave hearts on in every stored story | owner, "The pictures look good." |
| 4. Stars | Light when they stay, burst and trail; paper stars for the impact | The approved star is light; a bump on the head is a comic sign and needs a shape | proposal |
| 5. An impact without a material | Paper scraps | Unchanged | owner 2027-01-01 |
| 6. Dust's numbers | As in "The dust beside the smoke" | The owner's words; the test holds the difference, not each number | owner 2027-01-01 |
| 7. Snow and leaves beside the weather's | `weather:snow` and `weather:leaves` stay the weather over the stage; the forms play at who or a place | One is weather, the other something that happens | – |
| 8. The pictures | The owner sees them before the merge, outside the repository; after his yes the sheets go on an evaluation page | As he saw the last ones | coordinator |
| 9. The fifth form's word | `once` / „einmal" | It names exactly the difference to `lasting`: the same movement, one time. "Spawn" (the owner's word, "or whatever") says that something comes into being, not that it goes again, and isn't a German word families know; "puff" is already what smoke and dust are made of; "waft" doesn't fit water or fire | owner 2027-01-01 (the form); this plan (the word) |
| 10. Story style, formats | No story, stage set or scan format change, no look format version | Open ids, optional keys | CLAUDE.md |

## Tasks
Short paths are below `lib/features/theater/`. Each task ends with its check green, a line in "Execution notes" and a
commit; adjacent tests may be edited in every task.

### T1 — The two lists
- Behavior: "One mechanism": the arrays, the three categories with their bare definitions, the crossing, the renderer name
  `material`, the keys, `burst` and `once` in the script.
- Paths: `assets/theater/looks/effects.json`, `looks/domain/{effect_materials (new),effect_definitions,look_catalog,look_source}.dart`,
  `looks/data/look_codec.dart`, `looks/data/schema/looks.v2.schema.json`, `looks/looks.dart`,
  `stage/presentation/{effect_plays,stage_effect_player}.dart`,
  `lib/features/stories/script/domain/{effect_id,timeline_step,script_limits}.dart`.
- Before the first edit, save what today's words resolve to: every alias and id of the vocabulary, every effect id in
  `test/` fixtures and the sample stories, and the writer's menu text.
- Check: `flutter test test/features/theater/looks test/features/stories/script test/features/stories/writing`, with new
  tests: 60 pairs resolve in both orders and from one phrase a language; the saved words resolve as before; the menu and
  the writer's instructions are unchanged byte for byte; no alias names two ids; a burst here is a burst in the script.
- Stop if: the resolver in `stories/script` has to change, or a stored effect would resolve to something else.

### T2 — The mechanism, nothing looks different
- Depends on T1. Behavior: `material_looks.dart`, `MaterialField`, `Trail` on the table, `LitPaper.emitter`,
  `LightingSteps.fieldLight`, `material_plays.dart` with its plain values; only the 17 existing cells, with today's numbers and the same order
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
    simulated run at most a third of smoke's when it stays or comes once and half in the other forms, and never more than 45 units above
    the ground (normal size); puffs start at least 1.2 widths apart; the drawn colour of
    body and edge lies at least 25 (CIE76) from smoke's, its hue between 25° and 50° with a saturation of at least 0.35,
    and by day at least 30 from the paper `#FBF7EA`;
  - **sparks by day**: the drawn casing lies at least 40 (CIE76) from that paper over the first 70 % of a spark's life.
- Stop if: dust can't keep its hue at night without glowing (show a picture of both).

### T4 — The new cells of fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves
- Depends on T2, T3. Behavior: their 28 new cells by the looks table, with light, and `window`.
- Check: `flutter test test/features/theater`, with: every pair plays particles and is gone after its end or stop; who
  walks and the field follows; who leaves and it ends; "once" starts
  its pieces within its window, moves them the way the staying cell does (up, down), lets none vanish before its life is
  over, ends by itself within 3.5 s and never has more pieces than the staying cell; a burst spreads to all sides, an
  impact stays inside its cone (and without a direction goes up and to both sides); a cell played through
  `material_plays.dart` with who, direction, strength and size alone, without a step, looks the same as by its step; caps with three lasting cells at once; still pieces under reduced
  motion; a burst's light within the little ones' limit of 0.6; a place outside the picture crashes nothing.

### T5 — Water, snow, bubbles
- Depends on T2. Behavior: the kinds `drop`, `bubble`, `clump`, their sprites in the free cells, 15 cells.
- Check: as T4, plus: a drop leaves its ring on the ground line of who or the place; a bubble pops inside the picture;
  every cell of today in the atlas is pixel for pixel the same; by day each of the three lies at least 25 (CIE76) from
  the paper.

### T6 — Goldens, device test, labs, speed
- Depends on T4, T5.
- Goldens: `test/features/theater/stage/effect_looks_golden_test.dart` gets three boards, each by day and at night at the
  three levels (18 files): staying, trailing and "once" paper and light; bursts and impacts of paper and light; water, snow,
  bubbles and dust beside smoke. They are written on Linux by `goldens.yml` after the first push, looked at, committed.
  Expected to change: the 6 files of the board `bursts` (dust). Any other changed golden is a mistake.
- Device test: `integration_test/effect_forms_test.dart` (new): a show in which every material plays at least once and
  every form with several, to its end, with four screenshots. Run on a local Android phone and tablet emulator with
  `lights_weather_test.dart` and `effects_round_2_test.dart`; CI runs both because `integration_test/` changes.
- Labs: the effect ids lab shows the crossed ids by itself (check it). `tool/story_player/lights_bench.dart` gets eleven
  scenes: two or three materials each for staying (3), bursts again and again (2), impacts again and again (2), trails
  (2), "once" again and again with five materials at a time (1), and a cap case: a fire, sparkles and bubbles that stay, a trail of stars, rain. Every new cell is in one of them.
- Speed: "Measure all" twice on the Android tablet emulator, profile build, one boot, nothing else running; the mean of
  both into `docs/evaluations/effects.md`.
- Check: `flutter test test/tool`; the numbers against 120 frames in 4 s.
- Stop if: a case stays under 120 after its counts were cut once by a third (report numbers and options).

### T7 — The pictures, and the owner's look
- Depends on T6. The rig (`test/eval/looks/crayon_comparison_test.dart`) gets a kind per pair and writes, on the demo
  meadow with the made-up drawings only:
  - one sheet per material: five forms, each by day and at night, six moments in a row;
  - **dust beside smoke**: the same scene, the same moments, dust on the left and smoke on the right, for the five forms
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
  rows of `magic:hearts`, `magic:sparkle` and `magic:confetti`; the "Wanted" rows this fills. `docs/modules/theater.md`: `weather`,
  `looks`, `stage` and the sizes. ADR-0030: amendment "Materials and forms" (two lists crossed, form first, a pair as
  alias of an existing id). ADR-0036: one sentence, the soft lights. `docs/plans/m5-effect-pieces-props-2-…` and `-4-…`:
  their notes brought to what was built. `TASKS.md`, `docs/evaluations/index.md`, `docs/log.md`.
- Check: the docs validator (`.claude/skills/validate/scripts/okf_validate.py docs`).

### T9 — Delivery
- The local gates of `CLAUDE.md`, "Build & test"; `flutter analyze` and `flutter test` in `webplayer/webstage` (it plays
  the same stage and has no CI); `/code-review` at medium effort with confirmed findings fixed. Push, PR titled
  `feat(theater): every effect material stays, comes once, bursts, hits and trails`, its body with `pr-summary` and the emulator
  results. CI green, the owner's yes (T7), merge commit, branch and worktree removed.

## Verification
| Acceptance | Check |
| --- | --- |
| 60 pairs by id and by word; nothing old resolves differently; the writer's request unchanged | T1 |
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
  - forms: `lasting` goes on until it is ended; `once` is one soft lot that comes and goes; `burst` blows outward once; `impact` is a hit, with a direction; `trail`
    is left behind by who moves;
  - materials: fire, smoke, sparks, dust, hearts, stars, sparkles, paper, leaves, water, snow, bubbles.
  - The menu is full: 1,464 of 1,470 characters, and that plan allows 150 more. One line with both lists takes about 330
    (30 of them for `once`); 60 ids would take about 830. It has to free about 170 (the `magic` line can lose its hearts, confetti,
    stars and sparkles) or ask for a larger cap.
  - `once` and `burst` are the closest pair. If the check shows that the models mix them up, a clearer hint comes first,
    and then `once` can leave the menu (its ids and words keep resolving).
  - When `burst` and `once` are offered they are category words, and the resolver takes the first one in a phrase: "a burst
    of rain" would name the burst, not the rain, and "once" is an everyday word. Test such phrases before offering them.

## What M6 needs to know (research only)
The owner's idea that a figure's own actions set off small effects (a landing, running) is a question for the figure parts
spike and the animation research (`TASKS.md`, M6; `FIRST_DRAFT.md`, "Actions that set off effects"). It builds on this
plan's materials and forms and on the seam under "The stage".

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
- 2027-01-02: started on `08f94ad9` (the finished PR #321, `336182bc`, merged into this branch; no rebase, the
  coordinator moves the branch). `weather` has 5,488 lines there.
- T1 done: `forms` and `materials` in `effects.json`, `crossMaterials`, the renderer `material`, keys, `EffectIds.burst`
  and `once`. Recorded first: 836 words of the stage and 710 of the writer with what they name, and the writer's menu
  (`test/fixtures/looks/effect_words.json`); all the same afterwards. Decisions:
  - a pair's words at a written definition are the stage's only (`pairAliases`), so the writer's mapper knows nothing new;
  - „rauchwölkchen" and "puff of smoke" stay with `impact:smoke`; `once:smoke` is "wisp of smoke" / „rauchfaden";
    "flurry" / „schneegestöber" stay with `weather:snow`;
  - "a few stars" stays the night sky's few stars (`light:star`), so stars have no "a few" either;
  - the bare word "burst" named `fire:burst` before and still does; the definition `burst` plays for an unknown
    material (`burst:goo`);
  - `dust`'s shorter step comes with its new look (T3), so T2 can compare frames.
  - An id written without its category whose word is now a material as well (`hearts:slow`, `snow:heavy`) no longer
    finds one owner on the stage. No story holds one: the mapper stores whole ids, and its words are unchanged.
- T2 done: `material_looks.dart` (the table), `MaterialField`, `Trail` on the table, `LitPaper.emitter`,
  `LightingSteps.fieldLight`, `MaterialPlays`. The rig before and after: 3,456 frames of 48 clips, all byte for byte the
  same. Decisions: `play` takes a list of colours instead of one (the tints `changing` and `colourful` are several) and
  an optional `key` and `seconds`; fire's extras (sparks, smoke, whom a breath flies to) have their own `fire(...)`; an
  unknown material plays nothing and is kept in `StageEffectPlayer.unknownMaterials`.
- T3 done: dust by the table's numbers and its test against smoke (day, night, moon), sparks with a casing by day.
  Decisions after looking at the frames: a puff of dust is drawn twice (`PuffLook.dense`), because one layer of so small
  a puff took the ground's colour; a spark by day is a streak with a round head, casing and core each, because two cut
  streaks looked like paper scraps; a puff that finds no room at 1.2 widths doesn't start; dust's upward speed is a share
  (`lift`), so it stays low. `dust`'s step is 1.0 s now.
- T4 and T5 done, together (they share the engine's changes): all 60 pairs play, by id and through `MaterialPlays.play`
  without a step; tests `material_looks_test.dart` (fields) and `effect_forms_stage_test.dart` (the stage). Decisions:
  - the recipes live in `material_recipes.dart`, a row per cell; the kinds' drawing in `material_pieces.dart`;
  - water on who drips, at a place it is a fountain; snow's hits and trail have a little powder; a hit with stars throws
    paper stars with a few sparkles; fire's hit ends in a wisp of dark smoke;
  - dust, water, snow and leaves trail from the feet, the light materials from the figure's back;
  - `once:sparkles` stays `magic:sparkle` as it was: added light, nearly invisible by day on light paper. Open for the owner.
  - **Size:** `weather` had 7,143 lines after the cells, past the plan's stop at 6,800 and the mark of 7,000. The recipes
    became one table (6,926 lines; no look changed beyond a sway's or turn's rhythm); nothing more is added there. The
    named next cut stays the engine (`LitParticles`, `LitPaper`, the atlases), before plan B's part 2.
  - The atlas' 19 older cells were compared with the previous commit's: no pixel differs.
- T6, the host part: three golden boards (`forms-soft`, `forms-hits`, `forms-pieces`; 18 files for `goldens.yml`), the
  device test `effect_forms_test.dart`, eleven bench cases in two shows (`forms1`, `forms2`: a script holds six
  scenes), both in "Measure all" at each level.
- `/code-review` at medium on the branch against feat/effect-looks: six findings, all confirmed and fixed with tests.
  Fire that ends by itself no longer takes the light of the flames at the same place (a light key of its own); `size`
  reaches a trail (`Trail.sizeFactor`); a tint colours drops, rings, bubbles and clumps; a magic sparkle's light takes the
  step's colour; the script knows how long a pair takes in both orders of its words (`hearts:burst`, `sparks:lasting`);
  the stage's readout counts the sparks inside a material. `weather` has 6,949 lines. `test/features/theater`,
  `test/features/stories`, `test/architecture` and `test/tool`: 2,934 passed, 43 skipped.
- Sheets for the owner ready (twelve materials, dust beside smoke, dust and sparks before and after: "before" rendered
  again from `main` with the same crop, which now shows the ground). Waiting for the owner's look.
- Open: T6's device runs (phone and tablet) and "Measure all", T9's full gates, T7's evaluation page after the owner's yes.
- After the first sheets (coordinator, 2027-01-02; the owner's words on the dust stay binding): **dust** looked orange and
  was nearly lost on grass and by the fox's legs, and its burst was gone at 0.5 s. Now sandier, over a darker soft rim
  (`PuffLook.rim`), a little larger, at full strength for the first half of its life; a burst and an impact are seen for
  about 0.9 s, smoke's for longer. "The dust beside the smoke" has the new numbers; the tests follow them (thrown dust ends
  by 0.85 of smoke's longest life instead of half of it, rises at most 60 units instead of 45, still under half or a third
  of the smoke's) and check the rim on paper, grass and fox. **`magic:sparkle`** has the coloured look of the other
  sparkles by day; its night frames are the same pixel for pixel. This goes for every magic sparkle, a figure's change
  (transform) included. `weather`: 6,970 lines. Sheets rendered again, the first ones kept as `*-v1.png`.
- **The owner's look at all twelve materials (2027-01-02, verbatim):** "new effects: The sparks are too orange by day.
  The fire trail should leave a trail on the floor that stays burning a bit. Dust should also come up from the floor and
  linger a bit near the floor maybe. Though the dust looks ok on the pics for now. The snow is not great, dont use this
  grey smoke cloud use white snow maybe a few more particles and i little sparkle if possible. The rest looks ok for
  now". So sparks by day, the fire trail, a little of the dust, and the snow change; the other eight materials and fire's
  other forms stay. The device part waits until the looks are final.
- The named cut first, by the coordinator's order and as its own commit: the engine is the part `particles` (rules file,
  diagram, page, `CLAUDE.md`, ADR-0023's amendment, the entries' guard). `weather` 4,069 lines (6,970 before), `particles`
  2,956, no mark for it (the owner's decision). Behaviour unchanged: the rig's dust frames are the same pixel for pixel
  before and after; theater and architecture tests pass.
- The looks after the owner's words (sheets `sparks`, `fire`, `dust`, `snow` and `old-new-round-2`; the earlier ones kept
  as `*-v2.png`). `weather` 4,213 lines, `particles` 3,047. Decisions:
  - **Sparks by day:** yellow to gold, a nearly white core, a thin golden rim (`sparkCasing` `#D29A00` instead of a dark
    orange); orange only in the last fifth. The night frames are the same pixel for pixel.
  - **Fire trail:** a flame every 24 units of the way stands on the ground at the feet for 1.5 to 2 s, shrinks and ends in a
    few embers; `Trail.burnOut` lets them burn out after the trail's stop or the role's leaving, their light (at most
    0.7 of a flying trail's) with them; a scene's end cuts them off. Who flies: more than 60 units above its foot line,
    or its feet above 0.6 of the picture's height (the writer is told the ground is at 0.7 to 0.95): flames in the air as
    before. At lean and minimal the flames stand farther apart. Fire's other forms are the same pixel for pixel.
  - **Dust:** starts on the ground line; a third of the clouds is slow, lives 1.24 times as long and lingers low. The
    others live a little shorter, so the whole stays as short as before in `burst` and `impact`; "The dust beside the
    smoke" has the new numbers.
  - **Snow:** the powder puffs are gone; one recipe (`MaterialRecipes.snow`) of many fine grains and a few clumps, which
    come down and lie on the ground for up to 0.7 s; flakes melt instead of fading (see-through snow looks grey); glints
    at the full level only. Pieces: 112, 100, 64, 64 and 32 (burst, impact, trail, stays, once), more than the plan's 60 a
    cell, as the owner asked; the caps of 150 and 300 hold. `weather:snow` is unchanged.
  - The writer's hint of `trail:fire` ("a rocket") is the writer's words and stays until the batch's last plan.
- Checks: `flutter test test/features/theater test/features/stories/script test/architecture test/tool` 1,540 passed, 43
  skipped; analyze, format, boundaries, SPDX and the docs validator clean. The goldens of CI to write anew: the 18 `forms-*`, and `effect-bursts-*`
  and now `effect-fire-*` (six each; the fox walks there with a trail of fire). Handed back with the sheets; the device
  part (phone and tablet tests, "Measure all" twice) has not run yet and waits for the looks to be final.
- `CLAUDE.md` is as on `main` again (the coordinator's order): its two places on the theater's parts change outside this
  branch, with the text from the hand-back.
- `/code-review` (medium) on the cut and the looks, `7d7882e5..4a8ffec6`: four findings, each confirmed by a test that
  failed, all fixed. (1) A second trail of sparks, stars or sparkles on the same role lost its light when the first had
  faded: every trail's light now has a key of its own. (2) A flake that was melting grew to its full size as it landed:
  it melts on. (3) A dust burst at a point in the air came up at the ground line far below: it starts at its point.
  (4) Snow hitting a point in the air, or left behind who flies, lay in mid-air: it falls on.
  The sheets stay as they are: after the fixes a few snow frames and the phase of the sparks trail's flickering light at
  night differ, the impression is the same; the dust, the fire trail and the sparks trail by day are the same pixel for pixel.
- Full local gates after the fixes: `flutter test` in three parts 6,854 passed, 682 skipped (goldens are compared on
  Linux only, opt-in evaluations); `webplayer/webstage` analyze clean and 25 passed; format, analyze, generated code,
  the key service's client, boundaries, SPDX, licences, website, store and release texts and every script's self-test
  clean. The key service's own checks were not run (nothing under `services/` changed). Open: the device part.
- Merged `main` (`f077b8e6`, the part `translation`) into the branch; only `docs/log.md` conflicted, both entries kept.
- T6, the device part (2027-01-02, own Android 14 emulators, one at a time, both deleted afterwards): `effect_forms_test`,
  `effects_round_2_test` and `lights_weather_test` pass on the phone and on the tablet. `effect_forms_test` failed once on
  the phone: its script left a trail running, which by design lasts until a step or the next scene ends it. The script ends
  it now; the app is unchanged.
- "Measure all" on the tablet emulator, in one boot: main, branch, branch, main. The lowest mean of a new case is 227.5
  frames in 4 s, the limit is 120; snow 236.5 to 244.5. The 130 older cases are level with `main` on average. So no number
  of pieces was lowered and no new sheet was needed. Numbers, the Mac's load and one lab to watch (`lights (minimal)`):
  [effects](../evaluations/effects.md), "The effect forms on the Android tablet emulator".
- Night with the real shader: a hit of fire, snow or sparks adds no white to the picture; three trails at once with a
  glowing figure beside a lamp bleach up to 3.2 % of it. That is the known adding-up of lights in the stage's shader, whose soft limit is
  the owner's decision and not in this plan's scope. Nothing was changed for it.
- T7: the page [effect-forms](../evaluations/effect-forms.md) with sixteen pictures, entries in the index and the log.
- Checks after the merge of `main`: `flutter test` for theater, architecture, stories, tool and app 3,411 passed, 43
  skipped; analyze, format, boundaries, SPDX and the docs validator clean. The other tests ran before that merge.
- **Open:** the owner's yes on the pictures, then the merge; the goldens of CI (18 new `effect-forms-*`, six `effect-bursts-*`
  and six `effect-fire-*` to write anew on Linux); "Measure all" on the owner's tablet after the merge.
- The owner's yes on the pictures of round 2 (2027-01-02, verbatim): "effects: they look good". Merged with `main` and plan app-size (PR #338, conflicts in `docs/log.md`
  and `docs/plans/index.md`, both sides kept). Remote intent: push, CI, merge of PR #339 after #338. "Measure all" on the owner's tablet stays open.
- Done: merged as PR #339 (`12a2f7a2`), 2027-01-02; "Measure all" on the owner's tablet stays open in `TASKS.md`. Not to be resumed.
