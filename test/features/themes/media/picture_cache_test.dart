// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

import '../../../support/media.dart';

/// Plan media-painter, Decision 4: the cache never holds more than its budget, and the least
/// recently used picture goes first.
void main() {
  ui.Image image(int side) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
        ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()), ui.Paint());
    final picture = recorder.endRecording();
    final out = picture.toImageSync(side, side);
    picture.dispose();
    return out;
  }

  PictureKey key(int n) => PictureKey(
      DrawableText('text $n', penFont: 'tech'), testStyle('kids'), 100, 50, 2);

  test('filling it never passes the budget; the oldest go first', () {
    // room for four pictures of 100 × 100 pixels (40,000 bytes each)
    final cache = PictureCache(budgetBytes: 170000);
    for (var i = 0; i < 40; i++) {
      final picture = image(100);
      cache.put(key(i), picture);
      picture.dispose();
      expect(cache.bytes, lessThanOrEqualTo(cache.budgetBytes));
    }
    expect(cache.length, 4);
    expect(cache.bytes, 160000);
    expect([for (var i = 0; i < 40; i++) cache.contains(key(i))].sublist(34),
        [false, false, true, true, true, true]);
    cache.clear();
    expect(cache.bytes, 0);
    expect(cache.length, 0);
  });

  test('a picture that was used lately stays', () {
    final cache = PictureCache(budgetBytes: 130000);
    for (var i = 0; i < 3; i++) {
      final picture = image(100);
      cache.put(key(i), picture);
      picture.dispose();
    }
    cache.take(key(0))!.dispose();
    final picture = image(100);
    cache.put(key(3), picture);
    picture.dispose();
    expect(cache.contains(key(0)), isTrue);
    expect(cache.contains(key(1)), isFalse);
    expect(cache.take(key(1)), isNull);
    cache.clear();
  });

  test('a picture larger than the budget is not kept, a second put replaces',
      () {
    final cache = PictureCache(budgetBytes: 50000);
    final big = image(200), small = image(100), other = image(50);
    cache.put(key(1), big);
    expect(cache.length, 0);
    cache.put(key(2), small);
    cache.put(key(2), other);
    expect(cache.length, 1);
    expect(cache.bytes, 50 * 50 * 4);
    // the caller's pictures are its own: the cache kept copies
    final taken = cache.take(key(2))!;
    expect(taken.width, 50);
    taken.dispose();
    for (final i in [big, small, other]) {
      i.dispose();
    }
    expect(cache.take(key(2)), isNotNull);
    cache.clear();
  });

  test('the default budget is 48 MB; keys are values', () {
    expect(PictureCache().budgetBytes, 48 * 1024 * 1024);
    expect(key(1), key(1));
    expect(key(1).hashCode, key(1).hashCode);
    expect(key(1), isNot(key(2)));
    expect(
        PictureKey(const DrawablePaper(), testStyle('kids'), 100, 50, 3),
        isNot(
            PictureKey(const DrawablePaper(), testStyle('kids'), 100, 50, 2)));
    expect(
        PictureKey(const DrawablePaper(), testStyle('kids', seed: 8), 1, 1, 2),
        isNot(PictureKey(const DrawablePaper(), testStyle('kids'), 1, 1, 2)));
  });
}
