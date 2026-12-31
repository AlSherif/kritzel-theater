// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look.dart';
import '../../../support/media.dart';

/// The look's note at the top edge and its leave dialog (plan design-home-library, T2;
/// usability U13 and U32).
void main() {
  Future<BuildContext> pump(WidgetTester tester, Size size,
      {String preset = 'kids',
      double textScale = 1,
      Locale locale = const Locale('en')}) async {
    final media = await loadTestMedia(tester);
    setGoldenView(tester, size, pixelRatio: 1);
    await tester.pumpWidget(lookTestApp(media,
        preset: preset,
        textScale: textScale,
        locale: locale,
        disableAnimations: true,
        fill: true,
        child: const Column(children: [
          ScreenHeading('Library', leading: SizedBox(width: 56, height: 56)),
          Spacer(),
          SizedBox(key: ValueKey('foot'), height: 64),
        ])));
    return tester.element(find.byKey(const ValueKey('foot')));
  }

  group('showNote', () {
    for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
      for (final preset in testPresets) {
        testWidgets(
            'a note lies at the top edge, clear of the foot ($label, '
            '$preset)', (tester) async {
          final context = await pump(tester, size,
              preset: preset, textScale: 2, locale: const Locale('de'));
          showNote(context, 'Die Kulisse „Am See“ ist gespeichert.',
              key: const ValueKey('saved'));
          await tester.pump();
          final note = tester.getRect(find.byKey(const ValueKey('saved')));
          final foot = tester.getRect(find.byKey(const ValueKey('foot')));
          expect(find.text('Die Kulisse „Am See“ ist gespeichert.'),
              findsOneWidget);
          expect(note.top, lessThan(size.height * 0.2));
          expect(note.bottom, lessThanOrEqualTo(foot.top));
          // on a phone the back mark's place stays free
          if (size.width < 600) {
            expect(note.left, greaterThanOrEqualTo(56));
            expect(note.right, lessThanOrEqualTo(size.width - 56));
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    // The owner's feedback on plan design-stories-editor: "saved" covered "Undo" on a wide
    // screen.
    for (final (name, size, actionsWidth) in const [
      ('tablet landscape, two actions', Size(1366, 1024), 120.0),
      ('tablet landscape, undo, redo and save', Size(1180, 820), 420.0),
      ('tablet portrait, many actions', Size(820, 1180), 520.0),
      ('phone landscape, two actions', Size(844, 390), 120.0),
      ('phone landscape, a wide button', Size(844, 390), 300.0),
    ]) {
      testWidgets(
          'on a wide screen a note keeps clear of the heading\'s actions ($name)',
          (tester) async {
        final media = await loadTestMedia(tester);
        setGoldenView(tester, size, pixelRatio: 1);
        await tester.pumpWidget(lookTestApp(media,
            disableAnimations: true,
            fill: true,
            child: Column(children: [
              ScreenHeading('Editor', actions: [
                SizedBox(
                    key: const ValueKey('actions'),
                    width: actionsWidth,
                    height: 56),
              ]),
              const Spacer(),
            ])));
        final context = tester.element(find.byKey(const ValueKey('actions')));
        showNote(context, 'The stage set “At the lake” is saved.',
            key: const ValueKey('saved'));
        await tester.pump();
        await tester.pump();
        final note = tester.getRect(find.byKey(const ValueKey('saved')));
        final actions = tester.getRect(find.byKey(const ValueKey('actions')));
        expect(note.overlaps(actions), isFalse,
            reason: 'note $note, actions $actions');
        expect(note.left, greaterThanOrEqualTo(0));
        expect(note.right, lessThanOrEqualTo(size.width));
        expect(note.top, lessThan(20));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('it goes by itself, and a tap takes it away', (tester) async {
      final context = await pump(tester, const Size(390, 844));
      showNote(context, 'Saved', key: const ValueKey('note'));
      await tester.pump();
      expect(find.byKey(const ValueKey('note')), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(find.byKey(const ValueKey('note')), findsNothing);

      showNote(context, 'Saved', key: const ValueKey('note'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('note')));
      await tester.pump();
      expect(find.byKey(const ValueKey('note')), findsNothing);
    });

    testWidgets('a new note takes the old one\'s place', (tester) async {
      final context = await pump(tester, const Size(390, 844));
      showNote(context, 'One', key: const ValueKey('one'));
      await tester.pump();
      showNote(context, 'Two', key: const ValueKey('two'));
      await tester.pump();
      expect(find.text('One'), findsNothing);
      expect(find.text('Two'), findsOneWidget);
      // the first note's time doesn't take the second away
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Two'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Two'), findsNothing);
    });

    testWidgets(
        'its action is done and takes the note away; the screen reader '
        'is told the note', (tester) async {
      final handle = tester.ensureSemantics();
      final context = await pump(tester, const Size(390, 844));
      var undone = 0;
      showNote(context, 'Deleted',
          key: const ValueKey('note'),
          action: ActionSpec(
              key: const ValueKey('undo'),
              label: 'Undo',
              onPressed: () => undone++));
      await tester.pump();
      expect(tester.getSemantics(find.byKey(const ValueKey('note'))),
          isSemantics(isLiveRegion: true));
      final undo = find.byKey(const ValueKey('undo'));
      expect(tester.getSize(undo).height, greaterThanOrEqualTo(48));
      // it stays longer than a plain note
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(undo);
      await tester.pump();
      expect(undone, 1);
      expect(find.byKey(const ValueKey('note')), findsNothing);
      handle.dispose();
    });

    testWidgets('it lies above an open sheet', (tester) async {
      final context = await pump(tester, const Size(390, 844));
      showPaperSheet<void>(context,
          builder: (context) => SizedBox(
              height: 300,
              child: Center(
                  child: TextButton(
                      key: const ValueKey('inSheet'),
                      onPressed: () => showNote(context, 'From the sheet',
                          key: const ValueKey('note')),
                      child: const Text('Note')))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('inSheet')));
      await tester.pump();
      expect(find.byKey(const ValueKey('note')).hitTestable(), findsOneWidget);
    });
  });

  group('askToLeave', () {
    for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
      for (final (locale, textScale) in const [('en', 1.0), ('de', 2.0)]) {
        testWidgets(
            'three actions in one row or one column, never mixed, "Save" last '
            '($label, $locale, text scale $textScale)', (tester) async {
          final context = await pump(tester, size,
              textScale: textScale, locale: Locale(locale));
          final choice = askToLeave(context,
              title:
                  locale == 'en' ? 'Save the changes?' : 'Änderungen sichern?',
              message: locale == 'en'
                  ? 'You changed this stage set.'
                  : 'Du hast diese Kulisse geändert.',
              keyPrefix: 'leave');
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('leaveDialog')), findsOneWidget);
          final rects = [
            for (final key in const [
              'leaveCancel',
              'leaveDiscard',
              'leaveSave'
            ])
              tester.getRect(find.byKey(ValueKey(key))),
          ];
          for (final rect in rects) {
            expect(rect.height, greaterThanOrEqualTo(48));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(size.width));
          }
          final row =
              rects.every((r) => (r.center.dy - rects[0].center.dy).abs() < 24);
          final column = rects[0].bottom <= rects[1].top &&
              rects[1].bottom <= rects[2].top;
          expect(row || column, isTrue, reason: '$rects');
          if (row) {
            expect(rects[0].right, lessThanOrEqualTo(rects[1].left));
            expect(rects[1].right, lessThanOrEqualTo(rects[2].left));
          }
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.byKey(const ValueKey('leaveSave')));
          await tester.tap(find.byKey(const ValueKey('leaveSave')));
          await tester.pumpAndSettle();
          expect(await choice, LeaveChoice.save);
        });
      }
    }

    testWidgets('discard, cancel, and closing the dialog counts as cancel',
        (tester) async {
      final context = await pump(tester, const Size(390, 844));
      Future<LeaveChoice> ask() =>
          askToLeave(context, title: 'Save?', message: 'm', keyPrefix: 'x');
      var choice = ask();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('xDiscard')));
      await tester.pumpAndSettle();
      expect(await choice, LeaveChoice.discard);
      choice = ask();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('xCancel')));
      await tester.pumpAndSettle();
      expect(await choice, LeaveChoice.cancel);
      choice = ask();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(await choice, LeaveChoice.cancel);
    });
  });
}
