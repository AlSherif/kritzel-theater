// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_packs.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_source.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_providers.dart';
import 'package:kritzel_theater/features/audio/voices/presentation/voice_settings_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show WaitingMark;

import 'voice_fakes.dart';
import '../../../support/look_app.dart';

class FakeCatalog implements VoiceCatalog {
  FakeCatalog(this.options);

  final List<VoiceOption> options;

  @override
  Future<List<VoiceOption>> voices() async => options;
}

const anna = VoiceOption(
    id: 'de.anna', name: 'Anna', locale: 'de-DE', quality: VoiceQuality.normal);
const petra = VoiceOption(
    id: 'de.petra',
    name: 'Petra',
    locale: 'de-DE',
    quality: VoiceQuality.premium);
const deNetwork = VoiceOption(
    id: 'de.network',
    name: 'Cloud',
    locale: 'de-DE',
    quality: VoiceQuality.premium,
    requiresNetwork: true);
const samantha = VoiceOption(
    id: 'en.samantha',
    name: 'Samantha',
    locale: 'en-US',
    quality: VoiceQuality.enhanced);
const daniel = VoiceOption(
    id: 'en.daniel',
    name: 'Daniel',
    locale: 'en-GB',
    quality: VoiceQuality.compact);

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  late CallLog log;
  late FakeVoice preview;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    log = CallLog();
    preview = FakeVoice(log);
  });

  Future<void> pumpScreen(WidgetTester tester,
      {required Size size,
      List<VoiceOption> voices = const [anna, petra, deNetwork, samantha],
      Locale locale = const Locale('en'),
      TargetPlatform platform = TargetPlatform.iOS,
      VoicePacks? packs}) async {
    final voicePacks = packs ?? noVoicePacks;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        voicePacksProvider.overrideWithValue(voicePacks)
      ],
      child: withLook(MaterialApp(
        locale: locale,
        theme: ThemeData(platform: platform),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: voicesPage(VoiceSettingsSection(
          catalog: FakeCatalog(voices),
          preferences: VoicePreferences(),
          preview: preview,
        )),
      )),
    ));
    await tester.pumpAndSettle();
  }

  Finder tile(String code, String id) =>
      find.byKey(ValueKey('voice-$code-$id'));

  for (final (size, label) in sizes) {
    testWidgets('lists local voices with quality labels on a $label',
        (tester) async {
      await pumpScreen(tester, size: size);

      // English (the app language) first, "Automatic" first in each list.
      final english = find.byKey(const ValueKey('voices-en'));
      final german = find.byKey(const ValueKey('voices-de'));
      expect(tester.getTopLeft(english).dy,
          lessThan(tester.getTopLeft(german).dy));
      await tester.ensureVisible(tile('de', 'auto'));
      expect(tester.getTopLeft(tile('de', 'auto')).dy,
          lessThan(tester.getTopLeft(tile('de', 'de.petra')).dy));
      expect(tester.getTopLeft(tile('de', 'de.petra')).dy,
          lessThan(tester.getTopLeft(tile('de', 'de.anna')).dy));

      expect(find.text('Automatic: best voice'), findsNWidgets(2));
      expect(find.text('Now: Petra'), findsOneWidget);
      expect(find.text('Premium · de-DE'), findsOneWidget);
      expect(find.text('Standard · de-DE'), findsOneWidget);
      expect(find.text('Enhanced · en-US'), findsOneWidget);
      // Never a network voice.
      expect(find.text('Cloud'), findsNothing);
      expect(tile('de', 'de.network'), findsNothing);

      // Big touch targets.
      for (final finder in [
        tile('de', 'de.anna'),
        find.byKey(const ValueKey('preview-de')),
        find.byKey(const ValueKey('preview-en')),
        find.byKey(const ValueKey('tempo')),
      ]) {
        await tester.ensureVisible(finder);
        expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'lists the app voices first with their credits on a $label, '
          '${locale.languageCode}', (tester) async {
        await pumpScreen(tester,
            size: size,
            locale: locale,
            packs: FakeVoicePacks(const [thorstenPack, coriPack]));
        final l10n = lookupAppLocalizations(locale);
        expect(find.text(l10n.settingsVoices), findsOneWidget);
        const thorsten = 'app:de-thorsten-medium';
        const cori = 'app:en-hifi-tts-92-medium';

        // "Automatic" picks the app voice; it is listed before every system voice.
        expect(find.text(l10n.voiceAutomaticPick('Thorsten')), findsOneWidget);
        expect(find.text(l10n.voiceAutomaticPick('Cori')), findsOneWidget);
        await tester.ensureVisible(tile('de', 'de.petra'));
        expect(tester.getTopLeft(tile('de', thorsten)).dy,
            lessThan(tester.getTopLeft(tile('de', 'de.petra')).dy));
        expect(tester.getTopLeft(tile('en', cori)).dy,
            lessThan(tester.getTopLeft(tile('en', 'en.samantha')).dy));
        expect(find.text('${l10n.voiceAppLabel} · ${thorstenPack.credits}'),
            findsOneWidget);
        expect(find.text('${l10n.voiceAppLabel} · ${coriPack.credits}'),
            findsOneWidget);
        // The app voice is good enough: no install hint.
        expect(find.byKey(const ValueKey('voiceHint-de')), findsNothing);
        expect(find.byKey(const ValueKey('voiceHint-en')), findsNothing);

        // Choosing a system voice is still possible and saved.
        await tester.ensureVisible(tile('de', 'de.anna'));
        await tester.tap(tile('de', 'de.anna'));
        await tester.pumpAndSettle();
        expect(await VoicePreferences().voiceFor('de-DE'), 'de.anna');
        expect(tester.getSize(tile('de', thorsten)).height,
            greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('without the voice files no app voice is listed', (tester) async {
    await pumpScreen(tester, size: const Size(390, 844));
    expect(find.textContaining('App voice'), findsNothing);
  });

  testWidgets('is German for a German device, German voices first',
      (tester) async {
    await pumpScreen(tester,
        size: const Size(390, 844), locale: const Locale('de'));
    expect(find.text('Stimmen'), findsOneWidget);
    expect(find.text('Langsamer'), findsOneWidget);
    expect(find.text('Automatisch: beste Stimme'), findsNWidgets(2));
    expect(
        tester.getTopLeft(find.byKey(const ValueKey('voices-de'))).dy,
        lessThan(
            tester.getTopLeft(find.byKey(const ValueKey('voices-en'))).dy));
  });

  testWidgets('choosing a voice and a tempo saves them', (tester) async {
    await pumpScreen(tester, size: const Size(390, 844));

    await tester.ensureVisible(find.byKey(const ValueKey('tempo-slower')));
    await tester.tap(find.byKey(const ValueKey('tempo-slower')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(tile('de', 'de.anna'));
    await tester.tap(tile('de', 'de.anna'));
    await tester.pumpAndSettle();

    final preferences = VoicePreferences();
    expect(await preferences.tempo(), Tempo.slower);
    expect(await preferences.voiceFor('de-DE'), 'de.anna');
    expect(await preferences.voiceFor('en-US'), isNull);

    // Back to automatic.
    await tester.ensureVisible(tile('de', 'auto'));
    await tester.tap(tile('de', 'auto'));
    await tester.pumpAndSettle();
    expect(await preferences.voiceFor('de-DE'), isNull);
  });

  testWidgets('shows the saved choices', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'theater.tempo': 'faster', 'theater.voice.de': 'de.anna'});
    await pumpScreen(tester, size: const Size(1366, 1024));

    final segmented = tester
        .widget<SegmentedButton<Tempo>>(find.byKey(const ValueKey('tempo')));
    expect(segmented.selected, {Tempo.faster});
    final group = tester.widget<RadioGroup<String>>(find.ancestor(
        of: tile('de', 'de.anna'), matching: find.byType(RadioGroup<String>)));
    expect(group.groupValue, 'de.anna');
  });

  testWidgets('a preferred voice that is gone shows as automatic',
      (tester) async {
    SharedPreferences.setMockInitialValues({'theater.voice.de': 'de.gone'});
    await pumpScreen(tester, size: const Size(390, 844));
    final group = tester.widget<RadioGroup<String>>(find.ancestor(
        of: tile('de', 'auto'), matching: find.byType(RadioGroup<String>)));
    expect(group.groupValue, '');
  });

  testWidgets('the preview speaks the sample sentence in the list language',
      (tester) async {
    await pumpScreen(tester, size: const Size(390, 844));

    await tester.ensureVisible(find.byKey(const ValueKey('preview-de')));
    await tester.tap(find.byKey(const ValueKey('preview-de')));
    await tester.pumpAndSettle();
    expect(preview.lines.single.text,
        lookupAppLocalizations(const Locale('de')).voiceSample);
    expect(preview.lines.single.language, 'de-DE');

    await tester.ensureVisible(find.byKey(const ValueKey('preview-en')));
    await tester.tap(find.byKey(const ValueKey('preview-en')));
    await tester.pumpAndSettle();
    expect(preview.lines.last.text,
        'Once upon a time, a little fox found a shiny red ball.');
    expect(preview.lines.last.language, 'en-US');
  });

  testWidgets('the preview waits for the choice to be saved', (tester) async {
    final recording = _SavedVoiceRecorder();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        voicePacksProvider.overrideWithValue(noVoicePacks)
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: voicesPage(VoiceSettingsSection(
          catalog: FakeCatalog(const [samantha]),
          preferences: VoicePreferences(),
          preview: recording,
        )),
      )),
    ));
    await tester.pumpAndSettle();

    // Tap a voice, then the preview at once.
    await tester.ensureVisible(find.byKey(const ValueKey('preview-en')));
    await tester.tap(tile('en', 'en.samantha'));
    await tester.tap(find.byKey(const ValueKey('preview-en')));
    await tester.pumpAndSettle();
    expect(recording.savedWhenSpoken, ['en.samantha']);
  });

  testWidgets('a preview that cannot speak says so', (tester) async {
    preview = FakeVoice(log, failing: true);
    await pumpScreen(tester, size: const Size(390, 844));
    await tester.ensureVisible(find.byKey(const ValueKey('preview-en')));
    await tester.tap(find.byKey(const ValueKey('preview-en')));
    await tester.pumpAndSettle();
    expect(find.text("This voice can't speak right now."), findsOneWidget);
  });

  testWidgets('waits for the device\'s voice list', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        voicePacksProvider.overrideWithValue(noVoicePacks)
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: voicesPage(VoiceSettingsSection(
          catalog: _SilentCatalog(),
          preferences: VoicePreferences(),
          preview: preview,
        )),
      )),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Voices'), findsOneWidget);
    expect(find.byType(WaitingMark), findsOneWidget);
    expect(find.byKey(const ValueKey('voiceSettingsList')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('leaving while a preview waits for its save is safe',
      (tester) async {
    // The app's own preview voice (no fake): made from audio's providers.
    Completer<void>? hold;
    final preferences = VoicePreferences(() async {
      await hold?.future;
      return SharedPreferences.getInstance();
    });
    Widget app(Widget home) => ProviderScope(
          overrides: [
            ...lookOverrides(),
            voicePacksProvider.overrideWithValue(noVoicePacks)
          ],
          child: withLook(MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: home,
          )),
        );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(voicesPage(VoiceSettingsSection(
        catalog: FakeCatalog(const [samantha]), preferences: preferences))));
    await tester.pumpAndSettle();

    hold = Completer<void>();
    await tester.ensureVisible(find.byKey(const ValueKey('preview-en')));
    await tester.tap(tile('en', 'en.samantha'));
    await tester.tap(find.byKey(const ValueKey('preview-en')));
    await tester.pump();
    await tester.pumpWidget(app(const SizedBox()));
    hold.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('stops the preview when leaving', (tester) async {
    await pumpScreen(tester, size: const Size(390, 844));
    await tester.pumpWidget(const SizedBox());
    expect(preview.stops, 1);
  });

  group('premium voice hint', () {
    testWidgets('is always shown, also with a premium voice, and expands',
        (tester) async {
      await pumpScreen(tester,
          size: const Size(390, 844), voices: const [petra, samantha]);
      final hint = find.byKey(const ValueKey('premiumHint'));
      await tester.ensureVisible(hint);
      expect(hint, findsOneWidget);
      expect(find.byKey(const ValueKey('premiumHintSteps')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('premiumHintHow')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('premiumHintSteps')), findsOneWidget);
      expect(find.textContaining('Spoken Content'), findsOneWidget);
    });

    testWidgets('is German with Android steps', (tester) async {
      await pumpScreen(tester,
          size: const Size(1366, 1024),
          voices: const [petra, samantha],
          locale: const Locale('de'),
          platform: TargetPlatform.android);
      final de = lookupAppLocalizations(const Locale('de'));
      await tester.ensureVisible(find.byKey(const ValueKey('premiumHint')));
      expect(find.text(de.voiceHintShort), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('premiumHintHow')));
      await tester.pumpAndSettle();
      expect(find.text(de.voiceHintAndroid), findsOneWidget);
    });
  });

  group('install hint', () {
    testWidgets('appears only for languages without a good voice',
        (tester) async {
      // German has a premium voice, English only a compact one.
      await pumpScreen(tester,
          size: const Size(390, 844), voices: const [petra, daniel]);
      expect(find.byKey(const ValueKey('voiceHint-de')), findsNothing);
      expect(find.byKey(const ValueKey('voiceHint-en')), findsOneWidget);
      expect(find.textContaining('Spoken Content'), findsOneWidget);
    });

    testWidgets('appears when the device lists no voices, with Android steps',
        (tester) async {
      await pumpScreen(tester,
          size: const Size(1366, 1024),
          voices: const [],
          platform: TargetPlatform.android);
      expect(find.byKey(const ValueKey('voiceHint-de')), findsOneWidget);
      expect(find.byKey(const ValueKey('voiceHint-en')), findsOneWidget);
      expect(find.textContaining('Text-to-speech output'), findsNWidgets(2));
      expect(find.text("The device's standard voice"), findsNWidgets(2));
    });

    testWidgets('does not appear when every language has a good voice',
        (tester) async {
      await pumpScreen(tester,
          size: const Size(390, 844), voices: const [petra, samantha]);
      expect(find.byKey(const ValueKey('voiceHint-de')), findsNothing);
      expect(find.byKey(const ValueKey('voiceHint-en')), findsNothing);
    });
  });
}

/// A preview voice that records the saved voice of the line's language when it speaks.
class _SavedVoiceRecorder implements VoiceSource {
  final List<String?> savedWhenSpoken = [];

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    savedWhenSpoken.add(await VoicePreferences().voiceFor(line.language));
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}

/// A device whose text-to-speech never answers the voice list.
class _SilentCatalog implements VoiceCatalog {
  @override
  Future<List<VoiceOption>> voices() => Completer<List<VoiceOption>>().future;
}
