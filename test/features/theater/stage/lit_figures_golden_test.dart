// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show AudienceLimits, SpriteBox, SpriteView, StageDetail;
import 'package:kritzel_theater/features/theater/stage/domain/stage_style.dart';
import 'package:kritzel_theater/features/theater/stage/domain/theater_images.dart';
import 'package:kritzel_theater/features/theater/stage/presentation/theater_game.dart';

import '../../../support/golden.dart';
import 'scene_looks_test.dart' show catalog;

// The stage's lit figures as exact golden frames (plan figure-light-owned-by-lighting, "The
// proof that nothing looks different"): seven frames of the key's light map, the night lift,
// the figures' glows, the contour glows in pitch black, a sky body's fade and the spotlight's
// dim, compared pixel for pixel on Linux (tolerance 0). The files were written from the code
// before the figures' light moved into the part `lighting`; a frame that differs later is a
// change in how a figure is lit. The figures are made-up shapes drawn here (no fixture photo,
// no real drawing) and one placeholder.
//
// Write them on Linux with `flutter test --update-goldens <this file>` (the workflow
// `goldens.yml`, artifact `stage-goldens`); look at them anywhere with
// `KRITZEL_GOLDEN_PREVIEW=build/golden-preview/<folder> flutter test <this file>`.

const _dir = 'test/features/theater/goldens/';
const _width = 800, _height = 450;

const fox = RoleId('fox');
const hedgehog = RoleId('hedgehog');
const bird = RoleId('bird');
const ghost = RoleId('ghost');
const sun = RoleId('sun');
const moon = RoleId('moon');
const lamp = RoleId('lamp');
const torch = RoleId('torch');

CastMember _member(RoleId role) => CastMember(
    id: role, name: role.value, figure: FigureRef('fig-${role.value}'));

/// A made-up figure drawn in code: [w] × [h] pixels on a transparent ground.
Future<Uint8List> _sprite(int w, int h,
    void Function(ui.Canvas canvas, double w, double h) draw) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder), w.toDouble(), h.toDouble());
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

ui.Paint _fill(int argb) => ui.Paint()..color = ui.Color(argb);
ui.Paint _line(int argb, double width) => ui.Paint()
  ..color = ui.Color(argb)
  ..style = ui.PaintingStyle.stroke
  ..strokeWidth = width;

/// An upright fox-like figure: two legs with a gap between them, a body with a pale belly, a
/// head with ears, an eye and a mouth (the mouth's box is [_foxMouth]).
void _drawFox(ui.Canvas c, double w, double h) {
  final orange = _fill(0xFFE07B39), dark = _fill(0xFF2B1B12);
  c
    ..drawRect(ui.Rect.fromLTWH(w * 0.3, h * 0.72, w * 0.12, h * 0.28), orange)
    ..drawRect(ui.Rect.fromLTWH(w * 0.58, h * 0.72, w * 0.12, h * 0.28), orange)
    ..drawOval(ui.Rect.fromLTWH(w * 0.18, h * 0.36, w * 0.64, h * 0.44), orange)
    ..drawOval(ui.Rect.fromLTWH(w * 0.34, h * 0.46, w * 0.32, h * 0.28),
        _fill(0xFFF6E7C8))
    ..drawPath(
        ui.Path()
          ..moveTo(w * 0.22, h * 0.14)
          ..lineTo(w * 0.32, 0)
          ..lineTo(w * 0.42, h * 0.12)
          ..moveTo(w * 0.58, h * 0.12)
          ..lineTo(w * 0.68, 0)
          ..lineTo(w * 0.78, h * 0.14),
        orange)
    ..drawCircle(ui.Offset(w * 0.5, h * 0.22), w * 0.3, orange)
    ..drawCircle(ui.Offset(w * 0.62, h * 0.18), w * 0.05, dark)
    ..drawRect(ui.Rect.fromLTWH(w * 0.42, h * 0.3, w * 0.24, h * 0.04),
        _fill(0xFF8A1C1C))
    ..drawLine(ui.Offset(w * 0.3, h * 0.5), ui.Offset(w * 0.12, h * 0.62),
        _line(0xFF2B1B12, w * 0.04));
}

const _foxMouth = SpriteBox(0.4, 0.28, 0.68, 0.37);

