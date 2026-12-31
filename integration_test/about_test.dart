// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/about_screen.dart';
import 'package:kritzel_theater/app/licences_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'support/parent_gate.dart';
import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/look_finders.dart';

/// "About and legal" on a real device (plan privacy-and-store-texts, T2), in English: from the
/// start screen through the parent gate and the settings hub to the about page, which shows the
/// Impressum from the bundled asset (its placeholders until the owner fills them), the privacy
/// summary with Kritzel AI's line and the allowance terms (the device tests run the store build),
/// help and the source code; the licences page opens from there. No link is tapped: they leave
/// the app. Screenshot `about-en`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  testWidgets('the settings hub opens About and legal with the licences',
      (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = lookupAppLocalizations(locale);

    Future<void> waitFor(String what, Finder finder,
        {Duration limit = const Duration(seconds: 20)}) async {
      final clock = Stopwatch()..start();
      while (finder.evaluate().isEmpty) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    // Android can only capture the Flutter surface after converting it to an image (a no-op on iOS).
    await binding.convertFlutterSurfaceToImage();
    await pumpKritzelApp(tester);
    await waitFor('start screen', find.byKey(const ValueKey('settings')),
        limit: const Duration(minutes: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    await passParentGate(tester);
    await waitFor('settings hub', find.byKey(const ValueKey('settingsAbout')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('settingsAbout')));
    await tester.tap(find.byKey(const ValueKey('settingsAbout')));
    await waitFor('about page', find.byType(AboutScreen));
    await waitFor('imprint', find.byKey(const ValueKey('aboutImpressumText')));
    await tester.pumpAndSettle();

    final imprint = tester
        .widget<SelectableText>(
            find.byKey(const ValueKey('aboutImpressumText')))
        .data!;
    expect(imprint, contains('hello@kritzeltheater.app'));
    expect(imprint, contains(l10n.aboutCountryGermany));
    expect(shown(l10n.aboutPrivacyDevice), findsOneWidget);
    expect(shown(l10n.aboutPrivacyKritzelAi), findsOneWidget);
    for (final key in ['aboutTerms', 'aboutSupport', 'aboutSource']) {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    await binding.takeScreenshot('about-${locale.languageCode}');

    await tester.ensureVisible(find.byKey(const ValueKey('settingsLicences')));
    await tester.tap(find.byKey(const ValueKey('settingsLicences')));
    await waitFor('licence page', find.byType(LicencesScreen));
    await tester.pumpAndSettle();
    await goBack(tester);
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
    await goBack(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settingsAbout')), findsOneWidget);
  });
}
