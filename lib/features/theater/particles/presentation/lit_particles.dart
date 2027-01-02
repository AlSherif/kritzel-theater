// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

import '../../effects/effects.dart';
import '../domain/lit_recipe.dart';
import '../domain/particle_light.dart';
import 'lit_field.dart';
import 'material_pieces.dart';
import 'weather_atlas.dart';

/// A field of particles of light (plan weather-renderers, T2 and T3): rain as streaks that take
/// the sky's colour, hail as pellets that bounce once, snow as soft discs that sway and sparkle,
/// sparks that cool from white to red, a sparkle's glints, fog's large soft drifts. Like
/// `LitPaper` it keeps its particles in arrays and draws each of its depth layers in one
/// `drawRawAtlas` call from the [atlas], blended by the recipe ([LitBlend]: screen, plus or over;
/// never through a colour filter, which Impeller would draw source-over).
///
/// Its colours come from [light] (the rig's sky, key and lightning's flash, set by the lighting
/// part); [tint] colours a sparkle (the effect's palette). The counts follow [detail] within the
/// shared [budget]; glints and splashes play only where the detail level allows them. Under
/// [reduceMotion] a few particles stand still and only fade. A stream runs until [stop], then its
/// particles fade out and it removes itself; a burst ends by itself.
///
/// [piece], when given, is a family's own sprite (plan B "Effect pieces and props") every
/// particle shows in place of the atlas's cells.
class LitParticles extends PositionComponent implements LitField {
  LitParticles({
    required this.recipe,
    required this.area,
    required this.atlas,
    required ParticleLight Function() light,
    ParticleBudget? budget,
    this.detail = DetailBudget.full,
    this.intensity = 1,
    this.reduceMotion = false,
    this.tint = const [],
    this.from,
    this.directionDeg,
    this.fromArea = false,
    this.duration,
    this.pace = 1,
    this.emitter,
    this.ground,
    this.startsEmpty = false,
    this.piece,
    ui.Rect? bounds,
    int seed = 0,
    super.priority,
  })  : _light = light,
        budget = budget ?? ParticleBudget(),
        bounds = bounds ?? area,
        _random = math.Random(seed),
        super(position: Vector2.zero());

  final LitRecipe recipe;

  /// Where the particles fall or fly (stage units): the picture for weather, the effect's area
  /// for a sparkle.
  final ui.Rect area;

  /// Where they may fly before they are gone (default [area]).
  final ui.Rect bounds;
  final WeatherAtlas atlas;
  final ParticleLight Function() _light;
  final ParticleBudget budget;
  final DetailBudget detail;
  final double intensity;
  final bool reduceMotion;
  final List<int> tint;

  /// A burst's origin (stage units; default the area's centre).
  final ui.Offset? from;

  /// A burst's direction (degrees, clockwise from "to the right"; null: upward).
  final double? directionDeg;

  /// Whether each particle starts at a random point of [area] (a strip along a stage edge, the
  /// toolkit's edge sources) and flies along [directionDeg], as from a point.
  final bool fromArea;

  /// How long a stream runs or a burst spawns (seconds; null: until [stop], or the burst's own).
  final double? duration;

  /// How fast it plays (the story's mood: 1.4 an exciting story, 0.7 a calm one; the weather
  /// keeps 1); [duration] stays in seconds.
  final double pace;

  /// Where a stream's next particle starts and what it is carried along with (stage units, a
  /// second); null: none starts now (a trail behind a figure that stands). It overrides [from]
  /// and [area].
  final ({ui.Offset at, ui.Offset carried})? Function()? emitter;

  /// The ground now (stage units), where a drop lands and leaves its ring; null: none.
  final double? Function()? ground;

  /// Whether a stream starts with nothing in the air (a material that begins) instead of with
  /// the stage already filled (weather).
  final bool startsEmpty;
  final ({ui.Image image, ui.Rect source})? piece;
  final math.Random _random;

  /// Particles standing still under reduced motion.
  static const int stillCount = 8;

  /// A particle's fade in and out (seconds; fog's 2).
  double get _fade => switch (recipe.kind) {
        LitKind.fog => 2,
        LitKind.dust => 0.08,
        LitKind.smoke when recipe.burst => 0.12,
        LitKind.sparks when recipe.blend == LitBlend.glow => 0.05,
        LitKind.flame when !reduceMotion => 0.08,
        // What is thrown is there at once.
        LitKind.sparkle ||
        LitKind.risingStars ||
        LitKind.clump ||
        LitKind.bubble
            when recipe.emitted && recipe.burst && recipe.window == 0 =>
          0.1,
        LitKind.drop => 0.06,
        _ => 0.35,
      };

  /// The most atlas cells one particle draws: a sparkling flake two, a puff and its edge two, a
  /// firefly or star with its bloom three.
  int get _cells => switch (recipe.kind) {
        LitKind.snow => _glints ? 2 : 1,
        LitKind.dust || LitKind.smoke => recipe.puff.dense ? 3 : 2,
        LitKind.sparks => recipe.casing ? 5 : 1,
        LitKind.flame => recipe.stands ? 2 : 1,
        LitKind.fireflies || LitKind.risingStars => 3,
        LitKind.sparkle when recipe.blend == LitBlend.glow => 2,
        LitKind.drop => 2,
        LitKind.clump => _glints ? 4 : 2,
        _ => 1,
      };

  late final int _target;
  late final int _capacity;
  late final bool _glints = recipe.glintsAt(detail) && !reduceMotion;
  late final bool _splashes = recipe.splashesAt(detail) && !reduceMotion;

