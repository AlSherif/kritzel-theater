// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show SkyClaim;
import 'package:kritzel_theater/features/theater/lighting/domain/one_sun.dart';
import 'package:kritzel_theater/features/theater/lighting/domain/sky_claims.dart';
import 'package:kritzel_theater/features/theater/lighting/domain/window_shaft.dart';

/// The pure rules of the drawn lights that stood in `StageLights` until the review of the
/// lighting code (S3).
void main() {
  group('which claim on the sky counts', () {
    test('the one made last, a repeated one as made anew, until it ends', () {
      final claims = SkyClaims();
      expect(claims.now(starsShow: true), isNull);
      claims
        ..add('a', SkyClaim.sunshine)
        ..add('b', SkyClaim.night);
      expect(claims.now(starsShow: true), SkyClaim.night);
      claims.add('a', SkyClaim.sunshine);
      expect(claims.now(starsShow: true), SkyClaim.sunshine);
      expect(claims.end('a'), isTrue);
      expect(claims.end('a'), isFalse);
      expect(claims.now(starsShow: true), SkyClaim.night);
      claims.clear();
      expect(claims.now(starsShow: true), isNull);
    });

    test('the stars\' claim only while the time shows stars', () {
      final claims = SkyClaims()
        ..add('sun', SkyClaim.sunshine)
        ..add('stars', SkyClaim.night, whileStars: true);
      expect(claims.now(starsShow: true), SkyClaim.night);
      expect(claims.now(starsShow: false), SkyClaim.sunshine);
    });
  });

  test('a sun drawn over another by more than half of the smaller is the same',
      () {
    SunArea at(double x, double size) =>
        (left: x, top: 0, right: x + size, bottom: size);
    expect(distinctSuns([at(0, 100), at(500, 100)]), [
      (index: 0, repeated: false),
      (index: 1, repeated: false),
    ]);
    // Half over it: two; a little more: one, the first counts. The third stands alone.
    expect(distinctSuns([at(0, 100), at(50, 100)]), hasLength(2));
    expect(distinctSuns([at(0, 100), at(49, 100), at(500, 20)]), [
      (index: 0, repeated: true),
      (index: 2, repeated: false),
    ]);
    // A small one inside a large one.
    expect(distinctSuns([at(0, 200), at(20, 30)]), hasLength(1));
    expect(distinctSuns(const []), isEmpty);
  });

  group('a window\'s shaft', () {
    test('lands on the floor beside its window, away from the nearer side', () {
      final left = windowShaftLanding(x: 200, width: 100);
      expect(left.x, 290);
      expect(windowShaftLanding(x: 1400, width: 100).x, 1310);
      expect(left.y, closeTo(738, 1e-9));
      // At least 0.22 of the stage's height wide, or 1.6 windows.
      expect(left.width, 198);
      expect(windowShaftLanding(x: 200, width: 200).width, 320);
    });

    test('is as wide as its window, a very wide one\'s as its patch', () {
      expect(windowShaftLanding(x: 200, width: 100).from, 100);
      expect(windowShaftLanding(x: 800, width: 900).from, maxWindowShaftWidth);
    });

    test('shows by its patch\'s strength, always softer than an asked one', () {
      expect(windowShaftGain(0), 0.6);
      expect(windowShaftGain(0.16), closeTo(0.696, 1e-9));
      expect(windowShaftGain(0.7), maxWindowShaftGain);
    });
  });

  test('a window\'s patch lies under it, on the floor', () {
    expect(windowPatchY(100), 675);
    expect(windowPatchY(700), 772);
    expect(windowPatchY(890), closeTo(828, 1e-9));
  });
}
