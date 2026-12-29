// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/pick_back.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// A second route with a [PickBack] on a page that is [shown] or not.
  Future<List<String>> pump(WidgetTester tester,
      {required bool picking, required bool shown}) async {
    final log = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ShownPage(
                  shown: shown,
                  child: PickBack(
                      picking: picking,
                      onLeave: () => log.add('left picking'),
                      child: const Text('list'))))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return log;
  }

  testWidgets('while picking, back leaves the picking and not the screen',
      (tester) async {
    final log = await pump(tester, picking: true, shown: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(log, ['left picking']);
    expect(find.text('list'), findsOneWidget);
  });

  testWidgets('not picking, back leaves the screen', (tester) async {
    final log = await pump(tester, picking: false, shown: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    expect(find.text('list'), findsNothing);
  });

  testWidgets(
      'a pick mode left open on a page that is not shown does not hold the '
      'back', (tester) async {
    final log = await pump(tester, picking: true, shown: false);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    expect(find.text('list'), findsNothing);
  });

  testWidgets('a page says it is shown where nobody says otherwise',
      (tester) async {
    late bool shown;
    await tester.pumpWidget(Builder(builder: (context) {
      shown = ShownPage.of(context);
      return const SizedBox();
    }));
    expect(shown, isTrue);
  });
}
