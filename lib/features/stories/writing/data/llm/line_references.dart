// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../../playwright/playwright_model.dart' show Play, lineRef, wordsOf;

// Lines by reference (LLM format 4; ADR-0038, decision 4): the stager is sent the play with
// numbered lines and names a line in a `say` step's `text` ("L4") instead of typing it. Here
// the references of an answer are filled in from the play, so a spoken word can't change, and
// the answer goes on to the format's mapping as if the lines had been typed. What the stager
// gets wrong is put right and reported for the one repair; after it the same is put right and
// counted, never dropped: every line of the play is said exactly once.

/// An answer with its lines filled in: the [answer] for the mapping, what the repair round is
/// told ([problems]; none of them blocks), and what was put right, by kind ([needs]).
final class ResolvedLines {
  ResolvedLines(this.answer, List<String> problems, Map<String, int> needs)
      : problems = List.unmodifiable(problems),
        needs = Map.unmodifiable(needs);

  final Map<String, Object?> answer;
  final List<String> problems;
  final Map<String, int> needs;

  /// Whether a reference was wrong (a line missing, named twice, unknown or out of order).
  bool get wrong => needs.keys.any(LineNeeds.references.contains);
}

/// The needs' names.
abstract final class LineNeeds {
  static const missing = 'a line the stager left out (put back)';
  static const twice = 'a line named twice (once kept)';
  static const unknown = 'a say step that names no line (left out)';
  static const order = 'lines out of the play\'s order';
  static const narrator = 'a narrator\'s line given to a role (set right)';
  static const speaker =
      'a figure\'s line given to another speaker (set right)';
  static const noRole =
      'a figure\'s line said by the narrator (no role for it)';

  /// The needs that count as a wrong reference (the live check's 5 % mark).
  static const references = {missing, twice, unknown, order};
}

final _ref = RegExp(r'^\s*[\[(]?\s*L\s*(\d+)\b', caseSensitive: false);

const _narrator = 'narrator';

