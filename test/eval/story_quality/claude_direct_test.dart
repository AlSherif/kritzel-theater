// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random;

import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_request.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/data/ai/scan_response.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart'
    show AnalysisFailure;
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../../support/test_photos.dart' show loadTruth, onCommittedPhotos;
import '../ai_scan_eval.dart' show PreparedPhoto;
import '../anthropic_provider.dart';
import '../language_check_measure.dart' show bundledWordLists;
import '../story_eval.dart' show WriterPrompt, requestOf;
import 'clean_inputs.dart';
import 'eval_inputs_test.dart' show Written, runs, usedDrawings, writtenOf;
import 'ledger.dart';
import 'pairs_page.dart';
import 'matrix.dart';
import 'pipeline_check.dart';
import 'story_text.dart';

/// The Anthropic API check (2026-12-29; the owner: "yes, run the measurements. if possible
/// also give me an updated version of [the pairs page] where i have three choices for each
/// story (same inputs) the third choice being our new haiku/sonnet platform api combo"). It
/// costs money from the owner's Anthropic credit (not the eval key), with a hard cap of
/// [hardCaps]' 2 USD over all its runs:
///
///     ANTHROPIC_ACCESS_TOKEN="$(ant auth print-credentials --access-token)" \
///         KRITZEL_CLAUDE_RUN=<run> flutter test test/eval/story_quality/claude_direct_test.dart
///
/// The token is short-lived and goes only into the requests' `Authorization` header. The
/// runs ([claudeRuns]):
///
/// - `writers-C`: the 24 cells of eval-inputs' writers' run (the very jobs `writers-G` and
///   `writers-A` were written from), through the app's own pipeline with Sonnet 5.6 writing
///   the play and Haiku 5.5 staging it, the shipped cards; one sample (a cell's samples send
///   the same request). Run on the code the two were written with: commit 27560b4d of PR
///   #263's branch, where eval-inputs' `inputs.md` of the run comes out byte for byte (the
///   PR's last commit, 0a420d62, changed the writer's request after the runs; its stored
///   `request-hashes-before-merge.json` is of c3187635, before the fact-cards merge). Before
///   any send it checks every job's playwright request against the hashes of that code
///   ([KRITZEL_CLAUDE_HASHES], eval-inputs' hash tool's scheme, which leaves the length out),
///   and while it runs, that what goes out to the playwright is that request (at the job's
///   length) unchanged after the gateway's preamble.
/// - `haiku-8`, `sonnet-8`: eight of those cells, two for each audience, one model for both
///   steps (2026-12-29: `sonnet-8` on three of them, one each for the little ones, children
///   and teens, as far as the hard cap reached).
/// - `scan-haiku`, `scan-sonnet`: the app's scan request (`scanRequest` on the image the app
///   prepares) on up to ten made-up photos, read with the app's own parser; the image's tokens
///   from the free token counter.
///
/// The reasoning effort is the app's own for the Claude model it lists
/// (`assets/ai_access/models.json`, `anthropic/claude-haiku-5.5`: low for the writer and the
/// stager, medium for the scan), as `output_config.effort` with adaptive thinking.
///
/// Stories and answers go below `build/eval/story-quality/claude-direct/` (git-ignored);
/// each run appends its row under the ledger's "Anthropic credit ledger"
/// (`KRITZEL_CLAUDE_LEDGER`: another file, e.g. the branch's when run in a second checkout).
///
/// - `KRITZEL_CLAUDE_CAP`: this run's own cap in USD, below what the hard cap has left.
/// - `KRITZEL_PIPELINE_CHECK_JOBS`: only these stories, by id.
/// - `KRITZEL_CLAUDE_PHOTOS`: how many photos a scan run takes (10).
///
/// Plan claude-judges (2026-12-29; the owner: "yes, run both tests now. you know what you can
/// also do? have fable judges judge all of them per the api") adds two writers on the same 24
/// cells, on the same code and with the same request check, under its own hard cap of
/// [hardCaps]' 12 USD (shared with the judges, `five_judges_test.dart`):
///
/// - `writers-S`: Sonnet 5.5 writes the play at the app's effort (low), Haiku 5.5 stages it.
/// - `writers-H`: Haiku 5.5 writes and stages at effort high.
/// - `writers-H2`: as `writers-H`, with `max_tokens` raised to 32,000 for both steps (in `H`
///   the thinking filled the app's limit before any answer).
const hardCaps = {'claude-direct': 2.00, 'claude-judges': 12.00};
const _root = 'build/eval/story-quality';
const sonnet = 'claude-sonnet-5-6',
    sonnet55 = 'claude-sonnet-5-5',
    haiku = 'claude-haiku-5-5';

