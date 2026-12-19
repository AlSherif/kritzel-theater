// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/stories_resource_usage.dart';
import 'package:kritzel_theater/features/stories/library/domain/story.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

import 'drift_story_library_test.dart' show story;

ResourceRef _ref(ResourceKind kind, String id) => ResourceRef(kind, id);
ResourceUse _story(String id, String title) =>
    ResourceUse(_ref(ResourceKind.story, id), title);
ResourceUse _set(String id, String? title) =>
    ResourceUse(_ref(ResourceKind.stageSet, id), title);

void main() {
  late Directory temp;
  late DriftStoryLibrary stories;
  late DriftStageSetLibrary stageSets;
  late StoriesResourceUsage usage;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('usage_test');
    final db = StoriesDatabase(NativeDatabase.memory());
    stories = DriftStoryLibrary(db, closeDatabase: false);
    stageSets = DriftStageSetLibrary(db, () async => temp);
    usage = StoriesResourceUsage(stories, stageSets);
    await stageSets.save(StageSet(
      id: const StageSetId('meadow'),
      title: 'Meadow',
      screens: [
        StageScreen(
            id: const ScreenId('sc1'),
            base: const PlateScreenBase(FigureRef('p-plate')),
            figures: [
              PlacedFigure(
                  figure: const FigureRef('f-fox'),
                  x: 0.5,
                  y: 0.9,
                  role: StageRole.actor,
                  makesSounds: true),
            ]),
      ],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ));
    await stories.save(story('a',
        title: 'Dragon trip', figure: 'f-fox', screen: 'meadow/sc1'));
    await stories.save(story('b', title: 'Bedtime', figure: 'f-owl'));
  });

  tearDown(() async {
    await stories.close();
    await stageSets.close();
    await temp.delete(recursive: true);
  });

  test('a figure: the stage sets that show it, then the stories', () async {
    expect(await usage.usesOf(_ref(ResourceKind.figure, 'f-fox')),
        [_set('meadow', 'Meadow'), _story('a', 'Dragon trip')]);
    expect(await usage.usesOf(_ref(ResourceKind.figure, 'f-owl')),
        [_story('b', 'Bedtime')]);
    expect(await usage.usesOf(_ref(ResourceKind.figure, 'f-none')), isEmpty);
  });

  test('a plate: the stage sets whose screens stand on it', () async {
    expect(await usage.usesOf(_ref(ResourceKind.plate, 'p-plate')),
        [_set('meadow', 'Meadow')]);
  });

  test('a stage set and a screen: the stories that play it', () async {
    expect(await usage.usesOf(_ref(ResourceKind.stageSet, 'meadow')),
        [_story('a', 'Dragon trip')]);
    expect(await usage.usesOf(_ref(ResourceKind.screen, 'meadow/sc1')),
        [_story('a', 'Dragon trip')]);
    expect(
        await usage.usesOf(_ref(ResourceKind.screen, 'meadow/other')), isEmpty);
  });

  test('a drawing: the stories that show it', () async {
    expect(await usage.usesOf(_ref(ResourceKind.drawing, 'd-1')),
        [_story('b', 'Bedtime'), _story('a', 'Dragon trip')]);
  });

  test('allUses groups every used figure with its users', () async {
    final all = await usage.allUses(ResourceKind.figure);
    expect(all, {
      _ref(ResourceKind.figure, 'p-plate'): [_set('meadow', 'Meadow')],
      _ref(ResourceKind.figure, 'f-fox'): [
        _set('meadow', 'Meadow'),
        _story('a', 'Dragon trip')
      ],
      _ref(ResourceKind.figure, 'f-owl'): [_story('b', 'Bedtime')],
    });
    expect(await usage.allUses(ResourceKind.story), isEmpty);
  });

  test('changes follows both libraries', () async {
    var changes = 0;
    final subscription = usage.changes.listen((_) => changes++);
    addTearDown(subscription.cancel);
    await stories.delete(const StoryId('b'));
    await stageSets.delete(const StageSetId('meadow'));
    await pumpEventQueue();
    expect(changes, 2);
    expect(await usage.usesOf(_ref(ResourceKind.figure, 'f-fox')),
        [_story('a', 'Dragon trip')]);
  });

  test('an untitled story is a user without a title (the asker names it)',
      () async {
    await stories.save(story('c', title: '  ', figure: 'f-owl'));
    expect(await usage.usesOf(_ref(ResourceKind.figure, 'f-owl')), [
      ResourceUse(_ref(ResourceKind.story, 'c'), null),
      _story('b', 'Bedtime'),
    ]);
  });

  test('NoResourceUsage knows no users', () async {
    const none = NoResourceUsage();
    expect(await none.usesOf(_ref(ResourceKind.figure, 'f-fox')), isEmpty);
    expect(await none.allUses(ResourceKind.figure), isEmpty);
  });
}
