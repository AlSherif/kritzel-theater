---
type: Plan
title: "M4 · Story writing · 4/11 · Script format v3: entrances, brief, marks and versions"
description: "The format follow-ups found by mapping the story spike's answers to v2, settled before the writer: a role enters at its own size (126 of 176 stories) and enters or leaves up or down (36), and a stored story keeps its brief (prompt, tone, genre, seed, chosen inputs, own-lines mode) so a later change round or regenerate works on a saved story; with the owner's answers of 2026-12-19 a story also carries system marks (a reserved set in resources: draft, sample) apart from its tags and a 'based on' reference to the story it was made from, with the rule that deleting a story rebases the stories based on it. One storage format bump v2 -> v3 with JSON Schema, fixtures and a migration; the theater enters and leaves vertically and at a size; ADR-0022 amended. No LLM format yet (plan 5)."
tags: [plan, stories, script, theater, format, migration, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: script-format-v3
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 4/11 · Script format v3: entrances, brief, marks and versions

Ticket: none. TASKS.md, M4: "Format follow-ups found by mapping the story spike's answers to format v2" ("Decide with
the writer whether they need a format change": decided here, before the writer, so plan 5 maps to one format) and
"Regenerate story or one scene" (a saved story keeps what it was written from). Batch plan 4 of 11, after plan 3 (its
tone and genre names). Mode **detailed**: a persisted, versioned format changes (CLAUDE.md hard rule: bump, schema,
fixtures, migration).

## Outcome and scope
- **Outcome (revision 2 additions):** `resources` holds the reserved `SystemMark` set (`draft`, `sample`); `Story.marks`
  (system marks, apart from `tags`) and `Story.basedOn` (`StoryId?`) are stored in v3; the pure rules `versionOf` (a
  story's place in its chain) and `rebaseAfterDelete` live in `stories/library/domain`.
- **Outcome:** storage format v3: `EnterStep.scale` (the role's size while entering and after, 0.1–3, default 1.0 =
  its figure's base size, as `Placement.scale`), `EnterStep.from` and `ExitStep.toward` as `StageDirection` (left,
  right, up, down); `Story.brief` (nullable: `StoryBrief`). The theater lets a figure enter from above or below and
  leave upward or downward, and enter at its size. Every v1 and v2 document migrates; v3 fixtures and
  `story.v3.schema.json`.
- **Acceptance:** codec round-trips v3; every v1/v2 fixture migrates to its v3 counterpart (tested); a v2 document with
  a v3 key is rejected at its path; validation rejects a scale outside 0.1–3; a widget test on the stage shows an
  entrance from above and an exit downward and a role entering at 0.5; stored stories still play.
- **Non-goals:** no store schema change and no UI for marks or versions (plan 7: drafts kept across restarts, filters,
  "Make a new story from this", the rebase applied on delete); no grouping of versions in the library (next batch);
  no LLM format (plan 5), no writer, no UI for the brief (plan 7 fills it); "every sound has an actor",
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
| 4. One bump | Everything above in one v2 → v3 bump with a migration on a copy before the current mapping (`enter.scale: 1.0`, `"left"`/`"right"` kept as directions, `brief: null`, `marks: []`, `basedOn: null`); v3 schema; every key written and required, nullable as `null` (ADR-0006) | ADR-0006 | ADR |
| 5. Theater | Enter from up = from above the stage's top edge to the target point, down = from below the bottom edge; exit likewise; the figure's facing for vertical moves: as `sprite_turn.dart`'s rule for a move (no turn for a straight vertical move of a side view; top views rotate as for moves) | The stage already pans and travels vertically (v2) | ADR-0022 |
| 7. System marks | `resources/domain/system_marks.dart`: `enum SystemMark { draft, sample }` (a closed, reserved set; later e.g. `favourite`, each added by a format bump), with each mark's rules documented next to it (a draft is not shared and is listed under "Drafts"; a sample comes with the app, origin demo). Stored apart from tags: v3 JSON `"marks": ["draft"]` (sorted, no duplicates); an unknown mark is rejected at its path like any unknown value; marks can't be typed, renamed or confused with tags, are never sent to the AI (the writer's input leaves them out) and don't count against the tag limit. Only stories store marks now; other kinds use the same enum when they need it | Owner, 2026-12-19: "system marks", the same mechanism for every kind; ADR-0020's admission rule (identical for every kind). Rejected: prefixed free tags (they could be typed, renamed and sent to the AI) | owner |
| 8. Versions | `Story.basedOn: StoryId?` (v3 JSON `"basedOn": null` or an id); version numbers are derived from the chain (`versionOf`), never stored | Owner: "every story should be usable as a basis for a new story just like a draft" | owner |
| 9. Rebase rule | `rebaseAfterDelete(Map<StoryId, StoryId?> basedOn, StoryId deleted)` returns the new `basedOn` of every story that was based on the deleted one: the deleted story's own `basedOn` (null at the root); pure, tested for chains, roots and branches; the store applies it in the delete's transaction (plan 7) | Owner, verbatim: "If a story is deleted, any stories based on it should be rebased to the story that the deleted story was based on, so that the linked chain may persist." | owner |
| 6. Docs | ADR-0022 amendment "v3" (Decisions 1–4, 7, 8), ADR-0020 amendment (system marks in `resources`), ADR-0006 note, `stories.md` "Storage format v3", `theater.md` (entrances), glossary ("brief", "system mark", "based on") | ADR-0003/0006 | ADR |

## Owner's answers (revision 2)
- Format v3 now, as recommended; standing rule (owner): "Also we should be open to add types of new effects, tags etc.
  whenever it makes sense": each such addition is its own format bump with schema, fixtures and migration.
- The brief is kept with the saved story, as recommended (Decision 3).
- Drafts and versions (owner, after discussion): system marks (Decision 7), "based on" (Decision 8) and the rebase rule
  (Decision 9) join this bump; the store and the UI follow in plan 7.

## Tasks
### T1 — Script model and validation
- Paths: `lib/features/stories/script/domain/*`, `test/features/stories/script/*`.
- Check: unit tests for the ranges and directions; `flutter analyze`.

### T2 — Story brief and codec v3
- Paths: `lib/features/resources/domain/system_marks.dart` and the barrel (Decision 7), `stories/library/domain/story.dart`
  (`StoryBrief`, `marks`, `basedOn`), `stories/library/domain/story_versions.dart` (`versionOf`, `rebaseAfterDelete`,
  unit tests), `library/data/story_storage_codec.dart`,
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
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-19, baseline c6e61ec, branch `feat/script-format-v3` from `origin/main` c7a8b3c (plans 1–3 merged as
  PRs #116, #120, #121; PRs #117–#119 landed), with plan 3's notes commits and 0f92f6a (the owner's modifier answers)
  on top, plus 7690427 (the owner's "only the tints, rain and snow stay." for the weather setting, at the
  coordinator's request); worktree clean before the first edit. Adjustments to what plans 1–3 delivered: the script
  is the part `stories/script` (paths `lib/features/stories/script/domain/…`, tests `test/features/stories/script/`);
  the stage's enter/exit is in `theater/stage/presentation/theater_game.dart` and `theater/stage/domain/sprite_turn.dart`;
  the brief keeps tone, genre and seed as plain strings, so plan 3's list as the owner widened it (8 tones, 7 genres,
  21 seeds) needs nothing here.
- T1–T3 done together (c12adcb resources, 4611058 the format; one commit because changing `EnterStep.from`'s type
  doesn't compile without the codec and the stage). T1: `EnterStep(role, to, {from: StageDirection.left, scale: 1.0,
  duration})`, `ExitStep(role, {toward: StageDirection.right})`; validation reports an entering scale outside 0.1–3
  (incl. NaN) as `parameterOutOfRange`; `StageSide` stays (a figure effect's side, Decision 2's check). T2:
  `SystemMark {draft, sample}` with `SystemMark.sorted` (stored order: by name, each once) in `resources`;
  `Story.marks`/`basedOn`/`brief`, `StoryBrief` + `StoryBriefLimits` and `withinLimits` (the limits are checked at
  save by plan 7's store use, the codec stays structural); `story_versions.dart` (`versionOf`, `rebaseAfterDelete`);
  codec v3 (story keys `marks` after `tags`, `basedOn` and `brief` after `origin`; a repeated mark is rejected at its
  path), `story.v3.schema.json` (`uniqueItems` for marks), fixtures `v3/good` (the four v2 good ones migrated by the
  codec, plus `every_feature_v3.json` = `everyTypeStory`, now with every v3 field) and `v3/bad` (the v2 bad ones in
  v3 form plus 6 new), `v2/bad/v3_*` (3). T3: the stage enters from above (foot just above the top edge) or below
  (the figure's top just below the bottom edge, at its size) straight to its point, exits likewise at its x, and
  sets the scene size from the step; side views entering vertically keep their drawn look (`enterFacing`).
  Decisions: (1) the v2 → v3 migration writes each enter's `scale` as the size the v2 stage gave the role (placement
  scale or last scale step in the scene before, else 1.0), not a flat 1.0 as the plan said: with v3's "enter at the
  step's size" a flat 1.0 would shrink a scaled role that exits and re-enters, i.e. change a stored story (the plan's
  stop-if); tested. (2) `DriftStoryLibrary.save` rebuilt the story without the new fields; it now keeps them (tested
  with a brief). (3) The v2 stage test "keeps the scale when it re-enters" now enters with `scale: 3` (Decision 1
  changes that rule). (4) The eval maps `top`/`bottom` to up/down and the entering size to `EnterStep.scale` (no grow
  step, no format need); the developer player's version check (`< 2` plays effects itself) needs no change.
  (5) `StoryBrief` and `StoryBriefLimits` are exported from `stories.dart` (a `Story` field's type);
  `versionOf`/`rebaseAfterDelete` only from `library.dart` (plan 7 uses them inside `stories`). Checks: analyze clean,
  `flutter test` of theater, stories, resources, app and the eval dry run: 920 passed; new widget tests at the four
  sizes (phone and tablet, portrait and landscape) play an entrance from above at 0.5 and an exit downward.
- T4 done: ADR-0022 amendment "format v3" (Decisions 1–4, 7, 8 and the migration), ADR-0020 amendment "system marks",
  ADR-0006 note (with the owner's standing rule: each new kind of effect, mark or tag value is its own bump), both
  ADR descriptions; `stories.md` ("Story model" with brief and versions, "Storage format v3", the script's steps),
  `theater.md` (enter/exit up, down and at a size, `enterFacing`), `resources.md` (`SystemMark`), architecture §5 row
  and ADR list, §12 ("Brief", "System mark", "Based on"); `TASKS.md` (the format follow-ups ticked, the drafts line
  notes its done part); `docs/log.md`. The eval mapping was done with T1–T3. No glossary.md change: the UI glossary
  lists UI words, and marks and versions get theirs with plan 7. Checks: OKF validator conformant (2 tolerated
  warnings), boundaries 0, SPDX clean.
- Gates: format (0 changed), analyze clean, `flutter test` 2341 passed / 5 skipped (a first full run had 3 failures in
  `scan_screen_test` and `stage_set_from_image_test` that pass alone and in the second full run: load flakes, files
  this plan doesn't touch), boundaries 0, SPDX clean, licences (no dependency change), OKF conformant. build_runner:
  no drift change. No local iOS or Android integration run: no native change and no flow changes (the integration
  tests only compile against the new step types); CI runs the Android suite, the nightly iOS.
- `/code-review` medium on the branch: 1 finding, confirmed and fixed (6549469): a top view turns upright along a
  vertical move, so hiding it by its height left a wide one (a car seen from above) partly visible when it entered
  or exited up or down; `_offstage` now hides a top view by its half-diagonal vertically; two tests fail on the old
  code and pass now. Theater tests 41 passed, analyze clean.
- Push intent: `git push -u origin feat/script-format-v3` (no rebase needed: `origin/main` is still c7a8b3c) and a PR to `main`.
- Pushed `feat/script-format-v3` at 0b56362; PR #122 (https://github.com/AlSherif/kritzel-theater/pull/122); runs on
  the head: CI 50542634876, Platform 50542634877, CLA 50542635029. This notes commit stays local (no notes-only push);
  next: CI green, merge, `feat/script-author` with the `Done` line.
- Merge intent: PR #122 with a merge commit at head 0b56362 (orchestrator's go, all checks green).
- Merged as PR #122 (merge commit 681cfd1, head 0b56362) on 2026-12-19; the remote branch was deleted on merge; next plan's branch `feat/script-author` from `main`.
- Done: 2026-12-19, merged as PR #122 (681cfd1). Not to be resumed.
