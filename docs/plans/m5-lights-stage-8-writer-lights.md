---
type: Plan
title: "M5 · Lights & stage · 8/8 · The writer's light vocabulary, a live check and the batch close-out"
description: "Eighth plan of the batch: the seven new times of day, pitch black, the new light sources, the settings kelvin, from, radius and beam and the shapes side and patch are offered to the story writer with one line each and the rule 'light has a source and a side; name it'; a live check with the story models (two assess-and-adjust rounds, up to 0.30 USD on the eval key, the owner's question) measures which times they choose, whether they name sources and sides, when they ask for pitch black and whether stories stay valid; aliases and hints are adjusted from it; two sample stories show the new light; the effects catalog, the module pages and the batch close-out."
tags: [plan, stories, writing, theater, looks, lights, writer, prompt, eval, budget, close-out, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T12:00:00Z }
contract_version: 3
plan_id: writer-lights
milestone: M5
batch: "Lights & stage"
revision: 3
approval: "approved by the owner 2026-12-26 with the batch ('alright as recommended')"
mode: detailed
baseline: 3c1156a5
---
# M5 · Lights & stage · 8/8 · The writer's light vocabulary, a live check and the batch close-out

Ticket: none. `TASKS.md`, M5, batch "Lights & stage", line 8. Inputs:
- the lights round's report, section 4.7 (vocabulary and writer format) and its "Measure later, live" list;
- the owner, 2026-12-23 (FIRST_DRAFT.md, "Effects round 2 …"): open hierarchical ids, "named well so the ai can
  use them at will", "try to orient the format and content on what the story generators put out", "Everything you
  create should be checked against ai for real usage at some point", "Q7 live check essential, may use more credits
  if sensible";
- plans 2 and 4 of this batch, which defined the new times, sources, settings and shapes with `offered: false`;
- the owner's follow-up, 2026-12-26 (FIRST_DRAFT.md, "Lights & stage: the owner's follow-up (2026-12-26)"): "default should probably be a clear day
  (noon)"; a rainbow "based on lighting" (revision 2: the default's line, the rainbow's hint and count, the boats
  sample);
- how plan [effects-round-2](m4-single-effects-round-2.md) ran its assess-and-adjust rounds
  (`test/eval/effect_structure_eval.dart`, `test/eval/story_eval.dart`, [effect-words](../evaluations/effect-words.md)).

Mode **detailed**: the writer's request (a measured prompt), paid requests and the batch's close-out.

**Approval:** approved by the owner 2026-12-26 with the batch "Lights & stage" ("alright as recommended"), and with
it the live check's budget: up to 0.30 USD on the eval key (Decision 1). "torch" means `light:torch`, with
Decision 6's rule.

**When and where:** after plan 7 is merged; worktree `../kritzel-theater-next`, branch `feat/writer-lights` from
`origin/main`. The last plan of the batch: it ends with the close-out on `docs/close-lights-stage`.

## Outcome and scope
- **Outcome:**
  - the writer's look choices offer ten times of day (plus `darkRoom` and `pitchBlack`), each with one line; its
    effect menu offers `light:torch`, `light:cool`, `light:lightning`, the settings `kelvin`, `from`, `radius`,
    `beam` and the shapes `side` and `patch`; the instructions say: light has a source and a side, name it; pitch
    black only when the story needs total darkness;
  - the writer knows the default: a scene with no reason for another time is `day`, which plays a clear day at noon
    (plan 2); `noon`'s line says so, and `day` stays the word a model may write;
  - `weather:rainbow`'s line says what plays now: "A rainbow of light opposite the sun; best with sun and rain or
    just after rain" (it also comes by itself when rain ends under a low sun, plan 5);
  - the request stays within `maxStoryInputCharacters` (12,000) and the caps `lookChoicesCap` and `effectMenuCap`
    (the menu was 1,215 of 1,250 characters after plan shadows; the caps may rise only as Decision 3 says);
  - a measured answer to: which times the models choose, whether they name a light's source and side, how often
    `lightOn`, `side` and `patch` appear, when `pitchBlack` appears and whether a light is named with it, how often a rainbow is asked for and whether
    rain or sun goes with it, which words they invent, and whether size steps
    still push figures past the stage after balancing;
  - aliases, hints and defaults adjusted from the first round and measured again;
  - two sample stories use the new light (the boats: a morning shower that ends with a rainbow, then a day that
    turns to night; the knights: golden hour);
  - the batch is closed: docs, `TASKS.md`, `CLAUDE.md`'s batch paragraph, the close-out PR.
