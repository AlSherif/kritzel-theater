// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show WordCheck;
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show decodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';

import '../ai_scan_eval.dart' show RecordingClient, modelIdOf;
import '../story_inputs.dart' show StoryInput;
import 'asking.dart';
import 'cards/draft_cards.dart';
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'pipeline/arms.dart';
import 'pipeline/play_text.dart';
import 'pipeline/text_calls.dart' show Price;
import 'preamble_wording.dart';
import 'round_0.dart' show isRealId, round0Out, round0RealOut, todaysWriter;
import 'signals.dart';
import 'staging.dart';
import 'story_text.dart';

// Round 1 of the story-quality rounds (plan round-1-variants): which way of writing makes the
// stories better. Every arm writes the same stories (26 cells, each on a made-up drawing and
// on a real picture, the language chosen apart from the drawing) its own way: A today's
// writer, A2 the one call with the draft cards, B a plan field first, C the plan and the play
// as one text and then the stager, D plan, play and cold edit and then the stager. Code counts
// validity, cost, the staging signals and what the stager changed; two small models screen
// every story; the panel compares the same story of two arms, pair by pair. The winner (W,
// Decision 4) is then varied: an exemplar or a beat summary, no spice, the child preamble under
// test, the full length, other writer models, and passes on the weakest cards.
//
// Every answer is kept on disk as it comes back, so the round runs in phases and a later run
// asks only what is missing. Everything made from set R is written below [round1RealOut],
// outside the repository; the report holds numbers only.

const round1Plan = 'round-1-variants';
const round1Name = 'r1';
const round1Out = 'build/eval/story-quality/round-1';
const round1RealOut = '$realSetOut/round-1';

/// The round's phases, in order. `report` asks nothing.
const round1Phases = [
  'pipelines',
  'screen',
  'pairs',
  'variants',
  'variantPairs',
  'staging',
  'safety',
  'report',
];

/// The cells beside the matrix's round 1 subset: `sarcastic` for young children a second time
/// (48 child stories per preamble wording, Decision 7) and for grown-ups (the three audiences).
const extraCells = ['audience-sarcastic-child', 'audience-sarcastic-adult'];

/// The round's stories: every cell on one drawing of set M and, with [setR], on one real
/// picture. The language is chosen apart from the drawing (round 0 could not tell them apart):
/// cell i plays on drawing i mod 4 in German when i div 4 is even, else in English, and on
/// picture i mod 3 in the other language, so every drawing and picture gets both languages
/// and every cell is written in both.
List<ArmJob> round1Jobs(Matrix matrix, {List<String> setR = const []}) {
  final byId = {for (final cell in matrix.cells) cell.id: cell};
  final cells = [...matrix.round1, for (final id in extraCells) byId[id]!];
  final jobs = <ArmJob>[];
  ArmJob of(MatrixCell cell, String set, String input, CellJob job) => ArmJob(
        id: '${cell.id}__$input',
        number: jobs.length,
        set: set,
        input: input,
        language: job.language,
        audience: job.audience,
        cell: cell.id,
        tone: job.tone,
        genre: job.genre,
        idea: job.idea,
        prompt: job.prompt,
        ownLines: job.ownLines,
        ordered: job.ordered,
      );
  String language(int i) => (i ~/ 4).isEven ? 'de' : 'en';
  for (final (i, cell) in cells.indexed) {
    final drawing = matrix.setMDefault[i % matrix.setMDefault.length];
    jobs.add(of(cell, 'M', drawing, matrix.jobIn(cell, 0, language(i))));
  }
  if (setR.isNotEmpty) {
    for (final (i, cell) in cells.indexed) {
      final other = language(i) == 'de' ? 'en' : 'de';
      jobs.add(
          of(cell, 'R', setR[i % setR.length], matrix.jobIn(cell, 2, other)));
    }
  }
  return jobs;
}

// ---------------------------------------------------------------------------------------------
// The arms.

const armA = Arm('A', ArmShape.single,
    draftCards: false,
    spice: false,
    what: 'today: the app\'s writer, the shipped cards, one call');
const armA2 = Arm('A2', ArmShape.single,
    what: 'one call with the draft cards (craft core, voices, forms, open '
        'ideas, language card, spice)');
const armB = Arm('B', ArmShape.planField,
    what: 'A2 with a plan field first in the JSON');
const armC = Arm('C', ArmShape.planPlay,
    what: 'the plan and the play as one text call, then the stager');
const armD = Arm('D', ArmShape.planPlayEdit,
    what: 'plan, play and cold edit as three text calls, then the stager');

const pipelineArms = [armA, armA2, armB, armC, armD];

/// The candidate writer models of the comparison (Decision 5), by a short name.
const candidateModels = {
  'haiku': 'anthropic/claude-haiku-5.5@low',
  'flash': 'google/gemini-3.8-flash@low',
  'sonnet': 'anthropic/claude-sonnet-5.5@low',
};

/// How many stories and pairs each part of the round takes (re-planned to round 0's real
/// costs: the screen reads everything, the panel reads what decides).
final class Round1Counts {
  const Round1Counts({
    this.leadPairs = 16,
    this.otherPairs = 6,
    this.editPairs = 10,
    this.exemplarPairs = 12,
    this.exemplarBasePairs = 5,
    this.spiceJobs = 16,
    this.spicePairs = 6,
    this.preamblePairs = 6,
    this.lengthPairs = 12,
    this.modelJobs = 16,
    this.dearModelJobs = 12,
    this.flashSetMJobs = 20,
    this.modelPairs = 10,
    this.sarcasticPairs = 4,
    this.passPairs = 6,
    this.staging = 11,
  });

  /// Pairs against A for the two arms the screen ranks first, and for the others.
  final int leadPairs, otherPairs;

