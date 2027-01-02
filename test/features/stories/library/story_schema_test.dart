// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';

import 'story_fixtures.dart';

/// The storage format's schema must agree with the codec on the fixtures (ADR-0003: the schema is
/// the fixture reference). Until the public release only the current version has one.
void main() {
  JsonSchema load(int version) => JsonSchema.create(jsonDecode(File(
          'lib/features/stories/library/data/schema/story.v$version.schema.json')
      .readAsStringSync()) as Object);

  group('version 8', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(8));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in goodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    // A number too big for a double reads as infinity: JSON Schema can't tell it (the reader
    // rejects it).
    for (final name
        in badFixtures.keys.where((n) => n != 'non_finite_setting.json')) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name)).isValid, isFalse);
      });
    }

    test('the encoded Dart-built story is valid', () {
      final json = jsonDecode(jsonEncode(encodeStory(everyTypeStory())));
      final result = schema.validate(json);
      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    });

    test('a step with a known type must have its keys; an unknown type is kept',
        () {
      final json = good('minimal.json') as Map<String, Object?>;
      final script =
          ((json['story'] as Map)['content'] as Map)['script'] as Map;
      final timeline = (script['scenes'] as List).first['timeline'] as List;
      timeline.add({'type': 'dance'});
      expect(schema.validate(json).isValid, isTrue);
      timeline.add({'type': 'glow'});
      expect(schema.validate(json).isValid, isFalse);
    });

    test(
        'a closed value of a change or look is kept; a malformed look id is not',
        () {
      final json = good('minimal.json') as Map<String, Object?>;
      final script =
          ((json['story'] as Map)['content'] as Map)['script'] as Map;
      (script['opening'] as Map)['kind'] = 'swirl';
      expect(schema.validate(json).isValid, isTrue);
      (script['look'] as Map)['mood'] = 'Not an id';
      expect(schema.validate(json).isValid, isFalse);
    });

    test('the brief needs its two v7 keys; an unknown one is kept', () {
      final json = good('every_feature_v8.json') as Map<String, Object?>;
      final brief = (json['story'] as Map)['brief'] as Map;
      brief['understudies'] = ['f-owl'];
      expect(schema.validate(json).isValid, isTrue);
      brief.remove('everyonePlays');
      expect(schema.validate(json).isValid, isFalse);
    });

    test('an own line needs its speaker; an unknown kind of speaker is kept',
        () {
      final json = good('every_feature_v8.json') as Map<String, Object?>;
      final lines =
          ((json['story'] as Map)['brief'] as Map)['ownLines'] as List;
      lines.add({
        'speaker': {'kind': 'together', 'loud': true},
        'text': 'Hooray!',
        'mood': 'shy',
      });
      expect(schema.validate(json).isValid, isTrue);
      lines.add({'text': 'Nobody says this.'});
      expect(schema.validate(json).isValid, isFalse);
    });

    test(
        'a malformed effect id or setting is not; an unknown well-formed one is',
        () {
      final json = good('minimal.json') as Map<String, Object?>;
      final script =
          ((json['story'] as Map)['content'] as Map)['script'] as Map;
      final timeline = (script['scenes'] as List).first['timeline'] as List;
      final effect = <String, Object?>{
        'type': 'stageEffect',
        'effect': 'weather:storm:sandstorm:far',
        'target': null,
        'strength': 0.6,
        'colour': null,
        'at': null,
        'direction': null,
        'durationMs': null,
        'variant': null,
        'source': {'type': 'ambient', 'id': 'scene'},
        'settings': {'glitter': 'lots', 'size': 2},
      };
      timeline.add(effect);
      expect(schema.validate(json).isValid, isTrue);
      effect['effect'] = 'Weather:Storm';
      expect(schema.validate(json).isValid, isFalse);
      effect['effect'] = 'weather';
      effect['settings'] = {'Bad Name': 1};
      expect(schema.validate(json).isValid, isFalse);
    });

    test('a newer document is not a version 8 document', () {
      expect(schema.validate(good(newerFixture)).isValid, isFalse);
    });
  });
}
