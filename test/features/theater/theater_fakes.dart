// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/domain/spoken_line.dart';
import 'package:kritzel_theater/features/theater/domain/stage_port.dart';
import 'package:kritzel_theater/features/theater/domain/voice_packs.dart';
import 'package:kritzel_theater/features/theater/domain/voice_source.dart';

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

/// A stage that records its calls. By default every visual ends at once (in a microtask); with
/// [manual], each returns a pending future the test completes through [pending].
class FakeStage implements StagePort {
  FakeStage(this.log, {this.manual = false, this.failOn});

  final CallLog log;
  final bool manual;

  /// Makes the call whose log entry equals this string fail with a [StateError].
  final String? failOn;

  /// Pending calls (manual mode), by log entry, in call order.
  final Map<String, Completer<void>> pending = {};

  /// Every caption shown, in order.
  final List<Caption> captions = [];

  Future<void> _visual(String entry) {
    log.add(entry);
    if (entry == failOn) {
      return Future.error(StateError('stage failed: $entry'));
    }
    if (!manual) return Future(() => log.add('done $entry'));
    final completer = Completer<void>();
    pending[entry] = completer;
    return completer.future.then((_) => log.add('done $entry'));
  }

  /// Completes the pending call [entry] (manual mode).
  void finish(String entry) => pending.remove(entry)!.complete();

  @override
  Future<void> beginScene(int index, Scene scene) =>
      _visual('begin $index ${scene.id}');

  @override
  Future<void> scroll(Travel travel) => _visual('scroll');

  @override
  Future<void> animate(TimelineStep step) => _visual(switch (step) {
        EnterStep(:final role) => 'animate EnterStep ${role.value}',
        ExitStep(:final role) => 'animate ExitStep ${role.value}',
        MoveStep(:final role) => 'animate MoveStep ${role.value}',
        GestureStep(:final role) => 'animate ${step.runtimeType} ${role.value}',
        _ => 'animate unexpected ${step.runtimeType}',
      });

  @override
  Future<void> effect(TimelineStep step) => _visual(switch (step) {
        StageEffectStep(:final kind) => 'effect ${kind.name}',
        StageEffectEnd(:final kind) => 'effect end ${kind?.name ?? 'all'}',
        _ => 'effect unexpected ${step.runtimeType}',
      });

  @override
  Future<void> wait(Duration duration) =>
      _visual('wait ${duration.inMilliseconds}ms');

  @override
  void showCaption(Caption caption) {
    captions.add(caption);
    log.add('caption ${caption.speakerName ?? 'narrator'}: ${caption.text}');
  }

  @override
  void clearCaption() => log.add('clear');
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
        text, spoken.language, spoken.voice.pitch, spoken.voice.speed,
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
}

/// The app's own voices of a test device: [present] packs, whose files can't be opened.
class FakeVoicePacks implements VoicePacks {
  FakeVoicePacks([this.present = const []]);

  final List<VoicePack> present;

  @override
  Future<List<VoicePack>> packs() async => present;

  @override
  Future<VoicePackFiles?> files(VoicePack pack) async => null;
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
