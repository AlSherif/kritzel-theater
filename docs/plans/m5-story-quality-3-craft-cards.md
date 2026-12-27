---
type: Plan
title: "M5 · Story quality · 3/11 · Craft cards as data: the part playwright"
description: "Third plan of the batch: the tones, genres and story ideas move from Dart constants into versioned definition files with open ids, owned by a new part `stories/playwright` (ADR-0038, decision 2) with a pure deal; every text is today's, word for word, so no story changes; `maker` and `one_tap` read the labels from the new part; 0 USD."
tags: [plan, stories, playwright, writing, definitions, modifiers, refactor, adr, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: craft-cards
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 3/11 · Craft cards as data: the part playwright

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 3. Inputs:
- [ADR-0038](../architecture/adr/0038-a-story-is-a-play-first.md), decision 2 (the part and the cards);
- [ADR-0026](../architecture/adr/0026-robustness-and-extensibility.md) and
  [ADR-0028](../architecture/adr/0028-looks-are-data.md) (open ids, definitions as data), and how the theater's
  looks are loaded (`assets/theater/looks/`, its loader and tests) as the pattern;
- `lib/features/stories/writing/domain/story_modifiers.dart` (554 lines: `storyTones`, `storyGenres`, `storySeeds`,
  `toneMoods`, `ToneLooks`, `moodLooks`).

Mode **detailed**: a new part of `stories` and a new definition format.

**When and where:** after plan 2, or alongside it (no paid step, no overlap with the harness). It can run alongside
"Lights & stage": its plan 8 (writer-lights) edits `look_choices_text.dart`, `effect_menu_text.dart` and the
staging mapper, which this plan doesn't touch; both read `story_request.dart`, where this plan changes only the
import of the modifiers. Branch `feat/craft-cards`.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - `lib/features/stories/playwright/` exists as an enforced part (`playwright → script`), with the entry
    `playwright.dart` and the model entry `playwright_model.dart`;
  - `assets/stories/playwright/cards.json` (format `kritzel-theater.story-craft`, version 1) holds the 8 tones, 7
    genres and 25 ideas with their ids, German and English labels, instruction texts, and per tone its mood and
    start looks; a JSON Schema beside it in `docs/` or the place the looks' schema has;
  - `CraftDeck` (the loaded cards, unmodifiable) and `dealCards(brief, deck, random)` → `DealtCards` (today: the
    brief's tone, genre and idea, or a random idea for "Surprise me", exactly as now);
  - `writing`, `maker` and `one_tap` read cards through the part's entry; `story_modifiers.dart` is gone;
  - a card file with an unknown key, an unknown card kind or a newer minor version loads, keeps what it doesn't
    know and reports it (ADR-0026); a broken file fails the load visibly.
- **Acceptance:**
  - the request text for every tone, genre and idea is byte-identical to before: a golden test builds the wish for
    each of the 40 cards from the old constants (copied into the test as the expected values) and from the deck;
  - unit tests for the loader (unknown keys kept, a broken file refused, the shipped file valid against its schema)
    and the deal (seeded random; an unknown id in the brief kept and left out of the request);
  - widget tests of "Make a story" at phone and tablet sizes, portrait and landscape, still pass with the deck
    loaded from assets (the chips show the same labels in the same order);
  - `integration_test/make_story_test.dart` and `one_tap_story_test.dart` pass on Android phone and tablet in CI;
  - `python3 scripts/check_boundaries.py` passes with the new part in `architecture-rules.json` and in the level-2
    diagram of `docs/modules/stories.md`;
  - `writing` is at least 500 lines smaller.
- **Non-goals:** any new text (plan 7); spices, language cards, exemplars, facts (plans 7 and 8: this plan's format
  has room for them, see Decision 2); the pipeline (plan 6); any change to the story storage format (the brief
  stores ids as plain strings already).

## Repository and architecture
- **Part rules** (`architecture-rules.json`, `parts.stories`): `"playwright": ["script"]`; `writing`, `maker` and
  `one_tap` each gain `playwright`.
- **Domain** (`playwright/domain/`, pure Dart): `craft_card.dart` (`CraftCard`: `kind` as an open string with the
  known kinds `tone`, `genre`, `idea`; `id`; `labels` by language; `text`; `extras`), `tone_looks.dart` (moved),
  `craft_deck.dart`, `deal.dart`.
- **Data** (`playwright/data/`): `craft_deck_codec.dart` (JSON ↔ deck), the asset loader.
- **Presentation** (`playwright/presentation/`): `craftDeckProvider` (a `FutureProvider`, overridden in tests with
  a deck built from the shipped file).
- **Callers:** `writing/domain/story_request.dart` (the wish's modifier lines), `writing/domain/story_session.dart`,
  `maker/presentation/story_maker_screen.dart` (the chips), `one_tap` ("Surprise me"). The deck is loaded once at
  app start with the other definitions (`appOverrides()` wiring as the look vocabulary's).
- **Order of the chips** is the file's order.

```mermaid
flowchart LR
  file["assets/stories/playwright/cards.json (new)"] --> codec["craft_deck_codec (new)"]
  codec --> deck["CraftDeck, dealCards (new, pure)"]
  deck --> request["writing: story_request (changed: reads the deck)"]
  deck --> chips["maker, one_tap (changed: labels from the deck)"]
  old["writing/domain/story_modifiers.dart (removed)"] -.->|"texts moved, word for word"| file
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The part's name | `playwright`: the role that plans, writes and edits the play; `writing` stays the write path and the staging | One part for cards and creative steps: the steps' prompts consume the cards and change with them; two parts (`craft` and `play`) would change together every time | ADR-0038, finding P1 |
| 2. One format with open kinds | `cards.json` lists cards of any `kind`; later kinds (`spice`, `language`, `core`, `exemplar`) and per-audience texts (`textByAudience`) are added by plan 7 as a minor version; fact cards get their own file (plan 8: a different shape and many more entries) | A file per kind would need a loader per kind | ADR-0026 |
| 3. Labels stay in the file | German and English labels in the card, as in the Dart constants today; not in the `.arb` files | A new tone must be one file change; the looks do the same | ADR-0028 |
| 4. No behaviour change | Every text word for word; the golden test is the proof | The texts change in plan 7 with round 1's numbers; mixing a refactor with new texts hides which one changed a story | plan 7 |
| 5. ADR-0038 | Accepted with the batch's approval as far as decision 2; this plan sets its status line and adds the part to the architecture document | The part exists from here on | ADR-0038 |

## Tasks
### T1 — The part, the format, the deck
- The folders and entries; `cards.json` generated once from the constants by a throwaway script (not committed) and
  checked by the golden test; the schema; the codec; the deck; the deal.
- Check: `flutter test test/features/stories/playwright`.

### T2 — Callers
- `writing`, `maker`, `one_tap` read the deck; `story_modifiers.dart` removed; the barrels' `show` lists updated;
  `test/eval/story_modifiers.dart` and the evals that name the constants follow.
- Check: `flutter test`; the golden test; `python3 scripts/check_boundaries.py`.

### T3 — Screens
- Widget tests at phone and tablet sizes (portrait, landscape) for the chips; the integration tests' fake wiring.
- Check: `flutter test test/features/stories/maker`; CI's Android phone and tablet runs.

### T4 — Docs
- `docs/modules/stories.md` (level-2 diagram, a section "Playwright (part)", "Modifiers" moved there),
  `docs/architecture/architecture.md` (§5's row of `stories`, §9: ADR-0038), `docs/architecture/adr/index.md`,
  ADR-0038's status, `CLAUDE.md` ("Project specifics": the parts of `stories`), `docs/log.md`, `TASKS.md`.
  Run `document-with-okf` as an impact check.
- Check: the OKF validator; `python3 scripts/check_boundaries.py` (it compares the diagram with the code).

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test` and `one_tap_story_test` on Android phone and tablet in
CI. No native change: no local iOS run.

## Authority
Repository edits in `lib/features/stories/**`, `lib/app/**` (wiring only), `assets/stories/**`, `pubspec.yaml`
(the asset folder), `architecture-rules.json`, `test/**`, `integration_test/**`, `docs/**`, `CLAUDE.md`,
`TASKS.md`. A new part inside `stories` (no new top-level module): approved with the batch. No dependency, no paid
request. VCS writes as the batch pipeline describes.

**Blocking questions:** none.

## Review
Revision 1: self-review (2026-12-26): the plan changes structure only; the proof of "no story changes" is a test,
and the overlap with "Lights & stage" plan 8 is one import. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
- 2026-12-26: started on `feat/craft-cards` in the worktree `../kritzel-theater-story`, from `origin/main` 7f9c6d31 (PR #229, round 0; the plan's baseline b25b0636 plus the harness, round 0 and "Lights & stage" plan 1: `story_modifiers.dart` and its callers unchanged since the baseline). The working tree was clean; the branch held two local commits, plan 2's push note and `Done` line. Read first: plans 1 and 2's notes and round 0's report; its weak tones and genres and the staging reasons change no text here (Decision 4) and are plan 7's input.
- T1 done (2026-12-26): the part `lib/features/stories/playwright/` (`domain/`: `craft_card.dart`, `craft_deck.dart`, `deal.dart`, `tone_looks.dart`; `data/`: `craft_deck_codec.dart`, `bundled_craft_deck.dart`, `schema/story-craft.v1.schema.json`; `presentation/craft_deck_provider.dart`; the entries `playwright.dart` and `playwright_model.dart`), `assets/stories/playwright/cards.json` (40 cards, written once from the constants by a throwaway test, not committed) and its line in `pubspec.yaml`. Decisions: (1) the deal takes its own `CardPicks`, not a `StoryBrief`: the brief is `library`'s and the part may use `script` only; (2) `dealCards(picks, deck, [pick])` takes the pick as `int Function(int count)` (an index below the count), as "Surprise me" and the one-tap use case already did, not a `Random`: the tests' fixed picks stay; `surpriseIdea(deck, current, pick)` is the deal with `CardPicks.surprise`; (3) the version is one whole number, as the looks' is: "a newer minor version" is a file with a higher number, read as far as understood; (4) a tone card carries `mood` and `looks` as typed fields (`CraftCard.mood`, `.looks`), not in `extras`, which holds only what this version doesn't read; a mood word this version doesn't know is kept there and the writer picks the mood; (5) a card of an unknown kind needs only its kind and id; (6) a broken file is refused whole (`CraftDeckFormatException`), unlike the looks, where a broken definition is skipped: half the cards would write another story; (7) `moodLooks` (story mood → mood look) moved with `ToneLooks` into `tone_looks.dart`; (8) the schema lies beside the codec (`playwright/data/schema/`), where the looks' schema lies; (9) the part's entry exports no `data/` file (the boundary check forbids it): the codec is reached through `craftDeckProvider`, and by tests directly. Check: `flutter test test/features/stories/playwright`, 29 passed.
- T2 done (2026-12-26): `buildStoryRequest` takes the deck (`deck:`, required, so no caller can lose its cards without a compile error) and deals from it; `StoryMaterial` and `OneTapStory` take `Future<CraftDeck> Function()` and read it per request; `story_modifiers.dart` removed, `surpriseSeed` replaced by `playwright`'s `surpriseIdea`; `writing.dart`'s `show` list follows; `architecture-rules.json` (`playwright → script`; `writing`, `maker`, `one_tap` gain it). `story_request.dart` changed in its import, three field types, two getters and the deal (six places). Decisions: (10) `OneTapStory.briefOfIdea` is now a Future (the deck is read from the asset bundle), so the controller's idea path awaits it; cards that can't be read give a brief without an idea, and the request, which reads the same cards, fails the run as before; (11) the old constants are kept word for word as `test/features/stories/playwright/old_story_modifiers.dart`, the golden test's expected values, and the SHA-256 of the whole request text per card (40 cards, 8 combinations, none, unknown ids; German and English: 100 hashes) was written by the old code before the move (`test/fixtures/stories/playwright/request_goldens.json`); (12) outside the plan's listed paths, two harness files under `tool/` (`sample_stories/sample_build.dart`, `test_pack/test_pack_recipes.dart`) named the constants or built a request and follow, or `flutter analyze` fails. `writing`: 8,123 → 7,560 lines (563 fewer), `playwright` 517. Check: the golden test (4 tests) passes; `check_boundaries.py` 0 violations, 8 parts in stories.
- T3 done (2026-12-26): "Make a story" reads the chips from `craftDeckProvider` (the card file's order); while the deck is read a progress wheel (`makerCardsLoading`) stands in their place, which also makes a settling test wait for the cards; cards that can't be read leave the chips away and the write fails. Widget tests in `story_maker_screen_test.dart`: the tones', genres' and ideas' labels and order against the file at the four sizes (phone and tablet, portrait and landscape) in German and English, a new tone as one card (its chip shows, its id and text are sent), the wheel while reading (phone and tablet), unreadable cards. The four widget test files that open the maker or a one-tap way override the provider with the shipped deck (`craft_deck_fixture.dart`: `craftDeckOverrides()`); the integration tests start the app with its real asset bundle and need no fake. Decisions: (13) no load at app start: the provider reads the file on first use and keeps it (as the look catalog's provider does), and the wheel covers the first read; a warm-up in `runKritzelTheater` would need the same in `start_app.dart` and gain one frame; (14) `test/architecture/developer_build_guard_test.dart` lists the new asset folder (its deliberate edit). Pending: `make_story_test` and `one_tap_story_test` on Android phone and tablet in CI.
- T4 done (2026-12-26): `docs/modules/stories.md` (the internal layout, the level-2 diagram with `playwright` and its four arrows, the new section "Playwright (part)", "Modifiers" in "Writing (part)" now points there, the size paragraph), `docs/architecture/architecture.md` (§5's row of `stories`, §9's ADR-0038 line, the glossary's "Craft card"), ADR-0038's status and its line in `adr/index.md`, `CLAUDE.md` ("Project specifics": the parts of `stories`), one line each in `docs/log.md` and `TASKS.md` (ticked). Documentation impact check (`document-with-okf`'s questions, applied by hand): a new part, a new definition format and three changed interfaces (`buildStoryRequest`, `StoryMaterial`, `OneTapStory.briefOfIdea`) touch only the module page, the architecture document's row and glossary and the ADR; no module, external system or module dependency changed, so the context and level-1 diagrams stay; `docs/evaluations/story-modifiers.md` records past rounds by the constants' names and stays as written. OKF validator: conformant (the five known warnings); `check_boundaries.py`: 0 violations, 8 parts in `stories`.
- Follow-up from the coordinator (2026-12-26), not this plan's: "Lights & stage" plan 2 (PR #230) makes `SceneLook()`'s default weather `clear` instead of `neutral` (a scene without a look plays a clear day at noon; only the test helpers of `staging_test` and `signals_test` were changed to name `neutral`). Open for this batch: whether the staging screen counts the default `clear` as a weather the writer chose. The coordinator's recommendation: no, count only the weather and time the writer set explicitly, and record that in the harness, in plan 4 (round-1-variants) or whichever plan next touches `test/eval/story_quality/staging.dart`. This plan touches neither the harness's staging screen nor `SceneLook`.
- Code review done (2026-12-26, `/code-review` at medium effort on the branch): two findings, both confirmed and fixed with tests in `one_tap_story_test.dart`, both from decision (10)'s Future in the one-tap controller. (1) With an empty idea the notice's estimate and the gate's could each draw their own story idea while the cards were still read, so the approved cost could belong to another idea than the one written: the controller keeps the pending brief per prompt and language, and every caller shares one draw. (2) An idea run entered the running phase only after waiting for the brief, so "Go" and the way back were open for that gap: the run counts as running before the wait, the language is read before it, and a controller disposed meanwhile starts no run (`OneTapStopped`).
- Local gates on the final state (2026-12-26): format check clean; `flutter analyze` no issues; `flutter test` 4788 passed, 31 skipped (the tree before the review fixes; after them `flutter test test/architecture test/app test/features/stories/playwright test/features/stories/maker test/features/stories/one_tap`, all passed); `check_boundaries.py` 0 violations; `check_spdx.py` 0 missing; `check_licenses.sh` passed; website and store text checks 0 problems; OKF validator conformant (the five known warnings). Budget: 0 USD, no request sent. Intent: push `feat/craft-cards` to `origin` and open the pull request; no merge and no wait for CI by this session.
- Delivery result (2026-12-26): pushed `feat/craft-cards` at bd890c56; PR https://github.com/AlSherif/kritzel-theater/pull/231; runs CI 51924767029, Platform 51924767121, CLA 51924766803 (completed). Not merged; this notes commit stays local. Pending: CI (with `make_story_test` and `one_tap_story_test` on the Android phone and tablet), the merge, the `Done` line.
- Done: merged as PR #231 (86d12ddf) on 2026-12-26. Not to be resumed.
