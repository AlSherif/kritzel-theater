---
type: Plan
title: "M5 · Easy AI access & content safety · 3/8 · The language check and reporting AI output"
description: "Third plan of the batch: an on-device check for improper language in ai_access/safety, for every audience but the oldest (child and teen). First the whole outgoing package is checked before anything is sent: the prompt, the family's typed or dictated text, figure names, story text sent for a change or translation, the extra rules and any other text in the request. Each piece carries its origin, so a hit blocks the send and names where the word was found, with a concrete fix that opens the existing screen (change the idea, rename the figure, change or remove the line). Only a clean package is sent. Then every string of the answer is checked: one silent retry, then 'not suitable for this audience' with a parent-gated 'show anyway' that uses the kept answer. German and English word lists owned by the project; a parent may mark a falsely flagged word as fine on the device. A 'Report this' action sends a mail draft to the support address. False positives measured offline on every stored AI answer. Live check up to 0.10 USD."
tags: [plan, ai_access, safety, language-check, word-list, reporting, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-21T18:00:00Z }
contract_version: 3
plan_id: language-check
milestone: M5
batch: "Easy AI access & content safety"
revision: 2
mode: detailed
baseline: e2b967d
---
# M5 · Easy AI access & content safety · 3/8 · The language check and reporting AI output

Ticket: none. `TASKS.md`, M5, batch "Easy AI access & content safety", line 3 (replaces "Parent gate, kid-safe prompt
+ output check … open: a check of the answer's words"). Inputs:
- the owner, 2026-12-21: "we need to add checks for improper language for all but the oldest audience setting";
- the owner, 2026-12-21, with the batch's approval: "the check should first run on the prompt or rather on the data
  package that is sent to AI before it is sent (block the request and propose a solution based on where the bad
  language was found). only after that we send and check the response" (FIRST_DRAFT.md, "Easy AI access: the owner's
  decisions", the third answer); the rest of Q2 as recommended;
- Apple 1.2 and Google's AI-generated content policy (a way to report offensive AI output):
  [rules research](../evaluations/easy-ai-access-rules.md), "Images derived from photos".

Mode **detailed**: a new failure kind every consumer must handle, and a policy on children's content.

**When and where:** after plan 2 is merged; worktree `../kritzel-theater-next`, branch `feat/language-check`.

## Outcome and scope
- **Outcome:**
  - `ai_access/safety` holds `WordCheck` with the project's word lists;
  - for `child` and `teen` (never `adult`) the gateway checks **the whole outgoing package first**, before consent,
    key or limits ask anything and before any send: every text the request carries, each labelled with its origin;
  - a hit blocks the request: `AiUnsuitableInput` lists each finding (origin, words); the consumer shows where the word
    was found and the fix for that place, which opens the screen that already edits it; nothing is sent, nothing is
    spent;
  - only a clean package is sent; then every string of the answer is checked (one silent retry, then the parent-gated
    choice with the kept answer);
  - a parent may mark a falsely flagged word as fine on this device (a list in the AI settings, removable);
  - "Report this" exists on the story review, the Stories tab's card menu and the AI results' pages.
- **Acceptance:**
  - unit tests: German and English hits (case, umlauts and ß, letter spacing like "s c h …", leetspeak digits, German
    compounds for the strong words), no hits on the allowlisted false friends (e.g. "Schimmel", "Kuckuck", "Hahn",
    "Meerbusen" …: the executor builds the list from the measurement);
  - the app's own instructions pass the check for `child` (a test sends every consumer's fixed instructions through it);
  - **labelling guard, per consumer:** a fixture puts a flagged word into each field the consumer sends (prompt, own
    line, figure name, story line for a change or translation, stage set name or description, extra rules, modifier
    text) and asserts one finding with that field's origin; a hit in text without a label fails the test;
  - gateway tests: an input hit returns `AiUnsuitableInput` before consent, key and limits, with no send and no spend;
    the findings carry the origins; the device's "fine" words are skipped; an answer hit triggers exactly one retry
    (counted by `estimate` and the spend); a second hit returns `AiUnsuitableContent` with the answer kept;
  - widget tests per consumer: the blocked message names the place and offers its fix; the fix opens the existing
    editor at that place (the prompt field, the figure's rename, the line in the editor); after the fix the request
    can be sent again;
  - the answer override shows the kept answer only after the parent gate;
  - the offline measurement (Decision 6) reports the false-positive count on the stored answers, with every hit listed
    and judged;
  - all gates.
- **Non-goals:**
  - no check of the family's own lines while they stay on the device (the story editor, playing); they are checked when
    a request would carry them;
  - no "send anyway" for a flagged package (Decision 3);
  - no image check (it runs only on export or upload, planned after the image check spike);
  - no server-side moderation;
  - no list for other languages (the app speaks German and English).

## Repository and architecture
- `ai_access/safety/domain/word_check.dart` (pure), with the lists in `assets/ai_access/word_lists/de.txt` and `en.txt`.
  Format: one entry per line, `<word or stem><TAB><level>`; level `mild` (blocked for `child`) or `strong` (blocked for
  `child` and `teen`); a trailing `*` marks a stem that also matches inside compounds; `#` comments; `allow.txt` holds
  false friends that never match. A header names the licence (Decision 2). Loaded once through a port
  `WordListSource` (asset adapter in `safety/data/`), so tests use small lists. The device's "fine" words are owned by
  `safety` (`safety/data/`, a small store beside the lists) and passed to `WordCheck` as an extra allowlist; `gateway`
  (→ `safety`) reads them, and the AI settings show and remove them through a new part edge `settings` → `safety` in
  `parts.ai_access` (the `settings` part sits above `gateway`, which may not import it).
- **The outgoing package's labels:** plan 1's `AiRequest` gains `outgoingText`, a list of `AiTextPart(text, origin)`.
  `AiTextOrigin(kind, ref)` is opaque to `ai_access`: `kind` is an open id the consumer chooses (`prompt`, `ownLine`,
  `figureName`, `storyLine`, `stageSetName`, `stageSetDescription`, `modifier`, …), `ref` the consumer's id of the place
  (a figure id, a scene and line id). Each consumer keeps its kinds as constants in one file, used by its adapter, its
  fixes and its guard test; `ai_access` defines only `extraRules` and `unlabelled`. Each consumer's adapter lists every text it puts into the request that is not
  the app's fixed instruction, also when the text is spliced into an instruction template. The gateway checks:
  - every `outgoingText` part, reporting its origin;
  - the request's complete text as sent (instructions, text parts, the preamble's extra rules), so nothing escapes the
    check; a hit not covered by a labelled part is reported with `AiTextOrigin.unlabelled` (the guard test keeps this
    from happening; at runtime it still blocks with the generic fix "Change the text"); a backstop hit inside a
    labelled part's text is not reported twice;
  - the audience's extra rules (plan 2) carry the origin `extraRules` from `ai_access` itself.
