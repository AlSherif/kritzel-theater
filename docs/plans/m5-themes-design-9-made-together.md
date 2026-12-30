---
type: Plan
title: "M5 · Themes & design · 9/15 · 'Made together': the chain from picture to story, and 'Carry on'"
description: "Ninth plan of the batch, the last functional plan from usability round 5: the page 'Made together' shows for one picture or one story the chain picture, figures, mouths and parts, stage set, story, own voices as rows; done steps open what was made, open steps offer the flow that does them; read from what is stored, nothing new is saved (ADR-0033); reached from every item page, from the end of a one-tap run and from the end of a show; home gains 'Carry on'. Stored session records are a later task. No new dependency, no format change, 0 USD."
tags: [plan, themes, design, one-tap, stories, drawings, audio, home, navigation, usability, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-25T18:00:00Z }
contract_version: 3
plan_id: made-together
milestone: M5
batch: "Themes & design"
revision: 1
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 9/15 · "Made together": the chain from picture to story, and "Carry on"

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 9. Inputs: usability round 5 (findings R5-02, R5-16;
proposals P7 and the "Carry on" half of P10; FIRST_DRAFT.md, "Usability round 5"), the owner's answers 4 and 10 of
2026-12-25, [ADR-0033](../architecture/adr/0033-item-pages-link-through-the-shell.md) (decisions 5 and 6), the
[design system](../design-system.md) (section 9: `StepRow`, `RelationRow`), plans 1 to 8 as delivered.

Mode **detailed**: a use case that reads three modules' data and doors into it from all of them.

**When and where:** after plan 8 is merged; worktree `../kritzel-theater-next`, branch `feat/made-together`.
Layout questions go to a session running on Fable, as in plan 6.

## The owner's answers this plan builds (2026-12-25)
- Should the page read what is stored, or should the app store real session records: "records would be good i
  think, maybe plan for later." So this plan reads; records are a `TASKS.md` line with the outline below.
- The words "Zusammen entstanden" / "Made together" and "Weitermachen" / "Carry on": "yes".
- Earlier the same day: every one-tap step's output available separately.

## Outcome and scope
- **Outcome:** for any picture or story the family sees in one place what was made with it and what is still
  open, and home leads back into unfinished work.
- **Acceptance:**
  - **the page** "Made together" for a picture shows rows in this order: the picture; its figures (how many, the
    first ones as small pictures); mouths and parts (done for all, for some, or open); its stage sets; its
    stories; own voices (how many of a story's lines are recorded). For a story it shows the same chain upwards
    from the story: its pictures, figures, stage sets, the story, its voices;
  - **a done row** opens what was made (one thing: its page; several: the tab with the filter "from picture" set);
    **an open row** has one action that starts the flow that does it and returns to this page: "Cut figures" (the
    review), "Find mouths and parts" (find parts, behind the AI consent as today), "Make a stage set" (stage set
    from an image), "Story in one tap" (plan 8, from this picture or stage set), "Record voices" (the story
    editor through `StoryEditing`);
  - the page never runs anything by itself and shows no cost or failure of an earlier run (not stored);
  - **doors:** a row "Made together" in the "what it belongs to" zone of the Picture, Figure, Stage set and Story
    pages; the end state of a one-tap run (after done, "Stop" and a failure) is this page for the run's first
    picture or its stage set's story, with the review still one tap away; the end of a show offers "Play again",
    "Edit" and "Made together";
  - **home, "Carry on":** shown when there is something to carry on with: the newest draft story (opens its
    review), else the newest of the last 20 pictures whose chain has an open step (opens its "Made together"
    page); not shown otherwise; it sits with home's small actions and never moves the three main actions;
  - the page works for the sample pack's things and on the library trip (without the doors the trip hides);
  - widget tests of the page and of home at phone and tablet sizes, portrait and landscape, German and English,
    text scale 1.0 and 2.0; the integration test below on the Android phone and tablet in CI.
- **Non-goals:** stored session or run records, a "scanned in one go" view, cost per run, failed steps (later; the
  outline below); any new persisted field; a chain for a sound or a stage set built on paper alone beyond what its
  story shows.

## Later: session records (outline for `TASKS.md`, not built here)
- **A scan round:** one id per "Scan a drawing" visit, stored on each picture it saved (new data of `drawings`, a
  schema change with a migration). Gives "scanned in one go" as a grouping and a filter.
- **A run record:** per one-tap run its start (photos, pictures or a stage set), each step's end (done, already
  there, failed, stopped), what each step made (refs), the cost and the time; new data of `stories/one_tap` in the
  stories database. Gives a resumable run, "what failed" and cost per run on this page.
