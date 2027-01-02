// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../effects/effects.dart';
import '../../particles/particles.dart';
import '../domain/fire.dart';
import '../domain/material_looks.dart';
import '../domain/material_recipes.dart'
    show groundFlameGap, groundFlameLife, trailScale;
import 'stage_effects.dart';

/// The trail a moving figure leaves behind (plans effect-looks, T3, and effect-forms): the cell
/// `trail` of its [material], whose pieces start behind it and stay where they were left. Fire
/// leaves small flames standing on the ground that burn on for a moment, also once the trail is
/// over ([burnOut]); only behind a figure that flies they stay in the air (owner, 2027-01-02). It
/// reads the figure's place from
/// [figure] each frame (its box on the stage, and its foot in the picture, which a pan of the
/// view leaves alone; null: the role is away) and emits only while the figure moves: a trail
/// behind a figure that stands shows nothing. A jump (a new place at once) is no move. [onGone]
/// is called when the role has left; the trail then goes out and removes itself.
class Trail extends PositionComponent implements LitField {
  Trail(this.effects,
      {required this.material,
      required this.figure,
      this.onGone,
      this.sizeFactor = 1,
      this.pace = 1,
      this.colours = const [],
      this.seed = 0})
      : super(position: Vector2.zero());

  final StageEffects effects;
  final EffectMaterial material;
  final ({ui.Rect box, ui.Offset foot})? Function() figure;
  final void Function()? onGone;
  final int seed;

  /// How many times its normal size its pieces have, how fast it plays (the story's mood), and its
  /// ARGB colours (empty: the material's own).
  final double sizeFactor, pace;
  final List<int> colours;

  /// The slowest a figure moves to leave a trail, and the fastest that is still a move (stage
  /// units a second).
  static const double slowest = 40, fastest = 9000;

  /// How high above its foot line a figure flies (stage units), and the height in the picture
  /// above which nobody stands on the ground (a share of it: the ground is usually at 0.7 to
  /// 0.95).
  static const double _inTheAir = 60, _ground = 0.6;

  /// How long the role may be away before the trail ends (seconds).
  static const double _away = 0.2;

  late final math.Random _random = math.Random(seed);
  final List<LitField> _fields = [];
  ui.Rect? _last;
  ui.Offset? _foot;
  ui.Offset _speed = ui.Offset.zero;
  double _missing = 0;

  /// The light's strength and place: eased, so it neither snaps on and off with a step nor jumps
  /// across the figure as it turns.
  double _light = 0;
  ui.Offset? _lightAt;
  bool _stopping = false, _over = false;

  /// Where flames burn on the ground and for how long already (seconds), the oldest first, and
  /// how far the figure went since the last.
  final List<(ui.Offset, double)> _flames = [];
  double _walked = 0, _gap = groundFlameGap;

  @override
  int get alive => _fields.fold(0, (a, f) => a + f.alive);

  @override
  bool get stopping => _stopping;

  /// Whether the figure moves now (so the trail emits).
  bool get moving => _speed.distance >= slowest;

  /// Whether the figure flies: flames stay in the air behind it, and snow doesn't lie there.
  bool get _flies {
    final box = _last, foot = _foot;
    return box == null ||
        foot == null ||
        foot.dy < StageGeometry.height * _ground ||
        foot.dy - box.bottom > _inTheAir;
  }

  /// Where it is left now and how strongly (a trail of fire lights the stage there, also where
  /// flames burn on the ground); null once the figure has stood for a moment.
  FireGlow? get glow {
    final box = _last;
    if (box == null || _stopping) return null;
    final at = _lightAt ?? ui.Offset.zero;
    final air = _lightAt == null ? 0.0 : _light;
    final low = _burning;
    if (air <= 0 && low == null) return null;
    if (low == null) {
      return (x: at.dx, y: at.dy, radius: box.height * 1.5, strength: air);
    }
    final to = low.at + (at - low.at) * (air / (air + low.strength));
    return (
      x: to.dx,
      y: to.dy,
      radius: box.height * 1.5,
      strength: math.max(air, low.strength)
    );
  }

  /// The middle of the flames on the ground and how strongly they shine together: fainter than
  /// flames in the air, and less with each that burns down.
  ({ui.Offset at, double strength})? get _burning {
    var sum = 0.0;
    var at = ui.Offset.zero;
    for (final (place, age) in _flames) {
      final left = 1 - age / groundFlameLife.$2;
      sum += left;
      at += place * left;
    }
    return sum <= 0.01
        ? null
        : (at: at / sum, strength: math.min(0.7, sum * 0.09));
  }

  /// The trail is over, but flames on the ground burn out first; then it removes itself.
  void burnOut() => _over = true;

  @override
  void stop() {
    _stopping = true;
    for (final f in _fields) {
      f.stop();
    }
  }

