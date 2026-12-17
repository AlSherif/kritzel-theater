// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

// The memory rule for OpenCV in `drawings` (plan native-crash, docs/modules/drawings.md
// "OpenCV memory"): a Mat's pixels live in native memory that its finalizer frees once the Mat
// is unreachable, at any allocation. `Mat.data` is a view of that memory with no reference back
// to the Mat, so `Uint8List.fromList(cv.max(a, b).data)` may copy memory that was freed in
// between: wrong bytes, or a SIGSEGV in a busy worker isolate. Therefore:
// - every Mat (and Vec) a function creates is tracked by a [MatScope] that is disposed in a
//   `finally` (or disposed in a `finally` by hand), so it is freed early and deterministically;
//   a Mat a function returns is not tracked, its caller owns it;
// - every pixel read goes through [bytesOf], [int32sOf] or [floatsOf] and every pixel write
//   through [matFromBytes] or [matFromInt32s]: they keep the Mat reachable while its memory is
//   touched. This file is the only one in the modules' `data/` folders that touches `.data` or
//   `.dataPtr` (test/architecture/opencv_memory_guard_test.dart).

/// Owns the Mats and Vecs of one computation and frees them together, newest first.
///
/// ```dart
/// final mats = MatScope();
/// try {
///   final gray = mats.track(cv.cvtColor(image, cv.COLOR_BGR2GRAY));
///   return bytesOf(gray);
/// } finally {
///   mats.dispose();
/// }
/// ```
/// Being in the scope's list also keeps each object reachable until [dispose].
final class MatScope {
  final _owned = <ffi.Finalizable>[];

  /// Takes [object] (a [cv.Mat], a [cv.VecMat] or another OpenCV object or vector) into the
  /// scope and returns it.
  T track<T extends ffi.Finalizable>(T object) {
    if (object is! cv.CvObject && object is! cv.Vec) {
      throw ArgumentError.value(object, 'object', 'not an OpenCV object');
    }
    _owned.add(object);
    return object;
  }

  /// Frees everything tracked, in reverse order. Harmless to call again; the scope can be used
  /// further afterwards.
  void dispose() {
    for (final object in _owned.reversed) {
      switch (object) {
        case cv.CvObject():
          object.dispose();
        case cv.Vec():
          object.dispose();
      }
    }
    _owned.clear();
  }
}

/// [body] with a fresh [MatScope] that is disposed when [body] returns or throws. What [body]
/// returns must not be tracked by the scope.
R withMats<R>(R Function(MatScope mats) body) {
  final mats = MatScope();
  try {
    return body(mats);
  } finally {
    mats.dispose();
  }
}

/// A copy of [mat]'s pixels (all channels, row by row). [mat] must be continuous (clone a
/// region first).
Uint8List bytesOf(cv.Mat mat) {
  _checkContinuous(mat);
  final copy = Uint8List.fromList(mat.data);
  _keepAlive(mat);
  return copy;
}

/// A copy of [mat]'s values; [mat] holds 32-bit integers (`CV_32S`, any channel count).
Int32List int32sOf(cv.Mat mat) {
  _checkContinuous(mat);
  _checkDepth(mat, cv.MatType.CV_32S, 'CV_32S');
  final copy = Int32List.fromList(
      mat.dataPtr.cast<ffi.Int32>().asTypedList(mat.total * mat.channels));
  _keepAlive(mat);
  return copy;
}

/// A copy of [mat]'s values; [mat] holds 32-bit floats (`CV_32F`, any channel count).
Float32List floatsOf(cv.Mat mat) {
  _checkContinuous(mat);
  _checkDepth(mat, cv.MatType.CV_32F, 'CV_32F');
  final copy = Float32List.fromList(
      mat.dataPtr.cast<ffi.Float>().asTypedList(mat.total * mat.channels));
  _keepAlive(mat);
  return copy;
}

/// A new [width] × [height] Mat of [type] (default 8-bit, one channel) holding a copy of
/// [bytes], which must fill it exactly. The caller owns it.
cv.Mat matFromBytes(List<int> bytes, int width, int height,
    [cv.MatType type = cv.MatType.CV_8UC1]) {
  final mat = cv.Mat.zeros(height, width, type);
  final view = mat.data;
  if (bytes.length != view.length) {
    mat.dispose();
    throw ArgumentError.value(bytes.length, 'bytes.length',
        'must be ${view.length} for a $width × $height Mat of $type');
  }
  view.setAll(0, bytes);
  _keepAlive(mat);
  return mat;
}

/// A new [width] × [height] Mat of 32-bit integers (`CV_32SC1`) holding a copy of [values],
/// which must fill it exactly. The caller owns it.
cv.Mat matFromInt32s(Int32List values, int width, int height) {
  final mat = cv.Mat.zeros(height, width, cv.MatType.CV_32SC1);
  if (values.length != mat.total) {
    mat.dispose();
    throw ArgumentError.value(values.length, 'values.length',
        'must be ${width * height} for a $width × $height Mat');
  }
  mat.dataPtr.cast<ffi.Int32>().asTypedList(mat.total).setAll(0, values);
  _keepAlive(mat);
  return mat;
}

void _checkContinuous(cv.Mat mat) {
  if (!mat.isContinuous) {
    throw ArgumentError.value(mat, 'mat', 'not continuous (clone a region)');
  }
}

void _checkDepth(cv.Mat mat, int depth, String name) {
  if (mat.type.depth != depth) {
    throw ArgumentError.value(mat, 'mat', 'must hold $name values');
  }
}

/// Touches [object] after its memory was used, so it stays reachable until then even if the
/// compiler drops the last use of a local earlier. Never inlined, so the use can't be
/// optimised away.
@pragma('vm:never-inline')
void _keepAlive(Object? object) {}
