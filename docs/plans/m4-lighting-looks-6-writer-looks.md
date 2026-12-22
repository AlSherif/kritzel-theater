---
type: Plan
title: "M4 · Lighting & looks · 6/6 · The writer stages looks and lights"
description: "The writer (ScriptAuthor and its LLM format in stories/writing) writes format v5: per scene a weather (neutral only with a reason), a season, a time of day with its strength and a mood look chosen from the theater's definitions through the LookVocabulary port; light sources on or off, glows on any figure (magic, a colour or changing colours; optional lights only when it says so), focus, directed light, particles, the effect toolkit (colour wash, custom particles) and effect variants; the opening, the closing and every scene transition; starting from the looks spike's defaults per tone, with 'creative freedom' (the story is king). Everything goes through the one write path, the WriteStory use case: the vocabulary and each figure's light and glow words enter the request through StoryMaterial, so the maker, one picture one tap and one idea one tap get looks without a change of their own. Ids are checked against the vocabulary by a pure rule in stories/script (one repair round). The lighting part of the LLM format gets files of its own; writing's size against the D9 mark is measured and placed. Live check within 0.40 USD on the owner's key. The batch's close-out."
tags: [plan, stories, writing, ai, llm-format, lighting, looks, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T22:00:00Z }
contract_version: 3
plan_id: writer-looks
milestone: M4
batch: "Lighting & looks"
revision: 3
mode: detailed
baseline: 0cfd10e
---
# M4 · Lighting & looks · 6/6 · The writer stages looks and lights

Ticket: none. TASKS.md, M4, batch "Lighting & looks", line 6 (with the lighting spike's "the writer's prompt and
limits"). Input: plan 5 of "Story writing" ([script-author](m4-story-writing-5-script-author.md), Decisions 13–17:
the look per story, end steps, the modifier list, a weather per scene), the [looks spike](m4-lighting-looks-1-looks-spike.md)
("Defaults per tone", the toolkit check's instructions), plans 2–5, and the owner, 2026-12-20 (FIRST_DRAFT.md,
"Lighting & looks"): "the writer decides per scene … the writer and the story are king"; "OR it's up to the story
writer to add it where appropriate? But we have to offer the basic options"; "the story generator can just mark a
thing as magical or magical light if the magic is part of the story"; "the writer can pick everything, including
opening and closing"; "For now: creative freedom". Batch plan 6 of 6, the last: it closes the batch. Mode **detailed**:
the LLM contract changes and paid requests.

