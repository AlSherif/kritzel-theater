// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Host side of `flutter drive`: saves every screenshot an integration test takes as
/// `$SCREENSHOT_DIR/<name>.png` (default `build/screenshots`), so CI can upload them, and appends
/// the lines a test reports under `summary` in its report data to `$SCREENSHOT_DIR/results.txt`
/// (shown in the job summary).
Future<void> main() async {
  final dir = Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots';
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('$dir/$name.png');
      await file.create(recursive: true);
      await file.writeAsBytes(bytes);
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
