// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/script/script.dart';

import 'screen_resolution.dart';
import 'story.dart';
import 'story_language.dart';
import 'story_library.dart';

/// A stored story made ready to play (ADR-0023): the [story], its play-time [script] (the
/// screen references resolved to the stage sets as they are now, [resolveScreens]; not yet
/// validated: the theater validates), the main colours of the resolved screens' flat images
/// ([palettes], for the stage effects) and the [voiceLanguage] it is spoken in (its own
/// language, [storyVoiceLanguage]).
final class PlayableStory {
  const PlayableStory({
    required this.story,
    required this.script,
    required this.palettes,
    required this.voiceLanguage,
  });

  final Story story;
  final StoryScript script;
  final Map<DrawingRef, List<int>> palettes;
  final String voiceLanguage;
}

/// Makes stored stories playable: what the theater reads of a story (ADR-0023). Screen
/// resolution stays here, with the stage sets it reads (ADR-0022).
final class PlayableStories {
  const PlayableStories(this._library, this._screens);

  final StoryLibrary _library;
  final ScreenResolver _screens;

  /// The stored story [id], playable; null if it is gone. Throws when it can't be read (a
  /// newer or damaged one) or the store fails.
  Future<PlayableStory?> byId(StoryId id) async {
    final story = await _library.story(id);
    return story == null ? null : of(story);
  }

  /// [story], playable (a draft as well as a stored story).
  Future<PlayableStory> of(Story story) async {
    final playable = switch (story.content) {
      ScriptedStory(:final script) => await resolveScreens(script, _screens),
    };
    return PlayableStory(
      story: story,
      script: playable.script,
      palettes: playable.palettes,
      voiceLanguage: storyVoiceLanguage(story.language),
    );
  }
}
