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
- Start (2026-12-27): T1 and T2 only, on `feat/fact-cards` from `origin/main` 7e6a6bbc (with plan 5's `Done` commit aec5ee51); T3 waits for plans 6 and 7. Nothing in the tree was changed before the start. The plan's baseline b25b0636 is older; nothing it relies on for T1 and T2 changed.
- Adaptations and decisions for T1 and T2 (2026-12-27), each with its reason:
  - **Four audiences** (owner, 2026-12-27; plan story-audiences, proposed in PR #236): instead of the optional "youngest audience", every fact carries `audiences`, the list of audiences it suits (`little`, `child`, `teen`, `adult`; open ids, an unknown one reads as `child`). Reason: the coordinator's brief asked for a level that covers `little` and for "which audiences each fact suits"; a list needs no ordering rule in the reader. 54 facts suit `little` (one short concrete thing: an animal, a sound, a size, a colour), 124 start at `child`, 2 are `teen` and `adult` only (Decision 6).
  - **Groups:** each fact has a `group` (17: pets, farm, wild, sea, insects, birds, dinosaurs, weather, sky, plants, vehicles, buildings, food, body, history, music, colours), so the guard test can check "at least six, none over 30". The deal does not read it.
  - **Subjects:** the top-level `subjects` section is the synonym table (subject id → English and German words and, where one exists, a tag id such as `kind:cat` or `lightsource:moon`); facts name subject ids. Reason: one word list per subject instead of one per fact.
  - **Ids** are camelCase like the craft cards' (`koalaSleep`).
  - **Different hosts** is checked as different organisations (the registered domain), so two sites of one publisher never pair.
  - **Britannica** (named in the plan) and several museums answer an automated reader with 403 and are no source of any fact; the sources are zoos, museums, space agencies, weather services, universities and science magazines that could be read.
  - **Plan 7, revision 2** (PR #234) drops the spice cards. For T3 later: a fact is dealt by its subject match alone and carried by the craft core's rule 11; no spice id is stored. T3 is unchanged here.
- T1 done (2026-12-27; cf2c145d, 772f0d37): `assets/stories/playwright/facts.json` (180 facts, 231 subjects, 360 source links on 143 hosts), its schema `story-facts.v1.schema.json` beside the cards' schema, the guard test `test/features/stories/playwright/fact_cards_guard_test.dart` (8 tests, pass) and the record `docs/evaluations/fact-cards.md`. 339 candidates drafted: 180 kept, 9 in a named reserve (confirmed the same way), 150 dropped (71 with one source only, 60 with no readable source, 4 disputed, 4 popular claims without a find, 4 too gory or sad, 7 not understandable at five). The bar was not lowered; the stop rule did not trigger. Checks: the guard test, `dart format`, `flutter analyze`, `flutter test` (the whole suite, 4946 passed), boundaries (0 violations), SPDX, the OKF validator (conformant). The page's line in `docs/evaluations/index.md` is T4's.
- T2 done as far as it is this session's (2026-12-27): every fact's two sources were fetched again and read against the final German and English wording; 12 facts were reworded to what both pages say and 5 got a replaced source (table in the record, "The second pass"); none fell for being wrong. The owner's 20 (ten German, ten English, `random.Random(20261227)`) are in the record, "The owner's spot check", and handed to the coordinator. **Open, the owner's step:** the spot check itself and applying its answers (Decision 5).
- Delivery intent (2026-12-27): push `feat/fact-cards` to `origin` (new remote branch, no PR: T3 and T4 follow after plans 6 and 7).
- Delivery result (2026-12-27): pushed `feat/fact-cards` to `origin` at 8239ef4e (new branch, no PR). Handed back to the coordinator with the owner's 20. Remaining: the owner's spot check (T2), T3 after plans 6 and 7, T4.
- Owner's spot check done (2026-12-27): the owner read the 20 and doubted none ("The given facts are okay."), so no recheck and no third pass (Decision 5). His other answer: "try to limit the facts list to interesting facts, not random stuff. research specifically most interesting, surprising facts and facts that are great to spin or weave into the fabric of stories. […] Just try to find the most interetsing one which also fit well into certain genres or story types." The coordinator ordered a curation pass on this branch: replace the flat facts, keep 180 and every check, add a genre and tone fit and a story hook to each fact, keep the four audiences.
- Curation pass, the list (2026-12-27; 0 USD, web reading only): 65 flat facts set aside (a classification, a measure, a word's origin, a school-book explanation or a plain habit; all confirmed, none wrong, listed in the record as a second reserve), 115 stay, 65 new ones researched for surprise and story use. 113 new candidates: 65 kept, 1 to the reserve, 47 dropped (24 with one source only, 17 with no readable source, 6 left out by choice). Each new fact: two pages of different organisations, the passages read, own wording in both languages, then both pages read again against the final text (14 narrowed, 10 with a replaced source; table in the record). Now 58 facts suit `little`, 120 `child`, 2 `teen` and up; 230 subjects (27 new, e.g. frog, raven, squirrel, ghost, letter); every group has 6 to 25 facts.
- Curation pass, decisions, each with its reason:
  - **`fits`** (new field of a fact): two to four ids of the tone and genre cards in `cards.json`. Tones and genres only, as the owner asked; a hook says more about a plot than a story idea's id.
  - **`hook`** (new field): one line, at most 120 characters, English only like the cards' texts, since it is an instruction to the playwright and never shown or spoken. It is a suggestion, not a checked claim.
  - **A preference, not a filter:** for T3, a fact whose `fits` names the story's tone or genre is preferred among the matching ones; without one any matching fact may be dealt. An unknown id is kept and skipped (ADR-0026).
  - **Format stays version 1:** the list is not merged or shipped, and both fields are optional additions to the schema.
  - **Guard test:** two new tests (10 in all): every `fits` id is a tone or genre card and every such card has at least ten facts; every fact has a hook of its own in one line. Coverage: funny 91, detective 58, dreamy 48, calm 44, fable 43, exciting 40, fairyTale 38, slapstick 38, spooky 35, serious 35, sadHopeful 33, rhyme 23, musical 21, ballad 21, unbearablyBoring 13.
  - **For T3:** hand the hook to the playwright with the fact, marked as an idea it may ignore ("What the deal needs to know" in the record).
- Curation pass, checks (2026-12-27; 0e3e27f0, 0dec0fac): the guard test 10 of 10, `dart format` 0 changed, `flutter analyze` no issues, `flutter test` 4948 passed, `check_boundaries.py` 0 violations, `check_spdx.py` 0 missing, the docs validator conformant (5 tolerated warnings, none new). The record `docs/evaluations/fact-cards.md` has the curation pass (what was set aside and why, the new facts' second pass, the coverage per tone and genre, the 47 dropped) and each fact's fits and hook.
- Delivery intent (2026-12-27): push `feat/fact-cards` to `origin` (the existing remote branch, fast-forward, no PR).
- Delivery result (2026-12-27): pushed `feat/fact-cards` to `origin` at c0ef1a1a (no PR). Handed back to the coordinator. Remaining: T3 after plans 6 and 7 (with `fits` and `hook`), T4.
- Resumed (2026-12-29) on `feat/fact-cards` at f6f261f2 (`origin/main` with plan 7 new-cards, PR #259, and "Themes & design" plans 1 and 2 merged in by the coordinator; the tree clean). T1, T2 and the curation pass confirmed by their checks: the guard test, the record. Remaining: T3, T4, the delivery.
- Adjustments to what plan 7 delivered (2026-12-29), each with its reason:
  - **The two new cards:** the guard test asks every tone and genre card for at least ten facts, and `sarcastic` and `narrated` had none. 15 facts with room for one more card got `sarcastic` (a reputation that is wrong, a boast that falls flat, a long wait for little) and 18 got `narrated` (what a stage can show without a word); no text, hook, audience or source changed. The record's coverage table has both.
  - **The craft core stays as measured:** plan 7 holds the shipped core to the study's deck key for key (`craft_cards_test.dart`, Decision 1 there) and to a size mark. "Use no fact that wasn't given" therefore went into the step card `play`, which is the pipeline's own: "Facts: nobody states a fact about the real world as true, unless it stands below under "True facts you may use". None from memory." It stands in every play's instructions, with or without facts. Not checked live (0 USD, no paid request in this plan); the final round's facts on and off read it.
  - **`CraftDeck.cardFor` and `StoryRequest.forAudience`:** the request as an audience reads it keeps its fact deck and seed, so the facts are the same before and after; the facts are dealt for the same audience id the cards are read for.
  - **The child preamble and the names in a play:** nothing to adapt. A fact is matched against the listed name and what the figure is, as the commission lists them, before the playwright renames a figure.
  - **The critic's heads `names` and `fresh`:** no evaluation ran in this plan, so nothing uses them here; plan 11 reads facts on and off with them.
- T3 decisions (2026-12-29), each with its reason:
  - **Where the facts are dealt:** in `writing`'s `commissionOf`, from `StoryRequest.factDeck` with `StoryRequest.factSeed` (a random seed per request from `StoryMaterial`, a fixed one in tests). Reason: the audience is known only there, and one request must deal the same facts for the cost estimate and the write. `DealtCards.facts` holds them and `PlayCommission.facts` reads them, as the plan names both.
  - **No facts in a change round:** the play is written, and a fact that comes late would only be added. The stager's and the single-call writer's requests hold none either (the plan gives them to the play step).
  - **The match's file:** `matchFacts` is in `playwright/domain/fact_match.dart`, the types in `fact_card.dart` as planned. Reason: `deal.dart` needs the types and the match needs the commission's figures, which need `deal.dart`; one file would close an import circle.
  - **Tags:** a tag the table names matches as it is; of a prefixed tag only the word of `kind:` is read as a word (a colour, style or setting word names no subject: "orange" is no fruit there); a tag of the family's own is read as words.
  - **Whose figures:** the family's own figures; the library's candidates only when there are no others (a fact about a figure the play may not cast is wasted).
  - **Never two alike:** besides the plan's "never two on the same subject" (no shared subject id at all), never two through one matched word, as the record asked ("Eis").
  - **The hook** goes to the playwright with its fact as "An idea for it, yours to ignore"; the heading says to let at most one fact matter, or none, and to add and change nothing (Decision 4 and the craft core's rule 11).
  - **A broken fact file fails the write visibly,** like the craft cards (review G5's rule), and the reader refuses it whole, as the schema says.
  - **One word left the list:** the German "See" under `sea` (a lake as often as the sea).
  - **A check the plan did not name:** no fact's text or hook has a word the language check blocks for an audience the fact suits (a play that uses the fact's words must pass its audience's check); it passes for all 180.
- T3 deviation (2026-12-29): the acceptance "the request-size test of plan 7 still passes with two facts" cannot hold as written. Plan 7's deck leaves the little ones' largest German deal at about 8,900 characters of its 9,000 without any fact (about 8,780 before the play step's new line), and two facts with their hooks take up to 700. The test of plan 7 is unchanged and passes without facts; a second test holds the largest deal with the two longest facts under 9,700 (measured before the code review's rewording of the rule, which adds 35 characters: 9,587 for `little` in German, 9,299 `child`, 8,547 to 9,237 the others) and the wish sheet under a third of the material plus the facts' 700. The other route, cutting the hooks or dealing one fact, would undo the owner's curation pass or the plan's "up to two". A follow-up in `TASKS.md` has the final round read the little ones' plays.
- T3 done (2026-12-29; 37e75aa5): `fact_card.dart`, `fact_match.dart`, `fact_deck_codec.dart`, `bundled_fact_deck.dart`, `fact_deck_provider.dart`; `DealtCards.facts`, `PlayCommission.facts`; `StoryRequest.factDeck` and `factSeed`, `commissionOf(…, facts:)`, `StoryMaterial(facts:, factSeed:)`, `storyMaterialProvider`; the wish sheet's section and the step card `play`. Tests: `fact_match_test.dart` (11: the plan's cases), `fact_deck_codec_test.dart` (7), `play_commission_facts_test.dart` (5), one more each in `openrouter_playwright_test.dart`, `request_size_test.dart` and `write_story_pipeline_test.dart`. Checks: `flutter test test/features/stories/playwright test/features/stories/writing` all passed; `check_boundaries.py` 0 violations (the size mark of `stories/writing` is past: 9,082 lines against 9,000, 9,011 before this plan; a warning, in `TASKS.md`); `flutter analyze` no issues.
- T4 done (2026-12-29): `docs/modules/stories.md` ("Fact cards (plan fact-cards)", the part's files and entry, the commission), the glossary's "Fact card", the page's line in `docs/evaluations/index.md`, the record (the two new cards' coverage, "How the deal uses the list"), `docs/log.md`, `TASKS.md` (the line ticked, the owner's check and three follow-ups). `document-with-okf` as an impact check found two more: the part's entry list and a note "As built: fact cards" in ADR-0038 (its decision 2 named fact cards among the craft card files; they have their own). The docs validator: conformant, the five tolerated warnings, none new.
- Gates and code review (2026-12-29): `git fetch`: `origin/main` has nothing the branch lacks (2d1c27ac). The whole suite once before the review: one failure, a maker test that took `craftDeckOverrides(deck).single` (the fixture now also overrides the fact deck; the test takes `.first`). `/code-review` at medium effort on 37e75aa5 and 920fbe60: six findings, five fixed, one listed:
  - fixed: a change round's instructions held the rule "no fact unless listed" without a list, so a revision could strip or reword the play's fact: the change round's task now says a fact the play states was given and checked and keeps its meaning;
  - fixed: the cold edit (the steps `planPlayEdit`, not the shipped ones) did not know the facts: it is given their texts, without the hooks, to keep their meaning;
  - fixed: the word of a `kind:` tag was read in the story's language (`kind:wand` would have met the German "Wand"): it is read against the English words in every story;
  - fixed: "never two through one matched word" depended on the order of the draw: two facts now never share a matched word or tag;
  - fixed: the rule in the step card `play` could collide with the family's own lines or wish: it now begins "apart from the family's own words";
  - fixed in part: the list's `lightsource:` tags could not match, since the request keeps a figure's light word in its own field: the match counts it as the tag. The 12 `setting:` tags stay unmatched (the plan matches figures, not places): a follow-up in `TASKS.md`.
- Input check (2026-12-29; the owner the same day: "make sure to always check input for any test or evaluation cases properly, otherwise the results may be totally wrong"): this plan sent no paid request and compared no stories, so no result of it rests on set M. What its tests rest on, read and named:
  - **The meadow fixture** (`writing_fixtures.dart`: a rabbit "Hoppel", a ball, a tree, an owl, a cat "Mimi") names what its figures are in German only and carries no kind tag from the list; the tests say so (an English story over it is dealt no fact) and use it for the German deal only.
  - **The fact list** is the plan's own input: the reader's test holds that it reads whole with no note, that every subject has words in both languages and that no fact has a word the language check blocks for its audiences.
  - **Set M under the fact deal** (`test/eval/story_quality/facts_on_set_m_test.dart`, a dry run in every `flutter test`): all 17 made-up drawings are dealt a fact in German and in English; in English only through the kind tags, since the scan answers name the figures in German (plan new-cards' finding), with fewer facts within reach for six drawings (`pencil-robots-sideways` 9 against 19). The casts are crowded (4 to 14 figures, scenery among them), so a fact is often about the sun, a tree or a cloud and not about who the play is about. Plan final-round's "facts on and off" must read this next to its numbers, or deal facts to the figures that carry the story.
  - The coordinator's input-check report (`…/scratchpad/input-check/report.md`) did not exist yet when this was written.
- Final gates (2026-12-29, on aac4c224): `dart format` 0 changed; `flutter analyze` no issues; `flutter test` 5,494 passed, 67 skipped, 0 failed (and the new `facts_on_set_m_test.dart`); `check_boundaries.py` 0 violations (the size mark of `stories/writing` past, as noted); `check_spdx.py` 0 missing; `check_licenses.sh` passed (no dependency changed); `check_website.py`, `check_store_texts.py` 0 problems; the docs validator conformant. Spend: 0 USD; `budget.json` and the ledger unchanged. No pairs page: the plan compares no stories. Pending: CI; the owner's reading of stories with a fact (with plan final-round's T0 stories).
- Delivery intent (2026-12-29): push `feat/fact-cards` to `origin` (fast-forward of the existing remote branch) and open the pull request against `main`; no merge by this session (the coordinator watches CI and merges).
- Delivery result (2026-12-29): pushed `feat/fact-cards` to `origin` at 1ae8defd; pull request #261 opened against `main` (https://github.com/AlSherif/kritzel-theater/pull/261). Not merged and CI not awaited by this session: the coordinator watches CI and merges. This note is a local commit, not pushed (no notes-only push); the next step is CI, the merge, then the `Done` line.
- Done: merged as PR #261 (merge commit 7f1868e1, 2026-12-29; the Android phone shard's flaky light test "weather as light" passed on its second rerun). Not to be resumed.
