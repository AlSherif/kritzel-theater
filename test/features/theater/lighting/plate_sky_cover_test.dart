// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/lighting/domain/sky_patch.dart';
import 'package:kritzel_theater/features/theater/lighting/presentation/plate_sky_cover.dart';

typedef Edges = ({bool left, bool top, bool right, bool bottom});

const noEdges = (left: false, top: false, right: false, bottom: false);

/// A canvas that only notes what is drawn on it.
class RecordingCanvas implements ui.Canvas {
  final List<Invocation> calls = [];

  @override
  dynamic noSuchMethod(Invocation invocation) => calls.add(invocation);
}

class FailedBake implements ui.PictureRasterizationException {
  @override
  String get message => 'no GPU context';

  @override
  StackTrace? get stack => null;
}

/// A canvas on which every image turns out not to have been rasterized.
class FailingCanvas implements ui.Canvas {
  FailingCanvas([this.behind]);

  /// What draws everything but the images; null: nothing else may be drawn.
  final ui.Canvas? behind;
  ui.Image? image;

  @override
  void drawImageRect(ui.Image image, ui.Rect src, ui.Rect dst, ui.Paint paint) {
    this.image = image;
    throw FailedBake();
  }

  @override
  void save() => behind!.save();

  @override
  void restore() => behind!.restore();

  @override
  void clipRect(ui.Rect rect,
          {ui.ClipOp clipOp = ui.ClipOp.intersect, bool doAntiAlias = true}) =>
      behind!.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);

  @override
  void drawRect(ui.Rect rect, ui.Paint paint) => behind!.drawRect(rect, paint);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ui.Image> decoded(Uint8List rgba, int width, int height) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
      rgba, width, height, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

/// A made-up sky of 200 × 160 pixels that changes from side to side and from top to bottom.
Uint8List sky() {
  final out = Uint8List(200 * 160 * 4);
  for (var y = 0; y < 160; y++) {
    for (var x = 0; x < 200; x++) {
      out.setAll(
          (y * 200 + x) * 4, [60 + x ~/ 2, 120 + y ~/ 3, 235 - x ~/ 4, 255]);
    }
  }
  return out;
}

/// The box in the sky's pixels every cover here takes its colours from.
const source = ui.Rect.fromLTRB(60, 40, 120, 100);

Future<PlateSkyCover> coverOf(Vector2 size,
    {Edges atEdge = noEdges, ui.Rect source = source}) async {
  final image = await decoded(sky(), 200, 160);
  final cover = PlateSkyCover(
      image: image,
      pixels: drawingPixels(image),
      source: source,
      atEdge: atEdge,
      position: Vector2.zero(),
      size: size);
  await cover.onLoad();
  addTearDown(() {
    cover.onRemove();
    image.dispose();
  });
  return cover;
}

/// The room around the cover in [shot], in the component's units.
const room = 20.0;

/// What [draw] paints over red paper, [scale] screen pixels per unit, as RGBA bytes;
/// the cover's top left corner lies at ([room], [room]).
Future<({Uint8List rgba, int width, int height})> shot(
    Vector2 size, double scale, void Function(ui.Canvas canvas) draw) async {
  final width = ((size.x + 2 * room) * scale).round();
  final height = ((size.y + 2 * room) * scale).round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xFFC81E1E), ui.BlendMode.src)
    ..scale(scale)
    ..translate(room, room);
  draw(canvas);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData();
  image.dispose();
  return (rgba: data!.buffer.asUint8List(), width: width, height: height);
}

