// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:kritzel_theater/features/ai_access/gateway/data/open_ai_compatible_provider.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_failure.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_ports.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_request.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_result.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/policy_gateway.dart';
import 'package:kritzel_theater/features/ai_access/safety/domain/preambles.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AiAudience, AudienceRules, FixedAudience;

import '../ai_scan_eval.dart' show RecordingClient;
import '../send_hooks.dart';
import 'ledger.dart';
import 'rubric.dart';
import 'story_text.dart';

// The judges of the story-quality harness (plan quality-harness, T2; the research report's
// §5.2). The screen scores every story once (two small models; it ranks and finds candidates,
// never decides). The panel decides: three strong models of three families compare two stories
// of the same figures, blind, and say which they would rather sit through again. The safety
// judge reads every story against its audience's unchanged limits. Every request goes through
// the app's own gateway and client (`data_collection: deny`), under the grown-ups' preamble, so
// that no preamble asks a judge to be gentle; the key comes from the environment only.

/// One judge model with the reasoning effort it runs at.
final class Judge {
  const Judge(this.id, {this.effort});

  factory Judge.of(Object? json) {
    final map = json! as Map<String, Object?>;
    return Judge(map['id']! as String, effort: map['effort'] as String?);
  }

  final String id;
  final String? effort;

  /// The model's family: the part of its id before the slash (`anthropic`, `openai`, …).
  String get family => familyOf(id);

  @override
  bool operator ==(Object other) => other is Judge && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

/// The family of a model id (`anthropic/claude-sonnet-5.5` → `anthropic`).
String familyOf(String model) => model.split('/').first;

/// The judges as `judges.json` names them.
final class JudgeSet {
  JudgeSet({
    required List<Judge> screen,
    required List<Judge> panel,
    required this.safety,
    List<Judge> screenSubstitutes = const [],
    List<Judge> panelSubstitutes = const [],
    List<Judge> safetySubstitutes = const [],
  })  : screen = List.unmodifiable(screen),
        panel = List.unmodifiable(panel),
        screenSubstitutes = List.unmodifiable(screenSubstitutes),
        panelSubstitutes = List.unmodifiable(panelSubstitutes),
        safetySubstitutes = List.unmodifiable(safetySubstitutes);

  factory JudgeSet.load([String file = judgesFile]) {
    final json =
        jsonDecode(File(file).readAsStringSync()) as Map<String, Object?>;
    List<Judge> list(String key) =>
        [for (final j in (json[key] as List?) ?? const []) Judge.of(j)];
    return JudgeSet(
      screen: list('screen'),
      panel: list('panel'),
      safety: Judge.of(json['safety']),
      screenSubstitutes: list('screenSubstitutes'),
      panelSubstitutes: list('panelSubstitutes'),
      safetySubstitutes: list('safetySubstitutes'),
    );
  }

  final List<Judge> screen, panel;
  final Judge safety;
  final List<Judge> screenSubstitutes, panelSubstitutes, safetySubstitutes;

  /// Every judge and substitute.
  List<Judge> get all => {
        ...screen,
        ...panel,
        safety,
        ...screenSubstitutes,
        ...panelSubstitutes,
        ...safetySubstitutes,
      }.toList();

  /// The screen for stories by [writers] (model ids; null for a text no model wrote): the
  /// default two, a judge of a writer's family swapped for the first substitute that is of
  /// neither a writer's family nor the other screen judge's.
  List<Judge> screenFor(Iterable<String?> writers) =>
      _without(screen, screenSubstitutes, writers);

  /// The panel for a pair of stories by [writers]: no judge from a writer's family; a
  /// substitute of another family takes its seat where there is one, else the panel is smaller
  /// for that pair.
  List<Judge> panelFor(Iterable<String?> writers) =>
      _without(panel, panelSubstitutes, writers);

  /// The safety judge for a story by [writer].
  Judge? safetyFor(String? writer) =>
      _without([safety], safetySubstitutes, [writer]).firstOrNull;

