---
type: Plan
title: "M4 · Story spike · 3/4 · Story generation spike"
description: "Answers the open questions of story generation before the rest of M4 is planned: scene vs stage set, background behaviour, story inputs, the generation flow (one call per story with a change round, outline first, scene by scene), change requests, manual fine adjustment, characters and roles, per-field lengths and the script format the M4 change needs. A prototype story writer runs real requests on stage sets made from the six real photos (text only, within the rest of the test key), measures quality, cost and time, and a developer-only player shows the results on the real stage. Ends with the architecture check of the stories seam and a stop for the owner's decisions."
tags: [plan, stories, story_script, ai, spike, evaluation, architecture, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T20:00:00Z }
contract_version: 3
plan_id: story-generation-spike
milestone: M4
batch: "Story spike"
revision: 2
mode: detailed
baseline: 2f1355f
---
# M4 · Story spike · 3/4 · Story generation spike

Ticket: none. TASKS.md, M4: "**Spike, first in M4, gate before planning the rest of M4**" (questions in FIRST_DRAFT.md,
"Scenes and AI scan output"), "**With the M4 spike, before the rest of M4 is planned**" (the `stories` seam), "**With the
first M4 spike:** characters, roles and transformations", "Research: may story generation change a figure's role",
and the measuring half of "Per-field length limits for AI output". Owner's decisions for this spike (2026-12-17, M4
planning): the requests use **the rest of the test key** (about 2.13 USD), and the executor asks for a new key if that
looks too little; the owner sees the stories **played on the real stage** through a developer-only player. Batch plan
3 of 4. Mode **detailed**: real paid requests, new evaluation tooling and the decisions that shape all of M4.

Revision 2 (owner, 2026-12-17, after the [architecture review of the batch "AI scan"](../evaluations/architecture-review-ai-scan.md)):
the prototype writer uses plan 2's shared AI helpers and per-field limits (A5, A3) instead of a third copy; question 9
sets the story fields' stored and asked limits on that mechanism. The review's A6, A9, A10 and A14 join the `stories`
seam check (Decision 10): each gets a proposed fix there, carried out in the rest of M4.

## Outcome and scope
- **Outcome:** `docs/evaluations/story-generation.md` answers each question below with evidence, a recommendation and
  what the owner must decide; the generated stories are committed and play on the real stage on a simulator, an
  emulator or the owner's phone through a developer entry that the shipped app does not contain; the architecture
  check of the `stories` seam is done; the run stops for the owner's decisions (Decision 9).
- **Questions to answer** (FIRST_DRAFT.md "Spike, first in M4" and the TASKS.md lines above):
  1. **Scene and stage set:** one stage set screen = one scene (today), or a scene across several screens or stage
     sets? Is a stage set tied to one background? What follows for the scan output (one stage set per image as the
     start)?
  2. **Background behaviour:** scrolling (looped tile, wide image) and later transformations (day → night, weather):
     what the stories actually ask for, and what the format must hold.
  3. **Story inputs:** a stage set; backgrounds and figures; one or more photos (via the AI scan) → a story of one or
     more scenes. Which input shapes give good stories, and what metadata matters (names, roles, descriptions, tags,
     size class, orientation, stage set title, setting, description).
  4. **Generation flow**, side by side: (a) scene by scene; (b) outline first (with a scene overview for approval), then
     scenes; (c) outline and all scenes in one call. Starting point unless another is technically better: one call per
     story, the family reviews all scenes, one call per round of change requests for the whole story that regenerates
     only the changed scenes.
  5. **Change requests:** collected while reviewing scene by scene, carried out in one batch: does the model keep the
     unchanged scenes stable, and honour the requests?
  6. **Manual fine adjustment** (dragging places, nudging timings) next to the AI adjustment in v1: needed, given the
     measured placement and timing quality?
  7. **Characters, roles and transformations:** figure / character ("these figures are the same being": `sameAs`, by
     hand, or the same name) / role (the script's cast member). Where the character link lives (`drawings`, between
     figures), whether a role may change its figure between scenes (frog → prince), scene transitions that show it,
     and whether stage set figures need an actor or character id.
  8. **Role changes from the prompt:** may generation change a figure's role (a fixed tree that speaks)? Builds on
     the default roles and "Roles from the prompt".
  9. **Per-field lengths:** measured lengths of narration, dialogue lines, captions, titles, outline texts; proposed
     limits per field (the asked limit in the schema and a larger stored limit, per the never-cut rule).
  10. **The format the M4 script format change needs:** a scene referring to a stage set instead of a copied backdrop
      (with a snapshot for `.story` export), the cast cap, a placement scale, vertical directions, multi-tile loops,
      action effects, speaker-cue style per story (the TASKS.md "M4 script format change" line): which of these the
      generated stories actually needed, and a proposed LLM format (schema) for the `ScriptAuthor` port.
  11. **Models:** quality, cost and time per scene for 3–5 text models (the default story model to propose, a cheaper
      or free option if one qualifies), with reasoning effort where it helps, as plan ai-scan-contract did.
