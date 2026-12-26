---
type: Plan
title: "M5 · Story quality · 10/11 · A story keeps its making: storage format v8"
description: "Tenth plan of the batch: story storage format v8 adds, all optional, the brief's length, spice and fact ids and the story's plan text, so \"write again\" keeps the family's length, the review can say what was dealt, and a change round on a reopened story has the plan; schema, fixtures and a v7 → v8 migration that only raises the version; after v7 of \"Themes & design\" is on main; 0 USD."
tags: [plan, stories, library, script, format, migration, brief, plan, v8, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: story-keeps-its-making
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 10/11 · A story keeps its making: storage format v8

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 10. Inputs:
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decision 6 and finding P6;
- the hard rule (CLAUDE.md): any change to the persisted format bumps its version, updates its JSON Schema and
  fixtures and adds a migration so old stories and `.story` files still load;
- story format **v7** of "Themes & design", plan
  [one-tap-from-anywhere](m5-themes-design-8-one-tap-from-anywhere.md) ([ADR-0035](../architecture/adr/0035-what-the-family-asked-everyone-plays.md):
  "later bumps are v8"): `brief.everyonePlays`, `brief.leftOut`;
- `lib/features/stories/library/domain/story.dart` (`Story`, `StoryBrief`, `StoryBriefLimits`),
  `lib/features/stories/library/data/` (`story_format_reader.dart`, `story_format_writer.dart`,
  `story_format_migrations.dart`, `schema/story.v6.schema.json`), `docs/modules/stories.md`, "Storage format v6";
- plans [writer-pipeline](m5-story-quality-6-writer-pipeline.md) (the plan lives in the session only) and
  [new-cards](m5-story-quality-7-new-cards.md), [fact-cards](m5-story-quality-8-fact-cards.md) (what is dealt).

Mode **detailed**: a persisted format.

**When and where:** after plans 6 to 8 **and after "Themes & design" plan 8 (v7) is merged**. If that batch is
still running, this plan waits; the coordinator settles the order. Branch `feat/story-keeps-its-making`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - v8, all new keys optional:
    - `brief.length`: `"short"` or `"full"` when the family chose one (an open string: another value is kept);
    - `brief.spice`: the dealt spice's id; `brief.facts`: the dealt facts' ids (at most two);
    - `plan` on the story: `{ "text": <the plan as written>, "writer": <the writer model's id> }`;
  - `schema/story.v8.schema.json`; fixtures `test/fixtures/stories/v8/` with made-up content; the v7 → v8 migration
    raises the version and adds nothing; every v1 to v7 fixture still loads and migrates;
  - `WriteStory` stores the deal and the plan with a written story; a change round on a reopened story passes the
    stored plan to the playwright; "write again" keeps `brief.length` and deals a new spice and new facts;
  - the review shows one quiet line under the title when a story has them: "Told as: Sarcastic · with a wish taken
    literally" (the tone's and the spice's labels); a spice id the app doesn't know is not shown;
  - the plan is never shown to the family, never logged, and stays on the device.
- **Acceptance:**
  - format tests: v8 round-trips; an unknown key beside the new ones is kept (ADR-0026); a `plan.text` of 6,000
    code points stores, a longer one is refused at the gateway's cap before it gets here (asked for: 1,500);
    v1–v7 fixtures migrate to v8 and read the same as before; a v8 story with none of the new keys equals its v7
    form but for the version;
  - `validate` of the schema on every v8 fixture; the schema is listed where the others are;
  - unit tests: `WriteStory` stores the deal and plan; the change round uses a stored plan; "write again" keeps the
    length;
  - widget tests of the review at phone and tablet sizes (portrait, landscape): the line with and without a spice,
    German and English, no overflow;
  - `integration_test/make_story_test.dart` passes; a story written before this plan opens and plays on Android
    phone and tablet in CI (the existing migration integration test, extended by a v7 fixture);
  - the sample pack and the test pack load unchanged (their stories stay at their version and migrate on read).
- **Non-goals:** storing the play (ADR-0038, decision 6: the script is the truth); a `.story` export's content
  (the sharing plan decides whether a brief and a plan travel; until then the export leaves `plan` out, as it
  leaves the brief out if it does today: read `docs/modules/stories.md` and keep that rule); showing the plan.

## Repository and architecture
- **Domain:** `story.dart` (`StoryBrief.length`, `spice`, `facts`; `Story.plan` as `StoryPlanRecord(text, writer)`
  in `stories/library/domain`; it is a record of text, not `playwright`'s `StoryPlan`: `library` doesn't depend on
  `playwright`); `StoryBriefLimits` (`maxFacts` 8, `maxPlanLength` 6,000).
- **Data:** the reader, the writer, the migration, the schema; `story_storage_codec.dart`.
- **Writing:** `write_story_use_case.dart` (store, pass the plan on a change, keep the length);
  `writing/domain/story_making.dart` if the draft is built there.
- **Maker:** `story_review_screen.dart` (the line), `app_en.arb`, `app_de.arb` (`reviewToldAs`).

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. v8, additive | Optional keys, a migration that only raises the version | "Themes & design takes v7"; the format names what it holds instead of hiding it in `extras` | ADR-0035; hard rule |
| 2. The plan as text | The plan's own text and the writer model, not its parsed fields | The parser may improve; the text is what the playwright reads again | ADR-0038, decision 3 of plan 6 |
| 3. The play is not stored | Derived from the script | The editor changes lines; two copies would disagree | ADR-0038, decision 6 |
| 4. Never cut | The stored cap is four times what is asked for; a longer text is refused upstream | Owner, 2026-12-15 | project rule |
| 5. What the family sees | Tone and spice labels in one line on the review; no plan, no beats | The spice explains why this story is odd; the plan would spoil a second viewing | proposal |

## Tasks
### T1 — The format
- Domain fields, schema, reader, writer, migration, fixtures, tests.
- Stop if: v7 is not on `main` (wait), or v7's shape differs from ADR-0035's (adapt and note it).
- Check: `flutter test test/features/stories/library`; the schema validation test.

### T2 — Writing
- Store, change round, "write again".
- Check: `flutter test test/features/stories/writing`.

### T3 — The review's line
- The widget, strings, widget tests.
- Check: `flutter test test/features/stories/maker`.

### T4 — Docs
- `docs/modules/stories.md` ("Storage format v8": the new keys, the migration table), ADR-0038 (decision 6 built),
  ADR-0022's or the format's page list of versions, `CLAUDE.md` only if it names the current version,
  `docs/log.md`, `TASKS.md`. Run `document-with-okf`.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test"; the story integration tests on Android phone and tablet in CI.

## Authority
Repository edits in `lib/features/stories/**`, `lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `docs/**`,
`TASKS.md`, `CLAUDE.md`. A persisted format bump with its migration: approved with the batch (v8, additive). No
dependency, no paid request. VCS writes as the batch pipeline describes.

**Blocking questions:** none.

## Review
Revision 1: self-review (2026-12-26): the bump is additive, waits for v7, and `library` gains no dependency on
`playwright`. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
