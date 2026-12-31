// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/editor/paper_preset.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/stage_set_path.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../drawings/library_tabs/library_tab_harness.dart';

/// The way sheet (plan design-stories-editor, usability U12): what repeats is shown before
/// it is chosen and nothing is preselected; the chosen tile is previewed three times side by
/// side; how long it scrolls is a picture, not a number alone.
void main() {
  final h = LibraryTabHarness.install();

  Future<List<ScreenWay>> open(WidgetTester tester, Size size,
      {ScreenWay? way, String? locale, double textScale = 1}) async {
    await h.fill(tester);
    final changes = <ScreenWay>[];
    await h.pump(
        tester,
        size,
        locale: locale,
        textScale: textScale,
        Builder(
            builder: (context) => Center(
                  child: KritzelButton(
                      key: const ValueKey('openWay'),
                      label: 'Way',
                      onPressed: () => showWaySheet(context,
                          way: way ?? ScreenWay(toward: ScreenDirection.right),
                          figures: h.figures.values.toList(),
                          onChanged: changes.add)),
                )));
    await h.tapKey(tester, 'openWay');
    expect(find.byKey(const ValueKey('waySheet')), findsOneWidget);
    return changes;
  }

  bool on(WidgetTester tester) => tester
      .widget<SwitchListTile>(find.byKey(const ValueKey('wayTile')))
      .value;

  testWidgets(
      'switching the repeating tile on shows the choices and chooses nothing',
      (tester) async {
    final changes = await open(tester, const Size(390, 844));
    expect(on(tester), isFalse);
    expect(find.byKey(const ValueKey('wayTileFigures')), findsNothing);

    await h.tapKey(tester, 'wayTile');
    expect(on(tester), isTrue);
    // the choices are there, none is the chosen one, and the way is as it was
    expect(find.byKey(const ValueKey('wayTileFigures')), findsOneWidget);
    expect(changes, isEmpty, reason: 'nothing is preselected');
    for (final chip in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip))) {
      expect(chip.selected, isFalse);
    }
    for (final tile in tester.widgetList<DrawnTile>(find.descendant(
        of: find.byKey(const ValueKey('wayTileFigures')),
        matching: find.byType(DrawnTile)))) {
      expect(tile.selected, isFalse);
    }
    // no preview and no length before something is chosen
    expect(find.byKey(const ValueKey('wayPreview')), findsNothing);
    expect(find.byKey(const ValueKey('wayScreensMore')), findsNothing);

    // switched off again without a choice: still nothing changed
    await h.tapKey(tester, 'wayTile');
    expect(on(tester), isFalse);
    expect(changes, isEmpty);
    expect(find.byKey(const ValueKey('wayTileFigures')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the chosen tile is previewed three times side by side, and its '
      'length is a row of frames', (tester) async {
    final changes = await open(tester, const Size(390, 844));
    final house = h.figures['House']!.id.value;
    await h.tapKey(tester, 'wayTile');
    await h.tapKey(tester, 'wayTileFigure-$house');
    expect((changes.single.loop.single as PlateScreenBase).plate.id, house);
    expect(changes.single.loopScreens, 1);

    // the preview: the same tile three times, equally wide, left to right
    expect(WayTilePreview.repeats, 3);
    final tiles = [
      for (var i = 0; i < WayTilePreview.repeats; i++)
        tester.getRect(find.byKey(ValueKey('wayPreviewTile-$i'))),
    ];
    expect(find.byKey(const ValueKey('wayPreviewTile-3')), findsNothing);
    for (var i = 1; i < tiles.length; i++) {
      expect(tiles[i].left, moreOrLessEquals(tiles[i - 1].right, epsilon: 1));
      expect(tiles[i].width, moreOrLessEquals(tiles[0].width, epsilon: 1));
      expect(tiles[i].top, tiles[0].top);
    }
    final preview = tester.getRect(find.byKey(const ValueKey('wayPreview')));
    expect(preview.width / preview.height,
        moreOrLessEquals(3 * 16 / 9, epsilon: 0.05));

    // the length: one frame per scene, with its words
    Finder frames() => find.descendant(
        of: find.byKey(const ValueKey('wayLengthFrames')),
        matching: find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('wayLengthFrame-')));
    expect(frames(), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('wayScreens'))).data,
        'For 1 scene');
    await h.tapKey(tester, 'wayScreensMore');
    await h.tapKey(tester, 'wayScreensMore');
    expect(frames(), findsNWidgets(3));
    expect(tester.widget<Text>(find.byKey(const ValueKey('wayScreens'))).data,
        'For 3 scenes');
    expect(changes.last.loopScreens, 3);
    await h.tapKey(tester, 'wayScreensLess');
    expect(frames(), findsNWidgets(2));

    // a paper tile previews too
    await h.tapKey(tester, 'wayTilePaper-${PaperPreset.values.first.name}');
    expect(changes.last.loop.single, isA<PaperScreenBase>());
    expect(find.byKey(const ValueKey('wayPreviewTile-2')), findsOneWidget);

    // switched off: the way has no tile any more
    await h.tapKey(tester, 'wayTile');
    expect(changes.last.loop, isEmpty);
    expect(find.byKey(const ValueKey('wayPreview')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in librarySizes) {
    for (final (locale, scale) in const [('en', 1.0), ('de', 2.0)]) {
      testWidgets(
          'a way with a tile fits: every action reachable and big enough '
          '($label, $locale, text $scale)', (tester) async {
        await open(tester, size, locale: locale, textScale: scale);
        await h.tapKey(tester, 'wayTile');
        await h.tapKey(tester, 'wayTileFigure-${h.figures['House']!.id.value}');
        expect(tester.takeException(), isNull);
        for (final key in [
          'wayToward-right',
          'wayTile',
          'wayScreensLess',
          'wayScreensMore',
          'wayDone',
        ]) {
          final finder = find.byKey(ValueKey(key));
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          final rect = tester.getRect(finder);
          expect(rect.height, greaterThanOrEqualTo(48), reason: key);
          expect(rect.width, greaterThanOrEqualTo(48), reason: key);
          expect(rect.left, greaterThanOrEqualTo(0), reason: key);
          expect(rect.right, lessThanOrEqualTo(size.width), reason: key);
          expect(rect.top, greaterThanOrEqualTo(0), reason: key);
          expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
        }
        // the sheet's own close mark stays in reach whatever is scrolled
        final close =
            tester.getRect(find.byKey(const ValueKey('waySheetClose')));
        expect(close.top, greaterThanOrEqualTo(0));
        expect(close.bottom, lessThanOrEqualTo(size.height));
        expect(tester.takeException(), isNull);
        await h.tapKey(tester, 'wayDone');
        expect(find.byKey(const ValueKey('waySheet')), findsNothing);
      });
    }
  }
}
