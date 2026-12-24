---
type: Plan
title: "M5 · Themes & design · 3/11 · The theme components"
description: "Third plan of the batch: the part themes/components. The scope that carries the chosen preset and a Material ThemeData built from it (applied to MaterialApp: colours, reading font, fields, sheets and dialogs change everywhere at once), the three themes' shape languages (paper strips, book pages and tabs, neon marks) and the components screens are built from: ground, written heading and text, drawn icon with an open icon vocabulary and fallbacks, logo, button, tile, tabs, sheet, dialog and the cut-out frame with the sticker edge. Goldens of every component in every preset at phone and tablet sizes."
tags: [plan, themes, design, components, material, icons, accessibility, golden-tests, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: theme-components
milestone: M5
batch: "Themes & design"
revision: 1
mode: detailed
baseline: 1463e105
---
# M5 · Themes & design · 3/11 · The theme components

Ticket: none. `TASKS.md`, M5, batch "Themes & design", line 3. Inputs: the [design system](../design-system.md)
(sections 3, 5, 8, 9), [ADR-0031](../architecture/adr/0031-themes-module.md), plans 1 and 2 as delivered; for the
shape languages the browser prototypes of design rounds 3 and 4 on the owner's machine
(`../kritzel-theater-work/design4/gen/g_proto.py`, `kz-run.js`; `../kritzel-theater-work/design3/`), as reference
for look and proportions only.

Mode **detailed**: the public interface every screen plan uses, and a visible change of the whole app.

**When and where:** after plan 2 is merged; worktree `../kritzel-theater-next`, branch `feat/theme-components`.
UI design work in this plan (the shape languages, proportions, the common icon forms) is done by a session running on
Fable (`CLAUDE.md`, "UX and design work"); the executing session checks its result against the design system.

## Outcome and scope
- **Outcome:** the app runs inside `KritzelThemeScope`. Every screen shows the kids' preset's ground, ink, palette
  and reading font through Material's own theme, without being touched. The components of the design system exist
  and are exported from `themes.dart`; the gallery shows each in the four presets.
- **Acceptance:**
  - goldens: each component in each preset at phone and tablet size (finished state), the kids' preset also at
    text scale 2.0 and in landscape;
  - widget tests at phone and tablet sizes, portrait and landscape, German and English labels: nothing overflows
    at text scale 2.0; a `KritzelButton` label takes two lines before it shrinks; touch targets are at least
    48 × 48 points (64 high for primary actions);
  - semantics tests: `ScreenHeading` is one heading announced once, `KritzelButton` one button with its label,
    `DrawnIcon` silent unless it is given a label; a button reacts to a tap while it is still being drawn;
  - contrast test over the bundled presets: reading text at least 4.5 : 1, written labels and icons at least 3 : 1;
  - an unknown icon id shows the common form, and an id without any drawing shows a plain Material glyph in the
    preset's ink; the gallery lists such ids;
  - every existing widget and integration test passes with the scope in place.
- **Non-goals:** no screen is rebuilt (plans 6 to 9); no screen change animation, visit pace wiring or sound
  (plan 4); no chooser for the preset (plan 5); icons only in the look check's forms plus the common form
  (plan 10 draws the rest).

## Repository and architecture
```mermaid
flowchart LR
  choice["themes/definitions: lookChoiceProvider (plan 1)"] --> scope["KritzelThemeScope (new): preset, ThemeData, cache scope"]
  scope --> app["lib/app/app.dart (changed): MaterialApp.theme and builder"]
  scope --> shapes["shape languages (new): paperStrips, bookPages, neonMarks"]
  media["themes/media: DrawnBox (plan 2)"] --> comps
  shapes --> comps["components (new): PaperGround, ScreenHeading, WrittenText, DrawnIcon, DrawnLogo, KritzelButton, DrawnTile, DrawnTabs, PaperSheet, PaperDialog, CutOutFrame"]
  icons[("assets/themes/icons, logos.json (new)")] --> comps
  comps --> gallery["tool/themes_gallery (changed): a page per component"]
```
- **Shape language** (`components/presentation/shapes/`): one interface with three implementations, chosen by
  `ThemeDefinition.shapes`; an unknown value falls back to `paperStrips`.

```dart
abstract interface class ShapeLanguage {
  Widget primaryAction(ActionSpec spec);     // strip, tab, neon label
  Widget secondaryAction(ActionSpec spec);
  Widget surface(SurfaceKind kind, Widget child);   // sheet, dialog, card, note
  Widget tab(TabSpec spec);
  CutOutEdge get cutOutEdge;                 // shadow, shadowAndRim, stickerEdge
}
```
- **Components' public shape** (the screens' whole view of the look):

