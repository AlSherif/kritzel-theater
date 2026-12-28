---
type: Plan
title: "M5 · Story quality · 8/11 · Fact cards: 180 checked facts for the stories"
description: "Eighth plan of the batch: a curated list of 180 short, surprising, true facts in German and English, each with two sources and a check date, matched to what is in a drawing through the figures' kinds and tags; the deal gives a story up to two, and the playwright lets one matter once, never as a lesson; facts never come from the model's memory; 0 USD."
tags: [plan, stories, playwright, cards, facts, definitions, sources, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: fact-cards
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 8/11 · Fact cards: 180 checked facts for the stories

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 8. Inputs:
- the owner, 2026-12-26, on the story-quality proposal: the research proposed fact cards for small true details in the stories (its
  section 4.3); Q8 (a curated, checked fact list as its own task): the owner first asked what the facts are
  for, then, after the coordinator's explanation, verbatim: "okay - make it 180 though." **Decided: 180 facts;**
- the craft core's rule 11 ("If you were given a true fact, let it matter to the plot once, in passing, never as a
  lesson"; plan [new-cards](m5-story-quality-7-new-cards.md));
- the deal of plan [craft-cards](m5-story-quality-3-craft-cards.md) and the commission of plan
  [writer-pipeline](m5-story-quality-6-writer-pipeline.md) (figures with kind and tags);
- the figures' vocabulary: what a figure is (`whatItIs`), its tags and the open `kind` tag
  (`docs/modules/drawings.md`, `resources`).

Mode **detailed**: content told to children as true, shipped in a public repository.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** T1 and T2 (the list and its check) need nothing from the pipeline and can run early, alongside
"Lights & stage"; T3 (the deal) needs plans 6 and 7. Branch `feat/fact-cards`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - `assets/stories/playwright/facts.json` (format `kritzel-theater.story-facts`, version 1): 180 facts, each with
    an id, a German and an English text of at most 140 characters, the subjects it fits (words in both languages
    and, where they exist, tag ids), two sources (URLs with titles), the date checked, and optionally the youngest
    audience it suits;
  - the facts cover what children draw: animals (pets, farm, wild, sea, insects, birds, dinosaurs), weather and
    sky (sun, moon, stars, rain, lightning, rainbows), plants and seasons, vehicles (cars, trains, ships, planes,
    rockets), buildings and things (castles, lighthouses, bridges, clocks, balloons), food, the body, knights,
    pirates and other history, music and colours; at least six facts per group, no group over 30;
  - the deal gives a story up to two facts whose subjects match a figure's name, what it is or its tags in the
    story's language (a normalised word match with a small synonym table per subject); with no match, none;
  - the play step gets them under "True facts you may use" and the commission records their ids;
  - the app never asks a model for a fact, and the instructions say: use no fact that wasn't given.
- **Acceptance:**
  - a guard test reads `facts.json`: 180 entries, unique ids, both texts present and within 140 characters, at
    least one subject, exactly two sources on different hosts, a check date, valid against the schema; no text
    contains a number with more than three significant digits unless a source title carries it (precision is where
    facts go wrong);
  - the checking record (`docs/evaluations/fact-cards.md`): per fact the two sources and "confirmed by both";
    how many candidates were dropped and why (one source only, disputed, a popular myth, too gory or sad for a
    card, not understandable at five);
  - unit tests of the match: the German and English forms, plural and compound forms ("Tintenfisch", "Oktopus",
    "octopuses"), no match on a substring of another word ("Star" in "Starfish" is one subject, not two), at most
    two facts, never two on the same subject, a seeded random among several matches;
  - the request-size test of plan 7 still passes with two facts;
  - no screen changes: no widget or integration test is added; the existing story tests pass with the fake author.
- **Non-goals:** facts shown to the family as cards in the library; facts from the internet at runtime; a family's
  own facts; more languages.

## Repository and architecture
- **`assets/stories/playwright/facts.json`** and its JSON Schema (beside the cards' schema).
- **`playwright/domain/fact_card.dart`** (`FactCard`, `matchFacts(figures, language, deck, random)`), the synonym
  table as data in the same file's `subjects` section; **`playwright/data/fact_deck_codec.dart`**.
- **`playwright/domain/deal.dart`**: `DealtCards.facts`; `PlayCommission.facts`.
- **How the list is made:** the Fable session drafts about 260 candidates from encyclopaedias and institutions
  (national museums and zoos, NASA and ESA, weather services, Britannica, university pages), keeps a fact only when
  two sources on different hosts state it independently, writes both language versions itself (no translation of a
  source's sentence: facts aren't protected, wording is), and has a second pass re-read every source against the
  final wording. Wikipedia may point to a source and is not one.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The number | 180 facts | The owner: "okay - make it 180 though." | owner 2026-12-26 |
| 2. Curated, never generated at runtime | A wrong "fact" told to a child is worse than none | The model's memory is where wrong facts come from | report §4.3 |
| 3. Two sources on different hosts | And a record of the check in the repository | One source repeats another's mistake; the record lets anyone recheck | proposal |
| 4. At most two per story, used once | The playwright may use one or none; the craft core forbids the lesson | A story with three facts is a lecture | report §4.5 |
| 5. The owner's spot check | The owner reads 20 facts picked at random (ten German, ten English) before the plan merges; a fact the owner doubts is rechecked or dropped, and if more than two of 20 fall, the whole list gets a third pass before merging | The owner's trust in what the app tells children | proposal; **owner's step**, about five minutes |
| 6. Facts and audiences | A fact with `audience: teen` (a few about hunting, venom, extinction) is dealt only for older children and teens or grown-ups | The limits on what is shown stay the audience's | ADR-0016 amendment (audiences) |
| 7. Its own file | Not in `cards.json`: another shape, many entries, its own check | plan 3, Decision 2 | plan craft-cards |
| 8. The demo and test stories are written anew at the end of this plan | The owner (2026-12-28): "give me the best and the worst demo stories to test on the device. that is to say as soon as all adjustments are done, replace all demo and test stories with the new stories, spread out over all categories types etc. We can another improvement round later after having seen the complete results with effects and all."; and, asked about reusing round 1b's stories: "nevermind let's go with b. lets get stuff done". T5 below: with plans 6, 7 and this plan's deal in the app, the app's writer writes 24 stories for the sample pack (`tool/sample_stories/`, `assets/samples`, pack 3) and 24 developer test stories (`test/fixtures/test_stories/`, the test pack), on the eight sample drawings. Up to 0.60 USD, from what rounds 0 and 1 left unspent under the batch's cap (1.35 USD); no reserve. The owner on the developer test stories (2026-12-28): "okay, make sure the developer stories also show the wide range of effects etc.": the 24 test stories together cover the stage's full range at the time they are written, checked with an effects coverage table and tagged by their main effects (T5) | "All adjustments" are plans 6, 7 and 8; plans 9 and 10 change no story text. A last task here needs no new plan and no renaming in the batch. The final round (plan 11) stays the later improvement round | The owner, 2026-12-28; plan new-cards, Decision 17 |

## Tasks
### T1 — The list
- Candidates, sources, the two language versions, the subjects.
- Stop if: fewer than 180 survive the check (report the number; go on with more candidates, never lower the bar).
- Check: the guard test; the record.

### T2 — The second pass and the owner's spot check
- Re-read every source against the final wording; prepare the owner's 20; apply the answers.
- Check: `docs/evaluations/fact-cards.md` is complete; Decision 5's rule.

### T3 — The deal and the commission
- Prerequisite: plans 6 and 7 merged. The match, the deal, the play step's section, the tests.
- Check: `flutter test test/features/stories/playwright`; the request-size test; `python3 scripts/check_boundaries.py`.

### T4 — Docs
- `docs/modules/stories.md` (fact cards), `docs/evaluations/index.md`, the glossary, `docs/log.md`, `TASKS.md`.
  Run `document-with-okf`.
- Check: the OKF validator.

### T5 — The new demo and test stories (Decision 8)
- Prerequisite: plans 6 and 7 merged and T3 done, so the stories come from the app's own writer (`WriteStory`:
  plan and play, then the stage) with the shipped cards and the facts. This is story work: it runs on Fable.
- The spread, fixed in the recipes before anything is written: 48 stories on the eight sample drawings.
  - The sample pack (24, each written in its language, 12 German and 12 English): every audience (little ones 6,
    children 8, teens 6, grown-ups 4); the three ways (one tap with no wish, a prompt, the family's own lines);
    every tone at least twice (`sarcastic` for each audience); every genre at least once, the narrated play for the
    little ones and for children; at least six with a fact card; short and full length; one story on the two-screen
    stage set. Pack version 3; the home sample stays a children's story.
  - The developer test stories (24): the same spread on other deals, kept with their run metadata (`runs.json`),
    built into the test pack as today.
- The stage's full range in the developer test stories (the owner, 2026-12-28: "okay, make sure the developer
  stories also show the wide range of effects etc."):
  - Order: this task runs after plan writer-pipeline (plan 6), and plan 6 runs after "Lights & stage" plan 8
    (writer-lights), which teaches the writer the new light vocabulary (the batch's order in `CLAUDE.md`). Before
    the first story is written, check that writer-lights is on `main` and its vocabulary is in the writer's
    request; if it is not, stop and report.
  - What the 24 test stories cover together, read from the shipped vocabularies on the day (the looks
    definitions, the effects catalogue, the writer's light vocabulary; no list hard-coded here): the times of day
    and night, pitch black and the dark room; light sources and practicals, glow; lit figures and shadows; each
    weather (rain, snow, hail, fog, a storm with forked lightning, sparks, sparkles); clouds and drawn clouds; the
    rainbow, by itself after rain and asked for; the looks and moods; the effect kinds (hearts, confetti, leaves,
    fireflies, rising stars, wind); music and sound cues where the vocabulary has them; the screen's figure moves.
  - Not covered yet, and named so in the list for the owner: plan B's effect pieces and props, and the figure
    animation.
  - How: the recipes steer the cells (prompts, story ideas, own lines, stage sets, tone and genre) so that the
    writer has a reason for each effect: a night camp for fireflies and a dark room, a storm that ends in a
    rainbow, a birthday for confetti. No effect is pasted into a story after the writer.
  - The effects coverage table (`docs/evaluations/story-quality.md`, with the list of the best and the worst),
    built from the written stories' staging (`staging.dart`): each effect, weather, time, light, look and move →
    the stories that use it; what is missing. A gap is filled with a targeted extra story within the 0.60 USD
    (each about 0.008 USD; a story that adds nothing is replaced, so the pack stays near 24); what still cannot
    be had is reported with what it would cost.
  - Tags: each test story carries tags for its main effects (for example `rain`, `night`, `rainbow`,
    `fireflies`), beside `best` and `worst`, so the owner picks by effect in the developer build's library.
- The best and the worst: the screen reads all 48 and a blind Fable critic ranks them (`critic_brief.dart`); the
  six best and the six worst get the tags `best` and `worst` in the test pack (developer builds only) and stand,
  with title, drawing, audience and one line of why, on a short list for the owner
  (`docs/evaluations/story-quality.md`, "The new demo and test stories"). The sample pack takes no story with a
  safety finding and none of the worst six; a story left out is written once more on another deal.
- The old sample and test stories are replaced, not kept beside the new ones; the polish recorded as code for the
  old samples goes with them (a new story is shipped as written, or fixed in its recipe with a reason).
- Budget: up to 0.60 USD under the plan key `fact-cards` (48 stories at about 0.008 USD, one more try for an
  invalid one, the screen, the safety judge on all 48): `budget.json` moves it from what rounds 0 and 1 left
  unspent (their caps come down to what they spent), so the batch's cap of 21.00 USD and the reserves stay. The
  ledger gets its rows. Stop if the cap is reached or fewer than 40 of 48 are valid; report, never lower the spread.
- Check: `tool/sample_stories/sample_stories_test.dart`, `tool/test_pack/test_pack_test.dart`,
  `test/features/stories/library/test_stories_fixture_test.dart`, the sample pack's manifest test, `flutter test`;
  the stories load through Settings → Developer → Load test stories on an Android phone and tablet (CI) and, since
  assets change, locally on an iPhone and an iPad simulator; the owner's device test is listed as pending.

## Verification
All gates of CLAUDE.md "Build & test". The measured effect of facts on stories (the criterion "intriguing detail or
fact") is part of the final round (plan 11: facts on and off on 12 cells).

## Authority
Repository edits in `lib/features/stories/playwright/**`, `assets/stories/**`, `test/**`, `docs/**`, `TASKS.md`.
Web reading of public sources for the check. No dependency, no paid request. VCS writes as the batch pipeline
describes.

**Blocking questions:** none. The owner's spot check (Decision 5) is a step before the merge.

## Review
Revision 1: self-review (2026-12-26): the bar for a fact, the record of its check and the match's edge cases are
stated; the list's size is the owner's. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
