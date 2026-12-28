// SPDX-License-Identifier: AGPL-3.0-or-later

/// The look's definitions (ADR-0031, design system sections 2 to 4): presets, themes and media
/// as read from `assets/themes/`. Pure Dart; colours are 32-bit ARGB integers (no `dart:ui`).
library;

/// A preset's id: an open id (ADR-0026). The four bundled presets have constants.
extension type const PresetId(String id) {
  static const little = PresetId('little');
  static const kids = PresetId('kids');
  static const teens = PresetId('teens');
  static const grown = PresetId('grown');

  /// The preset shown when none is chosen or the chosen one is unknown (plan themes-module,
  /// Decision 4).
  static const fallback = kids;
}

/// One audience preset: what a family chooses. It names a theme, a medium (and, for the
/// grown-ups' graphite, a shaded variant), two fonts, an icon form and a logo, and carries the
/// colours and the pace (design system section 2).
final class LookPreset {
  const LookPreset({
    required this.id,
    required this.names,
    required this.theme,
    required this.medium,
    this.shadedMedium,
    required this.readingFont,
    this.readingFontFallbacks = const [],
    this.readingFontSizeFactor = 1,
    required this.penFont,
    required this.iconForm,
    required this.logo,
    required this.ground,
    required this.ink,
    required this.palette,
    required this.penWidth,
    required this.iconPace,
    this.twoPasses = false,
    this.dark = false,
    this.extras = const {},
  });

  final PresetId id;

  /// The preset's name by language code (`de`, `en`).
  final Map<String, String> names;

  /// The ids of its theme and its medium.
  final String theme, medium;

  /// The medium of the shaded variant, for a preset that alternates (the grown-ups' graphite);
  /// null for the others.
  final String? shadedMedium;

  /// The reading font's family (a font bundled by `pubspec.yaml`) and the families to fall back
  /// to, in order.
  final String readingFont;
  final List<String> readingFontFallbacks;

  /// What a size is multiplied by so the reading font's small letters are as high as the other
  /// presets' (measured from the font files; 1: as it is). The theater's captions use it.
  final double readingFontSizeFactor;

  /// The id of the pen font (`assets/themes/strokes/<id>.json`), the icon form and the logo.
  final String penFont, iconForm, logo;

  /// The ground and the reading ink, ARGB.
  final int ground, ink;

  /// The drawing colours, ARGB, at least one.
  final List<int> palette;

  /// The pen's width for written text at 1×, in points.
  final double penWidth;

  /// How fast icons draw in on a screen's first visit, in pixels a second.
  final double iconPace;

  /// Written text goes over twice (the kids' coloured pencil).
  final bool twoPasses;

  /// The ground is dark (the teens' Nachtmarker).
  final bool dark;

  /// Keys this version doesn't know, kept as they were read (ADR-0026).
  final Map<String, Object?> extras;

  /// The name in [languageCode], else English, else any.
  String nameFor(String languageCode) =>
      names[languageCode] ?? names['en'] ?? names.values.firstOrNull ?? id.id;
}

/// A theme's shape language: needs code, so it is a closed list (ADR-0031). A theme that names
/// another one is skipped.
enum ThemeShapes { paperStrips, bookPages, neonMarks }

/// One theme: the ground, how surfaces and buttons are shaped, how screens change (design system
/// section 3).
final class ThemeDefinition {
  const ThemeDefinition({
    required this.id,
    required this.names,
    required this.shapes,
    required this.ground,
    required this.figureEdge,
    required this.screenChange,
    this.settings = const {},
    this.extras = const {},
  });

  final String id;
  final Map<String, String> names;
  final ThemeShapes shapes;

  /// The ground's texture (`fineTooth`, `warmPage`, `none`; open words the painter reads).
  final String ground;

  /// How a figure sits outside the theater (`shadow`, `stickerEdge`; open words).
  final String figureEdge;

  /// How one screen changes to the next (`tearOrLay`, `pageTurn`, `flicker`; open words).
  final String screenChange;

  /// Named numbers, e.g. `stickerRim` (a share of the figure's height).
  final Map<String, double> settings;
  final Map<String, Object?> extras;
}

/// A medium's renderer: needs code, so it is a closed list (ADR-0031). A medium that names
/// another one is skipped; a new medium on a known renderer is a definition.
enum MediumRenderer { fingerPaint, colouredPencil, graphite, neon }

/// One drawing medium: how a line, a fill and a written word are painted (design system
/// section 4). Its settings are the renderer's numbers (the look check's statistics).
final class MediumDefinition {
  const MediumDefinition({
    required this.id,
    required this.names,
    required this.renderer,
    this.grain,
    this.settings = const {},
    this.extras = const {},
  });

  final String id;
  final Map<String, String> names;
  final MediumRenderer renderer;

  /// The paper grain the renderer uses (`fine`, `blotch`; open words), or none.
  final String? grain;
  final Map<String, double> settings;
  final Map<String, Object?> extras;
}

/// Something the reader skipped or could not read, reported and never logged (architecture §8):
/// for the tests and the developer labs.
final class DefinitionProblem {
  const DefinitionProblem(this.file, this.message, {this.id});

  /// The file it was found in (`presets.json`), or the source's name.
  final String file;

  /// The definition's id, when it had one.
  final String? id;
  final String message;

  @override
  String toString() => '$file${id == null ? '' : ' ($id)'}: $message';
}
