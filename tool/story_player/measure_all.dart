// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kritzel_theater/features/theater/effects/effects.dart'
    show StageDetail;
import 'package:material_ui/material_ui.dart';

import 'bench_summary.dart';
import 'bundle.dart';
import 'effects_lab.dart';
import 'lighting_lab.dart';
import 'lights_bench.dart';
import 'looks_lab.dart';

/// The device's name for the summary (e.g. `--dart-define=BENCH_DEVICE="iPad Air (2020)"`);
/// without it Android's model is used.
const _deviceDefine = String.fromEnvironment('BENCH_DEVICE');

/// "Measure all" (plan tablet-effects): runs every lab's benchmark in turn on the demo meadow
/// (effects lab, lighting lab, looks lab, then the lights on the built stage), each on its own
/// page as when opened by hand, and shows one summary with a copy button; the summary is also
/// printed as one `EFFECTS_BENCH` block. The benches on the built stage run at each detail
/// level (plan lit-figures-and-shadows, ADR-0037: full, then lean and minimal, named in the
/// lab); the labs with their own stage don't follow the level yet. Works in debug and profile
/// builds; about 26 minutes while the effect looks also play in today's looks for comparison.
class MeasureAll extends StatefulWidget {
  const MeasureAll({super.key, this.bundle});

  /// Passed to the effects lab as when it is opened by hand (its benchmark uses the demo
  /// meadow either way).
  final Bundle? bundle;

  @override
  State<MeasureAll> createState() => _MeasureAllState();
}

/// Thrown into a lab's completer when its page was closed before it finished.
class _Closed implements Exception {
  @override
  String toString() => 'closed before it finished';
}

class _MeasureAllState extends State<MeasureAll> {
  final List<BenchCase> _cases = [];
  final List<String> _notMeasured = [];
  String _status = 'Starting …';
  String? _summary;

  /// The benches in the order they run: a name and the page, which completes the completer
  /// with its cases (or the error that stopped it).
  late final List<(String, Widget Function(Completer<List<BenchCase>>))>
      _benches = [
    ('Effects lab', (c) => EffectsLab(bundle: widget.bundle, measured: c)),
    ('Lighting lab', (c) => LightingLab(measured: c)),
    ('Looks lab', (c) => LooksLab(measured: c)),
    ('Lights on the stage', (c) => LightsBench(measured: c)),
    (
      'Effects round 2 on the stage',
      (c) => LightsBench(measured: c, round2: true)
    ),
    ('Shadows on the stage', (c) => LightsBench(measured: c, shadows: true)),
    (
      'Light sources on the stage',
      (c) => LightsBench(measured: c, sources: true)
    ),
    (
      'Effect looks on the stage',
      (c) => LightsBench(measured: c, materials: true)
    ),
    (
      'The same scenes in today\'s looks',
      (c) => LightsBench(measured: c, materials: true, newLooks: false)
    ),
    for (final level in [StageDetail.lean, StageDetail.minimal]) ...[
      (
        'Lights on the stage (${level.name})',
        (c) => LightsBench(measured: c, detail: level)
      ),
      (
        'Effects round 2 on the stage (${level.name})',
        (c) => LightsBench(measured: c, round2: true, detail: level)
      ),
      (
        'Shadows on the stage (${level.name})',
        (c) => LightsBench(measured: c, shadows: true, detail: level)
      ),
      (
        'Light sources on the stage (${level.name})',
        (c) => LightsBench(measured: c, sources: true, detail: level)
      ),
      (
        'Effect looks on the stage (${level.name})',
        (c) => LightsBench(measured: c, materials: true, detail: level)
      ),
      (
        'The same scenes in today\'s looks (${level.name})',
        (c) => LightsBench(
            measured: c, materials: true, newLooks: false, detail: level)
      ),
    ],
  ];

