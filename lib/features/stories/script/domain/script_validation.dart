// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'script_length.dart';
import 'script_limits.dart';
import 'story_script.dart';
import 'timeline_step.dart';

/// Result of [validateScript]: a [ValidScript] the theater may play, or an [InvalidScript].
sealed class ScriptValidation {
  const ScriptValidation();
}

/// A script without blocking issues. Only [validateScript] creates one, so code that takes a
/// [ValidScript] can only get a validated script.
final class ValidScript extends ScriptValidation {
  ValidScript._(this.script, this.warnings, this.estimatedLength);

  final StoryScript script;

  /// Non-blocking issues, in validation order.
  final List<ScriptIssue> warnings;

  /// The script's [estimateLength].
  final Duration estimatedLength;
}

/// A script with at least one blocking issue.
final class InvalidScript extends ScriptValidation {
  const InvalidScript(this.issues);

  /// All issues, warnings included, in validation order.
  final List<ScriptIssue> issues;
}

/// The part of a scene an issue is in.
enum ScenePart {
  transition,
  backdrop,
  onStage,
  travelTile,

  /// The travel's screens and duration (index null) and its `during` steps (index = step).
  travel,
  timeline,
}

/// One problem found by [validateScript], with its location.
class ScriptIssue {
  const ScriptIssue(this.kind,
      {this.scene, this.part, this.index, this.child, this.role});

  final ScriptIssueKind kind;

  /// Index in `StoryScript.scenes`; null for script-level and cast issues.
  final int? scene;

  final ScenePart? part;

  /// Item index ([ScenePart.backdrop], [ScenePart.travelTile]), placement index
  /// ([ScenePart.onStage]) or step index ([ScenePart.travel] `during`, [ScenePart.timeline]).
  /// For cast issues (scene and part null): the index in `StoryScript.cast`.
  final int? index;

  /// Index inside a [TogetherStep].
  final int? child;

  /// The role the issue is about, for cast and role-reference issues.
  final RoleId? role;
}

/// Kinds of [ScriptIssue]. Only [blocking] kinds make a script invalid; the others are warnings.
enum ScriptIssueKind {
  /// Fewer than [ScriptLimits.minScenes] scenes.
  noScenes,

  /// More than [ScriptLimits.maxScenes] scenes.
  tooManyScenes,

  /// More than [ScriptLimits.maxCharacters] cast members.
  tooManyCharacters,

  /// [estimateLength] above [ScriptLimits.maxLength].
  tooLong,

  /// [estimateLength] below [ScriptLimits.minLength] (warning).
  tooShort(blocking: false),

  /// A cast member's id is blank.
  emptyRoleId,

  /// A cast member's id is used by an earlier cast member.
  duplicateRoleId,

  /// A cast member's name is blank.
  emptyRoleName,

  /// A cast member's name, a line or a stage wish is longer than its stored limit
  /// ([ScriptLimits.maxNameLength], [ScriptLimits.maxLineLength],
  /// [ScriptLimits.maxStageWishLength]).
  textTooLong,

  /// Voice pitch or speed outside [ScriptLimits.minVoice]..[ScriptLimits.maxVoice].
  voiceOutOfRange,

  /// A scene's id is blank.
  emptySceneId,

  /// A scene's id is used by an earlier scene.
  duplicateSceneId,

  /// A scene has neither a travel nor timeline steps.
  emptyScene,

  /// The first scene is entered with a [Pan].
  panWithoutPreviousScene,

  /// A canvas has more than [ScriptLimits.maxBackdropItems] items.
  tooManyBackdropItems,

  /// A role reference that isn't in the cast (instead of stage-state issues for it).
  unknownRole,

  /// A role is placed twice in a scene's `onStage`.
  duplicatePlacement,

  /// A travel's traveller isn't placed in the scene's `onStage`, or is named twice.
  travellerNotOnStage,

  /// A stage effect aimed at a role that isn't a sparkle (only a sparkle plays around a figure).
  effectTargetNotAllowed,

  /// A stage point with x or y outside 0..1.
  positionOutOfRange,

