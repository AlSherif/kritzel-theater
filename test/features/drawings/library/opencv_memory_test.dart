// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:ffi' as ffi;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/library/data/imaging/opencv_memory.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

final class _Cell extends ffi.Struct {
  @ffi.Int32()
  external int value;
}

/// An OpenCV vector that records when it is freed (and has nothing else).
final class _Probe extends cv.Vec<_Cell, int> {
  _Probe(this.name, this.freed) : super.fromPointer(ffi.nullptr);

  final String name;
  final List<String> freed;

  @override
  void freeNative() => freed.add(name);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('MatScope', () {
    test('frees what it tracks in reverse order, once', () {
      final freed = <String>[];
      final scope = MatScope();
      for (final name in ['a', 'b', 'c']) {
        expect(scope.track(_Probe(name, freed)).name, name);
      }
      scope.dispose();
      expect(freed, ['c', 'b', 'a']);
      scope.dispose();
      expect(freed, ['c', 'b', 'a'], reason: 'a second dispose frees nothing');
    });

    test('disposes Mats and VecMats', () {
      final scope = MatScope();
      final mat = scope.track(cv.Mat.zeros(4, 3, cv.MatType.CV_8UC3));
      final channels = scope.track(cv.split(mat));
      expect(channels.length, 3);
      scope.dispose();
      expect(mat.isDisposed, isTrue);
      expect(channels.isDisposed, isTrue);
      mat.dispose(); // Disposing again by hand is harmless.
    });

    test('refuses objects that are not OpenCV objects', () {
      expect(() => MatScope().track(_NotOpenCv()), throwsArgumentError);
    });

    test('withMats disposes when the body returns or throws', () {
      late cv.Mat kept;
      final bytes = withMats((mats) {
        kept = mats.track(matFromBytes([1, 2, 3, 4], 2, 2));
        return bytesOf(kept);
      });
      expect(bytes, [1, 2, 3, 4]);
      expect(kept.isDisposed, isTrue);

      late cv.Mat thrown;
      expect(
          () => withMats<void>((mats) {
                thrown = mats.track(cv.Mat.zeros(2, 2, cv.MatType.CV_8UC1));
                throw StateError('fails');
              }),
          throwsStateError);
      expect(thrown.isDisposed, isTrue);
    });
  });

  group('pixel copies', () {
    test('bytesOf copies: the copy outlives the Mat', () {
      final mat = matFromBytes(
          [for (var i = 0; i < 12; i++) i], 2, 2, cv.MatType.CV_8UC3);
      final copy = bytesOf(mat);
      mat.dispose();
      expect(copy, [for (var i = 0; i < 12; i++) i]);
      copy[0] = 99; // A plain Dart list.
      expect(copy[0], 99);
    });

    test('bytesOf refuses a region that is not continuous', () {
      final mat = cv.Mat.zeros(4, 4, cv.MatType.CV_8UC1);
      final region = mat.region(cv.Rect(1, 1, 2, 2));
      expect(() => bytesOf(region), throwsArgumentError);
      expect(bytesOf(region.clone()), Uint8List(4));
    });

    test('int32sOf and floatsOf copy values of their type only', () {
      final ints = matFromInt32s(Int32List.fromList([-1, 0, 7, 1 << 20]), 2, 2);
      expect(int32sOf(ints), [-1, 0, 7, 1 << 20]);
      expect(() => floatsOf(ints), throwsArgumentError);
      final floats = ints.convertTo(cv.MatType.CV_32FC1);
      expect(floatsOf(floats), [-1.0, 0.0, 7.0, 1048576.0]);
      expect(() => int32sOf(floats), throwsArgumentError);
      expect(() => bytesOf(floats), returnsNormally);
    });

    test('matFromBytes and matFromInt32s need the exact size', () {
      expect(() => matFromBytes([1, 2, 3], 2, 2), throwsArgumentError);
      expect(() => matFromBytes([1, 2, 3, 4, 5], 2, 2), throwsArgumentError);
      expect(() => matFromInt32s(Int32List(3), 2, 2), throwsArgumentError);
      final mat = matFromBytes([1, 2, 3, 4, 5, 6], 3, 2);
      expect((mat.cols, mat.rows, mat.channels), (3, 2, 1));
    });
  });
}

final class _NotOpenCv implements ffi.Finalizable {}
