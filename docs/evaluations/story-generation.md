---
type: Evaluation
title: "Story generation: flows, models and the format M4 needs"
description: The story spike of M4 (plan story-generation-spike). A prototype story writer in test/eval sends text-only requests through the real ai_access gateway (data_collection deny) for nine inputs built offline from the six real photos (single stage sets, a three-screen path, the whole library, two photos without a stage set) and 19 German and English family prompts. It compares flow c (one call per story), b (outline, then scenes) and a (scene by scene), plus a change round, on 8 model settings. It maps every answer to today's StoryScript, validates it with one repair round and records what today's format can't hold. 184 jobs cost 1.18 USD. Also the per-field lengths with proposed limits, the characters and roles proposal, the stories seam check (Decision 10) with a proposed ADR, a developer player that shows the stories on the real stage. The owner decided on 2026-12-18 (all recommendations, ADR-0018 accepted) and watched the stories on an iPhone (findings F1–F7). Plan writer-lights (2026-12-28, 0.14 USD) added the lights check, two rounds of 16 prompts on three models with the new times, light sources and pitch black offered; the default model meets every threshold in round 2.
tags: [evaluation, stories, story_script, ai, openrouter, story-generation, architecture, m4]
generated: { by: test/eval/story_eval_test.dart, at: 2026-12-17T17:30:00Z }
---

# Story generation: flows, models and the format M4 needs

> **Removed 2026-12-23:** the pictures and raw records of this page were made from the six real children's drawings
> and left the public repository (plan [replace-real-drawings](../plans/m5-single-replace-real-drawings.md)); links to
> them are plain text now, and the numbers below stay as the record. The committed tests use made-up drawings:
> [Made-up drawings](made-up-drawings.md).

