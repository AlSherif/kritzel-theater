// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:http/http.dart' as http;
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_model.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show encodeStory;
import 'package:kritzel_theater/features/stories/playwright/data/openrouter_playwright.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/line_references.dart'
    show LineNeeds;
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../features/stories/playwright/craft_deck_fixture.dart'
    show shippedCraftDeck;
import '../ai_scan_eval.dart' show RecordingClient, RecordingProvider;
import '../send_hooks.dart';
import '../story_eval.dart'
    show BudgetReached, WriterPrompt, inputsById, requestOf;
import '../story_inputs.dart' show StoryInput;
import 'matrix.dart';
import 'pipeline/arms.dart' show typedTones;

// The live check of the writer's pipeline (plan writer-pipeline, Decision 8 and T7): the app's
// own `WriteStory`, with the app's playwright, stager, gateway (its preambles, its word check,
// its one repair) and models, writes 16 stories of the matrix on made-up drawings, four for
// each audience. Code counts what the plan's thresholds ask: valid stories, spoken words the
// stager changed, line references still wrong after the repair, and the wait.
//
// Everything written goes below [pipelineCheckOut] (git-ignored); the report holds numbers.

const pipelineCheckPlan = 'writer-pipeline';
const pipelineCheckRound = 'p6';
const pipelineCheckOut = 'build/eval/story-quality/pipeline-check';

/// The models and reasoning efforts the app ships for its slots
/// (`assets/ai_access/models.json`).
final class ShippedModels implements ModelChoice {
  ShippedModels(this._json);

  factory ShippedModels.load() => ShippedModels(
      jsonDecode(File('assets/ai_access/models.json').readAsStringSync())
          as Map<String, Object?>);

  final Map<String, Object?> _json;

  String of(AiModelSlot slot) => _json[slot.name]! as String;

  @override
  Future<String> modelFor(AiModelSlot slot) async => of(slot);

  Future<String?> effort(AiModelSlot slot, String model) async =>
      ((_json['reasoning'] as Map?)?[slot.name] as Map?)?[model] as String?;
}

/// One story of the check.
final class CheckJob {
  const CheckJob({
    required this.id,
    required this.cell,
    required this.input,
    required this.language,
    required this.audience,
    this.length,
    this.tone,
    this.genre,
    this.idea,
    this.prompt = '',
    this.ownLines = const [],
  });

  final String id, cell, input, language, audience;

  /// Null: the short play (the default).
  final PlayLength? length;
  final String? tone, genre, idea;
  final String prompt;
  final List<String> ownLines;

  bool get full => length == PlayLength.full;
}

/// The check's 16 cells: four for each audience, of round 1's subset where it has them, so
/// every kind of commission is there (a tone, a genre, a pair, an idea, a typed wish, the
/// family's own lines); one story of the kids', the teens' and the grown-ups' and a second of
/// the kids' at full length (the little ones' play has its own length).
const pipelineCheckCells = <String, List<(String cell, bool full)>>{
  'little': [
    ('tone-funny', false),
    ('tone-calm', false),
    ('genre-rhyme', false),
    ('idea-01', false),
  ],
  'child': [
    ('tone-spooky', false),
    ('genre-detective', true),
    ('prompt-01', true),
    ('lines-02', false),
  ],
  'teen': [
    ('audience-sarcastic-teen', false),
    ('pair-exciting-slapstick', false),
    ('idea-03', true),
    ('prompt-04', false),
  ],
  'adult': [
    ('pair-serious-detective', false),
    ('pair-sadHopeful-ballad', true),
    ('genre-fable', false),
    ('prompt-07', false),
  ],
};

/// The check's jobs: story i plays on drawing i mod 4 of set M's default drawings, in German
/// when i is even, else in English.
///
/// With [more], these cells follow the check's own, counted on from them.
List<CheckJob> pipelineCheckJobs(Matrix matrix,
    {Map<String, List<(String cell, bool full)>> more = const {}}) {
  final byId = {for (final cell in matrix.cells) cell.id: cell};
  final tones = {for (final card in shippedCraftDeck.tones) card.id};
  final jobs = <CheckJob>[];
  for (final MapEntry(key: audience, value: cells) in [
    ...pipelineCheckCells.entries,
    ...more.entries,
  ]) {
    for (final (id, full) in cells) {
      final i = jobs.length;
      final language = i.isEven ? 'de' : 'en';
      final job = matrix.jobIn(byId[id]!, 0, language);
      final input = matrix.setMBefore[i % matrix.setMBefore.length];
      // A tone the app doesn't offer yet is typed, as a family would today.
      final known = job.tone == null || tones.contains(job.tone);
      jobs.add(CheckJob(
        id: '$audience-$id',
        cell: id,
        input: input,
        language: language,
        audience: audience,
        length: full ? PlayLength.full : null,
        tone: known ? job.tone : null,
        genre: job.genre,
        idea: job.idea,
        prompt: job.prompt.isNotEmpty
            ? job.prompt
            : (known ? '' : typedTones[job.tone]?[language] ?? ''),
        ownLines: job.ownLines,
      ));
    }
  }
  return jobs;
}

