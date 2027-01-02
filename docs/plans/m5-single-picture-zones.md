---
type: Plan
title: "M5 · Single plan · Picture zones: the scan says where the sky, the ground and the water are"
description: "The owner's request of 2026-12-31: the scan should find a picture's sky, its ground and everything in between, so the stage and the writer can decide where stars, flying, swimming and walking things go. The AI scan answers the zones in its one request (scan format 4: kind and rough box), drawings owns them in the picture's description (the family's corrections win), stage sets map them into a screen at play time, and the stage and the writer read them. First uses: the night stars keep to the open sky, and the writer's request names each place's ground, sky and water. Old pictures without zones play by today's rules. Budget up to 1.00 USD. ADR-0043."
tags: [plan, drawings, ai-scan, zones, sky, ground, water, scan-contract, stage, stars, writer, placement, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-31T12:00:00Z }
contract_version: 3
plan_id: picture-zones
milestone: M5
batch: single
revision: 1
mode: detailed
baseline: 40fcde4b
approved: "owner, 2026-12-31 ('approve the picture zones plan as recommended'): Q1-Q7 answered as recommended; budget up to 1.00 USD"
---
# M5 · Single plan · Picture zones: the scan says where the sky, the ground and the water are

Ticket: none. `TASKS.md`, M5, the line "Picture zones". Written on Fable. Executes on Opus; T5's screen design and
T8 (the writer) go to a Fable subagent (`CLAUDE.md`, "Who writes and who executes a plan", "Story generation work").

The owner, 2026-12-31, verbatim: "also do the scans detect the sky area? if they don't then they should, also the
ground and everything in between. so that we can decide where stars go, where flying or swimming or walking things
go etc."

Mode detailed: the AI scan's contract changes, three persisted formats get a new version, and the stage and the
writer read a new fact.

**Approval:** open. The plan is written on the recommended answers to Q1 to Q7 (section "Questions for the owner").
An answer that differs changes the plan and needs a new revision.

**Prerequisites:**
- PR #299 "night stars of light" is merged. `lib/features/theater/effects/domain/star_sky.dart` exists only there.
- The slot of Q6 has come: plan B "Effect pieces and props" is merged.
- The executor then replaces the baseline by the `main` it starts from and rereads the files named here.

## Outcome and scope

**Today** (checked at the baseline):
- The scan finds figures, the picture's title, description and tags, and drawn suns, moons, stars and clouds. Its
  instructions exclude the ground and the sky by name (`scan_request.dart`: "Not: the ground, the sky, …").
- The stage guesses:
  - the stars use the upper 30 % of the picture (`StarSky.skyShare`: "the stage knows no sky area of a picture");
  - the light rig mixes `sky` at the top with `ground` at the bottom;
  - the rainbow's legs end at a fixed height ("the stage knows no horizon", `light_bow.dart`).
- The writer is told: "the ground is usually at y 0.7 to 0.95" (`story_llm_instructions.dart`).

**After this plan:**
1. A scan answers the picture's zones. A zone is a kind and a rough box. The kinds asked for: `sky`, `ground`,
   `water`, `wall`, `floor`.
2. The zones are part of the picture's description. The family sees them on the picture and can correct them. The
   family's zones win over a later scan.
3. A stage set screen that stands on the picture gets the zones in its own coordinates, at play time.
4. The night's added stars keep to the open sky: above the ground, never on the meadow or the lake.
5. The writer's request names each place's ground, open sky and water in the numbers the writer places figures with.
6. A picture without zones (never scanned, scanned before this plan, or without a clear sky and ground) plays and is
   written for exactly as today.

**Acceptance:**
- On the made-up drawings the default model finds the zones within the bar of T3.
- The figures the scan finds are no worse than before, on the same inputs.
- A night scene on a picture with a ground zone shows no added star below the ground's top edge.
- A request for a place with zones holds its zone line; a request without zones is byte-identical to today's.
- All gates of "Verification" pass.

**Not in this plan** (follow-ups, each a line in `TASKS.md`):
- F1: the stage's light and weather follow the zones: the light rig's sky and ground mix, the `sky` and `ground`
  wash regions, the rainbow's legs, lightning's ground band, rain and snow landing on the ground line, shadows on
  the ground.
