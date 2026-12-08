// SPDX-License-Identifier: AGPL-3.0-or-later

import 'script_limits.dart';
import 'story_script.dart';

/// One step of a scene's timeline (or of a travel's `during` steps). Steps play one after the
/// other; a [TogetherStep] plays its children at the same time.
sealed class TimelineStep {
  const TimelineStep();
}

/// Who speaks a line.
sealed class Speaker {
  const Speaker();
}

/// The narrator; not a cast member.
final class Narrator extends Speaker {
  const Narrator();
}

/// A role of the cast.
final class RoleSpeaker extends Speaker {
  const RoleSpeaker(this.role);

  final RoleId role;
}

/// A spoken line with a caption. A role may speak from offstage.
final class SayStep extends TimelineStep {
  const SayStep(this.speaker, this.text, {this.recording});

  final Speaker speaker;
  final String text;

  /// A recorded line that replaces the synthesized voice (later feature, null in v1).
  final MediaRef? recording;
}

/// A role comes on stage [from] a side and walks to [to].
final class EnterStep extends TimelineStep {
  const EnterStep(
    this.role,
    this.to, {
    this.from = StageSide.left,
    this.duration = TimingDefaults.enter,
  });

  final RoleId role;
  final StagePoint to;
  final StageSide from;
  final Duration duration;
}

/// A role leaves the stage [toward] a side.
final class ExitStep extends TimelineStep {
  const ExitStep(this.role,
      {this.toward = StageSide.right, this.duration = TimingDefaults.exit});

  final RoleId role;
  final StageSide toward;
  final Duration duration;
}

/// A role on stage moves to [to].
final class MoveStep extends TimelineStep {
  const MoveStep(this.role, this.to, {this.duration = TimingDefaults.move});

  final RoleId role;
  final StagePoint to;
  final Duration duration;
}

/// A pause.
final class WaitStep extends TimelineStep {
  const WaitStep(this.duration);

  final Duration duration;
}

/// A whole-figure gesture of a role on stage.
sealed class GestureStep extends TimelineStep {
  const GestureStep();

  RoleId get role;
  Duration get duration;
}

/// The figure jumps up and down [times] times.
final class BounceStep extends GestureStep {
  const BounceStep(this.role,
      {this.times = 2, this.duration = TimingDefaults.bounce});

  @override
  final RoleId role;
  final int times;
  @override
  final Duration duration;
}

/// The figure wiggles.
final class WiggleStep extends GestureStep {
  const WiggleStep(this.role, {this.duration = TimingDefaults.wiggle});

  @override
  final RoleId role;
  @override
  final Duration duration;
}

/// The figure spins [turns] full turns.
final class SpinStep extends GestureStep {
  const SpinStep(this.role,
      {this.turns = 1, this.duration = TimingDefaults.spin});

  @override
  final RoleId role;
  final int turns;
  @override
  final Duration duration;
}

/// The figure turns to face the other way.
final class FlipStep extends GestureStep {
  const FlipStep(this.role, {this.duration = TimingDefaults.flip});

  @override
  final RoleId role;
  @override
  final Duration duration;
}

/// The figure changes its size to [factor] × its base size (1.0); the size stays until the next
/// [ScaleStep] of the role in the scene.
final class ScaleStep extends GestureStep {
  const ScaleStep(this.role, this.factor,
      {this.duration = TimingDefaults.scale});

  @override
  final RoleId role;
  final double factor;
  @override
  final Duration duration;
}

/// Children start together; the group ends when all of them have ended. One level only, at most
/// one line, one child per role.
final class TogetherStep extends TimelineStep {
  TogetherStep(List<TimelineStep> steps) : steps = List.unmodifiable(steps);

  final List<TimelineStep> steps;
}
