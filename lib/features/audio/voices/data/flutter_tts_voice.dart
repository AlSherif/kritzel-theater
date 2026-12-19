// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../domain/spoken_line.dart';
import '../domain/voice_choice.dart';
import '../domain/voice_source.dart';
import 'voice_catalog.dart';
import 'voice_preferences.dart';

/// [VoiceSource] over the platform's on-device text-to-speech (`flutter_tts`).
///
/// Per line it sets the language, then the voice [chooseVoice] picks from the device's voices
/// (read once and cached; read again when the family's choice isn't in the list, e.g. a Personal
/// Voice allowed meanwhile) and the family's preferred voice ([chooseLineVoice]: the narrator's
/// own voice for the narrator's lines while it is there), then pitch and rate (the role's speed
/// times the family's tempo, [applyTempo]); then it speaks and completes when the line has been
/// spoken. Every synthesized voice gets the line's role voice (pitch and speed, owner
/// 2026-12-18), the Personal Voice included (iOS applies the role pitch to it, lightly: the
/// owner's iPhone, 2026-12-19). Without a suitable local voice the platform's default voice for
/// the language speaks; a network voice is never set. It throws [VoiceUnavailable] when the
/// language isn't available, the engine doesn't answer within [setupTimeout], the engine reports
/// an error or speaking fails.
///
/// The adapter completes a line itself on [stop] and on the engine's error callback, because the
/// plugin doesn't complete a pending `speak` there on every platform (iOS never answers a stopped
/// line; Android answers 0 after a stop and never answers a failed line). It ignores the engine's
/// cancel callback: cancels only follow its own [stop], and they arrive late, when a next line
/// may already be playing.
class FlutterTtsVoice implements VoiceSource {
  FlutterTtsVoice({
    FlutterTts? tts,
    VoicePreferences? preferences,
    VoiceCatalog? catalog,
    this.setupTimeout = const Duration(seconds: 10),
  })  : _tts = tts ?? FlutterTts(),
        _preferences = preferences ?? VoicePreferences(),
        _catalogOverride = catalog;

  final FlutterTts _tts;
  final VoicePreferences _preferences;
  final VoiceCatalog? _catalogOverride;
  late final VoiceCatalog _catalog = _catalogOverride ?? VoiceCatalog(_tts);

  /// The device's voices, read on the first line (again while the list is empty).
  Future<List<VoiceOption>>? _voices;

  /// The last preferred voice the list was read again for.
  String? _reread;

  /// Longest wait for the engine while preparing a line (engine start, language, pitch, rate).
  final Duration setupTimeout;

  Future<void>? _setUp;
  Completer<void>? _line;

  /// Counts [stop] calls, so a line still being prepared when [stop] comes is not spoken.
  var _stops = 0;

  /// Completed (and replaced) by [stop], so a line being prepared ends at once.
  var _stopSignal = Completer<void>();

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async {
    final stops = _stops;
    try {
      await Future.any([
        _prepare(line.language, line.shape.pitch, line.shape.speed,
                narrator: line.narrator)
            .timeout(setupTimeout),
        _stopSignal.future,
      ]);
    } on VoiceUnavailable {
      rethrow;
    } on TimeoutException {
      // A slow engine start (or voice list) is tried again with the next line.
      _setUp = null;
      _voices = null;
      throw const VoiceUnavailable('text-to-speech engine did not answer');
    } on Object catch (error) {
      _setUp = null;
      _voices = null;
      throw VoiceUnavailable('text-to-speech setup failed: $error');
    }
    if (stops != _stops) return;

    // At most one line at a time: a new line ends the previous one.
    _finish(_line);
    final spoken = _line = Completer<void>();
    _tts.speak(line.text).then(
          (result) => result == 1
              ? _finish(spoken)
              : _finish(spoken,
                  error: VoiceUnavailable('speaking failed (result $result)')),
          onError: (Object error) => _finish(spoken,
              error: VoiceUnavailable('speaking failed: $error')),
        );
    return spoken.future;
  }

  @override
  Future<void> stop() async {
    _stops++;
    _stopSignal.complete();
    _stopSignal = Completer<void>();
    _finish(_line);
    try {
      await _tts.stop();
    } on Object {
      // Nothing to stop or no engine: the line is ended either way.
    }
  }

  Future<void> _prepare(String language, double pitch, double speed,
      {required bool narrator}) async {
    await (_setUp ??= _setUpOnce());
    if (await _tts.isLanguageAvailable(language) != true) {
      throw VoiceUnavailable('language $language not available');
    }
    if (await _tts.setLanguage(language) != 1) {
      throw VoiceUnavailable('language $language could not be set');
    }
    final voiceId = await _preferences.voiceFor(language);
    final narratorVoiceId =
        narrator ? await _preferences.narratorVoiceFor(language) : null;
    final preferredId = preferredVoiceFor(
        narrator: narrator, voiceId: voiceId, narratorVoiceId: narratorVoiceId);
    var voices = await (_voices ??= _catalog.voices());
    if (preferredId != null &&
        preferredId != _reread &&
        !voices.any((v) => v.id == preferredId)) {
      // A voice chosen after the list was read (a Personal Voice allowed meanwhile); once per
      // choice, so a voice that is gone doesn't cost a read per line.
      _reread = preferredId;
      voices = await (_voices = _catalog.voices());
    }
    // An empty list may be a failed read (engine still binding): read again next line.
    if (voices.isEmpty) _voices = null;
    final voice = chooseLineVoice(voices, language,
        narrator: narrator, voiceId: voiceId, narratorVoiceId: narratorVoiceId);
    if (voice != null) {
      // Set after the language (on iOS setLanguage clears the voice). If the engine refuses it,
      // its default voice for the language speaks.
      await _tts.setVoice({
        'name': voice.name,
        'locale': voice.locale,
        // iOS finds the voice by its identifier first (Android ignores it).
        'identifier': voice.id,
      });
    }
    // Plugin pitch range on both platforms: 0.5–2.0 (1.0 = normal), like `Voice.pitch`.
    await _tts.setPitch(pitch.clamp(0.5, 2.0));
    await _tts.setSpeechRate(
        speechRate(applyTempo(speed, await _preferences.tempo())));
  }

  Future<void> _setUpOnce() async {
    _tts.setErrorHandler((message) => _finish(_line,
        error: VoiceUnavailable('text-to-speech error: $message')));
    await _tts.awaitSpeakCompletion(true);
    // iOS only (the plugin ignores it elsewhere): the playback category keeps the show audible
    // with the silent switch on.
    await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, []);
  }

  void _finish(Completer<void>? line, {VoiceUnavailable? error}) {
    if (line == null || line.isCompleted) return;
    if (identical(line, _line)) _line = null;
    if (error == null) {
      line.complete();
    } else {
      line.completeError(error);
    }
  }
}

/// The plugin rate for the voice [speed] multiplier (1.0 = the platform's normal rate).
///
/// flutter_tts 4.2.5 uses one scale on both platforms, with 0.5 as the normal rate (checked in
/// its sources): Android multiplies the value by 2 for `TextToSpeech.setSpeechRate` (1.0 =
/// normal); iOS passes it to `AVSpeechUtterance.rate`, range 0.0–1.0 with the default rate
/// `AVSpeechUtteranceDefaultSpeechRate` = 0.5. So rate = 0.5 × speed, capped to 0.0–1.0 (on iOS
/// speed 2.0 is the platform's maximum rate).
@visibleForTesting
double speechRate(double speed) => (0.5 * speed).clamp(0.0, 1.0);