- F2: a figure's way of moving (walks, flies, swims) as a figure fact, with the basic figure animation (M6); the
  stage set editor and the stage set drafts offering the zone that fits a figure.
- F3: zones suggested on the device without the AI (colour bands at the top and bottom), for families without AI.
- F4: a ground line that follows hills (a profile instead of a box edge), if T3 measures the need.
- F5: `.story` export and import carry the zones of the pictures a story plays on (decided in that plan).
- F6: zones of a stage set that differ from its picture's, and zones for paper screens.

**Hard rules that apply:**
- Privacy: the scan stays one request per drawing, sends only the straightened drawing, only after consent, never in
  the background, with `provider.data_collection: "deny"`. This plan adds no request and no new data sent.
- "Creativity is king" (owner, 2026-12-30): zones inform. The stage never moves a figure the writer or the family
  placed, the validator never rejects a position for its zone, and the writer is told it may break the rule when the
  story wants it.
- No migrations before the public release (`CLAUDE.md`, "Hard rules").
- No real drawing, nor anything made from one, is committed.

## Repository and architecture

Working directory for every command: the repository root. Flutter and `gh` need the prefixes of `CLAUDE.local.md`.

### Who owns what

| Concept | Owner | Where |
| --- | --- | --- |
| The zone kinds and their one reading (what counts as open sky, as ground, as indoors) | `resources` | new `lib/features/resources/domain/zone_kinds.dart`, exported by `resources.dart` (like `LightTags`, `SkyTags`) |
| A picture's zones, their rules, the family's corrections | `drawings`, part `library` | new `library/domain/picture_zones.dart`; a field of `DrawingDescription` |
| Asking for zones and reading the answer | `drawings`, part `ai_scan` | `ai_scan/data/ai/scan_request.dart`, `scan_response.dart` |
| A screen's zones (the picture's, mapped into the screen) | `stories`, part `stage_sets` | new `stage_sets/domain/screen_zones.dart`; lookup in `data/` |
| The stage's reading of zones | `theater`, part `effects` (the type) and `lighting` (the port) | new `effects/domain/stage_zones.dart`, `lighting/domain/stage_zone_reader.dart` |
| The writer's zone line | `stories`, part `writing` | `StoryPlace`, the request text |

No new module, no new dependency between modules or parts, no cycle:
- `stage_sets` already reads `drawings`' `FigureCatalog`;
- the stage already gets a picture's facts through `TheaterImages`;
- `resources` stays pure and uses nothing.

This is the path the plate lights and the drawn clouds take today (`DrawingLight` → `PlateScreenLight` →
`StageLightSource`). The zones follow it with one difference: they belong to the picture, not to a plate, because
cutting a figure out moves no sky.

```mermaid
flowchart LR
  AI["OpenRouter (vision slot)"] -->|"answer: drawing.zones"| SCAN["drawings/ai_scan: scanRequest, parseScan"]:::changed
  SCAN --> DESC["drawings/library: DrawingDescription.zones"]:::changed
  EDIT["drawings/ai_scan: zone_fields (the family corrects)"]:::new --> DESC
  DESC -->|"FigureCatalog.drawingMetadata"| LOOK["stories/stage_sets: screenZones, ZoneLookup"]:::new
  LOOK --> PLACE["stories/writing: StoryPlace.zones, the place line"]:::changed
  LOOK --> IMG["theater/performance: stage_theater_images"]:::changed
  IMG -->|"TheaterImages.zones"| PORT["theater/lighting: StageZoneReader"]:::new
  PORT --> STARS["theater/effects: star sky region"]:::changed
  KINDS["resources: ZoneKinds"]:::new -.-> DESC
  KINDS -.-> LOOK
  KINDS -.-> PORT
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
```
Green = new, yellow = changed. Dotted = uses the vocabulary. The web stage reads the same port from its pack (T6).

### The zone model (binding)