- **Non-goals:** no story UI in the app (prompt screen, review, editor come in the rest of M4); no change to the
  shipped app's behaviour, formats or schema; no `ScriptAuthor` in `lib/` yet (the prototype lives in `test/eval/`
  and the developer entry); no images sent (story requests are text only); no voice work (plan 4).

## Repository and architecture
- Script model: `lib/features/story_script/` (`StoryScript`, `Scene`, `CastMember`, `Placement`, timeline steps,
  `ScriptLimits`: 1–6 scenes, at most 4 cast members, 30–90 s; `validateScript` → `ValidScript`); storage and `.story`
  codec in `stories/data/story_storage_codec.dart`; ADR-0003 (the story model is the central contract; the LLM format
  is its own serializer).
- Stage sets: `stories/domain/stage_set.dart`, `buildStageSetShow` in `stage_set_show.dart` (a stage set as a playable
  script), "try on stage" (`try_on_stage_screen.dart`), stage set drafts from images (plan stage-set-drafts),
  `stage_set_analysis.dart` (title, setting, description, tags).
- Figures and metadata: `drawings` barrel (figures, descriptions, tags, size class, orientation, default roles).
- AI: `ai_access` (`AiGateway`/`PolicyGateway`: consent, key, kid-safe preamble, `data_collection: deny`, the 500
  grapheme output check, reasoning effort per model from config); the scan evaluation `test/eval/ai_scan_eval_test.dart`
  and `ai_scan_eval.dart` are the pattern (env-driven, budget cap, raw answers committed, cost from the response).
- Real photos: `test/fixtures/drawings/real/` with `expected.json`, recorded scan answers in
  `docs/evaluations/ai-scan/`, the offline pipeline that turns them into cut-outs (`ai_cut_assist_eval_test.dart`).