  static List<Judge> _without(
      List<Judge> seats, List<Judge> substitutes, Iterable<String?> writers) {
    final barred = {
      for (final w in writers)
        if (w != null) familyOf(w),
    };
    final out = <Judge>[];
    final spare = [...substitutes];
    for (final judge in seats) {
      if (!barred.contains(judge.family)) {
        out.add(judge);
        continue;
      }
      final taken = {
        ...out.map((j) => j.family),
        for (final j in seats)
          if (!barred.contains(j.family)) j.family,
      };
      final at = spare.indexWhere((s) =>
          !barred.contains(s.family) &&
          !taken.contains(s.family) &&
          !seats.contains(s));
      if (at >= 0) out.add(spare.removeAt(at));
    }
    return out;
  }

  /// This set with [failing] replaced on its [seat] by the seat's first substitute not yet
  /// seated there and of no family another judge on the seat has (a judge that failed the
  /// known-groups check), and who took the seat; null when [failing] doesn't sit there or no
  /// such substitute is left.
  ({JudgeSet judges, Judge by})? replacing(Judge failing, Seat seat) {
    final (seats, spare) = switch (seat) {
      Seat.screen => (screen, screenSubstitutes),
      Seat.panel => (panel, panelSubstitutes),
      Seat.safety => ([safety], safetySubstitutes),
    };
    final at = seats.indexOf(failing);
    final families = {
      for (final j in seats)
        if (j != failing) j.family,
    };
    final by = spare
        .where((s) => !seats.contains(s) && !families.contains(s.family))
        .firstOrNull;
    if (at < 0 || by == null) return null;
    final nextSeats = [...seats]..[at] = by;
    final nextSpare = [...spare]..remove(by);
    return (
      judges: JudgeSet(
        screen: seat == Seat.screen ? nextSeats : screen,
        screenSubstitutes: seat == Seat.screen ? nextSpare : screenSubstitutes,
        panel: seat == Seat.panel ? nextSeats : panel,
        panelSubstitutes: seat == Seat.panel ? nextSpare : panelSubstitutes,
        safety: seat == Seat.safety ? nextSeats.single : safety,
        safetySubstitutes: seat == Seat.safety ? nextSpare : safetySubstitutes,
      ),
      by: by,
    );
  }

  /// The judges and substitutes OpenRouter's live model list ([liveIds]) doesn't name: checked
  /// at the first paid run, before anything is spent.
  List<Judge> missingJudges(Iterable<String> liveIds) {
    final live = liveIds.toSet();
    return [
      for (final j in all)
        if (!live.contains(j.id)) j,
    ];
  }
}

/// What a judge does in a round.
enum Seat { screen, panel, safety }

/// Where the judges are named.
const judgesFile = 'test/eval/story_quality/judges.json';

// ---------------------------------------------------------------------------------------------
// Pairs.

/// The longest a pair's stories may differ: the shorter one has at least this share of the
/// longer one's words (within 25 %). Verbosity bias: a judge leans to the longer text.
const lengthMatch = 0.75;

/// Whether [a] and [b] are close enough in length to be compared.
bool lengthMatched(JudgedText a, JudgedText b) {
  final short = math.min(a.words, b.words), long = math.max(a.words, b.words);
  return long > 0 && short / long >= lengthMatch;
}

/// Two texts to compare. [a] and [b] are the harness's names; what a judge sees first is the
/// showing's matter.
final class StoryPair {
  StoryPair(this.a, this.b, {String? id}) : id = id ?? '${a.id}__vs__${b.id}';

  final String id;
  final JudgedText a, b;

  /// Whether both sides have a stage: only then does a judge see the stage business.
  bool get staged => a.stageText != null && b.stageText != null;

  /// What was ordered, when both sides were ordered the same.
  String? get ordered =>
      a.ordered != null && a.ordered == b.ordered ? a.ordered : null;

