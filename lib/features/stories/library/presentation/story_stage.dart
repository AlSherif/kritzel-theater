// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import '../../stage_sets/stage_sets.dart';
import '../domain/story.dart';

/// Where the story screens open a show (ADR-0023): the theater's Play, and everything a
/// [ShowStage] opens. `stories` doesn't use `theater`; the theater implements this port and the
/// app shell wires it ([storyStageOverrides]).
abstract interface class StoryStage implements ShowStage {
  /// Plays the stored story [story] in its own language; tells the family with a snack bar if
  /// it can't be played. Completes when the show is closed (or at once when it can't play).
  Future<void> playStory(BuildContext context, StoryId story);

  /// Plays [story] as it is, without loading it (plan prompt-screen, Decision 9: a draft in
  /// the review, also one that couldn't be stored): the same play path as [playStory], in the
  /// story's own language. Completes when the show is closed (or at once when it can't play).
  Future<void> playDraft(BuildContext context, Story story);
}

/// The stage before the app shell wired one: every call throws `StateError('StoryStage not
/// wired')`.
class UnwiredStoryStage extends UnwiredShowStage implements StoryStage {
  const UnwiredStoryStage();

  @override
  Future<void> playStory(BuildContext context, StoryId story) =>
      throw StateError('StoryStage not wired');

  @override
  Future<void> playDraft(BuildContext context, Story story) =>
      throw StateError('StoryStage not wired');
}

/// The stage the story screens open shows on; unwired until the app shell overrides it.
final storyStageProvider =
    Provider<StoryStage>((ref) => const UnwiredStoryStage());

/// The overrides that wire [stage] into the module: the story screens' [storyStageProvider]
/// and the stage sets' [showStageProvider] get the same instance. The composition root applies
/// them (`lib/app/stage_wiring.dart`); tests that play from a `stories` screen too.
List<Override> storyStageOverrides(StoryStage stage) => [
      storyStageProvider.overrideWithValue(stage),
      showStageProvider.overrideWith((ref) => ref.watch(storyStageProvider)),
    ];
