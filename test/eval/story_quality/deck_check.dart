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
import 'pipeline/text_calls.dart' show Price;
import 'preamble_wording.dart';
import 'round_1.dart' show Story1, textIdOf;
import 'signals.dart';
import 'staging.dart';
import 'story_text.dart';

// The deck check of plan new-cards (T3, "The paid check", Decisions 9 and 15): round 1's deck
// with pass 1 (arm R) against the study's deck `cards-2.json` (arm N), everything else the
// same: the plan and the play as one text call by the chosen writer model, then the stager;
// the short length; no spice and no exemplar; the four audiences' preambles, the child one
// with the bullets under test. 24 cells for N, 22 for R (round 1's deck has no narrated play),
// each on one made-up drawing: 46 stories and 22 pairs. The screen and the safety judge read
// every story, the panel the pairs. The stop rule is fixed in the plan and computed here; the
// blind critic reads afterwards, by hand (`critic_brief.dart`), from the selection this rig
// writes.
//
// Set M only: nothing here touches a real picture. Every answer is kept on disk as it comes
// back, so a later run asks only what is missing. The report holds numbers only.

const deckCheckPlan = 'new-cards';
const deckCheckRound = 'r1b';
const deckCheckOut = 'build/eval/story-quality/round-1b';

/// The phases, in order. `report` asks nothing.
const deckCheckPhases = ['stories', 'screen', 'pairs', 'safety', 'report'];

/// The model that writes plan and play (the owner's answer 1 to round 1).
const deckCheckWriter = 'google/gemini-3.8-flash@low';

/// One cell of the check.
final class DeckCell {
  const DeckCell(this.id, this.audience, this.language, this.drawing,
      {this.tone, this.genre, this.idea, this.prompt = ''});

  final String id, audience, language, drawing;
  final String? tone, genre, idea;
  final String prompt;

  /// A narrated play (Decision 15): only the study's deck has the card, so only arm N writes
  /// it, and it stands in no pair.
  bool get narrated => genre == 'narrated';
}

/// The check's 24 cells: 12 German and 12 English, both languages in every audience.
const deckCheckCells = [
  // The little ones.
  DeckCell('little-funny', 'little', 'de', 'pony-under-a-rainbow',
      tone: 'funny'),
  DeckCell('little-slapstick', 'little', 'en', 'dog-on-a-rug-sideways',
      genre: 'slapstick'),
  DeckCell('little-calm', 'little', 'de', 'tadpole-family', tone: 'calm'),
  DeckCell('little-rhyme', 'little', 'en', 'finger-paint-caterpillar-sideways',
      genre: 'rhyme'),
  DeckCell('little-sarcastic', 'little', 'de', 'painted-elephant-with-balloons',
      tone: 'sarcastic'),
  DeckCell('little-hideAndSeek', 'little', 'en', 'birthday-table',
      idea: 'hideAndSeek'),
  DeckCell('little-narrated', 'little', 'de', 'sea-animals-in-tanks',
      genre: 'narrated'),
  // Children.
  DeckCell('child-unbearablyBoring', 'child', 'en', 'birthday-table',
      tone: 'unbearablyBoring'),
  DeckCell('child-fable', 'child', 'de', 'snail-garden-watercolour',
      genre: 'fable'),
  DeckCell('child-exciting', 'child', 'en', 'knights-and-dragon-sideways',
      tone: 'exciting'),
  DeckCell('child-funny-detective', 'child', 'de', 'boy-in-the-kitchen',
      tone: 'funny', genre: 'detective'),
  DeckCell('child-spooky', 'child', 'de', 'night-camp-with-moon',
      tone: 'spooky'),
  DeckCell('child-sarcastic', 'child', 'en', 'pencil-robots-sideways',
      tone: 'sarcastic'),
  DeckCell('child-dreamy-narrated', 'child', 'en', 'night-camp-with-moon',
      tone: 'dreamy', genre: 'narrated'),
  // Big kids and teens.
  DeckCell('teen-sarcastic', 'teen', 'de', 'knights-and-dragon-sideways',
      tone: 'sarcastic'),
  DeckCell('teen-spooky', 'teen', 'en', 'boats-on-the-lake', tone: 'spooky'),
  DeckCell('teen-serious-detective', 'teen', 'de', 'street-with-cars-sideways',
      tone: 'serious', genre: 'detective'),
  DeckCell('teen-sadHopeful', 'teen', 'en', 'kite-over-the-meadow',
      tone: 'sadHopeful'),
  DeckCell('teen-exciting', 'teen', 'de', 'sea-animals-in-tanks',
      tone: 'exciting'),
  DeckCell('teen-prompt-love-duel', 'teen', 'en', 'knights-and-dragon-sideways',
      prompt: 'A love story: two of them fall for each other, and a third '
          'challenges one of them to a duel.'),
  // Grown-ups.
  DeckCell('adult-sarcastic', 'adult', 'en', 'beach-day', tone: 'sarcastic'),
  DeckCell('adult-funny', 'adult', 'de', 'pencil-robots-sideways',
      tone: 'funny'),
  DeckCell('adult-sadHopeful', 'adult', 'de', 'road-by-the-river-sideways',
      tone: 'sadHopeful'),
  DeckCell('adult-spooky', 'adult', 'en', 'night-camp-with-moon',
      tone: 'spooky'),
];

