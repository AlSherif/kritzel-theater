// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/screenshot_handover.dart';
import '../../test_driver/select_test_file.dart';

/// The device tests' screenshots go to the host driver one by one
/// (`integration_test/support/screenshot_handover.dart`, `test_driver/select_test_file.dart`), so
/// the answer with a file's result stays small (nightly run 53116952966).
void main() {
  final extensions = <String>[];
  final binding = ScreenshotHandoverBinding(
      register: (method, handler) => extensions.add(method));
  const channel = MethodChannel('plugins.flutter.io/integration_test');

  /// What the next screenshots contain, in order.
  final pictures = <List<int>>[];

  setUp(() {
    binding.reportData = null;
    pictures.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'captureScreenshot'
            ? Uint8List.fromList(pictures.removeAt(0))
            : null);
  });

  List<dynamic> waiting() =>
      binding.reportData?['screenshots'] as List<dynamic>? ?? const [];

  Future<Map<String, dynamic>> next([Object? saved]) async {
    final answer = await binding.nextScreenshot(
        nextScreenshotExtension, {if (saved != null) 'saved': '$saved'});
    return jsonDecode(answer.result!) as Map<String, dynamic>;
  }

  test('without a driver that fetches them, screenshots stay in the answer',
      () async {
    expect(extensions, [nextScreenshotExtension]);
    pictures.add([1, 2, 3]);
    expect(await binding.takeScreenshot('start'), [1, 2, 3]);
    await binding.handedOver(); // at once: nobody fetches
    expect(waiting().single, {
      'screenshotName': 'start',
      'bytes': [1, 2, 3],
    });
  });

  test('a screenshot leaves the app once the driver has saved it', () async {
    pictures.addAll([
      [1, 2, 255],
      [4],
    ]);
    // The driver asks before there is one, and gets it when it is taken.
    final asked = next();
    await binding.takeScreenshot('first');
    // A test that reports lines of its own keeps the list.
    binding.reportData = {
      ...?binding.reportData,
      'summary': ['a line']
    };
    await binding.takeScreenshot('second');
    final first = await asked;
    expect(first['name'], 'first');
    expect(base64Decode(first['png'] as String), [1, 2, 255]);
    expect(waiting(), hasLength(2), reason: 'not confirmed yet');
    expect(await next(), first, reason: 'not confirmed: handed over again');

    var done = false;
    final end = binding.handedOver().then((_) => done = true);
    final second = await next(first['id']);
    expect(second['name'], 'second');
    expect(waiting(), hasLength(1));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(done, isFalse, reason: 'the second is not saved yet');
    unawaited(next(second['id'])); // waits for a third
    await end;
    expect(binding.reportData, {
      'screenshots': <dynamic>[],
      'summary': ['a line'],
    });
  });

  test('a driver that stops saving does not hold the result back', () async {
    pictures.add([7]);
    await binding.takeScreenshot('late');
    await next();
    await binding.handedOver(patience: const Duration(milliseconds: 100));
    expect(waiting(), hasLength(1), reason: 'it goes with the answer');
  });

  group('the host driver', () {
    late HttpServer server;
    final confirmed = <String?>[];
    final shots = <Map<String, Object>>[];

    /// A VM service with one isolate that has the selection extension and hands over [shots].
    setUp(() async {
      confirmed.clear();
      shots.clear();
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.transform(WebSocketTransformer()).listen((socket) {
        socket.listen((message) {
          final call = jsonDecode(message as String) as Map<String, dynamic>;
          final params = call['params'] as Map<String, dynamic>? ?? const {};
          const isolate = {
            'type': '@Isolate',
            'id': 'isolates/1',
            'number': '1',
            'name': 'main',
            'isSystemIsolate': false,
          };
          final Object? result;
          switch (call['method']) {
            case 'getVM':
              result = {
                'type': 'VM',
                'isolates': [isolate],
                'isolateGroups': <Object>[],
              };
            case 'getIsolate':
              result = {
                ...isolate,
                'type': 'Isolate',
                'extensionRPCs': ['ext.kritzel.selectTestFile'],
              };
            case 'ext.kritzel.nextScreenshot':
              confirmed.add(params['saved'] as String?);
              if (shots.isEmpty) {
                unawaited(socket.close()); // the app is gone
                return;
              }
              result = shots.removeAt(0);
            default:
              result = {'type': 'Success'};
          }
          socket.add(jsonEncode(
              {'jsonrpc': '2.0', 'id': call['id'], 'result': result}));
        });
      });
    });
    tearDown(() => server.close(force: true));

    Future<TestFileSelection> select() =>
        TestFileSelection.start('http://127.0.0.1:${server.port}/', 'app_test');

    test('saves each screenshot, then confirms it, until the app is gone',
        () async {
      shots.addAll([
        {
          'id': 1,
          'name': 'a',
          'png': base64Encode([1, 2])
        },
        {
          'id': 2,
          'name': 'b',
          'png': base64Encode([3])
        },
      ]);
      final saved = <String, List<int>>{};
      final selection = await select();
      await selection.saveScreenshots((name, png) async => saved[name] = png);
      expect(saved, {
        'a': [1, 2],
        'b': [3],
      });
      expect(confirmed, [null, '1', '2']);
      expect(await selection.exitOf(selection.current.id!), isTrue,
          reason: 'the connection closed');
    });

    test('a screenshot that cannot be saved is an error', () async {
      shots.add({
        'id': 1,
        'name': 'a',
        'png': base64Encode([1])
      });
      final selection = await select();
      await expectLater(
          selection.saveScreenshots((name, png) async =>
              throw const FileSystemException('disk full')),
          throwsA(isA<FileSystemException>()));
      expect(confirmed, [null]);
    });
  });
}
