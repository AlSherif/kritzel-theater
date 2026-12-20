// SPDX-License-Identifier: AGPL-3.0-or-later

import 'script_limits.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// Estimated playing time of [script].
///
/// Sum over scenes of: transition duration + travel phase (the longer of the scroll and its
/// `during` steps) + timeline steps. A line takes its word count at [ScriptLimits.wordsPerMinute]
/// times the speaker's voice speed (narrator and unknown roles: 1.0); a [TogetherStep] takes its
/// longest child; a stage effect takes its step's length ([StageEffectStep.stepDuration]), its
/// end none; every other step takes its duration. Recordings don't change the estimate.
Duration estimateLength(StoryScript script) {
  final speeds = {
    for (final member in script.cast) member.id: member.voice.speed
  };
  var total = Duration.zero;
  for (final scene in script.scenes) {
    total += scene.transition.duration;
    final travel = scene.travel;
    if (travel != null) {
      final during = _sum(travel.during, speeds);
      total += during > travel.duration ? during : travel.duration;
    }
    total += _sum(scene.timeline, speeds);
  }
  return total;
}

Duration _sum(List<TimelineStep> steps, Map<RoleId, double> speeds) =>
    steps.fold(Duration.zero, (sum, step) => sum + _stepLength(step, speeds));

Duration _stepLength(TimelineStep step, Map<RoleId, double> speeds) =>
    switch (step) {
      SayStep(:final speaker, :final text) => _lineLength(
          text,
          switch (speaker) {
            Narrator() => 1.0,
            RoleSpeaker(:final role) => speeds[role] ?? 1.0,
          }),
      TogetherStep(:final steps) => steps.fold(Duration.zero, (longest, child) {
          final length = _stepLength(child, speeds);
          return length > longest ? length : longest;
        }),
      EnterStep(:final duration) ||
      ExitStep(:final duration) ||
      MoveStep(:final duration) ||
      WaitStep(:final duration) =>
        duration,
      GestureStep(:final duration) => duration,
      StageEffectStep() => step.stepDuration,
      StageEffectEnd() => Duration.zero,
      // Skipped when the story plays (ADR-0026).
      OpaqueStep() => Duration.zero,
    };

Duration _lineLength(String text, double speed) {
  final trimmed = text.trim();
  final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
  // A speed that can't be valid (validation reports it) must not break the estimate.
  final rate = speed > 0 && speed.isFinite ? speed : 1.0;
  final microseconds = words *
      Duration.microsecondsPerMinute /
      (ScriptLimits.wordsPerMinute * rate);
  return Duration(microseconds: microseconds.round());
}
