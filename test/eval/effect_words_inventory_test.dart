// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'effect_words_inventory.dart';

/// Effect words on the kept writer answers (plan effects-round-2, T1). The dry run reads two
/// made-up records (`test/eval/fixtures/effect_words/`) in every `flutter test`. The real run
/// reads the owner's local records and writes counts only to `build/effect_words/`:
///
/// ```sh
/// KRITZEL_EVAL_RECORDS_DIR=<the owner's samples/eval-records> \
///   flutter test test/eval/effect_words_inventory_test.dart
/// ```
void main() {
  test('counts the made-up records (dry run)', () {
    final answers = readKeptAnswers('test/eval/fixtures/effect_words');
    expect(answers.map((a) => a.model), ['model-b', 'model-a']);
    expect(answers.map((a) => a.source), ['app/raw', 'spike/raw']);
    final all = buildEffectWords(answers)['all']! as Map<String, int>;
    expect(all['answers'], 2);
    expect(all['scenes'], 3);
    expect(all['state/evening/effect/before first line'], 1);
    expect(all['state/evening/wish'], 1);
    expect(all['light/effect/before first line/tint/warm'], 1);
    expect(all['change/night falls/narration'], 1);
    expect(all['state in a change/night/narration'], 1);
    expect(all['state/night/narration'], isNull);
    expect(all['change/night falls/effect/later/night playing: false'], 1);
    // The red lamp comes after "night falls": a light with a night playing.
    expect(all['light/effect/later/night playing'], 1);
    expect(all['light/effect/later/tint/red'], 1);
    expect(all['gloom/flicker/effect/later'], 1);
    expect(all['indoor darkness/effect/later'], 1);
    expect(all['shadow/shadow/wish'], 1);
    expect(all['gloom/gloomy/wish'], 1);
    expect(all['storm/thunder/effect/before first line'], 1);
    expect(all['storm/lightning/effect/before first line'], 1);
    expect(all['effect words/storm/strength/strong'], 1);
    expect(all['effect words/transition/speed/slow'], 1);
    expect(all['next scene opens with/morning+day'], 1);
    expect(all['transition/fade'], 1);
    // A `together` step's parts count: the lights go out after the first line.
    expect(all['change/lights out/effect/later'], 1);
    expect(all['change/gets dark/narration'], 1);
    expect(all['storm/blizzard/effect/later'], 1);
  });

  final records = Platform.environment['KRITZEL_EVAL_RECORDS_DIR'];
  test('counts the kept writer answers', () {
    final inventory = writeEffectWords(records!, 'build/effect_words');
    expect(inventory['answers'], greaterThan(0));
    // ignore: avoid_print
    print('${inventory['answers']} answers → build/effect_words/');
  },
      skip: records == null || records.isEmpty
          ? 'KRITZEL_EVAL_RECORDS_DIR is not set'
          : false);
}