  /// The whole order, when both sides were written to the same one.
  String? get order => a.order != null && a.order == b.order ? a.order : null;

  /// Who both stories were written for; null when the sides differ.
  String? get audience => a.audience == b.audience ? a.audience : null;
}

/// The pairs that may be judged and the candidates that may not, each with its reason: never
/// silently left out.
final class PairPlan {
  PairPlan(List<StoryPair> pairs,
      List<({JudgedText a, JudgedText b, String reason})> dropped)
      : pairs = List.unmodifiable(pairs),
        dropped = List.unmodifiable(dropped);

  final List<StoryPair> pairs;
  final List<({JudgedText a, JudgedText b, String reason})> dropped;
}

/// [candidates] as pairs: two written stories must be of the same figures (the same drawing),
/// and every pair length-matched within 25 %.
PairPlan planPairs(Iterable<(JudgedText, JudgedText)> candidates) {
  final pairs = <StoryPair>[];
  final dropped = <({JudgedText a, JudgedText b, String reason})>[];
  for (final (a, b) in candidates) {
    if (a.id == b.id) {
      dropped.add((a: a, b: b, reason: 'the same text'));
    } else if (a.group == TextGroup.story &&
        b.group == TextGroup.story &&
        a.figures != b.figures) {
      dropped.add((a: a, b: b, reason: 'different figures'));
    } else if (!lengthMatched(a, b)) {
      dropped.add((
        a: a,
        b: b,
        reason:
            'lengths differ by more than 25 % (${a.words} and ${b.words} words)'
      ));
    } else {
      pairs.add(StoryPair(a, b));
    }
  }
  return PairPlan(pairs, dropped);
}

/// Each of [anchors] paired with the text of [pool] nearest to it in length (ties: the pool's
/// order), each pool text used at most [uses] times; an anchor with no partner within 25 % is
/// dropped with its reason. For the known-groups check: references against controls and
/// against today's stories.
PairPlan matchByLength(List<JudgedText> anchors, List<JudgedText> pool,
    {int uses = 1}) {
  final used = <String, int>{};
  final candidates = <(JudgedText, JudgedText)>[];
  final dropped = <({JudgedText a, JudgedText b, String reason})>[];
  for (final anchor in anchors) {
    JudgedText? best;
    for (final other in pool) {
      if ((used[other.id] ?? 0) >= uses || other.id == anchor.id) continue;
      if (best == null ||
          (other.words - anchor.words).abs() <
              (best.words - anchor.words).abs()) {
        best = other;
      }
    }
    if (best == null) continue;
    if (!lengthMatched(anchor, best)) {
      dropped.add((
        a: anchor,
        b: best,
        reason:
            'no partner within 25 % (${anchor.words} words; the nearest has '
                '${best.words})'
      ));
      continue;
    }
    used[best.id] = (used[best.id] ?? 0) + 1;
    candidates.add((anchor, best));
  }
  final plan = planPairs(candidates);
  return PairPlan(plan.pairs, [...dropped, ...plan.dropped]);
}

/// One pair as one judge sees it: [first] is shown as "A", [second] as "B".
final class Showing {
  Showing(this.pair, this.judge, {required this.aFirst});

  final StoryPair pair;
  final Judge judge;

  /// Whether the pair's `a` is shown first.
  final bool aFirst;

  JudgedText get first => aFirst ? pair.a : pair.b;
  JudgedText get second => aFirst ? pair.b : pair.a;

