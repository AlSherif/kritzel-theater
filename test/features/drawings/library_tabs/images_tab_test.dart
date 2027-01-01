// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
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
      expect(find.descendant(of: scan, matching: find.text('Scan a picture')),
          findsOneWidget);
      // The bar's door scans too.
      expect(actionLabel(tester, 'imagesScanDoor'), 'Scan a picture');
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

    testWidgets('a tap opens the picture\'s page with its actions ($label)',
        (tester) async {
      DrawingId? tried;
      await h.fill(tester);
      await h.pump(tester, size,
          ImagesTab(onTryOnStage: (_, drawing) => tried = drawing));
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
      // Without its door there is no "Make a stage set": "Cut more" comes first.
      expect(find.byKey(const ValueKey('drawingMakeStageSet')), findsNothing);
      expect(find.byKey(const ValueKey('drawingCutMore')), findsOneWidget);
      // The 11-action sheet is gone (exploration U24): the rest sits under "more".
      expect(find.byType(BottomSheet), findsNothing);
      await h.openMore(tester);
      for (final key in [
        'drawingReview',
        'drawingTryOnStage',
        'drawingDelete',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      // "Open as scene" (the role-based original setup) is gone (plan default-roles).
      expect(find.byKey(const ValueKey('drawingOpenAsScene')), findsNothing);
      await h.tapKey(tester, 'drawingTryOnStage');
      expect(tried, h.room.id);
      expect(tester.takeException(), isNull);
    });

    testWidgets('"Make a stage set" shows with its callback ($label)',
        (tester) async {
      List<DrawingId>? made;
      await h.fill(tester);
      await h.pump(tester, size,
          ImagesTab(onMakeStageSet: (_, drawings) => made = drawings));
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      expect(actionLabel(tester, 'drawingMakeStageSet'), 'Make a stage set');
      await h.openMore(tester);
      expect(find.byKey(const ValueKey('drawingTryOnStage')), findsNothing);
      await h.closeMore(tester);
      await h.tapKey(tester, 'drawingMakeStageSet');
      expect(made, [h.sheet.id]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the less used actions keep their order; "Make a story" hands the '
        'picture on ($label)', (tester) async {
      List<DrawingId>? made;
      await h.fill(tester);
      await h.pump(
          tester,
          size,
          ImagesTab(
              onTryOnStage: (_, __) {},
              onMakeStory: (_, {pictures = const [], figures = const []}) =>
                  made = pictures));
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      await h.openMore(tester);
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      // The cut-outs, the AI's look, the name, the stage, and delete last.
      final order = [
        'drawingReview',
        'drawingAnalyze',
        'drawingFindParts',
        'drawingRename',
        'drawingTryOnStage',
        'drawingMakeStory',
        'drawingDelete',
      ];
      for (var i = 1; i < order.length; i++) {
        expect(top(order[i - 1]) < top(order[i]), isTrue,
            reason: '${order[i - 1]} above ${order[i]}');
      }
      await h.tapKey(tester, 'drawingMakeStory');
      expect(made, [h.sheet.id]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'several images → one stage set: numbered in tap order, a limit, '
        'done ($label)', (tester) async {
      List<DrawingId>? made;
      await h.fill(tester);
      final third =
          (await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg)))!;
      await h.pump(
          tester,
          size,
          ImagesTab(
              onMakeStageSet: (_, drawings) => made = drawings,
              maxImagesPerStageSet: 2));
      expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);
      await h.tapKey(tester, 'imagesSelectSeveral');
      expect(find.byKey(const ValueKey('imagesScan')), findsNothing,
          reason: 'no scanning while choosing');
      expect(find.byKey(const ValueKey('imagesPickBar')), findsOneWidget);
      expect(actionEnabled(tester, 'imagesMakeStageSet'), isFalse);
      // The sheet first, then the room: that is the scenes' order.
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('drawingMakeStageSet')), findsNothing,
          reason: 'a tap chooses instead of opening the actions');
      expect(
          find.descendant(
              of: find.byKey(ValueKey('imagesOrder-${h.sheet.id.value}')),
              matching: find.text('1')),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byKey(ValueKey('imagesOrder-${h.room.id.value}')),
              matching: find.text('2')),
          findsOneWidget);
      expect(actionEnabled(tester, 'imagesMakeStageSet'), isTrue);
      // A third can be picked (to delete them), but is one too many for a stage set; a
      // second tap takes it back.
      await h.tapKey(tester, 'openDrawing-${third.id.value}');
      expect(find.text('At most 2 pictures: one per scene.'), findsOneWidget);
      expect(actionEnabled(tester, 'imagesMakeStageSet'), isFalse);
      expect(actionEnabled(tester, 'imagesPickDelete'), isTrue);
      await h.tapKey(tester, 'openDrawing-${third.id.value}');
      expect(
          find.byKey(ValueKey('imagesOrder-${third.id.value}')), findsNothing);
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      expect(
          find.descendant(
              of: find.byKey(ValueKey('imagesOrder-${h.room.id.value}')),
              matching: find.text('1')),
          findsOneWidget);
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      expect(actionLabel(tester, 'imagesMakeStageSet'), 'Make a stage set (2)');
      await h.tapKey(tester, 'imagesMakeStageSet');
      expect(made, [h.room.id, h.sheet.id]);
      // Back to normal: the scan tile returns.
      expect(find.byKey(const ValueKey('imagesScan')), findsOneWidget);

      await h.tapKey(tester, 'imagesSelectSeveral');
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'pickBarDone');
      expect(find.byKey(const ValueKey('imagesMakeStageSet')), findsNothing);
      expect(made, [h.room.id, h.sheet.id], reason: '"Done" makes nothing');
      // System back leaves the selection, not the page.
      await h.tapKey(tester, 'imagesSelectSeveral');
      final popped = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(popped, isTrue);
      expect(find.byType(ImagesTab), findsOneWidget);
      expect(find.byKey(const ValueKey('imagesPickBar')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'picked pictures: one a one-tap run works on is not deleted with the '
        'others, and the bar says why ($label)', (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, ImagesTab(onMakeStageSet: (_, __) {}), extra: [
        picturesInOneTapProvider.overrideWithValue({h.room.id})
      ]);
      final note = find.byKey(const ValueKey('picturesInOneTap'));
      await h.tapKey(tester, 'imagesSelectSeveral');
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      expect(actionEnabled(tester, 'imagesPickDelete'), isTrue);
      expect(note, findsNothing);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(actionEnabled(tester, 'imagesPickDelete'), isFalse);
      expect(note, findsOneWidget);
      expect(actionEnabled(tester, 'imagesMakeStageSet'), isTrue);
      // Without it the other can go.
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(note, findsNothing);
      await h.tapKey(tester, 'imagesPickDelete');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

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

  testWidgets('deleting a drawing is behind the parent gate (German)',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(1366, 1024), const ImagesTab(),
        locale: 'de');
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingDelete');
    expect(find.text('Für Erwachsene'), findsOneWidget);
    await h.answerGate(tester);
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
