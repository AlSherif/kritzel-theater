// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/domain/icon_path_format.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../../tool/themes_gallery/sample_icons.dart';

/// Plan media-painter, T3: the icon path format (flags `f s w x m`, a 48 box) is read into a
/// [DrawablePath]; what can't be read is skipped and reported (ADR-0026).
void main() {
  test('flags become typed parts', () {
    final read = readIconPath(
        'f1 M14 9 L38 24 L14 39 Z;s0x1w2 M20.5 29 C22.5 32 26 32 28 30;f2s0m1w4 M1 1 L2 2');
    expect(read.problems, isEmpty);
    expect(read.drawable.boxWidth, 48);
    expect(read.drawable.parts, const [
      PathPart('M14 9 L38 24 L14 39 Z', fill: 1),
      PathPart('M20.5 29 C22.5 32 26 32 28 30',
          line: 0, weight: 1.5, keepLine: true),
      PathPart('M1 1 L2 2',
          fill: 2, line: 0, weight: 2.6, lineInFillMedium: true),
    ]);
    expect(readIconPath('s3 M1 1 L2 2', logo: true).drawable.logo, isTrue);
  });

  test('the shorthands become plain path commands', () {
    for (final d in [
      '@c 24 25 7.5',
      '@e 24 24 10 6',
      '@r 7 10 34 28 3',
      '@r 7 10 34 28 0',
      '@g 24 24 9 14 8'
    ]) {
      final plain = expandPathShorthands(d);
      expect(plain, startsWith('M'), reason: d);
      expect(plain, endsWith('Z'), reason: d);
      expect(plain, isNot(contains('@')), reason: d);
    }
    expect(expandPathShorthands('@r 0 0 10 10 0'),
        'M0.0 0.0 L10.0 0.0 L10.0 10.0 L0.0 10.0 Z');
    expect(readIconPath('f2 @c 24 25 7.5;f0 @c 24 25 3.2').drawable.parts,
        hasLength(2));
  });

  test('a broken part is skipped and reported, the rest is read', () {
    final read = readIconPath(
        'f1 M1 1 L2 2;nonsense;q7 M1 1 L2 2;f1 M1 1 <script>;f1q2 M3 3 L4 4;;f9 L1 1');
    expect(read.drawable.parts, const [
      PathPart('M1 1 L2 2', fill: 1),
      PathPart('M3 3 L4 4', fill: 1),
    ]);
    expect(read.problems, [
      'part without flags: "nonsense"',
      'unknown flag "q7" in "q7"',
      'part "q7" has neither a fill nor a line',
      'unreadable path in part "f1"',
      'unknown flag "q2" in "f1q2"',
      'unreadable path in part "f9"',
    ]);
    expect(readIconPath('').drawable.parts, isEmpty);
  });

  test('every sample icon of the gallery reads without a problem', () {
    expect(sampleIcons.keys, ['little', 'kids', 'teens', 'grown']);
    sampleIcons.forEach((form, icons) {
      expect(icons.keys, [...sampleIconNames, 'logo'], reason: form);
      icons.forEach((name, data) {
        final read = readIconPath(data);
        expect(read.problems, isEmpty, reason: '$form/$name');
        expect(read.drawable.parts, isNotEmpty, reason: '$form/$name');
        final colours = sampleIconPalettes[form]!.length;
        for (final part in read.drawable.parts) {
          expect(part.fill, lessThan(8), reason: '$form/$name');
          expect(part.line, lessThan(8), reason: '$form/$name');
        }
        expect(colours, greaterThan(2));
      });
    });
  });

  test('drawables and styles are values', () {
    final a = readIconPath('f1 M1 1 L2 2').drawable,
        b = readIconPath('f1 M1 1 L2 2').drawable;
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(readIconPath('f2 M1 1 L2 2').drawable));
    const t = DrawableText('Hallo', penFont: 'tech');
    expect(t, const DrawableText('Hallo', penFont: 'tech'));
    expect(t, isNot(const DrawableText('Hallo', penFont: 'tech', size: 33)));
    expect(const DrawablePaper(tornSides: {PaperSide.end, PaperSide.start}),
        const DrawablePaper());
    expect(
        const DrawablePaper(cut: PaperCut.tab), isNot(const DrawablePaper()));
  });

  test('a shorthand with a broken number is reported, never thrown', () {
    for (final bad in [
      's0 @c 1.2.3 4 5',
      's0 @c . 4 5',
      's0 @c 4 5 1.2.3',
      's0 @r 1 2 3 4 5.',
      's0 @e 1 2 3',
      's0 @g 24 24 17 12 999999999',
      's0 @g 24 24 17 12 2',
    ]) {
      final reading = readIconPath(bad);
      expect(reading.drawable.parts, isEmpty, reason: bad);
      expect(reading.problems, hasLength(1), reason: bad);
    }
    expect(readIconPath('s0 @g 24 24 17 12 8').problems, isEmpty);
  });
}