  @override
  void initState() {
    super.initState();
    // Landscape for the whole run, as every lab asks for; the labs leave it locked while
    // measured, so one lab's end can't unlock the next one's stage.
    unawaited(SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]));
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setPreferredOrientations(const []));
    super.dispose();
  }

  Future<void> _run() async {
    final navigator = Navigator.of(context);
    for (final (i, (name, page)) in _benches.indexed) {
      if (!mounted) return;
      setState(
          () => _status = 'Measuring ${i + 1}/${_benches.length}: $name …');
      final cases = Completer<List<BenchCase>>();
      final route = MaterialPageRoute<void>(builder: (_) => page(cases));
      // Back on a lab's page stops the run instead of waiting for it forever.
      unawaited(route.popped.then((_) {
        if (!cases.isCompleted) cases.completeError(_Closed());
      }));
      unawaited(navigator.push(route));
      try {
        _cases.addAll(await cases.future);
      } on _Closed {
        _notMeasured.add('$name: closed before it finished; the run stopped');
        break;
      } on Object catch (e) {
        // A lab that fails (a shader, a broken lights.json) is named and skipped.
        _notMeasured.add('$name: $e');
      }
      if (route.isActive) navigator.removeRoute(route);
    }
    final summary = formatBenchSummary(await benchDevice(), _cases,
        at: DateTime.now(), notMeasured: _notMeasured);
    for (final line in benchSummaryLog(summary)) {
      // ignore: avoid_print
      print(line);
    }
    if (mounted) {
      setState(() {
        _summary = summary;
        _status = _notMeasured.isEmpty
            ? 'Done: ${_cases.length} cases.'
            : 'Done: ${_cases.length} cases, ${_notMeasured.length} not '
                'measured (see the end).';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Measure all'),
          actions: [
            if (_summary case final summary?)
              IconButton(
                key: const ValueKey('copySummary'),
                tooltip: 'Copy the summary',
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: summary));
                  messenger.showSnackBar(
                      const SnackBar(content: Text('Summary copied')));
                },
              ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(_status, key: const ValueKey('measureStatus')),
          if (_summary == null) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ] else ...[
            const SizedBox(height: 16),
            SelectableText(_summary!,
                key: const ValueKey('measureSummary'),
                style: const TextStyle(fontFamily: 'Courier', fontSize: 12)),
          ],
        ]),
      );
}

/// The build mode the app runs in.
String get benchBuildMode => kReleaseMode
    ? 'release'
    : kProfileMode
        ? 'profile'
        : 'debug';

/// The device, OS, build mode and screen for the summary. The name comes from the
/// `BENCH_DEVICE` define, else Android's model (`getprop`); a simulator or emulator is marked
/// as one, since its numbers come from this machine's GPU.
Future<BenchDevice> benchDevice() async {
  final view = ui.PlatformDispatcher.instance.views.first;
  final size = view.physicalSize;
  final screen = '${size.width.round()} × ${size.height.round()} px, '
      '${view.devicePixelRatio} px/pt, ${view.display.refreshRate.round()} Hz';
  final os = '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
  // An app on the iOS simulator runs from the host's CoreSimulator folder (neither the
  // simulator's SIMULATOR_* variables nor HOME reach the app's environment).
  if (Platform.isIOS &&
      Platform.resolvedExecutable.contains('/CoreSimulator/')) {
    return (
      device: '${_deviceDefine.isNotEmpty ? _deviceDefine : 'unnamed'} '
          '(iOS simulator; reference only)',
      os: os,
      mode: benchBuildMode,
      screen: screen,
    );
  }
  if (Platform.isAndroid) {
    final model = await _prop('ro.product.model');
    final emulator = await _prop('ro.kernel.qemu') == '1' ||
        (await _prop('ro.hardware')).startsWith('ranchu');
    final release = await _prop('ro.build.version.release');
    return (
      device: '${_deviceDefine.isNotEmpty ? _deviceDefine : model}'
          '${emulator ? ' (Android emulator; reference only)' : ''}',
      os: 'Android $release ($os)',
      mode: benchBuildMode,
      screen: screen,
    );
  }
  return (
    device: _deviceDefine.isNotEmpty
        ? _deviceDefine
        : 'unnamed (pass --dart-define=BENCH_DEVICE=…)',
    os: os,
    mode: benchBuildMode,
    screen: screen,
  );
}

/// An Android system property, or '' when it can't be read.
Future<String> _prop(String name) async {
  try {
    final result = await Process.run('getprop', [name]);
    return '${result.stdout}'.trim();
  } on Object {
    return '';
  }
}
