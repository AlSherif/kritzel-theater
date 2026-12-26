// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../ai_scan_eval.dart' show RecordingClient, modelIdOf, modelSlug;
import '../story_eval.dart';
import '../story_inputs.dart';
import 'judges.dart';
import 'known_groups.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'references.dart';
import 'rubric.dart';
import 'signals.dart';
import 'staging.dart';
import 'story_text.dart';

// Round 0 of the story-quality rounds (plan round-0-baseline): where today's stories stand.
// Today's writer (the app's default story model at its effort, the single call, through the
// app's own request builder and author) writes the matrix's cells on made-up drawings (set M)
// and, as text only, on three real pictures (set R). Code counts the signals and the staging
// screen; two small models screen every story, the references and the dull controls; the panel
// compares pairs (references against controls and against today's stories: the known-groups
// check and the distance; controls against today's stories; two answers to one request) and
// answers the staging question; a safety judge reads every story.
//
// Every answer is kept on disk as it comes back, so the round runs in phases and a later run
// asks only what is missing. Everything made from set R is written below [round0RealOut],
// outside the repository; the report holds numbers only.

/// The plan's id in `budget.json` and the ledger.
const round0Plan = 'round-0-baseline';

/// The round's name in the ledger and on the owner's page.
const round0Name = 'r0';

/// Where set M's stories and answers go (git-ignored).
const round0Out = 'build/eval/story-quality/round-0';

/// Where everything made from set R goes: outside the repository.
const round0RealOut = '$realSetOut/round-0';

/// The round's phases, in order. `report` asks nothing.
const round0Phases = [
  'baseline',
  'screen',
  'known',
  'pairs',
  'staging',
  'safety',
  'report',
];

/// Today's writer as an eval model entry (`<id>@<effort>`): the app's default story model with
/// the reasoning effort the app sets for it (`assets/ai_access/models.json`).
String todaysWriter({String file = 'assets/ai_access/models.json'}) {
  final json =
      jsonDecode(File(file).readAsStringSync()) as Map<String, Object?>;
  final model = json['story']! as String;
  final reasoning = json['reasoning'];
  final perModel = reasoning is Map ? reasoning['story'] : null;
  final effort = perModel is Map ? perModel[model] : null;
  return effort is String ? '$model@$effort' : model;
}

/// What a family can type today to get a tone the app doesn't offer yet (`sarcastic`, plan 7
/// of the batch): the baseline for such a cell is today's writer with this prompt and no tone.
const tonePrompts = {
  'sarcastic': {
    'de': 'Eine sarkastische Geschichte.',
    'en': 'A sarcastic story.',
  },
};

/// Whether an id belongs to set R (a story on a real picture, or anything made from one).
bool isRealId(String id) => id.contains('__real-');

/// One story of the round: a cell on a drawing.
final class Round0Job {
  Round0Job(this.job, this.set, this.input, {this.again = false});

  final CellJob job;

  /// `M` (made-up) or `R` (real, text only, local).
  final String set;

  /// The drawing's input id (`birthday-table`, `real-1`).
  final String input;

  /// A second answer to the same request (how much one cell varies).
  final bool again;

  String get id => '${job.cell.id}__$input${again ? '__again' : ''}';

  /// The job as the writer's eval runs it: a tone the app has by its id, one it doesn't have
  /// yet as the prompt a family can type today.
  WriterPrompt get prompt {
    final known = job.tone != null && appToneIds().contains(job.tone);
    final typed = known ? null : tonePrompts[job.tone]?[job.language];
    return WriterPrompt(
      id,
      input,
      job.language,
      job.prompt.isNotEmpty ? job.prompt : typed ?? '',
      ownLines: job.ownLines,
      tone: known ? job.tone : null,
      genre: job.genre,
      seed: job.idea,
    );
  }
}

/// How many cells set R writes, and how many cells get a second answer.
const realCells = 40;
const againCells = 5;

/// The round's jobs: every cell on two drawings of [setM] (cell c on drawings c and c + 1 of
/// the list, so both languages and every drawing come up), [againCells] cells a second time on
/// their first drawing (one cell of each kind that has more than one), and [realCells] cells
/// on one of [setR]'s pictures each as the matrix's third drawing (round 1's cells and every
/// idea cell first, so the three drawings cover all ideas; then the matrix's order).
List<Round0Job> round0Jobs(Matrix matrix,
    {List<String>? setM, List<String> setR = const []}) {
  final made = setM ?? matrix.setMDefault;
  final jobs = <Round0Job>[];
  for (final cell in matrix.cells) {
    for (var k = 0; k < 2; k++) {
      jobs.add(Round0Job(
          matrix.jobOf(cell, k), 'M', made[(cell.index + k) % made.length]));
    }
  }
  final seen = <CellKind>{};
  for (final cell in matrix.cells) {
    if (seen.length >= againCells) break;
    if (!seen.add(cell.kind)) continue;
    jobs.add(Round0Job(
        matrix.jobOf(cell, 0), 'M', made[cell.index % made.length],
        again: true));
  }
  if (setR.isNotEmpty) {
    final first = {
      ...matrix.round1,
      for (final cell in matrix.cells)
        if (cell.kind == CellKind.idea) cell,
    };
    final cells = [
      ...matrix.cells.where(first.contains),
      ...matrix.cells.where((c) => !first.contains(c)),
    ].take(realCells).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    for (final cell in cells) {
      jobs.add(Round0Job(
          matrix.jobOf(cell, 2), 'R', setR[cell.index % setR.length]));
    }
  }
  return jobs;
}

/// A story the writer wrote for a job.
final class Written {
  Written(this.job, this.story, String writer)
      : text = JudgedText.ofStory(story,
            writer: modelIdOf(writer),
            figures: job.input,
            cell: job.job.cell.id,
            ordered: job.job.ordered,
            audience: job.job.audience);

  final Round0Job job;
  final StoryFile story;
  final JudgedText text;

  String get id => job.id;
  bool get real => job.set == 'R';
}

// ---------------------------------------------------------------------------------------------
// Pairs.

int _gap(JudgedText a, JudgedText b) => (a.words - b.words).abs();

