// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories.dart' as script
    show ParticleSpec, WashSpec;
import 'package:kritzel_theater/features/stories/stories.dart'
    show
        FigureRef,
        FocusStep,
        GlowStep,
        LightStep,
        LightTarget,
        LightingEnd,
        LightingKind,
        ParticlesKind,
        ParticlesStep,
        TimelineStep,
        WashStep;

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog;
import 'script_twins.dart';
import 'stage_lights.dart';

/// The lighting steps of format v5 on the stage (plan lights-and-toolkit, Decision 7);
/// `TheaterGame` only hands them over. The component holds what the steps draw over the stage:
///
/// - `glow`: handed to [StageLights] (a role's magic glow, a light source lit, dimmed or put
///   out), lasting until a lighting end, a new glow on the target or the scene's end;
/// - `focus`: one at a time, for the next line ([lineShown], [lineCleared]): a soft glow, a
///   shimmer, a pointer, or a `spotlight` that darkens the stage around it as the speaker's
///   light does (it wins over the speaker's);
/// - `light`: one directed light at a time from a target to a target, lighting a pool where it
///   lands, until a lighting end or the scene's end (a new one replaces it);
/// - `particles`: the built-in magic, impact and smoke, or custom ones by their spec (a toolkit
///   preset or the step's own values; a figure's cut-out as the particle), all from the stage's
///   shared [ParticleBudget];
/// - `wash`: one colour wash at a time over its region, until a lighting end or the scene's
///   end;
/// - reduced motion: the still versions of each (the effects decide).
class LightingSteps extends PositionComponent {
  LightingSteps({
    required this.lights,
    required this.budget,
    required this.sprite,
    required this.palette,
    required this.mood,
  }) : super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: 12);

  final StageLights lights;

  /// The particles' shared budget (the stage effects').
  final ParticleBudget budget;

  /// The decoded cut-out of a figure (for sprite particles); null when it isn't loaded.
  final ui.Image? Function(FigureRef figure) sprite;

  /// The scene drawing's main colours (the built-in particles' palette).
  final List<int> Function() palette;
  final EffectMood mood;

  /// The look definitions (the toolkit's presets, the glow colours); the empty catalog until
  /// the stage's `useLooks` gives them.
  LookCatalog catalog = LookCatalog.empty();
  EffectStyle style = EffectStyle.paper;
  bool reduceMotion = false;

  FocusMarker? _focus;
  LightTarget? _focusTarget;
  ({double darkness, double softness, double reach})? _focusShade;
  int _focusLines = 0;
  DirectedLight? _light;
  LightTarget? _lightTo;
  ColourWash? _wash;
  LightTarget? _washTarget;
  final List<Component> _particles = [];

  /// The washes the stage effects play here (plan effects-round-2: a light effect, shadow
  /// areas), by the key of what they replace, with the pool each lights in the dark.
  final Map<String, ColourWash> _effectWashes = {};
  final Map<String, DirectedLight> _effectBeams = {};
  final Map<String, LightPool Function()> _effectPools = {};

  /// The light each stage effect's wash casts shadows from (plan shadows: a light effect with a
  /// placed source, a `light:sun` from `scene` or `sky`), by key.
  final Map<String, CastLight Function()> _effectCasts = {};

  /// The targets each particle effect plays from and to (a lighting end on one ends it).
  final Map<Component, Set<LightTarget>> _particleTargets = {};

  /// The shade a focus spotlight asks for now (StageLights reads it).
  ({ui.Rect at, double darkness, double softness})? get shade {
    final s = _focusShade, target = _focusTarget;
    if (s == null || target == null) return null;
    final box = lights.boundsOf(target);
    if (box == null) return null;
    return (
      at: StageLights.ellipseAround(box, s.reach),
      darkness: s.darkness,
      softness: s.softness
    );
  }

  /// The pools of light the steps keep in a night (the looks spike's K12: the focus target
  /// first, then the directed light's landing).
  List<LightPool> get pools => [
        for (final MapEntry(:key, value: pool) in _effectPools.entries)
          if (_effectWashes[key]?.stopping == false ||
              _effectBeams[key]?.stopping == false)
            pool(),
        if (_focus case final focus? when !focus.stopping)
          (
            at: focus.target.center,
            radius: focus.target.longestSide * 0.7,
            strength: 0.8
          ),
        if (_light case final light? when !light.stopping)
          (
            at: ui.Offset(light.target.center.dx,
                light.target.bottom - light.target.height * 0.15),
            radius: light.target.height * 0.8,
            strength: 0.3 + 0.6 * light.strength.value,
          ),
      ];

  /// Plays [step] (each takes no time in the timeline).
  void play(TimelineStep step) {
    switch (step) {
      case GlowStep():
        lights.glow(step);
      case FocusStep():
        _playFocus(step);
      case LightStep():
        _playLight(step);
      case ParticlesStep():
        _playParticles(step);
      case WashStep():
        _playWash(step);
      case LightingEnd(:final kind, :final target):
        end(kind, target);
      default:
        throw ArgumentError.value(step, 'step', 'not a lighting step');
    }
  }

  /// Ends every [kind] (null: every kind) on [target] (null: every target).
  void end(LightingKind? kind, [LightTarget? target]) {
    bool on(LightTarget? of) => target == null || of == target;
    if (kind == null || kind == LightingKind.glow) lights.endGlows(target);
    if ((kind == null || kind == LightingKind.focus) && on(_focusTarget)) {
      _endFocus();
    }
    if ((kind == null || kind == LightingKind.light) && on(_lightTo)) {
      _light?.stop();
      _light = null;
      _lightTo = null;
    }
    if ((kind == null || kind == LightingKind.wash) && on(_washTarget)) {
      _wash?.stop();
      _wash = null;
      _washTarget = null;
    }
    if (kind == null || kind == LightingKind.particles) {
      final ending = [
        for (final particles in _particles)
          if (target == null ||
              (_particleTargets[particles]?.contains(target) ?? false))
            particles,
      ];
      for (final particles in ending) {
        switch (particles) {
          case PaperParticles():
            particles.stop();
          default:
            particles.removeFromParent();
        }
        _particles.remove(particles);
        _particleTargets.remove(particles);
      }
    }
  }

  /// The scene ends: every lighting step's look goes with it, and the stage effects' washes.
  void endScene() {
    end(null);
    for (final key in {..._effectWashes.keys, ..._effectBeams.keys}) {
      endEffectWash(key);
    }
  }

  /// Plays a stage effect's wash [spec] under [key] (a new one under the same key replaces it):
  /// a light effect's light or a shadow area. [pool], when given, is the pool of light it keeps
  /// in a dark scene (the drawn lights read it).
  ColourWash effectWash(String key, ColourWashSpec spec,
      {LightPool Function()? pool,
      CastLight Function()? cast,
      LightFlicker flicker = LightFlicker.none,
      bool hardEdge = false}) {
    endEffectWash(key);
    final wash = ColourWash(
        spec: spec,
        reduceMotion: reduceMotion,
        flicker: flicker,
        hardEdge: hardEdge,
        seed: key.hashCode & 0xFF,
        priority: -2);
    _effectWashes[key] = wash;
    if (pool != null) _effectPools[key] = pool;
    if (cast != null) _effectCasts[key] = cast;
    add(wash);
    return wash;
  }

  /// Plays a light effect's beam [light] under [key] (replacing what plays under it), with the
  /// [pool] it keeps in a dark scene.
  void effectBeam(String key, DirectedLight light,
      {LightPool Function()? pool}) {
    endEffectWash(key);
    _effectBeams[key] = light;
    if (pool != null) _effectPools[key] = pool;
    add(light);
  }

  /// Ends the stage effect's wash or beam under [key].
  void endEffectWash(String key) {
    _effectWashes.remove(key)?.stop();
    _effectBeams.remove(key)?.stop();
    _effectPools.remove(key);
    _effectCasts.remove(key);
  }

  /// The lights the steps shine that cast shadows now (plan shadows): the directed light of a
  /// light step and each light effect's beam (onto what they light), each light effect with a
  /// placed source, and a `light:sun` from `scene` or `sky` (the mild level's sun).
  List<CastLight> get castLights => [
        if (_light case final light? when !light.stopping) _beamCast(light),
        for (final beam in _effectBeams.values)
          if (!beam.stopping) _beamCast(beam),
        for (final MapEntry(:key, value: cast) in _effectCasts.entries)
          if (_effectWashes[key]?.stopping == false) cast(),
      ];

  static CastLight _beamCast(DirectedLight light) {
    final to = light.target;
    return castLight(CastLightKind.beam,
        x: light.origin.dx,
        y: light.origin.dy,
        strength: (0.3 + 0.6 * light.strength.value).clamp(0.0, 1.0) *
            light.flickerLevel,
        reach: light.length * 1.3,
        lit: (
          x: to.center.dx,
          y: to.center.dy,
          rx: math.max(to.width, 120) * 0.9,
          ry: math.max(to.height, 120) * 0.75,
        ));
  }

  /// Plays the toolkit's particle preset [id] at [at] (stage units; the stage's middle when
  /// null) in [colours] (null: the preset's), from the stage's shared budget; null when the
  /// catalog has no such preset. A lighting end of the particles ends it too.
  Component? presetParticles(String id, {ui.Offset? at, List<int>? colours}) {
    final preset = catalog.particles(id);
    if (preset == null) return null;
    final point = at ??
        const ui.Offset(StageGeometry.width / 2, StageGeometry.height / 2);
    final spec = ParticleSpec(
      shape: preset.shape,
      colours: colours ?? preset.colours,
      source: preset.source == ParticleSource.role ||
              preset.source == ParticleSource.light
          ? ParticleSource.point
          : preset.source,
      at: (
        x: point.dx / StageGeometry.width,
        y: point.dy / StageGeometry.height
      ),
      speed: preset.speed,
      directionDeg: preset.directionDeg,
      rate: preset.rate,
      reach: preset.reach,
      lifetime: preset.lifetime,
      spread: preset.spread,
      gravity: preset.gravity,
      size: preset.size,
      spin: preset.spin,
      burst: preset.burst,
      duration: preset.duration,
    );
    final particles = customParticles(spec,
        budget: budget,
        style: style,
        reduceMotion: reduceMotion,
        seed: _particles.length);
    _particles.add(particles);
    _particleTargets[particles] = const {};
    add(particles);
    return particles;
  }

  /// Stops the particles [particles] (one [presetParticles] gave).
  void stopParticles(Component particles) {
    if (particles is PaperParticles) {
      particles.stop();
    } else {
      particles.removeFromParent();
    }
    _particles.remove(particles);
    _particleTargets.remove(particles);
  }

  /// A line is shown: a focus placed before it lasts for it.
  void lineShown() {
    if (_focus != null) _focusLines++;
  }

  /// The line on screen is cleared: a focus whose line has been shown ends.
  void lineCleared() {
    if (_focus != null && _focusLines > 0) _endFocus();
  }

  void _endFocus() {
    _focus?.stop();
    _focus = null;
    _focusTarget = null;
    _focusShade = null;
    _focusLines = 0;
  }

  void _playFocus(FocusStep step) {
    _endFocus();
    final strength = lightStrengthOf(step.strength.name);
    final box = lights.boundsOf(step.target);
    if (strength == null || box == null) return;
    final hint = focusHintOf(step.hint);
    _focusTarget = step.target;
    if (hint == FocusHint.spotlight) {
      final s = speakerShade(ShadeCue.spotlight, strength);
      _focusShade =
          (darkness: s.darkness, softness: s.softness, reach: s.reach);
    }
    _focus = FocusMarker(
      target: box,
      hint: hint,
      strength: strength,
      style: style,
      reduceMotion: reduceMotion,
    );
    add(_focus!);
  }

  void _playLight(LightStep step) {
    _light?.stop();
    _light = null;
    _lightTo = null;
    final strength = lightStrengthOf(step.strength.name);
    final from = lights.boundsOf(step.from);
    final to = lights.boundsOf(step.to);
    if (strength == null || from == null || to == null) return;
    _lightTo = step.to;
    _light = DirectedLight(
      origin: from.center,
      target: to,
      colour: _colourOf(step.colour.id),
      strength: strength,
      style: style,
      reduceMotion: reduceMotion,
      flicker: LightFlicker.of(step.flicker?.id),
      hardEdge: step.edge?.id == 'hard',
      priority: -1,
    );
    add(_light!);
  }

  /// The first colour of the glow variant of the colour id [id] (`warm` without a definition).
  int _colourOf(String id) {
    final variant = catalog.variant('glow', glowVariantOf(id) ?? 'glow.warm');
    if (variant == null) return 0xFFFFC46B;
    final colours = catalog.glowOf(variant).colours;
    return colours.isEmpty ? 0xFFFFC46B : colours.first;
  }

  void _playParticles(ParticlesStep step) {
    final strength = lightStrengthOf(step.strength.name);
    if (strength == null) return;
    final from = step.from == null ? null : lights.boundsOf(step.from!);
    final to = step.to == null ? null : lights.boundsOf(step.to!);
    final Component particles;
    if (step.kind == ParticlesKind.custom) {
      final spec = step.spec;
      if (spec == null) return;
      final custom = _custom(spec, from: from?.center, to: to?.center);
      final image = spec.sprite == null ? null : sprite(spec.sprite!);
      particles = customParticles(
        custom,
        budget: budget,
        style: style,
        sprite: image == null
            ? null
            : (
                image: image,
                source: ui.Rect.fromLTWH(
                    0, 0, image.width.toDouble(), image.height.toDouble())
              ),
        reduceMotion: reduceMotion,
        seed: _particles.length,
      );
    } else {
      final at = from?.center ??
          const ui.Offset(StageGeometry.width / 2, StageGeometry.height / 2);
      particles = DirectedParticles(
        kind: directedKindOf(step.kind),
        from: at,
        to: to?.center,
        directionDeg: step.directionDeg ??
            switch (step.kind) {
              ParticlesKind.smoke => 0,
              _ => to == null ? 0 : _degrees(at, to.center),
            },
        palette: palette(),
        strength: strength,
        style: style,
        mood: mood,
        budget: budget,
        reduceMotion: reduceMotion,
        seed: _particles.length,
      );
    }
    _particles.add(particles);
    _particleTargets[particles] = {
      if (step.from case final from?) from,
      if (step.to case final to?) to,
    };
    add(particles);
  }

  static double _degrees(ui.Offset from, ui.Offset to) =>
      math.atan2(to.dy - from.dy, to.dx - from.dx) * 180 / math.pi;

  /// The theater's particle spec of [spec]: its toolkit preset's (with the step's places), or
  /// its own values; a stream without a duration runs 4 seconds.
  ParticleSpec _custom(script.ParticleSpec spec,
      {ui.Offset? from, ui.Offset? to}) {
    ({double x, double y})? norm(ui.Offset? p) => p == null
        ? null
        : (x: p.dx / StageGeometry.width, y: p.dy / StageGeometry.height);
    final at = norm(from) ?? (x: 0.5, y: 0.5);
    final toward = norm(to);
    final preset =
        spec.preset == null ? null : catalog.particles(spec.preset!.id);
    final source = particleSourceOf(spec.source);
    if (preset != null) {
      return ParticleSpec(
        shape: preset.shape,
        colours: preset.colours,
        source: preset.source == ParticleSource.point ||
                preset.source == ParticleSource.role ||
                preset.source == ParticleSource.light
            ? source
            : preset.source,
        at: at,
        toward: toward,
        speed: preset.speed,
        directionDeg: preset.directionDeg,
        rate: preset.rate,
        reach: preset.reach,
        lifetime: preset.lifetime,
        spread: preset.spread,
        gravity: preset.gravity,
        size: preset.size,
        spin: preset.spin,
        burst: preset.burst,
        duration: preset.duration ?? (preset.burst ? null : 4),
      );
    }
    return ParticleSpec(
      shape: toolkitShapeOf(spec.shape),
      colours: spec.colours.isEmpty ? palette() : spec.colours,
      source: source,
      at: at,
      toward: toward,
      speed: spec.speed,
      directionDeg: spec.directionDeg,
      rate: spec.rate,
      reach: spec.reach,
      lifetime: spec.lifetime,
      spread: spec.spread,
      gravity: spec.gravity,
      size: spec.size,
      spin: spec.spin,
      burst: spec.burst,
      duration:
          spec.burst ? null : (spec.duration?.inMilliseconds ?? 4000) / 1000,
    );
  }

  void _playWash(WashStep step) {
    _wash?.stop();
    _wash = null;
    _washTarget = step.spec.target;
    final spec = _washOf(step.spec, step.strength);
    if (spec == null) return;
    _wash = ColourWash(spec: spec, reduceMotion: reduceMotion, priority: -2);
    add(_wash!);
  }

  ColourWashSpec? _washOf(script.WashSpec spec, double strength) {
    final preset = spec.preset == null ? null : catalog.wash(spec.preset!.id);
    final box = spec.target == null ? null : lights.boundsOf(spec.target!);
    final target = box == null
        ? null
        : (
            x: box.center.dx / StageGeometry.width,
            y: box.center.dy / StageGeometry.height
          );
    if (spec.region.name == 'target' && target == null) return null;
    return ColourWashSpec(
      colours: preset?.colours ?? spec.colours,
      region: preset?.region ?? washRegionOf(spec.region),
      motion: preset?.motion ?? washMotionOf(spec.motion),
      blend: preset?.blend ?? washBlendOf(spec.blend),
      strength: strength,
      speed: preset?.speed ?? spec.speed,
      angleDeg: preset?.angleDeg ?? spec.angleDeg,
      target: target,
      radius: box == null
          ? 0.3
          : (box.longestSide / StageGeometry.height * 0.8).clamp(0.08, 0.8),
    );
  }

  @override
  void update(double dt) {
    // The focus and the light follow their targets (a role walking, a pan).
    if (_focus case final focus? when !focus.stopping) {
      if (lights.boundsOf(_focusTarget!) case final box?) focus.target = box;
    }
    if (_light case final light? when !light.stopping) {
      if (lights.boundsOf(_lightTo!) case final box?) light.target = box;
    }
    _particles.removeWhere((p) => p.isRemoved);
    _particleTargets.removeWhere((p, _) => p.isRemoved);
  }

  // --- For tests and the probe ----------------------------------------------------------------

  FocusMarker? get focus => _focus;
  DirectedLight? get light => _light;
  ColourWash? get wash => _wash;

  /// The stage effects' beams playing now, by key.
  Map<String, DirectedLight> get effectBeams => Map.unmodifiable({
        for (final e in _effectBeams.entries)
          if (!e.value.stopping) e.key: e.value
      });

  /// The stage effects' washes playing now, by key.
  Map<String, ColourWash> get effectWashes => Map.unmodifiable({
        for (final e in _effectWashes.entries)
          if (!e.value.stopping) e.key: e.value
      });
  List<Component> get particles => List.unmodifiable(_particles);
}
