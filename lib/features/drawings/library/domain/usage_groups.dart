// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/resources/resources.dart';

/// [items] under the stories that use them (the Figures tab's view by story, plan story-store,
/// Decision 6): one section per story among [usersOf]'s users (by title, case-insensitively;
/// an untitled one last), each with its items in the given order (an item used by two stories
/// shows in both), then the items no story uses (key null), if any.
List<({ResourceUse? key, List<T> items})> groupByStory<T>(
    List<T> items, List<ResourceUse> Function(T item) usersOf) {
  final stories = <ResourceRef, ({ResourceUse story, List<T> items})>{};
  final unused = <T>[];
  for (final item in items) {
    var used = false;
    for (final use in usersOf(item)) {
      if (use.user.kind != ResourceKind.story) continue;
      used = true;
      final section = stories[use.user] ??= (story: use, items: <T>[]);
      if (!section.items.contains(item)) section.items.add(item);
    }
    if (!used) unused.add(item);
  }
  final sorted = stories.values.toList()
    ..sort((a, b) => switch ((a.story.title, b.story.title)) {
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
          (final x?, final y?) => x.toLowerCase().compareTo(y.toLowerCase()),
        });
  return [
    for (final section in sorted) (key: section.story, items: section.items),
    if (unused.isNotEmpty) (key: null, items: unused),
  ];
}
