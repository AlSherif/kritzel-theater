// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Native code home rule (architecture §8, ADR-0021, plan own-neural-voice decision 10): an own
/// platform channel is named `kritzel/<module>/<name>`, and its Dart side lives only in that
/// module's `data/` (or a `data/` of one of its parts, e.g. `audio/voices/data/`). Fails on a
/// channel string anywhere else in `lib/`, or one without a module.
List<String> misplacedChannels(Directory root) {
  final channel = RegExp(r'''['"]kritzel/([a-z_]+)(/[a-z_]+)?['"]''');
  final offenders = <String>[];
  for (final entity in root.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll(r'\', '/');
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimLeft();
      if (line.startsWith('//')) continue;
      for (final match in channel.allMatches(line)) {
        final module = match[1]!;
        final home = RegExp('/features/$module/([a-z_]+/)?data/');
        if (match[2] == null || !home.hasMatch(path)) {
          offenders.add('$path:${i + 1}: ${match[0]}');
        }
      }
    }
  }
  return offenders;
}

void main() {
  test('every own channel sits in its module\'s data/', () {
    expect(misplacedChannels(Directory('lib')), isEmpty,
        reason: 'channels are named kritzel/<module>/<name> and live in '
            'lib/features/<module>/data/ or lib/features/<module>/<part>/data/');
  });

  group('the guard finds', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('channels'));
    tearDown(() => root.deleteSync(recursive: true));

    void plant(String path, String code) => File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(code);

    test('a channel in the wrong folder or without a module', () {
      plant('features/audio/voices/presentation/a.dart',
          "const c = MethodChannel('kritzel/audio/personal_voice');");
      plant('features/drawings/data/b.dart',
          "const c = MethodChannel('kritzel/audio/x');");
      plant('features/audio/voices/data/c.dart',
          "const c = MethodChannel('kritzel/personal_voice');");
      plant('features/theater/data/d.dart',
          "const c = MethodChannel('kritzel/audio/personal_voice');");
      plant('features/audio/voices/data/ok.dart',
          "const c = MethodChannel('kritzel/audio/personal_voice');");
      plant('features/theater/data/ok.dart',
          "const c = MethodChannel('kritzel/theater/x');");
      expect(misplacedChannels(root), hasLength(4));
    });
  });
}
