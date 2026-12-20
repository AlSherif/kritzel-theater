// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_language.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_uses.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_fixtures.dart';

ResourceRef _ref(ResourceKind kind, String id) => ResourceRef(kind, id);

void main() {
  test(
      'storyUses: figures, drawings, screens with their stage sets, recordings',
      () {
    final story = everyTypeStory();
    final uses = storyUses(story);
    // Every figure the story uses.
    for (final figure in story.figures) {
      expect(uses, contains(_ref(ResourceKind.figure, figure.id)));
    }
    expect(
        uses,
        containsAll([
          // Sources and image backdrops (scene and travel tile).
          _ref(ResourceKind.drawing, 'd-1'),
          _ref(ResourceKind.drawing, 'd-2'),
          _ref(ResourceKind.drawing, 'd-tile'),
          // A screen reference and its stage set.
          _ref(ResourceKind.screen, 'set-1/screen-2'),
          _ref(ResourceKind.stageSet, 'set-1'),
          // A recorded line.
          _ref(ResourceKind.recording, 'm-1'),
        ]));
    expect(
        uses.where((u) =>
            u.kind == ResourceKind.story || u.kind == ResourceKind.plate),
        isEmpty);
    // Each figure once, the three drawings, one screen, one stage set, one recording.
    expect(uses.length, story.figures.length + 3 + 1 + 1 + 1);
  });

  test('storyUses counts what a step this version can\'t read may name', () {
    // ADR-0026: a newer say or transform step kept as it was read.
    final story = everyTypeStory();
    final script = switch (story.content) {
      ScriptedStory(:final script) => script,
    };
    final first = script.scenes.first;
    final withOpaque = story.withContent(ScriptedStory(StoryScript(
      cast: script.cast,
      mood: script.mood,
      style: script.style,
      scenes: [
        Scene(
          id: first.id,
          transition: first.transition,
          backdrop: first.backdrop,
          onStage: first.onStage,
          travel: first.travel,
          timeline: [
            ...first.timeline,
            OpaqueStep(JsonExtras(const {
              'type': 'say',
              'speaker': {'shape': 'new'},
              'text': 'Hi',
              'recording': 'm-opaque',
            })),
            OpaqueStep(JsonExtras(const {
              'type': 'transform',
              'to': 'f-opaque',
              'parts': [
                {'figure': 'f-deep'}
              ],
              'at': {'x': 0.5, 'y': 0.5},
            })),
          ],
        ),
        ...script.scenes.skip(1),
      ],
    )));
    final uses = storyUses(withOpaque);
    expect(
        uses,
        containsAll([
          _ref(ResourceKind.recording, 'm-opaque'),
          _ref(ResourceKind.figure, 'f-opaque'),
          _ref(ResourceKind.figure, 'f-deep'),
        ]));
    expect(uses.length, storyUses(story).length + 3);
  });

  group('storyVoiceLanguage', () {
    test('German and English get their region', () {
      expect(storyVoiceLanguage('de'), 'de-DE');
      expect(storyVoiceLanguage('en'), 'en-US');
    });

    test('a tag with a region and other languages stay as given', () {
      expect(storyVoiceLanguage('de-AT'), 'de-AT');
      expect(storyVoiceLanguage('en-GB'), 'en-GB');
      expect(storyVoiceLanguage('fr'), 'fr');
    });
  });
}
