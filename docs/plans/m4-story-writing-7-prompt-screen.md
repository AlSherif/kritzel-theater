---
type: Plan
title: "M4 · Story writing · 7/11 · Make a story: the prompt screen, the review and the change round"
description: "The family's first AI story flow (story type a): one 'Make a story' screen in stories/writing, opened from the Stories tab and from the Pictures, Stage sets and Figures tabs (pre-filled; reuse rule); pictures become stage sets through the existing 'stage set from an image' flow first; prompt by typing or dictation (plan 6), tone, genre and seeds (plan 3), own lines; the send notice and cost gate; then the review of the whole draft (title, cast, outline, scenes with their lines), playing the draft in the theater (StoryStage.playDraft), change requests per scene or for the whole story (the writer's change round), the question before a fixed figure leaves the background, and saving to the library with its brief. Revision 2 (owner, 2026-12-19): a written story is kept at once as a draft (a stored story with the system mark draft, so it survives a restart), the Stories tab filters by marks, every story offers 'Make a new story from this' (based on), deleting a story rebases the stories based on it (story store schema v4 with migration), and the family picks the story's language. Exploration U24 (the picture's action sheet grouped) because it gains an action. Owner device check with their key. Revision 3 (owner, 2026-12-20): the 'Unbearably boring' tone's instruction text is revised to be sarcastically funny, so boring that it hurts, with a small live check (up to 0.05 USD)."
tags: [plan, stories, writing, ui, ai, flow, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: prompt-screen
milestone: M4
batch: "Story writing"
revision: 3
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 7/11 · Make a story: the prompt screen, the review and the change round

Ticket: none. TASKS.md, M4: "Prompt screen: text + mic + simple script mode" with its entry points (owner, 2026-12-18),
"Story inputs", "Roles from the prompt" (the review's question), "Story type a (first)", "Story from several
drawings", "Backdrop subsets per scene" (the writer picks screens per scene), "Story model builds backdrops from the
drawing's non-actor parts" (through stage sets from pictures), "Regenerate story or one scene" (the change round), and
exploration U24. Batch plan 7 of 11, after plans 5 (writer) and 6 (dictation). Mode **detailed**: the main new user
flow, paid sends behind consent and the cost gate, new cross-module entry points.

## Outcome and scope
- **Outcome:** `stories/writing/presentation/`: `StoryMakerScreen` ("Make a story") and `StoryReviewScreen`, with a
  `StoryMakerController` (session state: inputs, brief, draft, change requests, busy, problem; pure rules in
  `writing/domain`). Entry points: a "Make a story" button on the Stories tab (and in its empty state); "Make a story"
  on a stage set in the Stage sets tab; on picked figures in the Figures tab; on a picture in the Pictures tab (its
  action sheet grouped, U24). Saving stores the story through `library` (origin made here, `sources` = the pictures,
  `brief`). `StoryStage.playDraft` plays an unsaved draft in the theater.
- **Acceptance:** with the tests' fake gateway, an integration test walks: Stories tab → Make a story → pick a stage set
  → type a prompt → tone → write (send notice shown, consent and cost gate passed) → review shows title, cast, outline
  and scenes → play the draft (theater opens and closes) → a change request on scene 2 → only scene 2 changes → save →
  the story is in the Stories tab and plays; the same screen opens pre-filled from the other three tabs; leaving the
  review keeps the draft; every AI failure shows a friendly message with "Try again" where it helps.
- **Outcome (revision 2 additions):** drafts are stories with the `draft` mark, stored at once and kept across restarts;
  the Stories tab shows marks as chips and filters ("Drafts", "Samples"); every story card offers "Make a new story from
  this" (a copy with `basedOn`, the `draft` mark and the same brief, opened in the review); deleting a story rebases the
  stories based on it in the same transaction and its dialog says how many were based on it; the maker has a story
  language picker (German, English; default: the app language). `stories.sqlite` schema v4 with a migration.
- **Acceptance (revision 2 additions):** a draft written, the app restarted: it is under "Drafts" and opens in the review;
  "Done" moves it to the stories; "Make a new story from this" on a story makes a draft based on it; deleting the middle
  story of a chain A ← B ← C leaves C based on A; a story written in German from an English app plays with the German
  voices.
- **Non-goals:** no manual editing (plans 8 and 9; the review offers "Edit" from plan 8 on); no translation
  (next batch, with versions), no grouping of versions in the library (next batch), no story types b/c, no audience
  setting; no `.story` sharing (before the beta).

## Repository and architecture
- After plans 1–6: `stories/writing` (`ScriptAuthor`, `StoryRequestBuilder`, `parseOwnLines`, the modifier list, the
  merge), `library` (`StoryLibrary.save` validates; `StoriesTab`), `stage_sets` (`StageSetsTab`, the editor, the
  "stage set from an image" flow `StageSetFromImageScreen` / `makeStageSetFromImages` / drafts), `StoryStage`
  (`stage_sets/presentation/story_stage.dart`, wired by `lib/app/stage_wiring.dart`), `audio`'s `DictationButton`,
  `ai_access`' `ensureAiSend`, `AiSendNotice`, `AiProblem` messages; `drawings`' tabs `FiguresTab`, `ImagesTab` (in
  `drawings/library_tabs`), hosted by `lib/app/library_home_screen.dart`, which passes callbacks (`TryOnStage`,
  `MakeStageSet`, …) declared in `drawings`.
- Picture action sheet: eleven actions today (U24, [exploration](../evaluations/ui-exploration-story-spike.md)).

```mermaid
flowchart LR
  tabs["Stories / Stage sets tab (stories)"] --> maker["Make a story (new, writing)"]
  dtabs["Pictures / Figures tab (drawings)"] -- "MakeStory callback, wired in lib/app (new)" --> maker
  maker -- "pictures without a stage set" --> fromImage["stage set from an image (existing flow)"]
  fromImage --> maker
  maker -- "DictationButton" --> audio[audio]
  maker -- "write: ensureAiSend, ScriptAuthor" --> author["writer (plan 5)"]
  author --> review["review (new): scenes, play draft, change requests, save"]
  review -- "StoryStage.playDraft (new member)" --> theater[theater]
  review -- "change round" --> author
  review -- "save with brief" --> library["library (stories)"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. One screen, four doors | `StoryMakerScreen({List<StageSetId> stageSets, List<DrawingId> pictures, List<FigureRef> figures})`: Stories tab (empty), Stage sets tab (that stage set), Figures tab (the picked figures), Pictures tab (that picture). `drawings` declares `typedef MakeStory = void Function(BuildContext, {List<DrawingId> pictures, List<FigureId> figures})`, `FiguresTab` and `ImagesTab` take it, `LibraryHomeScreen` passes `stories`' opener | Owner 2026-12-18, reuse rule; `drawings` must not use `stories` (callbacks wired in `lib/app`, as `MakeStageSet`) | owner |
| 2. Pictures become stage sets first | A picked picture that has no stage set opens the existing "stage set from an image" flow pre-filled (the AI's drafts if scanned); the family saves it, then the story is written on it; a picture with stage sets offers them ("use this stage set" or "make a new one"). Figures alone play on paper (a "paper" place) | A story refers to screens by id (ADR-0022), so the screens must exist; reuse rule (as "Add scene" from an image). Alternative for the owner: hidden stage sets made automatically | owner Q (recommended) |
| 3. The maker | Picked inputs as chips (add more from the library choosers that exist: stage sets, figures via `DrawingFigureChooser`); prompt field with `DictationButton`; tone, genre and seed chips (plan 3's list, optional, "Surprise me" picks a seed); "My own lines" mode (a text area, `Name: line` per line, explained in one sentence); `AiSendNotice` with the estimate for the three sends of one tap; Write → `ensureAiSend(slot: story, maxCostUsd: estimate)` → `ScriptAuthor.write`; busy state with cancel; `tooMuch` asks to pick fewer | FIRST_DRAFT Q10; review B7 | owner |
| 4. The review | Title (editable), cast with each role's figure, outline, then scenes as cards (screen thumbnail, lines in order, stage wish shown small); "Play the story" (`StoryStage.playDraft(context, Story)`: the theater resolves screens through `stories`' `playableOf(Story)` and plays); a change field per scene and one for the whole story, collected and sent as one change round (`ScriptAuthor.change`); figures in `takenFromBackground` get one question each ("The castle should speak in this story. Take it out of the background?"; no: the writer's change round keeps it fixed); "Write again" starts a new story from the same brief | Flow c with a change round (2026-12-18); roles from the prompt (2026-12-18) | spike |
| 5. Saving | A written story is stored at once through `StoryLibrary.save` as a **draft** (system mark `draft`, plan 4) with `origin: madeHere`, `sources` = the picked pictures (and the drawings behind picked stage sets' plates), `brief` (plan 4), `language` = the picked story language; every change round saves the draft again; "Done" removes the `draft` mark (a normal story); a save failure keeps the session and says so | Drafts survive a restart (owner, 2026-12-19); story store rules (ADR-0006) | owner |
| 6. Drafts | A draft is a stored story with the `draft` mark (owner, 2026-12-19; replaces revision 1's in-memory draft): listed in the Stories tab under the filter "Drafts", reopened in the review where the family left it, never shared; leaving the review keeps it (no leave question); "Throw away this draft" in the review deletes it after a plain Yes/No confirmation without the parent gate (the family's unfinished work, like correcting a scan); deleting any story, drafts included, from the Stories tab keeps the parent gate | Owner: "a draft is just a version of a story that is not published". The no-gate throw-away confirmed by the owner on 2026-12-19 ("1. ok") | owner |
| 7. Errors | `AuthorProblem.ai` shows `AiProblem`'s message (no key, consent, limit reached with the reset time, offline); `invalid` after repair: "The story didn't come out right. Try again?" (no story text logged); `ownLinesLost`: says which line was lost and offers to try again | Friendly errors, quality goal 2 | ADR-0003 |
| 8. U24 | The picture's action sheet groups its actions under five headings (look, cut, AI, stage, delete) or a short first level, with "Make a story" under "stage"; delete stays last | It gains an action; exploration U24 | exploration |
| 9. `StoryStage.playDraft` | New member of the port (plan 2), implemented by `theater/performance`; the play path is the stored story's, without loading | One play path | plan 2 |
| 10. Store schema v4 | `stories` table gains `marks` (text, the sorted mark names) and `based_on` (nullable id) for listing and filtering, filled from the document on write; migration v3 → v4 fills them from the stored documents (`marks` empty, `based_on` null for every older story); schema dump, generated steps, migration test; the C8 tables test (plan 5) covers the columns | Listing and filtering without decoding every story; ADR-0004 (owned by `library`) | isaqb |
| 11. Delete with rebase | `StoryLibrary.delete` applies `rebaseAfterDelete` (plan 4) in the delete's transaction; the delete dialog adds "N stories were made from this one; they will be linked to the story before it" when N > 0 | Owner, verbatim: "If a story is deleted, any stories based on it should be rebased to the story that the deleted story was based on, so that the linked chain may persist." | owner |
| 12. Make a new story from this | On every story card and in the review: a copy (new id, `basedOn` = this, `draft` mark, same brief, sources and script) opened in the review, where the change round and (from plan 8) the editor work on it; the original is never changed | Owner: "every story should be usable as a basis for a new story just like a draft" | owner |
| 13. Story language | A picker in the maker (German, English), default the app language; passed as `StoryRequest.language` (plan 5) and stored as `Story.language`; the review and the play use it (voices of that language) | Owner, 2026-12-19 | owner |
| 14. Marks in the UI | Marks show as chips with translated labels (l10n `markDraft`, `markSample`), never editable in the tag editor; the Stories tab's filter row offers "All", "Drafts", "Samples" (the last from plan 11 on) | System marks (plan 4) | owner |

## Owner's answers (revision 2)
- Decision 2 (pictures become stage sets through the existing flow) confirmed. Later, "not too late": a fully automated
  story from a picture with an optional prompt that may name roles and figures (the first plan of the next batch).
- Drafts and versions: Decisions 5, 6, 10–12, 14 (owner, after discussion; replaces the in-memory draft).
- Story language picker: Decision 13. U24 confirmed ("i guess yes").
- Throwing away a draft from its own review needs no parent gate; deleting from the Stories tab keeps the gate (owner,
  2026-12-19: "1. ok").

## Owner's answers (revision 3)
The owner's writer feedback of 2026-12-20 (FIRST_DRAFT.md, "Lighting & looks (owner, 2026-12-20)" and "Story
modifiers"), verbatim: "\"Unbearably boring\" is supposed to be funny, don'T just make it boring but make it so boring
that it hurts, so that is sarcastically funny again, if you can manage that. also not all stories need to be soft, we
don'T have only tiny kids, but i guess we will adress that with the audience setting."
- → Task T1b. Reason for this plan as its home: the instruction texts live with the writer (plan 5, merged as PR #125;
  it was already in CI when the feedback came), and this plan is the next one where the modifiers meet the family (the tone chips of the
  maker); the sample stories of plan 11 then use the revised text. "Not all stories need to be soft" belongs to the
  audience setting (before the beta, `TASKS.md`), not here.

## Tasks
### T1b — "Unbearably boring", sarcastically funny (revision 3)
- The English instruction text of the tone `unbearablyBoring` in `stories/writing/domain/` (the modifier list): the
  story is so boring that it hurts and becomes funny again: the narrator over-explains trivial things with great
  seriousness, nothing happens at length, the figures notice how little happens and sigh about it, exciting setups
  fizzle into nothing, a running gag of tedium; still child-friendly, still a whole story with a beginning and an end;
  the default weather stays grey (`cloudy`) until format v4 gives the tone its own look (batch "Lighting & looks").
  The labels ("Unbearably boring" / "Unerträglich langweilig") stay; if the maker shows a one-line explanation under
  the tone chips, it says the same in German and English (l10n).
- Live check: at most **0.05 USD** on the owner's key (`KRITZEL_EVAL_OPENROUTER_KEY="$(cat
  ~/.config/kritzel-eval/openrouter.key)"`, never printed; usage before and after in the execution notes): one story
  with the tone per model of the `story` slot on one base eval input, read with the modifiers spike's rubric (reads as
  intended: so boring it is funny; valid; mood calm); one tightening of the text within the budget if it only reads as
  boring. Record the result in `docs/evaluations/story-modifiers.md` ("Revised: unbearably boring").
