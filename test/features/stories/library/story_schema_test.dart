// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';

import 'story_fixtures.dart';

/// The storage format v1 schema must agree with the codec on every fixture (ADR-0003: the schema
/// is the fixture reference).
void main() {
  late JsonSchema schema;

  setUpAll(() {
    final source =
        File('lib/features/stories/library/data/schema/story.v1.schema.json')
            .readAsStringSync();
    schema = JsonSchema.create(jsonDecode(source) as Object);
  });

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
}
