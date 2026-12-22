// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/pack_sample_stories.dart'
    show sampleStoryFile;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/sample_stage_set_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/script_author.dart';

import '../../test/eval/ai_wishes_report.dart';
import '../sample_stories/sample_build.dart' show SampleLibraries;
import 'test_pack_recipes.dart';

// The test stories' build (plan ai-wishes-and-test-stories, Design 7): the written answers
// (kept outside the repository) made into stories with the `sample` and `test` marks, kept in
// the repository in `test/fixtures/test_stories/` with their run metadata (`runs.json`), and
// the pushable test pack (`build/test_pack/`, generated) made from those kept stories.

/// The mark the test stories carry beside `sample` (the app's `testMark`).
const testStoryMark = SystemMark('test');

/// The stage set file of [id] in the kept stories' folder.
String keptStageSetFile(String id) => 'stage_sets/$id.stage_set.json';

/// The story file of [id] in the kept stories' folder.
String keptStoryFile(String id) => 'stories/${sampleStoryFile(id)}';

/// What one written story is kept as outside the repository (`<answers>/<model>/<id>.json`):
/// what was asked, what the writer answered (the mapped script in the storage format, the
/// answer as the model wrote it), its wishes, cost and tokens.
Map<String, Object?> testAnswerRecord(
        TestStoryRecipe recipe, String model, AuthoredStory story,
        {required DateTime date, int? inputTokens, int? outputTokens}) =>
    {
      'story': recipe.storyId(model),
      'job': recipe.job,
      'modelKey': model,
      'model': story.model,
      'effort': testEffort,
      'date': _day(date),
      'brief': {
        'prompt': recipe.brief.prompt,
        'tone': recipe.brief.tone,
        'stageSets': [for (final s in recipe.brief.stageSets) s.value],
      },
      'title': story.title,
      'language': story.language,
      'outline': [
        for (final o in story.outline) {'scene': o.scene, 'summary': o.summary}
      ],
      'needs': story.needs,
      'asked': askedJson(story.asked),
      'costUsd': story.costUsd,
      'sends': story.sends,
      'inputTokens': inputTokens,
      'outputTokens': outputTokens,
      'answer': story.answer,
      'script': encodeStory(Story(
        id: StoryId(recipe.storyId(model)),
        title: story.title,
        language: story.language,
        createdAt: date,
        updatedAt: date,
        content: ScriptedStory(story.script),
      )),
    };

String _day(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);

/// The answer file of [recipe] for [model] in [answers].
File answerFile(Directory answers, String model, TestStoryRecipe recipe) =>
    File('${answers.path}/$model/${recipe.storyId(model)}.json');

/// The test stories read from [answers] (per model of [models], per recipe of [recipes]):
/// each a valid script, stored with the marks `sample` and `test`, origin demo, the recipe's
/// brief, its drawings as sources and the writer's title with the model's name in front
/// (`[Muse] …`). Recipes without an answer are named in [missing]. Also returns `runs.json`.
Future<({List<Story> stories, Map<String, Object?> runs})> buildTestStories(
    SampleLibraries libs, Directory answers,
    {List<TestStoryRecipe>? recipes,
    Map<String, String> models = testModels,
    List<String>? missing}) async {
  final stories = <Story>[];
  final runs = <Map<String, Object?>>[];
  var total = 0.0;
  for (final model in models.keys) {
    for (final recipe in recipes ?? testStoryRecipes) {
      final file = answerFile(answers, model, recipe);
      if (!file.existsSync()) {
        missing?.add(recipe.storyId(model));
        continue;
      }
      final record =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final written = decodeStory(record['script']);
      final script = (written.content as ScriptedStory).script;
      if (validateScript(script) is! ValidScript) {
        throw StateError('${recipe.storyId(model)}: the script is not valid');
      }
      final date = DateTime.parse(record['date']! as String);
      final name = '${model[0].toUpperCase()}${model.substring(1)}';
      stories.add(Story(
        id: StoryId(recipe.storyId(model)),
        title: '[$name] ${written.title}',
        language: written.language,
        createdAt: date,
        updatedAt: date,
        marks: SystemMark.sorted(const [SystemMark.sample, testStoryMark]),
        sources: await libs.material.drawingsOf(recipe.brief.stageSets),
        origin: ResourceOrigin.demo,
        brief: recipe.brief,
        content: ScriptedStory(script),
      ));
      final cost = (record['costUsd'] as num?)?.toDouble() ?? 0;
      total += cost;
      final sends = record['sends'] as int? ?? 1;
      runs.add({
        'file': keptStoryFile(recipe.storyId(model)),
        'story': recipe.storyId(model),
        'job': recipe.job,
        'model': record['model'] ?? models[model],
        'effort': record['effort'] ?? testEffort,
        'date': record['date'],
        'costUsd': cost,
        'inputTokens': record['inputTokens'],
        'outputTokens': record['outputTokens'],
        'sends': sends,
        'firstAnswerTaken': sends == 1,
        'repaired': sends > 1,
        'scenes': script.scenes.length,
        'needs': record['needs'],
        'asked': record['asked'] ?? const <Object?>[],
      });
    }
  }
  return (
    stories: stories,
    runs: <String, Object?>{
      'formatVersion': storyFormatVersion,
      'totalCostUsd': double.parse(total.toStringAsFixed(6)),
      'stories': runs,
    },
  );
}

