// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_actor_remover.dart';
import 'package:kritzel_theater/features/drawings/data/opencv_backdrop_renderer.dart';
import 'package:kritzel_theater/features/drawings/data/row_codec.dart';
import 'package:kritzel_theater/features/drawings/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/domain/saved_backdrop.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../fixtures/drawings/synthetic.dart';

const _red = (b: 40, g: 40, r: 220);
const _green = (b: 40, g: 180, r: 40);

/// A 20 × 40 sprite (BGRA PNG): the left half red, the right half green, so a mirror or a turn
/// shows.
Uint8List halfSprite() {
  final mat = cv.Mat.zeros(40, 20, cv.MatType.CV_8UC4);
  final data = mat.data;
  for (var y = 0; y < 40; y++) {
    for (var x = 0; x < 20; x++) {
      final c = x < 10 ? _red : _green;
      data.setAll((y * 20 + x) * 4, [c.b, c.g, c.r, 255]);
    }
  }
  return cv.imencode('.png', mat).$2;
}

/// The BGR pixel at ([x], [y]) of a decoded flat image.
List<int> pixel(cv.Mat image, int x, int y) {
  final i = (y * image.cols + x) * 3;
  return image.data.sublist(i, i + 3);
}

bool near(List<int> bgr, ({int b, int g, int r}) c, {int tolerance = 30}) =>
    (bgr[0] - c.b).abs() <= tolerance &&
    (bgr[1] - c.g).abs() <= tolerance &&
    (bgr[2] - c.r).abs() <= tolerance;

({int b, int g, int r}) argb(int argb) =>
    (b: argb & 0xFF, g: (argb >> 8) & 0xFF, r: (argb >> 16) & 0xFF);

cv.Mat render(FlatBase base, List<FlatItem> items) {
  final jpeg = renderBackdropSync(base, items);
  final image = cv.imdecode(jpeg, cv.IMREAD_COLOR);
  expect((image.cols, image.rows), (flatWidthPx, flatHeightPx));
  return image;
}

FlatItem item(
        {double x = 0.5,
        double y = 0.9,
        bool mirrored = false,
        int rotationDeg = 0}) =>
    (
      spritePng: halfSprite(),
      x: x,
      y: y,
      scale: 1.0,
      pose: (mirrored: mirrored, rotationDeg: rotationDeg),
    );

class FakeRenderer implements BackdropRenderer {
  int calls = 0;
  FlatBase? base;
  List<FlatItem> items = const [];

  @override
  Future<Uint8List> render(FlatBase base, List<FlatItem> items) async {
    calls++;
    this.base = base;
    this.items = items;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, calls]);
  }
}

