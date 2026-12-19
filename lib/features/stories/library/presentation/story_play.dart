// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../stage_sets/stage_sets.dart';
import '../data/stage_set_screen_resolver.dart';
import '../domain/screen_resolution.dart';
import '../domain/story.dart';
import '../domain/story_language.dart';
import 'story_providers.dart';

/// Plays the stored story [id] (plan story-store): its screen references resolved to the stage
/// sets as they are now ([resolveScreens]; a gone one plays paper), checked with
/// `validateScript`, then in the theater with the voices of the **story's** language
/// ([storyVoiceLanguage], Decision 7); the captions' chrome follows the app's language. A story
/// that can't be read here, breaks a rule or fails to load for any other reason shows a snack
/// bar instead. [voice]: see [TheaterScreen.voice].
Future<void> playStoredStory(BuildContext context, WidgetRef ref, StoryId id,
    {VoiceSource? voice}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final library = ref.read(storyLibraryProvider);
  final catalog = ref.read(figureCatalogProvider);
  final stageSets = ref.read(stageSetLibraryProvider);
  final flats = ref.read(stageSetFlatsProvider);
  void cannotPlay() =>
      messenger.showSnackBar(SnackBar(content: Text(l10n.storyCannotPlay)));
  final Story story;
  final PlayableScript playable;
  try {
    final found = await library.story(id);
    if (found == null) return;
    story = found;
    playable = switch (story.content) {
      ScriptedStory(:final script) => await resolveScreens(
          script, StageSetScreenResolver(stageSets, flats, catalog)),
    };
  } catch (_) {
    // Unreadable (newer, damaged) or the database failed: nothing to play.
    cannotPlay();
    return;
  }
  switch (validateScript(playable.script)) {
    case ValidScript valid:
      await navigator.push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: valid,
          language: storyVoiceLanguage(story.language),
          images: StageTheaterImages(catalog, stageSets,
              palettes: playable.palettes),
          voice: voice,
        ),
      ));
    case InvalidScript():
      // Stored under older limits (ADR-0006): kept, not played.
      cannotPlay();
  }
}
