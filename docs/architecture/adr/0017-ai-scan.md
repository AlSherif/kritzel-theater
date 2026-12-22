---
type: Decision
title: "ADR-0017: The AI scan: one request per drawing, a portable strict schema, a parser that keeps everything, English tags"
description: Accepted - drawings asks the vision slot once per straightened drawing through its DrawingAnalyzer port (per figure a rough box in 0..1, name, default role, makes sounds, view and heading, size class, what, colours, description and tags; per drawing title, description, tags, stage set title and setting) once per cut-out figure for its parts, and once per cut-out figure the family asks again about (its own per-figure record, applied under the family-wins rule); the JSON schema uses only the subset every candidate provider accepts and asks for limits in the instructions; the parser cuts and drops nothing and keeps what it can't map; tags are stored in English, eight categories with fixed word lists (light and glow since plan glow-tags); the default model and its reasoning effort are configuration chosen by the evaluation.
tags: [adr, ai, drawings, stories, openrouter, vision, schema, tags, scan-record, cut-assist, results-review, stage-sets, parts, mouth, assessment, lights, accepted]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-17T18:00:00Z }
---

# ADR-0017: The AI scan: one request per drawing, a portable strict schema, a parser that keeps everything, English tags
Status: **accepted** with the owner's approval of the M3 batch "AI scan" (2026-12-15); written by plan
[ai-scan-contract](../../plans/m3-ai-scan-2-ai-scan-contract.md) with the owner's decisions of 2026-12-15 and
2026-12-16 recorded there; amended by plan [ai-scan](../../plans/m3-ai-scan-3-ai-scan.md) (the scan record, matching,
whose value wins), by plan [ai-cut-assist](../../plans/m3-ai-scan-4-ai-cut-assist.md) (the cut assist) and by plan
[ai-results-review](../../plans/m3-ai-scan-5-ai-results-review.md) (checking the results, edit and undo) and by plan
[stage-set-drafts](../../plans/m3-ai-scan-6-stage-set-drafts.md) (stage sets) and by plan
[figure-parts](../../plans/m3-ai-scan-7-figure-parts.md) (finding parts), later by the plans named in the amendments
below (the latest: [glow-tags](../../plans/m4-lighting-looks-2-glow-tags.md), lights and glows).

## Context
M3 lets the AI help with a scanned drawing: name and describe the figures, suggest their default role, orientation and
size, and give the drawing a title, a description and tags, so the family has less to type and the library can be
searched (FIRST_DRAFT.md, "Scenes and AI scan output", "AI access"). [ADR-0016](0016-ai-access-gate.md) gives one
`AiGateway` with typed results and failures; [ADR-0005](0005-ai-behind-adapters.md) puts AI behind ports in the
domains. The owner decided on 2026-12-15 that the AI helps with cutting but the cut stays local (no masks from the AI),
that tags have categories shown as prefixes (`style:elegant`), that every figure gets a size class, and that the parts
of a figure are a separate request on one cut-out figure. The evaluation of 2026-12-15/16
([ai-scan](../../evaluations/ai-scan.md), 19 models on the six real photos) showed what providers accept and how
models answer: Anthropic rejects `maxLength` and most array limits, Gemini ignores them, providers differ on `null`
in an `enum`; one model wrote boxes in 0..1000 and mixed both scales within a box; answers cut at the token cap.

