// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';

import '../../effects/effects.dart';
import '../domain/lit_paper.dart';
import '../domain/weather_recipes.dart';
import 'lit_field.dart';

/// The side of a piece an edge shines on.
enum _Side { left, right, top, bottom }

/// The turning frames of the paper pieces (plan effect-looks, T2), drawn once from paths: per
/// piece eight bodies of half a turn (white paper with a soft curl and a darker outline, a fold
/// or a vein on the front) and, for the four widths the frames have, one light edge per side
/// with the shade across from it. A renderer colours the cells per piece. The owner disposes
/// [image].
final class LitPaperAtlas {
  LitPaperAtlas._(this.image, this._kinds);

  /// One cell's size (pixels) and the gap around its drawing.
  static const double cell = 64;
  static const double _pad = 3;
  static const int _columns = 24; // 8 bodies + 4 × 4 edges

  /// How many cells of [_columns] a row holds.
  static const int _extraRow = 1;

  final ui.Image image;
  final List<PaperPiece>? _kinds;

  /// The atlas of every piece drawn in code.
  factory LitPaperAtlas.build() =>
      LitPaperAtlas._bake(PaperPiece.values, (canvas, kind, squeeze, back) {
        final path = _squeezed(paperPath(kind!), squeeze);
        final box = path.getBounds();
        canvas.drawPath(
            path,
            ui.Paint()
              ..shader = ui.Gradient.linear(box.centerLeft, box.centerRight, [
                const ui.Color(0xFFEAEAEA),
                const ui.Color(0xFFFFFFFF),
                const ui.Color(0xFFF0F0F0),
              ], const [
                0,
                0.45,
                1
              ]));
        if (!back) {
          final fold = ui.Paint()
            ..color = const ui.Color(0x50000000)
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..strokeCap = ui.StrokeCap.round;
          if (kind == PaperPiece.leaf) {
            canvas.drawPath(
                _squeezed(
                    ui.Path()
                      ..moveTo(32, 58)
                      ..lineTo(32, 14)
                      ..moveTo(32, 44)
                      ..lineTo(22, 34)
                      ..moveTo(32, 44)
                      ..lineTo(42, 34)
                      ..moveTo(32, 32)
                      ..lineTo(25, 24)
                      ..moveTo(32, 32)
                      ..lineTo(39, 24),
                    squeeze),
                fold);
          }
        }
        canvas.drawPath(
            path,
            ui.Paint()
              ..color = const ui.Color(0x8C000000)
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeJoin = ui.StrokeJoin.round);
      }, (canvas, kind, squeeze, toLight) {
        final path = _squeezed(paperPath(kind!), squeeze);
        final rim = ui.Path.combine(
            ui.PathOperation.difference, path, path.shift(toLight * -2.8));
        canvas
          ..save()
          ..clipPath(path)
          ..drawRect(const ui.Rect.fromLTWH(0, 0, cell, cell),
              _shadePaint(path.getBounds(), toLight))
          ..restore()
          ..drawPath(rim, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
      });

  /// The atlas of a family's own sprite ([source] pixels of [image], the caller's), turned and
  /// lit like the pieces.
  factory LitPaperAtlas.sprite(
      {required ui.Image image, required ui.Rect source}) {
    const room = cell - 2 * _pad;
    final fit = math.min(room / source.width, room / source.height);
    final w = source.width * fit, h = source.height * fit;
    void sprite(ui.Canvas canvas, double squeeze, ui.Paint paint) =>
        canvas.drawImageRect(
            image,
            source,
            ui.Rect.fromCenter(
                center: const ui.Offset(cell / 2, cell / 2),
                width: w * squeeze,
                height: h),
            paint..filterQuality = ui.FilterQuality.medium);
    return LitPaperAtlas._bake(null, (canvas, _, squeeze, back) {
      sprite(canvas, squeeze, ui.Paint());
    }, (canvas, _, squeeze, toLight) {
      const all = ui.Rect.fromLTWH(0, 0, cell, cell);
      final bounds =
          ui.Rect.fromCenter(center: all.center, width: w * squeeze, height: h);
      // The shade, kept inside the sprite; then its silhouette in white without the part a
      // step away from the light covers.
      canvas.saveLayer(all, ui.Paint());
      sprite(canvas, squeeze, ui.Paint());
      canvas
        ..drawRect(
            all, _shadePaint(bounds, toLight)..blendMode = ui.BlendMode.srcIn)
        ..restore()
        ..saveLayer(all, ui.Paint());
      sprite(
          canvas,
          squeeze,
          ui.Paint()
            ..colorFilter = const ui.ColorFilter.mode(
                ui.Color(0xFFFFFFFF), ui.BlendMode.srcIn));
      canvas.translate(-toLight.dx * 2.4, -toLight.dy * 2.4);
      sprite(canvas, squeeze, ui.Paint()..blendMode = ui.BlendMode.dstOut);
      canvas.restore();
    });
  }

  static ui.Paint _shadePaint(ui.Rect box, ui.Offset toLight) {
    final half = ui.Offset(box.width / 2, box.height / 2);
    final at = ui.Offset(toLight.dx * half.dx, toLight.dy * half.dy);
    return ui.Paint()
      ..shader =
          ui.Gradient.linear(box.center + at * 0.2, box.center - at, const [
        ui.Color(0x00000000),
        ui.Color(0x40000000),
      ]);
  }

  static LitPaperAtlas _bake(
      List<PaperPiece>? kinds,
      void Function(ui.Canvas, PaperPiece?, double squeeze, bool back) body,
      void Function(ui.Canvas, PaperPiece?, double squeeze, ui.Offset toLight)
          edge) {
    final rows = kinds ?? const <PaperPiece?>[null];
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    void at(int column, int row, void Function() draw) {
      canvas
        ..save()
        ..translate(column * cell, row * cell);
      draw();
      canvas.restore();
    }

    for (final (row, kind) in rows.indexed) {
      for (var f = 0; f < paperFrames; f++) {
        at(f, row, () => body(canvas, kind, paperSqueeze(f), paperBack(f)));
      }
      for (var f = 0; f < paperFrames ~/ 2; f++) {
        for (final side in _Side.values) {
          at(paperFrames + f * 4 + side.index, row,
              () => edge(canvas, kind, paperSqueeze(f), _towards(side)));
        }
      }
    }
    // The last row: the glint and the soft glow.
    const c = ui.Offset(cell / 2, cell / 2);
    const white = ui.Color(0xFFFFFFFF), clear = ui.Color(0x00FFFFFF);
    at(0, rows.length, () {
      for (final d in const [ui.Offset(30, 0), ui.Offset(0, 30)]) {
        canvas.drawLine(
            c - d,
            c + d,
            ui.Paint()
              ..strokeWidth = 2.4
              ..shader = ui.Gradient.linear(
                  c - d, c + d, const [clear, white, clear], const [0, .5, 1]));
      }
      canvas.drawCircle(c, 12,
          ui.Paint()..shader = ui.Gradient.radial(c, 12, const [white, clear]));
    });
    at(1, rows.length, () {
      canvas.drawCircle(
          c,
          32,
          ui.Paint()
            ..shader = ui.Gradient.radial(
                c,
                32,
                [white, white.withValues(alpha: 0.4), clear],
                const [0, 0.45, 1]));
    });
    final picture = recorder.endRecording();
    try {
      return LitPaperAtlas._(
          picture.toImageSync((_columns * cell).toInt(),
              ((rows.length + _extraRow) * cell).toInt()),
          kinds);
    } finally {
      picture.dispose();
    }
  }

  static ui.Offset _towards(_Side side) => switch (side) {
        _Side.left => const ui.Offset(-1, 0),
        _Side.right => const ui.Offset(1, 0),
        _Side.top => const ui.Offset(0, -1),
        _Side.bottom => const ui.Offset(0, 1),
      };

  int _row(PaperPiece kind) => _kinds?.indexOf(kind) ?? 0;
  static ui.Rect _at(int column, int row) =>
      ui.Rect.fromLTWH(column * cell, row * cell, cell, cell);

  /// The body of [kind] in turning frame [frame].
  ui.Rect body(PaperPiece kind, int frame) => _at(frame, _row(kind));

  ui.Rect _edge(PaperPiece kind, int frame, _Side side) => _at(
      paperFrames +
          (paperBack(frame) ? paperFrames - 1 - frame : frame) * 4 +
          side.index,
      _row(kind));

  /// The edge toward the light on the right ([positive]) or left of [kind] in [frame].
  ui.Rect edgeAcross(PaperPiece kind, int frame, {required bool positive}) =>
      _edge(kind, frame, positive ? _Side.right : _Side.left);

  /// The edge toward the light at the bottom ([positive]) or top of [kind] in [frame].
  ui.Rect edgeUpright(PaperPiece kind, int frame, {required bool positive}) =>
      _edge(kind, frame, positive ? _Side.bottom : _Side.top);

  ui.Rect get glint => _at(0, _kinds?.length ?? 1);
  ui.Rect get glow => _at(1, _kinds?.length ?? 1);

  void dispose() => image.dispose();
}

ui.Path _squeezed(ui.Path path, double squeeze) =>
    path.transform(Float64List.fromList([
      squeeze, 0, 0, 0, //
      0, 1, 0, 0, //
      0, 0, 1, 0, //
      LitPaperAtlas.cell / 2 * (1 - squeeze), 0, 0, 1,
    ]));

/// The outline of [piece] in a 64 × 64 box.
ui.Path paperPath(PaperPiece piece) {
  switch (piece) {
    case PaperPiece.heart:
      return ui.Path()
        ..moveTo(32, 57)
        ..cubicTo(14, 44, 6, 34, 6, 22)
        ..cubicTo(6, 12, 13, 7, 20, 7)
        ..cubicTo(26, 7, 30, 11, 32, 16)
        ..cubicTo(34, 11, 38, 7, 44, 7)
        ..cubicTo(51, 7, 58, 12, 58, 22)
        ..cubicTo(58, 34, 50, 44, 32, 57)
        ..close();
    case PaperPiece.leaf:
      return ui.Path()
        ..moveTo(32, 60)
        ..cubicTo(4, 48, 8, 20, 32, 4)
        ..cubicTo(56, 20, 60, 48, 32, 60)
        ..close();
    case PaperPiece.scrap:
      return ui.Path()
        ..addPolygon(const [
          ui.Offset(13, 12),
          ui.Offset(50, 9),
          ui.Offset(52, 52),
          ui.Offset(15, 55),
        ], true);
    case PaperPiece.star:
      return ui.Path()
        ..addPolygon([
          for (var i = 0; i < 10; i++)
            const ui.Offset(32, 34) +
                ui.Offset.fromDirection(
                    -math.pi / 2 + i * math.pi / 5, i.isEven ? 28 : 13),
        ], true);
    case PaperPiece.dot:
      return ui.Path()
        ..addOval(
            ui.Rect.fromCircle(center: const ui.Offset(32, 32), radius: 22));
  }
}

/// A field of lit paper (plan effect-looks, T2): pieces that fly from [area] along
/// [directionDeg], turn in the air on the [atlas]'s frames and take the scene's [light]: a lit
/// and a dark side, a bright edge toward the key (the moon's cool one at night), a short glint as
/// a piece faces the light (where the detail level has glints) and, for hearts, a soft glow in
/// the dark. The whole field draws in one `drawRawAtlas` call.
///
/// The frames shown follow [detail] (8, 4 or 2 a half turn); the pieces come out of the shared
/// [budget]. Under [reduceMotion] a few pieces stand still and only fade. A burst ends by
/// itself, a stream runs until [stop] or its [duration].
class LitPaper extends PositionComponent implements LitField {
  LitPaper({
    required this.recipe,
    required this.area,
    required LitPaperAtlas Function() atlas,
    required ParticleLight Function() light,
    this.colours = const [],
    this.directionDeg = 90,
    ParticleBudget? budget,
    this.detail = DetailBudget.full,
    this.intensity = 1,
    this.reduceMotion = false,
    this.duration,
    this.pace = 1,
    this.ownsAtlas = false,
    this.emitter,
    this.startsEmpty = false,
    ui.Rect? bounds,
    int seed = 0,
    super.priority,
  })  : _light = light,
        _atlasOf = atlas,
        budget = budget ?? ParticleBudget(),
        bounds = bounds ?? area,
        _random = math.Random(seed),
        super(position: Vector2.zero());