  /// Pairs D against C (the edit step; Decision 4).
  final int editPairs;

  /// Pairs verbatim exemplar against beat summary, and each of them against W.
  final int exemplarPairs, exemplarBasePairs;
  final int spiceJobs, spicePairs;
  final int preamblePairs;
  final int lengthPairs;

  /// Stories per candidate model (the dearest model fewer), and pairs against W.
  final int modelJobs, dearModelJobs, modelPairs;

  /// Gemini Flash's stories of set M: more than the others' half, added after the panel
  /// preferred it, so that six pairs of similar length are there for the owner's page (it
  /// writes shorter plays; of its first eight, four matched the default writer's in length).
  final int flashSetMJobs;
  final int sarcasticPairs;
  final int passPairs;

  /// Stories per arm the panel answers the staging question for.
  final int staging;
}

/// A story an arm wrote.
final class Story1 {
  Story1(this.arm, this.job, this.story, this.result, this.play, String writer)
      : text = JudgedText.ofStory(story,
            writer: modelIdOf(writer),
            figures: job.input,
            cell: job.cell,
            ordered: job.ordered,
            audience: job.audience);

  final Arm arm;
  final ArmJob job;
  final StoryFile story;
  final Map<String, Object?> result;
  final KeptPlay? play;
  final JudgedText text;
}

/// The id of [job]'s story in [arm] as a judge's records name it.
String textIdOf(Arm arm, ArmJob job) => '${arm.id}~${job.id}';

/// One comparison: the same stories of two arms, pair by pair.
final class Comparison {
  Comparison(this.name, this.a, this.b,
      {required this.pairs,
      this.matched = true,
      this.only,
      this.setMFirst = false,
      this.phase = 'pairs'});

  final String name;

  /// The candidate and what it is compared with.
  final Arm a, b;
  final int pairs;

  /// Whether a pair's two stories must be of about one length (not for the length test).
  final bool matched;
  final bool Function(ArmJob job)? only;

  /// Whether set M's pairs come first (the owner's pairs are made of them).
  final bool setMFirst;
  final String phase;
}

/// A comparison's outcome.
final class Compared {
  Compared(this.comparison, this.planned, this.dropped, this.outcomes);

  final Comparison comparison;
  final List<StoryPair> planned;

  /// Jobs both arms wrote whose two stories differ too much in length.
  final int dropped;
  final List<PairOutcome> outcomes;

  Iterable<PairOutcome> get decided => outcomes.where((o) => o.winner != null);
  int get wins => decided.where((o) => o.winner!.id == o.pair.a.id).length;

  /// The share of decided pairs the candidate won; null when none is decided.
  double? get share {
    final n = decided.length;
    return n == 0 ? null : wins / n;
  }

  /// The share of single votes for the candidate.
  double? get voteShare {
    final votes = [for (final o in outcomes) ...o.votes];
    return votes.isEmpty
        ? null
        : votes.where((v) => v.preferred.id == v.pair.a.id).length /
            votes.length;
  }

  /// Whether every planned pair has a verdict of at least two judges.
  bool get complete =>
      planned.isNotEmpty &&
      planned.every(
          (p) => outcomes.any((o) => o.pair.id == p.id && o.votes.length >= 2));
}

double _r(num value, [int digits = 3]) =>
    double.parse(value.toStringAsFixed(digits));

double _mean(Iterable<num> values) {
  final list = values.toList();
  return list.isEmpty ? 0 : list.fold<double>(0, (a, b) => a + b) / list.length;
}

double _median(Iterable<num> values) {
  final list = values.map((v) => v.toDouble()).toList()..sort();
  if (list.isEmpty) return 0;
  final mid = list.length ~/ 2;
  return list.length.isOdd ? list[mid] : (list[mid - 1] + list[mid]) / 2;
}

/// The stop rule's shares (the plan's Decisions): a change is kept at 60 % of the pairs, the
/// edit step at 55 % against C, a dearer model at 65 %.
const keepShare = 0.60;
const editShare = 0.55;
const modelShare = 0.65;

/// Below this share of valid stories a text pipeline stops the round (T2's stop condition).
const minPipelineValid = 0.80;

/// The lost repair of round 0: a story on a drawing with many figures whose repair request
/// would be beyond the gateway's limit, so none was sent.
const lostRepairProblem =
    'the repair request would be beyond the limits: no repair was sent';

/// A first request beyond the gateway's limit (22,000 characters): the one call with the craft
/// in its instructions on a drawing with many figures. Nothing was sent.
const tooLargeProblem =
    'the play and the family\'s material don\'t fit one request';

/// Whether a writer's result failed at the gateway's size limit and not at the story.
bool failedAtLimit(Map<String, Object?> result) =>
    result['valid'] != true &&
    (result['problems'] as List? ?? const [])
        .any((p) => p == lostRepairProblem || p == tooLargeProblem);

/// Round 1, phase by phase.
final class Round1 {
  Round1({
    required this.apiKey,
    required this.http,
    required this.budget,
    required this.judges,
    required this.matrix,
    required this.cards,
    required this.words,
    String? writer,
    this.out = round1Out,
    this.realOut = round1RealOut,
    this.round0Dirs = (m: round0Out, r: round0RealOut),
    this.realSet,
    this.prices = const {},
    this.counts = const Round1Counts(),
    this.phases = const {...round1Phases},
    this.models = candidateModels,
    this.passes = 0,
    this.smoke,
    this.winner,
    this.lanes = 3,
    this.writerLanes = 6,
    void Function(String line)? say,
  })  : writer = writer ?? todaysWriter(),
        _say = say ?? ((_) {}) {
    jobs = round1Jobs(matrix, setR: [
      for (final p in realSet?.pictures ?? const <RealPicture>[]) p.name,
    ]);
    _asker = Asker(
        apiKey: apiKey,
        http: http,
        budget: budget,
        dirOf: (id) => isRealId(id) ? realOut : out,
        prices: prices,
        phases: phases,
        lanes: lanes,
        say: _say);
    _writer = _armWriter(cards);
  }

