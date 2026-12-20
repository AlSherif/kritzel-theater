// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_preferences.dart';
import 'package:kritzel_theater/features/audio/dictation/dictation.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_providers.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../voices/voice_fakes.dart';
import 'dictation_fakes.dart';

class _NoVoices implements VoiceCatalog {
  @override
  Future<List<VoiceOption>> voices() async => const [];
}

/// Answers the setting only when the test says so.
class _SlowPreferences extends DictationPreferences {
  final answer = Completer<bool>();

  @override
  Future<bool> allowDeviceService() => answer.future;
}

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpScreen(WidgetTester tester, FakeDictation dictation,
      {required Size size, Locale locale = const Locale('en')}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        voicePacksProvider.overrideWithValue(noVoicePacks),
        dictationProvider.overrideWithValue(dictation),
        dictationPreferencesProvider.overrideWithValue(DictationPreferences()),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: VoiceSettingsScreen(
          catalog: _NoVoices(),
          preferences: VoicePreferences(),
          preview: FakeVoice(CallLog()),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'the switch is off by default and saves at once on a $label, '
          '${locale.languageCode}', (tester) async {
        final dictation = FakeDictation(DictationAvailability.none)
          ..byLanguage['de-DE'] = DictationAvailability.onDevice
          ..byLanguage['en-US'] = DictationAvailability.deviceService;
        await pumpScreen(tester, dictation, size: size, locale: locale);
        final l10n = lookupAppLocalizations(locale);

        await tester.ensureVisible(key('dictationAllowDeviceService'));
        await tester.pumpAndSettle();
        final tile = key('dictationAllowDeviceService');
        expect(tester.widget<SwitchListTile>(tile).value, isFalse);
        expect(tester.getSize(tile).height, greaterThanOrEqualTo(72));
        expect(find.text(l10n.dictationAllowDeviceServiceHint), findsOneWidget);
        expect(
            find.text(
                l10n.dictationStatusOnDevice(l10n.dictationLanguageGerman)),
            findsOneWidget);
        expect(
            find.text(l10n
                .dictationStatusDeviceService(l10n.dictationLanguageEnglish)),
            findsOneWidget);

        // No gate of its own: the Voices settings sit behind the hub's gate.
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(key('parentGate'), findsNothing);
        expect(tester.widget<SwitchListTile>(tile).value, isTrue);
        expect(await DictationPreferences().allowDeviceService(), isTrue);

        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(await DictationPreferences().allowDeviceService(), isFalse);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('shows a saved choice and that nothing can listen',
      (tester) async {
    await DictationPreferences().setAllowDeviceService(true);
    await pumpScreen(tester, FakeDictation(DictationAvailability.none),
        size: const Size(390, 844));
    await tester.ensureVisible(key('dictationAllowDeviceService'));
    expect(
        tester.widget<SwitchListTile>(key('dictationAllowDeviceService')).value,
        isTrue);
    expect(find.text('English: not available on this device'), findsOneWidget);
    expect(find.text('German: not available on this device'), findsOneWidget);
  });

  testWidgets('leaving before the setting is read is fine', (tester) async {
    final slow = _SlowPreferences();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dictationProvider
            .overrideWithValue(FakeDictation(DictationAvailability.onDevice)),
        dictationPreferencesProvider.overrideWithValue(slow),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: DictationSettingCard()),
      ),
    ));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    slow.answer.complete(true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
