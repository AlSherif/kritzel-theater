---
type: Plan
title: "M4 · One-tap story · 5/8 · Versions and \"Translate this story\""
description: "The Stories tab groups a story's chain ('based on') into one card with its versions (numbers from the chain, the language of each); 'Translate this story' makes a new story in the other language, based on the original, with a paid text-only request on the story slot behind the cost gate and the consent (title, narration, lines and role names; the recordings stay with the original, the translation's lines are synthesized); the texts are read and written by pure functions in stories/script, and the basic edit operations return Unchanged when nothing changes, decided by value equality of StagePoint, Placement, Backdrop and Fill, so the editor's controller only applies results (review D5). The writer asks for role names in the story language. No format change. Live check within 0.05 USD."
tags: [plan, stories, writing, script, library, editor, ai, translation, versions, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-20T22:00:00Z }
contract_version: 3
plan_id: versions-and-translation
milestone: M4
batch: "One-tap story"
revision: 1
mode: detailed
baseline: fe5f95c
---
# M4 · One-tap story · 5/8 · Versions and "Translate this story"

Ticket: none. TASKS.md, M4: "Batch "One-tap story"" (versions in the library: a story's chain grouped, version numbers
from the chain; with "Translate this story"), "Translate this story with the AI (owner, 2026-12-18)", the batch line's
D5 ("the first plan that touches the editor"), and "Writer (found by sample-stories, 2026-12-20): role names in the story
language". Inputs: FIRST_DRAFT.md, "Batch "Story writing": the owner's answers" (versions as linked copies, "If a story
is deleted, any stories based on it should be rebased …", "Grouping versions in the library comes with the next
batch"; "Translate this story" with versions), "Batch "Story foundations" and languages" (a stored story keeps its
language and plays with that language's voices); the [review](../evaluations/architecture-review-story-writing.md)
("translation as a new story with `basedOn` needs no format bump"; D5); [ADR-0018](../architecture/adr/0018-parts-of-stories.md),
[ADR-0023](../architecture/adr/0023-theater-performs-stories-keep-formats.md); plan 1's "Rules for every plan of this
batch". Batch plan 5 of 8. Mode **detailed**: a new AI request and port, the edit operations of the central contract,
paid requests.

