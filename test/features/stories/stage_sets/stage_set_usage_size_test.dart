// SPDX-License-Identifier: AGPL-3.0-or-later

// C9 (architecture review of "Story writing"; plan one-tap-story, Decision 9): "where is this
// used" on a large generated library: 300 stage sets of 3 screens with 6 figures each and 300
// stories, each playing one stage set's screens. Measures each question on the host and
// prints the numbers; fails only far beyond Decision 9's threshold of 100 ms per question, so
// the run on a slow CI machine stays green while a regression by an order of magnitude shows.

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/stories_resource_usage.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

const _stageSets = 300;
const _screens = 3;
const _figures = 6;
const _stories = 300;

/// Decision 9's threshold per question.
const _threshold = Duration(milliseconds: 100);

StageSet _stageSet(int i) => StageSet(
      id: StageSetId('set-$i'),
      title: 'Stage set $i',
      screens: [
        for (var s = 0; s < _screens; s++)
          StageScreen(
            id: ScreenId('sc$s'),
            base: PlateScreenBase(FigureRef('plate-$i-$s')),
            way: s == 0 ? null : ScreenWay(toward: ScreenDirection.right),
            figures: [
              for (var f = 0; f < _figures; f++)
                PlacedFigure(
                    figure: FigureRef('fig-$i-$s-$f'),
                    x: (f + 1) / (_figures + 1),
                    y: 0.8,
                    role: f.isEven ? StageRole.actor : StageRole.movable,
                    makesSounds: f.isEven),
            ],
          ),
      ],
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );

/// Story [i] plays every screen of stage set [i] with two of its actors.
Story _story(int i) => Story(
      id: StoryId('story-$i'),
      title: 'Story $i',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 2),
      updatedAt: DateTime.utc(2026, 12, 2),
      brief: StoryBrief(stageSets: [StageSetId('set-$i')]),
      content: ScriptedStory(StoryScript(
        cast: [
          for (final f in [0, 2])
            CastMember(
                id: RoleId('r$f'),
                name: 'Role $f',
                figure: FigureRef('fig-$i-0-$f')),
        ],
        scenes: [
          for (var s = 0; s < _screens; s++)
            Scene(
              id: 's$s',
              backdrop: ScreenBackdrop(ScreenRef('set-$i/sc$s')),
              onStage: const [
                Placement(role: RoleId('r0'), at: StagePoint(0.3, 0.9)),
                Placement(role: RoleId('r2'), at: StagePoint(0.7, 0.9)),
              ],
              timeline: const [SayStep(RoleSpeaker(RoleId('r0')), 'Hello.')],
            ),
        ],
      )),
    );

void main() {
  late Directory temp;
  late StoriesDatabase db;
  late DriftStoryLibrary stories;
  late DriftStageSetLibrary stageSets;
  late StoriesResourceUsage usage;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    temp = await Directory.systemTemp.createTemp('usage_size_test');
    db = StoriesDatabase(NativeDatabase.memory());
    stories = DriftStoryLibrary(db, closeDatabase: false);
    stageSets = DriftStageSetLibrary(db, () async => temp);
    usage = StoriesResourceUsage(stories, stageSets);
    for (var i = 0; i < _stageSets; i++) {
      await stageSets.save(_stageSet(i));
    }
    for (var i = 0; i < _stories; i++) {
      await stories.save(_story(i));
    }
  });

  tearDownAll(() async {
    await stories.close();
    await stageSets.close();
    await temp.delete(recursive: true);
  });

  /// The median of five runs of [question] (after one warm-up), checked against [expected].
  Future<Duration> measure(String label, Future<Object> Function() question,
      void Function(Object) expected) async {
    expected(await question());
    final times = <Duration>[];
    for (var run = 0; run < 5; run++) {
      final watch = Stopwatch()..start();
      await question();
      times.add(watch.elapsed);
    }
    times.sort();
    final median = times[2];
    // The numbers for the execution notes and docs/modules/stories.md.
    // ignore: avoid_print
    print('C9 $label: median ${median.inMicroseconds / 1000} ms '
        '(${[for (final t in times) t.inMicroseconds / 1000].join(', ')})');
    return median;
  }

  test(
      'where is it used: $_stageSets stage sets × $_screens screens × '
      '$_figures figures, $_stories stories', () async {
    final results = {
      'stage set': await measure(
          'a stage set',
          () =>
              usage.usesOf(const ResourceRef(ResourceKind.stageSet, 'set-150')),
          (uses) =>
              expect((uses as List<ResourceUse>).single.user.id, 'story-150')),
      'screen': await measure(
          'a screen',
          () => usage
              .usesOf(const ResourceRef(ResourceKind.screen, 'set-150/sc1')),
          (uses) =>
              expect((uses as List<ResourceUse>).single.user.id, 'story-150')),
      'figure': await measure(
          'a figure (every stage set is read)',
          () => usage
              .usesOf(const ResourceRef(ResourceKind.figure, 'fig-150-0-2')),
          (uses) => expect(
              [for (final u in uses as List<ResourceUse>) u.user.id],
              ['set-150', 'story-150'])),
      'plate': await measure(
          'a plate',
          () => usage
              .usesOf(const ResourceRef(ResourceKind.plate, 'plate-150-1')),
          (uses) => expect(
              [for (final u in uses as List<ResourceUse>) u.user.id],
              ['set-150'])),
      'all figures': await measure(
          'every figure (the Figures tab\'s marks)',
          () => usage.allUses(ResourceKind.figure),
          (all) => expect((all as Map<ResourceRef, List<ResourceUse>>).length,
              _stageSets * _screens * (_figures + 1))),
    };
    for (final MapEntry(:key, :value) in results.entries) {
      // Far beyond the threshold only: a slow machine stays green, a regression shows.
      expect(value, lessThan(_threshold * 10), reason: key);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
