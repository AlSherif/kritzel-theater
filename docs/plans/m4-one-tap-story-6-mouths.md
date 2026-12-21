---
type: Plan
title: "M4 · One-tap story · 6/8 · Mouths that move while a figure speaks"
description: "The parts request also finds a figure's mouth (its box in the cut-out; one answer with all parts plus the mouth, no separate mouth request; parts format 2, the parts record and the figure description migrated), shown and removable like a part; the one-tap chain (plan 2) asks it for every actor, in one request per drawing if that measures as good as one per figure; a mouth set by hand waits for an improved editor; on stage the speaking figure's mouth opens and closes while its line plays (the mouth's slice of the sprite stretched down from its top edge, a few times a second), and a figure without a mouth gets a small talk wobble instead, unless the speaker cue already moves it or the device asks for reduced motion; the mechanics live in figure_component.dart (D9), the mouth reaches the stage through TheaterImages. Live check within 0.10 USD."
tags: [plan, drawings, ai-scan, parts, theater, stage, mouths, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: mouths
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 6/8 · Mouths that move while a figure speaks

Ticket: none. TASKS.md, M4: "Mouths (owner, 2026-12-18, from watching the stories): the parts request also finds a
figure's mouth, and a figure's mouth moves while it speaks (a transform up and down, or a shake; a whole-figure wiggle
when it has none); with the action effects and the figure parts → batch "One-tap story"". Inputs: FIRST_DRAFT.md,
"From watching the stories on the iPhone (owner, 2026-12-18)": "Mouths as figure parts, moved while the figure speaks
(up and down, or a shake)"; [ADR-0017](../architecture/adr/0017-ai-scan.md) (finding parts: only on the family's request
per figure, never in the normal scan), the [review](../evaluations/architecture-review-story-writing.md) (D9: "mouths go
into `figure_component.dart`, not `theater_game.dart`"; "the mouth through `TheaterImages`/`FigureCatalog`; no amplitude
from `audio` needed"); plan 1's "Rules for every plan of this batch". Batch plan 6 of 8. Mode **detailed**: an AI
request and two persisted records change (version bumps with migrations), a step in plan 2's chain, a stage mechanic,
paid requests. Owner answers (2026-12-20): question 11: "ask for the mouths for all figures. use a more efficient
option if possible but we want high quality one-taps."; question 12: "when scan for parts the mouth should be part of
it, and scanning for mouths should ideally deliver the other parts too. Can we scan for parts already? then it should
be added there. manual editing can wait for an improved editor." (Yes: "Find parts of figures" exists since plan
figure-parts; the mouth is added to its request.)

