// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/look_app.dart';

/// The parts of a page behind the parent gate (plan design-settings-theater, T1): the list
/// row, the section and the parents' page.
void main() {
  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    for (final preset in testPresets) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets(
            'rows and sections fit, with long German words ($label, $preset, '
            'text scale $scale)', (tester) async {
          setGoldenView(tester, size, pixelRatio: 1);
          var opened = 0, switched = 0;
          await tester.pumpWidget(scopedLookApp(
            preset: preset,
            locale: const Locale('de'),
            textScale: scale,
            disableAnimations: true,
            home: ParentPage(
              title: 'Einstellungen',
              screenId: 'pagePartsTest',
              scrollKey: const ValueKey('scroll'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  PaperRow(
                    key: const ValueKey('row'),
                    icon: KIcons.volume,
                    title: 'Ton und Sprache',
                    hint: 'Stimmen, Tempo, Sprechen statt Tippen, '
                        'gesprochene Hinweise',
                    onTap: () => opened++,
                  ),
                  PaperRow(
                    key: const ValueKey('plain'),
                    title: 'Geschwindigkeitsbegrenzungseinstellung',
                    trailing: Switch(
                        key: const ValueKey('switch'),
                        value: false,
                        onChanged: (_) => switched++),
                  ),
                  const PaperSection(
                    key: ValueKey('section'),
                    icon: KIcons.privacy,
                    title: 'Datenschutzerklärung und Einwilligung',
                    children: [
                      Text('Nichts wird gesendet, bevor du zugestimmt hast.'),
                    ],
                  ),
                ],
              ),
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // the page is the parents' area: its look, whatever the family chose
          final inPage = tester.element(find.byKey(const ValueKey('row')));
          expect(KritzelThemeScope.of(inPage).preset.id, PresetId.grown);
          expect(saying('Einstellungen'), findsOneWidget);

          final row = tester.getRect(find.byKey(const ValueKey('row')));
          expect(row.height, greaterThanOrEqualTo(72));
          expect(row.left, greaterThanOrEqualTo(0));
          expect(row.right, lessThanOrEqualTo(size.width));
          expect(row.width, lessThanOrEqualTo(720));
          // a row that opens something shows the chevron and takes the tap anywhere
          expect(
              find.descendant(
                  of: find.byKey(const ValueKey('row')),
                  matching: drawnIcon(KIcons.chevron)),
              findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('row')));
          expect(opened, 1);
          // a row with its own end has no chevron and leaves the tap to it
          expect(
              find.descendant(
                  of: find.byKey(const ValueKey('plain')),
                  matching: drawnIcon(KIcons.chevron)),
              findsNothing);
          await tester.ensureVisible(find.byKey(const ValueKey('switch')));
          await tester.tap(find.byKey(const ValueKey('switch')));
          expect(switched, 1);
          await tester.ensureVisible(find.byKey(const ValueKey('section')));
          expect(
              find.descendant(
                  of: find.byKey(const ValueKey('section')),
                  matching: find.text('Datenschutzerklärung und Einwilligung')),
              findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('a page has the back mark of the look and its heading\'s actions',
      (tester) async {
    setGoldenView(tester, const Size(390, 844), pixelRatio: 1);
    await tester.pumpWidget(scopedLookApp(
      disableAnimations: true,
      home: Builder(
        builder: (context) => Center(
          child: KritzelButton(
            key: const ValueKey('open'),
            label: 'open',
            onPressed: () =>
                Navigator.of(context).push(themedRoute<void>((_) => ParentPage(
                      title: 'About',
                      screenId: 'pagePartsBack',
                      actions: [
                        IconAction(
                            key: const ValueKey('more'),
                            icon: KIcons.more,
                            label: 'More',
                            onPressed: () {}),
                      ],
                      child: const Text('Words'),
                    ))),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('more')), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    expect(find.text('Words'), findsNothing);
  });
}