- Check: the writer's unit tests (the text is in the request); the live check within 0.05 USD.

### T1 — Controller and rules
- Paths: `lib/features/stories/writing/{domain,presentation}/…`, unit tests (state transitions: write, busy, cancel,
  problem, change round, taken-from-background answers, save, leave).

### T2 — Maker and review screens
- Paths: `writing/presentation/story_maker_screen.dart`, `story_review_screen.dart`, l10n (de, en), widget tests at
  phone and tablet sizes, portrait and landscape (with a fake `ScriptAuthor`, a fake `Dictation`, a fake `StoryStage`).

### T3 — Entry points and U24
- Paths: `stories/library/presentation/stories_tab.dart`, `stage_sets/presentation/stage_sets_tab.dart`,
  `drawings/library_tabs/presentation/{figures_tab.dart,images_tab.dart}` (+ the picture action sheet), `drawings.dart`
  (`MakeStory`), `lib/app/library_home_screen.dart`, widget tests of the tabs.

### T4 — `playDraft`
- Paths: `stories/stage_sets/presentation/story_stage.dart`, `theater/performance/**`, `lib/app/stage_wiring.dart`,
  tests.

### T4b — Drafts, versions and the store
- Decisions 5, 6, 10–14. Paths: `stories/library/{domain,data,presentation}/**` (`DriftStoryLibrary`, `StoryStoreAccess`,
  `StoriesTab`), `stories/stage_sets/data/stories_database.dart` (the one database, schema v4) with
  `stories_database.steps.dart`, `drift_schemas/stories/`, `test/features/stories/generated/`, migration test, l10n,
  widget tests of the tab (filters, chips, "Make a new story from this", delete dialog with N) at phone and tablet sizes.
