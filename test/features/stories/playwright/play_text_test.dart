// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/playwright/data/plan_text.dart';
import 'package:kritzel_theater/features/stories/playwright/data/play_text.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

/// The playwright's answers read (plan writer-pipeline, T1): the plan's labels and the play's
/// lines, on two answers round 1 kept for the made-up night camp drawing (English and German)
/// and on the shapes models wrote beside the asked one.
String _fixture(String name) =>
    File('test/features/stories/playwright/fixtures/$name').readAsStringSync();

void main() {
  group('the plan', () {
    test('every label of the plan prompt is read, in English and German', () {
      final en =
          readPlan(splitAtMarker(_fixture('plan-and-play.en.txt')).before);
      expect(en.premises, contains('marshmallow stick'));
      expect(en.obvious, startsWith('Number 1'));
      expect(en.choice, startsWith('Number 3'));
      expect(en.want, startsWith('The girl wants to find'));
      expect(en.obstacle, contains('poking with his stick'));
      expect(en.turn, contains('lantern'));
      expect(en.cost, contains('charred'));
      expect(en.lastImage, startsWith('A tiny lantern'));
      expect(en.runningElement, contains('Check the paws'));
      expect(en.voices.keys,
          ['das Mädchen', 'der Junge', 'die Katze', 'das Lagerfeuer']);
      expect(en.voices['die Katze'], startsWith('Haughty'));
      expect(en.beats, hasLength(6));
      expect(en.beats[1], startsWith('BUT the boy insists'));
      expect(en.title, 'The Case of the Creeping Coal');
      expect(en.extras, isEmpty);

      final de =
          readPlan(splitAtMarker(_fixture('plan-and-play.de.txt')).before);
      // A title on the line after its label.
      expect(de.title, 'Feuer aus dem Weg');
      expect(de.beats, hasLength(6));
      expect(de.want, startsWith('Der Junge will am Feuer wachen'));
      expect(de.text, startsWith('PREMISES:'));
      expect(planProblems(de), isEmpty);
    });

    test('an unknown label is kept, a missing one is empty', () {
      final plan = readPlan('**WANT:** the kite\n'
          'SECRET: the wind is a liar\nand it knows\n'
          'BEATS:\n- It flies.\n- BUT it tears.\n'
          'TITLE: "Up"');
      expect(plan.want, 'the kite');
      expect(plan.extras, {'SECRET': 'the wind is a liar\nand it knows'});
      expect(plan.obstacle, '');
      expect(plan.voices, isEmpty);
      expect(plan.beats, ['It flies.', 'BUT it tears.']);
      expect(plan.title, 'Up');
      expect(planProblems(plan), isEmpty);
    });

    test(
        'a name alone, what the figure does, then its words: the words are '
        'spoken, the business stays before them', () {
      final play = readPlay('TITLE: Five\n'
          '[Afternoon; candles]\n'
          'Mika:\n'
          '[Mika, the child in green ("Kind in Grün"), puffs out his cheeks]\n'
          'Nicht wackeln! Ich puste alle aus.\n'
          'Ganz allein!\n'
          '[the dog sneezes]\n'
          'Bello: Hatschi!\n'
          'Lasse:\n'
          '[Lasse points]\n')!;
      expect([
        for (final line in play.lines) (line.speaker, line.text),
      ], [
        ('Mika', 'Nicht wackeln! Ich puste alle aus.'),
        ('Mika', 'Ganz allein!'),
        ('Bello', 'Hatschi!'),
      ]);
      expect(
          play.text.split('\n'),
          containsAllInOrder([
            '[Mika, the child in green ("Kind in Grün"), puffs out his cheeks]',
            'Mika: Nicht wackeln! Ich puste alle aus.',
            'Mika: Ganz allein!',
            '[the dog sneezes]',
            'Bello: Hatschi!',
            // A name that no line follows is kept as written, after its business.
            '[Lasse points]',
            '[Lasse:]',
          ]));
    });

    test(
        'the plan step\'s labels since plan new-cards (STAKES, QUESTION, PLANT, '
        'CHANGE) are kept beside the known ones', () {
      final plan = readPlan('WANT: the cake\n'
          'STAKES: the candles burn down\n'
          'QUESTION: who took the knife?\n'
          'PLANT: the dog\'s bib, a joke in scene one\n'
          'CHANGE: she shares\n'
          'RUNNING ELEMENT: the counting\n'
          'VOICES:\nMila: short, bossy\n'
          'BEATS:\n- One.\n- BUT two.\nTITLE: Five');
      expect(plan.want, 'the cake');
      expect(plan.extras, {
        'STAKES': 'the candles burn down',
        'QUESTION': 'who took the knife?',
        'PLANT': 'the dog\'s bib, a joke in scene one',
        'CHANGE': 'she shares',
      });
      expect(plan.runningElement, 'the counting');
      expect(plan.voices, {'Mila': 'short, bossy'});
      expect(planProblems(plan), isEmpty);
    });

    test('a name in capitals among the voices is a voice, not a label', () {
      final plan = readPlan('VOICES:\nMIMI: quick, sly\nBEATS:\n1. One.');
      expect(plan.voices, {'MIMI': 'quick, sly'});
      expect(plan.extras, isEmpty);
    });

    test('a plan without beats or a title is a problem', () {
      expect(planProblems(readPlan('WANT: a cake')), hasLength(2));
      expect(planProblems(readPlan('TITLE: Cake\nWANT: it')), hasLength(1));
      // What stands before the first label is kept.
      expect(readPlan('Here is my plan.\nWANT: it').extras[''],
          'Here is my plan.');
    });
  });

  group('the play', () {
    test('speakers, lines, stage business and scenes are read (English)', () {
      final split = splitAtMarker(_fixture('plan-and-play.en.txt'));
      final play = readPlay(split.play)!;
      expect(play.title, 'The Case of the Creeping Coal');
      expect(play.scenes, hasLength(2));
      expect(play.lines, hasLength(16));
      expect(
          play.firstLine,
          const PlayLine(null,
              'Midnight on the moss. A serious crime has occurred: someone is shrinking the campfire.'));
      expect(
          play.lines[1],
          const PlayLine(
              'das Mädchen', 'Half the red coals are gone. Check the paws!'));
      expect(play.scenes.first[1], isA<StageBusiness>());
      expect((play.scenes.first[1] as StageBusiness).text,
          'das Mädchen marches in, shining die Laterne at das Lagerfeuer');
      expect(play.sceneOfLine.where((s) => s == 1), hasLength(7));
      expect(speakersOf(play),
          ['das Mädchen', 'die Katze', 'der Junge', 'das Lagerfeuer']);
      // The play as text reads back to itself.
      final again = readPlay(play.text)!;
      expect(again.lines, play.lines);
      expect(again.text, play.text);
    });

    test('a German play; the lines are numbered for the stager', () {
      final play =
          readPlay(splitAtMarker(_fixture('plan-and-play.de.txt')).play)!;
      expect(play.title, 'Feuer aus dem Weg');
      expect(play.lines, hasLength(13));
      expect(play.words, 122);
      final numbered = play.numberedText.split('\n');
      expect(numbered.first, 'TITLE: Feuer aus dem Weg');
      expect(numbered[1], startsWith('L1 Narrator: Eine Nacht im Zelt!'));
      expect(
          numbered[2], '[das Zelt stands quiet under der Mond and the stars]');
      expect(
          numbered.where((l) => RegExp(r'^L\d+ ').hasMatch(l)), hasLength(13));
      expect(numbered.last, startsWith('['));
    });

    test('the shapes models write beside the asked one', () {
      final play = readPlay('Sure, here it is.\n```\n'
          '## TITEL: „Der Drachen“\n'
          '**Erzähler:** Es war windig.\n'
          '---\n'
          'Mimi: Halt ihn fest!\n'
          '\n'
          'Der Drachen reißt sich los.\n'
          '———\n'
          '[Regen]\n'
          '```')!;
      expect(play.title, 'Der Drachen');
      expect(play.lines, const [
        PlayLine(null, 'Es war windig.'),
        PlayLine('Mimi', 'Halt ihn fest!')
      ]);
      // A line that is no speech is kept as stage business; business after the last break
      // joins the last scene.
      expect(play.scenes, hasLength(2));
      expect(play.scenes.last.whereType<StageBusiness>().map((b) => b.text),
          ['Der Drachen reißt sich los.', 'Regen']);
    });

    test('a verse runs on below its speaker; a speaker alone on its line', () {
      final ranOn = <String>[];
      final play = readPlay(
          'TITLE: Wer schläft?\n'
          'Narrator: Der Mond steht still, die Nacht beginnt,\n'
          'nun schlafen Hund und Katz und Kind!\n'
          '[the girl walks to the tent]\n'
          'The tent shivers.\n'
          'das Mädchen:\n'
          'Ich bin so müd, ich will hinein!\n'
          'Lass mich ins Zelt, lass das mal sein!\n'
          '\n'
          'Erzähler:\n'
          '\n'
          'Gute Nacht.\n'
          'die Katze:\n'
          '---\n'
          'der Junge: Schlaf gut.\n',
          ranOn: ranOn)!;
      expect(play.scenes.first.map((item) => '$item'), [
        'Narrator: Der Mond steht still, die Nacht beginnt,',
        'Narrator: nun schlafen Hund und Katz und Kind!',
        '[the girl walks to the tent]',
        // Below stage business: not a speech.
        '[The tent shivers.]',
        'das Mädchen: Ich bin so müd, ich will hinein!',
        'das Mädchen: Lass mich ins Zelt, lass das mal sein!',
        'Narrator: Gute Nacht.',
        // A name no line follows is kept as it was written.
        '[die Katze:]',
      ]);
      expect(play.scenes.last, const [PlayLine('der Junge', 'Schlaf gut.')]);
      // A line that runs on below a speech is a guess; the first below a name alone is not.
      expect(ranOn, [
        'nun schlafen Hund und Katz und Kind!',
        'Lass mich ins Zelt, lass das mal sein!',
      ]);
      expect(ranOnProblem(ranOn), startsWith('2 lines have neither'));
      expect(ranOnProblem(['a']), startsWith('a line has neither a speaker'));
      expect(ranOnProblem(['a', 'b']), startsWith('2 lines have neither'));
      expect(ranOnProblem(const []), isNull);
    });

    test('no title or no spoken line is no play', () {
      expect(readPlay('Narrator: Hello.'), isNull);
      expect(readPlay('TITLE: Empty\n[nothing]'), isNull);
      expect(readPlay(''), isNull);
    });

    test('an answer without the marker is split at its last title line', () {
      final split =
          splitAtMarker('WANT: x\nTITLE: The plan\n\nTITLE: The play\n'
              'Narrator: Hello.');
      expect(split.before, 'WANT: x\nTITLE: The plan');
      expect(readPlay(split.play)!.title, 'The play');
      // One title only: the whole answer is the play.
      expect(splitAtMarker('TITLE: A\nNarrator: B').before, '');
    });
  });

  group('the checks', () {
    final play = readPlay('TITLE: T\nNarrator: Once upon a time.\n'
        'Mimi: Where is my ball?\nBello: Woof.')!;
    PlayCommission commission(
            {List<CommissionLine> own = const [],
            List<CommissionFigure>? figures,
            String audience = 'child',
            PlayLength? length}) =>
        PlayCommission(
            language: 'en',
            ownLines: own,
            audience: audience,
            length: length,
            figures: figures ??
                [
                  CommissionFigure(name: 'Mimi'),
                  CommissionFigure(name: 'Bello')
                ]);

    // The checks without the one on a play far too short (the group's play is a few lines).
    List<String> problemsOf(Play play, PlayCommission commission) => [
          for (final problem in playProblems(play, commission))
            if (!problem.contains('write the whole play')) problem,
        ];

    test('own lines are kept word for word, in their order', () {
      expect([
        for (final line in lostOwnLines(
            play,
            commission(own: [
              CommissionLine(' Where is my ball? ', speakers: const ['Mimi']),
              CommissionLine('Once upon a time.'),
              CommissionLine('Woof', speakers: const ['Bello']),
            ])))
          line.text,
      ], [
        'Once upon a time.',
        'Woof'
      ]);
      expect(problemsOf(play, commission()), isEmpty);
      expect(
          problemsOf(play, commission(own: [CommissionLine('Gone.')])).single,
          contains('"Gone." (Narrator) is missing or changed'));
    });

    test('an own line is said by whom it was given to (ADR-0044)', () {
      List<String> misgiven(CommissionLine line,
              {List<CommissionFigure>? figures}) =>
          [
            for (final l in misgivenOwnLines(
                play, commission(own: [line], figures: figures)))
              l.text,
          ];
      const ball = 'Where is my ball?';
      // The right speaker, upper and lower case aside.
      expect(misgiven(CommissionLine(ball, speakers: const ['mimi'])), isEmpty);
      // Another figure of the commission.
      expect(misgiven(CommissionLine(ball, speakers: const ['Bello'])), [ball]);
      // "One of": met by any of them, not met by another.
      expect(misgiven(CommissionLine(ball, speakers: const ['Bello', 'Mimi'])),
          isEmpty);
      expect(
          misgiven(CommissionLine(ball, speakers: const ['Bello', 'Rex']),
              figures: [
                CommissionFigure(name: 'Mimi'),
                CommissionFigure(name: 'Bello'),
                CommissionFigure(name: 'Rex'),
              ]),
          [ball]);
      // The narrator's line by a figure, a figure's line by the narrator.
      expect(misgiven(CommissionLine(ball)), [ball]);
      expect(
          misgiven(
              CommissionLine('Once upon a time.', speakers: const ['Mimi'])),
          ['Once upon a time.']);
      // "Anyone": any figure; the narrator only when the commission has no figure.
      expect(misgiven(CommissionLine(ball, anyone: true)), isEmpty);
      expect(misgiven(CommissionLine('Once upon a time.', anyone: true)),
          ['Once upon a time.']);
      expect(
          misgiven(CommissionLine('Once upon a time.', anyone: true),
              figures: const []),
          isEmpty);
      // And in a scene where no figure speaks: nobody may be on stage there.
      final quiet = readPlay('TITLE: T\nNarrator: Once upon a time.\n---\n'
          'Mimi: Where is my ball?\nNarrator: The end.')!;
      expect(
          misgivenOwnLines(
              quiet,
              commission(own: [
                CommissionLine('Once upon a time.', anyone: true),
                CommissionLine('The end.', anyone: true),
              ])).map((l) => l.text),
          ['The end.']);
      // A speaker the commission doesn't list may be the figure in the story's language.
      expect(
          misgiven(CommissionLine(ball, speakers: const ['Katze']),
              figures: [CommissionFigure(name: 'Katze')]),
          isEmpty);
      // A lost line is lost, not misgiven; the problem names who should say it.
      expect(
          misgiven(CommissionLine('Gone.', speakers: const ['Mimi'])), isEmpty);
      expect(
          problemsOf(
              play,
              commission(own: [
                CommissionLine(ball, speakers: const ['Bello', 'Rex'])
              ])).single,
          'the family\'s line "Where is my ball?" is said by the wrong '
          'speaker: it is said by one of Bello, Rex (you choose who fits)');
      // A change round may give it to somebody else: the family may have asked for that.
      expect(
          playProblems(
              play,
              commission(own: [
                CommissionLine(ball, speakers: const ['Bello'])
              ]),
              revising: true),
          isEmpty);
    });

    test('where the lines are said: a fitting place first, never losing a line',
        () {
      const spoken = ['Hi', ' Hi ', 'Bye', 'Hi'];
      expect(linesSaidAt(const ['Hi', 'Bye'], spoken), [0, 2]);
      expect(linesSaidAt(const ['Bye', 'No', 'Hi'], spoken), [2, null, 3]);
      expect(
          linesSaidAt(const ['Hi', 'Bye'], spoken, fits: (line, at) => at != 0),
          [1, 2]);
      // The last "Hi" would fit, but "Bye" would be lost: the first one is kept.
      expect(
          linesSaidAt(const ['Hi', 'Bye'], spoken,
              fits: (line, at) => line == 1 || at == 3),
          [0, 2]);
      expect(linesSaidAt(const [], spoken, fits: (line, at) => false), isEmpty);
      expect(linesSaidAt(const ['Hi'], const [], fits: (line, at) => true),
          [null]);
    });

    test('who says an own line, as a request names it', () {
      expect(CommissionLine('x').saidBy('Narrator'), 'Narrator');
      expect(CommissionLine('x', speakers: const ['Mimi']).saidBy('N'), 'Mimi');
      expect(CommissionLine('x', speakers: const ['A', 'B']).saidBy('N'),
          'one of A, B (you choose who fits)');
      expect(
          CommissionLine('x', anyone: true).saidBy('N'),
          'any figure (you choose who fits; the narrator only when no figure '
          'is on stage)');
    });

    test('the length band with its tolerance; the little ones have their own',
        () {
      Play words(int n) => Play('T', [
            [PlayLine(null, List.filled(n, 'word').join(' '))]
          ]);
      expect(maxWordsOf(commission()), 172);
      expect(maxWordsOf(commission(length: PlayLength.full)), 460);
      expect(
          maxWordsOf(commission(audience: 'little', length: PlayLength.full)),
          126);
      expect(playProblems(words(172), commission(figures: [])), isEmpty);
      // Far too short is asked again too: less than half the band's fewest words.
      expect(minWordsOf(commission()), 55);
      expect(minWordsOf(commission(audience: 'little')), 30);
      expect(minWordsOf(commission(length: PlayLength.full)), 125);
      expect(playProblems(words(55), commission(figures: [])), isEmpty);
      expect(playProblems(words(54), commission(figures: [])).single,
          'the play has only 54 spoken words: write the whole play, 110 to 150 spoken words');
      expect(playProblems(words(173), commission(figures: [])).single,
          contains('173 spoken words: at most 150'));
      expect(
          playProblems(
              words(300), commission(length: PlayLength.full, figures: [])),
          isEmpty);
    });

    test('who speaks', () {
      // A translated name is no problem, and neither is a thing or the scenery that speaks:
      // any figure may be given lines (ADR-0015, the reversal of 2026-12-29).
      expect(
          problemsOf(
              play, commission(figures: [CommissionFigure(name: 'Igel')])),
          isEmpty);
      for (final part in CastPart.values) {
        expect(
            problemsOf(
                play,
                commission(figures: [
                  CommissionFigure(name: 'Mimi'),
                  CommissionFigure(name: 'bello', part: part),
                ])),
            isEmpty,
            reason: part.name);
      }
      expect(problemsOf(play, commission(figures: [])).single,
          contains('only the narrator speaks'));
      final crowd = Play('T', [
        [for (var i = 0; i < 7; i++) PlayLine('F$i', 'Hi.')]
      ]);
      expect(
          problemsOf(crowd, commission(figures: [CommissionFigure(name: 'F0')]))
              .single,
          '7 figures speak: at most 6');
    });

    test(
        'a play beyond the stage\'s limits is brought within them, every word kept',
        () {
      // Seven speakers: the one with the fewest lines (the later of two) is the narrator's.
      final crowd = Play('T', [
        [
          for (var i = 0; i < 7; i++) PlayLine('F$i', 'Hi $i.'),
          for (var i = 0; i < 5; i++) PlayLine('F$i', 'Again $i.'),
          const PlayLine('F6', 'Me too.'),
        ]
      ]);
      final fit = stageable(crowd);
      expect(speakersOf(fit), ['F0', 'F1', 'F2', 'F3', 'F4', 'F6']);
      expect(fit.lines.map((l) => l.text), crowd.lines.map((l) => l.text));
      expect(fit.lines[5].speaker, isNull);
      // Eight scenes: the seventh and eighth join the sixth.
      final long = Play('T', [
        for (var i = 0; i < 8; i++)
          [StageBusiness('Place $i'), PlayLine('A', 'Line $i.')]
      ]);
      expect(
          problemsOf(long, commission(figures: [CommissionFigure(name: 'A')]))
              .single,
          '8 scenes: at most 6');
      final six = stageable(long);
      expect(six.scenes, hasLength(6));
      expect(six.scenes.last.whereType<PlayLine>(), hasLength(3));
      expect(six.lines.map((l) => l.text), long.lines.map((l) => l.text));
      // A play within the limits is itself.
      final small = Play('T', [
        [const PlayLine('A', 'Hi.')]
      ]);
      expect(identical(stageable(small), small), isTrue);
    });

    test(
        'a heading without brackets is stage business; a name with a colon '
        'speaks under a name a play can write', () {
      final play = readPlay('TITLE: T\n'
          '**Scene 1: At the pond**\n'
          'Mimi: Hello!\n'
          '---\n'
          'Szene 2: Im Wald\n'
          'Mimi: Hallo!')!;
      expect(play.lines.map((l) => '$l'), ['Mimi: Hello!', 'Mimi: Hallo!']);
      expect(play.scenes.first.first, isA<StageBusiness>());
      expect('${play.scenes.first.first}', contains('At the pond'));
      expect(playName('Opa: der Beste'), 'Opa der Beste');
      expect(playName(' [Mimi] '), 'Mimi');
      expect(playName('Der allerbeste und allergrößte Drache der ganzen Welt'),
          'Der allerbeste und allergrößte Drache');
      expect(
          readPlay('TITLE: T\n${playName('Opa: der Beste')}: Guten Morgen!')!
              .lines
              .single
              .speaker,
          'Opa der Beste');
    });
  });
}
