// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/domain/usage_groups.dart';
import 'package:kritzel_theater/features/resources/resources.dart';

ResourceUse _story(String id, String? title) =>
    ResourceUse(ResourceRef(ResourceKind.story, id), title);
ResourceUse _set(String id) =>
    ResourceUse(ResourceRef(ResourceKind.stageSet, id), 'Set $id');

void main() {
  test('one section per story by title, an untitled one last, then the rest',
      () {
    final users = {
      'fox': [_story('b', 'bedtime'), _story('a', 'Dragon trip'), _set('m')],
      'owl': [_story('a', 'Dragon trip')],
      'cat': [_story('u', null)],
      'ball': [_set('m')],
      'sun': <ResourceUse>[],
    };
    final groups =
        groupByStory(['fox', 'owl', 'cat', 'ball', 'sun'], (f) => users[f]!);
    expect([for (final g in groups) g.key?.user.id], ['b', 'a', 'u', null]);
    expect([
      for (final g in groups) g.items
    ], [
      ['fox'],
      ['fox', 'owl'],
      ['cat'],
      ['ball', 'sun'],
    ]);
  });

  test('without stories: one section of everything; without items: none', () {
    final [only] = groupByStory(['a'], (_) => const []);
    expect(only.key, isNull);
    expect(only.items, ['a']);
    expect(groupByStory(<String>[], (_) => const []), isEmpty);
  });
}
