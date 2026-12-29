---
type: Plan
title: "M5 · Story quality · 9/11 · The playbill: the wait while a story is written"
description: "Ninth plan of the batch: while the pipeline writes (20–30 s), the wait shows the story's title and first line, written slowly in the heading style; if it takes longer, more fitting text follows: what the family asked for, the figures' names, the chosen tone and genre, a fact card; in \"Make a story\", the change round and both one-tap ways, at phone and tablet sizes; a seam for the theme's written-text component of \"Themes & design\"; 0 USD."
tags: [plan, stories, maker, one_tap, playbill, ui, progress, themes, l10n, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: playbill
milestone: M5
batch: "Story quality"
revision: 1
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 9/11 · The playbill: the wait while a story is written

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 9. Inputs:
- the owner, 2026-12-26, Q2 (may a story take 20–30 s instead of 8–10 s, with the title and first line shown as a
  playbill), verbatim: "sure maybe write it slowy in the theme heading style, add some more text, like input or
  something else that fits, if it takes longer.";
- `WriteProgress` of plan [writer-pipeline](m5-story-quality-6-writer-pipeline.md) (`dealt`, `planned(title)`,
  `played(firstLine)`, `edited`, `staged`);
- today's wait: `WritingBusy` in `lib/features/stories/maker/presentation/writing_widgets.dart` (a spinner, a
  message, "Stop"), used by `story_maker_screen.dart`, `story_review_screen.dart` and `translate_story_screen.dart`;
  the one-tap screen's own spinners (`lib/features/stories/one_tap/presentation/one_tap_screen.dart`);
- "Themes & design": [ADR-0031](../architecture/adr/0031-themes-module.md), plan
  [theme-components](m5-themes-design-3-theme-components.md) (`ScreenHeading`, `WrittenText`), plan
  [design-stories-editor](m5-themes-design-12-design-stories-editor.md) (restyles story making, `writing_widgets`
  included). UX and design work goes to a Fable session (CLAUDE.md, owner 2026-12-22): this plan's session is one.

Mode **detailed**: a user-facing flow on four screens, and a seam to another batch.

**When and where:** after plan 6 (the progress events) and, for the fact line, plan 8. Branch `feat/playbill`.
Order against "Themes & design" is the coordinator's: Decision 2 covers both orders.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:** the wait is a small playbill, in this order as the events arrive:
  1. at once: "The story is being written …" and "Stop", as today, and a first line of the family's own material:
     "With Mimi, the red knight and the dragon" (up to four names, then "and others");
  2. after `dealt`, when the family chose them: the tone and genre ("Sarcastic · A ballad"); for "Surprise me" the
     idea's label stays hidden (it would give the story away);
  3. after `planned`: the **title**, written out slowly (about 12 characters a second) in the heading style;
  4. after `played`: the **first line** of the story under it, written out the same way, with its speaker;
  5. if the story still isn't there 8 s after the first line finished: one more fitting text, then another every
     8 s, each once, in this order: the family's wish in their words ("You asked for: …", up to 120 characters,
     cut at a word with "…"), a dealt fact card ("Did you know? …"), "Now the stage is being set …" (after
     `edited`);
  6. when the story is there, the playbill ends at once (no waiting for an animation) and the review or the stage
     opens as today.
  - With reduced motion (the platform's setting) texts appear whole, with a fade.
  - A change round shows the title it already has and "The story is being changed …"; a staging-only change shows
    only today's message.
  - The fallback writer (no progress events) shows steps 1 and 2 and then the texts of step 5.
  - Screen readers hear each text once when it is complete, not per character.
- **Acceptance:**
  - widget tests of `Playbill` at phone and tablet sizes, portrait and landscape (the four sizes the other widget
    tests use): every state above, driven by a fake progress stream and a fake clock; no overflow with a 40-character
    title, a 160-character first line and the largest text scale the app's tests use; "Stop" stays reachable
    (at least 48 px, in view without scrolling); the writing-out respects reduced motion; semantics: one live
    region, each text announced once;
  - the title and first line are shown only after the gateway's word check passed them (they come from checked
    step answers; a test feeds an answer the check refuses and sees no text);
  - no text of the playbill is logged (the existing log guard);
  - `integration_test/make_story_test.dart` and `one_tap_story_test.dart`: the fake pipeline emits a title and a
    first line with small delays; the tests see both on the playbill and then the review or the stage; Android
    phone and tablet in CI;
  - German and English strings for every fixed text; no hard-coded string.
- **Non-goals:** sound or music during the wait; a picture of the stage being built; showing the plan; the
  translation screen's wait (it keeps `WritingBusy`); theme components (they are "Themes & design"'s).

