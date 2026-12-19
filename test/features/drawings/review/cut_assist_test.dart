// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/review/data/imaging/opencv_figure_cutter.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../support/masks.dart';

const _size = 100;

/// Splits by the nearest seed; cuts the box itself (or nothing, for boxes in [empty]).
final class _FakeCutter implements FigureCutter {
  _FakeCutter({this.empty = const {}});

  final Set<NormRect> empty;
  final cutBoxes = <NormRect>[];
  final separated = <List<MaskPoint>>[];

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async {
    cutBoxes.add(box);
    if (empty.contains(box)) return null;
    final b = box.toPixels(image.width, image.height);
    return rect(
        image.width, image.height, b.x, b.y, b.x + b.width, b.y + b.height);
  }

  @override
  Future<List<Mask>> separate(
      ReviewImage image, Mask figure, List<MaskPoint> seeds,
      {List<int>? groups}) async {
    separated.add(seeds);
    // A seed seeds its group's part (without groups, its own).
    int group(int i) => groups == null ? i : groups[i];
    final parts = [
      for (var g = 0;
          g < (groups == null ? seeds.length : groups.reduce(math.max) + 1);
          g++)
        Mask.empty(figure.width, figure.height)
    ];
    for (var y = 0; y < figure.height; y++) {
      for (var x = 0; x < figure.width; x++) {
        if (!figure.isSet(x, y)) continue;
        var best = 0;
        var bestD = double.infinity;
        for (final (i, s) in seeds.indexed) {
          final d = (s.x - x) * (s.x - x) + (s.y - y) * (s.y - y);
          if (d < bestD) {
            best = i;
            bestD = d;
          }
        }
        parts[group(best)].pixels[y * figure.width + x] = 255;
      }
    }
    return [
      for (final p in parts)
        if (!p.isEmpty) p
    ]..sort((a, b) => b.area.compareTo(a.area));
  }

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) =>
      throw UnimplementedError();

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) =>
      throw UnimplementedError();

  @override
  Future<List<FigureCut?>> cutOut(Uint8List drawing, List<Mask> workMasks) =>
      throw UnimplementedError();

  @override
  Future<Mask> readMask(Uint8List png) => throw UnimplementedError();

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      masks;

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      masks;

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async => masks;
}

final _image = ReviewImage(width: _size, height: _size, bytes: Uint8List(0));

ReviewFigure _figure(int key, Mask mask, {DefaultRole? role, FigureId? id}) {
  final suggested = ReviewFigure.suggested(key, mask);
  return role == null && id == null
      ? suggested
      : ReviewFigure(
          key: key,
          savedId: id,
          mask: mask,
          defaultRole: role ?? suggested.defaultRole);
}

FigureFinding _finding(NormRect? box, {String? name, DefaultRole? role}) =>
    FigureFinding(box: box, name: name, role: role ?? DefaultRole.actor);

Mask _box(NormRect r) {
  final b = r.toPixels(_size, _size);
  return rect(_size, _size, b.x, b.y, b.x + b.width, b.y + b.height);
}

