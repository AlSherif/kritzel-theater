// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'ai_scan_eval.dart' show RecordingClient;
import 'effect_structure_eval.dart' show shippedEffectVocabulary;
import 'lights_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';

/// The lights check (plan writer-lights, T3): real, paid text requests through the app's own
/// writer on the sixteen prompts of `lights_eval.dart`, made-up drawings' material only.
/// Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the
/// repository root (the key never enters a file or a log), one round per folder:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_LIGHTS_ROUND=round-1 KRITZEL_EVAL_BUDGET_USD=0.14 \
///   flutter test test/eval/lights_eval_test.dart
/// ```
///
/// `KRITZEL_EVAL_MODELS` overrides the models (default: the app's story model of
/// `assets/ai_access/models.json`, then the two cheapest of `test/eval/story_models.json`, free
/// ones first); `KRITZEL_LIGHTS_PROMPTS` filters the prompt ids; `KRITZEL_EVAL_AUDIENCE` is the
/// audience the requests go out under (default `child`). Scoring (no request):
/// `KRITZEL_LIGHTS_SCORE=round-1` writes `build/eval/writer-lights/round-1/lights.json`, the
/// counts, thresholds, choices and invented words by model.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final round = env['KRITZEL_LIGHTS_ROUND'];
  List<String> list(String? value) => [
        for (final v in (value ?? '').split(','))
          if (v.trim().isNotEmpty) v.trim(),
      ];

  test('a round of the lights check', () async {
    HttpOverrides.global = null; // real network for this run only
    final only = list(env['KRITZEL_LIGHTS_PROMPTS']).toSet();
    final override = list(env['KRITZEL_EVAL_MODELS']);
    final file =
        jsonDecode(File('test/eval/story_models.json').readAsStringSync())
            as Map<String, Object?>;
    final app =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    final jobs = await runStoryEvaluation(
      StoryEvalConfig(
        apiKey: key!,
        models: override.isNotEmpty
            ? override
            : lightsModels([
                for (final m in file['models']! as List)
                  m as Map<String, Object?>
              ], defaultModel: app['story']! as String),
        prompts: [
          for (final p in lightsWriterPrompts())
            if (only.isEmpty || only.contains(p.id)) p
        ],
        flows: const [Flow.write],
        budgetUsd: double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.05'),
        concurrency: int.parse(env['KRITZEL_EVAL_CONCURRENCY'] ?? '4'),
        out: '$lightsOut/$round',
        audience: env['KRITZEL_EVAL_AUDIENCE'] ?? 'child',
      ),
      inputs: buildInputs(loadInputPhotos()),
      http: () => RecordingClient(http.Client(), key),
      progress: stdout.writeln,
    );
    expect(jobs, isNotEmpty);
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || round == null || round.isEmpty
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_LIGHTS_ROUND '
                  '(costs money)'
              : false),
      timeout: Timeout.none);

  final score = env['KRITZEL_LIGHTS_SCORE'];
  test('scores a round', () {
    final scores = scoreLights('$lightsOut/$score', shippedEffectVocabulary());
    expect(scores, isNotEmpty);
    File('$lightsOut/$score/lights.json').writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert(lightsReport(scores)));
    for (final MapEntry(key: model, value: s) in scores.entries) {
      stdout.writeln(model);
      for (final t in lightsThresholds(s.counts)) {
        stdout
            .writeln('  ${t.met ? 'met' : 'MISSED'}: ${t.name}: ${t.measured}');
      }
    }
  },
      skip: score == null || score.isEmpty
          ? 'KRITZEL_LIGHTS_SCORE is not set'
          : false);
}
