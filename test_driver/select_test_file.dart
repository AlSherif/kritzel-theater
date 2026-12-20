// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';

/// The app's VM service extension that runs one test file's `main`
/// (`integration_test/support/suite_selection.dart`).
const _selectExtension = 'ext.kritzel.selectTestFile';

/// Selects the integration test [file] (its name without `.dart`, e.g. `app_test`) in the app
/// built from `integration_test/suite_entry.dart`, before `integrationDriver` connects.
///
/// Connects to [vmServiceUrl] (`VM_SERVICE_URL`, as `flutter drive` gives it to the driver),
/// lets the app run (`flutter drive` starts it paused; like `FlutterDriver.connect` it first
/// clears `pause_isolates_on_start`, so the app's worker isolates don't start paused), waits up
/// to [timeout] for the selection extension and calls it. Throws on any failure.
Future<void> selectTestFile(String vmServiceUrl, String file,
    {Duration timeout = const Duration(seconds: 120)}) async {
  final deadline = DateTime.now().add(timeout);
  Duration left() {
    final rest = deadline.difference(DateTime.now());
    if (rest <= Duration.zero) {
      throw TimeoutException(
          'no $_selectExtension within ${timeout.inSeconds}s');
    }
    return rest;
  }

  final service =
      await vmServiceConnectUri(_webSocketUrl(vmServiceUrl)).timeout(left());
  try {
    // The root isolate, once it exists and is runnable (a pause event other than none).
    late Isolate isolate;
    while (true) {
      final isolates = [
        for (final ref in (await service.getVM().timeout(left())).isolates ??
            const <IsolateRef>[])
          if (ref.isSystemIsolate != true) ref,
      ];
      if (isolates.isNotEmpty) {
        isolate = await service.getIsolate(isolates.first.id!).timeout(left());
        final kind = isolate.pauseEvent?.kind;
        if (kind != null && kind != EventKind.kNone) break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final id = isolate.id!;
    // Listening before the resume, so the extension's registration can't be missed.
    final added = Completer<void>();
    final subscription = service.onIsolateEvent.listen((event) {
      if (event.kind == EventKind.kServiceExtensionAdded &&
          event.isolate?.id == id &&
          event.extensionRPC == _selectExtension &&
          !added.isCompleted) {
        added.complete();
      }
    });
    try {
      await service.streamListen(EventStreams.kIsolate).timeout(left());
      if (isolate.pauseEvent?.kind == EventKind.kPauseStart) {
        await service.setFlag('pause_isolates_on_start', 'false');
        await service.resume(id).timeout(left());
      }
      final current = await service.getIsolate(id).timeout(left());
      if (!(current.extensionRPCs ?? const []).contains(_selectExtension)) {
        await added.future.timeout(left());
      }
    } finally {
      await subscription.cancel();
    }
    await service.callServiceExtension(_selectExtension,
        isolateId: id, args: {'file': file}).timeout(left());
  } finally {
    await service.dispose();
  }
}

/// Ends a line of [selectTestFileOrExit] when the app never answered (no connection, no runnable
/// isolate or no extension in time): `.github/scripts/run_integration_tests.sh` retries such an
/// attempt after a device reset, like a hang.
const noAnswerMarker = '(no answer from the app)';

/// [selectTestFile], ending the driver with one line on stderr and exit code 1 if it fails. If
/// the app answered with an error (e.g. an unknown file), the test file counts as failed; if it
/// never answered, the line ends with [noAnswerMarker].
Future<void> selectTestFileOrExit(String vmServiceUrl, String file) async {
  try {
    await selectTestFile(vmServiceUrl, file);
  } catch (error) {
    // The app's answer (e.g. the known file names) is in an RPC error's details.
    final reason = error is RPCError
        ? '${error.message}${error.details == null ? '' : ': ${error.details}'}'
        : '$error $noAnswerMarker';
    stderr.writeln('Could not select the integration test file "$file" '
        '(KRITZEL_TEST_FILE) in the app: $reason');
    await stderr.flush();
    exit(1);
  }
}

/// `http://host:port/<auth-code>/` → `ws://host:port/<auth-code>/ws`, as `FlutterDriver.connect`
/// does.
String _webSocketUrl(String url) {
  final uri = Uri.parse(url);
  if (uri.scheme != 'http' && uri.scheme != 'https') return url;
  return uri.replace(
    scheme: uri.scheme == 'https' ? 'wss' : 'ws',
    pathSegments: [...uri.pathSegments.where((s) => s.isNotEmpty), 'ws'],
  ).toString();
}
