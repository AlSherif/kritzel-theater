// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'web_stage_bundle.dart';

/// The publish build's hard line (plan web-stage-spike, Decision 9): it takes only a story of
/// the five-way page on a made-up drawing, valid, decoding, passing the script rules and naming
/// only that drawing's figures and screens; anything else fails the build. Run in
/// `flutter test` on a committed made-up story.
void main() {
  final story = jsonDecode(
      File('test/eval/web_stage/fixtures/knights-dry-run.story.json')
          .readAsStringSync()) as Map<String, Object?>;
  const id = 'writers-X.s1~little-tone-funny';
  final fiveWay = {id: (input: 'little-tone-funny', letter: 'C')};
  Map<String, Object?> record(
          {String input = 'knights-and-dragon-sideways',
          bool valid = true,
          Object? withStory}) =>
      {
        'input': input,
        'language': 'de',
        'valid': valid,
        'story': withStory ?? story,
      };
  final madeUp = madeUpDrawings();

  test('the made-up set is the committed photos', () {
    expect(madeUp, contains('knights-and-dragon-sideways'));
    expect(madeUp, contains('night-camp-with-moon'));
    expect(madeUp.length, greaterThanOrEqualTo(17));
  });

  test('takes a valid story of the five-way page on a made-up drawing', () {
    expect(checkedForPublish(id, record(), fiveWay, madeUp).id.value,
        'web-stage-dry-run');
  });

  test('refuses a story on a drawing outside the made-up set', () {
    expect(
        () => checkedForPublish(
            id, record(input: 'cat-by-tree-sideways'), fiveWay, madeUp),
        throwsA(isA<PublishRefused>().having(
            (e) => e.reason, 'reason', contains('not a made-up drawing'))));
  });

  test('refuses a story whose figures are of another drawing', () {
    final moved = jsonDecode(jsonEncode(story)
        .replaceAll('knights-and-dragon-sideways/3', 'family-on-meadow/1'));
    expect(
        () => checkedForPublish(id, record(withStory: moved), fiveWay, madeUp),
        throwsA(isA<PublishRefused>().having((e) => e.reason, 'reason',
            contains('"family-on-meadow/1" is not of its drawing'))));
  });

  test('refuses a story not on the five-way page, an invalid or broken one',
      () {
    expect(
        () =>
            checkedForPublish('writers-X.s2~other', record(), fiveWay, madeUp),
        throwsA(isA<PublishRefused>()));
    expect(() => checkedForPublish(id, record(valid: false), fiveWay, madeUp),
        throwsA(isA<PublishRefused>()));
    expect(
        () => checkedForPublish(
            id, record(withStory: {'format': 'nope'}), fiveWay, madeUp),
        throwsA(isA<PublishRefused>()));
  });
}
