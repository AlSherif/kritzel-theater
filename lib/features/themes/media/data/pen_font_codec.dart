// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/pen_font.dart';

// The reader of the pen fonts' stroke files (`assets/themes/strokes/<id>.json`, format
// `kritzel-theater.themes.strokes`, made by `tool/themes/strokes/convert.py`) and of the
// project's own extra glyphs (`extra.json`, format `kritzel-theater.themes.strokes.extra`; plan
// media-painter, Decision 7). Tolerant (ADR-0026): a glyph that can't be read is skipped and
// reported, unknown keys are ignored.

const penFontFormat = 'kritzel-theater.themes.strokes';
const penFontExtraFormat = 'kritzel-theater.themes.strokes.extra';
const penFontVersion = 1;

/// A stroke file as read: the font, or null with the reason in [problems].
final class DecodedPenFont {
  const DecodedPenFont(this.font, this.problems);

  final PenFont? font;
  final List<String> problems;
}

/// The extra glyphs by font id, and what could not be read.
final class DecodedExtraGlyphs {
  const DecodedExtraGlyphs(this.byFont, this.problems);

  final Map<String, Map<String, PenGlyph>> byFont;
  final List<String> problems;
}

Map<String, PenGlyph> _glyphs(
    Object? json, String where, List<String> problems) {
  final out = <String, PenGlyph>{};
  if (json is! Map) return out;
  json.forEach((key, value) {
    final glyph = _glyph(value);
    if (key is String && glyph != null) {
      out[key] = glyph;
    } else {
      problems.add('$where: glyph "$key" can\'t be read');
    }
  });
  return out;
}

PenGlyph? _glyph(Object? value) {
  if (value is! List || value.length < 2) return null;
  final advance = value[0], data = value[1];
  if (advance is! num || data is! String) return null;
  final strokes = <List<double>>[];
  if (data.isNotEmpty) {
    for (final part in data.split(';')) {
      final points = <double>[];
      for (final q in part.trim().split(RegExp(r'\s+'))) {
        final c = q.indexOf(',');
        if (c <= 0) return null;
        final x = double.tryParse(q.substring(0, c)),
            y = double.tryParse(q.substring(c + 1));
        if (x == null || y == null || !x.isFinite || !y.isFinite) return null;
        points
          ..add(x)
          ..add(y);
      }
      if (points.length >= 4) strokes.add(points);
    }
  }
  return PenGlyph(advance.toDouble(), strokes);
}

Map<String, Object?>? _object(String text) {
  try {
    final json = jsonDecode(text);
    return json is Map<String, Object?> ? json : null;
  } on FormatException {
    return null;
  }
}

/// Reads the extra glyphs' file.
DecodedExtraGlyphs decodeExtraGlyphs(String text) {
  final problems = <String>[];
  final json = _object(text);
  if (json == null ||
      json['format'] != penFontExtraFormat ||
      json['version'] != penFontVersion) {
    return DecodedExtraGlyphs(
        const {}, ['extra.json: not $penFontExtraFormat version 1']);
  }
  final fonts = json['fonts'];
  final byFont = <String, Map<String, PenGlyph>>{};
  if (fonts is Map) {
    fonts.forEach((id, glyphs) {
      if (id is String) {
        byFont[id] = _glyphs(glyphs, 'extra.json ($id)', problems);
      }
    });
  }
  return DecodedExtraGlyphs(byFont, problems);
}

/// Reads one stroke file, laying [extra] (this font's extra glyphs) over its gaps.
DecodedPenFont decodePenFont(String name, String text,
    {Map<String, PenGlyph> extra = const {}}) {
  final problems = <String>[];
  final json = _object(text);
  if (json == null ||
      json['format'] != penFontFormat ||
      json['version'] != penFontVersion) {
    return DecodedPenFont(null, ['$name: not $penFontFormat version 1']);
  }
  final id = json['id'];
  final glyphs = _glyphs(json['glyphs'], name, problems);
  if (id is! String || id.isEmpty || glyphs.isEmpty) {
    return DecodedPenFont(null, [...problems, '$name: no id or no glyphs']);
  }
  final scale = json['scale'], em = json['unitsPerEm'];
  return DecodedPenFont(
    PenFont(
      id: id,
      scale: scale is num && scale > 0 ? scale.toDouble() : 1,
      unitsPerEm: em is num && em > 0 ? em.toDouble() : 1000,
      glyphs: glyphs,
      extra: extra,
    ),
    problems,
  );
}
