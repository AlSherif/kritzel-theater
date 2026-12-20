// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The native half of ADR-0024's guarantee, read from the runners' sources (the integration
/// test `dictation_test.dart` checks the same on a device through the channel's `route`): on the
/// device only unless the app passed `onDeviceOnly: false`, and nothing logged or sent by the
/// channel itself.
void main() {
  final swift =
      File('ios/Runner/AudioDictationChannel.swift').readAsStringSync();
  final kotlin = File('android/app/src/main/kotlin/app/kritzeltheater/'
          'kritzel_theater/AudioDictationChannel.kt')
      .readAsStringSync();

  /// The source without comment lines.
  String code(String source) => source.split('\n').where((line) {
        final trimmed = line.trimLeft();
        return !trimmed.startsWith('//') &&
            !trimmed.startsWith('*') &&
            !trimmed.startsWith('/**');
      }).join('\n');

  group('iOS', () {
    final source = code(swift);

    test('the request requires on-device recognition on the on-device route',
        () {
      expect(
          source, contains('request.requiresOnDeviceRecognition = onDevice'));
      expect(source, contains('try next.start(onDevice: route == .onDevice)'));
    });

    test('Apple\'s service only when the app said onDeviceOnly: false', () {
      expect(source, contains('(arguments["onDeviceOnly"] as? Bool) ?? true'));
      // The only place that returns Apple's service as the route.
      final returns =
          source.split('\n').where((line) => line.contains('? .deviceService'));
      expect(returns, hasLength(1));
      expect(returns.single, contains('!onDeviceOnly &&'));
      expect(source, isNot(contains('requiresOnDeviceRecognition = false')));
    });

    test('logs nothing and opens no connection', () {
      for (final call in [
        'print(',
        'NSLog',
        'os_log',
        'Logger(',
        'URLSession'
      ]) {
        expect(source, isNot(contains(call)), reason: call);
      }
    });
  });

  group('Android', () {
    final source = code(kotlin);

    test('on the device only with createOnDeviceSpeechRecognizer', () {
      expect(source, contains('Route.ON_DEVICE -> if'));
      expect(
          source,
          contains(
              'SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)'));
      // "Prefer offline" is no guarantee and isn't used.
      expect(source, isNot(contains('EXTRA_PREFER_OFFLINE')));
    });

    test('the device service only on its route, and only when allowed', () {
      final service = RegExp(r'createSpeechRecognizer\(').allMatches(source);
      expect(service, hasLength(1));
      final line = source.substring(0, service.single.start).split('\n').last;
      expect(line.trim(), startsWith('Route.DEVICE_SERVICE ->'));
      expect(source, contains('!onDeviceOnly && SpeechRecognizer'));
      expect(
          source, contains('call.argument<Boolean>("onDeviceOnly") != false'));
    });

    test('logs nothing and opens no connection', () {
      for (final call in ['Log.', 'println(', 'HttpURLConnection', 'URL(']) {
        expect(source, isNot(contains(call)), reason: call);
      }
    });
  });
}
