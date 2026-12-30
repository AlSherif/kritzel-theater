// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/image_check/image_check.dart';

/// A scorer that gives the scores of [byPicture] (by the picture's first byte).
final class _FakeScorer implements PictureScorer {
  _FakeScorer(this.byPicture, {this.isAvailable = true});

  final Map<int, double?> byPicture;
  final bool isAvailable;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<List<double?>> scores(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress}) async {
    final out = <double?>[];
    for (final (i, p) in pictures.indexed) {
      if (cancelled?.call() ?? false) throw StateError('cancelled');
      out.add(byPicture[p.first]);
      onProgress?.call(i + 1);
    }
    return out;
  }
}

/// A checker that gives [findings] (by the picture's first byte) or throws.
final class _FakeChecker implements PictureChecker {
  _FakeChecker(this.findings, {this.isAvailable = true, this.fails = false});

  final Map<int, PictureFinding> findings;
  final bool isAvailable;
  final bool fails;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<List<PictureFinding>> check(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress}) async {
    if (fails) throw StateError('model failure');
    return [
      for (final p in pictures) findings[p.first] ?? PictureFinding.clear,
    ];
  }
}

PictureToCheck _picture(int n) =>
    PictureToCheck('p$n', Uint8List.fromList([n]));

void main() {
  group('ScoreChecker', () {
    test('flags at 0.8 and above, not below; null and NaN are not checked',
        () async {
      final checker = ScoreChecker(_FakeScorer(
          {1: 0.7999, 2: 0.8, 3: 1.0, 4: null, 5: double.nan, 6: 0.0}));
      final findings = await checker.check([
        for (var i = 1; i <= 6; i++) Uint8List.fromList([i]),
      ]);
      expect(findings, [
        PictureFinding.clear,
        PictureFinding.flagged,
        PictureFinding.flagged,
        PictureFinding.notChecked,
        PictureFinding.notChecked,
        PictureFinding.clear,
      ]);
    });

    test('the threshold is 0.8 by default and can be set', () async {
      expect(const ImageCheckRules().flagAt, 0.8);
      final zero = ScoreChecker(_FakeScorer({1: 0.0}),
          rules: const ImageCheckRules(flagAt: 0));
      expect(
          await zero.check([
            Uint8List.fromList([1])
          ]),
          [PictureFinding.flagged]);
    });

    test('is available when its scorer is', () async {
      expect(await ScoreChecker(_FakeScorer({})).available(), isTrue);
      expect(
          await ScoreChecker(_FakeScorer({}, isAvailable: false)).available(),
          isFalse);
    });
  });

  group('CheckPictures', () {
    test('an empty list is clear', () async {
      expect(await CheckPictures([noPictureChecker])([]), isA<PicturesClear>());
      expect(await CheckPictures(const [])([]), isA<PicturesClear>());
    });

    test('clear when every picture is checked and none flagged', () async {
      final check = CheckPictures([
        ScoreChecker(_FakeScorer({1: 0.1, 2: 0.6}))
      ]);
      expect(await check([_picture(1), _picture(2)]), isA<PicturesClear>());
    });

    test('flagged pictures by id, in order', () async {
      final check = CheckPictures([
        ScoreChecker(_FakeScorer({1: 0.9, 2: 0.1, 3: 0.95}))
      ]);
      final outcome = await check([_picture(1), _picture(2), _picture(3)]);
      expect((outcome as PicturesFlagged).ids, ['p1', 'p3']);
    });

    test('a flag wins over not checked', () async {
      final check = CheckPictures([
        ScoreChecker(_FakeScorer({1: null, 2: 0.9}))
      ]);
      final outcome = await check([_picture(1), _picture(2)]);
      expect((outcome as PicturesFlagged).ids, ['p2']);
    });

    test('not checked lists the unchecked pictures when none is flagged',
        () async {
      final check = CheckPictures([
        ScoreChecker(_FakeScorer({1: null, 2: 0.1}))
      ]);
      final outcome = await check([_picture(1), _picture(2)]);
      expect((outcome as PicturesNotChecked).ids, ['p1']);
    });

    test('no checker available: every picture is not checked', () async {
      for (final checkers in [
        <PictureChecker>[],
        [noPictureChecker],
        [
          ScoreChecker(_FakeScorer({1: 0.9}, isAvailable: false))
        ],
        [
          _FakeChecker({1: PictureFinding.flagged}, isAvailable: false)
        ],
      ]) {
        final outcome =
            await CheckPictures(checkers)([_picture(1), _picture(2)]);
        expect((outcome as PicturesNotChecked).ids, ['p1', 'p2']);
      }
    });

    test('two checkers: one flag is enough', () async {
      final check = CheckPictures([
        _FakeChecker({}),
        _FakeChecker({2: PictureFinding.flagged}),
      ]);
      final outcome = await check([_picture(1), _picture(2)]);
      expect((outcome as PicturesFlagged).ids, ['p2']);
    });

    test('two checkers: checked by one is checked', () async {
      final check = CheckPictures([
        _FakeChecker({1: PictureFinding.notChecked}),
        _FakeChecker({2: PictureFinding.notChecked}),
      ]);
      expect(await check([_picture(1), _picture(2)]), isA<PicturesClear>());
    });

    test('a failing checker leaves its pictures to the others', () async {
      final alone = CheckPictures([_FakeChecker({}, fails: true)]);
      expect(((await alone([_picture(1)])) as PicturesNotChecked).ids, ['p1']);
      final withOther =
          CheckPictures([_FakeChecker({}, fails: true), _FakeChecker({})]);
      expect(await withOther([_picture(1)]), isA<PicturesClear>());
    });

    test('200 pictures: none skipped, order and ids kept', () async {
      final scores = {for (var i = 0; i < 200; i++) i: i.isEven ? 0.9 : 0.1};
      final check = CheckPictures([ScoreChecker(_FakeScorer(scores))]);
      final pictures = [for (var i = 0; i < 200; i++) _picture(i)];
      final progress = <(int, int)>[];
      final outcome = await check(pictures,
          onProgress: (done, of) => progress.add((done, of)));
      expect((outcome as PicturesFlagged).ids,
          [for (var i = 0; i < 200; i += 2) 'p$i']);
      expect(progress.last, (200, 200));
    });

    test('a cancelled run throws', () async {
      var calls = 0;
      final check = CheckPictures([
        ScoreChecker(_FakeScorer({1: 0.1, 2: 0.1}))
      ]);
      await expectLater(
          check([_picture(1), _picture(2)], cancelled: () => ++calls > 2),
          throwsA(isA<CheckPicturesCancelled>()));
      await expectLater(check([_picture(1)], cancelled: () => true),
          throwsA(isA<CheckPicturesCancelled>()));
    });
  });

  group('decideShare', () {
    const clear = PicturesClear();
    const flagged = PicturesFlagged(['a']);
    const notChecked = PicturesNotChecked(['a']);

    test('every cell of the table', () {
      expect(decideShare(clear, ShareWay.export), ShareDecision.proceed);
      expect(decideShare(clear, ShareWay.upload), ShareDecision.proceed);
      expect(decideShare(flagged, ShareWay.export), ShareDecision.warn);
      expect(decideShare(flagged, ShareWay.upload), ShareDecision.block);
      expect(decideShare(notChecked, ShareWay.export),
          ShareDecision.proceedUnchecked);
      expect(decideShare(notChecked, ShareWay.upload), ShareDecision.block);
    });
  });
}
