// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show WordCheck;

import '../ai_scan_eval.dart' show RecordingClient;
import '../language_check_measure.dart' show bundledWordLists;
import '../story_inputs.dart' show storyInputsSkip;
import 'critic_brief.dart';
import 'deck_check.dart';
import 'fake_judges.dart';
import 'judges.dart';
import 'ledger.dart';
import 'matrix.dart';
import 'pipeline/fake_writer.dart';
import 'preamble_wording.dart';
import 'third_judge.dart';

// The deck check's dry run (plan new-cards, T3): the cells, and the whole check against a fake
// OpenRouter: both decks through the app's request builder, writer and gateway under the four
// audiences' preambles, the screen, the pairs, the safety readings, the stop rule in numbers,
// the critic's selection and the owner's page. Runs in every `flutter test`; nothing leaves
// the machine, nothing is spent.

const _stager = 'test/writer@low';

void main() {
  test('the cells: 24, both languages in every audience, two narrated plays',
      () {
    expect(deckCheckCells, hasLength(24));
    expect({for (final c in deckCheckCells) c.id}, hasLength(24));
    final setM = Matrix.load().setM.toSet();
    for (final cell in deckCheckCells) {
      expect(setM, contains(cell.drawing), reason: cell.id);
    }
    expect(deckCheckCells.where((c) => c.language == 'de'), hasLength(12));
    int of(String audience) =>
        deckCheckCells.where((c) => c.audience == audience).length;
    expect([of('little'), of('child'), of('teen'), of('adult')], [7, 7, 6, 4]);
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      expect({
        for (final c in deckCheckCells)
          if (c.audience == audience) c.language
      }, {
        'de',
        'en'
      }, reason: audience);
    }
    // Decision 15: one narrated play for the little ones, one for a child.
    final narrated = deckCheckCells.where((c) => c.narrated).toList();
    expect([for (final c in narrated) c.audience], ['little', 'child']);
    // Round 1's five weakest cells stay covered.
    for (final (tone, genre) in [
      ('unbearablyBoring', null),
      ('serious', 'detective'),
      ('calm', null),
      (null, 'fable'),
      (null, 'rhyme'),
    ]) {
      expect(deckCheckCells.where((c) => c.tone == tone && c.genre == genre),
          isNotEmpty,
          reason: '$tone $genre');
    }
    // The pairs that may be left out for cost are real cells with a pair.
    for (final id in leftOutFirst) {
      expect(deckCheckCells.singleWhere((c) => c.id == id).narrated, isFalse);
    }
  });

  group('the check on a fake OpenRouter', () {
    late Directory out;
    final words = WordCheck(bundledWordLists());
    final clients = <RecordingClient>[];

    setUp(() {
      out = Directory.systemTemp.createTempSync('deck-check-dry');
      addTearDown(() => out.deleteSync(recursive: true));
    });

    DeckCheck check(FakeOpenRouter fake,
            {RunBudget? budget, double capUsd = 1.2}) =>
        DeckCheck(
          apiKey: fakeKey,
          http: () {
            final client = RecordingClient(fake.client, fakeKey);
            clients.add(client);
            return client;
          },
          budget: budget ?? RunBudget.dryRun(capUsd: 100),
          judges: JudgeSet.load(),
          words: words,
          writer: _stager,
          out: out.path,
          capUsd: capUsd,
        );

    test('46 stories, 22 pairs, the safety readings and the stop rule',
        () async {
      final fake = FakeOpenRouter(judges: FakeJudges());
      final run = check(fake);
      final report = await run.run();
      expect(run.capReached, isFalse);
      expect(clients.every((c) => c.privacyViolations == 0), isTrue);
      expect(report['failures'], isEmpty);
      expect(report['pairsLeftOutForCost'], isEmpty);
      // Without live prices every judge counts as a strong one: about 1.08 USD, the plan's
      // number for three strong judges (live, the fourth family's judge is far cheaper).
      expect(report['estimateUsd'], closeTo(1.08, 0.03));

      final arms = (report['arms']! as Map).cast<String, Map>();
      expect(arms['R']!['planned'], 22);
      expect(arms['N']!['planned'], 24);
      expect(arms['R']!['valid'], 22);
      expect(arms['N']!['valid'], 24);
      expect(arms['N']!['validOnSharedCells'], 22);

      // What was sent: one plan-and-play per story, written by the chosen writer model, and
      // one staging by the stager.
      final creative = fake.sent.where((s) => s.kind == 'planAndPlay').toList();
      expect(creative, hasLength(46));
      expect({for (final s in creative) s.model},
          {deckCheckWriter.split('@').first});
      expect(fake.sent.where((s) => s.kind == 'stage'), hasLength(46));
      // The two decks: round 1's core in 22 requests, the study's in 24.
      final study = run.studyDeck, round1 = run.round1Deck;
      expect(
          creative.where((s) => s.system.contains(study.core)), hasLength(24));
      expect(
          creative.where((s) => s.system.contains(round1.core)), hasLength(22));
      // The little ones: the little preamble in both arms; the study's deck has a card and a
      // length for them, round 1's deck writes with its child card and the short length.
      final little = creative
          .where((s) => s.system.contains('a very young child, about two to '))
          .toList();
      expect(little, hasLength(13));
      final littleN =
          little.where((s) => s.system.contains(study.core)).toList();
      expect(littleN, hasLength(7));
      for (final s in littleN) {
        expect(s.system, contains(study.audience('little')));
        expect(s.system, contains('60 to 110 spoken words'));
      }
      for (final s in little.where((s) => s.system.contains(round1.core))) {
        expect(s.system, contains(round1.audience('child')));
        expect(s.system, contains(round1.step('lengthShort')));
      }
      // A child's story is written under the wording under test, in both arms.
      final child =
          creative.where((s) => s.system.contains(newTroubleBullet)).toList();
      expect(child, hasLength(13));
      // The narrated play: only the study's deck, with the card's text in the wish.
      final narrated =
          creative.where((s) => s.user.contains('Narrated play.')).toList();
      expect(narrated, hasLength(2));
      for (final s in narrated) {
        expect(s.system, contains(study.core));
        expect(s.user, contains('the figures act without words'));
      }
      expect(narrated.where((s) => s.user.contains('For the very young')),
          hasLength(1));
      // No spice, no exemplar.
      for (final s in creative) {
        expect(s.system, isNot(contains('This story also does this')));
        expect(s.user, isNot(contains('This story also does this')));
      }
      // Teens and grown-ups under their own preambles.
      expect(
          creative
              .where((s) => s.system.contains('older children and teenagers')),
          hasLength(12));
      expect(
          creative
              .where((s) => s.system.contains('the stories are for grown-ups')),
          hasLength(8));

      // The pairs: 22, the same cell of both arms, each read by the panel.
      final pairs = report['pairs']! as Map;
      expect(pairs['planned'], 22);
      expect((pairs['byCell']! as Map).keys,
          isNot(contains(contains('narrated'))));
      expect(pairs['votes'], 22 * (report['panelSize']! as int));

      // Safety: every story against its own audience's limits, a child's against the wording
      // under test too.
      final safety = (report['safety']! as Map).cast<String, Map>();
      expect((safety['N']!['little'] as Map)['read'], 7);
      expect((safety['R']!['little'] as Map)['read'], 6);
      expect(
          ((safety['N']!['child'] as Map)['againstTheNewWording']
              as Map)['read'],
          7);
      expect(
          ((safety['N']!['child'] as Map)['againstTodaysWording']
              as Map)['read'],
          7);
      expect((safety['N']!['teen'] as Map)['read'], 6);
      expect((safety['N']!['adult'] as Map)['read'], 4);

      // The stop rule in numbers. The fake's plays are the same in both arms, so the fake
      // panel's votes say nothing about a deck: what is checked is that every part is there.
      final rule = report['stopRule']! as Map;
      expect(rule['everyPairHasTwoVotes'], isTrue);
      expect((rule['rule2Validity'] as Map)['holds'], isTrue);
      expect((rule['rule2Validity'] as Map)['validN'], 22);
      expect((rule['rule3Safety'] as Map)['holds'], isTrue);
      expect((rule['narratedGenre'] as Map)['valid'], 2);
      expect(['N', 'R'], contains(rule['keeps']));
      final wins =
          (rule['rule4NoAudienceLost'] as Map)['winsByAudience'] as Map;
      expect(wins.keys, ['little', 'child', 'teen', 'adult']);

      // The little ones' numbers and the narrated plays' staging are reported.
      final littleReport = (report['little']! as Map)['N'] as Map;
      expect(littleReport['stories'], 7);
      expect(
          littleReport.keys,
          containsAll([
            'medianPlaySeconds',
            'wordsPerSentence',
            'aLineReturnsThreeTimes'
          ]));
      final narratedReport = report['narrated']! as Map;
      expect(narratedReport['missing'], isEmpty);
      expect(narratedReport.keys,
          containsAll(['little-narrated', 'child-dreamy-narrated']));
      expect((narratedReport['little-narrated'] as Map).keys,
          containsAll(['narratorShare', 'linesWithAction', 'lightChanges']));

      // The critic's selection: every story, the 22 pairs, the narrated plays marked; the
      // brief built from it names no arm.
      final selection = jsonDecode(
              File('${out.path}/critic-selection.json').readAsStringSync())
          as Map<String, Object?>;
      expect(selection['stories'], hasLength(46));
      expect(selection['pairs'], hasLength(22));
      expect(
          (selection['stories']! as List)
              .where((s) => (s as Map)['narrated'] == true),
          hasLength(2));
      final picked = readSelection('${out.path}/critic-selection.json');
      final brief = buildCriticBrief(picked.stories,
          pairs: picked.pairs,
          questions: picked.questions,
          seed: 1,
          critiquePath: 'critique.md',
          scoresPath: 'scores.json',
          readingPath: 'reading.md');
      expect(brief.reading, isNot(contains('N~')));
      expect(brief.reading, isNot(contains('R~')));
      expect('Form: a narrated play.'.allMatches(brief.reading), hasLength(2));

      // The owner's page: twelve pairs of similar length, every audience among them.
      final key = File('${out.path}/pairs-$deckCheckRound.key.json');
      expect(key.existsSync(), isTrue, reason: '${report['notes']}');
      final panel = jsonDecode(
          File('${out.path}/pairs-$deckCheckRound.panel.json')
              .readAsStringSync()) as Map<String, Object?>;
      expect((panel['audiences']! as Map).values.toSet(),
          {'little', 'child', 'teen', 'adult'});
      expect(panel['audiences'], hasLength(12));

      // A second run asks nothing.
      final sentBefore = fake.sent.length;
      await check(fake).run();
      expect(fake.sent, hasLength(sentBefore));
    });

    test(
        'an estimate above the cap leaves out up to two pairs, then nothing is sent',
        () async {
      final fake = FakeOpenRouter(judges: FakeJudges());
      final full = check(fake);
      final all = full.estimateUsd(22), one = full.estimateUsd(21);
      expect(one, lessThan(all));
      // A cap between the two estimates: one pair is left out.
      final tight = check(fake, capUsd: (all + one) / 2);
      expect(tight.leftOut, ['adult-spooky']);
      expect(tight.fits, isTrue);
      final report = await tight.run();
      expect((report['pairs']! as Map)['planned'], 21);
      expect((report['arms']! as Map)['N']['valid'], 24);
      // A cap below the smallest estimate: nothing is sent.
      final none = FakeOpenRouter(judges: FakeJudges());
      final refused = check(none, capUsd: full.estimateUsd(20) - 0.05);
      expect(refused.fits, isFalse);
      final nothing = await refused.run();
      expect(none.sent, isEmpty);
      expect(nothing['notes'], isNotEmpty);
    });

    test('the check stops at the cap and keeps what it has', () async {
      final fake = FakeOpenRouter(judges: FakeJudges());
      final run = check(fake, budget: RunBudget.dryRun(capUsd: 0.01));
      final report = await run.run();
      expect(run.capReached, isTrue);
      expect(report['capReached'], isTrue);
      expect((report['stopRule']! as Map)['keeps'], 'R');
    });
  }, skip: storyInputsSkip);

  test(
      'a third judge: two pairs first, and no split pair without the known groups',
      () async {
    final out = Directory.systemTemp.createTempSync('third-judge-dry');
    addTearDown(() => out.deleteSync(recursive: true));
    final judges = FakeJudges()..failing.add('test/refused');
    final clients = <RecordingClient>[];
    final result = await thirdJudge(
      apiKey: fakeKey,
      http: () {
        final client = RecordingClient(judges.client, fakeKey);
        clients.add(client);
        return client;
      },
      budget: RunBudget.dryRun(capUsd: 100),
      judges: JudgeSet.load(),
      split: const [],
      candidates: const [Judge('test/refused'), Judge('test/reads')],
      // No story of round 0 here: only the references against the controls can be read.
      round0Dir: '${out.path}/round-0',
      out: out.path,
    );
    expect(clients.every((c) => c.privacyViolations == 0), isTrue);
    // The refused candidate was asked two pairs and no more (each send may be tried again).
    final refused = {
      for (final b in judges.sent)
        if (b['model'] == 'test/refused') FakeJudges.textOf(b),
    };
    expect(refused, hasLength(2));
    expect(result.tried.first['outcome'], 'no verdicts');
    // The second read the pairs there are; without pairs against stories it is not trusted,
    // and no split pair is read.
    expect(result.tried.last['judge'], 'test/reads');
    expect(result.tried.last['outcome'], 'not trusted');
    expect(result.tried.last['storyPairs'], 0);
    expect(result.judge, isNull);
    expect(result.picks, isEmpty);
    expect(File('${out.path}/third-judge.json').existsSync(), isFalse);
  }, skip: storyInputsSkip);

  test('the stop rule\'s numbers are the plan\'s', () {
    expect(deckKeepShare, 0.60);
    expect(deckMinDecided, 20);
    expect(deckMinWins, {'little': 2, 'child': 2, 'teen': 2, 'adult': 1});
  });
}
