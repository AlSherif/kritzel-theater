// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester,
      {required Size size, Locale? locale}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (locale != null) {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    await tester.pumpWidget(const KritzelTheaterApp());
    await tester.pumpAndSettle();
  }

  testWidgets('start screen shows the app name on a phone', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    expect(find.text('Kritzel-Theater'), findsOneWidget);
    expect(find.text('Turn drawings into stories.'), findsOneWidget);
  });

  testWidgets('start screen works on a tablet in landscape', (tester) async {
    await pumpApp(tester, size: const Size(1366, 1024));
    expect(find.text('Kritzel-Theater'), findsOneWidget);
  });

  testWidgets('start screen is German for a German device', (tester) async {
    await pumpApp(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(find.text('Aus Bildern werden Geschichten.'), findsOneWidget);
  });
}
