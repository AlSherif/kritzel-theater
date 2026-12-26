---
type: Plan
title: "M5 · Story quality · 1/11 · The story-quality harness"
description: "First plan of the batch: an evaluation harness that measures whether a story is good, not only valid: free signals from code (cheer endings, announce lines, narrator share, echo between stories), a blind pairwise panel of three strong models, two screen judges, a safety judge, references (public-domain texts checked against a named edition, our own beat summaries of modern works, dull controls), the 60-cell matrix, a local page for the owner's 12 blind pairs and a budget ledger; dry runs on fake answers; 0 USD."
tags: [plan, stories, writing, eval, judges, rubric, references, budget, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-26T20:00:00Z }
contract_version: 3
plan_id: quality-harness
milestone: M5
batch: "Story quality"
revision: 2
approval: 'approved by the owner 2026-12-26 with the batch ("yes. with those changes i approve the batch as recommended")'
mode: detailed
baseline: b25b0636
---
# M5 · Story quality · 1/11 · The story-quality harness

Ticket: none. `TASKS.md`, M5, batch "Story quality", line 1. Inputs:
- the owner, 2026-12-26 (FIRST_DRAFT.md, "Story quality (owner, 2026-12-26)"): the test stories were "very boring";
  "Good stories first, kids stories second."; a large test run against known, successful stories, with the best and
  the worst shown at the end;
- the story-quality research report of 2026-12-26 (local, not in git; its sections 5 and 6 are restated here, so
  this plan stands alone);
- the owner's answers of 2026-12-26, verbatim:
  - Q10 (reading 12 blind pairs per round): "alright";
  - Q11 (budget): "toped up to 30 already, so yes";
  - Q12 (three real sample pictures as text input): "okay";
  - Q7 (public-domain texts verbatim, modern works only as our own short beat summaries, never quoted in prompts
    or the repository): "okay great, would love to have some douglas addams or terry pratchett examples but
    alright. Sherlock holmes can go well for detective stories - we should have that genre btw." **Decided**
    (Decision 5);
- how earlier evals are built: `test/eval/story_eval.dart`, `test/eval/send_hooks.dart`, `test/eval/story_inputs.dart`,
  `test/eval/story_models.json`, the dry runs beside them.

Mode **detailed**: the harness decides what every later round measures; it handles third-party texts and the local,
private material of real drawings.

**Runs on Fable** (CLAUDE.md, "Story generation work", owner 2026-12-26).

**When and where:** can run now, alongside "Lights & stage" (it touches only `test/eval/`, `tool/` and `docs/`). Its
own worktree, branch `feat/quality-harness` from `origin/main`. The coordinator settles where the batch's plans sit
in `TASKS.md`'s order.

**Approval:** approved by the owner 2026-12-26 with the batch "Story quality": "yes. with those changes i approve the batch as recommended". The approval covers the 11
plans, ADR-0038 (accepted), the new part `playwright`, the slot `AiModelSlot.writer`, storage format v8 in plan 10,
the 20.00 USD cap (3.15 + 7.65 + 0.50 + 8.70) and the reserve (7 USD for a dearer final run only on the owner's word,
3 USD for the other batches' checks), with one change: stage use is measured from round 0 on (plan 1's staging
screen and one judge question per round).

## Outcome and scope
- **Outcome:**
  - `test/eval/story_quality/` measures any set of stories: the code signals for each, a screen score from two small
    models, blind pairwise comparisons by a panel of three strong models, a safety verdict, and a report in numbers;
  - the references exist: about 24 public-domain pieces (German and English, in our length band), about 12 beat
    summaries of modern works written by us, 8 deliberately dull control stories;
  - the matrix of 60 cells is a committed file, and so is the 24-cell subset for round 1;
  - a local HTML page shows the owner 12 blind pairs and returns their picks as a short code;
  - every paid run goes through one budget guard and one ledger; this plan itself spends nothing.
