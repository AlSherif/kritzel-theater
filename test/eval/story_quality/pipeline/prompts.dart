// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AiAudience, AudienceRules;
import 'package:kritzel_theater/features/stories/library/library_model.dart'
    show NarratorSpeaks;
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequest;

import '../cards/draft_cards.dart';
import '../preamble_wording.dart';
import '../references.dart' show BeatSummary;

// What the pipelines of round 1 send (plan round-1-variants): the cards a story is dealt, the
// craft block a single call's instructions get, and the creative steps' system and user
// messages. Texts come from `cards/cards.json`; nothing here is a card's wording.

/// What one story is dealt beside its tone, genre and idea.
final class Dealt {
  const Dealt({this.spice, this.exemplar, this.beats, this.full = false});

  final CraftCard? spice;

  /// A verbatim passage, for the voice only (Decision 8).
  final Exemplar? exemplar;

  /// Our own beat summary instead of a verbatim passage (the comparison of Decision 8).
  final BeatSummary? beats;

  /// The full length (two to three minutes) instead of the short one.
  final bool full;
}

/// The preamble a story of [audience] is written under: the app's, or for a young child with
/// [underTest] the wording under test.
String preambleOf(String audience, {bool underTest = false}) {
  final rules = AudienceRules(AiAudience(audience));
  final preamble = rules.preamble();
  return underTest && rules.audience == AiAudience.child
      ? withPreambleUnderTest(preamble)
      : preamble;
}

String _languageName(String language) =>
    language == 'de' ? 'German' : 'English';

/// The lines a story's dealt cards add to a request: the language card, the spice, the
/// exemplar or the beat summary.
List<String> dealtLines(DraftCards cards, String language, Dealt dealt) => [
      'Language (${_languageName(language)}): ${cards.language(language)}',
      if (dealt.spice case final spice?)
        'This story also does this: ${spice.text}',
      if (dealt.exemplar case final exemplar?) ...[
        '${cards.step('exemplarHeader')}\n"""\n${exemplar.text}\n"""',
      ],
      if (dealt.beats case final beats?)
        '${cards.step('beatsHeader')}\n"""\n${beats.body}\n"""',
    ];

/// The craft a single call gets before the app's own instructions go on (arms A2 and B): the
/// craft core, the audience's card and the story's dealt lines.
String craftBlock(DraftCards cards,
        {required String audience,
        required String language,
        required Dealt dealt}) =>
    [
      cards.core,
      cards.audience(audience),
      ...dealtLines(cards, language, dealt),
    ].join('\n\n');

/// How a figure is called in a play: its name, else what it is; a second of the same gets a
/// number.
Map<String, String> speakerNames(StoryRequest request) {
  final names = <String, String>{};
  final taken = <String, int>{};
  for (final figure in request.figures) {
    final facts = figure.facts;
    if (facts == null) continue;
    final base = switch (facts.name?.trim()) {
      final name? when name.isNotEmpty => name,
      _ => (facts.what ?? figure.alias).trim(),
    };
    final n = taken.update(base.toLowerCase(), (n) => n + 1, ifAbsent: () => 1);
    names[figure.alias] = n == 1 ? base : '$base $n';
  }
  return names;
}

/// The figures and the place as a creative step reads them: no ids, positions or stage
/// vocabulary (the stager gets those).
String castSheet(StoryRequest request) {
  final out = StringBuffer();
  final names = speakerNames(request);
  final sets = {for (final place in request.places) place.stageSet};
  if (sets.isEmpty) {
    out.writeln('The stage: an empty paper stage.');
  } else {
    for (final set in sets) {
      final screens =
          request.places.where((p) => identical(p.stageSet, set)).length;
      out.writeln('The stage: "${set.title ?? 'a drawing'}"'
          '${set.setting == null || set.setting!.isEmpty ? '' : ', ${set.setting}'}'
          '${screens > 1 ? ' ($screens places in a row, played in order)' : ''}.');
    }
  }
  out.writeln();
  if (request.figures.isEmpty) {
    out.writeln('No figures: the narrator tells the story alone.');
  } else {
    out.writeln('The figures (name: what it is; can speak or is silent; size; '
        'what the drawing shows):');
    for (final figure in request.figures) {
      final facts = figure.facts;
      if (facts == null) continue;
      out.writeln('- ${names[figure.alias]}: ${facts.what ?? '?'}; '
          '${facts.makesSounds ? 'can speak' : 'silent'}; '
          '${facts.sizeClass ?? '?'}; ${facts.summary ?? ''}');
    }
  }
  return out.toString().trimRight();
}

