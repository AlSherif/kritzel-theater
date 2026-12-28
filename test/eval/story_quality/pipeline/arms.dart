// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show WordCheck;
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart'
    as app show Play, PlayLength;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart'
    as llm show readStory;
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart'
    show mapWrittenStory;
import 'package:kritzel_theater/features/stories/writing/data/openrouter_script_author.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../../ai_scan_eval.dart' show RecordingClient, modelIdOf, modelSlug;
import '../../story_eval.dart';
import '../../story_inputs.dart';
import '../../../features/stories/playwright/craft_deck_fixture.dart';
import '../cards/draft_cards.dart';
import '../ledger.dart';
import '../preamble_wording.dart';
import '../references.dart' show BeatSummary;
import 'play_text.dart';
import 'prompts.dart';
import 'text_calls.dart';

// The pipelines of round 1 as arms (plan round-1-variants, T1): each arm writes the same
// stories its own way, into its own folder. A measuring rig: the app's pipeline is built by
// plan playwright-pipeline.

/// How an arm writes a story.
enum ArmShape {
  /// One call: the app's writer.
  single,

  /// One call with a `plan` string first in a copy of the writer's schema.
  planField,

  /// The plan and the play as one text call, then the app's writer stages the play.
  planPlay,

  /// The plan, the play and the cold edit as three text calls, then the stager.
  planPlayEdit;

  bool get text => this == planPlay || this == planPlayEdit;
}

/// What an arm shows a story as an example.
enum ExemplarUse { none, verbatim, beats }

/// One way of writing the round's stories.
final class Arm {
  const Arm(
    this.id,
    this.shape, {
    this.draftCards = true,
    this.writer,
    this.spice = true,
    this.exemplar = ExemplarUse.none,
    this.preambleUnderTest = false,
    this.full = false,
    this.what = '',
  });

  /// Its folder and the start of its stories' ids (`A`, `C`, `C-full`).
  final String id;
  final ArmShape shape;

  /// The draft cards (craft core, audience, language, tone, genre and idea texts); without
  /// them the shipped card file and the app's instructions as they are (today's writer).
  final bool draftCards;

  /// The model of the creative steps (a text arm) or of the one call, `<id>@<effort>`; null
  /// for the round's default writer. The stager is always the round's default writer.
  final String? writer;
  final bool spice;
  final ExemplarUse exemplar;

  /// The child preamble under test instead of today's (stories for young children only).
  final bool preambleUnderTest;

  /// The full length (two to three minutes).
  final bool full;

  /// What the arm is, for the report.
  final String what;

  Arm copyWith(String id,
          {String? writer,
          bool? spice,
          ExemplarUse? exemplar,
          bool? preambleUnderTest,
          bool? full,
          String? what}) =>
      Arm(id, shape,
          draftCards: draftCards,
          writer: writer ?? this.writer,
          spice: spice ?? this.spice,
          exemplar: exemplar ?? this.exemplar,
          preambleUnderTest: preambleUnderTest ?? this.preambleUnderTest,
          full: full ?? this.full,
          what: what ?? this.what);
}

/// One story an arm writes.
final class ArmJob {
  ArmJob({
    required this.id,
    required this.number,
    required this.set,
    required this.input,
    required this.language,
    required this.audience,
    required this.cell,
    this.tone,
    this.genre,
    this.idea,
    this.prompt = '',
    this.ownLines = const [],
    this.ordered,
  });

  /// `<cell>__<input>`, the same in every arm.
  final String id;

  /// The story's number in the round: its spice and its exemplar are dealt by it, the same
  /// in every arm.
  final int number;

  /// `M` (made-up) or `R` (real, text only, local).
  final String set;
  final String input, language, audience, cell;
  final String? tone, genre, idea;
  final String prompt;
  final List<String> ownLines;
  final String? ordered;

  bool get real => set == 'R';
}

/// The instructions' sentence the craft block goes after, and the length line the full
/// length replaces (both the app's; a job stops before its send when one is gone).
const craftAnchor = 'Keep the family\'s own lines word for word.';
const lengthLine =
    '- Length: 1 to 6 scenes; the whole story takes 30 to 90 seconds when played (about 150 '
    'spoken words per minute plus the movements), so keep it short: about 8 to 20 lines in all.';
