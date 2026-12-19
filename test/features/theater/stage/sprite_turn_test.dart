// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/stage/domain/sprite_turn.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';

import '../../../support/orientation_cases.dart';

void main() {
  group('spritePose follows the case table', () {
    for (final c in orientationCases) {
      test('${c.view} ${c.heading} wanted ${c.wantedLeft ? 'left' : 'right'}',
          () {
        final pose = spritePose(
            SpriteOrientation(SpriteView.values.byName(c.view), c.heading),
            c.wantedLeft ? Facing.left : Facing.right);
        expect((pose.mirrored, pose.rotationDeg), (c.mirrored, c.rotation));
      });
    }
  });

  test('as drawn: any view is shown unturned; its look is the drawn one', () {
    for (final orientation in const [
      SpriteOrientation.sideLeft,
      SpriteOrientation.sideRight,
      SpriteOrientation(SpriteView.top, 135),
      SpriteOrientation(SpriteView.front),
      SpriteOrientation(SpriteView.none),
    ]) {
      final pose = spritePose(orientation, Facing.asDrawn);
      expect((pose.mirrored, pose.rotationDeg), (false, 0));
    }
    expect(drawnFacing(SpriteOrientation.sideLeft), Facing.left);
    expect(drawnFacing(SpriteOrientation.sideRight), Facing.right);
    expect(
        drawnFacing(const SpriteOrientation(SpriteView.top, 135)), Facing.left);
    expect(
        drawnFacing(const SpriteOrientation(SpriteView.top, 45)), Facing.right);
    expect(
        drawnFacing(const SpriteOrientation(SpriteView.front)), Facing.right);
    expect(drawnFacing(const SpriteOrientation(SpriteView.none)), Facing.right);
  });

  test('a move points a top view along it (stage y down, angles y up)', () {
    const boat = SpriteOrientation(SpriteView.top, 90);
    // Right and up on the stage: 45°; the boat is drawn pointing up (90°).
    expect(moveRotationDeg(boat, 100, -100), closeTo(-45, 1e-9));
    expect(moveRotationDeg(boat, -100, 0), closeTo(90, 1e-9));
    expect(moveRotationDeg(boat, 0, 100), closeTo(180, 1e-9));
    expect(moveRotationDeg(boat, 0, 0), isNull);
    expect(moveRotationDeg(SpriteOrientation.sideRight, 100, 0), isNull);
  });

  test('turns go the shortest way and take at most 250 ms', () {
    expect(shortestTurnDeg(170, -170), closeTo(20, 1e-9));
    expect(shortestTurnDeg(-170, 170), closeTo(-20, 1e-9));
    expect(shortestTurnDeg(0, 180), 180);
    expect(turnDuration(const Duration(seconds: 2)),
        const Duration(milliseconds: 250));
    expect(turnDuration(const Duration(milliseconds: 400)),
        const Duration(milliseconds: 100));
  });

  test('entering: side and top look where they walk, front and none as drawn',
      () {
    expect(enterFacing(SpriteOrientation.sideLeft, StageDirection.right),
        Facing.left);
    expect(
        enterFacing(
            const SpriteOrientation(SpriteView.top, 0), StageDirection.left),
        Facing.right);
    expect(
        enterFacing(
            const SpriteOrientation(SpriteView.front), StageDirection.right),
        Facing.right);
    expect(
        enterFacing(
            const SpriteOrientation(SpriteView.none), StageDirection.right),
        Facing.right);
  });

  test('entering from above or below: side and top views keep their drawn look',
      () {
    for (final from in [StageDirection.up, StageDirection.down]) {
      expect(enterFacing(SpriteOrientation.sideLeft, from), Facing.left);
      expect(enterFacing(SpriteOrientation.sideRight, from), Facing.right);
      expect(enterFacing(const SpriteOrientation(SpriteView.top, 180), from),
          Facing.left);
      expect(enterFacing(const SpriteOrientation(SpriteView.front), from),
          Facing.right);
    }
  });

  test('only top views glide without the walk bob', () {
    expect(bobsWhenWalking(SpriteOrientation.sideRight), isTrue);
    expect(bobsWhenWalking(const SpriteOrientation(SpriteView.front)), isTrue);
    expect(
        bobsWhenWalking(const SpriteOrientation(SpriteView.top, 0)), isFalse);
  });
}
