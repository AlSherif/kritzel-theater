// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/data/story_format_json.dart'
    show storyFormatVersion;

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

  test('reads a run\'s format 6 or 7 story as format 8, and no older one', () {
    // `asCurrentStoryFormat` knows only the steps from 6 and 7 to 8.
    expect(storyFormatVersion, 8);
    final old = {
      ...story,
      'version': 6,
      'story': {
        ...(story['story']! as Map<String, Object?>),
        'brief': {
          'figures': <String>[],
          'ownLines': ['Mia: Hello.', 'The end.'],
        },
      },
    };
    final read = asCurrentStoryFormat(old)! as Map<String, Object?>;
    expect(read['version'], 8);
    expect((read['story']! as Map)['brief'], {
      'everyonePlays': false,
      'leftOut': <String>[],
      'figures': <String>[],
      'ownLines': [
        {
          'speaker': {
            'kind': 'figure',
            'figures': [
              {'name': 'Mia', 'ref': null},
            ],
          },
          'text': 'Hello.',
        },
        {
          'speaker': {'kind': 'narrator', 'figures': <Object?>[]},
          'text': 'The end.',
        },
      ],
    });
    for (final version in const [6, 7]) {
      expect(
          checkedForPublish(
                  id,
                  record(withStory: {...story, 'version': version}),
                  fiveWay,
                  madeUp)
              .id
              .value,
          'web-stage-dry-run',
          reason: 'format $version');
    }
    final older = {...story, 'version': 5};
    expect(asCurrentStoryFormat(older), same(older));
    expect(
        () => checkedForPublish(id, record(withStory: older), fiveWay, madeUp),
        throwsA(isA<PublishRefused>()));
  });

  test('refuses a story on a drawing outside the made-up set', () {
    expect(
        () => checkedForPublish(
            id, record(input: 'a-drawing-not-made-up'), fiveWay, madeUp),
        throwsA(isA<PublishRefused>().having(
            (e) => e.reason, 'reason', contains('not a made-up drawing'))));
  });

  test('refuses a story whose figures are of another drawing', () {
    final moved = jsonDecode(jsonEncode(story)
        .replaceAll('knights-and-dragon-sideways/3', 'another-drawing/1'));
    expect(
        () => checkedForPublish(id, record(withStory: moved), fiveWay, madeUp),
        throwsA(isA<PublishRefused>().having((e) => e.reason, 'reason',
            contains('"another-drawing/1" is not of its drawing'))));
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