  /// An [EnterStep] for a role that is already on stage.
  roleAlreadyOnStage,

  /// An [ExitStep], [MoveStep] or [GestureStep] for a role that isn't on stage.
  roleNotOnStage,

  /// A role speaks while off stage (warning: a voice from offstage is allowed).
  speakerNotOnStage(blocking: false),

  /// A line whose text is blank.
  emptyLine,

  /// A step or non-cut transition duration ≤ 0 or above [ScriptLimits.maxStepDuration], a
  /// travel duration ≤ 0 or above [ScriptLimits.maxTravelDuration], or a lasting stage effect's
  /// duration ≤ 0 or above [ScriptLimits.maxEffectDuration].
  durationOutOfRange,

  /// A scale factor, placement or entering scale, bounce count, spin turns, item scale, travel
  /// screens, an effect's intensity, strength, colour or direction out of range, or the end of a
  /// sparkle.
  parameterOutOfRange,

  /// A [TogetherStep] with fewer than two children.
  togetherTooSmall,

  /// A [TogetherStep] inside a [TogetherStep].
  nestedTogether,

  /// A [TogetherStep] with more than one [SayStep].
  togetherMultipleLines,

  /// A role used by two children of one [TogetherStep] (as actor or speaker).
  togetherRoleConflict;

  const ScriptIssueKind({this.blocking = true});

  final bool blocking;
}

/// Checks [script] against [ScriptLimits] and the stage-state rules.
///
/// Reports every issue with its location: script-level issues first (in [ScriptIssueKind]
/// order), then per scene in index order: scene-level issues, then parts in [ScenePart] order,
/// items and steps in index order, children in order.
///
/// Stage state: per scene it starts as the set of `onStage` roles; [EnterStep] adds, [ExitStep]
/// removes; travel `during` steps run first, then the timeline continues from their result.
/// Children of a [TogetherStep] are checked against the state before the group; their enters and
/// exits apply after it.
ScriptValidation validateScript(StoryScript script) {
  final length = estimateLength(script);
  final issues =
      List<ScriptIssue>.unmodifiable(_Validator(script, length).run());
  if (issues.any((issue) => issue.kind.blocking)) return InvalidScript(issues);
  return ValidScript._(script, issues, length);
}

typedef _Report = void Function(ScriptIssueKind kind, {RoleId? role});

class _Validator {
  _Validator(this.script, this.length)
      : roles = {for (final member in script.cast) member.id};

  final StoryScript script;
  final Duration length;
  final Set<RoleId> roles;
  final List<ScriptIssue> issues = [];

  List<ScriptIssue> run() {
    _checkScript();
    final sceneIds = <String>{};
    for (var s = 0; s < script.scenes.length; s++) {
      _checkScene(s, script.scenes[s], sceneIds);
    }
    return issues;
  }

  void _checkScript() {
    final scenes = script.scenes.length;
    final cast = script.cast;
    void add(ScriptIssueKind kind) => issues.add(ScriptIssue(kind));
    if (scenes < ScriptLimits.minScenes) add(ScriptIssueKind.noScenes);
    if (scenes > ScriptLimits.maxScenes) add(ScriptIssueKind.tooManyScenes);
    if (cast.length > ScriptLimits.maxCharacters) {
      add(ScriptIssueKind.tooManyCharacters);
    }
    if (length > ScriptLimits.maxLength) add(ScriptIssueKind.tooLong);
    if (length < ScriptLimits.minLength) add(ScriptIssueKind.tooShort);

    final seen = <String>{};
    final duplicates = <int>{};
    for (var i = 0; i < cast.length; i++) {
      final id = cast[i].id.value.trim();
      if (id.isNotEmpty && !seen.add(id)) duplicates.add(i);
    }
    // Script-level issues come in kind order, so each kind runs over the whole cast.
    void forCast(ScriptIssueKind kind,
        bool Function(int index, CastMember member) applies) {
      for (var i = 0; i < cast.length; i++) {
        if (applies(i, cast[i])) {
          issues.add(ScriptIssue(kind, index: i, role: cast[i].id));
        }
      }
    }

    forCast(ScriptIssueKind.emptyRoleId,
        (_, member) => member.id.value.trim().isEmpty);
    forCast(ScriptIssueKind.duplicateRoleId, (i, _) => duplicates.contains(i));
    forCast(ScriptIssueKind.emptyRoleName,
        (_, member) => member.name.trim().isEmpty);
    forCast(ScriptIssueKind.textTooLong,
        (_, member) => _tooLong(member.name, ScriptLimits.maxNameLength));
    forCast(
      ScriptIssueKind.voiceOutOfRange,
      (_, member) =>
          !_within(member.voice.pitch, ScriptLimits.minVoice,
              ScriptLimits.maxVoice) ||
          !_within(
              member.voice.speed, ScriptLimits.minVoice, ScriptLimits.maxVoice),
    );
  }

