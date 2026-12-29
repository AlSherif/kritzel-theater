// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'deck_check.dart' show DeckCheck;
import 'signals.dart';
import 'staging.dart';
import 'story_text.dart';

// The free signals (plan quality-harness, T1) on the 39 committed stories (made-up drawings
// only: the 17 test stories and the 22 sample stories) and on small scripts built here. No
// request, no cost. The fixture `committed_stories.json` holds every story's numbers, signals
// and staging; `KRITZEL_UPDATE_FIXTURES=1 flutter test test/eval/story_quality/signals_test.dart`
// rewrites it after a deliberate change.

const _fixture = 'test/eval/fixtures/story_quality/committed_stories.json';

StoryFile _story(List<TimelineStep> timeline,
        {String language = 'de', List<CastMember>? cast}) =>
    StoryFile(
        'built',
        'Built',
        language,
        StoryScript(cast: cast ?? _cast, scenes: [
          // `neutral` as these tests were written (`SceneLook()`'s weather is `clear` since plan
          // light-rig).
          Scene(
              id: 's1',
              onStage: _onStage,
              look: SceneLook(weather: LookIds.neutralWeather),
              timeline: timeline),
        ]));

const _cast = [
  CastMember(id: RoleId('hund'), name: 'Hund', figure: FigureRef('f1')),
  CastMember(id: RoleId('katze'), name: 'Katze', figure: FigureRef('f2')),
];
const _onStage = [
  Placement(role: RoleId('hund'), at: StagePoint(0.3, 0.8)),
  Placement(role: RoleId('katze'), at: StagePoint(0.7, 0.8)),
];
SayStep _say(String role, String text) =>
    SayStep(RoleSpeaker(RoleId(role)), text);
SayStep _tell(String text) => SayStep(const Narrator(), text);