`resources/domain/zone_kinds.dart`, pure:
- The known kinds, as string ids: `sky`, `ground`, `water`, `wall`, `floor`.
- A kind is an open id (ADR-0026, ADR-0030's style): any non-empty word of lower-case letters, digits and `_` is
  well-formed and kept. A kind this version doesn't know has no reading and is reported, never dropped.
- The readings, one place for all modules: `isGround(kind)` (`ground`, `floor`), `isWater`, `isSky`,
  `isIndoors(kind)` (`wall`, `floor`).

`drawings/library/domain/picture_zones.dart`, pure:
```dart
final class PictureZone {
  final String kind;          // an open id, see ZoneKinds
  final NormRect box;         // 0..1 of the straightened drawing, like a figure's box
  final UnknownFields unknown; // keys a newer version wrote, kept (ADR-0026)
}
final class PictureZones {
  final List<PictureZone> zones; // in the answer's order; several of one kind are allowed (two ponds)
  static final none;             // no zones: every reader falls back to today's rules
}
```
- Zones may overlap (a pond inside the meadow). Where two hold a point, the smaller box is the more specific one.
- The band between the sky and the ground ("everything in between") is not stored. It is derived: the open sky of
  an outdoor picture is everything above the ground's top edge that is no water. The AI is asked for `sky` only
  where a sky is drawn or painted (the blue strip at the top); blank paper above the meadow is open sky by
  derivation.
- A picture with `wall` or `floor` and no `sky` is indoors for the zones' readers: no open sky.
- A picture with no zones is not an error: a single figure on blank paper, a pattern, a portrait.
- Limits: the request asks for at most 8 zones; the parser keeps every one (the scan's rule: cut and drop nothing).
  A zone whose box is unusable is kept in the extras and not in `zones`.

### The scan contract (scan format 3 → 4)

`scanFormatVersion = 4`. The answer's `drawing` object gets one required field (the schema's subset stays as
ADR-0017 sets it: closed objects, every field required, no null, no limits in the schema):
```
drawing.zones: list of { kind: choice(sky, ground, water, wall, floor, unknown), box: list of numbers }
```
- The instructions get a paragraph ZONES after LIGHTS. The line "Not: the ground, the sky, …" stays: zones are no
  figures. T3 settles the wording by measurement; the starting text:
  > ZONES: the large areas of the picture, at most 8, each with a box like a figure's: "sky" (a sky that is drawn or
  > painted), "ground" (what the figures stand on outdoors: a meadow, a street, sand, snow), "water" (a lake, the
  > sea, a river, a pond), "wall" and "floor" (in a room). Leave out what is not drawn: blank paper is no zone. An
  > empty list when the picture has no such areas.
- `parseScan` reads `drawing.zones` with `FieldReader` (the box rule of the figures: clamped, corners swapped,
  thousandths read, the value as written kept when changed). An unknown kind word is kept as the zone's kind when it
  is a well-formed id, otherwise in the extras. A missing `zones` key reads as none.
- The gateway's content checks need no change: the answer adds no free text.

### Stored formats (each bumps, none migrates)

| Format | Constant | Change | An older value |
| --- | --- | --- | --- |
| The scan record's JSON | `analysisRecordVersion` 3 → 4 (`analysis_codec.dart`) | `drawing.zones` | reads as before, without zones |
| The picture's description | `descriptionVersion` 3 → 4 (`metadata_codec.dart`) | `zones`, and `zones` among the fields the family edited | reads as before, without zones |
| A sample drawing's JSON | its version constant in `sample_drawing_codec.dart` + 1 | `zones` in the description it carries | the pack is rebuilt; the strict reader rejects the old pack as it does today |
| The web stage pack | `stagePackVersion` 1 → 2 (`webplayer/webstage/lib/src/stage_pack.dart`) | `zones` per drawing | the reader's existing version error; packs are rebuilt by `build_web_stage.py` |

- No migration and no new reader for old versions (owner, 2026-12-30). The codecs already read a missing key as
  "none"; nothing is added for old data, and none of it is rewritten.
- A record or description of a newer version keeps its unknown keys, as today.
- The JSON Schemas and fixtures of each format are updated in the same task as its codec.
- No drift schema change is expected (the values live in JSON columns). Stop if one is needed.
- No story format, stage set format or looks definitions change.

### Applying a scan, and whose value wins

