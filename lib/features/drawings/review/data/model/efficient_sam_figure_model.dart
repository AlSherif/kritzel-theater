// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../../library/library.dart';
import '../../../library/library_data.dart';
import '../../domain/mask.dart';
import '../../domain/review_ports.dart';
import 'bundled_cut_out_model.dart';

/// [FigureModel] with EfficientSAM-S on ONNX Runtime (`flutter_onnxruntime`; plan cut-out-fix,
/// ADR-0025): the encoder once per drawing, the decoder once per box (prompted by the box's
/// corners, labels 2 and 3), the best of its three masks by its predicted IoU, logits ≥ 0.
///
/// The sessions are opened per [cutBoxes] call and closed before it returns (the encoder before
/// the decoder runs: together they hold about 1 GB); nothing stays loaded. The image is turned
/// into the model's input off the UI isolate. Runs wait for each other (never two encoders at
/// once), and a cancelled run stops after its current step. Nothing here logs images, masks or
/// times.
class EfficientSamFigureModel implements FigureModel {
  EfficientSamFigureModel({BundledCutOutModel? files})
      : _files = files ?? BundledCutOutModel();

  final BundledCutOutModel _files;

  /// The run in progress (or finished last): the next one starts after it.
  Future<void> _last = Future.value();

  @override
  Future<bool> available() async => await _files.files() != null;

  @override
  Future<List<Mask?>> cutBoxes(ReviewImage image, List<NormRect> boxes,
      {bool Function()? cancelled}) {
    final previous = _last;
    final run = previous
        .catchError((Object _) {})
        .then((_) => _cut(image, boxes, cancelled ?? () => false));
    _last = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<List<Mask?>> _cut(ReviewImage image, List<NormRect> boxes,
      bool Function() cancelled) async {
    void check() {
      if (cancelled()) throw StateError('the cut-out model run was cancelled');
    }

    if (boxes.isEmpty) return const [];
    check();
    final files = await _files.files();
    if (files == null) throw StateError('the cut-out model is not available');
    final bytes = image.bytes;
    final (rgb, w, h) = await Isolate.run(() => planarRgbSync(bytes));
    if (w != image.width || h != image.height) {
      throw StateError('the working image is not of its size');
    }
    final runtime = OnnxRuntime();
    final values = <OrtValue>[];
    OrtSession? session;
    try {
      check();
      session = await runtime.createSession(files.encoder);
      final input = await OrtValue.fromList(rgb, [1, 3, h, w]);
      values.add(input);
      final encoded = await session.run({'batched_images': input});
      values.addAll(encoded.values);
      await session.close();
      session = null;
      final embeddings = encoded['image_embeddings'] ?? encoded.values.first;
      check();

      session = await runtime.createSession(files.decoder);
      final labels =
          await OrtValue.fromList(Float32List.fromList([2, 3]), [1, 1, 2]);
      final size = await OrtValue.fromList(Int64List.fromList([h, w]), [2]);
      values.addAll([labels, size]);
      final masks = <Mask?>[];
      for (final box in boxes) {
        check();
        final corners = await OrtValue.fromList(
            Float32List.fromList(
                [box.x0 * w, box.y0 * h, box.x1 * w, box.y1 * h]),
            [1, 1, 2, 2]);
        final Map<String, OrtValue> out;
        try {
          out = await session.run({
            'image_embeddings': embeddings,
            'batched_point_coords': corners,
            'batched_point_labels': labels,
            'orig_im_size': size,
          });
        } finally {
          await corners.dispose();
        }
        try {
          final logits = out['output_masks'];
          final ious = out['iou_predictions'];
          if (logits == null || ious == null) {
            throw StateError('the decoder gave no masks');
          }
          masks.add(maskFromLogits(await logits.asFlattenedList(),
              await ious.asFlattenedList(), w, h));
        } finally {
          for (final v in out.values) {
            await v.dispose();
          }
        }
      }
      return masks;
    } finally {
      for (final v in values) {
        await v.dispose();
      }
      await session?.close();
    }
  }
}

/// [png] (the review's working image) as the encoder's input: planar RGB floats in 0..1
/// (channel first), with its width and height.
(Float32List, int, int) planarRgbSync(Uint8List png) => withMats((mats) {
      final picture = mats.track(cv.imdecode(png, cv.IMREAD_COLOR));
      if (picture.isEmpty) throw ArgumentError('Not a readable image');
      final w = picture.cols, h = picture.rows;
      final bgr = bytesOf(picture);
      final plane = w * h;
      final out = Float32List(3 * plane);
      for (var i = 0; i < plane; i++) {
        out[i] = bgr[i * 3 + 2] / 255;
        out[plane + i] = bgr[i * 3 + 1] / 255;
        out[2 * plane + i] = bgr[i * 3] / 255;
      }
      return (out, w, h);
    });

/// The decoder's best mask (by its predicted IoU among [ious]) from [logits] (`[1, 1, n, h, w]`
/// flattened), set where the logit is at least 0; null when it is empty.
Mask? maskFromLogits(List<Object?> logits, List<Object?> ious, int w, int h) {
  final plane = w * h;
  if (ious.isEmpty || logits.length != ious.length * plane) {
    throw StateError('the decoder\'s output has an unexpected size');
  }
  var best = 0;
  for (var i = 1; i < ious.length; i++) {
    if ((ious[i]! as num) > (ious[best]! as num)) best = i;
  }
  final pixels = Uint8List(plane);
  final start = best * plane;
  var any = false;
  if (logits is Float32List) {
    for (var i = 0; i < plane; i++) {
      if (logits[start + i] >= 0) {
        pixels[i] = 255;
        any = true;
      }
    }
  } else {
    for (var i = 0; i < plane; i++) {
      if ((logits[start + i]! as num) >= 0) {
        pixels[i] = 255;
        any = true;
      }
    }
  }
  return any ? Mask(w, h, pixels) : null;
}
