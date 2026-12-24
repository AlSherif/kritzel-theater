// SPDX-License-Identifier: AGPL-3.0-or-later

// The parent gate (plan audience-setting, Decision 8): a multiplication asked in words, answered
// on a number pad; only the right answer passes, three wrong answers bring a new question. The
// dialog fits on every screen (plan exploration-fixes, U23): every key whole, at least 48 px,
// nothing to scroll; the question survives the device turning.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../support/parent_gate.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(667, 375), 'small phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

/// An app with a button that opens the gate; [onResult] gets its answer.
Widget _app(void Function(bool confirmed) onResult,
        {Locale locale = const Locale('en')}) =>
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => onResult(await confirmByParent(context,
                  action: 'Delete this drawing?')),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

Future<void> _open(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pump();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  test('questions: factors 3 to 9, never the same question twice in a row', () {
    final random = Random(7);
    ParentGateQuestion? previous;
    final seen = <int>{};
    for (var i = 0; i < 500; i++) {
      final q = ParentGateQuestion.random(random, previous: previous);
      expect(q.first, inInclusiveRange(3, 9));
      expect(q.second, inInclusiveRange(3, 9));
      if (previous != null) {
        expect((q.first, q.second), isNot((previous.first, previous.second)));
      }
      seen.addAll([q.first, q.second]);
      previous = q;
    }
    expect(seen, {3, 4, 5, 6, 7, 8, 9});
  });

  test('the question is asked in words, in English and German', () {
    const q = ParentGateQuestion(7, 8);
    expect(q.answer, 56);
    expect(q.text(lookupAppLocalizations(const Locale('en'))),
        'What is seven times eight?');
    expect(q.text(lookupAppLocalizations(const Locale('de'))),
        'Wie viel ist sieben mal acht?');
  });

  testWidgets('only the right answer passes; closing it says no',
      (tester) async {
    final en = lookupAppLocalizations(const Locale('en'));
    bool? confirmed;
    await tester.pumpWidget(_app((answer) => confirmed = answer));
    await _open(tester, const Size(390, 844));
    final question = parentGateOf(tester).question;
    expect(find.text(question.text(en)), findsOneWidget);
    expect(find.text(en.parentGateHint), findsOneWidget);
    // OK does nothing before a digit is typed.
    expect(
        tester
            .widget<FilledButton>(
                find.byKey(const ValueKey('parentGateConfirm')))
            .onPressed,
        isNull);
    await answerParentGate(tester, question.answer + 1);
    expect(find.byKey(const ValueKey('parentGate')), findsOneWidget);
    expect(find.text(en.parentGateWrong), findsOneWidget);
    expect(confirmed, isNull);
    // Typing and deleting: the answer shows what was typed, two digits at most.
    for (final d in [1, 2, 3]) {
      await tester.tap(find.byKey(ValueKey('parentGateDigit$d')));
      await tester.pump();
    }
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('parentGateAnswer')),
            matching: find.text('12')),
        findsOneWidget);
    expect(find.text(en.parentGateWrong), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('parentGateDelete')));
      await tester.pump();
    }
    await answerParentGate(tester, question.answer);
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);

    confirmed = null;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);
  });

  testWidgets('three wrong answers bring a new question', (tester) async {
    final de = lookupAppLocalizations(const Locale('de'));
    bool? confirmed;
    await tester.pumpWidget(
        _app((answer) => confirmed = answer, locale: const Locale('de')));
    await _open(tester, const Size(390, 844));
    final first = parentGateOf(tester).question;
    for (var i = 0; i < ParentGateDialog.triesPerQuestion - 1; i++) {
      await answerParentGate(tester, first.answer + 1);
      expect(parentGateOf(tester).question, same(first));
    }
    await answerParentGate(tester, first.answer + 1);
    final second = parentGateOf(tester).question;
    expect((second.first, second.second), isNot((first.first, first.second)));
    expect(find.text(de.parentGateNewQuestion), findsOneWidget);
    expect(find.text(second.text(de)), findsOneWidget);
    // The old answer no longer passes, unless both questions share it.
    if (first.answer != second.answer) {
      await answerParentGate(tester, first.answer);
      expect(confirmed, isNull);
    }
    await passParentGate(tester);
    expect(confirmed, isTrue);
  });

  testWidgets('the question and the typed digit stay while the phone turns',
      (tester) async {
    bool? confirmed;
    await tester.pumpWidget(_app((answer) => confirmed = answer));
    await _open(tester, const Size(844, 390));
    final question = parentGateOf(tester).question;
    final digits = '${question.answer}'.split('');
    await tester.tap(find.byKey(ValueKey('parentGateDigit${digits.first}')));
    await tester.pump();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(parentGateOf(tester).question, same(question));
    for (final digit in digits.skip(1)) {
      await tester.tap(find.byKey(ValueKey('parentGateDigit$digit')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('parentGateConfirm')));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final (size, label) in _sizes) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'every key fits whole, nothing to scroll '
          '($label, ${locale.languageCode})', (tester) async {
        bool? confirmed;
        await tester
            .pumpWidget(_app((answer) => confirmed = answer, locale: locale));
        await _open(tester, size);
        final dialog = tester.getRect(find.byType(Dialog));
        const pad = [
          'parentGateDigit0', 'parentGateDigit1', 'parentGateDigit2', //
          'parentGateDigit3', 'parentGateDigit4', 'parentGateDigit5',
          'parentGateDigit6', 'parentGateDigit7', 'parentGateDigit8',
          'parentGateDigit9', 'parentGateDelete', 'parentGateConfirm',
        ];
        for (final key in [...pad, 'parentGateAnswer', 'parentGateQuestion']) {
          final rect = tester.getRect(find.byKey(ValueKey(key)));
          if (pad.contains(key)) {
            expect(rect.width, greaterThanOrEqualTo(48), reason: key);
            expect(rect.height, greaterThanOrEqualTo(48), reason: key);
          }
          expect(dialog.contains(rect.topLeft), isTrue, reason: key);
          expect(dialog.contains(rect.bottomRight - const Offset(1, 1)), isTrue,
              reason: key);
          expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
        }
        final scroll = tester.state<ScrollableState>(find.descendant(
            of: find.byKey(const ValueKey('parentGate')),
            matching: find.byType(Scrollable)));
        expect(scroll.position.maxScrollExtent, 0, reason: 'not clipped');
        expect(tester.takeException(), isNull);

        await passParentGate(tester);
        expect(confirmed, isTrue);
      });
    }
  }
}
