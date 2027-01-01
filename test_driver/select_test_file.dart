// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:vm_service/vm_service.dart';
import 'package:vm_service/vm_service_io.dart';

/// The app's VM service extension that runs one test file's `main`
/// (`integration_test/support/suite_selection.dart`).
const _selectExtension = 'ext.kritzel.selectTestFile';

/// The app's VM service extension that hands over the screenshots one by one
/// (`integration_test/support/screenshot_handover.dart`).
const _nextScreenshotExtension = 'ext.kritzel.nextScreenshot';

/// Ends the driver's line when the app never answered the selection (no connection, no runnable
/// isolate or no extension in time): `.github/scripts/run_integration_tests.sh` retries such an
/// attempt after a device reset, like a hang.
const noAnswerMarker = '(no answer from the app)';

/// Ends the driver's line when the app restarted after the file was selected:
/// `.github/scripts/run_integration_tests.sh` retries such an attempt after a device reset.
const restartMarker = '(app restarted)';

/// Ends the driver's line when the app closed its connection (it ended or crashed) before the
/// result arrived: retried the same way, and named for what it is.
const goneMarker = '(app gone)';

/// Selects the integration test file [file] (its name without `.dart`, e.g. `app_test`) in the
/// app built from `integration_test/suite_entry.dart` (see [TestFileSelection]) and returns a
/// [FlutterDriver] connected to the isolate that runs it, for `integrationDriver`.
///
/// While the file runs, every screenshot goes to [onScreenshot] as soon as it is taken, so the
/// answer with the result stays small.
///
/// Ends the driver with one line on stderr and exit code 1 if the selection fails, a screenshot
/// can't be saved, or the app restarts or goes away after the selection. If the app answered
/// with an error (e.g. an unknown file), the test file counts as failed; if it never answered,
/// the line ends with [noAnswerMarker]; after a restart with [restartMarker], without an app with
/// [goneMarker]. The file can't run again in the process the app restarted in: the
/// `integration_test` plugin keeps the old activity's screenshot state (a static "surface
/// converted to an image" flag), so the new run's first screenshot would wait forever. A new
/// attempt gets a new process.
Future<FlutterDriver> selectTestFileOrExit(String vmServiceUrl, String file,
    {required Future<void> Function(String name, List<int> png)
        onScreenshot}) async {
  final TestFileSelection selection;
  try {
    selection = await TestFileSelection.start(vmServiceUrl, file);
  } catch (error) {
    final reason =
        error is SelectionRefused ? '$error' : '$error $noAnswerMarker';
    return _exit(
        'Could not select the integration test file "$file" (KRITZEL_TEST_FILE) in the '
        'app: $reason');
  }
  final isolate = selection.current;
  unawaited(selection.exitOf(isolate.id!).then((closed) => _exit('The app '
      '${closed ? 'closed its connection' : 'restarted (isolate ${isolate.number} exited)'} '
      'while running the integration test file "$file"; a new attempt runs it in a new process '
      '${closed ? goneMarker : restartMarker}')));
  unawaited(selection.saveScreenshots(onScreenshot).onError((error, _) => _exit(
      'Could not save a screenshot of the integration test file "$file": $error')));
  return FlutterDriver.connect(
      dartVmServiceUrl: vmServiceUrl,
      isolateNumber: int.parse(isolate.number!));
}

Future<Never> _exit(String line) async {
  stderr.writeln(line);
  await stderr.flush();
  exit(1);
}

/// Selects the integration test file [file] in the app and watches the isolate that runs it.
///
/// Connects to the app's VM service (`VM_SERVICE_URL`, as `flutter drive` gives it to the driver)
/// and lets the app run (`flutter drive` starts it paused; like `FlutterDriver.connect` it clears
/// `pause_isolates_on_start`, so later isolates such as the app's workers don't start paused).
/// Then it calls the selection extension in the first isolate that registers it and still runs,
/// not just the first isolate there was: on Android the activity can be recreated while the app
/// starts (seen on cold CI emulators after a configuration change MainActivity doesn't handle),
/// and the new activity's Flutter engine runs `main` again in a new isolate of the same process.
class TestFileSelection {
  TestFileSelection._(this._service, this.file);

  final VmService _service;

  /// The selected test file.
  final String file;

  IsolateRef? _current;
  final _handled = <String>{};
  final _exited = <String>{};
  final _changes = StreamController<void>.broadcast();
  final _subscriptions = <StreamSubscription<Event>>[];
  SelectionRefused? _refused;
  var _closed = false;

  /// Connects and waits up to [timeout] until the file is selected in the app. Throws
  /// [SelectionRefused] if the app answered with an error, anything else if it never answered.
  static Future<TestFileSelection> start(String vmServiceUrl, String file,
      {Duration timeout = const Duration(seconds: 120)}) async {
    final deadline = DateTime.now().add(timeout);
    // Without the client's default ping: it closes a connection that answers no ping for 15 s,
    // and a slow CI runner can be busy with one big message for longer. This watcher then took
    // the running app for gone and ended the file (nightly run 53116952966). On one machine a
    // connection whose app ended closes by itself.
    final service = await vmServiceConnectUri(_webSocketUrl(vmServiceUrl),
            pingInterval: null)
        .timeout(timeout, onTimeout: () => throw _noAnswer(timeout));
    final selection = TestFileSelection._(service, file);
    try {
      await selection._begin().timeout(_left(deadline, timeout),
          onTimeout: () => throw _noAnswer(timeout));
      await selection._selected(deadline, timeout);
    } catch (_) {
      await selection._dispose();
      rethrow;
    }
    return selection;
  }