  final PaperRecipe recipe;

  /// Where the pieces start (stage units).
  final ui.Rect area;

  /// Where they may fly before they are gone.
  final ui.Rect bounds;

  /// ARGB colours; empty: white paper (a sprite in its own colours).
  final List<int> colours;
  final double directionDeg;
  final ParticleBudget budget;
  final DetailBudget detail;
  final double intensity;
  final bool reduceMotion;
  final double? duration;

  /// How fast it plays (the story's mood: 1.4 an exciting story, 0.7 a calm one); [duration]
  /// stays in seconds.
  final double pace;

  /// Where the next piece starts and what it is carried along with (stage units, a second);
  /// null: none starts now. It overrides [area].
  final ({ui.Offset at, ui.Offset carried})? Function()? emitter;

  /// Whether a stream starts with nothing in the air (a material that begins).
  final bool startsEmpty;

  /// Whether the atlas is this field's own (a sprite's), to dispose with it.
  final bool ownsAtlas;
  final LitPaperAtlas Function() _atlasOf;
  final ParticleLight Function() _light;
  final math.Random _random;

  /// Pieces standing still under reduced motion.
  static const int stillCount = 8;
  static const double _fade = 0.3;

  /// The most cells one piece draws: its glow, its body, two edges and its glint.
  static const int _cells = 5;

