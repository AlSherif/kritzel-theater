// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Component;
import 'package:kritzel_theater/features/stories/stories_model.dart'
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
import '../../lighting/lighting.dart';
import '../../looks/looks.dart' show LookCatalog;
import '../../scene_look/scene_look.dart' show SceneLookLayer;
import '../../weather/weather.dart';
import 'effect_plays.dart';
import 'figure_component.dart';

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
///   ([SceneLookLayer]); `light`, `stars` (the night's stars of light), `wash` (a shadow area),
///   `particles` and `leaves`: the lighting layer ([StageLighting]); the figure moves: the
///   figure's [FigureEffectLayer]; `fire`, `dust`, `smoke`, `sparks`, `impact` and `trail`:
///   the light and the materials of plan effect-looks (`_playMaterial`);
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
    if (part.renderer == 'trail') {
      _stopKey(part.key);
      _keepLasting(part.key, plan!.id, step.effect, _trail(part, step.role));
      return wait(step.duration);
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
      _keepLasting(part.key, plan.id, step.effect, stop);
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
      case 'stars':
        keep(_stars(part, plan, step));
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
      case 'fire' || 'dust' || 'smoke' || 'sparks' || 'impact' || 'trail':
        final stop = _playMaterial(part, plan, step);
        if (stop != null) keep(stop);
    }
  }

  void _keepLasting(
          String key, EffectId id, EffectId written, void Function() stop) =>
      _lasting[key] = (id: id, written: written, stop: stop);

  // --- Fire, dust, smoke, sparks, impacts and trails (plan effect-looks, T3) ---------------------

  int _fields = 0;

  /// Plays a part of the renderers fire, dust, smoke, sparks, impact and trail: at the step's
  /// target or point, else low in the middle of the stage. Fire and sparks light the stage
  /// while they burn, a burst's flash within the audience's limit; the rig lights dust, smoke
  /// and paper. Returns the stop of a lasting one, null for a burst.
  void Function()? _playMaterial(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final steps = lighting.steps;
    final role = step.target;
    ui.Rect? figure() => role == null ? null : onStage()[role]?.stageBounds;
    final box = figure();
    final at = step.at;
    final ui.Rect place = box ??
        ui.Rect.fromCenter(
            center: at == null
                ? const ui.Offset(
                    StageGeometry.width / 2, StageGeometry.height * 0.8)
                : ui.Offset(
                    at.x * StageGeometry.width, at.y * StageGeometry.height),
            width: 120,
            height: 40);
    final size = FireSize.of(plan.settings.word('size'));
    final seed = _fields++;
    final flash = math.min(0.9, looks.limits.maxFlash);
    void Function() stopping(Component field, [String? light]) => () {
          steps.stopParticles(field);
          if (light != null) steps.endEffectWash(light);
        };

    switch (part.renderer) {
      case 'fire':
        final form = part.word('form');
        final fire = switch (form) {
          'breath' => _breath(plan, step, size, place, seed),
          'burst' => Fire.burst(
              effects, box?.center ?? place.center - const ui.Offset(0, 40),
              size: size, seed: seed),
          _ => Fire.flames(effects,
              place: role == null ? () => place : figure,
              size: size,
              figure: role != null,
              sparks: plan.settings.word('sparks') == 'on',
              smoke: plan.settings.word('smoke') == 'on',
              seed: seed),
        };
        steps.playField(fire);
        final burst = form == 'breath' || form == 'burst';
        final light = burst ? 'fire#$seed' : part.key;
        steps.fireLight(light, () => fire.isRemoved ? null : fire.glow,
            strongest: burst ? flash : 0.55 + 0.4 * part.strength);
        if (!burst) return stopping(fire, light);
        // The burst is over: its light goes with it.
        fire.removed.then((_) => steps.endEffectWash(light));
        return null;
      case 'smoke':
        final field = smokeColumn(effects, box == null ? place : _middleOf(box),
            scale: size.scale,
            strength: part.strength,
            driftDeg: step.direction,
            colours: [if (step.colour case final colour?) colour],
            follow: role == null
                ? null
                : () => switch (figure()) {
                      final now? => _middleOf(now),
                      null => null,
                    },
            seed: seed);
        steps.playField(field);
        return stopping(field);
      case 'trail':
        return role == null ? null : _trail(part, role);
      default:
        final material = part.renderer == 'impact'
            ? _materialOf(part.word('material'))
            : _materialOf(part.renderer);
        // Dust rises from the floor; an impact and sparks from the middle of who was hit.
        final from = box == null
            ? place.center
            : part.renderer == 'dust'
                ? ui.Offset(box.center.dx, box.bottom - box.height * 0.04)
                : material == EffectMaterial.dust
                    ? ui.Offset(box.center.dx, box.bottom - box.height * 0.1)
                    : box.center;
        steps.playField(materialBurst(effects, material, from,
            directionDeg: step.direction,
            strength: part.strength,
            scale: size.scale,
            colours: [if (step.colour case final colour?) colour],
            seed: seed));
        if (material == EffectMaterial.sparks) {
          steps.burstLight(from,
              strength: math.min(0.8, flash),
              seconds: (plan.length ?? step.stepDuration).inMicroseconds / 1e6);
        }
        return null;
    }
  }

  /// The upper half of a figure's [box], where smoke leaves it.
  static ui.Rect _middleOf(ui.Rect box) =>
      ui.Rect.fromLTWH(box.left, box.top, box.width, box.height * 0.7);

  static EffectMaterial _materialOf(String? word) => switch (word) {
        'dust' => EffectMaterial.dust,
        'smoke' => EffectMaterial.smoke,
        'sparks' => EffectMaterial.sparks,
        'fire' => EffectMaterial.fire,
        _ => EffectMaterial.paper,
      };

  /// A breath of fire from the target's mouth (else its head's side) toward the setting `to`:
  /// a role on stage, or left, right or up; without one along the step's direction, else the
  /// way the figure looks.
  Fire _breath(EffectPlan plan, StageEffectStep step, FireSize size,
      ui.Rect place, int seed) {
    final figure = step.target == null ? null : onStage()[step.target!];
    final word = plan.settings.word('to');
    final aimed = onStage()
        .entries
        .where((e) =>
            e.key.value.toLowerCase() == word?.toLowerCase() &&
            e.key != step.target)
        .firstOrNull
        ?.value
        .stageBounds;
    final mouth = figure?.mouthPoint;
    final rough = place.topCenter + ui.Offset(0, place.height * 0.35);
    final way = switch (word) {
      'left' => const ui.Offset(-1, 0),
      'right' => const ui.Offset(1, 0),
      'up' => const ui.Offset(0, -1),
      _ when step.direction != null =>
        ui.Offset.fromDirection(step.direction! * math.pi / 180),
      _ => ui.Offset(figure?.look == Facing.left ? -1 : 1, 0),
    };
    final towards = aimed == null ? way : aimed.center - rough;
    final from = mouth != null
        ? ui.Offset(mouth.x, mouth.y)
        : figure == null
            ? place.center
            : rough +
                ui.Offset(
                    towards.dx.sign * place.width * 0.4,
                    towards.dy.abs() > towards.dx.abs() * 2
                        ? -place.height * 0.3
                        : 0);
    // Without a role it flies half the stage, and stays in the picture.
    final reach = way.dy.abs() > 0.7 ? 380.0 : 560.0;
    final to = aimed?.center ??
        ui.Offset(
            (from.dx + way.dx * reach).clamp(30.0, StageGeometry.width - 30),
            (from.dy + way.dy * reach).clamp(30.0, StageGeometry.height - 30));
    return Fire.breath(effects,
        from: from,
        to: (to - from).distance < 60 ? from + way * 60 : to,
        size: size,
        seed: seed);
  }

  /// The trail of [part]'s material behind [role] while it moves; it ends with its stop, or by
  /// itself once the role has left the stage. Returns its stop.
  void Function() _trail(EffectPart part, RoleId role) {
    final steps = lighting.steps;
    final key = part.key;
    late final Trail trail;
    void stop() {
      steps
        ..stopParticles(trail)
        ..endEffectWash(key);
    }

    trail = Trail(effects, material: _materialOf(part.word('material')),
        figure: () {
      final figure = onStage()[role];
      return figure == null
          ? null
          : (
              box: figure.stageBounds,
              foot: ui.Offset(figure.position.x, figure.position.y)
            );
    }, onGone: () {
      if (_lasting[key]?.stop == stop) _lasting.remove(key);
      stop();
    }, seed: _fields++);
    steps.playField(trail);
    // Fire lights the stage where it burns, sparks a little.
    if (trail.material == EffectMaterial.fire ||
        trail.material == EffectMaterial.sparks) {
      steps.fireLight(key, () => trail.glow,
          strongest: trail.material == EffectMaterial.fire
              ? 0.55 + 0.4 * part.strength
              : 0.4);
    }
    return stop;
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

  /// The night's stars (`light:star`; owner, 2026-12-30): points of light in the picture's sky,
  /// by the settings `stars` (few, some, many; without it the strength picks), `shine` (faint,
  /// twinkling, shining) and `starlight` (yes: they give the scene a cold, faint light); a tint
  /// word or the step's colour colours them. They show at night only. Returns its stop.
  void Function() _stars(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final settings = plan.settings;
    final key = part.key;
    final tinted = settings.word('tint') != null || step.colour != null;
    lighting.lights.addStars(
        key,
        askedStarSky(
          number: settings.word('stars'),
          shine: settings.word('shine'),
          starlight: settings.word('starlight'),
          strength: part.strength,
          colour: tinted
              ? _lightColourOf(plan, step, const AmbientSource(LookId('sky')),
                  catalog.lightSource(sourceWordOf(plan.preset)))
              : null,
        ));
    lighting.lights.claimSky(key, SkyClaim.night, whileStars: true);
    return () {
      lighting.lights.endStars(key);
      lighting.lights.endSkyClaim(key);
    };
  }

  /// A light effect (plan light-sources-and-shapes): a light of its source's colour (its
  /// Kelvin; a tint word or `kelvin` wins), in its shape, as the rig's light:
  /// - `wash` lifts the ambient (`sky`: the sky's; else the stage's);
  /// - `glow` is a practical at its source with the source's halo;
  /// - `pool` a practical ellipse on the floor under its target;
  /// - `beam` a spot on its target (a torch's ellipse), the beam drawn only with
  ///   `beam: visible`;
  /// - `side` replaces the key while it lasts (`from` gives its side);
  /// - `patch` a window's light on the floor beside its source.
  /// `light:sun` and `light:moon` are the key itself (no body, rays or second glow); `light:lightning`
  /// flashes the whole stage twice. Without a shape: a glow on a placed source, a spot for a torch,
  /// a wash for `scene` and `sky`. It flickers by its `flicker` (else its source's) and takes a hard
  /// rim by `edge: hard`. Returns its stop.
  ///
  /// Sunshine and night exclude each other (owner, 2026-12-31): while a light of the sun lasts
  /// (`light:sun`, or a light on a sun source) the moon and the stars hide, and while one of
  /// the moon or the stars lasts the sun does ([skyClaimOf]).
  void Function() _light(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    if (_windowLight(part, plan, step) case final stop?) return stop;
    final stop = _lightOf(part, plan, step);
    final source = step.source;
    final claim = skyClaimOf(
        plan.preset ?? (source is LightSourceTarget ? source.kind.id : ''));
    if (claim == null) return stop;
    final key = part.key;
    lighting.lights.claimSky(key, claim);
    return () {
      stop();
      lighting.lights.endSkyClaim(key);
    };
  }

  /// The most shafts of light a `light:window` draws (from the biggest windows).
  static const int maxWindowShafts = StageLights.maxWindowShafts;

  /// A `light:window` on the scene's drawn windows (owner, 2026-12-31): they give light as the
  /// step asks, at any time of day: by its strength faint (under 0.35), mild or bright (from
  /// 0.8), in its tint (else warm from a house, the daylight or the moon's in a room), and with
  /// `beam: visible` a shaft of light from each of the biggest [maxWindowShafts] windows down
  /// to the floor beside it (onto the step's target, when it has one). The details `sunbeam`
  /// (golden) and `moonbeam` (silver) are presets of these; `faint` and `bright` are the
  /// writer's strength words. Null (the light plays as any
  /// other, [_lightOf]) for a light with a shape, on a role, a point or another source, and in
  /// a picture without drawn windows. A step that names one window (`lightsource:window 2`)
  /// lights only that one.
  void Function()? _windowLight(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    if (!plan.id.startsWith(const EffectId('light:window'))) return null;
    final settings = plan.settings;
    if (settings.word('shape') != null) return null;
    final source = step.source;
    final lights = lighting.lights;
    final shaft = settings.word('beam') == 'visible';
    // A light on a role or at a point plays there as any other; a shaft may aim at a role.
    final onWindows = switch (source) {
      null => _pointArea(step) == null && (step.target == null || shaft),
      AmbientSource() => true,
      LightSourceTarget(:final kind) => kind.id == 'window',
      _ => false,
    };
    final named = source is LightSourceTarget ? source : null;
    if (!onWindows ||
        (named == null
            ? lights.windowBoxes.isEmpty
            : lights.windowBoxOf(named) == null)) {
      return null;
    }
    final key = part.key;
    final steps = lighting.steps;
    final tinted = settings.word('tint') != null ||
        settings.number('kelvin') != null ||
        step.colour != null;
    final look = catalog.lightSource('window');
    final colour = tinted
        ? _lightColourOf(
            plan, step, source ?? const AmbientSource(LookId('scene')), look)
        : null;
    lights.askWindows(key,
        askedWindowLight(strength: part.strength, shaft: shaft, colour: colour),
        only: named);
    final beams = <String>[];
    if (shaft) {
      final count = named != null
          ? 1
          : math.min(maxWindowShafts, lights.windowBoxes.length);
      final hard = settings.word('edge') == 'hard';
      // Where the shaft [i] comes from and lands now: its window (the picture may pan), by
      // the windows' one rule ([StageLights.windowShaft]), or onto the step's target. Its
      // window gives no shaft of its own meanwhile (StageLights.windowBeams).
      ({ui.Offset origin, ui.Rect target, double width})? place(int i) {
        final ui.Rect? box;
        if (named != null) {
          box = lights.windowBoxOf(named);
        } else {
          final boxes = lights.windowBoxes;
          box = i < boxes.length ? boxes[i] : null;
        }
        if (box == null) return null;
        final aimed =
            step.target == null ? null : onStage()[step.target!]?.stageBounds;
        return StageLights.windowShaft(box, onto: aimed);
      }

      for (var i = 0; i < count; i++) {
        final at = place(i);
        if (at == null) continue;
        final beam = DirectedLight(
          origin: at.origin,
          target: at.target,
          colour: colour ?? lights.windowShaftColour,
          spreadDeg: 18,
          strength: _lightStrength(part.strength),
          reduceMotion: effects.reduceMotion,
          hardEdge: hard,
          originWidth: at.width,
          seed: i,
          priority: -1,
        );
        final beamKey = '$key#shaft$i';
        beams.add(beamKey);
        // It gives no practical of its own (the windows' patches do): the callback only
        // keeps the shaft on its window.
        steps.effectLight(beamKey, at: () {
          if (place(i) case final now?) {
            beam
              ..origin = now.origin
              ..target = now.target
              ..originWidth = now.width;
          }
          return null;
        }, beam: beam);
      }
    }
    return () {
      lights.endWindows(key);
      for (final k in beams) {
        steps.endEffectWash(k);
      }
    };
  }

  void Function() _lightOf(
      EffectPart part, EffectPlan plan, StageEffectStep step) {
    final source = step.source ?? const AmbientSource(LookId('scene'));
    final box = switch (source) {
      AmbientSource() => null,
      _ => lighting.lights.boundsOf(source),
    };
    final settings = plan.settings;
    final key = part.key;
    final steps = lighting.steps;
    final word = sourceWordOf(plan.preset ??
        (source is LightSourceTarget ? 'light:${source.kind.id}' : null));
    final look = catalog.lightSource(word);
    final colour = _lightColourOf(plan, step, source, look);
    final sky = source is AmbientSource && source.id.id == 'sky';
    final hard = settings.word('edge') == 'hard';
    final flickerWord = settings.word('flicker');
    final flicker = flickerWord == null
        ? look.flicker
        : switch (LightFlicker.of(flickerWord)) {
            LightFlicker.none => SourceFlicker.none,
            LightFlicker.soft => SourceFlicker.soft,
            _ => SourceFlicker.normal,
          };
    final seed = key.hashCode & 0xff;
    double flickerNow() => effects.reduceMotion
        ? 1
        : LightSourceLook(colour: 0, flicker: flicker)
            .flickerAt(steps.clock, seed: seed);
    final strength =
        (look.strength * (0.55 + 0.6 * part.strength)).clamp(0.0, 1.0);
    final from = settings.word('from');

    // The sun and the moon are the key (Decision 10); lightning flashes the stage.
    if (plan.id.startsWith(const EffectId('light:sun')) ||
        plan.id.startsWith(const EffectId('light:moon')) ||
        settings.word('shape') == 'side') {
      final moon = plan.id.startsWith(const EffectId('light:moon'));
      // Only a `side` light keeps the night's moon; the sun is never the moon (code review).
      final sun = plan.id.startsWith(const EffectId('light:sun'));
      final shining = 0.35 + 0.6 * part.strength;
      final arc = _arcFrom(from);
      steps.effectKey(key, () {
        final now = looks.grade.rig.key;
        return KeyLight(
          colour: colour,
          strength: math.max(now.strength, shining) * flickerNow(),
          arc: arc ?? (now.strength > 0 ? now.arc : 60),
          moon: moon || (!sun && now.moon && arc == null),
        );
      });
      return () => steps.endEffectWash(key);
    }
    if (plan.id.startsWith(const EffectId('light:lightning'))) {
      // By the step's strength and, like the thunder's flash, within the audience's limit.
      steps.effectFlash(
          key,
          math
              .min(look.strength * (0.55 + 0.6 * part.strength),
                  looks.limits.maxFlash)
              .clamp(0.0, 1.0));
      return () => steps.endEffectWash(key);
    }

    final aimed =
        step.target == null ? null : onStage()[step.target!]?.stageBounds;
    final point = _pointArea(step);
    // A light without a source but at a point or around a role glows there (as a v5 light
    // did); `scene` and `sky` wash; a torch is a spot.
    final placed = box != null ||
        (step.source == null && (aimed != null || point != null));
    final shape = settings.word('shape') ??
        (!placed
            ? 'wash'
            : look.spot
                ? 'beam'
                : 'glow');
    if (shape == 'wash') {
      steps.effectLift(key,
          region: sky ? WashRegion.sky : WashRegion.stage,
          colour: colour,
          strength: 0.15 + 0.35 * part.strength);
      return () => steps.endEffectWash(key);
    }

    const w = StageGeometry.width, h = StageGeometry.height;
    final radius = settings.number('radius');
    final owner = source is RoleTarget ? source.role.value : null;
    // Where it lies now: its source (a role walking, a pan), else its target or point, else low
    // in the middle of the stage.
    ui.Rect where() =>
        (step.source == null ? null : lighting.lights.boundsOf(step.source!)) ??
        (step.target == null ? null : onStage()[step.target!]?.stageBounds) ??
        box ??
        aimed ??
        point ??
        ui.Rect.fromCenter(
            center: const ui.Offset(w / 2, h * 0.7), width: 360, height: 360);
    final at = where();
    final castFrom = box != null || (step.source == null && point != null);

    switch (shape) {
      case 'beam':
        final spot = look.spot ? look : catalog.lightSource('torch');
        final scale = radius == null ? 1.0 : radius / spot.radius;
        DirectedLight? beam;
        ui.Rect target() =>
            (step.target == null
                ? null
                : onStage()[step.target!]?.stageBounds) ??
            point ??
            where();
        if (settings.word('beam') == 'visible') {
          final origin =
              box?.center ?? ui.Offset((aimed ?? point)?.center.dx ?? w / 2, 0);
          beam = DirectedLight(
            origin: origin,
            target: target(),
            colour: colour,
            strength: _lightStrength(part.strength),
            reduceMotion: effects.reduceMotion,
            flicker: flickerWord == null
                ? LightFlicker.none
                : LightFlicker.of(flickerWord),
            hardEdge: hard,
            priority: -1,
          );
        }
        steps.effectLight(key, at: () {
          final t = target();
          return (
            name: key,
            practical: Practical(
              x: t.center.dx / w,
              y: t.center.dy / h,
              rx: spot.radius * scale,
              ry: spot.radiusY * scale,
              colour: colour,
              strength: strength * flickerNow(),
              inner: hard ? 0.7 : spot.inner,
            ),
          );
        },
            beam: beam,
            cast: box == null
                ? null
                : () => castLight(CastLightKind.point,
                    x: box.center.dx,
                    y: box.center.dy,
                    strength: strength * flickerNow(),
                    reach: spot.radiusY * scale * h * 2 * practicalCastReach,
                    owner: owner));
      case 'pool' || 'patch':
        final patch = shape == 'patch';
        final window = catalog.lightSource('window');
        steps.effectLight(key, at: () {
          final b = where();
          final rx = radius ??
              (patch ? window.radius : math.max(0.18, b.width / h * 0.8));
          final ry = patch ? rx * window.radiusY / window.radius : rx * 0.35;
          // A pool lies under its target; a patch on the floor beside its window.
          final cx = patch
              ? (b.center.dx < w / 2
                  ? b.right + rx * h * 0.6
                  : b.left - rx * h * 0.6)
              : b.center.dx;
          final cy = patch
              ? math.min(h * 0.92, math.max(b.bottom, h * 0.72))
              : math.min(h * 0.95, b.bottom - ry * h * 0.3);
          return (
            name: key,
            practical: Practical(
              x: cx.clamp(0.0, w) / w,
              y: cy / h,
              rx: rx,
              ry: ry,
              colour: colour,
              strength: strength * flickerNow(),
              inner: patch ? window.inner : (hard ? 0.7 : look.inner),
            ),
          );
        });
      default: // 'glow'
        final r = radius ?? look.drawnRadius(at.longestSide / h);
        final halo = box == null ? null : _halo(box, colour, part.strength);
        steps.effectLight(key, at: () {
          final b = where();
          // The halo follows its source too (a role walking; code review).
          halo?.box = b;
          return (
            name: key,
            practical: Practical(
              x: b.center.dx / w,
              y: b.center.dy / h,
              rx: r,
              ry: r * look.radiusY / look.radius,
              colour: colour,
              strength: strength * flickerNow(),
              inner: hard ? 0.7 : look.inner,
            ),
          );
        },
            halo: halo,
            cast: castFrom
                ? () {
                    final b = where();
                    return castLight(CastLightKind.point,
                        x: b.center.dx,
                        y: b.center.dy,
                        strength: strength * flickerNow(),
                        reach: r * h * practicalCastReach,
                        owner: owner);
                  }
                : null);
    }
    return () => steps.endEffectWash(key);
  }

  /// How far a practical casts shadows, in its radius (where its light ends, not a pool's
  /// core as the shadows' reachPerRadius counts).
  static const double practicalCastReach = 2;

  /// The key's arc a `from` word names (left 25°, right 155°, above 90°); null: none.
  static double? _arcFrom(String? from) => switch (from) {
        'left' || 'links' => 25,
        'right' || 'rechts' => 155,
        'above' || 'oben' || 'overhead' => 90,
        _ => null,
      };

  /// A light glow's halo around a placed source (screen blend capped at 0.6, the source's
  /// colour).
  LightGlow _halo(ui.Rect box, int colour, double strength) => LightGlow(
        look: GlowLook(
          kind: LightSourceKind.lamp,
          colour: colour,
          reach: 0.9,
          core: 0.35,
          strength: math.min(0.6, 0.3 + 0.4 * strength),
        ),
        box: box,
        reduceMotion: effects.reduceMotion,
      );

  /// A light's colour (ARGB): the step's own (a v5 light, migrated) unless the writer named a
  /// tint, else a tint word, a glow tag, `kelvin`, the source's Kelvin or the scene's rules.
  int _lightColourOf(EffectPlan plan, StageEffectStep step, LightTarget source,
      LightSourceLook look) {
    final settings = plan.settings;
    final tintWord = settings.word('tint');
    if (step.colour != null && tintWord == null) return step.colour!;
    final scene = looks.sceneLook;
    final words = _sourceLight(source);
    final c = lightColourOf(
        catalog.tintRules,
        (
          glow: words?.colour,
          preset: plan.preset,
          mood: looks.moodLook.id,
          weather: scene.weather.id,
          time: scene.time.id,
          source: _sourceName(source),
        ),
        tint: tintWord,
        kelvin: settings.number('kelvin'),
        sources: catalog.lightSources);
    if (c.colour case final colour?) return colour;
    final colours = _coloursOfTint(c.tint);
    return colours.isEmpty ? look.colour : colours.first;
  }

  static String _sourceName(LightTarget? source) => switch (source) {
        AmbientSource(:final id) => id.id,
        LightSourceTarget(:final kind) => kind.id,
        RoleTarget() => 'role',
        FigureTarget() => 'figure',
        PointTarget() || null => 'scene',
      };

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
        source: _sourceName(source),
      ));
    }
    return _coloursOfTint(tint);
  }

  /// The glow colours of the tint word [tint] (none for null).
  List<int> _coloursOfTint(String? tint) {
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
