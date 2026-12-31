// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:kritzel_theater/features/audio/voices/domain/spoken_line.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_packs.dart';
import 'package:kritzel_theater/features/audio/voices/domain/voice_source.dart';

/// Shared log of port calls, in call order, from [FakeStage] and [FakeVoice].
///
/// Entries are readable strings: `begin 0 meadow`, `scroll`, `animate EnterStep hedgehog`,
/// `wait 1000ms`, `caption Fox: text`, `clear`, `speak text`, `stop`; completions of pending
/// calls are logged as `done <entry>`.
class CallLog {
  final List<String> entries = [];

  void add(String entry) => entries.add(entry);

  /// The entries without the `done …` completions.
  List<String> get calls => [
        for (final e in entries)
          if (!e.startsWith('done ')) e
      ];
}

/// One [FakeVoice.speak] call.
class HeardLine {
  HeardLine(this.text, this.language, this.pitch, this.speed,
      {this.narrator = false});

  final String text;
  final String language;
  final double pitch;
  final double speed;
  final bool narrator;
  final Completer<void> done = Completer<void>();
}

/// A voice that records its lines. By default a line is spoken at once (in a microtask); with
/// [manual], the test completes it through [lines]. With [failing], every line throws.
class FakeVoice implements VoiceSource {
  FakeVoice(this.log, {this.manual = false, this.failing = false});

  final CallLog log;
  final bool manual;
  final bool failing;
  final List<HeardLine> lines = [];

  /// The lines of each [prepare] call.
  final List<List<SpokenLine>> prepared = [];
  var stops = 0;

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {
    prepared.add(lines.toList());
  }

  @override
  Future<void> speak(SpokenLine spoken) {
    final text = spoken.text;
    log.add('speak $text');
    final line = HeardLine(
        text, spoken.language, spoken.shape.pitch, spoken.shape.speed,
        narrator: spoken.narrator);
    lines.add(line);
    if (failing) return Future.error(const VoiceUnavailable('no engine'));
    if (!manual) line.done.complete();
    return line.done.future.then((_) => log.add('done speak $text'));
  }

  @override
  Future<void> stop() async {
    stops++;
    log.add('stop');
    for (final line in lines) {
      if (!line.done.isCompleted) line.done.complete();
    }
  }

  /// How often [pause] and [resume] were called.
  var pauses = 0;
  var resumes = 0;

  @override
  Future<void> pause() async {
    pauses++;
    log.add('pause voice');
  }

  @override
  Future<void> resume() async {
    resumes++;
    log.add('resume voice');
  }
}

/// The app's own voices of a test device: [present] packs, whose files can't be opened.
class FakeVoicePacks implements VoicePacks {
  FakeVoicePacks([this.present = const []]);

  final List<VoicePack> present;

  @override
  Future<List<VoicePack>> packs() async => present;

  @override
  Future<VoicePackFiles?> files(VoicePack pack) async => null;

  /// Licences registered (none are added).
  var licencesRegistered = 0;

  @override
  void registerLicences() => licencesRegistered++;
}

/// A build without the own voices (the tests of the system voice list).
final noVoicePacks = FakeVoicePacks();

/// The German and English own voices as bundled.
const thorstenPack = VoicePack(
  id: 'de-thorsten-medium',
  language: 'de-DE',
  label: 'Thorsten',
  credits: 'Thorsten-Voice (CC0) · Piper',
  version: 1,
);
const coriPack = VoicePack(
  id: 'en-hifi-tts-92-medium',
  language: 'en-US',
  label: 'Cori',
  credits: 'Cori Samuel, Hi-Fi TTS (NVIDIA, CC BY 4.0) · Piper',
  version: 1,
);

/// The voices section on a scrolling page, as the app's "Sound and speech" page shows it.
Widget voicesPage(Widget section) => Scaffold(
    body: SingleChildScrollView(
        key: const ValueKey('voiceSettingsScroll'), child: section));