void main() {
  test(
      'a returning line is a sentence or its first words said three times, '
      'not a first word three sentences share', () {
    bool returns(List<String> lines) => DeckCheck.returnsThreeTimes(
        _story([for (final line in lines) _say('hund', line)]));
    expect(
        returns(['Der Hund rennt los. Der Ball rollt weg. Der Mond geht auf.']),
        isFalse);
    expect(returns(['The dog runs.', 'The ball rolls.', 'The moon rises.']),
        isFalse);
    expect(
        returns([
          'Wo ist der Ball? Hier nicht.',
          'Wo ist der Ball? Dort nicht.',
          'Wo ist der Ball jetzt? Da!',
        ]),
        isTrue);
    expect(returns(['Plumps! Nichts.', 'Plumps! Wieder nichts.', 'Plumps!']),
        isTrue);
  });

  final test17 = readStoryFiles(testStoriesDir);
  final sample22 = readStoryFiles(sampleStoriesDir);

  test('the 39 committed stories reproduce the diagnosis\' numbers', () {
    expect(test17, hasLength(17));
    expect(sample22, hasLength(22));
    final tests = SetSignals(test17.map(signalsOf).toList());
    final samples = SetSignals(sample22.map(signalsOf).toList());
    // The cheer ending: 11 of 17 and 12 of 22.
    expect(tests.cheerEndings, 11);
    expect(samples.cheerEndings, 12);
    // Median spoken words 116 and 106 (±2 for tokenisation).
    expect(tests.medianSpokenWords, closeTo(116, 2));
    expect(samples.medianSpokenWords, closeTo(106, 2));
    // The table's other rows: lines, speaking roles, the narrator's share.
    expect(tests.medianLines, 13);
    expect(samples.medianLines, 11.5);
    expect(tests.medianRoles, 3);
    expect(samples.medianRoles, 2);
    expect(tests.narratorShare, closeTo(0.29, 0.015));
    expect(samples.narratorShare, closeTo(0.41, 0.015));
    // Every committed story plays.
    expect(tests.valid, 17);
    expect(samples.valid, 22);
  });

  test('the committed stories\' numbers are the fixture\'s', () {
    Map<String, Object?> set(List<StoryFile> stories) => {
          'signals': SetSignals(stories.map(signalsOf).toList()).toJson(),
          'staging': StagingSignals(stories.map(stagingOf).toList()).toJson(),
          'stories': [
            for (final s in stories)
              {...signalsOf(s).toJson(), 'staging': stagingOf(s).toJson()},
          ],
        };
    final now = {
      'description':
          'The free signals and the staging screen on the committed stories '
              '(test/eval/story_quality/signals_test.dart). Numbers and ids only.',
      'testStories': set(test17),
      'sampleStories': set(sample22),
    };
    final text = '${const JsonEncoder.withIndent('  ').convert(now)}\n';
    if (Platform.environment['KRITZEL_UPDATE_FIXTURES'] == '1') {
      File(_fixture)
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
    expect(jsonDecode(File(_fixture).readAsStringSync()), jsonDecode(text),
        reason: 'KRITZEL_UPDATE_FIXTURES=1 rewrites the fixture');
  });

  test('the cheer ending looks only at the last three lines', () {
    final early = signalsOf(_story([
      _say('hund', 'Hurra, ein Ball!'),
      _say('katze', 'Der gehört mir.'),
      _say('hund', 'Dann hol ihn dir.'),
      _say('katze', 'Zu spät.'),
    ]));
    expect(early.cheerEnding, isFalse);
    final late = signalsOf(_story([
      _say('hund', 'Ein Ball!'),
      _say('katze', 'Der gehört mir.'),
      _say('hund', 'Wir spielen zusammen.'),
      _tell('Und so war es.'),
    ]));
    expect(late.cheerEnding, isTrue);
  });

  test('announce lines: a role says what it is about to do', () {
    expect(isAnnounceLine('Ich gehe jetzt zum Tor.'), isTrue);
    expect(isAnnounceLine('Zuerst gehe ich zum Elefanten.'), isTrue);
    expect(isAnnounceLine('Wir machen dann ein Fest.'), isTrue);
    expect(isAnnounceLine("I'll open the door."), isTrue);
    expect(isAnnounceLine("Wait. Let's look in the box!"), isTrue);
    expect(isAnnounceLine('I am going to count to three.'), isTrue);
    expect(isAnnounceLine('Ich gehe nie wieder hin.'), isFalse);
    expect(isAnnounceLine('Der Ball ist weg!'), isFalse);
    expect(isAnnounceLine('Will you come with me?'), isFalse);
    // The narrator tells; only a role announces.
    final signals = signalsOf(_story([
      _tell('Ich gehe jetzt, sagte der Hund.'),
      _say('hund', 'Ich gehe jetzt zum Fluss.'),
    ]));
    expect(signals.announceLines, 1);
  });

  test('narrator share, roles and lines per role', () {
    final signals = signalsOf(_story([
      _tell('Es war einmal.'),
      _say('hund', 'Wuff.'),
      _say('hund', 'Wuff, wuff.'),
      _say('katze', 'Miau.'),
    ]));
    expect(signals.lines, 4);
    expect(signals.narratorShare, 0.25);
    expect(signals.speakingRoles, 2);
    expect(signals.linesPerRole, {'Hund': 2, 'Katze': 1});
    expect(signals.spokenWords, 7);
  });

  test('a line counts as staged with an action one step away or in its group',
      () {
    final signals = signalsOf(_story([
      const BounceStep(RoleId('hund')),
      _say('hund', 'Eins.'), // after an action
      _say('katze', 'Zwei.'), // nothing near
      _say('katze', 'Drei.'), // before an action
      const MoveStep(RoleId('katze'), StagePoint(0.5, 0.8)),
      const WaitStep(Duration(seconds: 1)),
      _say('hund', 'Vier.'), // a pause is no action
      _say('katze', 'Sechs.'), // before a group with an action
      TogetherStep([
        _say('hund', 'Fünf.'),
        const WiggleStep(RoleId('katze')),
      ]),
    ]));
    expect(signals.lines, 6);
    expect(signals.linesWithAction, 4);
  });

  test('English words in a German story, not in an English one', () {
    final german = signalsOf(_story([
      _say('hund', 'Happy Birthday! Der Kuchen ist gerettet.'),
      _say('katze', 'Okay, cool. Wow!'),
    ]));
    // `happy`, `okay`, `cool` and `wow` are in the Duden; `birthday` is not.
    expect(german.englishWords, ['birthday']);
    final english = signalsOf(
        _story([_say('hund', 'Happy birthday, you!')], language: 'en'));
    expect(english.englishWords, isEmpty);
  });

  test('the repeated-token ratio counts content words that come back', () {
    final signals = signalsOf(_story([
      _say('hund', 'Ball Ball Ball Wiese'),
    ]));
    expect(signals.repeatedTokenRatio, 0.5);
  });

  test('the rough verse check tells clapped rhyme from prose', () {
    final verse = verseSignals([
      'In Hamburg lebten zwei Ameisen,',
      'die wollten nach Australien reisen.',
      'Der Weg war lang, der Tag war heiß,',
      'da gab es erst einmal ein Eis.',
    ]);
    expect(verse.verseLines, 4);
    expect(verse.rhymeShare, greaterThanOrEqualTo(0.5));
    final prose = verseSignals([
      'Der Hund geht über die Wiese und findet nach langer Suche einen Ball.',
      'Die Katze schaut zu.',
      'Dann regnet es, und alle laufen schnell nach Hause zum Ofen.',
    ]);
    expect(prose.rhymeShare, 0);
    expect(prose.beatShare, lessThan(0.5));
    expect(endSound('zwei Ameisen'), endSound('nach Australien reisen'));
    expect(endSound('reisen'), isNot(endSound('laufen')));
    // The same word twice is a repeat, not a rhyme.
    expect(verseSignals(['Hurra, der Ball', 'Da ist der Ball']).rhymeShare, 0);
  });

  test('the plot echo: stories of one cell that say the same', () {
    final a = _story([
      _say('hund', 'Der rote Ball rollt in den tiefen Fluss.'),
      _say('katze', 'Schnell, hol das lange Netz!'),
    ]);
    final same = _story([
      _say('katze', 'Der rote Ball rollt in den tiefen Fluss.'),
      _say('hund', 'Schnell, hol das lange Netz!'),
    ]);
    final other = _story([
      _say('hund', 'Im Keller wohnt ein müdes Gespenst.'),
      _say('katze', 'Es sammelt alte Knöpfe.'),
    ]);
    expect(wordOverlap(a, same), 1);
    expect(wordOverlap(a, other), 0);
    expect(plotEcho([a, same, other]), closeTo(1 / 3, 1e-9));
    expect(plotEcho([a]), 0);
    // Another language shares no words: not compared.
    final english =
        _story([_say('hund', 'The red ball rolls away.')], language: 'en');
    expect(plotEcho([a, english]), 0);
  });

  test('the story text: title, speakers, stage business in brackets', () {
    final story = _story([
      const StageEffectStep(EffectId('weather:rain')),
      _tell('Es regnet.'),
      const BounceStep(RoleId('hund')),
      _say('hund', 'Wuff!'),
      const ExitStep(RoleId('katze'), toward: StageDirection.left),
    ]);
    final staged =
        storyText(story.script, title: 'Regen', language: story.language);
    expect(
        staged,
        'Regen\n\nScene 1\n[weather rain]\nErzähler: Es regnet.\n'
        '[Hund bounces]\nHund: Wuff!\n[Katze leaves to the left]\n');
    final heard = storyText(story.script,
        title: 'Regen', language: story.language, stage: false);
    expect(heard, 'Regen\n\nErzähler: Es regnet.\nHund: Wuff!\n');
    final judged = JudgedText.ofStory(story);
    expect(judged.text, isNot(contains('[')));
    expect(judged.stageText, contains('[Hund bounces]'));
    expect(judged.words, 6);
  });

  group('per drawing (plan eval-inputs)', () {
    test('a play where only the narrator speaks is counted, a mute one not',
        () {
      expect(narratorOnly(_story([_tell('Es war einmal.'), _tell('Ende.')])),
          isTrue);
      expect(
          narratorOnly(_story([_tell('Es war einmal.'), _say('hund', 'Wau')])),
          isFalse);
      expect(narratorOnly(_story(const [BounceStep(RoleId('hund'))])), isFalse);
      // A line inside a group counts.
      expect(
          narratorOnly(_story([
            _tell('Es war einmal.'),
            TogetherStep(
                [_say('katze', 'Miau'), const BounceStep(RoleId('hund'))]),
          ])),
          isFalse);
    });

    test('a thing with lines is named by its role, an actor is not', () {
      final story = _story([
        _say('hund', 'Wau'),
        _say('feuer', 'Knister, ich bin das Feuer.'),
        _tell('Die Katze schweigt.'),
      ], cast: const [
        ..._cast,
        CastMember(
            id: RoleId('feuer'), name: 'Flämmchen', figure: FigureRef('f3')),
        CastMember(id: RoleId('uhr'), name: 'Uhr', figure: FigureRef('f4')),
      ]);
      // f3 and f4 are things; only the one with a line is named.
      expect(thingsWithLines(story, {'f3', 'f4'}), ['Flämmchen']);
      expect(thingsWithLines(story, const {}), isEmpty);
    });

    test('sameness: the three plot words most plays share', () {
      final same = samenessOf([
        'The dog hides under the table and steals the candles.',
        'Under the table the dog waits. The candles go out.',
        'The dog sits under the table. Candle wax drips.',
        'The dog flies to the moon in a rocket.',
      ], given: [
        'the dog',
        'a birthday party'
      ]);
      expect(same.stories, 4);
      // "dog" is the order's own word and no mark; "candle" and "candles" are one.
      expect([for (final m in same.marks) m.$1], isNot(contains('dog')));
      expect(same.marks.first.$2, 3);
      expect({for (final m in same.marks.take(2)) m.$1}, {'candle', 'table'});
      expect(same.withAllMarks, lessThanOrEqualTo(3));
      // Fewer than three plays: no sameness to speak of.
      expect(samenessOf(['one two', 'one two']).share, 0);
    });
  });
}
