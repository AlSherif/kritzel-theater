// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

// Candidates for the names check (plan new-cards, the owner 2026-12-28 on the plays of the
// made-up drawing `birthday-table`: "basically all terrible"). What the plays of all rounds
// showed (docs/evaluations/story-quality.md, "The birthday drawing"):
//
// - the drawing's figures are listed under German descriptions ("Kind in Grün", "der Hund"),
//   and an English play keeps them before its lines, in its stage business and as captions;
// - four children nobody can tell apart: no name, the same tags;
// - one plot: the dog, the cake and the candles in nearly every play, and the plan's three
//   premises differ in decoration only.
//
// Three fixes, each a change of one line of a step card, so an arm of the check is the deck
// with one more of them. The result (the page "Story quality", "The birthday drawing"): (a)
// and (b) ship, in their second wording; (c) showed no gain and stays a candidate.
//
// - (a) [translatedNames]: a name that only describes is written in the story's language;
// - (b) [ownNames]: (a), and a figure that carries the story and has only a description gets
//   a short given name of the playwright's own and a trait;
// - (c) [notTheFirstStory]: none of the plan's premises is the story the picture tells by
//   itself, and each starts from another figure or thing.
//
// A play says once who a renamed figure is, with its listed name in quotes, so the stager casts
// the right figure under the play's name: the name reaches the story as the role's name (the
// script's `cast[].name`), with no change of the story format.

/// The play step's line on who speaks and under which name, as the shipped deck had it before
/// the check ([namedSpeakers2] is the shipped line since).
const shippedSpeakers =
    '- Only the narrator (always written "Narrator:") and the figures listed '
    'below speak, each under its name as listed; a name that is a plain word '
    'of another language is said in the story\'s language (the figure "Igel" '
    'plays "Hedgehog" in an English story), a given name stays. Two or three '
    'carry the story; at most six speak. A silent figure acts and never '
    'speaks.';

const _speakers =
    '- Only the narrator (always written "Narrator:") and the figures listed '
    'below speak. Two or three carry the story; at most six speak. A silent '
    'figure acts and never speaks.';

/// (a): descriptive names in the story's language.
const translatedSpeakers = '$_speakers\n'
    '- Names: a figure listed under a given name ("Mimi", "Sir Red") keeps '
    'it. A listed name that only describes ("Igel", "der Hund", "Kind in '
    'Grün") is not a name: write it in {language} ("Hedgehog", "the dog", '
    '"the child in green"), the same way everywhere: before its lines, in the '
    'stage business and when others speak of it. The first stage business '
    'with such a figure says who it is, once, with the listed name in quotes: '
    '[the child in green ("Kind in Grün") climbs on the chair]. No other word '
    'of another language stays in the play.';

/// (a) and (b): descriptive names in the story's language, and a name of the playwright's own
/// with a trait for a figure that carries the story.
const namedSpeakers = '$_speakers\n'
    '- Names: a figure listed under a given name ("Mimi", "Sir Red") keeps '
    'it. A listed name that only describes ("Igel", "der Hund", "Kind in '
    'Grün") is not a name: write it in {language} ("Hedgehog", "the dog"), '
    'and give each such figure that carries the story a short given name of '
    'your own that fits {language}, and one trait of its own that shows in '
    'what it says and does. A figure has one name in the whole play: before '
    'its lines, in the stage business and when others call it. The first '
    'stage business with a figure whose name is not the listed one says who '
    'it is, once, with the listed name in quotes: [Mila, the child in green '
    '("Kind in Grün"), climbs on the chair]. No other word of another '
    'language stays in the play.';

/// (a) and (b), the second wording. The first lost spoken lines in 4 of 28 plays: where a
/// figure's first appearance was a speech, the playwright wrote the name alone, then the
/// business that says who it is, then the words, and the play reader took the words for
/// stage business (the reader keeps them since; this wording says where the business goes).
const namedSpeakers2 = '$_speakers\n'
    '- Names: a figure listed under a given name ("Mimi", "Sir Red") keeps '
    'it. A listed name that only describes ("Igel", "der Hund", "Kind in '
    'Grün") is not a name: write it in {language} ("Hedgehog", "the dog"), '
    'and give each such figure that carries the story a short given name of '
    'your own that fits {language}, and one trait of its own that shows in '
    'what it says and does. A figure has one name in the whole play: before '
    'its lines, in the stage business and when others call it. Before a '
    'figure whose name is not the listed one first speaks or acts, a line of '
    'stage business says who it is, once, with the listed name in quotes: '
    '[Mila, the child in green ("Kind in Grün"), climbs on the chair]. Its '
    'speech follows on a line of its own ("Mila: Up we go!"). No other word '
    'of another language stays in the play.';

