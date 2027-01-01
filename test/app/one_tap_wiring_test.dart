// SPDX-License-Identifier: AGPL-3.0-or-later

// The library's pickers for a one-tap story (plan one-tap-from-anywhere): "From my pictures"
// and "From a stage set" open the library's own tabs in their picker form and answer with
// what was picked, or with nothing when the family goes back.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/one_tap_wiring.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/stories/one_tap/presentation/one_tap_providers.dart'
    show oneTapRunsProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../features/drawings/library_tabs/library_tab_harness.dart';
import '../support/finding.dart';

void main() {
  final h = LibraryTabHarness.install();

  test(
      'while a one-tap run goes on, the pages offer no second "Story in one tap" '
      '(code review)', () {
    final container = ProviderContainer(overrides: oneTapOverrides());
    addTearDown(container.dispose);
    expect(container.read(storyInOneTapProvider), isNotNull);
    expect(container.read(stageSetOneTapProvider), isNotNull);
    final runs = container.read(oneTapRunsProvider.notifier)
      ..goesOn('run', const {});
    expect(container.read(storyInOneTapProvider), isNull);
    expect(container.read(stageSetOneTapProvider), isNull);
    runs
      ..ended('run')
      ..ended('run');
    expect(container.read(oneTapRunsProvider), isEmpty);
    expect(container.read(storyInOneTapProvider), isNotNull);
    expect(container.read(stageSetOneTapProvider), isNotNull);
  });

  test('the pictures of every run that goes on are known to the pages', () {
    final container = ProviderContainer(overrides: oneTapOverrides());
    addTearDown(container.dispose);
    const a = DrawingId('a'), b = DrawingId('b'), c = DrawingId('c');
    Set<DrawingId> held() => container.read(picturesInOneTapProvider);
    expect(held(), isEmpty);
    final runs = container.read(oneTapRunsProvider.notifier)
      ..goesOn(1, const {a})
      ..goesOn(2, const {b});
    expect(held(), {a, b});
    // More photos are straightened: the run's pictures grow.
    runs.goesOn(1, const {a, c});
    expect(held(), {a, b, c});
    runs.ended(1);
    expect(held(), {b});
    runs.ended(2);
    expect(held(), isEmpty);
  });

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'de' : 'en';
    final l10n = lookupAppLocalizations(Locale(locale));

    testWidgets('the pickers answer with what was picked ($label, $locale)',
        (tester) async {
      await h.fillForViews(tester);
      await tester.runAsync(() => h.stageSets.save(StageSet(
            id: const StageSetId('garden'),
            title: 'Garden',
            screens: [
              StageScreen(base: const PaperScreenBase(), figures: [
                PlacedFigure(
                    figure: FigureRef(h.figures['Mia']!.id.value),
                    x: 0.5,
                    y: 0.8,
                    role: StageRole.actor,
                    makesSounds: true),
              ]),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          )));
      final pictures = <List<DrawingId>?>[];
      final stageSets = <StageSetId?>[];
      await h.pump(
          tester,
          size,
          Builder(
              builder: (context) => Column(children: [
                    TextButton(
                        key: const ValueKey('pickPictures'),
                        onPressed: () async =>
                            pictures.add(await pickPicturesForOneTap(context)),
                        child: const Text('pictures')),
                    TextButton(
                        key: const ValueKey('pickStageSet'),
                        onPressed: () async =>
                            stageSets.add(await pickStageSetForOneTap(context)),
                        child: const Text('stage set')),
                  ])),
          locale: locale);

      await h.tapKey(tester, 'pickPictures');
      expect(find.byKey(const ValueKey('oneTapPickPictures')), findsOneWidget);
      expect(saying(l10n.oneTapPickPicturesTitle(StageSetLimits.maxScreens)),
          findsOneWidget);
      await h.tapKey(tester, 'openDrawing-${h.sheet.id.value}');
      await h.tapKey(tester, 'openDrawing-${h.room.id.value}');
      await h.tapKey(tester, 'imagesStoryInOneTap');
      expect(find.byKey(const ValueKey('oneTapPickPictures')), findsNothing);
      expect(pictures, [
        [h.sheet.id, h.room.id]
      ]);
      // Back picks nothing.
      await h.tapKey(tester, 'pickPictures');
      await tester.tap(backMark());
      await h.settle(tester);
      expect(find.byKey(const ValueKey('oneTapPickPictures')), findsNothing);
      expect(pictures.last, isNull);

      await h.tapKey(tester, 'pickStageSet');
      expect(find.byKey(const ValueKey('oneTapPickStageSet')), findsOneWidget);
      expect(saying(l10n.oneTapPickStageSetTitle), findsOneWidget);
      await h.tapKey(tester, 'stageSet-garden');
      await h.tapKey(tester, 'stageSetsStoryInOneTap');
      expect(find.byKey(const ValueKey('oneTapPickStageSet')), findsNothing);
      expect(stageSets, const [StageSetId('garden')]);
      expect(tester.takeException(), isNull);
    });
  }
}
