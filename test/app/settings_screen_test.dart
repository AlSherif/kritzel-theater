// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Disconnected extends AiConnectionNotifier {
  @override
  Future<AiConnectionState> build() async => const AiDisconnected();
}

/// The settings hub opens the theater and the AI settings.
void main() {
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'the hub opens both settings (${locale.languageCode}, $label)',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        const tts = MethodChannel('flutter_tts');
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(tts, (_) async => null);
        addTearDown(() => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(tts, null));
        final l10n = lookupAppLocalizations(locale);

        await tester.pumpWidget(ProviderScope(
          overrides: [aiConnectionProvider.overrideWith(_Disconnected.new)],
          child: MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text(l10n.settings), findsOneWidget);
        for (final key in ['settingsTheater', 'settingsAi']) {
          expect(tester.getSize(find.byKey(ValueKey(key))).height,
              greaterThanOrEqualTo(72));
        }

        await tester.tap(find.byKey(const ValueKey('settingsAi')));
        await tester.pumpAndSettle();
        expect(find.byType(AiSettingsScreen), findsOneWidget);
        expect(find.text(l10n.aiNotConnected), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AiSettingsScreen), findsNothing);

        await tester.tap(find.byKey(const ValueKey('settingsTheater')));
        // The stage preview runs continuously: pump frames instead of settling.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(VoiceSettingsScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
