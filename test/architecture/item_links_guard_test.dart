// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ADR-0033 (risk "the shell's `open` grows rules"): `lib/app/item_links.dart` maps a kind to
/// its owner's opener and finds a page on the stack; it reaches the modules only through their
/// public entries (`lib/features/<module>/<module>.dart`), never a module's inside, and no
/// other file of the shell.
void main() {
  test('lib/app/item_links.dart imports only the modules\' entries', () {
    final source = File('lib/app/item_links.dart').readAsStringSync();
    final imports =
        RegExp(r'''^import\s+'([^']+)'(?:\s+as\s+\w+)?''', multiLine: true)
            .allMatches(source)
            .map((m) => m.group(1)!)
            .toList();
    expect(imports, isNotEmpty);
    final entry = RegExp(r'^\.\./features/(\w+)/\1\.dart$');
    for (final import in imports) {
      if (import.startsWith('package:') || import.startsWith('dart:')) {
        expect(
            import,
            anyOf(startsWith('package:flutter_riverpod/'),
                startsWith('package:material_ui/')),
            reason: 'only Riverpod and Material beside the modules');
        continue;
      }
      expect(entry.hasMatch(import), isTrue,
          reason: '$import is not a module entry');
    }
  });
}
