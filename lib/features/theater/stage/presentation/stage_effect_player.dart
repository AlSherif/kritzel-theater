// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:kritzel_theater/features/stories/stories.dart'
    show
        AmbientSource,
        EffectId,
        Facing,
        FigureEffectStep,
        FigureTarget,
        LightSourceTarget,
        LightTarget,
        LookId,
        LookStep,
        PointTarget,
        RoleId,
        RoleTarget,
        StageEffectEnd,
        StageEffectStep,
        StageSide,
        TimelineStep;

import '../../effects/effects.dart';
import '../../looks/looks.dart' show LookCatalog;
import '../domain/theater_images.dart' show LightWords;
import 'effect_plays.dart';
import 'figure_component.dart';
import 'scene_look_layer.dart';
import 'stage_lighting.dart';
import 'stage_shadows.dart';

/// One lasting part playing: the effect that started it (as resolved and as written) and how
/// it stops.
typedef _Lasting = ({EffectId id, EffectId written, void Function() stop});

/// Plays the stage and figure effect steps of format v6 (plan effects-round-2, T8; ADR-0030):
/// each step is resolved with the script's resolver over the theater's definitions
/// ([planStageEffect]) and its renderer parts play with the step's strength, place, direction,
/// length, colour, target and settings:
///
/// - `sparkle`, `wind`: the stage effects ([StageEffects]); `clouds`, `rain`, `snow`, `hail`,
///   `fog`, `thunder`, `rainbow` and `timeChange` (a change of light): the scene looks
///   ([SceneLookLayer]); `light`, `wash` (a shadow area), `particles` and `leaves`: the
///   lighting layer ([StageLighting]); the figure moves: the figure's [FigureEffectLayer];
/// - a new lasting part replaces the one playing under its key (one stream per weather kind,
///   one light effect, one change of light, a shadow area per place, at most three);
/// - an end ends the parts of the effect it names (and of its deeper ids), of its category, or
///   every one; a steady state (`time:evening`, `dark:room`) plays as its look step;
/// - a light without a tint takes it from the tint rules ([tintOf]).
///
/// `TheaterGame` hands the steps over and keeps nothing of them.
final class StageEffectPlayer {
  StageEffectPlayer({
    required this.effects,
    required this.looks,
    required this.lighting,
    required this.onStage,
    required this.colours,
    required this.mood,
    required this.wait,
    required this.leave,
    this.sceneSteps = _noSteps,
  });

  static List<TimelineStep> _noSteps() => const [];

  /// The scene's steps (a looming shadow of a role off stage stands on the side it enters
  /// from).
  final List<TimelineStep> Function() sceneSteps;

  final StageEffects effects;
  final SceneLookLayer looks;
  final StageLighting lighting;

  /// The roles on stage now.
  final Map<RoleId, FigureComponent> Function() onStage;

  /// The scene drawing's main colours.
  final List<DrawingColour> Function() colours;
  final EffectMood mood;

  /// Waits on the stage clock.
  final Future<void> Function(Duration) wait;

  /// Lets a role drift out over the top (`figure:float:away`); it is off stage after.
  final Future<void> Function(RoleId role, Duration duration) leave;

  LookCatalog catalog = LookCatalog.empty();
  EffectStyle style = EffectStyle.paper;

  /// The lasting parts playing, by the key of what they replace.
  final Map<String, _Lasting> _lasting = {};

  /// The most shadow areas at once.
  static const maxShadowAreas = 3;

  /// The lasting parts' keys playing now (for tests and the probe).
  Set<String> get playing => _lasting.keys.toSet();

  /// Plays the stage effect [step]; completes after its step time on the stage clock.
  Future<void> play(StageEffectStep step) {
    final plan = planStageEffect(step, catalog);
    final target = step.target;
    final around = target == null ? null : onStage()[target];
    // A shadow effect may name a role off stage (plan shadows, Decision 4); any other effect on
    // a role that isn't there waits its length.
    if (plan == null ||
        (target != null &&
            around == null &&
            !StageEffectStep.mayTargetOffStage(step.effect))) {
      return wait(step.stepDuration);
    }
    if (plan.state case final time?) {
      // A steady state written as an effect plays as its look step (Behaviour that binds).
      return looks.play(LookStep(time: time), wait: wait);
    }
    final area = around?.stageBounds.inflate(40);
    for (final part in plan.parts) {
      _playPart(part, plan, step, area);
    }
    final burst = !plan.lasting && step.duration == null && plan.length != null;
    return wait(burst ? plan.length! : step.stepDuration);
  }

