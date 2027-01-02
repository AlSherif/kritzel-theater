// SPDX-License-Identifier: AGPL-3.0-or-later

import 'backdrop.dart';
import 'effect_id.dart';
import 'json_extras.dart';
import 'lighting.dart';
import 'look_id.dart';
import 'scene_look.dart';
import 'script_limits.dart';
import 'story_script.dart';

/// One step of a scene's timeline (or of a travel's `during` steps). Steps play one after the
/// other; a [TogetherStep] plays its children at the same time.
sealed class TimelineStep {
  const TimelineStep({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}

/// Who speaks a line.
sealed class Speaker {
  const Speaker({this.extras = JsonExtras.empty});

  /// Unknown keys of this object as read, written back unchanged (ADR-0026; format v4).
  final JsonExtras extras;
}

/// The narrator; not a cast member.
final class Narrator extends Speaker {
  const Narrator({super.extras});
}

/// A role of the cast.
final class RoleSpeaker extends Speaker {
  const RoleSpeaker(this.role, {super.extras});

  final RoleId role;
}

/// A spoken line with a caption. A role may speak from offstage.
final class SayStep extends TimelineStep {
  const SayStep(this.speaker, this.text, {this.recording, super.extras});

  final Speaker speaker;
  final String text;

  /// A recorded line that replaces the synthesized voice when the theater finds its clip.
  final ClipRef? recording;
}

/// A role comes on stage [from] a direction (from beyond the left or right edge, from above the
/// top or below the bottom edge) and walks to [to], at its size [scale].
final class EnterStep extends TimelineStep {
  const EnterStep(
    this.role,
    this.to, {
    this.from = StageDirection.left,
    this.scale = 1.0,
    this.duration = TimingDefaults.enter,
    this.peek = false,
    super.extras,
  });

  final RoleId role;
  final StagePoint to;
  final StageDirection from;

  /// A peek (format v6): the role comes partly in from [from] toward [to] and goes back; it must
  /// be off stage and stays off stage.
  final bool peek;

  /// The role's size while it enters and after, relative to its figure's base size
  /// ([ScriptLimits.minScale]..[ScriptLimits.maxScale], as `Placement.scale`); it stays until a
  /// `ScaleStep` changes it (format v3).
  final double scale;
  final Duration duration;
}

/// A role leaves the stage [toward] a direction (beyond the left or right edge, above the top or
/// below the bottom edge).
final class ExitStep extends TimelineStep {
  const ExitStep(this.role,
      {this.toward = StageDirection.right,
      this.duration = TimingDefaults.exit,
      super.extras});

  final RoleId role;
  final StageDirection toward;
  final Duration duration;
}

/// A role on stage moves to [to]: straight, or along an [arc] (format v6), rolling over
/// ([roll]) on the way.
final class MoveStep extends TimelineStep {
  const MoveStep(this.role, this.to,
      {this.duration = TimingDefaults.move,
      this.arc = 0,
      this.roll = false,
      super.extras});

  final RoleId role;
  final StagePoint to;
  final Duration duration;

  /// How high the path bows up, 0..[ScriptLimits.maxArc] of the stage height (0 = straight).
  final double arc;

  /// Whether the figure rolls over on its way.
  final bool roll;
}

/// A pause.
final class WaitStep extends TimelineStep {
  const WaitStep(this.duration, {super.extras});

  final Duration duration;
}

/// A whole-figure gesture of a role on stage.
sealed class GestureStep extends TimelineStep {
  const GestureStep({super.extras});

  RoleId get role;
  Duration get duration;
}

/// The figure jumps up and down [times] times.
final class BounceStep extends GestureStep {
  const BounceStep(this.role,
      {this.times = 2, this.duration = TimingDefaults.bounce, super.extras});

  @override
  final RoleId role;
  final int times;
  @override
  final Duration duration;
}

/// The figure wiggles.
final class WiggleStep extends GestureStep {
  const WiggleStep(this.role,
      {this.duration = TimingDefaults.wiggle, super.extras});

  @override
  final RoleId role;
  @override
  final Duration duration;
}

/// The figure spins [turns] full turns.
final class SpinStep extends GestureStep {
  const SpinStep(this.role,
      {this.turns = 1, this.duration = TimingDefaults.spin, super.extras});

  @override
  final RoleId role;
  final int turns;
  @override
  final Duration duration;
}

/// The figure turns to face the other way.
final class FlipStep extends GestureStep {
  const FlipStep(this.role,
      {this.duration = TimingDefaults.flip, super.extras});

  @override
  final RoleId role;
  @override
  final Duration duration;
}

/// The figure changes its size to [factor] × its base size (1.0); the size stays until the next
/// [ScaleStep] of the role in the scene.
final class ScaleStep extends GestureStep {
  const ScaleStep(this.role, this.factor,
      {this.duration = TimingDefaults.scale, super.extras});

  @override
  final RoleId role;
  final double factor;
  @override
  final Duration duration;
}

/// A figure effect on a role on stage (format v6): the figure turns, scales, jumps or floats
/// about its feet, as the theater's definition of [effect] says (an open id, ADR-0030; an
/// unknown one plays its nearest). Some keep their end pose until `figure:rest`, the role's next
/// figure effect or the scene's end (the theater knows which).
final class FigureEffectStep extends GestureStep {
  const FigureEffectStep(
    this.role,
    this.effect, {
    this.strength = ScriptLimits.defaultEffectStrength,
    this.direction,
    Duration? duration,
    EffectSettings? settings,
    super.extras,
  })  : _duration = duration,
        settings = settings ?? EffectSettings.empty;

  @override
  final RoleId role;

  /// The effect as written (form-repaired only); the theater resolves it when it plays.
  final EffectId effect;

  /// 0..1: how far it bends, stretches, jumps or floats.
  final double strength;

  /// The side a bow, tilt or fall over goes to; null = where the figure looks.
  final StageSide? direction;

  final Duration? _duration;

  /// The step's own length as written (null: the effect's own).
  Duration? get writtenDuration => _duration;

  /// Named settings beyond the fields (ADR-0030).
  final EffectSettings settings;

  /// How long it plays: as written, else the length of a figure effect the script knows
  /// ([TimingDefaults.figureEffects]), else [TimingDefaults.effectFade].
  @override
  Duration get duration =>
      _duration ??
      TimingDefaults.figureEffects[effect.id] ??
      TimingDefaults.figureEffects[effect.parent?.id] ??
      TimingDefaults.effectFade;
}

/// A role changes its figure (a transformed character): from now on in the scene it is played by
/// [to], shown with the [look].
final class TransformStep extends GestureStep {
  const TransformStep(this.role, this.to,
      {this.look = TransformLook.sparkle,
      this.duration = TimingDefaults.transform,
      super.extras});

  @override
  final RoleId role;

  /// The figure that plays the role from now on in this scene.
  final FigureRef to;
  final TransformLook look;
  @override
  final Duration duration;
}

/// How a [TransformStep] looks: a sparkle burst around the figure ([sparkle]), a spin ([spin]),
/// or none (the figure changes at once, [none]).
enum TransformLook { sparkle, spin, none }

/// A stage effect starts (format v6, ADR-0030): weather, a light, a change of light, magic, a
/// shadow area or a steady state, named by an open hierarchical [effect] id the theater's
/// definitions resolve when it plays (an unknown id plays its nearest and is kept).
///
/// The step lasts a burst the script names ([isBurst]: a sparkle's burst, a thunderclap), or
/// [TimingDefaults.effectFade] for every other effect, which then plays on until a
/// [StageEffectEnd] ends it, a new one replaces it or the scene ends; with a [duration] a
/// lasting effect also ends after that long from its start (a change of light takes that long).
final class StageEffectStep extends TimelineStep {
  const StageEffectStep(
    this.effect, {
    this.target,
    this.strength = ScriptLimits.defaultEffectStrength,
    this.colour,
    this.at,
    this.direction,
    this.duration,
    this.variant,
    this.source,
    EffectSettings? settings,
    super.extras,
  }) : settings = settings ?? EffectSettings.empty;

  /// The effect as written (form-repaired only); resolved at play time.
  final EffectId effect;

  /// A role on stage it plays around (any effect; the theater decides how); null = the stage.
  final RoleId? target;

  /// 0..1 (soft ≈ 0.3, strong ≈ 0.9).
  final double strength;

  /// Its main colour as ARGB; null = from the definition or the scene's drawing.
  final int? colour;

  /// Its centre (a light's, a sparkle's, a shadow area's); null = the definition's default.
  final StagePoint? at;

  /// Where wind and rain blow, in degrees clockwise from "to the right"; null = the default.
  final double? direction;

  /// A burst's length, or how long a lasting effect plays (a change of light: how long the
  /// change takes); null = the burst's own length, or until ended.
  final Duration? duration;

  /// The variant of a renderer the writer asked for (`lightning.forked`); null = the look
  /// picks it. An unknown well-formed one plays the renderer's default.
  final LookId? variant;

  /// A light's source; null = the scene's indirect light ([AmbientSource] `scene`).
  final LightTarget? source;

  /// Named settings beyond the fields (`tint`, `flicker`, …; ADR-0030).
  final EffectSettings settings;

  /// Whether the script knows it as a burst ([burstLengths]: a sparkle, thunder, a passing
  /// shadow, fire's breath and burst, dust, sparks, an impact, a material that bursts or comes
  /// once, and their deeper ids): it takes
  /// its own length in the timeline and can't be ended.
  bool get isBurst => isBurstEffect(effect);

  /// Whether [effect] is a burst the script names.
  static bool isBurstEffect(EffectId effect) => _burstLength(effect) != null;

  /// The bursts the script names, with their own lengths. The theater's definitions carry the
  /// same as `lasting: false` and `seconds` (a test keeps the two alike): the pure timeline
  /// needs a step's length without the theater's catalog.
  static const List<(EffectId, Duration)> burstLengths = [
    (EffectIds.magicSparkle, TimingDefaults.sparkle),
    (EffectIds.weatherThunder, TimingDefaults.thunder),
    (EffectIds.shadowPassing, TimingDefaults.shadowPassing),
    (EffectIds.fireBreath, TimingDefaults.fireBreath),
    (EffectIds.fireBurst, TimingDefaults.fireBurst),
    (EffectIds.dustCloud, TimingDefaults.dust),
    (EffectIds.flungSparks, TimingDefaults.sparks),
    (EffectIds.anImpact, TimingDefaults.impact),
    (EffectIds.aBurst, TimingDefaults.materialBurst),
    (EffectIds.comesOnce, TimingDefaults.materialOnce),
  ];

  /// The categories that are no material: `light:burst` is a light with a word it doesn't know (a
  /// test holds them against the theater's definitions).
  static const _noMaterials = {
    EffectIds.weather, EffectIds.transition, EffectIds.figure, //
    EffectIds.shadow, 'light', 'magic', 'time', 'dark',
  };

  static Duration? _burstLength(EffectId effect) {
    for (final (id, length) in burstLengths) {
      if (effect == id) return length;
    }
    // A pair's words in the other order (`sparks:lasting`, `hearts:burst`): the form says how
    // long it takes, whatever the material's bare word is.
    if (effect.segments.length == 2 &&
        !_noMaterials.contains(effect.category)) {
      switch (effect.word) {
        case EffectIds.lasting || EffectIds.trail:
          return null;
        case EffectIds.burst:
          return TimingDefaults.materialBurst;
        case EffectIds.impact:
          return TimingDefaults.impact;
        case EffectIds.once:
          return TimingDefaults.materialOnce;
      }
    }
    for (final (id, length) in burstLengths) {
      if (effect.startsWith(id)) return length;
    }
    return null;
  }

  /// Whether an effect of [effect]'s kind may name a cast role that is not on stage as its
  /// target (plan shadows, Decision 4): every effect of the category `shadow` (a looming
  /// shadow of the monster before it comes in, a role's silhouette passing by). Validation and
  /// the stage ask this one predicate.
  static bool mayTargetOffStage(EffectId effect) =>
      effect.category == EffectIds.shadow;

  /// How long the step takes in the timeline.
  Duration get stepDuration => switch (_burstLength(effect)) {
        final own? => duration ?? own,
        null => TimingDefaults.effectFade,
      };
}

/// Ends lasting stage effects (format v6): the one [effect] names (and its deeper ids), every
/// one of a [category], or (both null) every lasting effect; it fades out while the next steps
/// play.
final class StageEffectEnd extends TimelineStep {
  const StageEffectEnd({this.effect, this.category, super.extras});

  final EffectId? effect;
  final String? category;

  /// Whether it ends [running] (an effect id that plays).
  bool ends(EffectId running) => effect != null
      ? running.startsWith(effect!)
      : category == null || running.category == category;
}

/// Changes the scene's look from now on (format v5): each axis that is not null, over [pace]
/// (the grade blends). The scene's next transition starts again from the next scene's look.
final class LookStep extends TimelineStep {
  const LookStep({
    this.weather,
    this.time,
    this.nightStrength,
    this.season,
    this.mood,
    this.lightSources,
    this.skyBodies,
    this.pace = ChangePace.normal,
    super.extras,
  });

  final LookId? weather;
  final LookId? time;
  final TimeStrength? nightStrength;
  final LookId? season;
  final LookId? mood;
  final LightSources? lightSources;
  final SkyBodies? skyBodies;
  final ChangePace pace;

  /// Whether it changes anything.
  bool get changesSomething =>
      weather != null ||
      time != null ||
      nightStrength != null ||
      season != null ||
      mood != null ||
      lightSources != null ||
      skyBodies != null;

  @override
  bool operator ==(Object other) =>
      other is LookStep &&
      other.weather == weather &&
      other.time == time &&
      other.nightStrength == nightStrength &&
      other.season == season &&
      other.mood == mood &&
      other.lightSources == lightSources &&
      other.skyBodies == skyBodies &&
      other.pace == pace &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(LookStep, weather, time, nightStrength,
      season, mood, lightSources, skyBodies, pace, extras);
}

/// A glow on [target] (format v5): a role's magic glow, or a light source of the drawing lit,
/// dimmed or put out ([LookStrength.off]), in [colour] (a colour id: `warm`, `golden`, …,
/// `changing`; null = the target's own). Lasts until a [LightingEnd], a new glow on the same
/// target or the scene's end; takes no time in the timeline.
final class GlowStep extends TimelineStep {
  const GlowStep(this.target,
      {this.strength = LookStrength.normal, this.colour, super.extras});

  final LightTarget target;
  final LookStrength strength;
  final LookId? colour;

  @override
  bool operator ==(Object other) =>
      other is GlowStep &&
      other.target == target &&
      other.strength == strength &&
      other.colour == colour &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(GlowStep, target, strength, colour, extras);
}

/// Draws the eye to [target] for the next line (format v5), by its [hint]; one focus at a time.
final class FocusStep extends TimelineStep {
  const FocusStep(this.target,
      {this.hint = FocusKind.glow,
      this.strength = LookStrength.normal,
      super.extras});

  final LightTarget target;
  final FocusKind hint;
  final LookStrength strength;

  @override
  bool operator ==(Object other) =>
      other is FocusStep &&
      other.target == target &&
      other.hint == hint &&
      other.strength == strength &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(FocusStep, target, hint, strength, extras);
}

/// A directed coloured light [from] a target [to] a target (format v5), lighting a pool where it
/// lands; lasts until a [LightingEnd] or the scene's end, a new one replaces it.
final class LightStep extends TimelineStep {
  const LightStep(this.from, this.to,
      {this.colour = LookIds.warm,
      this.strength = LookStrength.normal,
      this.flicker,
      this.edge,
      super.extras});

  final LightTarget from;
  final LightTarget to;
  final LookId colour;
  final LookStrength strength;

  /// How it flickers (format v6: `soft`, `normal`, `strong`, `stutter`); null = steady.
  final LookId? flicker;

  /// Its rim (format v6: `hard`); null = soft.
  final LookId? edge;

  @override
  bool operator ==(Object other) =>
      other is LightStep &&
      other.from == from &&
      other.to == to &&
      other.colour == colour &&
      other.strength == strength &&
      other.flicker == flicker &&
      other.edge == edge &&
      other.extras == extras;

  @override
  int get hashCode =>
      Object.hash(LightStep, from, to, colour, strength, flicker, edge, extras);
}

/// Particles (format v5): [ParticlesKind.magic] from [from] to [to], an impact at [from] toward
/// [directionDeg], smoke at [from], or custom ones by [spec] (only for
/// [ParticlesKind.custom]). One-shot or a stream; takes no time in the timeline.
final class ParticlesStep extends TimelineStep {
  const ParticlesStep(
    this.kind, {
    this.from,
    this.to,
    this.directionDeg,
    this.strength = LookStrength.normal,
    this.spec,
    super.extras,
  });

  final ParticlesKind kind;
  final LightTarget? from;
  final LightTarget? to;

  /// Degrees clockwise from "to the right"; null = the kind's default.
  final double? directionDeg;
  final LookStrength strength;
  final ParticleSpec? spec;

  @override
  bool operator ==(Object other) =>
      other is ParticlesStep &&
      other.kind == kind &&
      other.from == from &&
      other.to == to &&
      other.directionDeg == directionDeg &&
      other.strength == strength &&
      other.spec == spec &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(
      ParticlesStep, kind, from, to, directionDeg, strength, spec, extras);
}

/// A colour wash over the stage (format v5) at [strength] (0 up to
/// [WashSpec.maxStrength] of its blend); lasts until a [LightingEnd] or the scene's end.
final class WashStep extends TimelineStep {
  const WashStep(this.spec, {this.strength = 0.35, super.extras});

  final WashSpec spec;
  final double strength;

  @override
  bool operator ==(Object other) =>
      other is WashStep &&
      other.spec == spec &&
      other.strength == strength &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(WashStep, spec, strength, extras);
}

/// Ends lighting (format v5): every [kind] (null: every kind) on [target] (null: every target).
final class LightingEnd extends TimelineStep {
  const LightingEnd({this.kind, this.target, super.extras});

  final LightingKind? kind;
  final LightTarget? target;

  @override
  bool operator ==(Object other) =>
      other is LightingEnd &&
      other.kind == kind &&
      other.target == target &&
      other.extras == extras;

  @override
  int get hashCode => Object.hash(LightingEnd, kind, target, extras);
}

/// Children start together; the group ends when all of them have ended. One level only, at most
/// one line, one child per role.
final class TogetherStep extends TimelineStep {
  TogetherStep(List<TimelineStep> steps, {super.extras})
      : steps = List.unmodifiable(steps);

  final List<TimelineStep> steps;
}

/// A step this app version can't play (ADR-0026, rule 3; format v4): a step of a kind it doesn't
/// know, or, in a story of a newer format version, a known step that doesn't read. Its [json] is
/// kept unchanged and written back; it is valid for the rules, kept by every edit, shown in the
/// story editor as "a step this app can't show" and skipped when the story plays.
final class OpaqueStep extends TimelineStep {
  const OpaqueStep(this.json);

  /// The step's whole JSON object as read (its `type` included).
  final JsonExtras json;

  /// The step's `type` as written, when it is a string.
  String? get type => switch (json['type']) { final String t => t, _ => null };

  @override
  bool operator ==(Object other) => other is OpaqueStep && other.json == json;

  @override
  int get hashCode => json.hashCode;
}
