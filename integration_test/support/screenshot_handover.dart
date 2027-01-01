// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// The VM service extension through which the host driver fetches the screenshots one by one
/// while a test file runs (`test_driver/select_test_file.dart`).
///
/// A call answers as soon as a screenshot waits, with its `id`, its `name` and the picture as
/// Base64 (`png`). The next call confirms it with the param `saved` (its id), which drops it in
/// the app; a screenshot that isn't confirmed is handed over again.
const nextScreenshotExtension = 'ext.kritzel.nextScreenshot';

/// The integration test binding whose screenshots go to the host driver as they are taken.
///
/// `integration_test` keeps every screenshot of a file in [reportData] and sends them all in
/// the one answer that also carries the tests' result, each picture as a JSON list of numbers.
/// For `library_views_test` (20 pictures, 87 MB on an iPhone) that is a message of more than
/// 300 million characters, for which the app and the development service between it and the
/// driver take over 4 GB: a CI runner was busy with it for so long that the result never
/// arrived (nightly run 53116952966). Here a picture leaves the app once the driver has saved
/// it, and the answer carries only the result.
///
/// What the driver has not fetched stays in [reportData] and goes with the answer as before, so
/// a run without such a driver (`flutter drive` with a test file as its target) loses nothing.
class ScreenshotHandoverBinding extends IntegrationTestWidgetsFlutterBinding {
  /// [register] adds the service extension (tests pass their own).
  ScreenshotHandoverBinding({
    void Function(String method, ServiceExtensionHandler handler) register =
        registerExtension,
  }) {
    register(nextScreenshotExtension, nextScreenshot);
    // Declared after the binding's own (which releases the answer), so it runs before it.
    tearDownAll(handedOver);
  }

  final _ids = Expando<int>();
  var _lastId = 0;
  var _driverFetches = false;
  var _changed = Completer<void>();

  List<dynamic> get _waiting =>
      reportData?['screenshots'] as List<dynamic>? ?? const [];

  void _notify() {
    _changed.complete();
    _changed = Completer<void>();
  }

  @override
  Future<List<int>> takeScreenshot(String screenshotName,
      [Map<String, Object?>? args]) async {
    final png = await super.takeScreenshot(screenshotName, args);
    _notify();
    return png;
  }

  /// Answers [nextScreenshotExtension].
  Future<ServiceExtensionResponse> nextScreenshot(
      String method, Map<String, String> params) async {
    _driverFetches = true;
    final saved = int.tryParse(params['saved'] ?? '');
    if (saved != null) {
      _waiting.removeWhere((shot) => _ids[shot as Object] == saved);
      _notify();
    }
    while (_waiting.isEmpty) {
      await _changed.future;
    }
    final shot = _waiting.first as Map<String, dynamic>;
    final id = _ids[shot] ??= ++_lastId;
    return ServiceExtensionResponse.result(jsonEncode({
      'id': id,
      'name': shot['screenshotName'],
      'png': base64Encode((shot['bytes'] as List<dynamic>).cast<int>()),
    }));
  }

  /// Waits until the driver has saved every screenshot, if it fetches them at all; gives up
  /// when none was saved for [patience] (the rest then goes with the answer).
  Future<void> handedOver(
      {Duration patience = const Duration(seconds: 60)}) async {
    while (_driverFetches && _waiting.isNotEmpty) {
      final left = _waiting.length;
      final clock = Stopwatch()..start();
      while (_waiting.length >= left) {
        final wait = patience - clock.elapsed;
        if (wait <= Duration.zero) return;
        await _changed.future.timeout(wait, onTimeout: () {});
      }
    }
  }
}
