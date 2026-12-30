// SPDX-License-Identifier: AGPL-3.0-or-later

import '../../domain/craft_card.dart';
import '../../domain/craft_deck.dart';
import '../../domain/play.dart';
import '../../domain/play_commission.dart';
import '../../domain/story_plan.dart';
import '../play_text.dart' show playMarker;

// What the playwright's steps send (ADR-0038; grown from the story-quality rig's
// `pipeline/prompts.dart`, round 1's confirmed wording): the instructions and the user message
// of each step. The craft is the deck's: the core, the audience and language cards and the
// step cards; nothing here is a card's wording. What is fixed here is the mechanics a deck
// can't change without the parsers: how the material is listed, the change round's task and
// the repair's. The gateway puts the audience's preamble before every step's instructions
// (ADR-0038, decision 7), so they name no rules themselves.

/// A step's two messages.
typedef StepMessages = ({String instructions, String user});

/// The deck lacks a card the playwright's prompts need ([what]): a broken deck, never a
/// family's mistake.
final class MissingCard implements Exception {
  const MissingCard(this.what);

  final String what;

  @override
  String toString() => 'MissingCard: the craft deck has no $what';
}

/// How the cast sheet says what [figure] is: its part in the picture and, where it is marked
/// so, that it makes a noise of its own. Hints for the craft: any figure may be given lines
/// (ADR-0015 as amended 2026-12-29, the reversal; the play step's card says when).
String _part(CommissionFigure figure) =>
    '${figure.part.name}${figure.makesSounds ? ', makes a noise' : ''}';

String languageName(String language) => language == 'de' ? 'German' : 'English';

/// The task of a change round on a play: what stays is as fixed as the grammar is.
const reviseTask = 'The family watched the play below and asks for the '
    'changes listed after it. Change what the requests need and keep the '
    'rest: every line they do not touch stays word for word and in its order. '
    'Keep the family\'s own lines word for word. A fact about the real world '
    'that the play states was given and checked: where it stays, its meaning '
    'stays exactly. Answer with the whole play '
    'again, nothing before its TITLE line, in this shape:';

/// How a repair asks again.
const repairTask = 'Your answer below has the problems listed after it. Write '
    'the whole answer again in the same shape, with exactly these problems '
    'fixed and everything else kept.';

/// What stands above the facts a story was dealt: how many it may use and that their words
/// are the checked ones.
const factsHeading = 'True facts you may use (each was checked; let at most '
    'one matter, or none; add nothing to it and change nothing in it):';

/// The playwright's messages for one commission, from [deck].
final class PlayPrompts {
  PlayPrompts(this.deck, this.commission);

  final CraftDeck deck;
  final PlayCommission commission;

  String _step(String id) => deck.step(id) ?? (throw MissingCard('step $id'));

  String get _core =>
      deck.core.isEmpty ? (throw const MissingCard('craft core')) : deck.core;

  /// The play step's card with its language and length filled in; a length the deck has no
  /// sentence for is asked as the short one.
  late final String playStep = _step(StepIds.play)
      .replaceAll('{language}', languageName(commission.language))
      .replaceAll(
          '{length}',
          deck.step(StepIds.length(commission.askedLength.id)) ??
              _step(StepIds.length(PlayLength.short.id)));

  String _instructions(String step, {bool core = true}) => [
        if (core) _core,
        if (deck.audienceText(commission.audience) case final text
            when text.isNotEmpty)
          text,
        step,
      ].join('\n\n');

  /// The figures and the places as a playwright reads them.
  late final String castSheet = () {
    final out = <String>[];
    if (commission.places.isEmpty) {
      out.add('The stage: an empty paper stage.');
    } else {
      out.add([
        for (final place in commission.places) 'The stage: $place',
      ].join('\n'));
    }
    if (commission.figures.isEmpty) {
      out.add('No figures: the narrator tells the story alone.');
    } else {
      String line(CommissionFigure f) => '- ${f.name}: ${f.kind ?? '?'}; '
          '${_part(f)}; ${f.size ?? '?'}; '
          '${f.summary ?? ''}'
          '${f.tags.isEmpty ? '' : '; ${f.tags.join(', ')}'}';
      final own = commission.figures.where((f) => !f.optional);
      final optional = commission.figures.where((f) => f.optional);
      out.add([
        'The figures (name: what it is; its part; size; what the drawing '
            'shows; tags):',
        ...own.map(line),
        if (optional.isNotEmpty) ...[
          'More figures from the family\'s library (cast only those that fit '
              'the story, often none; the figures above stay at its heart):',
          ...optional.map(line),
        ],
      ].join('\n'));
      final mustPlay = commission.figures.where((f) => f.mustPlay);
      if (mustPlay.isNotEmpty) {
        out.add('Everyone plays: the family asks that each of these figures '
            'is in the story at least once. A figure need not speak: it can '
            'be there, be looked at, be carried or do something small, and a '
            'stage direction that brings it in is enough: '
            '${mustPlay.map((f) => f.name).join(', ')}.');
      }
    }
    return out.join('\n\n');
  }();