  late final LitPaperAtlas _atlas;
  late final int _target;
  late final Float32List _x, _y, _vx, _vy, _angle, _spin, _turn, _turnV;
  late final Float32List _size, _age, _life, _phase;
  late final Int32List _pick;
  late final List<bool> _alive;
  late final Float32List _transforms, _rects;
  late final Int32List _colours;
  int _drawn = 0;
  double _clock = 0, _stopClock = 0;

  /// What a stream owes: a material that begins shows its first piece at once.
  late double _debt = startsEmpty ? 1 : 0;
  bool _stopping = false;

  /// How many of a burst's pieces have started.
  int _started = 0;

  /// [duration] on the field's own clock.
  double? get _ends => duration == null ? null : duration! * pace;

  @override
  int get alive => isLoaded ? _alive.where((a) => a).length : 0;

  /// The pieces it keeps alive at most.
  int get target => _target;

  @override
  bool get stopping => _stopping;

  @override
  void stop() => _stopping = true;

  @override
  Future<void> onLoad() async {
    _atlas = _atlasOf();
    final wanted = recipe.countAt(intensity);
    _target = reduceMotion ? math.min(stillCount, wanted) : wanted;
    final n = _target;
    Float32List f() => Float32List(n);
    _x = f();
    _y = f();
    _vx = f();
    _vy = f();
    _angle = f();
    _spin = f();
    _turn = f();
    _turnV = f();
    _size = f();
    _age = f();
    _life = f();
    _phase = f();
    _pick = Int32List(n);
    _alive = List.filled(n, false);
    _transforms = Float32List(n * _cells * 4);
    _rects = Float32List(n * _cells * 4);
    _colours = Int32List(n * _cells);
    if (!recipe.burst && !reduceMotion && emitter == null && !startsEmpty) {
      for (var i = 0; i < (n * 0.6).round(); i++) {
        _spawn(prewarm: true);
      }
    }
  }

