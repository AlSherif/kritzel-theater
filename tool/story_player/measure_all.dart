// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
/// printed as one `EFFECTS_BENCH` block. Works in debug and profile builds; about eight
/// minutes.
class MeasureAll extends StatefulWidget {
  const MeasureAll({super.key, this.bundle});

  /// Passed to the effects lab as when it is opened by hand (its benchmark uses the demo
  /// meadow either way).
  final Bundle? bundle;

  @override
  State<MeasureAll> createState() => _MeasureAllState();
}

class _MeasureAllState extends State<MeasureAll> {
  final List<BenchCase> _cases = [];
  String _status = 'Starting …';
  String? _summary;

  /// The benches in the order they run: a name and the page, which hands its cases back.
  late final List<(String, Widget Function(ValueChanged<List<BenchCase>>))>
      _benches = [
    (
      'Effects lab',
      (done) => EffectsLab(bundle: widget.bundle, onMeasured: done)
    ),
    ('Lighting lab', (done) => LightingLab(onMeasured: done)),
    ('Looks lab', (done) => LooksLab(onMeasured: done)),
    ('Lights on the stage', (done) => LightsBench(onMeasured: done)),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  Future<void> _run() async {
    final navigator = Navigator.of(context);
    for (final (i, (name, page)) in _benches.indexed) {
      if (!mounted) return;
      setState(
          () => _status = 'Measuring ${i + 1}/${_benches.length}: $name …');
      final cases = Completer<List<BenchCase>>();
      final route = MaterialPageRoute<void>(
          builder: (_) => page((c) {
                if (!cases.isCompleted) cases.complete(c);
              }));
      unawaited(navigator.push(route));
      _cases.addAll(await cases.future);
      if (route.isActive) navigator.removeRoute(route);
    }
    final summary =
        formatBenchSummary(await benchDevice(), _cases, at: DateTime.now());
    for (final line in benchSummaryLog(summary)) {
      // ignore: avoid_print
      print(line);
    }
    if (mounted) {
      setState(() {
        _summary = summary;
        _status = 'Done: ${_cases.length} cases.';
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
  // An app on the iOS simulator lives under the host's CoreSimulator folder (the simulator's
  // own SIMULATOR_* variables don't reach the app).
  if (Platform.isIOS &&
      (Platform.environment['HOME'] ?? '').contains('/CoreSimulator/')) {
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