  void _checkScene(int s, Scene scene, Set<String> sceneIds) {
    void add(ScriptIssueKind kind,
            {ScenePart? part, int? index, RoleId? role}) =>
        issues.add(
            ScriptIssue(kind, scene: s, part: part, index: index, role: role));

    final id = scene.id.trim();
    if (id.isEmpty) {
      add(ScriptIssueKind.emptySceneId);
    } else if (!sceneIds.add(id)) {
      add(ScriptIssueKind.duplicateSceneId);
    }
    if (scene.travel == null && scene.timeline.isEmpty) {
      add(ScriptIssueKind.emptyScene);
    }
    if (_tooLong(scene.stageWish, ScriptLimits.maxStageWishLength)) {
      add(ScriptIssueKind.textTooLong);
    }

    final transition = scene.transition;
    if (transition is Pan && s == 0) {
      add(ScriptIssueKind.panWithoutPreviousScene, part: ScenePart.transition);
    }
    if (transition is! Cut &&
        !_validDuration(transition.duration, ScriptLimits.maxStepDuration)) {
      add(ScriptIssueKind.durationOutOfRange, part: ScenePart.transition);
    }

    _checkBackdrop(scene.backdrop,
        (kind, {index}) => add(kind, part: ScenePart.backdrop, index: index));

    final stage = <RoleId>{};
    for (var i = 0; i < scene.onStage.length; i++) {
      final placement = scene.onStage[i];
      void report(ScriptIssueKind kind, {RoleId? role}) =>
          add(kind, part: ScenePart.onStage, index: i, role: role);
      if (!roles.contains(placement.role)) {
        report(ScriptIssueKind.unknownRole, role: placement.role);
      } else if (!stage.add(placement.role)) {
        report(ScriptIssueKind.duplicatePlacement, role: placement.role);
      }
      if (!_onStageArea(placement.at)) {
        report(ScriptIssueKind.positionOutOfRange);
      }
      if (!_within(
          placement.scale, ScriptLimits.minScale, ScriptLimits.maxScale)) {
        report(ScriptIssueKind.parameterOutOfRange);
      }
    }

    final travel = scene.travel;
    if (travel != null) {
      _checkBackdrop(
        travel.tile,
        (kind, {index}) => add(kind, part: ScenePart.travelTile, index: index),
      );
      if (!_within(travel.screens, 1, ScriptLimits.maxTravelScreens)) {
        add(ScriptIssueKind.parameterOutOfRange, part: ScenePart.travel);
      }
      if (!_validDuration(travel.duration, ScriptLimits.maxTravelDuration)) {
        add(ScriptIssueKind.durationOutOfRange, part: ScenePart.travel);
      }
      // During the travel only the travellers are on stage; the others arrive with the backdrop.
      final travelling = <RoleId>{};
      for (final role in travel.travellers) {
        if (!roles.contains(role)) {
          add(ScriptIssueKind.unknownRole, part: ScenePart.travel, role: role);
        } else if (!stage.contains(role) || !travelling.add(role)) {
          add(ScriptIssueKind.travellerNotOnStage,
              part: ScenePart.travel, role: role);
        }
      }
      final arriving = stage.difference(travelling);
      stage.retainAll(travelling);
      _checkSteps(s, ScenePart.travel, travel.during, stage);
      // A role that arrives with the backdrop can't also have entered during the travel.
      for (final role in arriving) {
        if (!stage.add(role)) {
          add(ScriptIssueKind.roleAlreadyOnStage,
              part: ScenePart.travel, role: role);
        }
      }
    }
    _checkSteps(s, ScenePart.timeline, scene.timeline, stage);
  }

