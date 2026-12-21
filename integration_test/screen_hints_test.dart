// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/app_overrides.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/hints/hints.dart';
import 'package:material_ui/material_ui.dart';

/// Spoken screen hints on a real device (plan screen-hints), with a fresh hint memory and a fake
/// voice that records the lines (the real voices are checked by the owner by ear):
///
/// 1. English, the whole walk: the home's hint plays by itself; the scan's hint plays, stops
///    when the family goes back, and doesn't play by itself again; its button plays it again;
///    "Spoken hints" off (Sound and speech, behind the parent gate) with "Play all hints again":
///    nothing by itself, the button still speaks; on again: the scan's hint plays once more; the
///    chooser's and the writer's hints play, and the microphone stops the writer's.
/// 2. German: the home's and the scan's hints in German.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final locale in const [Locale('en'), Locale('de')]) {
    final whole = locale.languageCode == 'en';
    testWidgets(
        'hints play once, replay, can be switched off, and stop '
        '(${locale.languageCode})', (tester) async {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final l10n = lookupAppLocalizations(locale);
      final language = locale.languageCode == 'de' ? 'de-DE' : 'en-US';
      final memory = InMemoryHintMemory();
      final voice = _HintVoice();
      final dictation = _OnDeviceDictation();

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

      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
      }

      Future<void> tap(String value) async {
        await tester.ensureVisible(key(value));
        await tester.pumpAndSettle();
        await tester.tap(key(value));
        await settle();
      }

      // The app bar's back button (`pageBack` looks for the English tooltip).
      Future<void> back() async {
        await tester.tap(find.byType(BackButton).last);
        await settle();
      }

      Future<void> holdGate() async {
        await waitFor('parent gate', key('parentGateHold'));
        final hold =
            await tester.startGesture(tester.getCenter(key('parentGateHold')));
        for (var i = 0; i < 22; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await hold.up();
        await tester.pumpAndSettle();
      }

      /// Opens Sound and speech, switches "Spoken hints" to [on] (and plays all again when
      /// asked), then goes back home.
      Future<void> hintSetting({required bool on, bool again = false}) async {
        await tap('settings');
        await holdGate();
        await waitFor('settings hub', key('settingsSoundAndSpeech'));
        await tap('settingsSoundAndSpeech');
        await waitFor('hint setting', key('hintsOn'));
        await tester.ensureVisible(key('hintsOn'));
        await tester.pumpAndSettle();
        if (tester.widget<SwitchListTile>(key('hintsOn')).value != on) {
          await tap('hintsOn');
        }
        if (again) await tap('hintsPlayAgain');
        await back();
        await back();
      }

      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...appOverrides(),
          hintMemoryProvider.overrideWithValue(memory),
          hintVoiceProvider.overrideWithValue(() => voice),
          dictationProvider.overrideWithValue(dictation),
        ],
        child: const KritzelTheaterApp(),
      ));
      await waitFor('home', key('hint-home'));
      await settle();

      // The home's hint plays by itself, as the narrator, in the app language.
      expect(voice.texts, [l10n.hintHome]);
      expect(voice.lines.single.language, language);
      expect(voice.lines.single.narrator, isTrue);
      voice.finishAll();

      // The scan's first step: its hint plays; going back stops it.
      await tap('scanDrawing');
      await waitFor('scan', key('hint-scan.pick'));
      expect(voice.texts.last, l10n.hintScanPick);
      final stops = voice.stops;
      await back();
      expect(voice.stops, greaterThan(stops), reason: 'leaving stops it');
      expect(memory.heardIds, containsAll(['home', 'scan.pick']));

      // In again: heard, so nothing by itself; the button plays it again.
      final count = voice.lines.length;
      await tap('scanDrawing');
      await waitFor('scan', key('hint-scan.pick'));
      expect(voice.lines.length, count);
      await tap('hint-scan.pick');
      expect(voice.texts.last, l10n.hintScanPick);
      expect(voice.lines.length, count + 1);
      voice.finishAll();
      await back();
      if (!whole) return;

      // Spoken hints off and every hint forgotten: nothing by itself, the button still works.
      await hintSetting(on: false, again: true);
      expect(await memory.hintsOn(), isFalse);
      expect(memory.heardIds, isEmpty);
      final quiet = voice.lines.length;
      await tap('scanDrawing');
      await waitFor('scan', key('hint-scan.pick'));
      expect(voice.lines.length, quiet);
      await tap('hint-scan.pick');
      expect(voice.lines.length, quiet + 1);
      voice.finishAll();
      await back();

      // On again: the scan's hint plays once more by itself.
      await hintSetting(on: true);
      await tap('scanDrawing');
      await waitFor('scan', key('hint-scan.pick'));
      expect(voice.lines.length, quiet + 2);
      expect(voice.texts.last, l10n.hintScanPick);
      voice.finishAll();
      await back();

      // Create a story: the chooser's hint, then the writer's, which the microphone stops.
      await tap('homeCreateStory');
      await waitFor('chooser', key('hint-createStory'));
      expect(voice.texts.last, l10n.hintCreateStory);
      voice.finishAll();
      await tap('createFromLibrary');
      await waitFor('writer', key('hint-maker'));
      await settle();
      expect(voice.texts.last, l10n.hintMaker);
      final before = voice.stops;
      await tap('dictationButton');
      expect(voice.stops, greaterThan(before),
          reason: 'the microphone stops the hint');
      expect(dictation.listens, hasLength(1));
      await tap('dictationButton');
      expect(tester.takeException(), isNull);
    });
  }
}

/// Records the hints' lines; a line ends when the test finishes it or on [stop].
class _HintVoice implements VoiceSource {
  final lines = <SpokenLine>[];
  final _pending = <Completer<void>>[];
  var stops = 0;

  List<String> get texts => [for (final line in lines) line.text];

  void finishAll() {
    for (final line in _pending) {
      if (!line.isCompleted) line.complete();
    }
    _pending.clear();
  }

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) {
    lines.add(line);
    final done = Completer<void>();
    _pending.add(done);
    return done.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    finishAll();
  }
}

/// Listens on the device; hears nothing until stopped.
class _OnDeviceDictation implements Dictation {
  final listens = <String>[];
  StreamController<DictationText>? _current;

  @override
  Future<DictationAvailability> availability(String language) async =>
      DictationAvailability.onDevice;

  @override
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true}) {
    listens.add(language);
    return (_current = StreamController<DictationText>()).stream;
  }

  @override
  Future<void> stop() async => _current?.close();
}
