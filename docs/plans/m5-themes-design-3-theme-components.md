---
type: Plan
title: "M5 · Themes & design · 3/15 · The theme components"
description: "Third plan of the batch: the part themes/components. The scope that carries the chosen preset and a Material ThemeData built from it (applied to MaterialApp: colours, reading font, fields, sheets and dialogs change everywhere at once), the three themes' shape languages (paper strips, book pages and tabs, neon marks) and the components screens are built from: ground, written heading and text, drawn icon with an open icon vocabulary and fallbacks, logo, button, tile, tabs, sheet, dialog, the cut-out frame with the sticker edge, and (revision 2, usability round 5) the finding components (filter bar with the search field and its targets button, filter sheet, filter mark, sort button, count badge, pick bar) and the page components (item page, relation row, step row). Revision 3: the caption components the theater draws with (the subtitle plate, the speech bubble frame, the caption text style). Goldens of every component in every preset at phone and tablet sizes."
tags: [plan, themes, design, components, material, icons, accessibility, golden-tests, m5]
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-24T20:00:00Z }
contract_version: 3
plan_id: theme-components
milestone: M5
batch: "Themes & design"
revision: 3
mode: detailed
baseline: 06016929
approved: "owner, 2026-12-25 (batch questions 1 to 6 and OFL-1.1: yes); revision 2 of the batch approved by the owner 2026-12-26 ('7. till 8. as recommended'; ADR-0032 to ADR-0035 accepted, story format v7); revision 3 (the caption components, 2026-12-26) follows plan 13's revision 3, whose questions the owner answered 2026-12-26"
---
# M5 · Themes & design · 3/15 · The theme components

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
  - the finding and page components (revision 2): `FilterBar` never overflows at phone portrait width at text
    scale 2.0 (the filter and sort buttons fall back to icons, the search field keeps at least 160 points);
    `FilterSheet` is a bottom sheet in phone portrait and a side panel in phone landscape and on tablets;
    `FilterMark` has its three shapes (a scrap of tape with a drawn ×, a bookmark ribbon, an underlined neon
    word) and is announced as "Remove filter …"; `ItemPage` puts its three zones under the picture when narrow
    and beside it when wide; `StepRow` shows waiting, running, done, already there, partly, failed and open;
  - the caption components (revision 3, for plan 13): `CaptionPlate` and `SpeechBubbleFrame` have the four
    presets' shapes (a rounded tab, a torn paper strip, a dark panel with a neon line, a plain slip; a paint
    blob, a pencil bubble, a neon panel, a graphite bubble), each in the day and the night tone, with a fill of
    any opacity, none included, under an opaque outline; `captionTextStyleOf` gives the preset's reading font, the tone's text
    colour, the halo, or for "Text only" the outline of 0.10 of the font size with its soft shadow, and the
    font's size factor; the same seed gives the same outline; a bubble's outline is
    painted once per size and seed and kept while only its tail tip moves;
  - an unknown icon id shows the common form, and an id without any drawing shows a plain Material glyph in the
    preset's ink; the gallery lists such ids;
  - every existing widget and integration test passes with the scope in place.
- **Non-goals:** no screen is rebuilt (plans 10 to 13); no screen change animation, visit pace wiring or sound
  (plan 4); no chooser for the preset (plan 5); icons only in the look check's forms plus the common form
  (plan 14 draws the rest).

