// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' show Size;

import '../domain/drawable.dart';
import '../domain/pen_font.dart';
import '../domain/seeded.dart';
import '../domain/writing_layout.dart';

/// A written label fitted into a width: the text to draw (its size lowered where it had to
/// shrink), the box it needs (as wide as its longest line with the pad, never wider than the
/// width it was given) and the lines it takes.
final class WrittenFit {
  const WrittenFit(this.text, this.size, this.lines);

  final DrawableText text;
  final Size size;
  final int lines;
}

/// Fits a written label (design system section 5; plan theme-components, Decision 4): at its
/// full size it wraps at spaces onto up to [maxLines] lines; only when it needs more, or a
/// word is wider than a line, it shrinks, and it is never cut mid-word. The text grows with
/// [textScale] to what [width] allows. Without [fonts] (they still load) the box is a guess of
/// one line.
WrittenFit fitWritten(
  DrawableText text,
  DrawStyle style,
  PenFonts? fonts, {
  required double width,
  int maxLines = 2,
  double textScale = 1,
}) {
  final font = fonts?.orAny(text.penFont);
  final wrapping = DrawableText(text.text,
      penFont: text.penFont,
      size: text.size,
      align: text.align,
      fit: false,
      colourBy: text.colourBy);
  if (font == null || !width.isFinite || width <= 0) {
    return WrittenFit(
        wrapping,
        Size(width.isFinite ? math.max(0, width) : 0,
            text.size * textScale * 1.4),
        1);
  }
  var size = text.size;
  WritingLayout lay(double size) => layoutWriting(text.text,
      font: font,
      size: size * textScale,
      width: width,
      align: text.align,
      fit: false,
      random: SeededRandom(1));
  var layout = lay(size);
  // shrink in steps until the lines fit; a floor keeps a very long label readable
  for (var i = 0;
      i < 12 && layout.lines > maxLines && size > text.size * 0.4;
      i++) {
    size *= 0.92;
    layout = lay(size);
  }
  final fitted = DrawableText(text.text,
      penFont: text.penFont,
      size: size,
      align: text.align,
      fit: false,
      colourBy: text.colourBy);
  final placed = placeWriting(fitted,
      font: font,
      width: width,
      penWidth: style.penWidth * math.sqrt(textScale),
      textScale: textScale);
  final pad =
      text.align == WritingAlign.start ? 3 * writingPad : 2 * writingPad;
  return WrittenFit(
      fitted,
      Size(math.min(width, (layout.width + pad).ceilToDouble()),
          placed.height.ceilToDouble()),
      layout.lines);
}