/// The hashes of the writers' playwright requests on the code they were written with
/// (eval-inputs' hash tool, `INPUTS_HASH=writers-G`, run there; not in git).
final storedHashes = Platform.environment['KRITZEL_CLAUDE_HASHES'] ??
    'build/eval/story-quality/eval-inputs/writers-G/request-hashes-run-state.json';

/// One run: its plan (whose hard cap and ledger rows it counts against), its kind, the models
/// of the writer and the stager (or the scan's model), and the effort of both steps when it is
/// not the app's own ([effort] null: the app's).
typedef ClaudeRun = ({
  String plan,
  String writer,
  String stager,
  bool scan,
  String about,
  String? effort,
  int? maxTokens,
});

/// The runs that write the 24 cells beside eval-inputs' runs (in their layout).
const besideEvalInputs = {'writers-C', 'writers-S', 'writers-H', 'writers-H2'};

const claudeRuns = <String, ClaudeRun>{
  'writers-C': (
    plan: 'claude-direct',
    effort: null,
    maxTokens: null,
    writer: sonnet,
    stager: haiku,
    scan: false,
    about: 'Sonnet 5.6 writes, Haiku 5.5 stages',
  ),
  'haiku-8': (
    plan: 'claude-direct',
    effort: null,
    maxTokens: null,
    writer: haiku,
    stager: haiku,
    scan: false,
    about: 'Haiku 5.5 writes and stages',
  ),
  'sonnet-8': (
    plan: 'claude-direct',
    effort: null,
    maxTokens: null,
    writer: sonnet,
    stager: sonnet,
    scan: false,
    about: 'Sonnet 5.6 writes and stages',
  ),
  'scan-haiku': (
    plan: 'claude-direct',
    effort: null,
    maxTokens: null,
    writer: haiku,
    stager: haiku,
    scan: true,
    about: 'the scan on Haiku 5.5',
  ),
  'scan-sonnet': (
    plan: 'claude-direct',
    effort: null,
    maxTokens: null,
    writer: sonnet,
    stager: sonnet,
    scan: true,
    about: 'the scan on Sonnet 5.6',
  ),
  'writers-S': (
    plan: 'claude-judges',
    effort: null,
    maxTokens: null,
    writer: sonnet55,
    stager: haiku,
    scan: false,
    about: 'Sonnet 5.5 writes, Haiku 5.5 stages',
  ),
  'writers-H': (
    plan: 'claude-judges',
    effort: 'high',
    maxTokens: null,
    writer: haiku,
    stager: haiku,
    scan: false,
    about: 'Haiku 5.5 writes and stages at effort high',
  ),
  // writers-H's thinking filled the app's max_tokens (10,000 for the play) in nearly every
  // story: the same requests with only max_tokens raised.
  'writers-H2': (
    plan: 'claude-judges',
    effort: 'high',
    maxTokens: 32000,
    writer: haiku,
    stager: haiku,
    scan: false,
    about: 'Haiku 5.5 writes and stages at effort high, max_tokens 32,000',
  ),
};

/// The app's reasoning effort for the Claude model it lists, per slot.
Map<String, String> appEfforts(Map<String, Object?> shipped) => {
      for (final slot in AiModelSlot.values)
        slot.name: ((shipped['reasoning'] as Map?)?[slot.name]
                as Map?)?['anthropic/claude-haiku-5.5'] as String? ??
            'low',
    };

/// The models file of a run: the app's own, with [run]'s models in the slots and the app's
/// efforts for them (or the run's own).
ShippedModels modelsOf(ClaudeRun run, Map<String, Object?> shipped) {
  final effort = {
    for (final MapEntry(:key, :value) in appEfforts(shipped).entries)
      key: run.effort ?? value,
  };
  return ShippedModels({
    'vision': run.writer,
    'story': run.stager,
    'writer': run.writer,
    'reasoning': {
      'vision': {run.writer: effort['vision']},
      'story': {run.stager: effort['story']},
      'writer': {run.writer: effort['writer']},
    },
  });
}

