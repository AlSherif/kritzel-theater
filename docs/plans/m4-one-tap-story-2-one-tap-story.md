---
type: Plan
title: "M4 · One-tap story · 2/8 · A story from a picture in one tap"
description: "The one-tap story (review D1, the owner's 'fully automated story from image flow, with an optional prompt'): the home gets two big buttons on top, 'Play a story' (the Stories tab, each story with a prominent play button) and 'Create a story' (a chooser of the ways to create a story: 'One picture, one tap' and 'Build from your library', the last choice remembered on the device, also behind the Stories tab's button; plan 4 adds 'One idea, one tap'), the sample show moves to the bottom; 'One picture, one tap' opens one screen with an optional prompt (typed or said) that may name figures and roles; after a photo is taken or picked (the crop step only when the paper isn't found) one consent and cost question covers every send, then the flow runs on its own: AI scan with the prompt as a hint, the cut assist with the on-device model, a stage set, the writer; at the end the story's review opens. drawings exports the chain 'find the figures in a photo' as a port (scanning composes plan 1's steps, a progress stream, cancellable, every failure falling back; plan 6 adds the parts step with the mouth for every actor); stories/writing gets its own one-tap session, use case and controller (D9). The manual path gets the same one flow: 'Find figures' after a scan, and a picture without figures in 'stage set from an image', run the AI scan first when an AI account is connected. ensureAiSend covers two slots. Stories record how they were made (made-from-picture, made-from-picks) on plan 1's open system marks (story format v4, ADR-0026). A short note on the AI results lists what the AI said that the app doesn't use. C9 measured. Live check within 0.10 USD."
tags: [plan, drawings, stories, writing, ai-scan, one-tap, ui, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: one-tap-story
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 2/8 · A story from a picture in one tap

Ticket: none. TASKS.md, M4, "Batch "One-tap story", first" (the flow, the `drawings` chain, the orchestrator, C9).
Inputs: the owner, 2026-12-19: "later(not too late) we want to have a fully automated story from image flow, with an
optional prompt - the prompt might describe roles and names of figures too."; 2026-12-20: "I just tried creating a
stage set and i am missing our updated flow for optimal cut outs: fone finds figures, ai scan marks boxes, phone
repairs and uses local model to perfect things? i still have separate steps and the cut out from just the ai analysis
step is not that great on a new picture i added."; the [review](../evaluations/architecture-review-story-writing.md)
(D1, C9); ADR-0002's amendment; plan 1 ([chain-use-cases](m4-one-tap-story-1-chain-use-cases.md)) and its section
"Rules for every plan of this batch", which apply here. Batch plan 2 of 8. Mode **detailed**: a cross-module flow, a
new exported port, a change to the scan request, paid requests.

## Outcome and scope
- **Outcome:**
  - **Home** (Decision 13): two big buttons on top, "Play a story" ("Geschichte abspielen", key `homePlayStory`) and
    "Create a story" ("Geschichte erstellen", key `homeCreateStory`); below them "Scan a drawing" and "Library" as
    today; "Play sample show" (key `playSampleShow` unchanged) moves to the bottom.
  - **"Play a story"** opens the library on the Stories tab (the normal Stories tab UI; `libraryTabProvider` set to
    `stories` before it opens, so it doesn't land on the last tab). Each story there shows a prominent play button:
    today tapping a card already plays it and its corner shows a 48 dp play mark that is only decoration; it becomes
    a real round "Play" button of at least 64 dp (key `playStoryButton-<id>`, the story's title in its semantics label)
    on every playable card, the card tap still plays, a draft keeps its edit mark (opens its review), a story that
    can't play shows no button (as today). The cards' layout is checked at the four sizes.
  - **"Create a story"** opens a chooser (`stories/writing/presentation/create_story_screen.dart`, opened through
    `openCreateStory` exported by `stories.dart`): one big card per way to create a story, each with an icon, a title
    and one line (labels proposed here, polished by the executor and listed in the PR):
    - "One picture, one tap" ("Ein Bild, ein Fingertipp"; "Take a photo; the AI makes the whole story." / "Foto
      machen, die KI macht die ganze Geschichte."; key `createFromPicture`): the one-tap screen;
    - "Build from your library" ("Aus der Bibliothek bauen"; "Pick stage sets and figures, then let the AI write." /
      "Bühnenbilder und Figuren aussuchen, dann schreibt die KI."; key `createFromLibrary`): the maker as today.
    The entries are a list in `writing` that plan 4 extends ("One idea, one tap", and the switch "The AI may add more
    from the library" on the first two). The ways are choices made while creating, never settings: nothing goes into
    the settings hub. The device remembers the last choice (`writing/data/create_story_choices.dart`, a small
    shared_preferences store as other device settings): the chooser marks the last-used entry ("Last time" / "Zuletzt")
    and gives it the focus; the entries keep their order (moving them would confuse a child). The Stories tab's "Make a
    story" button (key `storiesMakeStory`) opens the same chooser and is renamed "Create a story" (one flow, CLAUDE.md
    "Reuse screens and flows"); the doors that open the maker with a pick (a figure's or a stage set's "Make a story")
    stay direct.
  - **How the story was made:** the session knows its way (`StoryMaking` in `writing/domain`: `picture` here, `picks`
    for the builder; plan 4 adds `idea` and the library switch); it feeds the device memory and the story's system
    marks: a one-tap story is stored with `made-from-picture`, a story from the builder with `made-from-picks` (set in
    `draftOf`), both kept through "Write again" and the change round (Decision 14).
  - **The marks of how a story was made** (Decision 14), on plan 1's open system marks and story format v4:
    `stories/library/domain/story_marks.dart` (new) names the known story marks `StoryMarks.madeFromPicture`
    (`made-from-picture`), `madeFromPicks` (`made-from-picks`), `madeFromIdea` (`made-from-idea`) and
    `withLibraryThings` (`with-library-things`); this plan sets the first two in `draftOf`, plan 4 the other two. A
    derived story ("Make a new story from this", "Write again") keeps the original's marks except those the app knows to
    differ (`draft` follows the new story's state; a way's mark is set by the way that made it); unknown marks stay
    (plan 1 keeps them through every load and save).
  - **What the AI said that the app doesn't use** (ADR-0026, rule 4): the scan parser already keeps every unmapped
    value in the extras of the analysis, the drawing and each figure and unknown tag categories in `TagSet.extra`
    (ADR-0017, nothing cut or dropped); a pure summary `ai_scan/domain/scan_unknowns.dart` (`scanUnknownsOf(analysis)`:
    how many and which field names, per figure) feeds a short note on the AI results (`ai_results_pager.dart`): "The
    AI also said N things the app doesn't use yet" / "Die KI hat noch N Dinge gesagt, die die App noch nicht nutzt",
    tap for the list (field names and values as text). Nothing is shown during a one-tap run (no screens until the
    review); its scans show the note when their picture's AI results are opened.
  - **The one-tap screen** (`stories/writing/presentation/one_tap_screen.dart`): an optional prompt field (the maker's
    limits, `DictationButton` as in the maker), the story language (default the app's), "Take a photo" and "Pick
    photos" (1 to `StageSetLimits.maxScreens` pictures; each becomes one screen of one stage set, ways to the right).
    Without a connected AI account it says so and links to the AI settings (behind the parent gate, as today).
  - **Run:** each photo is straightened at once (plan 1's step); a photo whose paper isn't found opens the existing
    crop step (`CornerEditor`) for it; then one `ensureAiSend` with the summed estimate (every picture's scan plus the
    writer's three possible sends at the largest request); then a progress view with one row per step and picture
    (looking at the picture, cutting out the figures, making the stage set, writing the story), "Stop" ending after the
    running step. At the end the existing `StoryReviewScreen` opens on the new draft (play, change, done, write again).
    The figures, the stage set and the story are saved; the existing screens stay the way to correct each step.
  - **`drawings`' chain** (`scanning/domain/find_figures_use_case.dart`, exported through `drawings.dart` with `show`
    together with `findFiguresProvider`): `FindFigures` port with `straighten` (plan 1), `estimate(drawings, {hint,
    language})` and `run(drawing, {analyze, hint, language, save})` → `FindFiguresRun` (`progress` stream, `cancel()`):
    AI scan (optional, with the hint) → proposals with the cut assist and the model → save (when `save`); progress
    events `Analysing`, `Analysed`, `AnalysisFailed(failure)` (the run goes on locally), `Cutting`, `FiguresSaved(figures)`,
    `FindFailed`.
  - **The scan hint:** `AnalysisInput.hint` (optional, at most `maxMakerPromptLength` characters) goes as a text part
    after the image; the instructions say to use a name the family gives when it clearly means a drawn figure, and its
    role words for the default role; the scan record is unchanged (the hint is input, not stored).
  - **`stories/writing`:** `domain/one_tap_session.dart` (the run's state rules: pictures, steps, what may be stopped,
    what is kept), `domain/one_tap_story_use_case.dart` (the orchestration: chain per picture → `draftHints` → plan 1's
    stage set core (taken out: the figures whose default role isn't `fixed`, the AI scan's draft rule) → the request from
    the brief (prompt, the new stage set, language) → `ScriptAuthor.write` → `draftOf` → stored as a draft),
    `presentation/one_tap_controller.dart`; `ScriptAuthor.maxCostUsd(language)` (the estimate of the largest request,
    three sends) for the gate before the figures exist.
  - **The manual path's one flow:** at the end of a scan, the two buttons "Let the AI analyze" and "Find figures" become
    one "Find figures": with a connected AI account and a switch "with the AI" (on by default), the AI scan runs first
    (send notice, consent and cost gate as today), then the review opens and cuts with the AI's boxes and the model;
    without an account, or with the switch off, it opens the review as today. "Stage set from an image" on a picture
    without cut figures offers "Find the figures" that runs the same and comes back to the chooser with the AI's
    drafts preselected.
  - **`ai_access`:** `ensureAiSend(context, slot: …, alsoSlots: {…}, maxCostUsd: …)`: the cost gate asks the parent
    when any of the slots' models is paid and the sum passes the daily limit.
  - **C9:** "where is this stage set used" measured with a large generated library; the `stage_set_uses` index built only
    if it is slow (Decision 9).
- **Acceptance:** the integration test walks home → "Create a story" → "One picture, one tap" → prompt "Die Katze heißt Mimi" → pick a real
  test photo → (fake gateway: the recorded scan answer and a recorded story) → the review shows a story whose cast
  names "Mimi" → play the draft → the Stories, Figures and Stage sets tabs list the new story, figures and stage set;
  "Stop" while writing keeps the figures and the stage set and stores a story that still arrives as a draft; a photo
  without found paper shows the crop step; a failed AI scan still cuts locally and writes the story from the local
  figures; phone and tablet, German and English. The live check on the six real photos: every photo yields a story;
  `checkWholeFigure` passes for the actors as in the cut-out fix; a prompt naming a figure gives that name in at least 5
  of 6 runs. A second walk: home → "Play a story" → the Stories tab → the play button of a sample story plays it;
  the Stories tab's "Create a story" opens the same chooser, whose "Build from your library" opens the maker; the
  chooser marks the way used last time (after a restart too); phone and tablet, German and English; the existing tests that open the maker from the Stories tab go through the chooser.
- **Non-goals:** no figure review before writing (the owner wants one tap; corrections afterwards), no parts step in
  this plan (plan 6 adds it, with the mouth, for every actor, and leaves room for it here: the chain's steps are a list
  and the progress view has one row per step), no library candidates (plan 4), no change to the maker's own screen, no
  new AI slot, no story details page (the card itself carries the play button).

## Repository and architecture
- After plan 1: the step use cases (`StraightenPhoto`, `AnalyzeDrawing`, `FigureProposals`) and `StageSetFromPictures`;
  `writing/domain/story_session.dart` (`MakerInputs`, `briefOf`, `draftOf`), `writing/data/story_material.dart`
  (`StoryMaterial.build`: a data class; the use case takes it through a small domain port `StoryRequestSource`
  implemented by it), `writing/domain/script_author.dart`, `stories/library` (`StoryLibrary`), `StoryReviewScreen`
  and `openStoryInReview`; `scanning/presentation/scan_screen.dart` (end of a round: analyze, then "Find figures"),
  `corner_editor.dart`; `ai_scan/data/ai/scan_request.dart`, `drawing_analyzer.dart` (`AnalysisInput`);
  `ai_access/presentation/ensure_ai_consent.dart`; `lib/app/app.dart` (home: today "Play sample show", "Scan a
  drawing", "Library"), `lib/app/library_home_screen.dart` (`libraryTabProvider`, the writer's doors),
  `stories/library/presentation/stories_tab.dart` (the card: tap plays, a decorative play mark, `storiesMakeStory`).
- The modules' arrows don't change: `stories → drawings, ai_access` exist; `drawings` exports one more port.

```mermaid
sequenceDiagram
  participant S as OneTapScreen and controller (new, writing)
  participant U as OneTapStory use case (new, writing/domain)
  participant F as FindFigures chain (new, drawings/scanning, exported)
  participant P as StageSetFromPictures (plan 1, stage_sets)
  participant W as ScriptAuthor (writing)
  S->>F: straighten each photo (crop step only if the paper isn't found)
  S->>S: ensureAiSend(vision + story, scan estimates + writer bound)
  S->>U: run(pictures, prompt, language)
  loop each picture
    U->>F: run(drawing, analyze, hint = prompt, save)
    F-->>U: progress, figures saved
  end
  U->>P: choose plates (non-fixed taken out), draft, save
  U->>W: write(request from the brief)
  W-->>U: story
  U-->>S: draft stored, progress done
  S->>S: open StoryReviewScreen (existing)
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. One tap means one question | The family takes the photo(s) and taps once: one consent and cost question for the whole run, then no screen until the review; the figure review and the stage set editor are skipped and stay reachable from the library | The owner: "fully automated story from image flow"; rejected: a review stop before writing (that is today's manual path) | owner |
| 2. Several pictures | 1 to 6 pictures (the stage set limit), each one screen of one stage set, as "Make a stage set from these" does | The same rules as the existing drafts flow | rule, owner (2026-12-20, as recommended) |
| 3. Plate rule | Taken out of a picture: the figures whose default role isn't `fixed` (`draftHintOf`), the rest stays painted; title and setting from the scan (`draftTitleAndSetting`) | The AI scan's draft rule, already accepted by the owner (plan stage-set-drafts) | ADR-0017 |
| 4. The prompt as the scan's hint | The family's prompt is sent with the picture as a text part; the scan uses names and roles it clearly gives for drawn figures; not stored in the scan record | The owner: "the prompt might describe roles and names of figures too"; text already allowed with an image under consent (the parts request sends name and "what") | owner, ADR-0017 |
| 5. The gate before the figures exist | `ensureAiSend` with `alsoSlots: {story}` and the sum of the scans' estimates and `ScriptAuthor.maxCostUsd(language)` (three sends at `maxStoryInputCharacters`); the writer's actual send is not asked again | Review B7's rule (one tap's estimate covers every send); the figures don't exist when the family taps | review B7 |
| 6. Failures fall back | AI scan fails → the chain cuts locally (presort only, as without the AI) and the run goes on; no paper found → crop step; model fails or times out → the repair fallback (ADR-0025); no figure at all → the stage set has the picture as its plate and the writer casts nothing (a narrator story) or the flow stops with "No figures found; check the picture" (executor's choice, documented); writer fails → the figures and stage set stay, the review isn't opened, the message offers "Try again" (writes again) and "Open the stage set" | "falls back on every failure as the screens do today" (D1) | review D1 |
| 7. Stop | "Stop" ends after the running step; a paid scan answer is stored, a story that still arrives is stored as a draft (the maker's rule: never drop AI output); figures and the stage set made so far stay | owner's rule | owner |
| 8. The manual path's one flow | "Find figures" at the end of a scan and in "stage set from an image" runs the AI scan first when an AI account is connected and the switch "with the AI" is on (default on), then the review cuts with the boxes and the model; the switch remembers the family's last choice (device setting in `drawings`) | The owner's "i still have separate steps"; one flow for both paths | owner (2026-12-20, as recommended) |
| 9. C9 measured | A test with a generated `stories.sqlite` of 300 stage sets × 3 screens × 6 figures and 300 stories measures `stageSetUsage` per question on the host (debug and `--release`-like `flutter test` numbers both noted); if one question takes more than 100 ms, the `stage_set_uses` index is built (written with the stage set like `story_uses`, `stories.sqlite` schema 5, additive, backfilled in the migration); otherwise the numbers go to `stories.md` and the TASKS line stays "before the beta" | The review: "the one-tap flow makes a stage set per picture, so measure it there"; the owner: "measure with a large test library first" | review C9, owner |
| 10. Placement | The chain in `drawings/scanning/domain` (it composes `ai_scan` and `review`), exported as a port; the orchestrator in `stories/writing/domain` with its own session and controller (D9); no new module arrow | ADR-0002 amendment's example; D9 | ADR-0002 |
| 11. Live check | `test/eval/one_tap_eval.dart` (skipped without a key, never in CI, with a dry-run test): the six real photos through the chain with the app's adapters (the model's recorded host masks or the real model on the host, as the cut-out eval does) and the writer, once without and once with a prompt naming one figure; counts: findings, whole figures, names taken from the prompt, valid stories, cost per run; at most **0.10 USD** | Proves the chain on real drawings | owner |
| 12. Docs | ADR-0017 amendment (the chain, the hint), ADR-0016 note (two slots in one gate), architecture §6 runtime view "One-tap story" (the diagram above without markings), `drawings.md`, `stories.md` ("Writing (part)", the chooser, the play button), `ai_access.md`, glossary ("one-tap story"), `FIRST_DRAFT.md` (the home's new order, the owner's answer of 2026-12-20, with the date), `TASKS.md`, `docs/log.md` | Diagram of how it works after the change goes to the docs | isaqb |
| 13. Home and the chooser | "Play a story" and "Create a story" on top, the sample show at the bottom; "Play a story" is the normal Stories tab with a real play button on each card; "Create a story" is one chooser in `writing` (its entries a list later plans extend), reached from the home and from the Stories tab's button; the chooser and the one-tap screen are pushed by the shell through `stories.dart`'s `openCreateStory` (the tabs don't use `writing`) | The owner's answer to question 5 (2026-12-20); one chooser instead of a third home button, so the home stays two choices and every way to create a story sits in one place | owner |
| 14. The marks of how a story was made | The one-tap way sets `made-from-picture`, the builder `made-from-picks`, plan 4 `made-from-idea` and `with-library-things`; the constants live in `stories/library/domain/story_marks.dart` (marks only stories store), the open `SystemMark` type and `draft`/`sample` in `resources` (plan 1) | The owner: "the stories themselves know via tag/mark", "we should do them like system tags, they should be easily extensible and not require a change of format"; plan 1's v4 makes any well-formed mark storable, so a new mark is a constant, not a format change | owner, ADR-0026 |
| 15. The AI scan's note here | The summary function and the note on the AI results go into this plan | The scan chain is built here, the extras are already stored, so it is a pure summary and one widget (small); one-tap runs show nothing extra, their scans show it later on the picture's AI results | ADR-0026, owner |

## Tasks
### T1 — The chain in `drawings`
- Paths: `lib/features/drawings/scanning/domain/find_figures_use_case.dart` (new), `scanning/presentation/
  scanning_providers.dart`, `drawings.dart` (export with `show`), `ai_scan/domain/drawing_analyzer.dart`
  (`AnalysisInput.hint`), `ai_scan/data/ai/scan_request.dart`, `openrouter_drawing_analyzer.dart`, tests (the chain with
  fakes: success, AI failure → local, model failure → fallback, cancel after a step, save off), the scan request's
  tests with and without a hint.
- Check: `flutter test test/features/drawings`.

### T2 — The manual path's one flow
- Paths: `scanning/presentation/scan_screen.dart` (one "Find figures" with the switch), the switch's setting (a small
  store in `drawings`, shared_preferences as other device settings), `stories/stage_sets/presentation/
  stage_set_from_image_screen.dart` ("Find the figures" for a picture without cut-outs, through `drawings.dart`'s
  exports), widget tests at phone and tablet sizes, portrait and landscape, German and English;
  `integration_test/scan_test.dart` and `ai_scan_test.dart` adjusted to the merged button.
- Check: `flutter test test/features/drawings/scanning test/features/stories/stage_sets`.

### T3 — The one-tap use case and screen
- Paths: `lib/features/stories/writing/domain/one_tap_session.dart`, `one_tap_story_use_case.dart` (new),
  `writing/domain/script_author.dart` (`maxCostUsd`), `writing/data/openrouter_script_author.dart`,
  `writing/data/story_material.dart` (implements `StoryRequestSource`), `writing/presentation/one_tap_controller.dart`,
  `one_tap_screen.dart` (new), `writing_providers.dart`, `writing.dart` and `stories.dart` (exports for the shell),
  `lib/features/ai_access/presentation/ensure_ai_consent.dart` (`alsoSlots`), `writing/presentation/
  create_story_screen.dart` (new, the chooser), `writing/data/create_story_choices.dart` (new, the last choice),
  `writing/domain/story_making.dart` (new, the way), `lib/app/app.dart` (the home's order and two new buttons),
  `lib/app/library_home_screen.dart` (open on the Stories tab; the tab's button opens the chooser),
  `stories/library/presentation/stories_tab.dart` (the play button, the button's new label), l10n; unit tests of the session and use case (fakes of `FindFigures`, `StageSetFromPictures`, `ScriptAuthor`,
  `StoryLibrary`), widget tests at the four sizes in both languages (the home, the chooser, the Stories tab's cards with the play
  button).
- Check: `flutter test test/features/stories test/features/ai_access test/app`.

### T4 — Integration test
- Paths: `integration_test/one_tap_story_test.dart` (new; the acceptance walks: the one-tap story and "Play a
  story"; the existing integration tests that open the maker from the Stories tab (e.g. `make_story_test.dart`) go
  through the chooser; the acceptance walk with a real test photo from
  `integration_test/fixtures/real_photos.dart`, the recorded answer from `real_scan_answers.dart`, a recorded story;
  phone and tablet, German and English; stop while writing; a photo without paper; a failed scan).
- Check: the file on an Android phone and tablet emulator locally; CI runs it.

### T4b — The marks of how a story was made
- Paths: `lib/features/stories/library/domain/story_marks.dart` (new), `library/library.dart` (export),
  `writing/domain/story_session.dart` (`draftOf` sets the way's mark; a derived story keeps the original's other
  marks), the one-tap use case, unit tests (each way's mark, derived stories, an unknown mark kept), `stories.md`.
- Check: `flutter test test/features/stories`.

### T4c — The AI scan's note
- Paths: `lib/features/drawings/ai_scan/domain/scan_unknowns.dart` (new, pure), `ai_scan/presentation/
  ai_results_pager.dart`, l10n, unit tests (no extras, extras at each level, unknown tag categories), widget tests at the
  four sizes in both languages; `integration_test/ai_scan_test.dart` gets a recorded answer with one unknown field and
  sees the note.
- Check: `flutter test test/features/drawings/ai_scan`.

### T5 — C9 measurement
- Paths: `test/features/stories/stage_sets/stage_set_usage_size_test.dart` (new), and only if Decision 9's threshold is
  passed: `stories/stage_sets/data/stories_database.dart` (schema 5, `stage_set_uses`), `drift_stage_set_library.dart`,
  `library/data/stories_resource_usage.dart`, the generated code, migration tests and `stories_tables_test.dart`.
- Check: the numbers in the execution notes; `dart run build_runner build` current.

### T6 — Live check (paid)
- Paths: `test/eval/one_tap_eval.dart`, its dry-run test, results in `docs/evaluations/ai-scan.md` (section "The one-tap
  chain") with the cost.
- Check: the dry run in CI; the live run within 0.10 USD. Stop if: the key's usage would pass the cap.

### T7 — Docs and delivery
- Decision 12. Batch pipeline: branch `feat/one-tap-story`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/screen-hints`. No local iOS run (no native change).

## Verification
All gates of `CLAUDE.md` "Build & test"; the chain's and the orchestrator's unit tests; widget tests at the four sizes in
both languages; the new integration test and the adjusted scan tests on Android in CI; the live check's numbers.
Owner acceptance (pending, listed in the PR; a few cents on the owner's key): a story from a new photo on the phone and
the tablet, with and without a prompt naming a figure; the manual "Find figures" with the AI on a new picture.

## Authority
Repository edits as listed (`drawings`, `stories`, `ai_access` (the gate's parameter), `lib/app`, l10n, tests,
integration tests, `test/eval/**`, docs, `TASKS.md`); no story format change (plan 1 made v4); a `stories.sqlite`
schema 5 only under Decision 9. Agreed
extension: paid OpenRouter requests with the six real test photos (the straightened paper area only, `data_collection:
deny`; the owner allowed these photos, 2026-12-19) and text, within **0.10 USD** on the owner's key. No new dependency.
VCS writes as the batch pipeline describes. Blocking questions: none (the owner answered the open decisions, below).

## Owner answers (2026-12-20)
Owner answers (2026-12-20): questions 3 and 4 as recommended; question 5: "play example should be at the bottom. top should be a) "play a story", b) "create a story". a) can open the story tab, click on a story, should show a prominent play button. This can be the normal story tab UI. b) should let you choose from the possible options of creating a story."; question 11: "ask for the mouths for all figures. use a more efficient option if possible but we want high quality one-taps."

1. **Several pictures in one tap:** 1 to 6, one screen each, as recommended (Decision 2).
2. **The manual "Find figures" uses the AI by default** when an account is connected, as recommended (Decision 8).
3. **The home:** no third button; "Play a story" and "Create a story" on top, the sample show at the bottom, the
   one-tap flow as "One picture, one tap" in the chooser (Decision 13).
4. **Mouths in the one-tap flow:** plan 6 ([mouths](m4-one-tap-story-6-mouths.md)) adds the parts step with the mouth
   for every actor to this plan's chain and its summed estimate; this plan keeps the chain's steps a list so it fits.
5. **The ways of creating (question 8, answered later the same day):** "Q8: a, b, and c should not be in settings at
   all, they are just choices you make during story creation. i am not sure if the story needs to know how it was
   created, but i guess it makes sense to add a tag (or system tag, mark - whatever we already use). but yes, we can
   have a choice "one-tap from picture", "build from stage set/resources", "one-tap from idea". "Also use things from
   the library" could be a switch on the first two. The second option "build from stage set/resources" should allow to
   go into resources and add different resources and even scan a new image and build new figures and stagesets and
   still return to continue preparing for the story. Your question: the device can remember the last choice on
   creation and the stories themselves know via tag/mark." This plan: the chooser's first two entries with the device
   memory (Decision 13), the way in the session and its mark (Decision 14); plan 4: the third entry, the switch and
   the trip into the library.
6. **Open marks and robustness:** on the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed"
   Then the coordinator asked: "Should the robustness rule keep unknown fields too, and open newer-version files as far as the app understands them?" The owner: "yes". Plan 1 makes the story format v4 with open marks, unknown fields and
   newer versions (its Decision 12); this plan sets the marks of how a story was made (Decision 14) and adds the AI
   scan's note (Decision 15); the rule is ADR-0026 (plan 1).

Approved by the owner 2026-12-20 with the answers above.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 2 (glow-tags) changes the scan request this plan extends with the hint: it adds its light and glow words and
the sky-body sentence next to the hint text. Sky bodies cut as `fixed` figures stay painted on the one-tap plate
(Decision 3); its plan 5 (lights-and-toolkit) takes light figures out of the flat images, so the one-tap stage sets get
them as layers there.
Its plan 3 (script-format-v4) becomes format **v5**: plan 1 already took v4 (open marks, unknown fields and steps,
newer versions; its Decision 12), so
its migration is v4 → v5 and its schema `story.v5.schema.json`; the marks are done and need nothing there. Under
ADR-0026 its new step kinds are opaque steps to v4 apps (plan 1's `OpaqueStep`), and its reader keeps extras as v4's does.
Its ADR "Looks are data" takes the next free number after ADR-0026.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the chain is a port of
`drawings` composed in `scanning` (no new part arrow), the orchestrator lives in `writing` with its own session (D9),
the gate's summed estimate uses a writer bound because the figures don't exist yet, `StoryMaterial` is reached through
a domain port so the use case stays pure. Revised the same day after the owner's answers (revision 1, before the approval): the home's two buttons and the "Create a story" chooser (Decision 13), the play button on the Stories tab's
cards, the parts step left to plan 6; then with the answer to question 8: the entries' labels, the device memory of
the last choice, the way in the session; then with the owner's robustness rule: open marks with the additive format
v4 and the marks set from the start (Decision 14), the AI scan's note (Decision 15); then with the owner's "yes" to
unknown fields and newer versions: the format work moved to plan 1 (its Decision 12), this plan sets the marks only.
Approved by the owner 2026-12-20
with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-20: branch `feat/one-tap-story` at 20612fe (origin/main b6fcb97 = plan 1 merged as PR #151, plus plan 1's
  two notes commits); baseline fe5f95c; worktree clean before the first edit.
- T1 done (0894250): `FindFigures` port + `FindFiguresChain` (`scanning/domain/find_figures_use_case.dart`), events
  `Analysing`, `Analysed(findings)`, `AnalysisFailed`, `Cutting`, ends `FiguresSaved`/`FiguresFound` (save off)/
  `FindFailed`/`FindStopped` (added: a stop needs its own end), `done` future; `straighten(bytes, {corners})` (new
  `StraightenPhoto.straighten`, so the caller keeps the photo for the crop step after `PaperNotFound`); model entries
  `ai_scan/ai_scan_model.dart` and `review/review_model.dart` so `scanning/domain` stays pure; `findFiguresProvider`
  exported. `AnalysisInput.hint` (≤ `maxScanHintLength` 1000, trimmed, blank = none), sent as a text part after the
  image; the instructions got a "THE FAMILY'S WORDS" paragraph. The chain saves in "Cut more" mode (a drawing's saved
  figures are left out and kept). Tests: chain with fakes (9), request with and without a hint.
- T2 done (4e402c0, ai_access cd8988d): `FindFiguresStep` (`scanning/presentation/find_figures_step.dart`) at the end
  of a scan: one "Find figures" (key `scanReviewFigures` kept), the switch "With the AI" (`findFiguresWithAi`,
  `drawings.findFigures.withAi`, default on) only with an account; a run with a failed picture stays for "try again",
  the next tap opens the review. `findFiguresIn` (exported) for "Stage set from an image": "Find the figures"
  (`fromImageFindFigures`) on a picture without cut-outs, back with `draftHintOf`'s preselection. Decision: "connected"
  is a new `aiAccountConnectedProvider` in `ai_access` (key stored, no network; refreshed on connect/disconnect), an
  additive export, because no exported way said whether an account exists. `ensureAiSend(alsoSlots:)` done here too
  (T3's path). `scanAnalyze` string removed. Tests: scan screen (AI first at the four sizes, switch off remembered,
  German), from-image "Find the figures" (four sizes, en/de), cost gate two slots, connected provider; integration
  `ai_scan_test`, `stage_set_drafts_test` adjusted. `flutter test test/features/drawings` 1,035 passed (before T2's
  edits), `scanning` 102 passed after.
- T4b done (8b06aca): `StoryMarks` (`library/domain/story_marks.dart`: `made-from-picture`, `made-from-picks`,
  `made-from-idea`, `with-library-things`, `keptBy`), `StoryMaking` (`writing/domain/story_making.dart`);
  `MakerInputs.making`/`keptMarks`, `draftOf(making:, kept:)`; `newVersionOf` keeps every mark but draft and sample.
  The builder's stories now carry `made-from-picks` (maker tests updated).
- T3 done (bb9318d drawings, 28a601b stories): `OneTapSession`, `OneTapStory` (+ `OneTapRun`, ends `OneTapDone`/
  `OneTapStopped`/`OneTapWriteFailed`/`OneTapFailed`), `StoryRequestSource` port (implemented by `StoryMaterial`),
  `ScriptAuthor.maxCostUsd` (the largest request × 3), `OneTapController`, `OneTapScreen`, `CreateStoryScreen` +
  `createStoryWays` + `openCreateStory`, `CreateStoryChoices` (`stories.createStory.last`), home and Stories tab.
  Decisions: (1) the draft rule takes out every non-fixed cut-out on every picture, analysed or not (one tap has no
  step to choose them); (2) "Stop" while writing ends the run at once, the use case still stores a late story as a
  draft; (3) after a writer failure: "Try again" and "Build from your library" with the stage set preselected,
  instead of "Open the stage set" (stories reaches the stage set editor only inside `stage_sets`; the maker is the
  existing flow); (4) straightened pictures stay in the library when the gate is declined: the screen keeps them with
  "Make the story" and "Other pictures"; (5) the crop step for one photo is a new `drawings` export
  `askPaperCorners` (the scan's corner editor and buttons, shared `CropStepLayout`); (6) German labels use the app's
  word "Kulisse" for stage set; (7) the play button is an `IconButton.filled` (64 dp) in its own semantics node;
  (8) small shared helpers: `storyReviewRoute`, `makerProblemOf`, `openWritingAiSettings`. No new port to wire in
  `appOverrides()` (the one-tap provider is built from wired ones). Tests: use case with a fake chain on real stores
  (9), screen and chooser at the four sizes (en/de alternating, 19), home order and doors, Stories tab play button;
  `flutter test test/features/stories test/features/ai_access test/app` 1,119 passed.
- T4c done (f8fa3ab): `scanUnknownsOf` (`ai_scan/domain/scan_unknowns.dart`: the answer's, the picture's and each
  figure's extras and unknown tag categories) and the note on a picture's AI results (`aiResultsUnknowns`, a dialog
  with the list); the integration `ai_scan_test` checks it with an extra field. Boundary fix 54a50b8 (the model entry).
- T5 done (4e4e24a): C9 measured (`stage_set_usage_size_test.dart`, 300 stage sets × 3 screens × 6 figures, 300
  stories, host debug JIT, medians): stage set 0.15 ms, screen 0.21 ms, figure 18.6 ms, plate 17.7 ms, `allUses`
  25.7 ms; all under 100 ms, so no `stage_set_uses` index (Decision 9); numbers in `stories.md`, TASKS line kept.
  Deviation: `flutter test` has no release mode, so only debug numbers.
- T6 done (0fcf70f, 74b5fba): `test/eval/one_tap_eval.dart` + dry run + live test (skipped without a key). Live, the
  app's defaults (`meta/muse-ember-1.1`, vision minimal, story low), German, six real photos, with a prompt naming one
  figure: 6/6 stories, the name in the scan and the cast 6/6, actors whole 16/18 (host fallback path), 0.0101 USD;
  without a prompt: 6/6 stories, 16/18, 0.0106 USD. Total 0.0207 USD (cap 0.10). Deviation: the cut runs the fallback
  path (the on-device model doesn't run on the host); results in `ai-scan.md`, "The one-tap chain".
- T7 docs done (76508e6): ADR-0017 amendment, ADR-0016 note, architecture §6 runtime view + glossary + `writing` size,
  `drawings.md`, `stories.md` (Create a story, one tap, play button, C9), `ai_access.md`, FIRST_DRAFT.md (the home),
  TASKS.md (batch line ticked, C9 numbers), log; OKF validator conformant.
- T4 integration (`integration_test/one_tap_story_test.dart`, en/de walk, stop, failed scans, crop step, play and
  chooser; `make_story_test` through the chooser; the sample tests scroll to the sample): first run on my own Android
  phone emulator hung in `pumpAndSettle` inside the theater (Flame never settles); fixed by tapping play without
  settling and closing the theater as `make_story_test` does.
  Then 7/7 passed on the phone emulator (`one_tap_story_test`), and `make_story_test` (3), `sample_show_test` and
  `sample_stories_test` passed there too (commit 14a536f). Not run on a tablet emulator or an iOS simulator (no
  native change; CI runs Android phone and tablet).
- Checks before review: `dart format` clean, `flutter analyze` clean, `flutter test` 3,053 passed (12 skipped),
  `check_boundaries` 0 violations (fixed one: `scan_unknowns.dart` imported `library`'s internals), `check_spdx`,
  `check_licenses` passed, OKF validator conformant, no drift change (build_runner not needed).
- `/code-review` medium on the branch: 7 findings, fixed in 7a743e0 and 495343d: (1) the one-tap notice said "only
  text" although the pictures go to the scan: now `AiSendNotice.estimated` with the pictures, estimated again when the
  prompt or the language changes; (2) "Try again" after a story that couldn't be stored now stores it again without
  the writer (`OneTapStory.keep`, no cost gate; the card offers it only there, `retryNotSaved`); (3) while "Try again"
  writes, the failure card and its buttons are gone and the writing row runs; (4) "Make the story" can't start two
  runs (busy while the gate is asked); (5) after a skipped crop step the screen goes back to straightening until every
  photo is done; (6) a story that arrives after "Stop" and fails to store gets a second try; (7) the end of a scan
  offers the AI for pictures never sent (not reproducible in the app today, since the step is rebuilt after "More
  photos"; kept as a guard with a regression test). New tests: use case (2), screen (2), scan screen (1); 648 passed
  in the affected folders.
- After the rebase on origin/main 0b42cfb (PRs #150, #152; no conflicts): `flutter test` 3,058 passed (12 skipped),
  `one_tap_story_test` 7/7 on the phone emulator; my emulator stopped and its AVDs deleted.
- Intent: push `feat/one-tap-story` and open the PR (2026-12-21).
- Pushed `feat/one-tap-story` at 2e43a92; PR #153 (https://github.com/AlSherif/kritzel-theater/pull/153); runs: CI
  50695213052, Platform 50695213109, CLA 50695213162 (completed). Not merged: the orchestrator watches CI and merges.
  This notes commit stays local (no notes-only push).
- Done: PR #153 merged into main as 59e6c18 (head 2e43a92, CI green); branch deleted locally and on GitHub, `main`
  pulled; the next plan's branch `feat/screen-hints` carries these notes. Not to be resumed.
