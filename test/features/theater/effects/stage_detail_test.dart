// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart'
    show
        FigureLightDetail,
        detailWindowFrames,
        goodShow,
        goodShowsAfter,
        nextDetail,
        p90,
        startDetail;

/// The stage's detail levels (plan lit-figures-and-shadows, T1; ADR-0037): the budget table and
/// the meter's rule, pure.

List<double> window(double ms, {int frames = detailWindowFrames}) =>
    List.filled(frames, ms);

void main() {
  test('the budget table: what each level allows', () {
    final full = DetailBudget.of(StageDetail.full);
    final lean = DetailBudget.of(StageDetail.lean);
    final minimal = DetailBudget.of(StageDetail.minimal);
    expect([full.level, lean.level, minimal.level], StageDetail.values);
    expect([full.shadowBakeScale, lean.shadowBakeScale], [1, 0.5]);
    expect(minimal.shadowBakeScale, 0, reason: 'ovals only');
    expect(full.silhouetteShadows, greaterThan(1000));
    expect(lean.silhouetteShadows, 4);
    expect(minimal.silhouetteShadows, 0);
    expect([
      full.figureLight,
      lean.figureLight,
      minimal.figureLight
    ], [
      FigureLightDetail.edgeAndHalves,
      FigureLightDetail.edgeOnly,
      FigureLightDetail.none,
    ]);
    expect([full.particleFactor, lean.particleFactor, minimal.particleFactor],
        [1, 0.6, 0.35]);
    expect([full.glints, lean.glints, minimal.glints], [true, false, false]);
    expect([full.blurredGlow, lean.blurredGlow, minimal.blurredGlow],
        [true, true, false]);
    expect([full.practicals, lean.practicals, minimal.practicals], [6, 4, 3]);
  });

  test('levels step one at a time and stop at the ends', () {
    expect(StageDetail.full.down, StageDetail.lean);
    expect(StageDetail.lean.down, StageDetail.minimal);
    expect(StageDetail.minimal.down, StageDetail.minimal);
    expect(StageDetail.minimal.up, StageDetail.lean);
    expect(StageDetail.lean.up, StageDetail.full);
    expect(StageDetail.full.up, StageDetail.full);
  });

  test('p90 is the nearest rank', () {
    expect(p90(const []), 0);
    expect(p90([for (var i = 1; i <= 10; i++) i.toDouble()]), 9);
    expect(p90([for (var i = 1; i <= 120; i++) i.toDouble()]), 108);
  });

  group('a window steps down above 0.9 of a frame, never up', () {
    const frame = 1000 / 60; // 16.7 ms; 0.9 of it 15 ms
    test('a fast window keeps the level', () {
      for (final level in StageDetail.values) {
        expect(nextDetail(level, window(8), frame), level);
      }
    });
    test('a slow window steps down once', () {
      expect(nextDetail(StageDetail.full, window(16), frame), StageDetail.lean);
      expect(
          nextDetail(StageDetail.lean, window(30), frame), StageDetail.minimal);
      expect(nextDetail(StageDetail.minimal, window(40), frame),
          StageDetail.minimal);
    });
    test('the p90 decides, not single slow frames', () {
      // 10 of 120 frames slow (under 10 %): the p90 stays fast.
      final mostlyFast = [...window(8, frames: 110), ...window(40, frames: 10)];
      expect(nextDetail(StageDetail.full, mostlyFast, frame), StageDetail.full);
      // 13 of 120 slow (over 10 %): the p90 is slow.
      final slowTail = [...window(8, frames: 107), ...window(40, frames: 13)];
      expect(nextDetail(StageDetail.full, slowTail, frame), StageDetail.lean);
    });
    test('a 55 Hz display has its own frame (18.2 ms)', () {
      const tablet = 1000 / 55;
      expect(
          nextDetail(StageDetail.full, window(16), tablet), StageDetail.full);
      expect(
          nextDetail(StageDetail.full, window(16.6), tablet), StageDetail.lean);
    });
    test('no frames or no frame length: no change', () {
      expect(nextDetail(StageDetail.full, const [], frame), StageDetail.full);
      expect(nextDetail(StageDetail.full, window(40), 0), StageDetail.full);
    });
  });

  group('the level a show starts at', () {
    test('full on a device without a kept level', () {
      expect(startDetail(version: '1', goodShows: 0), StageDetail.full);
    });
    test('the kept level for the same version', () {
      expect(
          startDetail(
              kept: StageDetail.lean,
              keptVersion: '1',
              version: '1',
              goodShows: 2),
          StageDetail.lean);
    });
    test('one up after three good shows in a row', () {
      expect(
          startDetail(
              kept: StageDetail.minimal,
              keptVersion: '1',
              version: '1',
              goodShows: 3),
          StageDetail.lean);
    });
    test('one up once for a new app version', () {
      expect(
          startDetail(
              kept: StageDetail.minimal,
              keptVersion: '1',
              version: '2',
              goodShows: 0),
          StageDetail.lean);
      expect(
          startDetail(
              kept: StageDetail.full,
              keptVersion: '1',
              version: '2',
              goodShows: 0),
          StageDetail.full);
    });
  });

  test('a good show: every window under 0.6 of a frame', () {
    const frame = 1000 / 60; // 0.6 of it 10 ms
    expect(goodShow(const [], frame), isFalse, reason: 'nothing measured');
    expect(goodShow([6, 9.9], frame), isTrue);
    expect(goodShow([6, 10.5], frame), isFalse);
  });

  test('the good shows in a row kept after a show', () {
    expect(goodShowsAfter(2, stepped: false, finished: true, good: true), 3);
    expect(goodShowsAfter(2, stepped: false, finished: true, good: false), 0);
    expect(goodShowsAfter(2, stepped: true, finished: true, good: true), 0);
    expect(goodShowsAfter(2, stepped: false, finished: false, good: true), 2,
        reason: 'a show left early counts for nothing');
    expect(goodShowsAfter(2, stepped: true, finished: false, good: false), 0);
  });
}