const fullLengthLine =
    '- Length: 1 to 6 scenes; the whole story takes two to three minutes when played (about '
    '150 spoken words per minute plus the movements): 250 to 400 spoken words in about 25 to '
    '40 lines.';

/// The stager's tone text: the play has the tone already; the tone card's mood and looks
/// still start the staging.
const stagerToneText =
    'The play below is already written in this tone: choose the looks, the light and the '
    'weather that fit it.';

/// What a family can type today for a tone the app doesn't offer (arm A, as in round 0).
const typedTones = {
  'sarcastic': {
    'de': 'Eine sarkastische Geschichte.',
    'en': 'A sarcastic story.',
  },
};

/// A kept play of a text arm: what the creative steps wrote for one story.
final class KeptPlay {
  KeptPlay(this.json);

  final Map<String, Object?> json;

  String? get failure => json['failure'] as String?;

  /// The play handed to the stager.
  String? get play => json['play'] as String?;

  /// The play before the cold edit (pipeline D), or null.
  String? get draft => json['draft'] as String?;
  double get costUsd => (json['costUsd'] as num?)?.toDouble() ?? 0;
  int get latencyMs => (json['latencyMs'] as num?)?.toInt() ?? 0;
  int get calls => (json['calls'] as List?)?.length ?? 0;

  /// A request that did not reach the model, was cut off at the token cap or was stopped at
  /// the run's cap: asked again.
  bool get retry => switch (failure) {
        null => false,
        final f => f.startsWith('http') ||
            f.endsWith('timeout') ||
            f.endsWith('cut off') ||
            f.contains(': http') ||
            f.contains('network:') ||
            f == 'skipped: budget',
      };
}

/// The app's writer with a `plan` string first in a copy of its schema (arm B): the first
/// request asks for the plan before the story, the answer's check and the author read the
/// story without it. A repair is the app's (no plan).
final class PlanFieldGateway implements AiGateway {
  PlanFieldGateway(this._inner, this.instruction);

  final AiGateway _inner;

  /// What the instructions say about the plan field.
  final String instruction;

  /// The plans written, in characters (for the report).
  final planLengths = <int>[];

  static const _field = 'plan';

  static Map<String, Object?> _without(Map<String, Object?> answer) =>
      {...answer}..remove(_field);

  @override
  Future<AiResult> complete(AiRequest request) async {
    final schema = request.jsonSchema;
    final properties = schema['properties'];
    if (request.repair == null || properties is! Map) {
      return _inner.complete(request);
    }
    final check = request.check;
    final result = await _inner.complete(AiRequest(
      slot: request.slot,
      instructions: '${request.instructions}\n- "$_field": $instruction',
      parts: request.parts,
      schemaName: request.schemaName,
      jsonSchema: {
        ...schema,
        'properties': {
          _field: const {'type': 'string'},
          ...properties.cast<String, Object?>(),
        },
        'required': [_field, ...schema['required'] as List? ?? const []],
      },
      maxOutputTokens: request.maxOutputTokens,
      fieldLimits: {...request.fieldLimits, _field: 8000},
      check: check == null ? null : (answer) => check(_without(answer)),
      repair: request.repair,
      outgoingText: request.outgoingText,
    ));
    if (result.json[_field] case final String plan) {
      planLengths.add(plan.length);
    }
    return result.copyWith(json: _without(result.json));
  }

  @override
  Future<CostEstimate?> estimate(AiRequest request) => _inner.estimate(request);
}

/// The app's writer for the full-length test: a story that is only too long for today's limit
/// (`ScriptLimits.maxLength`, 90 seconds) is taken as written, and the gateway sends no
/// repair for the length alone. Everything else is the app's author.
final class LongPlayAuthor implements ScriptAuthor {
  LongPlayAuthor(AiGateway gateway, this.audience)
      : _inner = OpenRouterScriptAuthor(_LongPlayGateway(gateway));

  final ScriptAuthor _inner;

  /// The audience the run's requests go out under.
  final String audience;

  static final _lengthProblem = 'the story is longer than '
      '${ScriptLimits.maxLength.inSeconds} seconds';

