// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart'
    show AudienceRules, FixedAudience, FixedWordLists, WordLists, parseWordList;
import 'package:kritzel_theater/features/stories/playwright/data/craft_deck_codec.dart';
import 'package:kritzel_theater/features/stories/playwright/data/openrouter_playwright.dart';
import 'package:kritzel_theater/features/stories/playwright/data/play_text.dart'
    show readPlay;
import 'package:kritzel_theater/features/stories/playwright/data/prompts/play_prompts.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright_model.dart';

import '../../ai_access/support.dart';
import 'craft_deck_fixture.dart';

/// The playwright on the gateway (plan writer-pipeline, T2): what each step sends (the deck's
/// cards, the commission as plain words, nothing of the stage grammar), under every
/// audience's preamble, and what it makes of the answers: the one repair, a play kept with its
/// problems, the failures one to one.
String _fixture(String name) =>
    File('test/features/stories/playwright/fixtures/$name').readAsStringSync();

Map<String, Object?> _text(String text) => {'text': text};

/// A made-up list: "zonk" counts as a strong word.
const testBadWord = 'zonk';
final testWords = FixedWordLists(WordLists(lists: [
  parseWordList('en', 'zonk\tstrong\n'),
]));

/// Words enough for a play to count as whole (a play far below its length is asked again).
final _filler = '\nNarrator: ${List.filled(60, 'wind').join(' ')}.';

final _play = 'TITLE: The kite\nNarrator: It was windy.\nMimi: Hold on!\n'
    '[the kite pulls]\n---\nNarrator: And up it went.$_filler';

PlayCommission _commission(
        {String language = 'en',
        String audience = 'child',
        List<CommissionLine> own = const [],
        PlayLength? length,
        String? wish = 'A story about a kite.'}) =>
    PlayCommission(
      language: language,
      audience: audience,
      wish: wish,
      ownLines: own,
      length: length,
      figures: [
        CommissionFigure(
            name: 'Mimi',
            kind: 'girl',
            summary: 'a girl in a red coat',
            size: 'small',
            tags: const ['kind:person']),
        CommissionFigure(name: 'Kite', kind: 'kite', part: CastPart.thing),
        CommissionFigure(name: 'Bello', kind: 'dog', optional: true),
      ],
      places: const ['"The meadow", a windy hill. Its lights: sun.'],
      cards: dealCards(
          const CardPicks(tone: 'funny', genre: 'fable', idea: 'bigShow'),
          shippedCraftDeck),
      texts: [
        if (wish != null) (kind: 'prompt', ref: null, text: wish),
        (kind: 'figureName', ref: 'f1', text: 'Mimi'),
      ],
    );

/// [commission] with the story's [facts] dealt.
PlayCommission _withFacts(PlayCommission commission, List<FactCard> facts) =>
    PlayCommission(
      language: commission.language,
      audience: commission.audience,
      wish: commission.wish,
      ownLines: commission.ownLines,
      length: commission.length,
      figures: commission.figures,
      places: commission.places,
      cards: DealtCards(
          tone: commission.cards.tone,
          genre: commission.cards.genre,
          idea: commission.cards.idea,
          facts: facts),
      texts: commission.texts,
    );

OpenRouterPlaywright _playwright(AiGateway gateway, {CraftDeck? deck}) =>
    OpenRouterPlaywright(gateway, deck: () async => deck ?? shippedCraftDeck);

