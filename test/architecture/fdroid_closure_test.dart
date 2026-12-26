// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The F-Droid build's guard (plan build-flavours, ADR-0027 decision 6): nothing that
/// `lib/main_fdroid.dart` reaches through its imports, exports and parts imports a package listed
/// in `fdroid/play_only_packages.txt` or `lib/app/store_wiring.dart` (the store builds' adapters),
/// nor a store-only file of a module (its store entry `<module>_store.dart` and the parts behind it, e.g.
/// `ai_access/kritzel_ai/` and `ai_access/purchases/`: plans kritzel-ai-provider and subscription;
/// read from `storeEntry` and `storeParts` in `architecture-rules.json`, the boundary checker's one
/// list, review "Easy AI access & content safety" G6),
/// so the F-Droid tree can drop those packages (`scripts/fdroid_prepare.py`, which checks the same
/// in the build tree) and its APK carries no Google code (`scripts/check_fdroid_apk.py` in CI).

/// The package names of a Play-only list (comments and blank lines skipped).
List<String> listedPackages(String list) => [
      for (final line in list.split('\n'))
        if (line.split('#').first.trim() case final name when name.isNotEmpty)
          name,
    ];

final _directive = RegExp(
    r'''^\s*(?:import|export|part)\s+(['"])([^'"]+)\1((?:\s*if\s*\([^)]*\)\s*['"][^'"]+['"])*)''',
    multiLine: true);
final _conditional = RegExp(r'''if\s*\([^)]*\)\s*['"]([^'"]+)['"]''');

/// Every URI a Dart [source] imports, exports or includes (conditional ones too), comment lines
/// skipped.
List<String> directivesOf(String source) {
  final code = source
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('//'))
      .join('\n');
  return [
    for (final match in _directive.allMatches(code)) ...[
      match[2]!,
      for (final c in _conditional.allMatches(match[3]!)) c[1]!,
    ],
  ];
}

/// The store-only code below `lib/` (paths relative to it) as [rules] (the decoded
/// `architecture-rules.json`) name it: a module's store entry (`storeEntry`, `{module}` standing for
/// the module's folder) and the parts only it reaches (`storeParts`, module → parts).
RegExp storeOnlyPattern(Map<String, Object?> rules) {
  // `\1` is the module folder the first group matched: the entry lies in its own module.
  final entry = RegExp.escape(rules['storeEntry']! as String)
      .replaceAll(RegExp.escape('{module}'), r'\1');
  final storeParts = rules['storeParts'] as Map<String, Object?>? ?? const {};
  return RegExp([
    '^features/([a-z_]+)/$entry\$',
    for (final MapEntry(key: module, value: parts) in storeParts.entries)
      if ([for (final part in parts! as List) RegExp.escape(part as String)]
          case final names when names.isNotEmpty)
        '^features/${RegExp.escape(module)}/(${names.join('|')})/',
  ].join('|'));
}

/// The store-only code of this repository (`architecture-rules.json` at its root).
final storeOnly = storeOnlyPattern(
    jsonDecode(File('architecture-rules.json').readAsStringSync())
        as Map<String, Object?>);

/// `<file>: <uri>` for every directive in the closure of [entry] (a path below [root]'s `lib/`)
/// that names one of [packages], `lib/app/store_wiring.dart` or [storeOnly] code; [ownPackage] is
/// the app's name.
/// Also returns how many files the closure holds.
({List<String> offenders, int files}) fdroidOffenders(Directory root,
    {required String entry,
    required String ownPackage,
    required Set<String> packages,
    RegExp? storeOnlyCode}) {
  final pattern = storeOnlyCode ?? storeOnly;
  final lib = Directory('${root.path}/lib').absolute.uri;
  final storeWiring = lib.resolve('app/store_wiring.dart');
  final seen = <Uri>{};
  final todo = [lib.resolve(entry)];
  final offenders = <String>[];
  while (todo.isNotEmpty) {
    final file = todo.removeLast();
    if (!seen.add(file)) continue;
    final name = file.path.substring(lib.path.length);
    for (final uri in directivesOf(File.fromUri(file).readAsStringSync())) {
      if (uri.startsWith('dart:')) continue;
      final Uri target;
      if (uri.startsWith('package:')) {
        final rest = uri.substring('package:'.length);
        final package = rest.split('/').first;
        if (packages.contains(package)) {
          offenders.add('lib/$name: $uri');
          continue;
        }
        if (package != ownPackage) continue;
        target = lib.resolve(rest.substring(package.length + 1));
      } else {
        target = file.resolve(uri);
      }
      final relative = target.path.startsWith(lib.path)
          ? target.path.substring(lib.path.length)
          : null;
      if (target == storeWiring ||
          (relative != null && pattern.hasMatch(relative))) {
        offenders.add('lib/$name: $uri');
      } else if (target.path.endsWith('.dart') &&
          File.fromUri(target).existsSync()) {
        todo.add(target);
      }
    }
  }
  return (offenders: offenders..sort(), files: seen.length);
}

