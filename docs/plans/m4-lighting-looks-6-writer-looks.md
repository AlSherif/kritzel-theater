---
type: Plan
title: "M4 · Lighting & looks · 6/6 · The writer stages looks and lights"
description: "The writer (ScriptAuthor and its LLM format in stories/writing) writes format v4: per scene a weather (neutral only with a reason), a season, a time of day with its strength and a mood look chosen from the theater's definitions through the LookVocabulary port; light sources on or off, glows on any figure (magic, a colour or changing colours; optional lights only when it says so), focus, directed light, particles, the effect toolkit (colour wash, custom particles) and effect variants; the opening, the closing and every scene transition; starting from the looks spike's defaults per tone, with 'creative freedom' (the story is king). The input carries each figure's light and glow words. Ids are checked against the vocabulary (one repair round). Live check within 0.40 USD on the owner's key. The batch's close-out."
tags: [plan, stories, writing, ai, llm-format, lighting, looks, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T12:00:00Z }
contract_version: 3
plan_id: writer-looks
milestone: M4
batch: "Lighting & looks"
revision: 1
mode: detailed
baseline: de8cf59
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

## Outcome and scope
- **Outcome:** `stories/writing/data/llm/` asks for and maps the v4 choices (Decision 2); `StoryRequestBuilder` adds
  the vocabulary's entries (ids with writer hints, by axis) and each figure's light and glow words to the input; the
  instructions carry the defaults per tone and the "creative freedom" rules; the mapping checks look ids against the
  vocabulary; the change round keeps untouched scenes' looks byte-equal; `test/eval/story_eval.dart` reports the new
  counts.
- **Acceptance:** with a fake gateway and recorded answers, `write` returns a valid v4 script with a look per scene,
  a transition per scene, an opening and a closing; an answer with an unknown look id gets one repair round, then the
  id falls back as the theater does (never dropped: the answer record keeps it); an optional light glows only where
  the answer has a `glow` step; the request stays under the gateway's 20,000-character limit for every eval input; the
  live check on both models within 0.40 USD with the counts of Decision 5.
