// SPDX-License-Identifier: AGPL-3.0-or-later

// The stage set draft rules as pure functions (review A9, plan stories-parts T4).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_drafts.dart';

void main() {
  group('draftHintOf', () {
    test('an image not analysed gets no hint', () {
      expect(
          draftHintOf<String>(
              analysed: false,
              cutOuts: [(id: 'a', fixed: false)],
              title: 'Room',
              setting: 'a room'),
          isNull);
    });

    test('an analysed image takes out its movable figures and actors', () {
      final hint = draftHintOf<String>(
          analysed: true,
          cutOuts: [
            (id: 'fox', fixed: false),
            (id: 'tree', fixed: true),
            (id: 'ball', fixed: false),
          ],
          title: 'Forest',
          setting: 'a dark forest')!;
      expect(hint.takenOut, {'fox', 'ball'});
      expect(hint.title, 'Forest');
      expect(hint.setting, 'a dark forest');
    });

    test('an analysed image without cut-outs or texts still gets a hint', () {
      final hint = draftHintOf<String>(analysed: true, cutOuts: const [])!;
      expect(hint.takenOut, isEmpty);
      expect(hint.title, isNull);
      expect(hint.setting, isNull);
    });
  });

  group('draftRun', () {
    final images = [for (var i = 1; i <= 8; i++) 'image $i'];

    test('one stage set takes at most six images and says so', () {
      final (:run, :capped) = draftRun(images, onePerPhoto: false);
      expect(run, images.take(StageSetLimits.maxScreens));
      expect(run, hasLength(6));
      expect(capped, isTrue);
    });

    test('one stage set per photo takes every image', () {
      final (:run, :capped) = draftRun(images, onePerPhoto: true);
      expect(run, images);
      expect(capped, isFalse);
    });

    test('up to six images are all taken', () {
      final (:run, :capped) =
          draftRun(images.take(6).toList(), onePerPhoto: false);
      expect(run, hasLength(6));
      expect(capped, isFalse);
    });
  });

  test('the first hinted title and setting win, each on its own', () {
    DraftHint<String> hint({String? title, String? setting}) =>
        (takenOut: const {}, title: title, setting: setting);
    expect(
        draftTitleAndSetting([
          null,
          hint(setting: 'outside'),
          hint(title: 'Sunny day', setting: 'a meadow'),
          hint(title: 'Rain'),
        ]),
        (title: 'Sunny day', setting: 'outside'));
    expect(draftTitleAndSetting<String>([null, hint()]),
        (title: null, setting: null));
  });
}