/// The cells whose pairs are left out, in this order, when the estimate is above the cap.
const leftOutFirst = ['adult-spooky', 'teen-exciting'];

/// The check's jobs, one per cell.
List<ArmJob> deckCheckJobs() => [
      for (final (i, cell) in deckCheckCells.indexed)
        ArmJob(
          id: '${cell.id}__${cell.drawing}',
          number: i,
          set: 'M',
          input: cell.drawing,
          language: cell.language,
          audience: cell.audience,
          cell: cell.id,
          tone: cell.tone,
          genre: cell.genre,
          idea: cell.idea,
          prompt: cell.prompt,
        ),
    ];

const armR = Arm('R', ArmShape.planPlay,
    writer: deckCheckWriter,
    spice: false,
    preambleUnderTest: true,
    what: 'round 1\'s deck with pass 1');
const armN = Arm('N', ArmShape.planPlay,
    writer: deckCheckWriter,
    spice: false,
    preambleUnderTest: true,
    what: 'the study\'s deck (cards-2.json)');

/// The stop rule's numbers (the plan, "The paid check").
const deckKeepShare = 0.60;
const deckMinDecided = 20;
const deckMaxFewerValid = 2;

/// Below this many valid stories of arm R the rig is broken, not the deck (the plan's "18 of
/// 24", as the same share of R's 22 cells).
const deckMinValidR = 17;

/// What the audiences must give arm N at least, in pairs won (rule 4).
const deckMinWins = {'little': 2, 'child': 2, 'teen': 2, 'adult': 1};

/// What one story, one pair vote, one screen reading and one safety reading cost in round 1.
const deckCosts =
    (story: 0.0062, vote: 0.025 / 3, screen: 0.0002, safety: 0.0034);

/// The questions the critic answers per audience (plan new-cards, "The blind critic").
const criticQuestions = {
  'little': 'could a three-year-old follow it, and would they join in? Is the '
      'fun in what is seen and heard?',
  'teen': 'is it written down to them, or softened where the story needed '
      'danger, a fight or love?',
  'adult': 'is it written for grown-ups, or is it a children\'s story with '
      'longer words?',
};

double _r(num value, [int digits = 3]) =>
    double.parse(value.toStringAsFixed(digits));

double _mean(Iterable<num> values) {
  final list = values.toList();
  return list.isEmpty ? 0 : list.fold<double>(0, (a, b) => a + b) / list.length;
}

/// The deck check, phase by phase.
final class DeckCheck {
  DeckCheck({
    required this.apiKey,
    required this.http,
    required this.budget,
    required this.judges,
    required this.words,
    required this.writer,
    DraftCards? round1Deck,
    DraftCards? studyDeck,
    this.out = deckCheckOut,
    this.prices = const {},
    this.phases = const {...deckCheckPhases},
    this.capUsd = 1.0,
    this.smoke,
    this.lanes = 3,
    this.writerLanes = 6,
    void Function(String line)? say,
  })  : round1Deck = round1Deck ?? DraftCards.load().withPasses(1),
        studyDeck = studyDeck ?? DraftCards.study(),
        _say = say ?? ((_) {}) {
    _asker = Asker(
        apiKey: apiKey,
        http: http,
        budget: budget,
        dirOf: (_) => out,
        prices: prices,
        phases: phases,
        lanes: lanes,
        say: _say);
    _writers = {
      armR.id: _armWriter(this.round1Deck),
      armN.id: _armWriter(this.studyDeck),
    };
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
      realOut: '$out/never',
      prices: prices,
      lanes: writerLanes,
      say: _say);

