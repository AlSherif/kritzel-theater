---
type: Module
title: themes
description: How the app looks, for whom, and paints it (ADR-0031) - the look's definitions (presets, themes, media) as versioned data files with a tolerant reader, the family's chosen look, the rules of pace, first visit and the grown-ups' graphite variant, the bundled reading fonts and pen fonts with their licences, and the painter (the part media) - four renderers behind one interface, typed drawables (path, text, paper), drawing in by adding only the new strokes to a kept picture, a picture cache with a byte budget, the paper's tooth in screen points and a fallback for slow devices; and the components (the part components) - the scope with a Material theme built from the preset on the whole app, three shape languages, the components screens are built from, the icon files with their fallbacks, the caption components and the cut-out frame; later the look's settings. Uses no module; used by the app shell and, from their presentation code, by every feature module.
tags: [module, themes, design, presets, media, painter, fonts, licences, definitions]
status: draft
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T16:00:00Z }
---

# themes
**Responsibility:** how the app looks, for whom, and paints it ([ADR-0031](../architecture/adr/0031-themes-module.md),
the [design system](../design-system.md)). Built by the batch "Themes & design"; plan
[themes-module](../plans/m5-themes-design-1-themes-module.md) laid the base: the module, its parts and rules, the
definitions, the family's choice, the fonts and the golden test harness; plan
[media-painter](../plans/m5-themes-design-2-media-painter.md) built the painter (the part `media`); plan
[theme-components](../plans/m5-themes-design-3-theme-components.md) built the part `components` and put the family's
look on the whole app: `KritzelThemeScope` wraps `MaterialApp`, whose theme is the preset's, so colours, the reading
font, fields, sheets and dialogs are the look's everywhere. The screens themselves still use Material's widgets; they
move to the components in the design plans 10 to 13. The settings section (plan
[look-setting](../plans/m5-themes-design-5-look-setting.md)) follows; until then the look is the default, `kids`.
Knows no figure, drawing, story or AI audience.

**Owns data:**
- the definitions, read-only, as versioned files in `assets/themes/`: `themes.json` (three themes), `media.json` (five
  media on four renderers), `presets.json` (four presets); format `kritzel-theater.themes`, version 1, JSON Schema
  `lib/features/themes/definitions/data/schema/themes.v1.schema.json`;
- the reading fonts in `assets/themes/fonts/<family>/` (Chewy, Schoolbell, PermanentMarker, ComingSoon, PlaypenSans),
  each beside its `LICENSE.txt` and `credits.txt`, with their sources and hashes in `assets/themes/fonts/sources.json`
  (fetched by `tool/themes/fetch_fonts.py`);
- the pen fonts' stroke data in `assets/themes/strokes/<id>.json` (`hsans`, `tech`, `osmo`, `relief`), each beside
  `<id>.LICENSE.txt` and `<id>.credits.txt` (made by `tool/themes/strokes/convert.py` from the fonts' SVG sources,
  which are fetched at pinned revisions and not committed); and the project's own extra glyphs for letters a font
  lacks, `extra.json` (format `kritzel-theater.themes.strokes.extra`: ẞ for all four, „ for the three without one;
  AGPL, `extra.LICENSE.txt` and `extra.credits.txt`); a font's own glyph always wins;
