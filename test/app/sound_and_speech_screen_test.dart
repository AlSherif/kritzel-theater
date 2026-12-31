// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/sound_and_speech_screen.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/hints/hints.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/audio/dictation/dictation_fakes.dart';
import '../features/audio/voices/voice_fakes.dart';
import '../support/finding.dart';
import '../support/look_app.dart';

class _NoVoices implements VoiceCatalog {
  @override
  Future<List<VoiceOption>> voices() async => const [];
}

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  late InMemoryHintMemory memory;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    memory = InMemoryHintMemory(heard: ['home']);
  });

  Future<void> pump(WidgetTester tester,
      {required Size size, required Locale locale}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        voicePacksProvider.overrideWithValue(noVoicePacks),
        dictationProvider
            .overrideWithValue(FakeDictation(DictationAvailability.onDevice)),
        hintMemoryProvider.overrideWithValue(memory),
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SoundAndSpeechScreen(
          voices: VoiceSettingsSection(
            catalog: _NoVoices(),
            preferences: VoicePreferences(),
            preview: FakeVoice(CallLog()),
          ),
        ),
      )),
    ));
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'voices, dictation and spoken hints on one page on a $label, '
          '${locale.languageCode}', (tester) async {
        await pump(tester, size: size, locale: locale);
        final l10n = lookupAppLocalizations(locale);
        expect(saying(l10n.settingsSoundAndSpeech), findsOneWidget);
        expect(saying(l10n.settingsVoices), findsOneWidget);

        // In this order: the voices, the dictation, the hints.
        await tester.ensureVisible(key('hintSetting'));
        await tester.pumpAndSettle();
        double top(String value) => tester.getTopLeft(key(value)).dy;
        expect(top('voices-en'), lessThan(top('dictationSetting')));
        expect(top('dictationSetting'), lessThan(top('hintSetting')));

        // Spoken hints: on by default; off is saved at once.
        final hints = key('hintsOn');
        expect(tester.widget<SwitchListTile>(hints).value, isTrue);
        expect(tester.getSize(hints).height, greaterThanOrEqualTo(72));
        expect(saying(l10n.hintsSettingHint), findsOneWidget);
        await tester.tap(hints);
        await tester.pumpAndSettle();
        expect(await memory.hintsOn(), isFalse);
        expect(key('parentGate'), findsNothing,
            reason: 'the page sits behind the hub gate');

        // Play all hints again: forgets what was heard.
        final again = key('hintsPlayAgain');
        await tester.ensureVisible(again);
        await tester.pumpAndSettle();
        expect(tester.getSize(again).height, greaterThanOrEqualTo(48));
        await tester.tap(again);
        await tester.pumpAndSettle();
        expect(memory.heardIds, isEmpty);
        expect(saying(l10n.hintsPlayAgainDone), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
