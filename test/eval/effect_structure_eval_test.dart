// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'ai_scan_eval.dart' show RecordingClient, evalModels;
import 'effect_structure_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';
import '../support/test_photos.dart' show loadTruth, onCommittedPhotos;

/// The structure rounds of plan effects-round-2 (T3): real, paid text requests through the
/// app's writer with an arm's effect menu. Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set;
/// CI never sets it. The real-set jobs run with `KRITZEL_PHOTOS_DIR` on the owner's
/// `samples/real-set`, the made-up jobs without it (two runs per arm). Raw answers only outside
/// the repository:
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_PHOTOS_DIR=<samples/real-set> KRITZEL_EFFECT_ARMS=s1,s2,s3,s2u \
///   KRITZEL_EFFECT_OUT=../kritzel-theater-evaldata/effects-round-2/round-1 \
///   KRITZEL_EVAL_BUDGET_USD=0.15 flutter test test/eval/effect_structure_eval_test.dart
/// ```
///
/// `KRITZEL_EFFECT_JOBS` filters the job ids; `KRITZEL_EFFECT_PILOT=1` runs one job per arm.
/// Rounds 3 and 4 (T12) run the app's own format 3 writer on job set J30:
/// `KRITZEL_EFFECT_ARMS=app KRITZEL_EFFECT_JOBSET=j30`.
/// The shadow rounds (plan shadows, T9) run it on job set JS16:
/// `KRITZEL_EFFECT_ARMS=app KRITZEL_EFFECT_JOBSET=js16`.
/// Scoring (no request): `KRITZEL_EFFECT_SCORE=<round folder>` writes the counts per arm and
/// model to `build/effect_structure/<round>.json` (for the arm `app` also what the mapper made of
/// the answers, under `app-written`; with `KRITZEL_EFFECT_JOBSET=js16` the shadow scores, under
/// `app-shadows`).
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  List<String> list(String? value) => [
        for (final v in (value ?? '').split(','))
          if (v.trim().isNotEmpty) v.trim(),
      ];

  test('the structure round', () async {
    HttpOverrides.global = null; // real network for this run only
    final arms = [
      for (final a in list(env['KRITZEL_EFFECT_ARMS'] ?? 's2'))
        EffectArm.values.byName(a),
    ];
    final only = list(env['KRITZEL_EFFECT_JOBS']).toSet();
    final jobSet = switch (env['KRITZEL_EFFECT_JOBSET']) {
      'j30' => j30,
      'js16' => js16,
      _ => j16,
    };
    var jobs = [
      for (final j in jobSet)
        if (j.realSet == !onCommittedPhotos &&
            (only.isEmpty || only.contains(j.id)))
          j,
    ];
    if (env['KRITZEL_EFFECT_PILOT'] == '1') jobs = [jobs.last];
    final folderNames = [for (final t in loadTruth()) t.name];
    jobs = [
      for (final j in jobs)
        (
          id: j.id,
          photo: jobPhoto(j, folderNames),
          realSet: j.realSet,
          language: j.language,
          text: j.text,
          labels: j.labels,
        ),
    ];
    final inputs =
        folderInputs(loadInputPhotos(names: {for (final j in jobs) j.photo}));
    final out = env['KRITZEL_EFFECT_OUT']!;
    final budget = double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.02');
    var spent = 0.0;
    for (final arm in arms) {
      final run = await runStoryEvaluation(
        StoryEvalConfig(
          apiKey: key!,
          models: evalModels(
              override: env['KRITZEL_EVAL_MODELS'] ??
                  'meta/muse-ember-1.1@low,anthropic/claude-haiku-5.5@low',
              file: 'test/eval/story_models.json'),
          prompts: [for (final j in jobs) armPrompt(j, arm)],
          flows: const [Flow.write],
          budgetUsd: budget - spent,
          concurrency: int.parse(env['KRITZEL_EVAL_CONCURRENCY'] ?? '4'),
          out: '$out/${arm.name}',
          request: arm == EffectArm.s2u
              ? (input, prompt) => requestOf(input, prompt, withLights: false)
              : null,
        ),
        inputs: inputs,
        http: () => RecordingClient(http.Client(), key),
        progress: stdout.writeln,
      );
      spent += run.fold<double>(0, (s, j) => s + j.costUsd);
    }
    stdout.writeln('Spent in this run: \$${spent.toStringAsFixed(4)}');
  },
      skip: key == null || key.isEmpty || env['KRITZEL_EFFECT_OUT'] == null
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_EFFECT_OUT (costs money)'
          : false,
      timeout: Timeout.none);

  final score = env['KRITZEL_EFFECT_SCORE'];
  test('scores a round', () {
    final vocabulary = shippedEffectVocabulary();
    final shadows = env['KRITZEL_EFFECT_JOBSET'] == 'js16';
    final jobs = shadows ? js16 : j30;
    final scores = {
      for (final arm in EffectArm.values)
        if (Directory('$score/${arm.name}').existsSync())
          arm.name: scoreRecords('$score/${arm.name}', jobs, vocabulary),
      if (Directory('$score/app').existsSync())
        'app-written': scoreWrittenStories('$score/app', vocabulary),
      if (shadows && Directory('$score/app').existsSync())
        'app-shadows': scoreShadowStories('$score/app', js16),
    };
    final name = score!.split('/').where((p) => p.isNotEmpty).last;
    File('build/effect_structure/$name.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(scores));
    expect(scores, isNotEmpty);
  },
      skip: score == null || score.isEmpty
          ? 'KRITZEL_EFFECT_SCORE is not set'
          : false);
}
