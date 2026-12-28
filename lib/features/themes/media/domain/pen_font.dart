// SPDX-License-Identifier: AGPL-3.0-or-later

/// One glyph of a pen font: its advance and its strokes, each a flat list of x, y pairs in the
/// font's units (y grows downwards, the baseline is 0).
final class PenGlyph {
  const PenGlyph(this.advance, this.strokes);

  final double advance;
  final List<List<double>> strokes;
}

/// A pen font: single-line letters as stroke data (design system section 5), read from
/// `assets/themes/strokes/<id>.json`, with the project's own extra glyphs laid over the gaps
/// (plan media-painter, Decision 7).
final class PenFont {
  PenFont({
    required this.id,
    required this.scale,
    required Map<String, PenGlyph> glyphs,
    Map<String, PenGlyph> extra = const {},
    this.unitsPerEm = 1000,
  })  : _glyphs = glyphs,
        _extra = extra;

  final String id;

  /// How much larger than its em the font is drawn, so the four fonts look the same size.
  final double scale;
  final double unitsPerEm;
  final Map<String, PenGlyph> _glyphs;
  final Map<String, PenGlyph> _extra;
  final Map<String, PenGlyph?> _dabbed = {};

  /// What is written for a character the font lacks, until it has it (Decision 7).
  static const substitutes = {
    '’': "'",
    '‘': "'",
    '‚': ',',
    '„': '"',
    '“': '"',
    '”': '"',
    '…': '.',
    '–': '-',
    '—': '-',
    'ẞ': 'ß',
  };

  /// Whether the font (or the extra glyphs) has [character] itself.
  bool has(String character) =>
      _glyphs.containsKey(character) || _extra.containsKey(character);

  /// The glyph for [character]: the font's own, else the project's extra glyph, else its
  /// substitute, else the question mark; null only when the font has none of them.
  PenGlyph? glyph(String character) => _dabbed.putIfAbsent(character, () {
        final raw = _glyphs[character] ??
            _extra[character] ??
            _glyphs[substitutes[character]] ??
            _glyphs['?'];
        return raw == null ? null : _withDabs(raw);
      });

  /// A dot (on i, ä, ö, ü, a full stop) is a stroke too short to see or a tiny circle in the
  /// fonts; the hand makes a short dab instead (design system section 5).
  static PenGlyph _withDabs(PenGlyph glyph) {
    final strokes = <List<double>>[];
    for (final s in glyph.strokes) {
      if (s.length < 4) continue;
      var x0 = s[0], x1 = x0, y0 = s[1], y1 = y0;
      for (var i = 0; i < s.length; i += 2) {
        if (s[i] < x0) x0 = s[i];
        if (s[i] > x1) x1 = s[i];
        if (s[i + 1] < y0) y0 = s[i + 1];
        if (s[i + 1] > y1) y1 = s[i + 1];
      }
      if (x1 - x0 < 80 && y1 - y0 < 80) {
        final cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
        strokes.add([cx - 24, cy - 30, cx + 24, cy + 30]);
      } else {
        strokes.add(s);
      }
    }
    return PenGlyph(glyph.advance, strokes);
  }
}

/// The pen fonts by id.
final class PenFonts {
  PenFonts(Iterable<PenFont> fonts) : _fonts = {for (final f in fonts) f.id: f};

  final Map<String, PenFont> _fonts;

  Iterable<String> get ids => _fonts.keys;

  PenFont? operator [](String id) => _fonts[id];

  /// The font [id], or any font when it is missing (so a text is always written), or null when
  /// there is none at all.
  PenFont? orAny(String id) => _fonts[id] ?? _fonts.values.firstOrNull;
}
