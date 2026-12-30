// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';

import 'gateway_entry_test.dart' show exportsOf;
import 'port_providers_test.dart' show featureSources;

/// The model entries' guard (plan module-model-entries, Decision 8; ADR-0041): a model entry
/// (`<module>/<module>_model.dart` or `<module>/<part>/<part>_model.dart`)
/// - exports with `show` lists, except a part entry that is pure as a whole (it exports only
///   `domain/` files, like `stories/script/script.dart`), which its module's barrel exports
///   whole too;
/// - and, for a module's model entry, shows only names its barrel shows, so no interface widens.
/// The named exceptions below are the storage format's reader of `stories` and its error types
/// (ADR-0040, plan web-stage-spike): the barrel offers the story store, not the reader.
/// That a model entry's compile closure is pure is the boundary check's part
/// (`scripts/check_boundaries.py`).
const modelEntryExceptions = {
  'stories': {'decodeStory', 'StoryFormatException', 'StoryFormatProblem'},
};

/// Whether the entry at [path] (below `lib/features`) in [files] exports only `domain/` files.
bool _pureAsWhole(Map<String, String> files, String path) {
  final source = files[path];
  return source != null &&
      exportsOf(source).every((e) => e.uri.startsWith('domain/'));
}

/// What is wrong with the model entries in [files] (Dart sources keyed by their path below
/// `lib/features`).
List<String> modelEntryProblems(Map<String, String> files,
    {Map<String, Set<String>> exceptions = modelEntryExceptions}) {
  final problems = <String>[];
  for (final path in files.keys.toList()..sort()) {
    final segments = path.split('/');
    final module = segments.first;
    final moduleEntry =
        segments.length == 2 && segments[1] == '${module}_model.dart';
    final partEntry =
        segments.length == 3 && segments[2] == '${segments[1]}_model.dart';
    if (!moduleEntry && !partEntry) continue;
    final folder = segments.sublist(0, segments.length - 1).join('/');
    final exports = exportsOf(files[path]!);
    for (final export in exports) {
      if (export.shown != null) continue;
      final target = '$folder/${export.uri}';
      final targetSegments = export.uri.split('/');
      final pureEntry = targetSegments.length == 2 &&
          targetSegments[1] == '${targetSegments[0]}.dart' &&
          _pureAsWhole(files, target);
      final barrelWhole = moduleEntry &&
          exportsOf(files['$module/$module.dart'] ?? '')
              .any((e) => e.uri == export.uri && e.shown == null);
      if (!pureEntry || (moduleEntry && !barrelWhole)) {
        problems.add('$path: ${export.uri}: no show list');
      }
    }
    if (!moduleEntry) continue;
    final barrelNames = {
      for (final export in exportsOf(files['$module/$module.dart'] ?? ''))
        ...?export.shown,
    };
    final allowed = exceptions[module] ?? const <String>{};
    for (final export in exports) {
      for (final name in export.shown ?? const <String>[]) {
        if (!barrelNames.contains(name) && !allowed.contains(name)) {
          problems.add('$path: shows $name, which $module.dart does not');
        }
      }
    }
  }
  return problems;
}

void main() {
  test('model entries show with lists and widen no barrel', () {
    final files = featureSources();
    expect(files.keys.where((p) => p.endsWith('_model.dart')), isNotEmpty);
    expect(modelEntryProblems(files), isEmpty);
  });

  group('the guard finds', () {
    Map<String, String> project(String moduleModel, String partModel) => {
          'm/m.dart': "export 'a/domain/t.dart' show T;\n"
              "export 'b/b.dart';\n",
          'm/m_model.dart': moduleModel,
          'm/a/a_model.dart': partModel,
          'm/a/domain/t.dart': 'class T {}\nclass Hidden {}\n',
          'm/b/b.dart': "export 'domain/u.dart';\n",
          'm/b/domain/u.dart': 'class U {}\n',
          'm/c/c.dart': "export 'domain/v.dart';\n"
              "export 'presentation/w.dart' show W;\n",
        };

    test('nothing for show lists within the barrel and a pure part entry', () {
      expect(
          modelEntryProblems(project(
              "export 'a/a_model.dart' show T;\nexport 'b/b.dart';\n",
              "export 'domain/t.dart' show T, Hidden;\n")),
          isEmpty);
    });

    test('an export without a show list', () {
      expect(
          modelEntryProblems(project("export 'a/a_model.dart' show T;\n",
              "export 'domain/t.dart';\n")),
          ['m/a/a_model.dart: domain/t.dart: no show list']);
    });

    test('a part entry that is not pure as a whole, exported whole', () {
      expect(
          modelEntryProblems(project(
              "export 'a/a_model.dart' show T;\nexport 'c/c.dart';\n",
              "export 'domain/t.dart' show T;\n")),
          ['m/m_model.dart: c/c.dart: no show list']);
    });

    test('a name the barrel does not show', () {
      expect(
          modelEntryProblems(project(
              "export 'a/a_model.dart' show T, Hidden;\n",
              "export 'domain/t.dart' show T, Hidden;\n")),
          ['m/m_model.dart: shows Hidden, which m.dart does not']);
    });

    test('a named exception passes', () {
      expect(
          modelEntryProblems(
              project("export 'a/a_model.dart' show T, Hidden;\n",
                  "export 'domain/t.dart' show T, Hidden;\n"),
              exceptions: const {
                'm': {'Hidden'}
              }),
          isEmpty);
    });
  });
}