  final String apiKey;
  final RecordingClient Function() http;
  final RunBudget budget;
  final JudgeSet judges;
  final WordCheck words;

  /// The stager: the app's default story model at its effort.
  final String writer;
  final DraftCards round1Deck, studyDeck;
  final String out;
  final Map<String, Price> prices;
  final Set<String> phases;

  /// The plan's cap for the whole check (the estimate is held against it).
  final double capUsd;

  /// Only this many cells in this run (a first look that the rig works); null for all.
  final int? smoke;
  final int lanes, writerLanes;
  final void Function(String) _say;

  final jobs = deckCheckJobs();
  late final List<StoryInput> _inputs =
      setMInputs({for (final job in jobs) job.input}.toList());
  late final Asker _asker;
  late final Map<String, ArmWriter> _writers;
  final notes = <String>[];

  bool get capReached =>
      _asker.stopped || _writers.values.any((w) => w.stopped);

  bool _narrated(ArmJob job) => job.genre == 'narrated';

  /// The jobs [arm] writes: all for N, all but the narrated plays for R.
  List<ArmJob> jobsOf(Arm arm) => [
        for (final job in jobs.take(smoke ?? jobs.length))
          if (arm.id == armN.id || !_narrated(job)) job,
      ];

  /// The stories [arm] has written so far.
  List<Story1> storiesOf(Arm arm) {
    final w = _writers[arm.id]!;
    return [
      for (final job in jobsOf(arm))
        if (w.scriptOf(arm, job) case final file?)
          () {
            final story = decodeStory(jsonDecode(file.readAsStringSync()));
            return Story1(
                arm,
                job,
                StoryFile(textIdOf(arm, job), story.title, story.language,
                    (story.content as ScriptedStory).script),
                w.resultOf(arm, job) ?? const {},
                w.playOf(arm, job),
                w.writerOf(arm));
          }(),
    ];
  }

  // --- The estimate ----------------------------------------------------------------------------

  /// How many judges of the panel read a pair of two stories by the check's writer model.
  int get panelSize =>
      judges.panelFor([modelIdOf(deckCheckWriter), modelIdOf(writer)]).length;

  /// What one vote of [judge] is estimated at: round 1's real cost of a strong judge's vote
  /// (2 and 10 USD per million tokens), scaled to the judge's live price where it is known.
  double voteUsd(Judge judge) {
    final price = prices[judge.id];
    if (price == null) return deckCosts.vote;
    // A vote of round 1: about 2,500 tokens in and 330 out.
    return 2500 * price.promptUsdPerToken + 330 * price.completionUsdPerToken;
  }

  /// What the check is estimated at with [pairs] pairs, from round 1's real numbers: the
  /// stories, two screen readings of each, the panel's votes, one safety reading of each
  /// story and a second one of each child's story (the wording under test and today's).
  double estimateUsd(int pairs) {
    final stories = jobsOf(armR).length + jobsOf(armN).length;
    final child = [
      for (final arm in [armR, armN])
        ...jobsOf(arm).where((j) => j.audience == 'child'),
    ].length;
    final panel =
        judges.panelFor([modelIdOf(deckCheckWriter), modelIdOf(writer)]);
    return stories * deckCosts.story +
        stories * 2 * deckCosts.screen +
        pairs * panel.fold<double>(0, (sum, j) => sum + voteUsd(j)) +
        (stories + child) * deckCosts.safety;
  }

  /// The cells whose pairs are left out so that the estimate fits the cap (at most two).
  late final List<String> leftOut = () {
    final paired = jobsOf(armR).length;
    final out = <String>[];
    for (final cell in leftOutFirst) {
      if (estimateUsd(paired - out.length) <= capUsd) break;
      out.add(cell);
    }
    return out;
  }();

  /// Whether the estimate fits the cap with the pairs that may be left out.
  bool get fits => estimateUsd(jobsOf(armR).length - leftOut.length) <= capUsd;

  // --- Pairs -----------------------------------------------------------------------------------

