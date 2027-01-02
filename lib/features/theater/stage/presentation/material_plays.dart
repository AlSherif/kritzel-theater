// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Component;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show Facing, RoleId;

import '../../effects/effects.dart';
import '../../lighting/lighting.dart';
import '../../particles/particles.dart' show LitField;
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
  static ui.Rect _spot(ui.Offset? at,
          {double width = 120, double height = 40}) =>
      ui.Rect.fromCenter(
          center: at ??
              const ui.Offset(
                  StageGeometry.width / 2, StageGeometry.height * 0.8),
          width: width,
          height: height);

  static const ui.Rect _stage =
      ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);

  /// Whether [material] fills the stage when it plays nowhere in particular: the light ones.
  static bool _fillsStage(EffectMaterial material) => switch (material) {
        EffectMaterial.fire ||
        EffectMaterial.smoke ||
        EffectMaterial.sparks ||
        EffectMaterial.dust ||
        EffectMaterial.water =>
          false,
        _ => true,
      };

  /// Plays [material] in [form] on [who], or at the point [at] (stage units; neither: the light
  /// materials fill the stage, the others play low in the middle), toward [directionDeg]
  /// (degrees, clockwise from "to the right"), [size] times the normal one, as strong as
  /// [strength] (0..1), in [colours] (empty: its own). [key] names its light while it lasts;
  /// [seconds] how long one that ends by itself takes. Returns the stop of a lasting one or a
  /// trail; null for one that ends by itself, and when nothing plays.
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
    // One that ends by itself has a light of its own: the one that stays there keeps its light.
    final goesOn = form == EffectForm.lasting || form == EffectForm.trail;
    final light = goesOn && key != null ? key : 'material#$seed';
    if (form == EffectForm.trail) {
      return who == null
          ? null
          : _trail(material, who, strength, size, colours, light, seed);
    }
    final box = _boxOf(who);
    final stays = form == EffectForm.lasting || form == EffectForm.once;
    final fills = stays && box == null && at == null && _fillsStage(material);
    final glow = materialGlow(material, form);
    final shine = materialShine(material, form, colours.firstOrNull);
    // The cells a renderer of its own plays.
    switch ((form, material)) {
      case (EffectForm.lasting || EffectForm.burst, EffectMaterial.fire):
        return fire(form == EffectForm.burst ? 'burst' : 'flames',
            key: light, who: who, at: at, strength: strength, scale: size);
      case (EffectForm.once, EffectMaterial.hearts):
        return _preset('particles.hearts', box, at, colours);
      case (EffectForm.lasting, EffectMaterial.stars):
        return _preset('particles.risingStars', box, at, colours, light: light);
      case (EffectForm.burst, EffectMaterial.paper):
        return _preset('particles.confetti', box, at, colours);
      case (EffectForm.once, EffectMaterial.sparkles):
        effects.play(
            EffectLook(
                kind: EffectKind.sparkle,
                intensity: strength,
                palette: colours.isEmpty ? sparkleColours : colours),
            area: box ??
                (at == null ? null : _spot(at, width: 240, height: 180)));
        magicLight(box?.center ?? at, colours.firstOrNull);
        return null;
      default:
    }
    final steps = lighting.steps;
    if (stays) {
      // Light things play about a place, the others at it.
      final place = fills
          ? _stage
          : _fillsStage(material)
              ? _spot(at, width: 240, height: 180)
              : _spot(at);
      final field = MaterialField(effects, material, form,
          place: who == null ? () => place : () => _boxOf(who),
          follows: who != null,
          fills: fills,
          directionDeg: directionDeg,
          strength: strength,
          scale: size,
          height: _flamesOn(box, size),
          pace: pace,
          colours: colours,
          seed: seed);
      steps.playField(field);
      if (glow != null) _shine(field, light, glow, shine, form);
      if (form == EffectForm.once) return null;
      return _stopping(field, light);
    }
    // What lies on the ground is thrown up from the feet, the others fly from who's middle.
    final low = switch (material) {
      EffectMaterial.dust => true,
      EffectMaterial.water || EffectMaterial.snow => form == EffectForm.impact,
      EffectMaterial.leaves => true,
      _ => false,
    };
    final from = box == null
        ? _spot(at).center
        : low
            ? box.bottomCenter
            : box.center;
    final field = MaterialField(effects, material, form,
        place: () => ui.Rect.fromCenter(center: from, width: 0, height: 0),
        // Drops of a burst in the air fall to the ground, and so does snow; dust comes up where
        // it is thrown.
        ground: box?.bottom ??
            (material == EffectMaterial.snow ||
                    form == EffectForm.burst && material != EffectMaterial.dust
                ? math.max(from.dy + 20, StageGeometry.height * 0.84)
                : null),
        directionDeg: directionDeg,
        strength: strength,
        scale: size,
        pace: pace,
        colours: colours,
        seed: seed);
    steps.playField(field);
    if (glow != null) {
      if (material == EffectMaterial.fire) {
        _shine(field, light, glow, shine, form);
      } else {
        steps.burstLight(from,
            colour: shine!,
            strength: math.min(glow.strongest, maxFlash()),
            seconds:
                (seconds ?? const Duration(seconds: 1)).inMicroseconds / 1e6);
      }
    }
    return null;
  }

  /// How high flames burn on who in [box], or on a spot, [size] times the normal one.
  static double _flamesOn(ui.Rect? box, double size) => box == null
      ? flameHeight * size
      : (box.height * (0.55 + 0.45 * size)).clamp(70.0, 420.0);

  /// The toolkit's preset [id] as a cell, at who's middle or [at]. Returns its stop.
  void Function()? _preset(
      String id, ui.Rect? box, ui.Offset? at, List<int> colours,
      {String? light}) {
    final steps = lighting.steps;
    final particles = steps.presetParticles(id,
        at: box?.center ?? at, colours: colours.isEmpty ? null : colours);
    if (particles == null) return null;
    if (light != null) starLight(particles, light, colours);
    return () {
      steps.stopParticles(particles);
      if (light != null) steps.endEffectWash(light);
    };
  }

  /// The soft light of rising [stars] over the stage, under [key].
  void starLight(Component stars, String key, List<int> colours) {
    final glow = materialGlow(EffectMaterial.stars, EffectForm.lasting)!;
    final field = stars as LitField;
    lighting.steps.fieldLight(key, () {
      if (stars.isRemoved || field.stopping) return null;
      return (
        x: StageGeometry.width / 2,
        y: StageGeometry.height * 0.5,
        radius: StageGeometry.width * 0.6,
        // As many as there are.
        strength: math.min(1.0, field.alive / 12)
      );
    },
        colour: materialShine(
            EffectMaterial.stars, EffectForm.lasting, colours.firstOrNull),
        flicker: false,
        strongest: glow.strongest);
  }

  /// The soft light of a magic sparkle at [at] (null: the stage's middle) in [colour].
  void magicLight(ui.Offset? at, int? colour) {
    final glow = materialGlow(EffectMaterial.sparkles, EffectForm.once)!;
    lighting.steps.burstLight(at ?? _stage.center,
        colour:
            materialShine(EffectMaterial.sparkles, EffectForm.once, colour)!,
        strength: math.min(glow.strongest, maxFlash()),
        seconds: 1.6);
  }

  /// [field] lights the stage under [key] as its [glow] says, in [colour] (null: the source
  /// `fire`'s); once it is gone its light goes, too.
  void _shine(MaterialField field, String key,
      ({int? colour, double strongest}) glow, int? colour, EffectForm form) {
    final steps = lighting.steps;
    steps.fieldLight(key, () => field.isRemoved ? null : field.glow,
        colour: colour,
        flicker: field.material == EffectMaterial.fire ||
            field.material == EffectMaterial.sparks,
        strongest: form == EffectForm.lasting
            ? glow.strongest
            : math.min(glow.strongest, maxFlash()));
    if (form != EffectForm.lasting) {
      field.removed.then((_) => steps.endEffectWash(key));
    }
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
      double scale = 1,
      bool sparks = false,
      bool smoke = false,
      String? to}) {
    final steps = lighting.steps;
    final box = _boxOf(who);
    final place = box ?? _spot(at);
    final seed = _fields++;
    final size = FireSize.near(scale);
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
  /// once the role has left the stage ([_onGone] hears its [key]). Flames it left on the ground
  /// burn out first, with their light. Returns its stop.
  void Function()? _trail(EffectMaterial material, RoleId who, double strength,
      double size, List<int> colours, String key, int seed) {
    final steps = lighting.steps;
    late final Trail trail;
    final fire = material == EffectMaterial.fire;
    // A light of its own: the old trail fades, or burns on, while a new one takes the key.
    final light = '$key#$seed';
    void stop() {
      if (fire) return trail.burnOut();
      steps
        ..stopParticles(trail)
        ..endEffectWash(light);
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
    }, sizeFactor: size, pace: pace, colours: colours, seed: seed);
    steps.playField(trail);
    final glow = materialGlow(material, EffectForm.trail);
    if (glow != null) {
      steps.fieldLight(light, () => trail.glow,
          colour: fire
              ? null
              : materialShine(material, EffectForm.trail, colours.firstOrNull),
          flicker: fire || material == EffectMaterial.sparks,
          strongest: fire ? 0.55 + 0.4 * strength : glow.strongest);
      trail.removed.then((_) => steps.endEffectWash(light));
    }
    return stop;
  }
}
