// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/voices/data/bundled_voice_packs.dart';
import 'package:kritzel_theater/features/audio/voices/data/personal_voice_channel.dart';
import 'package:kritzel_theater/features/audio/voices/data/routing_voice.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_catalog.dart';
import 'package:kritzel_theater/features/audio/voices/data/voice_preferences.dart';
import 'package:kritzel_theater/features/audio/voices/domain/personal_voice.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_choice.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import 'support/quiet_hints.dart';
import 'support/start_app.dart';
import 'support/parent_gate.dart';
import 'support/item_pages.dart';
import 'support/look_finders.dart';

/// The voice settings ("Voices") on a real device (iOS simulator, Android emulator), in
/// English: open them from the start screen through the settings hub, switch the app language to
/// German and back in the hub, see the voice lists with the app's own voices first, pick the slower
/// tempo, go back and play the sample show to its end (spoken with that tempo by the app's own
/// voice, which `RoutingVoice.onRoute` must report, since a build carries the voice packs; the
/// tempo applies to speech only). Screenshot `voice-settings-en`. The device's local voices per language and the
/// automatic choice go into the job summary, and so does the Personal Voice access: on iOS the
/// runner's channel must answer and the Personal Voice card shows unless the device can't have
/// one; on Android there is no card. (It never asks iOS: the system prompt would stop the test.)
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  quietHints();
  // The Flame stage animates continuously: show every frame, not only pumped ones.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final summary = <String>[];
  void report(String line) {
    summary.add(line);
    binding.reportData = {...?binding.reportData, 'summary': summary};
  }

  testWidgets('picks the slower tempo and plays the sample show with it',
      (tester) async {
    const locale = Locale('en');
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final l10n = lookupAppLocalizations(locale);
    // Leave the device as other tests expect it: automatic voices, normal tempo.
    addTearDown(() => VoicePreferences().setTempo(Tempo.normal));
    for (final tag in const ['de-DE', 'en-US']) {
      await VoicePreferences().setVoiceFor(tag, null);
      await VoicePreferences().setNarratorVoiceFor(tag, null);
    }
    final routes = <VoiceRoute>[];
    RoutingVoice.onRoute = routes.add;
    addTearDown(() => RoutingVoice.onRoute = null);
    final packs = await BundledVoicePacks().packs();
    report(
        'app voices: ${packs.map((p) => '${p.label} (${p.language})').join(', ')}');
    expect(packs.map((p) => p.language.substring(0, 2)), ['de', 'en'],
        reason: 'the build carries both voice packs (scripts/fetch_assets.py)');

    // What the device offers (read before the screen, which brings its own engine).
    final voices = await VoiceCatalog(FlutterTts()).voices();
    for (final tag in const ['de-DE', 'en-US']) {
      final local = localVoicesFor(voices, tag);
      report('voices $tag: ${local.length} local, '
          'automatic: ${chooseVoice(voices, tag) ?? 'platform default'}');
    }
    report('network voices hidden: ${voices.where((v) => !v.isLocal).length}');

    // Android can only capture the Flutter surface after converting it to an image; once per
    // test (a no-op on iOS). Never pumpAndSettle while the stage runs: it never settles.
    await binding.convertFlutterSurfaceToImage();

    /// Pumps live frames until [found] is true; fails after [limit].
    Future<Duration> waitFor(String what, bool Function() found,
        {Duration limit = const Duration(minutes: 4)}) async {
      final clock = Stopwatch()..start();
      while (!found()) {
        if (clock.elapsed > limit) fail('$what: not within $limit');
        await tester.pump(const Duration(milliseconds: 200));
      }
      return clock.elapsed;
    }

    bool shows(Finder finder) => finder.evaluate().isNotEmpty;

    await pumpKritzelApp(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings')));
    await tester.pumpAndSettle();
    // The parent gate: answer its question.
    await passParentGate(tester);
    // The settings hub, then the voice settings (on "Sound and speech").
    await waitFor('settings hub',
        () => shows(find.byKey(const ValueKey('settingsSoundAndSpeech'))),
        limit: const Duration(seconds: 10));
    await tester.pumpAndSettle();
    // The app language switches the app at once and back.
    final german = lookupAppLocalizations(const Locale('de'));
    await tester.tap(find.byKey(const ValueKey('appLanguage-de')));
    await tester.pumpAndSettle();
    expect(shown(german.settingsLanguage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('appLanguage-device')));
    await tester.pumpAndSettle();
    expect(shown(l10n.settingsLanguage), findsOneWidget);
    report('app language: German and back to the device language');
    expect(find.byKey(const ValueKey('settingsStage')), findsOneWidget);
    await tester
        .ensureVisible(find.byKey(const ValueKey('settingsSoundAndSpeech')));
    await tester.pumpAndSettle();
    // below the fold of a tablet held sideways: the hub scrolls
    await tester
        .ensureVisible(find.byKey(const ValueKey('settingsSoundAndSpeech')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settingsSoundAndSpeech')));
    await waitFor('voice settings',
        () => shows(find.byKey(const ValueKey('voiceSettingsList'))),
        limit: const Duration(seconds: 30));
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(l10n.settingsSoundAndSpeech), findsOneWidget);
    expect(shown(l10n.settingsVoices), findsOneWidget);
    expect(shown(l10n.voiceAutomatic), findsNWidgets(2));

    final access = await devicePersonalVoice().access();
    report('personal voice: ${access.name}');
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // The runner's channel answers (a missing channel would throw).
      expect(
          await const MethodChannel('kritzel/audio/personal_voice')
              .invokeMethod<String>('status'),
          access.name);
    } else {
      expect(access, PersonalVoiceAccess.unsupported);
    }
    final card = [
      'personalVoiceRequest',
      'personalVoiceDenied',
      'personalVoiceNone',
      'personalVoiceReady',
    ].where((key) => shows(find.byKey(ValueKey(key))));
    expect(card,
        access == PersonalVoiceAccess.unsupported ? isEmpty : hasLength(1));

    // The app's own voices come first in their language lists.
    for (final pack in packs) {
      final code = pack.language.substring(0, 2);
      final entry = find.byKey(ValueKey('voice-$code-app:${pack.id}'));
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pump(const Duration(milliseconds: 300));
      expect(entry, findsOneWidget);
    }
    report('app voices listed');

    final slower = find.byKey(const ValueKey('tempo-slower'));
    await tester.ensureVisible(slower);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(slower);
    await tester.pump(const Duration(milliseconds: 500));
    expect(await VoicePreferences().tempo(), Tempo.slower);
    await tester.pump();
    await binding.takeScreenshot('voice-settings-${locale.languageCode}');
    report('tempo set to slower');

    // Voice settings → settings hub → start screen.
    await goBack(tester);
    await waitFor('settings hub',
        () => !shows(find.byKey(const ValueKey('voiceSettingsList'))),
        limit: const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await goBack(tester);
    await tester.pumpAndSettle();
    // The stage's frame times while the own voice renders the show's lines (prepare at the
    // start) and speaks them.
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> timings) => frames.addAll(timings);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    final play = find.byKey(const ValueKey('playSampleShow'));
    await bringIntoReach(tester, play);
    expect(play.hitTestable(), findsOneWidget,
        reason: 'the tap must reach "Play the sample show"');
    await tester.tap(play);
    await waitFor('theater', () => shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    final toEnd = await waitFor(
        'replay button', () => shows(find.byKey(const ValueKey('replay'))));
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    if (frames.isNotEmpty) {
      final ms = [
        for (final f in frames) f.totalSpan.inMicroseconds / 1000,
      ]..sort();
      final slow = ms.where((t) => t > 1000 / 60).length;
      report('frames during the show: ${frames.length}, '
          'median ${ms[ms.length ~/ 2].toStringAsFixed(1)} ms, '
          '90th percentile ${ms[(ms.length * 0.9).floor()].toStringAsFixed(1)} ms, '
          'over 16.7 ms: ${(100 * slow / ms.length).toStringAsFixed(1)} %');
    }
    report(
        'sample show with the slower tempo ended after ${toEnd.inSeconds} s; '
        'lines by the app voice: ${routes.where((r) => r == VoiceRoute.app).length}, '
        'by the system voice: ${routes.where((r) => r == VoiceRoute.system).length}');
    expect(routes, isNotEmpty);
    expect(routes, everyElement(VoiceRoute.app));

    await tester.tap(find.byKey(const ValueKey('close')));
    await waitFor('start screen', () => !shows(find.byType(TheaterScreen)),
        limit: const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('playSampleShow')), findsOneWidget);
  });
}