  @override
  void onRemove() {
    budget.give(alive);
    _alive.fillRange(0, _alive.length, false);
    if (ownsAtlas) _atlas.dispose();
    super.onRemove();
  }

  double _between((double, double) r) =>
      r.$1 + _random.nextDouble() * (r.$2 - r.$1);
  double _either(double amount) => (_random.nextDouble() * 2 - 1) * amount;

  bool _spawn({bool prewarm = false}) {
    final emitted = emitter?.call();
    if (emitter != null && emitted == null) return false;
    final i = _alive.indexOf(false);
    if (i < 0 || !budget.take()) return false;
    _alive[i] = true;
    final a = (directionDeg + _either(recipe.spreadDeg / 2)) * math.pi / 180;
    final speed = _between(recipe.speed);
    _x[i] = area.left + _random.nextDouble() * area.width;
    _y[i] = area.top + _random.nextDouble() * area.height;
    _vx[i] = math.cos(a) * speed;
    _vy[i] = math.sin(a) * speed;
    if (emitted != null) {
      _x[i] = emitted.at.dx;
      _y[i] = emitted.at.dy;
      _vx[i] += emitted.carried.dx;
      _vy[i] += emitted.carried.dy;
    }
    _size[i] = _between(recipe.size);
    _life[i] = _between(recipe.life);
    _age[i] = 0;
    _phase[i] = _random.nextDouble() * math.pi * 2;
    _pick[i] = _random.nextInt(1 << 20);
    _angle[i] = _either(0.6);
    _spin[i] = _either(recipe.spin);
    _turn[i] = _random.nextDouble() * math.pi * 2;
    _turnV[i] =
        _between(recipe.turnHz) * 2 * math.pi * (_random.nextBool() ? 1 : -1);
    if (reduceMotion) {
      _vx[i] = _vy[i] = _spin[i] = _turnV[i] = 0;
      _turn[i] = _either(0.7);
      if (emitted != null) return true;
      // Still where they can be seen: spread around the start, on the stage.
      const stage =
          ui.Rect.fromLTWH(0, 0, StageGeometry.width, StageGeometry.height);
      final box = area.shortestSide < 60 ? area.inflate(90) : area;
      final seen = box.intersect(stage);
      final at = seen.isEmpty || area.longestSide > 700 ? stage : seen;
      _x[i] = at.left + _random.nextDouble() * at.width;
      _y[i] = at.top + _random.nextDouble() * at.height;
    } else if (prewarm) {
      final t = _random.nextDouble() * _life[i] * 0.9;
      _age[i] = t;
      _x[i] += _vx[i] * t;
      _y[i] += _vy[i] * t + recipe.gravity * t * t / 2;
    }
    return true;
  }