## Decision
1. **Port in the domain.** `drawings/domain/drawing_analysis.dart` (pure Dart): `DrawingAnalyzer` with `analyze` and
   `estimate` for a drawing (`AnalysisInput`: the straightened JPEG, its size, the app language) and `findParts` and
   `estimateParts` for a figure (`PartsInput`); results `DrawingAnalysis` (`DrawingFindings`, `FigureFinding`s) and
   `FigureParts` (`PartFinding`s with box, attach point, `attachedTo` and `PartLink`), each with its format version,
   model, reported cost and language; failures `AnalysisFailure`, one per `AiFailure` plus `AnalysisImageUnusable` (the image couldn't be prepared; nothing sent)
   (`AnalysisRateLimited.dailyLimitResetsAt` carries the free models' daily limit). Boxes are `NormRect`
   `[x0, y0, x1, y1]` and points `NormPoint` in 0..1 of the image sent, the convention of `expected.json`.
   `FigureFinding.sameAs` is reserved for "the same character as in an earlier photo" and not asked for yet. The
   adapter `OpenRouterDrawingAnalyzer` (`data/ai/`) sends both requests on the `vision` slot through
   `aiGatewayProvider`; `drawingAnalyzerProvider` exposes it.
2. **One request per drawing, one per figure for parts.** The scan sends only the straightened drawing (long side at
   most 1280 px); the parts request only one figure cut out on white (768 px) plus its name and "what" as text. No
   masks come from the AI. Parts are asked only when the family asks for them on figures it picks (owner,
   2026-12-16; plan 7), never in the normal scan.
3. **A portable strict schema.** Every object closed (`additionalProperties: false`), every property required, one
   type per node, no `null`, enums of strings only, and no length, count or number limits (`maxLength`, `minItems`,
   `maximum`, …): the limits the answer should keep (24 figures, 8 parts, name 40, what 40, summary 300, title 60,
   tag words 30 characters, 6 words per category, 3 colours) are in the English instructions; an unknown value is
   the choice `unknown` or `""`. The token cap is 12,000 for both requests (room for reasoning); a cut answer
   (`finish_reason: length`) is invalid output.
4. **The parser cuts and drops nothing** (owner, 2026-12-15): texts are only trimmed; every figure and part is kept,
   also beyond the number asked for and without a usable box; a box is clamped to 0..1 and its corners swapped, the
   value as written then kept too; whatever can't be mapped (an unknown choice, a wrong type, a field the format
   doesn't have) goes into the extras of the figure, the drawing or the analysis, which the scan record stores
   (plan 3). Boxes: a value above 1.5 is read as thousandths, per value (Gemini 3.1 Flash Lite); a model that
   answers consistently in another convention gets an entry in `modelBoxConventions` (none needed so far).
5. **Language.** Names, "what", descriptions, titles, the stage set title and the setting are written in the app's
   language at scan time, which the analysis stores. **Tags are stored in English** (owner, 2026-12-16, "we do not
   need to return words twice"), each word once: the categories form, style, mood, character, pose and technique
   have fixed word lists (`TagCategory.fixedWords`, English ids such as `heart_shaped`, sent as enums; built from
   the evaluation's answers), shown in the app language by the app; kind, theme and setting are open English words,
   shown in English for now (owner, 2026-12-16; a translation is a later research line). A fixed-list word written
   loosely becomes its id; a word outside the list stays in its category as written. Categories: figure kind, form,
   mood, character, pose; drawing theme, setting, style, mood, technique. Role, view, size class and colours are
   English choices already. The family's own tags stay as typed. Scan format 2 (format 1: tags in the app language,
   only in the evaluation's records).
6. **The model is configuration, chosen by the evaluation.** `assets/ai_access/models.json` holds the `vision`
   default, the recommended models in order (the model picker lists them first, with their price) and a reasoning
   effort per slot and model (`reasoning.effort`, sent only for the models named there, since a model without
   reasoning support has no endpoint under `require_parameters`). The owner chose on 2026-12-16 from the evaluation, and
   again the same day after OpenRouter withdrew the free variant: default `meta/muse-ember-1.1` (paid, about 0.08
   cent per drawing) at `minimal`; recommended in this order: `meta/muse-ember-1.1:free` at `minimal` (listed only
   while OpenRouter offers it, since the picker shows the live model list), `meta/muse-ember-1.1` at `minimal`,
   `anthropic/claude-haiku-5.5` at `medium`. The evaluation harness (`test/eval/ai_scan_eval_test.dart`, skipped
   without a key, never in CI) runs the app's own request path and is how a default is chosen again.

## Amendment: the scan record, matching and whose value wins (plan ai-scan, 2026-12-16)
Plan [ai-scan](../../plans/m3-ai-scan-3-ai-scan.md) stores and applies the scan:
1. **The scan record.** Each analysis is stored the moment it arrives, so a paid answer is never lost: table
   `drawing_analyses` (one row per drawing, the latest analysis; schema 9) with the whole `DrawingAnalysis` (extras,
   figures without a box, the reported cost) as JSON, its model, format version and language, the time, and what the
   apply changed (`AppliedAnalysis`: per matched figure the finding's index and each field's value before and after,
   the descriptions before and after, the unmatched findings). There is no separate "save the analysis": 
   `DrawingLibrary.applyAnalysis` stores and applies in one transaction, also for a drawing without figures (all
   findings unmatched); the review applies the stored findings to the figures it saves (`applyAnalysisTo`). An
   unreadable record counts as none; the record goes with its drawing.
2. **Matching.** A finding belongs to a figure when their boxes (both in 0..1 of the drawing) overlap with an IoU of at
   least 0.3, best pairs first; then a figure and a finding whose centres lie in each other's box. One finding per
   figure (`matchFindings`, domain). Unmatched findings stay in the record for the cut assist (see its amendment).
3. **Whose value wins.** The family's: a figure remembers the fields the family set (`familyEdited`: name, default
   role, makes sounds, orientation; the migration marks every existing name as the family's), and the descriptions
   remember theirs per field. An analysis sets only the fields the family didn't set and only to values the AI gave;
   a name the previous analysis set may be replaced by the next. Background plates are not matched (their box is the
   whole drawing and would take any big finding from the figure it means); the drawing's findings describe the drawing.
   A finding whose figure was deleted is open again. A stored description this version can't read is left as it is.
   Edits in the library sheet and typed names in the review are the family's; the AI's values that the
   review shows and the family keeps stay the AI's.
4. **No cutting.** The stored name holds 1,000 characters (`FigureLimits.maxNameLength`, at least
   `AnalysisLimits.maxTextLength`); the family still types at most 40. The AI's tags never go into the family's
   `figure_tags` (their limits stay); they live in the description (format 2) and the record.
5. **Description format 2** ([ADR-0014](0014-figure-and-drawing-metadata.md)): figure what, summary, size class, tags
   (`TagSet`), colours, parts; drawing title, summary, tags, stage set title, setting; each with the fields the family
   edited. Format 1 is migrated when read (category → kind tag, attributes → form tags, themes, style and mood into
   their categories).

## Amendment: the cut assist (plan ai-cut-assist, 2026-12-17)
Plan [ai-cut-assist](../../plans/m3-ai-scan-4-ai-cut-assist.md) lets the AI's rough boxes help the local cut; the
masks stay local (no mask or polygon from the AI), and nothing the AI returns is cut or dropped:
1. **Where.** `assistCut` (domain, `cut_assist.dart`, rules in `CutAssistRules`) runs in the review when it finds
   figures (a new photo, "Find figures again", "Cut more") and the drawing has a stored analysis. Only the open
   findings take part: those no saved figure has matched (or whose figure was deleted). Background plates and figures
   the family fixed (copied in, saved) are not touched; a finding whose centre lies on one is left out.
2. **Pieces are joined first** (owner, 2026-12-17). Fresh figures lying at least 80 % inside one open finding's grown
   box, two or more, whose box together overlaps the finding's by IoU ≥ 0.5 and by 0.1 more than the best single
   piece, become one figure with that finding (`findJoins`); a piece that is another finding's better match, holds
   another finding's centre (the split takes it apart) or is a background piece for a figure finding stays apart. Only their pixels inside the grown box are joined: what lies outside (a neighbour in front) stays a figure of
   its own. A joined figure carries its finding, so the split below never splits it again, and split parts are never
   joined.
3. **A merge is split.** A local figure holding open findings' centres (by its mask) is a merge when they cover less
   than 70 % of its box, from **one** finding (`findMerges`). It is split on the device by the watershed of the
   review's split (`FigureCutter.separate`), seeded at the findings' centres and **kept inside their boxes grown by
   4 %**; what lies outside them (fence, ground, scribble) stays a figure of its own, so no pixel is lost.
4. **A missing figure is cut in its box.** A finding no figure shows is cut by `FigureCutter.cutInBox`: GrabCut
   initialised with the grown box, kept to the drawing's ink (the segmenter's ink map, dilated 2 px), closed, its
   largest part filled. No cut when it is smaller than 15 % of the box or touches all four sides of it (the box was
   mostly paper or background); the finding then stays open. A cut overlapping a figure already there (IoU ≥ 0.8) is
   not added.
5. **Marked.** A figure from a join, a split or a cut takes its finding (name, role, orientation; `withFindings`) and is
   marked "found by the AI" (`ReviewFigure.foundByAi`: a badge on the canvas and a hint), so the family checks it.
   Saving applies the findings as before; open findings stay in the record.
6. **Later.** An image with open findings that have a box (a background finding on a saved background figure
   doesn't count) offers "Cut out the N figures the AI found" in its menu and
   in the analysis result: a "Cut more" round (`aiFoundOnly`) proposing only the figures that show one of them.

Measured offline on the six real photos with the default model's recorded answers: actors acceptable without a tap
2 → 15 of 18 (13 without the join), items 8 → 20 of 36 ([evaluation](../../evaluations/ai-scan.md), "Cut assist").
Deviations from the plan, each measured: the watershed kept inside the boxes (on the whole figure it pulled fences
into the animals), a merge from one finding (planned two), the background rule also for merges; the join was added
by the owner's decision of 2026-12-17.

## Amendment: checking the results, edit and undo (plan ai-results-review, 2026-12-17)
Plan [ai-results-review](../../plans/m3-ai-scan-5-ai-results-review.md) follows the owner's "apply directly, review
afterwards" (2026-12-15):
1. **Where.** "Check the AI's results" (`AiResultsPager`) opens after an analysis from the image menu ("Check the
   results" in the result), after the review of photos analysed at the end of a scan (the last save goes on to it for
   the analysed ones), and from an analysed image's menu ("AI results"). One page per picture, then one per figure of it
   (its cut-outs from left to right); swipe or big "Back"/"Next", page dots, "Done" on every page. Writes happen at
   once; there is no save button.
2. **Shared fields.** The pager and the library's figure sheet show the same fields with the same widgets
   (`FigureFields`, `DrawingFields`; one `FieldRow` per field, so a later field such as a figure's parts is one more
   row): figure name, default role with "makes sounds", orientation, size class, what it is, description, the AI's tags
   by category, measured colours (read-only); picture title, description, tags, stage set title, setting. The family's
   own tags stay a separate block in the sheet.
3. **Undo rule** (domain, `stored_analysis.dart`): a field shows a small undo while the record lists a change of it
   (value before ≠ the AI's), it still holds the AI's value and the family hasn't set it since
   (`AppliedFigure.canUndo`, `canUndoDescription`, `AppliedAnalysis.canUndoDrawing`). The undo writes the value before
   as the family's (`byFamily`), so a later analysis keeps it; an edit is the family's too and shows no undo; the AI's
   value is not offered back (analysing again does that). Role and "makes sounds" share one row and one undo.
4. **Tags.** Fixed-list words are shown in the app's language (one ARB string per id, `ai_labels.dart`); open words
   (kind, theme, setting) and words outside a list as stored, in English for now. The family removes an AI tag with the
   chip's ✕ (the undo puts the AI's tags back); adding words is done with the family's own tags.
5. **Typing limits.** Texts take at most the lengths the scan asks for (what 40, descriptions 300, titles 60, setting
   150; names 40 as before); a field showing a longer AI value allows that length, so nothing is cut.

No storage format changed. Not shown: the review's "found by the AI" mark on saved figures (plan ai-cut-assist keeps
it in the review only, so the pager can't know it).

## Amendment: stage sets (plan stage-set-drafts, 2026-12-17)
Plan [stage-set-drafts](../../plans/m3-ai-scan-6-stage-set-drafts.md) uses the scan for stage sets and adds a second,
smaller request owned by `stories`:
1. **Drafts.** The last page of "Check the AI's results" offers "Make a stage set from these" (one picture: "Make a
   stage set"). It opens the existing "stage set from an image" flow (no second flow): per image the figures whose
   default role isn't `fixed` are taken out already (a hint says the AI chose them; the family changes the choice as
   before), the title and setting come from the first analysed picture's stage set title and setting (the family's
   values win, as they are read from the applied description). A switch "One stage set per photo" saves one stage set
   per picture at once instead. `stories` reads this through `drawings`' barrel (`drawingMetadata`, `figures`); the
   wiring is a callback the app passes in, so `drawings` doesn't depend on `stories`.
2. **Start sizes.** A figure placed from the editor's chooser starts at a height from its size class (tiny 0.12, small
   0.22, medium 0.35, large 0.55, huge 0.8 of the stage height; `start_size.dart`, stories domain), clamped to its
   role's scale range; without a size class it starts at 1 as before.
3. **Describing a stage set.** "Let the AI describe this stage set" (`StageSetAnalyzer` port in `stories/domain`, an
   adapter on the gateway in `stories/data/ai`) sends one request on the `vision` slot with its configured model and
   reasoning effort (the same shape as the scan: one image and structured JSON, so no other slot): one contact sheet
   (each scene painted with all its placed figures, numbered, laid out in 1, 2 or 3 columns, long side 1,536 px, JPEG)
   and a text part with the number of scenes, the ways between them and per placed figure its name, stage role and
   what the scan said about it (what it is, its description, its tags). The text part stays under 16,000 characters
   (figure descriptions are left out first, then the last figures): a bound on what is sent, not a cut of the answer.
   The answer (same portable schema rules) has a description, tags in the drawing-level categories (theme, setting,
   style, mood, technique; fixed lists as enums, English), a title and a setting; it is kept whole (extras included).
4. **Applying and undo.** Stored in a new table `stage_set_descriptions` (schema 2 of `stories.sqlite`, additive; the
   stage set format and the `.story` format don't change): the description, the whole analysis, when, the model, what
   was applied. The title and setting are filled when empty or still the previous analysis's value and not marked as
   the family's; the description and tags unless the family set them. The editor shows them in the same `FieldRow`s
   (moved to `lib/core/widgets/`) with an undo while a field still holds the AI's value; an undo or edit is marked as
   the family's. Send notice, consent, failure messages (the daily limit included), the "described" mark and "describe
   again?" follow the scan's.
5. **Limits.** Stage set titles and placed figure names may be up to 1,000 characters when they come from the AI
   (stored limit; nothing is cut), the setting up to 1,000; typing stays at 40 and 500 unless the value shown is
   longer.

## Amendment: finding parts (plan figure-parts, 2026-12-17)
Plan [figure-parts](../../plans/m3-ai-scan-7-figure-parts.md) turns the parts request into an action, after the
owner's go (2026-12-16: "only by explicit request per figure or set of figures", the parts are suggestions, nothing
under about 200 px is sent, re-measured on the cut-out on white):
1. **Where.** The figure fields (figure sheet, the AI results' figure pages) get a parts row: "Find parts (AI)", or
   "Find again" in the row's menu; an image's menu gets "Find parts of figures", which opens the existing
   `DrawingFigureChooser` with the actors big enough chosen at first. Never after a scan, never in the background.
2. **What goes out.** One request per figure: the stored sprite, laid on white and scaled to 768 px by the analyzer
   (`PartsInput` built from `spriteBytes`), with its name and "what"; nothing else of the drawing. A figure under
   `AnalysisLimits.minPartsLongSide` (200 px on its long side in the straightened drawing) or a plate is not sent; the
   row says it is too small. Send notice with the estimate, consent, progress rows, "Try again", "Stop" and the
   failure messages are the scan's.
3. **Record and apply** (`drawings.sqlite` schema 10, additive): `figure_part_analyses`, one row per figure (when,
   model, parts format version, language, the AI's parts with their extras, the parts before). `applyParts` stores the
   record and replaces the description's `parts` as the AI's in one transaction (other description fields kept). The
   run is always asked for, so it replaces parts the family edited; the question says how many chosen figures already
   have parts.
4. **Undo and edits.** The parts list is one field under the rule of the third amendment: undo shows while the parts
   are still the AI's answer and differ from before, and writes the parts before as the family's. Removing a part (✕
   on its chip; its children move to its parent) is a family edit. A second run keeps as "before" the parts from
   before the AI while they still are the previous run's answer, the same rule the description fields now follow
   after a second analysis (fix in this plan: an undo never lands on an earlier AI value).
5. **Display.** Chips with the labels (tooltip: summary, link and what it hangs on) above the sprite with each part's
   box, attach point and a line to its parent (`PartsOverlay`); a chip tap highlights its part. The overlay has its own
   sprite in the row, because the sheet's and the pager's sprites above belong to other widgets.

Also fixed in this plan (found by the review of plan ai-results-review): the family's description writes, like the
AI's, leave a description a newer version wrote as it is and fail; a failed write puts back only its own field.

## Consequences
- Plans 3–7 build on typed results; the review (plan 5) shows the extras and lets the family correct every field;
  the codec that stores the scan (plan 3) keeps the English tag ids and words, and the display translates the fixed
  lists through the ARB files.
- A provider that tightens or loosens schema support needs no change as long as it accepts the subset; a model with
  another box convention needs one map entry.
- Free models come and go: `meta/muse-ember-1.1:free` lost its endpoints on 2026-12-16, the day it was chosen as
  default (a 404 "unavailable for free", mapped to `AiModelUnsupported`, so a parent who chose it is asked to choose
  another model). The default is therefore a paid model; a recommended model missing from the live list is simply
  not shown. The default is a one-line configuration change; the owner decides it.
- The free models' daily limit (50 requests, 1,000 with 10 USD of credits bought) is told apart from the per-minute
  limit and shown with its reset time and the way out (`ai_access`, `rateLimitMessage`).
- `drawings` grows (about 1,400 lines for the contract and its parser); the split question is on the M4 list (TASKS.md).

## Alternatives
- **Length and count limits in the schema:** rejected; Anthropic refuses the request, Gemini ignores them.
- **Dropping or cutting what is out of bounds:** rejected by the owner (2026-12-15); the store's limits are set with
  a safe margin instead.
- **Tags in the app language, or in both languages:** rejected (2026-12-16); English ids keep the tags comparable
  across languages and the answer short; the app translates the fixed lists.
- **Masks or polygons from the AI:** rejected (2026-12-15): rough boxes seed the local cut (plan 4).
- **Parts in the main scan:** rejected (2026-12-15/16): a separate request on demand.

## Note: where the code lives (2026-12-17, plan drawings-inner-parts)
`drawings` now has enforced parts. The request side (the `DrawingAnalyzer` port, its adapter, the runs and the results
pager) is the part `ai_scan`; the scan's results, the scan and parts records and the rule whose value wins
(`library/domain/apply_rules.dart`, pure functions the store calls in its transaction; review A2) are the part
`library`; the cut assist is the part `review`. The decisions above are unchanged.

## Note: the stage set title and setting are suggestions (2026-12-19, plan script-format-change, review A14)
The scan's "stage set title" and "setting" are part of the drawing's description (`drawings`): what the AI suggests
for a stage set made from this picture. `stories` copies them once into a stage set draft (and fills an empty or
unchanged title and setting from a stage set description); after that the stage set's own title and setting are the
only source of truth, and a later scan of the drawing never changes a stage set. Nobody reads them back from the
drawing to show or play a stage set.

## Note: the cut assist cuts with an on-device model (2026-12-19, plan cut-out-fix)
When the build carries the cut-out model, the cut assist cuts the open findings with a box with EfficientSAM-S on the
device instead of the steps of its amendment above, and without the model those steps run with a repair after them
([ADR-0025](0025-cut-assist-on-device-model.md)). The scan contract, the record and matching are unchanged.

## Amendment: the scan's steps are use cases (2026-12-20, plan chain-use-cases)
Following ADR-0002's use case rule (amendment of 2026-12-20; review D1), each step of the scan runs as a use case in
the `domain/` of the part that owns it, plain Dart with its ports as constructor arguments and typed results, without
a `BuildContext`, a `Navigator`, a widget or a `Ref`:
1. **Straightening a photo** (`scanning/domain/straighten_photo_use_case.dart`, `StraightenPhoto`): the paper found
   (`findPaper`), straightened and stored (`store`), or both for one picked photo (`call`: `Straightened`,
   `PaperNotFound`, `PhotoUnreadable`; the photo is discarded in every case). `ScanSession` keeps the queue, back and
   skip and calls it for its find and save steps.
2. **The AI scan of one drawing** (`ai_scan/domain/analyze_drawing_use_case.dart`, `AnalyzeDrawing`): the cost
   (`estimate`) and the scan (`call`: checked that the answer can be stored, sent, stored and applied the moment it
   arrives; `Analysed` or `AnalyzeFailed` with the `AnalysisFailure`). `AiScanRun` keeps the list, stop and "try
   again" and calls it per picture. Consent and the cost gate stay with the caller (`ensureAiSend`).
3. **Figure proposals and their save** (`review/domain/figure_proposals_use_case.dart`, `FigureProposals`): the drawing
   prepared, its saved figures at the working size, fresh proposals (the segmenter's candidates, those already there
   left out, the cut assist with the stored scan and the on-device model, its fallback; cancellable: `cancelled`
   reaches the model's run) and the save (cut out, stored, the AI's values applied, the background plate refreshed).
   `ReviewController` keeps the editing session, the tools and the notes. `ReviewMode` moved to this file.

The part map is unchanged (`scanning → library, ai_scan, review`; `review → library, ai_scan`; `ai_scan → library`), so
the chain "find the figures in a photo" is composed one level up, in `scanning`, by plan
[one-tap-story](../../plans/m4-one-tap-story-2-one-tap-story.md), which also exports it from `drawings.dart`. The
providers that build the use cases live in each part's `presentation/`. The scan contract, the record and its rules are
unchanged.

## Amendment: the chain "find the figures in a photo" and the family's words (2026-12-20, plan [one-tap-story](../../plans/m4-one-tap-story-2-one-tap-story.md))
1. **The chain** (`scanning/domain/find_figures_use_case.dart`, the port `FindFigures`, `FindFiguresChain`, exported
   from `drawings.dart` with `findFiguresProvider`): `straighten(photo, {corners})` (the photo kept, so a caller can
   open the crop step after `PaperNotFound`; the scan's own `askPaperCorners` is exported for that), `estimate(drawings,
   {hint, language})` (the scans' summed upper estimate) and `run(drawing, {analyze, hint, language, save})` →
   `FindFiguresRun`: progress `Analysing`, `Analysed`, `AnalysisFailed` (the run goes on without the AI), `Cutting`,
   then one end, `FiguresSaved`, `FiguresFound` (without `save`), `FindFailed` or `FindStopped`; `cancel()` ends after
   the running step (a sent scan is waited for and stored). It composes the three use cases above; the proposals are
   saved in "Cut more" mode (figures already saved stay). Consent and the cost gate stay with the caller.
2. **The family's words as the scan's hint:** `AnalysisInput.hint` (trimmed, blank means none, at most 1000
   characters) goes as a text part after the picture; the instructions say to take a name or role the family clearly
   gives for a drawn figure and never to add a figure that isn't drawn. The hint is input only: the scan record and
   its format are unchanged.
3. **The manual path uses the chain's flow:** at the end of a scan one "Find figures" runs the AI scan first when an
   account is connected and the switch "With the AI" is on (default on, remembered on the device), then the review
   cuts with the AI's boxes; "Stage set from an image" offers "Find the figures" on a picture without cut-outs.
4. **What the app doesn't use yet** (ADR-0026, rule 4): `ai_scan/domain/scan_unknowns.dart` lists a stored answer's
   extras and unknown tag categories; the picture's AI results show a short note that lists them on a tap.

## Amendment: the mouth, and parts in the one-tap chain (2026-12-21, plan [mouths](../../plans/m4-one-tap-story-6-mouths.md))
1. **The mouth is part of the parts answer** (parts format 2; owner, 2026-12-20: "the mouth is part of the parts
   request"): beside `parts` the answer has `mouth`, the smallest box around the figure's drawn mouth (a mouth, a beak,
   a snout's mouth) in the image's 0..1, `[]` when none is drawn; never a guess where one would be. It is read like a
   part's box (clamped, the value as written kept in the extras) into `FigureParts.mouth` and stored in the parts
   record (version 2: `mouth` in the result and in "before") and in the figure's description (version 3:
   `FigureDescription.mouth`, under the parts field, so the parts' undo and the family's edits carry it). Old records
   read as "no mouth". Both records keep unknown keys and read a newer version as far as they understand it, but never
   rewrite it (ADR-0026). The parts overlay shows the mouth as a dark box with a "Mouth" chip that removes it (undo as
   for a part). Setting a mouth by hand waits for an improved figure editor (`TASKS.md`).
2. **Parts in the one-tap chain:** the chain (amendment above) asks, after the save, for the parts and mouth of every
   saved figure that isn't `fixed` and is large enough (`canFindParts`, the roles read back after the scan applied
   them), as the family's one-tap request for everything (owner, 2026-12-20: "ask for the mouths for all figures").
   The step is the use case `FindParts` (`ai_scan/domain/find_parts_use_case.dart`), which "Find parts of figures"
   uses too; progress `FindingParts(n)` and `PartsFound(found, failed, skipped, spentUsd)`; a failed request leaves
   those figures without parts and the run goes on; Stop ends after the running request. The normal scan and the
   manual "Find figures" still never ask parts.
3. **One request per drawing for the chain** (Decision 10, chosen by the live check, `docs/evaluations/ai-scan.md`,
   "Parts: the mouth"): the straightened picture as the scan sends it, with the actors' boxes (0..1 of the picture),
   names and "what" as text, at most eight actors per request (`drawingPartsActors`); the answer has per listed actor
   its parts and mouth in the picture's fractions, mapped on the device into each figure's own image and stored
   exactly like a per-figure answer (a value outside the figure is clamped, the picture's value kept in the extras;
   entries for unknown numbers and other fields kept under `drawingAnswer`). It was as good as per figure (mouths found
   and missed, parts per figure, valid answers) for fewer requests and less cost. "Find parts of figures" keeps one
   request per figure. `PartsAsking` and `oneTapPartsAsking` name the choice.
4. **Cost:** the one-tap gate's estimate adds per picture the bound of the parts requests for twelve actors
   (`partsBoundActors`; the six real photos have 1 to 6); the run hands each picture's chain what is left of the
   pictures' bound, so more actors are still asked while the actual spend stays within the amount the parent agreed
   to; actors past it are left without parts and the progress row says so.
5. **On stage** (`theater`, see its module page, "Talking"): the mouth reaches the theater only through
   `TheaterImages` (`FigureImage.mouth`, the theater's own `SpriteBox`), and a figure without one wobbles a little
   while it speaks.

## Amendment: asking the AI again for one figure (2026-12-21, plan [ask-the-ai-again](../../plans/m4-one-tap-story-7-ask-the-ai-again.md))
1. **The assessment request:** after the family changed a figure (its cut, its name, its parts), "Ask the AI again"
   sends that one figure, never the drawing: its sprite on white as the parts request sends it (long side ≤ 768 px,
   `canAssessFigure` = the parts' 200 px rule) with its current name and, only when the family set it, its "what" as
   text (`partsFigureText`; the live check showed that the model repeats a "what" it is sent word for word, 26 of 26,
   and looks again without it, `docs/evaluations/ai-scan.md`, "Asking again for one figure"), on the
   `vision` slot, behind the send notice, the parent's consent and the cost gate; each send is the family's tap, never
   automatic after an edit. The answer asks the scan's figure fields word for word (`scanFigureProperties`,
   `figureFieldLines`, shared with the scan request) without `box` (the cut is the family's) and `colours` (measured
   on the device): name, default role, makes sounds, view and heading, size class, what, description and tags. A
   `box` or `colours` sent anyway and every unknown key stay in the answer's extras, are never applied and are counted
   in the AI results' note on unknown elements (ADR-0026). An answer with none of the asked fields is invalid output.
   The instructions ask to keep a name the family sent, written the same way.
2. **Its own record, latest per figure:** `figure_assessments` in `drawings.sqlite` (schema 12, additive), one row per
   figure (deleted with it): the assessment (format version, model, cost, language, the finding) and what it changed
   (the scan record's "applied" form for one figure, record version 1). The drawing's scan record is unchanged (it is
   per drawing and matched by boxes). Unknown fields are kept and written back; a newer record is read as far as
   understood and never replaced (the send is refused before it costs anything).
3. **Applied under the scan's rule:** `applyAssessment` is `applyFinding` with the assessment's one finding: the
   family's values win, the AI's earlier values are replaced. The undo and the next apply use the newer of the drawing's
   scan entry and the figure's assessment (`latestApplied`), and the scan's own apply uses it too, so after any order
   of scans and assessments an undo goes back to the value from before the AI first changed the field. A review save
   (which replaces a drawing's figure rows) writes the kept figures' records back; when the review later matches an
   assessed figure to an open finding of the drawing's scan (`applyAnalysisTo`), the scan entry takes the assessment's
   "before" along and the assessment record is dropped (unless a newer version wrote it), as the scan record has no
   time per entry.
4. **The use case and where it is offered:** `ReassessFigure` (`ai_scan/domain/reassess_figure_use_case.dart`)
   re-reads the figure, sends, stores and applies, and counts the changed fields; `askAgainWithAi` (presentation) runs
   it for one or more figures with the parts run's question, progress, Stop, Retry and Settings. The action sits in
   `FigureFields`: on the AI results' figure page (next to "Put back into the background") and in the figure sheet of
   the library, for every cut-out figure large enough; the review's "saved" note offers it for the saved figures whose
   cut changed and that the AI found.

## Amendment: lights and glows (2026-12-22, plan [glow-tags](../../plans/m4-lighting-looks-2-glow-tags.md))
1. **Two more tag categories with fixed words** (shared `TagSet` in `resources`, ADR-0020): `light`, what kind of
   light a figure is (`sun`, `moon`, `star`, `lamp`, `candle`, `fire`, `window`, `rainbow`, `magic`, `other_light`),
   and `glow`, how it glows (`optional`: only when the story says so, and one colour hint of the looks spike: `warm`,
   `golden`, `white`, `silver`, `blue`, `green`, `pink`, `purple`, `red`, `changing`). Both are figure categories:
   the scan (format 3) and the per-figure assessment (format 2) ask them in the figure's tags line, word for word the
   same; "shining" is not asked (lighting spike). A figure without a light word doesn't glow by itself; the scan marks
   only what is obviously a light or magical, the rest is the writer's call (plans 3 and 6 of the batch).
2. **Sky bodies as figures:** a `LIGHTS:` paragraph, right before the family's words, asks that every drawn sun, moon
   and star (a group of small stars may be one) be a figure of its own, even a small one, with the role `fixed`, so the
   cut assist and the one-tap chain cut them and the automatic plate paints them out; the theater can then hide them by
   day or night (plan 5).
3. **Shown and edited like the other description tags:** in their own fields (`LightFields`, shared by the AI results
   and the figure sheet through `FigureFields`; the tags row no longer lists them), one light word and `optional` plus
   one colour hint, with an undo and redo per row of only that row's words; an edit is the family's edit of the tags
   field, so the AI never overwrites it (rescan, "Ask the AI again").
4. **The scan record at version 3 under ADR-0026:** unknown keys are kept on every object the codec reads (the record,
   the drawing's findings, each finding, the applied record, each applied figure and its field changes) and written back;
   an unknown word of a closed list in a finding (role, size class, colour, view) reads as unknown and is kept as stored
   under its own key, written back there; a newer record reads as far as understood and is never rewritten (a new scan is refused before it costs
   anything, `applyAnalysisTo` leaves it alone, "back to the background" only deletes the figure); only a broken value is rejected. A version 2 record reads as one
   without light words; the version rises when the record is written again. Value objects (a box, a point, an
   orientation, a before/after pair) stay closed. The description and the assessment record keep their versions: they
   store tags as `{category id: [words]}`, and an older app keeps an unknown category in `extra`.
5. **The plate's lights:** `FigureCatalog.lights(drawing)` gives the light findings that no cut figure of the drawing
   matches (`plateLights`, the scan's own matching) and that doesn't lie mostly (80 % of its box) inside a cut figure's
   box: box, kind (the first light word) and glow words. A light cut as a figure, or as part of one (joined by the cut
   assist), leaves the plate; one put back into the background is on it again. No new table or column (schema 13).