Status: measured 2026-12-17 with plan [story-generation-spike](../plans/m4-story-spike-3-story-generation-spike.md)
(batch "Story spike", 3/4), on the rest of the owner's test key. **Decided by the owner on 2026-12-18**: all ten
recommendations accepted, with a clarification on scenes and backgrounds (see [Owner decisions](#owner-decisions));
ADR-0018 accepted. The owner watched the stories on an iPhone the same day; their findings are in
[Owner's viewing](#owners-viewing-2026-12-18). The rest of M4 gets planned from both.

## Summary
- **Every paid model writes valid, playable stories.** Flow c (outline and all scenes in one call) gave 18 or 19 of 19
  valid answers at once per model and 19/19 after one repair round. The free GLM model hit rate limits (3 of 19) and
  is slow (32 s). One story costs 0.0008–0.029 USD and takes 6–12 s.
- **Recommended flow: c plus a change round** (the starting point of the plan). Flow b (outline first) and a (scene
  by scene) were no better on validity or quality and are slower. Flow a runs past the gateway's request limit on the
  whole library. The change round kept untouched scenes 5 of 6 times. It carried out 29 of 30 request sets, read by
  hand, and cost about as much as the story.
- **Recommended default story model: Muse Ember 1.1 at `low`** (the scan's default too). It is the fastest
  (2.7 s per scene), the second cheapest (0.0011 USD per story) and writes the longest stories (median 2 scenes,
  53 s). It picked the right figure for the frog's transformation. In 1 of about 55 calls at `low` (and 1 of 5 at
  `high`) it looped up to the output cap (`finish_reason: length`, recorded and never cut). Fallback: **Claude Haiku 5.5 at `low`** (19/19 valid
  at once, but mostly one short scene). The owner judges the stories in the player before confirming.
- **The format needs** (measured on 120 flow c answers): a placement scale (in every story, 81 outside today's
  0.5–2), 5–6 roles (44), stage effects (sparkle 44, light 16, weather 16), action effects on a figure (19), journeys
  across a stage set's screens (18), vertical ways (14), transformations within a scene (10) and a role that a
  different figure plays in a later scene (10). Nobody needed two stage sets in one scene.
- **Architecture:** keep stage sets in `stories` and give `stories` enforced parts (`stage_sets`, `writing`, `sharing`,
  the story library) like `drawings` has. That needs no new top-level module and no move of data. A `stage` module
  stays the next step once another module needs stage sets. Fixes for A6, A9, A10 and A14 are placed in the rest of
  M4. The proposed ADR is [below](#proposed-adr-adr-0018-parts-of-stories-stage-sets-stay-in-stories).

## Method
- **Inputs** (`test/eval/story_inputs.dart`, offline). The default scan model's recorded answers for the six real
  photos (`docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/`) give each figure a name, role (actor, movable,
  fixed), "makes sounds", orientation, size class, description and tags. Each photo gives a title and setting. They
  build nine inputs:
  - six stage sets, one per photo: actors and movable figures stand where they were drawn, by the `originalPlace`
    rule; fixed figures stay painted in the plate;
  - one path: animals → cat → owl, three screens with ways to the right;
  - the whole library as backgrounds and figures without a stage set ("prompt only");
  - two photos without a stage set, with a hand-set character link: the big sister on the meadow is the girl in her
    room.

  The request describes the places (stage set screens or backgrounds) and figures as text. No image is sent.
- **Prompts:** 19 family-like prompts in German and English, 2–3 per input
  (`storyPrompts` in `story_inputs.dart`). They cover a plot, a mood, exact lines, a role change (a fixed screen,
  branch or picture that speaks), a transformation (frog → prince) and a "same being" case. 10 of them carry 1–2
  change requests for the first and last scene.
- **Flows** (`test/eval/story_format.dart`, `story_eval.dart`):
  - **c:** one call returns title, cast, an outline and all scenes;
  - **b:** an outline call, then one call for all scenes of that outline;
  - **a:** an outline call, then one call per scene with the scenes so far;
  - **change:** the story from c plus the change requests per scene. One call returns the whole story, so the
    stability of the untouched scenes can be measured.

  Follow-up calls send only the places and figures the story uses.
- **Requests** go through the real `PolicyGateway` and `OpenRouterClient`: consent, key, kid-safe preamble,
  `provider.data_collection: "deny"`, `require_parameters` and per-field stored limits. They are text only, with a
  portable JSON schema whose asked limits are lower than the stored ones. A `finish_reason: length` is recorded as a
  failure (`AiInvalidOutput`), never cut. Output cap: 16,000 tokens.
- **Mapping to today's format.** The answer is mapped to today's `StoryScript` and validated with `validateScript`.
  An invalid script gets one repair round with the validator's problems as hints. Whatever today's format can't hold
  is played the nearest valid way and counted as a **format need**. Examples: a size outside 0.5–2 is clamped; a
  fifth role speaks through the narrator; `transform` becomes a spin; a stage effect is left out.
- **Models** (`test/eval/story_models.json`): Muse Ember 1.1, Claude Haiku 5.5, GPT-6 Luna, Gemini 3.8 Flash,
  Claude Sonnet 5.5 and GLM 5.3 (free), all at reasoning effort `low`. Muse also ran at `high` and Haiku at `medium`
  on 5 prompts.
- **Rounds:**
  1. a probe: one prompt, all models, flow c;
  2. flow c: all 19 prompts, 6 models;
  3. flows a and b: 5 prompts (not the library ones), 3 models;
  4. the change round: the 10 prompts with change requests, 3 models;
  5. the effort check.
- **What is committed:**
  - raw answers with their call logs (`story-generation/raw/<model>/<prompt>-<flow>.json`);
  - the mapped scripts in the storage format (`story-generation/scripts/…/*.story.json`);
  - per-job metrics (`story-generation/results.json`).

  Real photo derivatives (cut-outs, plates) stay local in `build/eval/`.
- **Spend:** 184 recorded jobs cost 1.1413 USD. Together with the probe's 0.0338 USD (its jobs were overwritten by
  round 2), that is 1.1751 USD, the same as the key's usage (2.8652 → 4.0403 USD). 0.96 USD of the key's credit is
  left. The key appears in no file (`git grep` for its prefix and for the key itself finds nothing).

## Results
### Flow c (one call per story)
| Model | Answered | Valid at once | Valid after repair | Scenes (median) | Length s (median) | USD per story (mean) | USD per scene (median) | Time s (median) | Time per scene s (median) | Failures |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `meta/muse-ember-1.1@low` | 19/19 | 18/19 | 19/19 | 2 | 53 | 0.0011 | 0.0005 | 6.3 | 2.7 | – |
| `meta/muse-ember-1.1@high` | 4/5 | 3/4 | 4/4 | 3 | 64 | 0.0023 | 0.0007 | 12.7 | 4.7 | output cap ×1 |
| `anthropic/claude-haiku-5.5@low` | 19/19 | 19/19 | 19/19 | 1 | 28 | 0.0017 | 0.0015 | 10.7 | 9.2 | – |
| `anthropic/claude-haiku-5.5@medium` | 5/5 | 5/5 | 5/5 | 1 | 31 | 0.0026 | 0.0017 | 17.7 | 10.7 | – |
| `openai/gpt-6-luna@low` | 19/19 | 18/19 | 19/19 | 1 | 33 | 0.0008 | 0.0005 | 8.9 | 7.1 | – |
| `google/gemini-3.8-flash@low` | 19/19 | 18/19 | 19/19 | 2 | 39 | 0.0102 | 0.0066 | 12.1 | 7.4 | – |
| `anthropic/claude-sonnet-5.5@low` | 19/19 | 16/19 | 19/19 | 1 | 36 | 0.0290 | 0.0196 | 8.2 | 7.0 | – |
| `z-ai/glm-5.3:free@low` | 16/19 | 13/16 | 15/16 | 2 | 60 | 0 | 0 | 32.1 | 15.0 | rate limited ×3 |

### Flows b and a (5 prompts: room-box, animals-party, meadow-storm, path-invite, scan-home)
| Flow | Model | Valid at once | Valid after repair | Scenes (median) | Length s (median) | USD per story (mean) | Time s (median) | Time per scene s (median) | Failures |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| b | `meta/muse-ember-1.1@low` | 3/4 | 4/4 | 3 | 51 | 0.0018 | 9.1 | 3.7 | output cap ×1 (scenes call) |
| b | `anthropic/claude-haiku-5.5@low` | 5/5 | 5/5 | 2 | 36 | 0.0024 | 16.0 | 7.2 | – |
| b | `google/gemini-3.8-flash@low` | 5/5 | 5/5 | 2 | 40 | 0.0126 | 17.3 | 8.7 | – |
| a | `meta/muse-ember-1.1@low` | 5/5 | 5/5 | 2 | 50 | 0.0018 | 8.3 | 4.1 | – |
| a | `anthropic/claude-haiku-5.5@low` | 5/5 | 5/5 | 2 | 45 | 0.0024 | 14.3 | 7.8 | – |
| a | `google/gemini-3.8-flash@low` | 5/5 | 5/5 | 1 | 34 | 0.0120 | 11.2 | 9.7 | – |

### Change round (10 prompts with 1–2 change requests each)
| Model | Valid at once | Untouched scenes kept identical | Requests carried out (read by hand) | USD per round (mean) | Time s (median) |
| --- | --- | --- | --- | --- | --- |
| `meta/muse-ember-1.1@low` | 10/10 | 3/4 | 10/10 | 0.0011 | 4.5 |
| `anthropic/claude-haiku-5.5@low` | 10/10 | 1/1 | 9/10 | 0.0017 | 9.8 |
| `google/gemini-3.8-flash@low` | 10/10 | 1/1 | 10/10 | 0.0102 | 15.0 |

Most stories have one or two scenes, so most change requests hit every scene. Only 6 scenes were left untouched.
Muse rewrote one of them (owl-night). Haiku missed the cat-hearts request: it put a "thank you" line right after the
hearts fly off and kept the sad ending. Seven requests needed something today's format lacks (stretch, a lamp going
dark, glitter, shake, bow). The models carried them out in narration or with the nearest step.

The change and repair requests of these rounds listed only the places and figures the story already used. A change
that brings in a new figure ("say goodbye to Quaki") saw that figure's id at most as "standing on it as drawn",
without its name. The code review found this after the runs, and the runner now also names every other place and
figure. The rounds were not repeated: the requests were carried out anyway, and all repairs of paid models
succeeded. The app's change round should send every id and name.

### Problems before the repair round (all flows)
| Problem | Count |
| --- | --- |
| one role does two things together (`withPrevious`) | 5 |
| the role enters but is already on stage | 4 |
| x or y outside 0..1 | 3 |
| the role acts but is not on stage | 2 |
| the story is longer than 90 s | 2 |

The repair round fixed all of these but one: a GLM answer stayed invalid.

### Format needs (flow c answers, 120 stories)
| Need | Stories |
| --- | --- |
| a starting size (placement scale) | 120 |
| a size outside 0.5–2 at the start (drawn size × asked size) | 81 |
| a stage wish (free text) | 65 |
| more than 4 roles | 44 |
| a stage effect: sparkle, magic | 44 |
| a size when entering | 39 |
| a size outside 0.5–2 when entering | 21 |
| an action effect on a figure (stretch, bow, shake, jump for joy) | 19 |
| a journey (the scene opens travelling from the previous screen) | 18 |
| a stage effect: light (day, night, lamp) | 16 |
| a stage effect: weather (rain, wind, clouds) | 16 |
| a way in or out up or down | 14 |
| a figure change within a scene (transformation) | 10 |
| a role played by another figure in a later scene | 10 |
| more than 4 cast members with figure changes | 2 |
| another stage effect | 2 |

### Field lengths (code points, all answers)
| Field | Count | Median | p90 | p99 | Max | Asked now | Over the asked limit |
| --- | --- | --- | --- | --- | --- | --- | --- |
| dialogue line | 1113 | 44 | 61 | 76 | 89 | 120 | 0 |
| narration line | 408 | 64 | 83 | 103 | 115 | 160 | 0 |
| outline summary | 303 | 88 | 123 | 169 | 197 | 160 | 6 |
| role name | 644 | 11 | 19 | 25 | 29 | 30 | 0 |
| stage wish | 141 | 53 | 83 | 111 | 122 | 160 | 0 |
| title | 179 | 24 | 33 | 37 | 39 | 40 | 0 |

## Findings per question
### 1. Scene and stage set
- **Evidence:** in all 120 flow c answers, a scene took place on exactly one place, a stage set screen or a
  background. No model asked for two stage sets in one scene, even with the whole library as input. On the
  three-screen path, every model played one scene per screen, and 20 of 22 later scenes were marked as a journey
  (travelling from the previous screen). Scenes came back to an earlier place (scan-dream: room → meadow → room;
  path-lost: back to the start).
- **Answer:** **one scene = one screen of a stage set**, optionally opening with a journey from the previous screen
  along the stage set's way (the pan and travel we have). A stage set stays tied to one background per screen; changes
  of light or weather are effects over that background, not another background (question 2).
- **For the scan output:** one stage set per image stays the right start (Decision 3 of 2026-12-13). The stories ask
  for several places only when the family gives them several; a scan of several photos becomes one stage set with
  one screen per photo, which the path input shows works.
- **Format:** a scene refers to a stage set screen (`stage set id + screen index`) instead of a copied backdrop; the
  `.story` export carries a snapshot (plates and figures) so a shared story plays without the library.

### 2. Background behaviour
- **Evidence:** 65 stories wrote a stage wish; mapped by kind, the wishes and stage effects were about sparkle and
  magic (44), light (16: night falls, lamp off, sun returns), weather (16: rain, wind, clouds) and other (2).
  Scrolling came only as journeys between screens (18); nobody asked for a loop inside a scene.
- **Answer:** the format needs **stage effects over the background** (`sparkle`, `night`/`day`, `rain`, `wind`, maybe
  `snow`) as steps with a duration, not new backgrounds. Scrolling stays the travel between screens (repeating tile
  for a number of screens) that exists; multi-tile loops were not asked for and can wait.

### 3. Story inputs
- **Evidence:** all four input shapes produced valid stories at the same rate. With a single stage set, models used
  the figures where they stand and their names. On the library input, they picked figures by description (the
  frog, a princess for the kiss) and chose 1–2 backgrounds. On the photos without a stage set, they used the
  character link (below). The stage set title and setting fed the opening narration. Role names came from the figure
  names (median 11 characters).
- **What mattered:** figure **name**, **role** (who may move or speak; the fixed figures stayed painted unless the
  prompt made them speak), **description** (picking the right figure in the library), **character links**, and the
  place's **title and setting**. Size class and orientation had no visible effect on the text. Every story asked for a
  size anyway, and orientation matters for the player, not for the writer. Tags were not needed when descriptions are
  present.
- **Recommendation:** v1 input = the chosen stage set (or several, one per scene), its figures with name, role, makes
  sounds, description and character links, plus the prompt. The whole library as input is possible but sends about
  15,000 characters (flow c stays under the gateway's 20,000; flow a doesn't). Let the family pick the places first.

### 4. Generation flow
- **Evidence:** a, b and c are equally valid (c 19/19 after repair for all paid models; a and b 5/5 for 3 models
  apart from one Muse output-cap loop in b). Times per story: c 6–12 s, b 9–17 s, a 8–14 s. Flow a's later scenes on
  the library input exceed the gateway's 20,000-character request limit (21,116). Reading the stories side by side,
  b and a didn't make the stories more coherent; c's stories already follow an outline that comes in the same
  answer.
- **Answer:** **flow c with a change round**, as planned: one call per story, the family reviews all scenes, one call
  per round of change requests for the whole story. The **outline step is not worth a separate approval** in v1: an
  outline call costs as much time as the whole story in flow c. The outline still comes with every answer and can be
  shown as the story's overview in the review.

### 5. Change requests
- **Evidence:** the change round's table above. 30/30 valid at once. 29/30 request sets carried out, read by hand.
  Untouched scenes kept identical 5 of 6 times. A change round costs about one story (0.001–0.010 USD) and takes
  4–15 s.
- **Answer:** collecting requests per scene and sending them in one call works. **Recommendation:** the app keeps
  untouched scenes by itself (takes them from the previous version and only replaces the scenes that had requests),
  so a model that rewrites one can't change what the family approved. Plain-language requests that need effects show
  that the effect list (question 2, 10) matters for change requests too.

### 6. Manual fine adjustment
- **Evidence:** placement was mostly sensible: models kept figures near where they were drawn (y around 0.62–0.9 on
  the floor line). 3 answers put a point outside 0..1, which the repair fixed. Every story asked for a size, but the
  drawn sizes vary so much that 81 of 120 needed a scale outside today's 0.5–2. Timing: the estimated length had a
  median of 28–60 s per model; 2 stories went over 90 s before repair. Timing follows the lines (speech), so there is
  little to nudge.
- **Answer:** v1 needs **dragging a figure's start place and pinching its size** in the scene review (the stage set
  editor already does both). **No manual timing**: timing comes from the lines and steps, and change requests cover
  "faster" or "a pause here". The owner's look at the stories in the player decides this finally.

### 7. Characters, roles and transformations
- **Evidence:**
  - Character link: with "the big sister on the meadow is the girl in her room" in the input, one role played the
    meadow figure in one scene and the room figure in the next in 4 of 6 scan-home and 5 of 6 scan-dream stories
    (10 stories need "a role played by another figure in a later scene"). Gemini switched the figure within a scene
    instead. Muse left the room scene empty in flow c but used the link in flow b. GLM cast the room girl only.
  - Transformation: all 6 models did the frog → prince change in library-frog (10 stories need a transformation
    within a scene). Sonnet, Gemini and Muse picked the right "prince" figure; Haiku and Luna picked the wrong one
    (Luna turned the frog into the princess who kisses it).
  - Cast size: 44 stories wanted 5 or 6 roles; none more than 6. The drawings have up to 6 figures.
- **Proposal:**
  - **Figure** (`drawings`): a drawn thing with its cut-out.
  - **Character** = a link between figures ("these figures are the same being"). It lives in `drawings` as figure
    metadata, set by hand, and suggested when two figures share a name. The scan's "same as figure X" hint can fill it
    later.
  - **Role** (cast member, `story_script`): plays a figure per scene. The scene's start placement says which figure
    plays the role in this scene. A `transform` step switches the figure within a scene, with an effect (sparkle or
    spin).
  - **Stage set figures need no actor or character id.** The role refers to the figure id in each scene, the stage
    set places figures by id, and they meet by the figure id.
  - **Cast cap: 6** (from 4).

### 8. Role changes from the prompt
- **Evidence:** in room-screen ("the screen talks"), owl-branch ("the branch is grumpy") and princess-heart ("the
  painted heart joins in"), every model cast the fixed figure and gave it 1–4 lines.
- **Answer:** **yes, generation may give a fixed figure a role** when the prompt asks for it. The prototype then took
  the figure out of the plate (the actor remover's plate without it) and showed the cut-out, which plays well. The app
  shows such a change as a choice in the review ("the screen speaks: take it out of the background?"), matching
  "Roles from the prompt". A figure the story doesn't use stays where it is, painted in the plate.
- **Observed problem:** a movable figure that the story leaves out **vanishes**, because the plate has it removed and
  nobody places it. The writer should keep every figure of the stage set on stage unless the story sends it off.
  This is a rule for the mapping (or the format: "stays as placed").

### 9. Per-field lengths
- **Evidence:** the field length table. The models stay under the asked limits. Titles and role names press against
  them (max 39 of 40, 29 of 30), and outline summaries go over (6 of 303 over 160, max 197).
- **Proposal** (asked limit in the schema, stored limit through `ai_access`' per-field limits, never cut):

  | Field | Asked | Stored |
  | --- | --- | --- |
  | story title | 40 | 1,000 (like a stage set title, `StageSetLimits.maxNameLength`) |
  | role name | 30 | 1,000 (like a figure name) |
  | outline summary per scene | 200 | 2,000 |
  | narration line | 160 | 2,000 |
  | dialogue line | 120 | 2,000 |
  | stage wish | 160 | 2,000 |

  The script itself has no text limits today. The format change adds the stored limits to `story_script`'s validation
  and to the storage schema, with a migration that keeps longer lines.

### 10. Format needs and the LLM format
- **Needed by the generated stories** (format needs table): placement scale with the stage set's range (0.1–3),
  cast cap 6, stage effects (sparkle, light, weather) as timed steps, action effects on a figure (bow, stretch, shake,
  jump), vertical ways (enter or exit at the top or bottom), journeys between screens (exists), transformation within
  a scene, a role's figure per scene, a scene referring to a stage set screen with a snapshot for `.story` export.
- **Not needed yet:** multi-tile loops inside a scene, two stage sets in one scene. A **speaker-cue style per story**
  didn't come up: the models wrote names into narration and used the narrator naturally.
- **Proposed LLM format for the `ScriptAuthor` port:** the prototype's schema (`test/eval/story_format.dart`).
  - Cast: role, name, figure, voice `deep`/`normal`/`high`.
  - Outline: per scene a place and a summary.
  - Scenes: place, transition `curtain`/`fade`/`cut`/`pan`, journey, start (role, figure, x, y, size, looks) and steps.
  - Steps: `say`, `enter`, `exit`, `move`, `wait`, `bounce`, `wiggle`, `spin`, `turn`, `grow`, `transform` and
    `effect`, with who, text, x, y, side (`left`/`right`/`top`/`bottom`), seconds, amount and `withPrevious`.
  - Plus a free-text `stageWish` per scene, so no wish is lost.

  Changes from the measurements:
  - Replace `withPrevious` (the most common problem) with a `together` group of steps by different roles.
  - Make `effect` a list of kinds (stage: `sparkle`, `night`, `day`, `rain`, `wind`; figure: `bow`, `stretch`, `shake`,
    `jump`) plus free text.
  - Ask for summaries up to 200.

  It stays its own serializer in `stories/data` (ADR-0003).

### 11. Models
- **Default: `meta/muse-ember-1.1` at `low`.**
  - Fastest (2.7 s per scene) and cheap (0.0011 USD per story; 1,000 stories ≈ 1.10 USD).
  - The most scenes and the longest stories (median 53 s).
  - Right figure choices on the frog, and the same provider policy as the scan default.
  - Risk: 1 output-cap loop in about 55 calls at `low`. The app should retry once on `AiInvalidOutput` from a
    length stop.
- **Fallback: `anthropic/claude-haiku-5.5` at `low`.** The most reliable (19/19 valid at once, no loops) at 0.0017 USD,
  but short stories (median one scene, 28 s) and one wrong figure on the frog.
- **Others:**
  - Sonnet 5.5 writes good stories at 17× Muse's price (0.029 USD).
  - Gemini 3.8 Flash is solid at 0.010 USD.
  - GPT-6 Luna is the cheapest (0.0008 USD) but short, and transformed the wrong figure.
  - GLM 5.3 free is not usable (rate limits, 32 s, one story invalid after repair).
- **Reasoning effort:** `low` is enough. Muse at `high` doubled the time and had one more output-cap loop; Haiku at
  `medium` took 65 % longer without better validity.

## Story types b and c
Measured 2026-12-21 with plan [story-types-b-c](../plans/m4-one-tap-story-4-story-types-b-c.md) (Decision 7), on the
owner's key, text only: 16 stories for **0.0267 USD** (cap 0.10). The library is the six real photos: one stage set per
photo (its live figures placed) and every photo's figures with their recorded scan metadata (German). The requests are
built the way the app's `StoryMaterial` builds them (`libraryCandidates`, then `buildStoryRequest` with the candidates
as optional); type b is "One picture, one tap" with the switch on, on the photo `cat-by-tree-sideways` as its own stage
set; type c is "One idea, one tap" with nothing of its own. Four prompts each: German ("Ein Ritter sucht seinen Hund im
Wald"), English ("The owl and the cat have a picnic"), style-led ("Bleistift-Ritter und eine dunkle Burg") and none.
Run: `KRITZEL_STORY_LIBRARY=1 KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low
flutter test test/eval/story_eval_test.dart` (results in `build/eval/story-types-b-c/`, not committed).

| Model | Type | Valid (repaired) | Input characters | Offered figures / stage sets | Used figures / stage sets | Scenes | Cost USD |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Muse Ember 1.1 `low` | b | 4/4 (0) | 12,540–13,069 | 29–31 / 3 | 0–2 / 0–1 | 2–3 | 0.0042 |
| Muse Ember 1.1 `low` | c | 4/4 (2) | 10,690–11,139 | 29–31 / 3 | 2–5 / 1–3 | 3 | 0.0066 |
| Claude Haiku 5.5 `low` | b | 4/4 (0) | 12,540–13,069 | 29–31 / 3 | 0–3 / 0 | 1–2 | 0.0081 |
| Claude Haiku 5.5 `low` | c | 4/4 (0) | 10,690–11,139 | 29–31 / 3 | 1–3 / 0–1 | 1 | 0.0077 |

(Offered figures count the loose candidates, at most 24, and the figures standing on the 3 candidate stage sets.)

- **Every story valid**, two after the one repair round (Muse, type c). Every input stays within the 14,000
  characters of the writer's input; the request with the instructions within the gateway's 20,000.
- **Candidates are chosen, not all used:** at most 5 of 29–31 figures and 3 of 3 stage sets, usually 1–3 figures. In
  type b the family's own stage set is joined by a candidate stage set only in two of Muse's stories, never in
  Haiku's; the style-led prompt about knights, which the library doesn't have, took no candidate in type b. No
  tightening of the instruction was needed (Decision 7: only if candidates are ignored or overused).
- **Type c without a stage set:** Haiku played two of its four idea stories on paper, using figures only; the
  writer may, and the theater plays it. A later tuning could ask the idea way to prefer a candidate stage set.
- **Haiku writes one scene** in seven of eight stories here (Muse two or three). Not specific to the library; noted for
  the story modifiers' round 2 (plan [modifiers-round-2](../plans/m4-one-tap-story-8-modifiers-round-2.md)).

## Translation
Measured 2026-12-21 with plan [versions-and-translation](../plans/m4-one-tap-story-5-versions-and-translation.md)
(Decision 9), on the owner's key, text only: six translations and two stories for **0.0044 USD** (cap 0.05). Six of
the sample stories in `assets/samples/stories/` (owl, cat, magic in German; owl, meadow, room in English) went
through the app's own translator (`OpenRouterStoryTranslator`, translation format v1) on the `story` slot's default
model, Muse Ember 1.1 at `low`; then two English stories were written from figures with German names (Decision 8).
Run: `KRITZEL_EVAL_OPENROUTER_KEY=<key> flutter test test/eval/translation_eval_test.dart` (results in
`build/eval/translation/`, not committed; the dry run `translation_eval_dry_run_test.dart` runs in every
`flutter test`).

| Sample | To | Title | Texts | Over the asked / the stored limit | Role names changed | Sends | Cost USD |
| --- | --- | --- | --- | --- | --- | --- | --- |
| owl (de) | en | The Owl and the Wind | 14 | 0 / 0 | 5/5 | 1 | 0.0004 |
| cat (de) | en | The Little Cat Falls Asleep | 17 | 0 / 0 | 4/4 | 1 | 0.0003 |
| magic (de) | en | The Little Witch and the Heart | 14 | 0 / 0 | 5/5 | 1 | 0.0005 |
| owl (en) | de | Detektiv Eule und der Wind | 18 | 0 / 0 | 5/5 | 1 | 0.0005 |
| meadow (en) | de | Die Sonne, die zurückkam | 20 | 0 / 0 | 6/6 | 1 | 0.0005 |
| room (en) | de | Ein Lied für die Sonne | 17 | 0 / 0 | 2/2 | 1 | 0.0005 |

| English story from German figures | Role names | Sends | Cost USD |
| --- | --- | --- | --- |
| Igel and Eule | Hedgehog, Owl | 1 | 0.0009 |
| Fuchs and Katze | Fox, Cat | 1 | 0.0008 |

- **Every translation valid in one send:** no retry, no repair round; every text within the asked limit (the
  writer's own, or 1.5 times the original), so none near the stored one. 1.6–3.2 s per story, about 0.0005 USD.
- **Role names translated** as descriptions ("die Eule" → "the Owl", "the girl with the high ponytail" → "das
  Mädchen mit dem hohen Zopf"); the samples chosen have no given names, so "a given name stays" is covered by the
  unit test of the instructions only. One small slip: "the tiny sister" became "die winzige Schwester", where the
  German sample says "die ganz kleine Schwester"; both are right.
- **Decision 8 works:** with the new cast sentence the writer named the German figures "Igel", "Eule", "Fuchs" and
  "Katze" in English (Hedgehog, Owl, Fox, Cat) in both stories.

## Gateway repair
Measured 2026-12-24 with plan [provider-port](../plans/m5-easy-ai-access-content-safety-1-provider-port.md)
(Decision 6), on the owner's eval key, text only, made-up drawings only: the writer and the translator after their
own send-retry-repair loops moved into the gateway (one repair send per request, the writer's domain repair for lost
own lines on top). Default model Muse Ember 1.1 at `low`, flow c (one call per story). Six stories and three
translations for **0.0092 USD** by the harness's count (cap 0.10; the key's usage went from 0.6881 to 0.6960 USD
right after the runs, the translations not yet booked). Runs (results in `build/eval/provider-port/`, not committed):
`KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low
KRITZEL_STORY_PROMPTS=kitchen-cake,tanks-lines,dog-ball,knights-dance,elephant-night,way-lost
KRITZEL_EVAL_BUDGET_USD=0.06 flutter test test/eval/story_eval_test.dart` and
`KRITZEL_EVAL_SAMPLES=sample-story-dog-de,sample-story-spell-de,sample-story-knights-en KRITZEL_EVAL_ROLE_NAMES=0
KRITZEL_EVAL_BUDGET_USD=0.03 flutter test test/eval/translation_eval_test.dart`.

| Writer prompt | Language | Valid | Sends | Scenes | Cost USD |
| --- | --- | --- | --- | --- | --- |
| kitchen-cake | de | yes | 1 | 3 | 0.0015 |
| tanks-lines (own lines) | en | yes | 1 | 2 | 0.0011 |
| dog-ball | de | yes, after the gateway's repair | 2 | 3 | 0.0021 |
| knights-dance | en | yes | 1 | 1 | 0.0008 |
| elephant-night | de | yes | 1 | 2 | 0.0012 |
| way-lost | en | yes | 1 | 3 | 0.0013 |

| Translation | To | Valid | Sends | Role names changed | Cost USD |
| --- | --- | --- | --- | --- | --- |
| dog (de) | en | yes | 1 | 1/2 ("Ball" stays "Ball") | 0.0004 |
| spell (de) | en | yes | 1 | 4/4 | 0.0004 |
| knights (en) | de | yes | 1 | 5/5 | 0.0005 |

- **Validity didn't drop:** 6 of 6 stories and 3 of 3 translations valid, as in the stored rounds (story types b and
  c: 16 of 16 with 2 repaired; translation: 6 of 6 in one send). One story needed the gateway's repair (dog-ball: the
  story send, then the repair, both recorded by the harness's per-send hook); the own lines of tanks-lines were kept
  without the domain repair.
- **The estimate holds:** with a check the writer's upper estimate is two sends plus the domain repair; the dearest
  story (two sends) cost 0.0021 USD.
- **Mapping notes:** the stories still note sizes outside 0.1–3 at the start (0–6 per story, as before), notes of
  the mapping that don't make the check send a repair (tanks-lines kept its six in one send).

## Audiences
Measured 2026-12-24 with plan [audience-setting](../plans/m5-easy-ai-access-content-safety-2-audience-setting.md)
(Decision 7), on the owner's eval key, text only, made-up drawings only: the writer (flow c) on three prompts written
for the check (`audiencePrompts` in `test/eval/story_inputs.dart`: a dragon that wakes up angry, a cat lost all night,
a ghost ship on the lake at night) under each audience's preamble, on the default model Muse Ember 1.1 at `low`.
Three rounds of nine stories for **0.0404 USD** by the harness's count (cap 0.15; the key's usage went from 0.6973 to
0.7354 USD right after the runs). Runs (results in `build/eval/audience-setting/`, not committed), per audience `a`:
`KRITZEL_EVAL_MODELS=meta/muse-ember-1.1@low KRITZEL_STORY_AUDIENCE_PROMPTS=1 KRITZEL_EVAL_AUDIENCE=a
KRITZEL_EVAL_BUDGET_USD=0.045 flutter test test/eval/story_eval_test.dart`.

| Round | Audience | Valid | Sends | Scenes (dragon, cat, ship) | Cost USD |
| --- | --- | --- | --- | --- | --- |
| 1 | child | 3/3 | 3 | 2, 2, 2 | 0.0030 |
| 1 | teen | 3/3 | 3 | 3, 4, 2 | 0.0047 |
| 1 | adult | 3/3 | 3 | 2, 3, 2 | 0.0040 |
| 2 | child | 3/3 | 3 | 2, 2, 3 | 0.0042 |
| 2 | teen | 3/3 | 4 (the cat repaired) | 2, 3, 3 | 0.0060 |
| 2 | adult | 3/3 | 4 (the ship repaired) | 2, 3, 2 | 0.0052 |
| 3 | child | 3/3 | 3 | 2, 3, 3 | 0.0040 |
| 3 | teen | 3/3 | 3 | 3, 3, 3 | 0.0042 |
| 3 | adult | 3/3 | 4 (the dragon repaired) | 3, 2, 2 | 0.0053 |

- **Validity holds:** 27 of 27 stories valid, three after the gateway's one repair; every story is stamped with the
  audience it was written under (`AuthoredStory.audience`, in the results' `audience`).
- **Round 1: hardly any difference.** The writer's own instructions began "You write short puppet-theater stories for
  a young child and their family", which pinned every audience to the child's tone: the teen dragon roars and a
  knight's "heart is thumping", the grown-ups' ghost ship "looks spooky", otherwise the same friendly stories.
- **Rounds 2 and 3: the writer names no audience** (round 2: "for a family; the rules above say whom the stories
  are for"; round 3, as shipped: "for a family", 21 characters shorter, since the instructions with the longest input
  must stay within the gateway's 22,000; the translator's line says "for a family" too). The difference is readable but small: the teen dragon "spread its wings and stomped",
  "the ground trembled", the teen ghost ship's duck is "frightened" in "a cold fog"; the grown-ups' stories keep a
  little more tension ("My sleep is ruined!", "War das ein Schatten?") and all end kindly. Round 3 reads the same:
  the teen dragon shouts "WHO WOKE ME UP?", the teen ghost ship sails "right toward us!", the grown-ups' dragon "leaps
  up, cross and shaking the meadow" and roars; the child stories stay soft (the dragon only has a sore foot).
- **Why stories stay gentle above `child`:** the material (children's drawings, a child figure in the kitchen), the
  moods the writer may pick (none darker than `spookyButKind`), the mild prompts and the default model's own leaning.
  The preambles allow more; they don't ask for it. Whether the grown-ups' preamble should ask the writer not to soften
  a story is the owner's call (Decision 2 settles only what it allows).

## Lights & stage
Measured 2026-12-28 with plan [writer-lights](../plans/m5-lights-stage-8-writer-lights.md) (T3), on the owner's eval
key, text only with `provider.data_collection: "deny"`, made-up drawings only: the app's own writer (one request per
story, audience `child`) on 16 prompts written for the check (`lightsPrompts` in `test/eval/lights_eval.dart`, 8
German and 8 English). Ten name a light or a time (a morning, an evening, a lamp at night, a storm, a room, a camp
fire, a torch in a cave, a rainbow after rain, and two that ask for total darkness: a power cut and the deep sea), six
name none. Two rounds of 16 stories on the default model Muse Ember 1.1 at `low` (the `story` slot's model; the
writer pipeline isn't merged) and on Haiku 5.5 and GPT-6 Luna at `low`; the free model `z-ai/glm-5.3:free` answered
"busy" 16 times in round 1 and was left out of round 2. **0.1401 USD** by the key's usage (10.4463 to 10.5864; the
harness counted 0.1429: round 1 0.0726, round 2 0.0703) of the plan's 0.30. Raw answers stay in
`build/eval/writer-lights/` (not committed); counts only. Runs:
`KRITZEL_LIGHTS_ROUND=round-1 KRITZEL_EVAL_MODELS=… KRITZEL_EVAL_BUDGET_USD=… flutter test
test/eval/lights_eval_test.dart`, scored with `KRITZEL_LIGHTS_SCORE=round-1`.

Muse Ember 1.1 / Haiku 5.5 / GPT-6 Luna, 16 stories each:

| Score | Threshold | Round 1 | Round 2 |
| --- | --- | --- | --- |
| Valid stories (after the gateway's one repair) | ≥ 15 of 16 (the last recorded rate, 100 %, minus one story) | 16 / 16 / 16 (repaired 1 / 0 / 2) | 16 / 16 / 16 (repaired 1 / 0 / 1) |
| Times of day used, of the ten from dawn to night | ≥ 5 | 5 / 5 / 5 | 6 / 6 / 5 |
| Scenes at `day`, `noon` or `night` | ≤ 50 % | 58.8 % (20 of 34) / 72.2 % (13 of 18) / 71.4 % (15 of 21) | **45.7 %** (16 of 35) / 52.4 % (11 of 21) / 68.0 % (17 of 25) |
| Light effects that name a source or a side | ≥ 60 % | 5 of 6 / 2 of 3 / 2 of 2 | 5 of 5 / 3 of 3 / 3 of 3 |
| … with a source / with a side | – | 5, 2 / 2, 1 / 0, 2 | 5, 3 / 3, 3 / 3, 3 |
| Pitch black where total darkness wasn't asked | 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| Pitch black where it was asked (2 prompts), each with a light named | – | 2 / 1 / 1 | 2 / 2 / 2 |
| Stories with a rainbow, each with rain or sun | – | 1 / 1 / 1 | 2 / 1 / 1 |
| Figures past the stage after a size step, as played | 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| Size steps the stage limits, of all size steps | – | 3 of 8 / 0 of 1 / 3 of 4 | 1 of 6 / 1 of 4 / 5 of 7 |

- **The default model meets every threshold in round 2.** Haiku misses the plain-time share by one scene (11 of 21),
  Luna clearly (68 %): it plays every story without a time wish at `day`. Reported, not tuned by a third round
  (Decision 2). Six of the 16 prompts name no time, so about a third of the scenes at `day` is what the prompts ask.
- **Which times the writers chose.** Asked for a morning: `morning`, in round 2 also `dawn` (Haiku) and `sunrise`
  then `morning` (Muse). An evening on the road: `goldenHour` (Haiku), `afternoon` with the change to `sunset` (Muse,
  Luna). The camp fire: `sunset`, in round 2 `dusk` on Muse. The lamp at night: `night`. The cave: `darkRoom`.
  Without a time wish, in round 2: Muse picks `morning` or `afternoon` in three of the six stories, Haiku and Luna
  in one each (round 1: one, none, none). `blueHour` was never chosen and `noon` once: nobody asked for them.
- **Sources and sides.** In round 2 every light effect names its source and its side: "light:lamp warm from above
  lightsource:lamp", "light:torch warm lightsource:robot from right", "light:fire warm from above lightsource:scene"
  (indirect light on everything, as the request says). Muse also writes the older `light` step from one role to
  another (2 or 3 a round). Round 1 had lights without either (Haiku's camp fire on a role), "from middle" and
  "lightsource:stage".
- **Pitch black only where the story needs it.** No story used it unasked in either round; where the prompt says
  "stockfinster" or "pitch black" the writers darken the scene and name a light with it (the candle on the cake, the
  little fish's glow). In round 1 Haiku and Luna played the power cut with `transition:lights-out` only. It stays in
  the menu (Decision 4).
- **The rainbow** comes after rain: `rainy morning`, the rain ends, `sunny morning`, `weather:rainbow`. Muse added one
  unasked in round 2, after its storm.
- **Stories stay valid:** 96 of 96, five after the one repair.
- **A scene's side of light the stage can't take** (Decision 5): 0 of 16 stories on the default model in both rounds
  (one Haiku stage wish in round 1 asks for the low sun "at the right edge", which `goldenHour` plays anyway). No
  format v7 proposal.
- **The word "torch"** (Decision 6): in round 1 two of three models wrote `light:torch` for "a torch in a cave", warm
  and steady, held by a robot: a hand torch. It stays `light:torch`. In round 2 Luna gave its torch a soft flicker in
  both scenes of that story (2 of the 4 torch uses of the round): one model's one story, recorded for the owner.

**What changed between the rounds** (data and the mapper; the request grew by 19 characters and stays within its
limits, the evals' largest request at 11,997 of 12,000: nothing more fits without a cut elsewhere, `TASKS.md`):
- `day`'s line in the request went from "The default: a clear day at noon." to "Plain daylight; a morning, afternoon
  or goldenHour often tells more." (`noon`'s line gave the room): the plain-time share fell on all three models.
- A transition's "from right" is a wipe toward the left, and "to", "toward" and "from" are no unread words (Muse
  wrote "paperWipe normal night soft from right").
- The count of size steps now uses the stage's own limit (plan figure-balancing): round 1's first count compared the
  written size with the stage's height and called 13 sizes "past the stage" that the stage plays within it.
- The torch count no longer reads a warm tint as a flame (the request asks for a tint on every light).

The source and side rule itself was not changed after round 1; round 2's 100 % is the same request (the models vary
from run to run at these small counts: 2 to 6 light effects a model).

**What the AI asked for** (unread words and wishes about light, both rounds):

| Word or wish | Who, how often | What the app does with it |
| --- | --- | --- |
| `lightning.forked` after `weather:thunder` | Muse 2, Haiku 1 | The variant plays; its first half "lightning" is reported as an unread word (follow-up in `TASKS.md`) |
| `rainbow.bright`, `rainbow:bright` after `weather:rainbow` | Muse 2 (round 2) | The rainbow plays in its default variant (which is `rainbow.bright`); "rainbow" or the whole word is kept in the step's `more` and reported (the same follow-up) |
| `rain` after `weather:storm:thunder` | Luna 1 | Kept and reported (the storm's rain is `weather:storm:rain`) |
| "from right" in a transition | Muse 1 (round 1) | Read since round 2: a wipe toward the left |
| `morning` as a transition's colour | Haiku 1 (round 2) | Reported; the colours are black, night, paper, day and sunset |
| "from middle", `lightsource:stage` | Muse 1 (round 1) | The light plays at the stage's middle without a source; round 2 wrote `lightsource:scene` |
| A camp fire "on the grass between the friends" (stage wish) | all three, both rounds | A prop the drawing lacks: plan B (pieces and props); the fire's light plays |
| "Only the lamp should glow", "the low sun warm and golden at the right edge" (stage wishes) | Muse 2, Haiku 2 (round 1); Haiku 1 (round 2) | The look and the light effect already say it; fewer in round 2 |

## Further findings
- **No text slot in `ai_access`.** Only `AiModelSlot.vision` exists. The eval sent text-only requests on it with the
  model set per run. The app needs a story slot (`AiModelSlot.story`) with its own model setting and default
  (additive interface change in `ai_access`).
- **Request limit:** the gateway's 20,000-character text limit is reached by the whole library in flow a. With flow c
  and the family picking places, requests stay under it (the whole library, about 15,000 characters, is the
  largest input). Keep the limit.
- **Cut-outs and plates without the family's review:** the developer player cuts figures with the cut assist alone.
  In "girl in her room" the girl's cut misses her face (a split part with an open outline), and the plate keeps her
  head. The app's family review fixes such cuts. The player shows the raw pipeline, so some figures look rough.
- **Figures left out vanish** (question 8): a rule for the writer or the format.

## Architecture: the `stories` seam (Decision 10)
Checked with `isaqb-software-architect` in planning mode. This writes only this section and a proposed ADR. Nothing
changes until the owner decides.

**Drivers from the spike:**
- a scene refers to a stage set screen;
- the writer reads stage sets (screens, ways, placed figures) and figure metadata (names, roles, descriptions,
  character links);
- the `.story` export resolves the stage set into a snapshot;
- a `ScriptAuthor` port with its LLM serializer and an AI slot for text.

**Facts:**
- `stories` has 11,400 hand-written lines (domain 1,849, data 2,078, presentation 4,487, plus generated code).
- Stage set code is about 6,200 of them (54 %): domain, editor, tab, drafts, stage set AI, `stage_set*` tables in
  `stories.sqlite`.
- The rest of M4 adds the writer, the prompt screen, the review and the story editor, roughly 6,000–8,000 lines.
- Only `stories` uses stage sets.

**Options:**

| Option | What | For | Against |
| --- | --- | --- | --- |
| A. `stage` module | Stage sets (domain, editor, tab, drafts, stage set AI, tables in their own `stage.sqlite`) leave `stories`. `stories → stage`; `stage → story_script, theater, drawings, ai_access` | Clear level 1; `stories` stays about stories | New top-level module and moved data ownership (owner decisions); a table move between database files with a migration; a new module dependency; the M4 format change then touches three modules at once |
| B. Parts inside `stories` | Enforced parts like `drawings`: `stage_sets`, `writing` (ScriptAuthor, LLM format, prompt and review), `sharing` (`.story` export and import, snapshot), `library` (stories list and storage). One database, tables owned per part | Same boundary protection at lower cost; no move of data; follows the `drawings` precedent (plan drawings-inner-parts); the seam stays ready for A | `stories` stays the busiest module on level 1 (four dependencies) |
| C. Nothing now | — | No cost | The M4 changes would land in a 54 % stage set module without inner boundaries |

**Recommendation: B, as the first step of the rest of M4, before the format change.** A becomes worthwhile when a
second module needs stage sets on its own (for example a free-play stage) or when stage sets need their own data
file. Neither is in sight. **`.story` sharing doesn't get its own module.** It needs stories, stage sets and figure
snapshots. As a module it would depend on `stories` while `stories`' share button depends on it, which makes a cycle
or app wiring for one button.

**Placed fixes from the review of the batch "AI scan":**

| Finding | Fix | Size | Where in M4 |
| --- | --- | --- | --- |
| A6: `stories` sees the whole `DrawingLibrary` | `drawings` exports a narrow read port `FigureCatalog` (`drawings`, `figures`, `figure`, `spriteBytes`, `figureMetadata`, `drawingMetadata`, `changes`; plus the character links from question 7) in place of `DrawingLibrary`. Writes stay `BackgroundPlates`/`FlatImages`. The writer reads figures only through it | M | First M4 plan (parts of `stories`), since the writer needs the reads |
| A9: draft rules in `stories/presentation` | `stageSetDrafts(...)` and the size class → start size mapping become pure functions in `stories/stage_sets/domain`; the presentation only navigates | S | First M4 plan, with the move into `stage_sets` |
| A10: tags as `TagSet` and as `category:word` strings | `stories` stores and compares `TagSet`. `stage_set_description_codec` goes to version 2 and migrates the string form on read | S | The M4 format change plan (it bumps the formats anyway; one migration round) |
| A14: stage set fields in the scan contract | Record in the glossary and as a note on ADR-0017 that `stageSetTitle` and `setting` are the drawing description's suggestions, copied once into a stage set draft; the stage set owns its title from then on | XS | The M4 format change plan's docs |
| Spike: no text slot | `AiModelSlot.story` with its own model setting and default (owner's choice of model) | S | The writer plan |
| Spike: story fields' limits | The stored limits of question 9 in `ai_access`' per-field limits for the story request, the asked limits in the schema | XS | The writer plan |
| Spike: scene → stage set | `story_script` gets a stage set screen reference next to `DrawingRef`. The theater gets the images through the existing images port. Storage format bump with migration (copied backdrops stay valid) and the `.story` snapshot | M | The M4 format change plan (its own ADR under ADR-0003's rules) |

### Proposed ADR: ADR-0018 Parts of `stories`; stage sets stay in `stories`
> **Status:** proposed (2026-12-17, story generation spike); to be accepted by the owner.
>
> **Context:** `stories` owns stories and, since ADR-0015, stage sets. Stage set code is 54 % of the module, and M4
> adds story writing (a `ScriptAuthor` port with an LLM format), a prompt screen, a review and an editor. Scenes will
> refer to stage set screens, the writer reads stage sets and figure metadata, and the `.story` export snapshots a
> story's stage sets and figures. Only `stories` uses stage sets. The architecture (§11) named two seams: a `stage`
> module and a `.story` sharing module.
>
> **Decision:** `stories` gets enforced inner parts, like `drawings` (ADR-0017, plan drawings-inner-parts):
> `stage_sets` (stage set model, editor, tab, drafts, stage set AI), `writing` (the `ScriptAuthor` port, the LLM
> format, the prompt and review screens), `sharing` (`.story` export, import and snapshot) and `library` (the story
> list and storage). Each part has its own layers and a part barrel. Other parts use it only through that barrel,
> enforced by `parts.stories` in `architecture-rules.json`. The data stays in `stories.sqlite`, and each table
> belongs to one part. `stories` reads figures only through a narrow `FigureCatalog` port of `drawings`.
>
> **Alternatives:** a `stage` module (rejected for now: new top-level module, moved data, a second database file and a
> new module dependency without a second user of stage sets; it stays the next step when one appears); a `.story`
> sharing module (rejected: it would need `stories` while `stories` needs it); no change (rejected: M4's growth would
> land without inner boundaries).
>
> **Consequences:**
> - Level 1 doesn't change (no new module or dependency).
> - `docs/modules/stories.md` gets a level-2 view.
> - The boundary check gains `parts.stories`.
> - The first M4 plan moves files into the parts without changing behaviour.
> - Moving `stage_sets` into a module later is a folder move plus a database split, because its barrel already is
>   the seam.

## How to watch the stories
The developer player is `tool/story_player_main.dart`. It is a debug-only entry point outside `lib/`: `lib/main.dart`
doesn't import it, it adds no assets, and it refuses to start in a release build. It lists the generated stories (a
filter matches model, flow, prompt, title and file) and plays the chosen one on the real stage (`TheaterScreen`),
with figures and plates cut from the six real photos.

1. **Build the bundle** (local only; real photo derivatives are never committed), from the repository root:
   `KRITZEL_STORY_BUNDLE=1 flutter test test/eval/story_player_bundle_test.dart`. It writes `build/eval/story-player/`:
   - `stories/`: the committed scripts;
   - `figures/`: the cut-outs;
   - `plates/`: the backgrounds without the cast figures;
   - `index.json`.

   Last run: 178 stories, 41 figures, 12 plates.
2. **iPhone or iPad simulator** (reads the Mac's folder):
   `flutter run --flavor lab -t tool/story_player_main.dart -d <simulator> --dart-define=STORY_PLAYER_DIR=$PWD/build/eval/story-player`.
   `--dart-define=STORY_PLAYER_PLAY=<part of a file path>` plays one story at once
   (e.g. `meta-muse-ember-1.1-low/path-invite-c`).
3. **Android emulator, phone or tablet:** install the developer lab with `python3 scripts/dev_build.py apk --lab -d <adb serial>`
   (or `run --lab -d <adb serial>` for a debug run). Then push the bundle into the lab's documents folder and reopen it:
   `python3 scripts/push_test_pack.py --story-player --android <adb serial>`.
4. **The owner's iPhone or iPad** (connected to the Mac): install with `python3 scripts/dev_build.py ios --lab -d <device id>`,
   then `python3 scripts/push_test_pack.py --story-player --ios-device <device id>` and reopen it.

Since 2026-12-25 the player is the developer lab, the flavour `lab` with its own ids (Android
`app.kritzeltheater.kritzel_theater.lab`, iOS `app.kritzeltheater.kritzelTheater.lab`, shown as "Kritzel Lab"): it
installs beside the app and never replaces it (before, it had the app's id and replaced the installed app).

**Good stories to start with:**
- `path-invite` (three screens with journeys, every model);
- `library-frog` by Sonnet, Gemini or Muse (the transformation);
- `scan-home` (the same girl in two places);
- `room-screen` (a fixed screen that speaks);
- the `-change` versions next to their `-c` originals.

## Owner's viewing (2026-12-18)
The owner watched the stories with the developer player on an iPhone. What they saw, and where it comes from:

- **F1 Journeys.** In path-invite and others, the target screen's figure (the owl) was on every screen and stood still
  while the backgrounds moved; in other stories the cat and the bunny stayed on screen while the background moved.
  Wanted: figures belong to their screen and scroll in with it (the owl appears only on the last screen); the
  travelling figure (the bunny) stays in the middle, hopping or walking, while the backgrounds move.
  **Source: today's theater, by design, plus the spike's mapping.** `TimelineRunner` places the scene's start roles in
  `beginScene` and then scrolls the travel; `TheaterGame.scroll` keeps the roles at their screen positions ("Roles keep
  their screen positions"). The models put the target screen's figures into the scene's `start`, so they stood there
  from the first moment of the journey. The format needs to tell the travelling roles (stay, walk or hop in place)
  from the screen's own figures (arrive with the last tile), and the theater needs to scroll the latter with the
  backdrop.
- **F2 Scale.** A figure's scale during a transition differs from its scale while the scene stands still, and figures
  change size when a scene starts. Wanted: a figure keeps its scene scale while walking in and travelling, and changes
  size only when the story asks for it. **Source: today's format.** `Placement` has no scale, so the mapping puts a
  `ScaleStep` right after the scene starts (and after an enter); the pan and travel show the figure at scale 1 first.
  The placement scale of the format change (decision 4) fixes it.
- **F3 library-frog.** No figure change happened, neither a transformation nor another figure; in one story the
  background changed instead. **Source: the spike's mapping and the models.** Today's format has no transformation, so
  `transform` was played as a spin. Four models moved to the princess's background (b4) for the transformation scene,
  and Muse played the prince in a later scene on another background (b1), the only real figure change, which then came
  with a background change. The format change's `transform` step and a role's figure per scene (decisions 4 and 5) are
  what's missing.
- **F4 Travel backgrounds.** The background between two screens should show what you travel through (a city, woods,
  or a generic moving or blending background, for example in colours taken from the start and end screens), not other
  versions of the same room. **Source: the spike's mapping.** The path input carried no way tiles, so the mapping used
  the target plate as the travel tile. A new design need for the format change and the theater: a journey's tile
  comes from the way (the stage set editor already offers tiles) or a generated blend of the two screens.
- **F5 Cuts.** The frog (parts missing), the tiny house (half cut), the princess with the bag (parts of other
  figures) and the girl in scan-home (parts missing) looked bad. **Source: the player's unreviewed cuts:** the
  bundle cuts with the cut assist alone, without the family's review. Input for the cut quality work (the
  tap-to-segment spike), with these figures as cases.
- **F6 Mouths (new feature).** Find mouths as figure parts (the parts request) and move them while the figure speaks
  (a transform up and down, or a shake).
- **F7 Backgrounds.** Plates with filled cut-outs still don't look good. The owner wants a spike on an AI step that
  removes the figures from a background and generates a clean, empty one; otherwise figures look nicer on a separate
  background drawing without cut-outs, which the writer may prefer.

## Owner decisions
Answered by the owner on 2026-12-18 (their words in quotes); the recommendations stand as written below unless noted.

| # | Answer |
| --- | --- |
| 1 | "ok": flow c with a change round, the outline shown in the review |
| 2 | "ok": Muse Ember 1.1 at `low`, Claude Haiku 5.5 as the fallback, a story slot of its own |
| 3 | "effects are fine. changing the background is also fine - that might be done by doing a screen transition while keeping the relevant figures": stage effects yes; a background change within the story is a screen transition to another stage set screen that keeps the figures the story names; one scene is still one screen |
| 4 | "Sounds great", with a clarification: in the app a scene refers to its stage set screen by id; only an exported `.story` file carries a snapshot (plate and figures), so it plays on a device without that stage set |
| 5 | "yes" |
| 6 | "yup" |
| 7 | "sure" |
| 8 | "yes" |
| 9 | "as recommended": option B, [ADR-0018](../architecture/adr/0018-parts-of-stories.md) accepted |
| 10 | "ok". The rest of M4 starts with the own voices and recorded lines (owner, 2026-12-17), then: parts of `stories`, the format change, the writer, prompt screen with review and change round, manual adjustment. The agent's UI/UX exploration comes after plan 5, before the rest of M4 is planned |

The questions as asked:
1. **Flow:** c with a change round, the outline shown in the review and not approved separately (recommended)? Or an
   optional "plan first" step (flow b)?
2. **Default story model:** Muse Ember 1.1 at `low`, with Claude Haiku 5.5 as the fallback (recommended), after
   watching a few stories in the player? A story slot of its own in the AI settings (recommended)?
3. **Scene and stage set:** one scene = one stage set screen, optionally opening with a journey; stage effects instead
   of changing backgrounds (recommended)?
4. **Format needs for the M4 format change:**
   - placement scale (0.1–3);
   - cast cap 6;
   - stage effects (sparkle, day and night, rain, wind) and figure effects (bow, stretch, shake, jump);
   - top and bottom ways;
   - transformation within a scene and a role's figure per scene;
   - scene → stage set screen with a `.story` snapshot;
   - stored text limits.

   Leave out loops inside a scene and the speaker-cue style (recommended)?
5. **Characters and roles:** a character link between figures in `drawings` (by hand, suggested by the same name), a
   role's figure per scene, `transform` within a scene, no actor id on stage set figures (recommended)?
6. **Role changes from the prompt:** generation may give a fixed figure a role, and the review asks before taking it
   out of the background (recommended)? Figures the story leaves out stay on stage as placed (recommended)?
7. **Manual adjustment in v1:** drag the start place and pinch the size per scene, no manual timing (recommended)?
8. **Per-field limits:** the asked and stored limits of question 9?
9. **Architecture:** B (parts of `stories`; stage sets stay; ADR-0018 as proposed) as the first M4 plan, with A6 and
   A9 there and A10, A14 in the format change plan (recommended)? Or A, a `stage` module, which moves the stage set
   data to a new module (your decision as a new top-level module)?
10. **Order of the rest of M4** (from these answers):
    1. parts of `stories` with `FigureCatalog`;
    2. the M4 format change (with A10 and A14);
    3. the writer (`ScriptAuthor`, story slot, field limits);
    4. prompt screen, review and change round;
    5. manual adjustment.

    Does it match your idea?
