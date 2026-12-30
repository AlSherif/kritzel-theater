// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Plan figure-light-owned-by-lighting (review "Lights & stage" H5, Decision 9): a figure's
/// light is the part `lighting`'s object. The figure builds it and mounts its layers; only code
/// under `lib/features/theater/lighting/` writes it. Dart has no part-private setter across
/// files and the boundary checker sees imports, not assignments, so this test reads the code:
/// no file under `lib/features/theater/` outside `lighting/` assigns to a member of a figure's
/// light, and the port `LitSprite` declares no setter.
void main() {
  test('only the part lighting writes a figure\'s light', () {
    final offenders = <String>[];
    for (final file in Directory('lib/features/theater')
        .listSync(recursive: true)
        .whereType<File>()) {
      final path = file.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') ||
          path.startsWith('lib/features/theater/lighting/')) {
        continue;
      }
      for (final write in lightWrites(file.readAsStringSync())) {
        offenders.add('$path: $write');
      }
    }
    expect(offenders, isEmpty,
        reason: 'a figure reads its SpriteLight (behind, over, visibility); '
            'the stage\'s lights in lighting/ write it');
  });

  test('the port LitSprite declares no setter', () {
    final port =
        File('lib/features/theater/lighting/presentation/lit_sprite.dart')
            .readAsStringSync();
    expect(
        RegExp(r'^\s*set\s+\w+\s*\(', multiLine: true).hasMatch(port), isFalse,
        reason: 'the port is read-only; what lighting writes is the light');
  });

  test('the guard finds a write to a light, plain or in a cascade', () {
    expect(lightWrites('figure.light.key = null;'), isNotEmpty);
    expect(lightWrites('figure.light\n  ..glow = g\n  ..visibility = 0.5;'),
        hasLength(1));
    expect(lightWrites('light.nightLift=1.08;'), isNotEmpty);
    expect(lightWrites('_light.contourGlow = 0.2;'), isNotEmpty);
    expect(lightWrites('figure.light?.detail = d;'), isNotEmpty);
    // Reads, comparisons and other objects' members are not writes.
    expect(lightWrites('final v = light.visibility;'), isEmpty);
    expect(lightWrites('if (light.key == null) return;'), isEmpty);
    expect(lightWrites('_glow.opacity = 0;'), isEmpty);
    expect(lightWrites('_effect.reduceMotion = reduce;'), isEmpty);
    expect(lightWrites('final light = SpriteLight(art, mirror: m);'), isEmpty);
  });
}

/// The members of `SpriteLight` that `lighting` writes.
const _written =
    'key|detail|nightLift|contourGlow|glow|glowBoost|reduceMotion|visibility';

/// A write to one of them through something named `light` (`figure.light`, `_light`, a local
/// `light`): `light.<member> = …`, or a cascade on it (`light ..<member> = …`). Whitespace and
/// line breaks are ignored.
final _write =
    RegExp(r'\b_?light\??(?:\.\.|\.)(?:[^;]*?\.\.)?(' + _written + r')=(?!=)');

/// The writes to a figure's light in [code], one per statement.
List<String> lightWrites(String code) => [
      for (final match
          in _write.allMatches(code.replaceAll(RegExp(r'\s+'), '')))
        match.group(0)!,
    ];