  @override
  Future<AuthoredStory> write(StoryRequest request) async {
    try {
      return await _inner.write(request);
    } on AuthorInvalid catch (invalid) {
      final answer = invalid.answer;
      if (answer == null ||
          invalid.problems.isNotEmpty ||
          invalid.issues.isEmpty ||
          invalid.issues.any((i) => i.kind != ScriptIssueKind.tooLong)) {
        rethrow;
      }
      final (:script, :mapped) =
          mapWrittenStory(llm.readStory(answer), request);
      return AuthoredStory(
        script: script,
        title: mapped.title,
        language: request.language,
        outline: mapped.outline,
        answer: answer,
        needs: mapped.needs,
        costUsd: invalid.costUsd,
        sends: invalid.sends,
        audience: StoryAudience(audience),
      );
    }
  }

  @override
  Future<AuthoredStory> change(StoryRequest request, StoryScript current,
          List<ChangeRequest> changes,
          {String? title, app.Play? play}) =>
      _inner.change(request, current, changes, title: title, play: play);

  @override
  Future<AuthoredStory> stage(StoryRequest request, app.Play play) =>
      _inner.stage(request, play);

  @override
  bool canStage(StoryRequest request, app.PlayLength length) =>
      _inner.canStage(request, length);

  @override
  Future<double?> estimateStageUsd(StoryRequest request, app.PlayLength length,
          {StoryScript? changing, List<ChangeRequest> changes = const []}) =>
      _inner.estimateStageUsd(request, length,
          changing: changing, changes: changes);

  @override
  Future<double?> maxStageUsd(String language) => _inner.maxStageUsd(language);

  @override
  Future<double?> estimateCostUsd(StoryRequest request,
          {StoryScript? changing, List<ChangeRequest> changes = const []}) =>
      _inner.estimateCostUsd(request, changing: changing, changes: changes);

  @override
  Future<double?> maxCostUsd(String language) => _inner.maxCostUsd(language);
}

final class _LongPlayGateway implements AiGateway {
  _LongPlayGateway(this._inner);

  final AiGateway _inner;

  @override
  Future<AiResult> complete(AiRequest request) {
    final check = request.check;
    if (check == null) return _inner.complete(request);
    return _inner.complete(AiRequest(
      slot: request.slot,
      instructions: request.instructions,
      parts: request.parts,
      schemaName: request.schemaName,
      jsonSchema: request.jsonSchema,
      maxOutputTokens: request.maxOutputTokens,
      fieldLimits: request.fieldLimits,
      check: (answer) {
        final verdict = check(answer);
        final rest = [
          for (final p in verdict.problems)
            if (!p.contains(LongPlayAuthor._lengthProblem)) p,
        ];
        return rest.length == verdict.problems.length
            ? verdict
            : AnswerVerdict(problems: rest, block: verdict.block);
      },
      repair: request.repair,
      outgoingText: request.outgoingText,
    ));
  }

  @override
  Future<CostEstimate?> estimate(AiRequest request) => _inner.estimate(request);
}

/// Writes arms' stories. Every creative answer and every story is kept on disk as it comes
/// back, so a later run writes only what is missing.
final class ArmWriter {
  ArmWriter({
    required this.apiKey,
    required this.http,
    required this.budget,
    required this.cards,
    required this.words,
    required this.inputs,
    required this.writer,
    required this.out,
    required this.realOut,
    this.prices = const {},
    this.lanes = 6,
    void Function(String line)? say,
  }) : say = say ?? ((_) {});

  final String apiKey;
  final RecordingClient Function() http;
  final RunBudget budget;
  final DraftCards cards;
  final WordCheck words;

  /// The drawings as inputs (set M's, and set R's when the run has them).
  final List<StoryInput> inputs;

  /// The round's default writer, `<id>@<effort>`: every arm's stager.
  final String writer;
  final String out, realOut;
  final Map<String, Price> prices;
  final int lanes;
  final void Function(String) say;

  /// Whether a send was refused because the cap no longer covered it.
  var stopped = false;

  late final _inputs = inputsById(inputs);

  String dirOf(Arm arm, ArmJob job) =>
      '${job.real ? realOut : out}/arms/${arm.id}';

  /// The model that writes [arm]'s words.
  String writerOf(Arm arm) => arm.writer ?? writer;

