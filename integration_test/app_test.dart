// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';

/// Start screen flow on a real device (iOS simulator, Android emulator), in English and German.
/// Runs in CI through `flutter drive` with `test_driver/integration_test.dart`, which saves the
/// screenshots (`start-<locale>.png`).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  Future<void> takeScreenshot(WidgetTester tester, String name) async {
    // Android can only capture the Flutter surface after converting it to an image. The binding
    // reverts that at the end of every test, so convert in each test (a no-op on iOS).
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot(name);
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'start screen shows title and tagline in ${locale.languageCode}',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await pumpKritzelApp(tester);
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(locale);
      // The app's name is written (the look's heading): found by what it says.
      expect(saying(l10n.appTitle), findsOneWidget);
      expect(find.text(l10n.homeTagline), findsOneWidget);
      // A new install has no draft and no picture of the family's: no "Carry on" (plan
      // made-together; with a draft: made_together_test).
      expect(find.byKey(const ValueKey('homeCarryOn')), findsNothing);
      await takeScreenshot(tester, 'start-${locale.languageCode}');
      await librariesOpened(tester);
    });
  }
}
