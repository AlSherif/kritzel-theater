// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

import 'select_test_file.dart';

/// Host side of `flutter drive`: saves every screenshot an integration test takes as
/// `$SCREENSHOT_DIR/<name>.png` (default `build/screenshots`), so CI can upload them (with
/// `KRITZEL_TEST_FILE` as soon as it is taken, otherwise with the file's result), and appends
/// the lines a test reports under `summary` in its report data to `$SCREENSHOT_DIR/results.txt`
/// (shown in the job summary).
///
/// With `KRITZEL_TEST_FILE` set (e.g. `app_test`), the app is the one built from
/// `integration_test/suite_entry.dart` (CI builds it once per job and runs every file on it with
/// `flutter drive --use-application-binary`): the driver first selects that test file in the app
/// and keeps it selected if the app restarts during the drive, reading the results from the run
/// that completes (`select_test_file.dart`). Without it the app is the test file itself, as with
/// `flutter drive --target=integration_test/<file>`.
Future<void> main() async {
  final dir = Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots';
  final testFile = Platform.environment['KRITZEL_TEST_FILE'] ?? '';
  Future<void> save(String name, List<int> png) async {
    final file = File('$dir/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png);
  }

  final driver = testFile.isEmpty
      ? null
      : await selectTestFileOrExit(
          Platform.environment['VM_SERVICE_URL'] ?? '', testFile,
          onScreenshot: save);
  await integrationDriver(
    driver: driver,
    onScreenshot: (name, bytes, [args]) async {
      await save(name, bytes);
      return true;
    },
    responseDataCallback: (data) async {
      final summary = data?['summary'];
      if (summary is! List || summary.isEmpty) return;
      final file = File('$dir/results.txt');
      await file.create(recursive: true);
      await file.writeAsString(summary.map((line) => '  $line\n').join(),
          mode: FileMode.append);
    },
    writeResponseOnFailure: true,
  );
}
