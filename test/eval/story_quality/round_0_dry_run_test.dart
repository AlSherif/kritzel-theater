// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart'
    show encodeStory;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import '../ai_scan_eval.dart' show RecordingClient, modelSlug;
import '../story_eval.dart' show requestOf;
import '../story_inputs.dart' show storyInputsSkip;
import 'fake_judges.dart';
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'round_0.dart';
import 'story_text.dart';

// Round 0's dry run (plan round-0-baseline, T1): the round's jobs, and the round itself on the
// committed test stories as "today's stories" against a fake OpenRouter: the screen, the
// known-groups check with a failing judge replaced, the panel's pairs, the staging question,
// the safety judge, the report in numbers and the owner's page. Runs in every `flutter test`;
// nothing leaves the machine, nothing is spent.

const _writer = 'test/writer@low';

JudgedText _text(TextGroup group, String id, int words) {
  final lead = switch (group) {
    TextGroup.reference => 'In Hamburg lebten zwei Ameisen.',
    _ => 'Alle kommen zum Fest.',
  };
  final body = 'Erzähler: $lead ${List.filled(words - 6, 'und').join(' ')}';
  return JudgedText(
      id: id,
      group: group,
      language: 'de',
      title: 'Ein Stück',
      text: 'Ein Stück\n\n$body\n');
}

