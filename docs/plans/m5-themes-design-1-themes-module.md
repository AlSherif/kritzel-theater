---
type: Plan
title: "M5 · Themes & design · 1/15 · The module themes, its definitions and fonts"
description: "First plan of the batch: ADR-0031 built. The top-level module themes with its four enforced parts, the look's definitions as versioned files (themes, media, presets) with a tolerant reader and a JSON Schema, the reading fonts and the pen fonts' stroke data with their licence texts, the family's choice in shared_preferences, the boundary rules with foundationModules, and the golden test harness proven on macOS and Linux. Nothing on screen changes yet."
tags: [plan, themes, design, modules, definitions, fonts, licences, golden-tests, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: themes-module
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 1/15 · The module themes, its definitions and fonts

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 1; with plans 2 to 4 it replaces the M5 line "UI design
system from the chosen direction". Inputs: the [design system](../design-system.md),
[ADR-0031](../architecture/adr/0031-themes-module.md) (accepted by the owner 2026-12-25), FIRST_DRAFT.md "UI
design, rounds 3 and 4".

Mode **detailed**: a new top-level module, new boundary rules, a new persisted setting, third-party fonts.

**When and where:** after the batch "Lights & stage" is closed (owner, 2026-12-26: "Lights & stage" first, then this
batch, then plan B); worktree `../kritzel-theater-next`,
branch `feat/themes-module` from `origin/main`. The baseline is the planning commit; rebase the facts below on what
`main` holds then (the part list of `ai_access`, the checker).

## Outcome and scope
- **Outcome:** `lib/features/themes/` exists with the parts `definitions`, `media`, `components`, `settings`
  (the last three hold only their entry file until plans 2, 3 and 5). The app can load the four presets, three themes
  and five medium definitions from `assets/themes/`, knows the family's choice (default `kids`), bundles the five
  reading fonts and four pen fonts with their licences, and has a golden harness. No screen looks different.
- **Acceptance:**
  - `python3 scripts/check_boundaries.py` passes with `themes` in the rules and the level-1 diagram, and its
    `--self-test` covers `foundationModules`;
  - reader tests: the bundled files load; an unknown key is kept; a definition with an unknown renderer or a broken
    value is skipped and reported while the rest load; a preset that names a missing theme, medium or font falls
    back to `kids`;
  - the choice store keeps an unknown preset id and reports `kids` as the one to show;
  - a test fails when a file in `assets/themes/fonts/` or `assets/themes/strokes/` has no licence text and credit
    beside it, and the app's licences page lists each font;
  - one golden (a swatch board per preset: ground, ink, palette, a line of each reading font) passes locally on
    macOS and in CI on Linux with the same files.
- **Non-goals:** no painter (plan 2), no components or theme applied to `MaterialApp` (plan 3), no settings screen
  (plan 5), no icons beyond the definition format (plans 3 and 14), no sounds (plan 4).

## Repository and architecture
```mermaid
flowchart LR
  subgraph themes_["themes (new)"]
    defs["definitions (new): model, rules, reader, schema, choice store"]
    media["media (new, empty entry)"]
    comps["components (new, empty entry)"]
    sett["settings (new, empty entry)"]
  end
  assets[("assets/themes (new): themes, media, presets, fonts, strokes")] --> defs
  prefs[("shared_preferences: themes.* (new)")] --> defs
  media --> defs
  comps --> media
  sett --> comps
  shell["app shell (changed): registers the font licences"] --> themes_
  rules["architecture-rules.json, check_boundaries.py (changed): foundationModules"]
```
The level-1 diagram gains the block `themes` and the note from ADR-0031; no arrows into it are drawn.

- **Model** (`definitions/domain/`, pure Dart; colours are 32-bit integers, no `dart:ui`):

```dart
extension type const PresetId(String id) { static const kids = PresetId('kids'); /* little, teens, grown */ }
final class LookPreset {      // one audience preset
  final PresetId id; final Map<String, String> names;   // by language code
  final String theme, medium, readingFont, penFont, iconForm, logo;
  final int ground, ink; final List<int> palette;
  final double penWidth, iconPace; final bool twoPasses, dark;
  final Map<String, Object?> extras;                    // unknown keys, kept
}
final class ThemeDefinition { final String id, shapes; /* paperStrips | bookPages | neonMarks */ ... }
final class MediumDefinition { final String id, renderer; final Map<String, double> settings; ... }
final class LookCatalog {     // what was read, with fallbacks
  LookPreset presetOrDefault(PresetId id); List<LookPreset> presets; List<DefinitionProblem> problems;
}
abstract interface class LookSource { Future<LookCatalog> load(); }
enum GraphiteUse { line, shaded, byContent, random }   // a closed list with the fallback random
final class LookChoice { final PresetId preset; final GraphiteUse graphite; final bool lessMotion, sounds; }
abstract interface class LookChoiceStore { LookChoice read(); Future<void> write(LookChoice choice); }
```
- **Files:** `assets/themes/{themes,media,presets}.json`, each
  `{"format": "kritzel-theater.themes", "version": 1, "definitions": [...]}`; schema
  `lib/features/themes/definitions/data/schema/themes.v1.schema.json` (no `additionalProperties: false`). The values
  are the design system's tables (sections 2 to 4, 6).
- **Fonts:** `assets/themes/fonts/<Family>/` with the font file, `LICENSE.txt` and `credits.txt`; declared under
  `fonts:` in `pubspec.yaml`. `assets/themes/strokes/<id>.json` (`hsans`, `tech`, `osmo`, `relief`) with
  `LICENSE.txt` and `credits.txt` beside them, made by `tool/themes/strokes/convert.py` (the design work's
  `fontconv.py`, cleaned up) from the fonts' SVG sources, which are fetched by the script and not committed.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Module and parts | As ADR-0031 | The owner's approval of the ADR | ADR-0031 |
| 2. Diagram arrows | `foundationModules: ["themes"]` in `architecture-rules.json`: the block must be in the level-1 diagram, arrows into it need not be; `allowedDependencies` still lists `themes` for each of the six modules | Six more arrows make the diagram unreadable; leaving the module out of the rules would stop the checks of its entry, layers and parts | ADR-0031, T4 |
| 3. Who may import it | Only `presentation/` and `lib/app`; guard test `test/architecture/themes_use_guard_test.dart` | A look in a module's data or domain code is a misplaced rule | ADR-0031 |
| 4. Default preset | `kids` | Zeichenblock and the kids are the design's first and main case | owner, build order |
| 5. Grown-ups' reading font | Playpen Sans; Coming Soon stays bundled as its fallback | The owner named both; Playpen Sans has every German letter and several weights | owner Q11 |
| 6. OFL-1.1 | Allowed for fonts; `CLAUDE.md` "Hard rules" gains the sentence; the stroke files made from OFL fonts stay under OFL-1.1 and say so | Owner, 2026-12-22: "yes". A hard-rule change, covered by that answer and the batch's approval | owner Q4 |
| 7. Reserved font names | The app shows no font name to families; the stroke files are named by our ids (`tech`, `osmo`, `relief`, `hsans`) and their credits name the original fonts as sources | OFL forbids a changed font from carrying a reserved name | OFL-1.1 |
| 8. Hershey Sans | Shipped under the Hershey fonts' terms with their credit line, as the owner agreed (batch question 3, 2026-12-25: yes) | Its terms are permissive but are not one of the listed licences | owner, 2026-12-25 |
| 9. Golden files | PNG under `test/features/themes/goldens/`, at most 400 × 300 logical pixels each at pixel ratio 2, compared by `test/support/golden.dart` with a tolerance of 0.5 % of pixels; the bundled fonts are loaded by the harness | Small files in a public repository; macOS and Linux differ in anti-aliasing | ADR-0031, T7 |
| 10. If macOS and Linux differ by more | Linux is the reference: the goldens are written by a `workflow_dispatch` job that uploads them as an artifact, and the local run skips the comparison with a printed note | A check that only passes on one machine must say so | T7 |

## Tasks
### T1 — Accept the ADR, scaffold, rules
- Set ADR-0031 to accepted with the owner's words; `adr/index.md`.
- `lib/features/themes/themes.dart` and the four parts' entries (`<part>/<part>.dart`, SPDX headers); only
  `definitions` gets content in this plan.
- `architecture-rules.json`: `themes: []` and `themes` added to `ai_access`, `audio`, `drawings`, `stories`,
  `theater`, `editor`; `parts.themes`; `partDiagrams.themes`; `foundationModules`.
- `scripts/check_boundaries.py`: the key (Decision 2) with a self-test case; the level-1 diagram and its note in
  `docs/architecture/architecture.md`; `docs/modules/themes.md` with the level-2 diagram (`%% arch:level-2 themes`).
- `test/architecture/themes_use_guard_test.dart` (Decision 3).
- Check: `python3 scripts/check_boundaries.py` and `--self-test`; the guard test.
- Stop if: the ADR is not accepted.

### T2 — Definitions
- The model, `LookCatalog` with fallbacks and `DefinitionProblem`, the rules that need no painter
  (`paceFor(preset, firstVisit)`, the time limits, `graphiteVariantFor(use, picturesScreen, random)`), in
  `definitions/domain/`.
- The reader and schema in `definitions/data/`, `BundledLookSource`, the three files in `assets/themes/`,
  `pubspec.yaml` assets; `lookCatalogProvider` in `definitions/presentation/`.
- Check: unit tests per Acceptance; a schema test validates the bundled files; the rules' tests reuse the look
  check's cases (5 s limit with pen lifts, 2.5 s later, one random draw per visit with a seeded generator).

### T3 — Fonts and licences
- Fetch the five reading fonts from `github.com/google/fonts` at pinned commits (the script records URL and hash
  in `assets/themes/fonts/sources.json`); commit font files with licence and credits.
- `tool/themes/strokes/convert.py` and the four stroke files with licence and credits. Read each source's real
  licence notice: the copy in the design work folder holds only the OFL template for the EMS fonts.
- `registerThemeLicences()` (exported; called by the shell where the voice licences are registered) adds every
  font to the licences page.
- `test/features/themes/font_licences_test.dart` (Acceptance); `CLAUDE.md` "Hard rules" (Decision 6).
- Check: the test; `flutter build apk --debug` contains the fonts (asset manifest).
- Stop if: a font's real licence is neither Apache-2.0 nor OFL-1.1 (nor, for Hershey, as Decision 8 was answered),
  or a source can't be fetched at a pinned revision.

### T4 — The family's choice
- `PreferencesLookChoiceStore` (`themes.preset`, `themes.graphite`, `themes.lessMotion`, `themes.sounds`) in
  `definitions/data/`; `lookChoiceProvider` (a notifier) and `currentPresetProvider`; an override in
  `lib/app/app_overrides.dart` only if the integration tests need a fixed choice.
- Check: store tests (round trip, unknown id kept, defaults `kids`, `random`, motion as the device, sounds on).

### T5 — Golden harness
- `test/support/golden.dart`: `loadThemeFonts()`, `goldenSizes` (phone 390 × 844, tablet 1024 × 1366, both ways
  round), the tolerant comparator, `expectGolden(tester, name)`.
- `test/features/themes/goldens/swatches_<preset>.png` from a test-only swatch widget.
- Check: `flutter test test/features/themes` locally and in CI; if they differ beyond the tolerance, Decision 10.

### T6 — Docs and delivery
- `docs/architecture/architecture.md` (§5 table row, dependency rules, §8 "The look", §9, §11 two toolkits),
  `docs/modules/themes.md`, `docs/modules/index.md`, the glossary (theme, medium, preset, look), the design system's
  status line, `CLAUDE.md` "Project specifics" (modules, allowed dependencies, parts, commit scope `themes`),
  `TASKS.md`, `docs/log.md`; `document-with-okf` as the impact check.
- Batch pipeline; next branch `feat/media-painter`.

## Verification
All gates of `CLAUDE.md` "Build & test" (format, analyze, `flutter test`, boundaries, SPDX, licences); CI `checks`
and `platform` (Android phone and tablet) green. No iOS run needed: fonts are Dart-side assets, no native change.
Deferred: none.

## Authority
Repository edits in `lib/features/themes/**`, `lib/app/**` (licence registration, overrides), `assets/themes/**`,
`pubspec.yaml`, `tool/themes/**`, `scripts/check_boundaries.py`, `architecture-rules.json`, `test/**`, `docs/**`,
`TASKS.md`, `CLAUDE.md`. Network: fetching the fonts from their public sources at pinned revisions. No new Dart
dependency. No AI spend. VCS writes as the batch pipeline describes. Blocking: none (ADR-0031 accepted and batch
question 3, Hershey, answered yes by the owner on 2026-12-25).

## Execution notes (nonbinding)
- Start (2026-12-28): worktree `../kritzel-theater-next`, branch `feat/themes-module` from `origin/main` at ac53533b
  (with the two notes commits of plan review-fixes-lights-stage on top, kept). No uncommitted changes before the first
  edit. Since the baseline, main gained review-fixes-lights-stage (PR #251, size marks in the checker) and
  writer-pipeline (#248); nothing in this plan depends on them beyond the checker's new `sizeMarks` (kept as is).
- T1 done (05d8c0d5, 550de807): ADR-0031 was already accepted and in `adr/index.md` (nothing to change);
  `foundationModules` in the checker with five self-test cases (arrow left out, missing without the key, block still
  needed, a drawn arrow still checked, level 2 unchanged); `architecture-rules.json` (`themes: []`, `themes` for the
  six modules, `parts.themes`, `partDiagrams.themes`, `foundationModules`); the level-1 block with its note; the module
  page with the level-2 diagram; guard `test/architecture/themes_use_guard_test.dart` (also covers `lib/core`, which
  imports no module anyway). The empty part entries hold a library comment and `library;`.
- T2 done (550de807): model, catalog, reader, schema, rules, bundled source, providers; 23 reader and rule tests.
  Decisions: (a) the plan's sketch had no field for the grown-ups' second medium: `LookPreset.shadedMedium`
  (`graphiteShaded`), and `readingFontFallbacks` (`["ComingSoon"]`, Decision 5) instead of a font list in code;
  (b) `paceFor(preset, thing, firstVisit:)` takes a `DrawnThing` (heading, icon, logo), because icons and logos have
  their own paces and limits; `fitWriting`/`writingSeconds` port the look check's fit (8 % kept in hand, lifts at most
  40 % of the limit, at most 520 ms a lift); (c) "one random draw per visit" is `ScreenVisits.enter(screen)` →
  `ScreenVisit(first, shadedDraw)` and `graphiteVariantFor(use, picturesScreen:, visit:)` takes the visit instead of a
  `Random`, so every element on a screen shares the draw; (d) the catalog checks references (theme, medium, shaded
  medium, reading font, pen font) in `LookCatalog.of`; a missing `kids` is replaced by `builtInKidsPreset` with
  built-in Zeichenblock and coloured pencil, so the app always has a look; (e) theme fields beyond `shapes` (`ground`,
  `figureEdge`, `screenChange`, `settings.stickerRim`) are open words from the design system's section 3; media carry
  the look check's renderer statistics as `settings`; (f) the names `LookCatalog`, `LookSource`, `BundledLookSource`
  and `lookCatalogProvider` repeat names inside `theater/looks` (scene looks, ADR-0028); kept as the plan names them,
  since neither barrel exports the theater's and `show` lists keep them apart.
- T4 done (550de807): `PreferencesLookChoiceStore` and the providers; 7 tests. Deviation: `LookChoiceStore.read()` is
  async (`Future<LookChoice>`), as every `shared_preferences` store in the app; the first frame gets the choice through
  `initialLookChoiceProvider`, which the shell overrides after reading the store before `runApp`, like the app's
  language. The shell does not read it yet: nothing shows the look before plan theme-components, which wires it. No
  override in `app_overrides.dart` (no integration test needs a fixed choice yet).
- T3 done (50fec649): `tool/themes/fetch_fonts.py` (google/fonts at d50d12f1, URL and SHA-256 per file in
  `assets/themes/fonts/sources.json`, `--check` without network; it stops on a licence other than Apache-2.0 or
  OFL-1.1) and `tool/themes/strokes/convert.py` (EMS Tech, EMS Osmotron and Hershey Sans 1-stroke from
  `gitlab.com/oskay/svg-fonts` at 8c71f2d9, Relief SingleLine from `isdat-type/Relief-SingleLine` at 01dfc577; the
  OFL texts of the originals, Architects Daughter and Orbitron, from google/fonts, since the collection's own OFL.txt
  is only the template; Hershey's terms quoted from the SVG's metadata). Adjustments: (a) each stroke file has its own
  `<id>.LICENSE.txt` and `<id>.credits.txt` beside it instead of one shared pair, because the four have three
  different licence notices; (b) Playpen Sans' file `PlaypenSans[wght].ttf` is kept as `PlaypenSans-Variable.ttf`
  (brackets in asset paths), recorded in its credits; it is the variable font of google/fonts, 1.5 MB; (c) font
  families are the ids without spaces (`PermanentMarker`, `ComingSoon`, `PlaypenSans`); (d) the check "the APK
  contains the fonts" ran as `flutter build bundle` (the same asset and font manifests, without the 15-minute native
  Android build): FontManifest lists the five families, the stroke and licence files are in `flutter_assets`. The
  stroke files lack „ in three fonts and ẞ in all (the design system's known gaps). OFL-1.1 for fonts added to
  CLAUDE.md "Hard rules" (Decision 6). `registerThemeLicences()` called by `runKritzelTheater`.
- T5 done (091edf3d): `test/support/golden.dart` (`loadThemeFonts`, `goldenSizes`, `TolerantGoldenComparator` at
  0.5 % of pixels over Flutter's own pixel comparison, `setGoldenView`, `expectGolden`), four goldens
  `swatches_<preset>.png` (400 × 300 at ratio 2, about 42 KB each), written and passing on macOS. Linux: CI's `checks`
  job runs them on the same files; no local Linux run (Docker isn't running here and pulling an image is outside the
  plan's network authority). If CI differs beyond the tolerance, Decision 10 follows (a `workflow_dispatch` job writes
  Linux goldens, the local run skips with a note).
- T6 done (cac9f10b): architecture §4 to §12, the module page and index, the design system's status, CLAUDE.md's
  project specifics, `TASKS.md` (ticked), `docs/log.md`; `document-with-okf` impact check: one more finding, the
  subdomain table in §4, fixed; OKF validator conformant (5 old warnings).
- Gates (2026-12-28, macOS): format, analyze (no issues), `flutter test` (5,327 passed, 35 skipped; three failed in
  that run: the store-build guard's asset list, which needed the look's files as a deliberate edit, fixed in
  e176c344, and two new tests edited while the run was going, passing since), boundaries with `--self-test`, SPDX,
  licences, website and store texts, `fetch_fonts.py --check`. `/code-review` (medium): two findings, both fixed in
  28f752f8 (saves of the look could interleave and a failed save kept an unsaved look: saves now run one after
  another and a failure goes back; the read-once cache held any `BundledLookSource`'s catalog and a failed read: only
  the app's own source, only a read without problems). Merged `origin/main` (PR #252, docs; `docs/log.md` kept both).
- Intent: push `feat/themes-module` to `origin` and open the PR against `main` (no merge; the coordinator watches CI).
- Pushed 32d6269a; PR #254 (https://github.com/AlSherif/kritzel-theater/pull/254); CI runs 52346910167 (CI), 52346910130
  (Platform), 52346910297 (CLA). Waiting for CI; not merged.
- CI run 52352647260 (head 485b846f, the coordinator's merge of PRs #252/#253): `checks` failed on the swatch goldens,
  macOS-written files 8.9-9.4 % off on Linux, far past the 0.5 % tolerance. Decision 10 applied (021096ac, ba04241b,
  56d40792): Linux is the reference; `test/support/golden.dart` compares (and writes) only on Linux, elsewhere it
  renders, finds the widget and marks the test skipped with a note; a test checks every preset has its file; the new
  workflow `.github/workflows/goldens.yml` (`workflow_dispatch`, and `pull_request` on the look's paths) runs
  `flutter test --update-goldens test/features/themes` on ubuntu-latest and uploads the artifact `look-goldens`.
  Route for the Linux goldens: the workflow's `pull_request` run on this branch (a `workflow_dispatch` workflow can
  only be dispatched once it is on `main`), its artifact downloaded and committed. Local Linux via Docker not taken
  (pulling an image is outside the plan's network authority). Docs: architecture §8 and the module page.
- Intent: push the Decision 10 commits, let `goldens.yml` write the Linux goldens on the PR, commit them and push.
- Pushed 1a9b88d2 (runs 52360616695 Goldens: success, 52360616469 CI, 52360617206 Platform). The four Linux PNGs from
  the artifact `look-goldens` looked at (bundled fonts, right colours) and committed (f3cb31f5).
- Intent: push the Linux goldens (no merge; the coordinator watches CI).
- Pushed 0c710866; runs 52361054428 (CI), 52361054517 (Platform), 52361054438 (Goldens), 52361047761 (CLA). PR #254's
  body updated (Decision 10, links at the new head). Waiting for CI; not merged.

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, findings T1–T9 in
ADR-0031). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: none in scope; Decision 8 and the blocking line carry the owner's answers (ADR-0031 accepted, Hershey Sans allowed with its credit line).

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
- Done: merged as PR #254 (merge commit 4e304937, 2026-12-28; the Linux goldens by Decision 10, written by `.github/workflows/goldens.yml`; one Android tablet shard lost its emulator once and passed on its rerun). Not to be resumed.
