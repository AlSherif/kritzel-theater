// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/domain/finding_match.dart';

void main() {
  test('matches by overlap, best first, one to one', () {
    final figures = [
      NormRect(0.1, 0.1, 0.4, 0.5), // a cat
      NormRect(0.12, 0.12, 0.42, 0.52), // the cat cut a little larger again
      NormRect(0.6, 0.1, 0.9, 0.9), // a tree
    ];
    final findings = [
      NormRect(0.6, 0.12, 0.88, 0.9), // the tree
      NormRect(0.11, 0.12, 0.41, 0.52), // the cat
    ];
    final matches = matchFindings(figures, findings);
    expect(matches, {1: 1, 2: 0},
        reason: 'the second cut overlaps the cat best; the first stays out');
  });

  test(
      'below the overlap threshold, each box holding the other\'s centre '
      'matches', () {
    // The AI's rough box is much larger than the cut figure (IoU 0.16).
    final figures = [NormRect(0.4, 0.4, 0.6, 0.6)];
    final findings = [NormRect(0.25, 0.25, 0.75, 0.75)];
    expect(figures.single.iou(findings.single), lessThan(findingMatchIou));
    expect(matchFindings(figures, findings), {0: 0});
    // Only one holds the other's centre: no match.
    expect(
        matchFindings(
            [NormRect(0.4, 0.4, 0.6, 0.6)], [NormRect(0.45, 0.0, 0.55, 0.45)]),
        isEmpty);
  });

  test('the overlap pass wins over the centre pass', () {
    final figures = [
      NormRect(0.2, 0.2, 0.8, 0.8),
      NormRect(0.45, 0.45, 0.55, 0.55),
    ];
    final findings = [NormRect(0.2, 0.2, 0.8, 0.8)];
    expect(matchFindings(figures, findings), {0: 0});
  });

  test('empty lists and findings without a box', () {
    expect(matchFindings(const [], [NormRect(0, 0, 1, 1)]), isEmpty);
    expect(matchFindings([NormRect(0, 0, 1, 1)], const []), isEmpty);
    expect(matchFindings([NormRect(0, 0, 1, 1)], [null, NormRect(0, 0, 1, 1)]),
        {0: 1});
    expect(
        matchFindings([NormRect(0, 0, 0.5, 0.5)], [NormRect(0.6, 0.6, 1, 1)]),
        isEmpty);
  });

  test('a pixel box in 0..1 of its drawing', () {
    expect(
        normalizedBox(
            PixelBox(x: 100, y: 75, width: 200, height: 150), 400, 300),
        NormRect(0.25, 0.25, 0.75, 0.75));
  });
}
