---
type: Plan
title: "M5 · Single plan · Every own line has a speaker"
description: "The family's own lines become rows, each with a speaker picked first: a figure of the chosen picture or stage set, the narrator, \"one of these\" (two or more figures) or \"anyone\"; the text is typed or dictated and kept word for word; rows can be moved and deleted; the writer is asked and checked by speaker; story format v8 (shared with plan story-keeps-its-making) stores the rows, and its migration gives old nameless lines to the narrator explicitly; \"all together\" is a later step; 0 USD."
tags: [plan, stories, maker, own-lines, speaker, format, migration, v8, dictation, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T12:00:00Z }
contract_version: 3
plan_id: own-lines-speakers
milestone: M5
batch: single
revision: 1
approval: 'approved by the owner 2026-12-29 ("Yes go ahead"), to be run before story plan 10'
mode: detailed
baseline: 2d1c27ac
---
# M5 · Single plan · Every own line has a speaker

Ticket: none. `TASKS.md`, M5, under the batch "Story quality", before plan 10. Branch `feat/own-lines-speakers`.
Inputs:

- the owner, 2026-12-29, verbatim: "i think lines need to be set separately and always be tied to an actor or the
  narrator or possibly a set of possible speakers. Any of, all of, only, whatever works. I dont see why adding an
  orphaned line should be possible.";
- the coordinator's proposal the owner approved ("Yes go ahead"): each own line is its own row; the speaker is
  picked first (a figure of the chosen picture or stage set, the narrator, "one of these" for two or more figures,
  or "anyone"); text typed or dictated and kept word for word; rows can be moved and deleted; "all together" (a
  chorus) is a later step, since the stage and the voices cannot play one line from several figures at once; the
  story format is carried by v8 together with story plan 10, and a migration gives old nameless lines to the
  narrator explicitly; its own single plan before story plan 10; the picker's look is design work on Fable;
- the input check of 2026-12-29, finding 2: 82 of 90 test own lines were spoken by the narrator, because a row
  without a name is the narrator's (`lib/features/stories/writing/domain/own_lines.dart`) and a family typing "I am
  hungry!" means a figure;
- the code: `StoryBrief.ownLines` (`List<String>`, `Name: text`, persisted since format v3;
  `stories/library/domain/story.dart`), the maker's one text field with the help "A row without a name is the
  narrator's" (`maker/presentation/story_maker_screen.dart`, `_wishSection`), `commissionOf` and the play sheet
  ("said by this speaker"), `lostOwnLines` (text only, not who said it);
- the hard rule on persisted formats (CLAUDE.md) and ADR-0026 (open vocabularies, unknown values kept).

Mode **detailed**: a persisted format, a screen, the writer's request.

**Runs on Fable** for the writer's request and checks and for the picker's look (a design pass before the screen is
built; CLAUDE.md, "UX and design work" and "Story generation work").

**When:** not now. After plan [eval-inputs](m5-single-eval-inputs.md) and **after story format v7 is on `main`**
("Themes & design", plan one-tap-from-anywhere); before plan
[story-keeps-its-making](m5-story-quality-10-story-keeps-its-making.md).

**Approval:** approved by the owner 2026-12-29: "Yes go ahead".

## Outcome and scope

- **Outcome:**
  - "My own lines" in the maker is a list of rows. "Add a line" first opens the speaker picker, then the row with
    its text field has the focus. A row shows its speaker as a chip (tap: the picker again), its text, a handle to
    move it and a delete button; a row cannot exist without a speaker;
  - the picker offers, in this order: the figures of the chosen picture or stage set that are on the stage (each
    with its cut-out and name), the narrator, "One of these …" (then two or more figures are ticked) and "Anyone".
    Without a picture or stage set it offers the narrator and "Anyone";
  - the text is typed or dictated into the row (the row's own microphone button; a dictated text lands in the row
    that has the focus) and is kept word for word, as today; limits as today (`maxMakerOwnLines`,
    `maxMakerLineLength`);
  - the writer is asked per line: "said by X", "said by one of: X, Y (you choose who fits)", "said by any figure
    (you choose who fits; the narrator only when no figure is on stage)"; the play check and the script check
    name a line that is said by somebody it was not given to, with the one repair the pipeline has; the review's
    "This line of yours isn't in the story" also says when a line went to the wrong speaker;
  - a figure removed from the story's figures after its line was written: the row keeps its name, is marked
    ("not in this story any more") and blocks "Write" until the family picks again or deletes it;
  - story format **v8** stores the rows; old stories and `.story` files migrate: `Name: text` becomes a row for
    that name, a nameless line a row for the narrator;
  - "write again" and the change round work from the rows.