- **The gateway's order** (after plan 1's loop):
  1. **input check of the whole package** → `AiUnsuitableInput(findings)`; local, so it runs before any dialog;
  2. consent;
  3. key;
  4. limits;
  5. preamble (plan 2);
  6. mode;
  7. send;
  8. output check;
  9. answer check with one repair (plan 1);
  10. **word check of every string of the answer** → one retry with the instruction "Your previous answer used words
      not suitable for <audience>: <hits>. Write it again without them." → on a second hit
      `AiUnsuitableContent(hits, answer)`.

  The repair and the retry resend the checked package unchanged. At most three sends per request (send, repair, word
  retry); `estimate.maxUsd` counts three outputs.
- **New failures** in the sealed `AiFailure`: `AiUnsuitableInput(findings)` (each `InputFinding(origin, words)`) and
  `AiUnsuitableContent` (the hits and the kept answer as `AiResult`). `AiProblem` gains `unsuitable`.
- **Shared presentation helpers** (`gateway` part):
  - `resolveUnsuitableInput(context, failure, fixes)`: "This can't be sent for <audience>" and one row per finding:
    where ("your idea", "Figure 'Rumpel'", "Scene 2, line 3"), the words, and the fix the consumer passes for that
    `kind` (`InputFix(label, open)`). A row also offers "This word is fine" behind `confirmByParent`, which adds the word
    to the device's list. The helper returns which fix was chosen; the consumer opens its existing screen.
  - `resolveUnsuitable(context, failure)` for the answer: "Try again" or "Show anyway" (behind `confirmByParent`,
    returns the kept `AiResult`, so no paid request is repeated and nothing the AI wrote is dropped).
