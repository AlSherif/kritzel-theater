// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/tag_editor.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';
import '../../../support/look_app.dart';

void main() {
  /// Pumps an editor whose writes complete only when the test says so.
  Future<List<(List<String>, Completer<List<String>>)>> pump(
      WidgetTester tester,
      {List<String> tags = const [],
      bool show = true}) async {
    final writes = <(List<String>, Completer<List<String>>)>[];
    await tester.pumpWidget(lookScoped(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: show
            ? TagEditor(
                tags: tags,
                suggestions: const [],
                onChanged: (tags) {
                  final done = Completer<List<String>>();
                  writes.add((tags, done));
                  return done.future;
                },
              )
            : const SizedBox.shrink(),
      ),
    )));
    return writes;
  }

  Future<void> add(WidgetTester tester, String tag) async {
    await tester.enterText(find.byKey(const ValueKey('tagAddField')), tag);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('tagAddButton')));
    await tester.pump();
  }

  testWidgets('an older write\'s result never replaces a newer change',
      (tester) async {
    final writes = await pump(tester);
    await add(tester, 'A');
    await add(tester, 'B');
    expect([
      for (final (tags, _) in writes) tags
    ], [
      ['A'],
      ['A', 'B'],
    ]);
    writes[0].$2.complete(['A']);
    await tester.pump();
    expect(find.byKey(const ValueKey('tagChip-B')), findsOneWidget);
    // A change now builds on the newest list.
    await tester.tap(find.byKey(const ValueKey('tagRemove-A')));
    await tester.pump();
    expect(writes.last.$1, ['B']);
    writes[1].$2.complete(['A', 'B']);
    writes[2].$2.complete(['B']);
    await tester.pump();
    expect(find.byKey(const ValueKey('tagChip-A')), findsNothing);
    expect(find.byKey(const ValueKey('tagChip-B')), findsOneWidget);
  });

  testWidgets('a failed write shows the stored tags again', (tester) async {
    final writes = await pump(tester, tags: ['kept']);
    await add(tester, 'new');
    expect(find.byKey(const ValueKey('tagChip-new')), findsOneWidget);
    writes.single.$2.completeError(ArgumentError('Unknown figure'));
    await tester.pump();
    expect(find.byKey(const ValueKey('tagChip-new')), findsNothing);
    expect(find.byKey(const ValueKey('tagChip-kept')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing keeps a typed tag', (tester) async {
    final writes = await pump(tester, tags: ['a']);
    await tester.enterText(find.byKey(const ValueKey('tagAddField')), 'Ritter');
    await pump(tester, show: false);
    expect(writes.single.$1, ['a', 'Ritter']);
  });

  testWidgets('the field takes at most 30 code points', (tester) async {
    await pump(tester);
    final field = find.byKey(const ValueKey('tagAddField'));
    await tester.enterText(field, 'a' * 28);
    await tester.enterText(field, '${'a' * 28}👨‍👩‍👧');
    expect(tester.widget<TextField>(field).controller!.text, 'a' * 28);
    await tester.enterText(field, '${'a' * 28}🐉');
    expect(
        tester.widget<TextField>(field).controller!.text.runes, hasLength(29));
    expect(TagLimits.maxLength, 30);
  });
}