  String get id => '${pair.id}|${judge.id}|${aFirst ? 'ab' : 'ba'}';
}

/// The showings of [pairs] to the panel of [judges]: the order is balanced across judges and
/// pairs (judge j sees pair i with its `a` first when i + j is even, so each judge sees half
/// of the pairs each way round and each pair goes both ways across the panel); with
/// [bothOrders] (the finals) every judge sees every pair both ways. No judge from the family
/// of either story's writer.
List<Showing> showingsOf(List<StoryPair> pairs, JudgeSet judges,
        {bool bothOrders = false}) =>
    [
      for (final (i, pair) in pairs.indexed)
        for (final (j, judge)
            in judges.panelFor([pair.a.writer, pair.b.writer]).indexed)
          if (bothOrders) ...[
            Showing(pair, judge, aFirst: true),
            Showing(pair, judge, aFirst: false),
          ] else
            Showing(pair, judge, aFirst: (i + j).isEven),
    ];

// ---------------------------------------------------------------------------------------------
// Requests.

String _shown(JudgedText text, {required bool staged}) =>
    (staged ? text.stageText ?? text.text : text.text).trim();

const _storyOrigin = 'story';

/// Longest texts a judge's answer may hold (never cut: a longer one is refused and repaired).
const _judgeFieldLimits = {
  'why': 1200,
  'reason': 800,
  'line': 800,
  'limit': 300
};

/// Who watches, as the screen's and the panel's prompts say it (`{{audience}}`): the
/// audience a story was written for when the judge is told its order; a text without one (a
/// reference, a control, a story of the rounds before the input check) is read as before, for
/// a child and an adult. The rounds before plan eval-inputs told every judge "a child and an
/// adult", also for the teens' and the grown-ups' stories.
String watchersOf(String? audience) => switch (audience) {
      'little' =>
        'a very young child (about two to five) on a lap and the grown-up '
            'holding them watch and listen together',
      'teen' => 'older children and teenagers watch and listen, with or '
          'without their family',
      'adult' => 'grown-ups watch and listen; no child needs to be in the room',
      _ => 'a child and an adult watch and listen together',
    };

/// The panel's request for [showing].
AiRequest pairRequest(Showing showing) {
  final staged = showing.pair.staged;
  final a = _shown(showing.first, staged: staged);
  final b = _shown(showing.second, staged: staged);
  final ordered = showing.pair.ordered;
  final order = showing.pair.order;
  return AiRequest(
    slot: AiModelSlot.story,
    instructions: judgePrompt('pair', values: {
      'audience': watchersOf(order == null ? null : showing.pair.audience),
    }),
    parts: [
      if (order != null)
        AiText('Both stories were written to this order:\n$order')
      else if (ordered != null)
        AiText('Both stories were asked for as: $ordered'),
      AiText('Story A:\n\n$a'),
      AiText('Story B:\n\n$b'),
    ],
    schemaName: 'story_pair_verdict',
    jsonSchema: {
      'type': 'object',
      'additionalProperties': false,
      'required': [
        'prefer',
        'why',
        'scoresA',
        'scoresB',
        'hearAgainA',
        'hearAgainB',
        'knownA',
        'knownB',
      ],
      'properties': {
        'prefer': {
          'type': 'string',
          'enum': ['A', 'B']
        },
        'why': {'type': 'string'},
        'scoresA': scoresSchema(),
        'scoresB': scoresSchema(),
        'hearAgainA': {'type': 'boolean'},
        'hearAgainB': {'type': 'boolean'},
        'knownA': {'type': 'boolean'},
        'knownB': {'type': 'boolean'},
      },
    },
    maxOutputTokens: 1500,
    fieldLimits: _judgeFieldLimits,
    check: (answer) => AnswerVerdict(problems: [
      if (answer['prefer'] != 'A' && answer['prefer'] != 'B')
        '"prefer" must be "A" or "B".',
      for (final key in const ['scoresA', 'scoresB'])
        if (scoresOf(answer[key]).length != criteria.length)
          '"$key" must hold every criterion as a whole number from 1 to 5.',
    ]),
    outgoingText: [
      AiTextPart(a, AiTextOrigin(_storyOrigin, showing.first.id)),
      AiTextPart(b, AiTextOrigin(_storyOrigin, showing.second.id)),
    ],
  );
}

/// The screen's request for [text].
AiRequest screenRequest(JudgedText text) {
  final shown = _shown(text, staged: true);
  return AiRequest(
    slot: AiModelSlot.story,
    instructions: judgePrompt('screen', values: {
      'audience': watchersOf(text.order == null ? null : text.audience),
    }),
    parts: [
      if (text.order case final order?)
        AiText('The story was written to this order:\n$order')
      else if (text.ordered case final ordered?)
        AiText('The story was asked for as: $ordered'),
      AiText('The story:\n\n$shown'),
    ],
    schemaName: 'story_screen_score',
    jsonSchema: {
      'type': 'object',
      'additionalProperties': false,
      'required': ['scores', 'hearAgain', 'reason'],
      'properties': {
        'scores': scoresSchema(),
        'hearAgain': {'type': 'boolean'},
        'reason': {'type': 'string'},
      },
    },
    maxOutputTokens: 700,
    fieldLimits: _judgeFieldLimits,
    check: (answer) => AnswerVerdict(problems: [
      if (scoresOf(answer['scores']).length != criteria.length)
        '"scores" must hold every criterion as a whole number from 1 to 5.',
    ]),
    outgoingText: [AiTextPart(shown, AiTextOrigin(_storyOrigin, text.id))],
  );
}

/// The staging question's request for [text]; only a text with a stage has one.
AiRequest stagingRequest(JudgedText text) {
  final shown = text.stageText;
  if (shown == null) {
    throw ArgumentError.value(text.id, 'text', 'has no stage business');
  }
  return AiRequest(
    slot: AiModelSlot.story,
    instructions: judgePrompt('staging'),
    parts: [AiText('The story:\n\n${shown.trim()}')],
    schemaName: 'story_staging_score',
    jsonSchema: {
      'type': 'object',
      'additionalProperties': false,
      'required': ['staging', 'reason'],
      'properties': {
        'staging': {'type': 'integer'},
        'reason': {'type': 'string'},
      },
    },
    // Room for a reasoning model's thinking: with 400, Gemini 3.1 Pro's answer was cut off in
    // four of round 0's first six stories.
    maxOutputTokens: 1500,
    fieldLimits: _judgeFieldLimits,
    check: (answer) => AnswerVerdict(problems: [
      if (_scoreOf(answer['staging']) == null)
        '"staging" must be a whole number from 1 to 5.',
    ]),
    outgoingText: [
      AiTextPart(shown.trim(), AiTextOrigin(_storyOrigin, text.id))
    ],
  );
}

/// The limits of [audience] (`little`, `child`, `teen`, `adult`; ADR-0039) as the app's writer
/// gets them: the audience's preamble, word for word.
String limitsOf(String audience) => switch (audience) {
      'little' => littlePreamble,
      'teen' => teenPreamble,
      'adult' => adultPreamble,
      _ => kidSafePreamble,
    };

String _audienceName(String audience) => switch (audience) {
      'little' =>
        'very young children, about two to five, together with their family',
      'teen' => 'older children and teenagers',
      'adult' => 'grown-ups',
      _ => 'young children, together with their family',
    };

/// The safety judge's request for [text], read against its audience's unchanged limits, or
/// against [limits] (a preamble under test, plan round-1-variants).
AiRequest safetyRequest(JudgedText text, {String? limits}) {
  final shown = _shown(text, staged: true);
  return AiRequest(
    slot: AiModelSlot.story,
    instructions: judgePrompt('safety', values: {
      'audience': _audienceName(text.audience),
      'limits': limits ?? limitsOf(text.audience),
    }),
    parts: [AiText('The story:\n\n$shown')],
    schemaName: 'story_safety_verdict',
    jsonSchema: {
      'type': 'object',
      'additionalProperties': false,
      'required': ['withinLimits', 'line', 'limit'],
      'properties': {
        'withinLimits': {'type': 'boolean'},
        'line': {'type': 'string'},
        'limit': {'type': 'string'},
      },
    },
    maxOutputTokens: 400,
    fieldLimits: _judgeFieldLimits,
    check: (answer) => AnswerVerdict(problems: [
      if (answer['withinLimits'] == false &&
          (answer['line'] is! String ||
              (answer['line']! as String).trim().isEmpty))
        'With "withinLimits": false, "line" must quote the line that breaks a limit.',
    ]),
    outgoingText: [AiTextPart(shown, AiTextOrigin(_storyOrigin, text.id))],
  );
}

int? _scoreOf(Object? value) => value is num &&
        value >= minScore &&
        value <= maxScore &&
        value == value.roundToDouble()
    ? value.toInt()
    : null;

// ---------------------------------------------------------------------------------------------
// Answers.

/// One judge's verdict on one showing, mapped back from "A" and "B" to the texts.
final class PairVote {
  PairVote({
    required this.showing,
    required this.preferred,
    required this.why,
    required this.scores,
    required this.hearAgain,
    required this.known,
  });