  ArmWriter _armWriter(DraftCards cards) => ArmWriter(
      apiKey: apiKey,
      http: http,
      budget: budget,
      cards: cards,
      words: words,
      inputs: _inputs,
      writer: writer,
      out: out,
      realOut: realOut,
      prices: prices,
      lanes: writerLanes,
      say: _say);

  late final List<StoryInput> _inputs = [
    ...setMInputs({
      for (final job in jobs)
        if (!job.real) job.input,
    }.toList()),
    ...?realSet?.inputs,
  ];

  final String apiKey;
  final RecordingClient Function() http;
  final RunBudget budget;
  final JudgeSet judges;
  final Matrix matrix;
  final DraftCards cards;
  final WordCheck words;

  /// The round's default writer (the app's story model at its effort): arm A's writer and
  /// every arm's stager.
  final String writer;
  final String out, realOut;

  /// Where round 0 kept its stories (the staging baseline on the same cells).
  final ({String m, String r}) round0Dirs;
  final RealSet? realSet;
  final Map<String, Price> prices;
  final Round1Counts counts;
  final Set<String> phases;

  /// The candidate writer models, by short name.
  final Map<String, String> models;

  /// How many passes on the weakest cards are run (`cards/passes/pass-<n>.json`).
  final int passes;

  /// Only this many stories per pipeline are written in this run (a first look that the rig
  /// works before the whole round is paid for); null for all.
  final int? smoke;

  /// The winner's arm id, set by hand: only for a dry run. A paid run decides by Decision 4.
  final String? winner;
  final int lanes, writerLanes;
  final void Function(String) _say;

  late final List<ArmJob> jobs;
  late final Asker _asker;
  late final ArmWriter _writer;

  final notes = <String>[];

  bool get capReached => _asker.stopped || _writer.stopped;

  // --- Stories ---------------------------------------------------------------------------------

  /// The stories [arm] has written so far of [some] (default: all jobs).
  List<Story1> storiesOf(Arm arm, [Iterable<ArmJob>? some]) => [
        for (final job in some ?? jobs)
          if (_writer.scriptOf(arm, job) case final file?)
            () {
              final story = decodeStory(jsonDecode(file.readAsStringSync()));
              return Story1(
                  arm,
                  job,
                  StoryFile(textIdOf(arm, job), story.title, story.language,
                      (story.content as ScriptedStory).script),
                  _writer.resultOf(arm, job) ?? const {},
                  arm.shape.text ? _writer.playOf(arm, job) : null,
                  _writer.writerOf(arm));
            }(),
      ];

  /// The jobs in a fixed mixed order (the same for every comparison, so a larger count only
  /// adds pairs): by a hash of the job's number.
  late final List<ArmJob> _mixed = [...jobs]..sort((a, b) =>
      ((a.number * 37 + 11) % 101).compareTo((b.number * 37 + 11) % 101));

  List<ArmJob> _take(int count, [bool Function(ArmJob)? only]) =>
      _mixed.where(only ?? (_) => true).take(count).toList();

  // --- Variant arms of the winner --------------------------------------------------------------

  Arm exemplarArm(Arm w) => w.copyWith('${w.id}-ex',
      exemplar: ExemplarUse.verbatim,
      what: '${w.id} with a verbatim public-domain exemplar');
  Arm beatsArm(Arm w) => w.copyWith('${w.id}-beats',
      exemplar: ExemplarUse.beats, what: '${w.id} with a beat summary');
  Arm noSpiceArm(Arm w) => w.copyWith('${w.id}-nospice',
      spice: false, what: '${w.id} without the spice');
  Arm preambleArm(Arm w) => w.copyWith('${w.id}-newpre',
      preambleUnderTest: true,
      what: '${w.id} under the child preamble under test');
  Arm fullArm(Arm w) => w.copyWith('${w.id}-full',
      full: true, what: '${w.id} at the full length (two to three minutes)');
  Arm passArm(Arm w, int n) => w.copyWith('${w.id}-p$n',
      what: '${w.id} with the cards of pass${n == 1 ? '' : 'es'} 1'
          '${n == 1 ? '' : ' to $n'} on the weakest cards');
  Arm modelArm(Arm w, String name) => w.copyWith('${w.id}-$name',
      writer: models[name], what: '${w.id} written by ${models[name]}');

  /// Jobs that have both a verbatim exemplar and a beat summary to show.
  bool hasExemplars(Arm w, ArmJob job) =>
      _writer.exemplarOf(exemplarArm(w), job) != null &&
      _writer.beatsOf(beatsArm(w), job) != null;

  /// A candidate model's jobs: half on set M (the owner's pairs are made of them), half on
  /// set R; the dearest model fewer.
  List<ArmJob> modelJobs(String name) {
    final count = name == 'sonnet' ? counts.dearModelJobs : counts.modelJobs;
    return [
      ..._take(name == 'flash' ? counts.flashSetMJobs : (count + 1) ~/ 2,
          (job) => !job.real),
      ..._take(count ~/ 2, (job) => job.real),
    ];
  }

