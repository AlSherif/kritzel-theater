// SPDX-License-Identifier: AGPL-3.0-or-later

// The Picture page and the Figure page (plan item-pages-and-links, T2): the zones in their
// order, the rows of links, the actions with the rest under "more", the doors, "Not a figure"
// from a cut-out in its picture; at phone and tablet sizes, in English and German, at text
// scale 1.0 and 2.0.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/new_marks.dart'
    show NewSince;
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/finding.dart';
import '../../../support/real_io.dart';
import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  ResourceRef figure(String name) =>
      ResourceRef(ResourceKind.figure, h.figures[name]!.id.value);

  /// Taps the tab's tile [key], scrolled to first (at a big text scale it is below the fold).
  Future<void> openTile(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 120,
        scrollable: find.byType(Scrollable).first);
    await h.tapKey(tester, key);
  }

  double top(WidgetTester tester, String key) =>
      tester.getTopLeft(find.byKey(ValueKey(key))).dy;

  /// A door that records what it was asked to open.
  (ItemLinks, List<ResourceRef>) recordingLinks() {
    final opened = <ResourceRef>[];
    return (
      ItemLinks(
          open: (_, item) async => opened.add(item),
          preview: (item, {size = 72}) => const SizedBox.shrink()),
      opened
    );
  }

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'the picture\'s page: picture, about, links, actions '
            '($label, $locale, ×$scale)', (tester) async {
          await h.fill(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final (links, opened) = recordingLinks();
          final usage = FakeUsage({
            figure('Mia'): [
              ResourceUse(
                  const ResourceRef(ResourceKind.story, 'a'), 'Dragon trip'),
            ],
            figure('Tree'): [
              ResourceUse(
                  const ResourceRef(ResourceKind.stageSet, 'meadow'), 'Meadow'),
            ],
          });
          await h.pump(tester, size, ImagesTab(onMakeStageSet: (_, __) {}),
              locale: locale,
              textScale: scale,
              figureUsage: usage,
              extra: [drawingsItemLinksProvider.overrideWithValue(links)]);
          await openTile(tester, 'openDrawing-${h.room.id.value}');
          expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
          // No title yet: named by its day.
          expect(
              find.textContaining(l10n.pictureOfDay('').trim()), findsWidgets);

          // The zones, in reading order: narrow, the picture comes first; wide, it stands
          // beside the rest.
          if (size.width < 600) {
            expect(
                top(tester, 'itemPagePicture') < top(tester, 'itemPageAbout'),
                isTrue);
          }
          await tester
              .ensureVisible(find.byKey(const ValueKey('itemPageBelongsTo')));
          expect(
              top(tester, 'itemPageAbout') < top(tester, 'itemPageBelongsTo'),
              isTrue);

          // What was made of it: its three figures, the stage set and the story that use one.
          for (final name in ['Mia', 'Tree', 'House']) {
            expect(
                find.byKey(
                    ValueKey('pictureFigure-${h.figures[name]!.id.value}'),
                    skipOffstage: false),
                findsOneWidget,
                reason: name);
          }
          expect(
              find.byKey(
                  ValueKey('pictureFigure-${h.figures['Sun']!.id.value}'),
                  skipOffstage: false),
              findsNothing,
              reason: 'the other picture\'s figure');
          await h.tapKey(tester, 'pictureUse-stageSet-meadow');
          await h.tapKey(tester, 'pictureUse-story-a');
          expect(opened, const [
            ResourceRef(ResourceKind.stageSet, 'meadow'),
            ResourceRef(ResourceKind.story, 'a'),
          ]);

          // One filled action, one beside it, the rest under "more".
          expect(actionLabel(tester, 'drawingMakeStageSet'),
              l10n.drawingMakeStageSet);
          expect(find.byKey(const ValueKey('drawingCutMore')), findsOneWidget);
          expect(find.byKey(const ValueKey('drawingDelete')), findsNothing);
          await h.openMore(tester);
          for (final key in [
            'drawingReview',
            'drawingAnalyze',
            'drawingFindParts',
            'drawingRename',
            'drawingDelete',
          ]) {
            expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('a picture nothing was made of says so', (tester) async {
    late Drawing empty;
    await h.fill(tester);
    await tester.runAsync(
        () async => empty = await h.library.addDrawing(libraryTestJpeg));
    await h.pump(tester, const Size(390, 844), const ImagesTab());
    await h.tapKey(tester, 'openDrawing-${empty.id.value}');
    expect(find.byKey(const ValueKey('pictureNoFigures')), findsOneWidget);
    expect(find.byKey(const ValueKey('pictureNothingMade')), findsOneWidget);
    // Without the stage set door "Cut more" is the first action.
    expect(find.byKey(const ValueKey('drawingMakeStageSet')), findsNothing);
    expect(find.byKey(const ValueKey('drawingCutMore')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Rename" gives the picture its name', (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(390, 844), const ImagesTab());
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'drawingRename');
    await tester.enterText(
        find.byKey(const ValueKey('layoutNameField')), 'Our room');
    await h.tapKey(tester, 'layoutNameOk');
    await pumpUntilRealIo(
        tester, () => find.text('Our room').evaluate().isNotEmpty,
        what: 'the new name');
    expect(tester.widget<Text>(find.byKey(const ValueKey('pictureName'))).data,
        'Our room');
    final stored = await tester.runAsync(
        () async => (await h.library.drawingMetadata(h.room.id))?.description);
    expect(stored?.title, 'Our room');
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in librarySizes) {
    testWidgets(
        'a tap on a cut-out in the picture: open the figure, or "Not a '
        'figure" without the parent gate ($label)', (tester) async {
      await h.fill(tester);
      final mia = h.figures['Mia']!.id.value;
      final usage = FakeUsage({
        figure('Mia'): [
          ResourceUse(
              const ResourceRef(ResourceKind.story, 'a'), 'Dragon trip'),
        ],
      });
      await h.pump(tester, size, const ImagesTab(), figureUsage: usage);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      final cutOut = find.byKey(ValueKey('pictureCutOut-$mia'));
      expect(cutOut, findsOneWidget);
      expect(tester.getSize(cutOut).shortestSide, greaterThanOrEqualTo(48));

      // Open the figure: its page, and back.
      await h.tapKey(tester, 'pictureCutOut-$mia');
      await h.tapKey(tester, 'pictureCutOutOpen');
      expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
      await h.closeSheet(tester);
      expect(find.byKey(const ValueKey('figureSheet')), findsNothing);
      expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);

      // Not a figure: a question that names where it is used; "No" keeps it.
      await h.tapKey(tester, 'pictureCutOut-$mia');
      await h.tapKey(tester, 'pictureCutOutNotAFigure');
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      expect(find.bySemanticsLabel('Put “Mia” back into its picture?'),
          findsWidgets);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('notAFigureUsedIn')))
              .data,
          'Used in “Dragon trip”.');
      await h.tapKey(tester, 'notAFigureNo');
      expect(await tester.runAsync(() => h.library.figure(FigureId(mia))),
          isNotNull);

      // "Yes" puts it back: the page follows.
      await h.tapKey(tester, 'pictureCutOut-$mia');
      await h.tapKey(tester, 'pictureCutOutNotAFigure');
      await h.tapKey(tester, 'notAFigureYes');
      await pumpUntilRealIo(tester, () => cutOut.evaluate().isEmpty,
          what: 'the cut-out to go');
      expect(
          await tester.runAsync(() => h.library.figure(FigureId(mia))), isNull);
      expect(find.byKey(ValueKey('pictureFigure-$mia'), skipOffstage: false),
          findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('"Not a figure" does not go while the use is unknown',
      (tester) async {
    await h.fill(tester);
    final mia = h.figures['Mia']!.id.value;
    await h.pump(tester, const Size(390, 844), const ImagesTab(),
        figureUsage: const _UnknownUsage());
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'pictureCutOut-$mia');
    await h.tapKey(tester, 'pictureCutOutNotAFigure');
    expect(find.byKey(const ValueKey('notAFigureDialog')), findsNothing);
    expect(await tester.runAsync(() => h.library.figure(FigureId(mia))),
        isNotNull);
  });

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'the figure\'s page: from its picture, used in, its actions '
            '($label, $locale, ×$scale)', (tester) async {
          await h.fill(tester);
          final l10n = lookupAppLocalizations(Locale(locale));
          final (links, opened) = recordingLinks();
          final mia = h.figures['Mia']!.id.value;
          final usage = FakeUsage({
            figure('Mia'): [
              ResourceUse(
                  const ResourceRef(ResourceKind.story, 'a'), 'Dragon trip'),
            ],
          });
          await h.pump(tester, size, const FiguresTab(),
              locale: locale,
              textScale: scale,
              figureUsage: usage,
              extra: [drawingsItemLinksProvider.overrideWithValue(links)]);
          await openTile(tester, 'figure-$mia');
          expect(find.byKey(const ValueKey('figureSheet')), findsOneWidget);
          expect(find.byType(BottomSheet), findsNothing,
              reason: 'a page, not a sheet');
          expect(find.text(l10n.figureFromPicture, skipOffstage: false),
              findsOneWidget);
          expect(find.text(l10n.figureUsedIn, skipOffstage: false),
              findsOneWidget);

          // Both links go through the door.
          await h.tapKey(tester, 'figureFromPicture');
          await h.tapKey(tester, 'figureUse-story-a');
          expect(opened, [
            ResourceRef(ResourceKind.drawing, h.room.id.value),
            const ResourceRef(ResourceKind.story, 'a'),
          ]);

          // "Not a figure" beside the rest, delete under "more" or beside it.
          expect(
              find.byKey(const ValueKey('figureNotAFigure'),
                  skipOffstage: false),
              findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
      'the figure\'s page: "Not a figure" asks and closes the page; delete '
      'keeps the parent gate', (tester) async {
    await h.fill(tester);
    final mia = h.figures['Mia']!.id.value, sun = h.figures['Sun']!.id.value;
    await h.pump(tester, const Size(1024, 1366), const FiguresTab());
    await h.tapKey(tester, 'figure-$mia');
    await h.tapKey(tester, 'figureNotAFigure');
    expect(find.byKey(const ValueKey('parentGate')), findsNothing);
    await h.tapKey(tester, 'notAFigureYes');
    await pumpUntilRealIo(tester,
        () => find.byKey(const ValueKey('figureSheet')).evaluate().isEmpty,
        what: 'the page to close');
    expect(
        await tester.runAsync(() => h.library.figure(FigureId(mia))), isNull);

    await h.tapKey(tester, 'figure-$sun');
    await h.tapKey(tester, 'figureDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    await h.answerGate(tester);
    await pumpUntilRealIo(tester,
        () => find.byKey(const ValueKey('figureSheet')).evaluate().isEmpty,
        what: 'the page to close');
    expect(
        await tester.runAsync(() => h.library.figure(FigureId(sun))), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unwired, the figure\'s picture link opens the picture\'s page',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(390, 844), const FiguresTab());
    await h.tapKey(tester, 'figure-${h.figures['Mia']!.id.value}');
    await h.tapKey(tester, 'figureFromPicture');
    expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Owner, 2026-12-30: deleting and cutting more wait while a one-tap run works on a picture.
  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'de' : 'en';
    testWidgets(
        'while a one-tap run works on the picture, "Cut more" and "Delete" wait '
        'and a note says why; over, they are back ($label, $locale)',
        (tester) async {
      await h.fill(tester);
      final l10n = lookupAppLocalizations(Locale(locale));
      await h.pump(tester, size, ImagesTab(onMakeStageSet: (_, __) {}),
          locale: locale,
          extra: [
            picturesInOneTapProvider.overrideWith((ref) => ref.watch(_busy))
          ]);
      final container = ProviderScope.containerOf(
          tester.element(find.byType(ImagesTab)),
          listen: false);
      bool deletes() => tester
          .widget<PopupMenuItem<int>>(
              find.byKey(const ValueKey('drawingDelete')))
          .enabled;
      final note = find.text(l10n.pictureInOneTap);

      container.read(_busy.notifier).works({h.room.id});
      await openTile(tester, 'openDrawing-${h.room.id.value}');
      expect(note, findsOneWidget);
      expect(actionEnabled(tester, 'drawingCutMore'), isFalse);
      // Everything else of the page stays.
      expect(actionEnabled(tester, 'drawingMakeStageSet'), isTrue);
      await h.openMore(tester);
      expect(deletes(), isFalse);
      await tester.tap(find.byKey(const ValueKey('drawingDelete')));
      await h.settle(tester);
      expect(find.byKey(const ValueKey('parentGate')), findsNothing);
      await h.closeMore(tester);

      // The run is over: both are back, and delete asks the parent as ever.
      container.read(_busy.notifier).works(const {});
      await h.settle(tester);
      expect(note, findsNothing);
      expect(actionEnabled(tester, 'drawingCutMore'), isTrue);
      await h.tapKey(tester, 'drawingDelete');
      expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a one-tap run on another picture holds nothing back',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, const Size(390, 844), const ImagesTab(), extra: [
      picturesInOneTapProvider.overrideWithValue({h.sheet.id})
    ]);
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    expect(find.byKey(const ValueKey('pictureInOneTap')), findsNothing);
    expect(actionEnabled(tester, 'drawingCutMore'), isTrue);
    await h.tapKey(tester, 'drawingDelete');
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
  });

  // The "New" marks (plan item-pages-and-links, Decision 8).
  testWidgets(
      'a picture made in this app run has a "New" mark until it is opened',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, librarySizes.first.$1, const ImagesTab(),
        extra: [newSinceProvider.overrideWith(_SinceLongAgo.new)]);
    final tile = find.byKey(ValueKey('openDrawing-${h.room.id.value}'));
    Finder markOn(Finder tile) => find.descendant(
        of: find.ancestor(of: tile, matching: find.byType(NewMark)).first,
        matching: find.byKey(const ValueKey('newMark')));
    expect(markOn(tile), findsOneWidget);
    final before = tester.getSize(tile);
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
    await h.closeSheet(tester);
    expect(markOn(tile), findsNothing);
    expect(tester.getSize(tile), before, reason: 'the mark takes no room');
    // The other picture keeps its mark.
    expect(markOn(find.byKey(ValueKey('openDrawing-${h.sheet.id.value}'))),
        findsOneWidget);
  });

  testWidgets('things from before this app run have no "New" mark',
      (tester) async {
    await h.fill(tester);
    await h.pump(tester, librarySizes.first.$1, const ImagesTab());
    expect(find.byKey(const ValueKey('newMark')), findsNothing);
  });
}

/// A usage whose answer is unknown (its owner can't be read).
final class _UnknownUsage implements ResourceUsage {
  const _UnknownUsage();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<ResourceUse>> usesOf(ResourceRef resource) async =>
      throw const UsageUnknown();

  @override
  Future<Map<ResourceRef, List<ResourceUse>>> allUses(
          ResourceKind kind) async =>
      throw const UsageUnknown();
}

/// The pictures a one-tap run works on, set by a test.
class _Busy extends Notifier<Set<DrawingId>> {
  @override
  Set<DrawingId> build() => const {};

  void works(Set<DrawingId> pictures) => state = pictures;
}

final _busy = NotifierProvider<_Busy, Set<DrawingId>>(_Busy.new);

/// Everything in the library counts as made in this app run.
class _SinceLongAgo extends NewSince {
  @override
  DateTime build() => DateTime.utc(2020);
}
