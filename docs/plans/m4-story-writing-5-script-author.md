---
type: Plan
title: "M4 · Story writing · 5/11 · The writer: ScriptAuthor and the LLM format"
description: "Creates the part stories/writing with the ScriptAuthor port (write a story, change it in a round) and its OpenRouter adapter through ai_access: the story spike's LLM format moved from test/eval into writing/data (review B8), with a together group, effect kinds, format v3 entrances, the modifiers of plan 3, the family's own lines kept word for word, the asked per-field limits; flow c with one retry on an output-cap stop and one repair round, the cost estimate covering every send of one tap (review B7, ADR-0016 amendment); a new model slot story (Muse Ember 1.1 at low, Haiku 5.5 fallback); the input built from the chosen stage sets and figures by their metadata, text only; the change round keeps untouched scenes; a table-ownership test for stories.sqlite (review C8). No screen yet (plan 7). The story's language is a writer input (owner, 2026-12-19). Revision 3 (owner, 2026-12-19): the writer picks the look (paper or crayon) per story from the drawings' style and technique tags, a stage setting (automatic, always paper, always crayon) overrides it at play time, and when weather or a light stops in the middle of a scene the answer writes an explicit end step. Live check within 0.40 USD on the owner's key. Revision 4 (owner, 2026-12-19, after the story modifiers spike): the modifier list grows to 8 tones, 7 genres (ballad, a rhyming heroic tale) and 21 story seeds, each with its own instruction text (drafts for the new ones, checked live); every scene starts with a weather or light step from today's kinds, its default from the mood, \"no weather\" only with a good reason; live budget 0.70 USD."
tags: [plan, stories, writing, ai, llm-format, ai_access, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T23:50:00Z }
contract_version: 3
plan_id: script-author
milestone: M4
batch: "Story writing"
revision: 4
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
| 11. Live budget | At most **0.70 USD** on the owner's key (owner, 2026-12-19: the new key's 4.00 USD split over the batch; revision 4 adds the 0.30 USD plan 3 left unspent, for the new modifiers' check) (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)"`, never printed): write and change one story per eval input on both models, own lines once, one German story asked from English inputs; each new tone, genre and seed of Decision 16 once per model on a base input (validity, the mood picked, reads as intended); stop at the cap and report what is left | Enough to prove the adapter end to end | owner |
| 12. Story language | `StoryRequest.language` (`de` or `en`, chosen by the family; plan 7 defaults it to the app language): the instructions ask for every text in that language whatever the language of the inputs (figure names stay as the family wrote them), and the `AuthoredStory` carries it into `Story.language` | Owner, 2026-12-19: the family picks the story's language when making a story | owner |
| 13. Look per story | The LLM format asks for `look` (`paper` or `crayon`) once per story; the input carries each chosen drawing's `style` and `technique` tags (read through `drawings`' public entry; if `FigureCatalog` doesn't expose them yet, one narrow read is added there and documented on the module page); the instructions say: match the drawings (crayon, pencil or felt-tip drawings → `crayon`; paint, collage, mixed or unknown → `paper`) unless the brief asks otherwise; the answer's choice becomes `StoryScript.style`; a missing or unknown value maps to `paper` and is kept in the answer record (never dropped) | Owner, 2026-12-19: "allow both the ai can choose based on it'S available info"; the field exists since format v2 (`StoryStyle {paper, crayon}`) | owner |
| 14. Look override | A stage setting **Effects look**: automatic (default: the story's `style`), always paper, always crayon; stored with the theater's stage settings (`theater.effectsLook`, next to `theater.cue` and `theater.caption` in `stage_preferences.dart`), shown in the settings hub's stage section (German and English), read when a show starts (the effective style = the setting unless automatic, else `StoryScript.style`); the story itself is never changed; widget tests at phone and tablet sizes, portrait and landscape | Owner: "Allow a single setting to override it either way."; play-time only, so a shared story keeps its author's choice | owner |
| 15. End steps | The instructions state the lasting rule of format v2 (night, day, light, rain, wind, clouds, snow last until an end step, a replacement or the scene end) and ask for an explicit `end` step for that kind wherever the story says weather or a light stops in the middle of a scene ("the rain stops", "der Regen hört auf"); an adapter test maps such an answer to a `StageEffectEnd` at that point; the live check counts scenes whose text says something stops without an end step and reports them (one tightening of the instructions within the budget if any remain) | The owner saw rain go on after "the rain stops" (2026-12-19; a developer-player overlay bug, fixed separately); the stage itself must be told | owner |
| 16. Modifier list (rev. 4) | The working default in `writing/domain` (ids stored in the brief, plan 4): **tones (8)** `funny`, `exciting` (the revised text), `calm`, `spooky`, `sadHopeful`, `serious`, `dreamy`, `unbearablyBoring` ("Unbearably boring" / "Unerträglich langweilig", a fun choice); **genres (7)** `fairyTale`, `rhyme`, `slapstick`, `detective`, `fable`, `musical`, `ballad` ("Ballad" / "Ballade": a rhyming heroic tale with a brave deed, child-friendly); **seeds (21)** the spike's ten, the owner's `rescue`, `fightTheDragon`, `thatsMine` ("That's mine!"), `defense` ("Defense!"), `attack` ("Attack!") and `spellGoesWrong`, `swapped`, `treasureMap`, `somethingEscapes`, `bigSecret`, `unexpectedVisitor`. Each label maps to its own English instruction text sent as the spike measured (`Tone (how the story feels): <label>. <instruction>` …); the measured texts are taken as they are ([story modifiers](../evaluations/story-modifiers.md)), the new entries get drafts in their style (German and English labels; dark themes child-friendly: a dragon fight without harm, attack and defense as playful contests). Tone → `StoryMood` by the spike's table; `dreamy` → calm, `unbearablyBoring` → calm (checked live). The list stays open (a second modifiers spike refines the texts later) | Owner, 2026-12-19: keep many so families choose their favourites; a label is more than a word | owner |
| 17. Weather per scene (rev. 4) | The instructions ask every scene to start with one weather or light step from today's kinds (day, night, clouds, rain, snow, wind), its default from the story mood (calm → night or clouds at bedtime, cheerful → day, exciting → wind or clouds, spookyButKind → night); a scene without one ("no weather", the later `neutral`) only with a good reason. The live check counts scenes without a weather or light step. The family setting "Weather looks: automatic / off" is not part of this plan: it lands with format v4 and the per-scene weather looks (lighting spike, revision 3), as today's weather steps are events the lines name; "off" removes only the weather tints, rain and snow stay (owner, 2026-12-19: "only the tints, rain and snow stay.") | Owner, 2026-12-19: "Every scene should probably have a weather"; "by default the ai should not set [no weather] unless it has a good reason" | owner |

## Owner's answers (revision 2)
- Budget **0.40 USD** (was 0.50). Stop at the cap and report.
- The story's language is an input of the request (Decision 12); "Translate this story" comes with the next batch.
- System marks are never part of the request (plan 4, Decision 7).

## Owner's answers (revision 3)
The owner's answers to the effects spike's look questions and the rain bug, 2026-12-19 (FIRST_DRAFT.md, "Effects,
lighting and cut-outs"; approved by the owner 2026-12-19, coordinator's proposal, owner: "2.yes" / "Either way it
should suffice"):
- "1.allow both the ai can choose based on it'S available info? Allow a single setting to override it either way."
  → Decisions 13 (the writer picks `paper` or `crayon` per story from the drawings' tags) and 14 (the stage setting
  automatic, always paper, always crayon, read at play time). Reason for the setting's home: the look is how the
  theater plays a story, like the other stage settings; the story keeps its own choice.
- The rain that didn't stop → Decision 15 (an explicit end step when weather stops mid-scene). Reason: the stage
  ends lasting effects only at the scene end or on an end step, so the writer must say so.
- The budget stays at 0.40 USD; the new glows, light sources and focus steps are not part of this plan (lighting
  spike, then format v4 in the next batch).

## Owner's answers (revision 4)
The owner's answers to the [story modifiers spike](../evaluations/story-modifiers.md), 2026-12-19 (FIRST_DRAFT.md,
"Story modifiers"; approved by the owner 2026-12-19), verbatim:

> "2. slapstick sounds fun 1. is serious different from stories without modifier? actually i would tend to keep as
> many as possible customer can chose their favorites. let's one that is called boring, btw. the moods are what the
> user sees, internally they could add to the prompt wiht more than a word right? But if that has not been done we
> can explore it later again. for now keep serious and dream and also add "unbearably boring" as a fun choice. Story
> ideas to add: "rescue", "fight the dragon", "that's mine!" "Defense!", "Attack!" . let's try to add interesting
> things that might make for surprising or compelling stories, the very basic stories may not be that interesting so
> let's spice it up and stay open to add more. We can add another spike later to evaluate again, also with refined
> prompts per idea and maybe even per moode (for story generation). For the moods it would be good to define a set of
> effects or tweaks to all effects. simplest would be weather. Every scene should probably have a weather: cloude
> turns everything a bit gray, foggy create some gray fog effect if possible, sunny add light, brightness, golden
> shimmer and mor color depth etc. if we can'T do it now add it as another effect spike, but I think we still have
> one? add it there maybe. rhyme is a great iaddition for type btw. maybe we can add ballad as a type, that's a type
> that tries to rhyme but also tells a story, possibly heroic. Let's keep evolving."

> "1. change ballad to be a rhyming heroic tale. 2. weather: there can be a weather type which does not change
> anything, this is good to have as an option, not sure what to call it. maybe just weather:none or average. it should
> be an option for users who don't want to have to many effects, what do you think? i think by default the ai should
> not set it unless it has a good reason, but it might be good to have at least"

- → Decision 16 (the list: 8 tones, 7 genres, 21 seeds, each with its own instruction text; drafts for the new
  ones). Reason: the owner keeps every modifier that reads clearly and adds fun and compelling ones.
- → Decision 17 (every scene starts with a weather or light step, "no weather" only with a reason). Reason: the
  per-scene weather looks come with the lighting spike and format v4; until then today's kinds carry the mood.
- → Decision 11: budget 0.70 USD (0.40 plus the 0.30 USD plan 3 left unspent) for the new entries' live check.
- Not here: the weather looks (sunny, cloudy, foggy) and the setting "Weather looks: automatic / off" (format v4,
  lighting spike revision 3); the second modifiers spike (`TASKS.md`).

## Tasks
### T1 — `writing` part and domain
- Paths: `lib/features/stories/writing/{writing.dart,domain/…}`, `architecture-rules.json` (the part exists now), the
  module page's level-2 diagram (`writing` solid), unit tests in `test/features/stories/writing/`.
- Decisions 1, 3, 4, 7, 8, 13 (the drawings' style and technique tags in the input), 16 (the modifier list with
  labels, instruction texts and the tone → mood table). Check: a test that every modifier has an id, both labels and
  an instruction, and every tone a mood; unit tests for the
  builder (limits, `tooMuch`, the tags of every chosen drawing), own-lines parsing (German and English labels,
  narrator), merge (kept, replaced, inserted, removed), taken-from-background detection.

### T2 — Model slot
- Paths: `lib/features/ai_access/domain/ai_request.dart`, `assets/ai_access/models.json`, AI settings l10n and widget
  tests (phone and tablet), `ai_access` tests that enumerate slots.
- Check: `flutter test test/features/ai_access`.

### T3 — LLM format and adapter
- Decisions 2, 5, 13 (`look`), 15 (end steps), 16 (the modifiers in the request), 17 (a weather or light step per scene). Paths: `lib/features/stories/writing/data/**`, providers in `writing/presentation/`, adapter tests
  with a fake gateway on recorded answers (copy the needed ones from `docs/evaluations/story-generation/` and
  `story-modifiers/` into `test/fixtures/stories/llm/`), ADR-0016 amendment.
- Check: adapter tests (valid, cap retry, repair, `ownLinesLost`, unknown place, cost estimate = three sends, `look`
  mapped to `StoryScript.style` with `paper` for a missing value, an `end` for rain mid-scene mapped to a
  `StageEffectEnd` at that point, the instructions state the end-step rule).
- Stop if: an answer field has no home in format v3 (report it; no silent drop: "never cut or drop AI output").

### T4 — C8 and B8
- Decisions 9, 10. Paths: `test/architecture/stories_tables_test.dart`, `test/eval/**`, `tool/story_player*`.
- Check: `flutter test test/architecture test/eval` (dry runs).

### T4b — Look override (Decision 14)
- Paths: the theater's stage settings (store, provider, the settings hub's stage section), where a show starts and
  reads `StoryScript.style`, `lib/core/l10n/app_en.arb` and `app_de.arb`, widget tests at phone and tablet sizes
  (portrait and landscape), the settings integration test's finders if they change.
