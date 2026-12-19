// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/ai_access/data/open_router_client.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'ai_scan_eval.dart'
    show CallRecord, RecordingClient, effortOf, modelIdOf, modelSlug;
import 'story_format.dart';
import 'story_inputs.dart';

// The story spike's evaluation runner (plan story-generation-spike, T2/T3): flows a, b, c and the
// change round per model and prompt, through the app's own gateway (`PolicyGateway`: kid-safe
// preamble, limits, output check with the story's field limits) and client (`OpenRouterClient`:
// `data_collection: deny`), text only. The key comes from the environment only and is never
// written anywhere. Each job's raw answers, its playable script (storage format) and its
// measures are written; results of earlier rounds are kept (merged by job).

/// Where the committed results go.
const storyOut = 'docs/evaluations/story-generation';

/// The flows: a (scene by scene), b (outline first, then the scenes), c (one call), and the
/// change round on c's story.
enum Flow { a, b, c, change }

/// What a run is given.
final class StoryEvalConfig {
  StoryEvalConfig({
    required this.apiKey,
    required this.models,
    required this.prompts,
    required this.flows,
    this.budgetUsd = 0.5,
    this.concurrency = 4,
    this.promptShards = 1,
    this.out = storyOut,
  });

  final String apiKey;
  final List<String> models;
  final List<StoryPrompt> prompts;
  final List<Flow> flows;
  final double budgetUsd;
  final int concurrency;

  /// Into how many shards a model's prompts are split, each shard on its own worker and client
  /// (story modifiers spike: hundreds of flow-c jobs). A change round needs its model's flow-c
  /// answers first, so a run with [Flow.change] keeps one shard.
  final int promptShards;
  final String out;
}

/// One request of a job.
final class StoryCall {
  StoryCall(this.kind, this.latencyMs, this.record, this.failure, this.answer,
      this.costUsd);

  /// `story`, `plan`, `scenes`, `scene 1` …, `change`, `repair`.
  final String kind;
  final int latencyMs;
  final CallRecord record;

  /// The failure's type name, or null.
  final String? failure;
  final Map<String, Object?>? answer;
  final double? costUsd;

  Map<String, Object?> toJson() => {
        'kind': kind,
        'latencyMs': latencyMs,
        'costUsd': costUsd,
        'answeredBy': record.answeredBy,
        'provider': record.provider,
        'finishReason': record.finishReason,
        'inputTokens': record.inputTokens,
        'outputTokens': record.outputTokens,
        'reasoningTokens': record.reasoningTokens,
        'failure': failure,
        'error': record.errorMessage,
        'providerError': record.providerError,
        'answer': answer,
      };
}

/// One job's outcome: a model writing one prompt's story in one flow.
final class StoryJob {
  StoryJob(this.model, this.prompt, this.flow);

  final String model;
  final StoryPrompt prompt;
  final Flow flow;
  final calls = <StoryCall>[];

  /// The story as first answered (assembled for flows a and b), and after the repair round.
  Map<String, Object?>? first, repaired;
  bool? validFirst, validRepaired;
  List<String> problemsFirst = const [], problemsRepaired = const [];
  Map<String, int> needs = const {};
  Map<String, List<int>> lengths = const {};
  int scenes = 0;
  double? estimatedSeconds;
  String? scriptPath;
  String? failure;

  /// Change round: scenes asked to change, scenes not asked that stayed identical / changed.
  int? requested, unchangedKept, unchangedChanged;

  String get key => '$model|${prompt.id}|${flow.name}';

  double get costUsd => calls.fold<double>(0, (s, c) => s + (c.costUsd ?? 0));

  /// Time of the writing calls (not the repair).
  int get writingMs => calls
      .where((c) => c.kind != 'repair')
      .fold<int>(0, (s, c) => s + c.latencyMs);

  bool get valid => validFirst == true || validRepaired == true;

