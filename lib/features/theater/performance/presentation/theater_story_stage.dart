// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart'
    show AudioPlayback, VoiceSource;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show themedRoute;
import 'package:material_ui/material_ui.dart';

import 'show_choice.dart';
import 'stage_set_play.dart' as shows;
import 'story_play.dart';
import 'try_on_stage_screen.dart';

/// The theater's side of `stories`' [StoryStage] port (ADR-0023): Play (a stored story or a
/// draft), Play
/// through (a stage set) and Try on stage, opened from the story and stage set screens. The app
/// shell wires it (`lib/app/stage_wiring.dart`); it reads the providers of the scope [context]
/// belongs to.
final class TheaterStoryStage implements StoryStage {
  const TheaterStoryStage({this.voice, this.playback});

  /// Speaks the shows; null = the voice of a show on this device (`audio`'s
  /// `deviceVoiceProvider`; tests pass a fake).
  final VoiceSource? voice;

  /// Plays a story's recorded lines; null = the player of this device (tests pass a fake).
  final AudioPlayback? playback;

  static ProviderContainer _providers(BuildContext context) =>
      ProviderScope.containerOf(context, listen: false);

  @override
  Future<void> playStory(BuildContext context, StoryId story) =>
      playStoredStory(context, _providers(context), story,
          voice: voice, playback: playback);

  @override
  Future<void> playDraft(BuildContext context, Story story) =>
      playDraftStory(context, _providers(context), story,
          voice: voice, playback: playback);

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
          {required bool Function(FigureRef figure) available,
          List<ShowFigure> extras = const [],
          bool stored = true}) =>
      shows.playStageSet(context, _providers(context), set,
          available: available, extras: extras, stored: stored, voice: voice);

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) =>
      Navigator.of(context).push(themedRoute<void>((_) => TryOnStageScreen(
          choice: stageSet == null ? null : StageSetShow(stageSet),
          voice: voice)));
}
