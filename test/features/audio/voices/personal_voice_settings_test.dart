// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/personal_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_providers.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_settings_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_fakes.dart';
import '../../../support/look_app.dart';

/// The parent's Personal Voice, answered by the test.
class FakePersonalVoice implements PersonalVoicePort {
  FakePersonalVoice(this.current,
      {this.afterRequest = PersonalVoiceAccess.authorized,
      this.devicesVoices = const [me]});

  PersonalVoiceAccess current;
  final PersonalVoiceAccess afterRequest;
  List<VoiceOption> devicesVoices;
  var requests = 0;

  @override
  Future<PersonalVoiceAccess> access() async => current;

  @override
  Future<PersonalVoiceAccess> requestAccess() async {
    requests++;
    return current = afterRequest;
  }

  @override
  Future<List<VoiceOption>> voices() async =>
      current == PersonalVoiceAccess.authorized ? devicesVoices : const [];
}

/// The engine's voices plus the Personal Voices the port allows (like [VoiceCatalog]).
class PortCatalog implements VoiceCatalog {
  PortCatalog(this.port);

  final PersonalVoicePort port;

  @override
  Future<List<VoiceOption>> voices() async =>
      [anna, samantha, ...await port.voices()];
}

const anna = VoiceOption(
    id: 'de.anna', name: 'Anna', locale: 'de-DE', quality: VoiceQuality.normal);
const samantha = VoiceOption(
    id: 'en.samantha',
    name: 'Samantha',
    locale: 'en-US',
    quality: VoiceQuality.enhanced);
const me = VoiceOption(
    id: 'personal.me',
    name: 'Patric',
    locale: 'en-US',
    quality: VoiceQuality.normal,
    personal: true);

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// The key of the card each access shows (null: none).
String? cardFor(PersonalVoiceAccess access, {required bool hasVoice}) =>
    switch (access) {
      PersonalVoiceAccess.unsupported => null,
      PersonalVoiceAccess.notDetermined => 'personalVoiceRequest',
      PersonalVoiceAccess.denied => 'personalVoiceDenied',
      PersonalVoiceAccess.authorized =>
        hasVoice ? 'personalVoiceReady' : 'personalVoiceNone',
    };

const cardKeys = [
  'personalVoiceRequest',
  'personalVoiceDenied',
  'personalVoiceReady',
  'personalVoiceNone',
];

