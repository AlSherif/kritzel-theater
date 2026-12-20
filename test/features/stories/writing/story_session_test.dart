// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../library/story_fixtures.dart';

void main() {
  test('a new story keeps the marks this version doesn\'t know beside draft',
      () {
    final story = everyTypeStory().copyWith(marks: const [
      SystemMark.sample,
      SystemMark('one-picture'),
    ]);
    final copy = newVersionOf(story,
        id: const StoryId('s-copy'), now: DateTime.utc(2026, 12, 20));
    expect(copy.marks, const [SystemMark.draft, SystemMark('one-picture')]);
  });

  test('a new story never holds more marks than a story may (ADR-0026)', () {
    final full = [
      for (var i = 0; i < SystemMark.maxCount; i++) SystemMark('m$i'),
    ];
    final story = everyTypeStory().copyWith(marks: full);
    final copy = newVersionOf(story,
        id: const StoryId('s-copy'), now: DateTime.utc(2026, 12, 20));
    expect(copy.marks, hasLength(SystemMark.maxCount));
    expect(copy.marks, contains(SystemMark.draft));
  });
}