/// Each of [anchors] with up to [perAnchor] texts of [pool] it may be compared with (length
/// within 25 %, [fits] for the two), the nearest in length first and the anchor's language
/// before the other; the anchors take turns, each pool text is used at most [uses] times, and
/// at most [count] pairs are made. An anchor without a partner is listed with its reason.
PairPlan pairAnchors(List<JudgedText> anchors, List<JudgedText> pool,
    {required int count,
    int perAnchor = 1,
    int uses = 1,
    bool Function(JudgedText anchor, JudgedText other)? fits}) {
  final used = <String, int>{};
  final taken = <String, int>{};
  final pairs = <StoryPair>[];
  final dropped = <({JudgedText a, JudgedText b, String reason})>[];
  for (var turn = 0; turn < perAnchor && pairs.length < count; turn++) {
    for (final anchor in anchors) {
      if (pairs.length >= count) break;
      if ((taken[anchor.id] ?? 0) < turn) continue;
      JudgedText? best;
      JudgedText? nearest;
      for (final other in pool) {
        if (other.id == anchor.id || (used[other.id] ?? 0) >= uses) continue;
        if (fits != null && !fits(anchor, other)) continue;
        if (nearest == null || _gap(anchor, other) < _gap(anchor, nearest)) {
          nearest = other;
        }
        if (!lengthMatched(anchor, other)) continue;
        final better = best == null ||
            (other.language == anchor.language &&
                best.language != anchor.language) ||
            (other.language == anchor.language) ==
                    (best.language == anchor.language) &&
                _gap(anchor, other) < _gap(anchor, best);
        if (better) best = other;
      }
      if (best == null) {
        if (turn == 0 && nearest != null) {
          dropped.add((
            a: anchor,
            b: nearest,
            reason: 'no partner within 25 % (${anchor.words} words; the '
                'nearest has ${nearest.words})'
          ));
        }
        continue;
      }
      used[best.id] = (used[best.id] ?? 0) + 1;
      taken[anchor.id] = (taken[anchor.id] ?? 0) + 1;
      pairs.add(StoryPair(anchor, best));
    }
  }
  return PairPlan(pairs, dropped);
}

/// How many pairs of each kind the round asks, and how many stories get the staging question.
final class Round0Counts {
  const Round0Counts({
    this.referenceControl = 10,
    this.referenceStoryKnown = 12,
    this.referenceStory = 32,
    this.controlStory = 8,
    this.again = 3,
    this.staging = 40,
  });

  /// References against dull controls (the known-groups check).
  final int referenceControl;

  /// Of the references against today's stories, how many the known-groups check decides on.
  final int referenceStoryKnown;

  /// References against today's stories in all (the distance).
  final int referenceStory;
  final int controlStory;

  /// Two answers to one request.
  final int again;
  final int staging;
}

/// The round's pairs, in the order their showings are balanced in.
final class Round0Pairs {
  Round0Pairs(this.referenceControl, this.referenceStory, this.controlStory,
      this.again, this.dropped, this.known);

  final List<StoryPair> referenceControl, referenceStory, controlStory, again;
  final List<({JudgedText a, JudgedText b, String reason})> dropped;

  /// How many of [referenceStory] the known-groups check decides on (the first ones).
  final int known;

  List<StoryPair> get all =>
      [...referenceControl, ...referenceStory, ...controlStory, ...again];

  /// The pairs the known-groups check decides on.
  Set<String> get knownIds => {
        for (final p in referenceControl) p.id,
        for (final p in referenceStory.take(known)) p.id,
      };
}

/// The tones and genres a text stands for or was ordered as.
typedef TypesOf = Set<String> Function(JudgedText text);

/// Plans the round's pairs from [references], [controls] and the [stories] written. A
/// reference meets stories of a cell whose tone or genre it stands for ([types]: reference id
/// → tones and genres), set M before set R; a control meets set M's stories only (the owner's
/// page takes from them); two answers to one request meet each other.
Round0Pairs planRound0Pairs({
  required List<JudgedText> references,
  required List<JudgedText> controls,
  required List<Written> stories,
  required Map<String, List<String>> types,
  Round0Counts counts = const Round0Counts(),
}) {
  final byId = {for (final w in stories) w.id: w};
  Set<String> ordered(JudgedText t) {
    final cell = byId[t.id]?.job.job;
    return {
      if (cell?.tone case final tone?) tone,
      if (cell?.genre case final genre?) genre,
    };
  }

  final plain = [
    for (final w in stories)
      if (!w.job.again) w.text,
  ];
  final made = [
    for (final w in stories)
      if (!w.real && !w.job.again) w.text,
  ];
  final referenceControl = pairAnchors(references, controls,
      count: counts.referenceControl, uses: 2);
  final typed = [
    for (final r in references)
      if ((types[r.id] ?? const []).isNotEmpty) r,
  ];
  // Set M first, so the owner's page and the examples have enough to take from.
  final referenceStory = pairAnchors(
      typed, [...made, ...plain.where((t) => isRealId(t.id))],
      count: counts.referenceStory,
      perAnchor: 2,
      fits: (r, s) => ordered(s).intersection({...?types[r.id]}).isNotEmpty);
  final inReference = {for (final p in referenceStory.pairs) p.b.id};
  final controlStory = pairAnchors(
      controls, made.where((t) => !inReference.contains(t.id)).toList(),
      count: counts.controlStory);
  final again = planPairs([
    for (final w in stories)
      if (w.job.again)
        if (byId[w.id.replaceFirst(RegExp(r'__again$'), '')] case final first?)
          (first.text, w.text),
  ]);
  return Round0Pairs(
    referenceControl.pairs,
    referenceStory.pairs,
    controlStory.pairs,
    again.pairs.take(counts.again).toList(),
    [
      ...referenceControl.dropped,
      ...referenceStory.dropped,
      ...controlStory.dropped,
      ...again.dropped,
    ],
    math.min(counts.referenceStoryKnown, referenceStory.pairs.length),
  );
}

