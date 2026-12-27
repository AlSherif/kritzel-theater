// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import 'play_text.dart';

// The play format of pipelines C and D, the changed-lines check and the exemplar-leak check
// (plan round-1-variants, T1).

void main() {
  const answer = '''
PREMISES: one, two, three.
TITLE: not this one

$playMarker
```
**TITLE: The Door**
Narrator: A wall stood in the garden.
[the dog walks in from the left]
Dog: I want my ball: now!

---
A cold wind blows.
Narrator: The wall said nothing.
```
''';

  test('a play is read from an answer: title, lines, business, scenes', () {
    final split = splitAtMarker(answer);
    expect(split.before, contains('PREMISES'));
    final play = readPlay(split.play)!;
    expect(play.title, 'The Door');
    expect(play.lines, [
      (speaker: 'Narrator', text: 'A wall stood in the garden.'),
      (speaker: 'Dog', text: 'I want my ball: now!'),
      (speaker: 'Narrator', text: 'The wall said nothing.'),
    ]);
    // A line that is no speech is kept as stage business, never dropped.
    expect(play.business,
        ['the dog walks in from the left', 'A cold wind blows.']);
    expect(play.scenes, 2);
    expect(play.words, 15);
    expect(
        play.text,
        'TITLE: The Door\n'
        'Narrator: A wall stood in the garden.\n'
        '[the dog walks in from the left]\n'
        'Dog: I want my ball: now!\n'
        '---\n'
        '[A cold wind blows.]\n'
        'Narrator: The wall said nothing.');
    // What was read is read the same again.
    expect(readPlay(play.text)!.text, play.text);
    expect(splitAtMarker('TITLE: x\nNarrator: y').before, isEmpty);
    expect(readPlay('Narrator: no title'), isNull);
    expect(readPlay('TITLE: no lines\n[nothing]'), isNull);
  });

  test('the changed-lines check counts what the stager did', () {
    const play = ['One fine day.', 'I want my ball!', 'The end.'];
    expect(stagedLines(play, ['One fine day.', 'I want my ball!', 'The end.']),
        (play: 3, staged: 3, changed: 0, dropped: 0, added: 0));
    // Case and punctuation are not a change.
    expect(stagedLines(play, ['one fine day', 'I want my ball', 'The end']),
        (play: 3, staged: 3, changed: 0, dropped: 0, added: 0));
    expect(stagedLines(play, ['One fine day.', 'I want the ball!', 'The end.']),
        (play: 3, staged: 3, changed: 1, dropped: 0, added: 0));
    expect(stagedLines(play, ['One fine day.', 'The end.']),
        (play: 3, staged: 2, changed: 0, dropped: 1, added: 0));
    expect(stagedLines(play, [...play, 'Hooray!']),
        (play: 3, staged: 4, changed: 0, dropped: 0, added: 1));
    // The same line twice is two lines.
    expect(stagedLines(['No.', 'No.'], ['No.']),
        (play: 2, staged: 1, changed: 0, dropped: 1, added: 0));
  });

  test('five words in a row or a name of the exemplar are a leak', () {
    const exemplar = 'In Hamburg lebten zwei Ameisen,\n'
        'Die wollten nach Australien reisen.';
    final clean = exemplarLeak(
        exemplar, 'Zwei Schnecken wollten nach Hause reisen.',
        names: {'Hamburg', 'Australien'});
    expect(clean.run, lessThan(leakRun));
    expect(leaks(clean), isFalse);
    final run = exemplarLeak(
        exemplar, 'Erzähler: In Hamburg lebten zwei Ameisen und ein Hund.');
    expect(run.run, 5);
    expect(leaks(run), isTrue);
    final name = exemplarLeak(exemplar, 'Der Hund fährt nach Australien.',
        names: {'Hamburg', 'Australien'});
    expect(name.names, ['Australien']);
    expect(leaks(name), isTrue);
  });

  test('an answer without the marker is split at its last title line', () {
    const answer = 'CHOICE: the second.\nTITLE: The Door\n\n'
        'TITLE: The Door\nNarrator: A door stood shut.\nKnight: Open up!';
    final split = splitAtMarker(answer, lastTitle: true);
    expect(split.before, 'CHOICE: the second.\nTITLE: The Door');
    final play = readPlay(split.play)!;
    expect(play.title, 'The Door');
    expect(
        [for (final line in play.lines) line.speaker], ['Narrator', 'Knight']);
    // One title only: the whole answer is the play.
    expect(
        splitAtMarker('TITLE: A\nNarrator: Hm.', lastTitle: true).before, '');
  });
}