class FakeRemover implements ActorRemover {
  List<ActorCutout> last = const [];

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    last = actors;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, 42]);
  }
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  group('OpenCvBackdropRenderer', () {
    // An item at x 0.5, y 0.9 with scale 1 is 403 px tall (35 % of 1152), its foot line at
    // y 1037 and its centre at (1024, 835).
    const footY = 1037, centreY = 835;

    test('paints a solid fill and a vertical gradient', () {
      final solid = render(const FillFlatBase(SolidLayoutFill(0xFF3366CC)), []);
      expect(
          near(pixel(solid, 10, 10), argb(0xFF3366CC), tolerance: 4), isTrue);
      expect(near(pixel(solid, 2000, 1100), argb(0xFF3366CC), tolerance: 4),
          isTrue);

      final gradient = render(
          const FillFlatBase(
              GradientLayoutFill(topArgb: 0xFF000000, bottomArgb: 0xFFFFFFFF)),
          []);
      expect(pixel(gradient, 1000, 2)[1], lessThan(10));
      expect(pixel(gradient, 1000, 1149)[1], greaterThan(245));
      expect((pixel(gradient, 1000, 576)[1] - 128).abs(), lessThan(10));
    });

    test('contains an image base on the paper colour', () {
      final blue = cv.Mat.zeros(300, 400, cv.MatType.CV_8UC3);
      blue.data.setAll(
          0, List.generate(400 * 300 * 3, (i) => i % 3 == 0 ? 200 : 30));
      final jpeg = cv.imencode('.jpg', blue).$2;
      // 400 × 300 fits at 3.84: 1536 × 1152, from x 256.
      final image = render(ImageFlatBase(jpeg), []);
      expect(near(pixel(image, 100, 576), argb(paperArgbColour), tolerance: 4),
          isTrue);
      expect(near(pixel(image, 1024, 576), (b: 200, g: 30, r: 30)), isTrue);
      expect(near(pixel(image, 1950, 576), argb(paperArgbColour), tolerance: 4),
          isTrue);
    });

    test('places an item at its foot point, as drawn', () {
      final image =
          render(const FillFlatBase(SolidLayoutFill(0xFFFFFFFF)), [item()]);
      expect(near(pixel(image, 1024 - 50, centreY), _red), isTrue);
      expect(near(pixel(image, 1024 + 50, centreY), _green), isTrue);
      expect(near(pixel(image, 1024 - 50, footY - 5), _red), isTrue);
      // Above its head and below its feet: the fill.
      expect(near(pixel(image, 1024, footY - 420), argb(0xFFFFFFFF)), isTrue);
      expect(near(pixel(image, 1024, footY + 10), argb(0xFFFFFFFF)), isTrue);
    });

    test('mirrors an item', () {
      final image = render(const FillFlatBase(SolidLayoutFill(0xFFFFFFFF)),
          [item(mirrored: true)]);
      expect(near(pixel(image, 1024 - 50, centreY), _green), isTrue);
      expect(near(pixel(image, 1024 + 50, centreY), _red), isTrue);
    });

    test('turns an item counter-clockwise about its centre', () {
      final image = render(const FillFlatBase(SolidLayoutFill(0xFFFFFFFF)),
          [item(rotationDeg: 90)]);
      // The right half (green) now points up.
      expect(near(pixel(image, 1024, centreY - 50), _green), isTrue);
      expect(near(pixel(image, 1024, centreY + 50), _red), isTrue);
      // Turned, it is wider than tall: 403 px across the centre line.
      expect(near(pixel(image, 1024 - 150, centreY - 50), _green), isTrue);
    });

    test('paints items back to front', () {
      final image = render(const FillFlatBase(SolidLayoutFill(0xFFFFFFFF)),
          [item(), item(mirrored: true)]);
      expect(near(pixel(image, 1024 - 50, centreY), _green), isTrue);
    });
  });

  group('row codec', () {
    test('an unknown figure choice is rejected, not read as a default', () {
      expect(choiceFromStored('keep'), BaseFigureChoice.keep);
      expect(choiceFromStored('remove'), BaseFigureChoice.remove);
      expect(() => choiceFromStored('live'), throwsFormatException);
      expect(
          () => baseFromJson({
                'type': 'drawing',
                'drawing': 'd1',
                'choices': {'f1': 'live'},
              }),
          throwsFormatException);
      expect(() => baseFromJson({'type': 'video'}), throwsFormatException);
    });

    test('bases round-trip', () {
      final base = DrawingBase(
          const DrawingId('d1'), {const FigureId('f1'): BaseFigureChoice.keep});
      final read = baseFromJson(baseToJson(base)) as DrawingBase;
      expect(read.drawing, base.drawing);
      expect(read.choices, base.choices);
      const paper = PaperBase(SolidLayoutFill(0xFF112233));
      expect(baseFromJson(baseToJson(paper)), paper);
    });
  });

  group('BackdropFlats', () {
    late Directory temp;
    late DriftDrawingLibrary library;
    var size = (width: 400, height: 300);

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('backdrops_test');
      library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')),
        inspect: (encoded) async => (
          width: size.width,
          height: size.height,
          thumbnailPng: Uint8List.fromList([7])
        ),
      );
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    FigureDraft draft(SuggestedRole role,
            {PixelBox? box, Uint8List? mask, Uint8List? sprite}) =>
        FigureDraft(
          spritePng: sprite ?? halfSprite(),
          maskPng: mask ?? Uint8List.fromList([1]),
          box: box ?? PixelBox(x: 10, y: 20, width: 30, height: 40),
          role: role,
          orientation: FigureOrientation.sideLeft,
        );

    test('renders a missing flat image once, with the removed figures',
        () async {
      final drawing =
          await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
      final [knight, tree] = await library.saveFigures(drawing.id,
          [draft(SuggestedRole.actor), draft(SuggestedRole.scenery)]);
      final backdrop = await library.saveBackdrop(
          base: DrawingBase(drawing.id),
          items: [LayoutItem(figure: knight.id, x: 0.3, y: 0.8)]);
      final remover = FakeRemover(), renderer = FakeRenderer();
      final flats = BackdropFlats(library, remover, renderer);

      final [a, b] = await Future.wait(
          [flats.flatImage(backdrop.id), flats.flatImage(backdrop.id)]);
      expect(renderer.calls, 1);
      expect(a!.id, b!.id);
      expect(a.origin, BackdropImage(backdrop.id));
      expect((await library.backdrop(backdrop.id))!.flat, a.id);
      // The knight (an actor) is painted out by default, the tree stays.
      expect([for (final c in remover.last) c.box], [knight.box]);
      expect((renderer.base! as ImageFlatBase).jpeg,
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 42]));
      // The item shows the display rule: drawn looking left, wanted right → mirrored.
      final [flatItem] = renderer.items;
      expect(
          (flatItem.x, flatItem.y, flatItem.pose.mirrored), (0.3, 0.8, true));

      // Stored: no second render.
      expect((await flats.flatImage(backdrop.id))!.id, a.id);
      expect(renderer.calls, 1);

      // Kept figures are not painted out.
      await library.saveBackdrop(
          id: backdrop.id,
          base: DrawingBase(drawing.id, {knight.id: BaseFigureChoice.keep}),
          items: const []);
      final again = await flats.flatImage(backdrop.id);
      expect(again!.id, isNot(a.id));
      expect(renderer.calls, 2);
      expect(renderer.base, isA<ImageFlatBase>());
      expect((renderer.base! as ImageFlatBase).jpeg,
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]),
          reason: 'nothing removed: the drawing as it is');
      expect(tree.role, SuggestedRole.scenery);

      expect(await flats.flatImage(const BackdropId('nope')), isNull);
    });

    test('a paper base renders its fill', () async {
      final drawing =
          await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
      final [tree] =
          await library.saveFigures(drawing.id, [draft(SuggestedRole.scenery)]);
      final backdrop = await library.saveBackdrop(
          base: const PaperBase(SolidLayoutFill(0xFF123456)),
          items: [LayoutItem(figure: tree.id, x: 0.5, y: 0.9)]);
      final renderer = FakeRenderer();
      await BackdropFlats(library, FakeRemover(), renderer)
          .flatImage(backdrop.id);
      expect((renderer.base! as FillFlatBase).fill,
          const SolidLayoutFill(0xFF123456));
      expect(renderer.items, hasLength(1));
    });

    test('with OpenCV: a removed figure is close to the paper colour',
        () async {
      const paper = ui.Color(0xFFFBF6EA);
      final sheet = await renderSheet(
        'room',
        1000,
        700,
        [
          SheetItem(
              'girl',
              (c) => c.drawCircle(const ui.Offset(260, 330), 150,
                  ui.Paint()..color = const ui.Color(0xFFD83A3A))),
          SheetItem(
              'bed',
              (c) => c.drawRect(const ui.Rect.fromLTWH(700, 400, 200, 150),
                  ui.Paint()..color = const ui.Color(0xFF3C9A48))),
        ],
        texture: false,
      );
      size = (width: sheet.width, height: sheet.height);
      addTearDown(() => size = (width: 400, height: 300));
      final drawing = await library.addDrawing(sheet.jpeg);
      ActorCutout cut(int i) {
        final mask = sheet.figures[i].mask;
        final b = mask.bounds!;
        final mat = cv.Mat.zeros(b.height, b.width, cv.MatType.CV_8UC1);
        for (var y = 0; y < b.height; y++) {
          for (var x = 0; x < b.width; x++) {
            mat.data[y * b.width + x] =
                mask.pixels[(b.y + y) * mask.width + b.x + x];
          }
        }
        return (
          box: PixelBox(x: b.x, y: b.y, width: b.width, height: b.height),
          maskPng: cv.imencode('.png', mat).$2
        );
      }

      final girl = cut(0), bed = cut(1);
      await library.saveFigures(drawing.id, [
        draft(SuggestedRole.actor, box: girl.box, mask: girl.maskPng),
        draft(SuggestedRole.scenery, box: bed.box, mask: bed.maskPng),
      ]);
      final backdrop = await library
          .saveBackdrop(base: DrawingBase(drawing.id), items: const []);
      final flat = await BackdropFlats(library, const OpenCvActorRemover(),
              const OpenCvBackdropRenderer())
          .flatImage(backdrop.id);
      final image =
          cv.imdecode((await library.drawingBytes(flat!.id))!, cv.IMREAD_COLOR);
      // 1000 × 700 fits at 1152 / 700: from x 201.
      final fit = math.min(flatWidthPx / 1000, flatHeightPx / 700);
      final left = (flatWidthPx - 1000 * fit) / 2;
      int px(double x) => (left + x * fit).round();
      int py(double y) => (y * fit).round();
      final paperBgr = (
        b: (paper.b * 255).round(),
        g: (paper.g * 255).round(),
        r: (paper.r * 255).round()
      );
      expect(
          near(pixel(image, px(260), py(330)), paperBgr, tolerance: 12), isTrue,
          reason: '${pixel(image, px(260), py(330))}');
      expect(
          near(pixel(image, px(800), py(475)), (b: 0x48, g: 0x9A, r: 0x3C),
              tolerance: 20),
          isTrue);
    });
  });
}
