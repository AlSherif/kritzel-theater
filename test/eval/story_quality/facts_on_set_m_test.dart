// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../features/stories/playwright/craft_deck_fixture.dart';
import '../story_eval.dart' show WriterPrompt, requestOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'matrix.dart';

// The input check for the facts (plan fact-cards; the owner, 2026-12-29: "make sure to always
// check input for any test or evaluation cases properly"): what the fact deal finds in set M,
// the made-up drawings every story evaluation runs on, in both languages. Reported, and held
// to what was read on 2026-12-29, so a change of the inputs or of the list shows here before a
// paid round compares stories with and without facts. Nothing leaves the machine.

void main() {
  test('set M: which drawings are dealt a fact, in German and in English', () {
    final names = Matrix.load().setM;
    final inputs = setMInputs(names);
    final rows = <String>[];
    final dealtIn = {'de': 0, 'en': 0};
    for (final input in inputs) {
      final cells = <String>[];
      for (final language in ['de', 'en']) {
        final request = (requestOf(input,
                    WriterPrompt('facts-${input.id}', input.id, language, ''))
                as StoryRequestReady)
            .request;
        final figures =
            commissionOf(request, audience: 'child', facts: false).figures;
        // Every fact some seed deals, and what a single deal gives.
        final any = <String>{
          for (var seed = 0; seed < 40; seed++)
            for (final fact in matchFacts(figures,
                language: language,
                deck: shippedFactDeck,
                random: Random(seed),
                audience: 'child'))
              fact.id,
        };
        if (any.isNotEmpty) dealtIn[language] = dealtIn[language]! + 1;
        cells.add('$language ${any.length}');
        if (language == 'de') {
          cells.add('cast ${figures.where((f) => !f.optional).length}');
        }
      }
      rows.add('${input.id}: ${cells.join(', ')}');
    }
    // ignore: avoid_print
    print('Facts on set M (drawing: facts within reach per language, cast):\n'
        '${rows.join('\n')}\n'
        'Drawings with a fact: German ${dealtIn['de']} of ${inputs.length}, '
        'English ${dealtIn['en']} of ${inputs.length}');
    // The scan answers name the figures in German (plan new-cards' finding), so an English
    // story finds its facts through the kind tags alone: it still finds some for every
    // drawing, fewer for six of them. The casts are crowded (4 to 14 figures, scenery among
    // them), so a fact is often about the sun, a tree or a cloud, not about who the play is
    // about: read next to any result on facts.
    expect(dealtIn, {'de': inputs.length, 'en': inputs.length});
  }, skip: storyInputsSkip);
}