  /// Ends what [end] names.
  void end(StageEffectEnd end) {
    if (end.effect == null && end.category == null) {
      for (final lasting in _lasting.values) {
        lasting.stop();
      }
      _lasting.clear();
      for (final kind in effects.playing) {
        effects.stop(kind);
      }
      looks.endAll();
      return;
    }
    // An end of an effect also ends what plays under its parts' keys ("the rain stops" ends a
    // storm's rain).
    final keys = <String>{};
    final named = <EffectKind>{};
    if (end.effect case final id?) {
      final plan = planStageEffect(StageEffectStep(id), catalog);
      for (final p in plan?.parts ?? const <EffectPart>[]) {
        // `shadow:cast` and `shadow:none` share their key (one replaces the other); an end of
        // one ends it by its id only, never the other.
        if (p.renderer != 'castShadow') keys.add(p.key);
        if (_streamKindOf(p.renderer) case final kind?) named.add(kind);
      }
    } else if (end.category == 'weather') {
      named.addAll(const {
        EffectKind.clouds,
        EffectKind.rain,
        EffectKind.snow,
        EffectKind.wind
      });
    }
    final ended = [
      for (final MapEntry(:key, :value) in _lasting.entries)
        if (end.ends(value.id) || end.ends(value.written) || keys.contains(key))
          key,
    ];
    final byStep = {
      for (final key in ended)
        if (_streamKindOf(key) case final kind?) kind
    };
    for (final key in ended) {
      _lasting.remove(key)!.stop();
    }
    // A stream only the scene's weather plays stops too, as the writer said.
    for (final kind in named.difference(byStep)) {
      if (effects.playing.contains(kind)) effects.stop(kind);
    }
  }

  /// The stage effect kind of a weather stream renderer (or key); null for another.
  static EffectKind? _streamKindOf(String renderer) => switch (renderer) {
        'clouds' => EffectKind.clouds,
        'rain' || 'hail' => EffectKind.rain,
        'snow' => EffectKind.snow,
        'wind' => EffectKind.wind,
        _ => null,
      };

  /// A new scene began: the last one's effects end (the stage has stopped their components and
  /// started the new look; what is left, such as a storm's timers, stops here).
  void endScene() {
    for (final lasting in _lasting.values) {
      lasting.stop();
    }
    _lasting.clear();
  }

  /// Plays the figure effect [step] on [figure] (rest: back from a kept pose).
  Future<void> figure(FigureComponent figure, FigureEffectStep step) {
    final plan = planFigureEffect(step, catalog);
    final part = plan?.parts.firstOrNull;
    if (part == null) return wait(step.duration);
    if (part.renderer == 'rest') return figure.rest(step.duration);
    if (part.renderer == 'float' && part.params['away'] == true) {
      return leave(step.role, step.duration);
    }
    final kind = EffectKind.values
        .where((k) => k.isFigure && k.name == part.renderer)
        .firstOrNull;
    if (kind == null) return wait(step.duration);
    final side = step.direction ??
        switch (plan!.place) {
          'left' => StageSide.left,
          'right' => StageSide.right,
          _ => null,
        } ??
        switch (figure.look) {
          Facing.left => StageSide.left,
          _ => StageSide.right,
        };
    return figure.effect(EffectLook(
      kind: kind,
      intensity: part.strength,
      mood: mood,
      style: style,
      duration: step.duration,
      // The step's duration is exact: undo the mood's pace.
      speed: 1 / mood.speed,
      directionDeg: side == StageSide.left ? 180 : 0,
    ));
  }

  /// A sparkle over [area] for [duration] (a transform's look).
  void sparkle(ui.Rect area, Duration duration) => effects.play(
      EffectLook(
          kind: EffectKind.sparkle,
          palette: effectPalette(EffectKind.sparkle, colours(), mood: mood),
          mood: mood,
          style: style,
          duration: duration),
      area: area);

  // --- The parts --------------------------------------------------------------------------------