void main() {
  test('nothing lib/main_fdroid.dart reaches imports Play-only code', () {
    final packages =
        listedPackages(File('fdroid/play_only_packages.txt').readAsStringSync())
            .toSet();
    final result = fdroidOffenders(Directory.current,
        entry: 'main_fdroid.dart',
        ownPackage: 'kritzel_theater',
        packages: packages);
    expect(result.offenders, isEmpty,
        reason: 'the F-Droid build must not reach lib/app/store_wiring.dart '
            'or a package in fdroid/play_only_packages.txt');
    // The walk follows the app: it reaches the shell and the modules.
    expect(result.files, greaterThan(100));
  });

  test('lib/main.dart brings the store wiring, lib/main_fdroid.dart not', () {
    final main = directivesOf(File('lib/main.dart').readAsStringSync());
    expect(main, contains('app/store_wiring.dart'));
    final fdroid =
        directivesOf(File('lib/main_fdroid.dart').readAsStringSync());
    expect(fdroid, isNot(contains('app/store_wiring.dart')));
    expect(File('lib/main_fdroid.dart').readAsStringSync(),
        contains('runKritzelTheater(StoreBuild.fdroid)'));
  });

  group('the guard finds', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('fdroid'));
    tearDown(() => root.deleteSync(recursive: true));

    void plant(String path, String code) => File('${root.path}/lib/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(code);

    List<String> offenders({RegExp? storeOnlyCode}) => fdroidOffenders(root,
            entry: 'main_fdroid.dart',
            ownPackage: 'demo',
            packages: {'fake_billing'},
            storeOnlyCode: storeOnlyCode)
        .offenders;

    setUp(() {
      plant('main.dart', "import 'app/store_wiring.dart';\n");
      plant('main_fdroid.dart',
          "import 'dart:io';\nimport 'app/run.dart';\n// import 'app/store_wiring.dart';\n");
      plant('app/run.dart',
          "import 'package:demo/app/shared.dart'\n    show x;\nimport 'package:http/http.dart';\n");
      plant('app/shared.dart',
          "export 'other.dart' if (dart.library.io) 'io.dart';\n");
      plant('app/other.dart', '');
      plant('app/io.dart', '');
      plant('app/store_wiring.dart', "import 'package:fake_billing/b.dart';\n");
    });

    test('nothing in a clean closure', () => expect(offenders(), isEmpty));

    test('a listed package behind a conditional export', () {
      plant('app/io.dart', "import 'package:fake_billing/b.dart';\n");
      expect(offenders(), ['lib/app/io.dart: package:fake_billing/b.dart']);
    });

    test('the store wiring, relative or as a package URI', () {
      plant('app/other.dart', "import '../app/store_wiring.dart';\n");
      plant('app/io.dart', "import 'package:demo/app/store_wiring.dart';\n");
      expect(offenders(), hasLength(2));
    });

    test('store-only code of a module', () {
      plant('app/other.dart', "import '../features/m/m_store.dart';\n");
      plant('app/io.dart',
          "import 'package:demo/features/ai_access/kritzel_ai/kritzel_ai.dart';\n");
      plant('features/m/m_store.dart', '');
      plant('features/ai_access/kritzel_ai/kritzel_ai.dart', '');
      expect(offenders(), [
        'lib/app/io.dart: package:demo/features/ai_access/kritzel_ai/kritzel_ai.dart',
        'lib/app/other.dart: ../features/m/m_store.dart',
      ]);
    });

    test('a store-only part named only in made-up rules', () {
      plant('app/other.dart', "import '../features/shop/till/till.dart';\n");
      plant('features/shop/till/till.dart', '');
      // Not store-only in this repository's rules.
      expect(offenders(), isEmpty);
      final rules = storeOnlyPattern({
        'storeEntry': '{module}_store.dart',
        'storeParts': {
          'shop': ['till'],
        },
      });
      expect(offenders(storeOnlyCode: rules),
          ['lib/app/other.dart: ../features/shop/till/till.dart']);
      expect(rules.hasMatch('features/shop/shop_store.dart'), isTrue);
      expect(rules.hasMatch('features/shop/shop_store.dart.bak'), isFalse);
      expect(rules.hasMatch('features/shop/tills/x.dart'), isFalse);
    });

    test('this repository\'s rules: the store entries and the two parts', () {
      expect(storeOnly.hasMatch('features/ai_access/ai_access_store.dart'),
          isTrue);
      expect(
          storeOnly.hasMatch('features/ai_access/kritzel_ai/kritzel_ai.dart'),
          isTrue);
      expect(storeOnly.hasMatch('features/ai_access/purchases/purchases.dart'),
          isTrue);
      expect(storeOnly.hasMatch('features/ai_access/gateway/gateway.dart'),
          isFalse);
      expect(storeOnly.hasMatch('features/ai_access/ai_access.dart'), isFalse);
    });

    test('the list without comments', () {
      expect(listedPackages('# a\nfake_billing # why\n\n  other\n'),
          ['fake_billing', 'other']);
    });
  });
}
