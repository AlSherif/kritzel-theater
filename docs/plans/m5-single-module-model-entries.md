---
type: Plan
title: "M5 · Single plan · Module model entries"
description: "Follow-up 2 of the architecture review of the module entry points (findings M1, M2, M6, M8, M9; approved by the owner 2026-12-30: '2. Yes'), after the web stage spike's PR 1 (refactor/stage-ports). Every module's domain code becomes pure as the compiler sees it: the missing part model entries and drawings_model.dart, the remaining impure import lines (36 lines in 27 files of the review's 54 in 43, import lines only), then the boundary checker switched from following show lists to the compile closure for every domain file and every model entry, the port-typed provider guard for every barrel, the docs drift of M9 and ADR-0041 'Three kinds of module entry, and purity is a compile closure'. Two pull requests: the entries and import lines first, the rule last, so main stays green. No behaviour change, no format change, no new dependency, no entry loses a name; wiring entries (follow-up 3) are not built. Executed on Opus, 0 USD."
tags: [plan, refactor, architecture, entries, barrels, model-entries, domain-purity, check-boundaries, ports, riverpod, adr, stories, audio, drawings, ai_access, theater, editor, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-30T20:00:00Z }
contract_version: 3
plan_id: module-model-entries
milestone: M5
batch: single
revision: 1
mode: detailed
baseline: 517fafdf
approval: 'scope approved by the owner 2026-12-30 ("2. Yes": the review''s follow-up 2); revision 1 written under that approval, Q1 open with a default'
---
# M5 · Single plan · Module model entries

Ticket: none. `TASKS.md`, M5, the line "Module model entries". Branches `refactor/module-model-entries` (PR A) and
`refactor/domain-purity-by-closure` (PR B). **Executed on Opus** (a technical plan), 0 USD, no AI request, no
emulator or device beyond CI's.

**Source.** The architecture review of the module entry points
(`docs/evaluations/architecture-review-module-entry-points.md`, PR #279, findings M1 to M9 and its "Follow-up
plans"), follow-up 2. Follow-up 1 is PR 1 of the plan web-stage-spike (`docs/plans/m5-single-web-stage-spike.md`,
revision 3, branch `refactor/stage-ports`), called **the stage-ports PR** below; it runs first.

**The owner's rule** (2026-12-30): "the stage should access other modules via their external interfaces/ports - if
that holds then all we have to do is replace their implementation in the webplayer. It should otherwise use the app
code. ... We want to have a solid decoupled easily maintainable structure."

**Approval.** The owner, 2026-12-30: "2. Yes", to "Do you approve the review's follow-ups 1 (the web stage's
untangling PR) and 2 ("module model entries"), with the decision on 3 ("wiring entries") deferred until after Themes
& design?". That approval covers this plan's scope as the review described it. What goes beyond it is a question
with a recommendation ("Questions for the owner"), never decided here.

Mode **detailed**: new public entries in five modules, a changed rule in the boundary check, an ADR.

## Outcome and scope
- **Outcome.** A `domain/` file and every model entry are pure **as compiled**: no Flutter, plugin, database or
  HTTP library and no `data/` or `presentation/` file anywhere in the libraries the compiler loads for them, and
  `scripts/check_boundaries.py` fails when that stops being true. Domain code reaches another part or module through
  a model entry. Nothing the app does changes.
- **Acceptance:**
  1. `python3 scripts/check_boundaries.py` passes with the purity rule on the compile closure for all `domain/`
     files and all model entries (today: 59 of 235 domain files and 2 part model entries would fail).
  2. Every name a module's or part's main entry showed before is still shown (`git diff` of the main entries: doc
     comments only, in `theater.dart`).
  3. A guard test checks every module's barrel: an exported provider is typed by a domain type or is a named
     exception, never by a `data/` class.
  4. ADR-0041 is in the bundle; `architecture.md` §4 and §5, ADR-0002, ADR-0023, the module pages and `CLAUDE.md`
     say what the code does (M9).
  5. Every gate of the app is green on both PRs, the Android device jobs included.
- **Non-goals:**
  - wiring entries `<module>_wiring.dart` and adapter-free barrels (M3, follow-up 3; ADR-0041 names the kind, this
    plan builds none of it);
  - the import lines of `data/` files (Q1) and of `presentation/` files: they keep using the barrels;
  - `theater_model.dart`, `themes_model.dart`, `editor_model.dart`: no other module's domain code needs them;
  - pub workspace packages; any change to `test/` imports of module internals.

