// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../stage/stage.dart';
import 'stage_theater_images.dart';

/// Plays the stored story [id] (plan story-store): made playable by `stories`
/// ([PlayableStories.byId]: its screen references resolved to the stage sets as they are now; a
/// gone one plays paper), checked with `validateScript`, then in the theater with the voices of
/// the **story's** language ([PlayableStory.voiceLanguage], Decision 7); the captions' chrome
/// follows the app's language. A story that can't be read here, breaks a rule or fails to load
/// for any other reason shows a snack bar instead. [voice]: see [TheaterScreen.voice].
Future<void> playStoredStory(
    BuildContext context, ProviderContainer providers, StoryId id,
    {VoiceSource? voice}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  void cannotPlay() =>
      messenger.showSnackBar(SnackBar(content: Text(l10n.storyCannotPlay)));
  final PlayableStory playable;
  try {
    final found = await providers.read(playableStoriesProvider).byId(id);
    if (found == null) return;
    playable = found;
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
          language: playable.voiceLanguage,
          images: StageTheaterImages(providers.read(figureCatalogProvider),
              providers.read(stageSetCatalogProvider),
              palettes: playable.palettes),
          voice: voice,
        ),
      ));
    case InvalidScript():
      // Stored under older limits (ADR-0006): kept, not played.
      cannotPlay();
  }
}
