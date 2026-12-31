// SPDX-License-Identifier: AGPL-3.0-or-later

// The night's stars of light (owner, 2026-12-30): what `light:star` asks for by its three
// settings and the step's strength, and the few faint stars a night gets by itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rig.dart';
import 'package:kritzel_theater/features/theater/effects/domain/star_sky.dart';

const _night = TimeLook(isNight: true, order: 0.86);
const _dusk = TimeLook(
    order: 0.74, stars: 0.8, key: KeyLight(colour: 0xFFFFFFFF, arc: 190));
const _noon = TimeLook(
    order: 0.25, key: KeyLight(colour: 0xFFFFFFFF, strength: 0.16, arc: 90));
const _darkRoom = TimeLook(isNight: true, hasSky: false, stars: 0);

void main() {
  group('asked-for stars', () {
    test('the number: few, some, many are about 12, 30 and 80', () {
      expect(askedStarSky(number: 'few').count, 12);
      expect(askedStarSky(number: 'some').count, 30);
      expect(askedStarSky(number: 'many').count, 80);
    });

    test('without a number the strength picks it; the default is some', () {
      expect(askedStarSky().count, 30);
      expect(askedStarSky(strength: 0.3).count, 12);
      expect(askedStarSky(strength: 0.9).count, 80);
      // A named number wins over the strength.
      expect(askedStarSky(number: 'few', strength: 0.9).count, 12);
      expect(askedStarSky(number: 'plenty', strength: 0.9).count, 80);
    });

    test('the glow and the light on the scene are settings of their own', () {
      final sky = askedStarSky();
      expect(sky.shine, StarShine.twinkling);
      expect(sky.lightsScene, isFalse);
      expect(sky.starlight, 0);
      expect(askedStarSky(shine: 'faint').shine, StarShine.faint);
      expect(askedStarSky(shine: 'shining').shine, StarShine.shining);
      expect(askedStarSky(shine: 'shining').lightsScene, isFalse);
      final lit = askedStarSky(number: 'few', shine: 'faint', starlight: 'yes');
      expect(lit.lightsScene, isTrue);
      expect(lit.count, 12);
      expect(lit.shine, StarShine.faint);
      expect(askedStarSky(starlight: 'no').lightsScene, isFalse);
    });

    test('the strength scales the brightness; the starlight stays faint', () {
      expect(askedStarSky().level, closeTo(1, 1e-9));
      expect(askedStarSky(strength: 0.3).level, lessThan(1));
      expect(askedStarSky(strength: 1).level, greaterThan(1));
      final most = askedStarSky(
          number: 'many', shine: 'shining', starlight: 'yes', strength: 1);
      expect(most.starlight, inInclusiveRange(0.2, 0.3));
      final least = askedStarSky(
          number: 'few', shine: 'faint', starlight: 'yes', strength: 0.3);
      expect(least.starlight, inExclusiveRange(0, most.starlight));
    });

    test('a sky full of stars reaches further down', () {
      expect(askedStarSky(number: 'some').skyShare, 0.3);
      expect(askedStarSky(number: 'many').skyShare, 0.35);
    });

    test('the scene\'s stars variants pick the same skies', () {
      expect(variantStarSky('stars.soft'),
          const StarSky(count: 12, shine: StarShine.faint));
      expect(variantStarSky('stars.twinkling'),
          const StarSky(count: 30, shine: StarShine.twinkling));
      expect(variantStarSky('stars.many'),
          const StarSky(count: 80, shine: StarShine.twinkling));
      expect(variantStarSky('stars.dull'), isNull);
      expect(variantStarSky(null), isNull);
    });
  });

  group('the night\'s own stars', () {
    StarSky? own(TimeLook time,
            {double weather = 1,
            bool drawnStars = false,
            bool indoors = false,
            bool lightsOff = false,
            bool asDrawn = false}) =>
        defaultStarSky(
            time: time,
            weather: weather,
            drawnStars: drawnStars,
            indoors: indoors,
            lightsOff: lightsOff,
            asDrawn: asDrawn);

    test('a night without drawn stars gets a few faint ones, giving no light',
        () {
      final sky = own(_night)!;
      expect(sky.count, 12);
      expect(sky.shine, StarShine.faint);
      expect(sky.lightsScene, isFalse);
      expect(sky.starlight, 0);
    });

    test('none when the picture shows drawn stars', () {
      expect(own(_night, drawnStars: true), isNull);
    });

    test('none by day, at the neutral time or in a dark room', () {
      expect(own(_noon), isNull);
      expect(own(TimeLook.neutral), isNull);
      expect(own(_darkRoom), isNull);
      expect(darkSky(_night), isTrue);
      expect(darkSky(_dusk), isTrue);
      expect(darkSky(_noon), isFalse);
    });

    test('dusk has them, a little dimmer', () {
      final sky = own(_dusk)!;
      expect(sky.count, 12);
      expect(sky.level, closeTo(0.8, 1e-9));
    });

    test('the weather scales their number: clear more, clouds few, rain none',
        () {
      expect(own(_night, weather: 1.6)!.count, 19);
      expect(own(_night, weather: 0.3)!.count, 4);
      expect(own(_night, weather: 0.2)!.count, 2);
      expect(own(_night, weather: 0), isNull);
    });

    test('none in a room, with the light sources off or the sky as drawn', () {
      expect(own(_night, indoors: true), isNull);
      expect(own(_night, lightsOff: true), isNull);
      expect(own(_night, asDrawn: true), isNull);
    });
  });

  group('where the stars may stand', () {
    test(
        'the allowed sky is the picture\'s upper part, over its whole width, '
        'until a picture\'s own sky zone is known', () {
      expect(starRegion(askedStarSky(number: 'some')),
          (left: 0.0, top: 0.0, right: 1.0, bottom: 0.3));
      expect(starRegion(askedStarSky(number: 'many')),
          (left: 0.0, top: 0.0, right: 1.0, bottom: 0.35));
      const zone = (left: 0.1, top: 0.0, right: 0.9, bottom: 0.55);
      expect(starRegion(askedStarSky(number: 'many'), zone: zone), zone);
    });

    test('they keep a margin off what is drawn in the sky, by its size', () {
      expect(starClearance(40, 30), 24, reason: 'at least a bright halo');
      expect(starClearance(300, 200), closeTo(45, 1e-9));
      expect(starClearance(1200, 300), 64, reason: 'at most');
    });
  });
}
