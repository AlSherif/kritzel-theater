// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:kritzel_theater/features/audio/audio_model.dart'
    show SpokenLine, VoiceLimits, VoiceSource, VoiceUnavailable;

import 'page_port.dart';
import 'voice_choice.dart';

/// The family's sound settings of the player page: sound on or off, and the voice picked per
/// language (its `voiceURI`; none: the best local one, [chooseVoice]).
final class VoiceSettings {
  const VoiceSettings({this.sound = true, this.picked = const {}});

  final bool sound;

  /// Language code (`de`, `en`) → the picked voice's `voiceURI`.
  final Map<String, String> picked;

  VoiceSettings copyWith({bool? sound, Map<String, String>? picked}) =>
      VoiceSettings(sound: sound ?? this.sound, picked: picked ?? this.picked);
}

/// The stage's voice in a browser (plan web-stage-spike, Decision 7): the operating system's own
/// voices through the browser's speech synthesis, never a network voice. Per line the voice of
/// its language ([chooseVoice] over [voices]), the line's pitch and speed. With the sound off,
/// or no local voice for the line's language, it is unavailable ([VoiceUnavailable]) and the
/// stage plays the captions at its reading pace.
final class BrowserVoice implements VoiceSource {
  BrowserVoice(this._engine, List<BrowserVoiceInfo> voices, this._settings)
      : _voices = (() => voices);

  /// A voice that looks the browser's list up at every line ([voices]), so a list that
  /// arrives after the show started (Chrome lists the system's voices late) still speaks.
  BrowserVoice.live(this._engine, this._voices, this._settings);

  final SpeechEngine _engine;
  final List<BrowserVoiceInfo> Function() _voices;
  final VoiceSettings _settings;

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    if (!_settings.sound) throw const VoiceUnavailable('sound off');
    final code = line.language.toLowerCase().split(RegExp('[-_]')).first;
    final voice =
        chooseVoice(_voices(), line.language, picked: _settings.picked[code]);
    if (voice == null) {
      throw VoiceUnavailable('no voice on this computer for ${line.language}');
    }
    final shape = line.shape;
    final spoken = await _engine.speak(line.text,
        lang: voice.lang,
        voiceUri: voice.uri,
        pitch: shape.pitch.clamp(VoiceLimits.minPitch, VoiceLimits.maxPitch),
        rate: shape.speed.clamp(VoiceLimits.minSpeed, VoiceLimits.maxSpeed));
    if (!spoken) throw const VoiceUnavailable('the browser did not speak');
  }

  @override
  Future<void> stop() async => _engine.cancel();

  @override
  Future<void> pause() async => _engine.pause();

  @override
  Future<void> resume() async => _engine.resume();
}
