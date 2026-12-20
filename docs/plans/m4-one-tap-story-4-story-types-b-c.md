---
type: Plan
title: "M4 · One-tap story · 4/9 · Stories with things from the library (story types b and c)"
description: "Story type b (the family's picks plus figures and stage sets the AI may add from the library) and type c (a prompt only; the AI builds the story from the library): the maker gets a switch 'Let the AI add things from the library' (remembered on the device), and with nothing picked it uses the library on its own, reached also as 'From an idea' in plan 2's 'Create a story' chooser; a pure local pre-selection in stories/writing/domain scores figures and stage sets by their text metadata against the prompt (names, what, descriptions, tags and the translated labels of the fixed tag words, titles, settings) and fills the request's remaining room; the writer gets them as optional candidates and casts what fits; only text metadata leaves the device, as today. FigureCatalog gains one bulk metadata read. No story format change. Live check within 0.10 USD."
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
# M4 · One-tap story · 4/9 · Stories with things from the library (story types b and c)

Ticket: none. TASKS.md, M4: "Story type b: a + the AI adds library elements chosen by metadata and prompt (local
pre-selection by metadata, only text metadata sent)" and "Story type c: prompt only; the AI builds the story from all
resources by their metadata (same pre-selection)" (both → batch "One-tap story", owner 2026-12-19). Inputs:
FIRST_DRAFT.md, "Owner feedback, part 2", 9 ("a dark story in pencil style with knights" → pencil-drawn knights and
dragons whose metadata note dark colours or a dark mood; the app pre-selects candidates locally and sends only their
text metadata); the [review](../evaluations/architecture-review-story-writing.md), "What the next batches need" ("a
metadata query on `FigureCatalog` and a local pre-selection in `writing/domain`; `ResourceSearch` in `resources` only if
a screen searches across kinds"); plans 1–3; plan 1's "Rules for every plan of this batch". Batch plan 4 of 9. Mode
**detailed**: the writer's input contract, a new read on `drawings`' public port, privacy of what is sent, paid
requests.

## Outcome and scope
- **Outcome:**
  - **Maker:** a switch "Let the AI add things from the library" ("Die KI darf Sachen aus der Bibliothek dazunehmen"),
    shown when something is picked; its last state is remembered on the device (default on). With nothing picked, the
    maker shows "The AI picks from your library" and writes from the library (type c); with an empty library it says
    to scan a picture first. The one-tap flow (plan 2) stays type a (its own picture only).
  - **"Create a story" chooser** (plan 2's `create_story_screen.dart`): a third entry "From an idea" ("Aus einer
    Idee": say or type an idea, the AI picks from your library; key `createFromIdea`) between "From a picture" and
    "Make a story"; it opens the maker with nothing picked (type c) and the prompt field ready; with an empty library
    the entry is shown disabled with the line "Scan a picture first" (the maker's own empty-library message). The
    chooser's hint (plan 3, `createStory`) gets a sentence for it.
  - **Pre-selection** (`stories/writing/domain/library_candidates.dart`, pure): input: the prompt (may be empty), the
    story language, the picks, the library's entries (figures with their facts; stage sets with title, setting,
    description, tags and screens), the labels of the fixed tag words in the story language (passed in as data by the
    provider, from the l10n), a character budget; output: ranked candidate figures and stage sets. Scoring: words of
    the prompt (lower-cased, diacritics folded, a light stem) matched against names, "what", summaries, titles,
    settings, tag words and their labels; a drawing's style and technique words count for its figures ("pencil");
    ties broken by fewer uses and newer first; at most 4 figures per drawing and 3 stage sets, so the choice stays
    varied; plates are never figures; without a prompt: varied by drawing and newer first.
  - **Data:** `FigureCatalog.figureEntries()` (new, one read: every cut-out figure with its `Figure`, `FigureMetadata`
    and its drawing's description text), implemented in `DriftDrawingLibrary`; stage sets from `StageSetLibrary` and
    their stored descriptions.
  - **Request:** `StoryFigure.optional` and `StoryPlace.optional` (candidates); `buildStoryRequest` adds them after the
    picks until `maxStoryInputCharacters`; the LLM input marks them ("from the family's library; use only what fits the
    idea; leave the rest out"); the answer casts and places them like picks; the story's `sources` add the drawings of
    the candidates it used. The brief keeps only the family's picks (no format change).
  - **Cost:** `estimateCostUsd` counts the larger input.
- **Acceptance:** unit tests: a German prompt "eine dunkle Rittergeschichte" ranks a figure named "Ritter" and a figure
  tagged `kind:knight` and `mood:dark` above unrelated ones; the request stays under the gateway's limit with the
  largest test library; a recorded answer casting a candidate maps to a valid script whose cast uses that figure; an
  answer that ignores every candidate is valid too. Widget tests: the switch and the "picks from your library" state at
  the four sizes in both languages; the chooser with its third entry (enabled and with an empty library) at the four
  sizes in both languages. Integration test: with a library of the six real photos' figures (fixtures), home →
  "Create a story" → "From an idea", prompt only → a story (fake gateway) that casts library figures. The live check: candidates used,
  stories valid, the story fits the prompt (read).
- **Non-goals:** no audio items as candidates (recordings have no transcripts or metadata yet, and the script has no
  sound steps; the TASKS line "Audio items with metadata" keeps them); no AI in the pre-selection (no paid ranking
  request); no cross-kind search screen (`ResourceSearch` not needed); no image of a candidate is sent.

## Repository and architecture
- `stories/writing/domain/story_request.dart` (`FigureFacts`, `StoryFigure`, `StoryPlace`, `buildStoryRequest`,
  `maxStoryInputCharacters = 14000`), `writing/data/story_material.dart` (`StoryMaterial.build`, `factsOf`),
  `writing/data/llm/story_llm_format.dart`, `story_llm_instructions.dart`, `story_llm_mapping.dart`,
  `writing/presentation/story_maker_controller.dart`, `story_maker_screen.dart`, `writing/domain/story_session.dart`
  (`MakerInputs`, `canWrite`); `drawings/library/domain/figure_catalog.dart` (`FigureCatalog`), its implementation and
  every fake in tests; `stories/stage_sets` (`StageSetLibrary`, `stage_set_descriptions`); the fixed tag words' labels
  in `drawings/ai_scan/presentation/ai_labels.dart` (presentation, so the provider passes them as data).
- Privacy: the request already carries text facts only (plan script-author, Decision 3); candidates add more of the
  same kind, never an image, never an id the family could be found by (aliases `f12`, `p4`).

```mermaid
flowchart LR
  M["maker (changed): switch, library state"] --> C["LibraryCandidates (new, writing/domain, pure)"]
  FC["FigureCatalog.figureEntries (new, drawings)"] --> C
  SL["StageSetLibrary + descriptions (stories)"] --> C
  C --> B["buildStoryRequest (changed): picks, then optional candidates within the budget"]
  B --> A["ScriptAuthor (changed input marks)"]
  A -->|"text only"| G["ai_access gateway"]
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Where the type is chosen | A switch in the maker (type b) and "nothing picked" (type c); remembered on the device, not in the story | No story format change in this batch; open decision 1 (the batch "Lighting & looks" could add the flag to the brief with v4) | rule, owner (open) |
| 2. Local pre-selection, AI chooses | Pure scoring in `writing/domain` over text metadata; the AI decides which candidates to use | The owner's rule: "The app pre-selects candidates locally by metadata and sends only their text metadata (no images), the AI chooses" | owner |
| 3. Language bridge | The scoring also matches the fixed tag words' labels in the story language (passed in as data), so a German prompt finds English tag ids | Tags are stored in English (ADR-0017); names and descriptions are in the scan's language | ADR-0017 |
| 4. Budget | Picks first; candidates fill the rest of `maxStoryInputCharacters`, at most 24 figures and 3 stage sets (each with its screens); a candidate is added whole or not at all | The gateway's 20,000-character limit; nothing cut | rule |
| 5. One bulk read | `FigureCatalog.figureEntries()` instead of one read per figure; an additive change to the port (every implementation and fake updated) | The review's "metadata query on `FigureCatalog`"; the library may hold hundreds of figures | review |
| 6. Optional in the LLM input | Each candidate carries `"optional": true` in the writer's input; the instructions say to use only what fits and to keep the family's picks central; the mapping treats a cast candidate like a pick | The writer's LLM format is the writer's (not persisted); a separate request to choose first would cost a second send | isaqb |
| 7. Live check | `test/eval/story_eval.dart` gains types b and c: 4 prompts (one German, one English, one style-led like "pencil knights", one without a prompt) × types b and c × the `story` slot's two eval models; counts: candidates offered and used, valid after repair, input size, cost; one tightening of the instruction within the cap if candidates are ignored or overused; at most **0.10 USD** | Proves the input on real metadata (the six photos' figures as the library) | owner |
| 8. Docs | ADR-0018 amendment ("writing: library candidates, text only, pre-selected on the device"), `stories.md` ("Writing (part)"), `drawings.md` (`figureEntries`), glossary ("story type b", "story type c", "candidate"), `TASKS.md` (both lines ticked; the audio part stays on "Audio items with metadata"), `docs/log.md` | Decisions in ADRs | rule |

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

### T3 — Maker
- Paths: `writing/domain/story_session.dart` (`canWrite` with nothing picked), `writing/presentation/
  story_maker_controller.dart`, `story_maker_screen.dart` (opened in the type c state), the switch's device setting,
  `create_story_screen.dart` (the "From an idea" entry), the chooser hint's text (plan 3), l10n, widget tests (four
  sizes, both languages), `integration_test/make_story_test.dart` (a prompt-only case).
- Check: `flutter test test/features/stories/writing`; the integration file on an Android emulator or in CI.

### T4 — Live check (paid)
- Decision 7; results in `docs/evaluations/story-generation.md` (section "Story types b and c").
- Check: the dry-run test in CI; live within 0.10 USD. Stop if: the key's usage would pass the cap.

### T5 — Docs and delivery
- Decision 8. Batch pipeline: branch `feat/story-types-b-c`, `/code-review` medium, PR, CI green, merge, next branch
  `feat/versions-and-translation`.

## Verification
All gates of `CLAUDE.md` "Build & test"; the unit tests above; widget tests; the integration suite on Android in CI; the
live check's counts. Owner acceptance (pending, a few cents on the owner's key): a prompt-only story and a story from one
picked figure with the switch on, on the phone and the tablet.

## Authority
Repository edits as listed (`stories/writing`, `drawings`' `FigureCatalog` and its implementation, every fake, l10n,
tests, `test/eval/**`, docs). Agreed extension: paid OpenRouter requests, text only, within **0.10 USD** on the owner's
key. No new dependency, no format change. VCS writes as the batch pipeline describes. Blocking questions: none.

## Open decisions (owner)
Owner answers (2026-12-20): question 5 (the home, plan 2): "b) should let you choose from the possible options of
creating a story.", so type c gets its own entry "From an idea" in plan 2's "Create a story" chooser. Question 8 below
is still open (the owner asked "What was b) and c), and a)?"); the plan keeps its default until it is answered.

1. **Where "may add from the library" is kept.** Default: a device setting of the maker (the last choice), not in the
   story; a draft reopened for "Write again" uses the current setting. Alternative: stored in the story's brief, which
   needs a story format change; then the batch "Lighting & looks" adds it with format v4 (its plan 3).

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 6 (writer-looks) adds the looks vocabulary and each figure's light and glow words to the same request: the
vocabulary is counted before the candidates, so Decision 4's room for candidates shrinks by its size (the request-size
test with the largest library must still pass); candidates carry their light and glow words like picks. Its plan 3
(script-format-v4) may carry the brief's library flag (open decision 1).

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the pre-selection is
pure domain code in `writing` (the owner of the request), `drawings` gains one read on its existing port, no
`ResourceSearch` in `resources` (no screen searches across kinds yet), privacy unchanged in kind. Revised the same day after the owner's
answers (still revision 1, not yet approved): the "From an idea" entry in the "Create a story" chooser. Awaiting the
owner's approval with the batch.
