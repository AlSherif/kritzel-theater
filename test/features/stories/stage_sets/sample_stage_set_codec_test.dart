// SPDX-License-Identifier: AGPL-3.0-or-later

// A sample stage set's JSON in the sample pack (plan sample-stories, Decision 3).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../../fixtures/samples/test_pack.dart';

void main() {
  test('round trip', () {
    final set = testSampleStageSet();
    final json = jsonDecode(jsonEncode(encodeSampleStageSet(set)));
    final read = decodeSampleStageSet(json, testStageSet);
    expect((read.id, read.title, read.setting, read.createdAt),
        (set.id, set.title, set.setting, set.createdAt));
    expect(read.screens.single.id, const ScreenId(testScreen));
    expect(jsonEncode(encodeSampleStageSet(read)), jsonEncode(json));
  });

  test('rejects what it can\'t read', () {
    final json = encodeSampleStageSet(testSampleStageSet());
    for (final bad in [
      {...json, 'format': 2},
      {...json, 'id': 'other'},
      {...json, 'extra': true},
      {...json}..remove('tags'),
      {...json, 'screensVersion': 9},
      {...json, 'screens': <Object?>[]},
      {...json, 'createdAt': 'soon'},
    ]) {
      expect(
          () => decodeSampleStageSet(jsonDecode(jsonEncode(bad)), testStageSet),
          throwsFormatException,
          reason: '$bad');
    }
  });
}
