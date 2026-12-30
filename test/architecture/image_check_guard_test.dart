// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The image check's privacy rules (plan image-check; ADR-0042 "Pictures are checked on the
/// device before sharing"):
/// (a) it never runs before an AI send or at scan time: nothing in `ai_access` and no file of
///     the parts `ai_scan`, `scanning` and `review` of `drawings` reaches it;
/// (b) its result is never sent or stored: no file of the part imports `ai_access`, an HTTP
///     client, `shared_preferences`, drift or `dart:io`, except the pinned model's opener
///     (`data/bundled_image_check_model.dart`, which copies the model and nothing else).
/// Logging is covered for all of `lib/` by `no_logging_guard_test.dart`.
void main() {
  const part = 'lib/features/drawings/image_check';
  const opener = '$part/data/bundled_image_check_model.dart';

  /// The Dart files under [dir], by path, without comment lines.
  Map<String, String> sources(String dir) => {
        for (final entity in Directory(dir).listSync(recursive: true))
          if (entity is File && entity.path.endsWith('.dart'))
            entity.path.replaceAll(r'\', '/'): [
              for (final line in entity.readAsLinesSync())
                if (!line.trimLeft().startsWith('//')) line,
            ].join('\n'),
      };

  /// What reaches the image check: an import of its part, or one of its names.
  final reaches =
      RegExp(r'''image_check/|\b(CheckPictures|sharePicturesAfterCheck|'''
          r'''checkPicturesProvider|pictureCheckersProvider|PictureChecker|'''
          r'''ScoreChecker|OnnxPictureScorer)\b''');

  final forbidden = <String, RegExp>{
    'ai_access': RegExp(r'''import\s+['"][^'"]*ai_access'''),
    'an HTTP client': RegExp(r'''import\s+['"]package:http/'''),
    'shared_preferences':
        RegExp(r'''import\s+['"]package:shared_preferences/'''),
    'drift': RegExp(r'''import\s+['"]package:drift'''),
    'dart:io': RegExp(r'''import\s+['"]dart:io['"]'''),
  };

  test('(a) nothing before an AI send or at scan time reaches the check', () {
    final files = {
      ...sources('lib/features/ai_access'),
      for (final p in ['ai_scan', 'scanning', 'review'])
        ...sources('lib/features/drawings/$p'),
    };
    expect(files.length, greaterThan(50));
    final offenders = [
      for (final MapEntry(key: path, value: source) in files.entries)
        if (reaches.hasMatch(source)) path,
    ];
    expect(offenders, isEmpty,
        reason: 'the image check runs only on export and upload');
  });

  test('(b) the part sends and stores nothing', () {
    final files = sources(part);
    expect(files.keys, contains(opener));
    final offenders = [
      for (final MapEntry(key: path, value: source) in files.entries)
        for (final MapEntry(key: what, value: pattern) in forbidden.entries)
          if (pattern.hasMatch(source) &&
              !(path == opener && what == 'dart:io'))
            '$path imports $what',
    ];
    expect(offenders, isEmpty,
        reason: 'the result never leaves the device and is never stored');
  });

  test('the patterns find what they look for', () {
    expect(reaches.hasMatch("import '../../image_check/image_check.dart';"),
        isTrue);
    expect(
        reaches.hasMatch('final c = ref.read(checkPicturesProvider);'), isTrue);
    expect(reaches.hasMatch("import '../library/library.dart';"), isFalse);
    expect(forbidden['dart:io']!.hasMatch("import 'dart:io';"), isTrue);
    expect(
        forbidden['an HTTP client']!
            .hasMatch("import 'package:http/http.dart' as http;"),
        isTrue);
  });
}
