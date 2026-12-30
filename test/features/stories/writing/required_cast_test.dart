// SPDX-License-Identifier: AGPL-3.0-or-later

// "Everyone plays" (ADR-0035; plan one-tap-from-anywhere, T4): who must be on stage, who is
// missing from a script, and what the writer is told. Synthetic figures only.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/domain/play_commission_source.dart';
import 'package:kritzel_theater/features/stories/writing/domain/required_cast.dart'
    show everyonePlaysRepair;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart';
import 'look_vocabulary_fixture.dart';
import 'writing_fixtures.dart';

StoryBrief _brief(
        {bool everyonePlays = true, List<FigureRef> leftOut = const []}) =>
    StoryBrief(
      prompt: 'Hoppel sucht seinen Ball.',
      stageSets: const [StageSetId('set1')],
      figures: const [FigureRef('cat')],
      everyonePlays: everyonePlays,
      leftOut: leftOut,
    );

/// A stage set of one screen with [count] actors `a1` …, and their facts.
StoryRequest _crowd(int count, {List<FigureRef> leftOut = const []}) {
  final set = StageSet(
    id: const StageSetId('crowd'),
    title: 'Viele',
    createdAt: created,
    updatedAt: created,
    screens: [
      StageScreen(
        id: const ScreenId('a'),
        base: const PaperScreenBase(),
        figures: [
          for (var i = 1; i <= count; i++)
            PlacedFigure(
                id: PlacedFigureId('p$i'),
                figure: FigureRef('a$i'),
                x: 0.1 * i,
                y: 0.9,
                role: StageRole.actor,
                makesSounds: true),
        ],
      ),
    ],
  );
  return switch (buildStoryRequest(
      StoryBrief(
          stageSets: const [StageSetId('crowd')],
          everyonePlays: true,
          leftOut: leftOut),
      deck: shippedCraftDeck,
      language: 'en',
      stageSets: [set],
      facts: {
        for (var i = 1; i <= count; i++)
          FigureRef('a$i'): FigureFacts(name: 'Actor $i', what: 'child'),
      },
      effects: shippedLookCatalog.writerEffects)) {
    StoryRequestReady(:final request) => request,
    StoryRequestTooMuch() => throw StateError('too much'),
  };
}

List<String> _ids(Iterable<StoryFigure> figures) =>
    [for (final f in figures) f.ref.id];

