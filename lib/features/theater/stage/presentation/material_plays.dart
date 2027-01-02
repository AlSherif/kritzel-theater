// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Component;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show Facing, RoleId;

import '../../effects/effects.dart';
import '../../lighting/lighting.dart';
import '../../weather/weather.dart';
import 'figure_component.dart';

/// Plays the effect materials in their forms, and fire, on the stage (plan effect-forms): it
/// finds the place (who's box, a point, or low in the middle), plays the field, asks the rig for
/// its light and gives the stop back. It takes plain values, no step of a story, so the stage
/// can play a material by itself, too.
final class MaterialPlays {
  MaterialPlays({
    required this.effects,
    required this.lighting,
    required this.onStage,
    required this.maxFlash,
    this.pace = 1,
    void Function(String key)? onGone,
  }) : _onGone = onGone;

  final StageEffects effects;
  final StageLighting lighting;

  /// The roles on stage now.
  final Map<RoleId, FigureComponent> Function() onStage;

  /// The brightest flash the audience takes.
  final double Function() maxFlash;

  /// How fast the materials play (the story's mood).
  final double pace;

  /// Told the key of a trail that ended by itself (its role left).
  final void Function(String key)? _onGone;

  int _fields = 0;

  ui.Rect? _boxOf(RoleId? who) =>
      who == null ? null : onStage()[who]?.stageBounds;

  /// A spot about the point [at], or low in the middle of the stage.
  static ui.Rect _spot(ui.Offset? at) => ui.Rect.fromCenter(
      center: at ??
          const ui.Offset(StageGeometry.width / 2, StageGeometry.height * 0.8),
      width: 120,
      height: 40);

  /// Plays [material] in [form] on [who], or at the point [at] (stage units; neither: low in the
  /// middle), toward [directionDeg] (degrees, clockwise from "to the right"), [size] times the
  /// normal one, as strong as [strength] (0..1), in [colours] (empty: its own). [key] names its
  /// light while it lasts; [seconds] how long one that ends by itself takes. Returns the stop of
  /// a lasting one or a trail; null for one that ends by itself, and when nothing plays.
  void Function()? play(
    EffectMaterial material,
    EffectForm form, {
    RoleId? who,
    ui.Offset? at,
    double? directionDeg,
    double strength = 0.5,
    double size = 1,
    List<int> colours = const [],
    String? key,
    Duration? seconds,
  }) {
    final seed = _fields++;
    final light = key ?? 'material#$seed';
    if (form == EffectForm.trail) {
      return who == null
          ? null
          : _trail(material, who, strength, colours, light, seed);
    }
    final steps = lighting.steps;
    final box = _boxOf(who);
    final place = box ?? _spot(at);
    if (form == EffectForm.lasting) {
      final field = MaterialField(effects, material, form,
          place: who == null ? () => place : () => _boxOf(who),
          follows: who != null,
          directionDeg: directionDeg,
          strength: strength,
          scale: size,
          pace: pace,
          colours: colours,
          seed: seed);
      if (field.layers.isEmpty) return null;
      steps.playField(field);
      return () => steps.stopParticles(field);
    }
    // Dust rises from the floor; an impact and sparks from the middle of who was hit.
    final from = box == null
        ? place.center
        : material != EffectMaterial.dust
            ? box.center
            : ui.Offset(
                box.center.dx,
                box.bottom -
                    box.height * (form == EffectForm.burst ? 0.04 : 0.1));
    final field = MaterialField(effects, material, form,
        place: () => ui.Rect.fromCenter(center: from, width: 0, height: 0),
        directionDeg: directionDeg,
        strength: strength,
        scale: size,
        pace: pace,
        colours: colours,
        seed: seed);
    if (field.layers.isEmpty) return null;
    steps.playField(field);
    if (material == EffectMaterial.sparks) {
      steps.burstLight(from,
          strength: math.min(0.8, maxFlash()),
          seconds:
              (seconds ?? const Duration(seconds: 1)).inMicroseconds / 1e6);
    }
    return null;
  }