  @override
  Future<void> onLoad() async {
    final at = figure()?.box;
    final scale = sizeFactor *
        (at?.height ?? StageGeometry.figureHeight) /
        StageGeometry.figureHeight;
    _gap = groundFlameGap * trailScale(scale);
    final bounds = ui.Rect.fromLTWH(
        -300, -300, StageGeometry.width + 600, StageGeometry.height + 600);
    for (final (i, layer)
        in materialLayers(material, EffectForm.trail, scale: scale).indexed) {
      final tint = colours.isEmpty ? layer.colours : colours;
      final field = switch (layer.light) {
        final light? => effects.lit(light,
            area: at ?? ui.Rect.zero,
            bounds: bounds,
            emitter: switch (light) {
              LitRecipe(stands: true) => _flame,
              LitRecipe(kind: LitKind.ember) => _ember,
              _ => _emit,
            },
            tint: tint,
            directionDeg: layer.heading,
            ground: () => light.settles > 0 && _flies ? null : _last?.bottom,
            pace: pace,
            seed: seed + i * 997) as PositionComponent,
        null => effects.litPaper(layer.paper!,
            area: at ?? ui.Rect.zero,
            bounds: bounds,
            emitter: _emit,
            colours: tint,
            directionDeg: layer.heading ?? -90,
            pace: pace,
            seed: seed + i * 997),
      };
      _fields.add(field as LitField);
      await add(field);
    }
    // Stopped while it was still loading.
    if (_stopping) stop();
  }

  /// Whether its pieces come from the ground at the figure's feet.
  bool get _low => switch (material) {
        EffectMaterial.dust ||
        EffectMaterial.water ||
        EffectMaterial.snow ||
        EffectMaterial.leaves =>
          true,
        _ => false,
      };

  /// The point behind the figure at [at] it leaves its trail from: its feet, or on its back;
  /// against its way.
  ui.Offset _behind(ui.Rect at) {
    final way = _speed.distance < 1 ? ui.Offset.zero : _speed / _speed.distance;
    final up = switch (material) {
      _ when _low => 0,
      EffectMaterial.smoke => 0.25,
      EffectMaterial.fire || EffectMaterial.sparks => 0.2,
      EffectMaterial.paper => 0.1,
      // Light things: about the figure's middle.
      _ => 0.35,
    };
    return ui.Offset(at.center.dx - way.dx * at.width * 0.4,
        at.bottom - at.height * up - way.dy * at.height * 0.2);
  }

  ({ui.Offset at, ui.Offset carried})? _emit() {
    final at = _last;
    if (at == null || !moving || _over) return null;
    if (material == EffectMaterial.fire && !_flies) return null;
    // What lies on the ground flies up along it, light things from all of the back.
    final low = _low;
    final spread = low
        ? 0.06
        : switch (material) {
            EffectMaterial.smoke ||
            EffectMaterial.fire ||
            EffectMaterial.sparks ||
            EffectMaterial.paper =>
              0.2,
            _ => 0.4,
          };
    return (
      at: _behind(at) +
          ui.Offset(
              (_random.nextDouble() - 0.5) * at.width * (low ? 0.7 : 0.25),
              -_random.nextDouble() * at.height * spread),
      // Drawn along a little, then left behind.
      carried: _speed * 0.12,
    );
  }

  /// The next flame on the ground, at the feet of who walks: one a few steps from the last.
  ({ui.Offset at, ui.Offset carried})? _flame() {
    final box = _last, foot = _foot;
    final gap = _gap;
    if (box == null || foot == null || _over || _flies || _walked < gap) {
      return null;
    }
    _walked = math.min(_walked - gap, gap);
    final way = _speed.distance < 1 ? ui.Offset.zero : _speed / _speed.distance;
    // Behind its feet, in the depth of the ground they stand on.
    final at = ui.Offset(
        foot.dx -
            way.dx * box.width * 0.25 +
            (_random.nextDouble() - 0.5) * gap * 0.7,
        foot.dy - 8 + (_random.nextDouble() - 0.5) * 20);
    _flames.add((at, 0));
    return (at: at, carried: ui.Offset.zero);
  }

  /// The next ember: from a flame that goes out.
  ({ui.Offset at, ui.Offset carried})? _ember() {
    final old = [
      for (final (at, age) in _flames)
        if (age > groundFlameLife.$1 * 0.8) at
    ];
    return old.isEmpty
        ? null
        : (
            at: old[_random.nextInt(old.length)] - const ui.Offset(0, 8),
            carried: ui.Offset.zero
          );
  }

  @override
  void update(double dt) {
    for (final (i, (at, age)) in _flames.indexed) {
      _flames[i] = (at, age + dt * pace);
    }
    _flames.removeWhere((f) => f.$2 >= groundFlameLife.$2);
    if (_over && !_stopping && isLoaded && _flames.isEmpty && alive == 0) {
      stop();
    }
    if (_stopping) {
      if (_fields.every((f) => (f as Component).isRemoved)) {
        removeFromParent();
      }
      return;
    }
    final now = figure();
    if (now == null) {
      _missing += dt;
      _speed = ui.Offset.zero;
      _easeLight(dt);
      if (_missing >= _away && !_over) {
        burnOut();
        onGone?.call();
      }
      return;
    }
    _missing = 0;
    final before = _foot;
    _last = now.box;
    _foot = now.foot;
    if (before == null || dt <= 0) return;
    final step = (now.foot - before) / dt;
    final jumped = step.distance > fastest;
    _speed = jumped ? ui.Offset.zero : _speed * 0.5 + step * 0.5;
    if (moving) _walked += (now.foot - before).distance;
    if (jumped) _light = 0;
    _easeLight(dt);
  }

  void _easeLight(double dt) {
    final shines =
        moving && !_over && (material != EffectMaterial.fire || _flies);
    _light = (_light + (shines ? dt : -dt) / 0.3).clamp(0.0, 1.0);
    final at = _last;
    if (at == null || !shines) return;
    final to = _behind(at), from = _lightAt;
    _lightAt = from == null || _light <= dt / 0.3
        ? to
        : from + (to - from) * (1 - math.exp(-dt * 9));
  }
}
