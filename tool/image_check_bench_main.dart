// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only device benchmark of the image check (plan image-check, T4; docs/evaluations/
// image-check.md, "Device numbers"): the bundled model (Marqo nsfw-image-detection-384,
// `assets/image_check/`) on the app's ONNX Runtime (`flutter_onnxruntime`), timed on a
// simulator, an emulator or a phone. It lives outside lib/, so no release build contains it; it
// adds no assets and no dependency. It checks the first 30 made-up pictures of the sample pack
// in the build (`assets/samples/drawings/`, drawings, cut-outs and plates) one at a time, as
// the app does, and prints one line `IMAGE_CHECK_BENCH {json}`: the session's load time, the
// time per picture for the input (decode, on white, squash, off the UI isolate) and for the
// run, the whole check through `OnnxPictureScorer`, the highest score and the process's peak
// memory. Nothing is stored or sent.
//
//   flutter run -t tool/image_check_bench_main.dart -d <simulator or emulator>
//   (Android: add --flavor play)

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/bundled_image_check_model.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/imaging/opencv_check_input.dart';
import 'package:kritzel_theater/features/drawings/image_check/data/onnx_picture_scorer.dart';
import 'package:material_ui/material_ui.dart';

/// How many pictures one run checks (about a story's worth).
const _count = 30;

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
      final files = BundledImageCheckModel();
      final path = await files.file();
      if (path == null) {
        _say('IMAGE_CHECK_BENCH {"error": "no model in the build"}');
        return;
      }
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest
          .listAssets()
          .where((a) =>
              a.startsWith('assets/samples/drawings/') &&
              a.endsWith('.png') &&
              !a.endsWith('.mask.png'))
          .toList()
        ..sort();
      final pictures = <Uint8List>[
        for (final asset in assets.take(_count))
          (await rootBundle.load(asset)).buffer.asUint8List(),
      ];
      final rssStart = ProcessInfo.currentRss ~/ (1 << 20);

      final watch = Stopwatch()..start();
      final session = await OnnxRuntime().createSession(path);
      final loadMs = watch.elapsedMilliseconds;
      final inputMs = <int>[], runMs = <int>[];
      try {
        for (final picture in pictures) {
          watch.reset();
          final input = (await Isolate.run(() => checkInputSync(picture)))!;
          inputMs.add(watch.elapsedMilliseconds);
          watch.reset();
          final tensor = await OrtValue.fromList(
              input, [1, 3, checkInputSize, checkInputSize]);
          final out = await session.run({session.inputNames.first: tensor});
          await out[session.outputNames.first]!.asFlattenedList();
          runMs.add(watch.elapsedMilliseconds);
          await tensor.dispose();
          for (final v in out.values) {
            await v.dispose();
          }
        }
      } finally {
        await session.close();
      }

      // The whole check as the app runs it (its own session, opened and closed).
      watch.reset();
      final scores = await OnnxPictureScorer(files: files).scores(pictures);
      final wholeMs = watch.elapsedMilliseconds;
      final highest =
          scores.whereType<double>().fold(0.0, (a, b) => a > b ? a : b);

      int median(List<int> v) => (List.of(v)..sort())[v.length ~/ 2];
      int p90(List<int> v) =>
          (List.of(v)..sort())[((v.length - 1) * 0.9).round()];
      _say('IMAGE_CHECK_BENCH ${jsonEncode({
            'platform': Platform.operatingSystem,
            'pictures': pictures.length,
            'loadMs': loadMs,
            'inputMedianMs': median(inputMs),
            'runMedianMs': median(runMs),
            'runP90Ms': p90(runMs),
            'wholeCheckMs': wholeMs,
            'notChecked': scores.where((s) => s == null).length,
            'highestScore': double.parse(highest.toStringAsFixed(3)),
            'rssStartMb': rssStart,
            'peakRssMb': ProcessInfo.maxRss ~/ (1 << 20),
          })}');
    } on Object catch (error) {
      _say('IMAGE_CHECK_BENCH {"error": "${error.runtimeType}: $error"}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [for (final l in _lines) SelectableText(l)],
          ),
        ),
      );
}
