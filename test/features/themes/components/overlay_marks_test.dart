// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// What lies over a family's picture and what a step's screen adds (plan design-scan): the
/// overlay colours, the marks, the paper note and the heading's roomy actions.
void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget child,
      {String preset = 'kids', double textScale = 1}) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, size, pixelRatio: 1);
    await tester.pumpWidget(lookTestApp(media,
        preset: preset,
        textScale: textScale,
        disableAnimations: true,
        fill: true,
        child: child));
    await tester.pump();
  }

  for (final preset in testPresets) {
    testWidgets(
        'the overlay colours are two of the preset\'s own, told apart, each '
        'over an under-stroke it stands out from ($preset)', (tester) async {
      late OverlayColours colours;
      late LookPreset look;
      await pump(tester, const Size(390, 844), Builder(builder: (context) {
        colours = overlayColoursOf(context);
        look = KritzelThemeScope.of(context).preset;
        return const SizedBox();
      }), preset: preset);
      final own = {...look.palette, look.ink};
      expect(own, contains(colours.first));
      expect(own, contains(colours.second));
      if (own.length > 1) expect(colours.second, isNot(colours.first));
      expect(colours.colour(0), colours.first);
      expect(colours.colour(1), colours.second);
      expect(colours.colour(2), colours.first);
      // A light colour lies on near-black, every other on white; either way the two are
      // told apart (2.5 : 1 or more: a line and its rim, not text).
      for (final colour in [colours.first, colours.second]) {
        final under = OverlayColours.underOf(colour);
        expect(
            under, relativeLuminance(colour) > 0.36 ? 0xFF16161C : 0xFFFFFFFF);
        expect(contrastRatio(colour, under), greaterThanOrEqualTo(2.5),
            reason: '${colour.toRadixString(16)} over '
                '${under.toRadixString(16)}');
      }
    });
  }

  testWidgets('a mark takes no taps and is silent unless it has a label',
      (tester) async {
    var taps = 0;
    await pump(
        tester,
        const Size(390, 844),
        Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(
              width: 200,
              height: 200,
              child: Stack(children: [
                Positioned(
                    left: 10,
                    top: 10,
                    child: OverlayMark.icon(KIcons.figureCut,
                        key: ValueKey('silent'))),
                Positioned(
                    left: 100,
                    top: 10,
                    child: OverlayMark.path(OverlayMark.ring,
                        key: ValueKey('named'),
                        size: 56,
                        second: true,
                        semanticLabel: 'Found by the AI')),
              ]),
            ),
          ),
        ));
    expect(tester.getSize(find.byKey(const ValueKey('silent'))),
        const Size(32, 32));
    expect(tester.getSize(find.byKey(const ValueKey('named'))),
        const Size(56, 56));
    // The tap goes through the mark to what lies under it.
    await tester.tap(find.byKey(const ValueKey('silent')), warnIfMissed: false);
    await tester.tap(find.byKey(const ValueKey('named')), warnIfMissed: false);
    expect(taps, 2);
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Found by the AI'), findsOneWidget);
    handle.dispose();
    expect(tester.takeException(), isNull);
  });

  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    testWidgets(
        'a screen\'s note stands under the heading, and its roomy actions '
        'beside the heading only where there is room ($label, text scale 2)',
        (tester) async {
      await pump(
          tester,
          size,
          PaperScreen(
            title: 'Bild 1 von 2',
            screenId: 'test',
            note: 'Zieh die Punkte auf die Ecken des Papiers.',
            actions: [
              IconAction(
                  key: const ValueKey('more'),
                  icon: KIcons.more,
                  label: 'Mehr',
                  onPressed: () {}),
            ],
            roomyActions: [
              KritzelButton(
                  key: const ValueKey('save'),
                  label: 'Speichern',
                  onPressed: () {}),
            ],
            body: const ColoredBox(
                key: ValueKey('body'), color: Color(0xFFFFFFFF)),
          ),
          textScale: 2);
      expect(tester.takeException(), isNull);
      final heading = tester.getRect(find.byType(ScreenHeading));
      final note = tester.getRect(find.byKey(const ValueKey('screenNote')));
      final save = tester.getRect(find.byKey(const ValueKey('save')));
      final body = tester.getRect(find.byKey(const ValueKey('body')));
      // The note lies in the screen's flow: under the heading, over nothing.
      expect(note.top, greaterThanOrEqualTo(heading.bottom - 0.5));
      expect(body.top, greaterThanOrEqualTo(note.bottom - 0.5));
      expect(note.left, greaterThanOrEqualTo(0));
      expect(note.right, lessThanOrEqualTo(size.width));
      final beside =
          find.byKey(const ValueKey('screenRoomyActions')).evaluate().isEmpty;
      // A phone held upright has no room beside its title.
      expect(beside, size.width >= 600, reason: '$size');
      if (beside) {
        expect(save.center.dy, inInclusiveRange(heading.top, heading.bottom));
      } else {
        expect(save.top, greaterThanOrEqualTo(heading.bottom - 0.5));
        expect(save.bottom, lessThanOrEqualTo(note.top + 0.5));
      }
      expect(save.height, greaterThanOrEqualTo(48));
      expect(save.right, lessThanOrEqualTo(size.width));
    });
  }
}
