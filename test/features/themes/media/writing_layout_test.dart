// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/data/bundled_pen_fonts.dart';
import 'package:kritzel_theater/features/themes/media/data/pen_font_codec.dart';
import 'package:kritzel_theater/features/themes/media/domain/seeded.dart';
import 'package:kritzel_theater/features/themes/media/domain/writing_layout.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../support/media.dart';

/// Plan media-painter, T2: the pen fonts with the project's extra glyphs, and text layout as
/// numbers (advances, lines, fit, pen lifts, the box measured from the strokes).
void main() {
  final fonts = testPenFonts.fonts;
  const ids = ['hsans', 'tech', 'osmo', 'relief'];

  WritingLayout lay(String text, String font,
          {double size = 32,
          double width = 300,
          double height = double.infinity,
          bool fit = true,
          double jitter = 0.6,
          WritingAlign align = WritingAlign.start}) =>
      layoutWriting(text,
          font: fonts[font]!,
          size: size,
          width: width,
          height: height,
          fit: fit,
          align: align,
          jitter: jitter,
          random: SeededRandom(3));

  test('the four pen fonts are read without a problem', () {
    expect(testPenFonts.problems, isEmpty);
    expect(fonts.ids, containsAll(ids));
    expect(fonts.orAny('no such font'), isNotNull);
    expect(PenFonts(const []).orAny('tech'), isNull);
  });

  test('every font writes the capital ẞ and „ “ with glyphs of their own', () {
    for (final id in ids) {
      final font = fonts[id]!;
      for (final ch in ['ẞ', '„', '“', 'Ä', 'Ö', 'Ü', 'ä', 'ö', 'ü', 'ß']) {
        expect(font.has(ch), isTrue, reason: '$id $ch');
        expect(font.glyph(ch)!.strokes, isNotEmpty, reason: '$id $ch');
      }
      // the capital is not the small letter, and stands on the baseline
      expect(font.glyph('ẞ')!.strokes, isNot(font.glyph('ß')!.strokes),
          reason: id);
      for (final stroke in font.glyph('ẞ')!.strokes) {
        for (var i = 1; i < stroke.length; i += 2) {
          expect(stroke[i], inInclusiveRange(-760, 20), reason: id);
        }
      }
    }
  });

  test(
      'without the extra glyphs the reader falls back to ß and straight quotes',
      () {
    final plain = penFontsOf({
      'tech.json': File('assets/themes/strokes/tech.json').readAsStringSync()
    }).fonts['tech']!;
    expect(plain.has('ẞ'), isFalse);
    expect(plain.glyph('ẞ')!.advance, plain.glyph('ß')!.advance);
    expect(plain.glyph('„')!.advance, plain.glyph('"')!.advance);
    expect(plain.glyph('…')!.advance, plain.glyph('.')!.advance);
    expect(plain.glyph('\u{1F600}')!.advance, plain.glyph('?')!.advance);
  });

  test('the reader skips what is broken and says so', () {
    expect(decodePenFont('x.json', 'not json').font, isNull);
    expect(decodePenFont('x.json', '{"format":"other","version":1}').problems,
        ['x.json: not kritzel-theater.themes.strokes version 1']);
    final read = decodePenFont(
        'x.json',
        '{"format":"kritzel-theater.themes.strokes","version":1,"id":"x",'
            '"scale":1.2,"future":true,'
            '"glyphs":{"a":[500,"0,0 100,-100"],"b":[500,"oops"],"c":"no"}}');
    expect(read.font!.scale, 1.2);
    expect(read.font!.has('a'), isTrue);
    expect(read.font!.has('b'), isFalse);
    expect(read.problems, [
      'x.json: glyph "b" can\'t be read',
      'x.json: glyph "c" can\'t be read',
    ]);
    expect(decodeExtraGlyphs('{}').problems, isNotEmpty);
    expect(decodeExtraGlyphs('{}').byFont, isEmpty);
  });

  test('a dot is a short dab of the pen', () {
    // Relief draws its dots as short upright strokes already; the others' dots are too small
    // to see and become dabs
    for (final id in ['hsans', 'tech', 'osmo']) {
      final strokes = fonts[id]!.glyph('ä')!.strokes;
      final dabs = strokes.where(
          (s) => s.length == 4 && (s[2] - s[0]) == 48 && (s[3] - s[1]) == 60);
      expect(dabs, hasLength(2), reason: id);
    }
    final relief = fonts['relief']!.glyph('ä')!.strokes;
    expect(relief.where((s) => s.length == 4 && (s[1] - s[3]).abs() > 80),
        hasLength(2));
  });

  test('capital umlauts stay inside the measured box', () {
    for (final id in ids) {
      for (final scale in [1.0, 2.0]) {
        const text = DrawableText('ÄÖÜ ẞ gyp Äpfel', penFont: 'x');
        final placed = placeWriting(text,
            font: fonts[id]!, width: 600, penWidth: 3.8, textScale: scale);
        final layout = layoutWriting(text.text,
            font: fonts[id]!,
            size: placed.size,
            width: 600,
            baseline: placed.baseline,
            random: SeededRandom(1));
        for (final stroke in layout.strokes) {
          for (var i = 1; i < stroke.points.length; i += 2) {
            expect(stroke.points[i], inInclusiveRange(0, placed.height),
                reason: '$id at scale $scale');
          }
        }
        expect(placed.size, 32 * scale);
      }
    }
  });

  test('a long text wraps onto two lines; a fitting one shrinks first', () {
    final one = lay('Geschichte erstellen', 'tech', width: 600);
    expect(one.lines, 1);
    expect(one.scale, 1);
    // a little too wide: it shrinks and stays on one line
    final shrunk = lay('Geschichte erstellen', 'tech', width: one.width + 4);
    expect(shrunk.lines, 1);
    expect(shrunk.scale, inExclusiveRange(0.62, 1));
    expect(shrunk.width, lessThanOrEqualTo(one.width + 4 - 18 + 0.01));
    // much too wide: below 62 % it wraps instead
    final wrapped = lay('Geschichte erstellen', 'tech', width: one.width * 0.6);
    expect(wrapped.lines, 2);
    // a line is the font's scale (1.42) and 0.2 of the size high: room for the dots of Ü
    expect(wrapped.height, closeTo(2 * 32 * 1.62 * wrapped.scale, 1e-6));
    // without the fit it wraps at once
    expect(
        lay('Geschichte erstellen', 'tech', width: one.width + 4, fit: false)
            .lines,
        2);
  });

  test('a text never leaves its width, in every font and alignment', () {
    for (final id in ids) {
      for (final align in WritingAlign.values) {
        for (final width in [120.0, 200.0, 340.0]) {
          final layout = lay('Die Kuh Ägidia öffnet übermütig das Maßband', id,
              width: width, align: align, jitter: 0);
          for (final stroke in layout.strokes) {
            for (var i = 0; i < stroke.points.length; i += 2) {
              expect(stroke.points[i], inInclusiveRange(-0.5, width + 0.5),
                  reason: '$id $align $width');
            }
          }
        }
      }
    }
  });

  test('a fitting text shrinks to its height', () {
    final free = lay('Los', 'hsans', size: 60, width: 400);
    final tight = lay('Los', 'hsans', size: 60, width: 400, height: 30);
    expect(tight.scale, lessThan(free.scale));
    expect(tight.height, lessThanOrEqualTo(30.001));
    const text = DrawableText('Los', penFont: 'hsans', size: 60);
    final placed = placeWriting(text,
        font: fonts['hsans']!, width: 400, height: 40, penWidth: 4);
    expect(placed.height, 40);
    expect(placed.size, lessThan(60));
  });

  test('the same seed lays the same strokes; the colours go by word or letter',
      () {
    final a = lay('Hallo du', 'tech'), b = lay('Hallo du', 'tech');
    expect(a.strokes.first.points, b.strokes.first.points);
    expect(a.strokes.map((s) => s.colourIndex).toSet(), {0, 1});
    final letters = layoutWriting('Hallo du',
        font: fonts['tech']!,
        size: 32,
        width: 300,
        colourBy: ColourBy.letter,
        random: SeededRandom(3));
    expect(letters.strokes.map((s) => s.colourIndex).toSet().length, 7);
    expect(a.gaps, hasLength(a.strokes.length - 1));
    expect(a.lineLength, greaterThan(a.width));
  });

  test('a heading of 20 and of 30 letters is planned within its limit', () {
    for (final id in ids) {
      for (final text in [
        'Geschichte erstellen', // 20
        'Die allerschönsten Geschichten' // 30
      ]) {
        final layout = lay(text, id, size: 44, width: 360);
        for (final (first, limit) in [(true, 5.0), (false, 2.5)]) {
          final pace =
              paceOf(DrawnThing.heading, iconPace: 140, firstVisit: first);
          final plan = fitWriting(layout.lineLength, layout.gaps, pace);
          expect(writingSeconds(layout.lineLength, layout.gaps, plan),
              lessThanOrEqualTo(limit),
              reason: '$id "$text" first: $first');
        }
      }
    }
  });

  test('white space is never drawn: line breaks, tabs and no-break spaces', () {
    for (final id in ids) {
      // a line break starts a new line, and no question mark stands for it
      final two = lay('Kritzel-\nTheater', id, jitter: 0);
      final joined = lay('Kritzel-Theater', id, jitter: 0);
      expect(two.lines, 2, reason: id);
      expect(two.strokes.length, joined.strokes.length, reason: id);
      // a tab parts words like a space
      expect(lay('a\tb', id, jitter: 0).strokes.length,
          lay('a b', id, jitter: 0).strokes.length,
          reason: id);
      // a no-break space is an empty advance and keeps its word in one piece
      final spaced = lay('z. B.', id, jitter: 0);
      final kept = lay('z.\u00A0B.', id, jitter: 0);
      expect(kept.strokes.length, spaced.strokes.length, reason: id);
      expect(kept.width, closeTo(spaced.width, 0.01), reason: id);
      expect(lay('ein z.\u00A0B.', id, width: 70, fit: false).lines, 2,
          reason: id);
      expect(lay('ein z. B.', id, width: 70, fit: false).lines, 3, reason: id);
    }
  });
}
