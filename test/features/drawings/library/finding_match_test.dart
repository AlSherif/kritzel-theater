// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/finding_match.dart';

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

  group('findJoins (cut assist, owner 2026-12-17)', () {
    double inside(
        List<NormRect> pieces, List<NormRect?> findings, int i, int j) {
      // The share of the piece's box inside the finding's box (the test's stand-in for pixels).
      final p = pieces[i], f = findings[j]!;
      final w = (p.x1 < f.x1 ? p.x1 : f.x1) - (p.x0 > f.x0 ? p.x0 : f.x0);
      final h = (p.y1 < f.y1 ? p.y1 : f.y1) - (p.y0 > f.y0 ? p.y0 : f.y0);
      return w <= 0 || h <= 0 ? 0 : w * h / p.area;
    }

    Map<int, List<int>> joins(List<NormRect> pieces, List<NormRect?> findings,
            {double minGain = 0.1}) =>
        findJoins(pieces, findings,
            open: [
              for (var j = 0; j < findings.length; j++)
                if (findings[j] != null) j
            ],
            inside: (i, j) => inside(pieces, findings, i, j),
            insideShare: 0.8,
            minIou: 0.5,
            minGain: minGain);

    test('a figure cut into a top and a bottom piece is joined', () {
      final pieces = [
        NormRect(0.5, 0.2, 0.7, 0.5), // head and body
        NormRect(0.5, 0.5, 0.7, 0.9), // legs
        NormRect(0.1, 0.1, 0.3, 0.9), // someone else
      ];
      final findings = [NormRect(0.49, 0.19, 0.71, 0.91), null];
      expect(joins(pieces, findings), {
        0: [0, 1]
      });
    });

    test('one piece, a small gain or pieces mostly outside: nothing joined',
        () {
      // One piece inside: that is a match, not a join.
      expect(
          joins([NormRect(0.5, 0.2, 0.7, 0.9), NormRect(0.1, 0.1, 0.2, 0.2)],
              [NormRect(0.5, 0.2, 0.7, 0.9)]),
          isEmpty);
      // A big piece and a crumb: the join gains too little over the big piece.
      expect(
          joins([NormRect(0.5, 0.2, 0.7, 0.88), NormRect(0.6, 0.88, 0.62, 0.9)],
              [NormRect(0.5, 0.2, 0.7, 0.9)]),
          isEmpty);
      // The second piece lies mostly outside the box.
      expect(
          joins([NormRect(0.5, 0.2, 0.7, 0.5), NormRect(0.5, 0.5, 0.9, 0.9)],
              [NormRect(0.5, 0.2, 0.7, 0.9)]),
          isEmpty);
    });

    test('a piece that is another finding\'s best match is left to it', () {
      final pieces = [
        NormRect(0.5, 0.2, 0.7, 0.5),
        NormRect(0.5, 0.5, 0.7, 0.9),
        NormRect(0.55, 0.6, 0.65, 0.8), // the small figure in front
      ];
      final findings = [
        NormRect(0.5, 0.2, 0.7, 0.9),
        NormRect(0.55, 0.6, 0.65, 0.8),
      ];
      expect(joins(pieces, findings), {
        0: [0, 1]
      });
    });

    test('only open findings join; a closed finding still keeps its piece', () {
      final pieces = [
        NormRect(0.5, 0.2, 0.7, 0.5),
        NormRect(0.5, 0.5, 0.7, 0.9),
        NormRect(0.55, 0.6, 0.65, 0.8),
      ];
      final findings = [
        NormRect(0.5, 0.2, 0.7, 0.9),
        NormRect(0.55, 0.6, 0.65, 0.8), // matched before, not open
      ];
      final result = findJoins(pieces, findings,
          open: [0],
          inside: (i, j) => 1,
          insideShare: 0.8,
          minIou: 0.5,
          minGain: 0.1);
      expect(result, {
        0: [0, 1]
      });
      expect(
          findJoins(pieces, findings,
              open: [1],
              inside: (i, j) => 1,
              insideShare: 0.8,
              minIou: 0.5,
              minGain: 0.1),
          isEmpty);
    });

    test('each piece joins one finding, the best overlap first', () {
      final pieces = [
        NormRect(0.1, 0.1, 0.3, 0.5),
        NormRect(0.1, 0.5, 0.3, 0.9),
        NormRect(0.1, 0.9, 0.3, 1.0),
      ];
      // Two findings around the same pieces: the tighter one takes them.
      final findings = [
        NormRect(0.08, 0.08, 0.32, 1.0),
        NormRect(0.1, 0.1, 0.3, 0.9),
      ];
      final result = joins(pieces, findings);
      expect(result.keys, [1]);
      expect(result[1], [0, 1]);
    });
  });
}
