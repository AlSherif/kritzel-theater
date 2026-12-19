// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_labels.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final de = lookupAppLocalizations(const Locale('de'));

  test('every fixed tag word has a label in both languages', () {
    final ids = {
      for (final category in TagCategory.values) ...?category.fixedWords
    };
    expect(fixedTagWordLabels.keys.toSet(), ids);
    for (final id in ids) {
      expect(fixedTagWordLabels[id]!(en), isNotEmpty, reason: id);
      expect(fixedTagWordLabels[id]!(de), isNotEmpty, reason: id);
    }
  });

  test('fixed words are shown localized, other words as stored', () {
    expect(tagWordLabel(de, TagCategory.form, 'heart_shaped'), 'herzförmig');
    expect(tagWordLabel(en, TagCategory.form, 'heart_shaped'), 'heart-shaped');
    expect(tagWordLabel(de, TagCategory.technique, 'coloured_pencil'),
        'Buntstift');
    // Open categories and words outside a list: as stored (English for now).
    expect(tagWordLabel(de, TagCategory.kind, 'cat'), 'cat');
    expect(tagWordLabel(de, TagCategory.mood, 'wistful'), 'wistful');
    expect(tagCategoryLabel(de, TagCategory.mood), 'Stimmung');
    expect(sizeClassLabel(de, SizeClass.huge), 'riesig');
  });

  test('TagSet.without removes one word of one category', () {
    final tags = TagSet({
      TagCategory.kind: ['animal', 'cat'],
      TagCategory.mood: ['cat'],
    }, extra: {
      'weather': ['sunny'],
      '': ['loose'],
    });
    expect(tags.without('cat', category: TagCategory.kind).prefixed,
        ['kind:animal', 'mood:cat', 'weather:sunny', 'loose']);
    expect(
        tags
            .without('animal', category: TagCategory.kind)
            .without('cat', category: TagCategory.kind)
            .words
            .keys,
        [TagCategory.mood]);
    expect(tags.without('sunny', extraId: 'weather').extra.keys, ['']);
    expect(tags.without('loose').prefixed,
        ['kind:animal', 'kind:cat', 'mood:cat', 'weather:sunny']);
  });
}
