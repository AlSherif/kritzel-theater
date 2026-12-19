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

  group('version 3', () {
    late JsonSchema schema;
    setUpAll(() => schema = load(3));

    test('the schema loads as draft 2020-12', () {
      expect(schema.schemaVersion, SchemaVersion.draft2020_12);
    });

    for (final name in goodFixtures) {
      test('good fixture $name is valid', () {
        final result = schema.validate(good(name));
        expect(result.isValid, isTrue, reason: result.errors.join('\n'));
      });
    }

    for (final name in badFixtures.keys) {
      test('bad fixture $name is invalid', () {
        expect(schema.validate(bad(name)).isValid, isFalse);
      });
    }

    test('the encoded Dart-built story is valid', () {
      final json = jsonDecode(jsonEncode(encodeStory(everyTypeStory())));
      final result = schema.validate(json);
      expect(result.isValid, isTrue, reason: result.errors.join('\n'));
    });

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