- **Acceptance:**
  - `flutter test test/eval/story_quality` passes: the signals on the 39 committed stories reproduce the report's
    numbers (the cheer ending in 11 of 17 test stories and 12 of 22 sample stories; median spoken words 116 and
    106, within ±2 for tokenisation); the dry runs of the screen, the panel, the safety judge and the pair page pass
    on fake answers;
  - the guard test for the references passes: every verbatim text names author, year of death (1955 or earlier for
    the EU and UK's 70 years, and published before 1931 for the US), source edition and where it was taken from;
    no beat summary shares a run of eight or more words with a listed excerpt of its work (the summaries carry none);
  - nothing of a real drawing is in the diff (`test/architecture/no_real_drawings_guard_test.dart` passes; the
    harness writes real-set output only below `../kritzel-theater-evaldata/story-quality/`);
  - all gates of CLAUDE.md "Build & test".
- **Non-goals:** any paid request (plans 2, 4, 6 and 11); any change to the writer or the app; the best/worst page
  (plan 11); the staging screen's counts for plan B's props and pieces and for the animation vocabulary (plan 11
  extends `staging.dart` after that stage work).

## Repository and architecture
Everything is test and tool code; no module changes, no dependency.

- **`test/eval/story_quality/signals.dart`** (pure): per story, from the script (through `stories`' public entry):
  valid; play time and spoken words; the narrator's share of lines; speaking roles and lines per role; the share of
  lines with a stage action within one step; the cheer ending (one of the last three lines matches
  `hurra|hooray|hurray|zusammen|together|feiern|celebrate|glücklich|happy`); announce lines (`^(Ich|Wir) (gehe|gehen|
  werde|werden|mache|machen) … (jetzt|nun|zuerst|dann)`, and `I('ll| will| am going to)`, `Let's`); the
  repeated-token ratio; English words in a German text (a list of about 40: happy, birthday, wow, okay, cool …,
  minus what the Duden has taken in); for verse a rough rhyme and beat check (line-end sounds, syllable counts
  within ±1). Across stories of one cell: word distance (Jaccard on content-word bigrams) as the plot echo.
- **`staging.dart`** (pure, no AI; revision 2: moved here from plan 11, the owner's change): per finished script,
  with the theater's vocabulary as it is on `main` when the round runs:
  - scenes with a weather and scenes with a time of day other than the default, and how many different ones a story
    uses;
  - light changes that follow the plot: light, look and `transition:` steps inside a scene, counted apart from the
    scene's own look;
  - the effects used, by id and category, and how often each repeats: an effect in every scene of a story with
    three or more scenes is flagged as a smell, as is one effect making up more than half of a story's effects;
  - props and pieces where the vocabulary has them (none before plan B: the count is 0 and reported as "not yet");
  - the share of spoken lines with a stage action within one step (shared with `signals.dart`);
  - unknown effect ids and unread words (from the AI wishes).
  The **staging signals** a round compares are six numbers per set of stories: the share of scenes with weather or
  a time, plot-following light changes per story, distinct effects per story, the share of stories without a
  repeat smell, the share of lines with a stage action, and the share of stories with no unknown id.
- **`rubric.dart`**: the ten criteria with their weights (fun and humour 3; surprise, stakes, character and growth,
  voice and language 2 each; intriguing detail or fact, moral without preaching, fit to tone and genre, fit to the
  drawing's figures, playability 1 each; 1–5 each) and the two verdicts outside the score ("Would you want to hear
  it again?" and safety), and one staging question per round, asked of the panel with the story's text and its
  stage business: "Does the stage support the story, or is it decoration?" (1–5, with a one-line reason; revision
  2). The judge prompts are files in `test/eval/story_quality/prompts/` (English).
- **`judges.dart`** with `judges.json`: the screen (two small models of different families, neither the writer's;
  default `openai/gpt-6-luna` and `anthropic/claude-haiku-5.5`, swapped when one is the writer's family), the panel
  (`anthropic/claude-sonnet-5.5`, `openai/gpt-6-sol`, `google/gemini-3.1-pro`; ids and prices checked against
  OpenRouter's live list at the first paid run), the safety judge (one model reading against the audience's
  unchanged limits, quoting the line that breaks one). Pairwise: two stories of the same figures, no hint of the
  pipeline, "which would you rather sit through again, and why", then the rubric per story; the order is balanced
  across judges, both orders for finals; pairs are length-matched within 25 %; no judge from the writer's family
  for that story. A story is shown to a judge as text (title, lines with speakers, stage business in brackets),
  rendered by `story_text.dart` from the script.
- **`known_groups.dart`**: the check each judge must pass before it is trusted: it ranks the references above the
  dull controls in at least 90 % of pairs and above today's stories in at least 70 %; a judge that fails is
  replaced (the report says so).
- **`matrix.dart`** with `matrix.json`: the 60 cells (each tone alone, 9 with "sarcastic"; each genre alone, 7; 14
  tone × genre pairs covering every tone and genre twice; 12 ideas without a prompt, rotating through all 25 over
  the drawings; 8 prompt-only cells with plain family prompts; 4 own-lines cells; "sarcastic" × 3 audiences and 3
  more tones × teen and adult, 6) and the 24-cell subset; languages alternate by cell and swap across drawings.
- **Drawings:** set M, the made-up drawings (`test/eval/story_inputs.dart`; extended from 8 to the photos that have
  a recorded scan answer); set R, three real pictures as text only, read from the local scan records. Found on this
  machine: `samples/eval-records/ai-scan/<model>/` in the owner's checkout (git-ignored), not in
  `../kritzel-theater-evaldata/`; the harness takes the folder from `KRITZEL_REAL_SCAN_RECORDS` and skips set R
  when it is unset. Set R's requests, stories and judge answers are written only to
  `../kritzel-theater-evaldata/story-quality/real/`.
- **`references/`**: `public_domain/<id>.txt` with `sources.json` (author, death year, first publication, edition,
  URL, trimmed or excerpted, neutral names swapped in or not); `beats/<id>.md` (our own summaries: who wants what,
  obstacle, turn, last image, five to eight beats; no sentence of the work); `controls/<id>.txt` (written by us,
  dull on purpose).
- **`pairs_page.dart`**: writes one self-contained HTML file (no network, no script from outside): 12 pairs side by
  side, one tap each, a result code at the end that the owner pastes back. With set M only it may also be published
  as a private artifact; a page with set R's stories stays a local file.
- **`ledger.dart`**: every paid run reads the key's usage before and after (as `story_eval` does), refuses to start
  above its cap, stops at it, and appends a row (date, plan, round, cap, spent, the key's balance left) to
  `docs/evaluations/story-quality.md`, "Budget ledger".
- **`docs/evaluations/story-quality.md`** (new): method, rubric, judges, references with their sources, the matrix,
  the budget, and empty result sections for rounds 0, 1 and 2.

```mermaid
flowchart LR
  inputs["set M (made-up) and set R (real, local, text only)"] --> writer["a writer under test (plans 2, 4, 11)"]
  writer --> stories["stories"]
  refs["references (new): public domain, beat summaries, controls"] --> judges
  stories --> signals["signals and staging screen (new): code, no AI"]
  stories --> judges["judges (new): screen, panel pairwise, safety"]
  judges --> known["known-groups check (new)"]
  stories --> page["pairs page (new): the owner's 12 picks"]
  signals --> report["story-quality.md (new): numbers only"]
  judges --> report
  page --> report
  ledger["ledger (new): cap per run"] --> report
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Budget of the batch | Cap **20.00 USD** for the whole batch: round 0 3.15 (plan 2), round 1 7.65 (plan 4), the pipeline's live check 0.50 (plan 6), the final round 8.70 (plan 11); the staging question costs about 0.30 over rounds 0 and 1, taken from the final round's reruns; this plan 0. Each run has its own cap and stops at it | The owner, Q11: "toped up to 30 already, so yes" | owner 2026-12-26 |
| 2. The reserve (approved by the owner 2026-12-26 as recommended) | The eval key holds about 30 USD. The 10 USD beyond the cap are not this batch's: 7 are held for a dearer final run (if round 1 picks a mid-price writer, the final's stories cost about 8.6 instead of 1.8 USD) and are spent only on the owner's word after round 1; 3 are left for the other batches' approved checks ("Lights & stage" 0.30, the sample pack 0.05, plan B's round). The ledger shows the key's balance after every run; a run refuses to start if it would take the balance below the reserve still held | One key serves every batch; a ledger is cheaper than a second account. **Owner question** (not blocking): a separate key with a 20 USD limit for this batch would make the cap hard; recommended only if the owner wants it, it is the owner's step | owner Q11; proposal |
| 3. Pairwise and blind | The panel compares pairs; absolute scores only screen | Absolute model scores drift and favour long, safe stories; position, verbosity and self-preference are known biases (Wang et al. 2023; Zheng et al. 2023; Panickssery et al. 2024) | report §2.8 |
| 4. The owner's taste is the target | 12 blind pairs per round; agreement with the panel is reported; under 70 % the owner's picks retune the weights before the next round | The owner, Q10: "alright" | owner 2026-12-26 |
| 5. References | Public-domain texts verbatim, modern works only as our own beat summaries, never quoted. Among the public-domain pieces: two short Sherlock Holmes passages (Conan Doyle died 1930; every Holmes story was published before 1931: public domain in the EU, the UK and the US) for `detective`. Among the twelve beat summaries: one for Douglas Adams (died 2001) and one for Terry Pratchett (died 2015), both protected, as our own analysis of their devices (deadpan absurdity, the aside in the manner of a footnote, the narrator's ironic commentary, escalating logic) | The owner, Q7: "okay great, would love to have some douglas addams or terry pratchett examples but alright. Sherlock holmes can go well for detective stories". A book one owns is still protected: owning a copy gives no right to copy its text into a prompt or a public repository | owner 2026-12-26; report §3.1 |
| 6. Text checked before commit | Every verbatim text is taken from Wikisource, Project Gutenberg or Zeno and compared letter by letter with the named edition; the report's micro-exemplars were from memory | A wrong quotation of a classic in a public repository is an avoidable fault | report §3.4 |
| 7. Real pictures | Three, as stored scan descriptions (text), `data_collection: deny` like every request; requests, stories and judge texts local; numbers committed. The owner, Q12: "okay" | Hard rule: no real drawing nor anything made from one in the repository | owner 2026-12-26; CLAUDE.md |
| 8. Classics may be recognised | Names and settings swapped for neutral ones where the text allows; results shown with and without recognised pieces (the judge is asked whether it knows the text) | A judge that recognises Grimm rates the name | report §5.3 |

## Tasks
### T1 — Signals and the story text
- `signals.dart`, `staging.dart`, `story_text.dart`, their tests; the numbers of the 39 committed stories as a
  fixture (their staging signals too: the first look at how today's stories use the stage, at no cost).
- Check: `flutter test test/eval/story_quality/signals_test.dart test/eval/story_quality/staging_test.dart` (a
  story with rain in every scene is flagged; a light step inside a scene counts, the scene's look doesn't).

### T2 — Rubric, judges, known groups
- `rubric.dart`, `judges.dart`, `judges.json`, `known_groups.dart`, `prompts/`; dry runs on fake answers in
  `test/eval/fixtures/story_quality/`, reusing `send_hooks.dart`.
- Check: `flutter test test/eval/story_quality/judges_dry_run_test.dart` (order balance, length matching, the
  family rule, a failing judge replaced).

### T3 — References
- The public-domain pieces with `sources.json`, the beat summaries, the controls; the guard test
  `references_guard_test.dart`.
- Stop if: a piece's status is unclear in the EU, the UK or the US (leave it out and list it).
- Check: the guard test.

### T4 — Matrix and inputs
- `matrix.json`, `matrix.dart`; set M extended; set R's reader behind `KRITZEL_REAL_SCAN_RECORDS` (three pictures
  chosen for variety: few figures, many figures, a place with things; their names stay local).
- Check: `flutter test test/eval/story_quality/matrix_test.dart` (every tone, genre and idea covered as stated).
  With the variable set, locally: the reader finds a scan record for each of the three pictures; report the count.

### T5 — Pairs page and ledger
- `pairs_page.dart` (German and English labels, phone and desktop widths), `ledger.dart`.
- Check: the page's dry-run test (12 pairs, blind, the code round-trips); the ledger refuses a run over its cap.

### T6 — Docs
- `docs/evaluations/story-quality.md` and its line in `docs/evaluations/index.md`; `docs/modules/stories.md`
  ("Evaluation"); `docs/log.md`; `TASKS.md`. Run `document-with-okf` as an impact check.
- Check: the OKF validator; `python3 scripts/check_boundaries.py`.

## Verification
All gates of CLAUDE.md "Build & test". No device flow changes: no integration test. Nothing paid.

## Authority
Repository edits in `test/eval/**`, `test/architecture/**` (only if the guard needs a path), `docs/**`, `TASKS.md`.
Local writes below `../kritzel-theater-evaldata/story-quality/`. Reads of the local scan records. No dependency, no
paid request, no network beyond fetching public-domain texts from Wikisource, Project Gutenberg and Zeno. VCS
writes as the batch pipeline describes.

**Blocking questions:** none. Open, not blocking: a separate key with its own limit (Decision 2).

## Review
Revision 2 (2026-12-26, the owner's approval and its change): approved with the batch ("yes. with those changes i approve the batch as recommended"). The owner's change: stage use is measured from round 0 on, so the code-only staging screen (`staging.dart`) and the staging question for the panel are built here, not in plan 11; the budget split is 3.15 + 7.65 + 0.50 + 8.70.

Revision 1: self-review (2026-12-26): the plan spends nothing, every later paid run has its cap here, the
references' rule is the owner's decision, and the real pictures' material has one local home. Approved by the
owner 2026-12-26 with the batch.

## Execution notes (nonbinding)
- 2026-12-26: started on `feat/quality-harness` in the worktree `../kritzel-theater-story`, from `origin/main` f51b7e7e (the plan's baseline b25b0636 plus docs-only merges and two fixes outside `test/eval/`; nothing the plan relies on changed). The working tree was clean: no earlier changes in any planned path.
- T1 done (2026-12-26): `story_text.dart`, `signals.dart`, `staging.dart` with their tests, the fixture `test/eval/fixtures/story_quality/committed_stories.json`. The diagnosis' numbers reproduce (cheer ending 11 of 17 and 12 of 22; median spoken words 116 and 105.5; lines 13 and 11.5; roles 3 and 2; narrator share 30 % and 41 %). Decisions: (1) the cheer pattern has `happily` beside the plan's words, because the sample stories give 11, not 12, without "Happily ever after"; (2) an announce line is also the inverted German order ("Zuerst gehe ich …", the diagnosis' own example), and only a role's line counts; (3) the repeat smell "more than half of a story's effects" needs at least three effects, since with one or two it is always true; "every scene" needs three scenes as the plan says; (4) a judged text has two renderings, with and without stage business, and a pair shows the brackets only when both sides have a stage, so they never tell a judge which side is the written story; (5) the English-in-German list leaves out the words the Duden holds (okay, cool, wow, happy …), so "Happy Birthday" is found by `birthday`. Check: `flutter test test/eval/story_quality/signals_test.dart test/eval/story_quality/staging_test.dart`, 17 passed.
- T2 done (2026-12-26): `rubric.dart`, `judges.dart` with `judges.json`, `known_groups.dart`, the four prompts in `prompts/`, the fake OpenRouter `fake_judges.dart` with `test/eval/fixtures/story_quality/fake_judges.json`; `ledger.dart` with `budget.json` came with it (the judges hold every send against the run's cap; its own test is T5's). Decisions: (1) the judges' requests go through the app's own gateway under the grown-ups' preamble, so no preamble asks a judge to be gentle; the safety judge quotes the story's audience's preamble word for word as the limits; (2) the gateway's portable schema subset has no number limits, so the range 1–5 is asked for in the prompt and checked on the answer, with the gateway's one repair; (3) the substitutes are models the repository already names; the panel's fourth family is `qwen/qwen3-vl-235b-a22b-instruct`; every id is checked against the live list at the first paid run (`JudgeSet.missingJudges`), as the plan says; (4) the known-groups check needs at least five pairs of each kind per judge before it trusts one, and for the screen it compares weighted totals over every reference and control (and story) a judge scored; (5) the weights' retuning (Decision 4) is one-step hill climbing on the owner's picks (`retuneWeights`), a lean and not a fit. Check: `flutter test test/eval/story_quality/judges_dry_run_test.dart`, 11 passed (order balance, length matching, the family rule, a failing judge replaced, blindness, the cap).
- T3 done (2026-12-26): `references.dart` (the loader: references, beat summaries and controls as judged texts), `references/public_domain/` (25 texts: 12 German, 13 English) with `references/sources.json`, `references/beats/` (12 summaries, two of them German, two as device analyses: Douglas Adams, Terry Pratchett), `references/controls/` (8: 4 German, 4 English), `references/verify_sources.py` and `references_guard_test.dart` (10 passed). Decisions: (1) every text was cut out of its source by a script, never retyped, from Wikisource's proofread transcriptions (German) and Project Gutenberg (English), and `verify_sources.py` fetches each source again and compares letter by letter (layout aside): 25 of 25 agree; it needs the network, so it is run by hand, and the offline guard pins each text's SHA-256 instead; (2) the files stay verbatim, and the neutral names of Decision 8 (Holmes, Watson, Jabez Wilson, Bertha, Alice, Max und Moritz) are swapped in when a text is loaded for a judge, so "compared with the edition" stays checkable; names that are the piece (Ribbeck, Häwelmann, Kaspar, Matilda, Father William) stay, and the judge's "do you know this text" answer covers them; (3) a cut is `[…]` in the file and an ellipsis for a judge, since square brackets are stage business in the prompts; (4) the two Busch texts follow Wikisource's transcription of the 1960 critical edition of the 1865 and 1904 texts (Busch died 1908; the edition is named as it is); (5) left out: Lessing's fables (not on Wikisource; Zeno answered 503 today), A. A. Milne (free in the EU and the UK only from 2027), and nothing with an unclear status was taken; `musical` has no piece of its own, Lear's sung nonsense stands in; (6) the guard reads "shares no run of eight words with a listed excerpt" against every verbatim text the repository holds, and forbids any quotation mark in a summary, since the repository holds no excerpt of a protected work to compare with.
- T4 done (2026-12-26): `matrix.json` (60 cells, the 24 of round 1, set M's 17 drawings and the four a run takes by default), `matrix.dart` (cells, jobs, languages, the idea rotation, set M's inputs, set R's reader), `matrix_test.dart` (13 passed, 1 skipped without the variable; with `KRITZEL_REAL_SCAN_RECORDS` on the default scan model's local records: 6 records with a scan answer, 3 pictures chosen: 4 figures (4 live), 8 figures (6 live), 10 figures (2 live)). Decisions: (1) "14 pairs covering every tone and genre twice" can't hold literally (14 pairs give 9 tones 14 places): every genre is in exactly two pairs, every tone in one or two, so with its own cell every tone is covered at least twice; (2) the six audience cells are `sarcastic` for a child, a teen and an adult, and `spooky` for a teen, `funny` and `sadHopeful` for an adult; (3) an idea cell of slot s takes idea (s + 12 k) mod 25 on drawing k: one drawing gives 12 different ideas, three give all 25; (4) set M is extended beside `story_inputs.dart`, not in it (`setMInputs` over `loadInputPhotos(names:)`), because `storyPhotoNames` is the sample pack's eight drawings for other harnesses; (5) set R's three pictures are chosen by rule (the fewest figures; of the rest the most that can play; of the rest the most painted into the place), not by name, and are called `real-1` to `real-3` in every id, so no real picture's name can reach a request, a result or the repository; the sheet's size is assumed (a lying A4 page), since set R sends text only; (6) `sarcastic` is listed as `notInAppYet` until plan 7 adds it; the test otherwise holds the matrix's tones, genres and ideas to the app's lists.
- T5 done (2026-12-26): `pairs_page.dart` with `pairs_page_test.dart` (8 passed) and `ledger_test.dart` (9 passed; `ledger.dart` gained `startPlanRun`, the one call that starts a plan's paid run from `budget.json` and the ledger). Decisions: (1) the page is blind by construction: it holds the stories' text and nothing else; which text stands left is in a key file beside the page (`pairs-<round>.key.json`), and the pair's first text stands left on every other pair; (2) the result code is `KT-<round>-<twelve L or R>-<two check characters>`, so a mistyped or another round's code is refused with a reason; the page's script was run once outside a browser (node, with a stand-in for the page's elements): twelve taps give the code the harness computes; a look in a real browser on a phone is the owner's first use; (3) the labels follow the browser's language and switch with a DE/EN button; picks survive a reload where the browser allows local storage; (4) `agreementOfPicks` compares the owner's picks with the panel's by pair; `retuneWeights` (T2) takes them from there.
- T6 done (2026-12-26): `docs/evaluations/story-quality.md` (method, signals, staging screen, rubric, judges, known-groups check, references with every source, matrix, drawings, pairs page, budget, the ledger's empty table, the first free look at the 39 committed stories, empty sections for rounds 0, 1 and 2) with its line in `docs/evaluations/index.md`; `docs/modules/stories.md` ("Story quality" under the writer's evaluation); one line each in `docs/log.md` and `TASKS.md` (the harness ticked). The documentation impact check found nothing else to change: no app code, interface, module or dependency changed, and no other page describes the eval harnesses. OKF validator: conformant (the five known warnings); `check_boundaries.py`: 0 violations. Decision: the sources table on the page is generated from `sources.json`, and `ledger_test.dart` holds the page's ledger table to the header the harness appends under.
- Code review done (2026-12-26, `/code-review` at medium effort on the branch): seven findings, all confirmed and fixed with tests. (1) `startPlanRun` gave a plan its full cap on every run: a plan now has what its own ledger rows left, and nothing left refuses the run; (2) `RunBudget.finish` lost the row when the key couldn't be read at the end: the row is written with the sends' own sum and a note; (3) the balance "credit less usage" counted the key's usage of all its time: it now needs the usage at the time of the credit (`keyUsageAtApprovalUsd` in `budget.json`, null until round 0 records it before its first send; this plan reads no key), and without it a key that reports no remaining limit starts no run; (4) a judge with no verdict at all in the known-groups check kept its seat: `replaceUntrusted` walks the seat's judges; (5) a tie on the screen counted against the judge, against the comment: ties are left out; (6) a replacement could seat two judges of one family: `replacing` skips such a substitute; (7) set R could choose a record with nobody to cast: records without a figure that can play are left out and counted. Also tightened on the pairs page: a sentence with a colon is not taken for a speaker's line. `flutter test test/eval/story_quality`: 74 passed, 1 skipped.
- Local gates on the final state (2026-12-26): format check clean; `flutter analyze` no issues; `flutter test` 4715 passed, 30 skipped (the tree before the review fixes; after them `flutter test test/architecture test/eval/story_quality` 129 passed, 1 skipped); `check_boundaries.py` 0 violations; `check_spdx.py` 0 missing; `check_licenses.sh` passed; website and store text checks 0 problems; OKF validator conformant. Intent: push `feat/quality-harness` to `origin` and open the pull request; no merge by this session.
- Pushed and opened (2026-12-26): head c32ae5c3, PR #228 (https://github.com/AlSherif/kritzel-theater/pull/228); runs: CI 51906172594, Platform 51906172553, CLA 51906172620 (completed). Handed back to the coordinator, which watches CI and merges; this note is a local commit, not pushed (cherry-pick it onto the next branch with the `Done` line).
- Coordinator: PR #228 conflicted in `docs/log.md` after #227 merged; merged `origin/main` into the branch (both entries kept), pushed 367a5363 (with the notes commit e91a4c1b), CI green.
- Done: merged as PR #228 (b1431690) on 2026-12-26. Not to be resumed.
