---
type: Plan
title: "M4 · One-tap story · 6/9 · Mouths that move while a figure speaks"
description: "The parts request also finds a figure's mouth (its box in the cut-out; parts format 2, the parts record and the figure description migrated), shown and removable like a part; on stage the speaking figure's mouth opens and closes while its line plays (the mouth's slice of the sprite stretched down from its top edge, a few times a second), and a figure without a mouth gets a small talk wobble instead, unless the speaker cue already moves it or the device asks for reduced motion; the mechanics live in figure_component.dart (D9), the mouth reaches the stage through TheaterImages. Live check within 0.05 USD."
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
# M4 · One-tap story · 6/9 · Mouths that move while a figure speaks

Ticket: none. TASKS.md, M4: "Mouths (owner, 2026-12-18, from watching the stories): the parts request also finds a
figure's mouth, and a figure's mouth moves while it speaks (a transform up and down, or a shake; a whole-figure wiggle
when it has none); with the action effects and the figure parts → batch "One-tap story"". Inputs: FIRST_DRAFT.md,
"From watching the stories on the iPhone (owner, 2026-12-18)": "Mouths as figure parts, moved while the figure speaks
(up and down, or a shake)"; [ADR-0017](../architecture/adr/0017-ai-scan.md) (finding parts: only on the family's request
per figure, never in the normal scan), the [review](../evaluations/architecture-review-story-writing.md) (D9: "mouths go
into `figure_component.dart`, not `theater_game.dart`"; "the mouth through `TheaterImages`/`FigureCatalog`; no amplitude
from `audio` needed"); plan 1's "Rules for every plan of this batch". Batch plan 6 of 9. Mode **detailed**: an AI
request and two persisted records change (version bumps with migrations), a stage mechanic, paid requests.

## Outcome and scope
- **Outcome:**
  - **Parts request** (`drawings/ai_scan/data/ai/parts_request.dart`, `parts_response.dart`): the answer gains
    `mouth` (`[x0, y0, x1, y1]` in 0..1 of the figure image, `[]` when no mouth is drawn: a drawn mouth, beak or snout's
    mouth); the instructions keep eyes, buttons and patterns out of the parts and ask for the mouth separately;
    `partsFormatVersion = 2`; `FigureParts.mouth: NormRect?`.
  - **Records:** the parts record (`parts_record_codec.dart`, `partsRecordVersion` 1 → 2, a v1 record reads with no
    mouth) and the figure description (`metadata_codec.dart`, `descriptionVersion` 2 → 3, a v2 description reads with no
    mouth): `FigureDescription.mouth` belongs to the `parts` field (the same "the family's value wins" rule and undo).
  - **Display:** the parts overlay (`parts_overlay.dart`) draws the mouth's box with a "Mouth" chip; its ✕ removes it
    (a family edit, undo as for parts).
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
  reports talking during its line, phone and tablet. The live check: the mouths found on the six photos' cut-out actors
  against a small truth file.
- **Non-goals:** no lip sync or amplitude from `audio`; no mouth in the normal scan or the one-tap flow (open decision
  1); no drawing a mouth by hand (open decision 2); no other part moving (the M6 parts spike); no new stage setting.

## Repository and architecture
- `drawings/ai_scan/data/ai/parts_request.dart` (instructions: "Not: … eyes, mouth, buttons or patterns"; schema via
  `PortableSchema`), `parts_response.dart`, `library/domain/drawing_analysis.dart` (`FigureParts`, `PartFinding`),
  `library/domain/metadata.dart` (`FigureDescription.parts`, `FigureDescriptionField.parts`), `library/data/
  parts_record_codec.dart`, `metadata_codec.dart`, `library/domain/apply_rules.dart`, `ai_scan/presentation/
  parts_overlay.dart`, `figure_parts_widgets.dart`; `theater/stage/domain/theater_images.dart` (`FigureImage`),
  `performance/presentation/stage_theater_images.dart`, `stage/presentation/figure_component.dart` (`startCue`,
  `endCue`, `wiggle`), `theater_game.dart` (where the cue starts and ends), `stage/presentation/theater_probe.dart`;
  `app/demo/demo_images.dart` and `stage_preview.dart` (other `TheaterImages`, no mouths).

```mermaid
flowchart LR
  PR["parts request (changed): + mouth box"] --> REC[("parts record v2, description v3 (changed, migrations)")]
  REC --> CAT["FigureCatalog.figureMetadata (existing)"]
  CAT --> TI["StageTheaterImages (changed): FigureImage.mouth"]
  TI --> FC["FigureComponent (changed): startTalking, stopTalking"]
  TG["TheaterGame (changed: two calls beside the cue)"] --> FC
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Mouth beside the parts, not one of them | A separate `mouth` box in the parts answer and the description (under the `parts` field's rules) | A part has a joint and a parent; a mouth is a region to animate; a separate field keeps `PartFinding` and its link list clean | isaqb |
| 2. Only where parts are asked | The parts request finds the mouth; the normal scan and the one-tap flow don't ask parts, so their figures wobble | Parts only on the family's request (owner, 2026-12-16, ADR-0017); open decision 1 | owner (open) |
| 3. How it moves | The mouth slice stretched down from its top edge (an opening jaw); no hole shows because the slice covers its own place; rhythm from the line's playing time, no audio amplitude | "a transform up and down" (owner); the review: no amplitude needed | owner, review |
| 4. Without a mouth | A small talk wobble, skipped when the cue already moves the figure (wiggle, breathe, hop) | "a whole-figure wiggle when it has none"; no double motion | owner |
| 5. Reduced motion | Neither the mouth nor the wobble moves when the platform asks for reduced motion (as the cue becomes a glow) | Accessibility rule of the cue (`SpeakerCueStyle.shown`) | rule |
| 6. Placement | Mechanics in `figure_component.dart`; `theater_game.dart` gets two calls; the mouth crosses to the theater only through `TheaterImages` | D9 | review D9 |
| 7. Version bumps | Parts format 2, parts record 2, description 3, each with a migration and tests; old records read as "no mouth" | CLAUDE.md rule for persisted formats | rule |
| 8. Live check | The parts request on the six real photos' actors (as plan figure-parts did: the sprite on white, 768 px) with the `vision` slot's default model; a new truth file `test/fixtures/drawings/real/mouths.json` (which actors show a mouth, made by looking at the cut-outs); counts: mouths found where drawn, none where not, box inside the figure; at most **0.05 USD** | Proves the request change on real drawings | owner |
| 9. Docs | ADR-0017 amendment (parts format 2: the mouth), `drawings.md`, `theater.md` (talking), glossary ("mouth"), `TASKS.md`, `docs/log.md` | Decisions in ADRs | rule |

## Tasks
### T1 — Request, answer and records
- Paths: `lib/features/drawings/ai_scan/data/ai/parts_request.dart`, `parts_response.dart`,
  `library/domain/drawing_analysis.dart`, `library/domain/metadata.dart`, `library/domain/apply_rules.dart`,
  `library/data/parts_record_codec.dart`, `metadata_codec.dart`, fixtures and tests (parser, codecs with v1/v2 and
  v2/v3 fixtures, apply and undo).
- Check: `flutter test test/features/drawings`.
- Stop if: the description's version bump needs a drift schema change (report the larger scope).

### T2 — Display
- Paths: `ai_scan/presentation/parts_overlay.dart`, `figure_parts_widgets.dart`, l10n ("Mouth"/"Mund"), widget tests
  (four sizes, both languages).
- Check: `flutter test test/features/drawings/ai_scan`.

### T3 — Stage
- Paths: `lib/features/theater/stage/domain/theater_images.dart`, `performance/presentation/stage_theater_images.dart`,
  `stage/presentation/figure_component.dart`, `theater_game.dart` (two calls), `theater_probe.dart` (talking state),
  the other `TheaterImages` implementations (no mouth), tests in `test/features/theater/`,
  `integration_test/mouths_test.dart` (new).
- Check: `flutter test test/features/theater`; the integration file on an Android emulator locally; CI runs it.

### T4 — Live check (paid)
- Decision 8; results in `docs/evaluations/ai-scan.md` (section "Parts: the mouth").
- Check: the dry run in CI; live within 0.05 USD. Stop if: the key's usage would pass the cap.

### T5 — Docs and delivery
- Decision 9. Batch pipeline: branch `feat/mouths`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/ask-the-ai-again`.

## Verification
All gates of `CLAUDE.md` "Build & test"; parser, codec and stage tests; the integration suite on Android in CI; the live
check's counts. Owner acceptance (pending, a few cents on the owner's key): find parts of a figure with a mouth, watch
it speak on the phone and the tablet; a figure without parts wobbles.