  void _checkBackdrop(Backdrop backdrop,
      void Function(ScriptIssueKind kind, {int? index}) add) {
    switch (backdrop) {
      case ImageBackdrop() || ScreenBackdrop():
        return;
      case CanvasBackdrop(:final items):
        if (items.length > ScriptLimits.maxBackdropItems) {
          add(ScriptIssueKind.tooManyBackdropItems);
        }
        for (var i = 0; i < items.length; i++) {
          if (!_onStageArea(items[i].at)) {
            add(ScriptIssueKind.positionOutOfRange, index: i);
          }
          if (!_within(items[i].scale, ScriptLimits.minItemScale,
              ScriptLimits.maxItemScale)) {
            add(ScriptIssueKind.parameterOutOfRange, index: i);
          }
        }
    }
  }

  void _checkSteps(
      int s, ScenePart part, List<TimelineStep> steps, Set<RoleId> stage) {
    for (var i = 0; i < steps.length; i++) {
      void add(ScriptIssueKind kind, {int? child, RoleId? role}) => issues.add(
            ScriptIssue(kind,
                scene: s, part: part, index: i, child: child, role: role),
          );
      final step = steps[i];
      if (step is TogetherStep) {
        _checkTogether(step, stage, add);
      } else {
        _checkStep(step, stage, (kind, {role}) => add(kind, role: role));
        _apply(step, stage);
      }
    }
  }

  void _checkTogether(
    TogetherStep group,
    Set<RoleId> stage,
    void Function(ScriptIssueKind kind, {int? child, RoleId? role}) add,
  ) {
    final children = group.steps;
    if (children.length < 2) add(ScriptIssueKind.togetherTooSmall);
    if (children.whereType<SayStep>().length > 1) {
      add(ScriptIssueKind.togetherMultipleLines);
    }
    final used = <RoleId>{};
    for (var c = 0; c < children.length; c++) {
      void report(ScriptIssueKind kind, {RoleId? role}) =>
          add(kind, child: c, role: role);
      final child = children[c];
      if (child is TogetherStep) {
        report(ScriptIssueKind.nestedTogether);
        continue;
      }
      _checkStep(child, stage, report);
      final role = _roleOf(child);
      if (role != null && roles.contains(role) && !used.add(role)) {
        report(ScriptIssueKind.togetherRoleConflict, role: role);
      }
    }
    for (final child in children) {
      _apply(child, stage);
    }
  }