- `DrawingDescription.of(findings)` takes the zones. `DrawingDescriptionField` gets `zones`.
- The existing rule holds (`apply_rules.dart`): a scan sets the zones only when the family has not edited them. The
  family's zones stay until the family takes "As the AI saw it" in the results pager (the existing undo).
- `AppliedAnalysis` records the description before and after, as for every field. No new mechanism.
- Unknown kinds are listed by the scan's unknowns report (`scan_unknowns.dart`).

### Showing and correcting the zones

One place, reused everywhere (`CLAUDE.md`, "Reuse screens and flows"): the picture's page of "Check the AI's
results" (`AiResultsPager`), which the Picture page already opens.
- New `ai_scan/presentation/zone_fields.dart`, beside `light_fields.dart`: the picture on its `DrawingMat` with the
  zones drawn over it as `OverlayMark`s in the look's overlay colours, each with its kind's name.
- The family can: drag a zone's edges, change its kind (the five known kinds), remove it, add one. Edits are written
  at once and mark `zones` as the family's, like the pager's other fields. "As the AI saw it" brings the scan's back.
- A picture without a scan shows no zones and "Add an area": zones by hand work without AI.
- No parent gate: correcting the scan is no delete (owner, 2026-12-25).
- Touch targets at least 48 points; German and English strings in `app_en.arb` and `app_de.arb`.
- The design (layout, wording, the handles' look, the names of the kinds for a child) is a Fable subagent's task,
  built from `themes`' components by the design system's section 10.

### Into a screen and onto the stage

- `stage_sets/domain/screen_zones.dart`: `ScreenZone { kind, left, top, right, bottom }` in 0..1 of the screen, and
  the port `ZoneLookup.plateZones(FigureRef plate)`. Play-time only, never stored in a stage set.
- `stage_sets/data/`: the lookup reads `FigureCatalog.drawingMetadata(drawing)?.description?.zones` and maps each
  box with the mapping `LibraryLightLookup._plateOf` already has (the plate contained and centred, clamped). Move
  that mapping to a shared private helper; don't copy it.
- A `PaperScreenBase` has no zones. A wide stage set has its zones per screen.
- `effects/domain/stage_zones.dart`, pure: `StageZones` built from zones in the picture's coordinates, with the
  readings the stage needs. `ZoneKinds` gives the meaning; this file gives the geometry:
  - `groundTop`: the smallest top edge of the zones that are ground or water; null without one;
  - `openSky`: the band from the picture's top to `groundTop`; null when the picture is indoors or has no
    `groundTop` and no `sky` zone; with a `sky` zone and no ground, the sky zone's band;
  - `StageZones.none`.
- `lighting/domain/stage_zone_reader.dart`: `StageZoneReader.zones(DrawingRef) → Future<StageZones>`, beside the
  light, cloud and setting readers. `TheaterImages` implements it.
- Every `TheaterImages` gets `zones`: `performance/presentation/stage_theater_images.dart` (from the stage set
  lookup, or a whole drawing's own zones), `lib/app/demo/demo_images.dart` (none), the web stage's pack, the tests'
  fakes.

### The stars

`star_sky.dart` has one function for the stars' region (PR #299's seam). It takes the scene's `StageZones`:
- with an `openSky` at least 15 % of the picture high: the stars spread over it, kept 4 % of the height above
  `groundTop`; their number stays the sky's `count`;
- otherwise today's rule (`skyShare`), unchanged.

Drawn stars still win, and a room still gets none (`defaultStarSky` is untouched).

### The writer

`StoryPlace` gets `zones` (the screen's `ScreenZone`s), filled where its `lights` are filled.
- A place with zones gets one more short line in the request, in the writer's own position numbers. Starting form,
  settled by the Fable subagent in T8: `ground from y 0.62; water x 0.50-0.90 y 0.70-0.90; open sky above y 0.62`.
- The instructions' sentence "the ground is usually at y 0.7 to 0.95" stays for places without the line, and gains:
  a place's own line counts where it is given; walking figures stand on the ground, flying ones belong in the open
  sky, swimming ones in the water, unless the story wants it otherwise.
- A request for places without zones is byte-identical to today's (golden).
- The request must stay under `requestLimit` (22,000 characters; the longest eval request is at 21,316 after PR
  #299). At most 60 characters per place line; a place with more zones names the largest of each kind. Stop if the
  longest eval request passes 21,800.
- `lib/features/stories/writing` is past its size mark (9,410 lines, mark 9,000). T8 adds at most 80 lines there
  and records the number in the execution notes and the PR, with the named next cut (plan writer-pipeline's).

## Decisions

| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| D1 How zones are found | The AI scan answers them in its one request | The model already sees the picture and names its setting; no extra request, a few answer tokens. On-device colour analysis can't tell a blue lake from a blue sky, fails on pencil drawings and blank-paper skies, and knows no room. A second request doubles the cost. | Q1, recommended |
| D2 A zone's shape | A kind and a rough box | The scan's boxes are measured and its parser handles them; ADR-0017 takes no masks or polygons from the AI. A hill's exact line is F4, added as an optional key without breaking the format. | Q2, recommended |
| D3 The band in between | Derived, not asked for | Blank paper has no edge a model can box reliably; "above the ground" is exact once the ground is known. | plan |
| D4 Where zones are stored | In the picture's description, raw in the scan record | The description already has the family-wins rule, the edit and the undo. A stage set field would copy a fact of the picture and go stale when the family corrects it. | repo (ADR-0014, ADR-0017) |
| D5 How they reach the stage | At play time, through the stage set lookup and `TheaterImages` | The plate lights' path (ADR-0036, ADR-0040); nothing new to wire. | repo |
| D6 The vocabulary | Open ids with readings in `resources` | Three modules read the kinds; one reading keeps them agreeing (ADR-0020, like `LightTags`). | repo, ADR-0026 |
| D7 Old pictures | No zones, today's rules; never rescanned automatically | No migration before the release; a scan is never sent in the background. "Ask the AI again" on the picture brings zones. | Q7, `CLAUDE.md` |
| D8 First uses | The stars and the writer's request | They answer the request's two halves: where stars go, where figures go. The light, weather and shadow uses change many goldens and are F1. | Q4, recommended |
| D9 Correcting | In "Check the AI's results", no gate, also by hand without a scan | A wrong sky must be fixable by the family; reuses the pager. | Q5, recommended |
| D10 Real drawings in the measurement | Only through the app's own request path with the default model, numbers only | The owner's rule of 2026-12-23. Nothing made from them is committed, and no real drawing or its answer goes to an Anthropic model or is opened by the agent session. | `FIRST_DRAFT.md` |
| D11 The ADR | New ADR-0043, one amendment each to ADR-0017 and ADR-0014 | The zone model, its owner and its path outlive the plan. | architecture check |

**Architecture check** (`isaqb-software-architect`, planning mode, 2026-12-31): the concept has one owner
(`drawings`); the stored fact has one place (the description); the vocabulary sits where the other shared readings
sit; the three types follow the lights' chain, each in its module's coordinates; no new dependency, so the level-1
diagram and `architecture-rules.json` don't change. Two findings went into the plan: the plate-to-screen mapping is
shared, not copied (T6), and the stage's zone type lives in `effects`, the stage's bottom part, so `weather` and
`stage` can take it in F1 without a new part dependency.

## Questions for the owner

Each has the recommended answer the plan is written on.

**Answered by the owner on 2026-12-31:** "approve the picture zones plan as recommended": Q1 to Q7 as recommended.

- **Q1. How should the zones be found?** Recommended: the AI scan answers them in the request it already sends.
  It costs no extra request (today about 0.08 cent a drawing; the answer grows by a few dozen tokens, an estimate T3 measures). Alternatives:
  on the device only (free and offline, but it can't tell sky from water or see a room); both (the AI answers, the
  device sharpens the edges), which T3 can recommend as F4 if the boxes prove too rough.
- **Q2. Is a rough box per zone enough to start with?** Recommended: yes. A meadow with hills gets a box whose top
  is the highest hill. T3 measures how far that is off; F4 would add a line that follows the hills.
- **Q3. Budget: up to 1.00 USD?** 0.60 USD for measuring the scan's wording (T3) and 0.40 USD for the writer's live
  check (T8). Recommended: yes. The planning cost 0 USD.
- **Q4. First scope: the stars and the writer's placement; light, weather and shadows after it (F1)?** Recommended:
  yes. F1 changes how every lit scene looks and gets its own plan with pictures for you to compare.
- **Q5. May the family correct the zones, without the parent gate, and add them by hand without AI?** Recommended:
  yes, on the picture's page of "Check the AI's results".
- **Q6. The slot: after plan B "Effect pieces and props", before the figure parts spike and the basic figure
  animation?** Recommended: yes. The animation then knows where the ground is, and the new demo stories, the final
  round and the beta's pictures all carry zones. Alternative: right after "Themes & design", before plan B: the stars
  get their sky sooner, and plan B waits for it.
- **Q7. Pictures scanned before this plan get zones only when the family asks the AI again. Fine?** Recommended:
  yes. A scan is never sent by itself, and before the release old data may be thrown away. The sample pack is
  rebuilt with zones.

## Tasks

One branch `feat/picture-zones`, one PR. After every task: a line in "Execution notes (nonbinding)" and a commit.
Adjacent tests, fixtures, schemas, goldens, generated l10n and `*.g.dart` files may be edited in every task.

### T1 — The vocabulary and the model
- Behavior: "The zone model" above. `DrawingFindings` and `DrawingDescription` get `zones`
  (`PictureZones.none` by default); `DrawingDescriptionField.zones`.
- Paths: `lib/features/resources/domain/zone_kinds.dart` (new), `lib/features/resources/resources.dart`,
  `lib/features/drawings/library/domain/picture_zones.dart` (new), `drawing_analysis.dart`, `metadata.dart`,
  `library/library.dart`, `library_model.dart`, `drawings_model.dart` (export `PictureZone`, `PictureZones`), tests
  under `test/features/resources/` and `test/features/drawings/library/`.
- Check: `flutter test test/features/resources test/features/drawings/library` → green;
  `python3 scripts/check_boundaries.py` → no failure.

### T2 — The scan asks, reads and stores
- Depends on: T1.
- Behavior: "The scan contract" and "Stored formats" (the record and the description). The apply rule and the
  unknowns report as in "Applying a scan".
- Paths: `lib/features/drawings/ai_scan/data/ai/scan_request.dart`, `scan_response.dart`, `answer_reading.dart`,
  `ai_scan/domain/scan_unknowns.dart`, `library/data/analysis_codec.dart`, `metadata_codec.dart`,
  `library/domain/apply_rules.dart`, `stored_analysis.dart`, the formats' JSON Schemas and fixtures, the recorded
  scan answers under `test/` that the dry-run evaluations replay (extended with `zones`, made-up drawings only).
- Check: `flutter test test/features/drawings test/eval/ai_scan_eval_dry_run_test.dart` → green, with new cases:
  zones read; an unknown kind kept and reported; an unusable box kept in the extras; a missing key; an answer of
  format 3 replayed; a description the family edited not overwritten.
- Stop if: a drift schema change is needed, or the gateway's schema subset rejects the new field.

### T3 — Measure the wording (live, up to 0.60 USD)
- Depends on: T2.
- Behavior:
  - Ground truth for the 17 made-up photos: `test/fixtures/drawings/photos/zones.json`, in the shape of
    `lights.json` (kind and box per zone, judgement calls marked `optional`), written by looking at the made-up
    photos. For the real drawings: a truth file inside the local `samples/` folder, written by the owner or by a
    script from the owner's marks, never committed and never opened by the agent session.
  - Harness `test/eval/picture_zones_eval.dart` with `_test.dart` (skipped without a key, never in CI) and a
    dry-run test (in CI): the app's own request path, as `ai_scan_eval`.
  - Before the first paid send, read every input (`check-eval-inputs`): names, languages, the photos' order.
  - Runs: the 17 made-up photos with the default model and with `anthropic/claude-haiku-5.5`; the real drawings
    with the default model only (D10). Format 3 and format 4 on the same inputs, shown side by side.
  - Numbers per model: zones found and missed per kind, wrong kinds, the ground's top edge error in % of the
    picture's height, box IoU, pictures without zones answered as such; and for the figures, before against after:
    count, box IoU against `expected.json`, names and roles changed; answer tokens and cost per drawing.
  - Up to three wording rounds. The wording with the best numbers becomes the instructions' paragraph.
- Bar: with the default model on the made-up photos, the ground's top edge within 6 % of the height on at least
  80 % of the photos that have a ground; no wrong `sky`/`water` swap on more than one photo; the figures' numbers
  not worse than format 3 beyond the run-to-run spread (measured by one repeat).
- Paths: the files above, `docs/evaluations/picture-zones.md` (new; numbers, the wordings, the made-up photos'
  answers; for the real drawings numbers only), `docs/evaluations/index.md`.
- Check: the dry-run test green; the report lists every run with its cost; the sum is at most 0.60 USD.
- Stop if: the bar is missed after three rounds. Report the numbers with the options (the device sharpening the
  edges, a ground line instead of a box, another model) and wait for the owner. T4 to T8 don't start.

### T4 — The sample pack and the developer fixtures carry zones
- Depends on: T3.
- Behavior: the sample drawing JSON's version + 1 with `zones`; the eight sample drawings' zones come from
  `zones.json`; the pack is rebuilt by its builder (`pack_sample_drawings.dart` and the script that calls it).
- Paths: `lib/features/drawings/library/data/sample_drawing_codec.dart`, `pack_sample_drawings.dart`,
  `library/domain/sample_drawings.dart`, the pack's files under `assets/`, its tests.
- Check: `flutter test test/features/drawings` → green; `python3 scripts/fetch_assets.py --check` unchanged.

### T5 — The family sees and corrects the zones (design on Fable)
- Depends on: T2.
- Behavior: "Showing and correcting the zones".
- Paths: `lib/features/drawings/ai_scan/presentation/zone_fields.dart` (new), `ai_results_pager.dart`,
  `drawing_fields.dart`, `ai_labels.dart`, `lib/core/l10n/app_en.arb`, `app_de.arb`, widget tests at phone and
  tablet sizes in both orientations with goldens in the four looks, one integration test
  `integration_test/picture_zones_test.dart` (a picture with recorded zones: move the ground's edge, change a kind,
  add one, undo).
- Check: `flutter test test/features/drawings/ai_scan` → green; the integration test runs on the Android phone and
  tablet in CI.

### T6 — Into a screen and onto the stage
- Depends on: T1.
- Behavior: "Into a screen and onto the stage". The web stage pack's version 2.
- Paths: `lib/features/stories/stage_sets/domain/screen_zones.dart` (new), `stage_sets/data/library_light_lookup.dart`
  (the shared mapping; a `library_zone_lookup.dart` beside it), `stage_sets.dart` and its model entry,
  `lib/features/theater/effects/domain/stage_zones.dart` (new), `effects_model.dart`,
  `lib/features/theater/lighting/domain/stage_zone_reader.dart` (new), `lighting_model.dart`,
  `lib/features/theater/stage/domain/theater_images.dart`,
  `lib/features/theater/performance/presentation/stage_theater_images.dart`, `lib/app/demo/demo_images.dart`,
  `webplayer/webstage/lib/src/stage_pack.dart`, `scripts/build_web_stage.py` if it names the pack's keys,
  `test/support/` fakes, tests.
- Check: `flutter test test/features/stories/stage_sets test/features/theater test/architecture` → green;
  `(cd webplayer/webstage && flutter analyze && flutter test)` → green;
  `python3 scripts/build_web_stage.py --check` → passes; `python3 scripts/check_boundaries.py` → no failure.
- Stop if: the boundary check asks for a new part dependency.

### T7 — The stars keep to the open sky
- Depends on: T6, PR #299.
- Behavior: "The stars". Stage goldens: a night on a made-up picture with a low ground, with a high ground (stars
  fall back), with a lake, in a room, without zones (unchanged from today, tolerance 0).
- Paths: `lib/features/theater/effects/domain/star_sky.dart`, `effects/presentation/star_lights.dart`,
  `lib/features/theater/lighting/presentation/stage_lights.dart`, their tests and goldens.
- Check: `flutter test test/features/theater` → green; the golden without zones is byte-identical.

### T8 — The writer knows each place's zones (on Fable, live check up to 0.40 USD)
- Depends on: T6.
- Behavior: "The writer". The Fable subagent settles the line's form and the instruction sentence, rewrites the
  request goldens, and runs a live check with the default writer: the same eight made-up inputs with and without
  the zone line, shown side by side with their inputs; it counts walking figures placed on the ground, flying ones
  in the open sky, swimming ones in the water, and reads the stories for anything the line made worse.
- Paths: `lib/features/stories/writing/domain/story_request.dart`, the request text and
  `writing/data/llm/story_llm_instructions.dart`, `writing/data/stage_requests.dart`, where `StoryPlace.lights` is
  filled, the request goldens, `docs/evaluations/picture-zones.md` (the check's numbers).
- Check: `flutter test test/features/stories/writing` → green; the request without zones is byte-identical; the
  longest eval request stays at or under 21,800 characters; the check's cost is at most 0.40 USD.
- Stop if: the line makes the stories worse in the subagent's reading; then ship T1 to T7 without it and report.

### T9 — Documentation
- Depends on: T1 to T8.
- Behavior:
  - New `docs/architecture/adr/0043-picture-zones.md` (accepted with this plan's approval): the model, the owner,
    the path to the stage, the derived band, open kinds, family wins, nothing stored in a stage set; listed in
    `adr/index.md`. Take the next free number if 0043 is taken by then.
  - Amendments: ADR-0017 (scan format 4, the ZONES paragraph, the record's version 4), ADR-0014 (description
    format 4).
  - Module pages `docs/modules/drawings.md`, `stories.md`, `theater.md` ("The night's stars"), `resources.md`, with
    this plan's diagram, without the colour marks, on `drawings.md`.
  - `docs/log.md`, `TASKS.md` (the task ticked, F1 to F6 as lines), the owner's checks listed.
  - `document-with-okf` as an impact check; `FIRST_DRAFT.md` only if a product decision changed while building.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` → no new warning.

### T10 — Delivery
- Depends on: T9.
- Behavior: the batch pipeline's steps for a single plan (`CLAUDE.md`): all gates, `/code-review` at medium effort
  with confirmed findings fixed, the PR from `pr-summary` with head-commit links, CI green, a merge commit, the
  `Done` line.
- Pending manual acceptance, listed in the PR: the owner's device check (a scan of a picture with a meadow and a
  lake; the zones on the results page; a night story on it; a new story placed on it).

## Verification

- Local gates, all from "Build & test" in `CLAUDE.md`: `dart format --output=none --set-exit-if-changed lib test
  integration_test test_driver`, `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`,
  `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the web stage's own checks, the OKF validator.
- CI: `checks` and `platform` (Android phone and tablet) green. No native change, so no local iOS run; the nightly
  run covers iOS.
- Runtime evidence, not mocks: T3's live numbers for the scan, T8's live check for the writer, T7's stage goldens.
- Size marks: `PAST MARK` lines are recorded in the execution notes and the PR with the named next cut.

## Authority

- Edits to the paths named in the tasks, adjacent tests, fixtures, schemas, goldens and generated files.
- The local checks above with their ordinary outputs.
- Agreed extensions, with this plan's approval:
  - live AI requests through the app's own request path with the evaluation key: T3 up to 0.60 USD, T8 up to 0.40
    USD, 1.00 USD in all; made-up drawings with every model named, real drawings from the local `samples/` only
    with the default model, only their numbers kept;
  - VCS: the branch `feat/picture-zones`, commits, pushes, one PR, its merge by the batch pipeline's rules.
- Not authorized: a new dependency, a new module or part dependency, a drift schema change, a store or key service
  change, any spend above the budget. Each is a stop for the owner.
- Blocking questions: none once Q1 to Q7 are answered; the plan runs on the recommended answers.

## Review

Revision 1 — self-review (stranger test) done; architecture check with `isaqb-software-architect` done; submitted
with Q1 to Q7 for the owner's answers and approval.

Input for revision 2 (owner, 2027-01-02, verbatim): "for the zones and weather: moon, star, clouds, sun may only be
placed in empty skyzone. boats and swimming things can only be placed on water zones. flying things however can fly
above everything. make sure the plan researches sensible defaults for everything and logical rules following my given
examples." Scope and open points: `TASKS.md`, the plans by Fable from 2027-01-03.
