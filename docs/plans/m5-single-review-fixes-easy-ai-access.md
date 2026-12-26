---
type: Plan
title: "M5 · Single plan · Review fixes \"Easy AI access & content safety\""
description: "The fixes of the architecture review of the batch 'Easy AI access & content safety' that the owner placed in one single plan (2026-12-26: '4. till 6. as recommended'): G1, the stage's audience limits become a required argument below TheaterScreen, so the editor's still scene view and the stage preview fail closed (young children) like limitsFor and the gateway; G4, the gateway part's entry gets show lists and hands the other parts port-typed providers and a read-only model catalogue instead of its data classes and the raw provider; G5, the AI settings screen split into its cards and a rule that the gateway's next policy is its own class; G6, the F-Droid closure guard reads the store-only parts from architecture-rules.json and two unused part edges go; G3, story_request.dart split under its cap and the new size mark of about 9,000 lines for stories/writing with translation as the next cut; G10, one docs pass. 0 USD, no format change."
tags: [plan, review-fixes, ai_access, theater, stories, editor, content-safety, fdroid, docs, m5]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-26T12:00:00Z }
contract_version: 3
plan_id: review-fixes-easy-ai-access
milestone: M5
batch: "Single plan"
revision: 1
mode: detailed
baseline: 1e7a2e2a
---
# M5 · Single plan · Review fixes "Easy AI access & content safety"

Ticket: none. TASKS.md, M5: "Review fixes 'Easy AI access & content safety'". Source: the
[architecture review](../evaluations/architecture-review-easy-ai-access-content-safety.md) of the batch (PR #214,
findings G1–G10).

