// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider, aiNeedsSetUpProvider;
import 'package:kritzel_theater/features/drawings/library/data/drawing_files.dart';
import 'package:kritzel_theater/features/drawings/library/data/drawings_database.dart';
import 'package:kritzel_theater/features/drawings/library/data/drift_drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_library.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/library_providers.dart';
import 'package:kritzel_theater/features/drawings/review/domain/mask_ops.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review.dart';
import 'package:kritzel_theater/features/drawings/review/domain/review_ports.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_providers.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/domain/drawing_analyzer.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/corner_editor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/real_io.dart';
import '../ai_scan/fake_analyzer.dart';
import '../../../support/look_app.dart';
import '../../../support/finding.dart';

/// A 1×1 transparent PNG.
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

class _FakePhoto implements PickedPhoto {
  _FakePhoto(this.bytes, {this.slow = false});

  final Uint8List bytes;

  /// Reading waits for a (fake) timer, so the UI stays busy until the test pumps.
  final bool slow;
  int discarded = 0;

  @override
  Future<Uint8List> readBytes() async {
    if (slow) await Future<void>.delayed(const Duration(milliseconds: 100));
    return bytes;
  }

  @override
  Future<void> discard() async => discarded++;
}

class _FakeSource implements PhotoSource {
  _FakeSource(this.photos);

  final List<_FakePhoto> photos;

  @override
  Future<PickedPhoto?> takePhoto() async => photos.first;

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      photos;
}

class _FakeScanner implements PaperScanner {
  final straightened = <PaperCorners>[];

  @override
  Future<PaperDetection> findPaper(Uint8List photo) async {
    if (photo.isEmpty) throw ArgumentError('Not a readable image');
    if (photo.length == 1) throw StateError('decoder crashed');
    return PaperDetection(
      width: 400,
      height: 300,
      corners: PaperCorners.inset(400, 300, inset: 0.1),
      found: true,
      preview: _png,
    );
  }

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
      {int maxLongSide = 2048}) async {
    straightened.add(corners);
    return _jpeg;
  }
}

/// The review after a scan finds nothing here; its own tests are in review_screen_test.dart.
class _NoFigures implements Segmenter, FigureCutter {
  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async => const [];

  @override
  Future<ReviewImage> prepare(Uint8List drawing,
          {int maxLongSide = reviewLongSide}) async =>
      ReviewImage(width: 30, height: 20, bytes: drawing);

  @override
  Future<Mask> refineEdge(ReviewImage image, Mask mask) async => mask;

  @override
  Future<List<FigureCut?>> cutOut(
          Uint8List drawing, List<Mask> workMasks) async =>
      [for (final _ in workMasks) null];

  @override
  Future<List<Mask>> separate(
          ReviewImage image, Mask figure, List<MaskPoint> seeds,
          {List<int>? groups}) async =>
      [figure];

  @override
  Future<Mask> readMask(Uint8List maskPng) async => throw UnimplementedError();

  @override
  Future<Mask?> cutInBox(ReviewImage image, NormRect box) async => null;

  @override
  Future<List<Mask?>> growWithInk(
          ReviewImage image, List<Mask?> masks, List<NormRect> boxes) async =>
      masks;

  @override
  Future<List<Mask>> trimToInk(ReviewImage image, List<Mask> masks) async =>
      masks;

