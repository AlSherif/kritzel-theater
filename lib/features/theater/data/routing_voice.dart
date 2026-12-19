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

  /// The voice of a show on this device: the shared own voice, the device's text-to-speech.
  factory RoutingVoice.device() {
    final tts = FlutterTts();
    final catalog = VoiceCatalog(tts);
    final preferences = VoicePreferences();
    return RoutingVoice(
      neural: NeuralVoice.shared,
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

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {
    try {
      final own = <SpokenLine>[];
      for (final line in lines) {
        if (await _ownVoiceFor(line)) own.add(line);
      }
      await _neural.prepare(own);
    } on Object {
      // Preparing is a head start only; speak renders what is missing.
    }
  }

  @override
  Future<void> speak(SpokenLine line) async {
    if (await _ownVoiceFor(line)) {
      try {
        await _neural.speak(line);
        onRoute?.call(VoiceRoute.app);
        return;
      } on Object {
        _neuralFailed = true;
      }
    }
    await _system.speak(line);
    onRoute?.call(VoiceRoute.system);
  }

  @override
  Future<void> stop() async {
    await Future.wait([_neural.stop(), _system.stop()]);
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
    final device = needsDevice
        ? await (_deviceVoices ??= _systemVoices())
        : const <VoiceOption>[];
    // An empty list may be a failed read (engine still binding): read again next line.
    if (needsDevice && device.isEmpty) _deviceVoices = null;
    final choice = chooseLineVoice([...apps, ...device], line.language,
        narrator: line.narrator,
        voiceId: voiceId,
        narratorVoiceId: narratorVoiceId);
    return choice?.app ?? false;
  }
}
