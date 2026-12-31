// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_channel.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_preferences.dart';
import 'package:kritzel_theater/features/audio/dictation/dictation.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';
import 'support/look_finders.dart';
import 'support/tapping.dart';

/// Dictation on a real device (iOS simulator, Android emulator; ADR-0024).
///
/// 1. The runner's channel `kritzel/audio/dictation` answers: what can listen in German and
///    English goes into the job summary, and its `route` (what `start` would use) never names
///    the device's service unless the app allowed it (the native half of the guarantee). It
///    never starts listening: the system's permission prompts would stop the test.
/// 2. With a fake dictation (provider override) that only the device's service could serve: the
///    microphone explains, "Ask a grown-up" opens the parent gate, holding it saves the setting
///    on and listening starts with the device's service; the app's Voices settings (through the
///    settings hub and its gate) show the switch on, switching it off is saved, and the next tap
///    explains again.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets('the device\'s dictation channel answers and stays on device',
      (tester) async {
    final channel = DictationChannel();

    // The answers are separate calls, and Android asks its recognizer anew for each one: while
    // an emulator still loads its speech model, or stalls past the two seconds a question may
    // take (the channel then answers "on the device"), two calls in a row can differ (PR #173,
    // Platform run 52540106874). They only ask, so they are asked again until one round agrees;
    // a route that belongs to no answer never does and fails after 30 s. The guarantee, never
    // the device's service on the device only, must hold every time.
    for (final language in const ['de-DE', 'en-US']) {
      final clock = Stopwatch()..start();
      while (true) {
        final available = await channel.availability(language);
        final onDeviceOnly = await channel.route(language, onDeviceOnly: true);
        final allowed = await channel.route(language, onDeviceOnly: false);
        expect(onDeviceOnly, isNot(DictationAvailability.deviceService),
            reason: 'on the device only never uses the device service');
        final expected = available == DictationAvailability.onDevice
            ? DictationAvailability.onDevice
            : DictationAvailability.none;
        final agree = onDeviceOnly == expected && allowed == available;
        if (!agree && clock.elapsed < const Duration(seconds: 30)) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          continue;
        }
        report('dictation $language on ${defaultTargetPlatform.name}: '
            '${available.name} (route on device only: ${onDeviceOnly.name}, '
            'allowed: ${allowed.name})');
        expect(onDeviceOnly, expected);
        expect(allowed, available);
        break;
      }
    }
  });

  testWidgets('explain, parent gate, setting on; off again in Voices',
      (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = lookupAppLocalizations(locale);
    final preferences = DictationPreferences();
    await preferences.setAllowDeviceService(false);
    addTearDown(() => preferences.setAllowDeviceService(false));
    final dictation = _ServiceOnlyDictation();

    Finder key(String value) => find.byKey(ValueKey(value));
    bool shows(Finder finder) => finder.evaluate().isNotEmpty;
    Future<void> waitFor(String what, Finder finder,
        {Duration limit = const Duration(seconds: 30)}) async {
      final clock = Stopwatch()..start();
      while (!shows(finder)) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.pumpAndSettle();
    }

    Future<void> holdGate() async {
      await passParentGate(tester);
      await tester.pumpAndSettle();
    }

    final heard = <String>[];
    // Each pump a new scope (its own key): the app's scope between the two harness pumps has more
    // overrides, which a scope can't drop or add when it is updated.
    Widget harness() => ProviderScope(
          key: UniqueKey(),
          overrides: [dictationProvider.overrideWithValue(dictation)],
          // The button is the look's: under the look's scope, as in the app.
          child: lookHarnessApp(
            locale: locale,
            home: Scaffold(
              body: Center(child: DictationButton(onText: heard.add)),
            ),
          ),
        );

    // The microphone explains; the parent allows it.
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tapWhenFree(tester, key('dictationButton'));
    await waitFor('explanation', key('dictationExplain'));
    expect(shown(l10n.dictationExplainTitle), findsOneWidget);
    await tapWhenFree(tester, key('dictationAskGrownUp'));
    await tester.pumpAndSettle();
    expect(shown(l10n.dictationGateAction), findsOneWidget);
    await holdGate();
    expect(await preferences.allowDeviceService(), isTrue);
    expect(dictation.listens, [('en-US', false)]);
    await tapWhenFree(tester, key('dictationButton'));
    await tester.pumpAndSettle();
    expect(heard, ['Once upon a time']);
    report('mic: explained, parent gate, setting saved on, listened');

    // The Voices settings show it on; the parent switches it off.
    await pumpKritzelApp(tester,
        overrides: [dictationProvider.overrideWithValue(dictation)]);
    await tester.pumpAndSettle();
    await tapWhenFree(tester, key('settings'));
    await tester.pumpAndSettle();
    await holdGate();
    await waitFor('settings hub', key('settingsSoundAndSpeech'));
    await tapWhenFree(tester, key('settingsSoundAndSpeech'));
    await waitFor('voice settings', key('dictationAllowDeviceService'),
        limit: const Duration(minutes: 1));
    await tester.ensureVisible(key('dictationAllowDeviceService'));
    await tester.pumpAndSettle();
    final tile = key('dictationAllowDeviceService');
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(
        shown(l10n.dictationStatusDeviceService(l10n.dictationLanguageEnglish)),
        findsOneWidget);
    await tapWhenFree(tester, tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await preferences.allowDeviceService(), isFalse);
    report('voices: the switch showed on and was switched off');

    // The next tap explains again.
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tapWhenFree(tester, key('dictationButton'));
    await waitFor('explanation again', key('dictationExplain'));
    await tapWhenFree(tester, key('dictationTypeInstead'));
    await tester.pumpAndSettle();
    expect(dictation.listens, hasLength(1));
  });
}

/// Only the device's service could listen; hears one sentence until stopped.
class _ServiceOnlyDictation implements Dictation {
  final listens = <(String, bool)>[];
  StreamController<DictationText>? _current;

  @override
  Future<DictationAvailability> availability(String language) async =>
      DictationAvailability.deviceService;

  @override
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true}) {
    listens.add((language, onDeviceOnly));
    final controller = _current = StreamController<DictationText>()
      ..add(const DictationText('Once upon a time', isFinal: false));
    return controller.stream;
  }

  @override
  Future<void> stop() async => _current?.close();
}
