// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/stage_pace.dart';
import 'package:kritzel_theater/features/theater/effects/domain/stage_detail.dart'
    show detailWindowFrames;

/// The stage's detail meter (plan lit-figures-and-shadows, T1; ADR-0037): windows of 120
/// frames, one step down at most per window, only at a scene change or in a calm moment, never
/// up within a show.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const frame = 1000 / 60;

  ({StagePace pace, List<StageDetail> changes}) meter(
      {StageDetail level = StageDetail.full,
      bool Function()? calm,
      int? Function()? scene}) {
    final changes = <StageDetail>[];
    final pace = StagePace(
      level: level,
      frameMs: frame,
      sceneIndex: scene ?? () => 0,
      calm: calm ?? () => true,
      onLevel: changes.add,
    );
    return (pace: pace, changes: changes);
  }

  List<double> frames(double ms, [int n = detailWindowFrames]) =>
      List.filled(n, ms);

  test('a slow window steps down once at its end when calm', () {
    final (:pace, :changes) = meter();
    pace.begin();
    pace.addRaster(frames(30, detailWindowFrames - 1));
    expect(changes, isEmpty, reason: 'the window is not full yet');
    pace.addRaster([30]);
    expect(changes, [StageDetail.lean]);
    expect(pace.level, StageDetail.lean);
    expect(pace.stepped, isTrue);
    expect(pace.windowP90s, [30]);
    pace.end();
  });

  test('fast windows keep the level and make a good show', () {
    final (:pace, :changes) = meter(level: StageDetail.lean);
    pace.begin();
    pace.addRaster(frames(6, detailWindowFrames * 3));
    expect(changes, isEmpty);
    expect(pace.level, StageDetail.lean, reason: 'never up within a show');
    expect(pace.good, isTrue);
    expect(pace.windowP90s, hasLength(3));
    pace.end();
  });

  test('a busy moment defers the step to the next scene or calm window', () {
    var calm = false;
    var scene = 0;
    final (:pace, :changes) = meter(calm: () => calm, scene: () => scene);
    pace.begin();
    pace.addRaster(frames(30));
    expect(changes, isEmpty, reason: 'a one-shot runs');
    // Another slow window while busy: still at most one step pending.
    pace.addRaster(frames(30));
    expect(changes, isEmpty);
    scene = 1;
    pace.addRaster([5]);
    expect(changes, [StageDetail.lean], reason: 'applied at the scene change');
    calm = true;
    pace.addRaster(frames(5, detailWindowFrames - 1));
    expect(changes, [StageDetail.lean], reason: 'one step, not two');
    pace.end();
  });

  test('one step per window down to minimal, never below', () {
    final (:pace, :changes) = meter();
    pace.begin();
    pace.addRaster(frames(40, detailWindowFrames * 4));
    expect(changes, [StageDetail.lean, StageDetail.minimal]);
    expect(pace.good, isFalse);
    pace.end();
  });

  test('a new show starts its windows afresh', () {
    final (:pace, changes: _) = meter();
    pace.begin();
    pace.addRaster(frames(40));
    pace.end();
    expect(pace.listening, isFalse);
    pace.begin();
    expect(pace.windowP90s, isEmpty);
    expect(pace.stepped, isFalse);
    expect(pace.level, StageDetail.lean, reason: 'the level stays');
    pace.end();
  });

  test("the meter's app version is pubspec's", () {
    final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1);
    expect(stageAppVersion, version);
  });
}