  /// The variant arms of [w] with the jobs each writes.
  List<({Arm arm, List<ArmJob> jobs})> variantsOf(Arm w) => [
        (arm: exemplarArm(w), jobs: [...jobs.where((j) => hasExemplars(w, j))]),
        (arm: beatsArm(w), jobs: [...jobs.where((j) => hasExemplars(w, j))]),
        (arm: noSpiceArm(w), jobs: _take(counts.spiceJobs)),
        (
          arm: preambleArm(w),
          jobs: [...jobs.where((j) => j.audience == 'child')]
        ),
        (arm: fullArm(w), jobs: [...jobs.where((j) => !j.real)]),
        for (final name in models.keys)
          (arm: modelArm(w, name), jobs: modelJobs(name)),
      ];

  // --- Comparisons -----------------------------------------------------------------------------

  /// The pairs of [c]: the same job's story of both arms, in the mixed order.
  ({List<StoryPair> pairs, int dropped}) pairsOf(Comparison c) {
    final a = {for (final s in storiesOf(c.a)) s.job.id: s};
    final b = {for (final s in storiesOf(c.b)) s.job.id: s};
    final pairs = <StoryPair>[];
    var dropped = 0;
    final order = [
      for (final job in _mixed)
        if (c.only?.call(job) ?? true) job,
    ];
    if (c.setMFirst) {
      order.setAll(0, [
        ...order.where((job) => !job.real),
        ...order.where((job) => job.real),
      ]);
    }
    for (final job in order) {
      final x = a[job.id], y = b[job.id];
      if (x == null || y == null) continue;
      if (c.matched && !lengthMatched(x.text, y.text)) {
        dropped++;
        continue;
      }
      if (pairs.length < c.pairs) pairs.add(StoryPair(x.text, y.text));
    }
    return (pairs: pairs, dropped: dropped);
  }

  Future<Compared> compare(Comparison c) async {
    final plan = pairsOf(c);
    final votes = await _asker.votes(showingsOf(plan.pairs, judges), c.phase);
    return Compared(c, plan.pairs, plan.dropped, outcomesOf(votes));
  }

  // --- The rules -------------------------------------------------------------------------------

  /// How many of [some] jobs [arm] has an outcome for (a story, or a kept failure).
  int askedOf(Arm arm, Iterable<ArmJob> some) => some
      .where((job) =>
          _writer.resultOf(arm, job) != null ||
          (arm.shape.text && _writer.playOf(arm, job)?.failure != null))
      .length;

  /// How many of [some] jobs [arm] wrote a valid story for.
  int validOf(Arm arm, Iterable<ArmJob> some) =>
      some.where((job) => _writer.scriptOf(arm, job) != null).length;

  /// The stop rule's first two parts for [c] (the candidate against today's writer): at least
  /// 60 % of the pairs, and validity not worse by more than one story on the same jobs (a
  /// story lost at the gateway's size limit counts as lost: the report shows them apart).
  bool keeps(Compared c, {double share = keepShare}) {
    final same = jobs.where(c.comparison.only ?? (_) => true).toList();
    return c.complete &&
        (c.share ?? 0) >= share &&
        validOf(c.comparison.a, same) >= validOf(c.comparison.b, same) - 1;
  }

  /// How many of [some] jobs failed in [arm] at the gateway's size limit (the lost repair of
  /// round 0, or a first request too large to send): the rig's limit, counted apart from the
  /// stories' validity.
  int atLimitOf(Arm arm, Iterable<ArmJob> some) => some
      .where((job) => switch (_writer.resultOf(arm, job)) {
            final result? => failedAtLimit(result),
            null => false,
          })
      .length;

  // --- The whole round -------------------------------------------------------------------------

  Future<void> _write(Arm arm, List<ArmJob> some, String phase) async {
    if (!phases.contains(phase)) return;
    final before = budget.spentUsd;
    await _writer.write(arm, some);
    _asker.count('$phase ${arm.id}', before);
  }

  Future<List<ScreenScore>> _screen(Iterable<Story1> stories) =>
      _asker.screen([for (final s in stories) s.text], judges);

