// SPDX-License-Identifier: AGPL-3.0-or-later

// A figure's size from the request to the stage (the fix of 2026-12-30): the request shows a
// placed figure's size as the format counts it (1 = its usual size on that place), the
// instructions say so, and the answer's mapping multiplies by the usual size. A writer that
// copies the number it was shown must play the figure at its usual size. Before the fix the
// request showed the stage scale, and a copied number played the figure at its scale squared.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_answer.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_instructions.dart';
import 'package:kritzel_theater/features/stories/writing/data/llm/story_llm_mapping.dart';
import 'package:kritzel_theater/features/stories/writing/domain/story_request.dart'
    show sizeOverUsual, usualScale;
import 'package:kritzel_theater/features/stories/writing/writing.dart';

import '../playwright/craft_deck_fixture.dart';
import 'writing_fixtures.dart';

final _at = DateTime.utc(2026, 12, 30);

/// A stage set of one plate screen with actors at [scales] (figures `a`, `b`, …), and its
/// request.
StoryRequest _requestWith(List<double> scales,
    {List<PlacedFigure> more = const []}) {
  final ids = [for (var i = 0; i < scales.length; i++) 'abcdefgh'[i]];
  final set = StageSet(
    id: const StageSetId('flag'),
    title: 'Der Berg',
    setting: 'ein Berg mit einer Fahne',
    createdAt: _at,
    updatedAt: _at,
    screens: [
      StageScreen(
        id: const ScreenId('s'),
        base: const PlateScreenBase(FigureRef('plate')),
        figures: [
          for (final (i, id) in ids.indexed)
            PlacedFigure(
                id: PlacedFigureId('p$id'),
                figure: FigureRef(id),
                x: 0.15 + 0.2 * i,
                y: 0.85,
                scale: scales[i],
                role: StageRole.actor,
                makesSounds: true,
                name: 'Figur $id'),
          ...more,
        ],
      ),
    ],
  );
  return switch (buildStoryRequest(
      StoryBrief(prompt: 'Wer holt die Fahne?', stageSets: [set.id]),
      deck: shippedCraftDeck,
      language: 'de',
      stageSets: [
        set
      ],
      facts: {
        for (final id in ids)
          FigureRef(id): FigureFacts(name: 'Figur $id', what: 'Kind'),
        const FigureRef('plate'):
            FigureFacts(drawingTitle: 'Berg', plate: true),
      })) {
    StoryRequestReady(:final request) => request,
    StoryRequestTooMuch() => throw StateError('too much'),
  };
}

/// The sizes [text] shows for the figure with the alias [alias] where it is placed.
List<double> _shownSizes(String text, String alias) => [
      for (final m
          in RegExp('(?:^|[ ;:])$alias [^;]*? size ([0-9.]+)', multiLine: true)
              .allMatches(text))
        double.parse(m[1]!.replaceFirst(RegExp(r'\.$'), '')),
    ];

Map<String, Object?> _step(String action, String who,
        {double x = 0,
        double y = 0,
        double amount = 0,
        String side = 'none',
        String text = ''}) =>
    {
      'action': action,
      'who': who,
      'text': text,
      'x': x,
      'y': y,
      'side': side,
      'seconds': 0,
      'amount': amount,
      'parts': const [],
    };

/// A one-scene answer on [place]: every role of [start] (role → figure alias and size) stands
/// on stage, then [steps].
DraftStory _answer(String place, Map<String, (String, double)> start,
        {Map<String, String> offStage = const {},
        List<Map<String, Object?>> steps = const []}) =>
    readStory({
      'title': 'Die Fahne',
      'mood': 'calm',
      'look': 'paper',
      'outline': const [],
      'cast': [
        for (final MapEntry(key: role, value: (figure, _)) in start.entries)
          {'role': role, 'name': role, 'figure': figure, 'voice': 'normal'},
        for (final MapEntry(key: role, value: figure) in offStage.entries)
          {'role': role, 'name': role, 'figure': figure, 'voice': 'normal'},
      ],
      'scenes': [
        {
          'scene': 1,
          'id': '',
          'place': place,
          'transition': 'fade',
          'look': 'clear day',
          'journey': false,
          'start': [
            for (final (i, MapEntry(key: role, value: (figure, size)))
                in start.entries.indexed)
              {
                'role': role,
                'figure': figure,
                'x': 0.15 + 0.2 * i,
                'y': 0.85,
                'size': size,
                'looks': 'right',
              },
          ],
          'steps': [_step('say', 'narrator', text: 'Los!'), ...steps],
          'stageWish': '',
        },
      ],
    });