## Outcome and scope
- **Outcome:**
  - **D5** (`stories/script/domain/script_edits.dart`, `backdrop.dart`, `timeline_step.dart`): `EditResult` gains
    `Unchanged` (beside `Edited` and `EditRefused`); `StagePoint`, `Placement`, `Backdrop` (each subtype) and `Fill`
    (each subtype) get value equality (`==` and `hashCode`); every edit operation returns `Unchanged` when its result
    equals its input; `StoryEditorController` drops its own no-op rules (`_unchanged`, `_sameFill`, the comparisons in
    `moveRole` … `swapSceneBackdrop`) and only applies results (no undo step, nothing unsaved on `Unchanged`).
  - **Story texts** (`stories/script/domain/script_texts.dart`, pure): `storyTexts(script)` lists every text the family
    hears or reads (each scene's narration and lines, nested ones included, the cast's names) with a stable id and its
    stored limit; `withTexts(script, Map<id, text>)` returns `Edited` (validated with `validateScript`'s rules),
    `Unchanged` or `EditRefused` (an unknown id, an empty or too long text).
  - **Translation:** port `StoryTranslator` (`writing/domain/story_translator.dart`: `translate(texts, title, from, to)`
    and `estimateCostUsd`), adapter `writing/data/openrouter_story_translator.dart` with its LLM format
    (`writing/data/llm/translation_format.dart`: strict schema `{title, texts: [{id, text}]}`, the asked limits per kind
    below the stored ones, one retry and one repair round as the writer's, the estimate counting all three sends) on the
    `story` slot; use case `writing/domain/translate_story_use_case.dart`: read the story → translate → `withTexts` → a
    new story (new id, `basedOn` the original, the other language, the `draft` mark, the original's other marks kept,
    the unknown ones included (plan 1's open marks and kept fields, ADR-0026), the brief and sources copied, every
    `SayStep.recording` removed) → stored → returned.
  - **Where:** "Translate into English" / "Ins Deutsche übersetzen" in a story's menu in the Stories tab and in the
    review (send notice with the estimate, `ensureAiSend`, progress, failure messages and "Try again" as the writer's);
    the new draft opens in the review.
  - **Versions:** the Stories tab shows one card per chain (the stories linked by `basedOn`), with the newest version on
    top, its number ("Version 3") and a language badge when the chain has more than one language; tapping "Versions"
    lists every version with its number, language, date and marks, each with today's actions. Filters: "Drafts" and
    "Samples" list stories singly as today; "All" groups.
  - **Role names:** the writer's instructions ask for cast names in the story's language (a figure's German name becomes
    an English role name in an English story); the review's cast shows them.
- **Acceptance:** unit tests: every operation returns `Unchanged` for a no-op (same place, same size, the cast figure,
  the same screen, paper with the same fill); the editor's widget tests unchanged in behaviour; `storyTexts` covers
  every text field of the format v3 fixtures (a test walks the fixtures' JSON and fails on a text field it doesn't
  list); `withTexts` round-trips; the translator's adapter with recorded answers (complete, a missing id → repair, a too
  long text → repair, then the failure); the use case makes a story based on the original in the other language without
  recordings. Widget tests of the grouped tab and the versions sheet at the four sizes in both languages. Integration
  test `integration_test/story_versions_test.dart`: make a new version of a story, translate it (fake gateway), the tab
  shows one card with three versions and two languages, play the translation. The live check: translations valid,
  lengths within limits, role names translated.
- **Non-goals:** no language version inside one story (a format change); no translation of stage set titles, figure
  names in the library or recordings; no languages beyond German and English; no merge of versions; no rename-a-role
  in the editor (its TASKS line stays).

## Repository and architecture
- `stories/script/domain/script_edits.dart` (`EditResult`, `Edited`, `EditRefused`, `moveStart`, `scaleStart`,
  `swapRoleFigure`, `swapSceneFigure`, `swapBackdrop`, `setLineText`, `attachRecording`, `removeRecording`, `LinePath`),
  `backdrop.dart`, `story_script.dart`, `timeline_step.dart`, `script_validation.dart`;
  `editor/presentation/story_editor_controller.dart` (no-op rules at lines ~130–195);
  `stories/library/domain/story_versions.dart` (`versionOf`, `rebaseAfterDelete`), `story.dart` (`basedOn`,
  `language`, `marks`), `library/presentation/stories_tab.dart`; `writing/presentation/story_doors.dart`
  (`makeNewStoryFrom`), `story_review_screen.dart`, `writing/data/openrouter_script_author.dart` (the retry and repair
  pattern, the estimate), `writing/data/llm/story_llm_instructions.dart` (cast names).
- The translator is a second consumer of the `story` slot inside `writing`; the review's D3 later moves the repair round
  into `ai_access` (free models plan); until then the adapter keeps it, as the writer's does.

```mermaid
sequenceDiagram
  participant T as Stories tab or review (changed)
  participant U as TranslateStory use case (new, writing/domain)
  participant X as storyTexts / withTexts (new, script/domain)
  participant R as StoryTranslator port, OpenRouter adapter (new)
  participant L as StoryLibrary
  T->>T: notice with estimate, ensureAiSend(story)
  T->>U: translate(story id, to)
  U->>X: storyTexts(script)
  U->>R: translate(texts, title, from, to)
  R-->>U: texts by id (one retry, one repair)
  U->>X: withTexts(script, texts)
  U->>L: save new story (basedOn original, other language, draft, no recordings)
  U-->>T: the new draft (opens in the review)
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. D5 here | This plan is the batch's first that touches the editor (the controller's no-op rules) and the edit operations (texts) | TASKS: "D5: the first plan that touches the editor" | review D5 |
| 2. A translation is a new story | New id, `basedOn` the original, the other language, `draft` mark; grouped with its chain | No format change (the review); every story keeps one language (FIRST_DRAFT.md, languages) | review, owner |
| 3. Recordings | The translation drops every `SayStep.recording` (its lines are synthesized in the new language); the original keeps them | "the recordings stay in their language" (TASKS); owner, 2026-12-20, as recommended | owner |
| 4. What is translated | The title, every narration and line, the cast's names; not the brief's prompt (kept as the family typed it), stage set titles, figure names in the library | What the family hears and reads in the show | owner |
| 5. Request shape | Text only, one request per story (the longest script fits: format limits keep a story under the gateway's limit; the adapter checks the size and refuses with a message if not), asked limits below the stored limits (owner's rule: request lower limits than storage); kid-safe preamble as every request | One send per tap plus retry and repair, covered by the estimate (review B7) | owner, review |
| 6. Port and use case | `StoryTranslator` in `writing/domain`, its adapter in `writing/data`, `TranslateStory` use case in `writing/domain` (use case rule); the screens only show and gate | ADR-0002 amendment; D3 moves the repair later | ADR-0002 |
| 7. Grouping | A chain is the set of stories connected by `basedOn` (its root is the story without a known parent); its card shows the newest by `updatedAt`; numbers from `versionOf`; deleting a version rebases as today | The owner: "version numbers come from the chain and are never stored" | owner |
| 8. Role names in the story language | One sentence in the writer's instructions and in the translator's; covered by the live check | TASKS (found by sample-stories) | TASKS |
| 9. Live check | `test/eval/translation_eval.dart` (skipped without a key, a dry-run test in CI): six of the 20 sample stories in `assets/samples/stories/` (three German, three English) translated to the other language on the `story` slot's default model; counts: valid, texts within limits, names translated, cost; plus two English stories from German figures for Decision 8; at most **0.05 USD** | Small and enough to see the request work | owner |
| 10. Docs | ADR-0018 amendment (translation: a new story based on the original; the translator port in `writing`), ADR-0023 note (edits return `Unchanged`; value equality in `stories/script`), `stories.md`, `editor.md`, glossary ("version", "chain", "translation"), `TASKS.md` (versions, translate, D5, the role names line ticked), `docs/log.md` | Decisions in ADRs | rule |

## Tasks
### T1 — D5: Unchanged and value equality
- Paths: `lib/features/stories/script/domain/script_edits.dart`, `backdrop.dart`, `timeline_step.dart` (or wherever
  `StagePoint`, `Placement`, `Fill` live), `script/script.dart` (export `Unchanged`),
  `lib/features/editor/presentation/story_editor_controller.dart`, tests in `test/features/stories/script/` and
  `test/features/editor/`.
- Check: `flutter test test/features/stories/script test/features/editor`; `integration_test/manual_adjustment_test.dart`
  in CI.

### T2 — Story texts
- Paths: `lib/features/stories/script/domain/script_texts.dart` (new), `script/script.dart`, tests including the
  fixture walk.
- Check: `flutter test test/features/stories/script`.

### T3 — Translator and use case
- Paths: `lib/features/stories/writing/domain/story_translator.dart`, `translate_story_use_case.dart` (new),
  `writing/data/openrouter_story_translator.dart`, `writing/data/llm/translation_format.dart` (new),
  `writing/data/llm/story_llm_instructions.dart` (Decision 8), `writing/presentation/writing_providers.dart`,
  `writing.dart`, recorded answers under `test/fixtures/`, unit tests.
- Check: `flutter test test/features/stories/writing`.

### T4 — Stories tab and review
- Paths: `lib/features/stories/library/presentation/stories_tab.dart` (grouping, versions sheet, the translate action),
  `writing/presentation/story_review_screen.dart` and `story_doors.dart` (translate, open the result), a pure grouping
  function in `library/domain/story_versions.dart`, l10n, widget tests (four sizes, both languages).
- Check: `flutter test test/features/stories`.

### T5 — Integration test
- Paths: `integration_test/story_versions_test.dart` (new; phone and tablet, German and English).
- Check: the file on an Android emulator locally; CI runs it.

### T6 — Live check (paid)
- Decision 9; results in `docs/evaluations/story-generation.md` (section "Translation").
- Check: the dry run in CI; live within 0.05 USD. Stop if: the key's usage would pass the cap.

### T7 — Docs and delivery
- Decision 10. Batch pipeline: branch `feat/versions-and-translation`, `/code-review` medium, PR, CI green, merge, next
  branch `feat/mouths`.

## Verification
All gates of `CLAUDE.md` "Build & test"; the unit tests above; the editor's and the tab's widget tests; the new and the
manual adjustment integration tests on Android in CI; the live check. Owner acceptance (pending, a few cents on the
owner's key): translate a German story into English on the phone, watch it, see both in one chain on the tablet.

## Authority
Repository edits as listed (`stories/script`, `stories/writing`, `stories/library`, `editor`, l10n, tests,
`test/eval/**`, docs). Agreed extension: paid OpenRouter requests, text only (a story's texts), within **0.05 USD** on
the owner's key. No new dependency, no format change. VCS writes as the batch pipeline describes. Blocking questions:
none.

## Owner answers (2026-12-20)
Owner answers (2026-12-20): questions 9 and 10 as recommended; question 8 ("the stories themselves know via tag/mark"):
a translation is made from a story, not a new way of creating one, so it keeps its original's marks (plan 1's open
marks, plan 2's Decision 14), unknown ones included, and its unknown fields (plan 1's extras; owner, 2026-12-20:
"yes" to keeping unknown fields); the text walk `storyTexts` translates known text fields only and copies the rest
unchanged; translating a newer version's story makes a new story anyway (plan 1's rule). On the marks, first: "First how are the marks implmented? we should do them like system tags, they should be easily extensible and not require a change of format, Why do they require a change of format? We want to follow the Robustness principle, we want to accept new different tags, even system tags easily, whether they are used is a different question. Also we are open to extension always, as much as we can."; then, after the coordinator's proposal: "Robustness as a rule for the whole application. On story import and possibly AI scan, we can notify the user of unknown elements. As mentionen before, everything should be set up so as to be easily extensible. otherwise let's continue as proposed"

Approved by the owner 2026-12-20 with the answers above.

1. **Recordings in a translation:** dropped in the translated story (its lines synthesized in the new language); the
   original keeps them (Decision 3).
2. **The card of a chain:** the newest version on top with "Version n" and a "Versions" list.

## Notes for the batch "Lighting & looks" (after this batch)
Its plan 3 (script-format-v4): every text field v4 adds must join `storyTexts` (the fixture walk fails otherwise), and
its new value types get value equality so the edit operations can return `Unchanged`. Its plan 6 (writer-looks) keeps
Decision 8's sentence on cast names. Its plan 3 becomes format v5 (plan 1 took v4).

## Review
Revision 1 — self-review and an `isaqb-software-architect` check in planning mode (2026-12-20): the text rules live with
the contract in `stories/script` (ADR-0023: every rule of a valid story in `stories/script`), the translator is a port of
`writing` with its own adapter (no second client: it uses the gateway), a translation is a new story in the chain (no
format change). Revised the same day after the owner's answers (revision 1, before the approval): both open
decisions settled as recommended; a translation keeps its original's marks (plan 1's open marks), and its unknown fields. Approved by the
owner 2026-12-20 with the answers above (revision 1).

## Execution notes (nonbinding)
- Start 2026-12-21: branch `feat/versions-and-translation` from `origin/main` e5ffbc9 (plan 4 merged as PR #155) plus
  plan 4's two notes commits; baseline fe5f95c (since then plans 1–4: format v4 with open marks and extras,
  `StoryMarks`, the chooser, hints, story types b and c; nothing the plan relies on changed against it, the writer's
  retry/repair pattern is as described); worktree clean before the first edit.
- T1 done (c77a84a): `Unchanged(script)` beside `Edited`/`EditRefused`; value equality (with extras) for `StagePoint`,
  `Placement`, every `Backdrop` and `Fill`, and `BackdropItem` (a canvas compares its items); every operation returns
  `Unchanged` for a no-op (refusals first); the controller only applies results (`attach` still notifies on
  `Unchanged`, so a re-trimmed clip reloads). Decision: `moveStart` with a point without unknown fields keeps those of
  the place it replaces (ADR-0026), so the same place is `Unchanged` and a move keeps them. `flutter test
  test/features/stories/script test/features/editor` 120 passed.
- T2 done (c4b1fa1): `script/domain/script_texts.dart`: `ScriptText` (id, kind, text, stored `maxLength`),
  `ScriptTextKind` (name, line, stageWish), `storyTexts` (ids by position: `n<i>`, `s<i>.d<j>`/`s<i>.t<j>[.<k>]`,
  `s<i>.w`; opaque steps and unknown fields not listed) and `withTexts` (trimmed; `Unchanged`; refused:
  `EditRefusal.noSuchText` (new), empty, too long, `breaksRule` through the part's `checkedEdit`, formerly `_checked`);
  an empty stage wish removes it. Decision: stage wishes are translated too (the review shows them). The fixture walk
  covers v3 and v4 `good/` (unknown_parts and newer_version are checked by a round trip that keeps their extras and
  opaque steps). `flutter test test/features/stories/script` 105 passed.
- T3 done: `StoryTranslator` port + `TranslatedTexts` + `TranslationProblem` (`TranslationAiFailed` with the writer's
  `AuthorAiProblem`, `TranslationInvalid`, `TranslationTooLong`), adapter `OpenRouterStoryTranslator` (retry on
  `AiInvalidOutput`, one repair round for a missing title/id or a text over its stored limit, an unknown id ignored,
  estimate ×3), format `llm/translation_format.dart` (schema `{title, texts: [{id, text}]}`, asked limit per text = the
  writer's for its kind or 1.5× the original, below the stored limit; output cap 8000), use case `TranslateStory`
  (`call(id)`, `estimate`, `keep` after `TranslationNotStored`), `translationTargetOf`, `withoutRecordings`; providers
  `storyTranslatorProvider`, `translateStoryProvider`; the writer's cast line asks for names in the story's language
  (Decision 8). Decisions: the translation is `newVersionOf(original)` + title/language/script, so like "Make a new
  story from this" it drops `sample` (a derived story is the family's) and keeps every other mark, unknown ones
  included; a translated script that breaks a rule (too long to play) is `TranslationInvalid` (no second repair: the
  adapter doesn't know the script); no `appOverrides()` change, the translator is a port inside `stories` like the
  writer, built from the wired gateway. `flutter test test/features/stories/writing` 198 passed.
- T4 done: `storyChains` + `StoryChain`/`StoryVersion` (`library/domain/story_versions.dart`: union of "based on"
  links to stories the library holds, chains in the order of their first story, versions newest first by update time
  then number); the Stories tab under "All" shows one card per chain (the newest version, a "Version n" chip
  `storyVersions-<id>` that opens the versions sheet, a languages badge `storyLanguages-<id>` instead of the language
  chip when the chain has several), "Drafts"/"Samples" list singly; the versions sheet (`storyVersionsSheet`) lists
  every version with its number, language, date and marks and the card's actions (open/play, edit, new from, translate,
  delete), each done after the sheet closes; `TranslateStoryScreen` (`translateStoryFrom`, `openTranslateStory`; the
  explanation, the send notice, one 64 dp button, the writer's busy cover and problem card with "Try again"; a stored
  failure retries without a new send; the new draft replaces the screen with its review), its hint `translate`
  (en/de); the review's "Translate into …" (`reviewTranslate`); the shell wires `onTranslate: translateStoryFrom`.
  Decisions: (1) "Make a new story from this" moved with "Translate into …" into a menu (`storyMenu-<id>`): a fourth
  48 dp button left no room for the title on a phone card; tests and `make_story_test` open the menu first; (2) the
  versions control is a chip in the card's top row, not a button over the picture (a tap on the card's centre hit it);
  (3) `translationTargetOf` lives in `library/domain/story.dart` (the tab and `writing` both need it; `library`
  can't use `writing`); (4) `WritingProblemCard.message` for the translate screen's own words (invalid, too long).
  `flutter test test/features/stories test/app test/features/editor` 1,050 passed.
- T6 done: `test/eval/translation_eval.dart` (+ `translation_eval_test.dart`, skipped without a key, and
  `translation_eval_dry_run_test.dart` against a fake OpenRouter, in every `flutter test`); live run on the owner's
  key, Muse Ember 1.1 `low`: 6/6 translations valid in one send each, 0 texts over the asked or the stored limit, all
  role names translated, both Decision 8 stories named the German figures in English (Hedgehog/Owl, Fox/Cat);
  **0.0044 USD** of 0.05. Results in `docs/evaluations/story-generation.md`, "Translation".
- T5 done: `integration_test/story_versions_test.dart` (a new version, then "Translate into English" from the card's
  menu with a fake gateway: one card with "Version 3" and "EN · DE", the versions sheet lists three; the translation
  plays in English; in the German app an English story becomes German) and `make_story_test.dart` opens the card's
  menu first. Run locally on own Android emulator clones (Pixel 7 and Pixel Tablet, API 34): both files pass on
  both. Screenshots `story-versions-en`, `story-translate-de`.
- T7 done: ADR-0018 amendment, ADR-0023 note, `stories.md`, `editor.md`, glossary (version, chain, translate),
  TASKS.md (translate, versions, D5, role names ticked), `docs/log.md`; OKF validator conformant (2 old warnings).
  Also `tool/sample_stories/sample_build.dart` accepts an `Unchanged` polish step (analyze found the switch).
- Review (`/code-review` medium): three findings, all confirmed and fixed: (1) a story without a title failed
  translation (the missing title went to the repair round): a blank title is no longer asked back; (2) choosing a
  scene's own backdrop again counted as an edit when the stored one carried unknown fields: `swapBackdrop` compares
  the choice ignoring the stored unknown fields (they stay); (3) a translation kept the brief's own lines in the
  original language, which a change round would put back: the translation's brief drops them, the wish stays.
- Gates 2026-12-21 on the final state: format, analyze, boundaries, SPDX, licences, assets pass; `flutter test`
  3,210 passed, 13 skipped. Also on the phone clone: `stories_test`, `sample_stories_test`, `manual_adjustment_test`,
  `record_in_place_test` pass. Intent: push `feat/versions-and-translation` to `origin` and open the PR (no merge;
  the coordinator merges).
- Pushed `feat/versions-and-translation` (head 7c10866) and opened PR #156; runs: CI 50726213438, Platform
  50726213364, CLA 50726213362. Also passed on the phone clone: `one_tap_story_test`. The emulator clones are
  deleted. Not merged: the coordinator watches CI, merges and closes the plan (next branch `feat/mouths`).
- Done: PR #156 merged into main as 00d641b (head 7c10866, CI green); branch deleted locally and on GitHub, `main`
  pulled; the next plan's branch `feat/mouths` carries these notes. Not to be resumed.