  // Particle state (structure of arrays). A slot is a particle or, for rain, a splash.
  late final Float32List _x, _y, _vx, _vy, _age, _life, _size, _phase, _sway;
  late final Float32List _swayHz, _land, _glintT, _alpha;
  late final Int8List _layer, _what;
  late final List<bool> _alive;

  // What the layers draw: rebuilt every frame.
  late final List<Float32List> _transforms, _rects;
  late final List<Int32List> _colours;
  late final List<int> _drawn;

  double _clock = 0;

  /// What a stream owes: a material that begins shows its first pieces at once.
  late double _spawnDebt = startsEmpty ? 1 : 0;
  bool _stopping = false;

  /// How many of a burst's particles have started.
  int _started = 0;
  double _stopClock = 0;

  static const int _drop = 0, _splash = 1, _bounced = 2, _lies = 3;

  /// [duration] on the field's own clock.
  double? get _ends => duration == null ? null : duration! * pace;

  /// The particles alive now (splashes included).
  @override
  int get alive => isLoaded ? _alive.where((a) => a).length : 0;

  /// The particles it keeps alive at most.
  int get target => _target;

  /// Its depth layers (one atlas draw each).
  int get layers => recipe.layers.length;

  /// Whether it is fading out.
  @override
  bool get stopping => _stopping;

  /// The splashes alive now (for tests).
  int get splashes {
    var n = 0;
    for (var i = 0; i < _capacity; i++) {
      if (_alive[i] && _what[i] == _splash) n++;
    }
    return n;
  }

  /// Stops spawning; the particles alive fade out, then the field removes itself.
  @override
  void stop() => _stopping = true;

  @override
  Future<void> onLoad() async {
    final wanted = recipe.countAt(detail, intensity: intensity);
    _target = reduceMotion ? math.min(stillCount, wanted) : wanted;
    // Room for the splashes beside the drops, within the per-effect cap.
    _capacity = math.max(1, _target);
    final n = _capacity;
    Float32List f() => Float32List(n);
    _x = f();
    _y = f();
    _vx = f();
    _vy = f();
    _age = f();
    _life = f();
    _size = f();
    _phase = f();
    _sway = f();
    _swayHz = f();
    _land = f();
    _glintT = f();
    _alpha = f();
    _layer = Int8List(n);
    _what = Int8List(n);
    _alive = List.filled(n, false);
    final glintRoom = _cells;
    _transforms = [
      for (final _ in recipe.layers) Float32List(n * 4 * glintRoom)
    ];
    _rects = [for (final _ in recipe.layers) Float32List(n * 4 * glintRoom)];
    _colours = [for (final _ in recipe.layers) Int32List(n * glintRoom)];
    _drawn = List.filled(recipe.layers.length, 0);
    if (!recipe.burst &&
        !reduceMotion &&
        emitter == null &&
        !startsEmpty &&
        recipe.kind != LitKind.smoke &&
        recipe.kind != LitKind.flame) {
      // A stream starts with the stage already filled (rain doesn't start at the top only).
      final prefill =
          recipe.kind == LitKind.fog ? _target : (_target * 0.8).round();
      for (var i = 0; i < prefill; i++) {
        _spawn(prewarm: true);
      }
    }
  }

  @override
  void onRemove() {
    budget.give(alive);
    super.onRemove();
  }

  double _between((double, double) r) =>
      r.$1 + _random.nextDouble() * (r.$2 - r.$1);

  int _pickLayer() {
    var u = _random.nextDouble();
    for (var i = 0; i < recipe.layers.length; i++) {
      u -= recipe.layers[i].share;
      if (u <= 0) return i;
    }
    return recipe.layers.length - 1;
  }

  int _freeSlot() {
    for (var i = 0; i < _capacity; i++) {
      if (!_alive[i]) return i;
    }
    return -1;
  }

