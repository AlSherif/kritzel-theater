// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/actor_free.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/figure.dart';
import 'package:kritzel_theater/features/drawings/library/domain/stored_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/library.dart'
    show DrawingMat;
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_controller.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/figure_panel.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_canvas.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/themes/themes.dart'
    show DrawnTile, hideNote;
import 'package:material_ui/material_ui.dart';

import '../../../support/whole_title.dart';
import '../../../support/masks.dart';
import '../../../support/real_io.dart';
import '../ai_scan/fake_analyzer.dart' show FakeAnalyzer;
import '../../../support/look_app.dart';
import '../../../support/finding.dart';

/// A 1×1 transparent PNG (thumbnails).
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0x7A, 0x5E, 0xAB, 0x3F, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

final _jpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(16, 0)]);

/// The drawing is 400 × 300; the review works at 200 × 150.
const _drawingW = 400, _drawingH = 300, _workW = 200, _workH = 150;

Candidate _box(int x0, int y0, int x1, int y1, {bool fromSplit = false}) =>
    Candidate(
      box: PixelBox(x: x0, y: y0, width: x1 - x0, height: y1 - y0),
      mask: rect(x1 - x0, y1 - y0, 0, 0, x1 - x0, y1 - y0),
      fromSplit: fromSplit,
    );

/// A touching pair (the right one from a split) and a small prop.
final _candidates = [
  _box(160, 60, 300, 240, fromSplit: true),
  _box(40, 60, 160, 240),
  _box(330, 30, 360, 60),
];

class _FakeSegmenter implements Segmenter {
  int calls = 0;

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async {
    calls++;
    return _candidates;
  }
}

/// Masks travel as "PNG" bytes: width, height (16 bit each), then the pixels.
Uint8List _encodeMask(Mask mask) => Uint8List.fromList([
      mask.width & 0xFF,
      mask.width >> 8,
      mask.height & 0xFF,
      mask.height >> 8,
      ...mask.pixels,
    ]);

Mask _decodeMask(Uint8List bytes) {
  final width = bytes[0] | bytes[1] << 8, height = bytes[2] | bytes[3] << 8;
  return Mask(width, height, Uint8List.fromList(bytes.sublist(4)));
}

class _FakeCutter implements FigureCutter {
  Mask? refined;
  final refinedInputs = <Mask>[];
  final separated = <List<MaskPoint>>[];

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      ReviewImage(width: _workW, height: _workH, bytes: drawing);

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) async {
    refinedInputs.add(mask);
    return refined ?? mask;
  }

  @override
  Future<List<FigureCut?>> cutOut(
          Uint8List drawing, List<Mask> workMasks) async =>
      [
        for (final work in workMasks)
          if (maskToDrawing(work, _drawingW, _drawingH) case final cut?)
            FigureCut(
                box: cut.box,
                // The fake sprite carries the mask too (as a real sprite's alpha does).
                spritePng: _encodeMask(cut.mask),
                maskPng: _encodeMask(cut.mask))
          else
            null,
      ];

  @override
  Future<List<Mask>> separate(
      ReviewImage image, Mask figure, List<MaskPoint> seeds,
      {List<int>? groups}) async {
    // One seed per part: a group's seeds by their mean.
    if (groups != null) {
      seeds = [
        for (var g = 0; g <= groups.reduce(math.max); g++)
          (
            x: [
                  for (final (i, s) in seeds.indexed)
                    if (groups[i] == g) s.x
                ].reduce((a, b) => a + b) /
                groups.where((x) => x == g).length,
            y: [
                  for (final (i, s) in seeds.indexed)
                    if (groups[i] == g) s.y
                ].reduce((a, b) => a + b) /
                groups.where((x) => x == g).length,
          ),
      ];
    }
    separated.add(seeds);
    // Splits the figure at the middle between the first two seeds' x (one seed: at the seed).
    final cut =
        seeds.length >= 2 ? (seeds[0].x + seeds[1].x) / 2 : seeds[0].x + 1;
    final left = Mask.empty(figure.width, figure.height),
        right = Mask.empty(figure.width, figure.height);
    for (var y = 0; y < figure.height; y++) {
      for (var x = 0; x < figure.width; x++) {
        if (!figure.isSet(x, y)) continue;
        (x < cut ? left : right).pixels[y * figure.width + x] = 255;
      }
    }
    return [left, right]..sort((a, b) => b.area.compareTo(a.area));
  }

  @override
  Future<Mask> readMask(Uint8List maskPng) async => _decodeMask(maskPng);

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      masks;

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      masks;

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async => masks;

  /// The boxes the cut assist asked for; each is cut as the box itself (or as [cuts] says).
  final cutBoxes = <NormRect>[];
  Mask? Function(NormRect box)? cuts;

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async {
    cutBoxes.add(box);
    if (cuts case final cut?) return cut(box);
    final b = box.toPixels(image.width, image.height);
    final mask = Mask.empty(image.width, image.height);
    for (var y = b.y; y < b.y + b.height; y++) {
      for (var x = b.x; x < b.x + b.width; x++) {
        mask.pixels[y * image.width + x] = 255;
      }
    }
    return mask;
  }
}

class _FailingSegmenter implements Segmenter {
  int calls = 0;

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async {
    calls++;
    throw StateError('segmentation failed');
  }
}

/// Paints nothing: returns a marker JPEG and counts the calls (plate refreshes).
class _MarkerRemover implements ActorRemover {
  int calls = 0;

  @override
  Future<Uint8List> removeActors(
      Uint8List drawingJpeg, List<ActorCutout> actors) async {
    calls++;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1, calls]);
  }
}

/// Refining waits until [release] completes.
class _SlowCutter extends _FakeCutter {
  final release = Completer<void>();

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) async {
    await release.future;
    return mask;
  }
}

