// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Quality goal 1 (kids' privacy, ADR-0005): only the `data/` of an `ai_access` part
/// (`ai_access/<part>/data/`: `gateway`, and `kritzel_ai` for the key service) may talk to the
/// network. Fails when network APIs show up anywhere else in `lib/` (the OpenRouter login's
/// loopback `HttpServer` included, ADR-0016).
void main() {
  final allowedDir = RegExp(r'^lib/features/ai_access/[a-z_]+/data/');
  final networkApi = RegExp(
    r'''package:(http|dio|web_socket_channel|grpc|chopper|retrofit)/|\bHttpClient\b|\bHttpServer\b|\bWebSocket\b|\bSocket\.connect\b|\bRawSocket\b''',
  );

  test('only ai_access/<part>/data uses network APIs', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (allowedDir.hasMatch(path)) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//')) continue;
        if (networkApi.hasMatch(line)) {
          offenders.add('$path:${i + 1}: ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'Network access outside ai_access/<part>/data/ (ADR-0005)');
  });
}