```dart
KritzelThemeScope({required Widget child})                       // app root; KritzelThemeScope.of(context)
ParentAreaScope({required Widget child})                         // the fixed look behind the parent gate
PaperGround({required Widget child})
ScreenHeading(String title, {bool pictures = false, Widget? leading, List<Widget> actions})
WrittenText(String text, {WrittenSize size, int maxLines = 2})
DrawnIcon(IconId id, {double size = 32, String? semanticLabel})  // IconId: an open id, constants in KIcons
DrawnLogo({double size})
KritzelButton({required String label, IconId? icon, required VoidCallback? onPressed,
    ActionRank rank = ActionRank.primary, Key? key})
DrawnTile({required String label, IconId? icon, Widget? picture, VoidCallback? onTap})
DrawnTabs({required List<TabSpec> tabs, required int index, required ValueChanged<int> onChanged, Axis axis})
showPaperSheet<T>(context, {required WidgetBuilder builder})     // and PaperDialog(title, body, actions)
CutOutFrame({required ImageProvider image, required Object cacheKey, double? height})
```
- **Icons:** `assets/themes/icons/{little,kids,teens,grown,common}.json` hold path data by icon id;
  `KIcons` lists the ids the app uses (one id per meaning, about 60: the 142 Material icons in use today have many
  doubles). Lookup: the preset's form, then `common`, then a Material glyph registered for the id.
- **Material bridge:** `themeDataFor(LookPreset)` sets the colour scheme from ground, ink and palette, the reading
  font as the text theme, and the themes of fields, chips, switches, sliders, list tiles, bottom sheets, dialogs and
  snack bars; no outline borders on buttons.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Material stays underneath | Screens keep Material widgets for fields, lists, switches and sliders, themed by `themeDataFor`; headings, icons, actions, tabs, sheets and dialogs become components | Rebuilding every control by hand costs weeks and loses accessibility that Material gives | isaqb |
| 2. One scope | `KritzelThemeScope` at the root; a screen can't choose a theme. One named exception: `ParentAreaScope`, which shows its subtree in the grown-ups' look with graphite as line only, for the area behind the parent gate (plan 9; batch question 5). The grown-ups' graphite variant is the only per-screen value, read from the visit (plan 4); until then `shaded` | Owner: no theme per screen; medium per screen only for the grown-ups. The round-4 settings sketch: "this area always looks the same" | owner, round-4 settings board |
| 3. No outline rule | No component draws a rule around an action; Material's outlined button is themed to the secondary action | Owner: no outline rule on buttons | owner |
| 4. Labels | Two lines at full size, then shrink to fit, never cut mid-word; `lib/core/widgets/tile_label.dart`'s rule moves into `WrittenText` and `DrawnTile`, and `TileLabel` uses the reading font inside the same rule | Owner: labels on two lines; U6 and U14 stay solved | owner, usability review |
| 5. Icon ids | Open ids named by meaning (`scan`, `story.create`, `figure.cut`), `KIcons` constants, three-step fallback | ADR-0026; plan 10 fills forms as data without touching screens | ADR-0031 |
| 6. Coloured pencil outline | Icons: outline in the fill's own colour; anything drawn above 96 points: none | Owner, round 4 | owner |
| 7. Sticker edge | `CutOutFrame` makes the rim from the image's outline once (about 3 % of the figure's height), kept in the picture cache under `cacheKey`; Nachtmarker: rim; the light themes: shadow, no rim | Owner, round 4, notes 1 and 9; the look check measured under 1 ms a figure | owner |
| 8. Tests find widgets by key | Every component passes its `key` to the tappable widget and keeps tooltips as semantics labels; tests that find a Material icon move to keys in the screen plans | 7 test files find by icon today | repo |
| 9. Tablet | Components scale with the available width up to 1.7 times, then the ground shows; no component assumes a phone | Look check | look check |

