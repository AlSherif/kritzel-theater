// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../integration_test/support/tapping.dart';

/// The device tests' one way to tap (`integration_test/support/tapping.dart`): it waits out a
/// screen that moves, and still fails for a button that is missing, covered or disabled. Runs
/// in real time, as on a device.
void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();

  const short = Duration(milliseconds: 600);
  const button = ValueKey('button');
  final finder = find.byKey(button);

  /// A button that counts its taps, on a screen [around] builds; what [change] sets shows from
  /// the next frame on.
  late int taps;
  late ValueNotifier<bool> changed;
  Future<void> pump(
      WidgetTester tester, Widget Function(Widget button, bool changed) around,
      {bool enabled = true}) async {
    taps = 0;
    changed = ValueNotifier(false);
    addTearDown(changed.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: ValueListenableBuilder(
          valueListenable: changed,
          builder: (_, value, __) => around(
              FilledButton(
                  key: button,
                  onPressed: enabled ? () => taps++ : null,
                  child: const Text('Go')),
              value)),
    )));
  }

  Timer changeSoon() =>
      Timer(const Duration(milliseconds: 400), () => changed.value = true);

  Matcher failsWith(List<String> words) => throwsA(isA<TestFailure>()
      .having((f) => f.message, 'message', stringContainsInOrder(words)));

  const cover = ColoredBox(key: ValueKey('cover'), color: Color(0xFFFFFFFF));

  testWidgets('waits for what lies on the button to go, then taps once',
      (tester) async {
    await pump(
        tester,
        (button, changed) => Stack(children: [
              Center(child: button),
              if (!changed) const Positioned.fill(child: cover),
            ]));
    changeSoon();
    await tapWhenFree(tester, finder);
    expect(changed.value, isTrue);
    expect(taps, 1);
  });

  testWidgets('waits for a button that is gone for a moment, also by .first',
      (tester) async {
    await pump(tester,
        (button, changed) => Center(child: changed ? button : const Text('…')));
    changeSoon();
    await tapWhenFree(tester, finder.first);
    expect(taps, 1);
  });

  testWidgets('scrolls to a button below the fold; a lazy list by whileMissing',
      (tester) async {
    await pump(
        tester,
        (button, _) => SingleChildScrollView(
            child: Column(children: [const SizedBox(height: 2000), button])));
    expect(finder.hitTestable(), findsNothing);
    await tapWhenFree(tester, finder);
    expect(taps, 1);

    await pump(
        tester,
        (button, _) => ListView(children: [
              for (var i = 0; i < 30; i++) const SizedBox(height: 100),
              button
            ]));
    expect(finder, findsNothing);
    await tapWhenFree(tester, finder,
        whileMissing: () =>
            tester.drag(find.byType(ListView), const Offset(0, -400)));
    expect(taps, 1);
  });

  testWidgets('taps beside an animation that never ends', (tester) async {
    await pump(
        tester,
        (button, _) =>
            Column(children: [const CircularProgressIndicator(), button]));
    await tapWhenFree(tester, finder, settles: false);
    expect(taps, 1);
  });

  testWidgets('a screen that never comes to rest fails and says so',
      (tester) async {
    await pump(
        tester,
        (button, _) =>
            Column(children: [const CircularProgressIndicator(), button]));
    await expectLater(bringIntoReach(tester, finder, settleLimit: short),
        failsWith(['The screen with', 'did not come to rest']));
  });

  testWidgets('looks a few times however long the first look took',
      (tester) async {
    await pump(
        tester,
        (button, changed) => Stack(children: [
              Center(child: button),
              if (!changed) const Positioned.fill(child: cover),
            ]));
    Timer(const Duration(milliseconds: 150), () => changed.value = true);
    await tapWhenFree(tester, finder, limit: Duration.zero);
    expect(taps, 1);
  });

  testWidgets('a disabled button is tapped once and stays without effect',
      (tester) async {
    await pump(tester, (button, _) => Center(child: button), enabled: false);
    await tapWhenFree(tester, finder);
    expect(taps, 0);
  });

  testWidgets('a covered, an off-screen and a missing button fail with why',
      (tester) async {
    await pump(
        tester,
        (button, _) => Stack(children: [
              Center(child: button),
              const Positioned.fill(child: cover),
            ]));
    await expectLater(tapWhenFree(tester, finder, what: 'Go', limit: short),
        failsWith(['No tap on Go within', 'at its centre lies', 'cover']));

    await pump(
        tester,
        (button, _) => Stack(children: [
              Positioned(left: -500, top: 0, child: button),
            ]));
    await expectLater(tapWhenFree(tester, finder, limit: short),
        failsWith(['No tap on', 'it is at Rect']));

    await pump(tester, (button, _) => const SizedBox());
    await expectLater(tapWhenFree(tester, finder, limit: short),
        failsWith(['No tap on', 'it is not on the screen']));
    expect(taps, 0);
  });
}
