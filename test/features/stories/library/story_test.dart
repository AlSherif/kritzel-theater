// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';

Story _story(StoryScript script, {List<String> tags = const []}) => Story(
      id: const StoryId('s'),
      title: 't',
      language: 'en',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      tags: tags,
      content: ScriptedStory(script),
    );

CanvasBackdrop _canvas(List<String> figures) => CanvasBackdrop(items: [
      for (final f in figures)
        BackdropItem(figure: FigureRef(f), at: const StagePoint(0.5, 0.5)),
    ]);

void main() {
  group('Story.figures', () {
    test(
        'cast in cast order, then per scene backdrop items and travel tile items, '
        'each figure once', () {
      final story = _story(StoryScript(
        cast: const [
          CastMember(id: RoleId('b'), name: 'B', figure: FigureRef('f-b')),
          CastMember(id: RoleId('a'), name: 'A', figure: FigureRef('f-a')),
          CastMember(id: RoleId('a2'), name: 'A2', figure: FigureRef('f-a')),
        ],
        scenes: [
          Scene(
            id: '1',
            backdrop: _canvas(['f-tree', 'f-b', 'f-house']),
            travel: Travel(tile: _canvas(['f-cloud', 'f-tree']), screens: 1),
          ),
          Scene(id: '2', backdrop: const ImageBackdrop(DrawingRef('d'))),
          Scene(
            id: '3',
            backdrop: _canvas(['f-sun']),
            travel: Travel(
                tile: const ImageBackdrop(DrawingRef('d-tile')), screens: 1),
          ),
          Scene(
            id: '4',
            travel: Travel(tile: _canvas(['f-cloud', 'f-moon']), screens: 1),
          ),
        ],
      ));

      expect(story.figures.toList(), const [
        FigureRef('f-b'),
        FigureRef('f-a'),
        FigureRef('f-tree'),
        FigureRef('f-house'),
        FigureRef('f-cloud'),
        FigureRef('f-sun'),
        FigureRef('f-moon'),
      ]);
      expect(story.figures, story.content.figures);
    });

    test('adds placement figures, then transformation figures, per scene', () {
      final story = _story(StoryScript(
        cast: const [
          CastMember(id: RoleId('a'), name: 'A', figure: FigureRef('f-a')),
        ],
        scenes: [
          Scene(
            id: '1',
            backdrop: _canvas(['f-tree']),
            onStage: const [
              Placement(
                  role: RoleId('a'),
                  at: StagePoint(0.5, 0.5),
                  figure: FigureRef('f-a-small')),
            ],
            travel: Travel(tile: Backdrop.paper, screens: 1, during: const [
              TransformStep(RoleId('a'), FigureRef('f-frog')),
            ]),
            timeline: [
              TogetherStep(const [
                TransformStep(RoleId('a'), FigureRef('f-prince')),
                WaitStep(Duration(seconds: 1)),
              ]),
              const TransformStep(RoleId('a'), FigureRef('f-a')),
            ],
          ),
          Scene(
              id: '2', backdrop: const ScreenBackdrop(ScreenRef('set/screen'))),
        ],
      ));
      expect(story.figures.toList(), const [
        FigureRef('f-a'),
        FigureRef('f-a-small'),
        FigureRef('f-tree'),
        FigureRef('f-frog'),
        FigureRef('f-prince'),
      ]);
    });

    test('is empty for a script without figures', () {
      final story =
          _story(StoryScript(cast: const [], scenes: [Scene(id: '1')]));
      expect(story.figures, isEmpty);
    });

    test('is unmodifiable', () {
      final story = _story(StoryScript(cast: const [
        CastMember(id: RoleId('a'), name: 'A', figure: FigureRef('f-a')),
      ], scenes: const []));
      expect(() => story.figures.add(const FigureRef('x')),
          throwsUnsupportedError);
    });
  });

  group('Story.sources and origin', () {
    test('default to none and made here; the sources are copied', () {
      final plain = _story(StoryScript(cast: const [], scenes: const []));
      expect(plain.sources, isEmpty);
      expect(plain.origin, ResourceOrigin.madeHere);
      final sources = [const DrawingRef('d-1')];
      final story = Story(
        id: const StoryId('s'),
        title: 't',
        language: 'en',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        sources: sources,
        origin: ResourceOrigin.demo,
        content: ScriptedStory(StoryScript(cast: const [], scenes: const [])),
      );
      sources.add(const DrawingRef('d-2'));
      expect(story.sources, const [DrawingRef('d-1')]);
      expect(() => story.sources.add(const DrawingRef('x')),
          throwsUnsupportedError);
      expect(story.origin, ResourceOrigin.demo);
    });
  });

  group('Story.tags', () {
    test('are copied: later changes to the caller\'s list do not leak in', () {
      final tags = ['fox'];
      final story =
          _story(StoryScript(cast: const [], scenes: const []), tags: tags);
      tags.add('owl');
      expect(story.tags, ['fox']);
    });

    test('are unmodifiable', () {
      final story =
          _story(StoryScript(cast: const [], scenes: const []), tags: ['fox']);
      expect(() => story.tags.add('owl'), throwsUnsupportedError);
    });
  });
}
