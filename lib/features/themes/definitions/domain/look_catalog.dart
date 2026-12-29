// SPDX-License-Identifier: AGPL-3.0-or-later

import 'look_definitions.dart';

/// What was read of the look's definitions, with the fallbacks (ADR-0031, ADR-0026): a preset
/// that names a theme, a medium or a font that isn't there is skipped and reported, so asking
/// for it gives the default preset; a missing default preset (or its theme or medium) is
/// replaced by the built-in one, so the app always has a look.
final class LookCatalog {
  LookCatalog._(this._presets, this._themes, this._media, this.problems);

  /// The catalog of the read definitions: checks every preset's references against [themes],
  /// [media], the bundled [readingFonts] (font families) and [penFonts] (stroke file ids). The
  /// first definition of an id wins; a later one is reported. [problems] are the reader's.
  factory LookCatalog.of({
    required List<LookPreset> presets,
    required List<ThemeDefinition> themes,
    required List<MediumDefinition> media,
    required Set<String> readingFonts,
    required Set<String> penFonts,
    List<DefinitionProblem> problems = const [],
  }) {
    final found = [...problems];
    Map<String, T> byId<T>(String file, List<T> items, String Function(T) id) {
      final out = <String, T>{};
      for (final item in items) {
        if (out.containsKey(id(item))) {
          found.add(DefinitionProblem(
              file, 'a second definition of this id, skipped',
              id: id(item)));
        } else {
          out[id(item)] = item;
        }
      }
      return out;
    }

    final themeById = byId('themes.json', themes, (t) => t.id);
    final mediumById = byId('media.json', media, (m) => m.id);
    final presetById = <PresetId, LookPreset>{};
    for (final preset in byId('presets.json', presets, (p) => p.id.id).values) {
      final missing = [
        if (!themeById.containsKey(preset.theme)) 'theme "${preset.theme}"',
        if (!mediumById.containsKey(preset.medium)) 'medium "${preset.medium}"',
        if (preset.shadedMedium case final shaded?
            when !mediumById.containsKey(shaded))
          'medium "$shaded"',
        if (!readingFonts.contains(preset.readingFont))
          'reading font "${preset.readingFont}"',
        if (!penFonts.contains(preset.penFont)) 'pen font "${preset.penFont}"',
      ];
      if (missing.isNotEmpty) {
        found.add(DefinitionProblem('presets.json',
            'names a missing ${missing.join(', ')}; skipped, the default preset stands in',
            id: preset.id.id));
        continue;
      }
      final unknownFallbacks = [
        for (final f in preset.readingFontFallbacks)
          if (!readingFonts.contains(f)) f
      ];
      if (unknownFallbacks.isNotEmpty) {
        found.add(DefinitionProblem('presets.json',
            'fallback reading font ${unknownFallbacks.map((f) => '"$f"').join(', ')} is not bundled; left out',
            id: preset.id.id));
      }
      presetById[preset.id] = unknownFallbacks.isEmpty
          ? preset
          : _withFallbacks(preset, [
              for (final f in preset.readingFontFallbacks)
                if (readingFonts.contains(f)) f
            ]);
    }
    if (!presetById.containsKey(PresetId.fallback)) {
      found.add(const DefinitionProblem('presets.json',
          'the default preset is missing; the built-in one stands in',
          id: 'kids'));
      presetById[PresetId.fallback] = builtInKidsPreset;
      themeById.putIfAbsent(builtInKidsPreset.theme, () => builtInZeichenblock);
      mediumById.putIfAbsent(
          builtInKidsPreset.medium, () => builtInColouredPencil);
    }
    return LookCatalog._(
        presetById, themeById, mediumById, List.unmodifiable(found));
  }

  final Map<PresetId, LookPreset> _presets;
  final Map<String, ThemeDefinition> _themes;
  final Map<String, MediumDefinition> _media;

  /// What was skipped or could not be read, in the order found.
  final List<DefinitionProblem> problems;

  /// The presets that can be shown, in the files' order.
  List<LookPreset> get presets => List.unmodifiable(_presets.values);

  /// Whether [id] is a preset that can be shown.
  bool has(PresetId id) => _presets.containsKey(id);

  /// The preset [id], or the default one (`kids`) for an id that isn't there (an unknown stored
  /// choice, a skipped definition).
  LookPreset presetOrDefault(PresetId id) =>
      _presets[id] ?? _presets[PresetId.fallback]!;

  /// The theme [id], or null.
  ThemeDefinition? theme(String id) => _themes[id];

  /// The medium [id], or null.
  MediumDefinition? medium(String id) => _media[id];

  List<ThemeDefinition> get themes => List.unmodifiable(_themes.values);
  List<MediumDefinition> get media => List.unmodifiable(_media.values);
}

LookPreset _withFallbacks(LookPreset p, List<String> fallbacks) => LookPreset(
      id: p.id,
      names: p.names,
      theme: p.theme,
      medium: p.medium,
      shadedMedium: p.shadedMedium,
      readingFont: p.readingFont,
      readingFontFallbacks: fallbacks,
      readingFontSizeFactor: p.readingFontSizeFactor,
      penFont: p.penFont,
      iconForm: p.iconForm,
      logo: p.logo,
      ground: p.ground,
      ink: p.ink,
      palette: p.palette,
      penWidth: p.penWidth,
      iconPace: p.iconPace,
      twoPasses: p.twoPasses,
      dark: p.dark,
      extras: p.extras,
    );

/// The kids' preset as the design system fixes it (section 2), for a catalog whose files lack
/// it. The bundled `presets.json` carries the same values.
const builtInKidsPreset = LookPreset(
  id: PresetId.kids,
  names: {'de': 'Für Kinder', 'en': 'For kids'},
  theme: 'zeichenblock',
  medium: 'colouredPencil',
  readingFont: 'Schoolbell',
  readingFontSizeFactor: 1.11,
  penFont: 'tech',
  iconForm: 'pencil',
  logo: 'owlPencil',
  ground: 0xFFFBF8EF,
  ink: 0xFF2B2433,
  palette: [0xFFD9432F, 0xFFEE7D2B, 0xFF2F7FD1, 0xFF3F9B52, 0xFF8A57B8],
  penWidth: 3.8,
  iconPace: 140,
  twoPasses: true,
);

/// Zeichenblock as the design system fixes it (section 3), the built-in preset's theme.
const builtInZeichenblock = ThemeDefinition(
  id: 'zeichenblock',
  names: {'de': 'Zeichenblock', 'en': 'Drawing block'},
  shapes: ThemeShapes.paperStrips,
  ground: 'fineTooth',
  figureEdge: 'shadow',
  screenChange: 'tearOrLay',
);

/// The coloured pencil, filled (design system section 4), the built-in preset's medium.
const builtInColouredPencil = MediumDefinition(
  id: 'colouredPencil',
  names: {'de': 'Buntstift', 'en': 'Coloured pencil'},
  renderer: MediumRenderer.colouredPencil,
  grain: 'fine',
);