  /// Fire in its [form] (`flames`, `breath`, `burst`): on [who] or at [at]; flames with extra
  /// [sparks] and [smoke], a breath toward [to] (left, right, up or a role's id). Returns the
  /// stop of flames, whose light goes by [key]; null for the others.
  void Function()? fire(String? form,
      {required String key,
      RoleId? who,
      ui.Offset? at,
      double? directionDeg,
      double strength = 0.5,
      FireSize size = FireSize.normal,
      bool sparks = false,
      bool smoke = false,
      String? to}) {
    final steps = lighting.steps;
    final box = _boxOf(who);
    final place = box ?? _spot(at);
    final seed = _fields++;
    final fire = switch (form) {
      'breath' => _breath(who, to, directionDeg, size, place, seed),
      'burst' => Fire.burst(
          effects, box?.center ?? place.center - const ui.Offset(0, 40),
          size: size, seed: seed),
      _ => Fire.flames(effects,
          place: who == null ? () => place : () => _boxOf(who),
          size: size,
          figure: who != null,
          sparks: sparks,
          smoke: smoke,
          seed: seed),
    };
    steps.playField(fire);
    final burst = form == 'breath' || form == 'burst';
    final light = burst ? 'fire#$seed' : key;
    steps.fieldLight(light, () => fire.isRemoved ? null : fire.glow,
        strongest: burst ? math.min(0.9, maxFlash()) : 0.55 + 0.4 * strength);
    if (!burst) return _stopping(fire, light);
    // The burst is over: its light goes with it.
    fire.removed.then((_) => steps.endEffectWash(light));
    return null;
  }

  void Function() _stopping(Component field, String light) => () {
        lighting.steps
          ..stopParticles(field)
          ..endEffectWash(light);
      };

  /// A breath of fire from [who]'s mouth (else its head's side) toward [to]: a role on stage,
  /// or left, right or up; without one along [directionDeg], else the way the figure looks.
  Fire _breath(RoleId? who, String? to, double? directionDeg, FireSize size,
      ui.Rect place, int seed) {
    final figure = who == null ? null : onStage()[who];
    final aimed = onStage()
        .entries
        .where((e) =>
            e.key.value.toLowerCase() == to?.toLowerCase() && e.key != who)
        .firstOrNull
        ?.value
        .stageBounds;
    final mouth = figure?.mouthPoint;
    final rough = place.topCenter + ui.Offset(0, place.height * 0.35);
    final way = switch (to) {
      'left' => const ui.Offset(-1, 0),
      'right' => const ui.Offset(1, 0),
      'up' => const ui.Offset(0, -1),
      _ when directionDeg != null =>
        ui.Offset.fromDirection(directionDeg * math.pi / 180),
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
    final end = aimed?.center ??
        ui.Offset(
            (from.dx + way.dx * reach).clamp(30.0, StageGeometry.width - 30),
            (from.dy + way.dy * reach).clamp(30.0, StageGeometry.height - 30));
    return Fire.breath(effects,
        from: from,
        to: (end - from).distance < 60 ? from + way * 60 : end,
        size: size,
        seed: seed);
  }

  /// The trail of [material] behind [who] while it moves; it ends with its stop, or by itself
  /// once the role has left the stage ([_onGone] hears its [key]). Returns its stop.
  void Function()? _trail(EffectMaterial material, RoleId who, double strength,
      List<int> colours, String key, int seed) {
    final steps = lighting.steps;
    late final Trail trail;
    void stop() {
      steps
        ..stopParticles(trail)
        ..endEffectWash(key);
    }

    trail = Trail(effects, material: material, figure: () {
      final figure = onStage()[who];
      return figure == null
          ? null
          : (
              box: figure.stageBounds,
              foot: ui.Offset(figure.position.x, figure.position.y)
            );
    }, onGone: () {
      _onGone?.call(key);
      stop();
    }, pace: pace, colours: colours, seed: seed);
    steps.playField(trail);
    // Fire lights the stage where it burns, sparks a little.
    if (material == EffectMaterial.fire || material == EffectMaterial.sparks) {
      steps.fieldLight(key, () => trail.glow,
          strongest:
              material == EffectMaterial.fire ? 0.55 + 0.4 * strength : 0.4);
    }
    return stop;
  }
}