  void _playPart(
      EffectPart part, EffectPlan plan, StageEffectStep step, ui.Rect? area) {
    if (part.renderer == 'timeChange' && part.word('to') == 'back') {
      // `lights-on` ends the change of light itself, at its own pace.
      _lasting.remove(part.key);
      for (final sky in const [EffectKind.night, EffectKind.day]) {
        if (effects.playing.contains(sky)) effects.stop(sky);
      }
      looks.endTime(seconds: _seconds(plan));
      return;
    }
    // A new lasting part replaces the one playing under its key (stopped before it plays).
    if (plan.lasting) _stopKey(part.key);
    void keep(void Function() stop) {
      if (!plan.lasting) return;
      _lasting[part.key] = (id: plan.id, written: step.effect, stop: stop);
      // A lasting effect with a length ends that long after it starts, unless something
      // replaced or ended it before (code review: lights, shadows and fog kept on). A change
      // of light's length is how long the change takes: it stays.
      if (step.duration case final length? when part.renderer != 'timeChange') {
        wait(length).then((_) {
          if (identical(_lasting[part.key]?.stop, stop)) _stopKey(part.key);
        });
      }
    }

    EffectLook look(EffectKind kind, {List<int> tint = const []}) {
      final at = step.at;
      return EffectLook(
        kind: kind,
        intensity: part.strength,
        palette: [
          if (step.colour case final colour?) colour,
          ...tint,
          ...effectPalette(kind, colours(), mood: mood),
        ],
        mood: mood,
        style: style,
        duration: plan.lasting ? step.duration : plan.length ?? step.duration,
        directionDeg: step.direction,
        at: at == null ? null : (x: at.x, y: at.y),
      );
    }

    switch (part.renderer) {
      case 'sparkle':
        effects.play(look(EffectKind.sparkle, tint: _tintColours(plan)),
            area: area ?? _pointArea(step));
      case 'wind':
        effects.play(look(EffectKind.wind));
        keep(() => effects.stop(EffectKind.wind));
      case 'clouds' || 'rain' || 'snow' || 'hail':
        final kind = switch (part.renderer) {
          'clouds' => EffectKind.clouds,
          'snow' => EffectKind.snow,
          _ => EffectKind.rain,
        };
        looks.playStream(kind, part.variant, look(kind),
            area: area, hail: part.renderer == 'hail');
        keep(() {
          effects.stop(kind);
          looks.endStreams({kind});
        });
      case 'fog':
        looks.fog(part.strength);
        keep(looks.endFog);
      case 'thunder':
        // A lasting effect with thunder (a thunderstorm) flashes now and then until it ends.
        if (plan.lasting) {
          keep(looks.storm(part.variant, part.strength));
        } else {
          looks.thunder(part.variant, part.strength);
        }
      case 'rainbow':
        looks.rainbow(part.variant, part.strength);
        keep(looks.endRainbow);
      case 'timeChange':
        keep(_changeTime(part, plan, step));
      case 'light':
        keep(_light(part, plan, step));
      case 'wash':
        keep(_shade(part, plan, step));
      case 'castShadow':
        keep(_castShadow(part, plan, step));
      case 'loomingShadow':
        keep(_loom(part, plan, step));
      case 'passingShadow':
        _pass(part, plan, step);
      case 'particles' || 'leaves':
        final preset = part.word('preset') ??
            (part.renderer == 'leaves' ? 'particles.fallingLeaves' : null);
        if (preset == null) return;
        final tint = _tintColours(plan);
        final particles = lighting.steps.presetParticles(preset,
            at: area?.center ?? _pointArea(step)?.center,
            colours: tint.isEmpty ? null : tint);
        if (particles != null) {
          keep(() => lighting.steps.stopParticles(particles));
        }
    }
  }

  /// How long a change of light takes (its length, else 2 s).
  static double _seconds(EffectPlan plan) =>
      (plan.length ?? const Duration(seconds: 2)).inMicroseconds / 1e6;

  void _stopKey(String key) => _lasting.remove(key)?.stop();

