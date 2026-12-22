// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes_model.dart';

// What the AI asked for in a live check (plan ai-wishes-and-test-stories, Design 10): every
// later live check's evaluation section has a "What the AI asked for" table made here, from
// each job's `asked` (the writer's filtered wishes) or, for the round files written before the
// app counted wishes, from their `needs`. These are local reports about the evals' own test
// prompts, so a word may stand here that the app's privacy filter would keep without its name.

/// The model of a job key: `model|prompt|flow` (the story eval) gives its model, `test-<model>-…`
/// (the test pack) its model's short name; otherwise empty.
String modelOfJob(String job) {
  if (job.contains('|')) return job.split('|').first;
  final parts = job.split('-');
  return parts.length > 1 && parts.first == 'test' ? parts[1] : '';
}

/// The wishes of [byJob] (each job's distinct wishes) as a Markdown table: kind, word (a wish
/// without one as "(no name)"), in how many stories, by which models; the most asked first.
String wishesTable(Map<String, List<AiWish>> byJob,
    {String Function(String job) modelOf = modelOfJob}) {
  final stories = <AiWish, int>{};
  final models = <AiWish, Set<String>>{};
  for (final MapEntry(key: job, value: asked) in byJob.entries) {
    for (final wish in asked.toSet()) {
      stories[wish] = (stories[wish] ?? 0) + 1;
      final model = modelOf(job);
      (models[wish] ??= {}).addAll([if (model.isNotEmpty) model]);
    }
  }
  final rows = AiWishes([
    for (final MapEntry(key: w, value: n) in stories.entries)
      AiWishCount(w.kind, w.word, n),
  ]).rows;
  final out = StringBuffer()
    ..writeln('| Kind | Word | Stories | Models |')
    ..writeln('| --- | --- | ---: | --- |');
  for (final row in rows) {
    final wish = AiWish(row.kind, row.word);
    final word = row.word == null ? '(no name)' : '`${row.word}`';
    out.writeln('| ${row.kind.name} | $word | ${row.count} | '
        '${(models[wish]!.toList()..sort()).join(', ')} |');
  }
  if (rows.isEmpty) out.writeln('| (none) | | 0 | |');
  out.writeln();
  out.writeln(
      '${byJob.length} stories. Words as the AI wrote them (a local report on the '
      'evals\' test prompts); the app\'s own list keeps a word only when it passes the privacy '
      'filter (ADR-0029).');
  return out.toString();
}

final _named = RegExp(
    r'^a (transition word|change|pace|colour|edge|time strength|wash region|wash motion|blend|particle shape|particle source) "(.*)"$');
final _olderTransition = RegExp(r'^a transition "(.*)" \(a fade played\)$');
final _action = RegExp(r'^an unknown action "(.*)"$');

/// The wishes of each job of a round file written before the app counted them ([roundJson]:
/// job key → job record), read from its `needs` keys: the transition, change, pace, colour and
/// edge words, the time strength, the wash and particle words, the unknown actions, the effects
/// without a kind, an unknown story mood and a story look the format lacks (with the job's
/// `answeredMood` and `answeredLook`). An unknown look id is counted in `needs` without its
/// word, so it is left out.
Map<String, List<AiWish>> wishesFromNeeds(Map<String, Object?> roundJson) => {
      for (final MapEntry(key: job, value: record) in roundJson.entries)
        if (record is Map<String, Object?>) job: _wishesOf(record),
    };

List<AiWish> _wishesOf(Map<String, Object?> record) {
  final needs = record['needs'];
  if (needs is! Map<String, Object?>) return const [];
  String? word(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
  final out = <AiWish>{};
  for (final need in needs.keys) {
    if (_named.firstMatch(need) case final m?) {
      final kind = switch (m[1]!) {
        'time strength' => AiWishKind.time,
        'wash region' || 'wash motion' || 'blend' => AiWishKind.wash,
        'particle shape' || 'particle source' => AiWishKind.particles,
        _ => AiWishKind.transition,
      };
      out.add(AiWish(kind, m[2]));
    } else if (_olderTransition.firstMatch(need) case final m?) {
      out.add(AiWish(AiWishKind.transition, m[1]));
    } else if (_action.firstMatch(need) case final m?) {
      out.add(AiWish(AiWishKind.action, m[1]));
    } else if (need == 'a stage effect the stage has no kind for' ||
        need == 'an effect on a figure the stage has no kind for') {
      out.add(const AiWish(AiWishKind.effect, null));
    } else if (need == 'an unknown mood') {
      out.add(AiWish(AiWishKind.storyMood, word(record['answeredMood'])));
    } else if (need == 'no look (paper played)' &&
        word(record['answeredLook']) != null) {
      out.add(AiWish(AiWishKind.storyLook, word(record['answeredLook'])));
    }
  }
  return out.toList();
}

/// [asked] as stored in a job record (`[{kind, word}]`).
List<Map<String, Object?>> askedJson(Iterable<AiWish> asked) => [
      for (final w in asked)
        {'kind': w.kind.name, if (w.word != null) 'word': w.word},
    ];

/// A job record's `asked` read back.
List<AiWish> askedOf(Object? json) => [
      if (json is List<Object?>)
        for (final w in json)
          if (w is Map<String, Object?> && w['kind'] is String)
            AiWish(AiWishKind(w['kind'] as String), w['word'] as String?),
    ];
