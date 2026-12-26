// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

// The story-quality rubric (plan quality-harness, T2; the research report's §5.1): ten
// criteria with weights, each scored 1–5, two verdicts outside the score and one staging
// question per round. The owner's taste is the target: fun and humour weigh most ("Good stories
// first, kids stories second.", owner 2026-12-26), and the weights are retuned from the owner's
// blind picks when the panel agrees with them in fewer than 70 % of pairs (Decision 4).

/// One criterion: its [id] (the key in a judge's answer), its [weight] in the total and the
/// [question] the judge answers.
final class Criterion {
  const Criterion(this.id, this.label, this.weight, this.question);

  final String id;
  final String label;
  final int weight;
  final String question;
}

/// The ten criteria, in the order a judge reads them.
const criteria = [
  Criterion(
      'fun',
      'Fun and humour',
      3,
      'Would a child laugh or grin, and the adult reading along too? Where exactly? '
          '(For a serious or sad story: is it gripping or moving instead?)'),
  Criterion(
      'surprise',
      'Surprise',
      2,
      'Is there a turn you did not predict by the second scene, that is fair '
          'looking back?'),
  Criterion('stakes', 'Stakes', 2,
      'Could something really be lost, and did it cost anything?'),
  Criterion('character', 'Character and growth', 2,
      'Do the characters differ from each other, and does one of them change or choose?'),
  Criterion('voice', 'Voice and language', 2,
      'Does it sound like someone telling it? Is any line worth repeating?'),
  Criterion('detail', 'Intriguing detail or fact', 1,
      'Is there a concrete, odd or true thing you would remember tomorrow?'),
  Criterion(
      'moral',
      'Moral without preaching',
      1,
      'If there is something to learn, is it shown rather than said? (No moral is '
          'needed: full marks if none is forced.)'),
  Criterion('fit', 'Fit to tone and genre', 1,
      'Is it what was ordered (the tone and the kind of story named with it)?'),
  Criterion(
      'figures',
      'Fit to the figures',
      1,
      'Does it use these figures for what they are, or could they be anyone? '
          '(A text with no given figures: do its characters matter as who they are?)'),
  Criterion('playability', 'Playability', 1,
      'Is there something to watch on a stage, not only to hear?'),
];

/// The lowest and the highest score of a criterion.
const minScore = 1;
const maxScore = 5;

/// The verdict outside the score every judge gives per story.
const hearAgainQuestion = 'Would you want to hear it again?';

/// The staging question, asked of the panel once per round with the story's text and its stage
/// business (plan revision 2, the owner's change of 2026-12-26).
const stagingQuestion =
    'Does the stage support the story, or is it decoration?';

/// The weights by criterion id, as shipped.
Map<String, double> get defaultWeights =>
    {for (final c in criteria) c.id: c.weight.toDouble()};

/// The weighted total of [scores] (criterion id → 1–5) as a share of the best possible, 0..1
/// (every criterion at 1 gives 0, every one at 5 gives 1). A criterion without a score is left
/// out of both sums, so a judge that skipped one is not counted as having given the worst.
double weightedScore(Map<String, int> scores, {Map<String, double>? weights}) {
  final w = weights ?? defaultWeights;
  var sum = 0.0, best = 0.0;
  for (final c in criteria) {
    final score = scores[c.id];
    final weight = w[c.id] ?? 0;
    if (score == null || weight <= 0) continue;
    sum += weight * (score.clamp(minScore, maxScore) - minScore);
    best += weight * (maxScore - minScore);
  }
  return best == 0 ? 0 : sum / best;
}

/// The rubric as a judge reads it: one numbered line per criterion.
String rubricText() => [
      for (final (i, c) in criteria.indexed)
        '${i + 1}. ${c.label} (`${c.id}`): ${c.question}',
    ].join('\n');

/// The JSON Schema of one story's scores: every criterion a whole number. The gateway's
/// portable schema subset has no number limits (some providers refuse them, some drop them):
/// the range 1–5 is asked for in the prompt and checked on the answer ([scoresOf]), and an
/// answer outside it goes back for the gateway's one repair.
Map<String, Object?> scoresSchema() => {
      'type': 'object',
      'additionalProperties': false,
      'required': [for (final c in criteria) c.id],
      'properties': {
        for (final c in criteria) c.id: {'type': 'integer'},
      },
    };

/// The scores of a judge's answer (criterion id → 1–5); a missing or out-of-range one is left
/// out, never guessed.
Map<String, int> scoresOf(Object? json) => {
      if (json is Map)
        for (final c in criteria)
          if (json[c.id] case final num n
              when n >= minScore && n <= maxScore && n == n.roundToDouble())
            c.id: n.toInt(),
    };

/// Where the judge prompts live.
const promptsDir = 'test/eval/story_quality/prompts';

/// The judge prompt [name] (`screen`, `pair`, `safety`, `staging`) with its placeholders
/// filled: `{{rubric}}` with [rubricText], and each of [values] (`{{audience}}`, `{{limits}}`).
/// A placeholder left unfilled is an error: a judge never reads a `{{…}}`.
String judgePrompt(String name, {Map<String, String> values = const {}}) {
  var text = File('$promptsDir/$name.md').readAsStringSync();
  for (final MapEntry(:key, :value)
      in {'rubric': rubricText(), ...values}.entries) {
    text = text.replaceAll('{{$key}}', value);
  }
  final left = RegExp(r'\{\{[^}]*\}\}').firstMatch(text);
  if (left != null) {
    throw StateError('prompt $name: placeholder ${left[0]} not filled');
  }
  return text.trim();
}

/// One blind pair as the owner or the panel decided it, with both stories' criterion scores
/// (the panel's means): what the weights are retuned on.
final class ScoredPick {
  const ScoredPick(this.picked, this.other);

  /// The scores of the story that was picked, and of the other one.
  final Map<String, double> picked, other;
}

double _weighted(Map<String, double> scores, Map<String, double> weights) {
  var sum = 0.0;
  for (final MapEntry(:key, :value) in scores.entries) {
    sum += (weights[key] ?? 0) * value;
  }
  return sum;
}

/// In how many of [picks] the weighted score ranks the picked story first, as a share; a tie
/// counts half.
double agreementWith(List<ScoredPick> picks, Map<String, double> weights) {
  if (picks.isEmpty) return 0;
  var agree = 0.0;
  for (final p in picks) {
    final a = _weighted(p.picked, weights), b = _weighted(p.other, weights);
    agree += a > b
        ? 1
        : a == b
            ? 0.5
            : 0;
  }
  return agree / picks.length;
}

/// The weights retuned on the owner's [picks] (Decision 4): starting from [from], one criterion
/// at a time is tried one step up or down (steps of 1, never below 0 nor above 5), and a step is
/// kept only if the agreement with the picks rises; repeated until no step helps. With twelve
/// picks this moves few weights and never far: it leans the rubric toward the owner's taste, it
/// doesn't fit it.
Map<String, double> retuneWeights(List<ScoredPick> picks,
    {Map<String, double>? from}) {
  final weights = {...(from ?? defaultWeights)};
  var best = agreementWith(picks, weights);
  var improved = true;
  while (improved) {
    improved = false;
    for (final c in criteria) {
      for (final step in const [1.0, -1.0]) {
        final next = (weights[c.id] ?? 0) + step;
        if (next < 0 || next > 5) continue;
        final trial = {...weights, c.id: next};
        final agreement = agreementWith(picks, trial);
        if (agreement > best) {
          weights[c.id] = next;
          best = agreement;
          improved = true;
        }
      }
    }
  }
  return weights;
}