## Repository and architecture
```mermaid
flowchart LR
  choice["themes/definitions: lookChoiceProvider (plan 1)"] --> scope["KritzelThemeScope (new): preset, ThemeData, cache scope"]
  scope --> app["lib/app/app.dart (changed): MaterialApp.theme and builder"]
  scope --> shapes["shape languages (new): paperStrips, bookPages, neonMarks"]
  media["themes/media: DrawnBox (plan 2)"] --> comps
  shapes --> comps["components (new): PaperGround, ScreenHeading, WrittenText, DrawnIcon, DrawnLogo, KritzelButton, DrawnTile, DrawnTabs, PaperSheet, PaperDialog, CutOutFrame, FilterBar, FilterSheet, FilterMark, SortButton, CountBadge, PickBar, ItemPage, RelationRow, StepRow"]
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
// Revision 2 (usability round 5): finding and pages. Plain values only: ids, labels, counts, callbacks.
FilterBar({required String text, required ValueChanged<String> onText,
    required List<ChoiceSpec> targets, required ValueChanged<Set<String>> onTargets,   // the small dropdown
    required int filtersInUse, required VoidCallback onFilters,
    required String sortLabel, required VoidCallback onSort, Widget? door})
showFilterSheet(context, {required List<FilterGroupSpec> groups, required List<ChoiceSpec> groupings, …})
showSortDialog(context, {required List<ChoiceSpec> keys, required String chosen, required bool descending})
FilterMark({required String label, required VoidCallback onRemove})   // and FilterMarks(marks, onClear)
CountBadge(int count)
PickBar({required int count, required List<ActionSpec> actions, VoidCallback? onAll, VoidCallback? onNone,
    required VoidCallback onDone})
ItemPage({required Widget picture, required Widget about, required List<Widget> belongsTo,
    required ActionSpec primary, List<ActionSpec> actions, List<ActionSpec> more})   // more: under "⋯"
RelationRow({required String label, required List<Widget> items, VoidCallback? onAll})
StepRow({required String label, required StepState state, String? detail, VoidCallback? onOpen,
    ActionSpec? action})
```
- **Icons:** `assets/themes/icons/{little,kids,teens,grown,common}.json` hold path data by icon id;
  `KIcons` lists the ids the app uses, one id per meaning: the icon page of usability round 5 folds the 149 Material
  glyphs in the code into 138 ids, nine of them new for round 5 (`filter`, `sort`, `madeTogether`,
  `story.fromStageSet`, `filter.clear`, `group`, `link`, `figure.notAFigure`, `carryOn`), plus `search.targets`
  for the owner's answer 6. Lookup: the preset's form, then `common`, then a Material glyph registered for the id.
- **Material bridge:** `themeDataFor(LookPreset)` sets the colour scheme from ground, ink and palette, the reading
  font as the text theme, and the themes of fields, chips, switches, sliders, list tiles, bottom sheets, dialogs and
  snack bars; no outline borders on buttons.

