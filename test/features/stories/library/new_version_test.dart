// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks, newVersionOf, withAudience;
import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_fixtures.dart';

// A new version of a story and the audience it is marked with: shared by the writer and the
// translator.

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

  test('"Make a new story from this" keeps the way it was made', () {
    final story = everyTypeStory().copyWith(marks: [
      SystemMark.sample,
      StoryMarks.madeFromPicture,
      const SystemMark('one-picture'),
    ]);
    final copy = newVersionOf(story,
        id: const StoryId('s-copy'), now: DateTime.utc(2026, 12, 20));
    expect(SystemMark.sorted(copy.marks), [
      SystemMark.draft,
      StoryMarks.madeFromPicture,
      const SystemMark('one-picture'),
    ]);
  });

  test(
      'restamping the audience drops none of the story\'s own marks (ADR-0026)',
      () {
    final full = [
      SystemMark.draft,
      for (var i = 0; i < SystemMark.maxCount - 1; i++) SystemMark('newer-$i'),
    ];
    final story = everyTypeStory().copyWith(marks: full);
    final stamped = withAudience(story, StoryAudience.teen, extraRules: true);
    expect(stamped.audience, StoryAudience.teen);
    expect(stamped.marks.toSet(), full.toSet(),
        reason: 'no room: the new mark gives way');

    final roomy = everyTypeStory()
        .copyWith(marks: [SystemMark.draft, const SystemMark('newer-0')]);
    expect(
        withAudience(roomy, StoryAudience.adult, extraRules: true)
            .marks
            .toSet(),
        {
          SystemMark.draft,
          StoryMarks.extraAudienceRules,
          const SystemMark('newer-0'),
        });
    final stamped2 = withAudience(
        withAudience(roomy, StoryAudience.adult, extraRules: true),
        StoryAudience.child,
        extraRules: false);
    expect(stamped2.marks.toSet(),
        {SystemMark.draft, const SystemMark('newer-0')});
    expect(stamped2.audience, StoryAudience.child);
  });
}
