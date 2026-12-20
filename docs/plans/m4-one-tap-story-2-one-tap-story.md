---
type: Plan
title: "M4 · One-tap story · 2/9 · A story from a picture in one tap"
description: "The one-tap story (review D1, the owner's 'fully automated story from image flow, with an optional prompt'): a home button 'Story from a picture' opens one screen with an optional prompt (typed or said) that may name figures and roles; after a photo is taken or picked (the crop step only when the paper isn't found) one consent and cost question covers every send, then the flow runs on its own: AI scan with the prompt as a hint, the cut assist with the on-device model, a stage set, the writer; at the end the story's review opens. drawings exports the chain 'find the figures in a photo' as a port (scanning composes plan 1's steps, a progress stream, cancellable, every failure falling back); stories/writing gets its own one-tap session, use case and controller (D9). The manual path gets the same one flow: 'Find figures' after a scan, and a picture without figures in 'stage set from an image', run the AI scan first when an AI account is connected. ensureAiSend covers two slots. C9 measured. Live check within 0.10 USD."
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
# M4 · One-tap story · 2/9 · A story from a picture in one tap

Ticket: none. TASKS.md, M4, "Batch "One-tap story", first" (the flow, the `drawings` chain, the orchestrator, C9).
Inputs: the owner, 2026-12-19: "later(not too late) we want to have a fully automated story from image flow, with an
optional prompt - the prompt might describe roles and names of figures too."; 2026-12-20: "I just tried creating a
stage set and i am missing our updated flow for optimal cut outs: fone finds figures, ai scan marks boxes, phone
repairs and uses local model to perfect things? i still have separate steps and the cut out from just the ai analysis
step is not that great on a new picture i added."; the [review](../evaluations/architecture-review-story-writing.md)
(D1, C9); ADR-0002's amendment; plan 1 ([chain-use-cases](m4-one-tap-story-1-chain-use-cases.md)) and its section
"Rules for every plan of this batch", which apply here. Batch plan 2 of 9. Mode **detailed**: a cross-module flow, a
new exported port, a change to the scan request, paid requests.

## Outcome and scope
- **Outcome:**
  - **Home:** a third big button "Story from a picture" ("Geschichte aus einem Bild", key `oneTapStory`) between "Play
    sample show" and "Scan a drawing".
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
- **Acceptance:** the integration test walks home → "Story from a picture" → prompt "Die Katze heißt Mimi" → pick a real
  test photo → (fake gateway: the recorded scan answer and a recorded story) → the review shows a story whose cast
  names "Mimi" → play the draft → the Stories, Figures and Stage sets tabs list the new story, figures and stage set;
  "Stop" while writing keeps the figures and the stage set and stores a story that still arrives as a draft; a photo
  without found paper shows the crop step; a failed AI scan still cuts locally and writes the story from the local
  figures; phone and tablet, German and English. The live check on the six real photos: every photo yields a story;
  `checkWholeFigure` passes for the actors as in the cut-out fix; a prompt naming a figure gives that name in at least 5
  of 6 runs.
- **Non-goals:** no figure review before writing (the owner wants one tap; corrections afterwards), no parts or mouths in
  the flow (plan 6 decides), no library candidates (plan 4), no change to the maker's own screen, no new AI slot.