/// The eight cells of the one-model runs: the first and the fourth of each audience's six.
List<CheckJob> eightOf(List<CheckJob> jobs) => [
      for (final audience in ['little', 'child', 'teen', 'adult'])
        ...() {
          final mine = [
            for (final j in jobs)
              if (j.audience == audience) j,
          ];
          return [mine[0], mine[3]];
        }(),
    ];

/// The playwright's messages for [job] as the app builds them with the shipped cards, at the
/// job's length (eval-inputs' hashes leave the length out: [withLength] false).
StepMessages playwrightOf(CheckJob job, CleanInputs inputs,
    {bool withLength = true}) {
  final request = requestOf(
      inputs.inputOf(job),
      WriterPrompt(job.id, job.input, job.language, job.prompt,
          ownLines: job.ownLines,
          tone: job.tone,
          genre: job.genre,
          seed: job.idea)) as StoryRequestReady;
  return PlayPrompts(
          shippedCraftDeck,
          commissionOf(request.request,
              audience: job.audience, length: withLength ? job.length : null))
      .planAndPlay();
}

/// The hash eval-inputs stored for [job]'s playwright request (its by-hand tool's scheme).
String requestHash(CheckJob job, CleanInputs inputs) {
  final request = requestOf(
      inputs.inputOf(job),
      WriterPrompt(job.id, job.input, job.language, job.prompt,
          ownLines: job.ownLines,
          tone: job.tone,
          genre: job.genre,
          seed: job.idea)) as StoryRequestReady;
  final m = playwrightOf(job, inputs, withLength: false);
  return sha256
      .convert(utf8.encode('${m.instructions}\n----\n${m.user}\n----\n'
          '${request.request.inputText}'))
      .toString();
}

/// What all runs of [plan] spent so far (their own file below its folder).
double spentSoFar(String plan) {
  final file = File('$_root/$plan/spent.json');
  if (!file.existsSync()) return 0;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return (json['total'] as num).toDouble();
}

void addSpent(String plan, String run, double usd) {
  final file = File('$_root/$plan/spent.json')
    ..parent.createSync(recursive: true);
  final json = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
      : <String, Object?>{'total': 0.0, 'runs': <String, Object?>{}};
  final runs = Map<String, Object?>.from(json['runs']! as Map);
  runs[run] = ((runs[run] as num?) ?? 0) + usd;
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'total': (json['total']! as num) + usd,
    'runs': runs,
  }));
}

/// Sets [run]'s spend under [plan] to [usd], the total with it: for a sum that is read again in
/// full each time (the judge's batches, `five_judges_test.dart`), so it is never counted twice.
void setSpent(String plan, String run, double usd) {
  final file = File('$_root/$plan/spent.json')
    ..parent.createSync(recursive: true);
  final json = file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
      : <String, Object?>{'total': 0.0, 'runs': <String, Object?>{}};
  final runs = Map<String, Object?>.from(json['runs']! as Map)..[run] = usd;
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'total': runs.values.fold<double>(0, (a, v) => a + (v! as num)),
    'runs': runs,
  }));
}

