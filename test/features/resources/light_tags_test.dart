// SPDX-License-Identifier: AGPL-3.0-or-later

// The light and glow tag categories (plan glow-tags, Decision 1).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

void main() {
  test('light and glow are figure categories with fixed words', () {
    expect(TagCategory.figureCategories,
        containsAll([TagCategory.light, TagCategory.glow]));
    expect(TagCategory.drawingCategories, isNot(contains(TagCategory.light)));
    expect(TagCategory.lightCategories, [TagCategory.light, TagCategory.glow]);
    expect(TagCategory.light.fixedWords, [
      'sun', 'moon', 'star', 'lamp', 'candle', 'fire', 'window', 'rainbow', //
      'magic', 'other_light',
    ]);
    expect(TagCategory.glow.fixedWords, [
      'optional', 'warm', 'golden', 'white', 'silver', 'blue', 'green', //
      'pink', 'purple', 'red', 'changing',
    ]);
    expect(TagCategory.byId('light'), TagCategory.light);
    expect(TagCategory.byId('glow'), TagCategory.glow);
  });

  test('an answer\'s light words become their ids; others stay as written', () {
    final tags = TagSet.fromAnswer({
      'light': ['Other light', 'lantern'],
      'glow': ['Optional', 'golden'],
      'shine': ['yes'],
    });
    expect(tags.words[TagCategory.light], ['other_light', 'lantern']);
    expect(tags.words[TagCategory.glow], ['optional', 'golden']);
    expect(tags.extra, {
      'shine': ['yes']
    });
  });

  test('the new categories come after the older ones in prefixed order', () {
    final tags = TagSet({
      TagCategory.glow: ['warm'],
      TagCategory.light: ['lamp'],
      TagCategory.kind: ['lamp'],
    });
    expect(tags.prefixed, ['kind:lamp', 'light:lamp', 'glow:warm']);
  });

  test('a set takes some categories\' words from another', () {
    final mine = TagSet({
      TagCategory.kind: ['lamp'],
      TagCategory.light: ['lamp'],
    }, extra: {
      'shine': ['yes']
    });
    final ai = TagSet({
      TagCategory.light: ['window'],
      TagCategory.glow: ['optional'],
      TagCategory.mood: ['calm'],
    });
    final taken = mine.withCategoriesFrom(ai, TagCategory.lightCategories);
    expect(taken.prefixed,
        ['kind:lamp', 'light:window', 'glow:optional', 'shine:yes']);
    expect(taken.sameIn(ai, TagCategory.lightCategories), isTrue);
    expect(taken.sameIn(ai, [TagCategory.mood]), isFalse);
    expect(mine.withCategoriesFrom(TagSet.empty, [TagCategory.light]).prefixed,
        ['kind:lamp', 'shine:yes']);
  });
}