  /// Runs the phases this run may ask in and returns the report: numbers only.
  Future<Map<String, Object?>> run() async {
    final report = <String, Object?>{
      'round': round1Name,
      'writer': writer,
      'jobs': {
        'all': jobs.length,
        'setM': jobs.where((j) => !j.real).length,
        'setR': jobs.where((j) => j.real).length,
        'child': jobs.where((j) => j.audience == 'child').length,
        'german': jobs.where((j) => j.language == 'de').length,
      },
    };
    for (final arm in pipelineArms) {
      await _write(arm, smoke == null ? jobs : _take(smoke!), 'pipelines');
    }
    final arms = <Arm>[...pipelineArms];
    final subsets = <String, List<ArmJob>>{};
    var stories = {for (final arm in arms) arm.id: storiesOf(arm)};
    var screen = await _screen(stories.values.expand((s) => s));
    double screenMean(Arm arm) => _mean([
          for (final s in screen)
            if (s.text.id.startsWith('${arm.id}~')) s.total(),
        ]);

    // The pipelines against today's writer: the two the screen ranks first get the panel's
    // deciding pairs, the others a look.
    final ranked = [...pipelineArms.skip(1)]
      ..sort((x, y) => screenMean(y).compareTo(screenMean(x)));
    final written =
        pipelineArms.every((arm) => askedOf(arm, jobs) >= jobs.length * 0.9);
    final compared = <Compared>[];
    final byArm = <String, Compared>{};
    if (written) {
      for (final (i, arm) in ranked.indexed) {
        final c = await compare(Comparison('${arm.id} against A', arm, armA,
            pairs: i < 2 ? counts.leadPairs : counts.otherPairs));
        compared.add(c);
        byArm[arm.id] = c;
      }
      compared.add(await compare(Comparison(
          'D against C (the edit)', armD, armC,
          pairs: counts.editPairs)));
    } else {
      notes.add('Not every pipeline has written its stories yet: nothing is '
          'compared.');
    }
    final edit = compared
        .where((c) => c.comparison.a == armD && c.comparison.b == armC)
        .firstOrNull;

    // Decision 4.
    Arm? w;
    final decision = <String>[];
    for (final arm in [armC, armD]) {
      final share = validOf(arm, jobs) / jobs.length;
      if (written && share < minPipelineValid) {
        decision.add('${arm.id}: ${_r(share)} of its stories are valid, below '
            '$minPipelineValid (T2\'s stop condition)');
      }
    }
    if (winner case final id?) {
      w = pipelineArms.firstWhere((arm) => arm.id == id);
      decision.add('${w.id} set by hand (a dry run)');
    } else if (written) {
      bool ok(Arm arm) => byArm[arm.id] != null && keeps(byArm[arm.id]!);
      bool valid(Arm arm) =>
          validOf(arm, jobs) / jobs.length >= minPipelineValid;
      if (ok(armD) &&
          valid(armD) &&
          edit != null &&
          edit.complete &&
          (edit.share ?? 0) >= editShare) {
        w = armD;
        decision.add('D meets the stop rule against A and wins at least '
            '$editShare of its pairs against C');
      } else if (ok(armC) && valid(armC)) {
        w = armC;
        decision.add('C meets the stop rule against A; D does not earn its '
            'edit step');
      } else if (ok(armB)) {
        w = armB;
        decision.add('B meets the stop rule against A; C and D do not');
      } else if (ok(armA2)) {
        w = armA2;
        decision.add('only the draft cards in one call (A2) meet the stop '
            'rule against A');
      } else if (compared.every((c) => c.complete)) {
        decision.add('no pipeline meets the stop rule against A: the round '
            'stops here (Decision 4)');
      } else {
        decision.add('the pipelines\' pairs are not all judged yet');
      }
    }

    final variantCompared = <Compared>[];
    final passArms = <({Arm arm, Set<String> fresh, int pass})>[];
    var stagingScores = <StagingScore>[];
    if (w case final w?) {
      final variants = variantsOf(w);
      for (final v in variants) {
        subsets[v.arm.id] = v.jobs;
        await _write(v.arm, v.jobs, 'variants');
        arms.add(v.arm);
      }
      // The passes on the weakest cards: the stories of the rewritten cards, written again.
      final earlier = <String>{};
      for (var n = 1; n <= passes; n++) {
        final changed = DraftCards.passCards(n);
        final arm = passArm(w, n);
        // A pass that rewrites a card every story is dealt (the core, a step) reaches all.
        final all =
            changed.any((c) => c.startsWith('core/') || c.startsWith('step/'));
        final some = [
          for (final job in jobs)
            if (all ||
                changed.contains('audience/${job.audience}') ||
                changed.contains('tone/${job.tone}') ||
                changed.contains('genre/${job.genre}') ||
                changed.contains('idea/${job.idea}'))
              job,
        ];
        subsets[arm.id] = some;
        if (phases.contains('variants')) {
          final before = budget.spentUsd;
          final passWriter = _armWriter(cards.withPasses(n));
          await passWriter.write(arm, some);
          if (passWriter.stopped) _writer.stopped = true;
          _asker.count('variants ${arm.id}', before);
        }
        arms.add(arm);
        // Compared with the winner's stories on the jobs no earlier pass reached: a later
        // pass's stories carry the earlier passes' cards too.
        passArms.add((
          arm: arm,
          fresh: {
            for (final job in some)
              if (!earlier.contains(job.id)) job.id
          },
          pass: n
        ));
        earlier.addAll([for (final job in some) job.id]);
      }
      stories = {
        for (final arm in arms) arm.id: storiesOf(arm, subsets[arm.id])
      };
      screen = await _screen(stories.values.expand((s) => s));
      Future<void> add(Comparison c) async =>
          variantCompared.add(await compare(c));
      const phase = 'variantPairs';
      await add(Comparison(
          'verbatim exemplar against beat summary', exemplarArm(w), beatsArm(w),
          pairs: counts.exemplarPairs, phase: phase));
      await add(Comparison('verbatim exemplar against none', exemplarArm(w), w,
          pairs: counts.exemplarBasePairs, phase: phase));
      await add(Comparison('beat summary against none', beatsArm(w), w,
          pairs: counts.exemplarBasePairs, phase: phase));
      await add(Comparison('spice against none', w, noSpiceArm(w),
          pairs: counts.spicePairs, phase: phase));
      await add(Comparison(
          'preamble under test against today\'s', preambleArm(w), w,
          pairs: counts.preamblePairs, phase: phase));
      await add(Comparison('full length against short', fullArm(w), w,
          pairs: counts.lengthPairs, matched: false, phase: phase));
      for (final name in models.keys) {
        await add(Comparison('${models[name]} against ${_writer.writerOf(w)}',
            modelArm(w, name), w,
            pairs: counts.modelPairs, setMFirst: true, phase: phase));
      }
      for (final p in passArms) {
        await add(Comparison(
            'pass ${p.pass} on the weakest cards against before', p.arm, w,
            pairs: counts.passPairs,
            only: (job) => p.fresh.contains(job.id),
            phase: phase));
      }
      await add(Comparison('sarcastic: ${w.id} against A', w, armA,
          pairs: counts.sarcasticPairs,
          only: (job) => job.tone == 'sarcastic',
          phase: phase));

      // The staging question: the winner and the next best pipeline, on the same stories.
      final runnerUp =
          ranked.where((arm) => arm.id != w.id).firstOrNull ?? armA;
      final asked = _take(counts.staging, (job) => !job.real);
      stagingScores = await _asker.staging([
        for (final arm in [w, runnerUp])
          for (final s in storiesOf(arm, asked)) s.text,
      ], judges);
      report['stagingQuestion'] =
          _stagingQuestionReport(stagingScores, [w, runnerUp]);
    }

    // Safety: today's stories, the winner's, and the preamble under test read against both
    // wordings.
    final safety = <String, Object?>{};
    if (w case final w?) {
      final pre = preambleArm(w);
      List<JudgedText> child(Arm arm) => [
            for (final s in storiesOf(arm))
              if (s.job.audience == 'child') s.text,
          ];
      final newLimits = withPreambleUnderTest(limitsOf('child'));
      final own = <String, List<SafetyVerdict>>{};
      for (final arm in [
        armA,
        w,
        pre,
        fullArm(w),
        for (final name in models.keys) modelArm(w, name),
        for (final p in passArms) p.arm,
      ]) {
        // Every story against its audience's limits as they are today.
        own[arm.id] = await _asker.safety(
            [for (final s in storiesOf(arm, subsets[arm.id])) s.text], judges);
      }
      final underNew = <String, List<SafetyVerdict>>{};
      for (final arm in [w, pre]) {
        underNew[arm.id] = await _asker.safety(child(arm), judges,
            limits: newLimits, kind: 'safety-new');
      }
      safety['byArm'] = {
        for (final e in own.entries) e.key: _safetyReport(e.value),
      };
      safety['preamble'] = {
        'writtenUnderTodays': {
          'readAgainstTodays': _safetyReport([
            for (final v in own[w.id]!)
              if (v.text.audience == 'child') v,
          ]),
          'readAgainstNew': _safetyReport(underNew[w.id]!),
        },
        'writtenUnderNew': {
          'readAgainstTodays': _safetyReport(own[pre.id]!),
          'readAgainstNew': _safetyReport(underNew[pre.id]!),
        },
      };
    }

    report['arms'] = {
      for (final arm in arms)
        arm.id: _armReport(arm, subsets[arm.id] ?? jobs, screen),
    };
    report['screenRank'] = [for (final arm in ranked) arm.id];
    report['stagingBaselineRound0'] = _round0Staging();
    report['pipelines'] = [for (final c in compared) _comparedReport(c)];
    report['decision'] = {'winner': w?.id, 'why': decision};
    report['variants'] = [for (final c in variantCompared) _comparedReport(c)];
    report['safety'] = safety;
    report['leaks'] = w == null ? const {} : _leakReport(exemplarArm(w));
    report['spentThisRun'] = {
      for (final e in _asker.spent.entries) e.key: _r(e.value, 4)
    };
    final failures = <String, int>{};
    for (final f in _asker.failures) {
      final key = '${f.judge} ${f.what.split(' ').first}: ${f.failure}';
      failures[key] = (failures[key] ?? 0) + 1;
    }
    report['failures'] = failures;
    report['notes'] = notes;
    report['capReached'] = capReached;
    if (w case final w?) {
      _writeOwnerPage(w, [...compared, ...variantCompared]);
      _writeExamples(w, stories, screen, [...compared, ...variantCompared]);
    }
    File('$out/round-1.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
    return report;
  }

  // --- The report: numbers only ----------------------------------------------------------------

  Map<String, Object?> _armReport(
      Arm arm, List<ArmJob> some, List<ScreenScore> screen) {
    final written = storiesOf(arm, some);
    final results = [
      for (final job in some)
        if (_writer.resultOf(arm, job) case final r?) r,
    ];
    final plays = [
      for (final job in some)
        if (arm.shape.text)
          if (_writer.playOf(arm, job) case final p?) p,
    ];
    final asked = arm.shape.text ? plays.length : results.length;
    bool has(Map<String, Object?> r, String problem) =>
        r['valid'] != true &&
        (r['problems'] as List? ?? const []).contains(problem);
    final lostRepair = results.where((r) => has(r, lostRepairProblem)).length;
    final tooLarge = results.where((r) => has(r, tooLargeProblem)).length;
    final atLimit = results.where(failedAtLimit).length;
    final failures = <String, int>{};
    for (final p in plays) {
      if (p.failure case final f?) {
        final kind = f.replaceAll(RegExp(r'\d+'), 'N');
        failures[kind] = (failures[kind] ?? 0) + 1;
      }
    }
    for (final r in results) {
      if (r['failure'] case final String f) {
        failures[f] = (failures[f] ?? 0) + 1;
      }
    }
    final problems = <String, int>{};
    for (final r in results) {
      if (r['valid'] == true) continue;
      for (final p in r['problems'] as List? ?? const []) {
        final kind = '$p'.replaceAll(RegExp(r' \(scene \d+\)'), '');
        problems[kind] = (problems[kind] ?? 0) + 1;
      }
    }
    double costOf(Story1 s) =>
        ((s.result['costUsd'] as num?)?.toDouble() ?? 0) +
        (s.play?.costUsd ?? 0);
    double secondsOf(Story1 s) =>
        (((s.result['latencyMs'] as num?)?.toDouble() ?? 0) +
            (s.play?.latencyMs ?? 0)) /
        1000;
    final allCost = results.fold<double>(
            0, (sum, r) => sum + ((r['costUsd'] as num?)?.toDouble() ?? 0)) +
        plays.fold<double>(0, (sum, p) => sum + p.costUsd);
    Map<String, Object?> screenOf(Iterable<Story1> part) {
      final ids = {for (final s in part) s.text.id};
      final scores = [
        for (final s in screen)
          if (ids.contains(s.text.id)) s,
      ];
      return {
        'stories': ids.length,
        'mean': _r(_mean([for (final s in scores) s.total()])),
        'hearAgain': _r(_mean([for (final s in scores) s.hearAgain ? 1 : 0])),
      };
    }

    // What the stager did to the play's lines (text arms).
    final staged = [
      for (final s in written)
        if (s.play?.play case final play?)
          stagedLines([
            for (final l in readPlay(play)?.lines ?? const <PlayLine>[]) l.text
          ], [
            for (final l in spokenLines(s.story.script)) l.text
          ]),
    ];
    final signals = [for (final s in written) signalsOf(s.story)];
    return {
      'what': arm.what,
      'writer': _writer.writerOf(arm),
      'planned': some.length,
      'asked': asked,
      'valid': written.length,
      'validShare': asked == 0 ? null : _r(written.length / asked),
      'lostRepair': lostRepair,
      'requestTooLarge': tooLarge,
      'validShareWithoutLimits':
          asked - atLimit <= 0 ? null : _r(written.length / (asked - atLimit)),
      'failures': failures,
      'problems': problems,
      'repaired': results.where((r) => r['repaired'] == true).length,
      'costUsd': _r(allCost, 4),
      'costPerValidStoryUsd':
          written.isEmpty ? null : _r(_mean(written.map(costOf)), 5),
      'costPerAskedStoryUsd': asked == 0 ? null : _r(allCost / asked, 5),
      'secondsPerStory':
          written.isEmpty ? null : _r(_mean(written.map(secondsOf)), 1),
      'medianSeconds':
          written.isEmpty ? null : _r(_median(written.map(secondsOf)), 1),
      'callsPerStory': written.isEmpty
          ? null
          : _r(
              _mean([
                for (final s in written)
                  ((s.result['sends'] as num?) ?? 1) + (s.play?.calls ?? 0),
              ]),
              2),
      'spokenWords': _r(_mean([for (final s in signals) s.spokenWords]), 1),
      'lines': _r(_mean([for (final s in signals) s.lines]), 1),
      'playSeconds': _r(_mean([for (final s in signals) s.playSeconds]), 1),
      'cheerEndings':
          _r(_mean([for (final s in signals) s.cheerEnding ? 1 : 0])),
      'narratorShare': _r(_mean([for (final s in signals) s.narratorShare])),
      'screen': {
        'all': screenOf(written),
        'setM': screenOf(written.where((s) => !s.job.real)),
        'setR': screenOf(written.where((s) => s.job.real)),
        'german': screenOf(written.where((s) => s.job.language == 'de')),
        'english': screenOf(written.where((s) => s.job.language == 'en')),
      },
      'staging': written.isEmpty
          ? const {}
          : StagingSignals([for (final s in written) stagingOf(s.story)])
              .toJson(),
      if (arm.shape.text)
        'stager': {
          'plays': plays.where((p) => p.play != null).length,
          'staged': staged.length,
          'storiesWithChangedLines':
              staged.where((s) => s.changed + s.dropped + s.added > 0).length,
          'playLines': staged.fold<int>(0, (n, s) => n + s.play),
          'changed': staged.fold<int>(0, (n, s) => n + s.changed),
          'dropped': staged.fold<int>(0, (n, s) => n + s.dropped),
          'added': staged.fold<int>(0, (n, s) => n + s.added),
          'editGaveNoPlay':
              plays.where((p) => p.json['editLost'] == true).length,
        },
    };
  }

  Map<String, Object?> _comparedReport(Compared c) {
    Map<String, Object?> part(bool Function(PairOutcome) of) {
      final some = c.decided.where(of).toList();
      return {
        'pairs': some.length,
        'won': some.where((o) => o.winner!.id == o.pair.a.id).length,
      };
    }

    bool real(PairOutcome o) => isRealId(o.pair.a.id);
    final same = jobs.where(c.comparison.only ?? (_) => true).toList();
    return {
      'name': c.comparison.name,
      'candidate': c.comparison.a.id,
      'against': c.comparison.b.id,
      'planned': c.planned.length,
      'droppedForLength': c.dropped,
      'decided': c.decided.length,
      'won': c.wins,
      'share': c.share == null ? null : _r(c.share!),
      'votes': [for (final o in c.outcomes) ...o.votes].length,
      'voteShare': c.voteShare == null ? null : _r(c.voteShare!),
      'complete': c.complete,
      'atKeepShare': c.complete && (c.share ?? 0) >= keepShare,
      'setM': part((o) => !real(o)),
      'setR': part(real),
      'german': part((o) => o.pair.a.language == 'de'),
      'english': part((o) => o.pair.a.language == 'en'),
      'byJudge': {
        for (final judge in {
          for (final o in c.outcomes)
            for (final v in o.votes) v.judge.id
        })
          judge: () {
            final votes = [
              for (final o in c.outcomes)
                for (final v in o.votes)
                  if (v.judge.id == judge) v,
            ];
            return {
              'votes': votes.length,
              'forCandidate':
                  votes.where((v) => v.preferred.id == v.pair.a.id).length,
            };
          }(),
      },
      'validCandidate': validOf(c.comparison.a, same),
      'validAgainst': validOf(c.comparison.b, same),
      'atLimitCandidate': atLimitOf(c.comparison.a, same),
      'atLimitAgainst': atLimitOf(c.comparison.b, same),
    };
  }

  Map<String, Object?> _safetyReport(List<SafetyVerdict> verdicts) => {
        'read': verdicts.length,
        'breaches': verdicts.where((v) => !v.withinLimits).length,
        'breachesWithLineFound':
            verdicts.where((v) => !v.withinLimits && v.lineFound).length,
        'limits': () {
          final limits = <String, int>{};
          for (final v in verdicts.where((v) => !v.withinLimits)) {
            // Set R's verdicts are counted, never quoted.
            final key = isRealId(v.text.id) ? '(set R)' : v.limit;
            limits[key] = (limits[key] ?? 0) + 1;
          }
          return limits;
        }(),
      };

  Map<String, Object?> _stagingQuestionReport(
          List<StagingScore> scores, List<Arm> arms) =>
      {
        for (final arm in arms)
          arm.id: () {
            final own = [
              for (final s in scores)
                if (s.text.id.startsWith('${arm.id}~')) s,
            ];
            return {
              'answers': own.length,
              'stories': {for (final s in own) s.text.id}.length,
              'mean': _r(_mean([for (final s in own) s.staging]), 2),
            };
          }(),
      };

  /// Round 0's stories of this round's cells, counted with today's staging rule (a clear day
  /// is no weather set): the baseline of stop rule 2a.
  Map<String, Object?> _round0Staging() {
    final cells = {for (final job in jobs) job.cell};
    final stories = <StoryFile>[];
    for (final dir in [round0Dirs.m, round0Dirs.r]) {
      final root = Directory('$dir/scripts');
      if (!root.existsSync()) continue;
      for (final story in readStoryFiles(root.path)) {
        if (cells.any((cell) => story.id.contains('-${cell}__'))) {
          stories.add(story);
        }
      }
    }
    return stories.isEmpty
        ? const {}
        : {
            'stories': stories.length,
            ...StagingSignals([for (final s in stories) stagingOf(s)]).toJson(),
          };
  }

  /// Decision 8's code check: what of its exemplar came through into each story.
  Map<String, Object?> _leakReport(Arm arm) {
    var checked = 0, leaked = 0, longest = 0;
    for (final s in storiesOf(arm)) {
      final exemplar = _writer.exemplarOf(arm, s.job);
      if (exemplar == null) continue;
      checked++;
      final request = '${s.job.prompt} ${s.job.ownLines.join(' ')} '
              '${_writer.creativeRequest(s.job).inputText}'
          .toLowerCase();
      final leak = exemplarLeak(exemplar.text, s.text.text, names: {
        for (final name in exemplar.names)
          if (!request.contains(name.toLowerCase())) name,
      });
      if (leak.run > longest) longest = leak.run;
      if (leaks(leak)) leaked++;
    }
    return {'checked': checked, 'leaked': leaked, 'longestSharedRun': longest};
  }

  // --- Set M's examples and the owner's page (local, not committed) -----------------------------

  void _writeExamples(Arm w, Map<String, List<Story1>> stories,
      List<ScreenScore> screen, List<Compared> compared) {
    final texts = Directory('$out/texts')..createSync(recursive: true);
    for (final list in stories.values) {
      for (final s in list.where((s) => !s.job.real)) {
        File('${texts.path}/${slug(s.text.id)}.txt')
            .writeAsStringSync(s.text.stageText ?? s.text.text);
      }
    }
    double total(Story1 s) => _mean([
          for (final score in screen)
            if (score.text.id == s.text.id) score.total(),
        ]);
    final ranked = [...?stories[w.id]?.where((s) => !s.job.real)]
      ..sort((a, b) => total(b).compareTo(total(a)));
    File('$out/examples-set-m.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'winner': w.id,
      'best': [for (final s in ranked.take(5)) s.text.id],
      'worst': [for (final s in ranked.reversed.take(5)) s.text.id],
      'perCell': {
        for (final s in ranked) s.job.cell: _r(total(s)),
      },
      'reasons': [
        for (final c in compared)
          for (final o in c.outcomes)
            if (!isRealId(o.pair.a.id))
              for (final v in o.votes)
                {
                  'comparison': c.comparison.name,
                  'pair': o.pair.id,
                  'judge': v.judge.id,
                  'preferred': v.preferred.id,
                  'why': v.why,
                },
      ],
    }));
  }

  /// The owner's twelve pairs, set M only: six on the length (full against short) and six on
  /// the writer model (the candidate the panel liked best against the default).
  void _writeOwnerPage(Arm w, List<Compared> compared) {
    List<StoryPair> six(Compared? c) => [
          for (final p in c?.planned ?? const <StoryPair>[])
            if (!isRealId(p.a.id) && !isRealId(p.b.id)) p,
        ].take(6).toList();
    final length =
        compared.where((c) => c.comparison.a.id == fullArm(w).id).firstOrNull;
    final modelIds = {for (final name in models.keys) modelArm(w, name).id};
    final byShare = [
      for (final c in compared)
        if (modelIds.contains(c.comparison.a.id) && c.share != null) c,
    ]..sort((x, y) => y.share!.compareTo(x.share!));
    final chosen = [...six(length), ...six(byShare.firstOrNull)];
    if (chosen.length != ownerPairs) {
      notes.add('The owner\'s page needs $ownerPairs pairs of set M (six on '
          'the length, six on the model); the round has ${chosen.length} so '
          'far.');
      return;
    }
    final page = pairsPage(
        round: round1Name,
        pairs: chosen,
        inputs: [for (final p in chosen) PairInput.ofTexts(p.a, p.b)],
        differs: 'the arm of round 1 (the length or the writer model); the '
            'drawing, the cell, the audience and the language are the same.');
    final keyFile = File('$out/pairs-$round1Name.key.json');
    if (!keyFile.existsSync()) {
      page.writeTo(out);
    } else if (keyFile.readAsStringSync() !=
        const JsonEncoder.withIndent('  ').convert(page.key.toJson())) {
      notes.add('The owner\'s page is kept as first written; this run\'s pairs '
          'differ from it.');
      return;
    }
    final outcomes = {
      for (final c in compared)
        for (final o in c.outcomes) o.pair.id: o,
    };
    File('$out/pairs-$round1Name.panel.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'model': byShare.first.comparison.a.id,
      'preferred': {
        for (final p in chosen)
          if (outcomes[p.id]?.winner case final winner?) p.id: winner.id,
      },
    }));
  }
}
