// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show AudioPlayback, VoiceSource, recordingCatalogProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../stage/stage.dart';
import '../domain/recorded_clips.dart';
import 'stage_theater_images.dart';

/// Plays the stored story [id] (plan story-store): made playable by `stories`
/// ([PlayableStories.byId]: its screen references resolved to the stage sets as they are now; a
/// gone one plays paper), checked with `validateScript`, then in the theater with the voices of
/// the **story's** language ([PlayableStory.voiceLanguage], Decision 7); the captions' chrome
/// follows the app's language. A story that can't be read here, breaks a rule or fails to load
/// for any other reason shows a snack bar instead. A line with a recording plays it (from
/// `audio`'s recordings, [RecordedClips]; plan record-in-place). [voice] and [playback]: see
/// [TheaterScreen.voice] and [TheaterScreen.playback].
Future<void> playStoredStory(
    BuildContext context, ProviderContainer providers, StoryId id,
    {VoiceSource? voice, AudioPlayback? playback}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final PlayableStory playable;
  try {
    final found = await providers.read(playableStoriesProvider).byId(id);
    if (found == null) return;
    playable = found;
  } catch (_) {
    // Unreadable (newer, damaged) or the database failed: nothing to play.
    messenger.showSnackBar(SnackBar(content: Text(l10n.storyCannotPlay)));
    return;
  }
  if (!context.mounted) return;
  await _play(context, providers, playable, voice: voice, playback: playback);
}

/// Plays [story] as it is, without loading it (plan prompt-screen, Decision 9: a draft in the
/// review): made playable by `stories` ([PlayableStories.of]), then the same path as
/// [playStoredStory].
Future<void> playDraftStory(
    BuildContext context, ProviderContainer providers, Story story,
    {VoiceSource? voice, AudioPlayback? playback}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final PlayableStory playable;
  try {
    playable = await providers.read(playableStoriesProvider).of(story);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.storyCannotPlay)));
    return;
  }
  if (!context.mounted) return;
  await _play(context, providers, playable, voice: voice, playback: playback);
}

/// Checks [playable]'s script with `validateScript` and plays it in the theater with the
/// voices of the story's language and its audience's limits (plan audience-setting); a script
/// that breaks a rule shows a snack bar instead.
Future<void> _play(
    BuildContext context, ProviderContainer providers, PlayableStory playable,
    {VoiceSource? voice, AudioPlayback? playback}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  switch (validateScript(playable.script)) {
    case ValidScript valid:
      // The story's stage set's setting (one stage set: its rooms play indoors; plan
      // light-sources-and-shapes).
      final sets = playable.story.brief?.stageSets ?? const [];
      final set = sets.length == 1
          ? await providers.read(stageSetCatalogProvider).stageSet(sets.single)
          : null;
      final setting = set?.setting;
      await navigator.push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: valid,
          language: playable.voiceLanguage,
          images: StageTheaterImages(providers.read(figureCatalogProvider),
              providers.read(stageSetCatalogProvider),
              palettes: playable.palettes,
              setting: [
                if (setting != null && setting.trim().isNotEmpty) setting
              ]),
          voice: voice,
          clips: RecordedClips(providers.read(recordingCatalogProvider)),
          playback: playback,
          audience: playable.story.audience,
        ),
      ));
    case InvalidScript():
      // Stored under older limits (ADR-0006): kept, not played.
      messenger.showSnackBar(SnackBar(content: Text(l10n.storyCannotPlay)));
  }
}