## Repository and architecture
Measured on `517fafdf` (its `lib/` is identical to the review's `559412e6`) with a static walk built on the
checker's own parser (every `import`, `export` and `part`, `show` ignored); the review's numbers reproduce exactly.

- **The rule today.** `Checker.forbidden_chain` in `scripts/check_boundaries.py` follows `show` lists (ADR-0023), so
  `import 'x.dart' show A` is checked only along the exports that can carry `A`. The compiler loads all of `x.dart`.
  A part model entry is checked only for exporting `domain/` files (`check_part_edge`, kind `model`).
- **59 of 235 `domain/` files are impure as compiled** (`theater` 24, `stories` 22, `ai_access` 8, `audio` 4,
  `editor` 1; `drawings`, `resources`, `themes` 0), and so are `theater/effects/effects_model.dart` and
  `theater/lighting/lighting_model.dart`. The cause is **54 import lines in 43 domain files** that name a barrel or
  a part's main entry. Pointing each of those lines at the `domain/` files that define its names leaves **0 impure
  domain files and 0 impure model entries** (simulated), so import lines and new entries are enough.
- **What the stage-ports PR is assumed to deliver** (see "Assumptions about the stage-ports PR"): 18 of the 54
  lines (the 15 domain files of the stage parts and `stories/library/domain/story.dart`), `stories_model.dart`,
  `audio_model.dart`, `stories/library/library_model.dart`, `stories/stage_sets/stage_sets_model.dart`, and the
  checker's `moduleModelEntry` with a compile-closure walk for module model entries only.
- **What is left: 36 lines in 27 files.** Every name is defined in a `domain/` file; every line runs along an
  allowed module or part dependency.

  | Files (`lib/features/…/domain/`) | Lines | Imports today | Points at instead |
  | --- | --- | --- | --- |
  | `ai_access/gateway`: `ai_failure`, `ai_result`, `policy_gateway` | 3 | `safety/safety.dart` | `safety/safety_model.dart` (new) |
  | `audio/hints`: `screen_hints_use_case` | 2 | `playback/playback.dart`, `voices/voices.dart` | `playback_model.dart`, `voices_model.dart` |
  | `audio/recordings`: `recording`, `recording_catalog` | 2 | `playback/playback.dart` | `playback/playback_model.dart` |
  | `stories/stage_sets`: `balance_figures`, `balance_screen_use_case`, `picture_stage_sets`, `stage_set_from_pictures_use_case`, `start_size` | 5 | `drawings.dart` | `drawings_model.dart` (new) |
  | `stories/library`: `story_uses` | 1 | `stage_sets/stage_sets.dart` | `stage_sets/stage_sets_model.dart` |
  | `stories/writing`: `library_candidates`, `play_commission_source`, `script_author`, `story_making`, `story_request`, `story_request_source`, `story_session`, `story_translator`, `translate_story_use_case`, `write_story_use_case` | 13 | `library/library.dart` (8), `stage_sets/stage_sets.dart` (5) | `library_model.dart`, `stage_sets_model.dart` |
  | `stories/one_tap`: `one_tap_story_use_case` | 4 | `drawings.dart`, `library/library.dart`, `stage_sets/stage_sets.dart`, `writing/writing.dart` | `drawings_model.dart`, `library_model.dart`, `stage_sets_model.dart`, `writing/writing_model.dart` (new) |
  | `theater/performance`: `recorded_clips`, `stage_preview`, `stage_set_show` | 5 | `stories.dart` (3), `audio.dart`, `stage/stage.dart` | `stories_model.dart`, `audio_model.dart`, `stage/stage_model.dart` (new) |
  | `editor`: `editor_session` | 1 | `stories.dart` | `stories_model.dart` |

  Eleven more domain files are impure only through these and need no change (`ai_access/gateway`: `ai_connection`,
  `ai_model`, `ai_ports`, `ai_problem`, `output_check`; `audio/recordings`: `recording_tidier`; `stories/library`:
  `playable_story`, `sample_stories`, `story_library`, `story_versions`; `theater/looks`: `look_source`).
- **Where the names are defined** (the model entries must show them):
  - `drawings_model.dart`: from `library/domain/` (`background_plates`: `BackgroundPlates`, `ChosenRemoved`;
    `drawing`: `Drawing`; `figure`: `DefaultRole`, `Figure`; `figure_catalog`: `FigureCatalog`;
    `figure_orientation`: `StageFacing`; `ids`: `DrawingId`, `FigureId`; `stage_layout`: `SetupFigure`,
    `StageFrame`, `originalPlaces`), from `rendering/domain/flat_images.dart` (`containedInFlat`) and from
    `scanning/domain/find_figures_use_case.dart` (`FindFigures`, `FindFiguresRun` and its ten result types).
  - `stories_model.dart`, beyond the script names: `stage_sets/domain/stage_set.dart` (`PaperScreenBase`,
    `PlacedFigure`, `PlateScreenBase`, `ScreenDirection`, `ScreenId`, `ScreenWay`, `StageRole`, `StageSet`),
    `stage_sets/domain/stage_set_show.dart` (`ShowFigure`, `StageSetCasting`), `script/domain/script_edits.dart`
    (`EditResult`, `Edited`).
  - `audio_model.dart`: `recordings/domain/recording.dart` (`RecordingId`), `recording_catalog.dart`
    (`RecordingCatalog`), beside the playback and voice names.
  - `stories/library/library_model.dart`: `story.dart` (`ScriptedStory`, `Story`, `StoryBrief`, `StoryBriefLimits`,
    `StoryId`, `newStoryId`, `translationTargetOf`), `story_audience.dart`, `story_library.dart` (`StoryLibrary`),
    `story_marks.dart` (`StoryMarks`).
  - `stories/stage_sets/stage_sets_model.dart`: `screen_refs.dart` (`screenOfRef`, `screenRefOf`), `stage_set.dart`
    (also `PlacedFigureId`, `StageScreen`, `StageSetId`), `stage_set_drafts.dart` (`DraftHint`, `draftHintOf`),
    `stage_set_from_pictures_use_case.dart` (`PlateChoice`, `PlateNotMade`, `StageSetFromPictures`).
  - `stories/writing/writing_model.dart`: the 17 names `one_tap_story_use_case.dart` takes from `writing.dart`
    (`script_author`, `story_making`, `story_request`, `story_session`, `write_story_use_case`).
- **Providers the barrels export:** 52 on `517fafdf`, none typed by a `data/` class. 45 are typed by a type declared
  in a `domain/` file (notifiers by their state: `AiConnectionState`, `AudienceRules`, `DrawingId?`, `LookChoice`,
  `LookMemory?`). Seven are not: three flags (`aiAccountConnectedProvider`, `aiAllowanceInUseProvider`,
  `aiNeedsSetUpProvider`, `FutureProvider<bool>`) and four ports that are declared in `presentation/` because they
  open screens (`storyEditingProvider`, `storyStageProvider`, `visitLibraryProvider`, `showAudienceProvider`).
  Every barrel export of a `presentation/` file carries a `show` list. The one existing guard is
  `test/architecture/gateway_entry_test.dart` (review G4, a list of forbidden names for the gateway part).
- **Docs drift (M9), on `517fafdf`:** `docs/architecture/architecture.md` line 101 ("One barrel file"), line 211
  ("modules use only each other's barrel file"), line 226 ("whole import closure"); ADR-0023's paragraph "Domain
  purity covers the import closure" and its rejected alternative; ADR-0002 line 44 ("Move modules to pub workspace
  packages when…"); the doc comment of `lib/features/theater/theater.dart` (four of six parts);
  `docs/modules/theater.md` line 13 (`cueStyle`, `captionStyle`, `effectsLook` listed as public while `theater.dart`
  exports none of the three types); `CLAUDE.md`, "Domain code" ("a domain file names what it takes from a barrel
  … (`show`)").

The delivery split (new green, changed yellow). The arrow between the PRs is why the order matters: the rule of PR B
would fail on every line PR A has not moved.

```mermaid
flowchart LR
  subgraph prA ["PR A: refactor/module-model-entries"]
    entries["model entries: 9 new, 5 extended"]
    lines["36 import lines in 27 domain files"]
    report["check_boundaries.py --closure-report, no rule yet"]
  end
  subgraph prB ["PR B: refactor/domain-purity-by-closure"]
    rule["purity rule on the compile closure, show walk removed"]
    guards["port_providers_test, model_entries_test"]
    adr["ADR-0041 and the docs of M9"]
  end
  lines -->|"point at"| entries
  report -->|"must print 0 before"| rule
  rule -->|"keeps pure"| entries
  adr -->|"records"| rule
  classDef new fill:#d4f8d4,stroke:#2e7d32
  classDef changed fill:#fff4c2,stroke:#b58900
  class entries,report,guards,adr new
  class lines,rule changed
```

The level-1 view (`docs/architecture/architecture.md`, §5) and the level-2 views keep their blocks and arrows: every
moved line stays on the dependency it used before.

### Assumptions about the stage-ports PR
T1 checks each one; the right column says what the executor does when it does not hold.

| # | Assumed on `main` | If it differs |
| --- | --- | --- |
| A1 | The stage-ports PR is merged | Not merged: do not start. Report and wait |
| A2 | `stories_model.dart`, `audio_model.dart`, `stories/library/library_model.dart`, `stories/stage_sets/stage_sets_model.dart` exist and are pure as compiled | A missing one is created here (same rules, Decision 2); an existing one is extended, never recreated |
| A3 | Part model entries of `audio` (`playback`, `voices`) exist "as needed" | Create the missing ones (T2) |
| A4 | The 18 lines of the stage parts' domain files and of `story.dart` are moved, so 36 lines in 27 files remain and `effects_model.dart` and `lighting_model.dart` are pure | T1's report is the work list. Extra lines in the stage parts are fixed here the same way, within the limit |
| A5 | The checker knows `moduleModelEntry` (a module-level `<module>_model.dart` is no stray file; other modules and composition roots may import it), walks the compile closure for module model entries, and names `decodeStory`'s pure `data/` file(s) under a key in `architecture-rules.json` | A missing piece is added in T1 (entry kind, who may import) or T5 (the walk); the key's name is taken as found |
| A6 | ADR-0040 exists and says it takes up ADR-0023's rejected alternative for `stories` and `audio` | ADR-0041 takes the next free number and says so; if ADR-0040 does not name ADR-0023, ADR-0041 does |
| A7 | `theater_stage.dart` exports the style types a caller may pass | If not: `docs/modules/theater.md` is corrected to what `theater.dart` and `theater_stage.dart` export; no export is added to `theater.dart` |
| A8 | A module model entry's names are a subset of its barrel's, `decodeStory` excepted | Listed in the notes and as named exceptions of `model_entries_test.dart` (T6) |

## Decisions
| # | Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- | --- |
| 1 | Entry kinds | Three kinds per module (ADR-0041): `<module>_model.dart` (model and ports, pure as compiled), `<module>.dart` (the module's interface for the app, unchanged), `<module>_wiring.dart` (named, **not built**: follow-up 3, the owner decides after "Themes & design"). Parts keep `<part>.dart`, `<part>_model.dart`, `<part>_data.dart` | The review's target. Rejected there: splitting every barrel at once, conditional imports with stubs, pub workspace packages, constructor injection, keeping the `show` walk | review, owner 2026-12-30 |
| 2 | What a model entry is | A module model entry exports only part model entries (or, in a module without parts, `domain/` files), each with a `show` list; a part model entry exports only its part's `domain/` files with `show` lists. A model entry shows **only names its main entry shows** (the module's barrel, the part's `<part>.dart`), so no interface widens; `decodeStory` is the one named exception (stage-ports PR). Main entries keep their own export lines and are not rewritten to re-export the model entry | Additive: no importer must change, no name moves. Rewriting the barrels to re-export would touch every barrel for no gain | review M1, isaqb |
| 3 | Which entries | New: `ai_access/safety/safety_model.dart`; `audio/playback/playback_model.dart`, `audio/voices/voices_model.dart`, `audio/recordings/recordings_model.dart` (those the stage-ports PR did not add); `drawings/rendering/rendering_model.dart`, `drawings/scanning/scanning_model.dart`, `drawings/drawings_model.dart`; `stories/writing/writing_model.dart`; `theater/stage/stage_model.dart`. Extended: `stories_model.dart`, `audio_model.dart`, `stories/library/library_model.dart`, `stories/stage_sets/stage_sets_model.dart`, `drawings/library/library_model.dart`. **Not created:** `ai_access_model.dart` and `ai_access/gateway/gateway_model.dart` (no domain file of another module imports `ai_access`; only `data/` files do, Q1), `theater_model.dart`, `themes_model.dart` | An entry exists only when something imports it ("only where needed", review M1). The review's list named `ai_access_model.dart` and `gateway_model.dart`; the measurement shows their only users are the `data/` files of Q1 | measurement, review |
| 4 | What an entry shows | Exactly the names its importers in this plan need (the lists above), nothing "for later" | Narrow entries; a later importer adds its name in its own change | isaqb |
| 5 | The purity rule | For every `domain/` file, every part model entry and every module model entry, the checker walks the **compile closure** inside `lib/` (every `import`, `export` and `part`; `show` and `hide` ignored; all URIs of a conditional import) and fails on: a `domainForbidden` library; a file in a private layer (`data/`) of any module, the named pure reader files excepted; a `presentation/` file. The message names the shortest chain. `forbidden_chain`'s `show`-following walk is removed, with the checker's docstring paragraph "The chain follows `show` lists" | M2: the compiler works by libraries. With this rule "domain code reaches another part or module only through a model entry or an entry that is pure as a whole" (`script/script.dart`, `resources.dart`) needs no rule of its own: any other entry fails the closure. Rejected: keeping both walks (two definitions of pure) | review M2, M8 |
| 6 | Order | PR A adds the walk as a **report** (`--closure-report`: prints what the rule of Decision 5 would report and exits 0) and moves the lines until it prints none; PR B makes it the rule. Inside PR A bottom-up per module (a part's lines before its model entry is exported further), because the stage-ports PR already checks module model entries by compile closure | `main` stays green after every commit; PR A changes no rule and is reviewable as "import lines only" | owner's scope, review |
| 7 | The provider guard | `test/architecture/port_providers_test.dart`, for every module barrel: every export of a `presentation/` file or of a part entry carries a `show` list; for every shown `…Provider`, the declared type's last type argument (for a function type its return type, `?` dropped) is declared in a `domain/` file under `lib/features`; a type declared in a `data/` file always fails; a provider typed otherwise is a **named exception with its reason** in the test: the three flags and the four screen ports listed above. `gateway_entry_test.dart` stays as it is (its name list is stricter for the gateway part) and lends its `exportsOf` | M6. A Dart test like its neighbours, because the checker sees import paths, not types. Named exceptions keep the list honest: a new flag or screen port is a visible line in a review | review M6 |
| 8 | The entries guard | `test/architecture/model_entries_test.dart`: every export of a model entry (module and part, found by file name) carries a `show` list; every name a **module** model entry shows is shown by its barrel (exceptions: `decodeStory`, and A8's findings) | Keeps Decision 2 true without a reviewer's eye. Part model entries are not compared with their main entries: existing ones may differ, and `theater_entries_test.dart` already trims `effects_model.dart` | isaqb |
| 9 | ADR | **ADR-0041 "Three kinds of module entry, and purity is a compile closure"**, in PR B, accepted with the owner's approval of follow-up 2: the kinds (Decision 1), the five rules of the review's target with which are enforced now (1, 2 for domain code, 4 by the stage-ports PR, 5) and which wait (2 for `data/` code: Q1; 3: wiring), "a module that must run under more than one composition root declares what it needs as its own port" (M4), providers stay Riverpod's injection points, no pub workspace packages for now (revisit if a second app grows beyond the stage). It supersedes ADR-0023's paragraph on purity by `show` lists and generalizes ADR-0040 | The review's proposed ADR; the plan may be deleted, the ADR stays | review, owner 2026-12-30 |
| 10 | Two pull requests | PR A `refactor/module-model-entries`, then PR B `refactor/domain-purity-by-closure` from `main` after PR A merged | One concern each: moved lines, then the rule with its record. If other work merges an impure line in between, PR B's first task finds and moves it | judgement |

### Limits and stop conditions
- **Limit:** in `lib/`, at most 45 existing files with import-line changes only, at most 14 new entry files, export
  lines added to at most 6 existing model entries, and the doc comment of `theater.dart`. Nothing else in `lib/`
  changes: no code line, no main entry's export, no provider, no widget.
- **S1** More than the limit; or a line cannot be made pure by pointing it at a model entry (a domain file needs a
  name that is not defined in a pure `domain/` file); or a main entry would have to lose or gain a name; or a new
  module, a new module or part dependency (`architecture-rules.json`, `allowedDependencies` and `parts` stay as they
  are), moved data ownership, a format change or a new package would be needed. Report the list; push nothing partial.
- **S2** The stage-ports PR is not merged (A1), or what it delivered contradicts Decision 2 or 5 in a way the table
  above does not cover.
- **S3** After the switch a file outside this plan's lists fails for a reason other than an import line (for
  example a `domain/` file that imports `lib/core`): report it, do not widen the rule's exceptions.

## Tasks
Each task ends with a line in "Execution notes" and a commit (Conventional Commits; scopes `ai_access`, `audio`,
`drawings`, `stories`, `theater`, `editor`, `ci` for the checker, `docs`; no `Co-Authored-By`, no `Claude-Session`).
Own worktree `../kritzel-theater-entries`, removed after PR B merges. Local setup: `CLAUDE.local.md`.

### PR A — branch `refactor/module-model-entries`
**T1 — Check the assumptions, add the report**
- Go through A1 to A8 on `main`; note each result. S2 if A1 fails.
- `scripts/check_boundaries.py`: a function that returns, for a file, the shortest chain to a violation of Decision 5
  over the compile closure (memoized per file), and the option `--closure-report`, which prints one line per
  `domain/` file and model entry that would fail ("<file>: <chain>") and a count, and exits 0. Self-test cases for
  the function: a domain file importing a barrel `show` a pure name while the barrel exports a widget file is
  reported; a domain file importing a model entry is not; a model entry whose export is pure by `show` but impure as
  compiled is reported; a `data/` file in the closure is reported, a named pure reader is not; a `part` file counts
  with its library. If A5 lacks it: the entry kind `moduleModelEntry` and that files outside the modules may import
  a module model entry, with self-test cases.
- Check: `python3 scripts/check_boundaries.py --self-test`; `python3 scripts/check_boundaries.py` (unchanged
  result); the report's output in the notes. Expected: 27 files with their own impure line, the files that are impure only through them (at
  most 11) and no model entry; every difference from the table above is listed with its line and where its names are defined.
- Stop: S1 if a reported line names something that is not in a pure `domain/` file.

**T2 — `ai_access` and `audio`**
- `ai_access/safety/safety_model.dart`; the 3 lines of `gateway/domain`.
- `audio/playback/playback_model.dart`, `audio/voices/voices_model.dart` (if missing); the 4 lines of `hints/domain`
  and `recordings/domain`; then `audio/recordings/recordings_model.dart` and `RecordingCatalog`, `RecordingId` in
  `audio_model.dart`.
- Every new entry: SPDX header, a `library;` doc comment like `drawings/library/library_model.dart`'s, `show` lists.
- Check: the report lists no file of `ai_access` or `audio`; `python3 scripts/check_boundaries.py`.

**T3 — `drawings` and `stories`**
- `drawings/rendering/rendering_model.dart`, `drawings/scanning/scanning_model.dart`, the missing names in
  `drawings/library/library_model.dart`, then `drawings/drawings_model.dart`.
- `stories`: the 5 lines of `stage_sets/domain`, the line of `library/domain/story_uses.dart`, the names missing in
  `library_model.dart` and `stage_sets_model.dart`, the 13 lines of `writing/domain`, `writing/writing_model.dart`,
  the 4 lines of `one_tap/domain`; the stage set names and `EditResult`, `Edited` in `stories_model.dart` if missing.
- Check: the report lists no file of `drawings` or `stories`; the boundary check.

**T4 — `theater` and `editor`, deliver PR A**
- `theater/stage/stage_model.dart` (`TheaterClips`); the 5 lines of `performance/domain`; the line of
  `editor/domain/editor_session.dart`.
- Check, repository root: `python3 scripts/check_boundaries.py --closure-report` prints **0**;
  `dart format --output=none --set-exit-if-changed lib test integration_test test_driver`; `flutter analyze`;
  `flutter test`; `python3 scripts/check_boundaries.py` and `--self-test`; `python3 scripts/check_spdx.py`;
  `git diff --stat main -- lib` within the limit, and `git diff main -- lib` shows only import lines, new entry
  files and added export lines.
- `document-with-okf` as the impact check: the module pages' entry lists (`docs/modules/ai_access.md`, `audio.md`,
  `drawings.md`, `stories.md`, `theater.md`) name the new entries; the OKF validator.
- Push, PR (`pr-summary`), `/code-review` at medium effort with confirmed findings fixed, CI green, merge with a
  merge commit, delete the branch, pull `main`.

### PR B — branch `refactor/domain-purity-by-closure`, from `main` after PR A
**T5 — The rule**
- `python3 scripts/check_boundaries.py --closure-report` on the new `main`: lines other work added since PR A are
  moved the same way (within the limit, else S1).
- `scripts/check_boundaries.py`: Decision 5 becomes the rule for every `domain/` file, part model entry and module
  model entry; `forbidden_chain`'s `show` walk, the option `--closure-report` and the docstring's `show` paragraph
  go; the violation's text ends "…; import a model entry". Self-tests: the case "a show list keeps the closure
  pure" becomes a failure case; T1's cases move to the rule; the existing "model entry exports a `data/` file" case
  stays. `architecture-rules.json` changes only if A5's key must cover part model entries too.
- Check: `--self-test`; `python3 scripts/check_boundaries.py` → 0 violations, the size marks unchanged; then prove
  the rule bites: temporarily point one moved line back at its barrel, see the violation with its chain, revert.
- Stop: S3.

**T6 — The guards**
- `test/architecture/port_providers_test.dart` (Decision 7) with "the guard finds" cases like
  `gateway_entry_test.dart`'s: a `presentation/` export without `show`; a provider typed by a `data/` class; a
  provider typed by an undeclared exception; a domain-typed provider, a function-typed one and a notifier pass.
- `test/architecture/model_entries_test.dart` (Decision 8) with its own failure cases.
- Check: `flutter test test/architecture`. A provider that fails and is not one of the seven named ones is reported
  in the notes and the PR with its type, then added as a named exception only if it is a flag or a screen port; a
  `data/`-typed one is S1 (it would need a code change).

**T7 — ADR-0041 and the docs of M9**
- `docs/architecture/adr/0041-three-kinds-of-module-entry.md` (Decision 9) and the ADR index; the entry-kinds
  diagram of the review's "Recommended target structure" goes into the ADR.
- `docs/architecture/architecture.md`: §4 (the entry kinds instead of "one barrel file"), §5 (who imports which
  entry; purity as the compile closure; the module table's entries), §9 (the ADR's line).
- ADR-0023: a note at "Domain purity covers the import closure" and at its rejected alternative, pointing to
  ADR-0041. ADR-0002: a note at the pub workspace sentence, pointing to ADR-0041's decision.
- `lib/features/theater/theater.dart`: the doc comment names the six parts. `docs/modules/theater.md`: the public
  interface per A7. The other module pages: the purity sentence (`docs/modules/drawings.md` line 35 and its like).
- `CLAUDE.md`, "Project specifics": "Modules" (the model entries), "Domain code" (pure as compiled; domain code
  uses model entries, the `show` clause goes), "Boundary check" (the closure rule, the two guard tests).
- `TASKS.md`: this line ticked with the links; the line for follow-up 3 (`wiring-entries`: the owner's decision
  after "Themes & design") and, if Q1 stays deferred, the `data/` lines with it. `docs/log.md`.
- `document-with-okf` as the impact check; the OKF validator; the boundary check (it compares the diagrams).

**T8 — Deliver PR B**
- The gates of T4 (without the report), `scripts/check_licenses.sh`.
- Push, PR, `/code-review` at medium effort, CI green, merge with a merge commit, delete the branch and the
  worktree, pull `main`, the `Done` line.

## Verification
| Acceptance | Check |
| --- | --- |
| 1 pure as compiled, enforced | T4: the report prints 0; T5: the rule passes on `main` and fails on a line pointed back at a barrel; the checker's self-test |
| 2 no entry loses a name | `git diff main -- 'lib/features/*/*.dart' 'lib/features/*/*/*.dart'` shows only new files, added export lines in model entries and `theater.dart`'s comment; `model_entries_test.dart` |
| 3 port-typed providers | `port_providers_test.dart` with its failure cases |
| 4 docs | the OKF validator; `document-with-okf`; the boundary check's diagram comparison |
| 5 nothing changed for the app | `flutter analyze`, `flutter test`, both PRs' `checks` and `platform` (Android phone and tablet) |

Not covered: no iOS run (Dart import lines only; the nightly run covers it); no web build (the web stage spike's
own guard covers its closure).

## Authority
- **Edits:** under `lib/features/`, the import lines of the `domain/` files in the table (and of files T1 or T5
  report beyond it, within the limit), the new and extended model entries of Decision 3, the doc comment of
  `theater.dart`; `scripts/check_boundaries.py`, `architecture-rules.json`; `test/architecture/port_providers_test.dart`,
  `model_entries_test.dart` and adjacent tests; the docs of T4 and T7, `CLAUDE.md`, `TASKS.md`, `docs/log.md`, this
  plan's execution notes.
- **Local runs:** the checks named in the tasks. No `flutter pub get` beyond the lockfile, no install.
- **VCS:** the worktree, the two branches, commits, pushes, the two PRs and their merge commits after green CI;
  branches and worktree removed.
- **Not allowed:** any change to `pubspec.yaml` or the lockfile, to a storage or `.story` format, to
  `allowedDependencies` or `parts`, to a main entry's exports, to `website/`, repository settings; AI requests; spend.
- **Blocking questions:** none. Q1 has a default the executor follows without an answer.

## Questions for the owner
1. **The import lines of `data/` files too?** The review's rule 2 says domain *and* data code reach another module
   through its model entry. This plan enforces it for domain code (36 lines). 26 `data/` files also import an
   impure barrel of another module (17 `ai_access.dart`, 8 `drawings.dart`, 1 `stories.dart`), all without a `show`
   list, so what each uses could not be measured while planning. Moving them would add `ai_access_model.dart` and
   `gateway_model.dart` and one more checker rule. It changes nothing for the web stage or for domain purity; it
   only keeps one module's adapters out of another's compile.
   *Recommendation and default: not in this plan.* Decide it with follow-up 3 (`wiring-entries`): once the barrels
   hold no adapters, these lines are harmless as they are; if you decline follow-up 3, the 26 lines are a small
   plan of their own. ADR-0041 records rule 2 as enforced for domain code and open for `data/` code.
   Say "yes, here" and the plan gets a revision 2 with that task in PR A (about 26 more import lines, 2 entries).

## Review
Revision 1, 2026-12-30 — self-review and an `isaqb-software-architect` check in planning mode: no new module, no
new module or part dependency (every moved line stays on its arrow), no moved data ownership, no main entry changes
its names; entries only where something imports them; the purity rule has one definition after PR B; the ADR records
the third entry kind as named and undecided. Scope approved by the owner (follow-up 2); Q1 open with a default.

## Execution notes (nonbinding)
- 2026-12-30: plan written (revision 1) on `517fafdf`; the review's counts reproduced with a walk over the
  checker's parser (59 of 235 domain files, 54 lines in 43 files, two impure model entries), the 36 remaining lines
  listed, the fix simulated (0 impure). The stage-ports PR is not merged yet.
- 2026-12-30, executing (Opus) in `../kritzel-theater-entries`, branch `refactor/module-model-entries` from
  `origin/main` `1c479121` (stage-ports PR #284, web stage PR #290, Themes plans 7–9, image check, writer size fix
  merged since the plan was written); the branch carries one earlier docs commit (the web stage spike's Done line),
  kept. Worktree clean at the start, no pending changes of others. Q1 keeps its default ("not here"; decided with
  follow-up 3): nothing in the code forces otherwise, no domain file needs `ai_access`.
- T1 done. A1 holds (#284 merged). A2 holds: `stories_model.dart`, `audio_model.dart`, `library_model.dart`,
  `stage_sets_model.dart` exist and pass the module model entry walk. A3 holds: `playback_model.dart` and
  `voices_model.dart` exist. A4 holds with differences: the stage parts' lines are moved, `effects_model.dart` and
  `lighting_model.dart` are pure; the report finds **40 lines in 29 files** (not 36 in 27): the table's 36 plus
  `stories/one_tap/domain/made_together_use_case.dart` (3 lines: `drawings.dart`, `library/library.dart`,
  `stage_sets/stage_sets.dart`; Themes plan 9) and `stories/writing/domain/required_cast.dart` (1 line:
  `stage_sets/stage_sets.dart` show `StageRole`). Impure only through those: `ai_access/gateway` `ai_connection`,
  `ai_model`, `ai_ports`, `ai_problem`, `output_check`; `audio/recordings` `recording_tidier`, `sound_fields` (new);
  `stories/library/story_fields` (new in the list, through `story_uses`); `playable_story`, `sample_stories`,
  `story_library`, `story_versions`, `look_source` are already pure (the stage-ports PR). 37 files reported in all, no
  model entry. Within the limit (45 files). A5 holds: `moduleModelEntry`, the closure walk for module model entries
  and the key `modelEntryReaders` exist. A6 holds: ADR-0040 names ADR-0023's rejected alternative; ADR-0041 is still
  free (ADR-0042 is the image check). A7 holds: `theater_stage.dart` exports `CaptionStyle`, `EffectsLook`,
  `SpeakerCueStyle` (the docs fix in T7). A8: checked in T6. Checker: `model_entry_problems` now calls the shared
  `closure_problems` (same behaviour), `closure_chain` (memoized, every named reader allowed) and
  `--closure-report`; 6 self-test cases (barrel by `show`, model entry, part model entry impure as compiled, `data/`
  file, named reader, `part` file). `--self-test` passes; the boundary check unchanged (0 violations).
- T2 done. New `ai_access/safety/safety_model.dart` (the 8 names `gateway/domain` uses) and
  `audio/recordings/recordings_model.dart` (`RecordingId`, `RecordingCatalog`); `audio_model.dart` shows both (its
  doc comment names them). The 3 lines of `gateway/domain` and the 4 of `hints/domain` and `recordings/domain` point
  at the part model entries (`playback_model.dart`, `voices_model.dart` existed). The report lists no file of
  `ai_access` or `audio` (24 left); boundary check 0 violations; `flutter analyze` of both modules clean.
- T3 done. `drawings`: new `rendering/rendering_model.dart` (`containedInFlat`), `scanning/scanning_model.dart` (the
  12 find-figures names) and `drawings_model.dart` (28 names, all shown by `drawings.dart`); `library_model.dart`
  extended by `ChosenRemoved`, `Scanned`, `FigureCatalog`, `SetupFigure`, `originalPlaces`. `stories`: 27 lines in
  19 files point at model entries (the table's 23 plus `made_together_use_case.dart`'s 3 and `required_cast.dart`'s
  1); new `writing/writing_model.dart` (16 names; the plan said 17, the import shows 16); `library_model.dart`
  extended by `StoryListing` (`story_fields.dart`, made pure by `story_uses.dart`'s line), `stage_sets_model.dart`
  by `stageSetsShowing`, `DraftHint`, `draftHintOf`, `PlateChoice`, `PlateNotMade`, `StageSetFromPictures`; the two
  entries' doc comments lose their "Left out until … (plan module-model-entries)" sentences, now void.
  `stories_model.dart` needed nothing here. The report lists no file of `drawings` or `stories` (4 left, all
  `theater`/`editor`); boundary check 0 violations; `flutter analyze` of both modules clean.
- T4 done (code and checks). New `theater/stage/stage_model.dart` (`TheaterClips`); the 5 lines of
  `performance/domain` and the line of `editor/domain/editor_session.dart` point at `stories_model.dart`,
  `audio_model.dart` and `stage_model.dart` (`stories_model.dart` already showed every name they need, so it is not
  extended). `--closure-report` prints **0**. `git diff origin/main -- lib`: 40 files (33 existing, import or export
  lines and the doc comments of the four extended part entries only; 7 new entries); no main entry changed;
  extended model entries: `audio_model.dart`, `drawings/library/library_model.dart`, `stories/library/library_model.dart`,
  `stories/stage_sets/stage_sets_model.dart` (4 of at most 6). Consequence, recorded on the module pages: with the
  picture-reading stage set names in `stage_sets_model.dart`, `stories_model.dart`'s compile closure grows from 54
  to 104 files (it now holds `drawings_model.dart`'s pure 53), `decodeStory`'s from 46 to 93, `audio_model.dart`'s
  from 9 to 22 (`resources.dart` through `recording.dart`), the stage entry's from 181 to 234 (the guard's range
  100–300 holds); all pure, no adapter, and the web build tree-shakes what it does not use. Gates: `dart format`
  (0 changed), `flutter analyze` (no issues), `flutter test` (all passed, 175 skipped), `check_boundaries.py`
  (0 violations, size marks unchanged: 2 past as before) and `--self-test`, `check_spdx.py`. `document-with-okf`
  impact check done by hand: the module pages `ai_access.md`, `audio.md`, `drawings.md`, `stories.md`, `theater.md`,
  `editor.md` name the new entries and the new closure counts; OKF validator conformant (5 old warnings).
  `/code-review` at medium on the branch: no important findings.
- Intent: push `refactor/module-model-entries`, open PR A (not merged by this session; the coordinator watches CI
  and merges).
- PR A pushed at `13d81be2` and opened as #297 (https://github.com/AlSherif/kritzel-theater/pull/297); runs: CI
  52764446927, Platform 52764447026, CLA 52764447199 (passed). Handed back for CI and the merge; this notes line is
  a local commit only (not pushed, so CI does not rerun), to be cherry-picked onto `refactor/domain-purity-by-closure`.
  Next: PR B (T5–T8) from `main` after #297 merges.
- PR A merged by the coordinator as `e09c8806` (CI green after one rerun of `checks`: a timing flake in
  `test/features/drawings/library_tabs/pick_mode_test.dart:245`, phone landscape, put into `TASKS.md`); the branch
  deleted remotely and locally. PR B: branch `refactor/domain-purity-by-closure` from `origin/main` `e09c8806`,
  PR A's notes commit cherry-picked. `--closure-report` on the new `main` prints 0 (figure lighting #285 added no
  impure line).
- T5 done. `scripts/check_boundaries.py`: one purity rule (`purity_kind`, `closure_problems`) for every `domain/`
  file, part model entry and module model entry: the compile closure may hold no `domainForbidden` library, no
  `presentation/` file and no `data/` file but a named reader (any module's `modelEntryReaders`) and the files beside
  it; the message names the shortest chain and ends "; import a model entry" (model entries: "it exports only files
  whose whole closure is pure"). Removed: `forbidden_chain` (the `show` walk), `model_entry_problems`,
  `closure_chain`, `--closure-report` and the docstring's `show` paragraph (rewritten as "Domain purity is a compile
  closure"). Decisions: what a domain file imports itself stays with the direct rules, so its closure is reported
  from the second file on (as the old walk did; the self-test "reported once, by the direct rule" keeps holding);
  a module model entry now also accepts another module's named reader (one definition of pure; no module but
  `stories` names one); one violation per file (the nearest), where the module model entry check listed every
  problem. Self-tests: "a show list keeps the closure pure" is now a failure case; T1's report cases moved to the
  rule (domain file through a model entry, part model entry impure as compiled, `data/` file through a data entry,
  named reader, `part` file in `presentation/`, a `part` file in `domain/`). `architecture-rules.json` unchanged.
  Checks: `--self-test` passes; the boundary check 0 violations, size marks unchanged (2 past); pointing
  `editor_session.dart` back at `stories.dart` gives "domain/ file's compile closure holds
  'lib/features/stories/library/presentation/stories_tab.dart' (through … -> lib/features/stories/stories.dart);
  import a model entry", reverted. The check runs in 1.8 s.
- T6 done. `test/architecture/port_providers_test.dart` (Decision 7) reads every barrel's exports and the provider
  declarations under `lib/features` (also through a helper such as `findProvider()` and its typedef); value type =
  the last type argument (the first for `.family`), a function type's return type, a collection's element type, `?`
  dropped; declared in `data/` always fails; an unused exception fails too. 74 providers are shown by the barrels
  now (52 when the plan was written); none is typed by a `data/` class. Named exceptions, 20 (the plan's 7 plus 13,
  each a flag, a time mark or a port in `presentation/`): the flags `aiAccountConnectedProvider`,
  `aiAllowanceInUseProvider`, `aiNeedsSetUpProvider`, `oneTapRunningProvider` (new, `bool`); the screen ports
  `storyEditingProvider`, `storyStageProvider`, `visitLibraryProvider`, `showAudienceProvider` and the new
  `showEndDoorsProvider` (`ShowEndDoors`), `pickForOneTapProvider` (`PickForOneTap?`), `stageSetOneTapProvider`
  (`StoryOnStageSetInOneTap?`), `storyInOneTapProvider` (`StoryInOneTap?`), `drawingsItemLinksProvider`,
  `soundItemLinksProvider`, `storiesItemLinksProvider` (`ItemLinks`), `drawingsMadeTogetherProvider`,
  `storiesMadeTogetherProvider` (`OpenItem?`); deviations from "only flags and screen ports": `stageSoundProvider`
  (`StageSound`, ADR-0040's sound port, declared in `presentation/`) and the time marks `newSinceProvider`,
  `newSoundsSinceProvider` (`DateTime`), recorded with their reasons in the test. Decision 7's "every export of a
  part entry carries a `show` list" would fail on `stories.dart`'s `export 'script/script.dart';` (a main entry the
  plan may not change): the guard lets a part entry go without one when it exports no `presentation/` file (pure as
  a whole). `test/architecture/model_entries_test.dart` (Decision 8): every model entry's export has a `show` list,
  except a part entry pure as a whole that the barrel also exports whole (`stories_model.dart`'s `script/script.dart`);
  a module model entry shows only its barrel's names. A8's finding: `stories_model.dart` shows `decodeStory`,
  `StoryFormatException` and `StoryFormatProblem`, which `stories.dart` does not (named exceptions, the
  stage-ports PR's reader). Both guards with failure cases (7 and 5). `flutter test test/architecture`: 98 passed;
  `flutter analyze test/architecture`: no issues.
- T7 done. `docs/architecture/adr/0041-three-kinds-of-module-entry.md` (the kinds, the entry-kinds diagram, the five
  rules with what enforces each now: 1, 2 for `domain/` code, 4 (ADR-0040) and 5 enforced; 2 for `data/` code open
  (Q1), 3 not built) and the ADR index; `architecture.md` §4 (three kinds of entry instead of "one barrel file"), §5
  (who imports which entry, purity as the compile closure, the guards; the module table's interface column names the
  model entries of `drawings`, `stories`, `audio`; the parts' paragraph), §9 (the ADR's line); ADR-0023: notes at
  "Domain purity covers the import closure" and at its rejected alternative; ADR-0002: notes at the pub workspace
  sentence, at the 2026-12-19 note's purity sentence and at the 2026-12-30 amendment. `theater.dart`'s doc comment
  already named the six parts (the stage-ports PR), so it is unchanged; `docs/modules/theater.md`: the style types
  of `TheaterScreen` come from `theater_stage.dart` (A7); `docs/modules/drawings.md`: the purity sentence.
  `CLAUDE.md`, "Project specifics": "Model entries" (the three kinds, who imports which), "Domain code" (pure as
  compiled, the `show` clause gone), "Boundary check" (the closure rule, the two guards). `TASKS.md`: the line
  ticked with PR #297 and PR B, a sub-line for follow-up 3 (`wiring-entries`) and the Q1 sub-line tied to it.
  `docs/log.md`. Left as it is (outside the plan's `lib/` limit): the doc comment of
  `drawings/library/library_model.dart` still says "import closure (ADR-0023)". OKF validator conformant (5 old
  warnings); the boundary check (diagrams) 0 violations.
- T8, `/code-review` at medium on PR B's branch: three findings, all confirmed and fixed in `check_boundaries.py`:
  (1) a reader's permission leaked on: every file reached after a named reader inherited it, so a `data/` file
  beside the reader reached through a `domain/` file passed; now only `data/` files in the crossed reader's folder,
  reached from it through such files, are accepted; (2) a domain file's direct `export`/`part` of a `data/` or
  `presentation/` file was left to the direct rules only; now only a technical library it imports itself is left to
  the direct rule, everything else its closure holds is reported; (3) T5's "any module's reader" widened the module
  model entry rule: now a named reader counts only where a file of its own module imports it (its model entry), for
  every kind, which keeps `audio_model.dart` from reaching `stories`' reader except through `stories_model.dart`;
  model entries list every problem again (domain files the nearest). A first try with "own module's readers only"
  failed on `effects_model.dart`, `lighting_model.dart` and `stage_model.dart`, which reach `stories`' reader
  legitimately through `stories_model.dart`. Three new self-test cases (the leak, a reader imported by another
  module, a domain file exporting a `data/` file). `--self-test` passes; the boundary check 0 violations; pointing
  `editor_session.dart` back at `stories.dart` still fails (reverted at once; it briefly overlapped the running
  `flutter test`, harmless: both imports compile the same code).
- T8 gates on PR B's branch (on `origin/main` `e09c8806`, unchanged since): `dart format` (0 changed), `flutter
  analyze` (no issues), `flutter test` (all passed, 182 skipped), `check_boundaries.py` (0 violations, size marks 2
  past as before) and `--self-test`, `check_spdx.py`, `scripts/check_licenses.sh` (exit 0), the OKF validator
  (conformant). Intent: push `refactor/domain-purity-by-closure` and open PR B (not merged by this session).
- PR B pushed at `67e2786e` and opened as #300 (https://github.com/AlSherif/kritzel-theater/pull/300); runs: CI
  52785359346, Platform 52785359370, CLA 52785359683 (passed). Handed back for CI and the merge (this line is a local
  commit only). After the merge: delete the branch and the worktree `../kritzel-theater-entries`, pull `main`, add
  the `Done` line.
- PR B merged by the coordinator after CI went green: PR #300, merge commit `1fbf51a5`; branch deleted remotely and
  locally, worktree removed.
- Done: PRs #297 (`e09c8806`) and #300 (`1fbf51a5`) merged on 2026-12-30. Not to be resumed.