- **Acceptance:**
  - unit tests: the look choices and the effect menu list the new entries within their caps; the mapper
    (`stories/writing/data/llm/`) maps the new time ids, `pitchBlack`, the new settings (`kelvin` as a number,
    `from` as a word or a role) and keeps an unknown time id as written (ADR-0026); the dry-run evals pass
    (`story_eval_dry_run_test.dart`, `effect_structure_eval_dry_run_test.dart`);
  - the live check's thresholds on the default writer model, after the second round: at least five of the ten times
    appear across the 16 stories and at most half of the scenes are `noon`/`day` or `night`; at least 60 % of
    the light effects name a source or `from`; `pitchBlack` appears in no story whose prompt doesn't ask for total
    darkness; valid stories no fewer than the last recorded rate minus one story; no figure past the stage after
    size steps. A missed threshold is reported with the numbers and options, not tuned away by a third paid round;
  - `integration_test/make_story_test.dart` and `one_tap_story_test.dart` pass (fake author) on Android phone and
    tablet in CI; `sample_stories_test.dart` plays the two changed samples;
  - `docs/effects-catalog.md` has no row that describes a removed look (the cone, the corner sky, the hatch, paper
    rain) as existing.
- **Non-goals:** a story format bump (only if Decision 5's count says so, and then as the owner's decision); new
  effects beyond this batch; the scan's wording (plan 6, Decision 5); plan B's pieces and props.

## Repository and architecture
- **Definitions** (`assets/theater/looks/times.json`, `effects.json`): `offered: true` for the new entries; writer
  hints of one line each, for example `goldenHour`: "Late afternoon: long warm light from the right, long shadows;
  for a happy ending or a walk home", `blueHour`: "Just after sunset: everything blue and quiet, the first lamps",
  `pitchBlack`: "Total darkness: faint glowing shapes, a lamp lights only what is near; only when the story needs
  it (a power cut, a deep cave)" (revision 3: plan 4's new look, where lights work);
  aliases from the lights round and from round 1's invented words.
- **The request** (`stories/writing/domain/look_choices_text.dart`, `effect_menu_text.dart`, `story_request.dart`,
  `stories/writing/data/llm/story_llm_instructions.dart`): the two sentences above join the effect rules; the look
  choices list the times in the day's order. `story_request.dart` is 859 lines, past its cap of 750 (review
  finding G3): nothing is added to it beyond the wiring; new text lives in the two text files.
- **The LLM format** (`story_llm_format.dart`, format 3, not persisted): the scene's time is already an id from the
  vocabulary; no format number changes. The stored story format stays v6.
- **The mapper** (`effect_mapping.dart`, `staging_mapping.dart`): `kelvin` as a number setting, `from` as a word,
  a role or `lightsource:<word>`; words nothing reads go to `more` as today.
- **The eval** (`test/eval/lights_eval.dart` with `lights_eval_test.dart` and a dry run): reuses the story eval's
  sends and budget guard; 16 requests per model and round from `test/eval/story_inputs.dart` (made-up drawings'
  material only), chosen to cover: morning and evening scenes, a night with a lamp, a storm, an indoor scene, a
  camp fire, a torch in a cave, two that ask for total darkness, six without any light wish (the fallback rate), in
  German and English. Models: the default writer model and the two cheapest measured models of
  `test/eval/story_models.json` (free ones first). It writes numbers only into
  [story-generation](../evaluations/story-generation.md) ("Lights & stage") and
  [effect-words](../evaluations/effect-words.md); raw answers stay in `build/eval/` (git-ignored).
