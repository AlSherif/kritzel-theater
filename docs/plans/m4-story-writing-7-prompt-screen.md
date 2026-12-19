---
type: Plan
title: "M4 · Story writing · 7/10 · Make a story: the prompt screen, the review and the change round"
description: "The family's first AI story flow (story type a): one 'Make a story' screen in stories/writing, opened from the Stories tab and from the Pictures, Stage sets and Figures tabs (pre-filled; reuse rule); pictures become stage sets through the existing 'stage set from an image' flow first; prompt by typing or dictation (plan 6), tone, genre and seeds (plan 3), own lines; the send notice and cost gate; then the review of the whole draft (title, cast, outline, scenes with their lines), playing the draft in the theater (StoryStage.playDraft), change requests per scene or for the whole story (the writer's change round), the question before a fixed figure leaves the background, and saving to the library with its brief. Exploration U24 (the picture's action sheet grouped) because it gains an action. Owner device check with their key."
tags: [plan, stories, writing, ui, ai, flow, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: prompt-screen
milestone: M4
batch: "Story writing"
revision: 1
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 7/10 · Make a story: the prompt screen, the review and the change round

Ticket: none. TASKS.md, M4: "Prompt screen: text + mic + simple script mode" with its entry points (owner, 2026-12-18),
"Story inputs", "Roles from the prompt" (the review's question), "Story type a (first)", "Story from several
drawings", "Backdrop subsets per scene" (the writer picks screens per scene), "Story model builds backdrops from the
drawing's non-actor parts" (through stage sets from pictures), "Regenerate story or one scene" (the change round), and
exploration U24. Batch plan 7 of 10, after plans 5 (writer) and 6 (dictation). Mode **detailed**: the main new user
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
  the story is in the Stories tab and plays; the same screen opens pre-filled from the other three tabs; leaving with an
  unsaved draft asks first; every AI failure shows a friendly message with "Try again" where it helps.
- **Non-goals:** no manual editing (plans 8 and 9; the review offers "Save and edit" from plan 8 on); no story language
  picker, translation, story types b/c, audience setting; drafts don't survive an app restart (Decision 6); no
  `.story` sharing.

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
| 5. Saving | `StoryLibrary.save` with `origin: madeHere`, `sources` = the picked pictures (and the drawings behind picked stage sets' plates), `brief` (plan 4), language = app language; then the Stories tab shows it; a save failure keeps the draft and says so | Story store rules (ADR-0006) | ADR |
| 6. Drafts | The draft lives in the session (memory); leaving with an unsaved draft asks "Keep writing / Throw away" (`leave_dialog.dart`); no draft table | A story costs 0.001–0.03 USD; a table and its migration aren't worth it in v1. Alternative for the owner: a drafts table in `writing` (survives restarts) | owner Q (recommended) |
| 7. Errors | `AuthorProblem.ai` shows `AiProblem`'s message (no key, consent, limit reached with the reset time, offline); `invalid` after repair: "The story didn't come out right. Try again?" (no story text logged); `ownLinesLost`: says which line was lost and offers to try again | Friendly errors, quality goal 2 | ADR-0003 |
| 8. U24 | The picture's action sheet groups its actions under five headings (look, cut, AI, stage, delete) or a short first level, with "Make a story" under "stage"; delete stays last | It gains an action; exploration U24 | exploration |
| 9. `StoryStage.playDraft` | New member of the port (plan 2), implemented by `theater/performance`; the play path is the stored story's, without loading | One play path | plan 2 |

## Tasks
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

### T5 — Integration tests
- Paths: `integration_test/make_story_test.dart` (the acceptance walk with the fake gateway, phone and tablet), the
  entry points from the three other tabs, leaving with a draft.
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
Repository edits as listed, including `drawings` (tabs, callback type) and `lib/app`. No new dependency. VCS writes as
the batch pipeline describes. AI budget for the agent: none (fake gateway); the owner's device check uses their key.
Blocking questions: none (Decisions 2 and 6 use the recommended answers; the owner may change them before approval).

## Review
Revision 1 — self-review; submitted for approval with the batch.

## Execution notes (nonbinding)