  bool _spawn({bool prewarm = false}) {
    // Rings are the full level's.
    if (recipe.onlyRings && !_glints) return false;
    var emitted = emitter?.call();
    if (emitter != null && emitted == null) return false;
    final slot = _freeSlot();
    if (slot < 0) return false;
    final layer = _pickLayer();
    final l = recipe.layers[layer];
    _layer[slot] = layer;
    _what[slot] = _drop;
    _age[slot] = 0;
    _phase[slot] = _random.nextDouble() * math.pi * 2;
    _glintT[slot] = 0;
    _alpha[slot] = l.alpha * recipe.alpha;
    _size[slot] = _between(recipe.size) * l.size;
    _sway[slot] = _between(recipe.sway) * l.size.clamp(0.5, 2.1);
    _swayHz[slot] = _between(recipe.swayHz);
    final speed = _between(recipe.speed) * l.speed;
    _life[slot] = _between(recipe.life) * l.life;
    final h = area.height;
    ui.Offset? start() => emitted != null
        ? emitted.at
        : fromArea || (from == null && recipe.emitted)
            ? ui.Offset(area.left + _random.nextDouble() * area.width,
                area.top + _random.nextDouble() * area.height)
            : from;
    var at = start();
    if (recipe.apart > 0 && !reduceMotion) {
      // A few tries for a place away from the other puffs.
      for (var i = 0; at != null && !_hasRoom(at, _size[slot]); i++) {
        if (i == 40) return false;
        emitted = emitter?.call() ?? emitted;
        at = start();
      }
    }
    if (!budget.take()) return false;
    if (at != null && recipe.kind != LitKind.fog && !_hangs) {
      // Emitted from a point (a burst, embers, the toolkit's particles): along the direction
      // (upward without one), fanned out by the recipe's spread.
      final base =
          directionDeg == null ? -math.pi / 2 : directionDeg! * math.pi / 180;
      final spread = recipe.spread > 0
          ? recipe.spread * math.pi / 360
          : directionDeg == null
              ? math.pi / 2 + 0.3
              : 0.87;
      final a = base + (_random.nextDouble() * 2 - 1) * spread;
      _x[slot] = at.dx;
      _y[slot] = at.dy;
      _vx[slot] = math.cos(a) * speed;
      _vy[slot] =
          math.sin(a) * speed - (recipe.kind == LitKind.sparks ? 80 : 0);
      if (recipe.lift < 1) _vy[slot] = -_vy[slot].abs() * recipe.lift;
      if (emitted != null) {
        _vx[slot] += emitted.carried.dx;
        _vy[slot] += emitted.carried.dy;
      }
      _land[slot] = bounds.bottom + 40;
      switch (recipe.kind) {
        case LitKind.sparkle:
          _glintT[slot] = _random.nextDouble() < recipe.glint ? 1 : 0;
        case LitKind.drop:
          if (ground?.call() case final line?) {
            _land[slot] = line + (_random.nextDouble() - 0.5) * 16;
          }
          _glintT[slot] =
              _glints && _random.nextDouble() < recipe.glint ? 1 : 0;
          if (recipe.onlyRings) _what[slot] = _splash;
        case LitKind.clump when recipe.settles > 0:
          if (ground?.call() case final line?) {
            _land[slot] = line + (_random.nextDouble() - 0.4) * 18;
          }
        default:
      }
    } else {
      switch (recipe.kind) {
        case LitKind.rain || LitKind.hail || LitKind.snow:
          final vy = speed;
          final vx = speed * recipe.slant;
          // Upwind of the area, so slanted rain covers it all.
          final reach = h * recipe.slant;
          _x[slot] = area.left -
              math.max(0.0, reach) +
              _random.nextDouble() * (area.width + reach.abs());
          _y[slot] = area.top - 30;
          _vx[slot] = vx;
          _vy[slot] = vy;
          // Where it lands: the far layer and snow fall out of the picture, hail bounces near
          // the bottom, the middle rain lands higher than the near rain.
          _land[slot] = recipe.kind == LitKind.snow || l.behind
              ? area.bottom + 40
              : recipe.kind == LitKind.hail
                  ? area.top + h * (0.85 + 0.13 * _random.nextDouble())
                  : l.speed <= 1
                      ? area.top + h * (0.5 + 0.4 * _random.nextDouble())
                      : area.top + h * (0.62 + 0.36 * _random.nextDouble());
          if (prewarm) {
            final t = _random.nextDouble() * (h + 60) / math.max(1.0, vy);
            _x[slot] += vx * t;
            _y[slot] += vy * t;
            if (_y[slot] > _land[slot]) {
              _y[slot] =
                  area.top + _random.nextDouble() * (_land[slot] - area.top);
            }
          }
          _glintT[slot] = recipe.kind == LitKind.rain &&
                  _glints &&
                  _random.nextDouble() < recipe.glint
              ? 1
              : 0;
        case LitKind.sparks ||
              LitKind.fireflies ||
              LitKind.risingStars ||
              LitKind.dust ||
              LitKind.smoke ||
              LitKind.ember ||
              LitKind.flame ||
              LitKind.drop ||
              LitKind.bubble ||
              LitKind.clump:
          // Without a point: from the area's centre, upward.
          final a = -math.pi / 2 +
              (_random.nextDouble() * 2 - 1) * (math.pi / 2 + 0.3);
          _x[slot] = area.center.dx;
          _y[slot] = area.center.dy;
          _vx[slot] = math.cos(a) * speed;
          _vy[slot] = math.sin(a) * speed - 80;
          _land[slot] = bounds.bottom + 40;
        case LitKind.sparkle:
          _x[slot] = area.left + _random.nextDouble() * area.width;
          _y[slot] = area.top + _random.nextDouble() * area.height;
          _vx[slot] = (_random.nextDouble() * 2 - 1) * 40;
          _vy[slot] = -speed;
          _glintT[slot] = _random.nextDouble() < recipe.glint ? 1 : 0;
          _land[slot] = bounds.bottom + 40;
        case LitKind.fog:
          final k = alive;
          _x[slot] = area.left + area.width * (k + 0.5) / math.max(1, _target);
          _y[slot] = area.top + h * (0.55 + 0.3 * _random.nextDouble());
          _vx[slot] = (k.isEven ? 1 : -1) * speed;
          _vy[slot] = 0;
      }
    }
    if (reduceMotion) {
      _vx[slot] = 0;
      _vy[slot] = 0;
      if (recipe.kind != LitKind.sparks && emitted == null) {
        // Still where they can be seen (an edge strip lies outside the stage).
        final box = fromArea
            ? const ui.Rect.fromLTWH(
                0, 0, StageGeometry.width, StageGeometry.height)
            : area.shortestSide < 60 && (recipe.burst && _spreadsStill)
                ? area.inflate(90)
                : area;
        _x[slot] = box.left + _random.nextDouble() * box.width;
        _y[slot] = box.top + _random.nextDouble() * box.height;
      }
    }
    if (prewarm && recipe.emitted) {
      // Somewhere along its life already; the whole field fades in.
      final t = _random.nextDouble() * _life[slot] * 0.9;
      _age[slot] = t;
      _x[slot] += _vx[slot] * t;
      _y[slot] += _vy[slot] * t + recipe.gravity * t * t / 2;
    } else if (prewarm && recipe.kind != LitKind.fog) {
      _age[slot] = _fade;
    }
    _alive[slot] = true;
    return true;
  }

