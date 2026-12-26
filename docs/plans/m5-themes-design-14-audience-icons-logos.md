---
type: Plan
title: "M5 · Themes & design · 14/15 · Icons and logos per audience"
description: "Tenth plan of the batch: the drawings. The icons the app uses most in all four audience forms (round paint blobs, pencil drawings, street-art marks, fine sketches), the rest in the common form, each checked at its real size in its medium; the owl logo per preset and the grown-ups' easel; and a provisional app icon and splash screen from the owl logo, final only after the trademark search. Only definition files and native icon assets change: no screen is touched."
tags: [plan, themes, design, icons, logo, app-icon, splash, audience, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: audience-icons-logos
milestone: M5
batch: "Themes & design"
revision: 2
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7)"
---
# M5 · Themes & design · 14/15 · Icons and logos per audience

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 14; it does the first half of the M5 line "Logo, app
icon and store graphics" (the rest stays open there). Inputs: the [design system](../design-system.md) (sections 2,
4 and 9), plans 1 to 13 as delivered (the icon ids in `KIcons` as the screens left them), the look check's drawings
already in `assets/themes/icons/` (plan 3), the owner's notes on logos (round 3: "Very Good now"; 2026-12-23:
"I was thinking more of a drawing block of an artist or architect. so let's go with B for now").

Mode **detailed**: native icon and splash assets on both platforms, and the batch's largest piece of design work.
No diagram: definition files and native assets only.

**When and where:** after plan 13 is merged; worktree `../kritzel-theater-next`, branch `feat/audience-icons-logos`.
The drawing is done by a session running on Fable (`CLAUDE.md`, "UX and design work"); the executing session hands
it this plan and the design system, checks every drawing in the gallery at its real size before committing, and
shows the owner the icon sheets (made-up content only) with the PR.

## Outcome and scope
- **Outcome:** an icon changes its form with the audience wherever a family looks most often, and has one clean
  form everywhere else. The app has its owl on the home screens of phones and tablets.
- **Acceptance:**
  - **tier 1**, in four forms: every icon id used on home, the library's tabs and doors, the scan's steps, "Create a
    story" and the theater's controls (counted from `KIcons`' use after plan 13; the icon page of usability round 5
    lists 26 ids, among them the new `filter`, `sort`, `madeTogether` and `story.fromStageSet`; plain marks such
    as add, close, back, done and arrows stay in tier 2);
  - **tier 2**, in the common form: every other id (round 5's page lists 112, among them the new `filter.clear`,
    `group`, `link`, `figure.notAFigure` and `carryOn`, plus `search.targets` for the search field's small
    button); no id falls back to a Material glyph any more (the fallback
    stays in code for unknown ids);
  - each icon is legible at 24, 32 and 48 points in its medium on its ground (a gallery sheet per form; the
    contrast test of plan 3 holds), draws in within its time limit, and has at most 14 strokes in tier 1 forms for
    the little ones;
  - logos: the owl in finger paint, coloured pencil and neon, the easel with a drawing block in graphite (line and
    shaded); each also as a mark at 32 points;
  - goldens: one sheet per form and one of the logos, at phone size;
  - the app icon: iOS icon set, Android adaptive icon (foreground, background, monochrome), the splash screen on
    both platforms (the owl on the kids' paper ground; no text), the F-Droid metadata icon; all rendered from the
    logo's definition by a script, checked at home-screen size on an iPhone, an iPad and an Android phone and
    tablet (simulators and emulators);
  - the app starts on both platforms with the new splash; iOS integration tests run locally (native change).
- **Non-goals:** the final logo (after the trademark search), store screenshots, the Play feature graphic, the
  website's favicon and look (their `TASKS.md` lines); a name change; animated app icons; icons for media that are
  not launch media.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Two tiers | Tier 1 in four forms, tier 2 in one common form drawn in the preset's medium | 138 ids in four forms would be 552 drawings (26 make 104); the common form still changes its medium and colour with the preset. Batch question 6: answered yes by the owner on 2026-12-25; on round 5's icon page: "it'S okay for now" | owner: "icons … change form per audience"; batch question 6 |
| 2. Grown-ups' logo | The easel with a drawing block (option B), "for now" | Owner, 2026-12-23 | owner |
| 3. App icon | The kids' owl in coloured pencil on paper, provisional | Kids are the default preset; the final icon waits for the trademark search, so a rename can't cost it | TASKS.md, owner 2026-12-20 |
| 4. How the native assets are made | `tool/themes/app_icon/render.dart` (a Flutter test-harness script) paints the logo definition to PNGs at the needed sizes; the PNGs are committed in `ios/Runner/Assets.xcassets/` and `android/app/src/main/res/`; no icon-generator package | No new dependency; the icon stays in step with the logo's definition | hard rule: dependencies |
| 5. Splash | The platforms' own launch screens (iOS storyboard, Android 12 splash API through the theme XML), a static image | No plugin | repo |
| 6. Whose drawings | All icons and logos are the project's own drawings (AGPL with the code); nothing is traced from an icon set | Licences | hard rule |

## Tasks
### T1 — The list
- Count `KIcons`' use per screen group; write the tier lists into `docs/design-system.md` (a table: id, meaning,
  tier, where used).