- **Non-goals:** no new screen or UI for looks (the review of plan 7 of "Story writing" shows the story as written;
  look editing is the story editor's later work), no audience setting (before the beta) and no effect limits; no
  rewrite of the sample stories (plan 11 of "Story writing" stored them in v3; they migrate; a rewrite with looks is a
  `TASKS.md` line in the batch "One-tap story").

## Repository and architecture
- After plan 5 of "Story writing": `stories/writing/domain/` (`ScriptAuthor`, `StoryRequest`, `StoryRequestBuilder`,
  the modifier list with `toneMoods`, `mergeChangedScenes`), `writing/data/llm/` (schema via `PortableSchema`, prompt
  texts, parser via `AnswerReader`, mapping to the script, asked and stored limits), `writing/data/
  openrouter_script_author.dart`; `writing/presentation/` providers; `test/eval/story_eval.dart`, `story_inputs.dart`,
  `story_models.json`, the dry-run tests.
- After plans 2–4: `LookVocabulary` with `lookVocabularyProvider` (wired in `lib/app`), `LookId`, the v4 steps; the
  figures' `light`/`glow` words through `FigureCatalog.figureMetadata`.
- The effects look per story (`StoryScript.style`) and the end-step rule stay as plan 5 of "Story writing" built them.

```mermaid
sequenceDiagram
  participant B as StoryRequestBuilder (changed)
  participant V as LookVocabulary (theater, wired)
  participant A as OpenRouterScriptAuthor (changed)
  participant G as AiGateway
  B->>V: entries per axis (ids, writer hints)
  B-->>A: request + vocabulary + figures' light and glow words
  A->>G: complete (v4 schema, defaults per tone, creative freedom)
  G-->>A: answer with looks, lights, transitions
  A->>A: map to v4, check ids against the vocabulary
  alt unknown ids or invalid
    A->>G: repair round
  end
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Vocabulary in the request | The builder reads `lookVocabularyProvider` once per request and lists per axis the ids with their one-sentence writer hints (weathers, seasons, times, mood looks, variants with their effect kind, wash and particle presets); the toolkit's parameter schema with its ranges; only text | The definitions stay the single source (plan 4); a new definition reaches the writer without code (owner: extensibility) | owner, isaqb |
| 2. The answer | Per story: `opening`, `closing` (transition objects); per scene: `look` (`weather`, `season`, `time`, `timeStrength`, `mood`, `lightSources`, `skyBodies`), `transition`; steps `look`, `glow`, `focus`, `light`, `particles` (`custom` with its spec), `wash`, `end`, stage effects with an optional `variant`; targets as a role, a figure by its id, a light source by kind and index, or a point; names and shapes as plan 3's model, asked limits as small as the model allows (never cut an answer: request lower limits than storage, owner's rule) | One contract with the model of plan 3 | plan 3 |
| 3. Instructions | The defaults per tone from the looks spike (weather, season, time of day, mood look, variants); "the story is king": choose what fits each scene, switch looks or lights off where it serves the story, use `neutral` weather only with a reason; light sources with a `light` word glow by themselves, `optional` ones only when you add a `glow`; make a thing magical (a glow in a colour or changing colours) when the story makes it magic; use the toolkit for a moment that needs it, sparingly; pick the opening, the closing and each transition; at a moonlit night a directed moonlight on the scene's focus where it helps; the "unbearably boring" tone uses its mood look and the lame variants (its instruction text was revised in plan 7 of "Story writing") | The owner's 2026-12-20 rules; the defaults are where the writer starts, not limits | owner |
| 4. Checking ids | After mapping, every `LookId` must be in the vocabulary of its axis (a variant also of its effect kind); unknown ones are listed as issues for the one repair round (Decision 5 of plan 5, "Story writing"); after it, a remaining unknown id is kept as written (the theater plays its axis's neutral look) and counted in the answer record | The pure validation can't know the definitions (plan 3 Decision 1); never drop AI output | isaqb, owner |
| 5. Live check | At most **0.40 USD** on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed; usage before and after in the execution notes): one story per eval input on both models of the `story` slot, plus each of the 8 tones once on a base input per model, plus one change round per model; counts: valid after repair, scenes with a look and transition, distinct weathers, seasons and times per story, unknown ids before and after repair, glows on optional lights only by a step, toolkit uses and their validity, magic glows, the boring tone's looks; one tightening of the instructions within the budget if a count is poor; the stories played in the developer player for screenshots in `docs/evaluations/looks.md` ("Written") | Proves the writer end to end; the batch's budget (1.00 USD in all) | owner |
| 6. Cost estimate | `estimateCostUsd` counts the larger request (vocabulary and light words); the eval checks the estimate against the provider's cost per call | Review B7: the gate's `maxCostUsd` must cover every send | review |
| 7. Docs and close-out | `stories.md` ("Writing (part)": the v4 answer, the vocabulary input), the "Looks are data" ADR's consequences (the writer reads the vocabulary), `docs/evaluations/looks.md`, `TASKS.md` (the batch's lines ticked, the next batch "One-tap story"), `CLAUDE.md` "Batches" (this batch done, next: its architecture review, then "One-tap story"), `docs/log.md` | Batch pipeline (owner, 2026-12-15): the last plan closes the batch on a `docs/close-lighting-looks` branch | rule |

## Tasks
### T1 — Request, answer and mapping
- Decisions 1, 2 and 4: `stories/writing/domain/**` (builder input, issues for unknown ids), `writing/data/llm/**`
  (schema, prompt texts, parser, mapping), `writing/data/openrouter_script_author.dart`, recorded answers under
  `test/fixtures/` (one per new feature, one with an unknown id, one with an optional light), unit tests (mapping,
  repair, the change round keeping looks, the request size per eval input, the cost estimate).
- Check: `flutter test test/features/stories/writing`; `flutter analyze`.

### T2 — Instructions and the live check
- Decisions 3, 5 and 6: the prompt texts, `test/eval/story_eval.dart` (counts), the dry-run test; live runs within
  0.40 USD; results and screenshots in `docs/evaluations/looks.md` ("Written").
- Check: dry run in CI; live runs within the cap. Stop if: the key's usage would pass the cap.

### T3 — Docs, delivery and the batch close-out
- Decision 7; the developer player plays the written stories. Batch pipeline: `/code-review` medium, PR, CI green,
  merge; then the close-out on `docs/close-lighting-looks` (docs-only PR merged once green, without waiting for the
  owner, owner 2026-12-15).
- Check: OKF validator; boundaries 0; SPDX; the integration suite with the fake gateway (the make-a-story walk of
  plan 7, "Story writing") in CI.

## Verification
All gates of CLAUDE.md "Build & test"; the writer's unit tests with recorded answers; the live check's counts; Android
integration suite in CI. Owner acceptance (pending, on the owner's device with their key, a few cents): make a story
in each of two tones and watch its looks and lights; one with "Unbearably boring".

## Authority
Repository edits as listed (`stories/writing/**`, tests, fixtures, `test/eval/**`, docs, `TASKS.md`, `CLAUDE.md`
"Batches"). Agreed extension: paid OpenRouter requests, text only, within 0.40 USD on the owner's key. No new
dependency. VCS writes as the batch pipeline describes, including the close-out branch and PR. Blocking questions:
none.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the writer reads the
definitions only through the `LookVocabulary` port; ids are checked in the writer, not in the pure gate.

Approved by the owner 2026-12-20 ("The rest you got right, go ahead, make the plans and implement as planned.").