void main() {
  final deck = shippedCraftDeck;

  test('the shipped deck holds every card the prompts read', () {
    expect(deck.core, startsWith('You are a playwright'));
    for (final id in ['little', 'child', 'teen', 'adult']) {
      expect(deck.card(CardKinds.audience, id), isNotNull);
    }
    expect(
        deck.audienceText('little'), contains('a very young child on a lap'));
    // An audience without its own card gets the child's.
    expect(deck.audienceText('newer'), deck.audienceText('child'));
    expect(deck.languageText('de'), contains('Knittelvers'));
    expect(deck.languageText('fr'), '');
    for (final id in [
      StepIds.plan,
      StepIds.play,
      StepIds.planAndPlay,
      StepIds.edit,
      StepIds.length('short'),
      StepIds.length('little'),
      StepIds.length('full'),
    ]) {
      expect(deck.step(id), isNotNull, reason: id);
    }
    expect(deck.step(StepIds.play), contains('{language}'));
    expect(deck.step(StepIds.play), contains('{length}'));
    expect(deck.step(StepIds.play), contains('time of day and the weather'));
    expect(deck.step('unknown'), isNull);
  });

  test('a prompt card needs its text and no label', () {
    Map<String, Object?> file(Map<String, Object?> card) => {
          'format': craftDeckFormat,
          'version': 2,
          'cards': [card],
        };
    final read = decodeCraftDeck(
        '{"format":"$craftDeckFormat","version":2,"cards":[{"kind":"step","id":"plan","text":"Plan."}]}');
    expect(read.step('plan'), 'Plan.');
    expect(read.notes, isEmpty);
    expect(encodeCraftDeck(read),
        file({'kind': 'step', 'id': 'plan', 'text': 'Plan.'}));
    expect(
        () => decodeCraftDeck(
            '{"format":"$craftDeckFormat","version":2,"cards":[{"kind":"core","id":"c"}]}'),
        throwsA(isA<CraftDeckFormatException>()));
  });

  group('what a step sends', () {
    test('the plan and the play in one text request on the writer slot',
        () async {
      final gateway = ScriptedGateway([_text(_fixture('plan-and-play.en.txt'))],
          model: 'google/gemini-3.8-flash');
      final written = await _playwright(gateway).planAndWrite(_commission());
      final request = gateway.requests.single;
      expect(request.slot, AiModelSlot.writer);
      expect(request.isText, isTrue);
      // The gateway's preamble first, then the craft core, the audience card and the step.
      final instructions = request.instructions;
      final at = [
        instructions.indexOf(deck.core),
        instructions.indexOf(deck.audienceText('child')),
        instructions.indexOf('First plan the story, then write it.'),
        instructions.indexOf('PREMISES:'),
        instructions.indexOf('=== PLAY ==='),
        instructions.indexOf('Write the story as a play, in English.'),
        instructions.indexOf('60 to 90 seconds when played'),
      ];
      expect(at.first, greaterThan(0));
      expect(at, orderedEquals([...at]..sort()));
      expect(instructions, isNot(contains('{')));
      // The commission in plain words: no id, no coordinate, none of the stage's vocabulary.
      final user = (request.parts.single as AiText).text;
      expect(user,
          contains('The stage: "The meadow", a windy hill. Its lights: sun.'));
      expect(
          user,
          contains(
              '- Mimi: girl; character; small; a girl in a red coat; kind:person'));
      expect(user, contains('- Kite: kite; thing; ?;'));
      expect(user, contains('More figures from the family\'s library'));
      expect(user, contains('The family asks for: A story about a kite.'));
      expect(user, contains('Tone (how the story is told): Funny.'));
      expect(user, contains('Genre (the story\'s form): Fable with a lesson.'));
      expect(user, contains('Story idea: The big show.'));
      expect(user, contains('Language (English): Write for the ear'));
      for (final word in [
        'f1',
        'p1',
        'x 0',
        'lightsource:',
        'moodLook',
        'Looks'
      ]) {
        expect('$instructions$user', isNot(contains(word)), reason: word);
      }
      expect(request.outgoingText.map((t) => '${t.origin}'),
          ['prompt', 'figureName:f1']);
      expect(written.play.lines, hasLength(16));
      expect(written.plan!.title, 'The Case of the Creeping Coal');
      expect(written.problems, isEmpty);
      expect((written.receipt.sends, written.receipt.costUsd), (1, 0.002));
      expect(written.receipt.model, 'google/gemini-3.8-flash');
    });

    test(
        'the facts a story was dealt stand in the material, each with its '
        'hook as an idea; without facts, no such section', () async {
      final facts = [
        shippedFactDeck.fact('catWhiskers')!,
        FactCard(
            id: 'plain',
            subjects: const ['kite'],
            texts: const {'en': 'A kite flies on the wind.', 'de': 'Drachen.'}),
      ];
      for (final language in ['en', 'de']) {
        final gateway = ScriptedGateway([_text(_play)]);
        await _playwright(gateway)
            .planAndWrite(_withFacts(_commission(language: language), facts));
        final request = gateway.requests.single;
        final user = (request.parts.single as AiText).text;
        expect(
            user,
            contains('$factsHeading\n'
                '- ${facts.first.text(language)} (An idea for it, yours to '
                'ignore: ${facts.first.hook})\n'
                '- ${facts.last.text(language)}\n'),
            reason: language);
        // After the cards, before the language card; and the play step holds the rule.
        expect(user.indexOf(factsHeading),
            greaterThan(user.indexOf('Genre (the story\'s form)')));
        expect(
            user.indexOf(factsHeading), lessThan(user.indexOf('Language (')));
        expect(
            request.instructions,
            contains('apart from the family\'s own words, nobody states a fact '
                'about the real world as true, unless it stands below under '
                '"True facts you may use"'));
        // A fact is the list's own text, not the family's: the word check's labels stay.
        expect(request.outgoingText.map((t) => '${t.origin}'),
            ['prompt', 'figureName:f1']);
      }
      final gateway = ScriptedGateway([_text(_play)]);
      await _playwright(gateway).planAndWrite(_commission());
      final request = gateway.requests.single;
      expect((request.parts.single as AiText).text,
          isNot(contains('True facts you may use')));
      // The rule stands for every play: no fact from memory.
      expect(request.instructions, contains('None from memory.'));

      // The cold edit is told the facts, so a rewrite keeps a checked fact's meaning; a change
      // round's task says the same of a fact that stands in the play.
      final prompts = PlayPrompts(deck, _withFacts(_commission(), facts));
      final play = readPlay(_play)!;
      expect(
          prompts.edit(play).user,
          contains('Checked facts the play may state (where one stands in the '
              'play, keep its meaning exactly; add none):\n'
              '- ${facts.first.text('en')}\n- ${facts.last.text('en')}'));
      expect(prompts.edit(play).user, isNot(contains(facts.first.hook!)));
      expect(PlayPrompts(deck, _commission()).edit(play).user,
          isNot(contains('Checked facts')));
      expect(reviseTask, contains('its meaning stays exactly'));
    });

    test(
        'every audience writes under its preamble; the little ones get their length',
        () async {
      for (final audience in AiAudience.known) {
        final rules = AudienceRules(audience);
        final gateway =
            ScriptedGateway([_text(_play)], audience: FixedAudience(rules));
        final written = await _playwright(gateway)
            .planAndWrite(_commission(audience: audience.id));
        final instructions = gateway.requests.single.instructions;
        expect(instructions, startsWith(rules.preamble()), reason: audience.id);
        expect(written.receipt.audience, audience.id);
        expect(
            instructions,
            contains(audience == AiAudience.little
                ? '45 to 60 seconds when played'
                : '60 to 90 seconds when played'),
            reason: audience.id);
        expect(instructions, contains(deck.audienceText(audience.id)),
            reason: audience.id);
      }
    });

    test('German, own lines, the full length, one place and no wish', () async {
      const answer = 'TITLE: T\nNarrator: Es war einmal.\nMimi: Wo ist er?';
      final gateway = ScriptedGateway([_text(answer), _text(answer)]);
      final commission = PlayCommission(
          language: 'de',
          length: PlayLength.full,
          onePlaceNoWish: true,
          ownLines: [
            CommissionLine('Es war einmal.'),
            CommissionLine('Wo ist er?', speakers: const ['Mimi']),
          ]);
      final written = await _playwright(gateway).planAndWrite(commission);
      final request = gateway.requests.first;
      expect(request.instructions, contains('in German.'));
      expect(
          request.instructions, contains('two to three minutes when played'));
      final user = (request.parts.single as AiText).text;
      expect(user, contains('The stage: an empty paper stage.'));
      expect(user, contains('No figures: the narrator tells the story alone.'));
      expect(user, contains('The family gave no prompt.'));
      expect(user, contains('- Narrator: Es war einmal.\n- Mimi: Wo ist er?'));
      expect(user, contains('two or three scenes on this place'));
      expect(
          user, contains('Language (German): Write German that was thought'));
      // A figure speaks although there are none: kept, with the problem (asked again once).
      expect(written.problems.single, contains('only the narrator speaks'));
      expect(written.plan, isNull);
    });

    test('plan, play, edit and revise as steps of their own', () async {
      final gateway = ScriptedGateway([
        _text('WANT: the kite\nBEATS:\n1. Up.\n2. BUT down.\nTITLE: The kite'),
        _text(_play),
        _text('FINDINGS: none\n=== PLAY ===\n$_play'),
        _text('$_play\nMimi: Again!'),
      ]);
      final playwright = _playwright(gateway);
      final commission = _commission(own: [
        CommissionLine('Hold on!', speakers: const ['Mimi'])
      ]);
      final planned = await playwright.plan(commission);
      expect(planned.plan.beats, ['Up.', 'BUT down.']);
      final played = await playwright.write(commission, planned.plan);
      final edited =
          await playwright.edit(commission, planned.plan, played.play);
      final revised = await playwright.revise(
          commission, planned.plan, edited.play, ['Scene 2: let Mimi cheer']);
      expect(revised.play.lines.last, const PlayLine('Mimi', 'Again!'));
      final [plan, write, edit, revise] = gateway.requests;
      String user(AiRequest r) => (r.parts.single as AiText).text;
      expect(plan.instructions, contains('PREMISES:'));
      expect(plan.instructions, isNot(contains('Write the story as a play')));
      expect(write.instructions, contains('Write the story as a play'));
      expect(user(write), contains('The plan:\n"""\nWANT: the kite'));
      // The cold edit: no craft core, no plan, no cards; the play and the own lines.
      expect(edit.instructions, isNot(contains(deck.core)));
      expect(edit.instructions, contains('Read the play below as a bored'));
      expect(user(edit), startsWith('The family\'s own lines'));
      expect(user(edit), isNot(contains('The family asks for')));
      expect(user(edit), contains('The play:\n"""\nTITLE: The kite'));
      expect(revise.instructions, contains(reviseTask));
      expect(revise.instructions, contains('Write the story as a play'));
      expect(user(revise), contains('The plan it was written to:'));
      expect(user(revise),
          contains('Change requests:\n- Scene 2: let Mimi cheer'));
    });
  });

  group('the answers', () {
    test('a play with a problem is asked again once; the better one is kept',
        () async {
      final crowd = [for (var i = 0; i < 7; i++) 'F$i: Whoosh!'].join('\n');
      final gateway = ScriptedGateway([
        _text('TITLE: T\nNarrator: Windy.\n$crowd$_filler'),
        _text('TITLE: T\nNarrator: Windy.\nKite: Whoosh!$_filler'),
      ]);
      final written = await _playwright(gateway).planAndWrite(_commission());
      expect(written.receipt.sends, 2);
      expect(written.problems, isEmpty);
      // The kite, a thing, speaks: any figure may be given lines.
      expect(speakersOf(written.play), ['Kite']);
      final repair = (gateway.requests.last.parts.single as AiText).text;
      expect(repair, contains(repairTask));
      expect(
          repair,
          contains(
              'Your answer:\n"""\nTITLE: T\nNarrator: Windy.\nF0: Whoosh!'));
      expect(repair, contains('- 7 figures speak: at most 6'));
    });

    test('a thing that speaks is no problem: the play is kept as written',
        () async {
      final gateway = ScriptedGateway([
        _text('TITLE: T\nNarrator: Windy.\nKite: Whoosh!$_filler'),
      ]);
      final written = await _playwright(gateway).planAndWrite(_commission());
      expect(written.receipt.sends, 1);
      expect(written.problems, isEmpty);
      expect(speakersOf(written.play), ['Kite']);
    });

    test(
        'a play still with its problem after the repair is kept, never dropped',
        () async {
      // Own lines: the play is as long as the family's lines make it.
      const lost = 'TITLE: T\nNarrator: Windy.';
      final gateway = ScriptedGateway([_text(lost), _text(lost)]);
      final written = await _playwright(gateway).planAndWrite(_commission(own: [
        CommissionLine('Hold on!', speakers: const ['Mimi'])
      ]));
      expect(written.play.lines.single.text, 'Windy.');
      expect(written.problems.single, contains('"Hold on!" (Mimi) is missing'));
      expect(written.receipt.sends, 2);
    });

    test('no play after the repair: invalid, with the answer and what it cost',
        () async {
      final gateway =
          ScriptedGateway([_text('I cannot.'), _text('Still nothing.')]);
      await expectLater(
          _playwright(gateway).planAndWrite(_commission()),
          throwsA(isA<PlaywrightInvalid>()
              .having((p) => p.text, 'text', 'Still nothing.')
              .having((p) => p.receipt.sends, 'sends', 2)
              .having((p) => p.problems.single, 'problem', noPlayProblem)));
    });

    test('a plan without beats is asked again, then invalid', () async {
      final gateway =
          ScriptedGateway([_text('WANT: it'), _text('WANT: it, again')]);
      await expectLater(_playwright(gateway).plan(_commission()),
          throwsA(isA<PlaywrightInvalid>()));
      expect(gateway.requests, hasLength(2));
    });

    test('the failures, one to one', () async {
      Future<void> fails(Object failure, PlaywrightAiProblem problem) =>
          expectLater(
              _playwright(ScriptedGateway([failure]))
                  .planAndWrite(_commission()),
              throwsA(isA<PlaywrightAiFailed>()
                  .having((p) => p.problem, 'problem', problem)));
      await fails(const AiOffline(), PlaywrightAiProblem.offline);
      await fails(const AiNoCredit(), PlaywrightAiProblem.noCredit);
      await fails(const AiProviderUnavailable(),
          PlaywrightAiProblem.providerUnavailable);
    });

    test('a word in the commission: nothing is sent, the place is named',
        () async {
      final gateway = ScriptedGateway([_text(_play)], words: testWords);
      await expectLater(
          _playwright(gateway)
              .planAndWrite(_commission(wish: 'A story with $testBadWord.')),
          throwsA(isA<PlaywrightUnsuitableRequest>()
              .having((p) => p.findings.single.kind, 'kind', 'prompt')
              .having((p) => p.audience, 'audience', 'child')));
      expect(gateway.requests, isEmpty);
    });

    test('a word in the answer after the retry: kept with its play', () async {
      final bad = 'TITLE: T\nNarrator: $testBadWord.$_filler';
      final gateway =
          ScriptedGateway([_text(bad), _text(bad)], words: testWords);
      await expectLater(
          _playwright(gateway).planAndWrite(_commission()),
          throwsA(isA<PlaywrightUnsuitableAnswer>()
              .having((p) => p.play?.title, 'play', 'T')
              .having((p) => p.receipt.sends, 'sends', 2)));
    });

    test('a deck without the play step can\'t write', () async {
      final empty = CraftDeck(
          [CraftCard(kind: CardKinds.core, id: 'craftCore', text: 'Craft.')]);
      await expectLater(
          _playwright(ScriptedGateway([_text(_play)]), deck: empty)
              .planAndWrite(_commission()),
          throwsA(isA<MissingCard>()));
    });
  });

  group('the estimate', () {
    test('sums the steps, each with its repair', () async {
      final gateway = ScriptedGateway(const []);
      final playwright = _playwright(gateway);
      final one = await playwright.estimateCostUsd(_commission(),
          steps: WriterSteps.pipeline);
      expect(gateway.estimated, hasLength(1));
      final three = await playwright.estimateCostUsd(_commission(),
          steps: WriterSteps.planPlayEdit);
      expect(gateway.estimated, hasLength(4));
      expect(three!, greaterThan(one!));
      expect(
          await playwright.estimateCostUsd(_commission(),
              steps: WriterSteps.singleCall),
          0);
      await playwright.estimateCostUsd(_commission(),
          steps: WriterSteps.pipeline, revising: true);
      expect(gateway.estimated.last.instructions, contains(reviseTask));
      expect(await playwright.maxCostUsd('de', steps: WriterSteps.pipeline),
          greaterThanOrEqualTo(one));
    });
  });
}