  /// The model whose run holds [arm]'s stories (the stager of a text arm, else its writer).
  String runnerOf(Arm arm) => arm.shape.text ? writer : writerOf(arm);

  // --- What a story is dealt -------------------------------------------------------------------

  /// The exemplar [arm] shows [job], or null (none fits its tone, genre and language).
  Exemplar? exemplarOf(Arm arm, ArmJob job) {
    if (arm.exemplar != ExemplarUse.verbatim) return null;
    final fitting = cards.exemplarsFor(
        tone: job.tone, genre: job.genre, language: job.language);
    return fitting.isEmpty ? null : fitting[job.number % fitting.length];
  }

  /// The beat summary [arm] shows [job], or null.
  BeatSummary? beatsOf(Arm arm, ArmJob job) {
    if (arm.exemplar != ExemplarUse.beats) return null;
    final fitting = cards.beatsFor(tone: job.tone, genre: job.genre);
    return fitting.isEmpty ? null : fitting[job.number % fitting.length];
  }

  Dealt dealtOf(Arm arm, ArmJob job) => Dealt(
      spice: arm.spice ? cards.spiceOf(job.number) : null,
      exemplar: exemplarOf(arm, job),
      beats: beatsOf(arm, job),
      full: arm.full);

  CraftDeck _deckOf(Arm arm, ArmJob job) => arm.shape.text
      ? cards.stagerDeck(stagerToneText)
      : cards.deckFor(job.audience);

  /// The request of [job] as [arm]'s creative steps read it: the draft cards' tone, genre
  /// and idea, the family's prompt and lines.
  StoryRequest creativeRequest(ArmJob job) => _ready(requestOf(
      _inputs[job.input]!,
      WriterPrompt(job.id, job.input, job.language, job.prompt,
          ownLines: job.ownLines,
          tone: job.tone,
          genre: job.genre,
          seed: job.idea),
      deck: cards.deckFor(job.audience)));

