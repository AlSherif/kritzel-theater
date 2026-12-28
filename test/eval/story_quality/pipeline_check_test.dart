// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';

import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show storyInputsSkip;
import 'ledger.dart';
import 'matrix.dart';
import 'pipeline_check.dart';

/// The live check of the writer's pipeline (plan writer-pipeline, T7; costs money, run by the
/// owner or with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… flutter test test/eval/story_quality/pipeline_check_test.dart
///
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id (`little-tone-funny,…`): a first
///   look that the rig works, or the stories a run lost to the network.
///
/// The app's `WriteStory` writes 16 stories on made-up drawings with the app's models, four for
/// each audience, under the gateway's preambles and word check. The run's cap is what the plan
/// has left of its cap in `budget.json` by the ledger; the run appends its row to
/// `docs/evaluations/story-quality.md`. Everything written goes to
/// `build/eval/story-quality/pipeline-check/`; the report there holds numbers only.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];

  test('the pipeline\'s live check: 16 stories, four for each audience',
      () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final provider =
        OpenAiCompatibleProvider(http: RecordingClient(http.Client(), key!));
    final models = ShippedModels.load();
    final matrix = Matrix.load();
    final only = {
      for (final id in (env['KRITZEL_PIPELINE_CHECK_JOBS'] ?? '').split(','))
        if (id.trim().isNotEmpty) id.trim(),
    };
    final jobs = [
      for (final job in pipelineCheckJobs(matrix))
        if (only.isEmpty || only.contains(job.id)) job,
    ];
    expect(jobs, isNotEmpty);
    final budget = await startPlanRun(
        plan: pipelineCheckPlan,
        round: pipelineCheckRound,
        keyStatus: () => provider.keyStatus(key));
    stdout.writeln('Cap of this run: ${budget.capUsd.toStringAsFixed(4)} USD; '
        'writer ${models.of(AiModelSlot.writer)}, '
        'stager ${models.of(AiModelSlot.story)}');
    var sent = 0.0;
    try {
      final results = await runPipelineCheck(
        apiKey: key,
        jobs: jobs,
        inputs: setMInputs(matrix.setMDefault),
        http: http.Client.new,
        models: models,
        capUsd: budget.capUsd,
        words: bundledWordLists(),
        onSpend: (usd) {
          sent += usd;
          budget.settle(0, usd);
        },
        say: stdout.writeln,
      );
      stdout.writeln(const JsonEncoder.withIndent(' ')
          .convert(pipelineCheckReport(results)));
    } finally {
      // The key's own count lags behind the last sends: wait until two reads agree.
      var last = -1.0;
      for (var i = 0; i < 18 && sent > 0; i++) {
        await Future<void>.delayed(const Duration(seconds: 10));
        final double now;
        try {
          now = (await provider.keyStatus(key)).usageUsd;
        } on Object {
          break;
        }
        if (now == last) break;
        last = now;
      }
      final row = await budget.finish(
          note: 'the live check, ${jobs.length} '
              '${jobs.length == 1 ? 'story' : 'stories'}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY (costs money; run by the owner)'
              : false),
      timeout: Timeout.none);
}