  Map<String, Object?> toJson() => {
        'model': model,
        'prompt': prompt.id,
        'input': prompt.input,
        'language': prompt.language,
        'flow': flow.name,
        if (prompt.tone != null) 'tone': prompt.tone!.id,
        if (prompt.genre != null) 'genre': prompt.genre!.id,
        if (prompt.seed != null) 'seed': prompt.seed!.id,
        if (prompt.text.isEmpty) 'noPrompt': true,
        'failure': failure,
        'calls': calls.length,
        'costUsd': costUsd,
        'writingMs': writingMs,
        'repairMs': calls
            .where((c) => c.kind == 'repair')
            .fold<int>(0, (s, c) => s + c.latencyMs),
        'scenes': scenes,
        'estimatedSeconds': estimatedSeconds,
        'validFirst': validFirst,
        'validRepaired': validRepaired,
        'problemsFirst': problemsFirst,
        'problemsRepaired': problemsRepaired,
        'needs': needs,
        'lengths': lengths,
        'script': scriptPath,
        'requested': requested,
        'unchangedKept': unchangedKept,
        'unchangedChanged': unchangedChanged,
        'outputTokens': calls.fold<int>(0, (s, c) => s + c.record.outputTokens),
        'reasoningTokens':
            calls.fold<int>(0, (s, c) => s + (c.record.reasoningTokens ?? 0)),
      };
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

/// The inputs by id.
Map<String, StoryInput> inputsById(List<StoryInput> inputs) =>
    {for (final i in inputs) i.id: i};

/// Runs the jobs and writes raw answers, scripts and results. Returns the jobs.
Future<List<StoryJob>> runStoryEvaluation(StoryEvalConfig config,
    {required List<StoryInput> inputs,
    required RecordingClient Function() http,
    void Function(String line)? progress}) async {
  final say = progress ?? (_) {};
  final byId = inputsById(inputs);
  final prices = <String, AiModelInfo>{};
  final listing = OpenRouterClient(http: http());
  try {
    for (final model in await listing.models()) {
      prices[model.id] = model;
    }
  } on AiFailure catch (failure) {
    say('Model list unavailable (${failure.runtimeType}); costs from usage only');
  } finally {
    listing.close();
  }
  var spent = 0.0;
  var reserved = 0.0;
  final jobs = <StoryJob>[];

  Future<void> runModel(String model, List<StoryPrompt> prompts) async {
    final client = http();
    final gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(config.apiKey),
      models: _Model(modelIdOf(model)),
      provider: OpenRouterClient(
          http: client,
          completionTimeout: const Duration(seconds: 240),
          reasoningEffort: (_, __) async => effortOf(model)),
    );
    final price = prices[modelIdOf(model)];

    Future<StoryCall> call(String kind, AiRequest request) async {
      // Workers run side by side: each reserves a rough cost before it sends, so the cap holds
      // while other requests are still open.
      final text = request.instructions.length +
          request.parts
              .whereType<AiText>()
              .fold<int>(0, (n, p) => n + p.text.length);
      final reserve = price == null
          ? 0.0
          : text / 3 * price.promptUsdPerToken +
              4000 * price.completionUsdPerToken;
      if (spent + reserved + reserve > config.budgetUsd) {
        return StoryCall(kind, 0, CallRecord(), 'skipped: budget', null, null);
      }
      reserved += reserve;
      final watch = Stopwatch()..start();
      StoryCall result;
      try {
        final answer = await gateway.complete(request);
        watch.stop();
        result = StoryCall(kind, watch.elapsedMilliseconds, client.last, null,
            answer.json, null);
      } on AiFailure catch (failure) {
        watch.stop();
        result = StoryCall(kind, watch.elapsedMilliseconds, client.last,
            failure.runtimeType.toString(), null, null);
      } on ArgumentError catch (error) {
        result = StoryCall(kind, 0, CallRecord(),
            'request over limits: ${error.message}', null, null);
      }
      final record = result.record;
      final cost = record.costUsd ??
          (price == null
              ? null
              : record.inputTokens * price.promptUsdPerToken +
                  record.outputTokens * price.completionUsdPerToken);
      final done = StoryCall(result.kind, result.latencyMs, record,
          result.failure, result.answer, cost);
      reserved -= reserve;
      spent += cost ?? 0;
      return done;
    }

    final firstAnswers = <String, Map<String, Object?>>{};
    try {
      for (final flow in config.flows) {
        for (final prompt in prompts) {
          final input = byId[prompt.input]!;
          final job = StoryJob(model, prompt, flow);
          jobs.add(job);
          // A rerun that ends without a valid script must not leave an earlier round's script.
          final stale = File(scriptFile(config.out, job));
          if (stale.existsSync()) stale.deleteSync();
          try {
            Map<String, Object?>? story;
            switch (flow) {
              case Flow.c:
                final c = await call('story', oneCallRequest(input, prompt));
                job.calls.add(c);
                story = c.answer;
              case Flow.b:
                final plan = await call('plan', planRequest(input, prompt));
                job.calls.add(plan);
                if (plan.answer case final p?) {
                  final scenes =
                      await call('scenes', scenesRequest(input, prompt, p));
                  job.calls.add(scenes);
                  if (scenes.answer case final s?) story = {...p, ...s};
                }
              case Flow.a:
                Map<String, Object?>? sofar;
                for (var n = 1; n <= 6; n++) {
                  final next = await call(
                      'scene $n', nextSceneRequest(input, prompt, sofar));
                  job.calls.add(next);
                  final answer = next.answer;
                  if (answer == null) {
                    sofar = null;
                    break;
                  }
                  sofar = {
                    'title': (sofar?['title'] as String?) ?? answer['title'],
                    'cast': answer['cast'],
                    'scenes': [
                      ...?(sofar?['scenes'] as List?),
                      answer['scene'],
                    ],
                  };
                  if (answer['isLast'] == true) break;
                }
                story = sofar;
              case Flow.change:
                final base = firstAnswers[prompt.id] ??
                    _storedStory(config.out, model, prompt.id);
                if (base == null || prompt.changes.isEmpty) {
                  job.failure =
                      base == null ? 'no story of flow c' : 'no changes';
                  break;
                }
                final scenes = (base['scenes'] as List?)?.length ?? 0;
                final requests = <int, String>{};
                for (final c in prompt.changes) {
                  final at = c.at == 'first' ? 1 : math.max(scenes, 1);
                  requests[at] = requests[at] == null
                      ? c.request
                      : '${requests[at]} ${c.request}';
                }
                final changed = await call(
                    'change', changeRequest(input, prompt, base, requests));
                job.calls.add(changed);
                story = changed.answer;
                if (story != null) {
                  job.requested = requests.length;
                  final before = base['scenes'] as List? ?? const [];
                  final after = story['scenes'] as List? ?? const [];
                  var kept = 0, moved = 0;
                  for (var i = 0; i < before.length; i++) {
                    if (requests.containsKey(i + 1)) continue;
                    if (i < after.length &&
                        jsonEncode(before[i]) == jsonEncode(after[i])) {
                      kept++;
                    } else {
                      moved++;
                    }
                  }
                  job
                    ..unchangedKept = kept
                    ..unchangedChanged = moved;
                }
            }
            if (job.failure != null) continue;
            if (story == null) {
              job.failure = job.calls.lastOrNull?.failure ?? 'no answer';
              say('$model · ${prompt.id} · ${flow.name}: ${job.failure}');
              continue;
            }
            job.first = story;
            var draft = readStory(story);
            var mapped = mapStory(draft, input);
            var validation = validateScript(mapped.script);
            job.validFirst =
                validation is ValidScript && mapped.problems.isEmpty;
            job.problemsFirst =
                describeProblems(validation, mapped.problems, mapped.script);
            if (job.validFirst != true) {
              final repair = await call('repair',
                  repairRequest(input, prompt, story, job.problemsFirst));
              job.calls.add(repair);
              if (repair.answer case final fixed?) {
                job.repaired = fixed;
                draft = readStory(fixed);
                mapped = mapStory(draft, input);
                validation = validateScript(mapped.script);
                job.validRepaired =
                    validation is ValidScript && mapped.problems.isEmpty;
                job.problemsRepaired = describeProblems(
                    validation, mapped.problems, mapped.script);
              }
            }
            if (flow == Flow.c) firstAnswers[prompt.id] = job.repaired ?? story;
            job
              ..needs = mapped.needs
              ..lengths = fieldLengths(draft)
              ..scenes = draft.scenes.length
              ..estimatedSeconds =
                  estimateLength(mapped.script).inMilliseconds / 1000;
            if (validation is ValidScript && mapped.problems.isEmpty) {
              job.scriptPath =
                  writeScript(config.out, job, draft, validation.script);
            }
            say('$model · ${prompt.id} · ${flow.name}: '
                '${draft.scenes.length} scenes, valid ${job.validFirst}'
                '${job.validRepaired == null ? '' : ' → ${job.validRepaired}'}, '
                '\$${job.costUsd.toStringAsFixed(4)}, ${job.writingMs} ms'
                '${job.problemsFirst.isEmpty ? '' : ' (${job.problemsFirst.take(3).join('; ')})'}');
          } on TypeError catch (error) {
            // An answer with a value of the wrong type is recorded, not a crash of the run.
            job.failure = 'malformed answer: $error';
          } finally {
            // Written job by job, so an interrupted run keeps what it paid for.
            writeRaw(config.out, job);
            mergeResults(config.out, [job]);
          }
        }
      }
    } finally {
      client.close();
    }
  }

