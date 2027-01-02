// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'gateway_entry_test.dart' show exportsOf;

/// The guard of the trimmed part entries of `theater` (review "Lights & stage" H3): the entries
/// of `effects` (`effects.dart`, `effects_model.dart`), of `particles` (`particles.dart`,
/// `particles_model.dart`) and of `weather` (`weather.dart`) show only what the other parts of `theater` use. Every `export` carries a `show` list, and every
/// name it shows is named in the code of at least one file of another part that imports (or
/// re-exports) that entry, a `part of` file counting with its library. Tests, tools and the
/// labs reach anything else through the part's own files. The boundary checker sees import
/// paths only; this keeps the entries from widening again.

/// The trimmed entries, each with its part.
const entries = {
  'lib/features/theater/effects/effects.dart': 'effects',
  'lib/features/theater/effects/effects_model.dart': 'effects',
  'lib/features/theater/particles/particles.dart': 'particles',
  'lib/features/theater/particles/particles_model.dart': 'particles',
  'lib/features/theater/weather/weather.dart': 'weather',
};

/// [source] without its comment lines.
String codeOf(String source) => source
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

/// What is wrong with an entry's [source], given the code of the files of other parts that use
/// it ([users]): an export without a `show` list, or a shown name none of them names.
List<String> entryProblems(String source, List<String> users) {
  final code = users.map(codeOf).toList();
  return [
    for (final export in exportsOf(source))
      if (export.shown == null)
        '${export.uri}: no show list'
      else
        for (final name in export.shown!)
          if (!code
              .any((c) => RegExp('\\b${RegExp.escape(name)}\\b').hasMatch(c)))
            '${export.uri}: shows $name, which no other part uses',
  ];
}

/// The code of the `theater` files outside [part] that import or re-export [entry] (a path
/// under `lib/features/theater/`), with the `part of` files of those libraries.
List<String> usersOf(String entry, String part) {
  final suffix = entry.split('/').skip(3).join('/'); // <part>/<entry>.dart
  final files = {
    for (final f in Directory('lib/features/theater')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')))
      f.path: f.readAsStringSync(),
  };
  final direct = {
    for (final MapEntry(:key, :value) in files.entries)
      if (!key.startsWith('lib/features/theater/$part/') &&
          RegExp("(import|export)\\s+'[^']*${RegExp.escape(suffix)}'")
              .hasMatch(value))
        key,
  };
  final parts = {
    for (final MapEntry(:key, :value) in files.entries)
      if (RegExp(r"^part of '([^']+)';", multiLine: true).firstMatch(value)
          case final m?)
        if (direct.contains(
            '${File(key).parent.path}/${m[1]}'.replaceAll('/./', '/')))
          key,
  };
  return [
    for (final f in {...direct, ...parts}) files[f]!
  ];
}

void main() {
  for (final MapEntry(key: entry, value: part) in entries.entries) {
    test('$entry shows only what the other parts use', () {
      final source = File(entry).readAsStringSync();
      final users = usersOf(entry, part);
      expect(exportsOf(source), isNotEmpty);
      expect(users, isNotEmpty);
      expect(entryProblems(source, users), isEmpty);
    });
  }

  group('the guard finds', () {
    test('an export without a show list', () {
      expect(entryProblems("export 'domain/bolt.dart';\n", const []),
          ['domain/bolt.dart: no show list']);
    });

    test('a shown name no other part uses, comments not counting', () {
      expect(
          entryProblems(
              "export 'domain/light_rig.dart' show LightRig, mixLinear;\n",
              const ['final LightRig rig;\n// mixLinear in a comment\n']),
          ['domain/light_rig.dart: shows mixLinear, which no other part uses']);
    });

    test('nothing when every shown name is used', () {
      expect(
          entryProblems("export 'domain/stage_look.dart' show StageLook;\n",
              const ["import '../../effects/effects.dart';\nStageLook? l;\n"]),
          isEmpty);
    });
  });
}