```mermaid
flowchart LR
  P["six real photos + recorded scan answers"] --> C["offline cut + stage set drafts (existing code)"]
  C --> I["story inputs: stage sets, figures, metadata as text (new, test/eval)"]
  Pr["family-like prompts (new)"] --> W
  I --> W["prototype story writer: flows a, b, c + change round (new, test/eval)"]
  W -- "text only, data_collection deny" --> G[["ai_access gateway → OpenRouter"]]
  W --> V["validateScript (existing) + repair round"]
  V --> R["docs/evaluations/story-generation.md + committed scripts (new)"]
  V --> D["developer player: plays a script on the real stage (new, not in the shipped app)"]
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Inputs | Stage sets built offline from the six photos with the default model's recorded scan answers (one stage set per photo, plus one or two with several screens), the figures' and stage sets' metadata as text; plus at least one "prompt only" and one "photos without stage set" case | Reuses what M3 built; no new image requests | owner, repo |
| 2 | Prompts | About 2–3 family-like prompts per input (plot, mood, exact lines, a role change, a "same being" case), written in German and English; recorded with the results | Covers questions 3, 7 and 8 without inflating cost | — |
| 3 | Requests | Through the real `ai_access` gateway (same policy, preamble, `data_collection: deny`) with the eval key, text only; JSON schema in the request like the scan (portable schema, placeholders, asked limits lower than stored limits); `finish_reason: length` and provider errors recorded, never cut | Measures what the app will really send | ADR-0005, owner (never cut) |
| 4 | Models | 3–5 text models chosen from OpenRouter's live list at spike time: the scan's default `meta/muse-ember-1.1`, `anthropic/claude-haiku-5.5`, one stronger model, and a free or very cheap one if its data policy fits (the scan evaluation's rules for free models); reasoning effort tried where the model supports it | Same approach as plan ai-scan-contract; the story default is proposed, the owner confirms | owner (M3) |
| 5 | Budget | At most the rest of the test key (about 2.13 USD); the eval's budget env caps it; adapt the request plan as results come in (drop models that clearly fail). If the remaining questions need more, **stop and ask the owner for a new key** with an estimate | Owner's decision 2026-12-17 | owner |
| 6 | Key handling | Key in `~/.config/kritzel-eval/openrouter.key`, read only inside the command (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat …)"`); never printed, logged or written anywhere | As in M3 | owner (M3) |
| 7 | Script target | The prototype maps the model's answer to today's `StoryScript` and validates it; what doesn't fit today's format (more than 4 cast, scale, vertical ways, loops, effects, a role changing figure) is played the nearest valid way and recorded as a format need (question 10). One repair round on an invalid answer, then recorded as a failure | Plays on today's stage without a format change; the gaps become the M4 format change's input | ADR-0003 |
| 8 | Developer player | A separate entry point (e.g. `flutter run -t <dev entry>`) that the app's `lib/main.dart` doesn't import and the release build doesn't contain, with no assets added to the shipped app; it builds the six photos' figures and stage sets the same way the eval does (or loads them from a folder the eval writes) and plays a chosen committed script through the existing theater; runs on the iOS simulator, an Android emulator and a device connected to the owner's Mac. It follows the precedent of `tool/marionette_main.dart` (a debug entry point outside `lib/`, run with `flutter run -t tool/…`; fixture photos fed in the way the usability review did); how the owner starts it is documented in the evaluation ("How to watch the stories") | Owner wants to judge the stories as a show; keeping it out of the app keeps the hard rules and the release clean | owner |
| 9 | End of the spike | **Stop for the owner** with: the answers and recommendations, the proposed default story model, the proposed flow (and whether the outline step is offered), the format needs list for the M4 format change, the characters/roles proposal, the per-field limits, and the architecture result (Decision 10). The owner's answers are recorded in this plan and in FIRST_DRAFT.md; they are the input for planning the rest of M4 | TASKS.md: the spike is the gate | TASKS.md |
| 10 | `stories` seam | After the measurements, an architecture check with `isaqb-software-architect` (in planning mode inside this plan: it writes only the evaluation's architecture section and a proposed ADR text, no code): should stage sets (editor, tab, `stage_set*` tables) become a `stage` module that `stories` uses, and/or `.story` sharing its own module, given what generation needs (question 1 and 10)? A new top-level module and moved data ownership are the owner's decision at the stop. The check also proposes fixes for the review's A6 (`stories` sees the whole `DrawingLibrary` port: a narrow read port for other modules), A9 (stage set draft rules and the size-class mapping in `stories/presentation` → domain), A10 (AI tags as `TagSet` in `drawings` but `category:word` strings in `stories`: one form) and A14 (the scan contract carries stage set fields), placed in the rest of M4 | TASKS.md, architecture §11, review | TASKS.md, review |

## Tasks
### T1 — Inputs offline
- Behavior: Decision 1; a test-side builder that turns each photo's recorded answers into figures (cut-outs on white
  with metadata) and stage set drafts, and writes them where the developer player can use them (local `build/eval/`,
  not committed; real photo derivatives stay local).
