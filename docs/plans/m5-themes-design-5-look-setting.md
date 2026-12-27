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

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T3: the look and the
AI audience are two settings). Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: none in scope; the next branch is `feat/library-filter-sort` (plan 6).

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.

Revision 3 (2026-12-27, plan [story-audiences](m5-single-story-audiences.md)): the amendment above: four story audiences in the shell's table and the look's offer of the matching story audience behind the parent gate. No other change; covered by the owner's approval of that plan's proposal ("yes, write the audiences plan as proposed") and approved with that plan's pull request.