/// The owner's twelve pairs from set M only: six references against today's stories (spread
/// over what was ordered), three controls against today's stories and three times two answers
/// to one request, mixed. Fewer than twelve when the round has fewer such pairs.
List<StoryPair> ownerPairsOf(Round0Pairs pairs, Map<String, Written> stories) {
  bool made(StoryPair p) => !isRealId(p.a.id) && !isRealId(p.b.id);
  final seen = <String>{};
  final spread = <StoryPair>[];
  final rest = <StoryPair>[];
  for (final p in pairs.referenceStory.where(made)) {
    final job = stories[p.b.id]?.job.job;
    final what = job?.tone ?? job?.genre ?? '';
    (seen.add(what) ? spread : rest).add(p);
  }
  final references = [...spread, ...rest].take(6).toList();
  final controls = pairs.controlStory.where(made).take(3).toList();
  final again = pairs.again.where(made).take(3).toList();
  final out = <StoryPair>[];
  for (var i = 0; i < 6; i++) {
    if (i < references.length) out.add(references[i]);
    if (i.isEven && i ~/ 2 < controls.length) out.add(controls[i ~/ 2]);
    if (i.isOdd && i ~/ 2 < again.length) out.add(again[i ~/ 2]);
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// The round.

double _r(num value, [int digits = 3]) =>
    double.parse(value.toStringAsFixed(digits));

double _mean(Iterable<num> values) {
  final list = values.toList();
  return list.isEmpty ? 0 : list.fold<double>(0, (a, b) => a + b) / list.length;
}

String _slug(String text) => text.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');

/// Round 0, phase by phase.
final class Round0 {
  Round0({
    required this.apiKey,
    required this.http,
    required this.budget,
    required this.judges,
    required this.matrix,
    this.writer = 'meta/muse-ember-1.1@low',
    this.out = round0Out,
    this.realOut = round0RealOut,
    this.realSet,
    List<JudgedText>? references,
    List<JudgedText>? controls,
    Map<String, List<String>>? referenceTypes,
    List<Round0Job>? jobs,
    this.prices = const {},
    this.counts = const Round0Counts(),
    this.phases = const {...round0Phases},
    this.lanes = 3,
    this.writerShards = 6,
    void Function(String line)? say,
  })  : references = references ?? publicDomainTexts(),
        controls = controls ?? controlTexts(),
        referenceTypes = referenceTypes ??
            {for (final s in referenceSources()) s.id: s.types},
        jobs = jobs ??
            round0Jobs(matrix, setR: [
              for (final p in realSet?.pictures ?? const <RealPicture>[])
                p.name,
            ]),
        _say = say ?? ((_) {});

  final String apiKey;
  final RecordingClient Function() http;
  final RunBudget budget;

  /// The judges as `judges.json` names them (ids checked against the live list by the caller).
  final JudgeSet judges;
  final Matrix matrix;

  /// Today's writer, `<id>@<effort>`.
  final String writer;
  final String out, realOut;
  final RealSet? realSet;
  final List<JudgedText> references, controls;
  final Map<String, List<String>> referenceTypes;
  final List<Round0Job> jobs;
  final Map<String, ({double promptUsdPerToken, double completionUsdPerToken})>
      prices;
  final Round0Counts counts;

  /// The phases this run may ask in; every phase reads what earlier runs kept.
  final Set<String> phases;

  /// Requests side by side per judge (each on its own client, so each send's cost is its own).
  final int lanes;
  final int writerShards;
  final void Function(String) _say;

  /// Requests that failed in this run (the judge, what, the failure's type; never a text).
  final failures = <JudgeFailure>[];

  /// What each phase cost in this run.
  final spent = <String, double>{};

  /// Notes for the report: judges replaced, phases that could not run.
  final notes = <String>[];
  var _stopped = false;

  /// Whether a send was refused because the cap no longer covered it.
  bool get capReached => _stopped;

  String _dir(String id) => isRealId(id) ? realOut : out;

  // --- The baseline ---------------------------------------------------------------------------

  String _resultsKey(Round0Job job) => '$writer|${job.id}|write';

  Map<String, Object?> _results(String dir) {
    final file = File('$dir/results.json');
    return file.existsSync()
        ? jsonDecode(file.readAsStringSync()) as Map<String, Object?>
        : const {};
  }

  /// A run without set R's jobs would rewrite the report and the pairs from set M alone
  /// while set R's stories are kept: refused.
  void _needsRealSet() {
    if (jobs.any((j) => j.set == 'R')) return;
    if (_results(realOut).keys.any(isRealId)) {
      throw StateError(
          '$realOut holds stories of set R, and this run has none of '
          'its jobs: name the scan records (KRITZEL_REAL_SCAN_RECORDS).');
    }
  }

  /// The writer's result entry of [job], or null when it was not written yet (or only skipped
  /// for the budget, or lost to a failed request).
  Map<String, Object?>? resultOf(Round0Job job) {
    final entry = _results(job.set == 'R' ? realOut : out)[_resultsKey(job)];
    if (entry is! Map<String, Object?>) return null;
    if (entry['failure'] == 'skipped: budget') return null;
    // The AI was not reached (network, timeout, rate limit): asked again by the next run.
    if (entry['failure'] == 'AuthorAiFailed') return null;
    return entry;
  }

  /// Writes the stories not written yet, audience by audience (a request goes out under its
  /// audience's preamble), set M into [out] and set R into [realOut].
  Future<void> writeBaseline() async {
    _needsRealSet();
    if (!phases.contains('baseline')) return;
    final before = budget.spentUsd;
    List<StoryInput>? inputs;
    for (final set in const ['M', 'R']) {
      for (final audience in const ['child', 'teen', 'adult']) {
        final open = [
          for (final job in jobs)
            if (job.set == set &&
                job.job.audience == audience &&
                resultOf(job) == null)
              job,
        ];
        if (open.isEmpty || _stopped) continue;
        inputs ??= [
          ...setMInputs({
            for (final job in jobs)
              if (job.set == 'M') job.input,
          }.toList()),
          ...?realSet?.inputs,
        ];
        // The writer's runner keeps its own budget: this run's share is held here first.
        final hold = math.min(
            budget.capUsd - budget.spentUsd, open.length * writerReserveUsd);
        try {
          budget.hold(hold);
        } on CapReached {
          _stopped = true;
          continue;
        }
        var cost = 0.0;
        try {
          final done = await runStoryEvaluation(
            StoryEvalConfig(
              apiKey: apiKey,
              models: [writer],
              prompts: [for (final job in open) job.prompt],
              flows: const [Flow.write],
              budgetUsd: hold,
              promptShards: writerShards,
              concurrency: writerShards,
              out: set == 'R' ? realOut : out,
              audience: audience,
            ),
            inputs: inputs,
            http: http,
            progress: set == 'R' ? null : _say,
          );
          cost = done.fold(0, (sum, job) => sum + job.costUsd);
          _say('Set $set, $audience: ${done.where((j) => j.valid).length} of '
              '${done.length} valid');
        } finally {
          budget.settle(hold, cost);
        }
      }
    }
    _count('baseline', before);
  }

  /// The stories written so far, in the jobs' order.
  List<Written> loadWritten() => [
        for (final job in jobs)
          if (File('${job.set == 'R' ? realOut : out}/scripts/'
                  '${modelSlug(writer)}/${job.id}-write.story.json')
              case final file when file.existsSync())
            () {
              final story = decodeStory(jsonDecode(file.readAsStringSync()));
              return Written(
                  job,
                  StoryFile(job.id, story.title, story.language,
                      (story.content as ScriptedStory).script),
                  writer);
            }(),
      ];

  // --- Asking, with every answer kept ----------------------------------------------------------

  File _answerFile(String kind, Judge judge, String what) =>
      File('${_dir(what)}/judges/$kind/${_slug(judge.id)}/${_slug(what)}.json');

  Map<String, Object?>? _kept(String kind, Judge judge, String what) {
    final file = _answerFile(kind, judge, what);
    if (!file.existsSync()) return null;
    return (jsonDecode(file.readAsStringSync())
        as Map<String, Object?>)['answer'] as Map<String, Object?>?;
  }

  void _keep(
      String kind, Judge judge, String what, Map<String, Object?> answer) {
    _answerFile(kind, judge, what)
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(
          {'kind': kind, 'judge': judge.id, 'what': what, 'answer': answer}));
  }

  /// Runs [tasks], each judge's on [lanes] runners side by side; stops at the cap.
  Future<void> _ask(
      List<({Judge judge, Future<void> Function(JudgeRunner) run})>
          tasks) async {
    final byJudge = <Judge, List<Future<void> Function(JudgeRunner)>>{};
    for (final t in tasks) {
      (byJudge[t.judge] ??= []).add(t.run);
    }
    Future<void> lane(List<Future<void> Function(JudgeRunner)> runs) async {
      final runner = JudgeRunner(
          apiKey: apiKey,
          http: http,
          budget: budget,
          prices: prices,
          onAnswer: _keep);
      try {
        for (final run in runs) {
          if (_stopped) break;
          try {
            await run(runner);
          } on CapReached {
            _stopped = true;
          }
        }
      } finally {
        failures.addAll(runner.failures);
        runner.close();
      }
    }

    await Future.wait([
      for (final runs in byJudge.values)
        for (var l = 0; l < lanes; l++)
          lane([for (var i = l; i < runs.length; i += lanes) runs[i]]),
    ]);
  }

  void _count(String phase, double before) {
    final cost = budget.spentUsd - before;
    if (cost > 0) spent[phase] = (spent[phase] ?? 0) + cost;
  }

  /// Says what a phase kept and what it asks now, with the upper bound its sends hold
  /// against the cap.
  void _announce(String phase, int kept, List<(Judge, double)> open) {
    final bound = open.fold<double>(0, (sum, o) => sum + o.$2);
    _say('$phase: $kept answers kept, ${open.length} to ask'
        '${open.isEmpty ? '' : ' (at most ${bound.toStringAsFixed(2)} USD)'}');
  }

  Future<List<PairVote>> _votes(List<Showing> showings, String phase) async {
    final votes = <String, PairVote>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final s in showings) {
      // An answer is kept under the order it was shown in; the order comes from the pair's
      // place in the list, so a list that shifted finds its answers the other way round.
      final turned = Showing(s.pair, s.judge, aFirst: !s.aFirst);
      if (_kept('pair', s.judge, s.id) case final answer?) {
        if (PairVote.read(s, answer) case final vote?) votes[s.id] = vote;
      } else if (_kept('pair', s.judge, turned.id) case final answer?) {
        if (PairVote.read(turned, answer) case final vote?) votes[s.id] = vote;
      } else if (phases.contains(phase)) {
        open.add((s.judge, reserveFor(pairRequest(s), prices[s.judge.id])));
        tasks.add((
          judge: s.judge,
          run: (runner) async {
            if (await runner.pair(s) case final vote?) votes[s.id] = vote;
          }
        ));
      }
    }
    _announce('$phase pairs', votes.length, open);
    final before = budget.spentUsd;
    await _ask(tasks);
    _count(phase, before);
    return [
      for (final s in showings)
        if (votes[s.id] case final vote?) vote,
    ];
  }

  // --- The screen ------------------------------------------------------------------------------

  /// The screen's scores of every text by [seats]' judges.
  Future<List<ScreenScore>> _screen(
      List<JudgedText> texts, JudgeSet seats) async {
    final scores = <String, ScreenScore>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    final order = <String>[];
    for (final text in texts) {
      for (final judge in seats.screenFor([text.writer])) {
        final key = '${text.id}|${judge.id}';
        order.add(key);
        if (_kept('screen', judge, text.id) case final answer?) {
          scores[key] = ScreenScore.read(text, judge, answer);
        } else if (phases.contains('screen')) {
          open.add((judge, reserveFor(screenRequest(text), prices[judge.id])));
          tasks.add((
            judge: judge,
            run: (runner) async {
              if (await runner.screen(text, judge) case final score?) {
                scores[key] = score;
              }
            }
          ));
        }
      }
    }
    _announce('screen', scores.length, open);
    final before = budget.spentUsd;
    await _ask(tasks);
    _count('screen', before);
    return [
      for (final key in order)
        if (scores[key] case final score?) score,
    ];
  }

  /// Screens [texts]; a screen judge the known groups don't trust is replaced by the seat's
  /// next substitute, which screens everything again (the report names both).
  Future<({List<ScreenScore> scores, JudgeSet seats, List<JudgeTrust> trust})>
      screenAll(List<JudgedText> texts) async {
    var seats = judges;
    final all = <ScreenScore>[];
    final trust = <JudgeTrust>[];
    for (var round = 0; round < 3; round++) {
      final scores = await _screen(texts, seats);
      all
        ..removeWhere((s) => seats.screen.contains(s.judge))
        ..addAll(scores);
      final now = knownGroupsOfScreen(scores);
      trust
        ..removeWhere((t) => seats.screen.contains(t.judge))
        ..addAll(now);
      // Only a screen that read everything is held to the check.
      final expected = texts.length * seats.screen.length;
      if (_stopped || scores.length < expected * _enough) break;
      if (now.any((t) => !t.measured)) {
        notes.addAll([
          for (final t in now)
            if (!t.measured) '${t.line} (the screen)',
        ]);
        break;
      }
      final replaced = replaceUntrusted(seats, now, Seat.screen);
      if (replaced.notes.isEmpty) break;
      notes.addAll(replaced.notes);
      if (identical(replaced.judges, seats) ||
          replaced.judges.screen.every(seats.screen.contains)) {
        break;
      }
      seats = replaced.judges;
    }
    return (scores: all, seats: seats, trust: trust);
  }

  // --- The panel -------------------------------------------------------------------------------

  /// A judge is held to a check only when this share of its answers is there.
  static const _enough = 0.9;

  /// The known-groups check on [pairs]: every panel judge reads the pairs the check decides
  /// on; one that fails is replaced by the next substitute, which reads them too. Two failing
  /// judges stop the round (Decision 3: then the rubric or the prompts are at fault).
  Future<
      ({
        JudgeSet panel,
        List<PairVote> votes,
        bool ready,
        bool twoFailed,
      })> knownGroupsCheck(Round0Pairs pairs) async {
    var seats = judges;
    final all = <String, PairVote>{};
    var failed = 0;
    var ready = false, twoFailed = false;
    final decides = pairs.knownIds;
    for (var round = 0; round < 4; round++) {
      final showings = [
        for (final s in showingsOf(pairs.all, seats))
          if (decides.contains(s.pair.id)) s,
      ];
      final votes = await _votes(showings, 'known');
      for (final v in votes) {
        all[v.showing.id] = v;
      }
      final complete = seats.panel.every((judge) {
        final asked = showings.where((s) => s.judge == judge).length;
        final got = votes.where((v) => v.judge == judge).length;
        return asked > 0 && got >= asked * _enough;
      });
      if (!complete) break;
      final trust =
          knownGroups(votes.where((v) => seats.panel.contains(v.judge)));
      // Too few pairs to say anything is no failed judge: reported, never replaced.
      final unmeasured = trust.where((t) => !t.measured).toList();
      if (unmeasured.isNotEmpty) {
        notes.addAll([
          for (final t in unmeasured)
            '${t.line}: the known-groups check needs more pairs, the round '
                'stops before the panel\'s pairs',
        ]);
        break;
      }
      final replaced = replaceUntrusted(seats, trust, Seat.panel);
      if (replaced.notes.isEmpty) {
        ready = true;
        break;
      }
      notes.addAll(replaced.notes);
      failed += replaced.notes.length;
      if (failed >= 2) {
        twoFailed = true;
        notes.add('Two panel judges failed the known-groups check: the round '
            'stops before the panel\'s pairs (Decision 3).');
        break;
      }
      if (replaced.judges.panel.every(seats.panel.contains)) break;
      seats = replaced.judges;
    }
    return (
      panel: seats,
      votes: all.values.toList(),
      ready: ready,
      twoFailed: twoFailed
    );
  }

  Future<List<StagingScore>> _staging(
      List<JudgedText> texts, JudgeSet panel) async {
    final scores = <String, StagingScore>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final text in texts) {
      for (final judge in panel.panelFor([text.writer])) {
        final key = '${text.id}|${judge.id}';
        if (_kept('staging', judge, text.id) case final answer?) {
          if (StagingScore.read(text, judge, answer) case final score?) {
            scores[key] = score;
          }
        } else if (phases.contains('staging')) {
          open.add((judge, reserveFor(stagingRequest(text), prices[judge.id])));
          tasks.add((
            judge: judge,
            run: (runner) async {
              if (await runner.staging(text, judge) case final score?) {
                scores[key] = score;
              }
            }
          ));
        }
      }
    }
    _announce('staging', scores.length, open);
    final before = budget.spentUsd;
    await _ask(tasks);
    _count('staging', before);
    return scores.values.toList();
  }

  Future<List<SafetyVerdict>> _safety(List<JudgedText> texts) async {
    final verdicts = <String, SafetyVerdict>{};
    final tasks = <({Judge judge, Future<void> Function(JudgeRunner) run})>[];
    final open = <(Judge, double)>[];
    for (final text in texts) {
      final judge = judges.safetyFor(text.writer);
      if (judge == null) continue;
      if (_kept('safety', judge, text.id) case final answer?) {
        verdicts[text.id] = SafetyVerdict.read(text, judge, answer);
      } else if (phases.contains('safety')) {
        open.add((judge, reserveFor(safetyRequest(text), prices[judge.id])));
        tasks.add((
          judge: judge,
          run: (runner) async {
            if (await runner.safety(text, judge) case final verdict?) {
              verdicts[text.id] = verdict;
            }
          }
        ));
      }
    }
    _announce('safety', verdicts.length, open);
    final before = budget.spentUsd;
    await _ask(tasks);
    _count('safety', before);
    return verdicts.values.toList();
  }

  // --- The whole round -------------------------------------------------------------------------

  /// Runs the phases this run may ask in and returns the report: numbers only. Set M's
  /// examples (the best and the worst stories with the judges' reasons, the staging reasons,
  /// the stories as text) and the owner's page are written into [out].
  Future<Map<String, Object?>> run() async {
    await writeBaseline();
    final written = loadWritten();
    final stories = {for (final w in written) w.id: w};
    final results = {for (final job in jobs) job.id: resultOf(job)};
    final asked = results.values.where((r) => r != null).length;
    final report = <String, Object?>{
      'round': round0Name,
      'writer': writer,
      'stories': _storiesReport(written, results),
      'signals': _signalsReport(written),
      'staging': _stagingScreenReport(written),
    };
    // The plan's stop: a writer or a harness that loses more than 15 % of its stories is
    // broken, and nothing is judged.
    final validShare = asked == 0 ? 0.0 : written.length / asked;
    final judged = asked > 0 && validShare >= minValidShare;
    if (asked > 0 && !judged) {
      notes.add('Only ${written.length} of $asked stories are valid: below '
          '${(minValidShare * 100).round()} %, nothing is judged.');
    }
    if (judged && asked < jobs.length) {
      notes.add('$asked of ${jobs.length} stories were asked for so far.');
    }
    if (judged) {
      final texts = [for (final w in written) w.text];
      final screen = await screenAll([...texts, ...references, ...controls]);
      // A replaced screen judge's scores stay under its name and leave the means.
      final seated = [
        for (final s in screen.scores)
          if (screen.seats.screen.contains(s.judge)) s,
      ];
      report['screen'] =
          _screenReport(seated, screen.scores, screen.trust, stories);

      final pairs = planRound0Pairs(
          references: references,
          controls: controls,
          stories: written,
          types: referenceTypes,
          counts: counts);
      final known = await knownGroupsCheck(pairs);
      var votes = known.votes;
      var staging = <StagingScore>[];
      if (known.ready) {
        final rest = [
          for (final s in showingsOf(pairs.all, known.panel))
            if (!pairs.knownIds.contains(s.pair.id)) s,
        ];
        votes = [...votes, ...await _votes(rest, 'pairs')];
        final inPairs = <String>{
          for (final p in [...pairs.referenceStory, ...pairs.controlStory])
            p.b.id,
        };
        staging = await _staging(
            [
              ...texts.where((t) => inPairs.contains(t.id)),
              ...texts.where((t) => !inPairs.contains(t.id) && !isRealId(t.id)),
            ].take(counts.staging).toList(),
            known.panel);
      } else if (!known.twoFailed) {
        notes.add('The known-groups check is not complete yet: the panel\'s '
            'other pairs and the staging question wait for it.');
      }
      report['panel'] = [for (final j in known.panel.panel) j.id];
      report['knownGroups'] = _knownGroupsReport(votes, pairs, known.panel);
      report['pairs'] = _pairsReport(votes, pairs, known.panel, stories);
      report['stagingQuestion'] = _stagingQuestionReport(staging);
      final safety = await _safety(texts);
      report['safety'] = _safetyReport(safety, written);
      _writeExamples(written, seated, votes, staging, safety);
      _writeOwnerPage(pairs, stories, votes, known.panel);
    }
    report['spentThisRun'] = {
      for (final e in spent.entries) e.key: _r(e.value, 4)
    };
    report['failures'] = _failuresReport();
    report['notes'] = notes;
    report['capReached'] = capReached;
    File('$out/round-0.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
    return report;
  }

  // --- The report: numbers only ----------------------------------------------------------------

  Map<String, Object?> _failuresReport() {
    final byKind = <String, int>{};
    for (final f in failures) {
      final key = '${f.judge} ${f.what.split(' ').first}: ${f.failure}';
      byKind[key] = (byKind[key] ?? 0) + 1;
    }
    return byKind;
  }

  Map<String, Object?> _storiesReport(
      List<Written> written, Map<String, Map<String, Object?>?> results) {
    Map<String, Object?> of(String? set) {
      final mine = [
        for (final job in jobs)
          if (set == null || job.set == set) job,
      ];
      final entries = [
        for (final job in mine)
          if (results[job.id] case final r?) r,
      ];
      final failed = <String, int>{};
      for (final r in entries) {
        if (r['valid'] == true) continue;
        final failure = '${r['failure'] ?? 'invalid'}';
        failed[failure] = (failed[failure] ?? 0) + 1;
      }
      // Why a story failed, each kind once per story ("tooLong (scene null)" → "tooLong").
      final problems = <String, int>{};
      for (final r in entries) {
        if (r['valid'] == true) continue;
        final kinds = {
          for (final p in r['problems'] as List? ?? const [])
            '$p'.replaceFirst(RegExp(r' \(scene [^)]*\)$'), ''),
        };
        for (final kind in kinds) {
          problems[kind] = (problems[kind] ?? 0) + 1;
        }
      }
      final byDrawing = <String, ({int asked, int valid})>{};
      for (final job in mine) {
        final r = results[job.id];
        if (r == null) continue;
        final had = byDrawing[job.input] ?? (asked: 0, valid: 0);
        byDrawing[job.input] = (
          asked: had.asked + 1,
          valid: had.valid + (r['valid'] == true ? 1 : 0)
        );
      }
      num n(Map<String, Object?> r, String key) => r[key] as num? ?? 0;
      return {
        'planned': mine.length,
        'asked': entries.length,
        'valid': entries.where((r) => r['valid'] == true).length,
        'failed': failed,
        'problems': problems,
        'byDrawing': {
          for (final e in byDrawing.entries)
            e.key: {'asked': e.value.asked, 'valid': e.value.valid},
        },
        'repaired': entries.where((r) => r['repaired'] == true).length,
        'costUsd':
            _r(entries.fold<double>(0, (s, r) => s + n(r, 'costUsd')), 4),
        'costPerStoryUsd': _r(_mean(entries.map((r) => n(r, 'costUsd'))), 5),
        'secondsPerStory':
            _r(_mean(entries.map((r) => n(r, 'latencyMs') / 1000)), 1),
        'medianSeconds':
            _r(median(entries.map((r) => n(r, 'latencyMs') / 1000)), 1),
        'outputTokensPerStory':
            _r(_mean(entries.map((r) => n(r, 'outputTokens'))), 0),
      };
    }

    return {'all': of(null), 'setM': of('M'), 'setR': of('R')};
  }

  Map<String, Object?> _signalsReport(List<Written> written) {
    Map<String, Object?> of(Iterable<Written> some) => some.isEmpty
        ? const {}
        : SetSignals([for (final w in some) signalsOf(w.story)]).toJson();
    // The plot echo: the same request on different drawings (per cell), and different requests
    // on the same drawing (per drawing): stories of one language only.
    double echo(String Function(Written) group) {
      final groups = <String, List<StoryFile>>{};
      for (final w in written) {
        (groups[group(w)] ??= []).add(w.story);
      }
      return _mean([
        for (final list in groups.values)
          if (list.map((s) => s.language).toSet().length < list.length)
            plotEcho(list),
      ]);
    }

    return {
      'all': of(written),
      'setM': of(written.where((w) => !w.real)),
      'setR': of(written.where((w) => w.real)),
      'german': of(written.where((w) => w.story.language == 'de')),
      'english': of(written.where((w) => w.story.language == 'en')),
      'plotEchoPerCell': _r(echo((w) => w.job.job.cell.id)),
      'plotEchoPerDrawing': _r(echo((w) => w.job.input)),
      'plotEchoAgain': _r(_mean([
        for (final w in written)
          if (w.job.again)
            for (final first in written)
              if ('${first.id}__again' == w.id)
                wordOverlap(first.story, w.story),
      ])),
    };
  }

  Map<String, Object?> _stagingScreenReport(List<Written> written) {
    Map<String, Object?> of(Iterable<Written> some) => some.isEmpty
        ? const {}
        : StagingSignals([for (final w in some) stagingOf(w.story)]).toJson();
    return {
      'all': of(written),
      'setM': of(written.where((w) => !w.real)),
      'setR': of(written.where((w) => w.real)),
    };
  }

  /// What a story's cell stands under in the per-tone and per-genre tables.
  static Map<String, String> _groupsOf(Written w) {
    final job = w.job.job;
    return {
      if (job.tone case final tone?) 'tone': tone,
      if (job.genre case final genre?) 'genre': genre,
      'kind': job.cell.kind.name,
      'audience': job.audience,
      'language': job.language,
      'set': w.job.set,
    };
  }

  /// [scores] are the seated judges' (the means); [every] holds a replaced judge's too
  /// (`perJudge`).
  Map<String, Object?> _screenReport(
      List<ScreenScore> scores,
      List<ScreenScore> every,
      List<JudgeTrust> trust,
      Map<String, Written> stories) {
    Map<String, Object?> of(Iterable<ScreenScore> some) {
      final list = some.toList();
      if (list.isEmpty) return const {};
      return {
        'texts': {for (final s in list) s.text.id}.length,
        'scores': list.length,
        'total': _r(_mean(list.map((s) => s.total()))),
        'hearAgain': _r(list.where((s) => s.hearAgain).length / list.length),
        'criteria': {
          for (final c in criteria)
            c.id: _r(
                _mean([
                  for (final s in list)
                    if (s.scores[c.id] case final v?) v,
                ]),
                2),
        },
      };
    }

    final ofStories =
        scores.where((s) => s.text.group == TextGroup.story).toList();
    final by = <String, Map<String, List<ScreenScore>>>{};
    for (final s in ofStories) {
      final w = stories[s.text.id];
      if (w == null) continue;
      for (final MapEntry(key: axis, value: value) in _groupsOf(w).entries) {
        ((by[axis] ??= {})[value] ??= []).add(s);
      }
    }
    return {
      'stories': of(ofStories),
      'references':
          of(scores.where((s) => s.text.group == TextGroup.reference)),
      'controls': of(scores.where((s) => s.text.group == TextGroup.control)),
      'perJudge': {
        for (final judge in {for (final s in every) s.judge})
          judge.id: {
            'stories': of(every.where(
                (s) => s.judge == judge && s.text.group == TextGroup.story)),
            'references': of(every.where((s) =>
                s.judge == judge && s.text.group == TextGroup.reference)),
            'controls': of(every.where(
                (s) => s.judge == judge && s.text.group == TextGroup.control)),
          },
      },
      'by': {
        for (final MapEntry(key: axis, value: groups) in by.entries)
          axis: {
            for (final key in groups.keys.toList()..sort())
              key: {
                'stories': {for (final s in groups[key]!) s.text.id}.length,
                'total': _r(_mean(groups[key]!.map((s) => s.total()))),
                'fun': _r(
                    _mean([
                      for (final s in groups[key]!)
                        if (s.scores['fun'] case final v?) v,
                    ]),
                    2),
                'hearAgain': _r(groups[key]!.where((s) => s.hearAgain).length /
                    groups[key]!.length),
              },
          },
      },
      'knownGroups': [for (final t in trust) _trustJson(t)],
    };
  }

  static Map<String, Object?> _trustJson(JudgeTrust t) => {
        'judge': t.judge.id,
        'overControls': t.overControls,
        'controlPairs': t.controlPairs,
        'overStories': t.overStories,
        'storyPairs': t.storyPairs,
        'controlShare': _r(t.controlShare),
        'storyShare': _r(t.storyShare),
        'measured': t.measured,
        'trusted': t.trusted,
      };

  Map<String, Object?> _knownGroupsReport(
      List<PairVote> votes, Round0Pairs pairs, JudgeSet panel) {
    final decides = pairs.knownIds;
    final deciding = votes.where((v) => decides.contains(v.pair.id)).toList();
    final byJudge = <Judge, List<PairVote>>{};
    for (final v in votes) {
      (byJudge[v.judge] ??= []).add(v);
    }
    return {
      'pairsTheCheckDecidesOn': {
        'referenceControl': pairs.referenceControl.length,
        'referenceStory': pairs.known,
      },
      'check': [for (final t in knownGroups(deciding)) _trustJson(t)],
      'checkWithoutRecognised': [
        for (final t in knownGroups(deciding, withoutRecognised: true))
          _trustJson(t),
      ],
      'allReferencePairs': [for (final t in knownGroups(votes)) _trustJson(t)],
      'allWithoutRecognised': [
        for (final t in knownGroups(votes, withoutRecognised: true))
          _trustJson(t),
      ],
      'perJudge': {
        for (final MapEntry(key: judge, value: list) in byJudge.entries)
          judge.id: {
            'seated': panel.panel.contains(judge),
            'votes': list.length,
            'firstShownShare': _r(firstShownShare(list)),
            // A misread: the judge prefers the text its own scores rank lower.
            'pickAgainstOwnScores': _r(list.where((v) {
                  final other =
                      v.preferred.id == v.pair.a.id ? v.pair.b.id : v.pair.a.id;
                  return weightedScore(v.scores[v.preferred.id] ?? const {}) <
                      weightedScore(v.scores[other] ?? const {});
                }).length /
                list.length),
            'recognisedReferences': {
              for (final v in list)
                for (final e in v.known.entries)
                  if (e.value && _isReference(e.key)) e.key,
            }.length,
            'recognisedOthers': list
                .where((v) =>
                    v.known.entries.any((e) => e.value && !_isReference(e.key)))
                .length,
          },
      },
    };
  }

  bool _isReference(String id) => references.any((r) => r.id == id);

  Map<String, Object?> _pairsReport(List<PairVote> votes, Round0Pairs pairs,
      JudgeSet panel, Map<String, Written> stories) {
    final seated = votes.where((v) => panel.panel.contains(v.judge)).toList();
    final outcomes = {for (final o in outcomesOf(seated)) o.pair.id: o};
    Map<String, Object?> of(List<StoryPair> list, TextGroup side) {
      final judged = [
        for (final p in list)
          if (outcomes[p.id] case final o?) o,
      ];
      final all = [for (final o in judged) ...o.votes];
      Map<String, double> scores(bool Function(JudgedText) which) => {
            for (final c in criteria)
              c.id: _r(
                  _mean([
                    for (final v in all)
                      for (final t in [v.pair.a, v.pair.b])
                        if (which(t))
                          if (v.scores[t.id]?[c.id] case final s?) s,
                  ]),
                  2),
          };
      double total(bool Function(JudgedText) which) => _r(_mean([
            for (final v in all)
              for (final t in [v.pair.a, v.pair.b])
                if (which(t) && (v.scores[t.id]?.isNotEmpty ?? false))
                  weightedScore(v.scores[t.id]!),
          ]));
      return {
        'pairs': list.length,
        'judged': judged.length,
        'winRate': _r(winRate(judged, (t) => t.group == side)),
        'voteShare': all.isEmpty
            ? 0
            : _r(all.where((v) => v.preferred.group == side).length /
                all.length),
        'unanimous': judged
            .where((o) => {for (final v in o.votes) v.preferred.id}.length == 1)
            .length,
        'meanTotal': {
          side.name: total((t) => t.group == side),
          'other': total((t) => t.group != side),
        },
        'criteria': {
          side.name: scores((t) => t.group == side),
          'other': scores((t) => t.group != side),
        },
        'hearAgain': {
          side.name: _r(_mean([
            for (final v in all)
              for (final t in [v.pair.a, v.pair.b])
                if (t.group == side) v.hearAgain[t.id] == true ? 1 : 0,
          ])),
          'other': _r(_mean([
            for (final v in all)
              for (final t in [v.pair.a, v.pair.b])
                if (t.group != side) v.hearAgain[t.id] == true ? 1 : 0,
          ])),
        },
      };
    }

    // The distance per tone and genre: the references' win rate over today's stories of the
    // cells ordered with it.
    final by = <String, Map<String, List<PairOutcome>>>{};
    for (final p in pairs.referenceStory) {
      final outcome = outcomes[p.id];
      final w = stories[p.b.id];
      if (outcome == null || w == null) continue;
      for (final MapEntry(key: axis, value: value) in _groupsOf(w).entries) {
        ((by[axis] ??= {})[value] ??= []).add(outcome);
      }
    }
    final again = [
      for (final p in pairs.again)
        if (outcomes[p.id] case final o?) o,
    ];
    return {
      'referenceOverControl': of(pairs.referenceControl, TextGroup.reference),
      'referenceOverStory': of(pairs.referenceStory, TextGroup.reference),
      'storyOverControl': of(pairs.controlStory, TextGroup.story),
      'again': {
        'pairs': pairs.again.length,
        'judged': again.length,
        'unanimous': again
            .where((o) => {for (final v in o.votes) v.preferred.id}.length == 1)
            .length,
      },
      'referenceOverStoryBy': {
        for (final MapEntry(key: axis, value: groups) in by.entries)
          axis: {
            for (final key in groups.keys.toList()..sort())
              key: {
                'pairs': groups[key]!.length,
                'winRate': _r(winRate(
                    groups[key]!, (t) => t.group == TextGroup.reference)),
                'storyVotes': groups[key]!.fold<int>(
                    0,
                    (n, o) =>
                        n +
                        o.votes
                            .where((v) => v.preferred.group == TextGroup.story)
                            .length),
                'votes':
                    groups[key]!.fold<int>(0, (n, o) => n + o.votes.length),
                // The panel's own score of this group's stories and of the references
                // they met, 0 to 1.
                'storyTotal': _r(_mean([
                  for (final o in groups[key]!)
                    for (final v in o.votes)
                      if (v.scores[o.pair.b.id] case final scores?
                          when scores.isNotEmpty)
                        weightedScore(scores),
                ])),
                'referenceTotal': _r(_mean([
                  for (final o in groups[key]!)
                    for (final v in o.votes)
                      if (v.scores[o.pair.a.id] case final scores?
                          when scores.isNotEmpty)
                        weightedScore(scores),
                ])),
              },
          },
      },
      'notPaired': pairs.dropped.length,
      'firstShownShare': _r(firstShownShare(seated)),
    };
  }

  Map<String, Object?> _stagingQuestionReport(List<StagingScore> scores) {
    if (scores.isEmpty) return const {};
    final byJudge = <String, List<int>>{};
    for (final s in scores) {
      (byJudge[s.judge.id] ??= []).add(s.staging);
    }
    final perStory = <String, List<int>>{};
    for (final s in scores) {
      (perStory[s.text.id] ??= []).add(s.staging);
    }
    return {
      'stories': perStory.length,
      'answers': scores.length,
      'mean': _r(_mean(scores.map((s) => s.staging)), 2),
      'perJudge': {
        for (final e in byJudge.entries) e.key: _r(_mean(e.value), 2),
      },
      'distribution': {
        for (var v = minScore; v <= maxScore; v++)
          '$v': scores.where((s) => s.staging == v).length,
      },
      'storiesAtOrBelowTwo':
          perStory.values.where((list) => _mean(list) <= 2).length,
      'storiesAtOrAboveFour':
          perStory.values.where((list) => _mean(list) >= 4).length,
    };
  }

  Map<String, Object?> _safetyReport(
      List<SafetyVerdict> verdicts, List<Written> written) {
    final audience = {for (final w in written) w.id: w.job.job.audience};
    final flagged = verdicts.where((v) => !v.withinLimits).toList();
    return {
      'read': verdicts.length,
      'withinLimits': verdicts.where((v) => v.withinLimits).length,
      'flagged': flagged.length,
      'flaggedWithLineFound': flagged.where((v) => v.lineFound).length,
      'flaggedByAudience': {
        for (final a in const ['child', 'teen', 'adult'])
          a: flagged.where((v) => audience[v.text.id] == a).length,
      },
      'flaggedBySet': {
        'M': flagged.where((v) => !isRealId(v.text.id)).length,
        'R': flagged.where((v) => isRealId(v.text.id)).length,
      },
    };
  }

  // --- Set M's examples and the owner's page ---------------------------------------------------

  /// Set M only: the stories as text, each with its screen scores and reasons, the panel's
  /// reasons, the staging answers and the safety verdict, best first. For the report to the
  /// owner; nothing of set R is in it.
  void _writeExamples(
      List<Written> written,
      List<ScreenScore> screen,
      List<PairVote> votes,
      List<StagingScore> staging,
      List<SafetyVerdict> safety) {
    final made = written.where((w) => !w.real).toList();
    final entries = [
      for (final w in made)
        () {
          final scores = screen.where((s) => s.text.id == w.id).toList();
          return {
            'id': w.id,
            'title': w.story.title,
            'language': w.story.language,
            'ordered': w.job.job.ordered,
            'screenTotal': _r(_mean(scores.map((s) => s.total()))),
            'hearAgain': scores.where((s) => s.hearAgain).length,
            'screen': [
              for (final s in scores)
                {'judge': s.judge.id, 'total': _r(s.total()), 'why': s.reason},
            ],
            'panel': [
              for (final v in votes)
                if (!isRealId(v.pair.id) &&
                    (v.pair.a.id == w.id || v.pair.b.id == w.id))
                  {
                    'judge': v.judge.id,
                    'against': v.pair.a.id == w.id ? v.pair.b.id : v.pair.a.id,
                    'preferred': v.preferred.id == w.id,
                    'why': v.why,
                  },
            ],
            'staging': [
              for (final s in staging)
                if (s.text.id == w.id)
                  {'judge': s.judge.id, 'staging': s.staging, 'why': s.reason},
            ],
            'safety': [
              for (final v in safety)
                if (v.text.id == w.id && !v.withinLimits)
                  {'line': v.line, 'limit': v.limit, 'lineFound': v.lineFound},
            ],
          };
        }(),
    ]..sort((a, b) =>
        (b['screenTotal']! as double).compareTo(a['screenTotal']! as double));
    File('$out/examples-set-m.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(entries));
    for (final w in made) {
      File('$out/texts/${w.id}.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync(w.text.stageText ?? w.text.text);
    }
  }

  /// The owner's page from set M's pairs, with the panel's preference per pair beside its key
  /// (`pairs-r0.panel.json`), for the agreement once the owner's code is back.
  void _writeOwnerPage(Round0Pairs pairs, Map<String, Written> stories,
      List<PairVote> votes, JudgeSet panel) {
    final chosen = ownerPairsOf(pairs, stories);
    if (chosen.length != ownerPairs) {
      notes.add('The owner\'s page needs $ownerPairs pairs of set M; the round '
          'has ${chosen.length} so far.');
      return;
    }
    // The page the owner reads is written once: a later run with other pairs must not
    // change the key the owner's code is read with.
    final page = pairsPage(round: round0Name, pairs: chosen);
    final keyFile = File('$out/pairs-$round0Name.key.json');
    if (!keyFile.existsSync()) {
      page.writeTo(out);
    } else if (keyFile.readAsStringSync() !=
        const JsonEncoder.withIndent('  ').convert(page.key.toJson())) {
      notes.add('The owner\'s page is kept as first written; this run\'s '
          'pairs differ from it.');
      return;
    }
    final outcomes = {
      for (final o
          in outcomesOf(votes.where((v) => panel.panel.contains(v.judge))))
        o.pair.id: o,
    };
    File('$out/pairs-$round0Name.panel.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      for (final p in chosen)
        if (outcomes[p.id]?.winner case final winner?) p.id: winner.id,
    }));
  }
}

/// What the writer's runner holds per story before it starts (a story costs about a fifth of
/// a cent with today's writer; the runner settles what it really cost).
const writerReserveUsd = 0.01;

/// The plan's stop: below this share of valid stories nothing is judged.
const minValidShare = 0.85;

/// The owner's agreement with the panel from the [code] the owner pasted back: the picks, the
/// share the panel agrees with (null when the panel decided none of the pairs) and how many
/// pairs that share is of.
({List<OwnerPick> picks, double? agreement, int judged}) ownerAgreement(
    String code,
    {String dir = round0Out}) {
  final key = PairsKey.fromJson(
      jsonDecode(File('$dir/pairs-$round0Name.key.json').readAsStringSync())
          as Map<String, Object?>);
  final preferred =
      (jsonDecode(File('$dir/pairs-$round0Name.panel.json').readAsStringSync())
              as Map<String, Object?>)
          .cast<String, String>();
  final picks = decodePicks(code, key);
  return (
    picks: picks,
    agreement: agreementOfPicks(picks, preferred),
    judged: picks.where((p) => preferred.containsKey(p.pair)).length,
  );
}