- Paths: `test/eval/story_*` (new), shared helpers under `test/support/` if needed.
- Check: a dry-run test (no network) that builds all inputs and the request texts; runs in `flutter test`.

### T2 — Prototype writer and evaluation runner
- Behavior: Decisions 2–5, 7; flows a, b, c and a change round with a few concrete change requests per story; records
  per request: model, effort, flow, input, prompt, tokens, cost, time, validity before and after repair, lengths per
  field; raw answers committed under `docs/evaluations/story-generation/`; the mapped scripts committed as JSON (the
  storage codec's form) so the player can load them.
- Paths: `test/eval/story_eval*.dart`, `test/eval/story_models.json`, `docs/evaluations/story-generation/`. The
  request is built with `ai_access`'s shared helpers (portable schema builder, answer reading, failure mapping, per-field
  limits from plan 2); no own copies.
- Check: the dry-run test passes without a key; the real run is skipped without the key (like the scan eval).

### T3 — Real runs
- Behavior: Decisions 3–6; start with a small round (one input, all models, flow c) to tune prompts and schema, then
  widen within the budget; stop and ask for a new key if the remaining questions can't be answered within it.
- Check: the totals in the report match the summed costs; the key appears in no file (`git grep` for its prefix).

### T4 — Developer player
- Behavior: Decision 8; "How to watch the stories" in the evaluation, with the exact commands for the iPhone
  simulator, an Android emulator and a connected phone.
- Check: the player plays at least one script per flow on the iPhone simulator and an Android emulator (screenshots
  in `build/`, not committed); `flutter analyze` and the boundary check clean; the release build's entry and assets are
  unchanged (`git diff` of `pubspec.yaml` assets and `lib/main.dart` empty).

### T5 — Report and architecture check
- Behavior: `docs/evaluations/story-generation.md` (type Evaluation): method, per-question findings with evidence,
  per-model and per-flow tables (validity, quality notes, cost, time per scene), the format needs list, per-field
  length table, characters/roles proposal, recommendations; Decision 10's architecture section and proposed ADR text;
  the list of owner decisions. Link it from `docs/evaluations/index.md`.
- Check: OKF validator conformant.

### T6 — Stop for the owner, then close
- Behavior: Decision 9. After the owner's answers: record them (this plan's execution notes, FIRST_DRAFT.md "Scenes and
  AI scan output" or a new dated section), write the accepted ADR(s) if any, update TASKS.md (spike lines ticked, the
  M4 lines adjusted to the decisions, new lines for what the decisions add), `docs/log.md`; the batch pipeline
  (branch `feat/story-generation-spike`, `/code-review` medium, PR, CI green).
- Close-out onto the next plan's branch `feat/personal-voice` (plan 5, added by the owner on 2026-12-17), as the batch
  pipeline describes.

## Verification
Dry-run tests in `flutter test`; the real run's totals; the player on the iPhone simulator and an Android emulator;
all gates; CI green. Owner acceptance: watching a few stories on their phone with the developer player, and the
decisions at the stop.

## Authority
Repository edits and local checks as listed; **agreed external extension:** paid OpenRouter requests with the owner's
test key, text only, within the rest of its credit (about 2.13 USD), stop and ask for more; local simulators,
emulators and a connected device. VCS writes as the batch pipeline describes. No installs beyond what the Flutter
toolchain already has. Blocking questions: none.

## Review
Revision 1 — budget and the developer player decided by the owner on 2026-12-17; submitted for approval with the batch.

Revision 2 (2026-12-17) — uses plan 2's helpers (A3, A5) and takes A6, A9, A10 and A14 into the seam check.