- Check: `dart run build_runner build` clean; migration test from v1, v2 and v3; unit test of the delete transaction
  (chain rebased).
- Stop if: the migration can't fill the columns without decoding a story it can't read (then leave that row's columns
  empty and record it; never drop a story).

### T5 — Integration tests
- Paths: `integration_test/make_story_test.dart` (the acceptance walk with the fake gateway, phone and tablet), the
  entry points from the three other tabs, a draft kept across an app restart (relaunch in the test where the harness
  allows it, else a fresh provider scope over the same database), "Make a new story from this", the story language.
- Check: the file on an Android phone and tablet emulator locally; CI runs it.

### T6 — Docs and delivery
- `stories.md` ("Writing (part)": the flow, a sequence diagram of write → review → change → save copied from this
  plan without its markings), `drawings.md` (`MakeStory`), architecture §5 rows, §6 runtime view "Make a story"
  (crosses `drawings`, `stories`, `audio`, `ai_access`, `theater`), §12; `TASKS.md` lines; `docs/log.md`.
- Batch pipeline: branch `feat/prompt-screen`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/record-in-place`. No local iOS run (no native change).

## Verification
All gates of CLAUDE.md "Build & test"; widget and integration tests above; Android suite in CI. Owner acceptance
(pending, listed in the PR; paid requests on the owner's own key, a few cents): make a story from a picture, a stage set
and figures on the phone and the tablet, dictate the prompt, play the draft, change one scene, save, play it from the
Stories tab.

## Authority
Repository edits as listed, including `drawings` (tabs, callback type), `lib/app` and the `stories.sqlite` schema v4
with its migration. No new dependency. VCS writes as
the batch pipeline describes. AI budget for the agent: up to 0.05 USD for T1b's live check (revision 3; otherwise the fake
gateway); the owner's device check uses their key.
Blocking questions: none (the owner answered on 2026-12-19, including the draft throw-away without a gate).

## Review
Revision 1 — self-review; submitted for approval with the batch.
Revision 2 — the owner's answers of 2026-12-19 (FIRST_DRAFT.md, "Batch \"Story writing\": the owner's answers"): the batch has 11 plans (sample stories added last); the changes to this plan are listed under "Owner's answers (revision 2)".

Approved by the owner 2026-12-19 (revision 2): "1. ok 2.picture is okay. I approve as proposed".
Revision 3 — the owner's writer feedback of 2026-12-20 on "Unbearably boring" (T1b, the 0.05 USD live check), placed here by
the coordinator's planning of the batch "Lighting & looks"; approved by the owner 2026-12-20 ("The rest you got right,
go ahead, make the plans and implement as planned.").

## Execution notes (nonbinding)
- Start 2026-12-20: branch `feat/prompt-screen` from origin/main a19cc60 (plans 1–6 merged, plan 6 as PR #129; the
  side plan library-polish as PR #126) with plan 6's 6 notes commits on top (c3aeb05); clean tree, no pre-existing
  changes. Adjustments to what plans 1–6 delivered: `StoryStage` lives in `library/presentation/story_stage.dart`
  (not `stage_sets`); the dictation button is `audio`'s `DictationButton` (`stories → audio` allowed); a written story
  is stored at once as a draft, so `playDraft` serves the unsaved-after-a-failed-save case and the review's edits.
- T1b done: the `unbearablyBoring` instruction rewritten (so boring it hurts and is funny again: the over-explaining
  narrator, nothing happening, the figures sighing about it, setups fizzling, a running gag, grey clouds, kind and a
  whole story); test that the request carries it. Live check: key usage 3.0223 → 3.0289 USD; run 1 (both story
  models): valid, calm, clouds; Muse read as intended, Haiku only boring → the one tightening ("even what the family
  asks for happens in the dullest way possible", the running gag made concrete); run 2: both read as intended.
  `meta/muse-ember-1.1:free` answered "unavailable for free" (modelUnsupported, nothing paid): not checked. Spend
  0.0065 USD of 0.05. Recorded in `docs/evaluations/story-modifiers.md` ("Revised: unbearably boring"). No one-line
  explanation under the tone chips (the maker shows the labels only), so no l10n for it.
- T1 done: `writing/domain/story_session.dart` (MakerInputs, briefOf, draftOf, storyWith, finishedOf, newVersionOf, changeRequestsOf, keepInBackgroundRequest, takenOutOfBackground, surpriseSeed, newStoryId), `writing/presentation/story_maker_controller.dart` (ChangeNotifier over ScriptAuthor, StoryMaterial, StoryLibrary, StageSetLibrary), `StoryMaterial.drawingsOf`; `library.dart` now exports `StoryLibrary`/`StorySummary`/`storyLibraryProvider`/`StoryStage` for the writing part. Decisions: (1) cancel stops waiting only; a story that still arrives is stored as a draft (paid; never drop AI output); (2) "no" for a painted figure is sent with the next change round (no extra send of its own); "yes" makes the placed figure an actor in its stage set (`withRole(actor)`); (3) a reopened draft has no outline (the outline is the answer's, not the story's) and asks again for painted figures still cast; (4) the store refuses a brief over `StoryBriefLimits` with an ArgumentError, the maker caps input below it (prompt 1000, 40 lines of 300). Tests: 15 (controller and rules).
- T4 done: `StoryStage.playDraft(context, Story)` (port in `library/presentation/story_stage.dart`, where plan 2 put the port; unwired throws), `TheaterStoryStage.playDraft` → `playDraftStory` in `theater/performance/presentation/story_play.dart` (`PlayableStories.of`, then the stored story's play path, shared as `_play`); `lib/app/stage_wiring.dart` needed no change (it wires the same instance). Tests: the draft plays in its own language without the store; a draft that breaks a rule shows the note; the unwired stage throws.
- T2 done: `writing/presentation/story_maker_screen.dart` ("Make a story": chips with choosers, idea or own lines, prompt with `audio`'s `DictationButton` in the story's language, tone, genre, story ideas with "Surprise me" only without a prompt, the story language, send notice, Write → fits → `ensureAiSend(story slot)` → write → review), `story_review_screen.dart` (title, background questions, cast, outline, scene cards with lines, stage wish and a change field, whole-story change with send notice, Play draft, Done, Write again, Make a new story from this, Throw away with a plain Yes/No), `writing_widgets.dart` (cover with Stop waiting, problem card with Try again / AI settings / Keep without the line), `story_doors.dart` (`openStoryMaker`, `openStoryDraft`, `makeNewStoryFrom`). Decisions: (5) a picture with stage sets offers them and "Make a new stage set"; one without opens `makeStageSetDrafts` (the existing flow, pre-filled once analysed), which with `makeStageSetFromImages` now completes with the saved `StageSet?` (was `void`); leaving it opens nothing; (6) the controller's `fits()` sets "too much" itself, so the maker asks before consent; (7) the send notice's range is one send (estimate / 3) to the estimate (send, retry, repair); (8) the review's title field allows 60 characters (the writer is asked for 40). Tests: 22 widget tests at the four sizes (fake writer, fake dictation, fake stage).
- T3 + T4b done: `StoriesTab(onMakeStory, onOpenDraft, onMakeNewFrom)` with "Make a story" (also in the empty state), filters All / Drafts / Samples (samples only when one exists), mark chips, a draft opens the review, "Make a new story from this" per card, the delete gate names the stories made from it; `StageSetsTab(onMakeStory)` sheet action; `MakeStory` typedef in `drawings`; `FiguresTab(onMakeStory)` picking mode with "Make a story (n)" (plates not picked); `ImagesTab(onMakeStory)` with the actions grouped (look, cut out, AI, stage; delete last; U24); all wired in `lib/app/library_home_screen.dart`. The level-1 diagram gained `stories → audio` (dictation), which the boundary check asked for. Tests: 16 new tab tests.
- T5 done: `integration_test/make_story_test.dart` with a fake `AiGateway` behind the real writer (deviation from "fake gateway" none: the gateway is faked, the writer, its LLM format and the store are real); the acceptance walk (Stories → Make a story → stage set → prompt → tone → write → review → play → change scene 2 → done → plays), the stage set, figures and picture doors (with and without a stage set), a draft kept over a fresh provider scope on the same database (no app relaunch in the harness), "Make a new story from this", a German story in the English app playing `de-DE`. Passed locally on an own Android phone emulator (Pixel 7 clone, API 34) and tablet emulator (Pixel Tablet clone, API 34); clones deleted afterwards. Found along the way: a second ARB key `reviewTitle` had replaced the figure review's title "Figures" with "Your story" → renamed to `storyReviewTitle`, and `test/core/l10n_words_test.dart` now fails on a key given twice.
- T6 done: `stories.md` (interface, owns data schema v4, depends on `audio`, layout, level 2, "Make a story and the review" with the sequence diagram, story store columns and rebase, Stories tab), `drawings.md` (`MakeStory`, grouped actions, picking mode), architecture §5 (level 1 `stories → audio`, the `stories` row), §6 runtime view "Make a story", §12 (Make a story, Draft, Review), `docs/glossary.md`, `TASKS.md` (nine lines ticked, the change round noted on the regenerate line), `docs/log.md`. The evaluation's frontmatter description from T1b was invalid YAML (a colon) → quoted; OKF validator conformant (2 known warnings).
- Checks: `dart format`, `flutter analyze` (no issues), full `flutter test` (2671 passed, 9 skipped, before the review fixes; the touched files again after them: writing 149, Stories tab 22, core, app and architecture 91), `build_runner` clean, `check_boundaries.py` 0, `check_spdx.py` 0, `check_licenses.sh` (permissive only), OKF validator conformant (2 known warnings); `integration_test/make_story_test.dart` passed on the own Android phone and tablet emulators (final version of the file on both).
- `/code-review` medium on the branch: 6 findings, all confirmed and fixed (commit "fix(stories): keep every paid answer …"): (1) a change round the family stopped waiting for replaced only the stored story, so a later "Done" or rename saved the old script over it → it now replaces the reviewed story (a rename meanwhile kept); (2) own lines could exceed `StoryBriefLimits` and fail only after the paid write; dictation skipped the prompt's cap → `withinMakerLimits` in `canWrite`, an error under the own-lines field, dictated text clamped; (3) the review offered no "Keep it without the line" for a change round → wired, the result replaces the reviewed story; (4) "Keep" had no re-entry guard and left the problem shown → guarded, the problem cleared; (5) a stopped write that lost own lines dropped the paid story → kept quietly as a draft; (6) a double tap on a draft or "Make a new story from this" opened two reviews or made two copies → the Stories tab runs its doors one at a time (`OpenStory` now returns a `Future`). Tests for each.
- Push intent: push `feat/prompt-screen` to origin and open the PR (base `main`); not merged by this session.
- Pushed head 16a58b4; PR #133 (https://github.com/AlSherif/kritzel-theater/pull/133); runs CI 50579988660, Platform 50579988721, CLA 50579988741 (completed). This note is committed locally, unpushed (a notes-only push would rerun the platform jobs).
- Merged: PR #133 as a1d56c9 (merge commit, head 16a58b4, all checks green; iOS skipped as on PRs). Next: plan 8 on `feat/record-in-place`.
- Done: 2026-12-20, merged as PR #133. Pending: the owner's device checks on a phone and a tablet (portrait and landscape): make a story from a picture, a stage set and picked figures; say the wish; play the draft; change a scene and tap Done; play it from the Stories tab; reopen a draft after a restart; make a new story from an existing one. Not to be resumed.