/// The plan step's line on the premises, as the shipped deck has it.
const shippedPremises =
    'PREMISES: three different one-sentence premises for these figures. Each '
    'names who wants what, what is in the way, and the turn. Make them differ '
    'in kind, not in decoration.';

/// (c): not the story the picture tells by itself.
const freshPremises =
    'PREMISES: three one-sentence premises for these figures, none of them the '
    'story the picture tells by itself (unless the family asks for it). Each '
    'names who wants what, what is in the way, and the turn, and starts from '
    'another figure or thing, one from the picture\'s edge.';

/// What the play step said of who has no lines when the check ran, and what it says since
/// plan eval-inputs (2026-12-29: a character speaks, a thing has no lines). The check's arms
/// are the decks it ran, with the old sentence; they are found in the shipped deck by the new.
const silentNeverSpeaks = 'A silent figure acts and never speaks.';
const thingsHaveNoLines = 'A figure listed as a thing has no lines: it acts, '
    'and its noise, where it has one, is stage business (the kettle '
    'whistles), never words.';

/// The names line as the deck ships it today.
final shippedNames =
    namedSpeakers2.replaceFirst(silentNeverSpeaks, thingsHaveNoLines);

CraftDeck _withStep(CraftDeck deck, String step, String from, String to) {
  final card = deck.card(CardKinds.step, step);
  if (card == null || !card.text.contains(from)) {
    throw StateError('the deck\'s step "$step" has not the line the names '
        'check changes: $from');
  }
  return CraftDeck([
    for (final c in deck.cards)
      identical(c, card)
          ? CraftCard(
              kind: c.kind,
              id: c.id,
              labels: c.labels,
              text: c.text.replaceFirst(from, to),
              extras: c.extras)
          : c,
  ],
      version: deck.version,
      notes: deck.notes,
      extras: deck.extras,
      deviceNotes: deck.deviceNotes);
}

/// The shipped [deck] as it was before the check: the play step with [shippedSpeakers] again.
CraftDeck beforeNames(CraftDeck deck) =>
    _withStep(deck, StepIds.play, shippedNames, shippedSpeakers);

/// The deck before the check with fix (a).
CraftDeck translatedNames(CraftDeck deck) =>
    _withStep(deck, StepIds.play, shippedNames, translatedSpeakers);

/// The deck before the check with fixes (a) and (b).
CraftDeck ownNames(CraftDeck deck) =>
    _withStep(deck, StepIds.play, shippedNames, namedSpeakers);

/// The deck before the check with fixes (a) and (b) in the second wording: the shipped deck.
CraftDeck ownNames2(CraftDeck deck) {
  if (!deck.step(StepIds.play)!.contains(shippedNames)) {
    throw StateError('the shipped play step has not the names line');
  }
  return deck;
}

/// [deck] with fix (c).
CraftDeck notTheFirstStory(CraftDeck deck) =>
    _withStep(deck, StepIds.plan, shippedPremises, freshPremises);

/// The arms of the names check, each the one before with one more fix; `before` is the deck
/// that shipped until the check, `ab2` the one that ships since.
final namesArms = <String, CraftDeck Function(CraftDeck shipped)>{
  'before': beforeNames,
  'a': translatedNames,
  'ab': ownNames,
  'abc': (deck) => notTheFirstStory(ownNames(deck)),
  // After the run: (a) and (b) in the second wording, alone and with (c).
  'ab2': ownNames2,
  'abc2': (deck) => notTheFirstStory(ownNames2(deck)),
};

/// What an arm changes, in words (for the pages and the report).
const namesArmChanges = {
  'before': 'the cards as shipped before the check',
  'a': 'a name that only describes is written in the story\'s language',
  'ab': 'a name that only describes is written in the story\'s language, '
      'and a figure that carries the story gets a given name and a trait',
  'abc': 'descriptive names in the story\'s language, a given name and a '
      'trait for a figure that carries the story, and no premise that is the '
      'story the picture tells by itself',
  'ab2': 'as ab, with the place of the line that says who a figure is',
  'abc2': 'as abc, with the place of the line that says who a figure is',
};
