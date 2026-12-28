// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AiAudience, WordCheck;

import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show InputPhoto, loadInputPhotos, storyInputsSkip;
import 'cards/draft_cards.dart';
import 'fake_judges.dart';
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pairs_page.dart';
import 'pipeline/fake_writer.dart';
import 'preamble_wording.dart';
import 'round_0.dart' show isRealId;
import 'round_1.dart';

// Round 1's dry run (plan round-1-variants, T1): the round's jobs, and the whole round against
// a fake OpenRouter: the five pipelines through the app's own request builder, writer and
// gateway, the plain-text steps with the word check, the stager and the changed-lines check,
// Decision 4, the winner's variants, the safety table of the two preamble wordings, the report
// in numbers and the owner's page. Runs in every `flutter test`; nothing leaves the machine,
// nothing is spent.

const _writer = 'test/writer@low';

void main() {
  final matrix = Matrix.load();
  const real = ['real-1', 'real-2', 'real-3'];

  test(
      'the jobs: 26 cells on a made-up drawing and on a real picture, the '
      'language apart from the drawing', () {
    final jobs = round1Jobs(matrix, setR: real);
    expect(jobs, hasLength(52));
    expect({for (final j in jobs) j.id}, hasLength(52));
    expect([for (final j in jobs) j.number], [for (var i = 0; i < 52; i++) i]);
    final made = jobs.where((j) => !j.real).toList();
    final onReal = jobs.where((j) => j.real).toList();
    expect(made, hasLength(26));
    expect({for (final j in made) j.input}, matrix.setMDefault.toSet());
    expect({for (final j in onReal) j.input}, real.toSet());
    expect(onReal.every((j) => isRealId(j.id)), isTrue);
    expect(made.any((j) => isRealId(j.id)), isFalse);
    // Every cell is written in both languages.
    for (final job in made) {
      final other = onReal.singleWhere((j) => j.cell == job.cell);
      expect({job.language, other.language}, {'de', 'en'}, reason: job.cell);
      expect(other.tone, job.tone);
      expect(other.audience, job.audience);
    }
    // Every drawing and picture gets both languages, about half each: neither can stand in
    // for the other (round 0's limit on set M).
    for (final input in {for (final j in jobs) j.input}) {
      final on = jobs.where((j) => j.input == input).toList();
      final german = on.where((j) => j.language == 'de').length;
      expect((german - on.length / 2).abs(), lessThanOrEqualTo(1.5),
          reason: '$input: $german of ${on.length} German');
    }
    expect(jobs.where((j) => j.language == 'de'), hasLength(26));
    // 48 stories for young children (Decision 7), and sarcastic for the three audiences.
    expect(jobs.where((j) => j.audience == 'child'), hasLength(48));
    expect({
      for (final j in jobs)
        if (j.tone == 'sarcastic') j.audience
    }, {
      'child',
      'teen',
      'adult'
    });
    expect(round1Jobs(matrix).every((j) => !j.real), isTrue);
  });

  group('the round on a fake OpenRouter', () {
    late Directory out, realOut;
    late RealSet realSet;
    final cards = DraftCards.load();
    final words = WordCheck(bundledWordLists());

    setUp(() {
      out = Directory.systemTemp.createTempSync('round-1-dry');
      realOut = Directory.systemTemp.createTempSync('round-1-dry-real');
      addTearDown(() {
        out.deleteSync(recursive: true);
        realOut.deleteSync(recursive: true);
      });
      // Three made-up drawings stand in for set R's pictures.
      final photos = loadInputPhotos(names: {
        'beach-day',
        'pony-under-a-rainbow',
        'tadpole-family',
      });
      realSet = RealSet(3, [
        for (final (i, photo) in photos.indexed)
          RealPicture(real[i], 'dry run',
              InputPhoto(real[i], photo.analysis, photo.width, photo.height)),
      ]);
    });

    final clients = <RecordingClient>[];
    Round1 round(FakeOpenRouter fake,
            {RunBudget? budget,
            Set<String> phases = const {...round1Phases},
            String? winner}) =>
        Round1(
          apiKey: fakeKey,
          http: () {
            final client = RecordingClient(fake.client, fakeKey);
            clients.add(client);
            return client;
          },
          budget: budget ?? RunBudget.dryRun(capUsd: 100),
          judges: JudgeSet.load(),
          matrix: matrix,
          cards: cards,
          words: words,
          writer: _writer,
          out: out.path,
          realOut: realOut.path,
          round0Dirs: (m: '${out.path}/none', r: '${out.path}/none'),
          realSet: realSet,
          models: const {'haiku': 'anthropic/claude-haiku-5.5@low'},
          counts: const Round1Counts(
              leadPairs: 8,
              otherPairs: 4,
              editPairs: 8,
              exemplarPairs: 4,
              exemplarBasePairs: 2,
              spiceJobs: 8,
              spicePairs: 2,
              preamblePairs: 2,
              lengthPairs: 6,
              modelJobs: 16,
              modelPairs: 8,
              sarcasticPairs: 2,
              staging: 3),
          phases: phases,
          winner: winner,
        );

    test('the whole round: five pipelines, Decision 4, the variants, numbers',
        () async {
      final judges = FakeJudges();
      final fake = FakeOpenRouter(judges: judges);
      final jobs = round1Jobs(matrix, setR: real);
      // One story's play holds a word the word check blocks for young children.
      final flagged = jobs.firstWhere((j) => j.cell == 'prompt-01' && !j.real);
      fake.flaggedIn = flagged.prompt;
      expect(words.check(fake.flaggedWord, AiAudience.child), isNotEmpty);
      final first = round(fake);
      final report = await first.run();
      expect(first.capReached, isFalse);
      expect(clients.every((c) => c.privacyViolations == 0), isTrue);
      expect(report['failures'], isEmpty);
      final arms = (report['arms']! as Map).cast<String, Map>();

      // Every pipeline wrote every story; the flagged play was never staged.
      expect(arms['A']!['valid'], 52);
      // The one call with the craft in its instructions is beyond the gateway's limit on the
      // drawings with the most figures: nothing is sent, and it is counted apart.
      for (final id in ['A2', 'B']) {
        final arm = arms[id]!;
        expect(arm['asked'], 52, reason: id);
        expect(arm['requestTooLarge'], greaterThan(0), reason: id);
        expect(arm['valid'], 52 - (arm['requestTooLarge'] as int), reason: id);
        expect(arm['validShareWithoutLimits'], 1, reason: id);
      }
      for (final id in ['C', 'D']) {
        expect(arms[id]!['asked'], 52, reason: id);
        expect(arms[id]!['valid'], 51, reason: id);
        expect(arms[id]!['failures'],
            {'${id == 'C' ? 'planAndPlay' : 'play'}: unsuitable answer': 1});
        final stager = arms[id]!['stager'] as Map;
        // The fake stager changes one line of every play: counted, story by story.
        expect(stager['staged'], 51);
        expect(stager['storiesWithChangedLines'], 51);
        expect(stager['changed'], 51);
        expect(stager['dropped'], 0);
        expect(stager['added'], 0);
      }
      expect(arms['A']!['callsPerStory'], 1);
      expect(arms['B']!['callsPerStory'], 1);
      expect(arms['C']!['callsPerStory'], 2);
      expect(arms['D']!['callsPerStory'], 4);
      expect(arms['C']!['costPerValidStoryUsd'], closeTo(0.002, 1e-9));
      expect(arms['D']!['costPerValidStoryUsd'], closeTo(0.004, 1e-9));

      // What each pipeline sent. A: today's instructions and the shipped cards; a tone the
      // app does not have is typed by the family.
      final byKind =
          <String, List<({String model, String system, String user})>>{};
      for (final s in fake.sent) {
        (byKind[s.kind] ??= [])
            .add((model: s.model, system: s.system, user: s.user));
      }
      final plain = byKind['story']!;
      final today = plain.where((s) => !s.system.contains(cards.core)).toList();
      expect(today, hasLength(52));
      // (Round 1 itself typed "A sarcastic story."; the tone is the app's since plan
      // new-cards and is dealt as its card.)
      expect(
          today.where(
              (s) => s.user.contains('Tone (how the story feels): Sarcastic.')),
          isNotEmpty);
      // A2: the craft core, the audience's card, the language card and a spice in the
      // instructions, the draft cards in the wish.
      final withCards = plain.where((s) => s.system.contains(cards.core));
      expect(withCards.length, greaterThanOrEqualTo(40));
      for (final s in withCards.take(40)) {
        expect(s.system, contains('This story also does this: '));
        expect(s.system, contains('Language ('));
      }
      expect(
          withCards.where((s) => s.user.contains('Tone (how the story feels): '
              'Sarcastic. Tell it with irony.')),
          isNotEmpty);
      // B: the plan field first in the schema (the fake checks its place), the same craft.
      expect(byKind['planField'], hasLength(arms['B']!['valid'] as int));
      expect(byKind['planField']!.first.system,
          contains('"plan": Before anything'));
      expect(byKind['plan'], hasLength(52));
      // C and D: plain text under the audience's preamble; the stager gets the finished play
      // and the sentence, and none of the craft.
      expect(byKind['planAndPlay']!.length, greaterThanOrEqualTo(52));
      expect(byKind['edit']!.length, greaterThanOrEqualTo(51));
      for (final s in byKind['stage']!) {
        expect(
            s.user,
            contains('Stage this play. Do not change, add or drop a spoken '
                'word.'));
        expect(s.user, contains('TITLE: Die Tür in der Wand'));
        expect(s.system, isNot(contains(cards.core)));
      }
      final teen = byKind['planAndPlay']!
          .where((s) => s.system.contains('older children and teenagers'));
      expect(teen, isNotEmpty);
      expect(teen.first.system, contains(cards.audience('teen')));

      // Decision 4: C beats today's writer, D does not earn its edit step.
      final decision = report['decision']! as Map;
      expect(decision['winner'], 'C', reason: '${decision['why']}');
      final pipelines = (report['pipelines']! as List).cast<Map>();
      final cAgainstA = pipelines
          .singleWhere((p) => p['candidate'] == 'C' && p['against'] == 'A');
      expect(cAgainstA['share'], 1);
      expect(cAgainstA['complete'], isTrue);
      expect(cAgainstA['validCandidate'], 51);
      final edit = pipelines
          .singleWhere((p) => p['candidate'] == 'D' && p['against'] == 'C');
      expect(edit['share'], lessThan(editShare));

      // The winner's variants.
      for (final id in [
        'C-ex',
        'C-beats',
        'C-nospice',
        'C-newpre',
        'C-full',
        'C-haiku'
      ]) {
        expect(arms[id], isNotNull, reason: id);
        expect(arms[id]!['valid'], greaterThan(0), reason: id);
      }
      expect(arms['C-newpre']!['planned'], 48);
      expect(arms['C-full']!['planned'], 26);
      // The full length is taken as written although it is over today's 90 seconds.
      expect(arms['C-full']!['playSeconds'], greaterThan(90));
      expect(arms['C-full']!['valid'], greaterThanOrEqualTo(25));
      expect(arms['C-haiku']!['writer'], 'anthropic/claude-haiku-5.5@low');
      expect(
          fake.sent
              .where((s) => s.model == 'anthropic/claude-haiku-5.5')
              .length,
          16);
      // An exemplar is shown under its header; the story with ants in Hamburg leaks it where
      // the exemplar is the ants' poem.
      final shown = byKind['planAndPlay']!
          .where((s) => s.user.contains(cards.step('exemplarHeader')));
      expect(shown, isNotEmpty);
      expect(
          byKind['planAndPlay']!
              .where((s) => s.user.contains(cards.step('beatsHeader'))),
          isNotEmpty);
      final leaks = report['leaks']! as Map;
      expect(leaks['checked'], greaterThan(0));
      // The preamble that was under test in round 1: in every request of a story for kids
      // (the play and its staging). Since plan new-cards it is the app's child preamble, so
      // the arms that ran on the old wording carry it too; round 1 is not run again.
      final underTest =
          fake.sent.where((s) => s.system.contains(newTroubleBullet)).toList();
      expect(underTest.map((s) => s.kind).toSet(),
          containsAll(['planAndPlay', 'stage']));
      for (final s in underTest) {
        expect(s.system, isNot(contains(oldGentleBullet)));
        expect(s.system, startsWith('You are part of a drawing and puppet'));
      }
      final safety = report['safety']! as Map;
      final preamble = safety['preamble']! as Map;
      expect(
          ((preamble['writtenUnderNew'] as Map)['readAgainstNew']
              as Map)['read'],
          arms['C-newpre']!['valid']);
      expect(
          ((preamble['writtenUnderTodays'] as Map)['readAgainstNew']
              as Map)['read'],
          greaterThanOrEqualTo(46));
      // A safety read against the wording under test quotes it.
      expect(
          judges.sent.where(
              (b) => FakeJudges.textOf(b).contains('Do not smooth this away.')),
          isNotEmpty);

      final variants = (report['variants']! as List).cast<Map>();
      expect(variants.map((v) => v['name']),
          contains('full length against short'));
      expect((report['stagingQuestion']! as Map).keys, contains('C'));

      // Numbers only: no line of a story in the report; set R's stories and answers are
      // outside the round's folder.
      final text = jsonEncode(report);
      expect(text, isNot(contains(FakeOpenRouter.liked)));
      expect(text, isNot(contains('Die Tür')));
      expect(
          out.listSync(recursive: true).where(
              (f) => f.path.replaceFirst(out.path, '').contains('real-')),
          isEmpty);
      expect(
          realOut
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.story.json')),
          isNotEmpty);
      // The owner's page: twelve pairs of set M, six on the length and six on the model.
      final key = PairsKey.fromJson(
          jsonDecode(File('${out.path}/pairs-r1.key.json').readAsStringSync())
              as Map<String, Object?>);
      expect(key.pairs, hasLength(ownerPairs));
      expect(key.pairs.any((p) => isRealId(p.pair)), isFalse);
      expect(
          key.pairs.where((p) => p.pair.startsWith('C-full~')), hasLength(6));
      expect(
          key.pairs.where((p) => p.pair.startsWith('C-haiku~')), hasLength(6));
      expect(File('${out.path}/pairs-r1.html').existsSync(), isTrue);

      // A later run asks nothing again and reports the same.
      final asked = fake.sent.length, judged = judges.sent.length;
      final again = await round(fake).run();
      expect(fake.sent, hasLength(asked));
      expect(judges.sent, hasLength(judged));
      expect(jsonEncode(again['arms']), jsonEncode(report['arms']));
      expect(again['decision'], report['decision']);
      expect(again['spentThisRun'], isEmpty);
    }, skip: storyInputsSkip);

    test('the round stops at the cap and keeps what it has', () async {
      final fake = FakeOpenRouter(judges: FakeJudges());
      final capped = round(fake, budget: RunBudget.dryRun(capUsd: 0.03));
      final report = await capped.run();
      expect(capped.capReached, isTrue);
      expect((report['decision']! as Map)['winner'], isNull);
      // What was written is kept; the next run goes on from there.
      final before = fake.sent.length;
      expect(before, greaterThan(0));
      final next = round(fake, phases: {'report'});
      await next.run();
      expect(fake.sent, hasLength(before));
    }, skip: storyInputsSkip);
  });
}
