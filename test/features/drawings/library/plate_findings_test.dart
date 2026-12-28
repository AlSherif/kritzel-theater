// SPDX-License-Identifier: AGPL-3.0-or-later

// The plate rule (ADR-0015; review "Lights & stage" H4): which cut-outs a plate painted out,
// and so which of the AI scan's findings it still shows.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/background_plates.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/library/domain/plate_findings.dart';

Figure _cutOut(String id, PixelBox box) => Figure(
      id: FigureId(id),
      drawing: const DrawingId('d'),
      defaultRole: DefaultRole.fixed,
      box: box,
      createdAt: DateTime.utc(2026, 12, 28),
    );

void main() {
  // A 400 × 200 drawing: the sun at the top right, the girl in the middle.
  final sun = _cutOut('sun', PixelBox(x: 300, y: 0, width: 80, height: 60));
  final girl = _cutOut('girl', PixelBox(x: 160, y: 80, width: 80, height: 120));
  final sunBox = NormRect(0.75, 0, 0.95, 0.3);
  final girlBox = NormRect(0.4, 0.4, 0.6, 1);

  group('paintedOut', () {
    test('the automatic plate painted out every cut-out, normalized', () {
      expect(
          paintedOut(const AllCutOutsRemoved(), [sun, girl],
              widthPx: 400, heightPx: 200),
          [sunBox, girlBox]);
    });

    test('a chosen plate only its removed ones; unknown ids are ignored', () {
      expect(
          paintedOut(
              ChosenRemoved([girl.id, const FigureId('gone')]), [sun, girl],
              widthPx: 400, heightPx: 200),
          [girlBox]);
      expect(
          paintedOut(ChosenRemoved(const []), [sun, girl],
              widthPx: 400, heightPx: 200),
          isEmpty);
    });

    test('a box past the drawing\'s edge is clamped to it', () {
      final wide =
          _cutOut('wide', PixelBox(x: 360, y: 150, width: 80, height: 80));
      expect(
          paintedOut(const AllCutOutsRemoved(), [wide],
              widthPx: 400, heightPx: 200),
          [NormRect(0.9, 0.75, 1, 1)]);
    });
  });

  group('findingsOnPlate', () {
    DrawingAnalysis analysis(List<NormRect?> boxes) => DrawingAnalysis(
          formatVersion: 3,
          model: 'm',
          language: 'de',
          drawing: DrawingFindings(),
          figures: [for (final box in boxes) FigureFinding(box: box)],
        );

    test('a finding a painted-out cut-out matches, or mostly holds, is gone',
        () {
      final found = analysis([
        NormRect(0.76, 0.01, 0.94, 0.29), // the sun, matched
        NormRect(0.45, 0.5, 0.55, 0.7), // the girl's lantern, inside her box
        NormRect(0.05, 0.05, 0.2, 0.2), // a cloud, left on the plate
        null, // no box: never on a plate
      ]);
      expect(findingsOnPlate(found, [sunBox, girlBox]), [2]);
      // A plate that kept the sun painted still shows it.
      expect(findingsOnPlate(found, [girlBox]), [0, 2]);
      expect(findingsOnPlate(found, const []), [0, 1, 2]);
    });

    test('from heldShare of its box inside a cut-out on, it went with it', () {
      final cut = NormRect(0, 0, 0.5, 1);
      // 0.8 of the box inside the cut-out: gone; 0.6: stays.
      final found = analysis([
        NormRect(0.1, 0.1, 0.6, 0.2),
        NormRect(0.3, 0.3, 0.8, 0.4),
      ]);
      expect(heldShare, 0.8);
      expect(findingsOnPlate(found, [cut]), [1]);
    });
  });
}
