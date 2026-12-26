// SPDX-License-Identifier: AGPL-3.0-or-later

import 'judges.dart';
import 'story_text.dart';

// The known-groups check (plan quality-harness, T2; the research report's §5.2): before a
// judge's verdicts are trusted, it must tell known groups apart. It is shown references
// (public-domain pieces of lasting quality) against deliberately dull controls and against
// today's stories, blind and length-matched; a judge that cannot tell Ringelnatz from "Alle
// kommen zum Fest, und der Hund ist sehr glücklich" is replaced, and the report says so.

/// A judge is trusted when it prefers the reference to the dull control in at least this share
/// of pairs …
const minOverControls = 0.90;

/// … and to today's story in at least this share.
const minOverStories = 0.70;

/// Fewer pairs than this of either kind can't show either share: the judge is not trusted yet.
const minPairsPerGroup = 5;

/// How one judge did on the known groups.
final class JudgeTrust {
  JudgeTrust(this.judge,
      {required this.overControls,
      required this.controlPairs,
      required this.overStories,
      required this.storyPairs});

  final Judge judge;

  /// Votes that preferred the reference, and votes cast, against controls and against today's
  /// stories.
  final int overControls, controlPairs, overStories, storyPairs;

  double get controlShare =>
      controlPairs == 0 ? 0 : overControls / controlPairs;
  double get storyShare => storyPairs == 0 ? 0 : overStories / storyPairs;

  /// Whether enough pairs were judged to say anything.
  bool get measured =>
      controlPairs >= minPairsPerGroup && storyPairs >= minPairsPerGroup;

  bool get trusted =>
      measured &&
      controlShare >= minOverControls &&
      storyShare >= minOverStories;

  /// One line for the report.
  String get line => '${judge.id}: reference over control $overControls of '
      '$controlPairs, over today\'s story $overStories of $storyPairs: '
      '${trusted ? 'trusted' : measured ? 'not trusted' : 'too few pairs'}';
}

/// Each judge's trust from its [votes] on pairs of a reference and a control or a story (any
/// other pair is ignored). With [withoutRecognised], votes where the judge said it recognised
/// a text are left out: the report shows both, since a judge that knows Grimm may rate the
/// name (Decision 8).
List<JudgeTrust> knownGroups(Iterable<PairVote> votes,
    {bool withoutRecognised = false}) {
  final byJudge = <Judge, List<PairVote>>{};
  for (final v in votes) {
    (byJudge[v.judge] ??= []).add(v);
  }
  return [
    for (final MapEntry(key: judge, value: list) in byJudge.entries)
      () {
        var overControls = 0, controls = 0, overStories = 0, stories = 0;
        for (final v in list) {
          if (withoutRecognised && v.anyKnown) continue;
          final groups = {v.pair.a.group, v.pair.b.group};
          if (!groups.contains(TextGroup.reference) || groups.length != 2) {
            continue;
          }
          final forReference = v.preferred.group == TextGroup.reference;
          if (groups.contains(TextGroup.control)) {
            controls++;
            if (forReference) overControls++;
          } else if (groups.contains(TextGroup.story)) {
            stories++;
            if (forReference) overStories++;
          }
        }
        return JudgeTrust(judge,
            overControls: overControls,
            controlPairs: controls,
            overStories: overStories,
            storyPairs: stories);
      }(),
  ];
}

/// Each screen judge's trust from its [scores]: over every reference and every control (and
/// every reference and every story) it scored, how often the reference's weighted total is the
/// higher one (a tie counts for neither side).
List<JudgeTrust> knownGroupsOfScreen(Iterable<ScreenScore> scores,
    {Map<String, double>? weights}) {
  final byJudge = <Judge, List<ScreenScore>>{};
  for (final s in scores) {
    (byJudge[s.judge] ??= []).add(s);
  }
  return [
    for (final MapEntry(key: judge, value: list) in byJudge.entries)
      () {
        List<double> totals(TextGroup group) => [
              for (final s in list)
                if (s.text.group == group) s.total(weights: weights),
            ];
        final references = totals(TextGroup.reference);
        (int, int) over(List<double> others) {
          var higher = 0, decided = 0;
          for (final r in references) {
            for (final o in others) {
              if (r == o) continue;
              decided++;
              if (r > o) higher++;
            }
          }
          return (higher, decided);
        }

        final controls = over(totals(TextGroup.control));
        final stories = over(totals(TextGroup.story));
        return JudgeTrust(judge,
            overControls: controls.$1,
            controlPairs: controls.$2,
            overStories: stories.$1,
            storyPairs: stories.$2);
      }(),
  ];
}

/// [judges] with every judge on [seat] that [trust] doesn't trust (a judge without an entry
/// gave no verdict at all and is not trusted either) replaced by the seat's next substitute, and a note for the report per such judge: replaced by whom, or that no
/// substitute was left (the judge then stays, and its verdicts are reported apart). A
/// substitute must pass the check itself before it is trusted: the caller runs the known groups
/// again for it.
({JudgeSet judges, List<String> notes}) replaceUntrusted(
    JudgeSet judges, List<JudgeTrust> trust, Seat seat) {
  var next = judges;
  final notes = <String>[];
  final byJudge = {for (final t in trust) t.judge: t};
  final seated = switch (seat) {
    Seat.screen => judges.screen,
    Seat.panel => judges.panel,
    Seat.safety => [judges.safety],
  };
  for (final judge in seated) {
    final t = byJudge[judge];
    if (t != null && t.trusted) continue;
    final line =
        t?.line ?? '${judge.id}: no verdict on the known groups: not trusted';
    final swapped = next.replacing(judge, seat);
    if (swapped == null) {
      notes.add('$line; no substitute left, its verdicts are reported apart');
      continue;
    }
    notes.add('$line; replaced by ${swapped.by.id}');
    next = swapped.judges;
  }
  return (judges: next, notes: notes);
}
