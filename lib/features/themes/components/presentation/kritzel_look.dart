// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';

import '../../definitions/definitions.dart';
import '../../media/media.dart';
import '../domain/contrast.dart';
import '../domain/icon_id.dart';
import '../domain/icon_library.dart';
import 'shapes/book_pages.dart';
import 'shapes/neon_marks.dart';
import 'shapes/paper_strips.dart';
import 'shapes/shape_language.dart';
import 'specs.dart';
import 'theme_data.dart';

/// The look the components below a `KritzelThemeScope` are built from (plan theme-components,
/// T1): the preset with its theme and medium, the icons, the Material theme made from it and
/// the theme's shape language. Screens don't read it; they ask for components.
final class KritzelLook {
  KritzelLook({
    required this.preset,
    required this.theme,
    required this.medium,
    this.shadedMedium,
    IconLibrary? icons,
    this.iconsLoaded = true,
    this.graphite = GraphiteUse.random,
    this.variant = GraphiteVariant.shaded,
    this.drawIn = DrawIn.finished,
    this.visit,
    this.readingFontFactors = const {},
    Map<String, DrawablePath?>? read,
  })  : icons = icons ?? IconLibrary.empty,
        _read = read ?? {};

  /// The look of [preset] from [catalog]'s definitions; a preset whose theme or medium the
  /// catalog lacks (or no catalog yet) gets the built-in Zeichenblock and coloured pencil.
  factory KritzelLook.of(
    LookCatalog? catalog,
    LookPreset preset, {
    IconLibrary? icons,
    bool iconsLoaded = true,
    GraphiteUse graphite = GraphiteUse.random,
    GraphiteVariant variant = GraphiteVariant.shaded,
    DrawIn drawIn = DrawIn.finished,
  }) =>
      KritzelLook(
        preset: preset,
        theme: catalog?.theme(preset.theme) ?? builtInZeichenblock,
        medium: catalog?.medium(preset.medium) ?? builtInColouredPencil,
        shadedMedium: preset.shadedMedium == null
            ? null
            : catalog?.medium(preset.shadedMedium!),
        icons: icons,
        iconsLoaded: iconsLoaded,
        graphite: graphite,
        variant: variant,
        drawIn: drawIn,
        readingFontFactors: {
          preset.readingFont: preset.readingFontSizeFactor,
          for (final p in catalog?.presets ?? const <LookPreset>[])
            p.readingFont: p.readingFontSizeFactor,
        },
      );

  final LookPreset preset;
  final ThemeDefinition theme;

  /// The preset's medium, and its shaded variant where it has one (the grown-ups' graphite).
  final MediumDefinition medium;
  final MediumDefinition? shadedMedium;
  final IconLibrary icons;

  /// False while the icon files load: an icon then shows nothing yet, not its plain glyph.
  final bool iconsLoaded;

  /// The family's choice for a preset with two medium variants.
  final GraphiteUse graphite;

  /// The variant shown where no screen says otherwise: `shaded` until a screen's visit decides
  /// (`VisitLog.lookFor`).
  final GraphiteVariant variant;

  /// Whether headings, icons and logos draw in. Finished until a screen's visit decides (the
  /// screen's `ScreenHeading`, see `VisitLog`); the developer gallery and tests set it.
  final DrawIn drawIn;

  /// The visit of the screen this look is shown on, or null where no screen counts visits. An
  /// element drawn for another visit draws in again (`DrawnBox.visit`).
  final Object? visit;

  /// The size factor of every bundled reading font, by family (see
  /// [LookPreset.readingFontSizeFactor]).
  final Map<String, double> readingFontFactors;

  late final LookColours colours = LookColours.of(preset, shapes: theme.shapes);

  /// The Material theme of the preset.
  late final ThemeData material = themeDataFor(preset,
      shapes: theme.shapes, screenChange: theme.screenChange);

  /// The theme's shape language.
  late final ShapeLanguage shapes = switch (theme.shapes) {
    ThemeShapes.paperStrips => const PaperStrips(),
    ThemeShapes.bookPages => const BookPages(),
    ThemeShapes.neonMarks => const NeonMarks(),
  };