AppLocalizations l10nOf(Locale locale) => lookupAppLocalizations(locale);

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late Directory root;
  late DrawingLibrary library;
  late Segmenter segmenter;
  late _FakeCutter cutter;
  late Drawing drawing;
  late _MarkerRemover remover;

  setUp(() async {
    remover = _MarkerRemover();
    root = Directory.systemTemp.createTempSync('review_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async =>
          (width: _drawingW, height: _drawingH, thumbnail: _png),
    );
    segmenter = _FakeSegmenter();
    cutter = _FakeCutter();
    drawing = await library.addDrawing(_jpeg);
  });

  tearDown(() => root.deleteSync(recursive: true));

  /// Lets real I/O (database, files) finish, then settles the UI (spinners offstage count too).
  Future<void> settle(WidgetTester tester) => settleRealIo(tester,
      busy: find.byType(CircularProgressIndicator, skipOffstage: false));

  Future<void> pump(WidgetTester tester, Widget screen,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      FigureModel model = noFigureModel,
      List<Override> extra = const []}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        drawingLibraryProvider.overrideWithValue(library),
        segmenterProvider.overrideWithValue(segmenter),
        figureCutterProvider.overrideWithValue(cutter),
        figureModelProvider.overrideWithValue(model),
        actorRemoverProvider.overrideWithValue(remover),
        ...extra,
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => screen)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      )),
    ));
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  ReviewController controllerOf(WidgetTester tester) => tester
      .state<FigureReviewScreenState>(find.byType(FigureReviewScreen))
      .controller;

  /// The screen position of working pixel ([x], [y]).
  Offset at(WidgetTester tester, double x, double y) {
    final rect = tester.getRect(find.byKey(const ValueKey('reviewCanvas')));
    return Offset(rect.left + x / _workW * rect.width,
        rect.top + y / _workH * rect.height);
  }

  Future<void> tapTool(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapImage(WidgetTester tester, double x, double y) async {
    await tester.tapAt(at(tester, x, y));
    await tester.pumpAndSettle();
  }

  /// A one-finger stroke through working pixels [points].
  Future<void> strokeImage(
      WidgetTester tester, List<(double, double)> points) async {
    final gesture =
        await tester.startGesture(at(tester, points.first.$1, points.first.$2));
    for (final (x, y) in points.skip(1)) {
      await gesture.moveTo(at(tester, x, y));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Taps "Save" (or "Next"): it saves at once (no role questions, plan default-roles).
  Future<void> saveReview(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('reviewSave')));
    // Not pumpAndSettle: the save's progress spinner never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Dialog), findsNothing, reason: 'no role check');
    await settle(tester);
  }

  /// Opens the selected figure's name and orientation: the side panel is always there except
  /// on phones in portrait, where the figure row's button opens it as a sheet.
  Future<void> openFigure(WidgetTester tester) async {
    if (find.byKey(const ValueKey('figureRowOpen')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('figureRowOpen')));
      await tester.pumpAndSettle();
    }
  }

  // Working-pixel positions: the right (split) figure is at x 80–150, the left at 20–80,
  // y 30–120; the prop at x 165–180, y 15–30.
  for (final (size, label) in _sizes) {
    testWidgets('shows the candidates, the split badge and big tools ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final controller = controllerOf(tester);
      expect(controller.phase, ReviewPhase.editing);
      expect(controller.session!.figures, hasLength(3));
      expect((segmenter as _FakeSegmenter).calls, 1);
      final split = controller.session!.figures.firstWhere((f) => f.fromSplit);
      expect(find.byKey(ValueKey('splitBadge-${split.key}')), findsOneWidget);
      expect(saying('Figures'), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-review')), findsOneWidget);
      expect(find.text('Tap figures to select them. Pinch to zoom.'),
          findsOneWidget);
      expect(tester.takeException(), isNull);

      for (final key in [
        'tool-select',
        'tool-cut',
        'tool-brushAdd',
        'tool-brushErase',
        'tool-lassoAdd',
        'tool-lassoSubtract',
        'tool-lassoNew',
        'reviewMerge',
        'reviewRefine',
        'reviewDelete',
      ]) {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final box = tester.getSize(finder);
        expect(box.width, greaterThanOrEqualTo(72), reason: key);
        expect(box.height, greaterThanOrEqualTo(72), reason: key);
      }

      // Tools switch, one at a time; the brush tools show three sizes.
      await tapTool(tester, 'tool-cut');
      expect(controller.tool, ReviewTool.cut);
      expect(find.text('Draw a line all the way across a figure.'),
          findsOneWidget);
      await tapTool(tester, 'tool-brushAdd');
      expect(controller.tool, ReviewTool.brushAdd);
      expect(find.byKey(const ValueKey('brush-large')), findsOneWidget);
      await tapTool(tester, 'brush-large');
      expect(controller.brushSize, BrushSize.large);
      await tapTool(tester, 'tool-lassoNew');
      expect(controller.tool, ReviewTool.lassoNew);
      expect(find.byKey(const ValueKey('brush-large')), findsNothing);

      // A split figure says "check the cut" when selected.
      await tapTool(tester, 'tool-select');
      await tapImage(tester, 115, 75);
      expect(controller.session!.selected, {split.key});
      expect(
          find.text(
              'The app split this figure from a neighbour. Check the cut.'),
          findsOneWidget);
    });

    testWidgets(
        'choosing "Tap figures" brings "Separate" into view; the row shows '
        'it scrolls ($label)', (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      // The tool in view, then a plain tap: what follows is the row's own scrolling.
      await tester.ensureVisible(find.byKey(const ValueKey('tool-tapFigures')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tool-tapFigures')));
      await tester.pumpAndSettle();
      final shown =
          tester.getRect(find.byKey(const ValueKey('reviewSeparate')));
      final screen = Offset.zero & size;
      expect(screen.intersect(shown).width, closeTo(shown.width, 0.5),
          reason: '"Separate" at $shown, screen $screen (usability review U2)');
      expect(
          find.descendant(
              of: find.byType(Scrollbar),
              matching: find.byKey(const ValueKey('reviewTools'))),
          findsOneWidget);
    });

    testWidgets('tap figures: numbered dots, then separate ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final controller = controllerOf(tester);
      final session = controller.session!;
      // Merge the pair into one figure first.
      await tapImage(tester, 50, 75);
      await tapImage(tester, 115, 75);
      await tapTool(tester, 'reviewMerge');
      expect(session.figures, hasLength(2));

      await tapTool(tester, 'tool-tapFigures');
      expect(controller.tool, ReviewTool.tapFigures);
      expect(
          find.textContaining('Tap each figure that is stuck'), findsOneWidget);
      final separate = find.byKey(const ValueKey('reviewSeparate'));
      // Disabled until a dot is placed.
      await tapTool(tester, 'reviewSeparate');
      expect(cutter.separated, isEmpty);
      final big = tester.getSize(separate);
      expect(big.width, greaterThanOrEqualTo(72));

      await tapImage(tester, 50, 75);
      await tapImage(tester, 115, 75);
      expect(find.byKey(const ValueKey('seed-0')), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      // A tap on a dot removes it; tap again to put it back.
      await tapImage(tester, 115, 75);
      expect(controller.seeds, hasLength(1));
      expect(find.byKey(const ValueKey('seed-1')), findsNothing);
      await tapImage(tester, 115, 75);
      expect(controller.seeds, hasLength(2));

      await tapTool(tester, 'reviewSeparate');
      expect(cutter.separated, hasLength(1));
      expect(session.figures, hasLength(3));
      expect(session.selected, hasLength(2));
      expect(controller.seeds, isEmpty);
      // The hint says what happened (U10).
      expect(find.textContaining('Separated into 2 figures'), findsOneWidget);
      expect(tester.takeException(), isNull);
      controller.undo();
      await tester.pumpAndSettle();
      expect(session.figures, hasLength(2));

      // Seeds on paper separate nothing and say so.
      await tapImage(tester, 3, 3);
      await tapImage(tester, 6, 140);
      await tapTool(tester, 'reviewSeparate');
      expect(find.textContaining('Nothing to separate'), findsOneWidget);
      expect(session.figures, hasLength(2));
    });

    testWidgets(
        'merge, cut line, brush, lasso and undo edit the masks ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final controller = controllerOf(tester);
      final session = controller.session!;

      // Select both halves of the pair and merge them.
      await tapImage(tester, 50, 75);
      await tapImage(tester, 115, 75);
      expect(session.selected, hasLength(2));
      await tapTool(tester, 'reviewMerge');
      expect(controller.session!.figures, hasLength(2));
      final merged = controller.session!.selectedFigure!;
      expect(merged.mask.isSet(50, 75) && merged.mask.isSet(115, 75), isTrue);
      expect(merged.fromSplit, isFalse);

      // Cut it again along x = 80.
      await tapTool(tester, 'tool-cut');
      await strokeImage(tester, [(80, 20), (80, 75), (80, 130)]);
      expect(controller.session!.figures, hasLength(3));
      final parts = controller.session!.figures
          .where((f) => f.mask.isSet(50, 75) || f.mask.isSet(115, 75))
          .toList();
      expect(parts, hasLength(2));
      expect(parts.any((f) => f.mask.isSet(50, 75) && f.mask.isSet(115, 75)),
          isFalse);

      // A cut line that divides nothing: hint, no change.
      await strokeImage(tester, [(190, 140), (195, 145)]);
      expect(controller.note, ReviewNote.cutMissed);
      expect(controller.session!.figures, hasLength(3));

      // Brush onto the prop: select it, paint below it.
      await tapTool(tester, 'tool-select');
      await tapImage(tester, 30, 140); // nothing there: clears the selection
      expect(controller.session!.selected, isEmpty);
      await tapImage(tester, 172, 22);
      final prop = controller.session!.selectedFigure!;
      final propArea = prop.mask.area;
      await tapTool(tester, 'tool-brushAdd');
      await strokeImage(tester, [(172, 32), (172, 40), (172, 48)]);
      final painted = controller.session!.figure(prop.key)!;
      expect(painted.mask.area, greaterThan(propArea));
      expect(painted.mask.isSet(172, 45), isTrue);

      // Erase brush: the erased part becomes a figure if it is big enough (the brush is
      // smaller in working pixels on bigger screens).
      await tapTool(tester, 'tool-brushErase');
      await strokeImage(tester, [(172, 45), (172, 47)]);
      expect(
          controller.session!.figure(prop.key)!.mask.isSet(172, 46), isFalse);
      var count = 3 + controller.keptParts;
      expect(controller.session!.figures, hasLength(count));
      expect(controller.session!.selected, {prop.key});

      // Lasso add and subtract.
      await tapTool(tester, 'tool-lassoAdd');
      await strokeImage(
          tester, [(185, 15), (195, 15), (195, 25), (185, 25), (185, 15)]);
      expect(controller.session!.figure(prop.key)!.mask.isSet(190, 20), isTrue);
      await tapTool(tester, 'tool-lassoSubtract');
      await strokeImage(
          tester, [(186, 16), (194, 16), (194, 24), (186, 24), (186, 16)]);
      expect(
          controller.session!.figure(prop.key)!.mask.isSet(190, 20), isFalse);
      // 8 × 8 pixels: above 0.2 % of the 200 × 150 image, so kept as a figure.
      expect(controller.keptParts, 1);
      expect(controller.note, ReviewNote.keptParts);
      expect(find.text('1 removed part kept as a new figure.'), findsOneWidget);
      expect(controller.session!.figures, hasLength(++count));
      expect(controller.session!.figureAt(190, 20)!.key, isNot(prop.key));

      // Lasso new: a figure the segmenter missed.
      await tapTool(tester, 'tool-lassoNew');
      await strokeImage(
          tester, [(10, 130), (40, 130), (40, 145), (10, 145), (10, 130)]);
      expect(controller.session!.figures, hasLength(++count));
      expect(controller.session!.selectedFigure!.mask.isSet(25, 137), isTrue);

      // Undo everything back to the start, then redo once.
      final undo = find.byKey(const ValueKey('reviewUndo'));
      while (controller.session!.canUndo) {
        await tester.tap(undo);
        await tester.pumpAndSettle();
      }
      expect(controller.session!.figures, hasLength(3));
      expect(
          controller.session!.figures.where((f) => f.fromSplit), hasLength(1));
      await tester.tap(find.byKey(const ValueKey('reviewRedo')));
      await tester.pumpAndSettle();
      expect(controller.session!.figures, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'leaving with unsaved changes asks: cancel, discard, save ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final back = backMark();
      final dialog = find.byKey(const ValueKey('reviewLeaveDialog'));

      // No changes: back closes at once.
      expect(controllerOf(tester).isDirty, isFalse);
      await tester.tap(back);
      await settle(tester);
      expect(dialog, findsNothing);
      expect(find.byType(FigureReviewScreen), findsNothing);

      Future<void> openAndChange() async {
        await tester.tap(find.text('open'));
        await settle(tester);
        await tapImage(tester, 50, 75);
        await tapTool(tester, 'reviewDelete');
        expect(controllerOf(tester).isDirty, isTrue);
      }

      // Back with changes: the question, with big buttons; "Cancel" stays.
      await openAndChange();
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      expect(find.bySemanticsLabel('Save your changes?'), findsWidgets);
      // The look's sizes (design system section 9): the safe choice "Save" is the primary
      // action, at least 64 points high; the two others at least 48.
      for (final (key, least) in const [
        ('reviewLeaveCancel', 48),
        ('reviewLeaveDiscard', 48),
        ('reviewLeaveSave', 64),
      ]) {
        expect(tester.getSize(find.byKey(ValueKey(key))).height,
            greaterThanOrEqualTo(least),
            reason: key);
      }
      await tester.tap(find.byKey(const ValueKey('reviewLeaveCancel')));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.byType(FigureReviewScreen), findsOneWidget);
      expect(controllerOf(tester).session!.figures, hasLength(2));

      // System back asks too; "Discard" closes without saving.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reviewLeaveDiscard')));
      await settle(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(await tester.runAsync(() => library.figures()), isEmpty);

      // "Save" saves at once (no role check) and closes.
      await openAndChange();
      await tester.tap(back);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reviewLeaveSave')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(Dialog), findsNothing);
      await settle(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(await tester.runAsync(() => library.figures()), hasLength(2));

      // Undoing back to the saved state is clean again: back closes at once.
      await tester.tap(find.text('open'));
      await settle(tester);
      await tapImage(tester, 50, 75);
      await tapTool(tester, 'reviewDelete');
      // (The "saved" note of the save before lies at the top edge for a moment.)
      hideNote(tester.element(find.byType(FigureReviewScreen)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reviewUndo')));
      await tester.pumpAndSettle();
      expect(controllerOf(tester).isDirty, isFalse);
      await tester.tap(back);
      await settle(tester);
      expect(dialog, findsNothing);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'no role questions; name and facing are in the panel or the phone sheet ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final controller = controllerOf(tester);
      final phonePortrait = size.shortestSide < 600 && size.width < size.height;
      expect(
          find.byKey(
              ValueKey(phonePortrait ? 'figureRowNone' : 'figurePanelNone')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('figureRow')),
          phonePortrait ? findsOneWidget : findsNothing);
      await tapImage(tester, 50, 75);
      final key = controller.session!.selectedFigure!.key;
      final role = controller.session!.figure(key)!.defaultRole;

      // The review asks nothing about roles: no tiles, no "makes sounds", no guessed marker.
      for (final gone in [
        'role-actor',
        'role-prop',
        'role-scenery',
        'defaultRole-actor',
        'speaks',
        'roleGuessed',
        'rolesHeading',
        'reviewRoles',
      ]) {
        expect(find.byKey(ValueKey(gone)), findsNothing, reason: gone);
      }
      expect(find.text('What is it in a story?'), findsNothing);
      if (phonePortrait) {
        expect(find.byKey(const ValueKey('figureRowName')), findsOneWidget);
        final open = find.byKey(const ValueKey('figureRowOpen'));
        expect(open.hitTestable(), findsOneWidget);
        expect(tester.getSize(open).height, greaterThanOrEqualTo(48));
      }

      await openFigure(tester);
      expect(find.byKey(const ValueKey('figurePanel')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('figureName')), 'Mimi');
      await tester.pumpAndSettle();
      expect(controller.session!.figure(key)!.name, 'Mimi');
      // At most 40 characters.
      await tester.enterText(
          find.byKey(const ValueKey('figureName')), 'x' * 50);
      await tester.pumpAndSettle();
      expect(controller.session!.figure(key)!.name.length, 40);

      await tester.ensureVisible(find.byKey(const ValueKey('facing-left')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('facing-left')));
      await tester.pumpAndSettle();
      final figure = controller.session!.figure(key)!;
      expect(figure.orientation, FigureOrientation.sideLeft);
      expect(figure.defaultRole, role, reason: 'the pre-sort stays');
      if (phonePortrait) {
        // The row shows the typed name once the sheet closes.
        await tester.binding.handlePopRoute(); // closes the sheet
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('figurePanel')), findsNothing);
        expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('figureRowName')))
                .data,
            'x' * 40);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'how it is drawn: view tiles, the side toggle and eight arrows ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final controller = controllerOf(tester);
      await tapImage(tester, 50, 75);
      final key = controller.session!.selectedFigure!.key;
      await openFigure(tester);
      Future<void> tapIn(String id) async {
        final target = find.byKey(ValueKey(id));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      // A new figure is drawn from the side, looking right: the app's guess, and it says so.
      expect(find.text('How is it drawn?'), findsOneWidget);
      expect(find.text("The app's guess: tap what fits."), findsOneWidget);
      // Tapping the already chosen "Right" confirms the guess.
      if (controller.session!.figure(key)!.orientation ==
          FigureOrientation.sideRight) {
        await tapIn('facing-right');
        expect(find.byKey(const ValueKey('rolesViewGuess')), findsNothing);
        expect(controller.session!.figure(key)!.orientation,
            FigureOrientation.sideRight);
        controller.undo();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('rolesViewGuess')), findsOneWidget);
      }
      for (final view in ['side', 'top', 'front', 'none']) {
        final tile = find.byKey(ValueKey('view-$view'));
        expect(tile, findsOneWidget);
        expect(tester.getSize(tile).height, greaterThanOrEqualTo(56));
      }
      expect(find.byKey(const ValueKey('facing-left')), findsOneWidget);
      expect(find.byKey(const ValueKey('heading-0')), findsNothing);

      // From above: eight big arrows around the thumbnail; it starts pointing right.
      await tapIn('view-top');
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.top(0));
      expect(find.byKey(const ValueKey('rolesViewGuess')), findsNothing);
      expect(find.byKey(const ValueKey('facing-left')), findsNothing);
      for (var heading = 0; heading < 360; heading += 45) {
        final arrow = find.byKey(ValueKey('heading-$heading'));
        expect(arrow, findsOneWidget);
        expect(tester.getSize(arrow).width, greaterThanOrEqualTo(48));
      }
      // Arrows sit where they point: up is above right, up-left left of up.
      final centre = tester.getCenter(find.byKey(const ValueKey('heading-0')));
      final up = tester.getCenter(find.byKey(const ValueKey('heading-90')));
      final upLeft =
          tester.getCenter(find.byKey(const ValueKey('heading-135')));
      expect(up.dy, lessThan(centre.dy));
      expect(upLeft.dx, lessThan(up.dx));
      await tapIn('heading-135');
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.top(135));

      // Back to the side: the nearer look (135° points left).
      await tapIn('view-side');
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.sideLeft);
      await tapIn('facing-right');
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.sideRight);

      await tapIn('view-front');
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.front);
      expect(find.byKey(const ValueKey('facing-left')), findsNothing);
      expect(find.byKey(const ValueKey('heading-0')), findsNothing);
      await tapIn('view-none');
      expect(
          controller.session!.figure(key)!.orientation, FigureOrientation.none);

      // One undo step per choice.
      controller.undo();
      await tester.pumpAndSettle();
      expect(controller.session!.figure(key)!.orientation,
          FigureOrientation.front);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'with "then" the last save goes on to that screen in the review\'s '
        'place; back leaves without it ($label)', (tester) async {
      Widget review() => FigureReviewScreen(
          drawings: [drawing],
          then: (_) => const Scaffold(
              key: ValueKey('whatNextStandIn'), body: Text('next')));
      await pump(tester, review(), size: size);
      await saveReview(tester);
      expect(find.byKey(const ValueKey('whatNextStandIn')), findsOneWidget);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'save goes straight to saving with the pre-sorted roles ($label)',
        (tester) async {
      await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
      final presorted = {
        for (final f in controllerOf(tester).session!.figures)
          f.mask.bounds!.x: (f.defaultRole, f.makesSounds)
      };
      await saveReview(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final saved = (await tester.runAsync(() => library.figures()))!;
      expect(saved, hasLength(3));
      // Each saved figure has its pre-sort: the small one movable and silent, the others actors.
      expect(presorted.values.toSet(), {
        (DefaultRole.actor, true),
        (DefaultRole.movable, false),
      });
      expect(
          saved.map((f) => (f.defaultRole, f.makesSounds)).toList()
            ..sort((a, b) => a.$1.index.compareTo(b.$1.index)),
          [
            (DefaultRole.movable, false),
            (DefaultRole.actor, true),
            (DefaultRole.actor, true),
          ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'save writes sprites, masks and default roles; re-opening keeps the roles',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]),
        size: const Size(1366, 1024));
    final controller = controllerOf(tester);
    await tapImage(tester, 50, 75);
    final key = controller.session!.selectedFigure!.key;
    await tester.enterText(find.byKey(const ValueKey('figureName')), ' Ball ');
    await tester.pumpAndSettle();
    expect(controller.session!.figure(key)!.name, ' Ball ');

    await saveReview(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);

    final saved = (await tester.runAsync(() => library.figures()))!;
    expect(saved, hasLength(3));
    final ball = saved.singleWhere((f) => f.name == 'Ball');
    expect(ball.defaultRole, DefaultRole.actor);
    expect(ball.makesSounds, isTrue);
    expect(ball.box, PixelBox(x: 40, y: 60, width: 120, height: 180));
    expect(
        saved.where((f) => f.defaultRole == DefaultRole.movable), hasLength(1));
    // The family changes a default role in the library; the review keeps it.
    await tester.runAsync(
        () => library.updateFigure(ball.id, defaultRole: DefaultRole.movable));
    final mask = (await tester.runAsync(() => library.maskBytes(ball.id)))!;
    expect(_decodeMask(mask).area, 120 * 180);
    final sprite = (await tester.runAsync(() => library.spriteBytes(ball.id)))!;
    expect(_decodeMask(sprite).area, 120 * 180);

    // Re-open: the saved figures come back, no new segmentation.
    await tester.tap(find.text('open'));
    await settle(tester);
    expect((segmenter as _FakeSegmenter).calls, 1);
    final reopened = controllerOf(tester).session!.figures;
    expect(reopened, hasLength(3));
    expect(reopened.every((f) => f.savedId != null), isTrue);
    final ballAgain = reopened.singleWhere((f) => f.name == 'Ball');
    expect((ballAgain.defaultRole, ballAgain.makesSounds),
        (DefaultRole.movable, false));
    expect(ballAgain.mask.isSet(50, 75), isTrue);

    // Delete one and save: the library keeps the ids of the others.
    await tapImage(tester, 172, 22);
    await tapTool(tester, 'reviewDelete');
    await saveReview(tester);
    final after = (await tester.runAsync(() => library.figures()))!;
    expect(after, hasLength(2));
    expect(after.map((f) => f.id).toSet(),
        saved.where((f) => f.box.x != 330).map((f) => f.id).toSet());
    expect(after.singleWhere((f) => f.id == ball.id).defaultRole,
        DefaultRole.movable);
  });

  testWidgets('find figures again replaces the figures (undoable)',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    final controller = controllerOf(tester);
    await tapImage(tester, 50, 75);
    await tapTool(tester, 'reviewDelete');
    expect(controller.session!.figures, hasLength(2));
    await tester.tap(find.byKey(const ValueKey('reviewMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find figures again'));
    await settle(tester);
    expect((segmenter as _FakeSegmenter).calls, 2);
    expect(controller.session!.figures, hasLength(3));
    final keys = controller.session!.figures.map((f) => f.key).toSet();
    expect(keys, hasLength(3));
    controller.undo();
    expect(controller.session!.figures, hasLength(2));
  });

  testWidgets('refine edge replaces the mask with the GrabCut result',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    final controller = controllerOf(tester);
    await tapTool(tester, 'reviewRefine'); // disabled without a selection
    expect(cutter.refinedInputs, isEmpty);
    await tapImage(tester, 50, 75);
    final key = controller.session!.selectedFigure!.key;
    cutter.refined = rect(_workW, _workH, 25, 35, 75, 115);
    await tapTool(tester, 'reviewRefine');
    await settle(tester);
    expect(cutter.refinedInputs, hasLength(1));
    expect(controller.session!.figure(key)!.mask.area, 50 * 80);
    controller.undo();
    expect(controller.session!.figure(key)!.mask.area, 60 * 90);
  });

  testWidgets('several drawings: save goes on to the next one', (tester) async {
    final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
    await pump(tester, FigureReviewScreen(drawings: [drawing, second]),
        locale: const Locale('de'));
    expect(saying('Figuren: Bild 1 von 2'), findsOneWidget);
    expect(actionSaying('Weiter'), findsOneWidget);
    await saveReview(tester);
    expect(saying('Figuren: Bild 2 von 2'), findsOneWidget);
    expect(actionSaying('Speichern'), findsOneWidget);
    await saveReview(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    expect(await tester.runAsync(() => library.figures(drawing: second.id)),
        hasLength(3));
  });

  for (final (size, label) in _sizes) {
    testWidgets(
        'several drawings: back goes to the previous drawing with its saved '
        'figures, Discard too; leaving the first asks while later ones '
        'aren\'t reviewed (plan exploration-fixes, $label)', (tester) async {
      final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
      await pump(tester, FigureReviewScreen(drawings: [drawing, second]),
          size: size);
      Future<List<Figure>> saved(Drawing d) async =>
          (await tester.runAsync(() => library.figures(drawing: d.id)))!;

      // Drawing 1: one figure removed, saved; on to drawing 2.
      await tapImage(tester, 50, 75);
      await tapTool(tester, 'reviewDelete');
      await saveReview(tester);
      expect(saying('Figures: picture 2 of 2'), findsOneWidget);
      expect(await saved(drawing), hasLength(2));

      // Back without changes: drawing 1 again, with its saved figures.
      await tester.tap(backMark());
      await settle(tester);
      expect(saying('Figures: picture 1 of 2'), findsOneWidget);
      expect(controllerOf(tester).drawing.id, drawing.id);
      final figures = controllerOf(tester).session!.figures;
      expect(figures, hasLength(2));
      expect({for (final f in figures) f.savedId},
          {for (final f in await saved(drawing)) f.id});
      // Saving again replaces them: no duplicates.
      await saveReview(tester);
      expect(saying('Figures: picture 2 of 2'), findsOneWidget);
      expect(await saved(drawing), hasLength(2));

      // Back with changes: the question; "Discard" drops them and goes back.
      // (The "saved" note would cover the tools on a phone.)
      hideNote(tester.element(find.byType(FigureReviewScreen)));
      await tester.pumpAndSettle();
      await tapImage(tester, 50, 75);
      await tapTool(tester, 'reviewDelete');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reviewLeaveDialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reviewLeaveDiscard')));
      await settle(tester);
      expect(saying('Figures: picture 1 of 2'), findsOneWidget);
      expect(await saved(second), isEmpty);

      // Drawing 1, drawing 2 not reviewed: back asks; "Continue" stays, "Stop" leaves.
      final question = find.byKey(const ValueKey('leaveUnreviewedDialog'));
      await tester.tap(backMark());
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      expect(
          find.text('1 picture is saved but its figures aren\'t cut yet. '
              'You can cut them later in the Pictures tab.'),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('leaveUnreviewedContinue')));
      await settle(tester);
      expect(question, findsNothing);
      expect(saying('Figures: picture 1 of 2'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('leaveUnreviewedStop')));
      await settle(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(await saved(drawing), hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'several drawings: back with changes and "Save" saves and goes back '
        'too; then leaving the first doesn\'t ask (plan exploration-fixes, '
        '$label)', (tester) async {
      final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
      await pump(tester, FigureReviewScreen(drawings: [drawing, second]),
          size: size);
      await saveReview(tester);
      expect(saying('Figures: picture 2 of 2'), findsOneWidget);
      hideNote(tester.element(find.byType(FigureReviewScreen)));
      await tester.pumpAndSettle();
      await tapImage(tester, 50, 75);
      await tapTool(tester, 'reviewDelete');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reviewLeaveSave')));
      await settle(tester);
      expect(saying('Figures: picture 1 of 2'), findsOneWidget);
      expect(await tester.runAsync(() => library.figures(drawing: second.id)),
          hasLength(2));
      // Every drawing was reviewed: back leaves without the question.
      await tester.tap(backMark());
      await settle(tester);
      expect(find.byKey(const ValueKey('leaveUnreviewedDialog')), findsNothing);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the step title fits on every screen, whole ($label)',
        (tester) async {
      final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
      await pump(tester, FigureReviewScreen(drawings: [drawing, second]),
          size: size, locale: const Locale('de'));
      expectWholeHeading(tester, 'Figuren: Bild 1 von 2',
          beside: ['reviewUndo', 'reviewRedo', 'reviewSave']);
    });
  }

  // Usability U34: on a tablet held upright the canvas takes the whole width, the figure's
  // name and view lie under it and the tools are a strip at the bottom; held sideways the
  // tools are a column and the figure's panel stands at the side.
  testWidgets(
      'tablet portrait: the canvas takes the width, the tools are a bottom strip',
      (tester) async {
    const size = Size(1024, 1366);
    await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
    final mat = tester.getRect(find.descendant(
        of: find.byType(ReviewCanvas), matching: find.byType(DrawingMat)));
    expect(mat.left, 0);
    expect(mat.width, size.width, reason: 'no side panel beside the canvas');
    expect(mat.height, greaterThan(size.height * 0.5));
    final tools = tester.getRect(find.byKey(const ValueKey('reviewTools')));
    expect(tools.width, size.width);
    expect(tools.top, greaterThan(mat.bottom));
    expect(size.height - tools.bottom, lessThan(24));
    // The figure's fields: under the canvas, over the tools, name and view side by side.
    await tapImage(tester, 50, 75);
    expect(
        tester.getRect(find.descendant(
            of: find.byType(ReviewCanvas), matching: find.byType(DrawingMat))),
        mat,
        reason: 'choosing a figure leaves the picture where it is');
    final panel =
        tester.getRect(find.byKey(const ValueKey('figurePanelBelow')));
    expect(panel.top, greaterThanOrEqualTo(mat.bottom));
    expect(panel.bottom, lessThanOrEqualTo(tools.top));
    expect(panel.width, size.width);
    final name = tester.getRect(find.byKey(const ValueKey('figureName')));
    final view = tester.getRect(find.byKey(const ValueKey('view-side')));
    expect(view.left, greaterThan(name.right));
    expect(find.byKey(const ValueKey('figureRow')), findsNothing);
    // Every tool is one of the look's tiles with its label, big enough to tap.
    for (final key in ['tool-select', 'tool-cut', 'reviewMerge']) {
      final tile = find.descendant(
          of: find.byKey(ValueKey(key)), matching: find.byType(DrawnTile));
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile).shortestSide, greaterThanOrEqualTo(72));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet landscape: the tools at the left, the panel at the right',
      (tester) async {
    const size = Size(1366, 1024);
    await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
    final mat = tester.getRect(find.descendant(
        of: find.byType(ReviewCanvas), matching: find.byType(DrawingMat)));
    final tools = tester.getRect(find.byKey(const ValueKey('reviewTools')));
    final panel = tester.getRect(find.byType(FigurePanel));
    expect(tools.right, lessThanOrEqualTo(mat.left));
    expect(panel.left, greaterThanOrEqualTo(mat.right));
    expect(find.byKey(const ValueKey('figurePanelBelow')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // The scissors moment (plan design-scan, Decision 3): a newly cut figure gets its dashed
  // line and lifts, once, within 600 ms; with reduced motion it is simply there.
  for (final still in [false, true]) {
    testWidgets(
        'a newly drawn figure ${still ? 'is simply shown with reduced motion' : 'gets the scissors moment, at most 600 ms'}',
        (tester) async {
      if (still) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      await pump(tester, FigureReviewScreen(drawings: [drawing]),
          size: const Size(1024, 1366));
      await tester.pumpAndSettle();
      final controller = controllerOf(tester);
      final before = controller.session!.figures.length;
      await tapTool(tester, 'tool-lassoNew');
      expect(tester.hasRunningAnimations, isFalse);
      // A new figure in the free corner at the bottom right.
      final gesture = await tester.startGesture(at(tester, 160, 100));
      for (final (x, y) in [(195.0, 100.0), (195.0, 140.0), (160.0, 140.0)]) {
        await gesture.moveTo(at(tester, x, y));
      }
      await gesture.up();
      await tester.pump();
      expect(controller.session!.figures, hasLength(before + 1));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, !still);
      if (!still) {
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.hasRunningAnimations, isTrue, reason: 'still lifting');
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse,
            reason: 'over within 600 ms');
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the review fits at text scale 2.0 on a phone', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
    await pump(tester, FigureReviewScreen(drawings: [drawing, second]),
        locale: const Locale('de'));
    expect(tester.takeException(), isNull);
    expectWholeHeading(tester, 'Figuren: Bild 1 von 2',
        beside: ['reviewUndo', 'reviewRedo', 'reviewSave']);
  });

  testWidgets('a drawing without a file shows a message', (tester) async {
    await tester.runAsync(() async {
      for (final file in root.listSync(recursive: true)) {
        if (file is File && file.path.endsWith('.jpg')) file.deleteSync();
      }
    });
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    expect(find.byKey(const ValueKey('reviewLoadFailed')), findsOneWidget);
  });

  testWidgets(
      'saving says how many figures were saved, after the review closes',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]),
        locale: const Locale('de'));
    await saveReview(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
    expect(find.text('3 Figuren gespeichert.'), findsOneWidget);
  });

  testWidgets('no figures found: the hint points to "New figure"',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    final controller = controllerOf(tester);
    while (controller.session!.figures.isNotEmpty) {
      controller.session!.selectOnly(controller.session!.figures.first.key);
      controller.delete();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('No figures found'), findsOneWidget);
  });

  Future<List<Figure>> saveOnce(WidgetTester tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    await saveReview(tester);
    return (await tester.runAsync(() => library.figures()))!;
  }

  Future<void> deleteFiles(WidgetTester tester, String folder) async {
    await tester.runAsync(() async {
      for (final file in Directory('${root.path}/$folder').listSync()) {
        file.deleteSync();
      }
    });
  }

  testWidgets('a missing mask file is rebuilt from the sprite', (tester) async {
    final saved = await saveOnce(tester);
    await deleteFiles(tester, 'masks');
    await tester.tap(find.text('open'));
    await settle(tester);
    final figures = controllerOf(tester).session!.figures;
    expect(
        figures.map((f) => f.savedId).toSet(), saved.map((f) => f.id).toSet());
    expect((segmenter as _FakeSegmenter).calls, 1);
  });

  testWidgets(
      'a saved figure that can\'t be read fails the load instead of being dropped',
      (tester) async {
    await saveOnce(tester);
    await deleteFiles(tester, 'masks');
    await deleteFiles(tester, 'sprites');
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.byKey(const ValueKey('reviewLoadFailed')), findsOneWidget);
    expect(find.byKey(const ValueKey('reviewSave')), findsOneWidget);
    expect(actionEnabled(tester, 'reviewSave'), isFalse);
    expect(await tester.runAsync(() => library.figures()), hasLength(3));
  });

  testWidgets('a drawing that fails to load can be retried or skipped',
      (tester) async {
    final second = (await tester.runAsync(() => library.addDrawing(_jpeg)))!;
    final failing = _FailingSegmenter();
    segmenter = failing;
    await pump(tester, FigureReviewScreen(drawings: [drawing, second]));
    expect(find.byKey(const ValueKey('reviewLoadFailed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reviewRetry')));
    await settle(tester);
    expect(failing.calls, 2);
    expect(find.byKey(const ValueKey('reviewLoadFailed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reviewSkip')));
    await settle(tester);
    expect(saying('Figures: picture 2 of 2'), findsOneWidget);
    expect(controllerOf(tester).drawing.id, second.id);
    await tester.tap(find.byKey(const ValueKey('reviewSkip')));
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsNothing);
  });

  testWidgets('find figures again keeps the saved figures and their names',
      (tester) async {
    final saved = await saveOnce(tester);
    await tester.tap(find.text('open'));
    await settle(tester);
    final controller = controllerOf(tester);
    final key = controller.session!.figureAt(50, 75)!.key;
    controller.setName(key, 'Mimi');
    await controller.findAgain();
    await settle(tester);
    expect((segmenter as _FakeSegmenter).calls, 2);
    final figures = controller.session!.figures;
    expect(
        figures.map((f) => f.savedId).toSet(), saved.map((f) => f.id).toSet());
    expect(figures.where((f) => f.name == 'Mimi'), hasLength(1));
  });

  testWidgets('switching tools mid-stroke leaves drawing working',
      (tester) async {
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    final controller = controllerOf(tester);
    await tapTool(tester, 'tool-cut');
    final finger = await tester.startGesture(at(tester, 80, 20));
    await finger.moveTo(at(tester, 80, 130));
    controller.setTool(ReviewTool.select);
    await tester.pump();
    controller.setTool(ReviewTool.cut);
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    // The interrupted stroke did nothing; a new one cuts.
    expect(controller.session!.figures, hasLength(3));
    await strokeImage(tester, [(50, 20), (50, 75), (50, 130)]);
    expect(controller.session!.figures, hasLength(4));
  });

  testWidgets('the figure panel is inert while the review is busy',
      (tester) async {
    final slow = _SlowCutter();
    cutter = slow;
    await pump(tester, FigureReviewScreen(drawings: [drawing]),
        size: const Size(1366, 1024));
    final controller = controllerOf(tester);
    await tapImage(tester, 50, 75);
    final key = controller.session!.selectedFigure!.key;
    await tester.ensureVisible(find.byKey(const ValueKey('reviewRefine')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reviewRefine')));
    await tester.pump();
    expect(controller.phase, ReviewPhase.busy);
    await tester.tap(find.byKey(const ValueKey('view-top')),
        warnIfMissed: false);
    await tester.pump();
    expect(controller.session!.figure(key)!.orientation,
        FigureOrientation.sideRight);
    slow.release.complete();
    await settle(tester);
    expect(controller.phase, ReviewPhase.editing);
    await tester.tap(find.byKey(const ValueKey('view-top')));
    await tester.pumpAndSettle();
    expect(
        controller.session!.figure(key)!.orientation, FigureOrientation.top(0));
  });

  testWidgets('back waits while the review is busy', (tester) async {
    final slow = _SlowCutter();
    cutter = slow;
    await pump(tester, FigureReviewScreen(drawings: [drawing]));
    final controller = controllerOf(tester);
    await tapImage(tester, 50, 75);
    await tapTool(tester, 'reviewDelete'); // dirty
    await tapImage(tester, 115, 75);
    final refine = find.byKey(const ValueKey('reviewRefine'));
    await tester.ensureVisible(refine);
    await tester.pumpAndSettle();
    await tester.tap(refine);
    await tester.pump();
    expect(controller.phase, ReviewPhase.busy);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const ValueKey('reviewLeaveDialog')), findsNothing);
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    slow.release.complete();
    await settle(tester);
    expect(controller.phase, ReviewPhase.editing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reviewLeaveDialog')), findsOneWidget);
  });

  testWidgets('the library opens a drawing review', (tester) async {
    await pump(tester, const Scaffold(body: ImagesTab()));
    await tester.tap(find.byKey(ValueKey('openDrawing-${drawing.id.value}')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('itemPageMore')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('drawingReview')));
    await settle(tester);
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    expect(controllerOf(tester).drawing.id, drawing.id);
  });

  group('cut more from this image', () {
    /// Saves the left figure and the prop (drawing pixels) with a tag on the left one.
    Future<List<Figure>> saveExisting(WidgetTester tester) async {
      final saved = (await tester.runAsync(() async {
        FigureDraft draft(Candidate c, DefaultRole role, String name) =>
            FigureDraft(
              spritePng: _encodeMask(c.mask),
              maskPng: _encodeMask(c.mask),
              box: c.box,
              defaultRole: role,
              name: name,
            );
        final saved = await library.saveFigures(drawing.id, [
          draft(_candidates[1], DefaultRole.actor, 'Lotte'),
          draft(_candidates[2], DefaultRole.movable, 'Ball'),
        ]);
        await library.setFigureTags(saved.first.id, ['family']);
        return saved;
      }))!;
      return saved;
    }

    for (final (size, label) in _sizes) {
      testWidgets('shows the existing figures as numbered references ($label)',
          (tester) async {
        await saveExisting(tester);
        await pump(tester,
            FigureReviewScreen(drawings: [drawing], mode: ReviewMode.more),
            size: size);
        final controller = controllerOf(tester);
        expect(saying('Cut more'), findsOneWidget);
        expect(actionSaying('Add figures'), findsOneWidget);
        expect(controller.references, hasLength(2));
        expect(find.byKey(const ValueKey('reference-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('reference-1')), findsOneWidget);
        // The candidates matching a saved figure (IoU ≥ 0.8) are left out.
        expect(controller.session!.figures, hasLength(1));
        expect(controller.session!.figures.single.mask.isSet(120, 75), isTrue);
        expect(find.byKey(const ValueKey('tool-copyIn')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (size, label) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        testWidgets(
            '"Cut out the figures the AI found" proposes only those '
            '(plan ai-cut-assist, $label, ${locale.languageCode})',
            (tester) async {
          await saveExisting(tester);
          await tester.runAsync(() => library.applyAnalysis(
              drawing.id,
              DrawingAnalysis(
                formatVersion: 2,
                model: 'test/model',
                language: 'en',
                drawing: DrawingFindings(),
                figures: [
                  FigureFinding(
                      box: NormRect(0.1, 0.2, 0.4, 0.8), name: 'Lotte'),
                  FigureFinding(
                      box: NormRect(0.4, 0.2, 0.75, 0.8), name: 'Rita'),
                  FigureFinding(
                      box: NormRect(0, 0.9, 0.05, 0.95), name: 'Mouse'),
                  FigureFinding(name: 'Cloud'),
                ],
              )));
          final before =
              (await tester.runAsync(() => library.analysis(drawing.id)))!;
          expect(before.findingsToCut(), [1, 2]);
          await pump(
              tester,
              FigureReviewScreen(
                  drawings: [drawing],
                  mode: ReviewMode.more,
                  aiFoundOnly: true),
              size: size,
              locale: locale);
          final controller = controllerOf(tester);
          expect(controller.references, hasLength(2));
          expect({for (final f in controller.session!.figures) f.name},
              {'Rita', 'Mouse'});
          expect(
              controller.session!.figures
                  .singleWhere((f) => f.name == 'Mouse')
                  .foundByAi,
              isTrue);
          expect(actionSaying(l10nOf(locale).reviewMoreSave), findsOneWidget);
          expect(tester.takeException(), isNull);

          await saveReview(tester);
          final saved = (await tester.runAsync(() => library.figures()))!;
          expect({for (final f in saved) f.name},
              {'Lotte', 'Ball', 'Rita', 'Mouse'});
          final after =
              (await tester.runAsync(() => library.analysis(drawing.id)))!;
          expect(after.unmatchedFindings, [3]);
          expect(after.findingsToCut(), isEmpty);
        });
      }
    }

    testWidgets(
        'nothing new found: the hint says so and "New figure" is in view '
        '(phone portrait, U10)', (tester) async {
      await tester.runAsync(() => library.saveFigures(drawing.id, [
            for (final c in _candidates)
              FigureDraft(
                spritePng: _encodeMask(c.mask),
                maskPng: _encodeMask(c.mask),
                box: c.box,
                defaultRole: DefaultRole.movable,
              ),
          ]));
      await pump(tester,
          FigureReviewScreen(drawings: [drawing], mode: ReviewMode.more));
      expect(controllerOf(tester).session!.figures, isEmpty);
      expect(find.textContaining('No new figures found'), findsOneWidget);
      expect(find.textContaining('No figures found'), findsNothing);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final newFigure =
          tester.getRect(find.byKey(const ValueKey('tool-lassoNew')));
      expect(newFigure.right, lessThanOrEqualTo(screen.width));
      expect(newFigure.bottom, lessThanOrEqualTo(screen.height));
    });

    testWidgets('copy in, merge and add: the existing figures stay',
        (tester) async {
      final existing = await saveExisting(tester);
      await pump(tester,
          FigureReviewScreen(drawings: [drawing], mode: ReviewMode.more),
          size: const Size(1366, 1024));
      final controller = controllerOf(tester);
      await tapTool(tester, 'tool-copyIn');
      await tapImage(tester, 2, 2);
      expect(controller.note, ReviewNote.copyMissed);
      await tapImage(tester, 50, 75);
      expect(controller.session!.figures, hasLength(2));
      final copy = controller.session!.figures.last;
      expect(copy.savedId, isNull);
      expect(copy.name, 'Lotte');
      // Merge the copy with the new figure next to it into one combined figure.
      await tapTool(tester, 'tool-select');
      await tapImage(tester, 120, 75);
      await tapTool(tester, 'reviewMerge');
      expect(controller.session!.figures, hasLength(1));

      await saveReview(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      final after = (await tester.runAsync(() => library.figures()))!;
      expect(after, hasLength(3));
      expect(after.take(2).map((f) => f.id), existing.map((f) => f.id));
      expect(after.first.tags, ['family']);
      expect(after.last.box, PixelBox(x: 40, y: 60, width: 260, height: 180));
      // The automatic plate follows in the background (waited for up to 10 s of real time).
      Iterable<Figure> plates = const [];
      final watch = Stopwatch()..start();
      while (plates.isEmpty && watch.elapsed < const Duration(seconds: 10)) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        plates =
            (await tester.runAsync(() => library.figures(withPlates: true)))!
                .where((f) => f.isPlate);
      }
      expect(plates.single.plate, const AllCutOutsRemoved());
      expect(remover.calls, greaterThanOrEqualTo(1));
    });

    testWidgets('nothing new: saving adds nothing', (tester) async {
      await saveExisting(tester);
      await pump(tester,
          FigureReviewScreen(drawings: [drawing], mode: ReviewMode.more));
      final controller = controllerOf(tester);
      await tapImage(tester, 120, 75);
      await tapTool(tester, 'reviewDelete');
      expect(controller.session!.figures, isEmpty);
      await saveReview(tester);
      expect(find.byType(FigureReviewScreen), findsNothing);
      expect((await tester.runAsync(() => library.figures()))!, hasLength(2));
    });

    testWidgets('the library opens a "Cut more" round', (tester) async {
      await pump(tester, const Scaffold(body: ImagesTab()));
      await tester.tap(find.byKey(ValueKey('openDrawing-${drawing.id.value}')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('drawingCutMore')));
      await settle(tester);
      expect(controllerOf(tester).mode, ReviewMode.more);
    });
  });

  group('with the AI scan\'s analysis (plan ai-scan)', () {
    final analysis = DrawingAnalysis(
      formatVersion: 2,
      model: 'test/model',
      language: 'en',
      drawing: DrawingFindings(title: 'Granny and the ball'),
      figures: [
        // The left figure (40–160 × 60–240 of 400 × 300).
        FigureFinding(
            box: NormRect(0.1, 0.2, 0.4, 0.8),
            name: 'Granny',
            role: DefaultRole.actor,
            makesSounds: true,
            orientation: FigureOrientation.sideLeft,
            what: 'grandmother'),
        // The prop (330–360 × 30–60).
        FigureFinding(
            box: NormRect(0.82, 0.1, 0.9, 0.2),
            name: 'Ball',
            role: DefaultRole.movable,
            what: 'ball'),
        // Nothing there.
        FigureFinding(box: NormRect(0, 0.9, 0.05, 0.95), name: 'Mouse'),
      ],
    );

    // Nothing is drawn where the third finding is: the cut assist finds nothing there.
    setUp(() => cutter.cuts = (_) => null);

    for (final (size, label) in _sizes) {
      testWidgets(
          'new figures show the AI\'s names and roles; saving records them '
          '($label)', (tester) async {
        await tester
            .runAsync(() => library.applyAnalysis(drawing.id, analysis));
        await pump(tester, FigureReviewScreen(drawings: [drawing]), size: size);
        final controller = controllerOf(tester);
        final figures = controller.session!.figures;
        expect(
            [for (final f in figures) f.name]..sort(), ['', 'Ball', 'Granny']);
        final granny = figures.firstWhere((f) => f.name == 'Granny');
        expect(granny.orientation, FigureOrientation.sideLeft);
        expect(granny.defaultRole, DefaultRole.actor);

        // The family renames the ball.
        await tapImage(tester, 172, 22);
        await openFigure(tester);
        expect(find.byKey(const ValueKey('figureNamedByAi')), findsOneWidget);
        await tester.enterText(
            find.byKey(const ValueKey('figureName')), 'Kugel');
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('figureNamedByAi')), findsNothing);
        if (find.byKey(const ValueKey('figureRowOpen')).evaluate().isNotEmpty) {
          await tester.binding.handlePopRoute(); // closes the phone's sheet
          await tester.pumpAndSettle();
        }
        await saveReview(tester);

        final saved = (await tester.runAsync(() => library.figures()))!;
        final grannyFigure = saved.firstWhere((f) => f.name == 'Granny');
        expect(grannyFigure.namedByAi, isTrue);
        expect(grannyFigure.orientation, FigureOrientation.sideLeft);
        final ball = saved.firstWhere((f) => f.name == 'Kugel');
        expect(ball.familyEdited, {FigureField.name});
        final record =
            (await tester.runAsync(() => library.analysis(drawing.id)))!;
        final applied = record.applied.of(grannyFigure.id)!;
        expect(applied.finding, 0);
        expect(applied.fields[FigureField.name], const Change(null, 'Granny'));
        expect(
            applied.fields[FigureField.orientation],
            const Change(
                FigureOrientation.sideRight, FigureOrientation.sideLeft));
        expect(applied.description!.after!.what, 'grandmother');
        expect(record.applied.of(ball.id)!.fields.containsKey(FigureField.name),
            isFalse,
            reason: 'the family\'s name stays');
        expect(record.unmatchedFindings, [2]);
      });
    }

    testWidgets(
        'a name the family clears stays cleared; finding again offers the '
        'AI\'s values to new figures', (tester) async {
      await tester.runAsync(() => library.applyAnalysis(drawing.id, analysis));
      await pump(tester, FigureReviewScreen(drawings: [drawing]));
      final controller = controllerOf(tester);
      var granny =
          controller.session!.figures.firstWhere((f) => f.name == 'Granny');
      // Delete Granny and find again: the new cut takes the AI's values again.
      controller.session!.selectOnly(granny.key);
      controller.delete();
      expect(
          controller.session!.figures.any((f) => f.name == 'Granny'), isFalse);
      await controller.findAgain();
      await settle(tester);
      granny =
          controller.session!.figures.firstWhere((f) => f.name == 'Granny');
      expect(granny.ai!.finding, 0);

      controller.setName(granny.key, '');
      await saveReview(tester);
      final saved = (await tester.runAsync(() => library.figures()))!;
      expect(saved.where((f) => f.name == 'Granny'), isEmpty,
          reason: 'the family cleared it');
      expect(saved.where((f) => f.familyEdited.contains(FigureField.name)),
          hasLength(1));
    });
  });

  group('after an AI scan (plan ai-results-review)', () {
    final analysis = DrawingAnalysis(
      formatVersion: 2,
      model: 'test/model',
      language: 'en',
      drawing: DrawingFindings(title: 'Granny and the ball'),
      figures: [
        FigureFinding(box: NormRect(0.1, 0.2, 0.4, 0.8), name: 'Granny'),
      ],
    );
    setUp(() => cutter.cuts = (_) => null);

    testWidgets(
        'the last save of an analysed picture goes on to the AI\'s results',
        (tester) async {
      await tester.runAsync(() => library.applyAnalysis(drawing.id, analysis));
      await pump(tester,
          FigureReviewScreen(drawings: [drawing], checkAiResults: true));
      await saveReview(tester);
      expect(find.byKey(const ValueKey('aiResultsPages')), findsOneWidget);
      expect(find.byKey(const ValueKey('fieldUndo-title')), findsOneWidget);
      // The note on what was saved doesn't cover "Next".
      expect(find.byKey(const ValueKey('reviewSaved')), findsOneWidget);
      expect(find.byKey(const ValueKey('aiResultsNext')).hitTestable(),
          findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('aiResultsDone')));
      await settle(tester);
      expect(find.text('open'), findsOneWidget, reason: 'back where it began');
    });

    testWidgets('a picture without an analysis just closes', (tester) async {
      await pump(tester,
          FigureReviewScreen(drawings: [drawing], checkAiResults: true));
      await saveReview(tester);
      expect(find.byKey(const ValueKey('aiResultsPages')), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  testWidgets(
      'a new cut of a figure the AI found: the saved note offers to ask the '
      'AI again; cancel sends nothing (plan ask-the-ai-again)', (tester) async {
    final analyzer = FakeAnalyzer(const []);
    final extra = [drawingAnalyzerProvider.overrideWithValue(analyzer)];
    await pump(tester, FigureReviewScreen(drawings: [drawing]), extra: extra);
    // The first save: one figure grown big enough (240 × 260 px of the drawing).
    var controller = controllerOf(tester);
    final big = controller.session!.figures.first.key;
    controller.session!
        .replaceMask(big, rect(_workW, _workH, 10, 10, 130, 140));
    await saveReview(tester);
    expect(find.byKey(const ValueKey('reviewSaved')), findsOneWidget);
    expect(find.byKey(const ValueKey('reviewSavedAskAgain')), findsNothing,
        reason: 'new figures, no AI finding');
    final saved = (await tester.runAsync(() => library.figures()))!
        .firstWhere((f) => f.box.width == 240);
    // The AI scan finds it.
    await tester.runAsync(() => library.applyAnalysis(
        drawing.id,
        DrawingAnalysis(
            formatVersion: 2,
            model: 'test/model',
            language: 'en',
            drawing: DrawingFindings(),
            figures: [
              FigureFinding(
                  box: NormRect(0.05, 0.067, 0.65, 0.933), name: 'Granny'),
            ])));
    expect(
        (await tester.runAsync(() => library.analysis(drawing.id)))!
            .applied
            .of(saved.id),
        isNotNull);

    // The family fixes its cut and saves: the note offers to ask the AI again.
    await pump(tester, FigureReviewScreen(drawings: [drawing]), extra: extra);
    controller = controllerOf(tester);
    final again =
        controller.session!.figures.firstWhere((f) => f.savedId == saved.id);
    controller.session!
        .replaceMask(again.key, rect(_workW, _workH, 12, 10, 130, 140));
    await saveReview(tester);
    expect(find.text('open'), findsOneWidget, reason: 'the review closed');
    await tester.tap(find.byKey(const ValueKey('reviewSavedAskAgain')));
    await settle(tester);
    expect(find.byKey(const ValueKey('askAgainQuestion')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('askAgainCancel')));
    await settle(tester);
    expect(analyzer.assessmentsSent, isEmpty);
    expect(tester.takeException(), isNull);
  });

  group('with the cut assist (plan ai-cut-assist)', () {
    // Two findings on the left figure (work 20–80 × 30–120): a merge, split between them; a
    // mouse where the local search found nothing (cut in its box, work 0–10 × 135–143).
    final analysis = DrawingAnalysis(
      formatVersion: 2,
      model: 'test/model',
      language: 'en',
      drawing: DrawingFindings(),
      figures: [
        FigureFinding(
            box: NormRect(0.1, 0.2, 0.25, 0.8),
            name: 'Anna',
            role: DefaultRole.actor),
        FigureFinding(
            box: NormRect(0.25, 0.2, 0.4, 0.8),
            name: 'Ben',
            role: DefaultRole.actor),
        FigureFinding(
            box: NormRect(0, 0.9, 0.05, 0.95),
            name: 'Mouse',
            role: DefaultRole.movable),
      ],
    );

    for (final (size, label) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        testWidgets(
            'the AI\'s figures are cut, marked and can be removed '
            '($label, ${locale.languageCode})', (tester) async {
          await tester
              .runAsync(() => library.applyAnalysis(drawing.id, analysis));
          await pump(tester, FigureReviewScreen(drawings: [drawing]),
              size: size, locale: locale);
          final controller = controllerOf(tester);
          final figures = controller.session!.figures;
          final found = [
            for (final f in figures)
              if (f.foundByAi) f.name
          ]..sort();
          expect(found, ['Anna', 'Ben', 'Mouse']);
          expect(cutter.separated, hasLength(1), reason: 'the merge');
          expect(cutter.cutBoxes, [analysis.figures[2].box]);
          for (final f in figures.where((f) => f.foundByAi)) {
            expect(find.byKey(ValueKey('aiBadge-${f.key}')), findsOneWidget);
          }
          final badge = l10nOf(locale).reviewFoundByAiBadge;
          expect(find.bySemanticsLabel(badge), findsNWidgets(3));

          // Select the mouse: the hint says the AI found it; delete it.
          final mouse = figures.firstWhere((f) => f.name == 'Mouse');
          controller.session!.selectOnly(mouse.key);
          controller.setTool(ReviewTool.select);
          await tester.pumpAndSettle();
          expect(find.text(l10nOf(locale).reviewHintFoundByAi), findsOneWidget);
          controller.delete();
          await tester.pumpAndSettle();
          expect(find.byKey(ValueKey('aiBadge-${mouse.key}')), findsNothing);
          expect(tester.takeException(), isNull);

          await saveReview(tester);
          final saved = (await tester.runAsync(() => library.figures()))!;
          expect([for (final f in saved) f.name ?? ''],
              containsAll(['Anna', 'Ben']));
          expect(saved.where((f) => f.name == 'Mouse'), isEmpty);
          final record =
              (await tester.runAsync(() => library.analysis(drawing.id)))!;
          expect(record.unmatchedFindings, [2],
              reason: 'the removed mouse stays open in the record');
        });
      }
    }

    for (final (size, label) in [_sizes.first, _sizes.last]) {
      testWidgets(
          'with the on-device model, the model cuts each finding in its box '
          '(plan cut-out-fix; $label)', (tester) async {
        await tester
            .runAsync(() => library.applyAnalysis(drawing.id, analysis));
        final model = _BoxModel();
        await pump(tester, FigureReviewScreen(drawings: [drawing]),
            size: size, model: model);
        final figures = controllerOf(tester).session!.figures;
        expect(
            [
              for (final f in figures)
                if (f.foundByAi) f.name
            ]..sort(),
            ['Anna', 'Ben', 'Mouse']);
        expect(model.asked, hasLength(1), reason: 'one encoder run');
        expect(model.asked.single, [for (final f in analysis.figures) f.box]);
        expect(cutter.separated, isEmpty, reason: 'no split with the model');
        expect(cutter.cutBoxes, isEmpty);
        expect(
            find.bySemanticsLabel(
                l10nOf(const Locale('en')).reviewFoundByAiBadge),
            findsNWidgets(3));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'a failing cut leaves the review as without the assist '
        '(phone portrait, code review)', (tester) async {
      await tester.runAsync(() => library.applyAnalysis(drawing.id, analysis));
      cutter.cuts = (_) => throw StateError('OpenCV failed');
      await pump(tester, FigureReviewScreen(drawings: [drawing]));
      final controller = controllerOf(tester);
      expect(controller.phase, ReviewPhase.editing);
      final figures = controller.session!.figures;
      expect(figures.where((f) => f.foundByAi), isEmpty);
      // The figures found on the device still take the AI's names they match.
      expect(figures.where((f) => f.ai != null), isNotEmpty);
      expect(find.byKey(const ValueKey('reviewLoadFailed')), findsNothing);
    });
  });
}

/// A cut-out model that cuts each box as the box itself (plan cut-out-fix).
final class _BoxModel implements FigureModel {
  final asked = <List<NormRect>>[];

  @override
  Future<bool> available() async => true;

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) async {
    asked.add(boxes);
    return [
      for (final b in boxes)
        () {
          final p = b.toPixels(image.width, image.height);
          final mask = Mask.empty(image.width, image.height);
          for (var y = p.y; y < p.y + p.height; y++) {
            mask.pixels.fillRange(
                y * image.width + p.x, y * image.width + p.x + p.width, 255);
          }
          return mask;
        }(),
    ];
  }
}