  /// What the family wishes: the prompt, the own lines, the dealt cards, the facts the story
  /// was dealt, the language card.
  late final String wishSheet = () {
    final out = <String>[];
    final wish = commission.wish?.trim() ?? '';
    out.add(wish.isEmpty
        ? 'The family gave no prompt. Make up a story that fits these figures '
            'and this place.'
        : 'The family asks for: $wish');
    if (commission.ownLines.isNotEmpty) {
      out.add([
        'The family wrote these lines; keep each word for word, in this '
            'order, said by this speaker:',
        for (final line in commission.ownLines)
          '- ${line.speaker ?? narratorName}: ${line.text}',
      ].join('\n'));
    }
    final cards = commission.cards;
    for (final (label, card) in [
      ('Story idea', cards.idea),
      ('Tone (how the story is told)', cards.tone),
      ('Genre (the story\'s form)', cards.genre),
    ]) {
      if (card != null) {
        out.add('$label: ${card.label('en')}. '
            '${deck.textFor(card, commission.audience)}');
      }
    }
    if (commission.facts.isNotEmpty) {
      // The facts are the list's own (checked, plan fact-cards); a hook is a suggestion.
      out.add([
        factsHeading,
        for (final fact in commission.facts)
          '- ${fact.text(commission.language)}'
              '${fact.hook == null ? '' : ' (An idea for it, yours to ignore: '
                  '${fact.hook})'}',
      ].join('\n'));
    }
    if (commission.onePlaceNoWish) {
      out.add('There is one place and no prompt: where the story allows it, '
          'tell it in two or three scenes on this place, for example as time '
          'passes (morning to evening or night).');
    }
    final language = deck.languageText(commission.language);
    out.add('Language (${languageName(commission.language)})'
        '${language.isEmpty ? '.' : ': $language'}');
    return out.join('\n\n');
  }();

  String get _material => '$castSheet\n\n$wishSheet';

  /// The plan and the play in one answer.
  StepMessages planAndPlay() => (
        instructions: _instructions(_step(StepIds.planAndPlay)
            .replaceAll('{plan}', _step(StepIds.plan))
            .replaceAll('{play}', playStep)),
        user: _material,
      );

  /// The plan alone.
  StepMessages plan() => (
        instructions: _instructions(_step(StepIds.plan)),
        user: _material,
      );

  /// The play to [plan].
  StepMessages play(StoryPlan plan) => (
        instructions: _instructions(playStep),
        user: '$_material\n\nThe plan:\n"""\n${plan.text}\n"""',
      );

  /// The cold edit of [play]: the editor sees the play, the family's own lines and the facts
  /// the story was dealt (a rewrite must not bend a checked fact), not the plan or the cards
  /// (it reads as the audience would).
  StepMessages edit(Play play) => (
        instructions: _instructions(_step(StepIds.edit), core: false),
        user: [
          if (commission.ownLines.isNotEmpty)
            'The family\'s own lines (keep each word for word):\n${[
              for (final line in commission.ownLines) '- ${line.text}'
            ].join('\n')}',
          if (commission.facts.isNotEmpty)
            'Checked facts the play may state (where one stands in the play, '
                'keep its meaning exactly; add none):\n${[
              for (final fact in commission.facts)
                '- ${fact.text(commission.language)}'
            ].join('\n')}',
          'The play:\n"""\n${play.text}\n"""',
        ].join('\n\n'),
      );

  /// The change round on [play] with the family's [requests].
  StepMessages revise(StoryPlan? plan, Play play, List<String> requests) => (
        instructions: _instructions('$reviseTask\n\n$playStep'),
        user: [
          _material,
          if (plan != null)
            'The plan it was written to:\n"""\n${plan.text}\n"""',
          'The play:\n"""\n${play.text}\n"""',
          'Change requests:\n${requests.map((r) => '- $r').join('\n')}',
        ].join('\n\n'),
      );

  /// The repair of [answer] to [first] with [problems].
  StepMessages repair(
          StepMessages first, String answer, List<String> problems) =>
      (
        instructions: first.instructions,
        user: '${first.user}\n\n$repairTask\n\nYour answer:\n"""\n$answer\n"""'
            '\n\nProblems:\n${problems.map((p) => '- $p').join('\n')}',
      );
}

/// What an answer of the plan-and-play step lacks when no play can be read from it.
const noPlayProblem = 'no play can be read: after the plan write a line '
    '"$playMarker" and then the play, starting with its TITLE line, every '
    'spoken line as "Name: words"';
