// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'drawable.dart';
import 'pen_font.dart';
import 'seeded.dart';

// Text layout as numbers (plan media-painter, T2; the look check's `layoutText` and
// `writtenBox`): a text in a pen font becomes hand strokes with advances, lines, a fit, and the
// pen's lifts and travel between the strokes. No `dart:ui`.

/// One stroke of a laid-out text: its points as a flat list of x, y pairs in points, and which
/// colour of the palette it takes.
final class LaidStroke {
  const LaidStroke(this.points, this.colourIndex);

  final List<double> points;
  final int colourIndex;

  double get length {
    var len = 0.0;
    for (var i = 2; i < points.length; i += 2) {
      final dx = points[i] - points[i - 2], dy = points[i + 1] - points[i - 1];
      len += math.sqrt(dx * dx + dy * dy);
    }
    return len;
  }
}

/// A text laid out as hand strokes.
final class WritingLayout {
  const WritingLayout(
      this.strokes, this.lines, this.height, this.width, this.scale);

  final List<LaidStroke> strokes;
  final int lines;

  /// The lines' height and the widest line's width, in points.
  final double height, width;

  /// How much the text was shrunk to fit (1: not at all).
  final double scale;

  /// The length of all strokes, in points.
  double get lineLength => strokes.fold(0, (sum, s) => sum + s.length);

  /// The pen's travel from each stroke's end to the next one's start, in points.
  List<double> get gaps => [
        for (var i = 1; i < strokes.length; i++)
          _distance(strokes[i - 1].points, strokes[i].points),
      ];

