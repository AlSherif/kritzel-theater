// SPDX-License-Identifier: AGPL-3.0-or-later

// "What next?" at the end of a scan (plan item-pages-and-links): what was made, as links to
// the things' pages, and what to do next.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/drawings/scanning/presentation/what_next_screen.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../library_tabs/library_tab_harness.dart';

void main() {
  final h = LibraryTabHarness.install();

  /// Opens "What next?" for the harness's room from a page, at [size].
  Future<void> open(WidgetTester tester, Size size,
      {String locale = 'en',
      double textScale = 1,
      MakeStageSetDrafts? onMakeStageSet,
      ItemLinks? links}) async {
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
                            onMakeStageSet: onMakeStageSet))),
                child: const Text('start'))),
        locale: locale,
        textScale: textScale,
        extra: [
          if (links != null) drawingsItemLinksProvider.overrideWithValue(links),
        ]);
    await h.tapKey(tester, 'start');
  }

  for (final (size, label) in librarySizes) {
    for (final locale in ['en', 'de']) {
      testWidgets(
          'shows the figures and the picture as links and what to do next '
          '($label, $locale)', (tester) async {
        await h.fill(tester);
        final l10n = lookupAppLocalizations(Locale(locale));
        final opened = <ResourceRef>[];
        final made = <List<DrawingId>>[];
        await open(tester, size,
            locale: locale,
            onMakeStageSet: (context, drawings, {required onePerPhoto}) =>
                made.add(drawings),
            links: ItemLinks(
                open: (_, item) async => opened.add(item),
                preview: (item, {size = 72}) => const SizedBox.shrink()));
        expect(find.byKey(const ValueKey('scanWhatNext')), findsOneWidget);
        final figures = (await tester
            .runAsync(() => h.library.figures(drawing: h.room.id)))!;
        expect(find.text(l10n.whatNextFigures(figures.length)), findsOneWidget);
        final mia = h.figures['Mia']!.id.value;
        final tile = find.byKey(ValueKey('whatNextFigure-$mia'));
        expect(tester.getSize(tile).shortestSide, greaterThanOrEqualTo(48));

        await h.tapKey(tester, 'whatNextFigure-$mia');
        await h.tapKey(tester, 'whatNextPicture-${h.room.id.value}');
        expect(opened, [
          ResourceRef(ResourceKind.figure, mia),
          ResourceRef(ResourceKind.drawing, h.room.id.value),
        ]);

        await h.tapKey(tester, 'whatNextMakeStageSet');
        expect(made, [
          [h.room.id]
        ]);
        for (final key in ['whatNextScanMore', 'whatNextDone']) {
          expect(tester.getSize(find.byKey(ValueKey(key))).height,
              greaterThanOrEqualTo(48));
        }
        await h.tapKey(tester, 'whatNextDone');
        expect(find.byKey(const ValueKey('scanWhatNext')), findsNothing);
        expect(find.byKey(const ValueKey('start')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'fits at text scale 2.0 on a phone; without the app\'s doors the things '
      'only show and no stage set is offered', (tester) async {
    await h.fill(tester);
    await open(tester, const Size(390, 844), textScale: 2);
    expect(find.byKey(const ValueKey('whatNextMakeStageSet')), findsNothing);
    final mia = h.figures['Mia']!.id.value;
    expect(find.byKey(ValueKey('whatNextFigure-$mia')), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('whatNextDone')), 200,
        scrollable: find.byType(Scrollable).last);
    await h.settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Scan more" starts another scan in its place', (tester) async {
    await h.fill(tester);
    await open(tester, const Size(390, 844));
    await h.tapKey(tester, 'whatNextScanMore');
    expect(find.byKey(const ValueKey('scanWhatNext')), findsNothing);
    expect(find.byType(ScanScreen), findsOneWidget);
  });
}
