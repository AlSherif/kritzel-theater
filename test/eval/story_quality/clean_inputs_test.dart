// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/library_model.dart'
    show FigureSpeaks, ownLinesOf;
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart'
    show commissionOf;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../../support/test_photos.dart';
import '../story_eval.dart' show WriterPrompt, requestOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'clean_inputs.dart';
import 'deepseek_second_test.dart' show moreCells;
import 'matrix.dart';
import 'pipeline_check.dart';

// The clean test inputs (plan eval-inputs): what the input check of 2026-12-29 found wrong
// cannot come back without one of these failing. German words that give an answer's language
// away stand in [_german]; a made-up drawing's English answer holds none of them.

final _german = RegExp(
    r'\b(der|die|das|ein|eine|und|mit|auf|im|am|unter|kleine[rs]?|große[rs]?|'
    r'Kind|Hund|Katze|Ritter|Drache|Vogel|Mädchen|Junge|Sonne|Wolke)\b');
final _english = RegExp(
    r'\b(the|and|with|on|under|little|big|child|dog|cat|knight|dragon|bird|'
    r'girl|boy|sun|cloud)\b',
    caseSensitive: false);

void main() {
  final matrix = Matrix.load();
  late final all = CleanInputs.load(matrix.setM);

  /// The second DeepSeek test's 24 cells: six for each audience.
  Map<String, List<(String, bool)>> cells24() => {
        for (final MapEntry(key: audience, value: cells)
            in pipelineCheckCells.entries)
          audience: [...cells, ...moreCells[audience]!],
      };

  group('scan answers in the story\'s language', () {
    test('every made-up drawing has an answer in both languages', () {
      for (final language in cleanLanguages) {
        final recorded = Directory(scanAnswersDirOf(language))
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .map((f) => f.uri.pathSegments.last.replaceFirst('.json', ''))
            .toSet();
        expect(recorded, matrix.setM.toSet(), reason: language);
      }
    });

    test('names, title and setting of a request are in its language', () {
      for (final name in matrix.setM) {
        final en = all.cast(name, 'en'), de = all.cast(name, 'de');
        final english = [
          en.title ?? '',
          en.setting ?? '',
          ...en.figures.map((f) => f.name),
        ].join(' | ');
        expect(_german.hasMatch(english), isFalse, reason: '$name: $english');
        expect(_english.hasMatch(english), isTrue, reason: '$name: $english');
        final german = [
          de.title ?? '',
          de.setting ?? '',
          ...de.figures.map((f) => f.name),
        ].join(' | ');
        expect(RegExp(r'\b(the|with|under)\b').hasMatch(german), isFalse,
            reason: '$name: $german');
      }
    });

    test('the playwright of an English story is given the English names', () {
      const name = 'knights-and-dragon-sideways';
      final build = requestOf(all.input(name, 'en'),
          WriterPrompt('x', name, 'en', 'Tell a story with these figures.'));
      final commission =
          commissionOf((build as StoryRequestReady).request, audience: 'child');
      final sheet = [
        ...commission.places,
        for (final f in commission.figures) '${f.name}: ${f.kind}',
      ].join('\n');
      expect(sheet, contains('the green dragon'));
      expect(sheet, contains('Three Knights Meet the Dragon'));
      expect(_german.hasMatch(sheet), isFalse, reason: sheet);
    });
  }, skip: storyInputsSkip);

  group('standard drawings and hard cases', () {
    test('six standard drawings, each with two or more who may speak', () {
      expect(matrix.setMDefault, hasLength(6));
      expect(matrix.setMHard,
          unorderedEquals(['birthday-table', 'sea-animals-in-tanks']));
      expect(matrix.setMDefault.toSet().intersection(matrix.setMHard.toSet()),
          isEmpty);
      expect(matrix.setM, containsAll(matrix.setMHard));
      for (final name in matrix.setMDefault) {
        for (final language in cleanLanguages) {
          expect(
              all.cast(name, language).speakers.length, greaterThanOrEqualTo(2),
              reason: '$name ($language)');
        }
      }
    });

    test('the cast table names every drawing in both languages', () {
      final table = all.castTable();
      for (final name in matrix.setM) {
        expect('`$name` | de'.allMatches(table), hasLength(1));
        expect('`$name` | en'.allMatches(table), hasLength(1));
      }
    });
  }, skip: storyInputsSkip);

  group('needs and avoid', () {
    test('a cell that needs two speakers does not land on one actor', () {
      final job = matrix
          .jobIn(matrix.cell('lines-02'), 0, 'en', speakers: const ['A', 'B']);
      expect(matrix.misfit(job, 'dog-on-a-rug-sideways', 1),
          contains('needs two figures that may speak'));
      expect(matrix.misfit(job, 'knights-and-dragon-sideways', 4), isNull);
      expect(
          () => cleanJobs(matrix, all, cells: {
                'child': [('lines-02', false)],
              }, drawings: [
                'dog-on-a-rug-sideways',
                'painted-elephant-with-balloons'
              ]),
          throwsA(isA<NoDrawingFits>()));
    });

    test('the cake wish avoids the cake drawings and moves on', () {
      final job = matrix.jobIn(matrix.cell('prompt-07'), 0, 'en');
      expect(matrix.misfit(job, 'birthday-table', 5), contains('avoids'));
      expect(matrix.misfit(job, 'boy-in-the-kitchen', 2), contains('avoids'));
      final jobs = cleanJobs(matrix, all, cells: {
        'adult': [('prompt-07', false)],
      }, drawings: [
        'boy-in-the-kitchen',
        'beach-day'
      ]);
      expect(jobs.single.input, 'beach-day');
    });

    test('an idea\'s rules: a dragon only where one is, no ordered cake', () {
      expect(
          matrix.ideaOnly['fightTheDragon'], {'knights-and-dragon-sideways'});
      for (final idea in [
        ...matrix.ideaNeeds.keys,
        ...matrix.ideaAvoid.keys,
        ...matrix.ideaOnly.keys,
      ]) {
        expect(matrix.ideas, contains(idea));
      }
      for (final names in [
        ...matrix.ideaAvoid.values,
        ...matrix.ideaOnly.values,
        for (final c in [...matrix.cells, ...matrix.added]) c.avoid,
      ]) {
        expect(matrix.setM, containsAll(names));
      }
      for (final c in [...matrix.cells, ...matrix.added]) {
        expect({twoSpeakers}, containsAll(c.needs), reason: c.id);
        if (c.kind == CellKind.ownLines) {
          expect(c.needs, contains(twoSpeakers), reason: c.id);
        }
      }
    });
  }, skip: storyInputsSkip);

  group('own lines name their speakers', () {
    test('every own line of a clean job has a speaker of that drawing', () {
      final lines = [
        for (final c in [...matrix.cells, ...matrix.added])
          if (c.kind == CellKind.ownLines) (c.id, false),
      ];
      expect(lines, hasLength(5));
      final jobs = cleanJobs(matrix, all,
          cells: {'child': lines},
          drawings: ['knights-and-dragon-sideways', 'night-camp-with-moon'],
          fixed: true);
      expect(jobs, hasLength(20));
      expect({for (final j in jobs) j.id}, hasLength(20));
      for (final job in jobs) {
        final cast = all.castOfJob(job);
        final own = ownLinesOf(job.ownLines);
        expect(own, isNotEmpty);
        for (final line in own) {
          expect(line.text, isNot(contains('{')), reason: job.id);
          if (line.speaker case FigureSpeaks(:final name)) {
            expect(cast.speakers, contains(name), reason: job.id);
          }
        }
        // No line is the narrator's by accident: a narrator line says so.
        for (final raw in job.ownLines) {
          expect(raw, contains(': '), reason: job.id);
        }
        // At least one line is a figure's.
        expect(own.any((l) => l.speaker is FigureSpeaks), isTrue,
            reason: job.id);
      }
    });

    test('the rounds before the check read their lines as they were sent', () {
      final before = matrix.jobIn(matrix.cell('lines-02'), 0, 'en');
      expect(before.ownLines, [
        'I am hungry!',
        'You are always hungry.',
        'But this time it is serious.',
      ]);
      expect(
          () => matrix.jobIn(matrix.cell('lines-02'), 0, 'en',
              speakers: const ['Only one']),
          throwsStateError);
    });
  }, skip: storyInputsSkip);

  group('crossed, not tied', () {
    test('24 cells on the six standard drawings', () {
      final jobs = cleanJobs(matrix, all,
          cells: cells24(), drawings: matrix.setMDefault);
      expect(jobs, hasLength(24));
      final crossing = Crossing(jobs);
      expect(crossing.problems(), isEmpty, reason: crossing.table());
      expect(crossing.drawings, matrix.setMDefault.toSet());
      for (final audience in ['little', 'child', 'teen', 'adult']) {
        expect(crossing.count(audience: audience), 6);
        expect(crossing.count(audience: audience, language: 'de'), 3);
      }
      for (final name in matrix.setMDefault) {
        expect(crossing.count(drawing: name, language: 'de'), 2, reason: name);
        expect(crossing.count(drawing: name, language: 'en'), 2, reason: name);
      }
      for (final job in jobs) {
        final misfit = matrix.misfit(
            matrix.jobIn(matrix.cell(job.cell), 0, job.language,
                speakers: all.castOfJob(job).speakers),
            job.input,
            all.speakers(job.input));
        expect(misfit, isNull, reason: job.id);
      }
    });

    test('the old layout is found tied', () {
      // Plan writer-pipeline's 16: drawing i mod 4, German when i is even.
      final crossing = Crossing(pipelineCheckJobs(matrix));
      expect(crossing.problems(),
          contains('birthday-table is written in one language only'));
    });
  }, skip: storyInputsSkip);

  group('the order a judge is told', () {
    test('names the audience, the wish, the lines, the picture, who speaks',
        () {
      final jobs = cleanJobs(matrix, all, cells: {
        'teen': [('prompt-04', false)],
        'child': [('lines-02', false)],
        'little': [('idea-01', false)],
      }, drawings: [
        'night-camp-with-moon'
      ]);
      final wish = orderOf(jobs[0], all.castOfJob(jobs[0]));
      expect(wish, contains('Written for: older children and teenagers.'));
      expect(wish, contains('The family typed this wish: "'));
      expect(wish, contains('The picture: "'));
      expect(wish, contains('any of them may speak.'));
      final lines = orderOf(jobs[1], all.castOfJob(jobs[1]));
      expect(lines, contains('which had to be kept word for word'));
      expect(lines, contains(all.castOfJob(jobs[1]).speakers.first));
      final idea = orderOf(jobs[2], all.castOfJob(jobs[2]));
      expect(idea, contains('The family picked this story idea: '));
      expect(idea, contains('a very young child'));
      // Nothing of the writer, the arm or the cards.
      for (final order in [wish, lines, idea]) {
        expect(order.toLowerCase(), isNot(contains('gemini')));
        expect(order.toLowerCase(), isNot(contains('deepseek')));
      }
    });
  }, skip: storyInputsSkip);
}
