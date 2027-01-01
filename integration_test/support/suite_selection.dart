// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'screenshot_handover.dart';

/// The VM service extension the host driver calls to pick the test file
/// (`test_driver/select_test_file.dart`).
const selectTestFileExtension = 'ext.kritzel.selectTestFile';

/// Runs one test file's `main`, chosen by the host driver through the VM service extension
/// [selectTestFileExtension] (param `file`: the file name without `.dart`), before any test
/// binding exists.
///
/// The entry `integration_test/suite_entry.dart` (written by `.github/scripts/write_test_entry.sh`)
/// imports every test file and calls this with their `main`s, so the app is built once per CI
/// job and each `flutter drive --use-application-binary` run picks its file at run time. The
/// selected `main` creates the binding and declares its tests in one synchronous step: the
/// binding's first declaration schedules the run of all declared tests in the next event-loop
/// turn, so tests declared later would never run.
///
/// An unknown name gets an error response listing the known names, and the wait goes on; a
/// second selection gets an error. Without a selection within [timeout] it declares one failing
/// test, so a run without the host step fails quickly instead of hanging.
void runSelectedTestFile(
  Map<String, void Function()> files, {
  Duration timeout = const Duration(seconds: 120),
}) {
  var selected = false;
  final fallback = Timer(timeout, () {
    if (selected) return;
    selected = true;
    IntegrationTestWidgetsFlutterBinding.ensureInitialized();
    // A widget test, not a plain test: the integration binding reports only those to the driver.
    testWidgets(
      'no test file selected (KRITZEL_TEST_FILE not set for the driver)',
      (tester) async {
        fail(
          'No test file was selected through $selectTestFileExtension within '
          '${timeout.inSeconds}s. Run the entry with test_driver/integration_test.dart and '
          'KRITZEL_TEST_FILE set to one of: ${files.keys.join(', ')}.',
        );
      },
    );
  });
  registerExtension(selectTestFileExtension, (method, params) async {
    if (selected) {
      return ServiceExtensionResponse.error(
        ServiceExtensionResponse.extensionError,
        'A test file was selected already.',
      );
    }
    final name = params['file'];
    final run = files[name];
    if (run == null) {
      return ServiceExtensionResponse.error(
        ServiceExtensionResponse.invalidParams,
        'Unknown test file "$name"; known: ${files.keys.join(', ')}.',
      );
    }
    selected = true;
    fallback.cancel();
    // Synchronously, in this event-loop turn (see above). The file's own `ensureInitialized`
    // then finds this binding, which hands the screenshots over one by one.
    ScreenshotHandoverBinding();
    run();
    return ServiceExtensionResponse.result(jsonEncode({'file': name}));
  });
}
