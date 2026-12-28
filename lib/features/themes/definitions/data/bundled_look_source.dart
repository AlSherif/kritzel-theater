// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../domain/look_catalog.dart';
import '../domain/look_definitions.dart';
import '../domain/look_source.dart';
import 'bundled_fonts.dart';
import 'look_codec.dart';

/// The look's definitions shipped with the app: `themes.json`, `media.json` and `presets.json`
/// in `assets/themes/`, read from the asset [bundle] (default: the app's), checked against the
/// bundled fonts. A file that can't be loaded is a problem on the catalog.
final class BundledLookSource implements LookSource {
  BundledLookSource([AssetBundle? bundle]) : _bundle = bundle;

  final AssetBundle? _bundle;

  @override
  Future<LookCatalog> load() async {
    final bundle = _bundle ?? rootBundle;
    final texts = <String, String>{};
    final problems = <DefinitionProblem>[];
    for (final name in const [themesFileName, mediaFileName, presetsFileName]) {
      try {
        texts[name] = await bundle.loadString('$themesAssetDir/$name');
      } on Object catch (e) {
        problems.add(DefinitionProblem(name, 'not found ($e)'));
      }
    }
    return lookCatalogOf(texts, problems: problems);
  }
}

/// The catalog of the three files' [texts] (file name → contents; a missing one reads as
/// empty), checked against the bundled fonts: for [BundledLookSource] and for tests, which have
/// the files at hand.
LookCatalog lookCatalogOf(Map<String, String> texts,
    {List<DefinitionProblem> problems = const [],
    Set<String>? readingFonts,
    Set<String>? penFonts}) {
  DecodedDefinitions<T> read<T>(
          String name, DecodedDefinitions<T> Function(String, String) decode) =>
      texts[name] == null
          ? DecodedDefinitions<T>(const [], const [])
          : decode(name, texts[name]!);
  final themes = read(themesFileName, decodeThemes);
  final media = read(mediaFileName, decodeMedia);
  final presets = read(presetsFileName, decodePresets);
  return LookCatalog.of(
    presets: presets.definitions,
    themes: themes.definitions,
    media: media.definitions,
    readingFonts:
        readingFonts ?? {for (final f in bundledReadingFonts) f.family},
    penFonts: penFonts ?? bundledPenFonts.toSet(),
    problems: [
      ...problems,
      ...themes.problems,
      ...media.problems,
      ...presets.problems,
    ],
  );
}