  /// Checks one step that isn't a [TogetherStep] against the current [stage].
  void _checkStep(TimelineStep step, Set<RoleId> stage, _Report report) {
    switch (step) {
      case SayStep(:final speaker, :final text):
        if (speaker case RoleSpeaker(:final role)) {
          if (!roles.contains(role)) {
            report(ScriptIssueKind.unknownRole, role: role);
          } else if (!stage.contains(role)) {
            report(ScriptIssueKind.speakerNotOnStage, role: role);
          }
        }
        if (text.trim().isEmpty) report(ScriptIssueKind.emptyLine);
        if (_tooLong(text, ScriptLimits.maxLineLength)) {
          report(ScriptIssueKind.textTooLong);
        }
      case EnterStep(:final role, :final to, :final scale, :final duration):
        if (!roles.contains(role)) {
          report(ScriptIssueKind.unknownRole, role: role);
        } else if (stage.contains(role)) {
          report(ScriptIssueKind.roleAlreadyOnStage, role: role);
        }
        _checkPosition(to, report);
        _checkDuration(duration, report);
        if (!_within(scale, ScriptLimits.minScale, ScriptLimits.maxScale)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case ExitStep(:final role, :final duration):
        _checkOnStage(role, stage, report);
        _checkDuration(duration, report);
      case MoveStep(:final role, :final to, :final duration):
        _checkOnStage(role, stage, report);
        _checkPosition(to, report);
        _checkDuration(duration, report);
      case WaitStep(:final duration):
        _checkDuration(duration, report);
      case GestureStep():
        _checkOnStage(step.role, stage, report);
        _checkDuration(step.duration, report);
        final inRange = switch (step) {
          BounceStep(:final times) =>
            _within(times, 1, ScriptLimits.maxBounces),
          SpinStep(:final turns) => _within(turns, 1, ScriptLimits.maxTurns),
          ScaleStep(:final factor) =>
            _within(factor, ScriptLimits.minScale, ScriptLimits.maxScale),
          FigureEffectStep(:final strength) => _within(strength, 0, 1),
          WiggleStep() || FlipStep() || TransformStep() => true,
        };
        if (!inRange) report(ScriptIssueKind.parameterOutOfRange);
      case StageEffectStep(
          :final kind,
          :final target,
          :final intensity,
          :final colour,
          :final at,
          :final direction,
          :final duration,
        ):
        if (target != null) {
          if (kind != StageEffectKind.sparkle) {
            report(ScriptIssueKind.effectTargetNotAllowed, role: target);
          } else {
            _checkOnStage(target, stage, report);
          }
        }
        final colourInRange = colour == null || _within(colour, 0, 0xFFFFFFFF);
        if (!_within(intensity, 0, 1) ||
            !colourInRange ||
            (direction != null && !direction.isFinite)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
        if (at != null) _checkPosition(at, report);
        if (duration != null &&
            !_validDuration(
                duration,
                kind.lasting
                    ? ScriptLimits.maxEffectDuration
                    : ScriptLimits.maxStepDuration)) {
          report(ScriptIssueKind.durationOutOfRange);
        }
      case StageEffectEnd(:final kind):
        if (kind == StageEffectKind.sparkle) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case TogetherStep():
        // Groups are checked by _checkTogether; nested groups only report nestedTogether.
        break;
      case OpaqueStep():
        // A step this app can't show is valid and skipped when the story plays (ADR-0026).
        break;
    }
  }

  void _checkOnStage(RoleId role, Set<RoleId> stage, _Report report) {
    if (!roles.contains(role)) {
      report(ScriptIssueKind.unknownRole, role: role);
    } else if (!stage.contains(role)) {
      report(ScriptIssueKind.roleNotOnStage, role: role);
    }
  }

  void _checkPosition(StagePoint point, _Report report) {
    if (!_onStageArea(point)) report(ScriptIssueKind.positionOutOfRange);
  }

  void _checkDuration(Duration duration, _Report report) {
    if (!_validDuration(duration, ScriptLimits.maxStepDuration)) {
      report(ScriptIssueKind.durationOutOfRange);
    }
  }

  /// Applies a step's effect on the stage state.
  void _apply(TimelineStep step, Set<RoleId> stage) {
    switch (step) {
      case EnterStep(:final role) when roles.contains(role):
        stage.add(role);
      case ExitStep(:final role):
        stage.remove(role);
      default:
        break;
    }
  }
}

/// The role a step acts with or speaks as, if any.
RoleId? _roleOf(TimelineStep step) => switch (step) {
      SayStep(speaker: RoleSpeaker(:final role)) => role,
      SayStep() ||
      WaitStep() ||
      TogetherStep() ||
      StageEffectStep() ||
      StageEffectEnd() ||
      OpaqueStep() =>
        null,
      EnterStep(:final role) ||
      ExitStep(:final role) ||
      MoveStep(:final role) =>
        role,
      GestureStep(:final role) => role,
    };

/// Inclusive range check; NaN is out of range.
bool _within(num value, num min, num max) => value >= min && value <= max;

/// Whether [text] has more than [max] Unicode code points.
bool _tooLong(String? text, int max) =>
    text != null && text.length > max && text.runes.length > max;

bool _onStageArea(StagePoint point) =>
    _within(point.x, 0, 1) && _within(point.y, 0, 1);

bool _validDuration(Duration duration, Duration max) =>
    duration > Duration.zero && duration <= max;