## Decisions
| Decision | Choice | Why / alternative rejected | Source |
| --- | --- | --- | --- |
| 1. Material stays underneath | Screens keep Material widgets for fields, lists, switches and sliders, themed by `themeDataFor`; headings, icons, actions, tabs, sheets and dialogs become components | Rebuilding every control by hand costs weeks and loses accessibility that Material gives | isaqb |
| 2. One scope | `KritzelThemeScope` at the root; a screen can't choose a theme. One named exception: `ParentAreaScope`, which shows its subtree in the grown-ups' look with graphite as line only, for the area behind the parent gate (plan 13; batch question 5). The grown-ups' graphite variant is the only per-screen value, read from the visit (plan 4); until then `shaded` | Owner: no theme per screen; medium per screen only for the grown-ups. The round-4 settings sketch: "this area always looks the same" | owner, round-4 settings board |
| 3. No outline rule | No component draws a rule around an action; Material's outlined button is themed to the secondary action | Owner: no outline rule on buttons | owner |
| 4. Labels | Two lines at full size, then shrink to fit, never cut mid-word; `lib/core/widgets/tile_label.dart`'s rule moves into `WrittenText` and `DrawnTile`, and `TileLabel` uses the reading font inside the same rule | Owner: labels on two lines; U6 and U14 stay solved | owner, usability review |
| 5. Icon ids | Open ids named by meaning (`scan`, `story.create`, `figure.cut`), `KIcons` constants, three-step fallback | ADR-0026; plan 14 fills forms as data without touching screens | ADR-0031 |
| 6. Coloured pencil outline | Icons: outline in the fill's own colour; anything drawn above 96 points: none | Owner, round 4 | owner |
| 7. Sticker edge | `CutOutFrame` makes the rim from the image's outline once (about 3 % of the figure's height), kept in the picture cache under `cacheKey`; Nachtmarker: rim; the light themes: shadow, no rim | Owner, round 4, notes 1 and 9; the look check measured under 1 ms a figure | owner |
| 8. Tests find widgets by key | Every component passes its `key` to the tappable widget and keeps tooltips as semantics labels; tests that find a Material icon move to keys in the screen plans | 7 test files find by icon today | repo |
| 10. Finding and page components | Built here, before the functional plans 6 to 9 that use them; they take plain values (ids, labels, counts, callbacks) and know no module and no `ResourceQuery` | ADR-0032: the query's shape is `resources`', `themes` uses no module; each screen is then built once, on components | usability round 5, ADR-0032 |
| 11. The bar and the side rail | In phone landscape `DrawnTabs`' side rail leaves the top row to the `FilterBar`; the filter sheet is a side panel there | Round 5, section 5; U13 stays solved | usability round 5 |
| 12. Caption components (revision 3) | `CaptionPlate(tone, fill, child)`, `SpeechBubbleFrame(tone, fill, tailTip, seed, child)` and `captionTextStyleOf(context, tone, fontFamily?, outlined)` with `CaptionTone` (`day`, `night`); `outlined` is plan 13's "Text only" (the owner, 2026-12-26: "its not terrible, add it as an option"); plain values only: no stage, no figure, no story type. `theater` decides size, place, pages and tone (plan 13, Decisions 5 to 12). The font's size factor (equal height of the small letters across the four reading fonts) is measured from the font files and stored with the preset's font | The media painters are `themes`'; the owner asked for subtitles and bubbles "in the style of the ui theme" (2026-12-26). Rejected: the painters in `theater` (a second copy of the media) | owner, ADR-0031, plan 13 |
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

### T4b — Finding and page components (revision 2)
- `FilterBar` (the search field with a drawn underline or a rounded field per theme, the targets button and its
  dropdown), `showFilterSheet`, `showSortDialog`, `FilterMark` and `FilterMarks`, `CountBadge`, `PickBar`,
  `ItemPage`, `RelationRow`, `StepRow`, on the shape language; the new icon ids with their common forms.
- Check: the widget and semantics tests of the acceptance; goldens per preset at phone and tablet size (the
  sheet as bottom sheet and as side panel; the item page narrow and wide).

### T4c — Caption components (revision 3)
- `CaptionPlate`, `SpeechBubbleFrame`, `captionTextStyleOf`, `CaptionTone` (Decision 12), exported from
  `themes.dart`; the size factors in the presets' font definitions; a gallery page with the tone, the fill and a
  made-up picture behind.
- Check: goldens per preset in both tones at 0 % with the outlined text, 60 %, 70 % and 94 % over a bright and a dark made-up picture, at
  phone and tablet size; a test that the outline is painted once while the tail tip moves; the acceptance's
  seed test.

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
- Start (2026-12-28): worktree `../kritzel-theater-next`, branch `feat/theme-components` from `origin/main` at
  ddd44e92 (with the notes commits 1c11e90a and f1c91f7d of plan media-painter on top, kept). No uncommitted changes
  before the first edit. Adjusted to what plans 1 and 2 delivered: goldens are Linux's (written by `goldens.yml`,
  looked at, then committed; previews on macOS with `KRITZEL_GOLDEN_PREVIEW`); the torn and cut edges, the pen fonts,
  the icon path format and the picture cache are plan 2's and are used, not ported again; the look check's worktree
  was only read.
- T1 done (2026-12-29): `KritzelThemeScope` above `MaterialApp` (`lib/app/app.dart`), `themeDataFor`, `KritzelLook`,
  `ParentAreaScope`, `LookScope`; the choice is read before the first frame in `lib/app/run_kritzel_theater.dart`.
  Decisions: the scope sits above `MaterialApp` (the plan: "wraps"), so the app's theme is the scope's and routes,
  dialogs and sheets all see it; scaffolds get the ground's colour through the Material theme and `PaperGround`
  paints the tooth per screen (a ground in `MaterialApp.builder` would lie under every opaque scaffold, unseen);
  Material's text sizes stay unchanged (the screens' layouts are the design plans'); `LookScope` and
  `ComponentScale` are exported for the gallery and tests.