/// Fills in the lines [answer]'s `say` steps name from [play]. A `say` step's text is a line's
/// number (`L4`, also with what a model adds after it) or, as a model sometimes still writes,
/// the line's own words. Per answer:
/// - a step that names no line of the play is left out (it has no words of the play);
/// - a line named a second time is left out the second time;
/// - a line the answer doesn't name is put back after the line before it;
/// - lines out of the play's order say the play's order again, in the same steps;
/// - a narrator's line is the narrator's, and all lines of one figure are said by the role most
///   of them were given to;
/// - the title is the play's (with [title], that one).
ResolvedLines resolveLines(Map<String, Object?> answer, Play play,
    {String? title}) {
  final problems = <String>[];
  final needs = <String, int>{};
  void need(String what) => needs.update(what, (n) => n + 1, ifAbsent: () => 1);

  final lines = play.lines;
  final scenesIn = switch (answer['scenes']) {
    final List<Object?> list => list,
    _ => const <Object?>[],
  };
  // The scenes with their steps copied: [top] holds each scene's steps as they will be.
  final scenes = <Map<String, Object?>?>[];
  final top = <List<Object?>>[];
  // Where each placed line (1 first) stands: its scene and its top-level step.
  final sceneOf = <int, int>{};
  final stepOf = <int, Object?>{};
  final saidBy = <int, Map<String, Object?>>{};
  final order = <int>[];

  int? lineOf(String text, Set<int> used) {
    // A number too long to be one is no line.
    if (_ref.firstMatch(text) case final match?) return int.tryParse(match[1]!);
    final typed = wordsOf(text).join(' ');
    if (typed.isEmpty) return null;
    for (final (i, line) in lines.indexed) {
      if (!used.contains(i + 1) && wordsOf(line.text).join(' ') == typed) {
        return i + 1;
      }
    }
    return null;
  }

  final used = <int>{};
  for (final (s, sceneIn) in scenesIn.indexed) {
    if (sceneIn is! Map) {
      scenes.add(null);
      top.add(const []);
      continue;
    }
    final scene = <String, Object?>{
      for (final MapEntry(:key, :value) in sceneIn.entries) '$key': value,
    };
    final where = 'scene ${s + 1}';

    // The step with its line filled in, or null when it is left out.
    Map<String, Object?>? said(Map<Object?, Object?> stepIn) {
      final step = <String, Object?>{
        for (final MapEntry(:key, :value) in stepIn.entries) '$key': value,
      };
      final text = '${step['text'] ?? ''}';
      final n = lineOf(text, used);
      if (n == null || n < 1 || n > lines.length) {
        need(LineNeeds.unknown);
        problems.add('$where: the say step "$text" names no line of the play: '
            'its text is a line\'s number (L1 to ${lineRef(lines.length)})');
        return null;
      }
      if (!used.add(n)) {
        need(LineNeeds.twice);
        problems.add('$where: ${lineRef(n)} is named twice: every line once');
        return null;
      }
      step['text'] = lines[n - 1].text;
      sceneOf[n] = s;
      saidBy[n] = step;
      order.add(n);
      return step;
    }

    final steps = <Object?>[];
    for (final stepIn in switch (sceneIn['steps']) {
      final List<Object?> list => list,
      _ => const <Object?>[],
    }) {
      if (stepIn is! Map) {
        steps.add(stepIn);
      } else if (stepIn['action'] == 'say') {
        final step = said(stepIn);
        if (step != null) {
          steps.add(step);
          stepOf[order.last] = step;
        }
      } else if (stepIn['parts'] case final List<Object?> partsIn
          when partsIn.isNotEmpty) {
        final placed = <int>[];
        final parts = <Object?>[];
        for (final part in partsIn) {
          if (part is Map && part['action'] == 'say') {
            final step = said(part);
            if (step != null) {
              parts.add(step);
              placed.add(order.last);
            }
          } else {
            parts.add(part);
          }
        }
        // A group of one is its one step; an empty one is gone.
        final Object? group = switch (parts) {
          [] => null,
          [final Map<Object?, Object?> one] => {
              for (final MapEntry(:key, :value) in one.entries) '$key': value,
            },
          _ => {
              for (final MapEntry(:key, :value) in stepIn.entries)
                '$key': value,
              'parts': parts,
            },
        };
        if (group != null) {
          steps.add(group);
          for (final n in placed) {
            stepOf[n] = group;
            if (parts.length == 1) saidBy[n] = group as Map<String, Object?>;
          }
        }
      } else {
        steps.add(stepIn);
      }
    }
    scenes.add(scene);
    top.add(steps);
  }

  // The order: the lines rise through the answer.
  for (var i = 1; i < order.length; i++) {
    if (order[i] < order[i - 1]) {
      need(LineNeeds.order);
      problems
          .add('${lineRef(order[i - 1])} comes before ${lineRef(order[i])}: '
              'the lines keep the play\'s order');
      break;
    }
  }

  // Who says what: the narrator's lines are the narrator's; a figure's lines belong to the
  // role most of them were given to, else the role cast under its name.
  final cast = <String, String>{
    if (answer['cast'] case final List<Object?> members)
      for (final member in members)
        if (member case {'role': final String role, 'name': final String name})
          name.trim().toLowerCase(): role,
  };
  final votes = <String, Map<String, int>>{};
  for (final MapEntry(key: n, value: step) in saidBy.entries) {
    final speaker = lines[n - 1].speaker;
    final who = '${step['who'] ?? ''}'.trim();
    if (speaker == null || who.isEmpty || who.toLowerCase() == _narrator) {
      continue;
    }
    votes
        .putIfAbsent(speaker, () => {})
        .update(who, (v) => v + 1, ifAbsent: () => 1);
  }
  String? roleOf(String speaker) {
    final given = votes[speaker];
    if (given == null || given.isEmpty) {
      return cast[speaker.trim().toLowerCase()];
    }
    return (given.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .first
        .key;
  }

  final roleless = <String>{};
  for (final MapEntry(key: n, value: step) in saidBy.entries) {
    final speaker = lines[n - 1].speaker;
    final who = '${step['who'] ?? ''}'.trim();
    if (speaker == null) {
      if (who.toLowerCase() != _narrator) {
        if (who.isNotEmpty) need(LineNeeds.narrator);
        step['who'] = _narrator;
      }
      continue;
    }
    final role = roleOf(speaker);
    if (role == null) {
      need(LineNeeds.noRole);
      step['who'] = _narrator;
      if (roleless.add(speaker)) {
        problems.add('${lineRef(n)} is said by "$speaker" in the play: cast '
            'the figure and give its lines to its role');
      }
    } else if (who != role) {
      need(LineNeeds.speaker);
      step['who'] = role;
    }
  }

  // Lines out of the play's order are put back into it: the say steps stay where they are and
  // say the placed lines in rising order, each by its line's speaker.
  if (needs.containsKey(LineNeeds.order)) {
    final rising = [...order]..sort();
    final steps = [for (final n in order) saidBy[n]!];
    final who = {for (final n in order) n: saidBy[n]!['who']};
    final homes = [for (final n in order) (sceneOf[n], stepOf[n])];
    for (final (i, n) in rising.indexed) {
      steps[i]
        ..['text'] = lines[n - 1].text
        ..['who'] = who[n];
      saidBy[n] = steps[i];
      sceneOf[n] = homes[i].$1!;
      stepOf[n] = homes[i].$2;
    }
  }

  // The lines the answer left out, put back in order after the line before them.
  for (var n = 1; n <= lines.length; n++) {
    if (used.contains(n)) continue;
    final line = lines[n - 1];
    // Its scene: that of the nearest placed line of its scene in the play, the one before it
    // first; else the scene at its place.
    int? home;
    Object? after, before;
    bool near(int other) =>
        used.contains(other) &&
        play.sceneOfLine[other - 1] == play.sceneOfLine[n - 1];
    for (var p = n - 1; p >= 1 && after == null; p--) {
      if (near(p)) (home, after) = (sceneOf[p], stepOf[p]);
    }
    if (after == null) {
      for (var p = n + 1; p <= lines.length && before == null; p++) {
        if (near(p)) (home, before) = (sceneOf[p], stepOf[p]);
      }
    }
    home ??= scenes.isEmpty
        ? null
        : play.sceneOfLine[n - 1].clamp(0, scenes.length - 1);
    if (home == null || scenes[home] == null) continue;
    final steps = top[home];
    var at = switch ((after, before)) {
      (final Object step, _) => steps.indexWhere((s) => identical(s, step)) + 1,
      (_, final Object step) => steps.indexWhere((s) => identical(s, step)),
      _ => steps.length,
    };
    if (at < 0) at = steps.length;
    // A figure speaks only when its role is on stage by then; else the narrator says it.
    var who = _narrator;
    if (line.speaker case final speaker?) {
      final role = roleOf(speaker);
      final onStage = role != null &&
          ({
                if (scenes[home]!['start'] case final List<Object?> start)
                  for (final placed in start)
                    if (placed case {'role': final String r}) r,
              }.contains(role) ||
              steps.take(at).any((s) => s is Map && s['who'] == role));
      if (onStage) {
        who = role;
      } else {
        need(LineNeeds.noRole);
      }
    }
    final step = <String, Object?>{
      'action': 'say',
      'who': who,
      'text': line.text,
    };
    steps.insert(at, step);
    used.add(n);
    sceneOf[n] = home;
    stepOf[n] = step;
    need(LineNeeds.missing);
    problems.add('${lineRef(n)} is missing: every line of the play is said '
        'once, in its place');
  }

  return ResolvedLines({
    ...answer,
    'title': title ?? play.title,
    'scenes': [
      for (final (i, scene) in scenes.indexed)
        scene == null ? scenesIn[i] : {...scene, 'steps': top[i]},
    ],
  }, problems, needs);
}
