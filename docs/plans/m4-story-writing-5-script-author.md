---
type: Plan
title: "M4 · Story writing · 5/11 · The writer: ScriptAuthor and the LLM format"
description: "Creates the part stories/writing with the ScriptAuthor port (write a story, change it in a round) and its OpenRouter adapter through ai_access: the story spike's LLM format moved from test/eval into writing/data (review B8), with a together group, effect kinds, format v3 entrances, the modifiers of plan 3, the family's own lines kept word for word, the asked per-field limits; flow c with one retry on an output-cap stop and one repair round, the cost estimate covering every send of one tap (review B7, ADR-0016 amendment); a new model slot story (Muse Ember 1.1 at low, Haiku 5.5 fallback); the input built from the chosen stage sets and figures by their metadata, text only; the change round keeps untouched scenes; a table-ownership test for stories.sqlite (review C8). No screen yet (plan 7). The story's language is a writer input (owner, 2026-12-19). Live check within 0.40 USD on the owner's key."
tags: [plan, stories, writing, ai, llm-format, ai_access, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: script-author
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 5/11 · The writer: ScriptAuthor and the LLM format

Ticket: none. TASKS.md, M4: "`ScriptAuthor` port + LLM adapter" (decided 2026-12-18, [evaluation](../evaluations/story-generation.md)),
"The story model receives all metadata", "Story inputs", "Roles from the prompt" (the writer's half), "Story type a
(first)" (the writer's half), "Per-field length limits for AI output" (the asked limits); review B7 and B8
([Story spike review](../evaluations/architecture-review-story-spike.md)) and C8
([Story foundations review](../evaluations/architecture-review-story-foundations.md)). Batch plan 5 of 11, after
plans 3 (modifiers) and 4 (format v3). Mode **detailed**: a new AI port and paid requests, a new model slot, an
`ai_access` ADR amendment, a contract (the LLM format) moved into the app.

## Outcome and scope
- **Outcome:** `lib/features/stories/writing/` with `domain/` (`ScriptAuthor` port, `StoryRequest`, `ChangeRequest`,
  `AuthoredStory`, `AuthorProblem`, the input builder's pure rules, own-lines parsing, the modifier list from plan 3,
  the change-round merge that keeps untouched scenes) and `data/` (`OpenRouterScriptAuthor` over `AiGateway`, the LLM
  format: schema via `PortableSchema`, prompt texts, parser via `AnswerReader`, mapping to `StoryScript` v3);
  `presentation/` only providers (`scriptAuthorProvider`, `storyRequestBuilderProvider`). `AiModelSlot.story` with its
  default and recommended models; the AI settings show the slot. `test/eval/story_eval.dart` runs the app's adapter;
  the test copy of the format is deleted.
- **Acceptance:** with a fake gateway (recorded answers of the story spike and plan 3), `write` returns a valid script
  for each recorded input; an output-cap stop is retried once; an invalid script gets one repair round, then
  `AuthorProblem.invalid`; a change round returns the changed scenes and keeps every untouched `Scene.id` byte-equal;
  own lines appear word for word; the cost passed to `ensureAiSend` covers first send, retry and repair; the live
  check writes and changes a story on both models within the budget.
- **Non-goals:** no prompt screen, review or save flow (plan 7); no dictation (plan 6); no story types b and c
  (library-wide pre-selection), no translation (next batch, with versions); no new stage sets from pictures (plan 7
  decides how a picture becomes a stage set before writing).

## Repository and architecture
- Prototype: `test/eval/story_format.dart` (952 lines: stored and asked limits, the answer schema, mapping to the
  script), `story_eval.dart`, `story_inputs.dart`, `story_models.json`; it imports `ai_access` internals (B8).
- `ai_access`: `AiGateway.complete` (structured completion per slot), `AiModelSlot {vision}`
  (`ai_access/domain/ai_request.dart`), `assets/ai_access/models.json` (default, recommended, reasoning per slot),
  `ensureAiSend(context, slot:, maxCostUsd:)` (`presentation/ensure_ai_consent.dart`), `AiSendNotice`,
  `PortableSchema`, `AnswerReader`, per-field stored limits in the output check (ADR-0016 amendments), the model
  picker per slot in `ai_settings_screen.dart`. The precedent of an AI port with its adapter in the consumer:
  `stories/stage_sets` `StageSetAnalyzer` + `data/ai/openrouter_stage_set_analyzer.dart`, `stage_set_request.dart`.
- Inputs: `FigureCatalog` (figures, metadata, character links), `StageSetLibrary` (stage sets, screens, placed figures
  with stage roles, title, setting, tags), `Story` and `StoryBrief` (plan 4).
- `stories.sqlite` tables are declared in `stage_sets/data/stories_database.dart`; owners on the module page (C8).

```mermaid
sequenceDiagram
  participant UI as prompt screen (plan 7)
  participant B as StoryRequestBuilder (writing/domain, new)
  participant A as OpenRouterScriptAuthor (writing/data, new)
  participant G as AiGateway (ai_access)
  participant V as validateScript (stories/script)
  UI->>B: brief + chosen stage sets and figures
  B-->>UI: StoryRequest (text only) + cost estimate for 3 sends
  UI->>A: write(request) after ensureAiSend
  A->>G: complete(slot story, LLM schema)
  G-->>A: answer (or output-cap stop: retry once)
  A->>V: map to StoryScript v3, validate
  alt invalid
    A->>G: repair round with the issues
  end
  A-->>UI: AuthoredStory (script, title, outline, roles taken from the background)
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Port | `abstract interface class ScriptAuthor { Future<AuthoredStory> write(StoryRequest r); Future<AuthoredStory> change(StoryRequest r, StoryScript current, List<ChangeRequest> changes); double estimateCostUsd(StoryRequest r, {bool change}); }`; failures as `AuthorProblem` (sealed: `ai(AiProblem)`, `invalid(List<ScriptIssue>)`, `ownLinesLost`); `ChangeRequest(SceneId? scene, String text)` (null = the whole story) | Flow c with a change round (decided 2026-12-18); ADR-0005: port in the consumer, adapter in its `data/` | spike |
| 2. LLM format | From `story_format.dart`, into `writing/data/llm/`: `together` groups instead of `withPrevious`; effect kinds and stage wishes as v2; entrances with size and up/down (v3); places are the chosen stage sets' screens by id (the app maps them to `ScreenRef`s; a place it doesn't know is an `AuthorProblem.invalid`) or "paper"; every place and figure keeps its id with its name in follow-up requests; asked limits as `maxLength` (title 40, role name 30, outline summary 200, narration 160, dialogue 120, stage wish 160), stored limits as in `stories/script`; a schema version constant | B8; the decided format (evaluation, question 10) | review, spike |
| 3. Input (text only) | Per chosen stage set: title, setting, tags, screens in path order, placed figures with stage role, "makes sounds", name, description, tags; per figure (chosen or placed): name, default role, what it is, description, size class, character link (`sameAs`) from `FigureCatalog`; the brief's prompt, tone, genre, seed instructions (plan 3's list) and own lines; never images, never ids of drawings beyond the opaque ones the answer must echo; the request stays under the gateway's 20,000-character limit or the builder reports `tooMuch` (the UI asks to pick fewer) | Story inputs decision 2026-12-18; privacy rules unchanged | spike, CLAUDE.md |
| 4. Own lines (simple script mode) | `parseOwnLines(text)`: lines `Name: text` (or `Erzähler:`/`Narrator:` for the narrator) become fixed lines; the instructions ask the model to keep them word for word and add only staging; after mapping, each own line must appear verbatim and in order (else one repair round, then `ownLinesLost`) | FIRST_DRAFT Q10 | owner |
| 5. Retry, repair, cost (B7) | One retry on an output-cap stop (finish reason length), one repair round with the issue list; `estimateCostUsd` returns the cost of first send + retry + repair (three sends at the slot model's price and the request's size); ADR-0016 amendment: "a consumer's `maxCostUsd` covers every send one tap causes" | Review B7 | review |
| 6. Model slot | `AiModelSlot.story` ("Stories"), default `meta/muse-ember-1.1` at `low`, recommended Muse Ember 1.1 (free variant first if listed), `anthropic/claude-haiku-5.5` at `low` as fallback, in `assets/ai_access/models.json`; the AI settings list it (l10n) | Decided 2026-12-18 | spike |
| 7. Change round | The answer holds only the changed scenes (by `Scene.id`) plus the new outline; the app merges: untouched scenes are kept as they were (byte-equal), changed ones replaced, new ones inserted where the outline puts them, removed ones dropped; the merged script is validated (repair as Decision 5) | "the app itself keeps the untouched scenes" (2026-12-18) | spike |
| 8. Roles from the prompt | The answer may cast a placed figure whose stage role is fixed; `AuthoredStory.takenFromBackground` lists those figures so the review asks before it takes them out of the background (plan 7) | Decided 2026-12-18 | spike |
| 9. Table ownership (C8) | `test/architecture/stories_tables_test.dart`: the table getters and companions of `library`'s tables appear only in `stories/library/data/`, the stage set tables only in `stories/stage_sets/data/` (plus the database file); a later part adds its line with its first table | Review C8 | review |
| 10. Eval | `test/eval/story_eval.dart` builds requests with the app's builder and sends through `OpenRouterScriptAuthor` (as `ai_scan_eval.dart` does); `story_format.dart` is deleted; the developer player reads the format from `writing/data` (a debug tool may import it) | B8 | review |
| 11. Live budget | At most **0.40 USD** on the owner's key (owner, 2026-12-19: the new key's 4.00 USD split over the batch) (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed): write and change one story per eval input on both models, own lines once, one German story asked from English inputs; stop at the cap and report what is left | Enough to prove the adapter end to end | owner |
| 12. Story language | `StoryRequest.language` (`de` or `en`, chosen by the family; plan 7 defaults it to the app language): the instructions ask for every text in that language whatever the language of the inputs (figure names stay as the family wrote them), and the `AuthoredStory` carries it into `Story.language` | Owner, 2026-12-19: the family picks the story's language when making a story | owner |

## Owner's answers (revision 2)
- Budget **0.40 USD** (was 0.50). Stop at the cap and report.
- The story's language is an input of the request (Decision 12); "Translate this story" comes with the next batch.
- System marks are never part of the request (plan 4, Decision 7).

## Tasks
### T1 — `writing` part and domain
- Paths: `lib/features/stories/writing/{writing.dart,domain/…}`, `architecture-rules.json` (the part exists now), the
  module page's level-2 diagram (`writing` solid), unit tests in `test/features/stories/writing/`.
- Decisions 1, 3, 4, 7, 8. Check: unit tests for the builder (limits, `tooMuch`), own-lines parsing (German and
  English labels, narrator), merge (kept, replaced, inserted, removed), taken-from-background detection.

### T2 — Model slot
- Paths: `lib/features/ai_access/domain/ai_request.dart`, `assets/ai_access/models.json`, AI settings l10n and widget
  tests (phone and tablet), `ai_access` tests that enumerate slots.
- Check: `flutter test test/features/ai_access`.

### T3 — LLM format and adapter
- Decisions 2, 5. Paths: `lib/features/stories/writing/data/**`, providers in `writing/presentation/`, adapter tests
  with a fake gateway on recorded answers (copy the needed ones from `docs/evaluations/story-generation/` and
  `story-modifiers/` into `test/fixtures/stories/llm/`), ADR-0016 amendment.
- Check: adapter tests (valid, cap retry, repair, `ownLinesLost`, unknown place, cost estimate = three sends).
- Stop if: an answer field has no home in format v3 (report it; no silent drop: "never cut or drop AI output").

### T4 — C8 and B8
- Decisions 9, 10. Paths: `test/architecture/stories_tables_test.dart`, `test/eval/**`, `tool/story_player*`.
- Check: `flutter test test/architecture test/eval` (dry runs).

### T5 — Live check (paid)
- Decision 11. Record the key's usage before and after and each story's validity in the execution notes; no answers
  with real names are committed beyond what the story spike already committed.

### T6 — Docs and delivery
- ADR-0016 amendment (B7), ADR-0005 note (the second AI port of `stories`), ADR-0018 amendment (`writing` built);
  `stories.md` ("Writing (part)", level 2, tables test), `ai_access.md` (slot `story`), architecture §5 rows, §8 AI
  access (cost per tap), §12 ("story request", "change round", "own lines"); `TASKS.md` lines; `docs/log.md`.
- Batch pipeline: branch `feat/script-author`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/speech-recognition`.

## Verification
All gates of CLAUDE.md "Build & test"; the adapter and merge tests; the live check (T5) as evidence of the real
models; Android integration suite in CI (AI settings flow). Owner acceptance: none here (plan 7 shows stories).

## Authority
Repository edits as listed, including `lib/features/ai_access` (slot only) and `assets/ai_access/models.json`; paid
requests within 0.40 USD on the owner's key. No new dependency. VCS writes as the batch pipeline describes. Blocking
questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