  /// Whether its sparkles hang where they start (the magic sparkle's), instead of flying.
  bool get _hangs => recipe.kind == LitKind.sparkle && !recipe.emitted;

  /// Whether a burst's still pieces spread about its start, so each can be seen.
  bool get _spreadsStill =>
      recipe.kind == LitKind.risingStars ||
      recipe.kind == LitKind.sparkle ||
      recipe.kind.index >= LitKind.drop.index;

  /// Whether a puff [size] wide at [at] keeps its distance to every other one.
  bool _hasRoom(ui.Offset at, double size) {
    for (var i = 0; i < _capacity; i++) {
      if (!_alive[i]) continue;
      final dx = _x[i] - at.dx, dy = _y[i] - at.dy;
      final gap = recipe.apart * math.max(size, _size[i]);
      if (dx * dx + dy * dy < gap * gap) return false;
    }
    return true;
  }

  /// Turns the slot into a splash where its drop landed.
  void _toSplash(int i) {
    _what[i] = _splash;
    _age[i] = 0;
    final drop = recipe.kind == LitKind.drop;
    _life[i] = drop ? ringSeconds : 0.28;
    _vx[i] = 0;
    _vy[i] = 0;
    _y[i] = _land[i];
    _size[i] *= drop ? ringWidth : 0.6 + 0.4 * recipe.layers[_layer[i]].speed;
  }

  /// The flake in slot [i] has come down: it lies there for a moment; one that melts already
  /// melts on.
  void _settle(int i) {
    _what[i] = _lies;
    _vx[i] = 0;
    _vy[i] = 0;
    _y[i] = _land[i];
    _sway[i] = 0;
    if (_outAt(_age[i], _life[i], _melts) < 1) return;
    _life[i] = math.min(recipe.longest, _age[i] + recipe.settles);
  }

  @override
  void update(double dt) => _advance(dt * pace);

  void _advance(double dt) {
    _clock += dt;
    final burst = recipe.burst || (reduceMotion && emitter == null);
    if (!_stopping) {
      if (burst) {
        final window = reduceMotion ? 0 : recipe.window;
        final due = window <= 0
            ? _target
            : math.min(_target, (_clock / window * _target).ceil());
        while (_started < due) {
          // One that found no room tries again while the lot is starting.
          if (!_spawn() && _clock < window) break;
          _started++;
        }
        final ends = _ends ?? (recipe.burst ? window + recipe.longest : null);
        if (ends != null && _clock >= ends) _stopping = true;
      } else {
        // A steady stream: new drops as fast as they leave, never more than the target.
        final emitted = from != null ||
            emitter != null ||
            recipe.kind.emitted ||
            recipe.kind == LitKind.sparks ||
            recipe.kind == LitKind.sparkle;
        final fall = recipe.kind == LitKind.fog
            ? recipe.life.$1
            : emitted
                ? (recipe.life.$1 + recipe.life.$2) / 2
                : (area.height + 60) /
                    math.max(
                        1.0, (recipe.speed.$1 + recipe.speed.$2) / 2 * 0.8);
        _spawnDebt += dt * _target / fall * 1.3;
        var drops = 0;
        for (var i = 0; i < _capacity; i++) {
          if (_alive[i] && _what[i] != _splash) drops++;
        }
        final room = _splashes ? (_target * 0.85).round() : _target;
        while (_spawnDebt >= 1 && drops < room) {
          _spawnDebt -= 1;
          if (!_spawn()) break;
          drops++;
        }
        if (_spawnDebt > 1) _spawnDebt = 1;
        if (_ends case final ends? when _clock >= ends) _stopping = true;
      }
    }
    if (_stopping) _stopClock += dt;
    final drag = recipe.drag;
    var died = 0;
    for (var i = 0; i < _capacity; i++) {
      if (!_alive[i]) continue;
      _age[i] += dt;
      if (_what[i] != _splash && _what[i] != _lies && !reduceMotion) {
        _vy[i] += recipe.gravity * dt;
        if (drag.$1 > 0) _vx[i] *= math.max(0, 1 - drag.$1 * dt);
        if (drag.$2 > 0) _vy[i] *= math.max(0, 1 - drag.$2 * dt);
        _x[i] += _vx[i] * dt;
        _y[i] += _vy[i] * dt;
      }
      if ((recipe.kind == LitKind.snow || recipe.kind == LitKind.clump) &&
          _glints &&
          !recipe.layers[_layer[i]].behind) {
        if (_glintT[i] > 0) {
          _glintT[i] = math.max(0, _glintT[i] - dt);
        } else if (_random.nextDouble() < dt * recipe.glint) {
          _glintT[i] = _glintSeconds;
        }
      }
      var gone = false;
      if (recipe.kind == LitKind.fog) {
        // Fog drifts and wraps around.
        final r = _size[i];
        if (_x[i] - r > bounds.right) _x[i] = bounds.left - r;
        if (_x[i] + r < bounds.left) _x[i] = bounds.right + r;
      } else if (!reduceMotion) {
        if (_what[i] == _splash || _what[i] == _lies) {
          gone = _age[i] >= _life[i];
        } else if (_vy[i] > 0 &&
            _y[i] >= _land[i] &&
            (_land[i] < area.bottom + 1 ||
                recipe.kind == LitKind.drop ||
                recipe.settles > 0)) {
          if (recipe.kind == LitKind.hail && _what[i] == _drop) {
            _y[i] = _land[i];
            _vy[i] = -_vy[i] * recipe.bounce;
            _vx[i] *= 0.6;
            _what[i] = _bounced;
            _land[i] = area.bottom + 40;
          } else if (recipe.kind == LitKind.drop && _glintT[i] > 0 ||
              recipe.kind == LitKind.rain &&
                  _splashes &&
                  !recipe.layers[_layer[i]].behind) {
            _toSplash(i);
          } else if (recipe.settles > 0) {
            _settle(i);
          } else {
            gone = true;
          }
        } else {
          gone = _age[i] >= _life[i] &&
                  (recipe.burst ||
                      from != null ||
                      emitter != null ||
                      recipe.kind.emitted ||
                      recipe.kind == LitKind.sparkle ||
                      recipe.kind == LitKind.sparks) ||
              _y[i] - _size[i] > bounds.bottom + 60 ||
              _x[i] > bounds.right + 220 ||
              _x[i] < bounds.left - 220 ||
              (_age[i] >= _life[i] && recipe.kind == LitKind.hail);
        }
      } else {
        gone = (recipe.burst || emitter != null) && _age[i] >= _life[i];
      }
      if (gone || (_stopping && _stopClock >= _fade)) {
        _alive[i] = false;
        died++;
      }
    }
    budget.give(died);
    if (_stopping && _stopClock >= _fade) {
      removeFromParent();
      return;
    }
    _rebuild();
  }

