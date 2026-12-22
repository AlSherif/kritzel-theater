// SPDX-License-Identifier: AGPL-3.0-or-later

import 'script_limits.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// Estimated playing time of [script].
///
/// The story's opening and closing (by their pace), plus the sum over scenes of: transition
/// duration (not the first scene's: the opening covers it) + travel phase (the longer of the scroll and its
/// `during` steps) + timeline steps. A line takes its word count at [ScriptLimits.wordsPerMinute]
/// times the speaker's voice speed (narrator and unknown roles: 1.0); a [TogetherStep] takes its
/// longest child; a stage effect takes its step's length ([StageEffectStep.stepDuration]), its
/// end none; a look step takes its pace, the other lighting steps none (a focus lasts a line);
/// every other step takes its duration. Recordings don't change the estimate.
Duration estimateLength(StoryScript script) {
  final speeds = {
    for (final member in script.cast) member.id: member.voice.speed
  };
  var total = script.scenes.isEmpty
      ? Duration.zero
      : script.opening.duration + script.closing.duration;
  for (final (i, scene) in script.scenes.indexed) {
    if (i > 0) total += scene.transition.duration;
    final travel = scene.travel;
    if (travel != null) {
      final during = _sum(travel.during, speeds);
      total += during > travel.duration ? during : travel.duration;
    }
    total += _sum(scene.timeline, speeds);
  }
  return total;
}

/// The part of [estimateLength] the length limit ([ScriptLimits.maxLength]) applies to: without
/// the story's opening and closing, so the frame format v5 added never pushes a story that
/// played before over the limit.
Duration lengthForLimits(StoryScript script) => script.scenes.isEmpty
    ? estimateLength(script)
    : estimateLength(script) -
        script.opening.duration -
        script.closing.duration;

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
      LookStep(:final pace) => pace.duration,
      GlowStep() ||
      FocusStep() ||
      LightStep() ||
      ParticlesStep() ||
      WashStep() ||
      LightingEnd() =>
        Duration.zero,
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
