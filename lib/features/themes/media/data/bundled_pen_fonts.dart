// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';

import '../../definitions/definitions_data.dart';
import '../domain/pen_font.dart';
import 'pen_font_codec.dart';

/// The extra glyphs' file beside the stroke files.
const extraGlyphsFile = 'extra.json';

/// The pen fonts read from texts: [strokeFiles] by file name, and the extra glyphs' text.
/// A file that can't be read is left out and named in the problems.
({PenFonts fonts, List<String> problems}) penFontsOf(
    Map<String, String> strokeFiles,
    {String? extraGlyphs}) {
  final problems = <String>[];
  var extra = const <String, Map<String, PenGlyph>>{};
  if (extraGlyphs != null) {
    final decoded = decodeExtraGlyphs(extraGlyphs);
    extra = decoded.byFont;
    problems.addAll(decoded.problems);
  }
  final fonts = <PenFont>[];
  strokeFiles.forEach((name, text) {
    final id = name.replaceFirst(RegExp(r'\.json$'), '');
    final decoded = decodePenFont(name, text, extra: extra[id] ?? const {});
    problems.addAll(decoded.problems);
    if (decoded.font != null) fonts.add(decoded.font!);
  });
  return (fonts: PenFonts(fonts), problems: problems);
}

/// The pen fonts shipped with the app (`assets/themes/strokes/`), read from [bundle] (default:
/// the app's).
Future<({PenFonts fonts, List<String> problems})> loadBundledPenFonts(
    [AssetBundle? bundle]) async {
  final from = bundle ?? rootBundle;
  final texts = <String, String>{};
  final problems = <String>[];
  String? extra;
  for (final id in bundledPenFonts) {
    try {
      texts['$id.json'] = await from.loadString('$strokesAssetDir/$id.json');
    } on Object catch (e) {
      problems.add('$id.json: not found ($e)');
    }
  }
  try {
    extra = await from.loadString('$strokesAssetDir/$extraGlyphsFile');
  } on Object catch (e) {
    problems.add('$extraGlyphsFile: not found ($e)');
  }
  final read = penFontsOf(texts, extraGlyphs: extra);
  return (fonts: read.fonts, problems: [...problems, ...read.problems]);
}
