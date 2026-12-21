// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/roomy_title.dart';
import 'package:material_ui/material_ui.dart';

/// `roomyTitle`'s trailing widget (plan screen-hints: a screen's hint button) sits on the
/// title's row: in the bar on a wide screen, on the row under the actions on a narrow one, and
/// the row is tall enough for a 48 dp button.
void main() {
  Future<void> pump(WidgetTester tester, Size size, {bool trailing = true}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        final bar = roomyTitle(context, const Text('Figures'),
            trailing: trailing
                ? const SizedBox(
                    key: ValueKey('trailing'), width: 48, height: 48)
                : null);
        return Scaffold(
          appBar: AppBar(
            title: bar.title,
            bottom: bar.bottom,
            actions: [
              for (var i = 0; i < 5; i++)
                IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
            ],
          ),
        );
      }),
    ));
  }

  for (final (size, label, inBar) in const [
    (Size(390, 844), 'phone portrait', false),
    (Size(844, 390), 'phone landscape', true),
    (Size(1366, 1024), 'tablet landscape', true),
    (Size(1024, 1366), 'tablet portrait', true),
  ]) {
    testWidgets('the trailing widget follows the title on a $label',
        (tester) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      final title = tester.getRect(find.byKey(const ValueKey('roomyTitle')));
      final trailing = tester.getRect(find.byKey(const ValueKey('trailing')));
      expect(trailing.left, greaterThanOrEqualTo(title.right));
      expect((trailing.center.dy - title.center.dy).abs(), lessThan(1));
      expect(trailing.right, lessThanOrEqualTo(size.width));
      final bottom = find.descendant(
          of: find.byType(AppBar),
          matching: find.byWidgetPredicate((w) => w is PreferredSizeWidget));
      expect(bottom.evaluate().isEmpty, inBar,
          reason: inBar ? 'in the bar' : 'on its own row');
    });
  }

  testWidgets('without a trailing widget the narrow row keeps its height',
      (tester) async {
    await pump(tester, const Size(390, 844), trailing: false);
    final bar = tester.getSize(find.byType(AppBar));
    await pump(tester, const Size(390, 844));
    expect(tester.getSize(find.byType(AppBar)).height, bar.height + 12,
        reason: '44 → 56 for the 48 dp button');
  });
}
