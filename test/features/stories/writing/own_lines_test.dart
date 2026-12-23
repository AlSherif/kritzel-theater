// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';

void main() {
  group('parseOwnLines', () {
    test('Name: text lines, in order, blank lines left out', () {
      expect(parseOwnLines('Hoppel: Wer spielt mit?\n\n  Flitzi:  Ich!  \n'), [
        const OwnLine('Hoppel', 'Wer spielt mit?'),
        const OwnLine('Flitzi', 'Ich!'),
      ]);
    });

    test('the narrator in German and English, and lines without a name', () {
      expect(
          parseOwnLines('Erzähler: Es war einmal.\nNarrator: The end.\n'
              'Und dann kam der Regen.'),
          [
            const OwnLine(null, 'Es war einmal.'),
            const OwnLine(null, 'The end.'),
            const OwnLine(null, 'Und dann kam der Regen.'),
          ]);
      expect(parseOwnLines('erzählerin: Hallo').single.narrator, isTrue);
    });

    test('quotes around the whole text come off, the words stay', () {
      expect(parseOwnLines('Hoppel: "Wer will Verstecken spielen?"').single,
          const OwnLine('Hoppel', 'Wer will Verstecken spielen?'));
      expect(parseOwnLines('Mimi: „Miau“').single.text, 'Miau');
      expect(parseOwnLines('Mimi: Ich sage "Hallo" laut.').single.text,
          'Ich sage "Hallo" laut.');
    });

    test('a brief\'s lines', () {
      expect(ownLinesOf(['Hoppel: Hallo', 'Narrator: Bye']),
          [const OwnLine('Hoppel', 'Hallo'), const OwnLine(null, 'Bye')]);
    });
  });

  group('lostOwnLines', () {
    StoryScript script(List<String> lines) => StoryScript(
          cast: [
            const CastMember(
                id: RoleId('hoppel'), name: 'Hoppel', figure: FigureRef('r')),
          ],
          scenes: [
            Scene(id: 's1', timeline: [
              for (final (i, l) in lines.indexed)
                if (i.isEven)
                  SayStep(const RoleSpeaker(RoleId('hoppel')), l)
                else
                  TogetherStep([
                    SayStep(const Narrator(), l),
                    const WiggleStep(RoleId('hoppel')),
                  ]),
            ]),
          ],
        );

    test('every line found word for word and in order: none lost', () {
      final lines = [const OwnLine('Hoppel', 'A'), const OwnLine(null, 'B')];
      expect(lostOwnLines(script(['A', 'B', 'C']), lines), isEmpty);
      expect(lostOwnLines(script(['x', 'A', 'y', 'B']), lines), isEmpty);
    });

    test('a changed or reordered line is lost', () {
      final lines = [const OwnLine('Hoppel', 'A'), const OwnLine(null, 'B')];
      expect(
          lostOwnLines(script(['B', 'A']), lines), [const OwnLine(null, 'B')]);
      expect(lostOwnLines(script(['A!', 'B']), lines),
          [const OwnLine('Hoppel', 'A')]);
    });
  });
}