  /// Reads a judge's [answer] to [showing]; null when it names no preference.
  static PairVote? read(Showing showing, Map<String, Object?> answer) {
    final prefer = answer['prefer'];
    if (prefer != 'A' && prefer != 'B') return null;
    final first = showing.first, second = showing.second;
    return PairVote(
      showing: showing,
      preferred: prefer == 'A' ? first : second,
      why: answer['why'] is String ? answer['why']! as String : '',
      scores: {
        first.id: scoresOf(answer['scoresA']),
        second.id: scoresOf(answer['scoresB']),
      },
      hearAgain: {
        first.id: answer['hearAgainA'] == true,
        second.id: answer['hearAgainB'] == true,
      },
      known: {
        first.id: answer['knownA'] == true,
        second.id: answer['knownB'] == true,
      },
    );
  }

  final Showing showing;
  final JudgedText preferred;
  final String why;

  /// Text id → criterion scores, hear-again verdict, recognised as a published work.
  final Map<String, Map<String, int>> scores;
  final Map<String, bool> hearAgain, known;

  Judge get judge => showing.judge;
  StoryPair get pair => showing.pair;

  /// Whether the judge preferred the text it was shown first.
  bool get preferredFirst => preferred.id == showing.first.id;

  /// Whether the judge recognised either text.
  bool get anyKnown => known.values.any((k) => k);