  /// A change of light: the time path of [part] over the plan's length. Returns its stop.
  void Function() _changeTime(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final seconds = _seconds(plan);
    final to = part.word('to');
    if (to == null) return () {};
    final time = LookId(to);
    // The night's and the day's sky cut-outs (the moon and the stars, the sun) come with them.
    final sky = switch (to) {
      'night' => EffectKind.night,
      'day' => EffectKind.day,
      _ => null,
    };
    if (!looks.hasTime(time)) {
      // No definition of that time (the empty catalog): the effect keeps its own light.
      if (sky == null) return () {};
      effects.play(EffectLook(
          kind: sky,
          intensity: part.strength,
          palette: effectPalette(sky, colours(), mood: mood),
          mood: mood,
          style: style));
      return () {
        effects.stop(sky);
        looks.endTime();
      };
    }
    if (sky != null) {
      effects.play(
          EffectLook(
              kind: sky,
              intensity: part.strength,
              palette: effectPalette(sky, colours(), mood: mood),
              mood: mood,
              style: style),
          light: false);
    }
    final via = part.word('via');
    looks.changeTime(time,
        via: via == null ? null : LookId(via), seconds: seconds);
    return () {
      if (sky != null) effects.stop(sky);
      looks.endTime();
    };
  }

  /// A light effect (plan effects-round-2, Outcome 3): a light of its tint, adding light and
  /// never darkening, in its shape: `wash` all over (`sky`: from above), `glow` around its
  /// source, `pool` a lit circle, `beam` from its source to the step's target. Without a shape: a
  /// glow on a placed source (with a pool when the stage is dark), a wash for `scene` and `sky`.
  /// It flickers by its `flicker` and takes a hard rim by `edge: hard`. Returns its stop.
  void Function() _light(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final source = step.source ?? const AmbientSource(LookId('scene'));
    final box = switch (source) {
      AmbientSource() => null,
      _ => lighting.lights.boundsOf(source),
    };
    final settings = plan.settings;
    // The step's own colour (a v5 light, migrated) unless the writer named a tint.
    final tint = step.colour != null && settings.word('tint') == null
        ? [step.colour!]
        : _tintColours(plan, source: source);
    final colours = tint.length == 1 ? [tint.first, tint.first] : tint;
    final dark = looks.look.night;
    final sky = source is AmbientSource && source.id.id == 'sky';
    final flicker = LightFlicker.of(settings.word('flicker'));
    final hard = settings.word('edge') == 'hard';
    final aimed =
        step.target == null ? null : onStage()[step.target!]?.stageBounds;
    final point = _pointArea(step);
    // A light without a source but at a point or around a role glows there (as a v5 light
    // did); `scene` and `sky` wash.
    final placed = box != null ||
        (step.source == null && (aimed != null || point != null));
    final shape = settings.word('shape') ?? (placed ? 'glow' : 'wash');
    final key = part.key;
    if (shape == 'beam') {
      final from = box?.center ??
          ui.Offset((aimed ?? point)?.center.dx ?? StageGeometry.width / 2, 0);
      final to = aimed ??
          point ??
          ui.Rect.fromCenter(
              center: ui.Offset(from.dx, StageGeometry.height * 0.8),
              width: 200,
              height: 200);
      final beam = DirectedLight(
        origin: from,
        target: to,
        colour: colours.first,
        strength: _lightStrength(part.strength),
        style: style,
        reduceMotion: effects.reduceMotion,
        flicker: flicker,
        hardEdge: hard,
        priority: -1,
      );
      lighting.steps.effectBeam(key, beam,
          pool: () => (
                at: ui.Offset(beam.target.center.dx,
                    beam.target.bottom - beam.target.height * 0.15),
                radius: beam.target.height * 0.8,
                strength: (0.3 + 0.6 * part.strength) * beam.flickerLevel,
              ));
      return () => lighting.steps.endEffectWash(key);
    }
    // Where a glow or a pool lies: around its source, else its target or point, else low in the
    // middle of the stage.
    final at = box ??
        aimed ??
        point ??
        ui.Rect.fromCenter(
            center: const ui.Offset(
                StageGeometry.width / 2, StageGeometry.height * 0.7),
            width: 360,
            height: 360);
    final region = switch (shape) {
      'wash' => sky ? WashRegion.sky : WashRegion.stage,
      _ => WashRegion.target,
    };
    final reach = shape == 'pool' ? 1.8 : 1.2;
    final spec = ColourWashSpec(
      colours: colours,
      region: region,
      blend: WashBlend.glow,
      strength: 0.15 + 0.35 * part.strength,
      target: region == WashRegion.target
          ? (
              x: at.center.dx / StageGeometry.width,
              y: at.center.dy / StageGeometry.height
            )
          : null,
      radius: region == WashRegion.target
          ? (at.longestSide / StageGeometry.height * reach).clamp(0.12, 0.8)
          : 0.3,
    );
    // A pool keeps the dark lit where the light falls (a glow on a placed source in the dark
    // too); a wash lights everything a little and keeps no pool.
    final pools = shape == 'pool' || (shape == 'glow' && dark);
    // What it casts shadows from (plan shadows): a placed source (or a point) as a point
    // light reaching its pool or glow radius × 2.5, a sun from `scene` or `sky` as the mild
    // level's sun.
    final castRadius = shape == 'pool'
        ? at.longestSide * reach * 0.6
        : spec.radius * StageGeometry.height;
    final castFrom = box != null || (step.source == null && point != null);
    final owner = source is RoleTarget ? source.role.value : null;
    late final ColourWash wash;
    CastLight Function()? cast;
    if (castFrom) {
      cast = () {
        final now = (step.source == null
                ? null
                : lighting.lights.boundsOf(step.source!)) ??
            at;
        return castLight(CastLightKind.point,
            x: now.center.dx,
            y: now.center.dy,
            strength: (0.3 + 0.6 * part.strength) * wash.flickerLevel,
            reach: castRadius * ShadowTuning.reachPerRadius,
            owner: owner);
      };
    } else if (source is AmbientSource &&
        plan.id.startsWith(const EffectId('light:sun'))) {
      cast = () => castLight(CastLightKind.sun,
          strength: ShadowTuning.visibleSunStrength);
    }
    wash = lighting.steps.effectWash(key, spec,
        cast: cast,
        flicker: flicker,
        hardEdge: hard,
        pool: pools
            ? () => (
                  at: at.center,
                  radius: at.longestSide * reach * 0.6,
                  strength: (0.3 + 0.6 * part.strength) * wash.flickerLevel,
                )
            : null);
    return () => lighting.steps.endEffectWash(key);
  }

