// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  for (final (size, label) in librarySizes) {
    testWidgets(
        'the tab starts with a big scan tile, then the drawings ($label)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const ImagesTab());
      final scan = find.byKey(const ValueKey('imagesScan'));
      expect(scan, findsOneWidget);
      expect(tester.getSize(scan).shortestSide, greaterThanOrEqualTo(96));
      expect(find.text('Scan a drawing'), findsOneWidget);
      for (final drawing in [h.room, h.sheet]) {
        expect(find.byKey(ValueKey('openDrawing-${drawing.id.value}')),
            findsOneWidget);
      }
      // The scan tile comes first, then the newest drawing.
      final scanAt = tester.getTopLeft(scan);
      final newest = tester
          .getTopLeft(find.byKey(ValueKey('openDrawing-${h.sheet.id.value}')));
      expect(scanAt.dy <= newest.dy && scanAt.dx < newest.dx, isTrue);
      expect(find.byKey(const ValueKey('libraryNoImages')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the drawing sheet offers the drawing actions ($label)',
        (tester) async {
      StageBackdrop? tried;
      await h.fill(tester);
      await h.pump(tester, size,
          ImagesTab(onTryOnStage: (_, backdrop) => tried = backdrop));
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      for (final key in [
        'drawingCutMore',
        'drawingReview',
        'drawingRemoveActors',
        'drawingTryOnStage',
        'drawingOpenAsScene',
        'drawingDelete',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      await h.tapKey(tester, 'drawingTryOnStage');
      expect(tried, DrawingStageBackdrop(h.room.id));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a drawing with only background elements has no scene actions',
      (tester) async {
    await h.fill(tester);
    final only = (await tester.runAsync(() async {
      final drawing = await h.library.addDrawing(libraryTestJpeg);
      await h.library
          .saveFigures(drawing.id, [h.draft(SuggestedRole.scenery, 'Hill')]);
      return drawing;
    }))!;
    await h.pump(
        tester, const Size(390, 844), ImagesTab(onTryOnStage: (_, __) {}));
    await h.tapKey(tester, 'openDrawing-${only.id.value}');
    expect(find.byKey(const ValueKey('drawingTryOnStage')), findsOneWidget);
    expect(find.byKey(const ValueKey('drawingOpenAsScene')), findsNothing);
    expect(find.byKey(const ValueKey('drawingRemoveActors')), findsNothing);
  });

  testWidgets('the scan tile opens the scan flow', (tester) async {
    await h.pump(tester, const Size(390, 844), const ImagesTab());
    await h.tapKey(tester, 'imagesScan');
    expect(find.byType(ScanScreen), findsOneWidget);
  });

  testWidgets('without drawings the tab invites a scan (German)',
      (tester) async {
    await h.pump(tester, const Size(390, 844), const ImagesTab(), locale: 'de');
    expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);
    expect(find.text('Bild scannen'), findsOneWidget);
    expect(find.text('Noch keine Bilder. Scanne eins!'), findsOneWidget);
  });

  testWidgets('"Backdrop without actors" opens the editor on the drawing',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(390, 844), const ImagesTab());
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingRemoveActors');
    expect(find.byKey(const ValueKey('composerBaseHint')), findsOneWidget);
    expect(find.byKey(ValueKey('baseFigure-${h.figures['Mia']!.id.value}')),
        findsOneWidget);
    expect(h.remover.last.map((c) => c.box), [h.figures['Mia']!.box]);
  });

  testWidgets('deleting a drawing is behind the parent gate (German)',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(1366, 1024), const ImagesTab(),
        locale: 'de');
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingDelete');
    expect(find.text('Für Erwachsene'), findsOneWidget);
    await h.holdGate(tester, const Duration(milliseconds: 2200));
    expect(await tester.runAsync(() => h.library.drawing(h.room.id)), isNull);
    // The tab lists again once the drawing's files are gone (waited for up to 10 s of real
    // time; the deletion runs in the test's zone, so pumping lets it go on).
    final tile = find.byKey(ValueKey('openDrawing-${h.room.id.value}'));
    final watch = Stopwatch()..start();
    while (tile.evaluate().isNotEmpty &&
        watch.elapsed < const Duration(seconds: 10)) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(tile, findsNothing);
  });
}
