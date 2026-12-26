// SPDX-License-Identifier: AGPL-3.0-or-later

// The local pre-selection and the request with the library's candidates (plan
// story-types-b-c, T2): scoring by text metadata (the German prompt, the language bridge, the
// style words), a varied choice, the budget, and a recorded answer that casts a candidate.
// Synthetic figures only: no child drew or named them.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/writing/domain/library_candidates.dart'
    show promptWords, wordsMatch;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import 'package:kritzel_theater/features/stories/writing/domain/look_choices_text.dart';

import 'look_vocabulary_fixture.dart';
import 'writing_fixtures.dart';
import '../playwright/craft_deck_fixture.dart';

FigureCandidate _figure(String id,
        {String drawing = 'd',
        String? name,
        String? what,
        String? summary,
        List<String> tags = const [],
        List<String> technique = const [],
        int uses = 0,
        int day = 1,
        bool plate = false}) =>
    FigureCandidate(
      ref: FigureRef(id),
      drawing: DrawingRef(drawing),
      facts: FigureFacts(
          name: name,
          what: what,
          summary: summary,
          tags: tags,
          drawingTechnique: technique,
          plate: plate),
      createdAt: DateTime.utc(2026, 12, day),
      uses: uses,
    );

StageSetCandidate _set(String id,
        {String? title, String? setting, int day = 1, int uses = 0}) =>
    StageSetCandidate(
      stageSet: StageSet(
          id: StageSetId(id),
          title: title,
          setting: setting,
          createdAt: DateTime.utc(2026, 12, day),
          updatedAt: DateTime.utc(2026, 12, day),
          screens: [
            StageScreen(id: const ScreenId('s'), base: const PaperScreenBase())
          ]),
      uses: uses,
    );

List<String> _ids(LibraryChoice c) => [for (final f in c.figures) f.ref.id];

