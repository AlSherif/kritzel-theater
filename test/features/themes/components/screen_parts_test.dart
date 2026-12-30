// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/components/presentation/parts.dart'
    show Pressable;
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// What a converted screen is built from (plan design-home-library): the whole screen, the
/// card, the action shown as its icon alone and a thing in a row of links.
void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget child,
      {String preset = 'kids',
      double textScale = 1,
      Locale locale = const Locale('en')}) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, size, pixelRatio: 1);
    await tester.pumpWidget(lookTestApp(media,
        preset: preset,
        textScale: textScale,
        locale: locale,
        disableAnimations: true,
        fill: true,
        child: child));
    await tester.pump();
  }

  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    for (final preset in testPresets) {
      testWidgets(
          'a screen has its heading, its actions and its body, at text scale 2 '
          '($label, $preset)', (tester) async {
        var pressed = 0;
        await pump(
            tester,
            size,
            PaperScreen(
              title: 'Bilder aus dem Kindergarten',
              screenId: 'test',
              actions: [
                IconAction(
                    key: const ValueKey('more'),
                    icon: KIcons.more,
                    label: 'Mehr',
                    onPressed: () => pressed++),
              ],
              body: ListView(children: [
                PaperCard(
                    key: const ValueKey('card'),
                    onTap: () {},
                    child: const Padding(
                        padding: EdgeInsets.all(12), child: Text('Mia'))),
                Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                        width: 120,
                        height: 120,
                        child: LinkTile(
                            key: const ValueKey('link'),
                            title: 'Am See',
                            placeholder:
                                const DrawnIcon(KIcons.stageSets, size: 40),
                            onOpen: () {}))),
              ]),
            ),
            preset: preset,
            textScale: 2,
            locale: const Locale('de'));
        expect(tester.takeException(), isNull);
        expect(
            find.bySemanticsLabel('Bilder aus dem Kindergarten'), findsWidgets);
        final more = tester.getSize(find.byKey(const ValueKey('more')));
        expect(more.width, greaterThanOrEqualTo(48));
        expect(more.height, greaterThanOrEqualTo(48));
        expect(tester.getSize(find.byKey(const ValueKey('link'))).height,
            greaterThanOrEqualTo(48));
        await tester.tap(find.byKey(const ValueKey('more')));
        expect(pressed, 1);
        // The body lies under the heading, inside the screen.
        final card = tester.getRect(find.byKey(const ValueKey('card')));
        expect(card.top, greaterThan(0));
        expect(card.right, lessThanOrEqualTo(size.width));
      });
    }
  }

  testWidgets('an icon action says its label and can be switched off',
      (tester) async {
    await pump(
        tester,
        const Size(390, 844),
        const Center(
            child: IconAction(
                key: ValueKey('delete'),
                icon: KIcons.delete,
                label: 'Delete “Mia”',
                onPressed: null)));
    expect(actionSaying('Delete “Mia”'), findsOneWidget);
    expect(find.bySemanticsLabel('Delete “Mia”'), findsOneWidget);
    expect(tester.widget<Pressable>(actionSaying('Delete “Mia”')).onPressed,
        isNull);
    expect(drawnIcon(KIcons.delete), findsOneWidget);
  });

  testWidgets('a card is tapped, pressed long and marked when chosen',
      (tester) async {
    var taps = 0, longs = 0;
    await pump(
        tester,
        const Size(390, 844),
        Center(
            child: SizedBox(
                width: 200,
                height: 120,
                child: PaperCard(
                    key: const ValueKey('card'),
                    selected: true,
                    onTap: () => taps++,
                    onLongPress: () => longs++,
                    child: const Center(child: Text('Mia'))))));
    await tester.tap(find.byKey(const ValueKey('card')));
    await tester.longPress(find.byKey(const ValueKey('card')));
    await tester.pump();
    expect(taps, 1);
    expect(longs, 1);
    final handle = tester.ensureSemantics();
    expect(tester.getSemantics(find.byKey(const ValueKey('card'))),
        isSemantics(isSelected: true, isButton: true));
    handle.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a link without a way to open it is no button', (tester) async {
    await pump(
        tester,
        const Size(390, 844),
        const Center(
            child: SizedBox(
                width: 120,
                height: 120,
                child: LinkTile(key: ValueKey('link'), title: 'Dragon trip'))));
    expect(find.text('Dragon trip'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('link')),
            matching: find.byType(Pressable)),
        findsNothing);
  });

  testWidgets('a card is one stop for the screen reader', (tester) async {
    await pump(
        tester,
        const Size(390, 844),
        Center(
            child: SizedBox(
                width: 200,
                height: 120,
                child: PaperCard(
                    key: const ValueKey('card'),
                    onTap: () {},
                    onLongPress: () {},
                    child: const Center(child: Text('Mia'))))));
    final handle = tester.ensureSemantics();
    var taps = 0;
    void count(SemanticsNode node) {
      if (node.getSemanticsData().hasAction(SemanticsAction.tap)) taps++;
      node.visitChildren((child) {
        count(child);
        return true;
      });
    }

    count(tester.getSemantics(find.byKey(const ValueKey('card'))));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('a drawn icon keeps its size in a place that is larger',
      (tester) async {
    await pump(
        tester,
        const Size(390, 844),
        const Center(
            child: SizedBox(
                width: 48,
                height: 48,
                child: DrawnIcon(KIcons.search, size: 24))));
    expect(tester.getSize(find.byType(SizedOverflowBox)), const Size(24, 24));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cut-out whose picture can\'t be read shows its placeholder',
      (tester) async {
    await pump(
        tester,
        const Size(390, 844),
        Center(
            child: SizedBox(
                width: 120,
                height: 120,
                child: CutOutFrame(
                    image: MemoryImage(Uint8List.fromList(const [1, 2, 3])),
                    cacheKey: 'broken',
                    placeholder: const Text('gone')))));
    for (var i = 0; i < 5 && find.text('gone').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.text('gone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