## Tasks
### T1 — Scope and Material bridge
- `components/presentation/kritzel_theme_scope.dart`, `theme_data.dart`; `lib/app/app.dart` wraps the app
  (`MaterialApp.theme`, `builder` for the cache scope and `PaperGround` behind transparent scaffolds).
- Check: `flutter test` (the whole suite); the integration tests locally on the Android phone emulator for
  `app_test.dart` and `library_views_test.dart`; a golden of a sample form (field, switch, chip, slider) per preset.

### T2 — Shape languages
- `shapes/paper_strips.dart` (torn strip, laid sheet, paper note), `shapes/book_pages.dart` (tab, flap, page),
  `shapes/neon_marks.dart` (written label without a box, dark panel with a neon line); torn and cut edges come
  from `DrawablePaper` (plan 2), seeded by the label.
- Check: goldens of primary and secondary action, surface kinds and a tab per theme.

### T3 — Text, icons, logo
- `WrittenText`, `ScreenHeading`, `DrawnIcon`, `DrawnLogo`, `KIcons`, the icon reader and the five icon files
  (the look check's drawings for its ids in the four forms; the `common` form for the rest of `KIcons` drawn in
  this plan as plain single-weight line icons, the project's own drawings), `logos.json` (owl per preset, the
  easel for the grown-ups).
- Check: goldens; semantics and fallback tests; a test that every `KIcons` id has at least the common form or a
  registered Material glyph.

### T4 — Actions, tiles, tabs, surfaces
- `KritzelButton`, `DrawnTile`, `DrawnTabs`, `showPaperSheet`, `PaperDialog` (actions in one row when they fit, else
  one column, the safe choice last), on the shape language.
- Check: widget tests per Acceptance; goldens.

### T5 — Cut-out frame
- `CutOutFrame` (Decision 7) with made-up cut-outs in tests and the gallery.
- Check: goldens on the three themes; a test that the source image's bytes are unchanged and the rim is made once.

### T6 — Gallery, docs, delivery
- A gallery page per component with preset, text scale and "less motion" switches.
- `docs/modules/themes.md` (the part `components`, its interface table), the design system (sections 9 and 11),
  `docs/architecture/architecture.md` §8 ("The look": Material underneath), `TASKS.md`, `docs/log.md`.
- Batch pipeline; next branch `feat/motion-and-sound`.

## Verification
All gates of `CLAUDE.md` "Build & test"; CI `checks` and `platform` (Android phone and tablet; every integration test
runs with the new theme). Deferred to the owner: a look at the gallery on the iPhone and the iPad
(`flutter run -t tool/themes_gallery_main.dart`), all four presets.

## Authority
Repository edits in `lib/features/themes/**`, `lib/app/app.dart`, `lib/app/app_overrides.dart`,
`lib/core/widgets/tile_label.dart`, `assets/themes/**`, `pubspec.yaml` (assets), `tool/themes_gallery/**`, `test/**`,
`integration_test/**` (finders only), `docs/**`, `TASKS.md`. No new dependency, no AI spend. VCS writes as the batch
pipeline describes. Blocking questions: none.

## Execution notes (nonbinding)

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T5 and T6: typed
components as the only interface; the cut-out frame takes an image, not a figure). Submitted with the batch for the
owner's approval.
