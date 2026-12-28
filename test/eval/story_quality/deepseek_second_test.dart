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

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show storyInputsSkip;
import 'cards/deepseek_play_cards.dart';
import 'deck_check.dart' show criticQuestions;
import 'deepseek_check_test.dart' show withWriter;
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'pipeline_check.dart';
import 'story_text.dart';

/// The second DeepSeek test (plan new-cards, the owner 2026-12-28: "yes, run the second
/// DeepSeek test"; costs money, run with the owner's eval key):
///
///     KRITZEL_EVAL_OPENROUTER_KEY=… KRITZEL_DS2_ARM=thinking|fitted|shipped \
///         flutter test test/eval/story_quality/deepseek_second_test.dart
///
/// The pipeline's live check (`pipeline_check.dart`) on 24 cells of set M, six for each
/// audience: plan writer-pipeline's 16 and [moreCells]. The arms:
///
/// - `thinking`: `deepseek/deepseek-v4-pro` at the shipped writer's effort (`low`) with room
///   to finish its thinking: the playwright's requests go out with [roomTokens] output tokens
///   in place of the app's 10,000 (changed on the wire, here only).
/// - `fitted`: the same model at the effort `none`, with the step cards of
///   `cards/deepseek_play_cards.dart` (a candidate; the app's cards are not changed).
/// - `shipped`: the app's own writer, for the cells plan writer-pipeline didn't write.
///
/// Everything written goes to `build/eval/story-quality/deepseek-check-2/<arm>/`; each run
/// appends its row to the ledger under `deepseek-check-2`.
///
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id.
/// - `KRITZEL_DS2_CAP`: this run's own cap in USD, below what the plan has left.
/// - `KRITZEL_DS2_LANES`: how many stories are written at a time (4): every send in flight
///   holds its reserve, so a run close to its cap writes one at a time.
const plan = 'deepseek-check-2';
const deepSeek = 'deepseek/deepseek-v4-pro';
const roomTokens = 32000;
const _out = 'build/eval/story-quality/deepseek-check-2';

/// The eight cells added to plan writer-pipeline's 16: what was left of round 1's subset of
/// the matrix, two for each audience, all at the short length.
const moreCells = <String, List<(String cell, bool full)>>{
  'little': [('idea-02', false), ('pair-dreamy-musical', false)],
  'child': [('pair-spooky-fairyTale', false), ('tone-unbearablyBoring', false)],
  'teen': [('pair-unbearablyBoring-rhyme', false), ('idea-04', false)],
  'adult': [('pair-sarcastic-fable', false), ('tone-sarcastic', false)],
};

/// Sends the chat requests for [model] with [maxTokens] output tokens.
final class _Room extends http.BaseClient {
  _Room(this._inner, this.model, this.maxTokens);

  final http.Client _inner;
  final String model;
  final int maxTokens;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request is http.Request &&
        request.url.path.endsWith('/chat/completions')) {
      final body = jsonDecode(request.body) as Map<String, Object?>;
      if (body['model'] == model) {
        return _inner.send(http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = jsonEncode({...body, 'max_tokens': maxTokens}));
      }
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final arm = env['KRITZEL_DS2_ARM'];

  test('the second DeepSeek test: one arm on the 24 cells', () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final provider =
        OpenAiCompatibleProvider(http: RecordingClient(http.Client(), key!));
    final shipped =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    final models = ShippedModels(switch (arm) {
      'thinking' => withWriter(shipped, deepSeek),
      'fitted' => withWriter(shipped, deepSeek, effort: 'none'),
      'shipped' => shipped,
      _ => throw ArgumentError.value(arm, 'KRITZEL_DS2_ARM'),
    });
    final matrix = Matrix.load();
    final only = {
      for (final id in (env['KRITZEL_PIPELINE_CHECK_JOBS'] ?? '').split(','))
        if (id.trim().isNotEmpty) id.trim(),
    };
    final jobs = [
      for (final job in pipelineCheckJobs(matrix, more: moreCells))
        if (only.isEmpty || only.contains(job.id)) job,
    ];
    expect(jobs, isNotEmpty);
    final budget = await startPlanRun(
        plan: plan, round: 'ds2', keyStatus: () => provider.keyStatus(key));
    final own = double.tryParse(env['KRITZEL_DS2_CAP'] ?? '');
    final cap = own != null && own < budget.capUsd ? own : budget.capUsd;
    final writer = models.of(AiModelSlot.writer);
    stdout.writeln('Cap of this run: ${cap.toStringAsFixed(4)} USD; arm $arm: '
        'writer $writer '
        '(effort ${await models.effort(AiModelSlot.writer, writer)}), '
        'stager ${models.of(AiModelSlot.story)}');
    var sent = 0.0;
    try {
      final results = await runPipelineCheck(
        apiKey: key,
        jobs: jobs,
        inputs: setMInputs(matrix.setMDefault),
        http: arm == 'thinking'
            ? () => _Room(http.Client(), deepSeek, roomTokens)
            : http.Client.new,
        models: models,
        capUsd: cap,
        words: bundledWordLists(),
        out: '$_out/$arm',
        lanes: int.tryParse(env['KRITZEL_DS2_LANES'] ?? '') ?? 4,
        deck: arm == 'fitted' ? fittedToDeepSeek(shippedCraftDeck) : null,
        reserveOutputTokens: arm == 'thinking' ? 20000 : 6000,
        completionTimeout: Duration(seconds: arm == 'thinking' ? 900 : 240),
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
          note: 'the arm $arm ($writer), ${jobs.length} '
              '${jobs.length == 1 ? 'story' : 'stories'}');
      if (row.spentUsd > 0 || budget.spentUsd > 0) appendLedgerRow(row);
      stdout.writeln('Ledger: ${row.markdown}');
      provider.close();
    }
  },
      skip: storyInputsSkip ??
          (key == null || key.isEmpty || arm == null
              ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_DS2_ARM '
                  '(costs money; run by the owner)'
              : false),
      timeout: Timeout.none);

  test('the fitted cards keep the shipped craft and the cards\' slots', () {
    final fitted = fittedToDeepSeek(shippedCraftDeck);
    expect(fitted.cards.length, shippedCraftDeck.cards.length);
    expect(fitted.core, shippedCraftDeck.core);
    // The dealt cards read the same as the shipped deck's, device notes included.
    for (final card in [...fitted.tones, ...fitted.genres]) {
      expect(fitted.textFor(card, 'child'),
          shippedCraftDeck.textFor(card, 'child'),
          reason: card.id);
    }
    expect(fitted.step('plan'), shippedCraftDeck.step('plan'));
    expect(fitted.step('play'),
        allOf(contains('{language}'), contains('{length}')));
    expect(
        fitted.step('planAndPlay'),
        allOf(
            contains('{plan}'), contains('{play}'), contains('=== PLAY ===')));
    for (final id in fittedLengths.keys) {
      expect(fitted.step(id), isNot(shippedCraftDeck.step(id)));
    }
  });

  test('the 24 cells: six for each audience, the first 16 as before', () {
    final matrix = Matrix.load();
    final jobs = pipelineCheckJobs(matrix, more: moreCells);
    expect(jobs.length, 24);
    expect({for (final j in jobs) j.id}.length, 24);
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      expect(jobs.where((j) => j.audience == audience).length, 6);
    }
    final before = pipelineCheckJobs(matrix);
    for (final (i, job) in before.indexed) {
      expect((jobs[i].id, jobs[i].input, jobs[i].language),
          (job.id, job.input, job.language));
    }
  });

  byHand();
}

