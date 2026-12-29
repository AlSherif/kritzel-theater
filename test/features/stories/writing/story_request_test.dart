// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show LightTags;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show screenRefOf;
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart'
    show lightKindWord;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'writing_fixtures.dart';
import '../playwright/craft_deck_fixture.dart';

void main() {
  _looksTests();
  test('places are the screens in path order, figures the chosen then placed',
      () {
    final request = meadowRequest();
    expect(request.places.map((p) => p.alias), ['p1', 'p2']);
    expect(request.place('p1')!.ref, const ScreenRef('set1/a'));
    expect(request.place('p2')!.wayIn, StageDirection.right);
    expect(request.place('p1')!.wayIn, isNull);
    expect(request.place(paperPlace), isNull);
    expect([
      for (final f in request.figures) (f.alias, f.ref.id)
    ], [
      ('f1', 'cat'),
      ('f2', 'rabbit'),
      ('f3', 'ball'),
      ('f4', 'tree'),
      ('f5', 'owl'),
    ]);
    expect(request.aliasOf(const FigureRef('owl')), 'f5');
    expect(request.placeOf(const ScreenRef('set1/b'))!.alias, 'p2');
  });

  test('the family\'s texts include placed figures and plates (ADR-0029)', () {
    final set = meadowSet();
    final first = set.screens.first;
    final renamed = set.withChanges(screens: [
      first.withChanges(figures: [
        for (final p in first.figures)
          p.id.value == 'pt'
              ? p.withChanges(
                  name: 'Gustav',
                  description: 'der knorrige Riese',
                  tags: ['uralt'])
              : p,
      ]),
      ...set.screens.skip(1),
    ]);
    final request = switch (buildStoryRequest(meadowBrief(prompt: 'Ein Fest.'),
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [renamed],
        facts: meadowFacts)) {
      StoryRequestReady(:final request) => request,
      StoryRequestTooMuch() => throw StateError('too much'),
    };
    final texts = request.familyTexts.toList();
    expect(texts,
        containsAll(['Ein Fest.', 'Gustav', 'der knorrige Riese', 'uralt']));
    expect(texts, containsAll(['Die Wiese', 'eine Wiese im Sommer', 'sommer']));
    expect(texts, contains('Wiese')); // the plate's drawing title
    expect(texts, containsAll(['Mimi', 'Katze'])); // a chosen figure's facts
  });

  test('the input is text only: names, roles, tags and the wish, no ids', () {
    final text = meadowRequest(
            brief: meadowBrief(
                tone: 'spooky',
                genre: 'ballad',
                seed: 'rescue',
                ownLines: ['Hoppel: Wo ist mein Ball?', 'Erzähler: Ende.']))
        .inputText;
    expect(
        text,
        contains('Stage set "Die Wiese", setting "eine Wiese im '
            'Sommer", tags sommer'));
    expect(text, contains('- p1: screen 1, painted from the drawing "Wiese"'));
    expect(
        text, contains('- p2: screen 2, the way in goes right from screen 1'));
    expect(
        text, contains('f2 "Hoppel" (actor, makes a noise) at x 0.30, y 0.80'));
    expect(text, contains('Painted into the picture'));
    expect(text, contains('f4 "Baum" (fixed)'));
    expect(text, contains('- f1: "Mimi"; Katze; actor, makes a noise; small'));
    expect(text, contains('kind:animal, character:cheeky'));
    expect(text, contains('The family asks for: Hoppel sucht seinen Ball.'));
    expect(text, contains('- Hoppel: Wo ist mein Ball?'));
    expect(text, contains('- narrator: Ende.'));
    expect(text, contains('Story idea: Rescue. Someone is stuck'));
    expect(text, contains('Tone (how the story feels): A little spooky.'));
    expect(text, contains('Genre (what kind of story): Ballad.'));
    expect(text, contains('Mood: spookyButKind.'));
    expect(text, contains('Write every text of the story in German'));
    // Opaque ids only: no stage set, screen or library ids.
    for (final id in ['set1', 'rabbit', 'plate-meadow', 'pr', 'cat']) {
      expect(text, isNot(contains(RegExp('\\b$id\\b'))), reason: id);
    }
  });

  test(
      '"Unbearably boring" asks for boredom performed with pride, in a play '
      'as short as any other (plan new-cards)', () {
    final text =
        meadowRequest(brief: meadowBrief(tone: 'unbearablyBoring')).inputText;
    expect(
        text,
        contains('Tone (how the story feels): Unbearably boring. Boredom '
            'performed with pride, and never inflicted'));
    expect(text, contains('The narrator is a pedant'));
    expect(text, contains('The one great event happens in plain sight'));
    expect(text, contains('the pedantry costs the narrator something'));
    expect(text, contains('Mood: calm.'));
  });

  test('the drawings\' style and technique tags of every chosen drawing', () {
    final text = meadowRequest().inputText;
    expect(text, contains('technique paint, crayon, felt_pen'));
    expect(text, contains('style scribbly'));
    expect(text, contains('suggested look: crayon'));
  });

  test('the suggested look follows the drawings\' techniques (Decision 13)',
      () {
    StoryStyle look(List<String> techniques) {
      final facts = {
        for (final (i, t) in techniques.indexed)
          FigureRef('f$i'):
              FigureFacts(drawingTitle: 'd$i', drawingTechnique: [t]),
      };
      final built = buildStoryRequest(StoryBrief(figures: [...facts.keys]),
          deck: shippedCraftDeck,
          language: 'en',
          stageSets: const [],
          facts: facts);
      return suggestedLook((built as StoryRequestReady).request);
    }

    expect(look(['crayon', 'pencil', 'paint']), StoryStyle.crayon);
    expect(look(['felt_pen']), StoryStyle.crayon);
    expect(look(['paint', 'watercolour']), StoryStyle.paper);
    expect(look([]), StoryStyle.paper);
  });

  test('without a prompt the writer makes one up; an unknown id is left out',
      () {
    final request = meadowRequest(
        brief: meadowBrief(prompt: null, tone: 'gone'), language: 'en');
    expect(request.tone, isNull);
    expect(request.mood, isNull);
    expect(request.inputText, contains('The family gave no prompt.'));
    expect(request.inputText, isNot(contains('Mood:')));
    expect(request.inputText, contains('in English'));
  });

  test('too much material is reported, not sent', () {
    final built = buildStoryRequest(meadowBrief(),
        deck: shippedCraftDeck,
        language: 'de',
        stageSets: [meadowSet()],
        facts: meadowFacts,
        limit: 200);
    expect(built, isA<StoryRequestTooMuch>());
    final tooMuch = built as StoryRequestTooMuch;
    expect(tooMuch.limit, 200);
    expect(tooMuch.characters, greaterThan(200));
  });

  test(
      'a request says its cards to every writer as the audience reads them '
      'once the audience is known, where they fit (plan new-cards)', () {
    final request = (buildStoryRequest(
            StoryBrief(stageSets: [meadowSet().id], tone: 'sarcastic'),
            deck: shippedCraftDeck,
            language: 'en',
            stageSets: [meadowSet()],
            facts: meadowFacts) as StoryRequestReady)
        .request;
    final card = shippedCraftDeck.card(CardKinds.tone, 'sarcastic')!;
    final common = request.inputText.length;
    for (final audience in ['little', 'child', 'teen', 'adult']) {
      final told = request.forAudience(audience);
      expect(told.tone!.text, shippedCraftDeck.textFor(card, audience));
      expect(told.inputText, contains(told.tone!.text));
      expect(told.forAudience('little').inputText, told.inputText);
      expect((told.brief, told.places.length, told.figures.length),
          (request.brief, request.places.length, request.figures.length));
    }
    // Without room for the audience's text the request stays as it is: it was built to fit.
    final added = request.forAudience('child').inputText.length - common;
    expect(added, greaterThan(0));
    expect(
        request.forAudience('child', limit: common + added - 1), same(request));
    expect(request.forAudience('child', limit: common + added).tone!.text,
        shippedCraftDeck.textFor(card, 'child'));
  });

  test('a narrowed input lists the other places and figures by id', () {
    final text =
        meadowRequest().describe(only: (places: {'p1'}, figures: {'f2'}));
    expect(text, contains('- p1:'));
    expect(text, isNot(contains('- p2:')));
    expect(text, contains('- f2: "Hoppel"'));
    expect(text, isNot(contains('- f1:')));
    expect(text, contains('Other places it may use: p2 screen 2.'));
    expect(text, contains('f1 "Mimi"'));
  });

  test('a cast painted figure is taken from the background (Decision 8)', () {
    final request = meadowRequest();
    final script = StoryScript(cast: const [
      CastMember(id: RoleId('baum'), name: 'Baum', figure: FigureRef('tree')),
      CastMember(id: RoleId('eule'), name: 'Eule', figure: FigureRef('owl')),
      CastMember(id: RoleId('mimi'), name: 'Mimi', figure: FigureRef('cat')),
    ], scenes: [
      Scene(
          id: 'scene_1',
          backdrop: ScreenBackdrop(request.place('p1')!.ref),
          onStage: const [
            Placement(role: RoleId('baum'), at: StagePoint(0.8, 0.9)),
          ],
          timeline: [
            SayStep(const RoleSpeaker(RoleId('baum')), 'Hallo'),
          ]),
      Scene(
          id: 'scene_2',
          backdrop: ScreenBackdrop(request.place('p2')!.ref),
          timeline: [
            const EnterStep(RoleId('mimi'), StagePoint(0.5, 0.9)),
            const EnterStep(RoleId('eule'), StagePoint(0.6, 0.5)),
          ]),
    ]);
    // The owl makes sounds: it is live, not painted, so only the tree counts.
    expect(figuresTakenFromBackground(script, request), [
      const BackgroundFigure(StageSetId('set1'), ScreenId('a'),
          PlacedFigureId('pt'), FigureRef('tree')),
    ]);
  });
}

