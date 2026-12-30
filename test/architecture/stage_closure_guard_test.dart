// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'fdroid_closure_test.dart' show directivesOf;

/// The stage entry's guard (ADR-0040, plan web-stage-spike, Decision 13b): what the compiler
/// loads for `lib/features/theater/theater_stage.dart` (every import, export and part, whatever
/// `show` names) holds
/// - of another module only what that module's model entry compiles (`stories_model.dart`,
///   `audio_model.dart`, the pure `resources.dart`), so no widget, provider or adapter of it, and
///   of its `data/` only the named reader of `architecture-rules.json` (`modelEntryReaders`);
/// - nothing of the theater's part `performance`, which loads a show from the family's library;
/// - none of `dart:io`, `dart:ffi`, `dart:isolate`, `dart:html`;
/// - only the packages [stagePackages].
/// So a second composition root (the web stage) can compile the stage without the app's
/// adapters. And (Decision 13c) the web stage's own code (`webplayer/webstage/lib/`) imports
/// the app only through the stage entry, the model entries and the generated strings. A failing check here stands in for a web build job (owner: none until the web stage
/// is on a deployed website).

/// The packages the stage may compile.
const stagePackages = {
  'flutter',
  'flame',
  'flutter_riverpod',
  'material_ui',
  'shared_preferences',
  'intl',
  'collection',
  'meta',
};

const _forbiddenDart = {'dart:io', 'dart:ffi', 'dart:isolate', 'dart:html'};

/// The compile closure of [entry] (a path below [lib]): the files it holds (paths below [lib]),
/// and `<file>: <uri>` for every URI outside the package [ownPackage].
({Set<String> files, List<String> outside}) compileClosure(
    Uri lib, String entry,
    {required String ownPackage}) {
  final seen = <String>{};
  final outside = <String>[];
  final todo = [entry];
  while (todo.isNotEmpty) {
    final name = todo.removeLast();
    if (!seen.add(name)) continue;
    final file = lib.resolve(name);
    for (final uri in directivesOf(File.fromUri(file).readAsStringSync())) {
      final Uri target;
      if (uri.startsWith('package:$ownPackage/')) {
        target = lib.resolve(uri.substring('package:$ownPackage/'.length));
      } else if (uri.startsWith('package:') || uri.startsWith('dart:')) {
        outside.add('lib/$name: $uri');
        continue;
      } else {
        target = file.resolve(uri);
      }
      if (target.path.startsWith(lib.path) &&
          File.fromUri(target).existsSync()) {
        todo.add(target.path.substring(lib.path.length));
      }
    }
  }
  return (files: seen, outside: outside);
}

/// What in the closure of the stage entry [entry] breaks the rules above, as
/// `<file>: <reason>`; [modelEntries] are the model entries other modules' files may come from
/// (paths below `lib/`), [readers] the named `data/` readers (paths below `lib/`), [module] the
/// stage's own module. Also returns how many files the closure holds.
({List<String> offenders, int files}) stageOffenders(Directory root,
    {required String entry,
    required String ownPackage,
    required String module,
    required List<String> modelEntries,
    required List<String> readers}) {
  final lib = Directory('${root.path}/lib').absolute.uri;
  final closure = compileClosure(lib, entry, ownPackage: ownPackage);
  final allowed = {
    for (final e in modelEntries)
      ...compileClosure(lib, e, ownPackage: ownPackage).files,
  };
  final readable = {
    for (final r in readers)
      ...compileClosure(lib, r, ownPackage: ownPackage).files,
  };
  final offenders = <String>[];
  for (final name in closure.files) {
    final parts = name.split('/');
    if (parts.length < 3 || parts[0] != 'features') continue;
    if (parts[1] == module) {
      if (parts[2] == 'performance') {
        offenders.add('lib/$name: the part performance');
      }
      continue;
    }
    if (!allowed.contains(name)) {
      offenders.add('lib/$name: not in a model entry\'s closure');
    } else if (parts.contains('data') && !readable.contains(name)) {
      offenders.add('lib/$name: data/ of another module, not a named reader');
    }
  }
  for (final line in closure.outside) {
    final uri = line.substring(line.indexOf(': ') + 2);
    if (uri.startsWith('dart:')) {
      if (_forbiddenDart.contains(uri)) offenders.add(line);
    } else if (!stagePackages
        .contains(uri.substring('package:'.length).split('/').first)) {
      offenders.add(line);
    }
  }
  return (offenders: offenders..sort(), files: closure.files.length);
}

