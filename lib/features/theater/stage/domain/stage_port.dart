// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories_model.dart'
    show Change, RoleId, Scene, TimelineStep, Travel;

/// The visual stage the timeline runner plays on (port; the Flame stage implements it).
///
/// Every Future completes when the visual has ended, measured on the stage clock. All waiting goes
/// through the stage, so the runner needs no timers of its own.
abstract interface class StagePort {
  /// Performs [scene]'s transition into the scene with the given [index]: shows its backdrop (or
  /// its travel's tile) and the roles in its `onStage` placements. The first scene is shown at
  /// once, under the cover the [open]ing lifts.
  Future<void> beginScene(int index, Scene scene);

  /// Plays the show's [opening] over the first scene (format v5): the stage is covered before
  /// it (when it loads, and after a closing) and uncovers.
  Future<void> open(Change opening);

  /// Plays the show's [closing] after its last scene (format v5): the stage covers and stays
  /// covered until the next opening.
  Future<void> close(Change closing);

  /// Scrolls the [travel] (the scroll only; the runner plays its `during` steps).
  Future<void> scroll(Travel travel);

  /// Animates [step]: an [EnterStep], [ExitStep], [MoveStep] or [GestureStep] (figure effects
  /// and transformations included), never another step.
  Future<void> animate(TimelineStep step);

  /// Starts or ends a stage effect: a [StageEffectStep] (completes after its
  /// [StageEffectStep.stepDuration]; a lasting effect plays on) or a [StageEffectEnd] (completes
  /// at once; the effect fades out), or plays a lighting step of format v5 (a look, glow, focus,
  /// light, particles, wash or their end). A stage effect ends with its scene.
  Future<void> effect(TimelineStep step);

  /// Waits [duration] on the stage clock (a [WaitStep], or a line's length when there is no voice).
  Future<void> wait(Duration duration);

  /// Shows [caption], replacing any caption on screen.
  void showCaption(Caption caption);

  /// Removes the caption on screen, if any.
  void clearCaption();

  /// Holds the stage (plan player-pause): its clock stops, so no visual moves and no wait
  /// passes until [resume]; a pending Future completes only after it. A second call does
  /// nothing.
  void pause();

  /// Goes on after [pause]; nothing when not paused.
  void resume();
}

/// A spoken line on screen.
final class Caption {
  const Caption(
      {required this.speakerName, required this.text, this.role, this.length});

  /// Cast name of the speaking role; null for the narrator.
  final String? speakerName;

  /// The speaking role (its figure gets the speaker cue); null for the narrator.
  final RoleId? role;

  final String text;

  /// How long the line is expected to be on screen (a recording's played length, else the
  /// line's estimated speaking time): a long line's pages share it (plan
  /// design-settings-theater, Decision 8). Null: unknown, a long line shows its first page.
  final Duration? length;

  @override
  bool operator ==(Object other) =>
      other is Caption &&
      other.speakerName == speakerName &&
      other.text == text &&
      other.role == role &&
      other.length == length;

  @override
  int get hashCode => Object.hash(speakerName, text, role, length);

  @override
  String toString() => 'Caption(${speakerName ?? 'narrator'}: $text)';
}