**Approval of the scope:** the owner, 2026-12-26. The coordinator asked: "Plan the review-fix single plan now? It
covers G1, G4, G5, G6, G10 and the oversized file from G3"; for G3: "raise the mark to about 9,000 lines, split off
translation next"; G7 and G8 "with the next key-service change". The owner answered **"4. till 6. as recommended"**.
G2 is plan 1 of the batch "Lights & stage" (PR #216), G9 goes into the revision of "Themes & design" plan 7 (PR #200);
neither is in this plan. This plan's own decisions (the table below) wait for the owner's approval of revision 1.

Mode **detailed**: one content-safety rule changes its default (G1), a public widget of the `theater` barrel gets a
required parameter (`SceneStartView.audience`, consumer `editor`), and the internal interface between the parts of
`ai_access` narrows (G4). No new module, part or module dependency, no data moving, no persisted format change, no
new package. **Size: M** (7 tasks, about a day). **Budget: 0 USD** (no AI call).

**When and where:** right after the single plan [lights-quick-wins](m5-single-lights-quick-wins.md) has merged and
before the batch "Lights & stage" (PR #216) starts; in any case before "Themes & design" plans 12 (the editor) and 13
(the settings), which restyle the screens this plan touches. Worktree `../kritzel-theater-next` (free once the quick
wins are closed; else a fresh one from `origin/main`), branch `feat/review-fixes-easy-ai-access` from `origin/main`
**after** the quick wins' merge.

## Outcome and scope
1. **G1, fail closed on every stage entry.** Wherever the stage resolves a look, the audience limits are a required
   argument (no default). The story editor's still scene view plays a `child` story's scary variants gentle (today it
   plays them as written), a `teen` or `adult` story as written, and a story with an audience this version doesn't
   know gentle, exactly as `limitsFor` and `TheaterScreen` already do. The settings' stage preview plays for young
   children. A stage whose looks were never set up holds the young children's limits.
2. **G4, the gateway keeps its insides.** `ai_access/gateway/gateway.dart` exports its presentation files with `show`
   lists. The other parts of `ai_access` (`settings`, `kritzel_ai`, `purchases`) get no provider typed by a `data/`
   class and no way to the raw `AiProvider` (whose `send` skips consent, the language check, the limits and the cost
   gate); they read port-typed providers and a read-only model catalogue. No behaviour change.
3. **G5, small cards.** `settings/presentation/ai_settings_screen.dart` (923 lines) becomes the screen's column plus
   one file per card. The module page records the rule that the gateway's next policy comes as its own class.
4. **G6, one list of store-only parts.** `test/architecture/fdroid_closure_test.dart` builds its store-only pattern
   from `storeEntry` and `storeParts` in `architecture-rules.json`; `parts.ai_access` loses `kritzel_ai → safety` and
   `purchases → gateway`, which no code uses.
5. **G3.** `stories/writing/domain/story_request.dart` (859 lines) goes under writer-looks' cap of 750 by a pure move;
   architecture §11 and `docs/modules/stories.md` record the new mark of about 9,000 lines for `stories/writing`, with
   a part `translation` as the named next cut.
6. **G10.** The docs agree with the code (list in T6).

**Non-goals:** G2 (the part `lighting`, "Lights & stage" plan 1), G7 and G8 (with the next key-service change; a
TASKS.md line), G9 ("Themes & design" plan 7), the cut of `translation` itself, any restyling of the AI settings
(plan 13 of "Themes & design"), any change to the writer's prompt text (the story quality round later may rebuild
the prompt building; this plan's split is a move only), the theater's lighting files beyond G1's arguments.

## Repository and architecture
All paths from the repository root; commands run there (`export PATH=…` from `CLAUDE.local.md` for Flutter). Baseline
`1e7a2e2a`. Modules touched: `theater` (parts `looks`, `stage`), `editor`, `ai_access` (parts `gateway`, `settings`,
`kritzel_ai`), `stories` (part `writing`), plus `test/architecture/`, `architecture-rules.json`, `tool/story_player/`
and docs. Allowed dependencies are unchanged (`python3 scripts/check_boundaries.py`).

### Overlap with lights-quick-wins (adapt to what it delivered)
The quick wins (branch `feat/lights-quick-wins`, in progress at the time of writing) change
`stage/presentation/theater_game.dart` (the opening mask, `_restAt`; about 1,256 lines on its branch, over rule (1)'s
1,250 of review "Lighting & looks" F6), `scene_start_view.dart` (the drag ends inside the picture),
`scene_look_layer.dart` (one line), `theater_screen.dart` (black letterbox), the lighting files and the docs
(`docs/modules/theater.md`, `architecture.md`, `TASKS.md`, `docs/log.md`). This plan:
- starts from `main` after their merge and re-reads these files; G1 only changes signatures and call sites, so it
  takes whatever the quick wins left (line numbers in this plan are the baseline's);
- adds no line to `theater_game.dart` (removing the default makes the signature no longer, not shorter). If the file
  is over about 1,250 lines after the quick wins, the executor records the number in the execution notes and the PR
  and leaves the cut to "Lights & stage" plan 1 (it moves the lighting wiring out);
- re-greps every caller of `useLooks`, `SceneLookLayer.use`, `resolveSceneLook` and `stepVariant` (the quick wins may
  add lab or test callers) and gives each an explicit argument;
- re-measures the sizes for §11 on the merged `main` (T6), not from the review's numbers.

### G1: the limits as built and as they become
Today `limitsFor(StoryAudience)` (`theater/effects/domain/audience_limits.dart`) is the rule: `teen` and `adult` →
`AudienceLimits.asWritten`, `child` and every unknown id → `AudienceLimits.youngChildren`. `TheaterScreen` (default
audience `child`) passes `limitsFor(widget.audience)`; below it the default is `asWritten`:
`resolveSceneLook(..., limits = asWritten)` and `stepVariant(..., {limits = asWritten})`
(`looks/domain/resolve_scene_look.dart:44`, `:176`), `SceneLookLayer._limits = asWritten` and `use(..., limits =
asWritten)` (`stage/presentation/scene_look_layer.dart:75`, `:125`), `TheaterGame.useLooks(..., limits = asWritten)`
(`theater_game.dart:283`). `SceneStartView` (`scene_start_view.dart:202`) and `StagePreview` (`stage_preview.dart:107`,
`:149`) call `useLooks` without limits; `tool/story_player/effect_ids_lab.dart:84` too.

Binding after this plan:
```dart
// looks/domain/resolve_scene_look.dart
StageLook resolveSceneLook(SceneLook scene, {..., required AudienceLimits limits});
LookDefinition? stepVariant(LookCatalog catalog, StageLook look, String renderer, LookId? chosen,
    {required AudienceLimits limits});

// stage/presentation/scene_look_layer.dart
AudienceLimits _limits = AudienceLimits.youngChildren; // until use(): the safe side
void use(LookCatalog catalog, {bool weatherLooks = true, required AudienceLimits limits, double fadeSeconds = 0.6});

// stage/presentation/theater_game.dart
void useLooks(LookCatalog catalog, {bool weatherLooks = true, required AudienceLimits limits});

// stage/presentation/scene_start_view.dart (exported by the theater barrel)
const SceneStartView({..., required this.audience, ...});
final StoryAudience audience; // the story's; the view calls useLooks(..., limits: limitsFor(audience))
```
- `StagePreview` passes `AudienceLimits.youngChildren` on both calls (Decision 2); it has no story.
- `TheaterScreen` keeps its default audience `StoryAudience.child` (already the safe side) and its `limitsFor` call.
- The editor (`lib/features/editor/presentation/story_editor_screen.dart`, `_stageView`, the `SceneStartView` at
  about line 424) passes `audience: _c.story?.audience ?? StoryAudience.child` (`StoryEditorController.story` is the
  loaded `Story`, which carries `audience`).
- The developer lab `effect_ids_lab.dart` passes `AudienceLimits.asWritten` on purpose (it shows every variant as
  written; harness code, comment says so).
- Tests that call these functions pass explicit limits; a test that only needs "as before" passes `asWritten`.
- A `@visibleForTesting` getter for the limits in use (`SceneLookLayer.limits`, reached through `TheaterGame.looks`
  or a `TheaterGame` getter) is allowed so tests can read them where no scary variant is on stage.

### G4: the gateway part's entry
Today `gateway.dart` exports `presentation/ai_providers.dart` whole. Used across parts: `settings` reads
`aiProviderProvider.models()` and `.definition()` (`ai_settings_screen.dart:20`, `free_models.dart:13`),
`modelSettingsProvider` (`ModelSettings`: `defaultFor`, `chosenFor`, `recommendedFor`, `choose`,
`showUnmeasuredFree`, `setShowUnmeasuredFree`; `ai_settings_screen.dart:32`, `:807`, `free_models.dart:18`, `:23`),
`costGateStoreProvider.spentToday()` (`:371`) and `consentStoreProvider.hasCurrentConsent()` (`:499`); `kritzel_ai`
reads `consentStoreProvider.hasCurrentConsent()` (`kritzel_ai/presentation/kritzel_ai_access.dart:76`). The ports
`ConsentCheck`, `ModelChoice`, `KeyStore`, `AiProvider` live in `gateway/domain/ai_ports.dart`; about twenty test and
eval fakes implement `ModelChoice` with `modelFor` only.

Binding after this plan:
```dart
// gateway/domain/ai_ports.dart (new ports; existing ones unchanged)
/// What the AI settings read and change of the model per slot (ModelChoice stays the gateway's narrow port).
abstract interface class ModelPreferences implements ModelChoice {
  Future<String> defaultFor(AiModelSlot slot);
  Future<String?> chosenFor(AiModelSlot slot);
  Future<List<String>> recommendedFor(AiModelSlot slot);
  Future<void> choose(AiModelSlot slot, String? model);
  Future<bool> showUnmeasuredFree();
  Future<void> setShowUnmeasuredFree(bool show);
}
/// The chosen provider's definition and models, read-only (no key, no send).
abstract interface class AiModelCatalog {
  Future<AiProviderDefinition> definition();
  Future<List<AiModelInfo>> models();
}
abstract interface class AiProvider implements AiModelCatalog { ... } // members unchanged

// gateway/presentation/ai_providers.dart (new, exported)
final modelPreferencesProvider = Provider<ModelPreferences>((ref) => ref.watch(modelSettingsProvider));
final aiModelCatalogProvider = Provider<AiModelCatalog>((ref) => ref.watch(aiProviderProvider));
final consentCheckProvider = Provider<ConsentCheck>((ref) => ref.watch(consentStoreProvider));
final aiSpentTodayProvider = FutureProvider.autoDispose<double>(...); // moved from the settings screen
```
- `ModelSettings implements ModelPreferences` (signatures as they are; adjust the port to the class if one differs).
- `gateway.dart`: every `export 'presentation/…'` carries a `show` list. `ai_providers.dart` shows the notifiers and
  providers the other parts and the barrel use (`aiWayProvider`, `aiAllowanceInUseProvider`,
  `aiSubscriptionOfferedProvider`, `aiGatewayProvider`, `currentAudienceProvider`, `aiCostGateProvider`,
  `aiConnectionProvider`, `aiAccountConnectedProvider`, `aiNeedsSetUpProvider`, `aiConsentProvider`, the four new ones,
  and whatever else the compiler shows a part needs, if it is not typed by a `data/` class) and **not**
  `providerSettingsProvider`, `aiProviderProvider`, `keyStoreProvider`, `modelSettingsProvider`,
  `consentStoreProvider`, `costGateStoreProvider`, `audiencePrefsProvider`, `inAppBrowserProvider`,
  `mailDraftsProvider`, `aiConnectionServiceProvider`. The domain exports stay as they are (the part's model).
- These internal providers stay where they are with their types, so `PolicyGateway`'s wiring and every test override
  (tests import `gateway/presentation/ai_providers.dart` directly) keep working.
- `settings` and `kritzel_ai` switch to the new providers; the module barrel `ai_access.dart` is unchanged.
- A guard test `test/architecture/gateway_entry_test.dart` (new): every `export 'presentation/…'` in `gateway.dart`
  has a `show` list, and no `show` list names `aiProviderProvider`, `keyStoreProvider` or a provider whose name ends
  in `StoreProvider` or `PrefsProvider`. (The checker sees only import paths; this pins the entry.)

### G5: the settings screen's cards
Today `ai_settings_screen.dart` holds `aiModelsProvider`, `SlotModel`, `aiSlotModelProvider`, `AiSettingsScreen`
(the column, lines 46–112), the button styles, `_WayCard`, `_ConnectionCard`, `_ConsentCard`,
`aiSpentTodayProvider` and `_CostGateCard`, `formatUsd`, `_callbackPage`, `failureMessage`, `_show`,
`_PasteKeyDialog`, `_typicalPrice`, `_slotTitle`, `_slotHint`, `_SlotTile`, `_ModelPicker`. After the split, all in
`lib/features/ai_access/settings/presentation/`:
- `ai_settings_screen.dart`: `AiSettingsScreen` only (the column that places the cards, as today), about 100 lines;
- `way_card.dart`, `connection_card.dart` (with the paste-key dialog and the login callback page),
  `consent_card.dart`, `cost_gate_card.dart`, `model_slot_tile.dart` (the slot tile, the model picker, the slot
  texts, `aiModelsProvider`, `SlotModel`, `aiSlotModelProvider`), `settings_common.dart` (button styles,
  `formatUsd`, `failureMessage`, the snack bar helper, `askForConsentAfterConnecting`). Names are the executor's call;
  the rule is one card per file, each under about 300 lines, shared helpers in one file.
- The classes may become public inside the part (the part entry `settings.dart` and the barrel keep exporting only
  what they export today). Widgets, keys, texts and behaviour are unchanged, so plan 13 of "Themes & design"
  (whose T1 converts `settings/presentation/**`) restyles small files instead of one large one. No visual change.
- Tests that import `ai_settings_screen.dart` for `aiModelsProvider` or `formatUsd` import the new file.

### G6: one list of store-only parts
`storeOnly` in `fdroid_closure_test.dart:44-45` becomes a value built from `architecture-rules.json` (read with
`dart:convert` from the repository root, as the test already reads files): the store entry pattern from `storeEntry`
(`{module}_store.dart` → `^features/([a-z_]+)/\1_store\.dart$`) and one alternative per module and part of
`storeParts` (`^features/ai_access/(kritzel_ai|purchases)/`). The test's self-tests (`group('the guard finds', …)`)
keep passing; one more case: a made-up `storeParts` entry is matched. `architecture-rules.json`: `kritzel_ai:
[gateway]`, `purchases: [kritzel_ai]` (verify first that no file in those parts imports `safety` or `gateway`; G4 may
not add such an import: `kritzel_ai` reaches the consent through `gateway.dart`, which it already imports).

### G3: `story_request.dart`
The input text's rendering (`_describe`, `describeWish`, `figuresTakenFromBackground` if it belongs to the text,
`describeLights`, `_lightText`, `lightKindWord` and the helpers `_num`, `_quote`, `_languageName`,
`_drawnTechniques`, `_drawingFacts`; baseline lines about 566–859) moves to `writing/domain/story_request_text.dart`
as a `part of 'story_request.dart'` (Decision 5), so private names, importers and the barrel's `show` list stay as
they are. `story_request.dart` keeps the request types, the labelled texts and `buildStoryRequest` (about 570
lines). Pure move: no text of the prompt changes.

```mermaid
flowchart LR
  subgraph theater_["theater"]
    screen["TheaterScreen (unchanged: limitsFor, default child)"]
    ssv["SceneStartView (changed: required audience)"]
    preview["StagePreview (changed: youngChildren)"]
    game["TheaterGame.useLooks (changed: limits required)"]
    layer["SceneLookLayer (changed: limits required, starts youngChildren)"]
    resolve["resolveSceneLook, stepVariant (changed: limits required)"]
  end
  editor["editor: story editor (changed: passes the story's audience)"] --> ssv
  screen --> game
  ssv --> game
  preview --> game
  game --> layer --> resolve
  subgraph ai_["ai_access"]
    gw["gateway.dart (changed: show lists, port-typed providers, AiModelCatalog, ModelPreferences)"]
    settings["settings (changed: cards in own files, reads the ports)"]
    kai["kritzel_ai (changed: consentCheckProvider)"]
    purch["purchases (unchanged)"]
  end
  settings --> gw
  kai --> gw
  purch --> kai
  rules["architecture-rules.json (changed: 2 part edges dropped) read by fdroid_closure_test (changed)"]
```

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | What the editor's still view passes | The story's `StoryAudience` (`required`), the view calls `limitsFor` | The rule stays in `theater` where it is decided; the editor only knows the story. Rejected: an `AudienceLimits` parameter (the editor would choose limits itself and could pick `asWritten`) | review G1 |
| 2 | What the stage preview plays | `AudienceLimits.youngChildren`, explicit | No story, and `theater` can't read the AI audience setting (`ai_access` is not a dependency of `theater`); the safe side matches a show without a story. Rejected: `asWritten` (the review's other option; it would show a child something it wouldn't see in a show) | review G1, architecture rules |
| 3 | `TheaterScreen`'s own default | Stays `StoryAudience.child` | Already the safe side; the owner's scope is "below `TheaterScreen`". Making it required would touch every show builder for nothing | review G1 |
| 4 | How settings reads the model choice | A new port `ModelPreferences implements ModelChoice`; `ModelChoice` unchanged | The gateway needs only `modelFor`; about twenty test and eval fakes implement `ModelChoice` and would break if it grew. Rejected: widening `ModelChoice` (the review's sketch); moving every store call into notifiers (more code, no gain for a no-behaviour-change fix) | review G4, repo |
| 5 | How `story_request.dart` is split | A `part` file for the input text's rendering | Keeps private helpers, imports and the barrel untouched; `part` is already used (`theater_probe.dart`); the story quality round may rebuild the prompt building, so the cut stays cheap to undo. Rejected: a separate library (circular import or many names made public) | review G3, brief |
| 6 | Guard for G4 | A source test on `gateway.dart`'s `show` lists | The boundary checker sees import paths, not provider types; the test pins the narrowed entry cheaply | review G4 |
| 7 | G5's policy rule | A rule on the module page, no code | The owner placed only the rule; `PolicyGateway` (539 lines) stays as it is | review G5, owner |

## Tasks
Each task ends with a commit on the branch (Conventional Commits, scopes `theater`, `editor`, `ai_access`, `stories`,
`docs`; no `Co-Authored-By`, no `Claude-Session` line) and a line in "Execution notes (nonbinding)". Adjacent tests,
`tool/story_player/` callers and generated l10n are in scope for every task.

### T1 — G1: the limits fail closed
- Behaviour: "G1: the limits as built and as they become".
- Paths: `lib/features/theater/looks/domain/resolve_scene_look.dart`, `stage/presentation/scene_look_layer.dart`,
  `theater_game.dart`, `scene_start_view.dart`, `stage_preview.dart`, `lib/features/editor/presentation/
  story_editor_screen.dart`, `tool/story_player/effect_ids_lab.dart`; tests: `test/features/theater/looks/
  resolve_scene_look_test.dart`, `test/features/theater/stage/scene_start_view_test.dart`, `scene_looks_test.dart`,
  `scene_looks_screen_test.dart`, `stage_shadows_test.dart`, `stage_lights_test.dart`, `test/features/theater/
  performance/stage_preview_test.dart`, `test/features/editor/story_editor_stage_test.dart` and any other caller the
  analyzer names.
- Tests, one per stage entry: `SceneStartView` with a storm scene that asks for a scary variant (`lightning.diagonal`
  or `clouds.storm` from `assets/theater/looks/variants.json`): `child` → its gentle one, `adult` → as written, an
  unknown id (`StoryAudience('someone-new')` or however the open id is built) → gentle; `StagePreview` holds the young
  children's limits; the editor passes the loaded story's audience (a `teen` story's view gets `teen`); a
  `SceneLookLayer` before `use` holds `youngChildren`; `TheaterScreen`'s existing tests in
  `scene_looks_screen_test.dart` stay green. The widget tests run at phone and tablet sizes, portrait and landscape,
  where the files already loop over sizes (`scene_start_view_test.dart`, `story_editor_stage_test.dart`); add the loop
  for the new cases if a file has none.
- Check: `flutter test test/features/theater test/features/editor` passes; `flutter analyze` clean.
- Stop if: a show path (story, stage set, Try on stage) changes its limits: only the still view, the preview and a
  never-set-up stage may change.

### T2 — G4: the gateway part's entry
- Behaviour: "G4: the gateway part's entry".
- Paths: `lib/features/ai_access/gateway/domain/ai_ports.dart`, `gateway/data/model_settings.dart`,
  `gateway/presentation/ai_providers.dart`, `gateway/gateway.dart`, `settings/presentation/ai_settings_screen.dart`,
  `free_models.dart`, `kritzel_ai/presentation/kritzel_ai_access.dart` and any other file of `settings`,
  `kritzel_ai` or `purchases` the analyzer names; `test/architecture/gateway_entry_test.dart` (new); tests under
  `test/features/ai_access/` whose imports or overrides need the new names (overrides of the internal providers stay).
- Tests: the guard; `ModelSettings` is a `ModelPreferences`; the settings' existing widget tests and
  `cost_gate_test.dart` unchanged in what they assert.
- Check: `flutter test test/features/ai_access test/architecture` passes; `python3 scripts/check_boundaries.py`
  0 violations; `flutter analyze` clean.
- Stop if: a part needs a capability only a `data/` class has and no port can give without a behaviour change; then
  record it and keep that one provider exported with a comment, never the raw `aiProviderProvider`.

### T3 — G5: the settings screen's cards
- Behaviour: "G5: the settings screen's cards". Prerequisite T2 (the cards read the new providers).
- Paths: `lib/features/ai_access/settings/presentation/*.dart` (new card files, the screen), `settings/settings.dart`
  only if an export moves; `test/features/ai_access/ai_settings_screen_test.dart`, `cost_gate_test.dart`,
  `consent_ui_test.dart` (imports).
- Tests: `ai_settings_screen_test.dart` passes unchanged in its expectations and covers phone and tablet sizes,
  portrait and landscape (add the size loop if it lacks one).
- Check: `flutter test test/features/ai_access` passes; `wc -l lib/features/ai_access/settings/presentation/*.dart`:
  no file over about 300 lines, the screen about 100.

### T4 — G6: one list of store-only parts
- Behaviour: "G6: one list of store-only parts".
- Paths: `test/architecture/fdroid_closure_test.dart`, `architecture-rules.json`.
- Check: `flutter test test/architecture/fdroid_closure_test.dart` passes; `python3 scripts/check_boundaries.py`
  (0 violations; the level-2 diagram of `ai_access` already draws only the code's edges) and
  `python3 scripts/check_boundaries.py --self-test` pass.

### T5 — G3: `story_request.dart` under its cap
- Behaviour: "G3: `story_request.dart`".
- Paths: `lib/features/stories/writing/domain/story_request.dart`, `story_request_text.dart` (new).
- Check: `wc -l` shows both under 750; `git diff --color-moved=zebra` shows moved blocks only; `flutter test
  test/features/stories tool/test_pack tool/sample_stories` passes (the request and prompt tests pin the text);
  `python3 scripts/check_boundaries.py` 0 violations.
- Stop if: the move would need a changed text or a new public name outside `writing`.

### T6 — G10 and the size marks: docs
- `docs/architecture/architecture.md`: §5's `ai_access` row (five parts: `safety`, `gateway`, `settings`, store-only
  `kritzel_ai` and `purchases`; owns also the audience setting, the fine words, the word lists, `kritzel_ai.json`
  and Kritzel AI's secure entries; interface also the language check's dialogs, "Report this", `AiAudience` and
  `AudienceRules`, `startAiAccess`); a line under the level-1 diagram that level 1 shows the app's blocks and the key
  service is the system's second deployable (§3, §7, [its page](../services/key-service.md)), drawn beside them for
  the arrow (G10 leaves the diagram's shape, the checker compares it); §11: the sizes re-measured on the merged `main`
  (hand-written lines, `*.g.dart`, `*.steps.dart` and `key_service_api/` left out, the review's method), the
  `theater` line's numbers (without deciding anything for `stage`: G2 is "Lights & stage" plan 1), a new `ai_access`
  line (parts and sizes, the generated client apart, G5's rule) and a line for `services/key_service`, and the
  `stories` paragraph: the new mark for `writing` of about 9,000 lines (owner, 2026-12-26), the part `translation`
  (→ `script`, `library`; about 590 lines) as the named next cut, taken when the mark is reached or when `sharing`
  starts.
- `docs/modules/stories.md`: the same mark and next cut where it states the mark (about line 358); the part's file
  list gains `story_request_text.dart`.
- `docs/modules/ai_access.md`: frontmatter description (both ways: the family's own key and Kritzel AI); "Depends on"
  (OpenRouter, the key service, the stores, App Attest and Play Integrity); the internal layout (the new ports, the
  port-typed providers, the card files, the guard); **the rule**: "The gateway's next policy (for example the image
  answer of B12) comes as its own class beside `_Run`, starting with the language check's walks
  (`language_check_run.dart`); `PolicyGateway` grows no further rules." (review G5); the level-2 diagram's labels if
  they name what moved.
- `docs/modules/theater.md` and `docs/modules/editor.md`: the limits are required below `TheaterScreen`; the still
  view takes the story's audience; the preview plays for young children.
- `CLAUDE.md`, "Project specifics": the Stack line gains `in_app_purchase` (store builds, `purchases`) and the key
  service's stack (TypeScript, Hono with `@hono/zod-openapi`, D1 on Cloudflare Workers); "Outside the modules" names
  `lib/main.dart`, `lib/main_fdroid.dart` + `lib/app/`; the `ai_access` parts line: `kritzel_ai` → `gateway`,
  `purchases` → `kritzel_ai` (G6).
- `TASKS.md`: this plan's line ticked; the follow-up of plan audience-setting (`SceneStartView` shows a `child`
  story's scary variants as written) ticked with this plan; the follow-up of plan script-format-v5 ("Write again"
  starts as `child`) closed as superseded by plan audience-setting's Decision 5 (`story_session.dart`, a new text
  records the audience it was written under); follow-ups found go under M5.
- `docs/log.md`, `docs/plans/index.md` (this plan's line updated to done).
- Then `document-with-okf` as an impact check on the branch's diff; apply what it finds.
- Check: `.venv/bin/python .claude/skills/validate/scripts/okf_validate.py docs` (conformant, no new warning);
  `python3 scripts/check_boundaries.py` (0 violations, the level-1 and level-2 diagrams match).

### T7 — Gates, flows and delivery
- Project gates, from the repository root: `flutter pub get`, `dart format --output=none --set-exit-if-changed lib
  test integration_test test_driver`, `flutter analyze`, `flutter test`, `python3 scripts/check_boundaries.py`,
  `python3 scripts/check_spdx.py`, `scripts/check_licenses.sh`, the OKF validator.
- Flows touched: the AI settings (`integration_test/ai_settings_test.dart`, `kritzel_ai_test.dart`), the editor's
  scene view (`manual_adjustment_test.dart`), the stage settings' preview (`stage_preview_test.dart`). Run them on the
  Android phone and tablet emulators if one is available (`--flavor play`, cold boot, animations off, as CLAUDE.md
  describes); CI's `platform` runs them on Android phone and tablet in any case. No native change, so no local iOS
  run; the nightly run covers iOS.
- Delivery (CLAUDE.md "Batch pipeline", single plan): push `feat/review-fixes-easy-ai-access`, PR from `pr-summary`
  with head-commit links, `/code-review` at medium effort with confirmed findings fixed (unfixed ones listed), CI green
  (`checks`, `platform`), merge with a merge commit, delete the branch, pull `main`, `Done` line.

## Verification
| Acceptance | Check |
| --- | --- |
| G1 fail closed (Outcome 1) | T1's tests per entry; `flutter analyze` (no caller without limits); `manual_adjustment_test` on Android |
| G4 no data class or raw provider across parts (2) | T2's guard; the analyzer (parts reach `gateway` only through its entry, checked by the boundary checker) |
| G5 cards (3) | T3's line counts; the settings tests unchanged in their expectations; `ai_settings_test` on Android |
| G6 one list (4) | T4's tests; the boundary check and its self-test |
| G3 under the cap, text unchanged (5) | T5's line counts, `--color-moved`, the prompt tests |
| G10 docs (6) | T6's validator and boundary check; the PR lists each G10 item with its file |

Pending manual acceptance, listed in the PR: the owner's look at a `child` story with a storm in the editor's scene
view on a phone and a tablet (gentle lightning, as in the show).

## Authority
Edits to the paths named in the tasks, adjacent tests, `tool/story_player/` callers, the docs named in T6; the listed
local commands, emulator runs and their ordinary build outputs. No AI call (0 USD), no new dependency, no account,
secret or repository setting, no deploy of the key service, no persisted format change. Keep 10 GB of disk free
(delete `.dart_tool/hooks_runner` only if a native build fails as CLAUDE.md describes). VCS: branch, commits, push,
PR, merge as in T7. Stop and wait for the owner only for what CLAUDE.md lists. Blocking questions: none.

## Notes for the owner (none blocks; each has the default this plan builds)
1. **The editor's scene view changes what a `child` story shows**: a storm's scary lightning and clouds appear gentle
   there, as they already do in the show (G1).
2. **The settings' stage preview plays for young children** (Decision 2), whatever the AI audience setting says; it
   shows rain in autumn, which has no scary variant today, so nothing visible changes.

## Review
Revision 1 — self-review (2026-12-26) against the stranger test, with an `isaqb-software-architect` check in planning
mode over the decisions: no new module, part, module arrow or data owner; two part edges removed; one cross-module
public interface changes (`SceneStartView.audience`, consumer `editor`, approved with G1); the narrowed gateway entry
stays inside `ai_access`. The check added the guard test of Decision 6 (the checker can't see provider types) and the
choice of a separate `ModelPreferences` port over widening `ModelChoice` (Decision 4: interface segregation, the
twenty fakes). Scope approved by the owner 2026-12-26 ("4. till 6. as recommended"); revision 1 awaits the owner's
approval of its decisions.

## Execution notes (nonbinding)
- Start (2026-12-26): launched by the coordinator with the owner's approval ("4. till 6. as recommended", no open
  questions); worktree `../kritzel-theater-next`, branch `feat/review-fixes-easy-ai-access` from `origin/main`
  b25b0636 (the quick wins merged) plus the quick wins' two notes commits; clean tree before the first edit. Per the
  coordinator: no merge in this session (push, PR, run IDs, hand back).
- T1 done: the limits are required in `resolveSceneLook`, `stepVariant`, `SceneLookLayer.use` and
  `TheaterGame.useLooks`; the layer starts with `youngChildren` and has a `@visibleForTesting` getter `limits`
  (on the layer, not on `TheaterGame`, so `theater_game.dart` doesn't grow); `SceneStartView.audience` required and
  rebuilt when it changes; `StagePreview` passes `youngChildren`, the lab `asWritten`; the editor passes the story's
  audience. `theater_game.dart` is 1,281 lines after the quick wins (1,280 now), over rule (1)'s 1,250: left to
  "Lights & stage" plan 1 as planned. Tests: storm per audience in `scene_start_view_test.dart` (child at four sizes,
  adult, unknown), the never-set-up layer in `scene_looks_test.dart`, the preview's limits in
  `stage_settings_screen_test.dart` (the `StagePreview` widget's tests live there, not in
  `performance/stage_preview_test.dart`, which tests the preview script), the editor at four sizes. `flutter test
  test/features/theater test/features/editor`: 706 passed; analyze clean.
- T2 done: ports `ModelPreferences implements ModelChoice` and `AiModelCatalog` (`AiProvider implements` it) in
  `ai_ports.dart`; `ModelSettings implements ModelPreferences` (signatures matched, `@override`s added);
  `modelPreferencesProvider`, `aiModelCatalogProvider`, `consentCheckProvider` and `aiSpentTodayProvider` (moved
  from the settings screen) in `ai_providers.dart`; `gateway.dart` shows lists on every presentation export (all
  five small files' public names; `ai_providers.dart` the fourteen port-typed providers, none of the internal
  ones); `settings` and `kritzel_ai` read the new providers. The compiler needed no other name. Guard
  `test/architecture/gateway_entry_test.dart` (with self-tests; also forbids `aiConnectionServiceProvider`, which
  reaches the raw provider), the port test in `model_settings_test.dart`. `flutter test test/features/ai_access
  test/architecture`: 555 passed (1 skipped, as before); boundaries 0 violations; analyze clean.
- T3 done: `ai_settings_screen.dart` 923 → 87 lines (the column only); new `way_card.dart` (70),
  `connection_card.dart` (271, with the paste-key dialog, the login callback page, connect/paste/disconnect),
  `consent_card.dart` (68), `cost_gate_card.dart` (129), `model_slot_tile.dart` (124: `aiModelsProvider`,
  `SlotModel`, `aiSlotModelProvider`, the slot texts, `typicalPrice`, `SlotTile`), `model_picker.dart` (169: the
  picker, split from the slot tile to keep both well under 300) and `settings_common.dart` (65). Pure move: the
  cards became public inside the part (with `{super.key}`, the lint's rule), the part entry and the barrel unchanged;
  the three stacked doc lines of the price helper merged into one. Tests: imports of `aiModelsProvider` and
  `formatUsd` moved; `search_field_guard_test.dart` now looks for the picker's `SearchField(` in `model_picker.dart`.
  The screen test already loops over four sizes. `flutter test test/features/ai_access test/architecture`: 555
  passed; analyze clean.
- T4 done: `fdroid_closure_test.dart` builds `storeOnly` from `storeEntry` and `storeParts` of
  `architecture-rules.json` (`storeOnlyPattern`; `fdroidOffenders` takes an optional pattern for the self-tests);
  two new self-tests (a made-up `storeParts` entry is matched; this repository's entries and parts). Verified first
  that no file of `kritzel_ai` or `purchases` imports `safety` and `purchases` imports nothing of `gateway`; then
  `parts.ai_access`: `kritzel_ai: [gateway]`, `purchases: [kritzel_ai]`. fdroid test 9 passed; boundaries 0
  violations; self-test passed.
- T5 done: `story_request.dart` 859 → 566 lines, `story_request_text.dart` (new, `part of`) 300 lines: everything
  from `_drawnTechniques` to the end moved (the helpers, `_describe`, `describeWish`, `figuresTakenFromBackground`,
  `describeLights`, `_lightText`, `lightKindWord`); `suggestedLook` stays beside `usedOptional`. The removed and the
  added lines compare identical (blank lines aside); no text, import or barrel name changed. `flutter test
  test/features/stories tool/test_pack tool/sample_stories`: 1,412 passed (2 skipped); boundaries 0 violations; SPDX
  0 missing; analyze clean.
- T6 done: `architecture.md` (§5's `ai_access` row with its five parts, the data it owns and its interface; the note
  under the level-1 diagram on the key service as the second deployable, diagram unchanged; §8's F-Droid guard
  sentence; §11 re-measured on the branch with the review's method: `stories` 32,376 with `writing` 8,123 and the
  mark of about 9,000 with `translation` (589 lines) next, `theater` 20,681 with `stage` 9,634 and
  `theater_game.dart` 1,280, both left to "Lights & stage" plan 1, a new `ai_access` line (9,677 plus the generated
  client's 4,540) with G5's rule, a new `services/key_service` line); `docs/modules/ai_access.md` (description,
  "Depends on", the internal layout with the ports, the port-typed entry, the card files and the guard, the G5 rule,
  the F-Droid guard reading the rules), `theater.md`, `editor.md`, `stories.md` (mark, next cut, the part file);
  `CLAUDE.md` (stack with `in_app_purchase` and the key service's, the two composition roots, the part edges);
  `TASKS.md` (this plan's line ticked with the pending owner look, the audience-setting follow-up done, the
  script-format-v5 follow-up closed as superseded; G7 and G8 already had their line under the key service, no
  duplicate), `docs/log.md`, `docs/plans/index.md`. Impact check (`document-with-okf`'s question, done by hand with a
  grep over `docs/` for the changed names, paths and rules; the skill not run as a subagent): found and fixed the two
  F-Droid guard descriptions. The worktree has no `.venv` and no validator copy: the validator ran from the main
  checkout's skill and `.venv` on this worktree's `docs`: conformant, 5 warnings (all pre-existing cross-links to
  root files). Boundaries 0 violations.
- T7 gates (2026-12-26): `flutter pub get`, `dart format --set-exit-if-changed` (1,097 files, 0 changed), `flutter
  analyze` (clean), `check_boundaries.py` (0 violations), `check_spdx.py` (0 missing), `check_licenses.sh` (allowlist
  only), `check_website.py` and `check_store_texts.py` (0 problems), OKF validator (conformant, 5 pre-existing
  warnings). Full `flutter test`: 4,635 passed, 29 skipped, 1 failed: the new view test below, which I added while the
  run was going and which compiled against the library before its change; rerun after the change: `flutter test
  test/features/ai_access test/architecture` 558 passed. No emulator or simulator run (no device was to be touched;
  CI's `platform` runs `ai_settings_test`, `kritzel_ai_test`, `manual_adjustment_test` and the stage settings on
  Android phone and tablet).
- `/code-review` at medium effort on the branch: one finding (nit, security): `aiModelCatalogProvider` handed out the
  raw `AiProvider` typed as the catalog, so a cast led back to `send`. Fixed: the catalog and `consentCheckProvider`
  are forwarding views (`_ModelCatalogView`, `_ConsentCheckView`), with a test; noted on the module page.
- Push intent: `git push -u origin feat/review-fixes-easy-ai-access`, then a PR to `main` (no merge in this session).
- Pushed `feat/review-fixes-easy-ai-access` at 5ea03c10; PR #223 (https://github.com/AlSherif/kritzel-theater/pull/223); CI runs: CI 51889825779, Platform 51889825787, CLA 51889825780 (completed). Not merged (the coordinator watches CI and merges). This note is committed locally only, so the push doesn't restart the platform run.
- Coordinator: PR #223 conflicted in `docs/log.md` after #221 and #222 merged; merged `origin/main` into the branch (both log entries kept), pushed 5bf8bde1, CI green.
- Done: merged as PR #223 (b03f45c2) on 2026-12-26; the owner's device check (a `child` story with a storm in the editor's scene view on a phone and a tablet: gentle lightning and clouds) is open in `TASKS.md`. Not to be resumed.