- Check: a test that every id in the tier 1 list has four forms and every id has a common form.

### T2 — Tier 1 in four forms
- `assets/themes/icons/{kids,teens,little,grown}.json`, in that order; gallery sheets.
- Check: the test of T1; goldens; the time limit test of plan 2 over every icon; a look at each sheet at real size
  on the iPhone simulator and the Android tablet emulator.

### T3 — Tier 2 and the logos
- `assets/themes/icons/common.json`, `assets/themes/logos.json`.
- Check: as T2; the fallback test now finds no Material glyph for a known id.

### T4 — App icon and splash
- `tool/themes/app_icon/render.dart`, the generated PNGs, `ios/Runner/Assets.xcassets/AppIcon.appiconset/`,
  `ios/Runner/Base.lproj/LaunchScreen.storyboard`, `android/app/src/main/res/mipmap-*`,
  `android/app/src/main/res/values*/styles.xml`, `fastlane/metadata/android/en-US/images/icon.png` if the F-Droid
  metadata folder exists by then (otherwise a `TASKS.md` note).
- Check: `flutter build apk --debug`, `flutter build ios --simulator --debug`; the full integration suite on an
  iPhone and an iPad simulator locally (native change, `CLAUDE.md` "Targets"), results in the PR.
- Stop if: the build needs a new plugin or a signing change.

### T5 — Docs and delivery
- The design system (the tier table, the logos), `docs/modules/themes.md`, FIRST_DRAFT.md (the provisional icon,
  with the date), `TASKS.md` (the logo line's remaining part), `docs/log.md`.
- Batch pipeline; next branch `feat/design-speed-check`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` (Android) green; iOS locally as in T4.
Deferred to the owner: the icon sheets in all four forms, the app icon and splash on the iPhone and the iPad.

## Authority
Repository edits in `assets/themes/**`, `lib/features/themes/**` (readers and tests only), `tool/themes/**`,
`tool/themes_gallery/**`, `ios/Runner/Assets.xcassets/**`, `ios/Runner/Base.lproj/**`, `android/app/src/main/res/**`,
`fastlane/**` (if present), `test/**`, `docs/**`, `TASKS.md`, `FIRST_DRAFT.md`. No new dependency, no AI spend, no
store or account action. VCS writes as the batch pipeline describes. Blocking questions: none (batch question 6
answered yes by the owner on 2026-12-25).

## Execution notes (nonbinding)

## Review
Revision 1: self-review. Submitted with the batch for the owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan (was plan 10): the tier lists follow the icon page of usability round 5 (26 tier 1 ids with `filter`, `sort`, `madeTogether`, `story.fromStageSet`; tier 2 with `filter.clear`, `group`, `link`, `figure.notAFigure`, `carryOn` and `search.targets`); the page's drawings are sketches, this plan draws the real ones.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.