  Future<void> _begin() async {
    unawaited(_service.onDone.then((_) => _changed(() => _closed = true)));
    _subscriptions
      ..add(_service.onIsolateEvent.listen(_onEvent))
      ..add(_service.onDebugEvent.listen(_onEvent));
    await _service.streamListen(EventStreams.kIsolate);
    await _service.streamListen(EventStreams.kDebug);
    await _service.setFlag('pause_isolates_on_start', 'false');
    for (final ref
        in (await _service.getVM()).isolates ?? const <IsolateRef>[]) {
      if (ref.isSystemIsolate != true) unawaited(_inspect(ref));
    }
  }

  void _onEvent(Event event) {
    final ref = event.isolate;
    if (ref == null || ref.isSystemIsolate == true) return;
    switch (event.kind) {
      case EventKind.kIsolateStart || EventKind.kIsolateRunnable:
        unawaited(_inspect(ref));
      case EventKind.kPauseStart:
        unawaited(_resume(ref));
      case EventKind.kServiceExtensionAdded:
        if (event.extensionRPC == _selectExtension) unawaited(_select(ref));
      case EventKind.kIsolateExit:
        _changed(() => _exited.add(ref.id!));
    }
  }

  /// An isolate from the VM's list or an isolate event: resumed if it waits at its start, and
  /// the file selected in it if it has the extension already.
  Future<void> _inspect(IsolateRef ref) async {
    try {
      final isolate = await _service.getIsolate(ref.id!);
      if (isolate.pauseEvent?.kind == EventKind.kPauseStart) await _resume(ref);
      if ((isolate.extensionRPCs ?? const []).contains(_selectExtension)) {
        await _select(ref);
      }
    } on Object {
      // Gone already (an RPC error or a sentinel); a new isolate brings its own events.
    }
  }

  Future<void> _resume(IsolateRef ref) async {
    try {
      await _service.resume(ref.id!);
    } on Object {
      // Running already (resumed through another event) or gone.
    }
  }

  /// Selects the file in [ref], unless it runs in another isolate already: a `main` that starts
  /// after that is an app restart, which [exitOf] reports.
  Future<void> _select(IsolateRef ref) async {
    if (_current != null || !_handled.add(ref.id!)) return;
    try {
      await _service.callServiceExtension(_selectExtension,
          isolateId: ref.id, args: {'file': file});
      _changed(() => _current ??= ref);
    } on RPCError catch (error) {
      // The app's own answers: invalid params (an unknown file) or an extension error.
      final answered = error.code == RPCErrorKind.kInvalidParams.code ||
          (error.code <= -32000 && error.code >= -32099);
      if (answered && !_exited.contains(ref.id)) {
        // The app's answer (e.g. the known file names) is in the details.
        _changed(() => _refused ??= SelectionRefused(
            '${error.message}${error.details == null ? '' : ': ${error.details}'}'));
      }
    } on Object {
      // Gone before it answered.
    }
  }

  void _changed(void Function() update) {
    update();
    if (!_changes.isClosed) _changes.add(null);
  }

  /// The isolate the file runs in (once [start] has returned).
  IsolateRef get current => _current!;

  Future<void> _selected(DateTime deadline, Duration timeout) async {
    while (true) {
      if (_refused != null) throw _refused!;
      if (_current != null) return;
      if (_closed) throw StateError('the connection to the app closed');
      await _changes.stream.first.timeout(_left(deadline, timeout),
          onTimeout: () => throw _noAnswer(timeout));
    }
  }

  /// Completes when the isolate [isolateId] exits (with `false`) or the connection to the app
  /// closes (with `true`).
  Future<bool> exitOf(String isolateId) async {
    while (!_exited.contains(isolateId) && !_closed) {
      await _changes.stream.first;
    }
    return !_exited.contains(isolateId);
  }

  /// Fetches every screenshot the running file takes and gives it to [save], until the app is
  /// gone. Throws what [save] throws.
  Future<void> saveScreenshots(
      Future<void> Function(String name, List<int> png) save) async {
    String? saved;
    while (true) {
      final Map<String, dynamic> shot;
      try {
        final answer = await _service.callServiceExtension(
            _nextScreenshotExtension,
            isolateId: current.id,
            args: {if (saved != null) 'saved': saved});
        shot = answer.json!;
      } on Object {
        // The app is gone or restarted ([exitOf] reports it). What was not fetched comes with
        // the answer that carries the result, if that still comes.
        return;
      }
      await save(shot['name'] as String, base64Decode(shot['png'] as String));
      saved = '${shot['id']}';
    }
  }

  Future<void> _dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _service.dispose();
    await _changes.close();
  }
}

/// The app answered the selection with an error (e.g. an unknown file name).
class SelectionRefused implements Exception {
  SelectionRefused(this.message);

  final String message;

  @override
  String toString() => message;
}

TimeoutException _noAnswer(Duration timeout) => TimeoutException(
    'no answer to $_selectExtension within ${timeout.inSeconds}s');

Duration _left(DateTime deadline, Duration timeout) {
  final rest = deadline.difference(DateTime.now());
  if (rest <= Duration.zero) throw _noAnswer(timeout);
  return rest;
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