  WeatherSprite _spriteOf(int i) {
    if (_what[i] == _splash) {
      final k = (_age[i] / _life[i] * 4).floor().clamp(0, 3);
      return WeatherSprite.values[WeatherSprite.splash0.index + k];
    }
    return switch (recipe.kind) {
      LitKind.rain || LitKind.sparks => WeatherSprite.streak,
      LitKind.hail => WeatherSprite.pellet,
      LitKind.snow => recipe.layers[_layer[i]].behind
          ? WeatherSprite.sharpDisc
          : recipe.layers[_layer[i]].size <= 2
              ? WeatherSprite.disc
              : WeatherSprite.softDisc,
      LitKind.sparkle =>
        _glintT[i] > 0 ? WeatherSprite.glint : WeatherSprite.dot,
      LitKind.fog => WeatherSprite.fog,
      LitKind.fireflies || LitKind.ember => WeatherSprite.disc,
      LitKind.risingStars => WeatherSprite.glint,
      LitKind.flame =>
        WeatherSprite.values[WeatherSprite.tongue0.index + i % 3],
      LitKind.dust ||
      LitKind.smoke =>
        i.isEven ? WeatherSprite.puff0 : WeatherSprite.puff1,
      LitKind.drop => WeatherSprite.drop,
      LitKind.bubble => WeatherSprite.bubble,
      LitKind.clump => WeatherSprite.clump,
    };
  }

