// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/widgets/close_route.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'closes its own route: popped on top, removed from below without '
      'touching the screen above', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: Text('home'))));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    late BuildContext lower;
    navigator.push(MaterialPageRoute<void>(builder: (context) {
      lower = context;
      return const Scaffold(body: Text('page'));
    }));
    await tester.pumpAndSettle();
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('above'))));
    await tester.pumpAndSettle();

    // From below: the page goes, the screen above stays.
    closeOwnRoute(lower);
    await tester.pumpAndSettle();
    expect(find.text('above'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('page'), findsNothing);

    // On top: popped.
    late BuildContext top;
    navigator.push(MaterialPageRoute<void>(builder: (context) {
      top = context;
      return const Scaffold(body: Text('page'));
    }));
    await tester.pumpAndSettle();
    closeOwnRoute(top);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('page'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
