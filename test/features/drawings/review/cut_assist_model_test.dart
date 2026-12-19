// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/ids.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_assist.dart';
import 'package:kritzel_theater/features/drawings/review/domain/cut_repair.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';

import '../../../support/masks.dart';

// The cut assist with the on-device model and the model-free repair (plan cut-out-fix).

const _size = 100;
final _image = ReviewImage(width: _size, height: _size, bytes: Uint8List(0));

Mask _box(NormRect r) {
  final b = r.toPixels(_size, _size);
  return rect(_size, _size, b.x, b.y, b.x + b.width, b.y + b.height);
}

/// Cuts a box as the box itself; the image operations change nothing (they are OpenCV's and
/// tested with it in opencv_figure_cutter_test.dart).
final class _Cutter implements FigureCutter {
  final cutBoxes = <NormRect>[];
  final grown = <List<Mask?>>[];

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async {
    cutBoxes.add(box);
    return _box(box);
  }

  @override
  Future<List<Mask?>> growWithInk(
      ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async {
    grown.add(masks);
    return masks;
  }

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      masks;

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async => masks;

  @override
  Future<List<Mask>> separate(
          ReviewImage image, Mask figure, List<MaskPoint> seeds,
          {List<int>? groups}) async =>
      [figure];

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
}

/// Serves [masks] per box (null: nothing), or fails, or never answers.
final class _Model implements FigureModel {
  _Model(this.masks,
      {this.isAvailable = true,
      this.fails = false,
      this.hangs = false,
      this.checkHangs = false});

  final Map<NormRect, Mask?> masks;
  final bool isAvailable, fails, hangs, checkHangs;
  final asked = <List<NormRect>>[];
  bool Function()? cancelled;

  @override
  Future<bool> available() async {
    if (checkHangs) return Completer<bool>().future;
    return isAvailable;
  }

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) {
    asked.add(boxes);
    this.cancelled = cancelled;
    if (fails) return Future.error(StateError('model failed'));
    if (hangs) return Completer<List<Mask?>>().future;
    return Future.value([for (final b in boxes) masks[b]]);
  }
}

FigureFinding _finding(NormRect box, String name,
        {DefaultRole role = DefaultRole.actor}) =>
    FigureFinding(box: box, name: name, role: role);

