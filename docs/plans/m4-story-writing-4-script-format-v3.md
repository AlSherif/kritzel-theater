---
type: Plan
title: "M4 · Story writing · 4/10 · Script format v3: entrances and the story's brief"
description: "The format follow-ups found by mapping the story spike's answers to v2, settled before the writer: a role enters at its own size (126 of 176 stories) and enters or leaves up or down (36), and a stored story keeps its brief (prompt, tone, genre, seed, chosen inputs, own-lines mode) so a later change round or regenerate works on a saved story. One storage format bump v2 -> v3 with JSON Schema, fixtures and a migration; the theater enters and leaves vertically and at a size; ADR-0022 amended. No LLM format yet (plan 5)."
tags: [plan, stories, script, theater, format, migration, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: script-format-v3
milestone: M4
batch: "Story writing"
revision: 1
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 4/10 · Script format v3: entrances and the story's brief

Ticket: none. TASKS.md, M4: "Format follow-ups found by mapping the story spike's answers to format v2" ("Decide with
the writer whether they need a format change": decided here, before the writer, so plan 5 maps to one format) and
"Regenerate story or one scene" (a saved story keeps what it was written from). Batch plan 4 of 10, after plan 3 (its
tone and genre names). Mode **detailed**: a persisted, versioned format changes (CLAUDE.md hard rule: bump, schema,
fixtures, migration).

## Outcome and scope
- **Outcome:** storage format v3: `EnterStep.scale` (the role's size while entering and after, 0.1–3, default 1.0 =
  its figure's base size, as `Placement.scale`), `EnterStep.from` and `ExitStep.toward` as `StageDirection` (left,
  right, up, down); `Story.brief` (nullable: `StoryBrief`). The theater lets a figure enter from above or below and
  leave upward or downward, and enter at its size. Every v1 and v2 document migrates; v3 fixtures and
  `story.v3.schema.json`.
- **Acceptance:** codec round-trips v3; every v1/v2 fixture migrates to its v3 counterpart (tested); a v2 document with
  a v3 key is rejected at its path; validation rejects a scale outside 0.1–3; a widget test on the stage shows an
  entrance from above and an exit downward and a role entering at 0.5; stored stories still play.
- **Non-goals:** no LLM format (plan 5), no writer, no UI for the brief (plan 7 fills it); "every sound has an actor",
  speaker-cue style per story and multi-tile loops stay open (TASKS.md).

## Repository and architecture
- After plan 2: `lib/features/stories/script/domain/timeline_step.dart` (`EnterStep(role, to, {from: StageSide.left,
  duration})`, `ExitStep(role, {toward: StageSide.right, duration})`), `story_script.dart` (`StageSide`,
  `StageDirection {left, right, up, down}`, `Placement.scale`), `script_validation.dart`, `script_limits.dart`;
  `stories/library/domain/story.dart` (`Story` with `sources`, `origin`), `library/data/story_storage_codec.dart`
  (`storyFormatVersion = 2`, the v1 → v2 migration on a copy), `schema/story.v1/v2.schema.json`, fixtures
  `test/fixtures/stories/v1/`, `v2/`; the theater's enter and exit in `theater/stage/presentation` (figure component,
  game; paths after plan 2), `StagePort.animate`.
- ADR-0006 (format rules), ADR-0022 (v2). The tone and genre ids come from plan 3's report.

```mermaid
flowchart LR
  v1[("v1 JSON")] -- "migrate (existing)" --> v2[("v2")]
  v2 -- "migrate (new): enter.scale 1.0, sides as directions, brief null" --> v3[("v3 JSON (new)")]
  v3 --> codec["story_storage_codec (changed)"] --> story["Story + brief (changed)"] --> script["script: EnterStep.scale, directions (changed)"]
  script --> stage["theater stage: enter/exit up and down, at a size (changed)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Entering size | `EnterStep.scale: double` (default 1.0, range 0.1–3 like `Placement.scale`, validated); the figure enters at that size and keeps it (a later `ScaleStep` still changes it) | 126 of 176 spike stories need it; today a visible grow step after entering (owner's viewing F2: size changes only when the story asks). Rejected: map onto v2 (a visible jump) | spike, owner F2 |
| 2. Directions | `EnterStep.from` and `ExitStep.toward` become `StageDirection`; `StageSide` stays only where it still means a side (check its other users; remove it if none) | 36 stories need up or down (a bird from the sky, a mole from below); ways up and down exist since v2 | spike |
| 3. Brief | `StoryBrief { String? prompt; List<String> ownLines; String? tone; String? genre; String? seed; List<StageSetId> stageSets; List<FigureRef> figures; }` (ids as plain strings for tone, genre and seed: an unknown id is kept and shown as such); `Story.brief` null for imported, demo and v1/v2 stories; stored text limits: prompt 2,000 code points, each own line 2,000, at most 100 lines; kept on the device only; whether `.story` export carries it is decided by the sharing plan (default then: not exported) | A saved story can be changed by the AI later (TASKS "Regenerate story or one scene"); the family's own lines must stay word for word (Q10) | owner Q10, TASKS |
| 4. One bump | Everything above in one v2 → v3 bump with a migration on a copy before the current mapping (`enter.scale: 1.0`, `"left"`/`"right"` kept as directions, `brief: null`); v3 schema; every key written and required, nullable as `null` (ADR-0006) | ADR-0006 | ADR |
| 5. Theater | Enter from up = from above the stage's top edge to the target point, down = from below the bottom edge; exit likewise; the figure's facing for vertical moves: as `sprite_turn.dart`'s rule for a move (no turn for a straight vertical move of a side view; top views rotate as for moves) | The stage already pans and travels vertically (v2) | ADR-0022 |
| 6. Docs | ADR-0022 amendment "v3" (Decisions 1–4), ADR-0006 note, `stories.md` "Storage format v3", `theater.md` (entrances), glossary ("brief") | ADR-0003/0006 | ADR |

## Tasks
### T1 — Script model and validation
- Paths: `lib/features/stories/script/domain/*`, `test/features/stories/script/*`.
- Check: unit tests for the ranges and directions; `flutter analyze`.

### T2 — Story brief and codec v3
- Paths: `stories/library/domain/story.dart` (`StoryBrief`), `library/data/story_storage_codec.dart`,
  `library/data/schema/story.v3.schema.json` (new; v1, v2 kept), `test/fixtures/stories/v3/` (good and bad, from the v2
  ones plus brief, scale and vertical cases), the schema and migration tests.
- Check: every v1 and v2 fixture migrates to its v3 counterpart; schema test validates the v3 fixtures; `DriftStoryLibrary`
  round-trip test with a brief.
- Stop if: a stored v2 story can't be migrated without losing data (report the case).

### T3 — Theater
- Paths: the stage's enter/exit code and tests (`test/features/theater/…`), `integration_test/stories_test.dart` or
  `sample_show_test.dart` only if a flow changes (expected: none).
- Check: widget tests of the stage at phone and tablet sizes (enter from above, exit downward, enter at 0.5).

### T4 — Docs and tooling
- Decision 6; `tool/story_player` and `test/eval/story_format.dart` map to the new fields where they built a grow
  step; `TASKS.md` lines; `docs/log.md`.
- Check: OKF validator; `flutter test test/eval` dry runs.

### T5 — Delivery
- Batch pipeline: branch `feat/script-format-v3`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/script-author`.

## Verification
All gates of CLAUDE.md "Build & test"; fixtures and migration tests; Android integration suite in CI. Owner acceptance
(optional): a stored story from before the update still plays.

## Authority
Repository edits as listed; no new dependency. VCS writes as the batch pipeline describes. AI budget: none. Blocking
questions: none.

## Review
Revision 1 — self-review; submitted for approval with the batch.

## Execution notes (nonbinding)
