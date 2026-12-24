// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'effect_id.dart';
import 'lighting.dart';
import 'look_id.dart';
import 'scene_look.dart';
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
///
/// The story's opening and closing (format v5) are reported with no scene, as [transition] with
/// index 0 (the opening) or 1 (the closing); the story's own look with no scene as [look].
enum ScenePart {
  transition,

  /// The scene's look (format v5).
  look,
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

  /// [lengthForLimits] above [ScriptLimits.maxLength].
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

  /// An effect id (format v6) without the form of one ([EffectId.isWellFormed]), an end's
  /// category that is no id segment, or a setting's name or value without its form, or more than
  /// [EffectSettings.maxCount] settings.
  malformedEffectId,

  /// A peek ([EnterStep.peek]) for a role that is already on stage.
  peekOnStage,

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
  /// screens, an effect's strength, colour or direction out of range, a move's arc, or the end of a
  /// sparkle.
  parameterOutOfRange,

  /// A look id (a weather, season, time, mood, variant, colour or preset; format v5) or a
  /// variant's renderer that doesn't have the form of one ([LookId.isWellFormed]).
  malformedLookId,

  /// A [ChangeKind.crossFade] as the story's opening or closing (it needs a scene before it).
  crossFadeNotBetween,

  /// A scene with more than [ScriptLimits.maxLightingSteps] lighting steps, more than
  /// [ScriptLimits.maxToolkitUses] washes and custom particles, or more than
  /// [ScriptLimits.maxSceneVariants] variants.
  tooManyLightingSteps,

  /// A glow, focus, light or particles on a role that isn't on stage (warning: it plays
  /// nothing).
  lightTargetNotOnStage(blocking: false),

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
    if (lengthForLimits(script) > ScriptLimits.maxLength) {
      add(ScriptIssueKind.tooLong);
    }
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