void main() {
  final env = Platform.environment;
  final token = env['ANTHROPIC_ACCESS_TOKEN'];
  final name = env['KRITZEL_CLAUDE_RUN'];

  test('a run of the Anthropic API check', () async {
    HttpOverrides.global = null; // real network for this run only
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final run = claudeRuns[name] ??
        (throw ArgumentError.value(name, 'KRITZEL_CLAUDE_RUN'));
    final hardCapUsd = hardCaps[run.plan]!;
    final left = hardCapUsd - spentSoFar(run.plan);
    final own = double.tryParse(env['KRITZEL_CLAUDE_CAP'] ?? '');
    final cap = own != null && own < left ? own : left;
    if (cap <= 0.001) fail('the hard cap of $hardCapUsd USD is spent');
    final shipped =
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>;
    stdout.writeln('Cap of this run: ${cap.toStringAsFixed(4)} USD; $name '
        '(${run.about}); efforts ${{
      for (final MapEntry(:key, :value) in appEfforts(shipped).entries)
        key: run.effort ?? value,
    }}');
    var sent = 0.0;
    var note = '';
    final providers = <AnthropicProvider>[];
    AnthropicProvider newProvider(
        [void Function(String model, AiRequest r)? onSend]) {
      final provider = AnthropicProvider(
          http: http.Client(),
          effort: modelsOf(run, shipped).effort,
          onSend: onSend,
          minOutputTokens: run.maxTokens,
          completionTimeout:
              Duration(seconds: run.maxTokens == null ? 300 : 900));
      providers.add(provider);
      return provider;
    }

    try {
      if (run.scan) {
        note = await _scan(run, token!, cap, newProvider, (usd) => sent += usd);
      } else {
        note = await _stories(name!, run, token!, cap, shipped, newProvider,
            (usd) => sent += usd);
      }
    } finally {
      final sends = [
        for (final p in providers)
          for (final s in p.sends)
            {
              'model': s.model,
              'slot': s.slot.name,
              'status': s.status,
              'stopReason': s.stopReason,
              'refusal': s.refusalCategory,
              'ms': s.ms,
              'usage': s.usage,
              'costUsd': s.costUsd,
            },
      ];
      final bySends =
          sends.fold<double>(0, (a, s) => a + ((s['costUsd'] as num?) ?? 0));
      // A run resumed (or written in parts) adds its sends to the earlier ones.
      final file = File('$_root/${run.plan}/$name/anthropic-sends.json')
        ..createSync(recursive: true);
      final earlier = file.readAsStringSync().trim().isEmpty
          ? const <Object?>[]
          : jsonDecode(file.readAsStringSync()) as List;
      file.writeAsStringSync(
          const JsonEncoder.withIndent(' ').convert([...earlier, ...sends]));
      addSpent(run.plan, name!, bySends);
      final now = DateTime.now().toUtc();
      final row = LedgerRow(
        date: '${now.year}-${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}',
        plan: run.plan,
        round: name,
        capUsd: cap,
        spentUsd: bySends,
        balanceLeftUsd: null,
        note: 'Anthropic credit, not the OpenRouter key; $name (${run.about}), '
            '${sends.length} sends${note.isEmpty ? '' : '; $note'}',
      );
      if (bySends > 0) {
        appendLedgerRow(row,
            file: env['KRITZEL_CLAUDE_LEDGER'] ?? ledgerFile,
            under: anthropicLedgerHeading);
      }
      stdout.writeln('Ledger: ${row.markdown} (the pipeline\'s own sum: '
          '${sent.toStringAsFixed(4)})');
      for (final p in providers) {
        p.close();
      }
    }
  },
      skip: token == null || token.isEmpty || name == null
          ? 'Needs ANTHROPIC_ACCESS_TOKEN and KRITZEL_CLAUDE_RUN (costs money '
              'from the owner\'s Anthropic credit; run by hand)'
          : false,
      timeout: Timeout.none);

  test('the runs\' jobs: the writers\' 24, the eight two per audience', () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final jobs = runs(matrix, inputs)['writers-G']!.jobs;
    expect(jobs, hasLength(24));
    expect([for (final j in runs(matrix, inputs)['writers-A']!.jobs) j.id],
        [for (final j in jobs) j.id]);
    final eight = eightOf(jobs);
    expect(eight, hasLength(8));
    expect({for (final j in eight) j.id}, hasLength(8));
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      expect(eight.where((j) => j.audience == audience), hasLength(2));
    }
    final effort = appEfforts(
        jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
            as Map<String, Object?>);
    expect(effort['writer'], 'low');
    expect(effort['story'], 'low');
  });

  test('by hand: the scan image\'s tokens on both models (free)', () async {
    HttpOverrides.global = null;
    if (!onCommittedPhotos) fail('only the made-up photos');
    final count = int.tryParse(env['KRITZEL_CLAUDE_PHOTOS'] ?? '') ?? 10;
    final provider = AnthropicProvider(http: http.Client());
    final rows = <Map<String, Object?>>[];
    try {
      for (final truth in loadTruth().take(count)) {
        final photo = PreparedPhoto(truth);
        final request = scanRequest(photo.sent, 'de');
        for (final model in [haiku, sonnet]) {
          final all = await provider.countTokens(token!, model, request);
          final text = await provider.countTokens(token, model, request,
              withImages: false);
          rows.add({
            'photo': truth.name,
            'model': model,
            'inputTokens': all,
            'imageTokens': all - text,
            'imageBytes': photo.sent.length,
          });
          stdout.writeln('${truth.name} $model: $all in, ${all - text} image');
        }
      }
    } finally {
      provider.close();
    }
    File('$_root/claude-direct/scan-image-tokens.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(rows));
  },
      skip: token == null || env['CLAUDE_COUNT'] == null
          ? 'needs ANTHROPIC_ACCESS_TOKEN and CLAUDE_COUNT'
          : false,
      timeout: Timeout.none);

  test('the trio order: every writer at every place equally often', () {
    final order = trioOrder(24);
    expect(order, hasLength(24));
    for (var place = 0; place < 3; place++) {
      for (var writer = 0; writer < 3; writer++) {
        expect(order.where((p) => p[place] == writer), hasLength(8));
      }
    }
  });

  test('by hand: the owner\'s trio page, three writers on the same 24 inputs',
      () {
    final matrix = Matrix.load();
    final inputs = CleanInputs.load(usedDrawings(matrix));
    final spec = runs(matrix, inputs)['writers-G']!;
    const writers = ['writers-G', 'writers-A', 'writers-C'];
    final written = {for (final w in writers) w: writtenOf(w, spec)};
    // The samples the pairs page showed for G and A (its key), C's one sample.
    final pairsKey =
        jsonDecode(File(env['CLAUDE_TRIO_PAIRS_KEY']!).readAsStringSync())
            as Map<String, Object?>;
    final shownSample = <String, Map<String, int>>{};
    for (final pair in pairsKey['pairs']! as List) {
      for (final id in ((pair as Map)['pair'] as String).split('__vs__')) {
        final m = RegExp(r'^(writers-[A-Z])\.s(\d+)~(.+)$').firstMatch(id)!;
        (shownSample[m[3]!] ??= {})[m[1]!] = int.parse(m[2]!);
      }
    }
    Written of(String writer, String job) => written[writer]!.firstWhere((w) =>
        w.job.id == job &&
        w.sample == (shownSample[job]?[writer] ?? 1) &&
        w.story != null);
    final order = trioOrder(spec.jobs.length);
    final trios = <({String input, List<JudgedText> texts})>[];
    final shown = <PairInput>[];
    final key = <Map<String, Object?>>[];
    for (final (i, job) in spec.jobs.indexed) {
      final placed = [for (final w in order[i]) writers[w]];
      final texts = [
        for (final writer in placed)
          () {
            final w = of(writer, job.id);
            return JudgedText.ofStory(w.story!,
                writer: writer,
                cell: job.id,
                audience: job.audience,
                order: orderOf(job, inputs.castOfJob(job)));
          }(),
      ];
      trios.add((input: job.id, texts: texts));
      shown.add(
          PairInput.ofOrder(job.input, orderOf(job, inputs.castOfJob(job))));
      key.add({
        'input': job.id,
        for (final (n, writer) in placed.indexed) trioLetters[n]: writer,
        'stories': [for (final t in texts) t.id],
      });
    }
    final page = trioPage(
        round: 'inputs3',
        trios: trios,
        inputs: shown,
        differs: 'only the writer: three writers (each a model or a pair of '
            'models with its own settings; one of them with the craft cards '
            'fitted to its model) wrote for the same order. The drawing and its '
            'scan answer in the story\'s language, the cell, the audience, the '
            'language, the length and the order are the same for all three.',
        samples: 1);
    final dir = Directory(env['CLAUDE_TRIO']!)..createSync(recursive: true);
    File('${dir.path}/trio-inputs.html').writeAsStringSync(page.html);
    File('${dir.path}/trio-inputs.key.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
      'round': page.key.round,
      'code': '$trioCodePrefix-${page.key.round}-<picks>-<check>',
      'writers': {
        'writers-G': 'the shipped writer (Gemini 3.8 Flash writes, the shipped '
            'stager stages), the shipped cards',
        'writers-A': 'DeepSeek V4 Pro writes (effort none, the cards fitted to '
            'it), the shipped stager',
        'writers-C':
            'the Anthropic API: Claude Sonnet 5.6 writes (effort low), '
                'Claude Haiku 5.5 stages (effort low), the shipped cards',
      },
      'trios': key,
    }));
    stdout.writeln('${dir.path}/trio-inputs.html (${trios.length} inputs)');
  }, skip: env['CLAUDE_TRIO'] == null ? 'needs CLAUDE_TRIO' : false);
}