- **Acceptance:**
  - format tests: v8 round-trips each kind of speaker; an unknown speaker kind and unknown keys are kept and
    written back (ADR-0026) and read as "anyone" by the writer; every v1 to v7 fixture migrates, its lines the
    same words in the same order, a nameless one with the narrator; the schema validates every v8 fixture;
  - unit tests: the commission's lines per kind; the play check (right speaker, wrong speaker, "one of" met and
    not met, "anyone" by the narrator while figures are on stage); `lostOwnLines` with speakers; a removed figure;
  - widget tests at phone and tablet sizes, portrait and landscape, German and English: add, pick, repick, type,
    dictate (fake dictation), move, delete, the limit message, no row without a speaker, no overflow with ten
    rows and long names; the spoken screen hint of the section;
  - `integration_test/make_story_test.dart` extended: two rows with different speakers, written with the fake
    author, the story says them by those roles; the migration integration test extended by a v7 fixture with a
    nameless line; both on Android phone and tablet in CI;
  - the sample pack's own-lines story and the test pack load and play unchanged (migrated on read);
  - all gates of CLAUDE.md "Build & test".
- **Non-goals:**
  - **"All together"** (one line by several figures at once): a named later step; it needs the stage and the
    voices to play one line from several figures, and its own speaker kind (`together`), which v8's open kind
    leaves room for;
  - editing own lines in the story editor (it edits the script's lines already);
  - choosing a speaker from the family's whole library;
  - a paid check (the writer's wording is measured in plan final-round's own-lines cells, which name speakers
    since plan eval-inputs).

## Repository and architecture

```mermaid
flowchart LR
  P["speaker picker (new, maker)"] --> R["own-line rows (new, maker)"]
  D["DictationButton (audio)"] --> R
  R --> B["StoryBrief.ownLines: List of OwnLine (changed, library)"]
  B --> F["story format v8 (new) and the migration v7 to v8"]
  B --> C["commissionOf and the request text (changed, writing)"]
  C --> W["play sheet: said by, one of, anyone (changed, playwright)"]
  W --> K["play check and lostOwnLines by speaker (changed)"]
```

- **Domain, `stories/library/domain`** (beside `StoryBrief`, which it is part of; `library` does not depend on
  `writing`): `OwnLine(speaker, text)` and the sealed `LineSpeaker`: `NarratorSpeaks`, `FigureSpeaks(name, {ref})`,
  `OneOfSpeaks(figures)` (two or more `FigureSpeaks`), `AnyoneSpeaks`, and `OtherSpeaker(kind, json)` for a kind the
  app does not know. `StoryBrief.ownLines` becomes `List<OwnLine>`. `writing/domain/own_lines.dart` keeps
  `lostOwnLines` and gains `misgivenOwnLines`; its `parseOwnLines` (the `Name: text` reader) moves to
  `library/data` as the migration's reader and stays available to `writing` for the test packs' recipes.
- **Format v8** (`library/data/schema/story.v8.schema.json`, reader, writer, `story_format_migrations.dart`):
  `brief.ownLines` items are `{ "speaker": { "kind": "narrator" | "figure" | "oneOf" | "anyone" | <open>,
  "figures": [ { "name": "...", "ref": "..." } ] }, "text": "..." }` (`figures`: one for `figure`, two or more for
  `oneOf`, absent otherwise; `ref` optional: a migrated line has only the name). Fixtures
  `test/fixtures/stories/v8/` with made-up content.
- **Writing:** `play_commission_source.dart` (a speaker's `ref` is resolved to the play name of
  `speakerNames`; a name without a ref is matched as today), `story_request_text.dart`,
  `playwright/domain/play_commission.dart` (`CommissionLine` with `speakers: List<String>` and `anyone`),
  `play_prompts.dart`, `play_checks.dart`, `openrouter_script_author.dart` (the lost-lines check).
- **Maker:** `story_maker_screen.dart` (the section moves into a new `own_lines_section.dart` and
  `speaker_picker.dart`: the screen file is large), `story_maker_controller.dart` (`MakerInputs.ownLines` as rows),
  `app_en.arb`, `app_de.arb`; the hint text of `ScreenHint`.
- **Docs:** `docs/modules/stories.md` ("Storage format v8", the maker), a new ADR "Every own line has a speaker"
  (the next free number), `docs/design-system.md` if the picker adds a component.
- No module or part dependency changes: `maker` → `library`, `writing`; `writing` → `library`, `playwright`.

## Decisions

| # | Decision | Choice | Why / alternative rejected |
| --- | --- | --- | --- |
| 1 | v8 with plan 10 | **This plan creates v8** (schema, fixtures, the v7 → v8 migration that turns the strings into rows). Plan story-keeps-its-making then **adds its optional keys to the same v8** and needs no migration of its own. Allowed only while no build that writes v8 has been released between the two; if one has, plan 10 bumps to v9 | This plan runs first and its change needs a real migration; plan 10's keys are all optional, so a v8 story written between the two plans is a valid v8 story afterwards too. Riding inside plan 10's bump would turn the order round; two bumps in a row (v8, v9) before any release would only add a migration that does nothing. The coordinator updates plan 10's text when this plan has merged |
| 2 | Where the row type lives | `stories/library/domain`, with the brief | It is persisted with the brief; `writing` and `maker` may use `library`, not the other way |
| 3 | A speaker is a figure, by ref and name | `ref` (the figure's id, as `brief.figures` has it) and the name at the time of picking | The ref survives a rename; the name survives a figure that is gone and serves migrated lines |
| 4 | "One of these" | Two or more figures; the writer chooses; the check accepts any of them | The owner: "a set of possible speakers" |
| 5 | "Anyone" | Any figure of the story the writer finds fitting; the narrator only when no figure is on stage | A family that does not care who says it still means a figure (finding 2) |
| 6 | No default speaker | The picker opens before the row exists | The owner: no orphaned line |
| 7 | The old text field | Removed. Pasted or dictated text with `Name: words` is not parsed in the row (the words are the line) | Two ways to enter lines would bring the nameless line back |
| 8 | Migration of a name that is no figure | Kept as `figure` with the name and no ref; the writer matches it by name as today; the maker shows it marked until picked again, only when the story is opened for writing again | Old stories must load and say the same |
| 9 | "All together" | Not built; the open speaker kind leaves room | The owner's "all of" needs the stage and voices first |
| 10 | The picker's look | A Fable design pass on the design system's components (chips, the figure tiles of the maker's doors), shown to the owner as a mock-up before the screen is built | CLAUDE.md, "UX and design work" |

## Tasks

### T1 — The design pass
- A mock-up of the rows and the picker (phone and tablet, portrait and landscape, light and the family's look),
  checked against `docs/design-system.md`; the owner sees it; his changes are recorded here.
- Stop if: the owner wants another interaction than rows with a picker.

### T2 — The model and format v8
- Prerequisite: v7 on `main`. `OwnLine`, `LineSpeaker`; reader, writer, schema, fixtures, migration; every caller of
  `StoryBrief.ownLines` compiles (the eval harness' `WriterPrompt.ownLines` and `matrix.json` keep `Name: text`
  and are parsed into rows at the harness' edge).
- Check: `flutter test test/features/stories/library`; the schema validation test; the sample pack tests.

### T3 — The writer: request, checks, review
- The commission's lines, the play sheet's wording, the play check, `misgivenOwnLines`, the stager's request text,
  the review's message; unit tests with the fake author and playwright.
- Check: `flutter test test/features/stories/writing test/features/stories/playwright`; the request-size test.

### T4 — The maker: rows and picker
- The section, the picker, dictation into a row, move and delete, limits, the removed-figure mark, i18n (German and
  English), the screen hint; widget tests at the four sizes.
- Check: `flutter test test/features/stories/maker`.

### T5 — Device tests and docs
- `integration_test/make_story_test.dart`, the migration test; the ADR; `docs/modules/stories.md`; `docs/log.md`;
  `TASKS.md` (this line ticked; the later step "All together" as its own line; plan 10's line: "adds to v8");
  `document-with-okf`; the boundary check and the size marks (`stories/writing` is near its mark: the moved
  `parseOwnLines` and the new check are counted, and the named cut is taken first if the mark would be passed).

## Verification

Gates of CLAUDE.md "Build & test"; the pull request's Android phone and tablet runs. Pending after the plan: the
owner's check on a phone and a tablet (add three lines with three kinds of speaker, dictate one, write the story,
hear who says what).

## Authority

Repository edits in `lib/features/stories/**`, `lib/core/l10n/**`, `test/**`, `integration_test/**`, `docs/**`,
`TASKS.md`, `tool/sample_stories/**` (recipes only). No dependency, no paid request. Branch
`feat/own-lines-speakers`, commits, push, one pull request, the batch pipeline's merge rules.

**Blocking questions:** none. The owner sees the mock-up in T1 before the screen is built.

## Review

Revision 1: self-review (2026-12-29). Architecture quick check (`isaqb-software-architect`, planning mode): the row
type belongs to `library` with the brief; one unreleased format version shared by two plans keeps the hard rule
(every stored story still loads; the second plan adds optional keys only) under Decision 1's condition; the
speaker rule gets an ADR.

## Execution notes (nonbinding)
- 2026-12-31, start: executed on Fable (writer and design tasks included), in the worktree
  `../kritzel-theater-story` on `feat/own-lines-speakers`, rebuilt on `origin/main` `03d020d1` (the plan's baseline
  `2d1c27ac` is long behind) with the two playbill notes commits of the old branch cherry-picked (`fdd3eb34`,
  `f76b634f`; the old branch differed from `main` only in `docs/plans/m5-story-quality-9-playbill.md` and was
  deleted with `-D`). Working tree clean, nothing of the owner's to preserve. 0 USD, no AI request, no new
  dependency, no new sound, made-up drawings only.
- Adjustments to what `main` became since the plan was written (each decided here, batch-pipeline rules):
  - **No migration** (owner, 2026-12-30, CLAUDE.md "Hard rules"): the v7 → v8 migration, its test and the
    "migration integration test" are dropped (that device test no longer exists since v7). The format is v8 with
    its schema (`story.v8.schema.json`, renamed from v7's) and fixtures (`test/fixtures/stories/v8/`); a v7 story is
    `olderVersion` and listed as outdated (`older_version.json` is now a v7 document; the drift library's test
    covers the listing). The 89 committed story documents (fixtures, the sample pack's 22 stories, the test pack's
    17, the web stage's fixture) were rebuilt in v8 by a script, their lines the same words in the same order, a
    `Name: words` row that figure's line by name, a nameless one the narrator's; sample pack 5.
  - `parseOwnLines` and `ownLinesOf` moved to `library/domain/own_line.dart`, not `library/data`: with no
    migration there is no data-side reader for them; they are the notation of recipes and test matrices.
  - **T1's mock-up is the built screen:** the rows and the picker are built from the look's components as
    plans 10 to 12 left them (`SurfaceKind.note`, `IconAction`, `KritzelButton`, `showPaperSheet`, `DrawnTile`,
    the dictation sticker; Material for the field and the chip, design system section 10, step 6), and the owner
    sees the screenshots and goldens with the pull request instead of a separate mock-up before building. Reason:
    the components and the conversion rules exist now and leave little to choose; a change he asks for is a
    follow-up on built code. No new component, no new icon (`stories` for the narrator, `group` for "one of",
    `surprise` for anyone, `move` for the handle).
  - ADR number: **ADR-0043** (0042 was the last on `main`; no open branch claims it); ADR-0044 since the merge of
    2027-01-01 (see below).
- Decisions (best judgement, each with its reason):
  - v8 writes `figures` for every known kind (empty for the narrator and anyone) and a figure's `ref` as `null`
    when unknown, where the plan said "absent" and "optional": the codec's rule since v4 is that every known key is
    written. The reader requires both and rejects a known kind with the wrong number of figures.
  - An unknown speaker kind is kept whole (`OtherSpeaker(kind, rest)`) and asked of the writer as "anyone"
    (the plan); it is shown on the chip by its word.
  - A row has its own microphone and said words go into that row (joined to what it says), where the plan said
    "the row that has the focus": one button per row needs no rule about focus.
  - The play-level check is lenient (a speaker the commission does not list is not flagged, the play may rename or
    translate names); the strict check is on the staged script, by figure refs. The single-call writer uses its
    one repair for a lost or misgiven line; the pipeline's stager gets no extra send (the plan: "the one repair the
    pipeline has").
  - A story whose line only went to somebody else can be kept: the button then says "Keep it as it is"
    (`makerKeepAsIs`), not "Keep it without the line".
  - "One of these …" is offered when the story has two or more figures; ticked figures are stored in the
    picker's order. Limits: 20 figures per speaker, 200 code points per name (`StoryBriefLimits`).
  - The sample recipe's own lines name their figures by id (`StoryRecipe.speakers`), which also closes the
    follow-up of plan sample-pack-artefacts (the speakers no longer named a figure).
  - The web stage's run reader (`asCurrentStoryFormat`, eval tooling) rebuilds a run's format 6 or 7 story in v8.
  - Plan 10's file is not edited (its executor adapts it); its `TASKS.md` line says "adds to v8, no migration".
- 2027-01-01, resumed and finished on **Opus**: the Fable session ran out of quota with nearly everything built (T1 to
  T4 done, T5 open); the owner decided that Opus finishes it ("do A and B as recommended"; A was "Own lines with
  speakers"), an exception to the rule that story work runs on Fable. The Fable session's wording of the writer's
  requests is unchanged.
- Merged `origin/main` `9ca3eaaa` (176 commits). The decision is **ADR-0044** now: 0043 went to "The stage is dressed
  through a port". `main` brought no new story document in v7 and no new writer vocabulary that touches the lines. The
  device test took over `main`'s one way to tap (`tapOnly`).
- The inputs checked by a script against `main`'s v7 documents: 90 rebuilt story documents, nothing changed but the
  version and the own lines; every line has the same words in the same order; the speakers of the sample story
  "our lines" name their figures (the octopus `sample-tanks-0`, the crab `sample-tanks-3`), and the story says each
  line by that figure's role, in both languages.
- Added what was missing in the docs: ADR-0022's amendment for v8 and the glossary's "Own line".
- Decisions while finishing (from the code review; each with its reason):
  - Words said more than once count for the right speaker where they can (`linesSaidAt`, one rule for the play and the
    script): "Hooray!" by the dragon first and by the narrator later was reported as a mistake, with a paid repair.
  - "Anyone" may be the narrator while no role is on stage, which is what the writer is told; before, never in a story
    with a cast. The play check cannot see who is on stage and accepts him in a scene where no figure speaks.
  - A change round asks for the lines as the story says them now and spends no repair on who says them: a speaker the
    family kept was reported again by every later change, and "let the fox say it instead" would have been undone by
    the repair. The brief keeps the speaker the family picked.
  - A story the language check flagged stays available to a parent when a line only went to somebody else; the card
    names the line beside "Show anyway" (only a lost line withholds it, as before this plan).
  - A line break in a row becomes a blank: a play has one line per spoken text, so such a line could never be found.
  - A row over the length says so under its field (an emoji can be seven characters to the limit and one to the field).
  - The chip shows a renamed figure's new name, and the word check no longer reads the old one.
  - At most 20 figures can be ticked and a stored name is cut to 200 characters, the limits the store checks.
  - In the picker a narrow figure and its name stand in the middle of the tile (they stood at its left edge), and a
    row's handle shows the up and the down arrow: rows move up and down, the arrow pointed to the side.
  - Found on the device screenshots and fixed: the chip of a line for one of several figures cut the second name on a
    phone (two lines now), and "One of these …" kept the list scrolled down, so its title and the first figures were out
    of view (it starts at the top now).
- Checks of 2027-01-01 after the fixes: format, `flutter analyze` and the generated code clean; boundaries 0
  violations; SPDX 0; docs conformant with the 5 known warnings; no dependency changed. Full `flutter test`: 6,750
  passed, 1 failed (`figures_tab_test`, "deleting a figure is behind the parent gate (tablet landscape)", in code this
  plan does not touch; the file passed twice on its own, 64 tests each: it looks for the deleted figure right after
  the gate closes, which the loaded machine did not meet). The web stage: analyze
  clean and 25 tests passed, once the app's looks, shaders and font are copied in (`prepare_package` of
  `scripts/build_web_stage.py`; without them neither runs in a fresh checkout).
- Size mark: `lib/features/stories/writing` has 9,653 lines (mark 9,000, past it before this plan); the named next cut
  is the part `translation`, not done here.
- Device tests on local Android emulators (Android 14, arm64, cold boot, animations off, one debug APK, the runner as in
  CI), 2027-01-02: `make_story_test`, `one_tap_story_test`, `sample_stories_test` and `manual_adjustment_test` passed on
  the phone (Pixel 7) and the tablet (Pixel Tablet). First `make_story_test` failed on the phone: the plan's new test
  typed the fox's line before the narrator's while its fake writer tells them the other way round, so the app rightly
  called a line lost; the test's rows follow the story now. After the last change of the picker ("One of these …" from
  the top) `make_story_test` ran again on the tablet only.
- The owner's pictures of the rows and the picker (German, made-up drawings, phone and tablet, upright and sideways)
  were taken on these emulators and looked at one by one; they are handed over outside the repository, for the owner's
  look before the merge.
- Open: the owner's look at the screens; the goldens `screen_own_lines_kids_*`, `screen_speaker_picker_kids_*` and
  `screen_speaker_one_of_kids_*` (phone and tablet), which CI's golden job makes.
- Final state (code of `dc8baefe`), 2027-01-02: full `flutter test` 6,752 passed, 306 skipped (among them the goldens, which
  compare on Linux only), none failed; format, analyze, boundaries, SPDX and the docs check clean.
- After the coordinator's look at the pictures (2027-01-02): the two arrows are real buttons now (`ownLineUp-<i>`,
  `ownLineDown-<i>`, 48 points each on every size): a tap moves the line one place, the first row's "up" and the last
  row's "down" are greyed out, and the moved row stays in view. The keyboard stays with the row that is typed in, and a
  hardware keyboard stays on the arrow (at the list's end it goes to the other one). Dragging by the arrows still
  works, without a new handle; held, they show no tooltip, which would take the drag away. The chip may take a third
  line, since the arrows need 48 points more. Widget tests at every size; `make_story_test` moves the narrator's line
  up before the fox's (not run on a device here: CI does). The icons of "Anyone" and "One of these …" are left to plan
  audience-icons-logos (line in `TASKS.md`).
- Done: merged as PR #334 (`258db57f`) on 2027-01-02 with the owner's yes ("The own lines are ok to merge."), CI green after one rerun (the emulator helper's self-test, a clock tick). Not to be resumed.
