// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show AiModelSlot;
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart'
    show ScriptedStory;

import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show storyInputsSkip;
import 'deck_check.dart' show criticQuestions;
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'pipeline_check.dart';
import 'story_text.dart';

/// Another model as the playwright (plan new-cards, the owner's added step of 2026-12-28; costs
/// money, run with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… KRITZEL_WRITER_MODEL=deepseek/deepseek-v4.1-flash \
///         flutter test test/eval/story_quality/deepseek_check_test.dart
///
/// The pipeline's live check (`pipeline_check.dart`: the app's `WriteStory`, its gateway, its
/// word check, the 16 cells of set M) with one thing changed: the model of the slot `writer`,
/// at the reasoning effort the shipped writer has. The shipped stager stages. Everything
/// written goes to `build/eval/story-quality/deepseek-check/<model>/`; the run appends its row
/// to the ledger under `deepseek-check`.
///
/// - `KRITZEL_WRITER_EFFORT`: the playwright's reasoning effort (`none`, `minimal`, `low`, …)
///   in place of the shipped writer's.
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final writer = env['KRITZEL_WRITER_MODEL'];
  final effort = env['KRITZEL_WRITER_EFFORT'];

  test('the live check\'s 16 stories with another playwright', () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final provider =
        OpenAiCompatibleProvider(http: RecordingClient(http.Client(), key!));
    final models = ShippedModels(withWriter(
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>,
        writer!,
        effort: effort));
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
        plan: 'deepseek-check',
        round: 'ds',
        keyStatus: () => provider.keyStatus(key));
    stdout.writeln('Cap of this run: ${budget.capUsd.toStringAsFixed(4)} USD; '
        'writer ${models.of(AiModelSlot.writer)} '
        '(effort ${await models.effort(AiModelSlot.writer, writer)}), '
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
        out: 'build/eval/story-quality/deepseek-check/'
            '${writer.replaceAll(RegExp('[^a-z0-9.]+'), '-')}'
            '${effort == null ? '' : '-$effort'}',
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
          note: 'the writer $writer'
              '${effort == null ? '' : ' at effort $effort'}, ${jobs.length} '
              '${jobs.length == 1 ? 'story' : 'stories'}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || writer == null || writer.isEmpty
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_WRITER_MODEL '
                  '(costs money; run by the owner)'
              : false),
      timeout: Timeout.none);

  byHand();
}

/// The arms' output folders: plan writer-pipeline's second run of 16 (the shipped writer) and
/// the two DeepSeek models with their reasoning off.
const _arms = {
  'G': 'build/eval/story-quality/pipeline-check/run-2',
  'F': '$_out/deepseek-deepseek-v4.1-flash-none',
  'P': '$_out/deepseek-deepseek-v4-pro-none',
};
const _out = 'build/eval/story-quality/deepseek-check';

/// The valid stories of [arm], by job id, as judged texts with the id `<arm>~<job>`.
Map<String, JudgedText> _storiesOf(String arm) {
  final out = <String, JudgedText>{};
  final files = Directory(_arms[arm]!)
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json') && !f.path.endsWith('report.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    if (json['valid'] != true) continue;
    final story = decodeStory(json['story']);
    final job = json['id']! as String;
    out[job] = JudgedText.ofStory(
        StoryFile('$arm~$job', story.title, story.language,
            (story.content as ScriptedStory).script),
        writer: arm,
        cell: job,
        audience: json['audience']! as String);
  }
  return out;
}

/// By hand, 0 USD (everything stays below build/):
///
/// - `DS_CRITIC=1`: the blind critic's selection (every valid story of the three arms; per
///   cell the shipped writer's story against each DeepSeek model's) for `critic_brief.dart`.
/// - `DS_OWNER_ARM=F|P`: the owner's twelve pairs, three for each audience, that arm against
///   the shipped writer, as `pairs-ds.html` with its key.
void byHand() {
  final env = Platform.environment;
  test('by hand: the critic\'s selection', () {
    final arms = {for (final arm in _arms.keys) arm: _storiesOf(arm)};
    final texts = Directory('$_out/texts')..createSync(recursive: true);
    String fileOf(JudgedText t) =>
        '${texts.path}/${t.id.replaceAll('~', '-')}.txt';
    for (final t in arms.values.expand((m) => m.values)) {
      File(fileOf(t)).writeAsStringSync(t.stageText ?? t.text);
    }
    File('$_out/critic-selection.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'round': 'ds',
      'stories': [
        for (final MapEntry(key: arm, value: stories) in arms.entries)
          for (final t in stories.values)
            {
              'id': t.id,
              'arm': arm,
              'audience': t.audience,
              'language': t.language,
              'file': fileOf(t),
            },
      ],
      'pairs': [
        for (final MapEntry(key: job, value: g) in arms['G']!.entries)
          for (final arm in ['F', 'P'])
            if (arms[arm]![job] case final other?) [g.id, other.id],
      ],
      'questions': criticQuestions,
    }));
  }, skip: env['DS_CRITIC'] == null ? 'needs DS_CRITIC' : false);

  test('by hand: the owner\'s twelve pairs', () {
    final g = _storiesOf('G'), other = _storiesOf(env['DS_OWNER_ARM']!);
    final chosen = <StoryPair>[];
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      // The three pairs closest in length (the verbosity bias).
      final pairs = [
        for (final MapEntry(key: job, value: a) in g.entries)
          if (a.audience == audience)
            if (other[job] case final b?) StoryPair(a, b),
      ];
      double ratio(StoryPair p) =>
          (p.a.words < p.b.words ? p.a.words : p.b.words) /
          (p.a.words > p.b.words ? p.a.words : p.b.words);
      pairs.sort((x, y) => ratio(y).compareTo(ratio(x)));
      expect(pairs.length, greaterThanOrEqualTo(3), reason: audience);
      chosen.addAll(pairs.take(3));
      stdout.writeln('$audience: ${[
        for (final p in pairs.take(3))
          '${p.a.cell} ${ratio(p).toStringAsFixed(2)}',
      ].join(', ')}');
    }
    // The other writer stands left in six of the twelve pairs, in no regular order (the page
    // puts a pair's `a` left on every other pair).
    const otherLeft = {0, 3, 4, 7, 9, 10};
    final page = pairsPage(
        round: 'ds',
        inputs: [for (final p in chosen) PairInput.ofTexts(p.a, p.b)],
        differs: 'the playwright\'s model; the drawing, the cell, the '
            'audience, the language, the cards and the stager are the same.',
        pairs: [
          for (final (i, p) in chosen.indexed)
            i.isEven == otherLeft.contains(i)
                ? StoryPair(p.b, p.a, id: p.id)
                : p,
        ]);
    final files = page.writeTo(_out);
    stdout.writeln(files.page.path);
  }, skip: env['DS_OWNER_ARM'] == null ? 'needs DS_OWNER_ARM' : false);
}

/// The shipped model choice [shipped] with [writer] in the slot `writer`, at [effort] or else
/// the shipped writer's reasoning effort.
Map<String, Object?> withWriter(Map<String, Object?> shipped, String writer,
    {String? effort}) {
  final reasoning = (shipped['reasoning']! as Map).cast<String, Object?>();
  final efforts = (reasoning['writer']! as Map).cast<String, Object?>();
  return {
    ...shipped,
    'writer': writer,
    'reasoning': {
      ...reasoning,
      'writer': {...efforts, writer: effort ?? efforts[shipped['writer']]},
    },
  };
}