  static LightStrength _lightStrength(double strength) => strength < 0.45
      ? LightStrength.soft
      : strength < 0.8
          ? LightStrength.normal
          : LightStrength.strong;

  /// A shadow area: a darkened soft area around the target, at the point or over a region.
  /// Returns its stop.
  void Function() _shade(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final target = step.target;
    final box = target == null ? null : onStage()[target]?.stageBounds;
    final at = step.at;
    final region = switch (plan.settings.word('region')) {
      'sky' => WashRegion.sky,
      'stage' => WashRegion.stage,
      _ when box != null || at != null => WashRegion.target,
      _ => WashRegion.ground,
    };
    final centre = box?.center ??
        (at == null
            ? null
            : ui.Offset(
                at.x * StageGeometry.width, at.y * StageGeometry.height));
    final spec = ColourWashSpec(
      colours: const [0xFF2A2433, 0xFF3A3346],
      region: region,
      blend: WashBlend.shade,
      // Soft 0.15, normal 0.3, strong 0.45 (Behaviour that binds).
      strength: part.strength < 0.45
          ? 0.15
          : part.strength < 0.8
              ? 0.3
              : 0.45,
      target: centre == null
          ? null
          : (
              x: centre.dx / StageGeometry.width,
              y: centre.dy / StageGeometry.height
            ),
      radius: box == null
          ? 0.3
          : (box.longestSide / StageGeometry.height).clamp(0.12, 0.8),
    );
    // At most three shadow areas: a fourth ends the oldest.
    final shades = [
      for (final key in _lasting.keys)
        if (key.startsWith('shadow:area@') && key != part.key) key
    ];
    if (shades.length >= maxShadowAreas) _stopKey(shades.first);
    final key = part.key;
    lighting.steps.effectWash(key, spec);
    return () => lighting.steps.endEffectWash(key);
  }