/// The cover as it was drawn before it was baked: blurred anew on the screen, in its pixels.
Future<void Function(ui.Canvas)> drawnDirectly(
    Vector2 size, Edges atEdge, double hidden) async {
  final patch = await decoded(
      skyPatch(sky(), 200, 160,
          left: source.left.round(),
          top: source.top.round(),
          right: source.right.round(),
          bottom: source.bottom.round())!,
      skyPatchGrid,
      skyPatchGrid);
  final feather = math.min(size.x, size.y) *
      (skyCoverMargin / (1 + 2 * skyCoverMargin)) /
      3;
  final soft = feather * 0.5, past = feather * 3;
  return (canvas) {
    canvas
      ..save()
      ..clipRect(ui.Rect.fromLTRB(
          atEdge.left ? 0 : -past,
          atEdge.top ? 0 : -past,
          atEdge.right ? size.x : size.x + past,
          atEdge.bottom ? size.y : size.y + past))
      ..drawRect(
          ui.Rect.fromLTRB(
              atEdge.left ? -past : soft,
              atEdge.top ? -past : soft,
              atEdge.right ? size.x + past : size.x - soft,
              atEdge.bottom ? size.y + past : size.y - soft),
          ui.Paint()
            ..shader = ui.ImageShader(
                patch,
                ui.TileMode.clamp,
                ui.TileMode.clamp,
                Float64List.fromList([
                  size.x / skyPatchGrid, 0, 0, 0, //
                  0, size.y / skyPatchGrid, 0, 0,
                  0, 0, 1, 0,
                  0, 0, 0, 1,
                ]),
                filterQuality: ui.FilterQuality.medium)
            ..color = ui.Color.fromRGBO(0, 0, 0, hidden)
            ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, feather))
      ..restore();
  };
}