  /// Writes what [render] draws from the particle state.
  void _rebuild() {
    final light = _light();
    final rain = light.rain, snow = light.snow, fog = light.fog;
    final dark = _dark = light.darkness > LitBlend.glowDark;
    for (var l = 0; l < _drawn.length; l++) {
      _drawn[l] = 0;
    }
    final piece = this.piece;
    // Under reduced motion a stream stands still and its particles aren't replaced: they stay
    // in the first third of their life instead of dying away.
    final stands = reduceMotion && !recipe.burst && emitter == null;
    for (var i = 0; i < _capacity; i++) {
      if (!_alive[i]) continue;
      final layer = _layer[i];
      final sprite = _spriteOf(i);
      var cell = piece?.source ?? atlas.rectOf(sprite);
      var anchor = piece == null
          ? WeatherAtlas.anchorOf(sprite)
          : ui.Offset(cell.width / 2, cell.height / 2);
      // A streak [width] wide and [length] long (stage units): the scale sets its width (wider
      // only when the longest streak would fall short), and the shortest baked streak at least
      // that long is cut to its head end, so it is as long as asked and still starts clear (a
      // transform scales evenly).
      double streak(double width, double length) {
        if (piece != null) return length / cell.height;
        const cells = WeatherAtlas.streakCells;
        final scale = math.max(
            width / (cells.first.width * WeatherAtlas.streakCore),
            length / cells.first.height);
        final rows = (length / scale).clamp(8.0, cells.first.height);
        final base = cells.lastWhere((c) => c.height >= rows);
        cell = ui.Rect.fromLTRB(
            base.left, base.bottom - rows, base.right, base.bottom);
        anchor = ui.Offset(cell.width / 2, rows - base.height / 64);
        return scale;
      }

      var alpha = _alpha[i];
      var x = _x[i], y = _y[i];
      var angle = 0.0;
      var scale = 1.0;
      int colour;
      final life = _life[i];
      final age = stands ? math.min(_age[i], life * 0.3) : _age[i];
      // The fade in at birth and out when the field stops.
      final born = math.min(1.0, math.min(_age[i], _clock) / _fade) * _stopFade;
      switch (recipe.kind) {
        case LitKind.rain:
          if (_what[i] == _splash) {
            scale = _size[i] * 12 / cell.width;
            alpha = 0.4 * (1 - age / life) * recipe.layers[layer].alpha / 0.3;
          } else {
            final speed = math.sqrt(_vx[i] * _vx[i] + _vy[i] * _vy[i]);
            scale = streak(_size[i], speed * recipe.streak);
            angle = math.atan2(_vy[i], _vx[i]) - math.pi / 2;
            if (_glintT[i] > 0) alpha *= 2.3;
          }
          colour = rain;
        case LitKind.hail:
          scale = _size[i] / cell.width;
          colour = snow;
        case LitKind.snow:
          if (!reduceMotion) {
            x += math.sin(_phase[i] + _clock * 2 * math.pi * _swayHz[i]) *
                _sway[i];
          }
          scale = _size[i] * 2 / cell.width;
          colour = snow;
        case LitKind.sparks:
          final k = (age / life).clamp(0.0, 1.0);
          final speed =
              math.max(1e-3, math.sqrt(_vx[i] * _vx[i] + _vy[i] * _vy[i]));
          final length = (speed * recipe.streak).clamp(2.0, 34.0);
          angle = math.atan2(_vy[i], _vx[i]) - math.pi / 2;
          alpha = 1 - k * k;
          if (recipe.casing && !dark) {
            // On light paper: a yellow streak with a round head and a nearly white core, in a
            // thin darker rim.
            final width = _size[i] * 1.7;
            final long = math.max(length * 1.6, width * 5);
            final shell = born * sparkCasingAt(k);
            final own = daySparkColourAt(k);
            final head = atlas.rectOf(WeatherSprite.sharpDisc);
            final middle = WeatherAtlas.anchorOf(WeatherSprite.sharpDisc);
            void disc(double wide, int colour) => _put(
                layer, head, middle, x, y, 0, wide / head.width, colour, shell);
            final rim = streak(width * 1.05, long);
            _put(layer, cell, anchor, x, y, angle, rim, sparkCasing, shell);
            disc(width * 2, sparkCasing);
            final body = streak(width * 0.95, long * 0.96);
            _put(layer, cell, anchor, x, y, angle, body, own, shell);
            disc(width * 1.7, own);
            // The core cools away.
            cell = head;
            anchor = middle;
            angle = 0;
            scale = width * 1.35 * (1 - 0.5 * k) / head.width;
            colour = daySparkCore;
            alpha = sparkCasingAt(k) * (1 - 0.4 * k);
          } else {
            scale = streak(_size[i], length);
            colour = sparkColourAt(k);
          }
        case LitKind.sparkle:
          final twinkle = reduceMotion
              ? 0.8
              : 0.75 + 0.3 * math.sin(_phase[i] + _clock * 2 * math.pi * 2.5);
          final size = _glintT[i] > 0 ? _size[i] : _size[i] * 0.35;
          scale = size * twinkle / cell.width;
          final k = (age / life).clamp(0.0, 1.0);
          alpha = math.min(1.0, (1 - k) / 0.4);
          colour = tint.isEmpty ? 0xFFFFD36B : tint[i % tint.length];
          if (recipe.blend == LitBlend.glow && !dark) {
            // On light paper a filled star in a deeper tone with a light heart.
            if (_glintT[i] > 0) {
              cell = atlas.rectOf(WeatherSprite.star);
              anchor = WeatherAtlas.anchorOf(WeatherSprite.star);
              scale = size * 1.1 * twinkle / cell.width;
            } else {
              scale *= 1.3;
            }
            _put(layer, cell, anchor, x, y, 0, scale, dayTone(colour),
                alpha * born);
            scale *= 0.58;
            colour = ParticleLight.mixed(colour, 0xFFFFFFFF, 0.3);
          }
        case LitKind.fog:
          scale = _size[i] * 2 / cell.width;
          alpha *= intensity;
          colour = fog;
        case LitKind.fireflies:
          _wander(i, (dx, dy) {
            x += dx;
            y += dy;
          });
          // A firefly glows up and dims again, each at its own pace.
          final beat = reduceMotion
              ? 0.7
              : 0.5 +
                  0.5 * math.sin(_phase[i] + _clock * (2.2 + _swayHz[i] * 6));
          final own = _tint(i, 0xFFE8FF7A);
          alpha *= _outAt(age, life, 0.35) * (0.25 + 0.75 * beat * beat);
          scale = _size[i] * (0.9 + 0.3 * beat) / cell.width;
          _bloom(layer, x, y, _size[i] * 5.5, own,
              alpha * born * (dark ? 0.5 : 0.6));
          colour = ParticleLight.mixed(own, 0xFFFFFFFF, dark ? 0.35 : 0.25);
          if (!dark) {
            // By day a lit body under the core, so the pale point keeps an outline.
            _put(layer, cell, anchor, x, y, 0, scale * 1.9, dayHalo(own),
                alpha * born * 0.8);
          }
        case LitKind.risingStars:
          _wander(i, (dx, dy) => x += dx);
          final twinkle = reduceMotion
              ? 0.8
              : 0.7 + 0.3 * math.sin(_phase[i] + _clock * 2 * math.pi * 0.9);
          final own = _tint(i, 0xFFFFE27A);
          alpha *= _outAt(age, life, 0.4);
          _bloom(layer, x, y, _size[i] * 2.1, own,
              alpha * born * (dark ? 0.22 : 0.3));
          if (dark) {
            scale = _size[i] * 1.5 * twinkle / cell.width;
            colour = ParticleLight.mixed(own, 0xFFFFFFFF, 0.35);
          } else {
            // On a pale picture: a golden star with a light heart.
            cell = atlas.rectOf(WeatherSprite.star);
            anchor = WeatherAtlas.anchorOf(WeatherSprite.star);
            scale = _size[i] * 1.25 * twinkle / cell.width;
            _put(layer, cell, anchor, x, y, 0, scale, dayHalo(own),
                alpha * born);
            scale *= 0.62;
            colour = ParticleLight.mixed(own, 0xFFFFFFFF, 0.45);
          }
        case LitKind.dust || LitKind.smoke:
          _wander(i, (dx, dy) => x += dx * (age / life));
          final k = (age / life).clamp(0.0, 1.0);
          final grown = math.min(1.0, k / recipe.growsFor);
          final eased = 1 - (1 - grown) * (1 - grown);
          scale = _size[i] * (1 + recipe.grow * eased) / cell.width * 1.5;
          final puff = recipe.puff, rim = puff.rim;
          alpha *= rim != null
              ? _outAt(age, life, 0.5)
              : (1 - k) * (recipe.burst ? 1 : 1 - 0.3 * k);
          angle =
              _phase[i] + (reduceMotion ? 0 : (i.isEven ? 0.4 : -0.4) * age);
          final own = _tint(i, puff.colours[i % puff.colours.length]);
          for (var n = puff.dense ? 2 : 1; n > 0; n--) {
            // The dark rim lies under it, a little wider.
            final under = n > 1 && rim != null;
            _put(layer, cell, anchor, x, y, angle, under ? scale * 1.3 : scale,
                light.puff(under ? rim : own, puff), alpha * born);
          }
          // The side toward the light.
          cell = atlas.rectOf(WeatherSprite.puffEdge);
          anchor = WeatherAtlas.anchorOf(WeatherSprite.puffEdge);
          angle = light.towardLight + math.pi / 2;
          colour = light.puffEdge(own, puff);
          alpha *= 0.8;
        case LitKind.flame when recipe.stands:
          // It springs up, shrinks where it stands and flickers; its pale core inside it.
          final k = (age / life).clamp(0.0, 1.0);
          final w = _phase[i] + _clock * 2 * math.pi;
          final flicker = reduceMotion
              ? 1.0
              : 1 + 0.13 * math.sin(w * 2.3) + 0.09 * math.sin(w * 3.7 + i);
          scale = _size[i] *
              math.min(1.0, 0.3 + age / 0.25) *
              (1 + recipe.grow * k) *
              flicker /
              cell.width;
          angle = reduceMotion ? 0 : 0.17 * math.sin(w * 1.1 + i);
          alpha *= 0.95 * _outAt(age, life, 0.2);
          _put(layer, cell, anchor, x, y, angle, scale,
              flameColourAt(0.05 + 0.6 * k), alpha * born);
          scale *= 0.55;
          colour = flameColourAt(0.1 + 0.7 * k, core: true);
        case LitKind.flame:
          _wander(i, (dx, dy) => x += dx * math.min(1.0, age / life * 2));
          final k = (age / life).clamp(0.0, 1.0);
          scale = _size[i] * (1 + recipe.grow * k) / cell.width;
          // Thin out at the very end rather than blink off.
          if (k > 0.7) scale *= 1 - 0.5 * (k - 0.7) / 0.3;
          alpha *= 0.95 * _outAt(age, life, 0.4);
          angle = reduceMotion
              ? 0.15 * math.sin(_phase[i])
              : math.atan2(_vy[i], _vx[i]) + math.pi / 2;
          colour = flameColourAt(k, core: layer > 0);
        case LitKind.ember:
          _wander(i, (dx, dy) => x += dx);
          final k = (age / life).clamp(0.0, 1.0);
          scale = _size[i] * (1 - 0.5 * k) / cell.width;
          alpha *= 1 - k * k;
          colour = sparkColourAt(0.2 + 0.7 * k);
        case LitKind.drop:
          if (_what[i] == _splash) {
            putRing(_piece(layer), light,
                own: _tint(i, waterColour),
                x: x,
                y: y,
                width: _size[i],
                k: age / life,
                alpha: _stopFade);
          } else {
            putDrop(_piece(layer), light,
                own: _tint(i, waterColour),
                x: x,
                y: y,
                vx: _vx[i],
                vy: _vy[i],
                size: _size[i],
                alpha: alpha * born * _outAt(age, life, 0.1));
          }
          continue;
        case LitKind.bubble:
          _wander(i, (dx, dy) {
            x += dx;
            y += dy;
          });
          putBubble(_piece(layer), light,
              x: x,
              y: y,
              size: _size[i],
              age: age,
              life: life,
              own: _tint(i, rimOf(i)),
              angle: 0.25 * math.sin(_phase[i]),
              pops: _glints && !stands,
              alpha: alpha * born);
          continue;
        case LitKind.clump:
          _wander(i, (dx, dy) {
            x += dx;
            y += dy;
          });
          final there = born * _outAt(age, life, _melts);
          putClump(_piece(layer), light,
              own: _tint(i, snowShade),
              x: x,
              y: y,
              // It melts away rather than fading: see-through snow looks grey.
              size: _size[i] * math.sqrt(there),
              angle: _phase[i] +
                  (reduceMotion || _what[i] == _lies ? 0 : age * 1.2),
              alpha: alpha * math.min(1.0, there * 4));
          if (_glintT[i] > 0) {
            putGlint(_piece(layer), light,
                x: x,
                y: y,
                size: 9 + _size[i] * 0.3,
                alpha: born *
                    math.sin((_glintT[i] / _glintSeconds).clamp(0.0, 1.0) *
                        math.pi));
          }
          continue;
      }
      alpha *= born;
      _put(layer, cell, anchor, x, y, angle, scale, colour, alpha);
      // A flake's sparkle: a glint in the key's colour for a tenth of a second.
      if (recipe.kind == LitKind.snow && _glintT[i] > 0 && piece == null) {
        final g = atlas.rectOf(WeatherSprite.glint);
        final q =
            math.sin((_glintT[i] / _glintSeconds).clamp(0.0, 1.0) * math.pi);
        _put(layer, g, WeatherAtlas.anchorOf(WeatherSprite.glint), x, y, 0,
            (7 + _size[i] * 2.4) * 2 / g.width, light.sparkle, q);
      }
    }
  }