  /// `shadow:cast` (forced cast shadows on the step's target or every figure, from its placed
  /// source, else a contact shadow) or `shadow:none` (a part with `off`). Returns its stop.
  void Function() _castShadow(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    if (part.params['off'] == true) {
      return lighting.shadows.suppress(step.target);
    }
    return lighting.shadows.force(step.target,
        source: step.source,
        length: switch (plan.settings.word('length')) {
          'short' => ShadowLength.short,
          'long' => ShadowLength.long,
          _ => ShadowLength.normal,
        },
        hard: plan.settings.word('edge') == 'hard');
  }

  /// A looming or passing shadow's alpha by its strength: soft 0.3, normal 0.45, strong 0.6.
  static double _shadowAlpha(double strength) => strength < 0.45
      ? 0.3
      : strength < 0.8
          ? 0.45
          : 0.6;

  /// `shadow:looming`: the target role's big silhouette (on stage or not; without one a
  /// shape) on the backdrop. Returns its stop.
  void Function() _loom(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final role = step.target;
    final at = step.at;
    return lighting.shadows.loom(role,
        shape: plan.settings.word('shape'),
        size: plan.settings.word('size') == 'huge'
            ? ShadowTuning.loomHuge
            : ShadowTuning.loomBig,
        alpha: _shadowAlpha(part.strength),
        atX: at == null ? null : at.x * StageGeometry.width,
        atY: at == null ? null : at.y * StageGeometry.height,
        enterFrom:
            role == null ? null : StageShadows.enterSideOf(role, sceneSteps()));
  }

  /// `shadow:passing`: a shape or the target role's silhouette sweeping across, the way the
  /// step's direction goes (the writer's side is where it comes from: the mapper turns "right"
  /// into 180°), else from the definition's place (default from the left), over its length.
  void _pass(EffectPart part, EffectPlan plan, StageEffectStep step) {
    final direction = step.direction;
    final fromLeft = direction != null
        ? math.cos(direction * math.pi / 180) >= 0
        : plan.place != 'right';
    final length =
        step.duration ?? plan.length ?? const Duration(milliseconds: 2500);
    lighting.shadows.pass(step.target,
        shape: plan.settings.word('shape'),
        height: plan.settings.word('height'),
        fromLeft: fromLeft,
        seconds: length.inMicroseconds / 1e6,
        alpha: _shadowAlpha(part.strength));
  }

  /// The colours of the plan's tint: its `tint` setting, else (for a light) the tint rules'.
  List<int> _tintColours(EffectPlan plan, {LightTarget? source}) {
    var tint = plan.settings.word('tint');
    if (tint == null && plan.id.category == 'light') {
      final scene = looks.sceneLook;
      final words = source == null ? null : _sourceLight(source);
      tint = tintOf(catalog.tintRules, (
        glow: words?.colour,
        preset: plan.preset,
        mood: looks.moodLook.id,
        weather: scene.weather.id,
        time: scene.time.id,
        source: switch (source) {
          AmbientSource(:final id) => id.id,
          LightSourceTarget(:final kind) => kind.id,
          RoleTarget() => 'role',
          FigureTarget() => 'figure',
          PointTarget() || null => 'scene',
        },
      ));
    }
    if (tint == null) return const [];
    final variant = catalog.variant('glow', 'glow.${glowWordOfTint(tint)}');
    if (variant == null) return _fallbackTint[glowWordOfTint(tint)] ?? const [];
    return catalog.glowOf(variant).colours;
  }

  /// The light words of a placed [source] (its glow colour); null for a virtual one.
  LightWords? _sourceLight(LightTarget source) => switch (source) {
        RoleTarget(:final role) => lighting.lights.roleLight(role),
        LightSourceTarget() ||
        FigureTarget() =>
          lighting.lights.sourceLight(source),
        _ => null,
      };

  /// A sparkle's area at the step's point (null: none given).
  ui.Rect? _pointArea(StageEffectStep step) {
    final at = step.at;
    if (at == null) return null;
    return ui.Rect.fromCenter(
        center:
            ui.Offset(at.x * StageGeometry.width, at.y * StageGeometry.height),
        width: 240,
        height: 240);
  }

  /// Tints without the definitions (the empty catalog).
  static const _fallbackTint = {
    'warm': [0xFFFFD36B],
    'cold': [0xFFCFE2FF],
    'white': [0xFFFFFFFF],
    'red': [0xFFFF6B5A],
  };
}
