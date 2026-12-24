// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Plan library-polish, Decision 5: every search and text filter in the app is the shared
/// `SearchField` (`lib/core/widgets/search_field.dart`), whose "X" clears it. Fails when a file
/// in `lib/` builds a search field of its own: an `InputDecoration` with `Icons.search`, or
/// Material's `SearchBar` or `SearchAnchor`.
void main() {
  const shared = 'lib/core/widgets/search_field.dart';
  final ownSearch = RegExp(r'\b(SearchBar|SearchAnchor)\s*(\.\w+)?\s*\(');

  /// [source] without `// …` comments (good enough for this code: no `//` in strings).
  String code(String source) => [
        for (final line in source.split('\n'))
          line.contains('//') ? line.substring(0, line.indexOf('//')) : line,
      ].join('\n');

  /// The argument lists of every `InputDecoration(…)` in [source].
  Iterable<String> decorations(String source) sync* {
    for (final match in RegExp(r'\bInputDecoration\s*\(').allMatches(source)) {
      var depth = 1;
      var i = match.end;
      while (i < source.length && depth > 0) {
        final c = source[i];
        if (c == '(') depth++;
        if (c == ')') depth--;
        i++;
      }
      yield source.substring(match.end, i);
    }
  }

  bool searchesOwn(String source) =>
      decorations(source).any((d) => d.contains('Icons.search')) ||
      ownSearch.hasMatch(source);

  final sources = <String, String>{
    for (final entity in Directory('lib').listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart'))
        entity.path.replaceAll(r'\', '/'): code(entity.readAsStringSync()),
  };

  test('the shared field is what the check looks for', () {
    // Meaningful only if the pattern finds the shared field itself.
    expect(searchesOwn(sources[shared]!), isTrue);
    expect(
        searchesOwn(
            'InputDecoration(hintText: x, prefixIcon: Icon(Icons.search))'),
        isTrue);
    expect(searchesOwn('SearchBar(hintText: x)'), isTrue);
  });

  test('no search field is built outside $shared', () {
    final offenders = [
      for (final MapEntry(key: path, value: source) in sources.entries)
        if (path != shared && searchesOwn(source)) path,
    ];
    expect(offenders, isEmpty);
  });

  test("the model picker's search is the shared field", () {
    final picker = sources[
        'lib/features/ai_access/settings/presentation/ai_settings_screen.dart']!;
    expect(picker, contains('SearchField('));
  });
}