- Both are persisted schema changes (an ADR each, the owner's decision), kept on the device, never sent, deleted
  with their picture or story; costs are numbers only (no prompt or story text, as the hard rules say).

## Repository and architecture
```mermaid
flowchart LR
  uc["one_tap/domain: MadeTogether (new): chainOf(picture or story), carryOn()"]
  page["one_tap/presentation: made_together_screen (new)"]
  cat["drawings: FigureCatalog.progress, figures (plan 8)"]
  libs["stories: story and stage set libraries"]
  rec["audio: recordings of a story's lines"]
  doorsD["drawings pages: door openMadeTogether (new, filled by the shell)"]
  theater["theater: end of show (changed): three doors"]
  home["lib/app/app.dart (changed): Carry on"]
  page --> uc
  uc --> cat
  uc --> libs
  uc --> rec
  doorsD -->|"through lib/app"| page
  theater -->|"through lib/app"| page
  home --> uc
```
```dart
// stories/one_tap/domain/made_together_use_case.dart
enum ChainStep { picture, figures, parts, stageSet, story, voices }
sealed class ChainRow { ChainStep get step; }
final class ChainDone extends ChainRow { final List<ResourceRef> made; final bool partly; }
final class ChainOpen extends ChainRow { final ChainAction action; }   // cut, findParts, makeStageSet, oneTap, record
final class MadeTogether {
  Future<List<ChainRow>> chainOf(ResourceRef pictureOrStory);
  Future<ResourceRef?> carryOn();        // a draft story, a picture with an open step, or null
  Stream<void> get changes;              // the owners' change streams, merged
}
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Owner | A use case and a screen in `stories/one_tap` | ADR-0033, decision 5: the chain is one tap's, and the part may reach every flow that closes a step; rejected: the shell (rules), a new module (owns nothing) | ADR-0033 |
| 2. Read, not stored | From `PictureProgress`, the figures of a picture, stage sets by their pictures, a story's `sources` and brief, recorded lines | Owner, answer 4 | owner |
| 3. Doors from `drawings` and `theater` | A door `openMadeTogether(context, ResourceRef)` the shell fills, like `ItemLinks` | `drawings` may not know `stories`; `theater` may not know `editor` ("Edit"), so the end of a show takes all three links as doors and has one way | ADR-0023, ADR-0033 |
| 4. Open rows offer, never run | One action per open row; costs are asked by the flow itself | A page that spends by itself would break the consent and cost rules | hard rules |
| 5. "Carry on" | Decided by `MadeTogether.carryOn()`; home only shows it | The rule is the chain's; home stays composition | architecture |
| 6. "Carry on" moves here from plan 6 | Round 5 put it with the library's memory; it needs the chain | Dependency order | this plan |
| 7. Several things in a done row | The row opens the tab with the filter set, not a list of its own | Reuse rule; plan 6's filter "from picture" | CLAUDE.md |

## Tasks
### T1 — The chain
- `stories/one_tap/domain/made_together_use_case.dart`, its provider; what it needs from `audio` (the count of a
  story's recorded lines) through `audio`'s existing entry.
- Check: unit tests with fakes and made-up items: a fresh picture, a cut picture without parts, one with a stage
  set, one with two stories, a story from an idea (no picture), a story whose figure was put back; `carryOn` (a
  draft wins, then the newest open picture, none).

### T2 — The page and its doors
- `stories/one_tap/presentation/made_together_screen.dart`, the open rows' actions (the flows' existing openers),
  the end state of `one_tap_screen.dart`; the door provider in `drawings` and `theater`, `lib/app/item_links.dart`;
  the row on the four item pages; `theater/stage/presentation/theater_screen.dart` (the end of a show); ARB strings.
- Check: the widget tests of the acceptance; each open row starts its flow and returns to the page with the row
  done; the page updates when a figure is put back elsewhere.

### T3 — "Carry on" on home
- `lib/app/app.dart`.
- Check: widget tests of home with a draft, with an open picture, with neither, at the four sizes;
  `integration_test/app_test.dart`.

### T4 — Integration test, docs, delivery
- New `integration_test/made_together_test.dart` with the fake AI and made-up drawings: scan a picture, open its
  page → "Made together" (stage set and story open), "Make a stage set" → back on the page (done), "Story in one
  tap" → the run's end is the page, the story row opens the review; home shows "Carry on" for the draft; phone and
  tablet.
- `docs/modules/stories.md` (`one_tap`: the chain), `theater.md` (the end of a show), `drawings.md` (the door),
  `docs/architecture/architecture.md` §6 if a runtime view of the chain helps (one small diagram), ADR-0033's
  status, the glossary ("Made together", "Carry on"), the design system (section 12), `TASKS.md` (the session
  records line with the outline above), `docs/log.md`.
- Batch pipeline; next branch `feat/design-home-library`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` green. No native change. Deferred to the owner:
the page for a picture made by one tap and for an older picture, and "Carry on", on the iPhone and the iPad.

## Authority
Repository edits in `lib/features/stories/one_tap/**`, the item pages of `drawings` and `stories` (one row and a
door), `lib/features/theater/stage/presentation/**` (the end of a show), `lib/features/audio/**` (a count, if its
entry lacks one), `lib/features/themes/**` (small component fixes, icon ids), `lib/app/**`, `lib/core/l10n/*.arb`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No data, schema or format change, no new dependency, no
new module dependency (`architecture-rules.json` unchanged), no AI spend (0 USD). VCS writes as the batch pipeline
describes. Blocking questions: none.

## Execution notes (nonbinding)
- 2026-12-30, start: executed on Fable (a design and one-tap plan). Baseline `06016929` → `c2c42bb8` (`origin/main`
  `9c5ac6af` plus three notes commits of plan 8 and the image check); working tree clean, nothing of the owner's to
  preserve. Since the plan was written main gained the model entries (ADR-0040), `drawings/image_check` (ADR-0042),
  plan 8's `OneTapStart`, the door providers of `lib/app/one_tap_wiring.dart` and `oneTapRunningProvider`; the plan is
  adapted to them, each adjustment below. No persisted field, so the rule "no migrations until the public release"
  changes nothing here; the `TASKS.md` outline of the session records is written without a migration.
- T1 done: `MadeTogether` (`stories/one_tap/domain/made_together_use_case.dart`), `madeTogetherProvider`, 19 unit
  tests on the harness's real libraries with made-up items (`test/features/stories/one_tap/made_together_test.dart`).
  Adjustments and decisions:
  - **No call into `audio`:** a line's recording is in the story's script (`SayStep.recording`), so the recorded
    lines are counted from the story itself; `audio` stays untouched.
  - **`ChainDone` carries more than the sketch:** `made` are `ChainThing`s (ref, own name, a picture's day) so the page
    names things without reading the libraries again; `count`/`total` (figures with parts, lines recorded); and for a
    partly done step the `action` that does the rest. `ChainOpen.ready` is false while an earlier step comes first
    (no parts before figures, no voices before a story): the row then offers nothing.
  - **`drawings` exports `isPartsActor`** (existing rule, one more name in the barrel): "parts for some" needs the
    number of a picture's actors, which `PictureProgress` doesn't give.
  - **A picture's stage sets** are those that show it (`stageSetsShowing`, the existing rule); **its stories** those
    that use it, something cut from it or one of those stage sets (`StoryLibrary.allUses`).
  - **"Story in one tap" on a picture with a stage set starts on that stage set** (`FromStageSet`): a run from the
    picture would make a second stage set.
  - **A story's chain** leaves a row out when the story has nothing of that kind left in the library; its pictures
    are its sources and the pictures its figures were cut from (a story from an idea shows those).
  - **"Carry on" counts figures, stage set and story as open steps, not parts or voices:** nearly every picture lacks
    recorded voices, so the button would never leave home otherwise. A draft wins; then the newest of the last 20
    scanned pictures.
- T2 done: the page `MadeTogetherScreen` (`stories/one_tap/presentation/made_together_screen.dart`), its row on the
  four things' pages, the end of a one-tap run and the end of a show; widget tests at phone and tablet sizes, portrait
  and landscape, in English and German, at text scale 1.0 and 2.0 (`made_together_screen_test.dart` 30 tests,
  `test/features/stories/made_together_rows_test.dart` 18, `show_end_doors_test.dart` 6, the end of a show in
  `theater_screen_test.dart`, the wiring in `test/app/made_together_wiring_test.dart` and `app_overrides_test.dart`).
  Adjustments and decisions:
  - **Deviation from decision 7 (for the owner):** a done row shows its things as small tiles, each opening its page,
    and a row with one thing opens that thing; it does not jump to a library tab with a "from this picture" filter.
    Only the Figures tab has such a view as built, and a tab opened from a page would be a second library on top.
  - **The doors are providers, one per module** (as plan 8's): `drawingsMadeTogetherProvider`,
    `storiesMadeTogetherProvider` (in `stage_sets`, the part every page of `stories` may use) and
    `showEndDoorsProvider` (`theater/performance`), filled in the new `lib/app/made_together_wiring.dart`
    (`openMadeTogetherPage`, part of `appOverrides()`); unwired, no page has the row and a show ends with "Play
    again" alone. `architecture-rules.json` is unchanged. The row itself (`MadeTogetherLink`) is in
    `lib/core/widgets`, as `LinkTile` is.
  - **The page's route is named like a thing's page** (`item/madeTogether/<kind>/<id>`), so it is returned to
    instead of opened twice.
  - **Two openers exported from `drawings`** (`cutFiguresOf`, `findPartsOf` in
    `library_tabs/presentation/picture_flows.dart`): the existing review and find-parts screens had no exported way
    in from another module. "Make a stage set" uses `makeStageSetFromImages(showPage: false)`, "Record voices" the
    story editor (`StoryEditing`).
  - **"Story in one tap" on the page** is offered only where the app's doors offer it (not on a trip from the story
    maker, not while a run goes on); a run started from the page comes back to it (`OneTapScreen.returnsToChain`).
  - **The end of a one-tap run:** after done, "Stop" and a stage set that couldn't be made the screen is replaced by
    "Made together" of the run's first picture (a run from an idea or on a stage set: of the story it wrote); a
    stopped or failed run says so in a note on the way. **After a writing problem the screen stays** (deviation):
    only it offers "try again" on the same stage set, "Show where" and "Show anyway"; it has a "Made together"
    button beside "Done". When the family is on a page a row opened, nothing moves under it (as plan 8 left it).
    This settles plan 8's follow-up in `TASKS.md`.
  - **The end of a show:** `TheaterScreen.endActions` (`ShowEndAction`); "Edit" and "Made together" only for a stored
    story (a draft played from its review and a stage set tried on stage have neither); each closes the theater and
    opens its screen where the show was started. The key `replay` is kept.
  - **A stage set's page** opens the chain of the first story that plays on it, without a story that of its first
    picture; a stage set on paper alone that no story plays on has no row. **A figure's page** opens its picture's.
  - **No new UI sound:** the rows use the look's existing tap sound (`StepRow`).
  - The page builds every row (at most six) instead of a lazy list, so a search and a screen reader find a step
    without scrolling.
  - Existing one-tap tests that expected the review at the end of a run now open it from the story's row
    (`test/support/made_together.dart`).
  - **Size marks:** `lib/features/stories/stage_sets` is at 10,536 lines (mark 10,500); it was past its mark before
    this plan (10,515), which adds the door provider and the page's row (21 lines). `stories/writing` (9,363, mark
    9,000) is untouched. Next cut as named by review "Lights & stage" H8; no mark changed.
- T3 done: "Carry on" on home (`_CarryOn` in `lib/app/app.dart`), 13 widget tests on in-memory libraries with the
  app's own wiring (`test/app/carry_on_test.dart`: neither, an open picture, a draft; four sizes, English and German,
  text scale 1.0 and 2.0; it comes and goes with the library). Decisions:
  - **It sits in home's app bar, on the left** (the title slot, beside the hint and the settings): the main actions
    below never move when it comes or goes, which the tests check. A tonal button, 56 high; at a large text size the
    word shrinks to the room the bar leaves, the button stays finger-high.
  - A draft opens through the things' doors (`openItem`: a draft's page is its review); a picture opens its "Made
    together" page (`openMadeTogetherPage`).
  - It listens to the three libraries' changes and reads again; a library that can't be read shows no button.
  - Home tests without the family's libraries use `test/support/carry_on.dart` (`nothingToCarryOn`).