Revision 1 approved by the owner on 2026-12-17 (the batch of four; plan 4 in parallel; the paid story requests on the rest of the test key and public downloads for the voice research).

## Execution notes (nonbinding)
- Start 2026-12-17 in the worktree `kritzel-theater-next`, branch `feat/story-generation-spike` from `main` b3bf88f (plans 1, 2 and 4 merged: PRs #94, #96, plan 4 research only; plan 2's two closing notes commits carried); files changed before the first edit: none. Key credit at start: 2.1348 USD left (usage 2.8652 of 5).
- Adjustments to what plans 1, 2 and 4 delivered: the writer uses `PortableSchema`, `AnswerReader`, `checkRequestLimits` and the per-field `fieldLimits` from plan 2 (`ai_access` barrel); the transport (`RecordingClient`, `evalModels`) is reused from `ai_scan_eval.dart`; recorded scan answers live under `docs/evaluations/ai-scan/meta-muse-ember-1.1-minimal/` (the drawings parts layout from plan 1 is used for the imports). Only the `vision` slot exists in `ai_access`: the eval sends text-only requests on it and sets the model per run (a text slot for stories is a finding, not added).
- T1 done: `test/eval/story_inputs.dart` builds nine inputs from the recorded answers without network: one stage set per photo (live = actors and movable figures, placed by the `originalPlace` rule; fixed ones painted into the plate), a three-screen path (animals → cat → owl, ways right), the whole library ("prompt only") and two photos without a stage set with a hand-set character link (big sister = the girl). Decision: inputs come from the findings (names, roles, boxes) rather than from cut-outs, so the dry run needs no cutting; the developer player cuts the figures (T4). 19 prompts (de/en) with their change requests.
- T2 done: `test/eval/story_format.dart` (LLM format: schemas for flows a, b, c, change and repair; instructions; mapping to today's `StoryScript` with format needs; field lengths), `story_eval.dart` (runner, raw answers, storage-format scripts, merged `results.json`), `story_eval_test.dart` (real run, skipped without the key), `story_models.json`, dry run `story_eval_dry_run_test.dart` (4 tests pass: inputs, request limits, mapping, the runner on a fake OpenRouter with all flows, a repair and a change round). Decisions: flow b = outline call, then one call for all scenes of the approved outline; the change round returns the whole story (so stability of untouched scenes can be measured); follow-up requests (scenes, change, repair) send only the places and figures the story uses. Finding: the gateway's 20,000-character text limit is passed by flow a's later scenes on the library input (about 15,000 characters of input).
- T3 done: five rounds on the key: probe (room-box, flow c, 6 models, 0.034 USD), flow c on all 19 prompts × 6 models (0.814), flows a and b on 5 non-library prompts × 3 models (0.170), the change round on the 10 prompts with requests × 3 models (0.130), an effort check (Muse `high`, Haiku `medium`, 5 prompts, 0.028). 184 recorded jobs = 1.1413 USD + the overwritten probe 0.0338 = 1.1751 USD, equal to the key's usage (2.8652 → 4.0403); 0.96 USD left, no new key needed. The key is in no file (`grep -F` of the key over the worktree: 0; `git grep sk-or-v1`: only the fake test keys). Decisions: flow a not run on the library prompts (over the gateway's 20,000 characters, a finding); GLM free kept in the tables despite rate limits; the effort check replaced a wider model sweep (low was enough).
- T4 done: `tool/story_player_main.dart` (debug-only, filter, `STORY_PLAYER_PLAY` for a direct start) and `test/eval/story_player_bundle_test.dart` (opt-in `KRITZEL_STORY_BUNDLE=1`, 178 stories, 41 figures, 12 plates into `build/eval/story-player/`). Played a script of each flow (a, b, c, change) on the iPhone 18 Pro simulator and the Pixel 7 emulator; screenshots in `build/eval/story-player-shots/`. `pubspec.yaml` and `lib/main.dart` unchanged; the owner's iPhone was not connected (pending). Decision: the player imports `stories/data/story_storage_codec.dart` directly (a debug tool outside the modules, reusing the codec instead of a copy). `SyncCutter` moved to `test/support/` for the cut assist eval and the bundle.
- T5 done: `docs/evaluations/story-generation.md` (method, tables, answers to questions 1–11, further findings, the `stories` seam check with `isaqb-software-architect` in planning mode and the proposed ADR-0018, how to watch, ten owner decisions), linked from `docs/evaluations/index.md`, `docs/log.md`; OKF validator conformant (2 known warnings). Architecture recommendation: parts of `stories` (option B), no `stage` module now; A6/A9 in the first M4 plan, A10/A14 in the format change plan.
- Gates 2026-12-17 on 3ab9fbc: dart format (0 changed), flutter analyze clean, flutter test 1715 passed (3 skipped: the key-gated evals), check_boundaries 0 violations, check_spdx 0, check_licenses allowlist only, OKF validator conformant; build_runner not rerun (no drift change). Intent: push `feat/story-generation-spike` to origin, then `/code-review` medium and the PR.
- Code review (medium, 4 findings, all confirmed and fixed in the eval tooling): malformed answer values crashed the run (now kept as extras, a TypeError is a recorded failure); narrowed repair and change requests named no other ids (now every place and figure by id and name; dry-run check added; the rounds were not repeated, noted in the evaluation); the budget cap could be overspent by parallel workers (now a cost reservation before sending); a rerun left a stale script (now removed first).
- PR #97 opened (https://github.com/AlSherif/kritzel-theater/pull/97) on head b763c65; CI runs: CI 50103002917, Platform 50103002991, CLA 50103003281 (completed). Waiting for CI and the owner's decisions (Decision 9); this notes commit stays local.
- PR #97 merged with a merge commit as 1af60f6 (CI green: checks, platform, all Android shards); `feat/personal-voice` created from main, this notes commit cherry-picked; the owner's answers to Decision 9 are pending.
- Owner's answers (2026-12-18), recorded in the evaluation, FIRST_DRAFT.md ("Decided after the story spike") and TASKS.md: 1 "ok" (flow c with a change round); 2 "ok" (Muse Ember 1.1 at `low`, Haiku 5.5 fallback, own story slot); 3 "not sure, effects are fine. changing the background is also fine - that might be done by doing a screen transition while keeping the relevant figures" (stage effects yes; a background change is a screen transition to another stage set screen keeping the named figures; one scene = one screen); 4 "Sounds great" with a clarification (in the app a scene refers to its stage set screen by id; only an exported `.story` carries a snapshot); 5 "yes"; 6 "yup"; 7 "sure"; 8 "yes"; 9 "as recommended" (option B, ADR-0018 accepted and written); 10 "ok" (own voices and recorded lines first, then parts of `stories`, format change, writer, prompt/review/change round, manual adjustment; the agent's UI/UX exploration after plan 5).
- Owner's viewing on the iPhone (2026-12-18): findings F1–F7 in the evaluation ("Owner's viewing"), each with its source (F1 journeys: today's theater keeps roles in place during a travel plus the mapping's start placements; F2 scale: no placement scale today; F3 transform played as a spin, models moved the background; F4 the mapping used the target plate as the travel tile; F5 unreviewed cuts; F6 mouths, new; F7 clean backgrounds) and placed in TASKS.md: format change line extended (F1–F4, A10, A14), new lines "Parts of `stories`" (ADR-0018 with A6, A9) and "Mouths", the hole-filling lines moved up from M5 as the AI background clean-up spike, the cut cases added to the tap-to-segment line. Ticked: the spike, the seam line, the roles research and the characters line; the per-field limits line keeps its open part (set with the writer).
- Done: decided by the owner 2026-12-18, merged as PR #97 (1af60f6), decisions recorded on `feat/personal-voice`. Not to be resumed.
