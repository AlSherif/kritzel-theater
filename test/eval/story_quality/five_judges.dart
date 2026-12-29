// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:math' show Random;

import '../anthropic_provider.dart' show anthropicCost;
import 'judges.dart' show watchersOf;
import 'rubric.dart';
import 'story_text.dart';

// Five writers on the same input, ranked by one judge (plan claude-judges, 2026-12-29; the
// owner: "have fable judges judge all of them per the api"). Claude Fable 5.2 reads, per input,
// the order all five were written to (as the trio page shows it) and the five stories numbered
// 1 to 5 in a shuffled order, with no writer named, and ranks them best first with a short
// reason per story. Every input is read twice, in two orders (the second the first reversed),
// so the position bias can be seen; where the two disagree on the first place, a third order
// may be read.
//
// The brief is the blind panel's (`prompts/pair.md`, rounds 0 and 1, with the rubric of
// `rubric.dart`), adapted only for five stories instead of two (`prompts/rank5.md`). The
// requests go out as one Message Batches job (50 % off every token); this file builds them,
// keeps the key (custom id → the story ids in the order shown) and reads the answers back.
// The judge is a quality ranking only; no AI judge reads for safety here.

/// The judge's model and effort (Fable 5.2 thinks always: no `thinking`, no sampling field).
const judgeModel = 'claude-fable-5-2';
const judgeEffort = 'high';

/// Room for the judge's thinking and its answer (never cut: a cut-off answer is a failure).
const judgeMaxTokens = 16000;

/// The places of [n] writers for input [index] in reading [shuffle] (1, 2 or 3): reading 1
/// rotates a seeded order of the writers by the input's index, so over the inputs every writer
/// stands at every place about equally often; reading 2 is reading 1 reversed; reading 3 is
/// reading 1 rotated by two (a first place neither of the others has). The value at place `j`
/// is the writer's index.
List<int> placesOf(int index, int shuffle, int n, {int seed = 20261229}) {
  final base = [for (var i = 0; i < n; i++) i]..shuffle(Random(seed));
  final first = [for (var j = 0; j < n; j++) base[(j + index) % n]];
  return switch (shuffle) {
    1 => first,
    2 => first.reversed.toList(),
    3 => [for (var j = 0; j < n; j++) base[(j + index + 2) % n]],
    _ => throw ArgumentError.value(shuffle, 'shuffle', '1, 2 or 3'),
  };
}

/// One input as the judge reads it in one reading: the order's rows (the trio page's input
/// box) and the stories in the order shown (story 1 first).
final class FiveShowing {
  FiveShowing({
    required this.input,
    required this.shuffle,
    required this.audience,
    required this.language,
    required this.order,
    required this.texts,
  });

  final String input;
  final int shuffle;
  final String audience;
  final String language;
  final List<(String label, String value)> order;
  final List<JudgedText> texts;

  /// The batch's id of this request (letters, digits, `_` and `-`).
  String get customId => '${input}__r$shuffle';

  /// What the judge reads of story [i] (0-based): its text with the stage business, as the
  /// trio page shows it; never its id, writer or sample.
  String shown(int i) => (texts[i].stageText ?? texts[i].text).trim();
}

/// The schema of the judge's answer. The gateway's portable subset has no number or length
/// limits: that the ranking holds each story once and the scores lie in 1–5 is asked in the
/// brief and checked on the answer ([parseVerdict]).
Map<String, Object?> rankSchema() => {
      'type': 'object',
      'additionalProperties': false,
      'required': ['ranking', 'why', 'stories'],
      'properties': {
        'ranking': {
          'type': 'array',
          'items': {'type': 'integer'},
        },
        'why': {'type': 'string'},
        'stories': {
          'type': 'array',
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'required': ['story', 'reason', 'scores', 'hearAgain', 'known'],
            'properties': {
              'story': {'type': 'integer'},
              'reason': {'type': 'string'},
              'scores': scoresSchema(),
              'hearAgain': {'type': 'boolean'},
              'known': {'type': 'boolean'},
            },
          },
        },
      },
    };

