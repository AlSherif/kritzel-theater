// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Exploration U29 (plan library-polish, Decision 3): the UI names a drawing with one word, in
/// English "picture", in German "Bild". Code and docs keep the domain term "drawing". Fails when
/// a user-facing string uses one of the rejected words for it.
void main() {
  Map<String, String> strings(String path) => {
        for (final MapEntry(:key, :value)
            in (jsonDecode(File(path).readAsStringSync())
                    as Map<String, Object?>)
                .entries)
          if (!key.startsWith('@') && value is String) key: value,
      };

  test('English says "picture", never "drawing" or "image"', () {
    final en = strings('lib/core/l10n/app_en.arb');
    final rejected = RegExp(r'\b(drawings?|images?)\b', caseSensitive: false);
    final offenders = [
      for (final MapEntry(:key, :value) in en.entries)
        // A drawing style the AI names as a tag, not the family's picture.
        if (key != 'tagWordLineDrawing' && rejected.hasMatch(value))
          '$key: $value',
    ];
    expect(offenders, isEmpty);
    // The word is there (the check above reads the right file).
    expect(en['tabImages'], 'Pictures');
  });

  test('German says "Bild", never "Zeichnung"', () {
    final de = strings('lib/core/l10n/app_de.arb');
    final rejected = RegExp('zeichnung', caseSensitive: false);
    final offenders = [
      for (final MapEntry(:key, :value) in de.entries)
        if (key != 'tagWordLineDrawing' && rejected.hasMatch(value))
          '$key: $value',
    ];
    expect(offenders, isEmpty);
    expect(de['tabImages'], 'Bilder');
  });

  // A key given twice parses as the last one and silently replaces the first string
  // (plan prompt-screen: a second "reviewTitle" renamed the figure review).
  for (final path in ['lib/core/l10n/app_en.arb', 'lib/core/l10n/app_de.arb']) {
    test('$path names every key once', () {
      final keys = [
        for (final match in RegExp(r'^  "([^"]+)":', multiLine: true)
            .allMatches(File(path).readAsStringSync()))
          match.group(1)!,
      ];
      final seen = <String>{};
      expect([
        for (final k in keys)
          if (!seen.add(k)) k
      ], isEmpty);
      expect(keys, contains('tabImages'));
    });
  }
}
