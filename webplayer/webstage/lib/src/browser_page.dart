// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'page_port.dart';
import 'voice_choice.dart';

/// The page port in a browser (plan web-stage-spike): files by `fetch` from the page's own
/// folder, the address's fragment, `speechSynthesis` and the Performance API. Imported only by
/// `main.dart`: the tests use a fake.
final class BrowserPage implements StagePage {
  BrowserPage() {
    web.window.addEventListener(
        'hashchange',
        ((web.Event _) {
          _fragments.add(fragment);
        }).toJS);
    web.window.speechSynthesis.addEventListener(
        'voiceschanged',
        ((web.Event _) {
          _voicesChanged.add(null);
        }).toJS);
  }

  final _fragments = StreamController<String>.broadcast();
  final _voicesChanged = StreamController<void>.broadcast();

  @override
  Stream<void> get voicesChanged => _voicesChanged.stream;
  late final _speech = _BrowserSpeech();

  @override
  Future<Uint8List> fetch(String path) async {
    final response = await web.window.fetch(path.toJS).toDart;
    if (!response.ok) {
      throw StateError('$path: ${response.status} ${response.statusText}');
    }
    final buffer = await response.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  @override
  String get fragment => web.window.location.hash;

  @override
  Stream<String> get fragmentChanges => _fragments.stream;

  @override
  void showFragment(String fragment) {
    if (web.window.location.hash == fragment) return;
    // replaceState: no history entry per story, and no hashchange back into the player.
    web.window.history.replaceState(null, '', fragment);
  }

  @override
  Future<List<BrowserVoiceInfo>> voices() async {
    final synthesis = web.window.speechSynthesis;
    var list = synthesis.getVoices().toDart;
    if (list.isEmpty) {
      // Chrome lists its voices only after `voiceschanged`.
      final changed = Completer<void>();
      synthesis.addEventListener(
          'voiceschanged',
          ((web.Event _) {
            if (!changed.isCompleted) changed.complete();
          }).toJS);
      await changed.future
          .timeout(const Duration(seconds: 3), onTimeout: () {});
      list = synthesis.getVoices().toDart;
    }
    return [
      for (final v in list)
        BrowserVoiceInfo(
            name: v.name,
            uri: v.voiceURI,
            lang: v.lang,
            local: v.localService,
            isDefault: v.default_),
    ];
  }

  @override
  SpeechEngine get speech => _speech;

  @override
  double now() => web.window.performance.now();

  @override
  List<({String url, int transferred, int encoded})> resources() => [
        for (final entry
            in web.window.performance.getEntriesByType('resource').toDart)
          if (entry.isA<web.PerformanceResourceTiming>())
            (
              url: entry.name,
              transferred:
                  (entry as web.PerformanceResourceTiming).transferSize,
              encoded: entry.encodedBodySize,
            ),
      ];

  @override
  String get browser {
    final agent = web.window.navigator.userAgent;
    if (agent.contains('Firefox/')) return 'Firefox';
    if (agent.contains('Edg/')) return 'Edge';
    if (agent.contains('Chrome/')) return 'Chrome';
    if (agent.contains('Safari/')) return 'Safari';
    return agent;
  }

  @override
  Future<bool> postResult(String json) async {
    try {
      final response = await web.window
          .fetch(
              '/result'.toJS,
              web.RequestInit(
                  method: 'POST',
                  body: json.toJS,
                  headers: {'content-type': 'application/json'}.jsify()!
                      as web.HeadersInit))
          .toDart;
      return response.ok;
    } on Object {
      return false;
    }
  }
}

/// `speechSynthesis`: one utterance at a time.
final class _BrowserSpeech implements SpeechEngine {
  web.SpeechSynthesis get _synthesis => web.window.speechSynthesis;

  @override
  Future<bool> speak(String text,
      {required String lang,
      required String voiceUri,
      required double pitch,
      required double rate}) {
    final done = Completer<bool>();
    final utterance = web.SpeechSynthesisUtterance(text)
      ..lang = lang
      ..pitch = pitch
      ..rate = rate;
    for (final voice in _synthesis.getVoices().toDart) {
      if (voice.voiceURI == voiceUri) {
        utterance.voice = voice;
        break;
      }
    }
    utterance.onend = ((web.Event _) {
      if (!done.isCompleted) done.complete(true);
    }).toJS;
    utterance.onerror = ((web.SpeechSynthesisErrorEvent event) {
      // Cancelled by the stage (stop, close) counts as finished.
      final cancelled =
          event.error == 'interrupted' || event.error == 'canceled';
      if (!done.isCompleted) done.complete(cancelled);
    }).toJS;
    // Held until it is done: Chrome may otherwise collect a speaking utterance and never
    // fire its end. A line that never ends is given up after a generous reading time, which
    // starts again when a held line goes on (a pause never gives it up).
    _speaking.add(utterance);
    _synthesis.speak(utterance);
    final limit = Duration(
        milliseconds:
            10000 + (text.length * 200 / rate.clamp(0.25, 4)).round());
    void arm() {
      _limit?.cancel();
      _limit = Timer(limit, () {
        _synthesis.cancel();
        if (!done.isCompleted) done.complete(false);
      });
    }

    _armLimit = arm;
    if (!_paused) arm();
    return done.future.whenComplete(() {
      if (identical(_armLimit, arm)) {
        _limit?.cancel();
        _limit = null;
        _armLimit = null;
      }
      _speaking.remove(utterance);
    });
  }

  final _speaking = <web.SpeechSynthesisUtterance>{};
  var _paused = false;
  void Function()? _armLimit;

  /// The limit of the line being spoken; a pause cancels it and [resume] starts it again.
  Timer? _limit;

  @override
  void cancel() {
    _paused = false;
    _synthesis.cancel();
  }

  @override
  void pause() {
    _paused = true;
    _limit?.cancel();
    _synthesis.pause();
  }

  @override
  void resume() {
    if (!_paused) return;
    _paused = false;
    _synthesis.resume();
    _armLimit?.call();
  }
}
