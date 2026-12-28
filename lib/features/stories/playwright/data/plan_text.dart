// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import '../domain/story_plan.dart';

// The plan as the playwright writes it (ADR-0038, plan writer-pipeline, Decision 3): plain
// text with labels in capitals. Read leniently: a label this version doesn't know is kept with
// its text (ADR-0026), a missing one leaves its field empty, and the text itself stays in the
// plan.

final _label = RegExp(r'^[#*\s>-]*([A-Z][A-Z /]{1,30}?)\**\s*:\**\s*(.*)$');
final _bullet = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s*');
final _emphasis = RegExp(r'\*{1,2}');

const _known = {
  'PREMISES',
  'OBVIOUS',
  'CHOICE',
  'WANT',
  'OBSTACLE',
  'TURN',
  'COST',
  'LAST IMAGE',
  'RUNNING ELEMENT',
  'VOICES',
  'BEATS',
  'TITLE',
  'LENGTH',
};

/// Reads a plan from [text]; never fails. What stands before the first label is kept under the
/// extras' key "" when it is not blank.
StoryPlan readPlan(String text) {
  final sections = <String, List<String>>{};
  var current = '';
  for (final raw in const LineSplitter().convert(text)) {
    final line = raw.trimRight();
    if (line.trim().startsWith('```')) continue;
    final match = _label.firstMatch(line);
    final label = match?[1]!.trim();
    // Inside VOICES a name in capitals is a voice, not a label.
    final isLabel = label != null &&
        (_known.contains(label) || (current != 'VOICES' && label.length > 2));
    if (match != null && isLabel) {
      current = label;
      final rest = match[2]!.replaceAll(_emphasis, '').trim();
      sections.putIfAbsent(current, () => []);
      if (rest.isNotEmpty) sections[current]!.add(rest);
    } else if (line.trim().isNotEmpty) {
      sections
          .putIfAbsent(current, () => [])
          .add(line.replaceAll(_emphasis, '').trim());
    }
  }
  String one(String label) => (sections[label] ?? const []).join('\n').trim();
  List<String> items(String label) => [
        for (final line in sections[label] ?? const <String>[])
          if (line.replaceFirst(_bullet, '').trim() case final item
              when item.isNotEmpty)
            item,
      ];
  final voices = <String, String>{};
  for (final item in items('VOICES')) {
    final at = item.indexOf(':');
    if (at > 0) {
      voices[item.substring(0, at).trim()] = item.substring(at + 1).trim();
    } else {
      voices[item] = '';
    }
  }
  return StoryPlan(
    premises: one('PREMISES'),
    obvious: one('OBVIOUS'),
    choice: one('CHOICE'),
    want: one('WANT'),
    obstacle: one('OBSTACLE'),
    turn: one('TURN'),
    cost: one('COST'),
    lastImage: one('LAST IMAGE'),
    runningElement: one('RUNNING ELEMENT'),
    voices: voices,
    beats: items('BEATS'),
    title: one('TITLE').replaceAll(RegExp(r'^["„“»]|["“”«]$'), '').trim(),
    length: one('LENGTH').toLowerCase(),
    extras: {
      for (final MapEntry(:key, :value) in sections.entries)
        if (!_known.contains(key) && value.join().trim().isNotEmpty)
          key: value.join('\n').trim(),
    },
    text: text.trim(),
  );
}

/// What is wrong with [plan] as a plan of its own (the plan step alone): no beats, no title.
List<String> planProblems(StoryPlan plan) => [
      if (plan.beats.isEmpty) 'the plan has no BEATS: five to eight beats',
      if (plan.title.isEmpty) 'the plan has no TITLE',
    ];
