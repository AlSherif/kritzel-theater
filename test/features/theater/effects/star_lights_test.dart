// SPDX-License-Identifier: AGPL-3.0-or-later

// Where the night's stars of light find their places (owner, 2026-12-30): in the picture's
// sky, never on what is drawn there; a sky with little room keeps fewer stars.

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/star_sky.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/star_lights.dart';

const _picture = ui.Rect.fromLTWH(200, 0, 1200, 900);

StarLights _stars(StarSky sky, [List<ui.Rect> avoid = const []]) =>
    StarLights(sky: sky, picture: _picture, avoid: avoid);

void main() {
  final many = askedStarSky(number: 'many');
  final some = askedStarSky(number: 'some');

  test('a free sky holds every star, inside its region', () {
    for (final sky in [askedStarSky(number: 'few'), some, many]) {
      final stars = _stars(sky);
      expect(stars.stars, hasLength(sky.count));
      final region = starRegion(sky);
      for (final s in stars.stars) {
        expect(s.u, inInclusiveRange(region.left, region.right));
        expect(s.v, inInclusiveRange(region.top, region.bottom));
      }
    }
  });

  test('no star stands in a box drawn in the sky (a cloud, a sun)', () {
    // A cloud over the left third of the sky and a sun in the right corner.
    const cloud = ui.Rect.fromLTWH(260, 40, 380, 160);
    const sun = ui.Rect.fromLTWH(1180, 20, 200, 200);
    final stars = _stars(many, [cloud, sun]);
    expect(stars.stars, isNotEmpty);
    for (final s in stars.stars) {
      final at = stars.stageOf(s);
      expect(cloud.contains(at), isFalse, reason: '$at on the cloud');
      expect(sun.contains(at), isFalse, reason: '$at on the sun');
    }
    // With that much sky left every star still finds a place.
    expect(stars.stars, hasLength(many.count));
  });

  test('little sky left: fewer stars, none on the drawing', () {
    // All of the sky is drawn on but a strip at its left edge.
    const drawn = ui.Rect.fromLTWH(260, 0, 1140, 400);
    final stars = _stars(many, [drawn]);
    expect(stars.stars.length, lessThan(many.count));
    expect(stars.stars, isNotEmpty);
    for (final s in stars.stars) {
      expect(drawn.contains(stars.stageOf(s)), isFalse);
    }
    // No sky left at all: no stars rather than stars on the drawing.
    expect(_stars(many, [_picture]).stars, isEmpty);
  });

  test('placing again moves only the stars that have to move', () {
    final free = _stars(some);
    const cloud = ui.Rect.fromLTWH(200, 0, 400, 270);
    final clouded = _stars(some, [cloud]);
    expect(clouded.stars, hasLength(some.count));
    var kept = 0, moved = 0;
    for (final (i, s) in free.stars.indexed) {
      if (cloud.contains(free.stageOf(s))) {
        moved++;
        expect(cloud.contains(clouded.stageOf(clouded.stars[i])), isFalse);
      } else {
        kept++;
        expect(clouded.stars[i], s);
      }
    }
    expect(kept, greaterThan(0));
    expect(moved, greaterThan(0));
    // The same again on the same component.
    free.place([cloud]);
    expect(free.stars, clouded.stars);
  });
}
