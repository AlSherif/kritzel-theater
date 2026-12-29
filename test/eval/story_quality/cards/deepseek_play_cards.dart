// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

// A candidate, not shipped (the second DeepSeek test, the owner 2026-12-28): the playwright's
// step cards fitted to `deepseek/deepseek-v4-pro` writing without reasoning. The first test
// found what that model gets wrong with the shipped cards: stage business inside the spoken
// lines (10 of 16 stories), a play over its length band (10 of 16) and, once, no play marker.
// The craft (the core, the audience and language cards, the plan's labels, the dealt cards) is
// the shipped deck's; only the form is said again, plainly: what a spoken line may hold, with
// a wrong and a right example; the length as a hard limit with a number to aim at; the answer's
// three parts with the marker line as a part of its own. A first wording ("when in doubt, leave
// a line out", most speeches 5 to 12 words) was tried on four cells and wrote two short plays
// at about half their band; this is the second.

/// The play step, with `{language}` and `{length}` like the shipped card.
const fittedPlay = '''
Write the story as a play, in {language}. Plain text in exactly this shape:

TITLE: the title
[Evening in the garden; the lamp in the window glows; light rain]
Narrator: a line the narrator says
[the dog creeps in from the left and sniffs at the table]
Dog: a line the dog says
[the cake slides to the edge; the child points at it]
Child: a line the child says
[the dog turns its back]
Dog: another line the dog says

Three rules are checked by a machine, and a play that breaks one is sent back.

RULE 1: a spoken line holds spoken words only. A voice reads aloud everything that stands after the colon. So a spoken line never holds square brackets, round brackets, asterisks or a note on how it is said: no "[points]", no "(quietly)", no "*sighs*". What a figure does while it speaks stands in square brackets on a line of its own, before the speech.
Wrong:
Dog: [licks its chops] Cake? I saw no cake.
Right:
[the dog licks its chops]
Dog: Cake? I saw no cake.

RULE 2: the length. {length}
Count only the words after the colons; stage business does not count. Both ends are checked: a play under the lower number is as wrong as one over the upper, however good it is. A speech has about ten words; a few are shorter, a few longer.

RULE 3: every line is one of four things: the TITLE line, a spoken line that begins with its speaker and a colon (each line of a verse or a song too), stage business in square brackets, or "---".

- Only the narrator (always written "Narrator:") and the figures listed below speak, each under its name as listed; a name that is a plain word of another language is said in the story's language (the figure "Igel" plays "Hedgehog" in an English story), a given name stays. Two or three carry the story; at most six speak. A figure listed as a thing has no lines: it acts, and its noise, where it has one, is stage business (the kettle whistles), never words.
- One speech per line: at most 120 characters for a character, at most 160 for the narrator. Every spoken word is in {language}.
- Stage business is written in English: who comes in or leaves, hides, falls, grows, turns its back, what the light or the weather does. Nothing is described that the audience cannot see or hear. No coordinates.
- A line "---" starts a new scene. One to four scenes, on the place described below.
- Each scene opens with one line of stage business that says the time of day and the weather or the light there. When a light matters, say where it comes from and from which side. When the light or the weather changes, a line of stage business says so at the moment it happens.
- The title has at most 40 characters and does not give the turn away.
Write nothing before TITLE and nothing after the last line of the play.''';

/// The plan and the play in one answer, with `{plan}` and `{play}` like the shipped card.
const fittedPlanAndPlay = '''
Your answer has exactly three parts, in this order:
1. the plan;
2. a line that holds exactly === PLAY === and nothing else;
3. the play, from its TITLE line to its last line.
Without the line === PLAY === the answer cannot be read and is thrown away.

PART 1, the plan. It is your working paper: keep every label to its line or two.

{plan}

PART 2. After the plan's TITLE label write this line, alone on its line:
=== PLAY ===

PART 3, the play.

{play}

Once more, the whole answer: the plan, then the line === PLAY ===, then the play. Before you end, look at every spoken line of the play: after its colon stand only the words the voice says, no brackets of any kind.''';

/// The lengths: the band as a hard limit, and a number inside it to aim at.
const fittedLengths = {
  'lengthShort': 'a short play, 60 to 90 seconds when played: at least 110 and '
      'at most 150 spoken words in all, in 10 to 14 spoken lines. Aim at 13 '
      'spoken lines of about ten words: 130 words.',
  'lengthLittle': 'a very short play, 45 to 60 seconds when played: at least '
      '60 and at most 110 spoken words in all, in 6 to 12 spoken lines. Aim at '
      '10 spoken lines of about eight words: 85 words.',
  'lengthFull': 'two to three minutes when played: at least 250 and at most '
      '400 spoken words in all, in 25 to 40 spoken lines. Aim at 30 spoken '
      'lines of about eleven words: 320 words.',
};

/// Said once more where the request ends (the language card closes the family's wishes, the
/// last thing the model reads): the second wording still wrote notes into the spoken lines of
/// two of four plays.
const fittedLastWord =
    ' And the form, once more: a spoken line is "Name: words" and nothing '
    'else, with no brackets after the colon; what a figure does or how it '
    'speaks stands before the line, in square brackets on a line of its own.';

/// [shipped] with the step cards above in place of its own and [fittedLastWord] at the end of
/// each language card; every other card as it is.
CraftDeck fittedToDeepSeek(CraftDeck shipped) {
  final texts = {
    StepIds.play: fittedPlay,
    StepIds.planAndPlay: fittedPlanAndPlay,
    ...fittedLengths,
  };
  final seen = <String>{};
  final cards = [
    for (final card in shipped.cards)
      if (card.kind == CardKinds.step && texts.containsKey(card.id))
        () {
          seen.add(card.id);
          return CraftCard(
              kind: card.kind,
              id: card.id,
              labels: card.labels,
              text: texts[card.id]!,
              extras: card.extras);
        }()
      else if (card.kind == CardKinds.language)
        CraftCard(
            kind: card.kind,
            id: card.id,
            labels: card.labels,
            text: '${card.text}$fittedLastWord',
            extras: card.extras)
      else
        card,
  ];
  if (seen.length != texts.length) {
    throw StateError('the shipped deck lacks a step card: '
        '${texts.keys.toSet().difference(seen)}');
  }
  return CraftDeck(cards,
      version: shipped.version,
      notes: shipped.notes,
      extras: shipped.extras,
      deviceNotes: shipped.deviceNotes);
}
