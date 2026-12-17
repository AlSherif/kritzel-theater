// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Plan native-crash: a view of a Mat's pixels (`.data`, `.dataPtr`) keeps nothing alive, so a
/// copy taken from it may read memory the Mat's finalizer already freed. In the modules' `data/`
/// folders (the parts of `drawings` included), only `library/data/imaging/opencv_memory.dart`
/// touches them (`bytesOf`, `matFromBytes`, …). Fails when `.data` or `.dataPtr` shows up in
/// another file there that imports OpenCV (other `.data` uses, such as drift rows, are no Mats).
void main() {
  const featuresDir = 'lib/features/';
  const helper =
      '${featuresDir}drawings/library/data/imaging/opencv_memory.dart';
  final importsOpenCv = RegExp(r'''import\s+['"]package:opencv_dart/''');
  final rawPixels = RegExp(r'\.(data|dataPtr)\b');

  /// [line] without a trailing `// …` comment (good enough for this code: no `//` in strings).
  String code(String line) {
    final comment = line.indexOf('//');
    return comment < 0 ? line : line.substring(0, comment);
  }

  test('only $helper reads or writes Mat pixels directly in data/', () {
    final checked = <String>[];
    final offenders = <String>[];
    for (final entity in Directory(featuresDir).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path == helper || !path.contains('/data/')) continue;
      final source = entity.readAsStringSync();
      if (!importsOpenCv.hasMatch(source)) continue;
      checked.add(path);
      final lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (rawPixels.hasMatch(code(lines[i]))) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    // The OpenCV files are still where the guard looks.
    expect(checked.length, greaterThanOrEqualTo(9), reason: '$checked');
    expect(offenders, isEmpty,
        reason: 'Read and write Mat pixels through $helper (bytesOf, '
            'int32sOf, floatsOf, matFromBytes, matFromInt32s)');
  });

  // ADR-0008: all OpenCV access stays in `drawings`' data layers, behind domain ports (review
  // A4 moved the stage sets' contact sheet there from `stories`).
  test('only data/ folders of drawings import OpenCV', () {
    final inDrawingsData = RegExp(r'^lib/features/drawings/(.+/)?data/');
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (importsOpenCv.hasMatch(entity.readAsStringSync()) &&
          !inDrawingsData.hasMatch(path)) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'OpenCV belongs in lib/features/drawings/<part>/data/');
  });

  test('the pattern catches the raw reads it is meant for', () {
    for (final line in [
      'return Uint8List.fromList(cv.max(blurred, maskMat).data);',
      'mat.data.setAll(0, pixels);',
      'markerMat.dataPtr.cast<ffi.Int32>()',
    ]) {
      expect(rawPixels.hasMatch(code(line)), isTrue, reason: line);
    }
    for (final line in [
      '// a view of mat.data dangles once the Mat is gone',
      'final version = metadata.dataVersion;',
      'final db = library.database;',
    ]) {
      expect(rawPixels.hasMatch(code(line)), isFalse, reason: line);
    }
  });
}
