// SPDX-License-Identifier: AGPL-3.0-or-later

// The parent gate's dialog fits on every screen (plan exploration-fixes, U23): the hold circle
// is never clipped, at least 96 px, its label inside. A hold survives the device turning (the
// circle moves from beside the texts to below them).

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(667, 375), 'small phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// An app with a button that opens the gate; [onResult] gets its answer.
Widget _app(void Function(bool confirmed) onResult) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => onResult(await confirmByParent(context,
                  action: 'Delete this drawing?')),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets(
      'a hold goes on while the phone turns from landscape to portrait '
      '(the circle moves below the texts)', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bool? confirmed;
    await tester.pumpWidget(_app((answer) => confirmed = answer));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final hold = find.byKey(const ValueKey('parentGateHold'));
    final gesture = await tester.startGesture(tester.getCenter(hold));
    await tester.pump();
    await tester.pump(parentGateHold ~/ 2);
    // The theater gives the orientation back: the device turns while the button is held.
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(hold, findsOneWidget);
    await tester.pump(parentGateHold ~/ 2 + const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in _sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'the hold circle fits whole, label inside '
          '($label, ${locale.languageCode})', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        bool? confirmed;
        await tester.pumpWidget(MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () async => confirmed = await confirmByParent(
                      context,
                      action: 'Delete this drawing?'),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final hold = find.byKey(const ValueKey('parentGateHold'));
        final circle = tester.getRect(hold);
        expect(circle.width, greaterThanOrEqualTo(96));
        // Inside the dialog and the screen, nothing to scroll.
        final dialog = tester.getRect(find.byType(Dialog));
        expect(dialog.contains(circle.topLeft), isTrue);
        expect(
            dialog.contains(circle.bottomRight - const Offset(1, 1)), isTrue);
        expect(circle.bottom, lessThanOrEqualTo(size.height));
        final scroll = tester.state<ScrollableState>(find.descendant(
            of: find.byKey(const ValueKey('parentGate')),
            matching: find.byType(Scrollable)));
        expect(scroll.position.maxScrollExtent, 0, reason: 'not clipped');
        // The label inside the inner circle.
        final text = tester.getRect(find.descendant(
            of: hold,
            matching:
                find.text(lookupAppLocalizations(locale).parentGateHold)));
        expect(circle.deflate(14).contains(text.center), isTrue);
        expect(text.width, lessThanOrEqualTo(circle.width - 28));
        expect(tester.takeException(), isNull);

        // Held long enough: confirmed.
        final gesture = await tester.startGesture(circle.center);
        await tester.pump();
        await tester.pump(parentGateHold + const Duration(milliseconds: 100));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(confirmed, isTrue);
      });
    }
  }
}