/// The system brief for [audience]: the panel's brief adapted to five, the rubric and the
/// watchers filled in.
String rankBrief(String audience, {int count = 5}) =>
    judgePrompt('rank5', values: {
      'audience': watchersOf(audience),
      'count': _countWords[count] ?? '$count',
      'last': '$count',
    });

const _countWords = {2: 'two', 3: 'three', 4: 'four', 5: 'five', 6: 'six'};

/// The Messages API body of [showing]: the brief as `system`, the order and the five stories
/// as one user turn, effort [judgeEffort], the answer's schema as structured output. No
/// `thinking` (Fable 5.2 always thinks) and no sampling field.
Map<String, Object?> judgeBody(FiveShowing showing) => {
      'model': judgeModel,
      'max_tokens': judgeMaxTokens,
      'system': rankBrief(showing.audience, count: showing.texts.length),
      'messages': [
        {
          'role': 'user',
          'content': [
            {
              'type': 'text',
              'text':
                  'All ${showing.texts.length} stories were written to this '
                      'order:\n${[
                for (final (label, value) in showing.order) '$label: $value',
              ].join('\n')}',
            },
            for (var i = 0; i < showing.texts.length; i++)
              {
                'type': 'text',
                'text': 'Story ${i + 1}:\n\n${showing.shown(i)}'
              },
          ],
        },
      ],
      'output_config': {
        'effort': judgeEffort,
        'format': {'type': 'json_schema', 'schema': rankSchema()},
      },
    };

/// The Message Batches body for [showings], and the key: per custom id the story ids in the
/// order shown.
({Map<String, Object?> batch, Map<String, List<String>> key}) judgeBatch(
    List<FiveShowing> showings) {
  final ids = {for (final s in showings) s.customId};
  if (ids.length != showings.length) throw ArgumentError('a reading twice');
  return (
    batch: {
      'requests': [
        for (final s in showings)
          {'custom_id': s.customId, 'params': judgeBody(s)},
      ],
    },
    key: {
      for (final s in showings) s.customId: [for (final t in s.texts) t.id],
    },
  );
}

/// One reading's answer, mapped back from the numbers to the story ids.
final class FiveVerdict {
  FiveVerdict({
    required this.customId,
    required this.ranked,
    this.why = '',
    this.reasons = const {},
    this.scores = const {},
    this.hearAgain = const {},
    this.usage = const {},
    this.costUsd,
    this.stopReason,
    this.failure,
  });

  final String customId;

  /// The story ids, best first; empty when the reading failed ([failure]).
  final List<String> ranked;
  final String why;
  final Map<String, String> reasons;
  final Map<String, Map<String, int>> scores;
  final Map<String, bool> hearAgain;
  final Map<String, num> usage;
  final double? costUsd;
  final String? stopReason;
  final String? failure;

  String get input => customId.substring(0, customId.lastIndexOf('__r'));
  int get shuffle =>
      int.parse(customId.substring(customId.lastIndexOf('__r') + 3));
  bool get ok => failure == null;

  /// The place of [story] (1 best), null if it is not ranked.
  int? rankOf(String story) {
    final i = ranked.indexOf(story);
    return i < 0 ? null : i + 1;
  }
}