void main() {
  test(
      'in order: a merge is split inside the findings\' boxes, the rest '
      'matched, the missing ones cut in their box', () async {
    // Two princesses joined by a ground line below them; a tree on its own; a sun the local
    // search missed; a finding without a box.
    final princesses = _box(NormRect(0.1, 0.1, 0.3, 0.6))
        .union(_box(NormRect(0.3, 0.1, 0.5, 0.6)))
        .union(_box(NormRect(0.05, 0.6, 0.55, 0.7)));
    final tree = _box(NormRect(0.7, 0.2, 0.9, 0.9));
    final findings = [
      _finding(NormRect(0.1, 0.1, 0.3, 0.6), name: 'Anna'),
      _finding(NormRect(0.3, 0.1, 0.5, 0.6), name: 'Bella'),
      _finding(NormRect(0.7, 0.2, 0.9, 0.88), name: 'Baum'),
      _finding(NormRect(0.75, 0.0, 0.95, 0.15),
          name: 'Sonne', role: DefaultRole.fixed),
      _finding(null, name: 'ohne Kasten'),
    ];
    final cutter = _FakeCutter();
    final result = await assistCut(
        [_figure(0, princesses), _figure(1, tree)], findings, [0, 1, 2, 3, 4],
        image: _image, cutter: cutter);

    ReviewFigure of(int finding) =>
        result.singleWhere((f) => f.ai?.finding == finding);
    expect(cutter.separated, hasLength(1),
        reason: 'one merge, split at the two centres');
    expect(of(0).name, 'Anna');
    expect(of(0).foundByAi, isTrue);
    expect(of(0).fromSplit, isTrue);
    expect(of(1).name, 'Bella');
    expect(of(0).mask.overlap(of(1).mask), 0);
    // The ground line outside the boxes stays a figure of its own, under the merge's key.
    final rest = result.singleWhere((f) => f.key == 0);
    expect(rest.ai, isNull);
    expect(rest.mask.isSet(30, 66), isTrue);
    expect(of(0).mask.union(of(1).mask).union(rest.mask).samePixels(princesses),
        isTrue,
        reason: 'no pixel of the merged figure is lost');
    // The tree is matched, not cut again.
    expect(of(2).key, 1);
    expect(of(2).foundByAi, isFalse);
    expect(of(2).mask, same(tree));
    // The sun is cut in its box; the finding without a box makes nothing.
    expect(of(3).foundByAi, isTrue);
    expect(of(3).defaultRole, DefaultRole.fixed);
    expect(cutter.cutBoxes, [findings[3].box]);
    expect(result.where((f) => f.ai?.finding == 4), isEmpty);
    expect({for (final f in result) f.key}, hasLength(result.length));
  });

  test(
      'a figure much larger than the one finding it holds is split from what '
      'it is merged with', () async {
    // A cat on a wide ground line: one figure, one finding covering 30 % of its box.
    final cat = _box(NormRect(0.3, 0.2, 0.6, 0.6))
        .union(_box(NormRect(0.0, 0.6, 1.0, 0.7)));
    final result = await assistCut([
      _figure(0, cat)
    ], [
      _finding(NormRect(0.3, 0.2, 0.6, 0.62), name: 'Katze')
    ], [
      0
    ], image: _image, cutter: _FakeCutter());
    final named = result.singleWhere((f) => f.ai != null);
    expect(named.name, 'Katze');
    expect(named.mask.bounds!.width, lessThan(40));
    expect(result.singleWhere((f) => f.ai == null).mask.isSet(90, 65), isTrue,
        reason: 'the ground stays as a figure');
  });

  test(
      'a background finding whose centre a background element covers is not '
      'cut; a cut that is a figure already there is left out', () async {
    final ground = _box(NormRect(0.0, 0.8, 1.0, 1.0));
    final house = _box(NormRect(0.1, 0.1, 0.4, 0.5));
    final cutter = _FakeCutter();
    final result = await assistCut(
        [
          _figure(0, ground, role: DefaultRole.fixed),
          _figure(1, house, role: DefaultRole.fixed),
        ],
        [
          // The ground again, as a smaller box (doesn't match by box, its centre is on the ground).
          _finding(NormRect(0.4, 0.85, 0.6, 0.95), role: DefaultRole.fixed),
          // A second house exactly where the first is: matched there instead.
          _finding(NormRect(0.1, 0.1, 0.4, 0.5), role: DefaultRole.fixed),
          // A ball: cut, unless it is the same as a figure already there.
          _finding(NormRect(0.6, 0.1, 0.8, 0.3)),
        ],
        [0, 1, 2],
        image: _image,
        cutter: cutter,
        others: [
          _figure(5, _box(NormRect(0.6, 0.1, 0.8, 0.3)), id: FigureId('saved')),
        ]);
    expect(cutter.cutBoxes, [NormRect(0.6, 0.1, 0.8, 0.3)],
        reason: 'the ground finding is not cut');
    expect(result.where((f) => f.foundByAi), isEmpty,
        reason: 'the ball is the saved figure shown besides');
    expect(result.singleWhere((f) => f.key == 1).ai?.finding, 1);
  });

  test(
      'only open findings take part; figures that show a finding, saved '
      'figures and a failed cut change nothing', () async {
    final box = NormRect(0.2, 0.2, 0.4, 0.4);
    final shown = _figure(0, _box(box)).withFinding(0, _finding(box));
    final saved =
        _figure(1, _box(NormRect(0.5, 0.5, 0.9, 0.9)), id: FigureId('saved'));
    final cutter = _FakeCutter(empty: {NormRect(0.0, 0.0, 0.1, 0.1)});
    final result = await assistCut([
      shown,
      saved
    ], [
      _finding(box),
      _finding(NormRect(0.5, 0.5, 0.7, 0.7)),
      _finding(NormRect(0.7, 0.7, 0.9, 0.9)),
      _finding(NormRect(0.0, 0.0, 0.1, 0.1)),
    ], [
      0,
      3
    ], image: _image, cutter: cutter);
    expect(result, [shown, saved],
        reason: 'findings 1 and 2 are not open (a saved figure has them), '
            'finding 0 is shown, finding 3 cut to nothing');
    expect(cutter.separated, isEmpty);
  });

  test('two touching outlined figures are split with OpenCV', () async {
    final picture = cv.Mat.fromScalar(
        100, 160, cv.MatType.CV_8UC3, cv.Scalar(240, 240, 240));
    cv.rectangle(picture, cv.Rect(20, 20, 60, 60), cv.Scalar(30, 30, 30),
        thickness: 3);
    cv.rectangle(picture, cv.Rect(80, 20, 60, 60), cv.Scalar(30, 30, 30),
        thickness: 3);
    final (_, png) = cv.imencode('.png', picture);
    final image = ReviewImage(width: 160, height: 100, bytes: png);
    final figure = rect(160, 100, 18, 18, 143, 83);
    final result = await assistCut([
      ReviewFigure.suggested(0, figure)
    ], [
      _finding(NormRect(0.12, 0.2, 0.5, 0.8), name: 'links'),
      _finding(NormRect(0.5, 0.2, 0.88, 0.8), name: 'rechts'),
    ], [
      0,
      1
    ], image: image, cutter: const OpenCvFigureCutter());
    final left = result.singleWhere((f) => f.name == 'links');
    final right = result.singleWhere((f) => f.name == 'rechts');
    expect(left.foundByAi && right.foundByAi, isTrue);
    expect(left.mask.bounds!.width, inInclusiveRange(55, 70));
    expect(right.mask.bounds!.x, inInclusiveRange(75, 85));
    expect(CutAssistRules.mergeMinFindings, 1);
  });

  test(
      'findingsToCut: open findings with a box, not a background finding on a '
      'saved background figure (code review)', () {
    final record = StoredAnalysis(
      analysis: DrawingAnalysis(
        formatVersion: 2,
        model: 'test/model',
        language: 'en',
        drawing: DrawingFindings(),
        figures: [
          FigureFinding(box: NormRect(0.1, 0.1, 0.3, 0.5), name: 'Anna'),
          FigureFinding(name: 'Cloud'),
          FigureFinding(
              box: NormRect(0, 0.7, 1, 1),
              name: 'Meadow',
              role: DefaultRole.fixed),
          FigureFinding(
              box: NormRect(0.6, 0.1, 0.9, 0.6),
              name: 'Tree',
              role: DefaultRole.fixed),
          FigureFinding(box: NormRect(0.4, 0.75, 0.5, 0.85), name: 'Ball'),
        ],
      ),
      analysedAt: DateTime.utc(2026, 12, 17),
      applied: AppliedAnalysis(unmatched: [0, 1, 2, 3, 4]),
    );
    expect(record.findingsToCut(), [0, 2, 3, 4]);
    // The saved meadow holds the meadow's centre and the ball's: only the meadow is left out
    // (the ball is not background); the tree lies elsewhere.
    expect(
        record.findingsToCut(background: [NormRect(0, 0.65, 1, 1)]), [0, 3, 4]);
  });

  test(
      'pieces of one figure are joined inside its box; what lies outside stays; '
      'saved figures and a join are not touched again (owner, 2026-12-17)',
      () async {
    // A princess cut into a head-and-body piece and a skirt piece whose left end reaches into a
    // neighbour's box (outside the princess's box); a saved figure inside the box too.
    final top = _box(NormRect(0.5, 0.2, 0.7, 0.5));
    final skirt = _box(NormRect(0.45, 0.5, 0.7, 0.9));
    final saved = _box(NormRect(0.55, 0.3, 0.6, 0.35));
    final findings = [
      _finding(NormRect(0.5, 0.2, 0.7, 0.9), name: 'Prinzessin'),
    ];
    final cutter = _FakeCutter();
    final result = await assistCut(
        [
          _figure(0, top.subtract(saved)),
          _figure(1, skirt),
          _figure(2, saved, id: FigureId('saved')),
        ],
        findings,
        [0],
        image: _image,
        cutter: cutter);
    final princess = result.singleWhere((f) => f.name == 'Prinzessin');
    expect(princess.foundByAi, isTrue);
    expect(princess.ai!.finding, 0);
    final b = princess.mask.bounds!;
    // The box grown by 4 %: 0.492..0.708 of 100 px.
    expect(b.x, inInclusiveRange(48, 50));
    expect(b.x + b.width, inInclusiveRange(70, 71));
    expect(b.y, 20);
    expect(b.y + b.height, 90);
    // The skirt's left end stays a figure of its own; the saved figure stays as it was.
    final rest = result.singleWhere((f) => f.key == 1);
    expect(rest.ai, isNull);
    expect(rest.mask.bounds!.x, 45);
    expect(
        rest.mask.bounds!.x + rest.mask.bounds!.width, lessThanOrEqualTo(50));
    expect(
        result.singleWhere((f) => f.key == 2).mask.samePixels(saved), isTrue);
    expect(result, hasLength(3));
    // The join is no merge to split, and nothing is cut in the box.
    expect(cutter.separated, isEmpty);
    expect(cutter.cutBoxes, isEmpty);
    // Without the join (and the repair, plan cut-out-fix, which would join them too) the two
    // pieces stay apart.
    final apart = await assistCut(
        [_figure(0, top), _figure(1, skirt)], findings, [0],
        image: _image, cutter: _FakeCutter(), join: false, repair: false);
    expect(apart.where((f) => f.ai != null), hasLength(1));
    expect(apart, hasLength(2));
  });

  test(
      'a piece holding another finding\'s centre or a background piece is not '
      'joined (code review)', () async {
    // The princess cut into two pieces; the lower one holds a small figure in front of her
    // (its own finding), so it is not joined but split at both centres.
    final top = _box(NormRect(0.5, 0.2, 0.7, 0.5));
    final lower = _box(NormRect(0.5, 0.5, 0.7, 0.9));
    final findings = [
      _finding(NormRect(0.5, 0.2, 0.7, 0.9), name: 'Prinzessin'),
      _finding(NormRect(0.55, 0.75, 0.65, 0.88), name: 'Kind'),
    ];
    final cutter = _FakeCutter();
    final result = await assistCut(
        [_figure(0, top), _figure(1, lower)], findings, [0, 1],
        image: _image, cutter: cutter);
    expect(cutter.separated, hasLength(1), reason: 'the lower piece is split');
    expect([for (final f in result) f.name].where((n) => n == 'Kind'),
        hasLength(1));
    // A bush the presort calls background, inside an actor's box beside the actor's pieces:
    // not joined into the actor.
    final bush = _box(NormRect(0.52, 0.8, 0.58, 0.88));
    final joined = await assistCut([
      _figure(0, top),
      _figure(1, _box(NormRect(0.6, 0.5, 0.7, 0.9))),
      _figure(2, bush, role: DefaultRole.fixed),
    ], [
      findings[0]
    ], [
      0
    ], image: _image, cutter: _FakeCutter());
    final princess = joined.singleWhere((f) => f.name == 'Prinzessin');
    expect(princess.mask.overlap(bush), 0);
    expect(joined.singleWhere((f) => f.key == 2).mask.samePixels(bush), isTrue);
  });

  group('split seeds (plan scan-follow-ups)', () {
    test(
        'two figures: each finding\'s own area, nothing where the boxes overlap',
        () {
      final figure = _box(NormRect(0.1, 0.1, 0.6, 0.6));
      final boxes = [
        NormRect(0.1, 0.1, 0.4, 0.6),
        NormRect(0.3, 0.1, 0.6, 0.6)
      ];
      final (seeds, groups) = splitSeeds(boxes, figure, [false, false]);
      expect(groups, isNotNull);
      expect(groups!.toSet(), {0, 1});
      final px = [for (final b in boxes) b.toPixels(_size, _size)];
      for (final (i, s) in seeds.indexed) {
        final other = px[1 - groups[i]];
        expect(s.x >= other.x && s.x < other.x + other.width, isFalse,
            reason: 'no seed in the other box');
        expect(figure.isSet(s.x.floor(), s.y.floor()), isTrue);
      }
    });

    test('a box inside another keeps its pixels; no own pixels: the centre',
        () {
      final figure = _box(NormRect(0.1, 0.1, 0.9, 0.9));
      final boxes = [
        NormRect(0.1, 0.1, 0.9, 0.9), // holds the next one
        NormRect(0.4, 0.4, 0.6, 0.6),
      ];
      final (seeds, groups) = splitSeeds(boxes, figure, [false, false]);
      final inner = [
        for (final (i, s) in seeds.indexed)
          if (groups![i] == 1) s
      ];
      expect(inner.length, greaterThan(1), reason: 'its whole box');
      expect(inner.every((s) => s.x >= 40 && s.x < 60 && s.y >= 40 && s.y < 60),
          isTrue);
      expect(
          [
            for (final (i, s) in seeds.indexed)
              if (groups![i] == 0) s
          ].every((s) => !(s.x >= 40 && s.x < 60 && s.y >= 40 && s.y < 60)),
          isTrue);

      // A box whose pixels all lie in neighbours' boxes (none holding it): its centre.
      final covered = [
        NormRect(0.2, 0.2, 0.5, 0.5),
        NormRect(0.1, 0.2, 0.4, 0.5),
        NormRect(0.3, 0.2, 0.6, 0.5),
      ];
      final (more, moreGroups) =
          splitSeeds(covered, figure, [false, false, false]);
      expect([
        for (final (i, s) in more.indexed)
          if (moreGroups![i] == 0) s
      ], [
        (x: 35.0, y: 35.0)
      ]);
    });

    test('fewer than two figure findings: the centres', () {
      final figure = _box(NormRect(0.1, 0.1, 0.9, 0.9));
      final (seeds, groups) = splitSeeds(
          [NormRect(0.1, 0.1, 0.5, 0.9), NormRect(0.0, 0.7, 1.0, 1.0)],
          figure,
          [false, true]);
      expect(groups, isNull);
      expect(seeds, [(x: 30.0, y: 50.0), (x: 50.0, y: 85.0)]);
    });

    test('a split part covering only a sliver of its finding: cut in the box',
        () async {
      // Anna's whole box and only a thin line through Bella's.
      final merged = _box(NormRect(0.1, 0.1, 0.3, 0.6))
          .union(_box(NormRect(0.3, 0.34, 0.6, 0.36)));
      final findings = [
        _finding(NormRect(0.1, 0.1, 0.3, 0.6), name: 'Anna'),
        _finding(NormRect(0.3, 0.1, 0.6, 0.6), name: 'Bella'),
      ];
      final cutter = _FakeCutter();
      final result = await assistCut([_figure(0, merged)], findings, [0, 1],
          image: _image, cutter: cutter);
      expect(cutter.separated, hasLength(1));
      final bella = result.singleWhere((f) => f.ai?.finding == 1);
      expect(bella.foundByAi, isTrue);
      expect(cutter.cutBoxes, [findings[1].box], reason: 'cut in its box');
      expect(bella.mask.bounds!.width, greaterThan(20),
          reason: 'not the sliver');
      expect(result.where((f) => f.ai?.finding == 0).single.name, 'Anna');
    });
  });
}
