// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The look's mark for a wait and the sheet with its own close mark (plan
/// design-stories-editor: waiting on the AI is written, not a spinner; the full sheets of
/// the stories and the editor).
void main() {
  Future<void> pump(WidgetTester tester, Widget child,
      {bool still = false, Size size = const Size(390, 844)}) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, size, pixelRatio: 1);
    await tester.pumpWidget(lookTestApp(media,
        disableAnimations: still, fill: true, child: Center(child: child)));
  }

  LookScope scopeOfMark(WidgetTester tester) => tester.widget<LookScope>(find
      .ancestor(
          of: find.byKey(const ValueKey('waitingMark')),
          matching: find.byType(LookScope))
      .first);

  group('WaitingMark', () {
    testWidgets('is drawn again every round, without a spinner',
        (tester) async {
      await pump(tester,
          const WaitingMark(every: Duration(milliseconds: 1000), size: 40));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      final first = scopeOfMark(tester).look;
      expect(first.drawIn, DrawIn.first);
      // within a round it stays the same drawing
      await tester.pump(const Duration(milliseconds: 600));
      expect(identical(scopeOfMark(tester).look, first), isTrue);
      // the next round: a new visit, so it draws in again
      await tester.pump(const Duration(milliseconds: 500));
      final second = scopeOfMark(tester).look;
      expect(identical(second, first), isFalse);
      expect(second.drawIn, DrawIn.first);
      expect(second.visit, isNot(first.visit));
      // taken away: its timer goes with it (a pending timer would fail the test)
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('stands still with reduced motion', (tester) async {
      await pump(tester,
          const WaitingMark(every: Duration(milliseconds: 1000), size: 40),
          still: true);
      await tester.pump();
      final first = scopeOfMark(tester).look;
      expect(first.drawIn, DrawIn.finished);
      await tester.pump(const Duration(milliseconds: 2500));
      expect(identical(scopeOfMark(tester).look, first), isTrue);
      // nothing is scheduled: the screen is at rest
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('is the size it is given and carries its label',
        (tester) async {
      await pump(
          tester,
          const WaitingMark(
              icon: KIcons.ai, size: 64, semanticLabel: 'Writing'),
          still: true);
      await tester.pump();
      final size = tester.getSize(find.byKey(const ValueKey('waitingMark')));
      expect(size.width, greaterThanOrEqualTo(64));
      expect(find.bySemanticsLabel('Writing'), findsOneWidget);
    });
  });

  group('showPaperSheet with a close mark', () {
    for (final size in const [
      Size(390, 844),
      Size(844, 390),
      Size(1024, 1366),
      Size(1366, 1024),
    ]) {
      testWidgets('its close mark is reachable and closes it ($size)',
          (tester) async {
        await pump(
            tester,
            Builder(
                builder: (context) => KritzelButton(
                    key: const ValueKey('open'),
                    label: 'Open',
                    onPressed: () => showPaperSheet<void>(context,
                        closeKey: 'sheetClose',
                        builder: (_) => ListView(
                              key: const ValueKey('long'),
                              shrinkWrap: true,
                              children: [
                                for (var i = 0; i < 40; i++)
                                  SizedBox(height: 56, child: Text('Row $i')),
                              ],
                            )))),
            still: true,
            size: size);
        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pumpAndSettle();
        final close = find.byKey(const ValueKey('sheetClose'));
        expect(close, findsOneWidget);
        final rect = tester.getRect(close);
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        // the long content scrolls inside the sheet; nothing overflows
        expect(tester.takeException(), isNull);
        await tester.drag(
            find.byKey(const ValueKey('long')), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.getRect(close), rect);
        await tester.tap(close);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('long')), findsNothing);
      });
    }

    testWidgets('the keyboard leaves the sheet\'s content above it',
        (tester) async {
      await pump(
          tester,
          Builder(
              builder: (context) => KritzelButton(
                  key: const ValueKey('open'),
                  label: 'Open',
                  onPressed: () => showPaperSheet<void>(context,
                      closeKey: 'sheetClose',
                      builder: (_) => const SingleChildScrollView(
                            child: TextField(key: ValueKey('field')),
                          )))),
          still: true);
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final field = tester.getRect(find.byKey(const ValueKey('field')));
      expect(field.bottom, lessThanOrEqualTo(844 - 320));
      expect(tester.takeException(), isNull);
    });

    testWidgets('with the keyboard up a sheet takes all the room that is left',
        (tester) async {
      // A small phone: fixed content of 240 points, the keyboard 300.
      const size = Size(375, 667);
      await pump(
          tester,
          Builder(
              builder: (context) => KritzelButton(
                  key: const ValueKey('open'),
                  label: 'Open',
                  onPressed: () => showPaperSheet<void>(context,
                      closeKey: 'sheetClose',
                      builder: (_) => const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                  height: 240,
                                  child: TextField(key: ValueKey('field'))),
                              Flexible(child: SizedBox(height: 400)),
                            ],
                          )))),
          still: true,
          size: size);
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'the fixed part fits');
      final field = tester.getRect(find.byKey(const ValueKey('field')));
      expect(field.top, greaterThanOrEqualTo(0));
      expect(field.bottom, lessThanOrEqualTo(size.height - 300));
    });
  });
}
