// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/stories/stories.dart'
    show RoleId, Scene, TimelineStep, Travel;

/// The visual stage the timeline runner plays on (port; the Flame stage implements it).
///
/// Every Future completes when the visual has ended, measured on the stage clock. All waiting goes
/// through the stage, so the runner needs no timers of its own.
abstract interface class StagePort {
  /// Performs [scene]'s transition into the scene with the given [index]: shows its backdrop (or
  /// its travel's tile) and the roles in its `onStage` placements.
  Future<void> beginScene(int index, Scene scene);

  /// Scrolls the [travel] (the scroll only; the runner plays its `during` steps).
  Future<void> scroll(Travel travel);

  /// Animates [step]: an [EnterStep], [ExitStep], [MoveStep] or [GestureStep] (figure effects
  /// and transformations included), never another step.
  Future<void> animate(TimelineStep step);

  /// Starts or ends a stage effect: a [StageEffectStep] (completes after its
  /// [StageEffectStep.stepDuration]; a lasting effect plays on) or a [StageEffectEnd] (completes
  /// at once; the effect fades out). A stage effect ends with its scene.
  Future<void> effect(TimelineStep step);

  /// Waits [duration] on the stage clock (a [WaitStep], or a line's length when there is no voice).
  Future<void> wait(Duration duration);

  /// Shows [caption], replacing any caption on screen.
  void showCaption(Caption caption);

  /// Removes the caption on screen, if any.
  void clearCaption();
}

/// A spoken line on screen.
final class Caption {
  const Caption({required this.speakerName, required this.text, this.role});

  /// Cast name of the speaking role; null for the narrator.
  final String? speakerName;

  /// The speaking role (its figure gets the speaker cue); null for the narrator.
  final RoleId? role;

  final String text;

  @override
  bool operator ==(Object other) =>
      other is Caption &&
      other.speakerName == speakerName &&
      other.text == text &&
      other.role == role;

  @override
  int get hashCode => Object.hash(speakerName, text, role);

  @override
  String toString() => 'Caption(${speakerName ?? 'narrator'}: $text)';
}