void main() {
  group('requiredCast', () {
    test('nobody unless the family asked', () {
      final request = meadowRequest(brief: _brief(everyonePlays: false));
      expect(requiredCast(request), isEmpty);
      expect(beyondRequiredCast(request), isEmpty);
      expect(request.inputText, isNot(contains('Everyone plays')));
    });

    test('who can act or move, in the request\'s order: no scenery, no plate',
        () {
      final request = meadowRequest(brief: _brief());
      // The rabbit acts, the ball moves, the cat was chosen; the tree and the owl stand still,
      // the plate is the background.
      expect(_ids(requiredCast(request)),
          unorderedEquals(['rabbit', 'ball', 'cat']));
      expect(
          _ids(requiredCast(request)),
          _ids(request.figures.where(
              (f) => const {'rabbit', 'ball', 'cat'}.contains(f.ref.id))),
          reason: 'the request\'s order');
    });

    test('a figure the library calls fixed plays when its stage set lets it',
        () {
      final request = switch (buildStoryRequest(_brief(),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [meadowSet()],
          facts: {
            ...meadowFacts,
            // The library's role is fixed; the meadow places it as an actor.
            const FigureRef('rabbit'): FigureFacts(
                name: 'Hoppel', what: 'Hase', role: StageRole.fixed),
          },
          effects: shippedLookCatalog.writerEffects)) {
        StoryRequestReady(:final request) => request,
        StoryRequestTooMuch() => throw StateError('too much'),
      };
      expect(_ids(requiredCast(request)), contains('rabbit'));
    });

    test('left out: not required, and one the library lost is skipped', () {
      final request = meadowRequest(
          brief:
              _brief(leftOut: const [FigureRef('ball'), FigureRef('nobody')]));
      expect(_ids(requiredCast(request)), unorderedEquals(['rabbit', 'cat']));
    });

    test('above six: the first six of the order; the others stay offered', () {
      final request = _crowd(8);
      expect(_ids(requiredCast(request)), ['a1', 'a2', 'a3', 'a4', 'a5', 'a6']);
      expect(_ids(beyondRequiredCast(request)), ['a7', 'a8']);
      expect(_ids(request.figures), containsAll(['a7', 'a8']),
          reason: 'still offered to the writer');
      // Leaving one out lets the next one in.
      final other = _crowd(8, leftOut: const [FigureRef('a2')]);
      expect(_ids(requiredCast(other)), ['a1', 'a3', 'a4', 'a5', 'a6', 'a7']);
      expect(_ids(beyondRequiredCast(other)), ['a8']);
    });
  });

  group('castMissing', () {
    const hero = RoleId('hero'), ball = RoleId('ball'), cat = RoleId('cat');
    StoryScript script(
            {List<Placement> first = const [],
            List<TimelineStep> steps = const []}) =>
        StoryScript(cast: const [
          CastMember(id: hero, name: 'Hoppel', figure: FigureRef('rabbit')),
          CastMember(id: ball, name: 'Ball', figure: FigureRef('ball')),
          CastMember(id: cat, name: 'Mimi', figure: FigureRef('cat')),
        ], scenes: [
          Scene(id: 's1', onStage: first, timeline: [
            const SayStep(Narrator(), 'Es war einmal.'),
            ...steps,
          ]),
          Scene(
              id: 's2',
              timeline: const [SayStep(Narrator(), 'Und dann war es gut.')]),
        ]);
    const required = [FigureRef('rabbit'), FigureRef('ball'), FigureRef('cat')];

    test('a role that is cast but on stage in no scene is missing', () {
      expect(castMissing(script(), required), required);
    });

    test('a placed role counts, though it never speaks', () {
      final s = script(first: const [
        Placement(role: ball, at: StagePoint(0.5, 0.9)),
      ]);
      expect(castMissing(s, required),
          const [FigureRef('rabbit'), FigureRef('cat')]);
    });

    test('entering counts, alone or together with another step', () {
      final s = script(steps: [
        const EnterStep(hero, StagePoint(0.3, 0.9)),
        TogetherStep([
          const EnterStep(cat, StagePoint(0.7, 0.9)),
          const SayStep(Narrator(), 'Da kommt Mimi.'),
        ]),
      ]);
      expect(castMissing(s, required), const [FigureRef('ball')]);
    });

    test('a figure nobody is cast with is missing; each is named once', () {
      expect(
          castMissing(script(), const [
            FigureRef('owl'),
            FigureRef('owl'),
          ]),
          const [FigureRef('owl')]);
      expect(castMissing(script(), const []), isEmpty);
    });
  });

  group('what the writer is told', () {
    test('the request names who must play, by alias and name', () {
      final request = meadowRequest(brief: _brief());
      final text = request.inputText;
      expect(text, contains('Everyone plays'));
      for (final figure in requiredCast(request)) {
        expect(text, contains(figure.alias));
      }
      final line =
          text.split('\n').firstWhere((l) => l.contains('Everyone plays'));
      final tree = request.figures.firstWhere((f) => f.ref.id == 'tree');
      expect(line, isNot(contains('${tree.alias} ')),
          reason: 'scenery is not asked for');
      expect(line, contains('Hoppel'));
    });

    test('the commission marks who must play, and the cast sheet says it', () {
      final request = meadowRequest(brief: _brief());
      final commission = commissionOf(request, audience: 'child');
      final must = [
        for (final f in commission.figures)
          if (f.mustPlay) f.name,
      ];
      expect(must, hasLength(requiredCast(request).length));
      expect(must, containsAll(['Hoppel', 'Mimi']));
      final plain = commissionOf(
          meadowRequest(brief: _brief(everyonePlays: false)),
          audience: 'child');
      expect(plain.figures.any((f) => f.mustPlay), isFalse);
    });

    test('the repair names the missing figures and asks for nothing else', () {
      final request = meadowRequest(brief: _brief());
      final missing = requiredCast(request).take(2).toList();
      final text = everyonePlaysRepair(missing);
      expect(text, startsWith('Everyone plays:'));
      for (final figure in missing) {
        expect(text, contains(figure.alias));
      }
      expect(text, contains('Change nothing else'));
    });
  });

  test('six pictures with everyone required: what the list adds to the request',
      () {
    // Plan one-tap-from-anywhere, T4's stop condition: the request of a one-tap story from
    // six pictures with the required list against the request's size limit. The list names at
    // most six figures, so it adds a bounded number of characters, whatever the pictures hold.
    StageSet six(int perScreen) => StageSet(
          id: const StageSetId('six'),
          title: 'Sechs Bilder',
          setting: 'ein langer Weg durch sechs gemalte Bilder',
          createdAt: created,
          updatedAt: created,
          screens: [
            for (var s = 0; s < StageSetLimits.maxScreens; s++)
              StageScreen(
                id: ScreenId('s$s'),
                base: const PaperScreenBase(),
                way: s == 0 ? null : ScreenWay(toward: ScreenDirection.right),
                figures: [
                  for (var i = 0; i < perScreen; i++)
                    PlacedFigure(
                        id: PlacedFigureId('p$s-$i'),
                        figure: FigureRef('f$s-$i'),
                        x: 0.05 + 0.9 * i / perScreen,
                        y: 0.9,
                        role: switch (i % 4) {
                          0 || 1 => StageRole.actor,
                          2 => StageRole.movable,
                          _ => StageRole.fixed,
                        },
                        makesSounds: i % 4 < 2,
                        name: 'Figur $s-$i'),
                ],
              ),
          ],
        );
    (int, int, List<StoryFigure>) sizes(int perScreen) {
      final set = six(perScreen);
      final facts = {
        for (final screen in set.screens)
          for (final placed in screen.figures)
            placed.figure: FigureFacts(
                name: placed.name,
                role: placed.role,
                makesSounds: placed.makesSounds,
                what: 'ein gemaltes Tier',
                sizeClass: 'small',
                tags: const ['kind:animal', 'character:cheeky'],
                looks: 'right',
                drawingTitle: 'Ein Bild mit Figuren',
                drawingStyle: const ['scribbly'],
                drawingTechnique: const ['crayon']),
      };
      StoryRequestBuild build(bool everyonePlays) => buildStoryRequest(
          StoryBrief(
              prompt: 'Alle feiern ein Fest.',
              stageSets: const [StageSetId('six')],
              everyonePlays: everyonePlays),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [set],
          facts: facts,
          // Measured without a limit: the sizes are what is compared.
          limit: 1 << 30,
          effects: shippedLookCatalog.writerEffects);
      final asked = (build(true) as StoryRequestReady).request;
      final plain = (build(false) as StoryRequestReady).request;
      return (
        asked.inputText.length,
        plain.inputText.length,
        requiredCast(asked)
      );
    }

    for (final perScreen in [4, 8, StageSetLimits.maxFigures]) {
      final (asked, plain, required) = sizes(perScreen);
      // ignore: avoid_print
      print('six pictures with $perScreen figures each: $asked characters with '
          'the required list, $plain without (+${asked - plain}); limit '
          '$maxStoryInputCharacters');
      expect(required, hasLength(ScriptLimits.maxCharacters));
      expect(asked - plain, lessThan(600),
          reason: 'the list names six figures, no more');
    }
    // Six pictures as families draw them (four figures each) fit with the list.
    final (asked, _, _) = sizes(4);
    expect(asked, lessThanOrEqualTo(maxStoryInputCharacters));
  });
}
