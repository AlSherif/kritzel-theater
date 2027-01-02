// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/domain/metadata.dart'
    show DescriptionSource, DrawingDescription;
import 'package:kritzel_theater/features/drawings/library/presentation/library_widgets.dart';
import 'package:kritzel_theater/features/drawings/library_tabs/presentation/figure_sheet.dart';
import 'package:kritzel_theater/core/widgets/tile_label.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show KIcons;
import 'package:material_ui/material_ui.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../support/finding.dart';
import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  Future<List<String>> tagsOf(WidgetTester tester, String name) async =>
      (await tester.runAsync(() => h.library.figure(h.figures[name]!.id)))!
          .tags;

  for (final (size, label) in librarySizes) {
    testWidgets(
        'at text scale 2.0 the cards show their labels whole ($label, U16)',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(() async {
        final drawing = await h.library.addDrawing(libraryTestJpeg);
        await h.library.saveFigures(drawing.id, [
          h.draft(DefaultRole.movable, ''),
          h.draft(DefaultRole.fixed, '', x: 80),
        ]);
      });
      await h.pump(tester, size, const FiguresTab());
      for (final text in ['Movable', 'Fixed']) {
        final shown = find.text(text);
        await tester.scrollUntilVisible(shown, 100,
            scrollable: h.scrollableOf('libraryFigures'));
        final paragraph = tester.renderObject<RenderParagraph>(shown);
        expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      }
      // The find bar keeps the room its search field needs.
      expect(
          tester.getSize(find.byKey(const ValueKey('filterBarSearch'))).width,
          greaterThanOrEqualTo(160));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets('picks figures for a story ($label)', (tester) async {
      await h.fill(tester);
      List<FigureId>? made;
      await h.pump(
          tester,
          size,
          FiguresTab(
              onMakeStory: (_, {pictures = const [], figures = const []}) =>
                  made = figures));
      await h.tapKey(tester, 'figuresPickForStory');
      expect(find.byKey(const ValueKey('figuresPickBar')), findsOneWidget);
      expect(actionEnabled(tester, 'figuresMakeStory'), isFalse);
      final mia = h.figures['Mia']!.id.value,
          ball = h.figures['Ball']!.id.value;
      Future<void> tap(String id) async {
        final tile = find.byKey(ValueKey('figure-$id'));
        await tester.scrollUntilVisible(tile, 100,
            scrollable: h.scrollableOf('libraryFigures'));
        // Near its top: the tile may show only partly.
        await tester.tapAt(tester.getTopLeft(tile) + const Offset(24, 24));
        await h.settle(tester);
      }

      await tap(mia);
      // Picking doesn't open the sheet.
      expect(find.byType(FigureSheet), findsNothing);
      expect(find.byKey(ValueKey('figurePicked-$mia')), findsOneWidget);
      await tap(ball);
      await tap(ball);
      expect(find.byKey(ValueKey('figurePicked-$ball')), findsNothing);
      await tap(ball);
      expect(actionLabel(tester, 'figuresMakeStory'), 'Make a story (2)');
      await h.tapKey(tester, 'figuresMakeStory');
      expect(made, [h.figures['Mia']!.id, h.figures['Ball']!.id]);
      // Picking ends; tapping opens the sheet again.
      expect(find.byKey(const ValueKey('figuresPickBar')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tab lists the figures with their role icons ($label)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const FiguresTab());
      expect(find.text('Mia'), findsOneWidget);
      expect(drawnIcon(KIcons.roleActor), findsWidgets);
      // (Below the view chooser on a low screen: scroll to it.)
      await tester.scrollUntilVisible(drawnIcon(KIcons.roleMovable), 100,
          scrollable: h.scrollableOf('libraryFigures'));
      expect(drawnIcon(KIcons.roleMovable), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'plates are listed first in their drawing with a badge; the automatic '
        'one has no delete ($label)', (tester) async {
      await h.fill(tester);
      late Figure automatic, chosen;
      // A decodable JPEG: the tile shows the plate's sprite.
      final black = cv.Mat.zeros(2, 3, cv.MatType.CV_8UC3);
      final plateJpeg = Uint8List.fromList(cv.imencode('.jpg', black).$2);
      black.dispose();
      await tester.runAsync(() async {
        automatic = await h.library
            .storePlate(h.room.id, plateJpeg, const AllCutOutsRemoved());
        chosen = await h.library.storePlate(
            h.room.id, plateJpeg, ChosenRemoved([h.figures['Mia']!.id]));
      });
      await h.pump(tester, size, const FiguresTab());
      for (final plate in [automatic, chosen]) {
        await tester.scrollUntilVisible(
            find.byKey(ValueKey('plateBadge-${plate.id.value}')), 100,
            scrollable: h.scrollableOf('libraryFigures'));
        expect(find.byKey(ValueKey('plateBadge-${plate.id.value}')),
            findsOneWidget);
      }
      expect(find.byKey(ValueKey('deleteFigure-${automatic.id.value}')),
          findsNothing);
      expect(find.byKey(ValueKey('deleteFigure-${chosen.id.value}')),
          findsOneWidget);
      // Told apart by name (exploration U30); the badge shows only the kind.
      final day = const DefaultMaterialLocalizations()
          .formatShortMonthDay(h.room.createdAt.toLocal());
      String nameOf(Figure plate) => tester
          .widget<TileLabel>(find.descendant(
              of: find.byKey(ValueKey('figure-${plate.id.value}')),
              matching: find.byType(TileLabel)))
          .text;
      expect(nameOf(automatic), startsWith('Background of $day'));
      expect(nameOf(chosen), startsWith('Background 2 of $day'));
      for (final plate in [automatic, chosen]) {
        expect(
            find.descendant(
                of: find.byKey(ValueKey('plateBadge-${plate.id.value}')),
                matching: find.byType(Text)),
            findsNothing);
      }
      // The automatic plate says why it has no delete button.
      await tester.scrollUntilVisible(
          find.byKey(ValueKey('plateInfo-${automatic.id.value}')), 100,
          scrollable: h.scrollableOf('libraryFigures'));
      expect(
          find.byKey(ValueKey('plateInfo-${chosen.id.value}')), findsNothing);
      await h.tapKey(tester, 'plateInfo-${automatic.id.value}');
      expect(
          find.text('This background is made from its picture and goes when '
              'the picture is deleted.'),
          findsOneWidget);
      // First within their drawing: before Mia, the drawing's first cut-out.
      final order = [
        for (final e in find
            .byWidgetPredicate((w) =>
                w is Card &&
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('figure-'))
            .evaluate())
          ((e.widget.key! as ValueKey<String>).value)
      ];
      if (order.contains('figure-${h.figures['Mia']!.id.value}')) {
        expect(order.indexOf('figure-${automatic.id.value}'),
            lessThan(order.indexOf('figure-${h.figures['Mia']!.id.value}')));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a plate is named after its picture\'s title, in German too '
        '($label)', (tester) async {
      await h.fill(tester);
      late Figure automatic;
      final black = cv.Mat.zeros(2, 3, cv.MatType.CV_8UC3);
      final plateJpeg = Uint8List.fromList(cv.imencode('.jpg', black).$2);
      black.dispose();
      await tester.runAsync(() async {
        automatic = await h.library
            .storePlate(h.room.id, plateJpeg, const AllCutOutsRemoved());
        await h.library.setDrawingDescription(
            h.room.id,
            DrawingDescription(
                title: 'Wald', source: DescriptionSource.family));
      });
      await h.pump(tester, size, const FiguresTab(), locale: 'de');
      await tester.scrollUntilVisible(
          find.byKey(ValueKey('plateInfo-${automatic.id.value}')), 100,
          scrollable: h.scrollableOf('libraryFigures'));
      expect(find.text('Hintergrund zu Wald'), findsOneWidget);
      expect(actionSaying('Gehört zu seinem Bild'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('deleting a figure is behind the parent gate ($label)',
        (tester) async {
      await h.fill(tester);
      await h.pump(tester, size, const FiguresTab());
      final mia = h.figures['Mia']!.id;
      await h.tapKey(tester, 'deleteFigure-${mia.value}');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      // Too short: nothing happens.
      await h.answerGate(tester, right: false);
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(await tester.runAsync(() => h.library.figure(mia)), isNotNull);
      await h.answerGate(tester);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      await h.figureDeleted(tester, h.figures['Mia']!);
      expect(await tester.runAsync(() => h.library.figure(mia)), isNull);
      await h.settle(tester);
      expect(find.text('Mia'), findsNothing);
      // The room's automatic plate follows (the two remaining cut-outs painted out).
      Iterable<Figure> plates = const [];
      final watch = Stopwatch()..start();
      while (plates.isEmpty && watch.elapsed < const Duration(seconds: 10)) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        // The refresh runs in the test's zone: pumping lets it go on.
        await tester.pump();
        plates = (await tester.runAsync(
                () => h.library.figures(drawing: h.room.id, withPlates: true)))!
            .where((f) => f.isAutomaticPlate);
      }
      expect(plates, hasLength(1));
      expect([for (final a in h.remover.last) a.box.x], [80, 160]);
    });

    for (final (locale, hint, actor, sounds) in [
      (
        'en',
        'Starting role when placed in a stage set',
        'Actor',
        'Speaks / makes sounds'
      ),
      (
        'de',
        'Startrolle, wenn sie in eine Kulisse kommt',
        'Spielt mit',
        'Spricht / macht Geräusche'
      ),
    ]) {
      testWidgets(
          'the figure sheet sets the default role and makes sounds; not for '
          'plates ($label, $locale)', (tester) async {
        await h.fill(tester);
        final plate = (await tester.runAsync(() async {
          final black = cv.Mat.zeros(2, 3, cv.MatType.CV_8UC3);
          final jpeg = Uint8List.fromList(cv.imencode('.jpg', black).$2);
          black.dispose();
          return h.library
              .storePlate(h.room.id, jpeg, const AllCutOutsRemoved());
        }))!;
        await h.pump(tester, size, const FiguresTab(), locale: locale);
        final ball = h.figures['Ball']!;
        Future<(DefaultRole, bool)> stored() async {
          final f = (await tester.runAsync(() => h.library.figure(ball.id)))!;
          return (f.defaultRole, f.makesSounds);
        }

        bool selected(String role) => tester
            .widget<LookChoiceTile>(find.byKey(ValueKey('defaultRole-$role')))
            .selected;
        bool soundsOn() => tester
            .widget<SwitchListTile>(
                find.byKey(const ValueKey('figureMakesSounds')))
            .value;

        await h.tapKey(tester, 'figure-${ball.id.value}');
        expect(find.text(hint), findsOneWidget);
        expect(find.text(actor), findsOneWidget);
        expect(find.text(sounds), findsOneWidget);
        expect((selected('movable'), soundsOn()), (true, false));
        for (final role in ['fixed', 'movable', 'actor']) {
          expect(
              tester.getSize(find.byKey(ValueKey('defaultRole-$role'))).height,
              greaterThanOrEqualTo(56));
        }

        // An actor makes sounds; the family may switch it off again.
        await h.tapKey(tester, 'defaultRole-actor');
        expect((selected('actor'), soundsOn()), (true, true));
        expect(await stored(), (DefaultRole.actor, true));
        await h.tapKey(tester, 'figureMakesSounds');
        expect(await stored(), (DefaultRole.actor, false));
        // Fixed switches it off; a fixed figure may still make sounds.
        await h.tapKey(tester, 'defaultRole-fixed');
        expect(await stored(), (DefaultRole.fixed, false));
        await h.tapKey(tester, 'figureMakesSounds');
        expect((selected('fixed'), soundsOn()), (true, true));
        expect(await stored(), (DefaultRole.fixed, true));
        expect(tester.takeException(), isNull);
        await h.closeSheet(tester);

        // A background plate is fixed and silent: no role in its sheet.
        await h.tapKey(tester, 'figure-${plate.id.value}');
        expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
        expect(find.byKey(const ValueKey('defaultRole-actor')), findsNothing);
        expect(find.byKey(const ValueKey('figureMakesSounds')), findsNothing);
        expect(find.text(hint), findsNothing);
        await h.closeSheet(tester);
      });
    }

    testWidgets(
        'a failed default-role write shows the stored role again ($label)',
        (tester) async {
      await h.fill(tester);
      final ball = h.figures['Ball']!;
      final writes = <(DefaultRole, bool)>[];
      await h.pump(
          tester,
          size,
          SingleChildScrollView(
            child: FigureSheet(
              figure: ball,
              suggestions: const [],
              onRename: (_) async {},
              onTags: (tags) async => tags,
              onDefaultRole: (role, sounds) async {
                writes.add((role, sounds));
                throw StateError('database closed');
              },
            ),
          ));
      bool selected(String role) => tester
          .widget<LookChoiceTile>(find.byKey(ValueKey('defaultRole-$role')))
          .selected;
      expect(selected('movable'), isTrue);
      await h.tapKey(tester, 'defaultRole-actor');
      expect(writes, [(DefaultRole.actor, true)]);
      expect(selected('movable'), isTrue, reason: 'the stored role again');
      expect(
          tester
              .widget<SwitchListTile>(
                  find.byKey(const ValueKey('figureMakesSounds')))
              .value,
          isFalse);
      expect(find.text("That didn't work. Please try again."), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'figures get tags in their sheet and group by drawing and by '
        'tag ($label, English)', (tester) async {
      await h.fillForViews(tester);
      await h.pump(tester, size, const FiguresTab(), locale: 'en');
      expect(find.byKey(const ValueKey('filterBarSearch')), findsOneWidget);

      // Mia's sheet: rename, add two tags (field, button), remove one.
      await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
      expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
      expect(find.byKey(const ValueKey('figureSheetRole')), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('figureName')), 'Mia Maus');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await h.settle(tester);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), '  Knights ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await h.settle(tester);
      await tester.enterText(
          find.byKey(const ValueKey('tagAddField')), 'castle');
      await h.tapKey(tester, 'tagAddButton');
      expect(await tagsOf(tester, 'Mia'), ['castle', 'Knights']);
      expect(find.byKey(const ValueKey('tagChip-Knights')), findsOneWidget);
      expect(
          tester.getSize(find.byKey(const ValueKey('tagChip-Knights'))).height,
          greaterThanOrEqualTo(48));
      await h.tapKey(tester, 'tagRemove-castle');
      expect(await tagsOf(tester, 'Mia'), ['Knights']);
      expect(find.byKey(const ValueKey('tagChip-castle')), findsNothing);
      await h.closeSheet(tester);
      expect(
          (await tester.runAsync(() => h.library.figure(h.figures['Mia']!.id)))!
              .name,
          'Mia Maus');

      // The tree's sheet suggests Mia's tag; a tap adds it. A name typed and left is kept.
      await h.tapKey(tester, 'figure-${h.figures['Tree']!.id.value}');
      await tester.enterText(find.byKey(const ValueKey('tagAddField')), 'kni');
      await tester.pump();
      await h.tapKey(tester, 'tagSuggestion-Knights');
      expect(await tagsOf(tester, 'Tree'), ['Knights']);
      expect(find.byKey(const ValueKey('tagSuggestion-Knights')), findsNothing,
          reason: 'not suggested once it is on the figure');
      await tester.enterText(find.byKey(const ValueKey('figureName')), 'Oak');
      await h.closeSheet(tester);
      await h.settle(tester);
      expect(
          (await tester
                  .runAsync(() => h.library.figure(h.figures['Tree']!.id)))!
              .name,
          'Oak');

      // By tag: Mia and the tree under "Knights", the others under "No tag".
      await h.scrollToTop(tester, 'libraryFigures');
      await groupBy(tester, 'tag', settle: h.settle);
      await h.expectIn(tester, 'libraryFigures', 'figureSection-tag-Knights',
          'figure-${h.figures['Mia']!.id.value}');
      await h.expectIn(tester, 'libraryFigures', 'figureSection-tag-Knights',
          'figure-${h.figures['Tree']!.id.value}');
      await h.expectIn(tester, 'libraryFigures', 'figureSection-noTag',
          'figure-${h.figures['Fox']!.id.value}');
      await h.expectIn(tester, 'libraryFigures', 'figureSection-noTag',
          'figure-${h.figures['Ball']!.id.value}');
      expect(find.text('No tag'), findsOneWidget);

      // By drawing: newest drawing first, each figure under its drawing.
      await h.scrollToTop(tester, 'libraryFigures');
      await groupBy(tester, 'picture', settle: h.settle);
      await h.expectIn(
          tester,
          'libraryFigures',
          'figureSection-${h.sheet.id.value}',
          'figure-${h.figures['Fox']!.id.value}');
      await h.expectIn(
          tester,
          'libraryFigures',
          'figureSection-${h.room.id.value}',
          'figure-${h.figures['Tree']!.id.value}');
      await h.scrollToTop(tester, 'libraryFigures');
      expect(find.textContaining('Picture from'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in librarySizes) {
    testWidgets(
        'the figure\'s page keeps the status bar free and closes with its '
        'button ($label, U25)', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
      await h.fill(tester);
      await h.pump(tester, size, const FiguresTab(), locale: 'de');
      await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
      // A page of its own since plan item-pages-and-links, not a sheet.
      final page = find.byKey(const ValueKey('figureSheet'));
      expect(page, findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.getRect(page).top, greaterThanOrEqualTo(47),
          reason: 'below the status bar');
      final close = find.byKey(const ValueKey('figureSheetClose'));
      expect(tester.getSize(close).shortestSide, greaterThanOrEqualTo(48));
      expect(tester.getRect(close).top, greaterThanOrEqualTo(47));
      expect(actionSaying('Zurück'), findsOneWidget);
      await tester.tap(close);
      await h.settle(tester);
      expect(page, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without figures the tab says so', (tester) async {
    await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg));
    await h.pump(tester, const Size(390, 844), const FiguresTab(),
        locale: 'en');
    expect(find.byKey(const ValueKey('libraryNoFigures')), findsOneWidget);
  });

  testWidgets('the tab lists again when the library changes', (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(1366, 1024), const FiguresTab());
    expect(find.text('Lamp'), findsNothing);
    await tester.runAsync(() => h.library.saveFigures(
        h.sheet.id, [h.draft(DefaultRole.movable, 'Lamp', x: 200)]));
    await h.settle(tester);
    expect(find.text('Lamp'), findsOneWidget);
  });

  testWidgets('a failed reload keeps the contents shown before',
      (tester) async {
    var calls = 0;
    await h.pump(
        tester,
        const Size(390, 844),
        LibraryLoader<int>(
          load: (_) async {
            calls++;
            if (calls == 2) throw StateError('database busy');
            return calls;
          },
          builder: (context, contents) => Text('loaded $contents'),
        ));
    expect(find.text('loaded 1'), findsOneWidget);
    await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg));
    await h.settle(tester);
    expect(calls, 2);
    expect(find.text('loaded 1'), findsOneWidget);
    await tester.runAsync(() => h.library.addDrawing(libraryTestJpeg));
    await h.settle(tester);
    expect(find.text('loaded 3'), findsOneWidget);
  });

  testWidgets('an item with 20 tags takes no more', (tester) async {
    await h.fillForViews(tester);
    await tester.runAsync(() => h.library.setFigureTags(
        h.figures['Fox']!.id, [for (var i = 0; i < 20; i++) 'tag $i']));
    await h.pump(tester, const Size(1024, 1366), const FiguresTab(),
        locale: 'en');
    await h.tapKey(tester, 'figure-${h.figures['Fox']!.id.value}');
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('tagAddField')))
            .enabled,
        isFalse);
    expect(find.text('At most 20 tags'), findsOneWidget);
    await h.tapKey(tester, 'tagRemove-tag 0');
    expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('tagAddField')))
            .enabled,
        isTrue);
  });

  for (final (size, label) in librarySizes) {
    for (final (locale, orange, brown) in [
      ('en', 'Orange', 'Brown'),
      ('de', 'Orange', 'Braun'),
    ]) {
      testWidgets(
          'the figure sheet shows the measured colours ($label, $locale)',
          (tester) async {
        await h.fillForViews(tester);
        final mia = h.figures['Mia']!;
        await tester
            .runAsync(() => h.library.storeMeasurements(h.room.id, figures: {
                  mia.id: (
                    box: mia.box,
                    look: MeasuredLook(
                      colours: [
                        ColourShare(
                            argb: 0xFFF08C1E,
                            share: 0.6,
                            word: ColourWord.orange),
                        ColourShare(
                            argb: 0xFF825028,
                            share: 0.3,
                            word: ColourWord.brown),
                      ],
                      brightness: 60,
                      areaShare: 0.1,
                      heightShare: 0.5,
                    ),
                  ),
                }));
        await h.pump(tester, size, const FiguresTab(), locale: locale);

        await h.tapKey(tester, 'figure-${mia.id.value}');
        await h.settle(tester);
        expect(find.byKey(const ValueKey('figureColours')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColour-2')), findsNothing);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureColour-0')),
                matching: find.text(orange)),
            findsOneWidget);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureColour-1')),
                matching: find.text(brown)),
            findsOneWidget);
        expect(tester.takeException(), isNull);
        await h.closeSheet(tester);

        // Not measured yet: no swatches.
        await h.tapKey(tester, 'figure-${h.figures['Fox']!.id.value}');
        await h.settle(tester);
        expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureColours')), findsNothing);
        await h.closeSheet(tester);
      });
    }
  }

  for (final (size, label) in librarySizes) {
    for (final (locale, badge) in [
      ('en', 'Found by the AI'),
      ('de', 'Von der KI gefunden'),
    ]) {
      testWidgets(
          'the figure sheet shows "found by the AI" for a cut-assist figure '
          '($label, $locale)', (tester) async {
        await h.fill(tester);
        final [princess] =
            (await tester.runAsync(() => h.library.addFigures(h.room.id, [
                  FigureDraft(
                    spritePng: libraryTestPng,
                    maskPng: libraryTestPng,
                    box: PixelBox(x: 200, y: 10, width: 40, height: 100),
                    defaultRole: DefaultRole.actor,
                    name: 'Princess',
                    foundByAi: true,
                  ),
                ])))!;
        await h.pump(tester, size, const FiguresTab(), locale: locale);

        await h.tapKey(tester, 'figure-${princess.id.value}');
        await h.settle(tester);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('figureFoundByAi')),
                matching: find.text(badge)),
            findsOneWidget);
        // A family edit keeps it.
        await tester.enterText(find.byKey(const ValueKey('figureName')), 'Lea');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await h.settle(tester);
        expect(find.byKey(const ValueKey('figureFoundByAi')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await h.closeSheet(tester);

        // A figure the family cut: no badge.
        await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
        await h.settle(tester);
        expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
        expect(find.byKey(const ValueKey('figureFoundByAi')), findsNothing);
        expect(find.text(badge), findsNothing);
        await h.closeSheet(tester);
      });
    }
  }
}
