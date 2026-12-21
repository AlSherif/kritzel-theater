---
type: Plan
title: "M4 · One-tap story · 4/8 · More from the library: one idea in one tap, the library switch and the trip from the builder"
description: "The owner's three ways to create a story, completed: 'One idea, one tap' (type c: an idea only, said or typed; the AI builds the story from the library with no maker steps, reusing plan 2's one-tap screen, session, use case and progress view) joins plan 2's 'Create a story' chooser; a switch 'The AI may add more from the library' (type b) on the first two ways ('One picture, one tap' and 'Build from your library'), never a setting, its last state remembered on the device per way; 'Build from your library' lets the family leave the builder for the library (the existing tabs, the scan in the Images tab, the stage set screens), make or pick more and come back to the same builder with its picks kept and the new things pickable. A pure local pre-selection in stories/writing/domain scores figures and stage sets by their text metadata against the prompt and fills the request's remaining room as optional candidates; only text metadata leaves the device, as today. FigureCatalog gains one bulk metadata read. No story format change; the stories it makes carry the marks made-from-idea and, with the switch on, with-library-things (plan 1's open marks, format v4; plan 2's constants). Live check within 0.10 USD."
tags: [plan, stories, writing, drawings, ai, library, story-types, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: story-types-b-c
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 4/8 · More from the library: one idea in one tap, the library switch and the trip from the builder

Ticket: none. TASKS.md, M4: "Story type b: a + the AI adds library elements chosen by metadata and prompt (local
pre-selection by metadata, only text metadata sent)" and "Story type c: prompt only; the AI builds the story from all
resources by their metadata (same pre-selection)" (both → batch "One-tap story", owner 2026-12-19). Inputs:
FIRST_DRAFT.md, "Owner feedback, part 2", 9 ("a dark story in pencil style with knights" → pencil-drawn knights and
dragons whose metadata note dark colours or a dark mood; the app pre-selects candidates locally and sends only their
text metadata); the owner's answer to question 8 (2026-12-20, quoted under "Owner answers"); the
[review](../evaluations/architecture-review-story-writing.md), "What the next batches need" ("a metadata query on
`FigureCatalog` and a local pre-selection in `writing/domain`; `ResourceSearch` in `resources` only if a screen
searches across kinds"); plans 1–3 (plan 2's chooser, one-tap screen, session and use case); plan 1's "Rules for every
plan of this batch". Batch plan 4 of 8. Mode **detailed**: the writer's input contract, a new read on `drawings`'
public port, a second one-tap way, a navigation round trip across the library, privacy of what is sent, paid requests.

## Outcome and scope
- **Outcome:**
  - **The chooser's third way** (plan 2's `create_story_screen.dart`): "One idea, one tap" ("Eine Idee, ein
    Fingertipp"; "Say or type an idea; the AI picks from your library." / "Idee sagen oder tippen, die KI sucht aus
    deiner Bibliothek aus."; key `createFromIdea`), after "One picture, one tap" and before "Build from your library"
    (the two one-tap ways together). With no cut-out figure in the library it is shown disabled with the line "Scan a
    picture first" / "Erst ein Bild scannen" (Decision 9). The device memory of plan 2 includes it. The chooser's hint
    (plan 3, `createStory`) gets a sentence for it, and "Build from your library"'s line becomes "Pick stage sets and
    figures, or scan new ones on the way." / "Bühnenbilder und Figuren aussuchen oder unterwegs neue scannen."
  - **One idea, one tap** (type c): plan 2's one-tap screen in its idea form: the idea field (typed or said with
    `DictationButton`, the maker's limits), the story language, "Make the story" ("Geschichte machen"); an empty idea
    takes a random idea from the writer's list (`storySeeds`, as "Surprise me" does), so a child can start without
    typing. Then one `ensureAiSend` (the `story` slot; the estimate is exact here, the candidates being known before the
    send), the same progress view (rows "choosing from your library", "writing the story"), "Stop" as in plan 2, and
    the story's review at the end. Orchestration: plan 2's `one_tap_story_use_case.dart` takes a source
    (`OneTapSource.pictures(…)` from plan 2, `OneTapSource.idea(prompt)` new): for an idea, `LibraryCandidates` →
    the request with every candidate optional → `ScriptAuthor.write` → `draftOf` → stored as a draft; the session's
    `StoryMaking` gains `idea` (Decision 1).
  - **The library switch** (type b): "The AI may add more from the library" / "Die KI darf mehr aus der Bibliothek
    dazunehmen" on the one-tap screen of "One picture, one tap" (before the photo) and in the builder (the maker), not
    in any settings page; each way remembers its last state on the device in plan 2's `create_story_choices.dart`
    (default on). On: the request gets the candidates after the way's own figures and stage sets (the picture's for a
    one-tap, the picks for the builder). `StoryMaking` carries `withLibrary`.
  - **Marks** (plan 1's open marks, plan 2's constants; Decision 1): a story from "One idea, one tap" is stored with `made-from-idea`
    (`StoryMarks.madeFromIdea`); a story written with the switch on, by either way, also gets `with-library-things`
    (`StoryMarks.withLibraryThings`); both set in `draftOf` from the session's `StoryMaking`.
  - **The trip from the builder** (Decision 10): the builder gets "Get more from the library" / "Mehr aus der
    Bibliothek holen" (next to "Add stage set" and "Add figures", and in both choosers' empty state). It opens the
    existing library (`LibraryHomeScreen`, through a door the shell gives the builder, as the writer's doors are wired
    today) in its trip form: a bar on top "Back to my story" / "Zurück zu meiner Geschichte" and, in the Figures and
    Stage sets tabs, "Add to my story" / "Zu meiner Geschichte" where the tabs show "Make a story" (that door would start
    a second builder); everything else as usual, including the Images tab's scan with its review, "Find figures",
    "Stage set from an image" and the stage set editor. "Add to my story" collects the item and stays in the library;
    "Back to my story" (and the system back on the library's first page) returns to the same builder, which adds the
    collected items to its picks and keeps everything it had (picks, prompt, ideas, tone, own lines, language). The
    builder stays underneath on the navigation stack, so its session lives through the trip; on return it re-reads the
    library, and its choosers list what was made during the trip first, marked "New" / "Neu".
  - **Pre-selection** (`stories/writing/domain/library_candidates.dart`, pure): input: the prompt (may be empty), the
    story language, the way's own figures and stage sets, the library's entries (figures with their facts; stage sets
    with title, setting, description, tags and screens), the labels of the fixed tag words in the story language
    (passed in as data by the provider, from the l10n), a character budget; output: ranked candidate figures and stage
    sets. Scoring: words of the prompt (lower-cased, diacritics folded, a light stem) matched against names, "what",
    summaries, titles, settings, tag words and their labels; a drawing's style and technique words count for its
    figures ("pencil"); ties broken by fewer uses and newer first; at most 4 figures per drawing and 3 stage sets, so
    the choice stays varied; plates are never figures; without a prompt: varied by drawing and newer first.
  - **Data:** `FigureCatalog.figureEntries()` (new, one read: every cut-out figure with its `Figure`, `FigureMetadata`
    and its drawing's description text), implemented in `DriftDrawingLibrary`; stage sets from `StageSetLibrary` and
    their stored descriptions.
  - **Request:** `StoryFigure.optional` and `StoryPlace.optional` (candidates); `buildStoryRequest` adds them after the
    picks until `maxStoryInputCharacters`; the LLM input marks them ("from the family's library; use only what fits the
    idea; leave the rest out"); the answer casts and places them like picks; the story's `sources` add the drawings of
    the candidates it used. The brief keeps only the family's picks (no format change).
  - **Cost:** `estimateCostUsd` counts the larger input; plan 2's one-tap bound (`ScriptAuthor.maxCostUsd`) already
    assumes the largest request, so the picture's gate needs no change.
- **Acceptance:** unit tests: a German prompt "eine dunkle Rittergeschichte" ranks a figure named "Ritter" and a figure
  tagged `kind:knight` and `mood:dark` above unrelated ones; the request stays under the gateway's limit with the
  largest test library; a recorded answer casting a candidate maps to a valid script whose cast uses that figure; an
  answer that ignores every candidate is valid too; the one-tap use case with an idea source (fakes: candidates, writer,
  library; stop; a failed write); the device memory per way. Widget tests at the four sizes in both languages: the
  chooser with three ways (enabled, and the idea way disabled with an empty library; the last choice marked), the idea
  form of the one-tap screen, the switch on the one-tap screen and in the builder, the builder's "Get more from the
  library", the library's trip form (the bar, "Add to my story"). Integration tests (Android phone and tablet in CI,
  German and English):
  - `integration_test/one_tap_idea_test.dart` (new): with a library of the six real photos' figures (fixtures), home →
    "Create a story" → "One idea, one tap" → "eine dunkle Rittergeschichte" → a story (fake gateway) that casts library
    figures → the review; an empty idea; the disabled way with an empty library.
  - `integration_test/story_trip_test.dart` (new): home → "Create a story" → "Build from your library" → pick a stage
    set, type a prompt, choose a tone → "Get more from the library" → the Images tab → scan a real test photo (the
    scan test's fixtures) → "Find figures" without the AI → save → "Stage set from an image" → save → in the Figures
    tab "Add to my story" on a new figure → "Back to my story": the earlier pick, prompt and tone are kept, the new
    figure is picked, and the new stage set is in the chooser marked "New"; write (fake gateway) → the review.
  - `integration_test/make_story_test.dart` gets a case with the switch on (candidates in the recorded request).
  The live check: candidates used, stories valid, the story fits the prompt (read).
- **Non-goals:** no audio items as candidates (recordings have no transcripts or metadata yet, and the script has no
  sound steps; the TASKS line "Audio items with metadata" keeps them); no AI in the pre-selection (no paid ranking
  request); no cross-kind search screen (`ResourceSearch` not needed); no image of a candidate is sent; no setting for
  the ways or the switch in the settings hub; the builder's session doesn't survive an app restart (it doesn't today;
  a draft exists only after writing).

## Repository and architecture
- `stories/writing/domain/story_request.dart` (`FigureFacts`, `StoryFigure`, `StoryPlace`, `buildStoryRequest`,
  `maxStoryInputCharacters = 14000`), `writing/data/story_material.dart` (`StoryMaterial.build`, `factsOf`),
  `writing/data/llm/story_llm_format.dart`, `story_llm_instructions.dart`, `story_llm_mapping.dart`,
  `writing/presentation/story_maker_controller.dart`, `story_maker_screen.dart` (the builder: today `_StageSetChooser`
  and `_FigureChooser` sheets re-read the library each time they open), `story_doors.dart` (`openStoryMaker`),
  `writing/domain/story_session.dart` (`MakerInputs`, `canWrite`: today it needs no pick); after plan 2:
  `one_tap_session.dart`, `one_tap_story_use_case.dart`, `one_tap_controller.dart`, `one_tap_screen.dart`,
  `create_story_screen.dart`, `create_story_choices.dart`, `story_making.dart`; `lib/app/library_home_screen.dart`
  (the tabs' doors: `_makeStory`, `_makeStoryOn`, `_makeStoryWith`), `drawings/library_tabs/presentation/images_tab.dart`
  (the scan entry, line 390 at the baseline), `figures_tab.dart`, `stories/stage_sets/presentation/` (the Stage sets
  tab); `drawings/library/domain/figure_catalog.dart` (`FigureCatalog`), its implementation and every fake in tests;
  `stories/stage_sets` (`StageSetLibrary`, `stage_set_descriptions`); the fixed tag words' labels in
  `drawings/ai_scan/presentation/ai_labels.dart` (presentation, so the provider passes them as data).
- The trip adds no module arrow: the builder (`writing`) gets a door type it defines (`VisitLibrary`, returning the
  collected stage set and figure ids), the shell implements it with the library screen, the tabs get their existing
  "Make a story" doors replaced by "Add to my story" doors in the trip form (the tabs already take their doors from the
  shell).
- Privacy: the request already carries text facts only (plan script-author, Decision 3); candidates add more of the
  same kind, never an image, never an id the family could be found by (aliases `f12`, `p4`).

```mermaid
flowchart LR
  CH["Create a story chooser (changed): + One idea, one tap"] --> OT["one-tap screen and use case (changed, plan 2): idea source"]
  CH --> M["builder (changed): library switch, Get more from the library"]
  M -- "VisitLibrary door (new, wired in lib/app)" --> L["library in its trip form (changed): Back to my story, Add to my story"]
  L -- "collected ids" --> M
  OT --> C["LibraryCandidates (new, writing/domain, pure)"]
  M --> C
  FC["FigureCatalog.figureEntries (new, drawings)"] --> C
  SL["StageSetLibrary + descriptions (stories)"] --> C
  C --> B["buildStoryRequest (changed): own things, then optional candidates within the budget"]
  B --> A["ScriptAuthor (changed input marks)"]
  A -->|"text only"| G["ai_access gateway"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. The way and the switch are choices, not settings | The way is chosen in the chooser, the switch on the way's screen; the device remembers the last way and the switch per way (plan 2's store) as the next default; nothing in the settings hub; the session's `StoryMaking` (way, `withLibrary`) sets the story's marks `made-from-idea` and `with-library-things` (plan 1's open marks, plan 2's Decision 14) | The owner: "a, b, and c should not be in settings at all, they are just choices you make during story creation", "the device can remember the last choice on creation and the stories themselves know via tag/mark"; plan 1 makes marks open (ADR-0026) | owner |
| 2. Local pre-selection, AI chooses | Pure scoring in `writing/domain` over text metadata; the AI decides which candidates to use | The owner's rule: "The app pre-selects candidates locally by metadata and sends only their text metadata (no images), the AI chooses" | owner |
| 3. Language bridge | The scoring also matches the fixed tag words' labels in the story language (passed in as data), so a German prompt finds English tag ids | Tags are stored in English (ADR-0017); names and descriptions are in the scan's language | ADR-0017 |
| 4. Budget | The way's own things first; candidates fill the rest of `maxStoryInputCharacters`, at most 24 figures and 3 stage sets (each with its screens); a candidate is added whole or not at all | The gateway's 20,000-character limit; nothing cut | rule |
| 5. One bulk read | `FigureCatalog.figureEntries()` instead of one read per figure; an additive change to the port (every implementation and fake updated) | The review's "metadata query on `FigureCatalog`"; the library may hold hundreds of figures | review |
| 6. Optional in the LLM input | Each candidate carries `"optional": true` in the writer's input; the instructions say to use only what fits and to keep the family's own things central; the mapping treats a cast candidate like a pick | The writer's LLM format is the writer's (not persisted); a separate request to choose first would cost a second send | isaqb |
| 7. Live check | `test/eval/story_eval.dart` gains types b and c: 4 prompts (one German, one English, one style-led like "pencil knights", one without a prompt) × types b and c × the `story` slot's two eval models, type c through the one-tap use case with fakes for everything but the writer; counts: candidates offered and used, valid after repair, input size, cost; one tightening of the instruction within the cap if candidates are ignored or overused; at most **0.10 USD** | Proves the input on real metadata (the six photos' figures as the library) | owner |
| 8. Docs | ADR-0018 amendment ("writing: library candidates, text only, pre-selected on the device"; the one-tap sources), `stories.md` ("Writing (part)": the three ways, the trip), `drawings.md` (`figureEntries`), architecture §6 runtime view "Build with a trip into the library", glossary ("story type b", "story type c", "candidate", "one idea, one tap"), `FIRST_DRAFT.md` (the owner's answer to question 8, with the date), `TASKS.md` (both lines ticked; the audio part stays on "Audio items with metadata"), `docs/log.md` | Decisions in ADRs | rule |
| 9. One idea, one tap needs figures | Disabled with "Scan a picture first" while the library has no cut-out figure; stage sets are optional (a story without one plays on paper) | Without figures it could only make a narrator story, which isn't what the way promises; disabled with a reason is clearer for a child than an error after the tap | owner's question, settled here |
| 10. The trip goes into the builder's plan | The trip and the switch are builder changes, and this plan changes the builder anyway; plan 2 leaves the maker's screen untouched (its non-goal) and is already large; the trip reuses the library, scan and stage set screens with a trip form of the library (CLAUDE.md "Reuse screens and flows"), no second picker | The owner: "The second option "build from stage set/resources" should allow to go into resources and add different resources and even scan a new image and build new figures and stagesets and still return to continue preparing for the story." | owner, rule |
| 11. Session through the trip | The builder stays on the navigation stack below the library, so its controller and inputs live on; on return it merges the collected ids, re-reads the library and marks what is new; nothing is stored | The simplest way that keeps everything; storing a half-made builder would be a new persisted thing for no gain | isaqb |

## Tasks
### T1 — The bulk read
- Paths: `lib/features/drawings/library/domain/figure_catalog.dart` (`figureEntries`, a `FigureEntry` value),
  `library/data/drift_drawing_library.dart` (or its accessor), `drawings.dart` (export), every `FigureCatalog` fake in
  `test/` and `integration_test/`, tests.
- Check: `flutter test test/features/drawings/library`.

### T2 — Pre-selection and request
- Paths: `lib/features/stories/writing/domain/library_candidates.dart` (new), `story_request.dart`,
  `writing/data/story_material.dart`, `writing/data/llm/**`, `writing/presentation/writing_providers.dart` (labels as
  data), unit tests (scoring, the language bridge, varied choice, budget, the mapping of a cast candidate, sources),
  recorded answers under `test/fixtures/`.
- Check: `flutter test test/features/stories/writing`.

### T3 — One idea, one tap, and the switch
- Paths: `writing/domain/one_tap_session.dart`, `one_tap_story_use_case.dart` (the idea source), `story_making.dart`,
  `writing/presentation/one_tap_controller.dart`, `one_tap_screen.dart` (the idea form, the switch),
  `create_story_screen.dart` (the third way, disabled state), `writing/data/create_story_choices.dart` (the switch per
  way), the builder's switch (`story_maker_controller.dart`, `story_maker_screen.dart`), the chooser hint's text (plan
  3), l10n, unit and widget tests (four sizes, both languages), `integration_test/one_tap_idea_test.dart` (new),
  `make_story_test.dart` (the switch).
- Check: `flutter test test/features/stories/writing`; the integration files on an Android emulator or in CI.

### T4 — The trip from the builder
- Paths: `writing/presentation/story_maker_screen.dart` ("Get more from the library", the merge on return, "New" in the
  choosers), `story_doors.dart` (the `VisitLibrary` door type), `writing.dart`/`stories.dart` exports,
  `lib/app/library_home_screen.dart` (the trip form: the bar, the "Add to my story" doors), the Figures and Stage sets
  tabs' door parameters, `lib/app` wiring, l10n, widget tests (four sizes, both languages),
  `integration_test/story_trip_test.dart` (new).
- Check: `flutter test test/features/stories test/app`; the integration file on an Android phone and tablet emulator
  locally; CI runs it.
- Stop if: a library screen can't return to the builder without knowing about it (report; the door must stay the only
  link).

### T5 — Live check (paid)
- Decision 7; results in `docs/evaluations/story-generation.md` (section "Story types b and c").
- Check: the dry-run test in CI; live within 0.10 USD. Stop if: the key's usage would pass the cap.

### T6 — Docs and delivery
- Decision 8. Batch pipeline: branch `feat/story-types-b-c`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/versions-and-translation`.

## Verification
All gates of `CLAUDE.md` "Build & test"; the unit tests above; widget tests; the integration suite on Android in CI; the
live check's counts. Owner acceptance (pending, a few cents on the owner's key): "One idea, one tap" with a spoken idea; a
story from one picked figure with the switch on; a trip from the builder that scans a new picture and comes back; on
the phone and the tablet.

## Authority
Repository edits as listed (`stories/writing`, the Stage sets tab's doors, `drawings`' `FigureCatalog` and its
implementation, the Figures tab's doors, every fake, `lib/app`, l10n, tests, integration tests, `test/eval/**`, docs). Agreed extension: paid OpenRouter requests, text only, within **0.10 USD** on the owner's
key. No new dependency, no format change. VCS writes as the batch pipeline describes. Blocking questions: none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): question 5 (the home, plan 2): "b) should let you choose from the possible options of
creating a story."; question 8: "Q8: a, b, and c should not be in settings at all, they are just choices you make
during story creation. i am not sure if the story needs to know how it was created, but i guess it makes sense to add a
tag (or system tag, mark - whatever we already use). but yes, we can have a choice "one-tap from picture", "build from
stage set/resources", "one-tap from idea". "Also use things from the library" could be a switch on the first two. The
second option "build from stage set/resources" should allow to go into resources and add different resources and even
scan a new image and build new figures and stagesets and still return to continue preparing for the story. Your
question: the device can remember the last choice on creation and the stories themselves know via tag/mark."

1. **Where "may add from the library" is kept:** a choice while creating (a switch on the first two ways), the last
   state remembered on the device per way, no setting; the story records it as the mark `with-library-things`
   (Decision 1, plan 2's Decision 14).
2. **Type c** is the one-tap way "One idea, one tap", not a state of the builder.
3. **The trip into the library** from "Build from your library" (Decisions 10 and 11).
4. **Settled here:** an empty library disables "One idea, one tap" (Decision 9); an empty idea takes a random one from
   the writer's list.
5. **Robustness:** On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed" This plan sets its two marks on plan 1's open marks (plan 2's constants); its new readers (the candidates'
   metadata, the device memory) keep and ignore values they don't know (ADR-0026). After the owner's "yes" to keeping
   unknown fields and opening newer versions: the candidates' reader keeps a figure's or stage set's unknown metadata
   fields out of the request (only known text facts are sent) and never drops them from the stores; the create-story
   choices are exempt as a device preference (an unknown stored way means no default and is overwritten by the next
   choice).

Approved by the owner 2026-12-20 with the answers above.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 6 (writer-looks) adds the looks vocabulary and each figure's light and glow words to the same request: the
vocabulary is counted before the candidates, so Decision 4's room for candidates shrinks by its size (the request-size
test with the largest library must still pass); candidates carry their light and glow words like picks. Its plan 3
(script-format-v4) becomes format v5 (plan 1 took v4: open marks, unknown fields and steps, newer versions); the marks are done.

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the pre-selection is
pure domain code in `writing` (the owner of the request), `drawings` gains one read on its existing port, no
`ResourceSearch` in `resources` (no screen searches across kinds yet), privacy unchanged in kind. Revised the same day after the owner's
answers (revision 1, before the approval): the third way in the "Create a story" chooser; then with the answer to
question 8: "One idea, one tap" as a one-tap flow reusing plan 2's screen, session and use case, the switch on the
first two ways remembered per way, the marks it sets (plan 1's open marks), the trip from the builder into the
library and back (a door the builder defines,
the library's trip form; no new arrow), size M → L. Approved by the owner 2026-12-20 with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/story-types-b-c` from `origin/main` 79d7521 (plan 3 merged as PR #154) plus plan 3's
  two notes commits; baseline fe5f95c (since then plans 1–3: the chooser, `OneTapStory`, `StoryMarks`, hints; nothing
  the plan relies on changed against it); worktree clean before the first edit.
- T1 done (e200f67): `FigureCatalog.figureEntries()` (every cut-out with its and its drawing's metadata, two reads);
  `flutter test test/features/drawings/library` passed.
- T2 done (1032a82): `writing/domain/library_candidates.dart` (pure scoring, field weights 5/3/1, stems and compounds,
  4 per drawing, 24 figures, 3 stage sets), the budget in `buildStoryRequest` (candidates whole while within 14000;
  own material over the limit stays TooMuch), optional places and figures in the request, `usedOptional` for the
  sources. Decisions: the language bridge is the fixed tag words only (open tags like `kind:knight` need the German
  `what`/summary a German scan writes; no dictionary); the recorded answers live beside their tests, not in
  `test/fixtures/` (two small maps); review and change rounds count the script's own figures and stage sets as own.
- T3 done (80a7bcf): the idea way (`StoryMaking.idea`, `OneTapSession.idea`, `OneTapStory.runIdea`/`writeIdea`, an empty
  idea takes a random story idea), the chooser's third way (disabled with "Scan a picture first" without figures),
  the switch per way (default on; the maker opened from a library door reads the builder's), marks `made-from-idea`
  and `with-library-things` (`keptBy` drops the latter). Existing tests: the one-tap screen's photo buttons sit lower
  on a phone in landscape (scrolled to); `app_test` gives the chooser an in-memory drawing library.
- T4 done (e9198b9): `VisitLibrary` door (`visitLibraryProvider`, null = no button), the library's trip form
  (`LibraryTripCollector`, bar, "Add to my story" on the Figures pick bar and the stage set sheet, no "Create a story"
  or "Make a story" doors on the trip), the maker's merge and "New" marks; the Figures pick bar's button wraps (it
  overflowed a phone with the longer label). Integration tests still to write (with T3's).
- Tests (f81ad83): unit tests for the switch per way, its mark and the door's wiring; widget tests at four sizes in
  both languages (`story_types_screen_test.dart`, the trip form in `library_home_screen_test.dart`); device tests
  `one_tap_idea_test.dart`, `story_trip_test.dart` (shared `support/library_story.dart`), the switch in
  `make_story_test.dart`. Full `flutter test`: 3158 passed, 12 skipped.
- T5 done (7ab6b2d): `KRITZEL_STORY_LIBRARY=1` in `story_eval_test.dart`, a dry-run test for the eight library
  requests. Live 2026-12-21: 16 stories (4 prompts × b/c × Muse Ember 1.1 and Claude Haiku 5.5 at `low`), all valid
  (2 repaired), input 10,690–13,069 characters, at most 5 of 29–31 figures and 3 of 3 stage sets used, 0.0267 USD; no
  tightening needed. Deviation: type c built like `StoryMaterial` (`libraryCandidates` + `buildStoryRequest`), not
  through `OneTapStory` with fakes (the use case adds only rows and storage, covered by unit tests; the check is about
  the writer's input). Decision 6's `"optional": true` is a heading in the writer's input text ("Optional … from the
  family's library"), as the input is text.
- T6 docs (this commit's predecessor): ADR-0018 amendment, `stories.md`, `drawings.md`, architecture §6 with the
  trip's sequence, glossary, FIRST_DRAFT.md (question 8), TASKS.md (type b and c ticked), `docs/log.md`, the
  evaluation's "Story types b and c". OKF validator: conformant (2 old warnings).
- Gates: format, analyze, full `flutter test` (3158 passed, 12 skipped), `check_boundaries` (0 violations),
  `check_spdx`, `check_licenses.sh`, `fetch_assets.py --check`; no drift change (no build_runner).
- `/code-review` medium: 3 findings, all confirmed and fixed: a change round with the switch on now adds the drawings of
  candidates it casts (560c248, test in `story_maker_controller_test`); the trip's Stories tab has no draft review
  and no "Make a new story from this" (4592497); the one-tap screen starts with the switch on and a late stored value no
  longer overrides the family's toggle (38329e2).
- Device tests on own Android 34 emulator clones (Pixel 7, Pixel Tablet): the first `one_tap_idea_test` run hung in
  `pumpAndSettle` after "Play" (the theater never settles); fixed by tapping play without settling.
- Device tests passed on both own clones (Pixel 7 phone, Pixel Tablet, Android 34): `one_tap_idea_test`,
  `story_trip_test` (after 7e4098c: a story built from picked figures counts the stage set's picture as its source, as
  before this plan; the test asked for the figures' drawings too), `make_story_test`, `one_tap_story_test`. Clones
  stopped and deleted.
- Intent: push `feat/story-types-b-c` and open the PR (title `feat(stories): story types b and c`).
- Pushed `feat/story-types-b-c` at 69f9713; PR #155 (https://github.com/AlSherif/kritzel-theater/pull/155); runs
  CI 50716962062, Platform 50716961992, CLA 50716962153. Waiting for CI; not merged (the orchestrator merges).
- Done: PR #155 merged into main as e5ffbc9 (head 69f9713, CI green); branch deleted locally and on GitHub, `main`
  pulled; the next plan's branch `feat/versions-and-translation` carries these notes. Not to be resumed.
