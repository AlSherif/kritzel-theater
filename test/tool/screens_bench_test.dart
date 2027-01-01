// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/screens_bench/walk.dart';
import '../../tool/themes_gallery/bench_screens.dart';

/// Plan design-speed-check, T1: the bench's screen list is the app's screens as they are, and the
/// bench knows how to show each of them.
void main() {
  test('every screen with a heading is in the bench\'s list', () {
    final ids = <String>{};
    final id = RegExp(r"screenId:\s*([^,;)]*)");
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File ||
          !file.path.endsWith('.dart') ||
          file.path.endsWith('.g.dart')) {
        continue;
      }
      for (final match in id.allMatches(file.readAsStringSync())) {
        // the ids as written; a name passed on has none
        ids.addAll(RegExp("'([a-zA-Z]+)'")
            .allMatches(match.group(1)!)
            .map((m) => m.group(1)!));
      }
    }
    expect(ids.length, greaterThan(35));
    expect({for (final screen in benchScreens) screen.id}, containsAll(ids));
  });

  test('every screen of the list is opened, each under a name of its own', () {
    final names = [for (final screen in benchScreens) screen.name];
    expect(names.toSet(), hasLength(names.length));
    expect({...openers.keys, ...steps.keys, 'home'}, names.toSet());
    for (final (screen, _) in steps.values) {
      expect(screen.isEmpty || openers.containsKey(screen), isTrue);
    }
    expect(names, containsAll(drags.keys));
    for (final screen in benchScreens) {
      expect(File(screen.source).existsSync(), isTrue, reason: screen.source);
    }
  });
}
