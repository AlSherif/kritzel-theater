// SPDX-License-Identifier: AGPL-3.0-or-later

// Debug-only device benchmark of the cut-out quality spike (plan cut-out-quality-spike,
// Decision 6; docs/evaluations/cut-out-quality.md): a promptable segmentation model
// (EfficientSAM, the authors' ONNX exports) on the app's ONNX Runtime (`flutter_onnxruntime`),
// timed on a simulator, an emulator or a phone. It lives outside lib/, so no release build
// contains it; it adds no assets and no dependency. On start it reads, from one folder,
// `<model>_encoder/<model>_encoder.onnx` and `<model>_decoder/...` (as downloaded),
// `prompts.json` and `work/<photo>.png` (written by the eval test with KRITZEL_EVAL_DETAILS=1),
// runs the encoder once per photo and the decoder once per actor with its box, and prints one
// line `CUT_OUT_BENCH {json}` with the times, the process's peak memory and each mask's IoU with
// the host's mask (`sam/<model>-box/<photo>/<actor>.png`, when present).
//
// iOS simulator (reads the host folder):
//
//   flutter run -t tool/cut_out_bench_main.dart -d <simulator> \
//     --dart-define=CUT_OUT_BENCH_DIR=$PWD/build/eval/cut-out-bench
//
// Android emulator: without CUT_OUT_BENCH_DIR it reads `cut-out-bench/` in the app's documents
// folder; copy the folder there (see the evaluation).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

const _dirDefine = String.fromEnvironment('CUT_OUT_BENCH_DIR');

/// The models measured, by the folder prefix of their files.
const _models = ['efficientsam_ti', 'efficientsam_s'];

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
          : '${(await getApplicationDocumentsDirectory()).path}/cut-out-bench';
      final prompts = jsonDecode(File('$dir/prompts.json').readAsStringSync())
          as Map<String, dynamic>;
      final result = <String, Object?>{
        'platform': Platform.operatingSystem,
        'rssStartMb': ProcessInfo.currentRss ~/ (1 << 20),
      };
      for (final model in _models) {
        final enc = '$dir/${model}_encoder/${model}_encoder.onnx';
        final dec = '$dir/${model}_decoder/${model}_decoder.onnx';
        if (!File(enc).existsSync()) continue;
        final runtime = OnnxRuntime();
        final watch = Stopwatch()..start();
        final encoder = await runtime.createSession(enc);
        final decoder = await runtime.createSession(dec);
        final loadMs = watch.elapsedMilliseconds;
        final encMs = <int>[], decMs = <int>[], ious = <double>[];
        final photos = {
          for (final p in prompts.values) (p as Map<String, dynamic>)['photo']
        };
        for (final photo in photos) {
          final (rgb, w, h) = await _decodeRgb('$dir/work/$photo.png');
          final input = await OrtValue.fromList(rgb, [1, 3, h, w]);
          watch.reset();
          final encoded = await encoder.run({'batched_images': input});
          encMs.add(watch.elapsedMilliseconds);
          final embeddings = encoded.values.first;
          for (final MapEntry(:key, value: p as Map<String, dynamic>)
              in prompts.entries) {
            if (p['photo'] != photo) continue;
            final box = (p['answers'] as Map)['default']['box'] as List?;
            if (box == null) continue;
            final points = Float32List.fromList([
              (box[0] as num) * w,
              (box[1] as num) * h,
              (box[2] as num) * w,
              (box[3] as num) * h,
            ].map((v) => v.toDouble()).toList());
            watch.reset();
            final out = await decoder.run({
              'image_embeddings': embeddings,
              'batched_point_coords':
                  await OrtValue.fromList(points, [1, 1, 2, 2]),
              'batched_point_labels': await OrtValue.fromList(
                  Float32List.fromList([2, 3]), [1, 1, 2]),
              'orig_im_size':
                  await OrtValue.fromList(Int64List.fromList([h, w]), [2]),
            });
            // The decoder's time without reading the masks back over the plugin's channel.
            decMs.add(watch.elapsedMilliseconds);
            final logits = await out['output_masks']!.asFlattenedList();
            final iouPred = await out['iou_predictions']!.asFlattenedList();
            var best = 0;
            for (var i = 1; i < iouPred.length; i++) {
              if ((iouPred[i] as num) > (iouPred[best] as num)) best = i;
            }
            final plane = w * h;
            final mask = Uint8List(plane);
            for (var i = 0; i < plane; i++) {
              if ((logits[best * plane + i] as num) >= 0) mask[i] = 1;
            }
            final actor = key.split('/')[1];
            final host = File(
                '$dir/sam/${model == 'efficientsam_ti' ? 'effsam-ti' : 'effsam-s'}-box/$photo/$actor.png');
            if (host.existsSync()) {
              final (hostRgb, _, _) = await _decodeRgb(host.path);
              var inter = 0, union = 0;
              for (var i = 0; i < plane; i++) {
                final a = mask[i] != 0, b = hostRgb[i] > 0.5;
                if (a && b) inter++;
                if (a || b) union++;
              }
              ious.add(union == 0 ? 1 : inter / union);
            }
            for (final v in out.values) {
              await v.dispose();
            }
          }
          await input.dispose();
          for (final v in encoded.values) {
            await v.dispose();
          }
        }
        await encoder.close();
        await decoder.close();
        encMs.sort();
        decMs.sort();
        result[model] = {
          'loadMs': loadMs,
          'encoderMsMedian': encMs[encMs.length ~/ 2],
          'encoderMsMax': encMs.last,
          'decoderMsMedian': decMs[decMs.length ~/ 2],
          'decoderMsMax': decMs.last,
          'maskIouWithHostMin': ious.isEmpty ? null : ious.reduce(math.min),
          'maskIouWithHostMedian':
              ious.isEmpty ? null : (ious..sort())[ious.length ~/ 2],
          'rssPeakMb': ProcessInfo.maxRss ~/ (1 << 20),
        };
        _say('$model: ${jsonEncode(result[model])}');
      }
      _say('CUT_OUT_BENCH ${jsonEncode(result)}');
    } on Object catch (e) {
      _say('CUT_OUT_BENCH_FAILED $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cut-out bench')),
        body: ListView(children: [for (final l in _lines) Text(l)]),
      );
}

/// The PNG at [path] as planar RGB floats in 0..1 (channel-first), with its size.
Future<(Float32List, int, int)> _decodeRgb(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final w = image.width, h = image.height;
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
      .buffer
      .asUint8List();
  image.dispose();
  codec.dispose();
  final out = Float32List(3 * w * h);
  for (var i = 0; i < w * h; i++) {
    out[i] = bytes[i * 4] / 255;
    out[w * h + i] = bytes[i * 4 + 1] / 255;
    out[2 * w * h + i] = bytes[i * 4 + 2] / 255;
  }
  return (out, w, h);
}
