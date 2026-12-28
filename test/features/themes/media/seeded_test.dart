// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/media/domain/seeded.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../support/media.dart';

/// Plan media-painter, T1: the same seed gives the same numbers, and the paper's tooth is sized
/// in screen points, the same at pixel ratios 2 and 3.
void main() {
  test('a seed gives one sequence, the look check\'s', () {
    final a = SeededRandom(42), b = SeededRandom(42);
    final first = [for (var i = 0; i < 5; i++) a.next()];
    expect([for (var i = 0; i < 5; i++) b.next()], first);
    // xorshift32 from 42: pinned, so the pictures never change by accident
    expect(first.map((v) => (v * 4294967296).round()), [
      11355432,
      2836018348,
      476557059,
      3648046016,
      3759983556,
    ]);
    expect(SeededRandom(43).next(), isNot(first.first));
    // a zero seed would stay zero for ever
    expect(SeededRandom(0).next(), SeededRandom(7).next());
    final r = SeededRandom(9);
    for (var i = 0; i < 200; i++) {
      expect(r.range(2, 5), inInclusiveRange(2, 5));
      expect(r.below(7), inInclusiveRange(0, 6));
      expect(r.gauss(), inInclusiveRange(-1, 1));
    }
  });

  test('the text hash is FNV-1a', () {
    expect(hashText(''), 2166136261);
    expect(hashText('a'), 0xE40C292C);
    expect(hashText('kids/play'), hashText('kids/play'));
    expect(hashText('kids/play'), isNot(hashText('kids/plaz')));
    expect(mixSeed(1, 2), isNot(mixSeed(1, 3)));
  });

  test('the noise is smooth, seeded and stays in 0 to 1', () {
    for (var i = 0; i < 300; i++) {
      final x = i * 0.37, y = i * 0.11;
      final v = valueNoise(x, y, 5), f = fbm(x, y, 5);
      expect(v, inInclusiveRange(0, 1));
      expect(f, inInclusiveRange(0, 1));
      expect(valueNoise(x, y, 5), v);
      expect((valueNoise(x + 0.001, y, 5) - v).abs(), lessThan(0.01));
    }
    expect(valueNoise(3.3, 4.4, 5), isNot(valueNoise(3.3, 4.4, 6)));
  });

  test('a tooth tile is seeded and tiles without a seam', () {
    final fine = toothAlpha('fine');
    expect(fine.length, toothTileTexels * toothTileTexels);
    expect(toothAlpha('fine'), fine);
    expect(toothAlpha('blotch'), isNot(fine));
    expect(toothAlpha('no such grain'), fine);
    // the blotch tile is smooth: its last column meets its first like any neighbours
    final blotch = toothAlpha('blotch');
    const n = toothTileTexels;
    var seam = 0, inner = 0;
    for (var j = 0; j < n; j++) {
      seam += (blotch[j * n] - blotch[j * n + n - 1]).abs();
      inner += (blotch[j * n + 100] - blotch[j * n + 99]).abs();
    }
    expect(seam, lessThan(inner * 3 + n * 12));
  });

  test('a tile covers the same screen points at every pixel ratio', () {
    // half a point a texel where the dry media bite: 160 points a tile, at ratio 2 and at 3
    expect(PaperTooth.pointsPerTile(0.5), 160);
    expect(PaperTooth.pointsPerTile(0.9), closeTo(288, 1e-9));
  });

  testWidgets('the grain painted at pixel ratios 2 and 3 is the same in points',
      (tester) async {
    final media = await loadTestMedia(tester);
    const points = 96;
    Future<List<double>> cells(int ratio) async {
      final bytes = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder)..scale(ratio.toDouble());
        canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 96, 96),
            ui.Paint()..shader = media.tooth.shader('blotch', 0.5, 13, 29, 20));
        final picture = recorder.endRecording();
        final image = await picture.toImage(points * ratio, points * ratio);
        final data = await image.toByteData();
        image.dispose();
        picture.dispose();
        return data!;
      });
      return _alphaCells(bytes!, points * ratio, ratio * 8);
    }

    final at2 = await cells(2), at3 = await cells(3);
    expect(at2.length, at3.length);
    var difference = 0.0, spread = 0.0;
    final mean = at2.reduce((a, b) => a + b) / at2.length;
    for (var i = 0; i < at2.length; i++) {
      difference += (at2[i] - at3[i]).abs();
      spread += (at2[i] - mean).abs();
    }
    // the same pattern in the same place: far closer to each other than the pattern varies
    expect(spread / at2.length, greaterThan(8));
    expect(difference / at2.length, lessThan(spread / at2.length * 0.15));
  });
}

/// The mean alpha of each cell of [cell] × [cell] pixels of a square RGBA image [side] wide.
List<double> _alphaCells(ByteData rgba, int side, int cell) {
  final out = <double>[];
  for (var cy = 0; cy + cell <= side; cy += cell) {
    for (var cx = 0; cx + cell <= side; cx += cell) {
      var sum = 0;
      for (var y = cy; y < cy + cell; y++) {
        for (var x = cx; x < cx + cell; x++) {
          sum += rgba.getUint8((y * side + x) * 4 + 3);
        }
      }
      out.add(sum / (cell * cell));
    }
  }
  return out;
}
