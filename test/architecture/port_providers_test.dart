// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'gateway_entry_test.dart' show exportsOf;

/// The port-typed provider guard (review of the module entry points, M6; plan
/// module-model-entries, Decision 7; ADR-0041): every module's barrel
/// `lib/features/<module>/<module>.dart`
/// - exports a `presentation/` file or a part entry only with a `show` list (a part entry that
///   exports no `presentation/` file is pure as a whole and may go without one);
/// - shows only providers whose value type (the last type argument of the provider's type; the
///   first for a `.family`; a function type's return type; a collection's element type; `?`
///   dropped) is declared in a `domain/` file under `lib/features`. A value type declared in a
///   `data/` file always fails. Every other provider is a named exception below, with its reason,
///   and an exception that no barrel needs any more fails too.
/// The boundary checker sees import paths only; this guard reads the provider declarations.

/// The providers a barrel may show although their value type is not declared in a `domain/`
/// file, each with its reason. Only flags, ports that open screens or make sound (declared in
/// `presentation/` because they hand out Flutter types) and time marks belong here.
const providerExceptions = {
  'aiAccountConnectedProvider': 'a flag (bool)',
  'aiAllowanceInUseProvider': 'a flag (bool)',
  'aiNeedsSetUpProvider': 'a flag (bool)',
  'oneTapRunningProvider': 'a flag (bool)',
  'newSinceProvider': 'a time mark (DateTime)',
  'newSoundsSinceProvider': 'a time mark (DateTime)',
  'storyEditingProvider': 'a screen port (StoryEditing opens the editor)',
  'storyStageProvider': 'a screen port (StoryStage opens the theater)',
  'visitLibraryProvider': 'a screen port (VisitLibrary opens the library)',
  'showAudienceProvider':
      'a screen port (ShowAudience reads the audience setting for a show)',
  'showEndDoorsProvider':
      'a screen port (ShowEndDoors opens what follows a show)',
  'pickForOneTapProvider':
      'a screen port (PickForOneTap opens the one-tap story)',
  'thingsOfPictureProvider':
      'a screen port (OpenThingsOfPicture opens a library tab)',
  'stageSetOneTapProvider':
      'a screen port (StoryOnStageSetInOneTap opens the one-tap story)',
  'storyInOneTapProvider':
      'a screen port (StoryInOneTap opens the one-tap story)',
  'drawingsItemLinksProvider': 'a screen port (ItemLinks open item pages)',
  'soundItemLinksProvider': 'a screen port (ItemLinks open item pages)',
  'storiesItemLinksProvider': 'a screen port (ItemLinks open item pages)',
  'drawingsMadeTogetherProvider':
      'a screen port (OpenItem opens "Made together")',
  'storiesMadeTogetherProvider':
      'a screen port (OpenItem opens "Made together")',
  'stageDressProvider':
      'the stage\'s dress port (StageDress, ADR-0043, filled by the composition root)',
  'stageSoundProvider':
      'the stage\'s sound port (StageSound, ADR-0040, filled by the composition root)',
};

final _providerDeclaration = RegExp(
    r'^(?:final|const)\s+(?:([\w<>?, ()]+?)\s+)?(\w+Provider)\s*=\s*([\w.]+)\s*(<)?',
    multiLine: true);
final _providerFunction =
    RegExp(r'^([A-Za-z][\w<>?, ]*?)\s+(\w+Provider)\s*\(', multiLine: true);
final _typedef =
    RegExp(r'^typedef\s+(\w+)(?:<[^=]*>)?\s*=\s*([^;]+);', multiLine: true);
final _typeDeclaration = RegExp(
    r'^(?:(?:sealed|abstract|final|base|interface|mixin)\s+)*'
    r'(?:class|enum|typedef|mixin|extension\s+type(?:\s+const)?)\s+(\w+)',
    multiLine: true);

const _collections = {'List', 'Set', 'Iterable', 'Map', 'Future', 'Stream'};

/// The text between the `<` at [open] in [text] and its matching `>`.
String _typeArguments(String text, int open) {
  var depth = 0;
  for (var i = open; i < text.length; i++) {
    if (text[i] == '<') depth++;
    if (text[i] == '>' && --depth == 0) return text.substring(open + 1, i);
  }
  return text.substring(open + 1);
}

/// [arguments] split at their top-level commas.
List<String> _splitArguments(String arguments) {
  final parts = <String>[];
  var depth = 0, start = 0;
  for (var i = 0; i < arguments.length; i++) {
    final c = arguments[i];
    if (c == '<' || c == '(' || c == '{') depth++;
    if (c == '>' || c == ')' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      parts.add(arguments.substring(start, i).trim());
      start = i + 1;
    }
  }
  parts.add(arguments.substring(start).trim());
  return parts.where((p) => p.isNotEmpty).toList();
}