  static double _distance(List<double> a, List<double> b) {
    final dx = b[0] - a[a.length - 2], dy = b[1] - a[a.length - 1];
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// The space a written text keeps free at its sides, and the start of a text aligned to the
/// start, in points.
const writingPad = 6.0;

/// A written line's height as a share of the letters' size, for [font]: its capitals' height
/// (the font's scale) and room for the dots of Ä, Ö and Ü under the line above (1.12 for every
/// font, the look check's, let them run into that line).
double writingLineHeight(PenFont font) => font.scale + 0.2;

/// White space inside a word: the no-break spaces and whatever else Unicode calls a space.
bool _isSpace(int rune) =>
    rune == 0xA0 ||
    rune == 0x202F ||
    rune == 0x2007 ||
    rune == 0x2060 ||
    rune == 0x0B ||
    rune == 0x0C ||
    (rune >= 0x2000 && rune <= 0x200B) ||
    rune == 0x3000;

/// Lays [text] out in [font] at [size] points inside [width] (and [height], when it is finite
/// and the text fits itself): words wrap, a fitting text shrinks, every letter gets its own
/// tilt, size and offset from [random] ([jitter] 0: none). [baseline] is the first line's
/// baseline; without it the lines are centred in [height].
WritingLayout layoutWriting(
  String text, {
  required PenFont font,
  required double size,
  required double width,
  double height = double.infinity,
  WritingAlign align = WritingAlign.start,
  bool fit = true,
  double minFitScale = 0.62,
  ColourBy colourBy = ColourBy.word,
  double? baseline,
  double jitter = 0.6,
  double? lineHeight,
  required SeededRandom random,
}) {
  final sc = size / font.unitsPerEm * font.scale;
  final startX = align == WritingAlign.start ? writingPad : 0.0;
  final maxW = math.max(1.0, width - 2 * writingPad - startX);
  final lh = size * (lineHeight ?? writingLineHeight(font));
  // A line break in the text starts a new line; words part at spaces and tabs; a no-break
  // space keeps its word together and is an empty advance, like every other white space.
  final paragraphs = [
    for (final line in text.split(RegExp(r'\r?\n')))
      [
        for (final word in line.split(RegExp(r'[ \t]+')))
          if (word.isNotEmpty) word,
      ],
  ];
  final sp = (font.glyph('n')?.advance ?? 400) * sc * 0.62;
  double wordWidth(String word) {
    var x = 0.0;
    for (final ch in word.runes) {
      x += _isSpace(ch)
          ? sp
          : (font.glyph(String.fromCharCode(ch))?.advance ?? 400) * sc;
    }
    return x;
  }

  var one = 0.0;
  for (final words in paragraphs) {
    var w = 0.0;
    for (var i = 0; i < words.length; i++) {
      w += wordWidth(words[i]) + (i > 0 ? sp : 0);
    }
    if (w > one) one = w;
  }
  final noWrap = fit && one > 0 && maxW / one >= minFitScale;
  final lines = <(List<String>, double)>[];
  for (final words in paragraphs) {
    var cur = <String>[];
    var cw = 0.0;
    for (final word in words) {
      final l = wordWidth(word);
      if (!noWrap && cur.isNotEmpty && cw + sp + l > maxW) {
        lines.add((cur, cw));
        cur = [];
        cw = 0;
      }
      cw += (cur.isNotEmpty ? sp : 0) + l;
      cur.add(word);
    }
    // an empty line between two breaks keeps its height
    if (cur.isNotEmpty || paragraphs.length > 1) lines.add((cur, cw));
  }
  var widest = 0.0;
  for (final l in lines) {
    if (l.$2 > widest) widest = l.$2;
  }
  var k = widest > maxW ? maxW / widest : 1.0;
  if (fit && height.isFinite && lines.length * lh * k > height) {
    k = math.min(k, height / (lines.length * lh));
  }
  final strokes = <LaidStroke>[];
  final hh = height.isFinite ? height : lines.length * lh * k;
  final y0 = baseline ?? (hh - lines.length * lh * k) / 2 + size * 0.74 * k;
  var wordIndex = 0, letterIndex = 0;
  for (var ln = 0; ln < lines.length; ln++) {
    final line = lines[ln];
    var x = switch (align) {
      WritingAlign.start => startX,
      WritingAlign.end => width - writingPad - line.$2 * k,
      WritingAlign.centre => (width - line.$2 * k) / 2,
    };
    final y = y0 + ln * lh * k + random.gauss() * jitter * size * 0.02;
    for (final word in line.$1) {
      for (final r in word.runes) {
        if (_isSpace(r)) {
          x += sp * k;
          continue;
        }
        final g = font.glyph(String.fromCharCode(r));
        if (g == null) {
          x += 400 * sc * k;
          continue;
        }
        final rot = random.gauss() * jitter * 0.07,
            gs = sc * k * (1 + random.gauss() * jitter * 0.06),
            dy = random.gauss() * jitter * size * 0.035 * k;
        final cs = math.cos(rot), sn = math.sin(rot), ax = g.advance * 0.5;
        final colour = switch (colourBy) {
          ColourBy.all => 0,
          ColourBy.word => wordIndex,
          ColourBy.letter => letterIndex,
        };
        for (final s in g.strokes) {
          final pts = List<double>.filled(s.length, 0);
          for (var i = 0; i < s.length; i += 2) {
            final qx = s[i] - ax, qy = s[i + 1];
            pts[i] = x + (ax + qx * cs - qy * sn) * gs;
            pts[i + 1] = y + dy + (qx * sn + qy * cs) * gs;
          }
          strokes.add(LaidStroke(pts, colour));
        }
        x += g.advance * sc * k;
        letterIndex++;
      }
      x += sp * k;
      wordIndex++;
    }
  }
  return WritingLayout(
      strokes, lines.length, lines.length * lh * k, widest * k, k);
}

/// Where a written text sits in its place: the letters' size after fitting the height, the
/// first line's baseline and the box the strokes need.
final class WritingPlacement {
  const WritingPlacement(
      {required this.size, required this.baseline, required this.height});

  final double size, baseline, height;
}

/// Measures [text] from its strokes (design system section 5): capitals with dots (Ä Ö Ü) reach
/// far above the other letters, g and y below, and a fixed box would cut them or leave short
/// words sitting low. Returns the box a text [width] wide needs and its first baseline in it.
/// With a finite [height] a fitting text is shrunk until its box fits, and the baseline centres
/// the box in the height.
WritingPlacement placeWriting(
  DrawableText text, {
  required PenFont font,
  required double width,
  double height = double.infinity,
  required double penWidth,
  double textScale = 1,
}) {
  WritingPlacement measure(double size) {
    final lay = layoutWriting(text.text,
        font: font,
        size: size,
        width: width,
        align: text.align,
        fit: text.fit,
        minFitScale: text.minFitScale,
        random: SeededRandom(1));
    final base = size * 0.74 * lay.scale;
    var top = base - size * 0.5 * lay.scale, bottom = base;
    for (final st in lay.strokes) {
      for (var i = 1; i < st.points.length; i += 2) {
        final y = st.points[i];
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
    final pad = size * 0.12 * lay.scale + penWidth;
    return WritingPlacement(
        size: size, baseline: base - top + pad, height: bottom - top + 2 * pad);
  }

  var size = text.size * textScale;
  var placed = measure(size);
  if (height.isFinite) {
    for (var i = 0; i < 4 && text.fit && placed.height > height; i++) {
      size *= math.max(0.5, height / placed.height) * 0.98;
      placed = measure(size);
    }
    return WritingPlacement(
        size: size,
        baseline: placed.baseline + (height - placed.height) / 2,
        height: height);
  }
  return placed;
}