Since revision 1 (2026-12-20) the writer moved:
- **One write path.** The single plan [write-story-one-tap-part](m4-single-write-story-one-tap-part.md) (review
  "One-tap story" E1 + E2, PR #165) made "write a story" the use case `WriteStory` in `stories/writing/domain`. The
  maker's controller and `OneTapStory` call it.
- **The part `one_tap`.** The same plan moved the one-tap ways and the "Create a story" chooser into a new part
  `one_tap` above `writing`.
- **The format is v5.** One-tap plan 1 took v4 (ADR-0026), so plan 3 makes v5.
- **Round 2's tone texts.** One-tap plan 8 ([modifiers-round-2](m4-one-tap-story-8-modifiers-round-2.md)) revised the
  tone and idea texts.
- **The notes for this plan** in One-tap plans 4, 5 and 8 apply (sections "Notes for the batch "Lighting & looks"").

## Outcome and scope
- **Outcome:**
  - `StoryMaterial` (the `StoryRequestSource` adapter in `writing/data`) reads `LookVocabulary` and adds its entries
    (ids with writer hints, by axis) and each figure's light and glow words to the `StoryRequest` (Decision 1);
  - `stories/writing/data/llm/` asks for and maps the v5 choices (Decision 2), its lighting part in files of its own
    (Decision 8);
  - the instructions carry the defaults per tone and the "creative freedom" rules (Decision 3);
  - the adapter checks look ids with the pure rule `unknownLookIds` in `stories/script` (Decision 4);
  - the change round keeps untouched scenes' looks and transitions byte-equal, and a translation keeps them;
  - `test/eval/story_eval.dart` reports the new counts;
  - `WriteStory`, `StoryMakerController`, the part `one_tap` and the translator need no change for looks.
- **Acceptance:**
  - with a fake gateway and recorded answers, `WriteStory.write` returns a valid v5 script with a look per scene, a
    transition per scene, an opening and a closing, for a maker input and for a one-tap input (the existing parity
    test extended);
  - an answer with an unknown look id gets one repair round. Then the id falls back as the theater does: it is never
    dropped, and the answer record keeps it;
  - an optional light glows only where the answer has a `glow` step;
  - the request stays under the gateway's 20,000-character limit for every eval input and for the largest library
    with candidates (One-tap plan 4's request-size test, with the vocabulary counted before the candidates);
  - the live check on both models stays within 0.40 USD with the counts of Decision 5;
  - `stories/writing`'s hand-written lines are measured at the end and placed by Decision 8.
- **Non-goals:**
  - no new screen or UI for looks (the review of plan 7 of "Story writing" shows the story as written; look editing is
    the story editor's later work);
  - no audience: stories keep the model's default `child` (plan 3) until the easy AI access batch's plan 2 stamps the
    audience the AI was asked under; no effect limits;
  - no rewrite of the sample stories (they migrate; their rewrite in v5 is the `TASKS.md` line after this batch);
  - no change to `WriteStory`'s interface and no new part. The move of "Translate this story" is Decision 8's
    recommendation for later.

## Repository and architecture
- `stories/writing` (7,812 hand-written lines after write-story-one-tap-part; D9's mark: about 8,000):
  - `domain/`: `write_story_use_case.dart` (`WriteStory`: request → writer → sources → draft → store, the change
    round, a late story kept), `story_request.dart` (642 lines: `StoryRequest`, `FigureFacts`, `StoryPlace`,
    `StoryFigure`, `StoryRequestBuild`), `story_request_source.dart` (port), `script_author.dart` (`ScriptAuthor`,
    `estimateCostUsd`, `maxCostUsd`), `story_modifiers.dart` (438 lines, the tones and ideas after round 2,
    `toneMoods`), `story_session.dart`, `library_candidates.dart`;
  - `data/`: `story_material.dart` (`StoryMaterial implements StoryRequestSource`: the libraries, `FigureCatalog`,
    candidates), `openrouter_script_author.dart` (the send-retry-repair loop), `llm/story_llm_format.dart` (298:
    schema, instructions), `llm/story_llm_mapping.dart` (710: answer → script, `mergeChangedScenes` for the change
    round), `llm/story_llm_answer.dart`, `llm/translation_format.dart`;
  - `presentation/writing_providers.dart` (`storyMaterialProvider`, `writeStoryProvider`, `scriptAuthorProvider`).
- `stories/one_tap` (`one_tap → writing, library, stage_sets, script`): `OneTapStory` calls `WriteStory`; nothing
  changes there.
- After plans 2–4:
  - the v5 model, `LookId`, `LookVocabulary` (`stories/script`);
  - `lookVocabularyProvider` (`stories/writing/presentation`, wired in `lib/app` through `appOverrides()`; unwired it
    throws);
  - the figures' `light`/`glow` words through `FigureCatalog.figureMetadata`.
- The effects look per story (`StoryScript.style`) and the end-step rule stay as plan 5 of "Story writing" built them.
  The cast-names sentence of One-tap plan 5 (Decision 8) stays in the instructions.
- `appOverrides()` (`lib/app/app_overrides.dart`) and `test/app/app_overrides_test.dart`. Integration tests start
  through `integration_test/support/start_app.dart`; CI's emulators run with animations off (`DEVICE_SETTLE` before the
  first file).

```mermaid
sequenceDiagram
  participant W as WriteStory (unchanged)
  participant M as StoryMaterial (changed)
  participant V as LookVocabulary (theater, wired)
  participant A as OpenRouterScriptAuthor (changed)
  participant G as AiGateway
  W->>M: request(brief)
  M->>V: entries per axis (ids, writer hints)
  M-->>W: StoryRequest + looks + figures' light and glow words
  W->>A: write(request)
  A->>G: complete (v5 schema, defaults per tone, creative freedom)
  G-->>A: answer with looks, lights, transitions
  A->>A: map to v5, unknownLookIds (stories/script)
  alt unknown ids or invalid
    A->>G: repair round
  end
  A-->>W: AuthoredStory
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Vocabulary in the request | `StoryMaterial` takes `LookVocabulary` as a constructor port (`storyMaterialProvider` watches `lookVocabularyProvider`). It reads it once per request build and puts `LookChoices` (the entries per axis: weathers, seasons, times, mood looks, variants with their effect kind, wash and particle presets) into the `StoryRequest`, with the toolkit's parameter ranges; only text. Each figure's facts (`FigureFacts`) and each library candidate gain their `light` and `glow` words. The vocabulary is counted before the candidates, so the candidates' room shrinks by its size (One-tap plan 4's note). Its text has a cap (about 3,000 characters, tested with the bundled definitions and a doubled set): past the cap, the hints of the later entries are left out, never the ids. `maxCostUsd` counts the cap | The one write path stays one: the maker, one picture one tap, one idea one tap and the change round get looks through the request, so `WriteStory` and `one_tap` don't change (review E2). The definitions stay the single source (plan 4), and a new definition reaches the writer without code (owner: extensibility) | owner, isaqb |
| 2. The answer | Per story: `opening`, `closing` (transition objects). Per scene: `look` (`weather`, `season`, `time`, `timeStrength`, `mood`, `lightSources`, `skyBodies`), `transition`. Steps: `look`, `glow`, `focus`, `light`, `particles` (`custom` with its spec), `wash`, `end`, and stage effects with an optional `variant`. Targets: a role, a figure by its id, a light source by kind and index, or a point. Names and shapes as plan 3's model; asked limits as small as the model allows (never cut an answer: request lower limits than storage, the owner's rule) | One contract with the model of plan 3 | plan 3 |
| 3. Instructions | The defaults per tone from the looks spike (weather, season, time of day, mood look, variants), kept as data beside each tone in `story_modifiers.dart` as round 2 left it (One-tap plan 8's note; `ToneLooks` with the definitions' ids). "The story is king": choose what fits each scene, switch looks or lights off where it serves the story, use `neutral` weather only with a reason. Light sources with a `light` word glow by themselves; `optional` ones glow only when you add a `glow`. Make a thing magical (a glow in a colour or changing colours) when the story makes it magic. Use the toolkit for a moment that needs it, sparingly. Pick the opening, the closing and each transition. At a moonlit night, use a directed moonlight on the scene's focus where it helps. The "unbearably boring" tone uses its mood look and the lame variants (its text as round 2 revised it). The cast-names sentence stays (One-tap plan 5, Decision 8) | The owner's rules of 2026-12-20; the defaults are where the writer starts, not limits | owner |
| 4. Checking ids | A pure rule `unknownLookIds(StoryScript, LookChoices)` in `stories/script/domain` (beside the port): every `LookId` must be in its axis (a variant also of its effect kind); it returns the unknown ones with their paths. The writer's adapter runs it after mapping and lists them as issues for the one repair round (Decision 5 of plan 5, "Story writing"). After that round, a remaining unknown id is kept as written (the theater plays its axis's neutral look) and counted in the answer record. The pure gate (`validateScript`) still checks syntax only. When the easy AI access batch's plan 1 moves the send-retry-repair loop into the gateway (D3, E4), this check is the writer's domain check it passes there | The pure gate can't know the definitions (plan 3, Decision 1). A rule beside the port can be used again by the story editor and by the `.story` import's report of unknown elements (ADR-0026 rule 4), and it keeps `writing` smaller. Never drop AI output | isaqb, owner |
| 5. Live check | At most **0.40 USD** on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed; usage before and after in the execution notes; about 2.4 USD were left on 2026-12-21, with 0.35 reserved for the easy AI access batch). Runs: one story per eval input on both models of the `story` slot; each of the 8 tones once on a base input per model, with round 2's texts; one change round per model. Counts: valid after repair; scenes with a look and a transition; distinct weathers, seasons and times per story; unknown ids before and after repair; glows on optional lights only by a step; toolkit uses and their validity; magic glows; the boring tone's looks; **scenes per story on one-screen inputs without a prompt** (Decision 9). One tightening of the instructions within the budget if a count is poor. The stories are played in the developer player for screenshots in `docs/evaluations/looks.md` ("Written") | Proves the writer end to end; the batch's budget (1.00 USD in all) still fits the key | owner |
| 6. Cost estimate | `estimateCostUsd` counts the larger request (the vocabulary up to its cap and the light words); the eval checks the estimate against the provider's cost per call | Review B7: the gate's `maxCostUsd` must cover every send | review |
| 7. Docs and close-out | `stories.md` ("Writing (part)": the v5 answer, the vocabulary input, `unknownLookIds`, the measured size); ADR-0028 "Looks are data", consequences (the writer reads the vocabulary); `docs/evaluations/looks.md`; `TASKS.md` (the batch's lines ticked; the next steps: the single plan tablet-effects, then this batch's architecture review); `CLAUDE.md` "Batches" (this batch done; next: tablet-effects, then the architecture review of "Lighting & looks", then the batch "Easy AI access & content safety"); `docs/log.md` | Batch pipeline (owner, 2026-12-15): the last plan closes the batch on a `docs/close-lighting-looks` branch | rule |
| 8. Where the code goes (D9) | `writing` had 7,812 hand-written lines; this plan adds roughly 700–900. The lighting part of the LLM format gets files of its own: `writing/data/llm/staging_format.dart` (its schema part and instruction text) and `staging_mapping.dart` (answer → v5 looks, transitions, lighting steps, targets, specs); `story_llm_format.dart` and `story_llm_mapping.dart` only call them. `ToneLooks` sits beside the tones (Decision 3). The request's additions stay in `story_request.dart` unless it passes about 750 lines; then they go to `look_choices.dart`. The id rule goes to `script` (Decision 4). Expected end: about 8,500, past the mark. The close-out measures it and records it in `stories.md` and `TASKS.md`. The planned drop is the easy AI access batch's plan 1: the gateway takes over the writer's and the translator's send-retry-repair loops. If `writing` is still above 8,000 after that plan, the next seam is "Translate this story" (port, use case, adapter, format and screen, about 700 lines) as a part of its own. That is a recommendation for this batch's architecture review | D9 asks for a home for new code past the mark. A part split inside this plan would mix a structural move with the writer's contract change, and the translator's loop changes in the easy AI access batch's plan 1 anyway. The lighting files keep the large mapping file from growing | D9, isaqb |
| 9. More scenes from one picture (owner question Q1, **decided 2026-12-22: yes**) | One sentence in the instructions for a one-screen input without a prompt. It asks for two or three scenes in the same place where the story allows it, for example as time passes (morning to night), so the scene looks and transitions have something to show. The live check still counts scenes per story on those inputs (Decision 5) and reports the count. The owner, 2026-12-22: "let's do as you recommend" (FIRST_DRAFT.md, "Lighting & looks") | Found by One-tap plan 8 (Haiku 5.5: one scene in 6 of 11 one-screen stories without a prompt; [evaluation](../evaluations/story-modifiers.md#scene-counts-plan-4s-note)). It fits this plan, because looks per scene show best across scenes. It changes how long a one-picture story is, which goes beyond the approvals, so it is the owner's call | modifiers-round-2 |

## Tasks
### T1 — Request, vocabulary and the id rule
- Decisions 1, 4 and 8:
  - `stories/script/domain/look_choices.dart` or beside the port (`LookChoices`, `unknownLookIds`), `script.dart`;
  - `writing/domain/story_request.dart` (`StoryRequest.looks`, light and glow words in `FigureFacts` and
    candidates);
  - `writing/data/story_material.dart` (the port in, the cap, the order before candidates);
  - `writing/presentation/writing_providers.dart` (`storyMaterialProvider` reads `lookVocabularyProvider`);
  - unit tests: the rule (every axis, variants by effect kind, paths), the cap, the request size with the largest
    library, and an unwired vocabulary making `WriteStory.write` end as `WriteFailed(failed)`.
- Check: `flutter test test/features/stories/script test/features/stories/writing test/app/app_overrides_test.dart`.

### T2 — The answer and its mapping
- Decisions 2, 3 and 8:
  - `writing/data/llm/staging_format.dart`, `staging_mapping.dart` (new), `story_llm_format.dart`,
    `story_llm_mapping.dart`, `story_llm_answer.dart`, `writing/data/openrouter_script_author.dart` (the id issues
    into the repair round), `writing/domain/story_modifiers.dart` (`ToneLooks`);
  - recorded answers under `test/fixtures/` (one per new feature, one with an unknown id, one with an optional
    light);
  - unit tests: mapping, repair, the change round keeping looks, a translation keeping looks, the cost estimate;
  - the parity test of maker and one tap (`WriteStory`) with looks.
- Check: `flutter test test/features/stories`; `flutter analyze`.

### T3 — Instructions and the live check
- Decisions 3, 5, 6 and 9: the instruction texts, `test/eval/story_eval.dart` (counts), the dry-run test; live runs
  within 0.40 USD; results and screenshots in `docs/evaluations/looks.md` ("Written").
- Check: dry run in CI; live runs within the cap. Stop if: the key's usage would pass the cap.

### T4 — Docs, delivery and the batch close-out
- Decisions 7 and 8 (the measured lines); the developer player plays the written stories. Batch pipeline:
  `/code-review` medium, PR, CI green, merge. Then the close-out on `docs/close-lighting-looks` (a docs-only PR,
  merged once green, without waiting for the owner, owner 2026-12-15).
- Check: OKF validator; boundaries 0; SPDX; the integration suite with the fake gateway in CI (the make-a-story walk of
  plan 7 of "Story writing" and the one-tap tests, through `start_app.dart`).

## Verification
All gates of CLAUDE.md "Build & test"; the writer's unit tests with recorded answers; the live check's counts; Android
integration suite in CI. Owner acceptance (pending, on the owner's device with their key, a few cents): make a story
in each of two tones and watch its looks and lights; make one with "Unbearably boring"; make one with "One picture, one
tap".

## Authority
Repository edits as listed (`stories/script` for the id rule, `stories/writing/**`, tests, fixtures, `test/eval/**`,
docs, `TASKS.md`, `CLAUDE.md` "Batches"). Agreed extension: paid OpenRouter requests, text only, within 0.40 USD on the
owner's key. No new dependency. VCS writes as the batch pipeline describes, including the close-out branch and PR.
Blocking questions: none; Q1 (Decision 9) was answered yes by the owner on 2026-12-22, so its instruction sentence is in
scope.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the writer reads the
definitions only through the `LookVocabulary` port; ids are checked in the writer, not in the pure gate.

Revision 2 (2026-12-21, before the batch runs): adapted to the one write path (`WriteStory`), the part `one_tap`,
format v5, round 2's tone texts and the One-tap plans' notes. Owner question Q1 added (Decision 9). An
`isaqb-software-architect` check in planning mode on the writer through `WriteStory` (2026-12-21) found:
- **G1 (medium), one write path:** the looks enter through the request (`StoryMaterial` and the `StoryRequestSource`
  port), not through `WriteStory` or the callers. The maker, both one-tap ways and the change round then stay on one
  path without a change of their own (Decision 1), and a parity test proves it.
- **G2 (medium), `writing`'s size:** the plan takes it past D9's mark. Its new code goes into lighting files of their
  own, the id rule into `script`, and the size is measured and placed, with the translation as the next seam after the
  easy AI access batch's plan 1 (Decision 8).
- **G3 (low), the id check:** a pure rule beside the port in `script` rather than in the adapter, so the editor and
  the import can use it later (Decision 4). It is the writer's domain check once the gateway owns the repair loop (D3).
- **G4 (low), the request size:** the vocabulary has a cap and is counted before the candidates, and `maxCostUsd`
  includes the cap (Decisions 1, 6).
- **G5 (low), wiring:** an unwired vocabulary fails the write visibly (`WriteFailed`); `appOverrides()` wires it
  (plan 4, review E8).
- **Confirmed:** no new module or part dependency. `writing → script` exists, `one_tap` is untouched, and `stories`
  never imports the theater.

Apart from Decision 9, every change only applies decisions the owner has already approved: the batch's approval of
2026-12-20, the review fixes ("E1–E8 -> fix everything as recommended", 2026-12-21) and the audience decision
(2026-12-21). The rest adapts the plan to delivered code, so the revision is covered by those approvals. Decision 9 is
owner question Q1 and takes effect only with a yes.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.");
revision 2 covered by that approval and the owner's decisions of 2026-12-21 named above, except Q1 (Decision 9).

Revision 3 (2026-12-22): Q1 (Decision 9) decided. The owner, verbatim: "let's do as you recommend" (to "For a story
from one picture with no prompt, should the AI be asked for two or three scenes in the same place? I recommend yes.").
The instruction sentence is in scope; the live check still reports the scene count. Nothing else changed; revision 3
is approved by that answer and the approvals above.

## Execution notes (nonbinding)
- Start 2026-12-22 on `feat/writer-looks` (from `origin/main` 9113922 plus plan 5's closing notes); baseline 0cfd10e →
  9113922 brought plans 2–5 (format v5, ADR-0028, the `looks` part with `LookCatalog` and `TheaterLookVocabulary`
  wired in `appOverrides()`, the light and glow words, the lighting steps), which this plan builds on as planned. No
  pending changes before the first edit. The batch close-out (Decision 7's `CLAUDE.md` "Batches" and `TASKS.md`
  close-out lines, the `docs/close-lighting-looks` branch) is not part of this run: the orchestrator does it after the
  merge (instruction of 2026-12-22).
- T1 done (41c1f01): `script/domain/look_choices.dart` (`LookChoices`, `unknownLookIds`, `UnknownLookId`; an
  axis without entries isn't checked; colours checked against the `glow` variants), `writing/domain/look_choices_text.dart`
  (`describeLookChoices`, cap 3,000), `StoryRequest.looks`, `StoryPlace.lights`, `FigureFacts.light`/`glow`, `ToneLooks`
  beside the tones, `StoryMaterial(looks:, lights:)`, `storyMaterialProvider` reading `lookVocabularyProvider` and the new
  `lightLookupProvider`. Decisions:
  - The looks' text sits in its own file `look_choices_text.dart`, not in `story_request.dart` (reason: the request file
    would pass Decision 8's 750 lines; the name avoids a second `look_choices.dart` beside the script's).
  - Each place lists its screen's light sources (`screenLights` of stage_sets, now exported, through a new
    `lightLookupProvider` that `stageSetFlatsProvider` also uses) as "lamp; window 1 (optional …); window 2" (reason: a
    glow on an optional light or a light source target needs the writer to know them; the same order the stage numbers
    them in).
  - The light and glow tags leave a figure's tag list and get their own words (reason: no doubled text).
  - The section order puts weather, time, mood and season first, so their hints stay within the cap; the shipped set is
    5,390 characters with every hint, so the toolkit's and the variants' hints are left out (their ids are telling).
  - `maxStoryInputCharacters` 14,000 → 12,500 (reason: the instructions grow by the staging part, and instructions plus
    input stay under the gateway's 20,000; the spike's inputs plus the looks still fit; set exactly in T2).
  - Decision 9's sentence goes with the wish, only when there is exactly one own place and no prompt (reason: it applies
    to that input only, and the instructions are the same for every request).
  Check: `flutter test test/features/stories test/app/app_overrides_test.dart` passed (1,118 before the new tests; the
  new ones pass).
- T2 done (7b587a9; the eval's counts in cfecb93): the LLM format 2 (`storyLlmFormatVersion` 1 → 2) with
  `staging_format.dart` (schema parts and the staging instructions) and `staging_mapping.dart` (answer ↔ v5 looks,
  transitions, lighting steps, targets, wash and particle specs); `story_llm_format.dart`, `story_llm_answer.dart`,
  `story_llm_mapping.dart` and `story_llm_instructions.dart` call them; the adapter puts unknown look ids and staging
  hints into the one repair round. Decisions:
  - A transition is an object (`kind`, `pace`, `colour`, `edge`, `toward`) for the story's `opening`/`closing` and
    each scene; an older word answer (`fade`, `cut`, `pan`) still maps (reason: one shape for all three, and old
    recorded answers keep working).
  - The toolkit's specs sit per scene in `washes` and `particles` lists, named, and a step refers to one by name or to
    a preset id (reason: a step stays flat with the same fields; the schema needs no nested spec per step).
  - Steps gain `to` (a second target) and `strength`; a target is a role, a figure id, a light by kind with an
    optional number ("window 2"), `sun`, `moon` or "point x y" (reason: one word the writer already reads in the place
    lines).
  - Unknown look ids and staging hints (a light the place doesn't have, a malformed id) go into the repair round and
    never block: left after it, an unknown id is kept and counted (`an unknown look id (kept)`), a hint is counted
    (`a staging hint left after the repair`) (reason: Decision 4, never drop AI output).
  - In a change round only the answer's own ids count: a scene kept as it was and an unchanged story look aren't the
    writer's to repair (reason: otherwise every change round on such a story would pay for a repair).
  - A change round now sends every staged step and takes the answer's transitions and variants; only steps this app
    can't show (`OpaqueStep`) are held back and put back (reason: the writer reads and writes the whole staging now).
  - The scene weather and time are the scene's `look`; the old "first step of every scene is one weather effect" rule
    is gone; `thunder` and `rainbow` are stage effects now (no longer stage wishes).
  - `maxStoryInputCharacters` 12,500 → 11,300 (reason: the longest instructions, the change-repair task's, are 8,659
    characters; 8,659 + 11,300 ≤ 20,000; the instructions' test checks it).
  - Fixtures `write_staged.json` (every new feature, an optional window lit by a glow step) and
    `write_unknown_look.json` (three unknown ids); `staging_test.dart` covers the mapping, the round trip, the repair
    with and without success, a hint, the change round (untouched scenes identical, own ids only), a translation and
    the cost estimate; the `WriteStory` test runs a maker input and a one-tap input through the real adapter with the
    staged answer (same looks text in both requests); `tool/sample_stories/sample_build.dart` passes the shipped
    vocabulary.
- T3 done (the live check, the commits after this note's predecessor): two rounds on both models of the `story` slot
  (Muse Ember 1.1 and Haiku 5.5, effort low), 18 jobs per model and round: the nine eval inputs (`library-frog` too
  much material before this plan already, so `library-c-de` ran), the eight tones on the room without a prompt and one
  change round. Round 2: 36 of 36 valid, 0 repaired, every scene with a look and a transition, 0 unknown ids before and
  after the repair, the mood look the tone's in 16 of 16 tone stories per model, scenes on the room without a prompt
  Muse 3 each, Haiku 2–3 (avg 2.75). Spend 0.1393 USD of 0.40 (the key's usage 3.5701 → 3.7094 USD, probes included).
  Decisions and adjustments:
  - Anthropic refused the first schema ("The compiled grammar is too large"); probes (one-line prompt, about 0.0004 USD
    each) showed any two of three cuts enough. Chosen: a scene look and a transition as words (`"clear moonlitNight
    soft lightOn:mimi"`, `"iris slow night dreamy"`), a toolkit entry as `{name, preset, settings}` with the settings
    as text ("key value; key value"), and no `to` or `strength` on a together's parts (reason: the lighting steps keep
    their own fields, the words are what the writer reads in the looks list anyway; the T2 note's object forms are
    replaced, an older word transition still maps).
  - The instructions plus the longest input passed the gateway's 20,000: the staging instructions trimmed, the looks
    capped at 2,400 (not about 3,000; the shipped ids alone are 1,164 and every id always goes) and
    `maxStoryInputCharacters` 11,000 (the change task's instructions are 8,995) (reason: G4 plus the gateway's limit).
  - A repair round sends the answer without its unused fields (`compactAnswer`) (reason: Muse's exciting story was
    "too long for a repair round": 8,310 + 7,556 + 7,417).
  - One tightening (Decision 5): Muse wrote story text into `opening`/`closing` (26 of 36 in round 1); the instructions
    now say "the transitions from and into the dark, in transition words (no story text)"; 0 in round 2.
  - The pictures come from the looks lab's answers mode (each scene's look on the demo meadow, 35 pictures, two
    montages), not a play of the stories: the developer player has no stage sets (a follow-up in `TASKS.md`). On an own
    emulator clone (API 34, swiftshader, animations off), deleted afterwards; its captures are upside down, flipped with
    `sips`.
- T4 done (docs): `looks.md` "Written" (tables of both rounds, the scene counts, cost, two pictures, results JSON under
  `looks/written/`), `stories.md` "Writing (part)" (the request's looks and lights, format 2, the look id rule, the
  measured size), ADR-0028 consequences, `docs/log.md`, `TASKS.md` (the plan's line ticked, three follow-ups: Haiku's
  `day` as a transition colour, the player without stage sets, `writing`'s size for the review). D9: `writing` has
  9,763 lines in `.dart` files (8,074 at the start by the same count; the plan's 7,812 counted differently); the
  recommendation stays the easy AI access batch's plan 1 and then "Translate this story" as a part.
- Gates before the review (on 353870d): pub get, `fetch_assets.py --check`, build_runner (no diff), format, analyze,
  `flutter test` (3,725 passed, 20 skipped), boundaries, SPDX, licences, docs validator (2 known warnings).
- `/code-review` at medium on the branch: 8 findings, all confirmed and fixed (the commit after this note):
  (1) a story with only hints or unknown ids was lost when its repair failed or came back worse: it is now kept and
  the reason counted; (2) a together's lighting part lost `to`/`strength` (the T3 schema): a change round sends such a
  part as a step of its own before the group (a look change stays in it, it takes time), the instructions say so;
  (3) a change round rebuilt the opening, closing, story look and a changed scene's transition and look from words,
  losing an iris point and unknown fields: kept when the words read the same; (4) a look's `lightOn` naming no role
  blocked the story: now a hint; (5) a written "neutral day" look in a change round fell back to the old look: only
  an answer without a look does (`identical` to `SceneLook.plain`); (6) a staged answer with a blank opening was read
  as an older one: staged when any staging key is present; (7) light words outside the theater's kinds were offered
  under their own name, which the stage never matches: they are `otherLight`, numbered as the stage numbers them;
  (8) settings beside a preset don't play (the preset's values do): the instructions ask for a preset or settings,
  a mix is counted, and the fixtures' particle entry has no preset. The instructions are now 8,995 characters at most.
- After the review fixes: format, analyze, boundaries, SPDX and the docs validator pass; the full `flutter test` passed
  (3,732, 20 skipped). Own emulator clone `kt_writer_looks` deleted, its APK and `build/app` removed, the eval outputs
  under `build/eval/writer-looks*` removed (the results are in `docs/evaluations/looks/written/`). Next: push
  `feat/writer-looks` and open the PR (intent noted before the remote write).
- Pushed `feat/writer-looks` at e9f58e9; PR https://github.com/AlSherif/kritzel-theater/pull/177 (CI run 51035644956,
  Platform run 51035644967). Not merged here: the orchestrator watches CI, merges and does the batch close-out.
- Done: merged as PR #177 (3e1d103); CI and Platform green on e9f58e9. Not to be resumed.