void main() {
  final owlBox = NormRect(0.1, 0.1, 0.7, 0.9);
  final heartBox = NormRect(0.2, 0.2, 0.35, 0.35);
  final sunBox = NormRect(0.8, 0.0, 0.98, 0.15);
  // The local search found the owl with its heart as one figure, and the sun on its own.
  final owlWithHeart = _box(NormRect(0.15, 0.15, 0.65, 0.85));
  final sun = _box(sunBox);
  List<ReviewFigure> local() => [
        ReviewFigure.suggested(0, owlWithHeart),
        ReviewFigure.suggested(1, sun),
      ];
  final findings = [
    _finding(owlBox, 'Eule'),
    _finding(heartBox, 'Herz'),
  ];

  group('with the model', () {
    test(
        'each finding is cut by the model; a pixel in two masks goes to the '
        'smaller box; the local figures lose the findings\' pixels', () async {
      final model = _Model({
        // The model's owl holds the heart; the heart's mask is the heart.
        owlBox: _box(NormRect(0.15, 0.15, 0.65, 0.85)),
        heartBox: _box(NormRect(0.22, 0.22, 0.33, 0.33)),
      });
      final cutter = _Cutter();
      final result = await assistCut(local(), findings, [0, 1],
          image: _image, cutter: cutter, model: model);

      expect(model.asked, [
        [owlBox, heartBox]
      ]);
      expect(cutter.grown, hasLength(1), reason: 'every mask grown with ink');
      expect(cutter.cutBoxes, isEmpty);
      ReviewFigure of(int finding) =>
          result.singleWhere((f) => f.ai?.finding == finding);
      expect(of(0).name, 'Eule');
      expect(of(1).name, 'Herz');
      expect(of(0).foundByAi && of(1).foundByAi, isTrue);
      expect(of(0).mask.overlap(of(1).mask), 0);
      expect(of(1).mask.isSet(27, 27), isTrue,
          reason: 'the heart is the heart\'s');
      expect(of(0).mask.isSet(27, 27), isFalse);
      // The owl-with-heart figure is all taken: gone; the sun stays as it was.
      expect(result.where((f) => f.key == 0), isEmpty);
      expect(result.singleWhere((f) => f.key == 1).mask, same(sun));
      expect(result, hasLength(3));
      expect({for (final f in result) f.key}, hasLength(3));
    });

    test(
        'a rest of a local figure stays a figure without a finding; a sliver '
        'along the edge does not', () async {
      final wide = _box(NormRect(0.1, 0.1, 0.9, 0.9));
      final result = await assistCut([
        ReviewFigure.suggested(0, wide),
        // One pixel wider than the owl on the right: a sliver.
        ReviewFigure.suggested(1, _box(NormRect(0.15, 0.95, 0.66, 1.0))),
      ], [
        _finding(owlBox, 'Eule')
      ], [
        0
      ],
          image: _image,
          cutter: _Cutter(),
          model: _Model({
            owlBox: _box(owlBox),
          }));
      final rest = result.singleWhere((f) => f.key == 0);
      expect(rest.ai, isNull);
      expect(rest.mask.isSet(80, 50), isTrue);
      expect(rest.mask.isSet(50, 50), isFalse);
      expect(result.singleWhere((f) => f.key == 1).mask.area, 5 * 51,
          reason: 'untouched figures stay as they are');

      final sliver = await assistCut([
        ReviewFigure.suggested(0, _box(NormRect(0.1, 0.1, 0.71, 0.9))),
      ], [
        _finding(owlBox, 'Eule')
      ], [
        0
      ],
          image: _image,
          cutter: _Cutter(),
          model: _Model({
            owlBox: _box(owlBox),
          }));
      expect(sliver, hasLength(1));
      expect(sliver.single.ai?.finding, 0);
    });

    test(
        'a finding the model gives nothing for is cut in its box; a mask that '
        'is a saved figure shown besides is left out', () async {
      final cutter = _Cutter();
      final result = await assistCut(
          local(),
          [...findings, _finding(sunBox, 'Sonne', role: DefaultRole.fixed)],
          [0, 1, 2],
          image: _image,
          cutter: cutter,
          others: [
            ReviewFigure(
                key: 7,
                savedId: FigureId('saved'),
                mask: _box(heartBox),
                defaultRole: DefaultRole.actor),
          ],
          model: _Model({
            owlBox: _box(NormRect(0.15, 0.15, 0.65, 0.85)),
            heartBox: _box(heartBox),
            sunBox: null,
          }));
      expect(cutter.cutBoxes, [sunBox]);
      expect(result.where((f) => f.ai?.finding == 1), isEmpty,
          reason: 'the heart is the saved figure');
      expect(result.singleWhere((f) => f.ai?.finding == 2).name, 'Sonne');
      expect(result.singleWhere((f) => f.ai?.finding == 0).key, greaterThan(7),
          reason: 'keys follow the figures shown besides');
    });

    test(
        'a background finding on a background element takes no part and '
        'names it as without the model', () async {
      final ground = _box(NormRect(0.0, 0.8, 1.0, 1.0));
      final model = _Model({sunBox: _box(sunBox)});
      final result = await assistCut([
        ReviewFigure(key: 0, mask: ground, defaultRole: DefaultRole.fixed),
      ], [
        _finding(NormRect(0.4, 0.85, 0.6, 0.95), 'Wiese',
            role: DefaultRole.fixed),
        _finding(sunBox, 'Sonne', role: DefaultRole.movable),
      ], [
        0,
        1
      ], image: _image, cutter: _Cutter(), model: model);
      expect(model.asked, [
        [sunBox]
      ]);
      final meadow = result.singleWhere((f) => f.key == 0);
      expect(meadow.mask, same(ground));
      expect(meadow.name, 'Wiese');
      expect(meadow.ai?.finding, 0);
      expect(result.singleWhere((f) => f.ai?.finding == 1).name, 'Sonne');
    });
  });

  group('without the model: the boxes cut, then the repair', () {
    Future<List<ReviewFigure>> plain() =>
        assistCut(local(), findings, [0, 1], image: _image, cutter: _Cutter());

    String describe(List<ReviewFigure> figures) => [
          for (final f in figures)
            '${f.key} ${f.ai?.finding} ${f.name} ${f.mask.area} ${f.mask.bounds}'
        ].join('\n');

    for (final (label, model) in [
      ('not in the build', _Model({}, isAvailable: false)),
      ('failing', _Model({}, fails: true)),
      ('timed out', _Model({}, hangs: true)),
      ('giving the wrong number of masks', _WrongCount()),
    ]) {
      test('a model $label: as without one', () async {
        final result = await assistCut(local(), findings, [0, 1],
            image: _image,
            cutter: _Cutter(),
            model: model,
            modelTimeout: const Duration(milliseconds: 50));
        expect(describe(result), describe(await plain()));
        if (model is _Model && !model.isAvailable) {
          expect(model.asked, isEmpty);
        }
      });
    }

    test('a timed-out model run is told to stop', () async {
      final model = _Model({}, hangs: true);
      await assistCut(local(), findings, [0, 1],
          image: _image,
          cutter: _Cutter(),
          model: model,
          modelTimeout: const Duration(milliseconds: 50));
      expect(model.cancelled!(), isTrue);
    });

    test('a model whose check takes too long: as without one', () async {
      final model = _Model({}, checkHangs: true);
      final result = await assistCut(local(), findings, [0, 1],
          image: _image,
          cutter: _Cutter(),
          model: model,
          modelTimeout: const Duration(milliseconds: 50));
      expect(describe(result), describe(await plain()));
      expect(model.asked, isEmpty);
    });

    test('noFigureModel is never available', () async {
      expect(await noFigureModel.available(), isFalse);
      expect(() => noFigureModel.cutBoxes(_image, [owlBox]), throwsStateError);
    });

    test(
        'a leftover mostly in a finding\'s grown box joins its figure and '
        'leaves the leftovers; one holding another finding\'s centre does not',
        () async {
      // The princess's top was matched to her finding; her skirt is a leftover inside her box.
      final top = _box(NormRect(0.5, 0.2, 0.7, 0.5));
      final skirt = _box(NormRect(0.52, 0.5, 0.7, 0.9));
      // A ball lies in her box too, but it is its own finding (its centre).
      final ball = _box(NormRect(0.62, 0.92, 0.68, 0.98));
      final princessBox = NormRect(0.5, 0.2, 0.7, 0.98);
      final named = [
        _finding(princessBox, 'Prinzessin'),
        _finding(NormRect(0.62, 0.92, 0.68, 0.98), 'Ball'),
      ];
      final figures = [
        ReviewFigure.suggested(0, top),
        ReviewFigure.suggested(1, skirt),
        ReviewFigure.suggested(2, ball),
      ];
      final unrepaired = await assistCut(figures, named, [0, 1],
          image: _image, cutter: _Cutter(), join: false, repair: false);
      expect(unrepaired.where((f) => f.ai == null), isNotEmpty,
          reason: 'without the repair the skirt stays a leftover');

      final result = await assistCut(figures, named, [0, 1],
          image: _image, cutter: _Cutter(), join: false);
      final princess = result.singleWhere((f) => f.name == 'Prinzessin');
      // The finding matched one piece; the other, inside its box, joined it.
      expect(princess.mask.isSet(60, 70) && princess.mask.isSet(60, 30), isTrue,
          reason: 'top and skirt are one figure');
      expect(princess.mask.isSet(65, 95), isFalse, reason: 'the ball did not');
      expect(result.singleWhere((f) => f.name == 'Ball').mask.isSet(65, 95),
          isTrue);
      expect(result.where((f) => f.ai == null), isEmpty,
          reason: 'the joined piece is no leftover any more');
      for (final a in result) {
        for (final b in result) {
          if (!identical(a, b)) expect(a.mask.overlap(b.mask), 0);
        }
      }
    });
  });

  test(
      'without the model, a leftover in several findings\' boxes joins only '
      'the smallest', () async {
    // The owl's figure and the heart's were matched; a piece of the heart is a leftover lying
    // in both boxes.
    final owl = ReviewFigure.suggested(0, _box(NormRect(0.1, 0.4, 0.7, 0.9)));
    final heart =
        ReviewFigure.suggested(1, _box(NormRect(0.2, 0.2, 0.3, 0.35)));
    final piece =
        ReviewFigure.suggested(2, _box(NormRect(0.3, 0.2, 0.34, 0.3)));
    final result = await assistCut([
      owl,
      heart,
      piece
    ], [
      _finding(owlBox, 'Eule'),
      _finding(NormRect(0.2, 0.2, 0.35, 0.35), 'Herz',
          role: DefaultRole.movable),
    ], [
      0,
      1
    ], image: _image, cutter: _Cutter(), join: false);
    expect(
        result.singleWhere((f) => f.name == 'Herz').mask.isSet(32, 25), isTrue);
    expect(result.singleWhere((f) => f.name == 'Eule').mask.isSet(32, 25),
        isFalse);
  });

  group('the rules', () {
    test('arbitrateFindings: the box alone, else the smaller box', () {
      final big = NormRect(0.0, 0.0, 0.6, 0.6);
      final small = NormRect(0.2, 0.2, 0.4, 0.4);
      final right = NormRect(0.5, 0.0, 1.0, 0.6);
      final masks = arbitrateFindings([
        _box(NormRect(0.0, 0.0, 0.7, 0.6)),
        _box(NormRect(0.2, 0.2, 0.4, 0.4)),
        _box(NormRect(0.55, 0.0, 1.0, 0.6)),
        null,
      ], [
        big,
        small,
        right,
        NormRect(0.0, 0.0, 1.0, 1.0)
      ]);
      expect(masks[3], isNull);
      // In both the big and the small box: the small one's.
      expect(masks[1]!.isSet(30, 30), isTrue);
      expect(masks[0]!.isSet(30, 30), isFalse);
      // At x = 0.65 only the right box holds it.
      expect(masks[2]!.isSet(65, 30), isTrue);
      expect(masks[0]!.isSet(65, 30), isFalse);
      // At x = 0.57 both boxes hold it: the right box is smaller (0.3 < 0.36).
      expect(masks[2]!.isSet(57, 30), isTrue);
      expect(masks[0]!.isSet(57, 30), isFalse);
      expect(masks[0]!.isSet(10, 10), isTrue);
    });

    test(
        'boxesArbitrate: another actor\'s box takes what lies only there; '
        'pieces in this box only that touch the figure join', () {
      final own = NormRect(0.1, 0.1, 0.5, 0.9).toPixels(_size, _size);
      final neighbour = NormRect(0.45, 0.1, 0.9, 0.9).toPixels(_size, _size);
      final figure = _box(NormRect(0.2, 0.2, 0.6, 0.6));
      final donor = _box(NormRect(0.12, 0.6, 0.3, 0.8));
      final far = _box(NormRect(0.12, 0.85, 0.15, 0.88));
      final everything = figure.union(donor).union(far);
      final out = boxesArbitrate(figure, own, [neighbour], everything);
      expect(out.isSet(55, 40), isFalse, reason: 'outside its box, in theirs');
      expect(out.isSet(47, 40), isTrue, reason: 'in both boxes: kept');
      expect(out.isSet(20, 70), isTrue, reason: 'a touching piece joins');
      expect(out.isSet(13, 86), isFalse, reason: 'a far piece does not');
    });

    test('dilatedSquare grows by r in each direction', () {
      final m = dilatedSquare(_box(NormRect(0.5, 0.5, 0.51, 0.51)), 2);
      expect(m.bounds!.x, 48);
      expect(m.bounds!.width, 5);
      expect(m.area, 25);
    });
  });
}

/// Answers with one mask too few.
final class _WrongCount implements FigureModel {
  @override
  Future<bool> available() async => true;

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
          {bool Function()? cancelled}) async =>
      [for (final _ in boxes.skip(1)) null];
}
