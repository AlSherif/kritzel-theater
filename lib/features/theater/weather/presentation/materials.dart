// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import '../../particles/particles.dart';
import '../domain/fire.dart';
import '../domain/material_looks.dart';
import 'stage_effects.dart';

// The effect materials on the stage (plans effect-looks, T3, and effect-forms): the cells of
// `materialLayers` as fields from the stage's one set of atlases, light and budget.

/// Where a field about the stage may fly.
final ui.Rect _room = ui.Rect.fromLTWH(
    -StageGeometry.width * 0.1,
    -StageGeometry.height * 0.5,
    StageGeometry.width * 1.2,
    StageGeometry.height * 1.6);

/// What the built-in impact (the script's `impact` particles) throws out: paper scraps (owner,
/// 2027-01-01). The bare id `impact` in `assets/theater/looks/effects.json` says the same.
const EffectMaterial builtInImpact = EffectMaterial.paper;

/// One cell of the materials' table: [material] in a [form] that stays, comes once, bursts or
/// hits (a trail is `Trail`). It plays in the box [place] gives (stage units; null: who is off
/// stage), read every frame when it [follows] who; [fills] when the box is the whole stage. It
/// ends by itself once its pieces are gone, or after [stop].
class MaterialField extends PositionComponent implements LitField {
  MaterialField(this.effects, this.material, this.form,
      {required this.place,
      this.follows = false,
      this.fills = false,
      this.ground,
      this.directionDeg,
      this.strength = 0.6,
      double scale = 1,
      double height = flameHeight,
      this.pace = 1,
      this.seconds,
      this.colours = const [],
      this.seed})
      : layers = materialLayers(material, form,
            scale: scale,
            strength: strength,
            directed: directionDeg != null,
            who: follows,
            height: height),
        super(position: Vector2.zero());

  final StageEffects effects;
  final EffectMaterial material;
  final EffectForm form;
  final ui.Rect? Function() place;
  final bool follows, fills;

  /// How strongly it plays (0..1): the share of its pieces it has.
  final double strength;

  /// The ground line of a cell that plays at a place (stage units; null: the place's own
  /// height). Who stands on its box's lower edge.
  final double? ground;

  /// Where it flies to (degrees, clockwise from "to the right"; null: the cell's own way).
  final double? directionDeg;

  /// How fast it plays (the story's mood); [seconds] stays in seconds.
  final double pace;

  /// How long a stream runs (null: until [stop]).
  final double? seconds;

  /// ARGB colours in place of the cell's own (empty: those).
  final List<int> colours;
  final int? seed;
  final List<MaterialLayer> layers;
  late final math.Random _random = math.Random(seed);
  final List<LitField> _fields = [];

  /// The layers that start later.
  final List<(int, MaterialLayer)> _later = [];
  ui.Rect _box = ui.Rect.zero;
  double _clock = 0, _light = 0;
  bool _stopping = false, _here = false;

  /// The fields its layers play in.
  List<LitField> get fields => List.unmodifiable(_fields);

  @override
  int get alive => _fields.fold(0, (a, f) => a + f.alive);

  @override
  bool get stopping => _stopping;

  /// How strongly it shines and where (eased in and out; once: while its pieces come and go);
  /// null while it gives no light.
  FireGlow? get glow => _light <= 0
      ? null
      : (
          x: _box.center.dx,
          y: _box.center.dy,
          radius: fills
              ? StageGeometry.width * 0.6
              : math.max(_box.height * 1.2, StageGeometry.height * 0.38),
          strength: _light
        );

  @override
  void stop() {
    _stopping = true;
    _later.clear();
    for (final f in _fields) {
      f.stop();
    }
  }

  @override
  Future<void> onLoad() async {
    final box = place();
    _here = box != null;
    _box = box ?? ui.Rect.zero;
    for (final (i, layer) in layers.indexed) {
      if (layer.delay > 0) {
        _later.add((i, layer));
      } else {
        await _play(i, layer);
      }
    }
    // Stopped while it was still loading.
    if (_stopping) stop();
  }

  Future<void> _play(int i, MaterialLayer layer) async {
    final field = _fieldOf(layer, _box, seed == null ? null : seed! + i * 997);
    _fields.add(field as LitField);
    await add(field);
  }