/// The files of [files] (paths below [lib]) that make an `ImageDescriptor` from encoded bytes,
/// whose size the web engine can't tell, as `lib/<path>`.
List<String> encodedSizeReaders(Uri lib, Iterable<String> files) => [
      for (final name in files.toList()..sort())
        if (File.fromUri(lib.resolve(name))
            .readAsStringSync()
            .contains('ImageDescriptor.encoded('))
          'lib/$name',
    ];

/// What the web stage's code may import of the app (Decision 13c): the stage entry, the
/// model entries and the generated strings.
const webStageAppImports = [
  'features/theater/theater_stage.dart',
  'features/stories/stories_model.dart',
  'features/audio/audio_model.dart',
  'features/resources/resources.dart',
  'core/l10n/',
];

/// Every import or export of the app ([appPackage]) by a Dart file below [lib] that is not one
/// of [allowed] (paths below the app's `lib/`; one ending in `/` allows a folder), as
/// `<file>: <uri>`.
List<String> webStageOffenders(Directory lib,
    {required String appPackage, required List<String> allowed}) {
  final offenders = <String>[];
  for (final file in lib.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    for (final uri in directivesOf(file.readAsStringSync())) {
      if (!uri.startsWith('package:$appPackage/')) continue;
      final path = uri.substring('package:$appPackage/'.length);
      final ok =
          allowed.any((a) => a.endsWith('/') ? path.startsWith(a) : path == a);
      if (!ok) {
        offenders
            .add('${file.path.substring(lib.parent.path.length + 1)}: $uri');
      }
    }
  }
  return offenders..sort();
}