  @override
  void update(double dt) => _advance(dt * pace);

  void _advance(double dt) {
    _clock += dt;
    if (!_stopping) {
      if (recipe.burst || (reduceMotion && emitter == null)) {
        final window = reduceMotion ? 0 : recipe.window;
        final due = window <= 0
            ? _target
            : math.min(_target, (_clock / window * _target).ceil());
        while (_started < due) {
          _started++;
          _spawn();
        }
        final ends = _ends ?? (recipe.burst ? window + recipe.life.$2 : null);
        if (ends != null && _clock >= ends) _stopping = true;
      } else {
        _debt = math.min(
            4, _debt + dt * _target * 3 / (recipe.life.$1 + recipe.life.$2));
        while (_debt >= 1) {
          _debt -= 1;
          if (!_spawn()) break;
        }
        if (_ends case final ends? when _clock >= ends) _stopping = true;
      }
    }
    if (_stopping) _stopClock += dt;
    final keep = math.max(0.0, 1 - recipe.drag * dt);
    final over = _stopping && _stopClock >= _fade;
    var died = 0;
    for (var i = 0; i < _alive.length; i++) {
      if (!_alive[i]) continue;
      _age[i] += dt;
      if (!reduceMotion) {
        _vx[i] *= keep;
        _vy[i] = _vy[i] * keep + recipe.gravity * dt;
        _x[i] += _vx[i] * dt;
        _y[i] += _vy[i] * dt;
        _angle[i] += _spin[i] * dt;
        _turn[i] += _turnV[i] * dt;
      }
      final s = _size[i];
      final gone = (!reduceMotion || emitter != null) &&
          (_age[i] >= _life[i] ||
              _y[i] - s > bounds.bottom + 40 ||
              _x[i] - s > bounds.right + 200 ||
              _x[i] + s < bounds.left - 200);
      if (gone || over) {
        _alive[i] = false;
        died++;
      }
    }
    budget.give(died);
    if (over) {
      _drawn = 0;
      removeFromParent();
      return;
    }
    _rebuild();
  }