/// The places of the three writers for [count] inputs: the six orders of three, each as often
/// as the others (four times for 24 inputs), in a shuffled but fixed sequence, so no writer
/// stands at one place more often than another and no place tells a writer.
List<List<int>> trioOrder(int count) {
  const orders = [
    [0, 1, 2],
    [0, 2, 1],
    [1, 0, 2],
    [1, 2, 0],
    [2, 0, 1],
    [2, 1, 0],
  ];
  return [for (var i = 0; i < count; i++) orders[i % 6]]
    ..shuffle(Random(20261229));
}

/// The stories of [run]: the writers' 24 (or eight of them) through the app's pipeline.
Future<String> _stories(
    String name,
    ClaudeRun run,
    String token,
    double cap,
    Map<String, Object?> shipped,
    AnthropicProvider Function(
            [void Function(String model, AiRequest r)? onSend])
        newProvider,
    void Function(double usd) onSpend) async {
  final env = Platform.environment;
  final matrix = Matrix.load();
  final inputs = CleanInputs.load(usedDrawings(matrix));
  final all = runs(matrix, inputs)['writers-G']!.jobs;
  final only = {
    for (final id in (env['KRITZEL_PIPELINE_CHECK_JOBS'] ?? '').split(','))
      if (id.trim().isNotEmpty) id.trim(),
  };
  final jobs = [
    for (final job in besideEvalInputs.contains(name) ? all : eightOf(all))
      if (only.isEmpty || only.contains(job.id)) job,
  ];
  // The same inputs: every job's playwright request as eval-inputs stored it.
  final stored = (jsonDecode(File(storedHashes).readAsStringSync()) as Map)
      .cast<String, String>();
  final hashMatched = [
    for (final job in jobs)
      if (stored[job.id] == requestHash(job, inputs)) job.id,
  ];
  stdout.writeln('Request hashes: ${hashMatched.length} of ${jobs.length} '
      'match the hashes of the run\'s code');
  if (hashMatched.length != jobs.length) {
    fail('the playwright requests differ from eval-inputs\': '
        '${[
      for (final j in jobs)
        if (!hashMatched.contains(j.id)) j.id
    ]}; run on the code they were written with');
  }
  // While it runs: what goes out to the playwright holds the request's text unchanged (the
  // gateway's preamble before the instructions, the user text as the only part).
  final expected = {
    for (final job in jobs) playwrightOf(job, inputs).user: job.id,
  };
  final instructionsOf = {
    for (final job in jobs) job.id: playwrightOf(job, inputs).instructions,
  };
  final sentIntact = <String>{}, sentChanged = <String>{};
  void onSend(String model, AiRequest request) {
    if (request.slot != AiModelSlot.writer) return;
    final texts = request.parts.whereType<AiText>().toList();
    if (texts.length != 1) return;
    final id = expected[texts.single.text];
    if (id == null) return; // a repair: its own text
    (request.instructions.endsWith(instructionsOf[id]!)
            ? sentIntact
            : sentChanged)
        .add(id);
  }

  // writers-C, -S and -H go beside eval-inputs' runs, in their layout (the pages read them
  // there).
  final dir = besideEvalInputs.contains(name)
      ? '$_root/eval-inputs/$name/s1'
      : '$_root/${run.plan}/$name/s1';
  final todo = [
    for (final job in jobs)
      if (!File('$dir/${job.id}.json').existsSync() ||
          '${(jsonDecode(File('$dir/${job.id}.json').readAsStringSync()) as Map)['failure']}'
              .startsWith('skipped'))
        job,
  ];
  final models = modelsOf(run, shipped);
  await runPipelineCheck(
    apiKey: token,
    jobs: todo,
    inputs: const [],
    inputOf: inputs.inputOf,
    http: http.Client.new,
    models: models,
    capUsd: cap,
    words: bundledWordLists(),
    out: dir,
    lanes: int.tryParse(env['KRITZEL_CLAUDE_LANES'] ?? '') ?? 4,
    // Sonnet thinks before it writes: room for a long answer in the cap's reserve.
    reserveOutputTokens: 8000,
    completionTimeout: const Duration(seconds: 300),
    provider: () => newProvider(onSend),
    onSpend: onSpend,
    say: (line) => stdout.writeln(line),
  );
  File('$_root/${run.plan}/$name/request-check.json')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'jobs': jobs.length,
      'hashesMatchingEvalInputs': hashMatched.length,
      'playwrightSendsIntact': sentIntact.length,
      'playwrightSendsChanged': sentChanged.toList(),
    }));
  return 'request hashes ${hashMatched.length}/${jobs.length} match '
      'the run\'s code; ${sentIntact.length} playwright sends checked intact';
}

