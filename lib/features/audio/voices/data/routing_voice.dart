// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../domain/spoken_line.dart';
import '../domain/voice_choice.dart';
import '../domain/voice_source.dart';
import 'flutter_tts_voice.dart';
import 'neural_voice.dart';
import 'voice_catalog.dart';
import 'voice_preferences.dart';

/// Which voice spoke a line.
enum VoiceRoute { app, system }

/// The theater's voice (ADR-0021): sends each line to the app's own voice ([NeuralVoice]) or to
/// the device's text-to-speech ([system]), as the family's choice says ([chooseLineVoice] over
/// the app voices and, when the family picked a system voice, the device's voices). It only
/// dispatches; the choice is the domain rule.
///
/// After the own voice fails once, the rest of the show speaks with the system voice (and the
/// runner shows timed captions if that fails too).
class RoutingVoice implements VoiceSource {
  RoutingVoice({
    required NeuralVoice neural,
    required VoiceSource system,
    VoicePreferences? preferences,
    Future<List<VoiceOption>> Function()? systemVoices,
  })  : _neural = neural,
        _system = system,
        _preferences = preferences ?? VoicePreferences(),
        _systemVoices = systemVoices ?? (() async => const []);

  /// The voice of a show on this device: the app's own voice [neural] (the one the app keeps),
  /// the device's text-to-speech.
  factory RoutingVoice.device(NeuralVoice neural) {
    final tts = FlutterTts();
    final catalog = VoiceCatalog(tts);
    final preferences = VoicePreferences();
    return RoutingVoice(
      neural: neural,
      system:
          FlutterTtsVoice(tts: tts, catalog: catalog, preferences: preferences),
      preferences: preferences,
      systemVoices: catalog.voices,
    );
  }

  /// Called with the route of every line spoken (integration tests: which voice spoke).
  @visibleForTesting
  static void Function(VoiceRoute route)? onRoute;

  final NeuralVoice _neural;
  final VoiceSource _system;
  final VoicePreferences _preferences;
  final Future<List<VoiceOption>> Function() _systemVoices;
  Future<List<VoiceOption>>? _deviceVoices;
  var _neuralFailed = false;
  String? _rereadFor;
  // Counts stop calls: a line or a prepare that started before a stop doesn't go on after it.
  var _stops = 0;

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {
    final stops = _stops;
    try {
      final own = <SpokenLine>[];
      for (final line in lines) {
        if (await _ownVoiceFor(line)) own.add(line);
        if (stops != _stops) return;
      }
      await _neural.prepare(own);
    } on Object {
      // Preparing is a head start only; speak renders what is missing.
    }
  }

  @override
  Future<void> speak(SpokenLine line) async {
    final stops = _stops;
    final own = await _ownVoiceFor(line);
    if (stops != _stops) return;
    if (own) {
      try {
        await _neural.speak(line);
        onRoute?.call(VoiceRoute.app);
        return;
      } on Object {
        _neuralFailed = true;
      }
      if (stops != _stops) return;
    }
    await _system.speak(line);
    onRoute?.call(VoiceRoute.system);
  }

  @override
  Future<void> stop() async {
    _stops++;
    await Future.wait([_neural.stop(), _system.stop()]);
  }

  /// Holds both voices: whichever speaks the current line holds it, and a line routed while
  /// paused waits in its voice.
  @override
  Future<void> pause() async {
    await Future.wait([_neural.pause(), _system.pause()]);
  }

  @override
  Future<void> resume() async {
    await Future.wait([_neural.resume(), _system.resume()]);
  }

  /// The family's choice for [line] is one of the app's own voices.
  Future<bool> _ownVoiceFor(SpokenLine line) async {
    if (_neuralFailed) return false;
    final List<VoiceOption> apps;
    try {
      apps = await _neural.options();
    } on Object {
      return false;
    }
    if (apps.isEmpty) return false;
    final voiceId = await _preferences.voiceFor(line.language);
    final narratorVoiceId = line.narrator
        ? await _preferences.narratorVoiceFor(line.language)
        : null;
    final preferred = preferredVoiceFor(
        narrator: line.narrator,
        voiceId: voiceId,
        narratorVoiceId: narratorVoiceId);
    final needsDevice = [voiceId, narratorVoiceId, preferred]
        .any((id) => id != null && !id.startsWith(VoiceOption.appVoicePrefix));
    var device = needsDevice
        ? await (_deviceVoices ??= _systemVoices())
        : const <VoiceOption>[];
    // A chosen system voice missing from the list may have come since it was read (e.g. a
    // Personal Voice allowed meanwhile): read once more (once per voice, like FlutterTtsVoice).
    final chosen = [voiceId, narratorVoiceId]
        .whereType<String>()
        .where((id) => !id.startsWith(VoiceOption.appVoicePrefix));
    final missing =
        chosen.where((id) => !device.any((voice) => voice.id == id)).join(' ');
    if (device.isNotEmpty && missing.isNotEmpty && missing != _rereadFor) {
      _rereadFor = missing;
      device = await (_deviceVoices = _systemVoices());
    }
    if (needsDevice && device.isEmpty) {
      // A failed read (engine still binding): the family chose a system voice, so the system
      // voice speaks this line; the list is read again for the next one.
      _deviceVoices = null;
      return false;
    }
    final choice = chooseLineVoice([...apps, ...device], line.language,
        narrator: line.narrator,
        voiceId: voiceId,
        narratorVoiceId: narratorVoiceId);
    return choice?.app ?? false;
  }
}
