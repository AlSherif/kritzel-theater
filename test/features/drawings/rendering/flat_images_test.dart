// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/rendering/data/imaging/opencv_backdrop_renderer.dart';
import 'package:kritzel_theater/features/drawings/rendering/domain/flat_images.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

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

    test('blends a transparent image base (a cut-out as base) onto the paper',
        () {
      // 400 × 300: the left half transparent, the right half opaque blue.
      final mat = cv.Mat.zeros(300, 400, cv.MatType.CV_8UC4);
      for (var y = 0; y < 300; y++) {
        for (var x = 200; x < 400; x++) {
          mat.data.setAll((y * 400 + x) * 4, [200, 30, 30, 255]);
        }
      }
      final png = cv.imencode('.png', mat).$2;
      final image = render(ImageFlatBase(png), []);
      // Contained from x 256 to 1792; the transparent half shows the paper, not black.
      expect(near(pixel(image, 700, 576), argb(paperArgbColour), tolerance: 4),
          isTrue);
      expect(near(pixel(image, 1500, 576), (b: 200, g: 30, r: 30)), isTrue);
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

  group('containedInFlat', () {
    // The flat image's pixels of an area.
    (double, double, double, double) px(FlatArea a) => (
          a.left * flatWidthPx,
          a.top * flatHeightPx,
          a.right * flatWidthPx,
          a.bottom * flatHeightPx,
        );

    test('a tall image is centred with paper left and right', () {
      // 300 × 600 fits at 1.92: 576 × 1152, from x 736.
      expect(px(containedInFlat(300, 600)), (736.0, 0.0, 1312.0, 1152.0));
    });

    test('a square image fills the height', () {
      expect(px(containedInFlat(500, 500)), (448.0, 0.0, 1600.0, 1152.0));
    });

    test('a 16:9 image fills the flat', () {
      expect(containedInFlat(1600, 900),
          (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0));
    });

    test('a very wide image is centred with paper above and below', () {
      // 4000 × 500 fits at 0.512: 2048 × 256, from y 448.
      expect(px(containedInFlat(4000, 500)), (0.0, 448.0, 2048.0, 704.0));
    });

    test('an image without a size fills the flat', () {
      expect(containedInFlat(0, 10),
          (left: 0.0, top: 0.0, right: 1.0, bottom: 1.0));
    });

    test('the renderer paints a tall plate where containedInFlat says', () {
      final mat = cv.Mat.zeros(700, 250, cv.MatType.CV_8UC3);
      mat.setTo(cv.Scalar(200, 30, 30, 0));
      final image =
          render(ImageFlatBase(cv.imencode('.png', mat).$2), const []);
      bool blue(int x) => near(pixel(image, x, 576), (b: 200, g: 30, r: 30));
      final first = List.generate(flatWidthPx, (x) => x).firstWhere(blue);
      final last = List.generate(flatWidthPx, (x) => x).lastWhere(blue);
      final (left, _, right, _) = px(containedInFlat(250, 700));
      expect((first - left).abs(), lessThanOrEqualTo(1));
      expect((last + 1 - right).abs(), lessThanOrEqualTo(1));
    });
  });

  group('FlatImages', () {
    late Directory temp;
    late DriftDrawingLibrary library;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('flat_images_test');
      library = DriftDrawingLibrary(
        DrawingsDatabase(NativeDatabase.memory()),
        DrawingFiles(() async => Directory('${temp.path}/drawings')),
        inspect: (encoded) async =>
            (width: 400, height: 300, thumbnail: Uint8List.fromList([7])),
      );
    });

    tearDown(() async {
      await library.close();
      await temp.delete(recursive: true);
    });

    Future<(Drawing, Figure)> drawingWithFigure() async {
      final drawing =
          await library.addDrawing(Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]));
      final [figure] = await library.saveFigures(drawing.id, [
        FigureDraft(
          spritePng: halfSprite(),
          maskPng: Uint8List.fromList([1]),
          box: PixelBox(x: 10, y: 20, width: 30, height: 40),
          defaultRole: DefaultRole.fixed,
          orientation: FigureOrientation.sideLeft,
        ),
      ]);
      return (drawing, figure);
    }

    test('a plate base is the plate image; items keep the display rule',
        () async {
      final (drawing, figure) = await drawingWithFigure();
      final plateJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 9]);
      final plate = await library.storePlate(
          drawing.id, plateJpeg, const AllCutOutsRemoved());
      final renderer = FakeRenderer();
      await FlatImages(library, renderer).render(plate: plate.id, items: [
        (
          figure: figure.id,
          x: 0.3,
          y: 0.8,
          scale: 2.0,
          facing: StageFacing.right
        ),
        (
          figure: const FigureId('gone'),
          x: 0.5,
          y: 0.5,
          scale: 1.0,
          facing: StageFacing.right
        ),
      ]);
      expect((renderer.base! as ImageFlatBase).jpeg, plateJpeg);
      expect((renderer.base! as ImageFlatBase).paperArgb, paperArgbColour);
      // The missing figure is skipped; drawn looking left, wanted right → mirrored.
      final [flat] = renderer.items;
      expect((flat.x, flat.y, flat.scale, flat.pose.mirrored),
          (0.3, 0.8, 2.0, true));
    });

    test('the stamp changes with a refreshed plate and a deleted figure',
        () async {
      final (drawing, figure) = await drawingWithFigure();
      final plate = await library.storePlate(drawing.id,
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]), const AllCutOutsRemoved());
      final images = FlatImages(library, FakeRenderer());
      Future<String> stamp() =>
          images.stamp(plate: plate.id, figures: [figure.id]);
      final first = await stamp();
      expect(await stamp(), first);
      // The automatic plate is painted again under the same id.
      final again = await library.storePlate(
          drawing.id,
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 2, 3]),
          const AllCutOutsRemoved());
      expect(again.id, plate.id);
      final refreshed = await stamp();
      expect(refreshed, isNot(first));
      await library.saveFigures(drawing.id, const []);
      expect(await stamp(), isNot(refreshed));
    });

    test('a missing plate paints paper; a fill paints the fill', () async {
      final renderer = FakeRenderer();
      final images = FlatImages(library, renderer);
      await images.render(
          plate: const FigureId('gone'),
          fill: const SolidLayoutFill(0xFF123456),
          items: const []);
      expect((renderer.base! as FillFlatBase).fill,
          const SolidLayoutFill(paperArgbColour));
      await images
          .render(fill: const SolidLayoutFill(0xFF123456), items: const []);
      expect((renderer.base! as FillFlatBase).fill,
          const SolidLayoutFill(0xFF123456));
      await images.render(items: const []);
      expect((renderer.base! as FillFlatBase).fill,
          const SolidLayoutFill(paperArgbColour));
    });

    test('a plate\'s area is its box contained in the flat; none when gone',
        () async {
      final (drawing, _) = await drawingWithFigure();
      final plate = await library.storePlate(drawing.id,
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]), const AllCutOutsRemoved());
      final images = FlatImages(library, FakeRenderer());
      // The plate's box is the whole 400 × 300 drawing.
      expect(await images.plateArea(plate.id), containedInFlat(400, 300));
      expect(await images.plateArea(const FigureId('gone')), isNull);
      // A plate whose image is gone paints paper, so it has no area either.
      await File('${temp.path}/drawings/sprites/${plate.id.value}.jpg')
          .delete();
      expect(await images.plateArea(plate.id), isNull);
    });

    test('with OpenCV: a plate is contained and centred on paper', () async {
      // A 400 × 300 plate (4:3) on the 16:9 flat leaves paper bands left and right.
      final mat = cv.Mat.zeros(300, 400, cv.MatType.CV_8UC3);
      mat.setTo(cv.Scalar(40, 40, 220, 0));
      final (drawing, _) = await drawingWithFigure();
      final plate = await library.storePlate(
          drawing.id, cv.imencode('.jpg', mat).$2, const AllCutOutsRemoved());
      final jpeg = await FlatImages(library, const OpenCvBackdropRenderer())
          .render(plate: plate.id, items: const []);
      final image = cv.imdecode(jpeg, cv.IMREAD_COLOR);
      expect((image.cols, image.rows), (flatWidthPx, flatHeightPx));
      expect(near(pixel(image, 1024, 576), _red), isTrue);
      expect(near(pixel(image, 20, 576), argb(paperArgbColour)), isTrue);
      expect(near(pixel(image, flatWidthPx - 20, 576), argb(paperArgbColour)),
          isTrue);
    });
  });
}
