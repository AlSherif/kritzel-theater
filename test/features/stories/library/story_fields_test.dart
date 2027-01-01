// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_fields.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_fixtures.dart';

void main() {
  StorySummary rowOf(Story story) => StorySummary(
      id: story.id,
      title: story.title,
      language: story.language,
      createdAt: story.createdAt,
      updatedAt: story.updatedAt,
      sources: story.sources,
      marks: story.marks,
      basedOn: story.basedOn,
      audience: story.audience);

  Story story(String id, String title,
          {String language = 'en',
          int day = 1,
          int changed = 1,
          List<String> lines = const ['Once.'],
          List<String> tags = const [],
          StoryBrief? brief,
          List<DrawingRef> sources = const [],
          StoryAudience audience = StoryAudience.child}) =>
      Story(
        id: StoryId(id),
        title: title,
        language: language,
        createdAt: DateTime.utc(2026, 12, day),
        updatedAt: DateTime.utc(2026, 12, changed),
        tags: tags,
        sources: sources,
        brief: brief,
        audience: audience,
        content: ScriptedStory(StoryScript(cast: const [], scenes: [
          Scene(id: 'one', timeline: [
            for (final line in lines) SayStep(const Narrator(), line),
          ]),
        ])),
      );

  // Every type of the model: roles Cat and Dog, own lines, a recording, tags, a draft sample.
  final every = everyTypeStory();
  final dragon = story('dragon', 'Drachenreise',
      language: 'de',
      day: 9,
      changed: 9,
      lines: ['Der Drache fliegt über den Berg.', 'Er landet.', 'Ende.'],
      tags: ['Bedtime'],
      brief: StoryBrief(prompt: 'A dragon who is afraid of heights'),
      audience: StoryAudience.teen);
  final picture = story('picture', 'Am Meer',
      day: 10, changed: 2, sources: const [DrawingRef('d-9')]);
  final built = story('built', 'Zoo', day: 2, changed: 11);
  // A story that can't be read here: found by its row only.
  final broken = StoryListing(
      StorySummary(
          id: const StoryId('broken'),
          title: 'Broken',
          language: 'en',
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
          problem: StoryRowProblem.damaged),
      newest: false);
  final rows = [
    StoryListing(rowOf(every), story: every),
    StoryListing(rowOf(dragon), story: dragon, pictures: const {'d-1', 'd-9'}),
    StoryListing(rowOf(picture), story: picture, pictures: const {'d-9'}),
    StoryListing(rowOf(built), story: built),
    broken,
  ];

  List<String> found(ResourceQuery query) => [
        for (final group in applyQuery(rows, storyFields, query))
          for (final row in group.items) row.summary.id.value,
      ];
  List<String> chosen(String group, String option) =>
      found(const ResourceQuery().toggled(group, option));

  test(
      'the search reads the title, the roles, the idea, the tags and the lines',
      () {
    List<String> search(String text, String target) =>
        found(ResourceQuery(text: text, targets: {target}));
    expect(search('drachen', StoryFind.title), ['dragon']);
    expect(search('dog', StoryFind.title), isEmpty);
    expect(search('dog', StoryFind.roles), ['s-every']);
    expect(search('heights', StoryFind.idea), ['dragon']);
    expect(search('rainbow', StoryFind.idea), ['s-every']);
    expect(search('bedtime', StoryFind.tags), ['dragon']);
    expect(search('landet', StoryFind.lines), ['dragon']);
    expect(search('landet', StoryFind.title), isEmpty);
    // A story that can't be read is still found by its title.
    expect(found(const ResourceQuery(text: 'broken')), ['broken']);
  });

  test('every filter narrows to its stories', () {
    expect(chosen(StoryFind.state, StoryFind.draft), ['s-every']);
    expect(chosen(StoryFind.state, StoryFind.sample), ['s-every']);
    expect(chosen(StoryFind.state, StoryFind.finished),
        unorderedEquals(['dragon', 'picture', 'built', 'broken']));
    expect(chosen(StoryFind.language, 'de'), ['dragon']);
    expect(chosen(StoryFind.madeHow, StoryFind.ownLines), ['s-every']);
    expect(chosen(StoryFind.madeHow, StoryFind.idea), ['dragon']);
    expect(chosen(StoryFind.madeHow, StoryFind.fromPicture), ['picture']);
    expect(chosen(StoryFind.madeHow, StoryFind.built), ['built']);
    expect(chosen(StoryFind.audience, StoryAudience.teen.id), ['dragon']);
    expect(chosen(StoryFind.audience, 'family'), ['s-every'],
        reason: 'an audience this version does not know is still offered');
    expect(chosen(StoryFind.ownVoices, StoryFind.yes), ['s-every']);
    expect(chosen(StoryFind.ownVoices, StoryFind.no),
        unorderedEquals(['dragon', 'picture', 'built']));
    expect(chosen(StoryFind.figure, 'f-cat'), ['s-every']);
    expect(chosen(StoryFind.picture, 'd-9'),
        unorderedEquals(['dragon', 'picture']));
    expect(chosen(StoryFind.picture, 'd-1'), ['dragon']);
    expect(chosen(StoryFind.versions, StoryFind.newest),
        isNot(contains('broken')));
    expect(chosen(StoryFind.tags, tagKey('Bedtime')), ['dragon']);
    final stageSets = rows.first.stageSets;
    if (stageSets.isNotEmpty) {
      expect(chosen(StoryFind.stageSet, stageSets.first), ['s-every']);
    }
  });

  test('sorted by last change (first), date, title and length', () {
    expect(found(const ResourceQuery()).first, 'built');
    expect(found(const ResourceQuery(sort: StoryFind.newest)).first, 'picture');
    expect(found(const ResourceQuery(sort: StoryFind.title)).take(3),
        ['picture', 'broken', 'dragon']);
    // The longest first; a story that can't be read counts as nothing.
    final byLength = found(const ResourceQuery(sort: StoryFind.length));
    expect(byLength.last, 'broken');
    expect(byLength.indexOf('dragon'), lessThan(byLength.indexOf('built')));
    expect(byLength.first, 's-every');
  });

  test('grouped by picture and by tag', () {
    List<String> grouped(String group) => [
          for (final g
              in applyQuery(rows, storyFields, ResourceQuery(group: group)))
            '${g.key}: ${[
              for (final row in g.items) row.summary.id.value
            ].join(' ')}',
        ];
    expect(
        grouped(StoryFind.byPicture),
        containsAll([
          'd-1: s-every',
          'd-2: s-every',
          'd-9: picture',
          'null: built dragon broken'
        ]));
    final byTag = grouped(StoryFind.byTag);
    expect(byTag, contains('${tagKey('Bedtime')}: dragon'));
    expect(byTag.last, startsWith('null: '));
    expect(grouped(StoryFind.byStageSet).last, startsWith('null: '));
  });
}
