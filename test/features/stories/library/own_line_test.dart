// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/library/library_model.dart'
    show goneSpeakers;

void main() {
  OwnLine by(String name, String text) => OwnLine(FigureSpeaks(name), text);
  OwnLine told(String text) => OwnLine(const NarratorSpeaks(), text);

  group('parseOwnLines (the notation of recipes and test matrices)', () {
    test('Name: text rows, in order, blank rows left out', () {
      expect(parseOwnLines('Hoppel: Wer spielt mit?\n\n  Flitzi:  Ich!  \n'),
          [by('Hoppel', 'Wer spielt mit?'), by('Flitzi', 'Ich!')]);
    });

    test('the narrator in German and English, and rows without a name', () {
      expect(
          parseOwnLines('Erzähler: Es war einmal.\nNarrator: The end.\n'
              'Und dann kam der Regen.'),
          [
            told('Es war einmal.'),
            told('The end.'),
            told('Und dann kam der Regen.'),
          ]);
      expect(parseOwnLines('erzählerin: Hallo').single.speaker,
          const NarratorSpeaks());
    });

    test('quotes around the whole text come off, the words stay', () {
      expect(parseOwnLines('Hoppel: "Wer will Verstecken spielen?"').single,
          by('Hoppel', 'Wer will Verstecken spielen?'));
      expect(parseOwnLines('Mimi: „Miau“').single.text, 'Miau');
      expect(parseOwnLines('Mimi: Ich sage "Hallo" laut.').single.text,
          'Ich sage "Hallo" laut.');
    });

    test('a list of rows; a figure by name has no ref', () {
      final lines = ownLinesOf(['Hoppel: Hallo', 'Narrator: Bye']);
      expect(lines, [by('Hoppel', 'Hallo'), told('Bye')]);
      expect((lines.first.speaker as FigureSpeaks).ref, isNull);
    });
  });

  group('a line and its speaker', () {
    test('every speaker has a kind; only figures are named', () {
      const cat = FigureSpeaks('Cat', ref: FigureRef('f-cat'));
      const dog = FigureSpeaks('Dog');
      expect(const NarratorSpeaks().kind, 'narrator');
      expect(cat.kind, 'figure');
      expect(OneOfSpeaks(const [cat, dog]).kind, 'oneOf');
      expect(const AnyoneSpeaks().kind, 'anyone');
      expect(const OtherSpeaker('together').kind, 'together');
      expect(cat.figures, [cat]);
      expect(OneOfSpeaks(const [cat, dog]).figures, [cat, dog]);
      expect(const NarratorSpeaks().figures, isEmpty);
      expect(const AnyoneSpeaks().figures, isEmpty);
      expect(const OtherSpeaker('together').figures, isEmpty);
    });

    test('lines are equal by speaker and words; a ref tells two figures apart',
        () {
      const cat = FigureSpeaks('Cat', ref: FigureRef('f-cat'));
      expect(const OwnLine(cat, 'Meow.'), const OwnLine(cat, 'Meow.'));
      expect(const OwnLine(cat, 'Meow.'),
          isNot(const OwnLine(FigureSpeaks('Cat'), 'Meow.')));
      expect(OneOfSpeaks(const [cat, FigureSpeaks('Dog')]),
          OneOfSpeaks(const [cat, FigureSpeaks('Dog')]));
      expect(OneOfSpeaks(const [cat, FigureSpeaks('Dog')]),
          isNot(OneOfSpeaks(const [FigureSpeaks('Dog'), cat])));
      final line = const OwnLine(cat, 'Meow.').withText('Purr.');
      expect((line.speaker, line.text), (cat, 'Purr.'));
      expect(
          line.withSpeaker(const AnyoneSpeaks()).speaker, const AnyoneSpeaks());
    });

    test('a speaker kind is a plain word', () {
      expect(OtherSpeaker.isWellFormed('together'), isTrue);
      expect(OtherSpeaker.isWellFormed('allOf2'), isTrue);
      expect(OtherSpeaker.isWellFormed('All together'), isFalse);
      expect(OtherSpeaker.isWellFormed(''), isFalse);
    });
  });

  group('goneSpeakers: a figure the story no longer has', () {
    const present = <FigureRef, String?>{
      FigureRef('f-cat'): 'Cat',
      FigureRef('f-dog'): null,
    };
    const cat = FigureSpeaks('Cat', ref: FigureRef('f-cat'));
    const owl = FigureSpeaks('Owl', ref: FigureRef('f-owl'));

    test('by ref: there or gone, whatever it is called now', () {
      expect(goneSpeakers(cat, present), isEmpty);
      expect(
          goneSpeakers(
              const FigureSpeaks('Kitty', ref: FigureRef('f-cat')), present),
          isEmpty);
      expect(goneSpeakers(owl, present), [owl]);
    });

    test('by name only: there when a figure carries the name', () {
      expect(goneSpeakers(const FigureSpeaks(' cat '), present), isEmpty);
      const rex = FigureSpeaks('Rex');
      expect(goneSpeakers(rex, present), [rex]);
    });

    test('one of: those that are gone; the narrator and anyone never are', () {
      expect(goneSpeakers(OneOfSpeaks(const [cat, owl]), present), [owl]);
      expect(goneSpeakers(const NarratorSpeaks(), const {}), isEmpty);
      expect(goneSpeakers(const AnyoneSpeaks(), const {}), isEmpty);
      expect(goneSpeakers(const OtherSpeaker('together'), const {}), isEmpty);
    });
  });
}
