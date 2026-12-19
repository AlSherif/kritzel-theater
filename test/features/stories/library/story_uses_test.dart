// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_language.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_uses.dart';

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