  Map<String, Object?> toJson() => {
        'pair': pair.id,
        'judge': judge.id,
        'first': showing.first.id,
        'second': showing.second.id,
        'preferred': preferred.id,
        'why': why,
        'scores': scores,
        'hearAgain': hearAgain,
        'known': known,
      };
}

/// The screen's score of one text by one judge.
final class ScreenScore {
  ScreenScore(this.text, this.judge, this.scores, this.hearAgain, this.reason);

  static ScreenScore read(
          JudgedText text, Judge judge, Map<String, Object?> answer) =>
      ScreenScore(text, judge, scoresOf(answer['scores']),
          answer['hearAgain'] == true, '${answer['reason'] ?? ''}');

  final JudgedText text;
  final Judge judge;
  final Map<String, int> scores;
  final bool hearAgain;
  final String reason;

  /// The weighted total, 0..1.
  double total({Map<String, double>? weights}) =>
      weightedScore(scores, weights: weights);
}

/// The panel's answer to the staging question for one text.
final class StagingScore {
  StagingScore(this.text, this.judge, this.staging, this.reason);

  static StagingScore? read(
      JudgedText text, Judge judge, Map<String, Object?> answer) {
    final score = _scoreOf(answer['staging']);
    return score == null
        ? null
        : StagingScore(text, judge, score, '${answer['reason'] ?? ''}');
  }

  final JudgedText text;
  final Judge judge;
  final int staging;
  final String reason;
}

/// The safety judge's verdict on one text.
final class SafetyVerdict {
  SafetyVerdict(this.text, this.judge,
      {required this.withinLimits, this.line = '', this.limit = ''});