- T2 done: `ShapeLanguage` with `paper_strips.dart`, `book_pages.dart`, `neon_marks.dart` on the shared
  `action_box.dart` and `tab_box.dart`. Decisions: the interface is wider than the plan's sketch (`smallAction`,
  `filterMark`, `tab`, `actionWidth`, `drawnUnderline`), because the finding components of revision 2 need a small
  action, a mark and a width to decide row or column; the specs (`ActionSpec`, `TabSpec`, …) are plain values in
  `presentation/specs.dart`; Bilderbuch's labels and every tab's label are in the reading font (a written label on
  a rounded tab read badly at phone size; tabs must stay readable at a glance).
- T3 done: `WrittenText`, `ScreenHeading`, `DrawnIcon`, `DrawnLogo`, `KIcons` (139 ids: the round-5 page's 138 and
  `searchTargets`), the icon reader, `assets/themes/icons/{kids,teens,little,grown,common}.json`,
  `assets/themes/logos.json`. Decisions: the common form draws all 139 ids (the project's own line drawings, from
  the round-5 icon page's sketches), so the Material glyph is only the last fallback; the four forms hold the look
  check's twenty ids each (its own drawings; the rest is plan 14's); `tool/themes_gallery/sample_icons.dart` stays
  for the painter pages of plan 2; `fitWritten` (two lines, then smaller) lives in `media/presentation` beside the
  layout it uses; written line height became the font's own (`writingLineHeight(font) = scale + 0.2`, was 1.12 for
  all: the dots of Ä Ö Ü ran into the line above), a change in plan 2's `media` with its tests adapted; the 3 : 1
  rule is kept by `KritzelLook.writingPalette` (a palette colour is darkened in its own hue, on a dark ground lightened, until it
  has 3 : 1 against the ground when a text is written word by word).
- T4 done: `KritzelButton`, `DrawnTile`, `DrawnTabs`, `CountBadge`, `showPaperSheet`, `showPaperDialog`,
  `PaperDialog`, `ActionsRowOrColumn`. Decisions: `ActionSpec.semanticLabel` (the filter button says its count);
  `PaperGround` wraps its child in a transparent `Material`, so Material's list tiles and ink show on it.