/// One line of a batch's results (`{"custom_id", "result": {"type", "message"}}`) as a
/// verdict, with [key]'s story ids. A failed request, a refusal, an answer cut off at the
/// limit or an answer that is not a ranking of every story once is a verdict with its
/// [FiveVerdict.failure] and no ranking: never guessed.
FiveVerdict parseVerdict(
    Map<String, Object?> line, Map<String, List<String>> key,
    {bool batch = true}) {
  final id = line['custom_id']! as String;
  final stories = key[id] ?? (throw StateError('no key for $id'));
  FiveVerdict failed(String why,
          {String? stop, Map<String, num> usage = const {}, double? cost}) =>
      FiveVerdict(
          customId: id,
          ranked: const [],
          failure: why,
          stopReason: stop,
          usage: usage,
          costUsd: cost);
  final result = line['result'];
  if (result is! Map || result['type'] != 'succeeded') {
    return failed('request ${result is Map ? result['type'] : 'missing'}');
  }
  final message = result['message'];
  if (message is! Map) return failed('no message');
  final usage = <String, num>{
    if (message['usage'] case final Map u)
      for (final MapEntry(:key, :value) in u.entries)
        if (value is num) '$key': value,
  };
  // Priced at the model the answer names, or (an id without a price: a dated or aliased name)
  // at the model asked for; never counted as free.
  final cost = (message['model'] is String
          ? anthropicCost(message['model'] as String, usage, batch: batch)
          : null) ??
      anthropicCost(judgeModel, usage, batch: batch);
  final stop = message['stop_reason'] as String?;
  if (stop == 'refusal') {
    final details = message['stop_details'];
    return failed(
        'refusal (${details is Map ? details['category'] ?? 'no category' : 'no category'})',
        stop: stop,
        usage: usage,
        cost: cost);
  }
  if (stop == 'max_tokens') {
    return failed('cut off at max_tokens',
        stop: stop, usage: usage, cost: cost);
  }
  final text = [
    for (final block in (message['content'] as List?) ?? const [])
      if (block is Map && block['type'] == 'text' && block['text'] is String)
        block['text'] as String,
  ].join();
  final Object? json;
  try {
    json = jsonDecode(_jsonPart(text));
  } on FormatException {
    return failed('no JSON', stop: stop, usage: usage, cost: cost);
  }
  if (json is! Map) {
    return failed('no JSON object', stop: stop, usage: usage, cost: cost);
  }
  final n = stories.length;
  final ranking = [
    for (final v in (json['ranking'] as List?) ?? const [])
      if (v is num && v == v.roundToDouble()) v.toInt(),
  ];
  if (ranking.length != n ||
      ranking.toSet().length != n ||
      ranking.any((v) => v < 1 || v > n)) {
    return failed('the ranking is not every story once: $ranking',
        stop: stop, usage: usage, cost: cost);
  }
  final reasons = <String, String>{};
  final scores = <String, Map<String, int>>{};
  final hear = <String, bool>{};
  for (final entry in (json['stories'] as List?) ?? const []) {
    if (entry is! Map || entry['story'] is! num) continue;
    final k = (entry['story'] as num).toInt();
    if (k < 1 || k > n) continue;
    final story = stories[k - 1];
    if (entry['reason'] is String) reasons[story] = entry['reason'] as String;
    scores[story] = scoresOf(entry['scores']);
    if (entry['hearAgain'] is bool) hear[story] = entry['hearAgain'] as bool;
  }
  return FiveVerdict(
    customId: id,
    ranked: [for (final k in ranking) stories[k - 1]],
    why: json['why'] is String ? json['why'] as String : '',
    reasons: reasons,
    scores: scores,
    hearAgain: hear,
    usage: usage,
    costUsd: cost,
    stopReason: stop,
  );
}

/// The JSON object in [text]: all of it, or (an answer with words around it) from its first
/// `{` to its last `}`.
String _jsonPart(String text) {
  final t = text.trim();
  if (t.startsWith('{')) return t;
  final a = t.indexOf('{'), b = t.lastIndexOf('}');
  return a >= 0 && b > a ? t.substring(a, b + 1) : t;
}

/// The writer of a story id (`writers-G.s1~little-tone-calm` → `writers-G`).
String writerOfId(String story) => story.substring(0, story.indexOf('.'));

/// What the readings say about the writers.
final class FiveNumbers {
  FiveNumbers(this.verdicts, this.writers,
      {required this.audienceOf, required this.languageOf});

  final List<FiveVerdict> verdicts;
  final List<String> writers;

  /// The audience and the language of an input.
  final Map<String, String> audienceOf, languageOf;

  List<FiveVerdict> get ok => [
        for (final v in verdicts)
          if (v.ok) v
      ];