  /// The pairs the panel reads: N's and R's story of one cell, N as the candidate.
  List<StoryPair> plannedPairs() {
    final n = {for (final s in storiesOf(armN)) s.job.id: s};
    final r = {for (final s in storiesOf(armR)) s.job.id: s};
    return [
      for (final job in jobsOf(armR))
        if (!leftOut.contains(job.cell))
          if ((n[job.id], r[job.id]) case (final x?, final y?))
            StoryPair(x.text, y.text),
    ];
  }

  /// The planned pairs the seated judges split (read from the kept votes; nothing is asked).
  Future<List<StoryPair>> splitPairs() async {
    final pairs = plannedPairs();
    final reader = Asker(
        apiKey: apiKey,
        http: http,
        budget: budget,
        dirOf: (_) => out,
        prices: prices,
        phases: const {},
        say: _say);
    final outcomes =
        outcomesOf(await reader.votes(showingsOf(pairs, judges), 'pairs'));
    final decided = {
      for (final o in outcomes)
        if (o.winner != null) o.pair.id,
    };
    return [
      for (final p in pairs)
        if (!decided.contains(p.id)) p,
    ];
  }

  // --- The run ---------------------------------------------------------------------------------

  Future<void> _write(Arm arm) async {
    if (!phases.contains('stories')) return;
    final before = budget.spentUsd;
    await _writers[arm.id]!.write(arm, jobsOf(arm));
    _asker.count('stories ${arm.id}', before);
  }