## Repository and architecture
- After plan 1: the step use cases (`StraightenPhoto`, `AnalyzeDrawing`, `FigureProposals`) and `StageSetFromPictures`;
  `writing/domain/story_session.dart` (`MakerInputs`, `briefOf`, `draftOf`), `writing/data/story_material.dart`
  (`StoryMaterial.build`: a data class; the use case takes it through a small domain port `StoryRequestSource`
  implemented by it), `writing/domain/script_author.dart`, `stories/library` (`StoryLibrary`), `StoryReviewScreen`
  and `openStoryInReview`; `scanning/presentation/scan_screen.dart` (end of a round: analyze, then "Find figures"),
  `corner_editor.dart`; `ai_scan/data/ai/scan_request.dart`, `drawing_analyzer.dart` (`AnalysisInput`);
  `ai_access/presentation/ensure_ai_consent.dart`; `lib/app/app.dart` (home).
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
| 2. Several pictures | 1 to 6 pictures (the stage set limit), each one screen of one stage set, as "Make a stage set from these" does | The same rules as the existing drafts flow; open decision 1 | rule, owner (open) |
| 3. Plate rule | Taken out of a picture: the figures whose default role isn't `fixed` (`draftHintOf`), the rest stays painted; title and setting from the scan (`draftTitleAndSetting`) | The AI scan's draft rule, already accepted by the owner (plan stage-set-drafts) | ADR-0017 |
| 4. The prompt as the scan's hint | The family's prompt is sent with the picture as a text part; the scan uses names and roles it clearly gives for drawn figures; not stored in the scan record | The owner: "the prompt might describe roles and names of figures too"; text already allowed with an image under consent (the parts request sends name and "what") | owner, ADR-0017 |
| 5. The gate before the figures exist | `ensureAiSend` with `alsoSlots: {story}` and the sum of the scans' estimates and `ScriptAuthor.maxCostUsd(language)` (three sends at `maxStoryInputCharacters`); the writer's actual send is not asked again | Review B7's rule (one tap's estimate covers every send); the figures don't exist when the family taps | review B7 |
| 6. Failures fall back | AI scan fails → the chain cuts locally (presort only, as without the AI) and the run goes on; no paper found → crop step; model fails or times out → the repair fallback (ADR-0025); no figure at all → the stage set has the picture as its plate and the writer casts nothing (a narrator story) or the flow stops with "No figures found; check the picture" (executor's choice, documented); writer fails → the figures and stage set stay, the review isn't opened, the message offers "Try again" (writes again) and "Open the stage set" | "falls back on every failure as the screens do today" (D1) | review D1 |
| 7. Stop | "Stop" ends after the running step; a paid scan answer is stored, a story that still arrives is stored as a draft (the maker's rule: never drop AI output); figures and the stage set made so far stay | owner's rule | owner |
| 8. The manual path's one flow | "Find figures" at the end of a scan and in "stage set from an image" runs the AI scan first when an AI account is connected and the switch "with the AI" is on (default on), then the review cuts with the boxes and the model; the switch remembers the family's last choice (device setting in `drawings`) | The owner's "i still have separate steps"; one flow for both paths; open decision 2 | owner (open) |
| 9. C9 measured | A test with a generated `stories.sqlite` of 300 stage sets × 3 screens × 6 figures and 300 stories measures `stageSetUsage` per question on the host (debug and `--release`-like `flutter test` numbers both noted); if one question takes more than 100 ms, the `stage_set_uses` index is built (written with the stage set like `story_uses`, `stories.sqlite` schema 5, additive, backfilled in the migration); otherwise the numbers go to `stories.md` and the TASKS line stays "before the beta" | The review: "the one-tap flow makes a stage set per picture, so measure it there"; the owner: "measure with a large test library first" | review C9, owner |
| 10. Placement | The chain in `drawings/scanning/domain` (it composes `ai_scan` and `review`), exported as a port; the orchestrator in `stories/writing/domain` with its own session and controller (D9); no new module arrow | ADR-0002 amendment's example; D9 | ADR-0002 |
| 11. Live check | `test/eval/one_tap_eval.dart` (skipped without a key, never in CI, with a dry-run test): the six real photos through the chain with the app's adapters (the model's recorded host masks or the real model on the host, as the cut-out eval does) and the writer, once without and once with a prompt naming one figure; counts: findings, whole figures, names taken from the prompt, valid stories, cost per run; at most **0.10 USD** | Proves the chain on real drawings | owner |
| 12. Docs | ADR-0017 amendment (the chain, the hint), ADR-0016 note (two slots in one gate), architecture §6 runtime view "One-tap story" (the diagram above without markings), `drawings.md`, `stories.md` ("Writing (part)"), `ai_access.md`, glossary ("one-tap story"), `TASKS.md`, `docs/log.md` | Diagram of how it works after the change goes to the docs | isaqb |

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
  `lib/features/ai_access/presentation/ensure_ai_consent.dart` (`alsoSlots`), `lib/app/app.dart` (home button),
  l10n; unit tests of the session and use case (fakes of `FindFigures`, `StageSetFromPictures`, `ScriptAuthor`,
  `StoryLibrary`), widget tests at the four sizes in both languages.
- Check: `flutter test test/features/stories/writing test/features/ai_access test/app`.

### T4 — Integration test
- Paths: `integration_test/one_tap_story_test.dart` (new; the acceptance walk with a real test photo from
  `integration_test/fixtures/real_photos.dart`, the recorded answer from `real_scan_answers.dart`, a recorded story;
  phone and tablet, German and English; stop while writing; a photo without paper; a failed scan).
- Check: the file on an Android phone and tablet emulator locally; CI runs it.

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
integration tests, `test/eval/**`, docs, `TASKS.md`); a `stories.sqlite` schema 5 only under Decision 9. Agreed
extension: paid OpenRouter requests with the six real test photos (the straightened paper area only, `data_collection:
deny`; the owner allowed these photos, 2026-12-19) and text, within **0.10 USD** on the owner's key. No new dependency.
VCS writes as the batch pipeline describes. Blocking questions: none (open decisions below have defaults).

## Open decisions (owner)
1. **Several pictures in one tap.** Default: 1 to 6, one screen each (cost grows per picture; the notice shows the sum).
   Alternative: one picture only (simpler, cheaper; several pictures stay with "Make a stage set from these").
2. **The manual "Find figures" uses the AI by default** when an account is connected (switch "with the AI", on). Default
   as stated. Alternative: off by default (the family opts in each time, as today's separate button).
3. **The home button.** Default: a third big button "Story from a picture". Alternative: no home button; the flow opens
   from the Stories tab's "Make a story" as a first choice "From a new picture".

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 2 (glow-tags) changes the scan request this plan extends with the hint: it adds its light and glow words and
the sky-body sentence next to the hint text. Sky bodies cut as `fixed` figures stay painted on the one-tap plate
(Decision 3); its plan 5 (lights-and-toolkit) takes light figures out of the flat images, so the one-tap stage sets get
them as layers there.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the chain is a port of
`drawings` composed in `scanning` (no new part arrow), the orchestrator lives in `writing` with its own session (D9),
the gate's summed estimate uses a writer bound because the figures don't exist yet, `StoryMaterial` is reached through
a domain port so the use case stays pure. Awaiting the owner's approval with the batch.