  /// Where [layer] starts in [box].
  ui.Rect _start(MaterialLayer layer, ui.Rect box) => switch (layer.start) {
        LayerStart.middle => ui.Rect.fromCenter(
            center: box.center, width: layer.wide, height: layer.high),
        LayerStart.column => ui.Rect.fromCenter(
            // Smoke leaves a figure's upper part.
            center: follows
                ? ui.Offset(box.center.dx, box.top + box.height * 0.35)
                : box.center,
            width: math.min(box.width * 0.5, 90),
            height: 16),
        LayerStart.ground => ui.Rect.fromCenter(
            center: ui.Offset(box.center.dx, _groundOf(box)),
            width: math.max(layer.wide, follows ? box.width * layer.ofWho : 0),
            height: layer.high),
        // On the whole stage what rises starts low.
        LayerStart.over when fills && (layer.light?.speed.$2 ?? 99) > 50 =>
          ui.Rect.fromLTRB(
              box.left, box.top + box.height * 0.45, box.right, box.bottom),
        LayerStart.over => box,
        LayerStart.above => ui.Rect.fromLTRB(
            box.left - (fills ? 0 : box.width * 0.1),
            box.top - 60,
            box.right + (fills ? 0 : box.width * 0.1),
            box.top + box.height * (fills ? 0.55 : 0.3)),
      };

  /// The ground line in [box]: who's feet, or the place's.
  double _groundOf(ui.Rect box) =>
      follows ? box.bottom : ground ?? box.center.dy;

  PositionComponent _fieldOf(MaterialLayer layer, ui.Rect box, int? seed) {
    final tint = colours.isEmpty ? layer.colours : colours;
    final light = layer.light;
    final emitter = follows ? () => _emit(layer) : null;
    if (light == null) {
      return effects.litPaper(layer.paper!,
          area: _start(layer, box),
          bounds: _room,
          directionDeg: directionDeg ?? layer.heading ?? -90,
          intensity: layer.intensity ?? 0.5 + 0.5 * strength,
          colours: tint,
          duration: seconds,
          pace: pace,
          emitter: emitter,
          startsEmpty: true,
          seed: seed);
    }
    return effects.lit(light,
        area: _start(layer, box),
        bounds: _room,
        from: layer.fromPoint ? box.center : null,
        directionDeg: layer.start == LayerStart.column
            // Smoke only leans toward a direction.
            ? directionDeg == null
                ? -90
                : -90 + 16 * math.cos(directionDeg! * math.pi / 180)
            : directionDeg ?? layer.heading,
        intensity: layer.intensity ?? 0.5 + 0.5 * strength,
        tint: tint,
        duration: seconds,
        pace: pace,
        emitter: emitter,
        ground: () => _groundOf(_box),
        startsEmpty: true,
        seed: seed);
  }

  /// Where the next piece of [layer] starts: in the box who has now, none while who is away.
  ({ui.Offset at, ui.Offset carried})? _emit(MaterialLayer layer) {
    final box = place();
    if (box == null) return null;
    final from = _start(layer, box);
    return (
      at: from.topLeft +
          ui.Offset(_random.nextDouble() * from.width,
              _random.nextDouble() * from.height),
      carried: ui.Offset.zero
    );
  }

  @override
  void update(double dt) {
    _clock += dt * pace;
    final box = place();
    _here = box != null;
    _box = box ?? _box;
    for (final (i, layer) in [..._later]) {
      if (_clock < layer.delay) continue;
      _later.removeWhere((e) => e.$1 == i);
      _play(i, layer);
    }
    final shines = _here &&
        !_stopping &&
        switch (form) {
          EffectForm.lasting => true,
          // While most of its pieces are there.
          EffectForm.once => _clock < onceWindow * 1.6,
          _ => _clock < 0.15,
        };
    final ease = form == EffectForm.lasting || form == EffectForm.once
        ? 0.5
        : shines
            ? 0.08
            : 0.7;
    _light = (_light + (shines ? dt : -dt) / ease).clamp(0.0, 1.0);
    if (_later.isEmpty &&
        (_fields.isNotEmpty || _stopping) &&
        _fields.every((f) => (f as Component).isRemoved)) {
      removeFromParent();
    }
  }
}

/// An impact of [material] at [at] (stage units) along [directionDeg] (null: upward and to both
/// sides), [scale] times the normal size, [pace] times as fast (the story's mood).
MaterialField materialBurst(
        StageEffects effects, EffectMaterial material, ui.Offset at,
        {double? directionDeg,
        double strength = 0.6,
        double scale = 1,
        double pace = 1,
        List<int> colours = const [],
        int? seed}) =>
    MaterialField(effects, material, EffectForm.impact,
        place: () => ui.Rect.fromCenter(center: at, width: 0, height: 0),
        directionDeg: directionDeg,
        strength: strength,
        scale: scale,
        pace: pace,
        colours: colours,
        seed: seed);

/// Smoke rising from [box] (stage units) until it is stopped or for [seconds], drifting toward
/// [driftDeg]; [pace] times as fast.
MaterialField smokeColumn(StageEffects effects, ui.Rect box,
        {double strength = 0.6,
        double? driftDeg,
        double? seconds,
        double pace = 1,
        int? seed}) =>
    MaterialField(effects, EffectMaterial.smoke, EffectForm.lasting,
        place: () => box,
        directionDeg: driftDeg,
        strength: strength,
        seconds: seconds,
        pace: pace,
        seed: seed);