## Outcome and scope
- **Outcome:**
  - **Parts request** (`drawings/ai_scan/data/ai/parts_request.dart`, `parts_response.dart`): the answer gains
    `mouth` (`[x0, y0, x1, y1]` in 0..1 of the figure image, `[]` when no mouth is drawn: a drawn mouth, beak or snout's
    mouth); the instructions keep eyes, buttons and patterns out of the parts and ask for the mouth in its own field
    of the same answer: one request returns all parts plus the mouth, there is no separate mouth request (the owner's
    question 12); `partsFormatVersion = 2`; `FigureParts.mouth: NormRect?`. "Find parts of figures" gets the mouth
    with no change to its screen flow.
  - **Records:** the parts record (`parts_record_codec.dart`, `partsRecordVersion` 1 → 2, a v1 record reads with no
    mouth) and the figure description (`metadata_codec.dart`, `descriptionVersion` 2 → 3, a v2 description reads with no
    mouth): `FigureDescription.mouth` belongs to the `parts` field (the same "the family's value wins" rule and undo).
  - **Display:** the parts overlay (`parts_overlay.dart`) draws the mouth's box with a "Mouth" chip; its ✕ removes it
    (a family edit, undo as for parts).
  - **The one-tap chain's parts step** (plan 2's `drawings/scanning/domain/find_figures_use_case.dart`): after the
    figures are saved, the parts request (parts plus the mouth) for every actor (each figure taken out of the plate:
    default role not `fixed`), stored exactly as "Find parts of figures" stores it (the same record and rules); new
    progress events `FindingParts` and `PartsFound(figures)` and a row "finding the parts and mouths" in the one-tap
    progress view; a failed or refused request leaves that figure without parts (it wobbles) and the run goes on;
    "Stop" ends after the running request. The size threshold of "Find parts of figures" (200 px) applies unless
    Decision 10's comparison shows the per-drawing request handles smaller figures well.
  - **The gate's estimate** (plan 2's Decision 5): `FindFigures.estimate` adds the parts bound per picture: with the
    per-drawing request one request at its largest answer; with per-figure requests a bound of 12 actors per picture
    (the six real photos have 1 to 6). Actors beyond the bound are still asked while the run's actual spend stays
    within the amount the parent agreed to; past it they are left without parts (they wobble) and the review says so.
    No second question.
  - **Stage:** `FigureImage.mouth` (0..1 of the sprite, `theater/stage/domain/theater_images.dart`), filled by
    `performance/presentation/stage_theater_images.dart` from `FigureCatalog.figureMetadata`;
    `stage/presentation/figure_component.dart` gains `startTalking()` / `stopTalking()`: with a mouth, a layer of the
    sprite's mouth slice drawn over it and stretched down from its top edge (scale y between 1.0 and about 1.35) at about
    5 changes a second with a little randomness, back to closed at the end; without one, a talk wobble (about ±3° about
    the feet, about 3 a second); no wobble when the speaker cue already moves the figure (`SpeakerCueStyle.moves`) and
    nothing that moves under reduced motion (the mouth stays still too); `theater_game.dart` only calls them where it
    starts and ends the speaker cue (a role's line, a recorded clip included).
- **Acceptance:** parser tests with recorded answers (a mouth, `[]`, a wrong box clamped and kept as the parts are);
  codec migration tests (v1 parts record, v2 description); the overlay's widget test shows and removes the mouth at the
  four sizes; the stage's test (`TheaterProbe`) sees the mouth layer open and close while a role with a mouth speaks and
  stop after the line, the wobble for a role without one, neither for the narrator, none under reduced motion;
  integration test `integration_test/mouths_test.dart`: a figure with a stored mouth in a story plays and the probe
  reports talking during its line, phone and tablet; `integration_test/one_tap_story_test.dart` (plan 2) extended: with
  a recorded parts answer the one-tap story's actors get their parts and mouths, the progress view shows the parts row,
  a failed parts request still ends in the review, phone and tablet, German and English. Unit tests of the chain's
  parts step with fakes (every actor asked, `fixed` figures not, failure goes on, stop, the bound). The live check:
  the mouths found on the six photos' cut-out actors against a small truth file, per figure and per drawing compared
  (Decision 10).
- **Non-goals:** no lip sync or amplitude from `audio`; no parts in the normal scan or the manual "Find figures" (the
  family asks "Find parts of figures" there); no setting a mouth by hand (waits for an improved editor, a TASKS.md
  line); no other part moving (the M6 parts spike); no new stage setting.

## Repository and architecture
- `drawings/ai_scan/data/ai/parts_request.dart` (instructions: "Not: … eyes, mouth, buttons or patterns"; schema via
  `PortableSchema`), `parts_response.dart`, `library/domain/drawing_analysis.dart` (`FigureParts`, `PartFinding`),
  `library/domain/metadata.dart` (`FigureDescription.parts`, `FigureDescriptionField.parts`), `library/data/
  parts_record_codec.dart`, `metadata_codec.dart`, `library/domain/apply_rules.dart`, `ai_scan/presentation/
  parts_overlay.dart`, `figure_parts_widgets.dart`; `theater/stage/domain/theater_images.dart` (`FigureImage`),
  `performance/presentation/stage_theater_images.dart`, `stage/presentation/figure_component.dart` (`startCue`,
  `endCue`, `wiggle`), `theater_game.dart` (where the cue starts and ends), `stage/presentation/theater_probe.dart`;
  `app/demo/demo_images.dart` and `stage_preview.dart` (other `TheaterImages`, no mouths); after plan 2:
  `drawings/scanning/domain/find_figures_use_case.dart` (the chain and its estimate), `library_tabs/presentation/
  find_parts_screen.dart` (the family's request), `stories/writing/domain/one_tap_session.dart` and
  `presentation/one_tap_screen.dart` (the progress rows).

```mermaid
flowchart LR
  CH["one-tap chain (changed, plan 2): parts step for every actor"] --> PR
  FP["Find parts of figures (existing)"] --> PR
  PR["parts request (changed): all parts plus the mouth box"] --> REC[("parts record v2, description v3 (changed, migrations)")]
  REC --> CAT["FigureCatalog.figureMetadata (existing)"]
  CAT --> TI["StageTheaterImages (changed): FigureImage.mouth"]
  TI --> FC["FigureComponent (changed): startTalking, stopTalking"]
  TG["TheaterGame (changed: two calls beside the cue)"] --> FC
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Mouth beside the parts, not one of them | A separate `mouth` box in the parts answer and the description (under the `parts` field's rules); one request returns all parts plus the mouth | A part has a joint and a parent; a mouth is a region to animate; a separate field keeps `PartFinding` and its link list clean; one request: the owner's question 12 | isaqb, owner |
| 2. Where parts are asked | "Find parts of figures" (the family's request, as today) and the one-tap chain for every actor; the normal scan and the manual "Find figures" don't ask parts, so their figures wobble until the family asks | The owner's question 11 ("ask for the mouths for all figures"); the one-tap run is the family's request for everything (ADR-0017 amendment) | owner |
| 3. How it moves | The mouth slice stretched down from its top edge (an opening jaw); no hole shows because the slice covers its own place; rhythm from the line's playing time, no audio amplitude | "a transform up and down" (owner); the review: no amplitude needed | owner, review |
| 4. Without a mouth | A small talk wobble, skipped when the cue already moves the figure (wiggle, breathe, hop) | "a whole-figure wiggle when it has none"; no double motion | owner |
| 5. Reduced motion | Neither the mouth nor the wobble moves when the platform asks for reduced motion (as the cue becomes a glow) | Accessibility rule of the cue (`SpeakerCueStyle.shown`) | rule |
| 6. Placement | Mechanics in `figure_component.dart`; `theater_game.dart` gets two calls; the mouth crosses to the theater only through `TheaterImages` | D9 | review D9 |
| 7. Version bumps | Parts format 2, parts record 2, description 3, each with a migration and tests; old records read as "no mouth" | CLAUDE.md rule for persisted formats | rule |
| 8. Live check | The parts request on the six real photos' actors (as plan figure-parts did: the sprite on white, 768 px) with the `vision` slot's default model, and the per-drawing request on the same photos (Decision 10), each twice; a new truth file `test/fixtures/drawings/real/mouths.json` (which actors show a mouth, made by looking at the cut-outs); counts: mouths found where drawn, none where not, box inside the figure, parts per figure and valid answers against plan figure-parts' recorded results, cost and time; then one one-tap run per photo through the chain with the chosen request; at most **0.10 USD** (about 0.03 for the two requests twice, 0.02 for the chain runs, the rest margin) | Proves the request change and the choice of request on real drawings | owner |
| 9. Docs | ADR-0017 amendment (parts format 2: the mouth; parts asked in the one-tap chain; the per-drawing request if chosen), `drawings.md`, `theater.md` (talking), glossary ("mouth"), `TASKS.md`, `docs/log.md` | Decisions in ADRs | rule |
| 10. The more efficient option | A parts request per drawing: the straightened paper area as the scan sends it plus the actors' ids and boxes as text; the answer has per actor its parts and mouth (boxes in the paper, mapped to each figure image's 0..1 on the device), stored per figure as today. It replaces the per-figure requests in the one-tap chain only if the live check shows it as good: mouths found and missed within one actor of the per-figure result, parts per figure within about 20 % and no more invalid answers; otherwise the chain sends one request per actor. "Find parts of figures" keeps its per-figure request (the family picks figures one by one); the executor may use the per-drawing request there too when several figures of one drawing are asked and it measured as good. The choice and its numbers go to the execution notes, the evaluation and the PR | The owner: "use a more efficient option if possible but we want high quality one-taps"; one request per drawing saves the per-request overhead and makes the gate's bound exact; rejected: deciding without measuring | owner |

## Tasks
### T1 — Request, answer and records
- Paths: `lib/features/drawings/ai_scan/data/ai/parts_request.dart`, `parts_response.dart`,
  `library/domain/drawing_analysis.dart`, `library/domain/metadata.dart`, `library/domain/apply_rules.dart`,
  `library/data/parts_record_codec.dart`, `metadata_codec.dart` (both keep unknown fields and read newer versions as
  far as understood, ADR-0026), fixtures and tests (parser, codecs with v1/v2 and v2/v3 fixtures, an unknown field, a
  newer record, apply and undo).
- Check: `flutter test test/features/drawings`.
- Stop if: the description's version bump needs a drift schema change (report the larger scope).

### T2 — Display
- Paths: `ai_scan/presentation/parts_overlay.dart`, `figure_parts_widgets.dart`, l10n ("Mouth"/"Mund"), widget tests
  (four sizes, both languages).
- Check: `flutter test test/features/drawings/ai_scan`.

### T3 — The one-tap chain's parts step
- Paths: `lib/features/drawings/scanning/domain/find_figures_use_case.dart` (the step, the events, the estimate's
  bound), `ai_scan/domain/drawing_analyzer.dart` and `ai_scan/data/ai/` (the per-drawing request beside the per-figure
  one: `drawing_parts_request.dart`, `drawing_parts_response.dart` with its own tests and recorded answers),
  `stories/writing/domain/one_tap_session.dart`, `writing/presentation/one_tap_screen.dart` (the parts row), l10n,
  unit tests with fakes, `integration_test/one_tap_story_test.dart` (extended).
- Check: `flutter test test/features/drawings test/features/stories/writing`.
- Stop if: the chain's choice between the two requests needs a different structure than a strategy behind
  `DrawingAnalyzer` (report it).

### T4 — Stage
- Paths: `lib/features/theater/stage/domain/theater_images.dart`, `performance/presentation/stage_theater_images.dart`,
  `stage/presentation/figure_component.dart`, `theater_game.dart` (two calls), `theater_probe.dart` (talking state),
  the other `TheaterImages` implementations (no mouth), tests in `test/features/theater/`,
  `integration_test/mouths_test.dart` (new).
- Check: `flutter test test/features/theater`; the integration file on an Android emulator locally; CI runs it.

### T5 — Live check (paid)
- Decisions 8 and 10; results in `docs/evaluations/ai-scan.md` (section "Parts: the mouth", with the per-figure and
  per-drawing comparison and the choice); the chosen request set in the chain (T3's strategy).
- Check: the dry run in CI; live within 0.10 USD. Stop if: the key's usage would pass the cap.

### T6 — Docs and delivery
- Decision 9; the `TASKS.md` line "Set a figure's mouth by hand" (added with these plans, waiting for an improved
  editor) stays open. Batch pipeline: branch `feat/mouths`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/ask-the-ai-again`.

## Verification
All gates of `CLAUDE.md` "Build & test"; parser, codec and stage tests; the integration suite on Android in CI; the live
check's counts. Owner acceptance (pending, a few cents on the owner's key): find parts of a figure with a mouth, watch
it speak on the phone and the tablet; a figure without parts wobbles; a one-tap story's actors talk with their mouths.

## Authority
Repository edits as listed (`drawings` ai_scan and library, `theater` stage and performance, l10n, tests, fixtures,
`test/eval/**`, docs). Agreed extension: paid OpenRouter requests with cut-outs of the six real test photos (the owner
allowed these photos, 2026-12-19; `data_collection: deny`) and, for the per-drawing request, their straightened paper
areas, within **0.10 USD** on the owner's key. No new dependency.
VCS writes as the batch pipeline describes. Blocking questions: none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): questions 11 and 12, quoted at the top.