- T4, tests and docs done: the device test `integration_test/made_together_test.dart` (scan with the fake AI on the
  made-up photo `dog-on-a-rug-sideways`, the picture's page → "Made together", "Make a stage set" and back on the
  page, "Story in one tap" on that stage set and back on the page, the story's row → the review, home's "Carry on"
  for the draft and, the draft deleted, for the picture; screenshots `made-together-open-en`,
  `made-together-done-en`, `home-carry-on-en`), helpers in `integration_test/support/made_together.dart`;
  `app_test.dart` checks a new install has no "Carry on". The one-tap device tests (`one_tap_story_test`,
  `one_tap_from_library_test`, `one_tap_idea_test`, `ai_wishes_test`) open the review from the story's row, and the
  stopped run's test follows the page. Docs: `docs/modules/stories.md` ("Made together"), `theater.md`,
  `drawings.md`, the architecture text (§8, navigation), ADR-0033 ("As built"), the glossary, design system §12,
  `TASKS.md`, `docs/log.md`; `document-with-okf` impact check run (it added the review fixes to the stories page).
  - **Not done:** the optional small diagram in architecture §6; the text in §8 says it.
  - The session records' line in `TASKS.md` was there already; it now says "a version bump without a migration
    until the public release".
  - Local device run on an own Android emulator (API 34, Pixel 7 profile, cold boot, animations off, `--flavor
    play`): `made_together_test` passed; the other changed files below.