/// One send of a job, as the provider saw it.
typedef CheckSend = ({
  String slot,
  bool repair,
  int ms,
  double? costUsd,
  int? status,
  String? finishReason,
  int inputTokens,
  int outputTokens,
  String? failure,
  String? provider,
  int? reasoningTokens,
});

/// How one story of the check ended.
final class CheckResult {
  CheckResult(this.job);

  final CheckJob job;
  final sends = <CheckSend>[];
  final steps = <String>[];

  /// What each repair was asked to set right (the problems its request lists), by slot.
  final repairs = <({String slot, List<String> problems})>[];

  /// The gateway's word retries (the language check found a word in an answer and asked once
  /// more): the slot and how many words it named.
  final wordRetries = <({String slot, int words})>[];

  /// How long the family waited for the story, from the tap to the stored draft.
  int waitMs = 0;
  bool valid = false;

  /// Why no story came (a type's name and, for an invalid one, its problems' kinds); null for
  /// a story.
  String? failure;

  /// Whether every spoken word of the play is in the script, in the play's order; null
  /// without a story.
  bool? wordsKept;

  /// What the app set right in the stager's answer ([LineNeeds]), by kind.
  Map<String, int> needs = const {};

  /// The audience the story was stored under.
  String? storedAudience;
  int? scenes, lines, words;
  double? seconds;
  bool skipped = false;

  /// Whether a line reference was still wrong after the stager's repair (the app set it
  /// right itself).
  bool get wrongReferences => needs.keys.any(LineNeeds.references.contains);

  double get costUsd => sends.fold(0, (sum, s) => sum + (s.costUsd ?? 0));

  int sendsOn(String slot) => sends.where((s) => s.slot == slot).length;

  Map<String, Object?> toJson() => {
        'id': job.id,
        'cell': job.cell,
        'input': job.input,
        'language': job.language,
        'audience': job.audience,
        'length': job.full ? 'full' : 'short',
        'valid': valid,
        if (failure != null) 'failure': failure,
        if (skipped) 'skipped': true,
        'waitMs': waitMs,
        'costUsd': costUsd,
        'steps': steps,
        'wordsKept': wordsKept,
        'wrongReferences': wrongReferences,
        'needs': needs,
        'repairs': [
          for (final r in repairs) {'slot': r.slot, 'problems': r.problems},
        ],
        'wordRetries': [
          for (final r in wordRetries) {'slot': r.slot, 'words': r.words},
        ],
        'storedAudience': storedAudience,
        'scenes': scenes,
        'lines': lines,
        'words': words,
        'seconds': seconds,
        'sends': [
          for (final s in sends)
            {
              'slot': s.slot,
              'repair': s.repair,
              'ms': s.ms,
              'costUsd': s.costUsd,
              'status': s.status,
              'finishReason': s.finishReason,
              'inputTokens': s.inputTokens,
              'outputTokens': s.outputTokens,
              if (s.failure != null) 'failure': s.failure,
              if (s.provider != null) 'provider': s.provider,
              if (s.reasoningTokens != null)
                'reasoningTokens': s.reasoningTokens,
            },
        ],
      };
}

/// The gateway's word retry (`PolicyGateway.wordRetryOf`): its last part names the words.
final _wordRetry = RegExp(
    r'Your previous answer used words not suitable for [^:]+: (.*)\. Write it again',
    dotAll: true);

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

/// The check builds each request itself ([requestOf]); a story's sources are not its matter.
final class _NoMaterial implements StoryRequestSource {
  const _NoMaterial();

  @override
  Future<StoryRequestBuild> build(StoryBrief brief,
          {required String language,
          bool withLibrary = false,
          StoryScript? script}) =>
      throw UnsupportedError('the check brings its request');

  @override
  Future<List<DrawingRef>> drawingsOf(List<StageSetId> stageSets,
          {List<FigureRef> figures = const []}) async =>
      const [];
}

/// The app's playwright, remembering the play it wrote last.
final class _KeepingPlaywright implements Playwright {
  _KeepingPlaywright(this._inner);

