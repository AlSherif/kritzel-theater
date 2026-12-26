---
type: Plan
title: "M5 · Story quality · 7/11 · New cards: voices, forms, open premises, spice, \"sarcastic\" and the child preamble"
description: "Seventh plan of the batch: the cards round 1 kept ship in the app: the craft core, tones as voices, genres as forms, the 25 ideas as open premises without a named twist, 15 spices dealt at random, a German and an English language card, public-domain exemplars (Sherlock Holmes for the detective genre) and our own device notes for protected authors, the new tone \"Sarcastic\" for all three audiences with its looks, every softener line removed from the cards, and the reworded child preamble with unchanged hard limits; 0 USD."
tags: [plan, stories, playwright, cards, tones, genres, ideas, spice, exemplars, sarcastic, ai_access, safety, preamble, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: new-cards
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 7/11 · New cards: voices, forms, open premises, spice, "sarcastic" and the child preamble

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 7. Inputs:
- round 1's decision record and its cards in `test/eval/story_quality/cards/` (plan
  [round-1-variants](m5-story-quality-4-round-1-variants.md)); only what the stop rule kept ships;
- plans [craft-cards](m5-story-quality-3-craft-cards.md) (format, deck) and
  [writer-pipeline](m5-story-quality-6-writer-pipeline.md) (the steps that read the cards);
- the owner's answers of 2026-12-26, verbatim:
  - Q3 (reword the child preamble as proposed, hard limits unchanged, with the safety verdict of the old and new
    wording side by side before it ships): "okay";
  - Q6 (ideas without named twists, tones as voices, genres as forms, labels unchanged): "of course";
  - Q7: "okay great, would love to have some douglas addams or terry pratchett examples but alright. Sherlock
    holmes can go well for detective stories - we should have that genre btw.";
  - Q9 ("sarcastic" for all three audiences): "sure";
- `lib/features/ai_access/safety/domain/preambles.dart` (`kidSafePreamble`, "word for word" since plan
  parent-consent), the theater's tone looks (`ToneLooks`, moved to `playwright` by plan 3).

Mode **detailed**: the safety preamble's wording changes (a hard-rule area, the owner's decision), third-party
texts ship in the app, and every story changes.

**Runs on Fable** (CLAUDE.md, "Story generation work").

**When and where:** after plan 6 and the owner's look at round 1's safety table. Branch `feat/new-cards`. It
touches `stories/playwright`, `stories/maker` (one more chip), `ai_access/safety` and assets, not `theater`: it can
run alongside "Lights & stage" and "Themes & design" (whose plan 12 restyles "Make a story": the second to merge
adapts).

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - `assets/stories/playwright/cards.json` (minor version raised) holds: the craft core; 9 tones as voices; 7
    genres as forms; 25 ideas as open premises; 15 spices; the language cards `de` and `en`; per card the ids of
    its exemplars or device notes; the conflict order (audience limits → the family's own words → genre form → tone
    voice → idea → spice) as a line of the core;
  - `assets/stories/playwright/exemplars/` holds the public-domain exemplars (two to six lines each, German and
    English) with `sources.json`, and `devices/` our own device notes; the `detective` genre's exemplars are short
    Sherlock Holmes passages in English and a German original for German stories;
  - the deal picks, per story: the family's cards (or random ones for "Surprise me": a tone, sometimes a genre, an
    idea), one spice, one exemplar or note per card in the story's language, the audience's text of a card where it
    has one, the language card; the same deal never repeats an exemplar twice in a row on one device (kept in
    memory for the app run);
  - the tone `sarcastic` ("Sarcastic" / "Sarkastisch") is a chip in "Make a story" for every audience, with the
    mood `cheerful` and start looks from `funny`'s, the flat variants of `unbearablyBoring` on call;
  - no card says "nobody is hurt", "never frightening", "keep it kind" or names its twist or moral;
  - the child preamble's third and fourth bullets are the new wording (quoted in plan 4); every other bullet, the
    teen and adult preambles' limits, the word check and the parent's extra rules are unchanged; the teen and
    adult preambles gain one line each on register (two-level writing; dry humour allowed);
  - the labels families see for the existing tones, genres and ideas are unchanged.
- **Acceptance:**
  - unit tests: the shipped deck is valid against its schema; every tone, genre and idea of plan 3's deck is still
    there by id (a brief that stores an old id still works); `sarcastic` has a text per audience and a common one;
    the deal is deterministic for a seeded random, picks exactly one spice, never an exemplar of another language,
    and falls back to the common text for an unknown audience id; a guard test finds no softener phrase and no
    "twist"/"moral" answer in any idea (a word list of the removed phrases);
  - the references guard of plan 1 covers `assets/stories/playwright/exemplars/` (author, death year, edition,
    source; public domain in the EU, the UK and the US) and fails on a file without an entry; a second guard
    compares every device note with a block list of its author's best-known phrases and fails on a run of five or
    more shared words;
  - the request stays within the gateway's limits: the play step's instructions and input for the largest deal are
    under 9,000 characters (a test builds it);
  - `test/features/ai_access/safety`: the preambles' tests pin the new wording; the hard-limit sentences ("Never
    include personal data …", "Never guess or say who a real person is …", the format rule, the picture rule) are
    byte-identical to before (a test compares them with the old constants);
  - the scan is not harmed by the shared preamble: the scan's dry-run evals pass, and the recorded-answer tests of
    `drawings/ai_scan` pass unchanged;
  - widget tests of "Make a story" at phone and tablet sizes, portrait and landscape: nine tone chips fit, the new
    chip's label in German and English; a golden or layout test at the smallest phone size shows no overflow;
  - `integration_test/make_story_test.dart` picks "Sarcastic" once (fake author) on Android phone and tablet in CI;
  - `python3 scripts/check_store_texts.py` and `check_website.py` pass (they fail if a legal or store text quotes
    the old preamble).
