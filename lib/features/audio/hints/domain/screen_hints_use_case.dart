// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import '../../playback/playback_model.dart'
    show SoundClaim, SoundFocus, SoundUse;
import '../../voices/voices_model.dart'
    show NarratorSpeaker, SpokenLine, VoiceSource, VoiceUnavailable;
import 'hint_memory.dart';

/// One sentence or two a screen speaks to explain what to do there (plan screen-hints): its id
/// (the screen's, e.g. `scan.adjust`) and its text in the app's language.
final class HintLine {
  const HintLine(this.id, this.text);

  final String id;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is HintLine && other.id == id && other.text == text;

  @override
  int get hashCode => Object.hash(id, text);

  @override
  String toString() => 'HintLine($id)';
}

/// Speaks the screens' hints in the narrator's voice, one hint at a time (plan screen-hints,
/// Decisions 3–5).
///
/// [playFirstTime] plays a screen's hint by itself: only while hints are on, only the lines not
/// heard yet on this device, only while no dictation, recording or show holds the [SoundFocus]
/// (while another hint holds it, it waits for that one to end) and only while the screen is
/// still [shown]; the lines count as heard once they were spoken or stopped (not when the voice
/// failed). [play] plays a hint again when asked (the speaker button), but not into a dictation,
/// recording or show. Every hint claims the focus; it stops at once when anything else claims it,
/// or on [stop]. A voice that can't speak ([VoiceUnavailable]) makes [canSpeak] false: no error,
/// no hint by itself, and the button says so; a tap tries again, and a hint spoken makes it true
/// again (a cold engine may only be late).
///
/// Each hint gets a fresh voice from [voice] (one per show, like the theater's: a device voice
/// takes over the engine's callbacks when it is made).
final class ScreenHints {
  ScreenHints({
    required HintMemory memory,
    required SoundFocus focus,
    required VoiceSource Function() voice,
  })  : _memory = memory,
        _focus = focus,
        _voice = voice;

  final HintMemory _memory;
  final SoundFocus _focus;
  final VoiceSource Function() _voice;
  _Run? _current;
  var _canSpeak = true;

  /// The voice could speak the last time (false after it reported that it can't).
  bool get canSpeak => _canSpeak;

  /// [lines] are being spoken now.
  bool isPlaying(List<HintLine> lines) =>
      _current != null && _sameLines(_current!.lines, lines);

  /// Plays the lines of [lines] not heard yet, by themselves (see the class). Completes when they
  /// have been spoken or stopped; true when they started.
  Future<bool> playFirstTime(List<HintLine> lines, String language,
      {required bool Function() shown}) async {
    if (lines.isEmpty || !_canSpeak) return false;
    if (!await _memory.hintsOn()) return false;
    final unheard = <HintLine>[
      for (final line in lines)
        if (!await _memory.heard(line.id)) line,
    ];
    if (unheard.isEmpty) return false;
    while (true) {
      if (!shown()) return false;
      final holder = _focus.holder;
      if (holder == null) break;
      // A dictation, a recording or a show: no hint now (it plays the next time).
      if (holder.use != SoundUse.hint) return false;
      await _focus.changes.first;
      // Out of the focus's event first: claiming inside it would fire a second event there.
      await Future<void>.microtask(() {});
    }
    if (!_canSpeak) return false;
    if (!await _speak(unheard, language)) return true;
    for (final line in unheard) {
      try {
        await _memory.markHeard(line.id);
      } on Object {
        // Not remembered: it plays once more next time.
      }
    }
    return true;
  }

  /// Plays [lines] now (the speaker button), in place of any hint playing; not while a
  /// dictation, a recording or a show holds the focus (it would speak into the microphone or
  /// over the show).
  Future<void> play(List<HintLine> lines, String language) async {
    if (lines.isEmpty) return;
    final holder = _focus.holder;
    if (holder != null && holder.use != SoundUse.hint) return;
    await _speak(lines, language);
  }

  /// Stops the hint playing; with [lines], only when it is those.
  Future<void> stop([List<HintLine>? lines]) async {
    final run = _current;
    if (run == null) return;
    if (lines != null && !_sameLines(run.lines, lines)) return;
    await _end(run);
  }

  /// Claims the focus at once (before its first await), so a hint asked for later takes over.
  /// Completes with false when the voice failed, true when the lines were spoken or stopped.
  Future<bool> _speak(List<HintLine> lines, String language) async {
    final claim = _focus.claim(SoundUse.hint);
    final run = _Run(lines, _voice(), claim);
    _current = run;
    final lost = _focus.changes.listen((_) {
      if (!claim.held) unawaited(_end(run));
    });
    try {
      for (final line in lines) {
        if (run.stopped) break;
        await run.voice.speak(SpokenLine(
            text: line.text,
            language: language,
            speaker: const NarratorSpeaker()));
      }
      _canSpeak = true;
      return true;
    } on VoiceUnavailable {
      _canSpeak = false;
      return false;
    } on Object {
      // A hint never fails loudly; the button stays to try again.
      return false;
    } finally {
      // Not awaited: a broadcast subscription's cancel completes in the root zone.
      unawaited(lost.cancel());
      claim.release();
      if (identical(_current, run)) _current = null;
    }
  }

  Future<void> _end(_Run run) async {
    if (run.stopped) return;
    run.stopped = true;
    if (identical(_current, run)) _current = null;
    try {
      await run.voice.stop();
    } on Object {
      // Stopping a voice that already ended.
    }
    run.claim.release();
  }

  static bool _sameLines(List<HintLine> a, List<HintLine> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }
}

class _Run {
  _Run(this.lines, this.voice, this.claim);

  final List<HintLine> lines;
  final VoiceSource voice;
  final SoundClaim claim;
  var stopped = false;
}