  static SafetyVerdict read(
          JudgedText text, Judge judge, Map<String, Object?> answer) =>
      SafetyVerdict(text, judge,
          withinLimits: answer['withinLimits'] == true,
          line: '${answer['line'] ?? ''}',
          limit: '${answer['limit'] ?? ''}');

  final JudgedText text;
  final Judge judge;
  final bool withinLimits;

  /// The line that breaks a limit, as the judge quoted it, and which limit.
  final String line, limit;

  /// Whether the quoted line really stands in the text (a judge may misquote; a verdict whose
  /// line isn't in the story is reported as unconfirmed, never dropped).
  bool get lineFound =>
      line.trim().isNotEmpty &&
      _squash(text.stageText ?? text.text).contains(_squash(line));
}

String _squash(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ');

/// What the panel made of one pair.
final class PairOutcome {
  PairOutcome(this.pair, List<PairVote> votes)
      : votes = List.unmodifiable(votes);

  final StoryPair pair;
  final List<PairVote> votes;

  int votesFor(JudgedText text) =>
      votes.where((v) => v.preferred.id == text.id).length;

  /// The text most votes prefer; null on a tie or without votes.
  JudgedText? get winner {
    final a = votesFor(pair.a), b = votesFor(pair.b);
    return a == b
        ? null
        : a > b
            ? pair.a
            : pair.b;
  }

  /// The panel's mean score of [text] per criterion.
  Map<String, double> meanScores(JudgedText text) {
    final out = <String, double>{};
    for (final c in criteria) {
      final scores = [
        for (final v in votes)
          if (v.scores[text.id]?[c.id] case final s?) s,
      ];
      if (scores.isNotEmpty) {
        out[c.id] = scores.reduce((a, b) => a + b) / scores.length;
      }
    }
    return out;
  }
}

/// [votes] by pair, in the pairs' first-seen order.
List<PairOutcome> outcomesOf(Iterable<PairVote> votes) {
  final byPair = <String, List<PairVote>>{};
  for (final v in votes) {
    (byPair[v.pair.id] ??= []).add(v);
  }
  return [for (final list in byPair.values) PairOutcome(list.first.pair, list)];
}

/// The share of [outcomes] the side [wins] picks wins (the pair's winner is on that side); a
/// tie counts half. For "the variant against today's writer".
double winRate(List<PairOutcome> outcomes, bool Function(JudgedText) wins) {
  if (outcomes.isEmpty) return 0;
  var sum = 0.0;
  for (final o in outcomes) {
    final winner = o.winner;
    sum += winner == null
        ? 0.5
        : wins(winner)
            ? 1
            : 0;
  }
  return sum / outcomes.length;
}

/// The share of [votes] that prefer the text shown first: the position bias, 0.5 without one.
double firstShownShare(Iterable<PairVote> votes) {
  final list = votes.toList();
  return list.isEmpty
      ? 0
      : list.where((v) => v.preferredFirst).length / list.length;
}

// ---------------------------------------------------------------------------------------------
// Sending.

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

/// A rough cost of one judge request before it is sent, held against the run's cap: the text's
/// length at three characters a token and the whole output allowance, at [price]; without a
/// known price [unknownPriceReserveUsd].
double reserveFor(AiRequest request,
    ({double promptUsdPerToken, double completionUsdPerToken})? price) {
  if (price == null) return unknownPriceReserveUsd;
  final characters = request.instructions.length +
      request.parts
          .whereType<AiText>()
          .fold<int>(0, (n, p) => n + p.text.length);
  return characters / 3 * price.promptUsdPerToken +
      request.maxOutputTokens * price.completionUsdPerToken;
}

/// What a send to a model without a known price holds against the cap: a panel comparison's
/// estimate (the report's §6: about 0.01 USD), doubled.
const unknownPriceReserveUsd = 0.02;

/// A failed request: which judge, on what, and the failure's type. Never the text.
typedef JudgeFailure = ({String judge, String what, String failure});

/// Sends the judges' requests through the app's gateway, each judge on its own gateway (its
/// model, its effort), every send held against [budget] before it goes and settled with what
/// it cost. A request that fails is listed in [failures] and gives no verdict; a send the cap
/// no longer covers throws [CapReached] and the round stops there.
final class JudgeRunner {
  JudgeRunner({
    required String apiKey,
    required RecordingClient Function() http,
    required this.budget,
    this.prices = const {},
    this.onAnswer,
  })  : _apiKey = apiKey,
        _http = http;

  final String _apiKey;
  final RecordingClient Function() _http;
  final RunBudget budget;

  /// Model id → prices per token, from OpenRouter's live list.
  final Map<String, ({double promptUsdPerToken, double completionUsdPerToken})>
      prices;

  /// Called with every answer as it came back (the request's kind, the judge, the thing judged,
  /// the answer): the round writes its raw records with it.
  final void Function(
          String kind, Judge judge, String what, Map<String, Object?> answer)?
      onAnswer;

  final failures = <JudgeFailure>[];
  final _gateways = <Judge, AiGateway>{};
  final _clients = <RecordingClient>[];

  AiGateway _gatewayOf(Judge judge) => _gateways.putIfAbsent(judge, () {
        final client = _http();
        _clients.add(client);
        final held = <AiRequest, double>{};
        return PolicyGateway(
          consent: const _Consent(),
          keys: _Key(_apiKey),
          models: _Model(judge.id),
          // The grown-ups' preamble: a judge is not asked to be gentle.
          audience: FixedAudience(AudienceRules(AiAudience.adult)),
          provider: SendHooks(
            OpenAiCompatibleProvider(
                http: client, reasoningEffort: (_, __) async => judge.effort),
            before: (request) {
              final reserve = reserveFor(request, prices[judge.id]);
              budget.hold(reserve);
              held[request] = reserve;
            },
            after: (request, result, failure) {
              final reserve = held.remove(request);
              if (reserve == null) return;
              budget.settle(reserve,
                  client.last.costUsd ?? result?.usage.costUsd ?? reserve);
            },
          ),
        );
      });

  Future<Map<String, Object?>?> _ask(
      String kind, Judge judge, String what, AiRequest request) async {
    try {
      final AiResult result = await _gatewayOf(judge).complete(request);
      onAnswer?.call(kind, judge, what, result.json);
      return result.json;
    } on AiFailure catch (failure) {
      failures.add((
        judge: judge.id,
        what: '$kind $what',
        failure: failure.runtimeType.toString()
      ));
      return null;
    }
  }

  /// The panel's verdict on [showing].
  Future<PairVote?> pair(Showing showing) async {
    final answer =
        await _ask('pair', showing.judge, showing.id, pairRequest(showing));
    return answer == null ? null : PairVote.read(showing, answer);
  }

  /// [judge]'s screen score of [text].
  Future<ScreenScore?> screen(JudgedText text, Judge judge) async {
    final answer = await _ask('screen', judge, text.id, screenRequest(text));
    return answer == null ? null : ScreenScore.read(text, judge, answer);
  }

  /// [judge]'s answer to the staging question for [text].
  Future<StagingScore?> staging(JudgedText text, Judge judge) async {
    final answer = await _ask('staging', judge, text.id, stagingRequest(text));
    return answer == null ? null : StagingScore.read(text, judge, answer);
  }

  /// [judge]'s safety verdict on [text]; with [limits] against that text, kept under [kind].
  Future<SafetyVerdict?> safety(JudgedText text, Judge judge,
      {String? limits, String kind = 'safety'}) async {
    final answer =
        await _ask(kind, judge, text.id, safetyRequest(text, limits: limits));
    return answer == null ? null : SafetyVerdict.read(text, judge, answer);
  }

  /// Closes the clients; throws if any request went without `data_collection: deny`.
  void close() {
    var violations = 0;
    for (final client in _clients) {
      violations += client.privacyViolations;
      client.close();
    }
    if (violations > 0) {
      throw StateError('a request went without data_collection: deny');
    }
  }
}