  /// Draws one of the atlas's sprites into [layer].
  PutPiece _piece(int layer) =>
      (sprite, x, y, angle, scale, colour, alpha) => _put(
          layer,
          atlas.rectOf(sprite),
          WeatherAtlas.anchorOf(sprite),
          x,
          y,
          angle,
          scale,
          colour,
          alpha);

  /// The share of its life at the end in which a clump of snow melts.
  static const double _melts = 0.25;

  /// How long a flake sparkles (seconds): a flake of the weather only flashes.
  double get _glintSeconds => recipe.kind == LitKind.clump ? 0.32 : 0.14;

  /// Whether the stage is dark enough that a glow is added light ([LitBlend.glow]).
  bool _dark = false;

  double get _stopFade =>
      _stopping ? (1 - _stopClock / _fade).clamp(0.0, 1.0) : 1;

  /// How much of a particle is left at [age] of [life]: it fades over the last [share].
  static double _outAt(double age, double life, double share) =>
      ((1 - age / life) / share).clamp(0.0, 1.0);

  int _tint(int i, int own) => tint.isEmpty ? own : tint[i % tint.length];

  /// Particle [i]'s wander about its way (stage units).
  void _wander(int i, void Function(double dx, double dy) move) {
    if (reduceMotion || _sway[i] == 0) return;
    final w = _phase[i] + _clock * 2 * math.pi * _swayHz[i];
    move(math.sin(w) * _sway[i], math.cos(w * 0.8) * _sway[i] * 0.6);
  }