  final Playwright _inner;
  Play? play;

  @override
  Future<PlannedPlay> planAndWrite(PlayCommission commission) async {
    final written = await _inner.planAndWrite(commission);
    play = written.play;
    return written;
  }

  @override
  Future<Planned> plan(PlayCommission commission) => _inner.plan(commission);

  @override
  Future<Played> write(PlayCommission commission, StoryPlan plan) async {
    final written = await _inner.write(commission, plan);
    play = written.play;
    return written;
  }

  @override
  Future<Played> edit(
      PlayCommission commission, StoryPlan? plan, Play play) async {
    final written = await _inner.edit(commission, plan, play);
    this.play = written.play;
    return written;
  }

  @override
  Future<Played> revise(PlayCommission commission, StoryPlan? plan, Play play,
      List<String> requests) async {
    final written = await _inner.revise(commission, plan, play, requests);
    this.play = written.play;
    return written;
  }

  @override
  Future<double?> estimateCostUsd(PlayCommission commission,
          {required WriterSteps steps, bool revising = false}) =>
      _inner.estimateCostUsd(commission, steps: steps, revising: revising);

  @override
  Future<double?> maxCostUsd(String language, {required WriterSteps steps}) =>
      _inner.maxCostUsd(language, steps: steps);
}

/// Writes [jobs] through the app's `WriteStory`, [lanes] at a time, and returns how each
/// ended. A send that [capUsd] no longer covers is not made: its story and every later one is
/// `skipped`. [words] are the word lists of the gateway's language check (the bundled ones in
/// the live run). Each story's script, play and numbers are written below [out]. A check of
/// another playwright may bring its own craft [deck] (the shipped one otherwise), hold
/// [reserveOutputTokens] for a send (a model that thinks at length) and wait
/// [completionTimeout] for an answer. With [inputOf] a story's input is the one it names (the
/// input in the story's language), not the one of [inputs] with the drawing's name. With
/// [provider] the sends go to another API than OpenRouter (an evaluation's adapter, e.g. the
/// Anthropic API's): its model list gives the prices, a new one per story sends and records,
/// and [apiKey] is what that API takes.
Future<List<CheckResult>> runPipelineCheck({
  required String apiKey,
  required List<CheckJob> jobs,
  required List<StoryInput> inputs,
  required http.Client Function() http,
  required ShippedModels models,
  required double capUsd,
  WordLists? words,
  String out = pipelineCheckOut,
  int lanes = 4,
  CraftDeck? deck,
  int reserveOutputTokens = 6000,
  Duration completionTimeout = const Duration(seconds: 240),
  void Function(double usd)? onSpend,
  void Function(String line)? say,
  StoryInput Function(CheckJob job)? inputOf,
  RecordingProvider Function()? provider,
}) async {
  // A run in both languages gives each story the input in its language ([inputOf], plan
  // eval-inputs); the checks before it read one set of inputs, by the drawing's name.
  final byId = inputsById(inputs);
  final prices = <String, AiModelInfo>{};
  final direct = provider?.call();
  final listing = direct ?? OpenAiCompatibleProvider(http: http());
  try {
    for (final model in await listing.models()) {
      prices[model.id] = model;
    }
  } finally {
    switch (listing) {
      case final RecordingProvider p:
        p.close();
      case final OpenAiCompatibleProvider p:
        p.close();
    }
  }
  for (final slot in [AiModelSlot.writer, AiModelSlot.story]) {
    if (!prices.containsKey(models.of(slot))) {
      throw StateError('${models.of(slot)} is not on the provider\'s list');
    }
  }
  var spent = 0.0, reserved = 0.0, stopped = false;
  final database = StoriesDatabase(NativeDatabase.memory());
  final library = DriftStoryLibrary(database);
  Directory(out).createSync(recursive: true);
  final results = [for (final job in jobs) CheckResult(job)];

  Future<void> run(CheckResult result) async {
    final job = result.job;
    final direct = provider?.call();
    final client = RecordingClient(http(), apiKey);
    final held = <AiRequest, ({double reserve, Stopwatch watch})>{};
    final gateway = PolicyGateway(
      consent: const _Consent(),
      keys: _Key(apiKey),
      models: models,
      audience: FixedAudience(AudienceRules(AiAudience(job.audience))),
      words: words == null ? null : FixedWordLists(words),
      provider: SendHooks(
        direct ??
            OpenAiCompatibleProvider(
                http: client,
                completionTimeout: completionTimeout,
                reasoningEffort: models.effort),
        before: (request) {
          final price = prices[models.of(request.slot)]!;
          final text = request.instructions.length +
              request.parts
                  .whereType<AiText>()
                  .fold<int>(0, (n, p) => n + p.text.length);
          final reserve = text / 3 * price.promptUsdPerToken +
              reserveOutputTokens * price.completionUsdPerToken;
          if (stopped || spent + reserved + reserve > capUsd) {
            stopped = true;
            result.skipped = true;
            throw const BudgetReached();
          }
          reserved += reserve;
          held[request] = (reserve: reserve, watch: Stopwatch()..start());
          final asked = request.parts.whereType<AiText>().map((p) => p.text);
          final retry = _wordRetry.firstMatch(asked.join('\n'));
          if (retry != null) {
            result.wordRetries.add((
              slot: request.slot.name,
              words: '"'.allMatches(retry.group(1)!).length ~/ 2,
            ));
          }
          final at = asked.join('\n').lastIndexOf('\nProblems:\n');
          if (at >= 0) {
            result.repairs.add((
              slot: request.slot.name,
              problems: [
                for (final line in const LineSplitter().convert(
                    asked.join('\n').substring(at + '\nProblems:\n'.length)))
                  if (line.startsWith('- ')) line.substring(2),
              ],
            ));
          }
        },
        after: (request, answer, failure) {
          final hold = held.remove(request);
          if (hold == null) return;
          hold.watch.stop();
          final record = direct?.last ?? client.last;
          final price = prices[models.of(request.slot)]!;
          final cost = record.costUsd ??
              answer?.usage.costUsd ??
              record.inputTokens * price.promptUsdPerToken +
                  record.outputTokens * price.completionUsdPerToken;
          reserved -= hold.reserve;
          spent += cost;
          onSpend?.call(cost);
          result.sends.add((
            slot: request.slot.name,
            // A story asks each slot once: a second send there is that step's one repair.
            repair: result.sends.any((s) => s.slot == request.slot.name),
            ms: hold.watch.elapsedMilliseconds,
            costUsd: cost,
            status: record.status,
            finishReason: record.finishReason,
            inputTokens: record.inputTokens,
            outputTokens: record.outputTokens,
            failure: failure?.runtimeType.toString(),
            provider: record.provider,
            reasoningTokens: record.reasoningTokens,
          ));
        },
      ),
    );
    final playwright = _KeepingPlaywright(OpenRouterPlaywright(gateway,
        deck: () async => deck ?? shippedCraftDeck));
    final writer = WriteStory(
      material: const _NoMaterial(),
      author: OpenRouterScriptAuthor(gateway),
      playwright: playwright,
      audience: () async => job.audience,
      library: library,
      newId: () => 'check-${job.id}',
    );
    final prompt = WriterPrompt(job.id, job.input, job.language, job.prompt,
        ownLines: job.ownLines,
        tone: job.tone,
        genre: job.genre,
        seed: job.idea);
    final build = requestOf(inputOf?.call(job) ?? byId[job.input]!, prompt);
    final brief = StoryBrief(
      prompt: job.prompt.isEmpty ? null : job.prompt,
      ownLines: ownLinesOf(job.ownLines),
      tone: job.tone,
      genre: job.genre,
      seed: job.idea,
    );
    final watch = Stopwatch()..start();
    WriteEnd? end;
    try {
      end = await writer.write(
          StoryToWrite(
              brief: brief, language: job.language, length: job.length),
          request: Future.value(build),
          progress: (step) => result.steps.add(switch (step) {
                ProgressDealt() => 'dealt',
                ProgressPlanned() => 'planned',
                ProgressPlayed() => 'played',
                ProgressEdited() => 'edited',
                ProgressStaged() => 'staged',
              }));
    } on BudgetReached {
      result.skipped = true;
    } finally {
      watch.stop();
      client.close();
      direct?.close();
    }
    result.waitMs = watch.elapsedMilliseconds;
    final play = playwright.play;
    Map<String, Object?>? stored;
    switch (end) {
      case Written(:final story, :final authored):
        final script = authored.script;
        result
          ..valid = true
          ..needs = authored.needs
          ..wordsKept = play == null ? null : spokenLinesKept(play, script)
          ..storedAudience = story.audience.id
          ..scenes = script.scenes.length
          ..lines = play?.lines.length
          ..words = play?.words
          ..seconds = lengthForLimits(script).inMilliseconds / 1000;
        stored = encodeStory(story);
      case WriteFailed(:final failure, :final problem):
        result.failure = switch (problem) {
          null => failure.name,
          AuthorInvalid(:final issues, :final problems) => 'AuthorInvalid: ${[
              ...{for (final i in issues) i.kind.name},
              ...problems.take(3),
            ].join('; ')}',
          AuthorAiFailed(:final problem) => 'AuthorAiFailed: ${problem.name}',
          _ => problem.runtimeType.toString(),
        };
      case WrittenLate():
        result.failure = 'late';
      case null:
        result.failure = 'skipped: budget';
    }
    if (result.skipped && !result.valid) result.failure = 'skipped: budget';
    File('$out/${job.id}.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      ...result.toJson(),
      if (play != null) 'play': play.text.split('\n'),
      if (play != null) 'title': play.title,
      if (stored != null) 'story': stored,
    }));
    say?.call('${job.id} (${job.language}, ${job.full ? 'full' : 'short'}): '
        '${result.valid ? 'valid' : result.failure}, '
        '${(result.waitMs / 1000).toStringAsFixed(1)} s, '
        '${result.sends.length} sends, '
        '\$${result.costUsd.toStringAsFixed(4)}'
        '${result.wordsKept == false ? ', WORDS CHANGED' : ''}'
        '${result.needs.isEmpty ? '' : ', set right: ${result.needs}'}');
  }

  var next = 0;
  Future<void> lane() async {
    while (next < results.length) {
      final result = results[next++];
      if (stopped) {
        result
          ..skipped = true
          ..failure = 'skipped: budget';
        continue;
      }
      await run(result);
    }
  }

  try {
    await Future.wait([for (var i = 0; i < lanes; i++) lane()]);
  } finally {
    await database.close();
  }
  File('$out/report.json').writeAsStringSync(
      const JsonEncoder.withIndent(' ').convert(pipelineCheckReport(results)));
  return results;
}