- Code review (`/code-review` at medium on the branch), three findings, all confirmed and fixed: the changed device
  tests were not committed yet (committed); the page waited for ever when its first read failed (now "The library
  can't be read right now." with "Try again", new string `madeTogetherUnread`); a run started from a picture's page
  above an open "Made together" page ended on a second page of the same picture (the run now ends through the
  shell's door from the screen below). Tests for both in `made_together_screen_test.dart` and
  `one_tap_from_screen_test.dart`.
- Gates on the final state: `dart format` (0 changed), `flutter analyze` (no issues), `flutter test` (6,005 passed,
  174 skipped), `check_boundaries.py` (0 violations; the two size marks above), `check_spdx.py`,
  `check_licenses.sh`, the website, store and release text checks, the runner script's self-test, the docs validator
  (conformant). Device tests on the own Android phone emulator (API 34, cold boot, animations off, `--flavor play`),
  all passed: `made_together_test`, `one_tap_story_test`, `one_tap_from_library_test`, `one_tap_idea_test`,
  `ai_wishes_test`, `app_test`, `sample_show_test`. The emulator is deleted. Tablet runs: the pull request's checks.
  iOS: no native change, left to the nightly run.
- Intent: push `feat/made-together` and open the pull request "feat(stories): \"Made together\" and \"Carry on\""
  against `main`. Not merged by this session.
- Result: pushed `feat/made-together` at `1e5b87e7`; pull request #293
  (https://github.com/AlSherif/kritzel-theater/pull/293). Runs on that head: CI 52725478486, Platform 52725478448,
  CLA 52725478459 (completed). This note is committed locally only (no notes-only push); the orchestrator watches
  the runs and merges.
- Result: CI 52725478486 and Platform 52725478448 on `1e5b87e7` green; merged by the coordinator as PR #293, merge
  commit `c02a91ca`; `feat/made-together` deleted remotely and locally.
- Done: PR #293 merged on 2026-12-30 (`c02a91ca`). Not to be resumed.

## Review
Revision 1 (2026-12-25): written from usability round 5 and the owner's answers of the same day; self-review and
the `isaqb-software-architect` check in planning mode (question A2: read-only in `stories/one_tap`, doors through
the shell, records later as their own decision). The plan itself has not been read by the owner yet.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
