// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/library.dart'
    show StoryMarks;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_making.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_session.dart';

import '../library/story_fixtures.dart';
import 'fake_script_author.dart';
import 'writing_fixtures.dart';

// The marks of how a story was made (plan one-tap-story, T4b; Decision 14).

void main() {
  final now = DateTime.utc(2026, 12, 20);

  Future<Story> draft(
          {StoryMaking making = StoryMaking.picks,
          List<SystemMark> kept = const []}) async =>
      draftOf(await FakeScriptAuthor().write(meadowRequest()),
          id: const StoryId('s1'),
          brief: meadowBrief(),
          sources: const [],
          now: now,
          making: making,
          kept: kept);

  test('the known story marks are well-formed open marks', () {
    for (final mark in [
      ...StoryMarks.ways,
      StoryMarks.withLibraryThings,
      StoryMarks.extraAudienceRules,
    ]) {
      expect(SystemMark.isWellFormed(mark.name), isTrue, reason: mark.name);
    }
    expect(StoryMarks.madeFromPicture.name, 'made-from-picture');
    expect(StoryMarks.madeFromPicks.name, 'made-from-picks');
    expect(StoryMarks.madeFromIdea.name, 'made-from-idea');
    expect(StoryMarks.withLibraryThings.name, 'with-library-things');
    expect(StoryMarks.extraAudienceRules.name, 'extra-audience-rules');
  });

  test('each way sets its mark on the draft', () async {
    expect((await draft()).marks,
        containsAll([SystemMark.draft, StoryMarks.madeFromPicks]));
    final picture = await draft(making: StoryMaking.picture);
    expect(picture.marks,
        containsAll([SystemMark.draft, StoryMarks.madeFromPicture]));
    expect(picture.marks, isNot(contains(StoryMarks.madeFromPicks)));
  });

  test('"Write again" keeps the way and the unknown marks, not sample', () {
    final marks = [
      SystemMark.sample,
      StoryMarks.madeFromPicture,
      StoryMarks.extraAudienceRules,
      const SystemMark('from-a-newer-app'),
    ];
    final inputs =
        MakerInputs.ofBrief(meadowBrief(), language: 'de', marks: marks);
    expect(inputs.making, StoryMaking.picture);
    expect(inputs.keptMarks, const [SystemMark('from-a-newer-app')]);
    // The inputs carry it to the next draft (and through copyWith).
    expect(inputs.copyWith(prompt: 'x').making, StoryMaking.picture);
    expect(inputs.copyWith(prompt: 'x').keptMarks, inputs.keptMarks);
  });

  test('a story without a way mark is written again as the builder', () {
    expect(MakerInputs.ofBrief(meadowBrief(), language: 'de').making,
        StoryMaking.picks);
    expect(
        StoryMaking.of(const [SystemMark('made-from-something-new')]), isNull);
  });

  test('a draft written again: the new way, the kept marks, no duplicates',
      () async {
    final story = await draft(making: StoryMaking.picture, kept: const [
      SystemMark.draft,
      StoryMarks.madeFromPicks,
      SystemMark('from-a-newer-app'),
    ]);
    expect(SystemMark.sorted(story.marks), [
      SystemMark.draft,
      const SystemMark('from-a-newer-app'),
      StoryMarks.madeFromPicture,
    ]);
  });

  test('"Make a new story from this" keeps the way it was made', () {
    final story = everyTypeStory().copyWith(marks: [
      SystemMark.sample,
      StoryMarks.madeFromPicture,
      const SystemMark('one-picture'),
    ]);
    final copy = newVersionOf(story, id: const StoryId('s-copy'), now: now);
    expect(SystemMark.sorted(copy.marks), [
      SystemMark.draft,
      StoryMarks.madeFromPicture,
      const SystemMark('one-picture'),
    ]);
  });

  test('the marks never pass the most a story keeps', () async {
    final story = await draft(kept: [
      for (var i = 0; i < SystemMark.maxCount; i++) SystemMark('m$i'),
    ]);
    expect(story.marks, hasLength(SystemMark.maxCount));
    expect(
        story.marks, containsAll([SystemMark.draft, StoryMarks.madeFromPicks]));
  });

  test(
      'the library switch: its mark on the draft, read back by "Write again", '
      'not kept as an unknown mark', () async {
    final story = draftOf(await FakeScriptAuthor().write(meadowRequest()),
        id: const StoryId('s2'),
        brief: meadowBrief(),
        sources: const [],
        now: now,
        withLibrary: true);
    expect(story.marks,
        containsAll([StoryMarks.madeFromPicks, StoryMarks.withLibraryThings]));
    final again =
        MakerInputs.ofBrief(meadowBrief(), language: 'de', marks: story.marks);
    expect(again.withLibrary, isTrue);
    expect(again.keptMarks, isEmpty);
    expect(again.copyWith(prompt: 'x').withLibrary, isTrue);
    expect(
        MakerInputs.ofBrief(meadowBrief(),
            language: 'de',
            marks: const [StoryMarks.madeFromPicks]).withLibrary,
        isFalse);
    // A story from an idea is always made with the library.
    final idea = MakerInputs.ofBrief(meadowBrief(),
        language: 'de', marks: const [StoryMarks.madeFromIdea]);
    expect(idea.making, StoryMaking.idea);
    expect(idea.withLibrary, isTrue);
    expect(StoryMaking.idea.hasLibrarySwitch, isFalse);
    expect(StoryMaking.picture.hasLibrarySwitch, isTrue);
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
