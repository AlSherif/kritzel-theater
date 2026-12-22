// SPDX-License-Identifier: AGPL-3.0-or-later

// The test pack's tool (tool/test_pack) as a dry run, no key, nothing sent (plan
// ai-wishes-and-test-stories, T6): two recorded answers (test/tool/fixtures/test_pack/: AI
// text on the sample cat's ids, no image) made into kept test stories, and the pushable pack
// made from the kept stories in test/fixtures/test_stories/.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sample_install.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import '../../tool/sample_stories/sample_build.dart';
import '../../tool/sample_stories/sample_recipe.dart';
import '../../tool/test_pack/test_pack_build.dart';
import '../../tool/test_pack/test_pack_recipes.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('recorded answers become kept test stories with their runs', () async {
    final temp = await Directory.systemTemp.createTemp('test_pack_build');
    final libs = await SampleLibraries.open(Directory('${temp.path}/build'));
    try {
      await installDrawings(
          libs, await buildSampleDrawings(photos: [photoRecipe('sample-cat')]));
      final sets = await makeStageSets(libs, recipes: [
        stageSetRecipes.firstWhere((s) => s.id == 'sample-set-cat'),
      ]);
      final recipe = testStoryRecipes.firstWhere((r) => r.job == 'cat-hearts');
      final missing = <String>[];
      final built = await buildTestStories(
          libs, Directory('test/tool/fixtures/test_pack'),
          recipes: [recipe], missing: missing);
      expect(missing, isEmpty);
      expect([for (final s in built.stories) s.id.value],
          ['test-muse-cat-hearts', 'test-haiku-cat-hearts']);
      for (final story in built.stories) {
        expect(story.marks, [SystemMark.sample, const SystemMark('test')]);
        expect(story.origin, ResourceOrigin.demo);
        expect(story.title, matches(RegExp(r'^\[(Muse|Haiku)\] ')));
        expect(story.sources, [const DrawingRef('sample-cat')]);
        final script = (story.content as ScriptedStory).script;
        expect(validateScript(script), isA<ValidScript>());
        for (final member in script.cast) {
          expect(member.figure.id, startsWith('sample-cat-'));
        }
      }
      final runs = built.runs['stories']! as List<Object?>;
      expect(runs, hasLength(2));
      expect((runs.first! as Map)['file'],
          'stories/test-muse-cat-hearts.story.json');
      expect(built.runs['formatVersion'], isA<int>());

      // A story kept earlier whose answer this run lacks stays (never deleted).
      final kept = Directory('${temp.path}/kept');
      File('${kept.path}/stories/test-muse-owl-night.story.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');
      File('${kept.path}/runs.json').writeAsStringSync(jsonEncode({
        'formatVersion': 5,
        'totalCostUsd': 0.002,
        'stories': [
          {
            'file': 'stories/test-muse-owl-night.story.json',
            'story': 'test-muse-owl-night',
            'costUsd': 0.002,
          },
          {
            'file': 'stories/test-muse-cat-hearts.story.json',
            'story': 'test-muse-cat-hearts',
            'costUsd': 1.0,
          },
        ],
      }));
      keepTestStories(kept,
          stories: built.stories, pathSet: sets.single, runs: built.runs);
      expect(
          File('${kept.path}/stories/test-muse-owl-night.story.json')
              .existsSync(),
          isTrue);
      final keptRuns =
          jsonDecode(File('${kept.path}/runs.json').readAsStringSync())
              as Map<String, Object?>;
      expect([
        for (final r in keptRuns['stories']! as List) (r as Map)['story']
      ], [
        'test-muse-owl-night',
        'test-muse-cat-hearts',
        'test-haiku-cat-hearts',
      ]);
      final costs = [
        for (final r in keptRuns['stories']! as List)
          ((r as Map)['costUsd'] as num).toDouble()
      ];
      expect(keptRuns['totalCostUsd'],
          closeTo(costs.fold<double>(0, (a, b) => a + b), 1e-6));
      expect(costs[1], isNot(1.0)); // the rebuilt entry replaced the old one
      expect(
          decodeStory(jsonDecode(
                  File('${kept.path}/stories/test-haiku-cat-hearts.story.json')
                      .readAsStringSync()))
              .id,
          const StoryId('test-haiku-cat-hearts'));
      expect(File('${kept.path}/runs.json').existsSync(), isTrue);
    } finally {
      await libs.close();
      await temp.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('the pack is made from the kept stories', () async {
    final temp = await Directory.systemTemp.createTemp('test_pack_out');
    try {
      final out = Directory('${temp.path}/test_pack');
      final manifestJson =
          writeTestPack(Directory('test/fixtures/test_stories'), out);
      final manifest = SampleManifest.fromJson(
          jsonDecode(File('${out.path}/manifest.json').readAsStringSync()));
      expect(manifest.drawings, isEmpty);
      expect(manifest.stageSets, ['test-set-path']);
      expect(manifest.stories, isNotEmpty);
      expect(manifest.ids.every((id) => id.startsWith('test-')), isTrue);
      expect(manifest.pack, greaterThanOrEqualTo(20261222));
      for (final file in manifestJson['files']! as List) {
        final entry = file as Map<String, Object?>;
        final bytes = File('${out.path}/${entry['path']}').readAsBytesSync();
        expect(bytes.length, entry['bytes']);
        expect(sha256.convert(bytes).toString(), entry['sha256']);
      }
      for (final id in manifest.stories) {
        expect(File('${out.path}/stories/$id.story.json').existsSync(), isTrue);
      }
      expect(
          File('${out.path}/stories/test-set-path.stage_set.json').existsSync(),
          isTrue);
      expect(File('${out.path}/wishes.md').readAsStringSync(),
          startsWith('| Kind |'));
    } finally {
      await temp.delete(recursive: true);
    }
  });
}