- **Consumers and their fixes** (each reuses the screen that already edits the place; CLAUDE.md "Reuse screens and
  flows"):
  - the prompt screen and the one-tap start (`prompt`): "Change your idea" focuses the prompt with the words marked;
    for dictated text the same field;
  - the writer's own lines before the story is stored (`ownLine`): "Change the line" and "Remove the line" on the
    prompt screen (`stories/writing`), where they are typed or dictated;
  - a change or translation round of a stored story (`storyLine`): "Change the line" opens the line in the editor.
    `stories` reaches the editor only through the `StoryEditing` port, so the port gains an optional place:
    `edit(context, story, {StoryPlace? at})` (a compatible extension; the editor's wiring in `lib/app` opens the scene
    and the line); "Remove the line" is done there;
  - every request that names figures (writer, one tap, parts, ask the AI again) (`figureName`): "Rename the figure"
    opens the figure's existing page with its rename. `drawings` exports no way to open it yet, so its barrel gains
    `openFigure(context, FigureId)` (a compatible addition; `stories` → `drawings` is allowed);
  - the stage set description (`stageSetName`, `stageSetDescription`): "Change the name" opens the stage set's edit;
  - the story modifiers' own text (`modifier`): "Change the idea's text" opens it;
  - the extra rules (`extraRules`): "Change the extra rules" opens the audience setting (behind the parent gate);
  - the scan and the assessment send no family text today; their adapters list none, and the guard test pins that;
  - the one-tap flow stops at the step whose request was blocked, before that step's spend, with the same rows.
  Each consumer also passes `AiUnsuitableContent` to `resolveUnsuitable` and, on "Show anyway", continues with the kept
  answer as if it had succeeded.
- **"Report this":** `ai_access` exports `reportAiOutput(context, ReportContext)`: parent gate, then a sheet with
  "Include the text" (off by default) and a mail draft (`url_launcher`, `mailto:hello@kritzeltheater.app`) with the app
  version, the slot, the model, the date, the audience and, only if ticked, the text. Never a picture. Offered on the
  story review, the Stories tab's card menu and the AI results' pages.

```mermaid
sequenceDiagram
  participant C as consumer (drawings or stories)
  participant G as gateway (changed)
  participant W as safety WordCheck (new)
  participant P as provider
  C->>G: complete(request with labelled outgoing text)
  G->>W: check the whole package (child or teen)
  alt hit
    G-->>C: AiUnsuitableInput(findings with origins)
    Note over C: show where, offer the fix, open the existing editor
  else clean
    G->>P: send
    P-->>G: answer
    G->>W: check every string
    opt hit
      G->>P: one retry, the words named
      P-->>G: answer 2
      G->>W: check again
    end
    G-->>C: result, or AiUnsuitableContent(hits, answer kept)
  end
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Scope | For `child` and `teen`: the whole outgoing package before sending (all family and story text in the request, the extra rules, the complete payload as a backstop), then every string of the answer; `adult` unchecked | The owner's rule and order: the package first, the response after | owner 2026-12-21 |
| 2. The lists' licence | Written for this project in the repository (AGPL, like the code); an outside list only as a seed when it is MIT, BSD, Apache-2.0, ISC, Zlib or CC0, named in the file's header; a CC-BY or other list (e.g. LDNOOBW, CC-BY-4.0) is the owner's stop | CLAUDE.md's licence rule applies to bundled data too; an own list also fits the app's audiences better | CLAUDE.md |
| 3. On an input hit | Block the request; name where each word was found and offer that place's fix, which opens the existing editor; no "send anyway" (rev. 1 had one behind the parent gate) | The owner: "block the request and propose a solution based on where the bad language was found"; a grown-up who wants free language chooses the `adult` audience | owner 2026-12-21 |
| 4. On an answer hit | One silent retry naming the words; then the choice with the kept answer | Q2; the owner's "never cut or drop AI output" (the answer is kept, shown only after the gate); confirmed: "only after that we send and check the response" | Q2, owner |
| 5. Matching | Unicode NFKC, lower case, ß/ss and umlaut folding, separators and digits normalised (`0→o`, `1→i`, `3→e`, `4→a`, `5→s`), whole words, stems with `*` inside compounds, `allow.txt` and the device's "fine" words first | Children's names and German compounds cause false hits; stems only for strong words | judgement |
| 6. Measurement, 0 USD | Run the check over every stored AI answer in `docs/evaluations/**/raw/` (story generation, modifiers rounds 1–2, translations, scans, parts) and over the stored prompts and figure names, for `child` and `teen`; report counts and list each hit with a verdict; tune `allow.txt` until the false hits on child-safe stories are 0 | The real corpus is the measured answers and inputs; no paid request needed | judgement |
| 7. Live check | The retry path on the default model: 4 `teen` requests whose prompts are clean but invite rough words (e.g. "a grumpy pirate who curses a lot"), checked for hits and the retry's effect; up to **0.10 USD** on the owner's eval key (never printed) | The retry must actually clean the answer; no flagged text is sent (the input check stays on) | budget |
| 8. Reporting | A mail draft to the support address, the text only when the parent includes it, never pictures | Apple 1.2, Google's AI content policy; privacy (nothing leaves without the parent) | rules research |
| 9. Labels | Origins are opaque to `ai_access` (an open `kind` id and the consumer's `ref`); the consumer maps them to a place name and a fix | `ai_access` knows no stories or figures (module rules); the consumer owns the screens that fix the text | isaqb |
| 11. Reaching the fix screens | `StoryEditing.edit` gains an optional `at` place; `drawings` exports `openFigure`; both compatible, through existing allowed edges | CLAUDE.md "Reuse screens and flows"; no second editor or rename dialog in `stories` | isaqb |
| 10. False flags | "This word is fine" behind the parent gate puts the word on the device's list, owned by `safety` (shown and removable in the AI settings); it never leaves the device | Without an override a falsely flagged name (e.g. "Dick", a name and a German word) would block a family for good; the list is narrow (one word, one device) | judgement |

## Tasks
### T1 — `WordCheck` and the lists
- `safety/domain/word_check.dart`, `WordListSource` and its asset adapter, the three list files with licence headers,
  the device's "fine" words in the settings, unit tests (Acceptance).
- Check: `flutter test test/features/ai_access/safety/`.

### T2 — The gateway, the labels and the failures
- `AiTextPart`, `AiTextOrigin`, `AiRequest.outgoingText`; the input check first in the order, over the parts and the
  complete payload; the word retry; `AiUnsuitableInput` with findings, `AiUnsuitableContent` (answer kept);
  `estimate` with three outputs, spend per send; `AiProblem.unsuitable` with messages (ARB de and en).
- Check: gateway unit tests (Acceptance); the instructions-pass test.

### T3 — Consumers: labels, fixes and the shared helpers
- `resolveUnsuitableInput` and `resolveUnsuitable` (presentation, `gateway` part); every consumer's adapter labels its
  outgoing text; every consumer passes its fixes, which open the existing screens listed above; the one-tap flow's
  step failure.
- `StoryEditing.edit`'s optional place and its wiring; `drawings`' `openFigure`.
- Check: the labelling guard per consumer; widget tests per consumer for the blocked package (the place named, the
  fix opening the editor, "This word is fine" behind the gate) and the answer override, at phone and tablet sizes
  (portrait and landscape); one integration test (the writer: a figure name flagged, "Rename the figure", the renamed
  request sent; then a fake answer flagged twice and "Show anyway").

### T4 — "Report this"
- `reportAiOutput` and its three entry points; ARB strings.
- Check: widget tests (gate first, text excluded unless ticked; the mail URI built as expected).

### T5 — Measurement, live check, docs, delivery
- Decisions 6 and 7; results in a new evaluation `docs/evaluations/language-check.md` (type Evaluation: method, counts,
  every hit with its verdict, the retry's live result, the lists' licence statement), `docs/evaluations/index.md`.
- Docs: `docs/modules/ai_access.md`, [ADR-0016](../architecture/adr/0016-ai-access-gate.md) amendment (the package
  check first in the gateway's order, the labels, the answer check), architecture §8 (privacy and safety concept: the
  checks), the glossary ("Language check"), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/build-flavours`.

## Verification
All gates of CLAUDE.md "Build & test"; the integration test of T3 on Android phone and tablet in CI. Deferred: the
owner reads the evaluation's hit list.

## Authority
Repository edits in `lib/features/ai_access/**`, `lib/features/drawings/**` and `lib/features/stories/**` (the
consumers' labels, fixes, failure handling and the report entry points), `lib/features/editor/**` and `lib/app/**`
(opening the editor at a place), `architecture-rules.json` (the edge `settings` → `safety`), `assets/ai_access/word_lists/**`,
`lib/core/l10n/*.arb`, `test/**`, `integration_test/**`, `docs/**`, `TASKS.md`. Agreed extension: paid OpenRouter
requests, text only, within 0.10 USD on the owner's eval key. No new dependency (`url_launcher` exists in `ai_access`).
VCS writes as the batch pipeline describes. Stop for the owner: a word list under a licence outside Decision 2.
Blocking questions: none.

## Review
Revision 1: self-review and an `isaqb-software-architect` check in planning mode (2026-12-21: the check belongs to the
gate, which every AI path already passes; the answer kept for the override). Submitted with the batch for the owner's
approval.

Revision 2 (2026-12-21): **approved by the owner** with the batch on PR #163, in these words:

> "Target countries: UK, germany, austria, switzerland, ireland. I think the other countries don'T have a big enough
> audience in those languages, although we could push neglish to more countries. Anyway let's aim for those and the see
> the effort and barriers etc.
> Language check: the check should first run on the prompt or rather on the data package that is sent to AI before it
> is sent (block the request and propose a solution based on where the bad language was found). only after that we
> send and check the response
> scanning pictures: I think we can postpone it and only execute it when trying to upload or export. But it'S okay to
> have a spike to assess the option to use a local model and the effectiveness and decide afterwards.
> check if ios and android offer anything in that regard.
> The rest as recommended."

"The rest as recommended" settles the open points: the licence exception for Google's Play Integrity and
Play Billing libraries in the `play` flavour only; decision 11 (free models only with an own key, through the
setting; none on Kritzel AI keys); the parent gate as a maths question in words; the allowance shown as "about 150
stories a month"; Q1–Q8 as recommended (Q3 replaced by the image answer). The image check left the batch (it runs
only on export or upload, planned after its spike), so the batch has 8 plans and the privacy plan is now plan 8.
This revision: the input check moved first and covers the whole outgoing package, each text labelled with its origin; a hit blocks the send (no "send anyway") and names the place with a fix that opens the existing editor; a parent-gated "This word is fine" for false flags; the answer check unchanged; the live check sends no flagged text. Checked again with `isaqb-software-architect` in planning mode (2026-12-21): the labels stay opaque to `ai_access` and the fixes live with the consumers that own the screens; findings applied: the "fine" words owned by `safety` (the `settings` part sits above `gateway`), the editor reached through `StoryEditing` with an optional place, the figure page through a new `drawings` export, kinds as constants per consumer, no double report from the backstop.

## Execution notes (nonbinding)
- Pre-existing changes at start (2026-12-24): none (working tree clean on `feat/language-check` at `d743efc5` = `origin/main` `e040c47c` + plan audience-setting's two unpushed close-out commits, kept as CLAUDE.md describes). Planning baseline `e2b967d` predates the history rewrite of 2026-12-23; re-read on `e040c47c`: `ai_access` has the parts `gateway`, `settings` and `safety` (plans 1 and 2), the edges `gateway → safety` and `settings → safety` already exist, `PolicyGateway` reads the audience once per request and the gateway's one loop allows two sends; the writer's `StoryRequest.familyTexts` (ADR-0029's privacy filter) already lists every family text the writer sends, `storyTexts` names every story text by id, and the script's `LinePath` names a line, so the labels and the editor's place reuse them. Commits follow CLAUDE.md (no `Co-Authored-By`, no `Claude-Session`); the PR is not merged by this session (launch message).
- T1 done: `ai_access/safety` gets `WordCheck` (`domain/word_check.dart`: fold, spaced-out letters, digits for letters, whole words and `*` stems, false friends and fine words cover their own letters only, `WordLevel.blocksFor`: mild for child, strong for child and teen, adult unchecked, an unknown audience as child), the ports `WordListSource` and `FineWords` (`domain/word_ports.dart`), `AssetWordLists` and `FineWordsPrefs` (`ai_access.fineWords`) in `safety/data/`, their providers in `safety/presentation/` (exported with `show`, so the gateway's domain imports stay pure); the hand-written lists `assets/ai_access/word_lists/de.txt`, `en.txt`, `allow.txt` (AGPL, no outside list: Decision 2 needs no stop), registered in `pubspec.yaml` (an asset path, no dependency). Decisions: no Unicode NFKC (Dart has none and a package would be a new dependency): a fold table for accents, umlauts, ß, ligatures and full-width forms, zero-width and combining marks dropped; umlauts fold to the base letter (ä → a), so a list entry is written folded; digits map to letters only inside a word that has a letter (a page number stays a number); a line with an unknown level counts as strong (the safe side); words that are harmless in the other language ("dick", "Ass", "hell", "mist", "fresse") or common in children's stories ("cock", "pussy") are left out of the lists rather than allowlisted (both lists check every text: the gateway doesn't know the text's language). The settings' list of fine words comes with T3's helpers. Tests: `test/features/ai_access/safety/word_check_test.dart` (22).
- T2 done (commit `7093fe6b`, with T3's adapters): `AiTextOrigin`/`AiTextPart`/`AiRequest.outgoingText`; `PolicyGateway.complete` checks first (labelled parts, the extra rules as `extraRules`, the whole payload as an `unlabelled` backstop, one report per list entry) and throws `AiUnsuitableInput(findings)` before consent, key and limits; every answer is checked, one word retry (the request plus a hint naming the words, not the answer), then `AiUnsuitableContent` with the answer kept (`AiResult.flaggedAnswer` keeps a first flagged answer when the retry was clean); the estimate counts the retry as a third full send when a word source is wired; `AiProblem.unsuitable` with its ARB strings. Decisions: lists that can't load mean no word check (the preamble still applies; a test reads the bundled lists); the retry that fails, can't be read or is blocked keeps the first answer; the support address exists (`hello@kritzeltheater.app`, `CONTRIBUTING.md`, `SECURITY.md`), so no owner item. Tests: `language_check_gateway_test.dart`, `ai_helpers_test.dart`.
- T3 done: every consumer labels what it sends (writer: `SentTextKind` prompt, ownLine, figureName, stageSetName/-Description, storyLine, storyTitle, changeRequest; translator: storyLine, storyTitle; stage set analysis: figureName by the figure's place; drawings: `ScanTextKind` hint and figureName) and maps the two failures to its own (`AuthorUnsuitable*`, `TranslationUnsuitable*`, `AnalysisUnsuitable*`, `StageSetAnalysisProblem.unsuitable`, `MakerUnsuitable*`). `settings/presentation/unsuitable_dialogs.dart`: `resolveUnsuitableInput` (rows with place, words, fixes; "‘…’ is fine" behind the gate into the device's list, `FineWordsCard` in the AI settings), `resolveUnsuitable`, `confirmShowAnyway`. Fixes reuse screens: the idea and own lines on the maker screen (focus with the word selected, change, remove), a figure's sheet (`drawings` exports `openFigure`, the Figures tab's sheet as a function), a stage set's editor (`openStageSet`), a story line in the editor (`StoryEditing.edit(..., at: LinePath)`, the editor opens the line), the title and change wishes on the review, the extra rules in the AI settings behind the gate. "Show anyway" (behind the gate) stores the kept answer with no new request on the maker, the review's change round, the translation (`TranslateStory.keepFlagged`), one tap (`OneTapStory.keepFlagged`), the AI scan, find parts and ask the AI again (`flagged:` on their use cases) and the stage set description. Decisions: the dialogs live in the `settings` part, not `gateway` (the extra rules' fix opens `AiSettingsScreen`); they take neutral findings (`kind`, `ref`, `words`), since consumers' domains can't name `AiFailure`; the plan's `StoryPlace` is the script's existing `LinePath` (the name clashes with `writing`'s `StoryPlace`); the scan and the assessment DO send family text today (the one-tap hint, the figure's name and what it is), so they are labelled, not pinned empty; `modifier` has no kind (fixed app texts, covered by the instructions pass); in the scan's screens a figure's row names the figure without a fix (`ai_scan` can't reach `library_tabs`' sheet, and those screens are opened from that sheet); one tap's scan with a blocked hint falls back as any failed scan (cut on the device) and the run stops at writing, where "Show where" offers the idea in the story maker (its existing door) and "Try again" reuses the figures already found. Tests: `test/architecture/language_check_instructions_test.dart` (every fixed text passes for children), `language_check_labels_test.dart` (one finding at the right place per consumer), `unsuitable_dialogs_test.dart` (25, four sizes, en and de), `language_check_maker_test.dart` (12).
- T4 done: `reportAiOutput` (gate, then "Include the text" off, a `mailto:` draft with app version, slot, model, date, audience; `reportAppVersion` equals `pubspec.yaml`'s, pinned by a test) on the review (`reviewReport`), the Stories tab's card menu (`reportStory-<id>`) and the AI results' pages (`aiResultsReport`).
- T5 done: the measurement (`test/eval/language_check_measure.dart`, report to `build/language_check/`, counts and words only): 3,287 files, 213,955 texts; 54 hits before tuning, all false (German compounds around `arsch*`, `schlampe*`, `shit*`), 0 after four allow-list entries (`haarsch`, `tischlampe`, `shitze`, `starsch`); the committed corpora are pinned at 0 for children in `flutter test`. The live check (`test/eval/language_check_live_test.dart`, Muse Ember 1.1, teen, four prompts that invite rough words, run twice): all eight stories clean, no word retry; 0.0103 USD measured plus about 0.004 in two attempts cut off by the test's 30-second default timeout (a 20-minute timeout added), about 0.015 USD of the 0.10 cap. Docs: `docs/evaluations/language-check.md` and its index entry, ADR-0016's amendment, `ai_access.md` (data, order, the language check, level 2), `stories.md`, `drawings.md`, architecture §8, the glossary (Language check, Fine words, Report this), `TASKS.md` (ticked, two follow-ups, the owner's checks), `docs/log.md`; the writer's and translator's send counts in their comments (four and three). Integration test `integration_test/language_check_test.dart` passed on an Android phone emulator (own AVD clone, `emulator-5588`); no iOS run (no native change).
- Code review (`/code-review` medium on the branch, 5 findings; 4 fixed in `74dda613`): a fine word written with digits never matched its flagged token (fine words now fold like tokens, a test); more compounds around stems in ordinary words (Sparschwein, Warschau, Radarschirm, Polarschnee, Rittersporn, Broschüre, brochure, unutterable: seven allow entries, tests); a flagged writer answer that lost own lines was offered for "Show anyway" (now not offered; the answer stays in the failure); the writer's own-lines repair ending in `AiUnsuitableContent` lost its sends and cost (counted now, its wishes read, a need recorded; a test). Not fixed, by Decision: lists that can't load mean no word check for that request (fail-open, the preamble still applies; recorded in T2, the plan's choice to keep AI usable when a bundled asset can't be read).
- Gates on `74dda613`: format, analyze, boundaries, SPDX, licences, build_runner (no change), full `flutter test` (see the PR). Intent: push `feat/language-check` and open the PR (not merged by this session).
- Pushed `feat/language-check` at `3508c218`; PR #202 opened (https://github.com/AlSherif/kritzel-theater/pull/202), not merged by this session.
- Done: merged as PR #202 (merge commit 8dfab3f5) on 2026-12-25 by the coordinator; CI and Platform green at 3508c218; about 0.015 of 0.10 USD spent. Not to be resumed.
