// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../domain/picture_check.dart';
import 'bundled_image_check_model.dart';
import 'imaging/opencv_check_input.dart';

/// [PictureScorer] with Marqo nsfw-image-detection-384 on ONNX Runtime (`flutter_onnxruntime`;
/// plan image-check): one picture at a time, its input built off the UI isolate, the logits
/// `[nsfw, safe]` through a softmax, the score is the first.
///
/// The session is opened per [scores] call and closed before it returns: nothing stays loaded.
/// The tensor names are read from the session. Runs wait for each other, and a cancelled run
/// stops after its current picture. A picture that can't be decoded or run scores null. Nothing
/// here logs pictures, scores or times.
class OnnxPictureScorer implements PictureScorer {
  OnnxPictureScorer({BundledImageCheckModel? files})
      : _files = files ?? BundledImageCheckModel();

  final BundledImageCheckModel _files;

  /// The run in progress (or finished last): the next one starts after it.
  Future<void> _last = Future.value();

  @override
  Future<bool> available() async => await _files.file() != null;

  @override
  Future<List<double?>> scores(List<Uint8List> pictures,
      {bool Function()? cancelled, void Function(int done)? onProgress}) {
    final previous = _last;
    final run = previous.catchError((Object _) {}).then((_) =>
        _score(pictures, cancelled ?? () => false, onProgress ?? (_) {}));
    _last = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<List<double?>> _score(List<Uint8List> pictures,
      bool Function() cancelled, void Function(int done) onProgress) async {
    void check() {
      if (cancelled()) throw StateError('the image check run was cancelled');
    }

    if (pictures.isEmpty) return const [];
    check();
    final path = await _files.file();
    if (path == null) return List.filled(pictures.length, null);
    final scores = <double?>[];
    OrtSession? session;
    try {
      session = await OnnxRuntime().createSession(path);
      final inputName = session.inputNames.first;
      final outputName = session.outputNames.first;
      for (final picture in pictures) {
        check();
        scores.add(await _one(session, inputName, outputName, picture));
        onProgress(scores.length);
      }
      return scores;
    } finally {
      await session?.close();
    }
  }

  /// One picture's score, or null when it can't be read or run.
  Future<double?> _one(OrtSession session, String inputName, String outputName,
      Uint8List picture) async {
    final input = await _inputOf(picture);
    if (input == null) return null;
    final values = <OrtValue>[];
    try {
      final tensor = await OrtValue.fromList(
          input, [1, 3, checkInputSize, checkInputSize]);
      values.add(tensor);
      final out = await session.run({inputName: tensor});
      values.addAll(out.values);
      final logits = out[outputName];
      if (logits == null) return null;
      return nsfwScore(await logits.asFlattenedList());
    } on Object {
      return null;
    } finally {
      for (final v in values) {
        await v.dispose();
      }
    }
  }
}

/// [picture]'s input tensor, built off the UI isolate.
Future<Float32List?> _inputOf(Uint8List picture) =>
    Isolate.run(() => checkInputSync(picture));

/// The softmax of the first of two [logits] (`[nsfw, safe]`); null when they are not two finite
/// numbers.
double? nsfwScore(List<Object?> logits) {
  if (logits.length != 2) return null;
  final [nsfw, safe] = [for (final l in logits) (l as num?)?.toDouble()];
  if (nsfw == null || safe == null || !nsfw.isFinite || !safe.isFinite) {
    return null;
  }
  return 1 / (1 + math.exp(safe - nsfw));
}