/// What the family wishes, as a creative step reads it: the prompt, the own lines, the idea,
/// the tone and the genre with their card texts, then the story's dealt lines.
String wishSheet(StoryRequest request, DraftCards cards, Dealt dealt) {
  final out = <String>[];
  final prompt = request.brief.prompt?.trim() ?? '';
  out.add(prompt.isEmpty
      ? 'The family gave no prompt. Make up a story that fits these figures '
          'and this place.'
      : 'The family asks for: $prompt');
  if (request.ownLines.isNotEmpty) {
    out.add([
      'The family wrote these lines; keep each word for word, in this '
          'order, said by this speaker:',
      for (final line in request.ownLines)
        '- ${line.speaker is NarratorSpeaks ? 'Narrator' : line.speaker}: '
            '${line.text}',
    ].join('\n'));
  }
  for (final (label, card) in [
    ('Story idea', request.seed),
    ('Tone (how the story is told)', request.tone),
    ('Genre (the story\'s form)', request.genre),
  ]) {
    if (card != null) out.add('$label: ${card.label('en')}. ${card.text}');
  }
  out.addAll(dealtLines(cards, request.language, dealt));
  return out.join('\n\n');
}

/// A creative step's two messages.
typedef StepMessages = ({String system, String user});

String _playStep(
        DraftCards cards, String language, String audience, Dealt dealt) =>
    cards
        .step('play')
        .replaceAll('{language}', _languageName(language))
        // A deck with a length of its own for the little ones gives it (plan new-cards).
        .replaceAll('{length}', cards.length(audience, full: dealt.full));

String _system(DraftCards cards, String audience, String step,
        {required bool preambleUnderTest}) =>
    [
      preambleOf(audience, underTest: preambleUnderTest),
      cards.core,
      cards.audience(audience),
      step,
    ].join('\n\n');

/// The creative steps' messages for one story.
final class StepPrompts {
  StepPrompts(this.cards, this.request,
      {required this.audience,
      required this.dealt,
      this.preambleUnderTest = false});

  final DraftCards cards;
  final StoryRequest request;
  final String audience;
  final Dealt dealt;
  final bool preambleUnderTest;

  String get _material =>
      '${castSheet(request)}\n\n${wishSheet(request, cards, dealt)}';

  /// Pipeline C: the plan and the play in one answer.
  StepMessages planAndPlay() => (
        system: _system(
            cards,
            audience,
            cards
                .step('planAndPlay')
                .replaceAll('{plan}', cards.step('plan'))
                .replaceAll('{play}',
                    _playStep(cards, request.language, audience, dealt)),
            preambleUnderTest: preambleUnderTest),
        user: _material,
      );

  /// Pipeline D, step 1: the plan.
  StepMessages plan() => (
        system: _system(cards, audience, cards.step('plan'),
            preambleUnderTest: preambleUnderTest),
        user: _material,
      );

  /// Pipeline D, step 2: the play to [plan].
  StepMessages play(String plan) => (
        system: _system(cards, audience,
            _playStep(cards, request.language, audience, dealt),
            preambleUnderTest: preambleUnderTest),
        user: '$_material\n\nThe plan:\n"""\n$plan\n"""',
      );

  /// Pipeline D, step 3: the cold edit of [play]; the editor sees the play and the family's
  /// own lines, not the plan or the cards (it reads as the audience would).
  StepMessages edit(String play) => (
        system: [
          preambleOf(audience, underTest: preambleUnderTest),
          cards.audience(audience),
          cards.step('edit'),
        ].join('\n\n'),
        user: [
          if (request.ownLines.isNotEmpty)
            'The family\'s own lines (keep each word for word):\n${[
              for (final line in request.ownLines) '- ${line.text}'
            ].join('\n')}',
          'The play:\n"""\n$play\n"""',
        ].join('\n\n'),
      );
}