- Check: unit test of the effective style (automatic, paper, crayon over a paper and a crayon story); widget tests.

### T5 — Live check (paid)
- Decision 11. Record the key's usage before and after, each story's validity, its `look`, the scenes where
  something stops without an end step (Decision 15) and the scenes without a weather or light step (Decision 17),
  and per new modifier its validity, the mood picked and whether it reads as intended, in the execution notes; no answers with real names are committed
  beyond what the story spike already committed.

### T6 — Docs and delivery
- ADR-0016 amendment (B7), ADR-0005 note (the second AI port of `stories`), ADR-0018 amendment (`writing` built);
  `stories.md` ("Writing (part)", level 2, tables test), `theater.md` (the effects look setting), `ai_access.md` (slot `story`), architecture §5 rows, §8 AI
  access (cost per tap), §12 ("story request", "change round", "own lines"); `TASKS.md` lines; `docs/log.md`.
- Batch pipeline: branch `feat/script-author`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/speech-recognition`.

## Verification
All gates of CLAUDE.md "Build & test"; the adapter and merge tests; the live check (T5) as evidence of the real
models; Android integration suite in CI (AI settings flow). Owner acceptance: none here (plan 7 shows stories).

## Authority
Repository edits as listed, including `lib/features/ai_access` (slot only), `assets/ai_access/models.json` and the
theater's stage settings and show start (Decision 14 only); a narrow read of the drawings' tags in `drawings`' public
entry if missing (Decision 13); paid
requests within 0.70 USD on the owner's key. No new dependency. VCS writes as the batch pipeline describes. Blocking
questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Revision 3 — the owner's answers of 2026-12-19 on the effects spike's looks and the rain bug (FIRST_DRAFT.md, "Effects, lighting and cut-outs"): Decisions 13–15, T4b; listed under "Owner's answers (revision 3)".

Revision 4 — the owner's answers of 2026-12-19 on the story modifiers spike (FIRST_DRAFT.md, "Story modifiers"): Decisions 16 and 17, Decision 11's budget; listed under "Owner's answers (revision 4)".

Approved by the owner 2026-12-19 (revision 2): "1. ok 2.picture is okay. I approve as proposed".
Approved by the owner 2026-12-19 (revision 3; coordinator's proposal, owner: "2.yes" / "Either way it should suffice").
Approved by the owner 2026-12-19 (revision 4): the owner's answers quoted under "Owner's answers (revision 4)" (via the coordinator).

## Execution notes (nonbinding)
- Start 2026-12-19, baseline c6e61ec, branch `feat/script-author` from `origin/main` 681cfd1 (plans 1–4 merged as PRs
  #116, #120, #121, #122), with plan 4's notes and `Done` commits on top; worktree clean before the first edit.
  Adjustments to what plans 1–4 delivered: the script is the part `stories/script`; `TagSet` lives in `resources`;
  domain files are checked by their import closure (plan 2), so `writing/domain` imports no other module (failures
  as its own `AuthorAiProblem`, mapped to `AiProblem` outside the domain, as `stage_sets` does); the brief is plan 4's
  `StoryBrief` (stage sets, figures, own lines, modifier ids). The lighting spike (PR #124) brings weather looks with
  format v4; until then the writer's rule is Decision 17 as written.
- T1 done (66aea2b): `lib/features/stories/writing/` with `writing.dart` and `domain/`: `ScriptAuthor`,
  `AuthoredStory`, `AuthorProblem` (sealed: `AuthorAiFailed(AuthorAiProblem)`, `AuthorInvalid(issues, problems)`,
  `AuthorOwnLinesLost`), `ChangeRequest`, `OutlineEntry`; `StoryRequest` with `buildStoryRequest` (`StoryRequestReady`
  / `StoryRequestTooMuch`), `FigureFacts`, `StoryPlace` (`p1` …), `StoryFigure` (`f1` …), the input text and its
  narrowed form, `suggestedLook`, `figuresTakenFromBackground`; `parseOwnLines`/`lostOwnLines`; the modifier list
  (8 tones, 7 genres, 21 seeds, `toneMoods`); `mergeChangedScenes`/`rolesOf`. Decisions: (1) `estimateCostUsd` is
  async and nullable (`Future<double?>`), as the gateway's estimate is; (2) `change` takes an optional `title` so the
  writer can keep the story's title; (3) the request's ids are opaque aliases (`p1`, `f1`) mapped back by the request,
  shorter and safer for the model than 32-hex ids, and never library ids; (4) the builder takes the brief
  (`StoryBrief`, plan 4) plus the stage sets and `FigureFacts` (pure; the catalog read is in `data/`); (5) no
  character link in the input: `FigureFinding.sameAs` is reserved and unfilled, nothing to send yet; (6) the modifier
  labels are data next to their instructions (as the plan's check asks); plan 7 shows them; (7) `PlacedFigureId` added
  to the `stage_sets` entry's exports (the domain names it). Module page level-2 diagram: `writing` solid. Checks:
  writing tests 23 passed, analyze clean, boundaries 0 (4 parts in `stories`), SPDX.
- T2 done: `AiModelSlot.story` (text in, structured answer out: `fits` needs structured outputs only), default
  `meta/muse-ember-1.1`, recommended `:free`, Muse Ember 1.1, Haiku 5.5, reasoning `low` for all three
  (`models.json`); the AI settings show the slot ("Stories" / "Geschichten") with a price per story from
  `typicalStoryRequest` (12,000 characters in, 3,500 tokens out: the spike's medians), `typicalRequestOf(slot)` for
  the picker's order. Tests: the slot's defaults, fits, typical request; the settings' finders scoped per slot card
  (two cards show the same default now), plus the story card's model and price; `ai_settings_test` (integration)
  scoped the same way and checks the story card. Checks: `flutter test test/features/ai_access` 210 passed, analyze
  clean.
- T3 done: `writing/data/llm/` (format: schema with together groups and `end`, scene ids, places
  and figures by the request's ids, story-level `look` and `mood`, fade/cut/pan only; the
  instructions with the end-step rule and the weather/light step per scene; reader; mapping to
  format v3 and back for the change round), `OpenRouterScriptAuthor` (one retry on
  `AiInvalidOutput`, one repair round, own lines word for word, `ArgumentError` of a too long
  follow-up → `AuthorInvalid`, estimate = 3 × the first request's max), `StoryMaterial` (brief →
  request from `FigureCatalog` and `StageSetLibrary`), `scriptAuthorProvider` and
  `storyMaterialProvider` in `writing/presentation`. Decisions: (8) retry on any `AiInvalidOutput`:
  the gateway reports a cut-off answer and an unreadable one the same way, an `ai_access` change
  to tell them apart is out of scope; (9) the estimate is three times the first request's
  maximum: the repair's extra input is far below one full output cap; (10) the test answers are
  written by hand in the new format (`test/fixtures/stories/llm/`, synthetic): the spike's
  records are in the old shape; (11) a chosen figure gone from the library is left out of the
  request, a placed one stays; (12) `placedStartScale` exported by `stage_sets.dart` (a pure
  domain function) for the facts' start scale; (13) a change round still checks the family's
  own lines (the caller passes a brief without lines the family dropped); (14) a missing or
  unknown look plays paper and is counted as a need, the tone's mood wins over the answer's
  (both kept in the answer). Checks: `flutter test test/features/stories/writing` 35 passed,
  analyze clean, boundaries 0, SPDX 0.
- T4 done: C8 guard `test/architecture/stories_tables_test.dart` (table getters, companions and
  row classes only in their part's `data/`, the database files excepted; with a self-test).
  B8: `test/eval/story_format.dart` deleted; `story_eval.dart` builds the app's request
  (`buildStoryRequest`; the spike's inputs become stage sets with plate bases and placed
  figures, and figure facts) and writes through `OpenRouterScriptAuthor` on a recording
  gateway (budget, sends, answers), with the live check's counts (`sceneChecks`: lines that
  stop weather without an end step, scenes without a weather or light step) into
  `build/eval/script-author/` (not committed); `story_eval_test.dart` gains
  `KRITZEL_WRITER_MODIFIERS`, `…_LANGUAGE`, `…_OWN_LINES`; the dry run checks every prompt
  (316 with the modifier runs and the app's list) against the limits and for opaque ids only,
  and runs a write, a repair and a change round on a fake OpenRouter. Decisions: (15) the
  spike's committed records stay readable through a frozen reader
  (`test/eval/story_spike_records.dart`: the old answer shape, for the developer player's
  bundle, the effects inventory and the modifiers' signals): they can't be re-read in the new
  shape; (16) `maxStoryInputCharacters` 14,000 (was 12,000): the longest instructions are about
  5,000 characters, the spike's inputs 2,000 to 7,100; the whole library (14,500) is reported as
  too much (the family picks fewer); (17) the prototype's mapping tests are replaced by the
  app's (`story_llm_format_test.dart`: the end-step cases of the spike's dry run). The developer
  player needs no change (it loads the storage format). Checks: `flutter test
  test/features/stories/writing test/eval test/architecture` passed (65, 5 skipped live runs),
  analyze clean.
- T4b done: `EffectsLook {automatic, paper, crayon}` with `styleFor(story)` in
  `theater/stage/domain/stage_style.dart`; `StagePreferences.effectsLook()/setEffectsLook`
  (`theater.effectsLook`, default automatic, reads never fail); the stage settings show a third
  choice group "How do the effects look?" / "Wie sehen die Effekte aus?" (as the story says,
  paper cut-outs, crayon; l10n de/en); `TheaterScreen` reads it with the cue and caption (a
  constructor override for tests) and, once the stage has loaded and before the show starts,
  calls `TheaterGame.useStyle` (loads the crayon light shader when needed, drops it for paper);
  the story is never changed. `TheaterProbe.effectsStyle` (tests only). Tests: preferences
  (default, stored, unknown, unavailable), the effective style over both story styles, the
  settings at phone and tablet sizes portrait and landscape (en, de) with the look tiles, the
  saved look shown, the theater screen with four story/look combinations; the speaker cues
  integration test picks "Crayon" and waits for crayon effects on the sample show. Checks:
  `flutter test test/features/theater/stage` 209 passed, analyze clean.
- T5 start: key usage before the live check 0.9431 USD (cap 0.70 → stop by 1.6431); outputs to
  `build/eval/script-author/` (not committed).
- T5 run 1 (write and change, one prompt per input, both models at `low`): 32 of 32 jobs valid
  (16 written, 16 changed; one repair, Muse on path-invite; no retry); library-frog not sent
  (14,510 characters, too much material, as decided); change rounds kept every untouched scene
  identical (4 with an untouched scene, 0 changed); looks: crayon for the crayon drawings,
  paper for the painted owl (both models); 0.0529 USD. Found: Haiku's meadow storm says "Der
  Regen hört auf" after a new `day` without an end step (write and change), and two Haiku
  scenes without a weather step (animals-party, cat-hearts scene 2); Muse's "the rain stops" at
  the start of a new scene was a false count (the check now counts only weather playing in the
  scene). One tightening (Decision 15): "write an end step right at that line: a new day or
  light does not stop rain …", "the first step of every scene is one effect step …, weather
  from an earlier scene does not carry over". Run 2 (the three prompts again, both models):
  6 of 6 valid, no missing end, no scene without weather (Haiku now ends the rain); 0.0108 USD.
- T5 runs 3–6 (each new modifier once per model on room-box; the 11 new seeds without a prompt,
  as a family that gave none; own lines; a German story from English inputs): 32 of 32 valid,
  no retry, no repair. Read as intended: `unbearablyBoring` (both: flat, repetitive, "Wie
  langweilig", mood calm), `dreamy` (both: soft magic, a glowing star, calm), `ballad` (both
  rhyme in couplets), rescue, fightTheDragon (a friendly dragon, mood exciting), thatsMine
  (both quarrel and share), defense (the wind), attack (kind: pillow and tickle attack),
  spellGoesWrong (the box grows, said backwards), swapped, treasureMap, somethingEscapes,
  bigSecret, unexpectedVisitor; the kids' rules held in every one. Own lines
  ("Lina: Was ist denn in der Kiste?", "Erzähler: Und dann wurde es ganz still.") kept word for
  word and in order by both. owl-branch (English inputs) asked in German: both wrote German.
  Left: 3 of 38 scenes in runs 2–6 without a weather step (Muse ballad scene 4, Haiku rescue
  scene 2) and one missing end (Haiku defense, "the wind is gone"); not tightened again (the
  plan's one tightening is used; the theater ends every effect at the next scene).
- T5 spend: key usage 0.9431 → 1.0477 USD = 0.105 USD of the 0.70 USD cap (runs 0.0529 +
  0.0108 + 0.0097 + 0.0303 + 0.0029 + 0.0024).
- Decision 18: the asked limits (title 40, name 30, …) sit in the instructions, not the schema
  (`PortableSchema` has no `maxLength`); the stored limits are checked after reading.
- Decision 19: the writer is not offered the curtain transition (the stage plays fade, cut and
  pan; one fewer choice to get wrong).
- Decision 20: the spike's signal script (`story_signals`) is not run on the new runner's output;
  it stays on the spike's frozen records, the new runner reports its own checks.
- T6: docs done (stories.md "Writing (part)", theater.md, ai_access.md, architecture §5/§8/§9/§12,
  ADR-0005/0016/0018 amendments, TASKS.md, log); OKF validator conformant (2 tolerated warnings).
- Code review (`/code-review` medium, 6 findings): fixed 5: two new scenes with the same
  number both kept (answer order, outline by first unused number); a change round keeps a
  role's voice unless the answer's voice word differs (`voiceWordOf`); sizes go out over the
  figure a role plays in the scene, as the mapping reads them; every `AuthorProblem` after an
  answer carries the last answer, cost and sends (`AuthorOwnLinesLost` the valid story; the
  owner's "never drop AI output"); `StoryMaterial` reads each screen's plate (its drawing's title
  and look). Not changed (contract, documented on `change`): a change round checks the
  request's own lines; a family changing one of its own lines changes the brief first (plan
  prompt-screen).
- Gates on the final state: dart format (0 changed), flutter analyze clean, flutter test 2,392
  passed (5 skipped: the paid live runs), check_boundaries 0, check_spdx 0, check_licenses
  (MIT, BSD, Apache only), build_runner current, OKF validator conformant. origin/main had no
  new commits (no rebase needed). Intent: push `feat/script-author` and open the PR.
- PR #125 opened (https://github.com/AlSherif/kritzel-theater/pull/125, head b4d5731); it then
  conflicted with main (the cut-out fix, PR #123, merged meanwhile) in architecture.md §5 and
  docs/log.md: origin/main merged in (no force push on a pushed branch), both sides kept (main's
  `drawings` row, this branch's `stories` row; both log entries). Merged state: format, analyze,
  boundaries, SPDX, OKF clean; flutter test 2,422 passed, 5 skipped. Intent: push the merge.
- Runs on 7b33317 (the merge with the cut-out fix): CI 50551885900 success, Platform
  50551885897 failure (one Android shard: Maven Central 429, infrastructure), CLA 50551883906
  success. Main then took the lighting spike (PR #124, de8cf59): merged origin/main in (conflict
  only in docs/log.md, both entries kept) and applied the lighting spike's Done line on top.
  Quick gates rerun before the push; intent: push for a fresh run.
- Runs on 83f7d84 (the merge with the lighting spike): CI 50556387394, Platform 50556387343,
  CLA 50556387552, all green.
- Merged PR #125 with a merge commit (0b4c708, `--match-head-commit 83f7d84`); the remote branch
  was deleted on merge, the local one deleted with `-D` after checking that it held nothing
  beyond `origin/main`; the next plan's branch `feat/speech-recognition` starts from `origin/main`.
- Done: delivered 2026-12-20 as PR #125 (merge 0b4c708); the owner's device check of the effects
  look setting is open, the writer's screens come with plan prompt-screen. Not to be resumed.
