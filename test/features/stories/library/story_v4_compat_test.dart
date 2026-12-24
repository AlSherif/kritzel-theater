// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';

import 'story_fixtures.dart';
import 'v4_reader.dart';

/// Decision 11 of plan script-format-v5 (isaqb finding F1): an app of format v4 opens a v5
/// story as far as it understands it (ADR-0026, rule 2). Read with the v4 rules frozen in
/// `v4_reader.dart`.
void main() {
  final v5Documents = {
    for (final name in v5GoodFixtures) 'good/$name': good(name, version: 5),
    for (final name in Directory('test/fixtures/stories/v5/newer_for_v4')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.json')))
      'newer_for_v4/$name': newerForV4(name),
  };

  test('the fixtures a v4 app must open are there', () {
    expect(v5Documents.keys, contains('newer_for_v4/sample_show.json'));
    expect(v5Documents.keys, contains('good/every_feature_v5.json'));
  });

  for (final MapEntry(key: name, value: json) in v5Documents.entries) {
    group(name, () {
      test('opens in a v4 app and is written back byte-equal', () {
        final read = readAsV4(json);
        expect(jsonEncode(read.written), jsonEncode(json));
      });

      test('a v4 app plays every scene change as a fade of its pace', () {
        final read = readAsV4(json);
        for (final (type, ms) in read.transitions) {
          expect(type, isIn(['cut', 'fade', 'pan']), reason: 'never a curtain');
          if (type == 'fade') expect(ms, isIn([600, 1100, 1800]));
        }
      });

      test('the codec reads it (migrated to version 6)', () {
        expect(encodeStory(decodeStory(json))['version'], 6);
      });
    });
  }

  test('every v5 change, look and step reaches a v4 app as extras or opaque',
      () {
    final json =
        good('every_feature_v5.json', version: 5) as Map<String, Object?>;
    final read = readAsV4(json);
    final story = read.written['story'] as Map<String, Object?>;
    expect(story['audience'], 'family');
    final script = (story['content'] as Map)['script'] as Map<String, Object?>;
    expect(script.keys.toList().sublist(4), ['look', 'opening', 'closing']);
    final scenes = (script['scenes'] as List).cast<Map<String, Object?>>();
    expect(scenes.first['look'], isA<Map<String, Object?>>());
    // The changes: a fade of the pace's length with the change kept beside it.
    expect(read.transitions, [
      ('cut', null),
      ('fade', 1800),
      ('fade', 1100),
      ('pan', 1800),
    ]);
    expect((scenes[1]['transition'] as Map)['change'],
        containsPair('kind', 'crossFade'));
    // Thunder, the rainbow and every lighting step are opaque in a v4 app; a variant on a
    // known stage effect is an extra.
    final types = [for (final step in read.opaque) step['type']];
    expect(types.where((t) => t == 'stageEffect'), hasLength(2));
    expect(types.where((t) => t == 'stageEffectEnd'), hasLength(1));
    expect(
        types.toSet(),
        containsAll([
          'look',
          'glow',
          'focus',
          'light',
          'particles',
          'wash',
          'lightingEnd',
        ]));
  });

  test('a v4 app refuses what it cannot open, as a newer version', () {
    final json =
        jsonDecode(jsonEncode(good('minimal.json'))) as Map<String, Object?>;
    final scene = ((((json['story'] as Map)['content'] as Map)['script']
            as Map)['scenes'] as List)
        .first as Map<String, Object?>;
    scene['transition'] = {'type': 'change'};
    expect(
        () => readAsV4(json),
        throwsA(isA<StoryFormatException>()
            .having(
                (e) => e.problem, 'problem', StoryFormatProblem.newerVersion)
            .having((e) => e.path, 'path',
                r'$.story.content.script.scenes[0].transition.type')));
  });
}
