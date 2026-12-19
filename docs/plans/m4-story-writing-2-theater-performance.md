---
type: Plan
title: "M4 · Story writing · 2/11 · The theater performs, stories keep the formats"
description: "Second half of the module restructuring the owner agreed on 2026-12-19: story_script becomes the enforced part stories/script; theater gets the parts stage, effects and performance and depends on stories, drawings and audio; the Play, Try on stage and Play through screens move from stories to theater/performance, and stories reaches them through a StoryStage port wired in lib/app, so stories no longer depends on theater; stories exposes a narrow StageSetCatalog and the playable story; review C7 (domain purity of the import closure, TagSet into resources) and C11 (docs drift); ADR-0023 records the whole target including the editor module (created by plan 8). No behaviour change."
tags: [plan, theater, stories, story_script, architecture, restructuring, boundaries, m4]
generated: { by: claude-code/claude-opus-5-5, at: 2026-12-19T22:00:00Z }
contract_version: 3
plan_id: theater-performance
milestone: M4
batch: "Story writing"
revision: 2
mode: detailed
baseline: c6e61ec
---
# M4 · Story writing · 2/11 · The theater performs, stories keep the formats

Ticket: none. TASKS.md, M4: "Module structure, part 2: `theater` as the performance, `story_script` as `stories/script`"
(owner, 2026-12-19, FIRST_DRAFT.md "Review of \"Story foundations\", the module structure and speech recognition":
"if theater is the player then it should know the audio, the drawings and the story and then play everything";
"\"Play\", \"Try on stage\", \"Play through\" are all obviously theater to me"; "stage sets and scripts belong to
stories"). With review C7 and C11 ([review](../evaluations/architecture-review-story-foundations.md)); C2 is replaced by
this plan. Batch plan 2 of 11, after plan 1 (audio-voices) is merged. Mode **detailed**: a module stops existing, a
dependency flips, a new module is decided, public interfaces move; no runtime behaviour may change.

## Outcome and scope
- **Outcome:** `lib/features/story_script/` is gone; its files live in `lib/features/stories/script/` (domain only).
  `theater` has the parts `stage`, `effects`, `performance` and uses `stories`, `drawings`, `audio` (and `resources`
  where needed); `stories` uses `drawings`, `audio`, `ai_access`, `resources` and no longer `theater`. The Play, Try on
  stage and Play through screens are `theater/performance`'s; `stories`' screens open them through the `StoryStage`
  port that `lib/app` wires. The boundary check also checks each `domain/` file's import closure (C7).
- **Acceptance:** every widget and integration test passes with import changes and the wiring override only; the
  sample show, a stored story, a stage set play-through and "Try on stage" play as before; boundary check 0 with the
  new map; the level-1 and the three level-2 diagrams (`stories`, `theater`, `audio`, `drawings` unchanged) match.
- **Non-goals:** no `editor` folder (plan 8 creates it; this plan records its decision and draws it dashed); no
  behaviour, data or format change; the stage set editor stays in `stories/stage_sets`; no store voice delivery; no
  A11/B9 (`drawings`' library store).

## Repository and architecture
- `story_script` (7 files, 1,434 lines) is imported by about 107 files (`grep -rl "story_script/" lib test
  integration_test tool`): `theater` (17 files), `stories` (26), `lib/app` (3), tests, `tool/`.
- `stories` uses `theater` in: `stage_sets/presentation/try_on_stage_screen.dart` (`TryOnStageScreen`,
  `buildPreviewScript`, `resolveBackdrop`), `stage_set_play.dart` (`stageSetShowImages`, `playStageSet`, `openShow`
  with `TheaterScreen`), `stage_theater_images.dart` (`StageTheaterImages implements TheaterImages`, on
  `FigureCatalog` and `StageSetLibrary`), `preview_backdrops.dart` (`ShowChoice`, `resolveBackdrop`),
  `library/presentation/story_play.dart` (`playStoredStory`: `resolveScreens` with `StageSetScreenResolver`,
  `validateScript`, `TheaterScreen`), `stories_tab.dart` (play), `stage_sets_tab.dart:302` and
  `stage_set_editor_screen.dart:865` (play through), and the plan-1 `VoiceSource` test parameters. Pure show builders:
  `stage_sets/domain/stage_set_show.dart` (`stageSetCasting` (also used by the editor, line 999), `buildStageSetShow`,
  `ShowFigure`) and `stage_preview.dart` (`buildPreviewScript`).
- `lib/app`: `app.dart` (sample show → `TheaterScreen`), `library_home_screen.dart` (`TryOnStageScreen` with
  `ImageShow`/`StageSetShow`, callbacks `TryOnStage`, `TryStageSet`), `usage_wiring.dart` (the provider-override
  pattern this plan copies), `demo/` (`DemoImages implements TheaterImages`).
- `theater` after plan 1: `domain/` (runner, stage port, sprite turn, stage style, theater images, theater clips, role
  voices), `data/stage_preferences.dart`, `presentation/` (game, components, captions, screen, probe, stage settings,
  preview, geometry) and `presentation/effects/` (7 files; `effect_look.dart`, `effect_palette.dart` are pure rules,
  the lifetimes and caps live in `stage_effects.dart`).
- Checker: `scripts/check_boundaries.py` checks direct imports; `domainForbidden` lists the packages; diagrams are
  compared (an allowed arrow without code is fine, a block without code is ignored).

```mermaid
%% Level 1 after this plan (changed: story_script gone, theater -> stories/drawings/audio, stories -/-> theater; dashed: editor, created by plan 8)
flowchart LR
  subgraph app_[Kritzel-Theater app]
    shell["app shell (lib/app)"]
    editor["editor (plan 8)"]
    theater[theater]
    stories[stories]
    drawings[drawings]
    audio[audio]
    resources[resources]
    ai_access[ai_access]
  end
  shell -- "routes, wiring (StoryStage, usage), settings" --> theater
  editor -.-> theater
  editor -.-> stories
  theater -- "story to play, stage sets, script model, validate" --> stories
  theater -- "figures, pictures, palettes" --> drawings
  theater -- "voices, playback" --> audio
  stories -- "FigureCatalog, plates, flat images" --> drawings
  stories -- "AI: write, describe" --> ai_access
  stories -- "refs, tags, usage" --> resources
  drawings -- "refs, tags, usage" --> resources
  audio -- "refs, tags" --> resources
  drawings -- "AI scan" --> ai_access
```

```mermaid
%% Level 2: stories (changed: script added at the bottom) and theater (new parts)
flowchart LR
  subgraph stories_[stories]
    library --> stage_sets --> script
    library --> script
    writing["writing (later)"] -.-> library
    sharing["sharing (later)"] -.-> library
  end
  subgraph theater_[theater]
    performance["performance: Play, Try on stage, Play through, TheaterImages from drawings + stories"] --> stage["stage: runner, Flame game, figures, captions, lines via audio"]
    stage --> effects["effects: looks, palettes, lifetimes (domain) + Flame effects"]
    performance --> effects
  end
```

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. `stories/script` | `git mv lib/features/story_script/domain → lib/features/stories/script/domain`, entry `stories/script/script.dart` (the old barrel's `show` list); `stories.dart` re-exports it whole (the script model, `validateScript`, `ValidScript`, limits); part map `script: []`, `stage_sets: [script]`, `library: [script, stage_sets]`, `writing: [script, library, stage_sets]`, `sharing: [script, library, stage_sets]`; `story_script` leaves `allowedDependencies`; tests move to `test/features/stories/script/` | Owner: "stage sets and scripts belong to stories"; the cycle that kept it apart is gone. Rejected: a second public entry for the script (one barrel per module, CLAUDE.md) | owner |
| 2. Module map | `ai_access: []`, `resources: []`, `audio: [resources]`, `drawings: [ai_access, resources]`, `stories: [drawings, audio, ai_access, resources]`, `theater: [stories, drawings, audio, resources]`, `editor: [theater, stories, drawings, audio, resources]` (added to the config here only if the checker accepts a module without a folder; otherwise by plan 8) | Owner's level 1, 2026-12-19 | owner |
| 3. Parts of `theater` | `effects: []`, `stage: [effects]`, `performance: [stage, effects]`; `effect_look.dart`, `effect_palette.dart` and the effect lifetimes and particle caps (ADR-0022) into `effects/domain`, the Flame components in `effects/presentation`; `stage` = runner, `StagePort`, `TheaterImages`, `TheaterClips`, sprite turn, stage style, role voices, stage preferences and settings, game, components, captions, `TheaterScreen`, probe; `performance` = the screens below and the adapters that feed the stage. `partDiagrams.theater` → `docs/modules/theater.md` | Review C2's split, plus the performance the owner named | review, owner |
| 4. What moves into `performance` | `TryOnStageScreen`, `ShowChoice` (`PaperShow`, `ImageShow`, `StageSetShow`), `resolveBackdrop`, `playStageSet`, `openShow`, `playStoredStory`, `StageTheaterImages`, `buildStageSetShow` and `buildPreviewScript` (pure, into `performance/domain`). Stays in `stories`: `stageSetCasting` and `ShowFigure` (stage set rules the editor uses), `stageSetShowImages` (painting flats is stage set work; exported for the theater), `resolveScreens` and `StageSetScreenResolver` (ADR-0022: `stories` resolves screens) | "Play", "Try on stage", "Play through" are theater (owner); the rules about stage sets stay with their owner | owner, ADR-0022 |
| 5. Reading stories from the theater | `stories` exports two narrow things, no `data/`: a read port `StageSetCatalog` (stage set by id, its screens, a flat image's bytes, a screen's palette: what `StageTheaterImages` and Try on stage read today) with `stageSetCatalogProvider`; and `playableStory(ref or library, StoryId)` / `playableOf(Story)` returning `PlayableStory` (the `Story`, the resolved play-time script, palettes, voice language: today's body of `playStoredStory` up to `validateScript`). The theater validates (`validateScript` from `stories`) and plays | Mirrors `FigureCatalog` (ADR-0018); keeps screen resolution in `stories` (ADR-0022) | isaqb |
| 6. `StoryStage` port | `stories/stage_sets/presentation/story_stage.dart`: `abstract interface class StoryStage { Future<void> playStory(BuildContext, StoryId); Future<void> playStageSet(BuildContext, StageSet, {List<ShowFigure> extras, bool stored}); Future<void> tryOnStage(BuildContext, {StageSetId? stageSet}); }`, `storyStageProvider` (default `UnwiredStoryStage`, which throws `StateError('StoryStage not wired')`); `theater/performance` implements it (`TheaterStoryStage`); `lib/app/stage_wiring.dart` (`stageOverrides()`) wires it, applied by `lib/main.dart` and the integration tests that play, like `usageOverrides()`. `stage_sets` is the lowest part with a presentation layer, so `library` and later `writing` (plan 7 adds `playDraft`) reach the same port | Owner: stories' screens reach the theater "by navigation wired in lib/app". A provider override (the `resourceUsageProvider` pattern) instead of constructor callbacks, because Play through sits two screens deep (tab → editor) and plan 7's review is a third caller; the library's existing tab callbacks (`TryStageSet`) stay | owner, isaqb |
| 7. Domain purity of the closure (C7) | `check_boundaries.py`: a `domain/` file's transitive imports inside `lib/` must not reach a `domainForbidden` package (with a `--self-test` case). Meet it with pure entries: `TagSet` moves into `resources` (identical for drawing and stage set descriptions, ADR-0020's admission rule); a part whose entry exports widgets gets a pure model entry for other parts' domain code (e.g. `stage_sets/stage_sets_model.dart`, `drawings/library/library_model.dart`), or the domain gets its own type. The module page invariant "stage sets' domain uses no `drawings` types" becomes true | Review C7 | review |
| 8. Docs drift (C11) | §2 and `CLAUDE.md` "Stack" (`flutter_onnxruntime`, `audioplayers`; on-device speech-to-text "planned" with the setting), §4 subdomain table (script model now `stories`, `resources` shared kernel, speech synthesis generic in `audio`), level-1 labels, §9 order (0019–0023), §11 sizes (`stories` with `script`, `theater` after the split), `TASKS.md` per-field limits line (no 500-character rule since scan-follow-ups), `theater.md` effects section | Review C11 | review |
| 9. ADR-0023 | "Module structure: the theater performs, stories keep the formats, an editor composes" (accepted): the seven modules and their arrows, `story_script` → `stories/script`, the theater's parts and screens, `StoryStage`, the `editor` module (one editor, owns no stories, every rule and the basic edit operations in `stories/script`, session only; no registry until a second editor; contributed editors are modules here under the CLA), interfaces stay with their owners, `resources` stays a vocabulary. Amendments: ADR-0003 (the script model lives in `stories/script`; the theater depends on `stories`, not on the script alone; the theater still plays only `ValidScript`), ADR-0018 (the part `script`; Play screens left), ADR-0002 note (module list), ADR-0021/0022 notes (`TheaterClips` and screen resolution unchanged in meaning) | Each decision outlives the plan as an ADR | isaqb |

## Owner's answers (revision 2)
- No change beyond the batch's numbering. The single plan
  [library-polish](m4-single-library-polish.md) (B9, A11, U29, U30) runs alongside after this plan is merged.

## Tasks
### T1 — `stories/script`
- Decision 1. Paths: `lib/features/stories/script/**`, every importer (`lib/`, `test/`, `integration_test/`,
  `tool/`, `test/eval/`), `lib/features/stories/stories.dart`, `stories/*/…` part entries, `architecture-rules.json`.
- Check: format, analyze, `flutter test` (same count), boundary check 0.

### T2 — Theater parts
- Decision 3; `git mv`; `parts.theater`, the level-2 diagram on `docs/modules/theater.md` (`%% arch:level-2 theater`).
- Check: as T1; `test/features/theater/` mirrors the parts where it is a plain move.

### T3 — Flip: performance and `StoryStage`
- Decisions 4–6. Paths: `lib/features/theater/performance/**`, `lib/features/stories/**` (the moved screens' callers
  call `StoryStage`; `stage_sets_tab.dart`, `stage_set_editor_screen.dart`, `stories_tab.dart`; `StageSetCatalog`,
  `PlayableStory`), `lib/features/stories/stories.dart`, `lib/features/theater/theater.dart`, `lib/app/**`
  (`stage_wiring.dart`, `library_home_screen.dart` imports `TryOnStageScreen`/`ShowChoice` from `theater`, `app.dart`,
  `main.dart`), tests that move with their code (try on stage, stage set play, story play), `integration_test/**`
  (apply `stageOverrides()` where `usageOverrides()` is applied), `architecture-rules.json` (Decision 2).
- New tests: `StoryStage` wiring is applied (like `test/app/usage_wiring_test.dart`); `UnwiredStoryStage` throws.
- Check: as T1; `grep -rn "features/theater" lib/features/stories` empty.
- Stop if: a `stories` screen needs a theater type in a public signature (report it; the port must use stories types).

### T4 — C7
- Decision 7. Paths: `scripts/check_boundaries.py` (+ self-test), `lib/features/resources/**` (`TagSet`),
  `drawings`, `stories` users, new model entries, `architecture-rules.json` if the checker needs a setting.
- Check: checker self-test; boundary check 0; a planted closure violation (a `domain/` file importing a part entry
  that exports a widget) is reported, then reverted.

### T5 — Docs (Decisions 8, 9)
- ADR-0023 (new, accepted), ADR-0003/0018 amendments, ADR-0002/0021/0022 notes, ADR index; architecture §2, §4, §5
  (level-1 as above without the plan marking, rows: `stories` with `script`, `theater` as the performance, `editor`
  planned), §8 (Story format: "the theater plays only scripts validated by `stories/script`"), §9, §11, §12 (script,
  story, stage, performance, editor); `docs/modules/stories.md` (part `script`, level 2), `theater.md` (parts, level 2,
  depends on), `story_script.md` content merged into `stories.md` ("Script (part)") and the page removed (index and
  links updated), `docs/modules/index.md`; `CLAUDE.md` "Project specifics" (modules: `ai_access`, `audio`, `drawings`,
  `editor` (planned), `resources`, `stories`, `theater`; allowed dependencies; parts of `stories`, `theater`, `audio`;
  commit scopes; non-negotiable "the theater plays only scripts validated by `stories/script`") and the "Hard rules"
  line on the story model (ADR-0003: "Dart types in `stories` (the part `script` and `Story`)"); `TASKS.md`;
  `docs/log.md`.
- Check: OKF validator conformant; boundary check 0 with every diagram compared.

### T6 — Delivery
- Batch pipeline: branch `feat/theater-performance`, `/code-review` medium, PR, CI green, merge, next plan's branch
  `feat/story-modifiers-spike` with the `Done` line. No local iOS run (no native change).

## Verification
All gates of CLAUDE.md "Build & test"; boundary check with planted bad imports (`stories` importing `theater`;
`stage` importing `performance`; a domain closure reaching Flutter), then reverted; full Android integration suite in
CI. No owner acceptance needed (no behaviour change).

## Authority
Repository edits as listed, including `scripts/check_boundaries.py`, `architecture-rules.json` and `CLAUDE.md`
("Project specifics" and the story-model hard rule's module names, wording only). No new package dependency. VCS
writes as the batch pipeline describes. AI budget: none. Blocking questions: none.

## Review
Revision 1 — self-review; structure settled with `isaqb-software-architect` (planning mode); submitted for approval
with the batch.

Approved by the owner 2026-12-19 (revision {r}): "1. ok 2.picture is okay. I approve as proposed".

## Execution notes (nonbinding)
- Start 2026-12-19, baseline c6e61ec, branch `feat/theater-performance` from `origin/main` 586420c (plan 1 merged as
  PR #116; PRs #117 and #118 landed since the baseline: docs, the developer player's `playEffects`, `test/tool/`,
  the eval's `stageEffectEndsOf`), with plan 1's two notes commits on top; worktree clean before the first edit.
  `flutter test` before any change: 2212 passed, 3 skipped.
- T1 done: `lib/features/story_script/` moved with `git mv` to `lib/features/stories/script/` (entry `script.dart`, the
  old barrel's `show` list), tests to `test/features/stories/script/`; `stories.dart` re-exports it whole; importers
  outside `stories` use `stories.dart`, the parts `stories/script/script.dart`; duplicate imports the move created
  removed; `parts.stories` with `script` and the final module map of Decision 2 (with `editor`: the checker accepts a
  module without a folder). Checks: format 0 changed, analyze clean, `flutter test` 2212 passed / 3 skipped (same
  count); boundaries: only the expected `stories → theater` edges, the cycle and the diagrams (T3, T5) and the
  closure findings (T4) remain. The checker's closure rule (T4) and the ADR-0023 draft (T5) are written but
  committed with their tasks.
- T2 done: `theater` split with `git mv` into `effects` (`domain/`: `effect_look.dart`, `effect_palette.dart` and the
  new `effect_rules.dart` with `replacedBy` and `ParticleBudget`, moved out of `stage_effects.dart` and
  `paper_particles.dart`; `presentation/`: the Flame effects) and `stage` (runner, ports, game, captions, screen,
  settings, preferences); entries `effects/effects.dart` and `stage/stage.dart`; `parts.theater`, `partDiagrams.theater`
  and the level-2 section on `docs/modules/theater.md`; tests mirror the parts (`test/features/theater/stage/`,
  `effects/`), with a new test of `replacedBy` and the budget. Decision: `StageGeometry` sits in
  `effects/presentation` (effects draw on the same 1600 × 900 stage, and `effects` is the bottom part: `stage → effects`
  only). Checks: analyze clean, theater, tool, eval, app and architecture tests 343 passed / 3 skipped; boundaries:
  the theater parts clean (the remaining findings are T3, T4, T5's).
- T3 done: the flip. `theater/performance` holds `TryOnStageScreen`, `ShowChoice` with `resolveBackdrop` and
  `showFigure` (`show_choice.dart`, was `preview_backdrops.dart`), `playStageSet`/`openShow`, `playStoredStory`,
  `StageTheaterImages` (moved with `git mv`) and, pure in `performance/domain`, `buildPreviewScript` and
  `buildStageSetShow`; `TheaterStoryStage` implements the port; `lib/app/stage_wiring.dart` (`stageOverrides()`) is
  applied in `lib/main.dart`. `stories` keeps `stageSetCasting` and `ShowFigure` (now in `stage_set_show.dart`),
  gains `StageSetCatalog` with `LibraryStageSetCatalog` and `stageSetShowImages` (moved from the presentation, so the
  theater paints through the port) and `PlayableStories`/`PlayableStory`; `grep -rn "features/theater"
  lib/features/stories` is empty. Decisions: (1) the port is split: `ShowStage` (Play through, Try on stage) in
  `stage_sets` and `StoryStage implements ShowStage` (`playStory`) in `library`, because `StoryId` lives in `library`,
  above `stage_sets`; `storyStageOverrides(stage)` wires both providers to one instance (the `storiesUsageOverrides`
  pattern), unwired both throw `StateError('StoryStage not wired')`. (2) `playStageSet` keeps its `available` filter
  in the port (the tab and the editor know which library figures they loaded; behaviour unchanged). (3)
  `StageSetCatalog` has no palette call: a stored story's palettes come with `PlayableStory`, a stage set show's from
  the drawings' measured colours as before. (4) The theater's functions take the `ProviderContainer` of the caller's
  scope (`ProviderScope.containerOf`), so the port needs only a `BuildContext`. (5) The test voice moved from
  `StoriesTab(voice:)` to `TheaterStoryStage(voice:)` in the test's overrides. (6) `stage_set_show_test.dart` split:
  the flats' tests stay in `stories` (`stage_set_flats_test.dart`), the show builders' tests moved to
  `test/features/theater/performance/` with `stage_preview_test.dart` and `try_on_stage_screen_test.dart`. New tests:
  `test/app/stage_wiring_test.dart`, `test/features/stories/library/story_stage_test.dart` (unwired throws, overrides
  share one stage). Integration tests that play from a `stories` screen apply `stageOverrides()` (`stories_test`,
  `wide_stage_sets_test`). Checks: format and analyze clean; `flutter test` 2218 passed / 3 skipped after one widget
  test got the wiring; boundaries: no `stories → theater`, only T4's closure findings and T5's diagrams remain.
- T4 done (C7): `scripts/check_boundaries.py` follows each `domain/` file's import closure through the project's files
  and reports the chain to a `domainForbidden` library; it follows `show` lists (an export reached through a named
  import counts only when it exports a named type) and knows model entries `<part>/<part>_model.dart` (kind "model",
  may export only `domain/`); self-test cases for both. Fixes: the theater's `stage/domain` and
  `performance/domain` name what they take from `stories.dart` and `audio.dart`; `drawings/library/library_model.dart`
  for the other drawings parts' domain files (7); `TagSet` and `TagCategory` moved into
  `resources/domain/tag_set.dart` (about 30 users updated, `drawings.dart`/`library.dart` no longer export them).
  Decisions: (1) closure with `show` lists rather than the strict compile closure, because one public entry per module
  (Decision 1) makes the theater import the script through `stories.dart`, which also exports widgets; recorded as an
  alternative in ADR-0023. (2) No `stage_sets_model.dart`: `library/domain/story_uses.dart` takes only `screenOfRef`
  by `show`, which is pure (YAGNI). Checks: self-test passed; boundary check 0; planted `stories → theater` import,
  `stage → performance` import and a review domain file back on `library.dart` reported (module cycle, part rule,
  diagrams, closure chains: 12), then reverted, 0 again; analyze clean; `flutter test` 2218 passed / 3 skipped.
- T5 done: ADR-0023 (accepted) with the split port, the catalog and playable story, the closure rule and `TagSet`'s
  move; amendments to ADR-0003 and ADR-0018, notes on ADR-0002, ADR-0021, ADR-0022, the ADR index; architecture §4
  (the theater performs; subdomain table with `resources` and `editor`), §5 (level 1 without `story_script`, with
  `theater → stories, drawings, audio` and a dashed `editor`; rows; the shell's `stage_wiring.dart`; parts and the
  closure rule), §8, §9 (0020 put in order, 0023), §11 (sizes of `stories` and `theater`), §12 (script, story, stage,
  performance, editor); `stories.md` (the former `story_script.md` as "Script (part)", level 2 with `script`,
  "Playing through the theater"), `theater.md` (performance with Try on stage moved in, effects part, depends on,
  interface), `drawings.md` (model entry, `TagSet` from `resources`), `resources.md` (`TagSet`), module index,
  glossary; `story_script.md` removed and the log's links pointed at "Script (part)"; `CLAUDE.md` "Project specifics"
  and the story-model hard rule; `TASKS.md` (task ticked, the per-field limits and the timeline-steps lines);
  `docs/log.md`. Checks: OKF validator conformant (2 tolerated warnings, as before), boundary check 0 with every
  diagram compared. The validator ran from the owner checkout's skill folder (read only) with a scratch venv: this
  worktree has no `.claude/skills`.
- Gates: format, analyze, `flutter test` (2218 passed / 3 skipped), boundaries 0 + self-test, SPDX, licences
  (permissive only), build_runner current (no diff). `/code-review` medium on the branch: 1 finding, confirmed and
  fixed: `tool/marionette_main.dart` builds its own `ProviderScope` without `stageOverrides()`, so a story card or
  Play through would hit `UnwiredStoryStage`; it now applies `usageOverrides()` and `stageOverrides()` like
  `lib/main.dart` (the missing `usageOverrides()` predates this plan; added since it is the same wiring). Every other
  app-level `ProviderScope` that plays (`stories_test`, `wide_stage_sets_test`) already applies the wiring.
- Rebased on `origin/main` dc46f5b (PR #119 merged; one `docs/log.md` conflict, both entries kept, this plan's on
  top): analyze, format, boundaries 0, SPDX clean, `flutter test` 2230 passed / 4 skipped (#119's tests included).
  No local Android or iOS integration run: no native change (the plan says no local iOS run); CI runs the Android
  suite. Intent: push `feat/theater-performance` to `origin` and open the PR.
- Pushed `feat/theater-performance` at 9cc0308; PR #120 (https://github.com/AlSherif/kritzel-theater/pull/120);
  runs on the head: CI 50528225353, Platform 50528225276, CLA 50528225435. This notes commit stays local (no
  notes-only push); next: CI green, merge, `feat/story-modifiers-spike` with the `Done` line.
- Merged: PR #120 with a merge commit, ea565c8 (all checks green at 9cc0308); the remote branch was deleted on merge.
- Done: 2026-12-19, merged as PR #120 (ea565c8). Not to be resumed.
