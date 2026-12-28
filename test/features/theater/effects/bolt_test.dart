// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/domain/bolt.dart';
import 'package:kritzel_theater/features/theater/effects/domain/light_rules.dart';

/// Forked lightning (plan weather-renderers, T1): the bolt builder and the stroke schedule,
/// pure.
void main() {
  const picture = (left: 100.0, top: 0.0, width: 1400.0, height: 900.0);
  bool inside(BoltPoint p) =>
      p.x >= picture.left &&
      p.x <= picture.left + picture.width &&
      p.y >= picture.top &&
      p.y <= picture.top + picture.height;

  group('buildBolt', () {
    test('65 points on the channel, from the sky to the ground band', () {
      for (var seed = 0; seed < 40; seed++) {
        final bolt = buildBolt(seed, (x: 700, y: -10), (x: 820, y: 640),
            picture: picture, forks: 6);
        expect(bolt.channel, hasLength(65));
        expect(bolt.channel.first.y, picture.top, reason: 'held inside');
        expect(bolt.channel.last.y, inInclusiveRange(0.62 * 900, 0.8 * 900),
            reason: 'ends on the ground band');
        expect(bolt.channel.every(inside), isTrue, reason: 'seed $seed');
        for (final fork in bolt.forks) {
          expect(fork, hasLength(17));
          expect(fork.every(inside), isTrue);
        }
      }
    });

    test('forks stay within the level\'s cap and are 12 to 30 % long', () {
      var some = 0;
      for (final cap in [6, 4, 2, 0]) {
        for (var seed = 0; seed < 30; seed++) {
          final bolt = buildBolt(seed, (x: 600, y: 0), (x: 700, y: 650),
              picture: picture, forks: cap);
          expect(bolt.forks.length, lessThanOrEqualTo(cap));
          some += bolt.forks.length;
          for (final fork in bolt.forks) {
            final drop = fork.last.y - fork.first.y;
            // Held inside the picture, a fork near the bottom may be shorter.
            expect(drop, lessThanOrEqualTo(0.30 * 900 + 1e-6));
          }
        }
      }
      expect(some, greaterThan(50), reason: 'forks do grow');
    });

    test('a seed builds the same bolt', () {
      final a = buildBolt(7, (x: 600, y: 0), (x: 700, y: 650),
          picture: picture, forks: 4);
      final b = buildBolt(7, (x: 600, y: 0), (x: 700, y: 650),
          picture: picture, forks: 4);
      expect(a.channel, b.channel);
      expect(a.forks.length, b.forks.length);
    });
  });

  group('the stroke schedule', () {
    test(
        'at most three strokes, the later ones dimmer, forks on the first only',
        () {
      for (final strength in LightStrength.values) {
        for (final extra in [0.0, 0.5, 0.9]) {
          final strokes = strokesOf(strength, flashes: 2, extra: extra);
          expect(strokes.length, inInclusiveRange(2, ThunderRules.maxStrokes));
          for (var i = 1; i < strokes.length; i++) {
            expect(strokes[i].brightness, lessThan(strokes[i - 1].brightness));
            expect(strokes[i].forks, isFalse);
            expect(strokes[i].at, greaterThan(strokes[i - 1].at));
          }
          expect(strokes.first.forks, isTrue);
        }
      }
      expect(strokesOf(LightStrength.normal, flashes: 1), hasLength(1));
    });

    test('never more than three flashes in any second: bolts 2.5 s apart', () {
      final strokes = strokesOf(LightStrength.strong, extra: 0);
      // Two bolts as close as the rule lets them strike.
      final two = [
        ...strokes,
        for (final s in strokes)
          (
            at: s.at + ThunderRules.boltGapSeconds,
            brightness: s.brightness,
            forks: s.forks,
            seconds: s.seconds
          ),
      ];
      expect(flashesPerSecond(two), lessThanOrEqualTo(3));
      expect(ThunderRules.mayStrike(null, 0), isTrue);
      expect(ThunderRules.mayStrike(1, 3.4), isFalse);
      expect(ThunderRules.mayStrike(1, 3.5), isTrue);
    });

    test(
        'the stage flash decays over 110 ms; one soft flash with reduced motion',
        () {
      final strokes = strokesOf(LightStrength.normal, extra: 1);
      expect(boltFlashAt(strokes, 0), closeTo(strokes.first.brightness, 1e-9));
      expect(boltFlashAt(strokes, 0.11),
          closeTo(strokes.first.brightness * 0.3679, 0.01));
      expect(boltFlashAt(strokes, 1.2), lessThan(0.01));
      final calm = strokesOf(LightStrength.strong, reduceMotion: true);
      expect(calm, hasLength(1));
      expect(calm.single.forks, isFalse);
      expect(calm.single.brightness, lessThanOrEqualTo(0.5));
      expect(boltFlashAt(calm, 0, reduceMotion: true), 0, reason: 'it rises');
      expect(
          boltFlashAt(calm, 0.25, reduceMotion: true), lessThanOrEqualTo(0.5));
    });

    test(
        'boltAt lights the channel while a stroke lasts, the forks with the first',
        () {
      final strokes = strokesOf(LightStrength.normal, extra: 0);
      expect(
          boltAt(strokes, 0.01), (channel: strokes[0].brightness, forks: true));
      expect(boltAt(strokes, 0.12).channel, 0, reason: 'between strokes');
      expect(boltAt(strokes, 0.16),
          (channel: strokes[1].brightness, forks: false));
    });
  });
}