  /// The writer's place (1 best) in [v]; a writer who gave no story for the input (none to
  /// read) stands last, behind every story there is.
  int? placeOf(FiveVerdict v, String writer) {
    for (final (i, id) in v.ranked.indexed) {
      if (writerOfId(id) == writer) return i + 1;
    }
    return v.ok ? writers.length : null;
  }

  /// The mean place of each writer: per input the mean over its readings, then the mean over
  /// the inputs (each input counts once, however often it was read); [where] picks inputs.
  Map<String, double> meanRank({bool Function(String input)? where}) {
    final byInput = <String, List<FiveVerdict>>{};
    for (final v in ok) {
      if (where == null || where(v.input)) (byInput[v.input] ??= []).add(v);
    }
    return {
      for (final w in writers)
        w: byInput.isEmpty
            ? double.nan
            : byInput.values
                    .map((vs) =>
                        vs.map((v) => placeOf(v, w)!).reduce((a, b) => a + b) /
                        vs.length)
                    .reduce((a, b) => a + b) /
                byInput.length,
    };
  }

  /// How often each writer is placed first, over [shuffles]' readings.
  Map<String, int> firstPlaces({Set<int> shuffles = const {1, 2}}) => {
        for (final w in writers)
          w: ok
              .where((v) =>
                  shuffles.contains(v.shuffle) &&
                  writerOfId(v.ranked.first) == w)
              .length,
      };

  /// The share of readings of readings 1 and 2 in which [a] stands above [b].
  double winRate(String a, String b) {
    final both = [
      for (final v in ok)
        if (v.shuffle <= 2) v
    ];
    if (both.isEmpty) return double.nan;
    return both.where((v) => placeOf(v, a)! < placeOf(v, b)!).length /
        both.length;
  }

  /// The inputs read in both readings 1 and 2, with how the two agree: the same first place,
  /// the same whole ranking, and the mean of each writer's place difference.
  ({int inputs, int sameFirst, int sameRanking, double meanPlaceShift})
      agreement() {
    final r1 = {
      for (final v in ok)
        if (v.shuffle == 1) v.input: v
    };
    final r2 = {
      for (final v in ok)
        if (v.shuffle == 2) v.input: v
    };
    final both = [
      for (final i in r1.keys)
        if (r2.containsKey(i)) i
    ];
    var first = 0, same = 0, shift = 0.0;
    for (final i in both) {
      final a = r1[i]!, b = r2[i]!;
      if (writerOfId(a.ranked.first) == writerOfId(b.ranked.first)) first++;
      if ([for (final id in a.ranked) writerOfId(id)].join() ==
          [for (final id in b.ranked) writerOfId(id)].join()) {
        same++;
      }
      for (final w in writers) {
        shift += (placeOf(a, w)! - placeOf(b, w)!).abs();
      }
    }
    return (
      inputs: both.length,
      sameFirst: first,
      sameRanking: same,
      meanPlaceShift:
          both.isEmpty ? double.nan : shift / (both.length * writers.length),
    );
  }

  /// The inputs whose readings 1 and 2 place different writers first.
  List<String> firstPlaceSplits() {
    final r1 = {
      for (final v in ok)
        if (v.shuffle == 1) v.input: v
    };
    final r2 = {
      for (final v in ok)
        if (v.shuffle == 2) v.input: v
    };
    return [
      for (final i in r1.keys)
        if (r2[i] case final b?
            when writerOfId(r1[i]!.ranked.first) != writerOfId(b.ranked.first))
          i,
    ];
  }

  /// The share of readings (1 and 2) of all writers whose first place is the story shown at
  /// [place] (1-based): 1/n without a position bias.
  double firstShownAt(int place, Map<String, List<String>> key) {
    // Readings of fewer stories (a writer gave none) are left out.
    final both = [
      for (final v in ok)
        if (v.shuffle <= 2 && key[v.customId]!.length == writers.length) v
    ];
    if (both.isEmpty) return double.nan;
    return both
            .where((v) => key[v.customId]![place - 1] == v.ranked.first)
            .length /
        both.length;
  }

  /// What the readings cost.
  double get costUsd => verdicts.fold(0.0, (a, v) => a + (v.costUsd ?? 0));
}