void _looksTests() {
  test(
      'a place lists its lights by kind and number, a figure its light words '
      '(plan writer-looks, Decision 1)', () {
    final facts = {
      ...meadowFacts,
      const FigureRef('cat'): FigureFacts(
          name: 'Mimi', what: 'Laterne', light: 'lamp', glow: const ['golden']),
    };
    final request = (buildStoryRequest(meadowBrief(),
            deck: shippedCraftDeck,
            language: 'de',
            stageSets: [meadowSet()],
            facts: facts,
            lights: {
              screenRefOf(const StageSetId('set1'), const ScreenId('a')): [
                LightTags('window', glow: const ['optional']),
                LightTags('other_light'),
                LightTags('window'),
              ],
            }) as StoryRequestReady)
        .request;
    expect(
        request.inputText,
        contains('window 1 (optional: glows only with a glow step); '
            'otherLight; window 2.'));
    // A figure's light words as the writer names a source (plan effects-round-2, T6).
    expect(request.inputText, contains('; lightsource:lamp (golden)'));
    expect(lightKindWord('other_light'), 'otherLight');
    expect(lightKindWord(' lamp '), 'lamp');
    expect(lightKindWord('lantern'), 'otherLight');
  });

  test(
      'the tone\'s start looks and, for one picture without a prompt, more '
      'scenes (Decision 9)', () {
    final boring = meadowRequest(
        brief: meadowBrief(prompt: null, tone: 'unbearablyBoring'),
        language: 'en');
    expect(
        boring.inputText,
        contains('mood look boring; weather cloudy; time day (cloudy all '
            'through); the look picks the variants lightning.lame'));
    // The meadow set has two screens: no sentence.
    expect(boring.inputText, isNot(contains('two or three scenes')));
    final meadow = meadowSet();
    final one = StageSet(
        id: const StageSetId('one'),
        title: meadow.title,
        screens: [meadow.screens.first],
        createdAt: meadow.createdAt,
        updatedAt: meadow.updatedAt);
    StoryRequest onOne(String? prompt) => (buildStoryRequest(
            StoryBrief(prompt: prompt, stageSets: const [StageSetId('one')]),
            deck: shippedCraftDeck,
            language: 'en',
            stageSets: [one],
            facts: meadowFacts) as StoryRequestReady)
        .request;
    expect(
        onOne(null).inputText, contains('two or three scenes on this place'));
    expect(onOne('A ball').inputText, isNot(contains('two or three scenes')));
  });
}
