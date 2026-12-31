// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/about_screen.dart';
import 'package:kritzel_theater/app/licences_screen.dart';
import 'package:kritzel_theater/app/app_language.dart';
import 'package:kritzel_theater/app/settings_screen.dart';
import 'package:kritzel_theater/app/sound_and_speech_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_connection.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/stories/stories.dart'
    show AiWishesScreen;
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show PaperRow;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/finding.dart';
import '../support/look_app.dart';

class _Disconnected extends AiConnectionNotifier {
  @override
  Future<AiConnectionState> build() async => const AiDisconnected();
}

/// The settings hub opens the stage, the voice and the AI settings.
void main() {
  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'the hub opens the stage, voice and AI settings (${locale.languageCode}, $label)',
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
          overrides: [
            ...lookOverrides(),
            aiConnectionProvider.overrideWith(_Disconnected.new)
          ],
          child: withLook(MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsScreen(),
          )),
        ));
        await tester.pumpAndSettle();
        expect(saying(l10n.settings), findsOneWidget);
        for (final key in [
          'settingsStage',
          'settingsSoundAndSpeech',
          'settingsAi'
        ]) {
          expect(tester.getSize(find.byKey(ValueKey(key))).height,
              greaterThanOrEqualTo(72));
        }

        expect(saying(l10n.settingsStage), findsOneWidget);
        expect(saying(l10n.settingsSoundAndSpeech), findsOneWidget);
        // The language row comes first, then Stage and Sound and speech, the licences last.
        double top(String key) =>
            tester.getTopLeft(find.byKey(ValueKey(key))).dy;
        expect(top('settingsLanguage'), lessThan(top('settingsStage')));
        expect(top('settingsStage'), lessThan(top('settingsSoundAndSpeech')));
        expect(top('settingsSoundAndSpeech'), lessThan(top('settingsAi')));
        expect(top('settingsAi'), lessThan(top('settingsAiWishes')));
        // Without KRITZEL_DEV (as `flutter test` runs) the hub has no developer entry.
        expect(find.byKey(const ValueKey('settingsDeveloper')), findsNothing);
        await tester
            .ensureVisible(find.byKey(const ValueKey('settingsAiWishes')));
        await tester.tap(find.byKey(const ValueKey('settingsAiWishes')));
        await tester.pumpAndSettle();
        expect(find.byType(AiWishesScreen), findsOneWidget);
        expect(saying(l10n.aiWishesEmpty), findsOneWidget);
        await tester.tap(backMark());
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('settingsAi')));
        await tester.tap(find.byKey(const ValueKey('settingsAi')));
        await tester.pumpAndSettle();
        expect(find.byType(AiSettingsScreen), findsOneWidget);
        expect(saying(l10n.aiNotConnected), findsOneWidget);
        await tester.tap(backMark());
        await tester.pumpAndSettle();
        expect(find.byType(AiSettingsScreen), findsNothing);

        await tester.ensureVisible(find.byKey(const ValueKey('settingsStage')));
        await tester.tap(find.byKey(const ValueKey('settingsStage')));
        // The stage preview runs continuously: pump frames instead of settling.
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(StageSettingsScreen), findsOneWidget);
        expect(find.byType(SoundAndSpeechScreen), findsNothing);
        await tester.tap(backMark());
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(StageSettingsScreen), findsNothing);

        await tester.ensureVisible(
            find.byKey(const ValueKey('settingsSoundAndSpeech')));
        await tester.tap(find.byKey(const ValueKey('settingsSoundAndSpeech')));
        await tester.pumpAndSettle();
        expect(find.byType(SoundAndSpeechScreen), findsOneWidget);
        expect(find.byType(StageSettingsScreen), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('app language', () {
    Widget app(List<Override> overrides) => ProviderScope(
          overrides: [
            ...lookOverrides(),
            aiConnectionProvider.overrideWith(_Disconnected.new),
            ...overrides,
          ],
          child: Consumer(
            builder: (context, ref, _) => withLook(MaterialApp(
              locale: ref.watch(appLanguageProvider).locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const SettingsScreen(),
            )),
          ),
        );

    for (final (size, label) in const [
      (Size(390, 844), 'phone portrait'),
      (Size(844, 390), 'phone landscape'),
      (Size(820, 1180), 'tablet portrait'),
      (Size(1366, 1024), 'tablet landscape'),
    ]) {
      testWidgets('switches the app at once and keeps it ($label)',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.localesTestValue = const [Locale('en')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(app(const []));
        await tester.pumpAndSettle();
        final en = lookupAppLocalizations(const Locale('en'));
        final de = lookupAppLocalizations(const Locale('de'));
        expect(saying(en.settings), findsOneWidget);
        final german = find.byKey(const ValueKey('appLanguage-de'));
        expect(tester.getSize(find.byKey(const ValueKey('appLanguage'))).height,
            greaterThanOrEqualTo(48));

        await tester.tap(german);
        await tester.pumpAndSettle();
        expect(saying(de.settings), findsOneWidget);
        expect(saying(de.settingsLanguage), findsOneWidget);

        // A restart reads the saved choice before the first frame.
        final saved = await AppLanguageStore().read();
        expect(saved, AppLanguage.de);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
            app([initialAppLanguageProvider.overrideWithValue(saved)]));
        await tester.pumpAndSettle();
        expect(saying(de.settings), findsOneWidget);

        // "Device" follows the device again.
        await tester.tap(find.byKey(const ValueKey('appLanguage-device')));
        await tester.pumpAndSettle();
        expect(saying(en.settings), findsOneWidget);
        expect(await AppLanguageStore().read(), AppLanguage.device);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'About and legal comes last and opens the about page with the licences',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(const []));
      await tester.pumpAndSettle();
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      await tester.ensureVisible(find.byKey(const ValueKey('settingsAbout')));
      expect(top('settingsAiWishes'), lessThan(top('settingsAbout')));
      expect(find.byKey(const ValueKey('settingsLicences')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settingsAbout')));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      LicenseRegistry.addLicense(() => Stream.value(
          const LicenseEntryWithLineBreaks(
              ['made_up_package'], 'Made-up terms')));
      addTearDown(LicenseRegistry.reset);
      await tester
          .ensureVisible(find.byKey(const ValueKey('settingsLicences')));
      await tester.tap(find.byKey(const ValueKey('settingsLicences')));
      await tester.pumpAndSettle();
      // The licences page in the parents' area's look: the registry's packages, each
      // opening its texts.
      expect(find.byType(LicencesScreen), findsOneWidget);
      expect(find.byType(LicensePage), findsNothing);
      expect(
          saying(lookupAppLocalizations(const Locale('en')).settingsLicences),
          findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(PaperRow), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('licence-made_up_package')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('licenceTexts')), findsOneWidget);
      expect(saying('Made-up terms'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