  @override
  Future<List<Mask>> fillHoles(List<Mask> masks) async => masks;
}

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
  late _FakeScanner scanner;

  setUp(() {
    root = Directory.systemTemp.createTempSync('scan_test');
    library = DriftDrawingLibrary(
      DrawingsDatabase(NativeDatabase.memory()),
      DrawingFiles(() async => root),
      inspect: (_) async => (width: 300, height: 200, thumbnail: _png),
    );
    scanner = _FakeScanner();
  });

  tearDown(() => root.deleteSync(recursive: true));

  /// Lets real I/O (database, files) finish, then settles the UI.
  Future<void> settle(WidgetTester tester) => settleRealIo(tester);

  Future<void> pump(WidgetTester tester, Widget screen,
      {required Size size,
      List<_FakePhoto> photos = const [],
      DrawingAnalyzer? analyzer,
      bool connected = false,
      bool needsSetUp = false,
      Map<String, Object> prefs = const {},
      Locale? locale}) async {
    SharedPreferences.setMockInitialValues({...aiTestConsent, ...prefs});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        drawingLibraryProvider.overrideWithValue(library),
        paperScannerProvider.overrideWithValue(scanner),
        photoSourceProvider.overrideWithValue(_FakeSource(photos)),
        segmenterProvider.overrideWithValue(_NoFigures()),
        figureCutterProvider.overrideWithValue(_NoFigures()),
        figureModelProvider.overrideWithValue(noFigureModel),
        drawingAnalyzerProvider
            .overrideWithValue(analyzer ?? FakeAnalyzer(const [])),
        aiAccountConnectedProvider.overrideWith((ref) async => connected),
        aiNeedsSetUpProvider.overrideWith((ref) async => needsSetUp),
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

  for (final (size, label) in _sizes) {
    testWidgets('two picked photos lead through two crop steps ($label)',
        (tester) async {
      final photos = [_FakePhoto(_jpeg), _FakePhoto(_jpeg)];
      await pump(tester, const ScanScreen(), size: size, photos: photos);

      // Each step's spoken hint (plan screen-hints).
      expect(find.byKey(const ValueKey('hint-scan.pick')), findsOneWidget);
      expect(
          tester.getSize(find.byKey(const ValueKey('scanPickPhotos'))).height,
          greaterThanOrEqualTo(48));
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      expect(saying('Picture 1 of 2'), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-scan.adjust')), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-scan.pick')), findsNothing);
      for (final key in ['scanReset', 'scanRotate', 'scanSkip', 'scanSave']) {
        final button = find.byKey(ValueKey(key));
        expect(button, findsOneWidget);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      }
      for (var i = 0; i < 4; i++) {
        expect(tester.getSize(find.byKey(ValueKey('scanCorner$i'))),
            const Size.square(56));
      }

      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(saying('Picture 2 of 2'), findsOneWidget);
      expect(photos[0].discarded, 0, reason: 'kept for back');

      await tester.tap(find.byKey(const ValueKey('scanSkip')));
      await settle(tester);
      expect(find.text('1 picture saved'), findsOneWidget);
      expect(find.byKey(const ValueKey('hint-scan.done')), findsOneWidget);
      expect([for (final p in photos) p.discarded], [1, 1]);
      expect(scanner.straightened, hasLength(1));
      expect(await tester.runAsync(library.drawings), hasLength(1));

      // Below the AI step on a small screen.
      await tester.ensureVisible(find.byKey(const ValueKey('scanDone')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scanDone')));
      await settle(tester);
      expect(find.byType(ScanScreen), findsNothing);
    });
  }

  for (final (size, label) in _sizes) {
    testWidgets(
        'at the end the AI analyses each picture in turn, with "try again" '
        '($label)', (tester) async {
      final analyzer = FakeAnalyzer([
        DrawingAnalysis(
            formatVersion: 2,
            model: 'test/model',
            language: 'en',
            drawing: DrawingFindings(title: 'Owl'),
            figures: [
              FigureFinding(box: NormRect(0.1, 0.1, 0.5, 0.9), name: 'Owl'),
              FigureFinding(box: NormRect(0.6, 0.1, 0.9, 0.5), name: 'Moon'),
            ]),
        const AnalysisOffline(),
      ]);
      await pump(tester, const ScanScreen(),
          size: size,
          photos: [_FakePhoto(_jpeg), _FakePhoto(_jpeg)],
          analyzer: analyzer,
          connected: true);
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const ValueKey('scanSave')));
        await settle(tester);
      }
      expect(find.text('2 pictures saved'), findsOneWidget);
      // One "Find figures" (plan one-tap-story): with the AI first, the switch on.
      final analyze = find.byKey(const ValueKey('scanReviewFigures'));
      expect(actionSaying('Find figures'), findsOneWidget);
      expect(find.byKey(const ValueKey('scanAnalyze')), findsNothing);
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey('findFiguresWithAi')))
              .value,
          isTrue);
      expect(tester.getSize(analyze).height, greaterThanOrEqualTo(48));
      expect(
          find.textContaining('2 pictures and a little text'), findsOneWidget);
      // The estimate reads the saved pictures (real I/O, no spinner to wait for).
      final estimate = find.textContaining('less than 1 cent');
      await pumpUntilRealIo(tester, () => estimate.evaluate().isNotEmpty,
          what: 'the cost estimate', frame: Duration.zero);
      expect(estimate, findsOneWidget);
      expect(analyzer.sent, isEmpty);

      await tester.ensureVisible(analyze);
      await tester.pumpAndSettle();
      await tester.tap(analyze);
      await settle(tester);
      expect(analyzer.sent, hasLength(2));
      expect(find.byKey(const ValueKey('aiScanProgress')), findsOneWidget);
      expect(find.text('2 figures found'), findsOneWidget);
      expect(find.text('No internet connection.'), findsOneWidget);
      // A picture failed: the flow waits here (its "try again"), the review isn't opened.
      expect(find.byType(FigureReviewScreen), findsNothing);
      final saved = (await tester.runAsync(library.drawings))!;
      final analysed = [
        for (final d in saved)
          if (d.analysedAt != null) d
      ];
      expect(analysed, hasLength(1));

      analyzer.answers
        ..clear()
        ..add(DrawingAnalysis(
            formatVersion: 2,
            model: 'test/model',
            language: 'en',
            drawing: DrawingFindings(),
            figures: const []));
      final retry = find.byKey(const ValueKey('aiScanRetry-1'));
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await settle(tester);
      expect(analyzer.sent, hasLength(3));
      expect(find.text('No figures found'), findsOneWidget);
      expect(find.byKey(const ValueKey('scanAnalyzeNotice')), findsNothing,
          reason: 'every picture is analysed');
      final review = find.byKey(const ValueKey('scanReviewFigures'));
      await tester.ensureVisible(review);
      expect(actionEnabled(tester, 'scanReviewFigures'), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in _sizes) {
    testWidgets(
        'back in a crop step goes to the previous photo; saving it again '
        'replaces its drawing ($label)', (tester) async {
      final photos = [_FakePhoto(_jpeg), _FakePhoto(_jpeg)];
      await pump(tester, const ScanScreen(), size: size, photos: photos);
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(saying('Picture 2 of 2'), findsOneWidget);

      // The app bar's back arrow: the first photo's crop step, the screen stays.
      await tester.tap(backMark());
      await settle(tester);
      expect(saying('Picture 1 of 2'), findsOneWidget);
      expect(find.byType(ScanScreen), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      expect(saying('Picture 2 of 2'), findsOneWidget);

      // The system back: the same.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(saying('Picture 1 of 2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('scanSkip')));
      await settle(tester);

      // Saved three times, one drawing for the photo.
      expect(scanner.straightened, hasLength(3));
      expect(find.text('1 picture saved'), findsOneWidget);
      expect(await tester.runAsync(library.drawings), hasLength(1));
      expect([for (final p in photos) p.discarded], [1, 1]);
      // Done with a drawing saved: back asks first (plan exploration-fixes, U20); "Continue"
      // stays, "Stop" leaves.
      await tester.tap(backMark());
      await settle(tester);
      expect(
          find.byKey(const ValueKey('leaveUnreviewedDialog')), findsOneWidget);
      expect(
          find.text('1 picture is saved but its figures aren\'t cut yet. '
              'You can cut them later in the Pictures tab.'),
          findsOneWidget);
      // The look's sizes: the safe choice is the primary action (at least 64 points
      // high), the other a secondary one (at least 48).
      for (final (key, least) in const [
        ('leaveUnreviewedStop', 48),
        ('leaveUnreviewedContinue', 64),
      ]) {
        expect(tester.getSize(find.byKey(ValueKey(key))).height,
            greaterThanOrEqualTo(least));
      }
      await tester.tap(find.byKey(const ValueKey('leaveUnreviewedContinue')));
      await settle(tester);
      expect(find.byType(ScanScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('leaveUnreviewedStop')));
      await settle(tester);
      expect(find.byType(ScanScreen), findsNothing);
      expect(await tester.runAsync(library.drawings), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'back while the next photo is read goes to the previous photo; '
        'leaving from photo 1 with a drawing saved asks and names the '
        'unsaved photos (U20, $label)', (tester) async {
      final photos = [
        _FakePhoto(_jpeg),
        _FakePhoto(_jpeg, slow: true),
        _FakePhoto(_jpeg),
      ];
      await pump(tester, const ScanScreen(),
          size: size, photos: photos, locale: const Locale('de'));
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      expect(saying('Bild 1 von 3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      // Photo 2 is being read: back twice, quickly.
      final finding = find.textContaining('Suche das Papier');
      await pumpUntilRealIo(tester, () => finding.evaluate().isNotEmpty,
          what: 'photo 2 being read', frame: Duration.zero);
      expect(finding, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(ScanScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      await settle(tester);
      expect(saying('Bild 1 von 3'), findsOneWidget);
      expect(find.byType(ScanScreen), findsOneWidget);
      expect([for (final p in photos) p.discarded], [0, 0, 0]);

      // Photo 1 with its drawing saved: back asks; "Aufhören" drops the photos not saved.
      await tester.tap(backMark());
      await settle(tester);
      expect(find.bySemanticsLabel('Hier aufhören?'), findsWidgets);
      expect(
          find.textContaining(
              'Die 2 noch nicht gespeicherten Fotos werden verworfen.'),
          findsOneWidget);
      expect(find.bySemanticsLabel('Weitermachen'), findsOneWidget);
      await tester.tap(actionSaying('Aufhören'));
      await settle(tester);
      expect(find.byType(ScanScreen), findsNothing);
      expect(await tester.runAsync(library.drawings), hasLength(1));
      expect([for (final p in photos) p.discarded], [1, 1, 1]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('back while the first photo is read waits for its crop step',
      (tester) async {
    final photos = [_FakePhoto(_jpeg, slow: true), _FakePhoto(_jpeg)];
    await pump(tester, const ScanScreen(),
        size: _sizes.first.$1, photos: photos);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(ScanScreen), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await settle(tester);
    expect(saying('Picture 1 of 2'), findsOneWidget);
    // Nothing saved: back from the first photo leaves at once.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(ScanScreen), findsNothing);
  });

  testWidgets('back on the first photo leaves the screen', (tester) async {
    final photos = [_FakePhoto(_jpeg), _FakePhoto(_jpeg)];
    await pump(tester, const ScanScreen(),
        size: _sizes.first.$1, photos: photos);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    expect(saying('Picture 1 of 2'), findsOneWidget);
    await tester.tap(backMark());
    await settle(tester);
    expect(find.byType(ScanScreen), findsNothing);
    expect(await tester.runAsync(library.drawings), isEmpty);
    expect([for (final p in photos) p.discarded], [1, 1]);
  });

  testWidgets(
      'a photo scanned after the AI ran is offered to the AI too (with the one '
      'that failed)', (tester) async {
    DrawingAnalysis owl() => DrawingAnalysis(
            formatVersion: 2,
            model: 'test/model',
            language: 'en',
            drawing: DrawingFindings(),
            figures: [
              FigureFinding(box: NormRect(0.1, 0.1, 0.5, 0.9), name: 'Owl'),
            ]);
    final analyzer = FakeAnalyzer([const AnalysisOffline(), owl(), owl()]);
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844),
        photos: [_FakePhoto(_jpeg)],
        analyzer: analyzer,
        connected: true);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    final find0 = find.byKey(const ValueKey('scanReviewFigures'));
    await tester.ensureVisible(find0);
    await tester.pumpAndSettle();
    await tester.tap(find0);
    await settle(tester);
    expect(analyzer.sent, hasLength(1));
    expect(find.text('No internet connection.'), findsOneWidget);
    expect(find.byKey(const ValueKey('scanAnalyzeNotice')), findsNothing);

    // More photos: the new one hasn't been sent, so the AI is offered again.
    await tester.ensureVisible(find.byKey(const ValueKey('scanMore')));
    await tester.tap(find.byKey(const ValueKey('scanMore')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    expect(find.byKey(const ValueKey('findFiguresWithAi')), findsOneWidget);
    expect(find.byKey(const ValueKey('scanAnalyzeNotice')), findsOneWidget);
    expect(find.textContaining('2 pictures and a little text'), findsOneWidget);
    await tester.ensureVisible(find0);
    await tester.pumpAndSettle();
    await tester.tap(find0);
    await settle(tester);
    expect(analyzer.sent, hasLength(3));
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the AI step in German; "Stop" ends after the running picture',
      (tester) async {
    final analyzer = FakeAnalyzer([
      DrawingAnalysis(
          formatVersion: 2,
          model: 'test/model',
          language: 'de',
          drawing: DrawingFindings(),
          figures: const []),
    ])
      ..gate = Completer<void>();
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844),
        photos: [_FakePhoto(_jpeg), _FakePhoto(_jpeg)],
        analyzer: analyzer,
        connected: true,
        locale: const Locale('de'));
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
    }
    expect(find.text('Mit der KI'), findsOneWidget);
    expect(actionSaying('Figuren finden'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('scanReviewFigures')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
    final looking = find.text('Die KI schaut es sich an …');
    await pumpUntilRealIo(tester, () => looking.evaluate().isNotEmpty,
        what: 'the AI step to start', frame: Duration.zero);
    expect(looking, findsOneWidget);
    expect(find.byKey(const ValueKey('scanReviewFigures')), findsNothing,
        reason: 'the answers aren\'t there yet: "Stop" instead');
    expect(actionEnabled(tester, 'scanMore'), isFalse);
    await tester.ensureVisible(find.byKey(const ValueKey('scanAnalyzeStop')));
    await tester.tap(find.byKey(const ValueKey('scanAnalyzeStop')));
    analyzer.gate!.complete();
    await settle(tester);
    expect(analyzer.sent, hasLength(1));
    expect(find.text('Angehalten'), findsOneWidget);
    expect(find.text('Keine Figuren gefunden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in _sizes) {
    testWidgets(
        'with the AI switched off, "Find figures" opens the review at once; '
        'the choice is remembered ($label)', (tester) async {
      final analyzer = FakeAnalyzer(const []);
      await pump(tester, const ScanScreen(),
          size: size,
          photos: [_FakePhoto(_jpeg)],
          analyzer: analyzer,
          connected: true);
      await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('scanSave')));
      await settle(tester);
      final toggle = find.byKey(const ValueKey('findFiguresWithAi'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await settle(tester);
      expect(find.byKey(const ValueKey('scanAnalyzeNotice')), findsNothing);
      final prefs = await tester.runAsync(SharedPreferences.getInstance);
      expect(prefs!.getBool('drawings.findFigures.withAi'), isFalse);
      await tester
          .ensureVisible(find.byKey(const ValueKey('scanReviewFigures')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
      await settleRealIo(tester);
      expect(analyzer.sent, isEmpty);
      expect(find.byType(FigureReviewScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'Kritzel AI not set up yet: the switch starts off, "Find figures" sends '
      'nothing, the family can turn it on', (tester) async {
    final analyzer = FakeAnalyzer(const []);
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844),
        photos: [_FakePhoto(_jpeg)],
        analyzer: analyzer,
        connected: true,
        needsSetUp: true);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    final toggle = find.byKey(const ValueKey('findFiguresWithAi'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(find.byKey(const ValueKey('scanAnalyzeNotice')), findsNothing);
    await tester.tap(toggle);
    await settle(tester);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(toggle);
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('scanReviewFigures')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
    await settleRealIo(tester);
    expect(analyzer.sent, isEmpty);
    expect(find.byType(FigureReviewScreen), findsOneWidget);
  });

  testWidgets('the switch starts as last chosen; no account: no switch',
      (tester) async {
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844),
        photos: [_FakePhoto(_jpeg)],
        connected: true,
        prefs: {'drawings.findFigures.withAi': false},
        locale: const Locale('de'));
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    expect(
        tester
            .widget<SwitchListTile>(
                find.byKey(const ValueKey('findFiguresWithAi')))
            .value,
        isFalse);
  });

  testWidgets('the camera path saves one drawing', (tester) async {
    final photo = _FakePhoto(_jpeg);
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844), photos: [photo]);
    await tester.tap(find.byKey(const ValueKey('scanTakePhoto')));
    await settle(tester);
    // One photo: the step's own title, never the fallback "Scan picture" (usability U7).
    expect(saying('Mark the paper'), findsOneWidget);
    expect(saying('Scan a picture'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    expect(find.text('1 picture saved'), findsOneWidget);
    expect(photo.discarded, 1);

    // The session goes on into the figure review of the saved drawing.
    await tester.tap(find.byKey(const ValueKey('scanReviewFigures')));
    // The route transition needs time to pass, the review's loading real I/O.
    await settleRealIo(tester);
    expect(find.byType(ScanScreen), findsNothing);
    expect(find.byType(FigureReviewScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('reviewHint')), findsOneWidget);
  });

  testWidgets('dragging a corner moves it; a non-convex quad is refused',
      (tester) async {
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844), photos: [_FakePhoto(_jpeg)]);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);

    final corner = find.byKey(const ValueKey('scanCorner0'));
    final start = tester.getCenter(corner);
    await tester.drag(corner, const Offset(20, 15));
    await tester.pumpAndSettle();
    final moved = tester.getCenter(corner);
    expect(moved.dx, greaterThan(start.dx + 10));
    expect(moved.dy, greaterThan(start.dy + 5));

    // Past the opposite corner: the quad would fold over, so the corner stays.
    final opposite =
        tester.getCenter(find.byKey(const ValueKey('scanCorner2')));
    final gesture = await tester.startGesture(moved);
    await gesture.moveBy(opposite - moved + const Offset(30, 30));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(corner), moved);

    // Reset puts it back where the corners were found.
    await tester.tap(find.byKey(const ValueKey('scanReset')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(corner), start);
  });

  testWidgets('turning hands the turned corners to straightening',
      (tester) async {
    await pump(tester, const ScanScreen(),
        size: const Size(1366, 1024), photos: [_FakePhoto(_jpeg)]);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('scanRotate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scanSave')));
    await settle(tester);
    expect(scanner.straightened.single,
        PaperCorners.inset(400, 300, inset: 0.1).rotatedCounterClockwise());
  });

  testWidgets('an unreadable photo is skipped with a note', (tester) async {
    final unreadable = _FakePhoto(Uint8List(0));
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844), photos: [unreadable]);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    expect(find.text('No picture saved'), findsOneWidget);
    expect(find.textContaining("can't be read"), findsOneWidget);
    expect(unreadable.discarded, 1);
  });

  testWidgets('a photo that fails is skipped and the next crop step says so',
      (tester) async {
    final broken = _FakePhoto(Uint8List(1)), good = _FakePhoto(_jpeg);
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844), photos: [broken, good]);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await settle(tester);
    expect(saying('Picture 2 of 2'), findsOneWidget);
    expect(find.textContaining("can't be read"), findsOneWidget);
    expect(broken.discarded, 1);
  });

  testWidgets('a double tap on skip skips one photo only', (tester) async {
    final photos = [for (var i = 0; i < 3; i++) _FakePhoto(_jpeg, slow: true)];
    await pump(tester, const ScanScreen(),
        size: const Size(390, 844), photos: photos);
    await tester.tap(find.byKey(const ValueKey('scanPickPhotos')));
    await tester.pump(const Duration(milliseconds: 200));
    await settle(tester);
    final skip = find.byKey(const ValueKey('scanSkip'));
    await tester.tap(skip);
    await tester.tap(skip, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
    await settle(tester);
    expect(saying('Picture 2 of 3'), findsOneWidget);
    expect([for (final p in photos) p.discarded], [0, 0, 0]);
  });

  for (final (size, label) in _sizes) {
    testWidgets('the Images tab shows the saved drawings ($label)',
        (tester) async {
      await tester.runAsync(() async {
        await library.addDrawing(_jpeg);
        await library.addDrawing(_jpeg);
      });
      await pump(tester, const Scaffold(body: ImagesTab()), size: size);
      expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);
      expect(
          find.byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('drawing-')),
          findsNWidgets(2));
    });
  }

  // Usability U7, on a phone held upright, in German and at both text sizes: the instruction
  // is a note under the heading; the corner handles keep their whole hit area inside the
  // picture's mat and never lie under the note; the up mark is whole, also after "Turn".
  for (final scale in [1.0, 2.0]) {
    testWidgets(
        'the paper step: the note under the heading, the handles\' hit areas and '
        'the up mark after "Turn" (phone portrait, German, text scale $scale)',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, const ScanScreen(),
          size: const Size(390, 844),
          photos: [_FakePhoto(_jpeg)],
          locale: const Locale('de'));
      await tester.tap(find.byKey(const ValueKey('scanTakePhoto')));
      await settle(tester);
      expect(saying('Papier markieren'), findsOneWidget);
      expect(saying('Bild scannen'), findsNothing);
      final note = find.byKey(const ValueKey('screenNote'));
      expect(
          find.descendant(
              of: note,
              matching: find.textContaining('Zieh die Punkte auf die Ecken')),
          findsOneWidget);
      final noteRect = tester.getRect(note);
      final photo = tester.getRect(find.byKey(const ValueKey('scanPhoto')));
      final editor = tester.getRect(find.byType(CornerEditor));
      const screen = Rect.fromLTWH(0, 0, 390, 844);

      void check(String when) {
        for (var i = 0; i < 4; i++) {
          final handle = tester.getRect(find.byKey(ValueKey('scanCorner$i')));
          expect(handle.width >= 48 && handle.height >= 48, isTrue,
              reason: '$when: handle $i is $handle');
          expect(
              editor.contains(handle.topLeft) &&
                  editor.contains(handle.bottomRight - const Offset(.01, .01)),
              isTrue,
              reason: '$when: handle $i at $handle, the mat $editor');
          expect(handle.overlaps(noteRect), isFalse,
              reason: '$when: handle $i under the note');
          // It takes the touch at its own middle.
          expect(find.byKey(ValueKey('scanCorner$i')).hitTestable(),
              findsOneWidget);
        }
        final mark = tester.getRect(find.byKey(const ValueKey('scanTopMark')));
        expect(mark.isEmpty, isFalse);
        expect(
            photo.contains(mark.topLeft) &&
                photo.contains(mark.bottomRight - const Offset(.01, .01)),
            isTrue,
            reason: '$when: the up mark $mark, the picture $photo');
        expect(mark.overlaps(noteRect), isFalse, reason: when);
        expect(screen.contains(mark.topLeft), isTrue);
        expect(find.bySemanticsLabel('Oben'), findsOneWidget);
      }

      expect(noteRect.bottom <= editor.top + .01, isTrue,
          reason: 'the note $noteRect lies over the picture\'s mat $editor');
      check('at first');
      for (var turn = 1; turn <= 4; turn++) {
        await tester.ensureVisible(find.byKey(const ValueKey('scanRotate')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('scanRotate')));
        await tester.pumpAndSettle();
        check('after $turn × "Drehen"');
      }
      // A corner dragged into the paper's far corner: still whole.
      await tester.drag(
          find.byKey(const ValueKey('scanCorner0')), const Offset(-200, -300));
      await tester.pumpAndSettle();
      check('after a drag to the edge');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the Images tab without drawings invites a scan (German)',
      (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('de')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pump(tester, const Scaffold(body: ImagesTab()),
        size: const Size(390, 844));
    expect(find.text('Noch keine Bilder. Scanne eins!'), findsOneWidget);
  });
}
