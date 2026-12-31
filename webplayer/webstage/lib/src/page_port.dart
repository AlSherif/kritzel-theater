// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'voice_choice.dart';

/// What the player needs from the page it runs in (plan web-stage-spike): its files, its
/// address's fragment, the operating system's voices and the page's own measurements. The
/// browser fills it (`browser_page.dart`, imported only by `main.dart`); the tests a fake.
abstract interface class StagePage {
  /// The bytes of the bundle file at [path], relative to the page (same origin only).
  Future<Uint8List> fetch(String path);

  /// The address's fragment (`#story-<id>`), empty for none.
  String get fragment;

  /// Every later change of [fragment].
  Stream<String> get fragmentChanges;

  /// Writes [fragment] into the address (no reload).
  void showFragment(String fragment);

  /// The voices the browser lists (all of them; [chooseVoice] keeps only local ones).
  Future<List<BrowserVoiceInfo>> voices();

  /// Fires when the browser's list of voices changes (Chrome lists its network voices first
  /// and the system's own ones a moment later).
  Stream<void> get voicesChanged;

  /// The speech engine the voices speak through.
  SpeechEngine get speech;

  /// Milliseconds since the page started loading.
  double now();

  /// The files the page loaded so far: address, bytes transferred and encoded size.
  List<({String url, int transferred, int encoded})> resources();

  /// A short name of the browser (from its user agent).
  String get browser;

  /// Sends a measured run's result to the local measuring server (`POST /result`); false when
  /// no such server answers.
  Future<bool> postResult(String json);
}

/// The browser's speech synthesis, as narrow as the voice needs it.
abstract interface class SpeechEngine {
  /// Speaks [text] with the voice [voiceUri] in [lang] at [pitch] (0..2) and [rate] (0.1..10);
  /// completes when it was spoken, cancelled or failed (false).
  Future<bool> speak(String text,
      {required String lang,
      required String voiceUri,
      required double pitch,
      required double rate});

  /// Ends the current utterance and drops queued ones; a held engine is no longer held.
  void cancel();

  /// Holds the current utterance, and one asked for meanwhile, until [resume] (plan
  /// player-pause).
  void pause();

  /// Goes on after [pause].
  void resume();
}
