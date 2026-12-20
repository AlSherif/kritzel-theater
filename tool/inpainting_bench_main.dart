// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only device benchmark of the on-device inpainting models spike (plan
// inpainting-models-spike, Decision 9; docs/evaluations/inpainting-models.md): learned inpainters
// (ONNX files) on the app's ONNX Runtime (`flutter_onnxruntime`), timed on a simulator, an
// emulator or a phone. It lives outside lib/, so no release build contains it; it adds no assets
// and no dependency. On start it reads `bench.json` from one folder (written by
// `scripts/inpainting_models.py --bench`), and per model `<model>/<file>` (the ONNX file, copied
// there) and per crop `<model>/<case>-<n>-image.png`, `-mask.png` (the model's 512 × 512 input)
// and `-host.png` (the host's output). Each crop runs once to warm up and three times measured;
// per case it prints one line `INPAINT_BENCH {json}` with the times, the process's peak memory and
// the mean absolute difference to the host's output inside the hole (per channel value), and one
// summary line per model.
//
// iOS simulator (reads the host folder):
//
//   flutter run -t tool/inpainting_bench_main.dart -d <simulator> \
//     --dart-define=INPAINT_BENCH_DIR=$PWD/build/eval/inpainting-bench \
//     --dart-define=INPAINT_BENCH_MODELS=lama-fp16w
//
// Android emulator: without INPAINT_BENCH_DIR it reads `inpainting-bench/` in the app's documents
// folder; copy the folder there (see the evaluation). INPAINT_BENCH_MODELS (comma-separated) picks
// the models; without it every model of bench.json whose file is there runs. One model per launch
// keeps its peak memory its own.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _dirDefine = String.fromEnvironment('INPAINT_BENCH_DIR');
const _modelsDefine = String.fromEnvironment('INPAINT_BENCH_MODELS');

/// Measured runs per crop (after one warm-up run).
const _runs = 3;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: _Bench()));
}