- **Non-goals:** fact cards (plan 8); a tenth tone or new genres; a change to any hard limit, the word lists or
  the audiences; sample stories rewritten with the new writer (plan 11, after the final round).

## Repository and architecture
- **`assets/stories/playwright/`**: `cards.json`, `exemplars/`, `devices/`, `sources.json`; `pubspec.yaml`.
- **`playwright/domain/`**: `craft_card.dart` (`textByAudience`, `exemplars`), `deal.dart` (spice, exemplar,
  language card, the no-repeat memory behind a small port), `tone_looks.dart` (`sarcastic`).
- **`playwright/data/`**: the codec's new fields; the exemplar loader (texts are loaded lazily, by id).
- **`maker/presentation/story_maker_screen.dart`**: nothing but what the ninth chip needs (the chips come from the
  deck).
- **`ai_access/safety/domain/preambles.dart`**: the two bullets; the register lines.
- **Where the texts come from:** round 1's files, moved, not retyped; every verbatim exemplar is compared with its
  source edition again at the move.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Only what round 1 kept | A card, an exemplar kind or the spice ships only if plan 4's stop rule kept it; a dropped one is listed in the PR with its numbers | The owner approved a measured change | plan 4, Decision 2 |
| 2. The preamble ships with the safety table shown | The PR shows round 1's safety table (old and new wording side by side); the plan stops before T4 if the new wording had a breach the old one hadn't | The owner, Q3: "okay", with the verdict side by side before it ships | owner 2026-12-26 |
| 3. One preamble for every request | The child preamble stays one text for the scan and the stories; the new bullets speak of "stories" and don't change what a scan is asked | A preamble per consumer would let a consumer pick a weaker one (ADR-0016: the gateway puts it first, no consumer can leave it out) | ADR-0016 |
| 4. "Sarcastic" per audience | Young children: irony the stage makes visible, overstatement and understatement, a know-it-all who is wrong, never aimed at someone smaller; older children and teens: dry asides, a narrator who knows the clichés, one sincere line; grown-ups: epigram and satire of vanity, the ending need not console | The owner, Q9: "sure". Children get visible irony from about four, verbal irony from five to six, and tell teasing from meanness only between seven and ten | owner 2026-12-26; report §2.7 |
| 5. Protected authors | Adams and Pratchett: device notes written by us (deadpan absurdity, the aside in the manner of a footnote, the narrator's ironic commentary, escalating logic) on the `funny` and `sarcastic` voice cards and the `slapstick` form card; no name of theirs in a prompt (a name invites imitation of protected text) | The owner, Q7: "would love to have some douglas addams or terry pratchett examples but alright" | owner 2026-12-26 |
| 6. Holmes | Short verbatim passages for `detective` (a deduction from traces, the missing thing as a clue, a clue in plain sight), from Project Gutenberg or Wikisource, checked against the Strand or first book edition; character names stay out of the stories by the exemplar's heading ("for the voice only") and the leak check of plan 4 | The owner, Q7: "Sherlock holmes can go well for detective stories"; Conan Doyle died 1930 | owner 2026-12-26 |
| 7. Exemplars ship in the app | They are assets (a few kilobytes), listed with their sources on the About page's licence list if the page lists third-party texts; public-domain texts need no licence, the list is courtesy and record | Read at runtime by the deal | ADR-0038, P7 |

## Tasks
### T1 — Cards, exemplars, notes
- The files, the codec, the guards.
- Check: `flutter test test/features/stories/playwright test/eval/story_quality/references_guard_test.dart`.

### T2 — The deal
- Spice, exemplar, language card, per-audience text, the memory; `writing` passes the audience id and language.
- Check: the deal's tests; the request-size test.

### T3 — "Sarcastic"
- The card, its looks, the chip; widget and integration tests.
- Check: `flutter test test/features/stories/maker`; CI's Android phone and tablet runs.

### T4 — The preamble
- Prerequisite: Decision 2. The two bullets, the register lines, the tests.
- Stop if: any other bullet would have to change to make the cards work (the owner's question).
- Check: `flutter test test/features/ai_access test/features/drawings/ai_scan`; the scan's dry-run evals;
  `python3 scripts/check_store_texts.py && python3 scripts/check_website.py`.

### T5 — Docs
- `docs/modules/stories.md` (the cards, the deal, the table of card kinds), `docs/modules/ai_access.md` and
  ADR-0016 (an amendment "the child preamble's wording, 2026": the two bullets old and new), FIRST_DRAFT.md (the
  decision with the owner's words), the glossary (spice, exemplar, device note), `docs/log.md`, `TASKS.md`. Run
  `document-with-okf`.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test` on Android phone and tablet in CI. Deferred to the owner:
a "Sarcastic" story for each audience on a phone and a tablet (listed in `TASKS.md`).

## Authority
Repository edits in `lib/features/stories/**`, `lib/features/ai_access/safety/**`, `assets/stories/**`,
`pubspec.yaml`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. The safety preamble's
wording for young children: approved by the owner (Q3) under Decision 2's condition. No dependency, no paid
request. VCS writes as the batch pipeline describes.

**Blocking questions:** none of its own; T4 needs round 1's safety table to meet Decision 2.

## Review
Revision 1: self-review (2026-12-26): the hard limits are pinned byte for byte by a test, the scan is checked
against the shared preamble, and every shipped third-party text has a guard. Approved by the owner 2026-12-26
with the batch.

## Execution notes (nonbinding)