## Authority
Repository edits as listed (`drawings` ai_scan and library, `theater` stage and performance, l10n, tests, fixtures,
`test/eval/**`, docs). Agreed extension: paid OpenRouter requests with cut-outs of the six real test photos (the owner
allowed these photos, 2026-12-19; `data_collection: deny`), within **0.05 USD** on the owner's key. No new dependency.
VCS writes as the batch pipeline describes. Blocking questions: none.

## Open decisions (owner)
1. **Mouths for the one-tap story's actors.** Default: none asked (the actors wobble; "Find parts of figures" adds
   mouths later). Alternative: the one-tap flow also asks the parts of every actor (one more request per actor, about
   0.1 cent each with the default model, in the summed estimate).
2. **A mouth set by hand.** Default: not now (remove only). Alternative: a "Mark the mouth" box drag on the figure page
   (a small follow-up plan).

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 2 (glow-tags) checks whether `metadata_codec.dart`'s stored form names tag categories: after this plan the
description is at version 3, so a bump there goes to 4. Its plan 5 (lights-and-toolkit): a glowing figure that talks
keeps its glow on the base sprite; the mouth layer draws above it.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the mouth is owned by
`drawings` (a description field under the parts rules), reaches the theater only through `TheaterImages`, and its
mechanics sit in `figure_component.dart` (D9). Awaiting the owner's approval with the batch.