void main() {
  group('the request', () {
    test('shows a placed figure at its usual size as size 1, not its scale',
        () {
      final request = meadowRequest();
      final text = request.describe();
      // Hoppel stands at scale 0.8, the tree at 1.5, the ball and the owl at 1.
      expect(text, contains('f2 "Hoppel" (actor, makes a noise'));
      expect(_shownSizes(text, 'f2'), [1.0]);
      expect(_shownSizes(text, 'f3'), [1.0]);
      expect(_shownSizes(text, 'f4'), [1.0]);
      expect(_shownSizes(text, 'f5'), [1.0]);
      expect(text, isNot(contains('size 0.80')));
      expect(text, isNot(contains('size 1.50')));
    });

    test('the stager\'s sheet shows the same sizes, brief or not', () {
      final request = meadowRequest();
      for (final text in [
        request.describeForStage(),
        request.describeForStage(brief: {'f2', 'f3', 'f4', 'f5'}),
      ]) {
        expect(_shownSizes(text, 'f2'), [1.0]);
        expect(_shownSizes(text, 'f4'), [1.0]);
        expect(text, isNot(contains('size 0.80')));
        expect(text, isNot(contains('size 1.50')));
      }
      expect(
          request.describeForStage(brief: {'f2'}), contains('f2 at x 0.30, '));
    });

    test('a figure standing twice on a place: the second over the first', () {
      final request = _requestWith([
        0.8
      ], more: [
        PlacedFigure(
            id: const PlacedFigureId('again'),
            figure: const FigureRef('a'),
            x: 0.7,
            y: 0.8,
            scale: 1.2,
            role: StageRole.actor,
            makesSounds: true,
            name: 'Figur a'),
      ]);
      final alias = request.aliasOf(const FigureRef('a'))!;
      expect(_shownSizes(request.describe(), alias), [1.0, 1.5]);
      final place = request.places.single;
      expect(sizeOverUsual(place.screen.figures.last, request, place),
          closeTo(1.5, 1e-9));
    });

    test('the writer\'s and the stager\'s instructions name the same unit', () {
      for (final text in [
        storyInstructions(task: ''),
        stageInstructions(task: ''),
      ]) {
        expect(
            text,
            contains('"size" 1 is a figure\'s usual size (as it stands in '
                'the stage set), 2 twice that.'));
        expect(text, contains('amount = its size (0 = usual)'));
      }
    });
  });

  group('from the request to the stage and back', () {
    test('an answer that keeps "size 1" places the figure at its usual scale',
        () {
      final request = meadowRequest();
      final (:script, :mapped) = mapWrittenStory(
          _answer('p1', {
            'hoppel': ('f2', 1),
            'baum': ('f4', 1),
          }),
          request);
      expect(mapped.problems, isEmpty);
      expect(mapped.needs, isEmpty);
      final scales = {
        for (final p in script.scenes.single.onStage) p.role.value: p.scale
      };
      // The usual scales, not their squares (0.64 and 2.25).
      expect(scales['hoppel'], closeTo(0.8, 1e-9));
      expect(scales['baum'], closeTo(1.5, 1e-9));
    });

    test('an answer that copies the shown sizes plays the same', () {
      final request = meadowRequest();
      final text = request.describe();
      final (:script, mapped: _) = mapWrittenStory(
          _answer('p1', {
            'hoppel': ('f2', _shownSizes(text, 'f2').single),
            'baum': ('f4', _shownSizes(text, 'f4').single),
          }),
          request);
      expect([
        for (final p in script.scenes.single.onStage) p.scale
      ], [
        closeTo(0.8, 1e-9),
        closeTo(1.5, 1e-9),
      ]);
    });

    test('entering and growing count in the usual size too', () {
      final request = meadowRequest();
      final (:script, :mapped) = mapWrittenStory(
          _answer('p1', {
            'baum': ('f4', 1)
          }, offStage: {
            'hoppel': 'f2'
          }, steps: [
            _step('enter', 'hoppel', x: 0.3, y: 0.8, amount: 1, side: 'left'),
            _step('grow', 'hoppel', amount: 2),
          ]),
          request);
      expect(mapped.problems, isEmpty);
      final steps = script.scenes.single.timeline;
      expect(steps.whereType<EnterStep>().single.scale, closeTo(0.8, 1e-9));
      expect(steps.whereType<ScaleStep>().single.factor, closeTo(1.6, 1e-9));
    });

    test('a change round sends the story back in the request\'s unit', () {
      final request = meadowRequest();
      final (:script, mapped: _) = mapWrittenStory(
          _answer('p1', {
            'hoppel': ('f2', 1)
          }, steps: [
            _step('grow', 'hoppel', amount: 2),
          ]),
          request);
      final sent = scriptAsAnswer(script, request);
      final scene = (sent['scenes']! as List).single as Map<String, Object?>;
      final start = (scene['start']! as List).single as Map<String, Object?>;
      expect(start['size'], 1.0);
      final grow = (scene['steps']! as List)
          .cast<Map<String, Object?>>()
          .singleWhere((s) => s['action'] == 'grow');
      expect(grow['amount'], 2.0);
      // And read again it is the same story.
      final again = mapWrittenStory(readStory(sent), request).script;
      expect(again.scenes.single.onStage.single.scale, closeTo(0.8, 1e-9));
    });

    test('a figure on a place where it does not stand keeps its usual size',
        () {
      final request = meadowRequest();
      // Hoppel stands on p1 at 0.8; on p2 its usual size is still that placement's.
      expect(
          usualScale(const FigureRef('rabbit'), request, request.place('p2')),
          0.8);
      final (:script, mapped: _) =
          mapWrittenStory(_answer('p2', {'hoppel': ('f2', 1)}), request);
      expect(script.scenes.single.onStage.single.scale, closeTo(0.8, 1e-9));
    });
  });

  test(
      'regression: "Die Fahne ganz oben", scales 1.59, 1.39, 1.11 and 1.24 '
      'stay, where they were squared to 2.52, 1.93, 1.24 and 1.54', () {
    const usual = [1.59, 1.39, 1.11, 1.24];
    final request = _requestWith(usual);
    final text = request.describe();
    final aliases = [
      for (final id in ['a', 'b', 'c', 'd']) request.aliasOf(FigureRef(id))!
    ];
    // What the writers were shown before the fix, and copied.
    for (final scale in usual) {
      expect(text, isNot(contains('size ${scale.toStringAsFixed(2)}')));
    }
    final shown = [for (final a in aliases) _shownSizes(text, a).single];
    expect(shown, [1.0, 1.0, 1.0, 1.0]);
    final (:script, :mapped) = mapWrittenStory(
        _answer('p1', {
          for (final (i, a) in aliases.indexed) 'r${'abcd'[i]}': (a, shown[i]),
        }),
        request);
    expect(mapped.problems, isEmpty);
    expect(mapped.needs, isEmpty);
    final played = [for (final p in script.scenes.single.onStage) p.scale];
    for (final (i, scale) in usual.indexed) {
      expect(played[i], closeTo(scale, 1e-9));
      expect(played[i], isNot(closeTo(scale * scale, 0.05)));
    }
  });
}