void main() {
  late FakeVoice preview;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    preview = FakeVoice(CallLog());
  });

  Future<void> pumpScreen(WidgetTester tester, FakePersonalVoice port,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en')}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        voicePacksProvider.overrideWithValue(noVoicePacks)
      ],
      child: withLook(MaterialApp(
        locale: locale,
        theme: ThemeData(platform: TargetPlatform.iOS),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: voicesPage(VoiceSettingsSection(
          catalog: PortCatalog(port),
          preferences: VoicePreferences(),
          preview: preview,
          personalVoice: port,
        )),
      )),
    ));
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final (access, voices) in [
        (PersonalVoiceAccess.unsupported, const <VoiceOption>[]),
        (PersonalVoiceAccess.notDetermined, const <VoiceOption>[]),
        (PersonalVoiceAccess.denied, const <VoiceOption>[]),
        (PersonalVoiceAccess.authorized, const <VoiceOption>[]),
        (PersonalVoiceAccess.authorized, const [me]),
      ]) {
        final hasVoice = voices.isNotEmpty;
        testWidgets(
            '${access.name}${hasVoice ? ' with a voice' : ''} on a $label, '
            '${locale.languageCode}', (tester) async {
          await pumpScreen(
              tester, FakePersonalVoice(access, devicesVoices: voices),
              size: size, locale: locale);
          final l10n = lookupAppLocalizations(locale);

          final card = cardFor(access, hasVoice: hasVoice);
          for (final other in cardKeys) {
            expect(key(other), other == card ? findsOneWidget : findsNothing,
                reason: other);
          }
          if (card != null) {
            await tester.ensureVisible(key(card));
            expect(tester.getSize(key(card)).height, greaterThanOrEqualTo(48));
          }
          if (access == PersonalVoiceAccess.notDetermined) {
            expect(find.text(l10n.personalVoiceUse), findsOneWidget);
          }
          if (access == PersonalVoiceAccess.denied) {
            expect(find.text(l10n.personalVoiceDeniedHint), findsOneWidget);
          }
          if (access == PersonalVoiceAccess.authorized && !hasVoice) {
            expect(find.text(l10n.personalVoiceNone), findsOneWidget);
          }

          // The Personal Voice: first in its language, marked, with "Narrator only".
          expect(key('voice-en-personal.me'),
              hasVoice ? findsOneWidget : findsNothing);
          expect(
              key('narratorOnly-en'), hasVoice ? findsOneWidget : findsNothing);
          expect(key('narratorOnly-de'), findsNothing);
          if (hasVoice) {
            await tester.ensureVisible(key('voice-en-auto'));
            expect(tester.getTopLeft(key('voice-en-personal.me')).dy,
                lessThan(tester.getTopLeft(key('voice-en-en.samantha')).dy));
            expect(find.text('${l10n.personalVoiceLabel} · en-US'),
                findsOneWidget);
            for (final finder in [
              key('voice-en-personal.me'),
              key('narratorOnly-en'),
              key('preview-narrator-en'),
            ]) {
              await tester.ensureVisible(finder);
              expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
            }
            // Never the automatic choice.
            expect(
                find.text(l10n.voiceAutomaticPick('Samantha')), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('asks iOS only when the row is tapped, then lists the voice',
      (tester) async {
    final port = FakePersonalVoice(PersonalVoiceAccess.notDetermined);
    await pumpScreen(tester, port);
    expect(port.requests, 0);
    expect(key('voice-en-personal.me'), findsNothing);

    await tap(tester, 'personalVoiceRequest');
    expect(port.requests, 1);
    expect(key('personalVoiceReady'), findsOneWidget);
    expect(key('personalVoiceRequest'), findsNothing);
    expect(key('voice-en-personal.me'), findsOneWidget);
  });

  testWidgets('a refused request shows how to allow it', (tester) async {
    final port = FakePersonalVoice(PersonalVoiceAccess.notDetermined,
        afterRequest: PersonalVoiceAccess.denied);
    await pumpScreen(tester, port);
    await tap(tester, 'personalVoiceRequest');
    expect(key('personalVoiceDenied'), findsOneWidget);
    expect(key('voice-en-personal.me'), findsNothing);
  });

  testWidgets('allowed in the iOS Settings meanwhile: lists it on return',
      (tester) async {
    final port = FakePersonalVoice(PersonalVoiceAccess.denied);
    await pumpScreen(tester, port);
    port.current = PersonalVoiceAccess.authorized;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(key('personalVoiceReady'), findsOneWidget);
    expect(key('voice-en-personal.me'), findsOneWidget);
  });

  testWidgets('a Personal Voice created meanwhile: listed on return',
      (tester) async {
    final port =
        FakePersonalVoice(PersonalVoiceAccess.authorized, devicesVoices: []);
    await pumpScreen(tester, port);
    expect(key('personalVoiceNone'), findsOneWidget);
    port.devicesVoices = const [me];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(key('personalVoiceReady'), findsOneWidget);
    expect(key('voice-en-personal.me'), findsOneWidget);
  });

  group('every part or the narrator only', () {
    Future<(String?, String?)> saved() async {
      final preferences = VoicePreferences();
      return (
        await preferences.voiceFor('en-US'),
        await preferences.narratorVoiceFor('en-US')
      );
    }

    bool narratorOnly(WidgetTester tester) =>
        tester.widget<SwitchListTile>(key('narratorOnly-en')).value;

    testWidgets('chosen in the list, it speaks every part', (tester) async {
      await pumpScreen(
          tester, FakePersonalVoice(PersonalVoiceAccess.authorized));
      await tap(tester, 'voice-en-personal.me');
      expect(await saved(), ('personal.me', null));
      expect(narratorOnly(tester), isFalse);
    });

    testWidgets('"Narrator only" keeps the figures\' chosen voice',
        (tester) async {
      await pumpScreen(
          tester, FakePersonalVoice(PersonalVoiceAccess.authorized));
      await tap(tester, 'voice-en-en.samantha');
      await tap(tester, 'narratorOnly-en');
      expect(await saved(), ('en.samantha', 'personal.me'));
      expect(narratorOnly(tester), isTrue);

      // Off again: the narrator speaks with the figures' voice.
      await tap(tester, 'narratorOnly-en');
      expect(await saved(), ('en.samantha', null));
      expect(narratorOnly(tester), isFalse);
    });

    testWidgets('one choice ends the other', (tester) async {
      await pumpScreen(
          tester, FakePersonalVoice(PersonalVoiceAccess.authorized));
      // Every part, then narrator only: the figures get the automatic voice.
      await tap(tester, 'voice-en-personal.me');
      await tap(tester, 'narratorOnly-en');
      expect(await saved(), (null, 'personal.me'));
      final group = tester.widget<RadioGroup<String>>(find.ancestor(
          of: key('voice-en-auto'), matching: find.byType(RadioGroup<String>)));
      expect(group.groupValue, '');

      // Narrator only, then every part: "Narrator only" goes off.
      await tap(tester, 'voice-en-personal.me');
      expect(await saved(), ('personal.me', null));
      expect(narratorOnly(tester), isFalse);
    });

    testWidgets('shows the saved narrator-only choice', (tester) async {
      SharedPreferences.setMockInitialValues(
          {'theater.narratorVoice.en': 'personal.me'});
      await pumpScreen(
          tester, FakePersonalVoice(PersonalVoiceAccess.authorized));
      expect(narratorOnly(tester), isTrue);
    });

    testWidgets('the narrator preview speaks as the narrator', (tester) async {
      await pumpScreen(
          tester, FakePersonalVoice(PersonalVoiceAccess.authorized));
      await tap(tester, 'preview-narrator-en');
      expect(preview.lines.single.narrator, isTrue);
      expect(preview.lines.single.language, 'en-US');
      await tap(tester, 'preview-en');
      expect(preview.lines.last.narrator, isFalse);
    });
  });
}
