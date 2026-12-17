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

  group('findMerges (cut assist)', () {
    bool inBox(List<NormRect> figures, int i, NormPoint p) =>
        p.x >= figures[i].x0 &&
        p.x <= figures[i].x1 &&
        p.y >= figures[i].y0 &&
        p.y <= figures[i].y1;

    test('a figure holding two smaller findings is a merge', () {
      final figures = [
        NormRect(0.1, 0.1, 0.9, 0.5),
        NormRect(0.1, 0.6, 0.3, 0.9)
      ];
      final findings = [
        NormRect(0.1, 0.1, 0.45, 0.5), // left princess
        NormRect(0.5, 0.1, 0.9, 0.5), // right princess
        NormRect(0.1, 0.6, 0.3, 0.9), // the second figure itself
        null, // no box: never part of a merge
      ];
      expect(
          findMerges(figures, findings,
              holds: (i, p) => inBox(figures, i, p),
              coverShare: 0.7,
              minParts: 2),
          {
            0: [0, 1]
          });
    });

    test(
        'a finding covering most of the figure is the figure itself; with one '
        'part enough, a smaller one makes it a merge and both are listed', () {
      final figures = [NormRect(0.1, 0.1, 0.9, 0.9)];
      final findings = [
        NormRect(0.1, 0.1, 0.85, 0.85), // the figure (covers 0.88)
        NormRect(0.4, 0.4, 0.5, 0.5), // a small thing on it
      ];
      bool holds(int i, NormPoint p) => inBox(figures, i, p);
      expect(
          findMerges(figures, findings,
              holds: holds, coverShare: 0.7, minParts: 2),
          isEmpty);
      expect(
          findMerges(figures, findings,
              holds: holds, coverShare: 0.7, minParts: 1),
          {
            0: [0, 1]
          });
    });

    test(
        'a finding belongs to the smallest figure holding its centre; '
        'one the masks don\'t hold belongs to none', () {
      final figures = [
        NormRect(0.0, 0.0, 1.0, 1.0),
        NormRect(0.4, 0.4, 0.8, 0.8)
      ];
      final findings = [
        NormRect(0.4, 0.4, 0.55, 0.55),
        NormRect(0.6, 0.6, 0.8, 0.8),
        NormRect(0.0, 0.0, 0.1, 0.1),
      ];
      expect(
          findMerges(figures, findings,
              // The large figure's mask has a hole at the top left.
              holds: (i, p) =>
                  inBox(figures, i, p) && !(p.x < 0.2 && p.y < 0.2),
              coverShare: 0.7,
              minParts: 2),
          {
            1: [0, 1]
          });
    });
  });
}
