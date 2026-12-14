// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Kids' privacy (architecture §8, ADR-0016 item 4): nothing about images, prompts, names or story
/// text is logged, so `lib/` has no logging calls at all: no `print(`, `debugPrint(`,
/// `dart:developer` import or `developer.log`, and a plain `log(` only as `math.log(`. Comments are
/// ignored.
void main() {
  final logging = RegExp(
    r'''\bprint\(|\bdebugPrint\(|['"]dart:developer['"]|\bdeveloper\.log\(|(?<![\w.])log\(''',
  );

  /// The line without a trailing `// …` comment (a `//` inside a string is rare enough here;
  /// a false hit shows up as an offender to look at).
  String code(String line) {
    final trimmed = line.trimLeft();
    if (trimmed.startsWith('//') || trimmed.startsWith('*')) return '';
    final comment = line.indexOf(RegExp(r'\s//'));
    return comment < 0 ? line : line.substring(0, comment);
  }

  List<String> offendersIn(Map<String, String> files) => [
        for (final MapEntry(key: path, value: text) in files.entries)
          for (final (i, line) in text.split('\n').indexed)
            if (logging.hasMatch(code(line))) '$path:${i + 1}: ${line.trim()}',
      ];

  test('the pattern finds logging calls and leaves math.log and comments alone',
      () {
    expect(
      offendersIn({
        'a.dart': [
          "print('x');",
          "debugPrint('x');",
          "import 'dart:developer';",
          "developer.log('x');",
          "log('x');",
          'final y = math.log(2);',
          '// print(x) in a comment',
          '/// debugPrint(x) in a doc comment',
          'final z = blog(1); // log(x)',
          'catalog(x);',
        ].join('\n'),
      }).map((offender) => offender.split(':')[1]),
      ['1', '2', '3', '4', '5'],
    );
  });

  test('lib/ has no logging calls', () {
    final files = {
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          entity.path.replaceAll(r'\', '/'): entity.readAsStringSync(),
    };
    expect(files.length, greaterThan(50), reason: 'lib/ was not found');
    expect(offendersIn(files), isEmpty,
        reason: 'Logging in lib/ (privacy, architecture §8)');
  });
}
