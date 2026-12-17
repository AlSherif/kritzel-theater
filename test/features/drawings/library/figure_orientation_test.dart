// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';

import '../../../support/orientation_cases.dart';

void main() {
  group('FigureOrientation', () {
    test('side views have heading 0 or 180, top views 0..359, others none', () {
      expect(FigureOrientation.sideRight.headingDeg, 0);
      expect(FigureOrientation.sideLeft.headingDeg, 180);
      expect(FigureOrientation.top(-45).headingDeg, 315);
      expect(FigureOrientation.top(405).headingDeg, 45);
      expect(FigureOrientation.front.headingDeg, isNull);
      expect(FigureOrientation.of(FigureView.side, 180),
          FigureOrientation.sideLeft);
      expect(
          FigureOrientation.of(FigureView.top, 90), FigureOrientation.top(90));
      expect(
          FigureOrientation.of(FigureView.none, null), FigureOrientation.none);
      expect(
          () => FigureOrientation.of(FigureView.side, 90), throwsArgumentError);
      expect(() => FigureOrientation.of(FigureView.top, null),
          throwsArgumentError);
      expect(
          () => FigureOrientation.of(FigureView.front, 0), throwsArgumentError);
    });

    test('the drawn look: a side view its own, every other view right', () {
      expect(FigureOrientation.sideLeft.drawnLook, StageFacing.left);
      expect(FigureOrientation.sideRight.drawnLook, StageFacing.right);
      expect(FigureOrientation.top(180).drawnLook, StageFacing.right);
      expect(FigureOrientation.front.drawnLook, StageFacing.right);
      expect(FigureOrientation.none.drawnLook, StageFacing.right);
      expect(
          FigureOrientation.side(StageFacing.left), FigureOrientation.sideLeft);
    });

    test('a new figure is drawn from the side, looking right', () {
      final figure = Figure(
        id: const FigureId('f'),
        drawing: const DrawingId('d'),
        defaultRole: DefaultRole.actor,
        box: PixelBox(x: 0, y: 0, width: 1, height: 1),
        createdAt: DateTime.utc(2026),
      );
      expect(figure.orientation, FigureOrientation.sideRight);
    });
  });

  group('displayPose follows the case table', () {
    for (final c in orientationCases) {
      test('${c.view} ${c.heading} wanted ${c.wantedLeft ? 'left' : 'right'}',
          () {
        final orientation =
            FigureOrientation.of(FigureView.values.byName(c.view), c.heading);
        final pose = displayPose(
            orientation, c.wantedLeft ? StageFacing.left : StageFacing.right);
        expect((pose.mirrored, pose.rotationDeg), (c.mirrored, c.rotation));
      });
    }
  });
}