  /// How a figure sits outside the theater: the theme's word, `shadow` for one this version
  /// doesn't know.
  CutOutEdge get cutOutEdge => switch (theme.figureEdge) {
        'stickerEdge' => CutOutEdge.stickerEdge,
        'shadowAndRim' => CutOutEdge.shadowAndRim,
        _ => CutOutEdge.shadow,
      };

  /// The rim of the sticker edge as a share of the figure's height.
  double get stickerRim => theme.settings['stickerRim'] ?? 0.03;

  /// The medium to paint in for [variant] (default: the look's).
  MediumDefinition mediumFor([GraphiteVariant? variant]) =>
      (variant ?? this.variant) == GraphiteVariant.shaded
          ? shadedMedium ?? medium
          : medium;

  /// The same look with another variant, or drawing in (for a screen's [visit]).
  KritzelLook copyWith(
          {GraphiteVariant? variant, DrawIn? drawIn, Object? visit}) =>
      KritzelLook(
        preset: preset,
        theme: theme,
        medium: medium,
        shadedMedium: shadedMedium,
        icons: icons,
        iconsLoaded: iconsLoaded,
        graphite: graphite,
        variant: variant ?? this.variant,
        drawIn: drawIn ?? this.drawIn,
        visit: visit ?? this.visit,
        readingFontFactors: readingFontFactors,
        // the read drawings are the same for every visit
        read: _read,
      );

  /// The style of a written text in [colour] (default: the preset's colours, word by word),
  /// seeded by the [text] itself, so the same label is always written the same way.
  DrawStyle writing(String text, {int? colour, GraphiteVariant? variant}) =>
      DrawStyle.of(preset, mediumFor(variant),
          seed: hashText(text),
          palette: colour == null ? writingPalette : [colour]);

  /// The contrast a written word or an icon's line has at least against the ground (design
  /// system section 8).
  static const writtenContrast = 3.0;

  /// The preset's colours as words are written in them: a colour too pale against the ground
  /// (the little ones' yellow, the kids' orange) is darkened in its own hue until it has
  /// [writtenContrast].
  late final List<int> writingPalette = [
    for (final colour in preset.palette)
      withContrast(colour, preset.ground, writtenContrast,
          toward: preset.dark ? 0xFFFFFFFF : 0xFF000000),
  ];

  /// The style of a shape drawn with [palette] (default: the preset's).
  DrawStyle drawing(int seed, {List<int>? palette}) =>
      DrawStyle.of(preset, mediumFor(), seed: seed, palette: palette);

  /// The colours of the preset's own icon form: its line colour first.
  List<int> get iconPalette {
    final own = icons.form(preset.iconForm)?.palette;
    return own != null && own.isNotEmpty
        ? own
        : [preset.ink, ...preset.palette];
  }

  final Map<String, DrawablePath?> _read;

  DrawablePath? _drawable(String path, {bool logo = false}) =>
      _read.putIfAbsent('${logo ? 'L' : 'I'}$path', () {
        final reading = readIconPath(path, logo: logo);
        return reading.drawable.parts.isEmpty ? null : reading.drawable;
      });

  /// The drawing of [id] in the preset's form (else the common one) with its style, or null
  /// when nothing draws it. [colour] paints the whole icon in one colour (a neon word's mark).
  ({DrawablePath drawable, DrawStyle style})? icon(IconId id, {int? colour}) {
    final found = icons.find(id, preset.iconForm);
    if (found == null) return null;
    final drawable = _drawable(found.path);
    if (drawable == null) return null;
    final palette = found.palette.isEmpty ? iconPalette : found.palette;
    return (
      drawable: drawable,
      style: DrawStyle.of(preset, mediumFor(),
          seed: hashText(id.id),
          palette: colour != null ? [colour] : palette,
          looseLine: colour ?? found.looseLine),
    );
  }

  /// The preset's logo with its style, or null when the logo's drawing is missing.
  ({DrawablePath drawable, DrawStyle style})? get logo {
    final found = icons.logo(preset.logo);
    if (found == null) return null;
    final drawable = _drawable(found.path, logo: true);
    if (drawable == null) return null;
    return (
      drawable: drawable,
      style: DrawStyle.of(preset, mediumFor(),
          seed: hashText(preset.logo),
          palette: found.palette.isEmpty ? iconPalette : found.palette,
          looseLine: found.looseLine),
    );
  }
}