double? _median(Iterable<num> values) {
  final sorted = [...values]..sort();
  if (sorted.isEmpty) return null;
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid].toDouble()
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// The check's numbers (nothing of a story's text): what the plan's thresholds ask, and the
/// same by audience.
Map<String, Object?> pipelineCheckReport(List<CheckResult> results) {
  final asked = [
    for (final r in results)
      if (!r.skipped) r,
  ];
  Map<String, Object?> of(Iterable<CheckResult> all) {
    final list = all.toList();
    final valid = list.where((r) => r.valid).toList();
    double? seconds(Iterable<CheckResult> of) {
      final median = _median(of.map((r) => r.waitMs));
      return median == null ? null : median / 1000;
    }

    return {
      'asked': list.length,
      'valid': valid.length,
      'wordsChanged': valid.where((r) => r.wordsKept == false).length,
      'wrongReferencesAfterRepair':
          valid.where((r) => r.wrongReferences).length,
      'stageRepairs': list
          .where((r) => r.sends.any((s) => s.slot == 'story' && s.repair))
          .length,
      'playRepairs': list
          .where((r) => r.sends.any((s) => s.slot == 'writer' && s.repair))
          .length,
      'wordRetries': list.where((r) => r.wordRetries.isNotEmpty).length,
      'medianWaitShortSeconds': seconds(valid.where((r) => !r.job.full)),
      'medianWaitFullSeconds': seconds(valid.where((r) => r.job.full)),
      'longestWaitSeconds': valid.isEmpty
          ? null
          : valid.map((r) => r.waitMs).reduce((a, b) => a > b ? a : b) / 1000,
      'medianPlayedSecondsShort': _median([
        for (final r in valid)
          if (!r.job.full && r.seconds != null) r.seconds!,
      ]),
      'medianPlayedSecondsFull': _median([
        for (final r in valid)
          if (r.job.full && r.seconds != null) r.seconds!,
      ]),
      'usd': list.fold<double>(0, (sum, r) => sum + r.costUsd),
      'usdPerValidStory': valid.isEmpty
          ? null
          : list.fold<double>(0, (sum, r) => sum + r.costUsd) / valid.length,
      'failures': {
        for (final r in list)
          if (!r.valid) r.job.id: r.failure,
      },
    };
  }

  return {
    'skipped': results.length - asked.length,
    'all': of(asked),
    'byAudience': {
      for (final audience in {for (final r in asked) r.job.audience})
        audience: of(asked.where((r) => r.job.audience == audience)),
    },
    'storedUnderItsAudience': asked
        .where((r) => r.valid && r.storedAudience == r.job.audience)
        .length,
    'needs': () {
      final sum = <String, int>{};
      for (final r in asked) {
        for (final MapEntry(:key, :value) in r.needs.entries) {
          sum[key] = (sum[key] ?? 0) + value;
        }
      }
      return sum;
    }(),
  };
}