    final look = script.look;
    if (!look.mood.wellFormed || !look.season.wellFormed) {
      issues.add(const ScriptIssue(ScriptIssueKind.malformedLookId,
          part: ScenePart.look));
    }
    for (final (i, show) in [script.opening, script.closing].indexed) {
      void report(ScriptIssueKind kind) =>
          issues.add(ScriptIssue(kind, part: ScenePart.transition, index: i));
      if (show.kind == ChangeKind.crossFade) {
        report(ScriptIssueKind.crossFadeNotBetween);
      }
      if (show.at case final at? when !_onStageArea(at)) {
        report(ScriptIssueKind.positionOutOfRange);
      }
    }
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
    if (transition case Change(:final at?) when !_onStageArea(at)) {
      add(ScriptIssueKind.positionOutOfRange, part: ScenePart.transition);
    }
    _checkLook(scene.look,
        (kind, {role}) => add(kind, part: ScenePart.look, role: role));
    final lighting =
        _lightingCounts([...?scene.travel?.during, ...scene.timeline]);
    if (lighting.steps > ScriptLimits.maxLightingSteps ||
        lighting.toolkit > ScriptLimits.maxToolkitUses) {
      add(ScriptIssueKind.tooManyLightingSteps);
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

  void _checkLook(SceneLook look, _Report report) {
    final ids = [
      look.weather,
      look.time,
      if (look.mood case final mood?) mood,
      if (look.season case final season?) season,
      ...look.variants.values,
    ];
    final renderers = look.variants.keys.every(
        (renderer) => LookId.isWellFormed(renderer) && !renderer.contains('.'));
    if (!renderers || ids.any((id) => !id.wellFormed)) {
      report(ScriptIssueKind.malformedLookId);
    }
    if (look.variants.length > ScriptLimits.maxSceneVariants) {
      report(ScriptIssueKind.tooManyLightingSteps);
    }
    if (look.lightOn case final role? when !roles.contains(role)) {
      report(ScriptIssueKind.unknownRole, role: role);
    }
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
      case EnterStep(
          :final role,
          :final to,
          :final scale,
          :final duration,
          :final peek
        ):
        if (!roles.contains(role)) {
          report(ScriptIssueKind.unknownRole, role: role);
        } else if (stage.contains(role)) {
          report(
              peek
                  ? ScriptIssueKind.peekOnStage
                  : ScriptIssueKind.roleAlreadyOnStage,
              role: role);
        }
        _checkPosition(to, report);
        _checkDuration(duration, report);
        if (!_within(scale, ScriptLimits.minScale, ScriptLimits.maxScale)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case ExitStep(:final role, :final duration):
        _checkOnStage(role, stage, report);
        _checkDuration(duration, report);
      case MoveStep(:final role, :final to, :final duration, :final arc):
        _checkOnStage(role, stage, report);
        _checkPosition(to, report);
        _checkDuration(duration, report);
        if (!_within(arc, 0, ScriptLimits.maxArc)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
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
          FigureEffectStep(:final strength, :final effect, :final settings) =>
            _within(strength, 0, 1) && _effectFormOk(effect, settings, report),
          WiggleStep() || FlipStep() || TransformStep() => true,
        };
        if (!inRange) report(ScriptIssueKind.parameterOutOfRange);
      case StageEffectStep(
          :final effect,
          :final target,
          :final strength,
          :final colour,
          :final at,
          :final direction,
          :final duration,
          :final source,
          :final settings,
        ):
        if (target != null) {
          // A shadow effect may name a cast role off stage (the monster's shadow before it
          // comes in; plan shadows, Decision 4); an unknown role stays an error.
          if (StageEffectStep.mayTargetOffStage(effect)) {
            if (!roles.contains(target)) {
              report(ScriptIssueKind.unknownRole, role: target);
            }
          } else {
            _checkOnStage(target, stage, report);
          }
        }
        _effectFormOk(effect, settings, report);
        if (source != null) _checkTarget(source, stage, report);
        final colourInRange = colour == null || _within(colour, 0, 0xFFFFFFFF);
        if (!_within(strength, 0, 1) ||
            !colourInRange ||
            (direction != null && !direction.isFinite)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
        if (at != null) _checkPosition(at, report);
        if (duration != null &&
            !_validDuration(
                duration,
                step.isBurst
                    ? ScriptLimits.maxStepDuration
                    : ScriptLimits.maxEffectDuration)) {
          report(ScriptIssueKind.durationOutOfRange);
        }
      case StageEffectEnd(:final effect, :final category):
        if ((effect != null && !effect.wellFormed) ||
            (category != null &&
                (category.contains(':') || !EffectId(category).wellFormed))) {
          report(ScriptIssueKind.malformedEffectId);
        } else if (effect != null && StageEffectStep.isBurstEffect(effect)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case LookStep():
        final ids = [
          if (step.weather case final id?) id,
          if (step.time case final id?) id,
          if (step.season case final id?) id,
          if (step.mood case final id?) id,
        ];
        if (ids.any((id) => !id.wellFormed)) {
          report(ScriptIssueKind.malformedLookId);
        }
        if (!step.changesSomething) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case GlowStep(:final target, :final colour):
        _checkTarget(target, stage, report);
        if (colour != null && !colour.wellFormed) {
          report(ScriptIssueKind.malformedLookId);
        }
      case FocusStep(:final target, :final strength):
        _checkTarget(target, stage, report);
        if (strength == LookStrength.off) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case LightStep(
          :final from,
          :final to,
          :final colour,
          :final strength,
          :final flicker,
          :final edge
        ):
        _checkTarget(from, stage, report);
        _checkTarget(to, stage, report);
        if (!colour.wellFormed ||
            (flicker != null && !flicker.wellFormed) ||
            (edge != null && !edge.wellFormed)) {
          report(ScriptIssueKind.malformedLookId);
        }
        if (strength == LookStrength.off) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
      case ParticlesStep(
          :final kind,
          :final from,
          :final to,
          :final directionDeg,
          :final strength,
          :final spec,
        ):
        if (from != null) _checkTarget(from, stage, report);
        if (to != null) _checkTarget(to, stage, report);
        final custom = kind == ParticlesKind.custom;
        if (strength == LookStrength.off ||
            (directionDeg != null && !directionDeg.isFinite) ||
            custom != (spec != null) ||
            (kind != ParticlesKind.custom && from == null) ||
            // Custom particles from the step's target need one (a preset brings its own source).
            (spec != null &&
                spec.preset == null &&
                spec.source == ParticleSource.target &&
                from == null) ||
            (kind == ParticlesKind.magic && to == null) ||
            (spec != null && !_particlesInRange(spec))) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
        if (spec?.preset case final preset? when !preset.wellFormed) {
          report(ScriptIssueKind.malformedLookId);
        }
      case WashStep(:final spec, :final strength):
        if (spec.target case final target?) _checkTarget(target, stage, report);
        if (!_within(strength, 0, WashSpec.maxStrength(spec.blend)) ||
            !_within(spec.colours.length, 2, 5) ||
            spec.colours.any((c) => !_within(c, 0, 0xFFFFFFFF)) ||
            !_within(spec.speed, 0, 12) ||
            !spec.angleDeg.isFinite ||
            (spec.region == WashRegion.target) != (spec.target != null)) {
          report(ScriptIssueKind.parameterOutOfRange);
        }
        if (spec.preset case final preset? when !preset.wellFormed) {
          report(ScriptIssueKind.malformedLookId);
        }
      case LightingEnd(:final target):
        if (target != null) _checkTarget(target, stage, report, endsOnly: true);
      case TogetherStep():
        // Groups are checked by _checkTogether; nested groups only report nestedTogether.
        break;
      case OpaqueStep():
        // A step this app can't show is valid and skipped when the story plays (ADR-0026).
        break;
    }
  }

  /// A lighting step's target: a role must be in the cast (on stage, else a warning), a point on
  /// the stage, a light source's index not negative; the ids well-formed. An end step only
  /// needs a role in the cast.
  void _checkTarget(LightTarget target, Set<RoleId> stage, _Report report,
      {bool endsOnly = false}) {
    switch (target) {
      case RoleTarget(:final role):
        if (!roles.contains(role)) {
          report(ScriptIssueKind.unknownRole, role: role);
        } else if (!endsOnly && !stage.contains(role)) {
          report(ScriptIssueKind.lightTargetNotOnStage, role: role);
        }
      case PointTarget(:final at):
        _checkPosition(at, report);
      case LightSourceTarget(:final kind, :final index):
        if (!kind.wellFormed) report(ScriptIssueKind.malformedLookId);
        if (index < 0) report(ScriptIssueKind.parameterOutOfRange);
      case FigureTarget():
        break;
      case AmbientSource(:final id):
        if (!id.wellFormed) report(ScriptIssueKind.malformedLookId);
    }
  }

  /// Reports a malformed effect id or settings (their names' and values' form, at most
  /// [EffectSettings.maxCount]); returns true (the range check is the caller's).
  bool _effectFormOk(EffectId effect, EffectSettings settings, _Report report) {
    if (!effect.wellFormed ||
        settings.values.length > EffectSettings.maxCount ||
        settings.values.entries.any((e) =>
            !EffectSettings.isWellFormedName(e.key) ||
            !EffectSettings.isWellFormedValue(e.key, e.value))) {
      report(ScriptIssueKind.malformedEffectId);
    }
    return true;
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
      case EnterStep(:final role, peek: false) when roles.contains(role):
        stage.add(role);
      case ExitStep(:final role):
        stage.remove(role);
      // `figure:float:away` drifts the role out over the top: off stage after, as an exit.
      case FigureEffectStep(:final role, :final effect)
          when effect.startsWith(_floatAway):
        stage.remove(role);
      default:
        break;
    }
  }
}

const _floatAway = EffectId('figure:float:away');

/// The role a step acts with or speaks as, if any.
RoleId? _roleOf(TimelineStep step) => switch (step) {
      SayStep(speaker: RoleSpeaker(:final role)) => role,
      SayStep() ||
      WaitStep() ||
      TogetherStep() ||
      StageEffectStep() ||
      StageEffectEnd() ||
      LookStep() ||
      GlowStep() ||
      FocusStep() ||
      LightStep() ||
      ParticlesStep() ||
      WashStep() ||
      LightingEnd() ||
      OpaqueStep() =>
        null,
      EnterStep(:final role) ||
      ExitStep(:final role) ||
      MoveStep(:final role) =>
        role,
      GestureStep(:final role) => role,
    };

/// The lighting steps among [steps] (their groups' children included) and the toolkit uses
/// (washes and custom particles) among them.
({int steps, int toolkit}) _lightingCounts(List<TimelineStep> steps) {
  var lighting = 0, toolkit = 0;
  void count(List<TimelineStep> steps) {
    for (final step in steps) {
      switch (step) {
        case TogetherStep(:final steps):
          count(steps);
        case WashStep() || ParticlesStep(kind: ParticlesKind.custom):
          lighting++;
          toolkit++;
        case LookStep() ||
              GlowStep() ||
              FocusStep() ||
              LightStep() ||
              ParticlesStep() ||
              LightingEnd():
          lighting++;
        default:
          break;
      }
    }
  }

  count(steps);
  return (steps: lighting, toolkit: toolkit);
}

/// Whether custom particles stay in the toolkit's ranges (the looks spike's lab) and within the
/// budget of [ParticleSpec.maxAlive] alive at once.
bool _particlesInRange(ParticleSpec spec) {
  final lifetime = spec.lifetime;
  final duration = spec.duration;
  return _within(spec.colours.length, 0, 5) &&
      spec.colours.every((c) => _within(c, 0, 0xFFFFFFFF)) &&
      (spec.shape == ParticleShape.sprite) == (spec.sprite != null) &&
      _within(spec.speed, 10, 900) &&
      (spec.directionDeg == null || spec.directionDeg!.isFinite) &&
      _within(spec.rate, 1, 60) &&
      _within(spec.reach, 40, 2400) &&
      (lifetime == null || _within(lifetime, 0.4, 10)) &&
      _within(spec.spread, 0, 360) &&
      _within(spec.gravity, -600, 1200) &&
      _within(spec.size, 10, spec.shape == ParticleShape.sprite ? 90 : 140) &&
      _within(spec.spin, 0, 8) &&
      (duration == null ||
          (duration >= const Duration(milliseconds: 500) &&
              duration <= ScriptLimits.maxEffectDuration)) &&
      spec.alive <= ParticleSpec.maxAlive;
}

/// Inclusive range check; NaN is out of range.
bool _within(num value, num min, num max) => value >= min && value <= max;

/// Whether [text] has more than [max] Unicode code points.
bool _tooLong(String? text, int max) =>
    text != null && text.length > max && text.runes.length > max;

bool _onStageArea(StagePoint point) =>
    _within(point.x, 0, 1) && _within(point.y, 0, 1);

bool _validDuration(Duration duration, Duration max) =>
    duration > Duration.zero && duration <= max;
