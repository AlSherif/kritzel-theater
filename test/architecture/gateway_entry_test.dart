// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The guard of the gateway part's entry (review "Easy AI access & content safety", G4): the
/// other parts of `ai_access` reach `gateway` only through `gateway/gateway.dart`, and that entry
/// hands them port-typed providers only. Every `export 'presentation/…'` carries a `show` list,
/// and no list names the raw provider (`aiProviderProvider`, whose `send` skips the consent, the
/// language check, the limits and the cost gate), the key store or a provider typed by a `data/`
/// class (`…StoreProvider`, `…PrefsProvider`, `providerSettingsProvider`,
/// `modelSettingsProvider`). The boundary checker sees import paths only; this pins the entry.

/// One `export` directive of [source]: its URI and its `show` names (null: no `show` list).
typedef Export = ({String uri, List<String>? shown});

final _export = RegExp(r'''export\s+'([^']+)'([^;]*);''');

/// The `export` directives of a Dart [source], comment lines skipped.
List<Export> exportsOf(String source) {
  final code = source
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('//'))
      .join('\n');
  return [
    for (final match in _export.allMatches(code))
      (
        uri: match[1]!,
        shown: switch (RegExp(r'\bshow\b([^;]*)').firstMatch(match[2]!)) {
          final show? => [
              for (final name
                  in show[1]!.split(RegExp(r'\bhide\b')).first.split(','))
                if (name.trim().isNotEmpty) name.trim(),
            ],
          null => null,
        },
      ),
  ];
}

/// The names a gateway entry may never show.
bool forbidden(String name) =>
    const {
      'aiProviderProvider',
      'keyStoreProvider',
      'providerSettingsProvider',
      'modelSettingsProvider',
      'aiConnectionServiceProvider',
    }.contains(name) ||
    name.endsWith('StoreProvider') ||
    name.endsWith('PrefsProvider');

/// What is wrong with a gateway entry's [source]: a presentation export without a `show` list,
/// or a forbidden name shown.
List<String> entryProblems(String source) => [
      for (final export in exportsOf(source))
        if (export.uri.startsWith('presentation/')) ...[
          if (export.shown == null) '${export.uri}: no show list',
          for (final name in export.shown ?? const <String>[])
            if (forbidden(name)) '${export.uri}: shows $name',
        ],
    ];

void main() {
  test('the gateway part\'s entry shows port-typed providers only', () {
    final source =
        File('lib/features/ai_access/gateway/gateway.dart').readAsStringSync();
    expect(exportsOf(source), isNotEmpty);
    expect(entryProblems(source), isEmpty);
  });

  group('the guard finds', () {
    test('a presentation export without a show list', () {
      expect(entryProblems("export 'presentation/ai_providers.dart';\n"),
          ["presentation/ai_providers.dart: no show list"]);
    });

    test('the raw provider, the key store and the data-typed providers', () {
      expect(entryProblems('''
export 'presentation/ai_providers.dart'
    show
        aiGatewayProvider,
        aiProviderProvider,
        keyStoreProvider,
        consentStoreProvider,
        audiencePrefsProvider,
        modelSettingsProvider;
'''), [
        'presentation/ai_providers.dart: shows aiProviderProvider',
        'presentation/ai_providers.dart: shows keyStoreProvider',
        'presentation/ai_providers.dart: shows consentStoreProvider',
        'presentation/ai_providers.dart: shows audiencePrefsProvider',
        'presentation/ai_providers.dart: shows modelSettingsProvider',
      ]);
    });

    test('nothing in a domain export or a commented line', () {
      expect(entryProblems('''
export 'domain/ai_ports.dart';
// export 'presentation/ai_providers.dart';
export 'presentation/consent_dialog.dart' show askForAiConsent;
'''), isEmpty);
    });
  });
}
