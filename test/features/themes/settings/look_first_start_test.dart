// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look_app.dart';
import '../../../support/media.dart';

/// The first-start question "Who is the app for?" (plan look-setting, T1): the four looks as
/// cards at phone and tablet sizes, both ways round, in German and English and at text scale
/// 2.0; the logos draw in one after the other; a tap picks, saves and answers; "Later" keeps
/// the kids' look.
void main() {
  const asked = LookMemory(firstStartAsked: true);
  const ids = ['little', 'kids', 'teens', 'grown'];
  Finder card(String id) => find.byKey(ValueKey('lookPreset-$id'));

  Future<({MemoryLookStore store, List<PresetId?> answers})> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Locale locale = const Locale('en'),
    double textScale = 1,
    bool disableAnimations = false,
    LookChoice? choice,
  }) async {
    final media = await loadTestMedia(tester);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryLookStore(memory: asked);
    final answers = <PresetId?>[];
    await tester.pumpWidget(scopedLookApp(
      home: LookFirstStart(onChosen: answers.add),
      media: media,
      memory: asked,
      store: store,
      choice: choice,
      locale: locale,
      textScale: textScale,
      disableAnimations: disableAnimations,
    ));
    return (store: store, answers: answers);
  }

  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final textScale in const [1.0, 2.0]) {
        testWidgets(
            'the question and the four looks ($label, ${locale.languageCode}, '
            'text scale $textScale)', (tester) async {
          await pump(tester, size: size, locale: locale, textScale: textScale);
          await tester.pumpAndSettle();
          final l10n = lookupAppLocalizations(locale);
          expect(
              find.bySemanticsLabel(l10n.lookFirstStartTitle), findsOneWidget);
          expect(find.text(l10n.lookFirstStartHint), findsOneWidget);
          // no way back: the question is the first screen
          expect(find.byKey(const ValueKey('screenHeadingBack')), findsNothing);
          final names = locale.languageCode == 'de'
              ? [
                  'Für die Kleinsten',
                  'Für Kinder',
                  'Für Große',
                  'Für Erwachsene'
                ]
              : [
                  'For the little ones',
                  'For kids',
                  'For big kids and teens',
                  'For grown-ups'
                ];
          for (final (i, id) in ids.indexed) {
            await tester.ensureVisible(card(id));
            await tester.pump();
            // a playful touch target, whole on the screen
            final box = tester.getRect(card(id));
            expect(box.width, greaterThanOrEqualTo(120), reason: id);
            expect(box.height, greaterThanOrEqualTo(120), reason: id);
            expect(box.left, greaterThanOrEqualTo(0));
            expect(box.right, lessThanOrEqualTo(size.width));
            expect(find.descendant(of: card(id), matching: find.text(names[i])),
                findsOneWidget,
                reason: names[i]);
            // each card is in its own look
            expect(
                KritzelThemeScope.of(tester.element(find.descendant(
                        of: card(id), matching: find.byType(DrawnLogo))))
                    .preset
                    .id
                    .id,
                id);
          }
          // the theme and the medium by name, no age
          final de = locale.languageCode == 'de';
          for (final (id, caption) in [
            (
              'little',
              de ? 'Bilderbuch · Fingerfarbe' : 'Picture book · Finger paint'
            ),
            (
              'kids',
              de
                  ? 'Zeichenblock · Buntstift'
                  : 'Drawing block · Coloured pencil'
            ),
            ('teens', de ? 'Nachtmarker · Neon' : 'Night marker · Neon'),
            (
              'grown',
              de ? 'Zeichenblock · Bleistift' : 'Drawing block · Graphite'
            ),
          ]) {
            expect(find.descendant(of: card(id), matching: find.text(caption)),
                findsOneWidget,
                reason: caption);
          }
          expect(find.textContaining(RegExp(r'\d')), findsNothing);
          final later = find.byKey(const ValueKey('lookFirstStartLater'));
          expect(later.hitTestable(), findsOneWidget);
          expect(tester.getSize(later).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
      'the logos draw in one after the other; every card can be tapped '
      'from the first frame', (tester) async {
    await pump(tester);
    await tester.pump();
    int logos() => find.byType(DrawnLogo).evaluate().length;
    expect(logos(), 1);
    for (final id in ids) {
      expect(card(id).hitTestable(), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 340));
    expect(logos(), 2);
    await tester.pump(const Duration(milliseconds: 340));
    expect(logos(), 3);
    await tester.pump(const Duration(milliseconds: 340));
    expect(logos(), 4);
    await tester.pumpAndSettle();
  });

  testWidgets('with reduced motion or "Less motion" everything is simply there',
      (tester) async {
    await pump(tester, disableAnimations: true);
    await tester.pump();
    expect(find.byType(DrawnLogo), findsNWidgets(4));
    await tester.pumpAndSettle();
    await pump(tester, choice: const LookChoice(lessMotion: true));
    await tester.pump();
    expect(find.byType(DrawnLogo), findsNWidgets(4));
    await tester.pumpAndSettle();
  });

  testWidgets('a tap picks the look, saves it and answers the question, once',
      (tester) async {
    final (:store, :answers) = await pump(tester);
    await tester.pump();
    // while the logos are still drawn in
    await tester.tap(card('teens'));
    await tester.pump();
    expect(answers, [PresetId.teens]);
    // the whole app changed in the same frame cycle
    expect(
        KritzelThemeScope.of(tester.element(find.byType(LookFirstStart)))
            .preset
            .id,
        PresetId.teens);
    expect(Theme.of(tester.element(find.byType(LookFirstStart))).brightness,
        Brightness.dark);
    await tester.tap(card('little'));
    await tester.tap(find.byKey(const ValueKey('lookFirstStartLater')));
    await tester.pumpAndSettle();
    expect(answers, [PresetId.teens]);
    expect(store.choice.preset, PresetId.teens);
    expect(store.choices, hasLength(1));
    expect(store.memory.firstStartDone, isTrue);
    expect(store.memory.firstStartDue, isFalse);
  });

  testWidgets(
      'a look that could not be saved falls back and leaves the question open',
      (tester) async {
    final (:store, :answers) = await pump(tester);
    await tester.pump();
    store.failChoiceWrites = true;
    await tester.tap(card('teens'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    expect(answers, isEmpty);
    expect(store.memory.firstStartDone, isFalse);
    expect(
        KritzelThemeScope.of(tester.element(find.byType(LookFirstStart)))
            .preset
            .id,
        PresetId.kids);
    // and it can be answered once the store works again
    store.failChoiceWrites = false;
    await tester.tap(card('teens'));
    await tester.pumpAndSettle();
    expect(answers, [PresetId.teens]);
    expect(store.memory.firstStartDone, isTrue);
  });

  testWidgets('"Later" keeps the kids\' look and answers the question',
      (tester) async {
    final (:store, :answers) = await pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lookFirstStartLater')));
    await tester.pumpAndSettle();
    expect(answers, [null]);
    expect(store.choices, isEmpty);
    expect(
        KritzelThemeScope.of(tester.element(find.byType(LookFirstStart)))
            .preset
            .id,
        PresetId.kids);
    expect(store.memory.firstStartDone, isTrue);
  });

  testWidgets('the cards say their name and what they are made of',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tester.pumpAndSettle();
    final kids =
        find.bySemanticsLabel('For kids, Drawing block · Coloured pencil');
    expect(kids, findsOneWidget);
    expect(tester.getSemantics(kids).flagsCollection.isButton, isTrue);
    handle.dispose();
  });
}