  final shards = config.flows.contains(Flow.change)
      ? 1
      : math.max(1, math.min(config.promptShards, config.prompts.length));
  final queue = [
    for (final model in config.models)
      for (var s = 0; s < shards; s++)
        (
          model,
          [
            for (var i = s; i < config.prompts.length; i += shards)
              config.prompts[i],
          ]
        ),
  ];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      final (model, prompts) = queue.removeAt(0);
      await runModel(model, prompts);
    }
  }

  await Future.wait([
    for (var i = 0; i < math.min(config.concurrency, queue.length); i++)
      worker(),
  ]);
  say('Spent in this run: \$${spent.toStringAsFixed(4)}');
  return jobs;
}

/// The stored flow-c answer of [model] for [prompt] from an earlier round (for the change
/// round), the repaired one if there was a repair.
Map<String, Object?>? _storedStory(String out, String model, String prompt) {
  final file = File('$out/raw/${modelSlug(model)}/$prompt-c.json');
  if (!file.existsSync()) return null;
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  return (json['repaired'] ?? json['first']) as Map<String, Object?>?;
}

/// Writes [job]'s calls and answers (no key, no request text: it is rebuilt by the dry run).
void writeRaw(String out, StoryJob job) {
  final file = File(
      '$out/raw/${modelSlug(job.model)}/${job.prompt.id}-${job.flow.name}.json');
  file.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    ...job.toJson(),
    'prompt': job.prompt.text,
    'promptId': job.prompt.id,
    'first': job.first,
    'repaired': job.repaired,
    'callLog': [for (final c in job.calls) c.toJson()],
  }));
}

