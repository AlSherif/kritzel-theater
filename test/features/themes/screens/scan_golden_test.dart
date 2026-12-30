// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart'
    show aiAccountConnectedProvider, aiNeedsSetUpProvider;
import 'package:kritzel_theater/features/ai_access/gateway/presentation/consent_dialog.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_results_pager.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/ai_scan_providers.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/description_vocabulary.dart';
import 'package:kritzel_theater/features/drawings/library/domain/drawing_analysis.dart';
import 'package:kritzel_theater/features/drawings/review/presentation/review_screen.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/what_next_screen.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;
import 'package:kritzel_theater/features/themes/themes.dart'
    show KritzelButton, showPaperDialog;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../drawings/ai_scan/fake_analyzer.dart';
import '../../drawings/library_tabs/library_tab_harness.dart';
import 'screen_golden.dart';

/// The goldens of scanning and the review (plan design-scan, plan 10's "Checks for a converted
/// screen"): the scan's steps, the paper step, "What next", the review, the AI's results and
/// the consent in the kids' preset at a phone's and a tablet's size, and the review (the
/// group's main screen) in every other preset.
///
/// Everything shown is made up: the picture is one of the made-up drawings in
/// `test/fixtures/drawings/photos/`, the figures the painted animal of
/// `tool/themes_gallery/made_up.dart`, the outlines plain ovals.
void main() {
  final h = LibraryTabHarness.install();
  final beach =
      File('test/fixtures/drawings/photos/beach-day.jpg').readAsBytesSync();

  const photoW = 1250, photoH = 930, workW = 500, workH = 372;

  /// The made-up picture in the library, with three made-up figures.
  Future<void> fill(WidgetTester tester) async {
    h.cutter.workSize = (width: workW, height: workH);
    final sprite = await madeUpSprite(tester);
    h.inspect =
        (jpeg) async => (width: photoW, height: photoH, thumbnail: jpeg);
    FigureDraft draft(DefaultRole role, String name, int x) => FigureDraft(
          spritePng: sprite,
          maskPng: libraryTestPng,
          box: PixelBox(x: x, y: 380, width: 240, height: 320),
          defaultRole: role,
          name: name,
        );
    await tester.runAsync(() async {
      h.room = await h.library.addDrawing(beach);
      final saved = await h.library.saveFigures(h.room.id, [
        draft(DefaultRole.actor, 'Mia', 140),
        draft(DefaultRole.fixed, 'Tree', 520),
        draft(DefaultRole.movable, 'Ball', 900),
      ]);
      h.figures = {for (final f in saved) f.name!: f};
    });
  }

  List<Override> overrides(
          {List<PickedPhoto> photos = const [], bool connected = false}) =>
      [
        ...h.plainOverrides,
        paperScannerProvider.overrideWithValue(_Scanner(beach)),
        photoSourceProvider.overrideWithValue(_Source(photos)),
        segmenterProvider.overrideWithValue(_Ovals()),
        drawingAnalyzerProvider.overrideWithValue(FakeAnalyzer(const [])),
        aiAccountConnectedProvider.overrideWith((ref) async => connected),
        aiNeedsSetUpProvider.overrideWith((ref) async => false),
      ];

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await _settle(tester, h);
  }

  const sizes = [('phone', screenPhone), ('tablet', screenTablet)];

  for (final (name, size) in sizes) {
    testWidgets('the scan, its first step, kids, $name', (tester) async {
      SharedPreferences.setMockInitialValues(const {});
      await pumpScreen(tester,
          size: size, home: const ScanScreen(), overrides: overrides());
      await _settle(tester, h);
      await expectScreenGolden(tester, 'screen_scan_pick_kids_$name');
    });

    testWidgets('the scan, the paper step and its end, kids, $name',
        (tester) async {
      SharedPreferences.setMockInitialValues(const {});
      // A saved picture's small picture is the picture itself: no decoder runs here.
      h.inspect =
          (jpeg) async => (width: photoW, height: photoH, thumbnail: jpeg);
      await pumpScreen(tester,
          size: size,
          home: const ScanScreen(),
          overrides: overrides(photos: [_Photo(beach), _Photo(beach)]));
      await _settle(tester, h);
      await tap(tester, 'scanPickPhotos');
      expect(find.byKey(const ValueKey('scanTopMark')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_scan_paper_kids_$name');
      // Turned once: the up mark at the paper's new top, whole.
      await tap(tester, 'scanRotate');
      await expectScreenGolden(tester, 'screen_scan_paper_turned_kids_$name');
      await tap(tester, 'scanSave');
      await tap(tester, 'scanSave');
      expect(find.byKey(const ValueKey('scanReviewFigures')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_scan_done_kids_$name');
    });

    testWidgets('"What next", kids, $name', (tester) async {
      await fill(tester);
      await pumpScreen(tester,
          size: size,
          home: ScanWhatNextScreen(
              drawings: [h.room.id],
              onMakeStageSet: (context, drawings, {required onePerPhoto}) {}),
          overrides: overrides());
      await _settle(tester, h);
      expect(find.byKey(const ValueKey('whatNextActions')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_scan_what_next_kids_$name');
    });

    testWidgets('the AI\'s results, kids, $name', (tester) async {
      await fill(tester);
      await tester.runAsync(() => h.library.applyAnalysis(
          h.room.id,
          analysis([
            FigureFinding(
              box: NormRect(
                  140 / photoW, 380 / photoH, 380 / photoW, 700 / photoH),
              name: 'Mira',
              role: DefaultRole.actor,
              makesSounds: true,
              orientation: FigureOrientation.front,
              sizeClass: SizeClass.medium,
              what: 'animal',
              summary: 'A round orange animal with ears.',
              tags: TagSet({
                TagCategory.kind: ['animal'],
                TagCategory.mood: ['cheerful'],
              }),
            ),
          ], title: 'A day at the beach')));
      await pumpScreen(tester,
          size: size,
          home: AiResultsPager(drawings: [h.room]),
          overrides: overrides());
      await _settle(tester, h);
      expect(find.byKey(const ValueKey('aiResultsBar')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_ai_results_picture_kids_$name');
      await tap(tester, 'aiResultsNext');
      expect(
          find.byKey(const ValueKey('aiResultsToBackground')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_ai_results_figure_kids_$name');
    });

    testWidgets('the consent, kids, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          home: Scaffold(
            body: Builder(
                builder: (context) => Center(
                      child: KritzelButton(
                          key: const ValueKey('ask'),
                          label: 'Ask',
                          onPressed: () => showPaperDialog<bool>(context,
                              builder: (_) =>
                                  const AiConsentDialog(managed: false))),
                    )),
          ),
          overrides: overrides());
      await _settle(tester, h);
      await tester.tap(find.byKey(const ValueKey('ask')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('aiConsentAgree')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_ai_consent_kids_$name');
    });
  }

  /// The review of the made-up picture at [size] in [preset], its second figure chosen.
  Future<void> review(WidgetTester tester, Size size, String preset) async {
    await fill(tester);
    // "Cut more" would show the saved figures as references: a fresh picture instead.
    late Drawing fresh;
    await tester.runAsync(() async {
      fresh = await h.library.addDrawing(beach);
    });
    await pumpScreen(tester,
        size: size,
        preset: preset,
        home: FigureReviewScreen(drawings: [fresh]),
        overrides: overrides());
    await _settle(tester, h);
    final canvas = tester.getRect(find.byKey(const ValueKey('reviewCanvas')));
    await tester.tapAt(canvas.topLeft +
        Offset(canvas.width * 252 / workW, canvas.height * 228 / workH));
    await _settle(tester, h);
  }

  for (final (name, size) in [
    ...sizes,
    ('phone_landscape', screenPhoneLandscape),
  ]) {
    testWidgets('the review, kids, $name', (tester) async {
      await review(tester, size, 'kids');
      expect(find.byKey(const ValueKey('reviewTools')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_review_kids_$name');
    });
  }

  testWidgets('the review, a brush chosen, kids, phone', (tester) async {
    await review(tester, screenPhone, 'kids');
    await tap(tester, 'tool-brushAdd');
    expect(find.byKey(const ValueKey('brush-large')), findsOneWidget);
    await expectScreenGolden(tester, 'screen_review_brush_kids_phone');
  });

  // Plan 10's "Checks for a converted screen", with the looks' real fonts: a phone and a
  // tablet, both ways round, English at text scale 1.0 and German at 2.0; nothing overflows
  // and what can be tapped is at least 48 points.
  void expectTargets(WidgetTester tester, List<String> keys) {
    for (final key in keys) {
      final finder = find.byKey(ValueKey(key));
      expect(finder, findsOneWidget, reason: key);
      final size = tester.getSize(finder);
      expect(size.width >= 48 && size.height >= 48, isTrue,
          reason: '$key is $size');
    }
  }

  for (final (label, size) in const [
    ('phone portrait', Size(390, 844)),
    ('phone landscape', Size(844, 390)),
    ('tablet portrait', Size(1024, 1366)),
    ('tablet landscape', Size(1366, 1024)),
  ]) {
    for (final (locale, scale) in const [('en', 1.0), ('de', 2.0)]) {
      final name = '$label, $locale, text scale $scale';

      testWidgets('the scan fits ($name)', (tester) async {
        SharedPreferences.setMockInitialValues(const {});
        await pumpScreen(tester,
            size: size,
            locale: Locale(locale),
            textScale: scale,
            home: const ScanScreen(),
            overrides: overrides(photos: [_Photo(beach)]));
        await _settle(tester, h);
        expectTargets(tester, ['scanTakePhoto', 'scanPickPhotos']);
        expect(tester.takeException(), isNull, reason: 'the first step');
        await tap(tester, 'scanPickPhotos');
        expectTargets(tester, [
          'scanReset',
          'scanRotate',
          'scanSkip',
          'scanSave',
          for (var i = 0; i < 4; i++) 'scanCorner$i',
        ]);
        expect(find.byKey(const ValueKey('screenNote')), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'the paper step');
        await tap(tester, 'scanSave');
        expectTargets(tester, ['scanMore', 'scanDone', 'scanReviewFigures']);
        expect(tester.takeException(), isNull, reason: 'the end');
      });

      testWidgets('"What next" fits ($name)', (tester) async {
        await fill(tester);
        await pumpScreen(tester,
            size: size,
            locale: Locale(locale),
            textScale: scale,
            home: ScanWhatNextScreen(
                drawings: [h.room.id],
                onMakeStageSet: (context, drawings, {required onePerPhoto}) {}),
            overrides: overrides());
        await _settle(tester, h);
        // The page is a list: what is far below is built once it is scrolled to.
        final list = find
            .descendant(
                of: find.byType(ScanWhatNextScreen),
                matching: find.byType(Scrollable))
            .first;
        for (final key in [
          'whatNextMakeStageSet',
          'whatNextScanMore',
          'whatNextDone'
        ]) {
          await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 80,
              scrollable: list);
          await tester.pump();
          expectTargets(tester, [key]);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('the review fits ($name)', (tester) async {
        await fill(tester);
        late Drawing fresh;
        await tester.runAsync(() async {
          fresh = await h.library.addDrawing(beach);
        });
        await pumpScreen(tester,
            size: size,
            locale: Locale(locale),
            textScale: scale,
            home: FigureReviewScreen(drawings: [fresh]),
            overrides: overrides());
        await _settle(tester, h);
        expectTargets(tester, [
          'reviewUndo',
          'reviewRedo',
          'reviewSave',
          'reviewMenu',
          'tool-select',
        ]);
        // The canvas keeps room for the picture.
        final canvas =
            tester.getSize(find.byKey(const ValueKey('reviewCanvas')));
        expect(canvas.shortestSide, greaterThan(120), reason: '$canvas');
        expect(tester.takeException(), isNull);
        await tap(tester, 'tool-brushAdd');
        expect(tester.takeException(), isNull, reason: 'a brush chosen');
        // A figure chosen: its row (a phone held upright) or its panel has room too.
        await tap(tester, 'tool-select');
        final box = tester.getRect(find.byKey(const ValueKey('reviewCanvas')));
        await tester.tapAt(box.center);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'a figure chosen');
        final open = find.byKey(const ValueKey('figureRowOpen'));
        if (open.evaluate().isNotEmpty) {
          final row = tester.getRect(find.byKey(const ValueKey('figureRow')));
          final button = tester.getRect(open);
          expect(button.height, greaterThanOrEqualTo(48));
          expect(button.top, greaterThanOrEqualTo(row.top));
          expect(button.bottom, lessThanOrEqualTo(row.bottom));
          expect(button.right, lessThanOrEqualTo(size.width));
          // Its sheet stands above the keyboard, the name field in view.
          await tester.tap(open);
          await tester.pumpAndSettle();
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(const ValueKey('figureName')));
          await tester.pumpAndSettle();
          final field =
              tester.getRect(find.byKey(const ValueKey('figureName')));
          expect(field.bottom, lessThanOrEqualTo(size.height - 300));
          expect(field.top, greaterThanOrEqualTo(0));
          expect(tester.takeException(), isNull, reason: 'the keyboard up');
        }
      });

      testWidgets('the AI\'s results fit ($name)', (tester) async {
        await fill(tester);
        await tester.runAsync(() => h.library.applyAnalysis(
            h.room.id,
            analysis([
              FigureFinding(
                  box: NormRect(
                      140 / photoW, 380 / photoH, 380 / photoW, 700 / photoH),
                  name: 'Mira',
                  what: 'animal',
                  summary: 'A round orange animal with ears.'),
            ], title: 'A day at the beach')));
        await pumpScreen(tester,
            size: size,
            locale: Locale(locale),
            textScale: scale,
            home: AiResultsPager(drawings: [h.room]),
            overrides: overrides());
        await _settle(tester, h);
        expectTargets(
            tester, ['aiResultsDone', 'aiResultsPrevious', 'aiResultsNext']);
        expect(tester.takeException(), isNull, reason: 'the picture');
        await tap(tester, 'aiResultsNext');
        // (The pager keeps the neighbouring page built: the one in view is meant.)
        final notAFigure =
            find.byKey(const ValueKey('aiResultsToBackground')).hitTestable();
        if (notAFigure.evaluate().isEmpty) {
          await tester.ensureVisible(
              find.byKey(const ValueKey('aiResultsToBackground')).first);
          await tester.pump();
        }
        final target = tester.getSize(notAFigure.first);
        expect(target.width >= 48 && target.height >= 48, isTrue,
            reason: '"Not a figure" is $target');
        expect(tester.takeException(), isNull, reason: 'a figure');
        // The keyboard up: the bar makes room, and the page keeps its layout.
        // (At text scale 2.0 a phone held sideways has no room left under its heading.)
        if (scale > 1 && size.height < 400) return;
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('aiResultsBar')), findsNothing);
        expect(tester.takeException(), isNull, reason: 'the keyboard up');
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('aiResultsBar')), findsOneWidget);
      });

      testWidgets('the consent fits ($name)', (tester) async {
        await pumpScreen(tester,
            size: size,
            locale: Locale(locale),
            textScale: scale,
            home: Scaffold(
              body: Builder(
                  builder: (context) => Center(
                        child: KritzelButton(
                            key: const ValueKey('ask'),
                            label: 'Ask',
                            onPressed: () => showPaperDialog<bool>(context,
                                builder: (_) =>
                                    const AiConsentDialog(managed: false))),
                      )),
            ),
            overrides: overrides());
        await _settle(tester, h);
        await tester.tap(find.byKey(const ValueKey('ask')));
        await tester.pumpAndSettle();
        for (final key in ['aiConsentNotNow', 'aiConsentAgree']) {
          await tester.ensureVisible(find.byKey(ValueKey(key)));
          await tester.pump();
        }
        expectTargets(tester, ['aiConsentNotNow', 'aiConsentAgree']);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final preset in const ['little', 'teens', 'grown']) {
    testWidgets('the review, $preset, phone', (tester) async {
      await review(tester, screenPhone, preset);
      await expectScreenGolden(tester, 'screen_review_${preset}_phone');
    });

    testWidgets('the paper step, $preset, phone', (tester) async {
      SharedPreferences.setMockInitialValues(const {});
      await pumpScreen(tester,
          size: screenPhone,
          preset: preset,
          home: const ScanScreen(),
          overrides: overrides(photos: [_Photo(beach)]));
      await _settle(tester, h);
      await tap(tester, 'scanPickPhotos');
      await expectScreenGolden(tester, 'screen_scan_paper_${preset}_phone');
    });
  }
}

/// Lets the real reads finish and the pictures decode (both real work, outside the fake
/// clock), then the screen come to rest.
Future<void> _settle(WidgetTester tester, LibraryTabHarness h) async {
  await h.settle(tester);
  for (var i = 0; i < 12; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await h.settle(tester);
}

class _Photo implements PickedPhoto {
  _Photo(this.bytes);

  final Uint8List bytes;

  @override
  Future<Uint8List> readBytes() async => bytes;

  @override
  Future<void> discard() async {}
}

class _Source implements PhotoSource {
  _Source(this.photos);

  final List<PickedPhoto> photos;

  @override
  Future<PickedPhoto?> takePhoto() async => photos.firstOrNull;

  @override
  Future<List<PickedPhoto>> pickPhotos(
          {int limit = maxPhotosPerSession}) async =>
      photos;
}

/// Finds "the paper" a little inside the made-up picture and gives the picture back as its
/// preview and as the straightened drawing.
class _Scanner implements PaperScanner {
  _Scanner(this.picture);

  final Uint8List picture;

  @override
  Future<PaperDetection> findPaper(Uint8List photo) async => PaperDetection(
        width: 1250,
        height: 930,
        corners: PaperCorners.inset(1250, 930, inset: 0.08),
        found: true,
        preview: picture,
      );

  @override
  Future<Uint8List> straighten(Uint8List photo, PaperCorners corners,
          {int maxLongSide = 2048}) async =>
      picture;
}

/// Three ovals where the made-up picture's three things are, the middle one "split by the app".
class _Ovals implements Segmenter {
  static Candidate _oval(int x, int y, int w, int h, {bool split = false}) {
    final pixels = Uint8List(w * h);
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        final dx = (i - w / 2) / (w / 2), dy = (j - h / 2) / (h / 2);
        if (dx * dx + dy * dy <= 1) pixels[j * w + i] = 255;
      }
    }
    return Candidate(
        box: PixelBox(x: x, y: y, width: w, height: h),
        mask: Mask(w, h, pixels),
        fromSplit: split);
  }

  @override
  Future<List<Candidate>> segment(Uint8List drawingJpeg) async => [
        // in the picture's own pixels (1250 × 930)
        _oval(100, 380, 280, 380),
        _oval(480, 370, 300, 400, split: true),
        _oval(880, 140, 230, 200),
      ];
}