/// The value type's name of a provider type such as `NotifierProvider<N, S>`, `Provider<T?>`,
/// `Provider<Recorder Function()>`, `Provider<List<T>>` or `FutureProvider.family<T, A>`; null if
/// it has no type arguments.
String? valueTypeOf(String providerType, Map<String, String> typedefs) {
  var type = providerType.trim();
  for (var i = 0; i < 5 && typedefs.containsKey(type); i++) {
    type = typedefs[type]!.trim();
  }
  final open = type.indexOf('<');
  if (open < 0) return null;
  final head = type.substring(0, open);
  final arguments = _splitArguments(_typeArguments(type, open));
  if (arguments.isEmpty) return null;
  return _nameOf(
      head.endsWith('.family') ? arguments.first : arguments.last, typedefs);
}

String _nameOf(String type, Map<String, String> typedefs) {
  var t = type.trim();
  final function = t.indexOf(' Function');
  if (function > 0) t = t.substring(0, function).trim();
  if (t.endsWith('?')) t = t.substring(0, t.length - 1);
  final open = t.indexOf('<');
  if (open > 0 && _collections.contains(t.substring(0, open))) {
    return _nameOf(_splitArguments(_typeArguments(t, open)).last, typedefs);
  }
  return open > 0 ? t.substring(0, open) : t;
}

/// The layer of a file below `lib/features` (`domain`, `data`, `presentation`) or null.
String? _layerOf(String path) {
  for (final segment in path.split('/')) {
    if (const {'domain', 'data', 'presentation'}.contains(segment)) {
      return segment;
    }
  }
  return null;
}

/// What is wrong with the barrels in [files] (Dart sources keyed by their path below
/// `lib/features`), with [exceptions] as the named exceptions; an unused exception is reported
/// too.
List<String> barrelProblems(Map<String, String> files,
    {Map<String, String> exceptions = providerExceptions}) {
  final typedefs = <String, String>{};
  final typeLayers = <String, Set<String?>>{};
  final providers = <String, List<({String path, String type})>>{};
  final helpers = <String, String>{};
  for (final MapEntry(key: path, value: source) in files.entries) {
    for (final m in _typedef.allMatches(source)) {
      typedefs[m[1]!] = m[2]!;
    }
    for (final m in _typeDeclaration.allMatches(source)) {
      typeLayers.putIfAbsent(m[1]!, () => {}).add(_layerOf(path));
    }
    for (final m in _providerFunction.allMatches(source)) {
      helpers[m[2]!] = m[1]!;
    }
  }
  for (final MapEntry(key: path, value: source) in files.entries) {
    for (final m in _providerDeclaration.allMatches(source)) {
      final annotation = m[1];
      final head = m[3]!;
      String type;
      if (annotation != null && annotation.isNotEmpty) {
        type = annotation;
      } else if (m[4] != null) {
        type = '$head<${_typeArguments(source, m.end - 1)}>';
      } else {
        // A helper call such as `findProvider()`: its declared return type.
        type = helpers[head] ?? head;
      }
      providers.putIfAbsent(m[2]!, () => []).add((path: path, type: type));
    }
  }

  final problems = <String>[];
  final used = <String>{};
  final modules = {
    for (final path in files.keys)
      if (path.split('/').length > 1) path.split('/').first,
  };
  for (final module in modules.toList()..sort()) {
    final barrelPath = '$module/$module.dart';
    final barrel = files[barrelPath];
    if (barrel == null) continue;
    for (final export in exportsOf(barrel)) {
      final segments = export.uri.split('/');
      final partEntry =
          segments.length == 2 && segments[1] == '${segments[0]}.dart';
      final presentation = segments.contains('presentation');
      if (export.shown == null) {
        final pure = partEntry &&
            !exportsOf(files['$module/${export.uri}'] ?? '')
                .any((e) => e.uri.split('/').contains('presentation'));
        if (presentation || (partEntry && !pure)) {
          problems.add('$barrelPath: ${export.uri}: no show list');
        }
        continue;
      }
      if (!presentation && !partEntry) continue;
      final folder = '$module/${segments.first}/';
      for (final name in export.shown!) {
        if (!name.endsWith('Provider') || !name.startsWith(RegExp('[a-z]'))) {
          continue;
        }
        final declarations = providers[name] ?? const [];
        final declaration =
            declarations.where((d) => d.path.startsWith(folder)).firstOrNull ??
                declarations.firstOrNull;
        if (declaration == null) {
          // A helper that makes providers (`findProvider()`): what it makes is checked where
          // a barrel shows the provider made.
          if (!helpers.containsKey(name)) {
            problems.add('$barrelPath: $name: no declaration found');
          }
          continue;
        }
        final value = valueTypeOf(declaration.type, typedefs);
        final layers = value == null ? null : typeLayers[value];
        if (layers != null && layers.contains('data')) {
          problems.add('$barrelPath: $name: typed by $value, declared in a '
              'data/ file');
        } else if (layers != null && layers.every((l) => l == 'domain')) {
          continue;
        } else if (exceptions.containsKey(name)) {
          used.add(name);
        } else {
          problems.add('$barrelPath: $name: typed by ${value ?? '?'}, not '
              'declared in a domain/ file and not a named exception');
        }
      }
    }
  }
  for (final name in exceptions.keys) {
    if (!used.contains(name)) {
      problems.add('exception $name: no barrel shows it untyped any more');
    }
  }
  return problems;
}