void main() {
  test('the cover is built once, not per frame, and again for a new size',
      () async {
    final cover = await coverOf(Vector2(120, 90));
    ui.Image drawnIn(RecordingCanvas canvas) {
      final call = canvas.calls.single;
      expect(call.memberName, #drawImageRect);
      expect((call.positionalArguments[3] as ui.Paint).maskFilter, isNull);
      return call.positionalArguments[0] as ui.Image;
    }

    ui.Image frame(double hidden) {
      final canvas = RecordingCanvas();
      cover
        ..hidden = hidden
        ..render(canvas);
      return drawnIn(canvas);
    }

    var made = 0;
    final before = ui.Image.onCreate;
    ui.Image.onCreate = (_) => made++;
    addTearDown(() => ui.Image.onCreate = before);

    final first = frame(0.1);
    for (var i = 2; i <= 10; i++) {
      expect(frame(i / 10), same(first));
    }
    expect(made, 1);

    cover.size = Vector2(60, 90);
    final second = frame(1);
    expect(second, isNot(same(first)));
    expect(first.debugDisposed, isTrue);
    expect(frame(1), same(second));
    expect(made, 2);

    cover.onRemove();
    expect(second.debugDisposed, isTrue);
  });

  test('a bake that failed is thrown away and made again in the next frame',
      () async {
    final cover = await coverOf(Vector2(120, 90))
      ..hidden = 1;
    final failing = FailingCanvas(RecordingCanvas());
    cover.render(failing);
    expect(failing.image!.debugDisposed, isTrue);
    final canvas = RecordingCanvas();
    cover.render(canvas);
    final again = canvas.calls.single.positionalArguments[0] as ui.Image;
    expect(again, isNot(same(failing.image)));
    expect(again.debugDisposed, isFalse);
  });

  // A frame without its baked cover shows the same as one with it.
  Future<void> expectCovered(
      PlateSkyCover cover, void Function(ui.Canvas canvas) draw) async {
    final without = await shot(cover.size, 2, draw);
    final baked = await shot(cover.size, 2, cover.render);
    var most = 0;
    for (var i = 0; i < baked.rgba.length; i++) {
      most = math.max(most, (without.rgba[i] - baked.rgba[i]).abs());
    }
    expect(most, lessThanOrEqualTo(4), reason: 'of 255');
  }

  test('a frame whose baked cover can\'t be drawn is covered all the same',
      () async {
    for (final atEdge in [
      noEdges,
      (left: true, top: true, right: false, bottom: false)
    ]) {
      final cover = await coverOf(Vector2(144, 144), atEdge: atEdge)
        ..hidden = 0.7;
      await expectCovered(
          cover, (canvas) => cover.render(FailingCanvas(canvas)));
    }
  });

  test(
      'a bake that throws (the web, without a drawing context) never leaves '
      'render; the frame is covered, and the next one bakes again', () async {
    final cover = await coverOf(Vector2(144, 144))
      ..hidden = 1;
    // Baked for another size first: the failure must not leave that image behind, disposed.
    cover
      ..size = Vector2(72, 72)
      ..render(RecordingCanvas())
      ..size = Vector2(144, 144);
    // What CanvasKit's Picture.toImageSync throws when it can't read its surface back.
    final before = ui.Image.onCreate;
    addTearDown(() => ui.Image.onCreate = before);
    void failing(ui.Canvas canvas) {
      ui.Image.onCreate = (_) =>
          throw StateError('Unable to convert read pixels from SkImage.');
      try {
        cover.render(canvas);
      } finally {
        ui.Image.onCreate = before;
      }
    }

    await expectCovered(cover, failing);
    cover.size = Vector2(72, 72);
    failing(RecordingCanvas());
    failing(RecordingCanvas());
    final canvas = RecordingCanvas();
    cover.render(canvas);
    expect(canvas.calls.single.memberName, #drawImageRect);
  });

  test('nothing is drawn while the sun shows, or without a patch', () async {
    final canvas = RecordingCanvas();
    final cover = await coverOf(Vector2(120, 90));
    expect(cover.ready, isTrue);
    cover.render(canvas);
    final none = await coverOf(Vector2(120, 90),
        source: const ui.Rect.fromLTRB(0, 0, 200, 160));
    expect(none.ready, isFalse);
    none
      ..hidden = 1
      ..render(canvas);
    expect(canvas.calls, isEmpty);
  });

  test(
      'the box is covered whole; the cover ends softly in the sky and hard at '
      'the drawing\'s edge', () async {
    final size = Vector2(120, 120);
    final cover = await coverOf(size,
        atEdge: (left: true, top: false, right: false, bottom: false))
      ..hidden = 1;
    final it = await shot(size, 2, cover.render);
    // How far the red paper still shows at (x, y) of the cover, 0..1, by its blue channel
    // (paper 30, sky above 180).
    double paper(double x, double y) {
      final at =
          (((y + room) * 2).round() * it.width + ((x + room) * 2).round()) * 4;
      return ((190 - it.rgba[at + 2]) / 160).clamp(0.0, 1.0);
    }

    // The body's own box: the cover without its margin (10 units on each side).
    for (var y = 10.0; y <= 110; y += 5) {
      for (var x = 0.0; x <= 110; x += 5) {
        expect(paper(x, y), lessThan(0.03), reason: '$x, $y');
      }
    }
    // Hard on the left: whole just inside, nothing just outside.
    expect(paper(0.5, 60), lessThan(0.03));
    expect(paper(-1, 60), 1);
    // Soft on the right and at the top: half way through where the edge lies, nothing past it.
    expect(paper(118.5, 60), inInclusiveRange(0.3, 0.7));
    expect(paper(60, 1.5), inInclusiveRange(0.3, 0.7));
    expect(paper(115, 60), lessThan(paper(118.5, 60)));
    expect(paper(118.5, 60), lessThan(paper(122, 60)));
    expect(paper(131, 60), 1);
    expect(paper(60, -11), 1);
  });

  test('the baked cover looks like one blurred anew on the screen', () async {
    var largest = 0;
    // Sizes and scales at which the direct drawing's edges fall on whole pixels: the test's
    // renderer rounds a blurred rectangle to them, which moves the old drawing at others.
    for (final (size, atEdge, scales) in [
      (Vector2(144, 144), noEdges, [0.5, 1.0, 2.0, 3.0]),
      (Vector2(72, 108), noEdges, [1.0, 2.0, 3.0]),
      (
        Vector2(432, 540),
        (left: false, top: true, right: true, bottom: false),
        [0.5, 1.0, 3.0]
      ),
      (
        Vector2(720, 72),
        (left: true, top: false, right: true, bottom: false),
        [1.0, 3.0]
      ),
    ]) {
      final cover = await coverOf(size, atEdge: atEdge);
      for (final scale in scales) {
        for (final hidden in [0.35, 1.0]) {
          cover.hidden = hidden;
          final now = await shot(size, scale, cover.render);
          final before = await shot(
              size, scale, await drawnDirectly(size, atEdge, hidden));
          var most = 0;
          for (var i = 0; i < now.rgba.length; i++) {
            most = math.max(most, (now.rgba[i] - before.rgba[i]).abs());
          }
          printOnFailure('$size at $scale, hidden $hidden: $most');
          largest = math.max(largest, most);
        }
      }
    }
    expect(largest, lessThanOrEqualTo(4), reason: 'of 255');
  });
}
