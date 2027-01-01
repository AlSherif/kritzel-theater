// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/parent_gate.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../support/finding.dart';
import '../support/look.dart';
import '../support/look_app.dart';
import '../support/parent_gate.dart';

/// The parent gate in the look (plan design-settings-theater, T2): the maths question on the
/// look's dialog paper through the theme's [ParentGateLook]. The gate's own rules and its
/// plain Material form: `test/core/parent_gate_test.dart`.
void main() {
  /// The longest question in German and English: "sieben mal sieben".
  Random longest() => _Fixed(7, 7);

  Future<void> open(
    WidgetTester tester,
    Size size, {
    String preset = 'kids',
    Locale locale = const Locale('de'),
    double textScale = 1,
    double keyboard = 0,
    bool parentArea = false,
    void Function(bool)? onResult,
    Random? random,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget opener(BuildContext context) => Center(
          child: KritzelButton(
            key: const ValueKey('open'),
            label: 'open',
            onPressed: () async {
              // the dialog as `confirmByParent` opens it, with a known question
              final look = Theme.of(context).extension<ParentGateLook>()!;
              final confirmed = await look.show(
                  context,
                  (_) => ParentGateDialog(
                      action: locale.languageCode == 'de'
                          ? 'Dieses Bild mit seinen Figuren löschen?'
                          : 'Delete this picture and its figures?',
                      random: random ?? longest()));
              onResult?.call(confirmed ?? false);
            },
          ),
        );
    await tester.pumpWidget(scopedLookApp(
      preset: preset,
      locale: locale,
      textScale: textScale,
      disableAnimations: true,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: EdgeInsets.only(bottom: keyboard)),
          child: PaperScreen(
            title: 'Library',
            screenId: 'gateTest',
            body: parentArea
                ? ParentAreaScope(child: Builder(builder: opener))
                : Builder(builder: opener),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
  }

  const keys = [
    'parentGateDigit0', 'parentGateDigit1', 'parentGateDigit2', //
    'parentGateDigit3', 'parentGateDigit4', 'parentGateDigit5',
    'parentGateDigit6', 'parentGateDigit7', 'parentGateDigit8',
    'parentGateDigit9', 'parentGateDelete', 'parentGateConfirm',
    'parentGateCancel',
  ];

  for (final preset in testPresets) {
    for (final (name, size) in const [
      ('phone portrait', Size(390, 844)),
      ('phone landscape', Size(844, 390)),
      ('tablet portrait', Size(1024, 1366)),
      ('tablet landscape', Size(1366, 1024)),
      // an Android tablet held sideways, less its system bars (1280 × 800)
      ('tablet landscape 16:10', Size(1280, 740)),
    ]) {
      for (final locale in const [Locale('de'), Locale('en')]) {
        testWidgets(
            'the gate sits on the look\'s paper and fits without scrolling '
            '($preset, $name, ${locale.languageCode})', (tester) async {
          bool? confirmed;
          await open(tester, size,
              preset: preset, locale: locale, onResult: (c) => confirmed = c);
          final l10n = lookupAppLocalizations(locale);
          expect(find.byType(PaperDialog), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
          expect(saying(l10n.parentGateTitle), findsOneWidget);
          expect(actionSaying(l10n.cancel), findsOneWidget);
          final paper =
              tester.getRect(find.byKey(const ValueKey('parentGate')));
          for (final key in keys) {
            final rect = tester.getRect(find.byKey(ValueKey(key)));
            expect(rect.width, greaterThanOrEqualTo(48), reason: key);
            expect(rect.height, greaterThanOrEqualTo(48), reason: key);
            expect(paper.contains(rect.topLeft), isTrue, reason: key);
            expect(
                paper.contains(rect.bottomRight - const Offset(1, 1)), isTrue,
                reason: key);
            expect(rect.bottom, lessThanOrEqualTo(size.height), reason: key);
            expect(rect.top, greaterThanOrEqualTo(0), reason: key);
          }
          for (final scroll in tester.stateList<ScrollableState>(
              find.descendant(
                  of: find.byKey(const ValueKey('parentGate')),
                  matching: find.byType(Scrollable)))) {
            expect(scroll.position.maxScrollExtent, 0,
                reason: 'nothing to scroll');
          }
          expect(tester.takeException(), isNull);
          await passParentGate(tester);
          expect(confirmed, isTrue);
        });
      }
    }

    testWidgets(
        'a phone held sideways with a keyboard open and a large text size: '
        'every key can be reached ($preset)', (tester) async {
      bool? confirmed;
      await open(tester, const Size(844, 390),
          preset: preset,
          textScale: 2,
          keyboard: 160,
          onResult: (c) => confirmed = c);
      expect(tester.takeException(), isNull);
      // a wrong answer first: its note fits too
      for (final key in ['parentGateDigit1', 'parentGateConfirm']) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pump();
      }
      expect(find.byKey(const ValueKey('parentGateNote')), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final key in keys) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pump();
        final rect = tester.getRect(find.byKey(ValueKey(key)));
        expect(rect.top, greaterThanOrEqualTo(0), reason: key);
        expect(rect.bottom, lessThanOrEqualTo(390 - 160), reason: key);
        expect(rect.width, greaterThanOrEqualTo(48), reason: key);
      }
      await passParentGate(tester);
      expect(confirmed, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('"Cancel" and a tap beside the paper close it unconfirmed',
      (tester) async {
    final results = <bool>[];
    await open(tester, const Size(390, 844), onResult: results.add);
    await tester.tap(find.byKey(const ValueKey('parentGateCancel')));
    await tester.pumpAndSettle();
    expect(find.byType(ParentGateDialog), findsNothing);
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(ParentGateDialog), findsNothing);
    expect(results, [false, false]);
  });

  testWidgets('opened in the parents\' area the gate keeps that area\'s look',
      (tester) async {
    await open(tester, const Size(390, 844), preset: 'teens', parentArea: true);
    final inGate =
        tester.element(find.byKey(const ValueKey('parentGateAnswer')));
    expect(KritzelThemeScope.of(inGate).preset.id, PresetId.grown);
    await passParentGate(tester);

    await open(tester, const Size(390, 844), preset: 'teens');
    final outside =
        tester.element(find.byKey(const ValueKey('parentGateAnswer')));
    expect(KritzelThemeScope.of(outside).preset.id, PresetId.teens);
  });
}

/// Asks [first] times [second] first, then at random.
final class _Fixed implements Random {
  _Fixed(this.first, this.second);

  final int first, second;
  final _later = Random(3);
  var _asked = 0;

  @override
  int nextInt(int max) {
    _asked++;
    if (_asked == 1) return first - ParentGateQuestion.minFactor;
    if (_asked == 2) return second - ParentGateQuestion.minFactor;
    return _later.nextInt(max);
  }

  @override
  bool nextBool() => _later.nextBool();

  @override
  double nextDouble() => _later.nextDouble();
}