  static StoryRequest _ready(StoryRequestBuild build) => switch (build) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch(:final characters) =>
          throw StateError('too much material: $characters characters'),
      };

  /// The job as the app's writer runs it for [arm]; a text arm's with its [play].
  WriterPrompt promptOf(Arm arm, ArmJob job, {String? play}) {
    if (!arm.draftCards) {
      final known = shippedToneIds.contains(job.tone);
      return WriterPrompt(
          job.id,
          job.input,
          job.language,
          job.prompt.isNotEmpty
              ? job.prompt
              : (known ? '' : typedTones[job.tone]?[job.language] ?? ''),
          ownLines: job.ownLines,
          tone: known ? job.tone : null,
          genre: job.genre,
          seed: job.idea,
          instructionRewrites: [
            if (arm.full) (from: lengthLine, to: fullLengthLine),
          ]);
    }
    if (arm.shape.text) {
      return WriterPrompt(
          job.id, job.input, job.language, '${cards.step('stage')}\n\n$play',
          ownLines: job.ownLines,
          tone: job.tone,
          instructionRewrites: [
            if (arm.full) (from: lengthLine, to: fullLengthLine),
          ]);
    }
    return WriterPrompt(job.id, job.input, job.language, job.prompt,
        ownLines: job.ownLines,
        tone: job.tone,
        genre: job.genre,
        seed: job.idea,
        instructionRewrites: [
          (
            from: craftAnchor,
            to: '$craftAnchor\n\n${craftBlock(cards, audience: job.audience, language: job.language, dealt: dealtOf(arm, job))}'
          ),
          if (arm.full) (from: lengthLine, to: fullLengthLine),
        ]);
  }

  /// The tones the app offers today.
  late final shippedToneIds = {
    for (final card in shippedCraftDeck.tones) card.id,
  };

  // --- Kept results ----------------------------------------------------------------------------

  Map<String, Object?> _results(String dir) {
    final file = File('$dir/results.json');
    return file.existsSync()
        ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
        : const {};
  }

  /// The writer's result entry of [job] in [arm], or null when it is still to write.
  Map<String, Object?>? resultOf(Arm arm, ArmJob job) {
    final entry = _results(dirOf(arm, job))['${runnerOf(arm)}|${job.id}|write'];
    if (entry is! Map<String, Object?>) return null;
    if (entry['failure'] == 'skipped: budget') return null;
    if (entry['failure'] == 'AuthorAiFailed') return null;
    return entry;
  }

  File _playFile(Arm arm, ArmJob job) =>
      File('${dirOf(arm, job)}/plays/${job.id}.json');

  /// The creative steps' kept answer for [job] in [arm], or null.
  KeptPlay? playOf(Arm arm, ArmJob job) {
    final file = _playFile(arm, job);
    if (!file.existsSync()) return null;
    final kept =
        KeptPlay(jsonDecode(file.readAsStringSync()) as Map<String, Object?>);
    return kept.retry ? null : kept;
  }

  /// The story file of [job] in [arm], or null when there is none.
  File? scriptOf(Arm arm, ArmJob job) {
    final file = File('${dirOf(arm, job)}/scripts/'
        '${modelSlug(runnerOf(arm))}/${job.id}-write.story.json');
    return file.existsSync() ? file : null;
  }

  // --- The creative steps ----------------------------------------------------------------------

  Future<Map<String, Object?>> _create(
      Arm arm, ArmJob job, TextCalls calls) async {
    final model = writerOf(arm);
    final dealt = dealtOf(arm, job);
    final answers = <TextAnswer>[];
    final record = <String, Object?>{
      'job': job.id,
      'arm': arm.id,
      'model': model,
      'spice': dealt.spice?.id,
      'exemplar': dealt.exemplar?.id,
      'beats': dealt.beats?.id,
    };
    Map<String, Object?> done([String? failure]) => {
          ...record,
          'failure': failure,
          'costUsd': answers.fold<double>(0, (s, a) => s + a.costUsd),
          'latencyMs': answers.fold<int>(0, (s, a) => s + a.latencyMs),
          'calls': [for (final a in answers) a.toJson()],
        };
    final StepPrompts prompts;
    try {
      prompts = StepPrompts(cards, creativeRequest(job),
          audience: job.audience,
          dealt: dealt,
          preambleUnderTest: arm.preambleUnderTest);
    } on StateError catch (error) {
      return done(error.message);
    }
    Future<TextAnswer?> ask(String step, StepMessages messages) async {
      try {
        final answer = await calls.ask(step,
            model: model,
            audience: job.audience,
            system: messages.system,
            user: messages.user);
        answers.add(answer);
        return answer;
      } on CapReached {
        stopped = true;
        return null;
      }
    }

    Play? play;
    if (arm.shape == ArmShape.planPlay) {
      final answer = await ask('planAndPlay', prompts.planAndPlay());
      if (answer == null) return done('skipped: budget');
      if (!answer.ok) return done('planAndPlay: ${answer.failure}');
      final split = splitAtMarker(answer.text!, lastTitle: true);
      record['plan'] = split.before;
      play = readPlay(split.play);
      if (play == null) return done('planAndPlay: no play in the answer');
    } else {
      final plan = await ask('plan', prompts.plan());
      if (plan == null) return done('skipped: budget');
      if (!plan.ok) return done('plan: ${plan.failure}');
      record['plan'] = plan.text!.trim();
      final written = await ask('play', prompts.play(plan.text!.trim()));
      if (written == null) return done('skipped: budget');
      if (!written.ok) return done('play: ${written.failure}');
      final draft = readPlay(splitAtMarker(written.text!).play);
      if (draft == null) return done('play: no play in the answer');
      record['draft'] = draft.text;
      final edited = await ask('edit', prompts.edit(draft.text));
      if (edited == null) return done('skipped: budget');
      if (!edited.ok) return done('edit: ${edited.failure}');
      final split = splitAtMarker(edited.text!);
      record['findings'] = split.before;
      play = readPlay(split.play);
      // An edit that gave no play back leaves the draft as the play (counted).
      if (play == null) {
        record['editLost'] = true;
        play = draft;
      }
    }
    record
      ..['play'] = play.text
      ..['title'] = play.title
      ..['playLines'] = play.lines.length
      ..['playWords'] = play.words
      ..['playScenes'] = play.scenes;
    return done();
  }

  /// Runs the creative steps of [arm] for those of [jobs] that have no kept play.
  Future<void> create(Arm arm, List<ArmJob> jobs) async {
    final open = [
      for (final job in jobs)
        if (playOf(arm, job) == null) job,
    ];
    if (open.isEmpty || stopped) return;
    say('${arm.id}: ${open.length} plays to write (${writerOf(arm)})');
    var next = 0;
    Future<void> lane() async {
      final client = http();
      final calls = TextCalls(
          apiKey: apiKey,
          http: client,
          budget: budget,
          words: words,
          prices: prices);
      try {
        while (next < open.length && !stopped) {
          final job = open[next++];
          final record = await _create(arm, job, calls);
          _playFile(arm, job)
            ..createSync(recursive: true)
            ..writeAsStringSync(
                const JsonEncoder.withIndent(' ').convert(record));
        }
      } finally {
        client.close();
      }
    }

    await Future.wait(
        [for (var i = 0; i < math.min(lanes, open.length); i++) lane()]);
  }

  // --- The app's writer (the one call, or the stager) -------------------------------------------

  /// What one story's sends hold against the cap before they are known.
  double reserveOf(String model) {
    final price = prices[modelIdOf(model)];
    if (price == null) return 0.05;
    // The first send and a repair: about 7,000 tokens in and 4,000 out each.
    return 2 *
        (7000 * price.promptUsdPerToken + 4000 * price.completionUsdPerToken);
  }

  /// Writes (or stages) [arm]'s stories of [jobs] that have no result yet.
  Future<void> write(Arm arm, List<ArmJob> jobs) async {
    if (arm.shape.text) await create(arm, jobs);
    final model = runnerOf(arm);
    for (final real in const [false, true]) {
      for (final audience in const ['little', 'child', 'teen', 'adult']) {
        final open = [
          for (final job in jobs)
            if (job.real == real &&
                job.audience == audience &&
                resultOf(arm, job) == null &&
                (!arm.shape.text || playOf(arm, job)?.play != null))
              job,
        ];
        if (open.isEmpty || stopped) continue;
        final hold = math.min(
            budget.capUsd - budget.spentUsd, open.length * reserveOf(model));
        try {
          budget.hold(hold);
        } on CapReached {
          stopped = true;
          continue;
        }
        var cost = 0.0;
        final byId = {for (final job in open) job.id: job};
        try {
          final done = await runStoryEvaluation(
            StoryEvalConfig(
              apiKey: apiKey,
              models: [model],
              prompts: [
                for (final job in open)
                  promptOf(arm, job, play: playOf(arm, job)?.play),
              ],
              flows: const [Flow.write],
              budgetUsd: hold,
              promptShards: lanes,
              concurrency: lanes,
              out: dirOf(arm, open.first),
              audience: audience,
              request: arm.draftCards
                  ? (input, prompt) => requestOf(input, prompt,
                      deck: _deckOf(arm, byId[prompt.id]!))
                  : null,
              send: arm.preambleUnderTest && audience == 'child'
                  ? (request) => request.copyWith(
                      instructions: withPreambleUnderTest(request.instructions))
                  : null,
              author: switch (arm) {
                Arm(full: true, shape: ArmShape.planField) => (gateway) =>
                    LongPlayAuthor(
                        PlanFieldGateway(gateway, cards.step('planField')),
                        audience),
                Arm(full: true) => (gateway) =>
                    LongPlayAuthor(gateway, audience),
                // One per runner: each has its own gateway and client.
                Arm(shape: ArmShape.planField) => (gateway) =>
                    OpenRouterScriptAuthor(
                        PlanFieldGateway(gateway, cards.step('planField'))),
                _ => null,
              },
            ),
            inputs: inputs,
            http: http,
            progress: real ? null : say,
          );
          cost = done.fold(0, (sum, job) => sum + job.costUsd);
          // The runner skips what the hold no longer pays for: the round stopped at the cap.
          if (done.any((job) => job.failure == 'skipped: budget')) {
            stopped = true;
          }
          say('${arm.id}, set ${real ? 'R' : 'M'}, $audience: '
              '${done.where((j) => j.valid).length} of ${done.length} valid');
        } finally {
          budget.settle(hold, cost);
        }
      }
    }
  }
}