/// The arms' output folders. The shipped writer's 24 are plan writer-pipeline's second run of
/// 16 and this test's eight.
const _arms = {
  'G': [
    'build/eval/story-quality/pipeline-check/run-2',
    '$_out/shipped',
  ],
  'A': ['$_out/fitted'],
  'T': ['$_out/thinking'],
};

/// The valid stories of [arm], by job id, as judged texts with the id `<arm>~<job>`.
Map<String, JudgedText> _storiesOf(String arm) {
  final out = <String, JudgedText>{};
  for (final dir in _arms[arm]!) {
    if (!Directory(dir).existsSync()) continue;
    final files = Directory(dir)
        .listSync()
        .whereType<File>()
        .where(
            (f) => f.path.endsWith('.json') && !f.path.endsWith('report.json'))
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
  }
  return out;
}

/// By hand, 0 USD (everything stays below build/):
///
/// - `DS2_CRITIC=1`: the blind critic's selection for `critic_brief.dart`: every valid story
///   of the three arms, and per cell every pair among its stories, so that no story stands in
///   more pairs than the others of its cell (the first test's list showed the shipped
///   writer's by that).
/// - `DS2_OWNER_ARM=A|T`: the owner's 24 pairs, six for each audience, that arm against the
///   shipped writer, as `pairs-ds2.html` with its key.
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
    final cells = {for (final m in arms.values) ...m.keys}.toList()..sort();
    File('$_out/critic-selection.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'round': 'ds2',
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
        for (final cell in cells)
          for (final (i, a) in _arms.keys.indexed)
            for (final b in _arms.keys.skip(i + 1))
              if ((arms[a]![cell], arms[b]![cell]) case (final x?, final y?))
                [x.id, y.id],
      ],
      'questions': criticQuestions,
    }));
    stdout.writeln({for (final e in arms.entries) e.key: e.value.length});
  }, skip: env['DS2_CRITIC'] == null ? 'needs DS2_CRITIC' : false);

  test('by hand: the owner\'s 24 pairs', () {
    final g = _storiesOf('G'), other = _storiesOf(env['DS2_OWNER_ARM']!);
    final chosen = <StoryPair>[];
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      final pairs = [
        for (final MapEntry(key: job, value: a) in g.entries)
          if (a.audience == audience)
            if (other[job] case final b?) StoryPair(a, b),
      ];
      expect(pairs.length, 6, reason: audience);
      chosen.addAll(pairs);
      double ratio(StoryPair p) =>
          (p.a.words < p.b.words ? p.a.words : p.b.words) /
          (p.a.words > p.b.words ? p.a.words : p.b.words);
      stdout.writeln('$audience: ${[
        for (final p in pairs) '${p.a.cell} ${ratio(p).toStringAsFixed(2)}',
      ].join(', ')}');
    }
    // The other writer stands left in three of each audience's six pairs, in no regular
    // order (the page puts a pair's `a` left on every other pair).
    const otherLeft = {0, 3, 4, 7, 8, 11, 13, 14, 17, 18, 20, 23};
    final page = pairsPage(
        round: 'ds2',
        count: chosen.length,
        inputs: [for (final p in chosen) PairInput.ofTexts(p.a, p.b)],
        differs: 'the playwright\'s model and the step cards fitted to it; '
            'the drawing, the cell, the audience, the language and the '
            'stager are the same.',
        pairs: [
          for (final (i, p) in chosen.indexed)
            i.isEven == otherLeft.contains(i)
                ? StoryPair(p.b, p.a, id: p.id)
                : p,
        ]);
    // One folder per arm: the first page's key stays (the owner's code is read against it).
    final arm = env['DS2_OWNER_ARM']!;
    final files = page.writeTo(arm == 'A' ? _out : '$_out/owner-$arm');
    stdout.writeln(files.page.path);
  }, skip: env['DS2_OWNER_ARM'] == null ? 'needs DS2_OWNER_ARM' : false);
}