- **AI wishes** (`stories/ai_wishes`): unchanged; the eval reads the wishes the writer returns for lights and sides
  (what it asked for and didn't get).

```mermaid
flowchart LR
  defs["times.json, effects.json (changed): offered, hints, aliases"] --> vocab["TheaterLookVocabulary"]
  vocab --> request["look choices, effect menu, instructions (changed)"]
  request --> writer["story models (live check, paid)"]
  writer --> eval["lights_eval (new): times, sources, sides, pitchBlack, validity"]
  eval --> adjust["round 2: aliases, hints, defaults"]
  adjust --> defs
  eval --> docs["story-generation, effect-words, effects catalog (changed)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget | Up to **0.30 USD** on the owner's eval key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed), usage noted before and after; two rounds of 16 stories on up to three models (free models cost nothing). The audiences' check took 0.15 USD for 9 stories on one model; effects round 2 stayed under its budget with rounds of 16 | The owner: live check "essential, may use more credits if sensible". **Approved by the owner 2026-12-26: up to 0.30 USD** ("alright as recommended") | owner 2026-12-23 and 2026-12-26 |
| 2. Two rounds, then report | Assess, adjust aliases, hints and defaults, assess again; no third paid round | Effects round 2's pattern; a missed threshold is a finding for the owner | plan effects-round-2 |
| 3. The request's size | Stay within the caps by shortening hints; `effectMenuCap` and `lookChoicesCap` may each rise by at most 150 characters if the input stays under 12,000; the gateway's 22,000 doesn't change | A longer request costs every story; the caps exist for the candidates' room | plan shadows, ADR-0030 |
| 4. `pitchBlack` in the menu | Offered with the "only when" hint, which says that lamps still light what is near (plan 4, revision 3); removed from the menu again (still resolvable by alias) if round 2 still shows it unasked | The owner: "only if the story asks for something like that" | owner 2026-12-25 |
| 5. A scene field for the key's side | Counted, not built: how often a model states a side for a whole scene that the stage can't take (in its wishes or as an unread word). At three or more of 16 stories on the default model: a proposal for format v7 (an additive `lightFrom` on the scene's look, schema, fixtures, a v6 → v7 migration that only raises the version) goes to the owner; nothing is bumped in this plan | A format bump is the owner's decision in this batch (plan 2, Decision 6); "orient the format … on what the story generators put out" | owner 2026-12-23, hard rule |
| 6. The word "torch" | Kept as plan 4 set it (a hand torch) unless round 1 shows the models mean a burning torch in more than a third of its uses; then `light:fire` gets it back and the hand torch keeps "flashlight", "Taschenlampe" | Measured, not assumed | plan 4, Decision 2; the owner 2026-12-26: "torch" means `light:torch`, with this rule |
| 7. The sample stories | Two recipes changed in `tool/sample_stories`, the pack's number raised (or plan 7's pack 3 reused if nothing was released between) | Families see the new light without writing a story | owner (the sample pack shows what the app can do) |

## Tasks
### T1 — Offer the vocabulary
- The definitions' `offered`, hints and aliases; the two text files and the instructions; the mapper.
- Check: `flutter test test/features/stories/writing test/features/theater/looks`; the dry-run evals; the request's
  length test (`story_request_test.dart`).

### T2 — The eval
- `test/eval/lights_eval.dart`, its dry run (fake answers from `test/eval/fixtures/`), the counters and thresholds.
- Check: `flutter test test/eval/lights_eval_dry_run_test.dart`.

### T3 — Round 1, adjust, round 2
- Prerequisite: the owner's answer to Decision 1. Run round 1; write the numbers; adjust aliases, hints, defaults
  (and Decision 6); run round 2; write the numbers and the comparison.
- Check: the thresholds of Acceptance; `flutter test` (the adjusted definitions).
- Stop if: the budget is reached before round 2 ends (report what was measured), or valid stories drop by more than
  two against the last recorded rate after round 1 (report before adjusting anything else), or Decision 5's count
  is reached (the proposal to the owner; the plan goes on without the field).

### T4 — Sample stories
- `tool/sample_stories/sample_recipe.dart` (the boats and the knights), rebuild, manifest.
- Check: `tool/sample_stories/sample_stories_test.dart`; `integration_test/sample_stories_test.dart`.

### T5 — Docs and the batch close-out
- `docs/effects-catalog.md` (a full pass: every light, time, weather, particle and shadow row against the code;
  "Wanted" rows this batch built move to "What exists"), `docs/modules/stories.md` (the writer's light rules),
  `docs/modules/theater.md`, the glossary, ADR-0030 (a line in its consequences: the menu's new entries and caps),
  `FIRST_DRAFT.md` ("Lights round (owner, 2026-12-25)": built, with the live check's result in two lines),
  `TASKS.md`, `docs/log.md`, `CLAUDE.md` (the batches paragraph).
- Run `document-with-okf` as an impact check over the batch.
- The close-out per CLAUDE.md "Batch pipeline" on `docs/close-lights-stage`; then the batch's architecture review
  (`docs/evaluations/architecture-review-lights-stage.md`) is the next session's task.

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test`, `one_tap_story_test`, `sample_stories_test`,
`lights_stage_test` on Android phone and tablet in CI. Deferred: the owner reads round 2's stories on a phone and a
tablet (the developer player's bundle, `KRITZEL_STORY_BUNDLE=1`), and the open device checks of plans 2 to 7.

## Authority
Repository edits in `lib/features/stories/writing/**`, `lib/features/theater/looks/**`, `assets/theater/looks/**`,
`assets/samples/**`, `tool/sample_stories/**`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`,
`FIRST_DRAFT.md`, `CLAUDE.md`. Agreed extension (the owner approved Decision 1's budget on 2026-12-26): paid OpenRouter requests,
text only (the made-up drawings' descriptions, never an image, never a real drawing's material), within 0.30 USD on
the owner's eval key, `provider.data_collection: "deny"` as every request. No dependency. VCS writes as the batch
pipeline describes.

**Blocking questions:** none (the budget is approved: up to 0.30 USD, Decision 1).

## Review
Revision 3 (2026-12-26, the batch's approval and the owner on pitch black): approved by the owner with the batch
("alright as recommended"), the live check's budget of up to 0.30 USD with it; `pitchBlack`'s writer hint follows
plan 4's new look (glowing shapes, lamps that light what is near); the live check also reads whether a story with
`pitchBlack` names a light. No new paid step.

Revision 2 (2026-12-26, the owner's follow-up): the default is `day` = a clear day at noon (plan 2), so the
threshold counts `noon`/`day`; the rainbow's writer hint, its count in the live check and the boats sample's shower
with a rainbow. No new paid step.

Revision 1: self-review (2026-12-25): the stored format is untouched, the request's caps are named, every paid
request is text built from made-up material, and the thresholds are fixed before the first send. Submitted for the
owner's approval with the batch.

## Execution notes (nonbinding)
- Start 2026-12-28 on `feat/writer-lights` (from `origin/main` ae765e7f plus plan 7's two notes commits); the working
  tree was clean. Adjusted to what is on `main`: the story is still written in one request by the `story` slot's model
  (Muse Ember 1.1 at `low`; the writer pipeline of story-quality plan 6 is not merged), so "the default writer model"
  is that one; `story_request.dart` is 569 lines now (the request text moved out), nothing was added to it; the
  stored format is v6, the looks definitions version 2; four audiences exist (ADR-0039), the live check runs under
  `child` (the soft stage plays pitch black as a strong night for `little` by itself, `scary` and `gentle` in
  `times.json`; nothing to forbid in the request).
- T1 done: every time and light is offered (`offered` gone from `times.json` and `effects.json`); the request stays
  in its limits only with short hints, so each time's line is now one short clause (its light's colour and side) and
  five weather lines are shorter. Decisions, each with its reason:
  - `lookChoicesCap` stays 2,600 (the looks' text 2,560, was 2,535) and `effectMenuCap` rises by 150 to 1,400 (the
    menu 1,395, was 1,215): the evals' largest request was 11,773 of 12,000 characters, so the two texts could grow
    by 227 together; it is at 11,978 now. A doubled look set's ids no longer fit the cap (its test says so).
  - The instructions had 23 characters left under the gateway's 22,000 (the change task with the largest input):
    the two new sentences ("Light has a source and a side; name them: …", "dark:pitch-black only when the story
    needs total darkness") are paid for by a shorter look line and by dropping "At a moonlit night a light from
    "moon" onto the scene's focus may help" (the look's `lightOn` does that); 11 characters are left. The rainbow's
    new line is in its definition; the menu shows no hints at its cap, so the writer doesn't read it.
  - The menu says what a free setting's words mean (`from left/right/above`), a generic rule in
    `effect_menu_text.dart`; `from` got the words `left`, `right`, `above`, `top`, so "from left" and a bare "left"
    after a light are its side.
  - The mapper (`effect_mapping.dart`): `from <role>` and `from <a light of the place>` name the light's source
    (the stage reads only a side from `from`), `2800K` is `kelvin:2800`, and "beam visible" sets the shape `beam` too.
  - `time:morning` now names `morning` (it named `sunrise`, which keeps `time:sunrise` and "early morning"): the
    look `morning` and the state `time:morning` would otherwise be two different lights for the writer. `dawn`
    took the words "dawn" and "Morgendämmerung" from `sunrise`, `dusk` took "dusk" and "Abenddämmerung" from
    `sunset`; "evening" stays the sunset. No stored story holds a state tag (the mapper stores the time's id).
  - The request goldens of plan craft-cards (`request_goldens.json`) were written again: the menu is part of every
    request's text (`KRITZEL_UPDATE_REQUEST_GOLDENS=1`); the cards are still checked word for word.
- T2 done: `test/eval/lights_eval.dart` (16 prompts on the made-up inputs, the models' choice, the counts, the
  thresholds), its dry run on a fake OpenRouter with three made-up answers (`test/eval/fixtures/lights/`) and the
  live test `lights_eval_test.dart` (`KRITZEL_LIGHTS_ROUND`, `KRITZEL_LIGHTS_SCORE`).
- T3 done (2026-12-28): the live check, two rounds, **0.1401 USD** of 0.30 by the key's usage (10.4463 → 10.5864;
  the harness counted 0.1429). Models: Muse Ember 1.1 at `low` (the default), Haiku 5.5 and GPT-6 Luna at `low`; the
  free model `z-ai/glm-5.3:free` answered "busy" 16 times in round 1 (0 USD), so GPT-6 Luna took its place as "the
  next cheapest" and round 2 left the free model out. Results in `docs/evaluations/story-generation.md` ("Lights &
  stage") and `docs/evaluations/effect-words.md` ("Lights round"). In short: 96 of 96 stories valid; round 2 on the
  default model meets every threshold (6 of ten times, 45.7 % of the scenes at `day`, `noon` or `night`, 5 of 5 light
  effects with a source and a side, pitch black only in the two stories that ask for total darkness, no figure past
  the stage as played); Haiku misses the plain-time share by one scene (52.4 %) and Luna clearly (68.0 %): reported,
  no third round (Decision 2).
  - Adjusted after round 1: `day`'s hint ("Plain daylight; a morning, afternoon or goldenHour often tells more.",
    `noon`'s shortened for the room; the request +19 characters, the evals' largest now 11,997 of 12,000); a
    transition's "from right" (a wipe toward the left; "to", "toward", "from" no unread words); the request goldens
    written again.
  - Two counts of the eval were wrong in round 1 and corrected before round 2 (both rounds scored again): the size
    count compared a written size with the stage's height instead of the size the stage plays (plan 7 limits it), and
    the burning-torch count read a warm tint as a flame, though the request asks for a tint on every light.
  - Decision 4: `pitchBlack` stays in the menu (0 unasked uses in both rounds). Decision 5: 0 of 16 stories on the
    default model state a scene's side the stage can't take: no format v7 proposal, `TASKS.md`'s "Later" line closed.
    Decision 6: round 1's torch uses (2, both `light:torch`, warm and steady, held by a role) mean a hand torch: the
    word stays; round 2's Luna story gave its torch a soft flicker (2 of 4 uses), recorded for the owner.
  - Not changed, recorded as follow-ups in `TASKS.md`: variant ids after an effect leave their first half as an
    unread word (`resolveEffect`, outside this plan's paths); the request is at its limits; no model used the new
    shapes, the numbers, `blueHour`, `light:cool` or `light:lightning`.
- T4 done (2026-12-28): the boats and the knights changed by recorded edits in `tool/sample_stories/sample_polish.dart`
  (not in `sample_recipe.dart`: a new recipe would mean new paid answers, the kept answers of pack 2 give the same
  stories at 0 USD, and story-quality plan 11's T0 writes every sample story anew after the figure animation, the
  owner 2026-12-28). The boats: the first scene opens in the rain of a morning, the rain ends into sunshine with a
  rainbow, then noon, afternoon and the golden hour, and night falls before the last line (German: three scenes, its
  own sunset rainbow removed); one English line follows it ("After a morning shower on the lake, …"). The knights:
  the first scene at the golden hour, before their sunset. Pack 3 kept (plan 7 raised it today, nothing was released
  between); only the four story files and the manifest changed.
- T5 done (2026-12-28): the effects catalog (the new times as rows, the lights' "stage only" notes gone, the states,
  the counts: 51 stage effect ids, 14 times), `docs/modules/stories.md` and `theater.md`, the glossary, ADR-0030's
  consequences and ADR-0036's line on the times' words, `FIRST_DRAFT.md`, `TASKS.md`, `docs/log.md`. `CLAUDE.md`'s
  batches paragraph and the batch's tick in `TASKS.md` name the pull requests and go into the close-out
  (`docs/close-lights-stage`).
- Device test added (not in the plan; the lesson of plans 3–7: look at the stage before pushing):
  `integration_test/lights_stage_test.dart` plays the boats' and the knights' samples as shipped and takes
  `sample-boats-rainbow` and `sample-knights-golden-hour`. The knights' key stands at arc 115, not the golden hour's
  168: their picture has a drawn sun, which gives the key its place (plan 4); the golden hour's colour and strength
  play.
- `/code-review` at medium on the branch (2026-12-28): six findings, all in the writer's mapping. Fixed:
  (1) a light with a visible beam and a source became a directed `LightStep`, which holds no source kind, Kelvin,
  radius, side or beam width: such a light stays a light effect (`_needsLightEffect`); (3) `from <role or light>` was
  rewritten for every effect: now only when the text resolves to a light; (5) `from scene`, `from sky` and role ids
  with `_` or `-` are read; (6) "kelvin 2800K" and "kelvin:2800K" are read. (4) in part: the alias "first light" is
  gone from `dawn` ("the first light of the lamp" became a change to dawn); the other one-word time words (noon,
  afternoon, Mittag …) work as "evening" and "night" always did (a text that starts with a time word is a state), kept.
  Not fixed: (2) the request grew toward its limit (the evals' largest 11,773 → 11,997 of 12,000), so a family with
  very much material reaches "too much" about 220 characters sooner: this is the plan's Decision 3 (the menu's cap
  may rise by 150), the follow-up is in `TASKS.md` (settle with the writer pipeline, which splits the request).
  The aliases are not part of the request, so the measured request is unchanged by these fixes.
- Local gates on the final tree (2026-12-28): `dart format`, `flutter analyze`, `flutter test` (the full suite:
  5,183 passed, 34 skipped, one failure fixed: the story-quality signals fixture follows the changed samples; after
  the review fixes the affected folders again: 1,876 and 410 passed), `check_boundaries`, `check_spdx`,
  `check_licenses.sh`, `check_website`, `check_store_texts`, the OKF validator (5 known warnings).
  `document-with-okf` as an impact check: the pages named under T5, no new page.
- Device checks on own temporary CI-like AVDs (API 34, swiftshader, cold boot, animations off, the settle hook, the
  suite APK `--flavor play`; both AVDs deleted afterwards): tablet `lights_stage_test` (8 tests), `sample_stories_test`,
  `make_story_test`, `one_tap_story_test`; phone `lights_stage_test`, `sample_stories_test`: all passed. Screenshots
  looked at: `sample-boats-rainbow` (tablet and phone: the sky still grey from the shower, the bow of light over the
  lake, the figures' shadows; the bow stands beside the drawn sun, which the plate keeps painted and the rig doesn't
  read as its sun: the open follow-up of plan drawn-clouds) and `sample-knights-golden-hour` (warm light, shadows
  under the figures, the drawn sun glowing).
- Before the push (2026-12-28): pushing `feat/writer-lights` and opening the pull request; no merge by this session.
- Pushed (2026-12-28): head 5c43f975; pull request https://github.com/AlSherif/kritzel-theater/pull/245; runs CI
  52247125307, Platform 52247125274, CLA 52247125344 (passed). Not merged by this session; this notes commit is held
  back (not pushed) for the close-out branch `docs/close-lights-stage`, which also takes `CLAUDE.md`'s batches
  paragraph, the batch's tick in `TASKS.md` and the `Done` line.
- Done: merged 2026-12-28 as PR #245 (merge commit 8b2a36ad; CI green on the first run); the batch "Lights & stage" closed on `docs/close-lights-stage` (CLAUDE.md, `TASKS.md`, `docs/log.md`); the owner's device checks are open (the boats' shower, rainbow and nightfall, the knights' golden hour, a new story with a morning, an evening or a lamp, a story asking for total darkness); its follow-ups in `TASKS.md`. Not to be resumed.
