// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_web_stage/src/story_index.dart';

import 'fake_page.dart';

void main() {
  final index = StoryIndex.fromJson(indexOf([
    ('little-tone-funny-c', 'little-tone-funny', 'C', 'Die Fahne', 'de'),
    ('little-tone-funny-d', 'little-tone-funny', 'D', 'Hopp hopp', 'de'),
    ('adult-genre-fable-a', 'adult-genre-fable', 'A', 'The Fox', 'en'),
  ]));

  test('grouped by input in the index\'s order; the search narrows it', () {
    expect([for (final g in index.grouped('')) g.heading],
        ['little-tone-funny', 'adult-genre-fable']);
    expect(
        index.grouped('fox').single.stories.single.id, 'adult-genre-fable-a');
    expect(index.grouped('hopp').single.stories.single.title, 'Hopp hopp');
    expect(index.grouped('FUNNY de').single.stories, hasLength(2));
    expect(index.grouped('nothing like this'), isEmpty);
  });

  test('a story is named by its place, never by its writer', () {
    final story = index.byId('little-tone-funny-c')!;
    expect(story.label, 'Story C · Die Fahne');
    expect(story.writer, isNull);
    expect(story.voiceLanguage, 'de-DE');
    expect(index.byId('unknown'), isNull);
  });

  test('the address names a story or a measured run, as a plain name only', () {
    expect(
        storyOfFragment('#story-little-tone-funny-c'), 'little-tone-funny-c');
    expect(storyOfFragment('story-a-b'), 'a-b');
    expect(storyOfFragment('#bench-a'), isNull);
    expect(benchOf('#bench-adult-genre-fable-a'), 'adult-genre-fable-a');
    expect(storyOfFragment('#story-<script>'), isNull);
    expect(storyOfFragment('#story=x'), isNull);
    expect(storyOfFragment(''), isNull);
  });
}