- the icons, read-only, in `assets/themes/icons/<form>.json` (format `kritzel-theater.themes.icons`, version 1: a
  form's name, its palette and loose-line colour, and `icons`: id → drawing in the icon path format): `kids.json`
  (form `pencil`), `teens.json` (`streetArt`), `little.json` (`blobs`), `grown.json` (`sketch`), each with the twenty
  ids the look check drew, and `common.json` (form `common`: all 139 ids of `KIcons`, drawn in the preset's medium);
  and the logos in `assets/themes/logos.json` (format `kritzel-theater.themes.logos`: id → form and drawing);
- per preset in `presets.json`: the optional `readingFontSizeFactor` (what a size is multiplied by so the reading
  font's small letters are as high in every look; measured from the font files; absent: 1);
- per medium in `media.json`'s `settings`: the renderer's numbers, the icon numbers included (`iconLine`, `iconFill`,
  `iconBed`, `iconFsp`, `iconReach`, `iconWob`, `iconTwice`, `iconEcho`, `iconLinesOff`, `outlineSelf`,
  `outlineDarken`, `noOutlineFrom`); a missing number takes the look check's value (`MediumNumbers`);
- in memory only: finished pictures in the `PictureCache` of a `PictureCacheScope` (48 MB by default, least recently
  used out first, emptied on memory pressure and when the look changes), a cut-out's baked edge among them
  (`CutOutFrame`; the stored cut-out is never changed);
- the family's choice in `shared_preferences`: `themes.preset` (kept as stored, even an unknown id), `themes.graphite`,
  `themes.lessMotion`, `themes.sounds`.

**Public interface:** `lib/features/themes/themes.dart`:
- the model: `PresetId` (open id; `kids` is the fallback), `LookPreset`, `ThemeDefinition` with the closed
  `ThemeShapes` (`paperStrips`, `bookPages`, `neonMarks`), `MediumDefinition` with the closed `MediumRenderer`
  (`fingerPaint`, `colouredPencil`, `graphite`, `neon`), `LookCatalog` (`presetOrDefault`, `presets`, `theme`,
  `medium`, `problems`), `DefinitionProblem`, `builtInKidsPreset`, the port `LookSource`;
- the choice: `LookChoice` (`preset`, `graphite`, `lessMotion`, `sounds`; defaults `kids`, `random`, off, on),
  `GraphiteUse`, the port `LookChoiceStore`;
- the rules: `paceFor(preset, thing, firstVisit:)` with `DrawnThing`, `Pace` and `LookTimes`; `fitWriting` and
  `writingSeconds` (a heading keeps its limit, pen lifts included); `ScreenVisits` and `ScreenVisit` (first visit in
  this run, one random draw per visit); `graphiteVariantFor(use, picturesScreen:, visit:)` with `GraphiteVariant`;
- the providers: `lookSourceProvider`, `lookCatalogProvider` (read once per run), `lookChoiceStoreProvider`,
  `initialLookChoiceProvider` (for the shell to override with the choice read before the first frame),
  `lookChoiceProvider` (`LookChoiceNotifier.choose`), `currentPresetProvider`;
- `registerThemeLicences()`: every font and stroke file on the licences page, called by the shell beside the voices'
  and the cut-out model's licences;
- the painter (part `media`):
  - what is drawn, as values with equality: the sealed `Drawable` with `DrawablePath` (`PathPart`s in a box; an icon,
    a logo, a line, a swatch), `DrawableText` (a text in a pen font; `WritingAlign`, `ColourBy`) and `DrawablePaper`
    (`PaperCut`: torn, scissors, tab; `PaperSide`); `DrawStyle` (medium, palette, ink, pen width, two passes, seed,
    the loose-line colour, the icon pace; `DrawStyle.of(preset, medium, seed:)`); `DrawIn` (`finished`, `first`,
    `later`);
  - `readIconPath(text)` → `IconPathReading` (the drawable and what was skipped): the icon path format of the look
    check (parts separated by `;`, each `f<n>`/`s<n>`/`w<x>` flags and an SVG path with the shorthands `@c`, `@e`,
    `@r`, `@g`);
  - `DrawnBox(drawable:, style:, drawIn:, showPenTip:, onDone:)`: the widget that shows one element. It sizes a
    written text itself (`writtenSize`), draws in at the pace of `drawPaceOf`, shows the finished picture at once
    under reduced motion, takes finished pictures from the cache and is hidden from the screen reader (the caller
    gives the name);
  - `PictureCacheScope(lessMotion:, look:, budgetBytes:, slowDevices:, resources:, load:)` with `MediaHost`
    (`PictureCacheScope.of`): the cache, the painter's resources (`MediaResources`: the `PaperTooth` and the
    `PenFonts`, loaded once) and whether elements draw in at all; `PictureCache`, `PictureKey`; `SlowDeviceRule`;
  - `PaperTooth.paintGround(canvas, rect, dark:)`: the ground's tone and tooth, for a screen's background;
  - `paceOf(thing, iconPace:, firstVisit:)` beside `paceFor`, for callers that hold a style and no preset;
  - `fitWritten(text, style, fonts, width:, maxLines:)` → `WrittenFit`: a written label on up to two lines at full
    size, then smaller, never a word cut;
- the components (part `components`; design system section 9). They take plain values (texts, ids, counts,
  callbacks) and read the look from the scope; a screen never chooses a theme:
  - the scope: `KritzelThemeScope(child:)` above `MaterialApp` (it carries the `KritzelLook`, the
    `PictureCacheScope` and the family's "less motion"; `KritzelThemeScope.of(context).material` is the app's
    theme), `ParentAreaScope` (the grown-ups' preset with graphite as line only, for the area behind the parent
    gate), `LookScope` (a given look without providers: the gallery, tests), `ComponentScale` and
    `componentScaleOf` (components grow with the screen's shorter side, up to 1.7 times), `iconLibraryProvider`;
  - `KritzelLook` (the preset with its theme, medium, colours, icons, Material theme and shape language),
    `themeDataFor(preset, theme)` and `LookColours`; `ShapeLanguage` (one implementation per `ThemeShapes` value:
    paper strips, book pages, neon marks);
  - basics: `PaperGround`, `ScreenHeading`, `WrittenText` (`WrittenSize`), `ReadingLabel`, `DrawnIcon` (by `IconId`;
    `KIcons` lists the app's ids), `DrawnLogo`, `KritzelButton` (`ActionRank`), `DrawnTile`, `DrawnTabs` (`TabSpec`;
    a side rail with a vertical axis), `CountBadge`;
  - surfaces: `showPaperSheet`, `showPaperDialog`, `PaperDialog`, `ActionsRowOrColumn` (`ActionSpec`),
    `sheetIsSidePanel`;
  - finding (usability round 5, ADR-0032; they know no module and no query): `FilterBar`, `SortButton`,
    `showSortDialog` (`SortChoice`), `FilterMark` and `FilterMarks`, `FilterSheet` and `showFilterSheet`
    (`FilterGroupSpec`, `ChoiceSpec`), `PickBar`;
  - pages: `ItemPage`, `RelationRow`, `StepRow` (`StepStatus`);
  - captions for the theater (plan design-settings-theater decides size, place and tone): `CaptionPlate`,
    `SpeechBubbleFrame`, `captionTextStyleOf`, `captionSizeFactorOf`, `CaptionColours`, `CaptionFill`,
    `captionOutlineShare`, `CaptionTone`;
  - `CutOutFrame(image:, cacheKey:, height:)`: a figure with the theme's shadow or sticker edge (`CutOutEdge`);
  - the icons' model: `IconId` (open id), `IconLibrary` (`find`: the form's own drawing, else the common one in the
    form's colours, else none), `IconForm`, `IconDrawing`, `LogoDefinition`; `materialGlyphFor`,
    `hasMaterialGlyph`, `unknownGlyph`; `contrastRatio`, `relativeLuminance`.

**Depends on:** no module; `lib/core` for the l10n texts and the one `SearchField`. Packages: `flutter_riverpod`
(`presentation/`), `shared_preferences` (`data/`).
**Used by:** the app shell (the licences; `KritzelThemeScope` around `MaterialApp`, the look read before the first
frame in `run_kritzel_theater.dart`); later the `presentation/` code of `ai_access`, `audio`, `drawings`,
`stories`, `theater` and `editor` (allowed by `architecture-rules.json`; `domain/` and `data/` never, guard
`test/architecture/themes_use_guard_test.dart`).

**Rules (ADR-0026, ADR-0031):**
- The reader keeps unknown keys (`extras`) and ignores them; a definition with a broken value, an unknown renderer or
  an unknown shape language is skipped and reported; the rest load.
- A preset that names a missing theme, medium or font is skipped and reported, so asking for it gives `kids`; a
  missing `kids` preset is replaced by the built-in one (`builtInKidsPreset`, the design system's values).
- An unknown stored preset id is kept in the store and shown as `kids`.
- Problems stay on the catalog (`LookCatalog.problems`) for tests and labs; nothing is logged.
- **The painter** (plan media-painter):
  - One seed gives one picture: the same drawable, style, size and pixel ratio paint the same pixels, on every run.
  - The paper's grain is in screen points: a tile of 320 texels covers 320 points at a tablet's size and less on a
    phone (`PaperTooth.pointsPerTile`), whatever the device's pixel ratio.
  - Drawing in adds only the new strokes: an element keeps an image and the strokes of its last frames; a frame
    records what its time allows at the pace, and the recent strokes are folded into the image every 8 frames and
    at the end. No frame repaints the whole picture stroke by stroke.
  - Drawing in keeps the design system's limits (section 6): the pace rises and the pen lifts shorten until a
    heading takes at most 5 s (2.5 s on a later visit), an icon 3 s (1.5 s) and a logo 5 s (2 s); an element also
    ends at its limit whatever its strokes cost.
  - Reduced motion (the device's setting or the app's "less motion") shows the finished picture in the first frame;
    switching it on finishes what is being drawn.
  - A slow device gets everything finished: when more than a third of the frames of the first two spells of drawing
    in (at least 12 frames) took longer than 33 ms, nothing draws in for the rest of the run. Nothing is stored.
  - The cache never exceeds its budget; an element on screen keeps its own picture, so dropping one from the cache
    never blanks the screen. Its key is the drawable, the style, the size in pixels and the pixel ratio.
  - `onDone` always comes: for a finished element, for one without any room, and for one that stays empty because
    the resources could not be loaded (`MediaHost.loadFailed`); no screen waits for a drawing that never comes.
  - Drawn in or painted at once, an element lays the same strokes (a neon echo and a second pass included).
  - White space is never drawn: a line break starts a new line, spaces and tabs part words, a no-break space keeps
    its word together.
  - A letter a pen font lacks is taken from the extra glyphs, then from a plain stand-in (ẞ → ß, „ → "), then `?`;
    a broken stroke file or icon part is skipped and reported (`MediaResources.problems`, `IconPathReading.problems`).
  - Neon's glow is three added strokes, no blur. Neon and the line-only graphite fill nothing.

- **The components** (plan theme-components):
  - One scope, one theme: `KritzelThemeScope` sits above `MaterialApp`; the Material theme is built once per
    preset (the same preset gives the identical `ThemeData`), and a changed choice changes the whole app at the
    next frame. Scaffolds have the ground's colour; the paper's tooth is `PaperGround`'s, per screen.
  - Material's text sizes stay as they are; the reading font and the colours change. No button has an outline
    rule: Material's outlined button is the quiet secondary action in every theme.
  - A label takes two lines at full size before it shrinks, and a word is never broken, at text scale 2.0 too
    (`fitWritten` for written labels, `ReadingLabel.fitFactor` for labels in the reading font; usability U6, U14).
    Bilderbuch's labels and every tab's label are in the reading font; the other themes write their actions.
  - A component is one thing for the screen reader: a heading once (as a heading), a button once with its label,
    an icon silent unless it is given a label. A button can be taken while it is still being drawn.
  - Touch targets are at least 48 points, a primary action's 64.
  - Colours: reading text has at least 4.5 : 1 against its ground; written labels and icons at least 3 : 1. A
    palette colour that falls short when a text is written word by word is darkened (or lightened on a dark
    ground) in its own hue until it has 3 : 1 (`KritzelLook.writingPalette`).
  - An icon is found by id: the preset's own form, else the common form in the preset's medium and colours, else
    a plain Material glyph in the ink (an id from a later version: `unknownGlyph`). While the icon files still
    load, an icon's place is empty, so no glyph flashes. The icon reader keeps unknown ids and keys, skips a
    drawing that is no text and names it, and reads a newer version as far as it understands it (ADR-0026).
  - Sheets are bottom sheets in phone portrait and side panels in phone landscape and on tablets; a dialog's
    actions are one row or one column, never mixed (U32); `FilterBar` in phone landscape leaves the side to
    `DrawnTabs`' rail (U13).
  - The filter bar's search field is the app's one `SearchField` (`lib/core/widgets/search_field.dart`), with the
    look's marks; its X clears it (guard `search_field_guard_test.dart`).
  - A speech bubble's outline is one kept picture per size and seed; while the tail's tip moves only the fill and
    the tail are painted (a `DrawnBox` paints its layer again only when its picture changes).
  - A cut-out's edge (the soft shadow, or the white sticker rim of 3 % of the height) is made once per figure,
    size and edge from the picture's outline and kept in the picture cache; the picture itself is never changed.
  - The area behind the parent gate is always the grown-ups' preset with graphite as line only.

**Internal layout:**
- `definitions/`: `domain/` `look_definitions.dart` (the model), `look_catalog.dart` (`LookCatalog` with its fallbacks,
  the built-in kids preset), `look_source.dart`, `look_choice.dart`, `look_rules.dart`; `data/` `look_codec.dart` (the
  tolerant reader), `bundled_look_source.dart` (`BundledLookSource`, `lookCatalogOf`), `bundled_fonts.dart` (the font
  list), `preferences_look_choice_store.dart`, `schema/themes.v1.schema.json`; `presentation/` `look_providers.dart`,
  `theme_licences.dart`; entries `definitions/definitions.dart` and `definitions/definitions_model.dart` (domain only).
  `definitions/definitions_data.dart` is the data entry (the pen fonts' ids and folder, for `media/data`).
- `media/`: `domain/` `seeded.dart` (the random numbers, noise and the tooth's numbers), `drawable.dart`,
  `icon_path_format.dart`, `pen_font.dart`, `writing_layout.dart` (lines, word wrap, fitting, pen lifts),
  `medium_numbers.dart`, `slow_device_rule.dart`; `data/` `pen_font_codec.dart`, `bundled_pen_fonts.dart`;
  `presentation/` `media_painter.dart` (`MediaPainter`: `stroke`, `fill`, one class per renderer in `renderers/`:
  `ColouredPencilRenderer` and `GraphiteRenderer` on `DryRenderer`, `FingerPaintRenderer`, `NeonRenderer`),
  `element_steps.dart` (an element as paint steps and pauses), `drawn_element.dart` (the kept picture),
  `picture_cache.dart`, `picture_cache_scope.dart`, `media_resources.dart`, `tooth.dart`, `geometry.dart`,
  `drawn_box.dart`; entry `media/media.dart`.
- `media/presentation/written_fit.dart`: `fitWritten`.
- `components/`: `domain/` `icon_id.dart` (`IconId`, `KIcons`), `icon_library.dart`, `contrast.dart`; `data/`
  `icon_codec.dart` (the tolerant reader of the icon and logo files), `bundled_icons.dart`; `presentation/`
  `kritzel_theme_scope.dart` (the scopes), `kritzel_look.dart`, `theme_data.dart` (`themeDataFor`, `LookColours`),
  `specs.dart` (the plain values components take), `shapes/` (`shape_language.dart` and one file per language:
  `paper_strips.dart`, `book_pages.dart`, `neon_marks.dart`, on the shared `action_box.dart` and `tab_box.dart`),
  `parts.dart` (the tappable, announced box every action is; `ReadingLabel`; the ground's painter),
  `written_text.dart` (`WrittenText`, `DrawnIcon`, `DrawnLogo`), `material_glyphs.dart`, `basics.dart`,
  `count_badge.dart`, `surfaces.dart`, `finding.dart`, `pages.dart`, `captions.dart`, `cut_out_frame.dart`; entry
  `components/components.dart`.
- `settings/`: only its entry until plan look-setting.
- Outside `lib/`: the developer gallery `tool/themes_gallery_main.dart` with `tool/themes_gallery/` (a page per
  medium, a writing page, a home-like board per look, the frame-time bench `KRITZEL_LAB=look-bench`; the sample
  icons are the look check's own drawings), and since plan theme-components "Components": a page per component
  (`component_pages.dart`, `component_demos.dart`) with switches for the preset, the text scale and the pace
  (finished, first visit, later visit) and a list of the icon ids without a drawing; its figures are made up
  (`made_up.dart`); built as the flavour `lab` on Android. Numbers:
  [design speed](../evaluations/design-speed.md).

**Tests:** `test/features/themes/` (reader, catalog, rules, store, font licences, the golden swatch boards per preset
in `goldens/`), `test/features/themes/media/` (the seeds and noise, the pen fonts and text layout, the icon path
format, the renderers and the same picture for the same seed, the time limits, new strokes only per frame, the cache,
the slow-device rule, `DrawnBox` at phone and tablet sizes both ways round at text scale 1.0 and 2.0, and three golden
boards per medium: phone sizes, tablet sizes, half drawn), `test/features/themes/components/` (the scope on the app
and the Material theme per preset; every component in every preset at the four sizes, in German and English, at text
scale 1.0 and 2.0 without an overflow; touch targets, two-line labels, what the screen reader hears, a tap while
drawing in, reduced motion, the contrast of every bundled preset; the finding and page components' rules; the icon
files, their reader and the fallbacks, every `KIcons` id with a common form or a glyph; the captions, the bubble's
outline kept while the tail moves; the cut-out frame: source unchanged, edge made once; golden boards per component
group, preset and device, with made-up figures only; helpers in `test/support/look.dart`), `test/tool/themes_gallery_test.dart` (the gallery, the
home-like board, the bench and its numbers); the golden harness `test/support/golden.dart` (bundled fonts loaded, a tolerant comparator, the phone
and tablet sizes). The golden files are Linux's (plan Decision 10: macOS differed on about 9 % of a board's pixels):
only a Linux run compares them, elsewhere the comparison is skipped with a note; `.github/workflows/goldens.yml` writes
them on Linux and uploads them as the artifact `look-goldens`, by hand or on a pull request that changes them. To look
at the pictures on a developer's machine, `KRITZEL_GOLDEN_PREVIEW=<folder> flutter test test/features/themes` writes
each compared picture into the folder (never the golden files).

## Structure (level 2)
Refines the `themes` block of the level-1 view ([architecture §5](../architecture/architecture.md#5-building-block-view)).
Each part is a folder `lib/features/themes/<part>/` with its own layers and an entry `<part>/<part>.dart`;
`themes.dart` exports from the part entries. `python3 scripts/check_boundaries.py` enforces the parts (config
`parts.themes` in `architecture-rules.json`).

```mermaid
%% arch:level-2 themes
flowchart LR
  subgraph themes_["themes (level-1 block; public entry themes.dart)"]
    definitions["definitions<br/>model, rules, reader and schema, bundled source,<br/>choice and its store, font licences"]
    media["media<br/>drawables, pen fonts, four renderers, the kept picture,<br/>picture cache and scope, DrawnBox"]
    components["components<br/>scope, ThemeData, shape languages, components,<br/>icons and logos, captions, cut-out frame"]
    settings["settings<br/>first start, the section Look (plan look-setting)"]
  end
  media --> definitions
  components --> media
  components --> definitions
  settings --> components
  settings --> definitions
```
