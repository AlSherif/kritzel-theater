// SPDX-License-Identifier: AGPL-3.0-or-later

// The one reading of "this is a cloud" (plan drawn-clouds, Decision 1).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  test('kind words that name a cloud', () {
    for (final word in [
      'cloud',
      'clouds',
      'rain cloud',
      'storm cloud',
      'thundercloud',
      'Cloud',
      'CLOUDS',
      'Storm-Cloud',
      'rain_clouds',
      '  white   cloud ',
      'Wolke',
      'Regenwolken',
    ]) {
      expect(SkyTags.fromKindWords([word]), SkyKind.cloud, reason: word);
    }
  });

  test('kind words that name none', () {
    for (final word in ['cloudberry', 'sheep', 'cloudy', 'sky', '', '  ']) {
      expect(SkyTags.fromKindWords([word]), isNull, reason: word);
    }
    expect(SkyTags.fromKindWords(const []), isNull);
  });

  test('any kind word may name it; only the kind category counts', () {
    expect(SkyTags.fromKindWords(['nature', 'cloud']), SkyKind.cloud);
    expect(
        SkyTags.of(TagSet({
          TagCategory.kind: ['nature', 'cloud'],
        })),
        SkyKind.cloud);
    expect(
        SkyTags.of(TagSet({
          TagCategory.mood: ['cloud'],
          TagCategory.kind: ['sheep'],
        })),
        isNull);
    expect(
        SkyTags.of(TagSet.fromPrefixed(['kind:storm cloud'])), SkyKind.cloud);
    expect(SkyTags.of(null), isNull);
    expect(SkyTags.of(TagSet.empty), isNull);
  });
}