/// The scans of [run]: the app's scan request on up to ten made-up photos.
Future<String> _scan(
    ClaudeRun run,
    String token,
    double cap,
    AnthropicProvider Function(
            [void Function(String model, AiRequest r)? onSend])
        newProvider,
    void Function(double usd) onSpend) async {
  if (!onCommittedPhotos) {
    fail(
        'the scan check sends only the made-up photos: unset KRITZEL_PHOTOS_DIR');
  }
  final env = Platform.environment;
  final count = int.tryParse(env['KRITZEL_CLAUDE_PHOTOS'] ?? '') ?? 10;
  final photos = loadTruth().take(count).toList();
  final model = run.writer;
  final provider = newProvider();
  final gateway = PolicyGateway(
    consent: const _Consent(),
    keys: _Key(token),
    models: _Model(model),
    provider: provider,
  );
  const language = 'de';
  final out = Directory('$_root/${run.plan}/${env['KRITZEL_CLAUDE_RUN']}')
    ..createSync(recursive: true);
  var spent = 0.0, valid = 0;
  final rows = <Map<String, Object?>>[];
  for (final truth in photos) {
    // The next scan's rough cost: about 4,000 tokens in and the answer's cap out.
    final price = anthropicPrices[model]!;
    final reserve =
        (4000 * price.input + scanMaxOutputTokens * price.output) / 1e6;
    if (spent + reserve > cap) {
      rows.add({'photo': truth.name, 'failure': 'skipped: budget'});
      continue;
    }
    final photo = PreparedPhoto(truth);
    final request = scanRequest(photo.sent, language);
    final before = provider.sends.length;
    final watch = Stopwatch()..start();
    String? failure;
    int? figures;
    try {
      final answer = await gateway.complete(request);
      try {
        figures = parseScan(answer.json,
                model: model, costUsd: null, language: language)
            .figures
            .length;
        valid++;
      } on AnalysisFailure catch (f) {
        failure = f.runtimeType.toString();
      }
    } on AiFailure catch (f) {
      failure = f.runtimeType.toString();
    }
    watch.stop();
    final sends = provider.sends.sublist(before);
    final cost = sends.fold<double>(0, (a, s) => a + (s.costUsd ?? 0));
    spent += cost;
    onSpend(cost);
    // The image's tokens: the counter (free) with and without it.
    int? imageTokens;
    try {
      final all = await provider.countTokens(token, model, request);
      final text =
          await provider.countTokens(token, model, request, withImages: false);
      imageTokens = all - text;
    } on Object catch (e) {
      stdout.writeln('count_tokens: $e');
    }
    final row = {
      'photo': truth.name,
      'expectedActors': truth.actors.length,
      'valid': failure == null,
      'failure': failure,
      'figures': figures,
      'sends': sends.length,
      'stopReasons': [for (final s in sends) s.stopReason],
      'inputTokens': [for (final s in sends) s.usage['input_tokens']],
      'outputTokens': [for (final s in sends) s.usage['output_tokens']],
      'imageTokens': imageTokens,
      'imageBytes': photo.sent.length,
      'ms': watch.elapsedMilliseconds,
      'costUsd': cost,
    };
    rows.add(row);
    stdout.writeln('${truth.name}: ${failure ?? '$figures figures'} '
        '(${truth.actors.length} expected), ${sends.length} sends, '
        '\$${cost.toStringAsFixed(4)}, image $imageTokens tokens');
  }
  File('${out.path}/scans.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(rows));
  return '$valid of ${photos.length} scans valid';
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
