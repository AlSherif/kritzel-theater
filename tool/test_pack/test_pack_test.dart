// SPDX-License-Identifier: AGPL-3.0-or-later

// Writes and builds the test stories (plan ai-wishes-and-test-stories, Design 7): a developer
// tool, never shipped, run like the sample pack's tool from the repository root.
//
//   KRITZEL_TEST_PACK=1 flutter test tool/test_pack/test_pack_test.dart
//   KRITZEL_TEST_PACK=1 KRITZEL_EVAL_OPENROUTER_KEY="$(cat <key file>)" \
//     flutter test tool/test_pack/test_pack_test.dart
//
// Write (with the key; paid): the answers missing in KRITZEL_TEST_PACK_ANSWERS (default
// ../kritzel-theater-evaldata/test-pack, outside the repository: `<model>/<story id>.json`
// and every raw response under `<model>/raw/`) are written by the app's writer on the sample
// pack's drawings and stage sets, both models of the `story` slot at low effort, within
// KRITZEL_TEST_PACK_BUDGET_USD (default 0.10; the key only inside the command, never printed;
// every request with `data_collection: deny`, checked). With answers there, the stories are
// built from them and KEPT in the repository: test/fixtures/test_stories/ (stories, the extra
// stage set, runs.json; merged into what is kept there, never deleting a story), to be committed (owner, 2026-12-22: "make sure the stories are kept
// this time"). Every later live check that writes stories for the pack keeps them the same way.
//
// Build (always, 0 USD, no key): the pushable pack from the kept stories into
// KRITZEL_TEST_PACK_OUT (default build/test_pack, generated, never committed), with
// manifest.json and wishes.md. Push it with scripts/push_test_pack.py.
//
// Optional: KRITZEL_TEST_PACK_ONLY (comma-separated story ids to write),
// KRITZEL_TEST_PACK_FIXTURES (default test/fixtures/test_stories), KRITZEL_TEST_PACK_BUILD_ONLY=1
// (only the build step, as scripts/push_test_pack.py runs it).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/domain/script_author.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart';

import '../sample_stories/sample_build.dart';
import '../sample_stories/sample_recipe.dart';
import '../sample_stories/sample_stories_test.dart' show RawKeeper;
import 'test_pack_build.dart';
import 'test_pack_recipes.dart';

void main() {
  final env = Platform.environment;
  final run = env['KRITZEL_TEST_PACK'] == '1';
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the test stories and the test pack', () async {
    HttpOverrides.global = null; // real network for this run only
    final answers = Directory(env['KRITZEL_TEST_PACK_ANSWERS'] ??
        '../kritzel-theater-evaldata/test-pack');
    final fixtures = Directory(
        env['KRITZEL_TEST_PACK_FIXTURES'] ?? 'test/fixtures/test_stories');
    final out = Directory(env['KRITZEL_TEST_PACK_OUT'] ?? 'build/test_pack');
    final paid = key != null && key.isNotEmpty;
    final buildOnly = env['KRITZEL_TEST_PACK_BUILD_ONLY'] == '1';
    if (!buildOnly && (paid || answers.existsSync())) {
      final temp = await Directory.systemTemp.createTemp('test_pack');
      final libs = await SampleLibraries.open(temp);
      try {
        await installDrawings(
            libs, await buildSampleDrawings(say: stdout.writeln));
        final sets = await makeStageSets(libs,
            recipes: [...stageSetRecipes, testSetPath]);
        if (paid) {
          final only = env['KRITZEL_TEST_PACK_ONLY']?.split(',').toSet();
          await _writeMissing(libs, key, answers,
              recipes: [
                for (final r in testStoryRecipes)
                  if (only == null ||
                      testModels.keys.any((m) => only.contains(r.storyId(m))))
                    r,
              ],
              budgetUsd:
                  double.parse(env['KRITZEL_TEST_PACK_BUDGET_USD'] ?? '0.10'));
        }
        final missing = <String>[];
        final built = await buildTestStories(libs, answers, missing: missing);
        if (missing.isNotEmpty) {
          stdout.writeln('Without an answer: ${missing.join(', ')}');
        }
        if (built.stories.isNotEmpty) {
          keepTestStories(fixtures,
              stories: built.stories,
              pathSet: sets.singleWhere((s) => s.id.value == testSetPath.id),
              runs: built.runs);
          stdout.writeln('Kept ${built.stories.length} stories in '
              '${fixtures.path}, merged with those kept before (commit them); '
              'this run\'s answers \$${built.runs['totalCostUsd']}');
        }
      } finally {
        await libs.close();
        await temp.delete(recursive: true);
      }
    }
    if (!File('${fixtures.path}/runs.json').existsSync()) {
      fail('No kept test stories in ${fixtures.path}');
    }
    final manifest = writeTestPack(fixtures, out);
    stdout
        .writeln('Test pack: ${(manifest['stories']! as List).length} stories '
            '→ ${out.path} (push it with scripts/push_test_pack.py)');
    stdout.writeln(File('${out.path}/wishes.md').readAsStringSync());
  },
      skip: run ? false : 'Set KRITZEL_TEST_PACK=1 (builds the test pack)',
      timeout: Timeout.none);
}