void main() {
  group('libraryCandidates', () {
    final library = [
      _figure('flower', drawing: 'garden', what: 'Blume', day: 9),
      _figure('ritter', drawing: 'castle', name: 'Ritter', day: 2),
      // As a German scan describes it: what in German, tags in English.
      _figure('knight',
          drawing: 'castle',
          what: 'Ritter',
          tags: const ['kind:knight', 'mood:dark']),
      _figure('cat', drawing: 'home', what: 'Katze', day: 8),
      _figure('dragon', drawing: 'cave', what: 'Drache', day: 3),
    ];

    test('a German prompt ranks the knights above unrelated figures', () {
      final choice = libraryCandidates(
          prompt: 'eine dunkle Rittergeschichte',
          figures: library,
          stageSets: const []);
      expect(_ids(choice).take(2), unorderedEquals(['ritter', 'knight']));
      // The rest follows (newest first), so the writer still has a choice.
      expect(_ids(choice).skip(2), ['flower', 'cat', 'dragon']);
    });

    test('an English prompt finds the English tags', () {
      final choice = libraryCandidates(
          prompt: 'a dark knight story', figures: library, stageSets: const []);
      expect(_ids(choice).first, 'knight');
    });

    test('the language bridge: a fixed tag word by its label', () {
      final choice = libraryCandidates(
        prompt: 'etwas Fröhliches',
        figures: [
          _figure('sad', tags: const ['mood:sad'], day: 9),
          _figure('happy', tags: const ['mood:cheerful']),
        ],
        stageSets: const [],
        tagLabels: const {'cheerful': 'fröhlich', 'sad': 'traurig'},
      );
      expect(_ids(choice), ['happy', 'sad']);
    });

    test('style-led: the drawing\'s technique by its label', () {
      final choice = libraryCandidates(
        prompt: 'Bleistift-Ritter und Drachen',
        figures: [
          _figure('painted', what: 'Ritter', technique: const ['paint']),
          _figure('drawn', what: 'Ritter', technique: const ['pencil']),
          _figure('dragon', what: 'Drache', technique: const ['pencil']),
          _figure('cat', what: 'Katze', day: 9),
        ],
        stageSets: const [],
        tagLabels: const {'pencil': 'Bleistift', 'paint': 'Farbe'},
      );
      expect(_ids(choice), ['drawn', 'dragon', 'painted', 'cat']);
    });

    test('varied: at most four figures per drawing, plates never', () {
      final choice = libraryCandidates(
        prompt: 'Hasen',
        figures: [
          for (var i = 0; i < 6; i++)
            _figure('rabbit$i', drawing: 'meadow', what: 'Hase', day: i + 1),
          _figure('plate', drawing: 'meadow', what: 'Hase', plate: true),
          _figure('owl', drawing: 'night', what: 'Eule'),
        ],
        stageSets: const [],
      );
      expect(_ids(choice), ['rabbit5', 'rabbit4', 'rabbit3', 'rabbit2', 'owl']);
    });

    test('without a prompt: fewer uses first, then newer', () {
      final choice = libraryCandidates(
        prompt: '',
        figures: [
          _figure('old', day: 1),
          _figure('new', day: 9),
          _figure('used', day: 10, uses: 3),
        ],
        stageSets: const [],
      );
      expect(_ids(choice), ['new', 'old', 'used']);
    });

    test('the way\'s own things and the figures on its stage sets stay out',
        () {
      final choice = libraryCandidates(
        prompt: 'Wiese',
        figures: [
          _figure('rabbit', what: 'Hase'),
          _figure('cat', what: 'Katze'),
          _figure('owl', what: 'Eule'),
        ],
        stageSets: [
          StageSetCandidate(stageSet: meadowSet()),
          _set('forest', title: 'Der Wald'),
        ],
        ownFigures: const [FigureRef('cat')],
        ownStageSets: const [StageSetId('set1')],
      );
      expect(_ids(choice), isEmpty);
      expect(
          [for (final s in choice.stageSets) s.stageSet.id.value], ['forest']);
    });

    test('stage sets: scored by title and setting, at most three', () {
      final choice = libraryCandidates(
        prompt: 'eine Burg im Dunkeln',
        figures: const [],
        stageSets: [
          _set('beach', title: 'Am Strand', day: 9),
          _set('castle', title: 'Die Burg'),
          _set('night', setting: 'ein dunkler Wald'),
          _set('zoo', title: 'Zoo', day: 8),
          _set('room', title: 'Kinderzimmer', day: 7),
        ],
      );
      expect([for (final s in choice.stageSets) s.stageSet.id.value],
          ['castle', 'night', 'beach']);
    });

    test('words match by stem and compound, not by short fragments', () {
      expect(promptWords('Die Drachen und der Ritter!'), ['drach', 'ritt']);
      expect(wordsMatch('rittergeschicht', 'ritt'), isTrue);
      expect(wordsMatch('dunkl', 'dunk'), isTrue);
      expect(wordsMatch('katz', 'kat'), isFalse);
    });
  });

  group('the request with candidates', () {
    final extra = FigureFacts(name: 'Ritter', what: 'Ritter', summary: 'x');

    test('candidates follow the picks, marked optional', () {
      final forest = StageSet(
        id: const StageSetId('forest'),
        title: 'Der Wald',
        createdAt: created,
        updatedAt: created,
        screens: [
          StageScreen(
              id: const ScreenId('w'),
              base: const PaperScreenBase(),
              figures: [
                PlacedFigure(
                    id: const PlacedFigureId('pd'),
                    figure: const FigureRef('dragon'),
                    x: 0.5,
                    y: 0.8,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
        ],
      );
      final build = buildStoryRequest(meadowBrief(),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [
            meadowSet()
          ],
          facts: {
            ...meadowFacts,
            const FigureRef('knight'): extra,
            const FigureRef('dragon'): FigureFacts(what: 'Drache'),
          },
          optionalStageSets: [
            forest
          ],
          optionalFigures: const [
            FigureRef('knight'),
            FigureRef('gone')
          ]);
      final request = (build as StoryRequestReady).request;
      expect([for (final p in request.places) (p.alias, p.optional)],
          [('p1', false), ('p2', false), ('p3', true)]);
      expect([
        for (final f in request.figures) (f.ref.id, f.optional)
      ], [
        ('cat', false),
        ('rabbit', false),
        ('ball', false),
        ('tree', false),
        ('owl', false),
        ('dragon', true),
        ('knight', true),
      ]);
      expect(request.hasOptional, isTrue);
      expect(request.inputText,
          contains('Optional stage set from the family\'s library "Der Wald"'));
      expect(request.inputText,
          contains('Optional figures from the family\'s library'));
      // The brief keeps only the family's picks.
      expect(request.brief.figures, const [FigureRef('cat')]);
    });

    test(
        'the largest library stays under the limit with the looks counted '
        'first; whole candidates only', () async {
      final looks = await shippedChoices();
      final facts = <FigureRef, FigureFacts>{...meadowFacts};
      final refs = <FigureRef>[];
      for (var i = 0; i < maxCandidateFigures * 3; i++) {
        final ref = FigureRef('c$i');
        refs.add(ref);
        facts[ref] = FigureFacts(
            name: 'Figur $i',
            what: 'ein Wesen',
            summary: 'Ein langes Wesen ' * 25,
            tags: const ['kind:creature', 'mood:cheerful', 'pose:standing']);
      }
      final build = buildStoryRequest(meadowBrief(),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [meadowSet()],
          facts: facts,
          optionalFigures: refs,
          looks: looks);
      final request = (build as StoryRequestReady).request;
      expect(
          request.inputText.length, lessThanOrEqualTo(maxStoryInputCharacters));
      // The looks are whole; the candidates got the room that is left.
      expect(request.inputText, contains(describeLookChoices(looks)));
      final without = (buildStoryRequest(meadowBrief(),
              deck: shippedCraftDeck,
              language: 'de',
              stageSets: [meadowSet()],
              facts: facts,
              optionalFigures: refs) as StoryRequestReady)
          .request;
      expect(request.figures.where((f) => f.optional).length,
          lessThan(without.figures.where((f) => f.optional).length));
      final optional = [
        for (final f in request.figures)
          if (f.optional) f
      ];
      expect(optional, isNotEmpty);
      expect(optional.length, lessThan(refs.length));
      // Every one is whole: its summary is in the input.
      for (final f in optional) {
        expect(request.inputText, contains('"${f.facts!.name}"'));
      }
    });

    test('the family\'s own material over the limit is still too much', () {
      final build = buildStoryRequest(meadowBrief(prompt: 'x' * 15000),
          deck: shippedCraftDeck,
          language: 'de',
          stageSets: [meadowSet()],
          facts: meadowFacts,
          optionalFigures: const [FigureRef('cat')]);
      expect(build, isA<StoryRequestTooMuch>());
    });

    test('a recorded answer casting a candidate maps to a valid script', () {
      final request = (buildStoryRequest(StoryBrief(prompt: 'Ritter'),
                  deck: shippedCraftDeck,
                  language: 'de',
                  stageSets: const [],
                  facts: {const FigureRef('knight'): extra},
                  optionalFigures: const [FigureRef('knight')])
              as StoryRequestReady)
          .request;
      final (:script, :mapped) = mapWrittenStory(
          readStory(_answer(cast: [
            {
              'role': 'ritter',
              'name': 'Ritter',
              'figure': 'f1',
              'voice': 'deep'
            }
          ], start: [
            {
              'role': 'ritter',
              'figure': 'f1',
              'x': 0.5,
              'y': 0.8,
              'size': 1,
              'looks': 'right'
            }
          ], who: 'ritter')),
          request);
      expect(mapped.problems, isEmpty);
      expect(validateScript(script), isA<ValidScript>());
      expect(script.cast.single.figure, const FigureRef('knight'));
      final used = usedOptional(script, request);
      expect(used.figures, const [FigureRef('knight')]);
      expect(used.stageSets, isEmpty);
    });

    test('an answer that ignores every candidate is valid too', () {
      final request = (buildStoryRequest(StoryBrief(prompt: 'Ritter'),
                  deck: shippedCraftDeck,
                  language: 'de',
                  stageSets: const [],
                  facts: {const FigureRef('knight'): extra},
                  optionalFigures: const [FigureRef('knight')])
              as StoryRequestReady)
          .request;
      final (:script, :mapped) = mapWrittenStory(
          readStory(_answer(cast: const [], start: const [], who: 'narrator')),
          request);
      expect(mapped.problems, isEmpty);
      expect(validateScript(script), isA<ValidScript>());
      expect(usedOptional(script, request).figures, isEmpty);
    });
  });
}

Map<String, Object?> _answer(
        {required List<Map<String, Object?>> cast,
        required List<Map<String, Object?>> start,
        required String who}) =>
    {
      'title': 'Der Ritter',
      'mood': 'calm',
      'look': 'paper',
      'outline': [
        {'scene': 1, 'id': '', 'place': 'paper', 'summary': 'Ein Ritter.'}
      ],
      'cast': cast,
      'scenes': [
        {
          'scene': 1,
          'id': '',
          'place': 'paper',
          'transition': 'fade',
          'journey': false,
          'start': start,
          'steps': [
            {
              'action': 'say',
              'who': who,
              'text': 'Ich bin ein Ritter.',
              'x': 0,
              'y': 0,
              'side': 'none',
              'seconds': 0,
              'amount': 0,
              'parts': const [],
            },
          ],
          'stageWish': '',
        },
      ],
    };
