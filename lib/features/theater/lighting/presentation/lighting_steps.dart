// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:kritzel_theater/features/stories/stories_model.dart' as script
    show ParticleSpec, WashSpec;
import 'package:kritzel_theater/features/stories/stories_model.dart'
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
import '../../weather/weather.dart';
import 'light_twins.dart';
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
    StageEffects? effects,
  })  : effects = effects ?? StageEffects(budget: budget),
        super(
            size: Vector2(StageGeometry.width, StageGeometry.height),
            priority: 12);

  /// The stage effects whose atlas, light and detail level the lit particles use (plan
  /// weather-renderers: sparks, flakes and drops are light).
  final StageEffects effects;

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

  /// The shafts of light a room's drawn windows give by themselves ([StageLights.windowBeams]),
  /// by their window.
  final Map<Object, DirectedLight> _windowBeams = {};
  final Map<String, LightPool Function()> _effectPools = {};

  /// The light each stage effect's wash casts shadows from (plan shadows: a light effect with a
  /// placed source, a `light:sun` from `scene` or `sky`), by key.
  final Map<String, CastLight Function()> _effectCasts = {};

  /// The targets each particle effect plays from and to (a lighting end on one ends it).
  final Map<Component, Set<LightTarget>> _particleTargets = {};

  /// What the light effects give the rig (plan light-sources-and-shapes), by the key of what
  /// they replace: a practical (`glow`, `pool`, `beam`, `patch`), a halo at its source, a key
  /// (`side`, `light:sun`, `light:moon`), a lift of the ambient (`wash`) and a flash
  /// (`light:lightning`).
  final Map<String, PracticalCandidate? Function()> _effectPracticals = {};
  final Map<String, LightGlow> _effectHalos = {};
  final Map<String, KeyLight Function()> _effectKeys = {};
  final Map<String, ({WashRegion region, int colour, double strength})>
      _effectLifts = {};
  final Map<String, ({double start, double strength})> _effectFlashes = {};
  double _clock = 0;

  /// The stage clock's seconds since this layer was mounted (the effects' flicker reads it).
  double get clock => _clock;

  /// The light effects' practicals now (the stage's fractions), for the drawn lights' choice of
  /// six.
  List<PracticalCandidate> get effectPracticals => [
        for (final f in _effectPracticals.values)
          if (f() case final c?) c,
      ];

  /// Plays a light effect's practical under [key] (it replaces what plays under the key); [at]
  /// gives it now (null: none now, the role is away), [halo] its halo at its source, [cast] the
  /// light it casts shadows from.
  void effectLight(String key,
      {required PracticalCandidate? Function() at,
      LightGlow? halo,
      CastLight Function()? cast,
      DirectedLight? beam}) {
    endEffectWash(key);
    _effectPracticals[key] = at;
    if (halo != null) {
      _effectHalos[key] = halo;
      add(halo);
    }
    if (beam != null) {
      _effectBeams[key] = beam;
      add(beam);
    }
    if (cast != null) _effectCasts[key] = cast;
  }

  /// Plays a light effect's key under [key] (a `side` light, the sun or the moon).
  void effectKey(String key, KeyLight Function() light) {
    endEffectWash(key);
    _effectKeys[key] = light;
  }

  /// Plays a light wash under [key]: the ambient of [region] lifted toward [colour] by
  /// [strength].
  void effectLift(String key,
      {required WashRegion region,
      required int colour,
      required double strength}) {
    endEffectWash(key);
    _effectLifts[key] = (region: region, colour: colour, strength: strength);
  }

  /// Plays a lightning light's two flashes under [key] at [strength] (its source's +0.85).
  void effectFlash(String key, double strength) {
    endEffectWash(key);
    _effectFlashes[key] = (start: _clock, strength: strength);
  }

  /// Whether a light effect plays under [key] (any of its forms).
  bool playsLight(String key) =>
      _effectPracticals.containsKey(key) ||
      _effectKeys.containsKey(key) ||
      _effectLifts.containsKey(key) ||
      _effectFlashes.containsKey(key);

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
          case final LitField field:
            field.stop();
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
    for (final key in {
      ..._effectWashes.keys,
      ..._effectBeams.keys,
      ..._effectPracticals.keys,
      ..._effectKeys.keys,
      ..._effectLifts.keys,
    }) {
      endEffectWash(key);
    }
    _effectFlashes.clear();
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

  /// Ends the stage effect's wash, beam or light under [key].
  void endEffectWash(String key) {
    _effectWashes.remove(key)?.stop();
    _effectBeams.remove(key)?.stop();
    _effectPools.remove(key);
    _effectCasts.remove(key);
    _effectPracticals.remove(key);
    _effectHalos.remove(key)?.stop();
    _effectKeys.remove(key);
    _effectLifts.remove(key);
    // A lightning's flashes play to their end (no cut-off flash); a new light under the key
    // replaces them.
    if (_effectFlashes[key] case final f?
        when _clock - f.start >= lightningSeconds) {
      _effectFlashes.remove(key);
    }
  }

  /// How long a lightning light's two flashes last.
  static const double lightningSeconds = ThunderRules.flashes *
      (ThunderRules.flashSeconds + ThunderRules.flashGapSeconds);

  /// The lights the steps shine that cast shadows now (plan shadows): the directed light of a
  /// light step and each light effect's beam (onto what they light), each light effect with a
  /// placed source, and a `light:sun` from `scene` or `sky` (the mild level's sun).
  List<CastLight> get castLights => [
        if (_light case final light? when !light.stopping) _beamCast(light),
        for (final MapEntry(:key, value: beam) in _effectBeams.entries)
          if (!beam.stopping && !_effectCasts.containsKey(key)) _beamCast(beam),
        for (final MapEntry(:key, value: cast) in _effectCasts.entries)
          if (_effectWashes[key]?.stopping == false ||
              _effectPracticals.containsKey(key))
            cast(),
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
    final Component particles = effects.newLooks
        ? customLitLook(spec, effects, preset: id, seed: _particles.length)
        : isLitShape(spec.shape)
            ? customLitParticles(spec, effects, seed: _particles.length)
            : customParticles(spec,
                budget: budget,
                style: style,
                reduceMotion: reduceMotion,
                seed: _particles.length);
    _particles.add(particles);
    _particleTargets[particles] = const {};
    add(particles);
    return particles;
  }

  int _bursts = 0;

  /// A burst's light (plan weather-renderers, T3: sparks and sparkles light the stage for a
  /// moment): a practical at [at] (stage units) in [colour] (default the sparks' `#FFB262`),
  /// 0.8 strong and fading out over 0.4 s unless told otherwise.
  void burstLight(ui.Offset at,
      {int colour = 0xFFFFB262,
      double strength = 0.8,
      double seconds = burstSeconds}) {
    final key = 'burst#${_bursts++}';
    final start = _clock;
    effectLight(key, at: () {
      final t = _clock - start;
      if (t >= seconds) return null;
      return (
        name: key,
        practical: Practical(
          x: at.dx / StageGeometry.width,
          y: at.dy / StageGeometry.height,
          rx: 0.5,
          ry: 0.5,
          colour: colour,
          strength: strength * (1 - t / seconds),
          inner: 0.1,
        ),
      );
    });
    add(TimerComponent(
        period: seconds,
        removeOnFinish: true,
        onTick: () => endEffectWash(key)));
  }

  /// How long a burst's light lasts.
  static const double burstSeconds = 0.4;

  /// Plays the field [field] (fire, dust, smoke, sparks, an impact, a trail; plan
  /// effect-looks) with the steps' particles. A lighting end of the particles ends it too.
  void playField(Component field) {
    _particles.add(field);
    _particleTargets[field] = const {};
    add(field);
  }

  /// The light a fire [glow]s under [key] (plan effect-looks, T3): a practical of the source
  /// `fire` (its Kelvin and flicker), as wide as the fire and at most [strongest] strong, read
  /// each frame; none while [glow] is null.
  void fireLight(String key, FireGlow? Function() glow,
      {double strongest = 0.9}) {
    final fire = catalog.lightSource('fire');
    // The same in every run (a string's hash need not be).
    final seed = key.codeUnits.fold(0, (a, c) => (a * 31 + c) & 0xff);
    effectLight(key, at: () {
      final g = glow();
      if (g == null || g.strength <= 0) return null;
      final r = g.radius / StageGeometry.height;
      return (
        name: key,
        practical: Practical(
          x: g.x / StageGeometry.width,
          y: g.y / StageGeometry.height,
          rx: r,
          ry: r,
          colour: fire.colour,
          strength: strongest *
              g.strength *
              (reduceMotion ? 1 : fire.flickerAt(_clock, seed: seed)),
          inner: 0.15,
        ),
      );
    });
  }

  /// Stops the particles [particles] (one [presetParticles] gave).
  void stopParticles(Component particles) {
    if (particles is PaperParticles) {
      particles.stop();
    } else if (particles case final LitField field) {
      field.stop();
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
      glints: effects.newLooks,
      dark: effects.newLooks && effects.lightNow.darkness > 0.35,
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
      if (effects.newLooks) {
        _keepParticles(
            step,
            customLitLook(custom, effects,
                preset: spec.preset?.id,
                sprite: image == null
                    ? null
                    : (
                        image: image,
                        source: ui.Rect.fromLTWH(0, 0, image.width.toDouble(),
                            image.height.toDouble())
                      ),
                seed: _particles.length));
        return;
      }
      if (image == null && isLitShape(custom.shape)) {
        particles =
            customLitParticles(custom, effects, seed: _particles.length);
        _particles.add(particles);
        _particleTargets[particles] = {
          if (step.from case final from?) from,
          if (step.to case final to?) to,
        };
        add(particles);
        return;
      }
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
      final kind = directedKindOf(step.kind);
      if (effects.newLooks) {
        _keepParticles(step, _newDirected(step, kind, at, to, strength));
        return;
      }
      if (kind == DirectedKind.impact) {
        // Sparks (plan weather-renderers, T3): hot streaks flung out along the direction, and
        // the burst's light on the stage for a moment.
        final direction =
            step.directionDeg ?? (to == null ? -90.0 : _degrees(at, to.center));
        particles = effects.lit(
            LitRecipes.sparks(scale: 0.6 + 0.4 * strength.value),
            area: ui.Rect.fromCenter(center: at, width: 40, height: 40),
            bounds: ui.Rect.fromLTWH(0, -StageGeometry.height * 0.5,
                StageGeometry.width, StageGeometry.height * 1.5),
            from: at,
            directionDeg: direction,
            seed: _particles.length);
        burstLight(at);
      } else {
        particles = DirectedParticles(
          kind: kind,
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
    }
    _keepParticles(step, particles);
  }

  /// Mounts [particles] as [step]'s, ended with its targets.
  void _keepParticles(ParticlesStep step, Component particles) {
    _particles.add(particles);
    _particleTargets[particles] = {
      if (step.from case final from?) from,
      if (step.to case final to?) to,
    };
    add(particles);
  }

  /// The built-in magic, impact and smoke in the new looks (plan effect-looks): a comet of
  /// glints, lit paper (as `impact:paper`) and lit smoke.
  Component _newDirected(ParticlesStep step, DirectedKind kind, ui.Offset at,
          ui.Rect? to, LightStrength strength) =>
      switch (kind) {
        DirectedKind.magic => effects.magic(
            at,
            to?.center ??
                at +
                    ui.Offset.fromDirection(
                        (step.directionDeg ?? 0) * math.pi / 180, 500),
            tint: palette(),
            strength: strength.value),
        DirectedKind.impact => materialBurst(effects, EffectMaterial.paper, at,
            directionDeg: step.directionDeg ??
                (to == null ? -90 : _degrees(at, to.center)),
            strength: strength.value,
            colours: palette(),
            seed: _particles.length),
        DirectedKind.smoke => smokeColumn(
            effects, ui.Rect.fromCenter(center: at, width: 80, height: 40),
            strength: strength.value,
            driftDeg: step.directionDeg,
            seconds: 3,
            seed: _particles.length),
      };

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
    _clock += dt;
    _applyToGrade();
    // The focus and the light follow their targets (a role walking, a pan).
    if (_focus case final focus? when !focus.stopping) {
      if (lights.boundsOf(_focusTarget!) case final box?) focus.target = box;
    }
    if (_light case final light? when !light.stopping) {
      if (lights.boundsOf(_lightTo!) case final box?) light.target = box;
    }
    _particles.removeWhere((p) => p.isRemoved);
    _particleTargets.removeWhere((p, _) => p.isRemoved);
    _windowShafts(dt);
  }

  /// How long a room's window shaft takes to follow a change of its patch (a change of time).
  static const double windowShaftSeconds = 1.2;

  /// How strongly a room's window shaft shows for a patch of [strength] (0..0.7): a beam of
  /// [LightStrength.normal] by this factor, from about 0.7 (a noon's patch, 0.16) to at most
  /// [maxWindowShaftGain] (a moon's 0.34 and up), so a faint patch's shaft is still seen on
  /// white paper and every one stays softer than a `light:window`'s `sunbeam` or `moonbeam`
  /// ([LightStrength.normal] and up, at full).
  static double windowShaftGain(double strength) =>
      (0.6 + 0.6 * strength).clamp(0.0, maxWindowShaftGain);

  /// The most a room's window shaft shows of an asked one.
  static const double maxWindowShaftGain = 0.8;

  /// The shafts of light the room's windows give by themselves (owner, 2026-12-31: "when
  /// inside and light shines in from the window, we always want to see the beam";
  /// [StageLights.windowBeams]): one softer [DirectedLight] per window, following its window as
  /// the picture pans and its patch's strength as the time changes (eased over
  /// [windowShaftSeconds]) and its colour; a new one fades in (at once when a scene begins),
  /// one no longer wanted fades out. Still under reduced motion (no sway), and at every detail
  /// level (ADR-0037), as a light effect's beam is.
  void _windowShafts(double dt) {
    final wanted = {for (final b in lights.windowBeams) b.window: b};
    _windowBeams.removeWhere((window, beam) {
      final want = wanted[window];
      if (want != null && beam.reduceMotion == reduceMotion) {
        return false;
      }
      beam.stop();
      return true;
    });
    final step = dt / windowShaftSeconds;
    for (final MapEntry(key: window, value: b) in wanted.entries) {
      final gain = windowShaftGain(b.strength);
      final beam = _windowBeams[window];
      if (beam == null) {
        final shaft = DirectedLight(
          origin: b.origin,
          target: b.target,
          colour: b.colour,
          spreadDeg: 18,
          strength: LightStrength.normal,
          reduceMotion: reduceMotion,
          fadeSeconds: windowShaftSeconds,
          originWidth: b.width,
          seed: _windowBeams.length,
          priority: -1,
        )..gain = gain;
        if (lights.snapped) shaft.level = 1;
        _windowBeams[window] = shaft;
        add(shaft);
      } else {
        beam
          ..origin = b.origin
          ..target = b.target
          ..originWidth = b.width
          ..colour = b.colour
          ..gain += (gain - beam.gain).clamp(-step, step);
      }
    }
  }

  /// The shafts of light a room's windows give by themselves now (not fading out), for tests
  /// and the probe.
  List<DirectedLight> get windowBeams => [
        for (final beam in _windowBeams.values)
          if (!beam.stopping) beam,
      ];

  /// The light effects' key, ambient lifts and flash on the grade (plan
  /// light-sources-and-shapes): the latest key wins; the lifts multiply; the flashes add.
  void _applyToGrade() {
    final grade = lights.grade;
    grade.keyEffect = _effectKeys.isEmpty ? null : _effectKeys.values.last();
    var sky = (r: 1.0, g: 1.0, b: 1.0), ground = (r: 1.0, g: 1.0, b: 1.0);
    for (final lift in _effectLifts.values) {
      final c = ui.Color(lift.colour);
      final f = (
        r: 1 + lift.strength * c.r,
        g: 1 + lift.strength * c.g,
        b: 1 + lift.strength * c.b
      );
      if (lift.region != WashRegion.ground) {
        sky = (r: sky.r * f.r, g: sky.g * f.g, b: sky.b * f.b);
      }
      if (lift.region != WashRegion.sky) {
        ground = (r: ground.r * f.r, g: ground.g * f.g, b: ground.b * f.b);
      }
    }
    // The stars' light on the scene (`light:star` with `starlight yes`): a cold, faint lift.
    final starlight = lights.starlight;
    if (starlight != null) {
      final c = ui.Color(starlight.colour);
      final f = (
        r: 1 + starlight.strength * c.r,
        g: 1 + starlight.strength * c.g,
        b: 1 + starlight.strength * c.b
      );
      sky = (r: sky.r * f.r, g: sky.g * f.g, b: sky.b * f.b);
      ground = (r: ground.r * f.r, g: ground.g * f.g, b: ground.b * f.b);
    }
    final lifted = _effectLifts.isNotEmpty || starlight != null;
    grade
      ..skyLift = lifted ? sky : StageGrade.noLift
      ..groundLift = lifted ? ground : StageGrade.noLift;
    _effectFlashes.removeWhere((_, f) => _clock - f.start > lightningSeconds);
    var flash = 0.0;
    for (final f in _effectFlashes.values) {
      flash += reduceMotion ? 0 : flashAt(_clock - f.start) * f.strength;
    }
    grade.flash = flash.clamp(0.0, 1.0);
  }

  /// A lightning light's brightness (0..1) at [t] seconds after it starts: two flashes, the
  /// thunder's timing (no strobe), the second weaker.
  static double flashAt(double t) =>
      ThunderRules.flashAt(t, LightStrength.strong) /
      (0.35 + 0.45 * LightStrength.strong.value);

  // --- For tests and the probe ----------------------------------------------------------------

  /// The light effects' keys now (a `side` light, the sun, the moon), by their key.
  Map<String, KeyLight> get effectKeys =>
      {for (final MapEntry(:key, :value) in _effectKeys.entries) key: value()};

  /// The light washes' lifts of the ambient, by their key.
  Map<String, ({WashRegion region, int colour, double strength})>
      get effectLifts => Map.unmodifiable(_effectLifts);

  /// The halos the light effects draw at their sources, by their key.
  Map<String, LightGlow> get effectHalos => Map.unmodifiable(_effectHalos);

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