/// Writes the answers of [recipes] missing in [answers], per model, until the next write's
/// estimate would pass [budgetUsd]; a writer problem is kept beside the answers (never dropped).
Future<void> _writeMissing(SampleLibraries libs, String key, Directory answers,
    {required List<TestStoryRecipe> recipes, required double budgetUsd}) async {
  var spent = 0.0;
  var privacy = 0, calls = 0;
  try {
    for (final MapEntry(key: model, value: slug) in testModels.entries) {
      final dir = Directory('${answers.path}/$model')
        ..createSync(recursive: true);
      final keeper =
          RawKeeper(http.Client(), key, Directory('${dir.path}/raw'));
      final tokens = _Tokens(keeper);
      final author = OpenRouterScriptAuthor(PolicyGateway(
        consent: const _Consent(),
        keys: _Key(key),
        models: _Model(slug),
        provider: OpenAiCompatibleProvider(
            http: tokens,
            completionTimeout: const Duration(seconds: 240),
            reasoningEffort: (_, __) async => testEffort),
      ));
      try {
        for (final recipe in recipes) {
          final file = answerFile(answers, model, recipe);
          if (file.existsSync()) continue;
          final build = await libs.material.build(recipe.brief, language: 'de');
          if (build is! StoryRequestReady) {
            stdout.writeln('${recipe.storyId(model)}: too much material');
            continue;
          }
          final estimate = await author.estimateCostUsd(build.request) ?? 0.02;
          if (spent + estimate > budgetUsd) {
            stdout.writeln('Budget: stopped before ${recipe.storyId(model)} '
                '(\$${spent.toStringAsFixed(4)} spent, estimate '
                '\$${estimate.toStringAsFixed(4)})');
            return;
          }
          final before = (keeper.costUsd, tokens.input, tokens.output);
          final date = DateTime.now().toUtc();
          try {
            final story = await author.write(build.request);
            spent += keeper.costUsd - before.$1;
            file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(
                testAnswerRecord(recipe, model, story,
                    date: date,
                    inputTokens: tokens.input - before.$2,
                    outputTokens: tokens.output - before.$3)));
            stdout.writeln('${recipe.storyId(model)}: '
                '${story.script.scenes.length} scenes, ${story.sends} sends, '
                '${story.asked.length} wishes, '
                '\$${(keeper.costUsd - before.$1).toStringAsFixed(4)} '
                '(total \$${spent.toStringAsFixed(4)})');
          } on AuthorProblem catch (problem) {
            spent += keeper.costUsd - before.$1;
            File('${dir.path}/${recipe.storyId(model)}.problem.json')
                .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
              'story': recipe.storyId(model),
              'problem': problem.runtimeType.toString(),
              'detail': problem.toString(),
              'costUsd': problem.costUsd,
              'sends': problem.sends,
              'answer': problem.answer,
            }));
            stdout.writeln('${recipe.storyId(model)}: ${problem.runtimeType} '
                '(total \$${spent.toStringAsFixed(4)})');
          }
        }
      } finally {
        privacy += keeper.privacyViolations;
        calls += keeper.calls;
      }
    }
  } finally {
    stdout.writeln('This run: $calls requests, \$${spent.toStringAsFixed(4)} '
        'reported; privacy violations: $privacy');
    expect(privacy, 0);
  }
}

/// Adds up the tokens every chat completion reports.
final class _Tokens extends http.BaseClient {
  _Tokens(this._inner);

  final http.Client _inner;
  int input = 0, output = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (!request.url.path.endsWith('/chat/completions')) return response;
    final bytes = await response.stream.toBytes();
    try {
      final usage = (jsonDecode(utf8.decode(bytes)) as Map)['usage'];
      if (usage is Map) {
        input += (usage['prompt_tokens'] as num?)?.toInt() ?? 0;
        output += (usage['completion_tokens'] as num?)?.toInt() ?? 0;
      }
    } on Object {
      // Not JSON: no tokens counted.
    }
    return http.StreamedResponse(Stream.value(bytes), response.statusCode,
        headers: response.headers,
        reasonPhrase: response.reasonPhrase,
        request: response.request);
  }

  @override
  void close() => _inner.close();
}

final class _Consent implements ConsentCheck {
  const _Consent();

  @override
  Future<bool> hasCurrentConsent() async => true;
}

final class _Key implements KeyStore {
  const _Key(this._key);

  final String _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) => throw UnsupportedError('read only');

  @override
  Future<void> delete() => throw UnsupportedError('read only');
}

final class _Model implements ModelChoice {
  const _Model(this.model);

  final String model;

  @override
  Future<String> modelFor(AiModelSlot slot) async => model;
}
