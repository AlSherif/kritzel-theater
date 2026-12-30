// SPDX-License-Identifier: AGPL-3.0-or-later

// "Story in one tap" from the pictures (plan one-tap-from-anywhere, T3): the primary action
// of a picture's page, the Pictures tab's pick bar for one to six pictures, the end of a scan,
// and the tab as the picker of "From my pictures"; without the app's door none of them shows.
// At phone and tablet sizes, portrait and landscape, in English and German.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/what_next_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import 'library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();
  final asked = <List<DrawingId>>[];

  setUp(asked.clear);

  void door(BuildContext context, List<DrawingId> pictures) =>
      asked.add(pictures);

  Future<void> openTile(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 120,
        scrollable: find.byType(Scrollable).first);
    await h.tapKey(tester, key);
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    final l10n = lookupAppLocalizations(Locale(locale));

    testWidgets(
        'a picture\'s page: "Story in one tap" is its first action, "Make a '
        'stage set" stays ($label, $locale)', (tester) async {
      await h.fill(tester);
      final made = <List<DrawingId>>[];
      await h.pump(
          tester,
          size,
          ImagesTab(
              onMakeStageSet: (_, drawings, {onePerPhoto = false}) =>
                  made.add(drawings)),
          locale: locale,
          extra: [storyInOneTapProvider.overrideWithValue(door)]);
      await openTile(tester, 'openDrawing-${h.room.id.value}');
      // Shown without "more": the page's first action.
      final action = find.byKey(const ValueKey('drawingStoryInOneTap'));
      expect(action, findsOneWidget);
      expect(find.bySemanticsLabel(l10n.storyInOneTap), findsWidgets);
      expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(action);
      await tester.tap(action);
      await h.settle(tester);
      expect(asked, [
        [h.room.id]
      ]);
      // The stage set is still one tap (or "more") away.
      await h.tapKey(tester, 'drawingMakeStageSet');
      expect(made, [
        [h.room.id]
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the pick bar: a story from the picked pictures ($label, $locale)',
        (tester) async {
      await h.fillForViews(tester);
      await h.pump(tester, size, const ImagesTab(),
          locale: locale,
          figureUsage: FakeUsage({}),
          extra: [storyInOneTapProvider.overrideWithValue(door)]);
      await tester
          .longPress(find.byKey(ValueKey('openDrawing-${h.sheet.id.value}')));
      await h.settle(tester);
      expect(find.byKey(const ValueKey('imagesPickBar')), findsOneWidget);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'imagesStoryInOneTap');
      expect(asked, [
        [h.sheet.id, h.room.id]
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the tab as the picker of "From my pictures": pick mode only, one '
        'action, nothing to delete ($label, $locale)', (tester) async {
      await h.fillForViews(tester);
      await h.pump(tester, size, ImagesTab(pickForStory: door),
          locale: locale, figureUsage: FakeUsage({}));
      // Picking from the start: a tap picks, no page opens.
      expect(find.byKey(const ValueKey('imagesPickBar')), findsOneWidget);
      expect(find.byKey(const ValueKey('imagesPickDelete')), findsNothing);
      expect(find.byKey(const ValueKey('imagesMakeStageSet')), findsNothing);
      expect(find.byKey(const ValueKey('imagesScan')), findsNothing);
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      expect(find.byKey(const ValueKey('picturePage')), findsNothing);
      await h.tapKey(tester, 'imagesStoryInOneTap');
      expect(asked, [
        [h.room.id]
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the end of a scan: "Story in one tap" from the scanned picture '
        '($label, $locale)', (tester) async {
      await h.fill(tester);
      final made = <List<DrawingId>>[];
      await h.pump(
          tester,
          size,
          Builder(
              builder: (context) => TextButton(
                  key: const ValueKey('start'),
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => ScanWhatNextScreen(
                              drawings: [h.room.id],
                              onMakeStageSet: (context, drawings,
                                      {required onePerPhoto}) =>
                                  made.add(drawings)))),
                  child: const Text('start'))),
          locale: locale,
          extra: [storyInOneTapProvider.overrideWithValue(door)]);
      await h.tapKey(tester, 'start');
      final action = find.byKey(const ValueKey('whatNextStoryInOneTap'));
      await tester.scrollUntilVisible(action, 200,
          scrollable: find.byType(Scrollable).last);
      expect(find.text(l10n.storyInOneTap), findsOneWidget);
      expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
      await tester.tap(action);
      await h.settle(tester);
      expect(asked, [
        [h.room.id]
      ]);
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('whatNextMakeStageSet')), 200,
          scrollable: find.byType(Scrollable).last);
      await h.tapKey(tester, 'whatNextMakeStageSet');
      expect(made, [
        [h.room.id]
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without the app\'s door nothing offers a story in one tap',
      (tester) async {
    await h.fillForViews(tester);
    await h.pump(tester, const Size(390, 844), const ImagesTab(),
        locale: 'en', figureUsage: FakeUsage({}));
    await tester
        .longPress(find.byKey(ValueKey('openDrawing-${h.sheet.id.value}')));
    await h.settle(tester);
    expect(find.byKey(const ValueKey('imagesStoryInOneTap')), findsNothing);
    await h.tapKey(tester, 'pickBarDone');
    await openTile(tester, 'openDrawing-${h.room.id.value}');
    expect(find.byKey(const ValueKey('picturePage')), findsOneWidget);
    expect(find.byKey(const ValueKey('drawingStoryInOneTap')), findsNothing);
  });

  testWidgets('more pictures than a story takes: the pick bar\'s action is off',
      (tester) async {
    await h.fillForViews(tester);
    await h.pump(
        tester,
        const Size(1024, 1366),
        // A small limit, so two pictures are one too many.
        ImagesTab(pickForStory: door, maxImagesPerStageSet: 1),
        locale: 'en',
        figureUsage: FakeUsage({}));
    await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
    await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
    await tester.tap(find.byKey(const ValueKey('imagesStoryInOneTap')),
        warnIfMissed: false);
    await h.settle(tester);
    expect(asked, isEmpty);
    await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
    await h.tapKey(tester, 'imagesStoryInOneTap');
    expect(asked, [
      [h.room.id]
    ]);
  });
}