/// A low, spiky figure with a pale face and an eye.
void _drawHedgehog(ui.Canvas c, double w, double h) {
  final spikes = ui.Path()..moveTo(0, h);
  for (var i = 0; i <= 10; i++) {
    final x = w * 0.75 * i / 10;
    final y = h * (0.2 + 0.25 * math.cos(math.pi * (i / 10 - 0.5)).abs());
    spikes
      ..lineTo(x, i.isEven ? y : y - h * 0.18)
      ..lineTo(x + w * 0.04, y);
  }
  spikes
    ..lineTo(w * 0.8, h)
    ..close();
  c
    ..drawPath(spikes, _fill(0xFF6B4A2B))
    ..drawOval(ui.Rect.fromLTWH(w * 0.55, h * 0.45, w * 0.45, h * 0.5),
        _fill(0xFFD9B98C))
    ..drawCircle(ui.Offset(w * 0.8, h * 0.62), w * 0.035, _fill(0xFF111111))
    ..drawCircle(ui.Offset(w * 0.97, h * 0.75), w * 0.03, _fill(0xFF111111));
}

/// A bird seen from above, its head to the right: wings, a tail and a head.
void _drawBird(ui.Canvas c, double w, double h) {
  final blue = _fill(0xFF3A6FD8);
  c
    ..drawOval(ui.Rect.fromLTWH(w * 0.3, 0, w * 0.3, h), _fill(0xFF6FA0F0))
    ..drawPath(
        ui.Path()
          ..moveTo(w * 0.05, h * 0.3)
          ..lineTo(w * 0.3, h * 0.5)
          ..lineTo(w * 0.05, h * 0.7)
          ..close(),
        blue)
    ..drawOval(ui.Rect.fromLTWH(w * 0.2, h * 0.3, w * 0.55, h * 0.4), blue)
    ..drawCircle(ui.Offset(w * 0.8, h * 0.5), h * 0.16, blue)
    ..drawCircle(ui.Offset(w * 0.86, h * 0.44), h * 0.04, _fill(0xFFFFFFFF));
}

/// A sun with rays.
void _drawSun(ui.Canvas c, double w, double h) {
  final centre = ui.Offset(w / 2, h / 2);
  final rays = _line(0xFFF2B705, w * 0.05);
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    c.drawLine(centre + ui.Offset(math.cos(a), math.sin(a)) * w * 0.3,
        centre + ui.Offset(math.cos(a), math.sin(a)) * w * 0.48, rays);
  }
  c
    ..drawCircle(centre, w * 0.26, _fill(0xFFFFD23F))
    ..drawCircle(
        centre + ui.Offset(-w * 0.08, -h * 0.05), w * 0.03, _fill(0xFF7A4B00));
}

/// A pale moon with darker spots.
void _drawMoon(ui.Canvas c, double w, double h) {
  c
    ..drawCircle(ui.Offset(w / 2, h / 2), w * 0.45, _fill(0xFFEDEBD8))
    ..drawCircle(ui.Offset(w * 0.38, h * 0.4), w * 0.08, _fill(0xFFC9C6AE))
    ..drawCircle(ui.Offset(w * 0.6, h * 0.62), w * 0.11, _fill(0xFFC9C6AE));
}

/// A lamp post: a pole, a lantern with a pane.
void _drawLamp(ui.Canvas c, double w, double h) {
  c
    ..drawRect(ui.Rect.fromLTWH(w * 0.44, h * 0.3, w * 0.12, h * 0.7),
        _fill(0xFF4A4A52))
    ..drawRect(ui.Rect.fromLTWH(w * 0.2, h * 0.05, w * 0.6, h * 0.28),
        _fill(0xFF33333A))
    ..drawRect(ui.Rect.fromLTWH(w * 0.28, h * 0.09, w * 0.44, h * 0.2),
        _fill(0xFFFFE9A0));
}

/// A torch: a stick and a flame.
void _drawTorch(ui.Canvas c, double w, double h) {
  c
    ..drawRect(ui.Rect.fromLTWH(w * 0.4, h * 0.35, w * 0.2, h * 0.65),
        _fill(0xFF7A4A21))
    ..drawPath(
        ui.Path()
          ..moveTo(w * 0.5, 0)
          ..quadraticBezierTo(w * 0.95, h * 0.25, w * 0.5, h * 0.38)
          ..quadraticBezierTo(w * 0.05, h * 0.25, w * 0.5, 0),
        _fill(0xFFFF7B1C))
    ..drawOval(ui.Rect.fromLTWH(w * 0.38, h * 0.15, w * 0.24, h * 0.2),
        _fill(0xFFFFE066));
}