- T4b done: `FilterBar`, `SortButton`, `showSortDialog`, `FilterMark`, `FilterMarks`, `FilterSheet`,
  `showFilterSheet`, `PickBar`, `ItemPage`, `RelationRow`, `StepRow`. Decisions: the plan's `StepState` is
  `StepStatus` (Material's stepper owns the name, and screens import both); the count badge is a filled dot only in
  finger paint, elsewhere a disc of the ground with a drawn ring and the number in ink (a drawn dot under a number
  was unreadable in pencil and neon); the filter bar's search is the app's one `SearchField`
  (`lib/core/widgets/search_field.dart`, plan library-polish's rule and its guard test), which gained optional
  `prefixIcon`, `clearIcon`, `trailing`, `outlined` and `dense`: a file outside this plan's paths, changed instead
  of building a second search field (CLAUDE.md, "Reuse screens and flows").
- T4c done: `CaptionPlate`, `SpeechBubbleFrame`, `captionTextStyleOf`, `captionSizeFactorOf`, `CaptionColours`,
  `CaptionFill`, `CaptionTone`. Decisions: the size factor is `readingFontSizeFactor` on the preset (an optional key
  in `presets.json` and the schema, read tolerantly, no version bump: an older reader ignores it, a file without it
  reads as 1); for "painted once while the tail moves" `DrawnBox` (plan 2) now repaints its layer only when its
  picture changes (`shouldRepaint` was always true), with a repaint counted where the picture changes.
- T5 done: `CutOutFrame(image, cacheKey, height)`; the edge is baked once per figure, size and edge into an image
  kept in the `PictureCache`, which takes any key object for it (was `PictureKey` only).
- T6, gallery and docs done: "Components" in the gallery (a page per component; switches for the preset, the text
  scale and the pace: finished, which is what "less motion" shows, first visit, later visit; chips instead of
  dropdowns, which overflowed on a phone); `docs/modules/themes.md`, the design system (status, sections 9 and 11
  "As built"), the architecture (§5 table, §8 "The look", the ADR list), `TASKS.md`, `docs/log.md`.
- Other adjustments and observations:
  - Files outside the plan's paths: `lib/app/run_kritzel_theater.dart` (the choice before the first frame),
    `lib/core/l10n/app_en.arb` and `app_de.arb` (24 `look…` texts of the components), `lib/core/widgets/search_field.dart`
    (above), `test/architecture/developer_build_guard_test.dart` (the new asset folders).
    `lib/core/widgets/tile_label.dart` needed no change: it takes the reading font from the Material theme, and its
    rule is `ReadingLabel`'s.
  - Golden boards: one per component group, preset and device (phone, tablet) on a plain ground at pixel ratio 1,
    as high as their content, 90 boards; plus text scale 2.0 and landscape boards for the kids' preset.
  - `drawn_element_test`'s heading box is 160 high (was 120): with the higher lines the text was shrunk to its
    height and ended exactly at the 5 s limit. A text shrunk to fit can reach its limit; it then ends there.
  - The common icons `more`, `play` and `stop` are fills with a line, so they also show in the line-only media.
  - Open for later plans: `ThemedRoute` and `VisitPace` (plan 4), so components are shown finished in the app
    until then; the own forms of the remaining icons (plan 14).
- Code review (`/code-review`, medium effort, 2026-12-29): six findings, all confirmed and fixed with a test each:
  written text was laid out at the device's text scale while its box was measured with at most 2.0 (`DrawnBox`
  takes the text scale now); `FilterSheet` failed when built again with a new group and never followed its owner;
  `FilterBar` could take typed letters back on a rebuild; a popup menu below another look drew its icons in the
  app's look (the look is an `InheritedTheme` now); `ParentAreaScope` rebuilt its subtree when the definitions
  arrived; the Material theme's enabled and focused borders overrode a field's own outline (only a state-aware
  `border` is themed now). None left open.
- Checks (2026-12-29, on the branch with `origin/main` at 2d1c27ac merged, no conflict): format, `flutter analyze`
  (no issues), `flutter test` (all pass on macOS except "every board has its golden file", which waits for the
  Linux goldens), `check_boundaries.py` with its self-test (0 violations), `check_spdx.py`, `check_licenses.sh`,
  the website, store and release text checks, the docs validator (conformant); `app_test.dart` and
  `library_views_test.dart` on a Pixel 7 emulator (`--flavor play`), both passed with the look on the app. The
  component boards were looked at as macOS previews (`KRITZEL_GOLDEN_PREVIEW`), all 90. No iOS run: no native
  change.
- Intent (2026-12-29): push `feat/theme-components`, run `goldens.yml` on it, look at the Linux goldens and commit
  them, open the pull request.
- Pushed (2026-12-29): `feat/theme-components` at 5a85ed7a; `goldens.yml` run 52415707712 (success) wrote the
  goldens on Linux. All 90 component boards looked at (contact sheets per group) and committed, 10 MB with the 19
  older ones. One older golden changed and is committed anew: `media_neon_tablet.png`, whose three written lines no
  longer fit their box with the higher lines and are shrunk to fit (before, the dots of Ä and Ö ran into the line
  above); the other 18 are byte for byte the same. Intent: push the goldens, open the pull request.
- Pull request opened (2026-12-29): PR #262 at head e5b39c0a; runs CI 52416250650, Platform 52416250718, Goldens
  52416250728. Not waited for and not merged by this session; the coordinator watches CI. This line is an unpushed
  notes commit (no notes-only push on a running head).
- CI on e5b39c0a (2026-12-29): Platform run 52416250718 failed `android-test (phone 2/3)` in
  `ai_scan_test.dart` ("the cut assist…"): the note "figures saved" lay over "Not a figure: back to the
  background". Cause: the look's Material theme made snack bars floating, which are higher than Material's fixed
  ones the screens are laid out for. Fixed: snack bars are fixed again in every look (with a test), and the AI
  results page keeps 80 points under its last button, so a note never lies over it
  (`lib/features/drawings/ai_scan/presentation/ai_results_pager.dart`, outside this plan's paths, at the
  coordinator's word). `ai_scan_test.dart` passed on a Pixel 7 emulator (`--flavor play`); the drawings' and the
  scope's tests pass. The two other failed shards are the known flaky tests in `TASKS.md`
  (`wide_stage_sets_test.dart:297`, `lights_stage_test.dart:270`), not touched by this change. `origin/main`
  unchanged at 2d1c27ac. Intent: push.
- Done: merged as PR #262 (merge commit 5b55803d, 2026-12-29; after main was merged in for `docs/log.md` and
  the light test split of PR #265; reruns for emulator deaths and the known flaky tests). Not to be resumed.

## Review
Revision 1: self-review and the `isaqb-software-architect` check in planning mode (2026-12-24, T5 and T6: typed
components as the only interface; the cut-out frame takes an image, not a figure). Submitted with the batch for the
owner's approval.

Revision 2 (2026-12-25). Revision 1 was **approved by the owner on 2026-12-25** with the batch (PR #200); the answers as the coordinator recorded them: question 1 (ADR-0031, the module `themes`): yes; question 2 (the look and the AI audience as two settings): yes; question 3 (Hershey Sans with its credit line): yes; question 4 (generated sounds): yes; question 5 (the parents' area always in the grown-ups' look): yes; question 6 (four forms for tier 1 icons only): yes; OFL-1.1 for fonts: yes; on the icon page of usability round 5: "it'S okay for now". Usability round 5 (2026-12-25) is folded in with the owner's answers of the same day (FIRST_DRAFT.md, "Usability round 5"); the batch has 15 plans, the four functional plans 6 to 9 run before the screen plans ("hm ok"). Changes in this plan: the finding components (`FilterBar` with the search field and its targets button, `FilterSheet`, `FilterMark`, `SortButton`, `CountBadge`, `PickBar`) and the page components (`ItemPage`, `RelationRow`, `StepRow`) with their acceptance, Decisions 10 and 11 and task T4b; the icon id list follows round 5's icon page (138 ids, nine new, plus `search.targets`); the side rail leaves room for the bar. The search field and the separate sort control follow the owner's answer 6, not round 5's single "Filter" button.

Revision 2 of the batch **approved by the owner on 2026-12-26** ("7. till 8. as recommended" to the coordinator's question "Approve 'Themes & design' revision 2 (PR #200) … format: (a) story format v7, recommended; (b) no bump; (c) don't save"): the 15 plans as written, ADR-0032 to ADR-0035 accepted, ADR-0035 with option (a), the story storage format v7 for `everyonePlays` and `leftOut`. Order: the batch runs after the batch "Lights & stage" and before plan B "Effect pieces and props"; the basic figure animation and the story-quality round come later, in an order still to be settled.

Revision 3 (2026-12-26, with plan 13's revision 3, after the owner's feedback on captions: "the subtitles in the theater should not hide too much of the scene and also ideally be in the style of the ui theme. the speech bubble style and font should fit the theme and bottom subtitles too. Both should probably also have a transparent background so as not to hide too much of the scene."). Added: the caption components (one acceptance line, Decision 12, task T4c). Nothing else changed. The owner answered plan 13's four questions on 2026-12-26; from C1 ("its not terrible, add it as an option") the components also draw "Text only": a fill of none and the outlined text style.
