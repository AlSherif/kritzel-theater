// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'story_modifiers.dart';
import 'story_modifiers_signals.dart';

/// The story modifiers spike's signals (plan story-modifiers-spike, T2/T3): reads the recorded
/// answers (`docs/evaluations/story-modifiers/raw/`, no requests) and writes
/// `docs/evaluations/story-modifiers/signals.json`. Opt-in, after a paid run:
///
/// ```sh
/// KRITZEL_STORY_SIGNALS=1 flutter test test/eval/story_modifiers_signals_test.dart
/// ```
///
/// With `KRITZEL_STORY_READ=<dir>` it also writes every valid story as plain text to read for
/// the rubric (one file per run part, e.g. `tone-funny.txt`), outside the repository.
void main() {
  final env = Platform.environment;
  final run = env['KRITZEL_STORY_SIGNALS'] == '1';

  test('the modifiers\' signals', () {
    final answers = readModifierAnswers();
    expect(answers, isNotEmpty);
    final signals = modifierSignals(answers);
    File('$modifiersOut/signals.json').writeAsStringSync(
        '${const JsonEncoder.withIndent(' ').convert(signals)}\n');
    if (env['KRITZEL_STORY_READ'] case final dir? when dir.isNotEmpty) {
      final byWhat = <String, StringBuffer>{};
      for (final a in answers) {
        final story = a.story;
        if (story == null || !a.valid) continue;
        (byWhat[a.what] ??= StringBuffer())
          ..writeln('===== ${a.model} · ${a.input} · ${a.language}')
          ..writeln(readable(story));
      }
      for (final MapEntry(:key, :value) in byWhat.entries) {
        File('$dir/$key.txt')
          ..createSync(recursive: true)
          ..writeAsStringSync(value.toString());
      }
    }
    // ignore: avoid_print
    print('${answers.length} answers, spent \$${signals['spentUsd']}');
  }, skip: run ? false : 'Set KRITZEL_STORY_SIGNALS=1 (after a paid run)');
}
