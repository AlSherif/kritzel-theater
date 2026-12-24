// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';

import 'story_fixtures.dart';

/// Each storage format schema must agree with the codec on its version's fixtures (ADR-0003: the
/// schema is the fixture reference).
void main() {
  JsonSchema load(int version) => JsonSchema.create(jsonDecode(File(
          'lib/features/stories/library/data/schema/story.v$version.schema.json')
      .readAsStringSync()) as Object);

  group('version 6', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(6));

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

    test('a version 5 fixture is not a version 6 document', () {
      expect(schema.validate(good('every_feature_v5.json', version: 5)).isValid,
          isFalse);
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

    test('a newer document is not a version 6 document', () {
      expect(schema.validate(good(newerFixture)).isValid, isFalse);
    });
  });

  group('version 5', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(5));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in v5GoodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name, version: 5));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    test('the fixture a version 4 app must open is valid', () {
      final result = schema.validate(newerForV4('sample_show.json'));
      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    });

    for (final name in v5BadFixtures.keys) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name, version: 5)).isValid, isFalse);
      });
    }

    test('a version 4 fixture is not a version 5 document', () {
      expect(schema.validate(good('full.json', version: 4)).isValid, isFalse);
    });

    test('a version 6 fixture is not a version 5 document', () {
      expect(schema.validate(good('full.json')).isValid, isFalse);
    });
  });

  group('version 4', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(4));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in v4GoodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name, version: 4));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    for (final name in [...v4BadFixtures.keys, 'unknown_effect_kind.json']) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name, version: 4)).isValid, isFalse);
      });
    }

    test('a version 3 fixture is not a version 4 document', () {
      expect(schema.validate(good('full.json', version: 3)).isValid, isFalse);
    });

    test('a version 5 fixture is not a version 4 document', () {
      expect(schema.validate(good('full.json', version: 5)).isValid, isFalse);
    });
  });

  group('version 3', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(3));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in v3GoodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name, version: 3));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    for (final name in v3BadFixtures.keys) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name, version: 3)).isValid, isFalse);
      });
    }

    test('a version 2 fixture is not a version 3 document', () {
      expect(schema.validate(good('full.json', version: 2)).isValid, isFalse);
    });
  });

  group('version 2', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(2));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in v2GoodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name, version: 2));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    for (final name in v2BadFixtures.keys) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name, version: 2)).isValid, isFalse);
      });
    }

    test('a version 1 fixture is not a version 2 document', () {
      expect(schema.validate(good('full.json', version: 1)).isValid, isFalse);
    });
  });

  group('version 1', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(1));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in v1GoodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name, version: 1));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    for (final name in v1BadFixtures.keys) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name, version: 1)).isValid, isFalse);
      });
    }
  });
}