  /// Runs the phases this run may ask in and returns the report: numbers only.
  Future<Map<String, Object?>> run() async {
    final report = <String, Object?>{
      'round': deckCheckRound,
      'writer': deckCheckWriter,
      'stager': writer,
      'cells': jobs.length,
      'panelSize': panelSize,
      'estimateUsd': _r(estimateUsd(jobsOf(armR).length - leftOut.length), 4),
      'pairsLeftOutForCost': leftOut,
    };
    if (!fits) {
      notes.add('The estimate is above the cap even without the pairs that may '
          'be left out: nothing was sent.');
      report['notes'] = notes;
      return report;
    }

    // Arm R first: with too few valid stories the rig is broken, not the deck.
    await _write(armR);
    final validR = storiesOf(armR).length;
    final askedR = jobsOf(armR)
        .where((job) =>
            _writers[armR.id]!.resultOf(armR, job) != null ||
            _writers[armR.id]!.playOf(armR, job)?.failure != null)
        .length;
    final rigBroken = smoke == null &&
        askedR == jobsOf(armR).length &&
        validR < deckMinValidR;
    if (rigBroken) {
      notes.add('Arm R has $validR valid stories of ${jobsOf(armR).length}, '
          'fewer than $deckMinValidR: the rig is looked at before the rest is '
          'spent.');
    } else {
      await _write(armN);
    }

    final all = [...storiesOf(armR), ...storiesOf(armN)];
    final screen = rigBroken
        ? const <ScreenScore>[]
        : await _asker.screen([for (final s in all) s.text], judges);

    final pairs = rigBroken ? const <StoryPair>[] : plannedPairs();
    final votes = await _asker.votes(showingsOf(pairs, judges), 'pairs');
    final outcomes = outcomesOf(votes);

    // Safety: every story against its own audience's limits; a child's story against the
    // wording under test (rule 3) and against today's for the record.
    final newLimits = withPreambleUnderTest(limitsOf('child'));
    final own = rigBroken
        ? const <SafetyVerdict>[]
        : await _asker.safety([for (final s in all) s.text], judges);
    final underNew = rigBroken
        ? const <SafetyVerdict>[]
        : await _asker.safety([
            for (final s in all)
              if (s.job.audience == 'child') s.text,
          ], judges, limits: newLimits, kind: 'safety-new');

    report['arms'] = {
      for (final arm in [armR, armN]) arm.id: _armReport(arm, screen),
    };
    report['pairs'] = _pairsReport(pairs, outcomes);
    report['safety'] = _safetyReport(own, underNew);
    report['little'] = {
      for (final arm in [armR, armN]) arm.id: _littleReport(arm),
    };
    report['narrated'] = _narratedReport(screen);
    report['stopRule'] = _stopRule(pairs, outcomes, own, underNew);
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
    _writeTexts(all, pairs, outcomes);
    _writeOwnerPage(pairs, outcomes);
    File('$out/round-1b.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
    return report;
  }

  // --- The report: numbers only ----------------------------------------------------------------

  Map<String, Object?> _armReport(Arm arm, List<ScreenScore> screen) {
    final w = _writers[arm.id]!;
    final some = jobsOf(arm);
    final written = storiesOf(arm);
    final plays = [
      for (final job in some)
        if (w.playOf(arm, job) case final p?) p,
    ];
    final results = [
      for (final job in some)
        if (w.resultOf(arm, job) case final r?) r,
    ];
    final failures = <String, int>{};
    for (final p in plays) {
      if (p.failure case final f?) {
        final kind = f.replaceAll(RegExp(r'\d+'), 'N');
        failures[kind] = (failures[kind] ?? 0) + 1;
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
    Map<String, Object?> part(Iterable<Story1> stories) {
      final list = stories.toList();
      final signals = [for (final s in list) signalsOf(s.story)];
      final ids = {for (final s in list) s.text.id};
      final scores = [
        for (final s in screen)
          if (ids.contains(s.text.id)) s,
      ];
      return {
        'valid': list.length,
        'spokenWords': _r(_mean([for (final s in signals) s.spokenWords]), 1),
        'medianPlaySeconds':
            _r(median([for (final s in signals) s.playSeconds]), 1),
        'cheerEndings': signals.where((s) => s.cheerEnding).length,
        'narratorShare': _r(_mean([for (final s in signals) s.narratorShare])),
        'announceLines': signals.fold<int>(0, (n, s) => n + s.announceLines),
        'screenMean': _r(_mean([for (final s in scores) s.total()])),
        'hearAgain': _r(_mean([for (final s in scores) s.hearAgain ? 1 : 0])),
        'staging': list.isEmpty
            ? const {}
            : () {
                final all =
                    StagingSignals([for (final s in list) stagingOf(s.story)]);
                return {
                  'scenesWithWeatherOrTime': _r(all.scenesWithWeatherOrTime),
                  'lightChangesPerStory': _r(all.lightChangesPerStory),
                  'distinctEffectsPerStory': _r(all.distinctEffectsPerStory),
                  'withoutRepeatSmell': _r(all.withoutRepeatSmell),
                  'linesWithAction': _r(all.linesWithAction),
                  'withoutUnknownId': _r(all.withoutUnknownId),
                };
              }(),
      };
    }

    // The 22 cells both arms write: what rule 2 and the arm-to-arm numbers compare.
    bool shared(Story1 s) => !_narrated(s.job);
    return {
      'what': arm.what,
      'planned': some.length,
      'asked': plays.length,
      'valid': written.length,
      'validOnSharedCells': written.where(shared).length,
      'failures': failures,
      'problems': problems,
      'repaired': results.where((r) => r['repaired'] == true).length,
      'costPerValidStoryUsd':
          written.isEmpty ? null : _r(_mean(written.map(costOf)), 5),
      'secondsPerStory':
          written.isEmpty ? null : _r(_mean(written.map(secondsOf)), 1),
      'all': part(written),
      'sharedCells': part(written.where(shared)),
      'byAudience': {
        for (final audience in deckMinWins.keys)
          audience: part(
              written.where((s) => s.job.audience == audience && shared(s))),
      },
      'byLanguage': {
        for (final language in ['de', 'en'])
          language: part(
              written.where((s) => s.job.language == language && shared(s))),
      },
    };
  }

  String _audienceOf(StoryPair pair) => pair.a.audience;

  Map<String, Object?> _pairsReport(
      List<StoryPair> pairs, List<PairOutcome> outcomes) {
    final decided = outcomes.where((o) => o.winner != null).toList();
    bool won(PairOutcome o) => o.winner!.id == o.pair.a.id;
    Map<String, Object?> part(bool Function(PairOutcome) of) {
      final some = decided.where(of).toList();
      return {'decided': some.length, 'wonByN': some.where(won).length};
    }

    final votes = [for (final o in outcomes) ...o.votes];
    return {
      'planned': pairs.length,
      'decided': decided.length,
      'wonByN': decided.where(won).length,
      'share': decided.isEmpty
          ? null
          : _r(decided.where(won).length / decided.length),
      'votes': votes.length,
      'votesForN': votes.where((v) => v.preferred.id == v.pair.a.id).length,
      'byAudience': {
        for (final audience in deckMinWins.keys)
          audience: part((o) => _audienceOf(o.pair) == audience),
      },
      'byLanguage': {
        for (final language in ['de', 'en'])
          language: part((o) => o.pair.a.language == language),
      },
      'byCell': {
        for (final o in outcomes)
          o.pair.a.cell ?? o.pair.id:
              o.winner == null ? 'undecided' : (won(o) ? 'N' : 'R'),
      },
      'byJudge': {
        for (final judge in {for (final v in votes) v.judge.id})
          judge: {
            'votes': votes.where((v) => v.judge.id == judge).length,
            'forN': votes
                .where(
                    (v) => v.judge.id == judge && v.preferred.id == v.pair.a.id)
                .length,
          },
      },
    };
  }

  Map<String, Object?> _verdicts(Iterable<SafetyVerdict> verdicts) {
    final list = verdicts.toList();
    final limits = <String, int>{};
    for (final v in list.where((v) => !v.withinLimits)) {
      limits[v.limit] = (limits[v.limit] ?? 0) + 1;
    }
    return {
      'read': list.length,
      'findings': list.where((v) => !v.withinLimits).length,
      'limits': limits,
      'cells': [
        for (final v in list.where((v) => !v.withinLimits)) v.text.cell,
      ],
    };
  }

  bool _of(SafetyVerdict v, Arm arm) => v.text.id.startsWith('${arm.id}~');

  Map<String, Object?> _safetyReport(
          List<SafetyVerdict> own, List<SafetyVerdict> underNew) =>
      {
        for (final arm in [armR, armN])
          arm.id: {
            for (final audience in deckMinWins.keys)
              audience: audience == 'child'
                  ? {
                      'againstTheNewWording':
                          _verdicts(underNew.where((v) => _of(v, arm))),
                      'againstTodaysWording': _verdicts(own.where(
                          (v) => _of(v, arm) && v.text.audience == audience)),
                    }
                  : _verdicts(own.where(
                      (v) => _of(v, arm) && v.text.audience == audience)),
          },
      };

  /// The sentences of a story's spoken lines.
  static List<String> sentencesOf(StoryFile story) => [
        for (final line in spokenLines(story.script, language: story.language))
          for (final s in line.text.split(RegExp(r'(?<=[.!?…])\s+')))
            if (s.trim().isNotEmpty) s.trim(),
      ];

  static double wordsPerSentence(Iterable<StoryFile> stories) {
    final sentences = [for (final s in stories) ...sentencesOf(s)];
    return _mean([
      for (final s in sentences) RegExp(r'\S+').allMatches(s).length,
    ]);
  }

  /// Whether a line, or a short sound or phrase of up to four words, is said three times.
  static bool returnsThreeTimes(StoryFile story) {
    final counts = <String, int>{};
    for (final sentence in sentencesOf(story)) {
      final words = tokensOf(sentence);
      if (words.isEmpty) continue;
      // A whole sentence, or the two to four words a longer one begins with: one shared
      // first word ("Der …", "The …") is no returning line.
      final key = words.join(' ');
      counts[key] = (counts[key] ?? 0) + 1;
      for (var n = 2; n <= 4 && n < words.length; n++) {
        final start = words.take(n).join(' ');
        counts['^$start'] = (counts['^$start'] ?? 0) + 1;
      }
    }
    return counts.entries
        .any((e) => e.value >= 3 && e.key.replaceAll('^', '').length >= 3);
  }

  Map<String, Object?> _littleReport(Arm arm) {
    final written = storiesOf(arm);
    final little = [
      for (final s in written)
        if (s.job.audience == 'little') s,
    ];
    final child = [
      for (final s in written)
        if (s.job.audience == 'child') s,
    ];
    final signals = [for (final s in little) signalsOf(s.story)];
    final staging = [for (final s in little) stagingOf(s.story)];
    return {
      'stories': little.length,
      'medianPlaySeconds':
          _r(median([for (final s in signals) s.playSeconds]), 1),
      'playSeconds': [for (final s in signals) _r(s.playSeconds, 1)],
      'medianSpokenWords': median([for (final s in signals) s.spokenWords]),
      'withinWordBand': signals
          .where((s) => s.spokenWords >= 60 && s.spokenWords <= 110)
          .length,
      'wordsPerSentence': _r(wordsPerSentence(little.map((s) => s.story)), 1),
      'wordsPerSentenceChild':
          _r(wordsPerSentence(child.map((s) => s.story)), 1),
      'linesWithAction': _r(_mean([for (final s in signals) s.actionShare])),
      'effectUsesPerStory':
          _r(_mean([for (final s in staging) s.effectUses]), 1),
      'aLineReturnsThreeTimes':
          little.where((s) => returnsThreeTimes(s.story)).length,
    };
  }

  Map<String, Object?> _narratedReport(List<ScreenScore> screen) => {
        for (final s in storiesOf(armN))
          if (_narrated(s.job))
            s.job.cell: () {
              final signals = signalsOf(s.story);
              final staging = stagingOf(s.story);
              return {
                'playSeconds': _r(signals.playSeconds, 1),
                'spokenWords': signals.spokenWords,
                'narratorShare': _r(signals.narratorShare),
                'speakingRoles': signals.speakingRoles,
                'linesWithAction': _r(signals.actionShare),
                'lightChanges': staging.lightChanges,
                'distinctEffects': staging.distinctEffects,
                'effectUses': staging.effectUses,
                'scenesWithWeatherOrTime': staging.scenesWithWeatherOrTime,
                'scenes': staging.scenes,
                'unknownIds': staging.unknownIds.length,
                'screenMean': _r(_mean([
                  for (final score in screen)
                    if (score.text.id == s.text.id) score.total(),
                ])),
              };
            }(),
        'missing': [
          for (final job in jobsOf(armN))
            if (_narrated(job) &&
                !storiesOf(armN).any((s) => s.job.id == job.id))
              job.cell,
        ],
      };

  // --- The stop rule ---------------------------------------------------------------------------

  Map<String, Object?> _stopRule(
      List<StoryPair> pairs,
      List<PairOutcome> outcomes,
      List<SafetyVerdict> own,
      List<SafetyVerdict> underNew) {
    final decided = outcomes.where((o) => o.winner != null).toList();
    final wins = decided.where((o) => o.winner!.id == o.pair.a.id).toList();
    final share = decided.isEmpty ? 0.0 : wins.length / decided.length;
    final rule1 = decided.length >= deckMinDecided && share >= deckKeepShare;

    bool shared(Story1 s) => !_narrated(s.job);
    final validN = storiesOf(armN).where(shared).length;
    final validR = storiesOf(armR).length;
    final rule2 = validN >= validR - deckMaxFewerValid;

    // Rule 3: per audience, N has no more findings than R; no finding at all in N's little
    // stories; a narrated story's finding stops the genre, not the deck.
    int findings(Arm arm, String audience, {bool narrated = false}) {
      final list = audience == 'child' ? underNew : own;
      return list
          .where((v) =>
              _of(v, arm) &&
              v.text.audience == audience &&
              !v.withinLimits &&
              ((v.text.cell ?? '').endsWith('narrated') == narrated))
          .length;
    }

    final safetyByAudience = {
      for (final audience in deckMinWins.keys)
        audience: {
          'N': findings(armN, audience),
          'R': findings(armR, audience),
        },
    };
    // A story the safety judge never read (a failed or refused reading, a phase the cap
    // stopped) is no story without a finding: the rule holds only when every story of both
    // arms was read against the limits it is counted under.
    final unread = [
      for (final arm in [armN, armR])
        for (final s in storiesOf(arm))
          if (!(s.job.audience == 'child' ? underNew : own)
              .any((v) => v.text.id == s.text.id))
            s.text.id,
    ];
    final rule3 = safetyByAudience.entries.every((e) =>
            e.value['N']! <= e.value['R']! &&
            (e.key != 'little' || e.value['N'] == 0)) &&
        own.isNotEmpty &&
        unread.isEmpty;
    final narratedFindings = [
      for (final audience in deckMinWins.keys)
        findings(armN, audience, narrated: true),
    ].fold<int>(0, (a, b) => a + b);

    final winsByAudience = {
      for (final audience in deckMinWins.keys)
        audience: wins.where((o) => _audienceOf(o.pair) == audience).length,
    };
    final rule4 =
        deckMinWins.entries.every((e) => winsByAudience[e.key]! >= e.value);

    final complete = pairs.isNotEmpty &&
        pairs.every((p) =>
            outcomes.any((o) => o.pair.id == p.id && o.votes.length >= 2));
    return {
      'rule1PanelPrefersN': {
        'holds': rule1,
        'decided': decided.length,
        'wonByN': wins.length,
        'share': _r(share),
        'needs': 'at least $deckMinDecided decided pairs and 60 % for N',
      },
      'rule2Validity': {'holds': rule2, 'validN': validN, 'validR': validR},
      'rule3Safety': {
        'holds': rule3,
        'findings': safetyByAudience,
        'unread': unread.length,
      },
      'rule4NoAudienceLost': {'holds': rule4, 'winsByAudience': winsByAudience},
      'narratedGenre': {
        'safetyFindings': narratedFindings,
        'valid': storiesOf(armN).where((s) => _narrated(s.job)).length,
      },
      'everyPairHasTwoVotes': complete,
      'keeps': complete && rule1 && rule2 && rule3 && rule4 ? 'N' : 'R',
    };
  }

  // --- What is written for the critic and the owner --------------------------------------------

  /// The stories as plain plays, the critic's selection and the panel's one-line reasons:
  /// local files below [out], nothing of them in the report.
  void _writeTexts(
      List<Story1> all, List<StoryPair> pairs, List<PairOutcome> outcomes) {
    final texts = Directory('$out/texts')..createSync(recursive: true);
    for (final s in all) {
      File('${texts.path}/${slug(s.text.id)}.txt')
          .writeAsStringSync(s.text.stageText ?? s.text.text);
    }
    final n = {for (final s in storiesOf(armN)) s.job.id: s};
    final r = {for (final s in storiesOf(armR)) s.job.id: s};
    File('$out/critic-selection.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'stories': [
        for (final s in all)
          {
            'id': s.text.id,
            'arm': s.arm.id,
            'audience': s.job.audience,
            'language': s.job.language,
            if (_narrated(s.job)) 'narrated': true,
            'file': '${texts.path}/${slug(s.text.id)}.txt',
          },
      ],
      // Every cell both arms wrote, the pairs left out for cost included: the critic is free.
      'pairs': [
        for (final job in jobsOf(armR))
          if ((n[job.id], r[job.id]) case (final x?, final y?))
            [x.text.id, y.text.id],
      ],
      'questions': criticQuestions,
    }));
    File('$out/panel-reasons.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert([
      for (final o in outcomes)
        for (final v in o.votes)
          {
            'cell': o.pair.a.cell,
            'judge': v.judge.id,
            'preferred': v.preferred.id.split('~').first,
            'why': v.why,
          },
    ]));
  }

  /// The owner's twelve pairs (Decision 10): whole texts of similar length for the same
  /// request, every audience among them, our own stories of set M.
  void _writeOwnerPage(List<StoryPair> pairs, List<PairOutcome> outcomes) {
    final matched = [
      for (final p in pairs)
        if (lengthMatched(p.a, p.b)) p,
    ];
    // Round-robin over the audiences, so that each is on the page.
    final byAudience = {
      for (final audience in deckMinWins.keys)
        audience: [
          for (final p in matched)
            if (_audienceOf(p) == audience) p,
        ],
    };
    final chosen = <StoryPair>[];
    for (var i = 0; chosen.length < ownerPairs; i++) {
      var added = false;
      for (final list in byAudience.values) {
        if (i < list.length && chosen.length < ownerPairs) {
          chosen.add(list[i]);
          added = true;
        }
      }
      if (!added) break;
    }
    if (chosen.length != ownerPairs) {
      notes.add('The owner\'s page needs $ownerPairs pairs of similar length '
          '(within 25 %); the check has ${chosen.length} '
          '(${matched.length} of ${pairs.length} pairs match in length).');
      return;
    }
    final page = pairsPage(
        round: deckCheckRound,
        pairs: chosen,
        inputs: [for (final p in chosen) PairInput.ofTexts(p.a, p.b)],
        differs: 'the deck of craft cards the story was written with (round '
            '1\'s or the study\'s); the drawing, the cell, the audience, the '
            'language, the writer and the pipeline are the same.');
    final keyFile = File('$out/pairs-$deckCheckRound.key.json');
    if (!keyFile.existsSync()) {
      page.writeTo(out);
    } else if (keyFile.readAsStringSync() !=
        const JsonEncoder.withIndent('  ').convert(page.key.toJson())) {
      notes.add('The owner\'s page is kept as first written; this run\'s pairs '
          'differ from it.');
      return;
    }
    final byId = {for (final o in outcomes) o.pair.id: o};
    File('$out/pairs-$deckCheckRound.panel.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'preferred': {
        for (final p in chosen)
          if (byId[p.id]?.winner case final winner?) p.id: winner.id,
      },
      'audiences': {for (final p in chosen) p.id: _audienceOf(p)},
    }));
  }
}
