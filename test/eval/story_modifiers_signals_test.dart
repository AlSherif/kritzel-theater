// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'story_modifiers.dart';
import 'story_modifiers_signals.dart';
import 'story_spike_records.dart' show readStory;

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
///
/// Round 2 (plan modifiers-round-2) reads the app writer's records under
/// `docs/evaluations/story-modifiers/round-2/raw/`: `KRITZEL_STORY_SIGNALS=round2` writes
/// `round-2/signals.json` (the signals, the distance between the rounds, the rubric's means
/// when `round-2/rubric.json` exists); with `KRITZEL_STORY_READ=<dir>` it writes the blind
/// reading per modifier (`<group>.txt`, the round hidden behind codes) and its key
/// (`<group>.key.json`) outside the repository; with `KRITZEL_STORY_SCORES=<dir>` it resolves
/// the session's scores (`<group>.scores.json`: code → the criteria and a note) with those keys
/// into `round-2/rubric.json`.
void main() {
  final env = Platform.environment;
  final run = env['KRITZEL_STORY_SIGNALS'];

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
  },
      skip: run == '1'
          ? false
          : 'Set KRITZEL_STORY_SIGNALS=1 (after a paid run)');

  test('round 2\'s signals, blind reading and rubric', () {
    final answers = readRound2Answers();
    expect(answers, isNotEmpty);
    const encoder = JsonEncoder.withIndent(' ');
    final rubricFile = File('$round2Out/rubric.json');
    if (env['KRITZEL_STORY_SCORES'] case final dir? when dir.isNotEmpty) {
      final rubric = <String, Object?>{};
      for (final file in Directory(dir).listSync().whereType<File>()) {
        if (!file.path.endsWith('.scores.json')) continue;
        final key = file.path.replaceFirst('.scores.json', '.key.json');
        rubric.addAll(resolveRubric(
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
            (jsonDecode(File(key).readAsStringSync()) as Map)
                .cast<String, String>()));
      }
      final sorted = Map.fromEntries(
          rubric.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
      rubricFile.writeAsStringSync('${encoder.convert(sorted)}\n');
    }
    final signals = modifierSignals(answers);
    signals['roundDistances'] = roundDistances(answers);
    if (rubricFile.existsSync()) {
      signals['rubric'] = rubricMeans(
          jsonDecode(rubricFile.readAsStringSync()) as Map<String, Object?>);
    }
    File('$round2Out/signals.json')
        .writeAsStringSync('${encoder.convert(signals)}\n');
    if (env['KRITZEL_STORY_READ'] case final dir? when dir.isNotEmpty) {
      final groups = {
        for (final a in answers) a.what.replaceAll(RegExp(r'-(r1|r2)$'), ''),
      };
      for (final group in groups) {
        final reading = blindReading(answers, group);
        File('$dir/$group.txt')
          ..createSync(recursive: true)
          ..writeAsStringSync(reading.text);
        File('$dir/$group.key.json')
            .writeAsStringSync(encoder.convert(reading.key));
      }
    }
    // ignore: avoid_print
    print('${answers.length} answers, spent \$${signals['spentUsd']}');
  },
      skip: run == 'round2'
          ? false
          : 'Set KRITZEL_STORY_SIGNALS=round2 (after a paid run)');

  group('round 2\'s helpers', () {
    Map<String, Object?> answer(List<String> lines) => {
          'title': 'T',
          'mood': 'cheerful',
          'outline': const [],
          'cast': const [],
          'scenes': [
            {
              'scene': 1,
              'place': 'p1',
              'steps': [
                {'action': 'say', 'who': 'narrator', 'text': lines.first},
                {
                  'action': 'bounce',
                  'who': 'lina',
                  'parts': [
                    for (final l in lines.skip(1))
                      {'action': 'say', 'who': 'lina', 'text': l},
                  ],
                },
              ],
            },
          ],
        };

    test('lines inside steps played together count', () {
      final story = readStory(flattenParts(answer(
          ['Es war einmal eine Katze.', 'Hallo!', 'Wo ist mein Herz?'])));
      expect(StorySignals(story).lines, 3);
    });

    test('the runner\'s records: the last answer, the round, the variant', () {
      final dir = Directory.systemTemp.createTempSync('round2-signals');
      addTearDown(() => dir.deleteSync(recursive: true));
      void write(String prompt, List<String> lines,
          {bool repaired = false, String? variant, String? seed}) {
        File('${dir.path}/m/$prompt-write.json')
          ..createSync(recursive: true)
          ..writeAsStringSync(jsonEncode({
            'model': 'm@low',
            'prompt': prompt,
            'language': 'de',
            'valid': true,
            'repaired': repaired,
            'costUsd': 0.001,
            'latencyMs': 10,
            'noPrompt': seed != null,
            if (seed != null) 'seed': seed,
            if (variant != null) 'variant': variant,
            'callLog': [
              {
                'kind': 'story',
                'answer': answer(repaired ? ['Kaputt.'] : lines)
              },
              if (repaired) {'kind': 'repair', 'answer': answer(lines)},
            ],
          }));
      }

      write('room__blank', ['Ein Zimmer mit einer Lampe.']);
      write('room__seed-race-r1', ['Ein Wettrennen beginnt heute.'],
          seed: 'race');
      write('room__seed-race-r2', ['Ein Wettrennen beginnt heute morgen.'],
          repaired: true, variant: 'seed:race@r2', seed: 'race');
      write('room__seed-whoIsWho-new', ['Wer ist wer?'],
          variant: 'seed:whoIsWho@new', seed: 'wish');
      final answers = readRound2Answers(dir.path);
      expect(answers, hasLength(4));
      final r2 = answers.firstWhere((a) => a.what == 'seed-race-r2');
      expect(r2.validFirst, isFalse);
      expect(r2.story!.scenes.single.steps.first.text,
          'Ein Wettrennen beginnt heute morgen.');
      expect(answers.firstWhere((a) => a.what == 'seed-whoIsWho-new').seed,
          'whoIsWho',
          reason: 'the variant names the new idea, not its carrier');
      final distances = roundDistances(answers);
      expect(distances.keys, ['seed-race-r2']);
      expect((distances['seed-race-r2']! as Map)['pairs'], 1);

      // The blind reading hides the round; the scores resolve to the stories.
      final reading = blindReading(answers, 'seed-race');
      expect(reading.key, hasLength(2));
      expect(reading.text, isNot(contains('r1')));
      expect(reading.text, isNot(contains('r2')));
      final codes = reading.key.keys.toList();
      final rubric = resolveRubric({
        codes[0]: {
          'twist': 2,
          'stakes': 1,
          'memorable': 1,
          'fit': 2,
          'childFriendly': 2,
          'note': 'gut'
        },
        codes[1]: {
          'twist': 0,
          'stakes': 0,
          'memorable': 1,
          'fit': 1,
          'childFriendly': 2
        },
      }, reading.key);
      expect(rubric.keys.toSet(),
          {'m@low|room__seed-race-r1', 'm@low|room__seed-race-r2'});
      expect((rubric[reading.key[codes[0]]]! as Map)['sum'], 8);
      expect(
          rubricMeans(rubric).keys.toSet(), {'seed-race-r1', 'seed-race-r2'});
      expect(
          () => resolveRubric({
                codes[0]: {
                  'twist': 3,
                  'stakes': 0,
                  'memorable': 0,
                  'fit': 0,
                  'childFriendly': 0
                }
              }, reading.key),
          throwsRangeError);
    });
  });
}
