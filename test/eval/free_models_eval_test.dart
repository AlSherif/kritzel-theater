// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/test_photos.dart';
import 'ai_scan_eval.dart' show RecordingClient;
import 'free_models_eval.dart';
import 'story_eval.dart';
import 'story_inputs.dart';

/// The free-model spike's live runs (plan free-scan-model-spike): free requests only (`:free`
/// slugs; a reported cost or a 402 stops the run), with `data_collection: deny` on every one.
/// Skipped unless `KRITZEL_EVAL_OPENROUTER_KEY` is set; CI never sets it. Run from the
/// repository root, one step at a time (the key never enters a file or a log):
///
/// ```sh
/// KRITZEL_EVAL_OPENROUTER_KEY="$(cat ~/.config/kritzel-eval/openrouter.key)" \
///   KRITZEL_FREE_STEP=probe flutter test test/eval/free_models_eval_test.dart
/// ```
///
/// Steps (`KRITZEL_FREE_STEP`):
/// - `key`: the key's usage and free-tier fields (`GET /key`), printed and written to
///   `build/eval/free-models/key-<KRITZEL_FREE_LABEL>.json`.
/// - `probe`: the free models of OpenRouter's public list with their endpoints, and the probes
///   on a synthetic drawing (Decision 1); writes `docs/evaluations/free-models/raw/candidates.json`.
///   `KRITZEL_FREE_PROBE_ONLY` (ids) probes only these again (the others keep their probes);
///   `KRITZEL_FREE_PROBE_HOURS` repeats it every 30 minutes for those still undecided.
///   The `scan` step refuses a model whose probe didn't answer under deny.
/// - `scan`: the scans and parts requests on the test photos for `KRITZEL_EVAL_MODELS`
///   (comma-separated; `<id>#strict` in the app's strict mode), run `KRITZEL_FREE_RUN` (default
///   1), pending calls tried again for up to `KRITZEL_FREE_HOURS` (default 24); optional
///   `KRITZEL_EVAL_PHOTOS`, `KRITZEL_EVAL_PARTS=0`, `KRITZEL_FREE_UNFENCE=1` (a fenced JSON
///   answer reaches the app's client without its fence). Resumes: finished calls are kept.
/// - `story`: the writer (`story_eval.dart`) in JSON mode on three of the story spike's inputs
///   for `KRITZEL_EVAL_MODELS`; writes `build/eval/free-models/writer/`.
///
/// `KRITZEL_EVAL_BUDGET_USD` must be at most 0.01 (the tripwire; any reported cost stops the run).
/// The 429s met are appended to `docs/evaluations/free-models/raw/rate-limits.jsonl`.
///
/// Offline, without the key: `KRITZEL_FREE_STEP=tables` writes the report's tables from the raw
/// files to `build/eval/free-models/tables.md` and every figure to `details.md`.
void main() {
  final env = Platform.environment;
  final key = env['KRITZEL_EVAL_OPENROUTER_KEY'];
  final step = env['KRITZEL_FREE_STEP'] ?? '';
  final rawRoot = recordsDir('docs/evaluations/free-models/raw');
  const local = 'build/eval/free-models';
  List<String> list(String? value) => [
        for (final v in (value ?? '').split(','))
          if (v.trim().isNotEmpty) v.trim(),
      ];
  // Each 429 is appended as it comes, so an interrupted run keeps the ones it met.
  void Function(RateLimitEvent) logLimit(String label) => (e) {
        File('$rawRoot/rate-limits.jsonl')
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('${jsonEncode({'step': label, ...e.toJson()})}\n',
              mode: FileMode.append, flush: true);
      };

  Future<void> probeStep(Set<String> only) async {
    final pacer = Pacer();
    final client = http.Client();
    final List<FreeCandidate> candidates;
    try {
      candidates = await discoverFreeModels(client);
    } finally {
      client.close();
    }
    stdout.writeln('Free models listed: ${candidates.length}');
    // Only [only] are probed again (all when empty); the others keep their earlier probes.
    final file = File('$rawRoot/candidates.json');
    final earlier = <String, Map<String, Object?>>{
      if (only.isNotEmpty && file.existsSync())
        for (final c in ((jsonDecode(file.readAsStringSync())
            as Map)['candidates'] as List))
          (c as Map)['id'] as String: c.cast<String, Object?>(),
    };
    final probed = [
      for (final c in candidates)
        if (only.isEmpty || only.contains(c.id) || !earlier.containsKey(c.id))
          c,
    ];
    final now = DateTime.now().toUtc().toIso8601String();
    // The probes so far by id; written after each candidate, so an interrupted pass keeps them
    // (a candidate not probed yet in this pass keeps its earlier probes).
    final probes = <String, ProbeResult>{};
    Map<String, Object?>? entry(FreeCandidate c) {
      final probe = probes[c.id];
      final before = earlier[c.id];
      if (probe == null) return before;
      return {
        ...c.toJson(),
        'probedAt': now,
        'probes': probe.toJson(),
        if (before != null)
          'earlierProbes': [
            ...((before['earlierProbes'] as List?) ?? const []),
            {
              'at': before['probedAt'],
              ...(before['probes'] as Map).cast<String, Object?>()
            },
          ],
      };
    }

    void write() => file
      ..createSync(recursive: true)
      ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert({
            'listedAt': now,
            'candidates': [for (final c in candidates) entry(c) ?? c.toJson()],
          })}\n');
    await probeCandidates(key!, probed,
        inner: http.Client.new,
        pacer: pacer,
        progress: stdout.writeln,
        onRateLimit: logLimit('probe'), onResult: (result) {
      probes[result.candidate.id] = result;
      write();
    });
    write();
  }

  test('free models: live step $step', () async {
    HttpOverrides.global = null; // real network for this run only
    final budget = double.parse(env['KRITZEL_EVAL_BUDGET_USD'] ?? '0.01');
    expect(budget, lessThanOrEqualTo(0.01),
        reason: 'the spike spends nothing; 0.01 USD is only the tripwire');
    // KRITZEL_FREE_SPACING_S: a longer spacing for a second process alongside a running one
    // (together under OpenRouter's 20 free requests a minute).
    final pacer = Pacer(
        spacing:
            Duration(seconds: int.parse(env['KRITZEL_FREE_SPACING_S'] ?? '4')));
    switch (step) {
      case 'key':
        final client = http.Client();
        try {
          final status = await keyStatus(client, key!);
          stdout.writeln(const JsonEncoder.withIndent(' ').convert(status));
          File('$local/key-${env['KRITZEL_FREE_LABEL'] ?? 'now'}.json')
            ..createSync(recursive: true)
            ..writeAsStringSync(jsonEncode({
              'at': DateTime.now().toUtc().toIso8601String(),
              ...status,
            }));
        } finally {
          client.close();
        }
      case 'probe':
        // KRITZEL_FREE_PROBE_HOURS: probe the undecided ones of KRITZEL_FREE_PROBE_ONLY again
        // every 30 minutes (rate-limited or unavailable) until each answered or was refused.
        final until = DateTime.now().add(Duration(
            minutes: (double.parse(env['KRITZEL_FREE_PROBE_HOURS'] ?? '0') * 60)
                .round()));
        var only = list(env['KRITZEL_FREE_PROBE_ONLY']).toSet();
        for (;;) {
          await probeStep(only);
          final file = File('$rawRoot/candidates.json');
          final json =
              jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
          only = {
            for (final id in only)
              if (probeUndecided(json, id)) id,
          };
          if (only.isEmpty ||
              DateTime.now().add(const Duration(minutes: 30)).isAfter(until)) {
            break;
          }
          stdout.writeln('Undecided: ${only.join(', ')}; next probe in 30 min');
          await Future<void>.delayed(const Duration(minutes: 30));
        }
      case 'scan':
        // No test photo goes to a model whose probe on the synthetic drawing didn't answer
        // under data_collection: deny (Decision 1).
        final probes =
            jsonDecode(File('$rawRoot/candidates.json').readAsStringSync())
                as Map<String, Object?>;
        final models = [
          for (final m in list(env['KRITZEL_EVAL_MODELS'])) parseModelEntry(m)
        ];
        for (final m in models) {
          expect(probeAnswered(probes, m), isTrue,
              reason: '${m.id}: no answered probe under deny');
        }
        final only = list(env['KRITZEL_EVAL_PHOTOS']).toSet();
        final hours = double.parse(env['KRITZEL_FREE_HOURS'] ?? '24');
        final summary = await runFreeModels(
          FreeRunConfig(
            apiKey: key!,
            models: models,
            photos: [
              for (final p in loadTruth())
                if (only.isEmpty || only.contains(p.name)) p,
            ],
            run: int.parse(env['KRITZEL_FREE_RUN'] ?? '1'),
            rawRoot: rawRoot,
            withParts: env['KRITZEL_EVAL_PARTS'] != '0',
            unfence: env['KRITZEL_FREE_UNFENCE'] == '1',
            deadline:
                DateTime.now().add(Duration(minutes: (hours * 60).round())),
          ),
          inner: http.Client.new,
          pacer: pacer,
          onRateLimit: logLimit('scan run ${env['KRITZEL_FREE_RUN'] ?? '1'}'),
          progress: stdout.writeln,
        );
        stdout.writeln('Sends ${summary.sent}, passes ${summary.passes}, '
            'pending ${summary.pending}, privacy violations '
            '${summary.privacyViolations}, cost ${summary.costUsd}, '
            'stopped: ${summary.stopped ?? 'no'}');
        expect(summary.privacyViolations, 0);
        expect(summary.costUsd, 0);
      case 'story':
        if (storyInputsSkip case final reason?) {
          markTestSkipped(reason);
          return;
        }
        final transports = <FreeTransport>[];
        final dogBall = storyPrompts.firstWhere((p) => p.id == 'dog-ball');
        final jobs = await runStoryEvaluation(
          StoryEvalConfig(
            apiKey: key!,
            models: list(env['KRITZEL_EVAL_MODELS']),
            prompts: [
              WriterPrompt.of(
                  storyPrompts.firstWhere((p) => p.id == 'kitchen-cake')),
              WriterPrompt.of(
                  storyPrompts.firstWhere((p) => p.id == 'tanks-lines')),
              WriterPrompt.of(dogBall)
                  .copyWith(id: 'dog-ball__own-lines', ownLines: const [
                'Erzähler: Es war einmal ein kleiner Hund auf seinem Teppich.',
                'Hund: Wo ist nur mein Ball geblieben?',
              ]),
            ],
            flows: const [Flow.write],
            budgetUsd: budget,
            concurrency: 1,
            out: '$local/writer',
            completionTimeout: outerCompletionTimeout,
          ),
          inputs: buildInputs(loadInputPhotos()),
          http: () {
            final transport = FreeTransport(http.Client(),
                pacer: pacer,
                onRateLimit: logLimit('story'),
                attemptTimeout: const Duration(seconds: 240));
            transports.add(transport);
            return RecordingClient(transport, key);
          },
          progress: stdout.writeln,
        );
        final cost = transports.fold<double>(0, (s, t) => s + t.costUsd);
        final violations =
            transports.fold<int>(0, (s, t) => s + t.privacyViolations);
        stdout.writeln('Jobs ${jobs.length}, sends '
            '${transports.fold<int>(0, (s, t) => s + t.sent)}, cost $cost, '
            'privacy violations $violations');
        expect(violations, 0);
        expect(cost, 0);
      default:
        fail('Set KRITZEL_FREE_STEP to key, probe, scan or story');
    }
  },
      skip: key == null || key.isEmpty || step == 'tables'
          ? 'Needs KRITZEL_EVAL_OPENROUTER_KEY and KRITZEL_FREE_STEP (free requests; run by hand)'
          : false,
      timeout: Timeout.none);

  test('free models: the report\'s tables from the raw files', () {
    final truths = loadTruth();
    final (:tables, :details) = freeTables(rawRoot, truths);
    File('$local/tables.md')
      ..createSync(recursive: true)
      ..writeAsStringSync(tables);
    File('$local/details.md').writeAsStringSync(details);
    stdout.writeln(tables);
  },
      skip: step == 'tables'
          ? false
          : 'Set KRITZEL_FREE_STEP=tables (offline, reads the raw files)');
}
