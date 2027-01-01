---
type: Module
title: themes
description: How the app looks, for whom, and paints it (ADR-0031) - the look's definitions (presets, themes, media) as versioned data files with a tolerant reader, the family's chosen look, the rules of pace, first visit and the grown-ups' graphite variant, the bundled reading fonts and pen fonts with their licences, and the painter (the part media) - four renderers behind one interface, typed drawables (path, text, paper), drawing in by adding only the new strokes to a kept picture, a picture cache with a byte budget, the paper's tooth in screen points and a fallback for slow devices; and the components (the part components) - the scope with a Material theme built from the preset on the whole app, three shape languages, the components screens are built from, the icon files with their fallbacks, the caption components and the cut-out frame; and choosing the look (the part settings) - the first-start question, the settings section Look, and what the app remembers about choosing. Uses no module; used by the app shell and, from their presentation code, by every feature module.
tags: [module, themes, design, presets, media, painter, fonts, licences, definitions]
status: draft
generated: { by: claude-code/claude-fable-5-2, at: 2026-12-29T20:00:00Z }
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
move to the components in the design plans 10 to 13. Plan
[motion-and-sound](../plans/m5-themes-design-4-motion-and-sound.md) made the look move and sound: a screen with a
`ScreenHeading` counts its visits (slow the first time, faster afterwards and on coming back), screens change the way
the theme says, and the look's sounds go out through the `InterfaceSounds` port, which the app shell wires to
`audio`. Plan [look-setting](../plans/m5-themes-design-5-look-setting.md) built the part `settings`: a family
chooses its look at the first start ("Who is the app for?") and under Settings → Look; until it chooses, the look is
the default, `kids`.
Knows no figure, drawing, story or AI audience: the app shell pairs a look with a story audience, sets the audience
with the look picked at the first start and, in the settings, offers the one after the other was changed
(`lib/app/look_offer.dart`; see "Choosing the look" below).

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
  ids the look check drew, and `common.json` (form `common`: all 141 ids of `KIcons`, drawn in the preset's medium);
  and the logos in `assets/themes/logos.json` (format `kritzel-theater.themes.logos`: id → form and drawing);
- per preset in `presets.json`: the optional `readingFontSizeFactor` (what a size is multiplied by so the reading
  font's small letters are as high in every look; measured from the font files; absent: 1);
- per medium in `media.json`'s `settings`: the renderer's numbers, the icon numbers included (`iconLine`, `iconFill`,
  `iconBed`, `iconFsp`, `iconReach`, `iconWob`, `iconTwice`, `iconEcho`, `iconLinesOff`, `outlineSelf`,
  `outlineDarken`, `noOutlineFrom`); a missing number takes the look check's value (`MediumNumbers`);
- in memory only: finished pictures in the `PictureCache` of a `PictureCacheScope` (48 MB by default, least recently
  used out first, emptied on memory pressure and when the look changes), a cut-out's baked edge among them
  (`CutOutFrame`; the stored cut-out is never changed);
- the look's sounds: `assets/themes/sounds.json` (format `kritzel-theater.themes.sounds`, version 1: the sound files
  by id, and per kind of event the sound it makes by medium, then theme, then the event's own) and the seven files in
  `assets/themes/sounds/` (AAC in `.m4a`, mono) beside `made.json` (what the script measured on each encoded file:
  seconds, peak in dBFS, bytes, SHA-256) and `credits.txt`; made by `tool/themes/sounds/make_sounds.py` (Python's
  standard library; encoded with macOS's `afconvert`; `--check` compares the files with `made.json`);
- in memory only, for one app run: the screens' visits (`VisitLog`);
- the family's choice in `shared_preferences`: `themes.preset` (kept as stored, even an unknown id), `themes.graphite`,
  `themes.lessMotion`, `themes.soundsOn` (the sounds are off by default since 2026-12-29; the switch's first key,
  `themes.sounds`, was written with every look change while the default was on, so it is no longer read and the
  next write removes it);
- beside it what the app remembers about choosing (`LookMemory`, the same store): `themes.firstStartDone` (the
  first-start question is behind this install), `themes.firstStartAsked` (it was put in front of this install and
  stays due until answered), `themes.firstStartLook` (the look picked at the first start while the shell's
  follow-up, the story audience, is still open; no entry once settled), `themes.offeredFor` (the story audiences the matching look was offered for) and
  `themes.offeredAudienceFor` (the looks the matching story audience was offered for); ids kept as stored.

**Public interface:** `lib/features/themes/themes.dart`:
- the model: `PresetId` (open id; `kids` is the fallback), `LookPreset`, `ThemeDefinition` with the closed
  `ThemeShapes` (`paperStrips`, `bookPages`, `neonMarks`), `MediumDefinition` with the closed `MediumRenderer`
  (`fingerPaint`, `colouredPencil`, `graphite`, `neon`), `LookCatalog` (`presetOrDefault`, `presets`, `theme`,
  `medium`, `problems`), `DefinitionProblem`, `builtInKidsPreset`, the port `LookSource`;
- the choice: `LookChoice` (`preset`, `graphite`, `lessMotion`, `sounds`; defaults `kids`, `random`, off, off),
  `GraphiteUse`, the port `LookChoiceStore`;
- choosing (plan look-setting): `LookFirstStart(onChosen:)` and `LookSettingsSection` (the part `settings`);
  `LookMemory` (`firstStartDue`: asked and not answered) with the port `LookMemoryStore`,
  `lookMemoryStoreProvider`, `initialLookMemoryProvider` (null unless the shell read the store: then nothing is asked
  and nothing is offered) and `lookMemoryProvider` (`askFirstStart`, `finishFirstStart`, `rememberLookOffer`,
  `rememberAudienceOffer`); `PresetLookScope` (one preset's look for a subtree, for choosing only);
- the rules: `paceFor(preset, thing, firstVisit:)` with `DrawnThing`, `Pace` and `LookTimes`; `fitWriting` and
  `writingSeconds` (a heading keeps its limit, pen lifts included); `ScreenVisits` and `ScreenVisit` (first visit in
  this run, one random draw per visit); `graphiteVariantFor(use, picturesScreen:, visit:)` with `GraphiteVariant`;
- the sounds: the port `InterfaceSounds` (`play(SoundId)`: never throws, never waits) with `SilentSounds`, the open
  ids `SoundId` and `LookEvent` (`writing`, `screenChange`, `tab`, `filterMark`, `tap`), `SoundMap` with `EventSounds`
  (`soundFor(event, theme:, medium:)`, `assetOf(id)`), `interfaceSoundsProvider` (silent until the shell overrides it)
  and `soundMapProvider`;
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
  - motion (plan motion-and-sound): `kritzelRouteObserver(context)` for `MaterialApp.navigatorObservers`, `VisitLog`
    and `VisitPace.of(context)` (the visit of the screen a widget is on); `themedRoute(builder, origin:)` →
    `ThemedPageRoute`, `ScreenChanges` (the themes' words and durations) and `LookPageTransitionsBuilder`, which
    `themeDataFor(preset, shapes:, screenChange:)` puts into the Material theme for every platform;
    `ScreenHeading(title, screenId:, pictures:)` says its screen is there; `DrawnBox(visit:)` draws in again for
    another visit; `PictureCacheScope(onDrawIn:)`; `KritzelThemeScope(visits:, media:)` and `LookScope(byVisit:)`;
  - basics: `PaperGround`, `ScreenHeading`, `WrittenText` (`WrittenSize`), `ReadingLabel`, `DrawnIcon` (by `IconId`;
    `KIcons` lists the app's ids), `DrawnLogo`, `KritzelButton` (`ActionRank`), `DrawnTile`, `DrawnTabs` (`TabSpec`;
    a side rail with a vertical axis), `CountBadge`;
  - surfaces: `showPaperSheet`, `showPaperDialog`, `PaperDialog`, `ActionsRowOrColumn` (`ActionSpec`),
    `sheetIsSidePanel`;
  - finding (usability round 5, ADR-0032; they know no module and no query): `FilterBar`, `SortButton`,
    `showSortDialog` (`SortChoice`), `FilterMark` and `FilterMarks`, `FilterSheet` and `showFilterSheet`
    (`FilterGroupSpec`, `ChoiceSpec`), `PickBar` (its "All", "None" and "Done", then its actions, shrink to their
    icons where one line has no room), and since plan
    [library-filter-sort](../plans/m5-themes-design-6-library-filter-sort.md) the composite `FindBar` over
    `FindValues` (the bar, its sheet and sort dialog, the marks, an optional quick mark `findQuick`; no filter button
    when there is nothing to filter) and `NothingFound` (the empty result with the drops that help and "Show all");
    `FilterBar` names what it searches in and how it is sorted for screen readers and keeps one search target on;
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
**Used by:** the app shell (the licences; `KritzelThemeScope` around `MaterialApp` with `kritzelRouteObserver`; the
sounds' port wired to `audio` in `look_sound_wiring.dart`; the look read before the first
frame in `run_kritzel_theater.dart`); `stories`' playbill (`maker/presentation/playbill_text.dart`: the title as a
`WrittenText` in its own `LookScope`, plan playbill); later the rest of the `presentation/` code of `ai_access`,
`audio`, `drawings`, `stories`, `theater` and `editor` (allowed by `architecture-rules.json`; `domain/` and `data/` never, guard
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
  - Drawing in adds only the new strokes: an element keeps an image; a frame records what its time allows at the
    pace, and the next frame that draws folds it into the image, so each stroke is rasterized once. No frame repaints
    the whole picture stroke by stroke. Until plan design-speed-check the strokes of eight frames waited for a fold
    and were rasterized again in each of them, which cost the dry media most of their frames on Android
    ([design speed](../evaluations/design-speed.md)).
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
- **Built for the screens** (plan design-home-library, the first design plan; the conversion steps and checks are in
  the [design system](../design-system.md), section 10):
  - `PaperScreen` is a whole screen: the ground, the `ScreenHeading` with its leading and its actions, and the body in
    the safe area; `PaperCard` is the look's card with a tap, a long press and a chosen state; `IconAction` is an
    action shown as its drawn icon alone, announced by its label, at least 48 points; `LinkTile` (moved here from
    `lib/core/widgets`) is one thing in a row of links, on the look's card.
  - `PaperRow`, `PaperSection` and `ParentPage` (plan design-settings-theater): a list row on the look's card (a
    drawn icon, the title, a hint, what stands at its end; a row with `onTap` shows the chevron; at least 72 points
    high), a card with a headline around a section's children, and a page behind the parent gate (`ParentAreaScope`
    around a `PaperScreen` whose body is one scrolling column, at most `maxWidth` wide, 720 by default).
  - `parentGateLook` (`parent_gate_look.dart`): the `ParentGateLook` theme extension of `lib/core`'s parent gate,
    part of every `ThemeData` the look builds like `GlyphLook`: the gate opens with `showPaperDialog` in the look of
    the place that asks and sits on a `PaperDialog` (640 points wide when its pad lies beside the texts;
    `PaperDialog.maxWidth`).
  - `showNote` and `hideNote` (`notes.dart`): the look's paper note at the top edge, in the app's top overlay and so
    above sheets and dialogs; one at a time, gone after 4 s (7 s with an action) or at a tap, announced to the screen
    reader; on a phone it leaves the heading's back mark free, and its action goes under its words where
    one line has no room. On a screen at least 600 points wide, where the heading's actions stand beside its
    title, it keeps clear of them (`HeadingActions.onTop`, the actions of the screen on top): it lies over the title,
    between the back mark's place and the actions, where that leaves 200 points (the owner's feedback on plan
    design-stories-editor: "saved" over "Undo" on a wide screen); on a phone it stays in the middle. It replaces Material's snack bar on converted screens (U13). No sound.
  - `askToLeave` with `LeaveChoice` (`leave_dialog.dart`, moved here from `lib/core/widgets`): "Save", "Discard" or
    "Cancel" as a `PaperDialog`, which scrolls as a whole when its column of actions is higher than the screen.
  - `DrawnIcon` answers intrinsic and dry layout with its size, so it is safe inside Material's dialogs, menus and
    list tiles, and keeps its size in the middle of a place that is larger.
  - `DrawnTabs` in a row: equal shares where every name has room at four fifths of its size (`smallestLabel`) or
    more; else each tab as wide as its name needs, the rest shared out; and where even that has no room (a narrow
    phone, large text, a long word) the row scrolls and brings the chosen tab into view. A name is never broken.
  - `CutOutFrame` takes a `placeholder` for a picture that can't be read.
- **Built for the scan and the review** (plan
  [design-scan](../plans/m5-themes-design-11-design-scan.md); `components/presentation/overlay_marks.dart` and
  `basics.dart`):
  - `OverlayColours` (`OverlayColours.of(preset)`, `overlayColoursOf(context)`): the two colours of marks and
    outlines over a picture, from the preset's own colours (its strongest colour and the strong colour whose hue is
    farthest from it; a preset with one colour gives its ink as the second), each with its under-stroke (white;
    near-black under a light colour), so a line reads on any drawing. No new colour in a preset.
  - `OverlayMark` (`.icon`, `.path`, `OverlayMark.ring`): a mark drawn over a picture in the look's medium, in an
    overlay colour over its under-stroke; no paper piece, no taps (an indicator is no button, U8); its picture is
    made once and kept; silent for the screen reader unless it has a label.
  - `StickerPiece`: a piece of paper cut with scissors in one of the look's colours, with a soft shadow; the piece
    the "Cover the name" step will lay over a written name (the step itself is not built).
  - `PaperScreen.roomyActions` (labelled buttons, undo and redo: beside the heading from 600 points of width, in a
    row under it when narrower) and `PaperScreen.note` with `PaperNote` (a screen's instruction as a paper note
    under the heading, in the screen's flow, never over anything; U7).
  - Since plan [design-stories-editor](../plans/m5-themes-design-12-design-stories-editor.md) (`waiting_mark.dart`):
    `WaitingMark` (a drawn icon, by default the pencil, key `waitingMark`) says that something is being made; it
    stands in `Redrawing`, which draws its child again every 2.8 s (`Redrawing.pace`; a timer, no ticker; still
    where the look is still). `KritzelButton.busy` and `IconAction.busy` show the waiting icon in a `Redrawing` in
    the icon's place and take no tap; a running `StepRow` shows the `WaitingMark`. `showPaperSheet(closeKey:)` gives
    a sheet a close mark at its top; `PaperScreen.resizesForKeyboard: false` keeps a screen's size under the
    keyboard (the story editor); with the keyboard up a bottom sheet takes all the room that is left (else at
    most 88 % of the height). `Pressable` and `DrawnTile` take `autofocus` (the way used last in "Create a
    story"). The entry also exports `DrawnLine` and `Pressable`. Tests find a wait with
    `isBusyMark` (`test/support/real_io.dart`), device tests with `busyMarks()` (`integration_test/support/busy.dart`).
  - Since plan [design-speed-check](../plans/m5-themes-design-15-design-speed-check.md): `TileWrap` (a wrapping grid
    of equal tiles for a chooser with a tile per figure: every tile has its place from the start, 16 are there in the
    first frame, then one more a frame while the page draws in and four when it does not; each tile is a layer of its
    own). Every tile ends up in the tree, unlike a lazy grid's.
  - The shared widgets of `lib/core/widgets` draw their marks as `Glyph`s: `themes` puts a `GlyphLook` (a
    `ThemeExtension`) into its `ThemeData` that draws each `GlyphId` as a `DrawnIcon`; without it a Material glyph
    shows. `lib/core` imports no module.

- **Motion** (plan motion-and-sound; design system section 6):
  - A screen counts its visits once a `ScreenHeading` is on its route: the heading declares the screen (its
    `screenId`, else the route's name, else the title) to the scope's `VisitLog`, and `KritzelThemeScope.of` then
    gives everything on that route the look of the visit: drawing in at the first pace the first time the screen is
    shown since the app started, at the later pace afterwards. A route keeps the screen it was first given. Without
    a heading nothing counts visits and the look is as it is (finished). What was built on the route before
    its heading joins the visit in the next frame.
  - Coming back (the page above was left; `kritzelRouteObserver` tells) is a new visit at the later pace, and
    everything draws in again. Closing a sheet, a dialog or a menu is no coming back.
  - A visit draws once for the grown-ups' graphite "at random", and every element on the screen is painted in that
    variant; "by content" gives shaded on a screen marked `pictures`. Nothing is stored: a new app run starts over.
  - Screens change the way the theme's `screenChange` says, on every platform, also when they are opened with a
    plain `MaterialPageRoute`: `tearOrLay` (the sheet comes down from above and is laid on, 380 ms; torn off upwards
    on leaving), `pageTurn` (the page is uncovered from the route's `origin` or the lower outer corner, a fold
    running ahead, 420 ms), `flicker` (two flickers and a cut, 180 ms); a word of a later version is a short fade.
    None is longer than 450 ms (`ScreenChanges.longest`).
  - A change is a function of the route's animation alone, so the system's ways back move it with the finger
    through the route's public back-gesture handlers: Android's predictive back, and on iOS a swipe from the
    leading edge (20 points or the safe area), which takes touches only where a swipe back is possible now. A
    gesture let go to leave goes on from where the finger was (the module pops the route itself; the route's own
    commit handler would start the change over). A swipe across the content never changes the screen.
  - With reduced motion (the device's setting or "Less motion") a change is a plain cut in both directions (a
    left screen is gone at once), and nothing draws in.
  - The finished screen is the screen alone: no layer of the change stays on it, and its state is kept while the
    change's wrapping comes and goes (one global key per route).
- **Sound** (plan motion-and-sound; design system section 7):
  - The module plays nothing itself and uses no module: sounds leave through `InterfaceSounds`, silent unless the
    shell wires it (`lib/app/look_sound_wiring.dart`: `audio`'s quiet playback, only while nobody holds the sound
    focus, stopped when somebody claims it, at a fixed low gain).
  - One sound per kind of event, found by medium, then theme, then the event's own; an event or a sound the map
    lacks is silent. The reader keeps events and sound ids it doesn't know, takes only a plain file name in the
    sounds folder and names what it skipped (`SoundMap.problems`; ADR-0026).
  - Never more than one sound in 80 ms (`LookSounds.gap`); none unless the family switched "Sounds" on (off by default; owner, 2026-12-29). A plain tap
    waits 40 ms and gives way to what it set off (a screen change, a tab).
  - What sounds: a text starting to be written (`PictureCacheScope.onDrawIn`), a screen change's start in either
    direction (not under reduced motion, not while a back gesture only moves it), a tab, a filter mark set in the
    filter sheet or removed, and every other tappable component (`Pressable`'s `sound`).
  - The sound files keep the limits a test checks: at most 1.5 s, 40 KB and a peak of −12 dBFS, measured by the
    script on the encoded file and recorded with its hash.

**Internal layout:**
- `definitions/` since plan motion-and-sound also: `domain/interface_sounds.dart` (the port, the ids, the map),
  `data/sound_codec.dart` (the tolerant reader, the bundled file).
- `components/` since plan motion-and-sound also: `presentation/visit_pace.dart` (`VisitLog`, its observer,
  `VisitPace`), `themed_route.dart` (the three changes, the builder, the back gestures), `look_sounds.dart` (the
  dispatcher `LookSounds` with its gap and the tap's delay).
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
  `count_badge.dart`, `surfaces.dart`, `finding.dart`, `pages.dart`, `captions.dart`, `cut_out_frame.dart`,
  `notes.dart`, `leave_dialog.dart`; entry
  `components/components.dart`.
- `settings/`: `presentation/` `look_first_start.dart` (`LookFirstStart`), `look_settings_section.dart`
  (`LookSettingsSection`), `preset_card.dart` (a look's card in its own look, the grid, the caption "theme · medium");
  entry `settings/settings.dart`. The memory is `definitions/domain/look_memory.dart`, stored by
  `PreferencesLookChoiceStore`; `components/presentation/preset_look_scope.dart` is `PresetLookScope`.
- Outside `lib/`: the developer gallery `tool/themes_gallery_main.dart` with `tool/themes_gallery/` (a page per
  medium, a writing page, a home-like board per look, the frame-time bench `KRITZEL_LAB=look-bench`; the sample
  icons are the look check's own drawings), and since plan theme-components "Components": a page per component
  (`component_pages.dart`, `component_demos.dart`) with switches for the preset, the text scale and the pace
  (finished, first visit, later visit) and a list of the icon ids without a drawing; its figures are made up
  (`made_up.dart`); built as the flavour `lab` on Android. The screens bench `tool/screens_bench_main.dart` with
  `tool/screens_bench/` (plan design-speed-check) opens every screen of the list `tool/themes_gallery/bench_screens.dart`
  in the real app, with 200 made-up figures, and prints one line of frame times per look and visit. Numbers:
  [design speed](../evaluations/design-speed.md).

## Choosing the look
Built by plan [look-setting](../plans/m5-themes-design-5-look-setting.md) (design system section 2; ADR-0031 with its
amendment of 2026-12-27).

- **The first start.** `LookFirstStart` asks "Who is the app for?": the heading is written with the pen tip, the four
  looks are cards (`DrawnTile` with a caption), each in its own look (`PresetLookScope`) with its logo, its name from
  `presets.json` and its theme and medium by name ("Zeichenblock · Buntstift"; no age). The logos draw in one after
  the other (320 ms apart; all at once with reduced motion); a card can be tapped from the first frame. A tap picks:
  the app changes at once, and once the choice is saved the question is marked as answered (a look that could
  not be saved falls back and leaves the question open). "Later" keeps the look as it is
  (`kids`) and answers too. Anyone holding the device may answer; afterwards the look is changed in the settings.
  The hint under the heading says that the choice sets the look and who the stories are written for (measured at
  the screen's width, so the cards get the room that is left); the shell sets the audience (`onChosen`, see "Look
  and story audience").
- **Who is asked.** The shell decides before the first frame (`lib/app/look_start.dart`, `settleLookFirstStart`): an
  install with an empty library is asked, and stays asked until it answers, also after the sample pack filled the
  library and after a start that was left without an answer (`themes.firstStartAsked`); an install that already has a
  drawing or a story is an update and is never asked; a library that can't be read, or that takes longer than 5 s (`lookStartPatience`: the first frame waits for
  this), asks nothing and marks nothing.
  `KritzelTheaterApp` shows the question in place of the start screen while `LookMemory.firstStartDue` holds. Where
  nobody read the memory (`initialLookMemoryProvider` is null: every widget test, every device test but
  `look_setting_test.dart`, the labs) nothing is asked and nothing is offered.
- **Settings → Look.** `LookSettingsSection` on the shell's `LookSettingsScreen` (first entry of the settings hub
  after the language, behind the hub's parent gate): the four cards with the chosen one marked, a preview tile in the
  chosen look (logo, the app's name as written, a primary action; not tappable, one label for the screen reader), the
  four pencil choices only for a look with two medium variants (the grown-ups': lines only, shaded, depending on the
  screen, now one now the other), "Less motion" (it says that the app also follows the device's setting) and "Sounds".
  A change shows on every open screen in the same frame cycle (the Material theme does not fade:
  `themeAnimationDuration` is zero) and is saved at once.
- **Look and story audience.** `themes` never reads or writes the story audience (guard
  `test/architecture/themes_use_guard_test.dart`: the module imports no other feature module). The shell's table
  (`lib/app/look_offer.dart`): `little` ↔ `little`, `kids` ↔ `child`, `teens` ↔ `teen`, `grown` ↔ `adult`; an id that
  is not in it has no partner.
  - **The first start sets both** (owner, 2026-12-29; `setAudienceForFirstLook`): once the start screen is there,
    the picked look's story audience is written through `ai_access`'s `currentAudienceProvider`, without a sheet.
    `little` and `child` directly; `teen` and `adult` (`firstStartAudiencesBehindGate`: they open content, and the
    first start is open to anyone holding the device) only after the parent gate, whose question names the audience
    with that audience's sentence from the AI settings. A gate that was left keeps the look as it was tapped and
    the story audience as it was (the kids' on a new install), and a line on the start screen says so and where a
    parent changes it. Nothing is written when the two already match or the stored audience is one this version
    doesn't know. "Later" writes nothing. The pick stays noted (`LookMemory.firstStartLook`, set with
    `finishFirstStart(picked:)`) until the shell has settled it (`settleFirstStartLook`: written, the gate answered
    or left, nothing to write); it stays open when the app is closed on the maths question or the stored audience
    can't be read, and the next start takes it up again (`_Home` in `lib/app/app.dart`). A write that failed says
    the same line as a gate that was left.
  - **In the settings the partner is offered** (the two stay separate settings: the look under "Look", the audience
    under "AI"). After a look was picked there and the story audience differs, one sheet offers the matching
    audience with that audience's sentence; "Yes" writes it (the hub is behind the parent gate already); "Keep" or
    closing the sheet writes nothing. After a parent changed the story audience in the AI settings, one sheet
    offers the matching look ("Change", "Keep"). Both sheets show once the parent is back on the settings hub,
    never in the middle of the screen where the change was made; each look and each audience is offered once per
    install (`themes.offeredAudienceFor`, `themes.offeredFor`; noted once the sheet was answered or closed); an
    audience that was tried and set back offers nothing; nothing is offered when the two already match or the
    stored audience is one this version doesn't know. The first start notes no offer.

**Tests of choosing the look:** `test/features/themes/look_memory_test.dart` (the store's keys, unreadable values, the
notifier), `test/features/themes/settings/` (`look_first_start_test.dart` and `look_settings_section_test.dart`: phone
and tablet sizes both ways round, German and English, text scale 1.0 and 2.0; the logos one after the other, reduced
motion, a tap while drawing in, "Later"; all four looks live in one frame cycle, the pencil choices for the grown-ups
only, the switches; `look_setting_golden_test.dart`: the question and the section in the kids' look at a phone's and a
tablet's size), `test/app/look_start_test.dart` (who is asked), `test/app/look_offer_test.dart` (the table; the first
start setting the audience, directly or after the parent gate, a gate that was left, no sheet; both offers in the
settings, once each, and that no look change there writes the story audience by itself) and
`integration_test/look_setting_test.dart` (a new install on a device with the real preferences: Teens, the maths
question, dark home and the stories for big kids and teens, a restart, Settings → Look → Kids and its offer kept;
the little ones set directly, the AI settings show them; the grown-ups' gate left; the changed audience's look
offered on the hub).

**Tests of motion and sound:** `test/features/themes/components/visit_pace_test.dart` (first, later, coming back, a
new run, a closed dialog, the seeded graphite draw, "by content", an element drawn in again for another visit),
`themed_route_test.dart` (per theme at phone and tablet size: done within 450 ms, the old screen out of reach, the
system's back, Android's predictive back by its platform messages, the iOS edge swipe and no swipe across content,
the cut with reduced motion and "Less motion", the screen's state kept, the page turn's origin, the sounds),
`look_sounds_test.dart` (the reader, one sound per event and look, off, the 80 ms gap, the tap giving way, the
components with a fake port), `sound_files_test.dart` (length, size, level and hash of each file);
`test/app/look_sound_wiring_test.dart` (the focus) and `integration_test/look_motion_test.dart` (home → library → a
figure → back on a device, with animations and with reduced motion); helpers in `test/support/look_app.dart`.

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
home-like board, the bench and its numbers); `test/tool/screens_bench_test.dart` (every screen with a heading is in the bench's list); the golden harness `test/support/golden.dart` (bundled fonts loaded, a tolerant comparator, the phone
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
    definitions["definitions<br/>model, rules, reader and schema, bundled source,<br/>choice and its store, font licences,<br/>sounds port and map"]
    media["media<br/>drawables, pen fonts, four renderers, the kept picture,<br/>picture cache and scope, DrawnBox"]
    components["components<br/>scope, ThemeData, shape languages, components,<br/>icons and logos, captions, cut-out frame,<br/>visits, screen changes, sounds' dispatcher"]
    settings["settings<br/>the first-start question, the section Look"]
  end
  media --> definitions
  components --> media
  components --> definitions
  settings --> components
  settings --> definitions
```
