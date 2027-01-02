// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:kritzel_theater/core/pausable_timer.dart';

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
/// an error, speaking fails, or the engine never reports the line's end ([lineLimit]).
///
/// The adapter completes a line itself on [stop] and on the engine's error callback, because the
/// plugin doesn't complete a pending `speak` there on every platform (iOS never answers a stopped
/// line; Android answers 0 after a stop and never answers a failed line). It ignores the engine's
/// cancel callback: cancels only follow its own [stop], and they arrive late, when a next line
/// may already be playing.
///
/// [pause] uses the plugin's `pause` (plan player-pause; flutter_tts 4.2.5, read in its
/// sources): iOS holds the line at a word boundary and leaves the pending `speak` unanswered;
/// Android stops the engine, answers the pending `speak` with 0 and keeps the rest of the text
/// from the last word it reported (Android 8+, engines that report ranges). [resume] asks to
/// speak the same text again: iOS continues the held line, Android speaks its rest (or the
/// whole line where no word was reported). The adapter ignores the answer to the paused `speak`
/// and completes the line on the answer to the resumed one.
class FlutterTtsVoice implements VoiceSource {
  FlutterTtsVoice({
    FlutterTts? tts,
    VoicePreferences? preferences,
    VoiceCatalog? catalog,
    this.setupTimeout = const Duration(seconds: 10),
    this.lineLimit = longestLine,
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

  /// How long speaking a text may take, pauses not counted, before the engine counts as stuck.
  final Duration Function(String text) lineLimit;

  /// 30 s more than the slowest voice needs (half the normal rate: about 7 letters a second), so
  /// only an engine that never reports the end gets there, not a slow device.
  static Duration longestLine(String text) =>
      const Duration(seconds: 30) +
      const Duration(milliseconds: 200) * text.length;

  /// Runs while a line is spoken.
  PausableTimer? _limit;

  Future<void>? _setUp;
  Completer<void>? _line;

  /// The text last sent to the engine for the line being spoken ([_line]: the line, or its
  /// rest after a pause), and where in it the engine reported its current word: [resume]
  /// speaks on from there.
  String? _sent;
  var _wordAt = 0;

  /// Counts the engine's speak calls: only the answer to the latest one ends the line (the
  /// answer to a speak that a pause stopped is not its end).
  var _speaks = 0;

  /// Whether [pause] holds the voice, and what a line waiting to start waits for.
  var _paused = false;
  Completer<void>? _resumed;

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
    // A line asked for while paused starts when the show goes on (or never, after a stop).
    while (_paused) {
      await (_resumed ??= Completer<void>()).future;
      if (stops != _stops) return;
    }

    // At most one line at a time: a new line ends the previous one.
    _finish(_line);
    final spoken = _line = Completer<void>();
    _limit = PausableTimer(lineLimit(line.text), () {
      _finish(spoken,
          error: const VoiceUnavailable('the engine never ended the line'));
      _tts.stop().ignore();
    });
    _speakNow(spoken, line.text);
    return spoken.future;
  }

  /// Asks the engine to speak [text] for the line [spoken]; only the answer to the latest ask
  /// ends it.
  void _speakNow(Completer<void> spoken, String text) {
    final ask = ++_speaks;
    _sent = text;
    _wordAt = 0;
    _tts.speak(text).then(
      (result) {
        if (ask != _speaks) return;
        // Spoken to its end, also when it ended just as a pause came.
        if (result == 1) return _finish(spoken);
        // Held: the answer to the speak the pause stopped (Android: 0) is not the line's end.
        if (_paused) return;
        _finish(spoken,
            error: VoiceUnavailable('speaking failed (result $result)'));
      },
      onError: (Object error) {
        if (ask != _speaks || _paused) return;
        _finish(spoken, error: VoiceUnavailable('speaking failed: $error'));
      },
    );
  }

  /// Holds the line by stopping the engine; [resume] speaks its rest from the word the engine
  /// reported last (Android 8+ and iOS report every word; older Android engines report none,
  /// so the line starts again). Not the engine's own pause: flutter_tts' pause on Android
  /// cuts the rest by the previous utterance's word offset when it comes again before the
  /// resumed rest reported a word (words lost), and on iOS it holds only at the next word
  /// boundary, so a quick resume queued the whole line again behind the held one.
  @override
  Future<void> pause() async {
    if (_paused) return;
    _paused = true;
    _limit?.pause();
    if (_line == null) return;
    final ask = _speaks;
    try {
      await _tts.stop();
    } on Object {
      // Nothing to stop or no engine: resume speaks the rest either way.
    }
    // An answer sent before the stop (the line's real end) has come by now; what comes after
    // it is the stop's (iOS answers 1 to the stopped speak, Android 0) and is not the end.
    // Unless resume already asked again.
    if (ask == _speaks) _speaks++;
  }

  @override
  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    _limit?.resume();
    final waiting = _resumed;
    _resumed = null;
    waiting?.complete();
    final line = _line, sent = _sent;
    if (line == null || line.isCompleted || sent == null) return;
    final rest = sent.substring(_wordAt.clamp(0, sent.length));
    if (rest.trim().isEmpty) return _finish(line);
    _speakNow(line, rest);
  }

  @override
  Future<void> stop() async {
    _stops++;
    _paused = false;
    final waiting = _resumed;
    _resumed = null;
    waiting?.complete();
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
    // Where the line is, for a pause to go on from (plan player-pause).
    _tts.setProgressHandler((text, start, end, word) {
      if (text == _sent) _wordAt = start;
    });
    // iOS only (the plugin ignores it elsewhere): the playback category keeps the show audible
    // with the silent switch on.
    await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, []);
  }

  void _finish(Completer<void>? line, {VoiceUnavailable? error}) {
    if (line == null || line.isCompleted) return;
    if (identical(line, _line)) {
      _line = null;
      _sent = null;
      _limit?.cancel();
      _limit = null;
    }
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
