// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/dictation.dart';

/// The dictation of this device: one [DictationChannel] on iOS and Android (the channel has one
/// Dart handler), [NoDictation] elsewhere.
Dictation deviceDictation() => !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android)
    ? _device ??= DictationChannel()
    : const NoDictation();

DictationChannel? _device;

/// [Dictation] over the runners' method channel `kritzel/audio/dictation`
/// (`ios/Runner/AudioDictationChannel.swift`, `android/…/AudioDictationChannel.kt`; native code
/// home rule, architecture §8; ADR-0024).
///
/// Dart → native: `availability {language}` → `onDevice | deviceService | none`;
/// `route {language, onDeviceOnly}` → the recognizer `start` would use (`onDevice`,
/// `deviceService` or `none`; for the integration test's native check); `start {language,
/// onDeviceOnly, session}` (fails with the codes `permissionDenied`, `unavailable`, `failed`);
/// `stop`. Native → Dart on the same channel: `text {session, text, final}`, `error {session,
/// code}`, `done {session}`. Events of an older session are ignored. Neither side logs text.
///
/// A missing or failing channel counts as [DictationAvailability.none].
class DictationChannel implements Dictation {
  DictationChannel([MethodChannel? channel])
      : _channel = channel ?? const MethodChannel('kritzel/audio/dictation') {
    _channel.setMethodCallHandler(_onNative);
  }

  final MethodChannel _channel;
  int _session = 0;
  StreamController<DictationText>? _listening;
  String _heard = '';

  @override
  Future<DictationAvailability> availability(String language) async {
    try {
      return _availability(await _channel
          .invokeMethod<String>('availability', {'language': language}));
    } on Object {
      return DictationAvailability.none;
    }
  }

  /// What `start` would use for [language] on this device (the native check of ADR-0024:
  /// [onDeviceOnly] never answers [DictationAvailability.deviceService]).
  @visibleForTesting
  Future<DictationAvailability> route(String language,
      {required bool onDeviceOnly}) async {
    try {
      return _availability(await _channel.invokeMethod<String>(
          'route', {'language': language, 'onDeviceOnly': onDeviceOnly}));
    } on Object {
      return DictationAvailability.none;
    }
  }

  static DictationAvailability _availability(String? name) =>
      DictationAvailability.values.firstWhere((value) => value.name == name,
          orElse: () => DictationAvailability.none);

  @override
  Stream<DictationText> listen(String language, {bool onDeviceOnly = true}) {
    unawaited(_end());
    final session = ++_session;
    _heard = '';
    late final StreamController<DictationText> controller;
    controller = StreamController<DictationText>(
      onListen: () async {
        try {
          await _channel.invokeMethod<void>('start', {
            'language': language,
            'onDeviceOnly': onDeviceOnly,
            'session': session,
          });
        } on PlatformException catch (error) {
          _fail(session, error.code);
        } on Object {
          _fail(session, 'unavailable');
        }
      },
      onCancel: () {
        if (_session == session && identical(_listening, controller)) {
          _listening = null;
          unawaited(_stopNative());
        }
      },
    );
    _listening = controller;
    return controller.stream;
  }

  @override
  Future<void> stop() => _stopNative();

  Future<void> _stopNative() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on Object {
      // Nothing listens.
    }
  }

  /// Ends the current session's stream (a new `listen` replaces it).
  Future<void> _end() async {
    final listening = _listening;
    _listening = null;
    if (listening == null) return;
    await _stopNative();
    await listening.close();
  }

  void _fail(int session, String? code) {
    final listening = _listening;
    if (session != _session || listening == null) return;
    _listening = null;
    listening.addError(DictationFailure(_problem(code)));
    unawaited(listening.close());
  }

  static DictationProblem _problem(String? code) =>
      DictationProblem.values.firstWhere((value) => value.name == code,
          orElse: () => DictationProblem.failed);

  Future<Object?> _onNative(MethodCall call) async {
    final arguments = call.arguments;
    if (arguments is! Map || arguments['session'] != _session) return null;
    final listening = _listening;
    if (listening == null) return null;
    switch (call.method) {
      case 'text':
        final text = arguments['text'];
        if (text is! String) return null;
        _heard = text;
        listening.add(DictationText(text, isFinal: arguments['final'] == true));
      case 'error':
        // Speech that was heard before the recognizer gave up still counts.
        if (_heard.isNotEmpty) {
          _listening = null;
          listening.add(DictationText(_heard, isFinal: true));
          unawaited(listening.close());
        } else {
          _fail(_session, arguments['code'] as String?);
        }
      case 'done':
        _listening = null;
        unawaited(listening.close());
    }
    return null;
  }
}