class _Bench extends StatefulWidget {
  const _Bench();

  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> {
  final _lines = <String>['Running…'];

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _say(String line) {
    debugPrint(line);
    if (mounted) setState(() => _lines.add(line));
  }

  Future<void> _run() async {
    try {
      final dir = _dirDefine.isNotEmpty
          ? _dirDefine
          : '${(await getApplicationDocumentsDirectory()).path}/inpainting-bench';
      final bench = jsonDecode(File('$dir/bench.json').readAsStringSync())
          as Map<String, dynamic>;
      final benchSize = bench['size'] as int;
      final wanted = _modelsDefine
          .split(',')
          .map((m) => m.trim())
          .where((m) => m.isNotEmpty)
          .toSet();
      final rssStartMb = ProcessInfo.currentRss ~/ (1 << 20);
      for (final MapEntry(key: name, value: m as Map<String, dynamic>)
          in (bench['models'] as Map<String, dynamic>).entries) {
        final file = '$dir/$name/${m['file']}';
        if (wanted.isNotEmpty && !wanted.contains(name)) continue;
        if (!File(file).existsSync()) {
          _say('$name: no model file at $file');
          continue;
        }
        final migan = m['kind'] == 'migan';
        // The model's input size (MI-GAN 256: 256), else the bench's.
        final size = (m['size'] as int?) ?? benchSize;
        final watch = Stopwatch()..start();
        final session = await OnnxRuntime().createSession(file);
        final loadMs = watch.elapsedMilliseconds;
        final perCase = <String, List<Map<String, Object?>>>{};
        for (final key in (m['crops'] as List).cast<String>()) {
          final rgb = await _decode('$dir/$name/$key-image.png');
          final mask = await _decode('$dir/$name/$key-mask.png');
          final host = await _decode('$dir/$name/$key-host.png');
          final plane = size * size;
          final hole = Uint8List(plane);
          for (var i = 0; i < plane; i++) {
            hole[i] = mask[4 * i] > 0 ? 1 : 0;
          }
          final inputs = migan
              ? await _miganInputs(rgb, hole, size)
              : await _lamaInputs(rgb, hole, size);
          final times = <int>[];
          List<double>? out;
          for (var r = 0; r <= _runs; r++) {
            watch.reset();
            final result = await session.run(inputs);
            final ms = watch.elapsedMilliseconds;
            if (r > 0) times.add(ms);
            if (r == _runs) {
              final value = result[session.outputNames.first]!;
              out = [
                for (final v in await value.asFlattenedList())
                  (v as num).toDouble()
              ];
            }
            for (final v in result.values) {
              await v.dispose();
            }
          }
          for (final v in inputs.values) {
            await v.dispose();
          }
          // The output in 0..255 (MI-GAN: uint8; big-lama: 0..255; LaMa-Dilated: 0..1).
          final unit = !migan && session.outputNames.first == 'painted_image';
          var diff = 0.0, count = 0;
          for (var i = 0; i < plane; i++) {
            if (hole[i] == 0) continue;
            for (var c = 0; c < 3; c++) {
              final v = out![c * plane + i] * (unit ? 255 : 1);
              final device = v.round().clamp(0, 255);
              diff += (device - host[4 * i + c]).abs();
              count++;
            }
          }
          final caseName = key.substring(0, key.lastIndexOf('-'));
          times.sort();
          (perCase[caseName] ??= []).add({
            'crop': key,
            'msMedian': times[times.length ~/ 2],
            'ms': times,
            'meanDiffInHole': count == 0
                ? 0.0
                : double.parse((diff / count).toStringAsFixed(3)),
          });
        }
        await session.close();
        var worstCaseMs = 0;
        var worstDiff = 0.0;
        for (final MapEntry(key: caseName, value: crops) in perCase.entries) {
          final ms = crops.fold<int>(0, (a, c) => a + (c['msMedian'] as int));
          if (ms > worstCaseMs) worstCaseMs = ms;
          for (final c in crops) {
            final d = c['meanDiffInHole'] as double;
            if (d > worstDiff) worstDiff = d;
          }
          _say('INPAINT_BENCH ${jsonEncode({
                'model': name,
                'case': caseName,
                'inputSize': size,
                'msPerPlate': ms,
                'crops': crops,
                'rssPeakMb': ProcessInfo.maxRss ~/ (1 << 20),
              })}');
        }
        _say('INPAINT_BENCH ${jsonEncode({
              'model': name,
              'summary': true,
              'platform': Platform.operatingSystem,
              'loadMs': loadMs,
              'maxMsPerPlate': worstCaseMs,
              'maxMeanDiffInHole': worstDiff,
              'rssStartMb': rssStartMb,
              'rssPeakMb': ProcessInfo.maxRss ~/ (1 << 20),
            })}');
      }
      _say('INPAINT_BENCH_DONE');
    } on Object catch (e) {
      _say('INPAINT_BENCH_FAILED $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Inpainting bench')),
        body: ListView(children: [for (final l in _lines) Text(l)]),
      );
}

/// MI-GAN's ONNX pipeline: uint8 RGB (channel-first) and a mask with 255 = known.
Future<Map<String, OrtValue>> _miganInputs(
    Uint8List rgba, Uint8List hole, int size) async {
  final plane = size * size;
  final image = Uint8List(3 * plane);
  final mask = Uint8List(plane);
  for (var i = 0; i < plane; i++) {
    for (var c = 0; c < 3; c++) {
      image[c * plane + i] = rgba[4 * i + c];
    }
    mask[i] = hole[i] == 1 ? 0 : 255;
  }
  return {
    'image': await OrtValue.fromList(image, [1, 3, size, size]),
    'mask': await OrtValue.fromList(mask, [1, 1, size, size]),
  };
}

/// The LaMa exports: float RGB 0..1 (channel-first, zero in the hole) and a mask with 1 = hole.
Future<Map<String, OrtValue>> _lamaInputs(
    Uint8List rgba, Uint8List hole, int size) async {
  final plane = size * size;
  final image = Float32List(3 * plane);
  final mask = Float32List(plane);
  for (var i = 0; i < plane; i++) {
    final known = hole[i] == 0;
    for (var c = 0; c < 3; c++) {
      image[c * plane + i] = known ? rgba[4 * i + c] / 255 : 0;
    }
    mask[i] = known ? 0 : 1;
  }
  return {
    'image': await OrtValue.fromList(image, [1, 3, size, size]),
    'mask': await OrtValue.fromList(mask, [1, 1, size, size]),
  };
}

/// The PNG at [path] as RGBA bytes.
Future<Uint8List> _decode(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  image.dispose();
  codec.dispose();
  return bytes;
}