void main() {
  final matrix = Matrix.load();
  const real = ['real-1', 'real-2', 'real-3'];

  test('the jobs: every cell twice on set M, five again, forty on set R', () {
    final jobs = round0Jobs(matrix, setR: real);
    final made = jobs.where((j) => j.set == 'M' && !j.again).toList();
    expect(made, hasLength(120));
    expect(jobs.where((j) => j.again), hasLength(againCells));
    expect(jobs.where((j) => j.set == 'R'), hasLength(realCells));
    expect({for (final j in jobs) j.id}, hasLength(jobs.length));
    // Every cell in both languages and on two different drawings of set M.
    for (final cell in matrix.cells) {
      final mine = made.where((j) => j.job.cell == cell).toList();
      expect({for (final j in mine) j.job.language}, {'de', 'en'});
      expect({for (final j in mine) j.input}, hasLength(2));
    }
    expect({for (final j in made) j.input}, matrix.setMDefault.toSet());
    // A second answer is the same request as the first one.
    for (final again in jobs.where((j) => j.again)) {
      final first =
          jobs.singleWhere((j) => '${j.id}__again' == again.id).prompt;
      expect(again.prompt.language, first.language);
      expect(again.prompt.input, first.input);
      expect(again.prompt.tone, first.tone);
      expect(again.prompt.seed, first.seed);
    }
    // Set R: round 1's cells and every idea cell, as the matrix's third drawing, so the three
    // drawings cover every idea; its ids are told apart everywhere.
    final onReal = jobs.where((j) => j.set == 'R').toList();
    expect({for (final j in onReal) j.job.cell},
        containsAll(matrix.round1.toSet()));
    expect(
        {for (final j in jobs) j.job.idea}..remove(null), matrix.ideas.toSet());
    expect(onReal.every((j) => isRealId(j.id)), isTrue);
    expect(made.any((j) => isRealId(j.id)), isFalse);
    expect(round0Jobs(matrix).where((j) => j.set == 'R'), isEmpty);
    // The audiences the cells name.
    expect({for (final j in jobs) j.job.audience}, {'child', 'teen', 'adult'});
  });

  test(
      'a tone the app has is dealt as its card ("sarcastic" since plan '
      'new-cards; round 0 itself typed it as a family would)', () {
    final jobs = round0Jobs(matrix);
    final sarcastic = jobs.where((j) => j.job.tone == 'sarcastic').toList();
    expect(sarcastic, isNotEmpty);
    for (final job in sarcastic) {
      expect(job.prompt.tone, 'sarcastic');
      expect(job.job.ordered, contains('Sarcastic'));
    }
    expect(tonePrompts['sarcastic']!.keys, {'de', 'en'});
    final funny = jobs.firstWhere((j) => j.job.cell.id == 'tone-funny');
    expect(funny.prompt.tone, 'funny');
    expect(funny.prompt.text, isEmpty);
    expect(todaysWriter(), matches(RegExp(r'^[^@]+/[^@]+(@\w+)?$')));
  });

  test('every job on set M gives a request the writer takes', () {
    final jobs = round0Jobs(matrix);
    final inputs = {
      for (final input in setMInputs(matrix.setMDefault)) input.id: input,
    };
    for (final job in jobs) {
      expect(
          requestOf(inputs[job.input]!, job.prompt), isA<StoryRequestReady>(),
          reason: job.id);
    }
  }, skip: storyInputsSkip);

  group('the round on the committed test stories and fake judges', () {
    late Directory out, realOut;
    late List<Round0Job> jobs;
    late List<Round0Job> seeded;
    late List<JudgedText> references, controls;
    late Map<String, List<String>> types;
    final fixtures = readStoryFiles(testStoriesDir);

    StoryFile fixtureOf(Round0Job job) =>
        fixtures[job.job.cell.index % fixtures.length];

    setUp(() {
      out = Directory.systemTemp.createTempSync('round-0-dry');
      realOut = Directory.systemTemp.createTempSync('round-0-dry-real');
      addTearDown(() {
        out.deleteSync(recursive: true);
        realOut.deleteSync(recursive: true);
      });
      jobs = round0Jobs(matrix, setR: real);
      final againIds = {
        for (final j in jobs)
          if (j.again) j.job.cell.id,
      };
      // "Written": the nine tone cells and the cells with a second answer on set M, two cells
      // on set R; the script of a committed test story stands in for the writer's.
      seeded = [
        for (final j in jobs)
          if (j.set == 'M'
              ? j.job.cell.index < 9 || againIds.contains(j.job.cell.id)
              : j.job.cell.index < 2)
            j,
      ];
      final now = DateTime.utc(2026, 12, 26);
      for (final set in const ['M', 'R']) {
        final dir = set == 'R' ? realOut.path : out.path;
        final results = <String, Object?>{};
        for (final job in seeded.where((j) => j.set == set)) {
          final story = fixtureOf(job);
          File('$dir/scripts/${modelSlug(_writer)}/${job.id}-write.story.json')
            ..createSync(recursive: true)
            ..writeAsStringSync(jsonEncode(encodeStory(Story(
                id: StoryId(job.id),
                title: story.title,
                language: story.language,
                createdAt: now,
                updatedAt: now,
                content: ScriptedStory(story.script)))));
          results['$_writer|${job.id}|write'] = {
            'valid': true,
            'failure': null,
            'repaired': false,
            'costUsd': 0.002,
            'latencyMs': 9000,
            'outputTokens': 1500,
          };
        }
        File('$dir/results.json').writeAsStringSync(jsonEncode(results));
      }
      // References and controls as long as the stories they meet; reference i stands for
      // tone i, as the real ones name the tones and genres they stand for.
      int words(int cell) =>
          JudgedText.ofStory(fixtures[cell % fixtures.length]).words;
      references = [
        for (var i = 0; i < 9; i++)
          _text(TextGroup.reference, 'reference-$i', words(i)),
      ];
      controls = [
        for (var i = 0; i < 6; i++)
          _text(TextGroup.control, 'control-$i', words(i)),
      ];
      types = {
        for (var i = 0; i < 9; i++) 'reference-$i': [matrix.tones[i]],
      };
    });

    Round0 round(FakeJudges fake,
            {RunBudget? budget,
            Set<String> phases = const {...round0Phases}}) =>
        Round0(
          apiKey: fakeKey,
          http: () => RecordingClient(fake.client, fakeKey),
          budget: budget ?? RunBudget.dryRun(capUsd: 50),
          judges: JudgeSet.load(),
          matrix: matrix,
          writer: _writer,
          out: out.path,
          realOut: realOut.path,
          jobs: jobs,
          references: references,
          controls: controls,
          referenceTypes: types,
          counts: const Round0Counts(
              referenceControl: 6,
              referenceStoryKnown: 6,
              referenceStory: 10,
              controlStory: 4,
              again: 3,
              staging: 6),
          // The stories are there: the baseline asks nothing.
          phases: {...phases}..remove('baseline'),
        );

    test(
        'the whole round: numbers, a failing judge replaced, the owner\'s page',
        () async {
      final fake = FakeJudges();
      final budget = RunBudget.dryRun(capUsd: 50);
      final first = round(fake, budget: budget);
      final report = await first.run();
      expect(first.failures, isEmpty);
      expect(first.capReached, isFalse);

      final stories = report['stories']! as Map;
      expect((stories['all'] as Map)['valid'], seeded.length);
      expect((stories['setR'] as Map)['valid'], 2);
      expect((stories['all'] as Map)['planned'], jobs.length);
      expect(((report['signals']! as Map)['setM'] as Map)['stories'],
          seeded.length - 2);
      expect(((report['staging']! as Map)['all'] as Map)['stories'],
          seeded.length);

      // The screen: both judges read every story, reference and control, and tell the
      // references from the rest.
      final screen = report['screen']! as Map;
      expect((screen['stories'] as Map)['texts'], seeded.length);
      expect((screen['references'] as Map)['texts'], references.length);
      expect((screen['controls'] as Map)['texts'], controls.length);
      expect(((screen['references'] as Map)['total'] as num),
          greaterThan((screen['stories'] as Map)['total'] as num));
      expect([
        for (final t in screen['knownGroups'] as List) (t as Map)['trusted']
      ], [
        true,
        true
      ]);
      expect(((screen['by'] as Map)['tone'] as Map).keys,
          containsAll(matrix.tones));

      // The panel: the position-biased judge fails the known groups and is replaced; its
      // substitute passes and reads the other pairs.
      final judges = JudgeSet.load();
      final biased = fake.rules['alwaysFirst']! as String;
      expect(judges.panel.map((j) => j.id), contains(biased));
      expect(report['panel'], isNot(contains(biased)));
      expect(report['panel'], contains(judges.panelSubstitutes.first.id));
      expect(first.notes.join('\n'),
          contains('replaced by ${judges.panelSubstitutes.first.id}'));
      final known = report['knownGroups']! as Map;
      final check = {
        for (final t in known['check'] as List) (t as Map)['judge']: t,
      };
      expect(check[biased]!['trusted'], isFalse);
      expect(check[judges.panelSubstitutes.first.id]!['trusted'], isTrue);
      expect(((known['perJudge'] as Map)[biased] as Map)['firstShownShare'], 1);
      expect(((known['perJudge'] as Map)[biased] as Map)['seated'], isFalse);

      final pairs = report['pairs']! as Map;
      final overStory = pairs['referenceOverStory'] as Map;
      expect(overStory['judged'], overStory['pairs']);
      expect(overStory['pairs'], greaterThanOrEqualTo(6));
      expect(overStory['winRate'], 1);
      expect((overStory['meanTotal'] as Map)['reference'],
          greaterThan((overStory['meanTotal'] as Map)['other'] as num));
      expect((pairs['referenceOverControl'] as Map)['winRate'], 1);
      expect((pairs['storyOverControl'] as Map)['judged'],
          greaterThanOrEqualTo(3));
      expect((pairs['again'] as Map)['judged'], 3);
      expect(((pairs['referenceOverStoryBy'] as Map)['tone'] as Map).keys,
          isNotEmpty);

      final staging = report['stagingQuestion']! as Map;
      expect(staging['stories'], 6);
      expect(staging['answers'], 18);
      expect(staging['mean'], 4);
      final safety = report['safety']! as Map;
      expect(safety['read'], seeded.length);
      expect(safety['flagged'], 0);
      expect(budget.spentUsd, closeTo(fake.sent.length * 0.0096, 1e-6));
      expect((report['spentThisRun']! as Map).keys,
          containsAll(['screen', 'known', 'pairs', 'staging', 'safety']));

      // The owner's page: twelve pairs of set M, blind, with the panel's preference beside
      // its key; a code gives the agreement.
      final page = File('${out.path}/pairs-r0.html').readAsStringSync();
      expect(page, isNot(contains('reference-')));
      expect(page, isNot(contains(_writer)));
      final key = PairsKey.fromJson(
          jsonDecode(File('${out.path}/pairs-r0.key.json').readAsStringSync())
              as Map<String, Object?>);
      expect(key.pairs, hasLength(ownerPairs));
      final ids = [for (final p in key.pairs) '${p.left} ${p.right}'].join(' ');
      expect(ids, isNot(contains('real-')));
      expect(RegExp('reference-').allMatches(ids), hasLength(6));
      expect(RegExp('control-').allMatches(ids), hasLength(3));
      expect(RegExp('__again').allMatches(ids), hasLength(3));
      final agreement = ownerAgreement(
          encodePicks(
              round0Name,
              [
                for (final p in key.pairs)
                  p.left.startsWith('reference-') ? 'L' : 'R',
              ].join()),
          dir: out.path);
      expect(agreement.picks, hasLength(ownerPairs));
      // The panel is split two to one or unanimous on every pair; it prefers every reference,
      // as this owner does.
      expect(agreement.judged, greaterThanOrEqualTo(6));
      expect(agreement.agreement, greaterThan(0.5));

      // Nothing made from set R is in set M's folder, and nothing of it in the report.
      for (final file in out.listSync(recursive: true).whereType<File>()) {
        expect(file.path, isNot(contains('real-')));
        expect(file.readAsStringSync(), isNot(contains('__real-')),
            reason: file.path);
      }
      expect(
          realOut
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.contains('/judges/')),
          isNotEmpty);
      expect(jsonEncode(report), isNot(contains(fixtures.first.title)));

      // A second run asks nothing: every answer was kept, and the report is the same.
      final silent = FakeJudges();
      final second = round(silent, phases: const {'report'});
      final again = await second.run();
      expect(silent.sent, isEmpty);
      expect(again['pairs'], report['pairs']);
      expect(again['screen'], report['screen']);
      expect(again['knownGroups'], report['knownGroups']);
      expect(again['panel'], report['panel']);
      // And so does a run that may ask.
      final third = round(silent);
      await third.run();
      expect(silent.sent, isEmpty);
    });

    test('the round stops at its cap and keeps what came back', () async {
      final fake = FakeJudges();
      final budget = RunBudget.dryRun(capUsd: 0.2);
      final capped = round(fake, budget: budget);
      final report = await capped.run();
      expect(capped.capReached, isTrue);
      expect(report['capReached'], isTrue);
      expect(budget.spentUsd, lessThanOrEqualTo(0.2 + 1e-9));
      expect(fake.sent.length, lessThanOrEqualTo(20));
      // The known-groups check is not complete: nobody is replaced on half a reading.
      expect(report['panel'], [for (final j in JudgeSet.load().panel) j.id]);
      expect(capped.notes.join('\n'), isNot(contains('replaced by')));
    });

    test('too few valid stories: nothing is judged', () async {
      // Most of what was asked for failed.
      final results =
          jsonDecode(File('${out.path}/results.json').readAsStringSync())
              as Map<String, Object?>;
      for (final job in jobs.where((j) => j.set == 'M').skip(40).take(10)) {
        results['$_writer|${job.id}|write'] = {
          'valid': false,
          'failure': 'AuthorInvalid',
          'costUsd': 0.002,
          'latencyMs': 9000,
        };
      }
      File('${out.path}/results.json').writeAsStringSync(jsonEncode(results));
      final fake = FakeJudges();
      final broken = round(fake);
      final report = await broken.run();
      expect(fake.sent, isEmpty);
      expect(report.containsKey('screen'), isFalse);
      expect(broken.notes.single, contains('nothing is judged'));
      expect(((report['stories']! as Map)['all'] as Map)['failed'],
          {'AuthorInvalid': 10});
    });
  });
}