## Repository and architecture
- **`maker/presentation/playbill.dart`** (new): `Playbill` (a widget taking a `Stream<WriteProgress>`, the brief's
  figures' names, tone and genre labels, the wish, `onStop`) and `PlaybillController` (pure timing: which text is
  due when, from events and a clock; unit-tested without widgets). `WritingBusy` stays for the translation.
- **`maker/presentation/playbill_text.dart`** (new, the seam): `PlaybillLine(text, style: heading | body,
  writeOut: bool)`. Today it renders a `Text` in `Theme.of(context).textTheme.headlineMedium` (heading) or
  `bodyLarge`, revealing characters with one `AnimationController`.
- **Callers:** `story_maker_screen.dart`, `story_review_screen.dart` (change round), `one_tap_screen.dart` (its
  writing step; `one_tap → maker` is an allowed dependency).
- **Controllers:** `story_maker_controller.dart` and the one-tap controller expose the progress stream they get
  from `WriteStory` (plan 6 passed the sink through).
- **Strings:** `lib/core/l10n/app_en.arb`, `app_de.arb` (`playbillWith`, `playbillAndOthers`, `playbillYouAsked`,
  `playbillDidYouKnow`, `playbillStage`, `playbillChanging`).

```mermaid
stateDiagram-v2
  [*] --> Waiting: write starts (names, tone and genre)
  Waiting --> Title: planned(title)
  Title --> FirstLine: played(first line)
  FirstLine --> More: 8 s after the line, story not there
  More --> More: every 8 s, next fitting text
  Waiting --> More: no events for 8 s (fallback writer)
  Waiting --> [*]: story there or stopped
  Title --> [*]: story there or stopped
  FirstLine --> [*]: story there or stopped
  More --> [*]: story there or stopped
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. What is shown | The title and the first line, written slowly; more text only when it takes longer, from what fits: the family's input, the figures' names, the tone or genre, a fact card | The owner, Q2: "sure maybe write it slowy in the theme heading style, add some more text, like input or something else that fits, if it takes longer." | owner 2026-12-26 |
| 2. The theme's heading style, through a seam | `PlaybillLine` is the one place that knows how a line looks. If "Themes & design" plans 3 and 12 are merged when this plan runs, it uses the theme's heading and `WrittenText` directly; if not, it ships with the Material text styles, and plan 12 of "Themes & design" converts `PlaybillLine` with the rest of `maker`'s widgets. No theme component is built here | The components are that batch's; a second written-text effect would be thrown away | ADR-0031; CLAUDE.md "Reuse screens and flows" |
| 3. Nothing gives the story away | The title must not give the turn away (the plan prompt asks for that); the idea of "Surprise me" and the plan's beats are never shown | The wait should make one want the story, not tell it | report §4.5 |
| 4. Never slower than the story | The playbill ends the moment the story is ready | A wait that shows off is still a wait | proposal |
| 5. The first line may change | The edit step may rewrite the line that was shown; the playbill doesn't correct itself | Rare, harmless, and a flicker would be worse | proposal |
| 6. Timing | 12 characters a second, 8 s between extra texts; constants in `PlaybillController`, adjusted by the owner's device check if they feel wrong | Reading speed of a child read to by a parent; a title of 40 characters takes about 3 s | proposal |

## Tasks
### T1 — The controller
- `PlaybillController` with its unit tests (events in every order, the fallback, stop, the change round).
- Check: `flutter test test/features/stories/maker/playbill_controller_test.dart`.

### T2 — The widget and the seam
- `Playbill`, `PlaybillLine`, the strings, reduced motion, semantics; widget tests at the four sizes.
- Check: `flutter test test/features/stories/maker`.

### T3 — The screens
- "Make a story", the review's change round, both one-tap ways; the controllers' streams.
- Check: `flutter test test/features/stories`; `python3 scripts/check_boundaries.py`.

### T4 — Integration tests
- The fake pipeline's delays; the two tests; screenshots as CI artifacts as the other tests make them.
- Check: CI's Android phone and tablet runs.

### T5 — Docs
- `docs/modules/stories.md` ("Maker (part)": the playbill, the state diagram above without marks; "Path of
  screens"), `TASKS.md` (the owner's device check: the wait on a phone and a tablet; and, if the Material styles
  shipped, a sub-line under "Themes & design" plan 12: convert `PlaybillLine`), `docs/log.md`. Run
  `document-with-okf`.
- Check: the OKF validator.

## Verification
All gates of CLAUDE.md "Build & test"; `make_story_test` and `one_tap_story_test` on Android phone and tablet in
CI. No native change: no local iOS run (the nightly run covers iOS). Deferred to the owner: the wait on a phone and
a tablet with a real story.

## Authority
Repository edits in `lib/features/stories/maker/**`, `lib/features/stories/one_tap/**`, `lib/core/l10n/*.arb`,
`test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. No edit to the plans or code of "Themes & design" beyond
using merged components. No dependency, no paid request. VCS writes as the batch pipeline describes.

**Blocking questions:** none.

## Review
Revision 1: self-review (2026-12-26): the states, the timing and the seam are settled; the plan works in either
order with "Themes & design" and builds none of its components. Approved by the owner 2026-12-26 with the batch.

## Execution notes (nonbinding)

- 2026-12-29, start: branch `feat/playbill` on `origin/main` 2fac779e (with plan eval-inputs' two unpushed notes
  commits); the working tree was clean. Adapted to what has landed since the plan was written, each recorded here:
  - **"Themes & design" plans 1–5 are merged**, so Decision 2's first branch applies: the title is the look's
    `WrittenText` (heading size, with the pen), no Material-only version ships and no sub-line for "Themes & design"
    plan 12 is needed. `WrittenText` draws in only on a screen that counts its visits (a `ScreenHeading`, which the
    maker's screens don't have yet), so `PlaybillLine` gives it its own look through the merged `LookScope`
    (`drawIn: first`, itself as the visit). No theme code is touched; `stories` is the first module to import `themes`
    (allowed since ADR-0031, from `presentation/` only).
  - **The title's pace is the theme's** (220 px/s, at most 5 s for a heading; design system section 6), not 12
    characters a second: `WrittenText` has one pace and a second written-text effect is what Decision 2 rules out.
    The timing counts a title as `characters / 12` s, at most 5 s. The first line and the other texts are reading
    text (a written heading takes two or three lines and shrinks; a 160-character line can't be one), revealed at 12
    characters a second.
  - **The shipped pipeline answers with the plan and the play at once and has no edit step**
    (`WriterSteps.pipeline`), so the title and the first line arrive together after the long wait. Two consequences:
    the extra texts also fill the wait before the title (the plan's diagram has it: "no events for 8 s"), with one
    rule, "quiet for 8 s, then one more"; and "Now the stage is being set …" follows the written play (`played`),
    not `edited`, which the shipped pipeline never reports.
  - **The speaking fix (#268):** every figure may be given lines, so the names line lists every named figure the
    family gave the story, whatever its role, and nothing on the playbill calls a figure silent.
  - **Outside the Authority paths, one file:** `lib/features/stories/playwright/domain/write_play_use_case.dart`,
    `ProgressPlayed` gets an optional `speaker` (outcome 4 shows the first line "with its speaker"; the step carried
    only the text). Additive, three lines.
- T1 done 2026-12-29: `maker/presentation/playbill_controller.dart` (`PlaybillController`, `PlaybillBrief`,
  `PlaybillEntry`) with 18 unit tests. Decisions: the controller is its own file (pure Dart) beside `playbill.dart`;
  it is given the time by its caller instead of holding a clock (every state is a function of the steps and when
  they came); a step stamped at the moment a text is due never moves that text (no flicker); a title that comes
  after the first line doesn't move the line.
- T2 done 2026-12-29: `playbill_text.dart` (`PlaybillLine`, the seam), `playbill.dart` (`Playbill`, the texts, and
  `PlaybillCover`, the cover with "Stop waiting"), 6 strings in both languages; 35 widget tests. Decisions:
  - `Playbill` takes the steps so far as a list, not a `Stream`: the controllers are `ChangeNotifier`s, and a step
    sent before the widget listens would be lost;
  - the tone and genre show as soon as the request is read (the same moment as `dealt`), from the request, so the
    fallback writer shows them too;
  - a small spinner stays beside the message: it shows that something is happening during the silent 20–30 s, and
    the device tests' "wait while a spinner shows" keeps working;
  - one live region whose label is the text completed last: each text is said once and the lines themselves are
    hidden from the screen reader (so an earlier text can't be read again by touch; the title is on the review);
  - strings: `playbillNamesAnd` added (a list needs its "and"); `playbillChanging` not added, `reviewChanging`
    ("Changing your story…") already says it; the English texts end in "…" without a space, as the others do.
- T3 done 2026-12-29: "Make a story" and the review's change round show `PlaybillCover`; both one-tap ways show it
  over their steps while the writing step runs. `StoryMakerController` and `OneTapController` keep `writeSteps`
  (every step in order, where they kept only the last) and the `PlaybillBrief`; `OneTapStory.onWriting` tells the
  request. Decisions: the one-tap screen uses the same cover as the maker (not an inline box under the steps: on a
  phone with several pictures it would sit below the fold, and "Stop" must stay in view), its "Stop waiting" is the
  run's "Stop" with the key `oneTapStop`, and the list's own "Stop" is hidden meanwhile; "Try again" has no "Stop",
  as before; a change round has no steps (`WriteStory.change` reports none), so it shows only the title.
  Checks: `flutter test test/features/stories/maker test/features/stories/one_tap` green (the screens' new tests at
  the four sizes: the own material, the title, the first line, the change round with and without a title, the idea
  way's wish; an answer the word check refuses reports no title and no line).
- T4 written 2026-12-29 (its check is CI's and the local emulator runs, below): `make_story_test` and
  `one_tap_story_test` see the playbill before the review (the family's figure, the title, the first line, "Stop"
  free to tap) and take the screenshots `make-story-playbill` and `one-tap-playbill-<locale>`. Adjustment: the fake
  gateway holds the staging answer until the test has seen both texts, instead of answering with small delays; CI's
  emulators have frames of seconds, and a delay could be stepped over (the lesson of `look_motion_test`).
- T5 done 2026-12-29: `docs/modules/stories.md` ("The playbill" under "Maker (part)" with the state diagram as
  built; the maker's file list, the writer's progress line, the one-tap part, the size note), `TASKS.md` (the line
  ticked, the owner's device check, a follow-up under "Themes & design" plan 12, the `writing` cut's line),
  `docs/log.md`; `document-with-okf` impact check: three more targeted updates (`docs/modules/themes.md` "Used by",
  ADR-0038's "Not yet built", the maker's files). "Path of screens" needed nothing: it is the stage sets' path, and
  the playbill adds no screen. OKF validator: conformant, the 5 known warnings. `check_boundaries.py`: 0 violations;
  `lib/features/stories/writing` is PAST MARK at 9,124 lines (mark 9,000) as on `main`: this plan adds no line to
  it (the named cut, the part `translation`, is `TASKS.md`'s open follow-up).
- Local gates and device runs, 2026-12-29, before the rebase: `flutter test` 5809 passed, 167 skipped; format,
  analyze, SPDX, licences, website and store texts clean (`check_release_texts.py`: the 5 known placeholders;
  `fetch_assets.py --check` not passing here: this worktree holds no voices or cut-out model, CI fetches them);
  `make_story_test` and `one_tap_story_test` passed on an own Android phone and tablet emulator (`--flavor play`,
  cold boot, animations off, `android_settle.sh`). Two findings of the runs: on Android the first screenshot after a
  row of frames was the frame of the capture before it, so both tests take the playbill's screenshot twice; and the
  German names line read "Mit der Hund" for a figure named with its article, so it is now "Mit dabei: {names}"
  ("… und andere"), which takes any name.
- Code review (`/code-review`, medium effort), 2026-12-29: one finding, confirmed and fixed. `OneTapStory` is one
  object for the app with one slot per callback, so the steps of a writer the family stopped waiting for could reach
  the next run's playbill (its title, or its `staged` ending the new one). Now the use case passes on only the newest
  write's steps, the controller takes steps only while its story is written and frees the slots when it is disposed;
  a widget test stops the wait and lets the writer finish.
- Rebased onto `origin/main` at `a5425480` on 2026-12-29 (after #268 to #271; the limit had stopped the session
  before the push): one conflict, `docs/log.md` (both entries kept). Nothing of the playbill narrows who may speak:
  it shows the first line with whoever speaks it, and names every figure of the request; no "silent" anywhere. The
  checks were run again on the rebased branch (results in the pull request).
- Checks on the rebased branch, 2026-12-29: `flutter test` 5834 passed, 170 skipped; format, analyze, boundaries
  (0 violations; `writing` past its mark as on `main`), SPDX and the OKF validator clean; `make_story_test` and
  `one_tap_story_test` passed again on an own Android phone and tablet emulator, both AVDs deleted afterwards.
- Remote writes, intent 2026-12-29: push `feat/playbill` (with the two notes commits of plan eval-inputs) and open
  the pull request `feat(stories): the playbill, the wait while a story is written`. Not merged by this session: the
  coordinator watches CI and merges; the `Done` line follows the merge.
- Remote writes, result 2026-12-29: pushed `feat/playbill` at `4f713181`; pull request
  https://github.com/AlSherif/kritzel-theater/pull/275 opened; runs CI 52605341270, Platform 52605341390, CLA
  52605341285. This line is committed locally only (no notes-only push); handed back to the coordinator, not merged.
- Remote writes, result: PR #275 (https://github.com/AlSherif/kritzel-theater/pull/275), head `4f713181`, CI
  52605341270 and Platform 52605341390 green; merged by the coordinator on 2026-12-29 as `4667c529`.
- Done: the playbill is built and merged (PR #275, 2026-12-29); the owner's device check is listed in `TASKS.md`. Not to be resumed.