void main() {
  test('the web stage imports the app only through the stage and model entries',
      () {
    final lib = Directory('webplayer/webstage/lib');
    expect(lib.existsSync(), isTrue);
    expect(
        webStageOffenders(lib,
            appPackage: 'kritzel_theater', allowed: webStageAppImports),
        isEmpty);
  });

  test('the web stage guard finds a deep import', () {
    final root = Directory.systemTemp.createTempSync('webstage');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/lib/src/a.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(
          "import 'package:demo/features/theater/theater_stage.dart';\n"
          "import 'package:demo/core/l10n/app_localizations.dart';\n"
          "import 'package:demo/features/theater/performance/presentation/x.dart';\n"
          "export 'package:demo/features/stories/stories.dart' show Story;\n");
    expect(
        webStageOffenders(Directory('${root.path}/lib'),
            appPackage: 'demo', allowed: webStageAppImports),
        [
          'lib/src/a.dart: package:demo/features/stories/stories.dart',
          'lib/src/a.dart: package:demo/features/theater/performance/presentation/x.dart',
        ]);
  });

  test('the stage entry compiles no adapter of another module', () {
    final rules = jsonDecode(File('architecture-rules.json').readAsStringSync())
        as Map<String, Object?>;
    final readers = rules['modelEntryReaders']! as Map<String, Object?>;
    final result = stageOffenders(Directory.current,
        entry: 'features/theater/theater_stage.dart',
        ownPackage: 'kritzel_theater',
        module: 'theater',
        modelEntries: [
          'features/stories/stories_model.dart',
          'features/audio/audio_model.dart',
          'features/resources/resources.dart',
        ],
        readers: [
          for (final MapEntry(key: module, value: paths) in readers.entries)
            for (final path in paths! as List) 'features/$module/$path',
        ]);
    expect(result.offenders, isEmpty);
    // The walk follows the stage: its parts, the script model and audio's ports (182 files when
    // the guard was written; the stage entry alone, without performance).
    expect(result.files, inInclusiveRange(100, 300));
  });

  test('the stage asks no encoded image for its size before decoding it', () {
    // The web engine's `ImageDescriptor.encoded` knows no width or height (it throws), which
    // left every drawing on the web stage as plain paper (plan web-stage-spike, the owner's
    // check of story C); `instantiateImageCodecWithSize` sizes an image on every engine.
    final lib = Directory('lib').absolute.uri;
    final closure = compileClosure(lib, 'features/theater/theater_stage.dart',
        ownPackage: 'kritzel_theater');
    expect(encodedSizeReaders(lib, closure.files), isEmpty);
  });

  test('the size guard finds an encoded image descriptor', () {
    final root = Directory.systemTemp.createTempSync('stage');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/lib/a.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('final d = ui.ImageDescriptor.encoded(buffer);\n');
    File('${root.path}/lib/b.dart').writeAsStringSync('// ImageDescriptor\n');
    expect(
        encodedSizeReaders(
            Directory('${root.path}/lib').absolute.uri, {'a.dart', 'b.dart'}),
        ['lib/a.dart']);
  });

  group('the guard finds', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('stage'));
    tearDown(() => root.deleteSync(recursive: true));

    void plant(String path, String code) => File('${root.path}/lib/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(code);

    List<String> offenders() => stageOffenders(root,
        entry: 'features/t/t_stage.dart',
        ownPackage: 'demo',
        module: 't',
        modelEntries: ['features/s/s_model.dart'],
        readers: ['features/s/l/data/reader.dart']).offenders;

    setUp(() {
      plant('features/t/t_stage.dart',
          "export 'stage/presentation/screen.dart';\n");
      plant(
          'features/t/stage/presentation/screen.dart',
          "import 'package:flutter/widgets.dart';\n"
              "import 'package:demo/features/s/s_model.dart' show M;\n");
      plant('features/s/s_model.dart',
          "export 'l/domain/m.dart';\nexport 'l/data/reader.dart';\n");
      plant('features/s/l/domain/m.dart', 'class M {}\n');
      plant('features/s/l/data/reader.dart',
          "import 'json.dart';\nimport 'dart:convert';\n");
      plant('features/s/l/data/json.dart', '');
      plant('features/s/s.dart',
          "export 's_model.dart';\nexport 'l/presentation/p.dart';\n");
      plant(
          'features/s/l/presentation/p.dart', "import '../data/store.dart';\n");
      plant('features/s/l/data/store.dart', "import 'dart:ffi';\n");
    });

    test('nothing in a clean closure', () => expect(offenders(), isEmpty));

    test('a barrel instead of the model entry, whatever show names', () {
      plant('features/t/stage/presentation/screen.dart',
          "import 'package:demo/features/s/s.dart' show M;\n");
      expect(offenders(), [
        'lib/features/s/l/data/store.dart: dart:ffi',
        'lib/features/s/l/data/store.dart: not in a model entry\'s closure',
        'lib/features/s/l/presentation/p.dart: not in a model entry\'s closure',
        'lib/features/s/s.dart: not in a model entry\'s closure',
      ]);
    });

    test('a data file of another module that is not a named reader', () {
      plant('features/s/s_model.dart', "export 'l/data/store.dart';\n");
      plant('features/s/l/data/store.dart', '');
      expect(offenders(), [
        'lib/features/s/l/data/store.dart: data/ of another module, not a named reader',
      ]);
    });

    test('the part performance and an unlisted package', () {
      plant(
          'features/t/t_stage.dart',
          "export 'stage/presentation/screen.dart';\n"
              "export 'performance/presentation/play.dart';\n");
      plant('features/t/performance/presentation/play.dart',
          "import 'package:drift/drift.dart';\n");
      expect(offenders(), [
        'lib/features/t/performance/presentation/play.dart: package:drift/drift.dart',
        'lib/features/t/performance/presentation/play.dart: the part performance',
      ]);
    });
  });
}