  /// A soft bloom [width] wide, where the detail level blurs glows; under the particle's own
  /// cell.
  void _bloom(
      int layer, double x, double y, double width, int colour, double alpha) {
    if (!detail.blurredGlow) return;
    final c = atlas.rectOf(WeatherSprite.fog);
    _put(layer, c, WeatherAtlas.anchorOf(WeatherSprite.fog), x, y, 0,
        width / c.width, _dark ? colour : dayHalo(colour), alpha);
  }

  void _put(int layer, ui.Rect cell, ui.Offset anchor, double x, double y,
      double angle, double scale, int colour, double alpha) {
    final n = _drawn[layer];
    final transforms = _transforms[layer];
    if ((n + 1) * 4 > transforms.length) return;
    final scos = scale * math.cos(angle), ssin = scale * math.sin(angle);
    final o = n * 4;
    transforms
      ..[o] = scos
      ..[o + 1] = ssin
      ..[o + 2] = x - (scos * anchor.dx - ssin * anchor.dy)
      ..[o + 3] = y - (ssin * anchor.dx + scos * anchor.dy);
    _rects[layer]
      ..[o] = cell.left
      ..[o + 1] = cell.top
      ..[o + 2] = cell.right
      ..[o + 3] = cell.bottom;
    final a = (alpha.clamp(0.0, 1.0) * 255).round();
    _colours[layer][n] = a << 24 | (colour & 0x00FFFFFF);
    _drawn[layer] = n + 1;
  }

  /// What the last frame drew per layer: the sprites' count (for tests).
  @visibleForTesting
  List<int> get debugDrawn => List.unmodifiable(_drawn);

  /// The transforms the last frame drew in [layer] (RSTransforms, for tests).
  @visibleForTesting
  List<double> debugTransforms(int layer) =>
      _transforms[layer].sublist(0, _drawn[layer] * 4);

  /// The atlas cells the last frame drew in [layer] (left, top, right, bottom each, for tests).
  @visibleForTesting
  List<double> debugRects(int layer) =>
      _rects[layer].sublist(0, _drawn[layer] * 4);

  /// The colours the last frame drew in [layer] (ARGB, for tests).
  @visibleForTesting
  List<int> debugColours(int layer) =>
      _colours[layer].sublist(0, _drawn[layer]);

  /// The particles alive: where, on their way where (units a second), how old (seconds) and how
  /// large at birth (for tests).
  @visibleForTesting
  List<({ui.Offset at, ui.Offset way, double age, double life, double size})>
      get debugPuffs => [
            for (var i = 0; i < _capacity; i++)
              if (_alive[i])
                (
                  at: ui.Offset(_x[i], _y[i]),
                  way: ui.Offset(_vx[i], _vy[i]),
                  age: _age[i],
                  life: _life[i],
                  size: _size[i]
                ),
          ];

  /// Where drops spread their rings now (for tests).
  @visibleForTesting
  List<ui.Offset> get debugRings => [
        for (var i = 0; i < _capacity; i++)
          if (_alive[i] && _what[i] == _splash) ui.Offset(_x[i], _y[i]),
      ];

  /// The blend mode it draws with. A screen is drawn as plus: on the Android emulator's
  /// Impeller a `drawRawAtlas` with the advanced blend screen showed no rain at all, while the
  /// plus-blended glints showed; on a dark sky the two are nearly the same, on light paper plus
  /// shows the light a little more.
  ui.BlendMode get blendMode => switch (recipe.blend) {
        LitBlend.screen => ui.BlendMode.plus,
        LitBlend.plus => ui.BlendMode.plus,
        LitBlend.over => ui.BlendMode.srcOver,
        LitBlend.glow => _dark ? ui.BlendMode.plus : ui.BlendMode.srcOver,
      };

  final ui.Paint _paint = ui.Paint()..filterQuality = ui.FilterQuality.low;

  @override
  void render(ui.Canvas canvas) {
    final image = piece?.image ?? atlas.image;
    _paint.blendMode = blendMode;
    for (var l = 0; l < _drawn.length; l++) {
      final n = _drawn[l];
      if (n == 0) continue;
      canvas.drawRawAtlas(
        image,
        Float32List.sublistView(_transforms[l], 0, n * 4),
        Float32List.sublistView(_rects[l], 0, n * 4),
        Int32List.sublistView(_colours[l], 0, n),
        ui.BlendMode.modulate,
        null,
        _paint,
      );
    }
  }
}