/// The made-up figures by their figure ref; a ref outside the map has no picture (the stage
/// shows a placeholder).
class _Images implements TheaterImages {
  _Images(this.figures);

  final Map<String, FigureImage> figures;

  @override
  Future<FigureImage?> figure(FigureRef figure) async => figures[figure.id];

  @override
  Future<Uint8List?> drawing(DrawingRef drawing) async => null;

  @override
  Future<List<int>?> palette(DrawingRef drawing) async => null;

  @override
  Future<List<StageCloud>> clouds(DrawingRef drawing) async => const [];

  @override
  Future<List<StageLightSource>> lights(DrawingRef drawing) async => const [];

  @override
  Future<SpriteBox?> picture(DrawingRef drawing) async => null;

  @override
  Future<List<String>> setting(DrawingRef drawing) async => const [];
}

/// Advances the game by [seconds] in fixed 60 fps steps, letting completions run between them.
Future<void> _advance(TheaterGame game, double seconds) async {
  final steps = (seconds * 60).round();
  for (var i = 0; i < steps; i++) {
    game.update(1 / 60);
    await Future<void>.delayed(Duration.zero);
  }
  await Future<void>.delayed(Duration.zero);
}

/// The game's frame as a PNG at 800 × 450 pixels.
Future<Uint8List> _frame(TheaterGame game) async {
  final recorder = ui.PictureRecorder();
  game.render(ui.Canvas(recorder));
  final image = await recorder.endRecording().toImage(_width, _height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, FigureImage> images;

  setUpAll(() async {
    images = {
      'fig-fox':
          FigureImage(await _sprite(120, 200, _drawFox), mouth: _foxMouth),
      'fig-hedgehog': FigureImage(await _sprite(160, 110, _drawHedgehog)),
      'fig-bird': FigureImage(await _sprite(140, 90, _drawBird),
          orientation: const SpriteOrientation(SpriteView.top, 0)),
      'fig-sun': FigureImage(await _sprite(100, 100, _drawSun),
          light: LightWords('sun')),
      'fig-moon': FigureImage(await _sprite(90, 90, _drawMoon),
          light: LightWords('moon')),
      'fig-lamp': FigureImage(await _sprite(60, 180, _drawLamp),
          light: LightWords('lamp')),
      'fig-torch': FigureImage(await _sprite(50, 140, _drawTorch),
          light: LightWords('fire')),
    };
  });

  /// A stage with [cast] playing [scene]: reduced motion (unless [motion]), the bundled looks
  /// as written (an adult audience), the scene begun and settled for 1.5 s.
  Future<TheaterGame> stage(List<RoleId> cast, Scene scene,
      {SpeakerCueStyle cue = SpeakerCueStyle.none,
      StageDetail detail = StageDetail.full,
      bool motion = false}) async {
    final game = await initializeGame(() => TheaterGame(
          cast: [for (final role in cast) _member(role)],
          scenes: [scene],
          images: _Images(images),
          cueStyle: cue,
        )..useLooks(catalog, limits: AudienceLimits.asWritten));
    game
      ..onGameResize(Vector2(_width.toDouble(), _height.toDouble()))
      ..reduceMotion = !motion
      ..detail = detail;
    await game.beginScene(0, scene);
    await _advance(game, 1.5);
    return game;
  }

  Scene scene(String id, SceneLook look, List<Placement> onStage) =>
      Scene(id: id, transition: const Cut(), look: look, onStage: onStage);

  // Morning, the key from the left: a fox, a hedgehog facing left (mirrored), a bird from
  // above and a placeholder.
  Scene morning() => scene(
        'morning',
        SceneLook(time: const LookId('morning'), weather: LookIds.clear),
        const [
          Placement(role: fox, at: StagePoint(0.2, 0.85)),
          Placement(
              role: hedgehog, at: StagePoint(0.45, 0.88), facing: Facing.left),
          Placement(role: bird, at: StagePoint(0.65, 0.6)),
          Placement(role: ghost, at: StagePoint(0.85, 0.85)),
        ],
      );
  const morningCast = [fox, hedgehog, bird, ghost];

  for (final (name, detail) in const [
    ('lit-morning-full', StageDetail.full),
    ('lit-morning-lean', StageDetail.lean),
    ('lit-morning-minimal', StageDetail.minimal),
  ]) {
    test('$name: the key\'s light map at ${detail.name}', () async {
      final game = await stage(morningCast, morning(), detail: detail);
      await expectImageGolden(await _frame(game), name,
          dir: _dir, tolerance: 0);
    });
  }

  test('night-lift-glows: the lift on art and mouth, both glow kinds mid-fade',
      () async {
    final game = await stage(
      [fox, lamp, hedgehog],
      scene('night',
          SceneLook(time: LookIds.night, weather: LookIds.clear), const [
        Placement(role: fox, at: StagePoint(0.25, 0.85)),
        Placement(role: lamp, at: StagePoint(0.55, 0.85)),
        Placement(
            role: hedgehog, at: StagePoint(0.8, 0.88), facing: Facing.left),
      ]),
    );
    // The mouth open by hand (a talking mouth moves by chance): the lift must reach it too.
    final mouth = game.figures[fox]!
        .descendants()
        .whereType<SpriteComponent>()
        .singleWhere((c) => c.anchor == Anchor.topCenter);
    mouth.scale.y = 1.3;
    // The lamp's own glow goes out, a magic glow on the hedgehog comes in: both mid-fade.
    await game
        .effect(const GlowStep(RoleTarget(lamp), strength: LookStrength.off));
    await game.effect(const GlowStep(RoleTarget(hedgehog),
        colour: LookId('blue'), strength: LookStrength.strong));
    await _advance(game, 0.4);
    await expectImageGolden(await _frame(game), 'night-lift-glows',
        dir: _dir, tolerance: 0);
  });

  test(
      'pitch-black-contours: the contour glows, the speaker\'s stronger, a torch',
      () async {
    final game = await stage(
      [fox, hedgehog, bird, torch],
      scene('black', SceneLook(time: const LookId('pitchBlack')), const [
        Placement(role: fox, at: StagePoint(0.2, 0.85)),
        Placement(
            role: hedgehog, at: StagePoint(0.45, 0.88), facing: Facing.left),
        Placement(role: torch, at: StagePoint(0.85, 0.85)),
        Placement(role: bird, at: StagePoint(0.72, 0.62)),
      ]),
    );
    game.showCaption(const Caption(speakerName: 'fox', text: 'Hm?', role: fox));
    await _advance(game, 0.5);
    await expectImageGolden(await _frame(game), 'pitch-black-contours',
        dir: _dir, tolerance: 0);
  });

  test('dusk-sky-body-fade: a sun fading out, a moon fading in', () async {
    final game = await stage(
      [fox, sun, moon],
      scene('dusk',
          SceneLook(time: const LookId('noon'), weather: LookIds.clear), const [
        Placement(role: fox, at: StagePoint(0.45, 0.85)),
        Placement(role: sun, at: StagePoint(0.8, 0.25)),
        Placement(role: moon, at: StagePoint(0.15, 0.25)),
      ]),
      motion: true,
    );
    game.effect(LookStep(time: LookIds.night)).ignore();
    await _advance(game, 0.5);
    await expectImageGolden(await _frame(game), 'dusk-sky-body-fade',
        dir: _dir, tolerance: 0);
  });

  test('dimmed-sunset: a spotlight on one figure, the others dimmed', () async {
    final game = await stage(
      [fox, hedgehog, bird],
      scene(
          'sunset',
          SceneLook(time: const LookId('sunset'), weather: LookIds.clear),
          const [
            Placement(role: fox, at: StagePoint(0.25, 0.85)),
            Placement(
                role: hedgehog,
                at: StagePoint(0.55, 0.88),
                facing: Facing.left),
            Placement(role: bird, at: StagePoint(0.8, 0.6)),
          ]),
      cue: SpeakerCueStyle.spotlight,
    );
    game.showCaption(
        const Caption(speakerName: 'hedgehog', text: 'Look!', role: hedgehog));
    game.figures[fox]!.setDimmed(true);
    game.figures[bird]!.setDimmed(true);
    await _advance(game, 0.5);
    await expectImageGolden(await _frame(game), 'dimmed-sunset',
        dir: _dir, tolerance: 0);
  });
}
