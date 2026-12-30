---
type: Plan
title: "M5 · Themes & design · 5/15 · Choosing the look"
description: "Fifth plan of the batch: the part themes/settings. The first-start question 'Who is the app for?' with the four presets drawn in, the settings section 'Look' (preset, the grown-ups' four pencil choices, less motion, sounds) with a live preview, and the app shell's offer of the matching look after a parent changed the AI audience of plan audience-setting. The look never changes the AI audience. German and English, widget, golden and integration tests."
tags: [plan, themes, design, settings, presets, audience, first-start, i18n, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: look-setting
milestone: M5
batch: "Themes & design"
revision: 3
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 5/15 · Choosing the look

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 5. Inputs: the [design system](../design-system.md)
(section 2), [ADR-0031](../architecture/adr/0031-themes-module.md) ("The look and the AI audience are two
settings"), plans 1 to 4 as delivered, and plan
[audience-setting](m5-easy-ai-access-content-safety-2-audience-setting.md) **as it was merged**: this plan expects
`ai_access` to export `currentAudienceProvider` with the audiences `child`, `teen`, `adult` (seen on its branch on
2026-12-24). If it landed differently, only T3 changes; record the adjustment in the execution notes.

Mode **detailed**: a persisted setting's screens, a first-start step in front of every flow, a rule between two
settings of different modules.

**Amendment (revision 3, 2026-12-27, plan [story-audiences](m5-single-story-audiences.md), Decision 9;
[ADR-0039](../architecture/adr/0039-four-story-audiences.md) and ADR-0031's amendment):** the story audiences are
four (`little`, `child`, `teen`, `adult`), and the offer goes both ways. Where this plan says three audiences or
"the look never changes the AI audience", read:
- the table in `lib/app/look_offer.dart` is `little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`, `grown` ↔
  `adult`; an unknown preset or audience maps to no offer;
- **look → story audience (new):** after a look was picked (at the first start or under Settings → Look) and the
  story audience does not match, one sheet offers it ("Make the stories for the little ones too?" / "Auch die
  Geschichten für die Kleinsten schreiben?", with the audience's hint from `ai_access`'s `audienceTexts`; "Yes" and
  "Keep"). "Yes" asks the parent gate unless the sheet is shown behind it (Settings), then writes the audience
  through `currentAudienceProvider`; "Keep" changes nothing. Once per picked look, remembered like the other
  offer (`themes.offeredAudienceFor`). Not shown for the kids' look on an install whose audience is still the
  default;
- **story audience → look:** as T3 describes, with `little` → the little ones' look;
- the look never changes the story audience **by itself**: the test in `test/app/` asserts that the audience
  store is written only after "Yes" and, outside Settings, only after the parent gate was passed; the guard that
  `themes` does not import `ai_access` stays;
- the integration test gains: first start → pick "For the little ones" → the offer → "Yes" → the maths question →
  the AI settings show "For the little ones".

Covered by the owner's approval of plan story-audiences' proposal (2026-12-27: "yes, write the audiences plan as
proposed").

**When and where:** after plan 4 is merged; worktree `../kritzel-theater-next`, branch `feat/look-setting`.

## Outcome and scope
- **Outcome:** a family picks one of four looks at the first start and can change it under Settings → Look; the
  whole app changes at once, without a restart. Parents who set the AI audience are offered the matching look.
- **Acceptance:**
  - first start: the question is shown once, before home; the four cards draw in one after the other, a tap picks
    and continues; "Later" keeps the kids' look; it is never shown again, and never to an install that already has
    drawings or stories (an update);
  - Settings → Look: the four presets with a preview tile, the pencil choices only for the grown-ups (line only,
    shaded, alternating by content, alternating at random), "Less motion" with its explanation (it also follows
    the device), "Sounds";
  - a change applies in the same frame cycle to the open screens (a widget test switches all four);
  - after the AI audience was changed in the AI settings, one sheet offers the matching look ("Also change the
    look?": `child` → Kids, `teen` → Teens and up, `adult` → Grown-ups) with "Change" and "Keep"; it is not shown
    when the look already matches or was offered for this audience before;
  - no code path writes the AI audience from the look (a test in `test/app/` asserts the store is untouched after
    every look change, and the guard in `test/architecture/` finds no import of `ai_access` in `themes`);
  - widget tests at phone and tablet sizes, portrait and landscape, German and English, text scale 2.0; goldens of
    the first-start screen and the Look section in the kids' preset at phone and tablet size;
  - integration test `integration_test/look_setting_test.dart`: first start → pick Teens → home is dark → Settings
    (parent gate) → Look → Kids → home is paper.
- **Non-goals:** no story or stage setting (the theater's caption font is plan 13); no per-child profiles; no age
  stored; the AI audience's own screen is unchanged; no preview of media that are not launch media.

## Repository and architecture
```mermaid
flowchart LR
  first["themes/settings (new): LookFirstStart"] --> choice[("lookChoiceProvider (plan 1)")]
  section["themes/settings (new): LookSettingsSection"] --> choice
  choice --> scope["KritzelThemeScope: the app repaints"]
  hub["lib/app/settings_screen.dart (changed): entry 'Look'"] --> section
  start["lib/app/app.dart (changed): shows LookFirstStart once"] --> first
  aud["ai_access: currentAudienceProvider (plan audience-setting)"] --> offer["lib/app/look_offer.dart (new): offers the matching look"]
  offer --> choice
```
- `themes/settings/presentation/look_first_start.dart`, `look_settings_section.dart`, exported from `themes.dart`
  as `LookFirstStart` and `LookSettingsSection`; the flag `themes.firstStartDone` and the offered audiences
  (`themes.offeredFor`) in the choice store.
- `lib/app/look_offer.dart` listens to `currentAudienceProvider` while the settings hub is open and shows the
  sheet; the mapping lives here, in the composition root, because neither module knows the other.
- "Already has drawings or stories" is asked through the read ports the shell already uses for the library
  (`FigureCatalog`, the story list); the shell passes one boolean to `LookFirstStart`'s gate.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Two settings | The look (four presets, `themes`) and the AI audience (three, `ai_access`) stay apart; the shell only offers the matching look after an audience change | A look must never widen what the AI may write; the audience sits behind the parent gate for that reason | ADR-0031, T3; batch question 2 |
| 2. Who may change the look | First start: anyone holding the device. Afterwards: under Settings, which is behind the parent gate as a whole | Owner: "all selectable by parents"; the first start is a parent's moment | owner |
| 3. Names | "Für die Kleinsten" / "For the little ones", "Für Kinder" / "For kids", "Für Große" / "For big kids and teens", "Für Erwachsene" / "For grown-ups"; the second line names theme and medium ("Zeichenblock · Buntstift"); no ages on the cards | Owner: no age is stored, parents can pick any preset for anyone | round 4 presets board |
| 4. The grown-ups' default | Alternating at random | Owner, 2026-12-23 | owner |
| 5. Existing installs | No first-start question; the look is `kids` until changed | An update must not put a question in front of a family's stories | isaqb |
| 6. Tests | `appOverrides()` marks the first start as done; only `look_setting_test.dart` starts without it | Every integration test starts through `start_app.dart` | repo |
| 7. The offer's memory | One offer per audience value, remembered | No nagging | isaqb |

## Tasks
### T1 — First start
- `LookFirstStart` (heading written with the pen tip, four `DrawnTile`s with the presets' logos, "Later"), the
  flag, the gate in `lib/app/app.dart`, `appOverrides()`; ARB strings in `lib/core/l10n/app_en.arb` and
  `app_de.arb`.
- Check: widget tests and goldens per Acceptance; the integration test's first half.

### T2 — Settings → Look
- `LookSettingsSection` with the preview tile and the switches; the entry in `lib/app/settings_screen.dart`
  (first in the hub); ARB strings.
- Check: widget tests (all four presets live, pencil choices only for `grown`, text scale 2.0); the golden; the
  integration test's second half.

### T3 — The offer
- `lib/app/look_offer.dart` and its strings; the mapping table with unknown audiences mapping to no offer.
- Check: `test/app/look_offer_test.dart` (shown once per audience, not when matching, never writes the audience);
  the guard test.
- Stop if: `ai_access` exports no way to watch the audience. Then propose the smallest export to the owner instead
  of reading its preferences.

### T4 — Docs and delivery
- `docs/modules/themes.md` (the part `settings`), `docs/architecture/architecture.md` (§5: the shell's row),
  the glossary (the presets' names in German and English), FIRST_DRAFT.md if a wording was decided here, the
  design system (section 2), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/library-filter-sort`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` (Android phone and tablet, the new integration
test included) green. Deferred to the owner: the first start on the iPhone and the iPad (delete the app first),
each preset picked once; the offer after changing the AI audience.

## Authority
Repository edits in `lib/features/themes/**`, `lib/app/**`, `lib/core/l10n/*.arb`, `test/**`, `integration_test/**`,
`docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. No new dependency, no AI spend. VCS writes as the batch pipeline describes.
Blocking questions: none (batch question 2, two settings: answered yes by the owner on 2026-12-25).

## Execution notes (nonbinding)
- rev 3; the plan's baseline is 06016929, executed on `feat/look-setting` from `origin/main` 3609b266 (plans 1 to 4
  merged: #254, #260, #262, #266) plus plan 4's unpushed `Done` commit 1aee8771, kept. No uncommitted changes at the
  start. 2026-12-29.
- Adjustments to what plans 1 to 4 and plan story-audiences delivered, and decisions (one line each, with the reason):
  - `ai_access` exports `currentAudienceProvider` with four audiences, as the amendment expects: T3's stop condition
    does not apply.
  - Decision 6 adapted: not `appOverrides()` marks the first start as done (the real app runs through it too). The
    look's memory is null unless the shell read the store (`initialLookMemoryProvider`), and without a memory nothing
    is asked and nothing is offered. So every widget test and every device test skips the question and the offers
    without touching `start_app.dart`; `look_setting_test.dart` reads the memory as `runKritzelTheater` does.
    Reason: fails quiet for all ~44 device test files and every lab, and no existing test changes.
  - `themes.firstStartAsked` added beside `themes.firstStartDone`: the sample pack fills the library right after the
    first frame, so an install that closed the app on the question would look like an update at its next start.
  - "Has drawings or stories" is decided before the first frame in `lib/app/look_start.dart` (through
    `figureCatalogProvider` and `storyLibraryProvider`), not passed as a boolean to `LookFirstStart`: the question
    must be there in the first frame, before the sample install starts. A library that can't be read asks nothing.
  - The memory is its own small type and port (`LookMemory`, `LookMemoryStore`) beside `LookChoice`, in the same
    preferences store: the choice's equality and its three test fakes stay as they were.
  - Both offers show when the parent is back on the settings hub (or on the start screen after the first start), not
    at the moment of the change: a sheet in the middle of the AI settings or of trying looks covers what the parent
    is doing (and the device tests' flows). The hub listens to `currentAudienceProvider` while it is open, as the
    plan says, and offers once it is the screen on top; a write that lands late is offered then.
  - The audience's hint in the offer comes from the ARB keys (`audienceLittleHint` …), not from `ai_access`'s
    `audienceTexts`: that function is not exported and `lib/features/ai_access/` is outside this plan's paths.
    Follow-up in `TASKS.md`.
  - A stored story audience this version doesn't know, or one that can't be read, gets no offer (the table has no
    row for it).
  - `components` gained what the chooser needs: `PresetLookScope` (one preset's look for a subtree, like
    `ParentAreaScope`), `DrawnTile(caption:, selected:)`, `ScreenHeading(penTip:)` / `WrittenText(showPenTip:)`.
    The part `settings` may not import `media` (`parts.themes`), so the draw-in is set through the scope.
  - The logos start 320 ms apart on a clock, not one when the previous is done: a logo that is not loaded yet never
    says it is done.
  - The grown-ups' card says "Bleistift" / "Graphite": the bundled media are named "Bleistift, nur Linien" and
    "Bleistift, schattiert", and `assets/themes/` is outside this plan's paths. Follow-up in `TASKS.md`.
  - `MaterialApp.themeAnimationDuration` is zero: the default 200 ms fade between two looks' Material themes broke
    "a change applies in the same frame cycle" (the components switch at once, the Material colours lagged).
  - The settings screens are not yet in `ParentAreaScope` (plan 13 moves them); the Look screen changes its look
    with the choice like every other screen, and the preview tile shows the chosen look either way.
  - Goldens: four boards at pixel ratio 1 (`look_first_start_kids_{phone,tablet}`, `look_section_kids_{phone,tablet}`;
    the tablet's first start at 1024 × 768), in German, with reduced motion so nothing is caught half drawn.
  - The device test goes beyond the plan's two flows: a restart in between (the choice and the answered question
    survive, read as the app reads them) and the audience → look offer on the hub.
  - `CLAUDE.md` ("Project specifics": `themes`' parts) is stale but outside this plan's paths: follow-up in
    `TASKS.md`. `story_audience_test.dart`'s follow-up is left alone (`ai_access`, outside the paths); the new offers
    and the device test wait for the stored audience and never rely on the write being instant.
- T1 done — `LookFirstStart`, `LookMemory` and its store keys, the gate in `lib/app/app.dart` and
  `lib/app/look_start.dart`, ARB strings; `flutter test test/features/themes/look_memory_test.dart
  test/features/themes/settings test/app/look_start_test.dart` pass (goldens rendered locally as previews; the files
  come from `goldens.yml`). Commits bdced7a3, 1a1ba795.
- T2 done — `LookSettingsSection`, `LookSettingsScreen`, the hub's entry "Look" (first after the language);
  `look_settings_section_test.dart` passes (all four looks live in one frame cycle, pencil choices for `grown` only,
  text scale 2.0).
- T3 done — `lib/app/look_offer.dart`; `test/app/look_offer_test.dart` (28 tests) and the guard in
  `test/architecture/themes_use_guard_test.dart` pass.
- Device test: `integration_test/look_setting_test.dart` passes on a local Android phone emulator (API 34, Pixel 7
  profile, animations off, `--flavor play`, the suite binary as CI builds it).
- Intent (remote write): push `feat/look-setting` to `origin` (no pull request yet, so no CI run), then run
  `goldens.yml` on the branch for the four new golden files.
- Result: pushed aa9279b2; Goldens run 52515486668 green, its artifact `look-goldens` gave the four new files
  (the 109 existing ones byte-identical), committed.
- Local device runs (own emulators, API 34, animations off, `--flavor play`, the suite binary as CI builds it; both
  removed afterwards): Pixel 7 profile: `look_setting_test`, `app_test`, `story_audience_test`, `look_motion_test`,
  `ai_settings_test`, `stories_test` pass; Pixel Tablet profile: `look_setting_test`, `app_test`,
  `story_audience_test`, `look_motion_test`, `ai_settings_test` pass. The existing files show no first-start question
  and no offer. Three fixes to the new device test on the way: wait for the cards (the definitions load), wait for
  the sheet's button instead of the sheet, bring the audience choice into view right before the tap (the AI settings
  still move while they load).
- `/code-review` (medium): six findings, all confirmed and fixed: (1) an offer is noted once its sheet was answered
  or closed, not when it opened, and a "Yes" that ended at the parent gate is no answer; (2) an audience tried and
  set back offers no look; (3) the first-start question counts as answered only once the picked look is saved;
  (4) the reading of the library before the first frame is bounded (5 s, then no decision); (5) the preview takes
  no focus; (6) the golden files (from the Goldens run). Tests for each.
- T4 done — docs (module page, architecture §5 and §8, design system section 2, glossary, plans index, log),
  `TASKS.md` (ticked, the owner's checks, three follow-ups), FIRST_DRAFT.md (wordings and behaviour decided here).
  Gates: format, analyze, `flutter test`, boundaries (0 violations; `PAST MARK lib/features/stories/writing`, not
  this plan's), SPDX, licences, website, store texts, release texts, the runner's self-test, the docs validator
  (conformant, the 5 known warnings).
- After the review fixes: `flutter test` passes (5744 tests, 167 skipped: the goldens off Linux and the known
  skips); `look_setting_test` passes again on both emulators with the fixed build (phone: one attempt ended with
  "app restarted" on the cold emulator under load, the known emulator behaviour CI retries; the next run passed).
- Intent (remote write): push the branch and open the pull request `feat(themes): choosing the look`; no merge by
  this session (the coordinator watches CI and merges). The `Done` line follows on `feat/library-filter-sort`.
- Result: pushed 1e1f49f0; pull request #267 (https://github.com/AlSherif/kritzel-theater/pull/267). CI runs on
  that head: CI 52521180162, Platform 52521179965, Goldens 52521180145, CLA 52521180030. Not merged by this
  session. This line is an unpushed notes commit (a push would rerun the platform run): it goes to
  `feat/library-filter-sort` with the `Done` line after the merge.
- Done: merged as PR #267 (merge commit 0b9c4433, 2026-12-29; one rerun of the known `cut_out_model` timeout). Not to be resumed.

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T3: the look and the
AI audience are two settings). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: none in scope; the next branch is `feat/library-filter-sort` (plan 6).

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.

Revision 3 (2026-12-27, plan [story-audiences](m5-single-story-audiences.md)): the amendment above: four story audiences in the shell's table and the look's offer of the matching story audience behind the parent gate. No other change; covered by the owner's approval of that plan's proposal ("yes, write the audiences plan as proposed") and approved with that plan's pull request.