1. **Mouths for the one-tap story's actors:** asked for every actor (Decision 2), in one request per drawing if it
   measures as good as one per figure (Decision 10); the budget grows from 0.05 to 0.10 USD.
2. **A mouth set by hand:** waits for an improved editor (a TASKS.md line, added with these plans); for now a found mouth can be removed.
3. **Robustness:** On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" For this plan (ADR-0026): the parts readers (per figure and per drawing) keep what they
   can't map in the answer's extras, as the scan parser does, and a mouth box they can't use is kept there, never
   dropped. The parts record v2 and the description v3 codecs follow ADR-0026's rule (2) (the owner's "yes",
   2026-12-20): unknown fields kept in an extras map and written back unchanged, a newer record read as far as it is
   understood and never rewritten in a lower version; tests with an unknown field and a newer record (T1).

Approved by the owner 2026-12-20 with the answers above.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 2 (glow-tags) checks whether `metadata_codec.dart`'s stored form names tag categories: after this plan the
description is at version 3, so a bump there goes to 4. Its plan 5 (lights-and-toolkit): a glowing figure that talks
keeps its glow on the base sprite; the mouth layer draws above it.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the mouth is owned by
`drawings` (a description field under the parts rules), reaches the theater only through `TheaterImages`, and its
mechanics sit in `figure_component.dart` (D9). Revised the same day after the owner's answers (revision 1, before the approval): one request with all parts plus the mouth, the parts step for every actor in plan 2's chain with the
gate's bound, the per-drawing request measured against the per-figure one (Decision 10), budget 0.10 USD. The
per-drawing request stays inside `drawings/ai_scan` behind `DrawingAnalyzer` (no new arrow), and a stored result is
the same per-figure record, so the choice changes no format. Approved by the owner 2026-12-20 with the answers above
(revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/mouths` from `origin/main` 00d641b (plan 5 merged as PR #156) plus plan 5's two notes
  commits; baseline fe5f95c (since then plans 1–5; the parts request, records and `FindFigures` are as the plan
  describes); worktree clean before the first edit.
- T1 done (3253ffb): parts format 2 (`mouth` beside the parts in the one answer; `[]` or no field = none, a clamped or
  unusable box kept in the answer's extras), `FigureParts.mouth`; parts record v2 (`mouth` in both JSONs, unknown fields
  kept in `StoredParts.unknown`/`beforeUnknown` and written back, a newer record read as far as understood and still
  never replaced, v1 reads with no mouth); description v3 for figures and drawings (`FigureDescription.mouth` under the
  `parts` field's rules and undo, `unknown` fields kept and written back, a newer one read leniently: unknown words
  left out, wrong types still rejected; v2 reads with no mouth). Decisions: (1) a newer description is now read but
  never rewritten: `figureDescriptionUnreadable`/`drawingDescriptionUnreadable` (names kept) also answer true for a
  newer version, so every write still refuses it (ADR-0026's "never rewritten in a lower version"; a description has
  no "new copy" like a story); (2) a stored part's unknown key goes into the part's `extras` (what couldn't be mapped),
  since a part has one extras map; (3) the records have no JSON Schema (only the story format has one); the answer's
  schema `partsSchema` and fixtures in `test/fixtures/drawings/records/` are the record's contract. `flutter test
  test/features/drawings/library` + parsing: 341 passed.
- T2 done (a53a30a): the overlay draws the mouth (rounded box, `mouthColour`), a "Mouth"/"Mund" chip with ✕ and an undo
  snack bar (`mouthRemoved`); removing a part keeps the mouth; the parts row shows while only a mouth is there; the
  parts' undo/redo carries the mouth. Widget tests at the four sizes in en/de: `figure_parts_test` 33 passed.
- T3 done (3ce323f): `FindParts` (`ai_scan/domain/find_parts_use_case.dart`) sends, stores and applies a parts request;
  "Find parts of figures" (`FigurePartsRun`) and the chain share it. `FindFiguresChain` takes it as an optional step:
  after the save it re-reads the saved figures (the scan's roles are applied after the save) and asks every one that is
  not `fixed` and large enough (`canFindParts`), reporting `FindingParts(n)` and `PartsFound(found, failed, skipped,
  spentUsd)`; Stop ends after the running request. Decisions: (4) the gate's estimate adds `partsBoundUsd` per picture
  (per figure: the largest request × 12 actors, `partsBoundActors`; per drawing: one request); the one-tap run hands the
  chain the parts share still left (bound × pictures minus what earlier pictures spent), and an actor whose request
  could pass it is skipped (`OneTapState.partly`, "Not every figure got its mouth; those wiggle a little when they
  speak"); an unknown bound means no limit (the gate asked without a number); (5) a failed request counts its full
  bound only for an invalid answer (paid), others as 0; (6) the per-drawing request (`drawing_parts_request.dart`,
  `drawing_parts_response.dart`: picture + actors' boxes as text, answers mapped into each figure's box, odd entries
  kept in `extras['drawingAnswer']`) is in place; `oneTapPartsAsking` stays `perFigure` until T5 measures; (7) no new
  cross-module port, so `app_overrides.dart` is unchanged (`findPartsProvider` is inside `drawings`); (8) the
  "Find parts" hint now names the mouth (en/de). Tests: use case 11, chain 15, writing 213 (screen with the parts row),
  drawings + stories 2002 passed.
- T4 done (d36fa4e, eb59c41): `FigureImage.mouth` (`SpriteBox`, the theater's own box), filled by
  `StageTheaterImages` from the figure's description; `FigureComponent.startTalking({cueMoves})`/`stopTalking()` with a
  mouth layer (the sprite's mouth slice, top-centre anchor, scale y 1.0–1.35, open/nearly closed about 5 times a second
  with randomness) or a talk layer (±3° at 3 Hz about the feet, 200 ms fade), nothing under reduced motion;
  `theater_game.dart` calls them beside `startCue`/`endCue` and for leaving figures; probe `talkOf(role)`. Tests:
  `talking_test.dart` 7, theater + app + tool 523 passed; `integration_test/mouths_test.dart` and the extended
  `one_tap_story_test.dart` passed on my own Android phone emulator clone (`Mouths_Phone_Agent`, API 34): 2 and 7.
- T5 started: truth file `test/fixtures/drawings/real/mouths.json` (13 actors the app asks: 10 with a mouth, 1 without,
  2 too faint), eval `test/eval/mouths_eval.dart` with dry run. Key usage before the live check: 3.1073 USD of 6
  (2.8927 left); cap 0.10 USD.
- T5 done: live check (`test/eval/mouths_eval_test.dart`, Muse Ember 1.1 minimal, two rounds, budget passed as 0.09)
  spent 0.0223 USD by the harness's count; the key's usage went 3.1073 → 3.1266 USD (+0.0193; 2.8734 left). Per
  figure 26/26 valid, 20 of 20 drawn mouths found, 0 missed, 0 where none, 6.2 parts, 2.2 s, 0.0086 USD; per drawing
  12 sends, 26/26, 20 of 20, 0 missed, 2 where none (the princess whose head is turned away, both rounds), 6.2 parts,
  3.0 s per request, 0.0064 USD. Decision 10's rule holds, so (9) `oneTapPartsAsking = perDrawing`. (10) The per-drawing
  request asks at most eight actors (`drawingPartsActors`; 8 × 8 parts stays well under its 16000-token cap) and further
  requests take the rest; the gate's bound per picture is the requests for twelve actors (two per-drawing requests);
  a stop is checked between requests. (11) The chain step on host: scan with the one-tap prompt, the cut assist, then
  one per-drawing request per photo: 14 actors, 14 valid, 13 mouths. (12) Deviation: the "one one-tap run per photo"
  ran the chain up to the parts (scan, cut, parts) without writing stories: the story step is unchanged by this plan and
  plan 2 measured it; the stories would have cost about 0.07 USD of the 0.10 cap. Results in
  `docs/evaluations/ai-scan.md`, "Parts: the mouth"; dry run `test/eval/mouths_eval_dry_run_test.dart`.
- T6 docs done (ADR-0017 amendment "the mouth, and parts in the one-tap chain", `docs/modules/drawings.md`,
  `docs/modules/theater.md`, glossary, evaluation "Parts: the mouth", `TASKS.md` Mouths ticked ("Set a figure's mouth
  by hand" stays open), log); OKF validator conformant (2 old warnings). One-tap device test rerun with the
  per-drawing gateway on my own emulator clone: 7 passed; the clone deleted afterwards.
- `/code-review` medium: 5 findings, all confirmed and fixed (ab2311f, 9ca8ec1, 13827f8): (1) a per-drawing answer
  measured the smallest box in the picture, so a thin mouth on a small figure was dropped; now measured in the figure;
  (2) a per-drawing answer without a reported cost or with no matching entry counted as free; now the request counts
  once at its cost or its maximum; (3) a parts step that threw after the save ended the run `FindFailed`; now it
  reports the figures without parts and ends `FiguresSaved`; (4) per figure, one figure whose sprite was missing
  skipped every later one under a budget; now it fails alone; (5) a newer description's or parts record's unknown part
  link made the whole description unreadable; now the link reads as none and is kept in the part's extras (ADR-0026).
- Local gates: format, analyze, boundaries (0 violations), SPDX, licences, assets check pass; full `flutter test`
  3266 passed (15 skipped: the live evals without a key), before the review fixes; after them `test/features/drawings`,
  `test/features/stories` and the eval dry run again. Push intent: `git push -u origin feat/mouths`, then the PR.
- Pushed `feat/mouths` (head 5cbb7b7), PR #157 https://github.com/AlSherif/kritzel-theater/pull/157; runs CI
  50738663481, Platform 50738663521, CLA 50738663489. Handed back to the coordinator for CI and the merge (this note is
  a local commit, not pushed).
- Done: merged as PR #157 (1d9b185); CI's first platform run failed mouths_test because CI's emulators start with animations off (read as reduced motion); the coordinator fixed the test to turn animations on (0aa7a16). Not to be resumed.