/// Keeps the test stories [stories] in [fixtures], merged into what is kept there already (a
/// kept story whose answer is missing in this run stays, never deleted; owner: "make sure the
/// stories are kept this time"): writes each story's file and the extra stage set [pathSet],
/// and merges [runs] into `runs.json` by story (a rebuilt story's entry replaces its old one;
/// the total is summed again).
void keepTestStories(Directory fixtures,
    {required List<Story> stories,
    required StageSet pathSet,
    required Map<String, Object?> runs}) {
  void write(String path, Object? json) => File('${fixtures.path}/$path')
    ..createSync(recursive: true)
    ..writeAsBytesSync(_json(json));
  for (final s in stories) {
    write(keptStoryFile(s.id.value), encodeStory(s));
  }
  write(keptStageSetFile(pathSet.id.value), encodeSampleStageSet(pathSet));
  final old = File('${fixtures.path}/runs.json');
  final entries = <String, Map<String, Object?>>{
    if (old.existsSync())
      for (final r in (jsonDecode(old.readAsStringSync())
          as Map<String, Object?>)['stories']! as List<Object?>)
        (r! as Map<String, Object?>)['story']! as String:
            r as Map<String, Object?>,
  };
  for (final r in runs['stories']! as List<Object?>) {
    final entry = r! as Map<String, Object?>;
    entries[entry['story']! as String] = entry;
  }
  final total = entries.values
      .fold<double>(0, (sum, r) => sum + ((r['costUsd'] as num?) ?? 0));
  write('runs.json', <String, Object?>{
    'formatVersion': runs['formatVersion'],
    'totalCostUsd': double.parse(total.toStringAsFixed(6)),
    'stories': entries.values.toList(),
  });
}

/// The test pack made from the kept stories in [fixtures], written into [out] (replacing
/// it): the stories and stage sets under `stories/` (where the app's sample install reads
/// them), `manifest.json` (format 1, pack = the newest run date as `yyyymmdd`, no drawings,
/// no home story, every file with its size and SHA-256) and `wishes.md` (what the AI asked
/// for in these stories). Returns the manifest.
Map<String, Object?> writeTestPack(Directory fixtures, Directory out) {
  final runs = jsonDecode(File('${fixtures.path}/runs.json').readAsStringSync())
      as Map<String, Object?>;
  final entries = [
    for (final r in runs['stories']! as List<Object?>)
      r! as Map<String, Object?>,
  ];
  final files = <String, Uint8List>{};
  final stageSets = <String>[];
  for (final f in Directory('${fixtures.path}/stage_sets').listSync()
    ..sort((a, b) => a.path.compareTo(b.path))) {
    if (f is! File || !f.path.endsWith('.stage_set.json')) continue;
    final name = f.uri.pathSegments.last;
    stageSets.add(name.substring(0, name.length - '.stage_set.json'.length));
    files['stories/$name'] = f.readAsBytesSync();
  }
  final stories = <String>[];
  for (final r in entries) {
    final id = r['story']! as String;
    stories.add(id);
    files['stories/${sampleStoryFile(id)}'] =
        File('${fixtures.path}/${r['file']}').readAsBytesSync();
  }
  final newest = entries
      .map((r) => r['date']! as String)
      .fold<String>('', (a, b) => b.compareTo(a) > 0 ? b : a);
  if (out.existsSync()) out.deleteSync(recursive: true);
  final paths = files.keys.toList()..sort();
  for (final path in paths) {
    File('${out.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(files[path]!);
  }
  final manifest = <String, Object?>{
    'format': 1,
    'pack': int.parse(newest.replaceAll('-', '')),
    'drawings': const <String>[],
    'stageSets': stageSets,
    'stories': stories,
    'home': const <String, String>{},
    'files': [
      for (final path in paths)
        {
          'path': path,
          'bytes': files[path]!.length,
          'sha256': sha256.convert(files[path]!).toString(),
        },
    ],
  };
  File('${out.path}/manifest.json').writeAsBytesSync(_json(manifest));
  File('${out.path}/wishes.md').writeAsStringSync(testWishesTable(runs));
  return manifest;
}

/// What the AI asked for in the kept stories of [runs] (`runs.json`), as a Markdown table.
String testWishesTable(Map<String, Object?> runs) => wishesTable({
      for (final r in runs['stories']! as List<Object?>)
        (r! as Map<String, Object?>)['story']! as String:
            askedOf((r as Map<String, Object?>)['asked']),
    });

Uint8List _json(Object? value) => Uint8List.fromList(
    utf8.encode('${const JsonEncoder.withIndent(' ').convert(value)}\n'));
