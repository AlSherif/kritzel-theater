// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';

/// The look check's cases (`tool/look_check/test/look_test.dart` on the local branch
/// `spike/look-check`): a heading takes at most 5 s on a first visit and 2.5 s later, pen lifts
/// and travel included; icons and logos keep their limits; "alternating at random" draws once
/// per visit.
void main() {
  const kids = builtInKidsPreset;

  group('paceFor', () {
    test('writing at 220 px/s, twice as fast later, with the heading limits',
        () {
      expect(paceFor(kids, DrawnThing.heading, firstVisit: true),
          const Pace(220, 5));
      expect(paceFor(kids, DrawnThing.heading, firstVisit: false),
          const Pace(440, 2.5));
    });

    test("icons and logos at the preset's pace, with their limits", () {
      expect(
          paceFor(kids, DrawnThing.icon, firstVisit: true), const Pace(140, 3));
      expect(paceFor(kids, DrawnThing.icon, firstVisit: false),
          const Pace(280, 1.5));
      expect(
          paceFor(kids, DrawnThing.logo, firstVisit: true), const Pace(140, 5));
      expect(paceFor(kids, DrawnThing.logo, firstVisit: false),
          const Pace(280, 2));
    });
  });

  group('fitWriting', () {
    // A long title: 60 strokes, 9,000 px of line, the pen travelling 40 px between strokes.
    final long = (length: 9000.0, gaps: List.filled(59, 40.0));
    // A short heading: 8 strokes, 600 px of line.
    final short = (length: 600.0, gaps: List.filled(7, 30.0));

    for (final first in [true, false]) {
      final limit = first ? 5.0 : 2.5;
      test('a long title keeps its ${limit}s limit, pen lifts included', () {
        final pace = paceFor(kids, DrawnThing.heading, firstVisit: first);
        final plan = fitWriting(long.length, long.gaps, pace);
        final seconds = writingSeconds(long.length, long.gaps, plan);
        expect(seconds, lessThanOrEqualTo(limit));
        expect(seconds, greaterThan(limit * 0.8),
            reason: 'it is not rushed more than needed');
        expect(plan.pixelsPerSecond, greaterThan(pace.pixelsPerSecond));
        // the lifts' pauses (without their travel) take at most 40 % of the limit
        expect(long.gaps.length * 0.07 * plan.liftScale,
            lessThanOrEqualTo(limit * 0.92 * 0.4 + 1e-9));
      });
    }

    test('a short heading writes at the plain pace', () {
      final pace = paceFor(kids, DrawnThing.heading, firstVisit: true);
      final plan = fitWriting(short.length, short.gaps, pace);
      expect(plan.pixelsPerSecond, 220);
      expect(plan.liftScale, 1);
      expect(writingSeconds(short.length, short.gaps, plan),
          closeTo(600 / 220 + 7 * (0.07 + 30 / 528), 1e-9));
    });

    test('one lift pauses at most 520 ms', () {
      const plan = WritingPlan(10, 1);
      expect(writingSeconds(0, [10000], plan), 0.52);
    });
  });

  group('graphite', () {
    test('line, shaded and by content', () {
      final visit = ScreenVisits(random: math.Random(1)).enter('home');
      expect(
          graphiteVariantFor(GraphiteUse.line,
              picturesScreen: true, visit: visit),
          GraphiteVariant.line);
      expect(
          graphiteVariantFor(GraphiteUse.shaded,
              picturesScreen: false, visit: visit),
          GraphiteVariant.shaded);
      expect(
          graphiteVariantFor(GraphiteUse.byContent,
              picturesScreen: true, visit: visit),
          GraphiteVariant.shaded);
      expect(
          graphiteVariantFor(GraphiteUse.byContent,
              picturesScreen: false, visit: visit),
          GraphiteVariant.line);
    });

    test('at random: one draw per visit, the same for everything on the screen',
        () {
      final seeded = math.Random(7);
      final expected = [for (var i = 0; i < 6; i++) seeded.nextBool()];
      final visits = ScreenVisits(random: math.Random(7));
      final got = <GraphiteVariant>[];
      for (var i = 0; i < 6; i++) {
        final visit = visits.enter(i.isEven ? 'home' : 'library');
        final a = graphiteVariantFor(GraphiteUse.random,
            picturesScreen: true, visit: visit);
        final b = graphiteVariantFor(GraphiteUse.random,
            picturesScreen: false, visit: visit);
        expect(a, b, reason: 'a heading and an icon on one visit agree');
        got.add(a);
      }
      expect(got, [
        for (final s in expected)
          s ? GraphiteVariant.shaded : GraphiteVariant.line
      ]);
      expect(got.toSet(), hasLength(2),
          reason: 'both variants turn up over a few visits');
    });
  });

  test('a screen is on its first visit once per app run', () {
    final visits = ScreenVisits(random: math.Random(1));
    expect(visits.enter('home').first, isTrue);
    expect(visits.enter('library').first, isTrue);
    expect(visits.enter('home').first, isFalse);
    expect(ScreenVisits().enter('home').first, isTrue,
        reason: 'a new run remembers nothing');
  });
}