/// Writes the valid script of [job] in the storage format (the developer player loads it).
/// Where [job]'s mapped script goes.
String scriptFile(String out, StoryJob job) =>
    '$out/scripts/${modelSlug(job.model)}/${job.prompt.id}-${job.flow.name}.story.json';

String writeScript(
    String out, StoryJob job, DraftStory draft, StoryScript script) {
  final path = scriptFile(out, job);
  final now = DateTime.utc(2026, 12, 17);
  final story = Story(
    id: StoryId('${modelSlug(job.model)}-${job.prompt.id}-${job.flow.name}'),
    title: draft.title.isEmpty ? job.prompt.id : draft.title,
    language: job.prompt.language,
    createdAt: now,
    updatedAt: now,
    tags: [
      'model:${job.model}',
      'flow:${job.flow.name}',
      'prompt:${job.prompt.id}',
      if (job.prompt.tone case final t?) 'tone:${t.id}',
      if (job.prompt.genre case final g?) 'genre:${g.id}',
      if (job.prompt.seed case final s?) 'seed:${s.id}',
    ],
    content: ScriptedStory(script),
  );
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert(encodeStory(story)));
  return path;
}

/// Merges [jobs] into `results.json` (one entry per job key; a rerun replaces its entry).
void mergeResults(String out, List<StoryJob> jobs) {
  final file = File('$out/results.json');
  final results = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)
      : <String, Object?>{};
  for (final job in jobs) {
    results[job.key] = job.toJson();
  }
  final sorted = Map.fromEntries(
      results.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(sorted));
}
