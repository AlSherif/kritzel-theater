// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_channel.dart';
import 'package:kritzel_theater/features/audio/dictation/domain/dictation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kritzel/audio/dictation');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? Function(MethodCall call)? answer;

  setUp(() {
    calls.clear();
    answer = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer?.call(call);
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// Sends a call from the "native side" to the Dart handler.
  Future<void> fromNative(String method, Map<String, Object?> arguments) =>
      messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, arguments)),
          (_) {});

  test('reads the availability per language', () async {
    answer = (call) =>
        call.arguments['language'] == 'de-DE' ? 'onDevice' : 'deviceService';
    final dictation = DictationChannel();
    expect(
        await dictation.availability('de-DE'), DictationAvailability.onDevice);
    expect(await dictation.availability('en-US'),
        DictationAvailability.deviceService);
  });

  test('a missing channel or an unknown answer counts as none', () async {
    messenger.setMockMethodCallHandler(channel, null);
    expect(await DictationChannel().availability('de-DE'),
        DictationAvailability.none);
    messenger.setMockMethodCallHandler(channel, (_) async => 'cloud');
    expect(await DictationChannel().availability('de-DE'),
        DictationAvailability.none);
  });

  test('starts on-device only by default and streams partial and final text',
      () async {
    final dictation = DictationChannel();
    final heard = <DictationText>[];
    final done = dictation.listen('en-US').forEach(heard.add);
    await pumpEventQueue();
    final start = calls.singleWhere((call) => call.method == 'start');
    expect(start.arguments,
        {'language': 'en-US', 'onDeviceOnly': true, 'session': 1});

    await fromNative(
        'text', {'session': 1, 'text': 'A dragon', 'final': false});
    await fromNative(
        'text', {'session': 1, 'text': 'A dragon flies', 'final': true});
    await fromNative('done', {'session': 1});
    await done;
    expect(heard, const [
      DictationText('A dragon', isFinal: false),
      DictationText('A dragon flies', isFinal: true),
    ]);
  });

  test('passes the device service route on', () async {
    final dictation = DictationChannel();
    final subscription =
        dictation.listen('de-DE', onDeviceOnly: false).listen((_) {});
    await pumpEventQueue();
    expect(calls.singleWhere((call) => call.method == 'start').arguments,
        containsPair('onDeviceOnly', false));
    await subscription.cancel();
    expect(calls.last.method, 'stop');
  });

  test('a refused start fails with its problem', () async {
    answer = (call) => call.method == 'start'
        ? throw PlatformException(code: 'permissionDenied')
        : null;
    await expectLater(
        DictationChannel().listen('de-DE'),
        emitsError(isA<DictationFailure>().having(
            (f) => f.problem, 'problem', DictationProblem.permissionDenied)));
  });

  test('an error after some speech ends with what was heard', () async {
    final dictation = DictationChannel();
    final heard = <DictationText>[];
    final done = dictation.listen('de-DE').forEach(heard.add);
    await pumpEventQueue();
    await fromNative(
        'text', {'session': 1, 'text': 'Ein Drache', 'final': false});
    await fromNative('error', {'session': 1, 'code': 'failed'});
    await done;
    expect(heard.last, const DictationText('Ein Drache', isFinal: true));
  });

  test('an error without speech fails, and old sessions are ignored', () async {
    final dictation = DictationChannel();
    final first = dictation.listen('de-DE').drain<void>();
    await pumpEventQueue();
    final second = dictation.listen('de-DE');
    final errors = expectLater(
        second,
        emitsError(isA<DictationFailure>()
            .having((f) => f.problem, 'problem', DictationProblem.noSpeech)));
    await pumpEventQueue();
    await first;
    // The first session's late text goes nowhere.
    await fromNative('text', {'session': 1, 'text': 'old', 'final': true});
    await fromNative('error', {'session': 2, 'code': 'noSpeech'});
    await errors;
  });
}