/// Every Dart file below `lib/features`, keyed by its path below it.
Map<String, String> featureSources() {
  final root = Directory('lib/features');
  return {
    for (final file in root.listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart'))
        file.path.substring(root.path.length + 1).replaceAll(r'\', '/'):
            file.readAsStringSync(),
  };
}

void main() {
  test('every barrel shows port-typed providers only', () {
    final files = featureSources();
    expect(files.keys.where((p) => p.endsWith('/stories.dart')), isNotEmpty);
    expect(barrelProblems(files), isEmpty);
  });

  test('the value type of a provider type', () {
    const typedefs = {'FindProvider': 'NotifierProvider<FindNotifier, Query>'};
    expect(valueTypeOf('Provider<Foo>', typedefs), 'Foo');
    expect(valueTypeOf('NotifierProvider<FooNotifier, Bar?>', typedefs), 'Bar');
    expect(valueTypeOf('Provider<Recorder Function()>', typedefs), 'Recorder');
    expect(valueTypeOf('Provider<List<PictureChecker>>', typedefs),
        'PictureChecker');
    expect(valueTypeOf('FutureProvider.family<Foo, int>', typedefs), 'Foo');
    expect(valueTypeOf('FindProvider', typedefs), 'Query');
    expect(valueTypeOf('findProvider', typedefs), isNull);
  });

  group('the guard finds', () {
    Map<String, String> project(String barrel, String providers) => {
          'm/m.dart': barrel,
          'm/a/a.dart': "export 'presentation/p.dart' show fooProvider;\n",
          'm/a/domain/foo.dart': 'abstract interface class Foo {}\n',
          'm/a/data/store.dart': 'final class FooStore {}\n',
          'm/a/presentation/flag.dart': 'final class Opener {}\n',
          'm/a/presentation/p.dart': providers,
          'm/b/b.dart': "export 'domain/t.dart' show T;\n",
          'm/b/domain/t.dart': 'class T {}\n',
        };

    test('a presentation export without a show list', () {
      expect(
          barrelProblems(
              project("export 'a/presentation/p.dart';\n",
                  'final fooProvider = Provider<Foo>((ref) => Foo());\n'),
              exceptions: const {}),
          ['m/m.dart: a/presentation/p.dart: no show list']);
    });

    test('a part entry with presentation exports and no show list', () {
      expect(
          barrelProblems(
              project("export 'a/a.dart';\nexport 'b/b.dart';\n",
                  'final fooProvider = Provider<Foo>((ref) => Foo());\n'),
              exceptions: const {}),
          ['m/m.dart: a/a.dart: no show list']);
    });

    test('a provider typed by a data/ class', () {
      expect(
          barrelProblems(
              project("export 'a/presentation/p.dart' show fooProvider;\n",
                  'final fooProvider = Provider<FooStore>((ref) => x);\n'),
              exceptions: const {'fooProvider': 'not even an exception helps'}),
          [
            'm/m.dart: fooProvider: typed by FooStore, declared in a data/ file',
            'exception fooProvider: no barrel shows it untyped any more',
          ]);
    });

    test('a provider typed otherwise that is no named exception', () {
      expect(
          barrelProblems(
              project("export 'a/presentation/p.dart' show fooProvider;\n",
                  'final fooProvider = Provider<Opener>((ref) => x);\n'),
              exceptions: const {}),
          [
            'm/m.dart: fooProvider: typed by Opener, not declared in a domain/ '
                'file and not a named exception',
          ]);
    });

    test('an exception no barrel needs', () {
      expect(
          barrelProblems(
              project("export 'a/presentation/p.dart' show fooProvider;\n",
                  'final fooProvider = Provider<Foo>((ref) => Foo());\n'),
              exceptions: const {'fooProvider': 'a flag'}),
          ['exception fooProvider: no barrel shows it untyped any more']);
    });

    test('nothing for domain-typed, function-typed and notifier providers', () {
      expect(
          barrelProblems(
              project(
                  "export 'a/a.dart' show fooProvider, makeProvider, "
                      "stateProvider;\nexport 'b/b.dart';\n",
                  'final fooProvider = Provider<Foo>((ref) => Foo());\n'
                      'final makeProvider = Provider<Foo Function()>((ref) => '
                      'Foo.new);\n'
                      'final stateProvider = NotifierProvider<FooNotifier, '
                      'Foo?>(FooNotifier.new);\n'
                      'final flagProvider = FutureProvider<bool>((ref) => '
                      'true);\n'),
              exceptions: const {}),
          isEmpty);
    });

    test('a named exception passes', () {
      expect(
          barrelProblems(
              project("export 'a/presentation/p.dart' show flagProvider;\n",
                  'final flagProvider = FutureProvider<bool>((ref) => true);\n'),
              exceptions: const {'flagProvider': 'a flag (bool)'}),
          isEmpty);
    });
  });
}