  void _rebuild() {
    final light = _light();
    final dark = light.darkness;
    final glows = recipe.nightGlow && detail.blurredGlow && dark > 0.25;
    final glints = detail.glints && !reduceMotion;
    _drawn = 0;
    for (var i = 0; i < _alive.length; i++) {
      if (!_alive[i]) continue;
      final piece = recipe.pieces[_pick[i] % recipe.pieces.length];
      final own = colours.isEmpty
          ? 0xFFFFFFFF
          : colours[(_pick[i] ~/ 7) % colours.length];
      final age = _age[i];
      var alpha = math.min(1.0, age / (recipe.burst ? 0.12 : _fade));
      if (!reduceMotion || emitter != null) {
        // A burst thins out; a stream's piece stays opaque paper to its last moment.
        final out = recipe.burst ? _life[i] * 0.3 : _fade;
        alpha *= ((_life[i] - age) / out).clamp(0.0, 1.0);
      }
      if (_stopping) alpha *= (1 - _stopClock / _fade).clamp(0.0, 1.0);
      var x = _x[i];
      var angle = _angle[i];
      if (recipe.sway > 0 && !reduceMotion) {
        final w = _phase[i] + _clock * 2 * math.pi * recipe.swayHz;
        x += recipe.sway * math.sin(w);
        angle += 0.25 * math.cos(w);
      }
      final y = _y[i];
      final turn = paperTurn(_turn[i]);
      final frame = paperFrameAt(turn, detail.level);
      final shade = paperShade(own, turn, angle, light);
      final scale = _size[i] / LitPaperAtlas.cell;
      if (glows) {
        _put(_atlas.glow, x, y, 0, scale * 2.6, own, alpha * 0.17 * dark);
      }
      _put(_atlas.body(piece, frame), x, y, angle, scale, shade.body, alpha);
      final a = alpha * shade.edgeAlpha;
      _put(_atlas.edgeAcross(piece, frame, positive: shade.right > 0), x, y,
          angle, scale, shade.edge, a * shade.right.abs());
      _put(_atlas.edgeUpright(piece, frame, positive: shade.down > 0), x, y,
          angle, scale, shade.edge, a * shade.down.abs());
      if (glints && shade.glint > 0.02) {
        _put(_atlas.glint, x, y, 0, scale * 1.5, 0xFFFFFFFF,
            alpha * shade.glint);
      }
    }
  }

  void _put(ui.Rect cell, double x, double y, double angle, double scale,
      int colour, double alpha) {
    final a = (alpha.clamp(0.0, 1.0) * 255).round();
    if (a < 3) return;
    const half = LitPaperAtlas.cell / 2;
    final scos = scale * math.cos(angle), ssin = scale * math.sin(angle);
    final o = _drawn * 4;
    _transforms
      ..[o] = scos
      ..[o + 1] = ssin
      ..[o + 2] = x - (scos - ssin) * half
      ..[o + 3] = y - (ssin + scos) * half;
    _rects
      ..[o] = cell.left
      ..[o + 1] = cell.top
      ..[o + 2] = cell.right
      ..[o + 3] = cell.bottom;
    _colours[_drawn] = a << 24 | (colour & 0xFFFFFF);
    _drawn++;
  }

  /// The cells drawn in the last frame, their transforms and colours (for tests).
  @visibleForTesting
  int get debugDrawn => _drawn;
  @visibleForTesting
  List<double> get debugTransforms => _transforms.sublist(0, _drawn * 4);
  @visibleForTesting
  List<double> get debugRects => _rects.sublist(0, _drawn * 4);
  @visibleForTesting
  List<int> get debugColours => _colours.sublist(0, _drawn);

  /// The pieces' places now (for tests).
  @visibleForTesting
  List<ui.Offset> get debugPieces => [
        for (var i = 0; i < _alive.length; i++)
          if (_alive[i]) ui.Offset(_x[i], _y[i]),
      ];

  static final ui.Paint _paint = ui.Paint()
    ..filterQuality = ui.FilterQuality.low;

  @override
  void render(ui.Canvas canvas) {
    if (_drawn == 0) return;
    canvas.drawRawAtlas(
      _atlas.image,
      Float32List.sublistView(_transforms, 0, _drawn * 4),
      Float32List.sublistView(_rects, 0, _drawn * 4),
      Int32List.sublistView(_colours, 0, _drawn),
      ui.BlendMode.modulate,
      null,
      _paint,
    );
  }
}
