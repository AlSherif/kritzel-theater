// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';

/// Start screen flow on a real device (iOS simulator, Android emulator), in English and German.
/// Runs in CI through `flutter drive` with `test_driver/integration_test.dart`, which saves the
/// screenshots (`start-<locale>.png`).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var surfaceConverted = false;

  Future<void> takeScreenshot(WidgetTester tester, String name) async {
    // Android renders into a platform surface that can't be captured until it's converted once.
    if (defaultTargetPlatform == TargetPlatform.android && !surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConverted = true;
      await tester.pumpAndSettle();
    }
    await binding.takeScreenshot(name);
  }

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets(
        'start screen shows title and tagline in ${locale.languageCode}',
        (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(const KritzelTheaterApp());
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(locale);
      expect(find.text(l10n.appTitle), findsOneWidget);
      expect(find.text(l10n.homeTagline), findsOneWidget);
      await takeScreenshot(tester, 'start-${locale.languageCode}');
    });
  }
}
