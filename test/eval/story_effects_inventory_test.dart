// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'story_effects_inventory.dart';
import 'story_spike_records.dart' show storyOut;

/// The effects spike's inventory (plan effects-spike, T1). Runs in every `flutter test` without a
/// key: it reads the committed answers and checks that the committed inventory is current. To
/// write it again after the answers or the mapping changed:
///
/// ```sh
/// KRITZEL_EFFECTS_INVENTORY=1 flutter test test/eval/story_effects_inventory_test.dart
/// ```
void main() {
  // The recorded story answers were written on the real drawings and left the repository (plan
  // replace-real-drawings; the owner keeps them in `samples/eval-records/`): without them the
  // committed inventory stays as the record and nothing is checked.
  if (!Directory('$storyOut/raw').existsSync()) {
    test('the effects inventory', () {},
        skip: 'No recorded story answers in $storyOut/raw');
    return;
  }
  final answers = readAnswers();
  final inventory = buildInventory(answers);

  test('reproduces the story evaluation\'s counts', () {
    // docs/evaluations/story-generation.md, "Format needs (flow c answers, 120 stories)".
    expect(answers.where((a) => a.flow == 'c' && !a.failed), hasLength(120));
    expect(evaluationCounts(answers), {
      'sparkle': 44,
      'light': 16,
      'weather': 16,
      'other': 2,
      'figure': 19,
      'wishes': 65,
    });
    // By target as written, two sparkles move from the stage to a figure: their role was over
    // the spike mapping's 4-role cap.
    expect(countsByTarget(answers), {
      'sparkle': 42,
      'light': 16,
      'weather': 16,
      'other': 2,
      'figure': 21,
      'wishes': 65,
    });
    expect(countDifferences(answers), hasLength(2));
  });

  test('every effect text is hand-checked', () {
    expect((inventory['totals'] as Map)['unchecked effect texts'], isEmpty);
  });

  test('the committed inventory is current', () {
    final json = '${const JsonEncoder.withIndent(' ').convert(inventory)}\n';
    final file = File(inventoryOut);
    if (Platform.environment['KRITZEL_EFFECTS_INVENTORY'] == '1') {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(json);
    }
    // ignore: avoid_print
    print([
      for (final key in [
        'evaluationCounts',
        'countsByTarget',
        'stage effects by kind',
        'figure effects by kind',
        'stage wishes by kind',
        'strength words',
        'timing words',
        'together with',
        'position in the scene',
      ])
        '$key: ${jsonEncode(inventory[key])}',
    ].join('\n'));
    expect(file.existsSync(), isTrue,
        reason: 'KRITZEL_EFFECTS_INVENTORY=1 writes $inventoryOut');
    expect(file.readAsStringSync(), json,
        reason: 'stale; KRITZEL_EFFECTS_INVENTORY=1 writes it again');
  });
}
